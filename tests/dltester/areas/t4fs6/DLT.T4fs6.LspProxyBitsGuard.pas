unit DLT.T4fs6.LspProxyBitsGuard;

/// <summary>Twin of run_lsp_proxy_bits_guard.ps1 (task C4), the engine-only arms: `drag-lint lsp --proxy --delphi-lsp-bits 16` (any value other than
/// 32 / 64) exits 3 and names the flag (`delphi-lsp-bits must be 32 or 64`); a bad `--merge-budget-ms` (abc, -5) exits 3 and names the flag
/// (`merge-budget-ms must be`) instead of silently defaulting (group-4 P4). These cases need no RAD Studio.</summary>
/// <remarks>6 tests, 1:1 with the runner's case A and A2 Check lines. PARTIAL: cases B and C (the 32-bit forward spawns bin\DelphiLSP.exe, the
/// capabilities JSON-equal at 32 / 64 / direct) need RAD Studio's DelphiLSP.exe children and are EDITOR-ONLY (the runner itself prints SKIP for
/// them when Studio is absent). Each call is a spawned engine with an empty stdin. Category t4fs6.</remarks>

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
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_A1 = '--delphi-lsp-bits 16 exits 3';
  ID_A2 = 'the message says the flag takes 32 or 64';
  ID_B1 = '--merge-budget-ms abc exits 3';
  ID_B2 = 'the message names --merge-budget-ms (abc)';
  ID_B3 = '--merge-budget-ms -5 exits 3';
  ID_B4 = 'the message names --merge-budget-ms (-5)';
  EXIT_BAD_ARG = 3;
  RUN_MS = 60000;

procedure TDLT4fs6LspProxyBitsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6pb');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    var Bad: TDLProcResult:= TT4fRpc.RunText(TS2.Exe, ['lsp', '--proxy', '--delphi-lsp-bits', '16'], '', Fx.Work, RUN_MS);
    FRec.Add(ID_A1, Bad.ExitCode = EXIT_BAD_ARG, 'exit ' + IntToStr(Bad.ExitCode));
    FRec.Add(ID_A2, TS6.Has(Bad.StdErr, 'delphi-lsp-bits must be 32 or 64'), 'stderr: ' + Bad.StdErr.Trim);
    var Abc: TDLProcResult:= TT4fRpc.RunText(TS2.Exe, ['lsp', '--proxy', '--merge-budget-ms', 'abc'], '', Fx.Work, RUN_MS);
    FRec.Add(ID_B1, Abc.ExitCode = EXIT_BAD_ARG, 'exit ' + IntToStr(Abc.ExitCode));
    FRec.Add(ID_B2, TS6.Has(Abc.StdErr, 'merge-budget-ms must be'), 'stderr: ' + Abc.StdErr.Trim);
    var Neg: TDLProcResult:= TT4fRpc.RunText(TS2.Exe, ['lsp', '--proxy', '--merge-budget-ms', '-5'], '', Fx.Work, RUN_MS);
    FRec.Add(ID_B3, Neg.ExitCode = EXIT_BAD_ARG, 'exit ' + IntToStr(Neg.ExitCode));
    FRec.Add(ID_B4, TS6.Has(Neg.StdErr, 'merge-budget-ms must be'), 'stderr: ' + Neg.StdErr.Trim);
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

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyBitsGuardCheck', [ID_A1, ID_A2, ID_B1, ID_B2, ID_B3, ID_B4]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6LspProxyBitsGuardTest);

end.
