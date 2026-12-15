unit V164.DI.Ast;

{ Wave v164 (1.64) lane D2 -- the three per-file Spring4D dependency-injection rules B5-B7 of PLAN-RULES-165,
  read from ONE unit's parse tree (no index, no library, no extraction fact):

  di-resolve-in-loop (B5, ON, hint): a generic `Resolve<I>` / `TryResolve<I>` (any receiver, or bare) that runs
    once per iteration of a for / for-in / while / repeat loop of its routine: the body of a for or for-in, the
    condition or body of a while or repeat. The `for` bounds and the for-in iterable run once and are not
    reported. The walk up stops at the routine and at an anonymous method (a closure does not run per
    iteration of the loop that creates it). A unit that declares a routine of its own named Resolve is skipped:
    the call is then its own method, not the container's.

  di-service-locator (B6, OFF, hint): a `Resolve<I>` / `TryResolve<I>` in a unit that holds no registration
    (no generic call whose name starts with Register) -- the unit is not a composition root, so it pulls its
    dependency from the container instead of receiving it. OFF by default: policy, high false-positive rate
    by design. The same own-Resolve skip as B5. The .dpr is never linted by this per-file check and so is never
    reported. FP-F4 (1.67) exempts three shapes MEASURE-ON found to be 14 of 22 ORM3 samples: a Resolve on a
    PARAMETER of an enclosing routine (a factory that is handed the container), a Resolve assigned to a UNIT-LEVEL
    variable of the unit (the unit's lazy global accessor), and a Resolve inside ServiceCreate / ServiceStart /
    ServiceExecute of a class this unit declares as class(TService) (the process entry point of a service host).

  di-registration-error-swallowed (B7, ON, warning): a generic `Register...<T>` call (RegisterType,
    RegisterInstance, RegisterFactory ...) inside the `try` part of a try..except that swallows, or inside an
    anonymous method passed as an argument to a routine of this unit that swallows (SafeRegister(procedure
    begin ... end)). A try swallows when its except section is empty (`except end`) or holds an `on E: T do ;`
    handler with no statement. A routine swallows when it has a parameter and contains a swallowing try. A
    duplicate or broken registration is then lost silently. An inline try reports at the registration; a
    swallowing helper reports ONCE, on its own swallowing try, however many call sites feed it (ORM3 SERVER gave
    264 identical findings per call site).

  Wave v165 (1.65) lane D3b adds B10 to the same walk:

  di-register-after-build (B10, ON, warning): a generic Register...<T> call on the receiver text R that follows, in
    source order and in the same routine, a R.Build (receiver text compared without case). The container is
    already built, so the registration is lost or raises. Silent when the two sit in different branches of one
    if..else, when the receivers differ, and across routines. The .dpr is never linted by this per-file check. }

interface

uses
  System.SysUtils, System.Generics.Collections, TreeSitter, DRagLint.Core.Model, DRagLint.V151.Api;

const
  /// <summary>Rule id: Resolve of a container service per iteration of a loop.</summary>
  RULE_DI_RESOLVE_IN_LOOP = 'di-resolve-in-loop';
  /// <summary>Rule id: Resolve outside a composition root (OFF by default).</summary>
  RULE_DI_SERVICE_LOCATOR = 'di-service-locator';
  /// <summary>Rule id: a registration whose errors are swallowed.</summary>
  RULE_DI_REGISTRATION_SWALLOWED = 'di-registration-error-swallowed';
  /// <summary>Rule id: a registration on a container after its Build (1.65, B10).</summary>
  RULE_DI_REGISTER_AFTER_BUILD = 'di-register-after-build';
  /// <summary>Catalog category of the three rules (new in 1.64; INT adds it to the category list).</summary>
  DI_CATEGORY = 'dependency-injection';

type
  /// <summary>Which of the four DI rules a run computes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (V164.DI.Ast.pas), V164.DI.Ast.TDiAstChecks.Check (V164.DI.Ast.pas), V164.DI.Ast.TDiRun.Run (V164.DI.Ast.pas), V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas)</para>
  /// <para>Used in units: V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiAstWants = record
    /// <summary>Compute di-resolve-in-loop.</summary>
    ResolveInLoop: Boolean;
    /// <summary>Compute di-service-locator.</summary>
    ServiceLocator: Boolean;
    /// <summary>Compute di-registration-error-swallowed.</summary>
    RegistrationSwallowed: Boolean;
    /// <summary>Compute di-register-after-build.</summary>
    RegisterAfterBuild: Boolean;
  end;

  /// <summary>The B5-B7 and B10 checks over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Never touches the index.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas)</para>
  /// <para>Used in units: V164.DI.Ast</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDiAstChecks = class
  public
    /// <summary>Runs the wanted DI rules over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AWants">Which rules to compute.</param>
    /// <returns>Findings in source order per rule; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: V164.DI.Ast.TV164DiAstRules.CheckFile (V164.DI.Ast.pas)</para>
    /// <para>Calls: V164.DI.Ast.TDiRun.Create, V164.DI.Ast.TDiRun.Run</para>
    /// <para>Returns: LRun.Run(AWants)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="V164.DI.Ast.TDiRun.Create"/>
    /// <seealso cref="V164.DI.Ast.TDiRun.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
      const AWants: TDiAstWants): TArray<TLintFinding>; static;
  end;

  /// <summary>Provider entry points of lane D2; every method is called by TV151Dispatch (INT registers the lane).</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164DiAstRules = class
  public
    /// <summary>Declares the four rule ids (B6 OFF by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckDfm"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckFile"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the DI rules this run enabled, from the parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store is not used.</param>
    /// <returns>Findings; nil when none, when no DI rule is enabled or the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151FileCtx.Wants, System.SysUtils.SameText/2, TreeSitter.TTSTree.RootNode, V164.DI.Ast.TDiAstChecks.Check</para>
    /// <para>Returns: nil; TDiAstChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWants)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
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
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.Catalog"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckFile"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckProject"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckRawBytes"/>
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
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.Catalog"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckDfm"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckFile"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckProject"/>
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
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.Catalog"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckDfm"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckFile"/>
    /// <seealso cref="V164.DI.Ast.TV164DiAstRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils, System.RegularExpressions, DRagLint.Diagnostics.ParseCache, DRagLint.V151.CMP.Support;

