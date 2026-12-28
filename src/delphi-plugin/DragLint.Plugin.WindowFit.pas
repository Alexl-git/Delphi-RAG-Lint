unit DragLint.Plugin.WindowFit;

{ IDEDPI28 (2.8): sizes and places for the plugin windows whose content decides how large they are: pop-ups at the caret or the
  pointer, and the forms embedded in the tabs of the drag-lint dock window. The forms start at the resolution of their screen with
  TForm.CreateScaledNew, like every other plugin window (DragLint.Plugin.ThemeHook.NewScaledDialog); this unit answers which
  resolution that is, how wide a control must be for its text, and where a pop-up lies inside the work area of its monitor.
  ToolsAPI-free, so the layout tests can call it. }

interface

uses
  System.Types
  , Winapi.Windows
  , Vcl.Controls
  , Vcl.ExtCtrls
  , Vcl.Forms
  , Vcl.Graphics
  , Vcl.StdCtrls
  ;

const
  /// <summary>What a button needs beside its caption, in pixels at 96 dpi (see FitWidth).</summary>
  BUTTON_EXTRA = 16;
  /// <summary>What a check box needs beside its caption, in pixels at 96 dpi.</summary>
  CHECK_EXTRA  = 24;
  /// <summary>What a drop-down list needs beside its text, in pixels at 96 dpi.</summary>
  COMBO_EXTRA  = 30;

type
  /// <summary>A hint in the colours and the font of the IDE, shown inside the work area of the monitor of its anchor.</summary>
  /// <remarks>Vcl.Controls.THintWindow paints with the Windows colours, measures with the resolution of the active form and may lie
  /// under the task bar. Main thread only.</remarks>
  TIdeHintWindow = class(THintWindow)
  protected
    /// <summary>The text on the themed hint background.</summary>
    procedure Paint; override;
  public
    /// <summary>Where the hint lies for a text.</summary>
    /// <param name="pText">The text; lines are broken at 400 pixels (96 dpi).</param>
    /// <param name="pAt">The wanted top left corner, in screen pixels.</param>
    /// <param name="pWorkArea">The work area it must stay in.</param>
    /// <param name="pPPI">The resolution of that monitor.</param>
    /// <returns>The rectangle, in screen pixels.</returns>
    /// <remarks>Sets the font of the canvas, which Paint uses.</remarks>
    function MeasureHint(const pText: string; const pAt: TPoint; const pWorkArea: TRect; pPPI: Integer): TRect;
    /// <summary>Shows the hint.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pAt">The wanted top left corner, in screen pixels.</param>
    procedure ShowHint(const pText: string; const pAt: TPoint);
  end;

/// <summary>The resolution of the monitor a screen point lies on.</summary>
/// <param name="pAt">The point; coordinates left of or above the main monitor are negative.</param>
/// <returns>Pixels per inch; the nearest monitor answers for a point outside all of them.</returns>
function PPIAt(const pAt: TPoint): Integer;

/// <summary>The work area of the monitor a screen point lies on.</summary>
/// <param name="pAt">The point; coordinates left of or above the main monitor are negative.</param>
/// <returns>The monitor without the task bar, in screen pixels.</returns>
function WorkAreaAt(const pAt: TPoint): TRect;

/// <summary>A pop-up of the given size at a point, moved and if needed made smaller until it lies in the work area.</summary>
/// <param name="pAt">The wanted top left corner.</param>
/// <param name="pWidth">The wanted width in pixels.</param>
/// <param name="pHeight">The wanted height in pixels.</param>
/// <param name="pWorkArea">The work area of its monitor (WorkAreaAt).</param>
/// <returns>The rectangle; never outside pWorkArea.</returns>
function PopupBounds(const pAt: TPoint; pWidth, pHeight: Integer; const pWorkArea: TRect): TRect;

/// <summary>How wide a pop-up may get, however long its longest line is.</summary>
/// <param name="pWorkArea">The work area of its monitor (WorkAreaAt).</param>
/// <param name="pPPI">The resolution of that monitor.</param>
/// <returns>Pixels: 1000 at 96 dpi, but not more than three fifths of the monitor; on a small monitor 480 at 96 dpi, or all of it.</returns>
/// <remarks>HOVER300 (2.10): a hover card with one long line was 3248 pixels wide. Wider text is broken into lines.</remarks>
function PopupMaxWidth(const pWorkArea: TRect; pPPI: Integer): Integer;

