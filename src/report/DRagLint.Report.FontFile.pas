unit DRagLint.Report.FontFile;

{ drag-lint 2.8 -- lane FONTLIC28: what a font file says about itself. Reads the name table of TrueType and OpenType fonts, alone, in a
  collection (.ttc) or as the content of a compiled resource file (.res). Bytes only; no font is installed or drawn. }

interface

uses
  System.SysUtils
  ;

type
  /// <summary>The texts of one font.</summary>
  TFontNames = record
    /// <summary>The family name, as Windows shows it.</summary>
    Family: string;
    /// <summary>The copyright text; '' = none.</summary>
    Copyright: string;
    /// <summary>The licence text and its address; '' = none.</summary>
    Licence: string;
    /// <summary>Does the licence text name an open licence (SIL Open Font License, Apache, Ubuntu)?</summary>
    /// <returns>True when it does.</returns>
    function IsOpen: Boolean;
  end;

/// <summary>Reads the fonts of one font file.</summary>
/// <param name="pBytes">The content of a .ttf, .otf or .ttc.</param>
/// <returns>One entry per font; nil for anything else, a bitmap font (.fon) and a damaged file included.</returns>
function ReadFontNames(const pBytes: TBytes): TArray<TFontNames>;

/// <summary>Reads the fonts inside a compiled resource file.</summary>
/// <param name="pBytes">The content of a 32-bit .res.</param>
/// <returns>The fonts of every resource whose data is a TrueType or OpenType font, whatever its resource type; nil when there are none.</returns>
function ReadResourceFonts(const pBytes: TBytes): TArray<TFontNames>;

implementation

uses
  System.StrUtils
  ;

const
  TAG_COLLECTION = $74746366; { ttcf }
  TAG_NAME = $6E616D65; { name }
  TAG_TRUETYPE = $00010000;
  TAG_OPENTYPE = $4F54544F; { OTTO }
  TAG_APPLE = $74727565; { true }
  NAME_COPYRIGHT = 0;
  NAME_FAMILY = 1;
  NAME_LICENCE = 13;
  NAME_LICENCE_URL = 14;
  PLATFORM_MAC = 1;
  LANGUAGE_ENGLISH = $0409;
  WORD_BYTES = 2;
  LONG_BYTES = 4;
  DIR_START = 12; { sfnt header: version, table count, three search fields }
  DIR_ENTRY = 16; { tag, checksum, offset, length }
  NAME_ENTRY = 12; { platform, encoding, language, name, length, offset }
  NAME_START = 6; { name table header: format, count, offset of the texts }
  AT_KIND = 6;
  AT_LENGTH = 8;
  AT_TEXT = 10;
  AT_TABLE = 8; { offset in a directory entry }
  AT_COUNT = 8; { number of fonts in a collection }
  { which language of a name is taken: English for Windows, else another one for Windows, else the one for the Mac }
  RANK_MAC = 1;
  RANK_OTHER = 2;
  RANK_ENGLISH = 3;
  MOST_FONTS = 64; { a collection with more is damaged }
  RES_ALIGN = 4;
  OPEN_LICENCES: array[0..4] of string = ('Open Font License', 'openfontlicense', 'scripts.sil.org/OFL', 'Apache License', 'Ubuntu Font Licen');

type
  { Big-endian reads that give 0 behind the end, so a cut file is no exception. }
  TFontBytes = record
    Data: TBytes;
    Base: Integer; { start of the font in Data; collection offsets count from here }
    function Has(pAt, pCount: Int64): Boolean;
    function U16(pAt: Int64): Integer;
    function U32(pAt: Int64): Int64;
    function TextAt(pAt: Int64; pCount: Integer; pMac: Boolean): string;
  end;

function TFontNames.IsOpen: Boolean;
begin
  Result:= False;
  for var Mark in OPEN_LICENCES do
    Result:= Result or ContainsText(Licence, Mark) or ContainsText(Copyright, Mark);
end;

function TFontBytes.Has(pAt, pCount: Int64): Boolean;
begin
  Result:= (pAt >= 0) and (pCount >= 0) and (Base + pAt + pCount <= Length(Data));
end;

function TFontBytes.U16(pAt: Int64): Integer;
begin
  Result:= if Has(pAt, WORD_BYTES) then (Data[Base + pAt] shl 8) or Data[Base + pAt + 1] else 0;
end;

function TFontBytes.U32(pAt: Int64): Int64;
begin
  Result:= (Int64(U16(pAt)) shl 16) or U16(pAt + WORD_BYTES);
end;

