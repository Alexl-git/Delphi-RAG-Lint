unit DLT.V314datasvc.Files;

/// <summary>2.14 lane DATASVC314: units with a long path, and a byte type set by hand.</summary>
/// <remarks>Category v314datasvc.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>gen-orm, gen-dataservice and refresh-schema.</summary>
  [TestFixture]
  [Category('v314datasvc')]
  TDLV314Files = class
  strict private
    FRig: TOrmRig;
    function DeepFolder(pLength: Integer): string;
  public
    /// <summary>A repository of rows.sql.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Units whose full path has up to 259 characters, the most Windows takes, are written, renewed and backed up.</summary>
    /// <param name="pLongest">Characters of the longest path.</param>
    [TestCase('218 characters', '218')]
    [TestCase('219 characters', '219')]
    [TestCase('240 characters', '240')]
    [TestCase('259 characters', '259')]
    procedure LongPathIsWritten(pLongest: Integer);
    /// <summary>A path of 260 characters is refused with its length, and nothing is written.</summary>
    [Test] procedure TooLongPathIsNamed;
    /// <summary>TBytes set by hand on a VARCHAR .. CHARACTER SET OCTETS stays over refresh-schema; the units compile and every byte comes
    /// back. A column nobody touched stays a string (control).</summary>
    [Test] procedure BytesSetByHandStay;
    /// <summary>The column becomes a number: TBytes gives way with a warning.</summary>
    [Test] procedure BytesGiveWayToAnotherType;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DLT.T4ds1.Common, DLT.V270ormbin27.Common, DLT.V314datasvc.Rows;

const
  REPO = 'f.dlrepo';
  SCRIPT = 'rows.sql';
  { the longest name of a gen-dataservice run }
  LONGEST_UNIT = 'uMicServerDataService.PAS';
  RENEWED_UNIT = 'uDIContainerConfig.PAS';
  SET_BYTES = 'UPDATE DL_FIELDS_INFO SET VAR_TYPE = ''TBytes'' WHERE TABLE_NAME = ''RAW'' AND FIELD_NAME = ''DATA''';
  TYPE_OF = 'SELECT VAR_TYPE FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''RAW'' AND FIELD_NAME = ''%s''';

procedure TDLV314Files.Setup;
begin
  FRig:= TOrmRig.Create('v314files', FIXTURE_314);
  FRig.NewRepository(REPO, SCRIPT);
  TDirectory.CreateDirectory(FRig.Fx.P('c'));
  TDirectory.CreateDirectory(FRig.Fx.P('s'));
end;

procedure TDLV314Files.TearDown;
begin
  FreeAndNil(FRig);
end;

{ makes a folder in which LONGEST_UNIT has a path of pLength characters }
function TDLV314Files.DeepFolder(pLength: Integer): string;
const
  PART = 40;
begin
  Result:= FRig.Fx.Work.TrimRight(['\']);
  var Rest: Integer:= pLength - LONGEST_UNIT.Length - 1 - Result.Length;
  while Rest > 0 do
  begin
    var Size: Integer:= if Rest > PART + 2 then PART else Rest;
    Result:= Result + '\' + StringOfChar('d', Size - 1);
    Dec(Rest, Size);
  end;
  TDirectory.CreateDirectory(Result);
end;

procedure TDLV314Files.LongPathIsWritten(pLongest: Integer);
begin
  var Dir: string:= DeepFolder(pLongest);
  Assert.AreEqual<Integer>(pLongest, Length(Dir + '\' + LONGEST_UNIT));
  FRig.Verb(REPO, ['gen-orm', '--table', 'CUSTOMER', '--code-dir', Dir, '--base-units', 'on', '--apply', '--no-manifest']);
  Assert.IsTrue(FileExists(Dir + '\uCUSTOMER.PAS'), 'gen-orm');
  var Services: TArray<string>:= ['gen-dataservice', '--table', 'CUSTOMER', '--code-dir', Dir, '--server-dir', Dir, '--stream-form', 'services', '--client-dir',
    FRig.Fx.P('c'), '--apply', '--no-manifest'];
  FRig.Verb(REPO, Services);
  Assert.IsTrue(FileExists(Dir + '\' + LONGEST_UNIT), 'gen-dataservice');
  var Name: string:= Dir + '\' + RENEWED_UNIT;
  var Text: string:= TFile.ReadAllText(Name);
  TFile.WriteAllText(Name, 'changed');
  FRig.Verb(REPO, Services);
  Assert.AreEqual(Text, TFile.ReadAllText(Name), 'renewed');
  { the name of the backup is 5 characters longer }
  Assert.AreEqual('changed', TFile.ReadAllText('\\?\' + Name + '.BCK1'), 'the backup');
  var Left: TSearchRec;
  Assert.AreNotEqual<Integer>(0, FindFirst('\\?\' + Dir + '\*.tmp', faAnyFile, Left), 'no temporary file stays');
end;
procedure TDLV314Files.TooLongPathIsNamed;
begin
  var Dir: string:= DeepFolder(260);
  var Output: string:= FRig.Verb(REPO, ['gen-dataservice', '--table', 'CUSTOMER', '--code-dir', FRig.Fx.P('s'), '--server-dir', Dir, '--stream-form', 'services',
    '--client-dir', FRig.Fx.P('c'), '--apply', '--no-manifest'], 1).Both;
  Assert.Contains(Output, LONGEST_UNIT);
  Assert.Contains(Output, '260 characters');
  Assert.IsTrue(TDirectory.IsEmpty(FRig.Fx.P('c')) and TDirectory.IsEmpty(Dir), 'the units with a shorter path are not written either');
end;

procedure TDLV314Files.BytesSetByHandStay;
begin
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), SET_BYTES));
  FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT), '--apply']);
  Assert.AreEqual('TBytes', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['DATA'])));
  Assert.AreEqual('string', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['CODE'])), 'control');
  FRig.Generate(REPO, 'orm');
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'Octets', FRig.Fx.P('orm'), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'Octets', SCRIPT), 'ALL OK');
end;

procedure TDLV314Files.BytesGiveWayToAnotherType;
begin
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), SET_BYTES));
  FRig.Fx.Put(SCRIPT, FRig.Fx.Text(SCRIPT).Replace('DATA VARCHAR(40) CHARACTER SET OCTETS', 'DATA INTEGER'));
  var Output: string:= FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT), '--apply']).Both;
  Assert.AreEqual('integer', TT4.One(FRig.Fx, FRig.Fx.P(REPO), Format(TYPE_OF, ['DATA'])));
  Assert.Contains(Output, 'RAW.DATA: the column has another type now, so VAR_TYPE TBytes');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314Files);

end.