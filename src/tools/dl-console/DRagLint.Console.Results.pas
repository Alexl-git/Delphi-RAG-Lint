unit DRagLint.Console.Results;

/// <summary>Turns the --json answer of a curated verb into rows for the DL Console list view (slice S4-C).</summary>
/// <remarks>No VCL: plain functions, so the DLTester area v210r21 can test them. The engine may print notices before the
/// array ("repository: not configured"); the array is the text from the first line that starts with '[' to the last ']'.
/// Columns are chosen by the keys of the first object, in a fixed order, then File and Line. Main thread or any thread.</remarks>

interface

type
  /// <summary>One row of the list.</summary>
  TDLResultRow = record
    /// <summary>The cells, one per column of the set.</summary>
    Cells: TArray<string>;
    /// <summary>The file of the finding; '' when the object has none.</summary>
    FileName: string;
    /// <summary>The 1-based line; 0 when the object has none.</summary>
    Line: Integer;
  end;

  /// <summary>The rows of one answer and the column titles.</summary>
  TDLResultSet = record
    /// <summary>Column titles; the last two are 'File' and 'Line'.</summary>
    Columns: TArray<string>;
    /// <summary>One entry per element of the JSON array.</summary>
    Rows: TArray<TDLResultRow>;
  end;

/// <summary>Whether a command line is one whose --json answer the console shows as a list.</summary>
/// <param name="pArgs">The arguments after 'drag-lint', as the command box holds them.</param>
/// <returns>True for query (also find-callers), lint, lint-all, usages, impact and communities with a --json token.</returns>
function IsListVerb(const pArgs: string): Boolean;

/// <summary>Reads the JSON array of objects out of an engine answer.</summary>
/// <param name="pText">The whole answer, notices included.</param>
/// <param name="pSet">The columns and rows; empty when False is returned.</param>
/// <returns>True when an array of objects was found (it may hold no rows).</returns>
function ParseResultRows(const pText: string; out pSet: TDLResultSet): Boolean;

/// <summary>The JSON array of an engine answer.</summary>
/// <param name="pText">The whole answer, notices included.</param>
/// <returns>The text from the first line that starts with '[' to the last ']'; '' when there is none.</returns>
function JsonArrayIn(const pText: string): string;

/// <summary>The page a graph --interactive, font-report --html, component-report --html, font-replace --html, code-list --html or metrics --html run writes, so the console can open it.</summary>
/// <param name="pArgs">The arguments after 'drag-lint', as the command box holds them.</param>
/// <returns>The --output file of a graph command that has --interactive, or of a font-report, component-report, font-replace, code-list or metrics command that has --html; '' for any other
/// command or when no file is named.</returns>
/// <remarks>A path with spaces must be in double quotes, as the command box needs it anyway.</remarks>
function GraphPageOf(const pArgs: string): string;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  System.StrUtils,
  System.SysUtils;

const
  LIST_VERBS: array[0..5] of string = ('query', 'lint', 'lint-all', 'usages', 'impact', 'communities');
  CELL_KEYS: array[0..18] of string = ('unit', 'verdict', 'section', 'rule', 'severity', 'caller_qname', 'target_qname', 'kind', 'id', 'size', 'cohesion', 'qualified_name', 'qname', 'name', 'name_text', 'label', 'message', 'resolution', 'place');
  KEY_COMMUNITIES = 'communities';
  KEY_DECLARATIONS = 'declarations';
  { the lists of a usages answer and the word a row shows for each }
  USAGE_LISTS: array[0..10, 0..1] of string = ((KEY_DECLARATIONS, 'declaration'), ('reads', 'read'), ('writes', 'write'), ('calls', 'call'),
    ('types', 'type'), ('attributes', 'attribute'), ('events', 'event'), ('raises', 'raise'), ('handles', 'handle'), ('dfm_bindings', 'form'),
    ('named_in_strings', 'string'));
  VERB_GRAPH = 'graph';
  SWITCH_INTERACTIVE = '--interactive';
  VERB_FONTS = 'font-report';
  VERB_COMPONENTS = 'component-report';
  VERB_RUN_ORDER = 'run-order';
  VERB_CODE_LIST = 'code-list';
  VERB_METRICS = 'metrics';
  VERB_FONT_REPLACE = 'font-replace';
  SWITCH_HTML = '--html';
  SWITCH_OUTPUT = '--output';
  FILE_KEYS: array[0..2] of string = ('path', 'file', 'file_path');  // find-callers has both: path is the full one, file the bare name
  LINE_KEYS: array[0..1] of string = ('start_line', 'line');
  SWITCH_JSON = '--json';
  TAIL_COLUMNS = 2;  // File and Line close every row

