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
/// <returns>True for query (also find-callers), lint, lint-all, usages and impact with a --json token.</returns>
function IsListVerb(const pArgs: string): Boolean;

/// <summary>Reads the JSON array of objects out of an engine answer.</summary>
/// <param name="pText">The whole answer, notices included.</param>
/// <param name="pSet">The columns and rows; empty when False is returned.</param>
/// <returns>True when an array of objects was found (it may hold no rows).</returns>
function ParseResultRows(const pText: string; out pSet: TDLResultSet): Boolean;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  System.SysUtils;

const
  LIST_VERBS: array[0..4] of string = ('query', 'lint', 'lint-all', 'usages', 'impact');
  CELL_KEYS: array[0..8] of string = ('rule', 'severity', 'kind', 'qualified_name', 'name', 'name_text', 'message', 'resolution', 'place');
  FILE_KEYS: array[0..2] of string = ('file', 'file_path', 'path');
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

function FindArray(const pText: string): string;
var
  First, Last: Integer;
begin
  Result := '';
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
  Doc := TJSONObject.ParseJSONValue(FindArray(pText));
  try
    Result := Doc is TJSONArray;
    if not Result then
      Exit;
    Items := TJSONArray(Doc);
    Keys := TList<string>.Create;
    try
      if (Items.Count > 0) and (Items.Items[0] is TJSONObject) then
      begin
        First := TJSONObject(Items.Items[0]);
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
        if Items.Items[I] is TJSONObject then
        begin
          Obj := TJSONObject(Items.Items[I]);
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