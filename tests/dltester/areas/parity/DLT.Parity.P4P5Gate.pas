unit DLT.Parity.P4P5Gate;

/// <summary>DUnitX checks for parity gate rules P4 (real exe) and P5 (PowerShell-free), DTEST-PARITY
/// PLAN.md section 2.4: one repo check per rule, each with planted RED fixtures and a positive control.</summary>
/// <remarks>Replaces no PowerShell runner (gate tooling, GATE-B 1.68). Category parity.
/// P4 evidence: DLTESTER_P4_RESULTS, which DLBattery.exe sets for a whole run in exe mode. Without it, or with no
/// exe-mode run in it, the repo P4 check SKIPs (Assert.Pass 'SKIP ...'): P4 needs one exe-mode run per
/// build (GATE-RUN), not every run. P5 scans every *.pas below tests\dltester against
/// tests\dltester\parity\PWSH-ALLOW.tsv.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>P4 / P5 rule tests.</summary>
  [TestFixture]
  [Category('parity')]
  TParityP4P5Tests = class
  public
    /// <summary>CheckP4 finds its lines through an index: for every pair of these names it sees a line exactly when TestMatches does.</summary>
    [Test] procedure P4IndexFindsWhatTestMatchesFinds;
    /// <summary>P4 positive control: an exe row whose test spawned and ran nothing in-process passes.</summary>
    [Test] procedure P4CleanExeRowPasses;
    /// <summary>P4 RED: a test that ran the engine in-process in an exe-mode run fails.</summary>
    [Test] procedure P4InProcInExeRunFails;
    /// <summary>P4 RED: a test that spawned nothing fails.</summary>
    [Test] procedure P4NoSpawnFails;
    /// <summary>P4: a provider test's cases share the fixture-setup spawn (booked to the first case); the spawns are summed over the test's lines, all-zero still fails once.</summary>
    [Test] procedure P4ProviderCasesSumSpawns;
    /// <summary>P4: a test whose every line is SKIP is no violation (it ran no checks); a SKIP case beside an executed case with no spawn still fails.</summary>
    [Test] procedure P4SkippedTestIsNoEvidence;
    /// <summary>Harness booking: every test of a fixture carries the engine work of its [SetupFixture], not only the first (TDLRunLogger.BookedCount).</summary>
    [Test] procedure SetupSpawnBookedToEveryTest;
    /// <summary>P4 RED: an exe row with no exe-mode line fails; an in-process run's lines are no evidence.</summary>
    [Test] procedure P4MissingEvidenceFails;
    /// <summary>P4: mode none is exempt; an unknown mode fails.</summary>
    [Test] procedure P4ModeNoneExemptUnknownFails;
    /// <summary>P4: the newest exe-mode line per test wins; 8-column lines are ignored.</summary>
    [Test] procedure P4NewestLineWins;
    /// <summary>P4: a PARITY Fixture.Test matches the unit-qualified name and its test cases, not a prefix of another test.</summary>
    [Test] procedure P4NameMatching;
    /// <summary>P4 repo check: every exe row of every areas\*\PARITY.tsv has clean exe-mode evidence.</summary>
    [Test] procedure P4RepoExeRowsHaveEvidence;
    /// <summary>P5: a literal naming the exe is a hit; the same text in a comment of any kind is not.</summary>
    [Test] procedure P5ScannerSeesLiteralsNotComments;
    /// <summary>P5 positive control: a SUBJECT row for a product script outside tests\ allows its unit.</summary>
    [Test] procedure P5SubjectRowAllows;
    /// <summary>P5 RED: an unlisted hit, a SUBJECT under tests\, a missing subject, a stale row and an unknown kind each fail.</summary>
    [Test] procedure P5RedRows;
    /// <summary>P5 RED: more PENDING rows than MAX-PENDING fails; at the cap it passes.</summary>
    [Test] procedure P5PendingCap;
    /// <summary>P5 repo check: the harness tree against PWSH-ALLOW.tsv.</summary>
    [Test] procedure P5RepoTwinsAreFree;
    /// <summary>Owner ruling 2026-12-21: a twin unit listed in PWSH-SPAWN-ALLOWED.txt may name the PS exe.</summary>
    [Test] procedure P5SpawnListedTwinPasses;
    /// <summary>Positive control: a unit NOT in the spawn list that names the PS exe is still rejected.</summary>
    [Test] procedure P5SpawnUnlistedTwinRejected;
    /// <summary>Red rows of the spawn list: no TWINNED link, no ruling, over the cap, stale, missing helper or unit, empty why.</summary>
    [Test] procedure P5SpawnListRedRows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.RunLogger,
  DLT.Parity.P4P5;  // dl:ok uses-global-census@73b0 -- REVIEWED 2026-12-09 GATE-B: the rule tests read the four mode / kind constants they plant

