unit DLT.V250ormdatesave25.RoundTrip;

/// <summary>2.5 lane ORMDATESAVE25: a generated _SERVER unit saves and loads DATE and TIME columns, as data and as key.</summary>
/// <remarks>
/// <para>Regions 8A / 9A prepare the query, which types the parameter ftDate / ftTime. Up to 2.4 regions 8 / 9 then wrote
/// .AsDateTime:=, whose setter changes the type to ftDateTime, and FireDAC refused every Save (and every Load by such a key):
/// -338 "Param type changed". Now the line is .Value:=, which keeps the prepared type.</para>
/// <para>fixture\schema.sql.txt seeds one repository from the DDL script and one from a private embedded Firebird 4 database; the
/// units of each are compiled with fixture\DateSave25.dpr.txt and run (insert, update, none date, NULL). Scratch folders are
/// TC4Fx, deleted in TearDownFixture. Category v250ormdatesave25.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step, the scratch database or the probe build fails.</summary>
  EOrmDateSave25Setup = class(Exception);

  /// <summary>DATE / TIME parameters of the generated data services (lane ORMDATESAVE25).</summary>
  [TestFixture]
  [Category('v250ormdatesave25')]
  TDLV250OrmDateSave25 = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FEmbed: string;
    FProbeDdl: string;
    FProbeFb: string;
    FFatNew: string;
    FFatHandLog: string;
    FFatOldLog: string;
    FFatOldExit: Integer;
    FFatOldAfter: string;
    procedure MakeDatabase;
    procedure Generate(const pSource, pSourceArg, pDir: string);
    procedure RunFatUpdate;
    function Probe(const pDir, pDatabase: string): string;
    procedure RunScenarios;
    procedure CheckProbe(const pProbe: string);
  public
    /// <summary>Generates the units from both sources, runs the update-orm scenarios and the two probes; an error is kept in
    /// FSetupError and each test asserts it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;

    /// <summary>Region 9 writes .Value:= for a DATE and a TIME column, and region 8K for a DATE and a TIME key.</summary>
    [Test] procedure DateAndTimeParametersKeepTheirType;
    /// <summary>Control: a TIMESTAMP, a DOUBLE PRECISION and an INTEGER column keep AsSQLTimeStamp, AsFloat and AsInteger.</summary>
    [Test] procedure OtherColumnsAreUnchanged;
    /// <summary>The DDL script and the live database give the same _SERVER units.</summary>
    [Test] procedure BothSourcesGiveTheSameUnits;
    /// <summary>Units from the DDL script: insert, update, none date, NULL (loads as 0, saved as the none date) and Load / Save by
    /// a DATE and a TIME key (embedded Firebird 4; passes as SKIP when none is installed).</summary>
    [Test] procedure RoundTripFromTheDdlScript;
    /// <summary>The same steps with the units generated from the live database, run on that database.</summary>
    [Test] procedure RoundTripFromTheLiveDatabase;
    /// <summary>update-orm writes .Value:= into regions 8 and 9 of a service unit of the older, self-contained shape.</summary>
    [Test] procedure OlderUnitShapeGetsTheSameLines;
    /// <summary>update-orm takes the old .AsDateTime:= line of an unhashed region as generator output: exit 0 with --apply, no REFUSED
    /// line, the region then holds .Value:=.</summary>
    [Test] procedure OldLineIsRegenerated;
    /// <summary>Control: a hand-changed line in the same place (`Obj.C + 1`) is still hand code (REFUSED region 9).</summary>
    [Test] procedure ControlHandLineStaysRefused;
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

const
  FIXTURE = 'tests\dltester\areas\v250ormdatesave25\fixture';
  STUB_DIR = 'tests\fieldrepo\ormgen';
  SCHEMA = 'schema.sql';
  LIVE_DB = 'live.fdb';
  DDL = 'ddl';
  FB = 'fb';
  FAT_DIR = 'fat';
  FAT_UNIT = 'fat\uDKY25_SERVER.PAS';
  MSG_LEN = 1200;
  RUN_TIMEOUT_MS = 60000;
  PAT_HASH = ' hash=[0-9a-f]{16}';
  PAT_VALUE_LINE = '\.Value(:= Obj\.C)\b';
  TABLES: array [0 .. 5] of string = ('DAT25', 'TIM25', 'NON25', 'DKY25', 'TKY25', 'MIX25');
  { a service unit of the older shape: the regions update-orm regenerates, nothing else }
  FAT_TEXT = 'unit uDKY25_SERVER;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'procedure Load;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 8''}' + #13#10 + '    {$ENDREGION ''DB-RAD 8''}' + #13#10 + 'end;' + #13#10 + 'procedure Save;' + #13#10 + 'begin' + #13#10 +
    '    {$REGION ''DB-RAD 9''}' + #13#10 + '    {$ENDREGION ''DB-RAD 9''}' + #13#10 + 'end;' + #13#10 + 'end.' + #13#10;
  STEPS: array [0 .. 13] of string = (
    'DAT25|insert|2026-01-02|2026-01-02 00:00:00.000',
    'DAT25|update|2024-02-29|2024-02-29 00:00:00.000',
    'DAT25|old|1850-06-01|1850-06-01 00:00:00.000',
    'DAT25|none|1899-12-30|1899-12-30 00:00:00.000',
    'DAT25|null|1899-12-30|1899-12-30 00:00:00.000',
    'TIM25|insert|08:30:15.1230|1899-12-30 08:30:15.123',
    'TIM25|update|23:59:59.0000|1899-12-30 23:59:59.000',
    'TIM25|none|00:00:00.0000|1899-12-30 00:00:00.000',
    'TIM25|null|00:00:00.0000|1899-12-30 00:00:00.000',
    'NON25|default|1899-12-30|1899-12-30 00:00:00.000',
    'DKY25|insert|1|7',
    'DKY25|update|1|8',
    'TKY25|insert|1|7',
    'TKY25|update|1|8');

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EOrmDateSave25Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

