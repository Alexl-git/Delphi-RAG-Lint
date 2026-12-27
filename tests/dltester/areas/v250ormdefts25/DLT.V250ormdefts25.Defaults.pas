unit DLT.V250ormdefts25.Defaults;

/// <summary>2.5 lane ORMDEFTS25: region 3 (Initialize) of a generated ORM unit writes a date / time / timestamp default as a
/// constant that does not depend on the Windows date format.</summary>
/// <remarks>
/// <para>2.4.0 wrote StrToSQLTimeStamp('1899-12-30 00:00:00') / StrToDateTime('1899-12-30', FormatSettings): the unit compiled and
/// Create raised EConvertError under every date format but yyyy-mm-dd. A DATE '..' / TIME '..' default did not compile.</para>
/// <para>One table per shape is generated from a DDL script; a probe program compiled with dcc64 against the ORM stubs of
/// tests\fieldrepo\ormgen creates one object per table under four date formats (FormatSettings of the child process only) and saves /
/// loads the timestamp tables on a private embedded Firebird 4. Scratch folders are TC4Fx, deleted in TearDownFixture. Category
/// v250ormdefts25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step or the probe build fails.</summary>
  EOrmDefTs25Setup = class(Exception);

  /// <summary>Date / time / timestamp defaults of region 3 (lane ORMDEFTS25).</summary>
  [TestFixture]
  [Category('v250ormdefts25')]
  TDLV250OrmDefTs25 = class
  strict private
    FSetupError: string;
    FGen: TC4Fx;
    FUpdated: string;
    FProbe: string;
    FHasFirebird: Boolean;
    { the expression region 3 assigns to column C of pTable }
    function DefaultOf(const pTable: string): string;
    procedure RunUpdate;
    procedure RunProbe;
    procedure RunScenarios;
  public
    /// <summary>Generates the units, updates one of them without an index and runs the probe; an error is kept in FSetupError and
    /// each test asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>A quoted ISO default, with or without the keyword TIMESTAMP / DATE / TIME, from the domain or the column, is a constant:
    /// 0 for the none-date 1899-12-30, else EncodeDate / EncodeTime; a timestamp wraps it in DateTimeToSQLTimeStamp.</summary>
    [Test] procedure IsoDefaultIsAConstant;
    /// <summary>Control: CURRENT_TIMESTAMP, 'NOW' and no default start as NullSQLTimeStamp / 0, as before.</summary>
    [Test] procedure ServerSideAndMissingDefaultsAreUnchanged;
    /// <summary>Control: a literal with a two-digit year ('01/02/26', its century depends on the server's date) keeps the StrToDateTime line.</summary>
    [Test] procedure NonIsoLiteralIsUnchanged;
    /// <summary>update-orm without an index adds System.SysUtils to a unit that lacks it when the new default of region 3 calls EncodeDate.</summary>
    [Test] procedure UpdateWithoutIndexAddsSysUtils;
    /// <summary>The probe compiles, and every object starts with the value of its default under en-US, en-GB, de-DE and sv-SE.</summary>
    [Test] procedure CreateGivesTheDefaultUnderEveryDateFormat;
    /// <summary>A timestamp default is saved and loaded back unchanged (embedded Firebird 4; passes as SKIP when none is installed).</summary>
    [Test] procedure TimestampDefaultSurvivesSaveAndLoad;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

type
  { one table: the type and default of column C, the expression of region 3, the value Create gives ('' = not probed) }
  TShape = record
    Table: string;
    Column: string;
    Expression: string;
    Value: string;
  end;