function IsListVerb(const pArgs: string): Boolean;
var
  Tokens: TArray<string>;
  Verb, Token: string;
  HasJson: Boolean;
begin
  Tokens := pArgs.Trim.Split([' ']);
  if Length(Tokens) = 0 then
    Exit(False);
  Verb := Tokens[0];
  HasJson := False;
  for Token in Tokens do
    if SameText(Token, SWITCH_JSON) then
      HasJson := True;
  Result := HasJson;
  if Result then
  begin
    Result := False;
    for Token in LIST_VERBS do
      if SameText(Token, Verb) then
        Exit(True);
  end;
end;

{ The usages answer is one object with a list per kind of use: one array, where every use names its kind. }
function UsagesArray(const pAnswer: TJSONObject): string;
var
  I: Integer;
  All, List: TJSONArray;
  Use: TJSONValue;
  Row: TJSONObject;
begin
  All := TJSONArray.Create;
  try
    for I := Low(USAGE_LISTS) to High(USAGE_LISTS) do
      if pAnswer.TryGetValue<TJSONArray>(USAGE_LISTS[I, 0], List) then
        for Use in List do
          if Use is TJSONObject then
          begin
            Row := TJSONObject(Use.Clone);
            Row.RemovePair('kind').Free;  { a declaration has one of its own: method, class }
            Row.AddPair('kind', USAGE_LISTS[I, 1]);
            All.AddElement(Row);
          end;
    Result := All.ToJSON;
  finally
    All.Free;
  end;
end;

{ An answer that is one object: communities/1 keeps its rows under 'communities', usages has a list per kind. '' for any other. }
function ObjectRows(const pText: string): string;
var
  First: Integer;
  Doc: TJSONValue;
  Items: TJSONValue;
