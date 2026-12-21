unit DRagLint.V210.PlusOneCompare;

{ Rule comparison-plus-one. `X >= Y + 1` on whole numbers says `X > Y`: the operator can carry the one. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a comparison with +1 / -1 that another operator expresses without it.</summary>
  RULE_COMPARISON_PLUS_ONE = 'comparison-plus-one';

/// <summary>Finds whole-number comparisons whose +1 or -1 folds into the operator.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per comparison. Silent unless both sides are proven whole numbers, and when the
/// statement writes the same sum again. Fixable only when the sum cannot
/// wrap: the other term is Length() or a Byte / Word / ShortInt / SmallInt local.</returns>
function CheckPlusOneCompare(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';
  N_BINARY = 'exprBinary';
  N_CALL = 'exprCall';
  LENGTH_NAME = 'length';
  OP_LESS = 'kLt';
  OP_LESS_EQUAL = 'kLte';
  OP_GREATER = 'kGt';
  OP_GREATER_EQUAL = 'kGte';
  OP_ADD = 'kAdd';
  OP_SUB = 'kSub';
  ONE = '1';
  WHOLE_TYPES: array[0..14] of string = ('integer', 'int64', 'cardinal', 'word', 'byte', 'smallint', 'shortint', 'longint',
    'longword', 'nativeint', 'nativeuint', 'uint64', 'fixedint', 'fixeduint', 'dword');
  NARROW_TYPES: array[0..3] of string = ('byte', 'word', 'shortint', 'smallint');
  SIGNED_OR_SMALL: array[0..7] of string = ('integer', 'int64', 'longint', 'fixedint', 'byte', 'word', 'shortint', 'smallint');
  WHOLE_CALLS: array[0..3] of string = (LENGTH_NAME, 'ord', 'pos', 'sizeof');
  MSG = '%s says %s on whole numbers: the operator can carry the %s';

{ True when the expression is a whole number for certain. }
function IsWhole(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
var
  LValue: Extended;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if AUnit.ConstValue(LNode, LValue) then Exit(Frac(LValue) = 0);
  if (LNode.NodeType = N_BINARY) and MatchStr(TBugShapeUnit.Op(LNode), [OP_ADD, OP_SUB, 'kMul', 'kDiv', 'kMod']) then
    Exit(IsWhole(AUnit, LNode.ChildByField(F_LEFT)) and IsWhole(AUnit, LNode.ChildByField(F_RIGHT)));
  Result:= MatchText(AUnit.TypeOf(LNode), WHOLE_TYPES)
    or ((LNode.NodeType = N_CALL) and MatchStr(AUnit.Key(LNode.ChildByField('entity')), WHOLE_CALLS));
end;

{ Splits `E + 1`, `1 + E` or `E - 1` into E and the sign of the one; 0 for anything else. }
function OneOff(AUnit: TBugShapeUnit; const ANode: TTSNode; out ATerm: TTSNode): Integer;
begin
  Result:= 0;
  ATerm:= Default(TTSNode);
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull or (LNode.NodeType <> N_BINARY) then Exit;
  var LOp: string:= TBugShapeUnit.Op(LNode);
  if (LOp <> OP_ADD) and (LOp <> OP_SUB) then Exit;
  var LLeft: TTSNode:= LNode.ChildByField(F_LEFT);
  var LRight: TTSNode:= LNode.ChildByField(F_RIGHT);
  if AUnit.Key(LRight) = ONE then
  begin
    ATerm:= LLeft;
    Result:= if LOp = OP_ADD then 1 else -1;
  end
  else if (LOp = OP_ADD) and (AUnit.Key(LLeft) = ONE) then
  begin
    ATerm:= LRight;
    Result:= 1;
  end;
end;

{ Operator of `L op (E + ASign)` without the one; '' when the one does not fold. }
function Folded(const AOp: string; ASign: Integer): string;
begin
  Result:= '';
  if ASign > 0 then
  begin
    if AOp = OP_GREATER_EQUAL then Result:= '>'
    else if AOp = OP_LESS then Result:= '<=';
  end
  else if ASign < 0 then
  begin
    if AOp = OP_LESS_EQUAL then Result:= '<'
    else if AOp = OP_GREATER then Result:= '>=';
  end;
end;

{ The operator seen from the other side: A < B is B > A. '' for an operator that is no ordering. }
function Mirrored(const AOp: string): string;
begin
  if AOp = OP_LESS then Result:= OP_GREATER
  else if AOp = OP_LESS_EQUAL then Result:= OP_GREATER_EQUAL
  else if AOp = OP_GREATER then Result:= OP_LESS
  else if AOp = OP_GREATER_EQUAL then Result:= OP_LESS_EQUAL
  else Result:= '';
end;

{ True when ATerm +/- 1 cannot leave its type. }
function CannotWrap(AUnit: TBugShapeUnit; const ATerm: TTSNode): Boolean;
begin
  Result:= ((ATerm.NodeType = N_CALL) and (AUnit.Key(ATerm.ChildByField('entity')) = LENGTH_NAME))
    or (TModern.IsName(ATerm) and MatchText(AUnit.LocalType(ATerm), NARROW_TYPES));
end;

{ True when comparing AOther with the bare term keeps the signedness: a constant or a signed / small local. }
function ComparesAlike(AUnit: TBugShapeUnit; const AOther: TTSNode): Boolean;
var
  LValue: Extended;
begin
  Result:= AUnit.ConstValue(AOther, LValue) or (TModern.IsName(AOther) and MatchText(AUnit.LocalType(AOther), SIGNED_OR_SMALL));
end;

{ True when the statement around ANode writes ASum a second time: `if (I + 1 <= Length(S)) and (S[I + 1] = C)` tests the very
  index it reads, and folding the one would hide that. }
function IsRepeated(AUnit: TBugShapeUnit; const ANode, ASum: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and StartsStr('expr', LUp.NodeType) do LUp:= LUp.Parent;
  if LUp.IsNull then Exit(False);
  var LText: string:= AUnit.Key(LUp);
  var LSum: string:= AUnit.Key(TBugShapeUnit.Strip(ASum));
  Result:= PosEx(LSum, LText, Pos(LSum, LText) + Length(LSum)) > 0;
end;

{ The hit of one comparison; False when the one does not fold or a side is not proven whole. }
function ReadComparison(AUnit: TBugShapeUnit; const ANode: TTSNode; out AHit: TModernHit): Boolean;
var
  LTerm: TTSNode;
begin
  AHit:= Default(TModernHit);
  Result:= False;
  var LOp: string:= TBugShapeUnit.Op(ANode);
  if Mirrored(LOp) = '' then Exit;
  var LLeft: TTSNode:= ANode.ChildByField(F_LEFT);
  var LOther: TTSNode:= LLeft;
  var LSign: Integer:= OneOff(AUnit, ANode.ChildByField(F_RIGHT), LTerm);
  var LNewOp: string:= Folded(LOp, LSign);
  var LOnLeft: Boolean:= LNewOp = '';
  if LOnLeft then
  begin
    LOther:= ANode.ChildByField(F_RIGHT);
    LSign:= OneOff(AUnit, LLeft, LTerm);
    LNewOp:= Folded(Mirrored(LOp), LSign);
    if LNewOp = '' then Exit;
    LNewOp:= if LNewOp[1] = '<' then LNewOp.Replace('<', '>') else LNewOp.Replace('>', '<');
  end;
  if not IsWhole(AUnit, LTerm) or not IsWhole(AUnit, LOther)
      or IsRepeated(AUnit, ANode, if LOnLeft then LLeft else ANode.ChildByField(F_RIGHT)) then Exit;
  var LNew: string:= if LOnLeft then Format('%s %s %s', [AUnit.Text(LTerm), LNewOp, AUnit.Text(LOther)])
    else Format('%s %s %s', [AUnit.Text(LOther), LNewOp, AUnit.Text(LTerm)]);
  AHit:= TModern.Hit(AUnit, RULE_COMPARISON_PLUS_ONE, MODERN_SEVERITY, ANode,
    Format(MSG, [AUnit.Text(ANode), LNew, if LSign > 0 then '+ 1' else '- 1']));
  if CannotWrap(AUnit, LTerm) and ComparesAlike(AUnit, LOther) and not TModern.InWith(ANode) then TModern.Replace(AHit, ANode, LNew);
  Result:= True;
end;

function CheckPlusOneCompare(AUnit: TBugShapeUnit): TArray<TModernHit>;
var
  LHit: TModernHit;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes(N_BINARY) do
    if ReadComparison(AUnit, LNode, LHit) then Result:= Result + [LHit];
end;

end.
