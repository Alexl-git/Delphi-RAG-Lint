unit DRagLint.V300.VisualOutside;

{ dfm-control-outside-parent (2.10, category visual, ON): a control reaches past the client area of its parent, or lies wholly past it.
  Windows draws a child only inside its parent, so that part is never seen.

  THE GROWTH AXIS. A parent that becomes wider or higher with the window can show the control as soon as the user enlarges the form, so
  the side counts only when that cannot help: the parent keeps its size along the axis, or the control is tied to that side and moves with
  it. The parent is the one the form file names; for a TDBCtrlGrid that is one of its panels.

  A FRAME PLACED SMALLER than its content: the controls fit into the frame in its own file and end outside it at the size this form gives it. One
  finding, at the frame.

  WHAT COUNTS AS THE CONTROL. Of a label, static text or check box the drawn text and box, because an empty end of the control is no loss; a
  graphic control of its own kind only when it lies wholly outside, because what it draws is not known; of every other control its rectangle.

  A STACK (2.16). The VCL gives each control with alTop, alBottom, alLeft or alRight its size and puts the next one behind it, also when the parent ends
  before. The sizes of a stack are added up; one finding at the first control without room. Two stacks from opposite sides can lie over each other. When the
  frame of the parent is not known, only a stack larger than the whole parent counts.

  dfm-control-cut-at-open (2.16): the same on a side where a larger window does show the control: it is cut at the size the window opens with.

  SILENT when the parent scrolls, sizes itself, is rolled up or places its children, when a part of the layout is not known, when code moves or sizes the
  control or anything around it, for a control that covers its parent from edge to edge, and for lines, pictures and bars. }

interface

uses
  System.Generics.Collections,
  System.Types,
  DRagLint.Core.Model,
  DRagLint.V151.Api,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate;

const
  /// <summary>Rule id: a control reaches past the client area of its parent.</summary>
  RULE_OUTSIDE_PARENT = 'dfm-control-outside-parent';
  /// <summary>Rule id: a control reaches past the client area of its parent at the size the window opens with; the user can make the window larger.</summary>
  RULE_CUT_AT_OPEN = 'dfm-control-cut-at-open';
  /// <summary>Option of dfm-control-outside-parent: a button with this many pixels or fewer to the border of the window is reported too, where the frame of Windows took
  /// the room.</summary>
  OPTION_BORDER_DISTANCE = 'border_distance';

type
  /// <summary>Finds the buttons that the frame of the window takes the room from.</summary>
  IVisualWindowButtons = interface
    ['{C00180B5-1467-46C0-B3E8-B83C0A52A507}']
    /// <summary>These buttons of one form.</summary>
    /// <param name="pForm">The form with its layout calculated.</param>
    /// <param name="pLost">The pixels the room inside is narrower and lower than the form was drawn with; read only when there is a finding.</param>
    /// <returns>The findings of dfm-control-outside-parent about them; empty when there is none.</returns>
    function AtBorder(const pForm: TVisualForm; out pLost: TPoint): TArray<TVisualFinding>;
  end;

  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rule needs the ancestor forms, so it runs in lint-all only.</remarks>
  TV300VisualOutsideRules = class
  public
    /// <summary>Declares the two rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per control, on its line in the form file; one 'info' finding 'NOT RUN' when the class table is
    /// missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>The rule for one form at a time, as SimulateChange needs it.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
    /// <returns>The check. A control whose text cannot be placed is given to TVisualLook.AddNotJudged with the reason.</returns>
    class function CheckOf(const pRun: TVisualRun): IVisualCheck; static;
    /// <summary>The part of the rule about buttons at the border of a window, for form-realign.</summary>
    /// <param name="pRun">See CheckOf. One answer serves all forms: it reads the code of the project once.</param>
    /// <returns>The check.</returns>
    class function WindowButtonsOf(const pRun: TVisualRun): IVisualWindowButtons; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Report.FormTree,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Stacks,
  DRagLint.Visual.WindowSize;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  UNIT_EXTENSION = '.pas';
  SELF_NAME = 'self';
  DESIGN_SIZE = 'DesignSize';
  { a single column or row is the edge of a border }
  PIXELS_OUTSIDE = 2;
  { fewer pixels to the border of the window look like a mistake }
  BORDER_DISTANCE = 3;
  { a tab sheet whose size is assumed: the tabs stand at a side, or a value of the page control is not known }
  PAGE_DOUBT = 8;
  { the controls of a frame a message names }
  NAMES_SHOWN = 3;
  { with these Windows chooses the size of the window }
  SIZE_BY_WINDOWS: array[0..1] of string = ('poDefault', 'poDefaultSizeOnly');
  { what code can do to a member of a stack, so that the stack needs another room }
  STACK_CHANGES = [ccSize, ccPlace, ccShown, ccHanded, ccWith];
  { what code can do to a parent, so that it has another room; its text, colour and Visible are no reason }
  ROOM_CHANGES = [ccSize, ccHanded, ccWith];
  { what code can do to a control, so that it ends elsewhere }
  PLACE_CHANGES = [ccSize, ccPlace, ccHanded, ccWith];
  { the values that say where a control lies }
  PLACING: array[0..7] of string = ('Left', 'Top', 'Width', 'Height', 'ClientWidth', 'ClientHeight', 'Align', 'Anchors');
  { the third column: 1 when the size changes, 0 when only the place does }
  SQL_MOVES = 'SELECT f.path, COALESCE(r.receiver_text, ''''), LOWER(r.name_text) NOT IN (''left'', ''top'', ''parent'') FROM refs r ' +
    'JOIN files f ON f.id = r.file_id WHERE ' +
    '((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''left'', ''top'', ''width'', ''height'', ''clientwidth'', ' +
    '''clientheight'', ''boundsrect'', ''align'', ''anchors'', ''autosize'', ''parent'', ''windowstate'', ''borderstyle'')) ' +
    'OR LOWER(r.name_text) IN (''setbounds'', ''scaleby'', ''changescale'')';