const
  REPO = 'r.dlrepo';
  MSG_LEN = 900;
  PROBE_TIMEOUT_MS = 60000;
  UPD_TABLE = 'UPD25';
  FORMATS: array [0 .. 3] of string = ('en-US', 'en-GB', 'de-DE', 'sv-SE');
  NONE_VALUE = '1899-12-30 00:00:00.000';
  DOMAINS = 'CREATE DOMAIN D_DATE AS DATE DEFAULT ''1899-12-30'' NOT NULL;' + #13#10 +
    'CREATE DOMAIN D_DATETIME AS TIMESTAMP DEFAULT ''1899-12-30 00:00:00'' NOT NULL;' + #13#10;
  ISO_SHAPES: array [0 .. 11] of TShape = (
    (Table: 'DOMTS'; Column: 'D_DATETIME'; Expression: 'DateTimeToSQLTimeStamp(0)'; Value: NONE_VALUE),
    (Table: 'COLTS'; Column: 'D_DATETIME DEFAULT ''1899-12-30 00:00:00'' NOT NULL'; Expression: 'DateTimeToSQLTimeStamp(0)'; Value: NONE_VALUE),
    (Table: 'REALTS'; Column: 'TIMESTAMP DEFAULT ''2026-01-02 03:04:05'''; Expression: 'DateTimeToSQLTimeStamp(EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 0))'; Value: '2026-01-02 03:04:05.000'),
    (Table: 'REALMS'; Column: 'TIMESTAMP DEFAULT ''2026-01-02 03:04:05.1230'''; Expression: 'DateTimeToSQLTimeStamp(EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 123))'; Value: '2026-01-02 03:04:05.123'),
    (Table: 'OLDTS'; Column: 'TIMESTAMP DEFAULT ''1899-12-28 06:00:00'''; Expression: 'DateTimeToSQLTimeStamp(EncodeDate(1899, 12, 28) - EncodeTime(6, 0, 0, 0))'; Value: '1899-12-28 06:00:00.000'),
    (Table: 'KWTS'; Column: 'TIMESTAMP DEFAULT TIMESTAMP ''1899-12-30 00:00:00'''; Expression: 'DateTimeToSQLTimeStamp(0)'; Value: NONE_VALUE),
    (Table: 'DOMDATE'; Column: 'D_DATE'; Expression: '0'; Value: NONE_VALUE),
    (Table: 'REALDATE'; Column: 'DATE DEFAULT ''2026-01-02'''; Expression: 'EncodeDate(2026, 1, 2)'; Value: '2026-01-02 00:00:00.000'),
    (Table: 'COLTIME'; Column: 'TIME DEFAULT ''08:30:15'''; Expression: 'EncodeTime(8, 30, 15, 0)'; Value: '1899-12-30 08:30:15.000'),
    (Table: 'KWDATE'; Column: 'DATE DEFAULT DATE ''1899-12-30'''; Expression: '0'; Value: NONE_VALUE),
    (Table: 'KWTIME'; Column: 'TIME DEFAULT TIME ''08:30:15'''; Expression: 'EncodeTime(8, 30, 15, 0)'; Value: '1899-12-30 08:30:15.000'),
    (Table: 'ZEROTIME'; Column: 'TIME DEFAULT ''00:00:00'''; Expression: '0'; Value: NONE_VALUE));
  OTHER_SHAPES: array [0 .. 5] of TShape = (
    (Table: 'CURTS'; Column: 'TIMESTAMP DEFAULT CURRENT_TIMESTAMP'; Expression: 'NullSQLTimeStamp'),
    (Table: 'NOWTS'; Column: 'TIMESTAMP DEFAULT ''NOW'''; Expression: 'NullSQLTimeStamp'),
    (Table: 'NOTS'; Column: 'TIMESTAMP'; Expression: 'NullSQLTimeStamp'),
    (Table: 'NODATE'; Column: 'DATE'; Expression: '0'),
    (Table: 'NOTIME'; Column: 'TIME'; Expression: '0'),
    (Table: 'USDATE'; Column: 'DATE DEFAULT ''01/02/26'''; Expression: 'StrToDateTime(''01/02/26'', FormatSettings)'));
  SAVE_TABLES: array [0 .. 3] of string = ('DOMTS', 'COLTS', 'REALTS', 'REALMS');
  PROBE_HEAD = 'program P25;' + #13#10 + '{$APPTYPE CONSOLE}' + #13#10 + 'uses' + #13#10 + '  System.SysUtils, Data.SqlTimSt, IuMicObject, uOrmTestDb%s;' + #13#10 +
    'function S(const V: TSQLTimeStamp): string; overload;' + #13#10 +
    'begin Result:= Format(''%%.4d-%%.2d-%%.2d %%.2d:%%.2d:%%.2d.%%.3d'', [V.Year, V.Month, V.Day, V.Hour, V.Minute, V.Second, V.Fractions]); end;' + #13#10 +
    'function S(const V: TDateTime): string; overload;' + #13#10 +
    'begin Result:= FormatDateTime(''yyyy-mm-dd hh:nn:ss.zzz'', V, TFormatSettings.Invariant); end;' + #13#10 +
    'var F: string; Id: Integer = 0;' + #13#10;
  PROBE_CREATE = 'procedure C%0:s;' + #13#10 + 'var O: Imc%0:s;' + #13#10 + 'begin' + #13#10 +
    '  try O:= Tmc%0:s.Create(nil); Writeln(''%0:s|'', F, ''|'', S(O.C));' + #13#10 +
    '  except on E: Exception do Writeln(''%0:s|'', F, ''|'', E.ClassName, '' '', E.Message); end;' + #13#10 + 'end;' + #13#10;
  PROBE_SAVE = 'procedure S%0:s;' + #13#10 + 'var O, L: Imc%0:s; D: IDataService<Imc%0:s>;' + #13#10 + 'begin' + #13#10 +
    '  try' + #13#10 + '    Inc(Id); O:= Tmc%0:s.Create(nil); O.ID:= Id; D:= TDataService_%0:s_SERVER.Create(OrmTestThreadStorage, OrmTestLog);' + #13#10 +
    '    if not D.Save(O) then raise Exception.Create(''Save = False'');' + #13#10 +
    '    L:= Tmc%0:s.Create(nil); L.C:= NullSQLTimeStamp; L.ID:= Id;' + #13#10 +
    '    if not D.Load(L) then raise Exception.Create(''Load = False'');' + #13#10 + '    Writeln(''SAVE %0:s|'', F, ''|'', S(L.C));' + #13#10 +
    '  except on E: Exception do Writeln(''SAVE %0:s|'', F, ''|'', E.ClassName, '' '', E.Message); end;' + #13#10 + 'end;' + #13#10;
  STUB_DIR = 'tests\fieldrepo\ormgen';

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmDefTs25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

