unit DRagLint.Diagnostics.ClassTests;

{ 2.18 -- which class tests of a unit speak for a cast: `X is T`, `X.ClassType = T`, `X.InheritsFrom(T)`.

  A test protects the code that only runs when it has said yes: the branch of its if, the code behind `if not (X is T) then Exit`,
  the rest of an `and`. It says nothing about the code before it, the other branch, or the code behind an if that goes on
  either way. Where a test stands outside a condition (Ok:= X is T, Assert(X is T)) the code behind it counts as protected:
  nobody follows the answer further. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

type
  /// <summary>Is the class AClass the class AAncestor or below it? Both names lower case, without a unit.</summary>
  TClassIsKindOf = reference to function(const AClass, AAncestor: string): Boolean;

  /// <summary>The class tests and constructions of one unit.</summary>
  /// <remarks>Keeps nodes of the tree: the parsed unit must live longer. Not thread-safe.</remarks>
  TClassTests = class
  strict private
    FSrc  : TBytes;
    FTests: TDictionary<string, TArray<TTSNode>>; { routine, operand and class -> its tests }
    FNamed: TDictionary<string, TArray<string>>;  { routine and operand -> the classes it is tested for }
    FTwins: TDictionary<string, TArray<TTSNode>>; { routine and operand -> comparisons of its class with that of another object }
    FBuilt: TDictionary<string, Boolean>;         { operand and class -> V := T.Create }
    function Text(const ANode: TTSNode): string;
    function ClassText(const ANode: TTSNode): string;
    function AsksClass(const AMember: TTSNode; const AMethod: string): Boolean;
    function SetName(const AAssign: TTSNode): string;
    function ArgumentsOf(const ACall: TTSNode): TTSNode;
    function GetsClass(const ACall: TTSNode; const AClass: string): Boolean;
    function ModelOf(const AValue: TTSNode): string;
    function IsAskedFor(const AValue, ACast: TTSNode; const AClass: string; const AIsKindOf: TClassIsKindOf): Boolean;
    procedure AddTest(const AOperand: TTSNode; const AClass: string; const ATest: TTSNode);
    procedure AddTwin(const AOne, AOther, ATest: TTSNode);
    procedure Collect(const ANode: TTSNode);
    function IsNegated(const ATest: TTSNode): Boolean;
    function Leaves(const ABranch: TTSNode): Boolean;
    function PassesBy(const AAssign, ACast: TTSNode): Boolean;
    function Assigns(const ANode, ACast: TTSNode; const AOperand: string; AFrom, AUpTo: Cardinal): Boolean;
    function AsksForNil(const AIf: TTSNode; const AOperand: string): Boolean;
    function Names(const ANode: TTSNode; const AName: string): Boolean;
    function IsSideOfIf(const AIf, ACast: TTSNode; AWhenTrue, AWhenFalse: Boolean; const AOperand: string): Boolean;
    function HasWitness(const ABranch, ACast: TTSNode; AOnlyFalse: Boolean): Boolean;
    function Reaches(const ATest, ACast: TTSNode; const AOperand: string): Boolean;
    function DeclaresParam(const AParams: TTSNode; const AName: string): Boolean;
    function IsClassOfSameCall(const ACast: TTSNode; const AOperand, AClass: string): Boolean;
    function IsTested(const ACast: TTSNode; const AOperand, AClass: string; const AIsKindOf: TClassIsKindOf): Boolean;
  public
    /// <summary>Reads the tests of a unit.</summary>
    /// <param name="ARoot">Its root node.</param>
    /// <param name="ASrc">The bytes the nodes come from.</param>
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes);
    destructor Destroy; override;
    /// <summary>Is the object in AOperand known to be an AClass where ACast stands?</summary>
    /// <param name="ACast">The cast, or any node at that place.</param>
    /// <param name="AOperand">The operand as written.</param>
    /// <param name="AClass">The class; type arguments and a unit in front do not count.</param>
    /// <param name="AIsKindOf">Knows which class descends from which; nil = only a test for AClass itself counts.</param>
    /// <returns>True after a test that has said yes, after a comparison of its class with that of an object so tested, for an object the unit
    /// itself made as an AClass, after the assignment of a value so tested, for the parameter of an anonymous method that goes into one call together with the class, for what
    /// a call returned that got the class itself (Find(TForm2)), and for a copy made from the class of an object so tested (TFieldClass(F.ClassType).Create).</returns>
    function Protects(const ACast: TTSNode; const AOperand, AClass: string; const AIsKindOf: TClassIsKindOf = nil): Boolean;
    /// <summary>What AOperand was set to last before ACast.</summary>
    /// <param name="ACast">The cast, or any node at that place.</param>
    /// <param name="AOperand">The operand as written.</param>
    /// <returns>The right side of the assignment; null when none is sure to have run last.</returns>
    function LastValue(const ACast: TTSNode; const AOperand: string): TTSNode;
  end;

