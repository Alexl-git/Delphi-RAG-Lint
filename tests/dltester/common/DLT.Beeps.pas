unit DLT.Beeps;

/// <summary>Tests that drive windows are silent, and the runner names a test that beeps.</summary>
/// <remarks>A hidden desktop hides a window, not its sound: a message box or a refused key rings at the person who sits there. No setting of
/// Windows is touched. In this process, and in each 64-bit program a test starts, the one entry MessageBeep, the message boxes and the edit
/// boxes go through (NtUserMessageBeep of win32u.dll) is replaced in the memory of that process by a routine that only counts: those are the
/// swallowed beeps. Two kinds are not swallowed: those of a 32-bit program, and the one the kernel makes itself when a mouse button goes down
/// over a window that is switched off. What Windows announces as a sound (EVENT_SYSTEM_SOUND) is counted as one somebody can hear; it was
/// measured that a kind of beep without a sound is not announced, and it was not measured that every other one is. Only the tester and the
/// programs below it are looked at, never a program of the user. The counters are for one tester process.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Swallows and counts the beeps of the tester and of the programs it starts.</summary>
  TDLBeeps = class
  public
    /// <summary>Silences this process and watches its desktop. A second call does nothing.</summary>
    class procedure Start; static;
    /// <summary>Runs a routine while the desktop of the calling thread is watched: every program that opens a window there is silenced.</summary>
    /// <param name="pBody">The routine.</param>
    class procedure Watched(const pBody: TProc); static;
    /// <summary>The kind of beep that has no sound in the sound scheme of the user.</summary>
    /// <param name="pKind">MB_ICONQUESTION and the like.</param>
    /// <returns>False when each kind has a sound: then nothing may beep.</returns>
    class function QuietKind(out pKind: Cardinal): Boolean; static;
    /// <summary>The beeps that were swallowed since the last call.</summary>
    /// <returns>The count.</returns>
    class function TakeSwallowed: Integer; static;
    /// <summary>The system sounds that were played since the last call.</summary>
    /// <returns>The count.</returns>
    class function TakeHeard: Integer; static;
    /// <summary>Writes one line to the error output when there were beeps since the last call of a Take function or of this.</summary>
    /// <param name="pWho">The test or the fixture.</param>
    class procedure Report(const pWho: string); static;
  end;

const
  /// <summary>Start of the line about a test that beeps.</summary>
  BEEP_PREFIX = 'DLTester: BEEP ';
  /// <summary>Set to 1: the beeps are not swallowed, so that the tests of this unit are seen to fail.</summary>
  PLANT_ENV = 'DLTESTER_PLANT_BEEP';

implementation

uses
  Winapi.Messages,
  Winapi.TlHelp32,
  Winapi.Windows,
  System.Classes,
  System.Generics.Collections,
  System.SyncObjs,
  System.Win.Registry;

type
  TJump = packed record
    Code: array[0..5] of Byte; // jmp [the eight bytes behind it]
    Target: Pointer;
  end;

  { sub rsp,28h; mov rcx,Semaphore; mov edx,1; xor r8d,r8d; mov rax,Release; call rax; add rsp,28h; mov eax,1; ret }
  TCounter = packed record
    Enter: array[0..3] of Byte;
    LoadHandle: array[0..1] of Byte;
    Semaphore: THandle;
    LoadCount: array[0..7] of Byte;
    LoadRelease: array[0..1] of Byte;
    Release: Pointer;
    Leave: array[0..11] of Byte;
  end;

  { Watches one desktop on a thread of its own, because the messages of the hook come to the thread that set it. }
  TWatcher = class(TThread)
  strict private
    FDesktop: HDESK;
    FReady: TEvent;
  protected
    procedure Execute; override;
  public
    constructor Create(pDesktop: HDESK);
    destructor Destroy; override;
    procedure Finish;
  end;

const
  JUMP: array[0..5] of Byte = ($FF, $25, 0, 0, 0, 0);
  ENTER: array[0..3] of Byte = ($48, $83, $EC, $28);
  LOAD_HANDLE: array[0..1] of Byte = ($48, $B9);
  LOAD_COUNT: array[0..7] of Byte = ($BA, 1, 0, 0, 0, $45, $31, $C0);
  LOAD_RELEASE: array[0..1] of Byte = ($48, $B8);
  LEAVE_CODE: array[0..11] of Byte = ($FF, $D0, $48, $83, $C4, $28, $B8, 1, 0, 0, 0, $C3);
  EVENT_SYSTEM_SOUND = 1;
  EVENT_OBJECT_CREATE = $8000;
  WINEVENT_OUTOFCONTEXT = 0;
  PROCESS_QUERY_LIMITED = $1000; // winnt.h; not in Winapi.Windows
  THREAD_QUERY_LIMITED = $800;
  READY_MS = 10_000;
  SETTLE_MS = 50;
  PROCESS_RIGHTS = PROCESS_VM_OPERATION or PROCESS_VM_READ or PROCESS_VM_WRITE or PROCESS_QUERY_INFORMATION or PROCESS_DUP_HANDLE;

