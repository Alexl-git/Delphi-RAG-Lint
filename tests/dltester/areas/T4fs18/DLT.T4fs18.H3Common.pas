unit DLT.T4fs18.H3Common;

/// <summary>Shared helpers of the helper-3 twins of DTEST4F slice 18 (area T4fs18): the 1.56 runners run_v156_EXTB2_exc, _G24R, _G47, _G51, _GLYPH and _HB4. TH3 spawns the engine on scratch folders, reads `sql --json` into name-keyed rows, and mirrors the PowerShell semantics those runners lean on: -match / -eq / -contains are case-insensitive, a missing property is $null (never equal to a value), a JSON null is a cell that is NOT the empty string.</summary>
/// <remarks>Static helpers only; every engine call is a spawned process and every --db goes through TT4fDb.Guard. The caller owns its TC4Fx scratch folder. Not thread-safe by design (one fixture at a time).</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>Cell text of a JSON null in a TH3Table row (never equal to '' or to any value, as $null in PowerShell).</summary>
  H3_NULL = #1'NULL';
  /// <summary>Hard limit of one engine call: 5 minutes.</summary>
  H3_TIMEOUT_MS = 300000;

type
  /// <summary>One `sql --json` row: column name (case-insensitive) to cell text.</summary>
  TH3Row = TDictionary<string, string>;

  /// <summary>The rows of one `sql --json` answer (the runners' Lane-Sql): empty when the query failed.</summary>
  /// <remarks>Owns its rows; free it when done.</remarks>
  TH3Table = class
  strict private
    FRows: TObjectList<TH3Row>;
  public
    /// <summary>An empty table.</summary>
    constructor Create;
    /// <summary>Frees the rows.</summary>
    destructor Destroy; override;
    /// <summary>Parses the answer of `sql --json` (columns may be plain names or objects with a name; rows are positional arrays).</summary>
    /// <param name="pJsonText">The stdout of the engine.</param>
    procedure Load(const pJsonText: string);
    /// <summary>All rows (owned by this table).</summary>
    /// <returns>The rows in answer order.</returns>
    function All: TArray<TH3Row>;
    /// <summary>The number of rows.</summary>
    /// <returns>The row count.</returns>
    function Count: Integer;
  end;

  /// <summary>Static helpers shared by the six helper-3 twins.</summary>
  TH3 = class
  public
    /// <summary>Runs pExe pArgs with the cwd of pFx (its Cwd, else its work folder).</summary>
    /// <param name="pFx">The scratch folder owner.</param>
    /// <param name="pExe">The engine (or a base engine).</param>
    /// <param name="pArgs">Its arguments.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function Go(pFx: TC4Fx; const pExe: string; const pArgs: array of string): TDLProcResult;
    /// <summary>`index pDir --db pDb` with the engine of the run.</summary>
    /// <param name="pFx">The scratch folder owner.</param>
    /// <param name="pExe">The engine.</param>
    /// <param name="pDir">The folder to index.</param>
    /// <param name="pDb">The scratch DB (guarded).</param>
    /// <returns>The process result.</returns>
    class function Index(pFx: TC4Fx; const pExe, pDir, pDb: string): TDLProcResult;
    /// <summary>The runners' Lane-Sql: `sql --query .. --db .. --json [--limit n]`; an empty table when the exit code is not 0, stdout is empty or does not parse.</summary>
    /// <param name="pFx">The scratch folder owner.</param>
    /// <param name="pExe">The engine.</param>
    /// <param name="pDb">The scratch DB (guarded).</param>
    /// <param name="pQuery">One SELECT.</param>
    /// <param name="pLimit">The --limit value, '' = none.</param>
    /// <returns>A new table; the caller frees it.</returns>
    class function Table(pFx: TC4Fx; const pExe, pDb, pQuery, pLimit: string): TH3Table;
    /// <summary>PowerShell -match: a case-insensitive regular expression search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when it matches.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>PowerShell -eq on two strings: case-insensitive.</summary>
    /// <param name="pA">Left.</param>
    /// <param name="pB">Right.</param>
    /// <returns>True when equal ignoring case.</returns>
    class function Eq(const pA, pB: string): Boolean;
    /// <summary>The cell text of column pCol of pRow ('' is a real empty string; H3_NULL a JSON null; a missing column is H3_NULL too).</summary>
    /// <param name="pRow">The row.</param>
    /// <param name="pCol">The column.</param>
    /// <returns>The cell text.</returns>
    class function Cell(pRow: TH3Row; const pCol: string): string;
    /// <summary>The stdout lines the way PowerShell captures them (no trailing empty element; empty stdout = no lines).</summary>
    /// <param name="pText">The stdout.</param>
    /// <returns>The lines without CR / LF.</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>The lines of pText joined with LF (`$lines -join "`n"`).</summary>
    /// <param name="pText">The stdout.</param>
    /// <returns>The joined text.</returns>
    class function LfJoin(const pText: string): string;
    /// <summary>Parses pText as a JSON value; nil when it does not parse (PowerShell ConvertFrom-Json inside try / catch).</summary>
    /// <param name="pText">The JSON text.</param>
    /// <returns>A new value (the caller frees it) or nil.</returns>
    class function ParseJson(const pText: string): TJSONValue;
    /// <summary>The member pName of a JSON object, ignoring case (PowerShell property access); nil when pV is no object or has no such member.</summary>
    /// <param name="pV">The value.</param>
    /// <param name="pName">The member name.</param>
    /// <returns>The member (owned by pV) or nil.</returns>
    class function Get(pV: TJSONValue; const pName: string): TJSONValue;
    /// <summary>Get over a chain of member names (a.b.c).</summary>
    /// <param name="pV">The root value.</param>
    /// <param name="pNames">The members.</param>
    /// <returns>The member or nil.</returns>
    class function Path(pV: TJSONValue; const pNames: array of string): TJSONValue;
    /// <summary>The value as a number; pDefault when it is no JSON number (a missing member never equals a wanted value).</summary>
    /// <param name="pV">The value.</param>
    /// <param name="pDefault">Returned for a non-number.</param>
    /// <returns>The integer value.</returns>
    class function IntOf(pV: TJSONValue; pDefault: Integer): Integer;
    /// <summary>The value as text: strings and numbers as written, true / false, a null or missing value is H3_NULL.</summary>
    /// <param name="pV">The value.</param>
    /// <returns>The text.</returns>
    class function StrOf(pV: TJSONValue): string;
    /// <summary>True when pV is the JSON value true (`-eq $true`).</summary>
    /// <param name="pV">The value.</param>
    /// <returns>True for JSON true.</returns>
    class function IsTrue(pV: TJSONValue): Boolean;
    /// <summary>True when pV is the JSON value false (`-eq $false`).</summary>
    /// <param name="pV">The value.</param>
    /// <returns>True for JSON false.</returns>
    class function IsFalse(pV: TJSONValue): Boolean;
    /// <summary>The newest file named like pPattern below pDir (Sort-Object LastWriteTime | Select-Object -Last 1); '' when none.</summary>
    /// <param name="pDir">The folder.</param>
    /// <param name="pPattern">A file mask.</param>
    /// <returns>The full path or ''.</returns>
    class function Newest(const pDir, pPattern: string): string;
    /// <summary>True when pArr (a JSON array, or a single value) holds an element equal to pItem (`@($x) -contains 'item'`, case-insensitive).</summary>
    /// <param name="pArr">The array value or nil.</param>
    /// <param name="pItem">The wanted text.</param>
    /// <returns>True when found.</returns>
    class function ArrContains(pArr: TJSONValue; const pItem: string): Boolean;
    /// <summary>The number of elements of `@($x)`: 0 for nil / null, the array length, 1 for any other value.</summary>
    /// <param name="pV">The value.</param>
    /// <returns>The element count.</returns>
    class function ArrCount(pV: TJSONValue): Integer;
    /// <summary>The elements of `@($x)` as text, joined with pSep (`@($x) -join ';'`).</summary>
    /// <param name="pV">The value.</param>
    /// <param name="pSep">The separator.</param>
    /// <returns>The joined text.</returns>
    class function ArrJoin(pV: TJSONValue; const pSep: string): string;
  end;

