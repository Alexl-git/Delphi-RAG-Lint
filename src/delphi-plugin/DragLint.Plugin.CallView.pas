unit DragLint.Plugin.CallView;

/// <summary>What the callers view shows and when it asks: the one data unit behind the dockable window of RAD Studio and the Calls page
/// of DL Console.</summary>
/// <remarks>No window, no ToolsAPI, no process: a host hands over the engine (ICallViewEngine) and the time, so both hosts say the same
/// and the tests need neither. Main thread only; nothing here waits.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  System.SysUtils;

const
  /// <summary>The cursor must rest so long before the engine is asked.</summary>
  CALL_VIEW_REST_MS = 150;
  /// <summary>An answer that takes longer is announced ("Looking up ...").</summary>
  CALL_VIEW_SLOW_MS = 150;

type
  /// <summary>The engine as the view sees it.</summary>
  ICallViewEngine = interface
    ['{0B5A9C1E-6E0C-4B7D-9F55-52E3C1C0A728}']
    /// <summary>True when a question can be sent now. May start the engine; never waits.</summary>
    function Ready: Boolean;
    /// <summary>Why it is not ready, for the user.</summary>
    function WhyNot: string;
    /// <summary>A number that changes when the engine was restarted: questions sent before get no answer.</summary>
    function Serial: Integer;
    /// <summary>Sends a question.</summary>
    /// <param name="pMethod">The request.</param>
    /// <param name="pParams">Its parameters; the caller keeps them.</param>
    /// <param name="pOnAnswer">Called once on the main thread with the result, or nil when the engine refused; the result is freed after
    /// the call.</param>
    /// <returns>A number for Cancel; 0 when nothing was sent.</returns>
    function Send(const pMethod: string; pParams: TJSONObject; const pOnAnswer: TProc<TJSONValue>): Integer;
    /// <summary>Drops a question: its answer is not delivered.</summary>
    /// <param name="pId">The number Send returned.</param>
    procedure Cancel(pId: Integer);
  end;

  /// <summary>The branches of the tree, in their order.</summary>
  TCallViewSection = (
    /// <summary>Who calls, reads or writes it.</summary>
    csCallers,
    /// <summary>Who calls, reads or writes it in every project of the group; only when the manifest has a group with this project.</summary>
    csGroup,
    /// <summary>Which places of the group send the constant, or the constants this routine handles; only for a protocol of the manifest.</summary>
    csSentBy,
    /// <summary>Which places of the group act on the constant, or on the constants this routine sends; only for a protocol of the manifest.</summary>
    csHandledBy,
    /// <summary>What it calls.</summary>
    csCallees,
    /// <summary>Every place it is named at.</summary>
    csUses,
    /// <summary>The form events that end in it.</summary>
    csEvents,
    /// <summary>The tests that end in it.</summary>
    csTests);

  /// <summary>What a node of the tree is.</summary>
  TCallViewNodeKind = (
    /// <summary>A branch.</summary>
    cnSection,
    /// <summary>A routine or a place.</summary>
    cnRow,
    /// <summary>One of several symbols of the same name.</summary>
    cnCandidate,
    /// <summary>A sentence, nothing to open.</summary>
    cnMessage);

  /// <summary>Whether the children of a node are known.</summary>
  TCallViewLoad = (
    /// <summary>It has none to ask for.</summary>
    clLeaf,
    /// <summary>They have not been asked for.</summary>
    clClosed,
    /// <summary>The question is under way.</summary>
    clLoading,
    /// <summary>They are here.</summary>
    clLoaded);

  /// <summary>One row of an answer.</summary>
  TCallViewRow = record
    /// <summary>Full name.</summary>
    Name: string;
    /// <summary>Its id in Db; 0 = no symbol.</summary>
    Id: Int64;
    /// <summary>The index that knows it.</summary>
    Db: string;
    /// <summary>The file a click opens; '' = unknown.</summary>
    FileName: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>call, address, read, write, event, test, or the kind of a use.</summary>
    How: string;
    /// <summary>False when the engine could not decide between several targets.</summary>
    Sure: Boolean;
    /// <summary>The interface member the call goes through; for events and tests the number of calls between.</summary>
    Via: string;
    /// <summary>The number of places.</summary>
    Sites: Integer;
    /// <summary>In a group: the projects that hold the caller; else ''.</summary>
    Projects: string;
  end;

  /// <summary>A node of the tree. Owns its children.</summary>
  TCallViewNode = class
  strict private
    FKind: TCallViewNodeKind;
    FSection: TCallViewSection;
    FParent: TCallViewNode;
    FRow: TCallViewRow;
    FText: string;
    FChildren: TObjectList<TCallViewNode>;
  private
    FLoad: TCallViewLoad;
    FTotal: Integer;
    procedure SetText(const pText: string);
    procedure SetRow(const pRow: TCallViewRow);
    function AddChild(pKind: TCallViewNodeKind): TCallViewNode;
    procedure AddMessage(const pText: string);
  public
    /// <summary>A node under pParent; the caller adds it to the owner's list.</summary>
    /// <param name="pKind">What it is.</param>
    /// <param name="pSection">Its branch.</param>
    /// <param name="pParent">nil for the first level.</param>
    constructor Create(pKind: TCallViewNodeKind; pSection: TCallViewSection; pParent: TCallViewNode);
    /// <summary>Frees the children.</summary>
    destructor Destroy; override;
    /// <summary>True when a click opens a file.</summary>
    function CanOpen: Boolean;
    /// <summary>The same routine stands above this one: the calls go in a circle.</summary>
    function IsRecursive: Boolean;
    /// <summary>What it is.</summary>
    property Kind: TCallViewNodeKind read FKind;
    /// <summary>Its branch.</summary>
    property Section: TCallViewSection read FSection;
    /// <summary>The node above; nil on the first level.</summary>
    property Parent: TCallViewNode read FParent;
    /// <summary>The routine or place.</summary>
    property Row: TCallViewRow read FRow;
    /// <summary>What the tree shows.</summary>
    property Text: string read FText;
    /// <summary>The nodes below.</summary>
    property Children: TObjectList<TCallViewNode> read FChildren;
    /// <summary>Whether they are known.</summary>
    property Load: TCallViewLoad read FLoad;
    /// <summary>How many the engine counted; Children can be fewer.</summary>
    property Total: Integer read FTotal;
  end;

  /// <summary>Raised when something on screen changes: a node = its text and children; nil = title and notice, and the whole tree when
  /// TreeVersion differs.</summary>
  TCallViewChange = reference to procedure(pNode: TCallViewNode);

  /// <summary>One callers view: follows a cursor, asks the engine, keeps the tree.</summary>
  TCallViewSession = class  // dl:ok high-response@3c6f, god-class@3c6f -- REVIEWED 2026-12-25 CALLVIEW28: one session object owns the place, the questions and the tree; splitting it would share its state
  strict private type
    TQuestionKind = (qkNone, qkPlace, qkName, qkSymbol);

    TQuestion = record
      Kind: TQuestionKind;
      FileName: string;
      Name: string;
      Db: string;
      Id: Int64;
      Line: Integer;
      Column: Integer;
    end;
  strict private
    FEngine: ICallViewEngine;
    FOnChange: TCallViewChange;
    FNodes: TObjectList<TCallViewNode>;
    FPinned: Boolean;
    FLast: TQuestion;
    FAsked: TQuestion;
    FWaiting: Boolean;
    FDueAt: UInt64;
    FSentAt: UInt64;
    FNow: UInt64;
    FTreeVersion: Integer;
    FViewId: Integer;
    FDetailId: Integer;
    FSerial: Integer;
    FLevels: TDictionary<Integer, TCallViewNode>;
    FSlow: Boolean;
    FFresh: Boolean;
    FEngineNote: string;
    FTitle: string;
    FMessage: string;
    FAgeNote: string;
    FPlaceNote: string;
    FReachNote: string;
    FSubject: TCallViewRow;
    FSubjectFile: string;
    FStamp: string;
    FGroup: string;
    FOpenedFile: string;
    FOpenedLine: Integer;
    procedure Changed(pNode: TCallViewNode);
    procedure Queue(const pQuestion: TQuestion; pRestMs: Cardinal);
    procedure SendView;
    procedure ShowAnswer(pAnswer: TJSONValue);
    procedure ShowSubject(pAnswer: TJSONValue);
    procedure ShowCandidates(pAnswer: TJSONValue);
    procedure ShowNothing(const pTitle, pMessage: string);
    procedure DropDetails;
    procedure AskDetails;
    procedure AskBorder;
    procedure AskUses;
    procedure AskReach;
    procedure AskLevel(pNode: TCallViewNode);
    procedure Resume;
    function SectionNode(pSection: TCallViewSection): TCallViewNode;
    function RowParams(const pRow: TCallViewRow): TJSONObject;
    function GetNotice: string;
    procedure SetPinned(pPinned: Boolean);
  public
    /// <summary>An empty view.</summary>
    /// <param name="pEngine">Answers the questions.</param>
    constructor Create(const pEngine: ICallViewEngine);
    /// <summary>Drops the open questions.</summary>
    destructor Destroy; override;
    /// <summary>The cursor is at a place; the host says so as often as it likes. Ignored while pinned, and for the place the view itself
    /// has opened, so that a click does not take the tree away.</summary>
    /// <param name="pFile">Full path; '' = no source is in front.</param>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pColumn">1-based column.</param>
    procedure MoveTo(const pFile: string; pLine, pColumn: Integer);
    /// <summary>Asks for a name the user typed; works while pinned.</summary>
    /// <param name="pFile">A file of the project.</param>
    /// <param name="pName">Bare or full name.</param>
    procedure ShowName(const pFile, pName: string);
    /// <summary>Shows a row or a candidate as the subject; works while pinned.</summary>
    /// <param name="pNode">A node with a symbol; another one is ignored.</param>
    procedure ShowNode(pNode: TCallViewNode);
    /// <summary>Asks for the children of a node when they are not known.</summary>
    /// <param name="pNode">Any node.</param>
    procedure Expand(pNode: TCallViewNode);
    /// <summary>Asks for the shown symbol again: the index was built again.</summary>
    procedure Refresh;
    /// <summary>The host has opened a node's place.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pLine">The line.</param>
    procedure NoteOpened(const pFile: string; pLine: Integer);
    /// <summary>Sends what is due. The host calls it about every 50 ms.</summary>
    /// <param name="pNow">Milliseconds that never go back (GetTickCount64).</param>
    procedure Tick(pNow: UInt64);
    /// <summary>True while the first answer for a place is under way.</summary>
    function IsLoading: Boolean;
    /// <summary>The view stays on its symbol. Unpinning asks for the last place of the cursor.</summary>
    property Pinned: Boolean read FPinned write SetPinned;
    /// <summary>The symbol, or what is to be said instead.</summary>
    property Title: string read FTitle;
    /// <summary>What the user must know about the answer: still looking, an old index, unsaved text. '' = nothing.</summary>
    property Notice: string read GetNotice;
    /// <summary>The symbol on screen; Name '' = none.</summary>
    property Subject: TCallViewRow read FSubject;
    /// <summary>The first level of the tree.</summary>
    property Nodes: TObjectList<TCallViewNode> read FNodes;
    /// <summary>Counts how often the first level was made anew; while it stays, the tree keeps what the user opened.</summary>
    property TreeVersion: Integer read FTreeVersion;
    /// <summary>Raised on every change.</summary>
    property OnChange: TCallViewChange read FOnChange write FOnChange;
  end;

