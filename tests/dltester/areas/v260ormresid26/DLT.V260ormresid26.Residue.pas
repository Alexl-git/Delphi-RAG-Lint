unit DLT.V260ormresid26.Residue;

/// <summary>2.6 lane ORMRESID26: a generated Save of a TIMESTAMP WITH TIME ZONE column compiles in the current save form, and a date
/// default in one of Firebird's other numeric notations is a constant that does not depend on the Windows date format.</summary>
/// <remarks>
/// <para>2.5 wrote QRYSave.Params[n].Value:= Obj.X for the offset record (E2010 in the user's unit) and
/// StrToDateTime('01/02/2026', FormatSettings), which is 2 January under en-US and 1 February under en-GB.</para>
/// <para>The units are generated from a DDL script. The probe, compiled with dcc64 against the ORM stubs of tests\fieldrepo\ormgen,
/// creates one object per table under four date formats and prints what a private embedded Firebird 4 stores for the same default. The
/// scratch folder is a TC4Fx, deleted in TearDownFixture. Category v260ormresid26.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step or the probe build fails.</summary>
  EOrmResid26Setup = class(Exception);

  /// <summary>Offset columns in the current save form and non-ISO date defaults (lane ORMRESID26).</summary>
  [TestFixture]
  [Category('v260ormresid26')]
  TDLV260OrmResid26 = class
  strict private
    FSetupError: string;
    FGen: TC4Fx;
    FProbe: string;
    FHasFirebird: Boolean;
    { the expression region 3 assigns to column C of pTable }
    function DefaultOf(const pTable: string): string;
    procedure RunProbe;
    procedure RunScenarios;
  public
    /// <summary>Generates the units and runs the probe; an error is kept and each test asserts there is none.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>--save-form current binds a TIMESTAMP WITH TIME ZONE column with AsSQLTimeStampOffset, and clears the parameter of an
    /// unset value, as it does for a TIMESTAMP column.</summary>
    [Test] procedure CurrentSaveFormBindsTheOffset;
    /// <summary>Control: the other columns of the current save form keep .Value. The legacy form stores an unset value as NULL too (2.11).</summary>
    [Test] procedure OtherSaveLinesAreUnchanged;
    /// <summary>The current-form Save compiles, and an offset value is saved and loaded back with its offset.</summary>
    [Test] procedure OffsetSurvivesSaveAndLoad;
    /// <summary>'m/d/yyyy', 'm-d-yyyy', 'd.m.yyyy' and 'yyyy/m/d', 'yyyy.m.d' defaults are EncodeDate constants.</summary>
    [Test] procedure NumericNotationsAreConstants;
    /// <summary>Create gives the value Firebird stores for the same default, under en-US, en-GB, de-DE and sv-SE.</summary>
    [Test] procedure CreateAgreesWithFirebird;
    /// <summary>Control: a two-digit year (its century depends on the server's current date) and a date that does not exist are no constant.</summary>
    [Test] procedure AmbiguousLiteralsAreUnchanged;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

type
  { one table: type of column C, its default literal, the expression of region 3 }
  TShape = record
    Table: string;
    ColType: string;
    Literal: string;
    Expression: string;
  end;

