unit DRagLint.Visual.TextPlace;

{ drag-lint 2.10 -- Form Check: which font an object of a form draws with, and where its text lies. The rules are those of the
  VCL as measured in the tester (area v300formtext); what a form file does not say stays "not known" with a reason. }

interface

uses
  System.Types
, DRagLint.Visual.Model
, DRagLint.Visual.Text
  ;

type
  /// <summary>The font an object draws with, or why it is not known.</summary>
  TVisualFontAnswer = record
    /// <summary>Can Font be used?</summary>
    Known: Boolean;
    /// <summary>Not known: the reason. Known: '' or, when a part of it is assumed, what was assumed. No full stop.</summary>
    Why: string;
    /// <summary>The font.</summary>
    Font: TVisualFont;
    /// <summary>The object whose values give the font: the object itself, a parent, the form or a style controller. nil for the
    /// default font of Delphi.</summary>
    From: TVisualObject;
    /// <summary>A font that is known.</summary>
    /// <param name="pFont">The font.</param>
    /// <param name="pFrom">See From.</param>
    /// <param name="pAssumed">What was assumed; '' for nothing.</param>
    /// <returns>The answer.</returns>
    class function Make(const pFont: TVisualFont; const pFrom: TVisualObject; const pAssumed: string = ''): TVisualFontAnswer; static;
    /// <summary>A font that is not known.</summary>
    /// <param name="pWhy">The reason.</param>
    /// <returns>The answer.</returns>
    class function NotKnown(const pWhy: string): TVisualFontAnswer; static;
  end;

  /// <summary>The text of an object: where it lies and how much room it has.</summary>
  /// <remarks>All rectangles count from the top left corner of the parent's client area, as TVisualObject.Bounds does. They mean
  /// something only when Known is True.</remarks>
  TVisualTextPlace = record
    /// <summary>Was the text placed?</summary>
    Known: Boolean;
    /// <summary>Not known: the reason. Known: '' or what was assumed about the font. No full stop.</summary>
    Why: string;
    /// <summary>The caption.</summary>
    Text: string;
    /// <summary>The font.</summary>
    Font: TVisualFontAnswer;
    /// <summary>How the control draws the text.</summary>
    Style: TVisualTextStyle;
    /// <summary>The measured text.</summary>
    Size: TVisualTextSize;
    /// <summary>Does the control take the size of its text?</summary>
    AutoSize: Boolean;
    /// <summary>The control: as stored, or with AutoSize the size the text gives it.</summary>
    Bounds: TRect;
    /// <summary>The part of the control the text may use: without its glyph, border and padding.</summary>
    Room: TRect;
    /// <summary>The text box. Wider or higher than Room when the text does not fit.</summary>
    Box: TRect;
    /// <summary>The pixels the text would draw if nothing cut it.</summary>
    Ink: TRect;
  end;

  /// <summary>What the AnchorX or AnchorY of a DevExpress label does when the form is loaded.</summary>
  /// <remarks>auNone: the form file has none. auStored: Left or Top counts, the anchor is only written along. auLive: the label takes its place from the
  /// anchor and the size of its text. auNotSure: with the values of the form file this cannot be told.</remarks>
  TAnchorUse = (auNone, auStored, auLive, auNotSure);

  /// <summary>AnchorX or AnchorY of a label.</summary>
  TAnchorPoint = record
    /// <summary>What it does.</summary>
    Use: TAnchorUse;
    /// <summary>The point as written.</summary>
    At: Integer;
    /// <summary>Is it the middle of the label? False: its right or bottom edge.</summary>
    Centred: Boolean;
    /// <summary>auNotSure: why, without a full stop.</summary>
    Why: string;
    /// <summary>Where a label of a size starts that hangs on the point.</summary>
    /// <param name="pSize">Its width or height.</param>
    /// <returns>Left or Top.</returns>
    function StartOf(pSize: Integer): Integer;
    /// <summary>The point that Delphi writes for a label.</summary>
    /// <param name="pStart">Its Left or Top.</param>
    /// <param name="pSize">Its Width or Height.</param>
    /// <returns>AnchorX or AnchorY.</returns>
    function PointOf(pStart, pSize: Integer): Integer;
  end;

