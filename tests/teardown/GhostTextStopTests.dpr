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
  Prints PASS/FAIL lines and 'RESULT pass=N fail=M'; exit code = fail count. }

{$APPTYPE CONSOLE}

uses
    Winapi.Windows
  , System.Classes
  , System.SysUtils
  , DRagLint.Core.ThreadJoin in '..\..\src\core\DRagLint.Core.ThreadJoin.pas'
  , DRagLint.Core.GhostText in '..\..\src\core\DRagLint.Core.GhostText.pas'
  ;

const
  PORT_BASE      = 28700;
  PORT_SPREAD    = 200;
  STOP_BUDGET_MS = 1500;
  CHILD_CMD      = 'cmd.exe /c ping -n 8 127.0.0.1 >nul';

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
  Lines  : TStringList;
  Srv    : TGhostTextServer;
  Again  : TGhostTextServer;
  Child  : TProcessInformation;
  Port   : Integer;
  T0     : UInt64;
  Elapsed: UInt64;
begin
  Lines:= TStringList.Create;
  try
    GGhostTextTrace:= procedure(const AMsg: string) begin Lines.Add(AMsg); end;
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
  finally
    GGhostTextTrace:= nil;
    Lines.Free;
  end;
  Writeln(Format('RESULT pass=%d fail=%d', [Passed, Failed]));
  ExitCode:= Failed;
end.
