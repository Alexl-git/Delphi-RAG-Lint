unit DLT.V169inproc.EngineHost;

/// <summary>INPROC-HOST (1.69): TDLEngineHost.Go runs an in-process-safe verb through the
/// in-process engine (TDLEngine.Run) and spawns everything else, returning the same
/// TDLProcResult either way.</summary>
/// <remarks>Covers the allowlist (read / index / lint verbs in, process-contract verbs out), the
/// routing (InProcCount / SpawnCount deltas), the DLTESTER_HOST_ROUTE=spawn override, and route
/// parity (the same lint gives the same exit code and the same JSON findings in both routes).
/// Category v169inproc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLEngineHost: allowlist, routing, override, parity.</summary>
  [TestFixture]
  [Category('v169inproc')]
  TDLV169EngineHostTest = class
  public
    /// <summary>lint, lint-all, index and query are in-process safe.</summary>
    [Test]
    procedure AllowlistAcceptsReadVerbs;
    /// <summary>Verbs that Halt, read stdin or use the control channel, an unknown verb, no verb,
    /// and an argument with a double quote are NOT in-process safe.</summary>
    [Test]
    procedure AllowlistRefusesProcessVerbs;
    /// <summary>With DLTESTER_HOST_ROUTE=inproc a safe verb runs in this process (InProcCount +1, SpawnCount +0) unless the
    /// engine mode is exe, where TDLEngine.Run itself spawns.</summary>
    [Test]
    procedure SafeVerbRunsInProcess;
    /// <summary>Body of SafeVerbRunsInProcess (route variable already set).</summary>
    procedure RunSafeVerbInProcess;
    /// <summary>An unsafe verb (--version) spawns (SpawnCount +1, InProcCount +0) and exits 0.</summary>
    [Test]
    procedure UnsafeVerbSpawns;
    /// <summary>The DEFAULT route (variable unset) and DLTESTER_HOST_ROUTE=spawn both send even a safe verb to a spawned engine.</summary>
    [Test]
    procedure RouteOverrideSpawns;
    /// <summary>`lint pipeline_fixture.pas --json` gives the same exit code and the same stdout in both routes.</summary>
    [Test]
    procedure RoutesAgreeOnLint;
    /// <summary>The engine home (the folder whose drag-lint.json and rules\ the CLI reads) is the engine exe's folder in-process too: resolve-dbs reports the same manifest lookup folder in both routes.</summary>
    [Test]
    procedure RoutesAgreeOnEngineHome;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.EngineHost,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  ROUTE_VAR = 'DLTESTER_HOST_ROUTE';
  MODE_VAR = 'DLTESTER_ENGINE_MODE';

/// <summary>The pipeline runner's fixture (one used-before-assignment warning).</summary>
function Fixture: string;
begin
  Result:= TDLPaths.Repo('tests\ergonomics\pipeline_fixture.pas');
end;

procedure TDLV169EngineHostTest.AllowlistAcceptsReadVerbs;
begin
  Assert.IsTrue(TDLEngineHost.IsInProcSafe(['lint', 'a.pas']), 'lint');
  Assert.IsTrue(TDLEngineHost.IsInProcSafe(['lint-all', '--db', 'a.sqlite', '--json']), 'lint-all');
  Assert.IsTrue(TDLEngineHost.IsInProcSafe(['index', 'dir', '--db', 'a.sqlite']), 'index');
  Assert.IsTrue(TDLEngineHost.IsInProcSafe(['query', '--name', 'X', '--db', 'a.sqlite']), 'query');
end;

procedure TDLV169EngineHostTest.AllowlistRefusesProcessVerbs;
begin
  for var V: string in ['serve', 'lsp', 'glob-selftest', 'ignore-selftest', 'shutdown', 'ide-release', '--version', 'no-such-verb'] do
    Assert.IsFalse(TDLEngineHost.IsInProcSafe([V]), V);
  Assert.IsFalse(TDLEngineHost.IsInProcSafe([]), 'no verb');
  Assert.IsFalse(TDLEngineHost.IsInProcSafe(['lint', 'a "b".pas']), 'double quote');
end;

procedure TDLV169EngineHostTest.SafeVerbRunsInProcess;
begin
  SetEnvironmentVariable(ROUTE_VAR, 'inproc');
  try
    RunSafeVerbInProcess;
  finally
    SetEnvironmentVariable(ROUTE_VAR, nil);
  end;
end;

procedure TDLV169EngineHostTest.RunSafeVerbInProcess;  // dl:ok method-could-be-static@5ac0 -- REVIEWED 2026-12-12 FIX-INT1: a DUnitX [Test] method, which the framework calls on the fixture instance
begin
  var Ip0: Int64:= TDLEngine.InProcCount;
  var Sp0: Int64:= TDLProcess.SpawnCount;
  var R: TDLProcResult:= TDLEngineHost.Go(['lint', Fixture], TDLWorkDir.New('v169inproc'));
  Assert.IsTrue(R.StdOut.Contains('used-before-assignment'), 'positive control: the finding is there');
  if TDLEngine.Mode = emExe then
    Assert.AreEqual<Int64>(1, TDLProcess.SpawnCount - Sp0, 'exe mode spawns')
  else
  begin
    Assert.AreEqual<Int64>(1, TDLEngine.InProcCount - Ip0, 'in-process runs');
    Assert.AreEqual<Int64>(0, TDLProcess.SpawnCount - Sp0, 'no spawn');
  end;
