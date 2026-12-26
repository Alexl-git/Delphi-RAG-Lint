unit DRagLint.Report.FontOrigin;

{ drag-lint 2.8 -- lane FONTLIC28: where a font comes from, by its name or by the name of its file. The answers come from the lists
  Microsoft publishes (DRagLint.Report.FontList); a font that is in none of them is foUnlisted, never guessed. }

interface

type
  /// <summary>Where a font comes from.</summary>
  TFontOrigin = (
    /// <summary>In none of Microsoft's lists: another maker's font, an own one, or a name with a typing error.</summary>
    foUnlisted,
    /// <summary>In the base set of Windows 10, and of Windows 11 too.</summary>
    foWindows10,
    /// <summary>In the base set of Windows 11 only.</summary>
    foWindows11,
    /// <summary>Part of an optional feature of Windows 10 and 11 (font packages per script).</summary>
    foOptional,
    /// <summary>Listed for Office only: installed with it, or one of its cloud fonts.</summary>
    foOffice,
    /// <summary>In Microsoft's font library, for no Windows from 10 on and not for Office.</summary>
    foMicrosoft,
    /// <summary>A name Windows itself knows: its bitmap fonts and replaced names such as MS Shell Dlg.</summary>
    foSystem);

  /// <summary>What the lists say about one font.</summary>
  TFontFact = record
    /// <summary>The name as Microsoft writes it, without Bold and Italic.</summary>
    Name: string;
    /// <summary>Where it comes from.</summary>
    Origin: TFontOrigin;
    /// <summary>The optional feature for foOptional; else ''.</summary>
    Feature: string;
    /// <summary>True when Office has the font too, for an optional font of Windows.</summary>
    InOffice: Boolean;
    /// <summary>True when Office downloads the font when it is needed (cloud font).</summary>
    Cloud: Boolean;
    /// <summary>True when Microsoft's page says that the font is under an open licence.</summary>
    OpenLicence: Boolean;
    /// <summary>The font vendor the page names; '' = the pages do not say.</summary>
    Vendor: string;
  end;

const
  /// <summary>The origins as font-report --json writes them.</summary>
  FONT_ORIGIN_NAMES: array[TFontOrigin] of string = ('unlisted', 'windows-10', 'windows-11', 'windows-optional', 'office', 'microsoft-other',
    'windows-system');

/// <summary>Looks a font name up.</summary>
/// <param name="pName">The name as a form or code gives it. Case, a leading @ (vertical text) and Bold / Italic at the end do not count,
/// and a name cut at the 31 characters Windows keeps is found.</param>
/// <param name="pFact">Receives the facts; for an unlisted font only Name and Origin are set.</param>
/// <returns>False when no list has the font.</returns>
function FindFont(const pName: string; out pFact: TFontFact): Boolean;

/// <summary>Looks a font file up by its name.</summary>
/// <param name="pFileName">The file, with or without a folder.</param>
/// <param name="pFact">Receives the font of that file. A file with several weights gives one of them.</param>
/// <returns>False when no list names the file.</returns>
function FindFontFile(const pFileName: string; out pFact: TFontFact): Boolean;

/// <summary>The origin of a font in words, for the column of font-report.</summary>
/// <param name="pName">The font name.</param>
/// <returns>A short text; an unlisted font is said to be in no Microsoft list.</returns>
function FontOriginText(const pName: string): string;

/// <summary>A font name without its style: Bold, Italic, Oblique and Regular at the end, a leading @ and outer spaces are cut.</summary>
/// <param name="pName">The name.</param>
/// <returns>The family name.</returns>
function FontFamilyOf(const pName: string): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Generics.Collections
, DRagLint.Report.FontList // dl:unit DRagLint.Report.FontList accepted -- the generated table; this unit is its only reader
  ;

const
  VERTICAL_MARK = '@';
  LEAST_WORD = 4; { a style word cut by the length limit is still this long }
  FULL_NAME = 31; { characters Windows keeps of a font name }
  STYLE_ENDS: array[0..4] of string = ('bold', 'italic', 'oblique', 'regular', 'normal');
  { fonts whose file holds a range of weights and widths; Windows makes a name of every step }
  VARIABLE_FONTS: array[0..3] of string = ('Bahnschrift', 'Cascadia Code', 'Cascadia Mono', 'Segoe UI Variable');
  STEP_WORDS: array[0..13] of string = ('thin', 'extralight', 'light', 'semilight', 'medium', 'semibold', 'extrabold', 'black', 'condensed',
    'semicondensed', 'display', 'text', 'small', 'bold');

