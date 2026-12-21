unit DRagLint.Index.AliasFacts;

/// <summary>1.69 EXT169-ALIAS (G-57): index-time ALIAS facts. For one routine, which of its class /
/// interface slots (local, parameter, Result, Self, field, unit global, one member level, allocation
/// site, call result) may hold the SAME instance -- may-alias sets, union-find over copies -- and what
/// happens to each set (to_intf, free, intf_nil, arg, recv, store_field, store_global, return), plus
/// the routine's depth-0 call summary (a parameter / Self is freed, stored, returned; Self escapes).</summary>
/// <remarks>
/// Design: C:\TEMP\claude\lanes\v168\EXT169-PREP\ALIAS-DESIGN.md (tables, semantics) and the lane's
/// build decisions C:\TEMP\claude\lanes\v169\EXT169-ALIAS\ALIAS-DESIGN.md (D1-D7).
/// Flow-insensitive, per routine, purely syntactic: ref kinds come from the declared type TEXT and the
/// types this file declares (D3); the reader decides reference counting. Calls never merge sets; a
/// call result is its own slot and an argument is an event (composition across routines is the
/// reader's job, through the callee's summary). `with` bodies and a program's main block emit
/// nothing; lambdas fold into the enclosing routine.
/// 1.69 EXT169-ALIAS2 (G-66 slice 2, rows only): recv events of obj local / param / alloc sets are kept
/// (R1), Self gets a depth-0 'escapes' summary (R2), and an alloc slot sits at its `Create` leaf (R3).
/// The unit registers the routine-facts hook 'alias-facts' in its initialization (D1); the hook
/// appends to TExtFileFacts.Alias* (EXT169-STORE), counted in Stats. DRAGLINT_NO_ALIAS=1 turns the hook off (gate A/B base, test-only).
/// This unit is under src\index, so the extractor version guard hashes it.
/// All .pas source: strict 7-bit ASCII, CRLF, no BOM.
/// </remarks>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Indexer,
  TreeSitter;

const
  /// <summary>Slot kinds (alias_slots.slot_kind).</summary>
  ALIAS_SLOT_LOCAL   = 'local';
  ALIAS_SLOT_PARAM   = 'param';
  ALIAS_SLOT_RESULT  = 'result';
  ALIAS_SLOT_SELF    = 'self';
  ALIAS_SLOT_FIELD   = 'field';
  ALIAS_SLOT_GLOBAL  = 'global';
  ALIAS_SLOT_MEMBER  = 'member';
  ALIAS_SLOT_ALLOC   = 'alloc';
  ALIAS_SLOT_CALLRES = 'callres';
  /// <summary>Reference kinds (ref_kind / via_kind).</summary>
  ALIAS_REF_OBJ   = 'obj';
  ALIAS_REF_INTF  = 'intf';
  ALIAS_REF_OTHER = 'other';
  /// <summary>Event kinds (alias_events.ev_kind).</summary>
  ALIAS_EV_TO_INTF      = 'to_intf';
  ALIAS_EV_FREE         = 'free';
  ALIAS_EV_INTF_NIL     = 'intf_nil';
  ALIAS_EV_ARG          = 'arg';
  ALIAS_EV_RECV         = 'recv';
  ALIAS_EV_STORE_FIELD  = 'store_field';
  ALIAS_EV_STORE_GLOBAL = 'store_global';
  ALIAS_EV_RETURN       = 'return';
  /// <summary>Summary effects (alias_summaries.effect).</summary>
  ALIAS_EFF_FREES       = 'frees';
  ALIAS_EFF_STORES_INTF = 'stores_intf';
  ALIAS_EFF_STORES_OBJ  = 'stores_obj';
  ALIAS_EFF_RETURNS     = 'returns';
  /// <summary>1.69 EXT169-ALIAS2 (G-66 slice 2, R2): Self leaves the method as a VALUE -- passed as an
  /// argument (target 'arg:&lt;callee leaf&gt;:&lt;k&gt;'), stored in a field ('field:F', also a member of
  /// another instance) or global ('global:G'), returned ('result', or 'param:k' for an out / var
  /// parameter). Emitted only for slot_kind 'self', beside the narrower effects that also apply.</summary>
  ALIAS_EFF_ESCAPES     = 'escapes';
  /// <summary>Per-routine caps (PREP design section 4); past a cap nothing more is added.</summary>
  ALIAS_SLOT_CAP  = 4000;
  ALIAS_EVENT_CAP = 8000;

type
  { TAliasSlotRow / TAliasEventRow / TAliasSummaryRow live in DRagLint.Core.Model (EXT169-STORE, D1). }

  /// <summary>The alias facts of one routine.</summary>
  TAliasRoutineRows = record
    /// <summary>The routine as the walker named it: unit name + '.' + header name (seam) or the
    /// indexer's QualifiedName (hook).</summary>
    QualifiedName: string;
    Slots    : TArray<TAliasSlotRow>;
    Events   : TArray<TAliasEventRow>;
    Summaries: TArray<TAliasSummaryRow>;
  end;

  /// <summary>Process-wide counters of the hook (gate proxy, DRAGLINT_PROFILE).</summary>
  TAliasStats = record
    Routines : Int64;
    Slots    : Int64;
    Events   : Int64;
    Summaries: Int64;
    CapHits  : Int64;
    Ticks    : Int64;
  end;

  /// <summary>Computes the alias facts of routines and registers the indexer hook.</summary>
  /// <remarks>
  /// Stateless apart from a per-thread cache of the current file's declared types and the
  /// atomic Stats counters; every method is a class method.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Index.AliasFacts.initialization (DRagLint.Index.AliasFacts.pas), DRagLint.Index.AliasFacts.TAliasFacts.RegisterHooks (DRagLint.Index.AliasFacts.pas)</para>
  /// <para>Used in units: DRagLint.Index.AliasFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAliasFacts = class
    public
      /// <summary>The alias facts of one routine body.</summary>
      /// <param name="AQualifiedName">Name copied into the result (rows carry ASymbolId).</param>
      /// <param name="ASymbolId">symbols.id of the routine (0 in the test seam).</param>
      /// <param name="AProc">The routine's defProc node.</param>
      /// <param name="ASrc">The UTF-8 bytes the tree indexes into.</param>
      /// <param name="AFilePath">Key of the per-thread declared-types cache ('' = no cache).</param>
      /// <returns>Slots, events (volume filter D5 applied) and depth-0 summaries; empty arrays when
      /// the routine has no class / interface slot or AProc is not a defProc with a body.</returns>
      /// <remarks>
      /// Never raises: an exception inside the walk gives empty rows and a one-line stderr
      /// note -- silence over a wrong claim; the file tx is not rolled back for it.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.AliasFacts.TAliasFacts.IndexHook (DRagLint.Index.AliasFacts.pas)</para>
      /// <para>Calls: Default, DRagLint.Index.AliasFacts.RootOf, DRagLint.Index.AliasFacts.RunOne, DRagLint.Index.AliasFacts.TFileTypes.Create, System.SysUtils.FreeAndNil, System.SysUtils.IntToStr/1, TreeSitter.TTSNodeHelper.IsNull</para>
      /// <para>Returns: RunOne(AQualifiedName, ASymbolId, AProc, ASrc, Types)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.AliasFacts.RootOf"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.RunOne"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TFileTypes.Create"/>
      /// <seealso cref="System.SysUtils.FreeAndNil"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CollectRoutine(const AQualifiedName: string; ASymbolId: Int64; const AProc: TTSNode;
        const ASrc: TBytes; const AFilePath: string): TAliasRoutineRows; static;
      /// <summary>Test seam and gate proxy (D6): the alias facts of EVERY routine body in a parsed
      /// unit, in source order.</summary>
      /// <param name="ARoot">The tree's root node.</param>
      /// <param name="ASrc">The UTF-8 bytes the tree indexes into.</param>
      /// <param name="AUnitName">Prefix of every QualifiedName ('uAlias' gives 'uAlias.THolder.Keep').</param>
      /// <returns>One entry per defProc with a body (nested routines included).</returns>
      /// <remarks>
      /// Same collector as the hook; touches no DB and no global state but Stats.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Index.AliasFacts.TAliasFacts.CollectTree.Visit, DRagLint.Index.AliasFacts.TFileTypes.Create, NodeText, RunOne, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, Trim</para>
      /// <para>Returns: Acc.ToArray</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.CollectTree.Visit"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TFileTypes.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.CollectRoutine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function CollectTree(const ARoot: TTSNode; const ASrc: TBytes;
        const AUnitName: string): TArray<TAliasRoutineRows>; static;
      /// <summary>The routine-facts hook (registered as 'alias-facts').</summary>
      /// <param name="ACtx">The routine as the indexer hands it to every hook.</param>
      /// <param name="AFlows">Not changed.</param>
      /// <param name="AFacts">Receives the routine's rows (AliasSlots / AliasEvents / AliasSummaries, D1).</param>
      /// <remarks>
      /// Returns at once for a main block or when DRAGLINT_NO_ALIAS=1.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.AliasFacts.TAliasFacts.RegisterHooks (DRagLint.Index.AliasFacts.pas)</para>
      /// <para>Calls: DRagLint.Index.AliasFacts.TAliasFacts.CollectRoutine, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.CollectRoutine"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.CollectTree"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.RegisterHooks"/>
      /// <seealso cref="DRagLint.Index.AliasFacts.TAliasFacts.Stats"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure IndexHook(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>;
        var AFacts: TExtFileFacts); static;
      /// <summary>The counters so far (all threads).</summary>
      /// <returns>A snapshot of the counters.</returns>
      class function Stats: TAliasStats; static;
      /// <summary>Registers IndexHook with the indexer; idempotent; called from initialization.</summary>
      class procedure RegisterHooks; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Diagnostics,
  DRagLint.Core.Encoding,
  DRagLint.Analysis.Flow.Lattices;

