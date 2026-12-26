unit DRagLint.V210.LockRules;

{ Lock misuse: five rules over one unit's parse tree plus the static types the project index holds. No extraction change.

  lock-release-kind-mismatch (error): a read lock given back with the write release of the same lock, or the reverse.
  lock-empty-region (warning, OFF): a lock taken and given back at once, with nothing in between. The same two calls are
    also a way to wait for another thread, and the code cannot tell which one is meant.
  lock-record-copied (warning): a lock that is a record assigned to another variable, or passed by value.
  lock-on-unsuitable-object (warning): a lock taken on a string, a class reference, the global Application or Screen, or on
    an object the routine has just created and no other code can see.
  field-written-under-read-lock (error): a field of the class, or an element of one (FMap[K] := V), assigned (also Inc / Dec /
    Include / Exclude) between BeginRead and
    EndRead of a read-write lock: other readers hold the same lock and read or write the field at the same time.
  lock-taken-twice (error): a TSpinLock or TLightweightMREW taken again by the thread that holds it. Neither is re-entrant, so
    the thread waits for itself. Two read locks of one TLightweightMREW are allowed and stay silent.

  A receiver counts as a lock only by its static type: TCriticalSection, TRTLCriticalSection, TSpinLock,
  TMultiReadExclusiveWriteSynchronizer (TMREWSync, TSimpleRWSync, IReadWriteSync), TLightweightMREW, the Spring types
  ICriticalSection, TInterfacedCriticalSection, Lock and ReadWriteLock, a project alias of one, or a class that descends
  from one. A project type that merely has the same name is not a lock. TMonitor is read from its calls.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: the release does not match the kind of the acquire.</summary>
  RULE_LOCK_KIND = 'lock-release-kind-mismatch';
  /// <summary>Rule id: nothing between the acquire and the release.</summary>
  RULE_LOCK_EMPTY = 'lock-empty-region';
  /// <summary>Rule id: a lock record copied or passed by value.</summary>
  RULE_LOCK_COPIED = 'lock-record-copied';
  /// <summary>Rule id: the object locked on cannot protect anything, or is shared with unrelated code.</summary>
  RULE_LOCK_OBJECT = 'lock-on-unsuitable-object';
  /// <summary>Rule id: a lock that is not re-entrant taken again while it is held.</summary>
  RULE_LOCK_TWICE = 'lock-taken-twice';
  /// <summary>Rule id: a field written while only a read lock is held.</summary>
  RULE_READ_WRITE = 'field-written-under-read-lock';

type
  /// <summary>Checker entry points of the lock-misuse rules; called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. The family has no form, raw-bytes or project-wide check.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210LockRules = class
  public
    /// <summary>Declares the six rule ids (bug-patterns; lock-empty-region is OFF by default, the others ON).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V210.LockRules.TV210LockRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Runs the enabled rules of the family over one .pas file.</summary>
    /// <param name="ACtx">The file being linted; Store must be set, because the rules need resolved types.</param>
    /// <returns>Findings; nil when none, without an index, or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.InReach
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.CMP.Support
  , DRagLint.V169.RcH1
  ;

const
  SEV_ERROR = 'error';
  SEV_WARNING = 'warning';
  CATEGORY = 'bug-patterns';
  N_ASSIGN = 'assignment';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_PARENS = 'exprParens';
  N_IDENT = 'identifier';
  N_STRING = 'literalString';
  N_LAMBDA = 'lambda';
  N_ROUTINE = 'defProc';
  N_ROUTINE_DECL = 'declProc';
  N_ARG = 'declArg';
  N_VAR = 'declVar';
  N_INLINE = 'varDef';
  N_INLINE_INIT = 'varAssignDef';
  N_STATEMENT = 'statement';
  N_STATEMENTS = 'statements';
  N_BLOCK = 'block';
  N_TRY = 'try';
  N_FINALLY = 'kFinally';
  N_WITH = 'with';
  N_GENERIC_DOT = 'genericDot';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_TYPE = 'type';
  SELF_PREFIX = 'self.';
  NAME_CREATE = 'create';
  MONITOR_KEY = 'tmonitor:';
  TYPE_MONITOR = 'TMonitor';
  MAX_ALIAS_HOPS = 4;
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef];
  STRING_TYPES: array[0..6] of string = ('string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring',
    'utf8string', 'shortstring');
  MONITOR_OPEN: array[0..3] of string = ('tmonitor.enter', 'system.tmonitor.enter', 'monitorenter', 'system.monitorenter');
  MONITOR_TRY: array[0..3] of string = ('tmonitor.tryenter', 'system.tmonitor.tryenter', 'monitortryenter',
    'system.monitortryenter');
  MONITOR_CLOSE: array[0..3] of string = ('tmonitor.exit', 'system.tmonitor.exit', 'monitorexit', 'system.monitorexit');
  SECTION_OPEN = 'entercriticalsection';
  SECTION_TRY = 'tryentercriticalsection';
  SECTION_CLOSE = 'leavecriticalsection';
  { calls and members a private lock may be used with and still be private }
  LIFETIME_CALLS: array[0..4] of string = ('freeandnil', 'initializecriticalsection', 'deletecriticalsection',
    'initializecriticalsectionandspincount', 'initializecriticalsectionex');
  LIFETIME_MEMBERS: array[0..3] of string = ('free', 'disposeof', 'destroy', 'initialize');
  OBJECT_CASTS: array[0..1] of string = ('tobject', 'pointer');
  UI_GLOBALS: array[0..1] of string = ('application', 'screen');
  UI_GLOBAL_TYPES: array[0..1] of string = ('tapplication', 'tscreen');
  { a file that names none of these has nothing for the family to read }
  NEEDLES: array[0..15] of string = ('.enter', '.acquire', '.beginread', '.beginwrite', 'monitorenter', 'critical_section',
    'criticalsection', 'spinlock', 'mrew', 'rwsync', 'readwritesync', 'readwritelock', 'multireadexclusivewrite',
    '.tryenter', '.trybeginread', '.trybeginwrite');

type
  TLockFamily = (lfExclusive, lfReadWrite);
  TLockMode = (lmExclusive, lmRead, lmWrite, lmUpgradable);

  { One known lock type. }
  TLockType = record
    Name: string;          // as declared
    UnitName: string;      // the unit that declares it
    Family: TLockFamily;
    IsRecord: Boolean;
    ConstCopies: Boolean;  // small enough that a const parameter is a copy as well
    NeedsProof: Boolean;   // a common word: only when an index holds the declaration
    NoReentry: Boolean;    // a second acquire by the same thread waits for ever
  end;

  { One member that takes or gives back a lock. }
  TLockVerb = record
    Name: string;
    Family: TLockFamily;
    Mode: TLockMode;
    Open: Boolean;
    IsTry: Boolean;
  end;

  { One acquire or release in a routine. }
  TLockEvent = record
    Key: string;       // what names the lock, normalised
    Mode: TLockMode;
    Open: Boolean;
    IsTry: Boolean;
    NoReentry: Boolean;  // the lock's type is not re-entrant
    Node: TTSNode;     // `L.Enter` without an argument list, or the name of the called routine
    Whole: TTSNode;    // the whole call
  end;

