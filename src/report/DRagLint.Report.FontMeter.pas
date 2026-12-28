unit DRagLint.Report.FontMeter;

{ drag-lint 2.12 -- lane FONTSIZE312: how large the letters of a font are. A font of 8 points says how much room a line gets, not how
  high its letters are: those of Calibri 8 are as small as those of Tahoma 7.

  MEASURED by drawing the letters x and H without smoothing into a memory bitmap and counting the rows; the screen, its scaling and
  ClearType have no influence. A font that is not on this PC is never measured, because Windows would draw another one: for the usual
  fonts the numbers come from a table (DRagLint.Report.FontSizeTable), for the others there are none. Bitmap fonts are always taken from
  the table: which of their sizes Windows loads can depend on the screen. }

interface

uses
  System.Generics.Collections,
  DRagLint.Report.FontsInstalled;

type
  /// <summary>Where the numbers of a font come from.</summary>
  TFontNumbers = (
    /// <summary>There are none: the font is not on this PC and not in the table.</summary>
    fnNone,
    /// <summary>Drawn with the font of this PC.</summary>
    fnDrawn,
    /// <summary>From the table of drag-lint.</summary>
    fnTable);

  /// <summary>A font at one height.</summary>
  TFontMeasure = record
    /// <summary>Where the numbers come from; the others are 0 for fnNone.</summary>
    Numbers: TFontNumbers;
    /// <summary>Height of the letter x in pixels.</summary>
    SmallLetter: Integer;
    /// <summary>Height of the letter H in pixels.</summary>
    Capital: Integer;
    /// <summary>Height of a line in pixels; 0 when the numbers are not drawn.</summary>
    Line: Integer;
    /// <summary>The part of it above the capitals that the font keeps for accents; read only when Line is not 0.</summary>
    InnerLeading: Integer;
  end;

  /// <summary>What counts for a font at every size.</summary>
  TFontTraits = record
    /// <summary>Where they come from.</summary>
    Numbers: TFontNumbers;
    /// <summary>Is it a bitmap font, with some sizes only?</summary>
    Bitmap: Boolean;
    /// <summary>Width of a vertical stroke, thousandths of the font height; 0 = not known.</summary>
    Stem: Integer;
    /// <summary>Weight as the font file says it, 400 = regular; 0 = not known.</summary>
    Weight: Integer;
    /// <summary>The smallest size the font is made for, in points; 0 = the font file does not say.</summary>
    LeastPoints: Double;
    /// <summary>The size from which the font is not made any more, in points; 0 = the font file does not say.</summary>
    MostPoints: Double;
    /// <summary>Width of a line of sample text, thousandths of the font height; 0 = not known.</summary>
    SampleWidth: Integer;
    /// <summary>Up to this height in pixels the font file asks Windows not to smooth its edges; 0 = it is smoothed everywhere, or not known.</summary>
    UnsmoothedTo: Integer;
  end;

  /// <summary>Measures fonts and keeps the answers.</summary>
  /// <remarks>Not thread-safe. Makes no window and changes nothing.</remarks>
  TFontMeter = class
  strict private
    FLookup: TFontLookup;
    FMeasures: TDictionary<string, TFontMeasure>;
    FTraits: TDictionary<string, TFontTraits>;
    FDrawn: Integer;
    function IsHere(const pFont: string): Boolean;
    class function DrawTraits(const pFont: string): TFontTraits; static;
  public
    /// <summary>A meter for the fonts of this PC.</summary>
    /// <remarks>Constructor.</remarks>
    constructor Create; overload;
    /// <summary>A meter with a given list of fonts.</summary>
    /// <param name="pLookup">Says whether a font is installed.</param>
    constructor Create(const pLookup: TFontLookup); overload;
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>The letters of a font.</summary>
    /// <param name="pFont">The font name.</param>
    /// <param name="pPixels">The height of the font in pixels, as TFont.Height without its minus.</param>
    /// <returns>The heights; Numbers = fnNone when they are not known. Each font and height is drawn once.</returns>
    function Measure(const pFont: string; pPixels: Integer): TFontMeasure;
    /// <summary>What counts for a font at every size.</summary>
    /// <param name="pFont">The font name.</param>
    /// <returns>The traits; a trait nobody knows is 0.</returns>
    function Traits(const pFont: string): TFontTraits;
    /// <summary>The first size whose small letters are as high as those of Tahoma 8.</summary>
    /// <param name="pFont">The font name.</param>
    /// <returns>Points, a whole number from 6 to 24; 0 = none, or not known.</returns>
    function ReadablePoints(const pFont: string): Integer;
    /// <summary>How many measures were drawn; for the test that each is drawn once.</summary>
    property Drawn: Integer read FDrawn;
  end;

