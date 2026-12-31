unit DLT.Beeps;

/// <summary>Tests that drive windows are silent, and the runner names a test that beeps.</summary>
/// <remarks>A hidden desktop hides a window, not its sound: a message box or a refused key rings at the person who sits there. No setting of
/// Windows is touched. In this process, and in each program a test starts, the one entry MessageBeep, the message boxes and the edit
/// boxes go through (NtUserMessageBeep of win32u.dll) is replaced in the memory of that process by a routine that only counts: those are the
/// swallowed beeps. A 32-bit program has a win32u.dll of its own, where the same is done with 32-bit code. One kind is not swallowed: the one
/// the kernel makes itself when a mouse button goes down over a window that is switched off. What Windows announces as a sound (EVENT_SYSTEM_SOUND) is counted as one somebody can hear; it was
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
    /// <summary>Whether a program is seen for the first time; from then on it is known.</summary>
    /// <param name="pProgram">The process id.</param>
    /// <param name="pStarted">When it was started: Windows gives the id of an ended program to a later one.</param>
    /// <returns>False for a program that was asked about before.</returns>
    class function IsNew(pProgram: Cardinal; pStarted: Int64): Boolean; static;
    /// <summary>The program could not be silenced yet: its next window counts as its first again, a limited number of times.</summary>
    /// <param name="pProgram">Process id.</param>
    /// <param name="pStarted">Its start time.</param>
    /// <remarks>On a full machine a program can need longer to load than the watch waits; without this it was never looked at again and rang.</remarks>
    class procedure TryAgain(pProgram: Cardinal; pStarted: Int64); static;
    /// <summary>The kind of beep that has no sound in the sound scheme of the user.</summary>
    /// <param name="pKind">MB_ICONQUESTION and the like.</param>
    /// <returns>False when each kind has a sound: then nothing may beep.</returns>
    class function QuietKind(out pKind: Cardinal): Boolean; static;
    /// <summary>The beeps that were swallowed since the last call.</summary>
    /// <returns>The count.</returns>
    class function TakeSwallowed: Integer; static;
    /// <summary>Processor time of the thread that watches the desktop of this tester for its whole life; other testers can keep it busy.</summary>
    /// <returns>Milliseconds; 0 before Start.</returns>
    class function WatchCpuMs: Int64; static;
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
  /// <summary>Milliseconds the watching thread takes until it can be told to end, as on a full PC; nobody waits for it longer than half of that.</summary>
  PLANT_SLOW_ENV = 'DLTESTER_PLANT_SLOW_WATCH';
  /// <summary>Planted fault: the watch finds each started program not ready this many times.</summary>
  PLANT_MISS_ENV = 'DLTESTER_PLANT_BEEP_MISS';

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

  { The same for a program of 32 bits: push 0; push 1; push Semaphore; mov eax,Release; call eax; mov eax,1; ret 4 }
  TSmallCounter = packed record
    PushArguments: array[0..3] of Byte;
    PushHandle: Byte;
    Semaphore: Cardinal;
    LoadRelease: Byte;
    Release: Cardinal;
    Leave: array[0..9] of Byte;
  end;

  TSmallJump = packed record
    Code: Byte; // jmp, relative to the byte behind it
    Distance: Integer;
  end;

  { Watches one desktop on a thread of its own, because the messages of the hook come to the thread that set it. }
  TWatcher = class(TThread)
  strict private
    FDesktop: HDESK;
    FReady: TEvent;
    FSlowMs: Integer; { PLANT_SLOW_ENV; 0 = nothing planted }
  protected
    procedure Execute; override;
  public
    constructor Create(pDesktop: HDESK);
    destructor Destroy; override;
    procedure Finish;
    class procedure Close(var pWatcher: TWatcher); static;
  end;

