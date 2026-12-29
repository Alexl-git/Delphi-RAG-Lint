unit DRagLint.V171.RuleRes;

{ Wave v171 lane RULERES -- two rules about a variable that is given a new object while it still holds the old one, and the
  provider entry points of the lane (the third rule, local-time-as-instant, is in DRagLint.V171.LocalTime). All need --db.

  field-object-overwritten (resource-lifetime, warning, CWE-401): `F := <new value>` on a class-typed field of the routine's own
    object while F still holds an object the class made and nobody freed. Two kinds of proof:
      - in one routine: the object stored earlier in the same routine reaches the assignment (DRagLint.V171.HeldFlow), straight,
        on one branch, or from the previous pass of a loop;
      - across routines, for a private field nothing else frees, clears or hands on: the class creates F when it is constructed
        and the routine replaces it, hands it to a var parameter whose routine (bound by the index) stores a new object without
        looking at the old one, or the creating routine runs at construction AND is called again from another method.
    The class must free F somewhere (that is what makes it the owner).
  guarded-variable-reassigned (resource-lifetime, warning, CWE-401): inside `try .. finally X.Free end` the local X is given
    another object while it holds the first one: the first object is never freed, or the block frees one it did not create.

  Silent in both: nil or freed before on every path, an interface / record / reference-counted / owned object, any earlier use of
  the variable other than as the receiver of a member access (a test, an argument, a copy), `X := X.Next`, a capture in an
  anonymous method or nested routine, `with`, goto / asm routines.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a field that holds an owned object is given another one.</summary>
  RULE_FIELD_OVERWRITTEN = 'field-object-overwritten';
  /// <summary>Rule id: the variable a try/finally frees is given another object inside the block.</summary>
  RULE_GUARDED_REASSIGNED = 'guarded-variable-reassigned';

type
  /// <summary>Checker entry points of v171 lane RULERES; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas), DRagLint.V311.OwnedProperty.TOwnedRun.IsReported (DRagLint.V311.OwnedProperty.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch, DRagLint.V311.OwnedProperty</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV171RuleResRules = class
  public
    /// <summary>Declares the three rule ids of the lane.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V171.RuleRes.TV171RuleResRules.CheckFile"/>
    /// <seealso cref="DRagLint.V171.RuleRes.TV171RuleResRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas with the rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store must be set (a run without --db reports nothing).</param>
    /// <returns>Findings; nil when none, when no rule of the lane is enabled, there is no index or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check; the lane has none.</summary>
    /// <param name="ACtx">The project.</param>
    /// <returns>Always nil.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.DelphiName,
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.Diagnostics.FlowChecks
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.InReach  // dl:unit DRagLint.Lint.InReach accepted -- IN_LIBRARY is the argument of its IsHiddenFrom
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  , DRagLint.V169.RcH2
  , DRagLint.V171.HeldFlow  // dl:ok uses-global-census@9ab7 -- REVIEWED 2026-12-20 v171 RULERES: shared constants of the rule units, no state
  , DRagLint.V171.LocalTime  // dl:ok uses-global-census@4ece -- REVIEWED 2026-12-20 v171 RULERES: shared constants of the rule units, no state
  ;

const
  CATEGORY = 'resource-lifetime';
  SEV_WARNING = 'warning';
  N_ASSIGN = 'assignment';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_INLINE_VAR = 'varAssignDef';
  N_INLINE_DEF = 'varDef';
  N_DECL_VAR = 'declVar';
  N_DECL_ARG = 'declArg';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_GENERIC_DOT = 'genericDot';
  N_TRY = 'try';
  N_IF = 'if';
  N_CALL = 'exprCall';
  N_STATEMENT = 'statement';
  N_STATEMENTS = 'statements';
  N_HANDLER = 'exceptionHandler';
  N_HANDLER_ELSE = 'exceptionElse';
  K_FINALLY = 'kFinally';
  K_EXCEPT = 'kExcept';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  N_MODULE_NAME = 'moduleName';
  K_VAR = 'kVar';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_BODY = 'body';
  F_CONDITION = 'condition';
  F_THEN = 'then';
  SELF_DOT = 'self.';
  NAME_NIL = 'nil';
  NAME_EXIT = 'exit';
  LOOP_NODES: array[0..3] of string = ('while', 'for', 'foreach', 'repeat');
  BRANCH_NODES: array[0..6] of string = ('if', 'ifElse', 'exprIf', 'case', 'caseCase', 'with', 'lambda');
  ROOT_CLASS = 'tobject';
  { an object of one of these has its own idea of who frees it: a reference count, its collection, caFree }
  SELF_MANAGED: array[0..2] of string = ('tinterfacedobject', 'tcollectionitem', 'tcustomform');
  { run once, right after the object exists: what they create is there before any other method runs }
  INIT_METHODS: array[0..3] of string = ('formcreate', 'datamodulecreate', 'framecreate', 'afterconstruction');
  VIS_PRIVATE = 'private';
  REF_CALL = 'call';
  CERTAIN = 'certain';
  ADVICE = '; free it first (FreeAndNil(%0:s)) or keep it';

type
  { One routine of the unit. }
  TResRoutine = class
  strict private
    FCfg: TCfg;
    FDeclared: TDictionary<string, Boolean>;
    FNames: TDictionary<string, Boolean>;
    FAssigns: TList<TTSNode>;
    FNode: TTSNode;
    FClassKey: string;
    FMethod: string;
    FShownName: string;
    FIsCtor: Boolean;
    FIsDtor: Boolean;
    procedure ReadHeader(const ASrc: TBytes);
    procedure GatherDeclared(const ANode: TTSNode; const ASrc: TBytes);
    procedure GatherAssigns(const ANode: TTSNode);
    procedure GatherNames(const ANode: TTSNode; const ASrc: TBytes);
  public
    constructor Create(const ANode: TTSNode; const ASrc: TBytes);
    destructor Destroy; override;
    { The graph, built on first use. }
    function Graph(const ASrc: TBytes): TCfg;
    function Body: TTSNode;
    { A constructor, or a method that runs once right after construction. }
    function RunsAtConstruction: Boolean;
    { One of the names appears in the body: a cheap answer before a walk with a flow subject. }
    function NamesAny(const ANames: TArray<string>): Boolean;
    { A parameter or local of that name hides the field. }
    function Declares(const AName: string): Boolean;
    property Node: TTSNode read FNode;
    property ClassKey: string read FClassKey;
    property Method: string read FMethod;
    property ShownName: string read FShownName;
    property IsCtor: Boolean read FIsCtor;
    property IsDtor: Boolean read FIsDtor;
    property Assigns: TList<TTSNode> read FAssigns;
  end;

  { One field of a class the unit declares. }
  TResField = record
    Display: string;
    OwnerName: string;
    TypeText: string;
    IsPrivate: Boolean;
    Aliases: TArray<string>;
  end;

  { What the flow says about one assignment. }
  TResVerdict = (rvSilent, rvAlways, rvLoop, rvBranch, rvEntry);

  TResScan = class  // dl:ok high-response@7896 -- REVIEWED 2026-12-20 v171 RULERES: one scan and its caches; the checks share the routine and field tables
  strict private
    FCtx: TV151FileCtx;
    FSrc: TBytes;
    FReader: TExprTypeReader;
    FLocals: TRcH2Locals;
    FRoutines: TObjectList<TResRoutine>;
    FFields: TDictionary<string, TResField>;
    FIsObject: TDictionary<string, Boolean>;
    { per field, what each routine of FRoutines does with it, in the same order }
    FTouches: TDictionary<string, TArray<THeldTouches>>;
    FUsedUnits: TDictionary<string, Boolean>;
    { start position of a call's name -> the routine the index binds it to with certainty; nil until first asked }
    FCallTargets: TDictionary<string, Int64>;
    FReplaces: TDictionary<string, Boolean>;
    FFindings: TList<TLintFinding>;
    procedure GatherRoutines(const ANode: TTSNode);
    procedure GatherUses(const ANode: TTSNode);
    procedure GatherFields(const ASymbols: TArray<TSymbol>; const ARoot: TTSNode);
    function IsObjectType(const AType: string): Boolean;
    function OnlyClassesNamed(const ALeaf: string; out AKnown: Boolean): Boolean;
    function IsUnindexedType(const AType: string): Boolean;
    function SeesUnitOf(const ASymbol: TSymbol): Boolean;
    function TargetOf(const ACall: TTSNode): Int64;
    function ReplacesArgument(ATarget: Int64; AIndex: Integer): Boolean;
    function ParamReplaced(const ASymbol: TSymbol; AIndex: Integer): Boolean;
    function TouchesOfField(const AKey: string): TArray<THeldTouches>;
    function IsOwnedNew(const ARhs: TTSNode): Boolean;
    function FieldKeyOf(ARoutine: TResRoutine; const ALhs: TTSNode): string;
    function CapturedIn(ARoutine: TResRoutine; const ANames: TArray<string>): Boolean;
    function ExitState(ARoutine: TResRoutine; const AFlow: THeldFlow): UInt64;
    class function StatesBefore(ARoutine: TResRoutine; const AFlow: THeldFlow; AStores: TList<TTSNode>; const ASrc: TBytes): TArray<UInt64>; static;
    function FieldAt(const AKey: string): TResField;
    function FieldSubject(const AKey: string): THeldSubject;
    function SubjectIn(const AKey: string; ARoutine: TResRoutine; ASites: TDictionary<UInt32, Integer>): THeldSubject;
    function ClassFrees(const AKey: string): Boolean;
    function ClassKeepsToItself(const AKey: string; AExcept: TResRoutine): Boolean;
    function MadeAtConstruction(const AKey: string; out AMaker: TResRoutine): Boolean;
    function OwnedAtExit(ARoutine: TResRoutine; const AKey: string): Boolean;
    function RunsTwice(ARoutine: TResRoutine; out AFirst, AAgain: TResRoutine): Boolean;
    function CallsMethod(ARoutine: TResRoutine; const AMethod: string): Boolean;
    procedure CheckField(ARoutine: TResRoutine; const AKey: string; AStores: TList<TTSNode>);
    procedure CheckEntryStore(ARoutine: TResRoutine; const AKey: string; const AStore: TTSNode; AIsNew: Boolean);
    procedure CheckVarArguments(ARoutine: TResRoutine; const ANode: TTSNode);
    procedure CheckTry(ARoutine: TResRoutine; const ATry: TTSNode);
    procedure CheckGuarded(ARoutine: TResRoutine; const ATry: TTSNode; const AName: string);
    procedure Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    procedure CheckFields;
    procedure CheckGuards;
    property Findings: TList<TLintFinding> read FFindings;
  end;

{ ---------- helpers ---------- }

function LineOf(const ANode: TTSNode): Integer;
begin
  Result:= Integer(ANode.StartPoint.Row) + 1;
end;

function IsLoop(const ANode: TTSNode): Boolean;
begin
  Result:= MatchStr(ANode.NodeType, LOOP_NODES);
end;

{ The keyword child of a try that starts its handler part; null when there is none. }
function TryPart(const ATry: TTSNode; const AKeyword: string): TTSNode;
begin
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
    if ATry.NamedChild(I).NodeType = AKeyword then Exit(ATry.NamedChild(I));
end;

{ Control reaches ANode whenever it reaches AWithin, exceptions and early exits aside: no branch, loop or handler between. }
function Unconditional(const ANode, AWithin: TTSNode): Boolean;
begin
  Result:= True;
  var LUp: TTSNode:= ANode.Parent;
  while not (LUp.IsNull or (LUp = AWithin) or (LUp.NodeType = N_ROUTINE)) do
  begin
    var LType: string:= LUp.NodeType;
    if MatchStr(LType, BRANCH_NODES) or IsLoop(LUp) or (LType = N_HANDLER) or (LType = N_HANDLER_ELSE) then Exit(False);
    if LType = N_TRY then
    begin
      var LExcept: TTSNode:= TryPart(LUp, K_EXCEPT);
      if (not LExcept.IsNull) and (ANode.StartByte > LExcept.StartByte) then Exit(False);
    end;
    LUp:= LUp.Parent;
  end;
end;

{ ANode runs again in the next pass of a loop inside AWithin, whatever the pass does: directly in the loop body, and not in a try
  that can swallow the constructor's own exception. }
function RepeatsInLoop(const ANode, AWithin: TTSNode): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ANode.Parent;
  while not (LUp.IsNull or (LUp = AWithin) or (LUp.NodeType = N_ROUTINE)) do
  begin
    if IsLoop(LUp) then Exit(Unconditional(ANode, LUp));
    if (LUp.NodeType = N_TRY) and not TryPart(LUp, K_EXCEPT).IsNull then Exit;
    LUp:= LUp.Parent;
  end;
end;

{ How many arguments a call or constructor expression is written with. }
function ArgCount(const ANode: TTSNode): Integer;
begin
  Result:= 0;
  if ANode.NodeType <> N_CALL then Exit;
  var LArgs: TTSNode:= ANode.ChildByField(F_ARGS);
  if not LArgs.IsNull then Result:= LArgs.NamedChildCount;
end;

{ An `Exit` written before ANode at or below ATop. }
function ExitBefore(const ATop, ANode: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  if ATop.IsNull or (ATop.StartByte >= ANode.StartByte) or (ATop.NodeType = N_LAMBDA) then Exit;
  if (ATop.NodeType = N_STATEMENT) and (StatementKeyword(ATop, ASrc) = NAME_EXIT) then Exit(True);
  for var I: Integer:= 0 to ATop.NamedChildCount - 1 do
    if ExitBefore(ATop.NamedChild(I), ANode, ASrc) then Exit(True);
end;

{ Reads a state against the shape of the code around the store. }
function Verdict(AState: UInt64; ASite: Integer; const AStore, AWithin: TTSNode): TResVerdict;
begin
  Result:= rvSilent;
  if (AState = 0) or (AState and (HELD_UNKNOWN or HELD_RELEASED) <> 0) then Exit;
  var LSites: UInt64:= AState and HELD_SITES;
  if LSites = AState then Exit(rvAlways);
  var LOwn: UInt64:= if ASite >= 0 then HeldSiteBit(ASite) else 0;
  if (LSites and not LOwn <> 0) and Unconditional(AStore, AWithin) then Exit(rvBranch);
  if (LSites and LOwn <> 0) and RepeatsInLoop(AStore, AWithin) then Exit(rvLoop);
  if AState = HELD_ENTRY then Result:= rvEntry;
end;

{ The line of a store whose object AState holds, another one than ASkip when there is one. }
function LineOfSite(AState: UInt64; AStores: TList<TTSNode>; ASkip: Integer): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to AStores.Count - 1 do
    if (I < HELD_MAX_SITES) and (AState and HeldSiteBit(I) <> 0) then
    begin
      Result:= LineOf(AStores[I]);
      if I <> ASkip then Exit;
    end;
end;

{ ---------- TResRoutine ---------- }

constructor TResRoutine.Create(const ANode: TTSNode; const ASrc: TBytes);
begin
  inherited Create;
  FDeclared:= TDictionary<string, Boolean>.Create;
  FNames:= TDictionary<string, Boolean>.Create;
  FAssigns:= TList<TTSNode>.Create;
  FNode:= ANode;
  ReadHeader(ASrc);
  GatherDeclared(ANode, ASrc);
  GatherAssigns(Body);
  GatherNames(Body, ASrc);
end;

destructor TResRoutine.Destroy;
begin
  FCfg.Free;
  FAssigns.Free;
  FNames.Free;
  FDeclared.Free;
  inherited Destroy;
end;

procedure TResRoutine.ReadHeader(const ASrc: TBytes);
const
  K_CONSTRUCTOR = 'kConstructor';
  K_DESTRUCTOR = 'kDestructor';
  K_CLASS = 'kClass';
begin
  var LHeader: TTSNode:= FNode.ChildByField(F_HEADER);
  if LHeader.IsNull then Exit;
  var LIsClassMethod: Boolean:= False;
  for var I: Integer:= 0 to LHeader.ChildCount - 1 do
  begin
    var LType: string:= LHeader.Child(I).NodeType;
    if LType = K_CONSTRUCTOR then FIsCtor:= True
    else if LType = K_DESTRUCTOR then FIsDtor:= True
    else if LType = K_CLASS then LIsClassMethod:= True;
  end;
  FIsCtor:= FIsCtor and not LIsClassMethod;
  var LName: TTSNode:= LHeader.ChildByField(F_NAME);
  if LName.IsNull or (LName.NodeType <> N_GENERIC_DOT) then Exit;
  FClassKey:= CmpLeaf(HeldText(ASrc, LName.ChildByField(F_LHS)));
  FMethod:= HeldText(ASrc, LName.ChildByField(F_RHS));
  FShownName:= CmpText(ASrc, LName.ChildByField(F_RHS));
end;

procedure TResRoutine.GatherDeclared(const ANode: TTSNode; const ASrc: TBytes);
begin
  if ANode.IsNull then Exit;
  var LType: string:= ANode.NodeType;
  if (LType = N_ROUTINE) and (ANode.StartByte <> FNode.StartByte) then Exit;
  var LIsDecl: Boolean:= (LType = N_DECL_VAR) or (LType = N_DECL_ARG) or (LType = N_INLINE_VAR) or (LType = N_INLINE_DEF);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    { a declaration names its variables first, `A, B: T`; the type is another kind of node }
    if LIsDecl and (ANode.NamedChild(I).NodeType = N_IDENT) then
      FDeclared.AddOrSetValue(HeldText(ASrc, ANode.NamedChild(I)), True)
    else GatherDeclared(ANode.NamedChild(I), ASrc);
end;

procedure TResRoutine.GatherAssigns(const ANode: TTSNode);
begin
  if ANode.IsNull or (ANode.NodeType = N_LAMBDA) or (ANode.NodeType = N_ROUTINE) then Exit;
  if ANode.NodeType = N_ASSIGN then FAssigns.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do GatherAssigns(ANode.NamedChild(I));
end;

procedure TResRoutine.GatherNames(const ANode: TTSNode; const ASrc: TBytes);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_IDENT then FNames.AddOrSetValue(HeldText(ASrc, ANode), True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do GatherNames(ANode.NamedChild(I), ASrc);
end;

function TResRoutine.NamesAny(const ANames: TArray<string>): Boolean;
begin
  Result:= False;
  for var LName: string in ANames do
    if FNames.ContainsKey(LName) then Exit(True);
end;

function TResRoutine.Graph(const ASrc: TBytes): TCfg;
begin
  if FCfg = nil then
  begin
    FCfg:= TCfgBuilder.Build(FNode, ASrc, True);
    if not FCfg.Skipped then FCfg.ComputePreds;
  end;
  Result:= FCfg;
end;

function TResRoutine.Body: TTSNode;
begin
  Result:= FNode.ChildByField(F_BODY);
end;

function TResRoutine.RunsAtConstruction: Boolean;
begin
  Result:= FIsCtor or MatchStr(FMethod, INIT_METHODS);
end;

function TResRoutine.Declares(const AName: string): Boolean;
begin
  Result:= FDeclared.ContainsKey(AName);
end;

{ ---------- TResScan ---------- }

constructor TResScan.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= ASrc;
  FFindings:= TList<TLintFinding>.Create;
  FRoutines:= TObjectList<TResRoutine>.Create(True);
  FFields:= TDictionary<string, TResField>.Create;
  FIsObject:= TDictionary<string, Boolean>.Create;
  FTouches:= TDictionary<string, TArray<THeldTouches>>.Create;
  FUsedUnits:= TDictionary<string, Boolean>.Create;
  FReplaces:= TDictionary<string, Boolean>.Create;
  FReader:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, ASrc);
  var LSymbols: TArray<TSymbol>:= ACtx.Store.FindSymbolsByFile(ACtx.Path);
  FLocals:= TRcH2Locals.Create(LSymbols);
  GatherUses(ARoot);
  GatherRoutines(ARoot);
  GatherFields(LSymbols, ARoot);
end;

destructor TResScan.Destroy;
begin
  FLocals.Free;
  FReader.Free;
  FReplaces.Free;
  FCallTargets.Free;
  FUsedUnits.Free;
  FTouches.Free;
  FIsObject.Free;
  FFields.Free;
  FRoutines.Free;
  FFindings.Free;
  inherited Destroy;
end;

procedure TResScan.GatherRoutines(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_ROUTINE then FRoutines.Add(TResRoutine.Create(ANode, FSrc));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do GatherRoutines(ANode.NamedChild(I));
end;

{ The units the source names in its uses clauses, lower case. }
procedure TResScan.GatherUses(const ANode: TTSNode);
begin
  if ANode.IsNull or (ANode.NodeType = N_ROUTINE) then Exit;
  if ANode.NodeType = N_MODULE_NAME then FUsedUnits.AddOrSetValue(HeldText(FSrc, ANode), True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do GatherUses(ANode.NamedChild(I));
end;

procedure TResScan.GatherFields(const ASymbols: TArray<TSymbol>; const ARoot: TTSNode);
begin
  var LClassOf: TDictionary<Int64, string>:= TDictionary<Int64, string>.Create;
  var LCount: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LClasses: TObjectDictionary<string, TCmpClass>:= TObjectDictionary<string, TCmpClass>.Create([doOwnsValues]);
  try
    CmpCollectClasses(FSrc, ARoot, LClasses);
    for var S: TSymbol in ASymbols do
      if S.Kind = skClass then
      begin
        var LLeaf: string:= CmpLeaf(LowerCase(S.Name));
        LClassOf.AddOrSetValue(S.Id, S.Name);
        var LSeen: Integer;
        if not LCount.TryGetValue(LLeaf, LSeen) then LSeen:= 0;
        LCount.AddOrSetValue(LLeaf, LSeen + 1);
      end;
    for var S: TSymbol in ASymbols do
    begin
      var LOwnerName: string;
      if (S.Kind <> skField) or not LClassOf.TryGetValue(S.ParentId, LOwnerName) then Continue;
      var LLeaf: string:= CmpLeaf(LowerCase(LOwnerName));
      if LCount[LLeaf] <> 1 then Continue;
      var LName: string:= LowerCase(S.Name);
      var LField: TResField:= Default(TResField);
      LField.Display:= S.Name;
      LField.OwnerName:= LOwnerName;
      LField.TypeText:= S.Signature;
      LField.IsPrivate:= ContainsText(S.Modifiers, VIS_PRIVATE);
      var LClass: TCmpClass;
      if LClasses.TryGetValue(LLeaf, LClass) then
        for var LProp: TCmpProp in LClass.Props do
        begin
          if LProp.Getter = LName then LField.Aliases:= LField.Aliases + [LProp.Name];
          { written from outside through the property: somebody else's object may be in it }
          if LProp.Setter = LName then LField.IsPrivate:= False;
        end;
      FFields.AddOrSetValue(LLeaf + '.' + LName, LField);
    end;
  finally
    LClasses.Free;
    LCount.Free;
    LClassOf.Free;
  end;
end;

{ The unit declares the symbol or uses the unit that does in its interface (Graphics finds Vcl.Graphics). }
function TResScan.SeesUnitOf(const ASymbol: TSymbol): Boolean;
begin
  if ASymbol.QualifiedName = '' then Exit(False);
  var LUnit: string:= LowerCase(ChangeFileExt(ExtractFileName(FCtx.Path), ''));
  if StartsText(LUnit + '.', ASymbol.QualifiedName) then Exit(True);
  if IsHiddenFrom(ASymbol, IN_LIBRARY) then Exit(False);
  LUnit:= LowerCase(ASymbol.QualifiedName).Substring(0, ASymbol.QualifiedName.Length - ASymbol.Name.Length - 1);
  Result:= FUsedUnits.ContainsKey(LUnit) or FUsedUnits.ContainsKey(Copy(LUnit, Pos('.', LUnit) + 1, MaxInt));
end;

{ Every type declared under this name is a class: the project's own declarations when it has some, else the library's. Of several
  declarations the ones in units this source uses count. Answers the names whose ancestry the index cannot settle because several
  units declare them (TMemoryStream, TPicture). }
function TResScan.OnlyClassesNamed(const ALeaf: string; out AKnown: Boolean): Boolean;

  function Ask(const AStore: ISymbolStore): Boolean;
  begin
    var LAll: Boolean:= True;
    var LSeen: Boolean:= False;
    var LVisible: Boolean:= True;
    for var S: TSymbol in AStore.FindSymbolsByNameAnyCase(ALeaf) do
      if S.Kind in [skClass, skInterface, skRecord, skTypeAlias, skEnum] then
      begin
        AKnown:= True;
        if S.Kind <> skClass then LAll:= False;
        if not SeesUnitOf(S) then Continue;
        LSeen:= True;
        if S.Kind <> skClass then LVisible:= False;
      end;
    Result:= if LSeen then LVisible else LAll;
  end;

begin
  AKnown:= False;
  Result:= Ask(FCtx.Store);
  if (not AKnown) and (FCtx.LibStore <> nil) then Result:= Ask(FCtx.LibStore);
  Result:= Result and AKnown;
end;

{ A plain type name no index declares (a vendor unit outside the index). }
function TResScan.IsUnindexedType(const AType: string): Boolean;
begin
  var LText: string:= LowerCase(AType.Replace(' ', '').Replace(';', '').Replace(':', ''));
  if IsObjectType(LText) or not HasNameForm(LText) then Exit(False);
  var LKnown: Boolean;
  OnlyClassesNamed(LText, LKnown);
  Result:= (not LKnown) and (FReader.Descends(LText, ROOT_CLASS) = tdUnknown) and (Length(LText) > 1) and (LText[1] = 't');
end;

{ A declared type whose values are plain, manually freed objects. }
function TResScan.IsObjectType(const AType: string): Boolean;
begin
  var LText: string:= LowerCase(AType.Replace(' ', '').Replace(';', ''));
  if LText.StartsWith(':') then Delete(LText, 1, 1);
  if LText.Contains('<') then LText:= Copy(LText, 1, Pos('<', LText) - 1);
  var LLeaf: string:= Copy(LText, LastDelimiter('.', LText) + 1, MaxInt);
  if LLeaf = '' then Exit(False);
  if FIsObject.TryGetValue(LLeaf, Result) then Exit;
  var LKnown: Boolean;
  Result:= (LLeaf = ROOT_CLASS) or (FReader.Descends(LLeaf, ROOT_CLASS) = tdYes) or OnlyClassesNamed(LLeaf, LKnown);
  if Result then
    for var LBase: string in SELF_MANAGED do
      if (LLeaf = LBase) or (FReader.Descends(LLeaf, LBase) = tdYes) then Result:= False;
  FIsObject.Add(LLeaf, Result);
end;

{ `TFoo.Create(..)` of a plain object nothing else will free. }
function TResScan.IsOwnedNew(const ARhs: TTSNode): Boolean;
begin
  Result:= False;
  if ARhs.IsNull or not ExprIsConstructor(ARhs, FSrc) then Exit;
  var LType: TTSNode:= if ARhs.NodeType = N_CALL then ARhs.ChildByField(F_ENTITY) else ARhs;
  if LType.IsNull or (LType.NodeType <> N_DOT) then Exit;
  var LClass: string:= HeldText(FSrc, LType.ChildByField(F_LHS));
  { a type no index knows: without an argument it has no owner to be given, and it is no record, whose constructors need one }
  if IsUnindexedType(LClass) then Exit(ArgCount(ARhs) = 0);
  Result:= IsObjectType(LClass) and
    not ConstructedObjectHasOtherOwner(ARhs, FSrc, FCtx.Store, FCtx.LibStore, FCtx.FileId);
end;

{ 'tfoo.ffield' when the left side is a class-typed field of the routine's own object; '' otherwise. }
function TResScan.FieldKeyOf(ARoutine: TResRoutine; const ALhs: TTSNode): string;
begin
  Result:= '';
  if ARoutine.ClassKey = '' then Exit;
  var LText: string:= HeldText(FSrc, ALhs);
  if LText.StartsWith(SELF_DOT) then Delete(LText, 1, Length(SELF_DOT))
  else if ARoutine.Declares(LText) then Exit;
  var LKey: string:= ARoutine.ClassKey + '.' + LText;
  var LField: TResField;
  { the type question costs index queries: asked only for a field somebody stores into }
  if FFields.TryGetValue(LKey, LField) and (IsObjectType(LField.TypeText) or IsUnindexedType(LField.TypeText)) then Result:= LKey;
end;

{ One of the names appears in an anonymous method or a nested routine of ARoutine. }
function TResScan.CapturedIn(ARoutine: TResRoutine; const ANames: TArray<string>): Boolean;

  function Seek(const N: TTSNode; AInside: Boolean): Boolean;
  begin
    Result:= False;
    if N.IsNull then Exit;
    var LInside: Boolean:= AInside or (N.NodeType = N_LAMBDA) or
      ((N.NodeType = N_ROUTINE) and (N.StartByte <> ARoutine.Node.StartByte));
    if LInside and (N.NodeType = N_IDENT) then Exit(MatchStr(HeldText(FSrc, N), ANames));
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Seek(N.NamedChild(I), LInside) then Exit(True);
  end;

begin
  Result:= Seek(ARoutine.Node, False);
end;

{ What the variable holds when the routine returns normally; 0 = no answer. }
function TResScan.ExitState(ARoutine: TResRoutine; const AFlow: THeldFlow): UInt64;
begin
  Result:= 0;
  var LFlow: IDataFlowAnalysis<UInt64>:= AFlow;
  var LCfg: TCfg:= ARoutine.Graph(FSrc);
  var LIn, LOut: TArray<UInt64>;
  if LCfg.Skipped or not TDataFlowSolver<UInt64>.Solve(LCfg, LFlow, LIn, LOut) then Exit;
  for var LPred: Integer in LCfg.Blocks[LCfg.ExitIdx].Pred do
    if not LCfg.Blocks[LPred].NoReturn then Result:= Result or LOut[LPred];
end;

{ What the variable holds right before each store, the union over every copy of the store in the graph (a finally is copied per
  way out); 0 = no answer. }
class function TResScan.StatesBefore(ARoutine: TResRoutine; const AFlow: THeldFlow; AStores: TList<TTSNode>; const ASrc: TBytes): TArray<UInt64>;
begin
  SetLength(Result, AStores.Count);
  var LFlow: IDataFlowAnalysis<UInt64>:= AFlow;
  var LCfg: TCfg:= ARoutine.Graph(ASrc);
  var LIn, LOut: TArray<UInt64>;
  if LCfg.Skipped or not TDataFlowSolver<UInt64>.Solve(LCfg, LFlow, LIn, LOut) then Exit;
  for var LBlock: TCfgBlock in LCfg.Blocks do
  begin
    var LState: UInt64:= AFlow.EnterBlock(LBlock, LIn[LBlock.Index]);
    for var LItem: TCfgItem in LBlock.Items do
    begin
      var LCore: TTSNode:= HeldCore(LItem.Node);
      for var I: Integer:= 0 to AStores.Count - 1 do
        { a store is an item of its own; a call is somewhere inside one }
        if (AStores[I].StartByte >= LCore.StartByte) and (AStores[I].EndByte <= LCore.EndByte) then Result[I]:= Result[I] or (if LItem.Opaque then HELD_UNKNOWN else LState);
      LState:= AFlow.Step(LItem, LState);
    end;
  end;
end;

procedure TResScan.Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
begin
  FFindings.Add(CmpFinding(FCtx.Path, ARule, SEV_WARNING, AMessage, ANode, ANode));
end;

{ ---------- field-object-overwritten ---------- }

{ The field of a key FieldKeyOf answered; an empty one for any other key. }
function TResScan.FieldAt(const AKey: string): TResField;
begin
  if not FFields.TryGetValue(AKey, Result) then Result:= Default(TResField);
end;

{ The field as a flow subject, with no sites. }
function TResScan.FieldSubject(const AKey: string): THeldSubject;
begin
  var LField: TResField:= FieldAt(AKey);
  Result:= Default(THeldSubject);
  Result.Name:= LowerCase(LField.Display);
  Result.Aliases:= LField.Aliases;
  Result.IsField:= True;
end;

{ The field as one routine sees it: when another method frees, clears or hands it on, any call to a method of the class may do so. }
function TResScan.SubjectIn(const AKey: string; ARoutine: TResRoutine; ASites: TDictionary<UInt32, Integer>): THeldSubject;
begin
  Result:= FieldSubject(AKey);
  Result.Sites:= ASites;
  if ClassKeepsToItself(AKey, ARoutine) then Exit;
  for var LOther: TResRoutine in FRoutines do
    if (LOther.ClassKey = ARoutine.ClassKey) and not MatchStr(LOther.Method, Result.KillCalls) then
      Result.KillCalls:= Result.KillCalls + [LOther.Method];
end;

function TResScan.TouchesOfField(const AKey: string): TArray<THeldTouches>;
begin
  if FTouches.TryGetValue(AKey, Result) then Exit;
  var LSubject: THeldSubject:= FieldSubject(AKey);
  var LFlow: THeldFlow:= THeldFlow.Create(FSrc, LSubject, HELD_ENTRY);
  var LKeep: IDataFlowAnalysis<UInt64>:= LFlow;  // dl:ok write-only-local@6bb9 -- REVIEWED 2026-12-20 v171 RULERES: the interface reference keeps the flow object alive while it is used as a class
  SetLength(Result, FRoutines.Count);
  for var I: Integer:= 0 to FRoutines.Count - 1 do
    if FRoutines[I].NamesAny([LSubject.Name] + LSubject.Aliases) then Result[I]:= LFlow.TouchesOf(FRoutines[I].Body);
  FTouches.Add(AKey, Result);
end;

{ Some method of the class releases the field: the class owns what it holds. }
function TResScan.ClassFrees(const AKey: string): Boolean;
begin
  Result:= False;
  var LTouches: TArray<THeldTouches>:= TouchesOfField(AKey);
  for var I: Integer:= 0 to FRoutines.Count - 1 do
    if AKey.StartsWith(FRoutines[I].ClassKey + '.') and (htRelease in LTouches[I]) then Exit(True);
end;

{ No routine of the class but the destructor and AExcept releases or clears the field, and no other code of the unit names it.
  Passing the object to a call or copying the reference does not count: the class frees it, so it stays the owner. }
function TResScan.ClassKeepsToItself(const AKey: string; AExcept: TResRoutine): Boolean;
begin
  Result:= True;
  var LName: string:= LowerCase(FieldAt(AKey).Display);
  var LTouched: TArray<THeldTouches>:= TouchesOfField(AKey);
  for var I: Integer:= 0 to FRoutines.Count - 1 do
  begin
    var LRoutine: TResRoutine:= FRoutines[I];
    var LOwn: Boolean:= AKey.StartsWith(LRoutine.ClassKey + '.');
    if (LRoutine = AExcept) or (LRoutine.IsDtor and LOwn) then Continue;
    var LTouches: THeldTouches:= LTouched[I];
    if LOwn then LTouches:= LTouches - [htStore, htEscape]
    { another class, or a plain routine: a local of the same name is not the field }
    else if LRoutine.Declares(LName) then Continue;
    if LTouches <> [] then Exit(False);
  end;
end;

{ The routine leaves an object of its own making in the field on every normal exit. }
function TResScan.OwnedAtExit(ARoutine: TResRoutine; const AKey: string): Boolean;
begin
  Result:= False;
  var LSites: TDictionary<UInt32, Integer>:= TDictionary<UInt32, Integer>.Create;
  try
    for var LAssign: TTSNode in ARoutine.Assigns do
      if (LSites.Count < HELD_MAX_SITES) and (FieldKeyOf(ARoutine, LAssign.ChildByField(F_LHS)) = AKey) and
        IsOwnedNew(LAssign.ChildByField(F_RHS)) then
        LSites.Add(LAssign.StartByte, Integer(LSites.Count));  // dl:ok nativeint-truncation@8ae7 -- the count or index of a list in memory, far below 2^31
    if LSites.Count = 0 then Exit;
    var LState: UInt64:= ExitState(ARoutine, THeldFlow.Create(FSrc, SubjectIn(AKey, ARoutine, LSites), HELD_ENTRY));
    Result:= (LState <> 0) and (LState and HELD_SITES = LState);
  finally
    LSites.Free;
  end;
end;

{ Every constructor of the class, or the OnCreate handler / AfterConstruction, leaves a fresh object in the field. }
function TResScan.MadeAtConstruction(const AKey: string; out AMaker: TResRoutine): Boolean;
begin
  AMaker:= nil;
  var LAllCtors: Boolean:= True;
  for var LRoutine: TResRoutine in FRoutines do
  begin
    if not (AKey.StartsWith(LRoutine.ClassKey + '.') and LRoutine.RunsAtConstruction) then Continue;
    var LOwned: Boolean:= OwnedAtExit(LRoutine, AKey);
    if LOwned then AMaker:= LRoutine;
    if LOwned and not LRoutine.IsCtor then Exit(True);
    if LRoutine.IsCtor and not LOwned then LAllCtors:= False;
  end;
  Result:= LAllCtors and (AMaker <> nil);
end;

{ ARoutine calls the method of its own object by its bare name or as Self.Name. }
function TResScan.CallsMethod(ARoutine: TResRoutine; const AMethod: string): Boolean;

  function Seek(const N: TTSNode): Boolean;
  begin
    Result:= False;
    if N.IsNull or (N.NodeType = N_LAMBDA) or (N.NodeType = N_ROUTINE) then Exit;
    if N.NodeType = N_DOT then
    begin
      if HeldText(FSrc, N) = SELF_DOT + AMethod then Exit(True);
      Exit(Seek(N.ChildByField(F_LHS)));
    end;
    if N.NodeType = N_IDENT then Exit(HeldText(FSrc, N) = AMethod);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if Seek(N.NamedChild(I)) then Exit(True);
  end;

begin
  Result:= (not ARoutine.Declares(AMethod)) and Seek(ARoutine.Body);
end;

{ The method runs while the object is constructed and is called again from another method. }
function TResScan.RunsTwice(ARoutine: TResRoutine; out AFirst, AAgain: TResRoutine): Boolean;
begin
  AFirst:= nil;
  AAgain:= nil;
  for var LOther: TResRoutine in FRoutines do
  begin
    if (LOther = ARoutine) or (LOther.ClassKey <> ARoutine.ClassKey) then Continue;
    if LOther.Method = ARoutine.Method then Exit(False);  { an overload: the call may mean the other one }
    if LOther.IsDtor or not CallsMethod(LOther, ARoutine.Method) then Continue;
    if LOther.RunsAtConstruction then AFirst:= LOther else AAgain:= LOther;
  end;
  Result:= (AFirst <> nil) and (AAgain <> nil);
end;

{ The store is the routine's first touch of the field: what it held before comes from other routines. }
procedure TResScan.CheckEntryStore(ARoutine: TResRoutine; const AKey: string; const AStore: TTSNode; AIsNew: Boolean);
begin
  var LField: TResField:= FieldAt(AKey);
  if not LField.IsPrivate or ARoutine.RunsAtConstruction or ARoutine.IsDtor or not ClassKeepsToItself(AKey, ARoutine) then Exit;
  var LMaker, LAgain: TResRoutine;
  if MadeAtConstruction(AKey, LMaker) then
    Emit(RULE_FIELD_OVERWRITTEN, AStore, Format('Field %0:s already holds the object %1:s.%2:s created (line %3:d) and nothing ' +
      'frees it before this assignment: the old object is lost (CWE-401)' + ADVICE,
      [LField.Display, LField.OwnerName, LMaker.ShownName, LineOf(LMaker.Node)]))
  else if AIsNew and Unconditional(AStore, ARoutine.Body) and not ExitBefore(ARoutine.Body, AStore, FSrc) and
    RunsTwice(ARoutine, LMaker, LAgain) then
    Emit(RULE_FIELD_OVERWRITTEN, AStore, Format('Field %0:s is created here each time this method runs, and it runs at ' +
      'construction (%1:s) and again from %2:s (line %3:d): the object of the first run is never freed (CWE-401)' + ADVICE,
      [LField.Display, LMaker.ShownName, LAgain.ShownName, LineOf(LAgain.Node)]));
end;

procedure TResScan.CheckField(ARoutine: TResRoutine; const AKey: string; AStores: TList<TTSNode>);
begin
  var LField: TResField:= FieldAt(AKey);
  if CapturedIn(ARoutine, [LowerCase(LField.Display)] + LField.Aliases) or not ClassFrees(AKey) then Exit;
  var LSites: TDictionary<UInt32, Integer>:= TDictionary<UInt32, Integer>.Create;
  try
    for var I: Integer:= 0 to AStores.Count - 1 do
      if (I < HELD_MAX_SITES) and IsOwnedNew(AStores[I].ChildByField(F_RHS)) then LSites.Add(AStores[I].StartByte, I);
    var LFlow: THeldFlow:= THeldFlow.Create(FSrc, SubjectIn(AKey, ARoutine, LSites), HELD_ENTRY);
    var LKeep: IDataFlowAnalysis<UInt64>:= LFlow;  // dl:ok write-only-local@6bb9 -- REVIEWED 2026-12-20 v171 RULERES: the interface reference keeps the flow object alive while it is used as a class
    var LStates: TArray<UInt64>:= StatesBefore(ARoutine, LFlow, AStores, FSrc);
    for var I: Integer:= 0 to AStores.Count - 1 do
    begin
      var LStore: TTSNode:= AStores[I];
      if (HeldText(FSrc, LStore.ChildByField(F_RHS)) = NAME_NIL) or not LFlow.StoresFresh(LStore) then Continue;
      var LState: UInt64:= LStates[I];
      var LIsNew: Boolean:= LSites.ContainsKey(LStore.StartByte);
      case Verdict(LState, if LIsNew then I else -1, LStore, ARoutine.Body) of
        rvAlways:
          Emit(RULE_FIELD_OVERWRITTEN, LStore, Format('Field %0:s still holds the object created at line %1:d when it is given a new ' +
            'one here: the old object is never freed (CWE-401)' + ADVICE, [LField.Display, LineOfSite(LState, AStores, I)]));
        rvBranch:
          Emit(RULE_FIELD_OVERWRITTEN, LStore, Format('Field %0:s can still hold the object created at line %1:d when it is given a ' +
            'new one here: on that path the old object is never freed (CWE-401)' + ADVICE, [LField.Display, LineOfSite(LState, AStores, I)]));
        rvLoop:
          Emit(RULE_FIELD_OVERWRITTEN, LStore, Format('Field %0:s is given a new object in every pass of the loop and the one from ' +
            'the pass before is never freed (CWE-401)' + ADVICE, [LField.Display]));
        rvEntry: CheckEntryStore(ARoutine, AKey, LStore, LIsNew);
      end;
    end;
  finally
    LSites.Free;
  end;
end;

{ The routine the index binds a call to with certainty; 0 when it does not. }
function TResScan.TargetOf(const ACall: TTSNode): Int64;

  function KeyOf(ALine, ACol: Integer): string;
  begin
    Result:= ALine.ToString + ':' + ACol.ToString;
  end;

begin
  if FCallTargets = nil then
  begin
    FCallTargets:= TDictionary<string, Int64>.Create;
    var LEdges: TDictionary<Int64, Int64>:= TDictionary<Int64, Int64>.Create;
    var LRead: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var LRef: TReference in FCtx.Store.GetReferencesFromFile(FCtx.FileId) do
      begin
        if (LRef.Kind <> REF_CALL) or (LRef.EnclosingSymbolId = 0) then Continue;
        if not LRead.ContainsKey(LRef.EnclosingSymbolId) then
        begin
          LRead.Add(LRef.EnclosingSymbolId, True);
          for var LEdge: TCallEdge in FCtx.Store.GetCallEdgesFromSymbol(LRef.EnclosingSymbolId) do
            if LEdge.Confidence = CERTAIN then LEdges.AddOrSetValue(LEdge.RefId, LEdge.TargetSymbolId);
        end;
        var LTarget: Int64;
        if LEdges.TryGetValue(LRef.Id, LTarget) then FCallTargets.AddOrSetValue(KeyOf(LRef.StartLine, LRef.StartCol), LTarget);
      end;
    finally
      LRead.Free;
      LEdges.Free;
    end;
  end;
  var LName: TTSNode:= ACall.ChildByField(F_ENTITY);
  if (not LName.IsNull) and (LName.NodeType = N_DOT) then LName:= LName.ChildByField(F_RHS);
  if LName.IsNull or not FCallTargets.TryGetValue(KeyOf(LineOf(LName), TAstParseCache.CharCol(FCtx.Path, LName.StartPoint)), Result) then
    Result:= 0;
end;

{ The parameter is a var parameter that the routine's body, on every path, gives a new object without first freeing, testing or
  passing on what it held. }
function TResScan.ParamReplaced(const ASymbol: TSymbol; AIndex: Integer): Boolean;
var
  LFile: TParsedFile;

  function FindBody(const N: TTSNode; out ARoutine: TTSNode): Boolean;
  begin
    ARoutine:= Default(TTSNode);
    Result:= False;
    if N.IsNull then Exit;
    if (N.NodeType = N_ROUTINE) and (LineOf(N) = ASymbol.ImplStartLine) then
    begin
      ARoutine:= N;
      Exit(True);
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
      if FindBody(N.NamedChild(I), ARoutine) then Exit(True);
  end;

  { the name of parameter AIndex when it is a var parameter }
  function VarParam(const ARoutine: TTSNode): string;
  begin
    Result:= '';
    var LArgs: TTSNode:= ARoutine.ChildByField(F_HEADER).ChildByField(F_ARGS);
    if LArgs.IsNull then Exit;
    var LSeen: Integer:= 0;
    for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    begin
      if LArgs.NamedChild(I).NodeType <> N_DECL_ARG then Continue;
      var LIsVar: Boolean:= not TryPart(LArgs.NamedChild(I), K_VAR).IsNull;
      for var J: Integer:= 0 to LArgs.NamedChild(I).NamedChildCount - 1 do
      begin
        if LArgs.NamedChild(I).NamedChild(J).NodeType <> N_IDENT then Continue;
        if LSeen = AIndex then Exit(if LIsVar then HeldText(LFile.Src, LArgs.NamedChild(I).NamedChild(J)) else '');
        Inc(LSeen);
      end;
    end;
  end;

begin
  Result:= False;
  LFile:= TAstParseCache.Get(FCtx.Store.GetFilePath(ASymbol.FileId));
  var LNode: TTSNode;
  if (LFile.Tree = nil) or (ASymbol.ImplStartLine <= 0) or not FindBody(LFile.Tree.RootNode, LNode) then Exit;
  var LSubject: THeldSubject:= Default(THeldSubject);
  LSubject.Name:= VarParam(LNode);
  if LSubject.Name = '' then Exit;
  var LRoutine: TResRoutine:= TResRoutine.Create(LNode, LFile.Src);
  var LStores: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    var LFlow: THeldFlow:= THeldFlow.Create(LFile.Src, LSubject, HELD_ENTRY);
    var LKeep: IDataFlowAnalysis<UInt64>:= LFlow;  // dl:ok write-only-local@6bb9 -- REVIEWED 2026-12-20 v171 RULERES: the interface reference keeps the flow object alive while it is used as a class
    for var LAssign: TTSNode in LRoutine.Assigns do
      if LFlow.StoresFresh(LAssign) and ExprIsConstructor(LAssign.ChildByField(F_RHS), LFile.Src) and
        Unconditional(LAssign, LRoutine.Body) and not ExitBefore(LRoutine.Body, LAssign, LFile.Src) then LStores.Add(LAssign);
    if LStores.Count = 0 then Exit;
    Result:= StatesBefore(LRoutine, LFlow, LStores, LFile.Src)[0] = HELD_ENTRY;
  finally
    LStores.Free;
    LRoutine.Free;
  end;
end;

function TResScan.ReplacesArgument(ATarget: Int64; AIndex: Integer): Boolean;
begin
  var LKey: string:= ATarget.ToString + ':' + AIndex.ToString;
  if FReplaces.TryGetValue(LKey, Result) then Exit;
  Result:= ParamReplaced(FCtx.Store.GetSymbolById(ATarget), AIndex);
  FReplaces.Add(LKey, Result);
end;

{ `Reader.Read(FList)` where Read has a var parameter and puts a new object in it. }
procedure TResScan.CheckVarArguments(ARoutine: TResRoutine; const ANode: TTSNode);
begin
  if ANode.IsNull or (ANode.NodeType = N_LAMBDA) or (ANode.NodeType = N_ROUTINE) then Exit;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CheckVarArguments(ARoutine, ANode.NamedChild(I));
  if (ArgCount(ANode) = 0) or ARoutine.RunsAtConstruction or ARoutine.IsDtor then Exit;
  var LArgs: TTSNode:= ANode.ChildByField(F_ARGS);
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
  begin
    var LKey: string:= FieldKeyOf(ARoutine, LArgs.NamedChild(I));
    if LKey = '' then Continue;
    var LField: TResField:= FieldAt(LKey);
    var LMaker: TResRoutine;
    if not LField.IsPrivate or CapturedIn(ARoutine, [LowerCase(LField.Display)] + LField.Aliases) or not ClassFrees(LKey) or
      not ClassKeepsToItself(LKey, ARoutine) or not MadeAtConstruction(LKey, LMaker) then Continue;
    var LTarget: Int64:= TargetOf(ANode);
    if (LTarget = 0) or not ReplacesArgument(LTarget, I) then Continue;
    var LFlow: THeldFlow:= THeldFlow.Create(FSrc, SubjectIn(LKey, ARoutine, nil), HELD_ENTRY);
    var LKeep: IDataFlowAnalysis<UInt64>:= LFlow;  // dl:ok write-only-local@6bb9 -- REVIEWED 2026-12-20 v171 RULERES: the interface reference keeps the flow object alive while it is used as a class
    var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      LCalls.Add(ANode);
      if StatesBefore(ARoutine, LFlow, LCalls, FSrc)[0] = HELD_ENTRY then
        Emit(RULE_FIELD_OVERWRITTEN, LArgs.NamedChild(I), Format('%0:s puts a new object in field %1:s, which already holds the one ' +
          '%2:s.%3:s created (line %4:d): the old object is lost (CWE-401); free it first, or read into a local variable and copy',
          [CmpText(FSrc, ANode.ChildByField(F_ENTITY)), LField.Display, LField.OwnerName, LMaker.ShownName, LineOf(LMaker.Node)]));
    finally
      LCalls.Free;
    end;
  end;
end;

procedure TResScan.CheckFields;
begin
  for var LRoutine: TResRoutine in FRoutines do
  begin
    var LStores: TObjectDictionary<string, TList<TTSNode>>:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
    var LOrder: TList<string>:= TList<string>.Create;
    try
      for var LAssign: TTSNode in LRoutine.Assigns do
      begin
        var LKey: string:= FieldKeyOf(LRoutine, LAssign.ChildByField(F_LHS));
        if LKey = '' then Continue;
        var LList: TList<TTSNode>;
        if not LStores.TryGetValue(LKey, LList) then
        begin
          LList:= TList<TTSNode>.Create;
          LStores.Add(LKey, LList);
          LOrder.Add(LKey);
        end;
        LList.Add(LAssign);
      end;
      for var LKey: string in LOrder do CheckField(LRoutine, LKey, LStores[LKey]);
      CheckVarArguments(LRoutine, LRoutine.Body);
    finally
      LOrder.Free;
      LStores.Free;
    end;
  end;
end;

{ ---------- guarded-variable-reassigned ---------- }

procedure TResScan.CheckGuarded(ARoutine: TResRoutine; const ATry: TTSNode; const AName: string);
begin
  if not IsObjectType(FLocals.LocalTypeAt(AName, LineOf(ATry))) or CapturedIn(ARoutine, [AName]) then Exit;
  var LFinally: TTSNode:= TryPart(ATry, K_FINALLY);
  var LStores: TList<TTSNode>:= TList<TTSNode>.Create;
  var LSubject: THeldSubject:= Default(THeldSubject);
  LSubject.Name:= AName;
  LSubject.Sites:= TDictionary<UInt32, Integer>.Create;
  try
    var LProbe: THeldFlow:= THeldFlow.Create(FSrc, LSubject, HELD_NIL);
    var LKeep: IDataFlowAnalysis<UInt64>:= LProbe;  // dl:ok write-only-local@2f3d -- REVIEWED 2026-12-20 v171 RULERES: the interface reference keeps the flow object alive while it is used as a class
    for var LAssign: TTSNode in ARoutine.Assigns do
      if LProbe.StoresFresh(LAssign) and (HeldText(FSrc, LAssign.ChildByField(F_RHS)) <> NAME_NIL) and (LStores.Count < HELD_MAX_SITES) then
      begin
        LSubject.Sites.Add(LAssign.StartByte, Integer(LStores.Count));  // dl:ok nativeint-truncation@085f -- the count or index of a list in memory, far below 2^31
        LStores.Add(LAssign);
      end;
    var LStates: TArray<UInt64>:= StatesBefore(ARoutine, LProbe, LStores, FSrc);
    for var I: Integer:= 0 to LStores.Count - 1 do
    begin
      var LStore: TTSNode:= LStores[I];
      if (LStore.StartByte < ATry.StartByte) or (LStore.StartByte > LFinally.StartByte) or
        (LStore.ChildByField(F_LHS).NodeType = N_INLINE_VAR) then Continue;
      var LState: UInt64:= LStates[I];
      var LShown: string:= CmpText(FSrc, LStore.ChildByField(F_LHS));
      case Verdict(LState, I, LStore, ATry) of
        rvAlways:
          Emit(RULE_GUARDED_REASSIGNED, LStore, Format('%0:s is given another object inside the try whose finally frees it (line %1:d): ' +
            'the object from line %2:d is not freed here, and the finally frees this one instead (CWE-401); use a second variable, ' +
            'or free the first object before', [LShown, LineOf(LFinally), LineOfSite(LState, LStores, I)]));
        rvBranch:
          Emit(RULE_GUARDED_REASSIGNED, LStore, Format('%0:s can still hold the object from line %2:d when it is given another one ' +
            'inside the try whose finally frees it (line %1:d): on that path the first object is not freed (CWE-401); use a second ' +
            'variable, or free the first object before', [LShown, LineOf(LFinally), LineOfSite(LState, LStores, I)]));
        rvLoop:
          Emit(RULE_GUARDED_REASSIGNED, LStore, Format('%0:s is given another object in every pass of the loop, but the finally (line ' +
            '%1:d) frees only the last one (CWE-401); create and free it inside the loop', [LShown, LineOf(LFinally)]));
      end;
    end;
  finally
    LSubject.Sites.Free;
    LStores.Free;
  end;
end;

{ The names a finally frees whatever happened: `X.Free`, `FreeAndNil(X)`, also behind a test of X for nil only. }
procedure TResScan.CheckTry(ARoutine: TResRoutine; const ATry: TTSNode);
var
  LNames: TList<string>;

  { The variable a release statement frees; '' for anything else. }
  function FreedName(const N: TTSNode): string;
  const
    FREE_AND_NIL = 'freeandnil(';
    FREE_CALLS: array[0..1] of string = ('.free', '.disposeof');
  begin
    Result:= '';
    var LText: string:= HeldText(FSrc, HeldCore(N));
    if LText.EndsWith('()') then LText:= Copy(LText, 1, Length(LText) - Length('()'));
    if LText.StartsWith(FREE_AND_NIL) and LText.EndsWith(')') then
      Result:= Copy(LText, Length(FREE_AND_NIL) + 1, Length(LText) - Length(FREE_AND_NIL) - 1)
    else
      for var LCall: string in FREE_CALLS do
        if LText.EndsWith(LCall) then Result:= Copy(LText, 1, Length(LText) - Length(LCall));
    if not HasNameForm(Result) then Result:= '';
  end;

  procedure Add(const AName: string);
  begin
    if (AName <> '') and not LNames.Contains(AName) then LNames.Add(AName);
  end;

  procedure Seek(const N: TTSNode);
  begin
    if N.IsNull then Exit;
    if N.NodeType = N_IF then
    begin
      var LCond: string:= HeldText(FSrc, N.ChildByField(F_CONDITION)).Replace('(', '').Replace(')', '');
      var LName: string:= FreedName(N.ChildByField(F_THEN));
      if MatchStr(LCond, ['assigned' + LName, LName + '<>nil', 'nil<>' + LName]) then Add(LName);
      Exit;
    end;
    if (N.NodeType = N_STATEMENTS) or (N.NodeType = N_TRY) then
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Seek(N.NamedChild(I))
    else Add(FreedName(N));
  end;

begin
  LNames:= TList<string>.Create;
  try
    var LSeen: Boolean:= False;
    for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
      if ATry.NamedChild(I).NodeType = K_FINALLY then LSeen:= True
      else if LSeen then Seek(ATry.NamedChild(I));
    for var LName: string in LNames do CheckGuarded(ARoutine, ATry, LName);
  finally
    LNames.Free;
  end;
end;

procedure TResScan.CheckGuards;

  procedure Walk(const N: TTSNode; ARoutine: TResRoutine);
  begin
    if N.IsNull or (N.NodeType = N_LAMBDA) or (N.NodeType = N_ROUTINE) then Exit;
    if (N.NodeType = N_TRY) and not TryPart(N, K_FINALLY).IsNull then CheckTry(ARoutine, N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Walk(N.NamedChild(I), ARoutine);
  end;

begin
  for var LRoutine: TResRoutine in FRoutines do Walk(LRoutine.Body, LRoutine);
end;

{ ---------- TV171RuleResRules ---------- }

class procedure TV171RuleResRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FIELD_OVERWRITTEN, CATEGORY, SEV_WARNING, 'A class field that still holds an object the class made is ' +
    'given a new one, so the old object is never freed: created twice on one path, once per loop pass, or created at construction ' +
    'and replaced by a method (CWE-401). Needs --db. Free it first', True));
  ADecls.Add(V151Rule(RULE_GUARDED_REASSIGNED, CATEGORY, SEV_WARNING, 'The local variable a try .. finally frees is given another ' +
    'object inside the block: the first object is never freed, or the finally frees one the block did not create (CWE-401). Needs ' +
    '--db. Use a second variable', False));
  ADecls.Add(V151Rule(RULE_LOCAL_INSTANT, LOCAL_INSTANT_CATEGORY, LOCAL_INSTANT_SEVERITY, LOCAL_INSTANT_TITLE, False));
end;

class function TV171RuleResRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LFields: Boolean:= Enabled(RULE_FIELD_OVERWRITTEN);
  var LGuards: Boolean:= Enabled(RULE_GUARDED_REASSIGNED);
  var LInstant: Boolean:= Enabled(RULE_LOCAL_INSTANT);
  if not (LFields or LGuards or LInstant) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  if LFields or LGuards then
  begin
    var LScan: TResScan:= TResScan.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
    try
      if LFields then LScan.CheckFields;
      if LGuards then LScan.CheckGuards;
      Result:= LScan.Findings.ToArray;
    finally
      LScan.Free;
    end;
  end;
  if LInstant then Result:= Result + TLocalTimeCheck.Check(ACtx, LParsed.Src, LParsed.Tree.RootNode);
end;

class function TV171RuleResRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@fe7a -- REVIEWED 2026-12-20 v171 RULERES: fixed TV151 frame hook signature; the lane has no project-wide check
begin
  Result:= nil;
end;

end.
