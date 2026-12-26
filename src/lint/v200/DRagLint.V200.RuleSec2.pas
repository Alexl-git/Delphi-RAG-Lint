unit DRagLint.V200.RuleSec2;

{ Wave v200 (2.0), five security rules:

  alloc-size-from-data (CWE-789): SetLength / GetMem / AllocMem / ReallocMem / GetMemory / GlobalAlloc / LocalAlloc, or
    X.Size := N / X.SetSize(N) of a declared stream, whose size was read from a stream, reader or handle in the SAME routine
    and was not compared with an upper limit between the read and the allocation. A comparison with 0 or 1 is no upper limit.
    Silent when the value was changed since, was handed to any other routine (it may check it), is masked or limited in the
    size expression, or has a type of 16 bits or less.
  decompress-without-limit (CWE-409, OFF): a whole-buffer zlib expansion (ZDecompress.., CopyFrom(Z, 0), LoadFromStream(Z)).
  world-access-dacl (CWE-732): SetSecurityDescriptorDacl(SD, True, nil, ..), an SDDL literal that allows Everyone or Anonymous
    to write, BuildExplicitAccessWithName(.., 'EVERYONE', <write rights>, ..).
  named-pipe-default-security (CWE-276): CreateNamedPipe with nil security attributes, or with attributes whose descriptor the
    routine sets to nil. An inbound pipe is a hint: the default descriptor already keeps other users from writing to it.
  privileged-action-without-check (CWE-862, OFF, needs the "authorization" block of drag-lint-lint.json): a call of a
    configured privileged action that an entry routine reaches with no configured check on the way.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: memory sized by a value read from the data, with no upper limit.</summary>
  RULE_ALLOC_SIZE = 'alloc-size-from-data';
  /// <summary>Rule id: compressed data expanded with no limit on the output.</summary>
  RULE_DECOMPRESS = 'decompress-without-limit';
  /// <summary>Rule id: a security descriptor that lets every user in.</summary>
  RULE_WORLD_DACL = 'world-access-dacl';
  /// <summary>Rule id: a named pipe created with the default security descriptor.</summary>
  RULE_PIPE_DEFAULT = 'named-pipe-default-security';
  /// <summary>Rule id: a configured privileged action reached with no configured check.</summary>
  RULE_NO_CHECK = 'privileged-action-without-check';

type
  /// <summary>The size rules (alloc-size-from-data, decompress-without-limit) over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile (DRagLint.V200.RuleSec2.pas)</para>
  /// <para>Used in units: DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSec2SizeChecks = class
  public
    /// <summary>Allocations whose size was read from the data in the same routine with no upper limit.</summary>
    /// <param name="ACtx">The file being linted; Store is optional (used only for the type of a record field of another unit).</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per allocation, on the size expression; nil when none.</returns>
    class function AllocSize(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>zlib expansions of a whole buffer or stream.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per call; nil when none or when the unit uses no zlib unit.</returns>
    class function Decompress(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>The kernel-object rules (world-access-dacl, named-pipe-default-security) over one unit.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile (DRagLint.V200.RuleSec2.pas)</para>
  /// <para>Used in units: DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSec2AccessChecks = class
  public
    /// <summary>True when an SDDL text allows Everyone or Anonymous to write, change or fully control the object.</summary>
    /// <param name="AText">The text to look at, for example D:(A;;GA;;;WD).</param>
    /// <returns>True for NO_ACCESS_CONTROL and for an allow entry with a write right for WD, AN, S-1-1-0 or S-1-5-7;
    /// False for a read-only or deny entry, any other trustee, and a text that is no SDDL.</returns>
    class function SddlOpensToWorld(const AText: string): Boolean; static;
    /// <summary>Security descriptors that let every user in.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per call or literal; nil when none.</returns>
    class function WorldDacl(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
    /// <summary>Named pipes created with the default security descriptor.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the unit's parse tree.</param>
    /// <returns>One finding per call, a hint for an inbound pipe and a warning for any other; nil when none.</returns>
    class function PipeDefault(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>; static;
  end;

  /// <summary>privileged-action-without-check over one project index.</summary>
  /// <remarks>
  /// One instance per run; caches the references of each file it reads. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckProject (DRagLint.V200.RuleSec2.pas)</para>
  /// <para>Used in units: DRagLint.V200.RuleSec2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSec2RoleCheck = class  // dl:ok high-response@59b6 -- one self-contained check; the calls are tree and index readers
  strict private
    type
      TRefList = TList<TReference>;
    var
      FStore: ISymbolStore;
      FCfg: TLintConfig;
      FFiles: TDictionary<Int64, Boolean>;
      FRefs: TObjectDictionary<Int64, TRefList>;
      FActions: TDictionary<Int64, Boolean>;
      FChecking: TDictionary<Int64, Boolean>;
      FAttributes: TDictionary<Int64, Boolean>;
      FAttrFiles: TDictionary<Int64, Boolean>;
    function RefsOf(const ASym: TSymbol): TRefList;
    function IsCheckRef(const ARef: TReference): Boolean;
    function HasCheckAttribute(const ASym: TSymbol): Boolean;
    function ChecksInside(ASymId: Int64; ADepth: Integer): Boolean;
    function CheckedBefore(const ASym: TSymbol; ALine, ACol: Integer): Boolean;
    function CallersOf(const ASym: TSymbol): TArray<TResolvedCaller>;
    function OpenPath(const ASym: TSymbol; ALine, ACol: Integer; const AVisited: TArray<Int64>; out APath: string): Boolean;
    procedure CollectActions(const AOut: TList<TSymbol>);
  public
    /// <summary>Prepares a run.</summary>
    /// <param name="AStore">The project index; must not be nil.</param>
    /// <param name="ACfg">The lint configuration holding the authorization lists.</param>
    constructor Create(const AStore: ISymbolStore; const ACfg: TLintConfig);
    /// <summary>Frees the caches.</summary>
    destructor Destroy; override;
    /// <summary>True when a routine name fits one of the configured patterns.</summary>
    /// <param name="AQName">Qualified name (Unit.TClass.Method) or a bare name.</param>
    /// <param name="APatterns">Patterns; `*` and `?` are wildcards, case is ignored. One without a dot is compared with the
    /// last part of the name, one with a dot with the end of the qualified name.</param>
    /// <returns>True on the first pattern that fits.</returns>
    class function NameFits(const AQName: string; const APatterns: TArray<string>): Boolean; static;
    /// <summary>Runs the rule.</summary>
    /// <returns>One finding per call of a configured action that an entry routine reaches with no check; nil when the
    /// configuration names no action or no check.</returns>
    function Run: TArray<TLintFinding>;
  end;

  /// <summary>Checker entry points of the lane; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV200RuleSec2Rules = class
  public
    /// <summary>Declares the five rule ids (category security).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckFile"/>
    /// <seealso cref="DRagLint.V200.RuleSec2.TV200RuleSec2Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas: the four rules that read one unit.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Findings; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Project-wide check: privileged-action-without-check.</summary>
    /// <param name="ACtx">The project; a run without an index reports nothing.</param>
    /// <returns>Findings; nil when the rule is off or not configured.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.Masks
  , System.RegularExpressions
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  ;

const
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  CATEGORY = 'security';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_PARENS = 'exprParens';
  N_BINARY = 'exprBinary';
  N_IDENT = 'identifier';
  N_ARGS = 'exprArgs';
  N_ROUTINE = 'defProc';
  N_CASE = 'case';
  N_STRING = 'literalString';
  N_NUMBER = 'literalNumber';
  N_MODULE = 'moduleName';
  N_COMMENT = 'comment';
  N_DECL_TYPE = 'declType';
  N_DECL_FIELD = 'declField';
  N_INLINE_VAR = 'varAssignDef';
  DECL_NODES: array[0..3] of string = ('declVar', 'declArg', 'varDef', N_INLINE_VAR);
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_OPERATOR = 'operator';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_NAME = 'name';
  F_TYPE = 'type';
  F_BODY = 'body';
  LITERAL_NIL = 'nil';
  SYSTEM_PREFIX = 'system.';
  NAME_CREATE = 'create';
  KIND_FIELD = 'field';
  MAX_TRIVIAL_LIMIT = 1;

  { calls that return a number read from the data and take no argument }
  READ_FUNCTIONS: array[0..10] of string = ('readint32', 'readuint32', 'readint64', 'readuint64', 'readinteger', 'readcardinal',
    'readlongint', 'readlongword', 'readdword', 'readint', 'readnativeint');
  { methods that fill their first argument }
  READ_METHODS: array[0..2] of string = ('read', 'readbuffer', 'readdata');
  { routines that fill their second argument }
  READ_ROUTINES: array[0..2] of string = ('readfile', 'blockread', 'internetreadfile');
  { 32 and 64 bit integers: a value of one can ask for gigabytes }
  WIDE_INTS: array[0..13] of string = ('integer', 'cardinal', 'longint', 'longword', 'int64', 'uint64', 'nativeint', 'nativeuint',
    'dword', 'int32', 'uint32', 'fixedint', 'fixeduint', 'size_t');
  SIZE_NEUTRAL: array[0..3] of string = ('sizeof', 'length', 'high', 'low');
  ALLOC_LAST_ARG: array[0..7] of string = ('setlength', 'getmem', 'allocmem', 'reallocmem', 'getmemory', 'reallocmemory',
    'globalalloc', 'localalloc');
  ALLOC_NEEDLES: array[0..4] of string = ('setlength', 'getmem', 'allocmem', 'alloc', 'stream');
  SIZE_OPERATORS: array[0..5] of string = ('+', '-', '*', 'div', 'shl', 'shr');
  LIMIT_OPERATORS: array[0..6] of string = ('<', '>', '<=', '>=', '=', '<>', 'in');
  NAME_SIZE = 'size';
  NAME_SETSIZE = 'setsize';
  STREAM_SUFFIX = 'stream';
  NEEDLE_READ = 'read';

  NEEDLE_ZLIB = 'zlib';
  ZLIB_WHOLE: array[0..3] of string = ('zdecompress', 'zdecompressstr', 'zdecompressstream', 'zdecompressstring');
  ZLIB_STREAMS: array[0..1] of string = ('tzdecompressionstream', 'tdecompressionstream');
  NAME_COPYFROM = 'copyfrom';
  NAME_LOADFROM = 'loadfromstream';

  NAME_SETDACL = 'setsecuritydescriptordacl';
  SETDACL_ARGS = 4;
  TRUE_TEXTS: array[0..4] of string = ('true', '1', 'bool(1)', 'bool(true)', 'longbool(true)');
  NAME_EXPLICIT: array[0..2] of string = ('buildexplicitaccesswithname', 'buildexplicitaccesswithnamea', 'buildexplicitaccesswithnamew');
  EXPLICIT_ARGS = 5;
  ARG_RIGHTS = 2;
  ARG_MODE = 3;
  EVERYONE_TEXT = '''everyone''';
  DENY_TEXT = 'deny_access';
  WRITE_RIGHTS = '\b(generic_all|generic_write|file_all_access|file_generic_write|file_write_data|key_all_access|key_write|' +
    'write_dac|write_owner|mutex_all_access|event_all_access|section_all_access|file_map_write|file_map_all_access)\b';
  SDDL_NEEDLE = 'd:';
  SDDL_ACE = '\((?:A|XA);[^;()]*;([^;()]*);[^;()]*;[^;()]*;(?:WD|AN|S-1-1-0|S-1-5-7)[;)]';
  SDDL_OPEN = 'D:[A-Z]*NO_ACCESS_CONTROL';
  SDDL_WRITE_TOKENS: array[0..8] of string = ('GA', 'GW', 'FA', 'FW', 'KA', 'KW', 'WD', 'WO', 'DC');
  SDDL_TOKEN_LEN = 2;
  SDDL_HEX_PREFIX = '0x';
  SDDL_WRITE_MASK = $500D0006;  { GENERIC_ALL, GENERIC_WRITE, WRITE_OWNER, WRITE_DAC, DELETE, write and append data }

  PIPE_NAMES: array[0..2] of string = ('createnamedpipe', 'createnamedpipea', 'createnamedpipew');
  PIPE_ARGS = 8;
  PIPE_INBOUND = 'pipe_access_inbound';
  PIPE_OUTBOUND = 'pipe_access_outbound';
  PIPE_DUPLEX = 'pipe_access_duplex';
  DESCRIPTOR_FIELD = '.lpsecuritydescriptor';
  NAME_ANON_PIPE = 'createpipe';
  { a routine that also creates one of these objects makes a NULL DACL reachable by name (2.5 FPFIX25-5) }
  NAMED_OBJECT_CREATORS = '^(createnamedpipe|createmutex|createevent|createsemaphore|createfilemapping|createfile|createjobobject|' +
    'createwaitabletimer|regcreatekey|createdirectory|createdesktop|createwindowstation|createprocess)';
  TEST_UNIT = '(\bDUnitX\b|\bTestFramework\b|\bTTestCase\b|^\s*unit\s+[\w.]*Tests?\b)';

  MAX_HELPER_DEPTH = 3;
  MAX_PATH_DEPTH = 12;
  ATTRIBUTE_SUFFIX = 'attribute';
  REF_CALL = 'call';
  REF_READ = 'read';
  REF_MEMBER = 'member-access';
  ROUTINE_KINDS: array[0..4] of string = ('method', 'procedure', 'function', 'constructor', 'destructor');
  LIFETIME_KINDS: array[0..1] of string = ('constructor', 'destructor');
  PATH_SEP = ' -> ';

{ ---------- tree helpers ---------- }

{ The node with exprParens wrappers removed. }
function Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

{ Lower-cased text without blanks; '' for a null node. }
function Squeezed(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else TRegEx.Replace(CmpLow(ASrc, ANode), '\s+', '');
end;

{ An operator as written, lower case. }
function OperatorText(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  Result:= Squeezed(ASrc, ANode.ChildByField(F_OPERATOR));
end;

{ The argument nodes of a call, comments left out; nil when it has none. }
function ArgsOf(const ACall: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  if LArgs.IsNull or (LArgs.NodeType <> N_ARGS) then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    if LArgs.NamedChild(I).NodeType <> N_COMMENT then Result:= Result + [LArgs.NamedChild(I)];
end;

{ The last name of a callee (S.ReadBuffer -> readbuffer), lower case; '' when it is neither a name nor a dotted name. }
function LeafOf(const ASrc: TBytes; const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit('');
  if LNode.NodeType = N_DOT then LNode:= LNode.ChildByField(F_RHS);
  Result:= if LNode.IsNull or (LNode.NodeType <> N_IDENT) then '' else CmpLow(ASrc, LNode);
end;

{ Appends every node of the types ATypes below ANode in source order; a nested routine is not entered. }
procedure CollectOwn(const ANode: TTSNode; const ATypes: array of string; const AOut: TList<TTSNode>);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = N_ROUTINE then Continue;
    if MatchStr(LChild.NodeType, ATypes) then AOut.Add(LChild);
    CollectOwn(LChild, ATypes, AOut);
  end;
end;

{ A declared type in comparable form: lower case, no blanks, no `system.`. }
function NormType(const AText: string): string;
begin
  Result:= TRegEx.Replace(LowerCase(AText), '\s+', '');
  if Result.StartsWith(SYSTEM_PREFIX) then Result:= Copy(Result, Length(SYSTEM_PREFIX) + 1, MaxInt);
end;

{ True when a node is nil, also inside one type cast. }
function IsNil(const ASrc: TBytes; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = N_CALL then
  begin
    var LArgs: TArray<TTSNode>:= ArgsOf(LNode);
    if Length(LArgs) <> 1 then Exit(False);
    LNode:= Unwrap(LArgs[0]);
  end;
  Result:= Squeezed(ASrc, LNode) = LITERAL_NIL;
end;

type
  { One routine of the unit: the types of the names it declares and the nodes the checks look at, in source order. }
  TSec2Routine = class
  strict private
    FTypes: TDictionary<string, string>;
    FNodes: TList<TTSNode>;
    class function CreatedClass(const ASrc: TBytes; const ADecl: TTSNode): string; static;
  public
    constructor Create(const ASrc: TBytes; const ARoutine: TTSNode);
    destructor Destroy; override;
    function TypeOf(const AName: string): string;
    property Nodes: TList<TTSNode> read FNodes;
  end;

{ var Z := TZDecompressionStream.Create(..): the class named before the dot; '' for any other initialiser. }
class function TSec2Routine.CreatedClass(const ASrc: TBytes; const ADecl: TTSNode): string;
begin
  Result:= '';
  if (ADecl.NodeType <> N_INLINE_VAR) or ADecl.Parent.IsNull or (ADecl.Parent.NodeType <> N_ASSIGN) then Exit;
  var LValue: TTSNode:= Unwrap(ADecl.Parent.ChildByField(F_RHS));
  if (not LValue.IsNull) and (LValue.NodeType = N_CALL) then LValue:= LValue.ChildByField(F_ENTITY);
  if (LeafOf(ASrc, LValue) = NAME_CREATE) and (LValue.NodeType = N_DOT) then
    Result:= NormType(CmpText(ASrc, LValue.ChildByField(F_LHS)));
end;

constructor TSec2Routine.Create(const ASrc: TBytes; const ARoutine: TTSNode);
begin
  inherited Create;
  FTypes:= TDictionary<string, string>.Create;
  FNodes:= TList<TTSNode>.Create;
  CollectOwn(ARoutine, DECL_NODES, FNodes);
  for var LDecl: TTSNode in FNodes do
  begin
    var LType: TTSNode:= LDecl.ChildByField(F_TYPE);
    var LText: string:= if LType.IsNull then CreatedClass(ASrc, LDecl) else NormType(CmpText(ASrc, LType));
    for var I: Integer:= 0 to LDecl.NamedChildCount - 1 do
      if LDecl.NamedChild(I).NodeType = N_IDENT then
        FTypes.AddOrSetValue(CmpLow(ASrc, LDecl.NamedChild(I)), LText);
  end;
  FNodes.Clear;
  var LBody: TTSNode:= ARoutine.ChildByField(F_BODY);
  if not LBody.IsNull then CollectOwn(LBody, [N_CALL, N_ASSIGN, N_BINARY, N_CASE], FNodes);
end;

destructor TSec2Routine.Destroy;
begin
  FNodes.Free;
  FTypes.Free;
  inherited Destroy;
end;

{ The declared type of a local or parameter, normalised; '' when the routine does not declare it. }
function TSec2Routine.TypeOf(const AName: string): string;
begin
  if not FTypes.TryGetValue(AName, Result) then Result:= '';
end;

type
  TRoutineVisit = reference to procedure(const ARoutine: TSec2Routine);

{ Calls AVisit once for every routine body of the unit. }
procedure EachRoutine(const ASrc: TBytes; const ARoot: TTSNode; const AVisit: TRoutineVisit);
begin
  var LRoutines: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, N_ROUTINE, LRoutines);
    for var LNode: TTSNode in LRoutines do
    begin
      var LRoutine: TSec2Routine:= TSec2Routine.Create(ASrc, LNode);
      try
        AVisit(LRoutine);
      finally
        LRoutine.Free;
      end;
    end;
  finally
    LRoutines.Free;
  end;
end;

{ ---------- TSec2SizeChecks ---------- }

type
  { alloc-size-from-data over one routine. }
  TSec2AllocRun = class  // dl:ok high-response@631e -- one self-contained check; the calls are tree and index readers
  strict private
    FCtx: TV151FileCtx;
    FSrc: TBytes;
    FRoot: TTSNode;
    FRoutine: TSec2Routine;
    FOut: TList<TLintFinding>;
    function IsReadFunction(const ANode: TTSNode): Boolean;
    function UnitFieldType(const AClass, AField: string): string;
    function FieldType(const AClass, AField: string): string;
    function IsWide(const AKey: string): Boolean;
    function SizeKeys(const ANode: TTSNode; const AKeys: TList<string>; out ADirect: Boolean): Boolean;
    function FilledName(const ACall: TTSNode): string;
    function IsLimit(const ANode: TTSNode; const AKey: string): Boolean;
    function ReadWithoutLimit(const AKey: string; ABefore: UInt32; out AReadLine: Integer): Boolean;
    function SizeOfStream(const ATarget: TTSNode): Boolean;
    procedure Report(const ASize: TTSNode; const AWhere: string);
    procedure CheckSize(const ASize: TTSNode; ABefore: UInt32);
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode; ARoutine: TSec2Routine;
      AOut: TList<TLintFinding>);
    procedure Run;
  end;

{ The name node of an inline variable; the node itself when it has none. }
function InlineName(const ADecl: TTSNode): TTSNode;
begin
  Result:= ADecl;
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
    if ADecl.NamedChild(I).NodeType = N_IDENT then Exit(ADecl.NamedChild(I));
end;

{ The variable a dotted key belongs to: h.bodysize -> h; the key itself when it has no dot. }
function BaseOf(const AKey: string): string;
begin
  var LDot: Integer:= Pos('.', AKey);
  Result:= if LDot = 0 then AKey else Copy(AKey, 1, LDot - 1);
end;

constructor TSec2AllocRun.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode; ARoutine: TSec2Routine;
  AOut: TList<TLintFinding>);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FRoutine:= ARoutine;
  FOut:= AOut;
end;

{ R.ReadInt32 or R.ReadInt32(): a read function of some object with no argument (an ini file's ReadInteger has three). }
function TSec2AllocRun.IsReadFunction(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = N_CALL then
  begin
    if Length(ArgsOf(LNode)) > 0 then Exit(False);
    LNode:= LNode.ChildByField(F_ENTITY);
  end;
  Result:= (not LNode.IsNull) and (LNode.NodeType = N_DOT) and MatchStr(LeafOf(FSrc, LNode), READ_FUNCTIONS);
end;

{ The declared type of a field of a record or class of this unit; '' when the unit does not declare it. }
function TSec2AllocRun.UnitFieldType(const AClass, AField: string): string;
begin
  Result:= '';
  var LTypes: TList<TTSNode>:= TList<TTSNode>.Create;
  var LFields: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(FRoot, N_DECL_TYPE, LTypes);
    for var LType: TTSNode in LTypes do
      if Squeezed(FSrc, LType.ChildByField(F_NAME)) = AClass then CmpCollect(LType, N_DECL_FIELD, LFields);
    for var LField: TTSNode in LFields do
      for var I: Integer:= 0 to LField.NamedChildCount - 1 do
        if (LField.NamedChild(I).NodeType = N_IDENT) and (CmpLow(FSrc, LField.NamedChild(I)) = AField) then
          Exit(NormType(CmpText(FSrc, LField.ChildByField(F_TYPE))));
  finally
    LFields.Free;
    LTypes.Free;
  end;
end;

{ The declared type of a field: from this unit's tree, else from the class of the index in sight; '' when not found or not unique. }
function TSec2AllocRun.FieldType(const AClass, AField: string): string;
begin
  Result:= UnitFieldType(AClass, AField);
  if (Result <> '') or (AClass = '') or (FCtx.Store = nil) then Exit;
  for var LSym: TSymbol in FCtx.Store.FindSymbolsByNameAnyCase(AField) do
    if (LSym.Kind.ToText = KIND_FIELD) and EndsText('.' + AClass + '.' + AField, LSym.QualifiedName)
      and (InReach(FCtx.Store, FCtx.FileId, [FCtx.Store.GetSymbolById(LSym.ParentId)]) <> nil) then
    begin
      if Result <> '' then Exit('');
      Result:= NormType(LSym.Signature);
    end;
end;

{ True when the name is declared as a 32 or 64 bit integer (a local, a parameter, or a field of a local record). }
function TSec2AllocRun.IsWide(const AKey: string): Boolean;
begin
  var LBase: string:= BaseOf(AKey);
  var LType: string:= FRoutine.TypeOf(LBase);
  if LBase <> AKey then LType:= FieldType(LType, Copy(AKey, Length(LBase) + 2, MaxInt));
  Result:= MatchStr(LType, WIDE_INTS);
end;

{ Splits a size expression into the names it is made of; ADirect = it holds a read call itself. False = a shape this rule does
  not follow (a mask, Min, any other call). }
function TSec2AllocRun.SizeKeys(const ANode: TTSNode; const AKeys: TList<string>; out ADirect: Boolean): Boolean;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  ADirect:= IsReadFunction(LNode);
  Result:= ADirect;
  if ADirect or LNode.IsNull then Exit;
  var LKind: string:= LNode.NodeType;
  if LKind = N_NUMBER then Result:= True
  else if MatchStr(LKind, [N_IDENT, N_DOT]) then
  begin
    AKeys.Add(Squeezed(FSrc, LNode));
    Result:= True;
  end
  else if LKind = N_BINARY then
  begin
    var LLeft: Boolean:= False;
    var LRight: Boolean:= False;
    Result:= MatchStr(OperatorText(FSrc, LNode), SIZE_OPERATORS) and SizeKeys(LNode.ChildByField(F_LHS), AKeys, LLeft) and
      SizeKeys(LNode.ChildByField(F_RHS), AKeys, LRight);
    ADirect:= LLeft or LRight;
  end
  else if LKind = N_CALL then
  begin
    var LName: string:= LeafOf(FSrc, LNode.ChildByField(F_ENTITY));
    var LArgs: TArray<TTSNode>:= ArgsOf(LNode);
    Result:= MatchStr(LName, SIZE_NEUTRAL) or
      (MatchStr(LName, WIDE_INTS) and (Length(LArgs) = 1) and SizeKeys(LArgs[0], AKeys, ADirect));
  end;
end;

{ The variable a read call fills, as a key; '' when the call is no read or fills no plain variable. }
function TSec2AllocRun.FilledName(const ACall: TTSNode): string;
begin
  Result:= '';
  var LCallee: TTSNode:= ACall.ChildByField(F_ENTITY);
  var LName: string:= LeafOf(FSrc, LCallee);
  var LIndex: Integer:= -1;
  if MatchStr(LName, READ_METHODS) and (LCallee.NodeType = N_DOT) then LIndex:= 0
  else if MatchStr(LName, READ_ROUTINES) then LIndex:= 1;
  var LArgs: TArray<TTSNode>:= ArgsOf(ACall);
  if (LIndex < 0) or (LIndex >= Length(LArgs)) then Exit;
  var LArg: TTSNode:= Unwrap(LArgs[LIndex]);
  if MatchStr(LArg.NodeType, [N_IDENT, N_DOT]) then Result:= Squeezed(FSrc, LArg);
end;

{ True when a node may keep AKey below some limit: a comparison with anything but 0 / 1, a case on it, or a call that gets it
  (or its record). }
function TSec2AllocRun.IsLimit(const ANode: TTSNode; const AKey: string): Boolean;

  function Names(const APart: TTSNode): Boolean;
  begin
    Result:= TRegEx.IsMatch(Squeezed(FSrc, APart), '(?<![\w.])' + TRegEx.Escape(AKey) + '(?!\w)');
  end;

  function IsTrivial(const APart: TTSNode): Boolean;
  begin
    var LValue: Int64;
    Result:= CmpIntLiteral(Squeezed(FSrc, Unwrap(APart)), LValue) and (LValue >= -MAX_TRIVIAL_LIMIT) and (LValue <= MAX_TRIVIAL_LIMIT);
  end;

  function CallGets: Boolean;
  begin
    Result:= False;
    var LName: string:= LeafOf(FSrc, ANode.ChildByField(F_ENTITY));
    if MatchStr(LName, WIDE_INTS) or MatchStr(LName, SIZE_NEUTRAL) or MatchStr(LName, ALLOC_LAST_ARG) or (LName = NAME_SETSIZE) then Exit;
    var LBase: string:= BaseOf(AKey);
    { H.Validate(..) }
    if (LBase <> AKey) and Squeezed(FSrc, ANode.ChildByField(F_ENTITY)).StartsWith(LBase + '.') then Exit(True);
    for var LArg: TTSNode in ArgsOf(ANode) do
      if Names(LArg) or MatchStr(Squeezed(FSrc, LArg), [LBase, '@' + LBase]) then Exit(True);
  end;

begin
  Result:= False;
  var LKind: string:= ANode.NodeType;
  if LKind = N_BINARY then
  begin
    var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
    var LRight: TTSNode:= ANode.ChildByField(F_RHS);
    Result:= MatchStr(OperatorText(FSrc, ANode), LIMIT_OPERATORS) and
      ((Names(LLeft) and not IsTrivial(LRight)) or (Names(LRight) and not IsTrivial(LLeft)));
  end
  else if LKind = N_CASE then
    Result:= (ANode.NamedChildCount > 1) and (Names(ANode.NamedChild(0)) or Names(ANode.NamedChild(1)))
  else if LKind = N_CALL then
    Result:= CallGets;
end;

{ True when the last thing that set AKey before ABefore read it from the data and nothing limited it since. }
function TSec2AllocRun.ReadWithoutLimit(const AKey: string; ABefore: UInt32; out AReadLine: Integer): Boolean;
begin
  Result:= False;
  AReadLine:= 0;
  var LBase: string:= BaseOf(AKey);
  for var LNode: TTSNode in FRoutine.Nodes do
  begin
    if LNode.StartByte >= ABefore then Continue;
    if LNode.NodeType = N_ASSIGN then
    begin
      var LLeft: TTSNode:= LNode.ChildByField(F_LHS);
      if (not LLeft.IsNull) and (LLeft.NodeType = N_INLINE_VAR) then LLeft:= InlineName(LLeft);
      var LTarget: string:= Squeezed(FSrc, LLeft);
      if not MatchStr(LTarget, [AKey, LBase]) then Continue;
      var LType: string:= if LBase = AKey then FRoutine.TypeOf(AKey) else '';
      Result:= (LTarget = AKey) and IsReadFunction(LNode.ChildByField(F_RHS)) and ((LType = '') or MatchStr(LType, WIDE_INTS));
      AReadLine:= Integer(LNode.StartPoint.Row) + 1;
      Continue;
    end;
    var LFilled: string:= if LNode.NodeType = N_CALL then FilledName(LNode) else '';
    if (LFilled <> '') and MatchStr(LFilled, [AKey, LBase]) then
    begin
      Result:= IsWide(AKey);
      AReadLine:= Integer(LNode.StartPoint.Row) + 1;
    end
    else if Result and IsLimit(LNode, AKey) then Result:= False;
  end;
end;

{ True when X of X.Size := N / X.SetSize(N) is a local or parameter declared as some stream. }
function TSec2AllocRun.SizeOfStream(const ATarget: TTSNode): Boolean;
begin
  Result:= (not ATarget.IsNull) and (ATarget.NodeType = N_DOT) and
    FRoutine.TypeOf(Squeezed(FSrc, ATarget.ChildByField(F_LHS))).EndsWith(STREAM_SUFFIX);
end;

procedure TSec2AllocRun.Report(const ASize: TTSNode; const AWhere: string);
begin
  FOut.Add(CmpFinding(FCtx.Path, RULE_ALLOC_SIZE, SEV_WARNING, Format('The size %s is read from the data %s and is not ' +
    'compared with an upper limit: damaged or hostile data can ask for gigabytes (CWE-789). Reject a value above the largest ' +
    'size you accept, or above the bytes that are left, before this line', [Trim(CmpText(FSrc, ASize)), AWhere]), ASize, ASize));
end;

procedure TSec2AllocRun.CheckSize(const ASize: TTSNode; ABefore: UInt32);
begin
  var LKeys: TList<string>:= TList<string>.Create;
  try
    var LDirect: Boolean;
    if not SizeKeys(ASize, LKeys, LDirect) then Exit;
    if LDirect then
    begin
      Report(ASize, 'here');
      Exit;
    end;
    for var LKey: string in LKeys do
    begin
      var LLine: Integer;
      if not ReadWithoutLimit(LKey, ABefore, LLine) then Continue;
      Report(ASize, Format('at line %d', [LLine]));
      Exit;
    end;
  finally
    LKeys.Free;
  end;
end;

procedure TSec2AllocRun.Run;
begin
  for var LNode: TTSNode in FRoutine.Nodes do
  begin
    if LNode.NodeType = N_ASSIGN then
    begin
      var LLeft: TTSNode:= LNode.ChildByField(F_LHS);
      if (LeafOf(FSrc, LLeft) = NAME_SIZE) and SizeOfStream(LLeft) then CheckSize(LNode.ChildByField(F_RHS), LNode.StartByte);
      Continue;
    end;
    if LNode.NodeType <> N_CALL then Continue;
    var LName: string:= LeafOf(FSrc, LNode.ChildByField(F_ENTITY));
    var LArgs: TArray<TTSNode>:= ArgsOf(LNode);
    if Length(LArgs) = 0 then Continue;
    if MatchStr(LName, ALLOC_LAST_ARG) or ((LName = NAME_SETSIZE) and SizeOfStream(LNode.ChildByField(F_ENTITY))) then
      CheckSize(LArgs[High(LArgs)], LNode.StartByte);
  end;
end;

class function TSec2SizeChecks.AllocSize(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  var LCtx: TV151FileCtx:= ACtx;
  var LRoot: TTSNode:= ARoot;
  var LOut: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    EachRoutine(ASrc, ARoot,
      procedure(const ARoutine: TSec2Routine)
      begin
        var LRun: TSec2AllocRun:= TSec2AllocRun.Create(LCtx, ASrc, LRoot, ARoutine, LOut);
        try
          LRun.Run;
        finally
          LRun.Free;
        end;
      end);
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

{ True when a uses clause of the unit names a zlib unit. }
function UsesZlib(const ASrc: TBytes; const ARoot: TTSNode): Boolean;
begin
  Result:= False;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, N_MODULE, LNames);
    for var LName: TTSNode in LNames do
      if ContainsStr(CmpLow(ASrc, LName), NEEDLE_ZLIB) then Exit(True);
  finally
    LNames.Free;
  end;
end;

{ The whole of a decompression stream is copied: CopyFrom(Z), CopyFrom(Z, 0), CopyFrom(Z, Z.Size), LoadFromStream(Z). }
function CopiesAll(const ASrc: TBytes; const ARoutine: TSec2Routine; const AName: string; const AArgs: TArray<TTSNode>): Boolean;
begin
  Result:= False;
  if (Length(AArgs) = 0) or not MatchStr(AName, [NAME_COPYFROM, NAME_LOADFROM]) then Exit;
  var LSource: string:= Squeezed(ASrc, AArgs[0]);
  if not MatchStr(CmpLeaf(ARoutine.TypeOf(LSource)), ZLIB_STREAMS) then Exit;
  Result:= (AName = NAME_LOADFROM) or (Length(AArgs) = 1) or MatchStr(Squeezed(ASrc, AArgs[1]), ['0', LSource + '.size']);
end;

class function TSec2SizeChecks.Decompress(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Result:= nil;
  if not UsesZlib(ASrc, ARoot) then Exit;
  var LFound: TArray<TLintFinding>:= nil;
  EachRoutine(ASrc, ARoot,
    procedure(const ARoutine: TSec2Routine)
    begin
      for var LCall: TTSNode in ARoutine.Nodes do
      begin
        if LCall.NodeType <> N_CALL then Continue;
        var LName: string:= LeafOf(ASrc, LCall.ChildByField(F_ENTITY));
        if MatchStr(LName, ZLIB_WHOLE) or CopiesAll(ASrc, ARoutine, LName, ArgsOf(LCall)) then
          LFound:= LFound + [CmpFinding(AFile, RULE_DECOMPRESS, SEV_WARNING, 'Compressed data is expanded here with no limit on ' +
            'the output: a few kilobytes of hostile input can expand to gigabytes (CWE-409). Read the decompression stream in ' +
            'blocks and stop above the largest size you accept', LCall, LCall)];
      end;
    end);
  Result:= LFound;
end;

{ ---------- TSec2AccessChecks ---------- }

class function TSec2AccessChecks.SddlOpensToWorld(const AText: string): Boolean;

  function Writes(const ARights: string): Boolean;
  begin
    Result:= False;
    if StartsText(SDDL_HEX_PREFIX, ARights) then
    begin
      var LMask: Int64;
      Exit(TryStrToInt64('$' + Copy(ARights, Length(SDDL_HEX_PREFIX) + 1, MaxInt), LMask) and ((LMask and SDDL_WRITE_MASK) <> 0));
    end;
    var I: Integer:= 1;
    while I < Length(ARights) do
    begin
      if MatchStr(Copy(ARights, I, SDDL_TOKEN_LEN), SDDL_WRITE_TOKENS) then Exit(True);
      Inc(I, SDDL_TOKEN_LEN);
    end;
  end;

begin
  Result:= TRegEx.IsMatch(AText, SDDL_OPEN);
  if Result then Exit;
  for var LMatch: TMatch in TRegEx.Matches(AText, SDDL_ACE) do
    if Writes(LMatch.Groups[1].Value) then Exit(True);
end;

class function TSec2AccessChecks.WorldDacl(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;

  function Finding(const ANode: TTSNode; const AWhat: string): TLintFinding;
  begin
    Result:= CmpFinding(AFile, RULE_WORLD_DACL, SEV_WARNING, AWhat + ': any user who can reach the object can write to it or ' +
      'change it (CWE-732). Grant the rights to the owning user, SYSTEM and the group that needs them, or pass no descriptor to ' +
      'get the default one', ANode, ANode);
  end;

  { SetSecurityDescriptorDacl(SD, True, nil, ..) }
  function IsNullDacl(const AName: string; const AArgs: TArray<TTSNode>): Boolean;
  begin
    Result:= (AName = NAME_SETDACL) and (Length(AArgs) = SETDACL_ARGS) and MatchStr(Squeezed(ASrc, AArgs[1]), TRUE_TEXTS) and
      IsNil(ASrc, AArgs[ARG_RIGHTS]);
  end;

  { 2.5 FPFIX25-5: the NULL DACL sits in a routine whose only kernel object is an anonymous pipe (CreatePipe): a pipe with no
    name cannot be opened by another user, the descriptor only lets the child process inherit the handle. }
  function InAnonymousPipeRoutine(const ACall: TTSNode): Boolean;
  begin
    var LRoutine: TTSNode:= ACall.Parent;
    while (not LRoutine.IsNull) and (LRoutine.NodeType <> N_ROUTINE) do
      LRoutine:= LRoutine.Parent;
    if LRoutine.IsNull then Exit(False);
    var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      CollectOwn(LRoutine, [N_CALL], LCalls);
      var LCreators: TRegEx:= TRegEx.Create(NAMED_OBJECT_CREATORS);
      Result:= False;
      for var LOther: TTSNode in LCalls do
      begin
        var LName: string:= LeafOf(ASrc, LOther.ChildByField(F_ENTITY));
        if SameText(LName, NAME_ANON_PIPE) then Result:= True
        else if LCreators.IsMatch(LName) then Exit(False);
      end;
    finally
      LCalls.Free;
    end;
  end;

  { BuildExplicitAccessWithName(EA, 'EVERYONE', <write rights>, <not deny>, ..) }
  function IsWorldEntry(const AName: string; const AArgs: TArray<TTSNode>): Boolean;
  begin
    Result:= MatchStr(AName, NAME_EXPLICIT) and (Length(AArgs) = EXPLICIT_ARGS) and
      ContainsStr(Squeezed(ASrc, AArgs[1]), EVERYONE_TEXT) and TRegEx.IsMatch(Squeezed(ASrc, AArgs[ARG_RIGHTS]), WRITE_RIGHTS) and
      not ContainsStr(Squeezed(ASrc, AArgs[ARG_MODE]), DENY_TEXT);
  end;

begin
  Result:= nil;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ARoot, N_STRING, LNodes);
    for var LText: TTSNode in LNodes do
      if SddlOpensToWorld(CmpText(ASrc, LText)) then
        Result:= Result + [Finding(LText, 'This security descriptor text gives write or full access to everyone')];
    LNodes.Clear;
    CmpCollect(ARoot, N_CALL, LNodes);
    for var LCall: TTSNode in LNodes do
    begin
      var LName: string:= LeafOf(ASrc, LCall.ChildByField(F_ENTITY));
      var LArgs: TArray<TTSNode>:= ArgsOf(LCall);
      if IsNullDacl(LName, LArgs) then
      begin
        if not InAnonymousPipeRoutine(LCall) then
          Result:= Result + [Finding(LCall, 'A nil access list (a NULL DACL) gives full access to everyone')];
      end
      else if IsWorldEntry(LName, LArgs) then
        Result:= Result + [Finding(LCall, 'This access entry gives write or full access to everyone')];
    end;
  finally
    LNodes.Free;
  end;
end;

{ True for a unit of a test framework (DUnitX / DUnit) or one named ...Test(s): a pipe or descriptor there is a test fixture. }
function IsTestUnit(const ASrc: TBytes): Boolean;
begin
  Result:= TRegEx.IsMatch(TEncoding.ANSI.GetString(ASrc), TEST_UNIT, [roIgnoreCase, roMultiLine]);
end;

{ True for @SA where the routine sets SA.lpSecurityDescriptor, and only to nil. }
function NilDescriptor(const ASrc: TBytes; const ARoutine: TSec2Routine; const AArg: string): Boolean;
begin
  Result:= False;
  if not AArg.StartsWith('@') then Exit;
  var LField: string:= Copy(AArg, 2, MaxInt) + DESCRIPTOR_FIELD;
  for var LNode: TTSNode in ARoutine.Nodes do
    if (LNode.NodeType = N_ASSIGN) and (Squeezed(ASrc, LNode.ChildByField(F_LHS)) = LField) then
    begin
      Result:= IsNil(ASrc, LNode.ChildByField(F_RHS));
      if not Result then Exit;
    end;
end;

class function TSec2AccessChecks.PipeDefault(const AFile: string; const ASrc: TBytes; const ARoot: TTSNode): TArray<TLintFinding>;
const
  TEXT_OPEN = 'every user, the anonymous one included, may open it for reading';
  TEXT_INBOUND = 'other users cannot write to this inbound pipe, but another process can own the name first';
begin
  var LFound: TArray<TLintFinding>:= nil;
  if IsTestUnit(ASrc) then Exit(LFound);  // 2.5 FPFIX25-5: a test helper / fixture unit creates its pipes with the default descriptor
  EachRoutine(ASrc, ARoot,
    procedure(const ARoutine: TSec2Routine)
    begin
      for var LCall: TTSNode in ARoutine.Nodes do
      begin
        if (LCall.NodeType <> N_CALL) or not MatchStr(LeafOf(ASrc, LCall.ChildByField(F_ENTITY)), PIPE_NAMES) then Continue;
        var LArgs: TArray<TTSNode>:= ArgsOf(LCall);
        if Length(LArgs) <> PIPE_ARGS then Continue;
        var LAttributes: TTSNode:= LArgs[PIPE_ARGS - 1];
        if not (IsNil(ASrc, LAttributes) or NilDescriptor(ASrc, ARoutine, Squeezed(ASrc, LAttributes))) then Continue;
        var LMode: string:= Squeezed(ASrc, LArgs[1]);
        var LInbound: Boolean:= ContainsStr(LMode, PIPE_INBOUND) and not (ContainsStr(LMode, PIPE_OUTBOUND) or ContainsStr(LMode, PIPE_DUPLEX));
        LFound:= LFound + [CmpFinding(AFile, RULE_PIPE_DEFAULT, if LInbound then SEV_HINT else SEV_WARNING,
          'This named pipe is created with the default security descriptor: ' + (if LInbound then TEXT_INBOUND else TEXT_OPEN) +
          ' (CWE-276). Pass security attributes that name the users who may connect, and add FILE_FLAG_FIRST_PIPE_INSTANCE to ' +
          'the first instance', LCall, LCall)];
      end;
    end);
  Result:= LFound;
end;

{ ---------- TSec2RoleCheck ---------- }

constructor TSec2RoleCheck.Create(const AStore: ISymbolStore; const ACfg: TLintConfig);
begin
  inherited Create;
  FStore:= AStore;
  FCfg:= ACfg;
  FFiles:= TDictionary<Int64, Boolean>.Create;
  FRefs:= TObjectDictionary<Int64, TRefList>.Create([doOwnsValues]);
  FActions:= TDictionary<Int64, Boolean>.Create;
  FChecking:= TDictionary<Int64, Boolean>.Create;
  FAttributes:= TDictionary<Int64, Boolean>.Create;
  FAttrFiles:= TDictionary<Int64, Boolean>.Create;
end;

destructor TSec2RoleCheck.Destroy;
begin
  FAttrFiles.Free;
  FAttributes.Free;
  FChecking.Free;
  FActions.Free;
  FRefs.Free;
  FFiles.Free;
  inherited Destroy;
end;

class function TSec2RoleCheck.NameFits(const AQName: string; const APatterns: TArray<string>): Boolean;
begin
  Result:= False;
  var LFull: string:= LowerCase(AQName);
  var LLeaf: string:= CmpLeaf(LFull);
  for var LText: string in APatterns do
  begin
    var LPattern: string:= LowerCase(Trim(LText));
    if LPattern = '' then Continue;
    Result:= if ContainsStr(LPattern, '.') then MatchesMask(LFull, LPattern) or MatchesMask(LFull, '*.' + LPattern)
      else MatchesMask(LLeaf, LPattern);
    if Result then Exit;
  end;
end;

{ The references written inside a routine, in source order; nil when it has none. }
function TSec2RoleCheck.RefsOf(const ASym: TSymbol): TRefList;
begin
  if not FFiles.ContainsKey(ASym.FileId) then
  begin
    FFiles.Add(ASym.FileId, True);
    for var LRef: TReference in FStore.GetReferencesFromFile(ASym.FileId) do
    begin
      if LRef.EnclosingSymbolId = 0 then Continue;
      var LList: TRefList;
      if not FRefs.TryGetValue(LRef.EnclosingSymbolId, LList) then
      begin
        LList:= TRefList.Create;
        FRefs.Add(LRef.EnclosingSymbolId, LList);
      end;
      LList.Add(LRef);
    end;
  end;
  if not FRefs.TryGetValue(ASym.Id, Result) then Result:= nil;
end;

{ True when a reference calls or reads something the configuration names as a check. }
function TSec2RoleCheck.IsCheckRef(const ARef: TReference): Boolean;
begin
  if not MatchStr(ARef.Kind, [REF_CALL, REF_READ, REF_MEMBER]) then Exit(False);
  Result:= NameFits(ARef.NameText, FCfg.AuthorizationChecks);
  if Result or (ARef.SymbolId = 0) then Exit;
  Result:= NameFits(FStore.GetSymbolById(ARef.SymbolId).QualifiedName, FCfg.AuthorizationChecks);
end;

{ True when the routine or its class carries an attribute the configuration names as a check. }
function TSec2RoleCheck.HasCheckAttribute(const ASym: TSymbol): Boolean;
begin
  if not FAttrFiles.ContainsKey(ASym.FileId) then
  begin
    FAttrFiles.Add(ASym.FileId, True);
    for var LRow: TAttributeRow in FStore.GetAttributes(ASym.FileId) do
      if NameFits(LRow.Name, FCfg.AuthorizationChecks) or NameFits(LRow.Name + ATTRIBUTE_SUFFIX, FCfg.AuthorizationChecks) then
        FAttributes.AddOrSetValue(LRow.SymbolId, True);
  end;
  Result:= FAttributes.ContainsKey(ASym.Id) or ((ASym.ParentId <> 0) and FAttributes.ContainsKey(ASym.ParentId));
end;

{ True when a routine runs a check itself or through the routines it calls. }
function TSec2RoleCheck.ChecksInside(ASymId: Int64; ADepth: Integer): Boolean;
begin
  if FChecking.TryGetValue(ASymId, Result) then Exit;
  Result:= False;
  if ADepth > MAX_HELPER_DEPTH then Exit;
  var LRefs: TRefList:= RefsOf(FStore.GetSymbolById(ASymId));
  if LRefs <> nil then
    for var LRef: TReference in LRefs do
    begin
      Result:= IsCheckRef(LRef) or ((LRef.Kind = REF_CALL) and (LRef.SymbolId <> 0) and (LRef.SymbolId <> ASymId) and
        ChecksInside(LRef.SymbolId, ADepth + 1));
      if Result then Break;
    end;
  { a False found near the depth limit is not the whole answer, so only a full search is kept }
  if Result or (ADepth = 0) then FChecking.AddOrSetValue(ASymId, Result);
end;

{ True when a check runs in the routine before the given position, or guards the routine as an attribute. }
function TSec2RoleCheck.CheckedBefore(const ASym: TSymbol; ALine, ACol: Integer): Boolean;
begin
  Result:= HasCheckAttribute(ASym);
  if Result then Exit;
  var LRefs: TRefList:= RefsOf(ASym);
  if LRefs = nil then Exit;
  for var LRef: TReference in LRefs do
  begin
    if (LRef.StartLine > ALine) or ((LRef.StartLine = ALine) and (LRef.StartCol >= ACol)) then Continue;
    Result:= IsCheckRef(LRef) or ((LRef.Kind = REF_CALL) and (LRef.SymbolId <> 0) and (LRef.SymbolId <> ASym.Id) and
      ChecksInside(LRef.SymbolId, 1));
    if Result then Exit;
  end;
end;

{ True when a row of FindResolvedCallers is a call; False when the site only reads the routine or takes its address. }
function IsCall(const ACaller: TResolvedCaller): Boolean;
begin
  Result:= (ACaller.EdgeKind = '') and (ACaller.Mode = '');
end;

{ The sites that use a routine, also through the interface or ancestor method it implements. }
function TSec2RoleCheck.CallersOf(const ASym: TSymbol): TArray<TResolvedCaller>;
begin
  Result:= FStore.FindResolvedCallers(ASym.Id);
  if ASym.ParentId = 0 then Exit;
  for var LAncestor: TTypeAncestor in FStore.GetTransitiveAncestors(ASym.ParentId) do
  begin
    if LAncestor.SymbolId = 0 then Continue;
    var LMethod: TSymbol:= FStore.FindChildSymbolByName(LAncestor.SymbolId, ASym.Name);
    if LMethod.Id <> 0 then Result:= Result + FStore.FindResolvedCallers(LMethod.Id);
  end;
end;

{ True when an entry routine reaches the position with no check on the way; APath names the routines, entry first. A routine
  whose callers the index cannot name, a call ring and a very long chain are not decided: False. }
function TSec2RoleCheck.OpenPath(const ASym: TSymbol; ALine, ACol: Integer; const AVisited: TArray<Int64>; out APath: string): Boolean;  // dl:ok too-many-exit-points@90cb -- one guard per case the rule does not decide, as the comment above lists
var
  LHasCallers: Boolean;
  LStored: Boolean;

  function Skip(AId: Int64): Boolean;
  begin
    Result:= AId = 0;
    for var LId: Int64 in AVisited do
      if LId = AId then Exit(True);
  end;

  function OpenFrom(ACallerId: Int64; ACallLine, ACallCol: Integer; out AFound: string): Boolean;
  begin
    AFound:= '';
    var LPath: string;
    Result:= (not Skip(ACallerId)) and OpenPath(FStore.GetSymbolById(ACallerId), ACallLine, ACallCol, AVisited + [ASym.Id], LPath);
    if Result then AFound:= LPath + PATH_SEP + ASym.Name;
  end;

begin
  Result:= False;
  APath:= '';
  if (Length(AVisited) >= MAX_PATH_DEPTH) or CheckedBefore(ASym, ALine, ACol) then Exit;
  LHasCallers:= False;
  LStored:= False;
  for var LCaller: TResolvedCaller in CallersOf(ASym) do
  begin
    if LCaller.EnclosingSymbolId = ASym.Id then Continue;
    if not IsCall(LCaller) then
    begin
      LStored:= True;
      Continue;
    end;
    LHasCallers:= True;
    if OpenFrom(LCaller.EnclosingSymbolId, LCaller.CallSiteLine, LCaller.CallSiteCol, APath) then Exit(True);
  end;
  { a routine stored in an event or a procedural variable: the routines that call that variable are its callers }
  var LEdges: TArray<TIndirectEdgeRow>:= FStore.GetIndirectEdges(0, ASym.Id);
  if LStored and (Length(LEdges) = 0) then Exit;  // stored somewhere the index does not follow
  for var LEdge: TIndirectEdgeRow in LEdges do
  begin
    if LEdge.CallerId = 0 then Continue;  // bound in a form file: the handler itself is the entry
    { passed on as an argument: who runs it, and after which check, is not known }
    if not MatchStr(LEdge.Kind, [IE_KIND_METHOD_POINTER, IE_KIND_EVENT]) then Exit;
    for var LFired: TReference in FStore.FindCallersByName(CmpLeaf(LEdge.ViaText)) do
    begin
      if (LFired.Kind <> REF_CALL) or (LFired.EnclosingSymbolId = ASym.Id) then Continue;
      LHasCallers:= True;
      if OpenFrom(LFired.EnclosingSymbolId, LFired.StartLine, LFired.StartCol, APath) then Exit(True);
    end;
  end;
  { a destructor or constructor runs with its object, not on a command }
  if LHasCallers or MatchStr(ASym.Kind.ToText, LIFETIME_KINDS) then Exit;
  { a call the index could not resolve that may mean this routine: same name, its unit in reach }
  if Length(FStore.FindUnresolvedNameCallers(ASym.Name, True, ASym.FileId)) > 0 then Exit;
  APath:= ASym.Name;
  Result:= (Length(FCfg.AuthorizationHandlers) = 0) or NameFits(ASym.QualifiedName, FCfg.AuthorizationHandlers);
end;

{ The routines of the project the configuration names as privileged actions. }
procedure TSec2RoleCheck.CollectActions(const AOut: TList<TSymbol>);
begin
  for var LKind: string in ROUTINE_KINDS do
    for var LSym: TSymbol in FStore.FindSymbolsByKind(LKind, False, MaxInt) do
      if NameFits(LSym.QualifiedName, FCfg.AuthorizationActions) and FActions.TryAdd(LSym.Id, True) then AOut.Add(LSym);
end;

function TSec2RoleCheck.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  if (Length(FCfg.AuthorizationActions) = 0) or (Length(FCfg.AuthorizationChecks) = 0) then Exit;
  var LActions: TList<TSymbol>:= TList<TSymbol>.Create;
  var LSites: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    CollectActions(LActions);
    for var LAction: TSymbol in LActions do
    begin
      { an action that checks for itself needs no check around it }
      if HasCheckAttribute(LAction) or ChecksInside(LAction.Id, 0) then Continue;
      for var LCall: TResolvedCaller in CallersOf(LAction) do
      begin
        { a call from another action is judged where that action is called }
        if (LCall.EnclosingSymbolId = 0) or (not IsCall(LCall)) or FActions.ContainsKey(LCall.EnclosingSymbolId) then Continue;
        { the interface method and the method behind it can both be named as actions }
        if not LSites.TryAdd(Format('%s:%d:%d', [LCall.FullPath, LCall.CallSiteLine, LCall.CallSiteCol]), True) then Continue;
        var LPath: string;
        if not OpenPath(FStore.GetSymbolById(LCall.EnclosingSymbolId), LCall.CallSiteLine, LCall.CallSiteCol, [], LPath) then Continue;
        var LFinding: TLintFinding:= Default(TLintFinding);
        LFinding.RuleId:= RULE_NO_CHECK;
        LFinding.Severity:= SEV_WARNING;
        LFinding.FilePath:= LCall.FullPath;
        LFinding.StartLine:= LCall.CallSiteLine;
        LFinding.StartCol:= LCall.CallSiteCol;
        LFinding.EndLine:= LCall.CallSiteLine;
        LFinding.EndCol:= LCall.CallSiteCol + Length(LAction.Name);
        LFinding.Message:= Format('The privileged action %s is reached with no authorization check (CWE-862). Path: %s. Call ' +
          'one of the configured checks before this line', [LAction.Name, LPath + PATH_SEP + LAction.Name]);
        Result:= Result + [LFinding];
      end;
    end;
  finally
    LSites.Free;
    LActions.Free;
  end;
end;

{ ---------- TV200RuleSec2Rules ---------- }

class procedure TV200RuleSec2Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ALLOC_SIZE, CATEGORY, SEV_WARNING, 'Memory is sized (SetLength, GetMem, AllocMem, ReallocMem, ' +
    'Stream.Size) by a number read from a stream, reader or handle in the same routine, with no comparison with an upper limit ' +
    'in between: damaged or hostile data can ask for gigabytes (CWE-789)'));
  ADecls.Add(V151Rule(RULE_DECOMPRESS, CATEGORY, SEV_WARNING, 'Compressed data is expanded whole (ZDecompress, ' +
    'ZDecompressStream, CopyFrom / LoadFromStream of a decompression stream) with no limit on the output size (CWE-409). ' +
    'Turn it on where compressed data can come from outside', False));
  ADecls.Add(V151Rule(RULE_WORLD_DACL, CATEGORY, SEV_WARNING, 'A security descriptor lets every user write to or control a ' +
    'pipe, file or other kernel object: a NULL DACL, an SDDL text that allows Everyone or Anonymous to write, or an access entry ' +
    'for EVERYONE with write rights (CWE-732)'));
  ADecls.Add(V151Rule(RULE_PIPE_DEFAULT, CATEGORY, SEV_WARNING, 'CreateNamedPipe with no security attributes, or with a nil ' +
    'security descriptor: the default one lets every user read the pipe (CWE-276). A pipe that is only inbound is a hint'));
  ADecls.Add(V151Rule(RULE_NO_CHECK, CATEGORY, SEV_WARNING, 'A privileged action named in the authorization block of the lint ' +
    'configuration is reached from an entry routine with none of the configured checks on the way (CWE-862). Needs --db and the ' +
    'configuration; reports nothing without them. lint-all only', False));
end;

class function TV200RuleSec2Rules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.ShouldKeep(ARule, ARule = RULE_DECOMPRESS)) and ACtx.Wants(ARule);
  end;

  function HasAny(const AText: string; const AWords: array of string): Boolean;
  begin
    Result:= False;
    for var LWord: string in AWords do
      if ContainsStr(AText, LWord) then Exit(True);
  end;

begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LText: string:= LowerCase(TEncoding.ANSI.GetString(LParsed.Src));
  var LRoot: TTSNode:= LParsed.Tree.RootNode;
  if ContainsStr(LText, NEEDLE_READ) and HasAny(LText, ALLOC_NEEDLES) and Enabled(RULE_ALLOC_SIZE) then
    Result:= Result + TSec2SizeChecks.AllocSize(ACtx, LParsed.Src, LRoot);
  if ContainsStr(LText, NEEDLE_ZLIB) and Enabled(RULE_DECOMPRESS) then
    Result:= Result + TSec2SizeChecks.Decompress(ACtx.Path, LParsed.Src, LRoot);
  if HasAny(LText, [NAME_SETDACL, NAME_EXPLICIT[0], SDDL_NEEDLE]) and Enabled(RULE_WORLD_DACL) then
    Result:= Result + TSec2AccessChecks.WorldDacl(ACtx.Path, LParsed.Src, LRoot);
  if ContainsStr(LText, PIPE_NAMES[0]) and Enabled(RULE_PIPE_DEFAULT) then
    Result:= Result + TSec2AccessChecks.PipeDefault(ACtx.Path, LParsed.Src, LRoot);
end;

class function TV200RuleSec2Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or not ACtx.Wants(RULE_NO_CHECK) then Exit;
  if not (SameText(ACtx.NarrowRule, RULE_NO_CHECK) or ACtx.Cfg.ShouldKeep(RULE_NO_CHECK, True)) then Exit;
  var LRun: TSec2RoleCheck:= TSec2RoleCheck.Create(ACtx.Store, ACtx.Cfg);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
