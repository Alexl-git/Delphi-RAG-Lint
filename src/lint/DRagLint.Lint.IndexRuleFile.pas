unit DRagLint.Lint.IndexRuleFile;

/// <summary>Reads a rule of your own: one *.dlrule.json file with one SELECT on the index.</summary>
/// <remarks>The file can come with a project somebody else wrote, so nothing in it is trusted. Its size and nesting are
/// limited before it is parsed, every key is checked, sql_file is a plain file name in the same folder, and a file that breaks
/// a rule of the format gives a TIndexRule whose Problem says why. Nothing here runs the SQL: see DRagLint.Lint.IndexRuleRun.</remarks>

interface

const
  /// <summary>The end of the file name of a rule on the index.</summary>
  INDEX_RULE_EXT = '.dlrule.json';
  /// <summary>rules --json: the source of such a rule.</summary>
  INDEX_RULE_SOURCE = 'index-query';

type
  /// <summary>One rule file, checked.</summary>
  TIndexRule = record
    /// <summary>The file it was read from, full path.</summary>
    FileName: string;
    /// <summary>Lower-case letters, digits and '-'. When the file does not give a usable id: the file name, for messages only.</summary>
    Id: string;
    /// <summary>What the rule reports, one line.</summary>
    Title: string;
    /// <summary>hint, info, warning or error.</summary>
    Severity: string;
    /// <summary>The group in `drag-lint rules`; 'own' when the file names none.</summary>
    Category: string;
    /// <summary>The message of a finding; {column} stands for a column of the row. '' = Title.</summary>
    MessageText: string;
    /// <summary>The SELECT.</summary>
    Sql: string;
    /// <summary>Whether the rule runs without being asked for. True when the file does not say.</summary>
    Enabled: Boolean;
    /// <summary>The time limit of the query in milliseconds.</summary>
    TimeoutMs: Integer;
    /// <summary>The number of rows that are reported.</summary>
    MaxRows: Integer;
    /// <summary>The tables the index must have, else the rule is not run.</summary>
    NeedsTables: TArray<string>;
    /// <summary>The lowest index schema the rule works with; 0 = any.</summary>
    NeedsSchema: Integer;
    /// <summary>Why the file is no usable rule; '' = it is one.</summary>
    Problem: string;
    /// <summary>Hash of the text that was read, the query of a sql_file included; '' = the file could not be read.</summary>
    Digest: string;
  end;

  /// <summary>Reads and checks rule files.</summary>
  TIndexRuleFile = class
  public
    const
      /// <summary>Limits of one rule, whatever the file asks for.</summary>
      MAX_TIMEOUT_MS = 10000;
      /// <summary>Time limit of a file that names none.</summary>
      DEFAULT_TIMEOUT_MS = 5000;
      /// <summary>Highest max_rows.</summary>
      MAX_ROWS = 10000;
      /// <summary>max_rows of a file that names none.</summary>
      DEFAULT_ROWS = 1000;
      /// <summary>Rule files read from one folder; the rest is named, not read.</summary>
      MAX_FILES = 200;
    /// <summary>Reads one rule file.</summary>
    /// <param name="pFileName">The *.dlrule.json file.</param>
    /// <returns>The rule; Problem tells what is wrong with the file. Never raises for the content of the file.</returns>
    class function Read(const pFileName: string): TIndexRule; static;
    /// <summary>Reads the rule files of one folder, not of its subfolders, in the order of their names.</summary>
    /// <param name="pFolder">The folder; '' or one that does not exist gives none.</param>
    /// <returns>At most MAX_FILES rules, and one row with a Problem when the folder holds more.</returns>
    class function ReadFolder(const pFolder: string): TArray<TIndexRule>; static;
    /// <summary>Makes text of a rule file or of the index safe to print.</summary>
    /// <param name="pText">Any text.</param>
    /// <returns>One line without control and direction characters, cut at 500 characters ('...').</returns>
    class function CleanText(const pText: string): string; static;
    /// <summary>What to say about a rule whose query is an older one of a sample that comes with drag-lint.</summary>
    /// <param name="pRule">The rule.</param>
    /// <returns>A sentence that names the version and the file to take; '' when the query is the present one, was changed by the user, or is no
    /// sample. Only the query decides, not "enabled" or the texts, and white space in it does not count.</returns>
    class function OldCopyNote(const pRule: TIndexRule): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  DRagLint.Core.Encoding;

