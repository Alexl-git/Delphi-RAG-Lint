unit DLT.Hyg.Shards;

/// <summary>Pins run_dltester.ps1's accounting of a shard that ends WITHOUT its NUnit XML (a tester that died at
/// start, or one killed at the time cap): it counts as a FAILED test, never as silently missing.</summary>
/// <remarks>INTFIX-167 3b: a sharded run with a not-yet-existing DLTESTER_TEMP lost a shard at start (EInOutError,
/// exit 3, no XML); the run exited 2, but `shard=all tests= fail=` simply left its 625 tests out. Process route:
/// the runner is a SPAWNED pwsh on a copy of run_dltester.ps1 in a scratch tree. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>run_dltester.ps1 dead-shard accounting.</summary>
  [TestFixture]
  [Category('hyg')]
  THygShardDeathTests = class
  public
    /// <summary>A copy of run_dltester.ps1 in a scratch tree whose areas\ declare two categories (fa, fb) and whose
    /// tester exe is a copy of where.exe (it rejects the DUnitX arguments and writes no XML): the three shards (fa, fb,
    /// the catch-all) all die, and the run reports each as one failed test -- a `[FAIL] DLTesterFake shard=&lt;name&gt;`
    /// line per shard, `shard=all tests=3 pass=0 fail=3`, exit 2 (a shard wrote no XML).</summary>
    [Test] procedure DeadShardCountsAsFailedTest;
    /// <summary>The full sharded run (what the release battery runs) in exe mode plans shard parity last, prints its P4
    /// evidence file, starts parity only after every other shard has ended although four may run at once, and keeps the
    /// evidence folder of a red run. With no mode given the full run IS exe mode. Control: -EngineMode inproc keeps the old order.</summary>
    /// <remarks>1.69: before this nothing set DLTESTER_ENGINE_MODE, so P4 SKIPped in every battery.</remarks>
    [Test] procedure FullRunIsExeModeWithParityLast;
    /// <summary>-ExcludeCategories drops the shard and names it; mode and the catch-all stay those of the full run; an unknown name is fatal.</summary>
    [Test] procedure ExcludedCategoryIsNamedAndNotPlanned;
    /// <summary>An engine that does not exist stops the run before any test: -Exe and DLTESTER_ENGINE_EXE each give exit 2 and a
    /// FATAL line with the missing path, and no shard starts.</summary>
    /// <remarks>1.69: TDLPaths.EngineExe fell back to the tree's own build, so the run judged another engine without saying so.</remarks>
    [Test] procedure MissingEngineIsFatal;
    /// <summary>TDLPaths.EngineExe raises EDLPathError with the path when DLTESTER_ENGINE_EXE names a file that is gone (an
    /// engine copy evicted in mid-run); control: with the variable empty it resolves as before.</summary>
    [Test] procedure EngineExeNeverFallsBackFromASetVariable;
    /// <summary>Get-HermeticEngine rebuilds a cache entry that lost its drag-lint.exe and returns a path that exists.</summary>
    /// <remarks>1.69: such an entry (an eviction that met a locked file) made every later call return a path that was not there.</remarks>
    [Test] procedure HermeticEntryWithoutExeIsRebuilt;
    /// <summary>Get-HermeticEngine's keep-the-newest-3 eviction never deletes an entry a LIVE process leased: one process
    /// asks for four different engines and the first entry survives the fourth call's eviction. Control: an older entry
    /// whose only lease names a dead pid is still evicted.</summary>
    /// <remarks>TEMPISO 1.70: with ~18 lanes on one machine each lane's engine is its own key in the shared
    /// %TEMP%\drag-lint-hermetic; another lane's eviction deleted the copy a running DLTester pointed at (3888 failures
    /// "DLTESTER_ENGINE_EXE names an engine that is not there" in one broad run).</remarks>
    [Test] procedure HermeticEvictionSparesALiveLease;
    /// <summary>Get-HermeticEngine -Root &lt;dir&gt; puts the engine copy under that run's own folder (with its companion DLLs)
    /// and never touches the shared %TEMP%\drag-lint-hermetic cache.</summary>
    /// <remarks>TEMPISO 1.70: run_dltester.ps1 passes its per-run work folder, so the copy dies with that run and no
    /// other run can delete it.</remarks>
    [Test] procedure HermeticEngineUnderRootIsPrivate;
    /// <summary>Get-HermeticEngine given &lt;dir&gt;\other.exe, beside a drag-lint.exe, returns a copy of other.exe: under
    /// -Root and in the shared cache, where both files share size and write time. Control: drag-lint.exe still gives its own bytes.</summary>
    /// <remarks>1.71: it copied the folder and returned the drag-lint.exe in it, so a run judged another engine.</remarks>
    [Test] procedure HermeticEngineIsTheNamedFile;
    /// <summary>An engine with no rules\ folder beside it stops the run before any test: -Exe, DLTESTER_ENGINE_EXE and the tree's own
    /// build each give exit 2 and a FATAL line naming the missing folder. Control: with rules\ the shards start.</summary>
    [Test] procedure EngineWithoutRulesIsFatal;
    /// <summary>A narrowed run judges the engine -Exe names: with a stub engine as -Exe one test that runs the engine is red, and
    /// green with the real engine. -Exe selects exe mode over DLTESTER_ENGINE_MODE; an explicit -EngineMode wins, and inproc beside
    /// -Exe is named in a note. Control: without -Exe a narrowed run stays inproc.</summary>
    /// <remarks>2.6: a narrowed run was inproc even with -Exe, so it judged the code linked into the tester.</remarks>
    [Test] procedure NarrowedRunJudgesTheNamedEngine;
  strict private
    /// <summary>A scratch tree with a copy of run_dltester.ps1, a fake area, where.exe as the tester and where.exe as the tree's own
    /// engine (without one the runner stops at once; a full run hands this process no DLTESTER_ENGINE_EXE).</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pCategories">Categories the fake area declares, one attribute each.</param>
    /// <returns>The scratch root.</returns>
    function FakeTree(const pTag: string; const pCategories: array of string): string;
    /// <summary>Runs the copied runner in the fake tree.</summary>
    /// <param name="pRoot">FakeTree result.</param>
    /// <param name="pArgs">Arguments after -Tester.</param>
    /// <returns>The process result.</returns>
    /// <remarks>The child gets no DLTESTER_P4_RESULTS / DLTESTER_RESULTS: a nested full run deletes the file it is told to
    /// write, and in an exe-mode battery that is the OUTER run's P4 evidence (1.69 battery: 12424 false P4 rows).</remarks>
    function RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
  end;

  /// <summary>A test that checked nothing is reported as SKIP, not PASS (1.69.1: V152Hovercap read PASS with its index absent).</summary>
  [TestFixture]
  [Category('hyg')]
  THygSkipVisibleTests = class
  public
    /// <summary>run_dltester.ps1 over the hygplant shard (its PlantedLeak and PlantedCwdLeak skip while DLTESTER_PLANT_LEAK is unset): a [SKIP] line with the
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
  DLT.Paths,
  DLT.Temp;

