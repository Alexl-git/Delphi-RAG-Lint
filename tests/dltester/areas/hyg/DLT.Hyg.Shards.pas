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
  strict private
    /// <summary>A scratch tree with a copy of run_dltester.ps1, a fake area and where.exe as the tester.</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pCategories">Categories the fake area declares, one attribute each.</param>
    /// <returns>The scratch root.</returns>
    function FakeTree(const pTag: string; const pCategories: array of string): string;
    /// <summary>Runs the copied runner in the fake tree.</summary>
    /// <param name="pRoot">FakeTree result.</param>
    /// <param name="pArgs">Arguments after -Tester.</param>
    /// <returns>The process result.</returns>
    function RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Temp;

const
  FAKE_TESTER = 'DLTesterFake';
  RUNNER_TIMEOUT_MS = 180000;
  EXIT_NO_XML = 2; { run_dltester.ps1: the exe is missing / crashed / wrote no XML }
  DEAD_SHARDS: array[0..2] of string = ('fa', 'fb', 'uncategorised');

function THygShardDeathTests.FakeTree(const pTag: string; const pCategories: array of string): string;
begin
  Result:= TDLTemp.NewTestDir('HygShards', pTag);
  var Here: string:= TPath.Combine(Result, 'tests\dltester');
  TDLTemp.EnsureDir(TPath.Combine(Here, 'areas\fake'));
  TDLTemp.EnsureDir(TPath.Combine(Here, 'Win64\Debug'));
  TFile.Copy(TDLPaths.Repo('tests\dltester\run_dltester.ps1'), TPath.Combine(Here, 'run_dltester.ps1'));
  var Src: string:= 'unit DLT.Fake;'#13#10'interface'#13#10'type'#13#10;
  for var C: string in pCategories do
    Src:= Src + '  [Category(''' + C + ''')] TFake' + C + ' = class end;'#13#10;
  TFile.WriteAllText(TPath.Combine(Here, 'areas\fake\DLT.Fake.pas'), Src + 'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var WhereExe: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\where.exe');
  Assert.IsTrue(TFile.Exists(WhereExe), 'premise: ' + WhereExe + ' exists');
  TFile.Copy(WhereExe, TPath.Combine(Here, 'Win64\Debug\' + FAKE_TESTER + '.exe'));
end;

function THygShardDeathTests.RunFake(const pRoot: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', TPath.Combine(pRoot, 'tests\dltester\run_dltester.ps1'), '-Tester', FAKE_TESTER];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TDLProcess.Run('pwsh.exe', A, pRoot, RUNNER_TIMEOUT_MS);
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
  var Text: string:= RunFake(Root, ['-NoBuild', '-ShardJobs', '4', '-EngineMode', 'exe']).Both;
  Assert.IsTrue(Text.Contains(EVIDENCE), 'the run names its P4 evidence file; ' + Text);
  for var S: string in DEAD_SHARDS do
    Assert.IsTrue(Text.IndexOf(PARITY_FAIL) > Text.IndexOf('[FAIL] ' + FAKE_TESTER + ' shard=' + S + ' '), 'parity ends after ' + S + '; ' + Text);
  Assert.IsTrue(Text.Contains('results and failures.log of this run: ') or (GetEnvironmentVariable('DLTESTER_P4_RESULTS') <> ''),
    'a red run keeps its results; ' + Text);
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

initialization
  TDUnitX.RegisterTestFixture(THygShardDeathTests);

end.
