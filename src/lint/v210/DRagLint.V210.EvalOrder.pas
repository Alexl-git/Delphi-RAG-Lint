unit DRagLint.V210.EvalOrder;

{ evaluation-order-dependence (bug-patterns, warning, CWE-758): two parts of one expression, argument list or array constructor
  whose value depends on which part runs first. Delphi does not promise an order for the operands of an operator or for the
  arguments of a call; only and / or (short-circuit) and if .. then .. else .. have one.

  Reported, always across two parts that no and / or / conditional separates:
    * a variable read in one part and written in the other by a call that takes it as var / out: Bump(I) + I, Foo(Bump(I), I),
      A[I] := Bump(I). The write must be proven: the effect summary of the resolved routine names the parameter, or the routine is
      AtomicIncrement and its family;
    * two calls on the same object (or two unit routines) where one writes a field the other reads: [B.Next, B.Next],
      B.Skip - B.Position. Both fact sets come from the index. Not reported: a field filled once
      (every assignment to it sits under an if on something that branch sets), and the same call twice under an
      operator that gives the same result in either order (+ on numbers, *, =, <>);
    * two reads that move one stream, stack or queue: Point(R.ReadInteger, R.ReadInteger), S.Pop - S.Pop, by the declared type.
  An argument passed as var / out, @X, SizeOf(X) and a call nested in another call's arguments are no reads beside it. Needs --db. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: a value that depends on the order in which parts of one expression run.</summary>
  RULE_EVAL_ORDER = 'evaluation-order-dependence';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210EvalOrder = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every expression whose value depends on its evaluation order.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>The findings; nil when the rule is off or nothing was found.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;
implementation

uses
  DRagLint.Core.DelphiName,
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Core.Encoding
  , DRagLint.Analysis.Purity
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the shared node names and helpers of the 2.1 rules
  ;

const
  N_SUBSCRIPT = 'exprSubscript';
  N_EXPR_IF = 'exprIf';
  N_TEMPLATE = 'exprTpl';
  N_ARGS = 'exprArgs';
  EXPR_PREFIX = 'expr';
  F_OPERATOR = 'operator';
  OP_AT = 'kAt';
  OP_ADD = 'kAdd';
  ORDERED: array[0..1] of string = ('kAnd', 'kOr');
  SYMMETRIC: array[0..4] of string = ('kAdd', 'kMul', 'kEq', 'kNeq', 'kXor');
  STRING_MARK = 'string';
  TYPE_QUERIES: array[0..6] of string = ('sizeof', 'typeinfo', 'high', 'low', 'default', 'gettypekind', 'addr');
  { RTL functions that write their first argument. }
  ATOMICS: array[0..9] of string = ('atomicincrement', 'atomicdecrement', 'atomicexchange', 'atomiccmpexchange',
    'interlockedincrement', 'interlockeddecrement', 'interlockedexchange', 'interlockedexchangeadd', 'interlockedcompareexchange',
    'interlockedincrement64');
  { Classes whose listed members move a shared position. }
  CURSOR_TYPES: array[0..4] of string = ('treader', 'tbinaryreader', 'tstreamreader', 'tstringreader', 'ttextreader');
  CURSOR_PREFIX = 'read';
  QUEUE_TYPES: array[0..1] of string = ('tstack<', 'tqueue<');
  QUEUE_MEMBERS: array[0..2] of string = ('pop', 'dequeue', 'extract');

type
  { One thing a part does, with the node to report it at. }
  TTouch = record
    Name: string;       // variable, lower case
    Node: TTSNode;
    Writer: string;     // routine that writes it; '' for a read
  end;

  { One call a part makes whose order may matter. }
  TEffectCall = record
    Node: TTSNode;
    Receiver: string;   // text before the dot, lower case
    Symbol: TSymbol;    // Id = 0 for a library cursor
    Reads, Writes: TArray<string>;
  end;

  TPart = record
    Touches: TArray<TTouch>;
    Calls: TArray<TEffectCall>;
    procedure Add(const AOther: TPart);
  end;

  TOrderScan = record
    U: TV210Unit;
    Output: TList<TLintFinding>;
    function IsCursor(const ACall: TEffectCall): Boolean;
    procedure Report(const ANode: TTSNode; const AMessage: string);
    procedure CompareTouches(const ALeft, ARight: TPart);
    function MovesOn(const AGetter: TEffectCall): Boolean;
    function SameResult(const ALeft, ARight: TEffectCall; const AOperator: string): Boolean;
    procedure CompareCalls(const ALeft, ARight: TPart; const AOperator: string);
    function Together(const AParts: TArray<TPart>; const AOperator: string): TPart;
    function CallEffect(const AIdent, AWhole: TTSNode; out ASymbol: TSymbol): TPart;
    function OfCall(const ACall: TTSNode): TPart;
    function OfIdent(const AIdent: TTSNode): TPart;
    function OfOperands(const ANode: TTSNode): TPart;
    function PartOf(const ANode: TTSNode): TPart;
    procedure Assignment(const ANode: TTSNode);
    procedure Walk(const ANode: TTSNode);
  end;

procedure TPart.Add(const AOther: TPart);
begin
  Touches:= Touches + AOther.Touches;
  Calls:= Calls + AOther.Calls;
end;

{ The field names of a stored CSV fact. }
function FieldsOf(const ACsv: string): TArray<string>;
begin
  Result:= nil;
  for var LName: string in ACsv.Split([',']) do
    if HasNameForm(Trim(LName)) then Result:= Result + [Trim(LName)];
end;

{ True when a branch of AIf assigns a name its condition reads: the branch runs once. }
function Disarms(const AFile: TV210Unit; const AIf: TTSNode): Boolean;
begin
  Result:= False;
  var LTests: TList<TTSNode>:= TList<TTSNode>.Create;
  var LAssigns: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AIf.ChildByField(V210_F_CONDITION), V210_IDENT, LTests);
    V210Collect(AIf, V210_ASSIGN, LAssigns);
    for var LAssign: TTSNode in LAssigns do
      for var LTest: TTSNode in LTests do
        if AFile.Low(LTest) = AFile.Low(V210Leaf(LAssign.ChildByField(V210_F_LHS))) then Exit(True);
  finally
    LAssigns.Free;
    LTests.Free;
  end;
