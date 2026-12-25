unit DRagLint.V270.BareFree;

{ `L:= TStringList.Create; try .. finally Free; end;` in a method: the bare Free is Self.Free. The object of the method is
  destroyed and the local one leaks. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: Free without a receiver in a finally section, beside a local object nobody frees.</summary>
  RULE_BARE_FREE_IN_FINALLY = 'bare-free-in-finally';

/// <summary>Finds Free, Destroy, DisposeOf (also written Self.Free) in the finally section of a method that created a local object
/// before the try and never frees it.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per statement, on the statement; the message names the local. Silent outside methods, inside a
/// `with` (there Free belongs to the with object), in a nested routine, and when every local object created before the try is freed
/// somewhere in the routine, returned, or created with an owner.</returns>
/// <remarks>Needs no index. A local object is a local variable assigned `TFoo.Create` or `TFoo.Create(..)`.</remarks>
function CheckBareFree(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  SELF_FREES: array[0..5] of string = ('free', 'destroy', 'disposeof', 'self.free', 'self.destroy', 'self.disposeof');
  RELEASES: array[0..2] of string = ('.free', '.destroy', '.disposeof');
  OWNERS: array[0..1] of string = ('self', 'application');
  FREE_AND_NIL = 'freeandnil';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  MSG_BARE = '%0:s here is Self.%0:s: it destroys the object this method runs on, and the local %1:s created on line %2:d is not freed. Write %1:s.Free';

{ The try whose finally section holds ANode directly or in a plain block; a null node otherwise. }
function FinallyOf(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LChild: TTSNode:= ANode;
  var LParent: TTSNode:= ANode.Parent;
  while (not LParent.IsNull) and MatchStr(LParent.NodeType, ['statements', 'block', 'statement', 'try', 'if']) do
  begin
    if LParent.NodeType = 'try' then
      for var I: Integer:= 0 to LParent.NamedChildCount - 1 do
        if (LParent.NamedChild(I).NodeType = 'kFinally') and (LParent.NamedChild(I).StartByte < LChild.StartByte) then Exit(LParent);
    LChild:= LParent;
    LParent:= LParent.Parent;
  end;
end;

function InsideWith(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LParent: TTSNode:= ANode.Parent;
  while not LParent.IsNull do
  begin
    if LParent.NodeType = 'with' then Exit(True);
    LParent:= LParent.Parent;
  end;
end;

{ True for `TFoo.Create` and `TFoo.Create(..)` without an owner argument. }
function IsUnownedCreate(AUnit: TBugShapeUnit; const AValue: TTSNode): Boolean;
begin
  var LEntity: TTSNode:= AValue;
  if AValue.NodeType = N_CALL then
  begin
    LEntity:= AValue.ChildByField('entity');
    for var I: Integer:= 0 to TBugShapeUnit.ArgCount(AValue) - 1 do
      if MatchStr(AUnit.Key(TBugShapeUnit.Arg(AValue, I)), OWNERS) then Exit(False);
  end;
  Result:= (LEntity.NodeType = N_DOT) and StartsStr('create', AUnit.Key(LEntity.ChildByField('rhs')))
    and StartsStr('t', AUnit.Key(LEntity.ChildByField('lhs')));
end;

{ True when the routine frees or returns the local AName anywhere. }
function IsReleased(AUnit: TBugShapeUnit; const ANode: TTSNode; const AName: string): Boolean;
begin
  if (ANode.NodeType = N_DOT) and MatchStr(AUnit.Key(ANode), [AName + RELEASES[0], AName + RELEASES[1], AName + RELEASES[2]]) then Exit(True);
  if (ANode.NodeType = N_CALL) and (AUnit.Key(ANode.ChildByField('entity')) = FREE_AND_NIL)
      and (AUnit.Key(TBugShapeUnit.Arg(ANode, 0)) = AName) then Exit(True);
  if (ANode.NodeType = 'assignment') and (AUnit.Key(ANode.ChildByField('rhs')) = AName) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if IsReleased(AUnit, ANode.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

{ The last assignment of an unfreed local object before ATry in the same routine; a null node when there is none. }
function LeftObject(AUnit: TBugShapeUnit; const ARoutine, ATry: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  for var LAssign: TTSNode in AUnit.Nodes('assignment') do
  begin
    if (LAssign.StartByte < ARoutine.StartByte) or (LAssign.StartByte >= ATry.StartByte) then Continue;
    if TBugShapeUnit.Routine(LAssign).StartByte <> ARoutine.StartByte then Continue;
    var LName: TTSNode:= LAssign.ChildByField('lhs');
    if LName.NodeType = 'varAssignDef' then LName:= ShapeChild(LName, 'identifier');
    if AUnit.IsLocalName(LName) and IsUnownedCreate(AUnit, LAssign.ChildByField('rhs')) and not IsReleased(AUnit, ARoutine, AUnit.Key(LName)) then
      Result:= LName;
  end;
end;

function CheckBareFree(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LStatement: TTSNode in AUnit.Nodes('statement') do
  begin
    if (LStatement.NamedChildCount <> 1) or not MatchStr(AUnit.Key(LStatement.NamedChild(0)), SELF_FREES) then Continue;
    var LRoutine: TTSNode:= TBugShapeUnit.Routine(LStatement);
    if LRoutine.IsNull or not ContainsStr(AUnit.Key(LRoutine.ChildByField('header').ChildByField('name')), '.') then Continue;
    var LTry: TTSNode:= FinallyOf(LStatement);
    if LTry.IsNull or InsideWith(LStatement) then Continue;
    var LLocal: TTSNode:= LeftObject(AUnit, LRoutine, LTry);
    if LLocal.IsNull then Continue;
    var LCall: string:= AUnit.Text(LStatement.NamedChild(0));
    Result:= Result + [AUnit.Finding(RULE_BARE_FREE_IN_FINALLY, LStatement.NamedChild(0),
      Format(MSG_BARE, [Copy(LCall, LastDelimiter('.', LCall) + 1, MaxInt), AUnit.Text(LLocal), TBugShapeUnit.LineOf(LLocal)]))];
  end;
end;

end.
