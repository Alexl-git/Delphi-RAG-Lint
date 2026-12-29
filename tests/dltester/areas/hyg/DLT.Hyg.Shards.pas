unit DLT.Hyg.Shards;

/// <summary>Pins what `DLBattery.exe run` does with a DLTester run: shards, engine, mode, evidence, and a shard that ends
/// WITHOUT its NUnit XML (a tester that died at start, or one killed at the time cap), which counts as a FAILED test.</summary>
/// <remarks>INTFIX-167 3b: a sharded run with a not-yet-existing DLTESTER_TEMP lost a shard at start (EInOutError,
/// exit 3, no XML); the run exited 2, but `shard=all tests= fail=` simply left its 625 tests out. Process route:
/// DLBattery.exe is spawned with --repo on a scratch tree. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>The runner's accounting, engine choice and mode.</summary>
  [TestFixture]
  [Category('hyg')]
  THygShardDeathTests = class
  public
    /// <summary>A scratch tree whose areas\ declare two categories (fa, fb) and whose tester exe is the stub engine
    /// (it does not know the DUnitX arguments and writes no XML): the three shards (fa, fb,
    /// the catch-all) all die, and the run reports each as one failed test -- a `[FAIL] DLTesterFake shard=&lt;name&gt;`
    /// line per shard, `shard=all tests=3 pass=0 fail=3`, exit 2 (a shard wrote no XML).</summary>
    [Test] procedure DeadShardCountsAsFailedTest;
    /// <summary>The full sharded run (what the release battery runs) in exe mode plans shard parity last, prints its P4
    /// evidence file, starts parity only after every other shard has ended although four may run at once, and keeps the
    /// evidence folder of a red run. With no mode given the full run IS exe mode. Control: --engine-mode inproc keeps the old order.</summary>
    /// <remarks>1.69: before this nothing set DLTESTER_ENGINE_MODE, so P4 SKIPped in every battery.</remarks>
    [Test] procedure FullRunIsExeModeWithParityLast;
    /// <summary>Shard timing (tests that measure seconds) is planned after every other shard and before parity, starts when the others have ended although
    /// four may run at once, and is also last in a run of named categories. Control: the category that is named after it runs before it.</summary>
    /// <remarks>2.8: the budget of the lint phases was red in every battery and green alone.</remarks>
    [Test] procedure TimingRunsAlone;
    /// <summary>A full run told by DLTESTER_P4_RESULTS to use a file that exists reads it and leaves its bytes alone; shard parity gets it in a copy together with
    /// the evidence of the run. Control: a name that does not exist yet is where the run writes.</summary>
    /// <remarks>2.7: the run deleted that file at the start, so evidence the caller had collected was lost.</remarks>
    [Test] procedure GivenEvidenceIsNeverTouched;
    /// <summary>--exclude-categories drops the shard and names it; mode and the catch-all stay those of the full run; an unknown name is fatal.</summary>
    [Test] procedure ExcludedCategoryIsNamedAndNotPlanned;
    /// <summary>An engine that does not exist stops the run before any test: --exe and DLTESTER_ENGINE_EXE each give exit 2 and a
    /// FATAL line with the missing path, and no shard starts.</summary>
    /// <remarks>1.69: TDLPaths.EngineExe fell back to the tree's own build, so the run judged another engine without saying so.</remarks>
    [Test] procedure MissingEngineIsFatal;
    /// <summary>TDLPaths.EngineExe raises EDLPathError with the path when DLTESTER_ENGINE_EXE names a file that is gone (an
    /// engine copy evicted in mid-run); control: with the variable empty it resolves as before.</summary>
    [Test] procedure EngineExeNeverFallsBackFromASetVariable;
    /// <summary>TDLBEngine.Hermetic puts the engine copy under the run's own folder, with its companion DLLs and without the
    /// manifest, so the copy dies with that run and no other run can delete it.</summary>
    /// <remarks>TEMPISO 1.70: with a cache shared in %TEMP% another lane's eviction deleted the copy a running DLTester pointed at.</remarks>
    [Test] procedure HermeticEngineUnderRootIsPrivate;
    /// <summary>TDLBEngine.Hermetic given &lt;dir&gt;\other.exe, beside a drag-lint.exe, returns a copy of other.exe.
    /// Control: drag-lint.exe still gives its own bytes.</summary>
    /// <remarks>1.71: it copied the folder and returned the drag-lint.exe in it, so a run judged another engine.</remarks>
    [Test] procedure HermeticEngineIsTheNamedFile;
    /// <summary>An engine with no rules\ folder beside it stops the run before any test: --exe, DLTESTER_ENGINE_EXE and the tree's own
    /// build each give exit 2 and a FATAL line naming the missing folder. Control: with rules\ the shards start.</summary>
    [Test] procedure EngineWithoutRulesIsFatal;
    /// <summary>A narrowed run judges the engine --exe names: with a stub engine as --exe one test that runs the engine is red, and
    /// green with the real engine. --exe selects exe mode over DLTESTER_ENGINE_MODE; an explicit --engine-mode wins, and inproc beside
    /// --exe is named in a note. Control: without --exe a narrowed run stays inproc.</summary>
    /// <remarks>2.6: a narrowed run was inproc even with --exe, so it judged the code linked into the tester.</remarks>
    [Test] procedure NarrowedRunJudgesTheNamedEngine;
  strict private
    /// <summary>A scratch tree with a fake area, the stub engine as the tester and as the tree's own engine (without one the
    /// runner stops at once; a full run hands this process no DLTESTER_ENGINE_EXE).</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pCategories">Categories the fake area declares, one attribute each.</param>
    /// <returns>The scratch root.</returns>
    function FakeTree(const pTag: string; const pCategories: array of string): string;
    /// <summary>Runs `DLBattery.exe run` on the fake tree.</summary>
    /// <param name="pRoot">FakeTree result.</param>
    /// <param name="pArgs">Arguments after --tester.</param>
    /// <returns>The process result.</returns>
    /// <remarks>RunDLBattery hands down no DLTESTER_P4_RESULTS / DLTESTER_RESULTS: in an exe-mode battery that file is the OUTER run's P4
    /// evidence, and a nested run would add its own lines to it (1.69 battery: 12424 false P4 rows).</remarks>
    function RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
  end;

  /// <summary>A test that checked nothing is reported as SKIP, not PASS (1.69.1: V152Hovercap read PASS with its index absent).</summary>
  [TestFixture]
  [Category('hyg')]
  THygSkipVisibleTests = class
  public
    /// <summary>DLBattery.exe run over the hygplant shard (its PlantedLeak and PlantedCwdLeak skip while DLTESTER_PLANT_LEAK is unset): a [SKIP] line with the
    /// reason, no [PASS] line for it, `pass=4 fail=0` and `skip=2` in the summary, exit 0. Control: Slow1 (a pass without a text) is a [PASS].</summary>
    [Test] procedure SkippedTestIsNotAPass;
    /// <summary>TDLRunLogger.SkipLine: the prefix, the name with the fixture once, a tab and the one-line reason.</summary>
    [Test] procedure SkipLineFormat;
    /// <summary>A child whose companion DLLs are missing says so: an engine copy with no DLL beside it gives the loader status in StdErr
    /// (twin of run_exe_start_hint_guard.ps1 for every Delphi twin at once). Control: the intact engine, and exit code 1, give no hint.</summary>
    [Test] procedure ChildThatNeverStartedSaysWhy;
    /// <summary>Source guard over areas\**\*.pas: a literal Assert.Pass text starts with SKIP, so the line says what it is.
    /// Control: the scanner flags a planted pass whose text does not say SKIP, and not the SKIP form.</summary>
    [Test] procedure EveryPassTextSaysSkip;
  end;