type
  TOutsideCheck = class(TInterfacedObject, IVisualCheck, IVisualWindowButtons)
  strict private
    FRun: TVisualRun;
    FLook: TVisualLook; { while Look runs, else nil }
    { the unit in lower case, '|' and the component, '' for the form itself; True when code sets the size, False for the place only }
    FMoves: TDictionary<string, Boolean>;
    FFindings: TList<TVisualFinding>;
    procedure LoadMoves;
    procedure AddMove(const pPath, pReceiver: string; pSize: Boolean);
    procedure AddName(const pKey: string; pSize: Boolean);
    function MovedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pSizeOnly: Boolean): Boolean;
    function SizedByCode(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
    function PlacedByCode(const pForm: TVisualForm; const pObj: TVisualObject): string;
    procedure AddUnsure(const pObj: TVisualObject; const pWhy: string);
    procedure AddSkipped(const pObj: TVisualObject);
    function SeenPart(const pForm: TVisualForm; const pObj: TVisualObject; out pWholeOnly: Boolean): TRect;
    procedure AddFinding(const pForm: TVisualForm; const pObj: TVisualObject; const pText: string; const pRule: string = RULE_OUTSIDE_PARENT);
    function OtherSizeWhenOpen(const pForm: TVisualForm): string;
    function RuleForSide(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean; out pWhy: string): string;
    function ChangedStack(const pForm: TVisualForm; const pStack: TVisualStack): string;
    procedure AddStack(const pForm: TVisualForm; const pParent: TVisualObject; const pStack: TVisualStack; pRoom: Integer);
    procedure CheckStack(const pForm: TVisualForm; const pParent: TVisualObject; const pStack: TVisualStack; pRoom: Integer);
    procedure CheckOpposite(const pForm: TVisualForm; const pParent: TVisualObject; const pA, pB: TVisualStack; pRoom: Integer);
    procedure CheckStacks(const pForm: TVisualForm; const pParent: TVisualObject);
    procedure CheckForm(const pForm: TVisualForm);
    procedure CheckObject(const pForm: TVisualForm; const pObj: TVisualObject);
    function LostInFrame(const pForm: TVisualForm; const pObj: TVisualObject; const pOwn: TPoint): TPoint;
    procedure CheckFrame(const pForm: TVisualForm; const pFrame: TVisualObject);
    procedure CheckWindow(const pForm: TVisualForm);
    procedure CheckButton(const pForm: TVisualForm; const pWindow: TWindowSize; const pObj: TVisualObject);
  public
    constructor Create(const pRun: TVisualRun);
    function AtBorder(const pForm: TVisualForm; out pLost: TPoint): TArray<TVisualFinding>;
    destructor Destroy; override;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
    function Run: TArray<TLintFinding>;
  end;

{ ---------- which controls and parents are judged ---------- }

{ Is the place given in this form file? An object of an ancestor or a frame is reported there. }
function PlacedHere(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;

  function GivesPlace(const pOne: TVisualObject): Boolean;
  begin
    Result:= False;
    for var Prop in pOne.Props do
      if SameText(Prop.Path, pForm.Path) and MatchText(Prop.Name, PLACING) then
        Exit(True);
  end;

begin
  Result:= SameText(pObj.Path, pForm.Path) and (GivesPlace(pObj) or GivesPlace(pObj.Parent));
end;

function IsJudged(const pObj: TVisualObject): Boolean;
begin
  if (pObj.Parent = nil) or (pObj.Shown <> vsShown) or pObj.Incomplete then
    Exit(False);
  if not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit(False);
  Result:= SameText(pObj.Align, 'alNone') and (pObj.Facts.Role not in [vrBar, vrDecoration, vrPage]);
end;

{ A roll-out panel is stored closed and shows its children when the user opens it. }
function IsClosed(const pParent: TVisualObject): Boolean;
begin
  var Up:= pParent;
  while (Up <> nil) and (Up.Flag('Collapsed') <> vaYes) do
    Up:= Up.Parent;
  Result:= Up <> nil;
end;

{ A page whose size is calculated is at least as large as a child that Align fits into it. }
function AreaOf(const pParent: TVisualObject): TRect;
begin
  Result:= pParent.Client.Rect;
  if pParent.Height.Origin <> voAssumed then
    Exit;
  for var Child in pParent.Children do
    if Child.Bounds.Known and MatchText(Child.Align, ['alClient', 'alTop', 'alBottom', 'alLeft', 'alRight']) then
    begin
      Result.Right:= Max(Result.Right, Child.Bounds.Rect.Right);
      Result.Bottom:= Max(Result.Bottom, Child.Bounds.Rect.Bottom);
    end;
end;

{ A parent that lets its children stand where the file or Align puts them, without scroll bars. }
function KeepsPlaces(const pParent: TVisualObject): Boolean;
begin
  Result:= (pParent.Facts.Role in [vrForm, vrPanel, vrGroup, vrPage, vrRepeater]) and not pParent.Scrolls and not pParent.Incomplete and
    (pParent.Flag('AutoSize') <> vaYes) and not IsClosed(pParent);
end;

{ .. and whose edge is known. }
function CutsChildren(const pParent: TVisualObject): Boolean;
begin
  Result:= KeepsPlaces(pParent) and pParent.Client.Known and not pParent.Client.Rect.IsEmpty;
end;

{ Where the parent ends at the latest: with a frame that is not known somewhere inside its own size. }
function RoomOf(const pParent: TVisualObject): TRect;
begin
  if pParent.Client.Known then
    Exit(AreaOf(pParent));
  Result:= if pParent.Bounds.Known and (pParent.Height.Origin <> voAssumed) then Rect(0, 0, pParent.Bounds.Rect.Width, pParent.Bounds.Rect.Height) else TRect.Empty;
end;

{ A control that is tied to the right or bottom keeps its distance from the parent of the time it was drawn, which DesignSize stores. With
  another size of the parent it lies elsewhere than the file says. }
function StaysWhereStored(const pObj: TVisualObject): Boolean;
begin
  Result:= True;
  if (pObj.Anchors = [anLeft, anTop]) or not pObj.Parent.Has(DESIGN_SIZE) then
    Exit;
  var Size: TPoint;
  var Area:= pObj.Parent.Client.Rect;
  Result:= pObj.Parent.DesignSize(Size) and (Size.X = Area.Width) and (Size.Y = Area.Height);
end;
{ ---------- code ---------- }

constructor TOutsideCheck.Create(const pRun: TVisualRun);
begin
  inherited Create;
  FFindings:= TList<TVisualFinding>.Create;
  FMoves:= TDictionary<string, Boolean>.Create;
  FRun:= pRun;
  LoadMoves;
end;

destructor TOutsideCheck.Destroy;
begin
  FMoves.Free;
  FFindings.Free;
  inherited;
end;

procedure TOutsideCheck.LoadMoves;
begin
  var Index:= TIndexReader.Create(FRun.Project.Store);
  try
    if not Index.Ready then
      Exit;
    var Query:= Index.Open(SQL_MOVES, []);
    try
      while not Query.Eof do
      begin
        AddMove(LowerCase(Query.Fields[0].AsString), LowerCase(Query.Fields[1].AsString), Query.Fields[2].AsInteger <> 0);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  finally
    Index.Free;
  end;
end;

procedure TOutsideCheck.AddName(const pKey: string; pSize: Boolean);
begin
  var Known: Boolean;
  if not FMoves.TryGetValue(pKey, Known) then
    Known:= False;
  FMoves.AddOrSetValue(pKey, Known or pSize);
end;

{ `Panel1.Width:= ..` moves panel1 of the form beside the unit; `Form2.Panel1.Width:= ..` moves a panel1 of any form. Without a receiver it is
  the form itself. }
procedure TOutsideCheck.AddMove(const pPath, pReceiver: string; pSize: Boolean);
begin
  if pReceiver = '' then
  begin
    AddName(pPath + '|', pSize);
    Exit;
  end;
  var Before:= False;
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= Part.Trim;
    if Name = SELF_NAME then
      Name:= '';
    AddName(pPath + '|' + Name, pSize);
    if Before then
      AddName('|' + Name, pSize);
    Before:= Name <> '';
  end;
end;

function TOutsideCheck.MovedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pSizeOnly: Boolean): Boolean;

  function Moves(const pKey: string): Boolean;
  begin
    var Size: Boolean;
    Result:= FMoves.TryGetValue(pKey, Size) and (Size or not pSizeOnly);
  end;

begin
  var Name:= LowerCase(pObj.ObjName);
  Result:= Moves(LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION)) + '|' + Name) or (Name <> '') and Moves('|' + Name) or
    (pObj.Parent = nil) and Moves(LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION)) + '|');
  if not Result then
    for var Prop in pObj.Props do
      if Moves(LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION)) + '|' + (if pObj.Parent = nil then '' else Name)) then
        Exit(True);
