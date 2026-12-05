unit dunitxattr;

{ method-could-be-static DECLINE (v167 AUTOFIX-FIX): the methods carry DUnitX
  attributes ([Test], [TestCase] -- here on their own lines, the common style)
  and the class carries [TestFixture]. An attributed member is RTTI surface: the
  framework's contract, not the fixer, decides its shape, so the fixer leaves
  every attributed method, and every method of an attributed class, alone.
  Measured 2026-12-04: DUnitX of Delphi 13 still RUNS the methods after the
  1.66 fix made them `class ... static` (tests=4 passed=4 before and after,
  tests\autotest\run_v167_AUTOFIX_FIX_dcc.ps1) -- the decline is policy, not a
  lost test. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMathTests = class
  public
    [Test]
    procedure AddsTwo;
    [Test]
    procedure MultipliesTwo;
    [TestCase('two', '2,4')]
    [TestCase('three', '3,6')]
    procedure Doubles(const pIn, pOut: Integer);
    procedure Helper;
  end;

implementation

procedure TMathTests.AddsTwo;
begin
  Assert.AreEqual(4, 2 + 2);
end;

procedure TMathTests.MultipliesTwo;
begin
  Assert.AreEqual(4, 2 * 2);
end;

procedure TMathTests.Doubles(const pIn, pOut: Integer);
begin
  Assert.AreEqual(pOut, pIn * 2);
end;

procedure TMathTests.Helper;
begin
  Assert.Pass;
end;

initialization
  TDUnitX.RegisterTestFixture(TMathTests);

end.
