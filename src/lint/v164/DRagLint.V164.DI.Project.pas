unit DRagLint.V164.DI.Project;

{ Wave v164 (1.64) lane D1 -- the project-wide Spring4D container rules B1-B4 of
  PLAN-RULES-165 (category dependency-injection, all ON by default):

    di-resolve-unregistered     B1  Resolve<I> reachable from the program, I registered nowhere
    di-duplicate-registration   B2  one interface (+ registration name) registered by two reachable
                                    routines that one program uses together (2.18); ONE finding per pair of registering routines
    di-registration-unreachable B3  a routine holding registrations that nothing reaches
    di-impl-not-implementing    B4  RegisterType<TFoo>.Implements<IBar>, TFoo does not implement IBar

  Facts: di_bindings (fluent RegisterType<T>.Implements<I> chains), refs kind di-resolve /
  di-unresolved, symbols, type_ancestors, call_edges -- all present since index schema 8, so no
  extractor change. Read through a private read-only connection on the project index.

  Reachability (B1, B2, B3) is a bounded backward walk over callers: a routine is LIVE when a
  resolved call edge or a by-name reference chain leads to code outside any routine (the program
  body, an initialization section, a DFM event binding, a class declaration), or to a virtual /
  override / dynamic / message / published routine or one named like an interface method. A walk
  that exceeds its budget answers LIVE. B1 says that the program comes to the line, so for B1 (2.20) a call that is not
  resolved and only has the name of the routine leads nowhere; B2 and B3 take it for a caller. Without a program in the index the closure is not whole:
  every routine counts as live and B1 / B3 stay silent.
  Called only by DRagLint.V151.Dispatch (the provider mechanism of the v151 lanes).

  Wave v165 (1.65) lane D3a adds B8 to the same fact holder:

    di-captive-dependency       B8  a singleton registration whose implementation receives an
                                    interface registered only transient or singleton-per-thread

  The injected set is what Spring4D would inject: the constructor marked [Inject], else the
  greediest constructor (most parameters of a registered type) of the nearest class in the
  heritage chain that declares one, plus every [Inject] field or property along that chain. A
  TFunc<I> / Lazy<I> / ILazy<I> parameter is a different type and never matches. Pooled and
  custom lifetimes, and an interface also registered as a singleton, are out of scope.

  Wave v165 (1.65) lane D3b adds two more rules to the same fact holder (B10 is per-file, in V164.DI.Ast):

    di-resolve-in-hot-handler   B9  a container Resolve in a handler that runs per row or per paint: a procedure
                                    named like OnCalcFields / OnGetText / OnDrawCell / OnCustomDrawCell /
                                    OnTimer / Paint, or bound to one of those events in the form's .dfm
    di-build-missing            B11 the project registers types and calls no container Build anywhere (a
                                    Build that resolves to a class that is no container does not count) }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>B1: a reachable Resolve of an interface no registration in the project names.</summary>
  RULE_DI_RESOLVE_UNREGISTERED = 'di-resolve-unregistered';
  /// <summary>B2: one interface registered by two reachable routines (one finding per routine pair).</summary>
  RULE_DI_DUPLICATE_REGISTRATION = 'di-duplicate-registration';
  /// <summary>B3: a routine holding container registrations that nothing reaches.</summary>
  RULE_DI_REGISTRATION_UNREACHABLE = 'di-registration-unreachable';
  /// <summary>B4: RegisterType&lt;TFoo&gt;.Implements&lt;IBar&gt; where TFoo does not implement IBar.</summary>
  RULE_DI_IMPL_NOT_IMPLEMENTING = 'di-impl-not-implementing';
  /// <summary>B8 (1.65): a singleton whose constructor / [Inject] member takes an interface registered
  /// only transient or singleton-per-thread -- the dependency is captured for the program's life.</summary>
  RULE_DI_CAPTIVE_DEPENDENCY = 'di-captive-dependency';
  /// <summary>B9 (1.65): a container Resolve inside a handler that runs per row or per paint.</summary>
  RULE_DI_RESOLVE_IN_HOT_HANDLER = 'di-resolve-in-hot-handler';
  /// <summary>B11 (1.65): registrations in the project and no call to the container's Build.</summary>
  RULE_DI_BUILD_MISSING = 'di-build-missing';
  /// <summary>B12 (1.66): a singleton-per-thread interface resolved inside a task / pool-thread closure.</summary>
  RULE_DI_PER_THREAD_IN_TASK = 'di-per-thread-in-task';
  /// <summary>B13 (1.66, OFF): an interface registered that is never resolved and never injected.</summary>
  RULE_DI_REGISTERED_NEVER_RESOLVED = 'di-registered-never-resolved';

type
  /// <summary>Checker entry points of v164 lane D1; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. The rules are project-wide: only CheckProject
  /// reports. Not thread-safe (one private connection per call).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164DIProjectRules = class
  public
    /// <summary>Declares the seven rule ids B1-B4, B8, B9 and B11 (category dependency-injection, ON by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check; the lane has none (its rules need the whole project).</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check (lint-all): the container rules (B1-B4, B8, B9, B11) this run enabled.</summary>
    /// <param name="ACtx">The project; Store is the project index.</param>
    /// <returns>Findings; nil when no rule is enabled, the index holds no container fact or
    /// Store is nil.</returns>
    /// <remarks>
    /// B1 anchors at the resolve site, B2 at the later registration of the pair's first
    /// shared interface, B3 at the routine's implementation header, B4 and B8 at the registration
    /// (B8: one finding per singleton registration, naming every captured dependency), B9 at the
    /// resolve, B11 ONCE, at the first registration of the project.
    /// Reads the index and the registration source lines; writes nothing.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.V164.DI.Project.TDiProject.CheckBuildMissing, DRagLint.V164.DI.Project.TDiProject.CheckCaptive, DRagLint.V164.DI.Project.TDiProject.CheckDuplicates, DRagLint.V164.DI.Project.TDiProject.CheckHotHandler, DRagLint.V164.DI.Project.TDiProject.CheckImplements, DRagLint.V164.DI.Project.TDiProject.CheckPerThreadInTask, DRagLint.V164.DI.Project.TDiProject.CheckRegisteredNeverResolved, DRagLint.V164.DI.Project.TDiProject.CheckUnreachable, DRagLint.V164.DI.Project.TDiProject.CheckUnregistered, DRagLint.V164.DI.Project.TDiProject.Create, DRagLint.V164.DI.Project.TV164DIProjectRules.CheckProject.Enabled, SameText, System.SysUtils.FileExists</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 37 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TDiProject.CheckBuildMissing"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TDiProject.CheckCaptive"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TDiProject.CheckDuplicates"/>
    /// <seealso cref="DRagLint.V164.DI.Project.TDiProject.CheckHotHandler"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Diagnostics.TestUnits,
  System.IOUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , Data.DB
  , FireDAC.Comp.Client
  , DRagLint.Storage.FileMembership
  ;

const
  CATEGORY    = 'dependency-injection';
  SEV_WARNING = 'warning';
  SEV_ERROR   = 'error';
  SEV_HINT    = 'hint';
  ROUTINE_KINDS_SQL = '(''procedure'', ''function'', ''method'', ''constructor'', ''destructor'')';
  { One reachability question visits at most this many routines; past it the answer is LIVE. }
  REACH_NODE_BUDGET = 400;
  ROOT_DIRECTIVES: array[0..4] of string = ('virtual', 'override', 'dynamic', 'abstract', 'message');
  { Heritage leaves the project index cannot resolve and that can never implement a PROJECT
    interface; any other unresolved class leaf makes B4 silent. }
  RTL_ROOTS: array[0..10] of string = ('tobject', 'tinterfacedobject', 'taggregatedobject',
    'tcontainedobject', 'tsingletonimplementation', 'tnorefcountobject', 'tinterfacedpersistent',
    'tpersistent', 'tcomponent', 'iinterface', 'iunknown');
  { the name as a text or as a constant: Implements<I>('a'), RegisterType<I, TFoo>('a'), Implements<I>(NAME_A) }
  RX_REG_NAME   = '(?i)\b(?:Implements|As|RegisterType)\s*<([^;()]*)>\s*\(\s*(''[^'']*''|[\w.]+)\s*\)';
  { RegisterType<I, TFoo>(function: TFoo begin .. end, 'a') }
  RX_MAKER_NAME = '(?i)\bend\s*,\s*(''[^'']*''|[\w.]+)\s*\)';
  RX_RECEIVER   = '(?i)^\s*([\w.]+)\s*\.\s*Register\w*\s*<';
  RX_AS_DEFAULT = '(?i)\.\s*AsDefault\b';
  TRY_RESOLVE   = 'tryresolve<';
  RESOLVE_LT    = 'Resolve<';  { a type_use this many columns past a member-access Resolve is its type argument }
  RX_IDENT      = '[a-z0-9_]+';
  { Generic parameters are collected from the resolving routine and at most this many enclosing types. }
  PARENT_CHAIN_LIMIT = 8;
  { B8 lifetimes: the di_bindings tokens, plus OTHER for a chain the extractor files as transient
    although it names a pooled / per-resolve / custom lifetime. }
  LIFE_SINGLETON  = 'singleton';
  LIFE_PER_THREAD = 'singleton-per-thread';
  LIFE_TRANSIENT  = 'transient';
  LIFE_OTHER      = 'other';
  RX_OTHER_LIFETIME = '(?i)\.\s*As(?:Pooled|PerResolve|Custom)\b';
  { A constructor carrying an attribute is filed as kind 'method': its declaration text decides. }
  RX_CTOR_WORD = '(?i)\bconstructor\b';
  INJECT_ATTRS_SQL = '(''inject'', ''injectattribute'')';
  { B9: the events that fire per row or per paint, as .dfm properties, and the handler-name endings.
    A handler is found by its name only when its header is a procedure (a GetText function is a getter). }
  HOT_EVENT_PROPS_SQL = '(''oncalcfields'', ''ongettext'', ''ondrawcell'', ''oncustomdrawcell'', ''ontimer'', ''onpaint'')';
  HOT_NAME_ENDS: array[0..4] of string = ('calcfields', 'gettext', 'drawcell', 'timer', 'paint');
  RX_PROCEDURE_HEADER = '(?i)^\s*(?:class\s+)?procedure\b';
  { B12: the constructs whose closure runs on a pool thread, and the ones that hand the closure back to the main thread. }
  RX_TASK_LAUNCH = '(?i)\b(?:TTask\s*\.\s*(?:Run|Future|Create)|TThread\s*\.\s*CreateAnonymousThread|TParallel\s*\.\s*&?For|QueueWorkItem)\b';
  RX_MAIN_LAUNCH = '(?i)\bTThread\s*\.\s*(?:Queue|Synchronize|ForceQueue)\b';
  RX_COMMENT_OR_STRING = '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*|''(?:''''|[^''])*''';
  RX_BLOCK_WORD = '(?i)\b(begin|try|case|asm|end)\b';

