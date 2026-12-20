unit DRagLint.V210.NilCheckOther;

{ A looked-up reference is stored in one variable, the next statement tests another one and then uses the first:
  `F:= FindField(N) as TFoo; if Assigned(G) then F.Clear`. A test after the use is nil-check-after-dereference. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: the nil test after a lookup reads another variable than the one that was assigned.</summary>
  RULE_NIL_CHECK_OTHER = 'nil-check-wrong-variable';

/// <summary>Finds a lookup or `as` cast followed by a nil test of a different variable that guards a use of the first.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per test. Silent when the tested variable is part of the assigned expression or occurs in the
/// guarded code, and when the condition holds more than the one test.</returns>
function CheckNilCheckOther(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  MSG_OTHER = '%0:s was just assigned from a lookup that can answer nil, but the test is on %1:s: the guarded use of %0:s is unchecked';

{ The variable of a condition that is one nil test; a null node for every other condition. }
function TestedVariable(AUnit: TBugShapeUnit; const ACondition: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LNode: TTSNode:= TBugShapeUnit.Strip(ACondition);
  if (LNode.NodeType = 'exprCall') and (AUnit.Key(LNode.ChildByField('entity')) = 'assigned') then Result:= TBugShapeUnit.Arg(LNode, 0)
  else if (TBugShapeUnit.Op(LNode) = 'kNeq') and (LNode.ChildByField('rhs').NodeType = 'kNil') then Result:= LNode.ChildByField('lhs');
  if (not Result.IsNull) and (Result.NodeType <> N_IDENT) then Result:= Default(TTSNode);
end;

{ An expression that answers nil when nothing is there: Find.., Lookup.., or a cast of one. }
function IsLookup(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if TBugShapeUnit.Op(LNode) = 'kAs' then Exit(True);
  if LNode.NodeType <> 'exprCall' then Exit(False);
  var LName: string:= CmpLeaf(AUnit.Key(LNode.ChildByField('entity')));
  Result:= StartsStr('find', LName) or StartsStr('lookup', LName)
    or (StartsStr('t', LName) and (TBugShapeUnit.ArgCount(LNode) = 1) and IsLookup(AUnit, TBugShapeUnit.Arg(LNode, 0)));
end;

{ True when ANode reads a member of AName. }
function Dereferences(AUnit: TBugShapeUnit; const ANode: TTSNode; const AName: string): Boolean;
begin
  if (ANode.NodeType = 'exprDot') and (AUnit.Key(ANode.ChildByField('lhs')) = AName) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Dereferences(AUnit, ANode.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

{ The variable the statement before AIf stored a lookup in; a null node when it did something else. }
function LookupTarget(AUnit: TBugShapeUnit; const ABefore: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if ABefore.IsNull or (ABefore.NodeType <> 'assignment') or not IsLookup(AUnit, ABefore.ChildByField('rhs')) then Exit;
  Result:= ABefore.ChildByField('lhs');
  if Result.NodeType = 'varAssignDef' then Result:= Result.NamedChild(1);  // kVar, then the name
  if (not Result.IsNull) and (Result.NodeType <> N_IDENT) then Result:= Default(TTSNode);
end;

{ The statement after `then`; a comment may stand in between. }
function GuardedStatement(const AIf: TTSNode): TTSNode;
begin
  var I: Integer:= AIf.NamedChildCount - 1;
  while (I > 0) and (AIf.NamedChild(I).NodeType = 'comment') do Dec(I);
  Result:= AIf.NamedChild(I);
end;

function CheckNilCheckOther(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LIf: TTSNode in AUnit.Nodes('if') do
  begin
    var LTested: TTSNode:= TestedVariable(AUnit, LIf.NamedChild(1));
    if LTested.IsNull then Continue;
    var LBefore: TTSNode:= LIf.PrevNamedSibling;
    var LTarget: TTSNode:= LookupTarget(AUnit, LBefore);
    if LTarget.IsNull then Continue;
    var LName: string:= AUnit.Key(LTarget);
    var LOther: string:= AUnit.Key(LTested);
    var LGuarded: TTSNode:= GuardedStatement(LIf);
    if (LName <> LOther) and (not AUnit.Mentions(LBefore.ChildByField('rhs'), LOther)) and Dereferences(AUnit, LGuarded, LName)
        and not AUnit.Mentions(LGuarded, LOther) then
      Result:= Result + [AUnit.Finding(RULE_NIL_CHECK_OTHER, LIf.NamedChild(1), Format(MSG_OTHER, [AUnit.Text(LTarget), AUnit.Text(LTested)]))];
  end;
end;

end.