implementation

uses
  System.Classes,
  System.Generics.Defaults,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4f.Common;

{ TH3Table }

constructor TH3Table.Create;
begin
  inherited Create;
  FRows:= TObjectList<TH3Row>.Create(True);
end;

destructor TH3Table.Destroy;
begin
  FRows.Free;
  inherited;
end;

procedure TH3Table.Load(const pJsonText: string);
begin
  FRows.Clear;
  var J: TJSONValue:= TH3.ParseJson(pJsonText);
  try
    var Cols: TJSONValue:= TH3.Get(J, 'columns');
    var Rows: TJSONValue:= TH3.Get(J, 'rows');
    if not ((Cols is TJSONArray) and (Rows is TJSONArray)) then
      Exit;
    var Names: TArray<string>:= nil;
    for var C: TJSONValue in TJSONArray(Cols) do
      Names:= Names + [TH3.StrOf(if C is TJSONObject then TH3.Get(C, 'name') else C)];
    for var R: TJSONValue in TJSONArray(Rows) do
    begin
      if R is not TJSONArray then
        Continue;
      var Row: TH3Row:= TH3Row.Create(TIStringComparer.Ordinal);
      FRows.Add(Row);
      for var I: Integer:= 0 to High(Names) do
        if I < TJSONArray(R).Count then
          Row.AddOrSetValue(Names[I], TH3.StrOf(TJSONArray(R).Items[I]));
    end;
  finally
    J.Free;
  end;
end;

function TH3Table.All: TArray<TH3Row>;
begin
  Result:= FRows.ToArray;
end;

function TH3Table.Count: Integer;
begin
  Result:= FRows.Count;
end;

{ TH3 }