/// <summary>A pop-up moved off another window.</summary>
/// <param name="pBounds">The pop-up.</param>
/// <param name="pOther">The window that must stay readable.</param>
/// <param name="pWorkArea">The work area of the monitor (WorkAreaAt).</param>
/// <param name="pGap">The space between the two in pixels.</param>
/// <returns>pBounds, moved below, else above, else right, else left of pOther with the shortest way; pBounds unchanged when
/// the two do not meet, or when it fits on no side.</returns>
/// <remarks>The size stays.</remarks>
function MovedOff(const pBounds, pOther, pWorkArea: TRect; pGap: Integer): TRect;

/// <summary>Is this the class of the Help Insight window of RAD Studio?</summary>
/// <param name="pClass">The class name of a window.</param>
/// <returns>True for that class.</returns>
function IsHelpInsightClass(const pClass: string): Boolean;  // dl:ok unused-public-symbol@955a -- REVIEWED 2026-12-26 W5-5: called by DLTester area v290w41, which is not a member of this project

/// <summary>The Help Insight window RAD Studio shows now.</summary>
/// <returns>Its handle; 0 when there is none.</returns>
/// <remarks>Main thread only.</remarks>
function HelpInsightWindow: HWND;

/// <summary>The resolution a parent is laid out for.</summary>
/// <param name="pHost">The control a form is about to be embedded in.</param>
/// <returns>Pixels per inch of its top form; the screen's when it has none.</returns>
/// <remarks>VCL does not scale a form when it gets its parent, so an embedded form must be created at this resolution.</remarks>
function HostPPI(pHost: TWinControl): Integer;

/// <summary>Puts a form into a parent as a plain child that fills it, and shows it.</summary>
/// <param name="pForm">A form created at HostPPI(pHost).</param>
/// <param name="pHost">The parent, for example a tab sheet.</param>
/// <remarks>Creates the window handle at once: VCL leaves an embedded form without a handle out when its top form moves to a monitor
/// with another resolution, so a tab nobody had opened yet kept the old size.</remarks>
procedure EmbedForm(pForm: TForm; pHost: TWinControl);

/// <summary>Lays out the panels and group boxes of a control that is not on screen yet.</summary>
/// <param name="pParent">The control whose containers are laid out, at every depth.</param>
/// <remarks>VCL moves the controls of a container without a window only when it is shown. If the resolution changes before that,
/// it scales the old places and forgets the outstanding move, so buttons at the right edge end up beside or over it. Creates the
/// windows of the containers only, not of the controls in them.</remarks>
procedure LayOutContainers(pParent: TWinControl);

/// <summary>Gives a form built in code its font before its controls are laid out.</summary>
/// <param name="pForm">The form; its resolution is set.</param>
/// <param name="pHost">The control it will be embedded in; nil for a window of its own.</param>
/// <remarks>The font of the IDE; outside the IDE that of the host, which the form then follows.</remarks>
procedure SetFormFont(pForm: TForm; pHost: TWinControl);

/// <summary>Gives a font the code editor font of the IDE, or Consolas 9 when none is known.</summary>
/// <param name="pFont">The font to change.</param>
/// <param name="pPPI">Pixels per inch it is drawn at.</param>
procedure SetCodeFont(pFont: TFont; pPPI: Integer);

/// <summary>The width of the widest of some texts.</summary>
/// <param name="pFont">The font they are drawn with.</param>
/// <param name="pTexts">The texts, one line each.</param>
/// <param name="pStyle">Styles added to those of the font.</param>
/// <returns>Pixels; 0 without a text.</returns>
function WidestText(pFont: TFont; const pTexts: array of string; pStyle: TFontStyles = []): Integer;

/// <summary>The height of one line of text.</summary>
/// <param name="pFont">The font it is drawn with.</param>
/// <returns>Pixels, with the room for accents and descenders.</returns>
function LineHeight(pFont: TFont): Integer;