end;

{ Does the size of the parent follow that of the control around it? }
function Follows(const pObj: TVisualObject; pWide: Boolean): Boolean;
begin
  if SameText(pObj.Align, 'alNone') then
    Result:= if pWide then [anLeft, anRight] <= pObj.Anchors else [anTop, anBottom] <= pObj.Anchors
  else
    Result:= if pWide then not MatchText(pObj.Align, ['alLeft', 'alRight']) else not MatchText(pObj.Align, ['alTop', 'alBottom']);
end;

{ Can code make the parent larger, by its own size or by that of a control it follows? '' or the reason. }
function TOutsideCheck.SizedByCode(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
begin
  Result:= '';
  if pParent.Parent <> nil then
    Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pParent, ROOM_CHANGES));
  if Result <> '' then
    Exit(Result + ' (' + pParent.ObjName + ')');
  var Up:= pParent;
  while Up <> nil do
  begin
    if MovedInCode(pForm, Up, True) then
      Exit(if Up.Parent = nil then 'code sets the size of the form' else 'code sets the size of ' + Up.ObjName);
    Up:= if Follows(Up, pWide) then Up.Parent else nil;
  end;
end;

{ Can code put the control elsewhere? A new text or font changes only what is as large as its text. '' or the reason. }
function TOutsideCheck.PlacedByCode(const pForm: TVisualForm; const pObj: TVisualObject): string;
begin
  var Wanted: TCodeChanges:= PLACE_CHANGES;
  if pObj.Facts.Role in [vrLabel, vrStaticText, vrDataText, vrCheck, vrGraphic, vrUnknown] then
    Wanted:= Wanted + [ccText, ccFont];
  Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, Wanted));
  if (Result = '') and MovedInCode(pForm, pObj, False) then
    Result:= 'code moves it';
end;

{ For form-check: no finding although the form file says that the control ends outside. }
procedure TOutsideCheck.AddUnsure(const pObj: TVisualObject; const pWhy: string);
begin
  if FLook <> nil then
    FLook.AddNotJudged(RULE_OUTSIDE_PARENT, pObj, 'by the numbers in the form file it ends outside its parent, but ' + pWhy);
end;
{ ---------- the check ---------- }

function NameOf(const pObj: TVisualObject): string;
begin
  Result:= Format('%s (%s)', [if pObj.Key <> '' then pObj.Key else if pObj.ObjName <> '' then pObj.ObjName else 'control', pObj.ClsName]);
end;

