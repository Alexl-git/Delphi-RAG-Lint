unit DRagLint.Report.FormSource;

{ drag-lint 2.11 -- lane FORMS311: one reading of a form file for the form commands (form-check, form-realign, font-report,
  font-replace) and the rules of the category visual, and what could not be read. Before, each of them left a file it could not
  read out without a word, and took a file that breaks off in the middle for a whole one.

  A form in UTF-16 is read too. Delphi itself cannot load one (its stream reader takes FF FE for a binary form), so nothing
  writes such a file: see IsUtf16Form. }

interface

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Core.Model;

type
  /// <summary>A form file that was not read, or not completely.</summary>
  TFormGap = record
    /// <summary>The form file.</summary>
    Path: string;
    /// <summary>Why, one line without a full stop; '' = there is no gap.</summary>
    Why: string;
    /// <summary>True: a part was read, and answers about the form can be short or wrong. False: nothing is known about it.</summary>
    Partly: Boolean;
    /// <summary>A gap.</summary>
    /// <param name="pPath">The form file.</param>
    /// <param name="pWhy">The reason; line ends in it become blanks.</param>
    /// <param name="pPartly">Was a part read?</param>
    /// <returns>The gap.</returns>
    class function Make(const pPath, pWhy: string; pPartly: Boolean): TFormGap; static;
    /// <summary>Is there a gap?</summary>
    /// <returns>False for a form that was read to its end.</returns>
    function Exists: Boolean;
    /// <summary>The reason for a person, with the words `only partly read` when a part was read.</summary>
    /// <returns>One line without the file.</returns>
    function Reason: string;
  end;

  /// <summary>The content of a form file.</summary>
  TFormSource = record
    /// <summary>The text form as UTF-8 without a byte order mark.</summary>
    Bytes: TBytes;
    /// <summary>Is the file a binary form?</summary>
    Binary: Boolean;
    /// <summary>Is the file a text form in UTF-16, see IsUtf16Form?</summary>
    Utf16: Boolean;
    /// <summary>The objects; index 0 is the form.</summary>
    Objects: TArray<TDfmObjectRow>;
    /// <summary>The property rows. The value of a Glyph.Data is the size of its bitmap, 16x16; '' = it is none.</summary>
    Rows: TArray<TDfmPropertyRow>;
    /// <summary>What is missing. Without an object the file is no form: Partly is then False.</summary>
    Gap: TFormGap;
    /// <summary>Reads a form file: text in ANSI, UTF-8 or UTF-16, or binary of any Delphi version.</summary>
    /// <param name="pPath">The .dfm.</param>
    /// <returns>The content.</returns>
    /// <exception cref="EDfmReadError">The file is missing, or a binary form that cannot be read to its end.</exception>
    /// <exception cref="ESourceUnreadable">Another program holds the file.</exception>
    /// <exception cref="ETreeTooDeep">The file nests more objects than Windows can.</exception>
    class function Read(const pPath: string): TFormSource; static;
  end;

/// <summary>Is this a text form in UTF-16, with or without a byte order mark?</summary>
/// <param name="pBytes">The bytes of the file.</param>
/// <returns>True for one Delphi cannot load.</returns>
/// <remarks>Pure.</remarks>
function IsUtf16Form(const pBytes: TBytes): Boolean;

/// <summary>Names gaps the way every command names a file it did not read: a line on stderr, a row in the JSON answer, exit code 2.</summary>
/// <param name="pGaps">The gaps.</param>
/// <param name="pAsked">Which files the command was asked about; nil = all.</param>
/// <returns>The gaps that were named, in their order.</returns>
/// <remarks>Uses TSourceFile.Report: outside of a run of the command line nothing is printed.</remarks>
function NameFormGaps(const pGaps: TArray<TFormGap>; const pAsked: TPredicate<string>): TArray<TFormGap>;

/// <summary>Adds the gaps to a JSON answer: `not_read` and `partly_read`, arrays of paths. The reasons are in `unreadable_files`, which the
/// command line adds for every verb.</summary>
/// <param name="pRoot">The document.</param>
/// <param name="pGaps">The gaps.</param>
procedure AddGapsToJson(const pRoot: TJSONObject; const pGaps: TArray<TFormGap>);

implementation

uses
  System.Math,
  System.StrUtils,
  DRagLint.Core.Encoding,  // dl:unit DRagLint.Core.Encoding accepted -- the words for a file that was read in part belong to that unit
  DRagLint.FieldRepo.DfmRead,
  DRagLint.Parser.DFM;

