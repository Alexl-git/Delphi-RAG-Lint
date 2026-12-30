unit DRagLint.Query.Flow.Windowing;

{ 2.13 -- what the window side of the library runs in the project: painting, and the handler that sees every message.

  Painting: Invalidate asks for a WM_PAINT that comes after the current messages; Repaint and Refresh paint before they
  return; Update paints only what is waiting. In FireMonkey Repaint only asks. The project code that runs is a method for
  WM_PAINT, the Paint of the class, and the OnPaint handler of this one control. A Paint of the project that neither calls
  `inherited` nor OnPaint keeps the handler from running, so it is then not listed. A window draws the paint boxes and graphic
  controls that stand directly on it; a window on it draws itself and is not repainted with it.

  Application.OnMessage and TApplicationEvents.OnMessage see every message that is taken from the queue, sent ones not. Which
  handler is assigned at that moment is not known here, so these links are never high. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Types
  , DRagLint.Query.Flow.Scope
  , DRagLint.Query.Flow.Messages
  , DRagLint.Query.Flow.Events
  , DRagLint.Query.Flow.LifeCycle
  ;

type
  /// <summary>Finds what painting and the message loop run in the project.</summary>
  /// <remarks>One question at a time; not thread-safe. Owns none of the objects it is given.</remarks>
  TFlowWindowing = class
  strict private type
    { The control a call is made on. }
    TPainted = record
      Node: TTSNode;           // null = Self
      Kind: TFlowType;
    end;
    { A component of a form file. }
    TObjectRow = record
      RootId: Int64;
      Name: string;
      Parent: string;
      Kind: TFlowType;
      IsOnRoot: Boolean;
    end;
    TPaintMethod = record
      Id: Int64;
      ClassId: Int64;
    end;
  strict private
    FScope: TFlowScope;
    FPaths: TCallPaths;
    FMessages: TFlowMessages;
    FEvents: TFlowEvents;
    FLifeCycle: TFlowLifeCycle;
    FObjects: TArray<TObjectRow>;
    FPaints: TArray<TPaintMethod>;
    FFireMonkey: TDictionary<Int64, Boolean>;      // files that use FMX units
    FIsLoaded: Boolean;
    procedure Load;
    function LeafOf(const AType: TFlowType): string;
    function IsControl(const AType: TFlowType): Boolean;
    function PaintedAt(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TTSNode; out APainted: TPainted): Boolean;
    function Mentions(ARoutineId: Int64; const AWords: array of string): Boolean;
    function AddOwnPaint(AClassId: Int64; AIsExact: Boolean; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget): Boolean;
    function AddPaintBelow(AClassId: Int64; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget): Boolean;
    procedure AddHandlersOfClass(AClassId: Int64; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget);
    procedure AddDrawn(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget);
    procedure AddOpenPaint(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>);
    procedure AddPaint(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>;
      const ATarget: TFlowTarget);
    procedure AddLoop(const ACall: TPathCall; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
  public
    /// <summary>Creates the finder.</summary>
    /// <param name="AScope">Types and names; must outlive this object.</param>
    /// <param name="AMessages">The message methods of the project; must outlive this object.</param>
    /// <param name="AEvents">The event handlers of the project; must outlive this object.</param>
    /// <param name="ALifeCycle">Tells a method of the project from one of the library; must outlive this object.</param>
    constructor Create(AScope: TFlowScope; AMessages: TFlowMessages; AEvents: TFlowEvents; ALifeCycle: TFlowLifeCycle);
    destructor Destroy; override;
    /// <summary>Adds what one call paints, and the handler that sees the messages it posts or fetches.</summary>
    /// <param name="ARoutine">The routine that calls.</param>
    /// <param name="ACall">The call.</param>
    /// <param name="ANode">Its place in the parse tree.</param>
    /// <param name="ABase">A link with Line, Col and Condition filled.</param>
    /// <param name="ALinks">Holds the message links of this call already; receives the new ones.</param>
    /// <param name="ATarget">Adds a link to a routine of the project.</param>
    procedure AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
      ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
    /// <summary>Adds what a bare `inherited;` paints in an Invalidate, Repaint, Refresh or Update of the project.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ABase">Fills place and condition of a link.</param>
    /// <param name="ALinks">Receives the links.</param>
    /// <param name="ATarget">Adds a link to a routine of the project.</param>
    procedure AddInherited(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the node kinds this unit reads; there is one table of them
  ;

const
  DOT = '.';
  VIA = '%s / %s';
  WORD_INHERITED = 'inherited';
  N_INHERITED = 'inherited';
  M_INVALIDATE = 'Invalidate';
  M_REPAINT = 'Repaint';
  M_REFRESH = 'Refresh';
  M_UPDATE = 'Update';
  PAINT_CALLS: array[0..3] of string = (M_INVALIDATE, M_REPAINT, M_REFRESH, M_UPDATE);
  { a dataset, a list or an action has these too }
  SHARED_NAMES: array[0..1] of string = (M_REFRESH, M_UPDATE);
  M_PAINT = 'Paint';
  E_PAINT = 'OnPaint';
  WM_PAINT = 'WM_PAINT';
  WM_PAINT_KEY = 'i:15';

  ROOT_CONTROL = 'TControl';
  NO_CONTROL: array[0..9] of string = ('TObject', 'TPersistent', 'TInterfacedObject', 'TComponent', 'TDataModule', 'TThread', 'TCollectionItem',
    'TCollection', 'TStrings', 'TStringList');
  NO_CONTROL_ENDS: array[0..6] of string = ('DataSet', 'Query', 'Table', 'StoredProc', 'DataSource', 'Field', 'Action');
  FORM_ENDS: array[0..1] of string = ('Form', 'Frame');
  { a variable of one of these can hold any control }
  ANY_CONTROL: array[0..8] of string = (ROOT_CONTROL, 'TWinControl', 'TGraphicControl', 'TCustomControl', 'TScrollingWinControl', 'TForm', 'TCustomForm',
    'TFrame', 'TCustomFrame');
  PAINT_BOX = 'TPaintBox';
  { drawn by the window they stand on }
  DRAWN_KINDS: array[0..1] of string = (PAINT_BOX, 'TGraphicControl');
  DATA_KINDS: array[0..1] of string = ('field', 'property');

  M_SHOW_MODAL = 'ShowModal';
  POST_THREAD = 'PostThreadMessage';
  POSTS: array[0..3] of string = ('PostMessage', 'PostMessageA', 'PostMessageW', POST_THREAD);
  FETCHES: array[0..2] of string = ('ProcessMessages', 'HandleMessage', 'Run');
  WINDOWS_UNITS: array[0..2] of string = ('', 'Windows', 'Winapi.Windows');
  APPLICATION = 'Application';

  NOTE_LATER = 'after the current messages, when it is visible';
  NOTE_NOW = 'when it is visible';
  NOTE_WAITING = 'when it is waiting to be painted';
  NOTE_DRAWN = 'stands on it: when both are visible';
  NOTE_BELOW = 'candidate: only when the control is of this class';
  NOTE_HANDLER = 'candidate: the handler of %s, which is of this class';
  NOTE_CONTROL = 'the control is only known at run time: %s';
  NOTE_FETCH = 'for each message it takes, when assigned at that time';
  NOTE_MODAL = 'for each message while it is open, when assigned at that time';
  NOTE_POSTED = 'sees the posted message first, when assigned at that time';
  NOTE_POSTED_OTHER = 'a guess: only when the window is one of this program';
  NOTE_POSTED_THREAD = 'a guess: only when it is posted to the main thread';

  SQL_OBJECTS = 'SELECT r.class_name, o.name, o.class_name, COALESCE(o.parent_name, ''''), CASE WHEN o.parent_name = r.name THEN 1 ELSE 0 END ' +
    'FROM dfm_objects o JOIN dfm_objects r ON r.file_id = o.file_id AND r.ordinal = 0 WHERE o.ordinal > 0 ORDER BY o.file_id, o.ordinal';
  SQL_FIREMONKEY = 'SELECT DISTINCT file_id FROM unit_uses WHERE unit_name LIKE ''FMX.%'' COLLATE NOCASE';

function EndsWith(const AText: string; const AEnds: array of string): Boolean;
begin
  Result:= False;
  for var LEnd: string in AEnds do Result:= Result or EndsText(LEnd, AText);
end;

constructor TFlowWindowing.Create(AScope: TFlowScope; AMessages: TFlowMessages; AEvents: TFlowEvents; ALifeCycle: TFlowLifeCycle);
begin
  inherited Create;
  FScope:= AScope;
  FPaths:= AScope.Paths;
  FMessages:= AMessages;
  FEvents:= AEvents;
  FLifeCycle:= ALifeCycle;
  FFireMonkey:= TDictionary<Int64, Boolean>.Create;
end;

destructor TFlowWindowing.Destroy;
begin
  FFireMonkey.Free;
  inherited Destroy;
end;

{ Read for the first call that paints; most questions meet none. }
procedure TFlowWindowing.Load;
begin
  if FIsLoaded then Exit;
  FIsLoaded:= True;
  var LRows: TList<TObjectRow>:= TList<TObjectRow>.Create;
  try
    PathQuery(FPaths.Ctx, SQL_OBJECTS,
      procedure(ARow: TArray<string>)
      var
        LRow: TObjectRow;
      begin
        LRow.RootId:= FScope.TypeNamed(ARow[0], 0).ClassId;
        LRow.Name:= ARow[1];
        LRow.Kind:= FScope.TypeNamed(ARow[2], 0);
        LRow.Parent:= ARow[3];
        LRow.IsOnRoot:= ARow[4] = '1';
        { the others run no code of the project }
        if (LRow.Kind.ClassId <> 0) or (FEvents.FormHandler(LRow.RootId, LRow.Name, E_PAINT) <> 0) then LRows.Add(LRow);
      end);
    FObjects:= LRows.ToArray;
  finally
    LRows.Free;
  end;
  PathQuery(FPaths.Ctx, SQL_FIREMONKEY,
    procedure(ARow: TArray<string>)
    begin
      FFireMonkey.AddOrSetValue(StrToInt64(ARow[0]), True);
    end);
  for var LRoutine: TPathRoutine in FPaths.Routines do
  begin
    if not SameText(BareNameOf(LRoutine), M_PAINT) then Continue;
    var LMethod: TPaintMethod;
    LMethod.Id:= LRoutine.Id;
    LMethod.ClassId:= FScope.ClassOf(LRoutine.Id);
    if (LMethod.ClassId <> 0) and FLifeCycle.IsOwnMethod(LMethod.Id) then FPaints:= FPaints + [LMethod];
  end;
end;

{ The library class a type is, or descends from; an index can hold the library too, then the last class of the chain. }
function TFlowWindowing.LeafOf(const AType: TFlowType): string;
begin
  Result:= if AType.ClassId = 0 then AType.Name else FScope.OutsideOf(AType.ClassId);
end;

function TFlowWindowing.IsControl(const AType: TFlowType): Boolean;
begin
  for var LClass: Int64 in FScope.ChainOf(AType.ClassId) do
    if SameText(FScope.ClassName(LClass), ROOT_CONTROL) then Exit(True);
  var LLeaf: string:= LeafOf(AType);
  Result:= (LLeaf <> '') and not MatchText(LLeaf, NO_CONTROL) and not EndsWith(LLeaf, NO_CONTROL_ENDS);
end;

{ False: the call is about something that is no control. }
function TFlowWindowing.PaintedAt(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TTSNode; out APainted: TPainted): Boolean;
begin
  APainted:= Default(TPainted);
  var LUp: TTSNode:= ANode.Parent;
  var LIsInherited: Boolean:= SameText(ACall.Receiver, WORD_INHERITED);
  if not LIsInherited and not LUp.IsNull and (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_RHS), ANode) then
  begin
    APainted.Node:= LUp.ChildByField(V210_F_LHS);
    APainted.Kind:= FScope.TypeOf(ARoutine, APainted.Node);
    Exit(not APainted.Kind.Known or IsControl(APainted.Kind));
  end;
  if not LIsInherited then
    for var LEntity: TTSNode in FScope.WithsAround(ARoutine, ANode) do
    begin
      APainted.Node:= LEntity;
      APainted.Kind:= FScope.TypeOf(ARoutine, LEntity);
      if not APainted.Kind.Known or IsControl(APainted.Kind) then Exit(True);
      if (APainted.Kind.ClassId = 0) and MatchText(ACall.Name, SHARED_NAMES) then Exit(False);
    end;
  APainted:= Default(TPainted);
  APainted.Kind.ClassId:= FScope.ClassOf(ARoutine.Id);
  APainted.Kind.Name:= FScope.ClassName(APainted.Kind.ClassId);
  Result:= (APainted.Kind.ClassId <> 0) and IsControl(APainted.Kind);
end;

{ Whether the body of a routine has one of these words as code; True when there is no body to read. }
function TFlowWindowing.Mentions(ARoutineId: Int64; const AWords: array of string): Boolean;
var
  LRoutine: TPathRoutine;
begin
  if not FPaths.Find(ARoutineId, LRoutine) or FPaths.Body(LRoutine).IsNull then Exit(True);
  Result:= False;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(LRoutine), N_INHERITED, LNodes);
    V210Collect(FPaths.Body(LRoutine), V210_IDENT, LNodes);
    for var LNode: TTSNode in LNodes do
    begin
      var LText: string:= if LNode.NodeType = N_INHERITED then WORD_INHERITED else FScope.Text(LRoutine, LNode);
      for var LWord: string in AWords do Result:= Result or SameText(LText, LWord);
    end;
  finally
    LNodes.Free;
  end;
end;

{ The WM_PAINT method and the Paint of the class. False: they keep OnPaint from running. }
function TFlowWindowing.AddOwnPaint(AClassId: Int64; AIsExact: Boolean; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget): Boolean;
var
  LMember: TFlowMember;
begin
  var LLink: TFlowLink:= ABase;
  var LHandler: Int64:= FMessages.HandlerIn(AClassId, WM_PAINT_KEY);
  if FLifeCycle.IsOwnMethod(LHandler) then
  begin
    LLink.Via:= Format(VIA, [AName, WM_PAINT]);
    ATarget(LLink, LHandler, False);
    if not Mentions(LHandler, [WORD_INHERITED]) then Exit(False);
  end;
  LLink.Via:= Format(VIA, [AName, M_PAINT]);
  var LClass: Int64:= AClassId;
  var LIsFirst: Boolean:= True;
  while FScope.FindMember(LClass, M_PAINT, LMember) and not MatchStr(LMember.Kind, DATA_KINDS) and FLifeCycle.IsOwnMethod(LMember.Id) do
  begin
    { the ones above are reached from this one }
    if LIsFirst then ATarget(LLink, LMember.Id, not AIsExact);
    LIsFirst:= False;
    if Mentions(LMember.Id, [E_PAINT, 'F' + E_PAINT]) then Exit(True);
    if not Mentions(LMember.Id, [WORD_INHERITED]) then Exit(False);
    var LChain: TArray<Int64>:= FScope.ChainOf(LMember.ClassId);
    if Length(LChain) < 2 then Break;
    LClass:= LChain[1];
  end;
  Result:= True;
end;

{ A class without a Paint of its own whose descendants have one. }
function TFlowWindowing.AddPaintBelow(AClassId: Int64; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget): Boolean;
var
  LMember: TFlowMember;
begin
  Result:= False;
  if (AClassId = 0) or FScope.FindMember(AClassId, M_PAINT, LMember) and FLifeCycle.IsOwnMethod(LMember.Id) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcLow;
  LLink.Note:= NOTE_BELOW;
  LLink.Via:= Format(VIA, [AName, M_PAINT]);
  var LCount: Integer:= 0;
  for var LMethod: TPaintMethod in FPaints do
  begin
    if not FScope.DescendsFrom(LMethod.ClassId, AClassId) then Continue;
    Inc(LCount);
    if LCount <= FLOW_MAX_CANDIDATES then ATarget(LLink, LMethod.Id, False);
  end;
  Result:= LCount > 0;
end;

{ `Invalidate` in a component of the project: the object can be any one of this class. }
procedure TFlowWindowing.AddHandlersOfClass(AClassId: Int64; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcLow;
  LLink.Via:= Format(VIA, [AName, E_PAINT]);
  var LCount: Integer:= 0;
  for var LRow: TObjectRow in FObjects do
  begin
    if not FScope.DescendsFrom(LRow.Kind.ClassId, AClassId) then Continue;
    var LHandler: Int64:= FEvents.FormHandler(LRow.RootId, LRow.Name, E_PAINT);
    if LHandler = 0 then Continue;
    Inc(LCount);
    LLink.Note:= Format(NOTE_HANDLER, [LRow.Name]);
    if LCount <= FLOW_MAX_CANDIDATES then ATarget(LLink, LHandler, False);
  end;
end;

{ The paint boxes and graphic controls that stand directly on a window. }
procedure TFlowWindowing.AddDrawn(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink; const ATarget: TFlowTarget);
var
  LOwner: Int64;
  LName: string;
begin
  var LIsRoot: Boolean:= EndsWith(LeafOf(APainted.Kind), FORM_ENDS) and (APainted.Kind.ClassId <> 0);
  if LIsRoot then LOwner:= APainted.Kind.ClassId
  else if APainted.Node.IsNull or not FEvents.ComponentAt(ARoutine, APainted.Node, LOwner, LName) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Note:= NOTE_DRAWN;
  for var LRow: TObjectRow in FObjects do
  begin
    if not (if LIsRoot then LRow.IsOnRoot else SameText(LRow.Parent, LName)) or not MatchText(LeafOf(LRow.Kind), DRAWN_KINDS) or
      not FScope.DescendsFrom(LOwner, LRow.RootId) then Continue;
    var LReaches: Boolean:= (LRow.Kind.ClassId = 0) or AddOwnPaint(LRow.Kind.ClassId, True, AName, LLink, ATarget);
    var LHandler: Int64:= if LReaches then FEvents.FormHandler(LRow.RootId, LRow.Name, E_PAINT) else 0;
    if LHandler = 0 then Continue;
    LLink.Via:= Format(VIA, [AName, LRow.Name + DOT + E_PAINT]);
    ATarget(LLink, LHandler, False);
  end;
end;

procedure TFlowWindowing.AddPaint(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink; ALinks: TList<TFlowLink>;
  const ATarget: TFlowTarget);
var
  LOwner: Int64;
  LName: string;
begin
  Load;
  if not FEvents.IsUsed(E_PAINT) and (FPaints = nil) and not FMessages.IsHandled(WM_PAINT_KEY) then Exit;
  var LLink: TFlowLink:= ABase;
  var LIsForm: Boolean:= EndsWith(LeafOf(APainted.Kind), FORM_ENDS);
  LLink.Kind:= if LIsForm then fkForm else fkEvent;
  LLink.Confidence:= fcMedium;
  var LIsLater: Boolean:= SameText(AName, M_INVALIDATE) or FFireMonkey.ContainsKey(FScope.FileIdOf(ARoutine));
  if LIsLater then LLink.Time:= ftPosted;
  LLink.Note:= if LIsLater then NOTE_LATER else if SameText(AName, M_UPDATE) then NOTE_WAITING else NOTE_NOW;
  var LCount: Integer:= ALinks.Count;
  var LIsOpen: Boolean:= not APainted.Kind.Known;
  if not LIsOpen then
  begin
    var LClass: Int64:= APainted.Kind.ClassId;
    var LIsComponent: Boolean:= not APainted.Node.IsNull and FEvents.ComponentAt(ARoutine, APainted.Node, LOwner, LName);
    var LIsExact: Boolean:= False;
    if LIsComponent then
      for var LRow: TObjectRow in FObjects do
        LIsExact:= LIsExact or SameText(LRow.Name, LName) and FScope.DescendsFrom(LOwner, LRow.RootId);
    if (LClass = 0) or AddOwnPaint(LClass, LIsExact, AName, LLink, ATarget) then
    begin
      LLink.Via:= Format(VIA, [AName, E_PAINT]);
      var LFound: Boolean:= LIsForm and FEvents.AddFormEvent(LClass, E_PAINT, LIsExact, LLink, ALinks);
      if not LFound and not APainted.Node.IsNull then FEvents.AddEvent(ARoutine, APainted.Node, E_PAINT, LLink, ALinks);
      if APainted.Node.IsNull and not LIsForm then AddHandlersOfClass(LClass, AName, LLink, ATarget);
    end;
    if not LIsExact then AddPaintBelow(LClass, AName, LLink, ATarget);
    AddDrawn(ARoutine, APainted, AName, LLink, ATarget);
    LIsOpen:= (LClass = 0) and (MatchText(APainted.Kind.Name, ANY_CONTROL) or SameText(APainted.Kind.Name, PAINT_BOX) and not LIsComponent);
  end;
  if LIsOpen and (ALinks.Count = LCount) then AddOpenPaint(ARoutine, APainted, AName, LLink, ALinks);
end;

{ The link for a control whose class is only known at run time. }
procedure TFlowWindowing.AddOpenPaint(ARoutine: TPathRoutine; const APainted: TPainted; const AName: string; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>);
begin
  { the line about a receiver of unknown class says it already }
  if (ALinks.Count > 0) and (ALinks.Last.Confidence = fcUnknown) and (ALinks.Last.Line = ABase.Line) and (ALinks.Last.Col = ABase.Col) then Exit;
  { a dataset, a printer or a list of unknown class has Refresh and Update too: only the paint words say it is a control }
  if not APainted.Kind.Known and MatchText(AName, SHARED_NAMES) then Exit;
  var LLink: TFlowLink:= ABase;
  LLink.Confidence:= fcUnknown;
  LLink.Via:= AName;
  LLink.Note:= Format(NOTE_CONTROL, [FScope.Text(ARoutine, APainted.Node)]);
  ALinks.Add(LLink);
end;

{ The calls after which Application.OnMessage sees a message. }
procedure TFlowWindowing.AddLoop(const ACall: TPathCall; const ABase: TFlowLink; ALinks: TList<TFlowLink>);
begin
  var LLink: TFlowLink:= ABase;
  LLink.Kind:= fkEvent;
  LLink.Via:= ACall.Name;
  LLink.Confidence:= fcMedium;
  if MatchText(ACall.Name, FETCHES) then
  begin
    if not SameText(ACall.Receiver.Substring(ACall.Receiver.LastIndexOf(DOT) + 1), APPLICATION) then Exit;
    LLink.Note:= NOTE_FETCH;
  end
  else if SameText(ACall.Name, M_SHOW_MODAL) then LLink.Note:= NOTE_MODAL
  else
  begin
    if not MatchText(ACall.Name, POSTS) or not MatchText(ACall.Receiver, WINDOWS_UNITS) then Exit;
    LLink.Time:= ftPosted;
    var LIsOwnWindow: Boolean:= False;
    for var LOther: TFlowLink in ALinks do
      LIsOwnWindow:= LIsOwnWindow or (LOther.Kind = fkMessage) and (LOther.Line = ABase.Line) and (LOther.Col = ABase.Col) and
        (LOther.Confidence in [fcHigh, fcMedium]);
    if not LIsOwnWindow then LLink.Confidence:= fcLow;
    LLink.Note:= if LIsOwnWindow then NOTE_POSTED else if SameText(ACall.Name, POST_THREAD) then NOTE_POSTED_THREAD else NOTE_POSTED_OTHER;
  end;
  FEvents.AddMessageHandlers(LLink, ALinks);
end;

procedure TFlowWindowing.AddCall(ARoutine: TPathRoutine; const ACall: TPathCall; const ANode: TPathNode; const ABase: TFlowLink;
  ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LPainted: TPainted;
  LMember: TFlowMember;
begin
  { the project's own method of this name: what it calls is found there }
  if ACall.IsProperty or FLifeCycle.IsOwnMethod(ACall.TargetId) then Exit;
  if not MatchText(ACall.Name, PAINT_CALLS) then
  begin
    AddLoop(ACall, ABase, ALinks);
    Exit;
  end;
  if not PaintedAt(ARoutine, ACall, ANode.Node, LPainted) then Exit;
  if not SameText(ACall.Receiver, WORD_INHERITED) and FScope.FindMember(LPainted.Kind.ClassId, ACall.Name, LMember) and
    FLifeCycle.IsOwnMethod(LMember.Id) then Exit;
  AddPaint(ARoutine, LPainted, ACall.Name, ABase, ALinks, ATarget);
end;

procedure TFlowWindowing.AddInherited(ARoutine: TPathRoutine; const ABase: TFlowBase; ALinks: TList<TFlowLink>; const ATarget: TFlowTarget);
var
  LMember: TFlowMember;
begin
  var LName: string:= BareNameOf(ARoutine);
  if not MatchText(LName, PAINT_CALLS) then Exit;
  var LPainted: TPainted:= Default(TPainted);
  LPainted.Kind.ClassId:= FScope.ClassOf(ARoutine.Id);
  LPainted.Kind.Name:= FScope.ClassName(LPainted.Kind.ClassId);
  if (LPainted.Kind.ClassId = 0) or not IsControl(LPainted.Kind) then Exit;
  { an ancestor of the project has the method too: that one is the target }
  var LChain: TArray<Int64>:= FScope.ChainOf(LPainted.Kind.ClassId);
  if (Length(LChain) > 1) and FScope.FindMember(LChain[1], LName, LMember) and FLifeCycle.IsOwnMethod(LMember.Id) then Exit;
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(FPaths.Body(ARoutine), N_INHERITED, LNodes);
    for var LNode: TTSNode in LNodes do
      if SameText(FScope.Text(ARoutine, LNode), WORD_INHERITED) and not FPaths.IsDead(ARoutine, LNode) then
        AddPaint(ARoutine, LPainted, LName, ABase(fkEvent, LNode), ALinks, ATarget);
  finally
    LNodes.Free;
  end;
end;

end.
