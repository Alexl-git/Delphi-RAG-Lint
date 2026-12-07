unit DLT.T5cs3.ProcrunCancel;

/// <summary>Twin of tests\plugin\run_procrun_cancel.ps1 (ProcRunCancelTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas): a cancellable run publishes its process handle before the blocking read, KillProcess waits for the exit, a killed run returns, and the child priority is honoured.</summary>
/// <remarks>18 tests = the program's 18 checks (1a-d, 2a-c, 3a-d, 4a-b, 5a-b, 6, 7a-b). Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_cancel.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunCancelTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the ported program once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the program.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3ProcrunCancelCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Winapi.Windows,
  DragLint.Plugin.ProcRun,
  DLT.Temp;

const
  CHECKS = 18;
  { Winapi.Windows declares this in recent RTLs; a distinct name avoids
    depending on which. }
  PROC_QUERY_LIMITED = $1000;

var
  { Written by the worker thread, read by the main thread. GHandle/GPid are
    the OUT parameters of the spawn call, so the publication under test writes
    straight into them. }
  GOut        : string ;
  GRc         : Integer;
  GHandle     : THandle;
  GPid        : DWORD  ;
  GDone       : Boolean;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

{ ---- helpers -------------------------------------------------------------- }

{ A child that runs for about ASeconds and prints as it goes. }
function PingCmd(ASeconds: Integer): string;
begin
  Result:= Format('"%s" -n %d 127.0.0.1',
                  [TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\ping.exe'),
                   ASeconds]);
end;

{ Liveness of ONE process, by id. Valid only while the caller still holds a
  handle to it: once the last handle closes, the id may be reused and this
  would answer about a stranger. Every call below runs before the handle is
  closed, deliberately. }
function PidAlive(APid: DWORD): Boolean;
var
  H   : THandle;
  Code: DWORD  ;
begin
  Result:= False;
  if APid = 0 then Exit;
  H:= OpenProcess(PROC_QUERY_LIMITED, False, APid);
  if H = 0 then Exit;
  try
    if GetExitCodeProcess(H, Code) then Result:= (Code = STILL_ACTIVE);
  finally
    CloseHandle(H);
  end;
end;

{ Poll rather than sleep a fixed time: a fixed sleep either makes the suite
  slow or makes it flaky, and on a loaded box it does both. }
function WaitFor(AMaxMs: Integer; ACond: TFunc<Boolean>): Boolean;
var
  SW: TStopwatch;
begin
  SW:= TStopwatch.StartNew;
  while SW.ElapsedMilliseconds < AMaxMs do
  begin
    if ACond() then Exit(True);
    Sleep(25);  // dl:ok large-magic-number@7831, magic-literal@7831 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
  Result:= ACond();
end;

{ Starts a cancellable run on a worker thread and returns at once. }
procedure SpawnAsync(const ACmd: string; APriority: DWORD);
begin
  GOut   := '';
  GRc    := 0;
  GHandle:= 0;
  GPid   := 0;
  GDone  := False;
  TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
    begin
      try
        GRc:= RunCaptureStdoutCancellable(ACmd, GOut, 0, APriority, GHandle, GPid);
      finally
        GDone:= True;
      end;
    end).Start;
end;

{ ---- the tests ------------------------------------------------------------ }

