unit DLT.T4fs9.ReadonlyVerbs;

/// <summary>Twin of run_readonly_verbs.ps1: read-looking verbs (outline, query, surface, context, dump-refs, lint-all, lint-project, rename / safe-delete / exceptions-sync dry) must not mutate the index -- md5, trigger count, header byte 18 (WAL) unchanged, exit codes asserted, no -wal/-shm left behind and a dead writer's -wal folded into the main file by the reader that closes last; genuine writers (import-log, index, migrate-dbs) keep or restore WAL; a v12-shaped DB gets an actionable stale-schema message, not a field error; a real write moves the md5 sentinel.</summary>
/// <remarks>Twin of run_readonly_verbs.ps1. 90 checks as the runner (1:1: the five fixture checks, the 11 read verbs x 5 probes expanded, the 2 missing-db verbs x 2 expanded, the D24 / R16 / R21 / v12 / positive-control arms, same conditions and order). The runner reads and writes the SQLite files through the engine's sqlite3.dll by P/Invoke; the twin binds the same sqlite3.dll dynamically (TT4fSqlite for exec / scalar on scratch DBs). The runner's dead writer is a child pwsh that commits one row with autocheckpoint off and is killed without closing; the twin makes the same on-disk state in-process: a writer connection (autocheckpoint 0, CREATE TABLE + INSERT, never checkpointed) is snapshotted file by file (main + -wal + -shm, shared read) into the index under test and only then closed, which leaves exactly what a killed process leaves (committed pages only in the -wal, a stale -shm, no live connection). Every DB is a scratch DB in a TC4Fx folder; no real DB is read. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_readonly_verbs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9ReadonlyVerbsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReadonlyCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Sqlite,
  DLT.T4f.Common;

type
  TOpenV2 = function(pFile: PAnsiChar; var pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TExecFn = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; var pErr: PAnsiChar): Integer; cdecl;
  TCloseFn = function(pDb: Pointer): Integer; cdecl;

  /// <summary>A kept-open connection of the dead-writer arm.</summary>
  TWriterConn = record
    Db: Pointer;
  end;

  TVerb = record
    Label_: string;
    Args: TArray<string>;
  end;

const
  FixtureSource = 'unit Fixture;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFoo = class'#13#10'  private'#13#10'    FLast: string;'#13#10'  public'#13#10'    function Greet: string;'#13#10 +
    '    procedure DoWork;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'function TFoo.Greet: string;'#13#10'begin'#13#10'  Result := ''hello world from fixture'';'#13#10'end;'#13#10#13#10 +
    'procedure TFoo.DoWork;'#13#10'begin'#13#10'  if FLast = '''' then FLast := Greet;'#13#10'end;'#13#10#13#10'end.';
  V12Sql = 'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);'#13#10 +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''12'');'#13#10 +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE,'#13#10'  mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL,'#13#10'  parsed_at INTEGER NOT NULL, language TEXT NOT NULL);'#13#10 +
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY,'#13#10'  file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,'#13#10 +
    '  parent_id INTEGER REFERENCES symbols(id) ON DELETE CASCADE,'#13#10'  kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL,'#13#10 +
    '  signature TEXT, modifiers TEXT, section TEXT, heritage TEXT,'#13#10'  is_virtual INTEGER, start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,'#13#10 +
    '  end_line INTEGER NOT NULL, end_col INTEGER NOT NULL,'#13#10'  impl_start_line INTEGER, impl_end_line INTEGER);'#13#10 +
    'CREATE TABLE refs (id INTEGER PRIMARY KEY,'#13#10'  symbol_id INTEGER REFERENCES symbols(id) ON DELETE SET NULL,'#13#10 +
    '  file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,'#13#10'  kind TEXT NOT NULL, name_text TEXT NOT NULL,'#13#10 +
    '  start_line INTEGER NOT NULL, start_col INTEGER NOT NULL,'#13#10'  end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);';
  TriggerSql = 'SELECT COUNT(*) FROM sqlite_master WHERE type=''trigger''';
  OpenReadWrite = 2;
  OpenCreate = 4;
  WalByte = 18;
  DetailLen = 200;
  SqlSnippetLen = 80;
  WalValue = 2;
  RollbackValue = 1;
  SettleShortMs = 100;
  SettleLongMs = 200;
  VerbLabels: array[0..10] of string = ('outline', 'query --name', 'query --text', 'surface', 'context', 'dump-refs', 'lint-all', 'lint-project',
    'rename --kind symbol (dry)', 'safe-delete (dry)', 'exceptions-sync (dry)');
  MissingLabels: array[0..1] of string = ('safe-delete', 'rename --kind symbol');