var
  GEntry: Pointer;
  GOriginal: TJump;
  GSemaphore: THandle;
  GHeard: Integer;
  GMain: TWatcher;
  GSeen: TDictionary<DWORD, Boolean>;
  GLock: TCriticalSection;

function SetWinEventHook(pMin, pMax: DWORD; pModule: HMODULE; pProc: Pointer; pProcess, pThread, pFlags: DWORD): THandle; stdcall; external user32;
function OpenThread(pAccess: DWORD; pInherit: BOOL; pThread: DWORD): THandle; stdcall; external kernel32;
function UnhookWinEvent(pHook: THandle): BOOL; stdcall; external user32;

function StartOf(pPid: DWORD): Int64;
var
  Born, Ended, Kernel, User: TFileTime;
begin
  Result:= 0;
  var Process: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, pPid);
  if Process = 0 then Exit;
  if GetProcessTimes(Process, Born, Ended, Kernel, User) then Result:= Int64(Born);
  CloseHandle(Process);
end;

{ The process that started pPid; 0 when it is gone or its number was given to a younger process. }
function ParentOf(pPid: DWORD): DWORD;
var
  Entry: TProcessEntry32;
begin
  Result:= 0;
  var Snapshot: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then Exit;
  Entry.dwSize:= SizeOf(Entry);
  var More: Boolean:= Process32First(Snapshot, Entry);
  while More and (Entry.th32ProcessID <> pPid) do More:= Process32Next(Snapshot, Entry);
  if More then Result:= Entry.th32ParentProcessID;
  CloseHandle(Snapshot);
  if StartOf(Result) > StartOf(pPid) then Result:= 0;
end;

{ Whether pPid is this process or was started below it. }
function IsOurs(pPid: DWORD): Boolean;
const
  LEVELS = 8;
begin
  for var I: Integer:= 1 to LEVELS do
  begin
    if pPid = GetCurrentProcessId then Exit(True);
    if pPid = 0 then Exit(False);
    pPid:= ParentOf(pPid);
  end;
  Result:= False;
end;

{ Puts pJump over the entry; the two pages of code belong to this one process from then on. }
function PutEntry(pProcess: THandle; const pJump: TJump): Boolean;
var
  Before: DWORD;
  Done: NativeUInt;
begin
  Result:= VirtualProtectEx(pProcess, GEntry, SizeOf(pJump), PAGE_EXECUTE_READWRITE, Before);  // dl:ok writable-executable-memory@5374 -- REVIEWED 2026-12-28 GUITEST311: other threads run code of this page while the entry is replaced, so it must stay executable; for the length of one write
  if not Result then Exit;
  Result:= WriteProcessMemory(pProcess, GEntry, @pJump, SizeOf(pJump), Done);
  VirtualProtectEx(pProcess, GEntry, SizeOf(pJump), Before, Before);
  FlushInstructionCache(pProcess, GEntry, SizeOf(pJump));
end;

{ Silences one process. False = it stays as it is: 32 bits, not ready yet, or done before. }
function Silence(pProcess: THandle): Boolean;  // dl:ok too-many-exit-points@0984 -- REVIEWED 2026-12-28 GUITEST311: Windows can refuse each step, and the process then stays as it is
var
  Before: DWORD;
  Counter: TCounter;
  Done: NativeUInt;
  Found, New: TJump;
  Small: BOOL;
