unit DLT.V315lspend.Ends;

/// <summary>2.15 LSPEND315: no thread of the engine is left alone when the RTL frees its memory.</summary>
/// <remarks>Category v315lspend. The engine runs under this test as its debugger. The n-th thread that starts in the engine's own code is stopped
/// before its first step and let go when the main thread is about to leave the process (kernel32 ExitProcess), which is after the end of the RTL.
/// A program that comes to that point with the thread still held is red: the thread takes its first step in freed memory. A repaired one has waited
/// in vain and ends itself without the end of the RTL. A thread somebody waits for without a limit is let go after RELEASE_MS.
/// The other way round the thread is stopped at its last step (kernel32 ExitThread): it has done its work and said so, but still runs.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>How a run with one held thread ended.</summary>
  TDLHeldRun = record
    /// <summary>A thread with that number was started.</summary>
    Held: Boolean;
    /// <summary>So many threads were started in the engine's own code.</summary>
    Started: Integer;
    /// <summary>The main thread came to the end of the process while it was held.</summary>
    LeftAlone: Boolean;
    /// <summary>The held thread broke down when it was let go there.</summary>
    Crashed: Boolean;
    /// <summary>It was let go because the program waited for it longer than RELEASE_MS.</summary>
    Released: Boolean;
    /// <summary>Exit code of the program.</summary>
    ExitCode: Cardinal;
    /// <summary>From the start to the end.</summary>
    Ms: UInt64;
    /// <summary>One line for a message.</summary>
    /// <returns>All fields.</returns>
    function Text: string;
  end;

  /// <summary>Held threads at the end of the engine.</summary>
  [TestFixture]
  [Category('v315lspend')]
  TDLTV315lspendEndsTest = class
  strict private
    FFx: TC4Fx;
    procedure HoldEach(const AArgs: string; AMin: Integer; AAtItsEnd: Boolean = False);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The two byte pumps of `lsp --proxy`: the server ends at once, the client keeps its end open.</summary>
    [Test] procedure Proxy_Pumps;
    /// <summary>All threads of a session with merged findings and the full check, each stopped before its first step.</summary>
    [Test] procedure Proxy_LanesAtTheirStart;
    /// <summary>All threads of the same session, each stopped at its last step: a thread that says it has ended is waited for all the
    /// same.</summary>
    [Test] procedure Proxy_LanesAtTheirEnd;
    /// <summary>A server that keeps running after the client has closed the session is ended after a limit, and the proxy ends with 0.</summary>
    [Test] procedure Proxy_ServerThatStays;
    /// <summary>The listeners of the control channel and of the heartbeat of a verb.</summary>
    [Test] procedure Control_Listeners;
    /// <summary>The reader of a data module that stands in a read nobody can call off.</summary>
    [Test] procedure Module_Reader;

  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Companions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs4.Common,
  DLT.T4e7.Common;

const
  RELEASE_MS = 20000;
  END_MS     = 60000;
  CRASH_MS   = 3000;
  SLICE_MS   = 100;
  INT3       = $CC;
  MOST       = 12;    { more threads than any of these verbs starts }
  THREAD_NAME = $406D1388; { the exception that names a thread for a debugger }

type
  TDbgRun = record
    Pi     : TProcessInformation;
    Base   : NativeUInt;
    Size   : Cardinal;
    Stop   : Pointer;      { kernel32 ExitProcess }
    Wanted : Integer;
    Seen   : Integer;
    AtItsEnd: Boolean;     { stop the thread at its last step, not before its first }
    Leave  : Pointer;      { kernel32 ExitThread }
    HeldId : Cardinal;
    Held   : THandle;
    Out    : TDLHeldRun;
  end;

