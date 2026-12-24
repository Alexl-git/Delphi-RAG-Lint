unit DLT.T4fs4.LspProxyLifecycleGuard;

/// <summary>Twin of run_lsp_proxy_lifecycle_guard.ps1: `drag-lint lsp --proxy` must never leave its DelphiLSP child running and must not outlive
/// the client that spawned it (spec 2026-08-18-lsp-merge-proxy-design.md, criteria 5 and 6). CASE A: stdin closed (a normal exit) -> the relay
/// exits and the child is gone; CASE B: --parent-pid client killed -> the relay exits and the child is gone (stub in LINGER mode); CASE C: the
/// relay is KILLED (TerminateProcess, no cleanup code) -> the child is STILL gone, which only a kernel Job Object can do.</summary>
/// <remarks>9 tests, 1:1 with the runner's Check lines (the runner repeats the check names `the child was spawned` / `the child is gone` per
/// case; the twin prefixes A: / B: / C: so each id is unique). Uses the prebuilt fixture LspStubServer.exe
/// (tests\autotest\fixtures\lspproxy\Win64\Debug, built by tests\battery.bat prepare); SKIP when it is absent, never built here. The child is found
/// by its PARENT pid, never by name across the machine (the runner's Reset-Stubs kills every LspStubServer on the host; the twin kills only its
/// own). Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4fs6.ProxyPlay;

type
  /// <summary>run_lsp_proxy_lifecycle_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspProxyLifecycleGuardTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspProxyLifecycleGuardCheck(const pId: string);
  end;

/// <summary>The body of run_lsp_proxy_lifecycle_guard.ps1 (cases A, B, C), callable by another twin (the stub-modes twin's section d).</summary>
/// <param name="pStub">The LspStubServer.exe to put behind the relay; must exist.</param>
/// <param name="pCheck">Receives every check, named as in the runner with the case prefix A: / B: / C:.</param>
procedure LifecycleGuard(const pStub: string; const pCheck: TS6Check);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  STUB_IMAGE = 'LspStubServer.exe';
  ID_A1 = 'A: the child was spawned';
  ID_A2 = 'A: the relay exited';
  ID_A3 = 'A: the child is gone';
  ID_B1 = 'B: the child was spawned';
  ID_B2 = 'B: the relay exited when its client died';
  ID_B3 = 'B: the child is gone';
  ID_C1 = 'C: the child was spawned';
  ID_C2 = 'C: the relay is gone';
  ID_C3 = 'C: the child was reaped by the OS, not by our cleanup code';
  SPAWN_WAIT_MS = 10000;
  SETTLE_MS = 1500;
  EXIT_WAIT_MS = 10000;
  GONE_WAIT_MS = 15000;
  FAKE_CLIENT_SECONDS = 125;

/// <summary>The runners' Start-Relay: `lsp --proxy --delphi-lsp pStub [extra]` with stdin piped; pLinger sets DRAGLINT_STUB_LINGER for the stub.</summary>
function StartRelay(pFx: TC4Fx; const pStub: string; const pExtra: array of string; pLinger: Boolean; out pChild: Cardinal): TS4Proc;  // dl:ok boolean-flag-parameter@5e2b -- REVIEWED 2026-12-08 DTEST4F: test helper mirroring one runner function switch; splitting it would duplicate the session script
begin
  var A: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', pStub];
  for var E: string in pExtra do
    A:= A + [E];
  if pLinger then
    TS4.SetEnv('DRAGLINT_STUB_LINGER', '1');
  try
    Result:= TS4Proc.Create(TS2.Exe, A, pFx.Work, True);
  finally
    TS4.SetEnv('DRAGLINT_STUB_LINGER', '');
  end;
  pChild:= TS4Proc.ChildOf(Result.Pid, STUB_IMAGE, SPAWN_WAIT_MS);
  if pChild <> 0 then
    Sleep(SETTLE_MS);  // the runner's CIM poll gives the relay this margin to put the child into its Job Object before the first kill
end;

