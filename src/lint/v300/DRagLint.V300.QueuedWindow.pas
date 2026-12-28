unit DRagLint.V300.QueuedWindow;

{ modal-window-in-synchronize: a method given to TThread.Synchronize or TThread.Queue opens a window that waits for the user.

  WHY. CheckSynchronize takes the whole list of waiting calls and runs them one after the other. While one of them waits for an answer,
  the calls behind it in that list wait too, and so does every thread that stands in Synchronize for one of them. In RAD Studio this
  stopped the IDE. The thread that asked with Synchronize stands still until the user comes back.

  Followed through calls the index bound with certainty, up to QUEUE_CALL_DEPTH calls deep. An anonymous method inside the queued code
  runs at another time and is not followed. ForceQueue is not looked at: it is the usual way to open a window after the running event. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Query.Flow.Scope
  ;

const
  /// <summary>Rule id: queued code opens a modal window.</summary>
  RULE_QUEUED_WINDOW = 'modal-window-in-synchronize';
  /// <summary>How many calls deep the window is looked for.</summary>
  QUEUE_CALL_DEPTH = 5;

/// <summary>Finds modal windows that queued or synchronized code opens.</summary>
/// <param name="AScope">Types and names of the project.</param>
/// <returns>One finding per routine and handed-over method, on the first such call.</returns>
function WindowsInQueuedCode(AScope: TFlowScope): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.V270.TxDialog  // dl:unit DRagLint.V270.TxDialog accepted -- that unit knows which calls open a modal window
  ;

const
  QUEUES: array[0..1] of string = ('classes.tthread.synchronize', 'classes.tthread.queue');
  QUEUE_NAMES: array[0..1] of string = ('Synchronize', 'Queue');
  THREAD_CLASS = 'TThread';
  STEP = ' > ';
  MSG = '%s runs %s: a window that waits for the user. Until it is closed, the other calls waiting for the main thread and their threads ' +
    'may stand still. Post a message, or start the window from an event of the form';

type
  TQueuedWindowRun = class
  strict private
    FScope: TFlowScope;
    FNear: TDictionary<Int64, Integer>;
    function WayFrom(ARoutine: TPathRoutine; const AFrom: TTSNode; ADepth: Integer): string;
    function WayOfCall(const ACall: TPathCall; ADepth: Integer): string;
    function QueuedWay(ARoutine: TPathRoutine; const ANode: TPathNode): string;
    function IsQueue(ARoutine: TPathRoutine; const ACall: TPathCall): Boolean;
  public
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TQueuedWindowRun.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FNear:= AScope.Paths.Distances(IsWindowCall, QUEUE_CALL_DEPTH);
end;

destructor TQueuedWindowRun.Destroy;
begin
  FNear.Free;
  inherited Destroy;
end;

function TQueuedWindowRun.WayOfCall(const ACall: TPathCall; ADepth: Integer): string;
var
  LTarget: TPathRoutine;
begin
  if IsWindowCall(ACall) then Exit(ACall.Shown);
  Result:= '';
  if (ADepth = 0) or not FNear.ContainsKey(ACall.TargetId) or not FScope.Paths.Find(ACall.TargetId, LTarget) then Exit;
  Result:= WayFrom(LTarget, Default(TTSNode), ADepth - 1);
  if Result <> '' then Result:= ACall.Shown + STEP + Result;
end;

{ The way from the code below AFrom (an anonymous method), or from the whole routine, to a window; '' when there is none. }
function TQueuedWindowRun.WayFrom(ARoutine: TPathRoutine; const AFrom: TTSNode; ADepth: Integer): string;
begin
  Result:= '';
  for var LNode: TPathNode in FScope.Paths.NodesOf(ARoutine) do
  begin
    if AFrom.IsNull then
    begin
      if LNode.InLambda then Continue;
    end
    else if (LNode.Node.StartByte < AFrom.StartByte) or (LNode.Node.EndByte > AFrom.EndByte) or not V210Same(V210Routine(LNode.Node), AFrom) then Continue;
    Result:= WayOfCall(ARoutine.Calls[LNode.Call], ADepth);
    if Result <> '' then Exit;
  end;
end;

{ The code a call hands over is an anonymous method or a method of the object. }
function TQueuedWindowRun.QueuedWay(ARoutine: TPathRoutine; const ANode: TPathNode): string;
var
  LMember: TFlowMember;
  LTarget: TPathRoutine;
begin
  Result:= '';
  for var LArg: TTSNode in PathArgsOf(ANode.Node) do
  begin
    if LArg.NodeType = V210_LAMBDA then Exit(WayFrom(ARoutine, LArg, QUEUE_CALL_DEPTH));
    if LArg.NodeType <> V210_IDENT then Continue;
    var LName: string:= FScope.Text(ARoutine, LArg);
    if FScope.FindMember(FScope.ClassOf(ARoutine.Id), LName, LMember) and FScope.Paths.Find(LMember.Id, LTarget) then
    begin
      Result:= WayFrom(LTarget, Default(TTSNode), QUEUE_CALL_DEPTH);
      if Result <> '' then Exit(LName + STEP + Result);
    end;
  end;
end;

{ A routine of the project with the same name keeps the index from binding a bare Synchronize; in a thread class it is the inherited one. }
function TQueuedWindowRun.IsQueue(ARoutine: TPathRoutine; const ACall: TPathCall): Boolean;
begin
  if PathNameIs(ACall.TargetName, QUEUES) then Exit(True);
  Result:= False;
  if (ACall.TargetName <> '') or (ACall.TargetId <> 0) or (ACall.Receiver <> '') or not MatchText(ACall.Name, QUEUE_NAMES) then Exit;
  var LClass: Int64:= FScope.ClassOf(ARoutine.Id);
  if LClass = 0 then Exit;
  Result:= SameText(FScope.OutsideOf(LClass), THREAD_CLASS);
  for var LId: Int64 in FScope.ChainOf(LClass) do Result:= Result or SameText(FScope.ClassName(LId), THREAD_CLASS);
end;

function TQueuedWindowRun.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRoutine: TPathRoutine in FScope.Paths.Routines do
  begin
    var LHasQueue: Boolean:= False;
    for var LCall: TPathCall in LRoutine.Calls do LHasQueue:= LHasQueue or IsQueue(LRoutine, LCall);
    if not LHasQueue then Continue;
    var LShown: string:= sLineBreak;
    for var LNode: TPathNode in FScope.Paths.NodesOf(LRoutine) do
    begin
      var LCall: TPathCall:= LRoutine.Calls[LNode.Call];
      if not IsQueue(LRoutine, LCall) then Continue;
      var LWay: string:= QueuedWay(LRoutine, LNode);
      if (LWay = '') or LShown.Contains(sLineBreak + LWay + sLineBreak) then Continue;
      LShown:= LShown + LWay + sLineBreak;  // dl:ok concat-in-loop -- one short line for each reported way of a routine, a few
      var LFinding: TLintFinding:= Default(TLintFinding);
      LFinding.RuleId:= RULE_QUEUED_WINDOW;
      LFinding.Severity:= FScope.Paths.Ctx.Cfg.ApplySeverity(RULE_QUEUED_WINDOW, V210_WARNING);
      LFinding.FilePath:= LRoutine.Path;
      LFinding.StartLine:= LCall.Line;
      LFinding.StartCol:= LCall.Col;
      LFinding.EndLine:= LCall.Line;
      LFinding.EndCol:= LCall.Col + Length(LCall.Name);
      LFinding.SymbolName:= LRoutine.Name;
      LFinding.Message:= Format(MSG, [LCall.Name, LWay]);
      Result:= Result + [LFinding];
    end;
  end;
end;

function WindowsInQueuedCode(AScope: TFlowScope): TArray<TLintFinding>;
begin
  var LRun: TQueuedWindowRun:= TQueuedWindowRun.Create(AScope);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
