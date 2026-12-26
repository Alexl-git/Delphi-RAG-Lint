unit DRagLint.Core.ThreadJoin;

{ v1.62 SHUTDOWN-AV: bounded thread joins that cannot turn into an access
  violation after a package unload.

  THE DEFECT THIS EXISTS FOR. Several plugin stops join a worker thread with a
  bounded wait and, on timeout, ABANDON the thread rather than hang the IDE.
  That trade was sound for the hang and wrong for the unload: the abandoned
  thread's class (its VMT) and its code live in the plugin BPL. bds.exe unloads
  the BPL moments later, the thread wakes up, and rtl370's ThreadProc reads the
  thread's VMT pointer into the unmapped image -- the owner's shutdown dialog
  "Access violation at address ... in module 'rtl370.bpl'". A comment at the
  ghost-text join said "the process dies moments later"; for bds.exe it does
  not, it unloads every package first.

  THE FIX. On a join timeout the module that holds the thread's class AND the
  module that holds this unit are pinned (GetModuleHandleEx with
  GET_MODULE_HANDLE_EX_FLAG_PIN): FreeLibrary then leaves the image mapped
  until the process ends, so the thread finishes in code that still exists.

  WHAT A PIN DOES NOT COVER (REVFIX-162A S1). The pin keeps the CODE mapped,
  not the OBJECTS: a caller that frees an object the abandoned thread still
  reads (its owner, a lock, a queue) has a use-after-free inside pinned code.
  On False the caller must keep every object the thread touches alive -- leak
  them (GhostText's FreeInstance, JobQueue, LspWriteQueue do). Only then is it
  a leaked thread, objects and image at exit, and no AV.

  Core, not plugin: DRagLint.Core.GhostText needs it and is core code. No log
  of its own; the host routes GThreadJoinTrace into its log. }

interface

uses
    System.Classes
  , System.SysUtils
  ;

type
  /// <summary>Receives one trace line per abandoned join.</summary>
  TThreadJoinTraceProc = reference to procedure(const AMsg: string);

/// <summary>Waits up to ATimeoutMs for AThread to finish. On timeout the
/// thread is abandoned SAFELY: the module holding its class and the module
/// holding this unit are pinned so a later package unload cannot unmap the
/// code the thread still runs, the abandon is counted and traced.</summary>
/// <param name="AThread">The thread to join; nil returns True. Never freed
/// here -- on True the caller frees it, on False the caller must NOT free it
/// (TThread.Destroy would wait again) and should drop its reference.</param>
/// <param name="ATimeoutMs">The join budget in milliseconds.</param>
/// <param name="AWho">Names the thread in the trace line, e.g. 'ghosttext accept'.</param>
/// <returns>True when the thread finished inside the budget.</returns>
/// <remarks>Thread-safe. Call it from the thread that owns AThread (normally
/// the main thread during teardown). A thread created with FreeOnTerminate
/// must not be passed: its object may be gone before the wait starts.
/// STARTED threads only: a thread created suspended and never started waits
/// the whole budget and is then pinned and counted as abandoned.
/// On False only the code is safe: the caller must also keep alive (leak)
/// every object the abandoned thread still reads or locks.</remarks>
function JoinOrPin(AThread: TThread; ATimeoutMs: Cardinal; const AWho: string): Boolean;

/// <summary>Pins the module that contains AAddress so FreeLibrary never
/// unmaps it while the process lives.</summary>
/// <param name="AAddress">Any address inside the module (code, VMT, data).</param>
/// <returns>True when a module was found and pinned.</returns>
function PinModuleOf(AAddress: Pointer): Boolean; // dl:ok unused-public-symbol@2d8c -- public for tests\teardown\ThreadJoinTests.dpr, which pins without a thread

/// <summary>Number of threads JoinOrPin abandoned in this process.</summary>
/// <returns>The abandon count since the process started.</returns>
function AbandonedThreadCount: Integer; // dl:ok unused-public-symbol@4b6e -- public for tests\teardown ThreadJoinTests / GhostTextStopTests

/// <summary>True once any module was pinned by JoinOrPin / PinModuleOf.</summary>
/// <returns>True when at least one pin succeeded.</returns>
function ModulePinned: Boolean; // dl:ok unused-public-symbol@1b36 -- public for tests\teardown\ThreadJoinTests.dpr

/// <summary>The teardown summary fragment for the plugin's last log line:
/// 'abandoned threads=N, module pinned=Y|N, queued pending=N'.</summary>
/// <returns>The fragment, e.g. 'abandoned threads=0, module pinned=N, queued pending=0'.</returns>
function ThreadJoinSummary: string;

/// <summary>TThread.Queue for code that lives in a package: runs AProc on
/// the main thread, tagged as this module's so StopOwnedQueue can withdraw it
/// before the package unloads.</summary>
/// <param name="AProc">The closure to run; its code and its interface VMT
/// live in the calling module.</param>
/// <remarks>Thread-safe. On the main thread AProc runs at once (as
/// TThread.Queue does). From another thread it is queued; after
/// StopOwnedQueue it is dropped and counted, never queued.</remarks>
procedure QueueOwned(const AProc: TThreadProcedure);

/// <summary>TThread.ForceQueue for code that lives in a package: always
/// queues AProc for the main thread's next CheckSynchronize, tagged as this
/// module's so StopOwnedQueue can withdraw it before the package unloads.</summary>
/// <param name="AProc">The closure to run later on the main thread.</param>
/// <param name="ADelayMs">Optional delay as in TThread.ForceQueue.</param>
/// <remarks>Thread-safe. After StopOwnedQueue the call is dropped and counted.</remarks>
procedure ForceQueueOwned(const AProc: TThreadProcedure; ADelayMs: Integer = 0);

/// <summary>Number of owned closures queued and not yet run.</summary>
/// <returns>The pending count; 0 after StopOwnedQueue.</returns>
function OwnedQueuePending: Integer; // dl:ok unused-public-symbol@e615 -- public for tests\teardown\ThreadJoinTests.dpr

/// <summary>Withdraws every owned closure still queued and refuses new ones:
/// call it at package unload, after the joins, so the IDE's message loop
/// never calls into the unmapped image (SHUTDOWN-AV H2).</summary>
/// <returns>The closures withdrawn by this call.</returns>
/// <remarks>Main thread only. Idempotent; the module's finalization calls it
/// again as a safety net. Withdrawn closures never run: the objects they
/// would touch are being torn down. Closures queued with TThread.Queue(nil)
/// by other code are left alone.</remarks>
function StopOwnedQueue: Integer;

/// <summary>TThread.CreateAnonymousThread for code that lives in a package:
/// the thread is created suspended (the caller calls Start, as before) and
/// tracked, so StopOwnedThreads can join it -- or pin the module -- before the
/// package unloads (v1.66 IDE-AV).</summary>
/// <param name="AProc">The thread body; its code and its closure VMT live in
/// the calling module.</param>
/// <returns>The suspended TAnonymousThread (FreeOnTerminate = True unless the
/// caller changes it).</returns>
/// <remarks>Thread-safe. A thread left alive at StopOwnedThreads is abandoned
/// with the modules of this unit and of AProc pinned, as JoinOrPin does: the
/// closure then finishes in code that is still mapped. Without it an
/// anonymous worker blocked in package code wakes in the unmapped image after
/// the unload (reproduced: TeardownHost anon).</remarks>
function CreateOwnedAnonymousThread(const AProc: TProc): TThread;

/// <summary>Joins every thread CreateOwnedAnonymousThread made that is still
/// alive, all of them inside one budget; the ones that miss it are abandoned,
/// counted in AbandonedThreadCount, traced once, and their modules pinned.</summary>
/// <param name="ATimeoutMs">The budget for all the joins together; 0 only
/// checks.</param>
/// <returns>The number of threads abandoned by this call.</returns>
/// <remarks>Main thread, at package unload, BEFORE StopOwnedQueue (a joined
/// worker may queue a last closure; the queue stop then withdraws it). The
/// threads are forgotten afterwards; the module's finalization calls it again
/// with a zero budget as a safety net.</remarks>
function StopOwnedThreads(ATimeoutMs: Cardinal): Integer;

var
  /// <summary>Set by the host to receive abandon trace lines; every call is
  /// guarded so a broken log cannot break a teardown.</summary>
  GThreadJoinTrace: TThreadJoinTraceProc = nil;
  /// <summary>Set by the host to receive teardown step lines (TeardownTrace);
  /// guarded like GThreadJoinTrace.</summary>
  GTeardownTrace: TThreadJoinTraceProc = nil;
  /// <summary>Set by the host: is the application ending? From then on an owned closure that is still delivered does not run.</summary>
  /// <remarks>Asked on the main thread. IDECLOSE29: between the end of the message loop and the unload of the package the
  /// IDE frees its windows and waits for threads of its own; that wait delivers queued closures, and the report of a lint
  /// run opened an editor tab through objects that were gone (EInvalidPointer while closing).</remarks>
  GHostIsClosing: TFunc<Boolean> = nil;

/// <summary>Is the host application ending?</summary>
/// <returns>GHostIsClosing's answer; False while no host has set it.</returns>
function HostIsClosing: Boolean;

/// <summary>Writes one teardown step line (e.g. 'JobQueue: finalization BEGIN')
/// through GTeardownTrace; a no-op while no sink is set.</summary>
/// <param name="AMsg">The step line.</param>
/// <remarks>Never raises: a broken sink is swallowed. Lets a plugin unit that
/// also compiles headless bracket its finalization without the plugin's log
/// unit (v1.63 SHUT2).</remarks>
procedure TeardownTrace(const AMsg: string);

implementation

uses
    Winapi.Windows
  , System.Math
  , System.SyncObjs
  ;

var
  GAbandoned: Integer = 0;
  GPinned   : Integer = 0;

procedure Trace(const AMsg: string);
begin
  if Assigned(GThreadJoinTrace) then
    try GThreadJoinTrace(AMsg); except end; // dl:ok empty-except@7ef7, try-except-swallowed@7ef7 -- a broken trace sink must not break the teardown it is tracing (same contract as GGhostTextTrace)
end;

procedure TeardownTrace(const AMsg: string);
begin
  if Assigned(GTeardownTrace) then
    try GTeardownTrace(AMsg); except end; // dl:ok empty-except@280b, try-except-swallowed@280b -- a broken trace sink must not break the teardown it is tracing (same contract as GGhostTextTrace)
end;

const
  GET_MODULE_HANDLE_EX_FLAG_PIN          = 1;
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS = 4;

{ Not declared by Winapi.Windows in Delphi 13. }
function GetModuleHandleExW(AFlags: DWORD; AName: PWideChar; var AModule: HMODULE): BOOL; stdcall;
  external kernel32 name 'GetModuleHandleExW';

function PinModuleOf(AAddress: Pointer): Boolean;
var
  H: HMODULE;
begin
  Result:= False;
  if AAddress = nil then Exit;
  H:= 0;
  { PIN: the loader ignores every later FreeLibrary of this module, so the
    image -- code, VMTs, constants -- stays mapped until the process ends. }
  Result:= GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN or GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,
    PWideChar(AAddress), H);
  if Result then TInterlocked.Exchange(GPinned, 1);