implementation

uses
  DRagLint.Analysis.Cfg,
  System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding
  ;

const
  N_BINARY = 'exprBinary';
  N_UNARY = 'exprUnary';
  N_PARENS = 'exprParens';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_TYPE_DOT = 'typerefDot';
  N_ASSIGN = 'assignment';
  N_INLINE_VAR = 'varAssignDef'; { the left side of var X: T:= .. }
  N_IDENT = 'identifier';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_IF = 'if';
  N_IF_ELSE = 'ifElse';
  N_IF_VALUE = 'exprIf';
  N_CASE = 'case';
  N_WHILE = 'while';
  N_REPEAT = 'repeat';
  N_STATEMENT = 'statement';
  F_OPERATOR = 'operator';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ARGS = 'args';
  F_ENTITY = 'entity';
  F_CONDITION = 'condition';
  F_THEN = 'then';
  F_ELSE = 'else';
  F_BODY = 'body';
  NEGATION = 'not';
  CLASS_TYPE = 'ClassType';
  INHERITS_FROM = 'InheritsFrom';
  IS_CLASS = 'IsClass'; { IsClass(X, T): a helper of many libraries }
  CONSTRUCTOR_PREFIX = 'create';
  INHERITED_NEW_INSTANCE = 'inheritednewinstance';
  ANY_CLASS = '*'; { an object of the very class the routine runs for }
  { inside one of these a test may have been passed by }
  BRANCHES: array[0..7] of string = (N_IF, N_IF_ELSE, N_IF_VALUE, N_WHILE, N_REPEAT, 'for', 'foreach', N_CASE);
  { the last statement of a branch that does not come back; a routine named after an error raises it }
  LEAVING = '^\s*(exit|raise|continue|break|goto|halt|abort|([\w.]*\.)?\w*(raise|error|abort|fail|halt)\w*)\b';

{ The class a test or a construction names: without the not of `X is not T`, brackets, type arguments and the unit. }
function LeafOf(const AText: string): string;
begin
  Result:= TRegEx.Replace(AText.Trim, '^not\b\s*', '', [roIgnoreCase]);
  while Result.StartsWith('(') and Result.EndsWith(')') do Result:= Result.Substring(1, Length(Result) - 2).Trim;
  Result:= Result.Split(['<'])[0];
  Result:= Result.Substring(Result.LastIndexOf('.') + 1).Trim.ToLower;
end;

function LiesIn(const AInner, AOuter: TTSNode): Boolean;
begin
  Result:= not AInner.IsNull and not AOuter.IsNull and (AInner.StartByte >= AOuter.StartByte) and (AInner.EndByte <= AOuter.EndByte);
end;