const
  LOCK_TYPES: array[0..13] of TLockType = (
    (Name: 'TCriticalSection'; UnitName: 'System.SyncObjs'; Family: lfExclusive),
    (Name: 'TRTLCriticalSection'; UnitName: 'Winapi.Windows'; Family: lfExclusive; IsRecord: True),
    (Name: 'RTL_CRITICAL_SECTION'; UnitName: 'Winapi.Windows'; Family: lfExclusive; IsRecord: True),
    (Name: '_RTL_CRITICAL_SECTION'; UnitName: 'Winapi.Windows'; Family: lfExclusive; IsRecord: True),
    (Name: 'TSpinLock'; UnitName: 'System.SyncObjs'; Family: lfExclusive; IsRecord: True; ConstCopies: True; NoReentry: True),
    (Name: 'TMultiReadExclusiveWriteSynchronizer'; UnitName: 'System.SysUtils'; Family: lfReadWrite),
    (Name: 'TMREWSync'; UnitName: 'System.SysUtils'; Family: lfReadWrite),
    (Name: 'TSimpleRWSync'; UnitName: 'System.SysUtils'; Family: lfReadWrite),
    (Name: 'IReadWriteSync'; UnitName: 'System.SysUtils'; Family: lfReadWrite),
    (Name: 'TLightweightMREW'; UnitName: 'System.SyncObjs'; Family: lfReadWrite; IsRecord: True; NoReentry: True),
    (Name: 'ICriticalSection'; UnitName: 'Spring'; Family: lfExclusive),
    (Name: 'TInterfacedCriticalSection'; UnitName: 'Spring'; Family: lfExclusive),
    (Name: 'Lock'; UnitName: 'Spring'; Family: lfExclusive; IsRecord: True; NeedsProof: True),
    (Name: 'ReadWriteLock'; UnitName: 'Spring'; Family: lfReadWrite; IsRecord: True; NeedsProof: True));
  { the classes a project lock class may descend from }
  LOCK_BASES: array[0..2] of string = ('TCriticalSection', 'TMultiReadExclusiveWriteSynchronizer', 'TSimpleRWSync');

  LOCK_VERBS: array[0..17] of TLockVerb = (
    (Name: 'enter'; Family: lfExclusive; Mode: lmExclusive; Open: True),
    (Name: 'acquire'; Family: lfExclusive; Mode: lmExclusive; Open: True),
    (Name: 'tryenter'; Family: lfExclusive; Mode: lmExclusive; Open: True; IsTry: True),
    (Name: 'leave'; Family: lfExclusive; Mode: lmExclusive),
    (Name: 'release'; Family: lfExclusive; Mode: lmExclusive),
    (Name: 'exit'; Family: lfExclusive; Mode: lmExclusive),
    (Name: 'beginread'; Family: lfReadWrite; Mode: lmRead; Open: True),
    (Name: 'trybeginread'; Family: lfReadWrite; Mode: lmRead; Open: True; IsTry: True),
    (Name: 'endread'; Family: lfReadWrite; Mode: lmRead),
    (Name: 'beginwrite'; Family: lfReadWrite; Mode: lmWrite; Open: True),
    (Name: 'trybeginwrite'; Family: lfReadWrite; Mode: lmWrite; Open: True; IsTry: True),
    (Name: 'endwrite'; Family: lfReadWrite; Mode: lmWrite),
    (Name: 'enterread'; Family: lfReadWrite; Mode: lmRead; Open: True),
    (Name: 'leaveread'; Family: lfReadWrite; Mode: lmRead),
    (Name: 'enterwrite'; Family: lfReadWrite; Mode: lmWrite; Open: True),
    (Name: 'leavewrite'; Family: lfReadWrite; Mode: lmWrite),
    (Name: 'enterupgradableread'; Family: lfReadWrite; Mode: lmUpgradable; Open: True),
    (Name: 'leaveupgradableread'; Family: lfReadWrite; Mode: lmUpgradable));

  MODE_TEXT: array[TLockMode] of string = ('exclusive', 'read', 'write', 'upgradable read');