const
  JUMP: array[0..5] of Byte = ($FF, $25, 0, 0, 0, 0);
  ENTER: array[0..3] of Byte = ($48, $83, $EC, $28);
  LOAD_HANDLE: array[0..1] of Byte = ($48, $B9);
  LOAD_COUNT: array[0..7] of Byte = ($BA, 1, 0, 0, 0, $45, $31, $C0);
  LOAD_RELEASE: array[0..1] of Byte = ($48, $B8);
  LEAVE_CODE: array[0..11] of Byte = ($FF, $D0, $48, $83, $C4, $28, $B8, 1, 0, 0, 0, $C3);
  SMALL_ARGUMENTS: array[0..3] of Byte = ($6A, 0, $6A, 1);
  SMALL_PUSH = $68;
  SMALL_LOAD = $B8; // mov eax, ..: also the first byte of each entry of the 32-bit win32u.dll
  SMALL_LEAVE: array[0..9] of Byte = ($FF, $D0, SMALL_LOAD, 1, 0, 0, 0, $C2, 4, 0);
  SMALL_JUMP = $E9;
  LIST_MODULES_32BIT = 1;
  MAX_MODULES = 512;
  EVENT_SYSTEM_SOUND = 1;
  EVENT_OBJECT_CREATE = $8000;
  WINEVENT_OUTOFCONTEXT = 0;
  PROCESS_QUERY_LIMITED = $1000; // winnt.h; not in Winapi.Windows
  THREAD_QUERY_LIMITED = $800;
  READY_MS = 10_000;
  END_MS = 120_000;
  SETTLE_MS = 50;
  TRIES = 5; // the program may still be loading
  AGAIN_MS = 20;
  PROCESS_RIGHTS = PROCESS_VM_OPERATION or PROCESS_VM_READ or PROCESS_VM_WRITE or PROCESS_QUERY_INFORMATION or PROCESS_DUP_HANDLE;

var
  GEntry: Pointer;
  GOriginal: TJump;
  GSemaphore: THandle;
  GHeard: Integer;
  GMain: TWatcher;
  GSeen: TDictionary<DWORD, Int64>; // process id -> when it was started
  GRounds: TDictionary<Int64, Integer>; // start time of a program -> how often it was not ready
  GMissed: TDictionary<DWORD, Integer>; // PLANT_MISS_ENV: process id -> looks so far
  GLock: TCriticalSection;

function SetWinEventHook(pMin, pMax: DWORD; pModule: HMODULE; pProc: Pointer; pProcess, pThread, pFlags: DWORD): THandle; stdcall; external user32;
function OpenThread(pAccess: DWORD; pInherit: BOOL; pThread: DWORD): THandle; stdcall; external kernel32;
function UnhookWinEvent(pHook: THandle): BOOL; stdcall; external user32;
function EnumProcessModulesEx(pProcess: THandle; pModules: Pointer; pSize: DWORD; out pNeeded: DWORD; pFilter: DWORD): BOOL; stdcall; external kernel32 name 'K32EnumProcessModulesEx';
function GetModuleBaseName(pProcess: THandle; pModule: HMODULE; pName: PChar; pSize: DWORD): DWORD; stdcall; external kernel32 name 'K32GetModuleBaseNameW';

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
function PutEntry(pProcess: THandle; pEntry, pJump: Pointer; pSize: NativeUInt): Boolean;
var
  Before: DWORD;
  Done: NativeUInt;
begin
  Result:= VirtualProtectEx(pProcess, pEntry, pSize, PAGE_EXECUTE_READWRITE, Before);  // dl:ok writable-executable-memory@0a9b -- REVIEWED 2026-12-28 GUITEST311: other threads run code of this page while the entry is replaced, so it must stay executable; for the length of one write
  if not Result then Exit;
  Result:= WriteProcessMemory(pProcess, pEntry, pJump, pSize, Done);
  VirtualProtectEx(pProcess, pEntry, pSize, Before, Before);
  FlushInstructionCache(pProcess, pEntry, pSize);
end;

{ The base of a 32-bit module of a 32-bit process; 0 = not loaded (yet). }
function SmallModule(pProcess: THandle; const pName: string): NativeUInt;
var
  Modules: array[0..MAX_MODULES - 1] of HMODULE;
  Name: array[0..MAX_PATH] of Char;
  Needed: DWORD;
