unit DLT.Json;

/// <summary>Typed readers for the two JSON shapes most runners assert on: `lint --json`
/// (a bare ARRAY of findings with start_line) and `sql --json` (columns[] + POSITIONAL
/// rows[][]).</summary>
/// <remarks>Both lessons that made PowerShell guards vacuous are built in once: a
/// finding's line is start_line (never "line"), and a sql row is read by COLUMN NAME
/// through the columns list (a $row.n lookup on a positional array is always empty).
/// Unparseable or empty input gives an empty result, never nil access; the Parsed flag
/// tells a test whether the text was JSON at all, so "no rows" and "no JSON" differ.
/// RequireArray / RequireObject are for tests that need the raw tree: output of the wrong shape
/// (empty, a FATAL line) fails the test via Assert.Fail instead of a nil-node access violation.</remarks>

interface

uses
  System.JSON;

type
  /// <summary>One `lint --json` finding.</summary>
  TDLFinding = record
    /// <summary>Rule id ("rule").</summary>
    Rule: string;
    /// <summary>1-based line ("start_line").</summary>
    StartLine: Integer;
    /// <summary>1-based column ("start_col").</summary>
    StartCol: Integer;
    /// <summary>"file_path".</summary>
    FilePath: string;
    /// <summary>"severity".</summary>
    Severity: string;
    /// <summary>"message".</summary>
    Message: string;
    /// <summary>'rule:line', the key the lint fixture runner compares on.</summary>
    /// <returns>Rule + ':' + StartLine.</returns>
    function Key: string;
  end;

  /// <summary>The parsed findings of one `lint --json` run.</summary>
  TDLFindings = record
    /// <summary>The findings in output order; empty when none or unparseable.</summary>
    Items: TArray<TDLFinding>;
    /// <summary>True when the text was a JSON array.</summary>
    Parsed: Boolean;
    /// <summary>Number of findings with this rule id.</summary>
    /// <param name="pRule">Rule id, compared exactly.</param>
    /// <returns>The count.</returns>
    function CountOf(const pRule: string): Integer;
    /// <summary>True when a finding with this rule id is on this line.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLine">1-based line.</param>
    /// <returns>Whether the pair is present.</returns>
    function Has(const pRule: string; pLine: Integer): Boolean;
    /// <summary>'rule:line, rule:line' for an assertion message.</summary>
    /// <returns>The keys joined with ', ', or '(none)'.</returns>
    function Summary: string;
  end;

  /// <summary>The parsed result of one `sql --json` run.</summary>
  TDLSqlResult = record
    /// <summary>Column names in order.</summary>
    Columns: TArray<string>;
    /// <summary>Rows; each cell rendered as text (JSON null -> '').</summary>
    Rows: TArray<TArray<string>>;
    /// <summary>True when the text was a JSON object with columns and rows.</summary>
    Parsed: Boolean;
    /// <summary>One cell by column name.</summary>
    /// <param name="pRow">0-based row.</param>
    /// <param name="pColumn">Column name, case-insensitive.</param>
    /// <returns>The cell text.</returns>
    /// <exception cref="ETestFailure">Parsed is False: the engine printed no sql JSON (e.g. it failed), so
    /// the running test fails with a check message instead of an index error.</exception>
    /// <exception cref="EArgumentOutOfRangeException">Parsed, but no such row or column -- a test asking for a
    /// column the query does not return is a broken test, not an empty answer.</exception>
    function Cell(pRow: Integer; const pColumn: string): string;
    /// <summary>Number of rows.</summary>
    /// <returns>Length(Rows).</returns>
    function RowCount: Integer;
  end;

  /// <summary>Parsers for the shapes above.</summary>
  TDLJson = class
  public
    /// <summary>Parses `lint --json` stdout.</summary>
    /// <param name="pText">The captured stdout.</param>
    /// <returns>The findings; Parsed = False when pText is not a JSON array.</returns>
    class function Findings(const pText: string): TDLFindings;
    /// <summary>Parses `sql --json` stdout.</summary>
    /// <param name="pText">The captured stdout.</param>
    /// <returns>Columns and rows; Parsed = False when pText is not the sql/1 object.</returns>
    class function Sql(const pText: string): TDLSqlResult;
    /// <summary>Parses engine output that must be a JSON array.</summary>
    /// <param name="pText">The captured text; surrounding whitespace is ignored.</param>
    /// <param name="pWhat">What produced it (e.g. 'find-callers --json'), for the failure message.</param>
    /// <returns>The array; the caller owns it and frees it.</returns>
    /// <exception cref="ETestFailure">pText is empty, not JSON, or JSON of another shape: the running test
    /// fails with a check message naming pWhat and the start of pText, never a nil or wrongly-cast node.</exception>
    class function RequireArray(const pText, pWhat: string): TJSONArray;
    /// <summary>Parses engine output that must be a JSON object.</summary>
    /// <param name="pText">The captured text; surrounding whitespace is ignored.</param>
    /// <param name="pWhat">What produced it, for the failure message.</param>
    /// <returns>The object; the caller owns it and frees it.</returns>
    /// <exception cref="ETestFailure">pText is not a JSON object (see RequireArray).</exception>
    class function RequireObject(const pText, pWhat: string): TJSONObject;
  end;

/// <summary>The findings of one `doc-drift --json` run, one JSON object text per finding.</summary>
/// <param name="pOut">The stdout of the run.</param>
/// <returns>Empty for a document without findings. Anything that is no drag-lint/doc-drift/1 document gives one line
/// that says so, so that "no finding" and "no document" differ.</returns>
function DriftFindingLines(const pOut: string): TArray<string>;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

