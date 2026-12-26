unit DLT.T4as5.Common;

/// <summary>Shared helpers of the t4as5 twins (DTEST4A slice 5, 1.68): a spawned-engine run with the runners' stderr filter, a fixture index, a regex match with the PowerShell -match semantics and a JSON parse that tolerates a banner line before the document.</summary>
/// <remarks>Every engine call of these twins is a SPAWNED engine (DLTESTER_ENGINE_EXE), as in the runners. Scratch folders come from TC4Fx and are deleted at the end of the fixture.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers shared by the t4as5 twins.</summary>
  TT45 = class
  public
    /// <summary>Spawns the engine with the scratch folder as cwd.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pArgs">The CLI arguments.</param>
    /// <returns>Exit code, stdout and stderr.</returns>
    class function Go(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>stderr of a run without the `(loaded defaults` banner lines (the runners' filter), joined with LF.</summary>
    /// <param name="pR">The run.</param>
    /// <returns>The filtered stderr.</returns>
    class function Err(const pR: TDLProcResult): string;
    /// <summary>Copies a repo fixture folder into the scratch folder and indexes it.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pRepoRel">Repo-relative fixture folder.</param>
    /// <param name="pSub">Sub-folder of the scratch folder that receives the copy.</param>
    /// <returns>The index run.</returns>
    class function IndexFixture(pFx: TC4Fx; const pRepoRel, pSub: string): TDLProcResult;
    /// <summary>The `Done. Files:` summary line of an index run (the last one), empty when absent.</summary>
    /// <param name="pR">The run.</param>
    /// <returns>The line.</returns>
    class function Summary(const pR: TDLProcResult): string;
    /// <summary>PowerShell -match: case-insensitive regex search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Parses the JSON document of an engine output; text before the first brace or bracket is ignored.</summary>
    /// <param name="pText">The output.</param>
    /// <returns>The parsed value (caller frees), nil when it is not JSON.</returns>
    class function Json(const pText: string): TJSONValue;
    /// <summary>The newest file (by write time) under a folder that matches a pattern.</summary>
    /// <param name="pDir">The folder, searched recursively.</param>
    /// <param name="pPattern">The file mask.</param>
    /// <returns>The path; empty when none.</returns>
    class function Newest(const pDir, pPattern: string): string;
    /// <summary>The rows of a csv file (header row first) as lower-cased column name to cell maps; cells may be quoted.</summary>
    /// <param name="pFile">The csv file.</param>
    /// <returns>One map per data row; free them with FreeCsv.</returns>
    class function CsvRows(const pFile: string): TArray<TDictionary<string, string>>;
    /// <summary>Frees the maps of CsvRows.</summary>
    /// <param name="pRows">The rows.</param>
    class procedure FreeCsv(const pRows: TArray<TDictionary<string, string>>);
    /// <summary>A cell of a CsvRows row.</summary>
    /// <param name="pRow">The row.</param>
    /// <param name="pCol">The lower-case column name.</param>
    /// <returns>The cell text; empty when the column is absent.</returns>
    class function Cell(pRow: TDictionary<string, string>; const pCol: string): string;
    /// <summary>Whether a line number is in a list (the runners' -contains).</summary>
    /// <param name="pList">The list.</param>
    /// <param name="pValue">The number.</param>
    /// <returns>True when present.</returns>
    class function InList(const pList: TArray<Integer>; pValue: Integer): Boolean;
    /// <summary>Joins lines with LF and a closing LF (a here-string) and lets TC4Fx.Put make them CRLF.</summary>
    /// <param name="pLines">The lines.</param>
    /// <returns>The text.</returns>
    class function Ln(const pLines: array of string): string;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.IOUtils,
  System.Math,
  DLT.T4as1.Common;

class function TT45.Go(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4.Go(pFx, pArgs);
end;

class function TT45.Err(const pR: TDLProcResult): string;
begin
  Result:= '';
  for var L: string in pR.StdErr.Replace(#13, '').Split([#10]) do
    if (L <> '') and not L.StartsWith('(loaded defaults') then
      Result:= Result + (if Result = '' then '' else #10) + L;
end;

class function TT45.IndexFixture(pFx: TC4Fx; const pRepoRel, pSub: string): TDLProcResult;
begin
  pFx.CopyFixture(pRepoRel, pSub);
  Result:= Go(pFx, ['index', pFx.P(pSub), '--db', pFx.Db]);
end;

class function TT45.Summary(const pR: TDLProcResult): string;
begin
  Result:= '';
  for var L: string in pR.Both.Replace(#13, '').Split([#10]) do
    if L.StartsWith('Done. Files:') then
      Result:= L;
end;

class function TT45.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT45.Json(const pText: string): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= 0;
  while B < pText.Length do
  begin
    if (pText[B + 1] = '{') or (pText[B + 1] = '[') then
      Break;
    Inc(B);
  end;
  if B < pText.Length then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

class function TT45.Newest(const pDir, pPattern: string): string;
begin
  Result:= '';
  var Best: TDateTime:= 0;
  if TDirectory.Exists(pDir) then
    for var F: string in TDirectory.GetFiles(pDir, pPattern, TSearchOption.soAllDirectories) do
      if (Result = '') or (TFile.GetLastWriteTime(F) >= Best) then
      begin
        Result:= F;
        Best:= TFile.GetLastWriteTime(F);
      end;
end;

// Splits one csv line into cells (quoted or plain, comma separated).
function SplitCsv(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cur: string:= '';
  var Q: Boolean:= False;
  for var C: Char in pLine do
    if C = '"' then
      Q:= not Q
    else if (C = ',') and not Q then
    begin
      Result:= Result + [Cur];
      Cur:= '';
    end
    else
      Cur:= Cur + C;  // dl:ok concat-in-loop@1bce -- REVIEWED 2026-12-07 DTEST4A: a handful of short strings for a failure message or fixture text, not a hot path
  Result:= Result + [Cur];
end;

class function TT45.CsvRows(const pFile: string): TArray<TDictionary<string, string>>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  if Length(Ls) = 0 then
    Exit;
  var Head: TArray<string>:= SplitCsv(Ls[0]);
  for var I: Integer:= 1 to High(Ls) do
  begin
    if Ls[I].Trim = '' then
      Continue;
    var Cells: TArray<string>:= SplitCsv(Ls[I]);
    var D: TDictionary<string, string>:= TDictionary<string, string>.Create;  // dl:ok maybe-object-leak@efa0 -- REVIEWED 2026-12-07 DTEST4A: ownership passes to the caller through the result array, released by FreeCsv
    for var K: Integer:= 0 to Min(High(Head), High(Cells)) do
      D.AddOrSetValue(LowerCase(Head[K]), Cells[K]);
    Result:= Result + [D];
  end;
end;

class procedure TT45.FreeCsv(const pRows: TArray<TDictionary<string, string>>);
begin
  for var D: TDictionary<string, string> in pRows do
    D.Free;
end;

class function TT45.Cell(pRow: TDictionary<string, string>; const pCol: string): string;
begin
  if not pRow.TryGetValue(pCol, Result) then
    Result:= '';
end;
class function TT45.InList(const pList: TArray<Integer>; pValue: Integer): Boolean;
begin
  Result:= False;
  for var V: Integer in pList do
    if V = pValue then
      Exit(True);
end;

class function TT45.Ln(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #10;
end;

end.
