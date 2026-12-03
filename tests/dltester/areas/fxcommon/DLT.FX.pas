unit DLT.FX;

/// <summary>Shared helpers of the DTEST1b twins (copy of DLT.CR with a free fixture root): stage fixtures
/// from any repo folder, index a scratch copy, read facts back with `sql --json`.</summary>
/// <remarks>Every call runs in-process through TDLEngine (route W); one Run at a time.</remarks>

interface

uses
  DLT.Engine,
  DLT.Json,
  DLT.Process;

type
  /// <summary>Static helpers for the callresolve twins.</summary>
  TFX = class
  public
    /// <summary>Absolute path of a callresolve fixture.</summary>
    /// <param name="pRelative">Repo-relative path (e.g. 'tests\autodoc\fixtures\cap.pas').</param>
    /// <returns>The absolute path.</returns>
    class function Fixture(const pRelative: string): string;
    /// <summary>Makes a scratch work folder with a src subfolder holding copies of fixtures.</summary>
    /// <param name="pTag">Readable tag for the scratch folder.</param>
    /// <param name="pFixtures">Repo-relative fixture paths as for Fixture; each is copied into src, keeping its file name.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;
    /// <summary>Runs `index &lt;pSrc&gt; --db &lt;pDb&gt;`.</summary>
    /// <param name="pSrc">Folder to index.</param>
    /// <param name="pDb">Database path to create.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The run result (exit code, stdout, stderr).</returns>
    class function Index(const pSrc, pDb, pWork: string): TDLRunResult;
    /// <summary>Runs the `document` verb in a SPAWNED engine process (never in-process).</summary>
    /// <param name="pArgs">Arguments after the exe, starting with 'document'.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The process result (exit code, stdout, stderr).</returns>
    /// <exception cref="EInvalidOpException">No engine exe was found.</exception>
    /// <remarks>Why a process: the in-process `document` verb keeps a cache keyed by symbol ids that is NOT reset when another --db is opened, so a second fixture in the same tester run read the first DB's callers (found by DTEST1a-2). Reported as an engine defect.</remarks>
    class function Document(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Runs `sql --db --json --limit 5000 --query` and parses the result.</summary>
    /// <param name="pDb">Database path.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pQuery">The SQL text (no double quote characters).</param>
    /// <returns>Columns and rows.</returns>
    /// <exception cref="EInvalidOpException">The output holds no JSON object -- a broken test, not an empty answer.</exception>
    class function Sql(const pDb, pWork, pQuery: string): TDLSqlResult;
    /// <summary>Counts the rows whose cell in a column equals a value (case-sensitive).</summary>
    /// <param name="pRes">A sql result.</param>
    /// <param name="pColumn">Column name.</param>
    /// <param name="pValue">Value to match exactly.</param>
    /// <returns>The number of matching rows.</returns>
    class function CountEq(const pRes: TDLSqlResult; const pColumn, pValue: string): Integer;
    /// <summary>The cells of one column in the rows whose key column equals a value (case-sensitive).</summary>
    /// <param name="pRes">A sql result.</param>
    /// <param name="pKeyColumn">Column to match.</param>
    /// <param name="pKey">Value to match exactly.</param>
    /// <param name="pValueColumn">Column to return.</param>
    /// <returns>One entry per matching row, in row order ('' for NULL).</returns>
    class function Pick(const pRes: TDLSqlResult; const pKeyColumn, pKey, pValueColumn: string): TArray<string>;
    /// <summary>Joins values as 'a','b' for an assertion message.</summary>
    /// <param name="pValues">The values.</param>
    /// <returns>The quoted, comma-joined text.</returns>
    class function Show(const pValues: TArray<string>): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

class function TFX.Fixture(const pRelative: string): string;
begin
  Result:= TDLPaths.Repo(pRelative);
end;

class function TFX.Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
  for var F: string in pFixtures do
    TDLWorkDir.CopyInto(Fixture(F), pSrc);
end;

class function TFX.Index(const pSrc, pDb, pWork: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(['index', pSrc, '--db', pDb], pWork);
end;

class function TFX.Document(const pArgs: array of string; const pWork: string): TDLProcResult;
const
  TIMEOUT_MS = 120000;  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: process timeout in ms
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE or build src\cli)');
  Result:= TDLProcess.Run(Exe, pArgs, pWork, TIMEOUT_MS);
end;

class function TFX.Sql(const pDb, pWork, pQuery: string): TDLSqlResult;
begin
  var Raw: string:= TDLEngine.Run(['sql', '--db', pDb, '--json', '--limit', '5000', '--query', pQuery], pWork).StdOut;
  var B: Integer:= Raw.IndexOf('{');
  if B < 0 then
    raise EInvalidOpException.Create('sql returned no JSON for: ' + pQuery);
  Result:= TDLJson.Sql(Raw.Substring(B));
end;

class function TFX.CountEq(const pRes: TDLSqlResult; const pColumn, pValue: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if pRes.Cell(I, pColumn) = pValue then
      Inc(Result);
end;

class function TFX.Pick(const pRes: TDLSqlResult; const pKeyColumn, pKey, pValueColumn: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if pRes.Cell(I, pKeyColumn) = pKey then
      Result:= Result + [pRes.Cell(I, pValueColumn)];
end;

class function TFX.Show(const pValues: TArray<string>): string;
begin
  Result:= '';
  for var V: string in pValues do
    Result:= Result + (if Result = '' then '' else ',') + '''' + V + '''';
end;

end.