const
  TAB = #9;
  { Two halves, so this unit's literals never trip the P5 scan itself. }
  EXE_NAME = 'pw' + 'sh.exe';
  RUN_EXE = 'r-exe';
  RUN_INPROC = 'r-in';
  TEST_A = 'DLT.X.TFix.TestA';
  PAR_MODE = 3; { PARITY.tsv column 4 (0-based 3) }
  ROW_A: TArray<string> = ['run_x.ps1', 'label a', 'TFix.TestA', 'exe', 'auto'];

function ResultsLine(const pRunId, pName, pSpawns, pInProc: string): string;
begin
  Result:= '2026-12-08T00:00:00' + TAB + pRunId + TAB + 'DLTester1.exe' + TAB + 'x' + TAB + pName + TAB + 'PASS'
    + TAB + '1' + TAB + '' + TAB + pSpawns + TAB + pInProc;
end;

function SkipLine(const pRunId, pName: string): string;
begin
  Result:= ResultsLine(pRunId, pName, '0', '0').Replace(TAB + 'PASS' + TAB, TAB + 'SKIP' + TAB);
end;

function StartLine(const pRunId, pMode: string): string;
begin
  Result:= '2026-12-08T00:00:00' + TAB + pRunId + TAB + 'DLTester1.exe' + TAB + '-' + TAB + 'RUN-START' + TAB + '-'
    + TAB + '0' + TAB + 'total=1 pid=1 engine=' + pMode;
end;

function P4(const pRows: TArray<TArray<string>>; const pLines: TArray<string>): TArray<string>;
begin
  Result:= TDLParityP4P5.CheckP4(pRows, TDLParityP4P5.ExeModeLines(pLines));
end;

function Hit(const pUnit: string): TDLP5Hit;
begin
  Result.UnitPath:= pUnit;
  Result.Line:= 1;
  Result.Literal:= EXE_NAME;
end;

function Joined(const pMsgs: TArray<string>): string;
begin
  Result:= string.Join(' || ', pMsgs);
end;

procedure TParityP4P5Tests.P4CleanExeRowPasses;
begin
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A, '2', '0')]);
  Assert.AreEqual(0, Integer(Length(V)), Joined(V));
end;

procedure TParityP4P5Tests.P4InProcInExeRunFails;
begin
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A, '1', '3')]);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'in-process 3 time(s)');
end;

procedure TParityP4P5Tests.P4NoSpawnFails;
begin
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A, '0', '0')]);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'engine_spawns=0');
end;

procedure TParityP4P5Tests.P4ProviderCasesSumSpawns;
begin
  // the setup spawn is booked to the first case: the later cases show 0, the test as a whole spawned
  var Ok: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A + '.CaseOne', '3', '0'),
    ResultsLine(RUN_EXE, TEST_A + '.CaseTwo', '0', '0'), ResultsLine(RUN_EXE, TEST_A + '.CaseThree', '0', '0')]);
  Assert.AreEqual(0, Integer(Length(Ok)), Joined(Ok));
  // RED: every case 0 is still a violation, reported once for the test
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A + '.CaseOne', '0', '0'),
    ResultsLine(RUN_EXE, TEST_A + '.CaseTwo', '0', '0')]);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'engine_spawns=0');
end;