/// <summary>The width a control needs for its text in the font it has.</summary>
/// <param name="pControl">The control, already on its parent.</param>
/// <param name="pTexts">Every text it can show.</param>
/// <param name="pMin">The smallest width, in pixels at 96 dpi.</param>
/// <param name="pExtra">Room beside the text (borders, a check box, an arrow), in pixels at 96 dpi.</param>
/// <returns>Pixels at the resolution of the control.</returns>
function FitWidth(pControl: TControl; const pTexts: array of string; pMin, pExtra: Integer): Integer;

/// <summary>The height a control or a row of controls needs for one line of text in the font it has.</summary>
/// <param name="pControl">The control, already on its parent.</param>
/// <param name="pMin">The smallest height, in pixels at 96 dpi.</param>
/// <param name="pExtra">Room above and below the text, in pixels at 96 dpi.</param>
/// <returns>Pixels at the resolution of the control.</returns>
function FitHeight(pControl: TControl; pMin, pExtra: Integer): Integer;

/// <summary>A measure of a layout with fixed places, for the resolution and the font the window has: a dialog unit.</summary>
/// <param name="pControl">The window, or a control on it or owned by it (a page is built before it gets its parent).</param>
/// <param name="pPixels">The measure in pixels at 96 dpi with Segoe UI 9.</param>
/// <returns>Pixels; never less than ScaleValue gives.</returns>
function ScaleToFont(pControl: TControl; pPixels: Integer): Integer;  // dl:ok unused-public-symbol@126f -- REVIEWED 2026-12-25 IDEDPI28: used by the separate programs (rules editor, field repository, DL Console)

/// <summary>Puts a control on its fixed place, each measure through ScaleToFont.</summary>
/// <param name="pControl">The control, already on its parent.</param>
/// <param name="pLeft">Left edge at 96 dpi.</param>
/// <param name="pTop">Top edge at 96 dpi.</param>
/// <param name="pWidth">Width at 96 dpi.</param>
/// <param name="pHeight">Height at 96 dpi.</param>
procedure PlaceAt(pControl: TControl; pLeft, pTop, pWidth, pHeight: Integer);

implementation

uses
  System.Classes
  , System.Math
  , System.StrUtils
  , DragLint.Plugin.ThemeHook
  ;

const
  { pixels at 96 dpi }
  HINT_TEXT_WIDTH = 400;
  HINT_PAD        = 4;
  { THintWindow.ActivateHint adds this to the bottom, whatever the resolution }
  HINT_VCL_BOTTOM = 4;
  FALLBACK_CODE_FONT = 'Consolas';
  { points }
  FALLBACK_CODE_SIZE = 9;
  POINTS_PER_INCH    = 72;
  HINT_FLAGS = DT_LEFT or DT_NOPREFIX or DT_WORDBREAK;

type
  TControlAccess = class(TControl);

function PPIAt(const pAt: TPoint): Integer;
begin
  Result:= Screen.MonitorFromPoint(pAt, mdNearest).PixelsPerInch;
end;

function WorkAreaAt(const pAt: TPoint): TRect;
begin
  Result:= Screen.MonitorFromPoint(pAt, mdNearest).WorkareaRect;
end;

function PopupBounds(const pAt: TPoint; pWidth, pHeight: Integer; const pWorkArea: TRect): TRect;
begin
  var Width: Integer:= Min(pWidth, pWorkArea.Width);
  var Height: Integer:= Min(pHeight, pWorkArea.Height);
  var Left: Integer:= Max(pWorkArea.Left, Min(pAt.X, pWorkArea.Right - Width));
  var Top: Integer:= Max(pWorkArea.Top, Min(pAt.Y, pWorkArea.Bottom - Height));
  Result:= Bounds(Left, Top, Width, Height);
end;

function PopupMaxWidth(const pWorkArea: TRect; pPPI: Integer): Integer;
const
  { pixels at 96 dpi }
  WIDEST = 1000;
  NARROWEST = 480;
  { of the work area }
  SHARE_PERCENT = 60;
  WHOLE_PERCENT = 100;
begin
  Result:= Min(MulDiv(WIDEST, pPPI, USER_DEFAULT_SCREEN_DPI), MulDiv(pWorkArea.Width, SHARE_PERCENT, WHOLE_PERCENT));
  Result:= Min(Max(Result, MulDiv(NARROWEST, pPPI, USER_DEFAULT_SCREEN_DPI)), pWorkArea.Width);
