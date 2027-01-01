unit DRagLint.Report.Texts;

{ drag-lint 2.17, translation helper, first step (lanes TRANSA317 and TRANSB317): one row for each text a program can show, whatever
  it comes from. Each kind of origin is an ITextSource: forms (DRagLint.Report.TextsForm), the field repository
  (DRagLint.Report.TextsRepo), the code (DRagLint.Report.TextsCode). This unit holds the row, its key, its hash, the tests on the
  text alone and the table. Contract: docs\wiki\export-texts.md. }

interface

uses
  System.Generics.Collections,
  DRagLint.Report.TextsSecret;

type
  /// <summary>Where a text comes from.</summary>
  TTextKind = (
    /// <summary>A property of a form, frame or data module.</summary>
    tkForm,
    /// <summary>One line of a string list of a form.</summary>
    tkFormList,
    /// <summary>A label, long label or hint of a field in the repository.</summary>
    tkRepoField,
    /// <summary>A caption of a grid column or band in the repository.</summary>
    tkRepoGrid,
    /// <summary>The text of a value in the repository.</summary>
    tkRepoValue,
    /// <summary>A message of the repository.</summary>
    tkRepoMessage,
    /// <summary>A resourcestring.</summary>
    tkResourceString,
    /// <summary>A string constant.</summary>
    tkConst,
    /// <summary>A text written in a statement.</summary>
    tkLiteral);

  /// <summary>One text at one place.</summary>
  TUserText = record
    /// <summary>Names the text for good, see FormTextKey, RepoTextKey and CodeTextKey. TTextList.Add makes it unique.</summary>
    Key: string;
    /// <summary>Its origin.</summary>
    Kind: TTextKind;
    /// <summary>The text itself, decoded: no quotes, no #nnn, real line ends.</summary>
    Text: string;
    /// <summary>'' for a text of the user; else why it probably is none, a few words.</summary>
    NoText: string;
    /// <summary>The place for a person: `TMainForm > Panel1 > Button1: TButton`, `TMainForm.SaveClick`, `ORDERS.QTY`.</summary>
    Place: string;
    /// <summary>The full path of the file.</summary>
    FilePath: string;
    /// <summary>1-based; 0 = the origin has no lines.</summary>
    Line: Integer;
    /// <summary>The property, column or constant that holds the text; '' = none.</summary>
    Prop: string;
    /// <summary>1-based place in a list, or among the texts of a routine; 0 = the text has a name. It changes when a text is added before it, so
    /// it is no part of the key. The key up to its # and this number name one text.</summary>
    ItemNo: Integer;
    /// <summary>The longest text the origin can hold; 0 = no limit.</summary>
    MaxLength: Integer;
    /// <summary>What a translator should know; '' = nothing.</summary>
    Note: string;
    /// <summary>Why it can be a password although it is not masked, a few words; '' = the way it takes says nothing. It is no column of the table:
    /// SuspiciousTexts names the text at the end of the answer.</summary>
    Doubt: string;
  end;

  /// <summary>What was asked for.</summary>
  TTextInput = record
    /// <summary>The project file; '' = a folder was given.</summary>
    Project: string;
    /// <summary>The folder paths are shown relative to.</summary>
    BaseDir: string;
    /// <summary>Full paths of the own .pas, .dpr, .dpk, .inc and .dfm files, each once.</summary>
    Files: TArray<string>;
    /// <summary>The field repository; '' = none.</summary>
    RepoFile: string;
  end;

  /// <summary>The texts of a run.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TTextList = class
  private
    FItems: TList<TUserText>;
    FKeys: TDictionary<string, Integer>; { how often a key was asked for, lower case }
    FSecrets: TTextSecrets;
  public
    /// <summary>Creates an empty list.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>Adds a text. An empty text is left out. A key that is there already gets ~2, ~3 and so on behind it. The table goes to other
    /// people: a text that holds a password, or has SECRET_REASON as NoText, is replaced by MASKED_VALUE, also in the hash of its key, and a
    /// password in the key, the place, the property or the note is masked. The note of a text for the user names what Format replaces.</summary>
    /// <param name="pText">The text with its key.</param>
    procedure Add(const pText: TUserText);
    /// <summary>The texts in the order they were added.</summary>
    property Items: TList<TUserText> read FItems;
  end;

  /// <summary>One origin of texts.</summary>
  ITextSource = interface
    ['{6E2B7E0E-3B0C-4C2B-9C2D-7A4B51D0A317}']
    /// <summary>Adds every text of this origin. A text that probably is none for the user is added too, with NoText.</summary>
    /// <param name="pInput">What was asked for.</param>
    /// <param name="pTexts">Receives the texts, file by file in the order of pInput.Files, inside a file from top to bottom.</param>
    /// <remarks>Read-only. A file that cannot be read costs its own texts only and is named with TSourceFile.Report.</remarks>
    procedure Collect(const pInput: TTextInput; const pTexts: TTextList);
  end;

  /// <summary>Gives the cells of more columns for one text.</summary>
  /// <param name="pIndex">The index in TTextList.Items.</param>
  /// <param name="pCells">The cells.</param>
  /// <returns>False = leave the row out.</returns>
  TMoreCells = reference to function(pIndex: Integer; out pCells: TArray<string>): Boolean;