const
  N_TPL = 'exprTpl';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_ARGS = 'exprArgs';
  N_IDENT = 'identifier';
  N_ROUTINE = 'defProc';
  N_HEADER = 'declProc';
  N_PARAM = 'declArg';
  N_LAMBDA = 'lambda';
  N_TRY = 'try';
  N_HANDLER = 'exceptionHandler';
  N_FOR = 'for';
  N_FOREACH = 'foreach';
  N_WHILE = 'while';
  N_REPEAT = 'repeat';
  N_BLOCK = 'block';
  N_STATEMENT = 'statement';
  K_EXCEPT = 'kExcept';
  K_END = 'kEnd';
  K_BEGIN = 'kBegin';
  K_DO = 'kDo';
  F_ENTITY = 'entity';
  F_RHS = 'rhs';
  F_NAME = 'name';
  F_HEADER = 'header';
  F_BODY = 'body';
  F_TRY = 'try';
  F_ARGS = 'args';
  BUILD_NAME = 'build';
  N_IF_ELSE = 'ifElse';
  K_ELSE = 'kElse';
  RESOLVE_NAMES: array[0..1] of string = ('resolve', 'tryresolve');
  N_ASSIGNMENT = 'assignment';
  N_DECL_VARS = 'declVars';
  N_DECL_VAR = 'declVar';
  N_DECL_TYPE = 'declType';
  N_DECL_CLASS = 'declClass';
  N_GENERIC_DOT = 'genericDot';
  F_LHS = 'lhs';
  F_TYPE = 'type';
  SERVICE_ENTRY_NAMES: array[0..2] of string = ('servicecreate', 'servicestart', 'serviceexecute');
  RX_SERVICE_CLASS = '^class\s*\(\s*(?:[\w.]*\.)?TService\s*[,)]';
  REGISTER_PREFIX = 'register';
  SEV_HINT = 'hint';
  SEV_WARNING = 'warning';

