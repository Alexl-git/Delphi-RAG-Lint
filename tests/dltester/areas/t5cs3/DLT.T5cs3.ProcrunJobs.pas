unit DLT.T5cs3.ProcrunJobs;

/// <summary>Twin of tests\plugin\run_procrun_jobs.ps1 (ProcRunJobsTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas and DragLint.Plugin.JobQueue.pas): KillProcess kills the whole child tree, RunCaptureStreaming has a deadline and a cancel, and TDragLintJobQueue.Destroy does not wait out a running child.</summary>
/// <remarks>21 tests = the program's 21 checks (1, 2a-d, 3a-c, 4a-e, 5a-e, 6a-c; when an engine hold is live the program records its failing "6 precondition" check instead of 6a-c and the count check fails). LOCALAPPDATA points at the fixture's DLT.Temp folder while the program runs, so the engine-hold sentinel it reads is this run's own (empty) one, never the user's. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_jobs.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunJobsTest = class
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
    procedure T5cs3ProcrunJobsCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Winapi.Windows,
  Winapi.TlHelp32,
  DRagLint.Core.EngineHold,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.JobQueue,
  DLT.Temp;

const
  CHECKS = 21;
  CTimedOut    = -2;   { PROCRUN_TIMED_OUT_EXIT_CODE }
  CCancelled   = -3;   { PROCRUN_CANCELLED_EXIT_CODE }
  CTimeoutMs   = 2000;
  CSlackMs     = 2000;
  CFindMs      = 5000;
  CLongPings   = 20;
  CRunWaitMs   = 30000;
  CLineCount   = 500;
  CCancelAfter = 500;
  CQuickMs     = 10000;
  CBigRunMs    = 30000;
  CJobMs       = 60000;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

function SysExe(const AName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\' + AName);
end;

{ A command line for a cmd.exe whose ping.exe grandchild runs ~APings seconds
  and writes nothing: the parked-in-the-pipe shape. }
function SilentTreeCmd(APings: Integer): string;
begin
  Result:= Format('"%s" /c "%s" -n %d 127.0.0.1 >nul', [SysExe('cmd.exe'), SysExe('ping.exe'), APings]);
end;

{ First process named AExe whose parent is AParentPid, or 0. By name, because
  cmd.exe's console host (conhost.exe) is also its child. }
function FindChildPid(AParentPid: DWORD; const AExe: string): DWORD;
var
  Snap : THandle;
  Entry: TProcessEntry32W;
begin
  Result:= 0;
  Snap:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit;
  try
    Entry.dwSize:= SizeOf(Entry);
    if Process32FirstW(Snap, Entry) then
      repeat
        if (Entry.th32ParentProcessID = AParentPid) and SameText(string(Entry.szExeFile), AExe) then Exit(Entry.th32ProcessID);
      until not Process32NextW(Snap, Entry);
  finally
    CloseHandle(Snap);
  end;
end;

{ Polls until a ping.exe appears under the cmd.exe APidFn names (0 = not yet),
  and opens it for SYNCHRONIZE. 0 when none appeared within CFindMs. }
function HoldGrandchild(APidFn: TFunc<DWORD>): THandle;
var
  SW : TStopwatch;
  Cmd: DWORD;
  Gp : DWORD;
begin
  Result:= 0;
  SW:= TStopwatch.StartNew;
  while (Result = 0) and (SW.ElapsedMilliseconds < CFindMs) do
  begin
    Cmd:= APidFn();
    Gp:= if Cmd <> 0 then FindChildPid(Cmd, 'ping.exe') else 0;
    if Gp <> 0 then Result:= OpenProcess(SYNCHRONIZE, False, Gp);
    if Result = 0 then Sleep(20);  // dl:ok magic-literal@93b2 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
end;

function IsGone(AHandle: THandle): Boolean;
begin
  Result:= (AHandle <> 0) and (WaitForSingleObject(AHandle, 0) = WAIT_OBJECT_0);
end;

{ ---- 1, 2: KillProcess ---- }

procedure TestKillExited;
var
  Outp: string ;
  H   : THandle;
  Pid : DWORD  ;
begin
  RunCaptureStdoutCancellable(Format('"%s" /c echo done', [SysExe('cmd.exe')]), Outp, CQuickMs, 0, H, Pid);
  try
    Check('1  KillProcess on an exited child answers True', KillProcess(H));
  finally
    CloseProcessHandle(H);
  end;
end;

procedure TestKillTree;
var
  Worker : TThread;
  Done   : Boolean;
  H      : THandle;
  Pid    : DWORD  ;
  Outp   : string ;
  Grand  : THandle;
  Killed : Boolean;
  SW     : TStopwatch;
begin
  Done:= False;
  H:= 0;
  Pid:= 0;
  Worker:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
    begin
      RunCaptureStdoutCancellable(SilentTreeCmd(CLongPings), Outp, 0, 0, H, Pid);
      Done:= True;
    end);
  Worker.FreeOnTerminate:= False;
  Worker.Start;
  try
    Grand:= HoldGrandchild(function: DWORD begin Result:= Pid; end);
    Check('2a grandchild was observed', Grand <> 0, 'no ping.exe under cmd.exe pid ' + IntToStr(Pid));
    Killed:= KillProcess(H);
    Check('2b KillProcess answers True', Killed);
    Check('2c grandchild is gone when KillProcess returns', IsGone(Grand));
    SW:= TStopwatch.StartNew;
    while (not Done) and (SW.ElapsedMilliseconds < CRunWaitMs) do Sleep(20);  // dl:ok magic-literal@3d52 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('2d the killed run returns promptly', Done and (SW.ElapsedMilliseconds <= CSlackMs),
          Format('waited=%d ms done=%s', [SW.ElapsedMilliseconds, BoolToStr(Done, True)]));
    if Grand <> 0 then CloseHandle(Grand);
  finally
    Worker.WaitFor;
    Worker.Free;
    CloseProcessHandle(H);
  end;
