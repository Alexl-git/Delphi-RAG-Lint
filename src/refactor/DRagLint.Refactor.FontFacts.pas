unit DRagLint.Refactor.FontFacts;

{ drag-lint 2.8 -- lane FONTREPL28: what Windows on this machine proves about one installed font: its charsets, the characters it
  has no glyph for, the width of a text. Draws into a memory device context only; no window. }

interface

type
  /// <summary>Facts about one font. Every answer is empty for a font that is not installed: nothing can be proved then.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFontFacts = class
  private
    FName: string;
    FInstalled: Boolean;
    FCharsets: TArray<Byte>;
    FDC: THandle;
  public
    /// <summary>Asks Windows for the font.</summary>
    /// <param name="pName">The font name.</param>
    /// <param name="pInstalled">Is it installed? A name Windows only replaces by another font is not.</param>
    constructor Create(const pName: string; pInstalled: Boolean);
    /// <summary>Gives the device context back.</summary>
    destructor Destroy; override;
    /// <summary>Is it proved that the font lacks a charset?</summary>
    /// <param name="pCharset">The charset as a .dfm writes it (RUSSIAN_CHARSET or 204).</param>
    /// <returns>True only for an installed font, a known charset and an answer of Windows without it. DEFAULT_CHARSET and
    /// OEM_CHARSET say nothing about a font and give False.</returns>
    function LacksCharset(const pCharset: string): Boolean;
    /// <summary>The characters of a text the font has no glyph for.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>Each such character once, in the order of the text; control characters and pairs outside the basic plane are
    /// not looked at.</returns>
    function MissingGlyphs(const pText: string): string;
    /// <summary>The width of a line of text in pixels.</summary>
    /// <param name="pHeight">TFont.Height.</param>
    /// <param name="pStyle">The style set as a .dfm writes it.</param>
    /// <param name="pText">The text.</param>
    /// <returns>The width; 0 for a font that is not installed.</returns>
    function TextWidth(pHeight: Integer; const pStyle, pText: string): Integer;
    /// <summary>Is the font installed?</summary>
    property Installed: Boolean read FInstalled;
  end;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Character
, System.Generics.Collections
, Winapi.Windows
  ;

type
  TCharsetName = record
    Name: string;
    Value: Byte;
  end;

const
  NO_GLYPH = $FFFF;
  CHARSETS: array[0..17] of TCharsetName = (
    (Name: 'ANSI_CHARSET'; Value: ANSI_CHARSET), (Name: 'DEFAULT_CHARSET'; Value: DEFAULT_CHARSET), (Name: 'SYMBOL_CHARSET'; Value: SYMBOL_CHARSET),
    (Name: 'MAC_CHARSET'; Value: MAC_CHARSET), (Name: 'SHIFTJIS_CHARSET'; Value: SHIFTJIS_CHARSET), (Name: 'HANGEUL_CHARSET'; Value: HANGEUL_CHARSET),
    (Name: 'JOHAB_CHARSET'; Value: JOHAB_CHARSET), (Name: 'GB2312_CHARSET'; Value: GB2312_CHARSET), (Name: 'CHINESEBIG5_CHARSET'; Value: CHINESEBIG5_CHARSET),
    (Name: 'GREEK_CHARSET'; Value: GREEK_CHARSET), (Name: 'TURKISH_CHARSET'; Value: TURKISH_CHARSET), (Name: 'HEBREW_CHARSET'; Value: HEBREW_CHARSET),
    (Name: 'ARABIC_CHARSET'; Value: ARABIC_CHARSET), (Name: 'BALTIC_CHARSET'; Value: BALTIC_CHARSET), (Name: 'RUSSIAN_CHARSET'; Value: RUSSIAN_CHARSET),
    (Name: 'THAI_CHARSET'; Value: THAI_CHARSET), (Name: 'EASTEUROPE_CHARSET'; Value: EASTEUROPE_CHARSET), (Name: 'OEM_CHARSET'; Value: OEM_CHARSET));

