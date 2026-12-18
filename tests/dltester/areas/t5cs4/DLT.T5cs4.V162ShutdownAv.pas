unit DLT.T5cs4.V162ShutdownAv;

/// <summary>Twin of tests\plugin\run_v162_shutdown_av.ps1 (v1.62 SHUTDOWN-AV): the JoinOrPin contract (A) and the ghost-text
/// Stop with an inheriting child alive (C), each in a fresh DLTester1.exe child process, plus the static checks H (no untracked
/// anonymous thread in src\delphi-plugin) and F (seven teardown finalizations bracketed BEGIN / END).</summary>
/// <remarks>70 tests, one per check of the runner (28 of its own + the 33 + 9 PASS lines of the A / C children, which the runner echoes): the Win32 build (build\_build_teardown_tests_local.bat into a scratch folder, through
/// the dcc gate DLT.T4e.Dcc: probe package, runtime-package host, JoinOrPin tests, ghost-text tests), A, C (the child's exit 0, a RESULT line
/// with fail=0 and the pinned pass count), B / D / G / E (TeardownHost.exe, Win32, built with the rtl runtime package like bds.exe, loads
/// and unloads TeardownProbe.bpl in the modes thread / queue / anon / replace, with the Studio bin folder first on PATH: loaded and unloaded,
/// no access violation, host survived exit 0, plus the mode's own line STILL MAPPED / OVERWRITE REFUSED / RENAMED + REPLACED), H, F x 7.
/// The A / C children are DLTester1.exe --t5cs4-threadjoin / --t5cs4-ghoststop (units DLT.T5cs4.V162ThreadJoinChild /
/// V162GhostStopChild); the runner builds both programs Win32 with dcc32, the twin runs them Win64. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v162_shutdown_av.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V162ShutdownAvTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs both children and the static checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V162ShutdownAvCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.Process;

const
  CHECKS = 70;
  HOST_TIMEOUT_MS = 30000;
  HOST_CHECKS = 17;
  STUDIO_BIN = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin';  // dl:ok hardcoded-absolute-path@5a10 -- REVIEWED 2026-12-18 TESTCONVB: rtl370.bpl comes from the Studio bin folder as in the IDE, copied from the runner
  CHILD_TIMEOUT_MS = 120000;
  THREADJOIN_CHECKS = 33;
  GHOSTSTOP_CHECKS = 9;
  THREADJOIN_NAMES: array[0..32] of string = (
    'TeardownTrace reaches the sink once',
    'a broken sink does not raise',
    'nil thread joins',
    'fresh summary',
    'finished thread joins',
    'join counts nothing',
    'join traces nothing',
    'blocked thread is abandoned',
    'abandon is counted',
    'module is pinned',
    'summary after abandon',
    'abandon is traced once',
    'trace names the pin',
    'PinModuleOf(code) succeeds',
    'PinModuleOf(nil) fails',
    'QueueOwned on the main thread runs at once',
    'nothing pending after a direct run',
    'ForceQueueOwned waits for the message loop',
    'one closure pending',
    'CheckSynchronize runs the owned closure',
    'pending back to zero after the run',
    'worker closure pending too',
    'StopOwnedQueue withdraws both',
    'withdrawn closures never run',
    'a foreign queued closure still runs',
    'ForceQueueOwned after the stop is dropped',
    'summary counts withdrawn + dropped',
    'a finished owned thread is joined',
    'a join abandons nothing',
    'two blocked owned threads are abandoned',
    'the owned abandons are counted',
    'the owned abandon is traced once',
    'abandoned owned threads are forgotten');
  GHOSTSTOP_NAMES: array[0..8] of string = (
    'server listens',
    'Stop returns inside the budget',
    'Stop joined the accept thread',
    'Stop abandoned nothing',
    'port is free again while the child lives',
    'S1 server listens',
    'S1 provider entered',
    'S1 Stop abandoned the busy thread',
    'S1 abandoned thread finished its loop after Free');
  F_UNITS: array[0..6] of string = ('JobQueue', 'LiveMetrics', 'StructureCache', 'CliAsync', 'ProcRun', 'OpenSourceServer', 'FanOut');

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  S3Check(pName + (if pDetail <> '' then ' (' + pDetail + ')' else ''), pOk);
end;