const
  REPO = 'r.dlrepo';
  MSG_LEN = 900;
  PROBE_TIMEOUT_MS = 60000;
  FORMATS: array [0 .. 3] of string = ('en-US', 'en-GB', 'de-DE', 'sv-SE');
  OFFSET_TABLE = 'OFFTAB';
  OFFSET_DDL = 'CREATE TABLE OFFTAB (ID INTEGER NOT NULL, C TIMESTAMP WITH TIME ZONE, N INTEGER, CONSTRAINT PK_OFFTAB PRIMARY KEY (ID));' + #13#10;
  SHAPES: array [0 .. 6] of TShape = (
    (Table: 'USD'; ColType: 'DATE'; Literal: '01/02/2026'; Expression: 'EncodeDate(2026, 1, 2)'),
    (Table: 'USDASH'; ColType: 'DATE'; Literal: '01-02-2026'; Expression: 'EncodeDate(2026, 1, 2)'),
    (Table: 'DOTD'; ColType: 'DATE'; Literal: '01.02.2026'; Expression: 'EncodeDate(2026, 2, 1)'),
    (Table: 'YSLASH'; ColType: 'DATE'; Literal: '2026/01/02'; Expression: 'EncodeDate(2026, 1, 2)'),
    (Table: 'YDOT'; ColType: 'DATE'; Literal: '2026.01.02'; Expression: 'EncodeDate(2026, 1, 2)'),
    (Table: 'USTS'; ColType: 'TIMESTAMP'; Literal: '01/02/2026 08:30:15'; Expression: 'DateTimeToSQLTimeStamp(EncodeDate(2026, 1, 2) + EncodeTime(8, 30, 15, 0))'),
    (Table: 'DOTTS'; ColType: 'TIMESTAMP'; Literal: '31.12.2026 23:59'; Expression: 'DateTimeToSQLTimeStamp(EncodeDate(2026, 12, 31) + EncodeTime(23, 59, 0, 0))'));
  UNCHANGED: array [0 .. 1] of TShape = (
    (Table: 'YY2'; ColType: 'DATE'; Literal: '01/02/26'; Expression: 'StrToDateTime(''01/02/26'', FormatSettings)'),
    (Table: 'NOTADAY'; ColType: 'DATE'; Literal: '13/40/2026'; Expression: 'StrToDateTime(''13/40/2026'', FormatSettings)'));
  PROBE_HEAD = 'program P26;' + #13#10 + '{$APPTYPE CONSOLE}' + #13#10 + 'uses' + #13#10 +
    '  System.SysUtils, Data.SqlTimSt, FireDAC.Stan.Param, IuMicObject, uOrmTestDb, iOFFTAB, uOFFTAB, uOFFTAB_SERVER%s;' + #13#10 +
    'function S(const V: TSQLTimeStamp): string; overload;' + #13#10 +
    'begin Result:= FormatDateTime(''yyyy-mm-dd hh:nn:ss'', SQLTimeStampToDateTime(V), TFormatSettings.Invariant); end;' + #13#10 +
    'function S(const V: TDateTime): string; overload;' + #13#10 +
    'begin Result:= FormatDateTime(''yyyy-mm-dd hh:nn:ss'', V, TFormatSettings.Invariant); end;' + #13#10 +
    'var F: string;' + #13#10 +
    'procedure Stored(const pTable, pSql: string);' + #13#10 + 'begin' + #13#10 +
    '  try Writeln(''FB '', pTable, ''|'', S(TDateTime(OrmTestThreadStorage.GetDataBase.ExecSQLScalar(pSql))));' + #13#10 +
    '  except on E: Exception do Writeln(''FB '', pTable, ''|'', E.ClassName, '' '', E.Message); end;' + #13#10 + 'end;' + #13#10 +
    'procedure Offset;' + #13#10 + 'var O, L: ImcOFFTAB; D: IDataService<ImcOFFTAB>; V: TSQLTimeStampOffset;' + #13#10 + 'begin' + #13#10 +
    '  try' + #13#10 +
    '    V:= DateTimeToSQLTimeStampOffset(EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0), -5, 0);' + #13#10 +
    '    O:= TmcOFFTAB.Create(nil); O.ID:= 1; O.C:= V; O.N:= 7;' + #13#10 +
    '    D:= TDataService_OFFTAB_SERVER.Create(OrmTestThreadStorage, OrmTestLog);' + #13#10 +
    '    if not D.Save(O) then raise Exception.Create(''Save = False'');' + #13#10 +
    '    L:= TmcOFFTAB.Create(nil); L.ID:= 1;' + #13#10 +
    '    if not D.Load(L) then raise Exception.Create(''Load = False'');' + #13#10 +
    '    Writeln(''OFFSET|'', L.C.Year, ''-'', L.C.Month, ''-'', L.C.Day, '' '', L.C.Hour, '':'', L.C.Minute, '' '', L.C.TimeZoneHour, ''|'', L.N);' + #13#10 +
    '  except on E: Exception do Writeln(''OFFSET|'', E.ClassName, '' '', E.Message); end;' + #13#10 + 'end;' + #13#10;
  PROBE_CREATE = 'procedure C%0:s;' + #13#10 + 'var O: Imc%0:s;' + #13#10 + 'begin' + #13#10 +
    '  try O:= Tmc%0:s.Create(nil); Writeln(''%0:s|'', F, ''|'', S(O.C));' + #13#10 +
    '  except on E: Exception do Writeln(''%0:s|'', F, ''|'', E.ClassName, '' '', E.Message); end;' + #13#10 + 'end;' + #13#10;
  STUB_DIR = 'tests\fieldrepo\ormgen';

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmResid26Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

