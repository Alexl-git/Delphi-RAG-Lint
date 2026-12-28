unit DRagLint.V300.DatasetReenter;

{ dataset-event-reenters: an event of a dataset makes the dataset fire the same event again. BeforePost that calls Post, or that moves to
  another record (which posts first), AfterScroll that moves, AfterPost that edits and posts: each run starts the next one, until the
  stack is full or until the last record. OnCalcFields and OnFilterRecord run while the dataset reads a record; they must not move, edit
  or refresh it at all.

  PROOF. The handler belongs to the event through the form file. The dataset is the one that carries the event: its component name, or the
  parameter of the handler. Calls of the same form are followed, up to REENTER_DEPTH deep, for the component name.

  SILENT when something can stop the second run: the call, or a call on the way, stands under an `if` or a `case`, behind an `if .. then
  Exit`, or in an except part, or the routine takes the handler off the dataset. For OnCalcFields and OnFilterRecord only a condition on the State
  of the dataset counts: there it is always dsCalcFields or dsFilter. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Query.Flow.Scope
  ;

const
  /// <summary>Rule id: a dataset event that fires itself.</summary>
  RULE_DATASET_REENTER = 'dataset-event-reenters';
  /// <summary>How many calls deep the dataset call is looked for.</summary>
  REENTER_DEPTH = 3;

/// <summary>Finds dataset events that make their dataset fire them again.</summary>
/// <param name="AScope">Types and names of the project.</param>
/// <returns>One finding per handler, on the call in the handler.</returns>
function DatasetEventsThatReenter(AScope: TFlowScope): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  ;

type
  TEventRow = record
    Event: string;
    Calls: string;       { the calls that fire it again, each between blanks }
    IsReading: Boolean;  { runs while a record is read: a condition does not help }
  end;

  { What one handler is asked. }
  THandler = record
    Row: TEventRow;
    Shown: string;          { Orders.BeforePost }
    Dataset: string;        { the component }
  end;

const
  MOVES = ' first last next prior moveby locate findkey gotokey gotobookmark ';
  READING = MOVES + ' edit insert append post delete refresh open close requery ';
  EVENTS: array[0..13] of TEventRow = (
    (Event: 'BeforePost'; Calls: MOVES + ' post insert append refresh checkbrowsemode '; IsReading: False),
    (Event: 'AfterPost'; Calls: ' post '; IsReading: False),
    (Event: 'BeforeScroll'; Calls: MOVES; IsReading: False),
    (Event: 'AfterScroll'; Calls: MOVES; IsReading: False),
    (Event: 'BeforeEdit'; Calls: ' edit '; IsReading: False),
    (Event: 'BeforeInsert'; Calls: ' insert append '; IsReading: False),
    (Event: 'AfterInsert'; Calls: ' insert append '; IsReading: False),
    (Event: 'OnNewRecord'; Calls: ' insert append '; IsReading: False),
    (Event: 'BeforeDelete'; Calls: ' delete '; IsReading: False),
    (Event: 'AfterDelete'; Calls: ' delete '; IsReading: False),
    (Event: 'BeforeRefresh'; Calls: ' refresh '; IsReading: False),
    (Event: 'AfterRefresh'; Calls: ' refresh '; IsReading: False),
    (Event: 'OnCalcFields'; Calls: READING; IsReading: True),
    (Event: 'OnFilterRecord'; Calls: READING; IsReading: True));
  AFTER_POST = 'AfterPost';
  EDITS: array[0..2] of string = ('Edit', 'Insert', 'Append');
  CONDITIONS: array[0..2] of string = ('if', 'ifElse', 'case');
  WORD_EXCEPT = 'kExcept';
  WORD_TRY = 'try';
  WORD_EXIT = 'exit';
  WORD_ABORT = 'abort';
  WORD_STATE = '.state';
  SELF_DOT = 'Self.';
  STEP = ' > ';
  SQL_EVENTS =
    'SELECT e.target_symbol_id, e.via_text FROM indirect_edges e WHERE e.kind = ''dfm-event'' AND e.confidence = ''resolved'' ORDER BY e.id';
  MSG_AGAIN = '%s (%s) calls %s, and that fires %s again: the handler starts itself. Move the call out of the event, or stop the second run with a flag';
  MSG_READING = '%s (%s) calls %s while the dataset reads a record: the record it is working on changes under it. Move the call out of the event';

type
  TReenterRun = class
  strict private
    FScope: TFlowScope;
    FFound: TArray<TLintFinding>;
    FSeen: TDictionary<Int64, Boolean>;
    procedure Look(ARoutine: TPathRoutine; const AHandler: THandler);
    function IsStopped(ARoutine: TPathRoutine; const ANode: TTSNode; const ARow: TEventRow): Boolean;
    function IsOwn(ARoutine: TPathRoutine; const ACall: TPathCall; const AHandler: THandler; const AParam: string): Boolean;
    function WayFrom(ARoutine: TPathRoutine; const AHandler: THandler; const AParam: string; ADepth: Integer; out ANode: TPathNode): string;
  public
    constructor Create(AScope: TFlowScope);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TReenterRun.Create(AScope: TFlowScope);
begin
  inherited Create;
  FScope:= AScope;
  FSeen:= TDictionary<Int64, Boolean>.Create;
end;

destructor TReenterRun.Destroy;
begin
  FSeen.Free;
  inherited Destroy;
end;

{ Something decides whether the call at ANode runs. }
function TReenterRun.IsStopped(ARoutine: TPathRoutine; const ANode: TTSNode; const ARow: TEventRow): Boolean;

  { AIf decides: any condition does, in an event that runs while a record is read only one on the State. }
  function Decides(const AIf: TTSNode): Boolean;
  begin
    Result:= not ARow.IsReading or ContainsText(FScope.Text(ARoutine, AIf.ChildByField(V210_F_CONDITION)), WORD_STATE);
  end;

begin
  var LBody: TTSNode:= FScope.Paths.Body(ARoutine);
  if ContainsText(FScope.Text(ARoutine, LBody).Replace(' ', ''), '.' + ARow.Event + ':=') then Exit(True);
  var LNode: TTSNode:= ANode;
  while not (LNode.IsNull or V210Same(LNode, LBody)) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.IsNull then Break;
    if MatchStr(LUp.NodeType, CONDITIONS) and not V210Same(LUp.ChildByField(V210_F_CONDITION), LNode) and Decides(LUp) then Exit(True);
    for var I: Integer:= 0 to Integer(LUp.ChildCount) - 1 do
    begin
      var LBefore: TTSNode:= LUp.Child(I);
      if LBefore.StartByte >= LNode.StartByte then Break;
      if not ARow.IsReading and (LUp.NodeType = WORD_TRY) and (LBefore.NodeType = WORD_EXCEPT) then Exit(True);
      if not (MatchStr(LBefore.NodeType, CONDITIONS) and Decides(LBefore)) then Continue;
      var LText: string:= FScope.Text(ARoutine, LBefore);
      if ContainsText(LText, WORD_EXIT) or ContainsText(LText, WORD_ABORT) then Exit(True);
    end;
    LNode:= LUp;
  end;
  Result:= False;
end;

{ The receiver is the dataset that carries the event. }
function TReenterRun.IsOwn(ARoutine: TPathRoutine; const ACall: TPathCall; const AHandler: THandler; const AParam: string): Boolean;
var
  LLocal: TFlowLocal;
begin
  var LReceiver: string:= ACall.Receiver.Trim;
  if StartsText(SELF_DOT, LReceiver) then LReceiver:= LReceiver.Substring(Length(SELF_DOT));
  if LReceiver = '' then Exit(False);
  if (AParam <> '') and SameText(LReceiver, AParam) then Exit(True);
  Result:= SameText(LReceiver, AHandler.Dataset) and not FScope.FindLocal(ARoutine, LReceiver, LLocal);
end;

{ The way to a call that fires the event again; '' when there is none. ANode = its first call. }
function TReenterRun.WayFrom(ARoutine: TPathRoutine; const AHandler: THandler; const AParam: string; ADepth: Integer; out ANode: TPathNode): string;
var
  LTarget: TPathRoutine;
  LInner: TPathNode;
begin
  Result:= '';
  ANode:= Default(TPathNode);
  var LIsEdited: Boolean:= AHandler.Row.Event <> AFTER_POST;
  for var LNode: TPathNode in FScope.Paths.NodesOf(ARoutine) do
  begin
    if LNode.InLambda then Continue;
    var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
    var LWay: string:= '';
    if IsOwn(ARoutine, LCall, AHandler, AParam) then
    begin
      LIsEdited:= LIsEdited or MatchText(LCall.Name, EDITS);   { Post does nothing before Edit }
      if LIsEdited and ContainsText(AHandler.Row.Calls, ' ' + LCall.Name + ' ') then LWay:= LCall.Shown;
    end
    else if (ADepth > 0) and (LCall.TargetId <> 0) and (LCall.TargetId <> ARoutine.Id) and FScope.Paths.Find(LCall.TargetId, LTarget) and
      (LTarget.OwnerId = ARoutine.OwnerId) then
    begin
      LWay:= WayFrom(LTarget, AHandler, '', ADepth - 1, LInner);
      if LWay <> '' then LWay:= LCall.Shown + STEP + LWay;
    end;
    if (LWay = '') or IsStopped(ARoutine, LNode.Node, AHandler.Row) then Continue;
    ANode:= LNode;
    Exit(LWay);
  end;
end;

procedure TReenterRun.Look(ARoutine: TPathRoutine; const AHandler: THandler);
var
  LNode: TPathNode;
  LParam: string;
begin
  { the first parameter of the handler: (DataSet: TDataSet) }
  LParam:= '';
  var LHead: string:= FScope.Text(ARoutine, FScope.Paths.Body(ARoutine).Parent);
  var LOpen: Integer:= LHead.IndexOf('(');
  if (LOpen >= 0) and (LHead.IndexOf(':', LOpen) > LOpen) then LParam:= LHead.Substring(LOpen + 1, LHead.IndexOf(':', LOpen) - LOpen - 1).Trim;
  var LWay: string:= WayFrom(ARoutine, AHandler, LParam, REENTER_DEPTH, LNode);
  if LWay = '' then Exit;
  FSeen.Add(ARoutine.Id, True);
  var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
  var LFinding: TLintFinding:= Default(TLintFinding);
  LFinding.RuleId:= RULE_DATASET_REENTER;
  LFinding.Severity:= FScope.Paths.Ctx.Cfg.ApplySeverity(RULE_DATASET_REENTER, V210_WARNING);
  LFinding.FilePath:= ARoutine.Path;
  LFinding.StartLine:= LCall.Line;
  LFinding.StartCol:= LCall.Col;
  LFinding.EndLine:= LCall.Line;
  LFinding.EndCol:= LCall.Col + Length(LCall.Name);
  LFinding.SymbolName:= ARoutine.Name;
  LFinding.Message:= if AHandler.Row.IsReading then Format(MSG_READING, [ARoutine.ShortName, AHandler.Shown, LWay])
    else Format(MSG_AGAIN, [ARoutine.ShortName, AHandler.Shown, LWay, AHandler.Row.Event]);
  FFound:= FFound + [LFinding];
end;

function TReenterRun.Run: TArray<TLintFinding>;
begin
  PathQuery(FScope.Paths.Ctx, SQL_EVENTS,
    procedure(ARow: TArray<string>)
    var
      LRoutine: TPathRoutine;
      LHandler: THandler;
    begin
      var LDot: Integer:= ARow[1].LastIndexOf('.');
      if (LDot <= 0) or FSeen.ContainsKey(StrToInt64(ARow[0])) then Exit;
      for var LRow: TEventRow in EVENTS do
        if SameText(LRow.Event, ARow[1].Substring(LDot + 1)) and FScope.Paths.Find(StrToInt64(ARow[0]), LRoutine) and
          not FScope.Paths.Body(LRoutine).IsNull then
        begin
          LHandler.Row:= LRow;
          LHandler.Shown:= ARow[1];
          LHandler.Dataset:= ARow[1].Substring(0, LDot);
          Look(LRoutine, LHandler);
        end;
    end);
  Result:= FFound;
end;

function DatasetEventsThatReenter(AScope: TFlowScope): TArray<TLintFinding>;
begin
  var LRun: TReenterRun:= TReenterRun.Create(AScope);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
