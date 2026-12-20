unit DLT.V210rulemod.PlusOneCompare;

/// <summary>Tests of comparison-plus-one.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210PlusOneCompareTest = class
  public
    /// <summary>A +1 / -1 the operator can carry is reported on proven whole numbers; floats and unknown types are silent.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>Only the hits proven equal are rewritten; the others and every other line stay as they are.</summary>
    [Test] procedure FixRewritesProvenHits;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: comparison-plus-one
procedure TDLV210PlusOneCompareTest.HitsAndNegatives;
begin
  TModernFixture.Check('comparison-plus-one', [
    'unit uFx;',
    'interface',
    'implementation',
    'function Unknown(V: Variant): Variant;',
    'begin',
    '  Result:= V;',
    'end;',
    'procedure P(X, Y: Integer; B: Byte; D: Double; const S: string; V: Variant);',
    'var',
    '  T: Boolean;',
    'begin',
    '  T:= X >= Y + 1;  // HIT',
    '  T:= X <= Y - 1;  // HIT',
    '  T:= X < Y + 1;  // HIT',
    '  T:= X > Y - 1;  // HIT',
    '  T:= X + 1 <= Y;  // HIT',
    '  T:= X - 1 >= Y;  // HIT',
    '  T:= 1 + X <= Y;  // HIT',
    '  while X <= Length(S) - 1 do Inc(X);  // HIT',
    '  T:= X > Y + 1;',
    '  T:= X < Y - 1;',
    '  T:= X >= Y + 2;',
    '  T:= (X + 1 <= Length(S)) and (S[X + 1] = ''a'');',
    '  T:= X = Y + 1;',
    '  T:= D >= Y + 1;',
    '  T:= X >= D + 1;',
    '  T:= X >= Unknown(V) + 1;',
    '  for X:= 0 to Length(S) - 1 do T:= False;',
    'end;',
    'end.'], False, False);
end;
procedure TDLV210PlusOneCompareTest.FixRewritesProvenHits;
begin
  TModernFixture.CheckFix('comparison-plus-one', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(X, Y: Integer; B: Byte; U: UInt64; const S: string);',
    'var',
    '  T: Boolean;',
    'begin',
    '  while X <= Length(S) - 1 do Inc(X);',
    '  T:= (X + Y >= 0) and (X >= B + 1);',
    '  T:= B + 1 <= X;',
    '  T:= X >= Y + 1;',
    '  T:= U <= Length(S) - 1;',
    '  T:= X <= Length(S) { count } - 1;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(X, Y: Integer; B: Byte; U: UInt64; const S: string);',
    'var',
    '  T: Boolean;',
    'begin',
    '  while X < Length(S) do Inc(X);',
    '  T:= (X + Y >= 0) and (X > B);',
    '  T:= B < X;',
    '  T:= X >= Y + 1;',
    '  T:= U <= Length(S) - 1;',
    '  T:= X <= Length(S) { count } - 1;',
    'end;',
    'end.'], False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210PlusOneCompareTest);

end.