function OnCharset(var pFont: TLogFont; var pMetric: TTextMetric; pType: Integer; pList: LPARAM): Integer; stdcall;
begin
  TList<Byte>(pList).Add(pFont.lfCharSet);
  Result:= 1;
end;

function CharsetValue(const pCharset: string; out pValue: Byte): Boolean;
begin
  for var Known in CHARSETS do
    if SameText(Known.Name, pCharset) then
    begin
      pValue:= Known.Value;
      Exit(True);
    end;
  var Number: Integer;
  Result:= TryStrToInt(pCharset, Number) and (Number in [Low(Byte)..High(Byte)]);
  pValue:= if Result then Number else 0;
end;

constructor TFontFacts.Create(const pName: string; pInstalled: Boolean);
begin
  inherited Create;
  FName:= pName;
  FInstalled:= pInstalled;
  FDC:= CreateCompatibleDC(0);
  if not pInstalled then
    Exit;
  var Wanted:= Default(TLogFont);
  Wanted.lfCharSet:= DEFAULT_CHARSET;
  StrPLCopy(Wanted.lfFaceName, pName, LF_FACESIZE - 1);
  var Found:= TList<Byte>.Create;
  try
    EnumFontFamiliesEx(FDC, Wanted, @OnCharset, LPARAM(Found), 0);
    FCharsets:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

destructor TFontFacts.Destroy;
begin
  DeleteDC(FDC);
  inherited;
end;

function TFontFacts.LacksCharset(const pCharset: string): Boolean;
begin
  var Value: Byte;
  Result:= (Length(FCharsets) > 0) and CharsetValue(pCharset, Value) and (Value not in [DEFAULT_CHARSET, OEM_CHARSET]) and
    not TArray.Contains<Byte>(FCharsets, Value);
end;

function StyledFont(const pName: string; pHeight: Integer; const pStyle: string): HFONT;
begin
  var Font:= Default(TLogFont);
  Font.lfHeight:= pHeight;
  Font.lfWeight:= if ContainsText(pStyle, 'fsBold') then FW_BOLD else FW_NORMAL;
  Font.lfItalic:= Ord(ContainsText(pStyle, 'fsItalic'));
  Font.lfCharSet:= DEFAULT_CHARSET;
  StrPLCopy(Font.lfFaceName, pName, LF_FACESIZE - 1);
  Result:= CreateFontIndirect(Font);
end;

function TFontFacts.MissingGlyphs(const pText: string): string;
begin
  Result:= '';
  if not FInstalled or (pText = '') then
    Exit;
  var Font:= StyledFont(FName, 0, '');
  var Before:= SelectObject(FDC, Font);
  try
    var Glyphs: TArray<Word>;
    SetLength(Glyphs, Length(pText));
    if GetGlyphIndices(FDC, PChar(pText), Length(pText), @Glyphs[0], GGI_MARK_NONEXISTING_GLYPHS) = GDI_ERROR then
      Exit;
    for var I:= 1 to Length(pText) do
      if (Glyphs[I - 1] = NO_GLYPH) and (pText[I] >= ' ') and not pText[I].IsSurrogate and not Result.Contains(pText[I]) then
        Result:= Result + pText[I];  // dl:ok concat-in-loop@45dd -- REVIEWED 2026-12-25 FONTREPL28: the few characters a font lacks
  finally
    SelectObject(FDC, Before);
    DeleteObject(Font);
  end;
end;

function TFontFacts.TextWidth(pHeight: Integer; const pStyle, pText: string): Integer;
begin
  Result:= 0;
  if not FInstalled then
    Exit;
  var Font:= StyledFont(FName, pHeight, pStyle);
  var Before:= SelectObject(FDC, Font);
  try
    var Size: TSize;
    if GetTextExtentPoint32(FDC, PChar(pText), Length(pText), Size) then
      Result:= Size.cx;
  finally
    SelectObject(FDC, Before);
    DeleteObject(Font);
  end;
end;

end.