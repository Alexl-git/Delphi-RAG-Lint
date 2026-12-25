unit DRagLint.V165.RCB;

{ Wave v165 (1.65.0-alpha) lane RC-B -- the thread rules of PLAN-RULES-166 section 3. Called only by
  DRagLint.V151.Dispatch (the ONE provider mechanism; INT adds the RuleCatalog row and HelpText).

  thread-configured-after-start (RC-B.1, CWE-362, default ON): `T := C.Create(False)` with C a TThread descendant,
    then, later in the SAME statement list, an assignment `T.<member> := ..`. The thread already runs: Execute can
    read the member before the write, and FreeOnTerminate set now races the thread's own end. Reported on the
    member assignment. Create(True), calls `T.X(..)` and a reassignment of T end the case.
  thread-start-in-constructor (RC-B.2, CWE-362, default ON): a constructor of a TThread descendant whose body calls
    Start / Resume (bare or Self-qualified) as a statement. On Delphi 2010+ TThread.AfterConstruction starts a
    Create(False) thread after the WHOLE constructor chain; an explicit Start inside a constructor runs Execute
    before a descendant's constructor has set its fields. Calls on another object, inside an anonymous method or a
    nested routine are not reported.
  waitfor-synchronize-deadlock (RC-B.3, CWE-833, default OFF, lint-all only): on the main thread (a method of a
    TCustomForm / TFrame / TDataModule descendant, or a routine with a dfm_event or ui_affinity fact) a call
    `T.WaitFor`, `T.Free`, `T.Destroy` or `FreeAndNil(T)` where T's static type TC descends from TThread and
    TC.Execute reaches -- over certain call edges, at most 8 routines deep -- a Synchronize call. Free / Destroy /
    FreeAndNil count only when TC's own constructor does not set FreeOnTerminate := True. A WaitFor that
    blocking-call-in-main-thread already reports (a form or frame method of a form unit -- $R *.dfm --, not a destructor,
    receiver not torn down in the routine) is left to that rule.
  Without an index (Store nil) or when the index does not know the class, nothing is reported. }
interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a member of a running thread (Create(False)) assigned after the Create.</summary>
  RULE_THREAD_CONFIGURED_AFTER_START = 'thread-configured-after-start';
  /// <summary>Rule id: Start / Resume called inside a constructor of a TThread descendant.</summary>
  RULE_THREAD_START_IN_CONSTRUCTOR = 'thread-start-in-constructor';
  /// <summary>Rule id: the main thread waits for or frees a thread whose Execute calls Synchronize.</summary>
  RULE_WAITFOR_SYNCHRONIZE_DEADLOCK = 'waitfor-synchronize-deadlock';