implementation

uses
  System.StrUtils;

const
  VIEW_METHOD = 'draglint/callView';
  LEVEL_METHOD = 'draglint/callViewLevel';
  USES_METHOD = 'draglint/callViewUses';
  REACH_METHOD = 'draglint/callViewReach';
  GROUP_METHOD = 'draglint/callViewGroup';
  BORDER_METHOD = 'draglint/callViewBorder';
  BORDER_SECTIONS = [csSentBy, csHandledBy];
  { names in the answer: False = csSentBy }
  BORDER_KEYS: array[Boolean] of string = ('sentBy', 'handledBy');
  { a branch whose rows have callers or callees of their own }
  TREE_SECTIONS = [csCallers, csGroup, csCallees];
  CALLER_SECTIONS = [csCallers, csGroup];
  RETRY_MS = 500;
  SECTION_TITLES: array[TCallViewSection] of string = ('Callers', 'Callers in all projects of the group', 'Sent by', 'Handled by', 'Calls', 'Used at', 'Form events that reach it', 'Tests that reach it');
  EMPTY_TITLES: array[TCallViewSection] of string = ('Callers: none found in this index', 'Callers in all projects of the group: none found',
    'Sent by: nobody in the group sends it', 'Handled by: no handler in the group', 'Calls: nothing',
    'Used at: nowhere in this index', 'Form events that reach it: none found', 'Tests that reach it: none found');
  GAP = '   ';
  HOW_ADDRESS = 'address';
  HOW_NAMES: array[0..4] of string = ('call', HOW_ADDRESS, 'read', 'write', 'event');
  HOW_TEXTS: array[0..4] of string = ('', 'takes its address', 'reads it', 'writes it', 'form event');

function Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= Format('%d %s', [pCount, if pCount = 1 then pOne else pMany]);
end;

function FileNameOf(const pPath: string): string;
begin
  Result:= pPath.Substring(pPath.LastDelimiter('\/') + 1);
end;

function PlaceText(const pRow: TCallViewRow): string;
begin
  Result:= if pRow.FileName = '' then 'not in an open index' else Format('%s:%d', [FileNameOf(pRow.FileName), pRow.Line]);
end;

function HowText(const pRow: TCallViewRow; pSection: TCallViewSection): string;
begin
  if pSection in [csEvents, csTests] then
  begin
    var Hops:= StrToIntDef(pRow.Via, 0);
    Exit(if Hops = 0 then 'directly' else Counted(Hops, 'call away', 'calls away'));
  end;
  if (pRow.How = HOW_ADDRESS) and (pSection not in CALLER_SECTIONS) then
    Exit('only its address is taken');
  var At: Integer:= IndexStr(pRow.How, HOW_NAMES);
  Result:= if At < 0 then pRow.How else HOW_TEXTS[At];
end;

{ What a row says in the tree: name, what is particular about it, and the place. }

function CallViewRowText(const pRow: TCallViewRow; pSection: TCallViewSection): string;
begin
  if pSection = csUses then
    Exit(PlaceText(pRow) + GAP + pRow.How);
  var How: string:= HowText(pRow, pSection);
  var Parts: TArray<string>:= if How = '' then nil else [How];
  if pRow.Sites > 1 then
    Parts:= Parts + [Counted(pRow.Sites, 'place', 'places')];
  if (pRow.Via <> '') and (pSection not in [csEvents, csTests]) then
    Parts:= Parts + ['through ' + pRow.Via];
  if not pRow.Sure then
    Parts:= Parts + ['possible, one of several targets'];
  if pRow.Projects <> '' then
    Parts:= Parts + ['in ' + pRow.Projects];
  var Details: string:= string.Join(', ', Parts);
  Result:= pRow.Name + (if Details = '' then '' else ' (' + Details + ')') + GAP + PlaceText(pRow);