const
  MAX_FILE_BYTES = 65536;
  MAX_NESTING    = 8;    { the JSON parser is recursive: a file of '[' alone would end the program }
  MAX_TEXT       = 500;  { characters of one text that is printed }
  MAX_ID         = 64;
  MIN_TIMEOUT_MS = 10;
  MAX_NEEDS      = 50;
  FIRST_PRINTABLE = #32;
  SEVERITIES: array[0..3] of string = ('hint', 'info', 'warning', 'error');
  KEYS: array[0..12] of string = ('id', 'title', 'severity', 'category', 'message', 'sql', 'sql_file', 'enabled', 'timeout_ms', 'max_rows',
    'needs', 'description', 'example');
  NEEDS_KEYS: array[0..1] of string = ('tables', 'schema');

type
  { A query of a sample that a later version has replaced. }
  TFormerQuery = record
    Id: string;
    Since: string;  { the version with the new query }
    Digest: string; { SHA-256 of the old one, white space as one blank }
  end;

const
  { Who changes the query of rules\*.dlrule.json adds the digest of the one before: the area v320rules checks it. }
  FORMER_QUERIES: array[0..0] of TFormerQuery = (
    (Id: 'own-class-member-count'; Since: '2.18'; Digest: 'dffbd13da05fdd9a4eca1079e681cf39ea78fecee3a3af802474bd892f016e15'));

type
  { What is wrong with a rule file; the text is the message of the user. }
  EIndexRuleFile = class(Exception);

class function TIndexRuleFile.CleanText(const pText: string): string;
begin
  var Clean: TStringBuilder:= TStringBuilder.Create;
  try
    for var Ch: Char in pText do
    begin
      if Clean.Length >= MAX_TEXT then
      begin
        Clean.Append('...');
        Break;
      end;
      case Ord(Ch) of
        0..31, 127..159, $2028, $2029: Clean.Append(' ');  // dl:ok case-magic-numbers@14b8 -- the control characters and line separators of Unicode; the comment and the code points say more than names
        $200B..$200F, $202A..$202E, $2066..$2069, $FEFF: ; { they change how the rest of the line is shown }  // dl:ok case-magic-numbers@2f62 -- the invisible and direction-changing code points of Unicode
      else
        Clean.Append(Ch);
      end;
    end;
    Result:= Clean.ToString.Trim;
  finally
    Clean.Free;
  end;
end;

