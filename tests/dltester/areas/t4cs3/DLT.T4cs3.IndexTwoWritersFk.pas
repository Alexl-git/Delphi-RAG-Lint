unit DLT.T4cs3.IndexTwoWritersFk;

/// <summary>Twin of run_index_two_writers_fk.ps1: two writers on one index DB. A second writer (a thread of this test on its own SQLite connection, the runner's _fk_perp.ps1) re-issues the symbol ids of UnitX inside one transaction while `index --resolve-only` runs as the victim. The victim must exit 0 with no FOREIGN KEY failure and no database-is-locked failure: beside a 3 s hold (C1), beside a 20 s hold it waits out (C6), and beside a 10 ms commit loop for 45 s with 8 victim runs (C2); afterwards foreign_key_check is empty, integrity_check is ok, no call_edges row names a dead id (C3) and an undisturbed run rebuilds the same call_edges count as the first index (C4).</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1 (ids = the runner Check names). The perpetrator is a TThread over the staged sqlite3.dll (dynamic binding, foreign_keys ON, busy_timeout 5000, BEGIN IMMEDIATE). Where the runner reads and re-inserts every symbol row by value, the twin does the same move in SQL inside the transaction (copy the file rows to a temp table, insert a bump row so the block is not the max rowid, delete, re-insert in id order, remap parent_id of the file, drop the bump): the same ids are re-issued, the same FK cascade fires. About 85 s of wall clock, as the runner. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_two_writers_fk.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexTwoWritersFkTest = class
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
    procedure T1IndexTwoWritersFkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.SyncObjs,
  System.Diagnostics,
  Winapi.Windows,
  DLT.Process,
  DLT.T4fs1.Sqlite,
  DLT.T4cs3.Common;

const
  ID_SETUP = 'setup: first index exit 0 and call_edges present';
  ID_C0 = 'C0 positive control: a perpetrator commit re-issues UnitX symbol ids';
  ID_C1_COMMIT = 'C1 perpetrator committed';
  ID_C1_EXIT = 'C1 victim exit 0 beside a writer re-issuing ids';
  ID_C1_FK = 'C1 no FOREIGN KEY failure';
  ID_C6_COMMIT = 'C6 perpetrator committed after its 20 s hold';
  ID_C6_EXIT = 'C6 victim waited out a 20 s writer hold (exit 0)';
  ID_C6_LOCK = 'C6 no database-is-locked failure';
  ID_C6_WAIT = 'C6 victim really waited (>= 15 s)';
  ID_C2_OK = 'C2 8 of 8 victims exit 0 beside a 10 ms writer';
  ID_C2_FK = 'C2 zero FOREIGN KEY failures';
  ID_C2_LOCK = 'C2 zero database-is-locked failures';
  ID_C2_COMMITS = 'C2 perpetrator really committed during the run';
  ID_C3_FK = 'C3 foreign_key_check returns 0 rows';
  ID_C3_INT = 'C3 integrity_check ok';
  ID_C3_ORPH = 'C3 zero orphan call_edges';
  ID_C4_EXIT = 'C4 undisturbed final run exit 0';
  ID_C4_EDGES = 'C4 call_edges rebuilt onto the new ids (same count as first index)';
  PROC_COUNT = 60;
  CALLS_PER_PROC = 10;
  MIN_EDGES = 600;
  VICTIMS = 8;
  MIN_COMMITS = 50;
  READY_WAIT_MS = 15000;
  READY_POLL_MS = 50;
  C1_HOLD_MS = 3000;
  C1_SETTLE_MS = 500;
  C6_HOLD_MS = 20000;
  C6_SETTLE_MS = 300;
  C6_MIN_WAIT_SEC = 15;
  C2_PERIOD_MS = 10;
  C2_SECONDS = 45;
  C2_SETTLE_MS = 300;
  BUSY_TIMEOUT_MS = 5000;
  SQLITE_OPEN_READWRITE = 2;
  SQLITE_OK = 0;
  MS_PER_SEC = 1000;

