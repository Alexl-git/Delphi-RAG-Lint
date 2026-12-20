unit DLT.V210rulesmall.Rules;

/// <summary>Tests of the last 2.1 research rules: one fixture per rule with hit lines and silent lines.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulesmall')]
  TDLV210RuleSmallTest = class
  public
    /// <summary>dangling-else: an else under the outer if is reported, also through a loop; an else under its own if, a
    /// bracketed inner if, one-line ifs and an else-if chain are silent.</summary>
    [Test] procedure DanglingElse;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: dangling-else
procedure TDLV210RuleSmallTest.DanglingElse;
begin
  TRuleTextFixture.Check('dangling-else', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B, C: Boolean);',
    'var',
    '  I: Integer;',
    'begin',
    '  if A then',
    '    if B then',
    '      X',
    '  else  // HIT',
    '    Y;',
    '  if A then',
    '    for I:= 1 to 2 do',
    '      if B then',
    '        X',
    '  else  // HIT',
    '    Y;',
    '  if A then',
    '    if B then',
    '      X',
    '    else',
    '      Y;',
    '  if A then',
    '  begin',
    '    if B then',
    '      X;',
    '  end',
    '  else',
    '    Y;',
    '  if A then if B then',
    '    X',
    '  else',
    '    Y;',
    '  if A then',
    '    X',
    '  else if B then',
    '    Y',
    '  else',
    '    Z;',
    '  if A then',
    '    if B then',
    '      X',
    '{$IFDEF LOGGING}',
    '    ; Log',
    '{$ENDIF}',
    '  else',
    '    Z;',
    '  if A then',
    '    if B then X else Y;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RuleSmallTest);

end.