end;

function ReadRow(pObject: TJSONValue): TCallViewRow;
begin
  Result.Name:= pObject.GetValue<string>('name', '');
  Result.Id:= pObject.GetValue<Int64>('id', 0);
  Result.Db:= pObject.GetValue<string>('db', '');
  Result.FileName:= pObject.GetValue<string>('file', '');
  Result.Line:= pObject.GetValue<Integer>('line', 0);
  Result.How:= pObject.GetValue<string>('how', '');
  Result.Sure:= pObject.GetValue<Boolean>('sure', True);
  Result.Via:= pObject.GetValue<string>('via', '');
  Result.Sites:= pObject.GetValue<Integer>('sites', 1);
  Result.Projects:= '';
  var Indexes:= pObject.FindValue('indexes');
  if Indexes is TJSONArray then
    for var Item in TJSONArray(Indexes) do
      Result.Projects:= Result.Projects + (if Result.Projects = '' then '' else ', ') + Item.Value;
end;

function SameSymbol(const pLeft, pRight: TCallViewRow): Boolean;
begin
  Result:= (pLeft.Id = pRight.Id) and SameText(pLeft.Db, pRight.Db) and SameText(pLeft.Name, pRight.Name);
end;

{ TCallViewNode }

constructor TCallViewNode.Create(pKind: TCallViewNodeKind; pSection: TCallViewSection; pParent: TCallViewNode);
begin
  inherited Create;
  FKind:= pKind;
  FSection:= pSection;
  FParent:= pParent;
  FChildren:= TObjectList<TCallViewNode>.Create(True);
end;

destructor TCallViewNode.Destroy;
begin
  FChildren.Free;
  inherited;
end;

procedure TCallViewNode.SetText(const pText: string);
begin
  FText:= pText;
end;

procedure TCallViewNode.SetRow(const pRow: TCallViewRow);
begin
  FRow:= pRow;
  FText:= CallViewRowText(pRow, FSection);
end;

function TCallViewNode.AddChild(pKind: TCallViewNodeKind): TCallViewNode;
begin
  Result:= TCallViewNode.Create(pKind, FSection, Self);
  FChildren.Add(Result);
end;

procedure TCallViewNode.AddMessage(const pText: string);
begin
  AddChild(cnMessage).SetText(pText);
end;

function TCallViewNode.CanOpen: Boolean;
begin
  Result:= (FKind = cnRow) and (FRow.FileName <> '');
end;

function TCallViewNode.IsRecursive: Boolean;
begin
  var Above:= FParent;
  while Assigned(Above) do
  begin
    if (Above.Kind = cnRow) and SameSymbol(Above.Row, FRow) then
      Exit(True);
    Above:= Above.Parent;
  end;
  Result:= False;
end;

{ A row of "Sent by" / "Handled by": a place, or a constant with its places below. }
procedure AddBorderRow(pNode: TCallViewNode; pItem: TJSONValue);
begin
  var Row:= ReadRow(pItem);
  var Child:= pNode.AddChild(cnRow);
  var Places:= pItem.FindValue('rows');
  if Places is not TJSONArray then
  begin
    Child.SetRow(Row);
    Exit;
  end;
  Child.FTotal:= pItem.GetValue<Integer>('total', 0);
  Row.How:= pItem.GetValue<string>('none', '');
  Row.Sites:= Child.FTotal;
  Child.SetRow(Row);
  for var Place in TJSONArray(Places) do
    AddBorderRow(Child, Place);
  if Child.FTotal > Child.Children.Count then
    Child.AddMessage(Format('%d more are not shown; put the cursor on %s to see them', [Child.FTotal - Child.Children.Count, Row.Name]));
  var Remark:= pItem.GetValue<string>('remark', '');
  if Remark <> '' then
    Child.AddMessage(Remark);
end;