function TFontBytes.TextAt(pAt: Int64; pCount: Integer; pMac: Boolean): string;
begin
  if not Has(pAt, pCount) then
    Exit('');
  var Encoding:= if pMac then TEncoding.ANSI else TEncoding.BigEndianUnicode;
  Result:= Encoding.GetString(Data, Base + pAt, pCount).Trim;
end;

{ The best text of each kind: Windows English, else any Windows one, else the Macintosh one. }
function NamesAt(const pFont: TFontBytes; pTable: Int64): TFontNames;
var
  Rank: array[NAME_COPYRIGHT..NAME_LICENCE_URL] of Integer;
  Text: array[NAME_COPYRIGHT..NAME_LICENCE_URL] of string;
begin
  FillChar(Rank, SizeOf(Rank), 0);
  var Strings:= pTable + pFont.U16(pTable + LONG_BYTES);
  for var I:= 0 to pFont.U16(pTable + WORD_BYTES) - 1 do
  begin
    var Entry:= pTable + NAME_START + Int64(I) * NAME_ENTRY;
    var Kind:= pFont.U16(Entry + AT_KIND);
    if Kind > NAME_LICENCE_URL then
      Continue;
    var Mac:= pFont.U16(Entry) = PLATFORM_MAC;
    var Better:= if Mac then RANK_MAC else if pFont.U16(Entry + LONG_BYTES) = LANGUAGE_ENGLISH then RANK_ENGLISH else RANK_OTHER;
    if Better <= Rank[Kind] then
      Continue;
    var Value:= pFont.TextAt(Strings + pFont.U16(Entry + AT_TEXT), pFont.U16(Entry + AT_LENGTH), Mac);
    if Value = '' then
      Continue;
    Rank[Kind]:= Better;
    Text[Kind]:= Value;
  end;
  Result.Family:= Text[NAME_FAMILY];
  Result.Copyright:= Text[NAME_COPYRIGHT];
  Result.Licence:= Trim(Text[NAME_LICENCE] + ' ' + Text[NAME_LICENCE_URL]);
end;

function OneFont(const pFont: TFontBytes; pStart: Int64): TArray<TFontNames>;
begin
  Result:= nil;
  var Version:= pFont.U32(pStart);
  if (Version <> TAG_TRUETYPE) and (Version <> TAG_OPENTYPE) and (Version <> TAG_APPLE) then
    Exit;
  for var I:= 0 to pFont.U16(pStart + LONG_BYTES) - 1 do
  begin
    var Entry:= pStart + DIR_START + I * DIR_ENTRY;
    if pFont.U32(Entry) <> TAG_NAME then
      Continue;
    var Names:= NamesAt(pFont, pFont.U32(Entry + AT_TABLE));
    if Names.Family <> '' then
      Result:= [Names];
    Exit;
  end;
end;

function FontsAt(const pData: TBytes; pBase: Integer): TArray<TFontNames>;
begin
  var Font: TFontBytes;
  Font.Data:= pData;
  Font.Base:= pBase;
  if Font.U32(0) <> TAG_COLLECTION then
    Exit(OneFont(Font, 0));
  Result:= nil;
  var Count:= Font.U32(AT_COUNT);
  if Count <= MOST_FONTS then
    for var I:= 0 to Integer(Count) - 1 do
      Result:= Result + OneFont(Font, Font.U32(DIR_START + I * LONG_BYTES));
end;

function ReadFontNames(const pBytes: TBytes): TArray<TFontNames>;
begin
  Result:= FontsAt(pBytes, 0);
end;

{ A .res is a row of entries: data size, header size, type, name and the rest of the header, data; each starts on a 4-byte border. }
function ReadResourceFonts(const pBytes: TBytes): TArray<TFontNames>;

  function Long(pAt: Int64): Int64;
  begin
    var Value: Cardinal:= 0;
    Move(pBytes[pAt], Value, LONG_BYTES);
    Result:= Value;
  end;

begin
  Result:= nil;
  var At: Int64:= 0;
  while At + 2 * LONG_BYTES <= Length(pBytes) do
  begin
    var DataSize:= Long(At);
    var HeaderSize:= Long(At + LONG_BYTES);
    if (HeaderSize < 2 * LONG_BYTES) or (At + HeaderSize + DataSize > Length(pBytes)) then
      Exit;
    if DataSize > DIR_START then
      Result:= Result + FontsAt(pBytes, At + HeaderSize);
    At:= At + HeaderSize + DataSize;
    At:= (At + RES_ALIGN - 1) and not Int64(RES_ALIGN - 1);
  end;
end;

end.