/// <summary>Reads what AnchorX or AnchorY of an object does.</summary>
/// <param name="pObj">The object, after TVisualForm.Calculate.</param>
/// <param name="pAcross">True: AnchorX; False: AnchorY.</param>
/// <returns>The answer; Use = auNone when the property is not written.</returns>
/// <remarks>As TcxCustomEdit.DoSetSize does it: the anchor sets the place of a label that takes the size of its text along both axes, does not break its lines and is
/// not tied to two sides of its parent.</remarks>
function AnchorPointOf(const pObj: TVisualObject; pAcross: Boolean): TAnchorPoint;

/// <summary>The font of a form that stores none.</summary>
/// <param name="pCompilerVersion">CompilerVersion of the Delphi the project belongs to (37 = Delphi 13); 0 = not known.</param>
/// <returns>Delphi 13: Segoe UI 9 points. For all others the font is assumed and Why says so.</returns>
function DefaultFormFont(pCompilerVersion: Integer): TVisualFontAnswer;

/// <summary>The font an object draws with.</summary>
/// <param name="pObj">The object.</param>
/// <param name="pPixelsPerInch">TVisualForm.PixelsPerInch.Value: turns Font.Size into a height.</param>
/// <param name="pDefault">The font of a form that stores none: DefaultFormFont.</param>
/// <returns>Its own font; else that of its style controller; else that of the default style controller; else that of the nearest parent. A sub-property the file omits comes
/// from the parent, because the VCL gives a new control the font of its parent before it reads its values. A DevExpress control with ParentFont = False and
/// no font from any of these takes pDefault, not the font of its parent (measured with DevExpress for Delphi 13).</returns>
function EffectiveFont(const pObj: TVisualObject; pPixelsPerInch: Integer; const pDefault: TVisualFontAnswer): TVisualFontAnswer;

/// <summary>The written values of a font property over another font.</summary>
/// <param name="pObj">The object.</param>
/// <param name="pPrefix">The property with its dot: TitleFont.</param>
/// <param name="pPixelsPerInch">Of the form.</param>
/// <param name="pBase">What counts where nothing is written.</param>
/// <returns>The font.</returns>
function FontUnder(const pObj: TVisualObject; const pPrefix: string; pPixelsPerInch: Integer; const pBase: TVisualFont): TVisualFont;

/// <summary>The height of a line in the font of an object.</summary>
/// <param name="pObj">The object.</param>
/// <param name="pPixelsPerInch">TVisualForm.PixelsPerInch.Value.</param>
/// <param name="pWhy">What was assumed about the font, or why the height is not known; '' = known for sure. No full stop.</param>
/// <returns>Pixels; 0 = not known, because the font is not or is not installed here.</returns>
/// <remarks>Thread-safe.</remarks>
function LineHeightOf(const pObj: TVisualObject; pPixelsPerInch: Integer; out pWhy: string): Integer; overload;

/// <summary>The height of a line in a font.</summary>
/// <param name="pFont">The font.</param>
/// <returns>Pixels; 0 = the font is not installed here.</returns>
/// <remarks>Thread-safe.</remarks>
function LineHeightOf(const pFont: TVisualFont): Integer; overload;

/// <summary>In how many rows a TPageControl with MultiLine = True puts its tabs.</summary>
/// <param name="pPages">The page control.</param>
/// <param name="pTabs">Its pages with a tab, in their order.</param>
/// <param name="pPixelsPerInch">Of the form.</param>
/// <param name="pRoom">The width of the control, the height when the tabs stand at a side.</param>
/// <param name="pAtSide">Do they stand at the left or right?</param>
/// <param name="pWhy">Why it is not known, else ''.</param>
/// <returns>0 = not known.</returns>
/// <remarks>Measured on 384 page controls in four fonts and three sizes on Windows 11, with and without a theme: every one of 312 with tabs at the top or bottom has
/// this number of rows. The turned letters at a side are up to 7 pixels wider or narrower, so there a break that depends on them is not known.</remarks>
function TabRowsOf(const pPages: TVisualObject; const pTabs: TArray<TVisualObject>; pPixelsPerInch, pRoom: Integer; pAtSide: Boolean; out pWhy: string): Integer;

