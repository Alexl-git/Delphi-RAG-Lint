unit DRagLint.Console.RuleDraft;

/// <summary>A lint rule of the user's own while it is written: its file, and what the engine answers about it.</summary>
/// <remarks>No VCL. The engine judges the rule (`drag-lint rule-check`); nothing here decides whether a query is allowed.</remarks>

interface

const
  /// <summary>The end of the name of a rule file.</summary>
  RULE_FILE_EXT = '.dlrule.json';

type
  /// <summary>What the user has typed.</summary>
  TDLRuleDraft = record
    /// <summary>The id, also the name of the file.</summary>
    Id: string;
    /// <summary>What the rule reports.</summary>
    Title: string;
    /// <summary>hint, info, warning or error.</summary>
    Severity: string;
    /// <summary>The text of a finding with {column} places; '' = the title.</summary>
    MessageText: string;
    /// <summary>The query.</summary>
    Sql: string;
    /// <summary>Whether the rule runs without being asked for.</summary>
    IsOn: Boolean;
    /// <summary>The rule file.</summary>
    /// <returns>JSON; the query as a list of lines, so that a comparison of two versions shows lines.</returns>
    function ToJson: string;
    /// <summary>Whether Id can be a file name; the engine checks the rest.</summary>
    /// <returns>True for a-z, 0-9 and '-' only.</returns>
    function HasPlainId: Boolean;
  end;

  /// <summary>One row the query found.</summary>
  TDLRuleRow = record
    /// <summary>The source file.</summary>
    FileName: string;
    /// <summary>The line, 1 or more.</summary>
    Line: Integer;
    /// <summary>The text of the finding.</summary>
    MessageText: string;
  end;

  /// <summary>The answer of rule-check.</summary>
  TDLRuleAnswer = record
    /// <summary>The rows.</summary>
    Rows: TArray<TDLRuleRow>;
    /// <summary>One line for the user: the count and the time, or why the rule does not work.</summary>
    Summary: string;
    /// <summary>Whether the engine takes the rule.</summary>
    Works: Boolean;
  end;

  /// <summary>A table of the index.</summary>
  TDLSchemaTable = record
    /// <summary>Its name.</summary>
    Name: string;
    /// <summary>Its columns.</summary>
    Columns: TArray<string>;
  end;

  /// <summary>The rules that came with a project.</summary>
  TDLProjectRules = record
    /// <summary>The folder; '' = the project has none.</summary>
    Folder: string;
    /// <summary>Whether all of them may run on this machine.</summary>
    IsAllowed: Boolean;
    /// <summary>The ids with the titles of those that may not run yet.</summary>
    Names: TArray<string>;
  end;

/// <summary>Reads the answer of <c>rule-check --json</c>.</summary>
/// <param name="pExit">The exit code.</param>
/// <param name="pText">The output.</param>
/// <returns>The rows and the summary; an output without JSON is the summary itself.</returns>
function RuleAnswerOf(pExit: Integer; const pText: string): TDLRuleAnswer;

/// <summary>Reads the answer of <c>schema --json</c>.</summary>
/// <param name="pText">The output.</param>
/// <returns>The tables; nil when it is no such answer.</returns>
function SchemaTablesOf(const pText: string): TArray<TDLSchemaTable>;

/// <summary>Reads the answer of <c>rule-allow --dry-run --json</c>.</summary>
/// <param name="pText">The output.</param>
/// <returns>The rules; Folder is '' when the project has none.</returns>
function ProjectRulesOf(const pText: string): TDLProjectRules;

/// <summary>Where the rules of a project lie.</summary>
/// <param name="pDb">The index of the project.</param>
/// <returns><c>_D-RAG\rules</c> beside the index; '' for an index that lies in no _D-RAG folder: the engine finds no rules there.</returns>
function RulesFolderOf(const pDb: string): string;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  DragLint.Plugin.ProcRun,
  DRagLint.Core.JsonFile;

const
  INDEX_FOLDER = '_D-RAG';
  RULES_FOLDER = 'rules';
  EXIT_WORKS = 0;

function TDLRuleDraft.HasPlainId: Boolean;
begin
  Result := Id <> '';
  for var Ch: Char in Id do
    if not CharInSet(Ch, ['a'..'z', '0'..'9', '-']) then
      Exit(False);
end;

