unit DRagLint.Refactor.FormRealign;

{ drag-lint 2.10 -- Form Check, lane FORM-V14: the plan of `form-realign`: gives a text that is cut, or a label that runs under its
  field, the room it needs. Nothing is read or written here: the model of a form goes in, a list of new numbers comes out.

  THE MOVES, in the order they are tried.
    1. Free room. The control becomes larger when the strip beside it is empty.
    2. Shift. Every sibling that starts at or behind a line moves away from it by the missing amount. What moves keeps its places
       among itself, and so does what stays; no control may lie across the line. So no new overlap can come from it.
    3. Column. The line of move 2 is put before all controls that start within 2 pixels of the nearest one.
    4. Frame. What moved does not fit any more: the group box, the panel or the panel of a TDBCtrlGrid around it becomes larger, by the
       same moves one level up. The form itself only grows up to a limit the user gives.

  A CONTROL TIED TO THE EDGE IT PASSES (2.20), Anchors right or bottom. It is pulled in: tied to both edges it becomes smaller by at most a quarter, else it moves. When
  that does not work the container grows and the control stays where the file says.

  THE SECOND PASS (2.13). What the moves above refuse because a label has an AnchorX or AnchorY, or because it is one cell of a table made of
  panels, is tried again when everything else is planned. So a form without such a finding gets the plan it always got.
    5. Anchor. What a DevExpress label with AnchorX / AnchorY means by its place is read from the property, see AnchorPointOf; the point is
       written along with Left and Width.
    6. Table. Panels of one parent that lie one below the other are rows; the controls with the same edges in them are a column. The column
       grows in every row by the same amount. A row with a control that lies over the column with other edges stops it.
    7. Docked cell. A control with Align = alLeft or alRight takes the empty middle of its parent, or room of the label with alClient.

  THE PROOF. The planned numbers are put into the model and the checks run again: the finding must be gone, no finding, no overlap and
  no control outside its parent may be new, and no control that was not planned may have moved. If not, the numbers are taken back and
  the finding is refused. A refusal always has a reason and a sentence. }

interface

uses
  System.Types,
  System.Generics.Collections,
  DRagLint.Visual.Model;

type
  /// <summary>Across: Left and Width. Down: Top and Height.</summary>
  TRealignAxis = (raAcross, raDown);
  /// <summary>Set of TRealignAxis.</summary>
  TRealignAxes = set of TRealignAxis;

  /// <summary>Code that gives a frame around a control a size, and is no reason to refuse. raLarger: a size that is not smaller than the one of the form file.
  /// raOnlyWide: only the place across or the width, when the repair needs height. raOnlyHigh: the other way round.</summary>
  TRealignAllowance = (raLarger, raOnlyWide, raOnlyHigh);
  /// <summary>Set of TRealignAllowance.</summary>
  TRealignAllowances = set of TRealignAllowance;

  /// <summary>One way to repair a finding.</summary>
  TRealignWay = record
    /// <summary>The axes that need room.</summary>
    Axes: TRealignAxes;
    /// <summary>The pixels the control needs more along each axis; 0 = only what overlaps it has to go away.</summary>
    Grow: array[TRealignAxis] of Integer;
    /// <summary>Does the control become larger? False for a label that has its size and only runs under another control.</summary>
    Resize: Boolean;
    /// <summary>The axes along which the control of the finding is pulled into its container, instead of the container growing.</summary>
    Inward: TRealignAxes;
    /// <summary>Controls that keep their place while the container grows up to them: tied to the edge that they pass.</summary>
    Stay: TArray<TVisualObject>;
    /// <summary>A control becomes larger along one axis.</summary>
    /// <param name="pAxis">The axis.</param>
    /// <param name="pPixels">By how much.</param>
    /// <returns>The way.</returns>
    class function Enlarge(pAxis: TRealignAxis; pPixels: Integer): TRealignWay; static;
    /// <summary>A control keeps its size and what it runs into moves away.</summary>
    /// <param name="pAxis">The direction in which the other control moves.</param>
    /// <returns>The way.</returns>
    class function PushAway(pAxis: TRealignAxis): TRealignWay; static;
  end;

  /// <summary>A finding that wants a repair.</summary>
  TRealignNeed = record
    /// <summary>The rule.</summary>
    Rule: string;
    /// <summary>The control. Owned by the form.</summary>
    Obj: TVisualObject;
    /// <summary>The second control of an overlap, or nil.</summary>
    Other: TVisualObject;
    /// <summary>The ways, the best one first.</summary>
    Ways: TArray<TRealignWay>;
    /// <summary>What is wrong, for the user.</summary>
    Text: string;
    /// <summary>A container that is too small: it has to grow by the pixels of the way, and Obj stays. nil: Obj needs the room.</summary>
    Container: TVisualObject;
    /// <summary>Without a way: why there is none. '' = it starts on the control it covers.</summary>
    NoWay: string;
    /// <summary>The same finding in two looks at one form: rule and controls.</summary>
    /// <returns>The identity.</returns>
    function Id: string;
  end;

  /// <summary>What was done for a finding.</summary>
  /// <remarks>rmFreeRoom, rmShift, rmColumn, rmFrame: the moves of the unit; rmForm: the form became larger;
  /// rmScaled: the form file got Scaled = False; rmInside: the control was pulled into its container.</remarks>
  TRealignMove = (rmFreeRoom, rmShift, rmColumn, rmFrame, rmForm, rmScaled, rmInside);
  /// <summary>Set of TRealignMove.</summary>
  TRealignMoves = set of TRealignMove;

  /// <summary>Why a finding is not repaired. rrNone: it is.</summary>
  TRealignReason = (rrNone, rrCodeSetsPlace, rrIndexOld, rrHeir, rrFrameFile, rrClassNotKnown, rrSizeNotKnown, rrParentPlaces, rrParentKind,
    rrAcrossTheLine, rrFormTooSmall, rrDocked, rrNotInThisFile, rrTiedByAnchor, rrNotSolved, rrNewFinding, rrFormFile);

  /// <summary>A reason with its sentence.</summary>
  TRealignRefusal = record
    /// <summary>The reason.</summary>
    Reason: TRealignReason;
    /// <summary>The sentence without a full stop, with the names of the controls.</summary>
    Text: string;
    /// <summary>A refusal.</summary>
    /// <param name="pReason">The reason.</param>
    /// <param name="pText">The sentence.</param>
    /// <returns>The refusal.</returns>
    class function Make(pReason: TRealignReason; const pText: string): TRealignRefusal; static;
    /// <summary>No refusal.</summary>
    /// <returns>Reason rrNone.</returns>
    class function None: TRealignRefusal; static;
    /// <summary>Is it a refusal?</summary>
    /// <returns>False for rrNone.</returns>
    function Refused: Boolean;
  end;

  /// <summary>What the planner has to ask about a form and its project.</summary>
  IRealignHost = interface
    ['{5B1E6C64-93A8-4E1B-8C0D-2F0B8A5B7A14}']
    /// <summary>The findings of a form as it is now that can be asked to be repaired.</summary>
    /// <param name="pForm">The form with its layout calculated.</param>
    /// <returns>The findings, in the order of the controls.</returns>
    function Needs(const pForm: TVisualForm): TArray<TRealignNeed>;
    /// <summary>The place a control really takes: with AutoSize the size its text gives it.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The control.</param>
    /// <returns>In the client area of its parent; not known with a reason. Known with a reason: the largest place it can have.</returns>
    function PlaceOf(const pForm: TVisualForm; const pObj: TVisualObject): TVisualRect;
    /// <summary>Why nothing in this form may move.</summary>
    /// <param name="pForm">The form.</param>
    /// <returns>TRealignRefusal.None when it may.</returns>
    function FormObstacle(const pForm: TVisualForm): TRealignRefusal;
    /// <summary>Why the numbers of a control may not change: another form takes them or sets its own.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The control.</param>
    /// <param name="pAllow">Code around the control that is no reason this time.</param>
    /// <returns>TRealignRefusal.None when they may.</returns>
    function ControlObstacle(const pForm: TVisualForm; const pObj: TVisualObject; pAllow: TRealignAllowances): TRealignRefusal;
    /// <summary>The smallest step to the right that lets a cut text of several lines fit into the height it has.</summary>
    /// <param name="pForm">The form.</param>
    /// <param name="pObj">The control.</param>
    /// <returns>One way; empty when the text is not cut, has one line, or fits only as one line.</returns>
    function NarrowWays(const pForm: TVisualForm; const pObj: TVisualObject): TArray<TRealignWay>;
  end;

  /// <summary>How far the form itself may grow.</summary>
  TRealignLimits = record
    /// <summary>The largest ClientWidth and ClientHeight; 0 = the form keeps its size along that axis.</summary>
    MaxClient: array[TRealignAxis] of Integer;
    /// <summary>CompilerVersion of the Delphi that loads the forms; 0 = as the index says.</summary>
    Compiler: Integer;
  end;

  /// <summary>One finding and what became of it.</summary>
  TRealignItem = record
    /// <summary>The rule.</summary>
    Rule: string;
    /// <summary>The control, see TVisualObject.Key.</summary>
    Key: string;
    /// <summary>Its line in the form file.</summary>
    Line: Integer;
    /// <summary>What is wrong.</summary>
    Text: string;
    /// <summary>What was done; empty when it is refused, or when the repair of another finding solved it.</summary>
    Moves: TRealignMoves;
    /// <summary>Reason rrNone: repaired.</summary>
    Refusal: TRealignRefusal;
  end;

  /// <summary>One number of the form file that changes.</summary>
  TRealignChange = record
    /// <summary>The control, see TVisualObject.Key; '' for the form.</summary>
    Key: string;
    /// <summary>The property.</summary>
    Prop: string;
    /// <summary>0, or the 1-based place of the number in a list: 1 = the width and 2 = the height in DesignSize.</summary>
    Item: Integer;
    /// <summary>The line of the property, 1-based; for a binary form the line of its text form.</summary>
    Line: Integer;
    /// <summary>The number now.</summary>
    OldValue: Integer;
    /// <summary>The planned number.</summary>
    NewValue: Integer;
    /// <summary>The property as a plan names it.</summary>
    /// <returns>Prop; for DesignSize with the side, as in DesignSize (height).</returns>
    function Shown: string;
  end;

  /// <summary>Where a form file gets Scaled = False, so that no Delphi multiplies its controls when it loads the form.</summary>
  TRealignScaled = record
    /// <summary>The line of Next, 1-based; 0 = the form keeps its value.</summary>
    Line: Integer;
    /// <summary>The property on that line: 'Scaled' when the file has Scaled = True, else the one the new line stands before.</summary>
    Next: string;
  end;

  /// <summary>The plan for one form.</summary>
  TRealignPlan = record
    /// <summary>The form file.</summary>
    Path: string;
    /// <summary>The findings.</summary>
    Items: TArray<TRealignItem>;
    /// <summary>The numbers to write; empty when nothing is repaired.</summary>
    Changes: TArray<TRealignChange>;
    /// <summary>The repair of dfm-scaled-at-load.</summary>
    Scaled: TRealignScaled;
    /// <summary>Is anything written?</summary>
    /// <returns>True with a number or Scaled.</returns>
    function Writes: Boolean;
    /// <summary>Number of findings that are repaired.</summary>
    /// <returns>The count.</returns>
    function Repaired: Integer;
  end;

