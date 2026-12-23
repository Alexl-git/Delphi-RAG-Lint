unit DLT.Ps2507.ProxyShutdown;

/// <summary>Twin of run_v1523_PROXY_shutdown.ps1 (PROXY-AV, 1.52.3): `lsp --proxy` exits 0 after a clean LSP shutdown even when DelphiLSP itself dies at exit; before a shutdown the child's code is still relayed.</summary>
/// <remarks>Same checks as the runner, one test each (9): the stub builds; (a) plain relay exits 0 and stderr names the child's code 0x0000002A; (e) every client frame comes back through the echo stub; (b) --merge-hover exits 0; (c) control: no shutdown request relays the stub's 42; (d) control: "shutdown" only inside a didOpen text still gives 42; (f) the real DelphiLSP, no config, exits 0 in N of N rounds (N = DL_PS2507_REAL_ROUNDS, default 10, the runner's -RealRounds; 0 or no DelphiLSP = SKIP, as the runner); plus the runner's final PASS. The stub is the runner's own LspStubServer.dpr, built with the gated dcc64 into a scratch folder. The proxy is TDLPaths.EngineExe; every session runs in the fixture's scratch folder. Only the processes this twin starts are touched. Category ps2507.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_PROXY_shutdown.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2507')]
  TDLPs2507ProxyShutdownTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the stub, runs the sessions once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2507ProxyShutdownCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common,
  DLT.T4f.Common;

const
  ID_BUILT = 'LspStubServer.exe built';
  ID_A_EXIT = '(a) plain relay: exit 0 after shutdown + exit';
  ID_A_ERR = '(a) stderr names the child''s exit code';
  ID_E = '(e) every client frame reaches the child unchanged';
  ID_B = '(b) --merge-hover: exit 0 after shutdown + exit';
  ID_C = '(c) control: no shutdown -> the child''s 42 is relayed';
  ID_D = '(d) control: "shutdown" in a didOpen text -> still 42';
  ID_F = '(f) real DelphiLSP, no config: exit 0 in every round';
  ID_PASS = 'run_v1523_PROXY_shutdown: PASS';
  ENV_ROUNDS = 'DL_PS2507_REAL_ROUNDS';
  DEFAULT_ROUNDS = 10;
  SESSION_MS = 20000;
  STUB_EXIT = 42;
  TIMED_OUT_CODE = -999;
  DELPHI_LSP = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\DelphiLSP.exe';
  OPEN_WAIT_MS = 3000;
  CLOSE_WAIT_MS = 1000;
  HOVER_LINE = 5;
  HOVER_CHARACTER = 1;
  ROUND_EXIT_MS = 30000;
  READ_MS = 5000;
  UNIT_TEXT = 'unit U;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  STUB_VARS: array[0..3] of string = ('DRAGLINT_STUB_PUBLISH_FILE', 'DRAGLINT_STUB_SCRIPT', 'DRAGLINT_STUB_LOG', 'DRAGLINT_STUB_LINGER');

/// <summary>The runner's Invoke-Raw for text frames: one proxy session fed the given bytes, its exit code (-999 = still running after 20 s and killed).</summary>
/// <param name="pArgs">Arguments after the engine.</param>
/// <param name="pStdIn">The frames sent, then stdin closes.</param>
/// <param name="pWork">Working directory.</param>
/// <param name="pOut">Captured stdout.</param>
/// <param name="pErr">Captured stderr.</param>
/// <returns>The exit code.</returns>
function Session(const pArgs: array of string; const pStdIn, pWork: string; out pOut, pErr: string): Integer;
begin
  var R: TDLProcResult:= TT4fRpc.RunText(TDLPaths.EngineExe, pArgs, pStdIn, pWork, SESSION_MS);
  pOut:= R.StdOut;
  pErr:= R.StdErr;
  Result:= (if R.TimedOut then TIMED_OUT_CODE else R.ExitCode);
end;

/// <summary>The runner's (f) loop: N sessions in front of the real DelphiLSP, the exit codes collected.</summary>
/// <param name="pWork">Working directory holding U.pas.</param>
/// <param name="pRounds">Rounds.</param>
/// <param name="pInit">The initialize frame.</param>
/// <param name="pShutdown">The shutdown frame.</param>
/// <param name="pExit">The exit frame.</param>
/// <returns>The codes joined by commas.</returns>
function RealCodes(const pWork: string; pRounds: Integer; const pInit, pShutdown, pExit: string): string;
begin
  var UnitPath: string:= TPath.Combine(pWork, 'U.pas');
  TFile.WriteAllText(UnitPath, UNIT_TEXT, TEncoding.ASCII);
  var Uri: string:= TT4fRpc.FileUri(UnitPath);
  var Open: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + Uri
    + '","languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(UNIT_TEXT) + '}}}');
  var Hover: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","id":3,"method":"textDocument/hover","params":{"textDocument":{"uri":"' + Uri
    + '"},"position":{"line":' + IntToStr(HOVER_LINE) + ',"character":' + IntToStr(HOVER_CHARACTER) + '}}}');
  var Initialized: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","method":"initialized","params":{}}');
  Result:= '';
  var Done: Integer:= 0;
  while Done < pRounds do
  begin
    Inc(Done);
    var P: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['lsp', '--proxy'], pWork);
    TDLProcess.NoteSpawn;  { the pipe starts the engine itself: book the child for the P4 evidence }
    try
      P.Send(pInit);
      P.Send(Initialized);
      P.Send(Open);
      Sleep(OPEN_WAIT_MS);
      P.Send(Hover);
      P.Send(pShutdown);
      Sleep(CLOSE_WAIT_MS);
      P.Send(pExit);
      P.CloseStdIn;
      var Code: Integer:= TIMED_OUT_CODE;
      if P.WaitExit(ROUND_EXIT_MS) then
        Code:= P.ExitCode
      else
        P.Kill;
      P.ReadToEnd(READ_MS);
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(Code);
    finally
      P.Free;
    end;
  end;