{ The part of the control the user is to see. pWholeOnly: the text or the picture is not known, so only a control that lies wholly outside is sure. }
function TOutsideCheck.SeenPart(const pForm: TVisualForm; const pObj: TVisualObject; out pWholeOnly: Boolean): TRect;
begin
  pWholeOnly:= pObj.Facts.Role = vrGraphic;
  Result:= pObj.Bounds.Rect;
  if pObj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrCheck] then
    Exit;
  var Place:= FRun.PlaceOf(pForm, pObj);
  pWholeOnly:= not Place.Known;
  if pWholeOnly then
  begin
    if FLook <> nil then
      FLook.AddNotJudged(RULE_OUTSIDE_PARENT, pObj, Place.Why);
    Exit;
  end;
  Result:= TRect.Intersect(Place.Ink, Place.Bounds);
  if Place.AutoSize then { the designer measured it too; a font that is larger here only does not count }
    Result:= TRect.Intersect(Result, pObj.Bounds.Rect);
  if pObj.Facts.Role = vrCheck then { the box stands at the left, or at the right with taLeftJustify }
    if SameText(pObj.Text('Alignment'), 'taLeftJustify') then
      Result.Right:= Place.Bounds.Right
    else
      Result.Left:= Place.Bounds.Left;
end;

{ ---------- a window with less room than it was drawn with ---------- }

{ What happens to a control past the border: the form shows scroll bars for one that stands on it and is not tied, when it scrolls. }
function LossText(const pWindow: TWindowSize; const pObj: TVisualObject): string;
begin
  if (pObj.Parent.Parent <> nil) or (pObj.Anchors <> [anLeft, anTop]) or (pWindow.AutoScroll = vaNo) then
    Exit('is cut off when the window opens');
  Result:= if pWindow.AutoScroll = vaYes then 'makes the window open with scroll bars' else 'is cut off when the window opens, or an old Delphi shows scroll bars';
end;

procedure TOutsideCheck.CheckButton(const pForm: TVisualForm; const pWindow: TWindowSize; const pObj: TVisualObject);
const
  SIDES: array[TWindowSide] of string = ('right', 'bottom');
begin
  var Near:= StrToIntDef(FRun.Project.Cfg.RuleParam(RULE_OUTSIDE_PARENT, OPTION_BORDER_DISTANCE, ''), BORDER_DISTANCE);
  var Cut: TArray<string>:= [];
  var Close: TArray<string>:= [];
  for var Side:= Low(TWindowSide) to High(TWindowSide) do
  begin
    var Free: Integer;
    if not pWindow.RoomAt(pObj, Side, Free) then
      Continue;
    if Free < 0 then
      Cut:= Cut + [Format('%d px past the %s edge', [-Free, SIDES[Side]])]
    else if Free <= Near then
      Close:= Close + [Format('%d px from the %s edge', [Free, SIDES[Side]])];
  end;
  if (Cut = nil) and (Close = nil) then
    Exit;
  if FRun.ChangedInCode(pForm, pObj) or MovedInCode(pForm, pObj, False) or (SizedByCode(pForm, pObj.Parent, True) + SizedByCode(pForm, pObj.Parent, False) <> '') then
    Exit;
  var Lost:= pWindow.Lost;
  AddFinding(pForm, pObj, Format('%s %s: %s of %s. The file stores the outer size, %d x %d px, of which Windows 10 and 11 leave %d x %d px inside: %s%d px less in width and %d px less in height ' +
    'than %s. Make Width and Height so much larger, as drag-lint form-realign does, or store ClientWidth and ClientHeight.',
    [NameOf(pObj), if Cut <> nil then LossText(pWindow, pObj) else 'is too close to the border when the window opens', string.Join(' and ', Cut + Close), NameOf(pObj.Parent),
    pWindow.Outer.X, pWindow.Outer.Y, pWindow.Inside.X, pWindow.Inside.Y, if pWindow.DrawnStored then '' else 'up to ', Lost.X, Lost.Y, if pWindow.DrawnStored then 'the form was drawn with' else 'Windows XP left']));
end;

procedure TOutsideCheck.CheckWindow(const pForm: TVisualForm);
begin
  var Window:= TWindowSize.OfForm(pForm);
  if not Window.Known then
    Exit;
  for var Obj in pForm.Objects do
    if (Obj.Facts.Role = vrButton) and IsJudged(Obj) and PlacedHere(pForm, Obj) and not IsClosed(Obj.Parent) then
      CheckButton(pForm, Window, Obj);
end;

procedure TOutsideCheck.CheckForm(const pForm: TVisualForm);
begin
  CheckWindow(pForm);
  for var Obj in pForm.Objects do
  begin
    if IsJudged(Obj) and KeepsPlaces(Obj.Parent) and not RoomOf(Obj.Parent).IsEmpty and PlacedHere(pForm, Obj) then
      CheckObject(pForm, Obj)
    else if (FLook <> nil) and (Obj.Parent <> nil) and PlacedHere(pForm, Obj) then
      AddSkipped(Obj);
    if (Obj.Children.Count > 0) and (Obj.Shown = vsShown) and (Obj.Facts.Role <> vrRepeater) and KeepsPlaces(Obj) then
      CheckStacks(pForm, Obj);
    { a parent of the role layout gives the frame another size, or takes the panels out of it as TFDGUIxFormsPanelTree does }
    if (Obj.Parent <> nil) and (Obj.Parent.Facts.Role <> vrLayout) and SameText(Obj.Kind, 'inline') and CutsChildren(Obj) then
      CheckFrame(pForm, Obj);
  end;
end;

procedure TOutsideCheck.AddFinding(const pForm: TVisualForm; const pObj: TVisualObject; const pText: string; const pRule: string);
begin
  FFindings.Add(TVisualFinding.Make(pRule, pForm, pObj, pText));
end;

{ Why the window opens with another size than that of the file; '' when it opens as stored. }
function TOutsideCheck.OtherSizeWhenOpen(const pForm: TVisualForm): string;
begin
  var Root:= pForm.Root;
  if pForm.RootKind <> rkForm then
    Result:= 'the form around the frame gives it its size'
  else if not MatchText(Root.Text('WindowState'), ['', 'wsNormal']) then
    Result:= 'the window opens with ' + Root.Text('WindowState')
  else if MatchText(Root.Text('Position'), SIZE_BY_WINDOWS) then
    Result:= 'Windows chooses the size of the window'
  else if MovedInCode(pForm, Root, False) then
    Result:= 'code sets the size of the form or puts it into another control'
  else
    Result:= '';