/// <summary>Measures and places the text of a label, static text, button, check box, radio button or group box.</summary>
/// <param name="pMeter">Measures the text.</param>
/// <param name="pObj">The object, after TVisualForm.Calculate.</param>
/// <param name="pPixelsPerInch">TVisualForm.PixelsPerInch.Value.</param>
/// <param name="pDefault">The font of a form that stores none.</param>
/// <param name="pGuess">For a caller that says that the answer is not certain: place a place holder as it stands in the form file, a label of an own class as a
/// TLabel, and a text whose font is not installed with the font Windows takes instead.</param>
/// <returns>Not known, with the reason, for: another role, a place holder as caption, a font that is not known or not installed,
/// a place or padding that is not known. Whether code sets the caption is not looked at here.</returns>
function PlaceText(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch: Integer; const pDefault: TVisualFontAnswer; pGuess: Boolean = False): TVisualTextPlace;

implementation

uses
  System.Classes
, System.SysUtils
, System.StrUtils
, System.SyncObjs
, System.Math
  ;

const
  OWN_FONT = 'Font.';
  STYLE_FONT = 'Style.Font.';
  COMPILER_DELPHI_7 = 15;
  COMPILER_DELPHI_13 = 37;
  DEFAULT_PPI = 96;
  CHECK_BOX = 13;
  { a frame of 1 pixel and 4 beside the text }
  BANNER_EDGE = 5;
  CHECK_GAP = 3;
  BUTTON_WRAP = 2;  // measured on 270 captions: with a theme a TButton breaks its lines 2 pixels before its margins; 4 without
  STATIC_TEXT_BORDERS = 4;  // TCustomStaticText.AdjustBounds: 4 * SM_CXBORDER

type
  TVerticalPlace = (vpTop, vpMiddle, vpBottom);

{ ---------- answers ---------- }

class function TVisualFontAnswer.Make(const pFont: TVisualFont; const pFrom: TVisualObject; const pAssumed: string): TVisualFontAnswer;
begin
  Result.Known:= True;
  Result.Why:= pAssumed;
  Result.Font:= pFont;
  Result.From:= pFrom;
end;

class function TVisualFontAnswer.NotKnown(const pWhy: string): TVisualFontAnswer;
begin
  Result:= Default(TVisualFontAnswer);
  Result.Why:= pWhy;
end;

{ ---------- font ---------- }

function DefaultFormFont(pCompilerVersion: Integer): TVisualFontAnswer;
const
  SMALL = 8;
  NORMAL = 9;
begin
  if pCompilerVersion >= COMPILER_DELPHI_13 then
    Exit(TVisualFontAnswer.Make(TVisualFont.Make('Segoe UI', TVisualFont.HeightOfSize(NORMAL, DEFAULT_PPI)), nil));
  var Name:= if (pCompilerVersion > 0) and (pCompilerVersion < COMPILER_DELPHI_7) then 'MS Sans Serif' else 'Tahoma';
  Result:= TVisualFontAnswer.Make(TVisualFont.Make(Name, TVisualFont.HeightOfSize(SMALL, DEFAULT_PPI)), nil,
    'the form stores no font; assumed ' + Name + ' 8, the default of its Delphi version was not measured');
end;

function StoresFont(const pObj: TVisualObject; const pPrefix: string): Boolean;
begin
  Result:= pObj.Has(pPrefix + 'Name') or pObj.Has(pPrefix + 'Height') or pObj.Has(pPrefix + 'Size') or pObj.Has(pPrefix + 'Style');
end;

