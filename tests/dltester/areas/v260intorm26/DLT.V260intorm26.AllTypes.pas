unit DLT.V260intorm26.AllTypes;

/// <summary>2.6 lane INTORM26: Save and Load of the generated data services over all 31 Firebird 4 column types.</summary>
/// <remarks>
/// <para>TYPES has one row per column type. The test seeds a repository with two tables per type (D_x: the type as a data column,
/// K_x: the type as the key; a BLOB is no key), generates the units in both save forms, compiles one probe program per form and
/// runs it on a private embedded Firebird 4 database. A step saves an object, compares the stored value with an SQL literal and
/// loads it again; a second run of the program only loads.</para>
/// <para>A type that is known to fail has the failure as its expected result, so a repair and a new defect both turn the test red.</para>
/// <para>The scratch folder is a TC4Fx, deleted in TearDownFixture. Category v260intorm26.</para>
/// </remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised by the fixture setup when an engine step or the probe build fails.</summary>
  EAllTypes26Setup = class(Exception);

  /// <summary>Save / Load over all column types.</summary>
  [TestFixture]
  [Category('v260intorm26')]
  TDLV260IntOrmAllTypes = class
  strict private
    FSetupError: string;
    FFx: TC4Fx;
    FEmbed: string;
    FLegacy: string;
    FCurrent: string;
    function Probe(const pForm: string): string;
  public
    /// <summary>Generates the units and runs the probe in both save forms; an error is kept in FSetupError and each test asserts
    /// it is empty first.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The table holds 31 column types and no type twice.</summary>
    [Test] procedure ControlThirtyOneTypes;
    /// <summary>--save-form legacy (the default): every type as a data column and as a key.</summary>
    [Test] procedure LegacyForm;
    /// <summary>--save-form current: every type as a data column and as a key.</summary>
    [Test] procedure CurrentForm;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e.Dcc;

const
  STUB_DIR = 'tests\fieldrepo\ormgen';
  PROBE_TEXT = 'tests\dltester\areas\v260intorm26\fixture\AllTypes26.dpr.txt';
  SCHEMA = 'types.sql';
  REPO = 'r.dlrepo';
  FORM_LEGACY = 'legacy';
  FORM_CURRENT = 'current';
  TYPE_COUNT = 31;
  MSG_LEN = 1500;
  RUN_TIMEOUT_MS = 120000;
  GOOD = 'saved, stored, loaded';
  { FireDAC -338 "Param type changed" }
  REFUSED = 'Save raises -338';
  KEY_REFUSED = 'saved, stored, Load raises -338';
  { the bytes of an OCTETS column come back as another string }
  MISREAD = 'saved, stored, Load differs';
  NO_KEY = '';

type
  TTypeRow = record
    Tag, Sql, Assign, Literal, Same: string;
    { the expected results: data column legacy / current, key column legacy / current }
    Data, DataNew, Key, KeyNew: string;
  end;

