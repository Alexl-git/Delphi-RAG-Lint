unit DRagLint.Visual.WindowSize;

{ drag-lint 2.11 -- Form Check, lane FORMS311: the room inside a window whose form file stores the OUTER size.

  A form that scrolls (AutoScroll, for an old Delphi the default of a form with a sizing frame) is stored with Width and Height, the size with
  the frame. The frame of Windows XP took 8 x 27 pixels, that of Windows 10 and 11 takes 16 x 39: the same file then opens with less
  room than the form was drawn with. A form that stores ClientWidth and ClientHeight always has the room it was drawn with. }

interface

uses
  System.Types,
  DRagLint.Visual.Model;

type
  /// <summary>One side of the window.</summary>
  TWindowSide = (wsRight, wsBottom);

  /// <summary>The sizes of a window whose file stores the outer size.</summary>
  /// <remarks>Pixels of the file. Measured with Delphi 13 on Windows 11 at 96 dpi. Another scale loses as much or more: the VCL scales the
  /// inner size, and the frame of a finer screen is larger.</remarks>
  TWindowSize = record
    /// <summary>Does the file store the outer size of a window with a known frame? False: the other fields mean nothing.</summary>
    Known: Boolean;
    /// <summary>Width and Height as stored.</summary>
    Outer: TPoint;
    /// <summary>The room on Windows 10 and 11. Of a window without a sizing frame the larger of two values: a program made for Windows Vista or
    /// later has 10 x 10 pixels less.</summary>
    Inside: TPoint;
    /// <summary>The room when the form was drawn: from DesignSize or an aligned control, else what Windows XP left, the most there can have been.</summary>
    Drawn: TPoint;
    /// <summary>Do both values of Drawn come from the file?</summary>
    DrawnStored: Boolean;
    /// <summary>The smallest room any Windows leaves, whatever the frame is; also for a window without a frame.</summary>
    Least: TPoint;
    /// <summary>Does the form scroll, by AutoScroll or a range that is larger than the room? vaNotKnown: the file says nothing, which means yes to an old
    /// Delphi and no to a new one.</summary>
    AutoScroll: TVisualAnswer;
    /// <summary>Reads the sizes of a form.</summary>
    /// <param name="pForm">The form, after TVisualForm.Calculate.</param>
    /// <returns>Known = False for a frame, a stored client size, a window that opens maximised, and values that are not numbers.</returns>
    class function OfForm(const pForm: TVisualForm): TWindowSize; static;
    /// <summary>The pixels that are missing at a side since the form was drawn.</summary>
    /// <returns>Never negative.</returns>
    function Lost: TPoint;
    /// <summary>The room between a control and a side of its parent when the window opens.</summary>
    /// <param name="pObj">The control.</param>
    /// <param name="pSide">The side.</param>
    /// <param name="pFree">Pixels; below 0 the control is cut off.</param>
    /// <returns>False when the frame does not matter for it: the parent keeps its size on that axis, the control lay outside in the designer too, or it
    /// is not known whether the control moves along with the side.</returns>
    function RoomAt(const pObj: TVisualObject; pSide: TWindowSide; out pFree: Integer): Boolean;
    /// <summary>The pixels a parent can be smaller on the user's screen than its file says, because Align gives it the size of the window.</summary>
    /// <param name="pParent">A control with children, or the form.</param>
    /// <param name="pSide">The side.</param>
    /// <returns>0 when it keeps its size, and for a form that stores its inner size.</returns>
    function RoomToLose(const pParent: TVisualObject; pSide: TWindowSide): Integer;
  end;

/// <summary>The room inside a form that every Windows leaves: what a repair may fill.</summary>
/// <param name="pForm">The form, after TVisualForm.Calculate.</param>
/// <returns>From 0, 0. The stored inner size; for a stored outer size what is left with the largest frame. A form that scrolls because a control
/// lies further out has the room up to that control, and less beside the scroll bar. Not known, with the reason, for a form that takes its size from
/// its controls, and where TVisualObject.Client is not known for another reason.</returns>
function RoomForRepair(const pForm: TVisualForm): TVisualRect;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils;