end;

{ Does a container around it give it its size on one axis? '' or the reason. A splitter with two panes (TRzSplitter) does so on the axis it splits; on the other one
  each pane is as large as the splitter. }
function SizedAround(const pObj: TVisualObject; pWide: Boolean): string;
begin
  var Up:= pObj;
  while Up.Parent <> nil do
  begin
    var Around:= Up.Parent;
    if Around.Facts.Role = vrLayout then
    begin
      if not ContainsText(Around.ClsName, 'Splitter') or (SameText(Around.Text('Orientation'), 'orVertical') <> pWide) then
        Exit(Around.ClsName + ' gives ' + Up.ObjName + ' its size');
    end
    else if not Follows(Up, pWide) then
      Exit('');
    Up:= Around;
  end;
  Result:= '';
end;

{ The rule for a control that needs more room on one axis; '' and the reason when it cannot be said that the room is missing. }
function TOutsideCheck.RuleForSide(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean; out pWhy: string): string;
begin
  var Grows:= if pWide then pParent.GrowsWide else pParent.GrowsHigh;
  pWhy:= SizedByCode(pForm, pParent, pWide);
  if (pWhy = '') and (Grows <> vaNo) then
    pWhy:= OtherSizeWhenOpen(pForm);
  if (pWhy = '') and (Grows = vaNotKnown) then
    pWhy:= SizedAround(pParent, pWide);
  if pWhy <> '' then
    Exit('');
  Result:= if Grows = vaNo then RULE_OUTSIDE_PARENT else RULE_CUT_AT_OPEN;
end;

{ ---------- stacks of controls with Align ---------- }

const
  STACK_EDGES: array[TStackSide] of string = ('bottom', 'top', 'right', 'left');

{ What code does to a member; '' when it does nothing to the room of the stack. }
function TOutsideCheck.ChangedStack(const pForm: TVisualForm; const pStack: TVisualStack): string;
begin
  Result:= '';
  for var Member in pStack.Members do
  begin
    Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, Member.Obj, STACK_CHANGES));
    if (Result = '') and MovedInCode(pForm, Member.Obj, False) then
      Result:= 'code moves it';
    if Result <> '' then
      Exit(Format('of the stack it is in %s: %s', [Member.Obj.ObjName, Result]));
  end;
end;

{ `Panel1 (TPanel), client area 100 x 50 px`, for a frame that is not known the size with it. }
function AreaText(const pParent: TVisualObject): string;
begin
  Result:= NameOf(pParent) + (if pParent.Client.Known then Format(', client area %d x %d px', [pParent.Client.Rect.Width, pParent.Client.Rect.Height])
    else Format(', %d x %d px with its frame', [pParent.Bounds.Rect.Width, pParent.Bounds.Rect.Height]));
end;

const
  GROWTH_NOT_KNOWN = ' Whether a larger window shows it is not known.';

{ The same for a control at a fixed place, whose parent can be one panel of a grid or a page with a calculated size. }
function PlaceText(const pParent: TVisualObject; const pArea: TRect): string;
begin
  if not pParent.Client.Known then
    Exit(AreaText(pParent));
  Result:= Format('%s, %s %d x %d px', [NameOf(pParent), if pParent.Facts.Role = vrRepeater then 'one panel' else if pParent.Height.Origin = voAssumed then 'client area about'
    else 'client area', pArea.Width, pArea.Height]);
end;

function EndOf(const pRule: string; const pParent: TVisualObject; pDown: Boolean): string;
begin
  Result:= if pRule = RULE_CUT_AT_OPEN then
      if (if pDown then pParent.GrowsHigh else pParent.GrowsWide) = vaNotKnown then GROWTH_NOT_KNOWN else ' The user sees that part only after making the window larger.'
    else Format(' That part is never seen, the parent does not become %s with the window.', [if pDown then 'higher' else 'wider']);
end;

procedure TOutsideCheck.AddStack(const pForm: TVisualForm; const pParent: TVisualObject; const pStack: TVisualStack; pRoom: Integer);
begin
  var First: TVisualObject:= nil;
  var Text:= '';
  var Below: TArray<string>:= nil;
  var Away:= False;
  var Least:= if pStack.AtLeast then 'at least ' else '';
  for var I:= 0 to High(pStack.Members) do
  begin
    var Member:= pStack.Members[I];
    var Lost:= Member.Last - pRoom;
    if (Lost < PIXELS_OUTSIDE) or (Member.Obj.Facts.Role in [vrBar, vrDecoration]) or not pStack.LosesContent(I, Lost) then
      Continue;
    if First <> nil then
    begin
      Below:= Below + [Member.Obj.ObjName];
      Continue;
    end;
    First:= Member.Obj;
    Away:= Member.First >= pRoom;
    Text:= if Away then Format('%s lies wholly outside its parent %s', [NameOf(First), AreaText(pParent)])
      else Format('%s reaches %s%d px past the %s edge of its parent %s', [NameOf(First), Least, Lost, STACK_EDGES[pStack.Side], AreaText(pParent)]);
  end;
  if (First = nil) or not PlacedHere(pForm, First) then
    Exit;
  var Why: string;
  var Rule:= RuleForSide(pForm, pParent, not (pStack.Side in STACKS_DOWN), Why);
  if Why = '' then
    Why:= ChangedStack(pForm, pStack);
  if Why <> '' then
  begin
    AddUnsure(First, Why);
    Exit;
  end;
  if Below <> nil then
  begin
    var Names:= string.Join(', ', Below);
    var One: Boolean:= Length(Below) = 1;
    Text:= Text + (if Away then Format(', and so %s %s', [if One then 'does' else 'do', Names]) else Format(', and %s %s wholly outside', [Names, if One then 'lies' else 'lie']));
  end;
  if Rule = RULE_CUT_AT_OPEN then
    Text:= Text + ', when the window opens';
  AddFinding(pForm, First, Text + Format('. The controls with Align = %s in it need %s%d px.', [STACK_ALIGNS[pStack.Side], Least, pStack.Need]) +
    EndOf(Rule, pParent, pStack.Side in STACKS_DOWN), Rule);
