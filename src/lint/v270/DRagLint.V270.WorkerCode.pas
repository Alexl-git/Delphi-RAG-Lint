unit DRagLint.V270.WorkerCode;

{ 2.7 -- routines that never run on the main thread, for user-input-inside-transaction.

  The question is asked backwards: from a routine to its callers, to theirs, and so on. A way ends
    * on a worker thread: at Execute of a TThread descendant, or at an anonymous method given to
      TThread.CreateAnonymousThread, TTask.Run / Create / Future or TParallel.For;
    * in code that never runs (DRagLint.V270.LiveCode);
    * on the main thread: at a routine without a known caller, an event handler or any other routine whose address is
      taken, code outside every routine, and an anonymous method given to Synchronize, Queue or ForceQueue.
  One way to the main thread is enough: then the routine counts as one that runs there. A call the index could not bind
  counts as a possible call of every routine with that name. An anonymous method given to any other routine is taken to run
  on the thread of the routine that wrote it. }

interface

uses
  System.Generics.Collections
  , DRagLint.V151.THRB.Support
  , DRagLint.V270.CallPaths
  ;

type
  /// <summary>Tells whether a routine can run on the main thread.</summary>
  /// <remarks>Not thread-safe. Reads the callers from the index at the first question.</remarks>
  TWorkerCode = class
  strict private type
    { A place that names a routine; From = 0: outside every routine. }
    TSite = record
      From: Int64;
      Line: Integer;
      Col: Integer;
    end;
    TPlace = (plInline, plMainThread, plWorker, plNever);
  strict private
    FPaths: TCallPaths;
    FLoaded: Boolean;
    FUsable: Boolean;
    FSites: TObjectDictionary<Int64, TList<TSite>>;
    FUnbound: TObjectDictionary<string, TList<TSite>>;   // lower-case name -> calls the index could not bind
    FBases: TObjectDictionary<Int64, TList<Int64>>;      // implementation -> the methods it is called through
    FAddressTaken: TDictionary<Int64, Boolean>;
    FThreads: TDictionary<string, Boolean>;
    FFiles: TObjectDictionary<string, TThrbFile>;
    FKnown: TDictionary<Int64, Boolean>;
    procedure Load;
    class function SiteOf(const ARow: TArray<string>): TSite; static;
    procedure LoadSites;
    function IsThreadBody(ARoutine: TPathRoutine): Boolean;
    function PlaceOf(ACaller: TPathRoutine; const ASite: TSite): TPlace;
    function SitesOf(ARoutine: TPathRoutine): TArray<TSite>;
    function Decide(ARoutine: TPathRoutine): Boolean;
  public
    /// <summary>Creates the reader; reads nothing yet.</summary>
    /// <param name="APaths">The project's calls; must outlive this object.</param>
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    /// <summary>Whether every known way to a routine starts on a worker thread or in code that never runs.</summary>
    /// <param name="ARoutine">A routine of the graph.</param>
    /// <returns>False when one way starts on the main thread, when no way is known, and for an index without event links
    /// (written before 1.56).</returns>
    function NeverOnMainThread(ARoutine: TPathRoutine): Boolean;
  end;

implementation

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Storage.SQLite
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  DOT = '.';
  THREAD_CLASS = 'TThread';
  EXECUTE = 'Execute';
  SQL_SITES =
    'SELECT ce.target_symbol_id, COALESCE(r.enclosing_symbol_id, 0), r.start_line, r.start_col FROM call_edges ce ' +
    'JOIN refs r ON r.id = ce.ref_id WHERE ce.target_symbol_id IS NOT NULL';
  SQL_UNBOUND =
    'SELECT lower(r.name_text), COALESCE(r.enclosing_symbol_id, 0), r.start_line, r.start_col FROM refs r ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE r.kind IN (''call'', ''member-access'', ''read'') AND r.symbol_id IS NULL AND ce.ref_id IS NULL ' +
    'AND COALESCE(r.external_target, '''') = '''' ' +
    'AND lower(r.name_text) IN (SELECT lower(name) FROM symbols WHERE kind IN (''procedure'', ''function'', ''method'', ''constructor'', ''destructor''))';
  SQL_BASES = 'SELECT impl_symbol_id, base_symbol_id FROM dispatch_edges';
  SQL_ADDRESS_TAKEN = 'SELECT DISTINCT target_symbol_id FROM indirect_edges WHERE target_symbol_id IS NOT NULL';

constructor TWorkerCode.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FSites:= TObjectDictionary<Int64, TList<TSite>>.Create([doOwnsValues]);
  FUnbound:= TObjectDictionary<string, TList<TSite>>.Create([doOwnsValues]);
  FBases:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  FAddressTaken:= TDictionary<Int64, Boolean>.Create;
  FThreads:= TDictionary<string, Boolean>.Create;
  FFiles:= TObjectDictionary<string, TThrbFile>.Create([doOwnsValues]);
  FKnown:= TDictionary<Int64, Boolean>.Create;
end;

destructor TWorkerCode.Destroy;
begin
  FKnown.Free;
  FFiles.Free;
  FThreads.Free;
  FAddressTaken.Free;
  FBases.Free;
  FUnbound.Free;
  FSites.Free;
  inherited Destroy;
end;

class function TWorkerCode.SiteOf(const ARow: TArray<string>): TSite;
begin
  Result.From:= StrToInt64(ARow[1]);
  Result.Line:= StrToInt(ARow[2]);
  Result.Col:= StrToInt(ARow[3]);
end;