function TableDdl(const pShape: TShape): string;
begin
  Result:= Format('CREATE TABLE %0:s (ID INTEGER NOT NULL, C %1:s DEFAULT ''%2:s'', CONSTRAINT PK_%0:s PRIMARY KEY (ID));',
    [pShape.Table, pShape.ColType, pShape.Literal]) + #13#10;
end;

function AllDdl: string;
begin
  Result:= OFFSET_DDL;
  for var S: TShape in SHAPES do
    Result:= Result + TableDdl(S);  // dl:ok concat-in-loop@0f80 -- REVIEWED 2026-12-23 v260 ORMRESID26: a ten-line fixture script
  for var S: TShape in UNCHANGED do
    Result:= Result + TableDdl(S);  // dl:ok concat-in-loop@0f80 -- REVIEWED 2026-12-23 v260 ORMRESID26: a ten-line fixture script
end;

function TDLV260OrmResid26.DefaultOf(const pTable: string): string;
begin
  var Region: string:= TRegEx.Match(FGen.Text('orm\u' + pTable + '.PAS'), '\{\$REGION ''DB-RAD 3[^'']*''\}(.*?)\{\$ENDREGION', [roSingleLine]).Value;
  var M: TMatch:= TRegEx.Match(Region, '(?:fC\s*:=\s*(?!C_DEFAULT)|const C_DEFAULT: \w+ = )([^\r\n]*);');
  { a real date is a named constant (const C_DEFAULT: TDateTime = EncodeDate(...); fC:= C_DEFAULT) }
  Result:= if M.Success then M.Groups[1].Value else '(no line)';
end;

{ column OFFTAB.C as a live import stores a TIMESTAMP WITH TIME ZONE column; seed-fb --ddl stored a plain TIMESTAMP before 2.6 }
procedure MakeOffsetColumn(const pRepo: string);
begin
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  try
    Conn.DriverName:= 'SQLite';
    Conn.Params.Database:= pRepo;
    Conn.Open;
    Conn.ExecSQL('UPDATE DL_FIELDS_INFO SET FIELD_TYPE = 29, VAR_TYPE = ''TSQLTimeStampOffset'', FIELD_AS_TYPE = ''AsSQLTimeStampOffset'' ' +
      'WHERE TABLE_NAME = ''OFFTAB'' AND FIELD_NAME = ''C''');
    Conn.Close;
  finally
    Conn.Free;
  end;
end;

