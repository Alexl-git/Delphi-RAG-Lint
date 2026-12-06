unit DLT.T4ds3.FpSizedPlusOne;

/// <summary>Twin of run_lint_fp_sized_plus_one.ps1: off-by-one-count is silent on a loop to Length(pA) over a table sized Length(pA) + 1, and still reports the same loop with no +1 sizing and one where a DIFFERENT array was sized (positive controls).</summary>
/// <remarks>All 3 checks (1:1). Fixture fp_sized_plus_one\src.pas.txt; `lint &lt;file&gt; --rule off-by-one-count` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_sized_plus_one.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpSizedPlusOneTest = class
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
    procedure T1FpSizedPlusOneCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpSizedPlusOneTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fpsizedplusone');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_sized_plus_one\src.pas.txt', 'fpsized.pas', ['--rule', 'off-by-one-count']);
    FRec.Add('a loop to Length(pA) over a table sized Length(pA) + 1 is in bounds', not TT43.Hit(O, 'fpsized.pas', 17), O);  // dl:ok large-magic-number@bdf7 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add('a loop to Length(pA) with no +1 sizing is still reported', TT43.Hit(O, 'fpsized.pas', 27), O);  // dl:ok large-magic-number@a81a -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add('a +1 sizing of a DIFFERENT array does not excuse the loop', TT43.Hit(O, 'fpsized.pas', 38), O);  // dl:ok large-magic-number@8a19 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpSizedPlusOneTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpSizedPlusOneTest.T1FpSizedPlusOneCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpSizedPlusOneCheck', ['a loop to Length(pA) over a table sized Length(pA) + 1 is in bounds',
    'a loop to Length(pA) with no +1 sizing is still reported',
    'a +1 sizing of a DIFFERENT array does not excuse the loop']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpSizedPlusOneTest);

end.