function ServerUnit(const pDir, pTable: string): string;
begin
  Result:= pDir + 'srv\u' + pTable + '_SERVER.PAS';
end;

{ the scratch database the repository 'fb' is seeded from, made with the isql of the embedded copy }
procedure TDLV250OrmDateSave25.MakeDatabase;
begin
  FFx.Put('make.sql', 'SET SQL DIALECT 3;' + #13#10 + 'CREATE DATABASE ''' + FFx.P(LIVE_DB) + ''' USER ''SYSDBA'' DEFAULT CHARACTER SET UTF8;' +
    #13#10 + FFx.Text(SCHEMA) + 'COMMIT;' + #13#10);
  Check(TDLProcess.Run(TPath.Combine(FEmbed, 'isql.exe'), ['-q', '-b', '-i', FFx.P('make.sql')], FFx.Work, RUN_TIMEOUT_MS), 'isql');
end;

{ repository, ORM units and data services in <pDir>.dlrepo, <pDir>orm, <pDir>srv, <pDir>cli }
procedure TDLV250OrmDateSave25.Generate(const pSource, pSourceArg, pDir: string);
begin
  var Repo: string:= FFx.P(pDir + '.dlrepo');
  Check(TT3.Go(FFx, ['repo', 'init', '--repo', Repo]), 'repo init ' + pDir);
  Check(TT3.Go(FFx, ['repo', 'seed-fb', pSource, pSourceArg, '--repo', Repo, '--apply']), 'repo seed-fb ' + pDir);
  for var D: string in ['orm', 'srv', 'cli'] do
    TDirectory.CreateDirectory(FFx.P(pDir + D));
  Check(TT3.Go(FFx, ['repo', 'gen-orm', '--repo', Repo, '--code-dir', FFx.P(pDir + 'orm'), '--apply', '--no-backup', '--no-manifest']),
    'gen-orm ' + pDir);
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--repo', Repo, '--server-dir', FFx.P(pDir + 'srv'), '--client-dir', FFx.P(pDir + 'cli'),
    '--code-dir', FFx.P(pDir + 'orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice ' + pDir);
end;

{ update-orm of the older unit shape: the empty regions filled, then the old line by hand and as generated }
procedure TDLV250OrmDateSave25.RunFatUpdate;
begin
  var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(DDL + '.dlrepo'), '--code-dir', FFx.P(DDL + 'orm'), '--server-dir',
    FFx.P(FAT_DIR), '--table', 'DKY25', '--no-backup', '--no-manifest'];
  FFx.Put(FAT_UNIT, FAT_TEXT);
  Check(TT3.Go(FFx, Args + ['--apply', '--overwrite-edited', 'all']), 'update-orm of the empty regions');
  FFatNew:= FFx.Text(FAT_UNIT);
  { as a unit generated up to 2.4: no hashes, the accessor of the column }
  var Old: string:= TRegEx.Replace(TRegEx.Replace(FFatNew, PAT_HASH, ''), PAT_VALUE_LINE, '.AsDateTime$1');
  FFx.Put(FAT_UNIT, TRegEx.Replace(Old, '(Params\[\d+\]\.AsDateTime:= Obj\.C)\b', '$1 + 1'));
  FFatHandLog:= TT3.Go(FFx, Args).Both;
  FFx.Put(FAT_UNIT, Old);
  var R: TDLProcResult:= TT3.Go(FFx, Args + ['--apply']);
  FFatOldLog:= R.Both;
  FFatOldExit:= R.ExitCode;
  FFatOldAfter:= FFx.Text(FAT_UNIT);
end;

{ the output of the probe program compiled against the units of pDir and run on pDatabase }
function TDLV250OrmDateSave25.Probe(const pDir, pDatabase: string): string;
begin
  var Work: string:= FFx.P(pDir + 'probe');
  TDirectory.CreateDirectory(Work);
  FFx.Put(pDir + 'probe\DateSave25.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\DateSave25.dpr.txt')));
  var Search: string:= FFx.P(pDir + 'orm') + ';' + FFx.P(pDir + 'srv') + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'DateSave25.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EOrmDateSave25Setup.Create('dcc64 ' + pDir + ': ' + RightStr(Build, MSG_LEN));
  SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(FEmbed, 'fbclient.dll')));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(pDatabase));
  SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FFx.P(SCHEMA)));
  try
    Result:= TDLProcess.Run(TPath.Combine(Work, 'bin\DateSave25.exe'), [], Work, RUN_TIMEOUT_MS).Both;
  finally
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
  end;