{ Puts the rows of a list under a node. }
procedure FillNode(pNode: TCallViewNode; pList: TJSONValue; const pSubject: TCallViewRow);
begin
  pNode.Children.Clear;
  pNode.FLoad:= clLoaded;
  pNode.FTotal:= pList.GetValue<Integer>('total', 0);
  var Rows:= pList.FindValue('rows');
  if Rows is TJSONArray then
  begin
    for var Item in TJSONArray(Rows) do
    begin
      if pNode.Section in BORDER_SECTIONS then
      begin
        AddBorderRow(pNode, Item);
        Continue;
      end;
      var Child:= pNode.AddChild(cnRow);
      Child.SetRow(ReadRow(Item));
      if (pNode.Section in TREE_SECTIONS) and (Child.Row.Id > 0) then
      begin
        if Child.IsRecursive or SameSymbol(Child.Row, pSubject) then
          Child.SetText(Child.Text + GAP + '(calls itself in a circle)')
        else
          Child.FLoad:= clClosed;
      end;
    end;
  end;
  if pNode.FTotal > pNode.Children.Count then
    pNode.AddMessage(Format('%d more are not shown', [pNode.FTotal - pNode.Children.Count]));
  var Unbound:= pList.GetValue<Integer>('unbound', 0);
  if Unbound > 0 then
    pNode.AddMessage(if pNode.Section in CALLER_SECTIONS then Counted(Unbound, 'call of this name', 'calls of this name') + ' could not be tied to a routine'
      else Counted(Unbound, 'call', 'calls') + ' could not be tied to a routine');
  var Notes:= pList.FindValue('notes');
  if Notes is TJSONArray then
    for var Note in TJSONArray(Notes) do
      pNode.AddMessage('Incomplete: ' + Note.Value);
  var Remark:= pList.GetValue<string>('remark', '');
  if Remark <> '' then
    pNode.AddMessage(Remark);
  if pNode.Kind <> cnSection then
  begin
    if pNode.Children.Count = 0 then
      pNode.AddMessage(EMPTY_TITLES[pNode.Section]);
    Exit;
  end;
  pNode.SetText(if pNode.FTotal = 0 then EMPTY_TITLES[pNode.Section] else Format('%s (%d)', [SECTION_TITLES[pNode.Section], pNode.FTotal]));
end;

{ TCallViewSession }

constructor TCallViewSession.Create(const pEngine: ICallViewEngine);
begin
  inherited Create;
  FEngine:= pEngine;
  FNodes:= TObjectList<TCallViewNode>.Create(True);
  FLevels:= TDictionary<Integer, TCallViewNode>.Create;
  FTitle:= 'Put the cursor on a routine';
end;

destructor TCallViewSession.Destroy;
begin
  FOnChange:= nil;
  if FViewId > 0 then
    FEngine.Cancel(FViewId);
  DropDetails;
  FLevels.Free;
  FNodes.Free;
  inherited;
end;

procedure TCallViewSession.Changed(pNode: TCallViewNode);
begin
  if Assigned(FOnChange) then
    FOnChange(pNode);
end;

function TCallViewSession.IsLoading: Boolean;
begin
  Result:= (FViewId > 0) or (FWaiting and (FNow >= FDueAt));
end;

function TCallViewSession.GetNotice: string;
begin
  if FEngineNote <> '' then
    Exit(FEngineNote);
  if FSlow then
    Exit('Looking up ' + (if FAsked.Kind = qkPlace then Format('%s:%d', [FileNameOf(FAsked.FileName), FAsked.Line]) else FAsked.Name) + ' ...');
  Result:= FMessage;
  for var Part in [FAgeNote, FPlaceNote, FReachNote] do
  begin
    if Part <> '' then
      Result:= Result + (if Result = '' then '' else ' ') + Part;
  end;
end;

procedure TCallViewSession.Queue(const pQuestion: TQuestion; pRestMs: Cardinal);
begin
  FAsked:= pQuestion;
  FWaiting:= True;
  FDueAt:= FNow + pRestMs;
end;

procedure TCallViewSession.MoveTo(const pFile: string; pLine, pColumn: Integer);
begin
  if (pFile = '') or ((FLast.Kind = qkPlace) and (FLast.Line = pLine) and (FLast.Column = pColumn) and SameText(FLast.FileName, pFile)) then
    Exit;
  FLast:= Default(TQuestion);
  FLast.Kind:= qkPlace;
  FLast.FileName:= pFile;
  FLast.Line:= pLine;
  FLast.Column:= pColumn;
  if FPinned then
    Exit;
  if SameText(pFile, FOpenedFile) and (pLine = FOpenedLine) then
    Exit;
  FOpenedFile:= '';
  FFresh:= False;
  Queue(FLast, CALL_VIEW_REST_MS);
end;

procedure TCallViewSession.NoteOpened(const pFile: string; pLine: Integer);
begin
  FOpenedFile:= pFile;
  FOpenedLine:= pLine;
end;

procedure TCallViewSession.ShowName(const pFile, pName: string);
begin
  if pName.Trim = '' then
    Exit;
  var Question:= Default(TQuestion);
  Question.Kind:= qkName;
  Question.FileName:= pFile;
  Question.Name:= pName.Trim;
  Queue(Question, 0);
end;