const
  /// <summary>The word of each kind in the table.</summary>
  TEXT_KIND_NAMES: array[TTextKind] of string = ('form', 'form-list', 'repo-field', 'repo-grid', 'repo-value', 'repo-message',
    'resourcestring', 'const', 'literal');
  /// <summary>The columns of the table, in their order. New ones go to the end.</summary>
  TEXT_COLUMNS: array[0..11] of string = ('key', 'kind', 'text', 'no_user_text', 'place', 'file', 'line', 'property', 'item',
    'max_length', 'note', 'text_hash');

/// <summary>The hash that shows later that a source text has changed.</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>`h` and the first 12 hexadecimal digits of the SHA-256 of the text in UTF-8. CRLF and CR count as LF. The letter keeps a
/// spreadsheet from reading it as a number.</returns>
/// <remarks>Pure.</remarks>
function TextHash(const pText: string): string;

/// <summary>The key of a text of a form: `form:uMain/Panel1.Button1/Caption`.</summary>
/// <param name="pUnit">The unit of the form, without folder and extension.</param>
/// <param name="pObject">The object; '' = the form itself, written `(form)`.</param>
/// <param name="pProp">The property with the item it lies in.</param>
/// <returns>The key.</returns>
function FormTextKey(const pUnit, pObject, pProp: string): string;

/// <summary>The key of a text of the field repository: `repo:field/ORDERS.QTY/DISPLAY_LABEL`.</summary>
/// <param name="pWhat">field, value, grid, band or message.</param>
/// <param name="pOwner">The names of the row, joined with dots.</param>
/// <param name="pColumn">The column that holds the text.</param>
/// <returns>The key.</returns>
function RepoTextKey(const pWhat, pOwner, pColumn: string): string;

/// <summary>The key of a text in the code: `res:uTexts/SNoOrder`, `const:uTexts/TITLE`, `code:uMain/TMainForm.SaveClick/#h0123456789ab`.</summary>
/// <param name="pKind">tkResourceString, tkConst or tkLiteral.</param>
/// <param name="pUnit">The unit, without folder and extension.</param>
/// <param name="pOwner">The qualified name of the constant, or of the routine a literal stands in; '' = outside of a routine.</param>
/// <param name="pText">The text; only a literal, which has no name, has its hash in the key.</param>
/// <returns>The key.</returns>
function CodeTextKey(pKind: TTextKind; const pUnit, pOwner, pText: string): string;

/// <summary>Why a text probably is none for the user, judged by the text alone.</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>'' = it can be one. Else `no letters`, `file or address`, `GUID`, `SQL`, `registry key`, `connection`.</returns>
/// <remarks>Pure. A single word is never judged here: `Save` is a text, and `ORDER_NO` can be one.</remarks>
function NoTextReason(const pText: string): string;

