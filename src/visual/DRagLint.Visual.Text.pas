unit DRagLint.Visual.Text;

{ drag-lint 2.10 -- Form Check: the size of a text as Windows draws it in a control, without starting the form.
  Draws into memory only; no window. }

interface

uses
  System.Classes
, System.Types
, DRagLint.Report.Fonts
  ;

type
  /// <summary>A font as a form file stores it.</summary>
  TVisualFont = record
    /// <summary>TFont.Name.</summary>
    Name: string;
    /// <summary>TFont.Height: negative = size of the characters, positive = height of the line.</summary>
    Height: Integer;
    /// <summary>fsBold in TFont.Style.</summary>
    Bold: Boolean;
    /// <summary>fsItalic in TFont.Style.</summary>
    Italic: Boolean;
    /// <summary>fsUnderline in TFont.Style.</summary>
    Underline: Boolean;
    /// <summary>fsStrikeOut in TFont.Style.</summary>
    StrikeOut: Boolean;
    /// <summary>A font from the values of a form file.</summary>
    /// <param name="pName">Font.Name.</param>
    /// <param name="pHeight">Font.Height.</param>
    /// <param name="pStyle">Font.Style as the file writes it ([fsBold, fsItalic]); '' = none.</param>
    /// <returns>The font.</returns>
    class function Make(const pName: string; pHeight: Integer; const pStyle: string = ''): TVisualFont; static;
    /// <summary>TFont.Height of a TFont.Size.</summary>
    /// <param name="pSize">Font.Size in points.</param>
    /// <param name="pPixelsPerInch">PixelsPerInch of the form.</param>
    /// <returns>The height, rounded as TFont.SetSize does.</returns>
    class function HeightOfSize(pSize, pPixelsPerInch: Integer): Integer; static;
  end;

  /// <summary>How a control draws its text.</summary>
  TVisualTextStyle = record
    /// <summary>Lines are broken at BoxWidth.</summary>
    WordWrap: Boolean;
    /// <summary>A word wider than BoxWidth goes on in the next line instead of standing out. Needs WordWrap.</summary>
    BreaksWords: Boolean;
    /// <summary>Width of the box a wrapped text is broken at; without WordWrap it has no effect.</summary>
    BoxWidth: Integer;
    /// <summary>An ampersand underlines the next character and is not drawn.</summary>
    ShowAccelChar: Boolean;
    /// <summary>Place of the shorter lines of a text with several lines.</summary>
    Alignment: TAlignment;
    /// <summary>Measure with the font Windows takes instead when the font is not installed, for a caller that says that it is a guess.</summary>
    AnyFont: Boolean;
    /// <summary>The style of a TLabel as it is created: one line, accelerator, left.</summary>
    /// <returns>The style.</returns>
    class function Plain: TVisualTextStyle; static;
    /// <summary>The style of a label with WordWrap.</summary>
    /// <param name="pBoxWidth">Width of the label.</param>
    /// <returns>The style.</returns>
    class function Wrapped(pBoxWidth: Integer): TVisualTextStyle; static;
  end;

  /// <summary>Was the text measured?</summary>
  /// <remarks>vtNotMeasured is the first value: a record nobody filled says so. vtFontMissing: the font is not installed, so Windows
  /// would draw with another one and every number would be wrong. vtFailed: Windows refused a drawing call.</remarks>
  TVisualTextStatus = (vtNotMeasured, vtMeasured, vtFontMissing, vtFailed);  // dl:ok unused-enum-value@9c3e -- the value of a record nobody filled; a test reads it

  /// <summary>The measured text. The numbers mean something only with Status = vtMeasured; otherwise they are 0.</summary>
  TVisualTextSize = record
    /// <summary>Was it measured, and why not.</summary>
    Status: TVisualTextStatus;
    /// <summary>The installed font that draws in the place of a name Windows keeps in its list of replacements (MS Shell Dlg);
    /// '' when the font itself draws.</summary>
    Substitute: string;
    /// <summary>Width of the text box: the width an AutoSize label takes.</summary>
    Width: Integer;
    /// <summary>Height of the text box: the height an AutoSize label takes.</summary>
    Height: Integer;
    /// <summary>Height of one line.</summary>
    LineHeight: Integer;
    /// <summary>The average width of a character, as the font gives it.</summary>
    AverageWidth: Integer;
    /// <summary>Number of lines.</summary>
    Lines: Integer;
    /// <summary>The pixels that are really drawn, relative to the left top corner of the text box. Empty for blanks. A slanted or
    /// wide character can lie outside the text box. The soft edge of a character does not count.</summary>
    Ink: TRect;
    /// <summary>May the numbers be used?</summary>
    /// <returns>True for vtMeasured.</returns>
    function Measured: Boolean;
  end;

  /// <summary>Measures texts with the drawing calls of the VCL labels.</summary>
  /// <remarks>May be used from several threads at once: the object keeps only the list of installed fonts, which does not change after
  /// Create. Every call makes its own drawing objects and gives them back before it returns.</remarks>
  TVisualTextMeter = class
  private
    FInstalled: TFontLookup;
  public
    /// <summary>Constructor. A meter for the fonts of this machine.</summary>
    constructor Create; overload;
    /// <summary>Constructor. A meter with a given list of installed fonts.</summary>
    /// <param name="pInstalled">Says whether a font is installed; must allow calls from several threads.</param>
    constructor Create(const pInstalled: TFontLookup); overload;
    /// <summary>Measures one text.</summary>
    /// <param name="pFont">The font.</param>
    /// <param name="pText">The text; line breaks count. An empty text has the height of a line, as a label gives itself.</param>
    /// <param name="pStyle">How it is drawn.</param>
    /// <returns>The sizes, or the reason why there are none.</returns>
    function Measure(const pFont: TVisualFont; const pText: string; const pStyle: TVisualTextStyle): TVisualTextSize;
  end;