type
  { One run over one unit; owns nothing but its lists. }
  TDiRun = class  // dl:ok high-response@8713 -- REVIEWED 2026-12-03 v165 D3b: one run object per unit shares the tree, the collected nodes and the findings of rules B5-B7; B10 already lives in its own class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    FResolves: TList<TTSNode>;
    FRegisters: TList<TTSNode>;
    FSwallowers: TDictionary<string, TTSNode>;
    FOwnResolve: Boolean;
    FUnitVars: TList<string>;
    FServiceClasses: TList<string>;
    procedure CollectUnitScope(const N: TTSNode);
    function ParamNames(const ARoutine: TTSNode): TArray<string>;
    function ParamsAround(const ANode: TTSNode): TArray<string>;
    function LocatorExempt(const AResolve: TTSNode): Boolean;
    function Low(const N: TTSNode): string;
    procedure Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
    class procedure Collect(const N: TTSNode; ARoutines, ATries, ATpls: TList<TTSNode>); static;
    class function SameNode(const A, B: TTSNode): Boolean; static;
    class function Within(const AInner, AOuter: TTSNode): Boolean; static;
    function TplName(const ATpl: TTSNode): string;
    function RoutineName(const ARoutine: TTSNode): string;
    function IsSwallowingTry(const ATry: TTSNode): Boolean;
    class function IsEmptyBody(const ABody: TTSNode): Boolean; static;
    class function HandlerBody(const AHandler: TTSNode): TTSNode; static;
    procedure FindSwallowers(ARoutines, ATries: TList<TTSNode>);
    function ClosureSwallowed(const ALambda: TTSNode; out AHelper: string): Boolean;
    function InLoopBody(const ANode: TTSNode): Boolean;
    function SwallowedAround(const ANode: TTSNode; out AHelper: string): Boolean;
    procedure CheckResolveInLoop;
    procedure CheckServiceLocator;
    procedure CheckSwallowed;
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    function Run(const AWants: TDiAstWants): TArray<TLintFinding>;
  end;

  { B10 over one unit: registrations that follow a Build of the same container. Owns nothing; findings go to the
    caller's list. }
  TDiBuildOrder = class
  private
    FFile: string;
    FSrc: TBytes;
    FRoot: TTSNode;
    FOut: TList<TLintFinding>;
    function Low(const N: TTSNode): string;
    procedure CollectBuilds(const N: TTSNode; ABuilds: TList<TTSNode>);
    function ReceiverOf(const ACall: TTSNode): string;
    class function RoutineStart(const ANode: TTSNode): Integer; static;
    class function InExclusiveBranch(const ABuild, ARegister: TTSNode): Boolean; static;
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AOut: TList<TLintFinding>);
    procedure Check(ARegisters: TList<TTSNode>);
    class procedure Run(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; ARegisters: TList<TTSNode>;
      AOut: TList<TLintFinding>); static;
  end;

constructor TDiRun.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= TList<TLintFinding>.Create;
  FResolves:= TList<TTSNode>.Create;
  FRegisters:= TList<TTSNode>.Create;
  FSwallowers:= TDictionary<string, TTSNode>.Create;
  FUnitVars:= TList<string>.Create;
  FServiceClasses:= TList<string>.Create;
end;

destructor TDiRun.Destroy;
begin
  FServiceClasses.Free;
  FUnitVars.Free;
  FSwallowers.Free;
  FRegisters.Free;
  FResolves.Free;
  FOut.Free;
  inherited Destroy;
end;

function TDiRun.Low(const N: TTSNode): string;
begin
  Result:= CmpLow(FSrc, N);
end;

procedure TDiRun.Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
begin
  FOut.Add(CmpFinding(FFile, ARule, ASeverity, AMessage, ANode, ANode));
end;

class function TDiRun.SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

class function TDiRun.Within(const AInner, AOuter: TTSNode): Boolean;
begin
  Result:= (not AInner.IsNull) and (not AOuter.IsNull) and (AInner.StartByte >= AOuter.StartByte) and
    (AInner.EndByte <= AOuter.EndByte);
end;

{ The method name a generic call names: `Resolve` of `C.Resolve<IFoo>`, lower case; '' when none. }
function TDiRun.TplName(const ATpl: TTSNode): string;
begin
  var LEntity: TTSNode:= ATpl.ChildByField(F_ENTITY);
  if LEntity.IsNull then Exit('');
  if LEntity.NodeType = N_DOT then LEntity:= LEntity.ChildByField(F_RHS);
  Result:= if (not LEntity.IsNull) and (LEntity.NodeType = N_IDENT) then Low(LEntity) else '';
end;