end;

function MovedOff(const pBounds, pOther, pWorkArea: TRect; pGap: Integer): TRect;
begin
  Result:= pBounds;
  if not pBounds.IntersectsWith(pOther) then Exit;
  var Places: TArray<TPoint>:= [Point(pBounds.Left, pOther.Bottom + pGap), Point(pBounds.Left, pOther.Top - pGap - pBounds.Height),
    Point(pOther.Right + pGap, pBounds.Top), Point(pOther.Left - pGap - pBounds.Width, pBounds.Top)];
  for var Place: TPoint in Places do
  begin
    var Moved: TRect:= Bounds(Place.X, Place.Y, pBounds.Width, pBounds.Height);
    if pWorkArea.Contains(Moved) then Exit(Moved);
  end;
end;

function IsHelpInsightClass(const pClass: string): Boolean;
begin
  { coreide370.bpl; RAD Studio 13 shows THelpInsightWindowImpl, a class below THelpInsightWindow }
  Result:= MatchText(pClass, ['THelpInsightWindowImpl', 'THelpInsightWindow']);
end;

{ EnumThreadWindows callback: stores the first visible Help Insight window in the HWND at pFound. }
function TakeHelpInsight(pWnd: HWND; pFound: LPARAM): BOOL; stdcall;
begin
  var Name: array[0..63] of Char;
  Result:= not IsWindowVisible(pWnd) or (GetClassName(pWnd, Name, Length(Name)) = 0) or not IsHelpInsightClass(Name);
  if not Result then PHandle(pFound)^:= pWnd;
end;

function HelpInsightWindow: HWND;
begin
  Result:= 0;
  EnumThreadWindows(MainThreadID, @TakeHelpInsight, LPARAM(@Result));
end;

function HostPPI(pHost: TWinControl): Integer;
begin
  var Top: TCustomForm:= GetParentForm(pHost);
  Result:= if Assigned(Top) then Top.PixelsPerInch else Screen.PixelsPerInch;
end;

procedure EmbedForm(pForm: TForm; pHost: TWinControl);
begin
  pForm.BorderStyle:= bsNone;
  pForm.FormStyle  := fsNormal;
  pForm.Align      := alClient;
  pForm.Parent     := pHost;
  pForm.Visible    := True; { a form built in code starts invisible }
  pForm.HandleNeeded;
  LayOutContainers(pForm);
end;

procedure LayOutContainers(pParent: TWinControl);
begin
  for var I: Integer:= 0 to pParent.ControlCount - 1 do
  begin
    var Child: TControl:= pParent.Controls[I];
    if (Child is not TCustomPanel) and (Child is not TCustomGroupBox) and (Child is not TScrollingWinControl) then Continue;
    TWinControl(Child).HandleNeeded;
    TWinControl(Child).Realign;
    LayOutContainers(TWinControl(Child));
  end;
end;

procedure SetFormFont(pForm: TForm; pHost: TWinControl);
begin
  if Assigned(pHost) then pForm.Font:= TControlAccess(pHost).Font;
  pForm.ParentFont:= True;
  ThemeUiFont(pForm.Font, pForm.PixelsPerInch);
end;

procedure SetCodeFont(pFont: TFont; pPPI: Integer);
begin
  if ThemeCodeFont(pFont, pPPI) then Exit;
  pFont.Name  := FALLBACK_CODE_FONT; // theme-ok: fallback outside the IDE or with no editor font
  pFont.Height:= -MulDiv(FALLBACK_CODE_SIZE, pPPI, POINTS_PER_INCH);
end;

function WidestText(pFont: TFont; const pTexts: array of string; pStyle: TFontStyles): Integer;
begin
  Result:= 0;
  { a bitmap: the canvas of a control needs a window, and creating one here would fix its monitor }
  var Bmp: Vcl.Graphics.TBitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(pFont);
    Bmp.Canvas.Font.Style:= Bmp.Canvas.Font.Style + pStyle;
    for var Text: string in pTexts do Result:= Max(Result, Bmp.Canvas.TextWidth(Text));
  finally
    Bmp.Free;
  end;
end;

