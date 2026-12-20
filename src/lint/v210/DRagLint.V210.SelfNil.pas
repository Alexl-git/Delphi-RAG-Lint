unit DRagLint.V210.SelfNil;

{ Self tested for nil where Self cannot be nil. A static method can be called through a nil reference and the test is then
  a known idiom (TObject.Free); a virtual call reads the instance first and fails before the method body starts.

  Measured with the Delphi 13 compiler: a message handler, a final method and every method of a sealed class ARE entered
  with a nil Self, because the compiler calls them directly. The rule stays silent there. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a nil test of Self that can never be True.</summary>
  RULE_SELF_NIL_TEST = 'self-nil-test';

/// <summary>Finds `Self = nil`, `Self <> nil` and `Assigned(Self)` in virtual, dynamic and overriding methods.</summary>
/// <param name="AUnit">The parsed unit; the class must be declared in it.</param>
/// <returns>One finding per test. Silent in static methods, message handlers, final methods, sealed classes and class
/// helpers, and when an overload of the method is one of those.</returns>
function CheckSelfNil(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  SELF_NAME = 'self';
  N_PROC = 'declProc';
  MSG_SELF = '%s is always %s here: %s is virtual, so a call through a nil reference fails before this line. ' +
    'Test the reference at the call';

type
  TSelfTest = record
    Node  : TTSNode;
    Answer: Boolean;
  end;

{ A handler of one `var` message: it may override a message method, which the compiler calls directly. }
function MayBeHandler(const AProc: TTSNode): Boolean;
begin
  var LArgs: TTSNode:= AProc.ChildByField('args');
  Result:= (not LArgs.IsNull) and (LArgs.NamedChildCount = 1) and (LArgs.NamedChild(0).NamedChildCount > 0)
    and (LArgs.NamedChild(0).NamedChild(0).NodeType = 'kVar');
end;

{ True for a method that is only reached through the instance's method table. }
function NeedsInstance(const AProc: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AProc.NamedChild(I);
    if (LChild.NodeType <> 'procAttribute') or (LChild.NamedChildCount = 0) then Continue;
    var LKind: string:= LChild.NamedChild(0).NodeType;
    if MatchStr(LKind, ['kFinal', 'kMessage', 'kStatic']) then Exit(False);
    if MatchStr(LKind, ['kVirtual', 'kDynamic']) or ((LKind = 'kOverride') and not MayBeHandler(AProc)) then Result:= True;
  end;
end;

function IsSealed(const AClass: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AClass.NamedChildCount - 1 do
    if AClass.NamedChild(I).NodeType = 'kSealed' then Exit(True);
end;
{ Adds `class.method` -> every declaration of that name needs an instance. }
procedure AddMethods(AUnit: TBugShapeUnit; const AScope: TTSNode; const AClass: string; AMethods: TDictionary<string, Boolean>);
var
  LKnown: Boolean;
begin
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    if LChild.NodeType = 'declSection' then AddMethods(AUnit, LChild, AClass, AMethods)
    else if LChild.NodeType = N_PROC then
    begin
      var LName: string:= AClass + '.' + AUnit.Key(LChild.ChildByField('name'));
      if not AMethods.TryGetValue(LName, LKnown) then LKnown:= True;
      AMethods.AddOrSetValue(LName, LKnown and NeedsInstance(LChild));
    end;
  end;
end;

{ The last two parts of a qualified method name: `class.method`. }
function MethodKey(const AName: string): string;
begin
  var P: Integer:= LastDelimiter('.', AName);
  Result:= CmpLeaf(Copy(AName, 1, P - 1)) + '.' + Copy(AName, P + 1, MaxInt);
end;

function SelfTest(const ANode: TTSNode; AAnswer: Boolean): TSelfTest;
begin
  Result.Node:= ANode;
  Result.Answer:= AAnswer;
end;

{ Every expression that tests Self, with its constant answer. }
function SelfTests(AUnit: TBugShapeUnit): TArray<TSelfTest>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('exprBinary') do
  begin
    var LOp: string:= TBugShapeUnit.Op(LNode);
    if MatchStr(LOp, ['kEq', 'kNeq']) and (AUnit.Key(LNode.ChildByField('lhs')) = SELF_NAME) and (LNode.ChildByField('rhs').NodeType = 'kNil') then
      Result:= Result + [SelfTest(LNode, LOp = 'kNeq')];
  end;
  for var LNode: TTSNode in AUnit.Nodes('exprCall') do
    if (AUnit.Key(LNode.ChildByField('entity')) = 'assigned') and (AUnit.Key(TBugShapeUnit.Arg(LNode, 0)) = SELF_NAME) then
      Result:= Result + [SelfTest(LNode, True)];
end;

function CheckSelfNil(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LNeeds: Boolean;
begin
  Result:= nil;
  var LTests: TArray<TSelfTest>:= SelfTests(AUnit);
  if LTests = nil then Exit;
  var LMethods: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LClass: TTSNode in AUnit.Nodes('declClass') do
      if not IsSealed(LClass) then AddMethods(AUnit, LClass, AUnit.ClassKey(LClass), LMethods);
    for var LTest: TSelfTest in LTests do
    begin
      var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(LTest.Node);
      if LRoutine.IsNull then Continue;
      var LName: TTSNode:= LRoutine.ChildByField('header').ChildByField('name');
      if LMethods.TryGetValue(MethodKey(AUnit.Key(LName)), LNeeds) and LNeeds then
        Result:= Result + [AUnit.Finding(RULE_SELF_NIL_TEST, LTest.Node,
          Format(MSG_SELF, [AUnit.Text(LTest.Node), BoolToStr(LTest.Answer, True), AUnit.Text(LName)]))];
    end;
  finally
    LMethods.Free;
  end;
end;

end.