const
  /// <summary>The space that stays free between a control that grows and the next one, when there was as much before.</summary>
  REALIGN_GAP = 4;
  /// <summary>Controls that start this close to each other are one column.</summary>
  REALIGN_COLUMN = 2;
  /// <summary>The spelling of the reasons in JSON.</summary>
  REALIGN_REASONS: array[TRealignReason] of string = ('', 'code-sets-place', 'index-old', 'heir', 'frame-file', 'class-not-known', 'size-not-known',
    'parent-places-children', 'parent-kind', 'across-the-line', 'form-too-small', 'docked', 'not-in-this-file', 'tied-by-anchor', 'not-solved', 'new-finding',
    'form-file');
  /// <summary>The spelling of the moves in JSON.</summary>
  REALIGN_MOVES: array[TRealignMove] of string = ('free-room', 'shift', 'column', 'frame', 'form', 'scaled', 'inside');

/// <summary>Plans the repair of the findings of one form.</summary>
/// <param name="pForm">The form after TVisualForm.Calculate. Afterwards it has the planned numbers.</param>
/// <param name="pHost">Answers the questions about the form and its project.</param>
/// <param name="pLimits">How far the form may grow.</param>
/// <returns>The plan. A finding of the form at the start is in Items once.</returns>
/// <remarks>Reads and writes no file. Not thread-safe for one form.</remarks>
function PlanFormRealign(const pForm: TVisualForm; const pHost: IRealignHost; const pLimits: TRealignLimits): TRealignPlan;

implementation

uses
  System.Classes,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Visual.TextPlace,
  DRagLint.Visual.WindowSize;

const
  PLACE_PROPS: array[TRealignAxis] of string = ('Left', 'Top');
  SIZE_PROPS: array[TRealignAxis] of string = ('Width', 'Height');
  CLIENT_PROPS: array[TRealignAxis] of string = ('ClientWidth', 'ClientHeight');
  PANEL_PROPS: array[TRealignAxis] of string = ('PanelWidth', 'PanelHeight');
  COUNT_PROPS: array[TRealignAxis] of string = ('ColCount', 'RowCount');
  PAGE_ENDS: array[TRealignAxis] of string = ('ClientRectRight', 'ClientRectBottom'); { where a cx page control stores the end of its pages }
  DESIGN_SIZE = 'DesignSize';
  LIMIT_PROPS: array[TRealignAxis] of string = ('Constraints.MaxWidth', 'Constraints.MaxHeight');
  { a cx label sets its place again from these when it is loaded }
  ANCHOR_POINTS: array[TRealignAxis] of string = ('AnchorX', 'AnchorY');
  NEAR_ANCHOR: array[TRealignAxis] of TVisualAnchor = (anLeft, anTop);
  FAR_ANCHOR: array[TRealignAxis] of TVisualAnchor = (anRight, anBottom);
  FAR_DOCK: array[TRealignAxis] of string = ('alRight', 'alBottom');
  NEAR_DOCK: array[TRealignAxis] of string = ('alLeft', 'alTop');
  FILL_DOCK = 'alClient';
  STRETCH_DOCKS: array[TRealignAxis, 0..2] of string = (('alTop', 'alBottom', 'alClient'), ('alLeft', 'alRight', 'alClient'));
  LEAST_PROPS: array[TRealignAxis] of string = ('Constraints.MinWidth', 'Constraints.MinHeight');
  LARGER: array[TRealignAxis] of string = ('wider', 'higher');
  SMALLER: array[TRealignAxis] of string = ('narrower', 'lower');
  OTHER_AXIS: array[TRealignAxis] of TRealignAllowance = (raOnlyHigh, raOnlyWide);
  { a control becomes smaller by at most one part of this many }
  FILL_GIVES = 4;
  NOT_DOCKED = 'alNone';
  OWN_DOCK = 'alCustom';
  DOCK_EVENT = 'OnAlignPosition'; { without it the VCL leaves a control with alCustom where it is }
  PLACES_CHILDREN = [vrLayout, vrBar, vrPages, vrReport];
  CAN_GROW = [vrGroup, vrPanel, vrRepeater];
  IS_ROW = [vrGroup, vrPanel];
  IS_CELL = [vrLabel, vrStaticText, vrDataText, vrEdit];
  HALF = 2;