function LineHeight(pFont: TFont): Integer;
begin
  var Bmp: Vcl.Graphics.TBitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(pFont);
    Result:= Bmp.Canvas.TextHeight('Wg');
  finally
    Bmp.Free;
  end;
end;

function FitWidth(pControl: TControl; const pTexts: array of string; pMin, pExtra: Integer): Integer;
begin
  Result:= Max(pControl.ScaleValue(pMin), WidestText(TControlAccess(pControl).Font, pTexts) + pControl.ScaleValue(pExtra));
end;

function FitHeight(pControl: TControl; pMin, pExtra: Integer): Integer;
begin
  Result:= Max(pControl.ScaleValue(pMin), LineHeight(TControlAccess(pControl).Font) + pControl.ScaleValue(pExtra));
end;

function FormOf(pControl: TControl): TCustomForm;
begin
  Result:= GetParentForm(pControl);
  var Owner: TComponent:= pControl;
  while not Assigned(Result) and Assigned(Owner) do
  begin
    if Owner is TCustomForm then Result:= TCustomForm(Owner);
    Owner:= Owner.Owner;
  end;
end;

function ScaleToFont(pControl: TControl; pPixels: Integer): Integer;
const
  { SAMPLE_WIDTH: in Segoe UI 9 at 96 dpi, the font fixed layouts are drawn for }
  SAMPLE       = 'The quick brown fox jumps over the lazy dog';
  SAMPLE_WIDTH = 237;
begin
  var Form: TCustomForm:= FormOf(pControl);
  Result:= pControl.ScaleValue(pPixels);
  if not Assigned(Form) then Exit;
  Result:= Max(Form.ScaleValue(pPixels), MulDiv(pPixels, WidestText(TControlAccess(Form).Font, [SAMPLE]), SAMPLE_WIDTH));
end;

procedure PlaceAt(pControl: TControl; pLeft, pTop, pWidth, pHeight: Integer);
begin
  pControl.SetBounds(ScaleToFont(pControl, pLeft), ScaleToFont(pControl, pTop), ScaleToFont(pControl, pWidth), ScaleToFont(pControl, pHeight));
end;

{ ---- TIdeHintWindow ---- }

function TIdeHintWindow.MeasureHint(const pText: string; const pAt: TPoint; const pWorkArea: TRect; pPPI: Integer): TRect;
begin
  Canvas.Font:= Screen.HintFont;
  Canvas.Font.Height:= MulDiv(Canvas.Font.Height, pPPI, Screen.PixelsPerInch);
  ThemeUiFont(Canvas.Font, pPPI);
  var Pad: Integer:= MulDiv(HINT_PAD, pPPI, Screen.DefaultPixelsPerInch);
  var TextRect: TRect:= Rect(0, 0, MulDiv(HINT_TEXT_WIDTH, pPPI, Screen.DefaultPixelsPerInch), 0);
  DrawText(Canvas.Handle, PChar(pText), -1, TextRect, HINT_FLAGS or DT_CALCRECT);
  { the border of the window takes a pixel on each side }
  Result:= PopupBounds(pAt, TextRect.Width + (2 * Pad) + 2, TextRect.Height + (2 * Pad) + 2, pWorkArea);
end;

procedure TIdeHintWindow.ShowHint(const pText: string; const pAt: TPoint);
begin
  var Place: TRect:= MeasureHint(pText, pAt, WorkAreaAt(pAt), PPIAt(pAt));
  Color:= ThemeColor(clInfoBk);
  Dec(Place.Bottom, HINT_VCL_BOTTOM);
  ActivateHint(Place, pText);
end;

procedure TIdeHintWindow.Paint;
begin
  var Area: TRect:= ClientRect;
  Canvas.Brush.Style:= bsSolid;
  Canvas.Brush.Color:= ThemeColor(clInfoBk);
  Canvas.FillRect(Area);
  Canvas.Brush.Style:= bsClear;
  Canvas.Font.Color:= ThemeColor(clInfoText);
  var Pad: Integer:= MulDiv(HINT_PAD, PPIAt(BoundsRect.TopLeft), Screen.DefaultPixelsPerInch);
  InflateRect(Area, -Pad, -Pad);
  var Text: string:= Caption;
  DrawText(Canvas.Handle, PChar(Text), -1, Area, HINT_FLAGS);
end;

end.