type
  /// <summary>Raised by the perpetrator connection.</summary>
  ETwinFkSqlite = class(Exception);

  TOpenV2 = function(pFile: PAnsiChar; var pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TExec = function(pDb: Pointer; pSql: PAnsiChar; pCb, pArg: Pointer; var pErr: PAnsiChar): Integer; cdecl;
  TClose = function(pDb: Pointer): Integer; cdecl;

  /// <summary>One raw SQLite connection of the perpetrator (dynamic binding, scratch DB only).</summary>
  TFkConn = class
  strict private
    FLib: HMODULE;
    FDb: Pointer;
    FExec: TExec;
    FClose: TClose;
  public
    /// <summary>Opens pDb read-write with foreign_keys ON and a 5 s busy timeout.</summary>
    /// <param name="pDb">A scratch DB.</param>
    /// <exception cref="Exception">The dll cannot be loaded or the DB cannot be opened.</exception>
    constructor Create(const pDb: string);
    /// <summary>Closes the connection.</summary>
    destructor Destroy; override;
    /// <summary>Runs statements; the result code is SQLite's.</summary>
    /// <param name="pSql">The statements.</param>
    /// <returns>0 when ok.</returns>
    function Exec(const pSql: string): Integer;
  end;

  /// <summary>The second writer: a thread that re-issues the symbol ids of one file, held (one transaction kept open) or looped.</summary>
  TPerp = class(TThread)
  strict private
    FDb: string;
    FFileId: string;
    FBumpFile: string;
    FCols: string;
    FHoldMs: Integer;
    FLoop: Boolean;
    FPeriodMs: Integer;
    FSeconds: Integer;
    FReady: TEvent;
    FCommitted: Boolean;
    FCommits: Integer;
    FFailed: string;
    function MoveSql: string;
    procedure RunHold(pConn: TFkConn);
    procedure RunLoop(pConn: TFkConn);
  protected
    procedure Execute; override;
  public
    /// <summary>Prepares a perpetrator on the file whose path ends in pSuffix.</summary>
    /// <param name="pDb">The scratch index DB.</param>
    /// <param name="pFileId">files.id of UnitX.</param>
    /// <param name="pBumpFile">files.id of another file (carries the bump row).</param>
    /// <param name="pCols">symbols columns except id and parent_id.</param>
    /// <param name="pHoldMs">Hold one transaction this long (0 = loop mode).</param>
    /// <param name="pPeriodMs">Loop period.</param>
    /// <param name="pSeconds">Loop length.</param>
    constructor Create(const pDb, pFileId, pBumpFile, pCols: string; pHoldMs, pPeriodMs, pSeconds: Integer);
    /// <summary>Frees the ready event.</summary>
    destructor Destroy; override;
    /// <summary>Waits until the hold transaction is open (READY of the runner).</summary>
    /// <param name="pMs">Limit.</param>
    /// <returns>True when ready.</returns>
    function WaitReady(pMs: Cardinal): Boolean;
    /// <summary>True when the held transaction committed.</summary>
    property Committed: Boolean read FCommitted;
    /// <summary>Commits of the loop mode.</summary>
    property Commits: Integer read FCommits;
    /// <summary>Empty, or why the perpetrator failed.</summary>
    property Failed: string read FFailed;
  end;

constructor TFkConn.Create(const pDb: string);
begin
  inherited Create;
  FLib:= LoadLibrary(PChar(TPath.Combine(ExtractFilePath(ParamStr(0)), 'sqlite3.dll')));
  if FLib = 0 then
    raise ETwinFkSqlite.Create('sqlite3.dll not loadable');
  var Open: TOpenV2:= GetProcAddress(FLib, 'sqlite3_open_v2');
  FExec:= GetProcAddress(FLib, 'sqlite3_exec');
  FClose:= GetProcAddress(FLib, 'sqlite3_close');
  if Open(PAnsiChar(UTF8String(pDb)), FDb, SQLITE_OPEN_READWRITE, nil) <> SQLITE_OK then
    raise ETwinFkSqlite.Create('open failed: ' + pDb);
  Exec('PRAGMA foreign_keys = ON');
  Exec('PRAGMA busy_timeout = ' + IntToStr(BUSY_TIMEOUT_MS));
end;

destructor TFkConn.Destroy;
begin
  if FDb <> nil then
    FClose(FDb);
  if FLib <> 0 then
    FreeLibrary(FLib);
  inherited;
end;

function TFkConn.Exec(const pSql: string): Integer;
begin
  var Err: PAnsiChar:= nil;
  Result:= FExec(FDb, PAnsiChar(UTF8String(pSql)), nil, nil, Err);
end;

constructor TPerp.Create(const pDb, pFileId, pBumpFile, pCols: string; pHoldMs, pPeriodMs, pSeconds: Integer);
begin
  inherited Create(True);
  FDb:= pDb;
  FFileId:= pFileId;
  FBumpFile:= pBumpFile;
  FCols:= pCols;
  FHoldMs:= pHoldMs;
  FLoop:= pHoldMs = 0;
  FPeriodMs:= pPeriodMs;
  FSeconds:= pSeconds;
  FReady:= TEvent.Create;
end;

destructor TPerp.Destroy;
begin
  FReady.Free;
  inherited;
end;

function TPerp.WaitReady(pMs: Cardinal): Boolean;
begin
  Result:= FReady.WaitFor(pMs) = wrSignaled;
end;

function TPerp.MoveSql: string;
begin
  Result:=
    'DROP TABLE IF EXISTS temp.fk_old;' +
    'DROP TABLE IF EXISTS temp.fk_new;' +
    'DROP TABLE IF EXISTS temp.fk_bump;' +
    'CREATE TEMP TABLE fk_old AS SELECT *, row_number() OVER (ORDER BY id) AS rn FROM symbols WHERE file_id = ' + FFileId + ';' +
    'INSERT INTO symbols(file_id, kind, name, qualified_name, start_line, start_col, end_line, end_col) VALUES (' + FBumpFile +
      ', ''local_var'', ''zz_bump'', ''zz_bump'', 1, 1, 1, 1);' +
    'CREATE TEMP TABLE fk_bump AS SELECT last_insert_rowid() AS id;' +
    'DELETE FROM symbols WHERE file_id = ' + FFileId + ';' +
    'INSERT INTO symbols(' + FCols + ') SELECT ' + FCols + ' FROM fk_old ORDER BY id;' +
    'CREATE TEMP TABLE fk_new AS SELECT id, row_number() OVER (ORDER BY id) AS rn FROM symbols WHERE file_id = ' + FFileId + ';' +
    'UPDATE symbols SET parent_id = (SELECT COALESCE((SELECT nn.id FROM fk_old op JOIN fk_new nn ON nn.rn = op.rn WHERE op.id = o.parent_id), ' +
      'o.parent_id) FROM fk_old o JOIN fk_new nm ON nm.rn = o.rn WHERE nm.id = symbols.id) ' +
      'WHERE file_id = ' + FFileId + ' AND id IN (SELECT nm.id FROM fk_old o JOIN fk_new nm ON nm.rn = o.rn WHERE o.parent_id IS NOT NULL);' +
    'DELETE FROM symbols WHERE id = (SELECT id FROM fk_bump);' +
    'DROP TABLE temp.fk_old;DROP TABLE temp.fk_new;DROP TABLE temp.fk_bump;';
end;

procedure TPerp.RunHold(pConn: TFkConn);
begin
  if pConn.Exec('BEGIN IMMEDIATE') <> SQLITE_OK then
  begin
    FFailed:= 'begin failed';
    Exit;
  end;
  if pConn.Exec(MoveSql) <> SQLITE_OK then
    FFailed:= 'move failed';
  FReady.SetEvent;
  Sleep(FHoldMs);
  FCommitted:= pConn.Exec('COMMIT') = SQLITE_OK;
end;

procedure TPerp.RunLoop(pConn: TFkConn);
begin
  var TEnd: UInt64:= TThread.GetTickCount64 + UInt64(FSeconds) * MS_PER_SEC;
  while (TThread.GetTickCount64 < TEnd) and not Terminated do
  begin
    if pConn.Exec('BEGIN IMMEDIATE') = SQLITE_OK then
    begin
      pConn.Exec(MoveSql);
      if pConn.Exec('COMMIT') = SQLITE_OK then
        Inc(FCommits)
      else
        pConn.Exec('ROLLBACK');
    end;
    Sleep(FPeriodMs);
  end;
end;

procedure TPerp.Execute;
begin
  try
    var Conn: TFkConn:= TFkConn.Create(FDb);
    try
      if FLoop then
        RunLoop(Conn)
      else
        RunHold(Conn);
    finally
      Conn.Free;
    end;
  except  // dl:ok try-except-swallowed@afe6 -- the message is kept in FFailed and the test records it as a failed check
    on E: Exception do
      FFailed:= E.Message;
  end;
  FReady.SetEvent;
end;

/// <summary>Source of the fixture unit that declares 60 procedures.</summary>
function UnitXText: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit UnitX;'#10#10'interface'#10#10);
    for var N: Integer:= 1 to PROC_COUNT do
      Sb.Append('procedure DoThing').Append(N).Append('(A: Integer);'#10);
    Sb.Append(#10'implementation'#10#10);
    for var N: Integer:= 1 to PROC_COUNT do
      Sb.Append('procedure DoThing').Append(N).Append('(A: Integer);'#10'begin'#10'end;'#10#10);
    Sb.Append(#10'end.'#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>Source of the fixture unit that calls every UnitX procedure ten times.</summary>
function UnitYText: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit UnitY;'#10#10'interface'#10#10'uses UnitX;'#10#10'procedure RunAll;'#10#10'implementation'#10#10'procedure RunAll;'#10'var I: Integer;'#10'begin'#10'  I := 0;'#10);
    for var N: Integer:= 1 to PROC_COUNT do
      for var K: Integer:= 0 to CALLS_PER_PROC - 1 do
        Sb.Append('  DoThing').Append(N).Append('(I + ').Append(K).Append(');'#10);
    Sb.Append('end;'#10#10'end.'#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLT4cs3IndexTwoWritersFkTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3fk');
  try
    Fx.Put('UnitX.pas', UnitXText);
    Fx.Put('UnitY.pas', UnitYText);
    Fx.Put('Fix.dpr', 'program Fix;'#10#10'uses'#10'  UnitX in ''UnitX.pas'','#10'  UnitY in ''UnitY.pas'';'#10#10'begin'#10'  RunAll;'#10'end.'#10);
    Fx.Put('Fix.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
      '    <ProjectGuid>{F1F1F1F1-0000-0000-0000-000000000001}</ProjectGuid>'#10'    <MainSource>Fix.dpr</MainSource>'#10 +
      '    <Platform>Win32</Platform>'#10'    <Config>Debug</Config>'#10'  </PropertyGroup>'#10'  <ItemGroup>'#10 +
      '    <DelphiCompile Include="Fix.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10'    <DCCReference Include="UnitX.pas"/>'#10 +
      '    <DCCReference Include="UnitY.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
    var Db: string:= Fx.P('fix.sqlite');
    var Proj: string:= Fx.P('Fix.dproj');
    var Victim: TFunc<TDLProcResult>:= function: TDLProcResult
      begin
        Result:= TT4cs3.Eng(Fx, ['index', '--project', Proj, '--db', Db, '--resolve-only']);
      end;
    var Edges: TFunc<Integer>:= function: Integer
      begin
        Result:= StrToIntDef(TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM call_edges'), -1);
      end;
    var R: TDLProcResult:= TT4cs3.Eng(Fx, ['index', '--project', Proj, '--db', Db]);
    var Edges0: Integer:= Edges();
    FRec.Add(ID_SETUP, (R.ExitCode = 0) and (Edges0 > MIN_EDGES), 'edges=' + IntToStr(Edges0));
    var FileId: string:= TT4fSqlite.Scalar(Db, 'SELECT id FROM files WHERE path LIKE ''%UnitX.pas'' ESCAPE ''|''');
    var BumpFile: string:= TT4fSqlite.Scalar(Db, 'SELECT id FROM files WHERE id <> ' + FileId + ' LIMIT 1');  // dl:ok sql-injection-concat@434c -- scratch-only SQL assembled from fixture constants of the twin (no external input), transcribed from the runner
    var Cols: string:= TT4fSqlite.Scalar(Db, 'SELECT group_concat(name, '', '') FROM pragma_table_info(''symbols'') WHERE name NOT IN (''id'', ''parent_id'')');
    var MinId: TFunc<string>:= function: string
      begin
        Result:= TT4fSqlite.Scalar(Db, 'SELECT min(id) FROM symbols WHERE file_id = ' + FileId);  // dl:ok sql-injection-concat@9769 -- scratch-only SQL assembled from fixture constants of the twin (no external input), transcribed from the runner
      end;
    var Id0: string:= MinId();
    var Perp: TPerp:= TPerp.Create(Db, FileId, BumpFile, Cols, 1, 0, 0);
    try
      Perp.Start;
      Perp.WaitFor;
    finally
      Perp.Free;
    end;
    var Id1: string:= MinId();
    FRec.Add(ID_C0, Id1 <> Id0, 'min id ' + Id0 + ' -> ' + Id1);
    // C1: a 3 s hold, the victim starts while the transaction is open
    Perp:= TPerp.Create(Db, FileId, BumpFile, Cols, C1_HOLD_MS, 0, 0);
    try
      Perp.Start;
      Perp.WaitReady(READY_WAIT_MS);
      Sleep(C1_SETTLE_MS);
      var V: TDLProcResult:= Victim();
      Perp.WaitFor;
      FRec.Add(ID_C1_COMMIT, Perp.Committed, Perp.Failed);
      FRec.Add(ID_C1_EXIT, V.ExitCode = 0, 'exit=' + IntToStr(V.ExitCode) + ' stderr=' + V.StdErr.Trim);
      FRec.Add(ID_C1_FK, not V.Both.Contains('FOREIGN KEY'));
    finally
      Perp.Free;
    end;
    // C6: a 20 s hold the victim waits out
    Perp:= TPerp.Create(Db, FileId, BumpFile, Cols, C6_HOLD_MS, 0, 0);
    try
      Perp.Start;
      Perp.WaitReady(READY_WAIT_MS);
      Sleep(C6_SETTLE_MS);
      var Sw: TStopwatch:= TStopwatch.StartNew;
      var HV: TDLProcResult:= Victim();
      Sw.Stop;
      Perp.WaitFor;
      var Secs: Double:= Sw.Elapsed.TotalSeconds;
      FRec.Add(ID_C6_COMMIT, Perp.Committed, Perp.Failed);
      FRec.Add(ID_C6_EXIT, HV.ExitCode = 0, Format('exit=%d after %.1f s', [HV.ExitCode, Secs], TFormatSettings.Invariant));
      FRec.Add(ID_C6_LOCK, not HV.Both.Contains('database is locked'));
      FRec.Add(ID_C6_WAIT, Secs >= C6_MIN_WAIT_SEC, Format('%.1f s', [Secs], TFormatSettings.Invariant));
    finally
      Perp.Free;
    end;
    // C2: stress, a 10 ms commit loop for 45 s beside 8 victims
    Perp:= TPerp.Create(Db, FileId, BumpFile, Cols, 0, C2_PERIOD_MS, C2_SECONDS);
    try
      Perp.Start;
      Sleep(C2_SETTLE_MS);
      var Ok: Integer:= 0;
      var Fk: Integer:= 0;
      var Lk: Integer:= 0;
      for var N: Integer:= 1 to VICTIMS do
      begin
        var SV: TDLProcResult:= Victim();
        if SV.ExitCode = 0 then
          Inc(Ok);
        if SV.Both.Contains('FOREIGN KEY') then
          Inc(Fk);
        if SV.Both.Contains('database is locked') then
          Inc(Lk);
      end;
      Perp.WaitFor;
      FRec.Add(ID_C2_OK, Ok = VICTIMS, 'ok=' + IntToStr(Ok));
      FRec.Add(ID_C2_FK, Fk = 0, 'fk=' + IntToStr(Fk));
      FRec.Add(ID_C2_LOCK, Lk = 0, 'locked=' + IntToStr(Lk));
      FRec.Add(ID_C2_COMMITS, (Perp.Failed = '') and (Perp.Commits > MIN_COMMITS), 'commits=' + IntToStr(Perp.Commits) + ' ' + Perp.Failed);
    finally
      Perp.Free;
    end;
    var Fin: TDLProcResult:= Victim();
    var FkRows: string:= TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM pragma_foreign_key_check');
    var Integrity: string:= TT4fSqlite.Scalar(Db, 'PRAGMA integrity_check');
    var Orphans: string:= TT4fSqlite.Scalar(Db, 'SELECT count(*) FROM call_edges e WHERE NOT EXISTS (SELECT 1 FROM symbols s WHERE s.id = e.target_symbol_id)');
    FRec.Add(ID_C3_FK, FkRows = '0', 'rows=' + FkRows);
    FRec.Add(ID_C3_INT, Integrity = 'ok', Integrity);
    FRec.Add(ID_C3_ORPH, Orphans = '0', 'orphans=' + Orphans);
    FRec.Add(ID_C4_EXIT, Fin.ExitCode = 0, 'exit=' + IntToStr(Fin.ExitCode));
    FRec.Add(ID_C4_EDGES, Edges() = Edges0, 'edges=' + IntToStr(Edges()) + ' first=' + IntToStr(Edges0));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexTwoWritersFkTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexTwoWritersFkTest.T1IndexTwoWritersFkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexTwoWritersFkCheck', [
    ID_SETUP, ID_C0, ID_C1_COMMIT, ID_C1_EXIT, ID_C1_FK, ID_C6_COMMIT, ID_C6_EXIT, ID_C6_LOCK, ID_C6_WAIT, ID_C2_OK, ID_C2_FK, ID_C2_LOCK,
    ID_C2_COMMITS, ID_C3_FK, ID_C3_INT, ID_C3_ORPH, ID_C4_EXIT, ID_C4_EDGES]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexTwoWritersFkTest);

end.
