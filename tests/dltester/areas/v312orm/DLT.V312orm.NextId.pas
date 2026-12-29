unit DLT.V312orm.NextId;

/// <summary>2.12 lane ORM312: update-orm repairs NextID of server units written up to 2.11, the number a client asks for, and the key text of
/// a client unit for a key of each type.</summary>
/// <remarks>The programs with numbers run on a private embedded Firebird 4. Category v312orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>Old NextID: preview, apply, undo, what stays as it is.</summary>
  [TestFixture]
  [Category('v312orm')]
  TDLV312OrmNextId = class
  strict private
    FRig: TOrmRig;
    procedure OldUnits;
    function Update(const pMore: TArray<string>): string;
    function RunProgram(const pName, pOut: string): string;
  public
    /// <summary>The scratch folder with the scripts.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The old unit ends in an access violation (control). A preview writes nothing and names the repair, --apply repairs it and the
    /// program draws the numbers of a real sequence, a second run finds nothing, repo restore gives the bytes back.</summary>
    [Test] procedure OldNumberIsRepaired;
    /// <summary>With --json the unit has number_fixes.</summary>
    [Test] procedure JsonNamesTheRepair;
    /// <summary>A unit without a table in the repository is repaired too; its LF line ends and a comment of its own stay.</summary>
    [Test] procedure UnitWithoutTableIsRepaired;
    /// <summary>With --table only the units of these tables are written, the others are named.</summary>
    [Test] procedure OtherTablesAreNamed;
    /// <summary>Another form of the statements, a unit without the fields and a unit with a character above 127 are named and not written.</summary>
    /// <param name="pFrom">A text of the old unit.</param>
    /// <param name="pTo">What stands there instead.</param>
    [TestCase('Other row', 'Rows[0]|Rows[RowNo]', '|')]
    [TestCase('Statement between', '      Result:= CmdNextID|      Inc(FCalls); Result:= CmdNextID', '|')]
    [TestCase('No name field', 'fGenName: string|fGenName: TName', '|')]
    procedure OtherFormIsNamed(const pFrom, pTo: string);
    /// <summary>RequestedNumber takes a sequence and TABLE.COLUMN of an identity column, and refuses everything else.</summary>
    [Test] procedure RequestsAreChecked;
  end;

  /// <summary>The key text of a _CLIENT unit.</summary>
  [TestFixture]
  [Category('v312orm')]
  TDLV312OrmKeys = class
  strict private
    FRig: TOrmRig;
    procedure ClientUnits;
    procedure ToOldKey(const pTable, pMore: string);
    function KeyLine(const pTable: string): string;
  public
    /// <summary>A repository with a table for each key type, and their client units.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The units compile and send the key of each type, whatever decimal separator the computer has.</summary>
    [Test] procedure EveryKeyTypeIsSent;
    /// <summary>update-orm renews a region CL-KEY of 2.10 or older that has %s for a Byte, which fails at run time.</summary>
    [Test] procedure OldByteKeyIsRenewed;
    /// <summary>Control: the same region with a line of its own stays, and so does %s for a key that never had it.</summary>
    [Test] procedure ControlHandKeyStays;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Paths, DLT.T3s1.Common, DLT.T4ds1.Common, DLT.V270ormbin27.Common, DLT.V312orm.Numbers;

const
  REPO = 'n.dlrepo';
  UNITS = 'orm';
  RUNS = 'runs';
  SCRIPT = 'numbers.sql';
  OLD_UNIT = UNITS + '\uUSUAL_SEQ_SERVER.PAS';
  NOT_FETCHED = 'before the command has fetched it';
  REPAIRED = 'NextID, line ';

{ TDLV312OrmNextId }

procedure TDLV312OrmNextId.Setup;
begin
  FRig:= TOrmRig.Create('v312nextid', FIXTURE_312);
  FRig.NewRepository(REPO, SCRIPT);
end;

procedure TDLV312OrmNextId.TearDown;
begin
  FreeAndNil(FRig);
end;

{ new units, and the server unit of USUAL_SEQ in the old form }
procedure TDLV312OrmNextId.OldUnits;
begin
  FRig.Generate(REPO, UNITS);
  FRig.Fx.Put(OLD_UNIT, FRig.Fx.Text('OldNumber_SERVER.pas'));
end;

function TDLV312OrmNextId.Update(const pMore: TArray<string>): string;
begin
  var Common: TArray<string>:= ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS)];
  Result:= FRig.Verb(REPO, Common + pMore).Both;
end;

function TDLV312OrmNextId.RunProgram(const pName, pOut: string): string;
begin
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, pName, FRig.Fx.P(UNITS), pOut), 1, SHOWN_LEN));
  Result:= StartOnFirebird(FRig.Fx, pOut, pName, SCRIPT);
end;

