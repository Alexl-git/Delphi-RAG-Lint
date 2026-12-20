unit DLT.V210medbug1.EpsilonNoAbs;

/// <summary>Tests of epsilon-compare-without-abs.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210EpsilonNoAbsTest = class
  public
    /// <summary>A signed difference under a tiny tolerance is reported; Abs, one-sided checks, ordered operands, loops
    /// that narrow an interval and elapsed time are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

// positive-control: epsilon-compare-without-abs

uses
  DLT.V210medbug1.Common;

// positive-control: epsilon-compare-without-abs
procedure TDLV210EpsilonNoAbsTest.HitsAndNegatives;
begin
  TShapeFixture.Check('epsilon-compare-without-abs', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'const',
    '  TOLERANCE = 0.0001;',
    '  WIDTH = 0.5;',
    'function P(A, B, Eps, Hi, Lo: Double): Boolean;',
    'begin',
    '  Result:= (A - B) < 0.001;  // HIT',
    '  Result:= A - B <= 1E-6;  // HIT',
    '  Result:= TOLERANCE > (A - B);  // HIT',
    '  if (A - B) < Eps then Exit;  // HIT',
    '  if Result and ((A - B) < cEpsilon) then Exit;  // HIT',
    '  Result:= Abs(A - B) < 0.001;',
    '  Result:= (A - B) < WIDTH;',
    '  Result:= (A - B) < Steps;',
    '  Result:= (A - B) > 0.001;',
    '  Result:= (A + B) < 0.001;',
    '  Result:= (A - 1) < 0.001;',
    '  Result:= ((A - B) < 0.001) and ((B - A) < 0.001);',
    '  Result:= (A >= B) and (A - B < 0.001);',
    '  if A > B then',
    '    Result:= (A - B) < 0.001;',
    '  Result:= (Hi - Lo) < 0.001;',
    '  Result:= (A - Trunc(A)) < 0.001;',
    '  Result:= (Now - A) < 0.001;',
    '  repeat',
    '    A:= A / 2;',
    '  until (A - B) < 0.001;',
    'end;',
    'end.'], False, False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210EpsilonNoAbsTest);

end.
