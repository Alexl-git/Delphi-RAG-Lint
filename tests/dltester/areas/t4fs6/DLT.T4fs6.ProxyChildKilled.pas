unit DLT.T4fs6.ProxyChildKilled;

/// <summary>Twin of run_v1523_PROXY_child_killed.ps1 (PROXY-KILLED, 1.52.3): the owner's VS Code LSP "crash" of 2026-11-21 (exit 4294967295). Case A:
/// `lsp --proxy` with its DelphiLSP child killed mid-session (TerminateProcess -1) exits -1 and its stderr names the child's code 0xFFFFFFFF and that
/// it came before the client's shutdown request. Case B: a FOREIGN DelphiLSP (a decoy this test starts) survives the bits guard and the byte-identity
/// guard, and both guards still pass.</summary>
/// <remarks>Check for check with the runner (5 + 2 x 3 labels), spawning the real bin64\DelphiLSP.exe; skipped (no checks, as the runner's SKIP) without
/// it. Case B runs the guard bodies TS6Play.BitsGuard and TS6Play.IdentityGuard in-process (the PowerShell guards of the runner are their twins); each
/// guard passes when every one of its checks passes. The decoy and every guard child live in their own job objects, so containment is the same
/// property the runner's Reap rewrite pins. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_PROXY_child_killed.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6ProxyChildKilledTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProxyChildKilledCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common,
  DLT.T4fs6.ProxyPlay;

const
  INIT_JSON = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}';
  INIT_MS = 30000;
  EXIT_MS = 20000;
  DRAIN_MS = 3000;
  POLL_MS = 200;
  DECOY_SETTLE_MS = 1500;
  GUARD_BITS = 'run_lsp_proxy_bits_guard.ps1';
  GUARD_IDENTITY = 'run_lsp_proxy_byte_identity_guard.ps1';
  ID_A1 = 'initialize answered through the proxy';
  ID_A2 = 'the proxy has exactly one DelphiLSP child (positive control)';
  ID_A3 = 'the proxy exits once its child is gone';
  ID_A4 = 'the child''s -1 is relayed (the owner''s 4294967295)';
  ID_A5 = 'stderr names the child''s code and that it came before shutdown';

function ServerPath: string;
begin
  Result:= TPath.Combine(TS6Play.Studio, 'bin64\DelphiLSP.exe');
end;

procedure CaseA(pRec: TC4Rec);
begin
  var Pid: Cardinal;
  var P: TT4fPipe:= TS6Play.Spawn(TS2.Exe, ['lsp', '--proxy'], Pid);
  try
    P.Send(TT4fRpc.Frame(INIT_JSON));
    var Seen: string:= '';
    var Replied: Boolean:= False;
    var Deadline: UInt64:= GetTickCount64 + INIT_MS;
    while (GetTickCount64 < Deadline) and not P.WaitExit(0) do
    begin
      Sleep(POLL_MS);
      Seen:= Seen + P.ReadToEnd(POLL_MS);
      if TS6.Has(Seen, '"id"\s*:\s*1\s*[,}]') then
      begin
        Replied:= True;
        Break;
      end;
    end;
    pRec.Add(ID_A1, Replied);
    var Kids: TArray<string>:= TS6Play.Children(Pid);
    pRec.Add(ID_A2, Length(Kids) = 1, 'n=' + IntToStr(Length(Kids)));
    if Length(Kids) >= 1 then
    begin
      var Child: Cardinal:= TS4Proc.ChildOf(Pid, 'DelphiLSP.exe', 0);
      TS6Play.KillMinusOne(Child);
    end;
    var Exited: Boolean:= P.WaitExit(EXIT_MS);
    if not Exited then
      P.Kill;
    P.ReadToEnd(DRAIN_MS);
    var Err: string:= P.StdErr;
    pRec.Add(ID_A3, Exited);
    pRec.Add(ID_A4, Exited and (P.ExitCode = -1), 'exit ' + IntToStr(P.ExitCode));
    pRec.Add(ID_A5, Err.Contains('DelphiLSP exited with code 0xFFFFFFFF before the client''s shutdown request'), 'stderr: ' + Err.Trim);
  finally
    P.Free;
  end;
end;

procedure CaseB(pRec: TC4Rec; const pLeaf: string; pGuard: TProc<TS6Check>);
begin
  var Pid: Cardinal;
  var Decoy: TT4fPipe:= TS6Play.Spawn(ServerPath, [], Pid);
  try
    Sleep(DECOY_SETTLE_MS);
    pRec.Add('the decoy DelphiLSP is running before ' + pLeaf + ' (positive control)', not Decoy.WaitExit(0), 'pid ' + IntToStr(Pid));
    var AllOk: Boolean:= True;
    var Bad: string:= '';
    pGuard(procedure(const pName: string; pOk: Boolean; const pDetail: string)
      begin
        if not pOk then
        begin
          AllOk:= False;
          Bad:= Bad + pName + '; ';
        end;
      end);
    pRec.Add(pLeaf + ' passes', AllOk, Bad);
    pRec.Add('the decoy survives ' + pLeaf, not Decoy.WaitExit(0));
  finally
    Decoy.Free;
  end;
end;

procedure TDLT4fs6ProxyChildKilledTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TFile.Exists(ServerPath) then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6ck');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    CaseA(FRec);
    CaseB(FRec, GUARD_BITS, procedure(pChk: TS6Check)
      begin
        TS6Play.BitsGuard(TS2.Exe, pChk);
      end);
    CaseB(FRec, GUARD_IDENTITY, procedure(pChk: TS6Check)
      begin
        TS6Play.IdentityGuard(TS2.Exe, pChk);
      end);
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6ProxyChildKilledTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6ProxyChildKilledTest.T1ProxyChildKilledCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function KilledIds: TArray<string>;
begin
  Result:= nil;
  if TFile.Exists(ServerPath) then
    Result:= [ID_A1, ID_A2, ID_A3, ID_A4, ID_A5,
      'the decoy DelphiLSP is running before ' + GUARD_BITS + ' (positive control)', GUARD_BITS + ' passes', 'the decoy survives ' + GUARD_BITS,
      'the decoy DelphiLSP is running before ' + GUARD_IDENTITY + ' (positive control)', GUARD_IDENTITY + ' passes', 'the decoy survives ' + GUARD_IDENTITY];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ProxyChildKilledCheck', KilledIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6ProxyChildKilledTest);

end.