{ The written values over a base font. }
function StoredFont(const pObj: TVisualObject; const pPrefix: string; pPixelsPerInch: Integer; const pBase: TVisualFont): TVisualFont;
begin
  Result:= pBase;
  if pObj.Has(pPrefix + 'Style') then
    Result:= TVisualFont.Make(pBase.Name, pBase.Height, pObj.Text(pPrefix + 'Style'));
  if pObj.Has(pPrefix + 'Name') then
    Result.Name:= pObj.Text(pPrefix + 'Name');
  Result.Height:= StrToIntDef(pObj.Text(pPrefix + 'Height'), Result.Height);
  var Size: Integer;
  if not pObj.Has(pPrefix + 'Height') and TryStrToInt(pObj.Text(pPrefix + 'Size'), Size) then
    Result.Height:= TVisualFont.HeightOfSize(Size, pPixelsPerInch);
end;

function FontUnder(const pObj: TVisualObject; const pPrefix: string; pPixelsPerInch: Integer; const pBase: TVisualFont): TVisualFont;
begin
  Result:= StoredFont(pObj, pPrefix, pPixelsPerInch, pBase);
end;

function EffectiveFont(const pObj: TVisualObject; pPixelsPerInch: Integer; const pDefault: TVisualFontAnswer): TVisualFontAnswer;
const
  DEVEXPRESS = 'Tcx';
begin
  Result:= if pObj.Parent = nil then pDefault else EffectiveFont(pObj.Parent, pPixelsPerInch, pDefault);
  for var Prefix in [STYLE_FONT, OWN_FONT] do
    if StoresFont(pObj, Prefix) then
    begin
      var Whole: Boolean:= pObj.Has(Prefix + 'Name') and (pObj.Has(Prefix + 'Height') or pObj.Has(Prefix + 'Size'));
      if Result.Known or Whole then
        Exit(TVisualFontAnswer.Make(StoredFont(pObj, Prefix, pPixelsPerInch, Result.Font), pObj, if Whole then '' else Result.Why));
      Exit;
    end;
  if pObj.Has('Style.StyleController') then
  begin
    var Controller:= pObj.StyleController;
    if Controller = nil then
      Exit(TVisualFontAnswer.NotKnown(if pObj.StyleControllerWhy <> '' then pObj.StyleControllerWhy
        else 'the style controller ' + pObj.Text('Style.StyleController') + ' was not found'));
    if StoresFont(Controller, STYLE_FONT) then
      Exit(TVisualFontAnswer.Make(StoredFont(Controller, STYLE_FONT, pPixelsPerInch, Result.Font), Controller));
  end;
  if (pObj.DefaultController <> nil) and StoresFont(pObj.DefaultController, STYLE_FONT) then
    Exit(TVisualFontAnswer.Make(StoredFont(pObj.DefaultController, STYLE_FONT, pPixelsPerInch, Result.Font), pObj.DefaultController));
  { ParentFont = False written without a font: a control of the VCL keeps what it got from its parent, one of DevExpress goes back to the
    default font of Delphi. A class that never takes the font of its parent starts with that font. }
  if (pObj.Parent <> nil) and (pObj.Flag('ParentFont') = vaNo) and (not pObj.Has('ParentFont') or StartsText(DEVEXPRESS, pObj.ClsName)) then
    Result:= pDefault;
end;

var
  GMeter: TVisualTextMeter; { made at the first question: it lists the fonts of the machine }

function SharedMeter: TVisualTextMeter;
begin
  if GMeter = nil then
  begin
    var Made:= TVisualTextMeter.Create;
    if TInterlocked.CompareExchange<TVisualTextMeter>(GMeter, Made, nil) <> nil then
      Made.Free; { another thread was faster }
  end;
  Result:= GMeter;
end;

function LineHeightOf(const pFont: TVisualFont): Integer;
begin
  var Size:= SharedMeter.Measure(pFont, '', TVisualTextStyle.Plain);
  Result:= if Size.Measured then Size.LineHeight else 0;
end;

function LineHeightOf(const pObj: TVisualObject; pPixelsPerInch: Integer; out pWhy: string): Integer;
begin
  Result:= 0;
  var Font:= EffectiveFont(pObj, pPixelsPerInch, DefaultFormFont(0));
  pWhy:= Font.Why;
  if not Font.Known then
    Exit;
  var Size:= SharedMeter.Measure(Font.Font, '', TVisualTextStyle.Plain);
  if Size.Measured then
    Result:= Size.LineHeight
  else
    pWhy:= Font.Font.Name + ' is not installed here';