end;

{ ---- 3, 4, 5: RunCaptureStreaming ---- }

procedure TestStreamLines;
var
  Lines: TStringList;
  Rc   : Integer;
  Ok   : Boolean;
begin
  Lines:= TStringList.Create;
  try
    Ok:= RunCaptureStreaming(Format('"%s" /c for /l %%i in (1,1,%d) do @echo line%%i', [SysExe('cmd.exe'), CLineCount]),
           procedure(ALine: string) begin Lines.Add(ALine); end, Rc, CBigRunMs);
    Check('3a streaming quick child ran', Ok);
    Check('3b streaming exit 0', Rc = 0, Format('rc=%d', [Rc]));
    Check('3c every line arrives, CR stripped', (Lines.Count = CLineCount) and (Lines[Lines.Count - 1] = 'line' + IntToStr(CLineCount)),
          Format('lines=%d last=%s', [Lines.Count, (if Lines.Count > 0 then Lines[Lines.Count - 1] else '')]));
  finally
    Lines.Free;
  end;
end;

{ Runs a silent tree through RunCaptureStreaming on a worker; returns once the
  run ended or CRunWaitMs passed. AGrand receives the held grandchild.
  AElapsed runs from the start, or -- when a cancel is set -- from the SetEvent:
  under load, finding the grandchild alone can take longer than
  ASetCancelAfterMs, and a bound on the cancel latency must not charge that. }
procedure RunStreamTree(ATimeoutMs: Integer; ACancel: THandle; ASetCancelAfterMs: Integer;  // dl:ok too-many-parameters@919f -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  out ARc: Integer; out ALast: string; out AElapsed: Int64; out AGrand: THandle; out ADone: Boolean);
var
  Worker: TThread;
  SW    : TStopwatch;
  Rc    : Integer;
  Last  : string ;
  Done  : Boolean;
  From  : Int64  ;
begin
  Rc:= 0;
  Last:= '';
  Done:= False;
  From:= 0;
  SW:= TStopwatch.StartNew;
  Worker:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
    begin
      RunCaptureStreaming(SilentTreeCmd(CLongPings), procedure(ALine: string) begin Last:= ALine; end,
                          Rc, ATimeoutMs, ACancel);
      Done:= True;
    end);
  Worker.FreeOnTerminate:= False;
  Worker.Start;
  try
    AGrand:= HoldGrandchild(function: DWORD begin Result:= FindChildPid(GetCurrentProcessId, 'cmd.exe'); end);
    if ASetCancelAfterMs >= 0 then
    begin
      while SW.ElapsedMilliseconds < ASetCancelAfterMs do Sleep(10);  // dl:ok magic-literal@6dc1 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      From:= SW.ElapsedMilliseconds;
      SetEvent(ACancel);  // dl:ok ignored-must-use-result@e5c1 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
    end;
    while (not Done) and (SW.ElapsedMilliseconds < CRunWaitMs) do Sleep(20);  // dl:ok magic-literal@3d52 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    AElapsed:= SW.ElapsedMilliseconds - From;
  finally
    Worker.WaitFor;
    Worker.Free;
  end;
  ARc:= Rc;
  ALast:= Last;
  ADone:= Done;
end;

procedure TestStreamTimeout;
var
  Rc     : Integer;
  Last   : string ;
  Elapsed: Int64  ;
  Grand  : THandle;
  Done   : Boolean;