end;

procedure TOutsideCheck.CheckStack(const pForm: TVisualForm; const pParent: TVisualObject; const pStack: TVisualStack; pRoom: Integer);
begin
  if pStack.Need - pRoom >= PIXELS_OUTSIDE then
    AddStack(pForm, pParent, pStack, pRoom);
end;

{ Both stacks have room, but not together: their last controls lie over each other. }
procedure TOutsideCheck.CheckOpposite(const pForm: TVisualForm; const pParent: TVisualObject; const pA, pB: TVisualStack; pRoom: Integer);
begin
  if (pA.Members = nil) or (pB.Members = nil) or (Max(pA.Need, pB.Need) > pRoom) then
    Exit;
  var Lost:= pA.Need + pB.Need - pRoom;
  var Down: Boolean:= pA.Side in STACKS_DOWN;
  var LastA:= High(pA.Members);
  var LastB:= High(pB.Members);
  var A:= pA.Members[LastA].Obj;
  var B:= pB.Members[LastB].Obj;
  if (Lost < PIXELS_OUTSIDE) or not pA.LosesContent(LastA, Lost) or not pB.LosesContent(LastB, Lost) or not (PlacedHere(pForm, A) or PlacedHere(pForm, B)) then
    Exit;
  var Why: string;
  var Rule:= RuleForSide(pForm, pParent, not Down, Why);
  if Why = '' then
    Why:= ChangedStack(pForm, pA);
  if Why = '' then
    Why:= ChangedStack(pForm, pB);
  if Why <> '' then
  begin
    AddUnsure(A, Why);
    Exit;
  end;
  AddFinding(pForm, A, Format('%s and %s lie %s%d px over each other in their parent %s%s. The controls with Align = %s and %s in it need %d px.', [NameOf(A), NameOf(B),
    if pA.AtLeast or pB.AtLeast then 'at least ' else '', Lost, AreaText(pParent), if Rule = RULE_CUT_AT_OPEN then ', when the window opens' else '',
    STACK_ALIGNS[pA.Side], STACK_ALIGNS[pB.Side], pA.Need + pB.Need]) + EndOf(Rule, pParent, Down), Rule);
end;

procedure TOutsideCheck.CheckStacks(const pForm: TVisualForm; const pParent: TVisualObject);
begin
  if not pParent.Bounds.Known or (pParent.Height.Origin = voAssumed) then
    Exit;
  var Area:= if pParent.Client.Known then pParent.Client.Rect else pParent.Bounds.Rect;
  if Area.IsEmpty then
    Exit;
  var Stacks: array[TStackSide] of TVisualStack;
  for var Side:= Low(TStackSide) to High(TStackSide) do
  begin
    Stacks[Side]:= TVisualStack.At(pParent, Side);
    CheckStack(pForm, pParent, Stacks[Side], if Side in STACKS_DOWN then Area.Height else Area.Width);
  end;
  CheckOpposite(pForm, pParent, Stacks[ssTop], Stacks[ssBottom], Area.Height);
  CheckOpposite(pForm, pParent, Stacks[ssLeft], Stacks[ssRight], Area.Width);
end;

{ ---------- a control at a fixed place ---------- }

procedure TOutsideCheck.CheckObject(const pForm: TVisualForm; const pObj: TVisualObject);
var
  Sides, Opening: TArray<string>;
  Wide, Tall, Wholly, Away, Open: Boolean;
  Doubt: Integer;
  Unsure, Least: string;

  { pTied: the control keeps its distance from this side, so a larger parent does not show it }
  procedure Look(pLost, pSize, pDoubt: Integer; pTied, pWide: Boolean; const pSide: string);
  begin
    if pLost - pDoubt < PIXELS_OUTSIDE then
      Exit;
    var Why:= '';
    var Rule:= if pTied then RULE_OUTSIDE_PARENT else RuleForSide(pForm, pObj.Parent, pWide, Why);
    if Why <> '' then
      Unsure:= Why;
    if Rule = RULE_CUT_AT_OPEN then
    begin
      Open:= Open or ((if pWide then pObj.Parent.GrowsWide else pObj.Parent.GrowsHigh) = vaNotKnown);
      Opening:= Opening + [Format('%s%d px past the %s edge', [Least, pLost, pSide])];
      Away:= Away or (pLost - pDoubt >= pSize);
    end;
    if Rule <> RULE_OUTSIDE_PARENT then
      Exit;
    Sides:= Sides + [Format('%s%d px past the %s edge', [Least, pLost, pSide])];
    Wholly:= Wholly or (pLost - pDoubt >= pSize);
    Wide:= Wide or not pTied and pWide;
    Tall:= Tall or not pTied and not pWide;
  end;