/// <summary>Does a text look like a name in a program: letters, digits, underscore and dot, with a digit, an underscore, a dot or a
/// capital inside?</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>True for `cxGrid1`, `ORDER_NO`, `Office2019Colorful`; False for `Save`, `SAVE` and everything with a blank.</returns>
/// <remarks>Pure.</remarks>
function LooksLikeName(const pText: string): Boolean;

/// <summary>A text as a cell that a spreadsheet does not change.</summary>
/// <param name="pText">The text.</param>
/// <returns>The text; with an apostrophe in front when it begins like a formula, is a number or a date, or begins with an apostrophe.</returns>
/// <remarks>Pure. TextOfCell is the way back.</remarks>
function SafeForSheet(const pText: string): string;

/// <summary>A table a spreadsheet opens (RFC 4180).</summary>
/// <param name="pNames">The names of the columns.</param>
/// <param name="pRows">The cells; a cell that holds words goes through SafeForSheet first.</param>
/// <param name="pSeparator">Between the cells; a cell that holds it is quoted.</param>
/// <returns>One line for the names and one for each row, CRLF behind each.</returns>
/// <remarks>Pure.</remarks>
function SheetOf(const pNames: array of string; const pRows: TArray<TArray<string>>; pSeparator: Char): string;

/// <summary>The table.</summary>
/// <param name="pTexts">The texts.</param>
/// <param name="pBaseDir">Files are written relative to this folder.</param>
/// <param name="pSeparator">Between the cells; a cell that holds it is quoted.</param>
/// <param name="pSkipMarked">True = leave out what has NoText.</param>
/// <param name="pMoreNames">Columns to add at the right end.</param>
/// <param name="pMoreCells">Their cells for the text with this index, ready for a sheet; False = leave the row out. nil = no more columns.</param>
/// <returns>A line with TEXT_COLUMNS and one record for each text, CRLF behind each. A text that a spreadsheet would change (a formula,
/// a number, a date) has an apostrophe in front, as has every text that begins with one: TextOfCell takes it away.</returns>
function TextsToCsv(const pTexts: TTextList; const pBaseDir: string; pSeparator: Char; pSkipMarked: Boolean; const pMoreNames: TArray<string> = nil;
  const pMoreCells: TMoreCells = nil): string;

/// <summary>The text of a cell of the column `text`, or of a translation somebody typed beside it.</summary>
/// <param name="pCell">The cell, without the quotes of the file.</param>
/// <returns>The cell without its first apostrophe when TextsToCsv protects the rest like that, else the cell: a spreadsheet takes the
/// apostrophe away when somebody enters the cell again, and `'s avonds` then has only its own one.</returns>
/// <remarks>Pure.</remarks>
function TextOfCell(const pCell: string): string;

