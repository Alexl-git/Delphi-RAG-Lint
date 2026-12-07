unit DLT.T4ds1.Common;

/// <summary>Shared helpers of the t4ds1 twins (DTEST4D slice 1, 1.69): spawned-engine SQL with --limit 0, a hand SQLite writer (the engine's sql verb is read-only), the runners' "sql rows to hashtables" accessors, and a spawn that merges stdout and stderr like the runners' 2&gt;&amp;1.</summary>
/// <remarks>Builds on DLT.T3s1.Common (TT3: spawned engine, hermetic copy, findings) and DLT.TwinKit. Scratch folders come from TC4Fx (deleted at the end of the fixture). No dcc, no real DB.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Static helpers shared by the t4ds1 twins.</summary>
  TT4 = class
  public
    /// <summary>Spawns `sql --query --db --json --limit 0` and maps the positional rows onto the column names (JSON null becomes an empty cell).</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The rows; empty when the output is not JSON.</returns>
    class function Q(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;
    /// <summary>First cell of the first row, or '' when there is none.</summary>
    /// <param name="pFx">The scratch folder.</param>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The cell text.</returns>
    class function One(pFx: TC4Fx; const pDb, pQuery: string): string;
    /// <summary>Spawns the engine and returns exit code plus stdout and stderr merged (the runners' Run with 2&gt;&amp;1).</summary>
    /// <param name="pFx">The scratch folder (the cwd).</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    class function Run(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
    /// <summary>Runs SQL on a DB file through the engine's own sqlite3.dll (sqlite3_open_v2 read-write, sqlite3_exec).</summary>
    /// <param name="pDb">The DB file.</param>
    /// <param name="pSql">The statement(s).</param>
    /// <returns>The sqlite result code (0 = ok); 9999 when the dll cannot be loaded.</returns>
    class function Exec(const pDb, pSql: string): Integer;
    /// <summary>Whether a text contains every needle (ordinal, case-sensitive).</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pNeedles">The needles.</param>
    /// <returns>True when all are present.</returns>
    class function HasAll(const pText: string; const pNeedles: array of string): Boolean;
    /// <summary>Reads a fixture of this area (tests\dltester\areas\t4ds1\fixtures\&lt;pSub&gt;) as ASCII text.</summary>
    /// <param name="pSub">Path below fixtures.</param>
    /// <returns>The text.</returns>
    class function Fix(const pSub: string): string;
    /// <summary>Parses the first JSON value found in a text (from the first [ or {).</summary>
    /// <param name="pText">The engine output.</param>
    /// <returns>The value (caller frees), or nil when there is none or it does not parse.</returns>
    class function Parse(const pText: string): TJSONValue;
    /// <summary>The string form of a JSON path value, or empty when absent.</summary>
    /// <param name="pObj">The object.</param>
    /// <param name="pPath">Dotted path as TJSONValue.FindValue takes it.</param>
    /// <returns>The value text.</returns>
    class function Js(pObj: TJSONValue; const pPath: string): string;
    /// <summary>Indexes the fixture's src folder into a scratch DB (no library) and records the "fixture indexed" check.</summary>
    /// <param name="pFx">The scratch folder holding src.</param>
    /// <param name="pDbName">File name of the scratch DB.</param>
    /// <param name="pRec">The recorder that receives the check.</param>
    /// <returns>The DB path.</returns>
    class function IndexFixture(pFx: TC4Fx; const pDbName: string; pRec: TC4Rec): string;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common;

type
  TOpenV2 = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TExecFn = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; out pErr: Pointer): Integer; cdecl;
  TCloseFn = function(pDb: Pointer): Integer; cdecl;

const
  SQLITE_OPEN_READWRITE = 2;
  RC_NO_DLL = 9999;

class function TT4.Q(pFx: TC4Fx; const pDb, pQuery: string): TTwinRows;  // dl:ok duplicate-code@9c0e -- REVIEWED 2026-12-06 DTEST4D: TT4.Q is the same sql-to-rows mapper as the t3s9 and t3s1 Common units; each DTEST area keeps its own Common so an area can be dropped alone
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var Txt: string:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', pDb, '--json', '--limit', '0']).StdOut;  // dl:ok duplicate-code@f021 -- REVIEWED 2026-12-06 DTEST4D: same spawn-and-map block as the t3s1 Common unit; each DTEST area keeps its own Common so an area can be dropped alone
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J = nil then
      Exit;
    var Cs: TJSONValue:= J.FindValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [C4Str(C, 'name')];
    var Rs: TJSONValue:= J.FindValue('rows');
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
      begin
        var Row: TArray<string>:= nil;
        if R is TJSONArray then
          for var V: TJSONValue in TJSONArray(R) do
            Row:= Row + [(if V is TJSONNull then '' else V.Value)];
        Result.Rows:= Result.Rows + [Row];
      end;
  finally
    J.Free;
  end;
end;

class function TT4.One(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var R: TTwinRows:= Q(pFx, pDb, pQuery);
  Result:= (if (R.Count > 0) and (Length(R.Rows[0]) > 0) then R.Rows[0][0] else '');
end;

class function TT4.Run(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs);
end;

class function TT4.Exec(const pDb, pSql: string): Integer;
begin
  var Dll: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'sqlite3.dll');
  var Lib: HMODULE:= LoadLibrary(PChar(Dll));
  if Lib = 0 then
    Exit(RC_NO_DLL);
  try
    var Open: TOpenV2:= GetProcAddress(Lib, 'sqlite3_open_v2');
    var Ex: TExecFn:= GetProcAddress(Lib, 'sqlite3_exec');
    var Cl: TCloseFn:= GetProcAddress(Lib, 'sqlite3_close');
    var Db: Pointer:= nil;
    var Err: Pointer:= nil;
    Result:= Open(PAnsiChar(UTF8String(pDb)), Db, SQLITE_OPEN_READWRITE, nil);
    if Result <> 0 then
      Exit;
    try
      Result:= Ex(Db, PAnsiChar(UTF8String(pSql)), nil, nil, Err);
    finally
      Cl(Db);
    end;
  finally
    FreeLibrary(Lib);
  end;
end;

class function TT4.HasAll(const pText: string; const pNeedles: array of string): Boolean;
begin
  Result:= True;
  for var N: string in pNeedles do
    if not pText.Contains(N) then
      Exit(False);
end;

class function TT4.Fix(const pSub: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4ds1\fixtures\' + pSub), TEncoding.ASCII);
end;

class function TT4.Parse(const pText: string): TJSONValue;
begin
  var B: Integer:= pText.Length;
  for var I: Integer:= 0 to pText.Length - 1 do
    if (pText.Chars[I] = '[') or (pText.Chars[I] = '{') then
    begin
      B:= I;
      Break;
    end;
  Result:= (if B < pText.Length then TJSONObject.ParseJSONValue(pText.Substring(B)) else nil);
end;

class function TT4.Js(pObj: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pObj = nil then
    Exit;
  var V: TJSONValue:= pObj.FindValue(pPath);
  if (V <> nil) and (V is not TJSONNull) then
    Result:= V.Value;
end;

class function TT4.IndexFixture(pFx: TC4Fx; const pDbName: string; pRec: TC4Rec): string;
begin
  Result:= pFx.P(pDbName);
  var Ix: TDLProcResult:= TT3.Go(pFx, ['index', pFx.P('src'), '--db', Result, '--library-db', 'none']);
  pRec.Add('fixture indexed', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
end;

end.
