unit DRagLint.V270.ThreadStarts;

{ 2.9 -- where the threads of a project begin: the code that runs on the main thread (events, constructor and destructor of
  forms, message methods, what is handed to Synchronize or Queue) and the code that runs on a worker thread (Execute of a
  thread class the project creates, anonymous methods given to TThread.CreateAnonymousThread, TTask, TParallel.For). Taken out
  of DRagLint.V270.MainDeadlock, so that the order of two locks (DRagLint.V270.LockOrders) asks the same starts. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.V270.UiStarts
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.LifeCycle
  ;

type
  /// <summary>Where a thread of execution begins.</summary>
  TThreadStart = record
    Routine: TPathRoutine;
    /// <summary>The anonymous method that is the start; null = the whole routine.</summary>
    Lambda: TTSNode;
    /// <summary>As a person reads it.</summary>
    Shown: string;
  end;

  /// <summary>The starts of one project.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TThreadStarts = class
  strict private
    FPaths: TCallPaths;
    FScope: TFlowScope;
    FLife: TFlowLifeCycle;
    FUi: TUiStarts;
    FThreads: TDictionary<string, Boolean>;
    FCreated: TDictionary<Int64, Integer>;
    FWorkers: TList<TThreadStart>;
    FMains: TList<TThreadStart>;
    FHasMains: Boolean;
    procedure AddCreated(const AName: string; AFileId: Int64);
    procedure LoadCreated;
    procedure LoadLambdas;
    procedure LoadWorkers;
    procedure LoadMains;
    function IsThread(AClassId: Int64): Boolean;
    function GetMains: TList<TThreadStart>;
  public
    /// <summary>Reads the workers; the starts of the main thread are read when they are asked for.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    /// <summary>The Execute with a body that runs for an object of a thread class.</summary>
    /// <param name="AClassId">Symbol id of the class.</param>
    /// <returns>0 = none, or no thread class.</returns>
    function ExecuteOf(AClassId: Int64): Int64;
    /// <summary>The class of the thread an expression names.</summary>
    /// <param name="ARoutine">The routine the expression stands in.</param>
    /// <param name="ANode">The expression; may be null.</param>
    /// <returns>0 = no thread of the project.</returns>
    function ThreadAt(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
    /// <summary>Whether a routine asks for MainThreadID, so that it may do something else on each thread.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <returns>True when its text has the name.</returns>
    function KnowsItsThread(ARoutine: TPathRoutine): Boolean;
    /// <summary>The number of places that create an object of a class or of a class derived from it.</summary>
    /// <param name="AClassId">Symbol id of the class.</param>
    /// <returns>0 when the project creates none.</returns>
    function CreationsOf(AClassId: Int64): Integer;
    /// <summary>Types and names of the project.</summary>
    property Scope: TFlowScope read FScope;
    /// <summary>What Synchronize, Queue and their like do with a call.</summary>
    property Life: TFlowLifeCycle read FLife;
    /// <summary>The events of forms.</summary>
    property Ui: TUiStarts read FUi;
    /// <summary>Class -> places that create an object of it.</summary>
    property Created: TDictionary<Int64, Integer> read FCreated;
    property Workers: TList<TThreadStart> read FWorkers;
    property Mains: TList<TThreadStart> read GetMains;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.V151.THRB.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  ;

const
  THREAD_CLASS = 'TThread';
  EXECUTE = 'Execute';
  WORD_MAIN_THREAD = 'mainthreadid';
  TO_THREAD: array[0..5] of string = ('CreateAnonymousThread', 'Run', 'Create', 'Future', 'For', '&For');
  TO_MAIN: array[0..2] of string = ('Synchronize', 'Queue', 'ForceQueue');
  IN_LAMBDA = 'anonymous method in %s';

  SQL_CALLBACKS = 'SELECT DISTINCT target_symbol_id FROM indirect_edges WHERE kind = ''callback-arg'' AND confidence = ''resolved'' ' +
    'AND lower(via_text) IN (''synchronize'', ''queue'', ''forcequeue'')';
  SQL_WINDOW_ROUTINES = 'SELECT id, kind, lower(COALESCE(directives, '''')) FROM symbols WHERE kind IN (''constructor'', ''destructor'') ' +
    'OR lower(COALESCE(directives, '''')) LIKE ''%message%''';
  SQL_CREATED = 'SELECT DISTINCT r.receiver_text, r.file_id, r.start_line, r.start_col FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.kind IN (''call'', ''member-access'') AND COALESCE(r.receiver_text, '''') <> '''' ' +
    'AND (lower(r.name_text) LIKE ''create%'' OR s.kind = ''constructor'')';
  SQL_CREATED_FORMS = 'SELECT a.name_text, a.file_id FROM refs r JOIN refs a ON a.file_id = r.file_id AND a.start_line = r.start_line ' +
    'AND a.start_col > r.start_col AND a.kind <> ''call'' WHERE r.kind = ''call'' AND lower(r.name_text) = ''createform''';

constructor TThreadStarts.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FLife:= TFlowLifeCycle.Create(AScope, nil);   // only Handover is asked, it needs no events
  FUi:= TUiStarts.Create(FPaths);
  FThreads:= TDictionary<string, Boolean>.Create;
  FCreated:= TDictionary<Int64, Integer>.Create;
  FWorkers:= TList<TThreadStart>.Create;
  FMains:= TList<TThreadStart>.Create;
  LoadWorkers;
  LoadLambdas;
end;

destructor TThreadStarts.Destroy;
begin
  FMains.Free;
  FWorkers.Free;
  FCreated.Free;
  FThreads.Free;
  FUi.Free;
  FLife.Free;
  inherited Destroy;
end;

function TThreadStarts.GetMains: TList<TThreadStart>;
begin
  if not FHasMains then LoadMains;
  FHasMains:= True;
  Result:= FMains;
end;

function TThreadStarts.CreationsOf(AClassId: Int64): Integer;
begin
  Result:= 0;
  for var LClass: TPair<Int64, Integer> in FCreated do
    if FScope.DescendsFrom(LClass.Key, AClassId) then Inc(Result, LClass.Value);
end;
procedure TThreadStarts.AddCreated(const AName: string; AFileId: Int64);
var
  LCount: Integer;
begin
  var LClass: Int64:= FScope.TypeNamed(AName, AFileId).ClassId;
  if LClass = 0 then Exit;
  if not FCreated.TryGetValue(LClass, LCount) then LCount:= 0;
  FCreated.AddOrSetValue(LClass, LCount + 1);
end;

procedure TThreadStarts.LoadCreated;
begin
  for var LSql: string in TArray<string>.Create(SQL_CREATED, SQL_CREATED_FORMS) do
    PathQuery(FPaths.Ctx, LSql,
      procedure(ARow: TArray<string>)
      begin
        AddCreated(ARow[0], StrToInt64(ARow[1]));
      end);
end;

function TThreadStarts.IsThread(AClassId: Int64): Boolean;
begin
  Result:= FThreads.ContainsKey(LowerCase(FScope.OutsideOf(AClassId)));
  for var LId: Int64 in FScope.ChainOf(AClassId) do Result:= Result or FThreads.ContainsKey(LowerCase(FScope.ClassName(LId)));
end;

{ The Execute with a body that runs for an object of a thread class; 0 = none, or no thread class. }
function TThreadStarts.ExecuteOf(AClassId: Int64): Int64;
var
  LMember: TFlowMember;
  LRoutine: TPathRoutine;
begin
  Result:= 0;
  if (AClassId <> 0) and IsThread(AClassId) and FScope.FindMember(AClassId, EXECUTE, LMember) and FPaths.Find(LMember.Id, LRoutine) then
    Result:= LMember.Id;
end;

{ The anonymous methods that are handed to a new thread, or to the main thread. }
procedure TThreadStarts.LoadLambdas;
var
  LCall: TTSNode;
  LStart: TThreadStart;
begin
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    var LIsWanted: Boolean:= False;
    for var LPathCall: TPathCall in LRoutine.Calls do
    begin
      var LIsStarter: Boolean:= StartsText('TTask', LPathCall.Receiver) or StartsText('TParallel', LPathCall.Receiver) or
        StartsText(THREAD_CLASS, LPathCall.Receiver);
      LIsWanted:= LIsWanted or MatchText(LPathCall.Name, TO_MAIN) or LIsStarter and MatchText(LPathCall.Name, TO_THREAD);
    end;
    if not LIsWanted then Continue;
    var LFile: TThrbFile:= nil;
    var LLambdas: TList<TTSNode>:= TList<TTSNode>.Create;
    try
      V210Collect(FPaths.Body(LRoutine), V210_LAMBDA, LLambdas);
      if LLambdas.Count > 0 then LFile:= TThrbFile.Create(LRoutine.Path, nil, 0, nil);
      for var LLambda: TTSNode in LLambdas do
      begin
        LStart.Routine:= LRoutine;
        LStart.Lambda:= LLambda;
        LStart.Shown:= Format(IN_LAMBDA, [LRoutine.ShortName]);
        case ThrbLambdaKind(LFile, LLambda, LCall) of
          tlkTask, tlkTaskInLoop, tlkParallelFor: FWorkers.Add(LStart);
          tlkMainThread: FMains.Add(LStart);
        else
          { a bare Synchronize or Queue in a thread class }
          if not LCall.IsNull and (FLife.Handover(LRoutine, LCall) in [fhWait, fhLater]) then FMains.Add(LStart);
        end;
      end;
    finally
      LLambdas.Free;
      LFile.Free;
    end;
  end;
end;

procedure TThreadStarts.LoadWorkers;
var
  LStart: TThreadStart;
begin
  FThreads.Add(LowerCase(THREAD_CLASS), True);
  for var LName: string in FPaths.Ctx.Store.FindDescendantNames(THREAD_CLASS) do FThreads.AddOrSetValue(LowerCase(LName), True);
  LoadCreated;
  var LSeen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  try
    for var LClass: Int64 in FCreated.Keys do LSeen.TryAdd(ExecuteOf(LClass), True);
    LStart:= Default(TThreadStart);
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if LSeen.ContainsKey(LRoutine.Id) then
      begin
        LStart.Routine:= LRoutine;
        LStart.Shown:= LRoutine.ShortName;
        FWorkers.Add(LStart);
      end;
  finally
    LSeen.Free;
  end;
end;

procedure TThreadStarts.LoadMains;
var
  LSeen: TDictionary<Int64, Boolean>;
  LEvent: string;

  procedure Add(ARoutine: TPathRoutine; const AShown: string);
  begin
    if not LSeen.TryAdd(ARoutine.Id, True) then Exit;
    var LStart: TThreadStart:= Default(TThreadStart);
    LStart.Routine:= ARoutine;
    LStart.Shown:= AShown;
    FMains.Add(LStart);
  end;

  procedure AddRows(const ASql: string; AIsWindow: Boolean);
  var
    LFound: TArray<TPathRoutine>;
  begin
    LFound:= nil;
    PathQuery(FPaths.Ctx, ASql,
      procedure(ARow: TArray<string>)
      var
        LRoutine: TPathRoutine;
      begin
        if FPaths.Find(StrToInt64(ARow[0]), LRoutine) and (not AIsWindow or FUi.IsWindowClass(LRoutine.OwnerId)) then
          LFound:= LFound + [LRoutine];
      end);
    for var LEntry: TPathRoutine in LFound do Add(LEntry, LEntry.ShortName);
  end;

begin
  LSeen:= TDictionary<Int64, Boolean>.Create;
  var LHandlers: TDictionary<Int64, string>:= FUi.Handlers(True);
  try
    for var LRoutine: TPathRoutine in FPaths.Routines do
      if LHandlers.TryGetValue(LRoutine.Id, LEvent) then Add(LRoutine, Format('%s (%s)', [LRoutine.ShortName, LEvent]));
    AddRows(SQL_WINDOW_ROUTINES, True);
    AddRows(SQL_CALLBACKS, False);
  finally
    LHandlers.Free;
    LSeen.Free;
  end;
end;

{ The class of the thread an expression names; 0 = no thread of the project. }
function TThreadStarts.ThreadAt(ARoutine: TPathRoutine; const ANode: TTSNode): Int64;
begin
  Result:= if ANode.IsNull then 0 else FScope.TypeOf(ARoutine, ANode).ClassId;
  if ExecuteOf(Result) = 0 then Result:= 0;
end;

function TThreadStarts.KnowsItsThread(ARoutine: TPathRoutine): Boolean;
begin
  Result:= ContainsText(CmpText(FPaths.SourceOf(ARoutine), FPaths.Body(ARoutine)), WORD_MAIN_THREAD);
end;

end.