end;

{ True when ARoutine assigns AField, and only in branches that run once (a cache filled on first use). }
function FilledOnce(const AUnit: TV210Unit; const ARoutine: TSymbol; const AField: string): Boolean;
begin
  Result:= False;
  var LFile: TV210Unit;
  var LBody: TTSNode:= V210Implementation(AUnit, ARoutine, LFile);
  if LBody.IsNull then Exit;
  var LAssigns: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, V210_ASSIGN, LAssigns);
    for var LAssign: TTSNode in LAssigns do
    begin
      if not SameText(LFile.Text(V210Leaf(LAssign.ChildByField(V210_F_LHS))), AField) then Continue;
      Result:= False;
      var LUp: TTSNode:= LAssign.Parent;
      while not (LUp.IsNull or Result or V210Same(LUp, LBody)) do
      begin
        Result:= MatchStr(LUp.NodeType, ['if', 'ifElse']) and Disarms(LFile, LUp);
        LUp:= LUp.Parent;
      end;
      if not Result then Exit;
    end;
  finally
    LAssigns.Free;
    LFile.Free;
  end;
end;

{ A field AWriter changes and AReader reads; '' when none. }
function Shared(const AUnit: TV210Unit; const AWriter, AReader: TEffectCall): string;
begin
  Result:= '';
  for var LName: string in AWriter.Writes do
    if MatchText(LName, AReader.Reads) and not FilledOnce(AUnit, AWriter.Symbol, LName) then Exit(LName);
end;

function TOrderScan.IsCursor(const ACall: TEffectCall): Boolean;
begin
  if (ACall.Symbol.Id <> 0) or (ACall.Receiver = '') then Exit(False);
  var LType: string:= U.LocalType(ACall.Receiver, ACall.Node);
  var LMember: string:= U.Low(V210Leaf(ACall.Node));
  Result:= (MatchStr(LType, CURSOR_TYPES) and LMember.StartsWith(CURSOR_PREFIX)) or
    ((LType.StartsWith(QUEUE_TYPES[0]) or LType.StartsWith(QUEUE_TYPES[1])) and MatchStr(LMember, QUEUE_MEMBERS));
end;

procedure TOrderScan.Report(const ANode: TTSNode; const AMessage: string);
begin
  var LFinding: TLintFinding:= U.Finding(RULE_EVAL_ORDER, V210_WARNING, AMessage, ANode);
  for var LOld: TLintFinding in Output do
    if (LOld.StartLine = LFinding.StartLine) and (LOld.StartCol = LFinding.StartCol) then Exit;
  Output.Add(LFinding);
end;

