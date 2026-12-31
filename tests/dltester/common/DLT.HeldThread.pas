unit DLT.HeldThread;

/// <summary>Runs a Win64 program with one of its threads held before its first step, to see what becomes of that thread when the program ends.</summary>
/// <remarks>The tester is the debugger of the program. A thread that starts in the program's own code is stopped before its first step and let go
/// when the main thread is about to leave the process (kernel32 ExitProcess), which is after the end of the RTL. A program that comes to that point
/// with the thread still held is faulty: the thread takes its first step in freed memory. A sound one has waited in vain and ends itself without
/// the end of the RTL. A thread somebody waits for without a limit is let go after HELD_RELEASE_MS.
/// Made in 2.15 for area v315lspend, used by v316threads too.</remarks>

interface

uses
  System.SysUtils,
  Winapi.Windows;

const
  /// <summary>So long after the thread was held, or the program was told to end, it is let go.</summary>
  HELD_RELEASE_MS = 20000;

type
  /// <summary>How a run ended.</summary>
  TDLHeldRun = record
    /// <summary>A thread was held.</summary>
    Held: Boolean;
    /// <summary>The main thread came to the end of the process while it was held.</summary>
    LeftAlone: Boolean;
    /// <summary>The held thread broke down when it was let go there.</summary>
    Crashed: Boolean;
    /// <summary>It was let go because the program waited for it longer than HELD_RELEASE_MS.</summary>
    Released: Boolean;
    /// <summary>The program was still there at the limit of the run.</summary>
    Hung: Boolean;
    /// <summary>Exit code of the program.</summary>
    ExitCode: Cardinal;
    /// <summary>From the start to the end.</summary>
    Ms: UInt64;
    /// <summary>From the moment it was told to end to the end; 0 = nobody told it.</summary>
    EndMs: UInt64;
    /// <summary>Its process id.</summary>
    Pid: Cardinal;
    /// <summary>Its main thread.</summary>
    MainThread: Cardinal;
    /// <summary>The writing end of its standard input, for a step; closed when the step has told the program to end. 0 in HoldIn.</summary>
    Input: THandle;
    /// <summary>Threads of its own code that have started so far, the main thread not counted.</summary>
    Seen: Integer;
    /// <summary>One line for a message.</summary>
    /// <returns>All fields.</returns>
    function Text: string;
  end;

  /// <summary>Works the program while it runs, some times a second.</summary>
  /// <param name="ARun">What is known so far.</param>
  /// <returns>True once it has told the program to end; it is not called again then, and the standard input of the program is closed.</returns>
  /// <remarks>It must not send a message or wait for the program in another way: the program may stand still until this returns.</remarks>
  TDLHeldStep = reference to function(const ARun: TDLHeldRun): Boolean;

/// <summary>Runs a program with its AWanted-th thread held.</summary>
/// <param name="AExe">The program, Win64.</param>
/// <param name="AArgs">Its arguments, quoted.</param>
/// <param name="AFolder">Its folder; its output goes to held.txt there. Its standard input is a pipe that stays open and empty.</param>
/// <param name="AWanted">Number of the thread from 1; 0 = none.</param>
/// <param name="AStep">For a program that does not end by itself.</param>
/// <param name="AAtItsEnd">True: the thread is held at its last step (kernel32 ExitThread), when it has done its work, not before its first.</param>
/// <returns>How it ended.</returns>
/// <exception cref="EOSError">It could not be started.</exception>
function RunHeld(const AExe, AArgs, AFolder: string; AWanted: Integer; const AStep: TDLHeldStep = nil; AAtItsEnd: Boolean = False): TDLHeldRun;

/// <summary>The same for a program that runs already: holds the first thread that starts when APick says so.</summary>
/// <param name="APid">Process id.</param>
/// <param name="APick">Asked for each new thread of its own code while the program stands still; same rule as for TDLHeldStep. nil = hold none.</param>
/// <param name="AStep">Works the program and tells it to end.</param>
/// <returns>How it ended.</returns>
/// <exception cref="EOSError">It cannot be debugged.</exception>
function HoldIn(APid: Cardinal; const APick: TFunc<Boolean>; const AStep: TDLHeldStep): TDLHeldRun;

/// <summary>Runs a program without a debugger, so with the timing it has at a user.</summary>
/// <param name="AExe">The program.</param>
/// <param name="AArgs">Its arguments, quoted.</param>
/// <param name="AFolder">Its folder; its output goes to held.txt there.</param>
/// <param name="AStep">For a program that does not end by itself. Seen stays 0.</param>
/// <returns>How it ended.</returns>
/// <exception cref="EOSError">It could not be started.</exception>
function RunFree(const AExe, AArgs, AFolder: string; const AStep: TDLHeldStep = nil): TDLHeldRun;