{ The last name of a routine header (`TFoo.Bar` -> bar), lower case. }
function TDiRun.RoutineName(const ARoutine: TTSNode): string;
begin
  var LHeader: TTSNode:= ARoutine.ChildByField(F_HEADER);
  if LHeader.IsNull then Exit('');
  var LName: TTSNode:= LHeader.ChildByField(F_NAME);
  if LName.IsNull then Exit('');
  Result:= Low(LName);
  var LGeneric: Integer:= Pos('<', Result);
  if LGeneric > 0 then Result:= Copy(Result, 1, LGeneric - 1);
  var LDot: Integer:= LastDelimiter('.', Result);
  if LDot > 0 then Result:= Copy(Result, LDot + 1, MaxInt);
end;

{ One walk collecting the routines, the tries and the generic calls. }
class procedure TDiRun.Collect(const N: TTSNode; ARoutines, ATries, ATpls: TList<TTSNode>);
begin
  if N.IsNull then Exit;
  var LType: string:= N.NodeType;
  if LType = N_ROUTINE then ARoutines.Add(N)
  else if LType = N_TRY then ATries.Add(N)
  else if LType = N_TPL then ATpls.Add(N);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    Collect(N.NamedChild(I), ARoutines, ATries, ATpls);
end;

{ An empty handler body: no body at all, an empty block, or a statement without content. }
class function TDiRun.IsEmptyBody(const ABody: TTSNode): Boolean;
begin
  if ABody.IsNull then Exit(True);
  if ABody.NodeType = N_BLOCK then
  begin
    for var I: Integer:= 0 to ABody.NamedChildCount - 1 do
    begin
      var LType: string:= ABody.NamedChild(I).NodeType;
      if (LType <> K_BEGIN) and (LType <> K_END) then Exit(False);
    end;
    Exit(True);
  end;
  Result:= (ABody.NodeType = N_STATEMENT) and (ABody.NamedChildCount = 0);
end;

