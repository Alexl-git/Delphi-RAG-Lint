unit DLT.T4fs14.Common;

/// <summary>Shared helpers of the t4fs14 twins (DTEST4F slice 14, 1.68/1.69): read and write a SCRATCH index database with FireDAC SQLite, the twin of the runners' DlSqlite.ps1 / SqliteHelper.ps1 (the engine's own sqlite3.dll).</summary>
/// <remarks>Every path given must be a scratch database (TT4fDb.Guard refuses a real one). Each call opens and closes its own connection; no connection outlives a call, so the engine can open the file next. Category t4fs14.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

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

implementation

uses
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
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

end.