procedure TDLV312OrmNextId.OldNumberIsRepaired;
begin
  OldUnits;
  var Old: string:= FRig.Fx.Text(OLD_UNIT);
  Assert.Contains(RunProgram('OldNumber', 'before'), 'EAccessViolation', 'control: the old unit');
  { it is written again only when a unit needs it }
  TFile.Delete(FRig.Fx.P(UNITS + '\uMicNextNumber.PAS'));
  Assert.Contains(Update([]), REPAIRED, 'the preview');
  Assert.AreEqual(Old, FRig.Fx.Text(OLD_UNIT), 'a preview writes nothing');
  var Output: string:= Update(['--apply', '--no-backup', '--run-dir', FRig.Fx.P(RUNS)]);
  Assert.DoesNotContain(Output, NOT_FETCHED);
  var New: string:= FRig.Fx.Text(OLD_UNIT);
  Assert.Contains(New, '      Result:= NextSequence(FThreadStorage, fGenName); // 2. Draw the number in this transaction'#13#10'    finally');
  Assert.DoesNotContain(New, 'CmdNextID.Open');
  Assert.IsTrue(TFile.Exists(FRig.Fx.P(UNITS + '\uMicNextNumber.PAS')), 'the unit of the routine');
  { the program makes its database }
  TFile.Delete(FRig.Fx.P('OldNumber.fdb'));
  Assert.Contains(RunProgram('OldNumber', 'after'), 'ALL OK');
  Assert.Contains(Update([]), '0 new, 0 changed', 'a second run');
  var Folders: TArray<string>:= TDirectory.GetDirectories(FRig.Fx.P(RUNS));
  Assert.AreEqual<Integer>(1, Length(Folders), 'one run');
  FRig.Verb(REPO, ['restore', '--run', Folders[0], '--run-dir', FRig.Fx.P(RUNS), '--apply']);
  Assert.AreEqual(Old, FRig.Fx.Text(OLD_UNIT), 'undone');
end;

procedure TDLV312OrmNextId.JsonNamesTheRepair;
begin
  OldUnits;
  Assert.IsTrue(TRegEx.IsMatch(Update(['--json']), '"number_fixes":\["line \d+: '));
end;

procedure TDLV312OrmNextId.UnitWithoutTableIsRepaired;
const
  OTHER = UNITS + '\uGONE_SERVER.pas';
begin
  FRig.Generate(REPO, UNITS);
  var Old: string:= FRig.Fx.Text('OldNumber_SERVER.pas').Replace('USUAL_SEQ', 'GONE').Replace('// 2. Execute the prepared command', '{ mine }')
    .Replace(#13#10, #10);
  TFile.WriteAllText(FRig.Fx.P(OTHER), Old);
  Update(['--apply', '--no-backup', '--no-manifest']);
  var New: string:= TFile.ReadAllText(FRig.Fx.P(OTHER));
  Assert.DoesNotContain(New, #13, 'the line ends stay');
  Assert.Contains(New, '    try'#10'      { mine }'#10'      Result:= NextSequence(FThreadStorage, fGenName);');
  Assert.IsTrue(TRegEx.IsMatch(New, 'uses[^;]*\buMicNextNumber\b[^;]*;'), 'the uses clause');
  { nothing else changed: without the new lines and the unit in the uses clause it is the old text }
  var Same: string:= New.Replace('{ mine }'#10'      Result:= NextSequence(FThreadStorage, fGenName); // 2. Draw the number in this transaction',
    'CmdNextID.Open; { mine }'#10'      Result:= CmdNextID.Define.Rows[0].GetData(0); // 3. Direct engine access for maximum speed');
  Assert.AreEqual(TRegEx.Replace(Old, '\s+', ''), TRegEx.Replace(TRegEx.Replace(Same, ',\s*uMicNextNumber\b', ''), '\s+', ''));
end;

procedure TDLV312OrmNextId.OtherTablesAreNamed;
begin
  OldUnits;
  var Old: string:= FRig.Fx.Text(OLD_UNIT);
  var Output: string:= Update(['--table', 'OWN_SEQ', '--apply', '--no-backup', '--no-manifest']);
  Assert.Contains(Output, NOT_FETCHED);
  Assert.Contains(Output, 'run update-orm without --table');
  Assert.AreEqual(Old, FRig.Fx.Text(OLD_UNIT));
  Assert.DoesNotContain(Update(['--table', 'USUAL_SEQ', '--apply', '--no-backup', '--no-manifest']), NOT_FETCHED, 'its own table');
  Assert.Contains(FRig.Fx.Text(OLD_UNIT), 'NextSequence(FThreadStorage, fGenName)');
end;

procedure TDLV312OrmNextId.OtherFormIsNamed(const pFrom, pTo: string);
begin
  FRig.Generate(REPO, UNITS);
  var Text: string:= FRig.Fx.Text('OldNumber_SERVER.pas').Replace('USUAL_SEQ', 'GONE');
  Assert.Contains(Text, pFrom);
  Text:= Text.Replace(pFrom, pTo);
  FRig.Fx.Put(UNITS + '\uGONE_SERVER.pas', Text);
  var Output: string:= Update(['--apply', '--no-backup', '--no-manifest']);
  Assert.Contains(Output, NOT_FETCHED);
  Assert.Contains(Output, 'update-orm does not change this form');
  Assert.AreEqual(Text, FRig.Fx.Text(UNITS + '\uGONE_SERVER.pas'));
end;

procedure TDLV312OrmNextId.RequestsAreChecked;
begin
  FRig.Generate(REPO, UNITS);
  Assert.Contains(RunProgram('Requests', 'out'), 'ALL OK');
end;

{ TDLV312OrmKeys }

procedure TDLV312OrmKeys.Setup;
begin
  FRig:= TOrmRig.Create('v312keys', FIXTURE_312);
  FRig.NewRepository(REPO, 'keys.sql');
  { a type set by hand; no column gets it by itself }
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET VAR_TYPE = ''Byte'', FIELD_AS_TYPE = ''AsByte'' WHERE TABLE_NAME = ''K_BYTE'' ' +
    'AND FIELD_NAME = ''ID'''));
  ClientUnits;
end;

procedure TDLV312OrmKeys.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV312OrmKeys.ClientUnits;
begin
  var Dir: string:= FRig.Fx.P(UNITS);
  TDirectory.CreateDirectory(Dir);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fieldrepo\ormgen'), '*.pas') do
    TFile.Copy(FileName, TPath.Combine(Dir, TPath.GetFileName(FileName)));
  TFile.Copy(FRig.Fx.P('uPipeClientConnection.pas'), TPath.Combine(Dir, 'uPipeClientConnection.pas'), {overwrite=}True);
  var Common: TArray<string>:= ['--code-dir', Dir, '--stream-form', 'both', '--no-manifest', '--no-backup', '--apply'];
  FRig.Verb(REPO, ['gen-orm'] + Common);
  FRig.Verb(REPO, ['gen-dataservice', '--server-dir', Dir, '--client-dir', Dir] + Common);
end;

{ the region as up to 2.10: no hash in the marker, %s; pMore is a line behind it }
procedure TDLV312OrmKeys.ToOldKey(const pTable, pMore: string);
begin
  var FileName: string:= UNITS + '\u' + pTable + '_CLIENT.PAS';
  var New: string:= FRig.Fx.Text(FileName);
  var Old: string:= TRegEx.Replace(New, '(\{\$REGION ''DB-RAD CL-KEY)[^'']*''\}', '$1''}').Replace('TABLE=' + pTable + '|ID=%d', 'TABLE=' + pTable + '|ID=%s');
  if pMore <> '' then
    Old:= Old.Replace('{$ENDREGION ''DB-RAD CL-KEY''}', pMore + #13#10'{$ENDREGION ''DB-RAD CL-KEY''}');
  Assert.Contains(Old, '{$REGION ''DB-RAD CL-KEY''}');
  Assert.Contains(Old, 'TABLE=' + pTable + '|ID=%s');
  FRig.Fx.Put(FileName, Old);
end;

function TDLV312OrmKeys.KeyLine(const pTable: string): string;
begin
  Result:= TRegEx.Match(FRig.Fx.Text(UNITS + '\u' + pTable + '_CLIENT.PAS'), 'TABLE=' + pTable + '\|ID=%\w').Value;
end;

procedure TDLV312OrmKeys.EveryKeyTypeIsSent;
begin
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'ClientKeys', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartProgram(FRig.Fx, 'out', 'ClientKeys', []), 'ALL OK');
end;

procedure TDLV312OrmKeys.OldByteKeyIsRenewed;
begin
  ToOldKey('K_BYTE', '');
  Assert.AreEqual('TABLE=K_BYTE|ID=%s', KeyLine('K_BYTE'));
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--client-dir', FRig.Fx.P(UNITS), '--no-backup', '--no-manifest',
    '--apply']).Both;
  Assert.AreEqual('TABLE=K_BYTE|ID=%d', KeyLine('K_BYTE'), Copy(Output, 1, SHOWN_LEN));
end;

procedure TDLV312OrmKeys.ControlHandKeyStays;
begin
  ToOldKey('K_BYTE', '  Tag:= 1;');
  ToOldKey('K_INT', '');
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--client-dir', FRig.Fx.P(UNITS)]).Both;
  Assert.Contains(Output, 'uK_BYTE_CLIENT.PAS: REFUSED region CL-KEY');
  Assert.Contains(Output, 'uK_INT_CLIENT.PAS: REFUSED region CL-KEY');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312OrmNextId);
  TDUnitX.RegisterTestFixture(TDLV312OrmKeys);

end.