function TDLRuleDraft.ToJson: string;
begin
  var Doc: TJSONObject := TJSONObject.Create;
  try
    Doc.AddPair('id', Id);
    Doc.AddPair('title', Title);
    Doc.AddPair('severity', Severity);
    if MessageText <> '' then
      Doc.AddPair('message', MessageText);
    Doc.AddPair('enabled', TJSONBool.Create(IsOn));
    var Lines: TJSONArray := TJSONArray.Create;
    Doc.AddPair('sql', Lines);
    for var Line: string in Sql.Replace(#13#10, #10).TrimRight.Split([#10]) do
      Lines.Add(Line);
    Result := JsonDocText(Doc) + sLineBreak;
  finally
    Doc.Free;
  end;
end;

{ The JSON object of an engine answer, or nil; the caller frees it. }
function AnswerDoc(const pText: string): TJSONObject;
begin
  Result := nil;
  var Start: Integer := JsonDocStart(pText);
  if Start = 0 then
    Exit;
  var Value: TJSONValue := TJSONObject.ParseJSONValue(Copy(pText, Start, MaxInt).Trim);
  if Value is TJSONObject then
    Result := TJSONObject(Value)
  else
    Value.Free;
end;

{ The objects of a list; nil when there is none. }
function ObjectsOf(pDoc: TJSONObject; const pKey: string): TArray<TJSONObject>;
begin
  Result := nil;
  var List: TJSONArray;
  if pDoc.TryGetValue<TJSONArray>(pKey, List) then
    for var Item: TJSONValue in List do
      if Item is TJSONObject then
        Result := Result + [TJSONObject(Item)];
end;

function RuleAnswerOf(pExit: Integer; const pText: string): TDLRuleAnswer;
begin
  Result := Default(TDLRuleAnswer);
  Result.Works := pExit = EXIT_WORKS;
  var Doc: TJSONObject := AnswerDoc(pText);
  try
    if Doc = nil then
    begin
      Result.Works := False;
      Result.Summary := if pText.Trim <> '' then pText.Trim else Format('the engine gave no answer (exit code %d)', [pExit]);
      Exit;
    end;
    for var Item: TJSONObject in ObjectsOf(Doc, 'rows') do
    begin
      var Row: TDLRuleRow;
      Row.FileName := Item.GetValue<string>('file', '');
      Row.Line := Item.GetValue<Integer>('line', 0);
      Row.MessageText := Item.GetValue<string>('message', '');
      Result.Rows := Result.Rows + [Row];
    end;
    var Reason: string := Doc.GetValue<string>('reason', '');
    Result.Summary := if Result.Works
      then Format('%d row(s) in %d ms', [Length(Result.Rows), Doc.GetValue<Integer>('elapsed_ms', 0)]) + (if Reason = '' then '' else '; ' + Reason)
      else Reason;
  finally
    Doc.Free;
  end;
end;

function SchemaTablesOf(const pText: string): TArray<TDLSchemaTable>;
begin
  Result := nil;
  var Doc: TJSONObject := AnswerDoc(pText);
  try
    if Doc = nil then
      Exit;
    for var Item: TJSONObject in ObjectsOf(Doc, 'tables') do
    begin
      var Table: TDLSchemaTable := Default(TDLSchemaTable);
      Table.Name := Item.GetValue<string>('name', '');
      for var Column: TJSONObject in ObjectsOf(Item, 'columns') do
        Table.Columns := Table.Columns + [Column.GetValue<string>('name', '')];
      Result := Result + [Table];
    end;
  finally
    Doc.Free;
  end;
end;

function ProjectRulesOf(const pText: string): TDLProjectRules;
begin
  Result := Default(TDLProjectRules);
  var Doc: TJSONObject := AnswerDoc(pText);
  try
    if Doc = nil then
      Exit;
    Result.Folder := Doc.GetValue<string>('folder', '');
    Result.IsAllowed := Doc.GetValue<Boolean>('allowed', False);
    for var Item: TJSONObject in ObjectsOf(Doc, 'rules') do
      if not Item.GetValue<Boolean>('allowed', Result.IsAllowed) then
        Result.Names := Result.Names + [Format('%s (%s)', [Item.GetValue<string>('id', ''), Item.GetValue<string>('title', '')])];
  finally
    Doc.Free;
  end;
end;

function RulesFolderOf(const pDb: string): string;
begin
  Result := '';
  if pDb.Trim = '' then
    Exit;
  var Folder: string := TPath.GetDirectoryName(TPath.GetFullPath(pDb.Trim));
  if SameText(TPath.GetFileName(Folder), INDEX_FOLDER) then
    Result := TPath.Combine(Folder, RULES_FOLDER);
end;

end.