end;

procedure TDLV250OrmDateSave25.RunScenarios;
begin
  FFx:= TC4Fx.Create('v250ormdatesave25');
  FFx.Put(SCHEMA, TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\schema.sql.txt')));
  Generate('--ddl', FFx.P(SCHEMA), DDL);
  TDirectory.CreateDirectory(FFx.P(FAT_DIR));
  RunFatUpdate;
  FEmbed:= TT4eDcc.FirebirdEmbed(FFx.P('fbembed'));
  if FEmbed = '' then
    Exit;
  if not TT4eDcc.Available then
    raise EOrmDateSave25Setup.Create('no compiler: ' + T4E_RSVARS);
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  var SavedPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
  SetEnvironmentVariable('PATH', PChar(FEmbed + ';' + SavedPath));
  try
    MakeDatabase;
    Generate('--connection', 'Database=' + FFx.P(LIVE_DB) + ';User_Name=SYSDBA;Password=unused;CharacterSet=UTF8', FB);
    FProbeDdl:= Probe(DDL, FFx.P('ddl.fdb'));
    FProbeFb:= Probe(FB, FFx.P(LIVE_DB));
  finally
    SetEnvironmentVariable('PATH', PChar(SavedPath));
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
  end;
end;

procedure TDLV250OrmDateSave25.SetupFixture;
begin
  try
    RunScenarios;
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-23 v250 ORMDATESAVE25: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV250OrmDateSave25.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV250OrmDateSave25.DateAndTimeParametersKeepTheirType;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var T: string in ['DAT25', 'TIM25', 'NON25', 'DKY25', 'TKY25'] do
  begin
    var Text: string:= FFx.Text(ServerUnit(DDL, T));
    Assert.Contains(Text, 'FQrySave.Params[0].Value:= pObj.C ;', T + ': region 9');
    Assert.IsFalse(Text.Contains('.AsDateTime:='), T + ': an .AsDateTime setter is left');
  end;
  for var K: string in ['DKY25', 'TKY25'] do
    Assert.Contains(FFx.Text(ServerUnit(DDL, K)), 'FQryLoad.ParamByName(''C'').Value:= pObj.C;', K + ': region 8K');
end;

procedure TDLV250OrmDateSave25.OtherColumnsAreUnchanged;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Text: string:= FFx.Text(ServerUnit(DDL, 'MIX25'));
  Assert.Contains(Text, 'FQrySave.Params[0].AsFloat:= pObj.AMOUNT ;');
  Assert.Contains(Text, 'FQrySave.Params[1].AsInteger:= pObj.ID ;');
  Assert.Contains(Text, 'FQrySave.Params[2].AsSQLTimeStamp:= pObj.STAMP;');
  Assert.Contains(Text, 'FQryLoad.ParamByName(''ID'').AsInteger:= pObj.ID;');
end;

procedure TDLV250OrmDateSave25.BothSourcesGiveTheSameUnits;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var T: string in TABLES do
    Assert.AreEqual(FFx.Text(ServerUnit(DDL, T)), FFx.Text(ServerUnit(FB, T)), False, T);
end;

procedure TDLV250OrmDateSave25.CheckProbe(const pProbe: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  for var Step: string in STEPS do
    Assert.Contains(pProbe, Step + #13#10, Step + ': ' + Copy(pProbe, 1, MSG_LEN));
end;

procedure TDLV250OrmDateSave25.RoundTripFromTheDdlScript;
begin
  CheckProbe(FProbeDdl);
end;

procedure TDLV250OrmDateSave25.RoundTripFromTheLiveDatabase;
begin
  CheckProbe(FProbeFb);
end;

procedure TDLV250OrmDateSave25.OlderUnitShapeGetsTheSameLines;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FFatNew, 'QRYLoad.ParamByName(''C'').Value:= Obj.C ;', 'region 8');
  Assert.Contains(FFatNew, 'QRYSave.Params[0].Value:= Obj.C ;', 'region 9');
end;

procedure TDLV250OrmDateSave25.OldLineIsRegenerated;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(FFatOldLog.Contains('REFUSED'), Copy(FFatOldLog, 1, MSG_LEN));
  Assert.AreEqual(0, FFatOldExit, Copy(FFatOldLog, 1, MSG_LEN));
  Assert.AreEqual(2, TRegEx.Matches(FFatOldAfter, PAT_VALUE_LINE).Count, 'regions 8 and 9: ' + Copy(FFatOldAfter, 1, MSG_LEN));
  Assert.IsFalse(FFatOldAfter.Contains('.AsDateTime:='), 'the old setter is still there');
end;

procedure TDLV250OrmDateSave25.ControlHandLineStaysRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.Contains(FFatHandLog, 'REFUSED region 9, hand code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmDateSave25);

end.