unit DRagLint.V270.NilUse;

{ A reference that is nil on every path that reaches a use: `L:= nil; L.Run;`, `if X = nil then X.Run`, the else branch of
  `if X <> nil`, the code after `while X <> nil do`.

  One walk over the statements of a routine with a set of facts "this variable is nil". A branch copies the set, a join keeps
  what both sides have, a loop or try body first loses everything it may change. Everything the walk does not understand
  (goto, asm, an address taken, a `with` body) loses facts, never adds one. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a reference used where it is nil on every path.</summary>
  RULE_NIL_THEN_USED = 'nil-then-used';

/// <summary>Finds the uses of a variable that is nil on every path that reaches them.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per use, on the use; the message says where the variable became nil. A use is a member of a class or
/// interface reference, `P^`, an index, a call of a procedural variable. The variable is a local, a parameter, Result, or a
/// field or unit variable; the last two lose the fact at every call that could change them. Silent for Free, DisposeOf,
/// constructors, class methods, members of a helper, methods that test Self for nil, a member the index does not know, a
/// dotted reference (A.B may be a property that creates on demand), and routines with goto, asm or compiler directives.</returns>
/// <remarks>Members of a class or an interface need a project index; `P^`, an index and a procedural call do not.</remarks>
function CheckNilUse(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  DRagLint.Analysis.Cfg,
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Encoding { TryReadSourceBytes }
  , DRagLint.V270.ClassChain
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_NIL = 'kNil';
  N_LAMBDA = 'lambda';
  N_ROUTINE = 'defProc';
  N_NEW_VAR = 'varAssignDef';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_NAME = 'name';
  F_BODY = 'body';
  F_ENTITY = 'entity';
  F_OPERAND = 'operand';
  N_UNARY = 'exprUnary';
  F_CONDITION = 'condition';
  SELF_PREFIX = 'self.';
  NAME_RESULT = 'result';
  NAME_ASSIGNED = 'assigned';
  NAME_FREE_AND_NIL = 'freeandnil';
  NIL_SAFE_MEMBERS: array[0..1] of string = ('free', 'disposeof');
  { calls that do not evaluate their argument, or are defined for nil }
  NIL_SAFE_CALLS: array[0..6] of string = ('sizeof', 'typeinfo', 'length', 'high', 'low', 'default', 'gettypekind');
  LEAVING_NAMES: array[0..5] of string = ('exit', 'break', 'continue', 'abort', 'halt', 'runerror');
  RE_SELF_TEST = '(?i)\bassigned\s*\(\s*self\s*\)|\bself\s*(=|<>)\s*nil\b|\bnil\s*(=|<>)\s*self\b';
  MSG_USED = '%s is nil here on every path (%s on line %d): this use fails at run time';
  HOW_SET = 'set to nil';
  HOW_TESTED = 'the nil test';

type
  { "Name is nil", and why. }
  TNilFact = record
    Name: string;
    Line: Integer;
    How : string;
  end;

  { The facts at one point; Dead after a statement that leaves. }
  TNilState = record
    Dead : Boolean;
    Facts: TArray<TNilFact>;
    function IndexOf(const AName: string): Integer;
    procedure Drop(const AName: string);
    procedure Add(const AName: string; ALine: Integer; const AHow: string);
  end;

  { One unit's walk; one routine at a time. }
  TNilWalk = class  // dl:ok high-response@4dd0 -- REVIEWED 2026-12-25 INT27: one walk with one method per kind of node; a split only moves the calls
  strict private
    FUnit    : TBugShapeUnit;
    FChains  : TClassChain;
    FAccessors: TDictionary<string, Boolean>; { names of the properties and methods of the unit's classes }
    FOwn     : TDictionary<string, Boolean>; { locals of the routine that nothing else can reach }
    FRoutine : TTSNode;
    FQuiet   : Integer; { > 0: walk for the facts only }
    FFindings: TArray<TLintFinding>;
    procedure CollectAccessors;
    procedure CollectOwn(const ANode: TTSNode);
    procedure DropShared(const ANode: TTSNode; AInner: Boolean);
    function IsWalkable(const ANode: TTSNode): Boolean;
    function RefName(const ANode: TTSNode): string;
    function RefType(const ANode: TTSNode): string;
    function IsVariable(const AIdent: TTSNode): Boolean;
    procedure DropReachable(var AState: TNilState);
    procedure DropTouched(const ANode: TTSNode; var AState: TNilState);
    class function TestsSelf(const AClass: TChainClass; const AMethod: TSymbol): Boolean; static;
    function MemberNeedsObject(const AType, AMember: string): Boolean;
    procedure Report(const ARef, AUse: TTSNode; var AState: TNilState);
    procedure Condition(const ANode: TTSNode; const AState: TNilState; out ATrue, AFalse: TNilState);
    function NilTest(const ANode: TTSNode; out ARef: TTSNode; out ATrueIsNil: Boolean): Boolean;
    procedure EvalDot(const ANode: TTSNode; var AState: TNilState);
    procedure EvalCall(const ANode: TTSNode; var AState: TNilState);
    procedure EvalSubscript(const ANode: TTSNode; var AState: TNilState);
    procedure EvalIf(const ANode: TTSNode; var AState: TNilState);
    procedure EvalUnary(const ANode: TTSNode; var AState: TNilState);
    procedure EvalChildren(const ANode: TTSNode; var AState: TNilState);
    procedure Eval(const ANode: TTSNode; var AState: TNilState);
    procedure Assign(const ANode: TTSNode; var AState: TNilState);
    procedure ExecList(const ANode: TTSNode; AFirst: Integer; var AState: TNilState);
    procedure ExecCase(const ANode: TTSNode; var AState: TNilState);
    procedure ExecWhile(const ANode: TTSNode; var AState: TNilState);
    procedure ExecRepeat(const ANode: TTSNode; var AState: TNilState);
    procedure ExecFor(const ANode: TTSNode; var AState: TNilState);
    procedure ExecTry(const ANode: TTSNode; var AState: TNilState);
    procedure ExecStatement(const ANode: TTSNode; var AState: TNilState);
    procedure Exec(const ANode: TTSNode; var AState: TNilState);
  public
    constructor Create(AUnit: TBugShapeUnit);
    destructor Destroy; override;
    procedure Routine(const ARoutine: TTSNode);
    property Findings: TArray<TLintFinding> read FFindings;
  end;

function TNilState.IndexOf(const AName: string): Integer;
begin
  for var I: Integer:= 0 to High(Facts) do
    if Facts[I].Name = AName then Exit(I);
  Result:= -1;
end;

procedure TNilState.Drop(const AName: string);
begin
  var LAt: Integer:= IndexOf(AName);
  if LAt >= 0 then
  begin
    Facts:= Copy(Facts);
    Delete(Facts, LAt, 1);
  end;
end;

procedure TNilState.Add(const AName: string; ALine: Integer; const AHow: string);
var
  LFact: TNilFact;
begin
  if IndexOf(AName) >= 0 then Exit;
  LFact.Name:= AName;
  LFact.Line:= ALine;
  LFact.How:= AHow;
  Facts:= Facts + [LFact];
end;

{ What holds after two paths meet: the facts both have; a path that left does not count. }
function Join(const ALeft, ARight: TNilState): TNilState;
begin
  if ALeft.Dead then Exit(ARight);
  if ARight.Dead then Exit(ALeft);
  Result:= Default(TNilState);
  for var LFact: TNilFact in ALeft.Facts do
    if ARight.IndexOf(LFact.Name) >= 0 then Result.Facts:= Result.Facts + [LFact];
end;

function IsKeyword(const ANode: TTSNode): Boolean;
begin
  var LKind: string:= ANode.NodeType;
  Result:= (Length(LKind) > 1) and (LKind[1] = 'k') and CharInSet(LKind[2], ['A'..'Z']) or (LKind = 'comment');
end;

{ The name a statement or call starts with, `exit` for `Exit(X)`; '' for anything else. }
{ What a dereference applies to. The grammar reads `not P^` and `-P^` as `(not P)^`: the sign stands inside the dereference. ASigned says
  so. }
function HatOperand(const AHat: TTSNode; out ASigned: Boolean): TTSNode;
begin
  Result:= AHat.ChildByField(F_OPERAND);
  ASigned:= False;
  while (not Result.IsNull) and (Result.NodeType = N_UNARY) and MatchStr(TBugShapeUnit.Op(Result), ['kNot', 'kSub', 'kAdd']) do
  begin
    ASigned:= True;
    Result := Result.ChildByField(F_OPERAND);
  end;
end;

function CalleeName(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= if ANode.NodeType = N_CALL then ANode.ChildByField(F_ENTITY) else ANode;
  Result:= if LNode.NodeType = N_IDENT then AUnit.Key(LNode) else '';
end;

{ True when ANode holds a break or continue, of this loop or an inner one. }
function HasJump(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull then Exit(False);  // `repeat until X;` has no body
  if (ANode.NodeType = N_IDENT) and MatchStr(AUnit.Key(ANode), ['break', 'continue']) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if HasJump(AUnit, ANode.NamedChild(I)) then Exit(True);
  Result:= False;
end;

constructor TNilWalk.Create(AUnit: TBugShapeUnit);
begin
  inherited Create;
  FUnit:= AUnit;
  FChains:= TClassChain.Make(AUnit.Ctx.Store, AUnit.Ctx.LibStore);
  FAccessors:= TDictionary<string, Boolean>.Create;
  FOwn:= TDictionary<string, Boolean>.Create;
  CollectAccessors;
end;

destructor TNilWalk.Destroy;
begin
  FOwn.Free;
  FAccessors.Free;
  inherited Destroy;
end;

{ A field named like a property or method of another class of the unit cannot be told apart by name: such names are left out. }
procedure TNilWalk.CollectAccessors;

  procedure Scan(const ANode: TTSNode);
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      var LChild: TTSNode:= ANode.NamedChild(I);
      if LChild.NodeType = 'declSection' then Scan(LChild)
      else if MatchStr(LChild.NodeType, ['declProp', 'declProc']) then FAccessors.AddOrSetValue(FUnit.Key(LChild.ChildByField(F_NAME)), True);
    end;
  end;

begin
  for var LClass: TTSNode in FUnit.Nodes('declClass') do Scan(LClass);
end;

{ The parameters, variables and inline variables of the routine itself. }
procedure TNilWalk.CollectOwn(const ANode: TTSNode);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if MatchStr(LChild.NodeType, [N_ROUTINE, N_LAMBDA]) then Continue;
    if MatchStr(LChild.NodeType, ['declVar', 'declArg', 'varDef', N_NEW_VAR]) then
      for var J: Integer:= 0 to LChild.NamedChildCount - 1 do
        if LChild.NamedChild(J).NodeType = N_IDENT then FOwn.AddOrSetValue(FUnit.Key(LChild.NamedChild(J)), True);
    CollectOwn(LChild);
  end;
end;

{ Takes the locals out of FOwn that a nested routine or anonymous method names, or whose address is taken. }
procedure TNilWalk.DropShared(const ANode: TTSNode; AInner: Boolean);
begin
  if AInner and (ANode.NodeType = N_IDENT) then FOwn.Remove(FUnit.Key(ANode));
  if (ANode.NodeType = 'exprUnary') and (TBugShapeUnit.Op(ANode) = 'kAt') then FOwn.Remove(FUnit.Key(ANode.ChildByField(F_OPERAND)));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    DropShared(LChild, AInner or MatchStr(LChild.NodeType, [N_ROUTINE, N_LAMBDA]));
  end;
end;

function TNilWalk.IsWalkable(const ANode: TTSNode): Boolean;
begin
  var LKind: string:= ANode.NodeType;
  if MatchStr(LKind, ['goto', 'label', 'declLabels', 'kAbsolute']) or StartsStr('asm', LKind) then Exit(False);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if not IsWalkable(ANode.NamedChild(I)) then Exit(False);
  Result:= True;
end;

{ True for a name declared as a variable: a local, a parameter, Result, or a field or variable of this unit. }
function TNilWalk.IsVariable(const AIdent: TTSNode): Boolean;
begin
  var LName: string:= FUnit.Key(AIdent);
  Result:= (LName = NAME_RESULT) or FUnit.IsLocalName(AIdent) or ((FUnit.DeclText(AIdent) <> '') and not FAccessors.ContainsKey(LName));
end;

{ The name of the variable ANode is, `Self.` cut off; '' for every other expression. }
function TNilWalk.RefName(const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit;
  if (LNode.NodeType = N_DOT) and (FUnit.Key(LNode.ChildByField(F_LHS)) = Copy(SELF_PREFIX, 1, Length(SELF_PREFIX) - 1)) then
  begin
    LNode:= LNode.ChildByField(F_RHS);
    if FUnit.IsLocalName(LNode) then Exit;
  end;
  if (LNode.NodeType = N_IDENT) and IsVariable(LNode) then Result:= FUnit.Key(LNode);
end;

function TNilWalk.RefType(const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.NodeType = N_DOT then LNode:= LNode.ChildByField(F_RHS);
  if FUnit.Key(LNode) = NAME_RESULT then Exit(FUnit.Text(FRoutine.ChildByField('header').ChildByField('type')).Trim);
  Result:= FUnit.DeclText(LNode).Trim;
  if Result = '' then Result:= FUnit.TypeOf(LNode);
end;

{ A call of unknown code: only the locals nothing else can reach keep their facts. }
procedure TNilWalk.DropReachable(var AState: TNilState);
begin
  for var I: Integer:= High(AState.Facts) downto 0 do
    if not FOwn.ContainsKey(AState.Facts[I].Name) and (AState.Facts[I].Name <> NAME_RESULT) then AState.Drop(AState.Facts[I].Name);
end;

{ Drops every fact that running ANode, in whole or in part, could end. }
procedure TNilWalk.DropTouched(const ANode: TTSNode; var AState: TNilState);
begin
  if ANode.IsNull or (AState.Facts = nil) or MatchStr(ANode.NodeType, [N_LAMBDA, N_ROUTINE]) then Exit;
  var LKind: string:= ANode.NodeType;
  if LKind = 'assignment' then
  begin
    var LTarget: TTSNode:= ANode.ChildByField(F_LHS);
    if LTarget.NodeType = N_NEW_VAR then LTarget:= ShapeChild(LTarget, N_IDENT);
    AState.Drop(RefName(LTarget));
  end
  else if LKind = 'foreach' then
  begin
    var LTarget: TTSNode:= ANode.ChildByField('iterator');
    if LTarget.NodeType = N_NEW_VAR then LTarget:= ShapeChild(LTarget, N_IDENT);
    AState.Drop(RefName(LTarget));
  end
  else if LKind = N_CALL then
  begin
    for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ANode) - 1 do AState.Drop(RefName(TBugShapeUnit.Arg(ANode, I)));
    DropReachable(AState);
  end
  else if (LKind = N_DOT) or (LKind = 'inherited') or ((LKind = N_IDENT) and not IsVariable(ANode)) then DropReachable(AState);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do DropTouched(ANode.NamedChild(I), AState);
end;

{ True when the body of a method tests Self for nil; also when its source cannot be read. }
class function TNilWalk.TestsSelf(const AClass: TChainClass; const AMethod: TSymbol): Boolean;
begin
  if AMethod.IsVirtual or (AMethod.Kind <> skMethod) then Exit(False);
  var LFile: Int64:= if AMethod.ImplFileId > 0 then AMethod.ImplFileId else AMethod.FileId;
  if AMethod.ImplStartLine <= 0 then Exit(False);
  var LPath: string:= AClass.Store.GetFilePath(LFile);
  var LBytes: TBytes;
  if not TFile.Exists(LPath) or not TryReadSourceBytes(LPath, LBytes) then Exit(True);
  var LLines: TArray<string>:= TSourcePage.ByteText(LBytes).Split([#10]);
  var LBody: string:= string.Join(#10, Copy(LLines, AMethod.ImplStartLine - 1, AMethod.ImplEndLine - AMethod.ImplStartLine + 1)) + #10;
  Result:= TRegEx.IsMatch(LBody, RE_SELF_TEST);
end;

{ True when reaching AMember through a nil reference of type AType is proven to fail. }
function TNilWalk.MemberNeedsObject(const AType, AMember: string): Boolean;
begin
  Result:= False;
  if MatchText(AMember, NIL_SAFE_MEMBERS) or (AType = '') or (FUnit.Ctx.Store = nil) then Exit;
  var LChain: TArray<TChainClass>:= FChains.Classes(AType, FUnit.Ctx.FileId);
  if LChain = nil then
  begin
    var LCategory: TTypeCategory:= CategoryInReach(FUnit.Ctx.Store, AType, FUnit.Ctx.FileId);
    if (LCategory = tcUnknown) and (FUnit.Ctx.LibStore <> nil) then LCategory:= FUnit.Ctx.LibStore.ResolveTypeCategory(AType, 0);
    Exit(LCategory = tcInterface);
  end;
  if LChain[0].Symbol.Kind <> skClass then Exit;
  for var LClass: TChainClass in LChain do
  begin
    if FChains.HelperHas(LClass, AMember) then Exit;
    var LMember: TSymbol:= TClassChain.Member(LClass, AMember);
    if LMember.Id = 0 then Continue;
    Exit((LMember.Kind in [skField, skProperty, skMethod, skDestructor]) and not LMember.IsClassMethod and not TestsSelf(LClass, LMember));
  end;
end;

procedure TNilWalk.Report(const ARef, AUse: TTSNode; var AState: TNilState);
begin
  var LName: string:= RefName(ARef);
  var LAt: Integer:= AState.IndexOf(LName);
  if LAt < 0 then Exit;
  if FQuiet = 0 then
    FFindings:= FFindings + [FUnit.Finding(RULE_NIL_THEN_USED, AUse,
      Format(MSG_USED, [FUnit.Text(ARef), AState.Facts[LAt].How, AState.Facts[LAt].Line]))];
  AState.Drop(LName);
end;

{ `X = nil`, `X <> nil`, `Assigned(X)` in any order. }
function TNilWalk.NilTest(const ANode: TTSNode; out ARef: TTSNode; out ATrueIsNil: Boolean): Boolean;
begin
  ARef:= Default(TTSNode);
  ATrueIsNil:= False;
  if (ANode.NodeType = N_CALL) and (CalleeName(FUnit, ANode) = NAME_ASSIGNED) then ARef:= TBugShapeUnit.Arg(ANode, 0)
  else if ANode.NodeType = 'exprBinary' then
  begin
    var LOp: string:= TBugShapeUnit.Op(ANode);
    if not MatchStr(LOp, ['kEq', 'kNeq']) then Exit(False);
    ATrueIsNil:= LOp = 'kEq';
    if ANode.ChildByField(F_RHS).NodeType = N_NIL then ARef:= ANode.ChildByField(F_LHS)
    else if ANode.ChildByField(F_LHS).NodeType = N_NIL then ARef:= ANode.ChildByField(F_RHS);
  end;
  Result:= (not ARef.IsNull) and (RefName(ARef) <> '');
end;

procedure TNilWalk.Condition(const ANode: TTSNode; const AState: TNilState; out ATrue, AFalse: TNilState);
var
  LRef      : TTSNode;
  LTrueIsNil: Boolean;
  LMid      : TNilState;
begin
  ATrue:= AState;
  AFalse:= AState;
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull or AState.Dead then Exit;
  var LOp: string:= if MatchStr(LNode.NodeType, ['exprBinary', 'exprUnary']) then TBugShapeUnit.Op(LNode) else '';
  if LOp = 'kNot' then Condition(LNode.ChildByField(F_OPERAND), AState, AFalse, ATrue)
  else if LOp = 'kAnd' then
  begin
    Condition(LNode.ChildByField(F_LHS), AState, LMid, AFalse);
    var LFirst: TNilState:= AFalse;
    Condition(LNode.ChildByField(F_RHS), LMid, ATrue, AFalse);
    AFalse:= Join(LFirst, AFalse);
  end
  else if LOp = 'kOr' then
  begin
    Condition(LNode.ChildByField(F_LHS), AState, ATrue, LMid);
    var LFirst: TNilState:= ATrue;
    Condition(LNode.ChildByField(F_RHS), LMid, ATrue, AFalse);
    ATrue:= Join(LFirst, ATrue);
  end
  else if NilTest(LNode, LRef, LTrueIsNil) then
  begin
    var LName: string:= RefName(LRef);
    { known to be nil already: the other answer never comes }
    ATrue.Dead:= not LTrueIsNil and (AState.IndexOf(LName) >= 0);
    AFalse.Dead:= LTrueIsNil and (AState.IndexOf(LName) >= 0);
    if LTrueIsNil then ATrue.Add(LName, TBugShapeUnit.LineOf(LNode), HOW_TESTED)
    else AFalse.Add(LName, TBugShapeUnit.LineOf(LNode), HOW_TESTED);
  end
  { `nil is TFoo` is False }
  else if (LOp = 'kIs') and (AState.IndexOf(RefName(LNode.ChildByField(F_LHS))) >= 0) then ATrue.Dead:= True
  else
  begin
    Eval(LNode, ATrue);
    AFalse:= ATrue;
  end;
end;

procedure TNilWalk.EvalDot(const ANode: TTSNode; var AState: TNilState);
begin
  var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
  if RefName(ANode) <> '' then Exit;
  { `TFoo(P^).Member`: a cast to a class reads the reference P points to }
  if (LLeft.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(LLeft) = 1) then
  begin
    var LArg: TTSNode:= TBugShapeUnit.Arg(LLeft, 0);
    if (LArg.NodeType = 'exprUnary') and (FChains.Classes(FUnit.Text(LLeft.ChildByField(F_ENTITY)), FUnit.Ctx.FileId) <> nil) then EvalUnary(LArg, AState);
  end;  if AState.IndexOf(RefName(LLeft)) < 0 then Eval(LLeft, AState)
  else if MemberNeedsObject(RefType(LLeft), FUnit.Text(ANode.ChildByField(F_RHS))) then Report(LLeft, ANode, AState);
  DropReachable(AState);
end;

procedure TNilWalk.EvalCall(const ANode: TTSNode; var AState: TNilState);
begin
  var LCallee: string:= CalleeName(FUnit, ANode);
  if (LCallee = NAME_ASSIGNED) or MatchStr(LCallee, NIL_SAFE_CALLS) then Exit;
  var LEntity: TTSNode:= ANode.ChildByField(F_ENTITY);
  if AState.IndexOf(RefName(LEntity)) >= 0 then Report(LEntity, ANode, AState)
  else Eval(LEntity, AState);
  for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ANode) - 1 do
  begin
    var LArg: TTSNode:= TBugShapeUnit.Arg(ANode, I);
    { `P^` as a whole argument of a var parameter hands over the address and reads nothing }
    var LSigned: Boolean:= False;
    var LPointer: TTSNode:= Default(TTSNode);
    if (LArg.NodeType = N_UNARY) and (TBugShapeUnit.Op(LArg) = 'kHat') then LPointer:= HatOperand(LArg, LSigned);
    if LPointer.IsNull or LSigned then Eval(LArg, AState)
    else if AState.IndexOf(RefName(LPointer)) < 0 then Eval(LPointer, AState);
  end;  for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ANode) - 1 do AState.Drop(RefName(TBugShapeUnit.Arg(ANode, I)));
  DropReachable(AState);
  if LCallee = NAME_FREE_AND_NIL then
  begin
    var LName: string:= RefName(TBugShapeUnit.Arg(ANode, 0));
    if LName <> '' then AState.Add(LName, TBugShapeUnit.LineOf(ANode), HOW_SET);
  end;
end;

procedure TNilWalk.EvalSubscript(const ANode: TTSNode; var AState: TNilState);
begin
  var LEntity: TTSNode:= ANode.ChildByField(F_ENTITY);
  if AState.IndexOf(RefName(LEntity)) >= 0 then Report(LEntity, ANode, AState)
  else Eval(LEntity, AState);
  Eval(ANode.ChildByField('args'), AState);
  DropReachable(AState);
end;

{ `if`, `if .. else` and the if expression. }
procedure TNilWalk.EvalIf(const ANode: TTSNode; var AState: TNilState);
var
  LTrue: TNilState;
  LFalse: TNilState;
begin
  Condition(ANode.ChildByField(F_CONDITION), AState, LTrue, LFalse);
  Exec(ANode.ChildByField('then'), LTrue);
  Exec(OwnElse(ANode), LFalse);
  AState:= Join(LTrue, LFalse);
end;

procedure TNilWalk.EvalUnary(const ANode: TTSNode; var AState: TNilState);
begin
  var LOp: string:= TBugShapeUnit.Op(ANode);
  if LOp = 'kAt' then Exit;
  var LSigned: Boolean;
  var LOperand: TTSNode:= if LOp = 'kHat' then HatOperand(ANode, LSigned) else ANode.ChildByField(F_OPERAND);
  if (LOp = 'kHat') and (AState.IndexOf(RefName(LOperand)) >= 0) then Report(LOperand, ANode, AState)
  else Eval(LOperand, AState);
end;

procedure TNilWalk.EvalChildren(const ANode: TTSNode; var AState: TNilState);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Eval(ANode.NamedChild(I), AState);
end;

procedure TNilWalk.Eval(const ANode: TTSNode; var AState: TNilState);
var
  LTrue: TNilState;
  LFalse: TNilState;
begin
  if ANode.IsNull or AState.Dead or IsKeyword(ANode) then Exit;
  var LKind: string:= ANode.NodeType;
  if MatchStr(LKind, [N_LAMBDA, N_ROUTINE, 'typeref', 'type']) then Exit;
  if LKind = N_DOT then EvalDot(ANode, AState)
  else if LKind = N_CALL then EvalCall(ANode, AState)
  else if LKind = 'exprSubscript' then EvalSubscript(ANode, AState)
  else if LKind = 'exprIf' then EvalIf(ANode, AState)
  else if (LKind = 'exprBinary') and MatchStr(TBugShapeUnit.Op(ANode), ['kAnd', 'kOr']) then
  begin
    Condition(ANode, AState, LTrue, LFalse);
    AState:= Join(LTrue, LFalse);
  end
  else if LKind = 'exprUnary' then EvalUnary(ANode, AState)
  else if (LKind = 'inherited') or ((LKind = N_IDENT) and not IsVariable(ANode)) then DropReachable(AState)
  else EvalChildren(ANode, AState);
end;

procedure TNilWalk.Assign(const ANode: TTSNode; var AState: TNilState);
begin
  var LTarget: TTSNode:= ANode.ChildByField(F_LHS);
  var LValue: TTSNode:= ANode.ChildByField(F_RHS);
  Eval(LValue, AState);
  if LTarget.NodeType = N_NEW_VAR then LTarget:= ShapeChild(LTarget, N_IDENT);
  var LName: string:= RefName(LTarget);
  if LName = '' then
  begin
    { a property setter runs code; so may an operator behind any other target }
    Eval(LTarget, AState);
    Exit;
  end;
  AState.Drop(LName);
  if (LValue.NodeType = N_NIL) and (TBugShapeUnit.Op(ANode) = 'kAssign') then AState.Add(LName, TBugShapeUnit.LineOf(ANode), HOW_SET);
end;

procedure TNilWalk.ExecList(const ANode: TTSNode; AFirst: Integer; var AState: TNilState);
begin
  for var I: Integer:= AFirst to ANode.NamedChildCount - 1 do
  begin
    if AState.Dead then Exit;
    Exec(ANode.NamedChild(I), AState);
  end;
end;

procedure TNilWalk.ExecCase(const ANode: TTSNode; var AState: TNilState);
begin
  var LAfter: TNilState:= Default(TNilState);
  LAfter.Dead:= True;
  var LHasElse: Boolean:= False;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = 'kElse' then
    begin
      LHasElse:= True;
      ExecList(ANode, I + 1, AState);
      LAfter:= Join(LAfter, AState);
      Break;
    end;
    if LChild.NodeType = 'caseCase' then
    begin
      var LArm: TNilState:= AState;
      Exec(LChild.ChildByField(F_BODY), LArm);
      LAfter:= Join(LAfter, LArm);
      var Lent: TTSNode:= IfWithElseOfCase(LChild.ChildByField(F_BODY));
      if Lent.IsNull then Continue;
      LHasElse:= True;
      Exec(Lent.ChildByField('else'), AState);
      ExecList(ANode, I + 1, AState); { the later statements of the else part follow as arms without a label }
      LAfter:= Join(LAfter, AState);
      Break;
    end
    else Eval(LChild, AState);
  end;
  AState:= if LHasElse then LAfter else Join(LAfter, AState);
end;

procedure TNilWalk.ExecWhile(const ANode: TTSNode; var AState: TNilState);
var
  LTrue: TNilState;
  LFalse: TNilState;
begin
  var LBody: TTSNode:= ANode.ChildByField(F_BODY);
  DropTouched(ANode, AState);
  Condition(ANode.ChildByField(F_CONDITION), AState, LTrue, LFalse);
  Exec(LBody, LTrue);
  if not HasJump(FUnit, LBody) then AState:= LFalse;
end;

procedure TNilWalk.ExecRepeat(const ANode: TTSNode; var AState: TNilState);
var
  LAgain: TNilState;
  LDone: TNilState;
begin
  var LBody: TTSNode:= ANode.ChildByField(F_BODY);
  DropTouched(ANode, AState);
  var LEnd: TNilState:= AState;
  Exec(LBody, LEnd);
  var LJumps: Boolean:= HasJump(FUnit, LBody);
  if LJumps or LEnd.Dead then LEnd:= AState;
  Condition(ANode.ChildByField(F_CONDITION), LEnd, LAgain, LDone);
  if not LJumps then AState:= LAgain;
end;

{ `for .. to` and `for .. in`: the body runs any number of times. }
procedure TNilWalk.ExecFor(const ANode: TTSNode; var AState: TNilState);
begin
  var LBody: TTSNode:= ANode.ChildByField(F_BODY);
  var LIterator: TTSNode:= ANode.ChildByField('iterator');
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if ANode.NamedChild(I).StartByte < LBody.StartByte then
      if ANode.NamedChild(I).NodeType = 'assignment' then Assign(ANode.NamedChild(I), AState)
      else if LIterator.IsNull or (ANode.NamedChild(I).StartByte <> LIterator.StartByte) then Eval(ANode.NamedChild(I), AState);
  DropTouched(ANode, AState);
  var LInside: TNilState:= AState;
  Exec(LBody, LInside);
end;

procedure TNilWalk.ExecTry(const ANode: TTSNode; var AState: TNilState);
begin
  var LBody: TTSNode:= ANode.ChildByField('try');
  { what a handler sees: the body stopped anywhere }
  var LBroken: TNilState:= AState;
  DropTouched(LBody, LBroken);
  Exec(LBody, AState);
  var LAfter: TNilState:= AState;
  var LFinally: Boolean:= False;
  var LHandlers: Boolean:= False;
  var LSwallows: Boolean:= False;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = 'kFinally' then LFinally:= True
    else if LChild.NodeType = 'kExcept' then
    begin
      LHandlers:= True;
      LSwallows:= True;
    end
    else if LFinally and (LChild.NodeType = 'statements') then
    begin
      { once for the findings, for every way into the section; once for the facts after a normal end }
      var LAny: TNilState:= Join(AState, LBroken);
      Exec(LChild, LAny);
      Inc(FQuiet);
      Exec(LChild, LAfter);
      Dec(FQuiet);
    end
    else if LHandlers and not IsKeyword(LChild) then
    begin
      LSwallows:= False;
      var LHandler: TNilState:= LBroken;
      if LChild.NodeType = 'exceptionHandler' then Exec(LChild.ChildByField(F_BODY), LHandler)
      else ExecList(LChild, 0, LHandler);
      LAfter:= Join(LAfter, LHandler);
    end;
  end;
  { `except end` swallows the exception: the broken state goes on }
  if LSwallows then LAfter:= Join(LAfter, LBroken);
  AState:= LAfter;
end;

{ One simple statement: an expression, or a word that leaves. }
procedure TNilWalk.ExecStatement(const ANode: TTSNode; var AState: TNilState);
begin
  Eval(ANode, AState);
  if MatchStr(CalleeName(FUnit, ANode), LEAVING_NAMES) then AState.Dead:= True;
end;

procedure TNilWalk.Exec(const ANode: TTSNode; var AState: TNilState);
begin
  if ANode.IsNull or AState.Dead or IsKeyword(ANode) then Exit;
  var LKind: string:= ANode.NodeType;
  if MatchStr(LKind, ['block', 'statements', 'statement']) then ExecList(ANode, 0, AState)
  else if MatchStr(LKind, ['if', 'ifElse', 'exprIf']) then EvalIf(ANode, AState)
  else if LKind = 'assignment' then Assign(ANode, AState)
  else if LKind = 'case' then ExecCase(ANode, AState)
  else if LKind = 'while' then ExecWhile(ANode, AState)
  else if LKind = 'repeat' then ExecRepeat(ANode, AState)
  else if MatchStr(LKind, ['for', 'foreach']) then ExecFor(ANode, AState)
  else if LKind = 'try' then ExecTry(ANode, AState)
  else if LKind = 'raise' then
  begin
    EvalChildren(ANode, AState);
    AState.Dead:= True;
  end
  else if LKind = 'with' then
  begin
    Eval(ANode.ChildByField(F_ENTITY), AState);
    DropTouched(ANode, AState);
    DropReachable(AState);
  end
  else ExecStatement(ANode, AState);
end;

procedure TNilWalk.Routine(const ARoutine: TTSNode);
begin
  var LBody: TTSNode:= ARoutine.ChildByField(F_BODY);
  if LBody.IsNull or not IsWalkable(ARoutine) or FUnit.HasDirective(ARoutine) then Exit;
  FRoutine:= ARoutine;
  FOwn.Clear;
  CollectOwn(ARoutine);
  DropShared(ARoutine, False);
  var LState: TNilState:= Default(TNilState);
  Exec(LBody, LState);
end;

function CheckNilUse(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  var LWalk: TNilWalk:= TNilWalk.Create(AUnit);
  try
    for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do LWalk.Routine(LRoutine);
    Result:= LWalk.Findings;
  finally
    LWalk.Free;
  end;
end;

end.
