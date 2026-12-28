unit DRagLint.V167.RCG3;

{ Wave v167 (1.67) lane RC-G3 -- the four CODED rules of PLAN-RULES-167 section P2.3 (the fifth, file-exists-toctou, is
  rules\file-exists-toctou.scm). All four read ONE unit's parse tree: no index, no library, no extractor fact. All ship OFF.

  dunitx-expected-exception-without-fail (G3.1, other, warning): in a [Test] / [TestCase] method of a [TestFixture] class, a
    try..except with a typed handler (not Exception / TObject) whose try part has no Assert.Fail / Fail / FailFmt call, no
    handler holds a raise, and no local assigned in a handler is read after the try -> finding on the `try`.
  inline-declaration-captured-by-anonymous (G3.2, bug-patterns, warning): an inline `var V` that is a DIRECT statement of a
    loop body and is named inside a LATER anonymous method of that body. Proven on Delphi 13 (dcc64, step 0 of the spec):
    all closures print the LAST value, so the inline variable is shared by every iteration.
    FP-F4 (1.67): only when the anonymous method ESCAPES the iteration -- it is assigned (stored), or it is an argument of
    a call that keeps or defers it (Add / Insert / Push / Enqueue / Append / AddOrSetValue / TryAdd, a constructor
    Create, TThread.Queue / ForceQueue / CreateAnonymousThread, TTask.Run, Future, DelegateTo, Subscribe, any *Async*
    routine). A callback that the callee runs at once (Attempt(.., procedure ..), WalkNodes, TThread.Synchronize,
    TParallel.For) sees the current value: MEASURE-ON found 12 of 12 DL samples to be such synchronous callbacks.
    A non-escaping anonymous method is searched for a nested one that escapes.
  monitor-wait-not-in-loop (G3.3, concurrency, warning): TMonitor.Wait, or WaitFor on a TConditionVariableCS / Mutex
    (local, field or variable of the unit), with no while / repeat ancestor inside the routine.
  raise-in-hash-or-tostring (G3.4, bug-patterns, warning): a raise that can escape an overridden Equals / GetHashCode /
    ToString (not in the try part of a try..except, not in a nested routine or anonymous method). Overloads are told apart
    by parameter count.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: an expected-exception test whose try part has no Fail.</summary>
  RULE_DUNITX_EXPECTED_NO_FAIL = 'dunitx-expected-exception-without-fail';
  /// <summary>Rule id: an inline loop-body variable captured by an anonymous method.</summary>
  RULE_INLINE_CAPTURED = 'inline-declaration-captured-by-anonymous';
  /// <summary>Rule id: TMonitor.Wait / condition-variable WaitFor outside a while / repeat.</summary>
  RULE_MONITOR_WAIT_NOT_IN_LOOP = 'monitor-wait-not-in-loop';
  /// <summary>Rule id: a raise escaping an overridden Equals / GetHashCode / ToString.</summary>
  RULE_RAISE_IN_HASH_OR_TOSTRING = 'raise-in-hash-or-tostring';

type
  /// <summary>The four RC-G3 coded checks over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas)</para>
  /// <para>Used in units: DRagLint.V167.RCG3</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcg3Checks = class
  public
    /// <summary>G3.1: expected-exception tests that never Fail when no exception is raised.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per try, on its `try` keyword, in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas)</para>
    /// <para>Calls: CmpFinding, CmpText, DRagLint.V167.RCG3.MethodOf, DRagLint.V167.RCG3.NodesOf, DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail.CheckTry, DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail.CollectTests, HasAttribute, HasTypedHandler, Integer, LastSegment (+7 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG3.MethodOf"/>
    /// <seealso cref="DRagLint.V167.RCG3.NodesOf"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail.CheckTry"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail.CollectTests"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ExpectedWithoutFail(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>G3.2: inline loop-body variables captured by a later anonymous method.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per captured variable, on its declaration; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas)</para>
    /// <para>Calls: CapturingLine, CheckLoop, CmpFinding, CmpText, Copy, DeclaredNames, DRagLint.V167.RCG3.TRcg3Checks.InlineCaptured.Walk, Escapes, Format, IndexStr (+10 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.InlineCaptured.Walk"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.MonitorWait"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function InlineCaptured(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>G3.3: monitor / condition-variable waits that are not re-checked in a loop.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per wait call; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas)</para>
    /// <para>Calls: DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V151.CMP.Support.CmpText, DRagLint.V167.RCG3.NodesOf, DRagLint.V167.RCG3.Squash, DRagLint.V167.RCG3.TRcg3Checks.MonitorWait.InLoop, DRagLint.V167.RCG3.TRcg3Checks.MonitorWait.IsConditionVariable, LastSegment, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpText"/>
    /// <seealso cref="DRagLint.V167.RCG3.NodesOf"/>
    /// <seealso cref="DRagLint.V167.RCG3.Squash"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.MonitorWait.InLoop"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MonitorWait(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>G3.4: raise statements that can escape an overridden Equals / GetHashCode / ToString.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per raise; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile (DRagLint.V167.RCG3.pas)</para>
    /// <para>Calls: CmpText, DeclArity, DRagLint.V151.CMP.Support.CmpFinding, DRagLint.V167.RCG3.MethodOf, DRagLint.V167.RCG3.NodesOf, DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash.CollectOverrides, DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash.MayBeCaught, LastSegment, SameNode, Squash (+7 more)</para>
    /// <para>Returns: LOut.ToArray</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.CMP.Support.CmpFinding"/>
    /// <seealso cref="DRagLint.V167.RCG3.MethodOf"/>
    /// <seealso cref="DRagLint.V167.RCG3.NodesOf"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash.CollectOverrides"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash.MayBeCaught"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RaiseInHash(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v167 lane RC-G3; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV167RCG3Rules = class
  public
    /// <summary>Declares the four rule ids (all default OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no RC-G3 rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail, DRagLint.V167.RCG3.TRcg3Checks.InlineCaptured, DRagLint.V167.RCG3.TRcg3Checks.MonitorWait, DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash, DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 21 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.ExpectedWithoutFail"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.InlineCaptured"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.MonitorWait"/>
    /// <seealso cref="DRagLint.V167.RCG3.TRcg3Checks.RaiseInHash"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckProject"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.Catalog"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckDfm"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V167.RCG3.TV167RCG3Rules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V165.RCA
  ;

const
  SEV_WARNING = 'warning';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_TRY = 'try';
  N_TYPE_DECL = 'declType';
  N_DECL_PROC = 'declProc';
  N_RTTI = 'rttiAttributes';
  N_HANDLER = 'exceptionHandler';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_GENERIC_DOT = 'genericDot';
  N_RAISE = 'raise';
  N_ASSIGNMENT = 'assignment';
  N_VAR_ASSIGN_DEF = 'varAssignDef';
  N_VAR_DEF = 'varDef';
  N_DECL_VAR = 'declVar';
  N_DECL_ARG = 'declArg';
  N_DECL_FIELD = 'declField';
  SELF_DOT = 'self.';
  N_IDENT = 'identifier';
  N_BLOCK = 'block';
  N_STATEMENTS = 'statements';
  N_ARGS = 'exprArgs';
  { Last name segment of a call that keeps or defers an anonymous method passed to it (inline-declaration-captured-by-anonymous). }
  ESCAPE_CALLS: array[0..13] of string = ('add', 'insert', 'push', 'enqueue', 'append', 'addorsetvalue', 'tryadd', 'create',
    'queue', 'forcequeue', 'createanonymousthread', 'future', 'delegateto', 'subscribe');
  ESCAPE_QUALIFIED = 'ttask.run';
  ESCAPE_ASYNC = 'async';
  N_KW_TRY = 'kTry';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_BODY = 'body';
  F_TRY = 'try';
  F_EXCEPT = 'except';
  F_EXCEPTION = 'exception';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_TYPE = 'type';
  F_ATTRIBUTE = 'attribute';
  NAME_EXCEPTION = 'exception';
  NAME_TOBJECT = 'tobject';
  RE_TEST_FIXTURE = '^\[\s*TestFixture\b';
  RE_TEST_METHOD = '^\[\s*(Test|TestCase)\b';
  RE_FAIL_CALL = '^(Assert\.)?(Fail|FailFmt)$';
  TYPE_CV_CS = 'tconditionvariablecs';
  TYPE_CV_MUTEX = 'tconditionvariablemutex';
  KW_OVERRIDE = 'kOverride';


{ Two handles of one tree node. }
function SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte) and (A.NodeType = B.NodeType);
end;