/// <summary>Whether the child printed the line PASS <pName> (the runner echoes these lines, each one is a check of its output).</summary>
function ChildPrinted(const pOut, pName: string): Boolean;
begin
  Result:= False;
  for var L: string in pOut.Split([#10]) do
    if L.TrimRight = 'PASS ' + pName then
      Exit(True);
end;

/// <summary>Runs DLTester1.exe in a child mode; True when it exits 0 and prints RESULT pass=pPass fail=0.</summary>
function ChildPasses(pFx: TC4Fx; const pSwitch: string; pPass: Integer; out pDetail, pOut: string): Boolean;
begin
  var R:= TDLProcess.Run(ParamStr(0), [pSwitch], pFx.Work, CHILD_TIMEOUT_MS);
  var M: TMatch:= TRegEx.Match(R.StdOut, 'RESULT pass=(\d+) fail=(\d+)');
  Result:= (R.ExitCode = 0) and M.Success and (StrToInt(M.Groups[2].Value) = 0) and (StrToInt(M.Groups[1].Value) = pPass);
  pDetail:= Format('exit=%d timedout=%s %s', [R.ExitCode, BoolToStr(R.TimedOut, True), R.Both.Trim]);
  pOut:= R.StdOut;
end;

/// <summary>Runs TeardownHost.exe in one mode (rtl370.bpl from the Studio bin folder first on PATH, as in the IDE), records the three common checks of the runner's Invoke-Host and returns the host's output.</summary>
function InvokeHost(const pTag, pMode, pWork: string): string;
begin
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('PATH', PChar(STUDIO_BIN + ';' + OldPath));
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(TPath.Combine(pWork, 'TeardownHost.exe'), [pMode], pWork, HOST_TIMEOUT_MS);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
  end;
  Result:= R.Both;
  Check(pTag + ': package loaded and unloaded', C4Rx(Result, 'LOADED') and C4Rx(Result, 'UNLOADED'), Result);
  Check(pTag + ': no access violation after the unload', not C4Rx(Result, 'AV at '), Result);
  Check(pTag + ': host survived (exit 0)', (R.ExitCode = 0) and C4Rx(Result, 'SURVIVED'), 'exit=' + R.ExitCode.ToString + ' timedout=' + BoolToStr(R.TimedOut, True));
end;

procedure RunAll(pFx: TC4Fx);
begin
  var D, ChildOut: string;
  // the Win32 build of probe package, runtime-package host and both test programs
  var Work: string:= pFx.P('td');
  TDirectory.CreateDirectory(Work);
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_teardown_tests_local.bat'), [Work]);
  var Built: Boolean:= TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], '\) Error: ');
  Check('teardown probe, host and tests build (Win32)', Built, Copy(B.Both, Length(B.Both) - 1500, 1500));
  var AOk: Boolean:= ChildPasses(pFx, '--t5cs4-threadjoin', THREADJOIN_CHECKS, D, ChildOut);
  for var N: string in THREADJOIN_NAMES do
    Check(N, ChildPrinted(ChildOut, N), D);
  Check('A: ThreadJoinTests all pass', AOk, D);
  // B / D / G / E: TeardownHost scenarios, in the runner's order (G before E: E replaces the BPL on disk)
  var H: string;
  if Built then
  begin
    H:= InvokeHost('B', 'thread', Work);
    Check('B: probe image stays mapped (pinned)', C4Rx(H, 'STILL MAPPED=Y'), H);
    H:= InvokeHost('D', 'queue', Work);
    Check('D: nothing pinned, the image really unmapped', C4Rx(H, 'STILL MAPPED=N'), H);
    H:= InvokeHost('G', 'anon', Work);
    Check('G: probe image stays mapped (pinned)', C4Rx(H, 'STILL MAPPED=Y'), H);
    H:= InvokeHost('E', 'replace', Work);
    Check('E: in-place overwrite of a loaded BPL is refused', C4Rx(H, 'OVERWRITE REFUSED=Y'), H);
    Check('E: rename + replace succeed', C4Rx(H, 'RENAMED=Y') and C4Rx(H, 'REPLACED=Y'), H);
  end
  else
    for var K: Integer:= 1 to HOST_CHECKS do
      Check('B / D / G / E: not run, the build failed', False);
  // H. (v1.66 IDE-AV) static: no plugin unit starts an untracked anonymous thread
  var Plain: string:= '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src\delphi-plugin'), '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
      if C4Rx(Lines[I], 'TThread\.CreateAnonymousThread') then
        Plain:= Plain + Format(' %s:%d', [TPath.GetFileName(F), I + 1]);  // dl:ok concat-in-loop@4054 -- REVIEWED 2026-12-07 DTEST5C: a few short words (bucket names / file:line of a defect); never more than a handful
  end;
  Check('H: every plugin anonymous thread is owned (CreateOwnedAnonymousThread)', Plain = '', Plain);
  var COk: Boolean:= ChildPasses(pFx, '--t5cs4-ghoststop', GHOSTSTOP_CHECKS, D, ChildOut);
  for var N: string in GHOSTSTOP_NAMES do
    Check(N, ChildPrinted(ChildOut, N), D);
  Check('C: GhostTextStopTests all pass', COk, D);
  // F. (v1.63 SHUT2) every plugin finalization that stops a thread, a child or a server is bracketed in the telemetry log
  for var U: string in F_UNITS do
  begin
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.' + U + '.pas'));
    var Fin: string:= Src.Substring((if Src.LastIndexOf(#10'finalization') > 0 then Src.LastIndexOf(#10'finalization') else 0));
    Check('F: ' + U + ' finalization is bracketed BEGIN/END',
      C4Rx(Fin, '''' + U + ': finalization BEGIN''') and C4Rx(Fin, '''' + U + ': finalization END'''));
  end;
end;

procedure TDLT5cs4V162ShutdownAvTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4shutdownav');
  try
    RunAll(Fx);
  finally
    Fx.Free;
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V162ShutdownAvTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V162ShutdownAvTest.T5cs4V162ShutdownAvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V162ShutdownAvCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V162ShutdownAvTest);

end.
