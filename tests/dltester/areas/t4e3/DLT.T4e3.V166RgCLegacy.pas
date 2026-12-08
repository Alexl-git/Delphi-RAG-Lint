unit DLT.T4e3.V166RgCLegacy;

/// <summary>Twin of run_v166_RG_C_legacy.ps1 : RegenProcTests.exe (section C cases C1-C9) plus the live legacy-database cases of repo regen-build on a private embedded Firebird 4: legacy UDFs and zero-length BLOBs (U0..U7, E0..E2) and the dialect 1 refusal (D1..D5); 29 checks -> 29 tests.</summary>
/// <remarks>Port of run_v166_RG_C_legacy.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. Port of the runner without -ViaModules (the battery runs it without). Without an embedded Firebird 4 the runner prints SKIP live part and records no live check; the twin records those tests PASS with a "SKIP" detail. The test exe is built through the dcc gate and reused when fresh. FIREBIRD, DL_TEST_FB_EMBED and PATH are set for the run and restored. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_RG_C_legacy.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V166RgCLegacyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3V166RgCLegacyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  System.Generics.Collections,
  DLT.T4e3.Common;

const
  CHECKS: array[0..28] of string = (
    'RegenProcTests builds (gated dcc)',
    'the test exe exists',
    'the engine exists',
    'P RegenProcTests C1',
    'P RegenProcTests C2',
    'P RegenProcTests C3',
    'P RegenProcTests C4',
    'P RegenProcTests C5',
    'P RegenProcTests C6',
    'P RegenProcTests C7',
    'P RegenProcTests C8',
    'P RegenProcTests C9',
    'P RegenProcTests whole run fail=0',
    'U0 fixture holds 6 legacy UDFs (no vacuous pass)',
    'E0 fixture holds a zero-length NOT NULL BLOB (no vacuous pass)',
    'U1 seed-fb on the UDF fixture',
    'U2 regen-plan',
    'U3 70-procedural.sql declares the legacy UDFs',
    'U4 regen-build --apply exit 0 (built and verified)',
    'U5 target RDB$FUNCTION_ARGUMENTS shape equals the source (isql)',
    'E1 zero-length BLOB / string values stay zero-length, NULL stays NULL (isql)',
    'U6 regen-verify on its own: exit 0',
    'E2 POSITIVE CONTROL: the comparison reports a NULL-ed empty BLOB as different',
    'U7 the source content is unchanged (UDF and BLOB shapes before = after)',
    'D1 seed-fb refuses a dialect 1 database with the plain reason',
    'D2 regen-plan refuses a dialect 1 source with the plain reason',
    'D3 POSITIVE CONTROL: the dialect 3 twin is NOT refused',
    'D4 regen-build refuses a dialect 1 source with the plain reason (exit 2)',
    'D5 regen-build created no target for the dialect 1 source');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  DIALECT_TEXT = 'is a SQL dialect 1 database';
  LIVE_CHECKS = 17;
  UDF_COUNT = 6;
  UDF_SHAPE = 'SELECT TRIM(F.RDB$FUNCTION_NAME) || ''|'' || TRIM(F.RDB$MODULE_NAME) || ''|'' || TRIM(F.RDB$ENTRYPOINT) || ''|'' || F.RDB$RETURN_ARGUMENT || ''|'' || '
    + 'A.RDB$ARGUMENT_POSITION || ''|'' || A.RDB$MECHANISM || ''|'' || A.RDB$FIELD_TYPE || ''|'' || COALESCE(A.RDB$FIELD_SUB_TYPE, 0) || ''|'' || A.RDB$FIELD_LENGTH || ''|'' || '
    + 'COALESCE(A.RDB$FIELD_SCALE, 0) || ''|'' || COALESCE(A.RDB$CHARACTER_SET_ID, -1) FROM RDB$FUNCTIONS F JOIN RDB$FUNCTION_ARGUMENTS A ON A.RDB$FUNCTION_NAME = F.RDB$FUNCTION_NAME '
    + 'WHERE COALESCE(F.RDB$SYSTEM_FLAG, 0) = 0 ORDER BY 1;';
  BLOB_SHAPE = 'SELECT ID || ''|'' || IIF(B0 IS NULL, ''N'', OCTET_LENGTH(B0)) || ''|'' || IIF(BT IS NULL, ''N'', OCTET_LENGTH(BT)) || ''|'' || IIF(VC IS NULL, ''N'', OCTET_LENGTH(VC)) || ''|'' || '
    + 'IIF(CH IS NULL, ''N'', OCTET_LENGTH(CH)) FROM T_BLOB ORDER BY ID;';

var
  GWork: string;
  GIsql: string;

