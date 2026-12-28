unit DLT.V312orm.Numbers;

/// <summary>2.12 lane ORM312: where a new row gets its number from and how it comes back to the caller.</summary>
/// <remarks>The program of the server units runs on a private embedded Firebird 4. Category v312orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

const
  /// <summary>The fixture folder of the area, relative to the repository root.</summary>
  FIXTURE_312 = 'tests\dltester\areas\v312orm\fixture\';

type
  /// <summary>Identity columns, sequences of any name, units written before 2.12.</summary>
  [TestFixture]
  [Category('v312orm')]
  TDLV312OrmNumbers = class
  strict private
    FRig: TOrmRig;
    procedure NewRepository;
  public
    /// <summary>The scratch folder with the scripts.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Save of a row without a number stores one of the sequence or the identity column and puts it into the object, in either
    /// block style.</summary>
    /// <param name="pBeginEnd">The value of --begin-end.</param>
    [TestCase('Short', 'off')]
    [TestCase('Blocks', 'on')]
    procedure NewRowGetsItsNumber(const pBeginEnd: string);
    /// <summary>The client asks for the sequence the repository names, and for table.column of an identity column.</summary>
    [Test] procedure ClientAsksForTheRightNumber;
    /// <summary>update-orm gives a unit of an older version the new draw, writes uMicNextNumber once and names what stands outside the regions.
    /// </summary>
    [Test] procedure OldUnitIsUpdated;
    /// <summary>A NextID that reads the row before the command has fetched it is named once, however many units have it; one that fetches is
    /// not.</summary>
    [Test] procedure UnfetchedNumberIsNamed;
    /// <summary>A unit the generator wrote just now has nothing outside the regions to name.</summary>
    [Test] procedure ControlNewUnitIsNotNamed;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Paths, DLT.T4ds1.Common, DLT.V270ormbin27.Common;

const
  REPO = 'n.dlrepo';
  UNITS = 'orm';
  SCRIPT = 'numbers.sql';
  STUBS = 'tests\fieldrepo\ormgen';
  OUTSIDE = 'not what the generator writes now';

procedure TDLV312OrmNumbers.Setup;
begin
  FRig:= TOrmRig.Create('v312numbers', FIXTURE_312);
end;

procedure TDLV312OrmNumbers.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV312OrmNumbers.NewRepository;
begin
  FRig.NewRepository(REPO, SCRIPT);
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET SEQUENCE_NAME = ''SEQ_ANY'' WHERE TABLE_NAME = ''OWN_SEQ'' AND FIELD_NAME = ''ID'''));
end;

procedure TDLV312OrmNumbers.NewRowGetsItsNumber(const pBeginEnd: string);
begin
  NewRepository;
  FRig.Generate(REPO, UNITS, pBeginEnd);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'Numbers', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'Numbers', SCRIPT), 'ALL OK');
end;

procedure TDLV312OrmNumbers.ClientAsksForTheRightNumber;
begin
  NewRepository;
  var Dir: string:= FRig.Fx.P(UNITS);
  TDirectory.CreateDirectory(Dir);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(STUBS), '*.pas') do
    TFile.Copy(FileName, TPath.Combine(Dir, TPath.GetFileName(FileName)));
  TFile.Copy(FRig.Fx.P('uPipeClientConnection.pas'), TPath.Combine(Dir, 'uPipeClientConnection.pas'), {overwrite=}True);
  var Common: TArray<string>:= ['--code-dir', Dir, '--stream-form', 'both', '--no-manifest', '--no-backup', '--apply'];
  FRig.Verb(REPO, ['gen-orm'] + Common);
  FRig.Verb(REPO, ['gen-dataservice', '--server-dir', Dir, '--client-dir', Dir] + Common);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'ClientNumbers', Dir, 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartProgram(FRig.Fx, 'out', 'ClientNumbers', []), 'ALL OK');
end;

procedure TDLV312OrmNumbers.OldUnitIsUpdated;
const
  PAT_OWN_NEXT_ID = '(?s)    /// <summary>The next number of the identity column.*?function NextID: Int64;\r\n|function TDataService_ID_STEPS_SERVER\.NextID.*?\r\nend;\r\n';
  PAT_DRAW = 'NextIdentity\(ThreadStorage, ''ID_STEPS'', ''ID''\)';
begin
  NewRepository;
  FRig.Generate(REPO, UNITS);
  { as 2.11 wrote it: no number is drawn, a key of 0 is refused }
  var UnitFile: string:= FRig.Fx.P(UNITS + '\uID_STEPS_SERVER.PAS');
  var Text: string:= TRegEx.Replace(TFile.ReadAllText(UnitFile), PAT_OWN_NEXT_ID, '');
  Text:= TRegEx.Replace(Text, '(?s)(DB-RAD 9K) hash=\w+(''\}\r\n).*?(\{\$ENDREGION)', '$1$2  CheckKeys([''ID''], [pObj.ID > 0], ''Save'');'#13#10'$3');
  TFile.WriteAllText(UnitFile, Text);
  Assert.IsFalse(TRegEx.IsMatch(Text, PAT_DRAW), 'the old form');
  TFile.Delete(FRig.Fx.P(UNITS + '\uMicNextNumber.PAS'));
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--no-manifest',
    '--no-backup', '--apply']).Both;
  Assert.IsTrue(TRegEx.IsMatch(TFile.ReadAllText(UnitFile), PAT_DRAW), Copy(Output, 1, SHOWN_LEN));
  Assert.IsTrue(TFile.Exists(FRig.Fx.P(UNITS + '\uMicNextNumber.PAS')), 'the unit of the routine');
  Assert.IsTrue(TRegEx.IsMatch(Output, 'hand code .*uID_STEPS_SERVER\.PAS\(\d+\): NextID: ' + OUTSIDE), Copy(Output, 1, SHOWN_LEN));
  Assert.AreEqual(1, TRegEx.Matches(Output, OUTSIDE).Count, 'no other unit');
end;

procedure TDLV312OrmNumbers.UnfetchedNumberIsNamed;
const
  UNIT_TEXT = 'unit %s;'#13#10'interface'#13#10'implementation'#13#10'function NextID: Int64;'#13#10'begin'#13#10'  CmdNextID.Open; // the command'#13#10 +
    '%s  Result:= CmdNextID.Define.Rows[0].GetData(0);'#13#10'end;'#13#10'end.'#13#10;
begin
  NewRepository;
  FRig.Generate(REPO, UNITS);
  TFile.WriteAllText(FRig.Fx.P(UNITS + '\uFetched.pas'), Format(UNIT_TEXT, ['uFetched', '  CmdNextID.Fetch(Table);'#13#10]));
  var Update: TArray<string>:= ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS)];
  Assert.DoesNotContain(FRig.Verb(REPO, Update).Both, 'before the command has fetched it', 'control: it fetches');
  for var Name: string in ['uOne', 'uTwo'] do
    TFile.WriteAllText(FRig.Fx.P(UNITS + '\' + Name + '.pas'), Format(UNIT_TEXT, [Name, '']));
  var Output: string:= FRig.Verb(REPO, Update).Both;
  Assert.Contains(Output, 'uOne.pas(7): NextID reads the number before the command has fetched it');
  Assert.Contains(Output, 'the same in 1 other unit(s)');
end;

procedure TDLV312OrmNumbers.ControlNewUnitIsNotNamed;
begin
  NewRepository;
  FRig.Generate(REPO, UNITS);
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS)]).Both;
  Assert.DoesNotContain(Output, OUTSIDE);
  Assert.Contains(Output, '0 new, 0 changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312OrmNumbers);

end.