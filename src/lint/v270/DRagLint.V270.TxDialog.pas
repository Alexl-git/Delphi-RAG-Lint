unit DRagLint.V270.TxDialog;

{ user-input-inside-transaction (2.7): the user can click while a database transaction is open, because the routine runs the
  message loop (Application.ProcessMessages) or shows a message box or a modal form.

  The transaction is followed through the statements of a routine, not through its lines: branches, loops, try / except /
  finally, Exit and raise. At every point it is open, closed, or open on some ways only; a finding needs "open on every
  way that reaches the dialog". Rules of the walk:
    * StartTransaction / BeginTrans of FireDAC, IBX, dbExpress, ADO and BDE opens; any Commit or Rollback closes, also
      the Retaining forms, and also one of another connection (silent when in doubt).
    * an except part starts with the state in which the try part can raise: a Commit at its end closes nothing there.
      Only a raise leaves an except part with an exception: a call in it is not expected to fail as well.
    * a finally part is judged as it is after the try part ended normally.
    * `if X.InTransaction then` is open in its then part and closed in its else part; `if not X.InTransaction then
      X.StartTransaction` is open afterwards.
    * a call is followed into the project routine it is bound to, TX_CALL_DEPTH calls deep: with the transaction open to
      find the dialog, and to learn whether the routine opens or closes the transaction itself.
    * code that never runs (DRagLint.V270.LiveCode) counts for nothing, a Commit in it neither.
  An anonymous method is not followed (nobody says when it runs), and a routine with a goto is not judged.
  A routine that never runs on the main thread (DRagLint.V270.WorkerCode) is not reported: the user does not click there. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id.</summary>
  RULE_TX_DIALOG = 'user-input-inside-transaction';
  /// <summary>How many calls deep a dialog, a start or an end of a transaction is looked for.</summary>
  TX_CALL_DEPTH = 5;

/// <summary>Finds the calls that let the user click while a transaction is open: the message loop and dialogs.</summary>
/// <param name="APaths">The project's calls.</param>
/// <returns>One finding per routine and start of a transaction, on the first call that leads to a dialog, in source order; nil when none.</returns>
/// <remarks>Read-only. Later dialogs of the same transaction are counted in the message.</remarks>
function DialogsInsideTransactions(APaths: TCallPaths): TArray<TLintFinding>;

/// <summary>Whether a call opens a window and waits for the user: a message box, a dialog, a modal form.</summary>
/// <param name="ACall">Any call.</param>
/// <returns>False for the message loop itself (Application.ProcessMessages, HandleMessage).</returns>
function IsWindowCall(const ACall: TPathCall): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.LiveCode  // dl:unit DRagLint.V270.LiveCode accepted -- the shared list of path branches
  , DRagLint.V270.WorkerCode
  ;

const
  SEVERITY = 'warning';
  F_TRY = 'try';
  N_FOR: array[0..1] of string = ('for', 'foreach');
  N_CASE = 'case';
  N_CASE_ARM = 'caseCase';
  N_WHILE = 'while';
  N_REPEAT = 'repeat';
  N_TRY = 'try';
  N_WITH = 'with';
  N_RAISE = 'raise';
  N_GOTO = 'goto';
  N_HANDLER = 'exceptionHandler';
  K_ELSE = 'kElse';
  K_EXCEPT = 'kExcept';
  K_FINALLY = 'kFinally';
  K_NOT = 'kNot';
  IN_TRANSACTION = 'intransaction';
  ACTIVE = 'active';             // TFDTransaction.Active; a dataset has one too
  TRANSACTION_WORD = 'trans';
  INHERITED_START = -1;
  LOOP_ROUNDS = 3;               // two rounds reach the fixed point, the last one reports
  { words that leave the routine or the loop: a statement of their own, or a call }
  W_EXIT = 'exit';
  W_BREAK = 'break';
  W_CONTINUE = 'continue';
  W_ABORT = 'abort';
  W_HALT = 'halt';

  STARTS: array[0..11] of string = ('tfdcustomconnection.starttransaction', 'tfdcustomtransaction.starttransaction',
    'tfdconnection.starttransaction', 'tfdtransaction.starttransaction',
    'tibtransaction.starttransaction', 'tsqlconnection.starttransaction', 'tsqlconnection.begintransaction',
    'tcustomsqlconnection.starttransaction', 'tcustomsqlconnection.begintransaction',
    'tadoconnection.begintrans', 'tdatabase.starttransaction', 'tibdatabase.starttransaction');
  { an end is believed by its name: a call that was not bound may still close the transaction }
  END_NAMES: array[0..10] of string = ('commit', 'commitretaining', 'rollback', 'rollbackretaining', 'committrans', 'rollbacktrans',
    'committransaction', 'rollbacktransaction', 'commitfreeandnil', 'rollbackfreeandnil', 'rollbackincompletefreeandnil');
  DIALOGS: array[0..32] of string = ('forms.tapplication.processmessages', 'forms.tapplication.handlemessage',
    'forms.tapplication.messagebox', 'forms.tapplication.showexception', 'forms.tcustomform.showmodal',
    'forms.tcommoncustomform.showmodal',
    'dialogs.showmessage', 'dialogs.showmessagefmt', 'dialogs.showmessagepos', 'dialogs.messagedlg', 'dialogs.messagedlgpos',
    'dialogs.messagedlgposhelp', 'dialogs.taskmessagedlg', 'dialogs.taskmessagedlgpos', 'dialogs.taskmessagedlgposhelp',
    'dialogs.inputbox', 'dialogs.inputquery', 'dialogs.promptforfilename', 'dialogs.tcommondialog.execute',
    'dialogs.tcustomfiledialog.execute', 'dialogs.tcustomtaskdialog.execute', 'filectrl.selectdirectory',
    'windows.messagebox', 'windows.messageboxa', 'windows.messageboxw', 'windows.messageboxex', 'windows.messageboxexa',
    'windows.messageboxexw', 'windows.dialogbox', 'windows.dialogboxparam', 'commctrl.taskdialog', 'commctrl.taskdialogindirect',
    'cxmessagedialog.cxmessagedlg');
  EXECUTE = 'execute';
  DIALOG_CLASS = 'dialog.execute';
  PUMP = 'ProcessMessages';
  PUMP_ONE = 'HandleMessage';
  PATH_SEPARATOR = '>';
  PLACE_MARK = ' (';

  MSG_PUMP = '%s lets the user click while a database transaction is open (%s)%s -- another action can start in the ' +
    'middle of this one, or the window can close; run the message loop after Commit / Rollback';
  MSG_DIALOG = '%s waits for the user while a database transaction is open (%s)%s -- the records stay locked until the ' +
    'answer comes; show it before the start or after Commit / Rollback';

type
  { Where one transaction was opened. }
  TTxStart = record
    Line: Integer;
    Text: string;
  end;

  { The transaction at one point; both False = no way leads here. }
  TTxState = record
    Open: Boolean;
    Closed: Boolean;
    Start: Integer;   // which start opened it; INHERITED_START = the caller
    function Reached: Boolean;
    function SurelyOpen: Boolean;
    procedure Join(const AOther: TTxState);
    class function Make(AOpen: Boolean; AStart: Integer): TTxState; static;
  end;

  { What a routine does when it is called with the transaction open or closed. }
  TTxSummary = record
    ExitState: TTxState;
    Path: string;        // to the first dialog that runs with the caller's transaction still open; '' = none
  end;

  { One dialog in the routine that opened the transaction. }
  TTxHit = record
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    Start: Integer;
    Path: string;
  end;

  TTxRun = class
  strict private
    FPaths: TCallPaths;
    FNear: TDictionary<Int64, Integer>;       // calls to the nearest start, end or dialog
    FStartNear: TDictionary<Int64, Integer>;  // calls to the nearest start
    FKnown: TDictionary<string, TTxSummary>;
    FWorkers: TWorkerCode;
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    { The effect of one project routine; identity when nothing of interest is within reach. }
    function SummaryOf(ARoutine: TPathRoutine; AOpen: Boolean; ADepthLeft: Integer): TTxSummary;
    function Near(AId: Int64; ADepthLeft: Integer): Boolean;
    function Run: TArray<TLintFinding>;
    property Paths: TCallPaths read FPaths;
  end;

  TTxJump = (tjExit, tjBreak, tjContinue);
  TTxJumps = array[TTxJump] of TTxState;

  { The walk over the statements of one routine. }
  TTxWalk = class
  strict private
    FRun: TTxRun;
    FRoutine: TPathRoutine;
    FDepthLeft: Integer;
    FSites: TDictionary<UInt32, Integer>;  // start byte of a called name -> index in FRoutine.Calls
    FQuiet: Integer;       // > 0: a loop is walked to its fixed point, or a finally for its effect only
    FInHandler: Boolean;   // calls are not expected to raise here
    FRaised: TTxState;     // the state in which the code walked so far can raise
    FJumps: TTxJumps;      // joined over every Exit, Break and Continue not yet arrived
    FSource: TBytes;
    FStarts: TList<TTxStart>;
    FHits: TList<TTxHit>;
    function HasGoto(const ANode: TTSNode): Boolean;
    procedure Hit(const ACall: TPathCall; const AState: TTxState; const APath: string);
    procedure Follow(const ACall: TPathCall; var AState: TTxState);
    procedure Call(const ACall: TPathCall; var AState: TTxState);
    procedure Expression(const ANode: TTSNode; var AState: TTxState);
    procedure List(const ANode: TTSNode; AFrom: Integer; var AState: TTxState);
    function TransactionTest(const ACondition: TTSNode; out ANegated: Boolean): Boolean;
    procedure Branch(const ANode: TTSNode; var AState: TTxState);
    procedure CaseOf(const ANode: TTSNode; var AState: TTxState);
    procedure Pass(const ANode: TTSNode; var AState: TTxState);
    procedure Loop(const ANode: TTSNode; var AState: TTxState);
    procedure Handlers(const ANode: TTSNode; const ABodyRaised: TTxState; var AState: TTxState);
    procedure TryPart(const ANode: TTSNode; var AState: TTxState);
    function Jump(const ANode: TTSNode; var AState: TTxState): Boolean;
    procedure Statement(const ANode: TTSNode; var AState: TTxState);
  public
    constructor Create(ARun: TTxRun; ARoutine: TPathRoutine; ADepthLeft: Integer);
    destructor Destroy; override;
    { The state after the routine when it starts in AEntry. }
    function Walk(const AEntry: TTxState): TTxState;
    property Starts: TList<TTxStart> read FStarts;
    property Hits: TList<TTxHit> read FHits;
  end;

function IsStart(const ACall: TPathCall): Boolean;
begin
  Result:= PathNameIs(ACall.TargetName, STARTS);
end;

function IsEnd(const ACall: TPathCall): Boolean;
begin
  Result:= MatchText(ACall.Name, END_NAMES);
end;

function IsDialog(const ACall: TPathCall): Boolean;
begin
  Result:= PathNameIs(ACall.TargetName, DIALOGS) or
    ((ACall.TargetId = 0) and SameText(ACall.Name, EXECUTE) and EndsText(DIALOG_CLASS, ACall.TargetName));
end;

function IsWindowCall(const ACall: TPathCall): Boolean;
begin
  Result:= IsDialog(ACall) and not MatchText(ACall.Name, [PUMP, PUMP_ONE]);
end;

{ ---------- TTxState ---------- }

function TTxState.Reached: Boolean;
begin
  Result:= Open or Closed;
end;

function TTxState.SurelyOpen: Boolean;
begin
  Result:= Open and not Closed;
end;

procedure TTxState.Join(const AOther: TTxState);
begin
  if AOther.Open and not Open then Start:= AOther.Start;
  Open:= Open or AOther.Open;
  Closed:= Closed or AOther.Closed;
end;

class function TTxState.Make(AOpen: Boolean; AStart: Integer): TTxState;
begin
  Result.Open:= AOpen;
  Result.Closed:= not AOpen;
  Result.Start:= AStart;
end;

{ ---------- TTxWalk ---------- }

constructor TTxWalk.Create(ARun: TTxRun; ARoutine: TPathRoutine; ADepthLeft: Integer);
begin
  inherited Create;
  FRun:= ARun;
  FRoutine:= ARoutine;
  FDepthLeft:= ADepthLeft;
  FSites:= TDictionary<UInt32, Integer>.Create;
  FStarts:= TList<TTxStart>.Create;
  FHits:= TList<TTxHit>.Create;
  for var LNode: TPathNode in ARun.Paths.NodesOf(ARoutine) do
    if not LNode.InLambda then FSites.AddOrSetValue(LNode.Node.StartByte, LNode.Call);
end;

destructor TTxWalk.Destroy;
begin
  FHits.Free;
  FStarts.Free;
  FSites.Free;
  inherited Destroy;
end;

function TTxWalk.HasGoto(const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType = N_GOTO then Exit(True);
  Result:= False;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if HasGoto(ANode.NamedChild(I)) then Exit(True);
end;

procedure TTxWalk.Hit(const ACall: TPathCall; const AState: TTxState; const APath: string);
begin
  if (FQuiet > 0) or not AState.SurelyOpen then Exit;
  for var LKnown: TTxHit in FHits do
    if (LKnown.Line = ACall.Line) and (LKnown.Col = ACall.Col) then Exit;
  var LHit: TTxHit;
  LHit.Line:= ACall.Line;
  LHit.Col:= ACall.Col;
  LHit.EndCol:= ACall.Col + Length(ACall.Name);
  LHit.Start:= AState.Start;
  LHit.Path:= APath;
  FHits.Add(LHit);
end;

{ A call of a project routine: what it shows, opens and closes. }
procedure TTxWalk.Follow(const ACall: TPathCall; var AState: TTxState);
var
  LTarget: TPathRoutine;
begin
  if (FDepthLeft <= 0) or not FRun.Near(ACall.TargetId, FDepthLeft - 1) then Exit;
  if not FRun.Paths.Find(ACall.TargetId, LTarget) then Exit;
  var LAfter: TTxState:= Default(TTxState);
  if AState.Open then
  begin
    var LSummary: TTxSummary:= FRun.SummaryOf(LTarget, True, FDepthLeft - 1);
    if LSummary.Path <> '' then Hit(ACall, AState, LTarget.ShortName + ' ' + PATH_SEPARATOR + ' ' + LSummary.Path);
    if LSummary.ExitState.Open then LSummary.ExitState.Start:= AState.Start;
    LAfter.Join(LSummary.ExitState);
  end;
  if AState.Closed then
  begin
    var LSummary: TTxSummary:= FRun.SummaryOf(LTarget, False, FDepthLeft - 1);
    if LSummary.ExitState.Open then
    begin
      var LStart: TTxStart;
      LStart.Line:= ACall.Line;
      LStart.Text:= Format('opened by %s, called at line %d', [LTarget.ShortName, ACall.Line]);
      LSummary.ExitState.Start:= FStarts.Add(LStart);
    end;
    LAfter.Join(LSummary.ExitState);
  end;
  { a routine that never returns normally tells nothing: go on as if it had not been called }
  if LAfter.Reached then AState:= LAfter;
end;

procedure TTxWalk.Call(const ACall: TPathCall; var AState: TTxState);
begin
  if IsStart(ACall) then
  begin
    var LStart: TTxStart;
    LStart.Line:= ACall.Line;
    LStart.Text:= Format('%s at line %d', [ACall.Shown, ACall.Line]);
    AState:= TTxState.Make(True, Integer(FStarts.Add(LStart)));  // dl:ok nativeint-truncation@c0b6 -- the count or index of a list in memory, far below 2^31
    Exit;
  end;
  if IsEnd(ACall) then
  begin
    AState:= TTxState.Make(False, INHERITED_START);
    Exit;
  end;
  var LBefore: TTxState:= AState;
  if IsDialog(ACall) then Hit(ACall, AState, ACall.Shown)
  else if ACall.TargetId <> 0 then Follow(ACall, AState);
  { a call that ends the transaction itself is not counted as one that fails with it open }
  if not FInHandler and (LBefore.Open <= AState.Open) then FRaised.Join(LBefore);
end;

{ The calls of an expression, arguments before the call they belong to. }
procedure TTxWalk.Expression(const ANode: TTSNode; var AState: TTxState);
var
  LAt: Integer;
begin
  if ANode.IsNull or (ANode.NodeType = V210_LAMBDA) then Exit;
  if ANode.NodeType = V210_IDENT then
  begin
    if AState.Reached and FSites.TryGetValue(ANode.StartByte, LAt) then Call(FRoutine.Calls[LAt], AState);
    Exit;
  end;
  if ANode.NodeType = V210_CALL then
  begin
    for var LArg: TTSNode in V210Args(ANode) do Expression(LArg, AState);
    Expression(ANode.ChildByField(V210_F_ENTITY), AState);
    Exit;
  end;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Expression(ANode.NamedChild(I), AState);
end;

procedure TTxWalk.List(const ANode: TTSNode; AFrom: Integer; var AState: TTxState);
begin
  for var I: Integer:= AFrom to Integer(ANode.NamedChildCount) - 1 do
  begin
    if not AState.Reached then Exit;
    Statement(ANode.NamedChild(I), AState);
  end;
end;

{ `X.InTransaction` or `not X.InTransaction` as the whole condition. }
function TTxWalk.TransactionTest(const ACondition: TTSNode; out ANegated: Boolean): Boolean;
begin
  ANegated:= False;
  var LNode: TTSNode:= V210Unwrap(ACondition);
  if (not LNode.IsNull) and (LNode.NodeType = V210_UNARY) and (LNode.NamedChildCount = 2) and (LNode.NamedChild(0).NodeType = K_NOT) then
  begin
    ANegated:= True;
    LNode:= LNode.NamedChild(1);
  end;
  LNode:= V210Leaf(LNode);
  if LNode.IsNull then Exit(False);
  var LText: string:= LowerCase(CmpText(FSource, LNode));
  Result:= (LText = IN_TRANSACTION) or ((LText = ACTIVE) and ContainsText(CmpText(FSource, ACondition), TRANSACTION_WORD));
end;

procedure TTxWalk.Branch(const ANode: TTSNode; var AState: TTxState);
begin
  var LBranch: TPathBranch:= TPathBranch.Make(ANode);
  var LCondition: TTSNode:= LBranch.Condition;
  var LThen: TTSNode:= LBranch.ThenPart;
  var LElse: TTSNode:= LBranch.ElsePart;
  if LCondition.IsNull then Exit;
  Expression(LCondition, AState);
  case FRun.Paths.Live.Truth(FRoutine.Path, FSource, LCondition) of
    ptAlways:
      begin
        Statement(LThen, AState);
        Exit;
      end;
    ptNever:
      begin
        Statement(LElse, AState);
        Exit;
      end;
  end;
  var LOther: TTxState:= AState;
  var LNegated: Boolean;
  if TransactionTest(LCondition, LNegated) and AState.Reached then
  begin
    var LOpen: TTxState:= TTxState.Make(True, AState.Start);
    var LClosed: TTxState:= TTxState.Make(False, INHERITED_START);
    { whose transaction it is stays unknown when none was seen: then it is nobody's to report }
    if not AState.Open then LOpen:= AState;
    AState:= if LNegated then LClosed else LOpen;
    LOther:= if LNegated then LOpen else LClosed;
    { `if not InTransaction then StartTransaction`: open afterwards, whoever opened it }
    if LNegated and not LOther.Open then
    begin
      Statement(LThen, AState);
      { the part left the routine: only the other way goes on }
      if not AState.Reached then AState:= LOther;
      if not LElse.IsNull then
      begin
        Statement(LElse, LOther);
        AState.Join(LOther);
      end;
      Exit;
    end;
  end;
  Statement(LThen, AState);
  if not LElse.IsNull then Statement(LElse, LOther);
  AState.Join(LOther);
end;

procedure TTxWalk.CaseOf(const ANode: TTSNode; var AState: TTxState);
begin
  var LAfter: TTxState:= Default(TTxState);
  var LHasElse: Boolean:= False;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if LChild.NodeType = K_ELSE then
    begin
      LHasElse:= True;
      var LElse: TTxState:= AState;
      List(ANode, I + 1, LElse);
      LAfter.Join(LElse);
      Break;
    end;
    if LChild.NodeType = N_CASE_ARM then
    begin
      var LArm: TTxState:= AState;
      Statement(LChild.ChildByField(V210_F_BODY), LArm);
      LAfter.Join(LArm);
    end
    else Expression(LChild, AState);
  end;
  if not LHasElse then LAfter.Join(AState);
  AState:= LAfter;
end;

{ One pass through a loop: AState is the state at its head, and afterwards the state in which the next pass would start. }
procedure TTxWalk.Pass(const ANode: TTSNode; var AState: TTxState);
begin
  FJumps[tjContinue]:= Default(TTxState);
  Statement(ANode.ChildByField(V210_F_BODY), AState);
  AState.Join(FJumps[tjContinue]);
end;

procedure TTxWalk.Loop(const ANode: TTSNode; var AState: TTxState);
var
  LHead, LNext, LAfter: TTxState;
begin
  var LOuterBreak: TTxState:= FJumps[tjBreak];
  var LOuterContinue: TTxState:= FJumps[tjContinue];
  var LIsRepeat: Boolean:= ANode.NodeType = N_REPEAT;
  var LIsWhile: Boolean:= ANode.NodeType = N_WHILE;
  if MatchStr(ANode.NodeType, N_FOR) then
    for var LPart: TTSNode in V210Children(ANode) do
      if not V210Same(LPart, ANode.ChildByField(V210_F_BODY)) then Expression(LPart, AState);
  LHead:= AState;
  LAfter:= AState;
  { two passes reach the fixed point: the state only grows, and has two parts }
  for var LRound: Integer:= 1 to LOOP_ROUNDS do
  begin
    var LLast: Boolean:= LRound = LOOP_ROUNDS;
    if not LLast then Inc(FQuiet);
    try
      FJumps[tjBreak]:= Default(TTxState);
      LNext:= LHead;
      if LIsWhile then Expression(ANode.ChildByField(V210_F_CONDITION), LNext);
      LAfter:= LNext;
      Pass(ANode, LNext);
      if LIsRepeat then
      begin
        if LNext.Reached then Expression(ANode.ChildByField(V210_F_CONDITION), LNext);
        LAfter:= LNext;
      end;
      if not LLast then LHead.Join(LNext)
      else if not (LIsRepeat or LIsWhile) then LAfter.Join(LNext);
      LAfter.Join(FJumps[tjBreak]);
    finally
      if not LLast then Dec(FQuiet);
    end;
  end;
  FJumps[tjBreak]:= LOuterBreak;
  FJumps[tjContinue]:= LOuterContinue;
  AState:= LAfter;
end;

{ The except part. ABodyRaised is the state in which the try part can raise; AState, the state after the whole try. }
procedure TTxWalk.Handlers(const ANode: TTSNode; const ABodyRaised: TTxState; var AState: TTxState);
begin
  { the failure of interest is the one between start and end }
  var LEntry: TTxState:= if ABodyRaised.Open then TTxState.Make(True, ABodyRaised.Start) else ABodyRaised;
  if not LEntry.Reached then Exit;
  var LWasHandler: Boolean:= FInHandler;
  FInHandler:= True;
  try
    var LSeen: Boolean:= False;
    var LAny: Boolean:= False;
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    begin
      var LChild: TTSNode:= ANode.NamedChild(I);
      if LChild.NodeType = K_EXCEPT then LSeen:= True;
      if not LSeen or not MatchStr(LChild.NodeType, [N_HANDLER, PATH_LISTS[1], PATH_LISTS[2]]) then Continue;
      var LState: TTxState:= LEntry;
      Statement(if LChild.NodeType = N_HANDLER then LChild.ChildByField(V210_F_BODY) else LChild, LState);
      AState.Join(LState);
      LAny:= True;
    end;
    { an empty except part swallows the exception and goes on }
    if not LAny then AState.Join(ABodyRaised);
  finally
    FInHandler:= LWasHandler;
  end;
end;

procedure TTxWalk.TryPart(const ANode: TTSNode; var AState: TTxState);
begin
  var LFinally: TTSNode:= Default(TTSNode);
  var LIsFinally: Boolean:= False;
  for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do
    if ANode.NamedChild(I).NodeType = K_FINALLY then LIsFinally:= True
    else if LIsFinally and (ANode.NamedChild(I).NodeType = PATH_LISTS[1]) then LFinally:= ANode.NamedChild(I);

  var LOuterRaised: TTxState:= FRaised;
  var LWasHandler: Boolean:= FInHandler;
  var LOuterJumps: TTxJumps:= FJumps;
  FRaised:= Default(TTxState);
  FJumps:= Default(TTxJumps);
  FInHandler:= False;
  Statement(ANode.ChildByField(F_TRY), AState);
  var LRaised: TTxState:= FRaised;
  FInHandler:= LWasHandler;
  FRaised:= LOuterRaised;

  if not LIsFinally then
  begin
    for var LJump: TTxJump:= Low(TTxJump) to High(TTxJump) do FJumps[LJump].Join(LOuterJumps[LJump]);
    Handlers(ANode, LRaised, AState);
    Exit;
  end;

  { the finally part does not raise either; on the ways of an exception and of a jump only its effect counts }
  FInHandler:= True;
  Inc(FQuiet);
  try
    var LInner: TTxJumps:= FJumps;
    FJumps:= LOuterJumps;
    Statement(LFinally, LRaised);
    for var LJump: TTxJump:= Low(TTxJump) to High(TTxJump) do
    begin
      Statement(LFinally, LInner[LJump]);
      FJumps[LJump].Join(LInner[LJump]);
    end;
  finally
    Dec(FQuiet);
  end;
  Statement(LFinally, AState);
  FInHandler:= LWasHandler;
  FRaised.Join(LRaised);
end;

{ exit, break, continue, abort, halt as a statement of their own. }
function TTxWalk.Jump(const ANode: TTSNode; var AState: TTxState): Boolean;
begin
  Result:= True;
  var LName: TTSNode:= if (ANode.NodeType = V210_STATEMENT) and (ANode.NamedChildCount > 0) then ANode.NamedChild(0) else ANode;
  if LName.NodeType = V210_CALL then LName:= LName.ChildByField(V210_F_ENTITY);
  if LName.IsNull or (LName.NodeType <> V210_IDENT) then Exit(False);
  var LWord: string:= CmpText(FSource, LName);
  if SameText(LWord, W_EXIT) then
  begin
    Expression(ANode, AState);
    FJumps[tjExit].Join(AState);
  end
  else if SameText(LWord, W_BREAK) then FJumps[tjBreak].Join(AState)
  else if SameText(LWord, W_CONTINUE) then FJumps[tjContinue].Join(AState)
  else if SameText(LWord, W_ABORT) then FRaised.Join(AState)
  else if not SameText(LWord, W_HALT) then Exit(False);
  AState:= Default(TTxState);
end;

procedure TTxWalk.Statement(const ANode: TTSNode; var AState: TTxState);
begin
  if ANode.IsNull or not AState.Reached then Exit;
  var LType: string:= ANode.NodeType;
  if MatchStr(LType, PATH_LISTS) then List(ANode, 0, AState)
  else if MatchStr(LType, PATH_BRANCHES) then Branch(ANode, AState)
  else if (LType = V210_STATEMENT) and (ANode.NamedChildCount = 1) and MatchStr(ANode.NamedChild(0).NodeType, PATH_BRANCHES) then
    Branch(ANode.NamedChild(0), AState)
  else if LType = N_CASE then CaseOf(ANode, AState)
  else if (LType = N_WHILE) or (LType = N_REPEAT) or MatchStr(LType, N_FOR) then Loop(ANode, AState)
  else if LType = N_TRY then TryPart(ANode, AState)
  else if LType = N_WITH then
  begin
    Expression(ANode.ChildByField(V210_F_ENTITY), AState);
    Statement(ANode.ChildByField(V210_F_BODY), AState);
  end
  else if LType = N_RAISE then
  begin
    Expression(ANode, AState);
    FRaised.Join(AState);
    AState:= Default(TTxState);
  end
  else if not ((LType = V210_STATEMENT) or (LType = V210_CALL) or (LType = V210_IDENT)) or not Jump(ANode, AState) then
    Expression(ANode, AState);
end;

function TTxWalk.Walk(const AEntry: TTxState): TTxState;
begin
  Result:= AEntry;
  var LBody: TTSNode:= FRun.Paths.Body(FRoutine);
  if LBody.IsNull or HasGoto(LBody) then Exit;
  FSource:= FRun.Paths.SourceOf(FRoutine);
  Statement(LBody, Result);
  Result.Join(FJumps[tjExit]);
end;

{ ---------- TTxRun ---------- }

constructor TTxRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FWorkers:= TWorkerCode.Create(APaths);
  FKnown:= TDictionary<string, TTxSummary>.Create;
  FNear:= APaths.Distances(
    function(const ACall: TPathCall): Boolean
    begin
      Result:= IsStart(ACall) or IsEnd(ACall) or IsDialog(ACall);
    end, TX_CALL_DEPTH);
  FStartNear:= APaths.Distances(IsStart, TX_CALL_DEPTH);
end;

destructor TTxRun.Destroy;
begin
  FWorkers.Free;
  FStartNear.Free;
  FNear.Free;
  FKnown.Free;
  inherited Destroy;
end;

function TTxRun.Near(AId: Int64; ADepthLeft: Integer): Boolean;
var
  LDistance: Integer;
begin
  Result:= FNear.TryGetValue(AId, LDistance) and (LDistance <= ADepthLeft);
end;

function TTxRun.SummaryOf(ARoutine: TPathRoutine; AOpen: Boolean; ADepthLeft: Integer): TTxSummary;
begin
  var LKey: string:= Format('%d|%d|%d', [ARoutine.Id, Ord(AOpen), ADepthLeft]);
  if FKnown.TryGetValue(LKey, Result) then Exit;
  var LEntry: TTxState:= TTxState.Make(AOpen, INHERITED_START);
  Result.ExitState:= LEntry;
  Result.Path:= '';
  { a routine that calls itself meets this first answer: no change }
  FKnown.Add(LKey, Result);
  var LWalk: TTxWalk:= TTxWalk.Create(Self, ARoutine, ADepthLeft);
  try
    Result.ExitState:= LWalk.Walk(LEntry);
    if AOpen then
      for var LHit: TTxHit in LWalk.Hits do
        if LHit.Start = INHERITED_START then
        begin
          { the place of the dialog itself only, not of every call on the way }
          Result.Path:= if LHit.Path.EndsWith(')') then LHit.Path
            else Format('%s' + PLACE_MARK + '%s:%d)', [LHit.Path, ExtractFileName(ARoutine.Path), LHit.Line]);
          Break;
        end;
  finally
    LWalk.Free;
  end;
  FKnown.AddOrSetValue(LKey, Result);
end;

{ The path ends at the message loop, not at a dialog. }
function IsPumpPath(const APath: string): Boolean;
begin
  var LLast: string:= APath.Substring(APath.LastIndexOf(PATH_SEPARATOR) + 1).Split([PLACE_MARK])[0];
  Result:= EndsText(PUMP, LLast) or EndsText(PUMP_ONE, LLast);
end;

function TTxRun.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    if not FStartNear.ContainsKey(LRoutine.Id) then Continue;
    var LWalk: TTxWalk:= TTxWalk.Create(Self, LRoutine, TX_CALL_DEPTH);
    try
      LWalk.Walk(TTxState.Make(False, INHERITED_START));
      if (LWalk.Hits.Count = 0) or FWorkers.NeverOnMainThread(LRoutine) then Continue;
      for var I: Integer:= 0 to LWalk.Hits.Count - 1 do
      begin
        var LHit: TTxHit:= LWalk.Hits[I];
        if LHit.Start = INHERITED_START then Continue;
        var LFirst: Boolean:= True;
        var LMore: TArray<string>:= nil;
        for var J: Integer:= 0 to LWalk.Hits.Count - 1 do
          if (J <> I) and (LWalk.Hits[J].Start <> INHERITED_START) and
            (LWalk.Starts[LWalk.Hits[J].Start].Line = LWalk.Starts[LHit.Start].Line) then
          begin
            if J < I then LFirst:= False;
            LMore:= LMore + [IntToStr(LWalk.Hits[J].Line)];
          end;
        if not LFirst then Continue;
        var LFinding: TLintFinding:= Default(TLintFinding);
        LFinding.RuleId:= RULE_TX_DIALOG;
        LFinding.Severity:= FPaths.Ctx.Cfg.ApplySeverity(RULE_TX_DIALOG, SEVERITY);
        LFinding.FilePath:= LRoutine.Path;
        LFinding.StartLine:= LHit.Line;
        LFinding.StartCol:= LHit.Col;
        LFinding.EndLine:= LHit.Line;
        LFinding.EndCol:= LHit.EndCol;
        LFinding.Message:= Format(if IsPumpPath(LHit.Path) then MSG_PUMP else MSG_DIALOG, [LHit.Path, LWalk.Starts[LHit.Start].Text,
          if LMore = nil then '' else '; again at line ' + string.Join(', ', LMore)]);
        Result:= Result + [LFinding];
      end;
    finally
      LWalk.Free;
    end;
  end;
end;

function DialogsInsideTransactions(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TTxRun:= TTxRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