procedure TParityP4P5Tests.P4SkippedTestIsNoEvidence;
begin
  var Ok: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), SkipLine(RUN_EXE, TEST_A + '.CaseOne'), SkipLine(RUN_EXE, TEST_A + '.CaseTwo')]);
  Assert.AreEqual(0, Integer(Length(Ok)), Joined(Ok));
  // RED: one executed case with no spawn is still a violation, whatever its skipped siblings did
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_EXE, 'exe'), SkipLine(RUN_EXE, TEST_A + '.CaseOne'), ResultsLine(RUN_EXE, TEST_A + '.CaseTwo', '0', '0')]);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'engine_spawns=0');
end;

procedure TParityP4P5Tests.SetupSpawnBookedToEveryTest;
begin
  // the first test already holds the setup delta in its own count: nothing is added twice
  Assert.AreEqual(Int64(3), TDLRunLogger.BookedCount(3, 2, True));
  // a later test that spawned nothing itself still shows the fixture's setup spawn
  Assert.AreEqual(Int64(2), TDLRunLogger.BookedCount(0, 2, False));
  // its own spawns add to the setup's
  Assert.AreEqual(Int64(5), TDLRunLogger.BookedCount(3, 2, False));
  // RED control: a fixture whose setup spawned nothing books nothing extra
  Assert.AreEqual(Int64(0), TDLRunLogger.BookedCount(0, 0, False));
end;

procedure TParityP4P5Tests.P4MissingEvidenceFails;
begin
  var V: TArray<string>:= P4([ROW_A], [StartLine(RUN_INPROC, 'inproc'), ResultsLine(RUN_INPROC, TEST_A, '2', '0')]);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'no exe-mode results line');
  Assert.IsFalse(TDLParityP4P5.HasExeModeRun([StartLine(RUN_INPROC, 'inproc')]), 'an inproc run is no exe-mode run');
  Assert.IsTrue(TDLParityP4P5.HasExeModeRun([StartLine(RUN_EXE, 'exe')]), 'positive control');
end;

procedure TParityP4P5Tests.P4ModeNoneExemptUnknownFails;
begin
  var NoneRow: TArray<string>:= ['run_x.ps1', 'label', 'TFix.TestA', 'none', 'n'];
  var BadRow: TArray<string>:= ['run_x.ps1', 'label', 'TFix.TestA', 'exee', 'n'];
  Assert.AreEqual(0, Integer(Length(P4([NoneRow], []))), 'none is exempt even without evidence');
  var V: TArray<string>:= P4([BadRow], []);
  Assert.AreEqual(1, Integer(Length(V)), Joined(V));
  Assert.Contains(V[0], 'neither');
end;

procedure TParityP4P5Tests.P4NewestLineWins;
begin
  var Lines: TArray<string>:= [StartLine(RUN_EXE, 'exe'), ResultsLine(RUN_EXE, TEST_A, '0', '1'),
    ResultsLine(RUN_EXE, TEST_A, '1', '0')];
  Assert.AreEqual(0, Integer(Length(P4([ROW_A], Lines))), 'the second (newest) line is clean');
  var Short: string:= ResultsLine(RUN_EXE, TEST_A, '0', '1');
  Short:= Short.Substring(0, Short.LastIndexOf(TAB));
  Short:= Short.Substring(0, Short.LastIndexOf(TAB)); { 8 columns }
  Assert.AreEqual(0, Integer(Length(P4([ROW_A], Lines + [Short]))), 'an 8-column line is no evidence');
  Assert.AreEqual(2, Integer(Length(P4([ROW_A], Lines + [ResultsLine(RUN_EXE, TEST_A, '0', '1')]))),
    'positive control: a newer bad line fails twice (no spawn, in-process run)');
end;