/// <summary>Is a stored caption only a place holder, so that the text at run time is not known?</summary>
/// <param name="pCaption">The caption.</param>
/// <param name="pName">Name of the control.</param>
/// <param name="pClassName">Class of the control.</param>
/// <returns>True for an empty caption or a single character, the name of the control, the name the designer gives a new control of the
/// class (Label12), a number, and words set apart by three or more blanks.</returns>
function IsPlaceholderCaption(const pCaption, pName, pClassName: string): Boolean;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Math
, Winapi.Windows
, DRagLint.Report.FontsInstalled
  ;

const
  POINTS_PER_INCH = 72;
  MIN_GAP = '   ';
  BITS_PER_PIXEL = 32;

type
  { One text on one memory device context, with everything it has to give back. }
  TTextDrawing = record
  private
    DC: HDC;
    Font: HFONT;
    FontBefore: HGDIOBJ;
    Text: string;
    Flags: UINT;
    function DrawInk(const pSize: TVisualTextSize; out pInk: TRect): Boolean;
  public
    function Open(const pFont: TVisualFont): Boolean;
    procedure Close;
    function DrawsWith(const pName, pSubstitute: string): Boolean;
    function Fill(var pSize: TVisualTextSize; pBoxWidth: Integer): Boolean;
  end;

{ TVisualFont }

class function TVisualFont.Make(const pName: string; pHeight: Integer; const pStyle: string): TVisualFont;
begin
  Result.Name:= pName;
  Result.Height:= pHeight;
  Result.Bold:= ContainsText(pStyle, 'fsBold');
  Result.Italic:= ContainsText(pStyle, 'fsItalic');
  Result.Underline:= ContainsText(pStyle, 'fsUnderline');
  Result.StrikeOut:= ContainsText(pStyle, 'fsStrikeOut');
end;

class function TVisualFont.HeightOfSize(pSize, pPixelsPerInch: Integer): Integer;
begin
  Result:= -MulDiv(pSize, pPixelsPerInch, POINTS_PER_INCH);
end;

{ TVisualTextStyle }

class function TVisualTextStyle.Plain: TVisualTextStyle;
begin
  Result:= Default(TVisualTextStyle);
  Result.ShowAccelChar:= True;
end;

class function TVisualTextStyle.Wrapped(pBoxWidth: Integer): TVisualTextStyle;
begin
  Result:= Plain;
  Result.WordWrap:= True;
  Result.BoxWidth:= pBoxWidth;
end;

{ The flags of TCustomLabel.AdjustBounds and TCustomLabel.Paint. }
function DrawFlags(const pStyle: TVisualTextStyle): UINT;
const
  ALIGNMENTS: array[TAlignment] of UINT = (DT_LEFT, DT_RIGHT, DT_CENTER);
