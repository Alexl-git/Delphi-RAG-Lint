unit DRagLint.V210.BooleanEval;

{ Rule full-evaluation-defeats-guard. Under $B+ both sides of `and` / `or` are always evaluated, so a left side that
  protects the right side protects nothing. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: a guard inside a condition compiled with complete Boolean evaluation.</summary>
  RULE_FULL_EVAL_GUARD = 'full-evaluation-defeats-guard';

/// <summary>Finds `(P &lt;&gt; nil) and (P.X &gt; 0)` and its relatives where $B+ / BOOLEVAL ON is in force.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader; supplies the directives.</param>
/// <returns>One finding per guarded operand. Guards: a nil test, `X is T`, a test of a divisor, a test of an index.
/// Silent when the directive stands inside a conditional, and for the project option (it is not in the source).</returns>
function CheckBooleanEval(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  MSG = 'Complete Boolean evaluation is on here, so %s is evaluated even when %s decides the result. ' +
    'Use nested if statements, or switch $B off';
  N_IDENT = 'identifier';
  N_BINARY = 'exprBinary';
  N_DOT = 'exprDot';
  OP_AND = 'kAnd';
  OP_OR = 'kOr';
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';
  DIVISIONS: array[0..2] of string = ('kDiv', 'kMod', 'kFdiv');

{ The conditions of a chain of one operator: A and B and C gives [A, B, C]. }
function Terms(const ANode: TTSNode; const AOp: string): TArray<TTSNode>;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if (LNode.NodeType = N_BINARY) and (TBugShapeUnit.Op(LNode) = AOp) then
    Result:= Terms(LNode.ChildByField(F_LEFT), AOp) + Terms(LNode.ChildByField(F_RIGHT), AOp)
  else Result:= [LNode];
end;

{ True when ANode reads a member or the target of the reference AKey. }
function Dereferences(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey: string): Boolean;
begin
  Result:= False;
  for var LDot: TTSNode in NodesBelow(ANode, N_DOT) do
    if AUnit.Key(LDot.ChildByField(F_LEFT)) = AKey then Exit(True);
  for var LUnary: TTSNode in NodesBelow(ANode, 'exprUnary') do
    if AUnit.Key(LUnary) = AKey + '^' then Exit(True);
end;

function DividesBy(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey: string): Boolean;
begin
  Result:= False;
  for var LNode: TTSNode in NodesBelow(ANode, N_BINARY) do
    if MatchStr(TBugShapeUnit.Op(LNode), DIVISIONS)
      and (AUnit.Key(TBugShapeUnit.Strip(LNode.ChildByField(F_RIGHT))) = AKey) then Exit(True);
end;

{ True when ANode subscripts something with an index that names the variable AKey. }
function IndexesWith(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey: string): Boolean;
begin
  Result:= False;
  for var LNode: TTSNode in NodesBelow(ANode, 'exprSubscript') do
    for var I: Integer:= 1 to LNode.NamedChildCount - 1 do
      for var LName: TTSNode in NodesBelow(LNode.NamedChild(I), N_IDENT) do
        if AUnit.Key(LName) = AKey then Exit(True);
end;

function CastsTo(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey, AType: string): Boolean;
begin
  Result:= ContainsStr(AUnit.Key(ANode), AType + '(' + AKey + ')');
  for var LNode: TTSNode in NodesBelow(ANode, N_BINARY) do
    Result:= Result or ((TBugShapeUnit.Op(LNode) = 'kAs') and (AUnit.Key(LNode.ChildByField(F_LEFT)) = AKey));
end;

{ The test under `not`; ANegated tells whether there was one. }
function Positive(const ATest: TTSNode; out ANegated: Boolean): TTSNode;
begin
  Result:= TBugShapeUnit.Strip(ATest);
  ANegated:= (Result.NodeType = 'exprUnary') and (TBugShapeUnit.Op(Result) = 'kNot');
  if ANegated then Result:= TBugShapeUnit.Strip(Result.ChildByField('operand'));
end;

{ True when the comparison ATest protects AGuarded. AHolds: the guarded side runs when the comparison is True. }
function IsComparisonGuard(AUnit: TBugShapeUnit; const ATest, AGuarded: TTSNode; AHolds: Boolean): Boolean;
begin
  var LOp: string:= TBugShapeUnit.Op(ATest);
  var LLeft: TTSNode:= TBugShapeUnit.Strip(ATest.ChildByField(F_LEFT));
  var LRight: TTSNode:= TBugShapeUnit.Strip(ATest.ChildByField(F_RIGHT));
  if LLeft.IsNull or LRight.IsNull then Exit(False);
  var LKey: string:= AUnit.Key(LLeft);
  if LOp = 'kIs' then Result:= AHolds and CastsTo(AUnit, AGuarded, LKey, AUnit.Key(LRight))
  else if not MatchStr(LLeft.NodeType, [N_IDENT, N_DOT]) then Result:= False
  else if LRight.NodeType = 'kNil' then
    Result:= (LOp = (if AHolds then 'kNeq' else 'kEq')) and Dereferences(AUnit, AGuarded, LKey)
  else if (AUnit.Key(LRight) = '0') and DividesBy(AUnit, AGuarded, LKey) then
    Result:= if AHolds then MatchStr(LOp, ['kNeq', 'kGt']) else MatchStr(LOp, ['kEq', 'kLte'])
  else Result:= MatchStr(LOp, ['kLt', 'kLte', 'kGt', 'kGte']) and (LLeft.NodeType = N_IDENT) and IndexesWith(AUnit, AGuarded, LKey);
end;

{ True when ATest lets the rest of the chain run only where AGuarded is safe. AOp is the operator of the chain. }
function IsGuard(AUnit: TBugShapeUnit; const ATest, AGuarded: TTSNode; const AOp: string): Boolean;
var
  LNegated: Boolean;
begin
  var LTest: TTSNode:= Positive(ATest, LNegated);
  if LTest.IsNull then Exit(False);
  var LHolds: Boolean:= (AOp = OP_AND) xor LNegated;  { the right side runs when the bare test is True }
  Result:= if LTest.NodeType = 'exprCall' then LHolds and (TBugShapeUnit.ArgCount(LTest) = 1)
      and (AUnit.Key(LTest.ChildByField('entity')) = 'assigned') and Dereferences(AUnit, AGuarded, AUnit.Key(TBugShapeUnit.Arg(LTest, 0)))
    else (LTest.NodeType = N_BINARY) and IsComparisonGuard(AUnit, LTest, AGuarded, LHolds);
end;
function CheckBooleanEval(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= nil;
  var LSwitches: TSwitchMap:= ATypes.Switches;
  if LSwitches = nil then Exit;
  for var LNode: TTSNode in AUnit.Nodes(N_BINARY) do
  begin
    var LOp: string:= TBugShapeUnit.Op(LNode);
    if not MatchStr(LOp, [OP_AND, OP_OR]) or (LSwitches.FullBoolean(LNode.StartByte) <> ssOn) then Continue;
    var LGuarded: TTSNode:= LNode.ChildByField(F_RIGHT);
    for var LTest: TTSNode in Terms(LNode.ChildByField(F_LEFT), LOp) do
      if IsGuard(AUnit, LTest, LGuarded, LOp) then
      begin
        Result:= Result + [AUnit.Finding(RULE_FULL_EVAL_GUARD, LGuarded, Format(MSG, [AUnit.Text(LGuarded), AUnit.Text(LTest)]))];
        Break;
      end;
  end;
end;

end.