type
  TDiBind = record
    FileId  : Int64;
    Path    : string;
    Intf    : string;
    Impl    : string;
    IntfNorm: string;
    Line    : Integer;
    Col     : Integer;
    Owner   : Int64;    // innermost routine whose body holds the registration; 0 = unit / program body
    RegName : string;   // lowercased registration name, '' when unnamed
    Receiver: string;   // lowercased variable the chain starts with, '' when that is no plain name
    IsDefault: Boolean; // .AsDefault -- a deliberate override, never a duplicate
    Lifetime: string;   // LIFE_* token
  end;

  { B8: one injected member of a singleton implementation and the lifetime it is registered with. }
  TDiDep = record
    Member: string;   // parameter / field / property name
    TypeText: string; // its declared type as written
    Life  : string;   // LIFE_TRANSIENT or LIFE_PER_THREAD
  end;

  TDiRoutine = record
    Id       : Int64;
    Name     : string;
    QName    : string;
    Path     : string;
    FileId   : Int64;
    ImplStart: Integer;
    ImplEnd  : Integer;
    Root     : Boolean;
  end;

  TDiUnres = record
    Owner  : Int64;
    SpanArgs: TArray<string>;
  end;

  TDiPairHit = record
    Count  : Integer;
    First  : TDiBind;  // the earlier registration of the anchor instance
    Anchor : TDiBind;  // the later one -- where the finding is reported
  end;

  { Facts of one project index for one CheckProject call. }
  TDiProject = class  // dl:ok high-response@6d41 -- REVIEWED 2026-12-02 v164 D1: one fact holder per lint-all call (loaders, reachability walk, four checks share its caches); splitting it would pass the same caches around
  private
    FConn      : TFDConnection;
    FHasProgram: Boolean;
    FPrograms: TDictionary<Int64, TArray<Int64>>; // file -> programs that use it
    FBinds     : TList<TDiBind>;
    FUnres     : TList<TDiUnres>;
    FRoutines  : TDictionary<Int64, TDiRoutine>;
    FByFile    : TObjectDictionary<Int64, TList<Int64>>;
    FLive      : TDictionary<Int64, Boolean>;
    FSureLive  : TDictionary<Int64, Boolean>; { the answers of IsLive with ASure }
    FLines     : TDictionary<string, TArray<string>>;
    { 1.68 LINTPERF3: SymbolIdsNamed answers (a lower(name) scan of every symbol per call) and the
      call index IsLive walks (one scan of every reference per BFS level before). }
    FIdsNamed  : TDictionary<string, TArray<Int64>>;
    FBoundCallers: TObjectDictionary<Int64, TList<Int64>>;   { routine id -> enclosing ids of the refs whose call edge targets it }
    FNameCallers : TObjectDictionary<string, TList<Int64>>;  { lower routine name -> enclosing ids of the refs of that name with no call edge }
    FFormCallers : TObjectDictionary<string, TList<Int64>>;  { the part of them that stands in form files }
    FNamedById   : TObjectDictionary<Int64, TList<Int64>>;   { routine id -> enclosing ids of the refs bound to it with no call edge }
    procedure LoadCallIndex;
    { The roots of an unreachable routine's caller closure: its members nothing calls. }
    function DeadRoots(ARoutine: Int64): TArray<Int64>;
    function Query(const ASql: string): TFDQuery;
    function SourceSpan(const APath: string; AFrom, ATo: Integer): string;
    function OwnerOf(AFileId: Int64; ALine: Integer): Int64;
    procedure LoadRoutines;
    procedure LoadBindings;
    procedure LoadUnresolved;
    function OwnerLabel(AOwner: Int64; const APath: string): string;
    function GenericParamsAround(ASymbolId: Int64): TArray<string>;
    function SymbolIdsNamed(const ANorm, AKindsSql: string): TArray<Int64>;
    function ClassesSeenFrom(AFileId: Int64; const ANorm: string): TArray<Int64>;
    procedure AncestorClosure(const AStart: TArray<Int64>; ANames: TDictionary<string, Boolean>; out AUnknownLeaf: Boolean);
    function BaseClassOf(AClass: Int64): Int64;
    function ParamDeps(ACtor: Int64; ALives: TDictionary<string, string>; out ARegCnt: Integer): TArray<TDiDep>;
    function CtorParams(AClass: Int64; ALives: TDictionary<string, string>): TArray<TDiDep>;
    function InjectedMembers(AClass: Int64; ALives: TDictionary<string, string>): TArray<TDiDep>;
    function TableExists(const AName: string): Boolean;
    class function InClosureOf(const AText, ALaunchRx: string; out AAt: Integer): Boolean; static;
    function InTaskClosure(const AText: string): Boolean;
    function HotBindings: TDictionary<string, string>;
    function HotNameEvent(const AName, AKind: string; AImplLine: Integer; const APath: string): string;
  public
    constructor Create(const ADbPath: string);
    destructor Destroy; override;
    { ASure: a call that is not resolved does not count as a call of the routine with its name }
    function IsLive(ARoutine: Int64; ASure: Boolean = False): Boolean;
    function CheckUnregistered: TArray<TLintFinding>;
    function ProgramsOver(AFileId: Int64): TArray<Int64>;
    function ShareProgram(AFileA, AFileB: Int64): Boolean;
    function StandsAlone(AFileId: Int64): Boolean;
    function CheckDuplicates: TArray<TLintFinding>;
    function CheckUnreachable: TArray<TLintFinding>;
    function CheckImplements: TArray<TLintFinding>;
    function CheckCaptive: TArray<TLintFinding>;
    function CheckHotHandler: TArray<TLintFinding>;
    function CheckBuildMissing: TArray<TLintFinding>;
    function CheckPerThreadInTask: TArray<TLintFinding>;
    function CheckRegisteredNeverResolved: TArray<TLintFinding>;
  end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := IsNameChar(C);
end;

{ Canonical text of a type as written: no whitespace, lower case, every unit qualifier dropped
  (`DIIntf.IAlpha` -> `ialpha`, `IGen< X.TFoo >` -> `igen<tfoo>`). }
function DiNorm(const AText: string): string;
var
  SB: TStringBuilder;
  C : Char;
begin
  SB := TStringBuilder.Create;
  try
    for C in AText do
      if C = '.' then
        while (SB.Length > 0) and IsIdentChar(SB.Chars[SB.Length - 1]) do SB.Length := SB.Length - 1
      else if not CharInSet(C, [#9, #10, #13, ' ']) then
        SB.Append(LowerCase(C));
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

{ Every complete type / call argument of a normalised span: the text between `<` or `(` or `,`
  and the next `,` or closing bracket, nested ones included (`registertype<igen<tfoo>>` gives
  `tfoo` and `igen<tfoo>`). }
function DiSpanArgs(const ANorm: string): TArray<string>;
var
  Starts: TStack<Integer>;
  I     : Integer;
  Arg   : string;
begin
  Result := nil;
  Starts := TStack<Integer>.Create;
  try
    for I := 1 to Length(ANorm) do
      case ANorm[I] of
        '<', '(': Starts.Push(I + 1);
        ',', '>', ')':
          if Starts.Count > 0 then
          begin
            Arg := Copy(ANorm, Starts.Peek, I - Starts.Peek);
            if Arg <> '' then Result := Result + [Arg];
            Starts.Pop;
            if ANorm[I] = ',' then Starts.Push(I + 1);
          end;
      end;
  finally
    Starts.Free;
  end;
end;

{ Identifier tokens of a normalised type text. }
function DiTokens(const ANorm: string): TArray<string>;
var
  M: TMatch;
begin
  Result := nil;
  for M in TRegEx.Matches(ANorm, RX_IDENT) do
    Result := Result + [M.Value];
end;

{ The names a generic_params column declares: `I: IMicObject` -> [i]; `K, V; T: class` -> [k, v, t]. }
function DiGenericParamNames(const AParams: string): TArray<string>;
var
  Part, Names, N: string;
begin
  Result := nil;
  for Part in AParams.Split([';']) do
  begin
    Names := Part;
    if Names.Contains(':') then Names := Names.Substring(0, Names.IndexOf(':'));
    for N in Names.Split([',']) do
      if Trim(N) <> '' then Result := Result + [LowerCase(Trim(N))];
  end;
end;

function BaseOf(const ANorm: string): string;
begin
  Result := if ANorm.Contains('<') then ANorm.Substring(0, ANorm.IndexOf('<')) else ANorm;
end;

function MakeFinding(const ARule, ASeverity, APath: string; ALine, ACol: Integer; const AMessage, ASymbol: string): TLintFinding;
begin
  Result := Default(TLintFinding);
  Result.RuleId := ARule;
  Result.Severity := ASeverity;
  Result.FilePath := APath;
  Result.StartLine := ALine;
  Result.EndLine := ALine;
  Result.StartCol := ACol;
  Result.EndCol := ACol;
  Result.Message := AMessage;
  Result.SymbolName := ASymbol;
end;

{ 1.69 RULES-FOLLOW R3: the type argument text of `Resolve<...>` in ALine, starting at 1-based column AFrom
  (right after the `<`) up to its matching `>`; '' when the brackets do not close on the line. }
function ResolveTypeArg(const ALine: string; AFrom: Integer): string;
var
  I, Depth: Integer;
begin
  Result := '';
  Depth := 1;
  for I := Max(AFrom, 1) to Length(ALine) do
  begin
    if ALine[I] = '<' then Inc(Depth)
    else if ALine[I] = '>' then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(Trim(Copy(ALine, AFrom, I - AFrom)));
    end;
  end;
end;

function LaterThan(const A, B: TDiBind): Boolean;
begin
  Result := (CompareText(A.Path, B.Path) > 0) or (SameText(A.Path, B.Path) and (A.Line > B.Line));
end;

{ TDiProject }

constructor TDiProject.Create(const ADbPath: string);
begin
  inherited Create;
  FBinds := TList<TDiBind>.Create;
  FUnres := TList<TDiUnres>.Create;
  FRoutines := TDictionary<Int64, TDiRoutine>.Create;
  FByFile := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FLive := TDictionary<Int64, Boolean>.Create;
  FSureLive := TDictionary<Int64, Boolean>.Create;
  FLines := TDictionary<string, TArray<string>>.Create;
  FIdsNamed := TDictionary<string, TArray<Int64>>.Create;
  FPrograms := TDictionary<Int64, TArray<Int64>>.Create;
  FConn := TFDConnection.Create(nil);
  ConnectReadOnly(FConn, ADbPath);
  var Q := Query('SELECT 1 FROM symbols WHERE kind = ''program'' LIMIT 1');
  try
    FHasProgram := not Q.Eof;
  finally
    Q.Free;
  end;
  LoadRoutines;
  LoadBindings;
  LoadUnresolved;
end;

destructor TDiProject.Destroy;
begin
  FConn.Free;
  FNamedById.Free;
  FFormCallers.Free;
  FNameCallers.Free;
  FBoundCallers.Free;
  FPrograms.Free;
  FIdsNamed.Free;
  FLines.Free;
  FSureLive.Free;
  FLive.Free;
  FByFile.Free;
  FRoutines.Free;
  FUnres.Free;
  FBinds.Free;
  inherited;
end;

function TDiProject.Query(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := FConn;
    Result.SQL.Text := ASql;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TDiProject.SourceSpan(const APath: string; AFrom, ATo: Integer): string;
var
  Lines : TArray<string>;
  Lo, Hi: Integer;
begin
  if not FLines.TryGetValue(APath, Lines) then
  begin
    try
      Lines := TSourceFile.ReadAllLines(APath);
    except  // an indexed file gone from disk or locked reads as empty: the rules fall back to the index facts
      on EInOutError do Lines := nil;  { EFileNotFoundException and EDirectoryNotFoundException descend from it }
    end;
    FLines.Add(APath, Lines);
  end;
  Lo := Max(AFrom, 1);
  Hi := Min(ATo, Length(Lines));
  Result := if Hi >= Lo then string.Join(' ', Copy(Lines, Lo - 1, Hi - Lo + 1)) else '';
end;

procedure TDiProject.LoadRoutines;
var
  R  : TDiRoutine;
  Dir: string;
  D  : string;
  IntfMethods: TDictionary<string, Boolean>;
  Q  : TFDQuery;
begin
  IntfMethods := TDictionary<string, Boolean>.Create;
  try
    Q := Query('SELECT DISTINCT lower(m.name) FROM symbols m JOIN symbols p ON p.id = m.parent_id WHERE p.kind = ''interface''');
    try
      while not Q.Eof do
      begin
        IntfMethods.AddOrSetValue(Q.Fields[0].AsString, True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Q := Query('SELECT s.id, s.name, s.qualified_name, s.file_id, f.path, COALESCE(s.impl_start_line, 0), ' +
      'COALESCE(s.impl_end_line, 0), COALESCE(s.directives, ''''), COALESCE(s.modifiers, '''') ' +
      'FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN ' + ROUTINE_KINDS_SQL);
    try
      while not Q.Eof do
      begin
        R := Default(TDiRoutine);
        R.Id := Q.Fields[0].AsLargeInt;
        R.Name := Q.Fields[1].AsString;
        R.QName := Q.Fields[2].AsString;
        R.FileId := Q.Fields[3].AsLargeInt;
        R.Path := Q.Fields[4].AsString;
        R.ImplStart := Q.Fields[5].AsInteger;
        R.ImplEnd := Q.Fields[6].AsInteger;
        Dir := ' ' + LowerCase(Q.Fields[7].AsString) + ' ';
        { 2.20: a static class method cannot implement the interface method with its name }
        R.Root := LowerCase(Q.Fields[8].AsString).Contains('published')
          or IntfMethods.ContainsKey(LowerCase(R.Name)) and not Dir.Contains(' static ');
        for D in ROOT_DIRECTIVES do
          if Dir.Contains(' ' + D + ' ') then R.Root := True;
        FRoutines.AddOrSetValue(R.Id, R);
        if R.ImplStart > 0 then
        begin
          if not FByFile.ContainsKey(R.FileId) then FByFile.Add(R.FileId, TList<Int64>.Create);
          FByFile[R.FileId].Add(R.Id);
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    IntfMethods.Free;
  end;
end;

function TDiProject.OwnerOf(AFileId: Int64; ALine: Integer): Int64;
var
  Ids : TList<Int64>;
  Id  : Int64;
  Best: Integer;
  R   : TDiRoutine;
begin
  Result := 0;
  Best := -1;
  if not FByFile.TryGetValue(AFileId, Ids) then Exit;
  for Id in Ids do
  begin
    if not FRoutines.TryGetValue(Id, R) then Continue;
    if InRange(ALine, R.ImplStart, R.ImplEnd) and (R.ImplStart > Best) then
    begin
      Best := R.ImplStart;
      Result := Id;
    end;
  end;
end;

procedure TDiProject.LoadBindings;
var
  B   : TDiBind;
  Span: string;
  M   : TMatch;
  Q   : TFDQuery;
begin
  var NameOf: TRegEx := TRegEx.Create(RX_REG_NAME);
  var NameBehindMaker: TRegEx := TRegEx.Create(RX_MAKER_NAME);
  var ReceiverOf: TRegEx := TRegEx.Create(RX_RECEIVER);
  Q := Query('SELECT d.file_id, f.path, d.interface_name, d.impl_name, d.start_line, d.start_col, d.end_line, d.lifetime ' +
    'FROM di_bindings d JOIN files f ON f.id = d.file_id ORDER BY f.path, d.start_line, d.start_col');
  try
    while not Q.Eof do
    begin
      B := Default(TDiBind);
      B.FileId := Q.Fields[0].AsLargeInt;
      B.Path := Q.Fields[1].AsString;
      B.Intf := Q.Fields[2].AsString;
      B.Impl := Q.Fields[3].AsString;
      B.IntfNorm := DiNorm(B.Intf);
      B.Line := Q.Fields[4].AsInteger;
      B.Col := Q.Fields[5].AsInteger;
      B.Owner := OwnerOf(B.FileId, B.Line);
      Span := SourceSpan(B.Path, B.Line, Q.Fields[6].AsInteger);
      { one chain can name several services: the name behind this interface, else the first one }
      var Service: TRegEx := TRegEx.Create('\b' + TRegEx.Escape(BaseOf(B.IntfNorm)) + '\b', [roIgnoreCase]);
      for M in NameOf.Matches(Span) do
      begin
        if B.RegName = '' then B.RegName := LowerCase(M.Groups[2].Value);
        if not Service.IsMatch(M.Groups[1].Value) then Continue;
        B.RegName := LowerCase(M.Groups[2].Value);
        Break;
      end;
      M := NameBehindMaker.Match(Span);
      if (B.RegName = '') and M.Success then B.RegName := LowerCase(M.Groups[1].Value);
      M := ReceiverOf.Match(Span);
      if M.Success then B.Receiver := LowerCase(M.Groups[1].Value);
      B.IsDefault := TRegEx.IsMatch(Span, RX_AS_DEFAULT);
      B.Lifetime := if TRegEx.IsMatch(Span, RX_OTHER_LIFETIME) then LIFE_OTHER else LowerCase(Q.Fields[7].AsString);
      FBinds.Add(B);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TDiProject.LoadUnresolved;
var
  U: TDiUnres;
  Q: TFDQuery;
begin
  Q := Query('SELECT r.file_id, f.path, r.start_line, r.end_line, COALESCE(r.enclosing_symbol_id, 0) ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''di-unresolved''');
  try
    while not Q.Eof do
    begin
      U := Default(TDiUnres);
      U.Owner := Q.Fields[4].AsLargeInt;
      if not FRoutines.ContainsKey(U.Owner) then U.Owner := 0;
      U.SpanArgs := DiSpanArgs(DiNorm(SourceSpan(Q.Fields[1].AsString, Q.Fields[2].AsInteger, Q.Fields[3].AsInteger)));
      FUnres.Add(U);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TDiProject.IsLive(ARoutine: Int64; ASure: Boolean): Boolean;
var
  Visited : TDictionary<Int64, Boolean>;
  Frontier: TList<Int64>;
  Next    : TList<Int64>;
  ByName  : TObjectDictionary<string, TList<Int64>>;
  Id, Target: Int64;
  Same    : TList<Int64>;
  Callers : TList<Int64>;
  R       : TDiRoutine;
  Live    : Boolean;

  { One (callee, caller) pair, judged as one row of the old per-level query. True = stop: live. }
  function Visit(ACallee, ACaller: Int64): Boolean;
  begin
    Result := False;
    if ACaller = ACallee then Exit;  // recursion is no caller
    if not FRoutines.ContainsKey(ACaller) then
    begin
      Live := True;  // program body, initialization, event binding, declaration
      Exit(True);
    end;
    if not Visited.ContainsKey(ACaller) then
    begin
      Visited.Add(ACaller, True);
      Next.Add(ACaller);
    end;
  end;

  procedure VisitEach(const ACallers: TList<Int64>; ACallee: Int64);
  begin
    if Live then Exit;
    for var Caller: Int64 in ACallers do
      if Visit(ACallee, Caller) then Break;
  end;

begin
  if (ARoutine = 0) or not FHasProgram then Exit(True);
  var Known: TDictionary<Int64, Boolean>:= if ASure then FSureLive else FLive;
  if Known.TryGetValue(ARoutine, Result) then Exit;
  Live := False;
  Visited := TDictionary<Int64, Boolean>.Create;
  Frontier := TList<Int64>.Create;
  Next := TList<Int64>.Create;
  ByName := TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  try
    Visited.Add(ARoutine, True);
    Frontier.Add(ARoutine);
    while (Frontier.Count > 0) and not Live do
    begin
      ByName.Clear;
      for Id in Frontier do
      begin
        if not FRoutines.TryGetValue(Id, R) or R.Root then Exit(True);
        var N := LowerCase(R.Name);
        if not ByName.TryGetValue(N, Same) then
        begin
          Same := TList<Int64>.Create;
          ByName.Add(N, Same);
        end;
        Same.Add(Id);
      end;
      Next.Clear;
      { 1.68 LINTPERF3: the rows of the query this replaced -- refs named like a frontier routine
        with no call edge, and refs whose call edge targets one -- read from the call index loaded
        once (it scanned every reference per level). Each (caller, callee) pair is judged exactly
        as the row was; the level's outcome does not depend on the order the pairs come in. }
      LoadCallIndex;
      for Target in Frontier do
      begin
        if FBoundCallers.TryGetValue(Target, Callers) then VisitEach(Callers, Target);
        if FNamedById.TryGetValue(Target, Callers) then VisitEach(Callers, Target);
      end;
      var Named: TObjectDictionary<string, TList<Int64>>:= if ASure then FFormCallers else FNameCallers;
      for var Pair: TPair<string, TList<Int64>> in ByName do
      begin
        if Live then Break;
        if Named.TryGetValue(Pair.Key, Callers) then
          for Id in Pair.Value do VisitEach(Callers, Id);
      end;
      if Visited.Count > REACH_NODE_BUDGET then Live := True;  // undecided: never report it
      Frontier.Clear;
      Frontier.AddRange(Next);
    end;
    Result := Live;
    if Result then Known.AddOrSetValue(ARoutine, True)
    else
      for Id in Visited.Keys do Known.AddOrSetValue(Id, False);  // the whole closure has no root
  finally
    ByName.Free;
    Next.Free;
    Frontier.Free;
    Visited.Free;
  end;
  if Result then Known.AddOrSetValue(ARoutine, True);
end;

{ 1.69 RULES-FOLLOW (owner ruling 2026-12-15): di-registration-unreachable reports only the ROOT of a dead
  registration chain. ARoutine is a routine IsLive judged dead, so every caller in its closure is a routine of
  FRoutines (any other caller would have made it live). The roots are the closure members with no caller but
  themselves; a closure that is one pure cycle has none, and then ARoutine is its own root so the dead chain is
  never left without a finding. A closure past REACH_NODE_BUDGET answers ARoutine too. }
function TDiProject.DeadRoots(ARoutine: Int64): TArray<Int64>;
var
  Visited  : TDictionary<Int64, Boolean>;
  Work     : TList<Int64>;
  Callers  : TList<Int64>;
  R        : TDiRoutine;
  Id, Encl : Int64;
  I        : Integer;
  HasCaller: Boolean;
begin
  Result := nil;
  LoadCallIndex;
  Visited := TDictionary<Int64, Boolean>.Create;
  Work := TList<Int64>.Create;
  try
    Visited.Add(ARoutine, True);
    Work.Add(ARoutine);
    I := 0;
    while I < Work.Count do
    begin
      if Visited.Count > REACH_NODE_BUDGET then
      begin
        Result := [ARoutine];
        Exit;
      end;
      Id := Work[I];
      Inc(I);
      HasCaller := False;
      for var Pass := 0 to 1 do
      begin
        if Pass = 0 then
        begin
          if not FBoundCallers.TryGetValue(Id, Callers) then Continue;
        end
        else if not FRoutines.TryGetValue(Id, R) or not FNameCallers.TryGetValue(LowerCase(R.Name), Callers) then
          Continue;
        for Encl in Callers do
        begin
          if Encl = Id then Continue;  // recursion is no caller
          HasCaller := True;
          if not Visited.ContainsKey(Encl) then
          begin
            Visited.Add(Encl, True);
            Work.Add(Encl);
          end;
        end;
      end;
      if not HasCaller then Result := Result + [Id];
    end;
    if Result = nil then Result := [ARoutine];
  finally
    Work.Free;
    Visited.Free;
  end;
end;

procedure TDiProject.LoadCallIndex;
var
  Names : TDictionary<string, Boolean>;
  R     : TDiRoutine;
  Q     : TFDQuery;
  Name  : string;
  Encl, Target: Int64;

  procedure Add(AById: TObjectDictionary<Int64, TList<Int64>>; AId: Int64); overload;
  var
    List: TList<Int64>;
  begin
    if not AById.TryGetValue(AId, List) then
    begin
      List := TList<Int64>.Create;
      AById.Add(AId, List);
    end;
    List.Add(Encl);
  end;

  procedure Add(AByName: TObjectDictionary<string, TList<Int64>>); overload;
  var
    List: TList<Int64>;
  begin
    if not AByName.TryGetValue(Name, List) then
    begin
      List := TList<Int64>.Create;
      AByName.Add(Name, List);
    end;
    List.Add(Encl);
  end;

begin
  if FBoundCallers <> nil then Exit;
  FNamedById := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FFormCallers := TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  FBoundCallers := TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FNameCallers := TObjectDictionary<string, TList<Int64>>.Create([doOwnsValues]);
  Names := TDictionary<string, Boolean>.Create;
  try
    for R in FRoutines.Values do Names.AddOrSetValue(LowerCase(R.Name), True);
    { the old per-level query's columns, every row once; only the rows a frontier (always routines of
      FRoutines) can ever match are kept: a call edge into a routine, or an edge-less ref named like one }
    Q := Query('SELECT lower(r.name_text), COALESCE(r.enclosing_symbol_id, 0), COALESCE(ce.target_symbol_id, 0), ' +
      'COALESCE(r.symbol_id, 0), r.kind = ''event-binding'' FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id');
    try
      while not Q.Eof do
      begin
        Encl := Q.Fields[1].AsLargeInt;
        Target := Q.Fields[2].AsLargeInt;
        if Target <> 0 then
        begin
          if FRoutines.ContainsKey(Target) then Add(FBoundCallers, Target);
        end
        else
        begin
          Name := Q.Fields[0].AsString;
          if Names.ContainsKey(Name) then
          begin
            Add(FNameCallers);
            if Q.Fields[4].AsInteger <> 0 then Add(FFormCallers)
            else if FRoutines.ContainsKey(Q.Fields[3].AsLargeInt) then Add(FNamedById, Q.Fields[3].AsLargeInt);
          end;
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Names.Free;
  end;
end;

function TDiProject.OwnerLabel(AOwner: Int64; const APath: string): string;
var
  R: TDiRoutine;
begin
  Result := if FRoutines.TryGetValue(AOwner, R) then R.QName else 'the unit body of ' + ExtractFileName(APath);
end;

function TDiProject.GenericParamsAround(ASymbolId: Int64): TArray<string>;
var
  Id   : Int64;
  Guard: Integer;
  Q    : TFDQuery;
begin
  Result := nil;
  Id := ASymbolId;
  Guard := 0;
  while (Id <> 0) and (Guard < PARENT_CHAIN_LIMIT) do
  begin
    Inc(Guard);
    Q := Query('SELECT COALESCE(parent_id, 0), COALESCE(generic_params, '''') FROM symbols WHERE id = ' + Id.ToString);
    try
      if Q.Eof then Break;
      Result := Result + DiGenericParamNames(Q.Fields[1].AsString);
      Id := Q.Fields[0].AsLargeInt;
    finally
      Q.Free;
    end;
  end;
end;

function TDiProject.SymbolIdsNamed(const ANorm, AKindsSql: string): TArray<Int64>;
var
  Q: TFDQuery;
begin
  if FIdsNamed.TryGetValue(ANorm + #1 + AKindsSql, Result) then Exit;  { the index is read-only for the run }
  Result := nil;
  Q := Query('SELECT id FROM symbols WHERE lower(name) = ' + QuotedStr(ANorm) + ' AND kind IN ' + AKindsSql);  // dl:ok sql-injection-concat@1ced -- REVIEWED 2026-12-24 SQLINJNEG25: AKindsSql is a literal kind list of this unit at all six callers, never user text; an IN-list cannot be a parameter
  try
    while not Q.Eof do
    begin
      Result := Result + [Q.Fields[0].AsLargeInt];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  FIdsNamed.Add(ANorm + #1 + AKindsSql, Result);
end;

{ The classes of that name in the file or in the interface of a unit it uses; when there is none, every class of that name. }
function TDiProject.ClassesSeenFrom(AFileId: Int64; const ANorm: string): TArray<Int64>;
var
  Q: TFDQuery;
begin
  var All: TArray<Int64>:= SymbolIdsNamed(ANorm, '(''class'')');
  if Length(All) < 2 then Exit(All);
  var UsedNames: TArray<string>:= nil;
  Q:= Query('SELECT unit_name FROM unit_uses WHERE file_id = ' + AFileId.ToString);
  try
    while not Q.Eof do
    begin
      UsedNames:= UsedNames + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Result:= nil;
  for var Id: Int64 in All do
  begin
    Q:= Query('SELECT s.file_id, f.path, COALESCE(s.section, '''') = ''implementation'' FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = ' + Id.ToString);
    try
      if not Q.Eof and ((Q.Fields[0].AsLargeInt = AFileId)
        or (Q.Fields[2].AsInteger = 0) and IsUsedUnit(UsedNames, ChangeFileExt(ExtractFileName(Q.Fields[1].AsString.Replace('/', '\')), ''))) then
        Result:= Result + [Id];
    finally
      Q.Free;
    end;
  end;
  if Result = nil then Result:= All;
end;

procedure TDiProject.AncestorClosure(const AStart: TArray<Int64>; ANames: TDictionary<string, Boolean>; out AUnknownLeaf: Boolean);
var
  Seen : TDictionary<Int64, Boolean>;
  Work : TQueue<Int64>;
  Id   : Int64;
  Raw, Norm, Args: string;
  Found: TArray<Int64>;
  Q    : TFDQuery;
begin
  AUnknownLeaf := False;
  Seen := TDictionary<Int64, Boolean>.Create;
  Work := TQueue<Int64>.Create;
  try
    for Id in AStart do
    begin
      Seen.AddOrSetValue(Id, True);
      Work.Enqueue(Id);
    end;
    while Work.Count > 0 do
    begin
      Q := Query('SELECT ancestor_name, COALESCE(ancestor_symbol_id, 0), COALESCE(ancestor_type_args, '''') ' +
        'FROM type_ancestors WHERE symbol_id = ' + Work.Dequeue.ToString);
      try
        while not Q.Eof do
        begin
          Raw := Q.Fields[0].AsString;
          Norm := DiNorm(Raw);
          Args := DiNorm(Q.Fields[2].AsString);
          ANames.AddOrSetValue(BaseOf(Norm), True);
          if Args <> '' then ANames.AddOrSetValue(BaseOf(Norm) + '<' + Args + '>', True);
          Found := [Q.Fields[1].AsLargeInt];
          if Found[0] = 0 then Found := SymbolIdsNamed(BaseOf(Norm), '(''class'', ''interface'')');
          if (Length(Found) = 0) and not MatchText(BaseOf(Norm), RTL_ROOTS)
            and not ((Length(Raw) > 1) and (Raw[1] = 'I') and CharInSet(Raw[2], ['A'..'Z'])) then
            AUnknownLeaf := True;  // an unindexed class: it may implement anything
          for Id in Found do
            if not Seen.ContainsKey(Id) then
            begin
              Seen.Add(Id, True);
              Work.Enqueue(Id);
            end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
  finally
    Work.Free;
    Seen.Free;
  end;
end;

function TDiProject.CheckUnregistered: TArray<TLintFinding>;
var
  Registered: TDictionary<string, Boolean>;
  Closure   : TDictionary<string, Boolean>;
  B         : TDiBind;
  U         : TDiUnres;
  Arg, Norm, Tok, P: string;
  Unknown, Wild: Boolean;
  Q         : TFDQuery;
begin
  Result := nil;
  if not FHasProgram or ((FBinds.Count = 0) and (FUnres.Count = 0)) then Exit;
  Registered := TDictionary<string, Boolean>.Create;
  Closure := TDictionary<string, Boolean>.Create;
  try
    for B in FBinds do
    begin
      Registered.AddOrSetValue(B.IntfNorm, True);
      Registered.AddOrSetValue(DiNorm(B.Impl), True);
    end;
    { RegisterInstance<I> / RegisterFactory<I> / RegisterType<T> without Implements: every type
      the span names counts, and a class named there counts for every interface it implements. }
    for U in FUnres do
      for Arg in U.SpanArgs do
      begin
        Registered.AddOrSetValue(Arg, True);
        var Ids := SymbolIdsNamed(Arg, '(''class'')');
        if Length(Ids) > 0 then
        begin
          Closure.Clear;
          AncestorClosure(Ids, Closure, Unknown);
          for Norm in Closure.Keys do Registered.AddOrSetValue(Norm, True);
        end;
      end;
    { 1.69 RULES-FOLLOW R3: the extractor writes a di-resolve ref only for a Resolve<I> whose value is
      assigned or called as a statement; one inside an expression (`if C.Resolve<I> <> nil`, an argument)
      leaves only its member-access `Resolve` ref plus the type_use of I right after `Resolve<`. Those are
      read here too (rules only: no extraction change), skipping a line a di-resolve of I already covers. }
    Q := Query('SELECT f.path, r.name_text, r.start_line, r.start_col, r.end_line, COALESCE(r.enclosing_symbol_id, 0), 0 ' +
      'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''di-resolve'' ' +
      'UNION ALL ' +
      'SELECT f.path, '''', m.start_line, m.start_col, m.end_line, COALESCE(m.enclosing_symbol_id, 0), 1 ' +
      'FROM refs m JOIN files f ON f.id = m.file_id ' +
      'WHERE m.kind = ''member-access'' AND lower(m.name_text) = ''resolve'' ' +
      'AND EXISTS (SELECT 1 FROM refs t WHERE t.file_id = m.file_id AND t.start_line = m.start_line ' +
      'AND t.kind = ''type_use'' AND t.start_col = m.start_col + ' + IntToStr(Length(RESOLVE_LT)) + ') ' +
      'AND NOT EXISTS (SELECT 1 FROM refs d WHERE d.file_id = m.file_id AND d.kind = ''di-resolve'' ' +
      'AND d.start_line <= m.start_line AND d.end_line >= m.start_line ' +
      'AND (d.start_line < m.start_line OR d.start_col <= m.start_col) ' +
      'AND (d.end_line > m.start_line OR d.end_col >= m.start_col)) ' +
      'ORDER BY 1, 3');
    try
      while not Q.Eof do
      begin
        { an expression-position resolve (last column 1) reads its type argument from the source line }
        var Name := if Q.Fields[6].AsInteger = 0 then Q.Fields[1].AsString
          else ResolveTypeArg(SourceSpan(Q.Fields[0].AsString, Q.Fields[2].AsInteger, Q.Fields[2].AsInteger),
            Q.Fields[3].AsInteger + Length(RESOLVE_LT));
        if Name = '' then
        begin
          Q.Next;
          Continue;
        end;
        Norm := DiNorm(Name);
        var Encl := Q.Fields[5].AsLargeInt;
        Wild := False;
        if not Registered.ContainsKey(Norm) and (Encl <> 0) then
          for P in GenericParamsAround(Encl) do
            for Tok in DiTokens(Norm) do
              if Tok = P then Wild := True;
        if not Registered.ContainsKey(Norm) and not Wild
          and not DiNorm(SourceSpan(Q.Fields[0].AsString, Q.Fields[2].AsInteger, Q.Fields[4].AsInteger)).Contains(TRY_RESOLVE)
          and IsLive(if FRoutines.ContainsKey(Encl) then Encl else 0, {ASure=}True) then
          Result := Result + [MakeFinding(RULE_DI_RESOLVE_UNREGISTERED, SEV_WARNING, Q.Fields[0].AsString,
            Q.Fields[2].AsInteger, Q.Fields[3].AsInteger,
            Format('Resolve<%s> is reachable from the program, but no registration in the project names %0:s ' +
              '(RegisterType..Implements, RegisterInstance, RegisterFactory or a self-registered class implementing ' +
              'it): the container raises when this line runs. Register it, or resolve it with TryResolve', [Name]),
            Name)];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Closure.Free;
    Registered.Free;
  end;
end;

{ The program files whose uses lead to the file, ascending. An index of a folder can hold many programs. }
function TDiProject.ProgramsOver(AFileId: Int64): TArray<Int64>;
begin
  if FPrograms.TryGetValue(AFileId, Result) then Exit;
  Result := nil;
  var Q := Query(Format('WITH RECURSIVE above(id) AS (SELECT %d UNION SELECT u.file_id FROM unit_uses u JOIN above a ON u.target_file_id = a.id) ' +
    'SELECT DISTINCT s.file_id FROM above JOIN symbols s ON s.file_id = above.id AND s.kind = ''program'' ORDER BY s.file_id', [AFileId]));
  try
    while not Q.Eof do
    begin
      Result := Result + [Q.Fields[0].AsLargeInt];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  FPrograms.Add(AFileId, Result);
end;

{ True for a unit that nothing in the index uses. }
function TDiProject.StandsAlone(AFileId: Int64): Boolean;
begin
  var Q := Query(Format('SELECT 1 FROM files f JOIN symbols s ON s.file_id = f.id AND s.kind = ''unit'' JOIN unit_uses u ON u.target_file_id = f.id ' +
    'OR (u.target_file_id IS NULL AND u.unit_name_norm = LOWER(s.name)) WHERE f.id = %d LIMIT 1', [AFileId]));
  try
    Result := Q.Eof;
  finally
    Q.Free;
  end;
end;

{ False when no program has both files: the two registrations never meet. }
function TDiProject.ShareProgram(AFileA, AFileB: Int64): Boolean;
begin
  if AFileA = AFileB then Exit(True);
  var OfA: TArray<Int64> := ProgramsOver(AFileA);
  var OfB: TArray<Int64> := ProgramsOver(AFileB);
  if (OfA = nil) and (OfB = nil) then Exit(True);
  if OfA = nil then Exit(not StandsAlone(AFileA));
  if OfB = nil then Exit(not StandsAlone(AFileB));
  Result := False;
  var At: NativeInt;
  for var Id: Int64 in OfA do
    if TArray.BinarySearch<Int64>(OfB, Id, At) then Exit(True);
end;

function TDiProject.CheckDuplicates: TArray<TLintFinding>;

  { 2.12: a test makes a container of its own (Setup, or the test routine), so what another routine registers is not in it }
  function OfSeparateContainers(const A, B: TDiBind; ATests: TDictionary<string, Boolean>): Boolean;

    function InTest(const APath: string): Boolean;
    begin
      if ATests.TryGetValue(APath, Result) then Exit;
      SourceSpan(APath, 1, 1); { reads the file into FLines }
      Result := IsTestSource(string.Join(#10, FLines[APath]));
      ATests.Add(APath, Result);
    end;

  begin
    { 2.18: in one routine two variables are two containers }
    if (A.Owner = B.Owner) and (A.FileId = B.FileId) then Exit((A.Receiver <> '') and (B.Receiver <> '') and (A.Receiver <> B.Receiver));
    Result := (A.Owner <> B.Owner) and (InTest(A.Path) or InTest(B.Path));
  end;

var
  Tests : TDictionary<string, Boolean>; { source path -> a unit of tests }
  Groups: TObjectDictionary<string, TList<TDiBind>>;
  Pairs : TDictionary<string, TDiPairHit>;
  Keys  : TList<string>;
  B, A2, B2: TDiBind;
  List  : TList<TDiBind>;
  I, J  : Integer;
  Key, PairKey: string;
  Hit   : TDiPairHit;
  OA, OB: Int64;
begin
  Result := nil;
  Groups := TObjectDictionary<string, TList<TDiBind>>.Create([doOwnsValues]);
  Pairs := TDictionary<string, TDiPairHit>.Create;
  Keys := TList<string>.Create;
  Tests := TDictionary<string, Boolean>.Create;
  try
    for B in FBinds do
    begin
      if B.IsDefault or not IsLive(B.Owner) then Continue;
      Key := B.IntfNorm + '|' + B.RegName;
      if not Groups.ContainsKey(Key) then Groups.Add(Key, TList<TDiBind>.Create);
      Groups[Key].Add(B);  // FBinds is in (path, line) order, so each list is too
    end;
    for List in Groups.Values do
      for I := 0 to List.Count - 2 do
        for J := I + 1 to List.Count - 1 do
        begin
          A2 := List[I];
          B2 := List[J];
          if OfSeparateContainers(A2, B2, Tests) then Continue;
          { a program has one unit of a name }
          if (A2.FileId <> B2.FileId) and SameText(TPath.GetFileName(A2.Path), TPath.GetFileName(B2.Path)) then Continue;
          if not ShareProgram(A2.FileId, B2.FileId) then Continue;
          OA := if A2.Owner <> 0 then A2.Owner else -A2.FileId;
          OB := if B2.Owner <> 0 then B2.Owner else -B2.FileId;
          PairKey := if OA <= OB then OA.ToString + ':' + OB.ToString else OB.ToString + ':' + OA.ToString;
          if Pairs.TryGetValue(PairKey, Hit) then
          begin
            Inc(Hit.Count);
            if LaterThan(Hit.Anchor, B2) then
            begin
              Hit.Anchor := B2;
              Hit.First := A2;
            end;
          end
          else
          begin
            Keys.Add(PairKey);
            Hit.Count := 1;
            Hit.Anchor := B2;
            Hit.First := A2;
          end;
          Pairs.AddOrSetValue(PairKey, Hit);
        end;
    for PairKey in Keys do
    begin
      Hit := Pairs[PairKey];
      var Who := if (Hit.First.Owner = Hit.Anchor.Owner) and (Hit.First.FileId = Hit.Anchor.FileId) then
        Format('twice in %s', [OwnerLabel(Hit.Anchor.Owner, Hit.Anchor.Path)])
      else
        Format('by both %s and %s, and both run', [OwnerLabel(Hit.First.Owner, Hit.First.Path), OwnerLabel(Hit.Anchor.Owner, Hit.Anchor.Path)]);
      Result := Result + [MakeFinding(RULE_DI_DUPLICATE_REGISTRATION, SEV_WARNING, Hit.Anchor.Path, Hit.Anchor.Line, Hit.Anchor.Col,
        Format('%s is registered again here (first at %s:%d), %s%s: the container keeps both and which one Resolve ' +
          'returns depends on the registration order. Register it once, name the registrations, or mark the ' +
          'intended one AsDefault',
          [Hit.Anchor.Intf, ExtractFileName(Hit.First.Path), Hit.First.Line, Who,
           if Hit.Count > 1 then Format(' (%d duplicate registrations between these two)', [Hit.Count]) else '']),
        Hit.Anchor.Intf)];
    end;
  finally
    Tests.Free;
    Keys.Free;
    Pairs.Free;
    Groups.Free;
  end;
end;

function TDiProject.CheckUnreachable: TArray<TLintFinding>;
var
  Counts   : TDictionary<Int64, Integer>;
  Order    : TList<Int64>;
  RootRegs : TDictionary<Int64, Integer>;
  RootOrder: TList<Int64>;
  B        : TDiBind;
  U        : TDiUnres;
  Id, Root : Int64;
  R        : TDiRoutine;

  procedure Count(AOwner: Int64);
  begin
    if AOwner = 0 then Exit;
    if not Counts.ContainsKey(AOwner) then
    begin
      Counts.Add(AOwner, 0);
      Order.Add(AOwner);
    end;
    Counts[AOwner] := Counts[AOwner] + 1;
  end;

begin
  Result := nil;
  if not FHasProgram then Exit;
  Counts := TDictionary<Int64, Integer>.Create;
  Order := TList<Int64>.Create;
  RootRegs := TDictionary<Int64, Integer>.Create;
  RootOrder := TList<Int64>.Create;
  try
    for B in FBinds do Count(B.Owner);
    for U in FUnres do Count(U.Owner);
    { owner ruling 2026-12-15: one finding per ROOT of a dead chain, counting every registration under it }
    for Id in Order do
      if not IsLive(Id) and FRoutines.ContainsKey(Id) then
        for Root in DeadRoots(Id) do
        begin
          if not RootRegs.ContainsKey(Root) then
          begin
            RootRegs.Add(Root, 0);
            RootOrder.Add(Root);
          end;
          RootRegs[Root] := RootRegs[Root] + Counts[Id];
        end;
    for Root in RootOrder do
      if FRoutines.TryGetValue(Root, R) then
        Result := Result + [MakeFinding(RULE_DI_REGISTRATION_UNREACHABLE, SEV_WARNING, R.Path, R.ImplStart, 1,
          Format('%s holds or calls %d container registration(s) but nothing reaches it: no resolved or by-name caller ' +
            'chain leads to the program body, an initialization section, an event binding or a virtual, published or ' +
            'interface method, so these registrations never run (a dead container configuration). Routines reached ' +
            'only from it are not reported separately. Call it from the composition root or delete it',
            [R.QName, RootRegs[Root]]),
          R.Name)];
  finally
    RootOrder.Free;
    RootRegs.Free;
    Order.Free;
    Counts.Free;
  end;
end;

function TDiProject.CheckImplements: TArray<TLintFinding>;
var
  B      : TDiBind;
  Base   : string;
  Ids    : TArray<Int64>;
  Names  : TDictionary<string, Boolean>;
  Unknown: Boolean;
begin
  Result := nil;
  Names := TDictionary<string, Boolean>.Create;
  try
    for B in FBinds do
    begin
      if DiNorm(B.Impl).Contains('<') then Continue;  // a generic implementation: heritage substitutes
      Base := BaseOf(B.IntfNorm);
      if Length(SymbolIdsNamed(Base, '(''interface'')')) = 0 then Continue;  // a library interface
      Ids := ClassesSeenFrom(B.FileId, DiNorm(B.Impl));
      if Length(Ids) = 0 then Continue;  // a library class
      Names.Clear;
      AncestorClosure(Ids, Names, Unknown);
      if Unknown or Names.ContainsKey(Base) then Continue;
      Result := Result + [MakeFinding(RULE_DI_IMPL_NOT_IMPLEMENTING, SEV_ERROR, B.Path, B.Line, B.Col,
        Format('%s is registered as implementing %s, but neither %0:s nor any of its ancestors implements %1:s: ' +
          'Spring4D raises ERegistrationException when the container is built', [B.Impl, B.Intf]),
        B.Impl)];
    end;
  finally
    Names.Free;
  end;
end;

{ The nearest class in AClass's heritage that the index holds; 0 at a library class or TObject. }
function TDiProject.BaseClassOf(AClass: Int64): Int64;
var
  Q    : TFDQuery;
  Found: TArray<Int64>;
begin
  Result := 0;
  Q := Query('SELECT a.ancestor_name, COALESCE(s.id, 0) FROM type_ancestors a LEFT JOIN symbols s ' +
    'ON s.id = a.ancestor_symbol_id AND s.kind = ''class'' WHERE a.symbol_id = ' + AClass.ToString + ' ORDER BY a.ordinal');
  try
    while (Result = 0) and not Q.Eof do
    begin
      Result := Q.Fields[1].AsLargeInt;
      if Result = 0 then
      begin
        Found := SymbolIdsNamed(BaseOf(DiNorm(Q.Fields[0].AsString)), '(''class'')');
        if Length(Found) = 1 then Result := Found[0];
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ B8: the captive parameters of one constructor; ARegCnt counts every parameter of a registered type. }
function TDiProject.ParamDeps(ACtor: Int64; ALives: TDictionary<string, string>; out ARegCnt: Integer): TArray<TDiDep>;
var
  D   : TDiDep;
  Life: string;
  P   : TFDQuery;
begin
  Result := nil;
  ARegCnt := 0;
  P := Query('SELECT name, COALESCE(signature, '''') FROM symbols WHERE kind = ''param'' AND parent_id = ' +
    ACtor.ToString + ' ORDER BY start_line, start_col');
  try
    while not P.Eof do
    begin
      if ALives.TryGetValue(DiNorm(P.Fields[1].AsString), Life) then
      begin
        Inc(ARegCnt);
        if Life <> '' then
        begin
          D.Member := P.Fields[0].AsString;
          D.TypeText := P.Fields[1].AsString;
          D.Life := Life;
          Result := Result + [D];
        end;
      end;
      P.Next;
    end;
  finally
    P.Free;
  end;
end;

{ B8: the captive parameters of the constructor Spring4D would call -- the one marked [Inject], else
  the greediest (most parameters of a registered type) -- of the nearest class in the heritage chain
  that declares a constructor. ALives maps a normalised type to LIFE_TRANSIENT / LIFE_PER_THREAD when
  every registration of it is one of those, and to '' for any other registered type. }
function TDiProject.CtorParams(AClass: Int64; ALives: TDictionary<string, string>): TArray<TDiDep>;
type
  TCtor = record
    Inject: Boolean;
    RegCnt: Integer;
    Deps  : TArray<TDiDep>;
  end;
var
  Ctors : TList<TCtor>;
  C     : TCtor;
  Cls   : Int64;
  Depth : Integer;
  AnyInj: Boolean;
  Best  : Integer;
  Q     : TFDQuery;
begin
  Result := nil;
  Ctors := TList<TCtor>.Create;
  try
    Cls := AClass;
    Depth := 0;
    while (Cls <> 0) and (Ctors.Count = 0) and (Depth < PARENT_CHAIN_LIMIT) do
    begin
      Q := Query('SELECT s.id, s.kind, f.path, s.start_line, s.end_line, (SELECT count(*) FROM attributes a ' +
        'WHERE a.symbol_id = s.id AND lower(a.attr_name) IN ' + INJECT_ATTRS_SQL + ') FROM symbols s JOIN files f ' +
        'ON f.id = s.file_id WHERE s.parent_id = ' + Cls.ToString + ' AND s.kind IN (''constructor'', ''method'') ' +
        'AND COALESCE(s.is_class_method, 0) = 0');
      try
        while not Q.Eof do
        begin
          if SameText(Q.Fields[1].AsString, 'constructor')
            or TRegEx.IsMatch(SourceSpan(Q.Fields[2].AsString, Q.Fields[3].AsInteger, Q.Fields[4].AsInteger), RX_CTOR_WORD) then
          begin
            C := Default(TCtor);
            C.Inject := Q.Fields[5].AsInteger > 0;
            C.Deps := ParamDeps(Q.Fields[0].AsLargeInt, ALives, C.RegCnt);
            Ctors.Add(C);
          end;
          Q.Next;
        end;
      finally
        Q.Free;
      end;
      Cls := BaseClassOf(Cls);
      Inc(Depth);
    end;
    AnyInj := False;
    Best := 0;
    for C in Ctors do
    begin
      AnyInj := AnyInj or C.Inject;
      Best := Max(Best, C.RegCnt);
    end;
    for C in Ctors do
      if (AnyInj and C.Inject) or (not AnyInj and (Best > 0) and (C.RegCnt = Best)) then
        Result := Result + C.Deps;
  finally
    Ctors.Free;
  end;
end;

{ B8: the captive [Inject] fields and properties declared anywhere along AClass's indexed heritage. }
function TDiProject.InjectedMembers(AClass: Int64; ALives: TDictionary<string, string>): TArray<TDiDep>;
var
  Cls  : Int64;
  Depth: Integer;
  D    : TDiDep;
  Life : string;
  Q    : TFDQuery;
begin
  Result := nil;
  Cls := AClass;
  Depth := 0;
  while (Cls <> 0) and (Depth < PARENT_CHAIN_LIMIT) do
  begin
    Q := Query('SELECT s.name, COALESCE(s.signature, '''') FROM attributes a JOIN symbols s ON s.id = a.symbol_id ' +
      'WHERE s.parent_id = ' + Cls.ToString + ' AND s.kind IN (''field'', ''property'') AND lower(a.attr_name) IN ' +
      INJECT_ATTRS_SQL + ' ORDER BY s.start_line');
    try
      while not Q.Eof do
      begin
        if ALives.TryGetValue(DiNorm(Q.Fields[1].AsString), Life) and (Life <> '') then
        begin
          D.Member := Q.Fields[0].AsString;
          D.TypeText := Q.Fields[1].AsString;
          D.Life := Life;
          Result := Result + [D];
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Cls := BaseClassOf(Cls);
    Inc(Depth);
  end;
end;

function TDiProject.CheckCaptive: TArray<TLintFinding>;
var
  Lives: TDictionary<string, string>;
  B    : TDiBind;
  Old  : string;
  Ids  : TArray<Int64>;
  Deps : TArray<TDiDep>;
  D    : TDiDep;
  Parts: TArray<string>;
begin
  Result := nil;
  Lives := TDictionary<string, string>.Create;
  try
    { '' = registered with a lifetime that cannot be captive (a singleton, pooled, custom) anywhere. }
    for B in FBinds do
      if not MatchText(B.Lifetime, [LIFE_TRANSIENT, LIFE_PER_THREAD]) then
        Lives.AddOrSetValue(B.IntfNorm, '')
      else if not Lives.TryGetValue(B.IntfNorm, Old) then
        Lives.Add(B.IntfNorm, B.Lifetime)
      else if (Old <> '') and (Old <> B.Lifetime) then
        Lives[B.IntfNorm] := LIFE_TRANSIENT;  // transient and per-thread mixed: transient is the shorter
    for B in FBinds do
    begin
      if not SameText(B.Lifetime, LIFE_SINGLETON) or DiNorm(B.Impl).Contains('<') then Continue;
      Ids := ClassesSeenFrom(B.FileId, DiNorm(B.Impl));
      if Length(Ids) <> 1 then Continue;  // a library class, or two classes of that name
      Deps := CtorParams(Ids[0], Lives) + InjectedMembers(Ids[0], Lives);
      if Length(Deps) = 0 then Continue;
      Parts := nil;
      for D in Deps do
        Parts := Parts + [Format('%s: %s (%s)', [D.Member, D.TypeText, D.Life])];
      Result := Result + [MakeFinding(RULE_DI_CAPTIVE_DEPENDENCY, SEV_WARNING, B.Path, B.Line, B.Col,
        Format('%s is registered as a singleton but is injected with %s: the container builds that dependency ' +
          'once and the singleton keeps it for the life of the program (a singleton-per-thread one is then used ' +
          'from every thread). Inject TFunc<I> or Lazy<I> instead, or register the dependency AsSingleton',
          [B.Impl, string.Join(', ', Parts)]),
        B.Impl)];
    end;
  finally
    Lives.Free;
  end;
end;

function TDiProject.TableExists(const AName: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := Query('SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ' + QuotedStr(AName));
  try
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

{ Handlers a .dfm binds to a per-row / per-paint event: 'basepath|handler' (lower case, the unit path
  without extension) -> the event name. An index without dfm_properties has none. }
function TDiProject.HotBindings: TDictionary<string, string>;
var
  Q: TFDQuery;
begin
  Result := TDictionary<string, string>.Create;
  if not TableExists('dfm_properties') then Exit;
  Q := Query('SELECT f.path, p.name, p.value_text FROM dfm_properties p JOIN files f ON f.id = p.file_id ' +
    'WHERE lower(p.name) IN ' + HOT_EVENT_PROPS_SQL + ' AND p.value_kind = ''ident''');
  try
    while not Q.Eof do
    begin
      Result.AddOrSetValue(LowerCase(TPath.ChangeExtension(Q.Fields[0].AsString, '')) + '|' + LowerCase(Q.Fields[2].AsString),
        Q.Fields[1].AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The event a handler is named after (`Query1CalcFields` -> calcfields); '' when the name ends in none of them,
  the routine is no method or its header is not a procedure. }
function TDiProject.HotNameEvent(const AName, AKind: string; AImplLine: Integer; const APath: string): string;
var
  E: string;
begin
  Result := '';
  if not SameText(AKind, 'method') then Exit;
  for E in HOT_NAME_ENDS do
    if LowerCase(AName).EndsWith(E) then
    begin
      if TRegEx.IsMatch(SourceSpan(APath, AImplLine, AImplLine), RX_PROCEDURE_HEADER) then Result := E;
      Exit;
    end;
end;

function TDiProject.CheckHotHandler: TArray<TLintFinding>;
var
  Bound: TDictionary<string, string>;
  Q    : TFDQuery;
  R    : TDiRoutine;
  Event: string;
begin
  Result := nil;
  Bound := HotBindings;
  try
    Q := Query('SELECT f.path, r.name_text, r.start_line, r.start_col, COALESCE(r.enclosing_symbol_id, 0), COALESCE(s.kind, '''') ' +
      'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
      'WHERE r.kind = ''di-resolve'' ORDER BY f.path, r.start_line, r.start_col');
    try
      while not Q.Eof do
      begin
        if FRoutines.TryGetValue(Q.Fields[4].AsLargeInt, R) then
        begin
          if not Bound.TryGetValue(LowerCase(TPath.ChangeExtension(R.Path, '')) + '|' + LowerCase(R.Name), Event) then
            Event := HotNameEvent(R.Name, Q.Fields[5].AsString, R.ImplStart, R.Path);
          if Event <> '' then
            Result := Result + [MakeFinding(RULE_DI_RESOLVE_IN_HOT_HANDLER, SEV_HINT, Q.Fields[0].AsString,
              Q.Fields[2].AsInteger, Q.Fields[3].AsInteger,
              Format('Resolve<%s> in %s, a handler of the %s event: it runs for every row or paint, so the container ' +
                'lookup repeats each time. Resolve once (in the constructor or FormCreate) and keep the instance',
                [Q.Fields[1].AsString, R.QName, Event]),
              Q.Fields[1].AsString)];
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    Bound.Free;
  end;
end;

function TDiProject.CheckBuildMissing: TArray<TLintFinding>;
var
  Q: TFDQuery;
begin
  Result := nil;
  if not FHasProgram or (FBinds.Count = 0) then Exit;
  { A call named Build counts unless the index resolved it to a class that is no container. }
  Q := Query('SELECT 1 FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'LEFT JOIN symbols c ON c.id = t.parent_id WHERE lower(r.name_text) = ''build'' AND r.kind IN (''call'', ''member-access'') ' +
    'AND (t.id IS NULL OR lower(c.name) LIKE ''%container%'') LIMIT 1');
  try
    if not Q.Eof then Exit;
  finally
    Q.Free;
  end;
  var B := FBinds[0];
  Result := [MakeFinding(RULE_DI_BUILD_MISSING, SEV_WARNING, B.Path, B.Line, B.Col,
    Format('The project registers %d type(s) with a Spring4D container, but nothing in it calls Build: the registrations ' +
      'are never completed and the container cannot be resolved from. Call Container.Build once after the last registration ' +
      '(reported once, on the first registration)', [FBinds.Count]),
    B.Impl)];
end;

{ B12: True when the end of AText (a routine's source up to a Resolve) lies inside the anonymous routine passed to the
  construct ALaunchRx names; AAt is where that launch starts (the innermost such launch wins at the caller). }
class function TDiProject.InClosureOf(const AText, ALaunchRx: string; out AAt: Integer): Boolean;
var
  Launch: TMatch;
  Gap   : string;
  Rest  : string;
  Depth : Integer;
  W     : TMatch;
begin
  Result := False;
  AAt := 0;
  for Launch in TRegEx.Matches(AText, ALaunchRx) do
  begin
    Rest := Copy(AText, Launch.Index + Launch.Length, MaxInt);
    var P := TRegEx.Match(Rest, '(?i)\bbegin\b');
    if not P.Success then Continue;
    Gap := Copy(Rest, 1, P.Index - 1);
    if not TRegEx.IsMatch(Gap, '(?i)\b(?:procedure|function)\b') then Continue;
    Depth := 0;
    for W in TRegEx.Matches(Copy(Rest, P.Index, MaxInt), RX_BLOCK_WORD) do
      if SameText(W.Value, 'end') then Dec(Depth) else Inc(Depth);
    if Depth > 0 then
    begin
      Result := True;
      AAt := Launch.Index;
    end;
  end;
end;

{ B12: the innermost closure holding the end of AText is a task / pool-thread one (not a Queue / Synchronize one). }
function TDiProject.InTaskClosure(const AText: string): Boolean;
var
  AtTask, AtMain: Integer;
begin
  Result := InClosureOf(AText, RX_TASK_LAUNCH, AtTask) and
    (not InClosureOf(AText, RX_MAIN_LAUNCH, AtMain) or (AtTask > AtMain));
end;

function TDiProject.CheckPerThreadInTask: TArray<TLintFinding>;
var
  PerThread: TDictionary<string, Boolean>;
  B        : TDiBind;
  R        : TDiRoutine;
  Q        : TFDQuery;
  Norm, Src: string;
begin
  Result := nil;
  PerThread := TDictionary<string, Boolean>.Create;
  try
    for B in FBinds do
      if SameText(B.Lifetime, LIFE_PER_THREAD) then PerThread.AddOrSetValue(B.IntfNorm, True);
    if PerThread.Count = 0 then Exit;
    Q := Query('SELECT f.path, r.name_text, r.start_line, r.start_col, COALESCE(r.enclosing_symbol_id, 0) ' +
      'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''di-resolve'' ORDER BY f.path, r.start_line, r.start_col');
    try
      while not Q.Eof do
      begin
        Norm := DiNorm(Q.Fields[1].AsString);
        if PerThread.ContainsKey(Norm) and FRoutines.TryGetValue(Q.Fields[4].AsLargeInt, R) and (R.ImplStart > 0) then
        begin
          Src := TRegEx.Replace(SourceSpan(R.Path, R.ImplStart, Q.Fields[2].AsInteger), RX_COMMENT_OR_STRING, ' ', [roSingleLine]);
          { The resolve line itself is cut at the call, so a `begin` later on it is not counted. }
          if InTaskClosure(Src) then
            Result := Result + [MakeFinding(RULE_DI_PER_THREAD_IN_TASK, SEV_WARNING, Q.Fields[0].AsString,
              Q.Fields[2].AsInteger, Q.Fields[3].AsInteger,
              Format('Resolve<%s> inside a task / pool-thread closure, and %0:s is registered singleton-per-thread: a pool ' +
                'thread is reused by later tasks, so this task shares one instance with every other task that ran on its ' +
                'thread. Register it transient, or resolve it before starting the task and pass it in', [Q.Fields[1].AsString]),
              Q.Fields[1].AsString)];
        end;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    PerThread.Free;
  end;
end;

function TDiProject.CheckRegisteredNeverResolved: TArray<TLintFinding>;
var
  Used  : TDictionary<string, Boolean>;
  Done  : TDictionary<string, Boolean>;
  B     : TDiBind;
  U     : TDiUnres;
  Arg, Tok, P, Norm: string;
  Wild  : Boolean;
  Q     : TFDQuery;
begin
  Result := nil;
  if not FHasProgram or (FBinds.Count = 0) then Exit;
  Used := TDictionary<string, Boolean>.Create;
  Done := TDictionary<string, Boolean>.Create;
  try
    for U in FUnres do
      for Arg in U.SpanArgs do Used.AddOrSetValue(Arg, True);
    Wild := False;
    Q := Query('SELECT r.name_text, COALESCE(r.enclosing_symbol_id, 0) FROM refs r WHERE r.kind = ''di-resolve''');
    try
      while not Q.Eof do
      begin
        Norm := DiNorm(Q.Fields[0].AsString);
        Used.AddOrSetValue(Norm, True);
        for Arg in DiSpanArgs(Norm) do Used.AddOrSetValue(Arg, True);
        if Q.Fields[1].AsLargeInt <> 0 then
          for P in GenericParamsAround(Q.Fields[1].AsLargeInt) do
            for Tok in DiTokens(Norm) do
              if Tok = P then Wild := True;
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    if Wild then Exit;  // a generic Resolve<I> can resolve any registered interface
    { Everything a constructor parameter or an [Inject] member names is resolved by the container. }
    Q := Query('SELECT COALESCE(s.signature, '''') FROM symbols s JOIN symbols p ON p.id = s.parent_id ' +
      'WHERE s.kind = ''param'' AND p.kind IN (''constructor'', ''method'') ' +
      'UNION ALL SELECT COALESCE(s.signature, '''') FROM attributes a JOIN symbols s ON s.id = a.symbol_id ' +
      'WHERE lower(a.attr_name) IN ' + INJECT_ATTRS_SQL);
    try
      while not Q.Eof do
      begin
        Norm := DiNorm(Q.Fields[0].AsString);
        Used.AddOrSetValue(Norm, True);
        for Arg in DiSpanArgs(Norm) do Used.AddOrSetValue(Arg, True);
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    for B in FBinds do
      if not Used.ContainsKey(B.IntfNorm) and not Used.ContainsKey(DiNorm(B.Impl)) and not Done.ContainsKey(B.IntfNorm) then
      begin
        Done.Add(B.IntfNorm, True);
        Result := Result + [MakeFinding(RULE_DI_REGISTERED_NEVER_RESOLVED, SEV_HINT, B.Path, B.Line, B.Col,
          Format('%s is registered with the container, but nothing in the project resolves it, injects it into a constructor ' +
            'or [Inject] member, or names it in a RegisterInstance / factory: the registration is dead weight. Remove it, or ' +
            'resolve it', [B.Intf]),
          B.Intf)];
      end;
  finally
    Done.Free;
    Used.Free;
  end;
end;
{ TV164DIProjectRules }

class procedure TV164DIProjectRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_DI_RESOLVE_UNREGISTERED, CATEGORY, SEV_WARNING, 'A Spring4D Resolve<I> reachable from the ' +
    'program, in any expression position (assigned, an if-condition, an argument), for an interface that no ' +
    'registration in the project names (RegisterType..Implements, RegisterInstance, ' +
    'RegisterFactory, or a self-registered class implementing it). Generic parameters of the enclosing routine or ' +
    'class are wildcards; TryResolve and resolves in routines nothing reaches are skipped. Project-wide; silent ' +
    'without a program or without any registration in the index'));
  ADecls.Add(V151Rule(RULE_DI_DUPLICATE_REGISTRATION, CATEGORY, SEV_WARNING, 'One interface (and registration name) ' +
    'registered twice by reachable code: one finding per pair of registering routines, at the later registration. ' +
    'A registration marked AsDefault and one in a routine nothing reaches (di-registration-unreachable) do not count. ' +
    'Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_REGISTRATION_UNREACHABLE, CATEGORY, SEV_WARNING, 'A routine holding Spring4D container ' +
    'registrations that nothing reaches: no resolved or by-name caller chain leads to the program body, an ' +
    'initialization section, an event binding or a virtual, published or interface method -- a dead container ' +
    'configuration whose registrations never run. Only the root of a dead chain is reported (the routine nothing ' +
    'calls); routines reached only from it are counted in its finding. Project-wide; silent without a program in the ' +
    'index'));
  ADecls.Add(V151Rule(RULE_DI_IMPL_NOT_IMPLEMENTING, CATEGORY, SEV_ERROR, 'RegisterType<TFoo>.Implements<IBar> where ' +
    'neither TFoo nor any ancestor implements IBar (interface inheritance counts): Spring4D raises ' +
    'ERegistrationException when the container is built. Silent when IBar or TFoo is not in the index or the ' +
    'heritage passes through a class the index does not hold. Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_CAPTIVE_DEPENDENCY, CATEGORY, SEV_WARNING, 'A Spring4D singleton registration whose ' +
    'implementation is injected (the [Inject] or else the greediest constructor of the nearest class that declares ' +
    'one, or an [Inject] field / property) with an interface registered only transient or singleton-per-thread: the ' +
    'dependency is captured for the life of the program and, per-thread, used from every thread. TFunc<I> / Lazy<I> ' +
    'parameters, pooled or custom lifetimes and an interface also registered as a singleton are not reported. ' +
    'Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_RESOLVE_IN_HOT_HANDLER, CATEGORY, SEV_HINT, 'A Spring4D Resolve<I> inside a handler that ' +
    'runs for every row or paint: a procedure named like OnCalcFields / OnGetText / OnDrawCell / OnCustomDrawCell / OnTimer / ' +
    'Paint, or bound to one of those events in the form''s .dfm. The lookup repeats on every call: resolve once and keep ' +
    'the instance. Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_BUILD_MISSING, CATEGORY, SEV_WARNING, 'The project registers types with a Spring4D container ' +
    'and no call to the container''s Build exists anywhere in it (a Build resolved to a class that is no container does not ' +
    'count): the registrations are never completed. One finding, on the first registration. Silent without a program or ' +
    'without a registration in the index; a Build in a package outside the index is not seen. Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_PER_THREAD_IN_TASK, CATEGORY, SEV_WARNING, 'A Spring4D Resolve<I> inside the anonymous routine ' +
    'passed to TTask.Run / TTask.Future / TThread.CreateAnonymousThread / TParallel.For / QueueWorkItem, for an interface ' +
    'registered singleton-per-thread: pool threads are reused, so the instance is shared by every task that ran on the ' +
    'thread. A closure handed to TThread.Queue / Synchronize inside it runs on the main thread and is not reported. Project-wide'));
  ADecls.Add(V151Rule(RULE_DI_REGISTERED_NEVER_RESOLVED, CATEGORY, SEV_HINT, 'An interface registered with the container that ' +
    'nothing resolves, nothing injects (constructor parameter, [Inject] member) and no RegisterInstance / factory span names. ' +
    'Silent when any Resolve uses a generic type parameter (it can resolve anything), without a program or without a registration ' +
    'in the index. OFF by default: container-wide dead-registration noise. Project-wide', False));
end;

class function TV164DIProjectRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@366a -- REVIEWED 2026-12-02 v164 D1: fixed TV151 frame hook signature; the lane's rules are project-wide, so this hook has nothing to check
begin
  Result := nil;
end;

class function TV164DIProjectRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ef0c -- REVIEWED 2026-12-02 v164 D1: fixed TV151 frame hook signature; the lane's rules are project-wide, so this hook has nothing to check
begin
  Result := nil;
end;

class function TV164DIProjectRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@972c -- REVIEWED 2026-12-02 v164 D1: fixed TV151 frame hook signature; the lane's rules are project-wide, so this hook has nothing to check
begin
  Result := nil;
end;

class function TV164DIProjectRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result := ACtx.Wants(ARule) and (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule));
  end;

begin
  Result := nil;
  var LUnreg := Enabled(RULE_DI_RESOLVE_UNREGISTERED);
  var LDup := Enabled(RULE_DI_DUPLICATE_REGISTRATION);
  var LDead := Enabled(RULE_DI_REGISTRATION_UNREACHABLE);
  var LImpl := Enabled(RULE_DI_IMPL_NOT_IMPLEMENTING);
  var LCaptive := Enabled(RULE_DI_CAPTIVE_DEPENDENCY);
  var LHot := Enabled(RULE_DI_RESOLVE_IN_HOT_HANDLER);
  var LBuild := Enabled(RULE_DI_BUILD_MISSING);
  var LThread := Enabled(RULE_DI_PER_THREAD_IN_TASK);
  var LNever := Enabled(RULE_DI_REGISTERED_NEVER_RESOLVED);
  var LAny := LUnreg or LDup or LDead or LImpl;
  LAny := LAny or LCaptive or LHot or LBuild;
  LAny := LAny or LThread or LNever;
  if not LAny then Exit;
  if (ACtx.Store = nil) or (ACtx.Store.DbPath = '') or not FileExists(ACtx.Store.DbPath) then Exit;
  var P := TDiProject.Create(ACtx.Store.DbPath);
  try
    if LUnreg then Result := Result + P.CheckUnregistered;
    if LDup then Result := Result + P.CheckDuplicates;
    if LDead then Result := Result + P.CheckUnreachable;
    if LImpl then Result := Result + P.CheckImplements;
    if LCaptive then Result := Result + P.CheckCaptive;
    if LHot then Result := Result + P.CheckHotHandler;
    if LBuild then Result := Result + P.CheckBuildMissing;
    if LThread then Result := Result + P.CheckPerThreadInTask;
    if LNever then Result := Result + P.CheckRegisteredNeverResolved;
  finally
    P.Free;
  end;
end;

end.
