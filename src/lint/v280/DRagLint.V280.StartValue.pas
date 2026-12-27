unit DRagLint.V280.StartValue;

{ A variable gets a start value, then a dictionary is asked with TryGetValue and nobody looks at the answer. When the key is missing
  the dictionaries of the RTL and of Spring4D write Default(T) into the variable, so the start value never survives. The result of
  TryStrToInt and its family is not this rule's business: ignored-must-use-result reports it. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: the start value of a variable is lost in a TryGetValue whose result is ignored.</summary>
  RULE_START_VALUE_LOST = 'start-value-lost-in-trygetvalue';

/// <summary>Finds `V:= 1; Map.TryGetValue(Key, V);` where a missing key leaves Default(T) in V instead of the 1.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per call. Silent when the result is used, when the start value is the default of its type or a constant whose
/// value is unknown, when V is read between the two statements or written again right after the call, and when the receiver is not
/// proven to be a dictionary.</returns>
/// <remarks>Follows local variables, parameters and Result only. An index lets it see dictionaries that are fields of other units and
/// classes that descend from a dictionary.</remarks>
function CheckStartValue(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V270.ClassChain
  ;

const
  N_IDENT      = 'identifier';
  N_CALL       = 'exprCall';
  N_DOT        = 'exprDot';
  N_ASSIGN     = 'assignment';
  N_INLINE     = 'varAssignDef';
  N_ROUTINE    = 'defProc';
  N_ENUM_VALUE = 'declEnumValue';
  F_ENTITY     = 'entity';
  F_LHS        = 'lhs';
  F_RHS        = 'rhs';
  TRY_GET      = 'trygetvalue';
  DICTIONARY   = 'dictionary';
  RESULT_NAME  = 'result';
  MSG_LOST = '%0:s leaves the default value in %1:s when the key is missing, so the start value %2:s of line %3:d is lost: test the result, ' +
    'if not %0:s(..) then %1:s:= %2:s';

{ True for a TDictionary, TObjectDictionary, IDictionary .. and for a class that descends from one. }
function IsDictionary(AUnit: TBugShapeUnit; const AReceiver: TTSNode): Boolean;
begin
  var LType: string:= AUnit.TypeOf(AReceiver);
  if LType = '' then Exit(False);
  if ContainsText(LType, DICTIONARY) then Exit(True);
  Result:= False;
  if AUnit.Ctx.Store = nil then Exit;
  for var LClass: TChainClass in TClassChain.Make(AUnit.Ctx.Store, AUnit.Ctx.LibStore).Classes(LType, AUnit.Ctx.FileId) do
    if ContainsText(LClass.Symbol.Name, DICTIONARY) or ContainsText(LClass.Symbol.Heritage, DICTIONARY) then Exit(True);
end;

{ True when AName is the first value of an enumeration, or when that is not known. }
function MayBeFirstEnumValue(AUnit: TBugShapeUnit; const AName: string): Boolean;
begin
  for var LValue: TTSNode in AUnit.Nodes(N_ENUM_VALUE) do
    if AUnit.Key(LValue.NamedChild(0)) = AName then Exit(LValue.PrevNamedSibling.IsNull or (LValue.PrevNamedSibling.NodeType <> N_ENUM_VALUE));
  Result:= True;
end;

{ True when AValue is, or may be, the value TryGetValue writes for a missing key. }
function MayBeDefault(AUnit: TBugShapeUnit; const AValue: TTSNode): Boolean;
var
  LNumber: Extended;
begin
  var LValue: TTSNode:= TBugShapeUnit.Strip(AValue);
  if LValue.IsNull then Exit(True);
  if AUnit.ConstValue(LValue, LNumber) then Exit(LNumber = 0);
  var LKey: string:= AUnit.Key(LValue);
  if MatchStr(LKey, ['nil', 'false', '''''', '[]', '#0', 'tvalue.empty', 'tguid.empty']) or StartsStr('default(', LKey) then Exit(True);
  if LKey = 'true' then Exit(False);
  Result:= AUnit.IsConstantName(LValue) and MayBeFirstEnumValue(AUnit, LKey.Substring(LKey.LastIndexOf('.') + 1));
end;

{ The variable a statement writes as a whole and the value it gets; False for every other statement. }
function ReadStore(AUnit: TBugShapeUnit; const AStatement: TTSNode; const AName: string; out AValue: TTSNode): Boolean;
begin
  AValue:= Default(TTSNode);
  var LStore: TTSNode:= AStatement;
  while (not LStore.IsNull) and (LStore.NodeType <> N_ASSIGN) and (LStore.NamedChildCount = 1) do LStore:= LStore.NamedChild(0);
  if LStore.IsNull or (LStore.NodeType <> N_ASSIGN) then Exit(False);
  var LTarget: TTSNode:= LStore.ChildByField(F_LHS);
  if LTarget.IsNull then Exit(False);
  if LTarget.NodeType = N_INLINE then LTarget:= ShapeChild(LTarget, N_IDENT);  { has no field for its name }
  if LTarget.IsNull or (LTarget.NodeType <> N_IDENT) or (AUnit.Key(LTarget) <> AName) then Exit(False);
  AValue:= LStore.ChildByField(F_RHS);
  Result:= not AValue.IsNull;
end;

{ True when ABefore is another branch of the if or case statement ANode is a branch of: it never runs before ANode. }
function IsOtherBranch(const ABefore, ANode: TTSNode): Boolean;
begin
  if ABefore.NodeType = 'caseCase' then Exit(True);
  var LThen: TTSNode:= ANode.Parent.ChildByField('then');
  Result:= (not LThen.IsNull) and (LThen.StartByte = ABefore.StartByte) and (LThen.EndByte = ABefore.EndByte);
end;

{ The nearest statement before ACall that names the variable, in its block or in one around it; a null node when there is none.
  Other branches of an if or case do not count. }
function LastMention(AUnit: TBugShapeUnit; const ACall: TTSNode; const AName: string): TTSNode;
begin
  var LNode: TTSNode:= ACall;
  while (not LNode.IsNull) and (LNode.NodeType <> N_ROUTINE) do
  begin
    Result:= LNode.PrevNamedSibling;
    while not Result.IsNull do
    begin
      if AUnit.Mentions(Result, AName) and not IsOtherBranch(Result, LNode) then Exit;
      Result:= Result.PrevNamedSibling;
    end;
    LNode:= LNode.Parent;
  end;
  Result:= Default(TTSNode);
end;

{ True when the next statement that names the variable gives it a new value without reading the old one. }
function WrittenNext(AUnit: TBugShapeUnit; const ACall: TTSNode; const AName: string): Boolean;
var
  LValue: TTSNode;
begin
  var LNext: TTSNode:= ACall.NextNamedSibling;
  while not LNext.IsNull do
  begin
    if AUnit.Mentions(LNext, AName) then Exit(ReadStore(AUnit, LNext, AName, LValue) and not AUnit.Mentions(LValue, AName));
    LNext:= LNext.NextNamedSibling;
  end;
  Result:= False;
end;

{ True for `Receiver.TryGetValue(Key, V)` with a variable V this rule follows and that the key does not read. }
function IsTryGet(AUnit: TBugShapeUnit; const ACall: TTSNode): Boolean;
begin
  if (ACall.NodeType <> N_CALL) or (TBugShapeUnit.ArgCount(ACall) <> 2) then Exit(False);
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  if LEntity.IsNull or (LEntity.NodeType <> N_DOT) or (AUnit.Key(LEntity.ChildByField(F_RHS)) <> TRY_GET) then Exit(False);
  var LVariable: TTSNode:= TBugShapeUnit.Arg(ACall, 1);
  Result:= (LVariable.NodeType = N_IDENT) and (AUnit.IsLocalName(LVariable) or (AUnit.Key(LVariable) = RESULT_NAME))
    and not AUnit.Mentions(TBugShapeUnit.Arg(ACall, 0), AUnit.Key(LVariable));
end;

{ The finding for one statement; its RuleId is '' when there is none. }
function CheckStatement(AUnit: TBugShapeUnit; const AStatement: TTSNode): TLintFinding;
var
  LValue: TTSNode;
begin
  Result:= Default(TLintFinding);
  var LCall: TTSNode:= AStatement.NamedChild(0);
  if not IsTryGet(AUnit, LCall) then Exit;
  var LVariable: TTSNode:= TBugShapeUnit.Arg(LCall, 1);
  var LName: string:= AUnit.Key(LVariable);
  var LStore: TTSNode:= LastMention(AUnit, AStatement, LName);
  if LStore.IsNull or not ReadStore(AUnit, LStore, LName, LValue) then Exit;
  if MayBeDefault(AUnit, LValue) or WrittenNext(AUnit, AStatement, LName) then Exit;
  var LEntity: TTSNode:= LCall.ChildByField(F_ENTITY);
  if IsDictionary(AUnit, LEntity.ChildByField(F_LHS)) then
    Result:= AUnit.Finding(RULE_START_VALUE_LOST, LCall,
      Format(MSG_LOST, [AUnit.Text(LEntity), AUnit.Text(LVariable), AUnit.Text(LValue), TBugShapeUnit.LineOf(LStore)]));
end;

function CheckStartValue(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LStatement: TTSNode in AUnit.Nodes('statement') do
  begin
    if LStatement.NamedChildCount <> 1 then Continue;
    var LFinding: TLintFinding:= CheckStatement(AUnit, LStatement);
    if LFinding.RuleId <> '' then Result:= Result + [LFinding];
  end;
end;

end.