begin
  Result := '';
  First := if pText.StartsWith('{') then 0 else pText.IndexOf(#10 + '{') + 1;
  if (First < 0) or ((First = 0) and not pText.StartsWith('{')) then
    Exit;
  Doc := TJSONObject.ParseJSONValue(pText.Substring(First));
  try
    if Doc is TJSONObject then
    begin
      Items := TJSONObject(Doc).GetValue(KEY_COMMUNITIES);
      if Items is TJSONArray then
        Result := Items.ToJSON
      else if TJSONObject(Doc).GetValue(KEY_DECLARATIONS) is TJSONArray then
        Result := UsagesArray(TJSONObject(Doc));
    end;
  finally
    Doc.Free;
  end;
end;

function JsonArrayIn(const pText: string): string;
var
  First, Last: Integer;
begin
  Result := ObjectRows(pText);
  if Result <> '' then
    Exit;
  First := 0;
  if not pText.StartsWith('[') then
  begin
    First := pText.IndexOf(#10 + '[');
    if First < 0 then
      Exit;
    Inc(First);
  end;
  Last := pText.LastIndexOf(']');
  if Last > First then
    Result := pText.Substring(First, Last - First + 1);
end;

function StringOf(const pObj: TJSONObject; const pKey: string): string;
var
  Value: TJSONValue;
begin
  Value := pObj.GetValue(pKey);
  Result := if (Value = nil) or (Value is TJSONNull) then '' else Value.Value;
end;

function FirstKey(const pObj: TJSONObject; const pKeys: array of string): string;
var
  Key: string;
begin
  for Key in pKeys do
    if pObj.GetValue(Key) <> nil then
      Exit(Key);
  Result := '';
end;

{ Splits like a command line: a double quote groups, and the quotes themselves are dropped. }
function SplitArgs(const pArgs: string): TArray<string>;
var
  Words: TList<string>;
  Word: TStringBuilder;
  C: Char;
  Quoted: Boolean;
begin
  Words := TList<string>.Create;
  Word := TStringBuilder.Create;
  try
    Quoted := False;
    for C in pArgs do
      if C = '"' then
        Quoted := not Quoted
      else if (C = ' ') and not Quoted then
      begin
        if Word.Length > 0 then
          Words.Add(Word.ToString);
        Word.Clear;
      end
      else
        Word.Append(C);
    if Word.Length > 0 then
      Words.Add(Word.ToString);
    Result := Words.ToArray;
  finally
    Word.Free;
    Words.Free;
  end;
end;

function GraphPageOf(const pArgs: string): string;
var
  Tokens: TArray<string>;
  PageSwitch: string;
  I: Integer;
  IsPage: Boolean;
begin
  Result := '';
  Tokens := SplitArgs(pArgs);
  if Length(Tokens) = 0 then
    Exit;
  if SameText(Tokens[0], VERB_GRAPH) then
    PageSwitch := SWITCH_INTERACTIVE
  else if MatchText(Tokens[0], [VERB_FONTS, VERB_COMPONENTS, VERB_RUN_ORDER, VERB_FONT_REPLACE, VERB_CODE_LIST, VERB_METRICS]) then
    PageSwitch := SWITCH_HTML
  else
    Exit;
  IsPage := False;
  for I := 1 to High(Tokens) do
  begin
    if SameText(Tokens[I], PageSwitch) then
      IsPage := True
    else if SameText(Tokens[I], SWITCH_OUTPUT) and (I < High(Tokens)) then
      Result := Tokens[I + 1];
  end;
  if not IsPage then
    Result := '';
end;

function ParseResultRows(const pText: string; out pSet: TDLResultSet): Boolean;
var
  Doc: TJSONValue;
  Items: TJSONArray;
  First: TJSONObject;
  Keys: TList<string>;
  Key, FileKey, LineKey: string;
  I, C: Integer;
  Obj: TJSONObject;
  Row: TDLResultRow;
begin
  pSet := Default(TDLResultSet);
  Doc := TJSONObject.ParseJSONValue(JsonArrayIn(pText));
  try
    Result := Doc is TJSONArray;
    if not Result then
      Exit;
    Items := TJSONArray(Doc);
    Keys := TList<string>.Create;
    try
      if (Items.Count > 0) and (Items[0] is TJSONObject) then
      begin
        First := TJSONObject(Items[0]);
        for Key in CELL_KEYS do
          if First.GetValue(Key) <> nil then
            Keys.Add(Key);
        FileKey := FirstKey(First, FILE_KEYS);
        LineKey := FirstKey(First, LINE_KEYS);
      end;
      Keys.Add('File');
      Keys.Add('Line');
      pSet.Columns := Keys.ToArray;
      SetLength(pSet.Rows, Items.Count);
      for I := 0 to Items.Count - 1 do
      begin
        Row := Default(TDLResultRow);
        SetLength(Row.Cells, Keys.Count);
        if Items[I] is TJSONObject then
        begin
          Obj := TJSONObject(Items[I]);
          for C := 0 to Keys.Count - TAIL_COLUMNS - 1 do
            Row.Cells[C] := StringOf(Obj, Keys[C]);
          if FileKey <> '' then
            Row.FileName := StringOf(Obj, FileKey);
          if LineKey <> '' then
            Row.Line := StrToIntDef(StringOf(Obj, LineKey), 0);
          Row.Cells[Keys.Count - TAIL_COLUMNS] := Row.FileName;
          Row.Cells[Keys.Count - 1] := if Row.Line > 0 then Row.Line.ToString else '';
        end;
        pSet.Rows[I] := Row;
      end;
    finally
      Keys.Free;
    end;
  finally
    Doc.Free;
  end;
end;

end.