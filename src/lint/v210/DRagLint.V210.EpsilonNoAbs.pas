unit DRagLint.V210.EpsilonNoAbs;

{ Rule epsilon-compare-without-abs. `(A - B) < Eps` is also True when A is far BELOW B: an equality test with a
  tolerance needs Abs(A - B). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a plain difference compared with a tiny tolerance.</summary>
  RULE_EPSILON_WITHOUT_ABS = 'epsilon-compare-without-abs';

/// <summary>Finds `(A - B) &lt; Eps` (also &lt;=, and Eps on the left) without Abs.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per comparison. Eps is a real constant above 0 and at most 0.01, or a name that says epsilon.
/// Silent when the code already orders the operands: a condition around the test compares the same two values, the
/// difference is a range (max - min, high - low, until ..), a fraction (X - Trunc(X)) or elapsed time.</returns>
/// <remarks>
/// The opposite test `(A - B) &gt; Eps` is a common one-sided check and is never reported.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V210.BugShapes.BuildRules (DRagLint.V210.BugShapes.pas)</para>
/// <para>Calls: DRagLint.V210.BugShape.Support.TBugShapeUnit.Finding, DRagLint.V210.BugShape.Support.TBugShapeUnit.Key, DRagLint.V210.BugShape.Support.TBugShapeUnit.Nodes, DRagLint.V210.BugShape.Support.TBugShapeUnit.Op, DRagLint.V210.BugShape.Support.TBugShapeUnit.Strip, DRagLint.V210.BugShape.Support.TBugShapeUnit.Text, DRagLint.V210.EpsilonNoAbs.IsEpsilon, DRagLint.V210.EpsilonNoAbs.IsGuarded, DRagLint.V210.EpsilonNoAbs.IsOrdered, System.StrUtils.MatchStr, System.SysUtils.Format/2, System.SysUtils.TStringHelper.EndsWith/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
/// <para>Returns: nil</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 18 lines (full implementation)</para>
/// <seealso cref="DRagLint.V210.BugShape.Support.TBugShapeUnit.Finding"/>
/// <seealso cref="DRagLint.V210.BugShape.Support.TBugShapeUnit.Key"/>
/// <seealso cref="DRagLint.V210.BugShape.Support.TBugShapeUnit.Nodes"/>
/// <seealso cref="DRagLint.V210.BugShape.Support.TBugShapeUnit.Op"/>
/// <seealso cref="DRagLint.V210.BugShape.Support.TBugShapeUnit.Strip"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckEpsilonNoAbs(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  MAX_EPSILON = 0.01;
  EPSILON_NAMES: array[0..1] of string = ('eps', 'ceps');
  { a word in an operand that makes the sign of the difference known, or the difference no equality test }
  ORDERED_WORDS: array[0..26] of string = ('abs(', 'max', 'min', 'high', 'low', 'upper', 'lower', 'right', 'left', 'end',
    'start', 'stop', 'first', 'last', 'top', 'bottom', 'trunc(', 'int(', 'floor(', 'ceil(', 'now', 'time', 'tick', 'date',
    'prev', 'old', 'sqrt(');
  CONDITION_OWNERS: array[0..3] of string = ('if', 'ifElse', 'while', 'exprBinary');
  MSG = '%s is also True when %s is far below %s. Compare the size of the difference: Abs(%s) %s %s';

function IsEpsilon(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
var
  LValue: Extended;
begin
  var LText: string:= AUnit.Key(ANode);
  if AUnit.ConstValue(ANode, LValue) then Exit((LValue > 0) and (LValue <= MAX_EPSILON));
  Result:= MatchStr(ANode.NodeType, ['identifier', 'exprDot']) and (MatchStr(LText, EPSILON_NAMES) or LText.Contains('epsilon'));
end;

function IsOrdered(AUnit: TBugShapeUnit; const AOperand: TTSNode): Boolean;
var
  LValue: Extended;
begin
  var LText: string:= AUnit.Key(AOperand);
  Result:= AUnit.ConstValue(AOperand, LValue) or MatchStr(LText, ['hi', 'lo']);
  for var LWord: string in ORDERED_WORDS do Result:= Result or LText.Contains(LWord);
end;

{ True when a condition around ATest also compares the two operands, or tests the same difference again. }
function IsGuarded(AUnit: TBugShapeUnit; const ATest: TTSNode; const ALeft, ARight: string): Boolean;
begin
  Result:= False;
  var LOwner: TTSNode:= ATest.Parent;
  while not LOwner.IsNull do
  begin
    if LOwner.NodeType = 'repeat' then Exit(True);
    if MatchStr(LOwner.NodeType, CONDITION_OWNERS) then
    begin
      var LText: string:= AUnit.Key(if LOwner.NodeType = 'exprBinary' then LOwner else LOwner.ChildByField('condition'));
      LText:= LText.Replace(AUnit.Key(ATest), '');
      for var LSign: string in ['<', '>', '<=', '>='] do
        if LText.Contains(ALeft + LSign + ARight) or LText.Contains(ARight + LSign + ALeft) then Exit(True);
      if LText.Contains(ALeft + '-' + ARight) or LText.Contains(ARight + '-' + ALeft) then Exit(True);
    end;
    LOwner:= LOwner.Parent;
  end;
end;

function CheckEpsilonNoAbs(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('exprBinary') do
  begin
    var LOp: string:= TBugShapeUnit.Op(LNode);
    var LBelow: Boolean:= MatchStr(LOp, ['kLt', 'kLte']);
    if (not LBelow) and not MatchStr(LOp, ['kGt', 'kGte']) then Continue;
    var LDiff: TTSNode:= TBugShapeUnit.Strip(LNode.ChildByField(if LBelow then 'lhs' else 'rhs'));
    var LEps: TTSNode:= TBugShapeUnit.Strip(LNode.ChildByField(if LBelow then 'rhs' else 'lhs'));
    if LDiff.IsNull or LEps.IsNull or (LDiff.NodeType <> 'exprBinary') or (TBugShapeUnit.Op(LDiff) <> 'kSub') then Continue;
    var LLeft: TTSNode:= LDiff.ChildByField('lhs');
    var LRight: TTSNode:= LDiff.ChildByField('rhs');
    if IsEpsilon(AUnit, LEps) and not (IsOrdered(AUnit, LLeft) or IsOrdered(AUnit, LRight))
        and not IsGuarded(AUnit, LNode, AUnit.Key(LLeft), AUnit.Key(LRight)) then
      Result:= Result + [AUnit.Finding(RULE_EPSILON_WITHOUT_ABS, LNode, Format(MSG, [AUnit.Text(LNode), AUnit.Text(LLeft),
        AUnit.Text(LRight), AUnit.Text(LDiff), if LOp.EndsWith('e') then '<=' else '<', AUnit.Text(LEps)]))];
  end;
end;

end.