const
  HOOK_NAME   = 'alias-facts';
  ENV_NO_ALIAS = 'DRAGLINT_NO_ALIAS';
  NT_IDENT    = 'identifier';
  NT_DOT      = 'exprDot';
  NT_CALL     = 'exprCall';
  NT_PARENS   = 'exprParens';
  NT_BINARY   = 'exprBinary';
  NT_ASSIGN   = 'assignment';
  NT_DEFPROC  = 'defProc';
  NT_WITH     = 'with';
  NT_COMMENT  = 'comment';
  NT_VARASSIGNDEF = 'varAssignDef';
  NT_DECLTYPE = 'declType';
  NT_TYPE     = 'type';
  NT_DECLCLASS = 'declClass';
  NT_DECLINTF = 'declIntf';
  NT_DECLFIELD = 'declField';
  NT_DECLVARS = 'declVars';
  NT_DECLVAR  = 'declVar';
  VALUE_CLASS_KEYWORDS: array[0..2] of string = ('kRecord', 'kObject', 'kOf');
  LIT_NIL     = 'nil';
  NT_KAS      = 'kAs';
  NT_KNIL     = 'kNil';
  FLD_LHS = 'lhs';
  FLD_RHS = 'rhs';
  FLD_ENTITY = 'entity';
  FLD_ARGS = 'args';
  FLD_HEADER = 'header';
  FLD_NAME = 'name';
  FLD_TYPE = 'type';
  FLD_BODY = 'body';
  FLD_OPERATOR = 'operator';
  KIND_NONE = '';
  MEM_SELF = 'self';
  MEM_CREATE = 'create';
  MEM_FREEANDNIL = 'freeandnil';
  MEM_SUPPORTS = 'supports';
  SUPPORTS_ARGS = 3;
  SUPPORTS_OUT = 2;
  CAST_ARGS = 1;
  NAME_SEP = '.';
  KEY_SEP = ':';
  GENERIC_OPEN = '<';
  MIN_TYPE_NAME = 2;
  { node types whose children run under a condition (event / summary Cond) }
  COND_NODES: array[0..7] of string = ('if', 'case', 'while', 'repeat', 'for', 'foreach', 'except', 'exceptionHandler');
  FREE_MEMBERS: array[0..2] of string = ('free', 'destroy', 'disposeof');
  OTHER_TYPES: array[0..3] of string = ('pointer', 'variant', 'olevariant', 'tvarrec');
  { T-prefixed value types of the RTL that must never become an 'obj' slot }
  VALUE_TYPES: array[0..27] of string = ('tdatetime', 'tdate', 'ttime', 'tbytes', 'tguid', 'tpoint', 'trect',
    'tsize', 'tvalue', 'tarray', 'tcolor', 'tfilename', 'tcaption', 'tstringdynarray', 'tintegerdynarray',
    'tsmallpoint', 'tpointf', 'trectf', 'tmethod', 'tformatsettings', 'tsearchrec', 'ttimestamp',
    'tsysteminfo', 'tsystemtime', 'tfiletime', 'tmsg', 'tmessage', 'tnotifyevent');

