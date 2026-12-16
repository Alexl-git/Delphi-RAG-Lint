unit DLT.T4fs16.V154Searchfast;

/// <summary>Twin of run_v154_SEARCHFAST.ps1: the `search` index stage (symbol_search + symbol_search_fts) -- ST (a fresh index leaves no tiny sqlite_stat1 row count for an FTS5 %_data table, the planner seeks; with the count put back to 2 it scans; the next writer heals it), S1 (an in-place forced full re-parse fills in one pass and ends with the same search rows, FTS5 content and triggers as a fresh build), S2 (a fill killed before its commit leaves no half index -- a reader gets an answer or exit 3 -- and the next run completes it, the one after writes no search row), S3 (a one-file edit goes through the triggers, rebuilds nothing, equals a fresh build) and S4 (positive controls: the comparer sees one changed row, the FTS5 integrity check sees one unindexed row).</summary>
/// <remarks>Twin of run_v154_SEARCHFAST.ps1. Same 17 checks as the runner (1:1). Spawned engine runs on a 3-unit x 400-routine scratch fixture; the held fill (DRAGLINT_TEST_SEARCH_HOLD_MS=60000) is a live TT4fPipe session read until `stage: search -- started`, killed through its job; searchfast_helper.ps1's verbs (dump / plan / stat / poison / counts / changerow / unindexed) are ported onto the engine's sqlite3.dll (TS16Sqlite, scratch DBs only) and the dump hash is SHA-256 over the same cells. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_SEARCHFAST.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V154SearchfastTest = class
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
    procedure T1S16SearchfastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs16.H3Common;

const
  TinyRx = '=\d{1,3}(\s|$)';
  FtsData = '(''string_fts_data'', ''symbol_search_fts_data'')';
  HoldMs = '60000';
  StartTimeoutMs = 120000;
  SettleMs = 2500;
  UnitCount = 3;
  RoutinesPerUnit = 400;
  ReadMs = 100;
  Sep31 = #31;
  Sep30 = #30;
  ShaLen = 16;
  LnCnt = 'SELECT count(*) FROM ';

type
  /// <summary>The runner's `$r` of Run-Exe: exit code and the two streams.</summary>
  TRun = record
    Code: Integer;
    Err, Out: string;
  end;

