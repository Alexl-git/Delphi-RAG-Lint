unit DLT.Hyg.Shards;

/// <summary>Pins run_dltester.ps1's accounting of a shard that ends WITHOUT its NUnit XML (a tester that died at
/// start, or one killed at the time cap): it counts as a FAILED test, never as silently missing.</summary>
/// <remarks>INTFIX-167 3b: a sharded run with a not-yet-existing DLTESTER_TEMP lost a shard at start (EInOutError,
/// exit 3, no XML); the run exited 2, but `shard=all tests= fail=` simply left its 625 tests out. Process route:
/// the runner is a SPAWNED pwsh on a copy of run_dltester.ps1 in a scratch tree. Category hyg.</remarks>

interface

uses
  DUnitX.TestFramework;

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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  FAKE_TESTER = 'DLTesterFake';
  RUNNER_TIMEOUT_MS = 180000;
  EXIT_NO_XML = 2; { run_dltester.ps1: the exe is missing / crashed / wrote no XML }
  DEAD_SHARDS: array[0..2] of string = ('fa', 'fb', 'uncategorised');

procedure THygShardDeathTests.DeadShardCountsAsFailedTest;
begin
  var Root: string:= TDLTemp.NewTestDir('HygShards', 'fake');
  var Here: string:= TPath.Combine(Root, 'tests\dltester');
  TDLTemp.EnsureDir(TPath.Combine(Here, 'areas\fake'));
  TDLTemp.EnsureDir(TPath.Combine(Here, 'Win64\Debug'));
  TFile.Copy(TDLPaths.Repo('tests\dltester\run_dltester.ps1'), TPath.Combine(Here, 'run_dltester.ps1'));
  TFile.WriteAllText(TPath.Combine(Here, 'areas\fake\DLT.Fake.pas'),
    'unit DLT.Fake;'#13#10'interface'#13#10'type'#13#10 +
    '  [Category(''fa'')] TFakeA = class end;'#13#10 +
    '  [Category(''fb'')] TFakeB = class end;'#13#10 +
    'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  var WhereExe: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\where.exe');
  Assert.IsTrue(TFile.Exists(WhereExe), 'premise: ' + WhereExe + ' exists');
  TFile.Copy(WhereExe, TPath.Combine(Here, 'Win64\Debug\' + FAKE_TESTER + '.exe'));
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TPath.Combine(Here, 'run_dltester.ps1'),
    '-Tester', FAKE_TESTER, '-NoBuild', '-ShardJobs', '2'], Root, RUNNER_TIMEOUT_MS);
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