end;

function JoinOrPin(AThread: TThread; ATimeoutMs: Cardinal; const AWho: string): Boolean;
var
  PinnedClass: Boolean;
  PinnedSelf : Boolean;
begin
  if AThread = nil then Exit(True);
  if (AThread.Handle = 0) or (WaitForSingleObject(AThread.Handle, ATimeoutMs) = WAIT_OBJECT_0) then
    Exit(True);
  Result:= False;
  TInterlocked.Increment(GAbandoned);
  PinnedClass:= PinModuleOf(PPointer(AThread)^);
  PinnedSelf := PinModuleOf(@JoinOrPin);
  Trace(Format('%s: thread %s did not exit within %d ms -- abandoned; module pinned=%s',
    [AWho, AThread.ClassName, ATimeoutMs, BoolToStr(PinnedClass and PinnedSelf, True)]));
end;

function AbandonedThreadCount: Integer;
begin
  Result:= TInterlocked.CompareExchange(GAbandoned, 0, 0);
end;

function ModulePinned: Boolean;
begin
  Result:= TInterlocked.CompareExchange(GPinned, 0, 0) <> 0;
end;


{ H2 (v1.63 SHUT2). A closure queued with TThread.Queue(nil) / ForceQueue(nil)
  sits in rtl's SyncList; its code and interface VMT live in the module that
  created it. If the package unloads first, the IDE's next CheckSynchronize
  calls into the unmapped image (reproduced: TeardownHost queue, AV in
  rtl370.bpl). rtl can withdraw queued entries only by their AThread tag, and
  uses that tag only as an opaque Sender (ApplicationHandleException,
  WakeMainThread) -- so owned closures carry GQueueTag, a plain TObject whose
  class lives in rtl, and StopOwnedQueue withdraws exactly those. }
