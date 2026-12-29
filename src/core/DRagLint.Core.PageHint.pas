unit DRagLint.Core.PageHint;

/// <summary>What the bytes of an ANSI file look like. A hint for a person: it never decides how a file is read.</summary>
/// <remarks>Fixed rules, no statistics over other files: the same bytes always give the same answer.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>PageHint: the bytes contradict Windows-1252 and no page is recognised.</summary>
  HINT_UNKNOWN = -1;
  /// <summary>PageHint: nothing speaks against Windows-1252.</summary>
  HINT_NONE = 0;

/// <summary>Judges the bytes above 127 of a file that nobody declared.</summary>
/// <param name="pBytes">The raw bytes, without a mark and no valid UTF-8.</param>
/// <returns>HINT_NONE, a page number that fits better than 1252, or HINT_UNKNOWN.</returns>
/// <remarks>Western text has single letters above 127 between ASCII ones. Four and more in one word that do not count up (a table of
/// letters does) are other writing. Then: Cyrillic 1251, 866 or 20866 by where the small letters stand, Japanese 932 by its kana, Chinese 936
/// by its pairs. Greek, Hebrew, Arabic, Thai and Korean are not told apart: HINT_UNKNOWN, or one of the pages above.</remarks>
function PageHint(const pBytes: TBytes): Integer;

/// <summary>The ANSI page of a Windows language, for a hint out of a project file (VerInfo_Locale, Locale= of a .dof).</summary>
/// <param name="pLocale">The language number, e.g. 1049.</param>
/// <returns>The page, e.g. 1251; 0 when the language is unknown or has none.</returns>
function PageOfLocale(pLocale: Integer): Integer;

implementation

uses
  Winapi.Windows;

const
  FIRST_HIGH = $80;
  LAST_SMALL_LETTERS = $FB;
  WORD_BYTES = 4; { so many high bytes in a row are no Western word }

type
  { how many bytes of the foreign words stand in each quarter of the upper half }
  TByteCounts = record
    Total  : Integer;
    From80 : Integer; { 80..AF: 866 capitals and half of the small letters }
    FromC0 : Integer; { C0..DF: 1251 capitals, 20866 small letters }
    FromE0 : Integer; { E0..FF: 1251 small letters, 20866 capitals }
    Above1255: Integer; { FB..FF: small letters of 1251, none of the Hebrew page }
    Pairs  : Integer; { pairs B0..F7 A1..FE }
    Count  : Integer; { the words }
  end;

{ True for a run that is a table: most bytes are one more than the byte before. }
function IsTable(const pBytes: TBytes; pStart, pEnd: Integer): Boolean;
const
  HALF = 2;
begin
  var Steps: Integer:= 0;
  for var I: Integer:= pStart + 1 to pEnd - 1 do
    if Abs(pBytes[I] - pBytes[I - 1]) <= 1 then Inc(Steps); { a line of one drawing sign counts too }
  Result:= Steps * HALF > pEnd - pStart - 1;
end;

procedure CountRun(const pBytes: TBytes; pStart, pEnd: Integer; var pCounts: TByteCounts);
begin
  Inc(pCounts.Count);
  Inc(pCounts.Total, pEnd - pStart);
  for var I: Integer:= pStart to pEnd - 1 do
    case pBytes[I] of
      $80..$AF: Inc(pCounts.From80);
      $C0..$DF: Inc(pCounts.FromC0);
      $E0..$FF:
        begin
          Inc(pCounts.FromE0);
          if pBytes[I] >= LAST_SMALL_LETTERS then Inc(pCounts.Above1255);
        end;
    end;
  var At: Integer:= pStart;
  while At < pEnd - 1 do
  begin
    var First: Byte:= pBytes[At];
    var Second: Byte:= pBytes[At + 1];
    if (First in [$B0..$F7]) and (Second >= $A1) then Inc(pCounts.Pairs);  // dl:ok magic-literal@c4e0 -- the letters of code page 936
    Inc(At, 2);
  end;
end;

{ In Japanese and Chinese the second byte of a pair can be below 128, so a word is not one run of high bytes: kana are looked for in the whole text. }
function KanaPairs(const pBytes: TBytes): Integer;
begin
  Result:= 0;
  var I: Integer:= 0;
  while I < High(pBytes) do
  begin
    if (pBytes[I] = $83) and (pBytes[I + 1] in [$40..$96]) or (pBytes[I] = $82) and (pBytes[I + 1] in [$9F..$F1]) then  // dl:ok magic-literal@b8b1 -- the kana of code page 932
    begin
      Inc(Result);
      Inc(I);
    end;
    Inc(I);
  end;
end;

function PageHint(const pBytes: TBytes): Integer;
const
  CYRILLIC_WIN = 1251;
  CYRILLIC_DOS = 866;
  CYRILLIC_KOI = 20866;
  JAPANESE     = 932;
  CHINESE      = 936;
  KANA_ENOUGH  = 3;
  MOST         = 2; { more than the half }
begin
  var Counts: TByteCounts:= Default(TByteCounts);
  var Start: Integer:= -1;
  for var I: Integer:= 0 to High(pBytes) + 1 do  // dl:ok loop-off-by-one@07b8 -- REVIEWED 2026-12-29 CODEPAGE313: one more, the end closes the last word; no byte is read there
  begin
    var InRun: Boolean:= (I < Length(pBytes)) and (pBytes[I] >= FIRST_HIGH);
    if InRun and (Start < 0) then Start:= I;
    if InRun or (Start < 0) then Continue;
    if (I - Start >= WORD_BYTES) and not IsTable(pBytes, Start, I) then CountRun(pBytes, Start, I, Counts);
    Start:= -1;
  end;
  if KanaPairs(pBytes) >= KANA_ENOUGH then Exit(JAPANESE);
  if Counts.Count = 0 then Exit(HINT_NONE);
  if Counts.From80 * MOST > Counts.Total then Exit(CYRILLIC_DOS);
  if Counts.FromC0 + Counts.FromE0 < Counts.Total then
    Exit(if Counts.Pairs * MOST * MOST > Counts.Total then CHINESE else HINT_UNKNOWN);
  if (Counts.FromC0 = 0) and (Counts.Above1255 = 0) then Exit(HINT_UNKNOWN); { Hebrew stands in E0..FA, Russian needs more }
  Result:= if Counts.FromE0 >= Counts.FromC0 then CYRILLIC_WIN else CYRILLIC_KOI;
end;

function PageOfLocale(pLocale: Integer): Integer;
const
  DIGITS = 8;
begin
  var Text: array[0..DIGITS - 1] of Char;
  var Size: Integer:= if pLocale <= 0 then 0 else GetLocaleInfo(pLocale, LOCALE_IDEFAULTANSICODEPAGE, Text, DIGITS);
  Result:= if Size = 0 then 0 else StrToIntDef(PChar(@Text), 0);
end;

end.