unit DLT.V250lspstderr25.Inherit;

/// <summary>A child gets its own three handles only (CreateProcessOwnHandles). With every inheritable handle it would hold the pipe of a
/// command that runs beside it, and the reader of that command would wait for ever.</summary>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework;

type
  /// <summary>Children that live on while another command runs.</summary>
  [TestFixture]
  [Category('v250lspstderr25')]
  TDLV250OwnHandlesTest = class
  strict private
    FReadEnd: THandle;
    FWriteEnd: THandle;
    { closes our write end and tells whether the pipe has ended }
    function ForeignPipeEnds: Boolean;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>The helper: the foreign pipe ends while the child lives. Control: with plain CreateProcess it does not.</summary>
    [Test]
    [TestCase('plain', 'True')]
    [TestCase('own', 'False')]
    procedure Helper_ForeignPipe(pPlain: Boolean);
    /// <summary>One handle twice, one missing: Windows refuses such a list as it is; the output must still come.</summary>
    [Test] procedure Helper_SameHandleTwiceAndNone;
    /// <summary>A program that is not there: False, and the error of CreateProcess.</summary>
    [Test] procedure Helper_ErrorIsKept;
    /// <summary>The language server of the plugin and of DL Console.</summary>
    [Test] procedure LspClient_ForeignPipe;
    /// <summary>A command of the job queue that runs for seconds.</summary>
    [Test] procedure ProcRun_ForeignPipe;
    /// <summary>The starts that live long or run beside others stay on the helper.</summary>
    [Test] procedure Sources_UseTheHelper;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.JobObject,
  DragLint.Plugin.LspClient,
  DragLint.Plugin.ProcRun,
  DLT.Paths;

const
  STUB_ENV = 'DLT_V250_LSPSTUB';
  WAITING = 'cmd.exe /d /c set /p X=';
  START_MS = 1500;
  END_MS = 20000;

procedure NewPipe(out pReadEnd, pWriteEnd: THandle);
begin
  var Security:= Default(TSecurityAttributes);
  Security.nLength:= SizeOf(Security);
  Security.bInheritHandle:= True;
  Win32Check(CreatePipe(pReadEnd, pWriteEnd, @Security, 0));
end;

procedure TDLV250OwnHandlesTest.Setup;
begin
  NewPipe(FReadEnd, FWriteEnd);
end;

procedure TDLV250OwnHandlesTest.TearDown;
begin
  if FWriteEnd <> 0 then
    CloseHandle(FWriteEnd);
  CloseHandle(FReadEnd);
end;

function TDLV250OwnHandlesTest.ForeignPipeEnds: Boolean;
begin
  CloseHandle(FWriteEnd);
  FWriteEnd:= 0;
  Result:= not PeekNamedPipe(FReadEnd, nil, 0, nil, nil, nil) and (GetLastError = ERROR_BROKEN_PIPE);
end;

procedure TDLV250OwnHandlesTest.Helper_ForeignPipe(pPlain: Boolean);
var
  InRead, InWrite: THandle;
  Process: TProcessInformation;
begin
  NewPipe(InRead, InWrite);
  SetHandleInformation(InWrite, HANDLE_FLAG_INHERIT, 0);
  var Startup:= Default(TStartupInfo);
  Startup.cb:= SizeOf(Startup);
  Startup.dwFlags:= STARTF_USESTDHANDLES;
  Startup.hStdInput:= InRead;
  var Command: string:= WAITING;
  UniqueString(Command);
  Win32Check(if pPlain then CreateProcess(nil, PChar(Command), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Startup, Process)  // dl:ok unsafe-shellexecute@a0d3 -- REVIEWED 2026-12-25 CALLVIEW28: the command line is the constant WAITING; the plain start is the positive control
    else CreateProcessOwnHandles(nil, PChar(Command), CREATE_NO_WINDOW, Startup, Process));
  try
    CloseHandle(InRead);
    Assert.AreEqual(not pPlain, ForeignPipeEnds);
    Assert.AreEqual<DWORD>(WAIT_TIMEOUT, WaitForSingleObject(Process.hProcess, 0), 'control: the child lives and waits for its input');
  finally
    CloseHandle(InWrite); { ends the child }
    WaitForSingleObject(Process.hProcess, END_MS);
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;

procedure TDLV250OwnHandlesTest.Helper_SameHandleTwiceAndNone;
var
  OutRead, OutWrite: THandle;
  Process: TProcessInformation;
  Buffer: array[0..255] of AnsiChar;
  Got: DWORD;
