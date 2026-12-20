unit DLT.V210medbug1.MinMaxConst;

/// <summary>Tests of min-max-constant-result.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210MinMaxConstTest = class
  public
    /// <summary>Swapped bounds are reported, in any argument order and through constants; a working clamp is silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

// positive-control: min-max-constant-result

uses
  DLT.V210medbug1.Common;

// positive-control: min-max-constant-result
procedure TDLV210MinMaxConstTest.HitsAndNegatives;
begin
  TShapeFixture.Check('min-max-constant-result', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.Math;',
    'const',
    '  LO_BOUND = 2;',
    '  HI_BOUND = 8;',
    '  FRACTION = 0.5;',
    'procedure P(V: Integer; L: Integer);',
    'const',
    '  LOCAL_HI: Integer = 9;',
    'var',
    '  X: Double;',
    'begin',
    '  X:= Min(Max(V, 5), 3);  // HIT',
    '  X:= Min(3, Max(5, V));  // HIT',
    '  X:= Math.Max(System.Math.Min(V, LO_BOUND), HI_BOUND);  // HIT',
    '  X:= Max(Min(V, -5), $0A);  // HIT',
    '  X:= Min(Max(V, 5), 5);  // HIT',
    '  X:= Min(Max(V, LOCAL_HI), HI_BOUND);  // HIT',
    '  X:= Min(Max(V, 1.0), FRACTION);  // HIT',
    '  X:= Min(Max(V, 3), 5);',
    '  X:= Max(Min(V, HI_BOUND), LO_BOUND);',
    '  X:= Min(Min(V, 5), 3);',
    '  X:= Min(Max(V, L), 3);',
    '  X:= Min(Max(V, 5), L);',
    '  X:= List.Min(List.Max(V, 5), 3);',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210MinMaxConstTest);

end.