procedure TDLV260OrmResid26.RunScenarios;

  procedure GenServer(const pDir, pForm: string);
  begin
    TDirectory.CreateDirectory(FGen.P(pDir));
    Check(TT3.Go(FGen, ['repo', 'gen-dataservice', '--repo', FGen.P(REPO), '--server-dir', FGen.P(pDir), '--client-dir', FGen.P('cli'),
      '--code-dir', FGen.P('orm'), '--table', OFFSET_TABLE, '--save-form', pForm, '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice ' + pForm);
  end;

begin
  FGen:= TC4Fx.Create('v260ormresid26');
  FGen.Put('t.sql', AllDdl);
  Check(TT3.Go(FGen, ['repo', 'init', '--repo', FGen.P(REPO)]), 'repo init');
  Check(TT3.Go(FGen, ['repo', 'seed-fb', '--ddl', FGen.P('t.sql'), '--repo', FGen.P(REPO), '--apply']), 'repo seed-fb');
  MakeOffsetColumn(FGen.P(REPO));
  TDirectory.CreateDirectory(FGen.P('orm'));
  TDirectory.CreateDirectory(FGen.P('cli'));
  Check(TT3.Go(FGen, ['repo', 'gen-orm', '--repo', FGen.P(REPO), '--code-dir', FGen.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
  GenServer('srv', 'current');
  GenServer('srvold', 'legacy');
end;

procedure TDLV260OrmResid26.RunProbe;  // dl:ok method-order@86e8 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  if not TT4eDcc.Available then
    raise EOrmResid26Setup.Create('no compiler: ' + T4E_RSVARS);
  var Work: string:= FGen.P('probe');
  TDirectory.CreateDirectory(Work);
  var Embed: string:= TT4eDcc.FirebirdEmbed(FGen.P('fbembed'));
  FHasFirebird:= Embed <> '';
  var UsesText: string:= '';
  var Body: string:= '';
  var Calls: string:= '';
  var Asks: string:= '';
  for var S: TShape in SHAPES do
  begin
    UsesText:= UsesText + Format(', i%0:s, u%0:s', [S.Table]);  // dl:ok concat-in-loop@a47b -- REVIEWED 2026-12-23 v260 ORMRESID26: seven lines of a probe program
    Body:= Body + Format(PROBE_CREATE, [S.Table]);  // dl:ok concat-in-loop@20da -- REVIEWED 2026-12-23 v260 ORMRESID26: seven lines of a probe program
    Calls:= Calls + ' C' + S.Table + ';';  // dl:ok concat-in-loop@b46c -- REVIEWED 2026-12-23 v260 ORMRESID26: seven lines of a probe program
    Asks:= Asks + Format('  Stored(''%0:s'', ''SELECT CAST(CAST(''''%1:s'''' AS %2:s) AS TIMESTAMP) FROM RDB$DATABASE'');', [S.Table, S.Literal, S.ColType]) + #13#10;  // dl:ok concat-in-loop@d885 -- REVIEWED 2026-12-23 v260 ORMRESID26: seven lines of a probe program
  end;
  FGen.Put('probe\P26.dpr', Format(PROBE_HEAD, [UsesText]) + Body + 'begin' + #13#10 + (if FHasFirebird then '  Offset;' + #13#10 + Asks else '') +  // dl:ok duplicate-code@a2fe -- REVIEWED 2026-12-24 SELFLZ26: fixture set-up of one test area; areas share no code but the common units
    '  for F in [''' + string.Join(''', ''', FORMATS) + '''] do' + #13#10 + '  begin' + #13#10 + '    FormatSettings:= TFormatSettings.Create(F);' + #13#10 +
    '   ' + Calls + #13#10 + '  end;' + #13#10 + 'end.' + #13#10);
  var Search: string:= FGen.P('orm') + ';' + FGen.P('srv') + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'P26.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmResid26Setup.Create('dcc64 P26: ' + RightStr(Build, MSG_LEN));
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnvironmentVariable('FIREBIRD', PChar(Embed));
  SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(Embed, 'fbclient.dll')));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(FGen.P('probe.fdb')));
  SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FGen.P('t.sql')));
  try
    var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'bin\P26.exe'), [], Work, PROBE_TIMEOUT_MS);
    FProbe:= R.Both;
    Check(R, 'P26');
  finally
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
  end;
end;

procedure TDLV260OrmResid26.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v260 ORMRESID26: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
  if FSetupError <> '' then
    Exit;
  try
    RunProbe;
  except  // dl:ok try-except-swallowed@c397 -- REVIEWED 2026-12-23 v260 ORMRESID26: not swallowed: the probe tests compare FProbe line by line and show it
    on E: Exception do
      FProbe:= E.ClassName + ': ' + E.Message + #13#10 + FProbe;
  end;
end;

procedure TDLV260OrmResid26.TearDownFixture;
begin
  FreeAndNil(FGen);
end;

{ the parameter lines of a generated Save, for the failure message }
function SaveLines(const pCode: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pCode, '(?im)^.*QrySave\.Params\[.*$') do
    Result:= Result + M.Value.Trim + ' | ';  // dl:ok concat-in-loop@e1ed -- REVIEWED 2026-12-23 v260 ORMRESID26: three lines of a failure message
end;

procedure TDLV260OrmResid26.CurrentSaveFormBindsTheOffset;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Code: string:= FGen.Text('srv\uOFFTAB_SERVER.PAS');
  Assert.IsTrue(TRegEx.IsMatch(Code, '(?i)if p?Obj\.C\.Year = 0 then F?QrySave\.Params\[\d\]\.Clear\s+else F?QrySave\.Params\[\d\]\.AsSQLTimeStampOffset:= p?Obj\.C;'), 'current form: ' + SaveLines(Code));
  Assert.IsFalse(TRegEx.IsMatch(Code, '(?i)\.Value:= p?Obj\.C\b'), '.Value of a record');
end;

procedure TDLV260OrmResid26.OtherSaveLinesAreUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Current: string:= FGen.Text('srv\uOFFTAB_SERVER.PAS');
  Assert.IsTrue(TRegEx.IsMatch(Current, '(?i)F?QrySave\.Params\[\d\]\.Value:= p?Obj\.N\s*;'), 'current form, integer: ' + SaveLines(Current));
  var Legacy: string:= FGen.Text('srvold\uOFFTAB_SERVER.PAS');
  Assert.IsTrue(TRegEx.IsMatch(Legacy, '(?i)if p?Obj\.C\.Year = 0 then F?QrySave\.Params\[\d\]\.Clear\s+else F?QrySave\.Params\[\d\]\.AsSQLTimeStampOffset:= p?Obj\.C\s*;'), 'legacy form, offset: ' + SaveLines(Legacy));
end;

procedure TDLV260OrmResid26.OffsetSurvivesSaveAndLoad;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.DoesNotContain(FProbe, 'dcc64 P26', 'the probe compiles');
  if not FHasFirebird then
    Assert.Pass('SKIP: no Firebird 4 installed');
  Assert.Contains(FProbe, 'OFFSET|2026-1-2 3:4 -5|7' + #13#10, Copy(FProbe, 1, MSG_LEN));
end;

procedure TDLV260OrmResid26.NumericNotationsAreConstants;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var S: TShape in SHAPES do
    Assert.AreEqual(S.Expression, DefaultOf(S.Table), False, S.Table + ': ' + S.Literal);
end;

procedure TDLV260OrmResid26.CreateAgreesWithFirebird;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.DoesNotContain(FProbe, 'dcc64 P26', 'the probe compiles');
  if not FHasFirebird then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var S: TShape in SHAPES do
  begin
    var Stored: string:= TRegEx.Match(FProbe, '(?m)^FB ' + S.Table + '\|(\d{4}-[^\r\n]*)').Value.Replace('FB ' + S.Table + '|', '');
    Assert.AreNotEqual('', Stored, S.Table + ': Firebird gave no value: ' + Copy(FProbe, 1, MSG_LEN));
    for var F: string in FORMATS do
      Assert.Contains(FProbe, S.Table + '|' + F + '|' + Stored + #13#10, S.Table + ' under ' + F + ': ' + RightStr(FProbe, MSG_LEN));
  end;
end;

procedure TDLV260OrmResid26.AmbiguousLiteralsAreUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var S: TShape in UNCHANGED do
    Assert.AreEqual(S.Expression, DefaultOf(S.Table), False, S.Table + ': ' + S.Literal);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmResid26);

end.