begin
  Result:= False;
  if GetEnvironmentVariable(PLANT_ENV) = '1' then Exit; // planted fault: nothing is swallowed
  if (GEntry = nil) or not IsWow64Process(pProcess, Small) or Small then Exit;
  if not ReadProcessMemory(pProcess, GEntry, @Found, SizeOf(Found), Done) or not CompareMem(@Found, @GOriginal, SizeOf(Found)) then Exit;
  Move(ENTER, Counter.Enter, SizeOf(ENTER));
  Move(LOAD_HANDLE, Counter.LoadHandle, SizeOf(LOAD_HANDLE));
  Move(LOAD_COUNT, Counter.LoadCount, SizeOf(LOAD_COUNT));
  Move(LOAD_RELEASE, Counter.LoadRelease, SizeOf(LOAD_RELEASE));
  Move(LEAVE_CODE, Counter.Leave, SizeOf(LEAVE_CODE));
  Counter.Release:= GetProcAddress(GetModuleHandle(kernel32), 'ReleaseSemaphore');
  if not DuplicateHandle(GetCurrentProcess, GSemaphore, pProcess, @Counter.Semaphore, 0, False, DUPLICATE_SAME_ACCESS) then Exit;
  var Code: Pointer:= VirtualAllocEx(pProcess, nil, SizeOf(Counter), MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  if (Code = nil) or not WriteProcessMemory(pProcess, Code, @Counter, SizeOf(Counter), Done) then Exit;
  if not VirtualProtectEx(pProcess, Code, SizeOf(Counter), PAGE_EXECUTE_READ, Before) then Exit;
  Move(JUMP, New.Code, SizeOf(JUMP));
  New.Target:= Code;
  Result:= PutEntry(pProcess, New);
end;

procedure OnEvent(pHook: THandle; pEvent: DWORD; pWnd: HWND; pObject, pChild: Longint; pThread, pTime: DWORD); stdcall;
var
  Known: Boolean;
  Pid: DWORD;
begin
  Pid:= 0;
  if pWnd <> 0 then GetWindowThreadProcessId(pWnd, Pid);
  if Pid = 0 then
  begin
    var Thread: THandle:= OpenThread(THREAD_QUERY_LIMITED, False, pThread);
    if Thread <> 0 then
    begin
      Pid:= GetProcessIdOfThread(Thread);
      CloseHandle(Thread);
    end;
  end;
  if pEvent = EVENT_SYSTEM_SOUND then
  begin
    if IsOurs(Pid) then TInterlocked.Increment(GHeard);
    Exit;
  end;
  if (Pid = 0) or (Pid = GetCurrentProcessId) then Exit;
  GLock.Enter;
  try
    Known:= GSeen.ContainsKey(Pid);
    if not Known then GSeen.Add(Pid, True);
  finally
    GLock.Leave;
  end;
  if Known or not IsOurs(Pid) then Exit;
  var Process: THandle:= OpenProcess(PROCESS_RIGHTS, False, Pid);
  if Process = 0 then Exit;
  Silence(Process);
  CloseHandle(Process);
end;

constructor TWatcher.Create(pDesktop: HDESK);
begin
  FDesktop:= pDesktop;
  FReady:= TEvent.Create(nil, True, False, '');
  inherited Create(False);
  FReady.WaitFor(READY_MS);
end;

destructor TWatcher.Destroy;
begin
  inherited;
  FReady.Free;
end;

procedure TWatcher.Execute;  // dl:ok exception-escapes-thread@6b59 -- REVIEWED 2026-12-28 GUITEST311: only Windows calls, none of them raises
var
  Msg: TMsg;
begin
  SetThreadDesktop(FDesktop);
  var Sounds: THandle:= SetWinEventHook(EVENT_SYSTEM_SOUND, EVENT_SYSTEM_SOUND, 0, @OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  var Windows_: THandle:= SetWinEventHook(EVENT_OBJECT_CREATE, EVENT_OBJECT_CREATE, 0, @OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  PeekMessage(Msg, 0, 0, 0, PM_NOREMOVE); // from here on Finish can post
  FReady.SetEvent;
  while GetMessage(Msg, 0, 0, 0) do DispatchMessage(Msg);
  UnhookWinEvent(Sounds);
  UnhookWinEvent(Windows_);
end;

procedure TWatcher.Finish;
begin
  Winapi.Windows.Sleep(SETTLE_MS); // the last announcements are on their way
  PostThreadMessage(ThreadID, WM_QUIT, 0, 0);
  WaitFor;
end;

class procedure TDLBeeps.Start;
begin
  if GMain <> nil then Exit;
  GEntry:= GetProcAddress(GetModuleHandle('win32u.dll'), 'NtUserMessageBeep');
  if GEntry <> nil then Move(GEntry^, GOriginal, SizeOf(GOriginal));
  GSemaphore:= CreateSemaphore(nil, 0, MaxInt, nil);
  Silence(GetCurrentProcess);
  GMain:= TWatcher.Create(GetThreadDesktop(GetCurrentThreadId));
end;

class procedure TDLBeeps.Watched(const pBody: TProc);
begin
  var Watcher: TWatcher:= TWatcher.Create(GetThreadDesktop(GetCurrentThreadId));
  try
    pBody();
  finally
    Watcher.Finish;
    Watcher.Free;
  end;
end;

class function TDLBeeps.QuietKind(out pKind: Cardinal): Boolean;
const
  QUESTION = 'AppEvents\Schemes\Apps\.Default\SystemQuestion\.Current';
begin
  pKind:= MB_ICONQUESTION;
  var Reg: TRegistry:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    Result:= Reg.OpenKeyReadOnly(QUESTION) and (Reg.ReadString('') = '');
  finally
    Reg.Free;
  end;
end;

class function TDLBeeps.TakeSwallowed: Integer;
begin
  Result:= 0;
  while (GSemaphore <> 0) and (WaitForSingleObject(GSemaphore, 0) = WAIT_OBJECT_0) do Inc(Result);
end;

class function TDLBeeps.TakeHeard: Integer;
begin
  Result:= TInterlocked.Exchange(GHeard, 0);
end;

class procedure TDLBeeps.Report(const pWho: string);
begin
  var Swallowed: Integer:= TakeSwallowed;
  var Heard: Integer:= TakeHeard;
  if Swallowed + Heard > 0 then System.Writeln(ErrOutput, BEEP_PREFIX, pWho, ': ', Swallowed, ' swallowed, ', Heard, ' to be heard');
end;

initialization
  GLock:= TCriticalSection.Create;
  GSeen:= TDictionary<DWORD, Boolean>.Create;

finalization
  if GMain <> nil then GMain.Finish;
  GMain.Free;
  GSeen.Free;
  GLock.Free;

end.
