unit DRagLint.Core.ThreadEnd;

/// <summary>2.15 LSPEND315: how the program ends when one of its threads could not be waited for.</summary>
/// <remarks>
/// The end of a program frees the memory manager and the classes of the RTL before Windows ends the other threads. A thread that takes a step in
/// between, its first one too, reads freed memory: an access violation after the work was done. So every thread is waited for, each wait has a limit,
/// and what the thread uses is not freed when the limit has passed. Only then this unit acts: the program ends at once, with its exit code, without
/// the finalization of its units and of the DLLs. When all threads have ended in time it does nothing and costs nothing.
/// <para>In a DLL or a package the process belongs to somebody else: there the module only stays loaded, so that the thread finishes in code that is
/// still there.</para>
/// </remarks>

interface

/// <summary>Notes that a thread of this program still runs and nobody waits for it any more.</summary>
/// <remarks>Main thread, after a wait that has run into its limit. What the thread uses must stay alive.</remarks>
procedure ThreadLeftBehind;

/// <summary>True after ThreadLeftBehind: what such a thread may use must not be freed.</summary>
/// <returns>False when every thread has ended in time.</returns>
function AnyThreadLeft: Boolean;

/// <summary>Ends the program now when ThreadLeftBehind was called in it, otherwise does nothing.</summary>
/// <remarks>For the finalization of a unit that itself waits for a thread: there it is too late for the exit procedure. Never returns when it
/// ends the program. Does nothing in a DLL or a package.</remarks>
procedure EndWhenThreadLeft;

/// <summary>Waits for a thread that may stand in a read or write on a pipe, and calls that off.</summary>
/// <param name="AThread">Handle of the thread. It was told to end already.</param>
/// <param name="AQuietMs">So long it may go on by itself first.</param>
/// <param name="ALimitMs">The longest wait, AQuietMs included.</param>
/// <returns>True when the thread has ended.</returns>
/// <remarks>The call-off is repeated: one that comes between two reads has no effect. Not for a thread that writes to a database or a file.</remarks>
function CallOffAndWait(AThread: THandle; AQuietMs, ALimitMs: Cardinal): Boolean;

/// <summary>Waits for a thread, but not longer than the limit, and meanwhile does for it what it needs the main thread for.</summary>
/// <param name="AThread">Handle of the thread. It was told to end already, and its object does not free itself.</param>
/// <param name="ALimitMs">The longest wait.</param>
/// <returns>True when the thread has ended. False: keep alive what it uses and call ThreadLeftBehind.</returns>
/// <remarks>On the main thread it runs what threads have handed over with TThread.Synchronize or TThread.Queue and lets messages sent to its
/// windows through, as TThread.WaitFor does: otherwise a thread that wants to draw would wait for the main thread and the main thread for it.
/// So a queued procedure may run during this wait: one that belongs to an object that is being freed has to see that itself. On another thread it
/// only waits.</remarks>
function WaitForThread(AThread: THandle; ALimitMs: Cardinal): Boolean;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils;

const
  STEP_MS = 10;
  PIN_MODULE_OF_ADDRESS = $1 or $4; { GET_MODULE_HANDLE_EX_FLAG_PIN, _FROM_ADDRESS: not in Winapi.Windows }

function GetModuleHandleExW(AFlags: DWORD; AAddress: Pointer; out AModule: HMODULE): BOOL; stdcall; external kernel32;

var
  GLeft: Boolean = False;

function AnyThreadLeft: Boolean;
begin
  Result:= GLeft;
end;

function OwnProgram: Boolean;
begin
  Result:= not IsLibrary and not ModuleIsPackage;
end;

procedure FlushText(var AText: Text);
begin
  if TTextRec(AText).Mode <> fmOutput then Exit;
  {$I-}
  Flush(AText);
  {$I+}
  SetInOutRes(0); { nobody reads it any more when it failed }
end;

procedure EndWhenThreadLeft;
begin
  if not GLeft or not OwnProgram then Exit;
  FlushText(Output);
  FlushText(ErrOutput);
  TerminateProcess(GetCurrentProcess, Cardinal(ExitCode));  // dl:ok halt-in-library@a857 -- REVIEWED 2026-12-30 LSPEND315: OwnProgram: never in a DLL or a package
end;

procedure ThreadLeftBehind;
begin
  if GLeft then Exit;
  GLeft:= True;
  if OwnProgram then ExitProc:= @EndWhenThreadLeft { the RTL calls it before it finalizes the first unit, after Halt too }
  else
  begin
    var Module: HMODULE;
    GetModuleHandleExW(PIN_MODULE_OF_ADDRESS, @ThreadLeftBehind, Module);
  end;
end;

function CallOffAndWait(AThread: THandle; AQuietMs, ALimitMs: Cardinal): Boolean;
begin
  var Start: UInt64:= GetTickCount64;
  Result:= WaitForSingleObject(AThread, AQuietMs) = WAIT_OBJECT_0;
  while not Result and (GetTickCount64 - Start < ALimitMs) do
  begin
    CancelSynchronousIo(AThread);
    Result:= WaitForSingleObject(AThread, STEP_MS) = WAIT_OBJECT_0;
  end;
end;

function WaitForThread(AThread: THandle; ALimitMs: Cardinal): Boolean;
const
  THREAD_ENDED = WAIT_OBJECT_0;
  WORK_CAME    = WAIT_OBJECT_0 + 1;
  MESSAGE_CAME = WAIT_OBJECT_0 + 2;
var
  Handles: array[0..1] of THandle;
  Msg    : TMsg;
begin
  if GetCurrentThreadId <> MainThreadID then Exit(WaitForSingleObject(AThread, ALimitMs) = WAIT_OBJECT_0);
  Handles[0]:= AThread;
  Handles[1]:= SyncEvent;
  var Start: UInt64:= GetTickCount64;
  var Past : UInt64:= 0;
  repeat
    var Woken: DWORD:= MsgWaitForMultipleObjects(Length(Handles), Handles, False, ALimitMs - Cardinal(Past), QS_SENDMESSAGE);
    case Woken of
      THREAD_ENDED: Exit(True);
      WORK_CAME   : CheckSynchronize;
      MESSAGE_CAME: PeekMessage(Msg, 0, 0, 0, PM_NOREMOVE); { delivers the sent message; takes none out of the queue }
      else Break; { the limit, or a handle that is none }
    end;
    Past:= GetTickCount64 - Start;
  until Past >= ALimitMs;
  Result:= WaitForSingleObject(AThread, 0) = WAIT_OBJECT_0;
end;

end.