implementation

uses
  DLT.GuiStop,
  DLT.Process;

const
  WORK_MS     = 300000; { the longest time until the program is told to end, on a full machine }
  END_MS      = 60000;  { and from there to its end }
  CRASH_MS    = 3000;
  SLICE_MS    = 50;
  INT3        = $CC;
  THREAD_NAME = $406D1388; { the exception that names a thread for a debugger }

type
  TDbgRun = record
    Process: THandle;
    Main   : THandle;
    Base   : NativeUInt;
    Size   : Cardinal;
    Stop   : Pointer;      { kernel32 ExitProcess }
    Wanted : Integer;
    Pick   : TFunc<Boolean>;
    AtItsEnd: Boolean;     { stop the thread at its last step, not before its first }
    HeldId : Cardinal;
    Held   : THandle;
    HeldAt : UInt64;
    Out    : TDLHeldRun;
  end;

function TDLHeldRun.Text: string;
begin
  Result:= Format('held=%s left alone=%s crashed=%s released=%s hung=%s threads=%d exit=0x%x %d ms, end %d ms', [BoolToStr(Held, True), BoolToStr(LeftAlone, True),
    BoolToStr(Crashed, True), BoolToStr(Released, True), BoolToStr(Hung, True), Seen, ExitCode, Ms, EndMs]);
end;

function SizeOfImage(AProcess: THandle; ABase: NativeUInt): Cardinal;
var
  Dos: TImageDosHeader;
  Nt : TImageNtHeaders;
  Got: SIZE_T;
begin
  Win32Check(ReadProcessMemory(AProcess, Pointer(ABase), @Dos, SizeOf(Dos), Got));
  Win32Check(ReadProcessMemory(AProcess, Pointer(ABase + NativeUInt(Dos._lfanew)), @Nt, SizeOf(Nt), Got));
  Result:= Nt.OptionalHeader.SizeOfImage;
end;

{ The thread stops when it comes to AAt (nil = no longer). A debug register of its own: no other thread takes part and no code is changed. }
procedure StopAt(AThread: THandle; AAt: Pointer);
const
  ENABLE_FIRST = 1; { of the debug register that switches them on: the first, for execution }
begin
  var State: TContext:= Default(TContext);
  State.ContextFlags:= CONTEXT_DEBUG_REGISTERS;
  Win32Check(GetThreadContext(AThread, State));
  State.Dr0:= NativeUInt(AAt);
  State.Dr6:= 0;
  State.Dr7:= if AAt = nil then 0 else ENABLE_FIRST;
  Win32Check(SetThreadContext(AThread, State));
end;

procedure HoldNow(var ARun: TDbgRun);
begin
  ARun.Out.Held:= SuspendThread(ARun.Held) <> Cardinal(-1);
  ARun.HeldAt:= GetTickCount64;
end;

procedure ThreadCame(var ARun: TDbgRun; const AEvent: TDebugEvent);
begin
  var Start: NativeUInt:= NativeUInt(AEvent.CreateThread.lpStartAddress);
  if (Start < ARun.Base) or (Start >= ARun.Base + ARun.Size) then Exit;
  Inc(ARun.Out.Seen);
  if ARun.Held <> 0 then Exit;
  if Assigned(ARun.Pick) then
  begin
    if not ARun.Pick() then Exit;
  end
  else if ARun.Out.Seen <> ARun.Wanted then Exit;
  ARun.HeldId:= AEvent.dwThreadId;
  Win32Check(DuplicateHandle(GetCurrentProcess, AEvent.CreateThread.hThread, GetCurrentProcess, @ARun.Held, 0, False, DUPLICATE_SAME_ACCESS));
  if ARun.AtItsEnd then StopAt(ARun.Held, GetProcAddress(GetModuleHandle(kernel32), 'ExitThread')) { a routine of ntdll: at the same address in every process }
  else HoldNow(ARun);
end;

{ One debug event; the answer is the continue status. }
function Handle(var ARun: TDbgRun; const AEvent: TDebugEvent): Cardinal;
const
  AV = Cardinal($C0000005);
