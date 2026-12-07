unit DLT.T5cs4.V162GhostStopChild;

/// <summary>tests\teardown\GhostTextStopTests.dpr as a DLTester1.exe child mode (twin of run_v162_shutdown_av.ps1 section C): TGhostTextServer.Stop joins its accept thread within 1.5 s while an inheriting child lives, and an abandoned accept thread outlives Free.</summary>
/// <remarks>Child mode of DLTester1.exe: when the first argument is --t5cs4-ghoststop, this unit's initialization runs the ported
/// GhostTextStopTests.dpr main block in a FRESH process (its assertions depend on process-global state: counters, the module pin, the
/// owned queue, scribbled freed memory), prints its PASS / FAIL lines and 'RESULT pass=N fail=M', and halts with the fail
/// count before DUnitX starts. Never reached in a test run.</remarks>

interface

implementation

uses
  Winapi.Windows,
  Winapi.Winsock2,
  System.Classes,
  System.SysUtils,
  System.SyncObjs,
  DRagLint.Core.ThreadJoin,
  DRagLint.Core.GhostText;

{ ---- GhostTextStopTests.dpr declarations, verbatim ---- }
const
  PORT_BASE      = 28700;
  PORT_SPREAD    = 200;
  STOP_BUDGET_MS = 1500;
  CHILD_CMD      = 'cmd.exe /c ping -n 8 127.0.0.1 >nul';
  ABANDON_GATE_MS = 20000;
  ENTER_BUDGET_MS = 3000;
  EXIT_BUDGET_MS  = 5000;
  EXIT_POLL_MS    = 50;
  SCRIBBLE_BLOCKS = 20000;

var
  Passed: Integer = 0;
  Failed: Integer = 0;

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

function EmptyCompletion(const APrompt, ASuffix: string): string;
begin
  Result:= '';
end;

function SpawnInheritingChild: TProcessInformation;
var
  SI : TStartupInfo;
  Cmd: string;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb:= SizeOf(SI);
  FillChar(Result, SizeOf(Result), 0);
  Cmd:= CHILD_CMD;
  UniqueString(Cmd);
  if not CreateProcess(PChar(GetEnvironmentVariable('ComSpec')), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, SI, Result) then
    RaiseLastOSError;
end;

var
  GGate   : TEvent = nil;
  GEntered: TEvent = nil;
  GLinesCS: TCriticalSection = nil;

{ Blocks inside ServeOne until the test opens the gate, so Stop's join times
  out and the accept thread is abandoned while it still runs. }
function BlockingCompletion(const APrompt, ASuffix: string): string;
begin
  GEntered.SetEvent;
  GGate.WaitFor(ABANDON_GATE_MS);  // dl:ok waitfor-result-ignored@84dd -- REVIEWED 2026-12-07 DTEST5C: the following check reports the outcome; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Result:= '';
end;

{ Opens a loopback connection and sends one complete POST, so the server's
  accept thread enters ServeOne and calls the provider. }
function SendRequest(APort: Integer): TSocket;
var
  Addr: TSockAddrIn;
  Req : RawByteString;
begin
  Result:= socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  FillChar(Addr, SizeOf(Addr), 0);
  Addr.sin_family     := AF_INET;
  Addr.sin_port       := htons(Word(APort));
  Addr.sin_addr.S_addr:= htonl(INADDR_LOOPBACK);
  if connect(Result, TSockAddr(Addr), SizeOf(Addr)) = SOCKET_ERROR then
    RaiseLastOSError;
  Req:= 'POST /api/generate HTTP/1.1'#13#10'Content-Length: 2'#13#10#13#10'{}';
  send(Result, Req[1], Length(Req), 0);
end;

{ Reuses freed small blocks: every block of these sizes is allocated and filled
  with $FF, so a freed server or lock the abandoned thread still reads holds
  garbage pointers. Deliberately leaked (the test process ends next). }
procedure ScribbleFreedBlocks(ASizeA, ASizeB: Integer);
var
  I: Integer;
  P: Pointer;
begin
  for I:= 1 to SCRIBBLE_BLOCKS do
  begin
    GetMem(P, ASizeA);  // dl:ok raw-memory-leak@dbb5 -- REVIEWED 2026-12-07 DTEST5C: deliberate leak that scribbles freed blocks (the child process ends next); ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    FillChar(P^, ASizeA, $FF);  // dl:ok magic-literal@3c8a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    GetMem(P, ASizeB);
    FillChar(P^, ASizeB, $FF);  // dl:ok magic-literal@2d73 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
end;

function TraceHas(ALines: TStringList; const ALine: string): Boolean;
begin
  GLinesCS.Enter;
  try
    Result:= ALines.IndexOf(ALine) >= 0;
  finally
    GLinesCS.Leave;
  end;
