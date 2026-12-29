unit DRagLint.Report.FontSizesUsed;

{ drag-lint 2.12 -- lane FONTSIZE312: what font-report says about the sizes: each font in each size a project sets, with the height of its letters
  beside those of Tahoma 8, and the fonts that do not come with Windows, which colleagues and customers have to install. Numbers and
  limits are those of the rules font-too-small-to-read and font-size-not-in-font. }

interface

uses
  DRagLint.Report.FontMeter, // dl:unit DRagLint.Report.FontMeter accepted -- the limit and the resolution are declared with the meter
  DRagLint.Report.Fonts;

const
  /// <summary>The screens the letters are measured for: 100, 125, 150 and 200 percent.</summary>
  FONT_SCREENS: array[0..3] of Integer = (96, 120, 144, 192);

type
  /// <summary>One font in one size.</summary>
  TFontSizeUse = record
    /// <summary>The font.</summary>
    Font: string;
    /// <summary>The size in points.</summary>
    Points: Integer;
    /// <summary>How many places set it.</summary>
    Places: Integer;
    /// <summary>Height of the small letters for each of FONT_SCREENS; 0 = not known.</summary>
    SmallLetters: array[0..3] of Integer;
    /// <summary>The numbers at 96 dpi.</summary>
    Letters: TFontMeasure;
    /// <summary>What counts for the font at every size.</summary>
    Traits: TFontTraits;
    /// <summary>What there is to say, one sentence, without a full stop; '' = nothing.</summary>
    Remark: string;
    /// <summary>The size to take instead; 0 = none is needed or known.</summary>
    Better: Integer;
    /// <summary>Width of a vertical stroke at 96 dpi in pixels; 0 = not known.</summary>
    /// <returns>Pixels.</returns>
    function Stroke: Double;
  end;

/// <summary>The sizes a project sets.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pMeter">Measures the fonts; not owned.</param>
/// <returns>One entry per font and size, by font and size. Places that give no size in points are left out.</returns>
function FontSizesUsed(const pReport: TFontReport; const pMeter: TFontMeter): TArray<TFontSizeUse>;

/// <summary>Does every Windows have the font?</summary>
/// <param name="pFont">A font of a report.</param>
/// <returns>False for a font of Office, of Windows 11 only, of an optional feature, and for one in no list: a colleague or customer may not
/// have it.</returns>
function ComesWithWindows(const pFont: TFontRow): Boolean;

/// <summary>The setting that names the fonts a team has agreed on.</summary>
/// <param name="pReport">The report.</param>
/// <returns>A JSON object with the key allowed_fonts for drag-lint-lint.json: every font that does not come with Windows.</returns>
function AllowedFontsJson(const pReport: TFontReport): string;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.JsonFile,
  DRagLint.Lint.Config, // dl:unit DRagLint.Lint.Config accepted -- the name of the setting is declared once
  DRagLint.Report.FontOrigin; // dl:unit DRagLint.Report.FontOrigin accepted -- the fixed keys of the origins

const
  THOUSAND = 1000;
  JSON_INDENT = 2;

function TFontSizeUse.Stroke: Double;
begin
  Result:= Traits.Stem * PixelsOfPoints(Points, FONT_STANDARD_PIXELS) / THOUSAND;
end;

function RemarkOf(const pUse: TFontSizeUse): string;
begin
  Result:= '';
  if pUse.Letters.Numbers = fnNone then
    Exit('not measured: the font is not on this PC and not in the table of drag-lint');
  var Sizes:= BitmapSizes(pUse.Font);
  if (Sizes <> nil) and not TArray.Contains<Integer>(Sizes, pUse.Points) then
  begin
    var Names: TArray<string>:= nil;
    for var Size in Sizes do
      Names:= Names + [Size.ToString];
    Result:= 'this bitmap font has only ' + string.Join(', ', Names) + ' pt';
  end
  else if pUse.Better > 0 then
    Result:= Format('smaller than Tahoma 8; %d pt reaches it', [pUse.Better])
  else if pUse.Letters.SmallLetter < FONT_COMPARED_SMALL then
    Result:= 'smaller than Tahoma 8 in every usual size';
end;

function FontSizesUsed(const pReport: TFontReport; const pMeter: TFontMeter): TArray<TFontSizeUse>;
begin
  var Found:= TDictionary<string, Integer>.Create;
  try
    for var Font in pReport.Fonts do
      for var Row in Font.Sizes do
      begin
        var Points: Integer;
        if not TryStrToInt(Row.Size, Points) or (Points <= 0) then
          Continue;
        var Key:= Format('%s|%d', [AnsiLowerCase(Font.Name), Points]);
        var At: Integer;
        if Found.TryGetValue(Key, At) then { another style or spelling }
        begin
          Inc(Result[At].Places, Row.Places);
          Continue;
        end;
        var Use:= Default(TFontSizeUse);
        Use.Font:= Font.Name;
        Use.Points:= Points;
        Use.Places:= Row.Places;
        Use.Traits:= pMeter.Traits(Font.Name);
        for var I:= Low(FONT_SCREENS) to High(FONT_SCREENS) do
          Use.SmallLetters[I]:= pMeter.Measure(Font.Name, PixelsOfPoints(Points, FONT_SCREENS[I])).SmallLetter;
        Use.Letters:= pMeter.Measure(Font.Name, PixelsOfPoints(Points, FONT_STANDARD_PIXELS));
        if (Use.Letters.Numbers <> fnNone) and (Use.Letters.SmallLetter < FONT_COMPARED_SMALL) then
          Use.Better:= pMeter.ReadablePoints(Font.Name);
        Use.Remark:= RemarkOf(Use);
        Found.Add(Key, Length(Result));
        Result:= Result + [Use];
      end;
  finally
    Found.Free;
  end;
  TArray.Sort<TFontSizeUse>(Result, TComparer<TFontSizeUse>.Construct(
    function(const pA, pB: TFontSizeUse): Integer
    begin
      Result:= CompareText(pA.Font, pB.Font);
      if Result = 0 then
        Result:= CompareValue(pA.Points, pB.Points);
    end));
end;

function ComesWithWindows(const pFont: TFontRow): Boolean;
begin
  Result:= (pFont.OriginKey = FONT_ORIGIN_NAMES[foWindows10]) or (pFont.OriginKey = FONT_ORIGIN_NAMES[foSystem]);
end;

function AllowedFontsJson(const pReport: TFontReport): string;
begin
  var Root:= TJSONObject.Create;
  try
    var Names:= TJSONArray.Create;
    Root.AddPair(STROPT_ALLOWED_FONTS, Names);
    for var Font in pReport.Fonts do
      if not ComesWithWindows(Font) then
        Names.Add(Font.Name);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

end.