procedure CollectInto(const ANode: TTSNode; const AType: string; ASkipRoutines: Boolean; AList: TList<TTSNode>);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = AType then AList.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if ASkipRoutines and ((LChild.NodeType = N_ROUTINE) or (LChild.NodeType = N_LAMBDA)) then Continue;
    CollectInto(LChild, AType, ASkipRoutines, AList);
  end;
end;

{ Every node of the subtree (ANode included) of type AType, in source order. A routine or anonymous method below ANode is
  not entered when ASkipRoutines is set (ANode itself is always entered). }
function NodesOf(const ANode: TTSNode; const AType: string; ASkipRoutines: Boolean): TArray<TTSNode>;
begin
  var LList: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CollectInto(ANode, AType, ASkipRoutines, LList);
    Result:= LList.ToArray;
  finally
    LList.Free;
  end;
end;

{ Text without blanks, lower-cased. }
function Squash(const AText: string): string;
begin
  Result:= LowerCase(StringReplace(StringReplace(StringReplace(AText, ' ', '', [rfReplaceAll]), #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]));
end;

{ The part of a dotted name after its last dot, lower-cased and blank-free. }
function LastSegment(const AText: string): string;
begin
  Result:= Squash(AText);
  var LDot: Integer:= LastDelimiter('.', Result);
  if LDot > 0 then Result:= Copy(Result, LDot + 1, MaxInt);
end;

{ True when any direct rttiAttributes child of ANode has text matching APattern. }
function HasAttribute(const ASrc: TBytes; const ANode: TTSNode; const APattern: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if (ANode.NamedChild(I).NodeType = N_RTTI) and TRegEx.IsMatch(CmpText(ASrc, ANode.NamedChild(I)), APattern, [roIgnoreCase]) then Exit(True);
end;

{ The name part of a defProc header as (class key, method key); False for a plain routine. }
function MethodOf(const ASrc: TBytes; const ADef: TTSNode; out AClass, AMethod: string; out AArity: Integer): Boolean;
begin
  Result:= False;
  AClass:= '';
  AMethod:= '';
  AArity:= 0;
  var LHdr: TTSNode:= ADef.ChildByField(F_HEADER);
  if LHdr.IsNull then Exit;
  var LName: TTSNode:= LHdr.ChildByField(F_NAME);
  if LName.IsNull or (LName.NodeType <> N_GENERIC_DOT) then Exit;
  AClass:= LastSegment(CmpText(ASrc, LName.ChildByField(F_LHS)));
  AMethod:= Squash(CmpText(ASrc, LName.ChildByField(F_RHS)));
  var LArgs: TTSNode:= LHdr.ChildByField(F_ARGS);
  if not LArgs.IsNull then
    for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
      if LArgs.NamedChild(I).NodeType = 'declArg' then Inc(AArity);
  Result:= (AClass <> '') and (AMethod <> '');
end;

{ The number of declArg nodes of a class-body declProc. }
function DeclArity(const ADecl: TTSNode): Integer;
begin
  Result:= 0;
  var LArgs: TTSNode:= ADecl.ChildByField(F_ARGS);
  if not LArgs.IsNull then
    for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
      if LArgs.NamedChild(I).NodeType = 'declArg' then Inc(Result);
end;

class function TRcg3Checks.ExpectedWithoutFail(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LTests: TDictionary<string, Boolean>;
  LOut: TList<TLintFinding>;

  procedure CollectTests(const AType: TTSNode);
  begin
    if not HasAttribute(ASrc, AType, RE_TEST_FIXTURE) then Exit;
    var LClass: string:= LastSegment(CmpText(ASrc, AType.ChildByField(F_NAME)));
    for var LDecl: TTSNode in NodesOf(AType, N_DECL_PROC, False) do
      if HasAttribute(ASrc, LDecl, RE_TEST_METHOD) then
        LTests.AddOrSetValue(LClass + '.' + Squash(CmpText(ASrc, LDecl.ChildByField(F_NAME))), True);
  end;

  { True when the handler of ATry for a typed exception exists. }
  function HasTypedHandler(const ATry: TTSNode): Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
      if ATry.NamedChild(I).NodeType = N_HANDLER then
      begin
        var LType: string:= Squash(CmpText(ASrc, ATry.NamedChild(I).ChildByField(F_EXCEPTION)));
        if (LType <> '') and (LType <> NAME_EXCEPTION) and (LType <> NAME_TOBJECT) then Exit(True);
      end;
  end;

  procedure CheckTry(const ATry: TTSNode; const ABody: TTSNode);
  begin
    if not HasTypedHandler(ATry) then Exit;
    var LRaised: Boolean:= False;
    var LFailed: Boolean:= False;
    var LLeaves: Boolean:= False;
    var LAssigned: TList<string>:= TList<string>.Create;
    try
      for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
        if ATry.NamedChild(I).NodeType = N_HANDLER then
        begin
          if Length(NodesOf(ATry.NamedChild(I), N_RAISE, False)) > 0 then LRaised:= True;
          if TRegEx.IsMatch(MaskCode(CmpText(ASrc, ATry.NamedChild(I))), '\bExit\b', [roIgnoreCase]) then LLeaves:= True;  // dl:ok regex-created-in-loop@89ed -- one handler of one try statement
          for var LAssign: TTSNode in NodesOf(ATry.NamedChild(I), N_ASSIGNMENT, False) do
          begin
            var LLhs: TTSNode:= LAssign.ChildByField(F_LHS);
            if (not LLhs.IsNull) and (LLhs.NodeType = N_IDENT) then LAssigned.Add(CmpText(ASrc, LLhs));
          end;
          for var LCounter: TTSNode in NodesOf(ATry.NamedChild(I), N_CALL, False) do
            if (LCounter.ChildByField(F_ENTITY).NodeType = N_IDENT) and ((Squash(CmpText(ASrc, LCounter.ChildByField(F_ENTITY))) = 'inc') or (Squash(CmpText(ASrc, LCounter.ChildByField(F_ENTITY))) = 'dec')) and (not LCounter.ChildByField(F_ARGS).IsNull) then
              LAssigned.Add(CmpText(ASrc, LCounter.ChildByField(F_ARGS).NamedChild(0)));
        end;
      if LRaised then Exit;
      for var LCall: TTSNode in NodesOf(ATry.ChildByField(F_TRY), N_CALL, False) do
        if TRegEx.IsMatch(Squash(CmpText(ASrc, LCall.ChildByField(F_ENTITY))), RE_FAIL_CALL, [roIgnoreCase]) then LFailed:= True;
      if LFailed then Exit;
      if (LAssigned.Count > 0) or LLeaves then
      begin
        var LAfter: string:= '';
        if (ABody.EndByte > ATry.EndByte) and (Integer(ABody.EndByte) <= Length(ASrc)) then
          LAfter:= MaskCode(TEncoding.UTF8.GetString(ASrc, Integer(ATry.EndByte), Integer(ABody.EndByte - ATry.EndByte)));
        // the handler leaves the test, so what follows the try runs only when nothing was raised
        if LLeaves and TRegEx.IsMatch(LAfter, '\b(Fail|FailFmt)\b', [roIgnoreCase]) then Exit;
        for var LName: string in LAssigned do
          if TRegEx.IsMatch(LAfter, '\b' + TRegEx.Escape(LName) + '\b', [roIgnoreCase]) then Exit;
      end;
      var LKw: TTSNode:= ATry;
      for var I: Integer:= 0 to ATry.ChildCount - 1 do
        if ATry.Child(I).NodeType = N_KW_TRY then LKw:= ATry.Child(I);
      LOut.Add(CmpFinding(AFile, RULE_DUNITX_EXPECTED_NO_FAIL, SEV_WARNING,
        'The handler expects an exception but nothing fails the test when none is raised: add Assert.Fail after the call in the try part', LKw, LKw));
    finally
      LAssigned.Free;
    end;
  end;

begin
  LTests:= TDictionary<string, Boolean>.Create;
  LOut:= TList<TLintFinding>.Create;
  try
    for var LType: TTSNode in NodesOf(ARoot, N_TYPE_DECL, False) do CollectTests(LType);
    if LTests.Count > 0 then
      for var LDef: TTSNode in NodesOf(ARoot, N_ROUTINE, False) do
      begin
        var LClass, LMethod: string;
        var LArity: Integer;
        if not MethodOf(ASrc, LDef, LClass, LMethod, LArity) then Continue;
        if not LTests.ContainsKey(LClass + '.' + LMethod) then Continue;
        var LBody: TTSNode:= LDef.ChildByField(F_BODY);
        for var LTry: TTSNode in NodesOf(LBody, N_TRY, True) do CheckTry(LTry, LBody);
      end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LTests.Free;
  end;
end;

class function TRcg3Checks.InlineCaptured(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  { The names declared by one body item when it is an inline declaration; empty otherwise. }
  function DeclaredNames(const AItem: TTSNode): TArray<string>;
  begin
    Result:= nil;
    if AItem.NodeType = N_ASSIGNMENT then
    begin
      var LLhs: TTSNode:= AItem.ChildByField(F_LHS);
      if (not LLhs.IsNull) and (LLhs.NodeType = N_VAR_ASSIGN_DEF) then
        for var I: Integer:= 0 to LLhs.NamedChildCount - 1 do
          if LLhs.NamedChild(I).NodeType = N_IDENT then Result:= Result + [CmpText(ASrc, LLhs.NamedChild(I))];
    end
    else if AItem.NodeType = N_VAR_DEF then
      for var I: Integer:= 0 to AItem.NamedChildCount - 1 do
        if AItem.NamedChild(I).NodeType = N_IDENT then Result:= Result + [CmpText(ASrc, AItem.NamedChild(I))];
  end;

  { True when the anonymous method ALambda outlives the statement that creates it: it is the right side of an assignment,
    or an argument of a call named in ESCAPE_CALLS, of TTask.Run, or of a routine whose name holds "async". }
  function Escapes(const ALambda: TTSNode): Boolean;
  begin
    var LParent: TTSNode:= ALambda.Parent;
    if LParent.IsNull then Exit(False);
    if LParent.NodeType = N_ASSIGNMENT then Exit(SameNode(LParent.ChildByField(F_RHS), ALambda));
    if LParent.NodeType <> N_ARGS then Exit(False);
    var LCall: TTSNode:= LParent.Parent;
    if LCall.IsNull or (LCall.NodeType <> N_CALL) then Exit(False);
    var LName: string:= StringReplace(Squash(CmpText(ASrc, LCall.ChildByField(F_ENTITY))), '&', '', [rfReplaceAll]);
    var LLt: Integer:= Pos('<', LName);
    if LLt > 0 then LName:= Copy(LName, 1, LLt - 1);
    var LLast: string:= LastSegment(LName);
    Result:= (IndexStr(LLast, ESCAPE_CALLS) >= 0) or (LName = ESCAPE_QUALIFIED) or LName.EndsWith('.' + ESCAPE_QUALIFIED) or
      LLast.Contains(ESCAPE_ASYNC);
  end;

  { Sets AFound to the start line of the first anonymous method under ANode that names the variable (AWord, masked text),
    does not redeclare it (AOwn) and escapes the iteration (Escapes); an anonymous method that names it but does not
    escape is searched for a nested one that does. A nested routine is not entered. }
  procedure VisitLambdas(const ANode: TTSNode; const AWord, AOwn: string; var AFound: Integer);
  begin
    if (AFound > 0) or ANode.IsNull then Exit;
    if ANode.NodeType = N_LAMBDA then
    begin
      var LText: string:= MaskCode(CmpText(ASrc, ANode));
      if (not TRegEx.IsMatch(LText, AWord, [roIgnoreCase])) or TRegEx.IsMatch(LText, AOwn, [roIgnoreCase]) then Exit;
      if Escapes(ANode) then
      begin
        AFound:= Integer(ANode.StartPoint.Row) + 1;
        Exit;
      end;
    end;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType <> N_ROUTINE then VisitLambdas(ANode.NamedChild(I), AWord, AOwn, AFound);
  end;

  { The line of the first anonymous method (outermost, not inside a routine) in the items after AFrom that names AName as a
    captured variable; 0 when none. }
  function CapturingLine(const AItems: TArray<TTSNode>; AFrom: Integer; const AName: string): Integer;
  begin
    Result:= 0;
    var LWord: string:= '\b' + TRegEx.Escape(AName) + '\b';
    var LOwn: string:= '\bvar\s+' + TRegEx.Escape(AName) + '\b|[(;]\s*(const\s+|var\s+|out\s+)?' + TRegEx.Escape(AName) + '\s*[:,]';
    for var J: Integer:= AFrom + 1 to High(AItems) do
    begin
      var LFound: Integer:= 0;
      VisitLambdas(AItems[J], LWord, LOwn, LFound);
      if LFound > 0 then Exit(LFound);
    end;
  end;

  procedure CheckLoop(const ALoop: TTSNode);
  begin
    var LBody: TTSNode:= ALoop.ChildByField(F_BODY);
    if LBody.IsNull then Exit;
    var LItems: TArray<TTSNode>:= nil;
    if (LBody.NodeType = N_BLOCK) or (LBody.NodeType = N_STATEMENTS) then
      for var I: Integer:= 0 to LBody.NamedChildCount - 1 do LItems:= LItems + [LBody.NamedChild(I)]
    else
      LItems:= [LBody];
    for var I: Integer:= 0 to High(LItems) do
      for var LName: string in DeclaredNames(LItems[I]) do
      begin
        var LLine: Integer:= CapturingLine(LItems, I, LName);
        if LLine > 0 then
          LOut.Add(CmpFinding(AFile, RULE_INLINE_CAPTURED, SEV_WARNING,
            Format('%s is declared inside the loop but captured by the anonymous method on line %d, which outlives the iteration (stored, queued or run on another thread): every closure shares this one variable, so each sees the last value; pass it through a function parameter instead', [LName, LLine]),
            LItems[I], LItems[I]));
      end;
  end;

  procedure Walk(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    var LType: string:= N.NodeType;
    if (LType = 'for') or (LType = 'foreach') or (LType = 'while') or (LType = 'repeat') then CheckLoop(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I));
  end;

begin
  LOut:= TList<TLintFinding>.Create;
  try
    Walk(ARoot);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class function TRcg3Checks.MonitorWait(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOut: TList<TLintFinding>;

  { True when a while / repeat lies between ACall and its routine (or anonymous method). }
  function InLoop(const ACall: TTSNode): Boolean;
  begin
    Result:= False;
    var LUp: TTSNode:= ACall.Parent;
    while not LUp.IsNull do
    begin
      if (LUp.NodeType = N_ROUTINE) or (LUp.NodeType = N_LAMBDA) then Exit;
      if (LUp.NodeType = 'while') or (LUp.NodeType = 'repeat') then Exit(True);
      LUp:= LUp.Parent;
    end;
  end;

  { True when ADecl declares AName; AIsCondition tells whether its type is a condition variable. }
  function Declares(const ADecl: TTSNode; const AName: string; out AIsCondition: Boolean): Boolean;
  begin
    var LType: string:= LastSegment(CmpText(ASrc, ADecl.ChildByField(F_TYPE)));
    AIsCondition:= (LType = TYPE_CV_CS) or (LType = TYPE_CV_MUTEX);
    for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
      if (ADecl.NamedChild(I).NodeType = N_IDENT) and (Squash(CmpText(ASrc, ADecl.NamedChild(I))) = AName) then Exit(True);
    Result:= False;
  end;

  { True when AName is a local, a field or a unit-level variable declared with a condition-variable type. A local decides
    alone; every field and variable of that name in the unit must agree. }
  function IsConditionVariable(const ACall: TTSNode; const AName: string): Boolean;
  begin
    Result:= False;
    var LDef: TTSNode:= ACall.Parent;
    while (not LDef.IsNull) and (LDef.NodeType <> N_ROUTINE) do LDef:= LDef.Parent;
    if LDef.IsNull then Exit;
    var LWanted: string:= Squash(AName);
    var LSelf: Boolean:= LWanted.StartsWith(SELF_DOT);
    if LSelf then LWanted:= LWanted.Substring(Length(SELF_DOT));
    var LIsCondition: Boolean;
    if not LSelf then
      for var LDecl: TTSNode in NodesOf(LDef, N_DECL_VAR, True) + NodesOf(LDef, N_VAR_DEF, True) + NodesOf(LDef, N_DECL_ARG, True) do
        if Declares(LDecl, LWanted, LIsCondition) then Exit(LIsCondition);
    for var LDecl: TTSNode in NodesOf(ARoot, N_DECL_FIELD, True) + NodesOf(ARoot, N_DECL_VAR, True) do
      if Declares(LDecl, LWanted, LIsCondition) then
      begin
        if not LIsCondition then Exit(False);
        Result:= True;
      end;
  end;

begin
  LOut:= TList<TLintFinding>.Create;
  try
    for var LCall: TTSNode in NodesOf(ARoot, N_CALL, False) do
    begin
      var LEntity: TTSNode:= LCall.ChildByField(F_ENTITY);
      if LEntity.IsNull or (LEntity.NodeType <> N_DOT) then Continue;
      var LLhs: string:= Squash(CmpText(ASrc, LEntity.ChildByField(F_LHS)));
      var LRhs: string:= Squash(CmpText(ASrc, LEntity.ChildByField(F_RHS)));
      var LHit: Boolean:= ((LLhs = 'tmonitor') or (LLhs = 'system.tmonitor')) and (LRhs = 'wait');
      if (not LHit) and (LRhs = 'waitfor') then LHit:= IsConditionVariable(LCall, LLhs);
      if LHit and (not InLoop(LCall)) then
        LOut.Add(CmpFinding(AFile, RULE_MONITOR_WAIT_NOT_IN_LOOP, SEV_WARNING,
          'A monitor / condition-variable wait can return without the condition being true (spurious wake-up, timeout): wrap it in while not <condition> do', LCall, LCall));
    end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

class function TRcg3Checks.RaiseInHash(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
var
  LOverrides: TDictionary<string, Boolean>;
  LOut: TList<TLintFinding>;

  procedure CollectOverrides(const AType: TTSNode);
  begin
    var LClass: string:= LastSegment(CmpText(ASrc, AType.ChildByField(F_NAME)));
    for var LDecl: TTSNode in NodesOf(AType, N_DECL_PROC, False) do
    begin
      var LOverride: Boolean:= False;
      for var I: Integer:= 0 to LDecl.NamedChildCount - 1 do
        if (LDecl.NamedChild(I).NodeType = 'procAttribute') and (LDecl.NamedChild(I).ChildCount > 0)
          and (LDecl.NamedChild(I).Child(0).NodeType = KW_OVERRIDE) then LOverride:= True;
      if not LOverride then Continue;
      var LMethod: string:= Squash(CmpText(ASrc, LDecl.ChildByField(F_NAME)));
      if (LMethod = 'equals') or (LMethod = 'gethashcode') or (LMethod = 'tostring') then
        LOverrides.AddOrSetValue(Format('%s.%s/%d', [LClass, LMethod, DeclArity(LDecl)]), True);
    end;
  end;

  { True when the raise sits in the try part of a try..except below the method (the exception may be caught). }
  function MayBeCaught(const ARaise, ADef: TTSNode): Boolean;
  begin
    Result:= False;
    var LChild: TTSNode:= ARaise;
    var LUp: TTSNode:= ARaise.Parent;
    while (not LUp.IsNull) and (not SameNode(LUp, ADef)) do
    begin
      if (LUp.NodeType = N_ROUTINE) or (LUp.NodeType = N_LAMBDA) then Exit(True);
      if (LUp.NodeType = N_TRY) and (not LUp.ChildByField(F_EXCEPT).IsNull) and SameNode(LUp.ChildByField(F_TRY), LChild) then Exit(True);
      LChild:= LUp;
      LUp:= LUp.Parent;
    end;
  end;

begin
  LOverrides:= TDictionary<string, Boolean>.Create;
  LOut:= TList<TLintFinding>.Create;
  try
    for var LType: TTSNode in NodesOf(ARoot, N_TYPE_DECL, False) do CollectOverrides(LType);
    if LOverrides.Count > 0 then
      for var LDef: TTSNode in NodesOf(ARoot, N_ROUTINE, False) do
      begin
        var LClass, LMethod: string;
        var LArity: Integer;
        if not MethodOf(ASrc, LDef, LClass, LMethod, LArity) then Continue;
        if not LOverrides.ContainsKey(Format('%s.%s/%d', [LClass, LMethod, LArity])) then Continue;
        for var LRaise: TTSNode in NodesOf(LDef.ChildByField(F_BODY), N_RAISE, True) do
          if not MayBeCaught(LRaise, LDef) then
            LOut.Add(CmpFinding(AFile, RULE_RAISE_IN_HASH_OR_TOSTRING, SEV_WARNING,
              Format('%s.%s must not raise: callers (dictionaries, the debugger, string formatting) do not expect an exception from it', [LClass, LMethod]),
              LRaise, LRaise));
      end;
    Result:= LOut.ToArray;
  finally
    LOut.Free;
    LOverrides.Free;
  end;
end;

class procedure TV167RCG3Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DUNITX_EXPECTED_NO_FAIL, 'other', SEV_WARNING, 'A [Test] method that catches a typed exception ' +
    'without an Assert.Fail in the try part, a re-raise, or a flag read afterwards: the test passes when nothing is raised', False));
  ADecls.Add(V151Rule(RULE_INLINE_CAPTURED, 'bug-patterns', SEV_WARNING, 'An inline var declared directly in a loop body and ' +
    'named inside a later anonymous method of that body that outlives the iteration (assigned, added to a collection, passed ' +
    'to a constructor, TThread.Queue / CreateAnonymousThread, TTask.Run or an *Async routine): all closures share the one ' +
    'variable (verified on Delphi 13). A callback the callee runs at once is not reported', False));
  ADecls.Add(V151Rule(RULE_MONITOR_WAIT_NOT_IN_LOOP, 'concurrency', SEV_WARNING, 'TMonitor.Wait or a TConditionVariableCS / ' +
    'TConditionVariableMutex WaitFor with no while / repeat around it: a spurious or timed-out wake-up goes on as if the condition held', False));
  ADecls.Add(V151Rule(RULE_RAISE_IN_HASH_OR_TOSTRING, 'bug-patterns', SEV_WARNING, 'A raise that can escape an overridden Equals, ' +
    'GetHashCode or ToString (not inside the try part of a try..except, not in a nested routine or anonymous method)', False));
end;

class function TV167RCG3Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LExpect: Boolean:= Enabled(RULE_DUNITX_EXPECTED_NO_FAIL);
  var LInline: Boolean:= Enabled(RULE_INLINE_CAPTURED);
  var LMonitor: Boolean:= Enabled(RULE_MONITOR_WAIT_NOT_IN_LOOP);
  var LRaise: Boolean:= Enabled(RULE_RAISE_IN_HASH_OR_TOSTRING);
  if not (LExpect or LInline or LMonitor or LRaise) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LRoot: TTSNode:= LParsed.Tree.RootNode;
  if LExpect then Result:= Result + TRcg3Checks.ExpectedWithoutFail(ACtx.Path, LParsed.Src, LRoot);
  if LInline then Result:= Result + TRcg3Checks.InlineCaptured(ACtx.Path, LParsed.Src, LRoot);
  if LMonitor then Result:= Result + TRcg3Checks.MonitorWait(ACtx.Path, LParsed.Src, LRoot);
  if LRaise then Result:= Result + TRcg3Checks.RaiseInHash(ACtx.Path, LParsed.Src, LRoot);
end;

class function TV167RCG3Rules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@0172 -- REVIEWED 2026-12-04 v167 RC-G3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG3Rules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@a856 -- REVIEWED 2026-12-04 v167 RC-G3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV167RCG3Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@7c19 -- REVIEWED 2026-12-04 v167 RC-G3: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
