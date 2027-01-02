unit DRagLint.Query.Flow.LifeCycle;

{ 2.8 -- the project code a library call runs: the events of a form and its destructor, Execute, Synchronize and
  OnTerminate of a thread, the events of a dataset and of its data source, the handler of a button or an action.

  The order of the events is the one of the VCL sources. Only what the project declares gives a link: a form without
  handlers gives none. A call on an object that is only known at run time gives a line of its own. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.Events
  ;

type
  /// <summary>Adds a link to a routine and, when wanted, candidates for its overrides.</summary>
  TFlowTarget = reference to procedure(const ABase: TFlowLink; ATargetId: Int64; AWithOverrides: Boolean);

  /// <summary>Where a routine runs that is handed to Synchronize, Queue or a new thread.</summary>
  /// <remarks>fhElsewhere: the call is none of these.</remarks>
  TFlowHandover = (fhElsewhere, fhWait, fhLater, fhThread);

  /// <summary>Finds what calls of the library run in the project.</summary>
  /// <remarks>Not thread-safe. Reads the index and the sources, never writes them.</remarks>
  TFlowLifeCycle = class
  private type    // the tables below use them
    { What kind of object a call is made on. }
    TRole = (rlOther, rlForm, rlThread, rlDataSet);
    TReceiver = record
      Node: TTSNode;           // null = Self
      Role: TRole;
      ClassId: Int64;          // 0 = a class of the library
      IsExact: Boolean;        // created here: no descendant
      IsKnown: Boolean;
      Shown: string;
    end;
    TEffect = record
      Cause: string;
      Name: string;            // an event, or a virtual method the project can override
      Condition: string;       // '' = always
    end;
    TAction = record
      Name: string;
      Role: TRole;
      Cause: string;
    end;
    { Whether a row of a dataset is being edited, as far as the routine shows. }
    TRowState = (rsUnknown, rsBrowse, rsEdit);
    { An action on a dataset: where it stands and the state after it. }
    TRowAction = record
      State: TRowState;
      Place: TTSNode;
    end;
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FEvents: TFlowEvents;
    function IsLibrary(AClassId: Int64): Boolean;
    function RoleOf(const AType: TFlowType): TRole;
    function FindOwn(AClassId: Int64; const AName: string; out AMember: TFlowMember): Boolean;
    function CreatedClass(ARoutine: TPathRoutine; const AValue: TTSNode): TFlowType;
    function ReceiverAt(ARoutine: TPathRoutine; const ANode: TTSNode): TReceiver;
    function BareReceiver(ARoutine: TPathRoutine; const ANode: TTSNode; ARole: TRole): TReceiver;
    procedure Apply(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AAction: TAction; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    procedure AddEffect(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AEffect: TEffect; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    procedure AddUnknown(const AReceiver: TReceiver; const ACause: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    procedure AddCreate(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TTSNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    procedure AddStart(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AHolder: TTSNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    procedure AddSize(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AName: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
    procedure AddPending(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AName: string; AState: TRowState; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    procedure AddHandler(ARoutine: TPathRoutine; const AComponent: TTSNode; const AEvent: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>);
  public
    /// <summary>Creates the finder.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    /// <param name="AEvents">The event handlers of the project; must outlive this object.</param>
    constructor Create(AScope: TFlowScope; AEvents: TFlowEvents);
    /// <summary>Whether a routine belongs to the project and not to a library class whose source is in the index.</summary>
    /// <param name="ATargetId">Symbol id; 0 = none.</param>
    /// <returns>False for 0.</returns>
    function IsOwnMethod(ATargetId: Int64): Boolean;
    /// <summary>Adds what one call runs beside its own target.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ACall">The call.</param>
    /// <param name="ANode">Its place in the parse tree.</param>
    /// <param name="ABase">A link with Line, Col and Condition filled.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <param name="ATarget">Adds a link to a routine of the project.</param>
    procedure AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    /// <summary>Adds what the assignments of a routine run: Visible, Active, Suspended, ModalResult.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ABase">Fills place and condition of a link.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <param name="ATarget">Adds a link to a routine of the project.</param>
    procedure AddAssignments(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    /// <summary>Adds the Post and Cancel a dataset does by itself: moving away from a row that is being edited saves it.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ABase">Fills place and condition of a link.</param>
    /// <param name="ALinks">Receives the links: medium when the routine edits the row before, else low and only for the first move.</param>
    /// <param name="ATarget">Adds a link to a routine of the project.</param>
    procedure AddImplicitPosts(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    /// <summary>Finds the dataset an expression or a bare name means.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="AReceiver">The expression; null for a bare name, then the `with` statements around APlace count.</param>
    /// <param name="APlace">Where it stands.</param>
    /// <param name="ADataSet">The expression that names the dataset.</param>
    /// <returns>False when it is no dataset.</returns>
    function DataSetAt(ARoutine: TPathRoutine; const AReceiver, APlace: TTSNode; out ADataSet: TTSNode): Boolean;
    /// <summary>Tells where the argument of a call runs.</summary>
    /// <param name="ARoutine">The routine the call stands in.</param>
    /// <param name="ACall">The call node.</param>
    /// <returns>fhElsewhere for a call that hands nothing to another thread.</returns>
    function Handover(ARoutine: TPathRoutine; const ACall: TTSNode): TFlowHandover;
    /// <summary>The nearest hand-over around a place in an anonymous method.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ANode">The place.</param>
    /// <returns>fhElsewhere when the anonymous method is used in another way.</returns>
    function HandoverAround(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowHandover;
    /// <summary>Writes a hand-over into a link: when it runs, and a remark.</summary>
    /// <param name="AHandover">Not fhElsewhere.</param>
    /// <param name="ALink">The link to change.</param>
    class procedure Mark(AHandover: TFlowHandover; var ALink: TFlowLink); static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  , DRagLint.V270.LiveCode
  ;

const
  WORD_INHERITED = 'inherited';
  WORD_CREATE = 'Create';
  CREATE_FORM = 'CreateForm';
  FREE_AND_NIL = 'FreeAndNil';
  M_EXECUTE = 'Execute';
  E_TERMINATE = 'OnTerminate';
  EVENT_PREFIX = 'On';
  P_VISIBLE = 'Visible';
  P_ACTIVE = 'Active';
  P_SUSPENDED = 'Suspended';
  P_MODAL_RESULT = 'ModalResult';
  STATE_PROPS: array[0..3] of string = (P_VISIBLE, P_ACTIVE, P_SUSPENDED, P_MODAL_RESULT);
  SIZE_PROPS: array[0..5] of string = ('Width', 'Height', 'ClientWidth', 'ClientHeight', 'Align', 'BoundsRect');
  M_SET_BOUNDS = 'SetBounds';
  E_RESIZE = 'OnResize';
  E_POST = 'Post';
  E_CANCEL = 'Cancel';
  { they leave the row; Data.DB, CheckBrowseMode }
  LEAVING_CALLS: array[0..11] of string = ('First', 'Last', 'Next', 'Prior', 'MoveBy', 'Locate', 'FindKey', 'GotoKey', 'GotoBookmark', 'Refresh',
    'AppendRecord', 'InsertRecord');
  INSERT_CALLS: array[0..1] of string = ('Append', 'Insert');
  SETTLED_CALLS: array[0..3] of string = (E_POST, E_CANCEL, 'Open', 'Delete');
  M_EDIT = 'Edit';
  M_CLOSE = 'Close';
  STATE_BROWSE = 'dsBrowse';
  NEGATIONS: array[0..1] of string = ('<>', 'not ');
  N_IF_ELSE = 'ifElse';
  N_CASE = 'case';
  N_CASE_ARM = 'caseCase';
  NO_RESULT: array[0..1] of string = ('mrNone', '0');

  THREAD_END = 'Thread';
  FORM_ENDS: array[0..2] of string = ('Form', 'Frame', 'DataModule');
  DATA_ENDS: array[0..3] of string = ('DataSet', 'Query', 'Table', 'StoredProc');
  { a variable of one of these can hold any form or thread of the project }
  BASE_TYPES: array[0..5] of string = ('TForm', 'TCustomForm', 'TDataModule', 'TThread', 'TFrame', 'TCustomFrame');
  { classes of the library: an index can hold their sources too }
  LIBRARY_CLASSES: array[0..13] of string = ('TObject', 'TPersistent', 'TComponent', 'TControl', 'TWinControl', 'TScrollingWinControl', 'TCustomForm',
    'TForm', 'TDataModule', 'TThread', 'TDataSet', 'TCustomFrame', 'TFrame', 'TExternalThread');
  SOURCE_EVENTS: array[0..1] of string = ('OnDataChange', 'OnStateChange');

  HAND_WAIT = 'Synchronize';
  HAND_LATER: array[0..1] of string = ('Queue', 'ForceQueue');
  HAND_THREAD = 'CreateAnonymousThread';

  C_CREATE = 'create';
  C_SHOW = 'show';
  C_MODAL = 'modal';
  C_HIDE = 'hide';
  C_CLOSE = 'close';
  C_RESULT = 'result';
  C_FREE = 'free';
  C_RELEASE = 'release';
  C_START = 'start';
  C_OPEN = 'open';
  C_SHUT = 'shut';
  C_MOVE = 'move';
  C_FIND = 'find';
  C_EDIT = 'edit';
  C_INSERT = 'insert';
  C_POST = 'post';
  C_CANCEL = 'cancel';
  C_DELETE = 'delete';
  C_REFRESH = 'refresh';
  C_EXEC = 'exec';

  WHEN_HIDDEN = 'when it was hidden';
  WHEN_VISIBLE = 'when it was visible';
  WHEN_ACTIVE = 'when it becomes the active form';
  WHEN_ENDS = 'when it is closed';
  WHEN_MODAL = 'when it is shown modally';
  WHEN_ROWS = 'when it has rows';
  WHEN_SIZE = 'when its size changes';
  WHEN_CHANGED = 'when the row was changed';
  WHEN_UNCHANGED = 'when nothing was changed';
  WHEN_EDITING = 'a guess: only when a row is still being edited';
  WHEN_FOUND = 'when the row is found';

  NOTE_IS = 'when %s';
  NOTE_UNLESS = 'unless %s';
  NOTE_FORM = 'the form is only known at run time: %s';
  NOTE_THREAD = 'the thread is only known at run time: %s';
  NOTE_DATA = 'the dataset is only known at run time: %s';
  NOTE_POSTED = 'after the current messages';
  NOTE_OWN_THREAD = 'on its own thread';
  NOTE_WAIT = 'waits for the main thread';
  NOTE_LATER = 'later, on the main thread';
  NOTE_ENDS = 'when the thread ends, on the main thread';
  VIA = '%s / %s';

  ACTIONS: array[0..37] of TFlowLifeCycle.TAction = (
    (Name: 'Show'; Role: rlForm; Cause: C_SHOW), (Name: 'ShowModal'; Role: rlForm; Cause: C_MODAL),
    (Name: 'Hide'; Role: rlForm; Cause: C_HIDE), (Name: 'Close'; Role: rlForm; Cause: C_CLOSE),
    (Name: 'Release'; Role: rlForm; Cause: C_RELEASE), (Name: 'Free'; Role: rlForm; Cause: C_FREE),
    (Name: 'Destroy'; Role: rlForm; Cause: C_FREE), (Name: 'DisposeOf'; Role: rlForm; Cause: C_FREE),
    (Name: 'Free'; Role: rlOther; Cause: C_FREE), (Name: 'DisposeOf'; Role: rlOther; Cause: C_FREE),
    (Name: 'Free'; Role: rlThread; Cause: C_FREE),
    (Name: 'Resume'; Role: rlThread; Cause: C_START), (Name: 'Start'; Role: rlThread; Cause: C_START),
    (Name: 'Open'; Role: rlDataSet; Cause: C_OPEN), (Name: 'Close'; Role: rlDataSet; Cause: C_SHUT),
    (Name: 'First'; Role: rlDataSet; Cause: C_MOVE), (Name: 'Last'; Role: rlDataSet; Cause: C_MOVE),
    (Name: 'Next'; Role: rlDataSet; Cause: C_MOVE), (Name: 'Prior'; Role: rlDataSet; Cause: C_MOVE),
    (Name: 'MoveBy'; Role: rlDataSet; Cause: C_MOVE), (Name: 'GotoBookmark'; Role: rlDataSet; Cause: C_MOVE),
    (Name: 'Locate'; Role: rlDataSet; Cause: C_FIND), (Name: 'FindKey'; Role: rlDataSet; Cause: C_FIND),
    (Name: 'GotoKey'; Role: rlDataSet; Cause: C_FIND), (Name: 'Edit'; Role: rlDataSet; Cause: C_EDIT),
    (Name: 'Append'; Role: rlDataSet; Cause: C_INSERT), (Name: 'Insert'; Role: rlDataSet; Cause: C_INSERT),
    (Name: 'Post'; Role: rlDataSet; Cause: C_POST), (Name: 'Cancel'; Role: rlDataSet; Cause: C_CANCEL),
    (Name: 'Delete'; Role: rlDataSet; Cause: C_DELETE), (Name: 'Refresh'; Role: rlDataSet; Cause: C_REFRESH),
    (Name: 'AppendRecord'; Role: rlDataSet; Cause: C_INSERT), (Name: 'AppendRecord'; Role: rlDataSet; Cause: C_POST),
    (Name: 'InsertRecord'; Role: rlDataSet; Cause: C_INSERT), (Name: 'InsertRecord'; Role: rlDataSet; Cause: C_POST),
    (Name: 'ExecSQL'; Role: rlDataSet; Cause: C_EXEC), (Name: 'ExecProc'; Role: rlDataSet; Cause: C_EXEC),
    (Name: 'Execute'; Role: rlDataSet; Cause: C_EXEC));

  { In the order the library runs them. A name without On, Before or After in front is a virtual method. }
  EFFECTS: array[0..63] of TFlowLifeCycle.TEffect = (
    (Cause: C_CREATE; Name: 'Loaded'), (Cause: C_CREATE; Name: 'DoCreate'), (Cause: C_CREATE; Name: 'OnCreate'),
    (Cause: C_CREATE; Name: 'AfterConstruction'),
    (Cause: C_SHOW; Name: 'DoShow'; Condition: WHEN_HIDDEN), (Cause: C_SHOW; Name: 'OnShow'; Condition: WHEN_HIDDEN),
    (Cause: C_SHOW; Name: 'OnActivate'; Condition: WHEN_ACTIVE),
    (Cause: C_MODAL; Name: 'DoShow'), (Cause: C_MODAL; Name: 'OnShow'), (Cause: C_MODAL; Name: 'OnActivate'),
    (Cause: C_MODAL; Name: 'CloseQuery'; Condition: WHEN_ENDS), (Cause: C_MODAL; Name: 'OnCloseQuery'; Condition: WHEN_ENDS),
    (Cause: C_MODAL; Name: 'DoClose'; Condition: WHEN_ENDS), (Cause: C_MODAL; Name: 'OnClose'; Condition: WHEN_ENDS),
    (Cause: C_MODAL; Name: 'DoHide'; Condition: WHEN_ENDS), (Cause: C_MODAL; Name: 'OnHide'; Condition: WHEN_ENDS),
    (Cause: C_HIDE; Name: 'DoHide'; Condition: WHEN_VISIBLE), (Cause: C_HIDE; Name: 'OnHide'; Condition: WHEN_VISIBLE),
    (Cause: C_CLOSE; Name: 'CloseQuery'), (Cause: C_CLOSE; Name: 'OnCloseQuery'), (Cause: C_CLOSE; Name: 'DoClose'),
    (Cause: C_CLOSE; Name: 'OnClose'),
    (Cause: C_RESULT; Name: 'OnCloseQuery'; Condition: WHEN_MODAL), (Cause: C_RESULT; Name: 'OnClose'; Condition: WHEN_MODAL),
    (Cause: C_FREE; Name: 'BeforeDestruction'), (Cause: C_FREE; Name: 'DoDestroy'), (Cause: C_FREE; Name: 'OnDestroy'),
    (Cause: C_FREE; Name: 'Destroy'),
    (Cause: C_RELEASE; Name: 'OnDestroy'), (Cause: C_RELEASE; Name: 'Destroy'),
    (Cause: C_OPEN; Name: 'BeforeOpen'), (Cause: C_OPEN; Name: 'AfterOpen'), (Cause: C_OPEN; Name: 'AfterScroll'; Condition: WHEN_ROWS),
    (Cause: C_OPEN; Name: 'OnCalcFields'; Condition: WHEN_ROWS), (Cause: C_OPEN; Name: 'OnStateChange'), (Cause: C_OPEN; Name: 'OnDataChange'),
    (Cause: C_SHUT; Name: 'BeforeClose'), (Cause: C_SHUT; Name: 'AfterClose'), (Cause: C_SHUT; Name: 'OnStateChange'),
    (Cause: C_MOVE; Name: 'BeforeScroll'), (Cause: C_MOVE; Name: 'AfterScroll'), (Cause: C_MOVE; Name: 'OnDataChange'),
    (Cause: C_FIND; Name: 'BeforeScroll'), (Cause: C_FIND; Name: 'AfterScroll'; Condition: WHEN_FOUND),
    (Cause: C_FIND; Name: 'OnDataChange'; Condition: WHEN_FOUND),
    (Cause: C_EDIT; Name: 'BeforeEdit'), (Cause: C_EDIT; Name: 'AfterEdit'), (Cause: C_EDIT; Name: 'OnStateChange'),
    (Cause: C_INSERT; Name: 'BeforeInsert'), (Cause: C_INSERT; Name: 'BeforeScroll'), (Cause: C_INSERT; Name: 'OnNewRecord'),
    (Cause: C_INSERT; Name: 'AfterInsert'), (Cause: C_INSERT; Name: 'AfterScroll'),
    (Cause: C_POST; Name: 'BeforePost'), (Cause: C_POST; Name: 'AfterPost'), (Cause: C_POST; Name: 'OnStateChange'),
    (Cause: C_CANCEL; Name: 'BeforeCancel'), (Cause: C_CANCEL; Name: 'AfterCancel'),
    (Cause: C_DELETE; Name: 'BeforeDelete'), (Cause: C_DELETE; Name: 'AfterDelete'),
    (Cause: C_REFRESH; Name: 'BeforeRefresh'), (Cause: C_REFRESH; Name: 'AfterRefresh'),
    (Cause: C_EXEC; Name: 'BeforeExecute'), (Cause: C_EXEC; Name: 'AfterExecute'));

  DATA_KINDS: array[0..1] of string = ('field', 'property');
  ROLE_KINDS: array[TFlowLifeCycle.TRole] of TFlowKind = (fkCall, fkForm, fkThread, fkData);
  ROLE_NOTES: array[TFlowLifeCycle.TRole] of string = ('', NOTE_FORM, NOTE_THREAD, NOTE_DATA);

function EndsWith(const AText: string; const AEnds: array of string): Boolean;
begin
  Result:= False;
  for var LEnd: string in AEnds do Result:= Result or EndsText(LEnd, AText);
end;

{ The call whose name a node is; null for a call without arguments. }
function CallAround(const ANode: TTSNode): TTSNode;
begin
  var LNode: TTSNode:= ANode;
  Result:= Default(TTSNode);
  while not LNode.Parent.IsNull and not MatchStr(LNode.Parent.NodeType, [V210_STATEMENT, V210_ASSIGN, V210_ROUTINE]) do
  begin
    var LUp: TTSNode:= LNode.Parent;
    if LUp.NodeType = V210_CALL then
    begin
      if V210Same(LUp.ChildByField(V210_F_ENTITY), LNode) then Result:= LUp;
      Exit;
    end;
    LNode:= LUp;
  end;
end;

constructor TFlowLifeCycle.Create(AScope: TFlowScope; AEvents: TFlowEvents);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FEvents:= AEvents;
end;

function TFlowLifeCycle.IsLibrary(AClassId: Int64): Boolean;
begin
  Result:= MatchText(FScope.ClassName(AClassId), LIBRARY_CLASSES);
end;

function TFlowLifeCycle.IsOwnMethod(ATargetId: Int64): Boolean;
begin
  Result:= (ATargetId <> 0) and not IsLibrary(FScope.ClassOf(ATargetId));
end;

{ A member the project declares. }
function TFlowLifeCycle.FindOwn(AClassId: Int64; const AName: string; out AMember: TFlowMember): Boolean;
begin
  Result:= FScope.FindMember(AClassId, AName, AMember) and not IsLibrary(AMember.ClassId);
end;

{ A class of the project is what its first ancestor in the library is. }
function TFlowLifeCycle.RoleOf(const AType: TFlowType): TRole;
begin
  var LName: string:= if AType.ClassId = 0 then AType.Name else FScope.OutsideOf(AType.ClassId);
  for var LId: Int64 in FScope.ChainOf(AType.ClassId) do
    if IsLibrary(LId) then
    begin
      LName:= FScope.ClassName(LId);
      Break;
    end;
  Result:= if EndsText(THREAD_END, LName) then rlThread
    else if EndsWith(LName, DATA_ENDS) then rlDataSet
    else if EndsWith(LName, FORM_ENDS) then rlForm
    else rlOther;
end;

{ TfrmA for `TfrmA.Create(..)`. }
function TFlowLifeCycle.CreatedClass(ARoutine: TPathRoutine; const AValue: TTSNode): TFlowType;
begin
  Result:= Default(TFlowType);
  var LNode: TTSNode:= V210Unwrap(AValue);
  if not LNode.IsNull and (LNode.NodeType = V210_CALL) then LNode:= LNode.ChildByField(V210_F_ENTITY);
  if LNode.IsNull or (LNode.NodeType <> V210_DOT) or not SameText(FScope.Text(ARoutine, LNode.ChildByField(V210_F_RHS)), WORD_CREATE) then Exit;
  Result:= FScope.TypeNamed(FScope.Text(ARoutine, LNode.ChildByField(V210_F_LHS)), FScope.FileIdOf(ARoutine));
end;

function TFlowLifeCycle.ReceiverAt(ARoutine: TPathRoutine; const ANode: TTSNode): TReceiver;
var
  LValue: TTSNode;
begin
  Result:= Default(TReceiver);
  Result.Node:= ANode;
  Result.Shown:= FScope.Text(ARoutine, ANode);
  var LType: TFlowType:= FScope.TypeOf(ARoutine, ANode);
  { F: TForm; F:= TfrmA.Create(nil) }
  if (LType.ClassId = 0) and (V210Unwrap(ANode).NodeType = V210_IDENT) and FScope.OnlyValue(ARoutine, Result.Shown, LValue) then
  begin
    var LMade: TFlowType:= CreatedClass(ARoutine, LValue);
    if LMade.ClassId <> 0 then
    begin
      LType:= LMade;
      Result.IsExact:= True;
    end;
  end;
  Result.ClassId:= LType.ClassId;
  Result.Role:= RoleOf(LType);
  Result.IsKnown:= LType.Known and not MatchText(LType.Name, BASE_TYPES);
end;

{ The object of a bare name: that of a `with` around it, from the inside out, else Self. An object of the library stops the
  search when it is of another kind: it can have the method as well. }
function TFlowLifeCycle.BareReceiver(ARoutine: TPathRoutine; const ANode: TTSNode; ARole: TRole): TReceiver;
begin
  for var LEntity: TTSNode in FScope.WithsAround(ARoutine, ANode) do
  begin
    Result:= ReceiverAt(ARoutine, LEntity);
    if (Result.Role = ARole) or (Result.ClassId = 0) then Exit;
  end;
  Result:= Default(TReceiver);
  Result.ClassId:= FScope.ClassOf(ARoutine.Id);
  Result.IsKnown:= Result.ClassId <> 0;
  if not Result.IsKnown then Exit;
  var LType: TFlowType;
  LType.ClassId:= Result.ClassId;
  LType.Name:= FScope.ClassName(Result.ClassId);
  Result.Role:= RoleOf(LType);
end;

procedure TFlowLifeCycle.AddUnknown(const AReceiver: TReceiver; const ACause: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
begin
  { without a handler in the whole project nothing can run }
  var LUsed: Boolean:= ACause = C_START;
  for var LEffect: TEffect in EFFECTS do LUsed:= LUsed or (LEffect.Cause = ACause) and FEvents.IsUsed(LEffect.Name);
  if not LUsed then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcUnknown;
  LLink.Note:= Format(ROLE_NOTES[AReceiver.Role], [AReceiver.Shown]);
  ALinks.Add(LLink);
end;

procedure TFlowLifeCycle.AddEffect(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AEffect: TEffect; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LMember: TFlowMember;
begin
  var LLink: TFlowLink:= ABase;
  LLink.Via:= Format(VIA, [ABase.Via, AEffect.Name]);
  if (AEffect.Condition <> '') and (LLink.Note = '') then
  begin
    LLink.Note:= AEffect.Condition;
    if LLink.Confidence = fcHigh then LLink.Confidence:= fcMedium;
  end;
  { a virtual method: the project's own version }
  if FindOwn(AReceiver.ClassId, AEffect.Name, LMember) and not MatchStr(LMember.Kind, DATA_KINDS) then
  begin
    ATarget(LLink, LMember.Id, not AReceiver.IsExact);
    Exit;
  end;
  if AReceiver.Role = rlDataSet then
  begin
    if AReceiver.Node.IsNull then Exit;
    if MatchStr(AEffect.Name, SOURCE_EVENTS) then
    begin
      LLink.Via:= ABase.Via;
      FEvents.AddSourceEvents(ARoutine, AReceiver.Node, AEffect.Name, LLink, ALinks);
    end
    else FEvents.AddEvent(ARoutine, AReceiver.Node, AEffect.Name, LLink, ALinks);
    Exit;
  end;
  if AReceiver.Role <> rlForm then Exit;
  if not FEvents.AddFormEvent(AReceiver.ClassId, AEffect.Name, AReceiver.IsExact, LLink, ALinks) and not AReceiver.Node.IsNull then
    FEvents.AddEvent(ARoutine, AReceiver.Node, AEffect.Name, LLink, ALinks);
end;

procedure TFlowLifeCycle.Apply(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AAction: TAction; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= ROLE_KINDS[AReceiver.Role];
  LLink.Via:= AAction.Name;
  if AAction.Cause = C_RELEASE then
  begin
    LLink.Time:= ftPosted;
    LLink.Note:= NOTE_POSTED;
  end;
  if AAction.Cause = C_RESULT then LLink.Time:= ftPosted;
  if not AReceiver.IsKnown then
  begin
    { an object the project declares nothing about: only a form, a thread or a dataset can run project code }
    if (AReceiver.Role <> rlOther) and (AAction.Cause <> C_FREE) then AddUnknown(AReceiver, AAction.Cause, LLink, ALinks);
    Exit;
  end;
  if AAction.Cause = C_START then
  begin
    AddStart(ARoutine, AReceiver, AReceiver.Node, LLink, ALinks, ATarget);
    Exit;
  end;
  var LCount: Integer:= ALinks.Count;
  for var LEffect: TEffect in EFFECTS do
    if LEffect.Cause = AAction.Cause then AddEffect(ARoutine, AReceiver, LEffect, LLink, ALinks, ATarget);
  if AAction.Cause = C_CREATE then FEvents.AddFormTimers(AReceiver.ClassId, LLink, ALinks);
  { a parameter of a library type holds any dataset }
  if (ALinks.Count = LCount) and (AReceiver.Role = rlDataSet) and not AReceiver.Node.IsNull and
    (FEvents.AddEvent(ARoutine, AReceiver.Node, '', LLink, ALinks) = feUnknown) then AddUnknown(AReceiver, AAction.Cause, LLink, ALinks);
end;

{ Execute, and what runs when it is over. }
procedure TFlowLifeCycle.AddStart(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AHolder: TTSNode; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LMember: TFlowMember;
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkThread;
  LLink.Time:= ftThread;
  if LLink.Note = '' then LLink.Note:= NOTE_OWN_THREAD;
  LLink.Via:= Format(VIA, [ABase.Via, M_EXECUTE]);
  if FindOwn(AReceiver.ClassId, M_EXECUTE, LMember) then ATarget(LLink, LMember.Id, not AReceiver.IsExact);
  if AHolder.IsNull then Exit;
  LLink.Time:= ftPosted;
  LLink.Note:= NOTE_ENDS;
  LLink.Via:= Format(VIA, [ABase.Via, E_TERMINATE]);
  FEvents.AddEvent(ARoutine, AHolder, E_TERMINATE, LLink, ALinks);
end;

procedure TFlowLifeCycle.AddCreate(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TTSNode; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
begin
  var LReceiver: TReceiver:= Default(TReceiver);
  var LCall: TTSNode:= CallAround(ANode);
  var LIsInherited: Boolean:= SameText(ACall.Receiver, WORD_INHERITED);
  if LIsInherited then LReceiver:= BareReceiver(ARoutine, FPaths.Body(ARoutine), rlThread)
  else
  begin
    if ANode.Parent.IsNull or (ANode.Parent.NodeType <> V210_DOT) then Exit;
    var LType: TFlowType:= FScope.TypeNamed(FScope.Text(ARoutine, ANode.Parent.ChildByField(V210_F_LHS)), FScope.FileIdOf(ARoutine));
    LReceiver.ClassId:= LType.ClassId;
    LReceiver.Role:= RoleOf(LType);
    LReceiver.IsExact:= True;
  end;
  LReceiver.IsKnown:= LReceiver.ClassId <> 0;
  if not LReceiver.IsKnown then Exit;
  var LAction: TAction;
  LAction.Name:= WORD_CREATE;
  LAction.Role:= LReceiver.Role;
  LAction.Cause:= C_CREATE;
  if (LReceiver.Role = rlForm) and not LIsInherited then Apply(ARoutine, LReceiver, LAction, ABase, ALinks, ATarget);
  { a constructor of the project hands the argument on itself: its `inherited Create` is the place }
  if (LReceiver.Role <> rlThread) or IsOwnMethod(ACall.TargetId) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Via:= WORD_CREATE;
  var LArgs: TArray<TTSNode>:= if LCall.IsNull then nil else V210Args(LCall);
  if LArgs <> nil then
    case FPaths.Live.Truth(ARoutine.Path, FPaths.SourceOf(ARoutine), LArgs[0]) of
      ptAlways: Exit;
      ptUnknown:
      begin
        LLink.Confidence:= fcMedium;
        LLink.Note:= Format(NOTE_UNLESS, [FScope.Text(ARoutine, LArgs[0])]);
      end;
    end;
  { W:= TWorker.Create(False): OnTerminate of W }
  var LHolder: TTSNode:= if LCall.IsNull then ANode.Parent.Parent else LCall.Parent;
  LHolder:= if not LHolder.IsNull and (LHolder.NodeType = V210_ASSIGN) then LHolder.ChildByField(V210_F_LHS) else Default(TTSNode);
  AddStart(ARoutine, LReceiver, LHolder, LLink, ALinks, ATarget);
end;

{ btnRun.Click, actPrint.Execute }
procedure TFlowLifeCycle.AddHandler(ARoutine: TPathRoutine; const AComponent: TTSNode; const AEvent: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkEvent;
  LLink.Via:= Format(VIA, [AEvent.Substring(Length(EVENT_PREFIX)), AEvent]);
  FEvents.AddEvent(ARoutine, AComponent, AEvent, LLink, ALinks);
end;

procedure TFlowLifeCycle.AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
begin
  if SameText(ACall.Name, WORD_CREATE) then
  begin
    AddCreate(ARoutine, ACall, ANode.Node, ABase, ALinks, ATarget);
    Exit;
  end;
  { the project's own method of this name: what it calls is found there }
  if IsOwnMethod(ACall.TargetId) then Exit;
  var LArgs: TArray<TTSNode>:= nil;
  var LCall: TTSNode:= CallAround(ANode.Node);
  if not LCall.IsNull then LArgs:= V210Args(LCall);
  var LAction: TAction;
  if SameText(ACall.Name, CREATE_FORM) and (LArgs <> nil) then
  begin
    var LReceiver: TReceiver:= Default(TReceiver);
    LReceiver.ClassId:= FScope.TypeNamed(FScope.Text(ARoutine, LArgs[0]), FScope.FileIdOf(ARoutine)).ClassId;
    if LReceiver.ClassId = 0 then Exit;
    LReceiver.Role:= rlForm;
    LReceiver.IsKnown:= True;
    LReceiver.IsExact:= True;
    LAction.Name:= CREATE_FORM;
    LAction.Role:= rlForm;
    LAction.Cause:= C_CREATE;
    Apply(ARoutine, LReceiver, LAction, ABase, ALinks, ATarget);
    Exit;
  end;
  if SameText(ACall.Name, FREE_AND_NIL) and (LArgs <> nil) then
  begin
    LAction.Name:= FREE_AND_NIL;
    LAction.Cause:= C_FREE;
    Apply(ARoutine, ReceiverAt(ARoutine, LArgs[0]), LAction, ABase, ALinks, ATarget);
    Exit;
  end;
  var LHasReceiver: Boolean:= not ANode.Node.Parent.IsNull and (ANode.Node.Parent.NodeType = V210_DOT) and
    V210Same(ANode.Node.Parent.ChildByField(V210_F_RHS), ANode.Node);
  if LHasReceiver and MatchText(ACall.Name, ['Click', M_EXECUTE]) then
    AddHandler(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS), EVENT_PREFIX + ACall.Name, ABase, ALinks);
  if LHasReceiver and SameText(ACall.Name, M_SET_BOUNDS) then
    AddSize(ARoutine, ReceiverAt(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS)), M_SET_BOUNDS, ABase, ALinks);
  for var LRow: TAction in ACTIONS do
  begin
    if not SameText(LRow.Name, ACall.Name) then Continue;
    var LReceiver: TReceiver:= if LHasReceiver then ReceiverAt(ARoutine, ANode.Node.Parent.ChildByField(V210_F_LHS))
      else BareReceiver(ARoutine, ANode.Node, LRow.Role);
    if LReceiver.Role = LRow.Role then Apply(ARoutine, LReceiver, LRow, ABase, ALinks, ATarget);
  end;
end;

procedure TFlowLifeCycle.AddAssignments(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LLocal: TFlowLocal;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), V210_ASSIGN, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      var LLeft: TTSNode:= V210Unwrap(LNode.ChildByField(V210_F_LHS));
      if LLeft.IsNull then Continue;
      var LIsDot: Boolean:= LLeft.NodeType = V210_DOT;
      var LName: string:= FScope.Text(ARoutine, if LIsDot then LLeft.ChildByField(V210_F_RHS) else LLeft);
      if not MatchText(LName, STATE_PROPS) and not MatchText(LName, SIZE_PROPS) or not LIsDot and FScope.FindLocal(ARoutine, LName, LLocal) or
        FPaths.IsDead(ARoutine, LNode) then Continue;
      if MatchText(LName, SIZE_PROPS) then
      begin
        AddSize(ARoutine, if LIsDot then ReceiverAt(ARoutine, LLeft.ChildByField(V210_F_LHS)) else BareReceiver(ARoutine, LLeft, rlForm), LName,
          ABase(fkEvent, LNode), ALinks);
        Continue;
      end;
      var LValue: TTSNode:= LNode.ChildByField(V210_F_RHS);
      var LText: string:= FScope.Text(ARoutine, LValue);
      var LTruth: TPathTruth:= FPaths.Live.Truth(ARoutine.Path, FPaths.SourceOf(ARoutine), LValue);
      var LAction: TAction;
      LAction.Name:= LName;
      LAction.Role:= rlForm;
      LAction.Cause:= '';
      if SameText(LName, P_VISIBLE) then LAction.Cause:= if LTruth = ptNever then C_HIDE else C_SHOW
      else if SameText(LName, P_MODAL_RESULT) then LAction.Cause:= if MatchText(LText, NO_RESULT) then '' else C_RESULT
      else if SameText(LName, P_SUSPENDED) then
      begin
        LAction.Role:= rlThread;
        LAction.Cause:= if LTruth = ptAlways then '' else C_START;
      end
      else
      begin
        LAction.Role:= rlDataSet;
        LAction.Cause:= if LTruth = ptNever then C_SHUT else C_OPEN;
      end;
      if LAction.Cause = '' then Continue;
      var LReceiver: TReceiver:= if LIsDot then ReceiverAt(ARoutine, LLeft.ChildByField(V210_F_LHS)) else BareReceiver(ARoutine, LLeft, LAction.Role);
      if LReceiver.Role <> LAction.Role then Continue;
      var LLink: TFlowLink:= ABase(ROLE_KINDS[LAction.Role], LNode);
      if (LTruth = ptUnknown) and (LAction.Cause <> C_RESULT) then
      begin
        LLink.Confidence:= fcMedium;
        LLink.Note:= Format(if LAction.Cause = C_START then NOTE_UNLESS else NOTE_IS, [LText]);
      end;
      Apply(ARoutine, LReceiver, LAction, LLink, ALinks, ATarget);
    end;
  finally
    LNodes.Free;
  end;
end;

procedure TFlowLifeCycle.AddSize(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AName: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>);
begin
  if not FEvents.IsUsed(E_RESIZE) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Via:= Format(VIA, [AName, E_RESIZE]);
  LLink.Confidence:= fcMedium;
  LLink.Note:= WHEN_SIZE;
  LLink.Kind:= if AReceiver.Role = rlForm then fkForm else fkEvent;
  if (AReceiver.Role = rlForm) and AReceiver.IsKnown and FEvents.AddFormEvent(AReceiver.ClassId, E_RESIZE, AReceiver.IsExact, LLink, ALinks) then Exit;
  if not AReceiver.Node.IsNull then FEvents.AddEvent(ARoutine, AReceiver.Node, E_RESIZE, LLink, ALinks);
end;

function TFlowLifeCycle.DataSetAt(ARoutine: TPathRoutine; const AReceiver, APlace: TTSNode; out ADataSet: TTSNode): Boolean;
begin
  var LReceiver: TReceiver:= if AReceiver.IsNull then BareReceiver(ARoutine, APlace, rlDataSet) else ReceiverAt(ARoutine, AReceiver);
  ADataSet:= LReceiver.Node;
  Result:= (LReceiver.Role = rlDataSet) and not ADataSet.IsNull;
end;

procedure TFlowLifeCycle.AddPending(ARoutine: TPathRoutine; const AReceiver: TReceiver; const AName: string; AState: TRowState;
  const ABase: TFlowLink; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkData;
  LLink.Via:= AName;
  var LCloses: Boolean:= SameText(AName, M_CLOSE);
  if LCloses or (AState = rsUnknown) then LLink.Confidence:= fcLow;
  for var LRow: TEffect in EFFECTS do
  begin
    var LIsPost: Boolean:= LRow.Cause = C_POST;
    if not (LIsPost or (LRow.Cause = C_CANCEL)) or MatchStr(LRow.Name, SOURCE_EVENTS) then Continue;
    { Close never saves: TDataSet.SetActive(False) cancels the row in the RTL this was read from. It stays low, because the
      routine does not show that the row is still being edited there, and older versions of the RTL were not read. }
    if LCloses and LIsPost or not LIsPost and (AState = rsUnknown) then Continue;
    var LEffect: TEffect:= LRow;
    LEffect.Condition:= if LCloses or (AState = rsUnknown) then WHEN_EDITING else if LIsPost then WHEN_CHANGED else WHEN_UNCHANGED;
    AddEffect(ARoutine, AReceiver, LEffect, LLink, ALinks, ATarget);
  end;
end;

{ Two statements that never run one after the other: the parts of one `if .. else`, two arms of one `case`. }
function AreExclusive(const ALeft, ARight: TTSNode): Boolean;
begin
  Result:= False;
  var LRight: TTSNode:= ARight;
  while not LRight.IsNull and not LRight.Parent.IsNull do
  begin
    var LOwner: TTSNode:= LRight.Parent;
    if (ALeft.StartByte >= LOwner.StartByte) and (ALeft.EndByte <= LOwner.EndByte) then
    begin
      if not MatchStr(LOwner.NodeType, [N_IF_ELSE, N_CASE]) then Exit;
      var LLeft: TTSNode:= ALeft;
      while not V210Same(LLeft.Parent, LOwner) do LLeft:= LLeft.Parent;
      if V210Same(LLeft, LRight) then Exit;
      if LOwner.NodeType = N_CASE then Exit((LLeft.NodeType = N_CASE_ARM) or (LRight.NodeType = N_CASE_ARM));
      Exit(not V210Same(LLeft, LOwner.ChildByField(V210_F_CONDITION)));
    end;
    LRight:= LOwner;
  end;
end;

{ if qryItems.State = dsBrowse then .. }
function IsBrowsing(const ACondition: string): Boolean;
begin
  Result:= ContainsText(ACondition, STATE_BROWSE);
  for var LWord: string in NEGATIONS do
    if ContainsText(ACondition, LWord) then Exit(False);
end;

procedure TFlowLifeCycle.AddImplicitPosts(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LActions: TArray<TRowAction>;
  LAction: TRowAction;
begin
  var LStates: TDictionary<string, TArray<TRowAction>>:= TDictionary<string, TArray<TRowAction>>.Create;
  try
    for var LNode: TPathNode in FPaths.NodesOf(ARoutine) do
    begin
      var LCall: TPathCall:= ARoutine.Calls[LNode.Call];
      var LLeaves: Boolean:= MatchText(LCall.Name, LEAVING_CALLS);
      var LInserts: Boolean:= MatchText(LCall.Name, INSERT_CALLS);
      var LIsClose: Boolean:= SameText(LCall.Name, M_CLOSE);
      var LEdits: Boolean:= LInserts or SameText(LCall.Name, M_EDIT);
      var LSettles: Boolean:= LLeaves or LIsClose or MatchText(LCall.Name, SETTLED_CALLS);
      if not (LEdits or LSettles) or IsOwnMethod(LCall.TargetId) then Continue;
      var LDot: TTSNode:= LNode.Node.Parent;
      var LHasReceiver: Boolean:= not LDot.IsNull and (LDot.NodeType = V210_DOT) and V210Same(LDot.ChildByField(V210_F_RHS), LNode.Node);
      var LReceiver: TReceiver:= if LHasReceiver then ReceiverAt(ARoutine, LDot.ChildByField(V210_F_LHS)) else BareReceiver(ARoutine, LNode.Node, rlDataSet);
      if (LReceiver.Role <> rlDataSet) or LReceiver.Node.IsNull then Continue;
      var LKey: string:= LowerCase(LReceiver.Shown);
      var LState: TRowState:= rsUnknown;
      if not LStates.TryGetValue(LKey, LActions) then LActions:= nil;
      { the last action that can run before this one }
      for var I: Integer:= High(LActions) downto 0 do
        if not AreExclusive(LActions[I].Place, LNode.Node) then
        begin
          LState:= LActions[I].State;
          Break;
        end;
      var LBase: TFlowLink:= ABase(fkData, LNode.Node);
      if (LState = rsUnknown) and IsBrowsing(LBase.Condition) then LState:= rsBrowse;
      var LIsPending: Boolean:= if LIsClose then LState = rsEdit else (LLeaves or LInserts) and (LState <> rsBrowse);
      if LReceiver.IsKnown and LIsPending then
        AddPending(ARoutine, LReceiver, LCall.Name, LState, LBase, ALinks, ATarget);
      LAction.State:= if LEdits then rsEdit else rsBrowse;
      LAction.Place:= LNode.Node;
      LStates.AddOrSetValue(LKey, LActions + [LAction]);
    end;
  finally
    LStates.Free;
  end;
end;

function TFlowLifeCycle.Handover(ARoutine: TPathRoutine; const ACall: TTSNode): TFlowHandover;
begin
  var LEntity: TTSNode:= ACall.ChildByField(V210_F_ENTITY);
  var LIsDot: Boolean:= not LEntity.IsNull and (LEntity.NodeType = V210_DOT);
  var LName: string:= FScope.Text(ARoutine, if LIsDot then LEntity.ChildByField(V210_F_RHS) else LEntity);
  Result:= if SameText(LName, HAND_WAIT) then fhWait
    else if MatchText(LName, HAND_LATER) then fhLater
    else if SameText(LName, HAND_THREAD) then fhThread
    else fhElsewhere;
  if Result = fhElsewhere then Exit;
  var LRole: TRole;
  if LIsDot then
  begin
    var LLeft: TTSNode:= LEntity.ChildByField(V210_F_LHS);
    LRole:= RoleOf(FScope.TypeNamed(FScope.Text(ARoutine, LLeft), FScope.FileIdOf(ARoutine)));
    if LRole <> rlThread then LRole:= ReceiverAt(ARoutine, LLeft).Role;
  end
  else LRole:= BareReceiver(ARoutine, ACall, rlThread).Role;
  if LRole <> rlThread then Result:= fhElsewhere;
end;

function TFlowLifeCycle.HandoverAround(ARoutine: TPathRoutine; const ANode: TTSNode): TFlowHandover;
begin
  Result:= fhElsewhere;
  var LNode: TTSNode:= ANode;
  while (Result = fhElsewhere) and not LNode.IsNull and (LNode.NodeType <> V210_ROUTINE) do
  begin
    { the first call around the anonymous method itself }
    if LNode.NodeType = V210_LAMBDA then
    begin
      var LUp: TTSNode:= LNode.Parent;
      while not (LUp.IsNull or MatchStr(LUp.NodeType, [V210_CALL, V210_STATEMENT, V210_ASSIGN, V210_ROUTINE])) do LUp:= LUp.Parent;
      if not LUp.IsNull and (LUp.NodeType = V210_CALL) then Result:= Handover(ARoutine, LUp);
    end;
    LNode:= LNode.Parent;
  end;
end;

class procedure TFlowLifeCycle.Mark(AHandover: TFlowHandover; var ALink: TFlowLink);
const
  TIMES: array[TFlowHandover] of TFlowTime = (ftInside, ftInside, ftPosted, ftThread);
  NOTES: array[TFlowHandover] of string = ('', NOTE_WAIT, NOTE_LATER, NOTE_OWN_THREAD);
begin
  ALink.Time:= TIMES[AHandover];
  ALink.Note:= NOTES[AHandover];
end;

end.