const
  /// <summary>Pixels per inch of a screen without scaling; all sizes of the rules are for this one.</summary>
  FONT_STANDARD_PIXELS = 96;
  /// <summary>The font the others are compared with: the default of Delphi for many versions, and the size Microsoft names for dialogs.</summary>
  FONT_COMPARED = 'Tahoma';
  /// <summary>Its size in points.</summary>
  FONT_COMPARED_POINTS = 8;
  /// <summary>Height of its small letters in pixels at 96 dpi. Measured; a constant, so that no PC changes the limit.</summary>
  FONT_COMPARED_SMALL = 6;
  /// <summary>Height of its capitals.</summary>
  FONT_COMPARED_CAPITAL = 8;
  /// <summary>The largest size ReadablePoints answers.</summary>
  FONT_LARGEST_ADVICE = 24;

/// <summary>The height in pixels of a size in points.</summary>
/// <param name="pPoints">Points.</param>
/// <param name="pPixelsPerInch">Of the screen.</param>
/// <returns>Pixels, rounded as TFont.SetSize does.</returns>
function PixelsOfPoints(pPoints, pPixelsPerInch: Integer): Integer;

/// <summary>A font height as a size for the reader.</summary>
/// <param name="pPixels">Pixels at 96 dpi.</param>
/// <returns>`8` for 11 pixels, `7.5` for 10: a half where no whole size has this height.</returns>
function PointsText(pPixels: Integer): string;

/// <summary>The sizes a bitmap font of Windows has.</summary>
/// <param name="pFont">The font name.</param>
/// <returns>Points, rising; nil for every other font.</returns>
function BitmapSizes(const pFont: string): TArray<Integer>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Winapi.Windows,
  DRagLint.Report.FontSizeTable; // dl:unit DRagLint.Report.FontSizeTable accepted -- the generated table; this unit is its only reader

const
  POINTS_PER_INCH = 72;
  BITS_PER_BYTE = 8;
  { room in the picture for a letter with its line, whatever the font does }
  ROOM_FACTOR = 3;
  ROOM_AROUND = 20;
  { the gasp table: version, number of rows, then rows of a largest size and its flags, two bytes each }
  GASP_COUNT_AT = 2;
  GASP_LIMIT_AT = 4;
  GASP_FLAGS_AT = 6;
  GASP_ROW = 4;
  TWIPS_PER_POINT = 20;
  THOUSAND = 1000;
  LARGE = 500; { the height at which strokes are measured }
  SAMPLE = 'The quick brown fox 0123';
  TAG_OS2 = $322F534F; { 'OS/2' as GetFontData wants it }
  TAG_GASP = $70736167; { 'gasp' }
  AT_WEIGHT = 4;
  AT_LEAST = 96;
  AT_MOST = 98;
  VERSION_WITH_SIZES = 5;
  GASP_SMOOTH = $0002 or $0008;
  GASP_LAST = $FFFF;
  FIRST_LETTER = 10;

type
  { One font on one memory device context. }
  TFontDrawing = record
  private
    DC: HDC;
    Font: HFONT;
    FontBefore: HGDIOBJ;
  public
    procedure Open(const pFont: string; pPixels: Integer);
    procedure Close;
    function Ink(const pLetter: string; pPixels: Integer; out pStroke: Integer): Integer;
    function Table(pTag: Cardinal): TBytes;
  end;

  TTableRow = record
    Name: string;
    Bitmap: Boolean;
    Small, Capital: string;
    Traits: TFontTraits;
  end;

  TBitmapFont = record
    Name, Sizes: string;
  end;