begin
  RunStreamTree(CTimeoutMs, 0, -1, Rc, Last, Elapsed, Grand, Done);
  Check('4a streaming grandchild was observed', Grand <> 0);
  Check('4b streaming run returns within timeout + 2 s', Done and (Elapsed <= CTimeoutMs + CSlackMs), Format('elapsed=%d ms', [Elapsed]));
  Check('4c streaming timeout reported distinctly', Rc = CTimedOut, Format('rc=%d', [Rc]));
  Check('4d last line names the timeout', Pos('timed out after 2 s', Last) > 0, 'last=' + Last);  // dl:ok pos-for-contains@6529 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('4e streaming tree is gone', IsGone(Grand));
  if Grand <> 0 then CloseHandle(Grand);
end;

procedure TestStreamCancel;
var
  Ev     : THandle;
  Rc     : Integer;
  Last   : string ;
  Elapsed: Int64  ;
  Grand  : THandle;
  Done   : Boolean;
  Lines  : Integer;
  SW     : TStopwatch;
  Ok     : Boolean;
begin
  Ev:= CreateEvent(nil, True, False, nil);
  try
    RunStreamTree(0 { no deadline }, Ev, CCancelAfter, Rc, Last, Elapsed, Grand, Done);
    Check('5a cancelled run returns within the bound', Done and (Elapsed <= CSlackMs), Format('elapsed=%d ms', [Elapsed]));
    Check('5b cancel reported distinctly', Rc = CCancelled, Format('rc=%d', [Rc]));
    Check('5c cancelled tree is gone', IsGone(Grand));
    if Grand <> 0 then CloseHandle(Grand);
    { already set: the queue's shutdown can land between dequeue and spawn }
    Lines:= 0;
    SW:= TStopwatch.StartNew;
    Ok:= RunCaptureStreaming(SilentTreeCmd(CLongPings), procedure(ALine: string) begin Inc(Lines); end, Rc, 0, Ev);
    SW.Stop;
    Check('5d pre-set cancel returns at once', SW.ElapsedMilliseconds < CSlackMs div 2, Format('elapsed=%d ms', [SW.ElapsedMilliseconds]));
    Check('5e pre-set cancel spawns nothing', (not Ok) and (Rc = CCancelled) and (FindChildPid(GetCurrentProcessId, 'cmd.exe') = 0),
          Format('ok=%s rc=%d', [BoolToStr(Ok, True), Rc]));
  finally
    CloseHandle(Ev);
  end;
end;

{ ---- 6: the job queue's shutdown ---- }

procedure TestQueueShutdown;
var
  Q    : TDragLintJobQueue;
  Job  : TDragLintJob;
  Grand: THandle;
  SW   : TStopwatch;
  Secs : Integer;
begin
  if EngineIsHeld(Secs) then
  begin
    Check('6  precondition: engine not held', False, Format('an ide-release hold is live (%d s); the queue would defer', [Secs]));
    Exit;
  end;
  Q:= TDragLintJobQueue.Create;
  try
    Job:= TDragLintJob.Create;
    Job.Title    := 'shutdown-probe';
    Job.CmdLine  := SilentTreeCmd(CLongPings);
    Job.TimeoutMs:= CJobMs;
    Q.Enqueue(Job);
    Grand:= HoldGrandchild(
              function: DWORD
              begin
                Result:= FindChildPid(GetCurrentProcessId, 'cmd.exe');
              end);
    Check('6a the queued job is running (grandchild observed)', Grand <> 0);
  finally
    SW:= TStopwatch.StartNew;
    Q.Free;
    SW.Stop;
  end;
  Check('6b queue Free returns within the bound', SW.ElapsedMilliseconds <= CSlackMs + PROCRUN_KILL_WAIT_MS,
        Format('elapsed=%d ms', [SW.ElapsedMilliseconds]));
  Check('6c the running job''s tree is gone', IsGone(Grand));
  if Grand <> 0 then CloseHandle(Grand);
end;


/// <summary>The main block of ProcRunJobsTests.dpr.</summary>
procedure RunProgram;
begin
  TestKillExited;
  S3Timed('procrun jobs 2, kill tree', TestKillTree);
  TestStreamLines;
  S3Timed('procrun jobs 4, stream timeout', TestStreamTimeout);
  S3Timed('procrun jobs 5, stream cancel', TestStreamCancel);
  TestQueueShutdown;
end;

procedure TDLT5cs3ProcrunJobsTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3ProcrunJobsTest', 'program');
  GS3Rec:= FRec;
  try
    var SavedLad: string:= GetEnvironmentVariable('LOCALAPPDATA');
    SetEnvironmentVariable('LOCALAPPDATA', PChar(GS3Temp));
    try
      RunProgram;
    finally
      SetEnvironmentVariable('LOCALAPPDATA', PChar(SavedLad));
    end;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunJobsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunJobsTest.T5cs3ProcrunJobsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3ProcrunJobsCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunJobsTest);

end.
