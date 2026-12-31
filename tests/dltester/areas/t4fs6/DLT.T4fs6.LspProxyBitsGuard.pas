unit DLT.T4fs6.LspProxyBitsGuard;

/// <summary>Twin of run_lsp_proxy_bits_guard.ps1 (task C4): `drag-lint lsp --proxy --delphi-lsp-bits 32|64`. Case A: a width other than 32 / 64 exits 3
/// and names the flag; A2: a bad `--merge-budget-ms` (abc, -5) exits 3 and names the flag instead of silently defaulting (group-4 P4); case B: width 32
/// spawns bin\DelphiLSP.exe (its image path read while the session runs: the positive control) and no bin64 server; case C: the initialize capabilities
/// object is JSON-equal for the proxy at 32, the proxy at 64 (the default, which spawns bin64) and a direct 32-bit DelphiLSP, each carrying one.</summary>
/// <remarks>Check for check with the runner (15 labels; the --merge-budget-ms pair runs for abc and -5). Cases B and C spawn the real RAD Studio 37.0
/// DelphiLSP.exe as the runner does and run only when bin\DelphiLSP.exe is installed (the runner prints SKIP and exits 0 otherwise). The guard body is
/// TS6Play.BitsGuard (DLT.T4fs6.ProxyPlay), shared with the child_killed twin. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_bits_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6LspProxyBitsGuardTest = class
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
    procedure T1LspProxyBitsGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.ProxyPlay;

procedure TDLT4fs6LspProxyBitsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6pb');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    { on a full machine DelphiLSP.exe needs more than the 30 s of a session: the whole script again, with the same limits }
    FRec.Timed('LspProxyBitsGuard', procedure(pPart: TC4Rec)
      begin
        TS6Play.BitsGuard(TS2.Exe, procedure(const pName: string; pOk: Boolean; const pDetail: string)
          begin
            pPart.Add(pName, pOk, pDetail);
          end);
      end);
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6LspProxyBitsGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6LspProxyBitsGuardTest.T1LspProxyBitsGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function BitsIds: TArray<string>;
begin
  Result:= ['--delphi-lsp-bits 16 exits 3', 'the message says the flag takes 32 or 64', '--merge-budget-ms abc exits 3',
    'the message names --merge-budget-ms (abc)', '--merge-budget-ms -5 exits 3', 'the message names --merge-budget-ms (-5)'];
  if TFile.Exists(TPath.Combine(TS6Play.Studio, 'bin\DelphiLSP.exe')) then
    Result:= Result + ['32-bit run produced replies', 'the child image is bin\DelphiLSP.exe (positive control)', 'no 64-bit server was spawned',
      'proxy@32 carries a capabilities object', 'proxy@64 carries a capabilities object', 'direct 32-bit carries a capabilities object',
      'proxy@32 == proxy@64', 'proxy@32 == direct 32-bit', 'the 64-bit default spawned bin64'];
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyBitsGuardCheck', BitsIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6LspProxyBitsGuardTest);

end.