procedure TWorkerCode.LoadSites;
begin
  PathQuery(FPaths.Ctx, SQL_SITES,
    procedure(ARow: TArray<string>)
    var
      LList: TList<TSite>;
    begin
      var LTarget: Int64:= StrToInt64(ARow[0]);
      if not FSites.TryGetValue(LTarget, LList) then
      begin
        LList:= TList<TSite>.Create;
        FSites.Add(LTarget, LList);
      end;
      LList.Add(SiteOf(ARow));
    end);
  PathQuery(FPaths.Ctx, SQL_UNBOUND,
    procedure(ARow: TArray<string>)
    var
      LList: TList<TSite>;
    begin
      if not FUnbound.TryGetValue(ARow[0], LList) then
      begin
        LList:= TList<TSite>.Create;
        FUnbound.Add(ARow[0], LList);
      end;
      LList.Add(SiteOf(ARow));
    end);
end;

procedure TWorkerCode.Load;
begin
  FLoaded:= True;
  FUsable:= (FPaths.Ctx.Store as TSQLiteSymbolStore).HasIndirectEdges;
  if not FUsable then Exit;
  for var LName: string in FPaths.Ctx.Store.FindDescendantNames(THREAD_CLASS) do FThreads.AddOrSetValue(LowerCase(LName), True);
  LoadSites;
  PathQuery(FPaths.Ctx, SQL_BASES,
    procedure(ARow: TArray<string>)
    var
      LList: TList<Int64>;
    begin
      if not FBases.TryGetValue(StrToInt64(ARow[0]), LList) then
      begin
        LList:= TList<Int64>.Create;
        FBases.Add(StrToInt64(ARow[0]), LList);
      end;
      LList.Add(StrToInt64(ARow[1]));
    end);
  PathQuery(FPaths.Ctx, SQL_ADDRESS_TAKEN,
    procedure(ARow: TArray<string>)
    begin
      FAddressTaken.Add(StrToInt64(ARow[0]), True);
    end);
end;

function TWorkerCode.IsThreadBody(ARoutine: TPathRoutine): Boolean;
begin
  var LParts: TArray<string>:= ARoutine.Name.Split([DOT]);
  Result:= (Length(LParts) > 1) and SameText(LParts[High(LParts)], EXECUTE) and
    FThreads.ContainsKey(LowerCase(LParts[High(LParts) - 1]));
end;

{ Every place that may call the routine. }
function TWorkerCode.SitesOf(ARoutine: TPathRoutine): TArray<TSite>;
var
  LList: TList<TSite>;
  LBases: TList<Int64>;
begin
  Result:= nil;
  if FSites.TryGetValue(ARoutine.Id, LList) then Result:= LList.ToArray;
  if FBases.TryGetValue(ARoutine.Id, LBases) then
    for var LBase: Int64 in LBases do
      if FSites.TryGetValue(LBase, LList) then Result:= Result + LList.ToArray;
  if FUnbound.TryGetValue(LowerCase(ARoutine.Name.Substring(ARoutine.Name.LastIndexOf(DOT) + 1)), LList) then
    Result:= Result + LList.ToArray;
end;

{ On which thread the code at ASite runs, compared with the routine it stands in. }
function TWorkerCode.PlaceOf(ACaller: TPathRoutine; const ASite: TSite): TPlace;
var
  LFile: TThrbFile;
  LCall: TTSNode;
begin
  var LNode: TTSNode:= FPaths.NodeAt(ACaller, ASite.Line, ASite.Col);
  if LNode.IsNull then Exit(plMainThread);
  if FPaths.IsDead(ACaller, LNode) then Exit(plNever);
  Result:= plInline;
  var LBody: TTSNode:= FPaths.Body(ACaller);
  while not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    if LNode.NodeType = V210_LAMBDA then
    begin
      if not FFiles.TryGetValue(LowerCase(ACaller.Path), LFile) then
      begin
        LFile:= TThrbFile.Create(ACaller.Path, nil, 0, nil);
        FFiles.Add(LowerCase(ACaller.Path), LFile);
      end;
      case ThrbLambdaKind(LFile, LNode, LCall) of
        tlkMainThread: Exit(plMainThread);
        tlkTask, tlkTaskInLoop, tlkParallelFor: Exit(plWorker);
      end;
    end;
    LNode:= LNode.Parent;
  end;
end;

function TWorkerCode.Decide(ARoutine: TPathRoutine): Boolean;
var
  LCaller: TPathRoutine;
begin
  Result:= False;
  var LTodo: TList<TPathRoutine>:= TList<TPathRoutine>.Create;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    LTodo.Add(ARoutine);
    LSeen.Add(ARoutine.Id, True);
    var LAt: Integer:= 0;
    while LAt < LTodo.Count do
    begin
      var LRoutine: TPathRoutine:= LTodo[LAt];
      Inc(LAt);
      if IsThreadBody(LRoutine) then
      begin
        Result:= True;
        Continue;
      end;
      var LSites: TArray<TSite>:= SitesOf(LRoutine);
      if (LSites = nil) or FAddressTaken.ContainsKey(LRoutine.Id) then Exit(False);
      for var LSite: TSite in LSites do
      begin
        if not FPaths.Find(LSite.From, LCaller) then Exit(False);
        case PlaceOf(LCaller, LSite) of
          plMainThread: Exit(False);
          plInline: if LSeen.TryAdd(LCaller.Id, True) then LTodo.Add(LCaller);
        else
          Result:= True;
        end;
      end;
    end;
  finally
    LSeen.Free;
    LTodo.Free;
  end;
end;

function TWorkerCode.NeverOnMainThread(ARoutine: TPathRoutine): Boolean;
begin
  if not FLoaded then Load;
  if not FUsable then Exit(False);
  if FKnown.TryGetValue(ARoutine.Id, Result) then Exit;
  Result:= Decide(ARoutine);
  FKnown.Add(ARoutine.Id, Result);
end;

end.
