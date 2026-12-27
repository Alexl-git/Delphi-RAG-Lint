unit DRagLint.V270.LockPlaces;

{ 2.8 -- which lock a call takes or gives back, and which locks a routine holds at a place; for main-thread-deadlock.

  A lock is known by the declaration of its variable or field (symbol id), never by its text, and by the way from an object
  to it: a unit variable, or a chain of fields from Self or from a unit variable. A local variable, a threadvar, a parameter, an array
  element and the result of a function name no lock here.

  Held means: the lock is taken by a statement of its own that every way to the place runs through, and nothing in between
  gives it back. A release under a condition counts as a release. A routine that only takes a lock (or only gives one
  back) counts as the take (the release) of its caller. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

type
  /// <summary>Where the way to a lock begins.</summary>
  /// <remarks>lrOther: at a local, a parameter or a result; only the field itself is known then.</remarks>
  TLockRoot = (lrOther, lrGlobal, lrSelf);

  /// <summary>One variable or field that holds a lock, and the way to it.</summary>
  TLockPlace = record
    /// <summary>Symbol id of the unit variable, class variable or field; 0 = not known.</summary>
    DeclId: Int64;
    /// <summary>The class that declares the field; 0 for a variable.</summary>
    OwnerId: Int64;
    Root: TLockRoot;
    /// <summary>The symbol ids of the way, each after a dot.</summary>
    Trail: string;
    /// <summary>The class that declares the first field after Self; 0 when the way does not begin at Self.</summary>
    FirstOwnerId: Int64;
    /// <summary>The object is locked by TMonitor.</summary>
    IsMonitor: Boolean;
    /// <summary>As written.</summary>
    Shown: string;
  end;

  /// <summary>What a call does with a lock.</summary>
  /// <remarks>laShare: a read lock. laGive with DeclId 0: a lock that cannot be read is given back.</remarks>
  TLockAct = (laNone, laTake, laShare, laGive);

  /// <summary>A lock that is held at a place.</summary>
  THeldLock = record
    Place: TLockPlace;
    IsShared: Boolean;
    /// <summary>Where it was taken.</summary>
    Path: string;
    Line: Integer;
  end;

  /// <summary>Reads the locks of the routines of one project.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TLockPlaces = class
  strict private type
    TKnown = record
      Id: Int64;
      OwnerId: Int64;
      IsField: Boolean;
    end;
    { What a routine does with locks of its caller. }
    TNet = record
      Taken: TArray<THeldLock>;
      Given: TArray<Int64>;
    end;
    TFamily = (faNone, faExclusive, faReadWrite, faList);
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FNames: TObjectDictionary<Int64, TDictionary<Int64, TKnown>>;   // routine -> place -> the variable named there
    FNets: TDictionary<Int64, TNet>;
    FActing: TDictionary<Int64, Integer>;          // the routines with a lock call, their own or behind a call
    FEvents: TDictionary<Int64, TArray<Integer>>;  // routine -> its nodes that take or give a lock
    function CanAct(ARoutine: TPathRoutine): Boolean;
    function EventsOf(ARoutine: TPathRoutine): TArray<Integer>;
    function NamesOf(ARoutine: TPathRoutine): TDictionary<Int64, TKnown>;
    function FamilyOf(const AType: TFlowType): TFamily;
    function MemberAct(ARoutine: TPathRoutine; const ANode: TPathNode; out APlace: TLockPlace): TLockAct;
    function NetOf(ARoutine: TPathRoutine): TNet;
    procedure Pass(ARoutine: TPathRoutine; const ANode: TPathNode; AHeld: TList<THeldLock>; AIsTaken: Boolean; var AGiven: TArray<Int64>);
  public
    /// <summary>Creates the reader; reads nothing yet.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>The variable or field an expression names.</summary>
    /// <param name="ARoutine">The routine the expression stands in.</param>
    /// <param name="ANode">The expression.</param>
    /// <param name="APlace">The place.</param>
    /// <returns>False for anything but a unit variable, a class variable or a field.</returns>
    function PlaceOf(ARoutine: TPathRoutine; const ANode: TTSNode; out APlace: TLockPlace): Boolean;
    /// <summary>What a call does with a lock.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ANode">The call.</param>
    /// <param name="APlace">The lock.</param>
    /// <returns>laNone for any other call, for an attempt (TryEnter) and for one with a time limit; also for a take of a lock
    /// that cannot be read.</returns>
    function ActAt(ARoutine: TPathRoutine; const ANode: TPathNode; out APlace: TLockPlace): TLockAct;
    /// <summary>Removes the locks a routine gives back before a place, and adds those it takes.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ANode">The place, a call of that routine.</param>
    /// <param name="AHeld">Locks held when the routine starts; changed to those held at the place. A place that begins at Self
    /// means the Self of this routine for the added ones.</param>
    /// <returns>How many of the first entries were there before.</returns>
    function HeldAt(ARoutine: TPathRoutine; const ANode: TPathNode; var AHeld: TArray<THeldLock>): Integer;
    /// <summary>Whether a routine takes a lock, itself or by a call that returns with the lock held.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <returns>False when HeldAt can add nothing in it.</returns>
    function CanHold(ARoutine: TPathRoutine): Boolean;
    /// <summary>A place of a called routine, seen from its caller.</summary>
    /// <param name="ACaller">The calling routine.</param>
    /// <param name="AVia">The call.</param>
    /// <param name="AInner">The place in the called routine.</param>
    /// <returns>AInner when it does not begin at Self, or Self is the same object.</returns>
    function FromCaller(ACaller: TPathRoutine; const AVia: TPathNode; const AInner: TLockPlace): TLockPlace;
    property Scope: TFlowScope read FScope;
  end;

/// <summary>The nearest anonymous method around a node.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>A null node when it stands in none.</returns>
function LambdaAround(const ANode: TTSNode): TTSNode;

/// <summary>Whether two anonymous methods are the same; two null nodes are.</summary>
/// <param name="ALeft">One.</param>
/// <param name="ARight">The other.</param>
/// <returns>True for the same place in the source.</returns>
function IsSameLambda(const ALeft, ARight: TTSNode): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.Core.Model
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V270.LightIndex
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  ;

const
  DOT = '.';
  COL_FACTOR = 100000;  { line * factor + column: one key per place }
  WORD_SELF = 'Self';
  WORD_INHERITED = 'inherited';
  MONITOR = 'TMonitor';
  UNKNOWN_LOCK = 0;
  { a statement of its own: directly in one of these }
  LISTS: array[0..4] of string = ('block', 'statements', 'try', 'repeat', 'exceptionElse');
  EXCLUSIVE_TYPES: array[0..7] of string = ('TCriticalSection', 'TRTLCriticalSection', 'RTL_CRITICAL_SECTION', '_RTL_CRITICAL_SECTION',
    'TMutex', 'TSpinLock', 'ICriticalSection', 'TInterfacedCriticalSection');
  READ_WRITE_TYPES: array[0..3] of string = ('TMultiReadExclusiveWriteSynchronizer', 'TMREWSync', 'TLightweightMREW', 'IReadWriteSync');
  LIST_TYPES: array[0..0] of string = ('TThreadList');
  SQL_NAMES =
    'SELECT r.start_line, r.start_col, s.id, s.kind, COALESCE(s.parent_id, 0) FROM refs r ' +
    'LEFT JOIN member_accesses m ON m.ref_id = r.id AND m.accessor_kind = ''field'' ' +
    'JOIN symbols s ON s.id = COALESCE(m.accessor_symbol_id, r.symbol_id) ' +
    'WHERE r.enclosing_symbol_id = %d AND r.kind <> ''call'' AND s.kind IN (''field'', ''var'') ' +
    'AND COALESCE(s.directives, '''') <> ''' + VAR_DIRECTIVE_THREADVAR + '''';   { each thread has its own }

type
  TVerbKind = (vkExclusive, vkReadWrite, vkList);
  TVerb = record
    Name: string;
    Kind: TVerbKind;
    Act: TLockAct;
  end;

const
  VERBS: array[0..9] of TVerb = (
    (Name: 'Enter'; Kind: vkExclusive; Act: laTake),
    (Name: 'Acquire'; Kind: vkExclusive; Act: laTake),
    (Name: 'Leave'; Kind: vkExclusive; Act: laGive),
    (Name: 'Release'; Kind: vkExclusive; Act: laGive),
    (Name: 'BeginWrite'; Kind: vkReadWrite; Act: laTake),
    (Name: 'EndWrite'; Kind: vkReadWrite; Act: laGive),
    (Name: 'BeginRead'; Kind: vkReadWrite; Act: laShare),
    (Name: 'EndRead'; Kind: vkReadWrite; Act: laGive),
    (Name: 'LockList'; Kind: vkList; Act: laTake),
    (Name: 'UnlockList'; Kind: vkList; Act: laGive));

function LambdaAround(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while not Result.IsNull and (Result.NodeType <> V210_LAMBDA) do Result:= Result.Parent;
end;

function IsSameLambda(const ALeft, ARight: TTSNode): Boolean;
begin
  Result:= ALeft.IsNull and ARight.IsNull or V210Same(ALeft, ARight);
end;

{ The statement a call makes up, `L.Enter;` or `V := X.LockList;`; null when it is a part of something else. }
function StatementOf(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while not Result.IsNull and not MatchStr(Result.NodeType, [V210_STATEMENT, V210_ASSIGN]) do
  begin
    Result:= Result.Parent;
    if not Result.IsNull and not MatchStr(Result.NodeType, [V210_DOT, V210_CALL, V210_STATEMENT, V210_ASSIGN]) then Exit(Default(TTSNode));
  end;
end;

{ Every way to APlace runs through the call: its statement list goes on to APlace. A null APlace is the end of ABody. }
function RunsBefore(const ACall, APlace, ABody: TTSNode): Boolean;
begin
  var LStatement: TTSNode:= StatementOf(ACall);
  if LStatement.IsNull then Exit(False);
  if (LStatement.NodeType = V210_ASSIGN) and not LStatement.Parent.IsNull and (LStatement.Parent.NodeType = V210_STATEMENT) then
    LStatement:= LStatement.Parent;
  var LList: TTSNode:= LStatement.Parent;
  if LList.IsNull or not MatchStr(LList.NodeType, LISTS) then Exit(False);
  if not APlace.IsNull then Exit((LList.StartByte <= APlace.StartByte) and (LList.EndByte >= APlace.EndByte));
  while not V210Same(LList, ABody) do
  begin
    if LList.IsNull or not MatchStr(LList.NodeType, LISTS) then Exit(False);
    LList:= LList.Parent;
  end;
  Result:= True;
end;

constructor TLockPlaces.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FNames:= TObjectDictionary<Int64, TDictionary<Int64, TKnown>>.Create([doOwnsValues]);
  FNets:= TDictionary<Int64, TNet>.Create;
  FEvents:= TDictionary<Int64, TArray<Integer>>.Create;
end;

destructor TLockPlaces.Destroy;
begin
  FEvents.Free;
  FActing.Free;
  FNets.Free;
  FNames.Free;
  inherited Destroy;
end;

{ The fields and unit variables a routine names, by place. A property that reads a field stands for the field. }
function TLockPlaces.NamesOf(ARoutine: TPathRoutine): TDictionary<Int64, TKnown>;
var
  LNames: TDictionary<Int64, TKnown>;
begin
  if FNames.TryGetValue(ARoutine.Id, Result) then Exit;
  LNames:= TDictionary<Int64, TKnown>.Create;
  FNames.Add(ARoutine.Id, LNames);
  PathQuery(FPaths.Ctx, Format(SQL_NAMES, [ARoutine.Id]),
    procedure(ARow: TArray<string>)
    var
      LKnown: TKnown;
    begin
      LKnown.Id:= StrToInt64(ARow[2]);
      LKnown.IsField:= ARow[3] = 'field';
      LKnown.OwnerId:= if LKnown.IsField then StrToInt64(ARow[4]) else 0;
      LNames.AddOrSetValue(StrToInt64(ARow[0]) * COL_FACTOR + StrToInt(ARow[1]), LKnown);
    end);
  Result:= LNames;
end;

function TLockPlaces.PlaceOf(ARoutine: TPathRoutine; const ANode: TTSNode; out APlace: TLockPlace): Boolean;
var
  LKnown: TKnown;
  LOuter: TLockPlace;
begin
  APlace:= Default(TLockPlace);
  Result:= False;
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  var LIsDot: Boolean:= LNode.NodeType = V210_DOT;
  var LLeaf: TTSNode:= if LIsDot then LNode.ChildByField(V210_F_RHS) else LNode;
  if LLeaf.IsNull or (LLeaf.NodeType <> V210_IDENT) then Exit;
  var LKey: Int64:= (Int64(LLeaf.StartPoint.Row) + 1) * COL_FACTOR + TAstParseCache.CharCol(ARoutine.Path, LLeaf.StartPoint);
  if not NamesOf(ARoutine).TryGetValue(LKey, LKnown) then
  begin
    if not FPaths.IsLight(ARoutine.Path) then Exit;
    { asked again for every call of the routine: also remembered when it names nothing }
    LKnown.IsField:= FindLightName(FScope, ARoutine, LNode, LKnown.Id, LKnown.OwnerId) and (LKnown.OwnerId <> 0);
    NamesOf(ARoutine).Add(LKey, LKnown);
  end;
  if LKnown.Id = 0 then Exit;
  Result:= True;
  APlace.DeclId:= LKnown.Id;
  APlace.OwnerId:= LKnown.OwnerId;
  APlace.Shown:= FScope.Text(ARoutine, LNode);
  APlace.Trail:= DOT + IntToStr(LKnown.Id);
  if not LKnown.IsField then APlace.Root:= lrGlobal
  else if LIsDot and not SameText(FScope.Text(ARoutine, LNode.ChildByField(V210_F_LHS)), WORD_SELF) then
  begin
    if not PlaceOf(ARoutine, LNode.ChildByField(V210_F_LHS), LOuter) then Exit;
    APlace.Root:= LOuter.Root;
    APlace.FirstOwnerId:= LOuter.FirstOwnerId;
    APlace.Trail:= LOuter.Trail + APlace.Trail;
  end
  else if LIsDot or (FScope.WithsAround(ARoutine, LNode) = nil) then
  begin
    APlace.Root:= lrSelf;
    APlace.FirstOwnerId:= LKnown.OwnerId;
  end;
end;

function TLockPlaces.FamilyOf(const AType: TFlowType): TFamily;
begin
  Result:= faNone;
  var LNames: TArray<string>:= [AType.Name];
  for var LId: Int64 in FScope.ChainOf(AType.ClassId) do LNames:= LNames + [FScope.ClassName(LId)];
  if AType.ClassId <> 0 then LNames:= LNames + [FScope.OutsideOf(AType.ClassId)];
  for var LName: string in LNames do
  begin
    var LBare: string:= Copy(LName, 1, Pos('<', LName + '<') - 1);
    if MatchText(LBare, EXCLUSIVE_TYPES) then Exit(faExclusive);
    if MatchText(LBare, READ_WRITE_TYPES) then Exit(faReadWrite);
    if MatchText(LBare, LIST_TYPES) then Exit(faList);
  end;
end;

{ `L.Enter`, `L.BeginRead`, `L.LockList` and their releases. }
function TLockPlaces.MemberAct(ARoutine: TPathRoutine; const ANode: TPathNode; out APlace: TLockPlace): TLockAct;
const
  FAMILIES: array[TVerbKind] of TFamily = (faExclusive, faReadWrite, faList);
begin
  Result:= laNone;
  APlace:= Default(TLockPlace);
  var LUp: TTSNode:= ANode.Node.Parent;
  if LUp.IsNull or (LUp.NodeType <> V210_DOT) then Exit;
  for var LVerb: TVerb in VERBS do
    if SameText(LVerb.Name, ARoutine.Calls[ANode.Call].Name) then
    begin
      var LLock: TTSNode:= LUp.ChildByField(V210_F_LHS);
      if FamilyOf(FScope.TypeOf(ARoutine, LLock)) <> FAMILIES[LVerb.Kind] then Exit;
      if PlaceOf(ARoutine, LLock, APlace) or (LVerb.Act = laGive) then Result:= LVerb.Act;
      Exit;
    end;
end;

function TLockPlaces.ActAt(ARoutine: TPathRoutine; const ANode: TPathNode; out APlace: TLockPlace): TLockAct;
begin
  APlace:= Default(TLockPlace);
  var LCall: TPathCall:= ARoutine.Calls[ANode.Call];
  var LIsMonitor: Boolean:= MatchText(LCall.Name, ['MonitorEnter', 'MonitorExit']) or
    MatchText(LCall.Name, ['Enter', 'Exit']) and MatchText(LCall.Receiver, [MONITOR, 'System.' + MONITOR]);
  var LIsSection: Boolean:= MatchText(LCall.Name, ['EnterCriticalSection', 'LeaveCriticalSection']);
  if not (LIsMonitor or LIsSection) then Exit(MemberAct(ARoutine, ANode, APlace));
  { a second argument is the time limit of TMonitor.Enter }
  var LArgs: TArray<TTSNode>:= PathArgsOf(ANode.Node);
  if Length(LArgs) <> 1 then Exit(laNone);
  var LKnown: Boolean:= PlaceOf(ARoutine, LArgs[0], APlace);
  APlace.IsMonitor:= LIsMonitor;
  if not ContainsText(LCall.Name, 'Enter') then Exit(laGive);
  Result:= if LKnown then laTake else laNone;
end;

function IsGiven(const ALock: THeldLock; ADeclId: Int64): Boolean;
begin
  Result:= (ADeclId = UNKNOWN_LOCK) or (ALock.Place.DeclId = ADeclId);
end;

{ Two entries say the same: one lock, held in one way, taken at one place. Shared and exclusive are two. }
function IsSameHold(const ALeft, ARight: THeldLock): Boolean;
begin
  Result:= (ALeft.Place.DeclId = ARight.Place.DeclId) and (ALeft.Place.Root = ARight.Place.Root) and
    (ALeft.Place.FirstOwnerId = ARight.Place.FirstOwnerId) and (ALeft.Place.Trail = ARight.Place.Trail) and
    (ALeft.Place.IsMonitor = ARight.Place.IsMonitor) and (ALeft.IsShared = ARight.IsShared) and
    (ALeft.Line = ARight.Line) and (ALeft.Path = ARight.Path);
end;

{ AHeld stays a set. Without that a chain of routines that each call the next one twice doubles the list at every level. }
procedure Hold(AHeld: TList<THeldLock>; const ALock: THeldLock);
begin
  for var LThere: THeldLock in AHeld do
    if IsSameHold(LThere, ALock) then Exit;
  AHeld.Add(ALock);
end;

{ One call on the way: what it takes is added when AIsTaken, what it gives back is removed. A release of a lock that was not
  taken here goes to AGiven. }
procedure TLockPlaces.Pass(ARoutine: TPathRoutine; const ANode: TPathNode; AHeld: TList<THeldLock>; AIsTaken: Boolean;
  var AGiven: TArray<Int64>);
var
  LLock: THeldLock;
  LTarget: TPathRoutine;

  procedure Give(ADeclId: Int64);
  begin
    var LFound: Boolean:= False;
    for var I: Integer:= AHeld.Count - 1 downto 0 do
      if IsGiven(AHeld[I], ADeclId) then
      begin
        AHeld.Delete(I);
        LFound:= True;
      end;
    { one entry per lock, for the same reason as in Hold }
    if (not LFound or (ADeclId = UNKNOWN_LOCK)) and not TArray.Contains<Int64>(AGiven, ADeclId) then AGiven:= AGiven + [ADeclId];
  end;

begin
  LLock:= Default(THeldLock);
  var LAct: TLockAct:= ActAt(ARoutine, ANode, LLock.Place);
  if LAct = laGive then Give(LLock.Place.DeclId)
  else if LAct <> laNone then
  begin
    if not AIsTaken then Exit;
    LLock.IsShared:= LAct = laShare;
    LLock.Path:= ARoutine.Path;
    LLock.Line:= ARoutine.Calls[ANode.Call].Line;
    Hold(AHeld, LLock);
  end
  else if FPaths.Find(ARoutine.Calls[ANode.Call].TargetId, LTarget) then
  begin
    var LNet: TNet:= NetOf(LTarget);
    for var LDeclId: Int64 in LNet.Given do Give(LDeclId);
    if AIsTaken then
      for LLock in LNet.Taken do
      begin
        var LSeen: THeldLock:= LLock;
        LSeen.Place:= FromCaller(ARoutine, ANode, LLock.Place);
        Hold(AHeld, LSeen);
      end;
  end;
end;

{ False: nothing in the routine or behind its calls has the name of a lock call, so its source need not be read. }
function TLockPlaces.CanAct(ARoutine: TPathRoutine): Boolean;
begin
  if FActing = nil then
    FActing:= FPaths.Distances(
      function(const ACall: TPathCall): Boolean
      begin
        Result:= MatchText(ACall.Name, ['MonitorEnter', 'MonitorExit', 'EnterCriticalSection', 'LeaveCriticalSection']) or
          SameText(ACall.Name, 'Exit') and (ACall.Receiver <> '');
        for var LVerb: TVerb in VERBS do Result:= Result or SameText(LVerb.Name, ACall.Name);
      end, MaxInt);
  Result:= FActing.ContainsKey(ARoutine.Id);
end;

{ The nodes at which Pass does something, by their index in NodesOf. }
function TLockPlaces.EventsOf(ARoutine: TPathRoutine): TArray<Integer>;
var
  LPlace: TLockPlace;
  LTarget: TPathRoutine;
begin
  if FEvents.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= nil;
  if CanAct(ARoutine) then
  begin
    var LNodes: TArray<TPathNode>:= FPaths.NodesOf(ARoutine);
    for var I: Integer:= 0 to High(LNodes) do
    begin
      var LActs: Boolean:= ActAt(ARoutine, LNodes[I], LPlace) <> laNone;
      if not LActs and FPaths.Find(ARoutine.Calls[LNodes[I].Call].TargetId, LTarget) then
      begin
        var LNet: TNet:= NetOf(LTarget);
        LActs:= (LNet.Taken <> nil) or (LNet.Given <> nil);
      end;
      if LActs then Result:= Result + [I];
    end;
  end;
  FEvents.Add(ARoutine.Id, Result);
end;

{ The locks a routine still holds when it returns, and those it gives back without having taken them. }
function TLockPlaces.NetOf(ARoutine: TPathRoutine): TNet;
begin
  if FNets.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= Default(TNet);
  FNets.Add(ARoutine.Id, Result);   // a routine that calls itself
  if not CanAct(ARoutine) then Exit;
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  if LBody.IsNull then Exit;
  var LHeld: TList<THeldLock>:= TList<THeldLock>.Create;
  try
    for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
      if not LNode.InLambda then Pass(ARoutine, LNode, LHeld, RunsBefore(LNode.Node, Default(TTSNode), LBody), Result.Given);
    Result.Taken:= LHeld.ToArray;
  finally
    LHeld.Free;
  end;
  FNets.AddOrSetValue(ARoutine.Id, Result);
end;

function TLockPlaces.HeldAt(ARoutine: TPathRoutine; const ANode: TPathNode; var AHeld: TArray<THeldLock>): Integer;
begin
  var LEvents: TArray<Integer>:= EventsOf(ARoutine);
  if LEvents = nil then Exit(Length(AHeld));
  var LNodes: TArray<TPathNode>:= FPaths.NodesOf(ARoutine);
  if LNodes[LEvents[0]].Node.StartByte >= ANode.Node.StartByte then Exit(Length(AHeld));
  var LLambda: TTSNode:= LambdaAround(ANode.Node);
  var LOwn: TList<THeldLock>:= TList<THeldLock>.Create;
  try
    var LGiven: TArray<Int64>:= nil;
    for var LEvent: Integer in LEvents do
    begin
      var LNode: TPathNode:= LNodes[LEvent];
      if LNode.Node.StartByte >= ANode.Node.StartByte then Break;
      if IsSameLambda(LambdaAround(LNode.Node), LLambda) then
        Pass(ARoutine, LNode, LOwn, RunsBefore(LNode.Node, ANode.Node, Default(TTSNode)), LGiven);
    end;
    var LBefore: TArray<THeldLock>:= nil;
    for var LLock: THeldLock in AHeld do
    begin
      var LIsGone: Boolean:= False;
      for var LDeclId: Int64 in LGiven do LIsGone:= LIsGone or IsGiven(LLock, LDeclId);
      if not LIsGone then LBefore:= LBefore + [LLock];
    end;
    Result:= Length(LBefore);
    AHeld:= LBefore + LOwn.ToArray;
  finally
    LOwn.Free;
  end;
end;

function TLockPlaces.CanHold(ARoutine: TPathRoutine): Boolean;
var
  LPlace: TLockPlace;
  LTarget: TPathRoutine;
begin
  Result:= False;
  if not CanAct(ARoutine) then Exit;
  for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
    if (ActAt(ARoutine, LNode, LPlace) in [laTake, laShare]) or
      FPaths.Find(ARoutine.Calls[LNode.Call].TargetId, LTarget) and (NetOf(LTarget).Taken <> nil) then Exit(True);
end;

function TLockPlaces.FromCaller(ACaller: TPathRoutine; const AVia: TPathNode; const AInner: TLockPlace): TLockPlace;
var
  LOuter: TLockPlace;
begin
  Result:= AInner;
  if AInner.Root <> lrSelf then Exit;
  var LUp: TTSNode:= AVia.Node.Parent;
  if not LUp.IsNull and (LUp.NodeType = V210_DOT) then
  begin
    var LObject: TTSNode:= LUp.ChildByField(V210_F_LHS);
    if MatchText(FScope.Text(ACaller, LObject), [WORD_SELF, WORD_INHERITED]) then Exit;
    Result.FirstOwnerId:= 0;
    Result.Root:= lrOther;
    if not PlaceOf(ACaller, LObject, LOuter) then Exit;
    Result.Root:= LOuter.Root;
    Result.FirstOwnerId:= LOuter.FirstOwnerId;
    Result.Trail:= LOuter.Trail + AInner.Trail;
  end
  else if FScope.WithsAround(ACaller, AVia.Node) <> nil then
  begin
    Result.Root:= lrOther;
    Result.FirstOwnerId:= 0;
  end;
end;

end.