const
  SIZING: array[0..1] of string = ('bsSizeable', 'bsSizeToolWin');
  WITH_FRAME: array[0..2] of string = ('bsSingle', 'bsDialog', 'bsToolWindow');
  { Windows 10 and 11 }
  SIZING_FRAME: TPoint = (X: 16; Y: 39);
  FIXED_FRAME: TPoint = (X: 6; Y: 29);
  MENU_LINE = 20;
  { Windows 95 to XP without a theme, the smallest there was }
  OLD_SIZING_FRAME: TPoint = (X: 8; Y: 27);
  OLD_MENU_LINE = 19;
  { more than any frame with a menu of two lines: the value is not the room of the window }
  LARGEST_FRAME = 80;
  { both sides, as an index of a pair }
  AXES: array[TWindowSide] of string = ('Horz', 'Vert');
  FULL_WIDTH: array[0..3] of string = ('alTop', 'alBottom', 'alClient', 'alRight');
  FULL_HEIGHT: array[0..3] of string = ('alLeft', 'alRight', 'alClient', 'alBottom');
  { the parent gets wider or higher with the control around it }
  FOLLOWS: array[TWindowSide, 0..2] of string = (('alTop', 'alBottom', 'alClient'), ('alLeft', 'alRight', 'alClient'));

type
  { what Windows 11 takes of a window that can be sized, and for a scroll bar, at one scale; measured with AdjustWindowRectExForDpi and GetSystemMetricsForDpi }
  TWindowScale = record
    PixelsPerInch: Integer;
    Frame: TPoint;
    MenuLine, Bar: Integer;
  end;

const
  SCALES: array[0..4] of TWindowScale = (
    (PixelsPerInch: 96; Frame: (X: 16; Y: 39); MenuLine: MENU_LINE; Bar: 17),
    (PixelsPerInch: 120; Frame: (X: 18; Y: 47); MenuLine: 25; Bar: 21),
    (PixelsPerInch: 144; Frame: (X: 22; Y: 56); MenuLine: 30; Bar: 26),
    (PixelsPerInch: 168; Frame: (X: 24; Y: 64); MenuLine: 34; Bar: 30),
    (PixelsPerInch: 192; Frame: (X: 26; Y: 71); MenuLine: 39; Bar: 34));

{ The first scale that is not lower than that of the form; the highest one for a form above all of them. }
function ScaleOf(const pForm: TVisualForm): TWindowScale;
begin
  Result:= SCALES[High(SCALES)];
  for var Scale in SCALES do
    if Scale.PixelsPerInch >= pForm.PixelsPerInch.Value then
      Exit(Scale);
end;

{ The right or bottom edge of the aligned controls directly on the form; 0 = there is none. }
function AlignedEdge(const pRoot: TVisualObject; pSide: TWindowSide): Integer;
begin
  Result:= 0;
  for var Child in pRoot.Children do
    if Child.Bounds.Known then
      if (pSide = wsRight) and MatchText(Child.Align, FULL_WIDTH) then
        Result:= Max(Result, Child.Bounds.Rect.Right)
      else if (pSide = wsBottom) and MatchText(Child.Align, FULL_HEIGHT) then
        Result:= Max(Result, Child.Bounds.Rect.Bottom);
end;

{ Takes the menu of the form a line? Not when none of its items is visible, and an MDI child gives its menu to the main window. A menu of another file is
  taken as one that does. }
function HasMenuLine(const pForm: TVisualForm): Boolean;
begin
  var Name:= pForm.Root.Text('Menu');
  Result:= (Name <> '') and not SameText(Name, 'nil') and not SameText(pForm.Root.Text('FormStyle'), 'fsMDIChild');
  if not Result then
    Exit;
  var Menu:= pForm.Find(Name);
  if Menu = nil then
    Exit;
  for var Item in Menu.Children do
    if Item.Flag('Visible') <> vaNo then
      Exit;
  Result:= False;
end;

{ Does the file give the outer size and not the inner one? }
function StoresOuterSize(const pRoot: TVisualObject): Boolean;
begin
  Result:= pRoot.Has('Width') and pRoot.Has('Height') and pRoot.Bounds.Known and not pRoot.Has('ClientWidth') and not pRoot.Has('ClientHeight');
end;

function LeastRoomOf(const pForm: TVisualForm): TPoint;
begin
  var Root:= pForm.Root;
  Result:= Point(Root.Bounds.Rect.Width, Root.Bounds.Rect.Height);
  if SameText(Root.Text('BorderStyle'), 'bsNone') then
    Exit;
  var Scale:= ScaleOf(pForm);
  Result.Offset(-Scale.Frame.X, -Scale.Frame.Y);
  if HasMenuLine(pForm) then
    Result.Offset(0, -Scale.MenuLine);
end;

