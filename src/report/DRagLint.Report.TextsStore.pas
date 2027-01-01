unit DRagLint.Report.TextsStore;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): where translations are kept. ITranslationStore is the only door, so another
  place (a table of the repository) needs one more class and no change of the verbs. The store of today is one text file for each language,
  written like a PO file: several lines for each text, sorted by key, without dates and counters, so that a version control system can merge
  it. PO-LIKE: comment signs, escapes and the empty first entry are written from knowledge of the format and were not read by a PO program. }

interface

uses
  System.SysUtils;

type
  /// <summary>The kept translations cannot be read or written. The message names the file, and the line where there is one.</summary>
  ETranslationStore = class(Exception);

  /// <summary>One kept translation.</summary>
  TTranslation = record
    /// <summary>The key of its text, see DRagLint.Report.Texts.</summary>
    Key: string;
    /// <summary>The place for a person; changes when the entry is written.</summary>
    Place: string;
    /// <summary>The source text that was translated. When the program has another one today, the translation is out of date.</summary>
    Source: string;
    /// <summary>The translation; '' = a program or person made an entry without one.</summary>
    Text: string;
    /// <summary>True = marked `fuzzy`: somebody has to look at it.</summary>
    IsUnsure: Boolean;
    /// <summary>Other comment lines, as they stand in the file.</summary>
    Remarks: TArray<string>;
  end;

  /// <summary>Keeps the translations of one program in one language.</summary>
  ITranslationStore = interface
    ['{3D0C8E57-52C5-4B0B-9C5E-2F4C1B7A0318}']
    /// <summary>Where they are, for a message.</summary>
    /// <returns>A full path.</returns>
    function Where: string;
    /// <summary>Is there anything yet?</summary>
    /// <returns>True = Load has something to read.</returns>
    function Exists: Boolean;
    /// <summary>All translations, sorted by key.</summary>
    /// <returns>Empty when nothing is kept yet.</returns>
    /// <exception cref="ETranslationStore">The content is damaged, for example by a merge that was not finished.</exception>
    function Load: TArray<TTranslation>;
    /// <summary>Replaces all translations in one step and keeps what was there for Undo.</summary>
    /// <param name="pAll">Each key once.</param>
    /// <exception cref="ETranslationStore">Somebody else changed them after Load; nothing is written.</exception>
    procedure Save(const pAll: TArray<TTranslation>);
    /// <summary>Can the last Save be taken back?</summary>
    /// <returns>'' = yes; else why not.</returns>
    function UndoProblem: string;
    /// <summary>Takes the last Save back.</summary>
    /// <exception cref="ETranslationStore">UndoProblem is not empty.</exception>
    procedure Undo;
  end;

/// <summary>The store in one PO-like text file.</summary>
/// <param name="pFile">The full path; the file and its folder need not exist.</param>
/// <param name="pLanguage">The language, for the first entry of a new file.</param>
/// <returns>The store. `pFile.undo` beside it holds the content before the last Save.</returns>
function TextFileStore(const pFile, pLanguage: string): ITranslationStore;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Hash,
  System.IOUtils,
  System.StrUtils,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

const
  LF = #10;
  CRLF = #13#10;
  UNDO_EXTENSION = '.undo';
  FUZZY = 'fuzzy';
  FLAG_SIGN = '#,';
  PLACE_SIGN = '#. ';
  HEADER = '# Translations, kept by drag-lint import-texts. PO-like: one entry for each text, sorted by key.' + LF +
    'msgid ""' + LF + 'msgstr ""' + LF + '"Language: %s\n"' + LF + '"Content-Type: text/plain; charset=UTF-8\n"' + LF;