begin
  var WholeOnly: Boolean;
  var Part:= SeenPart(pForm, pObj, WholeOnly);
  if Part.IsEmpty then
    Exit;
  var Parent:= pObj.Parent;
  var Area:= RoomOf(Parent);
  Least:= if Parent.Client.Known then '' else 'at least ';
  Doubt:= if Parent.Height.Origin = voAssumed then PAGE_DOUBT else 0;
  Sides:= [];
  Opening:= [];
  Wide:= False;
  Tall:= False;
  Wholly:= False;
  Away:= False;
  Open:= False;
  Unsure:= '';
  { larger than its parent on both sides: a border cut off on purpose, such as a combo box in a small panel }
  if (Part.Left <= -PIXELS_OUTSIDE) and (Part.Right >= Area.Right + Doubt + PIXELS_OUTSIDE) or
    (Part.Top <= -PIXELS_OUTSIDE) and (Part.Bottom >= Area.Bottom + Doubt + PIXELS_OUTSIDE) then
    Exit;
  Look(-Part.Left, Part.Width, 0, anLeft in pObj.Anchors, True, 'left');
  Look(-Part.Top, Part.Height, 0, anTop in pObj.Anchors, False, 'top');
  Look(Part.Right - Area.Right, Part.Width, Doubt, anRight in pObj.Anchors, True, 'right');
  Look(Part.Bottom - Area.Bottom, Part.Height, Doubt, anBottom in pObj.Anchors, False, 'bottom');
  if (Sides = nil) and (Opening = nil) and (Unsure = '') then
    Exit;
  if (Sides <> nil) or (Opening <> nil) then
    Unsure:= if WholeOnly and not (if Sides = nil then Away else Wholly) then 'what it draws there is not known'
      else if not StaysWhereStored(pObj) then 'it is tied to the right or bottom, and the parent had another size when it was drawn' else PlacedByCode(pForm, pObj);
  if Unsure <> '' then
  begin
    AddUnsure(pObj, Unsure);
    Exit;
  end;
  var Around:= PlaceText(Parent, Area);
  if Sides = nil then
  begin
    AddFinding(pForm, pObj, Format('%s %s its parent %s, when the window opens.%s', [NameOf(pObj), if Away then 'lies wholly outside' else 'reaches ' + string.Join(' and ', Opening) + ' of',
      Around, if Open then GROWTH_NOT_KNOWN else Format(' The user sees %s only after making the window larger.', [if Away then 'it' else 'that part'])]), RULE_CUT_AT_OPEN);
    Exit;
  end;
  var Text:= if Wholly then Format('%s lies wholly outside its parent %s: Left = %d, Top = %d. The user never sees it', [NameOf(pObj), Around,
      pObj.Left.Value, pObj.Top.Value])
    else Format('%s reaches %s of its parent %s. That part is never seen', [NameOf(pObj), string.Join(' and ', Sides), Around]);
  if Wide or Tall then
    Text:= Text + Format(', the parent does not become %s with the window',
      [if Wide and Tall then 'wider or higher' else if Wide then 'wider' else 'higher']);
  AddFinding(pForm, pObj, Text + '.');
end;

{ Why a control that the check does not look at can be cut all the same; '' when its place is no question. }
function WhySkipped(const pObj: TVisualObject): string;
begin
  var Parent:= pObj.Parent;
  if pObj.Shown in [vsNotVisible, vsPageNotVisible, vsInsideHidden] then
    Exit(pObj.WhyNotShown);
  if pObj.Incomplete or Parent.Incomplete then
    Exit('the form or frame it comes from was not found');
  if Parent.Facts.Role = vrLayout then
    Exit(Parent.ClsName + ' places its controls itself');
  if IsClosed(Parent) then
    Exit('a container around it is stored rolled up');
  Result:= if KeepsPlaces(Parent) then '' else 'how much room ' + Parent.ClsName + ' has inside is not known';
end;

{ A control outside its parent by the stored numbers, which IsJudged or CutsChildren leave out. A parent that scrolls or takes the size of its controls has room. }
procedure TOutsideCheck.AddSkipped(const pObj: TVisualObject);
begin
  var Parent:= pObj.Parent;
  if (pObj.Shown in [vsNoControl, vsReport]) or (pObj.Facts.Role in [vrBar, vrDecoration, vrPage]) or not MatchText(pObj.Align, ['', 'alNone']) or Parent.Scrolls or
    (Parent.Flag('AutoSize') = vaYes) then
    Exit;
  var Area:= RoomOf(Parent);
  if Area.IsEmpty or not (pObj.Left.Known and pObj.Top.Known) then
    Exit;
  var Right:= pObj.Left.Value + (if pObj.Width.Known then pObj.Width.Value else 0);
  var Bottom:= pObj.Top.Value + (if pObj.Height.Known then pObj.Height.Value else 0);
  if Max(Right - Area.Right, Bottom - Area.Bottom) < PIXELS_OUTSIDE then
    Exit;
  var Why:= WhySkipped(pObj);
  if (Why = '') and not pObj.Bounds.Known then
    Why:= pObj.Bounds.Why;
  if Why <> '' then
    AddUnsure(pObj, Why);
end;

{ The size a frame has in its own file; False when the size on this form is not given here or that file is not among the forms. }
function OwnSizeOf(const pTree: TFormTree; const pForm: TVisualForm; const pFrame: TVisualObject; out pSize: TPoint): Boolean;

  function SizeIn(const pFile: TFormFile; const pName: string; out pValue: Integer): Boolean;
  begin
    Result:= TryStrToInt(pFile.Value(0, pName), pValue) or TryStrToInt(pFile.Value(0, 'Client' + pName), pValue);
  end;

begin
  Result:= False;
  pSize:= TPoint.Zero;
  var Width, Height: TVisualProp;
  if not (pFrame.Find('Width', Width) and pFrame.Find('Height', Height)) or not SameText(Width.Path, pForm.Path) or not SameText(Height.Path, pForm.Path) then
    Exit;
  var Here:= pTree.FormOf(pForm.Path);
  if Here <> nil then
    for var I:= 0 to High(Here.Keys) do
      if SameText(Here.Keys[I], pFrame.Key) and (Here.Sources[I] <> nil) then
        Exit(SizeIn(Here.Sources[I], 'Width', pSize.X) and SizeIn(Here.Sources[I], 'Height', pSize.Y));
end;

