unit DLT.V170proxytwins2.Standdown;

/// <summary>Twin of run_v165_LSPB_proxy_standdown.ps1: `lsp --proxy` listens on the maintenance control channel, so `stop-now --db &lt;private&gt;`
/// stands it down. The proxy runs in front of the echo stub with stdin held open (it would live forever); only the engine holding THIS
/// run's private --db path is asked, never `--all`. (a) stderr announces the control channel; (b) positive control: alive after 2 s and a
/// second proxy WITHOUT that --db survives; (c) `stop-now --db --wait 30` exits 0 and says exiting; (d) the proxy exits within 30 s with
/// code 0; (e) the client received the init echo and then exactly one draglint/standDown notification; (f) the stub child is gone.</summary>
/// <remarks>13 tests, 1:1 with the runner's Check lines. Both proxies run as job-scoped DLT.LspProxy sessions (killed with their job on any
/// exit path, so no engine outlives the twin); the stub's child pids are read from a process snapshot of the proxy. Category v170proxytwins2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_LSPB_proxy_standdown.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins2')]
  TDLV170StanddownTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StanddownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.LspProxy,
  DLT.Process,
  DLT.V170proxytwins.Common;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_A = '(a) proxy announces its control channel';
  ID_B_ALIVE = '(b) positive control: the proxy is alive before the request';
  ID_B_CHILD = '(b) the proxy has its stub child';
  ID_C_EXIT = '(c) stop-now --db <private> exits 0';
  ID_C_SAYS = '(c) stop-now reply says exiting';
  ID_D_GONE = '(d) the proxy exits within 30 s';
  ID_D_CODE = '(d) exit code 0';
  ID_E_ECHO = '(e) relay intact: the echo of initialize reached the client';
  ID_E_ONE = '(e) exactly one draglint/standDown notification';
  ID_E_AFTER = '(e) the notification comes after the echo';
  ID_F = '(f) the stub child is gone';
  ID_B_SCOPED = '(b) scoped: the proxy without that --db is still running';
  LISTEN_WAIT_MS = 10000;
  SETTLE_MS = 2000;
  EXIT_WAIT_MS = 30000;
  COPY_WAIT_MS = 5000;
  STOP_NOW_MS = 120000;
  POLL_MS = 100;
  QUERY_LIMITED = $1000;  // PROCESS_QUERY_LIMITED_INFORMATION
  STANDDOWN = '"method":"draglint/standDown"';

{ The pids of the direct children of pParent (the runner's Get-CimInstance ParentProcessId). }
function ChildPids(pParent: Cardinal): TArray<Cardinal>;
begin
  Result:= nil;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        if E.th32ParentProcessID = pParent then
          Result:= Result + [E.th32ProcessID];
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

function IsAlive(pPid: Cardinal): Boolean;
begin
  Result:= False;
  var H: THandle:= OpenProcess(QUERY_LIMITED, False, pPid);
  if H = 0 then
    Exit;
  try
    var Code: Cardinal;
    Result:= GetExitCodeProcess(H, Code) and (Code = STILL_ACTIVE);
  finally
    CloseHandle(H);
  end;
end;

{ Polls the stderr of pSession until it names pNeedle or pMs passed. }
function WaitErr(pSession: TDLProxySession; const pNeedle: string; pMs: Cardinal): Boolean;
begin
  var Start: UInt64:= GetTickCount64;
  repeat
    Result:= TDLProxyWire.Latin(pSession.ErrBytes).Contains(pNeedle);
    if Result then
      Exit;
    Sleep(POLL_MS);
  until GetTickCount64 - Start >= pMs;
  Result:= TDLProxyWire.Latin(pSession.ErrBytes).Contains(pNeedle);
end;

procedure TDLV170StanddownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170standdown', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    // A private, never-opened --db path: the proxy only names it (the merge engine is off).
    var Db: string:= C.P('private-standdown.sqlite');
    TFile.WriteAllBytes(Db, nil);
    var Init: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}');
    var A: TDLProxySession:= TDLProxySession.Create(C.Exe, ['lsp', '--proxy', '--delphi-lsp', C.Stub, '--db', Db], C.P(''), []);
    try
      var B: TDLProxySession:= TDLProxySession.Create(C.Exe, ['lsp', '--proxy', '--delphi-lsp', C.Stub], C.P(''), []);
      try
        A.Write(Init);
        B.Write(Init);
        C.Check(ID_A, WaitErr(A, 'control channel listening', LISTEN_WAIT_MS), TDLProxyWire.Latin(A.ErrBytes).Trim);
        Sleep(SETTLE_MS);
        C.Check(ID_B_ALIVE, not A.WaitExit(0));
        var StubPids: TArray<Cardinal>:= ChildPids(A.Pid);
        var Kids: string:= '';
        for var P: Cardinal in StubPids do
          Kids:= Kids + (if Kids = '' then '' else ',') + IntToStr(P);
        C.Check(ID_B_CHILD, Length(StubPids) >= 1, 'children=' + Kids);
        var Stop: TDLProcResult:= TDLProcess.Run(C.Exe, ['stop-now', '--db', Db, '--wait', '30'], C.P(''), STOP_NOW_MS);
        C.Check(ID_C_EXIT, Stop.ExitCode = 0, 'code=' + IntToStr(Stop.ExitCode));
        C.Check(ID_C_SAYS, Stop.Both.Contains('exiting'), Stop.Both);
        var Gone: Boolean:= A.WaitExit(EXIT_WAIT_MS);
        C.Check(ID_D_GONE, Gone);
        if Gone then
          C.Check(ID_D_CODE, A.ExitCode = 0, 'code=' + IntToStr(A.ExitCode));
        var Run: TDLProxyRun:= A.Finish(COPY_WAIT_MS);
        var Text: string:= TDLProxyWire.Latin(Run.Out);
        var InitText: string:= TDLProxyWire.Latin(Init);
        C.Check(ID_E_ECHO, Text.Contains(InitText));
        var N: Integer:= 0;
        var At: Integer:= Text.IndexOf(STANDDOWN);
        while At >= 0 do
        begin
          Inc(N);
          At:= Text.IndexOf(STANDDOWN, At + 1);
        end;
        C.Check(ID_E_ONE, N = 1, 'count=' + IntToStr(N));
        C.Check(ID_E_AFTER, Text.IndexOf('draglint/standDown') > Text.IndexOf(InitText));
        var Left: string:= '';
        for var P: Cardinal in StubPids do
          if IsAlive(P) then
            Left:= Left + (if Left = '' then '' else ',') + IntToStr(P);
        C.Check(ID_F, Left = '', 'left=' + Left);
        C.Check(ID_B_SCOPED, not B.WaitExit(0));
      finally
        B.Free;
      end;
    finally
      A.Free;
    end;
  finally
    C.Free;
  end;
end;

procedure TDLV170StanddownTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170StanddownTest.T1StanddownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1StanddownCheck', [ID_STUB, ID_A, ID_B_ALIVE, ID_B_CHILD, ID_C_EXIT, ID_C_SAYS, ID_D_GONE, ID_D_CODE, ID_E_ECHO, ID_E_ONE,
    ID_E_AFTER, ID_F, ID_B_SCOPED]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170StanddownTest);

end.