{ The nearest routine or anonymous method around ANode, null outside. }
function CodeAround(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while not Result.IsNull and not MatchStr(Result.NodeType, [N_ROUTINE, N_LAMBDA]) do Result:= Result.Parent;
end;

{ The outermost routine around ANode as a key: a test says nothing about the same name in another routine. }
function ScopeKey(const ANode: TTSNode): string;
begin
  Result:= '';
  var Up: TTSNode:= ANode;
  while not Up.IsNull do
  begin
    if Up.NodeType = N_ROUTINE then Result:= Up.StartByte.ToString;
    Up:= Up.Parent;
  end;
  Result:= Result + '|';
end;

{ The one statement, or the last one of begin .. end. }
function LastStatement(const ABranch: TTSNode): TTSNode;
begin
  Result:= ABranch;
  while not Result.IsNull and MatchStr(Result.NodeType, [N_STATEMENT, 'block', 'statements']) do
  begin
    var Last: TTSNode:= Default(TTSNode);
    for var I: Integer:= 0 to Integer(Result.NamedChildCount) - 1 do
    begin
      var Kind: string:= Result.NamedChild(I).NodeType;
      if not MatchStr(Kind, ['comment', 'pp', 'kBegin', 'kEnd', 'kSemicolon']) then Last:= Result.NamedChild(I);
    end;
    { a bare word, Exit, is a statement with an identifier in it }
    if Last.IsNull or (Result.NodeType = N_STATEMENT) and not MatchStr(Last.NodeType, ['block', 'statements', N_IF, N_IF_ELSE]) then Exit;
    Result:= Last;
  end;
end;

{ TClassTests }

constructor TClassTests.Create(const ARoot: TTSNode; const ASrc: TBytes);
begin
  inherited Create;
  FSrc  := ASrc;
  FTests:= TDictionary<string, TArray<TTSNode>>.Create;
  FNamed:= TDictionary<string, TArray<string>>.Create;
  FTwins:= TDictionary<string, TArray<TTSNode>>.Create;
  FBuilt:= TDictionary<string, Boolean>.Create;
  Collect(ARoot);
end;

destructor TClassTests.Destroy;
begin
  FBuilt.Free;
  FTwins.Free;
  FNamed.Free;
  FTests.Free;
  inherited;
end;

function TClassTests.Text(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else TSourcePage.ByteText(FSrc, Integer(ANode.StartByte), Integer(ANode.EndByte - ANode.StartByte)).Trim;
end;

{ The class name a test is written with. Of `Unit.T` only the node of T: with IFDEF and ELSE around the class name the text of the
  whole holds both names. }
function TClassTests.ClassText(const ANode: TTSNode): string;
begin
  var Name: TTSNode:= ANode;
  if not Name.IsNull and MatchStr(Name.NodeType, [N_DOT, N_TYPE_DOT]) then Name:= Name.ChildByField(F_RHS);
  Result:= Text(Name);
end;

{ X.ClassType, X.InheritsFrom }
function TClassTests.AsksClass(const AMember: TTSNode; const AMethod: string): Boolean;
begin
  Result:= not AMember.IsNull and (AMember.NodeType = N_DOT) and SameText(Text(AMember.ChildByField(F_RHS)), AMethod);
end;

{ The variable an assignment sets, as written; of var X: T:= .. only X. }
function TClassTests.SetName(const AAssign: TTSNode): string;
begin
  var Target: TTSNode:= AAssign.ChildByField(F_LHS);
  if Target.IsNull or (Target.NodeType <> N_INLINE_VAR) then Exit(Text(Target));
  Result:= '';
  for var I: Integer:= 0 to Integer(Target.NamedChildCount) - 1 do
    if Target.NamedChild(I).NodeType = N_IDENT then Exit(Text(Target.NamedChild(I)));
end;

{ The argument list of a call, null for every other node. }
function TClassTests.ArgumentsOf(const ACall: TTSNode): TTSNode;
begin
  Result:= if ACall.IsNull or (ACall.NodeType <> N_CALL) then Default(TTSNode) else ACall.ChildByField(F_ARGS);
end;

{ One argument of the call is the class itself. }
function TClassTests.GetsClass(const ACall: TTSNode; const AClass: string): Boolean;
begin
  Result:= False;
  var List: TTSNode:= ArgumentsOf(ACall);
  if List.IsNull then Exit;
  for var I: Integer:= 0 to Integer(List.NamedChildCount) - 1 do
    if MatchStr(List.NamedChild(I).NodeType, [N_IDENT, N_DOT]) and (LeafOf(ClassText(List.NamedChild(I))) = AClass) then Exit(True);
end;

{ TFieldClass(F.ClassType).Create(..), the class also through a variable: the new object has the class of F. '' for every other value. }
function TClassTests.ModelOf(const AValue: TTSNode): string;
begin
  Result:= '';
  var Made: TTSNode:= if AValue.NodeType = N_CALL then AValue.ChildByField(F_ENTITY) else AValue;
  if Made.IsNull or (Made.NodeType <> N_DOT) or not StartsText(CONSTRUCTOR_PREFIX, Text(Made.ChildByField(F_RHS))) then Exit;
  var Kind: TTSNode:= Made.ChildByField(F_LHS);
  if not Kind.IsNull and (Kind.NodeType = N_IDENT) then Kind:= LastValue(AValue, Text(Kind));
  var List: TTSNode:= ArgumentsOf(Kind);
  if not List.IsNull and (List.NamedChildCount = 1) then Kind:= List.NamedChild(0);
  if AsksClass(Kind, CLASS_TYPE) then Result:= Text(Kind.ChildByField(F_LHS));
end;

{ AValue, which ACast casts, comes from a call that got the class, or is a copy made from the class of an object that is tested. }
function TClassTests.IsAskedFor(const AValue, ACast: TTSNode; const AClass: string; const AIsKindOf: TClassIsKindOf): Boolean;
begin
  if AValue.IsNull then Exit(False);
  if GetsClass(AValue, AClass) and not StartsText(CONSTRUCTOR_PREFIX, Text(AValue.ChildByField(F_ENTITY).ChildByField(F_RHS))) then Exit(True);
  var Model: string:= ModelOf(AValue);
  Result:= (Model <> '') and IsTested(ACast, Model, AClass, AIsKindOf)
    and not Assigns(CodeAround(ACast), Default(TTSNode), Model, AValue.EndByte, ACast.StartByte);
end;

procedure TClassTests.AddTest(const AOperand: TTSNode; const AClass: string; const ATest: TTSNode);
var
  Known  : TArray<TTSNode>;
  Classes: TArray<string>;
begin
  var Operand: string:= ScopeKey(ATest) + Text(AOperand).ToLower;
  var Key: string:= Operand + '|' + LeafOf(AClass);
  if FTests.TryGetValue(Key, Known) then
  begin
    FTests[Key]:= Known + [ATest];
    Exit;
  end;
  FTests.Add(Key, [ATest]);
  if not FNamed.TryGetValue(Operand, Classes) then Classes:= nil;
  FNamed.AddOrSetValue(Operand, Classes + [LeafOf(AClass)]);
end;

{ AOne.ClassType = AOther.ClassType: what is known of one is known of the other. }
procedure TClassTests.AddTwin(const AOne, AOther, ATest: TTSNode);
var
  Known: TArray<TTSNode>;
begin
  for var Operand: TTSNode in TArray<TTSNode>.Create(AOne, AOther) do
  begin
    var Key: string:= ScopeKey(ATest) + Text(Operand.ChildByField(F_LHS)).ToLower;
    if not FTwins.TryGetValue(Key, Known) then Known:= nil;
    FTwins.AddOrSetValue(Key, Known + [ATest]);
  end;
end;

procedure TClassTests.Collect(const ANode: TTSNode);

  { V := T.Create(..), and Result := inherited NewInstance }
  procedure Construction;
  begin
    var Value: string:= Text(ANode.ChildByField(F_RHS));
    var Built: string:= '';
    if SameText(Value.Replace(' ', ''), INHERITED_NEW_INSTANCE) then Built:= ANY_CLASS
    else
    begin
      Value:= Value.Split(['('])[0].Trim;
      var Dot: Integer:= Value.LastIndexOf('.');
      if (Dot > 0) and Value.Substring(Dot + 1).ToLower.StartsWith(CONSTRUCTOR_PREFIX) then Built:= LeafOf(Value.Substring(0, Dot));
    end;
    if Built <> '' then FBuilt.AddOrSetValue(SetName(ANode).ToLower + '|' + Built, True);
  end;

begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_BINARY then
  begin
    var Sign: string:= Text(ANode.ChildByField(F_OPERATOR)).ToLower;
    var Left: TTSNode:= ANode.ChildByField(F_LHS);
    var Right: TTSNode:= ANode.ChildByField(F_RHS);
    if Sign.StartsWith('is') then AddTest(Left, ClassText(Right), ANode)
    else if MatchStr(Sign, ['=', '<>']) and AsksClass(Left, CLASS_TYPE) then
      if AsksClass(Right, CLASS_TYPE) then AddTwin(Left, Right, ANode) else AddTest(Left.ChildByField(F_LHS), ClassText(Right), ANode);
  end
  else if ANode.NodeType = N_CALL then
  begin
    var Arguments: TTSNode:= ANode.ChildByField(F_ARGS);
    var Called: TTSNode:= ANode.ChildByField(F_ENTITY);
    if not Arguments.IsNull and (Arguments.NamedChildCount = 1) and AsksClass(Called, INHERITS_FROM) then
      AddTest(Called.ChildByField(F_LHS), ClassText(Arguments.NamedChild(0)), ANode)
    else if not Arguments.IsNull and (Arguments.NamedChildCount = 2) and SameText(Text(Called), IS_CLASS) then
      AddTest(Arguments.NamedChild(0), ClassText(Arguments.NamedChild(1)), ANode);
  end
  else if ANode.NodeType = N_ASSIGN then Construction;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Collect(ANode.NamedChild(I));
end;

{ `X is not T`, whose not the grammar gives to T, and `X.ClassType <> T`. }
function TClassTests.IsNegated(const ATest: TTSNode): Boolean;
begin
  if ATest.NodeType <> N_BINARY then Exit(False);
  var Sign: string:= Text(ATest.ChildByField(F_OPERATOR)).ToLower;
  Result:= (Sign = '<>') or Sign.EndsWith(NEGATION) or (ATest.ChildByField(F_RHS).NodeType = N_UNARY);
end;

{ ABranch never goes on behind its if. }
function TClassTests.Leaves(const ABranch: TTSNode): Boolean;
begin
  if ABranch.IsNull then Exit(False);
  var Last: TTSNode:= LastStatement(ABranch);
  if Last.IsNull then Exit(False);
  if Last.NodeType = N_IF_ELSE then Exit(Leaves(Last.ChildByField(F_THEN)) and Leaves(OwnElse(Last)));
  Result:= TRegEx.IsMatch(Text(Last), LEAVING, [roIgnoreCase]);
end;

{ Code that has run AAssign does not come to ACast: another branch of the same if or case, or a branch that leaves. }
function TClassTests.PassesBy(const AAssign, ACast: TTSNode): Boolean;
begin
  Result:= False;
  var Child: TTSNode:= AAssign;
  var Up: TTSNode:= AAssign.Parent;
  while not Up.IsNull do
  begin
    if MatchStr(Up.NodeType, [N_IF, N_IF_ELSE, N_CASE]) then
    begin
      if LiesIn(ACast, Up) then Exit(not LiesIn(ACast, Child));
      if Leaves(Child) then Exit(True);
    end;
    if LiesIn(ACast, Up) then Exit;
    Child:= Up;
    Up:= Up.Parent;
  end;
end;

{ An assignment to AOperand that stands between two bytes. ACast: the place that must still be reached behind it; null = anywhere. }
function TClassTests.Assigns(const ANode, ACast: TTSNode; const AOperand: string; AFrom, AUpTo: Cardinal): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.EndByte <= AFrom) or (ANode.StartByte >= AUpTo) then Exit;
  var StandsThere: Boolean:= (ANode.NodeType = N_ASSIGN) and (ANode.StartByte >= AFrom) and (ANode.EndByte <= AUpTo);
  if StandsThere and SameText(SetName(ANode), AOperand) and (ACast.IsNull or not PassesBy(ANode, ACast)) then Exit(True);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if Assigns(ANode.NamedChild(I), ACast, AOperand, AFrom, AUpTo) then Exit(True);
end;

{ `if X <> nil then begin if not (X is T) then raise .. end`: what passes the test by is nil, and nil may be cast. }
function TClassTests.AsksForNil(const AIf: TTSNode; const AOperand: string): Boolean;
begin
  Result:= MatchStr(AIf.NodeType, [N_IF, N_IF_ELSE])
    and MatchText(TRegEx.Replace(Text(AIf.ChildByField(F_CONDITION)), '\s+', ''), [AOperand + '=nil', AOperand + '<>nil', 'Assigned(' + AOperand + ')']);
end;

function TClassTests.Names(const ANode: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if ANode.IsNull then Exit;
  if (ANode.NodeType = N_IDENT) and SameText(Text(ANode), AName) then Exit(True);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if Names(ANode.NamedChild(I), AName) then Exit(True);
end;

{ if X is T then Found:= True; .. if Found then T(X): a condition around the cast, or before it, asks for what the tested branch sets.
  AOnlyFalse: the branch of an object that is no T, `if not (X is T) then Result:= False; .. if Result then T(X)`. }
function TClassTests.HasWitness(const ABranch, ACast: TTSNode; AOnlyFalse: Boolean): Boolean;
var
  Flags: TArray<string>;

  procedure Gather(const ANode: TTSNode);
  begin
    if ANode.IsNull then Exit;
    if (ANode.NodeType = N_ASSIGN) and (not AOnlyFalse or SameText(Text(ANode.ChildByField(F_RHS)), 'False')) then Flags:= Flags + [Text(ANode.ChildByField(F_LHS))];
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Gather(ANode.NamedChild(I));
  end;

  function IsAsked(const ANode: TTSNode): Boolean;
  begin
    Result:= False;
    if ANode.IsNull or (ANode.EndByte <= ABranch.EndByte) or (ANode.StartByte >= ACast.StartByte) then Exit;
    if MatchStr(ANode.NodeType, [N_IF, N_IF_ELSE, N_IF_VALUE, N_WHILE]) and (ANode.ChildByField(F_CONDITION).StartByte >= ABranch.EndByte) then
      for var Flag: string in Flags do
        if Names(ANode.ChildByField(F_CONDITION), Flag) then Exit(True);
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
      if IsAsked(ANode.NamedChild(I)) then Exit(True);
  end;

begin
  Flags:= nil;
  Gather(ABranch);
  Result:= (Flags <> nil) and IsAsked(CodeAround(ACast));
end;

{ The cast and an if whose condition holds the test. AWhenTrue, AWhenFalse: is the class known when the condition is that? }
function TClassTests.IsSideOfIf(const AIf, ACast: TTSNode; AWhenTrue, AWhenFalse: Boolean; const AOperand: string): Boolean;  // dl:ok too-many-exit-points@40c1 -- REVIEWED 2027-01-01: FALSE318C: a row of guards, each Exit answers one shape of the code around the test
begin
  var Yes: TTSNode:= AIf.ChildByField(F_THEN);
  var No: TTSNode:= OwnElse(AIf);
  if LiesIn(ACast, Yes) then Exit(AWhenTrue and not Assigns(Yes, ACast, AOperand, Yes.StartByte, ACast.StartByte));
  if LiesIn(ACast, No) then Exit(AWhenFalse and not Assigns(No, ACast, AOperand, No.StartByte, ACast.StartByte));
  { behind the if }
  var Tested: TTSNode:= if AWhenTrue then Yes else No;
  var Other: TTSNode:= if AWhenTrue then No else Yes;
  if not Tested.IsNull and HasWitness(Tested, ACast, False) then Exit(True);
  if Other.IsNull then Exit(False);
  if HasWitness(Other, ACast, True) then Exit(True);
  if Assigns(Other, Default(TTSNode), AOperand, Other.StartByte, Other.EndByte) then Exit(True); { no T, so it becomes another object }
  if not Leaves(Other) then Exit(False);
  { the if itself may be passed by when it stands in a branch }
  var Up: TTSNode:= AIf.Parent;
  while not Up.IsNull and not LiesIn(ACast, Up) do
  begin
    if MatchStr(Up.NodeType, BRANCHES) and not AsksForNil(Up, AOperand) then Exit(False);
    Up:= Up.Parent;
  end;
  Result:= not Assigns(CodeAround(AIf), ACast, AOperand, AIf.EndByte, ACast.StartByte);
end;

{ Does ATest speak for ACast? }
function TClassTests.Reaches(const ATest, ACast: TTSNode; const AOperand: string): Boolean;  // dl:ok too-many-exit-points@d07b -- REVIEWED 2027-01-01: FALSE318C: a row of guards, each Exit answers one shape of the code around the test
begin
  var Around: TTSNode:= CodeAround(ATest);
  var IsInside: Boolean:= LiesIn(ACast, Around);
  { a nested routine is written above the test that guards its call; the answer of an anonymous method stays in it }
  if not IsInside and not Around.IsNull then Exit(Around.NodeType = N_ROUTINE);
  var Code: TTSNode:= CodeAround(ACast);
  if not Code.IsNull and (Code.NodeType = N_ROUTINE) and LiesIn(Code, Around) and (Code.StartByte <> Around.StartByte) then Exit(True);
  if ACast.StartByte < ATest.StartByte then Exit(False);
  var WhenTrue: Boolean:= not IsNegated(ATest);
  var WhenFalse: Boolean:= not WhenTrue;
  var Child: TTSNode:= ATest;
  var Up: TTSNode:= ATest.Parent;
  while not Up.IsNull and not MatchStr(Up.NodeType, [N_ROUTINE, N_LAMBDA]) do
  begin
    var Kind: string:= Up.NodeType;
    if (Kind = N_UNARY) and SameText(Text(Up.ChildByField(F_OPERATOR)), NEGATION) then
    begin
      WhenTrue := not WhenTrue;
      WhenFalse:= not WhenFalse;
    end
    else if Kind = N_BINARY then
    begin
      { (X is T) = False, xor: nobody follows that }
      if not MatchText(Text(Up.ChildByField(F_OPERATOR)), ['and', 'or']) then
      begin
        WhenTrue := True;
        WhenFalse:= True;
      end;
    end
    else if Kind <> N_PARENS then
    begin
      var IsCondition: Boolean:= LiesIn(Child, Up.ChildByField(F_CONDITION));
      if not IsCondition then Exit(True);
      if LiesIn(ACast, Up.ChildByField(F_CONDITION)) then Exit(True);
      if Kind = N_REPEAT then Exit(WhenTrue);
      if Kind = N_WHILE then Exit(if LiesIn(ACast, Up) then WhenTrue else WhenFalse);
      if MatchStr(Kind, [N_IF, N_IF_ELSE, N_IF_VALUE]) then Exit(IsSideOfIf(Up, ACast, WhenTrue, WhenFalse, AOperand));
      Exit(True);
    end;
    Child:= Up;
    Up:= Up.Parent;
  end;
  Result:= True;
end;

function TClassTests.IsTested(const ACast: TTSNode; const AOperand, AClass: string; const AIsKindOf: TClassIsKindOf): Boolean;
var
  Tests  : TArray<TTSNode>;
  Classes: TArray<string>;
begin
  Result:= False;
  var Bare: string:= AOperand.ToLower + '|';
  if FBuilt.ContainsKey(Bare + AClass) or FBuilt.ContainsKey(Bare + ANY_CLASS) then Exit(True);
  var Scope: string:= ScopeKey(ACast);
  if not FNamed.TryGetValue(Scope + AOperand.ToLower, Classes) then Exit;
  for var Tested: string in Classes do
    if (Tested = AClass) or Assigned(AIsKindOf) and AIsKindOf(Tested, AClass) then
    begin
      if not FTests.TryGetValue(Scope + Bare + Tested, Tests) then Continue;
      for var Test: TTSNode in Tests do
        if Reaches(Test, ACast, AOperand) then Exit(True);
    end;
end;

{ True when the parameter list AParams declares AName. }
function TClassTests.DeclaresParam(const AParams: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if AParams.IsNull then Exit;
  for var I: Integer:= 0 to Integer(AParams.NamedChildCount) - 1 do
    for var K: Integer:= 0 to Integer(AParams.NamedChild(I).NamedChildCount) - 1 do
    begin
      var Part: TTSNode:= AParams.NamedChild(I).NamedChild(K);
      if (Part.NodeType = N_IDENT) and SameText(Text(Part), AName) then Exit(True);
    end;
end;

{ `Find(TForm2, function(F: TForm): Integer begin Result:= TForm2(F).Id; end)`: F is a parameter of the anonymous method, and the
  call that takes the method takes the class as well: it hands over objects of this class only. }
function TClassTests.IsClassOfSameCall(const ACast: TTSNode; const AOperand, AClass: string): Boolean;
begin
  Result:= False;
  var Method: TTSNode:= CodeAround(ACast);
  if Method.IsNull or (Method.NodeType <> N_LAMBDA) or not DeclaresParam(Method.ChildByField(F_ARGS), AOperand) then Exit;
  var Call: TTSNode:= Method.Parent;
  while not Call.IsNull and not MatchStr(Call.NodeType, [N_CALL, N_LAMBDA, N_ROUTINE, N_ASSIGN]) do Call:= Call.Parent;
  Result:= GetsClass(Call, AClass);
end;

function TClassTests.LastValue(const ACast: TTSNode; const AOperand: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var Child: TTSNode:= ACast;
  var Up: TTSNode:= ACast.Parent;
  while not Up.IsNull and not MatchStr(Up.NodeType, [N_ROUTINE, N_LAMBDA]) do
  begin
    if MatchStr(Up.NodeType, ['block', 'statements', 'try', N_REPEAT]) then
      for var I: Integer:= Integer(Up.NamedChildCount) - 1 downto 0 do
      begin
        var Before: TTSNode:= Up.NamedChild(I);
        if (Before.EndByte > Child.StartByte) or not Assigns(Before, Default(TTSNode), AOperand, Before.StartByte, Before.EndByte) then Continue;
        if (Before.NodeType = N_STATEMENT) and (Before.NamedChildCount > 0) then Before:= Before.NamedChild(0);
        if (Before.NodeType = N_ASSIGN) and SameText(SetName(Before), AOperand) then Result:= Before.ChildByField(F_RHS);
        Exit;
      end;
    Child:= Up;
    Up:= Up.Parent;
  end;
end;

function TClassTests.Protects(const ACast: TTSNode; const AOperand, AClass: string; const AIsKindOf: TClassIsKindOf): Boolean;
var
  Twins: TArray<TTSNode>;
begin
  var Wanted: string:= LeafOf(AClass);
  if IsTested(ACast, AOperand, Wanted, AIsKindOf) or IsClassOfSameCall(ACast, AOperand, Wanted) then Exit(True);
  { the value was tested before the variable got it: List[0] is T, then X gets List[0] }
  var Value: TTSNode:= LastValue(ACast, AOperand);
  if not Value.IsNull and not SameText(Text(Value), AOperand) and IsTested(Value, Text(Value), Wanted, AIsKindOf) then Exit(True);
  var List: TTSNode:= ArgumentsOf(ACast);
  var Whole: TTSNode:= if List.IsNull or (List.NamedChildCount = 0) then Default(TTSNode) else List.NamedChild(0);
  if not Whole.IsNull and (Whole.NodeType = N_CALL) then Value:= Whole; { TForm2(Find(TForm2)) }
  if IsAskedFor(Value, ACast, Wanted, AIsKindOf) then Exit(True);
  Result:= False;
  if not FTwins.TryGetValue(ScopeKey(ACast) + AOperand.ToLower, Twins) then Exit;
  for var Twin: TTSNode in Twins do
    if Reaches(Twin, ACast, AOperand) then
      for var Side: string in [F_LHS, F_RHS] do
      begin
        var Other: string:= Text(Twin.ChildByField(Side).ChildByField(F_LHS));
        if not SameText(Other, AOperand) and IsTested(ACast, Other, Wanted, AIsKindOf) then Exit(True);
      end;
end;

end.