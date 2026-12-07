unit DLT.T4gs1.Common;

/// <summary>Shared helpers of the t4g twins (DTEST4G, 1.68; copied from DLT.T4bs3.Common of DTEST4B slice 3): the runners' case-insensitive -match, raw finding JSON (column and end line, which TTwinFind does not carry) and fixture text of this area. Engine calls go through TT3 (DLT.T3s1.Common, spawned engines).</summary>
/// <remarks>Fixtures of this area live in tests\dltester\areas\t4gs1\fixtures as *.txt. Scratch folders come from TC4Fx (deleted at the end of the fixture).</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.T2c4.Common;

type
  /// <summary>One finding of `lint-all --json` with the fields TTwinFind lacks.</summary>
  TT4gFind = record
    /// <summary>Full file path.</summary>
    FilePath: string;
    /// <summary>First line.</summary>
    StartLine: Integer;
    /// <summary>First column.</summary>
    StartCol: Integer;
    /// <summary>Last line.</summary>
    EndLine: Integer;
    /// <summary>Message text.</summary>
    Msg: string;
  end;

  /// <summary>One row of uses-audit --format json (the fields the twins read).</summary>
  TUsesAuditRow = record
    /// <summary>The audited unit name (JSON field unit).</summary>
    UnitName: string;
    /// <summary>Line of the uses entry.</summary>
    Line: Integer;
  end;

  /// <summary>One `sql` run: exit code, stderr text, stdout text and the JSON envelope fields the cap runner reads.</summary>
  TSqlRun = record
    /// <summary>Process exit code.</summary>
    Code: Integer;
    /// <summary>stderr text.</summary>
    Err: string;
    /// <summary>stdout text.</summary>
    Txt: string;
    /// <summary>True when the JSON envelope parsed.</summary>
    Parsed: Boolean;
    /// <summary>Number of rows in the envelope.</summary>
    Rows: Integer;
    /// <summary>The envelope's truncated flag.</summary>
    Truncated: Boolean;
    /// <summary>The envelope's row_limit (-1 when absent).</summary>
    RowLimit: Integer;
    /// <summary>The envelope's total_rows (-1 when absent).</summary>
    Total: Integer;
  end;

  /// <summary>Static helpers shared by the t4g twins.</summary>
  TT4g = class
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regular expression search.</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns `lint-all --db &lt;db&gt; --rule &lt;rule&gt; --json` and returns the findings with positions.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The findings of that rule (an unparsable output gives none).</returns>
    class function LintAll(pFx: TC4Fx; const pDb, pRule: string): TArray<TT4gFind>;
    /// <summary>Findings whose file name (no folder) is pName.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pName">File name, case-insensitive.</param>
    /// <returns>The matches.</returns>
    class function InFile(const pAll: TArray<TT4gFind>; const pName: string): TArray<TT4gFind>;
    /// <summary>Spawns uses-audit on a unit (json format) and parses the bare array.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pFile">The unit audited.</param>
    /// <param name="pDb">The index DB.</param>
    /// <returns>The rows (unparsable output gives none).</returns>
    class function UsesAudit(pFx: TC4Fx; const pFile, pDb: string): TArray<TUsesAuditRow>;
    /// <summary>Parses the JSON envelope of a sql result (text from its first brace) into a TSqlRun.</summary>
    /// <param name="pText">The stdout text or the --output file text.</param>
    /// <returns>A run with Parsed set when the envelope parsed (Exit / Err / Out are left empty).</returns>
    class function ParseSql(const pText: string): TSqlRun;
    /// <summary>Spawns sql with the given arguments and parses its stdout envelope.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pExtra">Arguments after --db.</param>
    /// <returns>The run.</returns>
    class function RunSql(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TSqlRun;
    /// <summary>Findings in one file starting on one line.</summary>
    /// <param name="pAll">The findings.</param>
    /// <param name="pName">File name, case-insensitive.</param>
    /// <param name="pLine">Start line.</param>
    /// <returns>The matches.</returns>
    class function AtLine(const pAll: TArray<TT4gFind>; const pName: string; pLine: Integer): TArray<TT4gFind>;
    /// <summary>Reads a fixture of this area as ASCII text.</summary>
    /// <param name="pName">File name inside fixtures.</param>
    /// <returns>The text.</returns>
    /// <remarks>A missing fixture raises: the test fails, never passes vacuously.</remarks>
    class function Fix(const pName: string): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

class function TT4g.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4g.LintAll(pFx: TC4Fx; const pDb, pRule: string): TArray<TT4gFind>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--rule', pRule, '--json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
      if E.GetValue<string>('rule', '') = pRule then
      begin
        var F: TT4gFind;
        F.FilePath:= E.GetValue<string>('file_path', '');
        F.StartLine:= E.GetValue<Integer>('start_line', -1);
        F.StartCol:= E.GetValue<Integer>('start_col', -1);
        F.EndLine:= E.GetValue<Integer>('end_line', -1);
        F.Msg:= E.GetValue<string>('message', '');
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

class function TT4g.InFile(const pAll: TArray<TT4gFind>; const pName: string): TArray<TT4gFind>;
begin
  Result:= nil;
  for var F: TT4gFind in pAll do
    if SameText(TPath.GetFileName(F.FilePath), pName) then
      Result:= Result + [F];
end;

class function TT4g.UsesAudit(pFx: TC4Fx; const pFile, pDb: string): TArray<TUsesAuditRow>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['uses-audit', pFile, '--db', pDb, '--format', 'json']).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is not TJSONArray then
      Exit;
    for var E: TJSONValue in TJSONArray(J) do
    begin
      var R: TUsesAuditRow;
      R.UnitName:= E.GetValue<string>('unit', '');
      R.Line:= E.GetValue<Integer>('line', -1);
      Result:= Result + [R];
    end;
  finally
    J.Free;
  end;
end;

class function TT4g.ParseSql(const pText: string): TSqlRun;
begin
  Result:= Default(TSqlRun);
  Result.RowLimit:= -1;
  Result.Total:= -1;
  var B: Integer:= pText.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    if J is not TJSONObject then
      Exit;
    Result.Parsed:= True;
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      Result.Rows:= TJSONArray(Rs).Count;
    Result.Truncated:= J.GetValue<Boolean>('truncated', False);
    Result.RowLimit:= J.GetValue<Integer>('row_limit', -1);
    Result.Total:= J.GetValue<Integer>('total_rows', -1);
  finally
    J.Free;
  end;
end;

class function TT4g.RunSql(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TSqlRun;
begin
  var A: TArray<string>:= ['sql', '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  var R: TDLProcResult:= TT3.Go(pFx, A);
  Result:= ParseSql(R.StdOut);
  Result.Code:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.Txt:= R.StdOut;
end;

class function TT4g.AtLine(const pAll: TArray<TT4gFind>; const pName: string; pLine: Integer): TArray<TT4gFind>;
begin
  Result:= nil;
  for var F: TT4gFind in InFile(pAll, pName) do
    if F.StartLine = pLine then
      Result:= Result + [F];
end;

class function TT4g.Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs1\fixtures\' + pName), TEncoding.ASCII);
end;

end.