function TableDdl(const pTable, pColumn: string): string;
begin
  Result:= Format('CREATE TABLE %0:s (ID INTEGER NOT NULL, C %1:s, CONSTRAINT PK_%0:s PRIMARY KEY (ID));', [pTable, pColumn]) + #13#10;
end;

function AllDdl: string;
begin
  Result:= DOMAINS;
  for var S: TShape in ISO_SHAPES do
    Result:= Result + TableDdl(S.Table, S.Column);  // dl:ok concat-in-loop@e45b -- REVIEWED 2026-12-23 v250 ORMDEFTS25: a 20-line fixture script
  for var S: TShape in OTHER_SHAPES do
    Result:= Result + TableDdl(S.Table, S.Column);  // dl:ok concat-in-loop@e45b -- REVIEWED 2026-12-23 v250 ORMDEFTS25: a 20-line fixture script
end;

{ a new repository pRepo seeded from pSqlFile }
procedure Seed(pFx: TC4Fx; const pRepo, pSqlFile: string);
begin
  Check(TT3.Go(pFx, ['repo', 'init', '--repo', pFx.P(pRepo)]), 'repo init ' + pRepo);
  Check(TT3.Go(pFx, ['repo', 'seed-fb', '--ddl', pFx.P(pSqlFile), '--repo', pFx.P(pRepo), '--apply']), 'repo seed-fb ' + pRepo);
end;

procedure GenOrm(pFx: TC4Fx; const pRepo, pDir: string);
begin
  TDirectory.CreateDirectory(pFx.P(pDir));
  Check(TT3.Go(pFx, ['repo', 'gen-orm', '--stream-form', 'both', '--repo', pFx.P(pRepo), '--code-dir', pFx.P(pDir), '--apply', '--no-backup', '--no-manifest']),
    'gen-orm ' + pDir);
end;

function ImplUses(const pText: string): string;
begin
  Result:= TRegEx.Match(pText, '(?is)\bimplementation\s+uses\b([^;]*);').Value;
end;

function RegionThree(const pText: string): string;
begin
  Result:= TRegEx.Match(pText, '\{\$REGION ''DB-RAD 3[^'']*''\}(.*?)\{\$ENDREGION', [roSingleLine]).Value;