type
  TTextFileStore = class(TInterfacedObject, ITranslationStore)
  strict private
    FFile: string;
    FHeader: string;  { the first entry as it stands in the file, with LF }
    FOldLines: string; { entries a PO program took out of use }
    FHasCrLf: Boolean;
    FHash: string;    { of the file when it was read; '' = there was none }
    FWasRead: Boolean;
    function UndoFile: string;
    function HashNow: string;
    procedure Parse(const pText: string; const pInto: TList<TTranslation>);
    function Written(const pAll: TArray<TTranslation>): string;
  public
    constructor Create(const pFile, pLanguage: string);
    function Where: string;
    function Exists: Boolean;
    function Load: TArray<TTranslation>;
    procedure Save(const pAll: TArray<TTranslation>);
    function UndoProblem: string;
    procedure Undo;
  end;

  { The entry that is being read. }
  TEntryReader = record
    Entry: TTranslation;
    Lines: TArray<string>; { as they stand in the file }
    Field: string;         { msgctxt, msgid or msgstr; the quoted lines behind it belong to it }
    Seen: string;          { the fields so far }
    HasContext: Boolean;
    FirstLine: Integer;
  end;

{ ---------- quoted texts ---------- }

function Quoted(const pText: string): string;
begin
  Result:= '"' + pText.Replace('\', '\\').Replace('"', '\"').Replace(#13, '\r').Replace(#10, '\n').Replace(#9, '\t') + '"';
end;

{ msgid "one"; a text of more lines begins with "" and has one quoted line for each. }
function FieldLines(const pField, pText: string): string;
begin
  var Parts: TArray<string>:= nil;
  var Start:= 0;
  while Start < pText.Length do
  begin
    var Stop:= pText.IndexOf(LF, Start);
    if Stop < 0 then
      Stop:= pText.Length - 1;
    Parts:= Parts + [Quoted(pText.Substring(Start, Stop - Start + 1))];
    Start:= Stop + 1;
  end;
  if Length(Parts) <= 1 then
    Result:= pField + ' ' + Quoted(pText) + LF
  else
    Result:= pField + ' ""' + LF + string.Join(LF, Parts) + LF;
end;

{ False = no quoted text, or an escape that is not known. }
function Unquoted(const pLine: string; out pText: string): Boolean;
begin
  pText:= '';
  Result:= (pLine.Length >= 2) and pLine.StartsWith('"') and pLine.EndsWith('"');
  if not Result then
    Exit;
  var Inner:= pLine.Substring(1, pLine.Length - 2);
  var Text:= TStringBuilder.Create;
  try
    var I:= 0;
    while I < Inner.Length do
    begin
      var Ch:= Inner.Chars[I];
      if Ch = '"' then
        Exit(False);
      if Ch = '\' then
      begin
        Inc(I);
        var Which:= '\"nrt'.IndexOf(Inner.Substring(I, 1));
        if (I >= Inner.Length) or (Which < 0) then
          Exit(False);
        Ch:= string('\"'#10#13#9).Chars[Which];
      end;
      Text.Append(Ch);
      Inc(I);
    end;
    pText:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ ---------- TTextFileStore ---------- }

constructor TTextFileStore.Create(const pFile, pLanguage: string);
begin
  inherited Create;
  FFile:= pFile;
  FHeader:= Format(HEADER, [pLanguage]);
end;

function TTextFileStore.Where: string;
begin
  Result:= FFile;
end;

function TTextFileStore.UndoFile: string;
begin
  Result:= FFile + UNDO_EXTENSION;
end;

function TTextFileStore.Exists: Boolean;
begin
  Result:= TFile.Exists(FFile);
end;

function TTextFileStore.HashNow: string;
begin
  Result:= if Exists then THashSHA2.GetHashStringFromFile(FFile) else '';
end;

procedure TTextFileStore.Parse(const pText: string; const pInto: TList<TTranslation>);
var
  Now: TEntryReader;
  LineNo: Integer;

  procedure Fail(const pWhat: string; pLine: Integer); noreturn;
  begin
    raise ETranslationStore.CreateFmt('%s, line %d: %s', [FFile, pLine, pWhat]);
  end;

  procedure Finish;
  begin
    if Now.Lines = nil then
      Exit;
    var IsHeader:= not Now.HasContext and Now.Seen.Contains('msgid') and (Now.Entry.Source = '');
    if IsHeader then
      FHeader:= string.Join(LF, Now.Lines) + LF
    else if Now.Seen = '' then
      FOldLines:= FOldLines + string.Join(LF, Now.Lines) + LF + LF { comments alone, or old entries }
    else if Now.Seen <> 'msgctxt msgid msgstr ' then
      Fail('the entry needs msgctxt, msgid and msgstr, each once', Now.FirstLine + Length(Now.Lines) - 1)
    else
      pInto.Add(Now.Entry);
    Now:= Default(TEntryReader);
  end;

  procedure AddWords(const pLine: string);
  var
    Words: string;
  begin
    if not Unquoted(pLine.Trim, Words) then
      Fail('no text in quotes', LineNo);
    if Now.Field = 'msgctxt' then
      Now.Entry.Key:= Now.Entry.Key + Words
    else if Now.Field = 'msgid' then
      Now.Entry.Source:= Now.Entry.Source + Words
    else
      Now.Entry.Text:= Now.Entry.Text + Words;
  end;

  procedure AddRemark(const pLine: string);
  begin
    if pLine.StartsWith(PLACE_SIGN) and (Now.Entry.Place = '') then
      Now.Entry.Place:= pLine.Substring(PLACE_SIGN.Length)
    else if pLine.StartsWith(FLAG_SIGN) and pLine.Contains(FUZZY) then
    begin
      Now.Entry.IsUnsure:= True;
      var Others: TArray<string>:= nil;
      for var Flag in pLine.Substring(FLAG_SIGN.Length).Split([',']) do
        if Flag.Trim <> FUZZY then
          Others:= Others + [Flag.Trim];
      if Others <> nil then
        Now.Entry.Remarks:= Now.Entry.Remarks + [FLAG_SIGN + ' ' + string.Join(', ', Others)];
    end
    else
      Now.Entry.Remarks:= Now.Entry.Remarks + [pLine];
  end;

begin
  Now:= Default(TEntryReader);
  var Lines:= pText.Replace(CRLF, LF).Split([LF]);
  for var I:= 0 to High(Lines) do
  begin
    LineNo:= I + 1;
    var Line:= Lines[I];
    if Line.Trim = '' then
    begin
      Finish;
      Continue;
    end;
    if Now.Lines = nil then
      Now.FirstLine:= LineNo;
    { an entry can follow another one without an empty line }
    if (Now.Field = 'msgstr') and (Line.StartsWith('#') or Line.StartsWith('msgctxt') or Line.StartsWith('msgid')) then
    begin
      Finish;
      Now.FirstLine:= LineNo;
    end;
    Now.Lines:= Now.Lines + [Line];
    if Line.StartsWith('"') and (Now.Field <> '') then
      AddWords(Line)
    else if Line.StartsWith('#') then
      AddRemark(Line)
    else
    begin
      var Blank:= Line.IndexOf(' ');
      Now.Field:= if Blank < 0 then '' else Line.Substring(0, Blank);
      if not MatchStr(Now.Field, ['msgctxt', 'msgid', 'msgstr']) then
        Fail('this belongs to no entry. Was a merge not finished?', LineNo);
      Now.Seen:= Now.Seen + Now.Field + ' ';
      Now.HasContext:= Now.HasContext or (Now.Field = 'msgctxt');
      AddWords(Line.Substring(Blank + 1));
    end;
  end;
  Finish;
end;

function TTextFileStore.Load: TArray<TTranslation>;
begin
  FHash:= HashNow;
  FWasRead:= True;
  FOldLines:= '';
  if FHash = '' then
    Exit(nil);
  var Text:= TSourceFile.ReadAllText(FFile, TEncoding.UTF8);
  FHasCrLf:= Text.Contains(CRLF);
  var All:= TList<TTranslation>.Create;
  var Keys:= TDictionary<string, Boolean>.Create;
  try
    Parse(Text, All);
    for var One in All do
      if not Keys.TryAdd(LowerCase(One.Key), True) then
        raise ETranslationStore.CreateFmt('%s: the key %s is there twice. Was a merge not finished?', [FFile, One.Key]);
    Result:= All.ToArray;
  finally
    Keys.Free;
    All.Free;
  end;
end;

function TTextFileStore.Written(const pAll: TArray<TTranslation>): string;
begin
  var Sorted:= Copy(pAll);
  TArray.Sort<TTranslation>(Sorted, TComparer<TTranslation>.Construct(
    function(const pOne, pOther: TTranslation): Integer
    begin
      Result:= CompareStr(LowerCase(pOne.Key), LowerCase(pOther.Key));
    end));
  var Text:= TStringBuilder.Create;
  try
    Text.Append(FHeader);
    for var One in Sorted do
    begin
      Text.Append(LF);
      for var Remark in One.Remarks do
        if not Remark.StartsWith(FLAG_SIGN) then
          Text.Append(Remark).Append(LF);
      if One.Place <> '' then
        Text.Append(PLACE_SIGN).Append(One.Place.Replace(#13, ' ').Replace(#10, ' ')).Append(LF);
      if One.IsUnsure then
        Text.Append(FLAG_SIGN).Append(' ').Append(FUZZY).Append(LF);
      for var Remark in One.Remarks do
        if Remark.StartsWith(FLAG_SIGN) then
          Text.Append(Remark).Append(LF);
      Text.Append(FieldLines('msgctxt', One.Key)).Append(FieldLines('msgid', One.Source)).Append(FieldLines('msgstr', One.Text));
    end;
    if FOldLines <> '' then
      Text.Append(LF).Append(FOldLines.TrimRight([#10])).Append(LF);
    Result:= Text.ToString;
    if FHasCrLf then
      Result:= Result.Replace(LF, CRLF);
  finally
    Text.Free;
  end;
end;

{ The undo file: the hash of the file after the import, then the bytes from before; none = there was no file. }
procedure TTextFileStore.Save(const pAll: TArray<TTranslation>);
begin
  if not FWasRead then
    Load;
  if HashNow <> FHash then
    raise ETranslationStore.CreateFmt('%s was changed by somebody else in the meantime; nothing is written. Run the import again', [FFile]);
  var Before:= if Exists then TSourceFile.ReadAllBytes(FFile) else nil;
  var After:= TEncoding.UTF8.GetBytes(Written(pAll));
  CreateFolderIfMissing(ExtractFileDir(FFile));
  FHash:= THashSHA2.GetHashString(TEncoding.UTF8.GetString(After));
  WriteFileAtomic(UndoFile, TEncoding.ASCII.GetBytes(FHash + LF) + Before);
  WriteFileAtomic(FFile, After);
end;

function TTextFileStore.UndoProblem: string;
begin
  if not TFile.Exists(UndoFile) then
    Exit('there is no import to undo');
  var Kept:= TSourceFile.ReadAllText(UndoFile, TEncoding.UTF8);
  Result:= if Kept.StartsWith(HashNow + LF) and Exists then '' else FFile + ' was changed after the last import; undo would lose that';
end;

procedure TTextFileStore.Undo;
begin
  var Why:= UndoProblem;
  if Why <> '' then
    raise ETranslationStore.Create(Why);
  var Kept:= TSourceFile.ReadAllBytes(UndoFile);
  var Start:= HashNow.Length + Length(LF);
  if Length(Kept) = Start then
    TFile.Delete(FFile)
  else
    WriteFileAtomic(FFile, Copy(Kept, Start));
  TFile.Delete(UndoFile);
  FWasRead:= False;
end;

function TextFileStore(const pFile, pLanguage: string): ITranslationStore;
begin
  Result:= TTextFileStore.Create(pFile, pLanguage);
end;

end.
