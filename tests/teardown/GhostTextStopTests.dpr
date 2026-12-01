program GhostTextStopTests;

{ v1.62 SHUTDOWN-AV: TGhostTextServer.Stop must join its accept thread even
  while a child process the IDE spawned is alive.

  THE FIELD CASE. The 08:17 crash log: "[ghosttext] Stop: TIMEOUT -- accept
  thread did not exit within 3000 ms", with a fan-out engine run live at close.
  The listening socket was created inheritable and every plugin child is
  spawned with bInheritHandles = True (its stdout pipe), so the child held a
  second handle to the listener: closesocket in Stop then closed only the
  IDE's handle, accept() stayed blocked, the join timed out and the thread was
  abandoned -- the precondition of the rtl370 unload AV.

  This test spawns such a child (inherit = True) after Start and asserts that
  Stop joins promptly, says so, and frees the port for a new server.
  REVFIX-162A S1: a thread Stop had to ABANDON (provider still running past the
  join budget) must not touch a freed server: Free leaks the server and its
  lock instead, so the thread finishes its loop and says 'AcceptLoop: exit'
  even after the freed memory was reused and scribbled.

  Prints PASS/FAIL lines and 'RESULT pass=N fail=M'; exit code = fail count. }

{$APPTYPE CONSOLE}

uses
    Winapi.Windows
  , Winapi.Winsock2
  , System.Classes
  , System.SysUtils
  , System.SyncObjs
  , DRagLint.Core.ThreadJoin in '..\..\src\core\DRagLint.Core.ThreadJoin.pas'
  , DRagLint.Core.GhostText in '..\..\src\core\DRagLint.Core.GhostText.pas'
  ;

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

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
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
  GGate.WaitFor(ABANDON_GATE_MS);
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
    GetMem(P, ASizeA);
    FillChar(P^, ASizeA, $FF);
    GetMem(P, ASizeB);
    FillChar(P^, ASizeB, $FF);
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
  WSAStartup($0202, Wsa);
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
end.