type
  { what an attempt does to one control }
  TDisplacement = record
    Shift, Grow, Panel: array[TRealignAxis] of Integer;
  end;

  { where the room of a control ends, and whether a larger parent moves that end }
  TRoomEnd = record
    At: Integer;
    Moves: Boolean;
    By: string;
  end;

  TOldValue = record
    Obj: TVisualObject;
    Prop: TVisualProp;
  end;

  TPlanner = class // dl:ok god-class@8062, high-response@8062 -- REVIEWED 2027-01-01 FORMS320: one attempt shares its steps, places and rooms, each method is one move or one question of it; most calls are rectangle helpers
  strict private
    FForm: TVisualForm;
    FHost: IRealignHost;
    FLimits: TRealignLimits;
    FBefore: TDictionary<TVisualObject, TVisualRect>; { the place of each control before the attempt }
    FRooms: TDictionary<TVisualObject, TVisualRect>;  { the client area of each control before the attempt }
    FSteps: TDictionary<TVisualObject, TDisplacement>;
    FHandled: TList<TVisualObject>; { controls the attempt already placed }
    FOld: TList<TOldValue>;
    FMoves: TRealignMoves;
    FRefusal: TRealignRefusal;
    FSecond: Boolean;                { the second pass: anchors and tables }
    FContainer: TVisualObject;       { the attempt makes this container larger; nil: it makes room for a text }
    FStay: TArray<TVisualObject>;    { see TRealignWay.Stay }
    FTryAgain: Boolean;              { an attempt of the first pass ended at an anchor or at a docked control }
    FRows: TArray<TVisualObject>;    { while a column grows: the rows, which become larger together }
    FRowsMissing: Integer;           { by how much }
    function Refuse(pReason: TRealignReason; const pText: string; const pArgs: array of const): Boolean;
    procedure Add(const pObj: TVisualObject; pAxis: TRealignAxis; pShift, pGrow, pPanel: Integer);
    function BoxOf(const pObj: TVisualObject): TRect;
    function BoxesKnown(const pParent: TVisualObject): Boolean;
    function AnchorAllows(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
    function MayTouch(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
    function AreaOf(const pParent: TVisualObject; pWithEdge: Boolean): TVisualRect;
    function RoomToLose(const pParent: TVisualObject; pAxis: TRealignAxis): Integer;
    function EndOfRoom(const pParent: TVisualObject; pAxis: TRealignAxis; const pBox: TRect; const pSelf: TVisualObject; out pEnd: TRoomEnd): Boolean;
    function GrowBack(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer; pBothSides: Boolean): Boolean;
    function Extend(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer; pResize: Boolean): Boolean;
    function NearestBehind(const pObj: TVisualObject; pAxis: TRealignAxis; const pBox: TRect; pTarget: Integer): Integer;
    function ShiftBehind(const pObj: TVisualObject; pAxis: TRealignAxis; pLine, pPixels: Integer; out pMissing: Integer): Boolean;
    function LieAcross(const pObj: TVisualObject; pAxis: TRealignAxis; pLine, pPixels: Integer; const pMoved: TArray<TVisualObject>): Boolean;
    function MiddleOf(const pObj: TVisualObject; pAxis: TRealignAxis; out pInner: TArray<TVisualObject>; out pFill: TVisualObject; out pFree: Integer): Boolean;
    function PlacesKnownIn(const pObj: TVisualObject): Boolean;
    function GrowDocked(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function PullIn(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function RowsOf(const pRow: TVisualObject): TArray<TVisualObject>;
    function ColumnOf(const pCell: TVisualObject; out pCells: TArray<TVisualObject>): Boolean;
    function GrowColumn(const pCells: TArray<TVisualObject>; pPixels: Integer): Boolean;
    function GrowParent(const pParent: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function PagesMayChange(const pPages: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    procedure AddDesignSize(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer);
    function StaysOutside(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
    function GrowForm(pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function Resize(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function FollowParent(const pParent: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function FollowOne(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function PutValue(const pObj: TVisualObject; const pProp: string; pPixels: Integer): Boolean;
    function PutDesignSize(const pPage: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function PutInside(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
    function PutAnchor(const pObj: TVisualObject; pAxis: TRealignAxis; const pStep: TDisplacement): Boolean;
    function PutValues: Boolean;
    procedure TakeBack;
    procedure NameTheUnknown(const pParent: TVisualObject);
    function Holds(const pNeed: TRealignNeed; const pKnown: TStrings): Boolean;
    function NewOverlap(const pParent: TVisualObject): Boolean;
    procedure RememberPlaces;
    function MakeRoom(const pNeed: TRealignNeed; const pWay: TRealignWay; pAxis: TRealignAxis): Boolean;
    function WaysNow(const pNeed: TRealignNeed): TArray<TRealignWay>;
    function TryWay(const pNeed: TRealignNeed; const pWay: TRealignWay; const pKnown: TStrings): Boolean;
    function TryWays(const pNeed: TRealignNeed; const pWays: TArray<TRealignWay>; const pKnown: TStrings; var pItem: TRealignItem): Boolean;
    function InTable(const pObj: TVisualObject): Boolean;
  public
    constructor Create(const pForm: TVisualForm; const pHost: IRealignHost; const pLimits: TRealignLimits);
    destructor Destroy; override;
    function Plan: TRealignPlan;
  end;

{ ---------- records ---------- }

class function TRealignWay.Enlarge(pAxis: TRealignAxis; pPixels: Integer): TRealignWay;
begin
  Result:= Default(TRealignWay);
  Result.Axes:= [pAxis];
  Result.Grow[pAxis]:= pPixels;
  Result.Resize:= True;
end;

class function TRealignWay.PushAway(pAxis: TRealignAxis): TRealignWay;
begin
  Result:= Default(TRealignWay);
  Result.Axes:= [pAxis];
end;

function TRealignChange.Shown: string;
const
  SIDES: array[1..2] of string = (' (width)', ' (height)');
begin
  Result:= Prop + (if Item in [1, 2] then SIDES[Item] else '');
end;

function TRealignNeed.Id: string;
begin
  Result:= Format('%s|%d|%d', [LowerCase(Rule), Obj.Index, if Other = nil then -1 else Other.Index]);
end;

class function TRealignRefusal.Make(pReason: TRealignReason; const pText: string): TRealignRefusal;
begin
  Result.Reason:= pReason;
  Result.Text:= pText;
end;

class function TRealignRefusal.None: TRealignRefusal;
begin
  Result:= Make(rrNone, '');
end;

function TRealignRefusal.Refused: Boolean;
begin
  Result:= Reason <> rrNone;
end;

function TRealignPlan.Writes: Boolean;
begin
  Result:= (Changes <> nil) or (Scaled.Line > 0);
end;

function TRealignPlan.Repaired: Integer;
begin
  Result:= 0;
  for var Item in Items do
    if not Item.Refusal.Refused then
      Inc(Result);
end;

{ ---------- rectangles by axis ---------- }

function Near(const pRect: TRect; pAxis: TRealignAxis): Integer;
begin
  Result:= if pAxis = raAcross then pRect.Left else pRect.Top;
end;

function Far(const pRect: TRect; pAxis: TRealignAxis): Integer;
begin
  Result:= if pAxis = raAcross then pRect.Right else pRect.Bottom;
end;

function Crossing(pAxis: TRealignAxis): TRealignAxis;
begin
  Result:= if pAxis = raAcross then raDown else raAcross;
end;

{ Do two controls share a row (across) or a column (down)? }
function SideBySide(const pA, pB: TRect; pAxis: TRealignAxis): Boolean;
begin
  var Cross:= Crossing(pAxis);
  Result:= (Near(pA, Cross) < Far(pB, Cross)) and (Near(pB, Cross) < Far(pA, Cross));
end;

function Moved(const pRect: TRect; pAxis: TRealignAxis; pPixels: Integer): TRect;
begin
  Result:= pRect;
  if pAxis = raAcross then
    Result.Offset(pPixels, 0)
  else
    Result.Offset(0, pPixels);
end;

function Longer(const pRect: TRect; pAxis: TRealignAxis; pPixels: Integer): TRect;
begin
  Result:= pRect;
  if pAxis = raAcross then
    Inc(Result.Right, pPixels)
  else
    Inc(Result.Bottom, pPixels);
end;

function PixelsOf(const pRect: TRect): Integer;
begin
  Result:= if pRect.IsEmpty then 0 else pRect.Width * pRect.Height;
end;

{ Lies one of the two completely on the other? }
function IsInside(const pA, pB: TRect): Boolean;
begin
  Result:= pA.Contains(pB) or pB.Contains(pA);
end;

{ ---------- controls ---------- }

{ Has the object a place on the form? Hidden controls count: code can show them. }
function IsPlaced(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role <> vrNonVisual) and (pObj.Shown <> vsNoControl);
end;

{ A control of a class that is not known is docked only when the form file says so. }
function IsDocked(const pObj: TVisualObject): Boolean;
begin
  Result:= not SameText(pObj.Align, NOT_DOCKED) and ((pObj.Facts.Role <> vrUnknown) or pObj.Has('Align'));
end;

function NameOf(const pObj: TVisualObject): string;
begin
  Result:= if pObj.Parent = nil then 'the form' else if pObj.Key <> '' then pObj.Key else 'a ' + pObj.ClsName;
end;

{ Where the text of a control grows to: left, right, or both ways. }
function AlignmentOf(const pObj: TVisualObject): TAlignment;
begin
  var Written:= pObj.Text(if pObj.Has('Properties.Alignment.Horz') then 'Properties.Alignment.Horz' else 'Alignment');
  Result:= taLeftJustify;
  if pObj.Facts.Role not in [vrLabel, vrStaticText] then
    Exit;
  if SameText(Written, 'taRightJustify') then
    Result:= taRightJustify
  else if SameText(Written, 'taCenter') then
    Result:= taCenter;
end;

{ ---------- planner ---------- }

constructor TPlanner.Create(const pForm: TVisualForm; const pHost: IRealignHost; const pLimits: TRealignLimits);
begin
  inherited Create;
  FForm:= pForm;
  FHost:= pHost;
  FLimits:= pLimits;
  FBefore:= TDictionary<TVisualObject, TVisualRect>.Create;
  FRooms:= TDictionary<TVisualObject, TVisualRect>.Create;
  FSteps:= TDictionary<TVisualObject, TDisplacement>.Create;
  FHandled:= TList<TVisualObject>.Create;
  FOld:= TList<TOldValue>.Create;
end;

destructor TPlanner.Destroy;
begin
  FOld.Free;
  FHandled.Free;
  FSteps.Free;
  FRooms.Free;
  FBefore.Free;
  inherited;
end;

function TPlanner.Refuse(pReason: TRealignReason; const pText: string; const pArgs: array of const): Boolean;
begin
  FRefusal:= TRealignRefusal.Make(pReason, Format(pText, pArgs));
  Result:= False;
end;

procedure TPlanner.Add(const pObj: TVisualObject; pAxis: TRealignAxis; pShift, pGrow, pPanel: Integer);
begin
  var Step: TDisplacement;
  if not FSteps.TryGetValue(pObj, Step) then
    Step:= Default(TDisplacement);
  Inc(Step.Shift[pAxis], pShift);
  Inc(Step.Grow[pAxis], pGrow);
  Inc(Step.Panel[pAxis], pPanel);
  FSteps.AddOrSetValue(pObj, Step);
  if not FHandled.Contains(pObj) then
    FHandled.Add(pObj);
end;

{ The place before the attempt with what the attempt did so far. Only for controls BoxesKnown said yes to. }
function TPlanner.BoxOf(const pObj: TVisualObject): TRect;
begin
  Result:= FBefore[pObj].Rect;
  var Step: TDisplacement;
  if FSteps.TryGetValue(pObj, Step) then
    for var Axis:= Low(TRealignAxis) to High(TRealignAxis) do
      Result:= Longer(Moved(Result, Axis, Step.Shift[Axis]), Axis, Step.Grow[Axis]);
end;

function TPlanner.BoxesKnown(const pParent: TVisualObject): Boolean;
begin
  if pParent.Facts.Role = vrUnknown then
    Exit(Refuse(rrClassNotKnown, 'the class %s of %s is not known, so how it places its controls is not known either', [pParent.ClsName, NameOf(pParent)]));
  if pParent.Facts.Role in PLACES_CHILDREN then
    Exit(Refuse(rrParentPlaces, '%s (%s) places its controls itself', [NameOf(pParent), pParent.ClsName]));
  for var Child in pParent.Children do
    if IsPlaced(Child) and not FBefore[Child].Known then
      Exit(Refuse(rrSizeNotKnown, 'the place of %s is not known: %s', [NameOf(Child), FBefore[Child].Why]));
  Result:= True;
end;

{ May a label with an anchor move or grow along the axis? The first pass leaves it. }
function TPlanner.AnchorAllows(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
begin
  if not pObj.Has(ANCHOR_POINTS[pAxis]) then
    Exit(True);
  if not FSecond then
  begin
    FTryAgain:= True;
    Exit(Refuse(rrTiedByAnchor, '%s sets its place from %s when the form is loaded', [NameOf(pObj), ANCHOR_POINTS[pAxis]]));
  end;
  var Point:= AnchorPointOf(pObj, pAxis = raAcross);
  if Point.Use = auNotSure then
    Exit(Refuse(rrTiedByAnchor, 'where %s stands when the form is loaded is not sure: %s', [NameOf(pObj), Point.Why]));
  Result:= True;
end;

function TPlanner.MayTouch(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
begin
  if pObj.Facts.Role = vrUnknown then
    Exit(Refuse(rrClassNotKnown, '%s would have to move or grow, and its class %s is not known', [NameOf(pObj), pObj.ClsName]));
  if not AnchorAllows(pObj, pAxis) then
    Exit(False);
  var Allow: TRealignAllowances:= if FSecond then [raLarger] else [];
  if FContainer <> nil then { a text can need another height in another width, a container does not }
    Include(Allow, OTHER_AXIS[pAxis]);
  FRefusal:= FHost.ControlObstacle(FForm, pObj, Allow);
  Result:= not FRefusal.Refused;
end;

{ The room inside a parent: of a form with its outer size in the file what every Windows leaves. pWithEdge: also where bevel and padding are. }
function TPlanner.AreaOf(const pParent: TVisualObject; pWithEdge: Boolean): TVisualRect;
begin
  if pParent.Parent = nil then
    Exit(RoomForRepair(FForm));
  Result:= if pParent.Inner.Known and not pWithEdge then pParent.Inner else pParent.Client;
  if not Result.Known then
    Exit;
  Dec(Result.Rect.Right, RoomToLose(pParent, raAcross));
  Dec(Result.Rect.Bottom, RoomToLose(pParent, raDown));
end;

{ What Align takes away from a parent when the window opens with a larger frame than the form was drawn with. }
function TPlanner.RoomToLose(const pParent: TVisualObject; pAxis: TRealignAxis): Integer;
begin
  Result:= TWindowSize.OfForm(FForm).RoomToLose(pParent, if pAxis = raAcross then wsRight else wsBottom);
end;

{ Up to where a control at pBox can reach: the edge of the parent, a docked control behind it, the end of a control it lies on. }
function TPlanner.EndOfRoom(const pParent: TVisualObject; pAxis: TRealignAxis; const pBox: TRect; const pSelf: TVisualObject; out pEnd: TRoomEnd): Boolean;
begin
  pEnd:= Default(TRoomEnd);
  var Area:= AreaOf(pParent, False);
  if not Area.Known then
    Exit(Refuse(rrSizeNotKnown, 'the room inside %s is not known: %s', [NameOf(pParent), Area.Why]));
  pEnd.At:= Far(Area.Rect, pAxis);
  pEnd.Moves:= True;
  pEnd.By:= NameOf(pParent);
  for var Child in pParent.Children do
  begin
    if (Child = pSelf) or not IsPlaced(Child) or FHandled.Contains(Child) then
      Continue;
    var Box:= BoxOf(Child);
    var Stop: TRoomEnd;
    Stop.By:= NameOf(Child);
    if IsDocked(Child) and SideBySide(Box, pBox, pAxis) and (Near(Box, pAxis) >= Far(pBox, pAxis)) then
    begin
      Stop.At:= Near(Box, pAxis);
      Stop.Moves:= SameText(Child.Align, FAR_DOCK[pAxis]);
      if Stop.Moves then
        Dec(Stop.At, RoomToLose(pParent, pAxis)); { it comes nearer }
    end
    else if Box.Contains(pBox) then
    begin
      Stop.At:= Far(Box, pAxis);
      Stop.Moves:= IsDocked(Child);
    end
    else
      Continue;
    if Stop.At < pEnd.At then
      pEnd:= Stop;
  end;
  Result:= True;
end;

{ Move 1 for a text that is not tied to the left: the control grows to the left, or to both sides, into empty room. No refusal: when it
  does not work, the usual way is tried. }
function TPlanner.GrowBack(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer; pBothSides: Boolean): Boolean;
begin
  if IsDocked(pObj) then
    Exit(False);
  var Box:= BoxOf(pObj);
  var Back:= if pBothSides then (pPixels + 1) div HALF else pPixels;
  var Forth:= pPixels - Back;
  var Strip:= Longer(Moved(Box, pAxis, -Back), pAxis, pPixels);
  var Room: TRoomEnd;
  if not EndOfRoom(pObj.Parent, pAxis, Box, pObj, Room) or (Near(Strip, pAxis) < REALIGN_GAP) or (Forth > 0) and (Far(Strip, pAxis) > Room.At - REALIGN_GAP) then
    Exit(False);
  var Wanted:= Longer(Moved(Strip, pAxis, -REALIGN_GAP), pAxis, if Forth > 0 then HALF * REALIGN_GAP else 0);
  for var Child in pObj.Parent.Children do
    if (Child <> pObj) and IsPlaced(Child) and Wanted.IntersectsWith(BoxOf(Child)) and not BoxOf(Child).Contains(Wanted) then
      Exit(False);
  if not MayTouch(pObj, pAxis) then
    Exit(False);
  Add(pObj, pAxis, -Back, pPixels, 0);
  Include(FMoves, rmFreeRoom);
  Result:= True;
end;

{ The start of the nearest control in the way; MaxInt when the strip is empty. }
function TPlanner.NearestBehind(const pObj: TVisualObject; pAxis: TRealignAxis; const pBox: TRect; pTarget: Integer): Integer;
begin
  Result:= MaxInt;
  for var Child in pObj.Parent.Children do
    if (Child <> pObj) and IsPlaced(Child) and not IsDocked(Child) then
    begin
      var Box:= BoxOf(Child);
      if SideBySide(Box, pBox, pAxis) and (Near(Box, pAxis) > Near(pBox, pAxis)) and (Near(Box, pAxis) < pTarget + REALIGN_GAP) then
        Result:= Min(Result, Near(Box, pAxis));
    end;
end;

{ Gives a control room for pPixels more, and with pResize the size. Moves 1 to 4. }
function TPlanner.Extend(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer; pResize: Boolean): Boolean; // dl:ok too-many-exit-points@60e5 -- REVIEWED 2026-12-30 ORMALIGN314: every exit is a refusal with its own sentence
begin
  if pObj.Parent = nil then
    Exit(GrowForm(pAxis, pPixels));
  if not BoxesKnown(pObj.Parent) or (pResize and not MayTouch(pObj, pAxis)) then
    Exit(False);
  if IsDocked(pObj) then
  begin
    if (FSecond or (FContainer <> nil)) and MatchText(pObj.Align, [NEAR_DOCK[pAxis], FAR_DOCK[pAxis]]) then
      Exit(GrowDocked(pObj, pAxis, pPixels));
    FTryAgain:= FTryAgain or MatchText(pObj.Align, [NEAR_DOCK[pAxis], FAR_DOCK[pAxis]]);
    if not MatchText(pObj.Align, STRETCH_DOCKS[pAxis]) then
      Exit(Refuse(rrDocked, '%s has Align = %s: a larger one takes the room from the controls beside it', [NameOf(pObj), pObj.Align]));
    Exit(GrowParent(pObj.Parent, pAxis, pPixels)); { the parent hands its new size on }
  end;
  var Box:= BoxOf(pObj);
  if not FHandled.Contains(pObj) then
    FHandled.Add(pObj);
  var Target:= Far(Box, pAxis) + pPixels;
  var Nearest:= NearestBehind(pObj, pAxis, Box, Target);
  var Missing:= 0;
  if Nearest < MaxInt then
  begin
    var Gap:= if Nearest >= Far(Box, pAxis) then Min(REALIGN_GAP, Nearest - Far(Box, pAxis)) else REALIGN_GAP;
    if Target + Gap > Nearest then
    begin
      if not ShiftBehind(pObj, pAxis, Nearest, Target + Gap - Nearest, Missing) then
        Exit(False);
    end
    else
      Include(FMoves, rmFreeRoom);
  end
  else
  begin
    var Room: TRoomEnd;
    if not EndOfRoom(pObj.Parent, pAxis, Box, pObj, Room) then
      Exit(False);
    Missing:= Min(pPixels, Target + EnsureRange(Room.At - Far(Box, pAxis), 0, REALIGN_GAP) - Room.At);
    if Missing <= 0 then
      Include(FMoves, rmFreeRoom)
    else if not Room.Moves then
      Exit(Refuse(rrAcrossTheLine, '%s ends %d px too early for %s', [Room.By, Missing, NameOf(pObj)]));
  end;
  if (Missing > 0) and not GrowParent(pObj.Parent, pAxis, Missing) then
    Exit(False);
  Result:= not pResize or Resize(pObj, pAxis, pPixels);
end;

{ Does a control that stays lie across the line? A line or frame that is only drawn does no harm when what moves is beside it, or inside
  it before and after. A docked control does no harm when it is not in a row with what moves. }
function TPlanner.LieAcross(const pObj: TVisualObject; pAxis: TRealignAxis; pLine, pPixels: Integer; const pMoved: TArray<TVisualObject>): Boolean;
begin
  for var Child in pObj.Parent.Children do
  begin
    if (Child = pObj) or not IsPlaced(Child) or TArray.Contains<TVisualObject>(pMoved, Child) then
      Continue;
    var Box:= BoxOf(Child);
    if (Near(Box, pAxis) >= pLine) or (Far(Box, pAxis) <= pLine) then
      Continue;
    var Harmless: Boolean:= IsDocked(Child) or (Child.Facts.Role = vrDecoration);
    for var Item in pMoved do
    begin
      var Old:= BoxOf(Item);
      if SideBySide(Box, Old, pAxis) and not (Box.Contains(Old) and Box.Contains(Moved(Old, pAxis, pPixels))) then
        Harmless:= False;
    end;
    if not Harmless then
    begin
      Refuse(rrAcrossTheLine, '%s lies across the line behind which the controls would move, so it would no longer fit to them', [NameOf(Child)]);
      Exit(True);
    end;
  end;
  Result:= False;
end;

{ Moves 2 and 3. pMissing: what the parent is too small for afterwards. }
function TPlanner.ShiftBehind(const pObj: TVisualObject; pAxis: TRealignAxis; pLine, pPixels: Integer; out pMissing: Integer): Boolean;
begin
  pMissing:= 0;
  var Behind: TArray<TVisualObject>:= nil;
  var Line:= pLine;
  var Column:= 0;
  for var Child in pObj.Parent.Children do
    if (Child <> pObj) and IsPlaced(Child) and not IsDocked(Child) then
    begin
      var Start:= Near(BoxOf(Child), pAxis);
      if Start < pLine - REALIGN_COLUMN then
        Continue;
      if Start <= pLine + REALIGN_COLUMN then
        Inc(Column);
      Line:= Min(Line, Start);
      Behind:= Behind + [Child];
    end;
  if LieAcross(pObj, pAxis, Line, pPixels, Behind) then
    Exit(False);
  for var Item in Behind do
  begin
    if not MayTouch(Item, pAxis) then
      Exit(False);
    var Room: TRoomEnd;
    var Box:= BoxOf(Item);
    if not EndOfRoom(pObj.Parent, pAxis, Box, Item, Room) then
      Exit(False);
    var Short:= Min(pPixels, Far(Box, pAxis) + pPixels + EnsureRange(Room.At - Far(Box, pAxis), 0, REALIGN_GAP) - Room.At);
    if (Short > 0) and not Room.Moves then
      Exit(Refuse(rrAcrossTheLine, '%s ends %d px too early for %s', [Room.By, Short, NameOf(Item)]));
    pMissing:= Max(pMissing, Short);
  end;
  for var Item in Behind do
    Add(Item, pAxis, pPixels, 0, 0);
  Include(FMoves, if Column > 1 then rmColumn else rmShift);
  Result:= True;
end;

{ What lies between the controls docked to the near and to the far side, in a row with pObj. pInner: the ones docked to the same side, further in. pFill: the control
  that takes the middle, or nil. pFree: the empty pixels. }
function TPlanner.MiddleOf(const pObj: TVisualObject; pAxis: TRealignAxis; out pInner: TArray<TVisualObject>; out pFill: TVisualObject; out pFree: Integer): Boolean;
begin
  pInner:= nil;
  pFill:= nil;
  pFree:= 0;
  var Box:= BoxOf(pObj);
  var AtNear: Boolean:= SameText(pObj.Align, NEAR_DOCK[pAxis]);
  var Area:= AreaOf(pObj.Parent, False);
  if not Area.Known then
    Exit(Refuse(rrSizeNotKnown, 'the room inside %s is not known: %s', [NameOf(pObj.Parent), Area.Why]));
  var First:= Near(Area.Rect, pAxis);
  var Last:= Far(Area.Rect, pAxis);
  var Free: TArray<TVisualObject>:= nil;
  for var Child in pObj.Parent.Children do
  begin
    if not IsPlaced(Child) or not SideBySide(BoxOf(Child), Box, pAxis) then
      Continue;
    var Other:= BoxOf(Child);
    if SameText(Child.Align, NEAR_DOCK[pAxis]) then
      First:= Max(First, Far(Other, pAxis))
    else if SameText(Child.Align, FAR_DOCK[pAxis]) then
      Last:= Min(Last, Near(Other, pAxis))
    else if SameText(Child.Align, FILL_DOCK) and (pFill = nil) then
      pFill:= Child
    else if IsDocked(Child) then
      Exit(Refuse(rrDocked, 'how %s and %s share the room of %s is not sure', [NameOf(pObj), NameOf(Child), NameOf(pObj.Parent)]))
    else if (FContainer <> nil) and (Child <> pObj) and Box.Contains(Other) then
      Continue { it lies on or under the container already, and does so afterwards }
    else
      Free:= Free + [Child];
    if (Child <> pObj) and SameText(Child.Align, pObj.Align) and (if AtNear then Near(Other, pAxis) >= Far(Box, pAxis) else Far(Other, pAxis) <= Near(Box, pAxis)) then
      pInner:= pInner + [Child];
  end;
  if (pFill <> nil) and (Free <> nil) then
    Exit(Refuse(rrAcrossTheLine, '%s lies on or under %s', [NameOf(Free[0]), NameOf(pFill)]));
  for var Child in Free do
  begin
    var Other:= BoxOf(Child);
    if AtNear and (Near(Other, pAxis) >= First) then
      Last:= Min(Last, Near(Other, pAxis))
    else if not AtNear and (Far(Other, pAxis) <= Last) then
      First:= Max(First, Far(Other, pAxis))
    else
      Exit(Refuse(rrAcrossTheLine, '%s lies on a control that is docked beside %s', [NameOf(Child), NameOf(pObj)]));
  end;
  pFree:= Max(0, Last - First);
  Result:= True;
end;

{ Is everything known that decides whether the controls in it still have room when it becomes smaller? }
function TPlanner.PlacesKnownIn(const pObj: TVisualObject): Boolean;
begin
  for var Child in pObj.Children do
  begin
    if not IsPlaced(Child) then
      Continue;
    if not FRooms[pObj].Known then
      Exit(Refuse(rrSizeNotKnown, '%s would become smaller, and the room inside it is not known: %s', [NameOf(pObj), FRooms[pObj].Why]));
    if not FBefore[Child].Known then
      Exit(Refuse(rrSizeNotKnown, '%s would become smaller, and the place of %s in it is not known: %s', [NameOf(pObj), NameOf(Child), FBefore[Child].Why]));
    if not PlacesKnownIn(Child) then
      Exit(False);
  end;
  Result:= True;
end;

{ Move 7. A control docked to the near or far side becomes larger: what is docked further in moves, and the middle becomes smaller. What the middle does not have
  the parent has to give. }
function TPlanner.GrowDocked(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;  // dl:ok too-many-exit-points@cf9d -- REVIEWED 2027-01-01 FORMS320: every exit is a refusal with its own sentence
begin
  if (pObj.Facts.Role in [vrLabel, vrStaticText]) and (pObj.Flag('AutoSize') <> vaNo) then
    Exit(Refuse(rrDocked, '%s has Align = %s and takes its size from its text', [NameOf(pObj), pObj.Align]));
  var Inner: TArray<TVisualObject>;
  var Fill: TVisualObject;
  var Free: Integer;
  if not MiddleOf(pObj, pAxis, Inner, Fill, Free) then
    Exit(False);
  var Gives:= 0;
  if Fill <> nil then
  begin
    var IsText: Boolean:= (Fill.Facts.Role in [vrLabel, vrStaticText]) and (Fill.Flag('AutoSize') = vaNo);
    if not IsText and (Fill.Facts.Role in [vrLabel, vrStaticText]) then
      Exit(Refuse(rrDocked, '%s fills the rest of %s: a larger %s takes the room from it', [NameOf(Fill), NameOf(pObj.Parent), NameOf(pObj)]));
    if not MayTouch(Fill, pAxis) or not IsText and not PlacesKnownIn(Fill) then
      Exit(False);
    var Box:= BoxOf(Fill);
    var Size:= Far(Box, pAxis) - Near(Box, pAxis);
    Gives:= EnsureRange(if IsText then Size - 1 else Size div FILL_GIVES, 0, pPixels);
    var Least:= Fill.Number(LEAST_PROPS[pAxis]);
    if Least.Known and (Least.Value > 0) then
      Gives:= EnsureRange(Size - Least.Value, 0, Gives);
    { the parent grows first and the fill with it; then the fill makes room for the whole }
    if (Gives < pPixels) and not GrowParent(pObj.Parent, pAxis, pPixels - Gives) then
      Exit(False);
    if SameText(pObj.Align, NEAR_DOCK[pAxis]) then
      Add(Fill, pAxis, pPixels, 0, 0);
    if not Resize(Fill, pAxis, -pPixels) then
      Exit(False);
  end
  else
    Gives:= Min(pPixels, Max(0, Free - REALIGN_GAP));
  var Shift: Integer:= if SameText(pObj.Align, NEAR_DOCK[pAxis]) then pPixels else -pPixels;
  for var Item in Inner do
  begin
    if not MayTouch(Item, pAxis) then
      Exit(False);
    Add(Item, pAxis, Shift, 0, 0);
  end;
  if Shift < 0 then
    Add(pObj, pAxis, Shift, 0, 0);
  if not Resize(pObj, pAxis, pPixels) then
    Exit(False);
  Include(FMoves, if (Fill = nil) and (Inner = nil) then rmFreeRoom else rmShift);
  Result:= (Fill <> nil) or (Gives = pPixels) or GrowParent(pObj.Parent, pAxis, pPixels - Gives);
end;

{ A control that passes the edge it is tied to. Tied to both edges it becomes smaller, and what is in it follows; else it moves. }
function TPlanner.PullIn(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
begin
  if not MayTouch(pObj, pAxis) then
    Exit(False);
  Include(FMoves, rmInside);
  var Box:= BoxOf(pObj);
  if NEAR_ANCHOR[pAxis] not in pObj.Anchors then
  begin
    if Near(Box, pAxis) < pPixels then
      Exit(Refuse(rrAcrossTheLine, '%s is larger than the room of %s', [NameOf(pObj), NameOf(pObj.Parent)]));
    Add(pObj, pAxis, -pPixels, 0, 0);
    Exit(True);
  end;
  var Size:= Far(Box, pAxis) - Near(Box, pAxis);
  var Gives:= Size div FILL_GIVES;
  var Least:= pObj.Number(LEAST_PROPS[pAxis]);
  if Least.Known and (Least.Value > 0) then
    Gives:= Min(Gives, Size - Least.Value);
  if pPixels > Gives then
    Exit(Refuse(rrNotSolved, '%s would have to become %d px %s, and it gives at most a quarter of its size', [NameOf(pObj), pPixels, SMALLER[pAxis]]));
  Result:= PlacesKnownIn(pObj) and Resize(pObj, pAxis, -pPixels);
end;

{ The panels that are rows of one table with pRow, pRow among them; only pRow when there is no table. }
function TPlanner.RowsOf(const pRow: TVisualObject): TArray<TVisualObject>;
begin
  Result:= nil;
  if (pRow = nil) or (pRow.Parent = nil) or not (pRow.Facts.Role in IS_ROW) or not FBefore[pRow].Known then
    Exit;
  var Box:= FBefore[pRow].Rect;
  for var Child in pRow.Parent.Children do
  begin
    var IsRow: Boolean:= SameText(Child.ClsName, pRow.ClsName) and SameText(Child.Align, pRow.Align);
    if (Child <> pRow) and IsRow and IsPlaced(Child) and FBefore[Child].Known then
    begin
      var Other:= FBefore[Child].Rect;
      IsRow:= (Other.Left = Box.Left) and (Other.Right = Box.Right) and not Other.IntersectsWith(Box);
    end
    else
      IsRow:= Child = pRow;
    if IsRow then
      Result:= Result + [Child];
  end;
end;

{ The cells of the column of a table that pCell is in, pCell first. nil and True: pCell is in no table. False: refused, because a row does not fit to the column. }
function TPlanner.ColumnOf(const pCell: TVisualObject; out pCells: TArray<TVisualObject>): Boolean;
begin
  pCells:= nil;
  Result:= True;
  var Box:= FBefore[pCell].Rect;
  var Odd: TVisualObject:= nil;
  for var Row in RowsOf(pCell.Parent) do
  begin
    if Row = pCell.Parent then
      Continue;
    var Cell: TVisualObject:= nil;
    var Over: TVisualObject:= nil;
    for var Child in Row.Children do
    begin
      if not IsPlaced(Child) then
        Continue;
      if not FBefore[Child].Known then
        Exit(Refuse(rrSizeNotKnown, 'the place of %s is not known: %s', [NameOf(Child), FBefore[Child].Why]));
      var Other:= FBefore[Child].Rect;
      if (Abs(Other.Left - Box.Left) <= REALIGN_COLUMN) and (Abs(Other.Right - Box.Right) <= REALIGN_COLUMN) and SameText(Child.Align, pCell.Align) and (Cell = nil) then
        Cell:= Child
      else if (Other.Left < Box.Right) and (Other.Right > Box.Left) then
        Over:= Child;
    end;
    if Cell <> nil then
      pCells:= pCells + [Cell];
    if Over <> nil then
      Odd:= Over;
  end;
  if pCells = nil then
    Exit;
  if Odd <> nil then
    Exit(Refuse(rrAcrossTheLine, '%s is one cell of a table, and %s in the row %s has other edges than the column', [NameOf(pCell), NameOf(Odd), NameOf(Odd.Parent)]));
  pCells:= [pCell] + pCells;
  for var Cell in pCells do
    if not (Cell.Facts.Role in IS_CELL) then
      Exit(Refuse(rrAcrossTheLine, '%s is one cell of a table, and %s (%s) in its column is no text', [NameOf(pCell), NameOf(Cell), Cell.ClsName]));
end;

{ Move 6. }
function TPlanner.GrowColumn(const pCells: TArray<TVisualObject>; pPixels: Integer): Boolean;
begin
  FRows:= nil;
  FRowsMissing:= 0;
  for var Cell in pCells do
    FRows:= FRows + [Cell.Parent];
  try
    for var Cell in pCells do
      if not Extend(Cell, raAcross, pPixels, True) then
        Exit(False);
  finally
    FRows:= nil;
  end;
  Include(FMoves, rmColumn);
  if FRowsMissing = 0 then
    Exit(True);
  var Row:= pCells[0].Parent;
  if not MatchText(Row.Align, STRETCH_DOCKS[raAcross]) then
    Exit(Refuse(rrParentKind, 'the rows of the table are %d px too narrow, and they do not get their width from %s', [FRowsMissing, NameOf(Row.Parent)]));
  Include(FMoves, rmFrame);
  Result:= GrowParent(Row.Parent, raAcross, FRowsMissing);
end;

{ Move 4. }
function TPlanner.GrowParent(const pParent: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;  // dl:ok too-many-exit-points@762c -- REVIEWED 2026-12-30 ORMALIGN314: every exit is a refusal with its own sentence
begin
  if (pAxis = raAcross) and TArray.Contains<TVisualObject>(FRows, pParent) then
  begin
    FRowsMissing:= Max(FRowsMissing, pPixels); { all rows together, see GrowColumn }
    Exit(True);
  end;
  if pParent.Parent = nil then
    Exit(GrowForm(pAxis, pPixels));
  if (pParent.Facts.Role = vrPage) and (FContainer <> nil) then
  begin
    Include(FMoves, rmFrame);
    Exit(Extend(pParent.Parent, pAxis, pPixels, True)); { a page has the size its page control gives it }
  end;
  if (pParent.Facts.Role not in CAN_GROW) and not SameText(pParent.Kind, 'inline') then
    Exit(Refuse(rrParentKind, '%s (%s) is %d px too small and is no group box, panel or TDBCtrlGrid', [NameOf(pParent), pParent.ClsName, pPixels]));
  Include(FMoves, rmFrame);
  if pParent.Facts.Role <> vrRepeater then
    Exit(Extend(pParent, pAxis, pPixels, True));
  var Count:= pParent.Number(COUNT_PROPS[pAxis]);
  if not Count.Known or (Count.Value < 1) then
    Exit(Refuse(rrSizeNotKnown, '%s of %s is not known', [COUNT_PROPS[pAxis], NameOf(pParent)]));
  if not Extend(pParent, pAxis, pPixels * Count.Value, True) then
    Exit(False);
  Add(pParent, pAxis, 0, 0, pPixels);
  Result:= FollowParent(pParent, pAxis, pPixels);
end;

{ Does the size of every page change by what the one of the page control changes? }
function TPlanner.PagesMayChange(const pPages: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
const
  TAB_ROWS: array[TRealignAxis, 0..1] of string = (('MultiLine', 'Properties.MultiLine'), ('TabPosition', 'Properties.TabPosition'));
  MORE_ROWS: array[0..2] of string = ('True', 'tpLeft', 'tpRight');
begin
  for var Name in TAB_ROWS[pAxis] do
    if MatchText(pPages.Text(Name), MORE_ROWS) then
      Exit(Refuse(rrParentKind, '%s would have to become %s, and it can put its tabs in other rows then', [NameOf(pPages), if pPixels > 0 then LARGER[pAxis] else SMALLER[pAxis]]));
  Result:= True;
end;

function TPlanner.GrowForm(pAxis: TRealignAxis; pPixels: Integer): Boolean;  // dl:ok too-many-exit-points@5a15 -- REVIEWED 2026-12-30 ORMALIGN314: every exit is a refusal with its own sentence
begin
  var Root:= FForm.Root;
  if FForm.RootKind <> rkForm then
    Exit(Refuse(rrFrameFile, 'the frame would have to become %d px %s, and the forms it lies on give it its size', [pPixels, LARGER[pAxis]]));
  if pPixels <= 0 then
    Exit(True);
  var Room:= AreaOf(Root, True);
  if not Room.Known then
    Exit(Refuse(rrSizeNotKnown, 'the room inside the form is not known: %s', [Room.Why]));
  var Wanted:= Far(Room.Rect, pAxis) + pPixels;
  if FLimits.MaxClient[pAxis] = 0 then
    Exit(Refuse(rrFormTooSmall, 'the form would have to become %d px %s, and no limit for its size was given', [pPixels, LARGER[pAxis]]));
  if Wanted > FLimits.MaxClient[pAxis] then
    Exit(Refuse(rrFormTooSmall, 'the form would need %s = %d, more than the limit of %d', [CLIENT_PROPS[pAxis], Wanted, FLimits.MaxClient[pAxis]]));
  if not MayTouch(Root, pAxis) then
    Exit(False);
  Include(FMoves, rmForm);
  Add(Root, pAxis, 0, pPixels, 0);
  AddDesignSize(Root, pAxis, pPixels);
  Result:= FollowParent(Root, pAxis, pPixels);
end;

{ A form or panel that stores the size it was drawn with: the number goes along, as the form designer writes it. Pages: see Resize. }
procedure TPlanner.AddDesignSize(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer);
begin
  var Stored: TVisualProp;
  if (pObj.Facts.Role not in [vrPage, vrPages, vrRepeater]) and pObj.Find(DESIGN_SIZE, Stored) and SameText(Stored.Path, FForm.Path) then
    Add(pObj, pAxis, 0, 0, pPixels);
end;

{ pPixels below 0: the control becomes smaller. }
function TPlanner.Resize(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
begin
  if (pPixels < 0) and (Far(BoxOf(pObj), pAxis) - Near(BoxOf(pObj), pAxis) + pPixels < 1) then
    Exit(Refuse(rrNotSolved, 'nothing would be left of %s', [NameOf(pObj)]));
  var Limit:= pObj.Number(LIMIT_PROPS[pAxis]);
  if (pPixels > 0) and Limit.Known and (Limit.Value > 0) and (Far(BoxOf(pObj), pAxis) - Near(BoxOf(pObj), pAxis) + pPixels > Limit.Value) then
    Exit(Refuse(rrDocked, '%s of %s does not allow the size it would need', [LIMIT_PROPS[pAxis], NameOf(pObj)]));
  if (pObj.Facts.Role = vrPages) and not PagesMayChange(pObj, pAxis, pPixels) then
    Exit(False);
  if (pObj.Facts.Role <> vrPage) or pObj.Has(SIZE_PROPS[pAxis]) then { a tab sheet stores no size }
    Add(pObj, pAxis, 0, pPixels, 0);
  AddDesignSize(pObj, pAxis, pPixels);
  if (pObj.Facts.Role = vrPages) and pObj.Has(PAGE_ENDS[pAxis]) then
    Add(pObj, pAxis, 0, 0, pPixels);
  { the panel of a TDBCtrlGrid grows by a part of this: see GrowParent }
  Result:= (pObj.Facts.Role = vrRepeater) or FollowParent(pObj, pAxis, pPixels);
  if Result and (pObj.Facts.Role = vrPages) then
    for var Page in pObj.Children do
      if Page.Has(DESIGN_SIZE) then { after FollowParent, which passes over what a step was planned for }
        Add(Page, pAxis, 0, 0, pPixels);
end;

{ Is it one that the container of the finding grows up to? }
function TPlanner.StaysOutside(const pObj: TVisualObject; pAxis: TRealignAxis): Boolean;
begin
  Result:= TArray.Contains<TVisualObject>(FStay, pObj) and FBefore[pObj].Known and FRooms[pObj.Parent].Known and
    (Far(FBefore[pObj].Rect, pAxis) > Far(FRooms[pObj.Parent].Rect, pAxis));
end;

{ The size of the parent changed: docked controls follow as Delphi docks them, anchored ones as they would with the window. }
function TPlanner.FollowParent(const pParent: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
begin
  for var Child in pParent.Children do
    if IsPlaced(Child) and not FollowOne(Child, pAxis, pPixels) then
      Exit(False);
  Result:= True;
end;

function TPlanner.FollowOne(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean; // dl:ok too-many-exit-points@f194 -- REVIEWED 2026-12-27 FORM-V14: every exit is a refusal with its own sentence or a control that stays
begin
  Result:= True;
  var Stretches: Boolean:= MatchText(pObj.Align, STRETCH_DOCKS[pAxis]);
  var Goes: Boolean:= SameText(pObj.Align, FAR_DOCK[pAxis]);
  var IsFree: Boolean:= not IsDocked(pObj) or SameText(pObj.Align, OWN_DOCK) and not pObj.Parent.Has(DOCK_EVENT);
  if IsFree then
  begin
    if FHandled.Contains(pObj) or (pObj.Parent.Facts.Role = vrRepeater) or StaysOutside(pObj, pAxis) then
      Exit;
    if FAR_ANCHOR[pAxis] in pObj.Anchors then
      if NEAR_ANCHOR[pAxis] in pObj.Anchors then
        Stretches:= True
      else
        Goes:= True
    else if NEAR_ANCHOR[pAxis] not in pObj.Anchors then
      Exit(Refuse(rrDocked, '%s keeps its distance to both sides of %s, which would get another size', [NameOf(pObj), NameOf(pObj.Parent)]));
  end;
  if not (Stretches or Goes) then
    if IsFree or MatchText(pObj.Align, ['alLeft', 'alTop', NOT_DOCKED]) then
      Exit
    else
      Exit(Refuse(rrDocked, 'how %s (%s) is docked is not known', [NameOf(pObj), pObj.ClsName]));
  if not FBefore[pObj].Known then
    Exit(Refuse(rrSizeNotKnown, 'the place of %s is not known: %s', [NameOf(pObj), FBefore[pObj].Why]));
  if not MayTouch(pObj, pAxis) then
    Exit(False);
  if Goes then
    Add(pObj, pAxis, pPixels, 0, 0)
  else
    Result:= Resize(pObj, pAxis, pPixels);
end;

{ ---------- numbers ---------- }

function TPlanner.PutValue(const pObj: TVisualObject; const pProp: string; pPixels: Integer): Boolean;
begin
  if pPixels = 0 then
    Exit(True);
  var Old: TOldValue;
  Old.Obj:= pObj;
  if not pObj.Find(pProp, Old.Prop) then
    Exit(Refuse(rrNotInThisFile, 'the form file has no %s for %s', [pProp, NameOf(pObj)]));
  if not SameText(Old.Prop.Path, FForm.Path) then
    Exit(Refuse(rrNotInThisFile, '%s of %s is set in %s', [pProp, NameOf(pObj), ExtractFileName(Old.Prop.Path)]));
  var Number: Integer;
  if not TryStrToInt(Old.Prop.Text, Number) then
    Exit(Refuse(rrSizeNotKnown, '%s of %s is no whole number', [pProp, NameOf(pObj)]));
  FOld.Add(Old);
  var New:= Old.Prop;
  New.Text:= IntToStr(Number + pPixels);
  pObj.SetProp(New);
  Result:= True;
end;

{ The size of a page is one of the two numbers of its DesignSize. }
function TPlanner.PutDesignSize(const pPage: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
begin
  var Size: TPoint;
  var Old: TOldValue;
  Old.Obj:= pPage;
  if not pPage.Find(DESIGN_SIZE, Old.Prop) or not pPage.DesignSize(Size) then
    Exit(Refuse(rrSizeNotKnown, '%s of %s is no pair of whole numbers', [DESIGN_SIZE, NameOf(pPage)]));
  if not SameText(Old.Prop.Path, FForm.Path) then
    Exit(Refuse(rrNotInThisFile, '%s of %s is set in %s', [DESIGN_SIZE, NameOf(pPage), ExtractFileName(Old.Prop.Path)]));
  FOld.Add(Old);
  if pAxis = raAcross then
    Inc(Size.X, pPixels)
  else
    Inc(Size.Y, pPixels);
  var New:= Old.Prop;
  New.Text:= Format('%d %d', [Size.X, Size.Y]);
  pPage.SetProp(New);
  Result:= True;
end;

{ The size inside that a file stores: of the pages, of the panel of a TDBCtrlGrid. }
function TPlanner.PutInside(const pObj: TVisualObject; pAxis: TRealignAxis; pPixels: Integer): Boolean;
begin
  if pPixels = 0 then
    Exit(True);
  if pObj.Facts.Role = vrPages then
    Exit(PutValue(pObj, PAGE_ENDS[pAxis], pPixels));
  Result:= if pObj.Facts.Role = vrRepeater then PutValue(pObj, PANEL_PROPS[pAxis], pPixels) else PutDesignSize(pObj, pAxis, pPixels);
end;

{ AnchorX or AnchorY of a label that moves or grows. A live point moves with the label, a stored one is what Delphi would write. }
function TPlanner.PutAnchor(const pObj: TVisualObject; pAxis: TRealignAxis; const pStep: TDisplacement): Boolean;
begin
  if (pStep.Shift[pAxis] = 0) and (pStep.Grow[pAxis] = 0) then
    Exit(True);
  var Point:= AnchorPointOf(pObj, pAxis = raAcross);
  if Point.Use = auNone then
    Exit(True);
  if Point.Use = auLive then
  begin
    if pStep.Grow[pAxis] <> 0 then
      Exit(Refuse(rrTiedByAnchor, '%s takes its size from its text', [NameOf(pObj)]));
    Exit(PutValue(pObj, ANCHOR_POINTS[pAxis], pStep.Shift[pAxis]));
  end;
  var Start:= pObj.Number(PLACE_PROPS[pAxis]);
  var Size:= pObj.Number(SIZE_PROPS[pAxis]);
  if not Start.Known or not Size.Known then
    Exit(Refuse(rrNotInThisFile, 'the form file has no %s or %s for %s', [PLACE_PROPS[pAxis], SIZE_PROPS[pAxis], NameOf(pObj)]));
  Result:= PutValue(pObj, ANCHOR_POINTS[pAxis], Point.PointOf(Start.Value, Size.Value) - Point.At);
end;

function TPlanner.PutValues: Boolean;
begin
  for var Obj in FForm.Objects do
  begin
    var Step: TDisplacement;
    if not FSteps.TryGetValue(Obj, Step) then
      Continue;
    for var Axis:= Low(TRealignAxis) to High(TRealignAxis) do
      if not PutValue(Obj, PLACE_PROPS[Axis], Step.Shift[Axis]) or
        not PutValue(Obj, if (Obj.Parent = nil) and Obj.Has(CLIENT_PROPS[Axis]) then CLIENT_PROPS[Axis] else SIZE_PROPS[Axis], Step.Grow[Axis]) or
        not PutInside(Obj, Axis, Step.Panel[Axis]) or not PutAnchor(Obj, Axis, Step) then
        Exit(False);
  end;
  FForm.Calculate;
  Result:= True;
end;

procedure TPlanner.TakeBack;
begin
  for var I:= FOld.Count - 1 downto 0 do
    FOld[I].Obj.SetProp(FOld[I].Prop);
  if FOld.Count > 0 then
    FForm.Calculate;
  FOld.Clear;
end;

{ ---------- proof ---------- }

{ Two controls that share more place than before, or one that reaches further out of the parent. }
function TPlanner.NewOverlap(const pParent: TVisualObject): Boolean;
begin
  Result:= False;
  var Area:= if pParent.Children.Count = 0 then TVisualRect.NotKnown('') else AreaOf(pParent, True);
  for var I:= 0 to pParent.Children.Count - 1 do
  begin
    var A:= pParent.Children[I];
    if not IsPlaced(A) or not FBefore[A].Known then
      Continue;
    var Now:= FHost.PlaceOf(FForm, A);
    if not Now.Known then
      Continue;
    for var Axis:= Low(TRealignAxis) to High(TRealignAxis) do
      if Area.Known and FRooms[pParent].Known and
        (Far(Now.Rect, Axis) - Far(Area.Rect, Axis) > Max(0, Far(FBefore[A].Rect, Axis) - Far(FRooms[pParent].Rect, Axis))) then
        Exit(not Refuse(rrNewFinding, '%s would reach out of %s', [NameOf(A), NameOf(pParent)]));
    for var J:= I + 1 to pParent.Children.Count - 1 do
    begin
      var B:= pParent.Children[J];
      if not IsPlaced(B) or not FBefore[B].Known then
        Continue;
      var Other:= FHost.PlaceOf(FForm, B);
      if not Other.Known or IsInside(Now.Rect, Other.Rect) and IsInside(FBefore[A].Rect, FBefore[B].Rect) then
        Continue;
      if PixelsOf(TRect.Intersect(Now.Rect, Other.Rect)) > PixelsOf(TRect.Intersect(FBefore[A].Rect, FBefore[B].Rect)) then
        Exit(not Refuse(rrNewFinding, '%s and %s would overlap more than before', [NameOf(A), NameOf(B)]));
    end;
  end;
end;

{ Is the finding gone, is nothing new, and did nothing move that was not planned? }
function TPlanner.Holds(const pNeed: TRealignNeed; const pKnown: TStrings): Boolean;
begin
  for var Need in FHost.Needs(FForm) do
    if Need.Id = pNeed.Id then
      Exit(Refuse(rrNotSolved, 'with the room that can be made the finding stays', []))
    else if pKnown.IndexOf(Need.Id) < 0 then
      Exit(Refuse(rrNewFinding, 'the change would make a new finding: %s', [Need.Text]));
  for var Obj in FForm.Objects do
  begin
    if IsPlaced(Obj) and (Obj.Facts.Role <> vrPage) and FBefore[Obj].Known and not FSteps.ContainsKey(Obj) then
    begin
      var Now:= FHost.PlaceOf(FForm, Obj);
      if not Now.Known or (Now.Rect <> FBefore[Obj].Rect) then
        Exit(Refuse(rrNewFinding, '%s would move without being planned', [NameOf(Obj)]));
    end;
    if NewOverlap(Obj) then
      Exit(False);
  end;
  Result:= True;
end;

procedure TPlanner.RememberPlaces;
begin
  FBefore.Clear;
  FRooms.Clear;
  for var Obj in FForm.Objects do
  begin
    FRooms.Add(Obj, if Obj.Children.Count = 0 then TVisualRect.NotKnown('') else AreaOf(Obj, True));
    FBefore.Add(Obj, if Obj.Parent = nil then Obj.Bounds else if IsPlaced(Obj) then FHost.PlaceOf(FForm, Obj) else TVisualRect.NotKnown(Obj.WhyNotShown));
  end;
end;

{ Is the control a cell of a table, so that its column stands in another row too? }
function TPlanner.InTable(const pObj: TVisualObject): Boolean;
begin
  var Cells: TArray<TVisualObject>;
  Result:= not ColumnOf(pObj, Cells) or (Cells <> nil);
end;

{ The room for one axis of a way. }
function TPlanner.MakeRoom(const pNeed: TRealignNeed; const pWay: TRealignWay; pAxis: TRealignAxis): Boolean;
begin
  FContainer:= pNeed.Container;
  FStay:= pWay.Stay;
  if FContainer <> nil then
    Exit(if pAxis in pWay.Inward then PullIn(pNeed.Obj, pAxis, pWay.Grow[pAxis]) else GrowParent(FContainer, pAxis, pWay.Grow[pAxis]));
  if not BoxesKnown(pNeed.Obj.Parent) then
    Exit(False);
  if FSecond and (pAxis = raAcross) then
  begin
    if not AnchorAllows(pNeed.Obj, pAxis) then
      Exit(False);
    var Cells: TArray<TVisualObject>;
    if not ColumnOf(pNeed.Obj, Cells) then
    begin
      { an anchor beside the control that is not sure is the nearer obstacle: name it instead of the other row }
      for var Beside in pNeed.Obj.Parent.Children do
        if not AnchorAllows(Beside, pAxis) then
          Break;
      Exit(False);
    end;
    if Cells <> nil then
      if pWay.Resize then
        Exit(GrowColumn(Cells, pWay.Grow[pAxis]))
      else
        Exit(Refuse(rrAcrossTheLine, '%s is one cell of a table: to move what is beside it would break the columns', [NameOf(pNeed.Obj)]));
  end;
  var Alignment:= if pAxis = raAcross then AlignmentOf(pNeed.Obj) else taLeftJustify;
  Result:= pWay.Resize and (Alignment <> taLeftJustify) and GrowBack(pNeed.Obj, pAxis, pWay.Grow[pAxis], Alignment = taCenter) or
    Extend(pNeed.Obj, pAxis, pWay.Grow[pAxis], pWay.Resize);
end;

function TPlanner.TryWay(const pNeed: TRealignNeed; const pWay: TRealignWay; const pKnown: TStrings): Boolean;
begin
  FSteps.Clear;
  FHandled.Clear;
  FOld.Clear;
  FMoves:= [];
  FRefusal:= TRealignRefusal.None;
  for var Axis in pWay.Axes do
  begin
    { a second axis starts from the places the first one made }
    FHandled.Clear;
    Result:= MakeRoom(pNeed, pWay, Axis);
    if not Result then
      Exit;
  end;
  FRefusal:= TRealignRefusal.None;
  Result:= PutValues and Holds(pNeed, pKnown);
  if not Result then
    TakeBack;
end;

{ A refusal that may only be due to a control whose height had to be taken as large as possible says that. }
procedure TPlanner.NameTheUnknown(const pParent: TVisualObject);
begin
  if FRefusal.Reason not in [rrAcrossTheLine, rrNewFinding, rrNotSolved, rrNotInThisFile] then
    Exit;
  for var Child in pParent.Children do
    if IsPlaced(Child) and (FBefore[Child].Why <> '') then
    begin
      Refuse(rrSizeNotKnown, 'the place of %s is not known: %s', [NameOf(Child), FBefore[Child].Why]);
      Exit;
    end;
end;

function ItemOf(const pNeed: TRealignNeed): TRealignItem;
begin
  Result:= Default(TRealignItem);
  Result.Rule:= pNeed.Rule;
  Result.Key:= pNeed.Obj.Key;
  Result.Line:= pNeed.Obj.Line;
  Result.Text:= pNeed.Text;
end;

{ The numbers that differ from the ones at the start, in the order of the file. }
function ChangesSince(const pForm: TVisualForm; const pStart: TDictionary<string, string>): TArray<TRealignChange>;
begin
  Result:= nil;
  for var Obj in pForm.Objects do
    for var Prop in Obj.Props do
    begin
      var Old: string;
      if not pStart.TryGetValue(IntToStr(Obj.Index) + '|' + LowerCase(Prop.Name), Old) or (Old = Prop.Text) then
        Continue;
      var Change: TRealignChange;
      Change.Key:= Obj.Key;
      Change.Prop:= Prop.Name;
      Change.Line:= Prop.Line;
      var Before:= Old.Split([' ']);
      var Now:= Prop.Text.Split([' ']);
      for var I:= 0 to High(Now) do { DesignSize has two numbers }
      begin
        Change.Item:= if Length(Now) = 1 then 0 else I + 1;
        Change.OldValue:= StrToInt(Before[I]);
        Change.NewValue:= StrToInt(Now[I]);
        if Change.OldValue <> Change.NewValue then
          Result:= Result + [Change];
      end;
    end;
end;

{ Tries the ways of a finding in their order. True = repaired; pItem gets the moves, or the refusal of the best way. }
function TPlanner.TryWays(const pNeed: TRealignNeed; const pWays: TArray<TRealignWay>; const pKnown: TStrings; var pItem: TRealignItem): Boolean;
begin
  for var Way in pWays do
  begin
    if TryWay(pNeed, Way, pKnown) then
    begin
      pItem.Refusal:= TRealignRefusal.None;
      pItem.Moves:= FMoves;
      { what is gone now may not come back }
      pKnown.Clear;
      for var Left in FHost.Needs(FForm) do
        pKnown.Add(Left.Id);
      Exit(True);
    end;
    if pNeed.Container = nil then
      NameTheUnknown(pNeed.Obj.Parent);
    if not pItem.Refusal.Refused then
      pItem.Refusal:= FRefusal; { the sentence of the best way }
  end;
  Result:= False;
end;

{ A container can have become larger for another control already. }
function TPlanner.WaysNow(const pNeed: TRealignNeed): TArray<TRealignWay>;
begin
  Result:= pNeed.Ways;
  if (pNeed.Container = nil) or (Result = nil) then
    Exit;
  for var Now in FHost.Needs(FForm) do
    if Now.Id = pNeed.Id then
      Exit(Now.Ways);
end;

function TPlanner.Plan: TRealignPlan;
begin
  Result:= Default(TRealignPlan);
  Result.Path:= FForm.Path;
  var Needs:= FHost.Needs(FForm);
  if Needs = nil then
    Exit;
  var Obstacle:= FHost.FormObstacle(FForm);
  var Again: TArray<Integer>:= nil;
  var Known:= TStringList.Create;
  var Start:= TDictionary<string, string>.Create;
  try
    for var Obj in FForm.Objects do
      for var Prop in Obj.Props do
        Start.AddOrSetValue(IntToStr(Obj.Index) + '|' + LowerCase(Prop.Name), Prop.Text);
    for var Need in Needs do
      Known.Add(Need.Id);
    for var Need in Needs do
    begin
      var Item:= ItemOf(Need);
      Item.Refusal:= Obstacle;
      if not Obstacle.Refused and (Known.IndexOf(Need.Id) >= 0) then
      begin
        RememberPlaces;
        if Need.Ways = nil then
          Item.Refusal:= TRealignRefusal.Make(rrNotSolved, if Need.NoWay <> '' then Need.NoWay
            else 'it starts on the other control, so no move of that one to the right or down helps');
        FTryAgain:= False;
        if not TryWays(Need, WaysNow(Need), Known, Item) and (FTryAgain or (Need.Container <> nil) or InTable(Need.Obj)) then
          Again:= Again + [Length(Result.Items)];
      end;
      Result.Items:= Result.Items + [Item];
    end;
    FSecond:= True;
    for var I in Again do
      if Known.IndexOf(Needs[I].Id) >= 0 then
      begin
        RememberPlaces;
        var Item:= Result.Items[I];
        var First:= Item.Refusal;
        Item.Refusal:= TRealignRefusal.None;
        if not TryWays(Needs[I], FHost.NarrowWays(FForm, Needs[I].Obj) + WaysNow(Needs[I]), Known, Item) and (First.Reason <> rrTiedByAnchor) then
          Item.Refusal:= First; { no anchor was in the way: the reason of the first pass stays }
        Result.Items[I]:= Item;
      end
      else
        Result.Items[I].Refusal:= TRealignRefusal.None; { the repair of another finding solved it }
    Result.Changes:= ChangesSince(FForm, Start);
  finally
    Start.Free;
    Known.Free;
  end;
end;

function PlanFormRealign(const pForm: TVisualForm; const pHost: IRealignHost; const pLimits: TRealignLimits): TRealignPlan;
begin
  var Planner:= TPlanner.Create(pForm, pHost, pLimits);
  try
    Result:= Planner.Plan;
  finally
    Planner.Free;
  end;
end;

end.