const
  BCD_SET = 'O.C:= StrToBcd(''12.25'', TFormatSettings.Invariant)';
  BCD_SAME = 'BcdToStr(L.C, TFormatSettings.Invariant) = ''12.25''';
  EIGHT = 'O.C:= TBytes.Create(65, 66, 67, 68, 69, 70, 71, 72)';
  EIGHT_SAME = 'TEncoding.ANSI.GetString(L.C) = ''ABCDEFGH''';
  EIGHT_SQL = '= x''4142434445464748''';

  TYPES: array [1 .. TYPE_COUNT] of TTypeRow = (
    (Tag: 'SMALLINT'; Sql: 'SMALLINT'; Assign: 'O.C:= 123'; Literal: '= 123'; Same: 'L.C = 123'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'INTEGER'; Sql: 'INTEGER'; Assign: 'O.C:= 123'; Literal: '= 123'; Same: 'L.C = 123'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'BIGINT'; Sql: 'BIGINT'; Assign: 'O.C:= 5000000000'; Literal: '= 5000000000'; Same: 'L.C = 5000000000'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'INT128'; Sql: 'INT128'; Assign: 'O.C:= StrToBcd(''12'', TFormatSettings.Invariant)'; Literal: '= 12'; Same: 'BcdToStr(L.C) = ''12'''; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'NUM42'; Sql: 'NUMERIC(4,2)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'NUM92'; Sql: 'NUMERIC(9,2)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'NUM182'; Sql: 'NUMERIC(18,2)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'NUM186'; Sql: 'NUMERIC(18,6)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'NUM382'; Sql: 'NUMERIC(38,2)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'DECI92'; Sql: 'DECIMAL(9,2)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'FLT'; Sql: 'FLOAT'; Assign: 'O.C:= 1.5'; Literal: '= 1.5'; Same: 'L.C = 1.5'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'DBL'; Sql: 'DOUBLE PRECISION'; Assign: 'O.C:= 1.5'; Literal: '= 1.5'; Same: 'L.C = 1.5'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'DF16'; Sql: 'DECFLOAT(16)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'DF34'; Sql: 'DECFLOAT(34)'; Assign: BCD_SET; Literal: '= 12.25'; Same: BCD_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'BOOL'; Sql: 'BOOLEAN'; Assign: 'O.C:= True'; Literal: '= TRUE'; Same: 'L.C'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'CH1'; Sql: 'CHAR(1)'; Assign: 'O.C:= ''A'''; Literal: '= ''A'''; Same: 'L.C = ''A'''; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'CH10'; Sql: 'CHAR(10)'; Assign: 'O.C:= ''AB'''; Literal: '= ''AB'''; Same: 'L.C.TrimRight = ''AB'''; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'VC20'; Sql: 'VARCHAR(20)'; Assign: 'O.C:= ''AB'''; Literal: '= ''AB'''; Same: 'L.C = ''AB'''; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'CHO1'; Sql: 'CHAR(1) CHARACTER SET OCTETS'; Assign: 'O.C:= ''A'''; Literal: '= x''41'''; Same: 'L.C = ''A'''; Data: REFUSED; DataNew: GOOD; Key: REFUSED; KeyNew: KEY_REFUSED),
    (Tag: 'CHO8'; Sql: 'CHAR(8) CHARACTER SET OCTETS'; Assign: 'O.C:= ''ABCDEFGH'''; Literal: EIGHT_SQL; Same: 'L.C = ''ABCDEFGH'''; Data: REFUSED; DataNew: MISREAD; Key: REFUSED; KeyNew: KEY_REFUSED),
    (Tag: 'VCO8'; Sql: 'VARCHAR(8) CHARACTER SET OCTETS'; Assign: 'O.C:= ''AB'''; Literal: '= x''4142'''; Same: 'L.C = ''AB'''; Data: REFUSED; DataNew: MISREAD; Key: REFUSED; KeyNew: KEY_REFUSED),
    (Tag: 'BIN1'; Sql: 'BINARY(1)'; Assign: 'O.C:= 65'; Literal: '= x''41'''; Same: 'L.C = 65'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'BIN8'; Sql: 'BINARY(8)'; Assign: EIGHT; Literal: EIGHT_SQL; Same: EIGHT_SAME; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'VBIN8'; Sql: 'VARBINARY(8)'; Assign: EIGHT; Literal: EIGHT_SQL; Same: EIGHT_SAME; Data: REFUSED; DataNew: REFUSED; Key: REFUSED; KeyNew: REFUSED),
    (Tag: 'DAT'; Sql: 'DATE'; Assign: 'O.C:= EncodeDate(2026, 1, 2)'; Literal: '= DATE ''2026-01-02'''; Same: 'L.C = EncodeDate(2026, 1, 2)'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'TIM'; Sql: 'TIME'; Assign: 'O.C:= EncodeTime(6, 0, 0, 0)'; Literal: '= TIME ''06:00'''; Same: 'L.C = EncodeTime(6, 0, 0, 0)'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'TIMTZ'; Sql: 'TIME WITH TIME ZONE'; Assign: 'O.C:= EncodeTime(6, 0, 0, 0)'; Literal: 'IS NOT NULL'; Same: 'L.C = EncodeTime(6, 0, 0, 0)'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'TS'; Sql: 'TIMESTAMP'; Assign: 'O.C:= DateTimeToSQLTimeStamp(EncodeDate(2026, 1, 2))'; Literal: '= TIMESTAMP ''2026-01-02 00:00'''; Same: 'SQLTimeStampToDateTime(L.C) = EncodeDate(2026, 1, 2)'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'TSTZ'; Sql: 'TIMESTAMP WITH TIME ZONE'; Assign: 'O.C:= StrToSQLTimeStampOffset(''2026-01-02 03:00:00 +02:00'')'; Literal: '= TIMESTAMP ''2026-01-02 03:00 +02:00'''; Same: '(L.C.Hour = 3) and (L.C.TimeZoneHour = 2)'; Data: GOOD; DataNew: GOOD; Key: GOOD; KeyNew: GOOD),
    (Tag: 'BTXT'; Sql: 'BLOB SUB_TYPE TEXT'; Assign: 'O.C.Text:= ''AB'''; Literal: 'STARTING WITH ''AB'''; Same: 'L.C.Text.Trim = ''AB'''; Data: GOOD; DataNew: GOOD; Key: NO_KEY; KeyNew: NO_KEY),
    { the picture routines are the project's own; the stub unit has none, so only Save and Load without an error are checked }
    (Tag: 'BBIN'; Sql: 'BLOB SUB_TYPE BINARY'; Assign: 'O.N:= 7'; Literal: 'IS NULL'; Same: 'L.N = 7'; Data: GOOD; DataNew: GOOD; Key: NO_KEY; KeyNew: NO_KEY));

procedure Check(const pR: TDLProcResult; const pWhat: string);
begin
  if pR.ExitCode <> 0 then
    raise EAllTypes26Setup.Create(pWhat + ' exit ' + IntToStr(pR.ExitCode) + ': ' + RightStr(pR.Both, MSG_LEN));
end;

function Ddl: string;
begin
  Result:= '';
  for var T: TTypeRow in TYPES do
  begin
    Result:= Result + Format('CREATE TABLE D_%0:s (ID INTEGER NOT NULL, C %1:s, N INTEGER, CONSTRAINT PK_D_%0:s PRIMARY KEY (ID));'#13#10, [T.Tag, T.Sql]);
    if T.Key <> NO_KEY then
      Result:= Result + Format('CREATE TABLE K_%0:s (C %1:s NOT NULL, N INTEGER, CONSTRAINT PK_K_%0:s PRIMARY KEY (C));'#13#10, [T.Tag, T.Sql]);
  end;
end;

{ the steps of the probe: a new object is saved, the row is compared in SQL, a second object loads it }
function Steps(out pUnits: string): string;

  procedure Add(var pText: string; const pTable, pSetKey, pKeyOfLoad: string; const pRow: TTypeRow);
  begin
    pUnits:= pUnits + Format(', i%0:s, u%0:s, u%0:s_SERVER', [pTable]);
    pText:= pText + Format('  Step(''%0:s'', ''SELECT COUNT(*) FROM %0:s WHERE C %1:s'','#13#10 +
      '    function: Boolean begin var O: Imc%0:s:= Tmc%0:s.Create(nil); O.N:= 7; %2:s; %3:s;'#13#10 +
      '      var D: IDataService<Imc%0:s>:= TDataService_%0:s_SERVER.Create(OrmTestThreadStorage, OrmTestLog); Result:= D.Save(O); end,'#13#10 +
      '    function: Boolean begin var L: Imc%0:s:= Tmc%0:s.Create(nil); %4:s;'#13#10 +
      '      var D: IDataService<Imc%0:s>:= TDataService_%0:s_SERVER.Create(OrmTestThreadStorage, OrmTestLog); Result:= D.Load(L) and (L.N = 7) and (%5:s); end);'#13#10,
      [pTable, pRow.Literal.Replace('''', ''''''), pSetKey, pRow.Assign, pKeyOfLoad, pRow.Same]);
  end;

begin
  Result:= '';
  pUnits:= '';
  for var T: TTypeRow in TYPES do
  begin
    Add(Result, 'D_' + T.Tag, 'O.ID:= 1', 'L.ID:= 1', T);
    if T.Key <> NO_KEY then
      Add(Result, 'K_' + T.Tag, 'O.N:= 7', T.Assign.Replace('O.C', 'L.C'), T);
  end;
end;

{ the program's lines for one save form, '' = no Firebird here }
function TDLV260IntOrmAllTypes.Probe(const pForm: string): string;
var
  Units: string;
begin
  var Srv: string:= FFx.P('srv_' + pForm);
  TDirectory.CreateDirectory(Srv);
  Check(TT3.Go(FFx, ['repo', 'gen-dataservice', '--repo', FFx.P(REPO), '--server-dir', Srv, '--client-dir', FFx.P('cli'), '--code-dir', FFx.P('orm'),
    '--save-form', pForm, '--apply', '--no-backup', '--no-manifest']), 'gen-dataservice ' + pForm);
  if FEmbed = '' then
    Exit('');
  var Work: string:= FFx.P('probe_' + pForm);
  TDirectory.CreateDirectory(Work);
  var Code: string:= Steps(Units);
  FFx.Put('probe_' + pForm + '\AllTypes26.dpr', TFile.ReadAllText(TDLPaths.Repo(PROBE_TEXT)).Replace('{UNITS}', Units).Replace('{STEPS}', Code));
  var Search: string:= FFx.P('orm') + ';' + Srv + ';' + TDLPaths.Repo(STUB_DIR);
  var Build: string:= TT4eDcc.Dcc64(Work, 'AllTypes26.dpr', '-Q -NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml -U"' + Search + '" -I"' + Search + '"').Both;
  if not TT4eDcc.BuildOk(Build, ['BUILD_EXITCODE=0'], 'Error:|Fatal:') then
    raise EAllTypes26Setup.Create('dcc64 ' + pForm + ': ' + RightStr(Build, MSG_LEN));
  SetEnvironmentVariable('DL_ORMTEST_FDB', PChar(FFx.P(pForm + '.fdb')));
  var Exe: string:= TPath.Combine(Work, 'bin\AllTypes26.exe');
  Result:= TDLProcess.Run(Exe, [], Work, RUN_TIMEOUT_MS).Both;
  Result:= Result + TDLProcess.Run(Exe, ['load'], Work, RUN_TIMEOUT_MS).Both;
end;

procedure TDLV260IntOrmAllTypes.SetupFixture;
begin
  var SavedFb: string:= GetEnvironmentVariable('FIREBIRD');
  var SavedPath: string:= GetEnvironmentVariable('PATH');
  try
    try
      FFx:= TC4Fx.Create('v260intormtypes');
      FFx.Put(SCHEMA, Ddl);
      Check(TT3.Go(FFx, ['repo', 'init', '--repo', FFx.P(REPO)]), 'repo init');
      Check(TT3.Go(FFx, ['repo', 'seed-fb', '--ddl', FFx.P(SCHEMA), '--repo', FFx.P(REPO), '--apply']), 'repo seed-fb');
      TDirectory.CreateDirectory(FFx.P('orm'));
      TDirectory.CreateDirectory(FFx.P('cli'));
      Check(TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('orm'), '--apply', '--no-backup', '--no-manifest']), 'gen-orm');
      FEmbed:= TT4eDcc.FirebirdEmbed(FFx.P('fbembed'));
      if FEmbed <> '' then
      begin
        SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
        SetEnvironmentVariable('PATH', PChar(FEmbed + ';' + SavedPath));
        SetEnvironmentVariable('DL_ORMTEST_FBLIB', PChar(TPath.Combine(FEmbed, 'fbclient.dll')));
        SetEnvironmentVariable('DL_ORMTEST_DDL', PChar(FFx.P(SCHEMA)));
      end;
      FLegacy:= Probe(FORM_LEGACY);
      FCurrent:= Probe(FORM_CURRENT);
    except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v260 INTORM26: not swallowed: the message is kept in FSetupError and every test asserts it is empty first
      on E: Exception do
        FSetupError:= E.ClassName + ': ' + E.Message;
    end;
  finally
    SetEnvironmentVariable('DL_ORMTEST_FBLIB', nil);
    SetEnvironmentVariable('DL_ORMTEST_FDB', nil);
    SetEnvironmentVariable('DL_ORMTEST_DDL', nil);
    SetEnvironmentVariable('PATH', PChar(SavedPath));
    SetEnvironmentVariable('FIREBIRD', if SavedFb = '' then nil else PChar(SavedFb));
  end;
end;

procedure TDLV260IntOrmAllTypes.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV260IntOrmAllTypes.ControlThirtyOneTypes;
var
  Seen: TArray<string>;
begin
  Seen:= nil;
  for var T: TTypeRow in TYPES do
  begin
    Assert.IsFalse(MatchText(T.Sql, Seen), 'twice: ' + T.Sql);
    Seen:= Seen + [T.Sql];
  end;
  Assert.AreEqual<Integer>(TYPE_COUNT, Length(Seen));
end;

{ what the load-only run says when the first run said pWant }
function LoadOnlyWant(const pWant: string): string;
begin
  Result:= if pWant = GOOD then 'loaded' else if pWant = MISREAD then 'Load differs' else if pWant = KEY_REFUSED then 'Load raises -338' else '';
end;

{ every step whose line is not in the output, with what came instead }
function Differences(const pOutput: string; pCurrent: Boolean): string;
begin
  Result:= '';
  var Lines: TArray<string>:= pOutput.Split([#13#10]);
  for var T: TTypeRow in TYPES do
    for var IsKey: Boolean in [False, True] do
    begin
      var Want: string:= if IsKey then (if pCurrent then T.KeyNew else T.Key) else (if pCurrent then T.DataNew else T.Data);
      if Want = NO_KEY then
        Continue;
      var Prefix: string:= (if IsKey then 'K_' else 'D_') + T.Tag + '|';
      var Loaded: string:= LoadOnlyWant(Want);
      if MatchStr(Prefix + Want, Lines) and ((Loaded = '') or MatchStr('LOAD_' + Prefix + Loaded, Lines)) then
        Continue;
      Result:= Result + #13#10 + Prefix + ' expected: ' + Want + '; came: ';
      for var S: string in Lines do
        if S.StartsWith(Prefix) or S.StartsWith('LOAD_' + Prefix) then
          Result:= Result + S + ' ';
    end;
end;

procedure TDLV260IntOrmAllTypes.LegacyForm;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  Assert.AreEqual('', Differences(FLegacy, False), Copy(FLegacy, 1, MSG_LEN));
end;

procedure TDLV260IntOrmAllTypes.CurrentForm;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  Assert.AreEqual('', Differences(FCurrent, True), Copy(FCurrent, 1, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260IntOrmAllTypes);

end.