unit DLT.T4fs16.H2Common;

/// <summary>Shared helpers of the T4fs16 helper-h2 twins (DTEST4F slice S16, 1.68/1.69): the runners' Invoke-Engine / Invoke-Rows / Compare-Db / Get-UpToDate
/// and a FireDAC scratch-DB writer standing in for tests\DlSqlite.ps1 (sqlite3.dll).</summary>
/// <remarks>Every engine call is the private engine SPAWNED (TT3.Exe through TDLProcess.Run); every --db is a scratch DB of the caller (TT4fDb.Guard refuses a real
/// one). Compare-Db spawns pwsh.exe on tools\measure\index_db_diff.ps1, the same tool the incremental runners call. Stateless; category T4fs16.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.TwinKit;

type
  /// <summary>The runners' Compare-Db result: index_db_diff.ps1 exit 0 = identical, 1 = differences, other = no comparison.</summary>
  TH2Diff = record
    /// <summary>True when the two DBs are identical (exit 0).</summary>
    Same: Boolean;
    /// <summary>The tool's exit code.</summary>
    Code: Integer;
    /// <summary>The first 16 telling output lines (the runner's detail text).</summary>
    Text: string;
  end;

  /// <summary>Static helpers shared by the helper-h2 twins.</summary>
  TH2 = class
  public
    /// <summary>The runners' stdout split the way PowerShell splits a native command's output: one element per line, no CR, no trailing empty line.</summary>
    /// <param name="pText">Raw stdout.</param>
    /// <returns>The lines (empty array for empty output).</returns>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>One engine run (the private engine, spawned) in pWork.</summary>
    /// <param name="pWork">Child cwd.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pExe">The engine to spawn (empty = the private engine under test).</param>
    /// <returns>Exit code and captured output.</returns>
    class function Eng(const pWork: string; const pArgs: array of string; const pExe: string = ''): TDLProcResult;  // dl:ok default-parameter@37dd -- REVIEWED 2026-12-09 DTEST4F: twin helper mirrors the runner default argument
    /// <summary>The runners' Invoke-Rows: `sql --json` rows mapped onto the column names (columns may be objects with a name or plain strings).</summary>
    /// <param name="pWork">Child cwd.</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <param name="pLimit">The --limit value (empty = none).</param>
    /// <param name="pExe">The engine to spawn (empty = the private engine under test).</param>
    /// <returns>The rows; empty on a non-zero exit or unparsable output.</returns>
    class function Rows(const pWork, pDb, pQuery: string; const pLimit: string = ''; const pExe: string = ''): TTwinRows;  // dl:ok default-parameter@23c6 -- REVIEWED 2026-12-09 DTEST4F: twin helper mirrors the runner default argument
    /// <summary>The runners' "Substring(IndexOf) ... ConvertFrom-Json": the first JSON array or object in pText, parsed.</summary>
    /// <param name="pText">Engine output.</param>
    /// <returns>The value (the caller frees it); nil when none parses.</returns>
    class function JsonOf(const pText: string): TJSONValue;
    /// <summary>The runners' Compare-Db: index_db_diff.ps1 on two scratch DBs.</summary>
    /// <param name="pWork">Child cwd.</param>
    /// <param name="pA">First DB.</param>
    /// <param name="pB">Second DB.</param>
    /// <returns>Same / exit code / telling lines.</returns>
    class function CompareDb(const pWork, pA, pB: string): TH2Diff;
    /// <summary>The runners' Get-UpToDate: N of 'skipped N up-to-date', 0 when only 'Done. Files:' prints, -1 otherwise.</summary>
    /// <param name="pOut">Index output.</param>
    /// <returns>N, 0 or -1.</returns>
    class function UpToDate(const pOut: string): Integer;
    /// <summary>Deletes a DB and its -wal / -shm files.</summary>
    /// <param name="pDb">The DB path.</param>
    class procedure RemoveDb(const pDb: string);
    /// <summary>The runners' Copy-Db: removes the target DB then copies the source DB over it.</summary>
    /// <param name="pFrom">Source.</param>
    /// <param name="pTo">Target.</param>
    class procedure CopyDb(const pFrom, pTo: string);
    /// <summary>Runs ';'-separated statements on a scratch DB (FireDAC SQLite; DlSqlite.Exec / ExecChanges).</summary>
    /// <param name="pDb">The scratch DB.</param>
    /// <param name="pSql">One or more statements separated by ';' (a ';' inside a single-quoted literal is data, not a separator).</param>
    /// <returns>The rows changed by the last statement.</returns>
    /// <exception cref="Exception">A statement failed.</exception>
    class function Exec(const pDb, pSql: string): Integer;
    /// <summary>The first column of the first row of a query on a scratch DB (DlSqlite.Scalar).</summary>
    /// <param name="pDb">The scratch DB.</param>
    /// <param name="pSql">The query.</param>
    /// <returns>The value as text; '' when null or no row.</returns>
    class function Scalar(const pDb, pSql: string): string;
    /// <summary>The column names of a table (PRAGMA table_info), in order.</summary>
    /// <param name="pDb">The scratch DB.</param>
    /// <param name="pTable">The table.</param>
    /// <returns>The names.</returns>
    class function TableCols(const pDb, pTable: string): TArray<string>;
  end;

implementation

uses
  System.IOUtils,
  System.Variants,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Paths,
  DLT.T3s1.Common;

const
  TellPattern = 'DIFF|only A|only B|^\s+[AB] |TABLE ONLY|FILE ONLY|index_db_diff|Traceback|Error';
  TellMax = 16;