procedure TOrderScan.CompareTouches(const ALeft, ARight: TPart);
begin
  for var LLeft: TTouch in ALeft.Touches do
    for var LRight: TTouch in ARight.Touches do
    begin
      if (LLeft.Name <> LRight.Name) or ((LLeft.Writer = '') and (LRight.Writer = '')) then Continue;
      var LWrite: TTouch:= if LLeft.Writer <> '' then LLeft else LRight;
      Report(LWrite.Node, Format('%s changes %s, and another part of the same expression uses %1:s: Delphi does not promise which part ' +
        'runs first, so the value can differ between compilers and versions (CWE-758). Put the call in a statement of its own',
        [LWrite.Writer, U.Text(LWrite.Node)]));
    end;
end;

{ 2.9 W52: the getter counts on from what it finds, Inc(FPos) or FSeed := FSeed * 7: two reads give two values. A getter that fills
  its cache or adds a text to it does not count. }
function TOrderScan.MovesOn(const AGetter: TEffectCall): Boolean;
begin
  Result:= False;
  if AGetter.Symbol.ImplStartLine <= 0 then Exit;
  var LPath: string:= U.Ctx.Store.GetFilePath(AGetter.Symbol.FileId);
  if not TFile.Exists(LPath) then Exit;
  var LLines: TArray<string>:= TSourceFile.ReadAllLines(LPath, TSourcePage.Machine);
  if AGetter.Symbol.ImplEndLine > Length(LLines) then Exit;
  var LBody: string:= string.Join(sLineBreak, Copy(LLines, AGetter.Symbol.ImplStartLine - 1, AGetter.Symbol.ImplEndLine - AGetter.Symbol.ImplStartLine + 1));
  for var LField: string in AGetter.Writes do
    if TRegEx.IsMatch(LBody, '\b(?:Inc|Dec)\s*\(\s*(?:Self\s*\.\s*)?' + LField + '\b|\b' + LField + '\s*:=[^;'']*\b' + LField + '\b(?!\s*[.(\[])[^;'']*;', [roIgnoreCase]) then Exit(True);
end;

{ True when the two calls are the same call and the operator gives one result in either order. }
function TOrderScan.SameResult(const ALeft, ARight: TEffectCall; const AOperator: string): Boolean;
begin
  { 2.8: two reads of one property (Folder and Folder): the getter answers the same, or fills its cache once.
    2.9 W52: unless it counts on }
  if (ALeft.Symbol.Id <> 0) and (ALeft.Symbol.Id = ARight.Symbol.Id) and (ALeft.Node.NodeType <> V210_CALL) and  // dl:ok boolean-expression-complexity@9453 -- REVIEWED 2026-12-25: one named case, explained by the comment above
    (ARight.Node.NodeType <> V210_CALL) and
    ((ALeft.Symbol.Kind = skProperty) or not SameText(U.Low(V210Leaf(ALeft.Node)), ALeft.Symbol.Name)) and not MovesOn(ALeft) then Exit(True);
  if not MatchStr(AOperator, SYMMETRIC) or (U.Low(ALeft.Node) <> U.Low(ARight.Node)) then Exit(False);
  Result:= (AOperator <> OP_ADD) or not ContainsStr(V210ReturnType(ALeft.Symbol.Signature), STRING_MARK);
end;

procedure TOrderScan.CompareCalls(const ALeft, ARight: TPart; const AOperator: string);
begin
  for var LLeft: TEffectCall in ALeft.Calls do
    for var LRight: TEffectCall in ARight.Calls do
    begin
      if (LLeft.Receiver <> LRight.Receiver) or SameResult(LLeft, LRight, AOperator) then Continue;
      if IsCursor(LLeft) and IsCursor(LRight) then
      begin
        Report(LRight.Node, Format('%s and %s both move %s, and Delphi does not promise which of them runs first (CWE-758). Read the ' +
          'values in separate statements', [U.Text(LLeft.Node), U.Text(LRight.Node), LLeft.Receiver]));
        Continue;
      end;
      var LField: string:= Shared(U, LLeft, LRight);
      if LField = '' then LField:= Shared(U, LRight, LLeft);
      if LField = '' then Continue;
      Report(LRight.Node, Format('%s and %s share %s, which one of them changes and the other reads, and Delphi does not promise which ' +
        'runs first (CWE-758). Call them in separate statements', [U.Text(LLeft.Node), U.Text(LRight.Node), LField]));
    end;
end;

{ Compares every pair of parts that run in no promised order and returns their union. }
function TOrderScan.Together(const AParts: TArray<TPart>; const AOperator: string): TPart;
begin
  Result:= Default(TPart);
  for var I: Integer:= 0 to High(AParts) do
  begin
    CompareTouches(Result, AParts[I]);
    CompareCalls(Result, AParts[I], AOperator);
    Result.Add(AParts[I]);
  end;