function TDLHeldRun.Text: string;
begin
  Result:= Format('held=%s left alone=%s crashed=%s released=%s exit=0x%x %d ms', [BoolToStr(Held, True), BoolToStr(LeftAlone, True), BoolToStr(Crashed, True),
    BoolToStr(Released, True), ExitCode, Ms]);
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
        ARun.Size:= SizeOfImage(ARun.Pi.hProcess, ARun.Base);
        if AEvent.CreateProcessInfo.hFile <> 0 then CloseHandle(AEvent.CreateProcessInfo.hFile);
      end;
    LOAD_DLL_DEBUG_EVENT:
      if AEvent.LoadDll.hFile <> 0 then CloseHandle(AEvent.LoadDll.hFile);
    CREATE_THREAD_DEBUG_EVENT:
      begin
        var Start: NativeUInt:= NativeUInt(AEvent.CreateThread.lpStartAddress);
        if (Start < ARun.Base) or (Start >= ARun.Base + ARun.Size) then Exit;
        Inc(ARun.Seen);
        ARun.Out.Started:= ARun.Seen;
        if ARun.Seen <> ARun.Wanted then Exit;
        ARun.HeldId:= AEvent.dwThreadId;
        Win32Check(DuplicateHandle(GetCurrentProcess, AEvent.CreateThread.hThread, GetCurrentProcess, @ARun.Held, 0, False, DUPLICATE_SAME_ACCESS));
        if ARun.AtItsEnd then StopAt(ARun.Held, ARun.Leave) else ARun.Out.Held:= SuspendThread(ARun.Held) <> Cardinal(-1);
      end;
    EXCEPTION_DEBUG_EVENT:
      begin
        var What: TExceptionRecord:= AEvent.Exception.ExceptionRecord;
        if ARun.AtItsEnd and (What.ExceptionCode = Cardinal(EXCEPTION_SINGLE_STEP)) and (AEvent.dwThreadId = ARun.HeldId) then
        begin
          StopAt(ARun.Held, nil);
          ARun.Out.Held:= SuspendThread(ARun.Held) <> Cardinal(-1);
        end
        else if What.ExceptionCode = Cardinal(EXCEPTION_BREAKPOINT) then
        begin
          if What.ExceptionAddress <> ARun.Stop then
          begin
            { the first one is of Windows: all DLLs of the start are there }
            var Code: Byte:= INT3;
            var Done: SIZE_T;
            Win32Check(WriteProcessMemory(ARun.Pi.hProcess, ARun.Stop, @Code, 1, Done));
            FlushInstructionCache(ARun.Pi.hProcess, ARun.Stop, 1);
            Exit;
          end;
          SuspendThread(ARun.Pi.hThread); { the program is over; it stays at this point. The first argument is its exit code. }
          var State: TContext:= Default(TContext);
          State.ContextFlags:= CONTEXT_INTEGER;
          Win32Check(GetThreadContext(ARun.Pi.hThread, State));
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

{ Runs AExe with its AWanted-th thread held. Its standard input is a pipe that stays open and empty. }
function RunHeld(const AExe, AArgs, AFolder: string; AWanted: Integer; AAtItsEnd: Boolean): TDLHeldRun;
var
  Run  : TDbgRun;
  Si   : TStartupInfo;
  Sa   : TSecurityAttributes;
  InR  : THandle;
  InW  : THandle;
  Sink : THandle;
  Event: TDebugEvent;
begin
  Run:= Default(TDbgRun);
  Run.Wanted:= AWanted;
  Run.Stop:= GetProcAddress(GetModuleHandle(kernel32), 'ExitProcess');
  Run.AtItsEnd:= AAtItsEnd;
  Run.Leave:= GetProcAddress(GetModuleHandle(kernel32), 'ExitThread'); { a routine of ntdll: at the same address in every process }
  Sa:= Default(TSecurityAttributes);
  Sa.nLength:= SizeOf(Sa);
  Sa.bInheritHandle:= True;
  Win32Check(CreatePipe(InR, InW, @Sa, 0));
  SetHandleInformation(InW, HANDLE_FLAG_INHERIT, 0);
  Sink:= CreateFile(PChar(AFolder + '\held.txt'), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, CREATE_ALWAYS, 0, 0);
  Si:= Default(TStartupInfo);
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdInput:= InR;
  Si.hStdOutput:= Sink;
  Si.hStdError:= Sink;
  var Command: string:= '"' + AExe + '" ' + AArgs;
  UniqueString(Command);
  var Start: UInt64:= GetTickCount64;
  Win32Check(CreateProcess(PChar(AExe), PChar(Command), nil, nil, True, CREATE_NO_WINDOW or DEBUG_ONLY_THIS_PROCESS, nil, PChar(AFolder), Si, Run.Pi));
  CloseHandle(InR);
  try
    var Last: UInt64:= Start + END_MS;
    var Over: Boolean:= False;
    while not Over and (GetTickCount64 < Last) do
    begin
      if WaitForDebugEvent(Event, SLICE_MS) then
      begin
        var Before: Boolean:= Run.Stop = nil;
        var Answer: Cardinal:= Handle(Run, Event);
        if not Before and (Run.Stop = nil) then Last:= GetTickCount64 + (if Run.Out.LeftAlone then CRASH_MS else 0);
        Over:= (Event.dwDebugEventCode = EXIT_PROCESS_DEBUG_EVENT) or Run.Out.Crashed;
        ContinueDebugEvent(Event.dwProcessId, Event.dwThreadId, Answer);
      end;
      if Run.Out.Held and not Run.Out.Released and (Run.Stop <> nil) and (GetTickCount64 - Start > RELEASE_MS) then
      begin
        Run.Out.Released:= True;
        ResumeThread(Run.Held);
      end;
    end;
    Run.Out.Ms:= GetTickCount64 - Start;
  finally
    TerminateProcess(Run.Pi.hProcess, 1);
    DebugActiveProcessStop(Run.Pi.dwProcessId);
    if Run.Held <> 0 then CloseHandle(Run.Held);
    CloseHandle(InW);
    CloseHandle(Sink);
    CloseHandle(Run.Pi.hThread);
    CloseHandle(Run.Pi.hProcess);
  end;
  Result:= Run.Out;
end;

