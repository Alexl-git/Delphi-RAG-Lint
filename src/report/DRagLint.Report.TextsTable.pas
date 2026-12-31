unit DRagLint.Report.TextsTable;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): reads the table of `export-texts` back after a translator had it. Every
  spreadsheet saves a little differently, so the reader takes what is safe (UTF-8, UTF-16, three separators, any order of columns) and refuses
  a file whose letters or columns are lost. Rules: docs\wiki\import-texts.md. }

interface

uses
  System.SysUtils;

type
  /// <summary>The table cannot be used as a whole. The message says what to do.</summary>
  ETextTable = class(Exception);

  /// <summary>One row of the table.</summary>
  TTableRow = record
    /// <summary>The row as a spreadsheet counts: the line of the column names is 1.</summary>
    RowNo: Integer;
    /// <summary>The key of the text.</summary>
    Key: string;
    /// <summary>The source text as the table has it. A spreadsheet can have changed it: compare its hash before you trust it.</summary>
    Text: string;
    /// <summary>The hash of the source text the translator saw.</summary>
    TextHash: string;
    /// <summary>The translation; '' = none.</summary>
    Translation: string;
    /// <summary>The state `export-texts --language` wrote, or what the translator made of it; '' = none.</summary>
    State: string;
  end;

  /// <summary>A table that was read.</summary>
  TTextTable = record
    /// <summary>The rows, without the column names and without empty rows.</summary>
    Rows: TArray<TTableRow>;
    /// <summary>False = the file does not say how its letters are stored, so a `?` can be a lost letter.</summary>
    HasMark: Boolean;
  end;

/// <summary>Splits a table into its cells (RFC 4180: quotes, doubled quotes, line ends inside of quotes).</summary>
/// <param name="pText">The decoded file.</param>
/// <param name="pSeparator">Between the cells.</param>
/// <returns>The rows; blanks at the ends of a cell stay.</returns>
/// <exception cref="ETextTable">A quote is not closed; the message names the row it is in.</exception>
/// <remarks>Pure.</remarks>
function SplitTable(const pText: string; pSeparator: Char): TArray<TArray<string>>;

/// <summary>Reads a table with a column of translations.</summary>
/// <param name="pBytes">The file.</param>
/// <param name="pLanguage">The language: `de` asks for the column `translation_de`.</param>
/// <returns>The rows. Apostrophes that protect a cell are taken away.</returns>
/// <exception cref="ETextTable">A workbook instead of a text file, letters stored in a Windows code page, or a needed column is missing.</exception>
/// <remarks>Pure.</remarks>
function ReadTextTable(const pBytes: TBytes; const pLanguage: string): TTextTable;

implementation

uses
  Winapi.Windows,
  System.Generics.Collections,
  System.StrUtils,
  DRagLint.Report.Texts;