end;

procedure TDLPs2507ProxyShutdownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: TArray<string>:= [];
  for var V: string in STUB_VARS do
  begin
    Saved:= Saved + [GetEnvironmentVariable(V)];
    SetEnvironmentVariable(PChar(V), nil);
  end;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('ps2507proxy');
  try
    var OutDir: string:= Fx.P('stub');
    var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\lspproxy'), 'LspStubServer.dpr', '', OutDir);
    var Stub: string:= TPath.Combine(OutDir, 'LspStubServer.exe');
    FRec.Add(ID_BUILT, TFile.Exists(Stub), Stub + '; ' + TT4e7.Tail(B.StdOut, 4));
    var All: TArray<string>:= [ID_A_EXIT, ID_A_ERR, ID_E, ID_B, ID_C, ID_D, ID_F, ID_PASS];
    if not TFile.Exists(Stub) then
    begin
      TT4e7.NotReached(FRec, All, 0, 'the stub did not build (the runner stops with FAIL)');
      Exit;
    end;
    var Init: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}');
    var Shutdown: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","id":2,"method":"shutdown","params":null}');
    var ExitN: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","method":"exit","params":null}');
    var Decoy: string:= TT4fRpc.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///c:/x/U.pas",'
      + '"languageId":"pascal","version":1,"text":"{\"method\":\"shutdown\"} shutdown"}}}');
    var Clean: string:= Init + Shutdown + ExitN;
    var Out_, Err: string;
    var CodeA: Integer:= Session(['lsp', '--proxy', '--delphi-lsp', Stub], Clean, Fx.Work, Out_, Err);
    FRec.Add(ID_A_EXIT, CodeA = 0, 'code=' + IntToStr(CodeA));
    FRec.Add(ID_A_ERR, Err.Contains('exited with code 0x0000002A after the client''s shutdown'), Err.Trim);
    FRec.Add(ID_E, Out_.Contains(Clean), '');
    var CodeB: Integer:= Session(['lsp', '--proxy', '--merge-hover', '--merge-budget-ms', '0', '--delphi-lsp', Stub], Clean, Fx.Work, Out_, Err);
    FRec.Add(ID_B, CodeB = 0, 'code=' + IntToStr(CodeB));
    var CodeC: Integer:= Session(['lsp', '--proxy', '--delphi-lsp', Stub], Init + ExitN, Fx.Work, Out_, Err);
    FRec.Add(ID_C, CodeC = STUB_EXIT, 'code=' + IntToStr(CodeC));
    var CodeD: Integer:= Session(['lsp', '--proxy', '--delphi-lsp', Stub], Init + Decoy + ExitN, Fx.Work, Out_, Err);
    FRec.Add(ID_D, CodeD = STUB_EXIT, 'code=' + IntToStr(CodeD));
    var Rounds: Integer:= StrToIntDef(GetEnvironmentVariable(ENV_ROUNDS), DEFAULT_ROUNDS);
    if Rounds <= 0 then
      FRec.Add(ID_F, True, 'SKIP: ' + ENV_ROUNDS + ' = 0 (the runner''s -RealRounds 0)')
    else if not TFile.Exists(DELPHI_LSP) then
      FRec.Add(ID_F, True, 'SKIP: no ' + DELPHI_LSP)
    else
    begin
      var Codes: string:= RealCodes(Fx.Work, Rounds, Init, Shutdown, ExitN);
      var Bad: Integer:= 0;
      for var C: string in Codes.Split([',']) do
        if C <> '0' then
          Inc(Bad);
      FRec.Add(ID_F, Bad = 0, IntToStr(Rounds) + ' rounds, codes=' + Codes);
    end;
    var Failed: string;
    FRec.Add(ID_PASS, FRec.Failures(Failed) = 0, Failed);
  finally
    Fx.Free;
    for var I: Integer:= 0 to High(STUB_VARS) do
      SetEnvironmentVariable(PChar(STUB_VARS[I]), (if Saved[I] = '' then nil else PChar(Saved[I])));
  end;
end;

procedure TDLPs2507ProxyShutdownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2507ProxyShutdownTest.TPs2507ProxyShutdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2507ProxyShutdownCheck', [ID_BUILT, ID_A_EXIT, ID_A_ERR, ID_E, ID_B, ID_C, ID_D, ID_F, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2507ProxyShutdownTest);

end.