const
  LITTLE_MARK = $FEFF;
  BIG_MARK = $FFFE;
  UTF8_MARK: array[0..2] of Byte = ($EF, $BB, $BF);

{ A message about a damaged binary form holds bytes of that form. }
function Printable(const pWhy: string): string;
const
  LONGEST = 200;
  UNPRINTABLE = '?';
begin
  Result:= pWhy.Replace(#13, ' ').Replace(#10, ' ').Trim;
  for var I:= 1 to Length(Result) do
    if (Result[I] < ' ') or ((Result[I] >= #$7F) and (Result[I] <= #$9F)) or (Result[I] = #$FFFD) then
      Result[I]:= UNPRINTABLE;
  if Length(Result) > LONGEST then
    Result:= Copy(Result, 1, LONGEST) + '...';
end;

class function TFormGap.Make(const pPath, pWhy: string; pPartly: Boolean): TFormGap;
begin
  Result.Path:= pPath;
  Result.Why:= Printable(pWhy.Replace(' ' + pPath + ':', ':'));
  Result.Partly:= pPartly;
end;

function TFormGap.Exists: Boolean;
begin
  Result:= Why <> '';
end;

function TFormGap.Reason: string;
begin
  Result:= (if Partly then PARTLY_READ else '') + Why;
end;

{ Without a mark: a form begins with ASCII letters or blanks, so every second byte is 0. pZero: the place of the first one. }
function IsBareUtf16(const pBytes: TBytes; pZero: Integer): Boolean;
begin
  Result:= (Length(pBytes) >= SizeOf(LongWord)) and (pBytes[pZero] = 0) and (pBytes[1 - pZero] in [9..Ord('z')]) and
    (pBytes[pZero + SizeOf(Char)] = 0) and (pBytes[1 - pZero + SizeOf(Char)] <> 0);
end;

function HasMark(const pBytes: TBytes; pMark: Word): Boolean;
begin
  Result:= (Length(pBytes) >= SizeOf(Word)) and (PWord(@pBytes[0])^ = pMark);
end;

function IsBigEndian(const pBytes: TBytes): Boolean;
begin
  Result:= HasMark(pBytes, BIG_MARK) or IsBareUtf16(pBytes, 0);
end;

function IsUtf16Form(const pBytes: TBytes): Boolean;
begin
  Result:= HasMark(pBytes, LITTLE_MARK) or IsBareUtf16(pBytes, 1) or IsBigEndian(pBytes);
end;

{ UTF-8 without a mark. }
function Utf16ToUtf8(const pBytes: TBytes): TBytes;
begin
  Result:= TEncoding.Convert(if IsBigEndian(pBytes) then TEncoding.BigEndianUnicode else TEncoding.Unicode, TEncoding.UTF8, pBytes);
  { the converter takes the mark for a character }
  if (Length(Result) >= Length(UTF8_MARK)) and CompareMem(@Result[0], @UTF8_MARK[0], Length(UTF8_MARK)) then
    Delete(Result, 0, Length(UTF8_MARK));
end;

{ `C:\x\u.dfm(12,3): parse error [ERROR]` gives `line 12, column 3 is no form text`. }
function FaultOf(const pPath: string; const pDiagnostics: TArray<string>): string;
begin
  if pDiagnostics = nil then
    Exit('');
  Result:= pDiagnostics[0];
  if not StartsText(pPath + '(', Result) then
    Exit;
  var Place:= Result.Substring(pPath.Length + 1);
  var Numbers:= Place.Substring(0, Place.IndexOf(')')).Split([',']);
  if Length(Numbers) = 2 then
    Result:= Format('line %s, column %s is no form text', [Numbers[0], Numbers[1]]);
end;

{ The line of a second object without a parent; 0 when there is none. }
function SecondForm(const pObjects: TArray<TDfmObjectRow>): Integer;
begin
  for var I:= 1 to High(pObjects) do
    if pObjects[I].Depth <= pObjects[0].Depth then
      Exit(pObjects[I].StartLine);
  Result:= 0;
end;

{ A number of four bytes, the lowest first, at a place counted in bytes; -1 = the text ends before it. }
function NumberAt(const pHex: string; pAt: Integer): Integer;
const
  DIGITS = 2;
  BYTES = 4;
begin
  Result:= -1;
  if pHex.Length < (pAt + BYTES) * DIGITS then
    Exit;
  var Text:= '';
  for var I:= BYTES - 1 downto 0 do
    Text:= Text + pHex.Substring((pAt + I) * DIGITS, DIGITS);  // dl:ok concat-in-loop@3089 -- REVIEWED 2026-12-28 FORMS311: four times two characters
  Result:= Integer(StrToInt64Def('$' + Text, -1));
end;

{ The size of the bitmap in the property at pLine of the text form, 16x16; '' = no bitmap. The value begins with its length, then the file of the bitmap follows. }
function BitmapSize(const pLines: TArray<string>; pLine: Integer): string;
const
  WIDTH_AT = 22;
  HEIGHT_AT = 26;
  ENOUGH = 60; { digits up to the end of the height }
  MARK_AT = 8;
  MARK = '424D';
begin
  var Hex:= '';
  for var I:= pLine to Min(High(pLines), pLine + ENOUGH) do
  begin
    Hex:= Hex + pLines[I].Trim.Replace('}', '').Replace(' ', '');  // dl:ok concat-in-loop@1b23 -- REVIEWED 2026-12-28 FORMS311: ends after 60 characters, with the first or second line
    if (Hex.Length >= ENOUGH) or pLines[I].Contains('}') then
      Break;
  end;
  if not SameText(Hex.Substring(MARK_AT, Length(MARK)), MARK) then
    Exit('');
  Result:= Format('%dx%d', [NumberAt(Hex, WIDTH_AT), Abs(NumberAt(Hex, HEIGHT_AT))]);
end;

procedure ReadBitmapSizes(var pSource: TFormSource);
const
  GLYPH = 'Glyph.Data';
begin
  var Lines: TArray<string>:= nil;
  for var I:= 0 to High(pSource.Rows) do
    if (pSource.Rows[I].Depth = 0) and SameText(pSource.Rows[I].Name, GLYPH) then
    begin
      if Lines = nil then
        Lines:= TEncoding.ANSI.GetString(pSource.Bytes).Split([#10]);
      { the digits begin in the line below the name }
      pSource.Rows[I].ValueText:= BitmapSize(Lines, pSource.Rows[I].StartLine);
    end;
end;

class function TFormSource.Read(const pPath: string): TFormSource;
begin
  Result:= Default(TFormSource);
  if not FileExists(pPath) then
    raise EDfmReadError.CreateFmt('the form file does not exist: %s', [pPath]);
  var Raw:= TSourceFile.ReadAllBytes(pPath);
  Result.Utf16:= IsUtf16Form(Raw);
  Result.Bytes:= if Result.Utf16 then Utf16ToUtf8(Raw) else DfmTextBytes(pPath, Result.Binary);
  var Parser:= TDFMParser.Create;
  try
    var Parsed:= Parser.Parse(Result.Bytes, pPath);
    Result.Objects:= Parsed.DfmObjects;
    var Fault:= FaultOf(pPath, Parsed.Diagnostics);
    if Raw = nil then
      Result.Gap:= TFormGap.Make(pPath, 'the file is empty', False)
    else if Result.Objects = nil then
      Result.Gap:= TFormGap.Make(pPath, 'there is no form in it', False)
    else if SecondForm(Result.Objects) > 0 then
      Result.Gap:= TFormGap.Make(pPath, Format('a second form begins in line %d', [SecondForm(Result.Objects)]), False)
    else if Fault <> '' then
      Result.Gap:= TFormGap.Make(pPath, Fault, True);
  finally
    Parser.Free;
  end;
  Result.Rows:= ExtractDfmPropertyRowsFromBytes(Result.Bytes);
  ReadBitmapSizes(Result);
end;

procedure AddGapsToJson(const pRoot: TJSONObject; const pGaps: TArray<TFormGap>);
const
  NAMES: array[Boolean] of string = ('not_read', 'partly_read');
begin
  for var Partly:= False to True do
  begin
    var Paths:= TJSONArray.Create;
    pRoot.AddPair(NAMES[Partly], Paths);
    for var Gap in pGaps do
      if Gap.Partly = Partly then
        Paths.Add(Gap.Path);
  end;
end;

function NameFormGaps(const pGaps: TArray<TFormGap>; const pAsked: TPredicate<string>): TArray<TFormGap>;
begin
  Result:= nil;
  for var Gap in pGaps do
  begin
    if Assigned(pAsked) and not pAsked(Gap.Path) then
      Continue;
    Result:= Result + [Gap];
    TSourceFile.Report(Gap.Path, Gap.Reason);  // dl:ok function-result-ignored -- without a run of the command line there is nobody to tell
  end;
end;

end.