begin
  NewPipe(OutRead, OutWrite);
  try
    var Startup:= Default(TStartupInfo);
    Startup.cb:= SizeOf(Startup);
    Startup.dwFlags:= STARTF_USESTDHANDLES;
    Startup.hStdInput:= INVALID_HANDLE_VALUE;
    Startup.hStdOutput:= OutWrite;
    Startup.hStdError:= OutWrite;
    var Command: string:= 'cmd.exe /d /c echo one& echo two>&2';
    UniqueString(Command);
    Win32Check(CreateProcessOwnHandles(nil, PChar(Command), CREATE_NO_WINDOW, Startup, Process));
    CloseHandle(OutWrite);
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
    var Text: string:= '';
    while ReadFile(OutRead, Buffer, SizeOf(Buffer), Got, nil) and (Got > 0) do
      Text:= Text + string(Copy(AnsiString(Buffer), 1, Got));  // dl:ok concat-in-loop@264c -- REVIEWED 2026-12-25 CALLVIEW28: two short words of an echo, read in one or two pieces
    Assert.Contains(Text, 'one');
    Assert.Contains(Text, 'two');
  finally
    CloseHandle(OutRead);
  end;
end;

procedure TDLV250OwnHandlesTest.Helper_ErrorIsKept;
var
  Process: TProcessInformation;
begin
  var Startup:= Default(TStartupInfo);
  Startup.cb:= SizeOf(Startup);
  Startup.dwFlags:= STARTF_USESTDHANDLES;
  Startup.hStdOutput:= FWriteEnd;
  var Command: string:= 'c:\no-such-folder\nobody.exe';
  UniqueString(Command);
  var IsStarted:= CreateProcessOwnHandles(nil, PChar(Command), CREATE_NO_WINDOW, Startup, Process);
  var Error:= GetLastError;
  Assert.IsFalse(IsStarted);
  Assert.IsTrue(Error in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND], SysErrorMessage(Error));
end;

procedure TDLV250OwnHandlesTest.LspClient_ForeignPipe;
begin
  SetEnvironmentVariable(STUB_ENV, 'quiet');
  var Client:= TDragLintLspClient.Create;
  try
    Assert.IsTrue(Client.Start(ParamStr(0)), Client.LastError);
    Assert.IsTrue(ForeignPipeEnds, 'the server holds no foreign pipe');
    Assert.IsTrue(Client.IsAlive, 'control: the server runs');
    Client.Stop;
  finally
    Client.Free;
    SetEnvironmentVariable(STUB_ENV, nil);
  end;
end;

procedure TDLV250OwnHandlesTest.ProcRun_ForeignPipe;
begin
  var Output: string:= '';
  var Runner:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-25 CALLVIEW28: TThread keeps it in FatalException, which the test checks after WaitFor
    begin
      RunCaptureStdout('ping.exe -n 6 127.0.0.1', Output, END_MS);
    end);
  Runner.FreeOnTerminate:= False;
  try
    Runner.Start;
    Sleep(START_MS);
    var IsRunning:= not Runner.Finished;
    Assert.IsTrue(ForeignPipeEnds, 'the command holds no foreign pipe');
    Assert.IsTrue(IsRunning, 'control: the command ran at that moment');
    Runner.WaitFor;
    Assert.IsNull(Runner.FatalException, 'the thread ended without an exception');
    Assert.Contains(Output, '127.0.0.1', 'control: its own output came');
  finally
    Runner.Free;
  end;
end;

procedure TDLV250OwnHandlesTest.Sources_UseTheHelper;
const
  FILES: array[0..10] of string = ('delphi-plugin\DragLint.Plugin.LspClient.Transport', 'delphi-plugin\DragLint.Plugin.ProcRun',
    'delphi-plugin\DragLint.Plugin.AiDescribeIde', 'tools\dl-console\DRagLint.Console.Rpc', 'lsp\DRagLint.LSP.Proxy',
    'lsp\DRagLint.LSP.Proxy.Merge', 'lsp\DRagLint.LSP.Server', 'lsp\DRagLint.LSP.VerifyClient',
    'sql\DRagLint.PipeMod.Client', 'tools\convrules-editor\ConvRules.Engine', 'cli\DRagLint.CLI.LibraryFresh');
begin
  var PlainStart: TRegEx:= TRegEx.Create('CreateProcessW?\([^;]*?nil, nil, True,');
  for var Name in FILES do
  begin
    var Source:= TFile.ReadAllText(TDLPaths.Repo('src\' + Name + '.pas'));
    Assert.IsTrue(Source.Contains('CreateProcessOwnHandles('), Name);
    Assert.IsFalse(PlainStart.IsMatch(Source), Name + ' starts a process with every handle');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OwnHandlesTest);

end.