procedure WriteUnit(const pSrc: string; pNo, pCount: Integer; const pExtra: string);
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append('unit SearchUnit').Append(pNo).Append(';'#13#10#13#10'interface'#13#10#13#10);
    var Names: TArray<string>:= nil;
    for var I: Integer:= 1 to pCount do
      Names:= Names + ['HandleRow' + IntToStr(pNo) + 'Step' + IntToStr(I)];
    if pExtra <> '' then
      Names:= Names + [pExtra];
    for var N: string in Names do
      SB.Append('/// <summary>Walks the lantern of ').Append(N).Append('.</summary>'#13#10'procedure ').Append(N).Append(';'#13#10);
    SB.Append(#13#10'implementation'#13#10#13#10);
    for var N: string in Names do
      SB.Append('procedure ').Append(N).Append(';'#13#10'begin'#13#10'end;'#13#10#13#10);
    SB.Append('end.'#13#10);
    TFile.WriteAllText(TPath.Combine(pSrc, 'SearchUnit' + IntToStr(pNo) + '.pas'), SB.ToString, TEncoding.ASCII);
  finally
    SB.Free;
  end;
end;

function RunExe(pFx: TC4Fx; const pArgs: array of string): TRun;
begin
  var R: TDLProcResult:= TT3.Go(pFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Err:= R.StdErr;
  Result.Out:= R.StdOut;
end;

function Index(pFx: TC4Fx; const pSrc, pDb: string; const pMore: array of string): TRun;
begin
  var Args: TArray<string>:= ['index', pSrc, '--db', TT4fDb.Guard(pDb)];
  for var M: string in pMore do
    Args:= Args + [M];
  Result:= RunExe(pFx, Args);
end;

/// <summary>'rebuilt:1203', 'patched:404', or 'none' (no row written).</summary>
function Filled(const pR: TRun): string;
begin
  var M: TMatch:= TRegEx.Match(pR.Err + pR.Out, 'search\s+(\d+) row\(s\) written, symbol_search_fts (rebuilt|patched)');
  Result:= (if M.Success then M.Groups[2].Value + ':' + M.Groups[1].Value else 'none');
end;

function Scalar(const pDb, pSql: string): string;
begin
  var R: TArray<TArray<string>>:= TS16Sqlite.Rows(pDb, pSql);
  Result:= (if (Length(R) > 0) and (Length(R[0]) > 0) then R[0][0] else '');
end;

/// <summary>searchfast_helper.ps1 'dump': row count, MATCH counts, trigger count, FTS5 integrity, hash of the search rows.</summary>
function Dump(const pDb: string): string;
begin
  var Rows: TArray<TArray<string>>:= TS16Sqlite.Rows(pDb, 'SELECT f.path AS a, s.start_line AS b, s.kind AS c, s.name AS d, x.tokens AS e, x.summary AS f, x.remarks AS g ' +
    'FROM symbol_search x JOIN symbols s ON s.id = x.symbol_id JOIN files f ON f.id = s.file_id ORDER BY 1, 2, 3, 4, 5');
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    for var R: TArray<string> in Rows do
    begin
      for var C: Integer:= 0 to High(R) do
        SB.Append((if C = 0 then '' else Sep31)).Append((if R[C] = S16_NULL then 'NULL' else R[C]));
      SB.Append(Sep30);
    end;
    var Sha: string:= THashSHA2.GetHashString(SB.ToString, THashSHA2.TSHA2Version.SHA256).ToLower.Substring(0, ShaLen);
    var Hits: string:= '';
    for var W: string in ['lantern', 'handle', 'handlerow2step7', 'pelican'] do
      Hits:= Hits + (if Hits = '' then '' else ', ') + Scalar(pDb, LnCnt + 'symbol_search_fts WHERE symbol_search_fts MATCH ''' + W + '''');
    var Trg: string:= Scalar(pDb, 'SELECT count(*) FROM sqlite_master WHERE type = ''trigger'' AND name LIKE ''symbol_search%''');
    var Fts: string:= (if TS16Sqlite.Exec(pDb, 'INSERT INTO symbol_search_fts(symbol_search_fts, rank) VALUES (''integrity-check'', 1)') = 0 then 'intact' else 'BROKEN');
    Result:= Format('rows=%d hits=[%s] triggers=%s fts=%s sha=%s', [Length(Rows), Hits, Trg, Fts, Sha]);
  finally
    SB.Free;
  end;
end;

function Plan(const pDb: string): string;
begin
  var R: TArray<TArray<string>>:= TS16Sqlite.Rows(pDb, 'EXPLAIN QUERY PLAN DELETE FROM symbol_search_fts_data WHERE id>=1 AND id<=2');
  Result:= (if (Length(R) > 0) and (Length(R[0]) > 3) then R[0][3] else '');  // dl:ok magic-literal@cc57 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
end;

function Stat(const pDb: string): string;
begin
  Result:= '';
  for var R: TArray<string> in TS16Sqlite.Rows(pDb, 'SELECT tbl, stat FROM sqlite_stat1 WHERE idx IS NULL AND tbl IN ' + FtsData + ' ORDER BY 1') do  // dl:ok sql-injection-concat@a012 -- REVIEWED 2026-12-09 DTEST4F: the concatenated parts are literals of this twin and the DB is a scratch fixture
    Result:= Result + (if Result = '' then '' else ' ') + R[0] + '=' + R[1];
end;

procedure Poison(const pDb: string);
begin
  TS16Sqlite.Exec(pDb, 'DELETE FROM sqlite_stat1 WHERE idx IS NULL AND tbl IN ' + FtsData);  // dl:ok sql-injection-concat@e726 -- REVIEWED 2026-12-09 DTEST4F: the concatenated parts are literals of this twin and the DB is a scratch fixture
  TS16Sqlite.Exec(pDb, 'INSERT INTO sqlite_stat1(tbl, idx, stat) VALUES (''string_fts_data'', NULL, ''2''), (''symbol_search_fts_data'', NULL, ''2'')');
end;

function Counts(const pDb: string): string;
begin
  Result:= Scalar(pDb, LnCnt + 'symbol_search') + ' ' + Scalar(pDb, LnCnt + 'symbol_search_fts_docsize') + ' ' + Scalar(pDb, LnCnt + 'symbols WHERE kind = ''procedure''');
end;

function M(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

procedure TDLT4fs16V154SearchfastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-searchfast');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var N: Integer:= 1 to UnitCount do
      WriteUnit(Src, N, RoutinesPerUnit, '');
    var Db: string:= Fx.P('inplace.sqlite');
    var Fresh: string:= Fx.P('fresh.sqlite');
    // ---- ST: the recorded size of the FTS5 tables
    var R: TRun:= Index(Fx, Src, Db, []);
    FRec.Add('control: the fixture indexes', R.Code = 0, 'exit=' + IntToStr(R.Code));
    if R.Code <> 0 then
      raise EInOutError.Create('setup index failed: ' + R.Err);
    var St: string:= Stat(Db);
    FRec.Add('ST1 a fresh index records no tiny row count for an FTS5 data table', not TRegEx.IsMatch(St, TinyRx), 'stat=[' + St + ']');
    var Pl: string:= Plan(Db);
    FRec.Add('ST2 the planner seeks in symbol_search_fts_data', Pl.StartsWith('SEARCH'), Pl);
    Poison(Db);
    Pl:= Plan(Db);
    FRec.Add('ST3 control: a recorded count of 2 makes the planner scan', Pl.StartsWith('SCAN'), Pl);
    R:= Index(Fx, Src, Db, []);
    St:= Stat(Db);
    Pl:= Plan(Db);
    FRec.Add('ST4 the next writer heals a database that carries the count 2', (R.Code = 0) and not TRegEx.IsMatch(St, TinyRx) and Pl.StartsWith('SEARCH'),
      'exit=' + IntToStr(R.Code) + ' stat=[' + St + '] ' + Pl);
    // ---- S1: forced full re-parse in place == fresh
    Index(Fx, Src, Fresh, []);
    var Want: string:= Dump(Fresh);
    FRec.Add('control: the fresh build is complete (1200 documented routines, FTS5 intact)', M(Want, 'hits=\[1200, 1200, 1, 0\] triggers=3 fts=intact'), Want);
    R:= Index(Fx, Src, Db, ['--force-reparse']);
    FRec.Add('S1a the in-place full re-parse fills in one pass', M(Filled(R), '^rebuilt:12\d\d$'), Filled(R));
    var Got: string:= Dump(Db);
    FRec.Add('S1b search rows, FTS5 content and triggers equal a fresh build', (R.Code = 0) and (Got = Want), Got);
    // ---- S2: killed before the commit
    SetEnvironmentVariable('DRAGLINT_TEST_SEARCH_HOLD_MS', HoldMs);
    var Held: Boolean;
    var C0: string;
    var Q: TRun;
    var Pipe: TT4fPipe:= TT4fPipe.Create(TT3.Exe, ['index', Src, '--db', TT4fDb.Guard(Db), '--force-reparse'], Fx.Work);
    try
      SetEnvironmentVariable('DRAGLINT_TEST_SEARCH_HOLD_MS', nil);
      var Line: string;
      var Deadline: UInt64:= GetTickCount64 + StartTimeoutMs;
      // ReadLine answers False on every quiet ReadMs, not only at the end: keep waiting, or a loaded machine is killed before its fill
      var Started: Boolean:= False;
      while (not Started) and (GetTickCount64 < Deadline) and not Pipe.WaitExit(0) do
        Started:= Pipe.ReadLine(ReadMs, Line) and M(Line, 'stage: search -- started');
      Sleep(SettleMs);
      Held:= Started and not Pipe.WaitExit(0);
      FRec.Add('S2a the fill is held complete but uncommitted', Held);
      C0:= Counts(Db);
      FRec.Add('S2b a reader beside it sees no half index (all rows with their FTS5 entry, or none)', TRegEx.IsMatch(C0, '^(0 0|12\d\d 12\d\d) 1200$'), C0);
      Q:= RunExe(Fx, ['query', '--concept', 'lantern', '--db', TT4fDb.Guard(Db)]);
      FRec.Add('S2c query --concept beside it answers (0) or says not ready (3)', (Q.Code = 0) or (Q.Code = 3), 'exit=' + IntToStr(Q.Code));  // dl:ok magic-literal@1f85 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      if Held then
        Pipe.Kill;
      Pipe.WaitExit(StartTimeoutMs);
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_SEARCH_HOLD_MS', nil);
      Pipe.Free;
    end;
    R:= Index(Fx, Src, Db, []);
    Got:= Dump(Db);
    FRec.Add('S2d the next run completes the fill: equal to a fresh build', (R.Code = 0) and M(Filled(R), '^rebuilt:') and (Got = Want),
      'exit=' + IntToStr(R.Code) + ' fill=' + Filled(R) + ' ' + Got);
    R:= Index(Fx, Src, Db, []);
    FRec.Add('S2e a run after that writes no search row', (R.Code = 0) and (Filled(R) = 'none'), Filled(R));
    // ---- S3: one file
    WriteUnit(Src, 2, RoutinesPerUnit, 'PolishPelican');
    R:= Index(Fx, Src, Db, []);
    FRec.Add('S3a a one-file edit patches its own rows and rebuilds nothing', M(Filled(R), '^patched:(\d|\d\d|40\d)$'), Filled(R));
    var Fresh2: string:= Fx.P('fresh2.sqlite');
    Index(Fx, Src, Fresh2, []);
    var Want2: string:= Dump(Fresh2);
    Got:= Dump(Db);
    FRec.Add('S3b the search tables equal a fresh build of the edited sources', (Got = Want2) and M(Want2, 'hits=\[1201, 1200, 1, 1\]'), 'got ' + Got + ' want ' + Want2);
    // ---- S4: the comparer can fail
    TFile.Copy(Fresh2, Fresh2 + '.c1');
    TS16Sqlite.Exec(Fresh2 + '.c1', 'UPDATE symbol_search SET tokens = tokens || '' zebra'' WHERE symbol_id = (SELECT max(symbol_id) FROM symbol_search)');
    var D: string:= Dump(Fresh2 + '.c1');
    FRec.Add('S4a control: one changed row changes the dump', M(D, '^rows=') and (D <> Want2), D);
    TFile.Copy(Fresh2, Fresh2 + '.c2');
    TS16Sqlite.Exec(Fresh2 + '.c2', 'DROP TRIGGER symbol_search_ad');
    TS16Sqlite.Exec(Fresh2 + '.c2', 'DELETE FROM symbol_search WHERE symbol_id = (SELECT max(symbol_id) FROM symbol_search)');
    D:= Dump(Fresh2 + '.c2');
    FRec.Add('S4b control: a search row missing behind the index breaks the integrity check', M(D, 'fts=BROKEN'), D);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V154SearchfastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V154SearchfastTest.T1S16SearchfastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16SearchfastCheck', ['control: the fixture indexes', 'ST1 a fresh index records no tiny row count for an FTS5 data table',
    'ST2 the planner seeks in symbol_search_fts_data', 'ST3 control: a recorded count of 2 makes the planner scan',
    'ST4 the next writer heals a database that carries the count 2', 'control: the fresh build is complete (1200 documented routines, FTS5 intact)',
    'S1a the in-place full re-parse fills in one pass', 'S1b search rows, FTS5 content and triggers equal a fresh build',
    'S2a the fill is held complete but uncommitted', 'S2b a reader beside it sees no half index (all rows with their FTS5 entry, or none)',
    'S2c query --concept beside it answers (0) or says not ready (3)', 'S2d the next run completes the fill: equal to a fresh build',
    'S2e a run after that writes no search row', 'S3a a one-file edit patches its own rows and rebuilds nothing',
    'S3b the search tables equal a fresh build of the edited sources', 'S4a control: one changed row changes the dump',
    'S4b control: a search row missing behind the index breaks the integrity check']);
  TDUnitX.RegisterTestFixture(TDLT4fs16V154SearchfastTest);

end.