class function TWindowSize.OfForm(const pForm: TVisualForm): TWindowSize;
begin
  Result:= Default(TWindowSize);
  var Root:= pForm.Root;
  var SetsItself: Boolean:= SameText(Root.Text('WindowState'), 'wsMaximized') or (Root.Flag('AutoSize') = vaYes);
  if (pForm.RootKind <> rkForm) or Root.Incomplete or SetsItself or not StoresOuterSize(Root) then
    Exit;
  var Style:= if Root.Has('BorderStyle') then Root.Text('BorderStyle') else SIZING[0];
  var Menu: Boolean:= not SameText(Style, 'bsDialog') and HasMenuLine(pForm);
  if not MatchText(Style, SIZING) and not MatchText(Style, WITH_FRAME) then { bsNone has no frame }
    Exit;
  Result.Outer:= Point(Root.Bounds.Rect.Width, Root.Bounds.Rect.Height);
  var Now: TPoint:= if MatchText(Style, SIZING) then SIZING_FRAME else FIXED_FRAME;
  var Before: TPoint:= if MatchText(Style, SIZING) then OLD_SIZING_FRAME else FIXED_FRAME;
  if Menu then
  begin
    Now.Offset(0, MENU_LINE);
    Before.Offset(0, OLD_MENU_LINE);
  end;
  Result.Least:= LeastRoomOf(pForm);
  Result.Inside:= Point(Result.Outer.X - Now.X, Result.Outer.Y - Now.Y);
  Result.Drawn:= Point(Result.Outer.X - Before.X, Result.Outer.Y - Before.Y);
  var Stored: TPoint;
  if not Root.DesignSize(Stored) then
    Stored:= Point(AlignedEdge(Root, wsRight), AlignedEdge(Root, wsBottom));
  if (Stored.X <= Result.Outer.X) and (Result.Outer.X - Stored.X <= LARGEST_FRAME) then
    Result.Drawn.X:= Stored.X
  else
    Stored.X:= 0;
  if (Stored.Y <= Result.Outer.Y) and (Result.Outer.Y - Stored.Y <= LARGEST_FRAME) then
    Result.Drawn.Y:= Stored.Y
  else
    Stored.Y:= 0;
  Result.DrawnStored:= (Stored.X > 0) and (Stored.Y > 0);
  Result.AutoScroll:= if Root.Has('AutoScroll') then Root.Flag('AutoScroll') else vaNotKnown;
  { a range that is written brings scroll bars without AutoScroll }
  if (StrToIntDef(Root.Text('HorzScrollBar.Range'), 0) > Result.Inside.X) or (StrToIntDef(Root.Text('VertScrollBar.Range'), 0) > Result.Inside.Y) then
    Result.AutoScroll:= vaYes;
  Result.Known:= (Result.Inside.X > 0) and (Result.Inside.Y > 0);
end;

function TWindowSize.Lost: TPoint;
begin
  Result:= Point(Max(0, Drawn.X - Inside.X), Max(0, Drawn.Y - Inside.Y));
end;

function TWindowSize.RoomAt(const pObj: TVisualObject; pSide: TWindowSide; out pFree: Integer): Boolean;  // dl:ok too-many-exit-points@0e7f -- REVIEWED 2026-12-28 FORMS311: one guard for each reason why the room is not known
begin
  pFree:= 0;
  var Parent:= pObj.Parent;
  var Missing:= if pSide = wsRight then Lost.X else Lost.Y;
  if not Known or (Missing = 0) or (Parent = nil) or not pObj.Bounds.Known then
    Exit(False);

  var InPage:= False;
  var Up:= Parent;
  while Up.Parent <> nil do
  begin
    InPage:= InPage or (Up.Facts.Role = vrPage);
    if Up.Scrolls or Up.Incomplete or (Up.Flag('AutoSize') = vaYes) then
      Exit(False);
    if (Up.Facts.Role <> vrPage) and not MatchText(Up.Align, FOLLOWS[pSide]) then
      Exit(False);
    Up:= Up.Parent;
  end;
  var Room: Integer;
  if Parent.Parent = nil then
    Room:= if pSide = wsRight then Drawn.X else Drawn.Y
  else if Parent.Client.Known then
    Room:= if pSide = wsRight then Parent.Client.Rect.Width else Parent.Client.Rect.Height
  else
    Exit(False);
  { measured with Delphi 13: a tied control stays where the file says while the form opens, unless DesignSize is that of another size, of an ancestor for
    example. A file without DesignSize can be older than Delphi 6, which was not measured }
  var Tied: Boolean:= if pSide = wsRight then (anRight in pObj.Anchors) or (anLeft not in pObj.Anchors) else (anBottom in pObj.Anchors) or (anTop not in pObj.Anchors);
  var Design: TPoint;
  if Tied then
    { a page gets its size when it is shown, after the form was read; then what is tied moves along }
    if InPage then
      Exit(False)
    else if not Parent.DesignSize(Design) then
    begin
      if AutoScroll <> vaYes then
        Exit(False);
    end
    else if Room <> (if pSide = wsRight then Design.X else Design.Y) then
      Exit(False);
  var Then_:= Room - (if pSide = wsRight then pObj.Bounds.Rect.Right else pObj.Bounds.Rect.Bottom);
  pFree:= Then_ - Missing;
  Result:= Then_ >= 0;