var
  GQueueTag    : TObject = nil;
  GQueueLock   : TCriticalSection = nil;
  GQueueStopped: Boolean = False;
  GQueuePending: Integer = 0;
  GQueueDropped: Integer = 0;
  GQueueWithdrawn: Integer = 0;

function HostIsClosing: Boolean;
begin
  Result:= Assigned(GHostIsClosing) and GHostIsClosing();
end;

function OnMainThread: Boolean;
begin
  Result:= GetCurrentThreadId = MainThreadID;
end;

{ Wraps AProc so the pending count drops when it runs. v164 CLI-TAILS: StopOwnedQueue has already zeroed the count (and
  booked the closures as withdrawn); a closure RemoveQueuedEvents could not withdraw (a delayed ForceQueue) that still runs
  afterwards must not decrement it again, or the count goes negative and the summary subtracts a closure it already added. }
function Counted(const AProc: TThreadProcedure): TThreadProcedure;
begin
  Result:=
    procedure
    begin
      if not GQueueStopped then TInterlocked.Decrement(GQueuePending);
      if not HostIsClosing then AProc();
    end;
end;

{ Queues under the lock so a stop cannot slip between the check and the
  enqueue (a closure queued after the withdraw would outlive the unload). }
procedure EnqueueOwned(const AProc: TThreadProcedure; ADelayMs: Integer);
begin
  GQueueLock.Enter;
  try
    if GQueueStopped then
    begin
      TInterlocked.Increment(GQueueDropped);
      Exit;
    end;
    TInterlocked.Increment(GQueuePending);
    TThread.ForceQueue(TThread(GQueueTag), Counted(AProc), ADelayMs); { tag cast: rtl uses AThread only as a pointer tag and an opaque Sender (System.Classes FThread: TObject); see the block comment above }
  finally
    GQueueLock.Leave;
  end;
