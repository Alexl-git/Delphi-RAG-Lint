unit DRagLint.Query.Flow;

{ 2.7 -- what a routine starts: direct calls, window messages, timers, event properties. Everything is computed when it is
  asked, from the index and the parse tree of the one routine; nothing is stored.

  A call the index is sure of is high; one it marked as ambiguous is medium; an override or one of several implementations is
  low. Property accessors are calls. A callback that is passed as an argument is an event of medium confidence. A call whose
  receiver has an unknown class, while the project has routines of that name, gets a line of its own. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.Messages
  , DRagLint.Query.Flow.Events
  , DRagLint.Query.Flow.LifeCycle
  , DRagLint.Query.Flow.Fields
  , DRagLint.Query.Flow.Windowing
  ;

type
  /// <summary>The links that leave one routine.</summary>
  /// <remarks>Owned by TFlowGraph.</remarks>
  TFlowRoutine = class
  strict private
    FId: Int64;
    FName: string;
    FPath: string;
    FLine: Integer;
    FLinks: TArray<TFlowLink>;
    FOutside: TFlowOutside;
    FSourceMissing: Boolean;
  public
    /// <summary>Creates the row.</summary>
    /// <param name="AId">Symbol id.</param>
    /// <param name="AName">Qualified name.</param>
    /// <param name="APath">File of the body; of the declaration when there is no body.</param>
    /// <param name="ALine">First line there.</param>
    constructor Create(AId: Int64; const AName, APath: string; ALine: Integer);
    property Id: Int64 read FId;
    property Name: string read FName;
    property Path: string read FPath;
    property Line: Integer read FLine;
    /// <summary>First what runs inside the routine in source order, then posted messages, then timers.</summary>
    property Links: TArray<TFlowLink> read FLinks write FLinks;
    /// <summary>What it starts outside the project.</summary>
    property Outside: TFlowOutside read FOutside write FOutside;
    /// <summary>The body is not where the index says: no body, or the source changed since the last index run.</summary>
    property SourceMissing: Boolean read FSourceMissing write FSourceMissing;
  end;

  /// <summary>Answers what the routines of one project start.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them. A routine is read once.</remarks>
  TFlowGraph = class
  strict private type
    TEdge = record
      TargetId: Int64;
      IsCertain: Boolean;
      IsAddress: Boolean;
      Line: Integer;
      Col: Integer;
    end;
  strict private
    FPaths: TCallPaths;
    FScope: TFlowScope;
    FMessages: TFlowMessages;
    FEvents: TFlowEvents;
    FLifeCycle: TFlowLifeCycle;
    FFields: TFlowFields;
    FWindowing: TFlowWindowing;
    FRoutines: TObjectDictionary<Int64, TFlowRoutine>;
    FBelow: TObjectDictionary<Int64, TList<Int64>>;     // a method -> its overrides and implementations
    FNames: TDictionary<string, Integer>;               // lower-case bare name -> number of project routines
    FSources: TObjectDictionary<Int64, TList<TFlowLink>>;   // nil until the first question backward
    FUnread: Integer;
    procedure LoadSources;
    procedure LoadBelow;
    function ConditionOf(ARoutine: TPathRoutine; const ANode: TTSNode): string;
    function BaseOf(ARoutine: TPathRoutine; AKind: TFlowKind; const ANode: TTSNode): TFlowLink;
    function EdgesOf(ARoutine: TPathRoutine): TArray<TEdge>;
    function BelowOf(ARoutineId: Int64): TArray<Int64>;
    procedure AddTarget(const ABase: TFlowLink; ATargetId: Int64; AWithOverrides: Boolean; ALinks: TList<TFlowLink>);
    procedure AddCall(ARoutine: TPathRoutine; const ANode: TPathNode; const AEdges: TArray<TEdge>; ALinks: TList<TFlowLink>;
      var AOutside: TFlowOutside);
    procedure AddUnbound(ARoutine: TPathRoutine; const ANode: TPathNode; const ABase: TFlowLink; ALinks: TList<TFlowLink>;
      var AOutside: TFlowOutside);
    function TakeTimerProc(const ACall: TTSNode; ATargetId: Int64; ALinks: TList<TFlowLink>): Boolean;
    procedure AddCallbacks(ARoutine: TPathRoutine; const AEdges: TArray<TEdge>; ALinks: TList<TFlowLink>);
    procedure AddAccessors(ARoutine: TPathRoutine; ALinks: TList<TFlowLink>);
    procedure AddInherited(ARoutine: TPathRoutine; ALinks: TList<TFlowLink>);
    class function Tidy(ALinks: TList<TFlowLink>): TArray<TFlowLink>; static;
  public
    /// <summary>Opens the graph of one project.</summary>
    /// <param name="AStore">The project index; must outlive this object.</param>
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>The routine with its links.</summary>
    /// <param name="AId">Symbol id of a routine.</param>
    /// <returns>Owned by the graph. Without links when the project has no body for it.</returns>
    function Routine(AId: Int64): TFlowRoutine;
    /// <summary>The links that lead to a routine.</summary>
    /// <param name="AId">Symbol id of a routine.</param>
    /// <returns>Links whose TargetId and Target are the routine that starts it; Line is the place there. The sure ones first.</returns>
    /// <remarks>The first call reads every routine of the project.</remarks>
    function SourcesOf(AId: Int64): TArray<TFlowLink>;
    /// <summary>What starts a routine without a call in the project: component events and messages of Windows.</summary>
    /// <param name="AId">Symbol id of a routine.</param>
    /// <returns>nil when there is nothing.</returns>
    function OriginsOf(AId: Int64): TArray<TFlowOrigin>;
    /// <summary>The component events a name means.</summary>
    /// <param name="AName">`tmrAuto`, `TfrmMain.tmrAuto.OnTimer`, any case.</param>
    /// <returns>One row per event with a handler; nil when there is none.</returns>
    function OriginsNamed(const AName: string): TArray<TFlowOrigin>;
    /// <summary>Routines SourcesOf could not read: no body found, or the file changed since the last index run.</summary>
    property Unread: Integer read FUnread;
  end;

/// <summary>The calls of all files of an index.</summary>
/// <param name="AStore">The project index; must outlive the answer.</param>
/// <returns>A new object; the caller frees it.</returns>
function ProjectPaths(const AStore: ISymbolStore): TCallPaths;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Defaults
  , System.Math
  , DRagLint.Lint.Config
  , DRagLint.V151.Api
  , DRagLint.V210.Ast
  , DRagLint.V270.LiveCode
  , DRagLint.Storage.SQLite
  ;

const
  CERTAIN = 'certain';
  ADDRESS = 'address';
  WORD_INHERITED = 'inherited';
  N_INHERITED = 'inherited';
  N_CASE = 'case';
  N_CASE_LABEL = 'caseCase';
  N_WHILE = 'while';
  ACCESS_WRITE = 'write';
  MAX_CONDITION = 60;
  SQL_PATHS = 'SELECT path FROM files';
  SQL_BELOW = 'SELECT base_symbol_id, impl_symbol_id FROM dispatch_edges ORDER BY base_symbol_id, impl_symbol_id';
  SQL_EDGES = 'SELECT ce.target_symbol_id, ce.confidence, %s, r.start_line, r.start_col FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE %s';
  SQL_ACCESSORS = 'SELECT m.accessor_symbol_id, m.mode, r.name_text, r.start_line, r.start_col FROM refs r JOIN member_accesses m ON ' +
    'm.ref_id = r.id WHERE %s AND m.accessor_kind = ''method'' AND m.accessor_symbol_id IS NOT NULL';
  SQL_PLACE = 'SELECT s.qualified_name, f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.id = %d';

  INTRINSICS: array[0..11] of string = ('Exit', 'Break', 'Continue', 'Assigned', 'Inc', 'Dec', 'Length', 'SizeOf', 'Ord', 'Low', 'High', 'Integer');
  NOT_CONDITION = 'not (%s)';
  CASE_CONDITION = 'case %s of %s';
  WHILE_CONDITION = 'while %s';
  NOTE_AMBIGUOUS = 'the index is not sure of this target';
  NOTE_OVERRIDE = 'candidate: an override or implementation';
  NOTE_LAMBDA = 'in an anonymous method: may run later';
  NOTE_CALLBACK = 'passed as a callback';
  NOTE_NO_BODY = 'no body in the project';
  NOTE_RECEIVER = 'the class of %s is only known at run time; %d project routine(s) have this name';
  SET_TIMER = 'SetTimer';
  TIMER_PROC = 'TimerProc';     { TFNTimerProc(@Tick), TIMERPROC(@Tick) }
  VIA_READ = 'reads %s';
  VIA_WRITE = 'writes %s';

constructor TFlowRoutine.Create(AId: Int64; const AName, APath: string; ALine: Integer);
begin
  inherited Create;
  FId:= AId;
  FName:= AName;
  FPath:= APath;
  FLine:= ALine;
end;

function ProjectPaths(const AStore: ISymbolStore): TCallPaths;
var
  LFiles: TArray<string>;
begin
  var LContext: TV151ProjectCtx:= TV151ProjectCtx.Make(AStore, nil, Default(TLintConfig), '', nil, '');
  PathQuery(LContext, SQL_PATHS,
    procedure(ARow: TArray<string>)
    begin
      LFiles:= LFiles + [ARow[0]];
    end);
  LContext.FilePaths:= LFiles;
  Result:= TCallPaths.Create(LContext);
end;

constructor TFlowGraph.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FPaths:= ProjectPaths(AStore);
  FPaths.AddMainBlocks;
  FScope:= TFlowScope.Create(FPaths);
  FMessages:= TFlowMessages.Create(FScope);
  FEvents:= TFlowEvents.Create(FScope);
  FLifeCycle:= TFlowLifeCycle.Create(FScope, FEvents);
  FFields:= TFlowFields.Create(FScope, FEvents, FLifeCycle);
  FWindowing:= TFlowWindowing.Create(FScope, FMessages, FEvents, FLifeCycle);
  FRoutines:= TObjectDictionary<Int64, TFlowRoutine>.Create([doOwnsValues]);
  FBelow:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FNames:= TDictionary<string, Integer>.Create;
  LoadBelow;
end;

destructor TFlowGraph.Destroy;
begin
  FSources.Free;
  FNames.Free;
  FBelow.Free;
  FRoutines.Free;
  FWindowing.Free;
  FFields.Free;
  FLifeCycle.Free;
  FEvents.Free;
  FMessages.Free;
  FScope.Free;
  FPaths.Free;
  inherited Destroy;
end;

procedure TFlowGraph.LoadBelow;
var
  LCount: Integer;
begin
  PathQuery(FPaths.Ctx, SQL_BELOW,
    procedure(ARow: TArray<string>)
    var
      LList: TList<Int64>;
    begin
      if not FBelow.TryGetValue(StrToInt64(ARow[0]), LList) then
      begin
        LList:= TList<Int64>.Create;
        FBelow.Add(StrToInt64(ARow[0]), LList);
      end;
      LList.Add(StrToInt64(ARow[1]));
    end);
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    if LRoutine.IsMainBlock then Continue;
    var LName: string:= LowerCase(BareNameOf(LRoutine));
    if not FNames.TryGetValue(LName, LCount) then LCount:= 0;
    FNames.AddOrSetValue(LName, LCount + 1);
  end;
end;

{ The nearest if, case or while around a place. A place inside the condition itself is not guarded by it. }
function TFlowGraph.ConditionOf(ARoutine: TPathRoutine; const ANode: TTSNode): string;
begin
  Result:= '';
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  var LNode: TTSNode:= ANode;
  while (Result = '') and not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Break;
    if MatchStr(LUp.NodeType, PATH_BRANCHES) then
    begin
      var LBranch: TPathBranch:= TPathBranch.Make(LUp);
      if V210Same(LBranch.ThenPart, LNode) then Result:= FScope.Text(ARoutine, LBranch.Condition)
      else if V210Same(LBranch.ElsePart, LNode) then Result:= Format(NOT_CONDITION, [FScope.Text(ARoutine, LBranch.Condition)]);
    end
    else if (LUp.NodeType = N_CASE_LABEL) and not LUp.Parent.IsNull and (LUp.Parent.NodeType = N_CASE) then
    begin
      var LParts: TArray<TTSNode>:= V210Children(LUp);
      if not V210Same(LParts[0], LNode) then
        Result:= Format(CASE_CONDITION, [FScope.Text(ARoutine, V210Children(LUp.Parent)[0]), FScope.Text(ARoutine, LParts[0])]);
    end
    else if (LUp.NodeType = N_WHILE) and not V210Same(LUp.ChildByField(V210_F_CONDITION), LNode) then
      Result:= Format(WHILE_CONDITION, [FScope.Text(ARoutine, LUp.ChildByField(V210_F_CONDITION))]);
    LNode:= LUp;
  end;
  if Length(Result) > MAX_CONDITION then Result:= Copy(Result, 1, MAX_CONDITION - 2) + '..';
end;

function TFlowGraph.BaseOf(ARoutine: TPathRoutine; AKind: TFlowKind; const ANode: TTSNode): TFlowLink;
begin
  Result:= TFlowLink.Make(AKind, fcHigh);
  Result.Line:= Integer(ANode.StartPoint.Row) + 1;
  Result.Col:= Integer(ANode.StartPoint.Column) + 1;
  Result.Condition:= ConditionOf(ARoutine, ANode);
end;

function TFlowGraph.EdgesOf(ARoutine: TPathRoutine): TArray<TEdge>;
var
  LEdges: TArray<TEdge>;
begin
  LEdges:= nil;
  PathQuery(FPaths.Ctx, Format(SQL_EDGES, [if (FPaths.Ctx.Store as TSQLiteSymbolStore).HasCallEdgeKind then 'COALESCE(ce.edge_kind, '''')' else '''''',
    PathRefsSql(ARoutine.Id, ARoutine.IsMainBlock)]),
    procedure(ARow: TArray<string>)
    var
      LEdge: TEdge;
    begin
      LEdge.TargetId:= StrToInt64(ARow[0]);
      LEdge.IsCertain:= ARow[1] = CERTAIN;
      LEdge.IsAddress:= ARow[2] = ADDRESS;
      LEdge.Line:= StrToInt(ARow[3]);
      LEdge.Col:= StrToInt(ARow[4]);
      LEdges:= LEdges + [LEdge];
    end);
  Result:= LEdges;
end;

{ Every method with a body that can run instead of this one. }
function TFlowGraph.BelowOf(ARoutineId: Int64): TArray<Int64>;
var
  LList: TList<Int64>;
  LRoutine: TPathRoutine;
begin
  Result:= nil;
  var LSeen: TArray<Int64>:= [ARoutineId];
  var I: Integer:= 0;
  while I < Length(LSeen) do
  begin
    if FBelow.TryGetValue(LSeen[I], LList) then
      for var LId: Int64 in LList do
        if not TArray.Contains<Int64>(LSeen, LId) then
        begin
          LSeen:= LSeen + [LId];
          if FPaths.Find(LId, LRoutine) then Result:= Result + [LId];
        end;
    Inc(I);
  end;
end;

procedure TFlowGraph.AddTarget(const ABase: TFlowLink; ATargetId: Int64; AWithOverrides: Boolean; ALinks: TList<TFlowLink>);
var
  LRoutine: TPathRoutine;
begin
  var LLink: TFlowLink:= ABase;
  LLink.TargetId:= ATargetId;
  var LBelow: TArray<Int64>:= if AWithOverrides then BelowOf(ATargetId) else nil;
  if FPaths.Find(ATargetId, LRoutine) then LLink.Target:= LRoutine.Name
  else
  begin
    LLink.Target:= FPaths.Ctx.Store.GetSymbolById(ATargetId).QualifiedName;
    LLink.Note:= NOTE_NO_BODY;
  end;
  ALinks.Add(LLink);
  LLink.Confidence:= fcLow;
  LLink.Note:= NOTE_OVERRIDE;
  for var I: Integer:= 0 to High(LBelow) do
  begin
    LLink.TargetId:= LBelow[I];
    LLink.Target:= if FPaths.Find(LBelow[I], LRoutine) then LRoutine.Name else '';
    if I = FLOW_MAX_CANDIDATES then
    begin
      LLink.TargetId:= 0;
      LLink.Target:= '';
      LLink.Confidence:= fcUnknown;
      LLink.IsRest:= True;
      LLink.Note:= Format('%d more overrides or implementations', [Length(LBelow) - FLOW_MAX_CANDIDATES]);
      ALinks.Add(LLink);
      Exit;
    end;
    ALinks.Add(LLink);
  end;
end;

procedure TFlowGraph.AddCall(ARoutine: TPathRoutine; const ANode: TPathNode; const AEdges: TArray<TEdge>; ALinks: TList<TFlowLink>;
  var AOutside: TFlowOutside);
begin
  var LCall: TPathCall:= ARoutine.Calls[ANode.Call];
  if LCall.IsProperty then Exit;  { AddAccessors has it, with the name of the property }
  var LBase: TFlowLink:= BaseOf(ARoutine, fkCall, ANode.Node);
  if ANode.InLambda then
  begin
    var LHandover: TFlowHandover:= FLifeCycle.HandoverAround(ARoutine, ANode.Node);
    if LHandover = fhElsewhere then LBase.Note:= NOTE_LAMBDA
    else TFlowLifeCycle.Mark(LHandover, LBase);
  end;
  if LCall.TargetId <> 0 then
  begin
    AddTarget(LBase, LCall.TargetId, not SameText(LCall.Receiver, WORD_INHERITED), ALinks);
    Exit;
  end;
  for var LEdge: TEdge in AEdges do
    if (LEdge.Line = LCall.Line) and (LEdge.Col = LCall.Col) and not LEdge.IsAddress then
    begin
      if not LEdge.IsCertain then
      begin
        LBase.Confidence:= fcMedium;
        LBase.Note:= NOTE_AMBIGUOUS;
      end;
      AddTarget(LBase, LEdge.TargetId, True, ALinks);
      Exit;
    end;
  if not FMessages.TryLinks(ARoutine, LCall, ANode, LBase, ALinks, AOutside) and not FEvents.TryLinks(ARoutine, LCall, ANode, LBase, ALinks) then
    AddUnbound(ARoutine, ANode, LBase, ALinks, AOutside);
end;

{ A call the index has no target for: a library routine, or a method of an object whose class it could not read. }
procedure TFlowGraph.AddUnbound(ARoutine: TPathRoutine; const ANode: TPathNode; const ABase: TFlowLink; ALinks: TList<TFlowLink>;
  var AOutside: TFlowOutside);
var
  LCount: Integer;
  LMember: TFlowMember;
  LRoutine: TPathRoutine;
begin
  var LCall: TPathCall:= ARoutine.Calls[ANode.Call];
  if (LCall.TargetName = '') and FNames.TryGetValue(LowerCase(LCall.Name), LCount) and (ANode.Node.Parent.NodeType = V210_DOT) and
    not SameText(LCall.Receiver, WORD_INHERITED) then
  begin
    var LLink: TFlowLink:= ABase;
    var LType: TFlowType:= FScope.TypeOf(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS));
    if FScope.FindMember(LType.ClassId, LCall.Name, LMember) and FPaths.Find(LMember.Id, LRoutine) then
    begin
      LLink.Confidence:= fcMedium;
      AddTarget(LLink, LMember.Id, True, ALinks);
      Exit;
    end;
    { TParts.Create and Winapi.Windows.Beep: the class or the unit is there to read, only its source is not }
    if not LType.Known and not FScope.IsUnit(LCall.Receiver) and (FScope.TypeNamed(LCall.Receiver, 0).ClassId = 0) and not IsTypeName(LCall.Receiver.Substring(LCall.Receiver.LastIndexOf('.') + 1)) then
    begin
      LLink.Confidence:= fcUnknown;
      LLink.Target:= LCall.Shown;
      LLink.Note:= Format(NOTE_RECEIVER, [LCall.Receiver, LCount]);
      ALinks.Add(LLink);
      Exit;
    end;
  end;
  { TfrmA(Sender) is a cast; Exit and the like are part of the language }
  if not MatchText(LCall.Name, INTRINSICS) and (FScope.TypeNamed(LCall.Name, 0).ClassId = 0) and not IsTypeName(LCall.Name) then
    TFlowOutside.Add(AOutside.LibraryCalls, LCall.Name);
end;

{ SetTimer(0, 0, 250, @Tick): the timer link of that call is already there, without a target. }
function TFlowGraph.TakeTimerProc(const ACall: TTSNode; ATargetId: Int64; ALinks: TList<TFlowLink>): Boolean;
begin
  Result:= False;
  var LName: TTSNode:= V210Leaf(ACall.ChildByField(V210_F_ENTITY));
  if LName.IsNull then Exit;
  for var I: Integer:= 0 to ALinks.Count - 1 do
  begin
    var LLink: TFlowLink:= ALinks[I];
    if (LLink.Kind <> fkTimer) or (LLink.TargetId <> 0) or (LLink.Via <> SET_TIMER) or (LLink.Line <> Integer(LName.StartPoint.Row) + 1) or
      (LLink.Col <> Integer(LName.StartPoint.Column) + 1) then Continue;
    ALinks.Delete(I);
    LLink.Confidence:= fcHigh;
    LLink.Note:= '';
    AddTarget(LLink, ATargetId, False, ALinks);
    Exit(True);
  end;
end;

procedure TFlowGraph.AddCallbacks(ARoutine: TPathRoutine; const AEdges: TArray<TEdge>; ALinks: TList<TFlowLink>);
begin
  for var LEdge: TEdge in AEdges do
  begin
    if not LEdge.IsAddress then Continue;
    var LNode: TTSNode:= FPaths.NodeAt(ARoutine, LEdge.Line, LEdge.Col);
    if LNode.IsNull or FPaths.IsDead(ARoutine, LNode) then Continue;
    { only an argument: an assignment stores the handler, it runs nothing }
    var LUp: TTSNode:= LNode.Parent;
    while not (LUp.IsNull or MatchStr(LUp.NodeType, [V210_CALL, V210_ASSIGN, V210_STATEMENT, V210_ROUTINE])) do LUp:= LUp.Parent;
    if LUp.IsNull or (LUp.NodeType <> V210_CALL) then Continue;
    { a cast to the type of the callback }
    while EndsText(TIMER_PROC, FScope.Text(ARoutine, LUp.ChildByField(V210_F_ENTITY))) and not LUp.Parent.IsNull do
    begin
      LUp:= LUp.Parent;
      if LUp.NodeType = V210_CALL then Break;
    end;
    if LUp.NodeType <> V210_CALL then Continue;
    if TakeTimerProc(LUp, LEdge.TargetId, ALinks) then Continue;
    var LLink: TFlowLink:= BaseOf(ARoutine, fkEvent, LNode);
    LLink.Confidence:= fcMedium;
    LLink.Via:= FScope.Text(ARoutine, LUp.ChildByField(V210_F_ENTITY));
    LLink.Note:= NOTE_CALLBACK;
    var LHandover: TFlowHandover:= FLifeCycle.Handover(ARoutine, LUp);
    if LHandover <> fhElsewhere then
    begin
      LLink.Kind:= fkThread;
      LLink.Confidence:= fcHigh;
      TFlowLifeCycle.Mark(LHandover, LLink);
    end;
    AddTarget(LLink, LEdge.TargetId, False, ALinks);
  end;
end;

procedure TFlowGraph.AddAccessors(ARoutine: TPathRoutine; ALinks: TList<TFlowLink>);
begin
  PathQuery(FPaths.Ctx, Format(SQL_ACCESSORS, [PathRefsSql(ARoutine.Id, ARoutine.IsMainBlock)]),
    procedure(ARow: TArray<string>)
    begin
      var LNode: TTSNode:= FPaths.NodeAt(ARoutine, StrToInt(ARow[3]), StrToInt(ARow[4]));
      if LNode.IsNull or FPaths.IsDead(ARoutine, LNode) then Exit;
      var LLink: TFlowLink:= BaseOf(ARoutine, fkCall, LNode);
      LLink.Via:= Format(if ARow[1] = ACCESS_WRITE then VIA_WRITE else VIA_READ, [ARow[2]]);
      AddTarget(LLink, StrToInt64(ARow[0]), True, ALinks);
    end);
end;

{ `inherited;` has no reference in the index. }
procedure TFlowGraph.AddInherited(ARoutine: TPathRoutine; ALinks: TList<TFlowLink>);
var
  LMember: TFlowMember;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), N_INHERITED, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      if not SameText(FScope.Text(ARoutine, LNode), WORD_INHERITED) or FPaths.IsDead(ARoutine, LNode) then Continue;
      var LTarget: Int64:= FMessages.InheritedHandler(ARoutine.Id);
      var LChain: TArray<Int64>:= FScope.ChainOf(FScope.ClassOf(ARoutine.Id));
      if (LTarget = 0) and (Length(LChain) > 1) and FScope.FindMember(LChain[1], BareNameOf(ARoutine), LMember) then LTarget:= LMember.Id;
      if LTarget = 0 then Continue;
      var LLink: TFlowLink:= BaseOf(ARoutine, fkCall, LNode);
      LLink.Via:= WORD_INHERITED;
      AddTarget(LLink, LTarget, False, ALinks);
    end;
  finally
    LNodes.Free;
  end;
end;

function IsSameWay(const ALeft, ARight: TFlowLink): Boolean;
begin
  Result:= (ALeft.TargetId = ARight.TargetId) and (ALeft.Kind = ARight.Kind) and (ALeft.Confidence = ARight.Confidence);
  Result:= Result and (ALeft.Time = ARight.Time) and (ALeft.Note = ARight.Note) and (ALeft.DelayMs = ARight.DelayMs);
  Result:= Result and SameText(ALeft.Target, ARight.Target) and SameText(ALeft.Via, ARight.Via);
end;

{ One row per target and way, in the order they run. }
class function TFlowGraph.Tidy(ALinks: TList<TFlowLink>): TArray<TFlowLink>;
begin
  Result:= nil;
  for var LLink: TFlowLink in ALinks do
  begin
    var LAt: Integer:= -1;
    for var I: Integer:= 0 to High(Result) do
      if IsSameWay(Result[I], LLink) then LAt:= I;
    if LAt < 0 then Result:= Result + [LLink]
    else
    begin
      Inc(Result[LAt].Sites);
      { a second place without a condition: the target can run without it }
      if Result[LAt].Condition <> LLink.Condition then Result[LAt].Condition:= '';
      Result[LAt].Line:= Min(Result[LAt].Line, LLink.Line);
    end;
  end;
  { the position in the list breaks a tie: a candidate stays behind its line }
  var LOrder: TArray<Integer>:= nil;
  for var I: Integer:= 0 to High(Result) do LOrder:= LOrder + [I];
  var LRows: TArray<TFlowLink>:= Result;
  TArray.Sort<Integer>(LOrder, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result:= CompareValue(Ord(LRows[ALeft].Time), Ord(LRows[ARight].Time));
      if Result = 0 then Result:= CompareValue(LRows[ALeft].Line, LRows[ARight].Line);
      if Result = 0 then Result:= CompareValue(ALeft, ARight);
    end));
  Result:= nil;
  for var I: Integer in LOrder do Result:= Result + [LRows[I]];
end;

function TFlowGraph.Routine(AId: Int64): TFlowRoutine;
var
  LRoutine: TPathRoutine;
  LFlow: TFlowRoutine;
begin
  if FRoutines.TryGetValue(AId, Result) then Exit;
  LFlow:= nil;
  if not FPaths.Find(AId, LRoutine) then
  begin
    PathQuery(FPaths.Ctx, Format(SQL_PLACE, [AId]),
      procedure(ARow: TArray<string>)
      begin
        LFlow:= TFlowRoutine.Create(AId, ARow[0], ARow[1], StrToInt(ARow[2]));
      end);
    if LFlow = nil then LFlow:= TFlowRoutine.Create(AId, '', '', 0);
    LFlow.SourceMissing:= True;
    FRoutines.Add(AId, LFlow);
    Exit(LFlow);
  end;
  Result:= TFlowRoutine.Create(AId, LRoutine.Name, LRoutine.Path, LRoutine.Line);
  FRoutines.Add(AId, Result);
  Result.SourceMissing:= FPaths.Body(LRoutine).IsNull;
  if Result.SourceMissing then Exit;
  var LLinks: TList<TFlowLink>:= TList<TFlowLink>.Create;
  try
    var LOutside: TFlowOutside:= Default(TFlowOutside);
    var LEdges: TArray<TEdge>:= EdgesOf(LRoutine);
    var LTarget: TFlowTarget:=
      procedure(const ABase: TFlowLink; ATargetId: Int64; AWithOverrides: Boolean)
      begin
        AddTarget(ABase, ATargetId, AWithOverrides, LLinks);
      end;
    for var LNode: TPathNode in FPaths.NodesOf(LRoutine) do
    begin
      AddCall(LRoutine, LNode, LEdges, LLinks, LOutside);
      FLifeCycle.AddCall(LRoutine, LRoutine.Calls[LNode.Call], LNode, BaseOf(LRoutine, fkCall, LNode.Node), LLinks, LTarget);
      FFields.AddCall(LRoutine, LRoutine.Calls[LNode.Call], LNode, BaseOf(LRoutine, fkData, LNode.Node), LLinks);
      FWindowing.AddCall(LRoutine, LRoutine.Calls[LNode.Call], LNode, BaseOf(LRoutine, fkEvent, LNode.Node), LLinks, LTarget);
    end;
    var LBase: TFlowBase:=
      function(AKind: TFlowKind; const ANode: TTSNode): TFlowLink
      begin
        Result:= BaseOf(LRoutine, AKind, ANode);
      end;
    AddCallbacks(LRoutine, LEdges, LLinks);
    AddAccessors(LRoutine, LLinks);
    AddInherited(LRoutine, LLinks);
    FEvents.AddTimers(LRoutine, LBase, LLinks);
    FLifeCycle.AddImplicitPosts(LRoutine, LBase, LLinks, LTarget);
    FLifeCycle.AddAssignments(LRoutine, LBase, LLinks, LTarget);
    FFields.AddLinks(LRoutine, LBase, LLinks);
    FWindowing.AddInherited(LRoutine, LBase, LLinks, LTarget);
    Result.Links:= Tidy(LLinks);
    Result.Outside:= LOutside;
  finally
    LLinks.Free;
  end;
end;

function CompareSources(const ALeft, ARight: TFlowLink): Integer;
begin
  Result:= CompareValue(Ord(ALeft.Confidence), Ord(ARight.Confidence));
  if Result = 0 then Result:= CompareText(ALeft.Target, ARight.Target);
  if Result = 0 then Result:= CompareValue(ALeft.Line, ARight.Line);
end;

procedure TFlowGraph.LoadSources;
var
  LList: TList<TFlowLink>;
begin
  FSources:= TObjectDictionary<Int64, TList<TFlowLink>>.Create([doOwnsValues]);
  for var LPath: TPathRoutine in FPaths.Routines do
  begin
    var LRoutine: TFlowRoutine:= Routine(LPath.Id);
    if LRoutine.SourceMissing then Inc(FUnread);
    for var LLink: TFlowLink in LRoutine.Links do
    begin
      if LLink.TargetId = 0 then Continue;
      if not FSources.TryGetValue(LLink.TargetId, LList) then
      begin
        LList:= TList<TFlowLink>.Create;
        FSources.Add(LLink.TargetId, LList);
      end;
      var LSource: TFlowLink:= LLink;
      LSource.TargetId:= LRoutine.Id;
      LSource.Target:= LRoutine.Name;
      LList.Add(LSource);
    end;
  end;
  for LList in FSources.Values do LList.Sort(TComparer<TFlowLink>.Construct(CompareSources));
end;

function TFlowGraph.SourcesOf(AId: Int64): TArray<TFlowLink>;
var
  LList: TList<TFlowLink>;
begin
  if FSources = nil then LoadSources;
  Result:= if FSources.TryGetValue(AId, LList) then LList.ToArray else nil;
end;

function TFlowGraph.OriginsOf(AId: Int64): TArray<TFlowOrigin>;
var
  LMessage: TFlowOrigin;
begin
  Result:= FEvents.OriginsOf(AId);
  var LHasSender: Boolean:= False;
  for var LLink: TFlowLink in SourcesOf(AId) do LHasSender:= LHasSender or (LLink.Kind = fkMessage) and (LLink.Confidence < fcLow);
  if FMessages.OriginOf(AId, LHasSender, LMessage) then Result:= Result + [LMessage];
end;

function TFlowGraph.OriginsNamed(const AName: string): TArray<TFlowOrigin>;
begin
  Result:= FEvents.OriginsNamed(AName);
end;

end.