begin
  Result:= 0;
  if not EnumProcessModulesEx(pProcess, @Modules, SizeOf(Modules), Needed, LIST_MODULES_32BIT) then Exit;
  var Count: Integer:= Integer(Needed) div SizeOf(HMODULE);
  if Count > MAX_MODULES then Count:= MAX_MODULES;
  for var I: Integer:= 0 to Count - 1 do
    if (GetModuleBaseName(pProcess, Modules[I], Name, MAX_PATH) > 0) and SameText(Name, pName) then Exit(Modules[I]);
end;

{ The address of a routine a 32-bit module of another process exports; 0 = none, or it is passed on to another DLL. GetProcAddress knows only the
  modules of this process, so the table of exports is read there. }
function SmallExport(pProcess: THandle; const pModule: string; const pRoutine: AnsiString): NativeUInt;
const
  AT_HEADER = $3C;     // IMAGE_DOS_HEADER.e_lfanew
  AT_EXPORTS = $78;    // from there: the first data directory of a 32-bit module
  AT_COUNT = 24;       // IMAGE_EXPORT_DIRECTORY.NumberOfNames, then AddressOfFunctions, AddressOfNames, AddressOfNameOrdinals
type
  TPlace = record Start, Size: Cardinal; end;
  TTables = record Count, Routines, Names, Ordinals: Cardinal; end;
var
  Header: Cardinal;
  Place: TPlace;
  Tables: TTables;
  Done: NativeUInt;
begin
  Result:= 0;
  var Base: NativeUInt:= SmallModule(pProcess, pModule);
  if (Base = 0) or not ReadProcessMemory(pProcess, Pointer(Base + AT_HEADER), @Header, SizeOf(Header), Done) or
    not ReadProcessMemory(pProcess, Pointer(Base + Header + AT_EXPORTS), @Place, SizeOf(Place), Done) or (Place.Size < AT_COUNT + SizeOf(Tables)) then Exit;
  var Block: TBytes;
  SetLength(Block, Place.Size + 1); // one zero more: each name ends inside
  if not ReadProcessMemory(pProcess, Pointer(Base + Place.Start), @Block[0], Place.Size, Done) then Exit;
  Move(Block[AT_COUNT], Tables, SizeOf(Tables));
  for var I: Cardinal:= 1 to Tables.Count do
  begin
    var Name: Cardinal:= PCardinal(@Block[Tables.Names - Place.Start + (I - 1) * SizeOf(Cardinal)])^;
    if AnsiString(PAnsiChar(@Block[Name - Place.Start])) <> pRoutine then Continue;
    var Ordinal: Word:= PWord(@Block[Tables.Ordinals - Place.Start + (I - 1) * SizeOf(Word)])^;
    var Routine: Cardinal:= PCardinal(@Block[Tables.Routines - Place.Start + Ordinal * SizeOf(Cardinal)])^;
    if (Routine < Place.Start) or (Routine >= Place.Start + Place.Size) then Result:= Base + Routine;
    Exit;
  end;
end;

{ Silences a program of 32 bits. False = it stays as it is: not ready yet, or done before. }
function SilenceSmall(pProcess: THandle): Boolean;
var
  Before: DWORD;
  Counter: TSmallCounter;
  Done: NativeUInt;
  Found: Byte;
  Handle: THandle;
  Jump_: TSmallJump;