end;

{ What running the routine AIdent names does, apart from its arguments. }
function TOrderScan.CallEffect(const AIdent, AWhole: TTSNode; out ASymbol: TSymbol): TPart;
begin
  Result:= Default(TPart);
  var LCall: TEffectCall:= Default(TEffectCall);
  LCall.Node:= AWhole;
  var LEntity: TTSNode:= if AWhole.NodeType = V210_CALL then AWhole.ChildByField(V210_F_ENTITY) else AWhole;
  if LEntity.NodeType = V210_DOT then LCall.Receiver:= U.Low(LEntity.ChildByField(V210_F_LHS));
  if LCall.Receiver = 'self' then LCall.Receiver:= '';
  if U.Target(AIdent, ASymbol) then
  begin
    { 2.9: T.Create writes the fields of the object it makes, which no other part of the expression can see }
    if (ASymbol.Kind = skConstructor) and (LCall.Receiver <> '') and (U.LocalType(LCall.Receiver, AWhole) = '') then Exit;
    { 2.12: a procedure without brackets inside an expression is handed over, not run: DefineProperty('Limit', ReadLimit, WriteLimit, True) }
    if (AWhole.NodeType <> V210_CALL) and (ASymbol.Kind in [skProcedure, skMethod]) and (V210ReturnType(ASymbol.Signature) = '') then Exit;
    var LFacts: TSymbolFacts:= U.Facts(ASymbol.Id);
    if (LFacts.ReadsFields = '') and (LFacts.WritesFields = '') then Exit;
    LCall.Symbol:= ASymbol;
    LCall.Reads:= FieldsOf(LFacts.ReadsFields);
    LCall.Writes:= FieldsOf(LFacts.WritesFields);
  end
  else if not IsCursor(LCall) then Exit;
  Result.Calls:= [LCall];
end;

function TOrderScan.OfCall(const ACall: TTSNode): TPart;
begin
  Result:= Default(TPart);
  var LLeaf: TTSNode:= V210Leaf(ACall);
  var LName: string:= U.Low(LLeaf);
  if MatchStr(LName, TYPE_QUERIES) then Exit;
  var LSymbol: TSymbol;
  var LOwn: TPart:= CallEffect(LLeaf, ACall, LSymbol);
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  var LParts: TArray<TPart>:= nil;
  var LEntity: TTSNode:= ACall.ChildByField(V210_F_ENTITY);
  if LEntity.NodeType = V210_DOT then LParts:= [PartOf(LEntity.ChildByField(V210_F_LHS))];
  var LSummary: TEffectSummary:= if LSymbol.Id <> 0 then TEffectSummary.Decode(U.Facts(LSymbol.Id).EffectSummary) else Default(TEffectSummary);
  for var I: Integer:= 0 to High(LArgs) do
  begin
    var LVariable: string:= U.Name(LArgs[I]);
    var LMode: TV210ParamMode:= V210ParamMode(LSymbol.Signature, I);
    if LVariable = '' then
    begin
      LParts:= LParts + [PartOf(LArgs[I])];
      Continue;
    end;
    var LWrites: Boolean:= (LMode = pmByRef) and LSummary.WritesParam(I);
    if (LSymbol.Id = 0) and (I = 0) and MatchStr(LName, ATOMICS) then LWrites:= True;
    if LWrites then
    begin
      var LTouch: TTouch;
      LTouch.Name:= LVariable;
      LTouch.Node:= LArgs[I];
      LTouch.Writer:= U.Text(LLeaf);
      LOwn.Touches:= LOwn.Touches + [LTouch];
    end
    else if LMode in [pmValue, pmConst] then
      LParts:= LParts + [PartOf(LArgs[I])];
  end;
  Result:= Together(LParts, '');
  { the call itself runs after its own arguments }
  Result.Add(LOwn);
end;

{ True when ASymbol, the target of the bare word AWord, takes an index: such an accessor belongs to the brackets around the word. }
function IsIndexedAccessor(const ASymbol: TSymbol; const AWord: string): Boolean;
begin
  if (ASymbol.Id = 0) or SameText(ASymbol.Name, AWord) then Exit(False);
  var LValueParams: Integer:= if V210ReturnType(ASymbol.Signature) = '' then 1 else 0; { a setter also takes the value }
  Result:= V210ParamMode(ASymbol.Signature, LValueParams) <> pmUnknown;
end;