{ How deep the brackets of a JSON text nest, those in strings left out. }
function NestingOf(const pText: string): Integer;
begin
  Result:= 0;
  var Depth: Integer:= 0;
  var InText: Boolean:= False;
  var I: Integer:= 1;
  while I <= Length(pText) do
  begin
    var Ch: Char:= pText[I];
    if InText and (Ch = '\') then Inc(I)
    else if Ch = '"' then InText:= not InText
    else if not InText then
      case Ch of
        '[', '{':
          begin
            Inc(Depth);
            Result:= Max(Result, Depth);
          end;
        ']', '}': Dec(Depth);
      end;
    Inc(I);
  end;
end;

function IsPlainId(const pText: string): Boolean;
begin
  Result:= (pText <> '') and (Length(pText) <= MAX_ID) and CharInSet(pText[1], ['a'..'z']);
  for var Ch: Char in pText do
    if not CharInSet(Ch, ['a'..'z', '0'..'9', '-']) then Exit(False);
end;

function ReadLimited(const pFileName, pWhat: string): string;
begin
  {$WARN SYMBOL_PLATFORM OFF} { the engine is Windows-only }
  if TFileAttribute.faReparsePoint in TFile.GetAttributes(pFileName, {FollowLink=}False) then
    raise EIndexRuleFile.CreateFmt('%s is a link to another file', [pWhat]);
  {$WARN SYMBOL_PLATFORM ON}
  if TFile.GetSize(pFileName) > MAX_FILE_BYTES then
    raise EIndexRuleFile.CreateFmt('%s is larger than %d bytes', [pWhat, MAX_FILE_BYTES]);
  Result:= TSourceFile.ReadUserText(pFileName);
end;

function TextOf(pRoot: TJSONObject; const pKey: string; pNeeded: Boolean): string;
begin
  Result:= '';
  var Item: TJSONValue:= pRoot.GetValue(pKey);
  if Item = nil then
  begin
    if pNeeded then raise EIndexRuleFile.CreateFmt('"%s" is missing', [pKey]);
    Exit;
  end;
  if (Item.ClassType <> TJSONString) then raise EIndexRuleFile.CreateFmt('"%s" must be a text', [pKey]);
  Result:= Item.Value;
  if pNeeded and (Result.Trim = '') then raise EIndexRuleFile.CreateFmt('"%s" is empty', [pKey]);
end;

function NumberOf(pRoot: TJSONObject; const pKey: string; pDefault, pLow, pHigh: Integer): Integer;
begin
  var Item: TJSONValue:= pRoot.GetValue(pKey);
  if Item = nil then Exit(pDefault);
  if (Item is not TJSONNumber) or not TryStrToInt(Item.Value, Result) or (Result < pLow) or (Result > pHigh) then
    raise EIndexRuleFile.CreateFmt('"%s" must be a whole number from %d to %d', [pKey, pLow, pHigh]);
end;

{ A text, or a list of texts: the lines of one statement. }
function StatementOf(pItem: TJSONValue): string;
begin
  if pItem.ClassType = TJSONString then Exit(pItem.Value);
  if pItem is not TJSONArray then raise EIndexRuleFile.Create('"sql" must be a text or a list of lines');
  var Lines: TArray<string>:= [];
  for var Line: TJSONValue in TJSONArray(pItem) do
  begin
    if Line.ClassType <> TJSONString then raise EIndexRuleFile.Create('"sql" must be a text or a list of lines');
    Lines:= Lines + [Line.Value];
  end;
  Result:= string.Join(#10, Lines);
end;

{ sql_file: a name in the folder of the rule and nothing else. A path would let a rule of a foreign project read any file of
  this machine, and ':' would name a stream or a drive. A device name (CON.sql) is no file there, so it is not found. }
function StatementFile(const pRuleFile, pName: string): string;
begin
  if (pName <> TPath.GetFileName(pName)) or (pName.IndexOfAny(['\', '/', ':', '*', '?', '"', '<', '>', '|', #0]) >= 0)
    or not SameText(TPath.GetExtension(pName), '.sql') then
    raise EIndexRuleFile.Create('"sql_file" must be the name of a .sql file in the folder of the rule, without a path');
  for var Found: string in TDirectory.GetFiles(TPath.GetDirectoryName(pRuleFile), '*.sql') do
    if SameText(TPath.GetFileName(Found), pName) then Exit(ReadLimited(Found, '"sql_file"'));
  raise EIndexRuleFile.CreateFmt('"sql_file": %s is not in the folder of the rule', [TIndexRuleFile.CleanText(pName)]);
end;

procedure CheckKeys(pRoot: TJSONObject; const pKnown: array of string; const pWhere: string);
begin
  var Seen: TStringList:= TStringList.Create;
  try
    for var Pair: TJSONPair in pRoot do
    begin
      var Key: string:= Pair.JsonString.Value;
      if not MatchStr(Key, pKnown) then
        raise EIndexRuleFile.CreateFmt('unknown key "%s"%s', [TIndexRuleFile.CleanText(Key), pWhere]);
      if Seen.IndexOf(Key) >= 0 then raise EIndexRuleFile.CreateFmt('the key "%s" is there twice', [Key]);
      Seen.Add(Key);
    end;
  finally
    Seen.Free;
  end;
end;

procedure ReadNeeds(pRoot: TJSONObject; var pRule: TIndexRule);
begin
  var Item: TJSONValue:= pRoot.GetValue('needs');
  if Item = nil then Exit;
  if Item is not TJSONObject then raise EIndexRuleFile.Create('"needs" must be an object with "tables" and / or "schema"');
  var Needs: TJSONObject:= TJSONObject(Item);
  CheckKeys(Needs, NEEDS_KEYS, ' in "needs"');
  pRule.NeedsSchema:= NumberOf(Needs, 'schema', 0, 0, MaxInt);
  var Tables: TJSONValue:= Needs.GetValue('tables');
  if Tables = nil then Exit;
  if (Tables is not TJSONArray) or (TJSONArray(Tables).Count > MAX_NEEDS) then
    raise EIndexRuleFile.CreateFmt('"tables" in "needs" must be a list of at most %d names', [MAX_NEEDS]);
  for var Table: TJSONValue in TJSONArray(Tables) do
  begin
    if Table.ClassType <> TJSONString then raise EIndexRuleFile.Create('"tables" in "needs" must be a list of names');
    pRule.NeedsTables:= pRule.NeedsTables + [TIndexRuleFile.CleanText(Table.Value)];
  end;
end;

procedure ReadStatement(pRoot: TJSONObject; var pRule: TIndexRule);
begin
  var Inline_: TJSONValue:= pRoot.GetValue('sql');
  var FromFile: string:= TextOf(pRoot, 'sql_file', {pNeeded=}False);
  if (Inline_ <> nil) = (FromFile <> '') then raise EIndexRuleFile.Create('give the query in "sql" or in "sql_file", one of the two');
  pRule.Sql:= if Inline_ <> nil then StatementOf(Inline_) else StatementFile(pRule.FileName, FromFile);
  if pRule.Sql.Trim = '' then raise EIndexRuleFile.Create('the query is empty');
  for var Ch: Char in pRule.Sql do
    if (Ch < FIRST_PRINTABLE) and not CharInSet(Ch, [#9, #10, #13]) then
      raise EIndexRuleFile.Create('the query holds a control character');
end;

procedure ReadRoot(pRoot: TJSONObject; var pRule: TIndexRule);
begin
  { first what decides whether a broken rule is worth a word: its name, and whether it is on }
  var Id: string:= TextOf(pRoot, 'id', {pNeeded=}True);
  if not IsPlainId(Id) then
    raise EIndexRuleFile.CreateFmt('"id" must start with a letter and hold only a-z, 0-9 and "-", at most %d characters', [MAX_ID]);
  pRule.Id:= Id;
  var OnOff: TJSONValue:= pRoot.GetValue('enabled');
  if (OnOff <> nil) and (OnOff is not TJSONBool) then raise EIndexRuleFile.Create('"enabled" must be true or false');
  if OnOff <> nil then pRule.Enabled:= TJSONBool(OnOff).AsBoolean;

  CheckKeys(pRoot, KEYS, '');
  pRule.Title:= TIndexRuleFile.CleanText(TextOf(pRoot, 'title', {pNeeded=}True));
  pRule.Severity:= TextOf(pRoot, 'severity', {pNeeded=}True);
  if not MatchStr(pRule.Severity, SEVERITIES) then raise EIndexRuleFile.Create('"severity" must be hint, info, warning or error');
  if pRoot.GetValue('category') <> nil then
  begin
    pRule.Category:= TextOf(pRoot, 'category', {pNeeded=}True);
    if not IsPlainId(pRule.Category) then raise EIndexRuleFile.Create('"category" must hold only a-z, 0-9 and "-"');
  end;
  pRule.MessageText:= TextOf(pRoot, 'message', {pNeeded=}False);
  pRule.TimeoutMs:= NumberOf(pRoot, 'timeout_ms', TIndexRuleFile.DEFAULT_TIMEOUT_MS, MIN_TIMEOUT_MS, TIndexRuleFile.MAX_TIMEOUT_MS);
  pRule.MaxRows:= NumberOf(pRoot, 'max_rows', TIndexRuleFile.DEFAULT_ROWS, 1, TIndexRuleFile.MAX_ROWS);
  ReadNeeds(pRoot, pRule);
  ReadStatement(pRoot, pRule);
end;

class function TIndexRuleFile.OldCopyNote(const pRule: TIndexRule): string;
begin
  Result:= '';
  for var Former: TFormerQuery in FORMER_QUERIES do
    if SameText(Former.Id, pRule.Id) and SameText(Former.Digest, THashSHA2.GetHashString(string.Join(' ', pRule.Sql.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty)))) then
    begin
      var Present: string:= TPath.Combine(TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'rules'), Former.Id + INDEX_RULE_EXT);
      Exit(Format('rule %s: %s is an unchanged copy of a sample of drag-lint before %s, which has a better query since. Copy %s over it, set "enabled" again and allow it (rule-allow).',
        [pRule.Id, pRule.FileName, Former.Since, Present]));
    end;
end;

class function TIndexRuleFile.Read(const pFileName: string): TIndexRule;
begin
  Result:= Default(TIndexRule);
  Result.FileName:= TPath.GetFullPath(pFileName);
  Result.Id:= CleanText(TPath.GetFileName(pFileName));
  Result.Category:= 'own';
  Result.Severity:= 'warning';
  Result.Enabled:= True;
  Result.TimeoutMs:= DEFAULT_TIMEOUT_MS;
  Result.MaxRows:= DEFAULT_ROWS;
  try
    var Text: string:= ReadLimited(Result.FileName, 'the file');
    Result.Digest:= THashSHA2.GetHashString(Text);
    if NestingOf(Text) > MAX_NESTING then raise EIndexRuleFile.CreateFmt('the brackets nest deeper than %d levels', [MAX_NESTING]);
    var Root: TJSONValue:= TJSONObject.ParseJSONValue(Text);
    try
      if Root is not TJSONObject then raise EIndexRuleFile.Create('the file is no JSON object');
      ReadRoot(TJSONObject(Root), Result);
      Result.Digest:= THashSHA2.GetHashString(Text + #0 + Result.Sql); { the query of a sql_file can change alone }
    finally
      Root.Free;
    end;
  except
    on E: EIndexRuleFile do Result.Problem:= E.Message;
    on E: EInOutError do Result.Problem:= 'the file cannot be read: ' + CleanText(E.Message);
    on E: EStreamError do Result.Problem:= 'the file cannot be read: ' + CleanText(E.Message);
    on E: EEncodingError do Result.Problem:= 'the file is not UTF-8';
    on E: EJSONException do Result.Problem:= 'the file is no JSON: ' + CleanText(E.Message);
  end;
end;

class function TIndexRuleFile.ReadFolder(const pFolder: string): TArray<TIndexRule>;
begin
  Result:= nil;
  if (pFolder = '') or not TDirectory.Exists(pFolder) then Exit;
  var Files: TArray<string>:= TDirectory.GetFiles(pFolder, '*' + INDEX_RULE_EXT);
  TArray.Sort<string>(Files);
  for var I: Integer:= 0 to High(Files) do
  begin
    if I = MAX_FILES then
    begin
      var Rest: TIndexRule:= Default(TIndexRule);
      Rest.FileName:= Files[I];
      Rest.Id:= CleanText(TPath.GetFileName(Files[I]));
      Rest.Enabled:= True;
      Rest.Problem:= Format('%s holds %d rule files; only the first %d are read', [pFolder, Length(Files), MAX_FILES]);
      Exit(Result + [Rest]);
    end;
    Result:= Result + [Read(Files[I])];
  end;
end;

end.