function Isql(const pDb, pSql: string; pNoDb: Boolean = False): TArray<string>;  // dl:ok boolean-flag-parameter@4e79 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var Inp: string:= TPath.Combine(GWork, 'isql-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.sql');  // dl:ok magic-literal@32a7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  TFile.WriteAllText(Inp, 'SET HEADING OFF;'#13#10 + pSql + #13#10'QUIT;'#13#10, TEncoding.ASCII);
  var R: TDLProcResult;
  if pNoDb then  // dl:ok ifthen-to-if-expression@c96b -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    R:= TDLProcess.Run(GIsql, ['-q', '-i', Inp], GWork)
  else
    R:= TDLProcess.Run(GIsql, ['-user', 'SYSDBA', '-q', '-i', Inp, pDb], GWork);
  Result:= [];
  for var L: string in TT4e3.Lines(R.Both) do
  begin
    var T: string:= TRegEx.Replace(L, '\s+', ' ').Trim;
    if T <> '' then
      Result:= Result + [T];
  end;
end;

function Dl(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
end;

function J(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

function Conn(const pDb: string): string;
begin
  Result:= 'Database=' + pDb + ';User_Name=SYSDBA;Password=unused';  // dl:ok hardcoded-connection-string@da4b -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text for the engine under test, never opened as a connection
end;

function FirstLines(const pText: string; pN: Integer): string;
begin
  var L: TArray<string>:= TT4e3.Lines(pText);
  if Length(L) > pN then
    SetLength(L, pN);
  Result:= string.Join(' / ', L);
end;

procedure Live(pSeq: TT4e3Seq);
begin
  var U: string:= TPath.Combine(GWork, 'u');
  TDirectory.CreateDirectory(U);
  var Src: string:= TPath.Combine(U, 'src.fdb');
  var Tgt: string:= TPath.Combine(U, 'tgt.fdb');
  var Fixture: string:= string.Join(#13#10, [
    'CREATE DATABASE ''' + Src + ''' USER ''SYSDBA'' PASSWORD ''x'' PAGE_SIZE 8192 DEFAULT CHARACTER SET UTF8;',
    'DECLARE EXTERNAL FUNCTION SUBSTR CSTRING(255) CHARACTER SET UTF8 NULL, SMALLINT, SMALLINT RETURNS CSTRING(255) CHARACTER SET UTF8 FREE_IT ENTRY_POINT ''IB_UDF_substr'' MODULE_NAME ''ib_udf'';',
    'DECLARE EXTERNAL FUNCTION SNVL VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR, VARCHAR(100) CHARACTER SET UTF8 BY DESCRIPTOR RETURNS PARAMETER 3 ENTRY_POINT ''sNvl'' MODULE_NAME ''fbudf'';',
    'DECLARE EXTERNAL FUNCTION DIV INTEGER, INTEGER RETURNS DOUBLE PRECISION BY VALUE ENTRY_POINT ''IB_UDF_div'' MODULE_NAME ''ib_udf'';',
    'DECLARE EXTERNAL FUNCTION STRING2BLOB VARCHAR(300) CHARACTER SET UTF8 BY DESCRIPTOR, BLOB RETURNS PARAMETER 2 ENTRY_POINT ''string2blob'' MODULE_NAME ''fbudf'';',
    'DECLARE EXTERNAL FUNCTION STRLEN CSTRING(32767) CHARACTER SET NONE RETURNS INTEGER BY VALUE ENTRY_POINT ''IB_UDF_strlen'' MODULE_NAME ''ib_udf'';',
    'DECLARE EXTERNAL FUNCTION I64NULLIF NUMERIC(18,4) BY DESCRIPTOR, NUMERIC(18,4) BY DESCRIPTOR RETURNS NUMERIC(18,4) BY DESCRIPTOR ENTRY_POINT ''iNullIf'' MODULE_NAME ''fbudf'';',
    'CREATE TABLE T_BLOB (ID INTEGER NOT NULL PRIMARY KEY, B0 BLOB SUB_TYPE 0, BT BLOB SUB_TYPE TEXT, VC VARCHAR(10), CH CHAR(3));',
    'INSERT INTO T_BLOB VALUES (1, '''', '''', '''', '''');',
    'INSERT INTO T_BLOB VALUES (2, NULL, NULL, NULL, NULL);',
    'INSERT INTO T_BLOB VALUES (3, ''x'', ''y'', ''z'', ''w'');',
    'COMMIT;']);
  Isql('', Fixture, True);
  var SrcUdf: TArray<string>:= Isql(Src, UDF_SHAPE);
  var SrcBlob: TArray<string>:= Isql(Src, BLOB_SHAPE);
  var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var L: string in SrcUdf do
      Names.AddOrSetValue(L.Split(['|'])[0], True);
    pSeq.Add(Names.Count = UDF_COUNT, J(SrcUdf, ' ; '));
  finally
    Names.Free;
  end;
  var HasEmpty: Boolean:= False;
  for var L: string in SrcBlob do
    if L = '1|0|0|0|3' then
      HasEmpty:= True;
  pSeq.Add(HasEmpty, J(SrcBlob, ' ; '));
  var S: string:= Conn(Src);
  var T: string:= Conn(Tgt);
  var Repo: string:= TPath.Combine(U, 'u.dlrepo');
  var Plan: string:= TPath.Combine(U, 'plan');
  Dl(['repo', 'init', '--repo', Repo]);
  var R: TDLProcResult:= Dl(['repo', 'seed-fb', '--connection', S, '--repo', Repo, '--apply']);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  R:= Dl(['repo', 'regen-plan', '--repo', Repo, '--source', S, '--output', Plan]);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  var ProcSql: string:= '';
  if TFile.Exists(TPath.Combine(Plan, '70-procedural.sql')) then
    ProcSql:= TFile.ReadAllText(TPath.Combine(Plan, '70-procedural.sql'));
  pSeq.Add(TRegEx.Matches(ProcSql, 'DECLARE EXTERNAL FUNCTION').Count = UDF_COUNT, 'expected 6 DECLARE EXTERNAL FUNCTION statements');
  R:= Dl(['repo', 'regen-build', '--plan-dir', Plan, '--source', S, '--target', T, '--apply']);
  var Bad: string:= '';
  for var L: string in TT4e3.Lines(R.StdOut) do
    if TT4e3.Rx(L, 'FAILED|MISS|differs|refused') then
      Bad:= Bad + L + ' / ';
  pSeq.Add(R.ExitCode = 0, Bad);
  var TgtUdf: TArray<string>:= [];
  if TFile.Exists(Tgt) then
    TgtUdf:= Isql(Tgt, UDF_SHAPE);
  pSeq.Add((J(SrcUdf, #10) = J(TgtUdf, #10)) and (Length(SrcUdf) > 0), Format('source %d rows, target %d rows', [Length(SrcUdf), Length(TgtUdf)]));
  var TgtBlob: TArray<string>:= [];
  if TFile.Exists(Tgt) then
    TgtBlob:= Isql(Tgt, BLOB_SHAPE);
  pSeq.Add((J(SrcBlob, ';') = J(TgtBlob, ';')) and (Length(SrcBlob) = 3), 'source ' + J(SrcBlob, ';') + ' target ' + J(TgtBlob, ';')); // dl:ok magic-literal@0b91 -- REVIEWED 2026-12-08 DTEST4E-LINT: the fixture holds three BLOB rows, as the runner asserts
  R:= Dl(['repo', 'regen-verify', '--plan-dir', Plan, '--source', S, '--target', T]);
  pSeq.Add(R.ExitCode = 0, FirstLines(R.StdOut, 4));  // dl:ok magic-literal@e461 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  // positive control: the same comparison must SEE a NULL-ed empty BLOB
  var Pc: string:= TPath.Combine(U, 'pc.fdb');
  TFile.Copy(Src, Pc);
  Isql(Pc, 'UPDATE T_BLOB SET B0 = NULL WHERE ID = 1; COMMIT;');
  var PcBlob: TArray<string>:= Isql(Pc, BLOB_SHAPE);
  pSeq.Add(J(SrcBlob, ';') <> J(PcBlob, ';'), J(PcBlob, ';'));
  pSeq.Add((J(Isql(Src, UDF_SHAPE), ';') = J(SrcUdf, ';')) and (J(Isql(Src, BLOB_SHAPE), ';') = J(SrcBlob, ';')), '');
  // ---- D: RG-DIALECT
  var D: string:= TPath.Combine(GWork, 'd');
  TDirectory.CreateDirectory(D);
  var D1: string:= TPath.Combine(D, 'dialect1.fdb');
  var D3: string:= TPath.Combine(D, 'dialect3.fdb');
  var Dialects: TArray<TArray<string>>:= [[D1, '1'], [D3, '3']];
  for var Pair: TArray<string> in Dialects do
    Isql('', 'SET SQL DIALECT ' + Pair[1] + ';'#13#10'CREATE DATABASE ''' + Pair[0] + ''' USER ''SYSDBA'' PASSWORD ''x'' DEFAULT CHARACTER SET NONE;'#13#10 +
      'CREATE TABLE T1 (ID INTEGER NOT NULL PRIMARY KEY, N NUMERIC(9,2));'#13#10'INSERT INTO T1 VALUES (1, 1.25);'#13#10'COMMIT;', True);
  Dl(['repo', 'init', '--repo', TPath.Combine(D, 'd1.dlrepo')]);
  R:= Dl(['repo', 'seed-fb', '--connection', Conn(D1), '--repo', TPath.Combine(D, 'd1.dlrepo'), '--apply']);
  pSeq.Add((R.ExitCode <> 0) and R.StdOut.Contains(DIALECT_TEXT) and not R.StdOut.Contains('set_bind'), FirstLines(R.StdOut, 3));  // dl:ok magic-literal@5900 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  R:= Dl(['repo', 'regen-plan', '--repo', Repo, '--source', Conn(D1), '--output', TPath.Combine(D, 'plan1')]);
  pSeq.Add((R.ExitCode = 2) and R.StdOut.Contains(DIALECT_TEXT), FirstLines(R.StdOut, 3));  // dl:ok magic-literal@4dea -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Dl(['repo', 'init', '--repo', TPath.Combine(D, 'd3.dlrepo')]);
  R:= Dl(['repo', 'seed-fb', '--connection', Conn(D3), '--repo', TPath.Combine(D, 'd3.dlrepo'), '--apply']);
  pSeq.Add((R.ExitCode = 0) and not R.StdOut.Contains(DIALECT_TEXT), FirstLines(R.StdOut, 3));  // dl:ok magic-literal@ea22 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  // regen-build: the plan of U, its source file swapped for the dialect 1 database (same path, so the plan matches)
  var SwapDir: string:= TPath.Combine(GWork, 'swap');
  TDirectory.CreateDirectory(SwapDir);
  TT4e3.CopyTree(Plan, TPath.Combine(SwapDir, 'plan'));
  var Journal: string:= TPath.Combine(SwapDir, 'plan\journal.txt');
  if TFile.Exists(Journal) then
    TFile.Delete(Journal);  // dl:ok stat-gated-destructive@7f18 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the path comes from the area scratch folder or the repo tree the twin is testing, never from outside input
  TFile.Copy(Src, TPath.Combine(U, 'src-kept.fdb'));
  TFile.Copy(D1, Src, True);
  var Tgt2: string:= TPath.Combine(SwapDir, 'tgt2.fdb');
  R:= Dl(['repo', 'regen-build', '--plan-dir', TPath.Combine(SwapDir, 'plan'), '--source', S, '--target', Conn(Tgt2), '--apply']);
  pSeq.Add((R.ExitCode = 2) and R.StdOut.Contains(DIALECT_TEXT), FirstLines(R.StdOut, 3));  // dl:ok magic-literal@4dea -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pSeq.Add(not TFile.Exists(Tgt2), Tgt2);
end;

procedure SkipLive(pSeq: TT4e3Seq);
begin
  for var I: Integer:= 1 to LIVE_CHECKS do
    pSeq.Add(True, 'SKIP live part: no Firebird 4 on this machine (the runner records no check)');
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  var Bin: string:= TDLPaths.Repo('tests\fieldrepo\regen\proc\RegenProcTests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_regenproc_tests_local.bat', [], '\[dcc\w*\] Error|: error |Fatal: ', Bin) then
    Exit;
  if not TT4e3.ExeThere(pSeq, Bin) then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'drag-lint.exe not found', True) then
    Exit;
  var Embed: string:= TT4eDcc.FirebirdEmbed(TPath.Combine(pWork, 'fb'));
  var OldFb: string:= GetEnvironmentVariable('FIREBIRD');
  var OldEmbed: string:= GetEnvironmentVariable('DL_TEST_FB_EMBED');
  var OldPath: string:= GetEnvironmentVariable('PATH');
  try
    if Embed <> '' then
    begin
      TT4e3.Env('DL_TEST_FB_EMBED', Embed);
      TT4e3.Env('FIREBIRD', Embed);
      TT4e3.Env('PATH', Embed + ';' + OldPath);
    end;
    var PText: string:= TT4e3.RunExe(Bin, [], pWork).StdOut;
    for var C: string in ['C1', 'C2', 'C3', 'C4', 'C5', 'C6', 'C7', 'C8', 'C9'] do
      pSeq.Add(TT4e3.Rx(PText, '(?m)^PASS ' + C + ' '), 'line missing or failed');
    pSeq.Add(TT4e3.Rx(PText, 'SUMMARY pass=\d+ fail=0\b'), TT4e3.LastLine(PText, '^FAIL|^SUMMARY'));
    if Embed = '' then
    begin
      SkipLive(pSeq);
      Exit;
    end;
    GIsql:= TPath.Combine(Embed, 'isql.exe');
    Live(pSeq);
  finally
    TT4e3.Env('FIREBIRD', OldFb);
    TT4e3.Env('DL_TEST_FB_EMBED', OldEmbed);
    TT4e3.Env('PATH', OldPath);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v166rgclegacy');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V166RgCLegacyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V166RgCLegacyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V166RgCLegacyTest.T4e3V166RgCLegacyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V166RgCLegacyCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V166RgCLegacyTest);

end.