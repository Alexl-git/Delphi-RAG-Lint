unit DLT.V210medbug1.OperandTwice;

/// <summary>Tests of operand-applied-twice.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210OperandTwiceTest = class
  public
    /// <summary>A total added to itself again is reported; doublings, index steps, strings and unknown types are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

// positive-control: operand-applied-twice

uses
  DLT.V210medbug1.Common;

// positive-control: operand-applied-twice
procedure TDLV210OperandTwiceTest.HitsAndNegatives;
begin
  TShapeFixture.Check('operand-applied-twice', '// HIT', [
    'unit uFx;',
    'interface',
    'type',
    '  TFoo = class',
    '    FSum: Double;',
    '    procedure P(X: Integer; S: string);',
    '  end;',
    'implementation',
    'procedure TFoo.P(X: Integer; S: string);',
    'var',
    '  T: Integer;',
    'begin',
    '  T:= T + X + T;  // HIT',
    '  FSum:= FSum + X - 1 + FSum;  // HIT',
    '  T:= T - X - T;',
    '  Inc(T, T + X);  // HIT',
    '  Inc(T, X + T);  // HIT',
    '  Dec(T, T + X);',
    '  T:= T + T + X;',
    '  T:= T + 1 + T;',
    '  Inc(T, T + 1);',
    '  Inc(T, T);',
    '  Inc(T, X - T);',
    '  T:= T + X;',
    '  T:= X + T + X;',
    '  T:= T * X * T;',
    '  S:= S + '','' + S;',
    '  Z:= Z + X + Z;',
    '  var N: Int64:= 0;',
    '  N:= N + X + N;  // HIT',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210OperandTwiceTest);

end.
