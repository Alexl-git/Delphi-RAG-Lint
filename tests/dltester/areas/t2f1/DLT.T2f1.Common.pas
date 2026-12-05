unit DLT.T2f1.Common;

/// <summary>Shared helpers of the t2f1 twins (DTEST2f, the run_index_* runners): engine runs with stdout and
/// stderr kept apart, one-column `sql --json` reads, an environment seam and a plain Pascal unit text.</summary>
/// <remarks>Scratch folders come from TC4Fx (DLT.T2c4.Common, TDLWorkDir under the DLT.Temp run root). Every engine
/// call runs in-process through TDLEngine, one at a time.</remarks>

interface

uses
  DLT.Engine,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers for the t2f1 twins.</summary>
  TT2f = class
  public
    /// <summary>Runs one engine verb with the scratch folder (or pCwd) as working directory.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <param name="pCwd">Working directory; empty means the scratch folder.</param>
    /// <returns>Exit code, stdout and stderr apart.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string = ''): TDLRunResult;
    /// <summary>Runs lint-all --db &lt;db&gt; in a CHILD process (the engine exe of the process route).</summary>
    /// <param name="pFx">The scratch fixture (working directory).</param>
    /// <param name="pDb">Database path.</param>
    /// <returns>Exit code, stdout and stderr apart.</returns>
    /// <remarks>Needed where the engine notes something once per PROCESS (the staleness note): an in-process run would stay silent after the first run of the tester.</remarks>
    /// <exception cref="EFileNotFoundException">No engine exe resolves (the test fails, never passes vacuously).</exception>
    class function LintAllProc(pFx: TC4Fx; const pDb: string): TDLProcResult;
    /// <summary>First column of every row of `sql --json --query` (SQL NULL reads as an empty string).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Database path.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The values; empty when the query failed or returned no rows.</returns>
    class function Col0(pFx: TC4Fx; const pDb, pQuery: string): TArray<string>;
    /// <summary>Row count of the files table of an index, the way the runners read it.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Database path.</param>
    /// <returns>The count; -1 when unreadable.</returns>
    class function FileCount(pFx: TC4Fx; const pDb: string): Integer;
    /// <summary>Tells whether a text list holds a value (case-insensitive, as PowerShell -contains).</summary>
    /// <param name="pSet">The list.</param>
    /// <param name="pValue">The value.</param>
    /// <returns>True when present.</returns>
    class function Has(const pSet: TArray<string>; const pValue: string): Boolean;
    /// <summary>Waits one file-time granularity so a following write is unambiguously newer (the index skip is mtime + sha based).</summary>
    class procedure Settle;
    /// <summary>Sets (or, with an empty value, removes) an environment variable of this process.</summary>
    /// <param name="pName">Variable name.</param>
    /// <param name="pValue">Value; empty removes it.</param>
    class procedure SetEnv(const pName, pValue: string);
    /// <summary>A minimal unit with one empty procedure, 7-bit ASCII.</summary>
    /// <param name="pName">Unit name (the procedure is Do + name).</param>
    /// <returns>The source text.</returns>
    class function TinyUnit(const pName: string): string;
    /// <summary>Joins the lines of a text that match a pattern, for assertion messages.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Regex (case-insensitive).</param>
    /// <returns>The matching lines joined with ' | '.</returns>
    class function Lines(const pText, pPattern: string): string;
    /// <summary>Count of `-&gt; N symbols` progress lines (files parsed in a run).</summary>
    /// <param name="pText">Index output.</param>
    /// <returns>The count.</returns>
    class function Parsed(const pText: string): Integer;
    /// <summary>The value after `skipped ` in an index summary line.</summary>
    /// <param name="pText">Index output.</param>
    /// <returns>The up-to-date count; -1 when the text has no such phrase.</returns>
    class function UpToDate(const pText: string): Integer;
    /// <summary>Files attempted in a run: the Done. Files count minus the up-to-date skips.</summary>
    /// <param name="pText">Index output.</param>
    /// <returns>The attempted count; -1 when the text has no Done. line.</returns>
    class function Attempted(const pText: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths;

const
  MTIME_GRANULARITY_MS = 1200;

class function TT2f.LintAllProc(pFx: TC4Fx; const pDb: string): TDLProcResult;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
  Result:= TDLProcess.Run(Exe, ['lint-all', '--db', pDb, '--rules-dir', TDLPaths.Repo('rules')], pFx.Work);
end;

class function TT2f.Eng(pFx: TC4Fx; const pArgs: array of string; const pCwd: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, (if pCwd = '' then pFx.Work else pCwd));
end;

class function TT2f.Col0(pFx: TC4Fx; const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLRunResult:= Eng(pFx, ['sql', '--db', pDb, '--query', pQuery, '--json']);
  var B: Integer:= R.StdOut.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
  try
    var Rows: TJSONValue:= (if J is TJSONObject then (J as TJSONObject).GetValue('rows') else nil);
    if Rows is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rows) do
        if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
        begin
          var V: TJSONValue:= TJSONArray(Row).Items[0];
          Result:= Result + [(if (V is TJSONNull) or (V = nil) then '' else V.Value)];
        end;
  finally
    J.Free;
  end;
end;

class function TT2f.FileCount(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= -1;
  var C: TArray<string>:= Col0(pFx, pDb, 'SELECT COUNT(*) AS n FROM files');
  if Length(C) = 1 then
    Result:= StrToIntDef(C[0], -1);
end;

class function TT2f.Has(const pSet: TArray<string>; const pValue: string): Boolean;
begin
  Result:= False;
  for var S: string in pSet do
    if SameText(S, pValue) then
      Exit(True);
end;

class procedure TT2f.Settle;
begin
  Sleep(MTIME_GRANULARITY_MS);
end;

class procedure TT2f.SetEnv(const pName, pValue: string);
begin
  if pValue = '' then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

class function TT2f.TinyUnit(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure Do' + pName + ';'#10#10'implementation'#10#10 +
    'procedure Do' + pName + ';'#10'begin'#10'end;'#10#10'end.'#10;
end;

class function TT2f.Lines(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then
      Result:= Result + (if Result = '' then '' else ' | ') + L.Trim;
end;

class function TT2f.Parsed(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '->\s*\d+ symbols', [roIgnoreCase]).Count;
end;

class function TT2f.UpToDate(const pText: string): Integer;
begin
  Result:= -1;
  var M: TMatch:= TRegEx.Match(pText, 'skipped (\d+) up-to-date', [roIgnoreCase]);
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value);
end;

class function TT2f.Attempted(const pText: string): Integer;
begin
  Result:= -1;
  var M: TMatch:= TRegEx.Match(pText, 'Done\. Files: (\d+),', [roIgnoreCase]);
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value) - Max(0, UpToDate(pText));
end;

end.