end;

type
  { how Windows sets the tabs of one style }
  TTabSetting = record
    { between two tabs, and what the row keeps free at its end }
    Gap, Edge: Integer;
  end;

{ The rows that tabs of these widths take. }
function RowsFor(const pWidths: TArray<Integer>; pRoom: Integer; const pSetting: TTabSetting): Integer;
begin
  Result:= 1;
  var At:= 0;
  for var Width in pWidths do
  begin
    if (At > 0) and (At + Width > pRoom - pSetting.Edge) then
    begin
      Inc(Result);
      At:= 0;
    end;
    Inc(At, Width + pSetting.Gap);
  end;
end;

function TabRowsOf(const pPages: TVisualObject; const pTabs: TArray<TVisualObject>; pPixelsPerInch, pRoom: Integer; pAtSide: Boolean; out pWhy: string): Integer;
const
  AROUND = 12;        { the room beside the text }
  LEAST_LETTERS = 6;  { a tab is never narrower than so many average letters }
  AROUND_PICTURE = 6;
  PICTURE_WIDTH = 16; { TCustomImageList omits it }
  TURNED_LESS = 4;
  TURNED_MORE = 3;
  TABS: TTabSetting = (Gap: 0; Edge: 5);
  BUTTONS: TTabSetting = (Gap: 3; Edge: 3);
  FLAT_BUTTONS: TTabSetting = (Gap: 8; Edge: 7);
begin
  pWhy:= '';
  if Length(pTabs) < 2 then
    Exit(1);
  var Font:= EffectiveFont(pPages, pPixelsPerInch, DefaultFormFont(0));
  pWhy:= Font.Why;
  if not Font.Known then
    Exit(0);
  var Given:= StrToIntDef(pPages.Text('TabWidth'), 0);
  var HasPictures: Boolean:= pPages.Text('Images') <> '';
  if pAtSide and HasPictures then
  begin
    pWhy:= Format('the pictures of the tabs of %s have a size that is not known', [pPages.ObjName]);
    Exit(0);
  end;
  var Least, Most: TArray<Integer>;
  for var Tab in pTabs do
  begin
    var Size:= SharedMeter.Measure(Font.Font, Tab.Text('Caption'), TVisualTextStyle.Plain);
    if not Size.Measured then
    begin
      pWhy:= Font.Font.Name + ' is not installed here';
      Exit(0);
    end;
    var Text: Integer:= if Tab.Text('Caption') = '' then 0 else Size.Width;
    var Picture: Integer:= if HasPictures and (Tab.Text('ImageIndex') <> '-1') then PICTURE_WIDTH + AROUND_PICTURE else 0;
    var Width:= if Given > 0 then Given else Max(LEAST_LETTERS * Size.AverageWidth, Text + Picture) + AROUND;
    Least:= Least + [Width - if pAtSide then TURNED_LESS else 0];
    Most:= Most + [Width + if pAtSide then TURNED_MORE else 0];
  end;
  var Setting:= if SameText(pPages.Text('Style'), 'tsButtons') then BUTTONS else if SameText(pPages.Text('Style'), 'tsFlatButtons') then FLAT_BUTTONS else TABS;
  Result:= RowsFor(Least, pRoom, Setting);
  if RowsFor(Most, pRoom, Setting) <> Result then
  begin
    pWhy:= Format('the tabs of %s can stand in more than one row', [pPages.ObjName]);
    Result:= 0;
  end;
end;

{ ---------- place ---------- }

function AlignmentOf(const pObj: TVisualObject): TAlignment;
begin
  var Written:= pObj.Text(if pObj.Has('Properties.Alignment.Horz') then 'Properties.Alignment.Horz' else 'Alignment');
  Result:= if SameText(Written, 'taRightJustify') then taRightJustify else if SameText(Written, 'taCenter') then taCenter else taLeftJustify;
end;