type
  /// <summary>The two per-file RC-B rules over one parsed unit.</summary>
  /// <remarks>
  /// Stateless; class methods only. Reads the index only for class ancestry.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas), DRagLint.V165.RCB.TV165RCBRules.CheckProject (DRagLint.V165.RCB.pas)</para>
  /// <para>Used in units: DRagLint.V165.RCB</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcbChecks = class
  public
    /// <summary>Runs thread-configured-after-start and thread-start-in-constructor over one unit.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <param name="AStore">The project index; must not be nil.</param>
    /// <param name="ALibStore">The platform library index, or nil.</param>
    /// <param name="AWantCfg">True to run thread-configured-after-start.</param>
    /// <param name="AWantCtor">True to run thread-start-in-constructor.</param>
    /// <returns>Findings in source order; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCB.TV165RCBRules.CheckFile (DRagLint.V165.RCB.pas)</para>
    /// <para>Calls: DRagLint.V165.RCB.TRcbRun.Create, DRagLint.V165.RCB.TRcbRun.Run</para>
    /// <para>Returns: LRun.Run(ARoot, AWantCfg, AWantCtor)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCB.TRcbRun.Create"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbRun.Run"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbChecks.CheckDeadlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore,
      ALibStore: ISymbolStore; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>; static;
    /// <summary>Runs waitfor-synchronize-deadlock over a whole index.</summary>
    /// <param name="AStore">The project index; a store that is not SQLite answers nil.</param>
    /// <param name="ALibStore">The platform library index, or nil.</param>
    /// <returns>Findings ordered by file and line; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.RCB.TV165RCBRules.CheckProject (DRagLint.V165.RCB.pas)</para>
    /// <para>Calls: DRagLint.V165.RCB.TRcbDeadlock.Create, DRagLint.V165.RCB.TRcbDeadlock.Run</para>
    /// <para>Returns: LRun.Run</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V165.RCB.TRcbDeadlock.Create"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbDeadlock.Run"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbChecks.Check"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDeadlock(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v165 lane RC-B; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV165RCBRules = class
  public
    /// <summary>Declares the three RC-B rule ids (bug-patterns warnings; the deadlock rule OFF).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the two per-file thread rules when this run enabled them.</summary>
    /// <param name="ACtx">The file being linted; Store nil means no finding.</param>
    /// <returns>Findings; nil when none, when no RC-B rule is enabled, without an index or when the unit does not parse.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V165.RCB.TRcbChecks.Check, DRagLint.V165.RCB.TV165RCBRules.CheckFile.Enabled, SameText, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; TRcbChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, ACtx.Store, ACtx.LibStore, LCfg, LCtor)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbChecks.Check"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile.Enabled"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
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
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckProject"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckRawBytes"/>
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
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckFile"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check: waitfor-synchronize-deadlock when this run enabled it.</summary>
    /// <param name="ACtx">The project; Store is never nil in lint-all.</param>
    /// <returns>Findings; nil when none or when the rule is not enabled.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V165.RCB.TRcbChecks.CheckDeadlock, System.SysUtils.SameText/2</para>
    /// <para>Returns: nil; TRcbChecks.CheckDeadlock(ACtx.Store, ACtx.LibStore)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V165.RCB.TRcbChecks.CheckDeadlock"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V165.RCB.TV165RCBRules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils
  , System.StrUtils
  , System.Math
  , System.RegularExpressions
  , FireDAC.Stan.Param
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.Lint.RefTypeRules
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  CATEGORY = 'bug-patterns';
  SEVERITY = 'warning';
  ANCESTOR_THREAD = 'TThread';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_STATEMENT = 'statement';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  { The Execute walk: Execute is level 1, at most this many levels deep (ui-access-in-thread-transitive's cap). }
  MAX_LEVELS = 8;
  P_ID = 'id';
  P_NAME = 'n';
  P_RECV = 'recv';

  SQL_SITES =
    'SELECT r.file_id, f.path, r.name_text, COALESCE(r.receiver_text, ''''), COALESCE(r.receiver_type_text, ''''), ' +
    'r.start_line, r.start_col, r.end_col, r.enclosing_symbol_id, ' +
    '(SELECT rt.type_qname FROM refs a JOIN ref_types rt ON rt.ref_id = a.id ' +
    '  WHERE a.file_id = r.file_id AND a.start_line = r.start_line AND a.enclosing_symbol_id = r.enclosing_symbol_id ' +
    '  AND a.kind <> ''call'' AND ((LOWER(r.name_text) = ''freeandnil'' AND a.start_col > r.start_col) ' +
    '  OR (LOWER(r.name_text) <> ''freeandnil'' AND a.start_col < r.start_col ' +
    '  AND LOWER(a.name_text) = LOWER(r.receiver_text))) ORDER BY a.start_col LIMIT 1), ' +
    '(SELECT a.name_text FROM refs a WHERE a.file_id = r.file_id AND a.start_line = r.start_line ' +
    '  AND a.enclosing_symbol_id = r.enclosing_symbol_id AND a.kind <> ''call'' AND a.start_col > r.start_col ' +
    '  ORDER BY a.start_col LIMIT 1) ' +
    'FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.kind = ''call'' AND LOWER(r.name_text) IN (''waitfor'', ''free'', ''destroy'', ''freeandnil'') ' +
    'AND r.enclosing_symbol_id IS NOT NULL ORDER BY f.path, r.start_line, r.start_col';
  S_FILE_ID = 0;
  S_PATH = 1;
  S_NAME = 2;
  S_RECV = 3;
  S_RECV_TYPE = 4;
  S_LINE = 5;
  S_COL = 6;
  S_END_COL = 7;
  S_ROUTINE = 8;
  S_READ_TYPE = 9;
  S_ARG = 10;

  SQL_ROUTINE =
    'SELECT s.kind, COALESCE(c.name, ''''), COALESCE(sf.dfm_event, ''''), COALESCE(sf.ui_affinity, '''') ' +
    'FROM symbols s LEFT JOIN symbols c ON c.id = s.parent_id AND c.kind = ''class'' ' +
    'LEFT JOIN symbol_facts sf ON sf.symbol_id = s.id WHERE s.id = :id';
  R_KIND = 0;
  R_CLASS = 1;
  R_DFM_EVENT = 2;
  R_UI = 3;

  SQL_SPELLED =
    'SELECT ta.ancestor_name FROM type_ancestors ta JOIN symbols c ON c.id = ta.symbol_id ' +
    'WHERE c.kind = ''class'' AND LOWER(c.name) = :n';

  SQL_TORN_DOWN =
    'SELECT COUNT(*) FROM refs r WHERE r.enclosing_symbol_id = :id AND r.kind = ''call'' AND ' +
    '((LOWER(r.name_text) IN (''terminate'', ''stop'', ''shutdown'', ''cancel'', ''free'') ' +
    '  AND LOWER(COALESCE(r.receiver_text, '''')) = :recv) ' +
    ' OR (LOWER(r.name_text) = ''freeandnil'' AND EXISTS (SELECT 1 FROM refs a WHERE a.file_id = r.file_id ' +
    '  AND a.start_line = r.start_line AND a.enclosing_symbol_id = r.enclosing_symbol_id AND a.kind <> ''call'' ' +
    '  AND a.start_col > r.start_col AND LOWER(a.name_text) = :recv)))';

  SQL_CLASS_IDS = 'SELECT id FROM symbols WHERE kind = ''class'' AND LOWER(name) = :n';
  SQL_EXECUTE_OF = 'SELECT id FROM symbols WHERE parent_id = :id AND LOWER(name) = ''execute''';
  SQL_PARENT_CLASSES =
    'SELECT ancestor_symbol_id FROM type_ancestors WHERE symbol_id = :id AND ancestor_symbol_id IS NOT NULL';
  SQL_SYNC_IN =
    'SELECT f.path, r.start_line FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.enclosing_symbol_id = :id AND r.kind = ''call'' AND LOWER(r.name_text) = ''synchronize'' ' +
    'AND LOWER(COALESCE(r.receiver_text, '''')) IN ('''', ''self'', ''tthread'') ORDER BY r.start_line LIMIT 1';
  SQL_CALLEES =
    'SELECT DISTINCT ce.target_symbol_id FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE r.enclosing_symbol_id = :id AND ce.confidence = ''certain''';
  SQL_FREE_ON_TERMINATE =
    'SELECT f.path, r.start_line FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'JOIN symbols c ON c.id = s.parent_id JOIN files f ON f.id = r.file_id ' +
    'WHERE s.kind = ''constructor'' AND LOWER(c.name) = :n AND LOWER(r.name_text) = ''freeonterminate'' ' +
    'AND (r.kind = ''write'' OR (r.kind = ''member-access'' AND r.access_mode = ''write''))';

  MSG_CFG = 'The thread created at line %d with Create(False) is already running when %s.%s is assigned here: ' +
    'Execute may read it first (and FreeOnTerminate set now races the thread''s end) -- create it suspended ' +
    '(Create(True)), configure it, then call Start';
  MSG_CTOR = '%s called in the constructor of %s: Execute starts before a descendant''s constructor has run ' +
    '-- create the thread with Create(False) and let AfterConstruction start it, or call Start after the Create';
  MSG_DEADLOCK = '%s.%s on the main thread while %s.Execute calls Synchronize at %s:%d: deadlock -- Synchronize ' +
    'waits for the main thread, which waits for the thread; use Queue, or let the thread end before waiting';

  MAIN_ANCESTORS: array[0..4] of string = ('TCustomForm', 'TCustomFrame', 'TForm', 'TFrame', 'TDataModule');
  FORM_ANCESTORS: array[0..3] of string = ('TCustomForm', 'TCustomFrame', 'TForm', 'TFrame');

type
  { One run of the two per-file rules over one unit. }
  TRcbRun = class
  private
    FFile: string;
    FSrc: TBytes;
    FReader: TExprTypeReader;
    FThreads: TDictionary<string, Boolean>;
    FOut: TList<TLintFinding>;
    function Text(const ANode: TTSNode): string;
    function IsThread(const AClass: string): Boolean;
    procedure Emit(const ANode: TTSNode; const ARule, AMsg: string);
    function CreateFalseOf(const AStmt: TTSNode; out AVar, AClass: string): Boolean;
    procedure CheckList(const AList: TTSNode);
    function StartCallName(const AStmt: TTSNode): string;
    procedure WalkCtor(const ANode: TTSNode; const AClass: string);
    procedure CheckCtor(const ADef: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
  end;

  { One call site the deadlock rule judges. }
  TRcbSite = record
    FileId: Int64;
    Path: string;
    Op: string;
    Recv: string;
    TypeLeaf: string;
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    RoutineId: Int64;
  end;

  { One run of waitfor-synchronize-deadlock over one index. }
  TRcbDeadlock = class  // dl:ok high-response@bc43 -- REVIEWED 2026-12-03 INT-165: one deadlock walker (call graph + thread ancestry); splitting it would only spread the same calls
  private
    FStore: ISymbolStore;
    FReader: TExprTypeReader;
    FThreads: THashSet<string>;
    FSync: TDictionary<string, string>;
    FSelfFree: TDictionary<string, Boolean>;
    FMain: TDictionary<string, Boolean>;
    FForm: TDictionary<string, Boolean>;
    FFormUnit: TDictionary<string, Boolean>;
    FLines: TDictionary<string, TArray<string>>;
    FQuery: TObjectDictionary<string, TFDQuery>;
    function Q(const ASql: string): TFDQuery;
    function IdsOf(const ASql, AParam: string; const AValue: Variant): TArray<Int64>;
    function LinesOf(const APath: string): TArray<string>;
    function Descends(const AClass: string; const AAncestors: array of string): Boolean;
    function SpelledFormOrFrame(const AClass: string): Boolean;
    function IsMainClass(const AClass: string): Boolean;
    function IsFormClass(const AClass: string): Boolean;
    function IsFormUnit(const APath: string): Boolean;
    function TornDown(ARoutineId: Int64; const ARecv: string): Boolean;
    function ExecutesOf(const AClass: string): TArray<Int64>;
    function SyncSite(const AClass: string): string;
    function FreesItself(const AClass: string): Boolean;
    class function LeafOf(const AQName: string): string; static;
    function ReadSites: TArray<TRcbSite>;
    function Judge(const ASite: TRcbSite; out AMsg: string): Boolean;
  public
    constructor Create(const AStore, ALibStore: ISymbolStore);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ TRcbRun }

constructor TRcbRun.Create(const AFile: string; const ASrc: TBytes; const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FFile:= AFile;
  FSrc:= ASrc;
  FReader:= TExprTypeReader.Create(AStore, ALibStore, 0, nil);
  FThreads:= TDictionary<string, Boolean>.Create;
  FOut:= TList<TLintFinding>.Create;
end;

destructor TRcbRun.Destroy;
begin
  FOut.Free;
  FThreads.Free;
  FReader.Free;
  inherited Destroy;
end;

function TRcbRun.Text(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else Trim(CmpText(FSrc, ANode));
end;

function TRcbRun.IsThread(const AClass: string): Boolean;
begin
  var LKey: string:= LowerCase(CmpLeaf(AClass));
  if FThreads.TryGetValue(LKey, Result) then Exit;
  Result:= (LKey <> '') and (FReader.Descends(LKey, ANCESTOR_THREAD) = tdYes);
  FThreads.Add(LKey, Result);
end;

procedure TRcbRun.Emit(const ANode: TTSNode; const ARule, AMsg: string);
begin
  FOut.Add(CmpFinding(FFile, ARule, SEVERITY, AMsg, ANode, ANode));
end;

{ `V := C.Create(False)` -> AVar = V, AClass = C (its last dotted part). }
function TRcbRun.CreateFalseOf(const AStmt: TTSNode; out AVar, AClass: string): Boolean;
begin
  Result:= False;
  AVar:= '';
  AClass:= '';
  if AStmt.NodeType <> N_ASSIGN then Exit;
  var LLhs: TTSNode:= AStmt.ChildByField(F_LHS);
  var LRhs: TTSNode:= AStmt.ChildByField(F_RHS);
  if LLhs.IsNull or LRhs.IsNull or (LLhs.NodeType <> N_IDENT) or (LRhs.NodeType <> N_CALL) then Exit;
  var LEnt: TTSNode:= LRhs.ChildByField(F_ENTITY);
  var LArgs: TTSNode:= LRhs.ChildByField(F_ARGS);
  if LEnt.IsNull or LArgs.IsNull or (LEnt.NodeType <> N_DOT) or (LArgs.NamedChildCount < 1) then Exit;
  if not SameText(Text(LEnt.ChildByField(F_RHS)), 'Create') then Exit;
  if not SameText(Text(LArgs.NamedChild(0)), 'False') then Exit;
  AVar:= Text(LLhs);
  AClass:= Text(LEnt.ChildByField(F_LHS));
  Result:= (AVar <> '') and (AClass <> '');
end;

procedure TRcbRun.CheckList(const AList: TTSNode);
var
  LVar, LClass: string;
begin
  var LRunning: string:= '';
  var LCreateLine: Integer:= 0;
  for var I: Integer:= 0 to AList.NamedChildCount - 1 do
  begin
    var LStmt: TTSNode:= AList.NamedChild(I);
    if CreateFalseOf(LStmt, LVar, LClass) then
    begin
      LRunning:= if IsThread(LClass) then LVar else '';
      LCreateLine:= Integer(LStmt.StartPoint.Row) + 1;
      Continue;
    end;
    if LRunning = '' then Continue;
    { REVFIX-165: a call on the thread (T.Terminate, T.WaitFor ...) ends the case, as the comment above says }
    if LStmt.NodeType <> N_ASSIGN then
    begin
      if StartsText(LowerCase(LRunning) + '.', LowerCase(Text(LStmt))) then LRunning:= '';
      Continue;
    end;
    var LLhs: TTSNode:= LStmt.ChildByField(F_LHS);
    if LLhs.IsNull then Continue;
    if (LLhs.NodeType = N_IDENT) and SameText(Text(LLhs), LRunning) then
      LRunning:= ''
    else if (LLhs.NodeType = N_DOT) and (LLhs.ChildByField(F_LHS).NodeType = N_IDENT)
      and SameText(Text(LLhs.ChildByField(F_LHS)), LRunning) then
      Emit(LStmt, RULE_THREAD_CONFIGURED_AFTER_START,
        Format(MSG_CFG, [LCreateLine, LRunning, Text(LLhs.ChildByField(F_RHS))]));
  end;
end;

{ 'Start' / 'Resume' when the statement is a bare or Self-qualified call of one with no argument, else ''. }
function TRcbRun.StartCallName(const AStmt: TTSNode): string;
begin
  Result:= '';
  if AStmt.NamedChildCount <> 1 then Exit;
  var LExpr: TTSNode:= AStmt.NamedChild(0);
  if LExpr.NodeType = N_CALL then
  begin
    var LArgs: TTSNode:= LExpr.ChildByField(F_ARGS);
    if (not LArgs.IsNull) and (LArgs.NamedChildCount > 0) then Exit;
    LExpr:= LExpr.ChildByField(F_ENTITY);
    if LExpr.IsNull then Exit;
  end;
  var LName: string:= '';
  if LExpr.NodeType = N_IDENT then LName:= Text(LExpr)
  else if (LExpr.NodeType = N_DOT) and SameText(Text(LExpr.ChildByField(F_LHS)), 'Self') then
    LName:= Text(LExpr.ChildByField(F_RHS));
  if SameText(LName, 'Start') or SameText(LName, 'Resume') then Result:= LName;
end;

procedure TRcbRun.WalkCtor(const ANode: TTSNode; const AClass: string);
begin
  if ANode.IsNull or (ANode.NodeType = 'lambda') or (ANode.NodeType = 'defProc') then Exit;
  if ANode.NodeType = N_STATEMENT then
  begin
    var LName: string:= StartCallName(ANode);
    if LName <> '' then
      Emit(ANode, RULE_THREAD_START_IN_CONSTRUCTOR, Format(MSG_CTOR, [LName, AClass]));
  end;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do WalkCtor(ANode.NamedChild(I), AClass);
end;

procedure TRcbRun.CheckCtor(const ADef: TTSNode);
begin
  var LHdr: TTSNode:= ADef.ChildByField('header');
  if LHdr.IsNull or (LHdr.ChildCount = 0) or (LHdr.Child(0).NodeType <> 'kConstructor') then Exit;
  var LName: TTSNode:= LHdr.ChildByField('name');
  if LName.IsNull or (LName.NodeType <> 'genericDot') then Exit;
  var LClass: string:= CmpLeaf(Text(LName.ChildByField(F_LHS)));
  if (LClass = '') or not IsThread(LClass) then Exit;
  var LBody: TTSNode:= ADef.ChildByField('body');
  if LBody.IsNull then Exit;
  for var I: Integer:= 0 to LBody.NamedChildCount - 1 do WalkCtor(LBody.NamedChild(I), LClass);
end;

function TRcbRun.Run(const ARoot: TTSNode; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    if AWantCfg then
    begin
      { A statement list: begin..end holds its statements directly, as does the try part of a try. }
      CmpCollect(ARoot, 'block', LNodes);
      CmpCollect(ARoot, 'statements', LNodes);
      CmpCollect(ARoot, 'try', LNodes);
      for var N: TTSNode in LNodes do CheckList(N);
    end;
    if AWantCtor then
    begin
      LNodes.Clear;
      CmpCollect(ARoot, 'defProc', LNodes);
      for var N: TTSNode in LNodes do CheckCtor(N);
    end;
  finally
    LNodes.Free;
  end;
  Result:= FOut.ToArray;
end;

{ TRcbDeadlock }

constructor TRcbDeadlock.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FReader:= TExprTypeReader.Create(AStore, ALibStore, 0, nil);
  FThreads:= THashSet<string>.Create;
  FSync:= TDictionary<string, string>.Create;
  FSelfFree:= TDictionary<string, Boolean>.Create;
  FMain:= TDictionary<string, Boolean>.Create;
  FForm:= TDictionary<string, Boolean>.Create;
  FFormUnit:= TDictionary<string, Boolean>.Create;
  FLines:= TDictionary<string, TArray<string>>.Create;
  FQuery:= TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
end;

destructor TRcbDeadlock.Destroy;
begin
  FQuery.Free;
  FLines.Free;
  FFormUnit.Free;
  FForm.Free;
  FMain.Free;
  FSelfFree.Free;
  FSync.Free;
  FThreads.Free;
  FReader.Free;
  inherited Destroy;
end;

{ The query for ASql, closed; created once per run on the store's connection. }
function TRcbDeadlock.Q(const ASql: string): TFDQuery;
begin
  if not FQuery.TryGetValue(ASql, Result) then
  begin
    Result:= TFDQuery.Create(nil);
    Result.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    Result.SQL.Text:= ASql;
    FQuery.Add(ASql, Result);
  end;
  Result.Close;
end;

function TRcbDeadlock.IdsOf(const ASql, AParam: string; const AValue: Variant): TArray<Int64>;
begin
  Result:= nil;
  var LQ: TFDQuery:= Q(ASql);
  LQ.ParamByName(AParam).Value:= AValue;
  LQ.Open;
  try
    while not LQ.Eof do
    begin
      Result:= Result + [LQ.Fields[0].AsLargeInt];
      LQ.Next;
    end;
  finally
    LQ.Close;
  end;
end;

function TRcbDeadlock.LinesOf(const APath: string): TArray<string>;
begin
  if FLines.TryGetValue(APath, Result) then Exit;
  try
    Result:= TSourceFile.ReadAllLines(APath);
  except
    on EFileNotFoundException do Result:= nil;
    on EDirectoryNotFoundException do Result:= nil;
    on EInOutError do Result:= nil;
  end;
  FLines.Add(APath, Result);
end;

class function TRcbDeadlock.LeafOf(const AQName: string): string;
begin
  Result:= AQName;
  var P: Integer:= Result.LastIndexOf('.');
  if P >= 0 then Result:= Result.Substring(P + 1);
end;

function TRcbDeadlock.Descends(const AClass: string; const AAncestors: array of string): Boolean;
begin
  Result:= False;
  for var A: string in AAncestors do
    if FReader.Descends(AClass, A) = tdYes then Exit(True);
end;

{ The class's own heritage list names a ..Form / ..Frame type (the spelling blocking-call-in-main-thread trusts). }
function TRcbDeadlock.SpelledFormOrFrame(const AClass: string): Boolean;
begin
  Result:= False;
  var LQ: TFDQuery:= Q(SQL_SPELLED);
  LQ.ParamByName(P_NAME).AsString:= LowerCase(AClass);
  LQ.Open;
  try
    while not LQ.Eof do
    begin
      var LName: string:= LowerCase(LQ.Fields[0].AsString);
      if LName.EndsWith('form') or LName.EndsWith('frame') then Exit(True);
      LQ.Next;
    end;
  finally
    LQ.Close;
  end;
end;

function TRcbDeadlock.IsFormClass(const AClass: string): Boolean;
begin
  var LKey: string:= LowerCase(AClass);
  if FForm.TryGetValue(LKey, Result) then Exit;
  Result:= Descends(AClass, FORM_ANCESTORS) or SpelledFormOrFrame(AClass);
  FForm.Add(LKey, Result);
end;

function TRcbDeadlock.IsMainClass(const AClass: string): Boolean;
begin
  var LKey: string:= LowerCase(AClass);
  if FMain.TryGetValue(LKey, Result) then Exit;
  Result:= IsFormClass(AClass) or Descends(AClass, MAIN_ANCESTORS);
  FMain.Add(LKey, Result);
end;

function TRcbDeadlock.IsFormUnit(const APath: string): Boolean;
begin
  if FFormUnit.TryGetValue(APath, Result) then Exit;
  Result:= False;
  for var L: string in LinesOf(APath) do
    if TRegEx.IsMatch(L, '\{\$R\s+\*\.(dfm|fmx)\s*\}', [roIgnoreCase]) then
    begin
      Result:= True;
      Break;
    end;
  FFormUnit.Add(APath, Result);
end;

function TRcbDeadlock.TornDown(ARoutineId: Int64; const ARecv: string): Boolean;
begin
  var LQ: TFDQuery:= Q(SQL_TORN_DOWN);
  LQ.ParamByName(P_ID).AsLargeInt:= ARoutineId;
  LQ.ParamByName(P_RECV).AsString:= LowerCase(ARecv);
  LQ.Open;
  try
    Result:= LQ.Fields[0].AsInteger > 0;
  finally
    LQ.Close;
  end;
end;

{ The Execute routines of AClass: its own, else the nearest ancestor's inside the index. }
function TRcbDeadlock.ExecutesOf(const AClass: string): TArray<Int64>;
begin
  Result:= nil;
  var LLevel: TArray<Int64>:= IdsOf(SQL_CLASS_IDS, P_NAME, LowerCase(AClass));
  for var LDepth: Integer:= 1 to MAX_LEVELS do
  begin
    if LLevel = nil then Exit;
    var LUp: TArray<Int64>:= nil;
    for var LCls: Int64 in LLevel do
    begin
      var LExec: TArray<Int64>:= IdsOf(SQL_EXECUTE_OF, P_ID, LCls);
      if LExec <> nil then Result:= Result + LExec
      else LUp:= LUp + IdsOf(SQL_PARENT_CLASSES, P_ID, LCls);
    end;
    if Result <> nil then Exit;
    LLevel:= LUp;
  end;
end;

{ 'path|line' of the first Synchronize AClass.Execute reaches, '' when none. }
function TRcbDeadlock.SyncSite(const AClass: string): string;
begin
  var LKey: string:= LowerCase(AClass);
  if FSync.TryGetValue(LKey, Result) then Exit;
  Result:= '';
  var LSeen: THashSet<Int64>:= THashSet<Int64>.Create;
  try
    var LLevel: TArray<Int64>:= ExecutesOf(AClass);
    for var LDepth: Integer:= 1 to MAX_LEVELS do
    begin
      var LNext: TArray<Int64>:= nil;
      for var LId: Int64 in LLevel do
      begin
        if LSeen.Contains(LId) then Continue;
        LSeen.Add(LId);
        var LQ: TFDQuery:= Q(SQL_SYNC_IN);
        LQ.ParamByName(P_ID).AsLargeInt:= LId;
        LQ.Open;
        try
          if not LQ.Eof then Result:= LQ.Fields[0].AsString + '|' + LQ.Fields[1].AsString;
        finally
          LQ.Close;
        end;
        if Result <> '' then Break;
        LNext:= LNext + IdsOf(SQL_CALLEES + ' AND ' + CallsOnlyEdgeSql('ce', (FStore as TSQLiteSymbolStore).HasCallEdgeKind), P_ID, LId);
      end;
      if (Result <> '') or (LNext = nil) then Break;
      LLevel:= LNext;
    end;
  finally
    LSeen.Free;
  end;
  FSync.Add(LKey, Result);
end;

{ AClass's own constructor sets FreeOnTerminate := True. }
function TRcbDeadlock.FreesItself(const AClass: string): Boolean;
begin
  var LKey: string:= LowerCase(AClass);
  if FSelfFree.TryGetValue(LKey, Result) then Exit;
  Result:= False;
  var LQ: TFDQuery:= Q(SQL_FREE_ON_TERMINATE);
  LQ.ParamByName(P_NAME).AsString:= LKey;
  LQ.Open;
  try
    while (not Result) and not LQ.Eof do
    begin
      var LLines: TArray<string>:= LinesOf(LQ.Fields[0].AsString);
      var LLine: Integer:= LQ.Fields[1].AsInteger;
      Result:= InRange(LLine, 1, Length(LLines))
        and TRegEx.IsMatch(LLines[LLine - 1], '\bFreeOnTerminate\s*:=\s*True\b', [roIgnoreCase]);
      LQ.Next;
    end;
  finally
    LQ.Close;
  end;
  FSelfFree.Add(LKey, Result);
end;

function TRcbDeadlock.ReadSites: TArray<TRcbSite>;
var
  S: TRcbSite;
begin
  Result:= nil;
  var LQ: TFDQuery:= Q(SQL_SITES);
  LQ.Open;
  try
    while not LQ.Eof do
    begin
      S:= Default(TRcbSite);
      S.FileId:= LQ.Fields[S_FILE_ID].AsLargeInt;
      S.Path:= LQ.Fields[S_PATH].AsString;
      S.Op:= LQ.Fields[S_NAME].AsString;
      S.Line:= LQ.Fields[S_LINE].AsInteger;
      S.Col:= LQ.Fields[S_COL].AsInteger;
      S.EndCol:= LQ.Fields[S_END_COL].AsInteger;
      S.RoutineId:= LQ.Fields[S_ROUTINE].AsLargeInt;
      if SameText(S.Op, 'FreeAndNil') then
      begin
        S.Recv:= LQ.Fields[S_ARG].AsString;
        S.TypeLeaf:= LeafOf(LQ.Fields[S_READ_TYPE].AsString);
      end
      else
      begin
        S.Recv:= LQ.Fields[S_RECV].AsString;
        S.TypeLeaf:= LeafOf(LQ.Fields[S_RECV_TYPE].AsString);
        if S.TypeLeaf = '' then S.TypeLeaf:= LeafOf(LQ.Fields[S_READ_TYPE].AsString);
      end;
      if (S.Recv <> '') and FThreads.Contains(LowerCase(S.TypeLeaf)) then Result:= Result + [S];
      LQ.Next;
    end;
  finally
    LQ.Close;
  end;
end;

function TRcbDeadlock.Judge(const ASite: TRcbSite; out AMsg: string): Boolean;
begin
  Result:= False;
  AMsg:= '';
  var LKind, LClass, LEvent, LUi: string;
  var LQ: TFDQuery:= Q(SQL_ROUTINE);
  LQ.ParamByName(P_ID).AsLargeInt:= ASite.RoutineId;
  LQ.Open;
  try
    if LQ.Eof then Exit;
    LKind:= LQ.Fields[R_KIND].AsString;
    LClass:= LQ.Fields[R_CLASS].AsString;
    LEvent:= LQ.Fields[R_DFM_EVENT].AsString;
    LUi:= LQ.Fields[R_UI].AsString;
  finally
    LQ.Close;
  end;
  if (LEvent = '') and (LUi = '') and ((LClass = '') or not IsMainClass(LClass)) then Exit;
  var LWait: Boolean:= SameText(ASite.Op, 'WaitFor');
  { blocking-call-in-main-thread already reports this WaitFor: a form or frame method (not a destructor) of a
    form unit that does not also tear the receiver down. }
  var LFormMethod: Boolean:= (LClass <> '') and IsFormClass(LClass) and IsFormUnit(ASite.Path);
  if LWait and LFormMethod and not SameText(LKind, 'destructor') and not TornDown(ASite.RoutineId, ASite.Recv) then Exit;
  if (not LWait) and FreesItself(ASite.TypeLeaf) then Exit;
  var LSync: string:= SyncSite(ASite.TypeLeaf);
  if LSync = '' then Exit;
  var LBar: Integer:= LSync.LastIndexOf('|');
  AMsg:= Format(MSG_DEADLOCK, [ASite.Recv, ASite.Op, ASite.TypeLeaf, ExtractFileName(LSync.Substring(0, LBar)),
    StrToIntDef(LSync.Substring(LBar + 1), 0)]);
  Result:= True;
end;

function TRcbDeadlock.Run: TArray<TLintFinding>;
var
  LMsg: string;
begin
  Result:= nil;
  if (FStore = nil) or (FStore is not TSQLiteSymbolStore) then Exit;
  for var D: string in FStore.FindDescendantNames(ANCESTOR_THREAD) do FThreads.Add(LowerCase(D));
  if FThreads.Count = 0 then Exit;
  for var S: TRcbSite in ReadSites do
    if Judge(S, LMsg) then
    begin
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId:= RULE_WAITFOR_SYNCHRONIZE_DEADLOCK;
      F.Severity:= SEVERITY;
      F.Message:= LMsg;
      F.FilePath:= S.Path;
      F.FileId:= S.FileId;
      F.StartLine:= S.Line;
      F.EndLine:= S.Line;
      F.StartCol:= S.Col;
      F.EndCol:= if S.EndCol > S.Col then S.EndCol else S.Col + 1;
      F.SymbolName:= S.Recv;
      Result:= Result + [F];
    end;
end;

{ TRcbChecks }

class function TRcbChecks.Check(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore,
  ALibStore: ISymbolStore; AWantCfg, AWantCtor: Boolean): TArray<TLintFinding>;
begin
  var LRun: TRcbRun:= TRcbRun.Create(AFile, ASrc, AStore, ALibStore);
  try
    Result:= LRun.Run(ARoot, AWantCfg, AWantCtor);
  finally
    LRun.Free;
  end;
end;

class function TRcbChecks.CheckDeadlock(const AStore, ALibStore: ISymbolStore): TArray<TLintFinding>;
begin
  var LRun: TRcbDeadlock:= TRcbDeadlock.Create(AStore, ALibStore);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

{ TV165RCBRules }

class procedure TV165RCBRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_THREAD_CONFIGURED_AFTER_START, CATEGORY, SEVERITY, 'A member of a thread created ' +
    'running (Create(False)) is assigned after the Create -- Execute may already read it; create suspended, ' +
    'configure, then Start; needs an index for the TThread ancestry', True));
  ADecls.Add(V151Rule(RULE_THREAD_START_IN_CONSTRUCTOR, CATEGORY, SEVERITY, 'Start or Resume called inside a ' +
    'constructor of a TThread descendant -- Execute runs before a descendant''s constructor finishes; ' +
    'inherited Create(False) alone is safe (AfterConstruction starts it); needs an index', True));
  ADecls.Add(V151Rule(RULE_WAITFOR_SYNCHRONIZE_DEADLOCK, CATEGORY, SEVERITY, 'The main thread (form, frame or ' +
    'data module method, DFM event handler) calls WaitFor / Free / FreeAndNil / Destroy on a thread whose ' +
    'Execute reaches Synchronize over resolved calls -- deadlock; a WaitFor blocking-call-in-main-thread ' +
    'reports is left to it; lint-all only', False));
end;

class function TV165RCBRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LCfg: Boolean:= Enabled(RULE_THREAD_CONFIGURED_AFTER_START);
  var LCtor: Boolean:= Enabled(RULE_THREAD_START_IN_CONSTRUCTOR);
  if not (LCfg or LCtor) then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  Result:= TRcbChecks.Check(ACtx.Path, LParsed.Src, LParsed.Tree.RootNode, ACtx.Store, ACtx.LibStore, LCfg, LCtor);
end;

class function TV165RCBRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@ab19 -- REVIEWED 2026-12-02 v165 RC-B: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCBRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@2ea0 -- REVIEWED 2026-12-02 v165 RC-B: fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV165RCBRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not ((SameText(ACtx.NarrowRule, RULE_WAITFOR_SYNCHRONIZE_DEADLOCK)
    or ACtx.Cfg.IsEnabled(RULE_WAITFOR_SYNCHRONIZE_DEADLOCK)) and ACtx.Wants(RULE_WAITFOR_SYNCHRONIZE_DEADLOCK)) then
    Exit;
  Result:= TRcbChecks.CheckDeadlock(ACtx.Store, ACtx.LibStore);
end;

end.
