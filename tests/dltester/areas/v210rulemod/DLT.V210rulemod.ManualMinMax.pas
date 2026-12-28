unit DLT.V210rulemod.ManualMinMax;

/// <summary>Tests of manual-min-max.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210ManualMinMaxTest = class
  public
    /// <summary>Min, Max and EnsureRange written as an if are reported once; strings, other targets and unrelated branches are silent.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>Only the hits proven equal are rewritten; the others and every other line stay as they are.</summary>
    [Test] procedure FixRewritesProvenHits;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: manual-min-max
procedure TDLV210ManualMinMaxTest.HitsAndNegatives;
begin
  TModernFixture.Check('manual-min-max', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(X, Lo, Hi, A, B, R: Integer; D: Double; S, T: string);',
    'begin',
    '  if X > Hi then X:= Hi;  // HIT',
    '  if X < Lo then begin X:= Lo; end;  // HIT',
    '  if Hi < X then X:= Hi;  // HIT',
    '  if A > B then R:= A else R:= B;  // HIT',
    '  if A <= B then R:= A else R:= B;  // HIT',
    '  R:= if A > B then A else B;  // HIT',
    '  if D < 0 then D:= 0;  // HIT',
    '  if X > Hi then X:= Hi else if X < Lo then X:= Lo;  // HIT',
    '  if X < Lo then R:= Lo else if X > Hi then R:= Hi else R:= X;  // HIT',
    '  R:= if X < Lo then Lo else if X > Hi then Hi else X;  // HIT',
    '  if X > Hi then X:= Lo;',
    '  if X > Hi then R:= Hi;',
    '  if S > T then S:= T;',
    '  if A > B then R:= A else X:= B;',
    '  if A > B then R:= A else R:= R + B;',
    '  if X = Hi then X:= Lo;',
    '  if X > Hi then begin X:= Hi; Inc(R); end;',
    'end;',
    'end.'], False, False);
end;
procedure TDLV210ManualMinMaxTest.FixRewritesProvenHits;
begin
  TModernFixture.CheckFix('manual-min-max', [
    'unit uFx;',
    'interface',
    'implementation',
    'uses',
    '  System.SysUtils;',
    'procedure P(X, A, B: Integer; L: Int64; D: Double);',
    'var',
    '  R: Integer;',
    'begin',
    '  if X > A then X:= A;',
    '  if A > B then',
    '    R:= A',
    '  else',
    '    R:= B;',
    '  R:= if A < B then A else B;',
    '  if X > 100 then X:= 100 else if X < 0 then X:= 0;',
    '  if X > A then X:= A else if X < B then X:= B;',
    '  if X > 0 then X:= 0 else if X < 100 then X:= 100;',
    '  if D > 1 then D:= 1;',
    '  if L > X then L:= X;',
    '  if X > A then { keep } X:= A;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'implementation',
    'uses',
    '  System.Math,',
    '  System.SysUtils;',
    'procedure P(X, A, B: Integer; L: Int64; D: Double);',
    'var',
    '  R: Integer;',
    'begin',
    '  X:= System.Math.Min(X, A);',
    '  R:= System.Math.Max(B, A);',
    '  R:= System.Math.Min(B, A);',
    '  X:= System.Math.EnsureRange(X, 0, 100);',
    '  if X > A then X:= A else if X < B then X:= B;',
    '  if X > 0 then X:= 0 else if X < 100 then X:= 100;',
    '  if D > 1 then D:= 1;',
    '  if L > X then L:= X;',
    '  if X > A then { keep } X:= A;',
    'end;',
    'end.'], False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210ManualMinMaxTest);

end.