end;

function TDLV250OrmDefTs25.DefaultOf(const pTable: string): string;
begin
  var M: TMatch:= TRegEx.Match(RegionThree(FGen.Text('orm\u' + pTable + '.PAS')), '(?:fC\s*:=\s*(?!C_DEFAULT)|const C_DEFAULT: \w+ = )([^\r\n]*);');
  Result:= if M.Success then M.Groups[1].Value else '(no line)';
end;

{ a unit generated while the column had no default, then update-orm (no --db) from a repository where it has one }
procedure TDLV250OrmDefTs25.RunUpdate;
begin
  FGen.Put('u1.sql', TableDdl(UPD_TABLE, 'TIMESTAMP'));
  FGen.Put('u2.sql', TableDdl(UPD_TABLE, 'TIMESTAMP DEFAULT ''2026-01-02 03:04:05'''));
  Seed(FGen, 'u1.dlrepo', 'u1.sql');
  Seed(FGen, 'u2.dlrepo', 'u2.sql');
  GenOrm(FGen, 'u1.dlrepo', 'upd');
  { as a unit generated before 2.3 (region 5 names EConvertError since) or kept by hand: no System.SysUtils }
  var Old: string:= TRegEx.Replace(FGen.Text('upd\u' + UPD_TABLE + '.PAS'), ',\s*System\.SysUtils(?=;)', '');
  if ImplUses(Old).Contains('System.SysUtils') or (ImplUses(Old) = '') then
    raise EOrmDefTs25Setup.Create('fixture: no implementation uses clause without System.SysUtils: ' + ImplUses(Old));
  FGen.Put('upd\u' + UPD_TABLE + '.PAS', Old);
  Check(TT3.Go(FGen, ['repo', 'update-orm', '--repo', FGen.P('u2.dlrepo'), '--code-dir', FGen.P('upd'), '--apply', '--no-backup',
    '--no-manifest']), 'update-orm');
  FUpdated:= FGen.Text('upd\u' + UPD_TABLE + '.PAS');
end;

