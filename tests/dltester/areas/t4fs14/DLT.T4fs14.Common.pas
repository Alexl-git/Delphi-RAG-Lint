unit DLT.T4fs14.Common;

/// <summary>Shared helpers of the t4fs14 twins (DTEST4F slice 14, 1.68/1.69): TT14Db reads and writes a SCRATCH index database with FireDAC SQLite (the twin of the runners' DlSqlite.ps1 / SqliteHelper.ps1); TT14 holds the PowerShell-style regex match, the runners' sql-json read and index helpers.</summary>
/// <remarks>Every database path goes through TT4fDb.Guard (a real DB is refused). TT14Db opens and closes its own connection per call, so the engine can open the file next. TT14 is built on DLT.T3s1.Common (TT3: spawned private engine); scratch folders come from TC4Fx. Category t4fs14.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Static scratch-database access for the t4fs14 twins.</summary>
  TT14Db = class
  public
    /// <summary>Runs one SELECT and returns every row as text (NULL becomes an empty string).</summary>
    /// <param name="pDb">Scratch database file.</param>
    /// <param name="pSql">The query.</param>
    /// <returns>Rows of column texts; empty when no row.</returns>
    /// <exception cref="Exception">Raised when the database cannot be opened or the query fails.</exception>
    class function Rows(const pDb, pSql: string): TArray<TArray<string>>;
    /// <summary>Runs one SELECT and returns the first column of the first row.</summary>
    /// <param name="pDb">Scratch database file.</param>
    /// <param name="pSql">The query.</param>
    /// <param name="pFound">Out: False when the query returned no row.</param>
    /// <returns>The text of the value (empty for NULL or no row).</returns>
    class function Scalar(const pDb, pSql: string; out pFound: Boolean): string;
    /// <summary>Executes statements in order inside one transaction on a scratch database (the file is created when absent).</summary>
    /// <param name="pDb">Scratch database file.</param>
    /// <param name="pStatements">The statements, without trailing semicolon.</param>
    /// <exception cref="Exception">Raised on the first failing statement; the transaction is rolled back.</exception>
    class procedure Exec(const pDb: string; const pStatements: TArray<string>);
    /// <summary>Quotes a text as a SQL literal.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The quoted literal.</returns>
    class function Q(const pText: string): string;
  end;

  /// <summary>Static helpers shared by the t4fs14 twins.</summary>
  TT14 = class
  public
    /// <summary>PowerShell -match: a case-INSENSITIVE regex search (.NET and PCRE agree on the patterns the runners use).</summary>
    /// <param name="pText">The text searched.</param>
    /// <param name="pPattern">The regex.</param>
    /// <returns>True when the pattern matches anywhere.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Spawns `sql --query --db --json` and returns STDOUT only (the runners drop stderr with 2&gt;$null).</summary>
    /// <param name="pFx">Scratch folder (the cwd).</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQuery">The SELECT.</param>
    /// <returns>The JSON text.</returns>
    class function Sql(pFx: TC4Fx; const pDb, pQuery: string): string;
    /// <summary>Spawns `index &lt;pRoot&gt; --db &lt;pDb&gt;` plus extra arguments and returns the merged output (the runners' 2&gt;&amp;1).</summary>
    /// <param name="pFx">Scratch folder (the cwd).</param>
    /// <param name="pRoot">Index root (absolute or relative to the cwd).</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pExtra">Extra arguments (e.g. --quiet).</param>
    /// <returns>The process result.</returns>
    class function Idx(pFx: TC4Fx; const pRoot, pDb: string; const pExtra: array of string): TDLProcResult;
    /// <summary>The number of per-file progress lines (" -&gt; N symbols") of an index output: the files parsed by that run.</summary>
    /// <param name="pOut">The index output.</param>
    /// <returns>The count.</returns>
    class function Parsed(const pOut: string): Integer;
  end;

implementation

uses
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;

function OpenConn(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.DriverName:= 'SQLite';
    Result.Params.Values['Database']:= TT4fDb.Guard(pDb);
    Result.LoginPrompt:= False;
    Result.Open;  // dl:ok dataset-open-without-close@f8d5 -- REVIEWED 2026-12-09 DTEST4F: the query is freed in the finally block, which closes it
  except
    Result.Free;
    raise;
  end;
end;

class function TT14Db.Rows(const pDb, pSql: string): TArray<TArray<string>>;
begin
  var C: TFDConnection:= OpenConn(pDb);
  try
    var Qry: TFDQuery:= TFDQuery.Create(nil);
    try
      Qry.Connection:= C;
      Qry.Open(pSql);
      var Acc: TList<TArray<string>>:= TList<TArray<string>>.Create;
      try
        while not Qry.Eof do
        begin
          var Row: TArray<string>:= nil;
          SetLength(Row, Qry.FieldCount);
          for var I: Integer:= 0 to Qry.FieldCount - 1 do Row[I]:= Qry.Fields[I].AsString;
          Acc.Add(Row);
          Qry.Next;
        end;
        Result:= Acc.ToArray;
      finally
        Acc.Free;
      end;
    finally
      Qry.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

class function TT14Db.Scalar(const pDb, pSql: string; out pFound: Boolean): string;  // dl:ok boolean-flag-parameter@c9d4 -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner switch (-Text / found flag)
begin
  var R: TArray<TArray<string>>:= Rows(pDb, pSql);
  pFound:= Length(R) > 0;
  if pFound then Result:= R[0][0] else Result:= '';  // dl:ok ifthen-to-if-expression@2264 -- REVIEWED 2026-12-09 DTEST4F: guard-style assignment kept as in the helper, no behaviour difference
end;

class procedure TT14Db.Exec(const pDb: string; const pStatements: TArray<string>);
begin
  var C: TFDConnection:= OpenConn(pDb);
  try
    C.StartTransaction;
    try
      for var S: string in pStatements do C.ExecSQL(S);
      C.Commit;
    except
      C.Rollback;
      raise;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

class function TT14Db.Q(const pText: string): string;
begin
  Result:= '''' + pText.Replace('''', '''''') + '''';
end;

class function TT14.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT14.Sql(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  Result:= TT3.Go(pFx, ['sql', '--query', pQuery, '--db', TT4fDb.Guard(pDb), '--json']).StdOut;
end;

class function TT14.Idx(pFx: TC4Fx; const pRoot, pDb: string; const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['index', pRoot, '--db', TT4fDb.Guard(pDb)];
  for var A: string in pExtra do Args:= Args + [A];
  Result:= TT3.Go(pFx, Args);
end;

class function TT14.Parsed(const pOut: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, ' -> \d+ symbols', [roIgnoreCase]) then Inc(Result);
end;

end.