end;

{ S1: abandon the accept thread mid-request, free the server, scribble the
  freed memory, release the thread -- it must still finish its loop. }
procedure TestAbandonedThreadOutlivesFree(ALines: TStringList);
var
  Wsa   : TWSAData;
  Srv   : TGhostTextServer;
  Client: TSocket;
  Port  : Integer;
  Before: Integer;
  T0    : UInt64;
begin
  WSAStartup($0202, Wsa);  // dl:ok magic-literal@5131 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  GLinesCS.Enter;
  try ALines.Clear; finally GLinesCS.Leave; end;   { scenario 1's thread said 'exit' already }
  Port:= PORT_BASE + PORT_SPREAD + Random(PORT_SPREAD);
  Srv:= TGhostTextServer.StartWhen(True, Port, BlockingCompletion);
  Check('S1 server listens', Srv <> nil, IntToStr(Port));
  if Srv = nil then Exit;
  Client:= SendRequest(Port);
  Check('S1 provider entered', GEntered.WaitFor(ENTER_BUDGET_MS) = wrSignaled);
  Before:= AbandonedThreadCount;
  Srv.Stop;
  Check('S1 Stop abandoned the busy thread', AbandonedThreadCount = Before + 1, IntToStr(AbandonedThreadCount));
  Srv.Free;
  ScribbleFreedBlocks(TGhostTextServer.InstanceSize, TCriticalSection.InstanceSize);
  GGate.SetEvent;
  T0:= GetTickCount64;
  while (not TraceHas(ALines, 'AcceptLoop: exit')) and (GetTickCount64 - T0 < EXIT_BUDGET_MS) do
    Sleep(EXIT_POLL_MS);
  Check('S1 abandoned thread finished its loop after Free', TraceHas(ALines, 'AcceptLoop: exit'));
  closesocket(Client);
end;

/// <summary>GhostTextStopTests.dpr main block, verbatim.</summary>
procedure RunChild;
var
  Lines  : TStringList;
  Srv    : TGhostTextServer;
  Again  : TGhostTextServer;
  Child  : TProcessInformation;
  Port   : Integer;
  T0     : UInt64;
  Elapsed: UInt64;
begin
  Lines:= TStringList.Create;
  GLinesCS:= TCriticalSection.Create;
  GGate:= TEvent.Create(nil, True, False, '');
  GEntered:= TEvent.Create(nil, True, False, '');
  try
    GGhostTextTrace:= procedure(const AMsg: string)
      begin
        GLinesCS.Enter;
        try Lines.Add(AMsg); finally GLinesCS.Leave; end;
      end;
    Randomize;
    Port:= PORT_BASE + Random(PORT_SPREAD);
    Srv:= TGhostTextServer.StartWhen(True, Port, EmptyCompletion);
    Check('server listens', Srv <> nil, IntToStr(Port));
    if Srv = nil then
    begin
      Writeln(Format('RESULT pass=%d fail=%d', [Passed, Failed]));
      ExitCode:= Failed;
      Exit;
    end;

    Child:= SpawnInheritingChild;
    try
      T0:= GetTickCount64;
      Srv.Stop;
      Elapsed:= GetTickCount64 - T0;
      Check('Stop returns inside the budget', Elapsed < STOP_BUDGET_MS, IntToStr(Elapsed) + ' ms');
      Check('Stop joined the accept thread', Lines.IndexOf('Stop: accept thread joined cleanly') >= 0, Lines.Text);
      Check('Stop abandoned nothing', (not Lines.Text.Contains('TIMEOUT')) and (AbandonedThreadCount = 0), Lines.Text);

      { the child is still alive: a listener it inherited would keep the port }
      Again:= TGhostTextServer.StartWhen(True, Port, EmptyCompletion);
      Check('port is free again while the child lives', Again <> nil);
      Again.Free;
    finally
      TerminateProcess(Child.hProcess, 0);
      WaitForSingleObject(Child.hProcess, STOP_BUDGET_MS);
      CloseHandle(Child.hProcess);
      CloseHandle(Child.hThread);
    end;
    Srv.Free;
    TestAbandonedThreadOutlivesFree(Lines);
  finally
    GGhostTextTrace:= nil;
    Lines.Free;
  end;
  Writeln(Format('RESULT pass=%d fail=%d', [Passed, Failed]));
  ExitCode:= Failed;
end;

initialization
  if (ParamCount >= 1) and (ParamStr(1) = '--t5cs4-ghoststop') then
  begin
    RunChild;
    Halt(ExitCode);  // dl:ok halt-in-library@559a -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
  end;

end.