const
  { read from the .fon files with EnumFontFamiliesEx; Terminal is left out, its sizes have another width than a size in points says }
  BITMAP_FONTS: array[0..7] of TBitmapFont = (
    (Name: 'MS Sans Serif'; Sizes: '8 10 12 14 18 24'), (Name: 'Helv'; Sizes: '8 10 12 14 18 24'), (Name: 'MS Serif'; Sizes: '6 7 8 10 12 14 18 24'),
    (Name: 'Tms Rmn'; Sizes: '6 7 8 10 12 14 18 24'), (Name: 'Small Fonts'; Sizes: '2 3 4 5 6 7'), (Name: 'Courier'; Sizes: '10 12 15'),
    (Name: 'System'; Sizes: '10'), (Name: 'Fixedsys'; Sizes: '9'));

function PixelsOfPoints(pPoints, pPixelsPerInch: Integer): Integer;
begin
  Result:= MulDiv(pPoints, pPixelsPerInch, POINTS_PER_INCH);
end;

function PointsText(pPixels: Integer): string;
begin
  var Whole:= MulDiv(pPixels, POINTS_PER_INCH, FONT_STANDARD_PIXELS);
  if PixelsOfPoints(Whole, FONT_STANDARD_PIXELS) = pPixels then
    Exit(Whole.ToString);
  Result:= FormatFloat('0.#', Floor(pPixels * 2 * POINTS_PER_INCH / FONT_STANDARD_PIXELS) / 2, TFormatSettings.Invariant);
end;

function BitmapSizes(const pFont: string): TArray<Integer>;
begin
  Result:= nil;
  for var Known in BITMAP_FONTS do
    if SameText(Known.Name, pFont) then
      for var Size in Known.Sizes.Split([' ']) do
        Result:= Result + [Size.ToInteger];
end;

{ ---------- the table ---------- }

function ReadRow(const pText: string): TTableRow;
begin
  var Parts:= pText.Split(['|']);
  Result:= Default(TTableRow);
  Result.Name:= Parts[0];
  Result.Bitmap:= Parts[1] = 'B';
  Result.Small:= Parts[2];
  Result.Capital:= Parts[3];
  Result.Traits.Numbers:= fnTable;
  Result.Traits.Bitmap:= Result.Bitmap;
  Result.Traits.Stem:= Parts[4].ToInteger;
  Result.Traits.Weight:= Parts[5].ToInteger;
  Result.Traits.LeastPoints:= Parts[6].ToInteger / TWIPS_PER_POINT;
  Result.Traits.MostPoints:= Parts[7].ToInteger / TWIPS_PER_POINT;
  Result.Traits.SampleWidth:= Parts[8].ToInteger;
end;

function FindRow(const pFont: string; out pRow: TTableRow): Boolean;
begin
  { the old names of two bitmap fonts }
  var Name:= if SameText(pFont, 'Helv') then 'MS Sans Serif' else if SameText(pFont, 'Tms Rmn') then 'MS Serif' else pFont;
  for var Text in FONT_SIZE_TABLE do
    if StartsText(Name + '|', Text) then
    begin
      pRow:= ReadRow(Text);
      Exit(True);
    end;
  pRow:= Default(TTableRow);
  Result:= False;
end;

{ 0 outside the table. }
function DigitAt(const pDigits: string; pPixels: Integer): Integer;
begin
  Result:= 0;
  if not InRange(pPixels - FONT_TABLE_FIRST, 0, pDigits.Length - 1) then
    Exit;
  var Digit:= pDigits.Chars[pPixels - FONT_TABLE_FIRST];
  Result:= if CharInSet(Digit, ['0'..'9']) then Ord(Digit) - Ord('0') else Ord(Digit) - Ord('a') + FIRST_LETTER;
end;

{ ---------- drawing ---------- }

procedure TFontDrawing.Open(const pFont: string; pPixels: Integer);
begin
  FontBefore:= 0;
  DC:= CreateCompatibleDC(0);
  var Wanted:= Default(TLogFont);
  Wanted.lfHeight:= -pPixels;
  Wanted.lfWeight:= FW_NORMAL;
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  Wanted.lfQuality:= NONANTIALIASED_QUALITY;
  StrPLCopy(Wanted.lfFaceName, pFont, LF_FACESIZE - 1);
  Font:= CreateFontIndirect(Wanted);
  if (DC <> 0) and (Font <> 0) then
    FontBefore:= SelectObject(DC, Font);
