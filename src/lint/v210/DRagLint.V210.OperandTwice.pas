unit DRagLint.V210.OperandTwice;

{ Rule operand-applied-twice. A running total written out in full and then updated once more:
  `Total:= Total + X + Total`, `Inc(Total, Total + X)`. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: the updated variable is added to itself a second time.</summary>
  RULE_OPERAND_APPLIED_TWICE = 'operand-applied-twice';

/// <summary>Finds updates that apply the updated variable twice.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per assignment or Inc call. Silent when the variable is not proven numeric, when the two
/// copies stand side by side (`N:= N + N + X` is a doubling), and when every other term is a constant
/// (`Inc(I, I + 1)` steps to a child index), and when the copies cancel (`T:= T + X - T`, `Dec(T, T + X - Y)`, a way to
/// write an assignment).</returns>
function CheckOperandTwice(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  INC_ARGS = 2;
  MSG_ASSIGN = '%s is applied twice: the assignment starts from %0:s and then uses it again as an operand. ' +
    'Remove the second %0:s, or write the doubling as 2 * %0:s';
  MSG_INC = '%s is applied twice: %s already starts from %0:s and the amount contains %0:s again. Pass only the amount, ' +
    'or assign the new value';

type
  TTerm = record
    Node: TTSNode;
    Plus: Boolean;
  end;

{ The terms of a chain of + and -, parentheses left as one term. }
function Terms(const AExpr: TTSNode; APlus: Boolean): TArray<TTerm>;
var
  LTerm: TTerm;
begin
  var LOp: string:= if AExpr.NodeType = 'exprBinary' then TBugShapeUnit.Op(AExpr) else '';
  if MatchStr(LOp, ['kAdd', 'kSub']) then
    Exit(Terms(AExpr.ChildByField('lhs'), APlus) + Terms(AExpr.ChildByField('rhs'), LOp = 'kAdd'));
  LTerm.Node:= AExpr;
  LTerm.Plus:= APlus;
  Result:= [LTerm];
end;

function IsPlainName(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  Result:= (not ANode.IsNull) and ((ANode.NodeType = 'identifier') or (ANode.NodeType = 'exprDot'))
    and not AUnit.Key(ANode).Contains('(');
end;

function HasVariableTerm(AUnit: TBugShapeUnit; const ATerms: TArray<TTerm>; const AName: string): Boolean;
var
  LValue: Extended;
begin
  for var LTerm: TTerm in ATerms do
    if (AUnit.Key(LTerm.Node) <> AName) and not AUnit.ConstValue(LTerm.Node, LValue) then Exit(True);
  Result:= False;
end;

{ T:= T .. X .. T, with something between the first copy and a later one. }
function AssignedTwice(AUnit: TBugShapeUnit; const ATerms: TArray<TTerm>; const AName: string): Boolean;
begin
  Result:= False;
  if AUnit.Key(ATerms[0].Node) <> AName then Exit;
  var LGap: Boolean:= False;
  for var I: Integer:= 1 to High(ATerms) do
    if AUnit.Key(ATerms[I].Node) <> AName then LGap:= True
    else if LGap and ATerms[I].Plus then Exit(True);
end;

function AddedAgain(AUnit: TBugShapeUnit; const ATerms: TArray<TTerm>; const AName: string): Boolean;
begin
  for var LTerm: TTerm in ATerms do
    if LTerm.Plus and (AUnit.Key(LTerm.Node) = AName) then Exit(True);
  Result:= False;
end;

function CheckOperandTwice(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('assignment') do
  begin
    var LTarget: TTSNode:= LNode.ChildByField('lhs');
    if (TBugShapeUnit.Op(LNode) <> 'kAssign') or not IsPlainName(AUnit, LTarget) then Continue;
    var LTerms: TArray<TTerm>:= Terms(TBugShapeUnit.Strip(LNode.ChildByField('rhs')), True);
    if AssignedTwice(AUnit, LTerms, AUnit.Key(LTarget)) and HasVariableTerm(AUnit, LTerms, AUnit.Key(LTarget))
        and AUnit.IsNumber(LTarget) then
      Result:= Result + [AUnit.Finding(RULE_OPERAND_APPLIED_TWICE, LNode, Format(MSG_ASSIGN, [AUnit.Text(LTarget)]))];
  end;
  for var LNode: TTSNode in AUnit.Nodes('exprCall') do
  begin
    var LProc: TTSNode:= LNode.ChildByField('entity');
    if (AUnit.Key(LProc) <> 'inc') or (TBugShapeUnit.ArgCount(LNode) <> INC_ARGS) then Continue;
    var LTarget: TTSNode:= TBugShapeUnit.Arg(LNode, 0);
    var LTerms: TArray<TTerm>:= Terms(TBugShapeUnit.Strip(TBugShapeUnit.Arg(LNode, 1)), True);
    if IsPlainName(AUnit, LTarget) and AddedAgain(AUnit, LTerms, AUnit.Key(LTarget))
        and HasVariableTerm(AUnit, LTerms, AUnit.Key(LTarget)) and AUnit.IsNumber(LTarget) then
      Result:= Result + [AUnit.Finding(RULE_OPERAND_APPLIED_TWICE, LNode, Format(MSG_INC, [AUnit.Text(LTarget), AUnit.Text(LProc)]))];
  end;
end;

end.