procedure TDLT4fs4LspProxyLifecycleGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Stub: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
  if not TFile.Exists(Stub) then
  begin
    FSkip:= 'LspStubServer.exe not built (tests\battery.bat prepare --only stub)';
    Exit;
  end;
  var Rec: TC4Rec:= FRec;
  LifecycleGuard(Stub,
    procedure(const pName: string; pOk: Boolean; const pDetail: string)
    begin
      Rec.Add(pName, pOk, pDetail);
    end);
end;

procedure LifecycleGuard(const pStub: string; const pCheck: TS6Check);
begin
  var Stub: string:= pStub;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4pl');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  var Child: Cardinal;
  try
    // CASE A: a normal exit reaps the child
    var A: TS4Proc:= StartRelay(Fx, Stub, [], False, Child);
    try
      pCheck(ID_A1, Child <> 0, 'child pid: ' + IntToStr(Child));
      if Child <> 0 then
      begin
        A.CloseStdin;
        pCheck(ID_A2, A.WaitExit(EXIT_WAIT_MS), '');
        pCheck(ID_A3, TS4Proc.WaitGone(Child, GONE_WAIT_MS), 'pid ' + IntToStr(Child));
      end;
      A.Kill;
    finally
      A.Free;
    end;
    // CASE B: the client dies -> the relay follows it down (the relay is NOT the fake client's child; --parent-pid watches a pid)
    var Fake: TS4Proc:= TS4Proc.Create(TPath.Combine(GetEnvironmentVariable('WINDIR'), 'System32\ping.exe'), ['-n', IntToStr(FAKE_CLIENT_SECONDS), '127.0.0.1'], Fx.Work, False);  // dl:ok hardcoded-ip-address@9d63 -- REVIEWED 2026-12-08 DTEST4F: loopback address of ping, used only as a long-lived fake client process; never a network call
    try
      var B: TS4Proc:= StartRelay(Fx, Stub, ['--parent-pid', IntToStr(Fake.Pid)], True, Child);
      try
        pCheck(ID_B1, Child <> 0, 'child pid: ' + IntToStr(Child));
        if Child <> 0 then
        begin
          Fake.Kill;
          pCheck(ID_B2, TS4Proc.WaitGone(B.Pid, GONE_WAIT_MS), 'proxy pid ' + IntToStr(B.Pid));
          pCheck(ID_B3, TS4Proc.WaitGone(Child, GONE_WAIT_MS), 'pid ' + IntToStr(Child));
        end;
        B.Kill;
      finally
        B.Free;
      end;
    finally
      Fake.Kill;
      Fake.Free;
    end;
    // CASE C: the one that matters: TerminateProcess runs no cleanup code, only the OS (a Job Object) can reap the child
    var C: TS4Proc:= StartRelay(Fx, Stub, [], True, Child);
    try
      pCheck(ID_C1, Child <> 0, 'child pid: ' + IntToStr(Child));
      if Child <> 0 then
      begin
        C.Kill;
        pCheck(ID_C2, TS4Proc.WaitGone(C.Pid, EXIT_WAIT_MS), 'proxy pid ' + IntToStr(C.Pid));
        var Reaped: Boolean:= TS4Proc.WaitGone(Child, EXIT_WAIT_MS);
        pCheck(ID_C3, Reaped, (if Reaped then 'pid ' + IntToStr(Child) else 'ORPHANED: pid ' + IntToStr(Child) + ' is still running -- no kill-on-close job object'));
        if not Reaped then
        begin
          var H: THandle:= OpenProcess(PROCESS_TERMINATE, False, Child);
          if H <> 0 then
          begin
            TerminateProcess(H, 1);
            CloseHandle(H);
          end;
        end;
      end;
    finally
      C.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspProxyLifecycleGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspProxyLifecycleGuardTest.T1LspProxyLifecycleGuardCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass('SKIP: ' + FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyLifecycleGuardCheck', [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2, ID_B3, ID_C1, ID_C2, ID_C3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspProxyLifecycleGuardTest);

end.