class function TH3.Go(pFx: TC4Fx; const pExe: string; const pArgs: array of string): TDLProcResult;
begin
  var Cwd: string:= (if pFx.Cwd = '' then pFx.Work else pFx.Cwd);
  Result:= TDLProcess.Run(pExe, pArgs, Cwd, H3_TIMEOUT_MS);
end;

class function TH3.Index(pFx: TC4Fx; const pExe, pDir, pDb: string): TDLProcResult;
begin
  Result:= Go(pFx, pExe, ['index', pDir, '--db', TT4fDb.Guard(pDb)]);
end;

class function TH3.Table(pFx: TC4Fx; const pExe, pDb, pQuery, pLimit: string): TH3Table;
begin
  Result:= TH3Table.Create;
  var A: TArray<string>:= ['sql', '--query', pQuery, '--db', TT4fDb.Guard(pDb), '--json'];
  if pLimit <> '' then
    A:= A + ['--limit', pLimit];
  var R: TDLProcResult:= Go(pFx, pExe, A);
  if (R.ExitCode <> 0) or (R.StdOut.Trim = '') then
    Exit;
  Result.Load(R.StdOut);
end;

class function TH3.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TH3.Eq(const pA, pB: string): Boolean;
begin
  Result:= SameText(pA, pB);
end;

class function TH3.Cell(pRow: TH3Row; const pCol: string): string;
begin
  if not pRow.TryGetValue(pCol, Result) then
    Result:= H3_NULL;
end;

class function TH3.Lines(const pText: string): TArray<string>;
begin
  Result:= nil;
  if pText = '' then
    Exit;
  var L: TStringList:= TStringList.Create;
  try
    L.TrailingLineBreak:= False;
    L.Text:= pText;
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

class function TH3.LfJoin(const pText: string): string;
begin
  Result:= string.Join(#10, Lines(pText));
end;

class function TH3.ParseJson(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText.Trim);
end;

class function TH3.Get(pV: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pV is not TJSONObject then
    Exit;
  for var P: TJSONPair in TJSONObject(pV) do
    if SameText(P.JsonString.Value, pName) then
      Exit(P.JsonValue);
end;

class function TH3.Path(pV: TJSONValue; const pNames: array of string): TJSONValue;
begin
  Result:= pV;
  for var N: string in pNames do
    Result:= Get(Result, N);
end;

class function TH3.IntOf(pV: TJSONValue; pDefault: Integer): Integer;
begin
  Result:= if pV is TJSONNumber then TJSONNumber(pV).AsInt else pDefault;
end;

class function TH3.StrOf(pV: TJSONValue): string;
begin
  if (pV = nil) or (pV is TJSONNull) then
    Exit(H3_NULL);
  if pV is TJSONBool then
    Exit(if TJSONBool(pV).AsBoolean then 'True' else 'False');
  if pV is TJSONString then
    Exit(TJSONString(pV).Value);
  Result:= pV.Value;
end;

class function TH3.IsTrue(pV: TJSONValue): Boolean;
begin
  Result:= (pV is TJSONBool) and TJSONBool(pV).AsBoolean;
end;

class function TH3.IsFalse(pV: TJSONValue): Boolean;
begin
  Result:= (pV is TJSONBool) and not TJSONBool(pV).AsBoolean;
end;

class function TH3.Newest(const pDir, pPattern: string): string;
begin
  Result:= '';
  if not TDirectory.Exists(pDir) then
    Exit;
  var Best: TDateTime:= 0;
  for var F: string in TDirectory.GetFiles(pDir, pPattern, TSearchOption.soAllDirectories) do
  begin
    var T: TDateTime:= TFile.GetLastWriteTime(F);
    if (Result = '') or (T >= Best) then
    begin
      Result:= F;
      Best:= T;
    end;
  end;
end;

class function TH3.ArrContains(pArr: TJSONValue; const pItem: string): Boolean;
begin
  Result:= False;
  if pArr is TJSONArray then
  begin
    for var E: TJSONValue in TJSONArray(pArr) do
      if Eq(StrOf(E), pItem) then
        Exit(True);
  end
  else if (pArr <> nil) and (pArr is not TJSONNull) then
    Result:= Eq(StrOf(pArr), pItem);
end;

class function TH3.ArrCount(pV: TJSONValue): Integer;
begin
  if (pV = nil) or (pV is TJSONNull) then
    Result:= 0
  else if pV is TJSONArray then
    Result:= TJSONArray(pV).Count
  else
    Result:= 1;
end;

class function TH3.ArrJoin(pV: TJSONValue; const pSep: string): string;
begin
  Result:= '';
  if (pV = nil) or (pV is TJSONNull) then
    Exit;
  if pV is TJSONArray then
  begin
    var Parts: TArray<string>:= nil;
    for var E: TJSONValue in TJSONArray(pV) do
      Parts:= Parts + [if (E is TJSONString) or (E is TJSONNumber) then StrOf(E) else E.ToJSON];
    Result:= string.Join(pSep, Parts);
  end
  else
    Result:= StrOf(pV);
end;

end.
