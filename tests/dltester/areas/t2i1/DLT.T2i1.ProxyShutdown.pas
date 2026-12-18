unit DLT.T2i1.ProxyShutdown;

/// <summary>Twin of run_v1523_PROXY_shutdown.ps1 (PROXY-AV, 1.52.3): `lsp --proxy` exits 0 after a clean LSP shutdown even when DelphiLSP itself dies at exit. The stub (LspStubServer.dpr, built here with dcc64) echoes stdin and exits 42, the stand-in for DelphiLSP's crash: (a) plain relay with shutdown + exit sent exits 0 and stderr names the child's 0x0000002A; (e) every client frame reaches the child unchanged; (b) the same with --merge-hover exits 0; (c) positive control: no shutdown request relays the stub's 42; (d) negative control: "shutdown" only inside a didOpen text is not a shutdown request (still 42); (f) the real DelphiLSP with no config exits 0 in every one of N rounds (the check is booked as a skip when Studio is not installed).</summary>
/// <remarks>One test case per Check of the runner (8). The stub is compiled once in [SetupFixture] with the runner's own dcc64 line (-CC, output beside the source) from a scratch copy of tests\autotest\fixtures\lspproxy\LspStubServer.dpr. The five stub-env variables the runner clears are cleared for the run and restored in [TearDownFixture]. Checks (a)-(e) run the engine through TT4fRpc.RunText (stdin from a file, stdout and stderr captured, 20 s limit); the real-DelphiLSP rounds need the runner's timing (3 s between didOpen and hover, 1 s before exit), so each round is a private CreateProcess with a stdin pipe the twin writes to. Category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_PROXY_shutdown.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1ProxyShutdownTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSaved: TArray<string>;
    procedure Compile(out pStub: string);
    procedure RealRounds(const pExe: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the stub variables and frees the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure P1ProxyShutdownCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  STUB_VARS: array[0..3] of string = ('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER');
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 TESTCONVBS: the installed RAD Studio rsvars.bat, as the runner and TC4Fx use it; the stub build is a precondition of the twin
  DELPHILSP = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\DelphiLSP.exe';  // dl:ok hardcoded-absolute-path@b8bf -- REVIEWED 2026-12-18 TESTCONVBS: the installed DelphiLSP of Studio 37.0, as in the runner; check (f) is booked as a skip when it is absent
  ENGINE_LIMIT_MS = 20000;
  ROUNDS = 10;
  ROUND_LIMIT_MS = 30000;
  OPEN_SETTLE_MS = 3000;
  EXIT_SETTLE_MS = 1000;
  STUB_EXIT = 42;
  KILLED_CODE = -999;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  U_TEXT = 'unit U;\r\ninterface\r\nprocedure P;\r\nimplementation\r\nprocedure P;\r\nbegin\r\nend;\r\nend.\r\n';

function Frame(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(pId, pMethod, pParams));
end;

function Mt(const pText, pRe: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRe, [roIgnoreCase]);
end;

procedure WriteText(pHandle: THandle; const pText: string);
begin
  var B: TBytes:= TEncoding.UTF8.GetBytes(pText);
  var Done: DWORD:= 0;
  if (Length(B) > 0) and not WriteFile(pHandle, B[0], Length(B), Done, nil) then
    RaiseLastOSError;
end;

/// <summary>One round of the runner's (f): the proxy in front of the real DelphiLSP, init / initialized / didOpen, 3 s, hover + shutdown, 1 s, exit, stdin closed.</summary>
/// <returns>The proxy's exit code, or -999 when it did not exit within 30 s (then it is terminated).</returns>
function OneRound(const pExe, pWork, pOpen, pHover: string): Integer;
var
  Sa: TSecurityAttributes;
  InR, InW, NulH: THandle;
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  Result:= KILLED_CODE;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  if not CreatePipe(InR, InW, @Sa, 0) then
    Exit;
  try
    SetHandleInformation(InW, HANDLE_FLAG_INHERIT, 0);
    NulH:= CreateFile('NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @Sa, OPEN_EXISTING, 0, 0);
    try
      ZeroMemory(@Si, SizeOf(Si));
      Si.cb:= SizeOf(Si);
      Si.dwFlags:= STARTF_USESTDHANDLES;
      Si.hStdInput:= InR;
      Si.hStdOutput:= NulH;
      Si.hStdError:= NulH;
      var Cmd: string:= '"' + pExe + '" lsp --proxy';
      UniqueString(Cmd);
      if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, PChar(pWork), Si, Pi) then
        Exit;
      try
        CloseHandle(InR);
        InR:= 0;
        WriteText(InW, Frame(1, 'initialize', INIT_PARAMS) + Frame(0, 'initialized', '{}') + pOpen);
        Sleep(OPEN_SETTLE_MS);
        WriteText(InW, pHover + Frame(2, 'shutdown', 'null'));
        Sleep(EXIT_SETTLE_MS);
        WriteText(InW, Frame(0, 'exit', 'null'));
        CloseHandle(InW);
        InW:= 0;
        if WaitForSingleObject(Pi.hProcess, ROUND_LIMIT_MS) = WAIT_OBJECT_0 then
        begin
          var Code: DWORD:= 0;
          GetExitCodeProcess(Pi.hProcess, Code);
          Result:= Integer(Code);
        end
        else
          TerminateProcess(Pi.hProcess, 1);
      finally
        CloseHandle(Pi.hThread);
        CloseHandle(Pi.hProcess);
      end;
    finally
      CloseHandle(NulH);
    end;
  finally
    if InR <> 0 then
      CloseHandle(InR);
    if InW <> 0 then
      CloseHandle(InW);
  end;
end;

procedure TDLT2i1ProxyShutdownTest.Compile(out pStub: string);
begin
  var Dir: string:= FFx.P('stub');
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\autotest\fixtures\lspproxy\LspStubServer.dpr'), TPath.Combine(Dir, 'LspStubServer.dpr'), True);
  var Bat: string:= TPath.Combine(Dir, 'c.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + Dir + '"'#13#10 +
    'dcc64 -CC -E"' + Dir + '" -N0"' + Dir + '" LspStubServer.dpr'#13#10, TEncoding.ASCII);
  TDLProcess.Run('cmd.exe', ['/c', Bat], Dir);
  pStub:= TPath.Combine(Dir, 'LspStubServer.exe');
end;

procedure TDLT2i1ProxyShutdownTest.RealRounds(const pExe: string);
begin
  if not TFile.Exists(DELPHILSP) then
  begin
    FRec.Add('PROXY () real DelphiLSP, no config: exit 0 in 10 of 10 rounds', True, 'SKIP: no ' + DELPHILSP);
    Exit;
  end;
  var Unit_: string:= FFx.P('U.pas');
  TFile.WriteAllText(Unit_, 'unit U;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  var Uri: string:= 'file:///' + Unit_.Replace('\', '/');
  var Open: string:= Frame(0, 'textDocument/didOpen', '{"textDocument":{"uri":"' + Uri + '","languageId":"pascal","version":1,"text":"' + U_TEXT + '"}}');
  var Hover: string:= Frame(3, 'textDocument/hover', '{"textDocument":{"uri":"' + Uri + '"},"position":{"line":5,"character":1}}');
  var Codes: string:= '';
  var Bad: Integer:= 0;
  for var I: Integer:= 1 to ROUNDS do
  begin
    var C: Integer:= OneRound(pExe, FFx.Work, Open, Hover);
    Codes:= Codes + (if Codes = '' then '' else ',') + IntToStr(C);
    if C <> 0 then
      Inc(Bad);
  end;
  FRec.Add('PROXY () real DelphiLSP, no config: exit 0 in 10 of 10 rounds', Bad = 0, 'codes=' + Codes);
end;

procedure TDLT2i1ProxyShutdownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2iproxy');
  SetLength(FSaved, Length(STUB_VARS));
  for var I: Integer:= 0 to High(STUB_VARS) do
  begin
    FSaved[I]:= GetEnvironmentVariable(STUB_VARS[I]);
    SetEnvironmentVariable(PChar(STUB_VARS[I]), nil);
  end;
  var Exe: string:= TS2.Exe;
  var Stub: string;
  Compile(Stub);
  FRec.Add('LspStubServer.exe built', TFile.Exists(Stub), Stub);
  if not TFile.Exists(Stub) then
    Exit;
  var Init: string:= Frame(1, 'initialize', INIT_PARAMS);
  var Shutdown: string:= Frame(2, 'shutdown', 'null');
  var ExitN: string:= Frame(0, 'exit', 'null');
  var Decoy: string:= Frame(0, 'textDocument/didOpen',
    '{"textDocument":{"uri":"file:///c:/x/U.pas","languageId":"pascal","version":1,"text":"{\"method\":\"shutdown\"} shutdown"}}');
  var Clean: string:= Init + Shutdown + ExitN;
  // (a) plain relay
  var A: TDLProcResult:= TT4fRpc.RunText(Exe, ['lsp', '--proxy', '--delphi-lsp', Stub], Clean, FFx.Work, ENGINE_LIMIT_MS);
  FRec.Add('PROXY () plain relay: exit 0 after shutdown + exit', A.ExitCode = 0, 'code=' + IntToStr(A.ExitCode));
  FRec.Add('PROXY () stderr names the child''s exit code', Mt(A.StdErr, 'exited with code 0x0000002A after the client''s shutdown'), A.StdErr.Trim);
  // (e) the echo stub returns every client byte: the observation must not alter the stream
  FRec.Add('PROXY () every client frame reaches the child unchanged', A.StdOut.Contains(Clean), '');
  // (b) interceptor path
  var B: TDLProcResult:= TT4fRpc.RunText(Exe, ['lsp', '--proxy', '--merge-hover', '--merge-budget-ms', '0', '--delphi-lsp', Stub], Clean, FFx.Work, ENGINE_LIMIT_MS);
  FRec.Add('PROXY () --merge-hover: exit 0 after shutdown + exit', B.ExitCode = 0, 'code=' + IntToStr(B.ExitCode));
  // (c) positive control: the child's code is still relayed without a shutdown
  var C: TDLProcResult:= TT4fRpc.RunText(Exe, ['lsp', '--proxy', '--delphi-lsp', Stub], Init + ExitN, FFx.Work, ENGINE_LIMIT_MS);
  FRec.Add('PROXY () control: no shutdown -> the child''s 42 is relayed', C.ExitCode = STUB_EXIT, 'code=' + IntToStr(C.ExitCode));
  // (d) negative control: "shutdown" inside a document text is not a shutdown request
  var D: TDLProcResult:= TT4fRpc.RunText(Exe, ['lsp', '--proxy', '--delphi-lsp', Stub], Init + Decoy + ExitN, FFx.Work, ENGINE_LIMIT_MS);
  FRec.Add('PROXY () control: "shutdown" in a didOpen text -> still 42', D.ExitCode = STUB_EXIT, 'code=' + IntToStr(D.ExitCode));
  // (f) the real DelphiLSP, no config, N rounds
  RealRounds(Exe);
end;

procedure TDLT2i1ProxyShutdownTest.TearDownFixture;
begin
  for var I: Integer:= Low(STUB_VARS) to High(STUB_VARS) do
    if (I < Length(FSaved)) and (FSaved[I] <> '') then
      SetEnvironmentVariable(PChar(STUB_VARS[I]), PChar(FSaved[I]));
  FreeAndNil(FFx);
  FreeAndNil(FRec);
end;

procedure TDLT2i1ProxyShutdownTest.P1ProxyShutdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('P1ProxyShutdownCheck', [
    'LspStubServer.exe built', 'PROXY () plain relay: exit 0 after shutdown + exit', 'PROXY () stderr names the child''s exit code',
    'PROXY () every client frame reaches the child unchanged', 'PROXY () --merge-hover: exit 0 after shutdown + exit',
    'PROXY () control: no shutdown -> the child''s 42 is relayed', 'PROXY () control: "shutdown" in a didOpen text -> still 42',
    'PROXY () real DelphiLSP, no config: exit 0 in 10 of 10 rounds']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT2i1ProxyShutdownTest);

end.