end;

procedure TFontDrawing.Close;
begin
  if FontBefore <> 0 then
    SelectObject(DC, FontBefore);
  if Font <> 0 then
    DeleteObject(Font);
  if DC <> 0 then
    DeleteDC(DC);
end;

{ The rows a letter covers, 0 when it could not be drawn; pStroke: the drawn pixels of its middle row. }
function TFontDrawing.Ink(const pLetter: string; pPixels: Integer; out pStroke: Integer): Integer;
type
  TRow = array[0..MaxInt div SizeOf(Cardinal) - 1] of Cardinal;
  PRow = ^TRow;
begin
  Result:= 0;
  pStroke:= 0;
  if FontBefore = 0 then
    Exit;
  var Side:= ROOM_FACTOR * pPixels + ROOM_AROUND;
  var Info:= Default(TBitmapInfo);
  Info.bmiHeader.biSize:= SizeOf(Info.bmiHeader);
  Info.bmiHeader.biWidth:= Side;
  Info.bmiHeader.biHeight:= -Side;
  Info.bmiHeader.biPlanes:= 1;
  Info.bmiHeader.biBitCount:= BITS_PER_BYTE * SizeOf(Cardinal);
  var Bits: Pointer:= nil;
  var Bitmap:= CreateDIBSection(DC, Info, DIB_RGB_COLORS, Bits, 0, 0);
  if Bitmap = 0 then
    Exit;
  var Before:= SelectObject(DC, Bitmap);
  try
    SetTextColor(DC, $FFFFFF);
    SetBkMode(DC, TRANSPARENT);
    Winapi.Windows.TextOut(DC, pPixels, pPixels div 2, PChar(pLetter), pLetter.Length);
    GdiFlush;
    var Pixels: PRow:= Bits;
    var Top:= -1;
    var Bottom:= -1;
    for var I:= 0 to Side * Side - 1 do
      if Pixels[I] and $FFFFFF <> 0 then
      begin
        if Top < 0 then
          Top:= I div Side;
        Bottom:= I div Side;
      end;
    if Top < 0 then
      Exit;
    Result:= Bottom - Top + 1;
    var Middle:= (Top + Bottom) div 2 * Side;
    for var I:= Middle to Middle + Side - 1 do
      if Pixels[I] and $FFFFFF <> 0 then
        Inc(pStroke);
  finally
    SelectObject(DC, Before);
    DeleteObject(Bitmap);
  end;
end;

{ A table of the font file; nil when it has none. }
function TFontDrawing.Table(pTag: Cardinal): TBytes;
begin
  Result:= nil;
  var Size:= GetFontData(DC, pTag, 0, nil, 0);
  if (Size = GDI_ERROR) or (Size = 0) then
    Exit;
  SetLength(Result, Size);
  if GetFontData(DC, pTag, 0, @Result[0], Size) = GDI_ERROR then
    Result:= nil;
end;

{ A number of a font table; 0 behind its end. }
function WordAt(const pBytes: TBytes; pAt: Integer): Integer;
begin
  Result:= if pAt + 1 < Length(pBytes) then pBytes[pAt] shl 8 or pBytes[pAt + 1] else 0;
end;

{ The end of the first ranges of the gasp table without smoothing. }
function UnsmoothedRange(const pGasp: TBytes): Integer;
begin
  Result:= 0;
  for var I:= 0 to WordAt(pGasp, GASP_COUNT_AT) - 1 do
  begin
    var Limit:= WordAt(pGasp, GASP_LIMIT_AT + GASP_ROW * I);
    if WordAt(pGasp, GASP_FLAGS_AT + GASP_ROW * I) and GASP_SMOOTH <> 0 then
      Break;
    if Limit < GASP_LAST then
      Result:= Limit;
  end;
end;

{ ---------- the meter ---------- }

constructor TFontMeter.Create;
begin
  Create(InstalledFontLookup());
end;

constructor TFontMeter.Create(const pLookup: TFontLookup);
begin
  inherited Create;
  FLookup:= pLookup;
  FMeasures:= TDictionary<string, TFontMeasure>.Create;
  FTraits:= TDictionary<string, TFontTraits>.Create;
end;