function LayoutOf(const pObj: TVisualObject): TVerticalPlace;
begin
  var Written:= pObj.Text(if pObj.Has('Properties.Alignment.Vert') then 'Properties.Alignment.Vert' else 'Layout');
  Result:= if MatchText(Written, ['tlCenter', 'taVCenter']) then vpMiddle else if MatchText(Written, ['tlBottom', 'taBottomJustify']) then vpBottom else vpTop;
end;

{ TBitBtn and TcxButton draw their text without Windows; they are the buttons with a picture property. }
function DrawsItself(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Publishes('Glyph') = vaYes) or (pObj.Facts.Publishes('OptionsImage') = vaYes);
end;

function StyleOf(const pObj: TVisualObject; pRoomWidth: Integer): TVisualTextStyle;
begin
  Result:= TVisualTextStyle.Plain;
  Result.ShowAccelChar:= not SameText(pObj.Text('ShowAccelChar'), 'False') and not SameText(pObj.Text('Properties.ShowAccelChar'), 'False');
  { Windows breaks the text of a TStaticText at blanks, with no property for it }
  Result.WordWrap:= (pObj.Facts.Role = vrStaticText) or (pObj.Flag('WordWrap') = vaYes) or (pObj.Flag('Properties.WordWrap') = vaYes);
  { measured: a TButton, a check box and a TcxLabel break a word that is too long for the line; every other control lets it stand out }
  var NativeButton: Boolean:= (pObj.Facts.Role = vrButton) and not DrawsItself(pObj);
  Result.BreaksWords:= Result.WordWrap and (NativeButton or (pObj.Facts.Role = vrCheck) or (pObj.Flag('Properties.WordWrap') = vaYes));
  Result.BoxWidth:= Max(0, pRoomWidth - (if NativeButton then BUTTON_WRAP else 0));
  if pObj.Facts.Role in [vrLabel, vrStaticText] then
    Result.Alignment:= AlignmentOf(pObj);
end;

{ The room between the edges of the control and its text. With the text left of the box the box alone is on the right side, and
  the text starts where the padding goes beyond box and gap: measured with and without a theme (margintool). }
function PaddingOf(const pObj: TVisualObject): TRect;
begin
  Result:= pObj.Facts.TextPadding;
  if (pObj.Facts.Role = vrCheck) and SameText(pObj.Text('Alignment'), 'taLeftJustify') then
    Result:= TRect.Create(Max(0, Result.Left - CHECK_BOX - CHECK_GAP), Result.Top, CHECK_BOX, Result.Bottom);
  { the group boxes of Raize; the styles gsStandard and gsFlat keep the padding of the class }
  if pObj.Facts.Role = vrGroup then
    case IndexText(pObj.Text('GroupStyle'), ['gsTopLine', 'gsUnderline', 'gsBanner']) of
      0, 1: Result.Left:= 0;
      2: Result:= TRect.Create(BANNER_EDGE, Result.Top, BANNER_EDGE, Result.Bottom);
    end;
end;

{ ---------- AnchorX, AnchorY ---------- }

function TAnchorPoint.StartOf(pSize: Integer): Integer;
begin
  Result:= At - (if Centred then (pSize + 1) div 2 else pSize);
end;

function TAnchorPoint.PointOf(pStart, pSize: Integer): Integer;
begin
  Result:= pStart + (if Centred then (pSize + 1) div 2 else pSize);
end;

function AnchorPointOf(const pObj: TVisualObject; pAcross: Boolean): TAnchorPoint;
const
  DEVEXPRESS = 'Tcx';
  NAMES: array[Boolean] of string = ('AnchorY', 'AnchorX');
  ALIGNMENTS: array[Boolean] of string = ('Properties.Alignment.Vert', 'Properties.Alignment.Horz');
  CENTRES: array[Boolean] of string = ('taVCenter', 'taCenter');
  ENDS: array[Boolean] of string = ('taBottomJustify', 'taRightJustify');