type
  { What one mention of a local name does with it. }
  TMentionUse = (muEscapes, muNeutral, muCreates, muLocks);

  { The scan of one file. }
  TLockScan = class  // dl:ok high-response@b1fc, god-class@b1fc -- REVIEWED 2026-12-20: one scan object for four rules that share the lock types, the event list and the type cache; REVIEWED 2026-12-20: one scan object for the six lock rules; they share the lock types, the event list and the type cache
  strict private
    FCtx: TV151FileCtx;
    FSrc: TBytes;                          // the parsed text: inactive conditional code is blanks
    FRaw: TBytes;                          // the text on disk, at the same offsets
    FRoot: TTSNode;
    FText: string;                         // the whole file, lower case
    FScope: TRcH1Scope;
    FReader: TExprTypeReader;
    FTypes: TDictionary<string, Integer>;  // type leaf -> index in LOCK_TYPES, -1 = not a lock
    FFindings: TList<TLintFinding>;
    FKind: Boolean;
    FEmpty: Boolean;
    FCopied: Boolean;
    FObject: Boolean;
    FTwice: Boolean;
    FReadWrite: Boolean;
    FRoutines: TDictionary<string, TTSNode>;  // 'class.method' -> its defProc; a null node for an overloaded name
    function Between(AFrom, ATo: UInt32): string;
    function Key(const ANode: TTSNode): string;
    function TypeOf(const ANode: TTSNode): string;
    function DeclaredElsewhere(const AType: TLockType): Boolean;
    function Proven(const AType: TLockType): Boolean;
    function FindLockType(const ALeaf: string): Integer;
    function LockTypeOf(const ALeaf: string): Integer;
    function MonitorIsForeign: Boolean;
    function CallEvent(const ANode: TTSNode; out AEvent: TLockEvent): Boolean;
    function EventOf(const ANode: TTSNode; out AEvent: TLockEvent): Boolean;
    procedure Collect(const ANode: TTSNode; AEvents: TList<TLockEvent>);
    function ProvenPairMismatch(AEvents: TList<TLockEvent>; AIndex: Integer; out AOpened: TLockMode): Boolean;
    function OnlyOtherKindTaken(const ADef: TTSNode; AEvents: TList<TLockEvent>; AIndex: Integer; out AOpened: TLockMode): Boolean;
    procedure CheckKinds(const ADef: TTSNode; AEvents: TList<TLockEvent>);
    procedure CheckEmpty(const ADef: TTSNode; AEvents: TList<TLockEvent>);
    function NamesClass(const ANode: TTSNode): Boolean;
    function CastOperand(const AArg: TTSNode): TTSNode;
    function UnsuitableCast(const AArg: TTSNode): string;
    function IsUiGlobal(const AArg: TTSNode): Boolean;
    procedure CheckMonitorObject(const ACall: TTSNode);
    function CreatedType(const ANode: TTSNode): string;
    function UseOfMember(const ADot, AIdent: TTSNode): TMentionUse;
    function UseOfValue(const AValue: TTSNode; var AType: string): TMentionUse;
    function UseOfArgument(const ACall: TTSNode): TMentionUse;
    function UseOf(const AIdent: TTSNode; var AType: string): TMentionUse;
    procedure CheckPrivateLock(const ADef: TTSNode; const AName: string);
    procedure CheckPrivateLocks(const ADef: TTSNode);
    procedure CheckParameter(const AArg: TTSNode);
    procedure CheckParameters;
    procedure CheckCopy(const AValue: TTSNode);
    procedure CollectRoutines(const ANode: TTSNode);
    function DeclaresName(const ADef: TTSNode; const AName: string): Boolean;
    function TakesLock(const ADef: TTSNode; const AKey: string; AHeld: TLockMode): Boolean;
    procedure CheckCallsUnderLock(const ADef, AHeldFrom, AHeldTo: TTSNode; const ALock: TLockEvent);
    procedure CheckTwice(const ADef: TTSNode; AEvents: TList<TLockEvent>);
    procedure CheckReadWrites(const ADef: TTSNode; AEvents: TList<TLockEvent>);
    procedure CheckScope(const ADef: TTSNode);
    procedure Walk(const ANode: TTSNode);
    procedure Report(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
  public
    constructor Create(const ACtx: TV151FileCtx; const AParsed: TParsedFile; const AText: string);
    destructor Destroy; override;
    function Run(AKind, AEmpty, ACopied, AObject, ATwice, AReadWrite: Boolean): TArray<TLintFinding>;
  end;

{ ---------- node helpers ---------- }

function Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

function IsScope(const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = N_ROUTINE) or (ANode.NodeType = N_LAMBDA);
end;

function InWith(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = N_WITH then Exit(True);
    LUp:= LUp.Parent;
  end;
end;

function SameSpan(const A, B: TTSNode): Boolean;
begin
  Result:= (not A.IsNull) and (not B.IsNull) and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte);
end;

{ The argument nodes of a call; nil when it has none. }
function ArgsOf(const ACall: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  if LArgs.IsNull then Exit;
  for var I: Integer:= 0 to Integer(LArgs.NamedChildCount) - 1 do
    Result:= Result + [LArgs.NamedChild(I)];
end;

{ The names a declaration node declares: the identifiers in front of its type. }
function DeclaredNames(const ASrc: TBytes; const ADecl: TTSNode): TArray<string>;
begin
  Result:= nil;
  var LType: TTSNode:= ADecl.ChildByField(F_TYPE);
  for var I: Integer:= 0 to Integer(ADecl.NamedChildCount) - 1 do
  begin
    var LChild: TTSNode:= ADecl.NamedChild(I);
    if LChild.NodeType <> N_IDENT then Continue;
    if (not LType.IsNull) and (LChild.StartByte >= LType.StartByte) then Break;
    Result:= Result + [CmpLow(ASrc, LChild)];
  end;
end;

{ True when the call is a statement of its own in a statement list, not the branch of an if, a loop or a case. }
function IsPlainStatement(const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  if (not LUp.IsNull) and (LUp.NodeType = N_STATEMENT) then LUp:= LUp.Parent;
  Result:= (not LUp.IsNull) and ((LUp.NodeType = N_BLOCK) or (LUp.NodeType = N_STATEMENTS) or (LUp.NodeType = N_TRY));
end;

{ The try whose finally part holds the call as a statement of its own. }
function FinallyTryOf(const ANode: TTSNode; out ATry: TTSNode): Boolean;
begin
  Result:= False;
  ATry:= Default(TTSNode);
  if not IsPlainStatement(ANode) then Exit;
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and ((LUp.NodeType = N_STATEMENT) or (LUp.NodeType = N_STATEMENTS)) do LUp:= LUp.Parent;
  if LUp.IsNull or (LUp.NodeType <> N_TRY) then Exit;
  for var I: Integer:= 0 to Integer(LUp.ChildCount) - 1 do
    if (LUp.Child(I).NodeType = N_FINALLY) and (LUp.Child(I).StartByte < ANode.StartByte) then Result:= True;
  if Result then ATry:= LUp;
end;

{ ---------- TLockScan: types ---------- }

constructor TLockScan.Create(const ACtx: TV151FileCtx; const AParsed: TParsedFile; const AText: string);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= AParsed.Src;
  FRaw:= AParsed.RawSrc;
  FRoot:= AParsed.Tree.RootNode;
  FText:= AText;
  FScope:= TRcH1Scope.Create(ACtx.Store.FindSymbolsByFile(ACtx.Path));
  FReader:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, FSrc);
  FTypes:= TDictionary<string, Integer>.Create;
  FRoutines:= TDictionary<string, TTSNode>.Create;
  FFindings:= TList<TLintFinding>.Create;
end;

destructor TLockScan.Destroy;
begin
  FFindings.Free;
  FRoutines.Free;
  FTypes.Free;
  FReader.Free;
  FScope.Free;
  inherited Destroy;
end;

procedure TLockScan.Report(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
begin
  FFindings.Add(CmpFinding(FCtx.Path, ARule, ASeverity, AMessage, ANode, ANode));
end;

{ The text on disk between two offsets without blanks, semicolons and call brackets; a comment, a directive and inactive
  conditional code stay in. }
function TLockScan.Between(AFrom, ATo: UInt32): string;
begin
  if ATo <= AFrom then Exit('');
  var LText: TStringBuilder:= TStringBuilder.Create;
  try
    for var Ch: Char in LowerCase(TEncoding.UTF8.GetString(FRaw, Integer(AFrom), Integer(ATo - AFrom))) do
      if (Ch > ' ') and not CharInSet(Ch, [';', '(', ')']) then LText.Append(Ch);
    Result:= LText.ToString;
  finally
    LText.Free;
  end;
end;

function TLockScan.Key(const ANode: TTSNode): string;
begin
  Result:= CmpLow(FSrc, Unwrap(ANode));
  if Result.StartsWith(SELF_PREFIX) then Delete(Result, 1, Length(SELF_PREFIX));
end;

{ The lower-case leaf name of a node's static type; '' when nothing proves one. }
function TLockScan.TypeOf(const ANode: TTSNode): string;
begin
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit('');
  if FReader.Ready and FReader.TypeLeafOf(LNode, Result) then Exit(LowerCase(Result));
  Result:= '';
  if (LNode.NodeType = N_IDENT) and not InWith(LNode) then
    Result:= LowerCase(CmpLeaf(FScope.TypeAt(CmpLow(FSrc, LNode), Integer(LNode.StartPoint.Row) + 1)));
end;

{ True when the file can see a type of this name in another unit than the one the lock comes from. }
function TLockScan.DeclaredElsewhere(const AType: TLockType): Boolean;
begin
  Result:= False;
  for var S: TSymbol in InReach(FCtx.Store, FCtx.FileId, FCtx.Store.FindSymbolsByNameOfKinds(AType.Name, TYPE_KINDS)) do
    if not SameText(S.QualifiedName, AType.UnitName + '.' + AType.Name) then Exit(True);
end;

{ True when an index holds the lock's own declaration and the file names its unit. }
function TLockScan.Proven(const AType: TLockType): Boolean;

  function Holds(const AStore: ISymbolStore): Boolean;
  begin
    Result:= False;
    if AStore = nil then Exit;
    for var S: TSymbol in AStore.FindSymbolsByNameOfKinds(AType.Name, TYPE_KINDS, False) do
      if SameText(S.QualifiedName, AType.UnitName + '.' + AType.Name) then Exit(True);
  end;

begin
  Result:= FText.Contains(LowerCase(AType.UnitName)) and (Holds(FCtx.Store) or Holds(FCtx.LibStore));
end;

function TLockScan.FindLockType(const ALeaf: string): Integer;
begin
  Result:= -1;
  var LName: string:= ALeaf;
  for var LHop: Integer:= 1 to MAX_ALIAS_HOPS do
  begin
    for var I: Integer:= Low(LOCK_TYPES) to High(LOCK_TYPES) do
      if SameText(LOCK_TYPES[I].Name, LName) then
        Exit(if DeclaredElsewhere(LOCK_TYPES[I]) or (LOCK_TYPES[I].NeedsProof and not Proven(LOCK_TYPES[I])) then -1 else I);
    var LAliases: TArray<TSymbol>:= InReach(FCtx.Store, FCtx.FileId, FCtx.Store.FindSymbolsByNameOfKinds(LName, TYPE_KINDS));
    if (Length(LAliases) <> 1) or (LAliases[0].Kind <> skTypeAlias) then Break;
    var LTarget: string:= CmpLeaf(LAliases[0].Signature);
    if LTarget = '' then Break;
    LName:= LTarget;
  end;
  for var LBase: string in LOCK_BASES do
    if FReader.Descends(LName, LBase) = tdYes then Exit(FindLockType(LBase));
end;

function TLockScan.LockTypeOf(const ALeaf: string): Integer;
begin
  if ALeaf = '' then Exit(-1);
  if FTypes.TryGetValue(ALeaf, Result) then Exit;
  Result:= FindLockType(ALeaf);
  FTypes.Add(ALeaf, Result);
end;

{ ---------- TLockScan: acquires and releases ---------- }

function TLockScan.MonitorIsForeign: Boolean;
begin
  Result:= InReach(FCtx.Store, FCtx.FileId, FCtx.Store.FindSymbolsByNameOfKinds(TYPE_MONITOR, TYPE_KINDS)) <> nil;
end;

{ TMonitor.Enter(X), MonitorEnter(X), EnterCriticalSection(X) and their releases. }
function TLockScan.CallEvent(const ANode: TTSNode; out AEvent: TLockEvent): Boolean;
begin
  AEvent:= Default(TLockEvent);
  var LArgs: TArray<TTSNode>:= ArgsOf(ANode);
  if Length(LArgs) <> 1 then Exit(False);
  var LEntity: TTSNode:= ANode.ChildByField(F_ENTITY);
  var LName: string:= CmpLow(FSrc, LEntity);
  var LLeaf: string:= CmpLeaf(LName);
  var LMonitor: Boolean:= MatchStr(LName, MONITOR_OPEN) or MatchStr(LName, MONITOR_TRY) or MatchStr(LName, MONITOR_CLOSE);
  Result:= LMonitor or (LLeaf = SECTION_OPEN) or (LLeaf = SECTION_TRY) or (LLeaf = SECTION_CLOSE);
  if not Result then Exit;
  if LMonitor and MonitorIsForeign then Exit(False);
  AEvent.IsTry:= MatchStr(LName, MONITOR_TRY) or (LLeaf = SECTION_TRY);
  AEvent.Open:= AEvent.IsTry or MatchStr(LName, MONITOR_OPEN) or (LLeaf = SECTION_OPEN);
  AEvent.Key:= (if LMonitor then MONITOR_KEY else '') + Key(LArgs[0]);
  AEvent.Mode:= lmExclusive;
  AEvent.Node:= LEntity;
  AEvent.Whole:= ANode;
end;

function TLockScan.EventOf(const ANode: TTSNode; out AEvent: TLockEvent): Boolean;
begin
  if ANode.NodeType = N_CALL then Exit(CallEvent(ANode, AEvent));
  Result:= False;
  AEvent:= Default(TLockEvent);
  if ANode.NodeType <> N_DOT then Exit;
  var LVerb: string:= CmpLow(FSrc, ANode.ChildByField(F_RHS));
  for var V: TLockVerb in LOCK_VERBS do
    if V.Name = LVerb then
    begin
      var LReceiver: TTSNode:= ANode.ChildByField(F_LHS);
      var LType: Integer:= LockTypeOf(TypeOf(LReceiver));
      if (LType < 0) or (LOCK_TYPES[LType].Family <> V.Family) then Exit;
      AEvent.Key:= Key(LReceiver);
      AEvent.Mode:= V.Mode;
      AEvent.Open:= V.Open;
      AEvent.IsTry:= V.IsTry;
      AEvent.NoReentry:= LOCK_TYPES[LType].NoReentry;
      AEvent.Node:= ANode;
      var LParent: TTSNode:= ANode.Parent;
      AEvent.Whole:= if (LParent.NodeType = N_CALL) and SameSpan(LParent.ChildByField(F_ENTITY), ANode) then LParent else ANode;
      Exit(True);
    end;
end;

{ The events of one routine or anonymous method in source order; a nested one has its own list. }
procedure TLockScan.Collect(const ANode: TTSNode; AEvents: TList<TLockEvent>);
begin
  if ANode.IsNull then Exit;
  var LEvent: TLockEvent;
  if EventOf(ANode, LEvent) then AEvents.Add(LEvent);
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if not IsScope(ANode.NamedChild(I)) then Collect(ANode.NamedChild(I), AEvents);
end;

{ ---------- lock-release-kind-mismatch ---------- }

{ `L.BeginX; try .. finally L.EndY; end` with no other use of L inside: the pair is proven, whatever the rest of the
  routine does. }
function TLockScan.ProvenPairMismatch(AEvents: TList<TLockEvent>; AIndex: Integer; out AOpened: TLockMode): Boolean;
begin
  Result:= False;
  AOpened:= lmExclusive;
  var LClose: TLockEvent:= AEvents[AIndex];
  var LTry: TTSNode;
  if not FinallyTryOf(LClose.Whole, LTry) then Exit;
  var LPrev: Integer:= AIndex - 1;
  while (LPrev >= 0) and (AEvents[LPrev].Key <> LClose.Key) do Dec(LPrev);
  if LPrev < 0 then Exit;
  var LOpen: TLockEvent:= AEvents[LPrev];
  AOpened:= LOpen.Mode;
  if (not LOpen.Open) or LOpen.IsTry or (LOpen.Mode = LClose.Mode) or not IsPlainStatement(LOpen.Whole) then Exit;
  if (LOpen.Whole.EndByte > LTry.StartByte) or (Between(LOpen.Whole.EndByte, LTry.StartByte) <> '') then Exit;
  { the same finally also gives back the kind that was taken: the other release is the caller's lock }
  for var I: Integer:= AIndex + 1 to AEvents.Count - 1 do
    if (AEvents[I].Key = LClose.Key) and (AEvents[I].Node.StartByte < LTry.EndByte) then Exit;
  Result:= True;
end;

{ The routine takes the lock in one kind only, gives that kind back less often than it takes it, and this release is the
  other kind. }
function TLockScan.OnlyOtherKindTaken(const ADef: TTSNode; AEvents: TList<TLockEvent>; AIndex: Integer;
  out AOpened: TLockMode): Boolean;
begin
  AOpened:= lmExclusive;
  Result:= False;
  var LClose: TLockEvent:= AEvents[AIndex];
  var LTaken: Integer:= 0;
  var LGiven: Integer:= 0;
  var LPrev: Integer:= -1;
  for var I: Integer:= 0 to AEvents.Count - 1 do
  begin
    var E: TLockEvent:= AEvents[I];
    if E.Key <> LClose.Key then Continue;
    if I < AIndex then LPrev:= I;
    if E.Open then
    begin
      if (E.Mode = LClose.Mode) or ((LTaken > 0) and (E.Mode <> AOpened)) then Exit;
      AOpened:= E.Mode;
      Inc(LTaken);
    end
    else if E.Mode <> LClose.Mode then Inc(LGiven);
  end;
  if (LPrev < 0) or (LGiven >= LTaken) then Exit;
  { taken and given back at once: a downgrade of the lock the caller holds }
  if AEvents[LPrev].Open and (Between(AEvents[LPrev].Whole.EndByte, LClose.Node.StartByte) = '') then Exit;
  { the matching acquire sits in a nested routine or an anonymous method }
  var LBody: string:= CmpLow(FSrc, ADef);
  for var V: TLockVerb in LOCK_VERBS do
    if V.Open and (V.Mode = LClose.Mode) and LBody.Contains(LClose.Key + '.' + V.Name) then Exit;
  Result:= True;
end;

procedure TLockScan.CheckKinds(const ADef: TTSNode; AEvents: TList<TLockEvent>);
begin
  for var I: Integer:= 0 to AEvents.Count - 1 do
  begin
    if AEvents[I].Open or (AEvents[I].Mode = lmExclusive) then Continue;
    var LOpened: TLockMode;
    if not (ProvenPairMismatch(AEvents, I, LOpened) or OnlyOtherKindTaken(ADef, AEvents, I, LOpened)) then Continue;
    Report(RULE_LOCK_KIND, SEV_ERROR, Format('%s gives back a %s lock, but this routine took a %s lock: the lock it took ' +
      'stays held and the state of the lock is corrupted, so a later caller can hang. Use the release that matches the acquire',
      [CmpText(FSrc, AEvents[I].Node), MODE_TEXT[AEvents[I].Mode], MODE_TEXT[LOpened]]), AEvents[I].Node);
  end;
end;

{ ---------- lock-empty-region ---------- }

procedure TLockScan.CheckEmpty(const ADef: TTSNode; AEvents: TList<TLockEvent>);
const
  EMPTY_TRY = 'tryfinally';
  DESTRUCTOR_HEAD = 'destructor';
  CLASS_HEAD = 'class';
begin
  { a destructor waits this way for the last user of the lock }
  var LHead: string:= CmpLow(FSrc, ADef.ChildByField(F_HEADER));
  if LHead.StartsWith(DESTRUCTOR_HEAD) or LHead.StartsWith(CLASS_HEAD + DESTRUCTOR_HEAD) then Exit;
  for var I: Integer:= 0 to AEvents.Count - 2 do
  begin
    var LOpen: TLockEvent:= AEvents[I];
    var LClose: TLockEvent:= AEvents[I + 1];
    if (not LOpen.Open) or LOpen.IsTry or LClose.Open or (LOpen.Key <> LClose.Key) or (LOpen.Mode <> LClose.Mode) then Continue;
    if not (IsPlainStatement(LOpen.Whole) and IsPlainStatement(LClose.Whole)) then Continue;
    var LGap: string:= Between(LOpen.Whole.EndByte, LClose.Whole.StartByte);
    if (LGap = '') or (LGap = EMPTY_TRY) then
      Report(RULE_LOCK_EMPTY, SEV_WARNING, Format('%s is followed at once by the release: the lock protects nothing. Move the ' +
        'shared work between the two calls or remove both; if waiting for the current owner is the purpose, say so in a ' +
        'comment between them', [CmpText(FSrc, LOpen.Whole)]), LOpen.Whole);
  end;
end;

{ ---------- lock-on-unsuitable-object ---------- }

{ True when a bare name is a class, not a variable. }
function TLockScan.NamesClass(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.NodeType <> N_IDENT then Exit;
  var LName: string:= CmpText(FSrc, ANode);
  if FScope.TypeAt(LName, Integer(ANode.StartPoint.Row) + 1) <> '' then Exit;
  Result:= Length(InReach(FCtx.Store, FCtx.FileId, FCtx.Store.FindSymbolsByNameOfKinds(LName, [skClass]))) > 0;
  if (not Result) and (FCtx.LibStore <> nil) then
    Result:= Length(FCtx.LibStore.FindSymbolsByNameOfKinds(LName, [skClass], False)) > 0;
end;

{ The innermost value under TObject(..) and Pointer(..) casts; AArg itself when it is no such cast. }
function TLockScan.CastOperand(const AArg: TTSNode): TTSNode;
begin
  Result:= AArg;
  while (Result.NodeType = N_CALL) and MatchStr(CmpLow(FSrc, Result.ChildByField(F_ENTITY)), OBJECT_CASTS) do
  begin
    var LArgs: TArray<TTSNode>:= ArgsOf(Result);
    if Length(LArgs) <> 1 then Break;
    Result:= Unwrap(LArgs[0]);
  end;
end;

{ What a value cast to TObject or Pointer really is, when it is no object; '' when it may be one. }
function TLockScan.UnsuitableCast(const AArg: TTSNode): string;
const
  WHAT_STRING = 'a string';
  WHAT_CLASS = 'a class reference';
  TYPE_CLASS = 'tclass';
  MEMBER_CLASS_TYPE = 'classtype';
begin
  Result:= '';
  var LNode: TTSNode:= CastOperand(AArg);
  if SameSpan(LNode, AArg) then Exit;
  var LType: string:= TypeOf(LNode);
  if (LNode.NodeType = N_STRING) or MatchStr(LType, STRING_TYPES) then Exit(WHAT_STRING);
  if NamesClass(LNode) or (LType = TYPE_CLASS) or (CmpLeaf(CmpLow(FSrc, LNode)) = MEMBER_CLASS_TYPE) then Exit(WHAT_CLASS);
  if (LType <> '') and (Length(InReach(FCtx.Store, FCtx.FileId, FCtx.Store.FindSymbolsByNameOfKinds(LType, [skClassRef]))) > 0) then Result:= WHAT_CLASS;
end;

{ The Application or Screen object of the form library. }
function TLockScan.IsUiGlobal(const AArg: TTSNode): Boolean;
const
  FORMS_UNIT = 'forms';
begin
  var LName: string:= CmpLow(FSrc, AArg);
  if not MatchStr(CmpLeaf(LName), UI_GLOBALS) then Exit(False);
  var LType: string:= TypeOf(AArg);
  if LType <> '' then Exit(MatchStr(LType, UI_GLOBAL_TYPES));
  Result:= (AArg.NodeType = N_IDENT) and FText.Contains(FORMS_UNIT) and
    (Length(BareInReach(FCtx.Store, FCtx.FileId,
      FCtx.Store.FindSymbolsByNameOfKinds(LName, [skVarDecl, skField, skProperty, skFunction, skMethod]))) = 0);
end;

procedure TLockScan.CheckMonitorObject(const ACall: TTSNode);
begin
  var LArg: TTSNode:= Unwrap(ArgsOf(ACall)[0]);
  var LWhat: string:= UnsuitableCast(LArg);
  if LWhat <> '' then
    Report(RULE_LOCK_OBJECT, SEV_WARNING, Format('%s is %s, not an object: the monitor is stored in memory that does not ' +
      'belong to it. Lock on a private object created once for this purpose', [CmpText(FSrc, LArg), LWhat]), LArg)
  else if IsUiGlobal(LArg) then
    Report(RULE_LOCK_OBJECT, SEV_WARNING, Format('%s is shared by the whole program: unrelated code can hold the same lock ' +
      'and block this code or deadlock with it. Lock on a private object', [CmpText(FSrc, LArg)]), LArg);
end;

{ `TFoo.Create` or `TFoo.Create(..)`: the lower-case class name; '' for any other expression. }
function TLockScan.CreatedType(const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= Unwrap(ANode);
  if (not LNode.IsNull) and (LNode.NodeType = N_CALL) then LNode:= LNode.ChildByField(F_ENTITY);
  if LNode.IsNull or (LNode.NodeType <> N_DOT) then Exit;
  if CmpLow(FSrc, LNode.ChildByField(F_RHS)) = NAME_CREATE then Result:= CmpLeaf(CmpLow(FSrc, LNode.ChildByField(F_LHS)));
end;

{ A local in `ADot`: the receiver of a lock or lifetime member, or the member name of something else. }
function TLockScan.UseOfMember(const ADot, AIdent: TTSNode): TMentionUse;
begin
  if SameSpan(ADot.ChildByField(F_RHS), AIdent) then Exit(muNeutral);
  var LMember: string:= CmpLow(FSrc, ADot.ChildByField(F_RHS));
  if MatchStr(LMember, LIFETIME_MEMBERS) then Exit(muNeutral);
  Result:= muEscapes;
  for var V: TLockVerb in LOCK_VERBS do
    if V.Name = LMember then Exit(if V.Open then muLocks else muNeutral);
end;

{ A local that receives AValue; a new object sets AType to its class. }
function TLockScan.UseOfValue(const AValue: TTSNode; var AType: string): TMentionUse;
const
  NIL_VALUE = 'nil';
  DEFAULT_CALL = 'default(';
begin
  var LText: string:= CmpLow(FSrc, AValue);
  if (LText = NIL_VALUE) or LText.StartsWith(DEFAULT_CALL) then Exit(muNeutral);
  AType:= CreatedType(AValue);
  Result:= if AType <> '' then muCreates else muEscapes;
end;

{ A local passed to ACall: a lock or lifetime routine keeps it private. }
function TLockScan.UseOfArgument(const ACall: TTSNode): TMentionUse;
begin
  Result:= muEscapes;
  if ACall.IsNull or (ACall.NodeType <> N_CALL) then Exit;
  var LEvent: TLockEvent;
  if CallEvent(ACall, LEvent) then Exit(if LEvent.Open then muLocks else muNeutral);
  if MatchStr(CmpLeaf(CmpLow(FSrc, ACall.ChildByField(F_ENTITY))), LIFETIME_CALLS) then Result:= muNeutral;
end;

function TLockScan.UseOf(const AIdent: TTSNode; var AType: string): TMentionUse;
begin
  var LParent: TTSNode:= AIdent.Parent;
  var LKind: string:= LParent.NodeType;
  if (LKind = N_VAR) or (LKind = N_INLINE) then Exit(muNeutral);
  { `var X := v` is an assignment whose left side declares X }
  if LKind = N_INLINE_INIT then Exit(UseOfValue(LParent.Parent.ChildByField(F_RHS), AType));
  if (LKind = N_ASSIGN) and SameSpan(LParent.ChildByField(F_LHS), AIdent) then
    Exit(UseOfValue(LParent.ChildByField(F_RHS), AType));
  if LKind = N_DOT then Exit(UseOfMember(LParent, AIdent));
  Result:= UseOfArgument(LParent.Parent);
end;

{ Reports a lock on a local that only this call of the routine can see: created here and used for nothing but locking. }
procedure TLockScan.CheckPrivateLock(const ADef: TTSNode; const AName: string);
begin
  var LIdents: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(ADef, N_IDENT, LIdents);
    var LCreated: string:= '';
    var LFirst: TTSNode:= Default(TTSNode);
    for var LIdent: TTSNode in LIdents do
    begin
      if CmpLow(FSrc, LIdent) <> AName then Continue;
      { used by a nested routine or an anonymous method: it may run on another thread }
      var LUp: TTSNode:= LIdent.Parent;
      while not IsScope(LUp) do LUp:= LUp.Parent;
      if not SameSpan(LUp, ADef) then Exit;
      var LType: string:= '';
      var LUse: TMentionUse:= UseOf(LIdent, LType);
      if LUse = muEscapes then Exit;
      if LUse = muCreates then LCreated:= LType;
      if (LUse = muLocks) and LFirst.IsNull then LFirst:= LIdent;
    end;
    if LFirst.IsNull then Exit;
    { a member call is a lock only on a lock type; TMonitor takes any object the routine created }
    var LLock: Integer:= LockTypeOf(if LCreated <> '' then LCreated else TypeOf(LFirst));
    if (LFirst.Parent.NodeType = N_DOT) and (LLock < 0) then Exit;
    if (LCreated = '') and not ((LLock >= 0) and LOCK_TYPES[LLock].IsRecord) then Exit;
    Report(RULE_LOCK_OBJECT, SEV_WARNING, Format('%s belongs to this call alone: every call locks its own copy, so no two ' +
      'threads ever wait for each other. Keep the lock in a field or a unit variable that all callers share',
      [CmpText(FSrc, LFirst)]), LFirst);
  finally
    LIdents.Free;
  end;
end;

procedure TLockScan.CheckPrivateLocks(const ADef: TTSNode);

  procedure Declarations(const ANode: TTSNode; ANames: TList<string>);
  begin
    if (ANode.NodeType = N_VAR) or (ANode.NodeType = N_INLINE) or (ANode.NodeType = N_INLINE_INIT) then
      ANames.AddRange(DeclaredNames(FSrc, ANode));
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
      if not IsScope(ANode.NamedChild(I)) then Declarations(ANode.NamedChild(I), ANames);
  end;

begin
  var LNames: TList<string>:= TList<string>.Create;
  try
    Declarations(ADef, LNames);
    for var LName: string in LNames do CheckPrivateLock(ADef, LName);
  finally
    LNames.Free;
  end;
end;

{ ---------- lock-record-copied ---------- }

procedure TLockScan.CheckParameter(const AArg: TTSNode);
const
  K_VAR = 'kVar';
  K_OUT = 'kOut';
  K_CONST = 'kConst';
  K_CONSTREF = 'kConstref';
  REF_ATTRIBUTE = '[ref]';
begin
  var LType: TTSNode:= AArg.ChildByField(F_TYPE);
  if LType.IsNull or CmpLow(FSrc, AArg).Contains(REF_ATTRIBUTE) then Exit;
  var LConst: Boolean:= False;
  for var I: Integer:= 0 to Integer(AArg.ChildCount) - 1 do
  begin
    var LKind: string:= AArg.Child(I).NodeType;
    if (LKind = K_VAR) or (LKind = K_OUT) or (LKind = K_CONSTREF) then Exit;
    if LKind = K_CONST then LConst:= True;
  end;
  { a pointer, an array or a generic is not a plain type name }
  var LText: string:= CmpLow(FSrc, LType);
  if LText.Contains('<') then Exit;
  var LLock: Integer:= LockTypeOf(CmpLeaf(LText));
  if (LLock < 0) or not LOCK_TYPES[LLock].IsRecord or (LConst and not LOCK_TYPES[LLock].ConstCopies) then Exit;
  Report(RULE_LOCK_COPIED, SEV_WARNING, Format('%s passes the lock record %s as a copy%s: the routine locks its own copy and ' +
    'protects nothing. Pass it as a var parameter', [CmpText(FSrc, AArg), LOCK_TYPES[LLock].Name,
    if LConst then ' (a const parameter this small goes by value)' else '']), AArg);
end;

{ Every parameter list once: at the declaration, or at the body of a routine that has no separate declaration. }
procedure TLockScan.CheckParameters;

  function IsBodyHeader(const ADecl: TTSNode): Boolean;
  begin
    Result:= (ADecl.Parent.NodeType = N_ROUTINE) and SameSpan(ADecl.Parent.ChildByField(F_HEADER), ADecl);
  end;

begin
  var LDecls: TList<TTSNode>:= TList<TTSNode>.Create;
  var LDeclared: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LArgs: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CmpCollect(FRoot, N_ROUTINE_DECL, LDecls);
    for var LDecl: TTSNode in LDecls do
      if not IsBodyHeader(LDecl) then LDeclared.AddOrSetValue(CmpLow(FSrc, LDecl.ChildByField(F_NAME)), True);
    for var LDecl: TTSNode in LDecls do
    begin
      var LName: TTSNode:= LDecl.ChildByField(F_NAME);
      if IsBodyHeader(LDecl) and (LName.IsNull or (LName.NodeType = N_GENERIC_DOT) or
        LDeclared.ContainsKey(CmpLow(FSrc, LName))) then Continue;
      LArgs.Clear;
      CmpCollect(LDecl, N_ARG, LArgs);
      for var LArg: TTSNode in LArgs do CheckParameter(LArg);
    end;
  finally
    LArgs.Free;
    LDeclared.Free;
    LDecls.Free;
  end;
end;

{ The value of an assignment: a variable, field or parameter that is a lock record. }
procedure TLockScan.CheckCopy(const AValue: TTSNode);
begin
  var LValue: TTSNode:= Unwrap(AValue);
  if LValue.IsNull or not ((LValue.NodeType = N_IDENT) or (LValue.NodeType = N_DOT)) then Exit;
  var LLock: Integer:= LockTypeOf(TypeOf(LValue));
  if (LLock < 0) or not LOCK_TYPES[LLock].IsRecord then Exit;
  { a call without brackets returns a new value, not a copy of a lock in use }
  var LLeaf: string:= CmpLeaf(CmpLow(FSrc, LValue));
  var LRoutines: TArray<TSymbol>:= FCtx.Store.FindSymbolsByNameOfKinds(LLeaf, [skFunction, skMethod, skConstructor]);
  if LValue.NodeType = N_IDENT then LRoutines:= BareInReach(FCtx.Store, FCtx.FileId, LRoutines)
  else LRoutines:= InReach(FCtx.Store, FCtx.FileId, LRoutines);
  if (LLeaf = NAME_CREATE) or (LRoutines <> nil) then Exit;
  Report(RULE_LOCK_COPIED, SEV_WARNING, Format('%s is a lock record (%s) and is copied here: the copy has its own state, so the ' +
    'two do not exclude each other, and a copy of a held or initialised lock is corrupt. Share one lock, through a ' +
    'pointer or a class', [CmpText(FSrc, LValue), LOCK_TYPES[LLock].Name]), LValue);
end;

{ ---------- the walk ---------- }

{ ---------- lock-taken-twice ---------- }

procedure TLockScan.CollectRoutines(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = N_ROUTINE then
  begin
    var LHeader: TTSNode:= ANode.ChildByField(F_HEADER);
    var LName: TTSNode:= if LHeader.IsNull then Default(TTSNode) else LHeader.ChildByField(F_NAME);
    if (not LName.IsNull) and (LName.NodeType = N_GENERIC_DOT) then
    begin
      var LKey: string:= CmpLow(FSrc, LName);
      if FRoutines.ContainsKey(LKey) then FRoutines[LKey]:= Default(TTSNode) else FRoutines.Add(LKey, ANode);
    end;
  end;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do CollectRoutines(ANode.NamedChild(I));
end;

{ True when the routine declares AName itself, as a parameter or a variable. }
function TLockScan.DeclaresName(const ADef: TTSNode; const AName: string): Boolean;

  function Visit(const ANode: TTSNode): Boolean;
  begin
    Result:= False;
    if ANode.IsNull then Exit;
    if MatchStr(ANode.NodeType, [N_ARG, N_VAR, N_INLINE, N_INLINE_INIT]) and MatchStr(AName, DeclaredNames(FSrc, ANode)) then Exit(True);
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
      if Visit(ANode.NamedChild(I)) then Exit(True);
  end;

begin
  Result:= Visit(ADef);
end;

{ A second acquire waits for ever unless both are read locks. }
function Conflicts(AHeld, ASecond: TLockMode): Boolean;
begin
  Result:= (AHeld <> lmRead) or (ASecond <> lmRead);
end;

{ True when every call of the routine takes the lock AKey: its first use of the lock is an acquire in the statement list of
  the routine itself, with no way out in front of it. }
function TLockScan.TakesLock(const ADef: TTSNode; const AKey: string; AHeld: TLockMode): Boolean;
begin
  Result:= False;
  var LBody: TTSNode:= ADef.ChildByField('body');
  if LBody.IsNull or DeclaresName(ADef, AKey) then Exit;
  var LEvents: TList<TLockEvent>:= TList<TLockEvent>.Create;
  try
    Collect(ADef, LEvents);
    for var E: TLockEvent in LEvents do
      if E.Key = AKey then
      begin
        var LStatement: TTSNode:= if E.Whole.Parent.NodeType = N_STATEMENT then E.Whole.Parent else E.Whole;
        if not E.Open or E.IsTry or not Conflicts(AHeld, E.Mode) then Exit;
        Exit(SameSpan(LStatement.Parent, LBody) and not ContainsStr(Between(LBody.StartByte, LStatement.StartByte), 'exit'));
      end;
  finally
    LEvents.Free;
  end;
end;

{ The calls of methods of the same class between two nodes, directly by name or through Self. }
procedure TLockScan.CheckCallsUnderLock(const ADef, AHeldFrom, AHeldTo: TTSNode; const ALock: TLockEvent);
var
  LClass: string;

  procedure Visit(const ANode: TTSNode);
  begin
    if ANode.IsNull or IsScope(ANode) then Exit;
    if (ANode.StartByte >= AHeldFrom.EndByte) and (ANode.EndByte <= AHeldTo.StartByte) then
    begin
      var LName: TTSNode:= Default(TTSNode);
      if ANode.NodeType = N_CALL then LName:= ANode.ChildByField(F_ENTITY)
      else if ((ANode.NodeType = N_IDENT) or (ANode.NodeType = N_DOT)) and (ANode.Parent.NodeType = N_STATEMENT) then LName:= ANode;
      var LKey: string:= if LName.IsNull then '' else Key(LName);
      var LCallee: TTSNode;
      if (LKey <> '') and not LKey.Contains('.') and not InWith(ANode) and not DeclaresName(ADef, LKey)  // dl:ok boolean-expression-complexity@ce32 -- REVIEWED 2026-12-20: one guard per way the call is not a plain call of a method of this class
        and FRoutines.TryGetValue(LClass + '.' + LKey, LCallee) and not LCallee.IsNull and TakesLock(LCallee, ALock.Key, ALock.Mode) then
        Report(RULE_LOCK_TWICE, SEV_ERROR, Format('%s takes the lock %s, which this routine already holds (%s, line %d): the lock ' +
          'is not re-entrant, so the thread waits for itself for ever (CWE-764). Call a version that expects the lock to be held',
          [CmpText(FSrc, LName), CmpText(FSrc, ALock.Node.ChildByField(F_LHS)), MODE_TEXT[ALock.Mode],
           Integer(ALock.Node.StartPoint.Row) + 1]), LName);
    end;
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Visit(ANode.NamedChild(I));
  end;

begin
  var LHeader: TTSNode:= ADef.ChildByField(F_HEADER);
  if LHeader.IsNull or ALock.Key.Contains('.') or DeclaresName(ADef, ALock.Key) then Exit;
  var LName: TTSNode:= LHeader.ChildByField(F_NAME);
  if LName.IsNull or (LName.NodeType <> N_GENERIC_DOT) then Exit;
  LClass:= CmpLow(FSrc, LName.ChildByField(F_LHS));
  Visit(ADef.ChildByField('body'));
end;

{ `L.Enter; try .. finally L.Exit; end` holds L between the two calls; so does a plain pair in one statement list. Only the
  next use of the lock after the acquire is read: anything behind it depends on what that use did. }
procedure TLockScan.CheckTwice(const ADef: TTSNode; AEvents: TList<TLockEvent>);
begin
  for var I: Integer:= 0 to AEvents.Count - 1 do
  begin
    var LHeld: TLockEvent:= AEvents[I];
    if not (LHeld.Open and LHeld.NoReentry) or LHeld.IsTry or not IsPlainStatement(LHeld.Whole) then Continue;
    var LNext: Integer:= I + 1;
    while (LNext < AEvents.Count) and (AEvents[LNext].Key <> LHeld.Key) do Inc(LNext);
    if LNext = AEvents.Count then Continue;
    var LSecond: TLockEvent:= AEvents[LNext];
    { a way out between the two, or a second acquire in another branch or loop pass than the first }
    var LList: TTSNode:= if LHeld.Whole.Parent.NodeType = N_STATEMENT then LHeld.Whole.Parent.Parent else LHeld.Whole.Parent;
    if (LSecond.Whole.StartByte < LHeld.Whole.EndByte) or (LSecond.Whole.StartByte > LList.EndByte) then Continue;
    if not LSecond.Open then
    begin
      CheckCallsUnderLock(ADef, LHeld.Whole, LSecond.Whole, LHeld);
      Continue;
    end;
    if LSecond.IsTry or not Conflicts(LHeld.Mode, LSecond.Mode) then Continue;
    Report(RULE_LOCK_TWICE, SEV_ERROR, Format('%s is taken here (%s) while this routine still holds it (%s, line %d): the lock is ' +
      'not re-entrant, so the thread waits for itself for ever (CWE-764). Release it first, or take the write lock from the start',
      [CmpText(FSrc, LSecond.Node.ChildByField(F_LHS)), MODE_TEXT[LSecond.Mode], MODE_TEXT[LHeld.Mode],
       Integer(LHeld.Node.StartPoint.Row) + 1]), LSecond.Node);
  end;
end;

{ ---------- field-written-under-read-lock ---------- }

{ `L.BeginRead; .. L.EndRead` in one statement list (directly or through a try): a write of a field between the two. A routine
  that takes the write lock in between (an upgrade) is not read. }
procedure TLockScan.CheckReadWrites(const ADef: TTSNode; AEvents: TList<TLockEvent>);
var
  LFrom, LTo: UInt32;
  LClass: string;

  { The field a statement node writes, or a null node. }
  function WrittenField(const ANode: TTSNode): TTSNode;
  begin
    Result:= Default(TTSNode);
    var LTarget: TTSNode:= Default(TTSNode);
    if ANode.NodeType = N_ASSIGN then
    begin
      LTarget:= Unwrap(ANode.ChildByField(F_LHS));
      { FMap[Key] := V: the element of a field is written through the field }
      while (not LTarget.IsNull) and (LTarget.NodeType = 'exprSubscript') do LTarget:= Unwrap(LTarget.ChildByField(F_ENTITY));
    end
    else if (ANode.NodeType = N_CALL) and MatchStr(CmpLow(FSrc, ANode.ChildByField(F_ENTITY)), ['inc', 'dec', 'include', 'exclude']) then
    begin
      var LArgs: TArray<TTSNode>:= ArgsOf(ANode);
      if Length(LArgs) > 0 then LTarget:= Unwrap(LArgs[0]);
    end;
    if LTarget.IsNull then Exit;
    if (LTarget.NodeType = N_DOT) and (CmpLow(FSrc, LTarget.ChildByField(F_LHS)) = 'self') then LTarget:= LTarget.ChildByField(F_RHS);
    if (LTarget.NodeType = N_IDENT) and not InWith(LTarget)
      and FScope.IsFieldAt(CmpLow(FSrc, LTarget), Integer(LTarget.StartPoint.Row) + 1, LClass) then Result:= LTarget;
  end;

  procedure Visit(const ANode: TTSNode);
  begin
    if ANode.IsNull or IsScope(ANode) or (ANode.EndByte <= LFrom) or (ANode.StartByte >= LTo) then Exit;
    if ANode.StartByte >= LFrom then
    begin
      var LField: TTSNode:= WrittenField(ANode);
      if not LField.IsNull then
        Report(RULE_READ_WRITE, SEV_ERROR, Format('%s is written while only the read lock is held: other threads hold the same read ' +
          'lock and read or write %0:s at the same time (CWE-362). Take the write lock for this', [CmpText(FSrc, LField)]), LField);
    end;
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Visit(ANode.NamedChild(I));
  end;

begin
  LClass:= '';
  for var I: Integer:= 0 to AEvents.Count - 1 do
  begin
    var LOpen: TLockEvent:= AEvents[I];
    if not LOpen.Open or LOpen.IsTry or (LOpen.Mode <> lmRead) or not IsPlainStatement(LOpen.Whole) then Continue;
    var LNext: Integer:= I + 1;
    while (LNext < AEvents.Count) and (AEvents[LNext].Key <> LOpen.Key) do Inc(LNext);
    if (LNext = AEvents.Count) or AEvents[LNext].Open or (AEvents[LNext].Mode <> lmRead) then Continue;
    if LClass = '' then LClass:= FScope.ClassAt(Integer(LOpen.Whole.StartPoint.Row) + 1);
    if LClass = '' then Exit;
    LFrom:= LOpen.Whole.EndByte;
    LTo:= AEvents[LNext].Whole.StartByte;
    for var K: Integer:= 0 to Integer(ADef.NamedChildCount) - 1 do Visit(ADef.NamedChild(K));
  end;
end;

procedure TLockScan.CheckScope(const ADef: TTSNode);
begin
  var LEvents: TList<TLockEvent>:= TList<TLockEvent>.Create;
  try
    { the scope node itself is passed, so Collect starts at its children's level and skips only nested scopes }
    Collect(ADef, LEvents);
    if FKind then CheckKinds(ADef, LEvents);
    if FEmpty then CheckEmpty(ADef, LEvents);
    if FTwice then CheckTwice(ADef, LEvents);
    if FReadWrite then CheckReadWrites(ADef, LEvents);
    if not FObject then Exit;
    for var E: TLockEvent in LEvents do
      if E.Open and E.Key.StartsWith(MONITOR_KEY) then CheckMonitorObject(E.Whole);
    CheckPrivateLocks(ADef);
  finally
    LEvents.Free;
  end;
end;

procedure TLockScan.Walk(const ANode: TTSNode);
begin
  if ANode.IsNull then Exit;
  if IsScope(ANode) then CheckScope(ANode)
  else if FCopied and (ANode.NodeType = N_ASSIGN) then CheckCopy(ANode.ChildByField(F_RHS));
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Walk(ANode.NamedChild(I));
end;

function TLockScan.Run(AKind, AEmpty, ACopied, AObject, ATwice, AReadWrite: Boolean): TArray<TLintFinding>;
begin
  FReadWrite:= AReadWrite;
  FTwice:= ATwice;
  if FTwice then CollectRoutines(FRoot);
  FKind:= AKind;
  FEmpty:= AEmpty;
  FCopied:= ACopied;
  FObject:= AObject;
  if FCopied then CheckParameters;
  Walk(FRoot);
  Result:= FFindings.ToArray;
end;

{ ---------- TV210LockRules ---------- }

class procedure TV210LockRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LOCK_KIND, CATEGORY, SEV_ERROR, 'A read lock is given back with the write release of the same ' +
    'read-write lock, or a write lock with the read release. Needs --db'));
  ADecls.Add(V151Rule(RULE_LOCK_EMPTY, CATEGORY, SEV_WARNING, 'A lock is taken and given back at once, with nothing in between. ' +
    'A destructor and a pair with a comment between the calls are not reported. Needs --db', False));
  ADecls.Add(V151Rule(RULE_LOCK_COPIED, CATEGORY, SEV_WARNING, 'A lock that is a record (TRTLCriticalSection, TSpinLock, ' +
    'TLightweightMREW, Spring Lock / ReadWriteLock) is assigned to another variable or passed by value: the copy protects ' +
    'nothing. Needs --db'));
  ADecls.Add(V151Rule(RULE_LOCK_OBJECT, CATEGORY, SEV_WARNING, 'A lock is taken on a string, a class reference, the global ' +
    'Application or Screen, or on an object that only this call of the routine can see. Needs --db'));
  ADecls.Add(V151Rule(RULE_LOCK_TWICE, CATEGORY, SEV_ERROR, 'A TSpinLock or TLightweightMREW is taken again by the routine that ' +
    'holds it, directly or in a method of the same class it calls: the lock is not re-entrant and the thread waits for itself ' +
    '(CWE-764). Needs --db'));
  ADecls.Add(V151Rule(RULE_READ_WRITE, CATEGORY, SEV_ERROR, 'A field of the class is written between BeginRead and EndRead ' +
    'of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db', False));
end;

class function TV210LockRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Enabled(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LKind: Boolean:= Enabled(RULE_LOCK_KIND);
  var LEmpty: Boolean:= Enabled(RULE_LOCK_EMPTY);
  var LCopied: Boolean:= Enabled(RULE_LOCK_COPIED);
  var LObject: Boolean:= Enabled(RULE_LOCK_OBJECT);
  var LTwice: Boolean:= Enabled(RULE_LOCK_TWICE);
  var LReadWrite: Boolean:= Enabled(RULE_READ_WRITE);
  var LAny: Boolean:= LKind or LEmpty or LCopied;
  LAny:= LAny or LObject or LTwice or LReadWrite;
  if not LAny then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LText: string:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
  var LFound: Boolean:= False;
  for var LNeedle: string in NEEDLES do LFound:= LFound or LText.Contains(LNeedle);
  if not LFound then Exit;
  var LScan: TLockScan:= TLockScan.Create(ACtx, LParsed, LText);
  try
    Result:= LScan.Run(LKind, LEmpty, LCopied, LObject, LTwice, LReadWrite);
  finally
    LScan.Free;
  end;
end;

end.
