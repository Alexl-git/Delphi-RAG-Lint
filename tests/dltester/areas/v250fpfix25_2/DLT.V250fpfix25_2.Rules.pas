unit DLT.V250fpfix25_2.Rules;

/// <summary>Tests of the FPFIX25-2 false-positive fixes. Each test pairs the silent shape with a positive control that still fires.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v250fpfix25_2')]
  TDLV250Fpfix252Test = class
  public
    /// <summary>multiple-loop-jumps: plain assignments between the leading guard clauses do not end the filter chain; a guard after real work still counts.</summary>
    [Test] procedure LoopJumpsGuardChainWithAssignments;
    /// <summary>case-same-branches: an arm whose body equals the else body is a listed enum member, silent; two arms equal to each other but not to else are reported.</summary>
    [Test] procedure CaseSameBranchesEqualToElse;
    /// <summary>misleading-indentation: the if that sits left of its aligned neighbours is blamed, not the aligned statement; the classic shape still blames the over-indented statement.</summary>
    [Test] procedure MisleadingIndentationBlamesTheIf;
    /// <summary>value-param-assigned: normalise / clamp / default of a parameter in the leading statements is silent; a later assignment, or a branch that does more than assign, still fires.</summary>
    [Test] procedure ValueParamEntryNormalise;
    /// <summary>var-param-never-written: a call on a member of a member of the var record (C.Sb.Append) is no read-only use; a plain read still fires.</summary>
    [Test] procedure VarParamWritesThroughMember;
    /// <summary>absolute-overlay: Single over Cardinal is a bit reinterpretation, silent; a String over an Integer still fires.</summary>
    [Test] procedure AbsoluteOverlayEqualSizeNumeric;
    /// <summary>managed-result-read-first: Result := Result + .. in a string function is silent; reading Result in a condition first still fires.</summary>
    [Test] procedure ManagedResultStringAccumulate;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  UNIT_OTHER: array[0..3] of string = ('unit uOther;', 'interface', 'implementation', 'end.');

procedure TDLV250Fpfix252Test.LoopJumpsGuardChainWithAssignments;
begin
  TRuleTextFixture.Check('multiple-loop-jumps', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A: Boolean; L: TList; S: string);',
    'var',
    '  X, C: Integer;',
    'begin',
    '  for X in L do',
    '  begin',
    '    C:= Pos(S, S);',
    '    if C < 2 then Continue;',
    '    S:= Copy(S, C, 9);',
    '    // a comment between',
    '    if A then Continue;',
    '    Foo;',
    '  end;',
    '  for X in L do  // HIT',
    '  begin',
    '    C:= Pos(S, S);',
    '    if C < 2 then Continue;',
    '    Foo;',
    '    if A then Break;',
    '    if C > 5 then Continue;',
    '  end;',
    'end;',
    'end.']);
end;

procedure TDLV250Fpfix252Test.CaseSameBranchesEqualToElse;
begin
  TRuleTextFixture.Check('case-same-branches', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'type TLv = (lA, lB, lC, lD);',
    'function F(L: TLv): Integer;',
    'begin',
    '  case L of',
    '    lA: begin Result:= 7; Exit; end;',
    '    lB: Result:= 3;',
    '    lC: begin Result:= 7; Exit; end;',
    '  else begin Result:= 7; Exit; end;',
    '  end;',
    'end;',
    'function G(L: TLv): Integer;',
    'begin',
    '  case L of',
    '    lA: begin Result:= 3; Exit; end;',
    '    lB: begin Result:= 3; Exit; end;  // HIT',
    '  else Result:= 7;',
    '  end;',
    'end;',
    'end.']);
end;

procedure TDLV250Fpfix252Test.MisleadingIndentationBlamesTheIf;
begin
  TRuleTextFixture.Check('misleading-indentation', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A: Boolean);',
    'begin',
    '  Foo;',
    '  Bar;',
    'if A then Baz;  // HIT',  { 2.8: one space less is a slip of the hand, so two }
    '  Qux;',
    'end;',
    'procedure Q(A: Boolean);',
    'begin',
    '  Foo;',
    '  if A then',
    '    Baz;',
    '    Qux;  // HIT',
    'end;',
    'end.']);
end;

procedure TDLV250Fpfix252Test.ValueParamEntryNormalise;
begin
  TRuleTextFixture.Check('value-param-assigned', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure A(P: Integer);',
    'begin',
    '  if P < 0 then P:= 0;',
    '  Foo(P);',
    'end;',
    'procedure B(P: Integer);',
    'begin',
    '  Foo(P);',
    '  P:= P + 1;  // HIT',
    '  Foo(P);',
    'end;',
    'procedure C(P: Integer);',
    'begin',
    '  Foo;',
    '  if P < 0 then P:= 0;  // HIT',
    'end;',
    'procedure D(A: Integer; Msg: string);',
    'begin',
    '  if A = 1 then',
    '  begin',
    '    Foo;',
    '    Msg:= ''x'';  // HIT',
    '  end;',
    'end;',
    'end.'], UNIT_OTHER);
end;

procedure TDLV250Fpfix252Test.VarParamWritesThroughMember;
begin
  TRuleTextFixture.Check('var-param-never-written', '// HIT', [
    'unit uFx;',
    'interface',
    'type',
    '  TCtx = record',
    '    Sb: TStringBuilder;',
    '    N: Integer;',
    '  end;',
    'procedure F(var C: TCtx);',
    'procedure G(var N: Integer);',
    'implementation',
    'procedure F(var C: TCtx);',
    'begin',
    '  C.Sb.Append(''x'');',
    'end;',
    'procedure G(var N: Integer);  // HIT',
    'var',
    '  X: Integer;',
    'begin',
    '  X:= N + 1;',
    'end;',
    'end.'], UNIT_OTHER);
end;

procedure TDLV250Fpfix252Test.AbsoluteOverlayEqualSizeNumeric;
begin
  TRuleTextFixture.Check('absolute-overlay', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P;',
    'var',
    '  S: Single;',
    '  C: Cardinal absolute S;',
    '  I: Integer;',
    '  T: string absolute I;  // HIT',
    'begin',
    'end;',
    'end.'], UNIT_OTHER);
end;

procedure TDLV250Fpfix252Test.ManagedResultStringAccumulate;
begin
  TRuleTextFixture.Check('managed-result-read-first', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'function F: string;',
    'begin',
    '  Result:= Result + ''x'';',
    'end;',
    'function G: string;',
    'begin',
    '  if Result = '''' then Foo;  // HIT',
    '  Result:= ''a'';',
    'end;',
    'end.'], UNIT_OTHER);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250Fpfix252Test);

end.