const
  SAVE_HINT = 'save it in Excel as "CSV UTF-8 (Comma delimited)"';
  COLUMN_PREFIX = 'translation_';
  STATE_PREFIX = 'state_';
  SEPARATORS: array[0..2] of Char = (',', ';', #9);

function SplitTable(const pText: string; pSeparator: Char): TArray<TArray<string>>;
begin
  var Rows:= TList<TArray<string>>.Create;
  var Cell:= TStringBuilder.Create;
  try
    var Cells: TArray<string>:= nil;
    var IsQuoted:= False;
    var I:= 0;
    while I < pText.Length do
    begin
      var Ch:= pText.Chars[I];
      if IsQuoted then
      begin
        if Ch <> '"' then
          Cell.Append(Ch)
        else if pText.Substring(I + 1, 1) = '"' then
        begin
          Cell.Append(Ch);
          Inc(I);
        end
        else
          IsQuoted:= False;
      end
      else if (Ch = '"') and (Cell.Length = 0) then
        IsQuoted:= True
      else if Ch = pSeparator then
      begin
        Cells:= Cells + [Cell.ToString];
        Cell.Clear;
      end
      else if CharInSet(Ch, [#13, #10]) then
      begin
        if (Ch = #13) and (pText.Substring(I + 1, 1) = #10) then
          Inc(I);
        Rows.Add(Cells + [Cell.ToString]);
        Cells:= nil;
        Cell.Clear;
      end
      else
        Cell.Append(Ch);
      Inc(I);
    end;
    if IsQuoted then
      raise ETextTable.CreateFmt('row %d: a quote is not closed', [Rows.Count + 1]);
    if (Cells <> nil) or (Cell.Length > 0) then
      Rows.Add(Cells + [Cell.ToString]);
    Result:= Rows.ToArray;
  finally
    Cell.Free;
    Rows.Free;
  end;
end;

{ The text of the file; a code page of Windows is refused, because the letters it does not have are lost already. }
function DecodeTable(const pBytes: TBytes; out pHasMark: Boolean): string;
const
  ZIP_MARK: array[0..1] of Byte = ($50, $4B); { an .xlsx is a zip file: PK }
begin
  if (Length(pBytes) > 1) and (pBytes[0] = ZIP_MARK[0]) and (pBytes[1] = ZIP_MARK[1]) then
    raise ETextTable.Create('this is a workbook, not a text file: ' + SAVE_HINT);
  var Encoding: TEncoding:= nil;
  var Mark:= TEncoding.GetBufferEncoding(pBytes, Encoding, TEncoding.UTF8);
  pHasMark:= Mark > 0;
  var Strict:= TMBCSEncoding.Create(CP_UTF8, MB_ERR_INVALID_CHARS, 0);
  try
    try
      Result:= if Encoding = TEncoding.UTF8 then Strict.GetString(pBytes, Mark, Length(pBytes) - Mark) else Encoding.GetString(pBytes, Mark, Length(pBytes) - Mark);
    except
      on EEncodingError do
        raise ETextTable.Create('the letters are stored in a code page of Windows, some can be lost: ' + SAVE_HINT);
    end;
  finally
    Strict.Free;
  end;
  if Result.Trim = '' then
    raise ETextTable.Create('the file is empty');
end;

{ The index of a column; -1 = not there. }
function ColumnOf(const pNames: TArray<string>; const pName: string): Integer;
begin
  Result:= -1;
  for var I:= 0 to High(pNames) do
    if SameText(pNames[I].Trim, pName) then
    begin
      if Result >= 0 then
        raise ETextTable.CreateFmt('the column %s is there twice', [pName]);
      Result:= I;
    end;
end;

function NeededColumn(const pNames: TArray<string>; const pName: string): Integer;
begin
  Result:= ColumnOf(pNames, pName);
  if Result >= 0 then
    Exit;
  var Others: TArray<string>:= nil;
  for var Name in pNames do
    if StartsText(COLUMN_PREFIX, Name) then
      Others:= Others + [Name];
  raise ETextTable.CreateFmt('there is no column %s%s', [pName,
    if StartsText(COLUMN_PREFIX, pName) and (Others <> nil) then ', but ' + string.Join(', ', Others) + ': check --language' else '']);
end;

function ReadTextTable(const pBytes: TBytes; const pLanguage: string): TTextTable;
begin
  Result:= Default(TTextTable);
  var Text:= DecodeTable(pBytes, Result.HasMark);
  var Lines: TArray<TArray<string>>:= nil;
  var KeyColumn:= -1;
  for var Separator in SEPARATORS do
  begin
    { the first line has no quotes and no line ends, so it says which separator the file has }
    var FirstLine:= SplitTable(Text.Substring(0, (Text + #10).IndexOfAny([#13, #10])), Separator);
    if FirstLine <> nil then
      KeyColumn:= ColumnOf(FirstLine[0], TEXT_COLUMNS[0]);
    if KeyColumn >= 0 then
    begin
      Lines:= SplitTable(Text, Separator);
      Break;
    end;
  end;
  if KeyColumn < 0 then
    raise ETextTable.Create('the first line has no column "key": this is no table of export-texts');
  var HashColumn:= NeededColumn(Lines[0], TEXT_COLUMNS[High(TEXT_COLUMNS)]);
  var TranslationColumn:= NeededColumn(Lines[0], COLUMN_PREFIX + pLanguage);
  var TextColumn:= ColumnOf(Lines[0], 'text');
  var StateColumn:= ColumnOf(Lines[0], STATE_PREFIX + pLanguage);
  var Rows:= TList<TTableRow>.Create;
  try
    for var I:= 1 to High(Lines) do
    begin
      var Cells:= Lines[I];
      if string.Join('', Cells).Trim = '' then
        Continue;
      SetLength(Cells, Length(Lines[0])); { a spreadsheet can leave out empty cells at the end }
      var Row:= Default(TTableRow);
      Row.RowNo:= I + 1;
      Row.Key:= Cells[KeyColumn];
      Row.TextHash:= Cells[HashColumn].Trim;
      Row.Translation:= TextOfCell(Cells[TranslationColumn]);
      if TextColumn >= 0 then
        Row.Text:= TextOfCell(Cells[TextColumn]);
      if StateColumn >= 0 then
        Row.State:= Cells[StateColumn].Trim;
      Rows.Add(Row);
    end;
    Result.Rows:= Rows.ToArray;
  finally
    Rows.Free;
  end;
end;

end.