function TOrderScan.OfIdent(const AIdent: TTSNode): TPart;
begin
  Result:= Default(TPart);
  { an index that is a local variable can carry the edge of a default array property: it is still a variable }
  if U.LocalType(U.Low(AIdent), AIdent) = '' then
  begin
    var LSymbol: TSymbol;
    Result:= CallEffect(AIdent, AIdent, LSymbol);
    { 2.11: D[E.Key]:= D[E.Key] + 1 with E of an inline var: the edge on E is that of the accessor of the default property }
    if IsIndexedAccessor(LSymbol, U.Text(AIdent)) then Result:= Default(TPart)
    else if LSymbol.Id <> 0 then Exit;
  end;
  var LTouch: TTouch;
  LTouch.Name:= U.Low(AIdent);
  LTouch.Node:= AIdent;
  LTouch.Writer:= '';
  Result.Touches:= [LTouch];
end;

{ An operator, a subscript, an array constructor, a conditional: its operands, compared unless their order is promised. }
function TOrderScan.OfOperands(const ANode: TTSNode): TPart;
begin
  Result:= Default(TPart);
  var LOperatorNode: TTSNode:= ANode.ChildByField(F_OPERATOR);
  var LOperator: string:= if LOperatorNode.IsNull then '' else LOperatorNode.NodeType;
  if LOperator = OP_AT then Exit;
  var LParts: TArray<TPart>:= nil;
  for var LChild: TTSNode in V210Children(ANode) do
    if LChild.NodeType = N_ARGS then
      for var LArg: TTSNode in V210Children(LChild) do LParts:= LParts + [PartOf(LArg)]
    else LParts:= LParts + [PartOf(LChild)];
  if MatchStr(LOperator, ORDERED) or (ANode.NodeType = N_EXPR_IF) then
    for var LPart: TPart in LParts do Result.Add(LPart)
  else
    Result:= Together(LParts, LOperator);
end;

{ What evaluating ANode touches; compares its own unordered parts on the way. }
function TOrderScan.PartOf(const ANode: TTSNode): TPart;
begin
  Result:= Default(TPart);
  if ANode.IsNull then Exit;
  var LType: string:= ANode.NodeType;
  if LType = V210_IDENT then Result:= OfIdent(ANode)
  else if LType = V210_CALL then Result:= OfCall(ANode)
  else if LType = V210_DOT then
  begin
    var LSymbol: TSymbol;
    Result:= PartOf(ANode.ChildByField(V210_F_LHS));
    Result.Add(CallEffect(V210Leaf(ANode), ANode, LSymbol));
  end
  else if LType.StartsWith(EXPR_PREFIX) and (LType <> N_TEMPLATE) then Result:= OfOperands(ANode);
end;
{ `A[I] := ..`: the index runs in no promised order with the right side. }
procedure TOrderScan.Assignment(const ANode: TTSNode);
begin
  var LParts: TArray<TPart>:= [PartOf(ANode.ChildByField(V210_F_RHS))];
  var LTarget: TTSNode:= V210Unwrap(ANode.ChildByField(V210_F_LHS));
  if (not LTarget.IsNull) and (LTarget.NodeType = N_SUBSCRIPT) then
    for var LArg: TTSNode in V210Args(LTarget) do LParts:= LParts + [PartOf(LArg)];
  Together(LParts, '');
end;

{ Finds the outermost expressions and hands each to PartOf once; bodies of anonymous methods are walked on their own. }
procedure TOrderScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  var LIsExpression: Boolean:= ANode.NodeType.StartsWith(EXPR_PREFIX) and not ANode.Parent.IsNull and
    not ANode.Parent.NodeType.StartsWith(EXPR_PREFIX) and (ANode.Parent.NodeType <> V210_ASSIGN);
  if ANode.NodeType = V210_ASSIGN then Assignment(ANode)
  else if LIsExpression then PartOf(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LScan: TOrderScan;
  LScan.U:= AUnit;
  LScan.Output:= AOut;
  var LRoutines: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, V210_ROUTINE, LRoutines);
    for var LRoutine: TTSNode in LRoutines do LScan.Walk(LRoutine.ChildByField(V210_F_BODY));
  finally
    LRoutines.Free;
  end;
end;

class procedure TV210EvalOrder.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_EVAL_ORDER, V210_BUG, V210_WARNING, 'One expression, argument list or array constructor in which a call ' +
    'changes something another part uses: Foo(Bump(I), I), [Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and ' +
    'arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db'));
end;

class function TV210EvalOrder.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or (ACtx.FileId <= 0) then Exit;
  Result:= V210Run(ACtx, RULE_EVAL_ORDER, [], Scan);
end;

end.
