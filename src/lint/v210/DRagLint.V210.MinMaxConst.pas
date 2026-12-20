unit DRagLint.V210.MinMaxConst;

{ Rule min-max-constant-result. A clamp with its bounds swapped: `Min(Max(V, 5), 3)` is 3 for every V. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: nested Min / Max whose bounds make the result a constant.</summary>
  RULE_MIN_MAX_CONSTANT = 'min-max-constant-result';

/// <summary>Finds nested Min / Max calls that return the outer bound whatever the value is.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per outer call. Silent when a bound is not a literal or a numeric constant of the unit.</returns>
function CheckMinMaxConst(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  BOUND_ARGS = 2;
  MIN_NAME = 'min';
  MAX_NAME = 'max';
  MSG = '%s is always %s: the inner %s already passes the outer bound, so the value is never used. The bounds (or the two ' +
    'functions) are swapped';

{ 'min' / 'max' for a two-argument call of the RTL function, '' for anything else. }
function MinMaxName(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.NodeType <> 'exprCall') or (TBugShapeUnit.ArgCount(ANode) <> BOUND_ARGS) then Exit;
  var LName: string:= AUnit.Key(ANode.ChildByField('entity'));
  if StartsStr('system.', LName) then Delete(LName, 1, Length('system.'));
  if StartsStr('math.', LName) then Delete(LName, 1, Length('math.'));
  if (LName = MIN_NAME) or (LName = MAX_NAME) then Result:= LName;
end;

{ Splits the two arguments into the constant bound and the other one; False when not exactly one is constant. }
function SplitBound(AUnit: TBugShapeUnit; const ACall: TTSNode; out ABound: Extended; out ABoundNode, AOther: TTSNode): Boolean;
var
  LSecond: Extended;
begin
  var LFirstConst: Boolean:= AUnit.ConstValue(TBugShapeUnit.Arg(ACall, 0), ABound);
  var LSecondConst: Boolean:= AUnit.ConstValue(TBugShapeUnit.Arg(ACall, 1), LSecond);
  Result:= LFirstConst <> LSecondConst;
  ABoundNode:= TBugShapeUnit.Arg(ACall, if LFirstConst then 0 else 1);
  AOther:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(ACall, if LFirstConst then 1 else 0));
  if not LFirstConst then ABound:= LSecond;
end;

function CheckMinMaxConst(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LOuterBound: Extended;
  LInnerBound: Extended;
  LBoundNode : TTSNode;
  LInner     : TTSNode;
  LInnerNode : TTSNode;
  LValue     : TTSNode;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('exprCall') do
  begin
    var LName: string:= MinMaxName(AUnit, LNode);
    if (LName = '') or not SplitBound(AUnit, LNode, LOuterBound, LBoundNode, LInner) then Continue;
    var LInnerName: string:= MinMaxName(AUnit, LInner);
    if (LInnerName = '') or (LInnerName = LName) or not SplitBound(AUnit, LInner, LInnerBound, LInnerNode, LValue) then Continue;
    if (if LName = MIN_NAME then LInnerBound >= LOuterBound else LInnerBound <= LOuterBound) then
      Result:= Result + [AUnit.Finding(RULE_MIN_MAX_CONSTANT, LNode,
        Format(MSG, [AUnit.Text(LNode), AUnit.Text(LBoundNode), AUnit.Text(LInner)]))];
  end;
end;

end.