begin
  Result:= DBG_CONTINUE;
  case AEvent.dwDebugEventCode of
    CREATE_PROCESS_DEBUG_EVENT:
      begin
        ARun.Base:= NativeUInt(AEvent.CreateProcessInfo.lpBaseOfImage);
        ARun.Size:= SizeOfImage(ARun.Process, ARun.Base);
        ARun.Out.MainThread:= AEvent.dwThreadId;
        Win32Check(DuplicateHandle(GetCurrentProcess, AEvent.CreateProcessInfo.hThread, GetCurrentProcess, @ARun.Main, 0, False, DUPLICATE_SAME_ACCESS));
        if AEvent.CreateProcessInfo.hFile <> 0 then CloseHandle(AEvent.CreateProcessInfo.hFile);
      end;
    LOAD_DLL_DEBUG_EVENT:
      if AEvent.LoadDll.hFile <> 0 then CloseHandle(AEvent.LoadDll.hFile);
    CREATE_THREAD_DEBUG_EVENT:
      ThreadCame(ARun, AEvent);
    EXCEPTION_DEBUG_EVENT:
      begin
        var What: TExceptionRecord:= AEvent.Exception.ExceptionRecord;
        if ARun.AtItsEnd and (What.ExceptionCode = Cardinal(EXCEPTION_SINGLE_STEP)) and (AEvent.dwThreadId = ARun.HeldId) then
        begin
          StopAt(ARun.Held, nil);
          HoldNow(ARun);
        end
        else if What.ExceptionCode = Cardinal(EXCEPTION_BREAKPOINT) then
        begin
          if What.ExceptionAddress <> ARun.Stop then
          begin
            { the first one is of Windows: all DLLs of the start are there }
            var Code: Byte:= INT3;
            var Done: SIZE_T;
            Win32Check(WriteProcessMemory(ARun.Process, ARun.Stop, @Code, 1, Done));
            FlushInstructionCache(ARun.Process, ARun.Stop, 1);
            Exit;
          end;
          SuspendThread(ARun.Main); { the program is over; it stays at this point. The first argument is its exit code. }
          var State: TContext:= Default(TContext);
          State.ContextFlags:= CONTEXT_INTEGER;
          Win32Check(GetThreadContext(ARun.Main, State));
          ARun.Out.ExitCode:= Cardinal(State.Rcx);
          ARun.Out.LeftAlone:= ARun.Out.Held and not ARun.Out.Released and (WaitForSingleObject(ARun.Held, 0) <> WAIT_OBJECT_0);
          if ARun.Out.LeftAlone then ResumeThread(ARun.Held);
          ARun.Stop:= nil;
        end
        else if What.ExceptionCode <> THREAD_NAME then
        begin
          if (ARun.Stop = nil) and (AEvent.dwThreadId = ARun.HeldId) and (What.ExceptionCode = AV) then ARun.Out.Crashed:= True;
          Result:= DBG_EXCEPTION_NOT_HANDLED;
        end;
      end;
    EXIT_PROCESS_DEBUG_EVENT:
      if ARun.Stop <> nil then ARun.Out.ExitCode:= AEvent.ExitProcess.dwExitCode;
  end;
end;

procedure CloseInput(var ARun: TDLHeldRun);
begin
  if ARun.Input <> 0 then CloseHandle(ARun.Input);
  ARun.Input:= 0;
end;

{ The debug loop; Process and Out.Pid are set. Ends the program at the limit. }
procedure Loop(var ARun: TDbgRun; const AStep: TDLHeldStep);
var
  Event: TDebugEvent;
begin
  ARun.Stop:= GetProcAddress(GetModuleHandle(kernel32), 'ExitProcess');
  var Start: UInt64:= GetTickCount64;
  var Told : UInt64:= 0;
  var Last : UInt64:= Start + (if Assigned(AStep) then WORK_MS else END_MS);
  var Over : Boolean:= False;
  while not Over and (GetTickCount64 < Last) do
  begin
    if WaitForDebugEvent(Event, SLICE_MS) then
    begin
      var Before: Boolean:= ARun.Stop = nil;
      var Answer: Cardinal:= Handle(ARun, Event);
      if not Before and (ARun.Stop = nil) then Last:= GetTickCount64 + (if ARun.Out.LeftAlone then CRASH_MS else 0);
      Over:= (Event.dwDebugEventCode = EXIT_PROCESS_DEBUG_EVENT) or ARun.Out.Crashed;
      ContinueDebugEvent(Event.dwProcessId, Event.dwThreadId, Answer);
    end
    else if Assigned(AStep) and (Told = 0) and AStep(ARun.Out) then
    begin
      Told:= GetTickCount64;
      Last:= Told + END_MS;
      CloseInput(ARun.Out);
    end;
    var Since: UInt64:= if Told > ARun.HeldAt then Told else ARun.HeldAt;
    var Waits: Boolean:= ARun.Out.Held and not ARun.Out.Released and (ARun.Stop <> nil);
    var Ending: Boolean:= not Assigned(AStep) or (Told > 0);
    if Waits and Ending and (GetTickCount64 - Since > HELD_RELEASE_MS) then
    begin
      ARun.Out.Released:= True;
      ResumeThread(ARun.Held);
    end;
  end;
  ARun.Out.Hung:= not Over and (ARun.Stop <> nil);
  ARun.Out.Ms:= GetTickCount64 - Start;
  if Told > 0 then ARun.Out.EndMs:= GetTickCount64 - Told;
  TerminateProcess(ARun.Process, 1);
  DebugActiveProcessStop(ARun.Out.Pid);
  if ARun.Held <> 0 then CloseHandle(ARun.Held);
  if ARun.Main <> 0 then CloseHandle(ARun.Main);