implementation

uses
  System.RegularExpressions,
  DLT.RunLogger,
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Engine,
  DLB.Tester,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp;

const
  FAKE_TESTER = 'DLTesterFake';
  RUNNER_TIMEOUT_MS = 180000;
  EXIT_NO_XML = 2; { the exe is missing / crashed / wrote no XML }
  ENGINE_VAR = 'DLTESTER_ENGINE_EXE';
  P4_VAR = 'DLTESTER_P4_RESULTS';
  OWN_RULES = 'src\cli\Win64\Debug\rules';
  DEAD_SHARDS: array[0..2] of string = ('fa', 'fb', 'uncategorised');

function THygShardDeathTests.FakeTree(const pTag: string; const pCategories: array of string): string;
begin
  Result:= TDLTemp.NewTestDir('HygShards', pTag);
  var Here: string:= TPath.Combine(Result, 'tests\dltester');
  TDLTemp.EnsureDir(TPath.Combine(Here, 'areas\fake'));
  TDLTemp.EnsureDir(TPath.Combine(Here, 'Win64\Debug'));
  var Src: string:= 'unit DLT.Fake;'#13#10'interface'#13#10'type'#13#10;
  for var C: string in pCategories do
    Src:= Src + '  [Category(''' + C + ''')] TFake' + C + ' = class end;'#13#10;
  TFile.WriteAllText(TPath.Combine(Here, 'areas\fake\DLT.Fake.pas'), Src + 'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var StubExe: string:= TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe');
  Assert.IsTrue(TFile.Exists(StubExe), 'premise: ' + StubExe + ' exists (built by DLBattery.exe build)');
  TFile.Copy(StubExe, TPath.Combine(Here, 'Win64\Debug\' + FAKE_TESTER + '.exe'));
  TDLTemp.EnsureDir(TPath.Combine(Result, 'src\cli\Win64\Debug'));
  TFile.Copy(StubExe, TPath.Combine(Result, 'src\cli\Win64\Debug\drag-lint.exe'));
  TDLTemp.EnsureDir(TPath.Combine(Result, OWN_RULES));  // the runner refuses an engine without rules\
end;

function THygShardDeathTests.RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['run', '--repo', pRoot, '--tester', FAKE_TESTER];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= RunDLBattery(A, pRoot, RUNNER_TIMEOUT_MS);
end;

procedure THygShardDeathTests.FullRunIsExeModeWithParityLast;
const
  PARITY_FAIL = '[FAIL] ' + FAKE_TESTER + ' shard=parity ';
  EVIDENCE = ' mode=exe P4 evidence: ';
begin
  // three parity attributes: by fixture count parity would be planned FIRST
  var Root: string:= FakeTree('p4', ['fa', 'fb', 'parity', 'parity', 'parity']);
  var Plan: string:= RunFake(Root, ['--plan-only', '--engine-mode', 'exe']).Both;
  Assert.IsTrue(Plan.Contains(' mode=exe'), 'the plan names the mode; ' + Plan);
  Assert.IsTrue(Plan.IndexOf('PLAN shard=parity') > Plan.IndexOf('PLAN shard=uncategorised'), 'parity is planned last; ' + Plan);
  var InProc: string:= RunFake(Root, ['--plan-only', '--engine-mode', 'inproc']).Both;
  Assert.IsTrue(InProc.Contains(' mode=inproc'), 'control: --engine-mode inproc; ' + InProc);
  Assert.IsTrue(InProc.IndexOf('PLAN shard=parity') < InProc.IndexOf('PLAN shard=fa'), 'control: without P4 the order is by fixture count; ' + InProc);
  // the outer run's evidence file, as an exe-mode battery hands it down
  var Outer: string:= TPath.Combine(Root, 'outer-results.tsv');
  TFile.WriteAllText(Outer, 'outer evidence', TEncoding.ASCII);
  var Saved: string:= GetEnvironmentVariable(P4_VAR);
  var Text: string;
  SetEnvironmentVariable(PChar(P4_VAR), PChar(Outer));
  try
    Text:= RunFake(Root, ['--no-build', '--shard-jobs', '4', '--engine-mode', 'exe']).Both;
  finally
    SetEnvironmentVariable(PChar(P4_VAR), if Saved = '' then nil else PChar(Saved));
  end;
  Assert.IsTrue(TFile.Exists(Outer), 'a nested run leaves the outer run''s evidence alone; ' + Text);
  Assert.IsTrue(Text.Contains(EVIDENCE), 'the run names its P4 evidence file; ' + Text);
  for var S: string in DEAD_SHARDS do
    Assert.IsTrue(Text.IndexOf(PARITY_FAIL) > Text.IndexOf('[FAIL] ' + FAKE_TESTER + ' shard=' + S + ' '), 'parity ends after ' + S + '; ' + Text);
  Assert.IsTrue(Text.Contains('results and failures.log of this run: '), 'a red run keeps its results; ' + Text);
end;

procedure THygShardDeathTests.TimingRunsAlone;
const
  TIMING_PLAN = 'PLAN shard=timing';
  FAIL_LINE = '[FAIL] ' + FAKE_TESTER + ' shard=';
begin
  // three attributes: by fixture count timing would be planned FIRST
  var Root: string:= FakeTree('timing', ['fa', 'fb', 'timing', 'timing', 'timing', 'parity']);
  var Plan: string:= RunFake(Root, ['--plan-only', '--engine-mode', 'exe']).Both;
  Assert.IsTrue(Plan.IndexOf(TIMING_PLAN) > Plan.IndexOf('PLAN shard=uncategorised'), 'timing is planned after the others; ' + Plan);
  Assert.IsTrue(Plan.IndexOf('PLAN shard=parity') > Plan.IndexOf(TIMING_PLAN), 'parity stays the last one; ' + Plan);
  var Named: string:= RunFake(Root, ['--plan-only', '--engine-mode', 'exe', '--categories', 'timing,fa']).Both;
  Assert.IsTrue(Named.IndexOf('PLAN shard=fa') >= 0, 'control: fa is planned; ' + Named);
  Assert.IsTrue(Named.IndexOf(TIMING_PLAN) > Named.IndexOf('PLAN shard=fa'), 'last among named categories too; ' + Named);
  var Text: string:= RunFake(Root, ['--no-build', '--shard-jobs', '4', '--engine-mode', 'exe']).Both;
  for var S: string in DEAD_SHARDS do
    Assert.IsTrue(Text.IndexOf(FAIL_LINE + 'timing ') > Text.IndexOf(FAIL_LINE + S + ' '), 'timing ends after ' + S + '; ' + Text);
  Assert.IsTrue(Text.IndexOf(FAIL_LINE + 'parity ') > Text.IndexOf(FAIL_LINE + 'timing '), 'parity ends after timing; ' + Text);
end;

procedure THygShardDeathTests.GivenEvidenceIsNeverTouched;
const
  GIVEN_TEXT = 'exe'#9'evidence of the caller';
  FOLDER_LINE = 'results and failures.log of this run: ';

  function RunWith(const pRoot, pFile: string): string;
  begin
    var Saved: string:= GetEnvironmentVariable(P4_VAR);
    SetEnvironmentVariable(PChar(P4_VAR), PChar(pFile));
    try // not RunDLBattery, which clears the variable
      Result:= TDLProcess.Run(DLBatteryExe, ['run', '--repo', pRoot, '--tester', FAKE_TESTER, '--no-build', '--engine-mode', 'exe'], pRoot, RUNNER_TIMEOUT_MS).Both;
    finally
      SetEnvironmentVariable(PChar(P4_VAR), if Saved = '' then nil else PChar(Saved));
    end;
  end;

begin
  var Root: string:= FakeTree('given', ['fa', 'parity']);
  var Given: string:= TPath.Combine(Root, 'given.tsv');
  TFile.WriteAllText(Given, GIVEN_TEXT, TEncoding.ASCII);
  var Text: string:= RunWith(Root, Given);
  Assert.IsTrue(TFile.Exists(Given), 'the file is still there; ' + Text);
  Assert.AreEqual(GIVEN_TEXT, TFile.ReadAllText(Given), 'with the same bytes');
  Assert.IsTrue(Text.Contains('NOTE: DLTESTER_P4_RESULTS names a file that exists: ' + Given), 'the run says what it does with it; ' + Text);
  var M: TMatch:= TRegEx.Match(Text, FOLDER_LINE + '(.+)');
  Assert.IsTrue(M.Success, 'premise: the red run keeps its folder; ' + Text);
  var Folder: string:= M.Groups[1].Value.Trim;
  Assert.IsTrue(TFile.ReadAllText(TPath.Combine(Folder, 'evidence.tsv')).StartsWith(GIVEN_TEXT), 'shard parity gets a copy of it');
  TDirectory.Delete(Folder, True);
  var Own: string:= TPath.Combine(Root, 'new.tsv');
  Assert.IsTrue(RunWith(Root, Own).Contains('P4 evidence: ' + Own + ' '), 'control: a new name is where the run writes');
end;

procedure THygShardDeathTests.ExcludedCategoryIsNamedAndNotPlanned;
begin
  var Root: string:= FakeTree('excl', ['fa', 'fb', 'parity']);
  var Plan: string:= RunFake(Root, ['--plan-only', '--exclude-categories', 'fb']).Both;
  Assert.IsFalse(Plan.Contains('PLAN shard=fb '), 'the excluded shard is not planned; ' + Plan);
  Assert.IsTrue(Plan.Contains('NOT RUN category=fb'), 'it is named; ' + Plan);
  Assert.IsTrue(Plan.Contains('PLAN shard=fa ') and Plan.Contains('PLAN shard=uncategorised'), 'the others stay; ' + Plan);
  Assert.IsTrue(Plan.Contains('--exclude:') and Plan.Substring(Plan.IndexOf('PLAN shard=uncategorised')).Contains('fb'), 'the catch-all does not pick it up; ' + Plan);
  Assert.IsTrue(Plan.Contains(' mode=exe'), 'still the full run; ' + Plan);
  Assert.AreEqual(DLB_EXIT_NO_MATCH, Integer(RunFake(Root, ['--plan-only', '--exclude-categories', 'nosuch']).ExitCode), 'an unknown category is fatal');
end;

procedure THygShardDeathTests.DeadShardCountsAsFailedTest;
begin
  var R: TDLProcResult:= RunFake(FakeTree('fake', ['fa', 'fb']), ['--no-build', '--shard-jobs', '2']);
  var Text: string:= R.Both;
  Assert.IsFalse(R.TimedOut, 'runner timed out; ' + Text);
  Assert.IsTrue(Text.Contains('wrote no XML'), 'positive control: the shards really died without XML; ' + Text);
  for var S: string in DEAD_SHARDS do
    Assert.IsTrue(Text.Contains('[FAIL] ' + FAKE_TESTER + ' shard=' + S + ' '), 'a [FAIL] line for dead shard ' + S + '; ' + Text);
  Assert.IsTrue(Text.Contains(Format('DLTESTER %s shard=all tests=%d pass=0 fail=%d ', [FAKE_TESTER, Length(DEAD_SHARDS), Length(DEAD_SHARDS)])),
    'the dead shards are counted as failed tests in the shard=all line; ' + Text);
  Assert.AreEqual(EXIT_NO_XML, R.ExitCode, 'exit code; ' + Text);
end;

procedure THygShardDeathTests.MissingEngineIsFatal;
begin
  var Root: string:= FakeTree('noengine', ['fa']);
  var Gone: string:= TPath.Combine(Root, 'gone\drag-lint.exe');
  var Saved: string:= GetEnvironmentVariable(ENGINE_VAR);
  var ByArg, ByVar: TDLProcResult;
  ByArg:= RunFake(Root, ['--no-build', '--exe', Gone]);
  SetEnvironmentVariable(PChar(ENGINE_VAR), PChar(Gone));
  try
    ByVar:= RunFake(Root, ['--no-build']);
  finally
    SetEnvironmentVariable(PChar(ENGINE_VAR), if Saved = '' then nil else PChar(Saved));
  end;
  for var R: TDLProcResult in [ByVar, ByArg] do
  begin
    Assert.AreEqual(EXIT_NO_XML, R.ExitCode, 'exit code; ' + R.Both);
    Assert.IsTrue(R.Both.Contains('FATAL: ') and R.Both.Contains(Gone), 'a FATAL line with the missing path; ' + R.Both);
    Assert.IsFalse(R.Both.Contains(' shard='), 'no shard ran; ' + R.Both);
  end;
end;

procedure THygShardDeathTests.EngineExeNeverFallsBackFromASetVariable;
begin
  var Gone: string:= TPath.Combine(TDLTemp.NewTestDir('HygShards', 'evicted'), 'drag-lint.exe');
  var Saved: string:= GetEnvironmentVariable(ENGINE_VAR);
  try
    SetEnvironmentVariable(PChar(ENGINE_VAR), nil);
    Assert.AreNotEqual(Gone, TDLPaths.EngineExe, 'control: without the variable the tree decides');
    SetEnvironmentVariable(PChar(ENGINE_VAR), PChar(Gone));
    var Msg: string:= '';
    try
      Msg:= 'returned ' + TDLPaths.EngineExe;
    except
      on E: EDLPathError do Msg:= E.Message;
    end;
    Assert.IsTrue(Msg.StartsWith(ENGINE_VAR) and Msg.Contains(Gone), 'EDLPathError names the variable and the path; ' + Msg);
  finally
    SetEnvironmentVariable(PChar(ENGINE_VAR), if Saved = '' then nil else PChar(Saved));
  end;
end;

procedure THygShardDeathTests.HermeticEngineUnderRootIsPrivate;
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'private');
  var Dir: string:= TPath.Combine(Root, 'e1');
  var Own: string:= TPath.Combine(Root, 'run');
  TDLTemp.EnsureDir(Dir);
  TDLTemp.EnsureDir(Own);
  for var F: string in ['drag-lint.exe', 'WebView2Loader.dll', 'drag-lint.json'] do TFile.WriteAllText(TPath.Combine(Dir, F), 'fake', TEncoding.ASCII);
  TDLTemp.EnsureDir(TPath.Combine(Dir, 'yadf2'));
  TFile.WriteAllText(TPath.Combine(Dir, 'yadf2\YADF2.exe'), 'fake', TEncoding.ASCII);
  var OwnExe: string:= TDLBEngine.Hermetic(TPath.Combine(Dir, 'drag-lint.exe'), Own);
  Assert.IsTrue(OwnExe.StartsWith(Own + '\', True) and TFile.Exists(OwnExe), 'the copy lies under the run''s own folder; ' + OwnExe);
  Assert.IsTrue(TFile.Exists(TPath.Combine(ExtractFileDir(OwnExe), 'WebView2Loader.dll')), 'with its companion DLL');
  Assert.IsTrue(TFile.Exists(TPath.Combine(ExtractFileDir(OwnExe), 'yadf2\YADF2.exe')), 'with the method formatter, which format-method starts from its own folder');
  Assert.IsFalse(TFile.Exists(TPath.Combine(ExtractFileDir(OwnExe), 'drag-lint.json')), 'without the manifest, which names real databases');
end;

procedure THygShardDeathTests.HermeticEngineIsTheNamedFile;
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'named');
  var Dir: string:= TPath.Combine(Root, 'eng');
  TDLTemp.EnsureDir(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.exe'), 'AAAA', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'other.exe'), 'BBBB', TEncoding.ASCII);
  for var Run: string in ['r1', 'r2'] do TDLTemp.EnsureDir(TPath.Combine(Root, Run));
  Assert.AreEqual('BBBB', TFile.ReadAllText(TDLBEngine.Hermetic(TPath.Combine(Dir, 'other.exe'), TPath.Combine(Root, 'r1'))), 'the copy holds the named file''s bytes');
  Assert.AreEqual('AAAA', TFile.ReadAllText(TDLBEngine.Hermetic(TPath.Combine(Dir, 'drag-lint.exe'), TPath.Combine(Root, 'r2'))), 'control: drag-lint.exe');
end;

procedure THygShardDeathTests.EngineWithoutRulesIsFatal;
begin
  var Root: string:= FakeTree('norules', ['fa']);
  var Dir: string:= TPath.Combine(Root, 'eng');
  var Exe: string:= TPath.Combine(Dir, 'drag-lint.exe');
  TDLTemp.EnsureDir(Dir);
  TFile.Copy(TPath.Combine(Root, 'src\cli\Win64\Debug\drag-lint.exe'), Exe);
  var Saved: string:= GetEnvironmentVariable(ENGINE_VAR);
  var ByVar, ByTree, Control: TDLProcResult;
  var ByArg: TDLProcResult:= RunFake(Root, ['--no-build', '--exe', Exe]);
  try
    SetEnvironmentVariable(PChar(ENGINE_VAR), PChar(Exe));
    ByVar:= RunFake(Root, ['--no-build']);
    SetEnvironmentVariable(PChar(ENGINE_VAR), nil);
    Control:= RunFake(Root, ['--no-build']);
    TDirectory.Delete(TPath.Combine(Root, OWN_RULES));
    ByTree:= RunFake(Root, ['--no-build']);
  finally
    SetEnvironmentVariable(PChar(ENGINE_VAR), if Saved = '' then nil else PChar(Saved));
  end;
  Assert.IsTrue(Control.Both.Contains(' shard='), 'control: with rules\ the shards start; ' + Control.Both);
  for var R: TDLProcResult in [ByArg, ByVar, ByTree] do
  begin
    Assert.AreEqual(EXIT_NO_XML, R.ExitCode, 'exit code; ' + R.Both);
    Assert.IsTrue(R.Both.Contains('FATAL: no rules folder'), 'a FATAL line names the missing folder; ' + R.Both);
    Assert.IsFalse(R.Both.Contains(' shard='), 'no shard ran; ' + R.Both);
  end;
end;

procedure THygShardDeathTests.NarrowedRunJudgesTheNamedEngine;
const
  MODE_VAR = 'DLTESTER_ENGINE_MODE';
  ONE_TEST = 'DLT.SelfTest.Harness.TDLHarnessSelfTest.VersionRunsInProcess';
  ONE_LINE = 'TDLHarnessSelfTest.VersionRunsInProcess';

  function RunReal(const pArgs: array of string): TDLProcResult;
  begin
    var A: TArray<string>:= ['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--run', ONE_TEST];
    for var S: string in pArgs do
      A:= A + [S];
    Result:= RunDLBattery(A, '', RUNNER_TIMEOUT_MS);
  end;

begin
  var Real: string:= TDLPaths.EngineExe;
  var Dir: string:= TDLTemp.NewTestDir('HygShards', 'stubexe');
  var Stub: string:= TPath.Combine(Dir, 'drag-lint.exe');
  TFile.Copy(TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe'), Stub);
  TDLTemp.EnsureDir(TPath.Combine(Dir, 'rules'));
  var Saved: string:= GetEnvironmentVariable(MODE_VAR);
  var ByStub, ByReal, OverVar, Forced: TDLProcResult;
  var NoExe: string;
  try
    SetEnvironmentVariable(PChar(MODE_VAR), nil);
    ByStub:= RunReal(['--exe', Stub]);
    ByReal:= RunReal(['--exe', Real]);
    Forced:= RunReal(['--exe', Stub, '--engine-mode', 'inproc']);
    NoExe := RunReal(['--plan-only']).Both;
    SetEnvironmentVariable(PChar(MODE_VAR), 'inproc');
    OverVar:= RunReal(['--exe', Stub]);
  finally
    SetEnvironmentVariable(PChar(MODE_VAR), if Saved = '' then nil else PChar(Saved));
  end;
  for var R: TDLProcResult in [ByStub, OverVar] do
  begin
    Assert.AreEqual(1, R.ExitCode, 'a stub engine turns the narrowed run red; ' + R.Both);
    Assert.IsTrue(R.Both.Contains('[FAIL] ') and R.Both.Contains(ONE_LINE), 'the engine test is the failed one; ' + R.Both);
  end;
  Assert.AreEqual(0, ByReal.ExitCode, 'control: the real engine passes the same test; ' + ByReal.Both);
  Assert.IsTrue(ByReal.Both.Contains('mode=exe'), 'control: it ran in exe mode; ' + ByReal.Both);
  Assert.AreEqual(0, Forced.ExitCode, 'an explicit --engine-mode inproc tests the linked code; ' + Forced.Both);
  Assert.IsTrue(Forced.Both.Contains('NOTE: --engine-mode inproc: --exe is not the engine'), 'and the run says so; ' + Forced.Both);
  Assert.IsTrue(NoExe.Contains(' mode=inproc'), 'control: without --exe a narrowed run stays inproc; ' + NoExe);
end;

procedure THygSkipVisibleTests.SkippedTestIsNotAPass;
const
  LEAK_VAR = 'DLTESTER_PLANT_LEAK';
  PLANT = 'THygPlantTests.PlantedLeak';
begin
  var Saved: string:= GetEnvironmentVariable(LEAK_VAR);
  SetEnvironmentVariable(LEAK_VAR, nil);
  var R: TDLProcResult;
  try
    R:= RunDLBattery(['run', '--repo', TDLPaths.RepoRoot, '--no-build', '--tester', TPath.GetFileNameWithoutExtension(ParamStr(0)), '--include', 'hygplant',
      '--exe', TDLPaths.EngineExe], '', RUNNER_TIMEOUT_MS);
  finally
    SetEnvironmentVariable(LEAK_VAR, if Saved = '' then nil else PChar(Saved));
  end;
  Assert.AreEqual(0, R.ExitCode, 'a skip does not fail the run; ' + R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, '\[SKIP\] \S*' + PLANT + '  SKIP: plant off'), 'a [SKIP] line with the reason; ' + R.Both);
  Assert.IsFalse(TRegEx.IsMatch(R.Both, '\[PASS\] \S*' + PLANT), 'no [PASS] line for it; ' + R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, '\[PASS\] \S*THygPlantTests\.Slow1'), 'control: a real pass stays a pass; ' + R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'tests=6 pass=4 fail=0 seconds=\S+ skip=2'), 'the summary counts it apart; ' + R.Both);
end;

procedure THygSkipVisibleTests.SkipLineFormat;
begin
  Assert.AreEqual('DLT.Skip: TFoo.Bar'#9'SKIP: a b', TDLRunLogger.SkipLine('TFoo', 'Bar', 'SKIP: a'#13#10'b'));
  Assert.AreEqual('DLT.Skip: TFoo.Bar'#9'SKIP', TDLRunLogger.SkipLine('TFoo', 'TFoo.Bar', 'SKIP'), 'the fixture is named once');
end;

procedure THygSkipVisibleTests.ChildThatNeverStartedSaysWhy;
const
  HINT = 'failed to start (0xC0000';
  NEEDED: AnsiString = 'kernel32.dll';
begin
  var Bare: string:= TPath.Combine(TDLTemp.NewTestDir('HygStart', 'bare'), 'drag-lint.exe');
  { Since 2.12 the engine starts without its own DLLs and says so itself (exit 10): the copy asks for a DLL of Windows that does not exist. }
  var Image: TBytes:= TFile.ReadAllBytes(TDLPaths.EngineExe);
  var Renamed: Integer:= 0;
  for var I: Integer:= 0 to High(Image) - Length(NEEDED) do
    if (Image[I] = Ord('k')) and CompareMem(@Image[I], PAnsiChar(NEEDED), Length(NEEDED)) then
    begin
      Image[I]:= Ord('q');
      Inc(Renamed);
    end;
  Assert.IsTrue(Renamed > 0, 'the engine imports kernel32.dll');
  TFile.WriteAllBytes(Bare, Image);
  var OldMode: UINT:= SetErrorMode(SEM_FAILCRITICALERRORS);  // inherited: the loader reports instead of opening a message box
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(Bare, ['--version'], '', RUNNER_TIMEOUT_MS);
  finally
    SetErrorMode(OldMode);
  end;
  Assert.IsTrue(R.StdErr.Contains(HINT) and R.StdErr.Contains(Bare), 'the hint names the status and the exe; exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
  R:= TDLProcess.Run(TDLPaths.EngineExe, ['--version'], '', RUNNER_TIMEOUT_MS);
  Assert.IsFalse(R.Both.Contains(HINT), 'control: an engine that ran gives no hint; ' + R.Both);
  Assert.AreEqual('', TDLProcess.StartFailureHint('x.exe', 1), 'control: an ordinary exit code gives no hint');
end;

procedure THygSkipVisibleTests.EveryPassTextSaysSkip;

  function Unnamed(const pText: string): TArray<string>;
  begin
    Result:= nil;
    for var M: TMatch in TRegEx.Matches(pText, 'Assert\.Pass\((?:Format\()?''(?!\[?SKIP)[^'']*''') do
      Result:= Result + [M.Value];
  end;

begin
  var Plant: string:= 'Assert.' + 'Pass(''nothing to do'');  Assert.' + 'Pass(''SKIP: no index'');';
  Assert.AreEqual<Integer>(1, Length(Unnamed(Plant)), 'control: the planted text without SKIP is flagged, the SKIP form is not');
  var Bad: string:= '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas'), '*.pas', TSearchOption.soAllDirectories) do
    for var Hit: string in Unnamed(TFile.ReadAllText(F, TEncoding.ANSI)) do
      Bad:= Bad + sLineBreak + ExtractFileName(F) + ': ' + Hit;
  Assert.AreEqual('', Bad, 'a pass with a text is a skip: start the text with SKIP, or use Assert.Pass without one');
end;

initialization
  TDUnitX.RegisterTestFixture(THygShardDeathTests);
  TDUnitX.RegisterTestFixture(THygSkipVisibleTests);

end.