end;

procedure QueueOwned(const AProc: TThreadProcedure);
begin
  { TThread.Queue from the main thread runs at once; outside the lock, so a
    closure that queues again or waits cannot deadlock on it. }
  if OnMainThread then AProc() else EnqueueOwned(AProc, 0);
end;

procedure ForceQueueOwned(const AProc: TThreadProcedure; ADelayMs: Integer);
begin
  EnqueueOwned(AProc, ADelayMs);
end;

function OwnedQueuePending: Integer;
begin
  Result:= Max(0, TInterlocked.CompareExchange(GQueuePending, 0, 0));
end;

function StopOwnedQueue: Integer;
begin
  Result:= 0;
  if GQueueLock = nil then Exit;
  GQueueLock.Enter;
  try
    GQueueStopped:= True;
    TThread.RemoveQueuedEvents(TThread(GQueueTag)); { tag cast: the same tag EnqueueOwned queued under }
    Result:= TInterlocked.Exchange(GQueuePending, 0);
    TInterlocked.Add(GQueueWithdrawn, Result);
  finally
    GQueueLock.Leave;
  end;
end;

{ v1.66 IDE-AV. An anonymous worker's class (TAnonymousThread) lives in rtl,
  but its closure lives in the package: a worker still blocked in that closure
  at the unload wakes in the unmapped image (reproduced: TeardownHost anon,
  "AV at ? reading <closure code>"). Each owned thread is remembered by a
  duplicated handle -- signalled only once the thread has fully ended, after
  rtl released the closure -- plus an address in the closure's module. }
type
  TOwnedThread = record
    Handle: THandle;
    Code  : Pointer;
  end;

var
  GOwnedThreads: TArray<TOwnedThread> = nil;

{ Drops the entries whose thread has ended. Caller holds GQueueLock. }
procedure PruneEndedThreads;
var
  I, N: Integer;
begin
  N:= 0;
  for I:= 0 to High(GOwnedThreads) do
    if WaitForSingleObject(GOwnedThreads[I].Handle, 0) = WAIT_OBJECT_0 then
      CloseHandle(GOwnedThreads[I].Handle)
    else
    begin
      GOwnedThreads[N]:= GOwnedThreads[I];
      Inc(N);
    end;
  SetLength(GOwnedThreads, N);
end;

function CreateOwnedAnonymousThread(const AProc: TProc): TThread;
var
  Entry: TOwnedThread;
begin
  Result:= TThread.CreateAnonymousThread(AProc);
  { the closure's VMT: the reference points at the closure object, whose first slot is it }
  Entry.Code:= PPointer(PPointer(@AProc)^)^;
  if not DuplicateHandle(GetCurrentProcess, Result.Handle, GetCurrentProcess, @Entry.Handle, SYNCHRONIZE, False, 0) then
  begin
    { untracked: the stop cannot wait for it, so pin now rather than risk the unload }
    PinModuleOf(Entry.Code);
    PinModuleOf(@CreateOwnedAnonymousThread);
    Exit;
  end;
  GQueueLock.Enter;
  try
    PruneEndedThreads;
    GOwnedThreads:= GOwnedThreads + [Entry];
  finally
    GQueueLock.Leave;
  end;
end;

function StopOwnedThreads(ATimeoutMs: Cardinal): Integer;
var
  Threads : TArray<TOwnedThread>;
  Entry   : TOwnedThread;
  Deadline: UInt64;
  Tick    : UInt64;
  Pinned  : Boolean;
begin
  Result:= 0;
  if GQueueLock = nil then Exit;
  GQueueLock.Enter;
  try
    Threads:= GOwnedThreads;
    GOwnedThreads:= nil;
  finally
    GQueueLock.Leave;
  end;
  Pinned:= True;
  Deadline:= GetTickCount64 + ATimeoutMs;
  for Entry in Threads do
  begin
    Tick:= GetTickCount64;
    if WaitForSingleObject(Entry.Handle, if Tick >= Deadline then 0 else Cardinal(Deadline - Tick)) <> WAIT_OBJECT_0 then
    begin
      Inc(Result);
      Pinned:= PinModuleOf(Entry.Code) and Pinned;
    end;
    CloseHandle(Entry.Handle);
  end;
  if Result = 0 then Exit;
  Pinned:= PinModuleOf(@StopOwnedThreads) and Pinned;
  TInterlocked.Add(GAbandoned, Result);
  Trace(Format('owned threads: %d did not exit within %d ms -- abandoned; module pinned=%s',
    [Result, ATimeoutMs, BoolToStr(Pinned, True)]));
end;

function ThreadJoinSummary: string;
const
  YES_NO: array[Boolean] of string = ('N', 'Y');
begin
  Result:= Format('abandoned threads=%d, module pinned=%s, queued pending=%d', [AbandonedThreadCount,
    YES_NO[ModulePinned], OwnedQueuePending + TInterlocked.CompareExchange(GQueueWithdrawn, 0, 0)
    + TInterlocked.CompareExchange(GQueueDropped, 0, 0)]);
end;

initialization
  GQueueTag := TObject.Create;
  GQueueLock:= TCriticalSection.Create;

finalization
  StopOwnedThreads(0); { safety net: pins for any owned thread still alive }
  StopOwnedQueue; { safety net: a host that never called it }
  FreeAndNil(GQueueLock);
  FreeAndNil(GQueueTag);

end.
