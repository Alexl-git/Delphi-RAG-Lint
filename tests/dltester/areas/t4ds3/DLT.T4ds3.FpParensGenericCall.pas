unit DLT.T4ds3.FpParensGenericCall;

/// <summary>Twin of run_lint_fp_parens_generic_call.ps1: redundant-parentheses is silent on the argument list of a generic method call inside a larger expression and still reports `(pL) = ''` and `lA > (lB)` (positive controls).</summary>
/// <remarks>All 3 checks (1:1). Fixture fp_parens_generic_call\src.pas.txt; `lint &lt;file&gt; --rule redundant-parentheses` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_parens_generic_call.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpParensGenericCallTest = class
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
    procedure T1FpParensGenericCallCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpParensGenericCallTest.SetupFixture;  // dl:ok duplicate-code@d521 -- REVIEWED 2026-12-06 DTEST4D: fp_* twins are generated from one template (s3 genfp.ps1); shared steps already in Common, the remaining block is per-runner fixture data
begin
  FRec:= TC4Rec.Create;
  var O: string:= TT43.LintOnce('t4ds3fpparensgenericcall', 'fp_parens_generic_call\src.pas.txt', 'fpparen.pas', ['--rule', 'redundant-parentheses']);
  FRec.Add('the argument list of a generic call inside an expression is not reported', TT43.HitCount(O, 'fpparen.pas', '1[1-6]') = 0, O);
  FRec.Add('(pL) = '''''''' is still reported', TT43.Hit(O, 'fpparen.pas', 17), O);  // dl:ok large-magic-number@e0e7 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  FRec.Add('lA > (lB), a real comparison, is still reported', TT43.Hit(O, 'fpparen.pas', 18), O);  // dl:ok large-magic-number@0deb -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
end;

procedure TDLT4ds3FpParensGenericCallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpParensGenericCallTest.T1FpParensGenericCallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpParensGenericCallCheck', ['the argument list of a generic call inside an expression is not reported',
    '(pL) = '''''''' is still reported',
    'lA > (lB), a real comparison, is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpParensGenericCallTest);

end.