begin
  Result:= False;
  var Entry: NativeUInt:= SmallExport(pProcess, 'win32u.dll', 'NtUserMessageBeep');
  var Release: NativeUInt:= SmallExport(pProcess, kernel32, 'ReleaseSemaphore');
  if (Entry = 0) or (Release = 0) or not ReadProcessMemory(pProcess, Pointer(Entry), @Found, SizeOf(Found), Done) or (Found <> SMALL_LOAD) then Exit;
  if not DuplicateHandle(GetCurrentProcess, GSemaphore, pProcess, @Handle, 0, False, DUPLICATE_SAME_ACCESS) then Exit;
  Move(SMALL_ARGUMENTS, Counter.PushArguments, SizeOf(SMALL_ARGUMENTS));
  Counter.PushHandle:= SMALL_PUSH;
  Counter.Semaphore:= Cardinal(Handle);
  Counter.LoadRelease:= SMALL_LOAD;
  Counter.Release:= Cardinal(Release); // dl:ok nativeint-truncation@2753 -- REVIEWED 2026-12-28 TESTS312: an address in a 32-bit process
  Move(SMALL_LEAVE, Counter.Leave, SizeOf(SMALL_LEAVE));
  var Code: Pointer:= VirtualAllocEx(pProcess, nil, SizeOf(Counter), MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
  if (Code = nil) or not WriteProcessMemory(pProcess, Code, @Counter, SizeOf(Counter), Done) then Exit;
  if not VirtualProtectEx(pProcess, Code, SizeOf(Counter), PAGE_EXECUTE_READ, Before) then Exit;
  Jump_.Code:= SMALL_JUMP;
  Jump_.Distance:= Integer(Int64(NativeUInt(Code)) - Int64(Entry) - SizeOf(Jump_));
  Result:= PutEntry(pProcess, Pointer(Entry), @Jump_, SizeOf(Jump_));
end;

{ Silences one process. False = it stays as it is: not ready yet, or done before. }
function Silence(pProcess: THandle): Boolean;  // dl:ok too-many-exit-points@3654 -- REVIEWED 2026-12-28 GUITEST311: Windows can refuse each step, and the process then stays as it is
var
  Before: DWORD;
  Counter: TCounter;
  Done: NativeUInt;
  Found, New: TJump;
  Small: BOOL;
begin
  Result:= False;
  if GetEnvironmentVariable(PLANT_ENV) = '1' then Exit; // planted fault: nothing is swallowed
  if (GEntry = nil) or not IsWow64Process(pProcess, Small) then Exit;
  if Small then Exit(SilenceSmall(pProcess));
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
  Result:= PutEntry(pProcess, GEntry, @New, SizeOf(New));
end;

{ Planted fault: the first so many looks at each program find it not ready. }
function MissPlanted(pPid: DWORD): Boolean;
var
  Done: Integer;
begin
  var Misses: Integer:= StrToIntDef(GetEnvironmentVariable(PLANT_MISS_ENV), 0);
  if Misses = 0 then Exit(False);
  GLock.Enter;
  try
    if not GMissed.TryGetValue(pPid, Done) then Done:= 0;
    Result:= Done < Misses;
    GMissed.AddOrSetValue(pPid, Done + 1);
  finally
    GLock.Leave;
  end;
end;

procedure OnEvent(pHook: THandle; pEvent: DWORD; pWnd: HWND; pObject, pChild: Longint; pThread, pTime: DWORD); stdcall;
var
  Ended, InKernel, InUser, Started: TFileTime;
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
  var Process: THandle:= OpenProcess(PROCESS_RIGHTS, False, Pid);
  if Process = 0 then Exit;
  try
    if not GetProcessTimes(Process, Started, Ended, InKernel, InUser) or not TDLBeeps.IsNew(Pid, Int64(Started)) or not IsOurs(Pid) then Exit;
    for var I: Integer:= 1 to TRIES do
    begin
      if not MissPlanted(Pid) and Silence(Process) then Exit;
      Winapi.Windows.Sleep(AGAIN_MS);
    end;
    TDLBeeps.TryAgain(Pid, Int64(Started));
  finally
    CloseHandle(Process);
  end;
end;

constructor TWatcher.Create(pDesktop: HDESK);
begin
  FDesktop:= pDesktop;
  FReady:= TEvent.Create(nil, True, False, '');
  FSlowMs:= StrToIntDef(GetEnvironmentVariable(PLANT_SLOW_ENV), 0);
  inherited Create(False);
  FReady.WaitFor(if FSlowMs > 0 then FSlowMs div 2 else READY_MS); // not ready in time: the body runs without a watch, Finish waits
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
  Priority:= tpTimeCritical; // it works for a moment per program, and must be done before that program rings, also on a full machine
  var Sounds: THandle:= SetWinEventHook(EVENT_SYSTEM_SOUND, EVENT_SYSTEM_SOUND, 0, @OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  var Windows_: THandle:= SetWinEventHook(EVENT_OBJECT_CREATE, EVENT_OBJECT_CREATE, 0, @OnEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  if FSlowMs > 0 then Winapi.Windows.Sleep(FSlowMs);
  PeekMessage(Msg, 0, 0, 0, PM_NOREMOVE); // from here on Finish can post
  FReady.SetEvent;
  while GetMessage(Msg, 0, 0, 0) do DispatchMessage(Msg);
  UnhookWinEvent(Sounds);
  UnhookWinEvent(Windows_);
end;

{ Posted again until the thread has ended: Windows drops a message for a thread that has no message queue yet, and on a full PC the thread may
  not have got that far when a short body is done. After one dropped WM_QUIT the tester waited for ever, without CPU use. }
procedure TWatcher.Finish;
begin
  Winapi.Windows.Sleep(SETTLE_MS); // the last announcements are on their way
  var Since: UInt64:= GetTickCount64;
  repeat
    PostThreadMessage(ThreadID, WM_QUIT, 0, 0);
    if WaitForSingleObject(Handle, AGAIN_MS) = WAIT_OBJECT_0 then Exit;
  until GetTickCount64 - Since > END_MS;
  raise EInvalidOpException.CreateFmt('DLT.Beeps: the thread that watches the desktop did not end within %d s', [END_MS div MSecsPerSec]);
end;

{ Ends and frees; a thread that does not end is left alone, because to free it is to wait for it. }
class procedure TWatcher.Close(var pWatcher: TWatcher);
begin
  var Watcher: TWatcher:= pWatcher;
  pWatcher:= nil;
  if Watcher = nil then Exit;
  Watcher.Finish;
  Watcher.Free;
end;

class function TDLBeeps.IsNew(pProgram: Cardinal; pStarted: Int64): Boolean;
var
  Known: Int64;
begin
  GLock.Enter;
  try
    Result:= not GSeen.TryGetValue(pProgram, Known) or (Known <> pStarted);
    if Result then GSeen.AddOrSetValue(pProgram, pStarted);
  finally
    GLock.Leave;
  end;
end;

class procedure TDLBeeps.TryAgain(pProgram: Cardinal; pStarted: Int64);
const
  ROUNDS = 50; // a program that Windows never lets us change must not cost time at each of its windows
var
  Known: Int64;
  Round_: Integer;
begin
  GLock.Enter;
  try
    if not GRounds.TryGetValue(pStarted, Round_) then Round_:= 0;
    GRounds.AddOrSetValue(pStarted, Round_ + 1);
    if (Round_ < ROUNDS) and GSeen.TryGetValue(pProgram, Known) and (Known = pStarted) then GSeen.Remove(pProgram);
  finally
    GLock.Leave;
  end;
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
    TWatcher.Close(Watcher);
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

class function TDLBeeps.WatchCpuMs: Int64;
const
  FILETIME_PER_MS = 10_000;
var
  Created, Exited, Kernel, User: TFileTime;
begin
  Result:= 0;
  if (GMain <> nil) and GetThreadTimes(GMain.Handle, Created, Exited, Kernel, User) then Result:= (Int64(Kernel) + Int64(User)) div FILETIME_PER_MS;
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
  GSeen:= TDictionary<DWORD, Int64>.Create;
  GRounds:= TDictionary<Int64, Integer>.Create;
  GMissed:= TDictionary<DWORD, Integer>.Create;

finalization
  TWatcher.Close(GMain);
  GSeen.Free;
  GRounds.Free;
  GMissed.Free;
  GLock.Free;

end.
