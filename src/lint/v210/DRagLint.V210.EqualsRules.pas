unit DRagLint.V210.EqualsRules;

{ The Equals family: an override that always answers the same, an override that dereferences its argument without a nil or
  class test, and a comparison of two objects whose classes have nothing in common.

  Not a rule: Equals declared with another parameter type and without `override`. The compiler reports it (W1010, also with
  `overload`); `reintroduce` switches that off on purpose, as TStrings.Equals and TStringBuilder.Equals do. Nor is
  `Edit1 = Button1`: the compiler refuses it (E2010). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: an Equals override whose whole body is one constant answer.</summary>
  RULE_EQUALS_CONSTANT = 'equals-constant-result';
  /// <summary>Rule id: an Equals(TObject) override that dereferences its argument unchecked.</summary>
  RULE_EQUALS_NO_NIL_CHECK = 'equals-without-nil-check';
  /// <summary>Rule id: two objects of unrelated classes compared.</summary>
  RULE_EQUALS_UNRELATED = 'equals-unrelated-types';

/// <summary>Finds Equals overrides that return True (or False) whatever they are given.</summary>
/// <param name="AUnit">The parsed unit; the class and the body must both be in it.</param>
/// <returns>One finding per routine, on its header.</returns>
function CheckEqualsConstant(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds Equals(TObject) overrides that read a member of the argument without any nil or class test.</summary>
/// <param name="AUnit">The parsed unit; the class and the body must both be in it.</param>
/// <returns>One finding per routine, on the first dereference. Silent as soon as the body holds an `is` test, nil,
/// Assigned, Supports, inherited or a try block.</returns>
function CheckEqualsNoNil(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds A.Equals(B) and A.ClassType = TFoo where the classes can never match.</summary>
/// <param name="AUnit">The parsed unit; needs an index, silent without one.</param>
/// <returns>One finding per comparison. Silent unless both ancestries are complete and unambiguous.</returns>
function CheckEqualsUnrelated(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  ;

const
  EQUALS_NAME = 'equals';
  CLASS_TYPE = 'classtype';
  ROOT_CLASS = 'TObject';
  ROOT_LOW = 'tobject';
  RESULT_NAME = 'result';
  EXIT_NAME = 'exit';
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_BINARY = 'exprBinary';
  GUARD_NODES: array[0..3] of string = ('kIs', 'kNil', 'inherited', 'try');
  GUARD_CALLS: array[0..1] of string = ('assigned', 'supports');
  MSG_CONSTANT = '%s.Equals always returns %s: containers and comparisons that call it can no longer tell two objects apart';
  MSG_NO_NIL = '%s.Equals reads %s without testing %s: Equals(nil) is an access violation, and an object of another class is ' +
    'read as the wrong one. Test `%2:s is %0:s` first';
  MSG_UNRELATED = '%s compares a %s with a %s: neither class descends from the other, so the two can never be equal';
  MSG_CLASS_TYPE = '%s can never match: %s is a %s and %s does not descend from that class';

type
  TEqualsBody = record
    ClassNameText: string;
    Param        : string;   // lower case; '' unless there is exactly one TObject parameter
    Header       : TTSNode;
    Body         : TTSNode;
  end;

{ The parameter types of a routine header as one key, so a declaration and its body meet. }
function ParamKey(AUnit: TBugShapeUnit; const AHeader: TTSNode; out AParam: string): string;
begin
  Result:= '';
  AParam:= '';
  var LCount: Integer:= 0;
  var LArgs: TTSNode:= AHeader.ChildByField('args');
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LArg: TTSNode:= LArgs.NamedChild(I);
    if LArg.NodeType <> 'declArg' then Continue;
    var LType: string:= CmpLeaf(AUnit.Key(LArg.ChildByField('type'))).ToLower;
    for var J: Integer:= 0 to LArg.NamedChildCount - 1 do
      if LArg.NamedChild(J).NodeType = N_IDENT then
      begin
        Inc(LCount);
        Result:= Result + LType + ';';
        AParam:= if (LCount = 1) and (LType = ROOT_LOW) then AUnit.Key(LArg.NamedChild(J)) else '';
      end;
  end;
end;

function HasOverride(const AProc: TTSNode): Boolean;
begin
  for var I: Integer:= 0 to AProc.NamedChildCount - 1 do
    if (AProc.NamedChild(I).NodeType = 'procAttribute') and (AProc.NamedChild(I).NamedChildCount > 0)
        and (AProc.NamedChild(I).NamedChild(0).NodeType = 'kOverride') then Exit(True);
  Result:= False;
end;

{ Name of the class a declClass node declares, lower case, generic arguments cut off. }
function DeclaredClass(AUnit: TBugShapeUnit; const AClass: TTSNode): string;
begin
  var LDecl: TTSNode:= AClass.Parent;
  while (not LDecl.IsNull) and (LDecl.NodeType <> 'declType') do LDecl:= LDecl.Parent;
  Result:= if LDecl.IsNull then '' else CmpLeaf(AUnit.Key(LDecl.NamedChild(0))).ToLower;
end;

{ Adds `class|parameter types` of every overridden Equals declared directly in AScope (a class or one of its sections). }
procedure AddOverrides(AUnit: TBugShapeUnit; const AScope: TTSNode; const AClass: string; AKeys: TDictionary<string, Boolean>);
var
  LParam: string;
begin
  for var I: Integer:= 0 to AScope.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= AScope.NamedChild(I);
    if LChild.NodeType = 'declSection' then AddOverrides(AUnit, LChild, AClass, AKeys)
    else if (LChild.NodeType = 'declProc') and (AUnit.Key(LChild.ChildByField('name')) = EQUALS_NAME) and HasOverride(LChild) then
      AKeys.AddOrSetValue(AClass + '|' + ParamKey(AUnit, LChild, LParam), True);
  end;
end;

function EqualsBodies(AUnit: TBugShapeUnit): TArray<TEqualsBody>;
var
  LItem: TEqualsBody;
begin
  Result:= nil;
  var LKeys: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LClass: TTSNode in AUnit.Nodes('declClass') do AddOverrides(AUnit, LClass, DeclaredClass(AUnit, LClass), LKeys);
    if LKeys.Count = 0 then Exit;
    for var LProc: TTSNode in AUnit.Nodes('defProc') do
    begin
      LItem.Header:= LProc.ChildByField('header');
      LItem.Body:= LProc.ChildByField('body');
      if LItem.Header.IsNull or LItem.Body.IsNull then Continue;
      var LName: string:= AUnit.Text(LItem.Header.ChildByField('name'));
      if not EndsText('.' + EQUALS_NAME, LName) then Continue;
      LItem.ClassNameText:= CmpLeaf(Copy(LName, 1, Length(LName) - Length(EQUALS_NAME) - 1));
      if LKeys.ContainsKey(LItem.ClassNameText.ToLower + '|' + ParamKey(AUnit, LItem.Header, LItem.Param)) then Result:= Result + [LItem];
    end;
  finally
    LKeys.Free;
  end;
end;

{ 'True' / 'False' when ABody is one statement that returns that constant; '' otherwise. }
function ConstantAnswer(AUnit: TBugShapeUnit; const ABody: TTSNode): string;
begin
  Result:= '';
  var LOnly: TTSNode:= Default(TTSNode);
  for var I: Integer:= 0 to ABody.NamedChildCount - 1 do
    if not MatchStr(ABody.NamedChild(I).NodeType, ['kBegin', 'kEnd', 'comment']) then
      if LOnly.IsNull then LOnly:= ABody.NamedChild(I) else Exit;
  if LOnly.IsNull then Exit;
  var LValue: TTSNode:= Default(TTSNode);
  if LOnly.NodeType = 'assignment' then
  begin
    if AUnit.Key(LOnly.ChildByField('lhs')) = RESULT_NAME then LValue:= LOnly.ChildByField('rhs');
  end
  else if (LOnly.NodeType = 'statement') and (LOnly.NamedChildCount > 0) and (LOnly.NamedChild(0).NodeType = N_CALL)
      and (AUnit.Key(LOnly.NamedChild(0).ChildByField('entity')) = EXIT_NAME) then
    LValue:= TBugShapeUnit.Arg(LOnly.NamedChild(0), 0);
  if (not LValue.IsNull) and MatchStr(LValue.NodeType, ['kTrue', 'kFalse']) then Result:= AUnit.Text(LValue);
end;

function CheckEqualsConstant(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LItem: TEqualsBody in EqualsBodies(AUnit) do
  begin
    var LAnswer: string:= ConstantAnswer(AUnit, LItem.Body);
    if LAnswer <> '' then
      Result:= Result + [AUnit.Finding(RULE_EQUALS_CONSTANT, LItem.Header, Format(MSG_CONSTANT, [LItem.ClassNameText, LAnswer]))];
  end;
end;

type
  { One walk of an Equals body: the guards, the locals that hold the cast argument and the first dereference. }
  TNilScan = class
  strict private
    FUnit: TBugShapeUnit;
    FAliases: TDictionary<string, Boolean>;
    FGuarded: Boolean;
    FDeref: TTSNode;
    function IsArgument(const ANode: TTSNode): Boolean;
  public
    constructor Create(AUnit: TBugShapeUnit; const AParam: string);
    destructor Destroy; override;
    procedure Walk(const ANode: TTSNode);
    property Guarded: Boolean read FGuarded;
    property Deref: TTSNode read FDeref;
  end;

constructor TNilScan.Create(AUnit: TBugShapeUnit; const AParam: string);
begin
  inherited Create;
  FUnit:= AUnit;
  FAliases:= TDictionary<string, Boolean>.Create;
  FAliases.Add(AParam, True);
  FDeref:= Default(TTSNode);
end;

destructor TNilScan.Destroy;
begin
  FAliases.Free;
  inherited Destroy;
end;

{ The parameter itself, `TFoo(P)`, `P as TFoo`, or a local one of those was assigned to. }
function TNilScan.IsArgument(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = N_IDENT then Exit(FAliases.ContainsKey(FUnit.Key(LNode)));
  if (LNode.NodeType = N_BINARY) and (TBugShapeUnit.Op(LNode) = 'kAs') then Exit(IsArgument(LNode.ChildByField('lhs')));
  Result:= (LNode.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(LNode) = 1)
    and StartsStr('t', FUnit.Key(LNode.ChildByField('entity'))) and IsArgument(TBugShapeUnit.Arg(LNode, 0));
end;

procedure TNilScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull or FGuarded then Exit;
  var LKind: string:= ANode.NodeType;
  if MatchStr(LKind, GUARD_NODES) or ((LKind = N_CALL) and MatchStr(FUnit.Key(ANode.ChildByField('entity')), GUARD_CALLS)) then
    FGuarded:= True
  else if (LKind = 'assignment') and IsArgument(ANode.ChildByField('rhs')) then
  begin
    var LTarget: TTSNode:= ANode.ChildByField('lhs');
    if LTarget.NodeType = 'varAssignDef' then LTarget:= LTarget.NamedChild(1);  // kVar, then the name
    if (not LTarget.IsNull) and (LTarget.NodeType = N_IDENT) then FAliases.AddOrSetValue(FUnit.Key(LTarget), True);
  end
  else if (LKind = N_DOT) and FDeref.IsNull and IsArgument(ANode.ChildByField('lhs')) then FDeref:= ANode;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
end;

function CheckEqualsNoNil(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LItem: TEqualsBody in EqualsBodies(AUnit) do
  begin
    if LItem.Param = '' then Continue;
    var LScan: TNilScan:= TNilScan.Create(AUnit, LItem.Param);
    try
      LScan.Walk(LItem.Body);
      if (not LScan.Guarded) and not LScan.Deref.IsNull then
        Result:= Result + [AUnit.Finding(RULE_EQUALS_NO_NIL_CHECK, LScan.Deref,
          Format(MSG_NO_NIL, [LItem.ClassNameText, AUnit.Text(LScan.Deref), LItem.Param]))];
    finally
      LScan.Free;
    end;
  end;
end;

{ True when some class of AClass's ancestry declares an Equals that does not take one TObject: the call may bind to it. }
function HasOwnEquals(AUnit: TBugShapeUnit; const AClass: string): Boolean;
begin
  Result:= False;
  for var LStore: ISymbolStore in [AUnit.Ctx.Store, AUnit.Ctx.LibStore] do
    if LStore <> nil then
      for var LSym: TSymbol in LStore.FindSymbolsByNameOfKinds(EQUALS_NAME, [skMethod, skFunction]) do
      begin
        if (LSym.ParentId = 0) or (LSym.Signature.ToLower.Contains(': tobject)') and not LSym.Signature.Contains(',')) then Continue;
        if AUnit.Reader.Descends(AClass, CmpLeaf(LStore.GetSymbolById(LSym.ParentId).Name)) <> tdNo then Exit(True);
      end;
end;

function IsClassName(AUnit: TBugShapeUnit; const AType: string): Boolean;
begin
  Result:= (AType <> '') and (AUnit.Reader.Descends(AType, ROOT_CLASS) = tdYes);
end;

function MemberOwner(AUnit: TBugShapeUnit; const ANode: TTSNode; const AMember: string): TTSNode;
begin
  Result:= if (not ANode.IsNull) and (ANode.NodeType = N_DOT) and (AUnit.Key(ANode.ChildByField('rhs')) = AMember) then
    ANode.ChildByField('lhs') else Default(TTSNode);
end;

function CheckEqualsUnrelated(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if not AUnit.Reader.Ready then Exit;
  for var LNode: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    var LOwner: TTSNode:= MemberOwner(AUnit, LNode.ChildByField('entity'), EQUALS_NAME);
    if LOwner.IsNull or (TBugShapeUnit.ArgCount(LNode) <> 1) then Continue;
    var LLeft: string:= AUnit.TypeOf(LOwner);
    var LRight: string:= AUnit.TypeOf(TBugShapeUnit.Arg(LNode, 0));
    if IsClassName(AUnit, LLeft) and IsClassName(AUnit, LRight) and (AUnit.Reader.Descends(LLeft, LRight) = tdNo)
        and (AUnit.Reader.Descends(LRight, LLeft) = tdNo) and not HasOwnEquals(AUnit, LLeft) then
      Result:= Result + [AUnit.Finding(RULE_EQUALS_UNRELATED, LNode, Format(MSG_UNRELATED, [AUnit.Text(LNode), LLeft, LRight]))];
  end;
  for var LNode: TTSNode in AUnit.Nodes(N_BINARY) do
  begin
    if not MatchStr(TBugShapeUnit.Op(LNode), ['kEq', 'kNeq']) then Continue;
    var LOwner: TTSNode:= MemberOwner(AUnit, TBugShapeUnit.Strip(LNode.ChildByField('lhs')), CLASS_TYPE);
    var LClass: TTSNode:= TBugShapeUnit.Strip(LNode.ChildByField('rhs'));
    if LOwner.IsNull or (LClass.NodeType <> N_IDENT) then Continue;
    var LLeft: string:= AUnit.TypeOf(LOwner);
    if IsClassName(AUnit, LLeft) and IsClassName(AUnit, AUnit.Text(LClass)) and (AUnit.Reader.Descends(AUnit.Text(LClass), LLeft) = tdNo) then
      Result:= Result + [AUnit.Finding(RULE_EQUALS_UNRELATED, LNode,
        Format(MSG_CLASS_TYPE, [AUnit.Text(LNode), AUnit.Text(LOwner), LLeft, AUnit.Text(LClass)]))];
  end;
end;

end.
