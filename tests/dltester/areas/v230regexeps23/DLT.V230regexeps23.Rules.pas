unit DLT.V230regexeps23.Rules;

/// <summary>Tests of the 2.3 rules regex-class-suspicious-range and epsilon-too-small.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230regexeps23')]
  TDLV230RegexEpsTest = class
  public
    /// <summary>regex-class-suspicious-range: [A-z], [a-Z], [+-.] and [0-z] in a TRegEx literal are reported; [A-Za-z], an escaped hyphen, a trailing hyphen, [!-~] and a non-regex string are silent.</summary>
    [Test] procedure SuspiciousRange;
    /// <summary>Control: a range-free regex file is silent for the rule.</summary>
    [Test] procedure SuspiciousRangeControlSilent;
    /// <summary>epsilon-too-small: Abs(A - B) against MinDouble, 5E-324 and 1E-300 (both operand orders) is reported; 1E-9, Abs(A) and a non-difference are silent.</summary>
    [Test] procedure EpsilonTooSmall;
    /// <summary>Control: a sane tolerance file is silent for the rule.</summary>
    [Test] procedure EpsilonControlSilent;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: regex-class-suspicious-range
procedure TDLV230RegexEpsTest.SuspiciousRange;
begin
  TRuleTextFixture.Check('regex-class-suspicious-range', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.RegularExpressions;',
    'procedure P;',
    'begin',
    '  TRegEx.IsMatch(S, ''[A-z]+'');  // HIT',
    '  TRegEx.IsMatch(S, ''x[a-Z]'');  // HIT',
    '  TRegEx.IsMatch(S, ''[+-.]'');  // HIT',
    '  TRegEx.IsMatch(S, ''[0-z]'');  // HIT',
    '  TRegEx.IsMatch(S, ''[A-Za-z0-9_]'');',
    '  TRegEx.IsMatch(S, ''[\w\-.]'');',
    '  TRegEx.IsMatch(S, ''[a-z-]'');',
    '  TRegEx.IsMatch(S, ''[!-~]'');',
    '  TRegEx.IsMatch(S, ''\[A-z\]'');',
    '  Foo(''[A-z]'');',
    'end;',
    'end.']);
end;

// control: the same shape without a bad range
procedure TDLV230RegexEpsTest.SuspiciousRangeControlSilent;
begin
  TRuleTextFixture.CheckSilent('regex-class-suspicious-range', [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.RegularExpressions;',
    'procedure P;',
    'begin',
    '  TRegEx.IsMatch(S, ''[A-Za-z]+'');',
    'end;',
    'end.']);
end;

// positive-control: epsilon-too-small
procedure TDLV230RegexEpsTest.EpsilonTooSmall;
begin
  TRuleTextFixture.Check('epsilon-too-small', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: Double);',
    'begin',
    '  if Abs(A - B) < MinDouble then Exit;  // HIT',
    '  if Abs(A - B) <= 5E-324 then Exit;  // HIT',
    '  if Abs(A - B) < 1E-300 then Exit;  // HIT',
    '  if MinDouble > Abs(A - B) then Exit;  // HIT',
    '  if Abs(A - B) < 1E-9 then Exit;',
    '  if Abs(A) < MinDouble then Exit;',
    '  if Abs(A - B) < 0.001 then Exit;',
    'end;',
    'end.']);
end;

// control: a sane tolerance
procedure TDLV230RegexEpsTest.EpsilonControlSilent;
begin
  TRuleTextFixture.CheckSilent('epsilon-too-small', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: Double);',
    'begin',
    '  if Abs(A - B) < 1E-9 then Exit;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230RegexEpsTest);

end.