procedure TCallViewSession.ShowNode(pNode: TCallViewNode);
begin
  if (not Assigned(pNode)) or (pNode.Kind not in [cnRow, cnCandidate]) or (pNode.Row.Id <= 0) then
    Exit;
  var Question:= Default(TQuestion);
  Question.Kind:= qkSymbol;
  Question.FileName:= FSubjectFile;
  Question.Name:= pNode.Row.Name;
  Question.Db:= pNode.Row.Db;
  Question.Id:= pNode.Row.Id;
  Queue(Question, 0);
end;

procedure TCallViewSession.Refresh;
begin
  FFresh:= True;
  if FSubject.Name = '' then
  begin
    if FAsked.Kind <> qkNone then
      Queue(FAsked, 0);
    Exit;
  end;
  var Question:= Default(TQuestion);
  Question.Kind:= qkSymbol;
  Question.FileName:= FSubjectFile;
  Question.Name:= FSubject.Name;
  Question.Db:= FSubject.Db;
  Question.Id:= FSubject.Id;
  Queue(Question, 0);
end;

procedure TCallViewSession.SetPinned(pPinned: Boolean);
begin
  if FPinned = pPinned then
    Exit;
  FPinned:= pPinned;
  if pPinned and (FAsked.Kind = qkPlace) then
  begin
    FWaiting:= False; { the symbol on screen is the one to stay on }
    if FViewId > 0 then
      FEngine.Cancel(FViewId);
    FViewId:= 0;
    FSlow:= False;
  end
  else if not pPinned and (FLast.Kind = qkPlace) then
  begin
    FOpenedFile:= '';
    Queue(FLast, 0);
  end;
  Changed(nil);
end;

procedure TCallViewSession.Tick(pNow: UInt64);
begin
  FNow:= pNow;
  var IsAsking:= (FViewId > 0) or (FDetailId > 0) or (FLevels.Count > 0);
  if IsAsking and FEngine.Ready and (FEngine.Serial <> FSerial) then
    Resume;
  if FWaiting and (pNow >= FDueAt) then
  begin
    if FEngine.Ready then
    begin
      SendView
    end
    else
    begin
      FDueAt:= pNow + RETRY_MS;
      if FEngineNote <> FEngine.WhyNot then
      begin
        FEngineNote:= FEngine.WhyNot;
        Changed(nil);
      end;
    end;
  end;
  if (FViewId > 0) and not FSlow and (pNow - FSentAt >= CALL_VIEW_SLOW_MS) then
  begin
    FSlow:= True;
    Changed(nil);
  end;
end;

{ The engine was restarted: what it was asked before is asked again. }
procedure TCallViewSession.Resume;
begin
  if FViewId > 0 then
  begin
    FViewId:= 0;
    Queue(FAsked, 0);
  end;
  var Open:= FLevels.Values.ToArray;
  var Detail:= FDetailId > 0;
  FLevels.Clear;
  FDetailId:= 0;
  FSerial:= FEngine.Serial;
  for var Node in Open do
    AskLevel(Node);
  if Detail then
    AskDetails;
end;

function TCallViewSession.RowParams(const pRow: TCallViewRow): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', FSubjectFile);
  Result.AddPair('db', pRow.Db);
  Result.AddPair('id', TJSONNumber.Create(pRow.Id));
  Result.AddPair('name', pRow.Name);
end;

procedure TCallViewSession.SendView;
begin
  FWaiting:= False;
  FEngineNote:= '';
  if FViewId > 0 then
    FEngine.Cancel(FViewId);
  var Params:= TJSONObject.Create;
  try
    Params.AddPair('file', FAsked.FileName);
    case FAsked.Kind of
      qkPlace:
        begin
          Params.AddPair('line', TJSONNumber.Create(FAsked.Line - 1));
          Params.AddPair('character', TJSONNumber.Create(FAsked.Column - 1));
        end;
      qkSymbol:
        begin
          Params.AddPair('db', FAsked.Db);
          Params.AddPair('id', TJSONNumber.Create(FAsked.Id));
          Params.AddPair('name', FAsked.Name);
        end;
    else
      Params.AddPair('name', FAsked.Name);
    end;
    FSerial:= FEngine.Serial;
    FSentAt:= FNow;
    FViewId:= FEngine.Send(VIEW_METHOD, Params, procedure(pAnswer: TJSONValue)
      begin
        ShowAnswer(pAnswer);
      end);
  finally
    Params.Free;
  end;
  if FViewId = 0 then
    Queue(FAsked, RETRY_MS);
end;

procedure TCallViewSession.DropDetails;
begin
  if FDetailId > 0 then
    FEngine.Cancel(FDetailId);
  FDetailId:= 0;
  for var Id in FLevels.Keys do
    FEngine.Cancel(Id);
  FLevels.Clear;
end;

procedure TCallViewSession.ShowNothing(const pTitle, pMessage: string);
begin
  DropDetails;
  Inc(FTreeVersion);
  FNodes.Clear;
  FSubject:= Default(TCallViewRow);
  FReachNote:= '';
  FTitle:= pTitle;
  FMessage:= pMessage;
end;

