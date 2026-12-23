unit DLT.V230idxbound23.Rules;

/// <summary>Tests of the 2.3 rule index-before-bounds-check: in one and/or chain an element access A[I] comes before the
/// test that bounds I.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230idxbound23')]
  TDLV230IdxBoundTest = class
  public
    /// <summary>The three bound shapes (Length, High, Count) after the access are reported, also with the operands swapped,
    /// with the access on the right of its comparison, with or, and in a longer left-nested chain.</summary>
    [Test] procedure BoundAfterAccessFires;
    /// <summary>Controls: bound first, another index variable, another array and a bound that is not a bound of the
    /// array are silent.</summary>
    [Test] procedure CheckFirstAndUnrelatedAreSilent;
    /// <summary>2.4 IDXBOUND24: the idiom (S[I] = c) and (I < Length(S)) and (S[I + 1] = d), where the bound guards the NEXT
    /// element, is silent; the two-operand access-before-bound control in the same unit still fires.</summary>
    [Test] procedure BoundGuardingNextElementIsSilent;
    /// <summary>Control: the rule is OFF by default and listed by rules --json.</summary>
    [Test] procedure RuleIsListed;
  end;

implementation

uses
  System.SysUtils,
  DLT.V210ruletext.Common,
  DLT.WorkDir,
  DLT.Engine;

const
  HIT = '// HIT';
  RULE_ROW_CHARS = 400;

// positive-control: index-before-bounds-check
procedure TDLV230IdxBoundTest.BoundAfterAccessFires;
begin
  TRuleTextFixture.Check('index-before-bounds-check', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A: TArray<Integer>; L: TList<Integer>; I: Integer);',
    'begin',
    '  if (A[I] > 0) and (I < Length(A)) then Exit;  // HIT',
    '  if (A[I] > 0) and (I <= High(A)) then Exit;  // HIT',
    '  if (L[I] > 0) and (I < L.Count) then Exit;  // HIT',
    '  if (A[I] = 0) or (Length(A) <= I) then Exit;  // HIT',
    '  if (0 < A[I]) and (I < Length(A)) then Exit;  // HIT',
    '  if (A[I] > 0) and (A[0] = 1) and (I < Length(A)) then Exit;  // HIT',
    'end;',
    'end.']);
end;

// positive-control: index-before-bounds-check
procedure TDLV230IdxBoundTest.CheckFirstAndUnrelatedAreSilent;
begin
  TRuleTextFixture.CheckSilent('index-before-bounds-check', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B: TArray<Integer>; I, J: Integer);',
    'begin',
    '  if (I < Length(A)) and (A[I] > 0) then Exit;',
    '  if (I >= Length(A)) or (A[I] > 0) then Exit;',
    '  if (I < Length(A)) and (A[I] > 0) and (A[0] = 1) then Exit;',
    '  if (A[J] > 0) and (I < Length(A)) then Exit;',
    '  if (A[I] > 0) and (I < Length(B)) then Exit;',
    '  if (A[I] > 0) and (I < J) then Exit;',
    'end;',
    'end.']);
end;

// positive-control: index-before-bounds-check
procedure TDLV230IdxBoundTest.BoundGuardingNextElementIsSilent;
begin
  TRuleTextFixture.Check('index-before-bounds-check', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(S: string; A: TArray<Integer>; I: Integer);',
    'begin',
    '  if (S[I] = ''a'') and (I < Length(S)) and (S[I + 1] = ''b'') then Exit;',
    '  if (S[I] = ''a'') and (I <= High(S)) and (S[I + 1] = ''b'') then Exit;',
    '  if (A[I] = 0) or (I >= Length(A)) or (A[I + 1] = 0) then Exit;',
    '  if (A[I] > 0) and (I < Length(A)) then Exit;  // HIT',
    'end;',
    'end.']);
end;

procedure TDLV230IdxBoundTest.RuleIsListed;
begin
  var LDir: string:= TDLWorkDir.New('v230idxbound23');
  try
    var LRun: TDLRunResult:= TDLEngine.Run(['rules', '--json'], LDir);
    var LAt: Integer:= LRun.StdOut.IndexOf('"index-before-bounds-check"');
    Assert.IsTrue(LAt >= 0, 'rules --json lists index-before-bounds-check');
    var LTail: string:= LRun.StdOut.Substring(LAt, RULE_ROW_CHARS);
    Assert.IsTrue(LTail.Contains('"default_enabled":false'), 'OFF by default: ' + LTail);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230IdxBoundTest);

end.