{ The first named child after the do of an on E: T do ... handler; a null node when the handler has none. }
class function TDiRun.HandlerBody(const AHandler: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LAfterDo: Boolean:= False;
  for var I: Integer:= 0 to AHandler.NamedChildCount - 1 do
  begin
    var LKid: TTSNode:= AHandler.NamedChild(I);
    if LAfterDo then Exit(LKid);
    if LKid.NodeType = K_DO then LAfterDo:= True;
  end;
end;

{ try ... except end, or an except section holding an `on E: T do ;` handler with no statement. }
function TDiRun.IsSwallowingTry(const ATry: TTSNode): Boolean;
begin
  Result:= False;
  var LSeenExcept: Boolean:= False;
  var LPrev: string:= '';
  for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
  begin
    var LKid: TTSNode:= ATry.NamedChild(I);
    var LType: string:= LKid.NodeType;
    if LType = K_EXCEPT then LSeenExcept:= True
    else if (LType = K_END) and (LPrev = K_EXCEPT) then Exit(True)
    else if LSeenExcept and (LType = N_HANDLER) and IsEmptyBody(HandlerBody(LKid)) then Exit(True);
    LPrev:= LType;
  end;
end;

{ Routines of the unit that have a parameter and contain a swallowing try: SafeRegister(AProc). }
procedure TDiRun.FindSwallowers(ARoutines, ATries: TList<TTSNode>);
begin
  for var LRoutine: TTSNode in ARoutines do
  begin
    var LHeader: TTSNode:= LRoutine.ChildByField(F_HEADER);
    if LHeader.IsNull then Continue;
    var LArgs: TTSNode:= LHeader.ChildByField(F_ARGS);
    if LArgs.IsNull then Continue;
    var LHasParam: Boolean:= False;
    for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
      if LArgs.NamedChild(I).NodeType = N_PARAM then LHasParam:= True;
    if not LHasParam then Continue;
    for var LTry: TTSNode in ATries do
      if Within(LTry, LRoutine) and IsSwallowingTry(LTry) then
      begin
        FSwallowers.AddOrSetValue(RoutineName(LRoutine), LTry);
        Break;
      end;
  end;
end;

{ The anonymous method is an argument of a call to a swallowing routine of this unit. }
function TDiRun.ClosureSwallowed(const ALambda: TTSNode; out AHelper: string): Boolean;
begin
  Result:= False;
  AHelper:= '';
  var LArgs: TTSNode:= ALambda.Parent;
  if LArgs.IsNull or (LArgs.NodeType <> N_ARGS) then Exit;
  var LCall: TTSNode:= LArgs.Parent;
  if LCall.IsNull or (LCall.NodeType <> N_CALL) then Exit;
  var LEntity: TTSNode:= LCall.ChildByField(F_ENTITY);
  if LEntity.IsNull then Exit;
  if LEntity.NodeType = N_DOT then LEntity:= LEntity.ChildByField(F_RHS);
  Result:= (not LEntity.IsNull) and (LEntity.NodeType = N_IDENT) and FSwallowers.ContainsKey(Low(LEntity));
  if Result then AHelper:= Low(LEntity);
end;

{ The node runs once per iteration of an enclosing loop of its routine. }
function TDiRun.InLoopBody(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LChild: TTSNode:= ANode;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    var LType: string:= LUp.NodeType;
    if (LType = N_ROUTINE) or (LType = N_LAMBDA) then Exit;
    if (LType = N_WHILE) or (LType = N_REPEAT) then Exit(True);
    if ((LType = N_FOR) or (LType = N_FOREACH)) and Within(LChild, LUp.ChildByField(F_BODY)) then Exit(True);
    LChild:= LUp;
    LUp:= LUp.Parent;
  end;
end;

{ The registration sits in the try part of a swallowing try, or in a closure given to a swallowing routine. }
function TDiRun.SwallowedAround(const ANode: TTSNode; out AHelper: string): Boolean;
begin
  Result:= False;
  AHelper:= '';
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    var LType: string:= LUp.NodeType;
    if LType = N_ROUTINE then Exit;
    if LType = N_LAMBDA then Exit(ClosureSwallowed(LUp, AHelper));
    if (LType = N_TRY) and Within(ANode, LUp.ChildByField(F_TRY)) and IsSwallowingTry(LUp) then Exit(True);
    LUp:= LUp.Parent;
  end;
end;

procedure TDiRun.CheckResolveInLoop;
begin
  if FOwnResolve then Exit;
  for var LResolve: TTSNode in FResolves do
    if InLoopBody(LResolve) then
      Emit(RULE_DI_RESOLVE_IN_LOOP, SEV_HINT, 'Container lookup on every iteration of this loop -- resolve once before the loop and reuse the instance', LResolve);
end;

{ Collects the unit-level variable names and the classes declared as class(TService), lower case. A routine, an
  anonymous method and a class body are not entered (their var sections are locals or class vars). }
procedure TDiRun.CollectUnitScope(const N: TTSNode);
begin
  if N.IsNull then Exit;
  var LType: string:= N.NodeType;
  if (LType = N_ROUTINE) or (LType = N_LAMBDA) then Exit;
  if LType = N_DECL_TYPE then
  begin
    var LClass: TTSNode:= N.ChildByField(F_TYPE);
    var LName: TTSNode:= N.ChildByField(F_NAME);
    if (not LClass.IsNull) and (LClass.NodeType <> N_DECL_CLASS) then
      for var I: Integer:= 0 to LClass.NamedChildCount - 1 do
        if LClass.NamedChild(I).NodeType = N_DECL_CLASS then LClass:= LClass.NamedChild(I);
    if (not LClass.IsNull) and (LClass.NodeType = N_DECL_CLASS) and (not LName.IsNull) and
      TRegEx.IsMatch(CmpText(FSrc, LClass), RX_SERVICE_CLASS, [roIgnoreCase]) then FServiceClasses.Add(Low(LName));
    Exit;
  end;
  if LType = N_DECL_VARS then
  begin
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if N.NamedChild(I).NodeType = N_DECL_VAR then
        for var J: Integer:= 0 to N.NamedChild(I).NamedChildCount - 1 do
          if N.NamedChild(I).NamedChild(J).NodeType = N_IDENT then FUnitVars.Add(Low(N.NamedChild(I).NamedChild(J)));
    Exit;
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectUnitScope(N.NamedChild(I));
end;

{ The parameter names (lower case) of one routine. }
function TDiRun.ParamNames(const ARoutine: TTSNode): TArray<string>;
begin
  Result:= nil;
  var LHeader: TTSNode:= ARoutine.ChildByField(F_HEADER);
  var LArgs: TTSNode:= if LHeader.IsNull then Default(TTSNode) else LHeader.ChildByField(F_ARGS);
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LParam: TTSNode:= LArgs.NamedChild(I);
    if LParam.NodeType <> N_PARAM then Continue;
    for var J: Integer:= 0 to LParam.NamedChildCount - 1 do
      if LParam.NamedChild(J).NodeType = N_IDENT then Result:= Result + [Low(LParam.NamedChild(J))];
  end;
end;

{ The parameter names (lower case) of every routine around ANode, innermost first. }
function TDiRun.ParamsAround(const ANode: TTSNode): TArray<string>;
begin
  Result:= nil;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = N_ROUTINE then Result:= Result + ParamNames(LUp);
    LUp:= LUp.Parent;
  end;
end;

{ FP-F4: a Resolve that is not service-locator use -- on a parameter of an enclosing routine (the container was handed
  in: a factory), assigned to a unit-level variable (the unit's lazy global accessor), or inside ServiceCreate /
  ServiceStart / ServiceExecute of a class(TService) of this unit (the process entry point). }
function TDiRun.LocatorExempt(const AResolve: TTSNode): Boolean;
begin
  var LEntity: TTSNode:= AResolve.ChildByField(F_ENTITY);
  if (not LEntity.IsNull) and (LEntity.NodeType = N_DOT) then
  begin
    var LRecv: TTSNode:= LEntity.ChildByField(F_LHS);
    if (not LRecv.IsNull) and (LRecv.NodeType = N_IDENT) and (IndexStr(Low(LRecv), ParamsAround(AResolve)) >= 0) then Exit(True);
  end;
  var LValue: TTSNode:= AResolve;
  if (not LValue.Parent.IsNull) and (LValue.Parent.NodeType = N_CALL) and SameNode(LValue.Parent.ChildByField(F_ENTITY), LValue) then
    LValue:= LValue.Parent;
  var LAssign: TTSNode:= LValue.Parent;
  if (not LAssign.IsNull) and (LAssign.NodeType = N_ASSIGNMENT) and SameNode(LAssign.ChildByField(F_RHS), LValue) then
  begin
    var LTarget: TTSNode:= LAssign.ChildByField(F_LHS);
    if (not LTarget.IsNull) and (LTarget.NodeType = N_IDENT) and FUnitVars.Contains(Low(LTarget)) then Exit(True);
  end;
  var LUp: TTSNode:= AResolve.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> N_ROUTINE) do LUp:= LUp.Parent;
  if LUp.IsNull then Exit(False);
  var LHeader: TTSNode:= LUp.ChildByField(F_HEADER);
  var LName: TTSNode:= if LHeader.IsNull then Default(TTSNode) else LHeader.ChildByField(F_NAME);
  if LName.IsNull or (LName.NodeType <> N_GENERIC_DOT) then Exit(False);
  var LClass: TTSNode:= LName.ChildByField(F_LHS);
  var LMethod: TTSNode:= LName.ChildByField(F_RHS);
  Result:= (not LClass.IsNull) and (not LMethod.IsNull) and (IndexStr(Low(LMethod), SERVICE_ENTRY_NAMES) >= 0) and
    FServiceClasses.Contains(Low(LClass));
end;

procedure TDiRun.CheckServiceLocator;
begin
  if FOwnResolve or (FRegisters.Count > 0) then Exit;
  CollectUnitScope(FRoot);
  for var LResolve: TTSNode in FResolves do
    if not LocatorExempt(LResolve) then
      Emit(RULE_DI_SERVICE_LOCATOR, SEV_HINT, 'Resolve in a unit that registers nothing -- service-locator use outside the composition root; take the dependency by constructor instead', LResolve);
end;

{ A registration inside an inline swallowing try is reported at the registration; one handed to a swallowing helper
  (SafeRegister) is reported ONCE, on the helper's swallowing try, however many call sites feed it. }
procedure TDiRun.CheckSwallowed;
begin
  var LReported: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LRegister: TTSNode in FRegisters do
    begin
      var LHelper: string;
      var LTry: TTSNode;
      if not SwallowedAround(LRegister, LHelper) then Continue;
      if LHelper = '' then
        Emit(RULE_DI_REGISTRATION_SWALLOWED, SEV_WARNING, 'Registration inside an exception handler that swallows -- a duplicate or broken registration is lost silently', LRegister)
      else if FSwallowers.TryGetValue(LHelper, LTry) and not LReported.ContainsKey(LHelper) then
      begin
        LReported.Add(LHelper, True);
        Emit(RULE_DI_REGISTRATION_SWALLOWED, SEV_WARNING, 'Helper ' + LHelper + ' swallows every exception of the registrations handed to it -- a duplicate or broken registration is lost silently (reported once for all call sites)', LTry);
      end;
    end;
  finally
    LReported.Free;
  end;
end;

constructor TDiBuildOrder.Create(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; AOut: TList<TLintFinding>);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FOut:= AOut;
end;

class procedure TDiBuildOrder.Run(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; ARegisters: TList<TTSNode>;
  AOut: TList<TLintFinding>);
begin
  var LOrder: TDiBuildOrder:= TDiBuildOrder.Create(AFile, ASrc, ARoot, AOut);
  try
    LOrder.Check(ARegisters);
  finally
    LOrder.Free;
  end;
end;

function TDiBuildOrder.Low(const N: TTSNode): string;
begin
  Result:= CmpLow(FSrc, N);
end;
{ Every `R.Build` member access of the unit (the call `R.Build()` holds one too). }
procedure TDiBuildOrder.CollectBuilds(const N: TTSNode; ABuilds: TList<TTSNode>);
begin
  if N.IsNull then Exit;
  if N.NodeType = N_DOT then
  begin
    var LRhs: TTSNode:= N.ChildByField(F_RHS);
    if (not LRhs.IsNull) and (LRhs.NodeType = N_IDENT) and (Low(LRhs) = BUILD_NAME) then ABuilds.Add(N);
  end;
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    CollectBuilds(N.NamedChild(I), ABuilds);
end;

{ The receiver text of a generic call `R.Register...<T>`, lower case; '' for a bare call. }
function TDiBuildOrder.ReceiverOf(const ACall: TTSNode): string;
begin
  Result:= '';
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  if LEntity.IsNull or (LEntity.NodeType <> N_DOT) or (LEntity.NamedChildCount = 0) then Exit;
  Result:= Low(LEntity.NamedChild(0));
end;

{ Start byte of the routine around the node; -1 outside every routine (an initialization section). }
class function TDiBuildOrder.RoutineStart(const ANode: TTSNode): Integer;
begin
  Result:= -1;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = N_ROUTINE then Exit(LUp.StartByte);
    LUp:= LUp.Parent;
  end;
end;

{ The two nodes sit in different branches of one if..else, so only one of them ever runs. An if..else the
  tree gives no else keyword for counts as exclusive (silent). }
class function TDiBuildOrder.InExclusiveBranch(const ABuild, ARegister: TTSNode): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ARegister.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> N_ROUTINE) do
  begin
    if (LUp.NodeType = N_IF_ELSE) and TDiRun.Within(ABuild, LUp) then
    begin
      var LElse: Integer:= -1;
      for var I: Integer:= 0 to LUp.NamedChildCount - 1 do
        if LUp.NamedChild(I).NodeType = K_ELSE then LElse:= LUp.NamedChild(I).StartByte;
      if (LElse < 0) or ((ABuild.EndByte <= LElse) and (ARegister.StartByte >= LElse)) then Exit(True);
    end;
    LUp:= LUp.Parent;
  end;
end;

{ A registration that follows `R.Build` on the same receiver in the same routine. One finding per registration. }
procedure TDiBuildOrder.Check(ARegisters: TList<TTSNode>);
begin
  var LBuilds: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CollectBuilds(FRoot, LBuilds);
    if LBuilds.Count = 0 then Exit;
    for var LRegister: TTSNode in ARegisters do
    begin
      var LReceiver: string:= ReceiverOf(LRegister);
      if LReceiver = '' then Continue;
      var LRoutine: Integer:= RoutineStart(LRegister);
      for var LBuild: TTSNode in LBuilds do
        if (LBuild.StartByte < LRegister.StartByte) and (RoutineStart(LBuild) = LRoutine) and
          (LBuild.NamedChildCount > 0) and (Low(LBuild.NamedChild(0)) = LReceiver) and
          not InExclusiveBranch(LBuild, LRegister) then
        begin
          FOut.Add(CmpFinding(FFile, RULE_DI_REGISTER_AFTER_BUILD, SEV_WARNING, 'Registration on ' + LReceiver + ' after its Build in this routine -- ' +
            'the container is already built, so the registration is lost or raises; register before Build', LRegister, LRegister));
          Break;
        end;
    end;
  finally
    LBuilds.Free;
  end;
end;

function TDiRun.Run(const AWants: TDiAstWants): TArray<TLintFinding>;
var
  LRoutines, LTries, LTpls: TList<TTSNode>;
begin
  LRoutines:= TList<TTSNode>.Create;
  LTries:= TList<TTSNode>.Create;
  LTpls:= TList<TTSNode>.Create;
  try
    Collect(FRoot, LRoutines, LTries, LTpls);
    for var LTpl: TTSNode in LTpls do
    begin
      var LName: string:= TplName(LTpl);
      if (LName = RESOLVE_NAMES[0]) or (LName = RESOLVE_NAMES[1]) then FResolves.Add(LTpl)
      else if LName.StartsWith(REGISTER_PREFIX) then FRegisters.Add(LTpl);
    end;
    for var LRoutine: TTSNode in LRoutines do
      if RoutineName(LRoutine) = RESOLVE_NAMES[0] then FOwnResolve:= True;
    FindSwallowers(LRoutines, LTries);
    if AWants.ResolveInLoop then CheckResolveInLoop;
    if AWants.ServiceLocator then CheckServiceLocator;
    if AWants.RegistrationSwallowed then CheckSwallowed;
    if AWants.RegisterAfterBuild then TDiBuildOrder.Run(FFile, FSrc, FRoot, FRegisters, FOut);
  finally
    LTpls.Free;
    LTries.Free;
    LRoutines.Free;
  end;
  Result:= FOut.ToArray;
end;

class function TDiAstChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode;
  const AWants: TDiAstWants): TArray<TLintFinding>;
begin
  var LRun: TDiRun:= TDiRun.Create(AFile, ASrc, ARoot);
  try
    Result:= LRun.Run(AWants);
  finally
    LRun.Free;
  end;
end;

class procedure TV164DiAstRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DI_RESOLVE_IN_LOOP, DI_CATEGORY, SEV_HINT, 'Resolve<I> of the container runs on every iteration ' +
    'of a for / while / repeat loop: resolve once before the loop and reuse the instance'));
  ADecls.Add(V151Rule(RULE_DI_SERVICE_LOCATOR, DI_CATEGORY, SEV_HINT, 'Resolve<I> in a unit that holds no registration: ' +
    'the unit is not a composition root, so this is service-locator use; take the dependency by constructor. Not reported: a ' +
    'Resolve on a parameter of the routine (a factory handed the container), one assigned to a unit-level variable (the ' +
    'unit''s lazy global accessor), one in ServiceCreate / ServiceStart / ServiceExecute of a class(TService). OFF by default', False));
  ADecls.Add(V151Rule(RULE_DI_REGISTRATION_SWALLOWED, DI_CATEGORY, SEV_WARNING, 'A container registration inside a try..except ' +
    'that swallows (one finding per registration), or inside a closure given to a routine that swallows (SafeRegister: ONE finding on the helper, not per call site): duplicate or broken registrations are lost silently'));
  ADecls.Add(V151Rule(RULE_DI_REGISTER_AFTER_BUILD, DI_CATEGORY, SEV_WARNING, 'A Register...<T> call on a container after ' +
    'that container''s Build in the same routine (receiver text compared without case, source order; not across routines, ' +
    'not in different branches of one if..else): the container is already built, so the registration is lost or raises'));
end;

class function TV164DiAstRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LWants: TDiAstWants;
  LWants.ResolveInLoop:= ACtx.Wants(RULE_DI_RESOLVE_IN_LOOP);
  LWants.ServiceLocator:= (SameText(ACtx.NarrowRule, RULE_DI_SERVICE_LOCATOR) or ACtx.Cfg.IsEnabled(RULE_DI_SERVICE_LOCATOR)) and
    ACtx.Wants(RULE_DI_SERVICE_LOCATOR);
  LWants.RegistrationSwallowed:= ACtx.Wants(RULE_DI_REGISTRATION_SWALLOWED);
  LWants.RegisterAfterBuild:= ACtx.Wants(RULE_DI_REGISTER_AFTER_BUILD);
  if not (LWants.ResolveInLoop or LWants.ServiceLocator or LWants.RegistrationSwallowed or LWants.RegisterAfterBuild) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TDiAstChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, LWants);
end;

class function TV164DiAstRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@d2f1 -- REVIEWED 2026-12-02 v164 D2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164DiAstRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@5b65 -- REVIEWED 2026-12-02 v164 D2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164DiAstRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@0add -- REVIEWED 2026-12-02 v164 D2: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

end.
