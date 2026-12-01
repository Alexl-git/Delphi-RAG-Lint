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
/// 'abandoned threads=N, module pinned=Y|N'.</summary>
/// <returns>The fragment, e.g. 'abandoned threads=0, module pinned=N'.</returns>
function ThreadJoinSummary: string;

var
  /// <summary>Set by the host to receive abandon trace lines; every call is
  /// guarded so a broken log cannot break a teardown.</summary>
  GThreadJoinTrace: TThreadJoinTraceProc = nil;

implementation

uses
    Winapi.Windows
  , System.SysUtils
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

function ThreadJoinSummary: string;
const
  YES_NO: array[Boolean] of string = ('N', 'Y');
begin
  Result:= Format('abandoned threads=%d, module pinned=%s', [AbandonedThreadCount, YES_NO[ModulePinned]]);
end;

end.