function Md5(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

function HeaderByte18(const pDb: string): Integer;
begin
  var S: TFileStream:= TFileStream.Create(pDb, fmOpenRead or fmShareDenyNone);
  try
    if S.Size <= WalByte then
      Exit(-1);  // no SQLite header (the index never wrote one): -1 matches no journal mode, so the check fails
    S.Position:= WalByte;
    var B: Byte:= 0;
    S.ReadBuffer(B, 1);
    Result:= B;
  finally
    S.Free;
  end;
end;

function Sidecars(const pDb: string): string;
begin
  Result:= '';
  for var Ext: string in ['-wal', '-shm'] do
    if TFile.Exists(pDb + Ext) then
      Result:= Result + (if Result = '' then '' else ',') + Ext;
end;

function TriggerCount(const pDb: string): string;
begin
  // A read-write connection on purpose: closing last it cleans up -wal/-shm like any ordinary client.
  Result:= TT4fSqlite.Scalar(pDb, TriggerSql).Trim;
end;

procedure CopyShared(const pFrom, pTo: string);
begin
  var Src: TFileStream:= TFileStream.Create(pFrom, fmOpenRead or fmShareDenyNone);
  try
    var Dst: TFileStream:= TFileStream.Create(pTo, fmCreate);
    try
      Dst.CopyFrom(Src, 0);
    finally
      Dst.Free;
    end;
  finally
    Src.Free;
  end;
end;

function SqliteProc(const pName: string): Pointer;
begin
  var Lib: HMODULE:= LoadLibrary(PChar(TDLPaths.ExeDir + '\sqlite3.dll'));
  Result:= (if Lib = 0 then nil else GetProcAddress(Lib, PAnsiChar(UTF8String(pName))));
  if Result = nil then
    raise EInOutError.Create('sqlite3.dll / ' + pName + ' not available beside ' + ParamStr(0));
end;

function OpenWriter(const pDb: string): TWriterConn;
begin
  TT4fDb.Guard(pDb);
  Result.Db:= nil;
  var Rc: Integer:= TOpenV2(SqliteProc('sqlite3_open_v2'))(PAnsiChar(UTF8String(pDb)), Result.Db, OpenReadWrite or OpenCreate, nil);
  if Rc <> 0 then
    raise EInOutError.CreateFmt('sqlite3_open_v2 %s: %d', [pDb, Rc]);
end;

procedure ExecOn(const pConn: TWriterConn; const pSql: string);
begin
  var Err: PAnsiChar:= nil;
  var Rc: Integer:= TExecFn(SqliteProc('sqlite3_exec'))(pConn.Db, PAnsiChar(UTF8String(pSql)), nil, nil, Err);
  if Rc <> 0 then
    raise EInOutError.CreateFmt('sqlite3_exec: %d in %s', [Rc, Copy(pSql, 1, SqlSnippetLen)]);
end;

procedure CloseWriter(const pConn: TWriterConn);
begin
  TCloseFn(SqliteProc('sqlite3_close'))(pConn.Db);
end;

function Verbs(const pPas, pDb, pLintOut, pExcCfg: string): TArray<TVerb>;
begin
  var A: TArray<TArray<string>>:= [
    ['outline', '--file', pPas, '--db', pDb],
    ['query', '--name', 'TFoo', '--db', pDb],
    ['query', '--text', 'hello world', '--db', pDb],
    ['surface', '--qname', 'Fixture.TFoo', '--db', pDb],
    ['context', '--task', 'modify Fixture.TFoo.Greet', '--db', pDb],
    ['dump-refs', pPas, '--db', pDb],
    ['lint-all', '--output', pLintOut, '--db', pDb, '--quiet'],
    ['lint-project', '--db', pDb],
    ['rename', '--kind', 'symbol', '--name', 'Fixture.TFoo.Greet', '--to', 'Salute', '--db', pDb, '--json'],
    ['safe-delete', '--name', 'Fixture.TFoo.DoWork', '--db', pDb, '--json'],
    ['exceptions-sync', '--db', pDb, '--config', pExcCfg, '--json']];
  Result:= nil;
  for var I: Integer:= 0 to High(A) do  // dl:ok index-possibly-out-of-range@c3ee -- REVIEWED 2026-12-09 DTEST4F: A (11 argument lists) and VerbLabels (11 labels) are parallel constants of the same length by construction
  begin
    var V: TVerb;
    V.Label_:= VerbLabels[I];
    V.Args:= A[I];
    Result:= Result + [V];
  end;
end;

procedure TDLT4fs9ReadonlyVerbsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-readonly');
  try
    var SrcDir: string:= Fx.P('src');
    var Pas: string:= Fx.P('src\Fixture.pas');
    Fx.Put('src\Fixture.pas', FixtureSource);
    // --- index it with the fresh exe (has FTS5 -> triggers exist) ---
    var Db: string:= TT4fDb.Guard(Fx.P('ro.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', SrcDir, '--db', Db]);
    FRec.Add('index fixture exits 0', Idx.ExitCode = 0, Copy(Idx.Both, 1, DetailLen));
    FRec.Add('db created', TFile.Exists(Db));
    FRec.Add('fixture index (a writer, closed last) leaves no -wal/-shm', Sidecars(Db) = '', 'sidecars=' + Sidecars(Db));
    var TrigBase: string:= TriggerCount(Db);
    FRec.Add('fixture has FTS5 sync triggers (>0)', StrToIntDef(TrigBase, 0) > 0, 'triggers=' + TrigBase);
    Sleep(SettleLongMs);
    var Md5Base: string:= Md5(Db);
    var B18Base: Integer:= HeaderByte18(Db);
    FRec.Add('fixture index is WAL (header byte 18 = 2)', B18Base = WalValue, 'byte18=' + IntToStr(B18Base));

    // Each verb is judged against the file as it was JUST BEFORE it ran.
    var ReadVerbUnchanged: TProc<string, TArray<string>>:= procedure(pLabel: string; pArgs: TArray<string>)
      begin
        var Before: string:= Md5(Db);
        var R: TDLProcResult:= TT3.Go(Fx, pArgs);
        FRec.Add(pLabel + ' exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
        // Sidecars FIRST: TriggerCount's connection, closing last, would clean up whatever the verb left.
        var Side: string:= Sidecars(Db);
        FRec.Add(pLabel + ' leaves no -wal/-shm (a reader that closes last cleans up)', Side = '', 'sidecars=' + Side);
        Sleep(SettleShortMs);
        var Now5: string:= Md5(Db);
        var Trig: string:= TriggerCount(Db);
        var B18: Integer:= HeaderByte18(Db);
        FRec.Add(pLabel + ' leaves md5 unchanged', Now5 = Before, 'was=' + Before + ' now=' + Now5);
        FRec.Add(pLabel + ' leaves trigger count intact', Trig = TrigBase, 'was=' + TrigBase + ' now=' + Trig);
        FRec.Add(pLabel + ' leaves header byte 18 (WAL)', (B18 = B18Base) and (B18 = WalValue), 'was=' + IntToStr(B18Base) + ' now=' + IntToStr(B18));
      end;
    // --- D24: verbs that only READ the index but opened it writable + Migrate ---
    var ExcCfg: string:= Fx.P('exc-on.json');
    Fx.Put('exc-on.json', '{ "exceptions": { } }');
    for var V: TVerb in Verbs(Pas, Db, Fx.P('lintall.txt'), ExcCfg) do
      ReadVerbUnchanged(V.Label_, V.Args);

    // A read-only open does not create a missing file: exit 2 "Database not found", not FATAL exit 3.
    var Missing: string:= Fx.P('no-such.sqlite');
    var MissArgs: TArray<TArray<string>>:= [['safe-delete', '--name', 'X', '--json'], ['rename', '--kind', 'symbol', '--name', 'X.Y', '--to', 'Z', '--json']];
    for var I: Integer:= 0 to High(MissArgs) do  // dl:ok index-possibly-out-of-range@6370 -- REVIEWED 2026-12-09 DTEST4F: MissArgs (2 argument lists) and MissingLabels (2 labels) are parallel constants of the same length by construction
    begin
      var MA: TArray<string>:= MissArgs[I];
      MA:= MA + ['--db', TT4fDb.Guard(Missing)];
      var Mo: TDLProcResult:= TT3.Go(Fx, MA);
      FRec.Add(MissingLabels[I] + ' with a missing --db exits 2 with ''Database not found''', (Mo.ExitCode = 2) and TRegEx.IsMatch(Mo.Both, 'Database not found', [roIgnoreCase]),
        'exit=' + IntToStr(Mo.ExitCode) + ' :: ' + Mo.Both);
      FRec.Add(MissingLabels[I] + ' with a missing --db does not create it', not TFile.Exists(Missing));
    end;

    // The dry verbs above must still ANSWER from the read-only store.
    var Rn: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'Fixture.TFoo.Greet', '--to', 'Salute', '--db', Db, '--json']).Both;
    FRec.Add('rename --kind symbol (dry) still computes its edits', TRegEx.IsMatch(Rn, '"new"\s*:\s*"Salute"', [roIgnoreCase]), Rn);

    // --- D24: genuine WRITERS must keep a WAL index WAL ---
    var ImpDb: string:= TT4fDb.Guard(Fx.P('imp.sqlite'));
    TFile.Copy(Db, ImpDb);
    var Log: string:= Fx.P('dcc.log');
    Fx.Put('dcc.log', Pas + '(82,3): Warning W1036: Variable ''X'' might not have been initialized [x.dproj]');
    var ImpOut: TDLProcResult:= TT3.Go(Fx, ['import-log', Log, '--db', ImpDb]);
    FRec.Add('import-log exits 0', ImpOut.ExitCode = 0, ImpOut.Both);
    FRec.Add('import-log imported the finding', TRegEx.IsMatch(ImpOut.Both, 'Imported 1 compiler finding', [roIgnoreCase]), ImpOut.Both);
    FRec.Add('import-log keeps the index WAL (header byte 18 = 2)', HeaderByte18(ImpDb) = WalValue, 'byte18=' + IntToStr(HeaderByte18(ImpDb)));
    FRec.Add('import-log leaves no rollback -journal file', not TFile.Exists(ImpDb + '-journal'));

    // A WRITER REQUESTS WAL (ruling R16): an index flipped to a rollback journal is healed by its next write.
    var RbDb: string:= TT4fDb.Guard(Fx.P('rollback.sqlite'));
    TFile.Copy(Db, RbDb);
    TT4fSqlite.Exec(RbDb, 'PRAGMA journal_mode=DELETE');
    FRec.Add('rollback fixture really is a rollback journal (byte 18 = 1)', HeaderByte18(RbDb) = RollbackValue, 'byte18=' + IntToStr(HeaderByte18(RbDb)));
    var RbOut: TDLProcResult:= TT3.Go(Fx, ['index', SrcDir, '--db', RbDb]);
    FRec.Add('incremental index of a rollback-journal index exits 0', RbOut.ExitCode = 0, RbOut.Both);
    FRec.Add('the writer converts it back to WAL (byte 18 = 2)', HeaderByte18(RbDb) = WalValue, 'byte18=' + IntToStr(HeaderByte18(RbDb)));

    // migrate-dbs --apply: the checkpoint probe before the move and the row count after it.
    var MProj: string:= Fx.P('mproj');
    var MOut: string:= Fx.P('mout');
    TDirectory.CreateDirectory(MProj);
    TDirectory.CreateDirectory(MOut);
    Fx.Put('mproj\App.dproj', '<Project/>');
    Fx.Put('mproj\App.pas', 'unit App;'#13#10'interface'#13#10'implementation'#13#10'end.');
    var OldDb: string:= TT4fDb.Guard(MOut + '\Old-App.sqlite');
    TT3.Go(Fx, ['index', MProj, '--db', OldDb]);
    FRec.Add('migrate fixture index is WAL before the move', HeaderByte18(OldDb) = WalValue, 'byte18=' + IntToStr(HeaderByte18(OldDb)));
    var MCfg: string:= Fx.P('migrate.json');
    Fx.Put('migrate.json', '{'#13#10'    "indexes":  {'#13#10'                    "outDir":  "' + MOut.Replace('\', '\\') + '",'#13#10'                    "sections":  ['#13#10'                                     {'#13#10 +
      '                                         "name":  "Old-App",'#13#10'                                         "db":  "Old-App.sqlite",'#13#10'                                         "include":  ['#13#10 +
      '                                                        "' + (MProj + '\App.dproj').Replace('\', '\\') + '"'#13#10'                                                    ]'#13#10 +
      '                                     }'#13#10'                                 ]'#13#10'                }'#13#10'}');
    var MigOut: TDLProcResult:= TT3.Go(Fx, ['migrate-dbs', '--config', MCfg, '--apply']);
    var NewDb: string:= MProj + '\_D-RAG\App.sqlite';
    FRec.Add('migrate-dbs --apply exits 0 and moves the index', (MigOut.ExitCode = 0) and TFile.Exists(NewDb), MigOut.Both);
    if TFile.Exists(NewDb) then
      FRec.Add('migrate-dbs keeps the moved index WAL (header byte 18 = 2)', HeaderByte18(NewDb) = WalValue, 'byte18=' + IntToStr(HeaderByte18(NewDb)));

    // --- R21: a reader that closes LAST folds a dead writer's WAL into the main file ---
    var WriterDb: string:= TT4fDb.Guard(Fx.P('writer.sqlite'));
    var WalDb: string:= TT4fDb.Guard(Fx.P('walleft.sqlite'));
    TFile.Copy(Db, WriterDb);
    var W: TWriterConn:= OpenWriter(WriterDb);
    try
      ExecOn(W, 'PRAGMA wal_autocheckpoint = 0');
      ExecOn(W, 'CREATE TABLE r21_probe (v TEXT)');
      ExecOn(W, 'INSERT INTO r21_probe VALUES (''folded'')');
      // The "kill": what a killed process leaves is the on-disk state while the connection was live -- snapshot it, then let go.
      CopyShared(WriterDb, WalDb);
      if TFile.Exists(WriterDb + '-wal') then
        CopyShared(WriterDb + '-wal', WalDb + '-wal');
      if TFile.Exists(WriterDb + '-shm') then
        CopyShared(WriterDb + '-shm', WalDb + '-shm');
    finally
      CloseWriter(W);
    end;
    var WalLen: Int64:= (if TFile.Exists(WalDb + '-wal') then TFile.GetSize(WalDb + '-wal') else 0);
    FRec.Add('R21 fixture: the dead writer left committed pages in the -wal', WalLen > 0, 'wal bytes=' + IntToStr(WalLen));
    FRec.Add('R21 POSITIVE CONTROL: Sidecars sees the dead writer''s -wal/-shm', Sidecars(WalDb) <> '', 'sidecars=' + Sidecars(WalDb));
    // Copies ONLY the main file (no -wal) and reports the r21_probe row found there, or 'absent'.
    var ProbeMainOnly: TFunc<string, string, string>:= function(pFrom, pTo: string): string
      begin
        TFile.Copy(pFrom, pTo, True);
        if TT4fSqlite.Scalar(pTo, 'SELECT COUNT(*) FROM sqlite_master WHERE name = ''r21_probe''').Trim = '0' then
          Exit('absent');
        Result:= TT4fSqlite.Scalar(pTo, 'SELECT v FROM r21_probe');
      end;
    var Before21: string:= ProbeMainOnly(WalDb, TT4fDb.Guard(Fx.P('mainonly-before.sqlite'))).Trim;
    FRec.Add('R21 POSITIVE CONTROL: the main file ALONE lacks the row before the read', Before21 = 'absent', 'main-only=' + Before21);
    var Rq: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'TFoo', '--db', WalDb]);
    FRec.Add('R21 read verb on the dead writer''s index exits 0', Rq.ExitCode = 0, Rq.Both);
    FRec.Add('R21 the reader, closing last, leaves no -wal/-shm', Sidecars(WalDb) = '', 'sidecars=' + Sidecars(WalDb));
    var After21: string:= ProbeMainOnly(WalDb, TT4fDb.Guard(Fx.P('mainonly-after.sqlite'))).Trim;
    FRec.Add('R21 the main file ALONE now holds the row (the WAL was checkpointed into it)', After21 = 'folded', 'main-only=' + After21);
    FRec.Add('R21 the reader leaves header byte 18 (WAL)', HeaderByte18(WalDb) = WalValue, 'byte18=' + IntToStr(HeaderByte18(WalDb)));

    // --- read verbs still produce correct output (guard against a broken read path) ---
    var Q: string:= TT3.Go(Fx, ['query', '--name', 'TFoo', '--db', Db]).Both;
    FRec.Add('query --name TFoo finds the class', TRegEx.IsMatch(Q, 'TFoo', [roIgnoreCase]), Copy(Q, 1, DetailLen));

    // --- v12-shaped DB: a read verb must print the actionable stale-schema line ---
    var DbV12: string:= TT4fDb.Guard(Fx.P('v12.sqlite'));
    var Created: Boolean:= True;
    try
      TT4fSqlite.Exec(DbV12, V12Sql);
    except
      on ET4fSqlite do
        Created:= False;
    end;
    FRec.Add('v12 fixture DB created', Created and TFile.Exists(DbV12));
    var Stale: TDLProcResult:= TT3.Go(Fx, ['outline', '--file', Pas, '--db', DbV12]);
    var StaleOut: string:= Stale.Both;
    FRec.Add('read verb on v12 db exits nonzero', Stale.ExitCode <> 0, 'exit=' + IntToStr(Stale.ExitCode));
    FRec.Add('read verb on v12 db names the schema gap', TRegEx.IsMatch(StaleOut, 'index schema v12 < v\d+', [roIgnoreCase]), StaleOut);
    FRec.Add('read verb on v12 db offers a PROJECT migration command', TRegEx.IsMatch(StaleOut, 'drag-lint index --project', [roIgnoreCase]), StaleOut);
    FRec.Add('read verb on v12 db offers a LIBRARY migration command', TRegEx.IsMatch(StaleOut, 'drag-lint index <dir>', [roIgnoreCase]), StaleOut);
    FRec.Add('read verb on v12 db does NOT print a field error', not TRegEx.IsMatch(StaleOut, 'no such column', [roIgnoreCase]), StaleOut);

    // --- POSITIVE CONTROL: a genuine write DOES move the sentinel ---
    TFile.AppendAllText(Pas, #13#10'{ touched by the positive control }', TEncoding.ASCII);
    TT3.Go(Fx, ['index', SrcDir, '--db', Db]);
    Sleep(SettleShortMs);
    FRec.Add('positive control: a real index run after an edit changes the md5', Md5(Db) <> Md5Base);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9ReadonlyVerbsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9ReadonlyVerbsTest.T1ReadonlyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= ['index fixture exits 0', 'db created', 'fixture index (a writer, closed last) leaves no -wal/-shm', 'fixture has FTS5 sync triggers (>0)',
    'fixture index is WAL (header byte 18 = 2)'];
  for var L: string in VerbLabels do
    Result:= Result + [L + ' exits 0', L + ' leaves no -wal/-shm (a reader that closes last cleans up)', L + ' leaves md5 unchanged', L + ' leaves trigger count intact',
      L + ' leaves header byte 18 (WAL)'];
  for var L: string in MissingLabels do
    Result:= Result + [L + ' with a missing --db exits 2 with ''Database not found''', L + ' with a missing --db does not create it'];
  Result:= Result + ['rename --kind symbol (dry) still computes its edits', 'import-log exits 0', 'import-log imported the finding', 'import-log keeps the index WAL (header byte 18 = 2)',
    'import-log leaves no rollback -journal file', 'rollback fixture really is a rollback journal (byte 18 = 1)', 'incremental index of a rollback-journal index exits 0',
    'the writer converts it back to WAL (byte 18 = 2)', 'migrate fixture index is WAL before the move', 'migrate-dbs --apply exits 0 and moves the index',
    'migrate-dbs keeps the moved index WAL (header byte 18 = 2)', 'R21 fixture: the dead writer left committed pages in the -wal',
    'R21 POSITIVE CONTROL: Sidecars sees the dead writer''s -wal/-shm', 'R21 POSITIVE CONTROL: the main file ALONE lacks the row before the read',
    'R21 read verb on the dead writer''s index exits 0', 'R21 the reader, closing last, leaves no -wal/-shm',
    'R21 the main file ALONE now holds the row (the WAL was checkpointed into it)', 'R21 the reader leaves header byte 18 (WAL)', 'query --name TFoo finds the class',
    'v12 fixture DB created', 'read verb on v12 db exits nonzero', 'read verb on v12 db names the schema gap', 'read verb on v12 db offers a PROJECT migration command',
    'read verb on v12 db offers a LIBRARY migration command', 'read verb on v12 db does NOT print a field error',
    'positive control: a real index run after an edit changes the md5'];
end;

initialization
  TC4Registry.Add('T1ReadonlyCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs9ReadonlyVerbsTest);

end.