/// <summary>What Format replaces in a text.</summary>
/// <param name="pText">The decoded text.</param>
/// <returns>`%s, %.2f, %0:d, %%` in their order; '' = nothing. The sign in `100 % sure` is none.</returns>
/// <remarks>Pure.</remarks>
function Placeholders(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Hash,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Core.NameRegEx,
  DRagLint.Parser.SecretMask,
  DRagLint.Report.TextsRules;

const
  HASH_MARK = 'h';
  HASH_DIGITS = 12;
  APOSTROPHE = '''';

{ ---------- the list ---------- }

constructor TTextList.Create;
begin
  inherited Create;
  FItems:= TList<TUserText>.Create;
  FKeys:= TDictionary<string, Integer>.Create;
  FSecrets:= TTextSecrets.Create;
end;

destructor TTextList.Destroy;
begin
  FSecrets.Free;
  FKeys.Free;
  FItems.Free;
  inherited;
end;

{ Hex = '0123456789ABCDEF': the digits a number is written with. Under another name they can be a key. }
function IsHexDigits(const pRow: TUserText): Boolean;
begin
  Result:= (pRow.Kind in [tkConst, tkLiteral]) and TRegEx.IsMatch(pRow.Prop, '(?i)^c?_?hex_?(digits?|chars?)?$') and
    TRegEx.IsMatch(pRow.Text, '^0123456789(ABCDEF|abcdef)[ >]*$');
end;

procedure TTextList.Add(const pText: TUserText);
begin
  if pText.Text = '' then
    Exit;
  var Row:= pText;
  if (Row.NoText = SECRET_REASON) or not IsHexDigits(Row) and FSecrets.IsSecret(Row.Text, Row.NoText = '') then
  begin
    Row.Text:= MASKED_VALUE;
    Row.Key:= Row.Key.Replace(TextHash(pText.Text), TextHash(MASKED_VALUE));
    if Row.NoText = '' then
      Row.NoText:= SECRET_REASON;
  end;
  Row.Key:= FSecrets.Clean(Row.Key);
  Row.Place:= FSecrets.Clean(Row.Place);
  Row.Prop:= FSecrets.Clean(Row.Prop);
  Row.Note:= FSecrets.Clean(Row.Note);
  var Marks:= if Row.NoText = '' then Placeholders(Row.Text) else '';
  if Marks <> '' then
    Row.Note:= Row.Note + (if Row.Note = '' then '' else '; ') + 'keep ' + Marks;
  var Times:= 0;
  FKeys.TryGetValue(LowerCase(Row.Key), Times);
  Inc(Times);
  FKeys.AddOrSetValue(LowerCase(Row.Key), Times);
  if Times > 1 then
    Row.Key:= Format('%s~%d', [Row.Key, Times]);
  FItems.Add(Row);
end;

{ ---------- keys ---------- }

function TextHash(const pText: string): string;
begin
  Result:= HASH_MARK + Copy(THashSHA2.GetHashString(pText.Replace(#13#10, #10).Replace(#13, #10)), 1, HASH_DIGITS);
end;

function FormTextKey(const pUnit, pObject, pProp: string): string;
begin
  Result:= Format('form:%s/%s/%s', [pUnit, if pObject = '' then '(form)' else pObject, pProp]);
end;

function RepoTextKey(const pWhat, pOwner, pColumn: string): string;
begin
  Result:= Format('repo:%s/%s/%s', [pWhat, pOwner, pColumn]);
end;

function CodeTextKey(pKind: TTextKind; const pUnit, pOwner, pText: string): string;
begin
  case pKind of
    tkResourceString: Result:= Format('res:%s/%s', [pUnit, pOwner]);
    tkConst: Result:= Format('const:%s/%s', [pUnit, pOwner]);
  else
    Result:= Format('code:%s/%s/#%s', [pUnit, if pOwner = '' then '(unit)' else pOwner, TextHash(pText)]);
  end;
end;

{ ---------- is it a text? ---------- }

function HasLetter(const pText: string): Boolean;
begin
  Result:= False;
  for var Ch in pText do
    if Ch.IsLetter then
      Exit(True);
end;

function IsGuid(const pText: string): Boolean;
const
  GUID_LENGTH = 38;
begin
  Result:= (pText.Length = GUID_LENGTH) and pText.StartsWith('{') and pText.EndsWith('}');
  for var Ch in pText do
    Result:= Result and CharInSet(Ch, ['{', '}', '-', '0'..'9', 'A'..'F', 'a'..'f']);
end;

{ `C:\x`, `\\server\x`, `http://x`, `*.txt`, `readme.txt`; a sentence with an address in it is a text. }
function IsAddress(const pText: string): Boolean;
begin
  if pText.StartsWith('\\') or (pText.Length > 2) and pText.Chars[0].IsLetter and pText.Substring(1).StartsWith(':\') then
    Exit(True);
  if pText.Contains(' ') then
    Exit(False);
  Result:= pText.Contains('://') or StartsText('www.', pText) or pText.StartsWith('*.') or
    MatchText(ExtractFileExt(pText), ['.txt', '.ini', '.exe', '.dll', '.bmp', '.ico', '.png', '.jpg', '.gif', '.html', '.htm', '.xml', '.json',
      '.csv', '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.rtf', '.log', '.dat', '.db', '.fdb', '.gdb', '.fr3', '.chm', '.hlp']);
end;

{ `Select a customer from the list` is a text: English has an article there, SQL a star, a WHERE or none of them. }
function IsSql(const pText: string): Boolean;
begin
  var OneLine:= pText.Replace(#13, ' ').Replace(#10, ' ').Replace(#9, ' ');
  var Line:= ' ' + OneLine.Trim.ToUpper + ' ';
  var Article:= Line.Contains(' THE ') or Line.Contains(' A ') or Line.Contains(' AN ');
  if Line.StartsWith(' SELECT ') then
    Exit(Line.Contains(' FROM ') and (not Article or Line.Contains('*') or Line.Contains(' WHERE ')));
  if Line.StartsWith(' INSERT INTO ') then
    Exit(Line.Contains(' VALUES') or Line.Contains(' SELECT '));
  if Line.StartsWith(' UPDATE ') then
    Exit(Line.Contains(' SET ') and Line.Contains('='));
  if Line.StartsWith(' DELETE FROM ') then
    Exit(not Article);
  Result:= Line.StartsWith(' EXECUTE PROCEDURE ') or Line.StartsWith(' CREATE TABLE ') or Line.StartsWith(' ALTER TABLE ');
end;

function NoTextReason(const pText: string): string;
begin
  var Text:= pText.Trim;
  if not HasLetter(Text) then
    Result:= 'no letters'
  else if IsGuid(Text) then
    Result:= 'GUID'
  else if StartsText('Software\', Text) or StartsText('HKEY_', Text) then
    Result:= 'registry key'
  else if ContainsText(Text, 'password=') or ContainsText(Text, 'pwd=') then
    Result:= 'connection'
  else if IsAddress(Text) then
    Result:= 'file or address'
  else if IsSql(Text) then
    Result:= 'SQL'
  else
    Result:= '';
end;

function LooksLikeName(const pText: string): Boolean;
begin
  Result:= False;
  if (pText = '') or pText.EndsWith('.') or not (pText.Chars[0].IsLetter or (pText.Chars[0] = '_')) then
    Exit;
  for var I:= 0 to pText.Length - 1 do
  begin
    var Ch:= pText.Chars[I];
    if not (IsNameChar(Ch) or (Ch = '.')) then
      Exit(False);
    Result:= Result or CharInSet(Ch, ['0'..'9', '_', '.']) or (I > 0) and CharInSet(Ch, ['A'..'Z']) and CharInSet(pText.Chars[I - 1], ['a'..'z']);
  end;
end;

function Placeholders(const pText: string): string;
begin
  var Marks: TArray<string>:= nil;
  var IsFormat:= False;
  for var Match in TRegEx.Matches(pText, '%%|%(\d+:)?-?(\d+|\*)?(\.(\d+|\*))?[sdnfgmpxueSDNFGMPXUE]') do
  begin
    Marks:= Marks + [Match.Value];
    IsFormat:= IsFormat or not IsPercentBeforeWord(pText, Match.Index - 1);
  end;
  Result:= if IsFormat then string.Join(', ', Marks) else '';
end;

{ ---------- the table ---------- }

{ A cell with a digit whose only words belong to a number or a date. }
function IsNumberOrDate(const pText: string): Boolean;
const
  { `Sept 5`, `12 a` and, in an Excel of that language, `5 Juni`, `1 mars`, `3 enero` become a date or a time }
  WORDS: array[0..90] of string = ('a', 'p', 'e', 'am', 'pm', 'eur', 'usd', 'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'sept', 'oct', 'nov', 'dec',
    'january', 'february', 'march', 'april', 'june', 'july', 'august', 'september', 'october', 'november', 'december',
    'januar', 'februar', 'm'#$E4'rz', 'mrz', 'mai', 'juni', 'juli', 'okt', 'oktober', 'dez', 'dezember', 'januari', 'februari', 'maart', 'mrt', 'mei', 'augustus',
    'janv', 'janvier', 'f'#$E9'vr', 'f'#$E9'vrier', 'mars', 'avr', 'avril', 'juin', 'juil', 'juillet', 'ao'#$FB't', 'septembre', 'octobre', 'novembre', 'd'#$E9'c', 'd'#$E9'cembre',
    'ene', 'enero', 'febrero', 'marzo', 'abr', 'abril', 'mayo', 'junio', 'julio', 'ago', 'agosto', 'septiembre', 'octubre', 'noviembre', 'dic', 'diciembre',
    'gen', 'gennaio', 'febbraio', 'aprile', 'mag', 'maggio', 'giu', 'giugno', 'lug', 'luglio', 'set');
begin
  Result:= False;
  for var Ch in pText do
    Result:= Result or Ch.IsDigit;
  if not Result then
    Exit;
  var Start:= -1;
  for var I:= 0 to pText.Length do
    if (I < pText.Length) and pText.Chars[I].IsLetter then
    begin
      if Start < 0 then
        Start:= I;
    end
    else if Start >= 0 then
    begin
      if not MatchText(pText.Substring(Start, I - Start), WORDS) then
        Exit(False);
      Start:= -1;
    end;
end;

function SafeForSheet(const pText: string): string;
begin
  var Guard:= (pText <> '') and CharInSet(pText.Chars[0], ['=', '+', '-', '@', #9, #13, #10, APOSTROPHE]) or MatchText(pText.Trim, ['TRUE', 'FALSE']) or
    IsNumberOrDate(pText);
  Result:= if Guard then APOSTROPHE + pText else pText;
end;

function TextOfCell(const pCell: string): string;
begin
  Result:= if pCell.StartsWith(APOSTROPHE) and (SafeForSheet(pCell.Substring(1)) = pCell) then pCell.Substring(1) else pCell;
end;

function Cell(const pText: string; pSeparator: Char): string;
begin
  Result:= pText;
  if (pText.IndexOfAny([pSeparator, '"', #13, #10]) >= 0) or (pText <> pText.Trim) then
    Result:= '"' + pText.Replace('"', '""') + '"';
end;

function NumberCell(pNumber: Integer): string;
begin
  Result:= if pNumber = 0 then '' else pNumber.ToString;
end;

function SheetOf(const pNames: array of string; const pRows: TArray<TArray<string>>; pSeparator: Char): string;
begin
  var Table:= TStringBuilder.Create;
  try
    Table.Append(string.Join(pSeparator, pNames)).Append(#13#10);
    for var Row in pRows do
    begin
      for var I:= 0 to High(Row) do
      begin
        if I > 0 then
          Table.Append(pSeparator);
        Table.Append(Cell(Row[I], pSeparator));
      end;
      Table.Append(#13#10);
    end;
    Result:= Table.ToString;
  finally
    Table.Free;
  end;
end;

function TextsToCsv(const pTexts: TTextList; const pBaseDir: string; pSeparator: Char; pSkipMarked: Boolean; const pMoreNames: TArray<string>;
  const pMoreCells: TMoreCells): string;
begin
  var Rows:= TList<TArray<string>>.Create;
  try
    for var I:= 0 to pTexts.Items.Count - 1 do
    begin
      var Row:= pTexts.Items[I];
      var More: TArray<string>:= nil;
      if pSkipMarked and (Row.NoText <> '') or Assigned(pMoreCells) and not pMoreCells(I, More) then
        Continue;
      var Cells: TArray<string>:= [Row.Key, TEXT_KIND_NAMES[Row.Kind], SafeForSheet(Row.Text), Row.NoText, SafeForSheet(Row.Place),
        ExtractRelativePath(IncludeTrailingPathDelimiter(pBaseDir), Row.FilePath), NumberCell(Row.Line), Row.Prop, NumberCell(Row.ItemNo),
        NumberCell(Row.MaxLength), SafeForSheet(Row.Note), TextHash(Row.Text)];
      Rows.Add(Cells + More);
    end;
    var Names: TArray<string>:= nil;
    for var Name in TEXT_COLUMNS do
      Names:= Names + [Name];
    Result:= SheetOf(Names + pMoreNames, Rows.ToArray, pSeparator);
  finally
    Rows.Free;
  end;
end;

end.