const
  FAKE_TESTER = 'DLTesterFake';
  RUNNER_TIMEOUT_MS = 180000;
  EXIT_NO_XML = 2; { run_dltester.ps1: the exe is missing / crashed / wrote no XML }
  ENGINE_VAR = 'DLTESTER_ENGINE_EXE';
  P4_VAR = 'DLTESTER_P4_RESULTS';
  RESULTS_VAR = 'DLTESTER_RESULTS';
  OWN_RULES = 'src\cli\Win64\Debug\rules';
  DEAD_SHARDS: array[0..2] of string = ('fa', 'fb', 'uncategorised');

function THygShardDeathTests.FakeTree(const pTag: string; const pCategories: array of string): string;
begin
  Result:= TDLTemp.NewTestDir('HygShards', pTag);
  var Here: string:= TPath.Combine(Result, 'tests\dltester');
  TDLTemp.EnsureDir(TPath.Combine(Here, 'areas\fake'));
  TDLTemp.EnsureDir(TPath.Combine(Here, 'Win64\Debug'));
  TFile.Copy(TDLPaths.Repo('tests\dltester\run_dltester.ps1'), TPath.Combine(Here, 'run_dltester.ps1'));
  { v210 TAILS21E: with -Exe the runner dot-sources tests\autotest\lib\HermeticEngine.ps1 (TEMPISO 1.70); without it in
    the scratch tree the "with rules\ the shards start" control died on a missing script, not on the rules check }
  TDLTemp.EnsureDir(TPath.Combine(Result, 'tests\autotest\lib'));
  TFile.Copy(TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1'), TPath.Combine(Result, 'tests\autotest\lib\HermeticEngine.ps1'));
  var Src: string:= 'unit DLT.Fake;'#13#10'interface'#13#10'type'#13#10;
  for var C: string in pCategories do
    Src:= Src + '  [Category(''' + C + ''')] TFake' + C + ' = class end;'#13#10;
  TFile.WriteAllText(TPath.Combine(Here, 'areas\fake\DLT.Fake.pas'), Src + 'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var StubExe: string:= TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe');
  Assert.IsTrue(TFile.Exists(StubExe), 'premise: ' + StubExe + ' exists (built by build_dltester.ps1)');
  TFile.Copy(StubExe, TPath.Combine(Here, 'Win64\Debug\' + FAKE_TESTER + '.exe'));
  TDLTemp.EnsureDir(TPath.Combine(Result, 'src\cli\Win64\Debug'));
  TFile.Copy(StubExe, TPath.Combine(Result, 'src\cli\Win64\Debug\drag-lint.exe'));
  TDLTemp.EnsureDir(TPath.Combine(Result, OWN_RULES));  // the runner refuses an engine without rules\
end;

function THygShardDeathTests.RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', TPath.Combine(pRoot, 'tests\dltester\run_dltester.ps1'), '-Tester', FAKE_TESTER];
  for var S: string in pArgs do
    A:= A + [S];
  var SavedP4: string:= GetEnvironmentVariable(P4_VAR);
  var SavedResults: string:= GetEnvironmentVariable(RESULTS_VAR);
  SetEnvironmentVariable(PChar(P4_VAR), nil);
  SetEnvironmentVariable(PChar(RESULTS_VAR), nil);
  try
    Result:= TDLProcess.Run('pwsh.exe', A, pRoot, RUNNER_TIMEOUT_MS);
  finally
    SetEnvironmentVariable(PChar(P4_VAR), if SavedP4 = '' then nil else PChar(SavedP4));
    SetEnvironmentVariable(PChar(RESULTS_VAR), if SavedResults = '' then nil else PChar(SavedResults));
  end;
end;

procedure THygShardDeathTests.FullRunIsExeModeWithParityLast;
const
  PARITY_FAIL = '[FAIL] ' + FAKE_TESTER + ' shard=parity ';
  EVIDENCE = ' mode=exe P4 evidence: ';
begin
  // three parity attributes: by fixture count parity would be planned FIRST
  var Root: string:= FakeTree('p4', ['fa', 'fb', 'parity', 'parity', 'parity']);
  var Plan: string:= RunFake(Root, ['-PlanOnly', '-EngineMode', 'exe']).Both;
  Assert.IsTrue(Plan.Contains(' mode=exe'), 'the plan names the mode; ' + Plan);
  Assert.IsTrue(Plan.IndexOf('PLAN shard=parity') > Plan.IndexOf('PLAN shard=uncategorised'), 'parity is planned last; ' + Plan);
  var InProc: string:= RunFake(Root, ['-PlanOnly', '-EngineMode', 'inproc']).Both;
  Assert.IsTrue(InProc.Contains(' mode=inproc'), 'control: -EngineMode inproc; ' + InProc);
  Assert.IsTrue(InProc.IndexOf('PLAN shard=parity') < InProc.IndexOf('PLAN shard=fa'), 'control: without P4 the order is by fixture count; ' + InProc);
  // the outer run's evidence file, as an exe-mode battery hands it down
  var Outer: string:= TPath.Combine(Root, 'outer-results.tsv');
  TFile.WriteAllText(Outer, 'outer evidence', TEncoding.ASCII);
  var Saved: string:= GetEnvironmentVariable(P4_VAR);
  var Text: string;
  SetEnvironmentVariable(PChar(P4_VAR), PChar(Outer));
  try
    Text:= RunFake(Root, ['-NoBuild', '-ShardJobs', '4', '-EngineMode', 'exe']).Both;
  finally
    SetEnvironmentVariable(PChar(P4_VAR), if Saved = '' then nil else PChar(Saved));
  end;
  Assert.IsTrue(TFile.Exists(Outer), 'a nested run leaves the outer run''s evidence alone; ' + Text);
  Assert.IsTrue(Text.Contains(EVIDENCE), 'the run names its P4 evidence file; ' + Text);
  for var S: string in DEAD_SHARDS do
    Assert.IsTrue(Text.IndexOf(PARITY_FAIL) > Text.IndexOf('[FAIL] ' + FAKE_TESTER + ' shard=' + S + ' '), 'parity ends after ' + S + '; ' + Text);
  Assert.IsTrue(Text.Contains('results and failures.log of this run: '), 'a red run keeps its results; ' + Text);
end;

procedure THygShardDeathTests.ExcludedCategoryIsNamedAndNotPlanned;
begin
  var Root: string:= FakeTree('excl', ['fa', 'fb', 'parity']);
  var Plan: string:= RunFake(Root, ['-PlanOnly', '-ExcludeCategories', 'fb']).Both;
  Assert.IsFalse(Plan.Contains('PLAN shard=fb '), 'the excluded shard is not planned; ' + Plan);
  Assert.IsTrue(Plan.Contains('NOT RUN category=fb'), 'it is named; ' + Plan);
  Assert.IsTrue(Plan.Contains('PLAN shard=fa ') and Plan.Contains('PLAN shard=uncategorised'), 'the others stay; ' + Plan);
  Assert.IsTrue(Plan.Contains('--exclude:') and Plan.Substring(Plan.IndexOf('PLAN shard=uncategorised')).Contains('fb'), 'the catch-all does not pick it up; ' + Plan);
  Assert.IsTrue(Plan.Contains(' mode=exe'), 'still the full run; ' + Plan);
  Assert.AreEqual(2, Integer(RunFake(Root, ['-PlanOnly', '-ExcludeCategories', 'nosuch']).ExitCode), 'an unknown category is fatal');
end;

procedure THygShardDeathTests.DeadShardCountsAsFailedTest;
begin
  var R: TDLProcResult:= RunFake(FakeTree('fake', ['fa', 'fb']), ['-NoBuild', '-ShardJobs', '2']);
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
  ByArg:= RunFake(Root, ['-NoBuild', '-Exe', Gone]);
  SetEnvironmentVariable(PChar(ENGINE_VAR), PChar(Gone));
  try
    ByVar:= RunFake(Root, ['-NoBuild']);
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

procedure THygShardDeathTests.HermeticEntryWithoutExeIsRebuilt;
const
  SCRIPT = '$env:TEMP = ''%0:s''; . ''%1:s''; $a = Get-HermeticEngine ''%2:s''; ' +
    '[IO.File]::Delete($a); $b = Get-HermeticEngine ''%2:s''; "same=$($a -eq $b) there=$(Test-Path -LiteralPath $b)"';
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'heal');
  TFile.WriteAllText(TPath.Combine(Root, 'drag-lint.exe'), 'fake engine', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Root, 'sqlite3.dll'), 'fake dll', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Root, 'drag-lint.json'), '{}', TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command',
    Format(SCRIPT, [Root, TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1'), TPath.Combine(Root, 'drag-lint.exe')])], Root, RUNNER_TIMEOUT_MS);
  Assert.IsTrue(R.Both.Contains('same=True there=True'), 'the entry holds its exe again; ' + R.Both);
end;

{ Four fake engine dirs e1..e4 (distinct exe sizes = distinct cache keys), each with a manifest and a companion DLL. }
function FakeEngines(const pRoot: string): string;
const
  ENGINE_COUNT = 4;
begin
  for var I: Integer:= 1 to ENGINE_COUNT do
  begin
    var Dir: string:= TPath.Combine(pRoot, 'e' + IntToStr(I));
    TDirectory.CreateDirectory(Dir);
    TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.exe'), StringOfChar('x', I), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'WebView2Loader.dll'), 'fake dll', TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.json'), '{}', TEncoding.ASCII);
  end;
  Result:= TPath.Combine(pRoot, 'tmp');
  TDirectory.CreateDirectory(Result);
end;

procedure THygShardDeathTests.HermeticEvictionSparesALiveLease;
const
  { %0 = TEMP, %1 = HermeticEngine.ps1, %2 = the fake engines' parent. A planted entry with a dead pid's lease is made
    first (oldest; 999999 is no Windows pid, they are multiples of 4), then e1..e4 are asked for in this one live process. }
  SCRIPT = '$env:TEMP = ''%0:s''; $env:TMP = ''%0:s''; . ''%1:s''; ' +
    '$h = Join-Path ''%0:s'' ''drag-lint-hermetic''; $old = Join-Path $h ''0-planted''; ' +
    '[void][IO.Directory]::CreateDirectory($old); [IO.File]::WriteAllText((Join-Path $old ''drag-lint.exe''), ''x''); ' +
    '[IO.File]::WriteAllText((Join-Path $old ''lease-999999''), ''''); Start-Sleep -Milliseconds 50; ' +
    '$a = Get-HermeticEngine ''%2:s\e1\drag-lint.exe''; ' +
    'foreach ($n in 2..4) { Start-Sleep -Milliseconds 50; [void](Get-HermeticEngine "%2:s\e$n\drag-lint.exe") }; ' +
    '"first=$(Test-Path -LiteralPath $a) planted=$(Test-Path -LiteralPath $old)"';
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'lease');
  var Tmp: string:= FakeEngines(Root);
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command',
    Format(SCRIPT, [Tmp, TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1'), Root])], Root, RUNNER_TIMEOUT_MS);
  Assert.IsTrue(R.Both.Contains('first=True'), 'the live process''s first entry survived the eviction; ' + R.Both);
  Assert.IsTrue(R.Both.Contains('planted=False'), 'control: the dead pid''s entry is still evicted; ' + R.Both);
end;

procedure THygShardDeathTests.HermeticEngineUnderRootIsPrivate;
const
  { %0 = TEMP, %1 = HermeticEngine.ps1, %2 = the fake engines' parent, %3 = the run's own root }
  SCRIPT = '$env:TEMP = ''%0:s''; $env:TMP = ''%0:s''; . ''%1:s''; ' +
    '$a = Get-HermeticEngine ''%2:s\e1\drag-lint.exe'' -Root ''%3:s''; ' +
    '"under=$($a.StartsWith(''%3:s\'')) there=$(Test-Path -LiteralPath $a) ' +
    'dll=$(Test-Path -LiteralPath (Join-Path (Split-Path -Parent $a) ''WebView2Loader.dll'')) ' +
    'json=$(Test-Path -LiteralPath (Join-Path (Split-Path -Parent $a) ''drag-lint.json'')) ' +
    'shared=$(Test-Path -LiteralPath (Join-Path ''%0:s'' ''drag-lint-hermetic''))"';
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'private');
  var Tmp: string:= FakeEngines(Root);
  var Own: string:= TPath.Combine(Root, 'run');
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command',
    Format(SCRIPT, [Tmp, TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1'), Root, Own])], Root, RUNNER_TIMEOUT_MS);
  Assert.IsTrue(R.Both.Contains('under=True there=True dll=True json=False shared=False'),
    'the copy lives under the run''s root, with its DLLs, without the manifest, and the shared cache is untouched; ' + R.Both);
end;

procedure THygShardDeathTests.HermeticEngineIsTheNamedFile;
const
  { %0 = TEMP, %1 = HermeticEngine.ps1, %2 = the engine folder, %3 = the run's own root }
  SCRIPT = '$env:TEMP = ''%0:s''; $env:TMP = ''%0:s''; . ''%1:s''; ' +
    '$t = [DateTime]::UtcNow; foreach ($n in ''drag-lint'', ''other'') { [IO.File]::SetLastWriteTimeUtc("%2:s\$n.exe", $t) }; ' +
    'function Read-Engine($p) { [IO.File]::ReadAllText($p) }; ' +
    '"root=$(Read-Engine (Get-HermeticEngine ''%2:s\other.exe'' -Root ''%3:s'')) ' +
    'std=$(Read-Engine (Get-HermeticEngine ''%2:s\drag-lint.exe'')) ' +
    'cache=$(Read-Engine (Get-HermeticEngine ''%2:s\other.exe''))"';
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'named');
  var Tmp: string:= TPath.Combine(Root, 'tmp');
  var Dir: string:= TPath.Combine(Root, 'eng');
  TDLTemp.EnsureDir(Tmp);
  TDLTemp.EnsureDir(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.exe'), 'AAAA', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'other.exe'), 'BBBB', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'drag-lint.json'), '{}', TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command',
    Format(SCRIPT, [Tmp, TDLPaths.Repo('tests\autotest\lib\HermeticEngine.ps1'), Dir, TPath.Combine(Root, 'run')])], Root, RUNNER_TIMEOUT_MS);
  Assert.IsTrue(R.Both.Contains('root=BBBB std=AAAA cache=BBBB'), 'the copy holds the named file''s bytes; ' + R.Both);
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
  var ByArg: TDLProcResult:= RunFake(Root, ['-NoBuild', '-Exe', Exe]);
  try
    SetEnvironmentVariable(PChar(ENGINE_VAR), PChar(Exe));
    ByVar:= RunFake(Root, ['-NoBuild']);
    SetEnvironmentVariable(PChar(ENGINE_VAR), nil);
    Control:= RunFake(Root, ['-NoBuild']);
    TDirectory.Delete(TPath.Combine(Root, OWN_RULES));
    ByTree:= RunFake(Root, ['-NoBuild']);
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
    var A: TArray<string>:= ['-NoProfile', '-File', TDLPaths.Repo('tests\dltester\run_dltester.ps1'), '-NoBuild', '-Tester',
      TPath.GetFileNameWithoutExtension(ParamStr(0)), '-Run', ONE_TEST];
    for var S: string in pArgs do
      A:= A + [S];
    Result:= TDLProcess.Run('pwsh.exe', A, '', RUNNER_TIMEOUT_MS);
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
    ByStub:= RunReal(['-Exe', Stub]);
    ByReal:= RunReal(['-Exe', Real]);
    Forced:= RunReal(['-Exe', Stub, '-EngineMode', 'inproc']);
    NoExe := RunReal(['-PlanOnly']).Both;
    SetEnvironmentVariable(PChar(MODE_VAR), 'inproc');
    OverVar:= RunReal(['-Exe', Stub]);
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
  Assert.AreEqual(0, Forced.ExitCode, 'an explicit -EngineMode inproc tests the linked code; ' + Forced.Both);
  Assert.IsTrue(Forced.Both.Contains('NOTE: -EngineMode inproc: -Exe is not the engine'), 'and the run says so; ' + Forced.Both);
  Assert.IsTrue(NoExe.Contains(' mode=inproc'), 'control: without -Exe a narrowed run stays inproc; ' + NoExe);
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
    R:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\dltester\run_dltester.ps1'), '-NoBuild', '-Tester',
      TPath.GetFileNameWithoutExtension(ParamStr(0)), '-Include', 'hygplant', '-Exe', TDLPaths.EngineExe], '', RUNNER_TIMEOUT_MS);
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
begin
  var Bare: string:= TPath.Combine(TDLTemp.NewTestDir('HygStart', 'bare'), 'drag-lint.exe');
  TFile.Copy(TDLPaths.EngineExe, Bare);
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
