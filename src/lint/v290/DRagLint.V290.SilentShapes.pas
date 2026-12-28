unit DRagLint.V290.SilentShapes;

{ Shapes that rules of older units did not see. Every finding goes out under the id of the rule that owns the message, so this
  provider adds no row to the catalog:
    create-inside-try    -- the constructor is not the first statement of the try
    loop-off-by-one      -- while I <= List.Count
    string-index-base    -- the result of Pos is compared with -1 after it went through a local
    bad-bit-mask         -- the mask or the value is a named constant of the unit
    nativeint-truncation -- the cast stands around a sum or a difference
    win64-pointer-cast   -- a 32-bit variable is cast to a pointer and read through }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>More shapes for rules that exist already.</summary>
  /// <remarks>Stateless. Each shape is described at its check in the implementation.</remarks>
  TV290SilentShapes = class
  public
    /// <summary>Names the rules this provider also reports for.</summary>
    /// <param name="ADecls">Receives one declaration per rule; none of them adds a catalog row.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Runs the shapes of every enabled rule on one unit.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>The findings; nil for a file that does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  RULE_CREATE_INSIDE = 'create-inside-try';
  RULE_LOOP_BOUND    = 'loop-off-by-one';
  RULE_STRING_BASE   = 'string-index-base';
  RULE_BIT_MASK      = 'bad-bit-mask';
  RULE_NATIVE_CUT    = 'nativeint-truncation';
  RULE_POINTER_CAST  = 'win64-pointer-cast';
  MSG_CREATE = '%0:s is constructed inside the try whose finally frees it, and nothing gives it a value before: when a statement above ' +
    'or the constructor raises, the finally frees an undefined reference. Construct it before the try, or set it to nil there';
  MSG_LOOP = 'The last pass reads %0:s[%1:s] with %1:s = %2:s, one behind the last item. Use %1:s < %2:s';
  MSG_POS = '%0:s holds the result of %1:s, which is 0 for "not found" and never negative, so this comparison always has the same ' +
    'answer. Not found is %0:s = 0, found is %0:s > 0';
  MSG_POS_CALL = '%0:s returns 0 for "not found" and never a negative number, so this comparison always has the same answer. ' +
    'Not found is = 0, found is > 0';
  MSG_MASK = 'Bit-mask comparison is constant: %0:s and %1:s have no value that fits, the result never changes';
  MSG_NATIVE = '32-bit cast (%0:s) of the NativeInt-sized result of %1:s -- truncates the high 32 bits on Win64; use NativeInt / ' +
    'NativeUInt or Int64';
  MSG_POINTER = '%0:s is a 32-bit %1:s and is used as an address -- a Win64 address does not fit; declare it NativeInt / NativeUInt';
  N_IDENT      = 'identifier';
  N_BINARY     = 'exprBinary';
  N_CALL       = 'exprCall';
  N_DOT        = 'exprDot';
  N_SUBSCRIPT  = 'exprSubscript';
  N_UNARY      = 'exprUnary';
  N_ASSIGN     = 'assignment';
  N_STATEMENT  = 'statement';
  N_COMMENT    = 'comment';
  N_LAMBDA     = 'lambda';
  N_LOCAL_VAR  = 'declVar';
  F_LHS        = 'lhs';
  F_RHS        = 'rhs';
  F_ENTITY     = 'entity';
  F_CONDITION  = 'condition';
  F_BODY       = 'body';
  F_TRY        = 'try';
  OP_AND       = 'kAnd';
  OP_OR        = 'kOr';
  OP_ADD       = 'kAdd';
  OP_SUB       = 'kSub';
  CAST_32: array[0..3] of string = ('integer', 'cardinal', 'longint', 'longword');
  NATIVE_TYPES: array[0..5] of string = ('nativeint', 'nativeuint', 'intptr', 'uintptr', 'ptrint', 'ptruint');
  INT32_TYPES: array[0..6] of string = ('integer', 'cardinal', 'longint', 'longword', 'dword', 'fixedint', 'fixeduint');
  POS_ROUTINES: array[0..2] of string = ('pos', 'posex', 'ansipos');
  { routines that take a position by value }
  POSITION_READERS: array[0..9] of string = ('copy', 'delete', 'insert', 'inttostr', 'posex', 'pos', 'write', 'writeln', 'max', 'min');
  CONSTRUCTOR_CALL = '^(\w+\.)*t\w+(<.*>)?\.create\w*(\(.*\))?$';