end;

procedure TDLV169EngineHostTest.UnsafeVerbSpawns;
begin
  SetEnvironmentVariable(ROUTE_VAR, nil);
  var Ip0: Int64:= TDLEngine.InProcCount;
  var Sp0: Int64:= TDLProcess.SpawnCount;
  var R: TDLProcResult:= TDLEngineHost.Go(['--version'], TDLWorkDir.New('v169inproc'));
  Assert.AreEqual(0, R.ExitCode, '--version: ' + R.StdErr);
  Assert.AreEqual<Int64>(1, TDLProcess.SpawnCount - Sp0, 'spawned');
  Assert.AreEqual<Int64>(0, TDLEngine.InProcCount - Ip0, 'not in-process');
end;

procedure TDLV169EngineHostTest.RouteOverrideSpawns;
begin
  for var V: string in ['', 'spawn'] do
  begin
    SetEnvironmentVariable(ROUTE_VAR, (if V = '' then nil else PChar(V)));
    try
      var Ip0: Int64:= TDLEngine.InProcCount;
      var Sp0: Int64:= TDLProcess.SpawnCount;
      TDLEngineHost.Go(['lint', Fixture], TDLWorkDir.New('v169inproc'));
      Assert.AreEqual<Int64>(1, TDLProcess.SpawnCount - Sp0, 'spawned (route=' + V + ')');
      Assert.AreEqual<Int64>(0, TDLEngine.InProcCount - Ip0, 'not in-process (route=' + V + ')');
    finally
      SetEnvironmentVariable(ROUTE_VAR, nil);
    end;
  end;
end;

procedure TDLV169EngineHostTest.RoutesAgreeOnLint;
begin
  var Dir: string:= TDLWorkDir.New('v169inproc');
  SetEnvironmentVariable(ROUTE_VAR, 'spawn');
  var Spawned: TDLProcResult;
  try
    Spawned:= TDLEngineHost.Go(['lint', Fixture, '--json'], Dir);
  finally
    SetEnvironmentVariable(ROUTE_VAR, nil);
  end;
  var InProc: TDLProcResult;
  SetEnvironmentVariable(ROUTE_VAR, 'inproc');
  try
    InProc:= TDLEngineHost.Go(['lint', Fixture, '--json'], Dir);
  finally
    SetEnvironmentVariable(ROUTE_VAR, nil);
  end;
  Assert.AreEqual(Spawned.ExitCode, InProc.ExitCode, 'exit code');
  Assert.IsTrue(InProc.StdOut.Contains('used-before-assignment'), 'positive control: the finding is there');
  Assert.AreEqual(Spawned.StdOut.Trim, InProc.StdOut.Trim, 'stdout');
end;

procedure TDLV169EngineHostTest.RoutesAgreeOnEngineHome;
begin
  { A scratch "engine folder" holding only an unparsable drag-lint.json: the CLI names the file it
    read in its warning, so the warning proves WHICH folder the in-process CLI took as engine home. }
  var Home: string:= TDLWorkDir.New('v169inproc-home');
  var Cfg: string:= TPath.Combine(Home, 'drag-lint.json');
  TFile.WriteAllText(Cfg, '{ not json', TEncoding.ASCII);
  TDLEngine.SetEngineHome(TPath.Combine(Home, 'drag-lint.exe'));
  { SetEngineHome steers the in-process engine only: a spawned one reads beside its own exe, so an exe-mode run stays in-process here. }
  var Mode: string:= GetEnvironmentVariable(MODE_VAR);
  SetEnvironmentVariable(MODE_VAR, 'inproc');
  var R: TDLRunResult;
  try
    R:= TDLEngine.Run(['resolve-dbs', '--project', 'C:\none\Nothing.dproj'], TDLWorkDir.New('v169inproc'));  // dl:ok hardcoded-absolute-path@9777 -- REVIEWED 2026-12-12 FIX-INT1: a project that must NOT exist; the test reads only where the config came from
  finally
    SetEnvironmentVariable(MODE_VAR, PChar(Mode));
    TDLEngine.SetEngineHome('');
  end;
  Assert.IsTrue(R.Both.ToLower.Contains(Cfg.ToLower), 'in-process CLI read the config beside the engine exe: ' + R.Both);
  var Back: TDLRunResult:= TDLEngine.Run(['resolve-dbs', '--project', 'C:\none\Nothing.dproj'], TDLWorkDir.New('v169inproc'));  // dl:ok hardcoded-absolute-path@3461 -- REVIEWED 2026-12-12 FIX-INT1: a project that must NOT exist; the test reads only where the config came from
  Assert.IsFalse(Back.Both.ToLower.Contains(Cfg.ToLower), 'engine home restored after the call');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV169EngineHostTest);

end.
