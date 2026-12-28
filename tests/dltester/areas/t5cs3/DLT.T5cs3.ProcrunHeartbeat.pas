unit DLT.T5cs3.ProcrunHeartbeat;

/// <summary>Twin of tests\plugin\run_procrun_heartbeat.ps1 (ProcRunHeartbeatTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas): the plugin kills an engine child only on NO PROGRESS; with a heartbeat, progress means its status changing.</summary>
/// <remarks>8 tests = the program's 8 checks (H1a, H1b, H5a, H5b, H2a, H2b, H3, H4). The child is DLTester1.exe itself: this unit's initialization answers `--t5cs3-beat &lt;mode&gt;` (the program's `--child &lt;mode&gt;`) and halts before DUnitX starts. Not twinned: the runner's -Defines BASE_PROCRUN RED build (needs dcc64 and the pre-1.40 ProcRun). Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_heartbeat.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunHeartbeatTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's cases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3ProcrunHeartbeatCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  DRagLint.Core.ControlChannel,
  DragLint.Plugin.ProcRun;

const
  CHECKS = 8;
  CHILD_SWITCH = '--t5cs3-beat';
  CBudgetMs     = 2000;  { the stall budget every case runs under }
  CAdvanceMs    = 7000;  { an advancing child's whole silent life }
  CAdvanceStep  = 300;   { how often it reports }
  CFrozenMs     = 15000; { a frozen child's spin, far past any kill bound }
  CSpinMs       = 5000;
  CSleepMs      = 8000;
  CBeatPollMs   = 2000;  { PROCRUN_BEAT_POLL_MS }
  CSlackMs      = 2500;
  CTimedOut     = -2;    { PROCRUN_TIMED_OUT_EXIT_CODE }
  CProbeMs      = 100;
  CNoPipeExit   = 3;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if AOk then '' else ' ' + ADetail), AOk);
end;

{ ---- the child ---- }

procedure Spin(AMs: Integer);
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var X: Int64:= 0;
  while Sw.ElapsedMilliseconds < AMs do
    Inc(X);
  if X < 0 then
    Writeln(X); { keeps the loop }
end;

{ BeatChannelOpen's body without its in-process-host gate: DLTester1.exe links DLT.Engine, whose
  initialization calls SetInProcessHost, so BeatChannelOpen refuses in this child. The child is not a
  host (it runs no CLI in-process); it opens the same status-only channel the engine's 'index' opens. }
function ChildBeatOpen: Boolean;
begin
  BeatBegin('index');
  var Ch: TControlChannel:= TControlChannel.Create([], 'test', 'test', 'index', True);  // dl:ok maybe-object-leak@f617 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts (on success the object lives until the child process ends, by design)
  var Err: string;
  Result:= Ch.Start(Err);
  if not Result then
    Ch.Free; { on success the channel lives until the child process ends, like GBeatChannel }
end;

procedure RunChild(const AMode: string);
begin
  if (AMode = 'advance') or (AMode = 'frozen') then  // dl:ok collapsible-if@9f6b -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    if not ChildBeatOpen then
    begin
      Writeln('child: no heartbeat pipe');
      ExitCode:= CNoPipeExit;
      Exit;
    end;
  if AMode = 'advance' then  // dl:ok string-if-chain@ce01 -- REVIEWED 2026-12-07 DTEST5C: verb dispatch of the fake child; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  begin
    BeatStep('work', CAdvanceMs div CAdvanceStep);
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while Sw.ElapsedMilliseconds < CAdvanceMs do
    begin
      Sleep(CAdvanceStep);
      BeatProgress;
    end;
  end
  else if AMode = 'frozen' then
  begin
    BeatStep('stuck');
    Spin(CFrozenMs);
  end
  else if AMode = 'spin' then
    Spin(CSpinMs)
  else
    Sleep(CSleepMs);
  Writeln('child-done ', AMode);
end;

{ ---- the cases ---- }

function RunMode(const AMode: string; out AOutput: string; out AMs: Int64): Integer;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  Result:= RunCaptureStdout(Format('"%s" %s %s', [ParamStr(0), CHILD_SWITCH, AMode]), AOutput, CBudgetMs);
  AMs:= Sw.ElapsedMilliseconds;
end;

procedure Cases;
var
  Outp: string;
  Ms: Int64;
  Rc: Integer;
  Seen: string;
  Stop: Boolean;
begin
  Seen:= '';
  Stop:= False;
  var Probe: TThread:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
    begin
      while not Stop do
      begin
        if Seen = '' then
          Seen:= ProcRunBeatText;
        Sleep(CProbeMs);
      end;
    end);
  Probe.FreeOnTerminate:= False;
  Probe.Start;
  try
    Rc:= RunMode('advance', Outp, Ms);
  finally
    Stop:= True;
    Probe.WaitFor;
    Probe.Free;
  end;
  Check('H1a exit 0, not killed', Rc = 0, Format('rc=%d after %d ms', [Rc, Ms]));
  Check('H1b its own output arrived', Pos('child-done advance', Outp) > 0, Outp);  // dl:ok pos-for-contains@55fb -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('H5a ProcRunBeatText named the action while it ran', Pos('index', Seen) > 0, 'seen=' + Seen);  // dl:ok pos-for-contains@05ff -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('H5b and is empty once the run returned', ProcRunBeatText = '', 'now=' + ProcRunBeatText);
  Rc:= RunMode('frozen', Outp, Ms);
  Check('H2a killed as timed out', Rc = CTimedOut, Format('rc=%d', [Rc]));
  Check('H2b within budget + 2 polls + slack', Ms < CBudgetMs + 2 * CBeatPollMs + CSlackMs, Format('%d ms', [Ms]));
  Rc:= RunMode('spin', Outp, Ms);
  Check('H3 exit 0', Rc = 0, Format('rc=%d after %d ms', [Rc, Ms]));
  Rc:= RunMode('sleep', Outp, Ms);
  Check('H4 killed as timed out', Rc = CTimedOut, Format('rc=%d after %d ms', [Rc, Ms]));
end;

procedure TDLT5cs3ProcrunHeartbeatTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    S3Timed('procrun heartbeat', Cases);
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunHeartbeatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunHeartbeatTest.T5cs3ProcrunHeartbeatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  if (ParamCount >= 2) and (ParamStr(1) = CHILD_SWITCH) then
  begin
    RunChild(ParamStr(2));
    Halt(ExitCode);  // dl:ok halt-in-library@559a -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
  end;
  TC4Registry.Add('T5cs3ProcrunHeartbeatCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunHeartbeatTest);

end.
