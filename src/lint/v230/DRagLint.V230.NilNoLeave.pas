unit DRagLint.V230.NilNoLeave;

{ A reference is tested for nil and the branch does not handle it: `if X = nil then Log('x'); X.Run;`. The branch
  neither leaves (Exit, raise, Abort, Break, Continue, goto), nor assigns X, nor hands X to a call, nor calls a routine of
  this unit that assigns X or always raises; the next statements of the same block then dereference X before anything else touches it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a nil test whose branch does not leave, followed by a dereference of the tested reference.</summary>
  RULE_NIL_TEST_NO_LEAVE = 'nil-test-does-not-leave';

/// <summary>Finds `if X = nil then S;` / `if not Assigned(X) then S;` without an else, where S does not handle X and a
/// later statement of the same block dereferences X.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per test, on its condition; the message names the line of the dereference. Silent when the
/// branch leaves, assigns X, passes X to a call, calls a routine of this unit that assigns X or always raises or, for a dotted X
/// (`Pages.ActivePage`), reaches another member of its holder (`Pages.SelectNextPage`); when a statement in
/// between assigns, passes or tests X again; when the only member reached is Free or DisposeOf; and when the condition
/// holds more than the one test.</returns>
function CheckNilNoLeave(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_ASSIGN = 'assignment';
  N_COMMENT = 'comment';
  SELF_PREFIX = 'self.';
  { names that leave the statement list: the bare statement and the call }
  LEAVING_NAMES: array[0..10] of string = ('exit', 'break', 'continue', 'abort', 'halt', 'runerror', 'databaseerror',
    'raiselastoserror', 'raiselastwin32error', 'outofmemoryerror', 'goto');
  LEAVING_PREFIXES: array[0..1] of string = ('raise', 'throw');
  NAME_ASSERT = 'assert';
  NAME_ASSIGNED = 'assigned';
  RE_GENERIC_ARGS = '<[^<>]*>';
  NIL_SAFE_MEMBERS: array[0..1] of string = ('free', 'disposeof');
  MSG_NO_LEAVE = '%0:s is tested for nil, but the branch neither leaves nor assigns it: the dereference on line %1:d still runs with nil';

{ The key of a reference with a leading `Self.` cut off. }
function RefKey(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  Result:= AUnit.Key(ANode);
  if StartsStr(SELF_PREFIX, Result) then Result:= Copy(Result, Length(SELF_PREFIX) + 1, MaxInt);
end;

{ The reference of a condition that is one nil test (`X = nil`, `nil = X`, `not Assigned(X)`); a null node otherwise. }
function TestedRef(AUnit: TBugShapeUnit; const ACondition: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LNode: TTSNode:= TBugShapeUnit.Strip(ACondition);
  if (LNode.NodeType = 'exprUnary') and (TBugShapeUnit.Op(LNode) = 'kNot') then
  begin
    var LCall: TTSNode:= TBugShapeUnit.Strip(LNode.ChildByField('operand'));
    if (LCall.NodeType = N_CALL) and (AUnit.Key(LCall.ChildByField('entity')) = NAME_ASSIGNED) and (TBugShapeUnit.ArgCount(LCall) = 1) then
      Result:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCall, 0));
  end
  else if TBugShapeUnit.Op(LNode) = 'kEq' then
  begin
    if LNode.ChildByField('rhs').NodeType = 'kNil' then Result:= TBugShapeUnit.Strip(LNode.ChildByField('lhs'))
    else if LNode.ChildByField('lhs').NodeType = 'kNil' then Result:= TBugShapeUnit.Strip(LNode.ChildByField('rhs'));
  end;
  if (not Result.IsNull) and not MatchStr(Result.NodeType, [N_IDENT, N_DOT]) then Result:= Default(TTSNode);
end;

{ The statement after `then`; a comment may stand in between. }
function ThenStatement(const AIf: TTSNode): TTSNode;
begin
  var I: Integer:= AIf.NamedChildCount - 1;
  while (I > 0) and (AIf.NamedChild(I).NodeType = N_COMMENT) do Dec(I);
  Result:= AIf.NamedChild(I);
end;

{ The lower-case leaf name of a called or named entity: `Foo`, `Self.Foo`, `Foo(..)`. }
function LeafName(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= if ANode.NodeType = N_CALL then ANode.ChildByField('entity') else ANode;
  Result:= CmpLeaf(AUnit.Key(LNode));
end;

{ True when ANode leaves the statement list it stands in: raise, goto, Exit / Break / Continue / Abort and the like,
  a Raise.. / Throw.. helper, Assert(False). }
function IsLeaving(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LKind: string:= ANode.NodeType;
  if MatchStr(LKind, ['raise', 'goto', 'kGoto', 'kExit', 'kBreak', 'kContinue']) then Exit(True);
  if LKind = N_IDENT then
  begin
    var LName: string:= AUnit.Key(ANode);
    Exit(MatchStr(LName, LEAVING_NAMES) or StartsStr(LEAVING_PREFIXES[0], LName) or StartsStr(LEAVING_PREFIXES[1], LName));
  end;
  Result:= (LKind = N_CALL) and (LeafName(AUnit, ANode) = NAME_ASSERT) and (TBugShapeUnit.ArgCount(ANode) >= 1)
    and (TBugShapeUnit.Strip(TBugShapeUnit.Arg(ANode, 0)).NodeType = 'kFalse');
end;

{ True when ANode assigns AKey or hands it to a call (a var or out parameter may set it). }
function Touches(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey: string): Boolean;
begin
  if ANode.NodeType = N_ASSIGN then
  begin
    var LLeft: TTSNode:= ANode.ChildByField('lhs');
    if LLeft.NodeType = 'varAssignDef' then LLeft:= LLeft.NamedChild(1);
    if RefKey(AUnit, LLeft) = AKey then Exit(True);
  end
  else if ANode.NodeType = N_CALL then
    for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ANode) - 1 do
      if RefKey(AUnit, TBugShapeUnit.Strip(TBugShapeUnit.Arg(ANode, I))) = AKey then Exit(True);
  Result:= False;
end;

{ True when side ARef of a comparison is AKey and side ANil is nil. }
function NilAgainst(AUnit: TBugShapeUnit; const ANode: TTSNode; const ARef, ANil, AKey: string): Boolean;
begin
  Result:= (ANode.ChildByField(ANil).NodeType = 'kNil') and (RefKey(AUnit, TBugShapeUnit.Strip(ANode.ChildByField(ARef))) = AKey);
end;

{ True when ANode is a nil test of AKey: `Assigned(X)`, `X = nil`, `X <> nil`. }
function IsNilTestOf(AUnit: TBugShapeUnit; const ANode: TTSNode; const AKey: string): Boolean;
begin
  if (ANode.NodeType = N_CALL) and (AUnit.Key(ANode.ChildByField('entity')) = NAME_ASSIGNED) then
    Exit((TBugShapeUnit.ArgCount(ANode) = 1) and (RefKey(AUnit, TBugShapeUnit.Strip(TBugShapeUnit.Arg(ANode, 0))) = AKey));
  var LOp: string:= TBugShapeUnit.Op(ANode);
  if (LOp <> 'kEq') and (LOp <> 'kNeq') then Exit(False);
  Result:= NilAgainst(AUnit, ANode, 'lhs', 'rhs', AKey) or NilAgainst(AUnit, ANode, 'rhs', 'lhs', AKey);
end;

type
  { What one walk of a subtree found. }
  TWalk = record
    Leaves: Boolean;
    Handles: Boolean;
    Deref: TTSNode;
  end;


  { What one walk looks for: the tested reference and the routines of this unit that assign it or always raise. }
  TScope = record
    Key: string;
    Assigners: TDictionary<string, Boolean>;
    Raisers: TDictionary<string, Boolean>;
  end;

{ Walks ANode for the reference of AScope: leaving statements (also a call of a routine of this unit that always
  raises), a handling (assignment, call argument, nil test, call of an assigner of this unit, a member of the holder)
  and the first dereference that is not Free / DisposeOf. }
procedure Walk(AUnit: TBugShapeUnit; const ANode: TTSNode; const AScope: TScope; var AWalk: TWalk);
begin
  if ANode.IsNull then Exit;
  var LKey: string:= AScope.Key;
  if IsLeaving(AUnit, ANode) then AWalk.Leaves:= True;
  if Touches(AUnit, ANode, LKey) or IsNilTestOf(AUnit, ANode, LKey) then AWalk.Handles:= True;
  if ANode.NodeType = N_IDENT then
  begin
    var LName: string:= AUnit.Key(ANode);
    if AScope.Assigners.ContainsKey(LName) then AWalk.Handles:= True;
    if AScope.Raisers.ContainsKey(LName) then AWalk.Leaves:= True;
  end;
  { `if not Assigned(Pages.ActivePage) then Pages.SelectNextPage(True)`: a member of the holder may set X }
  if (ANode.NodeType = N_DOT) and ContainsStr(LKey, '.') and (RefKey(AUnit, ANode.ChildByField('lhs')) = Copy(LKey, 1, LastDelimiter('.', LKey) - 1))
      and (CmpLeaf(AUnit.Key(ANode.ChildByField('rhs'))) <> CmpLeaf(LKey)) then
    AWalk.Handles:= True;
  if (ANode.NodeType = N_DOT) and AWalk.Deref.IsNull and (RefKey(AUnit, ANode.ChildByField('lhs')) = LKey)
      and not MatchStr(CmpLeaf(AUnit.Key(ANode.ChildByField('rhs'))), NIL_SAFE_MEMBERS) then
    AWalk.Deref:= ANode;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    Walk(AUnit, ANode.NamedChild(I), AScope, AWalk);
end;

{ The leaf name of a routine; '' without a header. }
function RoutineName(AUnit: TBugShapeUnit; const AProc: TTSNode): string;
begin
  var LHeader: TTSNode:= AProc.ChildByField('header');
  Result:= '';
  if LHeader.IsNull then Exit;
  { `TList<T, U>.TEnumerator.Start`: drop every generic argument list before taking the last segment }
  var LName: string:= AUnit.Key(LHeader.ChildByField('name'));
  while TRegEx.IsMatch(LName, RE_GENERIC_ARGS) do
    LName:= TRegEx.Replace(LName, RE_GENERIC_ARGS, '');
  Result:= Copy(LName, LastDelimiter('.', LName) + 1, MaxInt);
end;

{ The leaf names of the routines of this unit whose body assigns AKey (or its last segment). }
function Assigners(AUnit: TBugShapeUnit; const AKey: string): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var LLeaf: string:= CmpLeaf(AKey);
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
  begin
    var LLeft: string:= RefKey(AUnit, LAssign.ChildByField('lhs'));
    if (LLeft <> AKey) and (LLeft <> LLeaf) then Continue;
    var LProc: TTSNode:= TBugShapeUnit.Routine(LAssign);
    if not LProc.IsNull then Result.AddOrSetValue(RoutineName(AUnit, LProc), True);
  end;
end;

{ The leaf names of the routines of this unit that always raise: a raise among the statements of the body itself
  (`procedure Refuse(..); begin raise E.Create(..); end`), not inside an if, a loop or a try. }
function Raisers(AUnit: TBugShapeUnit): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var LRaise: TTSNode in AUnit.Nodes('raise') do
  begin
    var LBlock: TTSNode:= LRaise.Parent;
    if (not LBlock.IsNull) and (LBlock.NodeType = 'statement') then LBlock:= LBlock.Parent;
    if LBlock.IsNull or LBlock.Parent.IsNull or (LBlock.Parent.NodeType <> 'defProc')
        or (LBlock.Parent.ChildByField('body').StartByte <> LBlock.StartByte) then Continue;
    Result.AddOrSetValue(RoutineName(AUnit, LBlock.Parent), True);
  end;
end;

function CheckNilNoLeave(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LScope: TScope:= Default(TScope);
  LScope.Raisers:= Raisers(AUnit);
  try
    for var LIf: TTSNode in AUnit.Nodes('if') do
    begin
      var LCondition: TTSNode:= LIf.NamedChild(1);
      var LRef: TTSNode:= TestedRef(AUnit, LCondition);
      if LRef.IsNull then Continue;
      LScope.Key:= RefKey(AUnit, LRef);
      LScope.Assigners:= Assigners(AUnit, LScope.Key);
      try
        var LBranch: TWalk:= Default(TWalk);
        Walk(AUnit, ThenStatement(LIf), LScope, LBranch);
        if LBranch.Leaves or LBranch.Handles then Continue;
        var LNext: TTSNode:= LIf.NextNamedSibling;
        while not LNext.IsNull do
        begin
          if LNext.NodeType <> N_COMMENT then
          begin
            var LStep: TWalk:= Default(TWalk);
            Walk(AUnit, LNext, LScope, LStep);
            if LStep.Handles then Break;
            if not LStep.Deref.IsNull then
            begin
              Result:= Result + [AUnit.Finding(RULE_NIL_TEST_NO_LEAVE, LCondition,
                Format(MSG_NO_LEAVE, [AUnit.Text(LRef), TBugShapeUnit.LineOf(LStep.Deref)]))];
              Break;
            end;
            if LStep.Leaves then Break;
          end;
          LNext:= LNext.NextNamedSibling;
        end;
      finally
        FreeAndNil(LScope.Assigners);
      end;
    end;
  finally
    LScope.Raisers.Free;
  end;
end;

end.