procedure TCallViewSession.ShowAnswer(pAnswer: TJSONValue);
begin
  FViewId:= 0;
  FSlow:= False;
  FPlaceNote:= '';
  FAgeNote:= '';
  if not Assigned(pAnswer) then
  begin
    ShowNothing('No answer', 'The engine did not understand the question: it is older than this view.');
    Changed(nil);
    Exit;
  end;
  var State:= pAnswer.GetValue<string>('state', '');
  if pAnswer.GetValue<Boolean>('unsaved', False) then
    FPlaceNote:= 'The editor holds text that is not saved: the index does not know it.'
  else if pAnswer.GetValue<Boolean>('fileChanged', False) then
    FPlaceNote:= 'This file changed after the index was built: rows and lines can be old.';
  if pAnswer.GetValue<Boolean>('olderIndex', False) then
    FAgeNote:= 'An older drag-lint built this index: callers and form events can be missing. Index the project again.';
  if State = 'found' then
    ShowSubject(pAnswer)
  else if State = 'ambiguous' then
    ShowCandidates(pAnswer)
  else if State = 'none' then
    ShowNothing(if FAsked.Kind = qkPlace then 'No symbol here' else FAsked.Name + ' is not in this index', '')
  else
    ShowNothing(FileNameOf(FAsked.FileName) + ' is not indexed', if State = 'no-index'
      then 'No index covers this file, so its callers are not known. Index the project first.'
      else 'The index of the project does not hold this file, so its callers are not known: it is no unit of the project, or it is newer than the index.');
  FFresh:= False;
  Changed(nil);
end;

procedure TCallViewSession.ShowCandidates(pAnswer: TJSONValue);
begin
  var Total:= pAnswer.GetValue<Integer>('candidateTotal', 0);
  ShowNothing(Format('%s: %d symbols have this name', [pAnswer.GetValue<string>('word', ''), Total]), 'The place does not say which one. Pick one.');
  FSubjectFile:= FAsked.FileName;
  for var Item in pAnswer.GetValue<TJSONArray>('candidates') do
  begin
    var Node:= TCallViewNode.Create(cnCandidate, csCallers, nil);
    FNodes.Add(Node);
    Node.SetRow(ReadRow(Item));
  end;
  if Total > FNodes.Count then
  begin
    var More:= TCallViewNode.Create(cnMessage, csCallers, nil);
    More.SetText(Format('%d more are not shown', [Total - FNodes.Count]));
    FNodes.Add(More);
  end;
end;

procedure TCallViewSession.ShowSubject(pAnswer: TJSONValue);
begin
  var Json:= pAnswer.FindValue('subject');
  var Subject:= ReadRow(Json);
  var Stamp:= pAnswer.GetValue<string>('stamp', '');
  if not FFresh and (FSubject.Name <> '') and SameSymbol(Subject, FSubject) and (Stamp = FStamp) then
  begin
    Exit; { the cursor moved inside the same routine: the tree stays as the user opened it }
  end;
  FStamp:= Stamp;
  FGroup:= pAnswer.GetValue<string>('group', '');
  ShowNothing(Subject.Name + Json.GetValue<string>('signature', '') + GAP + Json.GetValue<string>('kind', '') + ', ' + PlaceText(Subject), '');
  FSubject:= Subject;
  FSubjectFile:= FAsked.FileName;
  for var Section:= Low(TCallViewSection) to High(TCallViewSection) do
  begin
    var List:= if Section = csCallers then pAnswer.FindValue('callers') else pAnswer.FindValue('callees');
    if (Section in [csCallers, csCallees]) and (not Assigned(List)) then
    begin
      Continue; { a type has no callers, a variable calls nothing }
    end;
    if (Section = csGroup) and ((FGroup = '') or not Assigned(pAnswer.FindValue('callers'))) then
      Continue;
    if (Section in BORDER_SECTIONS) and not pAnswer.GetValue<Boolean>('border.' + BORDER_KEYS[Section = csHandledBy], False) then
      Continue;
    var Node:= TCallViewNode.Create(cnSection, Section, nil);
    FNodes.Add(Node);
    if Section in [csCallers, csCallees] then
    begin
      FillNode(Node, List, FSubject)
    end
    else if Section = csGroup then
    begin
      { reads every index of the group: asked when the user opens it }
      Node.FLoad:= clClosed;
      Node.SetText(Format('%s %s ...', [SECTION_TITLES[Section], FGroup]));
    end
    else
    begin
      Node.FLoad:= clLoading;
      Node.SetText(SECTION_TITLES[Section] + (if Section in BORDER_SECTIONS then ': looking in the projects of ' + FGroup else '') + ' ...');
    end;
  end;
  AskDetails;
end;

function TCallViewSession.SectionNode(pSection: TCallViewSection): TCallViewNode;
begin
  for var Node in FNodes do
  begin
    if (Node.Kind = cnSection) and (Node.Section = pSection) then
      Exit(Node);
  end;
  Result:= nil;
end;