end;

{ Starts the program on the desktop of this thread; AInput is the end of its standard input that stays open. }
procedure Start(const AExe, AArgs, AFolder: string; AFlags: Cardinal; out AInfo: TProcessInformation; out AInput: THandle);
var
  Si  : TStartupInfo;
  Sa  : TSecurityAttributes;
  InR : THandle;
  Sink: THandle;
begin
  Sa:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= True;
  Win32Check(CreatePipe(InR, AInput, @Sa, 0));
  SetHandleInformation(AInput, HANDLE_FLAG_INHERIT, 0);
  Sink:= CreateFile(PChar(AFolder + '\held.txt'), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @Sa, CREATE_ALWAYS, 0, 0);
  Si:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdInput:= InR;
  Si.hStdOutput:= Sink;
  Si.hStdError:= Sink;
  var Desktop: string:= TDLGuiStop.ThreadDesktop;
  Si.lpDesktop:= PChar(Desktop);
  var Command: string:= '"' + AExe + '" ' + AArgs;
  UniqueString(Command);
  try
    Win32Check(CreateProcess(PChar(AExe), PChar(Command), nil, nil, True, CREATE_NO_WINDOW or AFlags, nil, PChar(AFolder), Si, AInfo));
  finally
    CloseHandle(InR);
    CloseHandle(Sink);
  end;
  TDLProcess.NoteSpawn;
end;

function RunHeld(const AExe, AArgs, AFolder: string; AWanted: Integer; const AStep: TDLHeldStep; AAtItsEnd: Boolean): TDLHeldRun;
var
  Run : TDbgRun;
  Info: TProcessInformation;
begin
  Run:= Default(TDbgRun);
  Run.Wanted:= AWanted;
  Run.AtItsEnd:= AAtItsEnd;
  Start(AExe, AArgs, AFolder, DEBUG_ONLY_THIS_PROCESS, Info, Run.Out.Input);
  Run.Process:= Info.hProcess;
  Run.Out.Pid:= Info.dwProcessId;
  try
    Loop(Run, AStep);
  finally
    CloseInput(Run.Out);
    CloseHandle(Info.hThread);
    CloseHandle(Info.hProcess);
  end;
  Result:= Run.Out;
end;

function HoldIn(APid: Cardinal; const APick: TFunc<Boolean>; const AStep: TDLHeldStep): TDLHeldRun;
var
  Run: TDbgRun;
begin
  Run:= Default(TDbgRun);
  Run.Pick:= APick;
  Run.Out.Pid:= APid;
  Run.Process:= OpenProcess(PROCESS_ALL_ACCESS, False, APid);
  Win32Check(Run.Process <> 0);
  try
    Win32Check(DebugActiveProcess(APid));
    Loop(Run, AStep);
  finally
    CloseHandle(Run.Process);
  end;
  Result:= Run.Out;
end;

function RunFree(const AExe, AArgs, AFolder: string; const AStep: TDLHeldStep): TDLHeldRun;
var
  Info: TProcessInformation;
begin
  Result:= Default(TDLHeldRun);
  Start(AExe, AArgs, AFolder, 0, Info, Result.Input);
  Result.Pid:= Info.dwProcessId;
  Result.MainThread:= Info.dwThreadId;
  try
    var Began: UInt64:= GetTickCount64;
    var Told : UInt64:= 0;
    var Last : UInt64:= Began + (if Assigned(AStep) then WORK_MS else END_MS);
    while (WaitForSingleObject(Info.hProcess, SLICE_MS) = WAIT_TIMEOUT) and (GetTickCount64 < Last) do
      if Assigned(AStep) and (Told = 0) and AStep(Result) then
      begin
        Told:= GetTickCount64;
        Last:= Told + END_MS;
        CloseInput(Result);
      end;
    Result.Ms:= GetTickCount64 - Began;
    if Told > 0 then Result.EndMs:= GetTickCount64 - Told;
    Result.Hung:= WaitForSingleObject(Info.hProcess, 0) = WAIT_TIMEOUT;
    if Result.Hung then TerminateProcess(Info.hProcess, 1)
    else GetExitCodeProcess(Info.hProcess, Result.ExitCode);
  finally
    CloseInput(Result);
    CloseHandle(Info.hThread);
    CloseHandle(Info.hProcess);
  end;
end;

end.