{ 1 -- POSITIVE CONTROL plus the ownership contract. Without 1a every "the
  process is gone" below is equally true of a harness that never started one. }
procedure TestSpawnAndOwnHandle;
var
  H   : THandle;
  Pid : DWORD  ;
  Rc  : Integer;
  Outp: string ;
  Code: DWORD  ;
begin
  H:= 0;
  Rc:= RunCaptureStdoutCancellable(PingCmd(2), Outp, 0, 0, H, Pid);
  Check('1a a cancellable run completes normally when nobody kills it',
        (Rc = 0) and (Pos('127.0.0.1', Outp) > 0),  // dl:ok hardcoded-ip-address@0bf1, pos-for-contains@0bf1 -- REVIEWED 2026-12-07 DTEST5C: loopback ping target of the child-process fixture, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        Format('rc=%d output=[%s]', [Rc, Copy(Outp, 1, 120)]));  // dl:ok large-magic-number@411e, magic-literal@411e -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1b it published a handle and a pid', (H <> 0) and (Pid <> 0),
        Format('handle=%d pid=%d', [H, Pid]));
  { DECISION 3. If the spawner had closed the handle this call fails -- and in
    the real worker it would be a use-after-close on the killer thread. }
  Code:= 0;
  Check('1c the handle is still the CALLER''s after the run returned',
        GetExitCodeProcess(H, Code) and (Code = 0),
        Format('GetExitCodeProcess failed (err %d) -- the spawner closed it', [GetLastError]));
  CloseProcessHandle(H);
  Check('1d CloseProcessHandle zeroes the variable', H = 0, Format('handle=%d', [H]));
end;

{ 2 -- DECISION 2. The handle must exist while the spawn call is still parked
  in ReadFile; that is the only window in which cancelling is worth anything.
  Published after the read loop, the handle would first appear at about second
  29 and GDone would already be True. }
procedure TestHandlePublishedWhileRunning;
begin
  SpawnAsync(PingCmd(30), 0);  // dl:ok magic-literal@d5cc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('2a the handle appears while the child is still running',
        WaitFor(5000, function: Boolean begin Result:= GHandle <> 0 end),  // dl:ok large-magic-number@dfe4, magic-literal@dfe4 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'no handle within 5 s -- it is published after the blocking read, not before');
  Check('2b the spawn call had NOT returned when the handle appeared',
        not GDone,
        'the run finished first, so this proves nothing about early publication');
  Check('2c the published pid is a live process', PidAlive(GPid),
        Format('pid=%d is not running', [GPid]));
end;

{ 3 -- THE KILL. 3b reads the pid with NO polling loop, so it says something
  stronger than "gone within a second" -- but it is NOT the discriminator for
  decision 4, and saying so is the point of this comment.

  MEASURED 2026-09-10: with the wait removed from KillProcess entirely
  (Result derived from nothing), this whole procedure stays GREEN. A trivial
  ping.exe tears down faster than the OpenProcess inside PidAlive can look, so
  3b passes on a race it happens to win. Test 3c below is what actually fails
  when the wait goes. Recorded rather than quietly relied on: an assertion that
  cannot fail is worse than no assertion, because it is counted. }
procedure TestKillWaitsForExit;
var
  Killed: Boolean;
begin
  Killed:= KillProcess(GHandle);
  Check('3a KillProcess reports success', Killed, 'the child was not terminated');
  Check('3b the process is gone the instant KillProcess returns',
        not PidAlive(GPid),
        Format('pid=%d still alive -- the kill did not wait for the exit', [GPid]));
end;

{ 3c/3d -- THE DISCRIMINATOR FOR DECISION 4, built rather than hunted for.

  A handle holding SYNCHRONIZE but not PROCESS_TERMINATE can be WAITED on and
  cannot KILL. So the child stays alive, and the two implementations part
  company on the only thing that distinguishes them: a KillProcess that waits
  observes the process still running and reports FAILURE after its budget; one
  that skips the wait reports success immediately, on a process it did not
  touch. That is also the contract the fan-out worker needs -- a worker told
  "killed" about a live child would respawn and put two engine runs, and their
  dcc grandchildren, on the cores the IDE is using. }
procedure TestKillWaitIsReal;
var
  Limited: THandle  ;
  SW     : TStopwatch;
  Res    : Boolean  ;
  Elapsed: Int64    ;
begin
  SpawnAsync(PingCmd(30), 0);  // dl:ok magic-literal@d5cc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  WaitFor(5000, function: Boolean begin Result:= GHandle <> 0 end);  // dl:ok large-magic-number@c697, magic-literal@c697 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Limited:= OpenProcess(SYNCHRONIZE, False, GPid);
  if Limited = 0 then
  begin
    Check('3c a kill that cannot terminate reports FAILURE', False,
          Format('OpenProcess(SYNCHRONIZE) failed for pid %d, err %d', [GPid, GetLastError]));
    Check('3d and it waited its budget before saying so', False, 'not reached');
  end
  else
  begin
    SW:= TStopwatch.StartNew;
    Res:= KillProcess(Limited, 400);  // dl:ok large-magic-number@e9ca, magic-literal@e9ca -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Elapsed:= SW.ElapsedMilliseconds;
    CloseHandle(Limited);
    Check('3c a kill that cannot terminate reports FAILURE', not Res,
          'it claimed success about a process it never killed');
    Check('3d and it waited its full budget before saying so', Elapsed >= 300,  // dl:ok large-magic-number@0367, magic-literal@0367 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
          Format('returned after %d ms of a 400 ms budget -- the wait is not there', [Elapsed]));
  end;
  KillProcess(GHandle);
  WaitFor(3000, function: Boolean begin Result:= GDone end);  // dl:ok large-magic-number@0c69, magic-literal@0c69 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  CloseProcessHandle(GHandle);
end;

{ 4 -- A KILLED CHILD STILL RETURNS FROM THE SPAWN CALL, which is why the
  worker must DISCARD a superseded result rather than read its exit code. }
procedure TestKilledRunReturns;
begin
  Check('4a the spawn call returns promptly after the kill',
        WaitFor(3000, function: Boolean begin Result:= GDone end),  // dl:ok large-magic-number@7d3f, magic-literal@7d3f -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the worker thread is still parked -- a superseded run would leak a thread per keystroke');
  Check('4b the exit code carries the kill marker',
        GRc = PROCRUN_KILLED_EXIT_CODE,
        Format('rc=%d expected %d', [GRc, PROCRUN_KILLED_EXIT_CODE]));
  CloseProcessHandle(GHandle);
end;

{ 5 -- PRIORITY, with its negative control. Background fan-out runs must not
  compete with the IDE; passing 0 must leave the child at the parent's class,
  or every existing caller silently changes behaviour. }
procedure TestPriority;
var
  Cls: DWORD;
begin
  SpawnAsync(PingCmd(30), BELOW_NORMAL_PRIORITY_CLASS);  // dl:ok magic-literal@a2f0 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  WaitFor(5000, function: Boolean begin Result:= GHandle <> 0 end);  // dl:ok large-magic-number@c697, magic-literal@c697 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Cls:= GetPriorityClass(GHandle);
  Check('5a a child spawned with BELOW_NORMAL runs at BELOW_NORMAL',
        Cls = BELOW_NORMAL_PRIORITY_CLASS,
        Format('priority class = $%x', [Cls]));
  KillProcess(GHandle);
  WaitFor(3000, function: Boolean begin Result:= GDone end);  // dl:ok large-magic-number@0c69, magic-literal@0c69 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  CloseProcessHandle(GHandle);

  SpawnAsync(PingCmd(30), 0);  // dl:ok magic-literal@d5cc -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  WaitFor(5000, function: Boolean begin Result:= GHandle <> 0 end);  // dl:ok large-magic-number@c697, magic-literal@c697 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Cls:= GetPriorityClass(GHandle);
  Check('5b negative control: priority 0 leaves the parent''s class',
        Cls = GetPriorityClass(GetCurrentProcess),
        Format('child $%x parent $%x', [Cls, GetPriorityClass(GetCurrentProcess)]));
  KillProcess(GHandle);
  WaitFor(3000, function: Boolean begin Result:= GDone end);  // dl:ok large-magic-number@0c69, magic-literal@0c69 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  CloseProcessHandle(GHandle);
end;

{ 6 -- THE UNTOUCHED CONTRACT. RunCaptureStdout is shared by six plugin units
  and now runs through RunCore; this is the fence on decision 1. }
procedure TestLegacyEntryPointUnchanged;
var
  Outp: string ;
  Rc  : Integer;
begin
  Rc:= RunCaptureStdout(PingCmd(1), Outp, 20000);  // dl:ok large-magic-number@9aba, magic-literal@9aba -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('6 RunCaptureStdout still captures output and the exit code',
        (Rc = 0) and (Pos('127.0.0.1', Outp) > 0),  // dl:ok hardcoded-ip-address@0bf1, pos-for-contains@0bf1 -- REVIEWED 2026-12-07 DTEST5C: loopback ping target of the child-process fixture, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        Format('rc=%d output=[%s]', [Rc, Copy(Outp, 1, 120)]));  // dl:ok large-magic-number@411e, magic-literal@411e -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ 7 -- THE DEGENERATE CALLS. A worker that superseded a run which had just
  finished on its own must not read that as a failure and retry. }
procedure TestKillEdgeCases;
var
  H   : THandle;
  Pid : DWORD  ;
  Outp: string ;
begin
  Check('7a KillProcess(0) is False, not a crash', not KillProcess(0));
  H:= 0;
  RunCaptureStdoutCancellable(PingCmd(1), Outp, 0, 0, H, Pid);
  Check('7b killing an already-exited child reports success', KillProcess(H),
        'a child that finished between the decision and the kill would send the worker down a retry path');
  CloseProcessHandle(H);
end;


/// <summary>The main block of ProcRunCancelTests.dpr.</summary>
procedure RunProgram;
begin
  TestSpawnAndOwnHandle;
  TestHandlePublishedWhileRunning;
  TestKillWaitsForExit;
  TestKilledRunReturns;
  TestKillWaitIsReal;
  TestPriority;
  TestLegacyEntryPointUnchanged;
  TestKillEdgeCases;
end;

procedure TDLT5cs3ProcrunCancelTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3ProcrunCancelTest', 'program');
  GS3Rec:= FRec;
  try
    RunProgram;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunCancelTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunCancelTest.T5cs3ProcrunCancelCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3ProcrunCancelCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunCancelTest);

end.