begin
  Result:= DT_EXPANDTABS or ALIGNMENTS[pStyle.Alignment];
  if pStyle.WordWrap then
    Result:= Result or DT_WORDBREAK;
  if pStyle.WordWrap and pStyle.BreaksWords then
    Result:= Result or DT_EDITCONTROL;
  if not pStyle.ShowAccelChar then
    Result:= Result or DT_NOPREFIX;
end;

{ TVisualTextSize }

function TVisualTextSize.Measured: Boolean;
begin
  Result:= Status = vtMeasured;
end;

{ TTextDrawing }

{ False = Windows gave no device context or no font; Close is needed in both cases. }
function TTextDrawing.Open(const pFont: TVisualFont): Boolean;
begin
  FontBefore:= 0;
  DC:= CreateCompatibleDC(0);
  var Wanted:= Default(TLogFont);
  Wanted.lfHeight:= pFont.Height;
  Wanted.lfWeight:= if pFont.Bold then FW_BOLD else FW_NORMAL;
  Wanted.lfItalic:= Ord(pFont.Italic);
  Wanted.lfUnderline:= Ord(pFont.Underline);
  Wanted.lfStrikeOut:= Ord(pFont.StrikeOut);
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  StrPLCopy(Wanted.lfFaceName, pFont.Name, LF_FACESIZE - 1);
  Font:= CreateFontIndirect(Wanted);
  if (DC <> 0) and (Font <> 0) then
    FontBefore:= SelectObject(DC, Font);
  Result:= FontBefore <> 0;
end;

procedure TTextDrawing.Close;
begin
  if FontBefore <> 0 then
    SelectObject(DC, FontBefore);
  if Font <> 0 then
    DeleteObject(Font);
  if DC <> 0 then
    DeleteDC(DC);
end;

{ Did Windows take the font that was asked for? For a name of the replacement list it tells either name. }
function TTextDrawing.DrawsWith(const pName, pSubstitute: string): Boolean;
begin
  var Face: array[0..LF_FACESIZE - 1] of Char;
  Result:= GetTextFace(DC, LF_FACESIZE, Face) > 0;
  if Result then
  begin
    var Drawn: string:= Face;
    Result:= SameText(Drawn, Copy(pName, 1, LF_FACESIZE - 1), loUserLocale) or ((pSubstitute <> '') and SameText(Drawn, pSubstitute, loUserLocale));
  end;
end;

{ White on black: is at least half of the pixel drawn? The rest is the soft edge of a character, which nobody misses. }
function IsInk(pPixel: Cardinal): Boolean;
const
  HALF = 3 * 128;
begin
  Result:= GetRValue(pPixel) + GetGValue(pPixel) + GetBValue(pPixel) >= HALF;
end;

{ The smallest rectangle around the drawn pixels; empty when there are none. }
function InkOf(pBits: PCardinal; pWidth, pHeight: Integer): TRect;
begin
  Result:= TRect.Create(pWidth, pHeight, 0, 0);
  for var Y:= 0 to pHeight - 1 do
    for var X:= 0 to pWidth - 1 do
    begin
      if IsInk(pBits^) then
      begin
        Result.Left:= Min(Result.Left, X);
        Result.Top:= Min(Result.Top, Y);
        Result.Right:= Max(Result.Right, X + 1);
        Result.Bottom:= Y + 1;
      end;
      Inc(pBits);
    end;
  if Result.Right = 0 then
    Result:= TRect.Empty;
end;

{ Draws white on black with a margin of one line on every side: slanted characters leave the text box. }
function TTextDrawing.DrawInk(const pSize: TVisualTextSize; out pInk: TRect): Boolean;
begin
  pInk:= TRect.Empty;
  var Margin:= pSize.LineHeight;
  var Info:= Default(TBitmapInfo);
  Info.bmiHeader.biSize:= SizeOf(Info.bmiHeader);
  Info.bmiHeader.biWidth:= pSize.Width + 2 * Margin;
  Info.bmiHeader.biHeight:= -(pSize.Height + 2 * Margin);  // negative: the first row is the top one
  Info.bmiHeader.biPlanes:= 1;
  Info.bmiHeader.biBitCount:= BITS_PER_PIXEL;
  var Bits: Pointer:= nil;
  var Bitmap:= CreateDIBSection(DC, Info, DIB_RGB_COLORS, Bits, 0, 0);
  if Bitmap = 0 then
    Exit(False);
  var BitmapBefore:= SelectObject(DC, Bitmap);
  try
    SetTextColor(DC, $FFFFFF);
    SetBkMode(DC, TRANSPARENT);
    var Box:= TRect.Create(Margin, Margin, Margin + pSize.Width, Margin + pSize.Height);
    Result:= DrawText(DC, PChar(Text), Length(Text), Box, Flags or DT_NOCLIP) <> 0;
    GdiFlush;
    if Result then
      pInk:= InkOf(Bits, Info.bmiHeader.biWidth, -Info.bmiHeader.biHeight);
    if not pInk.IsEmpty then
      pInk.Offset(-Margin, -Margin);
  finally
    SelectObject(DC, BitmapBefore);
    DeleteObject(Bitmap);
  end;
