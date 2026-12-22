unit DLT.V210n17.Rules;

/// <summary>Tests of the Sonar rules S135 and S7735: one fixture per rule with hit lines and silent lines.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210n17')]
  TDLV210N17Test = class
  public
    /// <summary>multiple-loop-jumps (S135): a loop with two or more Break or Continue statements is reported on the
    /// loop, for every loop kind; one jump, Exit however often, none, jumps of an inner loop and a name behind a dot are silent.</summary>
    [Test] procedure MultipleLoopJumps;
    /// <summary>S7735 is covered by negated-condition-with-else: `if not A then X else Y` is reported; no else, an else-if,
    /// an and/or condition and a plain condition are silent.</summary>
    [Test] procedure NegatedConditionWithElse;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: multiple-loop-jumps
procedure TDLV210N17Test.MultipleLoopJumps;
begin
  TRuleTextFixture.Check('multiple-loop-jumps', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: Boolean; L: TList);',
    'var',
    '  I: Integer;',
    '  X: TObject;',
    'begin',
    '  for I:= 1 to 9 do  // HIT',
    '  begin',
    '    Foo;',
    '    if A then Continue;',
    '    if B then Break;',
    '  end;',
    '  while A do  // HIT',
    '  begin',
    '    Foo;',
    '    if B then Continue;',
    '    Break;',
    '  end;',
    '  repeat  // HIT',
    '    Foo;',
    '    if A then Break;',
    '    if B then Continue;',
    '  until A;',
    '  for X in L do  // HIT',
    '  begin',
    '    Foo;',
    '    if A then Break;',
    '    if B then Break;',
    '  end;',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Break;',
    '  end;',
    '  for I:= 1 to 9 do',
    '    Foo;',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Exit;',
    '    if B then Exit(1);',
    '    if A then Break;',
    '  end;',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Break;',
    '    while B do  // HIT',
    '    begin',
    '      Foo;',
    '      if A then Break;',
    '      if A then Continue;',
    '    end;',
    '  end;',
    '  for I:= 1 to 9 do',
    '  begin',
    '    if A then Obj.Exit;',
    '    if B then Obj.Break;',
    '  end;',
    'end;',
    'end.']);
end;

// positive-control: negated-condition-with-else
procedure TDLV210N17Test.NegatedConditionWithElse;
begin
  TRuleTextFixture.Check('negated-condition-with-else', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: Boolean);',
    'begin',
    '  if not A then  // HIT',
    '    X',
    '  else',
    '    Y;',
    '  if not A then',
    '    X;',
    '  if not A then',
    '    X',
    '  else if B then',
    '    Y;',
    '  if (not A) and B then',
    '    X',
    '  else',
    '    Y;',
    '  if A then',
    '    X',
    '  else',
    '    Y;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210N17Test);

end.
