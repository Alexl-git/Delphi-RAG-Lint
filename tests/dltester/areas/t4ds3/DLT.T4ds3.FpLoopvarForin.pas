unit DLT.T4ds3.FpLoopvarForin;

/// <summary>Twin of run_lint_fp_loopvar_forin.ps1: loop-var-after-loop is silent on a counter that a later `for lI in ..` loop re-binds (body and nested header), and still reports the counter read after the counted loop and after the for-in has ended (positive controls).</summary>
/// <remarks>All 3 checks (1:1). Fixture fp_loopvar_forin\src.pas.txt; `lint &lt;file&gt; --rule loop-var-after-loop` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_loopvar_forin.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpLoopvarForinTest = class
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
    procedure T1FpLoopvarForinCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpLoopvarForinTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fploopvarforin');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_loopvar_forin\src.pas.txt', 'fploopvar.pas', ['--rule', 'loop-var-after-loop']);
    FRec.Add('a for-in that re-binds the counter: no finding in its body or nested header', TT43.HitCount(O, 'fploopvar.pas', '2[4-9]|30') = 0, O);
    FRec.Add('the counter read after the counted loop with no re-binding is still reported', TT43.Hit(O, 'fploopvar.pas', 41), O);  // dl:ok large-magic-number@9c10 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add('the counter read after the re-binding for-in has ENDED is still reported', TT43.Hit(O, 'fploopvar.pas', 53), O);  // dl:ok large-magic-number@4ae2 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpLoopvarForinTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpLoopvarForinTest.T1FpLoopvarForinCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpLoopvarForinCheck', ['a for-in that re-binds the counter: no finding in its body or nested header',
    'the counter read after the counted loop with no re-binding is still reported',
    'the counter read after the re-binding for-in has ENDED is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpLoopvarForinTest);

end.