destructor TFontMeter.Destroy;
begin
  FTraits.Free;
  FMeasures.Free;
  inherited;
end;

function TFontMeter.IsHere(const pFont: string): Boolean;
begin
  Result:= LookAtFont(FLookup, pFont).State <> fstMissing;
end;

function TFontMeter.Measure(const pFont: string; pPixels: Integer): TFontMeasure;
begin
  var Key:= Format('%s|%d', [AnsiLowerCase(pFont), pPixels]);
  if FMeasures.TryGetValue(Key, Result) then
    Exit;
  Result:= Default(TFontMeasure);
  var Row: TTableRow;
  var InTable:= FindRow(pFont, Row);
  if (pPixels > 0) and not (InTable and Row.Bitmap) and IsHere(pFont) then
  begin
    var Drawing: TFontDrawing;
    Drawing.Open(pFont, pPixels);
    try
      var Stroke: Integer;
      Result.SmallLetter:= Drawing.Ink('x', pPixels, Stroke);
      Result.Capital:= Drawing.Ink('H', pPixels, Stroke);
      var Metric: TTextMetric;
      if GetTextMetrics(Drawing.DC, Metric) then
      begin
        Result.Line:= Metric.tmHeight;
        Result.InnerLeading:= Metric.tmInternalLeading;
      end;
    finally
      Drawing.Close;
    end;
    Inc(FDrawn);
    Result.Numbers:= if Result.SmallLetter > 0 then fnDrawn else fnNone;
  end
  else if InTable then
  begin
    Result.SmallLetter:= DigitAt(Row.Small, pPixels);
    Result.Capital:= DigitAt(Row.Capital, pPixels);
    Result.Numbers:= if Result.SmallLetter > 0 then fnTable else fnNone;
  end;
  FMeasures.Add(Key, Result);
end;

class function TFontMeter.DrawTraits(const pFont: string): TFontTraits;
begin
  Result:= Default(TFontTraits);
  var Drawing: TFontDrawing;
  Drawing.Open(pFont, LARGE);
  try
    var Stroke: Integer;
    if Drawing.Ink('l', LARGE, Stroke) = 0 then
      Exit;
    Result.Numbers:= fnDrawn;
    Result.Stem:= Stroke * THOUSAND div LARGE;
    var Size: TSize;
    if GetTextExtentPoint32(Drawing.DC, PChar(SAMPLE), Length(SAMPLE), Size) then
      Result.SampleWidth:= Size.cx * THOUSAND div LARGE;
    var Facts:= Drawing.Table(TAG_OS2);
    Result.Weight:= WordAt(Facts, AT_WEIGHT);
    { a font without a range says 0 and 65535 }
    if (WordAt(Facts, 0) >= VERSION_WITH_SIZES) and (WordAt(Facts, AT_MOST) < GASP_LAST) then
    begin
      Result.LeastPoints:= WordAt(Facts, AT_LEAST) / TWIPS_PER_POINT;
      Result.MostPoints:= WordAt(Facts, AT_MOST) / TWIPS_PER_POINT;
    end;
    Result.UnsmoothedTo:= UnsmoothedRange(Drawing.Table(TAG_GASP));
  finally
    Drawing.Close;
  end;
end;

function TFontMeter.Traits(const pFont: string): TFontTraits;
begin
  if FTraits.TryGetValue(AnsiLowerCase(pFont), Result) then
    Exit;
  var Row: TTableRow;
  var InTable:= FindRow(pFont, Row);
  if not (InTable and Row.Bitmap) and IsHere(pFont) then
    Result:= DrawTraits(pFont)
  else
    Result:= if InTable then Row.Traits else Default(TFontTraits);
  FTraits.Add(AnsiLowerCase(pFont), Result);
end;

function TFontMeter.ReadablePoints(const pFont: string): Integer;
begin
  var Sizes:= BitmapSizes(pFont);
  for var Points:= FONT_TABLE_FIRST to FONT_LARGEST_ADVICE do
    if ((Sizes = nil) or TArray.Contains<Integer>(Sizes, Points)) and (Measure(pFont, PixelsOfPoints(Points, FONT_STANDARD_PIXELS)).SmallLetter >= FONT_COMPARED_SMALL) then
      Exit(Points);
  Result:= 0;
end;

end.