class function TH2.Lines(const pText: string): TArray<string>;
begin
  Result:= nil;
  if pText = '' then Exit;
  Result:= pText.Replace(#13#10, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then SetLength(Result, Length(Result) - 1);
end;

class function TH2.Eng(const pWork: string; const pArgs: array of string; const pExe: string): TDLProcResult;
begin
  Result:= TDLProcess.Run((if pExe = '' then TT3.Exe else pExe), pArgs, pWork);
end;

class function TH2.JsonOf(const pText: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pText.IndexOf('[');
  var O: Integer:= pText.IndexOf('{');
  var I: Integer:= (if (A >= 0) and ((O < 0) or (A < O)) then A else O);
  if I >= 0 then Result:= TJSONObject.ParseJSONValue(pText.Substring(I));
end;

class function TH2.Rows(const pWork, pDb, pQuery, pLimit, pExe: string): TTwinRows;  // dl:ok method-order@a321 -- REVIEWED 2026-12-09 DTEST4F: body order follows the unit helper grouping; no behaviour effect
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var R: TDLProcResult;
  if pLimit = '' then R:= Eng(pWork, ['sql', '--db', pDb, '--json', '--query', pQuery], pExe)  // dl:ok ifthen-to-if-expression@fd40 -- REVIEWED 2026-12-09 DTEST4F: both branches kept as in the runner so each arm maps to one runner statement
  else R:= Eng(pWork, ['sql', '--query', pQuery, '--db', pDb, '--json', '--limit', pLimit], pExe);
  if R.ExitCode <> 0 then Exit;
  var J: TJSONValue:= JsonOf(R.StdOut);
  try
    if not (J is TJSONObject) then Exit;  // dl:ok is-not-operator@0c27 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner -not (... -is ...) condition; same truth table
    var Cs: TJSONValue:= TJSONObject(J).GetValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [(if C is TJSONObject then TJSONObject(C).GetValue('name').Value else C.Value)];
    var Rs: TJSONValue:= TJSONObject(J).GetValue('rows');
    if Rs is TJSONArray then
      for var Rw: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if Rw is TJSONArray then
          for var V: TJSONValue in TJSONArray(Rw) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TH2.CompareDb(const pWork, pA, pB: string): TH2Diff;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\measure\index_db_diff.ps1'), pA, pB], pWork);
  Result.Code:= R.ExitCode;
  Result.Same:= R.ExitCode = 0;
  Result.Text:= '';
  var N: Integer:= 0;
  for var L: string in Lines(R.Both) do
    if (N < TellMax) and TRegEx.IsMatch(L, TellPattern) then
    begin
      Result.Text:= Result.Text + L + #10;
      Inc(N);
    end;
  if (R.ExitCode <> 0) and (R.ExitCode <> 1) then Result.Text:= 'index_db_diff exit ' + IntToStr(R.ExitCode) + ' -- NOT a comparison' + #10 + Result.Text;
end;

class function TH2.UpToDate(const pOut: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'skipped (\d+) up-to-date');
  if M.Success then Exit(StrToInt(M.Groups[1].Value));
  Result:= (if TRegEx.IsMatch(pOut, 'Done\. Files:') then 0 else -1);
end;

class procedure TH2.RemoveDb(const pDb: string);
begin
  for var S: string in ['', '-wal', '-shm'] do
    if TFile.Exists(pDb + S) then TFile.Delete(pDb + S);  // dl:ok stat-gated-destructive@8f8d -- REVIEWED 2026-12-09 DTEST4F: deletes the twin own scratch DB files; a failed stat only leaves a stale scratch file
end;

class procedure TH2.CopyDb(const pFrom, pTo: string);
begin
  RemoveDb(pTo);
  TFile.Copy(pFrom, pTo);
end;

/// <summary>Splits a script on ';' outside single-quoted string literals; a doubled quote inside a literal is an escaped quote (it toggles twice, so the literal state is kept).</summary>
function SplitStatements(const pSql: string): TArray<string>;
begin
  Result:= nil;
  var InLit: Boolean:= False;
  var Start: Integer:= 1;
  for var I: Integer:= 1 to Length(pSql) do
    if pSql[I] = '''' then
      InLit:= not InLit
    else if (pSql[I] = ';') and not InLit then
    begin
      Result:= Result + [Copy(pSql, Start, I - Start)];
      Start:= I + 1;
    end;
  Result:= Result + [Copy(pSql, Start, MaxInt)];
end;

class function TH2.Exec(const pDb, pSql: string): Integer;
begin
  Result:= 0;
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    for var S: string in SplitStatements(pSql) do
      if S.Trim <> '' then Result:= C.ExecSQL(S);
  finally
    C.Free;
  end;
end;

class function TH2.Scalar(const pDb, pSql: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var V: Variant:= C.ExecSQLScalar(pSql);
    Result:= (if VarIsNull(V) or VarIsEmpty(V) then '' else VarToStr(V));
  finally
    C.Free;
  end;
end;

class function TH2.TableCols(const pDb, pTable: string): TArray<string>;
begin
  Result:= nil;
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open('PRAGMA table_info(' + pTable + ')');  // dl:ok path-traversal@ee7a -- REVIEWED 2026-12-09 DTEST4F: the table name is a constant of the calling twin, no user input
      while not Q.Eof do
      begin
        Result:= Result + [Q.FieldByName('name').AsString];  // dl:ok field-by-name-in-loop@34de -- REVIEWED 2026-12-09 DTEST4F: one column per row of a PRAGMA result of a few dozen rows
        Q.Next;
      end;
    finally
      Q.Free;
    end;
  finally
    C.Free;
  end;
end;

end.