end;

function TTextDrawing.Fill(var pSize: TVisualTextSize; pBoxWidth: Integer): Boolean;
begin
  var Metric: TTextMetric;
  var Box:= TRect.Create(0, 0, pBoxWidth, 0);
  Result:= GetTextMetrics(DC, Metric) and (DrawText(DC, PChar(Text), Length(Text), Box, Flags or DT_CALCRECT) <> 0);
  if not Result then
    Exit;
  pSize.Width:= Box.Width;
  pSize.Height:= Box.Height;
  pSize.LineHeight:= Metric.tmHeight;
  pSize.AverageWidth:= Metric.tmAveCharWidth;
  pSize.Lines:= Box.Height div Metric.tmHeight;
  Result:= DrawInk(pSize, pSize.Ink);
end;

{ TVisualTextMeter }

constructor TVisualTextMeter.Create;
begin
  Create(InstalledFontLookup());
end;

constructor TVisualTextMeter.Create(const pInstalled: TFontLookup);
begin
  inherited Create;
  FInstalled:= pInstalled;
end;

function TVisualTextMeter.Measure(const pFont: TVisualFont; const pText: string; const pStyle: TVisualTextStyle): TVisualTextSize;
begin
  Result:= Default(TVisualTextSize);
  Result.Status:= vtFontMissing;
  var Here:= LookAtFont(FInstalled, pFont.Name);
  if not pStyle.AnyFont and (Here.State = fstMissing) then
    Exit;
  var Font:= pFont;
  Font.Name:= pFont.Name.TrimLeft(['@']);
  { A name of the replacement list of Windows is asked for as it is, as a control does: MS Shell Dlg of 12 pixels is lower than its substitute
    asked for by name. Only the VCL knows the name Default. }
  var Substitute: string;
  if (Here.State = fstAlias) and not FInstalled(Font.Name, Substitute) and (Substitute = '') then
    Font.Name:= Here.DrawnWith;
  Result.Status:= vtFailed;
  var Drawing: TTextDrawing;
  Drawing.Flags:= DrawFlags(pStyle);
  Drawing.Text:= pText;
  if (pText = '') or (pStyle.ShowAccelChar and (pText = '&')) then
    Drawing.Text:= pText + ' ';  // as TCustomLabel.DoDrawText does
  try
    if not Drawing.Open(Font) then
      Exit;
    if not pStyle.AnyFont and not Drawing.DrawsWith(Font.Name, Here.DrawnWith) then
    begin
      Result.Status:= vtFontMissing;
      Exit;
    end;
    var Size:= Result;
    if Drawing.Fill(Size, pStyle.BoxWidth) then
    begin
      Result:= Size;
      Result.Status:= vtMeasured;
      Result.Substitute:= Here.DrawnWith;
    end;
  finally
    Drawing.Close;
  end;
end;

{ The designer's name for a new control: the class without its T, then a number. }
function IsDefaultName(const pCaption, pClassName: string): Boolean;
begin
  var Stem:= pClassName.Substring(1);
  var Number: Integer;
  Result:= (Stem <> '') and StartsText(Stem, pCaption) and TryStrToInt(pCaption.Substring(Stem.Length), Number);
end;

function IsNumberLike(const pCaption: string): Boolean;
begin
  for var Sign in pCaption do
    if not CharInSet(Sign, ['0'..'9', '.', ',', '-', '+', ' ', '%', ':', '/', '#']) then
      Exit(False);
  Result:= True;
end;

function IsPlaceholderCaption(const pCaption, pName, pClassName: string): Boolean;
begin
  var Text:= pCaption.Trim;
  Result:= (Text.Length <= 1) or SameText(Text, pName) or IsDefaultName(Text, pClassName) or Text.Contains(MIN_GAP) or IsNumberLike(Text);
end;

end.