procedure TDLTV315lspendEndsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v315lspends');
  FFx.Put('uEnd.pas', 'unit uEnd;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
end;

procedure TDLTV315lspendEndsTest.TearDownFixture;
begin
  FFx.Free;
end;

{ Holds one thread after the other, each in a run of its own; AMin = so many there are at least. }
procedure TDLTV315lspendEndsTest.HoldEach(const AArgs: string; AMin: Integer; AAtItsEnd: Boolean);
begin
  if TDLCompanions.EngineIs32Bit then Assert.Pass('SKIP: this debugger stops a 64-bit engine only, kernel32 of a 32-bit process is at another address');
  var Red: TArray<string>:= nil;
  var All: TArray<string>:= nil;
  var Count: Integer:= 0;
  var Free_: TDLHeldRun:= RunHeld(TT3.Exe, AArgs, FFx.Work, 0, AAtItsEnd);
  Assert.IsTrue((Free_.Ms < RELEASE_MS) and not Free_.LeftAlone, 'without a held thread: ' + Free_.Text);
  for var N: Integer:= 1 to MOST do
  begin
    var Run: TDLHeldRun:= RunHeld(TT3.Exe, AArgs, FFx.Work, N, AAtItsEnd);
    All:= All + [Format('%d: %s', [N, Run.Text])];
    if Run.Started < N then Break;
    if not Run.Held then Continue; { one that never leaves by itself: it blocks until the process is gone }
    Inc(Count);
    if Run.LeftAlone or Run.Crashed or (Run.ExitCode <> Free_.ExitCode) then Red:= Red + [All[High(All)]];
  end;
  Assert.IsTrue(Count >= AMin, 'the test held too few threads: ' + string.Join(#13#10, All));
  Assert.AreEqual('', string.Join(#13#10, Red), 'left alone at the end, or another exit code than ' + IntToStr(Free_.ExitCode) + ': ' + string.Join(#13#10, All));
end;

procedure TDLTV315lspendEndsTest.Proxy_Pumps;
begin
  HoldEach('lsp --proxy --delphi-lsp "' + TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe') + '"', 2);
end;

{ heartbeat, control channel, full check, merge lane, both pumps, stand-down watcher }
function MergedSession: string;
begin
  Result:= 'lsp --proxy --merge-diagnostics --full-rules --delphi-lsp "' + TPath.Combine(TDLPaths.ExeDir, 'stub-engine.exe') + '"';
end;

procedure TDLTV315lspendEndsTest.Proxy_LanesAtTheirStart;
begin
  HoldEach(MergedSession, 6);
end;

procedure TDLTV315lspendEndsTest.Proxy_LanesAtTheirEnd;
begin
  HoldEach(MergedSession, 5, True);
end;

procedure TDLTV315lspendEndsTest.Proxy_ServerThatStays;
const
  SHUTDOWN = '{"jsonrpc":"2.0","id":1,"method":"shutdown"}';
  LIMIT_MS = 60000; { the server stays for 120 s, the proxy gives it 30 s }
begin
  var OutDir: string:= FFx.P('stub');
  var Stub: string:= OutDir + '\LspStubServer.exe';
  var Build: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\lspproxy'), 'LspStubServer.dpr', '', OutDir);
  Assert.IsTrue(TFile.Exists(Stub), TT4e7.Tail(Build.StdOut, 6));
  FFx.Put('shutdown.txt', 'Content-Length: ' + IntToStr(Length(SHUTDOWN)) + #13#10#13#10 + SHUTDOWN);
  TS4.SetEnv('DRAGLINT_STUB_LINGER', '1');
  var Run: TDLProcResult;
  try
    Run:= TDLProcess.RunStdIn(TT3.Exe, ['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', Stub], FFx.P('shutdown.txt'), FFx.Work, LIMIT_MS);
  finally
    TS4.SetEnv('DRAGLINT_STUB_LINGER', '');
  end;
  Assert.IsFalse(Run.TimedOut, 'the proxy still waits for its server');
  Assert.Contains(Run.StdErr, 'DelphiLSP did not end within');
  Assert.AreEqual(0, Run.ExitCode, Run.StdErr);
end;

procedure TDLTV315lspendEndsTest.Control_Listeners;
begin
  HoldEach('lint-all --db "' + TT4fDb.Guard(FFx.P('none.sqlite')) + '"', 1);
end;

procedure TDLTV315lspendEndsTest.Module_Reader;
begin
  var OutDir: string:= FFx.P('held');
  var Exe: string:= OutDir + '\HeldReader.exe';
  var Build: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\pipemod'), 'HeldReader.dpr', '', OutDir);
  Assert.IsTrue(TFile.Exists(Exe), TT4e7.Tail(Build.StdOut, 6));
  var Run: TDLProcResult:= TDLProcess.Run(Exe, [], OutDir);
  Assert.AreEqual('', Run.StdOut.Trim, 'the reader was still there when the RTL had ended; exit ' + IntToStr(Run.ExitCode));
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;


initialization
  TDUnitX.RegisterTestFixture(TDLTV315lspendEndsTest);

end.