procedure FillSection(pNode: TCallViewNode; pAnswer, pList: TJSONValue; const pSubject: TCallViewRow);
begin
  if not Assigned(pNode) then
    Exit;
  if Assigned(pAnswer) and Assigned(pList) then
  begin
    FillNode(pNode, pList, pSubject);
    Exit;
  end;
  pNode.Children.Clear;
  pNode.FLoad:= clLoaded;
  pNode.SetText(SECTION_TITLES[pNode.Section] + ': no answer');
end;

{ The parts that come after the first answer, one at a time: the border, the uses, then events and tests. }
procedure TCallViewSession.AskDetails;
begin
  for var Section in BORDER_SECTIONS do
  begin
    var Node:= SectionNode(Section);
    if Assigned(Node) and (Node.Load = clLoading) then
    begin
      AskBorder;
      Exit;
    end;
  end;
  AskUses;
end;

procedure TCallViewSession.AskBorder;
begin
  var Params:= RowParams(FSubject);
  try
    Params.AddPair('group', FGroup);
    FDetailId:= FEngine.Send(BORDER_METHOD, Params, procedure(pAnswer: TJSONValue)
      begin
        FDetailId:= 0;
        for var Section in BORDER_SECTIONS do
        begin
          var Node:= SectionNode(Section);
          if not Assigned(Node) then
            Continue;
          FillSection(Node, pAnswer, if not Assigned(pAnswer) then nil else pAnswer.FindValue(BORDER_KEYS[Section = csHandledBy]), FSubject);
          Changed(Node);
        end;
        AskUses;
      end);
  finally
    Params.Free;
  end;
end;

procedure TCallViewSession.AskUses;
begin
  var Params:= RowParams(FSubject);
  try
    FDetailId:= FEngine.Send(USES_METHOD, Params, procedure(pAnswer: TJSONValue)
      begin
        FDetailId:= 0;
        FillSection(SectionNode(csUses), pAnswer, pAnswer, FSubject);
        Changed(SectionNode(csUses));
        AskReach;
      end);
  finally
    Params.Free;
  end;
end;

procedure TCallViewSession.AskReach;
begin
  var Params:= RowParams(FSubject);
  try
    FDetailId:= FEngine.Send(REACH_METHOD, Params, procedure(pAnswer: TJSONValue)
      begin
        FDetailId:= 0;
        for var Section in [csEvents, csTests] do
          FillSection(SectionNode(Section), pAnswer, if not Assigned(pAnswer) then nil else pAnswer.FindValue(if Section = csEvents then 'events'
            else 'tests'), FSubject);
        FReachNote:= '';
        if Assigned(pAnswer) then
        begin
          if not pAnswer.GetValue<Boolean>('testsKnown', True) then
            SectionNode(csTests).SetText('Tests that reach it: this index holds no tests');
          if not pAnswer.GetValue<Boolean>('complete', True) then
            FReachNote:= 'So many routines lead here that the search for events and tests was cut short.';
          var Old:= pAnswer.GetValue<Integer>('filesChanged', 0);
          if Old > 0 then
            FReachNote:= FReachNote + (if FReachNote = '' then '' else ' ') + Counted(Old, 'file', 'files') + ' changed after the index was built.';
        end;
        for var Section in [csEvents, csTests] do
          Changed(SectionNode(Section));
        Changed(nil);
      end);
  finally
    Params.Free;
  end;
end;

procedure TCallViewSession.Expand(pNode: TCallViewNode);
begin
  if Assigned(pNode) and (pNode.Load = clClosed) then
  begin
    pNode.FLoad:= clLoading;
    AskLevel(pNode);
  end;
end;

procedure TCallViewSession.AskLevel(pNode: TCallViewNode);
begin
  var Id:= 0;
  var Params:= RowParams(if pNode.Kind = cnSection then FSubject else pNode.Row);
  try
    if pNode.Section = csGroup then
      Params.AddPair('group', FGroup)
    else
      Params.AddPair('direction', if pNode.Section = csCallees then 'callees' else 'callers');
    Id:= if not FEngine.Ready then 0 else FEngine.Send(if pNode.Section = csGroup then GROUP_METHOD else LEVEL_METHOD, Params, procedure(pAnswer: TJSONValue)
      begin
        FLevels.Remove(Id);
        if Assigned(pAnswer) and not pAnswer.GetValue<Boolean>('gone', False) then
        begin
          FillNode(pNode, pAnswer, FSubject)
        end
        else
        begin
          pNode.FLoad:= clLoaded;
          pNode.AddMessage(if not Assigned(pAnswer) then 'no answer' else 'The index was built again and does not know this row any more. Refresh the view.');
        end;
        Changed(pNode);
      end);
  finally
    Params.Free;
  end;
  if Id > 0 then
  begin
    FSerial:= FEngine.Serial;
    FLevels.Add(Id, pNode);
  end
  else
  begin
    pNode.FLoad:= clClosed; { the next click tries again }
  end;
end;

end.
