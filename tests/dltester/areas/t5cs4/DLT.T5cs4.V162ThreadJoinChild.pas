unit DLT.T5cs4.V162ThreadJoinChild;

/// <summary>tests\teardown\ThreadJoinTests.dpr as a DLTester1.exe child mode (twin of run_v162_shutdown_av.ps1 section A): the JoinOrPin contract, the owned main-thread queue and the owned anonymous threads of DRagLint.Core.ThreadJoin.</summary>
/// <remarks>Child mode of DLTester1.exe: when the first argument is --t5cs4-threadjoin, this unit's initialization runs the ported
/// ThreadJoinTests.dpr main block in a FRESH process (its assertions depend on process-global state: counters, the module pin, the
/// owned queue, scribbled freed memory), prints its PASS / FAIL lines and 'RESULT pass=N fail=M', and halts with the fail
/// count before DUnitX starts. Never reached in a test run.</remarks>

interface

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils,
  DRagLint.Core.ThreadJoin;

{ ---- ThreadJoinTests.dpr declarations, verbatim ---- }
const
  SHORT_JOIN_MS = 50;
  LONG_JOIN_MS  = 5000;
  GATE_WAIT_MS  = 10000;
  QUEUE_SLOTS   = 5;
  SLOT_WORKER   = 3;
  OWNED_BLOCKED = 2;

type
  TGateThread = class(TThread)
    private
      FGate: THandle;
    protected
      procedure Execute; override;
    public
      constructor Create(AGate: THandle);
  end;

  /// <summary>Queues one owned closure from a worker thread.</summary>
  TQueueThread = class(TThread)
    protected
      procedure Execute; override;
  end;

var
  Passed: Integer = 0;
  Ran   : array[0..QUEUE_SLOTS] of Boolean;
  Failed: Integer = 0;

constructor TGateThread.Create(AGate: THandle);
begin
  FGate:= AGate;
  inherited Create(False);
end;

procedure TGateThread.Execute; // dl:ok exception-escapes-thread@70f9 -- test fixture thread: its body is one WaitForSingleObject, nothing to raise
begin
  WaitForSingleObject(FGate, GATE_WAIT_MS);
end;

procedure TQueueThread.Execute; // dl:ok exception-escapes-thread@7cca -- test fixture thread: one ForceQueueOwned call, nothing to raise
begin
  ForceQueueOwned(procedure begin Ran[SLOT_WORKER]:= True; end);
end;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');  // dl:ok boolean-flag-parameter@406d -- REVIEWED 2026-12-07 DTEST5C: mode switch mirroring the program's command-line mode / the runner's branch; one routine keeps the twin diffable against it
begin
  if AOk then
  begin
    Inc(Passed);
    Writeln('PASS ', AName);
  end
  else
  begin
    Inc(Failed);
    Writeln('FAIL ', AName, ' ', ADetail);
  end;
end;

/// <summary>ThreadJoinTests.dpr main block, verbatim.</summary>
procedure RunChild;
var
  Gate  : THandle;
  T     : TGateThread;
  Lines : TStringList;
  Joined: Boolean;
  QT    : TQueueThread;
