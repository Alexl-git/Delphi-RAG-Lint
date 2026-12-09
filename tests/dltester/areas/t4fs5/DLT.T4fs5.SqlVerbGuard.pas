unit DLT.T4fs5.SqlVerbGuard;

/// <summary>Twin of run_sql_verb_guard.ps1: `drag-lint sql` answers real questions (positive controls first: SELECT, JOIN / GROUP BY, RECURSIVE CTE, FTS5 MATCH) and refuses everything that is not a read BY NAME (ATTACH, DETACH, PRAGMA, DELETE, INSERT, UPDATE, DDL, load_extension), enforces one statement without a naive semicolon scan, caps rows and time (and says so), emits a typed sql/1 JSON document, never creates a missing database and never changes the data it reads.</summary>
/// <remarks>39 checks as the runner (1:1, the per-denial and per-pragma loops expanded). The runner reads the repo's own self-index (src\cli\_D-RAG); the twin never touches a real database: it indexes the worktree's src\query (33 units, about 6000 symbols and 44000 refs, a real-source index of the same shape) into a scratch DB, so the cartesian-join time cap, string_fts and the symbol-count floor are real. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_verb_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5SqlVerbGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SqlVerbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  FingerprintSql = 'SELECT (SELECT COUNT(*) FROM symbols) || ''/'' || (SELECT COUNT(*) FROM refs) || ''/'' || (SELECT COUNT(*) FROM files) || ''/'' || ' +
    '(SELECT COALESCE(SUM(LENGTH(name)), 0) FROM symbols) || ''/'' || (SELECT COUNT(*) FROM sqlite_master) AS fingerprint';
  Denials: array[0..8, 0..2] of string = (
    ('ATTACH', 'ATTACH DATABASE ''other.sqlite'' AS other', 'ATTACH is not permitted'),
    ('DETACH', 'DETACH DATABASE other', 'is not permitted'),
    ('PRAGMA', 'PRAGMA journal_mode', 'PRAGMA is not permitted'),
    ('DELETE', 'DELETE FROM symbols', 'DELETE is not permitted'),
    ('INSERT', 'INSERT INTO symbols (name) VALUES (''x'')', 'INSERT is not permitted'),
    ('UPDATE', 'UPDATE symbols SET name = ''x''', 'UPDATE is not permitted'),
    ('CREATE TABLE', 'CREATE TABLE zz (a INTEGER)', 'INSERT is not permitted (sqlite_master)'),
    ('DROP TABLE', 'DROP TABLE symbols', 'DELETE is not permitted (sqlite_master)'),
    ('load_extension', 'SELECT load_extension(''evil.dll'')', 'load_extension'));
  UserPragmas: array[0..2] of string = ('PRAGMA data_version', 'PRAGMA journal_mode', 'PRAGMA data_version = 5');

function FirstLine(const pText: string): string;
begin
  var L: TArray<string>:= pText.Split([#10]);
  Result:= if Length(L) > 0 then L[0].Trim else '';
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine]);
end;

function ParseObj(const pText: string): TJSONObject;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if V is TJSONObject then Exit(TJSONObject(V));
  V.Free;
  Result:= nil;
end;