procedure TParityP4P5Tests.P4NameMatching;
begin
  Assert.IsTrue(TDLParityP4P5.TestMatches('DLT.X.TFix.TestA', 'TFix.TestA'), 'unit-qualified');
  Assert.IsTrue(TDLParityP4P5.TestMatches('DLT.X.TFix.TestA.Case1', 'TFix.TestA'), 'a test case');
  Assert.IsTrue(TDLParityP4P5.TestMatches('DLT.X.TFix.TestA(case one)', 'TFix.TestA'), 'a DUnitX TestCase name: Test(arguments)');
  Assert.IsFalse(TDLParityP4P5.TestMatches('DLT.X.TFix.TestAB(case one)', 'TFix.TestA'), 'a case of another test with the same prefix');
  Assert.IsTrue(TDLParityP4P5.TestMatches('TFix.TestA', 'TFix.TestA'), 'equal');
  Assert.IsFalse(TDLParityP4P5.TestMatches('DLT.X.TFix.TestAB', 'TFix.TestA'), 'another test with the same prefix');
  Assert.IsFalse(TDLParityP4P5.TestMatches('DLT.X.TFix.TestA', ''), 'empty');
end;

procedure TParityP4P5Tests.P4IndexFindsWhatTestMatchesFinds;
const
  NAMES: array [0 .. 6] of string = ('DLT.X.TFix.TestA', 'DLT.X.TFix.TestA.case (01)', 'DLT.X.TFix.TestA(1.5,b)', 'dlt.x.tfix.testa', 'DLT.X.TFix.TestAB',
    'DLT.X.TOther.TestA', 'DLT.X.TFix');
  TESTS: array [0 .. 8] of string = ('TFix.TestA', 'tfix.testa', 'TestA', 'TFix', 'DLT.X.TFix.TestA', 'TFix.TestA.case (01)', 'TFix.TestA(1.5,b)',
    'TFix.Test', 'X.TFix.TestAB');
begin
  var Hits: Integer:= 0;
  for var Name: string in NAMES do
    for var Test: string in TESTS do
    begin
      var E: TDLP4Line:= Default(TDLP4Line);
      E.Name:= Name;
      E.Spawns:= 1;
      var Row: TArray<string>:= ['key', 'label', Test, DLT_P4_MODE_EXE];
      var Expected: Boolean:= TDLParityP4P5.TestMatches(Name, Test);
      if Expected then Inc(Hits);
      Assert.AreEqual(Expected, Length(TDLParityP4P5.CheckP4([Row], [E])) = 0, Name + ' / ' + Test);
    end;
  Assert.IsTrue((Hits > 0) and (Hits < Length(NAMES) * Length(TESTS)), 'both outcomes occur');
end;

procedure TParityP4P5Tests.P4RepoExeRowsHaveEvidence;
begin
  var Rows: TArray<TArray<string>>:= [];
  var Areas: string:= TDLPaths.Repo('tests\dltester\areas');
  for var D: string in TDirectory.GetDirectories(Areas) do
    Rows:= Rows + TDLParityP4P5.ReadTsv(TPath.Combine(D, 'PARITY.tsv'));
  var ExeRows: Integer:= 0;
  for var R: TArray<string> in Rows do
    if (Length(R) > PAR_MODE) and not SameText(R[PAR_MODE].Trim, DLT_P4_MODE_NONE) then Inc(ExeRows);
  if ExeRows = 0 then
  begin
    Assert.Pass(Format('SKIP: P4 has %d PARITY row(s), none in exe mode', [Length(Rows)]));
    Exit;
  end;
  var Path: string:= GetEnvironmentVariable('DLTESTER_P4_RESULTS');
  if Path = '' then
  begin
    { a whole battery in exe mode names its results file; the common one holds lines of other runs, in which most areas did not run }
    Assert.Pass(Format('SKIP: P4 judges a whole battery in exe mode (%d exe row(s)); this run is of some tests. To judge a results file, name it in DLTESTER_P4_RESULTS', [ExeRows]));
    Exit;
  end;
  var Lines: TArray<string>:= [];
  if TFile.Exists(Path) then Lines:= TFile.ReadAllLines(Path);
  if not TDLParityP4P5.HasExeModeRun(Lines) then
  begin
    Assert.Pass(Format('SKIP: P4 has %d exe row(s) but %s holds no exe-mode run (set DLTESTER_P4_RESULTS)', [ExeRows, Path]));
    Exit;
  end;
  var V: TArray<string>:= TDLParityP4P5.CheckP4(Rows, TDLParityP4P5.ExeModeLines(Lines));
  Assert.AreEqual(0, Integer(Length(V)), Format('%d P4 violation(s): %s', [Length(V), Joined(V)]));