begin
  Lines:= TStringList.Create;
  try
    GThreadJoinTrace:= procedure(const AMsg: string) begin Lines.Add(AMsg); end;

    { v1.63 SHUT2: TeardownTrace routes a plugin unit's finalization BEGIN/END line
      through the host's sink, so a headless unit needs no plugin log unit }
    TeardownTrace('no sink yet: dropped');
    GTeardownTrace:= procedure(const AMsg: string) begin Lines.Add('TD ' + AMsg); end;
    TeardownTrace('X: finalization BEGIN');
    Check('TeardownTrace reaches the sink once', (Lines.Count = 1) and (Lines[0] = 'TD X: finalization BEGIN'), Lines.Text);
    GTeardownTrace:= procedure(const AMsg: string) begin raise EInvalidOpException.Create('broken sink'); end;
    TeardownTrace('a broken sink must not raise');
    Check('a broken sink does not raise', True);
    GTeardownTrace:= nil;
    Lines.Clear;

    Check('nil thread joins', JoinOrPin(nil, SHORT_JOIN_MS, 'nil'));
    Check('fresh summary', ThreadJoinSummary = 'abandoned threads=0, module pinned=N, queued pending=0', ThreadJoinSummary);

    { a thread that finishes inside the budget: joined, nothing counted }
    Gate:= CreateEvent(nil, True, True, nil);
    T:= TGateThread.Create(Gate);
    Joined:= JoinOrPin(T, LONG_JOIN_MS, 'quick');
    Check('finished thread joins', Joined);
    if Joined then T.Free;
    Check('join counts nothing', AbandonedThreadCount = 0);
    Check('join traces nothing', Lines.Count = 0, Lines.Text);
    CloseHandle(Gate);

    { a thread that outlives the budget: abandoned, counted, pinned, traced }
    Gate:= CreateEvent(nil, True, False, nil);
    T:= TGateThread.Create(Gate);
    Check('blocked thread is abandoned', not JoinOrPin(T, SHORT_JOIN_MS, 'stuck'));
    Check('abandon is counted', AbandonedThreadCount = 1, IntToStr(AbandonedThreadCount));
    Check('module is pinned', ModulePinned);
    Check('summary after abandon', ThreadJoinSummary = 'abandoned threads=1, module pinned=Y, queued pending=0', ThreadJoinSummary);
    Check('abandon is traced once', (Lines.Count = 1) and Lines[0].StartsWith('stuck: thread TGateThread did not exit within 50 ms'),
      Lines.Text);
    Check('trace names the pin', (Lines.Count = 1) and Lines[0].Contains('module pinned=True'), Lines.Text);
    Check('PinModuleOf(code) succeeds', PinModuleOf(@Check));
    Check('PinModuleOf(nil) fails', not PinModuleOf(nil));
    SetEvent(Gate); { let the abandoned worker end before the process does } // dl:ok ignored-must-use-result@ef53 -- test harness: a failed console write / close at exit changes no assertion
    Sleep(SHORT_JOIN_MS);
    CloseHandle(Gate);

    { v1.63 SHUT2 (H2): closures queued by the package are withdrawn at the stop,
      a closure queued by anyone else is not, and nothing is queued after it. }
    QueueOwned(procedure begin Ran[0]:= True; end);
    Check('QueueOwned on the main thread runs at once', Ran[0]);
    Check('nothing pending after a direct run', OwnedQueuePending = 0, IntToStr(OwnedQueuePending));
    ForceQueueOwned(procedure begin Ran[1]:= True; end);
    Check('ForceQueueOwned waits for the message loop', not Ran[1]);
    Check('one closure pending', OwnedQueuePending = 1, IntToStr(OwnedQueuePending));
    CheckSynchronize(0);
    Check('CheckSynchronize runs the owned closure', Ran[1]);
    Check('pending back to zero after the run', OwnedQueuePending = 0, IntToStr(OwnedQueuePending));
    ForceQueueOwned(procedure begin Ran[2]:= True; end);
    TThread.ForceQueue(nil, procedure begin Ran[4]:= True; end); { test exe, not a package: the FOREIGN closure the stop must leave alone }
    QT:= TQueueThread.Create(False);
    { not QT.WaitFor: on the main thread it pumps CheckSynchronize itself }
    WaitForSingleObject(QT.Handle, INFINITE);
    QT.Free;  // dl:ok unprotected-object-free@0607 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('worker closure pending too', OwnedQueuePending = 2, IntToStr(OwnedQueuePending));
    Check('StopOwnedQueue withdraws both', StopOwnedQueue = 2);
    CheckSynchronize(0);
    Check('withdrawn closures never run', not Ran[2] and not Ran[SLOT_WORKER]);
    Check('a foreign queued closure still runs', Ran[4]);
    ForceQueueOwned(procedure begin Ran[5]:= True; end);
    CheckSynchronize(0);
    Check('ForceQueueOwned after the stop is dropped', not Ran[5]);
    Check('summary counts withdrawn + dropped', ThreadJoinSummary.EndsWith('queued pending=3'), ThreadJoinSummary);

    { v1.66 IDE-AV: owned anonymous threads are joined at the stop, or abandoned
      with the module pinned, counted and traced -- never left untracked. }
    Lines.Clear;
    Gate:= CreateEvent(nil, True, True, nil);
    CreateOwnedAnonymousThread(procedure begin WaitForSingleObject(Gate, GATE_WAIT_MS); end).Start;
    Check('a finished owned thread is joined', StopOwnedThreads(LONG_JOIN_MS) = 0);
    Check('a join abandons nothing', AbandonedThreadCount = 1, IntToStr(AbandonedThreadCount));
    CloseHandle(Gate);
    Gate:= CreateEvent(nil, True, False, nil);
    CreateOwnedAnonymousThread(procedure begin WaitForSingleObject(Gate, GATE_WAIT_MS); end).Start;
    CreateOwnedAnonymousThread(procedure begin WaitForSingleObject(Gate, GATE_WAIT_MS); end).Start;
    Check('two blocked owned threads are abandoned', StopOwnedThreads(SHORT_JOIN_MS) = OWNED_BLOCKED,
      IntToStr(AbandonedThreadCount));
    Check('the owned abandons are counted', AbandonedThreadCount = 1 + OWNED_BLOCKED, IntToStr(AbandonedThreadCount));
    Check('the owned abandon is traced once', (Lines.Count = 1) and Lines[0].StartsWith('owned threads: 2 did not exit within 50 ms'),
      Lines.Text);
    Check('abandoned owned threads are forgotten', StopOwnedThreads(0) = 0);
    SetEvent(Gate); // dl:ok ignored-must-use-result@ef53 -- test harness: let the abandoned workers end before the process does
    Sleep(SHORT_JOIN_MS);
    CloseHandle(Gate);
  finally    GThreadJoinTrace:= nil;
    Lines.Free;
  end;
  Writeln(Format('RESULT pass=%d fail=%d', [Passed, Failed]));
  ExitCode:= Failed;
end;

initialization
  if (ParamCount >= 1) and (ParamStr(1) = '--t5cs4-threadjoin') then
  begin
    RunChild;
    Halt(ExitCode);  // dl:ok halt-in-library@559a -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
  end;

end.