procedure TDLV250OrmDefTs25.RunProbe;
begin
  if not TT4eDcc.Available then
    raise EOrmDefTs25Setup.Create('no compiler: ' + T4E_RSVARS);
  var Work: string:= FGen.P('probe');
  TDirectory.CreateDirectory(Work);
  var Embed: string:= TT4eDcc.FirebirdEmbed(FGen.P('fbembed'));
  FHasFirebird:= Embed <> '';
  var UsesText: string:= '';
  var Body: string:= '';
  var Calls: string:= '';
  for var S: TShape in ISO_SHAPES do
  begin
    UsesText:= UsesText + Format(', i%0:s, u%0:s', [S.Table]);  // dl:ok concat-in-loop@a47b -- REVIEWED 2026-12-23 v250 ORMDEFTS25: twelve lines of a probe program
    Body:= Body + Format(PROBE_CREATE, [S.Table]);  // dl:ok concat-in-loop@20da -- REVIEWED 2026-12-23 v250 ORMDEFTS25: twelve lines of a probe program
    Calls:= Calls + ' C' + S.Table + ';';  // dl:ok concat-in-loop@b46c -- REVIEWED 2026-12-23 v250 ORMDEFTS25: twelve lines of a probe program
  end;
  for var T: string in SAVE_TABLES do
  begin
    UsesText:= UsesText + Format(', u%s_SERVER', [T]);  // dl:ok concat-in-loop@04b0 -- REVIEWED 2026-12-23 v250 ORMDEFTS25: four lines of a probe program
    Body:= Body + Format(PROBE_SAVE, [T]);  // dl:ok concat-in-loop@2416 -- REVIEWED 2026-12-23 v250 ORMDEFTS25: four lines of a probe program
    if FHasFirebird then
      Calls:= Calls + ' S' + T + ';';  // dl:ok concat-in-loop@8fef -- REVIEWED 2026-12-23 v250 ORMDEFTS25: four lines of a probe program
  end;
  FGen.Put('probe\P25.dpr', Format(PROBE_HEAD, [UsesText]) + Body + 'begin' + #13#10 + '  for F in [''' + string.Join(''', ''', FORMATS) +
    '''] do' + #13#10 + '  begin' + #13#10 + '    FormatSettings:= TFormatSettings.Create(F);' + #13#10 + '   ' + Calls + #13#10 + '  end;' + #13#10 +
    'end.' + #13#10);
  var Search: string:= FGen.P('orm') + ';' + FGen.P('srv') + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'P25.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmDefTs25Setup.Create('dcc64 P25: ' + RightStr(Build, MSG_LEN));
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnvironmentVariable('FIREBIRD', PChar(Embed));
  SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(Embed, 'fbclient.dll')));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(FGen.P('probe.fdb')));
  SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FGen.P('t.sql')));
  try
    var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'bin\P25.exe'), [], Work, PROBE_TIMEOUT_MS);
    FProbe:= R.Both;
    Check(R, 'P25');
  finally
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
  end;
end;

procedure TDLV250OrmDefTs25.RunScenarios;
begin
  FGen:= TC4Fx.Create('v250ormdefts25');
  FGen.Put('t.sql', AllDdl);
  Seed(FGen, REPO, 't.sql');
  GenOrm(FGen, REPO, 'orm');
  TDirectory.CreateDirectory(FGen.P('srv'));
  TDirectory.CreateDirectory(FGen.P('cli'));
  Check(TT3.Go(FGen, ['repo', 'gen-dataservice', '--repo', FGen.P(REPO), '--server-dir', FGen.P('srv'), '--client-dir', FGen.P('cli'),
    '--code-dir', FGen.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice');
  RunUpdate;
end;

procedure TDLV250OrmDefTs25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMDEFTS25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
  if FSetupError <> '' then
    Exit;
  try
    RunProbe;
  except  // dl:ok try-except-swallowed@c397 -- REVIEWED 2026-12-23 v250 ORMDEFTS25: not swallowed: the two probe tests compare FProbe line by line and show it
    on E: Exception do
      FProbe:= E.ClassName + ': ' + E.Message + #13#10 + FProbe;
  end;
end;

procedure TDLV250OrmDefTs25.TearDownFixture;
begin
  FreeAndNil(FGen);
end;

procedure TDLV250OrmDefTs25.IsoDefaultIsAConstant;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var S: TShape in ISO_SHAPES do
    Assert.AreEqual(S.Expression, DefaultOf(S.Table), False, S.Table + ': ' + S.Column);
end;

procedure TDLV250OrmDefTs25.ServerSideAndMissingDefaultsAreUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var S: TShape in OTHER_SHAPES do
    if S.Table <> 'USDATE' then
      Assert.AreEqual(S.Expression, DefaultOf(S.Table), False, S.Table + ': ' + S.Column);
end;

procedure TDLV250OrmDefTs25.NonIsoLiteralIsUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(OTHER_SHAPES[High(OTHER_SHAPES)].Expression, DefaultOf('USDATE'), False);
end;

procedure TDLV250OrmDefTs25.UpdateWithoutIndexAddsSysUtils;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(RegionThree(FUpdated), 'EncodeDate(2026, 1, 2)', 'region 3');
  Assert.Contains(ImplUses(FUpdated), 'System.SysUtils', 'implementation uses');
end;

procedure TDLV250OrmDefTs25.CreateGivesTheDefaultUnderEveryDateFormat;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var F: string in FORMATS do
    for var S: TShape in ISO_SHAPES do
      Assert.Contains(FProbe, S.Table + '|' + F + '|' + S.Value + #13#10, S.Table + ' under ' + F + ': ' + Copy(FProbe, 1, MSG_LEN));
end;

procedure TDLV250OrmDefTs25.TimestampDefaultSurvivesSaveAndLoad;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if not FHasFirebird and not FProbe.Contains('dcc64') then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var F: string in FORMATS do
    for var S: TShape in ISO_SHAPES do
      if MatchText(S.Table, SAVE_TABLES) then
        Assert.Contains(FProbe, 'SAVE ' + S.Table + '|' + F + '|' + S.Value + #13#10, S.Table + ' under ' + F + ': ' + RightStr(FProbe, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmDefTs25);

end.