function ValueText(pValue: TJSONValue): string;
begin
  if (pValue = nil) or (pValue is TJSONNull) then Exit('');
  if pValue is TJSONString then Exit(TJSONString(pValue).Value);
  Result:= pValue.ToJSON;
end;

{ TDLFinding }

function TDLFinding.Key: string;
begin
  Result:= Rule + ':' + IntToStr(StartLine);
end;

{ TDLFindings }

function TDLFindings.CountOf(const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TDLFinding in Items do
    if F.Rule = pRule then Inc(Result);
end;

function TDLFindings.Has(const pRule: string; pLine: Integer): Boolean;
begin
  for var F: TDLFinding in Items do
    if (F.Rule = pRule) and (F.StartLine = pLine) then Exit(True);
  Result:= False;
end;

function TDLFindings.Summary: string;
begin
  if Length(Items) = 0 then Exit('(none)');
  Result:= '';
  for var F: TDLFinding in Items do
    Result:= Result + (if Result = '' then '' else ', ') + F.Key;
end;

{ TDLSqlResult }

function TDLSqlResult.Cell(pRow: Integer; const pColumn: string): string;
begin
  if not Parsed then
    Assert.Fail(Format('DLT.Json: sql output was not sql JSON (the engine failed?); asked row %d column "%s"', [pRow, pColumn]));
  if (pRow < 0) or (pRow > High(Rows)) then
    raise EArgumentOutOfRangeException.CreateFmt('DLT.Json: sql row %d of %d', [pRow, Length(Rows)]);
  for var I: Integer:= 0 to High(Columns) do
    if SameText(Columns[I], pColumn) then
    begin
      if I > High(Rows[pRow]) then Exit('');
      Exit(Rows[pRow][I]);
    end;
  raise EArgumentOutOfRangeException.CreateFmt('DLT.Json: sql column "%s" not in [%s]', [pColumn, string.Join(',', Columns)]);
end;

function TDLSqlResult.RowCount: Integer;
begin
  Result:= Length(Rows);
end;

{ TDLJson }

class function TDLJson.Findings(const pText: string): TDLFindings;
begin
  Result:= Default(TDLFindings);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if Root = nil then Exit;
  try
    if Root is not TJSONArray then Exit;
    Result.Parsed:= True;
    for var V: TJSONValue in TJSONArray(Root) do
    begin
      if V is not TJSONObject then Continue;
      var O: TJSONObject:= TJSONObject(V);
      var F: TDLFinding:= Default(TDLFinding);
      F.Rule:= ValueText(O.GetValue('rule'));
      F.StartLine:= StrToIntDef(ValueText(O.GetValue('start_line')), 0);
      F.StartCol:= StrToIntDef(ValueText(O.GetValue('start_col')), 0);
      F.FilePath:= ValueText(O.GetValue('file_path'));
      F.Severity:= ValueText(O.GetValue('severity'));
      F.Message:= ValueText(O.GetValue('message'));
      Result.Items:= Result.Items + [F];
    end;
  finally
    Root.Free;
  end;
end;

class function TDLJson.Sql(const pText: string): TDLSqlResult;
begin
  Result:= Default(TDLSqlResult);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  if Root = nil then Exit;
  try
    if Root is not TJSONObject then Exit;
    var Cols: TJSONArray:= TJSONObject(Root).GetValue('columns') as TJSONArray;
    var Rows: TJSONArray:= TJSONObject(Root).GetValue('rows') as TJSONArray;
    if (Cols = nil) or (Rows = nil) then Exit;
    Result.Parsed:= True;
    for var C: TJSONValue in Cols do
      Result.Columns:= Result.Columns + [if C is TJSONObject then ValueText(TJSONObject(C).GetValue('name')) else ValueText(C)];
    for var R: TJSONValue in Rows do
    begin
      var Cells: TArray<string>:= nil;
      if R is TJSONArray then
        for var Cell: TJSONValue in TJSONArray(R) do Cells:= Cells + [ValueText(Cell)];
      Result.Rows:= Result.Rows + [Cells];
    end;
  finally
    Root.Free;
  end;
end;

const
  CEchoChars = 200;  { how much of the unexpected text a failure message quotes }

function ParseOrFail(const pText, pWhat, pShape: string; pClass: TClass): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Trim);
  if (Result <> nil) and Result.InheritsFrom(pClass) then
    Exit;
  Result.Free;
  Assert.Fail(Format('%s: output is not a JSON %s: "%s"', [pWhat, pShape, pText.Trim.Substring(0, CEchoChars)]));
end;

class function TDLJson.RequireArray(const pText, pWhat: string): TJSONArray;
begin
  Result:= TJSONArray(ParseOrFail(pText, pWhat, 'array', TJSONArray));
end;

class function TDLJson.RequireObject(const pText, pWhat: string): TJSONObject;
begin
  Result:= TJSONObject(ParseOrFail(pText, pWhat, 'object', TJSONObject));
end;


function DriftFindingLines(const pOut: string): TArray<string>;
begin
  Result:= nil;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Trim);
  try
    var List: TJSONArray:= nil;
    if (Doc is TJSONObject) and (TJSONObject(Doc).GetValue<string>('schema', '') = 'drag-lint/doc-drift/1') then
      List:= TJSONObject(Doc).GetValue('findings') as TJSONArray;
    if List = nil then Result:= ['(no doc-drift document) ' + pOut.Trim]
    else
      for var Item: TJSONValue in List do Result:= Result + [Item.ToJSON];
  finally
    Doc.Free;
  end;
end;

end.