begin
  Result:= Default(TAnchorPoint);
  var Written: TVisualProp;
  if not pObj.Find(NAMES[pAcross], Written) then
    Exit;
  var Point:= 0;
  var Tied:= pObj.Text(ALIGNMENTS[pAcross]);
  var AcrossTied: Boolean:= [anLeft, anRight] <= pObj.Anchors;
  var DownTied: Boolean:= [anTop, anBottom] <= pObj.Anchors;
  var Stored: Boolean:= (pObj.Flag('AutoSize') = vaNo) or not SameText(pObj.Align, 'alNone') or AcrossTied;
  var Doubt:= '';
  if (pObj.Facts.Role <> vrLabel) or not StartsText(DEVEXPRESS, pObj.ClsName) then
    Doubt:= 'what ' + pObj.ClsName + ' does with it was not measured'
  else if not TryStrToInt(Written.Text, Point) then
    Doubt:= 'is no whole number'
  else if pObj.Has('RepositoryItem') then
    Doubt:= 'the alignment can come from ' + pObj.Text('RepositoryItem')
  else if not MatchText(Tied, [CENTRES[pAcross], ENDS[pAcross]]) then
    Doubt:= 'the text is not set to that side, so the point is an old one'
  else if not Stored and (pObj.Flag('AutoSize') <> vaYes) then
    Doubt:= 'whether the label takes the size of its text is not known'
  else if not Stored and ((pObj.Flag('Properties.WordWrap') <> vaNo) or DownTied) then
    Doubt:= 'the label takes a part of its size from its text';
  if Doubt = '' then
  begin
    Result.At:= Point;
    Result.Centred:= SameText(Tied, CENTRES[pAcross]);
    Result.Use:= if Stored then auStored else auLive;
  end
  else
  begin
    Result.Why:= NAMES[pAcross] + ' is written and ' + Doubt;
    Result.Use:= auNotSure;
  end;
end;

{ The size an AutoSize control takes; the right edge stays when the text is set to the right. }
function AutoBounds(const pMeter: TVisualTextMeter; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pPadding: TRect): TRect;
begin
  var Width:= pPlace.Size.Width + pPadding.Left + pPadding.Right;
  var Height:= pPlace.Size.Height + pPadding.Top + pPadding.Bottom;
  if pObj.Facts.Role = vrStaticText then
  begin
    { TCustomStaticText.AdjustBounds measures the caption as one line with its ampersands }
    var Raw:= TVisualTextStyle.Plain;
    Raw.ShowAccelChar:= False;
    var Line:= pMeter.Measure(pPlace.Font.Font, pPlace.Text, Raw);
    Width:= Line.Width + STATIC_TEXT_BORDERS;
    Height:= Line.Height + STATIC_TEXT_BORDERS;
  end;
  Result:= TRect.Create(TPoint.Create(pObj.Left.Value, pObj.Top.Value), Width, Height);
  var Across:= AnchorPointOf(pObj, True);
  if Across.Use = auLive then
    Result.SetLocation(Across.StartOf(Width), Result.Top)
  else if (pPlace.Style.Alignment = taRightJustify) and (pObj.Facts.Role = vrLabel) and pObj.Width.Known then
    Result.Offset(pObj.Width.Value - Width, 0);
  var Down:= AnchorPointOf(pObj, False);
  if Down.Use = auLive then
    Result.SetLocation(Result.Left, Down.StartOf(Height));
end;

{ Puts the text box into the room. A text wider than the room leaves it on the side it is not tied to. }
procedure PlaceBox(var pPlace: TVisualTextPlace; pAcross: TAlignment; pDown: TVerticalPlace);
begin
  var X:= pPlace.Room.Left;
  if pAcross = taRightJustify then
    X:= pPlace.Room.Right - pPlace.Size.Width
  else if pAcross = taCenter then
    X:= X + (pPlace.Room.Width - pPlace.Size.Width) div 2;
  var Y:= pPlace.Room.Top;
  if pDown = vpBottom then
    Y:= pPlace.Room.Bottom - pPlace.Size.Height
  else if pDown = vpMiddle then
    Y:= Y + (pPlace.Room.Height - pPlace.Size.Height) div 2;
  pPlace.Box:= TRect.Create(TPoint.Create(X, Y), pPlace.Size.Width, pPlace.Size.Height);
  pPlace.Ink:= pPlace.Size.Ink;
  if not pPlace.Ink.IsEmpty then
    pPlace.Ink.Offset(X, Y);