procedure TDLT4fs5SqlVerbGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-sqlverb');
  try
    var Db: string:= TT4fDb.Guard(Fx.P('sqlverb.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', TDLPaths.Repo('src\query'), '--db', Db, '--quiet']);
    Assert.AreEqual(0, Idx.ExitCode, 'FATAL: the scratch index did not build: ' + Idx.Both);
    var Sql: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['sql'];
        A:= A + pArgs + ['--db', Db];
        Result:= TT3.Go(Fx, A);
      end;
    var Fingerprint: TFunc<string>:= function: string
      begin
        var F: TDLProcResult:= Sql(['--query', FingerprintSql]);
        if F.ExitCode <> 0 then Exit('ERROR(' + IntToStr(F.ExitCode) + '): ' + F.StdErr.Trim);
        var M: TMatch:= TRegEx.Match(F.StdOut, '^\s*(\d+(?:/\d+){4})\s*$', [roMultiLine]);
        Result:= if M.Success then M.Groups[1].Value else 'UNPARSED: ' + F.StdOut;
      end;
    var FpBefore: string:= Fingerprint();

    // check 1 -- the happy path actually works
    var R: TDLProcResult:= Sql(['--query', 'SELECT COUNT(*) AS n FROM symbols']);
    FRec.Add('a real SELECT exits 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    var M: TMatch:= TRegEx.Match(R.StdOut, '^\s*(\d+)\s*$', [roMultiLine]);
    var SymCount: Integer:= if M.Success then StrToIntDef(M.Groups[1].Value, 0) else 0;
    FRec.Add('it returns a row with a plausible symbol count', SymCount > 100, 'symbols = ' + IntToStr(SymCount));  // dl:ok magic-literal@0252 -- REVIEWED 2026-12-08 TB: the runner's own plausibility floor
    FRec.Add('it reports a row count footer', Rx(R.StdOut, '1 row\(s\) in \d+ ms'));
    R:= Sql(['--query', 'SELECT f.path, COUNT(s.id) AS n FROM files f JOIN symbols s ON s.file_id = f.id GROUP BY f.path ORDER BY n DESC', '--limit', '3']);
    FRec.Add('a GROUP BY / JOIN query works', (R.ExitCode = 0) and Rx(R.StdOut, '\.pas'), 'exit ' + IntToStr(R.ExitCode));
    R:= Sql(['--query', 'WITH RECURSIVE c(x) AS (SELECT 1 UNION ALL SELECT x+1 FROM c WHERE x < 5) SELECT x FROM c']);
    FRec.Add('a RECURSIVE CTE works (SQLITE_RECURSIVE is allowed)', (R.ExitCode = 0) and Rx(R.StdOut, '5 row\(s\)'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);

    // check 2 -- the authorizer refuses everything that is not a read, BY NAME
    for var I: Integer:= Low(Denials) to High(Denials) do
    begin
      R:= Sql(['--query', Denials[I, 1]]);
      FRec.Add(Denials[I, 0] + ' is refused, and the message names it',
        (R.ExitCode = 1) and R.StdErr.Contains(Denials[I, 2]) and Rx(R.StdErr, 'refused'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + FirstLine(R.StdErr));
    end;

    // check 2b -- FTS5 MATCH works, a user-written pragma stays refused
    R:= Sql(['--query', 'SELECT rowid FROM string_fts WHERE string_fts MATCH ''a OR the OR e'' LIMIT 3']);
    FRec.Add('FTS5 MATCH returns rows (positive control)', (R.ExitCode = 0) and Rx(R.StdOut, '[1-3] row\(s\)'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + FirstLine(R.StdErr));
    for var P: string in UserPragmas do
    begin
      R:= Sql(['--query', P]);
      FRec.Add('user-written ''' + P + ''' is still refused', (R.ExitCode = 1) and Rx(R.StdErr, 'PRAGMA is not permitted'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + FirstLine(R.StdErr));
    end;
    R:= Sql(['--query', 'INSERT INTO string_fts(text) VALUES (''x'')']);
    FRec.Add('an INSERT into the FTS table is still refused', (R.ExitCode = 1) and Rx(R.StdErr, 'refused'), 'exit ' + IntToStr(R.ExitCode));

    // check 3 -- one statement, and the scanner is not a naive semicolon search
    R:= Sql(['--query', 'SELECT 1; DROP TABLE symbols']);
    FRec.Add('a second statement is rejected as a usage error', (R.ExitCode = 2) and Rx(R.StdErr, 'more than one statement'), 'exit ' + IntToStr(R.ExitCode));
    R:= Sql(['--query', 'SELECT ''a;b'' AS s']);
    FRec.Add('a semicolon INSIDE a string literal is not a second statement', (R.ExitCode = 0) and Rx(R.StdOut, 'a;b'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    R:= Sql(['--query', 'SELECT 1 AS one;']);
    FRec.Add('a single trailing semicolon is allowed', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    R:= Sql(['--query', '   ;  ']);
    FRec.Add('an empty query is rejected rather than answered with no rows', (R.ExitCode = 2) and Rx(R.StdErr, 'empty'), 'exit ' + IntToStr(R.ExitCode));

    // check 4 -- the caps, and the RecsMax/LIMIT regression
    R:= Sql(['--query', 'SELECT id FROM files ORDER BY id LIMIT 2']);
    FRec.Add('a user-supplied LIMIT is not mangled by the fetch options', (R.ExitCode = 0) and Rx(R.StdOut, '2 row\(s\)'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    R:= Sql(['--query', 'SELECT id FROM files ORDER BY id', '--limit', '3']);
    FRec.Add('the row cap truncates at --limit', (R.ExitCode = 0) and Rx(R.StdOut, '3 row\(s\)'), 'exit ' + IntToStr(R.ExitCode));
    FRec.Add('and SAYS SO -- a silent cap reads as the whole answer', Rx(R.StdOut, 'ROW CAP REACHED'));
    R:= Sql(['--query', 'SELECT id FROM files ORDER BY id LIMIT 3', '--limit', '3']);
    FRec.Add('no cap banner when the result exactly fits', (R.ExitCode = 0) and not Rx(R.StdOut, 'ROW CAP REACHED'), 'exit ' + IntToStr(R.ExitCode));
    R:= Sql(['--query', 'SELECT COUNT(*) FROM refs a, refs b, refs c', '--timeout-ms', '600']);
    FRec.Add('a cartesian join is interrupted by the time cap', (R.ExitCode = 2) and Rx(R.StdErr, 'time cap'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.StdErr.Trim);
    FRec.Add('the time cap does NOT report itself as a read-only refusal', not Rx(R.StdErr, 'is read-only'), R.StdErr.Trim);

    // check 5 -- JSON is a clean document on stdout, with types preserved
    R:= Sql(['--query', 'SELECT 1 AS one', '--json']);
    var Obj: TJSONObject:= ParseObj(R.StdOut);
    try
      FRec.Add('stdout is ONE valid JSON document (the banner is on stderr)', Obj <> nil, R.StdOut);
      var Schema: string:= '';
      var Cols: TJSONArray:= nil;
      var Rows: TJSONArray:= nil;
      var Trunc: TJSONValue:= nil;
      if Obj <> nil then
      begin
        if Obj.GetValue('schema') <> nil then Schema:= Obj.GetValue('schema').Value;
        Cols:= Obj.GetValue('columns') as TJSONArray;
        Rows:= Obj.GetValue('rows') as TJSONArray;
        Trunc:= Obj.GetValue('truncated');
      end;
      FRec.Add('it declares the stable schema sql/1', Schema = 'sql/1', 'got ' + Schema);
      FRec.Add('columns are named', (Cols <> nil) and (Cols.Count = 1) and ((Cols.Items[0] as TJSONObject).GetValue('name').Value = 'one'));
      var Cell: TJSONValue:= nil;
      if (Rows <> nil) and (Rows.Count > 0) then Cell:= (Rows.Items[0] as TJSONArray).Items[0];
      FRec.Add('a numeric cell stays a JSON number, not a string', Cell is TJSONNumber, if Cell <> nil then Cell.ClassName else 'no cell');
      FRec.Add('truncated is reported explicitly', (Trunc is TJSONBool) and not TJSONBool(Trunc).AsBoolean);
    finally
      Obj.Free;
    end;
    R:= Sql(['--query', 'SELECT NULL AS n', '--json']);
    Obj:= ParseObj(R.StdOut);
    try
      var NullOk: Boolean:= False;
      if Obj <> nil then
      begin
        var Rows2: TJSONArray:= Obj.GetValue('rows') as TJSONArray;
        NullOk:= (Rows2 <> nil) and (Rows2.Count > 0) and ((Rows2.Items[0] as TJSONArray).Items[0] is TJSONNull);
      end;
      FRec.Add('a NULL cell is JSON null, not the string "NULL"', NullOk);
    finally
      Obj.Free;
    end;

    // check 6 -- it never creates a database, and never mutates one
    var Ghost: string:= Fx.P('no-such-index.sqlite');
    R:= TT3.Go(Fx, ['sql', '--query', 'SELECT 1', '--db', TT4fDb.Guard(Ghost)]);
    FRec.Add('a missing --db is a usage error', (R.ExitCode = 2) and Rx(R.StdErr, 'does not exist') and Rx(R.StdErr, '#1 of 1') and Rx(R.StdErr, 'no-such-index\.sqlite'),
      'exit ' + IntToStr(R.ExitCode) + '; stderr: ' + R.StdErr);
    FRec.Add('and it did NOT create the file it was pointed at', not TFile.Exists(Ghost), Ghost);
    FRec.Add('the data fingerprint was actually read', TRegEx.IsMatch(FpBefore, '^\d+(/\d+){4}$'), 'before = ' + FpBefore);
    var FpAfter: string:= Fingerprint();
    FRec.Add('the index DATA is unchanged after every query above', FpBefore = FpAfter, 'before ' + FpBefore + ' / after ' + FpAfter);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5SqlVerbGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5SqlVerbGuardTest.T1SqlVerbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlVerbCheck', ['a real SELECT exits 0', 'it returns a row with a plausible symbol count', 'it reports a row count footer', 'a GROUP BY / JOIN query works',
    'a RECURSIVE CTE works (SQLITE_RECURSIVE is allowed)', 'ATTACH is refused, and the message names it', 'DETACH is refused, and the message names it',
    'PRAGMA is refused, and the message names it', 'DELETE is refused, and the message names it', 'INSERT is refused, and the message names it', 'UPDATE is refused, and the message names it',
    'CREATE TABLE is refused, and the message names it', 'DROP TABLE is refused, and the message names it', 'load_extension is refused, and the message names it',
    'FTS5 MATCH returns rows (positive control)', 'user-written ''PRAGMA data_version'' is still refused', 'user-written ''PRAGMA journal_mode'' is still refused',
    'user-written ''PRAGMA data_version = 5'' is still refused', 'an INSERT into the FTS table is still refused', 'a second statement is rejected as a usage error',
    'a semicolon INSIDE a string literal is not a second statement', 'a single trailing semicolon is allowed', 'an empty query is rejected rather than answered with no rows',
    'a user-supplied LIMIT is not mangled by the fetch options', 'the row cap truncates at --limit', 'and SAYS SO -- a silent cap reads as the whole answer',
    'no cap banner when the result exactly fits', 'a cartesian join is interrupted by the time cap', 'the time cap does NOT report itself as a read-only refusal',
    'stdout is ONE valid JSON document (the banner is on stderr)', 'it declares the stable schema sql/1', 'columns are named', 'a numeric cell stays a JSON number, not a string',
    'truncated is reported explicitly', 'a NULL cell is JSON null, not the string "NULL"', 'a missing --db is a usage error', 'and it did NOT create the file it was pointed at',
    'the data fingerprint was actually read', 'the index DATA is unchanged after every query above']);
  TDUnitX.RegisterTestFixture(TDLT4fs5SqlVerbGuardTest);

end.