type
  TFontTable = class
  strict private
    FFacts: TArray<TFontFact>;
    FByName: TDictionary<string, Integer>;
    FByFile: TDictionary<string, Integer>;
    procedure AddRow(const pRow: string);
    function VariableFont(const pKey: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function IndexOf(const pName: string): Integer;
    function IndexOfFile(const pFile: string): Integer;
    function Fact(pIndex: Integer): TFontFact;
  end;

var
  GTable: TFontTable;

function FontFamilyOf(const pName: string): string;
begin
  Result:= pName.Trim;
  if Result.StartsWith(VERTICAL_MARK) then
    Result:= Result.Substring(1);
  repeat
    var Cut:= Result.LastIndexOf(' ');
    if (Cut < 1) or not MatchText(Result.Substring(Cut + 1), STYLE_ENDS) then
      Exit;
    Result:= Result.Substring(0, Cut).TrimRight;
  until False;
end;

function OriginOf(pCode: Char): TFontOrigin;
begin
  case pCode of
    'W': Result:= foWindows10;
    'N': Result:= foWindows11;
    'O': Result:= foOptional;
    'F': Result:= foOffice;
    'P': Result:= foMicrosoft;
    'S': Result:= foSystem;
  else
    raise EArgumentException.Create('font list: unknown origin ' + pCode);
  end;
end;

constructor TFontTable.Create;
begin
  inherited Create;
  FByName:= TDictionary<string, Integer>.Create;
  FByFile:= TDictionary<string, Integer>.Create;
  for var Row in FONT_LIST do
    AddRow(Row);
end;

destructor TFontTable.Destroy;
begin
  FByFile.Free;
  FByName.Free;
  inherited;
end;

{ Windows comes first when a file is listed for Windows and for Office. }
procedure TFontTable.AddRow(const pRow: string);
type
  TPart = (fpName, fpOrigin, fpFeature, fpOffice, fpLicence, fpVendor, fpFiles);
begin
  var Parts:= pRow.Split(['|']);
  var Row:= Default(TFontFact);
  Row.Name:= Parts[Ord(fpName)];
  Row.Origin:= OriginOf(Parts[Ord(fpOrigin)][1]);
  Row.Feature:= Parts[Ord(fpFeature)];
  Row.InOffice:= Parts[Ord(fpOffice)] <> '';
  Row.Cloud:= Parts[Ord(fpOffice)] = 'cloud';
  Row.OpenLicence:= Parts[Ord(fpLicence)] <> '';
  Row.Vendor:= Parts[Ord(fpVendor)];
  var Index:= Length(FFacts);
  FFacts:= FFacts + [Row];
  FByName.AddOrSetValue(LowerCase(Row.Name), Index);
  for var Name in Parts[Ord(fpFiles)].Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Prior: Integer;
    if not FByFile.TryGetValue(LowerCase(Name), Prior) or
      (Row.Origin in [foWindows10, foWindows11, foOptional, foSystem]) and (FFacts[Prior].Origin in [foOffice, foMicrosoft]) then
      FByFile.AddOrSetValue(LowerCase(Name), Index);
  end;
end;

{ `Bahnschrift SemiBold SemiConden`: the family, when every word after it is a weight or a width, the last one perhaps cut. }
function TFontTable.VariableFont(const pKey: string): Integer;
begin
  Result:= -1;
  for var Family in VARIABLE_FONTS do
  begin
    if not StartsText(Family + ' ', pKey) then
      Continue;
    for var Word in pKey.Substring(Family.Length + 1).Split([' '], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Known:= False;
      var IsCut:= (pKey.Length = FULL_NAME) and (Word.Length >= LEAST_WORD);
      for var Step in STEP_WORDS do
        Known:= Known or (Word = Step) or (IsCut and pKey.EndsWith(Word) and Step.StartsWith(Word));
      if not Known then
        Exit;
    end;
    Exit(FByName[LowerCase(Family)]);
  end;
end;

function TFontTable.IndexOf(const pName: string): Integer;
begin
  var Key:= LowerCase(FontFamilyOf(pName));
  if FByName.TryGetValue(Key, Result) then
    Exit;
  Result:= -1;
  if Key = '' then
    Exit;
  if pName.Trim.Length = FULL_NAME then
    for var I:= 0 to High(FFacts) do
      if StartsText(Key, FFacts[I].Name) then
        Exit(I);
  Result:= VariableFont(Key);
end;

function TFontTable.IndexOfFile(const pFile: string): Integer;
begin
  if not FByFile.TryGetValue(LowerCase(ExtractFileName(pFile.Replace('/', '\'))), Result) then
    Result:= -1;
end;

function TFontTable.Fact(pIndex: Integer): TFontFact;
begin
  Result:= if pIndex >= 0 then FFacts[pIndex] else Default(TFontFact);
end;

function FindFont(const pName: string; out pFact: TFontFact): Boolean;
begin
  var Index:= GTable.IndexOf(pName);
  Result:= Index >= 0;
  pFact:= GTable.Fact(Index);
  if not Result then
    pFact.Name:= FontFamilyOf(pName);
end;

function FindFontFile(const pFileName: string; out pFact: TFontFact): Boolean;
begin
  var Index:= GTable.IndexOfFile(pFileName);
  Result:= Index >= 0;
  pFact:= GTable.Fact(Index);
end;

function FontOriginText(const pName: string): string;
begin
  var Known: TFontFact;
  FindFont(pName, Known);
  case Known.Origin of
    foWindows10: Result:= 'Windows 10 and 11';
    foWindows11: Result:= 'new in Windows 11';
    foOptional: Result:= 'Windows, optional: ' + Known.Feature;
    foOffice: Result:= if Known.Cloud then 'Office (cloud font)' else 'Office';
    foMicrosoft: Result:= 'another Microsoft product';
    foSystem: Result:= 'system name';
  else
    Result:= 'in no Microsoft list';
  end;
end;

initialization
  GTable:= TFontTable.Create;

finalization
  GTable.Free;

end.