end;

{ Why the text of an object cannot be placed, before anything is measured; '' = it can. }
function Obstacle(const pObj: TVisualObject; pAutoSize, pGuess: Boolean): string;
begin
  Result:= '';
  if pObj.Facts.Role not in [vrLabel, vrStaticText, vrButton, vrCheck, vrGroup] then
    Result:= 'the text of ' + pObj.ClsName + ' is not looked at'
  else if not pGuess and not pObj.CaptionStays and IsPlaceholderCaption(pObj.Text('Caption'), pObj.ObjName, pObj.ClsName) then
    Result:= 'the caption is a place holder, the text at run time is not known'
  else if not pObj.Facts.TextPaddingKnown and not (pGuess and (pObj.Facts.Role = vrLabel)) then
    Result:= 'the distance between border and text of ' + pObj.ClsName + ' is not known'
  else if (pObj.Facts.Role = vrCheck) and SameText(pObj.Text('Properties.Alignment'), 'taLeftJustify') then
    Result:= 'the text left of the box of ' + pObj.ClsName + ' was not measured'
  else if not pObj.Left.Known then
    Result:= pObj.Left.Why
  else if not pObj.Top.Known then
    Result:= pObj.Top.Why
  else if not pAutoSize and not pObj.Bounds.Known then
    Result:= pObj.Bounds.Why;
end;

function WhyNotMeasured(const pSize: TVisualTextSize; const pFont: TVisualFont): string;
begin
  Result:= if pSize.Status = vtFontMissing then 'font ' + pFont.Name + ' is not installed on this machine' else 'Windows could not measure the text';
end;

function PlaceText(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch: Integer; const pDefault: TVisualFontAnswer; pGuess: Boolean): TVisualTextPlace;
begin
  Result:= Default(TVisualTextPlace);
  Result.Text:= pObj.Text('Caption');
  Result.AutoSize:= pObj.Flag('AutoSize') = vaYes;
  Result.Why:= Obstacle(pObj, Result.AutoSize, pGuess);
  if Result.Why <> '' then
    Exit;
  Result.Font:= EffectiveFont(pObj, pPixelsPerInch, pDefault);
  Result.Why:= Result.Font.Why;
  if not Result.Font.Known then
    Exit;
  var Padding:= PaddingOf(pObj);
  Result.Style:= StyleOf(pObj, pObj.Width.Value - Padding.Left - Padding.Right);
  Result.Style.AnyFont:= pGuess;
  if Result.AutoSize and Result.Style.WordWrap and not pObj.Width.Known then
  begin
    Result.Why:= pObj.Width.Why;
    Exit;
  end;
  if Result.AutoSize and (pObj.Facts.Role = vrStaticText) then
    Result.Style.WordWrap:= False;
  Result.Size:= pMeter.Measure(Result.Font.Font, Result.Text, Result.Style);
  if not Result.Size.Measured then
  begin
    Result.Why:= WhyNotMeasured(Result.Size, Result.Font.Font);
    Exit;
  end;
  Result.Bounds:= if Result.AutoSize then AutoBounds(pMeter, pObj, Result, Padding) else pObj.Bounds.Rect;
  Result.Room:= TRect.Create(Result.Bounds.Left + Padding.Left, Result.Bounds.Top + Padding.Top, Result.Bounds.Right - Padding.Right,
    Result.Bounds.Bottom - Padding.Bottom);
  case pObj.Facts.Role of
    vrButton: PlaceBox(Result, taCenter, vpMiddle);
    vrCheck: PlaceBox(Result, taLeftJustify, vpMiddle);
    vrLabel: PlaceBox(Result, Result.Style.Alignment, LayoutOf(pObj));
    vrStaticText: PlaceBox(Result, Result.Style.Alignment, vpTop);
  else
    PlaceBox(Result, taLeftJustify, vpTop);
  end;
  Result.Known:= True;
end;

initialization

finalization
  GMeter.Free;

end.