{ The pixels of a control past the right and bottom edge of the frame that are inside at the size of its own file; 0 = none. }
function TOutsideCheck.LostInFrame(const pForm: TVisualForm; const pObj: TVisualObject; const pOwn: TPoint): TPoint;
begin
  Result:= TPoint.Zero;
  var WholeOnly: Boolean;
  if not IsJudged(pObj) or SameText(pObj.Path, pForm.Path) then { mentioned here: judged as a control of this form }
    Exit;
  var Part:= SeenPart(pForm, pObj, WholeOnly);
  if WholeOnly or Part.IsEmpty or FRun.ChangedInCode(pForm, pObj) or MovedInCode(pForm, pObj, False) then
    Exit;
  var Area:= pObj.Parent.Client.Rect;
  if (anRight not in pObj.Anchors) and (Part.Right <= pOwn.X) then
    Result.X:= Max(0, Part.Right - Area.Right);
  if (anBottom not in pObj.Anchors) and (Part.Bottom <= pOwn.Y) then
    Result.Y:= Max(0, Part.Bottom - Area.Bottom);
end;

procedure TOutsideCheck.CheckFrame(const pForm: TVisualForm; const pFrame: TVisualObject);
begin
  var Own: TPoint;
  if (pFrame.Shown <> vsShown) or not OwnSizeOf(FRun.Tree, pForm, pFrame, Own) then
    Exit;
  var Area:= pFrame.Client.Rect;
  var Wide: Boolean:= (Own.X - Area.Width >= PIXELS_OUTSIDE) and (pFrame.GrowsWide = vaNo) and (SizedByCode(pForm, pFrame, True) = '');
  var High: Boolean:= (Own.Y - Area.Height >= PIXELS_OUTSIDE) and (pFrame.GrowsHigh = vaNo) and (SizedByCode(pForm, pFrame, False) = '');
  if not (Wide or High) then
    Exit;
  var Names: TArray<string>:= nil;
  var Most:= TPoint.Zero;
  for var Child in pFrame.Children do
  begin
    var Lost:= LostInFrame(pForm, Child, Own);
    if not (Wide and (Lost.X >= PIXELS_OUTSIDE) or High and (Lost.Y >= PIXELS_OUTSIDE)) then
      Continue;
    Names:= Names + [Child.ObjName];
    if Wide then
      Most.X:= Max(Most.X, Lost.X);
    if High then
      Most.Y:= Max(Most.Y, Lost.Y);
  end;
  if Names = nil then
    Exit;
  var Sides: TArray<string>:= nil;
  if Most.X >= PIXELS_OUTSIDE then
    Sides:= Sides + [Format('%d px past the right edge', [Most.X])];
  if Most.Y >= PIXELS_OUTSIDE then
    Sides:= Sides + [Format('%d px past the bottom edge', [Most.Y])];
  AddFinding(pForm, pFrame, Format('%s is %d x %d px here and %d x %d px in its own file: %s of it %s up to %s. That part is never seen.', [NameOf(pFrame),
    Area.Width, Area.Height, Own.X, Own.Y, string.Join(', ', Copy(Names, 0, NAMES_SHOWN)) + (if Length(Names) > NAMES_SHOWN then Format(' and %d more', [Length(Names) -
    NAMES_SHOWN]) else ''), if Length(Names) = 1 then 'reaches' else 'reach', string.Join(' and ', Sides)]));
end;

function TOutsideCheck.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  FRun.ForEachLoaded(CheckForm);
  for var Found in FFindings do
  begin
    var Finding:= Default(TLintFinding);
    Finding.RuleId:= Found.Rule;
    Finding.Severity:= HINT;
    Finding.FilePath:= Found.Path;
    Finding.StartLine:= Found.Line;
    Finding.StartCol:= 1;
    Finding.EndLine:= Found.Line;
    Finding.EndCol:= 1;
    Finding.Message:= Found.Text;
    Result:= Result + [Finding];
  end;
end;

procedure TOutsideCheck.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  FFindings.Clear;
  FLook:= pLook;
  try
    CheckForm(pForm);
    pLook.Findings.AddRange(FFindings);
  finally
    FLook:= nil;
  end;
end;

class function TV300VisualOutsideRules.CheckOf(const pRun: TVisualRun): IVisualCheck;
begin
  Result:= TOutsideCheck.Create(pRun);
end;

function TOutsideCheck.AtBorder(const pForm: TVisualForm; out pLost: TPoint): TArray<TVisualFinding>;
begin
  pLost:= TWindowSize.OfForm(pForm).Lost;
  FFindings.Clear;
  CheckWindow(pForm);
  Result:= FFindings.ToArray;
  FFindings.Clear;
end;

class function TV300VisualOutsideRules.WindowButtonsOf(const pRun: TVisualRun): IVisualWindowButtons;
begin
  Result:= TOutsideCheck.Create(pRun);
end;

class procedure TV300VisualOutsideRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  var Option:= Default(TRuleParam);
  Option.Name:= OPTION_BORDER_DISTANCE;
  Option.ParamType:= 'int';
  ADecls.Add(V151Rule(RULE_OUTSIDE_PARENT, CATEGORY_VISUAL, HINT, 'A control reaches past the edge of its parent, or lies wholly outside it, on a side where the ' +
    'parent does not grow with the window, so the user never sees that part, or a button does since the window frame of Windows 10 takes more room; lint-all only', True, [Option]));
  ADecls.Add(V151Rule(RULE_CUT_AT_OPEN, CATEGORY_VISUAL, HINT, 'A control ends outside its parent at the size the window opens with, so the user sees all of it only after making ' +
    'the window larger; lint-all only', True));
end;

class function TV300VisualOutsideRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if not (ACtx.Wants(RULE_OUTSIDE_PARENT) or ACtx.Wants(RULE_CUT_AT_OPEN)) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Hold:= TVisualSharing.Take(ACtx);
    var Check:= TOutsideCheck.Create(Hold.Run);
    try
      for var Finding in Check.Run do
        if ACtx.Wants(Finding.RuleId) then
          Result:= Result + [Finding];
    finally
      Check.Free;
    end;
  except
    on E: EVisualClassTable do
      Result:= NotRunFinding(ACtx.Store, RULE_OUTSIDE_PARENT, 'the table of control classes: ' + E.Message);
  end;
end;

end.