type
  TShapeCheck = function(AUnit: TBugShapeUnit): TArray<TLintFinding>;

  TShape = record
    Rule : string;
    Check: TShapeCheck;
  end;

{ The statement inside a `statement` wrapper. }
function Unwrapped(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_STATEMENT) and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

{ The operands of a chain of one operator: A and B and C gives [A, B, C]. }
function Operands(const ANode: TTSNode; const AOps: array of string): TArray<TTSNode>;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(nil);
  if (LNode.NodeType = N_BINARY) and MatchStr(TBugShapeUnit.Op(LNode), AOps) then
    Result:= Operands(LNode.ChildByField(F_LHS), AOps) + Operands(LNode.ChildByField(F_RHS), AOps)
  else Result:= [LNode];
end;

{ ---- create-inside-try ---- }

{ True when ARoutine itself declares the local variable AName in its var section; a parameter does not count. }
function DeclaresLocal(AUnit: TBugShapeUnit; const ARoutine: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  for var LDecl: TTSNode in NodesBelow(ARoutine, N_LOCAL_VAR) do
  begin
    var LOwner: TTSNode:= TBugShapeUnit.Routine(LDecl);
    if LOwner.StartByte <> ARoutine.StartByte then Continue;  { of a nested routine }
    for var I: Integer:= 0 to LDecl.NamedChildCount - 1 do
      if (LDecl.NamedChild(I).NodeType = N_IDENT) and (AUnit.Key(LDecl.NamedChild(I)) = AName) then Exit(True);
  end;
end;

{ True when the body of ARoutine names AName before the byte ABefore. }
function NamedBefore(AUnit: TBugShapeUnit; const ARoutine: TTSNode; const AName: string; ABefore: Cardinal): Boolean;
begin
  Result:= False;
  for var LIdent: TTSNode in NodesBelow(ARoutine.ChildByField(F_BODY), N_IDENT) do
  begin
    if LIdent.StartByte >= ABefore then Exit;
    if AUnit.Key(LIdent) = AName then Exit(True);
  end;
end;

{ True when an anonymous method in ARoutine names AName: a captured local lives in the closure object, which starts with zeros. }
function IsCaptured(AUnit: TBugShapeUnit; const ARoutine: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  for var LMethod: TTSNode in NodesBelow(ARoutine, N_LAMBDA) do
    if AUnit.Mentions(LMethod, AName) then Exit(True);
end;

{ True when ANode stands under an `if` whose condition does not name AName: a flag may tell whether the object exists. }
function UnderForeignTest(AUnit: TBugShapeUnit; const ANode, ATop: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and (LUp.StartByte >= ATop.StartByte) and not Result do
  begin
    Result:= StartsStr('if', LUp.NodeType) and not AUnit.Mentions(LUp.ChildByField(F_CONDITION), AName);
    LUp:= LUp.Parent;
  end;
end;

{ True when AFinal frees AName on every path: X.Free, X.Destroy, FreeAndNil(X). }
function Frees(AUnit: TBugShapeUnit; const AFinal: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  for var LDot: TTSNode in NodesBelow(AFinal, N_DOT) do
    if MatchStr(AUnit.Key(LDot), [AName + '.free', AName + '.destroy']) then Exit(not UnderForeignTest(AUnit, LDot, AFinal, AName));
  for var LCall: TTSNode in NodesBelow(AFinal, N_CALL) do
    if EndsStr('freeandnil(' + AName + ')', AUnit.Key(LCall)) then Exit(not UnderForeignTest(AUnit, LCall, AFinal, AName));
end;

{ The statements behind the finally keyword; a null node for try..except. }
function FinalPart(const ATry: TTSNode): TTSNode;
begin
  Result:= ShapeChild(ATry, 'kFinally');
  if not Result.IsNull then Result:= Result.NextNamedSibling;
end;

{ The local variable a statement creates an object for; a null node for every other statement. }
function CreatedLocal(AUnit: TBugShapeUnit; const AStatement: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if AStatement.IsNull or (AStatement.NodeType <> N_ASSIGN) then Exit;
  var LTarget: TTSNode:= AStatement.ChildByField(F_LHS);
  if LTarget.IsNull or (LTarget.NodeType <> N_IDENT) then Exit;
  if TRegEx.IsMatch(AUnit.Key(AStatement.ChildByField(F_RHS)), CONSTRUCTOR_CALL, [roSingleLine]) then Result:= LTarget;
end;

{ try Prepare; X:= TFoo.Create; .. finally X.Free; end where nothing sets X before. The first statement of the try is the business of
  the older check. }
function CheckLateCreate(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LTry: TTSNode in AUnit.Nodes('try') do
  begin
    var LList: TTSNode:= LTry.ChildByField(F_TRY);
    var LFinal: TTSNode:= FinalPart(LTry);
    var LRoutine: TTSNode:= TBugShapeUnit.Routine(LTry);
    if LList.IsNull or LFinal.IsNull or LRoutine.IsNull then Continue;
    var LFirst: Boolean:= True;
    for var I: Integer:= 0 to LList.NamedChildCount - 1 do
    begin
      if LList.NamedChild(I).NodeType = N_COMMENT then Continue;
      var LStatement: TTSNode:= Unwrapped(LList.NamedChild(I));
      var LTarget: TTSNode:= CreatedLocal(AUnit, LStatement);
      if not (LFirst or LTarget.IsNull) then
      begin
        var LName: string:= AUnit.Key(LTarget);
        if Frees(AUnit, LFinal, LName) and DeclaresLocal(AUnit, LRoutine, LName)
            and not NamedBefore(AUnit, LRoutine, LName, LStatement.StartByte) and not IsCaptured(AUnit, LRoutine, LName) then
          Result:= Result + [AUnit.Finding(RULE_CREATE_INSIDE, LStatement, Format(MSG_CREATE, [AUnit.Text(LTarget)]))];
      end;
      LFirst:= False;
    end;
  end;
end;

{ ---- loop-off-by-one ---- }

{ The list or array whose number of items ABound is: `List.Count`, `Length(Items)`. A null node for anything else and for a string,
  whose positions start with 1. }
function CountedThing(AUnit: TBugShapeUnit; const ABound: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  if (ABound.NodeType = N_DOT) and (AUnit.Key(ABound.ChildByField(F_RHS)) = 'count') then Exit(ABound.ChildByField(F_LHS));
  if (ABound.NodeType <> N_CALL) or (AUnit.Key(ABound.ChildByField(F_ENTITY)) <> 'length') or (TBugShapeUnit.ArgCount(ABound) <> 1) then Exit;
  var LThing: TTSNode:= TBugShapeUnit.Arg(ABound, 0);
  if (LThing.NodeType = N_IDENT) and TRegEx.IsMatch(AUnit.DeclText(LThing), '^(array\s+of|TArray\s*<|TBytes$)', [roIgnoreCase]) then
    Result:= LThing;
end;

{ True when ANode writes AName: AName:= .., Inc(AName), Dec(AName). }
function Writes(AUnit: TBugShapeUnit; const ANode: TTSNode; const AName: string): Boolean;
begin
  Result:= ((ANode.NodeType = N_ASSIGN) and (AUnit.Key(ANode.ChildByField(F_LHS)) = AName))
    or ((ANode.NodeType = N_CALL) and MatchStr(AUnit.Key(ANode.ChildByField(F_ENTITY)), ['inc', 'dec'])
      and (AUnit.Key(TBugShapeUnit.Arg(ANode, 0)) = AName));
end;

{ First byte in ABody where AName gets a new value; High(Cardinal) when it never does. }
function FirstWrite(AUnit: TBugShapeUnit; const ABody: TTSNode; const AName: string): Cardinal;
begin
  Result:= High(Cardinal);
  for var LKind: string in [N_ASSIGN, N_CALL] do
    for var LNode: TTSNode in NodesBelow(ABody, LKind) do
      if (LNode.StartByte < Result) and Writes(AUnit, LNode, AName) then Result:= LNode.StartByte;
end;

{ True when the nearest statement before ALoop that names AName sets it to 0. }
function StartsAtZero(AUnit: TBugShapeUnit; const ALoop: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  var LBefore: TTSNode:= ALoop;
  while (not LBefore.Parent.IsNull) and (LBefore.Parent.NodeType = N_STATEMENT) do LBefore:= LBefore.Parent;
  LBefore:= LBefore.PrevNamedSibling;
  while not LBefore.IsNull do
  begin
    if AUnit.Mentions(LBefore, AName) then
    begin
      var LStore: TTSNode:= Unwrapped(LBefore);
      if LStore.NodeType <> N_ASSIGN then Exit;
      var LTarget: TTSNode:= LStore.ChildByField(F_LHS);
      if (LTarget.NodeType <> N_IDENT) and (LTarget.NamedChildCount > 0) then LTarget:= ShapeChild(LTarget, N_IDENT);  { var I:= 0 }
      Exit((not LTarget.IsNull) and (AUnit.Key(LTarget) = AName) and (AUnit.Key(LStore.ChildByField(F_RHS)) = '0'));
    end;
    LBefore:= LBefore.PrevNamedSibling;
  end;
end;

{ The first read of AThing[AName] in ABody before AName gets a new value; a null node when there is none. }
function ReadsItem(AUnit: TBugShapeUnit; const ABody: TTSNode; const AThing, AName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LEnd: Cardinal:= FirstWrite(AUnit, ABody, AName);
  for var LItem: TTSNode in NodesBelow(ABody, N_SUBSCRIPT) do
    if (LItem.StartByte < LEnd) and MatchStr(AUnit.Key(LItem), [AThing + '[' + AName + ']', AThing + '.items[' + AName + ']',
        AThing + '.strings[' + AName + ']', AThing + '.objects[' + AName + ']']) then Exit(LItem);
end;

{ I:= 0; while I <= List.Count do .. List[I] .. Silent when the body asks for the count again: it may leave in time. }
function CheckWhileCount(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LLoop: TTSNode in AUnit.Nodes('while') do
  begin
    var LBody: TTSNode:= LLoop.ChildByField(F_BODY);
    if LBody.IsNull then Continue;
    for var LTest: TTSNode in Operands(LLoop.ChildByField(F_CONDITION), [OP_AND]) do
    begin
      if (LTest.NodeType <> N_BINARY) or (TBugShapeUnit.Op(LTest) <> 'kLte') then Continue;
      var LIndex: TTSNode:= TBugShapeUnit.Strip(LTest.ChildByField(F_LHS));
      var LBound: TTSNode:= TBugShapeUnit.Strip(LTest.ChildByField(F_RHS));
      if LIndex.IsNull or LBound.IsNull or not AUnit.IsLocalName(LIndex) then Continue;
      var LThing: TTSNode:= CountedThing(AUnit, LBound);
      if LThing.IsNull or AUnit.Key(LBody).Contains(AUnit.Key(LBound)) then Continue;
      var LItem: TTSNode:= ReadsItem(AUnit, LBody, AUnit.Key(LThing), AUnit.Key(LIndex));
      if (not LItem.IsNull) and StartsAtZero(AUnit, LLoop, AUnit.Key(LIndex)) then
        Result:= Result + [AUnit.Finding(RULE_LOOP_BOUND, LTest,
          Format(MSG_LOOP, [AUnit.Text(LThing), AUnit.Text(LIndex), AUnit.Text(LBound)]))];
    end;
  end;
end;

{ ---- string-index-base ---- }

{ The Pos / PosEx / AnsiPos ANode calls, as written; '' for anything else. }
function PosCall(AUnit: TBugShapeUnit; const ANode: TTSNode): string;
begin
  Result:= '';
  var LCall: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LCall.IsNull or (LCall.NodeType <> N_CALL) or (LCall.ChildByField(F_ENTITY).NodeType <> N_IDENT) then Exit;
  if MatchStr(AUnit.Key(LCall.ChildByField(F_ENTITY)), POS_ROUTINES) then Result:= AUnit.Text(LCall.ChildByField(F_ENTITY));
end;

{ True when this unit declares a routine of its own named Pos, PosEx or AnsiPos. }
function HasOwnPos(AUnit: TBugShapeUnit): Boolean;
begin
  Result:= False;
  for var LDecl: TTSNode in AUnit.Nodes('declProc') do
  begin
    var LName: string:= AUnit.Key(LDecl.ChildByField('name'));
    if MatchStr(LName.Substring(LName.LastIndexOf('.') + 1), POS_ROUTINES) then Exit(True);
  end;
end;

{ The routine whose result is all that AVariable ever holds; '' when it gets a value in another way or may do so. }
function OnlyFromPos(AUnit: TBugShapeUnit; const AVariable: TTSNode): string;
begin
  Result:= '';
  var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(AVariable);
  if LRoutine.IsNull then Exit;
  var LName: string:= AUnit.Key(AVariable);
  for var LStore: TTSNode in NodesBelow(LRoutine, N_ASSIGN) do
  begin
    var LTarget: TTSNode:= LStore.ChildByField(F_LHS);
    if LTarget.IsNull or not AUnit.Mentions(LTarget, LName) then Continue;
    var LSource: string:= PosCall(AUnit, LStore.ChildByField(F_RHS));
    if LSource = '' then Exit('');
    Result:= LSource;
  end;
  for var LLoop: TTSNode in NodesBelow(LRoutine, 'for') do
    if AUnit.Mentions(LLoop.NamedChild(1), LName) then Exit('');
  for var LCall: TTSNode in NodesBelow(LRoutine, N_CALL) do
    for var I: Integer:= 0 to TBugShapeUnit.ArgCount(LCall) - 1 do
      if (AUnit.Key(TBugShapeUnit.Arg(LCall, I)) = LName) and not MatchStr(AUnit.Key(LCall.ChildByField(F_ENTITY)), POSITION_READERS) then
        Exit('');
  for var LAddress: TTSNode in NodesBelow(LRoutine, N_UNARY) do
    if AUnit.Key(LAddress) = '@' + LName then Exit('');
end;

{ True for X op ABound with an answer that never changes when X is 0 or more: any comparison with -1, X >= 0 and X < 0. }
function IsNeverNegativeTest(const AOp, ABound: string): Boolean;
begin
  Result:= ((ABound = '-1') and MatchStr(AOp, ['kEq', 'kNeq', 'kGt', 'kLt', 'kGte', 'kLte']))
    or ((ABound = '0') and MatchStr(AOp, ['kGte', 'kLt']));
end;

{ P:= Pos(A, B); if P <> -1 then .., if P >= 0 then ..: P is a local or a parameter that holds nothing but results of Pos.
  Also Pos(A, B) >= 0; Pos(A, B) = -1 is the business of rules\string-index-base.scm. }
function CheckPosLocal(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if HasOwnPos(AUnit) then Exit;
  for var LTest: TTSNode in AUnit.Nodes(N_BINARY) do
  begin
    var LBound: string:= AUnit.Key(LTest.ChildByField(F_RHS));
    if not IsNeverNegativeTest(TBugShapeUnit.Op(LTest), LBound) then Continue;
    var LSubject: TTSNode:= TBugShapeUnit.Strip(LTest.ChildByField(F_LHS));
    var LSource: string:= PosCall(AUnit, LSubject);
    if LSource <> '' then
    begin
      if LBound = '0' then Result:= Result + [AUnit.Finding(RULE_STRING_BASE, LTest, Format(MSG_POS_CALL, [LSource]))];
      Continue;
    end;
    if not AUnit.IsLocalName(LSubject) or not DeclaresLocal(AUnit, TBugShapeUnit.Routine(LSubject), AUnit.Key(LSubject)) then Continue;
    LSource:= OnlyFromPos(AUnit, LSubject);
    if LSource <> '' then
      Result:= Result + [AUnit.Finding(RULE_STRING_BASE, LTest, Format(MSG_POS, [AUnit.Text(LSubject), LSource]))];
  end;
end;

{ ---- bad-bit-mask ---- }

{ A whole constant number; ANamed is set when it is written as a name. }
function WholeConst(AUnit: TBugShapeUnit; const ANode: TTSNode; out AValue: Int64; var ANamed: Boolean): Boolean;
var
  LNumber: Extended;
begin
  AValue:= 0;
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  Result:= AUnit.ConstValue(LNode, LNumber) and (Frac(LNumber) = 0) and (LNumber >= 0) and (LNumber <= High(Cardinal));
  if not Result then Exit;
  AValue:= Trunc(LNumber);
  ANamed:= ANamed or (LNode.NodeType = N_IDENT);
end;

{ (A or FLAG) = 0, (A and FLAG_A) = FLAG_B with a constant name; numbers only are the business of the older check. }
function CheckNamedMask(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LValue, LMask: Int64;
begin
  Result:= nil;
  for var LTest: TTSNode in AUnit.Nodes(N_BINARY) do
  begin
    if not MatchStr(TBugShapeUnit.Op(LTest), ['kEq', 'kNeq']) then Continue;
    var LInner: TTSNode:= TBugShapeUnit.Strip(LTest.ChildByField(F_LHS));
    if LInner.IsNull or (LInner.NodeType <> N_BINARY) then Continue;
    var LOp: string:= TBugShapeUnit.Op(LInner);
    if not MatchStr(LOp, [OP_AND, OP_OR]) then Continue;
    var LNamed: Boolean:= False;
    if not WholeConst(AUnit, LTest.ChildByField(F_RHS), LValue, LNamed) then Continue;
    if not WholeConst(AUnit, LInner.ChildByField(F_RHS), LMask, LNamed)
      and not WholeConst(AUnit, LInner.ChildByField(F_LHS), LMask, LNamed) then Continue;
    var LLost: Int64:= if LOp = OP_AND then LValue and not LMask else LMask and not LValue;
    if LNamed and (LLost <> 0) then
      Result:= Result + [AUnit.Finding(RULE_BIT_MASK, LTest, Format(MSG_MASK, [AUnit.Text(LInner), AUnit.Text(LTest.ChildByField(F_RHS))]))];
  end;
end;

{ ---- nativeint-truncation ---- }

{ NativeInt(P): the cast names its own type, also without an index. }
function IsNativeCast(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = N_CALL) and MatchStr(AUnit.Key(ANode.ChildByField(F_ENTITY)), NATIVE_TYPES);
end;

{ True for the distance between two addresses, NativeUInt(P) - NativeUInt(Start): a length inside one block, which fits 32 bits. }
function IsAddressDistance(AUnit: TBugShapeUnit; const ASum: TTSNode): Boolean;
begin
  Result:= False;
  if Length(Operands(ASum, [OP_ADD])) = Length(Operands(ASum, [OP_ADD, OP_SUB])) then Exit;  { nothing is subtracted }
  for var LPart: TTSNode in Operands(ASum, [OP_ADD, OP_SUB]) do
    if IsNativeCast(AUnit, LPart) then Exit(True);
end;

{ Integer(AEnd - AStart) with a NativeInt operand. }
function CheckNativeResult(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LCast: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    var LEntity: TTSNode:= LCast.ChildByField(F_ENTITY);
    if not MatchStr(AUnit.Key(LEntity), CAST_32) or (TBugShapeUnit.ArgCount(LCast) <> 1) then Continue;
    var LSum: TTSNode:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCast, 0));
    if (LSum.NodeType <> N_BINARY) or IsAddressDistance(AUnit, LSum) then Continue;
    for var LPart: TTSNode in Operands(LSum, [OP_ADD, OP_SUB]) do
      if ((LPart.StartByte <> LSum.StartByte) or (LPart.EndByte <> LSum.EndByte))
        and (IsNativeCast(AUnit, LPart) or MatchText(AUnit.TypeOf(LPart), NATIVE_TYPES)) then
      begin
        Result:= Result + [AUnit.Finding(RULE_NATIVE_CUT, LEntity, Format(MSG_NATIVE, [AUnit.Text(LEntity), AUnit.Text(LSum)]))];
        Break;
      end;
  end;
end;

{ ---- win64-pointer-cast ---- }

{ True for Pointer, TObject and a pointer type by its name: PByte, PMyRecord. }
function IsAddressType(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ['Pointer', 'TObject'])
    or ((Length(AName) > 1) and (AName[1] = 'P') and CharInSet(AName[2], ['A'..'Z']));
end;

{ PByte(N)^, PByte(N)[0], PRec(N).Field, TObject(N).Free with a 32-bit variable N. A cast that only stores the number, as in
  Items.AddObject(S, TObject(N)), loses nothing and is not reported. One finding per variable and routine: the declaration is wrong. }
function CheckNumberAsAddress(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LSeen: TArray<string>:= nil;
  for var LCast: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    var LEntity: TTSNode:= LCast.ChildByField(F_ENTITY);
    if (TBugShapeUnit.ArgCount(LCast) <> 1) or (LEntity.NodeType <> N_IDENT) then Continue;
    if not IsAddressType(AUnit.Text(LEntity)) then Continue;
    var LUse: TTSNode:= LCast.Parent;
    if LUse.IsNull or not MatchStr(LUse.NodeType, [N_DOT, N_SUBSCRIPT, N_UNARY]) or (LUse.StartByte <> LCast.StartByte) then Continue;
    var LNumber: TTSNode:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCast, 0));
    if LNumber.NodeType <> N_IDENT then Continue;
    var LType: string:= AUnit.TypeOf(LNumber);
    var LRoutine: TTSNode:= TBugShapeUnit.Routine(LCast);
    if LRoutine.IsNull or not MatchText(LType, INT32_TYPES) then Continue;
    var LVariable: string:= AUnit.Key(LNumber) + LRoutine.StartByte.ToString;
    if MatchStr(LVariable, LSeen) then Continue;
    LSeen:= LSeen + [LVariable];
    Result:= Result + [AUnit.Finding(RULE_POINTER_CAST, LCast, Format(MSG_POINTER, [AUnit.Text(LNumber), LType]))];
  end;
end;

{ ---- provider ---- }

function MakeShape(const ARule: string; ACheck: TShapeCheck): TShape;
begin
  Result.Rule:= ARule;
  Result.Check:= ACheck;
end;

function Shapes: TArray<TShape>;
begin
  Result:= [MakeShape(RULE_CREATE_INSIDE, CheckLateCreate), MakeShape(RULE_LOOP_BOUND, CheckWhileCount),
    MakeShape(RULE_STRING_BASE, CheckPosLocal), MakeShape(RULE_BIT_MASK, CheckNamedMask),
    MakeShape(RULE_NATIVE_CUT, CheckNativeResult), MakeShape(RULE_POINTER_CAST, CheckNumberAsAddress)];
end;

class procedure TV290SilentShapes.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  for var LShape: TShape in Shapes do ADecls.Add(V151Host(LShape.Rule));
end;

class function TV290SilentShapes.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LUnit: TBugShapeUnit:= nil;
  try
    for var LShape: TShape in Shapes do
    begin
      if not ((SameText(ACtx.NarrowRule, LShape.Rule) or ACtx.Cfg.IsEnabled(LShape.Rule)) and ACtx.Wants(LShape.Rule)) then Continue;
      if LUnit = nil then LUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
      Result:= Result + LShape.Check(LUnit);
    end;
  finally
    LUnit.Free;
  end;
end;

end.