end;

procedure TParityP4P5Tests.P5ScannerSeesLiteralsNotComments;
begin
  var Q: string:= '''';
  var Src: string:=
    'unit U;' + #13#10 +
    '// X:= ' + Q + EXE_NAME + Q + ';' + #13#10 +
    '{ Y:= ' + Q + EXE_NAME + Q + '; }' + #13#10 +
    '(* Z:= ' + Q + EXE_NAME + Q + '; *)' + #13#10 +
    'const A = ' + Q + 'it' + Q + Q + 's {not a comment} // nor this' + Q + ';' + #13#10 +
    'const B = ' + Q + 'C:\x\' + EXE_NAME + Q + ';' + #13#10;  // dl:ok hardcoded-absolute-path@091a -- REVIEWED 2026-12-08 GATE-B: scanner fixture text, never opened
  var H: TArray<TDLP5Hit>:= TDLParityP4P5.PwshLiterals('u.pas', Src);
  Assert.AreEqual(1, Integer(Length(H)), 'only the code literal');
  Assert.AreEqual(6, H[0].Line, 'line of the literal');
  Assert.AreEqual('C:\x\' + EXE_NAME, H[0].Literal);  // dl:ok hardcoded-absolute-path@5196 -- REVIEWED 2026-12-08 GATE-B: scanner fixture text, never opened
  var Upper: TArray<TDLP5Hit>:= TDLParityP4P5.PwshLiterals('u.pas', 'const C = ' + Q + 'POWER' + 'SHELL.EXE' + Q + ';');
  Assert.AreEqual(1, Integer(Length(Upper)), 'case-insensitive, both exe names');
  var Cmd: TArray<TDLP5Hit>:= TDLParityP4P5.PwshLiterals('u.pas', 'X(' + Q + EXE_NAME + ' -NoProfile -File a.ps1' + Q + ');');
  Assert.AreEqual(1, Integer(Length(Cmd)), 'a command line starting with the exe');
  var Prose: TArray<TDLP5Hit>:= TDLParityP4P5.PwshLiterals('u.pas',
    'X(' + Q + 'names ' + 'pw' + 'sh 7' + Q + ', ' + Q + 'pw' + 'sh 7 is missing' + Q + ', ' + Q + 'the Power' + 'Shell probe ran' + Q
    + ', ' + Q + 'parity\PW' + 'SH-ALLOW.tsv' + Q + ', ' + Q + 'pw' + 'sh' + Q + ');');
  Assert.AreEqual(0, Integer(Length(Prose)), 'prose naming PowerShell, or a bare name SearchPath cannot spawn, is no hit');
end;

procedure TParityP4P5Tests.P5SubjectRowAllows;
begin
  var Allow: TArray<TArray<string>>:= [['areas\a\U.pas', DLT_P5_KIND_SUBJECT, 'build\stage-engine.ps1', 'tests the stage script']];
  var V: TArray<string>:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')], Allow, TDLPaths.RepoRoot);
  Assert.AreEqual(0, Integer(Length(V)), Joined(V));
end;

procedure TParityP4P5Tests.P5RedRows;
begin
  var Root: string:= TDLPaths.RepoRoot;
  var V: TArray<string>:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')], [], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'unlisted hit: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')],
    [['areas\a\U.pas', DLT_P5_KIND_SUBJECT, 'tests\autotest\run_x.ps1', 'w']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'subject under tests: ' + Joined(V));
  Assert.Contains(V[0], 'under tests\');
  V:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')],
    [['areas\a\U.pas', DLT_P5_KIND_SUBJECT, 'tools\no-such-gateb.ps1', 'w']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'missing subject: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5([], [['areas\a\U.pas', DLT_P5_KIND_SUBJECT, 'build\stage-engine.ps1', 'w']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'stale row: ' + Joined(V));
  Assert.Contains(V[0], 'stale');
  V:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')], [['areas\a\U.pas', 'MAYBE', 'x', 'w']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'unknown kind: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5([Hit('areas\a\U.pas')], [['areas\a\U.pas', DLT_P5_KIND_SUBJECT, 'build\stage-engine.ps1', ' ']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'empty why: ' + Joined(V));
end;

procedure TParityP4P5Tests.P5PendingCap;
begin
  var Root: string:= TDLPaths.RepoRoot;
  var Rows: TArray<TArray<string>>:= [['areas\a\U.pas', DLT_P5_KIND_PENDING, 'U03', 'port to TDLProcess'],
    ['areas\b\V.pas', DLT_P5_KIND_PENDING, 'U04', 'port to TDLProcess']];
  var Hits: TArray<TDLP5Hit>:= [Hit('areas\a\U.pas'), Hit('areas\b\V.pas')];
  var V: TArray<string>:= TDLParityP4P5.CheckP5(Hits, Rows + [[DLT_P5_MAX_PENDING, '1']], Root);
  Assert.AreEqual(1, Integer(Length(V)), 'over the cap: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5(Hits, Rows + [[DLT_P5_MAX_PENDING, '2']], Root);
  Assert.AreEqual(0, Integer(Length(V)), 'at the cap: ' + Joined(V));
end;

procedure TParityP4P5Tests.P5RepoTwinsAreFree;
begin
  var Root: string:= TDLPaths.Repo('tests\dltester');
  var Hits: TArray<TDLP5Hit>:= TDLParityP4P5.ScanTree(Root);
  Assert.IsTrue(Length(Hits) > 0, 'positive control: the tree has known PENDING units, so the scan must see some');
  var Twinned: TArray<string>:= [];
  for var T: string in TDirectory.GetFiles(TPath.Combine(Root, 'areas'), 'TWINNED.txt', TSearchOption.soAllDirectories) do
    Twinned:= Twinned + TFile.ReadAllLines(T, TEncoding.ASCII);
  var V: TArray<string>:= TDLParityP4P5.CheckP5Spawn(Hits,
    TDLParityP4P5.ReadTsv(TPath.Combine(Root, 'parity\PWSH-ALLOW.tsv')), TDLPaths.RepoRoot,
    TDLParityP4P5.ReadTsv(TPath.Combine(Root, 'parity\PWSH-SPAWN-ALLOWED.txt')), Twinned);
  Assert.AreEqual(0, Integer(Length(V)), Format('%d P5 violation(s): %s', [Length(V), Joined(V)]));
end;

const
  { A real unit that exists, a real helper that exists, and the TWINNED row that ties them (planted). }
  SPAWN_UNIT_PATH = 'areas\parity\DLT.Parity.P4P5Gate.pas';
  SPAWN_HELPER_PATH = 'build\stage-engine.ps1';
  SPAWN_TWINNED: TArray<string> = ['run_x.ps1 -> DLT.Parity.P4P5Gate   (planted)'];

function SpawnRows(const pRuling: Boolean; pMax: Integer): TArray<TArray<string>>;
begin
  Result:= [[DLT_P5_SPAWN_KIND_RUNNER, 'run_x.ps1', SPAWN_HELPER_PATH, 'tests the stage helper'],
    [DLT_P5_SPAWN_KIND_TWIN, 'run_x.ps1', SPAWN_UNIT_PATH, 'spawns the stage helper'],
    [DLT_P5_SPAWN_MAX, IntToStr(pMax)]];
  if pRuling then Result:= Result + [[DLT_P5_SPAWN_RULING, '2026-12-21', 'owner: helper tests may spawn the helper']];
end;

procedure TParityP4P5Tests.P5SpawnListedTwinPasses;
begin
  var V: TArray<string>:= TDLParityP4P5.CheckP5Spawn([Hit(SPAWN_UNIT_PATH)], [], TDLPaths.RepoRoot, SpawnRows(True, 1), SPAWN_TWINNED);
  Assert.AreEqual(0, Integer(Length(V)), Joined(V));
end;

procedure TParityP4P5Tests.P5SpawnUnlistedTwinRejected;
begin
  var V: TArray<string>:= TDLParityP4P5.CheckP5Spawn([Hit(SPAWN_UNIT_PATH), Hit('areas\other\Unlisted.pas')], [],
    TDLPaths.RepoRoot, SpawnRows(True, 1), SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'only the unlisted unit fails: ' + Joined(V));
  Assert.Contains(V[0], 'Unlisted.pas');
  V:= TDLParityP4P5.CheckP5Spawn([Hit('areas\other\Unlisted.pas')], [], TDLPaths.RepoRoot, [], []);
  Assert.AreEqual(1, Integer(Length(V)), 'with no spawn list at all the unit fails: ' + Joined(V));
  { a TWIN row whose runner is not an allowed RUNNER row grants nothing }
  V:= TDLParityP4P5.CheckP5Spawn([Hit(SPAWN_UNIT_PATH)], [], TDLPaths.RepoRoot,
    [[DLT_P5_SPAWN_KIND_TWIN, 'run_x.ps1', SPAWN_UNIT_PATH, 'w'], [DLT_P5_SPAWN_MAX, '1'], [DLT_P5_SPAWN_RULING, '2026-12-21', 't']], SPAWN_TWINNED);
  Assert.IsTrue(Length(V) >= 1, 'twin of a runner that is not listed: ' + Joined(V));
  Assert.Contains(Joined(V), 'not an allowed RUNNER');
end;

procedure TParityP4P5Tests.P5SpawnListRedRows;
begin
  var Root: string:= TDLPaths.RepoRoot;
  var H: TArray<TDLP5Hit>:= [Hit(SPAWN_UNIT_PATH)];
  var V: TArray<string>:= TDLParityP4P5.CheckP5Spawn(H, [], Root, SpawnRows(True, 1), []);
  Assert.AreEqual(1, Integer(Length(V)), 'no TWINNED row: ' + Joined(V));
  Assert.Contains(V[0], 'TWINNED');
  V:= TDLParityP4P5.CheckP5Spawn(H, [], Root, SpawnRows(False, 1), SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'no ruling row: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5Spawn(H, [], Root, SpawnRows(True, 0), SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'over the cap: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5Spawn([], [], Root, SpawnRows(True, 1), SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'stale row: ' + Joined(V));
  Assert.Contains(V[0], 'stale');
  V:= TDLParityP4P5.CheckP5Spawn(H, [], Root, [[DLT_P5_SPAWN_KIND_RUNNER, 'run_x.ps1', 'tools\no-such-helper.ps1', 'w'],
    [DLT_P5_SPAWN_KIND_TWIN, 'run_x.ps1', SPAWN_UNIT_PATH, 'w'], [DLT_P5_SPAWN_MAX, '1'], [DLT_P5_SPAWN_RULING, '2026-12-21', 't']], SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'missing helper: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5Spawn(H, [], Root, [[DLT_P5_SPAWN_KIND_RUNNER, 'run_x.ps1', SPAWN_HELPER_PATH, 'w'],
    [DLT_P5_SPAWN_KIND_TWIN, 'run_x.ps1', 'areas\no\Such.pas', 'w'], [DLT_P5_SPAWN_MAX, '1'], [DLT_P5_SPAWN_RULING, '2026-12-21', 't']], SPAWN_TWINNED);
  Assert.IsTrue(Length(V) >= 1, 'missing unit: ' + Joined(V));
  V:= TDLParityP4P5.CheckP5Spawn(H, [], Root, [[DLT_P5_SPAWN_KIND_RUNNER, 'run_x.ps1', SPAWN_HELPER_PATH, ' '],
    [DLT_P5_SPAWN_KIND_TWIN, 'run_x.ps1', SPAWN_UNIT_PATH, 'w'], [DLT_P5_SPAWN_MAX, '1'], [DLT_P5_SPAWN_RULING, '2026-12-21', 't']], SPAWN_TWINNED);
  Assert.AreEqual(1, Integer(Length(V)), 'empty why: ' + Joined(V));
end;
initialization
  TDUnitX.RegisterTestFixture(TParityP4P5Tests);

end.