end;

function TWindowSize.RoomToLose(const pParent: TVisualObject; pSide: TWindowSide): Integer;
begin
  Result:= 0;
  if not Known then
    Exit;
  var Up:= pParent;
  while Up.Parent <> nil do
  begin
    if Up.Scrolls or (Up.Facts.Role <> vrPage) and not MatchText(Up.Align, FOLLOWS[pSide]) then
      Exit;
    Up:= Up.Parent;
  end;
  Result:= if pSide = wsRight then Max(0, Drawn.X - Least.X) else Max(0, Drawn.Y - Least.Y);
end;

{ How far to the right or down a form with AutoScroll can be scrolled, counted as the VCL does (TControlScrollBar.CalcAutoRange): what is tied to the
  other side does not count. In the coordinates of the file, which move with the position of the scroll bar. }
function ScrollEnd(const pRoot: TVisualObject; pSide: TWindowSide): Integer;
const
  NEAR_DOCK: array[TWindowSide] of string = ('alLeft', 'alTop');
  FAR_DOCK: array[TWindowSide] of string = ('alRight', 'alBottom');
  NEAR_TIE: array[TWindowSide] of TVisualAnchor = (anLeft, anTop);
  FAR_TIE: array[TWindowSide] of TVisualAnchor = (anRight, anBottom);
begin
  Result:= 0;
  var Docked:= 0;
  for var Child in pRoot.Children do
  begin
    if (Child.Shown <> vsShown) or not Child.Bounds.Known then
      Continue;
    var Box:= Child.Bounds.Rect;
    if SameText(Child.Align, FAR_DOCK[pSide]) then
      Inc(Docked, if pSide = wsRight then Box.Width else Box.Height)
    else if SameText(Child.Align, NEAR_DOCK[pSide]) or
      SameText(Child.Align, 'alNone') and (Child.Anchors * [NEAR_TIE[pSide], FAR_TIE[pSide]] = [NEAR_TIE[pSide]]) then
      Result:= Max(Result, if pSide = wsRight then Box.Right else Box.Bottom);
  end;
  Inc(Result, Docked);
end;

function RoomForRepair(const pForm: TVisualForm): TVisualRect;
begin
  var Root:= pForm.Root;
  if (pForm.RootKind <> rkForm) or Root.Incomplete or not StoresOuterSize(Root) then
    Exit(Root.Client);
  if Root.Flag('AutoSize') = vaYes then
    Exit(TVisualRect.NotKnown('the form takes its size from its controls (AutoSize)'));
  var Room:= LeastRoomOf(pForm);
  if (Room.X <= 0) or (Room.Y <= 0) then
    Exit(TVisualRect.NotKnown('the frame of the window takes all of the stored size'));
  var Ends: array[TWindowSide] of Integer;
  var HasBar: array[TWindowSide] of Boolean;
  for var Side:= Low(TWindowSide) to High(TWindowSide) do
  begin
    var ScrollBar:= AXES[Side] + 'ScrollBar.';
    var Size: Integer:= if Side = wsRight then Room.X else Room.Y;
    var Position:= StrToIntDef(Root.Text(ScrollBar + 'Position'), 0);
    { without AutoScroll the file stores how far the form can be scrolled }
    var ScrolledTo:= StrToIntDef(Root.Text(ScrollBar + 'Range'), 0) - Position;
    if Root.Flag('AutoScroll') = vaYes then
      ScrolledTo:= Max(ScrolledTo, ScrollEnd(Root, Side));
    HasBar[Side]:= (ScrolledTo + Position > Size) and (Root.Flag(ScrollBar + 'Visible') <> vaNo);
    Ends[Side]:= if HasBar[Side] then ScrolledTo else Size - Position;
  end;
  if HasBar[wsBottom] and not HasBar[wsRight] then
    Dec(Ends[wsRight], ScaleOf(pForm).Bar);
  if HasBar[wsRight] and not HasBar[wsBottom] then
    Dec(Ends[wsBottom], ScaleOf(pForm).Bar);
  Result:= TVisualRect.Make(Rect(0, 0, Max(0, Ends[wsRight]), Max(0, Ends[wsBottom])));
end;

end.