type
  TDecl = record
    Name    : string;
    TypeText: string;
    Line    : Integer;
    Col     : Integer;
  end;

  { The types, class fields and unit globals ONE file declares (built once per file per thread). }
  TFileTypes = class
  strict private
    FKinds  : TDictionary<string, string>;            { lower type name -> obj / intf / '' }
    FFields : TObjectDictionary<string, TDictionary<string, TDecl>>; { lower class -> lower field -> decl }
    FGlobals: TDictionary<string, TDecl>;
    FSrc    : TBytes;
    procedure AddNames(const ADecl: TTSNode; const ATarget: TDictionary<string, TDecl>);
    procedure ScanType(const ANode: TTSNode);
    procedure Scan(const ARoot: TTSNode);
  public
    /// file path + ':' + byte length of the file these types belong to ('' = never reused)
    Key: string;
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes);
    destructor Destroy; override;
    function RefKindOf(const ATypeText: string): string;
    function ClassKind(const AClassName: string): string;
    function FieldOf(const AClassName, ALowerName: string; out ADecl: TDecl): Boolean;
    function GlobalOf(const ALowerName: string; out ADecl: TDecl): Boolean;
  end;

  TSlot = record
    Kind, Name: string;
    Index: Integer;
    RefKind, TypeText: string;
    Line, Col: Integer;
  end;

  TEv = record
    Slot: Integer;
    Kind, Via: string;
    Line, Col: Integer;
    Callee: string;
    ArgIndex: Integer;
    Cond: Boolean;
  end;

  { One routine's walk. }
  TAliasWalk = class  // dl:ok high-response@18ee -- REVIEWED 2026-12-12 FIX-INT1: one tree walk over every statement / expression shape the G-57 alias facts read; splitting it would pass the walk state between classes without making a shape easier to test (each is covered in DLTester v169alias)

  strict private
    FSrc     : TBytes;
    FTypes   : TFileTypes;
    FVars    : TRoutineVarTable;
    FClass   : string;  { owning class from the header name, '' = plain routine }
    FSlots   : TList<TSlot>;
    FParent  : TList<Integer>;
    FKeys    : TDictionary<string, Integer>;
    FEvents  : TList<TEv>;
    FParamIdx: TArray<Integer>;
    FCapHit  : Boolean;
    function Text(const ANode: TTSNode): string;
    class function LineOf(const ANode: TTSNode): Integer; static;
    function ColOf(const ANode: TTSNode): Integer;
    function FindSet(ASlot: Integer): Integer;
    procedure Union(A, B: Integer);
    function AddSlot(const AKey, AKind, AName: string; AIndex: Integer; const ARefKind, ATypeText: string;
      ALine, ACol: Integer): Integer;
    procedure AddEvent(ASlot: Integer; const AKind, AVia: string; const AAt: TTSNode; const ACallee: string;
      AArgIndex: Integer; ACond: Boolean);
    function Strip(const ANode: TTSNode): TTSNode;
    function LooksLikeTypeName(const AName: string): Boolean;
    function IdentSlot(const ANode: TTSNode): Integer;
    function FieldSlot(const ANameNode: TTSNode): Integer;
    function SelfSlot(const AAt: TTSNode): Integer;
    function ValueSlot(const ANode: TTSNode; AAllowMember: Boolean): Integer;
    function AllocSlot(const ANode: TTSNode): Integer;
    function CallResSlot(const ANode: TTSNode; const ARefKind: string): Integer;
    class function IsFreeMember(const ALowerName: string): Boolean; static;
    procedure DoAssign(const ANode: TTSNode; ACond: Boolean);
    procedure DoCall(const ANode: TTSNode; ACond: Boolean);
    procedure DoDot(const ANode: TTSNode; ACond: Boolean);
    procedure Walk(const ANode: TTSNode; ACond: Boolean);
  public
    constructor Create(const AProc: TTSNode; const ASrc: TBytes; ATypes: TFileTypes);
    destructor Destroy; override;
    procedure Run(const ABody: TTSNode);
    function Rows(ASymbolId: Int64): TAliasRoutineRows;
    property CapHit: Boolean read FCapHit;
  end;

var
  GRegistered: Boolean;
  GStats: TAliasStats;

threadvar
  TCacheTypes: TFileTypes; { the file key lives in the object: a managed threadvar would leak }

function InArr(const AValue: string; const AArr: array of string): Boolean;
var
  S: string;
begin
  for S in AArr do
    if S = AValue then Exit(True);
  Result:= False;
end;

function NodeText(const ANode: TTSNode; const ASrc: TBytes): string;
var
  S, L: Integer;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  S:= Integer(ANode.StartByte);
  L:= Integer(ANode.EndByte) - S;
  if (L <= 0) or (S < 0) or (S + L > Length(ASrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(ASrc, S, L);
end;

{ 'System.Classes.TList<T>' -> 'tlist' }
function BaseTypeName(const ATypeText: string): string;
var
  P: Integer;
begin
  Result:= Trim(ATypeText);
  P:= Pos(GENERIC_OPEN, Result);
  if P > 0 then Result:= Copy(Result, 1, P - 1);
  P:= LastDelimiter(NAME_SEP, Result);
  if P > 0 then Result:= Copy(Result, P + 1, MaxInt);
  Result:= LowerCase(Trim(Result));
end;

function SameSpan(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

function IsUpper(const AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z']);
end;

{ ---- TFileTypes ---- }

constructor TFileTypes.Create(const ARoot: TTSNode; const ASrc: TBytes);
begin
  inherited Create;
  FSrc:= ASrc;
  FKinds:= TDictionary<string, string>.Create;
  FFields:= TObjectDictionary<string, TDictionary<string, TDecl>>.Create([doOwnsValues]);
  FGlobals:= TDictionary<string, TDecl>.Create;
  Scan(ARoot);
end;

destructor TFileTypes.Destroy;
begin
  FGlobals.Free;
  FFields.Free;
  FKinds.Free;
  inherited;
end;

procedure TFileTypes.AddNames(const ADecl: TTSNode; const ATarget: TDictionary<string, TDecl>);
var
  I, Limit: Integer;
  TypeNode, C: TTSNode;
  D: TDecl;
begin
  TypeNode:= ADecl.ChildByField(FLD_TYPE);
  Limit:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
  D.TypeText:= if TypeNode.IsNull then '' else Trim(NodeText(TypeNode, FSrc));
  for I:= 0 to ADecl.NamedChildCount - 1 do
  begin
    C:= ADecl.NamedChild(I);
    if (C.NodeType <> NT_IDENT) or (Integer(C.StartByte) >= Limit) then Continue;
    D.Name:= NodeText(C, FSrc);
    D.Line:= Integer(C.StartPoint.Row) + 1;
    D.Col:= Utf8ByteColToCharCol(FSrc, C.StartByte, C.StartPoint.Column) + 1;
    ATarget.AddOrSetValue(LowerCase(D.Name), D);
  end;
end;

procedure TFileTypes.ScanType(const ANode: TTSNode);
var
  NameN, C: TTSNode;
  I, J: Integer;
  LName, Kind: string;
  Fields: TDictionary<string, TDecl>;

  procedure CollectFields(const AN: TTSNode);
  var
    K: Integer;
  begin
    if AN.IsNull then Exit;
    if AN.NodeType = NT_DECLTYPE then Exit; { a nested type has its own fields }
    if AN.NodeType = NT_DECLFIELD then AddNames(AN, Fields);
    for K:= 0 to AN.NamedChildCount - 1 do CollectFields(AN.NamedChild(K));
  end;

begin
  NameN:= ANode.ChildByField(FLD_NAME);
  if NameN.IsNull then Exit;
  LName:= BaseTypeName(NodeText(NameN, FSrc));
  Kind:= KIND_NONE;
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    C:= ANode.NamedChild(I);
    { probed: declType name: .. type: (declIntf ..) | type: (type (declClass ..)) }
    if (C.NodeType = NT_TYPE) and (C.NamedChildCount > 0) then C:= C.NamedChild(0);
    if C.NodeType = NT_DECLINTF then Kind:= ALIAS_REF_INTF
    else if C.NodeType = NT_DECLCLASS then
    begin
      Kind:= ALIAS_REF_OBJ;
      for J:= 0 to C.ChildCount - 1 do
        if InArr(C.Child(J).NodeType, VALUE_CLASS_KEYWORDS) then Kind:= KIND_NONE; { record / object / class of }
      if Kind = ALIAS_REF_OBJ then
      begin
        Fields:= TDictionary<string, TDecl>.Create;
        FFields.AddOrSetValue(LName, Fields);
        for J:= 0 to C.NamedChildCount - 1 do CollectFields(C.NamedChild(J));
      end;
    end
    else Continue;
    Break;
  end;
  FKinds.AddOrSetValue(LName, Kind);
end;

{ One cursor walk of the whole file comparing node symbols, pre-order (1.69 PERF-INDEX3: NamedChild(I)
  restarts at the first child, so the indexed walk was quadratic on a wide node). }
procedure TFileTypes.Scan(const ARoot: TTSNode);
var
  Cursor: TTSTreeCursor;
  DeclType, DeclVars, DefProc: TSSymbol;

  procedure Visit(AInRoutine: Boolean);
  var
    Node, C: TTSNode;
    Sym: TSSymbol;
    I: Integer;
  begin
    Node:= Cursor.CurrentNode;
    Sym:= Node.Symbol;
    if Sym = DeclType then ScanType(Node)
    else if (Sym = DeclVars) and not AInRoutine then
    begin
      for I:= 0 to Node.NamedChildCount - 1 do
      begin
        C:= Node.NamedChild(I);
        if C.NodeType = NT_DECLVAR then AddNames(C, FGlobals);
      end;
      Exit;
    end;
    if not Cursor.GotoFirstChild then Exit;
    repeat
      Visit(AInRoutine or (Sym = DefProc));
    until not Cursor.GotoNextSibling;
    Cursor.GotoParent;
  end;

begin
  if ARoot.IsNull then Exit;
  DeclType:= ARoot.Language.SymbolForName[NT_DECLTYPE, True];
  DeclVars:= ARoot.Language.SymbolForName[NT_DECLVARS, True];
  DefProc := ARoot.Language.SymbolForName[NT_DEFPROC, True];
  Cursor:= TTSTreeCursor.Create(ARoot);
  try
    Visit(False);
  finally
    Cursor.Free;
  end;
end;

function TFileTypes.RefKindOf(const ATypeText: string): string;  // dl:ok too-many-exit-points@2e15 -- REVIEWED 2026-12-10 EXT169-ALIAS: one guard clause per type class (D3), in priority order
var
  T, B: string;
begin
  T:= Trim(ATypeText);
  if T = '' then Exit(KIND_NONE);
  B:= BaseTypeName(T);
  if FKinds.TryGetValue(B, Result) then Exit;
  if InArr(B, OTHER_TYPES) then Exit(ALIAS_REF_OTHER);
  if InArr(B, VALUE_TYPES) then Exit(KIND_NONE);
  { array of, ^T, set of, procedure / function / reference types, strings, scalars }
  if (Length(B) < MIN_TYPE_NAME) or B.Contains(' ') or T.Contains('^') then Exit(KIND_NONE);
  { Delphi naming: IFoo = interface, TFoo = class (records / enums of OTHER units are the D3 limit) }
  var BN: string:= Copy(T, 1, Pos(GENERIC_OPEN, T + GENERIC_OPEN) - 1);
  BN:= Trim(Copy(BN, LastDelimiter(NAME_SEP, BN) + 1, MaxInt));
  if (Length(BN) >= MIN_TYPE_NAME) and IsUpper(BN[2]) then
  begin
    if BN[1] = 'I' then Exit(ALIAS_REF_INTF);
    if BN[1] = 'T' then Exit(ALIAS_REF_OBJ);
  end;
  Result:= KIND_NONE;
end;

function TFileTypes.ClassKind(const AClassName: string): string;
begin
  if not FKinds.TryGetValue(BaseTypeName(AClassName), Result) then Result:= ALIAS_REF_OBJ;
end;

function TFileTypes.FieldOf(const AClassName, ALowerName: string; out ADecl: TDecl): Boolean;
var
  Fields: TDictionary<string, TDecl>;
begin
  Result:= FFields.TryGetValue(BaseTypeName(AClassName), Fields) and Fields.TryGetValue(ALowerName, ADecl);
end;

function TFileTypes.GlobalOf(const ALowerName: string; out ADecl: TDecl): Boolean;
begin
  Result:= FGlobals.TryGetValue(ALowerName, ADecl);
end;

{ ---- TAliasWalk ---- }

constructor TAliasWalk.Create(const AProc: TTSNode; const ASrc: TBytes; ATypes: TFileTypes);
var
  Header, NameN: TTSNode;
  N: string;
  P, I, PCount: Integer;
  RV: TRoutineVar;
begin
  inherited Create;
  FSrc:= ASrc;
  FTypes:= ATypes;
  FSlots:= TList<TSlot>.Create;
  FParent:= TList<Integer>.Create;
  FKeys:= TDictionary<string, Integer>.Create;
  FEvents:= TList<TEv>.Create;
  FVars:= TRoutineVarTable.Build(AProc, ASrc);
  { declared parameter position of every var slot (Self excluded, as data_flows.src_index) }
  SetLength(FParamIdx, FVars.Count);
  PCount:= 0;
  for I:= 0 to FVars.Count - 1 do
  begin
    RV:= FVars.Get(I);
    FParamIdx[I]:= -1;
    if RV.Kind in [vkParamVar, vkParamOut, vkParamConst, vkParamValue] then
    begin
      FParamIdx[I]:= PCount;
      Inc(PCount);
    end;
  end;
  Header:= AProc.ChildByField(FLD_HEADER);
  NameN:= if Header.IsNull then Default(TTSNode) else Header.ChildByField(FLD_NAME);
  N:= Trim(NodeText(NameN, ASrc));
  P:= LastDelimiter(NAME_SEP, N);
  FClass:= if P > 0 then Copy(N, 1, P - 1) else '';
end;

destructor TAliasWalk.Destroy;
begin
  FVars.Free;
  FEvents.Free;
  FKeys.Free;
  FParent.Free;
  FSlots.Free;
  inherited;
end;

function TAliasWalk.Text(const ANode: TTSNode): string;
begin
  Result:= NodeText(ANode, FSrc);
end;

class function TAliasWalk.LineOf(const ANode: TTSNode): Integer;
begin
  Result:= Integer(ANode.StartPoint.Row) + 1;
end;

function TAliasWalk.ColOf(const ANode: TTSNode): Integer;
begin
  Result:= Utf8ByteColToCharCol(FSrc, ANode.StartByte, ANode.StartPoint.Column) + 1;
end;

function TAliasWalk.FindSet(ASlot: Integer): Integer;
begin
  Result:= ASlot;
  while FParent[Result] <> Result do Result:= FParent[Result];
  { path halving is not needed at these sizes; keep the walk deterministic and simple }
end;

procedure TAliasWalk.Union(A, B: Integer);
var
  RA, RB: Integer;
begin
  if (A < 0) or (B < 0) then Exit;
  RA:= FindSet(A);
  RB:= FindSet(B);
  if RA = RB then Exit;
  { the older slot stays the root: set numbering follows first appearance }
  if RA < RB then FParent[RB]:= RA else FParent[RA]:= RB;
end;

function TAliasWalk.AddSlot(const AKey, AKind, AName: string; AIndex: Integer; const ARefKind, ATypeText: string;  // dl:ok too-many-parameters@d1bd -- REVIEWED 2026-12-10 EXT169-ALIAS: one parameter per alias_slots column; a record would only be filled field by field at every call
  ALine, ACol: Integer): Integer;
var
  S: TSlot;
begin
  if FKeys.TryGetValue(AKey, Result) then Exit;
  if FSlots.Count >= ALIAS_SLOT_CAP then
  begin
    FCapHit:= True;
    Exit(-1);
  end;
  S.Kind:= AKind;
  S.Name:= AName;
  S.Index:= AIndex;
  S.RefKind:= ARefKind;
  S.TypeText:= ATypeText;
  S.Line:= ALine;
  S.Col:= ACol;
  Result:= Integer(FSlots.Add(S)); // below ALIAS_SLOT_CAP, checked above  // dl:ok nativeint-truncation@d607 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a slot index, kept below ALIAS_SLOT_CAP (4000) by the check above
  FParent.Add(Result);
  FKeys.Add(AKey, Result);
end;

procedure TAliasWalk.AddEvent(ASlot: Integer; const AKind, AVia: string; const AAt: TTSNode; const ACallee: string;
  AArgIndex: Integer; ACond: Boolean);
var
  E: TEv;
begin
  if (ASlot < 0) or AAt.IsNull then Exit;
  if FEvents.Count >= ALIAS_EVENT_CAP then
  begin
    FCapHit:= True;
    Exit;
  end;
  E.Slot:= ASlot;
  E.Kind:= AKind;
  E.Via:= AVia;
  E.Line:= LineOf(AAt);
  E.Col:= ColOf(AAt);
  E.Callee:= ACallee;
  E.ArgIndex:= AArgIndex;
  E.Cond:= ACond;
  FEvents.Add(E);
end;

function TAliasWalk.LooksLikeTypeName(const AName: string): Boolean;
var
  K: string;
begin
  K:= FTypes.RefKindOf(AName);
  Result:= (K = ALIAS_REF_OBJ) or (K = ALIAS_REF_INTF);
end;

{ parentheses, `X as T` and a hard cast `T(X)` / `I(X)` keep the instance }
function TAliasWalk.Strip(const ANode: TTSNode): TTSNode;
var
  Op, Ent, Args: TTSNode;
begin
  Result:= ANode;
  while not Result.IsNull do
  begin
    if Result.NodeType = NT_PARENS then Result:= Result.NamedChild(0)
    else if Result.NodeType = NT_BINARY then
    begin
      Op:= Result.ChildByField(FLD_OPERATOR);
      if Op.IsNull or (Op.NodeType <> NT_KAS) then Exit;
      Result:= Result.ChildByField(FLD_LHS);
    end
    else if Result.NodeType = NT_CALL then
    begin
      Ent:= Result.ChildByField(FLD_ENTITY);
      Args:= Result.ChildByField(FLD_ARGS);
      if Ent.IsNull or (Ent.NodeType <> NT_IDENT) or Args.IsNull or (Args.NamedChildCount <> CAST_ARGS) then Exit;
      if (IdentSlot(Ent) >= 0) or not LooksLikeTypeName(Text(Ent)) then Exit;
      Result:= Args.NamedChild(0);
    end
    else Exit;
  end;
end;

function TAliasWalk.SelfSlot(const AAt: TTSNode): Integer;
var
  K: string;
begin
  if FClass = '' then Exit(-1);
  K:= FTypes.ClassKind(FClass);
  if K = KIND_NONE then Exit(-1);
  Result:= AddSlot(ALIAS_SLOT_SELF, ALIAS_SLOT_SELF, 'Self', -1, K, FClass, LineOf(AAt), ColOf(AAt));
end;

function TAliasWalk.FieldSlot(const ANameNode: TTSNode): Integer;
var
  D: TDecl;
  K: string;
begin
  if (FClass = '') or not FTypes.FieldOf(FClass, LowerCase(Text(ANameNode)), D) then Exit(-1);
  K:= FTypes.RefKindOf(D.TypeText);
  if K = KIND_NONE then Exit(-1);
  Result:= AddSlot('f' + KEY_SEP + LowerCase(D.Name), ALIAS_SLOT_FIELD, D.Name, -1, K, D.TypeText, D.Line, D.Col);
end;

function TAliasWalk.IdentSlot(const ANode: TTSNode): Integer;  // dl:ok too-many-exit-points@0fac -- REVIEWED 2026-12-10 EXT169-ALIAS: one exit per slot kind (Self, Result, local, param, field, global)
var
  LName, K: string;
  Idx: Integer;
  RV: TRoutineVar;
  D: TDecl;
begin
  Result:= -1;
  if ANode.IsNull or (ANode.NodeType <> NT_IDENT) then Exit;
  LName:= LowerCase(Text(ANode));
  if LName = MEM_SELF then Exit(SelfSlot(ANode));
  Idx:= FVars.IndexOfAt(LName, Integer(ANode.StartByte));
  if Idx >= 0 then
  begin
    RV:= FVars.Get(Idx);
    K:= FTypes.RefKindOf(RV.TypeText);
    if K = KIND_NONE then Exit;
    if RV.Kind = vkResult then
      Exit(AddSlot('v' + KEY_SEP + IntToStr(Idx), ALIAS_SLOT_RESULT, 'Result', -1, K, RV.TypeText, RV.DeclLine, RV.DeclCol));
    if RV.Kind = vkLocal then
      Exit(AddSlot('v' + KEY_SEP + IntToStr(Idx), ALIAS_SLOT_LOCAL, RV.Display, -1, K, RV.TypeText, RV.DeclLine, RV.DeclCol));
    Exit(AddSlot('v' + KEY_SEP + IntToStr(Idx), ALIAS_SLOT_PARAM, RV.Display, FParamIdx[Idx], K, RV.TypeText,
      RV.DeclLine, RV.DeclCol));
  end;
  Result:= FieldSlot(ANode);
  if Result >= 0 then Exit;
  if FTypes.GlobalOf(LName, D) then
  begin
    K:= FTypes.RefKindOf(D.TypeText);
    if K <> KIND_NONE then
      Result:= AddSlot('g' + KEY_SEP + LName, ALIAS_SLOT_GLOBAL, D.Name, -1, K, D.TypeText, D.Line, D.Col);
  end;
end;

function TAliasWalk.ValueSlot(const ANode: TTSNode; AAllowMember: Boolean): Integer;  // dl:ok too-many-exit-points@17e3 -- REVIEWED 2026-12-10 EXT169-ALIAS: guard clauses over the expression shapes that name a slot
var
  N, L, R: TTSNode;
  Recv: Integer;
begin
  N:= Strip(ANode);
  Result:= -1;
  if N.IsNull then Exit;
  if N.NodeType = NT_IDENT then Exit(IdentSlot(N));
  if N.NodeType <> NT_DOT then Exit;
  L:= N.ChildByField(FLD_LHS);
  R:= N.ChildByField(FLD_RHS);
  if L.IsNull or R.IsNull or (R.NodeType <> NT_IDENT) or (L.NodeType <> NT_IDENT) then Exit;
  if SameText(Text(L), MEM_SELF) then Exit(FieldSlot(R));
  if not AAllowMember then Exit;
  Recv:= IdentSlot(L);
  if (Recv < 0) or (FSlots[Recv].Kind = ALIAS_SLOT_SELF) then Exit;
  Result:= AddSlot('m' + KEY_SEP + LowerCase(Text(L)) + NAME_SEP + LowerCase(Text(R)), ALIAS_SLOT_MEMBER,
    Text(L) + NAME_SEP + Text(R), -1, ALIAS_REF_OTHER, '', LineOf(N), ColOf(N));
end;

{ `TFoo.Create` / `TFoo.Create(..)` with a receiver that is no slot: an allocation site. The slot sits at
  the `Create` leaf (1.69 EXT169-ALIAS2, R3): that is where the constructor's call ref and its call_edges
  row are, so a reader joins alias_slots (line, col) to refs (start_line, start_col) to find the ctor. }
function TAliasWalk.AllocSlot(const ANode: TTSNode): Integer;
var
  N, D, L, R: TTSNode;
begin
  Result:= -1;
  N:= Strip(ANode);
  if N.IsNull then Exit;
  D:= if N.NodeType = NT_CALL then N.ChildByField(FLD_ENTITY) else N;
  if D.IsNull or (D.NodeType <> NT_DOT) then Exit;
  L:= D.ChildByField(FLD_LHS);
  R:= D.ChildByField(FLD_RHS);
  if L.IsNull or R.IsNull or not SameText(Text(R), MEM_CREATE) then Exit;
  if (L.NodeType = NT_IDENT) and (IdentSlot(L) >= 0) then Exit; { X.Create on an instance: a call }
  Result:= AddSlot('a' + KEY_SEP + IntToStr(LineOf(R)) + KEY_SEP + IntToStr(ColOf(R)), ALIAS_SLOT_ALLOC,
    Trim(Text(L)), -1, ALIAS_REF_OBJ, Trim(Text(L)), LineOf(R), ColOf(R));
end;

function TAliasWalk.CallResSlot(const ANode: TTSNode; const ARefKind: string): Integer;
var
  N, Leaf: TTSNode;
begin
  Result:= -1;
  N:= Strip(ANode);
  if N.IsNull then Exit;
  Leaf:= N;
  if Leaf.NodeType = NT_CALL then Leaf:= Leaf.ChildByField(FLD_ENTITY);
  if (not Leaf.IsNull) and (Leaf.NodeType = NT_DOT) then Leaf:= Leaf.ChildByField(FLD_RHS);
  if Leaf.IsNull or (Leaf.NodeType <> NT_IDENT) then Exit;
  { a bare identifier is a call only when it is no slot (a parameterless function) }
  if (N.NodeType = NT_IDENT) and (IdentSlot(N) >= 0) then Exit;
  Result:= AddSlot('c' + KEY_SEP + IntToStr(LineOf(Leaf)) + KEY_SEP + IntToStr(ColOf(Leaf)), ALIAS_SLOT_CALLRES,
    Text(Leaf), -1, ARefKind, '', LineOf(Leaf), ColOf(Leaf));
end;

class function TAliasWalk.IsFreeMember(const ALowerName: string): Boolean;
begin
  Result:= InArr(ALowerName, FREE_MEMBERS);
end;

procedure TAliasWalk.DoAssign(const ANode: TTSNode; ACond: Boolean);
var
  L, R, LT, RecvN: TTSNode;
  Dst, Src, Recv: Integer;
  DstSlot: TSlot;
  RV: TRoutineVar;
  Idx: Integer;
begin
  L:= ANode.ChildByField(FLD_LHS);
  R:= ANode.ChildByField(FLD_RHS);
  if L.IsNull or R.IsNull then Exit;
  LT:= if L.NodeType = NT_VARASSIGNDEF then L.ChildByField(FLD_NAME) else L;
  Dst:= ValueSlot(LT, True);
  { a member write `X.F := ..`: X receives a member access }
  if (not LT.IsNull) and (LT.NodeType = NT_DOT) then
  begin
    RecvN:= LT.ChildByField(FLD_LHS);
    Recv:= if (not RecvN.IsNull) and not SameText(Text(RecvN), MEM_SELF) then IdentSlot(RecvN) else -1;
    if Recv >= 0 then AddEvent(Recv, ALIAS_EV_RECV, FSlots[Recv].RefKind, LT.ChildByField(FLD_RHS),
      Text(LT.ChildByField(FLD_RHS)), -1, ACond);
  end;
  if Dst < 0 then Exit;
  DstSlot:= FSlots[Dst];
  if (Strip(R).NodeType = NT_KNIL) or SameText(Trim(Text(Strip(R))), LIT_NIL) then
  begin
    if DstSlot.RefKind = ALIAS_REF_INTF then AddEvent(Dst, ALIAS_EV_INTF_NIL, ALIAS_REF_INTF, LT, '', -1, ACond);
    Exit;
  end;
  Src:= AllocSlot(R);
  if Src < 0 then Src:= ValueSlot(R, True);
  if Src < 0 then Src:= CallResSlot(R, DstSlot.RefKind);
  if Src < 0 then Exit;
  Union(Dst, Src);
  if (DstSlot.RefKind = ALIAS_REF_INTF) and (FSlots[Src].RefKind = ALIAS_REF_OBJ) then
    AddEvent(Src, ALIAS_EV_TO_INTF, ALIAS_REF_OBJ, LT, '', -1, ACond);
  if (DstSlot.Kind = ALIAS_SLOT_FIELD) or (DstSlot.Kind = ALIAS_SLOT_MEMBER) then
    AddEvent(Src, ALIAS_EV_STORE_FIELD, DstSlot.RefKind, LT, DstSlot.Name, -1, ACond)
  else if DstSlot.Kind = ALIAS_SLOT_GLOBAL then
    AddEvent(Src, ALIAS_EV_STORE_GLOBAL, DstSlot.RefKind, LT, DstSlot.Name, -1, ACond)
  else if DstSlot.Kind = ALIAS_SLOT_RESULT then
    AddEvent(Src, ALIAS_EV_RETURN, DstSlot.RefKind, LT, ALIAS_SLOT_RESULT, -1, ACond)
  else if DstSlot.Kind = ALIAS_SLOT_PARAM then
  begin
    Idx:= FVars.IndexOfAt(LowerCase(Text(LT)), Integer(LT.StartByte));
    if Idx >= 0 then
    begin
      RV:= FVars.Get(Idx);
      if RV.Kind in [vkParamVar, vkParamOut] then
        AddEvent(Src, ALIAS_EV_RETURN, DstSlot.RefKind, LT, ALIAS_SLOT_PARAM + KEY_SEP + IntToStr(DstSlot.Index), -1, ACond);
    end;
  end;
end;

procedure TAliasWalk.DoCall(const ANode: TTSNode; ACond: Boolean);  // dl:ok too-many-exit-points@32a5 -- REVIEWED 2026-12-10 EXT169-ALIAS: cast, FreeAndNil and Supports each end the call's handling
var
  Ent, Args, LeafN, RecvN, A: TTSNode;
  Leaf: string;
  I, K, S, S2, Recv: Integer;
begin
  Ent:= ANode.ChildByField(FLD_ENTITY);
  Args:= ANode.ChildByField(FLD_ARGS);
  if Ent.IsNull then Exit;
  RecvN:= Default(TTSNode);
  if Ent.NodeType = NT_IDENT then LeafN:= Ent
  else if Ent.NodeType = NT_DOT then
  begin
    LeafN:= Ent.ChildByField(FLD_RHS);
    RecvN:= Ent.ChildByField(FLD_LHS);
  end
  else Exit;
  if LeafN.IsNull then Exit;
  Leaf:= Text(LeafN);
  { a hard cast T(X) is a copy, not a call }
  if RecvN.IsNull and (not Args.IsNull) and (Args.NamedChildCount = CAST_ARGS) and (IdentSlot(Ent) < 0)
    and LooksLikeTypeName(Leaf) then Exit;
  if RecvN.IsNull and SameText(Leaf, MEM_FREEANDNIL) and (not Args.IsNull) and (Args.NamedChildCount > 0) then
  begin
    S:= ValueSlot(Args.NamedChild(0), False);
    if S >= 0 then AddEvent(S, ALIAS_EV_FREE, FSlots[S].RefKind, LeafN, Leaf, 0, ACond);
    Exit;
  end;
  if RecvN.IsNull and SameText(Leaf, MEM_SUPPORTS) and (not Args.IsNull) and (Args.NamedChildCount = SUPPORTS_ARGS) then
  begin
    S:= ValueSlot(Args.NamedChild(0), False);
    S2:= ValueSlot(Args.NamedChild(SUPPORTS_OUT), False);
    if (S >= 0) and (S2 >= 0) then
    begin
      Union(S, S2);
      if FSlots[S].RefKind = ALIAS_REF_OBJ then AddEvent(S, ALIAS_EV_TO_INTF, ALIAS_REF_OBJ, LeafN, Leaf, -1, ACond);
    end;
    Exit;
  end;
  if not Args.IsNull then
  begin
    K:= 0;
    for I:= 0 to Args.NamedChildCount - 1 do
    begin
      A:= Args.NamedChild(I);
      if A.NodeType = NT_COMMENT then Continue;
      S:= ValueSlot(A, False);
      if S >= 0 then AddEvent(S, ALIAS_EV_ARG, FSlots[S].RefKind, LeafN, Leaf, K, ACond);
      Inc(K);
    end;
  end;
  if not RecvN.IsNull then
  begin
    Recv:= ValueSlot(RecvN, False);
    if Recv >= 0 then
      AddEvent(Recv, if IsFreeMember(LowerCase(Leaf)) then ALIAS_EV_FREE else ALIAS_EV_RECV, FSlots[Recv].RefKind,
        LeafN, Leaf, -1, ACond);
  end;
end;

procedure TAliasWalk.DoDot(const ANode: TTSNode; ACond: Boolean);
var
  L, R: TTSNode;
  Recv: Integer;
begin
  L:= ANode.ChildByField(FLD_LHS);
  R:= ANode.ChildByField(FLD_RHS);
  if L.IsNull or R.IsNull or (R.NodeType <> NT_IDENT) then Exit;
  if (L.NodeType = NT_IDENT) and SameText(Text(L), MEM_SELF) then Exit; { Self.F: the field itself }
  Recv:= ValueSlot(L, False);
  if Recv < 0 then Exit;
  AddEvent(Recv, if IsFreeMember(LowerCase(Text(R))) then ALIAS_EV_FREE else ALIAS_EV_RECV, FSlots[Recv].RefKind,
    R, Text(R), -1, ACond);
end;

procedure TAliasWalk.Walk(const ANode: TTSNode; ACond: Boolean);
var
  I: Integer;
  T: string;
  C: Boolean;
  P: TTSNode;
begin
  if ANode.IsNull then Exit;
  T:= ANode.NodeType;
  if (T = NT_WITH) or (T = NT_DEFPROC) then Exit;
  C:= ACond or InArr(T, COND_NODES);
  if T = NT_ASSIGN then DoAssign(ANode, C)
  else if T = NT_CALL then DoCall(ANode, C)
  else if T = NT_DOT then
  begin
    { the entity of a call and the target of an assignment are handled by their parent }
    P:= ANode.Parent;
    var IsCallEntity: Boolean:= (not P.IsNull) and (P.NodeType = NT_CALL) and SameSpan(P.ChildByField(FLD_ENTITY), ANode);
    var IsAssignTarget: Boolean:= (not P.IsNull) and (P.NodeType = NT_ASSIGN) and SameSpan(P.ChildByField(FLD_LHS), ANode);
    if not (IsCallEntity or IsAssignTarget) then DoDot(ANode, C);
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I), C);
end;

procedure TAliasWalk.Run(const ABody: TTSNode);
begin
  Walk(ABody, False);
end;

function TAliasWalk.Rows(ASymbolId: Int64): TAliasRoutineRows;
var
  SetNo: TDictionary<Integer, Integer>;
  Keep: TDictionary<Integer, Boolean>;
  SumKeys: TDictionary<string, Integer>;
  SlotRows: TList<TAliasSlotRow>;
  EvRows: TList<TAliasEventRow>;
  SumRows: TList<TAliasSummaryRow>;
  I, J, Root, No: Integer;
  S: TSlot;
  E: TEv;
  SR: TAliasSlotRow;
  ER: TAliasEventRow;

  procedure AddSum(const ASlot: TSlot; const AEffect, ATarget: string; ACond: Boolean);
  var
    Row: TAliasSummaryRow;
    Key: string;
    Pos: Integer;
  begin
    Key:= ASlot.Kind + KEY_SEP + IntToStr(ASlot.Index) + KEY_SEP + AEffect + KEY_SEP + ATarget;
    if SumKeys.TryGetValue(Key, Pos) then
    begin
      { a row proven unconditionally anywhere is unconditional }
      if not ACond then
      begin
        Row:= SumRows[Pos];
        Row.Cond:= False;
        SumRows[Pos]:= Row;
      end;
      Exit;
    end;
    Row.SymbolId:= ASymbolId;
    Row.SlotKind:= ASlot.Kind;
    Row.SlotIndex:= ASlot.Index;
    Row.Effect:= AEffect;
    Row.Target:= ATarget;
    Row.Depth:= 0;
    Row.Cond:= ACond;
    Row.ViaSymbolId:= 0;
    SumKeys.Add(Key, SumRows.Add(Row));
  end;

  { 1.69 EXT169-ALIAS2 R2: Self (or a copy of it) leaves the method as a value -> 'escapes'. The member
    store `O.F := Self` is named by its field leaf ('field:F'), like a field of Self. }
  procedure SelfEscape(const ASlot: TSlot; const AEv: TEv);
  var
    Leaf: string;
  begin
    if AEv.Kind = ALIAS_EV_ARG then
      AddSum(ASlot, ALIAS_EFF_ESCAPES, ALIAS_EV_ARG + KEY_SEP + AEv.Callee + KEY_SEP + IntToStr(AEv.ArgIndex), AEv.Cond)
    else if AEv.Kind = ALIAS_EV_STORE_FIELD then
    begin
      Leaf:= Copy(AEv.Callee, LastDelimiter(NAME_SEP, AEv.Callee) + 1, MaxInt);
      AddSum(ASlot, ALIAS_EFF_ESCAPES, ALIAS_SLOT_FIELD + KEY_SEP + Leaf, AEv.Cond);
    end
    else if AEv.Kind = ALIAS_EV_STORE_GLOBAL then
      AddSum(ASlot, ALIAS_EFF_ESCAPES, ALIAS_SLOT_GLOBAL + KEY_SEP + AEv.Callee, AEv.Cond)
    else if AEv.Kind = ALIAS_EV_RETURN then
      AddSum(ASlot, ALIAS_EFF_ESCAPES, AEv.Callee, AEv.Cond);
  end;

  procedure SummariseSlot(const ASlot: TSlot; ARoot: Integer);
  var
    M: Integer;
    Ev: TEv;
  begin
    for Ev in FEvents do
    begin
      if FindSet(Ev.Slot) <> ARoot then Continue;
      if Ev.Kind = ALIAS_EV_FREE then AddSum(ASlot, ALIAS_EFF_FREES, '', Ev.Cond)
      else if (Ev.Kind = ALIAS_EV_STORE_FIELD) or (Ev.Kind = ALIAS_EV_STORE_GLOBAL) then
      begin
        if Ev.Via = ALIAS_REF_INTF then
          AddSum(ASlot, ALIAS_EFF_STORES_INTF, (if Ev.Kind = ALIAS_EV_STORE_FIELD then ALIAS_SLOT_FIELD else ALIAS_SLOT_GLOBAL) +
            KEY_SEP + Ev.Callee, Ev.Cond)
        else if Ev.Via = ALIAS_REF_OBJ then
          AddSum(ASlot, ALIAS_EFF_STORES_OBJ, (if Ev.Kind = ALIAS_EV_STORE_FIELD then ALIAS_SLOT_FIELD else ALIAS_SLOT_GLOBAL) +
            KEY_SEP + Ev.Callee, Ev.Cond);
      end
      else if Ev.Kind = ALIAS_EV_RETURN then AddSum(ASlot, ALIAS_EFF_RETURNS, Ev.Callee, Ev.Cond);
      if ASlot.Kind = ALIAS_SLOT_SELF then SelfEscape(ASlot, Ev);
    end;
    { Result in the same set without an explicit return event (Result := X counted above) }
    for M:= 0 to FSlots.Count - 1 do
      if (FSlots[M].Kind = ALIAS_SLOT_RESULT) and (FindSet(M) = ARoot) then
        AddSum(ASlot, ALIAS_EFF_RETURNS, ALIAS_SLOT_RESULT, True);
  end;

begin
  Result:= Default(TAliasRoutineRows);
  SetNo:= TDictionary<Integer, Integer>.Create;
  Keep:= TDictionary<Integer, Boolean>.Create;
  SumKeys:= TDictionary<string, Integer>.Create;
  SlotRows:= TList<TAliasSlotRow>.Create;
  EvRows:= TList<TAliasEventRow>.Create;
  SumRows:= TList<TAliasSummaryRow>.Create;
  try
    No:= 0;
    for I:= 0 to FSlots.Count - 1 do
    begin
      Root:= FindSet(I);
      if not SetNo.ContainsKey(Root) then
      begin
        Inc(No);
        SetNo.Add(Root, No);
      end;
      if FSlots[I].RefKind = ALIAS_REF_INTF then Keep.AddOrSetValue(Root, True);
      { 1.69 EXT169-ALIAS2 R1: an obj set of a local / parameter / allocation keeps its recv events --
        the receivers of its method calls are G-66's object-sensitive writer / reader sites }
      if (FSlots[I].RefKind = ALIAS_REF_OBJ) and InArr(FSlots[I].Kind, [ALIAS_SLOT_LOCAL, ALIAS_SLOT_PARAM, ALIAS_SLOT_ALLOC]) then
        Keep.AddOrSetValue(Root, True);
    end;
    { D5: events survive only in sets that hold an intf slot, an obj local / param / alloc slot (R1) or a
      non-recv event }
    for E in FEvents do
      if E.Kind <> ALIAS_EV_RECV then Keep.AddOrSetValue(FindSet(E.Slot), True);
    for I:= 0 to FSlots.Count - 1 do
    begin
      S:= FSlots[I];
      SR.SymbolId:= ASymbolId;
      SR.SetNo:= SetNo[FindSet(I)];
      SR.SlotKind:= S.Kind;
      SR.SlotName:= S.Name;
      SR.SlotIndex:= S.Index;
      SR.SlotSym:= 0;
      SR.RefKind:= S.RefKind;
      SR.TypeText:= S.TypeText;
      SR.Line:= S.Line;
      SR.Col:= S.Col;
      SlotRows.Add(SR);
    end;
    for E in FEvents do
    begin
      Root:= FindSet(E.Slot);
      if not Keep.ContainsKey(Root) then Continue;
      ER.SymbolId:= ASymbolId;
      ER.SetNo:= SetNo[Root];
      ER.EvKind:= E.Kind;
      ER.ViaKind:= E.Via;
      ER.Line:= E.Line;
      ER.Col:= E.Col;
      ER.Callee:= E.Callee;
      ER.ArgIndex:= E.ArgIndex;
      ER.Cond:= E.Cond;
      EvRows.Add(ER);
    end;
    { depth-0 summaries (D2): what happens to a parameter's / Self's set inside this routine }
    for J:= 0 to FSlots.Count - 1 do
      if (FSlots[J].Kind = ALIAS_SLOT_PARAM) or (FSlots[J].Kind = ALIAS_SLOT_SELF) then
        SummariseSlot(FSlots[J], FindSet(J));
    Result.Slots:= SlotRows.ToArray;
    Result.Events:= EvRows.ToArray;
    Result.Summaries:= SumRows.ToArray;
  finally
    SumRows.Free;
    EvRows.Free;
    SlotRows.Free;
    SumKeys.Free;
    Keep.Free;
    SetNo.Free;
  end;
end;

{ ---- TAliasFacts ---- }

function RootOf(const ANode: TTSNode): TTSNode;
var
  P: TTSNode;
begin
  Result:= ANode;
  P:= Result.Parent;
  while not P.IsNull do
  begin
    Result:= P;
    P:= Result.Parent;
  end;
end;

function RunOne(const AQualifiedName: string; ASymbolId: Int64; const AProc: TTSNode; const ASrc: TBytes;
  ATypes: TFileTypes): TAliasRoutineRows;
var
  W: TAliasWalk;
  Body: TTSNode;
  SW: TStopwatch;
begin
  Result:= Default(TAliasRoutineRows);
  Result.QualifiedName:= AQualifiedName;
  if AProc.IsNull or (AProc.NodeType <> NT_DEFPROC) then Exit;
  Body:= AProc.ChildByField(FLD_BODY);
  if Body.IsNull then Exit;
  SW:= TStopwatch.StartNew;
  try
    W:= TAliasWalk.Create(AProc, ASrc, ATypes);
    try
      W.Run(Body);
      Result:= W.Rows(ASymbolId);
      Result.QualifiedName:= AQualifiedName;
      if W.CapHit then AtomicIncrement(GStats.CapHits);
    finally
      W.Free;
    end;
  except
    on Ex: Exception do
    begin
      Writeln(ErrOutput, Format('drag-lint: note: alias facts skipped for %s (%s: %s)',
        [AQualifiedName, Ex.ClassName, Ex.Message]));
      Result:= Default(TAliasRoutineRows);
      Result.QualifiedName:= AQualifiedName;
    end;
  end;
  AtomicIncrement(GStats.Routines);
  AtomicIncrement(GStats.Slots, Length(Result.Slots));
  AtomicIncrement(GStats.Events, Length(Result.Events));
  AtomicIncrement(GStats.Summaries, Length(Result.Summaries));
  AtomicIncrement(GStats.Ticks, SW.ElapsedTicks);
end;

class function TAliasFacts.CollectRoutine(const AQualifiedName: string; ASymbolId: Int64; const AProc: TTSNode;
  const ASrc: TBytes; const AFilePath: string): TAliasRoutineRows;
var
  Types: TFileTypes;
  Key: string;
begin
  if AProc.IsNull then Exit(Default(TAliasRoutineRows));
  Key:= AFilePath + KEY_SEP + IntToStr(Length(ASrc));
  if (AFilePath = '') or (TCacheTypes = nil) or (TCacheTypes.Key <> Key) then
  begin
    FreeAndNil(TCacheTypes);
    TCacheTypes:= TFileTypes.Create(RootOf(AProc), ASrc);
    if AFilePath <> '' then TCacheTypes.Key:= Key;
  end;
  Types:= TCacheTypes;
  Result:= RunOne(AQualifiedName, ASymbolId, AProc, ASrc, Types);
end;

class function TAliasFacts.CollectTree(const ARoot: TTSNode; const ASrc: TBytes;
  const AUnitName: string): TArray<TAliasRoutineRows>;
var
  Types: TFileTypes;
  Acc: TList<TAliasRoutineRows>;

  procedure Visit(const ANode: TTSNode);
  var
    I: Integer;
    Header: TTSNode;
    N: string;
  begin
    if ANode.IsNull then Exit;
    if (ANode.NodeType = NT_DEFPROC) and not ANode.ChildByField(FLD_BODY).IsNull then
    begin
      Header:= ANode.ChildByField(FLD_HEADER);
      N:= if Header.IsNull then '' else Trim(NodeText(Header.ChildByField(FLD_NAME), ASrc));
      Acc.Add(RunOne(AUnitName + NAME_SEP + N, 0, ANode, ASrc, Types));
    end;
    for I:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I));
  end;

begin
  Types:= TFileTypes.Create(ARoot, ASrc);
  Acc:= TList<TAliasRoutineRows>.Create;
  try
    Visit(ARoot);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
    Types.Free;
  end;
end;

class procedure TAliasFacts.IndexHook(const ACtx: TRoutineFactsCtx; var AFlows: TArray<TDataFlowRow>;
  var AFacts: TExtFileFacts);
begin
  if ACtx.IsMainBlock or (GetEnvironmentVariable(ENV_NO_ALIAS) = '1') then Exit;
  { D1: the rows go to the file's TExtFileFacts; PutExtFacts writes them in the file tx. }
  var Rows: TAliasRoutineRows:= CollectRoutine(ACtx.Sym.QualifiedName, ACtx.Sym.Id, ACtx.Proc, ACtx.Src, ACtx.FilePath);
  AFacts.AliasSlots    := AFacts.AliasSlots     + Rows.Slots;
  AFacts.AliasEvents   := AFacts.AliasEvents    + Rows.Events;
  AFacts.AliasSummaries:= AFacts.AliasSummaries + Rows.Summaries;
end;

class function TAliasFacts.Stats: TAliasStats;
begin
  Result:= GStats;
end;

class procedure TAliasFacts.RegisterHooks;
begin
  if GRegistered then Exit;
  GRegistered:= True;
  TIndexer.RegisterRoutineFactsHook(HOOK_NAME, TAliasFacts.IndexHook);
end;

initialization
  TAliasFacts.RegisterHooks;

end.
