unit DLT.T4as3.ResolveOnlyStaleStampGuard;

/// <summary>Twin of run_resolve_only_stale_stamp_guard.ps1: `index --resolve-only` never promotes the per-file indexer fingerprint of files it did not parse (S1 re-parse killed in the walk, S5 a changed fingerprint with no kill, S6 the same through `index --all --only`), promotes it when the whole parse had finished (S2 killed in the calls pass), leaves a healthy DB alone (S3), and keeps the rebuild marker of a killed --rebuild (S4); the next plain run always ends row-identical to a clean index.</summary>
/// <remarks>Same 32 checks as the runner. The engine is SPAWNED; the kill arms start the engine live with its stdout and stderr in a log file (TT43Live, CreateProcess), wait for the runner's pattern in that log and kill it with TerminateProcess (single-process index runs). Engine seams (DRAGLINT_TEST_INDEX_FILE_DELAY_MS, DRAGLINT_TEST_CALLS_START_DELAY_MS) are set for that start only. The kill timeout (60 s) and delays are the runner's. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolve_only_stale_stamp_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ResolveOnlyStaleStampGuardTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSrc: string;
    function NewFixture(const pName: string): string;
    function Meta(const pDb, pKey: string): string;
    function NotCurrent(const pDb: string): Integer;
    function SameAsClean(const pDb: string): Boolean;
    function IndexAndKill(const pDb, pPattern: string; pTimes: Integer; const pEnv, pExtra: array of string): Boolean;
    procedure S1;
    procedure S2;
    procedure S3;
    procedure S4;
    procedure S5;
    procedure S6;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1StaleStampCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

const
  UNIT_COUNT = 4;
  CALLS_HOLD_MS = 20000;
  FILE_DELAY_MS = 3000;
  KILL_TIMEOUT_MS = 60000;
  RUN_TIMEOUT_MS = 120000;
  LINES_PAST_BATCH_ROLL = 3;
  REBUILD_MARKER_KEY = 'rebuild_in_progress';
  CURRENT_STAMP_LIKE = '%pp=1%';
  RX_CALLS_RUN = 'stage: calls -- started';
  RX_CALLS_SKIP = 'stage: calls -- skipped';
  RX_FALSE_PARSE = 're-parsing every file';
  RX_OWED_NOTE = 'not at the current indexer fingerprint';
  RX_FILE_PARSED = ' -> \d+ symbols';

function ParsedCount(const pOut: string): Integer;
begin
  Result:= TT43.Cnt(pOut, RX_FILE_PARSED);
end;

function UnitText(pI: Integer): string;
begin
  var J: Integer:= (if pI < UNIT_COUNT then pI + 1 else 1);
  var S: string:= IntToStr(pI);
  Result:= 'unit StampUnit' + S + ';'#13#10#13#10'interface'#13#10#13#10'procedure Work' + S + '(A: Integer);'#13#10#13#10'implementation'#13#10#13#10'uses StampUnit' + IntToStr(J) + ';'#13#10#13#10 +
    'procedure Work' + S + '(A: Integer);'#13#10'begin'#13#10'  if A > 0 then begin Work' + S + '(A - 1); Work' + IntToStr(J) + '(A - 1); end;'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

function TDLT4as3ResolveOnlyStaleStampGuardTest.NewFixture(const pName: string): string;
begin
  FSrc:= FFx.P('src-' + pName);
  for var I: Integer:= 1 to UNIT_COUNT do
    FFx.Put('src-' + pName + '\StampUnit' + IntToStr(I) + '.pas', UnitText(I));
  Result:= FFx.P(pName + '.sqlite');
end;

function TDLT4as3ResolveOnlyStaleStampGuardTest.Meta(const pDb, pKey: string): string;
begin
  var R: TArray<TArray<string>>:= TT43.SqlAll(FFx, pDb, 'SELECT coalesce((SELECT value FROM schema_meta WHERE key=''' + pKey + '''),'''')');  // dl:ok sql-injection-concat@e5f8 -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
  Result:= (if (Length(R) > 0) and (Length(R[0]) > 0) then R[0][0] else '');
end;

function TDLT4as3ResolveOnlyStaleStampGuardTest.NotCurrent(const pDb: string): Integer;
begin
  var R: TArray<TArray<string>>:= TT43.SqlAll(FFx, pDb, 'SELECT count(*) FROM files WHERE indexed_at_fingerprint IS NULL OR indexed_at_fingerprint NOT LIKE ''' + CURRENT_STAMP_LIKE + '''');  // dl:ok sql-injection-concat@7408 -- REVIEWED 2026-12-06 DTEST4A: fixed fixture query text assembled from constants of this twin, never from external input
  Result:= (if (Length(R) > 0) and (Length(R[0]) > 0) then StrToIntDef(R[0][0], -1) else -1);
end;

function TDLT4as3ResolveOnlyStaleStampGuardTest.SameAsClean(const pDb: string): Boolean;
  function Derived(const pD: string): string;
  begin
    var At: string:= 'f.path||'':''||r.start_line||'':''||r.start_col||'':''||r.name_text';
    var Qs: TArray<string>:= [
      'SELECT ''ce ''||' + At + '||''>''||t.qualified_name||''|''||ce.confidence FROM call_edges ce JOIN refs r ON r.id=ce.ref_id JOIN files f ON f.id=r.file_id JOIN symbols t ON t.id=ce.target_symbol_id',
      'SELECT ''ma ''||' + At + '||''>''||t.qualified_name||''|''||ma.mode FROM member_accesses ma JOIN refs r ON r.id=ma.ref_id JOIN files f ON f.id=r.file_id JOIN symbols t ON t.id=ma.member_symbol_id',
      'SELECT ''rf ''||' + At + '||'':''||r.kind||''>''||coalesce(t.qualified_name,'''') FROM refs r JOIN files f ON f.id=r.file_id LEFT JOIN symbols t ON t.id=r.symbol_id'];
    var All: TList<string>:= TList<string>.Create;
    try
      for var Q: string in Qs do
        for var Row: TArray<string> in TT43.SqlAll(FFx, pD, Q) do
          if Length(Row) > 0 then
            All.Add(Row[0]);
      All.Sort(TComparer<string>.Construct(
        function(const pL, pR: string): Integer
        begin
          Result:= CompareStr(pL, pR);
        end));
      Result:= string.Join(#10, All.ToArray);
    finally
      All.Free;
    end;
  end;
begin
  var Clean: string:= FFx.P('clean-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.sqlite');  // dl:ok magic-literal@51dd -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  var R: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Clean], False, RUN_TIMEOUT_MS);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('clean index failed: ' + R.Both);
  var A: string:= Derived(pDb);
  Result:= (A = Derived(Clean)) and (A <> '');
end;

function TDLT4as3ResolveOnlyStaleStampGuardTest.IndexAndKill(const pDb, pPattern: string; pTimes: Integer; const pEnv, pExtra: array of string): Boolean;
begin
  var Args: TArray<string>:= ['index', FSrc, '--db', pDb];
  for var X: string in pExtra do
    Args:= Args + [X];
  var Live: TT43Live:= TT43Live.Create(TT4.Exe, Args, FFx.Work, FFx.P('kill.log'), pEnv);
  try
    var Hit: Boolean:= Live.WaitFor(pPattern, pTimes, KILL_TIMEOUT_MS);
    var Alive: Boolean:= Live.KillIfAlive;
    Result:= Hit and Alive;
  finally
    Live.Free;
  end;
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S1;
begin
  var Db: string:= NewFixture('s1');
  var First: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--no-preprocess'], False, RUN_TIMEOUT_MS);
  if First.ExitCode <> 0 then
    raise EInvalidOpException.Create('setup index failed: ' + First.Both);
  var FpOld: string:= Meta(Db, 'indexer_fingerprint');
  var Killed: Boolean:= IndexAndKill(Db, RX_FILE_PARSED, LINES_PAST_BATCH_ROLL, ['DRAGLINT_TEST_INDEX_FILE_DELAY_MS=' + IntToStr(FILE_DELAY_MS)], []);
  FRec.Add('S1a the process was alive when killed in the walk', Killed);
  var Owed: Integer:= NotCurrent(Db);
  FRec.Add('S1b setup: some files committed current, some not', (Owed > 0) and (Owed < UNIT_COUNT), 'not-current=' + IntToStr(Owed) + ' of ' + IntToStr(UNIT_COUNT));
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S1c --resolve-only succeeded and did not claim a re-parse', (Ro.ExitCode = 0) and not TT43.Rx(Ro.Both, RX_FALSE_PARSE), 'exit=' + IntToStr(Ro.ExitCode));
  FRec.Add('S1d ... and names the count owed', TT43.Rx(Ro.Both, IntToStr(Owed) + ' file\(s\) ' + RX_OWED_NOTE), Ro.Both);
  FRec.Add('S1e indexer_fingerprint is still the old one', Meta(Db, 'indexer_fingerprint') = FpOld, Meta(Db, 'indexer_fingerprint'));
  FRec.Add('S1f the pass really completed, so the resolver stamp is written', Meta(Db, 'resolver_fingerprint') <> '', Meta(Db, 'resolver_fingerprint'));
  FRec.Add('S1g --resolve-only touched no per-file stamp', NotCurrent(Db) = Owed, 'not-current=' + IntToStr(NotCurrent(Db)));
  // 2.20: a file stored before the stop whose facts wait for the whole walk is read again as well, whatever its stamp says
  var Waiting: Integer:= StrToInt(TT43.SqlAll(FFx, Db, 'SELECT count(*) FROM files f JOIN schema_meta m ON m.key = ''facts_pending:'' || LOWER(f.path) WHERE f.indexed_at_fingerprint LIKE ''' + CURRENT_STAMP_LIKE + '''')[0][0]);
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var Parsed: Integer:= ParsedCount(Next.Both);
  FRec.Add('S1h the next plain run parses exactly the files not stamped current', (Next.ExitCode = 0) and (Parsed = Owed + Waiting), 'parsed=' + IntToStr(Parsed) + ' owed=' + IntToStr(Owed) + ' waiting=' + IntToStr(Waiting));
  FRec.Add('S1i ... promotes the fingerprint', Meta(Db, 'indexer_fingerprint') <> FpOld, Meta(Db, 'indexer_fingerprint'));
  FRec.Add('S1j ... and ends row-identical to a clean index', SameAsClean(Db));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S2;
begin
  var Db: string:= NewFixture('s2');
  TT4.Go(FFx, ['index', FSrc, '--db', Db, '--no-preprocess'], False, RUN_TIMEOUT_MS);
  var FpOld: string:= Meta(Db, 'indexer_fingerprint');
  var Killed: Boolean:= IndexAndKill(Db, RX_CALLS_RUN, 1, ['DRAGLINT_TEST_CALLS_START_DELAY_MS=' + IntToStr(CALLS_HOLD_MS)], []);
  FRec.Add('S2a the process was alive when killed in the calls pass', Killed);
  FRec.Add('S2b setup: every file carries the current stamp', NotCurrent(Db) = 0, 'not-current=' + IntToStr(NotCurrent(Db)));
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S2c --resolve-only succeeded and did not claim a re-parse', (Ro.ExitCode = 0) and not TT43.Rx(Ro.Both, RX_FALSE_PARSE) and not TT43.Rx(Ro.Both, RX_OWED_NOTE), 'exit=' + IntToStr(Ro.ExitCode));
  FRec.Add('S2d the fingerprint is promoted: every parse is current', Meta(Db, 'indexer_fingerprint') <> FpOld, Meta(Db, 'indexer_fingerprint'));
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var Parsed: Integer:= ParsedCount(Next.Both);
  FRec.Add('S2e the next plain run parses 0 and skips the calls pass', (Next.ExitCode = 0) and (Parsed = 0) and TT43.Rx(Next.Both, RX_CALLS_SKIP), 'parsed=' + IntToStr(Parsed));
  FRec.Add('S2f ... and ends row-identical to a clean index', SameAsClean(Db));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S3;
begin
  var Db: string:= NewFixture('s3');
  TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var FpOld: string:= Meta(Db, 'indexer_fingerprint');
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S3a positive control: a healthy --resolve-only runs the pass, no note', (Ro.ExitCode = 0) and TT43.Rx(Ro.Both, RX_CALLS_RUN) and not TT43.Rx(Ro.Both, RX_OWED_NOTE), 'exit=' + IntToStr(Ro.ExitCode));
  FRec.Add('S3b fingerprint unchanged', Meta(Db, 'indexer_fingerprint') = FpOld, FpOld);
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var Parsed: Integer:= ParsedCount(Next.Both);
  FRec.Add('S3c the next plain run parses 0', (Next.ExitCode = 0) and (Parsed = 0), 'parsed=' + IntToStr(Parsed));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S4;
begin
  var Db: string:= NewFixture('s4');
  TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var Killed: Boolean:= IndexAndKill(Db, RX_FILE_PARSED, 1, ['DRAGLINT_TEST_INDEX_FILE_DELAY_MS=' + IntToStr(FILE_DELAY_MS)], ['--rebuild']);
  FRec.Add('S4a the process was alive when killed in the walk', Killed);
  FRec.Add('S4b setup: the rebuild marker is set', Meta(Db, REBUILD_MARKER_KEY) = '1', Meta(Db, REBUILD_MARKER_KEY));
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S4c --resolve-only succeeded', Ro.ExitCode = 0, 'exit=' + IntToStr(Ro.ExitCode));
  FRec.Add('S4d the rebuild marker is STILL set: the walk never completed', Meta(Db, REBUILD_MARKER_KEY) = '1', Meta(Db, REBUILD_MARKER_KEY));
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  FRec.Add('S4e the next plain run clears the marker', (Next.ExitCode = 0) and (Meta(Db, REBUILD_MARKER_KEY) = ''), 'exit=' + IntToStr(Next.ExitCode));
  FRec.Add('S4f ... and ends row-identical to a clean index', SameAsClean(Db));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S5;
begin
  var Db: string:= NewFixture('s5');
  TT4.Go(FFx, ['index', FSrc, '--db', Db, '--no-preprocess'], False, RUN_TIMEOUT_MS);
  var FpOld: string:= Meta(Db, 'indexer_fingerprint');
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db, '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S5a --resolve-only leaves the old fingerprint', (Ro.ExitCode = 0) and (Meta(Db, 'indexer_fingerprint') = FpOld), Meta(Db, 'indexer_fingerprint'));
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', FSrc, '--db', Db], False, RUN_TIMEOUT_MS);
  var Parsed: Integer:= ParsedCount(Next.Both);
  FRec.Add('S5b the next plain run parses every file', (Next.ExitCode = 0) and (Parsed = UNIT_COUNT), 'parsed=' + IntToStr(Parsed));
  FRec.Add('S5c ... and ends row-identical to a clean index', SameAsClean(Db));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.S6;
begin
  NewFixture('s6');
  var Cfg: string:= FFx.P('s6.drag-lint.json');
  FFx.Put('s6.drag-lint.json', '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "out", "sections": [ { "name": "StampSection", "db": "s6.sqlite", "include": ["src-s6"] } ] } }');
  var Db: string:= FFx.P('out\s6.sqlite');
  TDirectory.CreateDirectory(ExtractFileDir(Db));
  TT4.Go(FFx, ['index', FSrc, '--db', Db, '--no-preprocess'], False, RUN_TIMEOUT_MS);
  var FpOld: string:= Meta(Db, 'indexer_fingerprint');
  var Ro: TDLProcResult:= TT4.Go(FFx, ['index', '--all', '--config', Cfg, '--only', 'StampSection', '--jobs', '1', '--resolve-only'], False, RUN_TIMEOUT_MS);
  FRec.Add('S6a index --all --resolve-only ran the pass without claiming a re-parse', (Ro.ExitCode = 0) and TT43.Rx(Ro.Both, RX_CALLS_RUN) and not TT43.Rx(Ro.Both, RX_FALSE_PARSE), 'exit=' + IntToStr(Ro.ExitCode));
  FRec.Add('S6b ... names the count owed', TT43.Rx(Ro.Both, IntToStr(UNIT_COUNT) + ' file\(s\) ' + RX_OWED_NOTE), Ro.Both);
  FRec.Add('S6c ... leaves the old fingerprint', Meta(Db, 'indexer_fingerprint') = FpOld, Meta(Db, 'indexer_fingerprint'));
  var Next: TDLProcResult:= TT4.Go(FFx, ['index', '--all', '--config', Cfg, '--only', 'StampSection', '--jobs', '1'], False, RUN_TIMEOUT_MS);
  var Parsed: Integer:= ParsedCount(Next.Both);
  FRec.Add('S6d the next manifest run parses every file', (Next.ExitCode = 0) and (Parsed = UNIT_COUNT), 'parsed=' + IntToStr(Parsed));
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t4as3stamp');
  S1;
  S2;
  S3;
  S4;
  S5;
  S6;
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT4as3ResolveOnlyStaleStampGuardTest.T1StaleStampCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StaleStampCheck', ['S1a the process was alive when killed in the walk', 'S1b setup: some files committed current, some not',
    'S1c --resolve-only succeeded and did not claim a re-parse', 'S1d ... and names the count owed', 'S1e indexer_fingerprint is still the old one',
    'S1f the pass really completed, so the resolver stamp is written', 'S1g --resolve-only touched no per-file stamp', 'S1h the next plain run parses exactly the files not stamped current',
    'S1i ... promotes the fingerprint', 'S1j ... and ends row-identical to a clean index', 'S2a the process was alive when killed in the calls pass',
    'S2b setup: every file carries the current stamp', 'S2c --resolve-only succeeded and did not claim a re-parse', 'S2d the fingerprint is promoted: every parse is current',
    'S2e the next plain run parses 0 and skips the calls pass', 'S2f ... and ends row-identical to a clean index', 'S3a positive control: a healthy --resolve-only runs the pass, no note',
    'S3b fingerprint unchanged', 'S3c the next plain run parses 0', 'S4a the process was alive when killed in the walk', 'S4b setup: the rebuild marker is set',
    'S4c --resolve-only succeeded', 'S4d the rebuild marker is STILL set: the walk never completed', 'S4e the next plain run clears the marker',
    'S4f ... and ends row-identical to a clean index', 'S5a --resolve-only leaves the old fingerprint', 'S5b the next plain run parses every file',
    'S5c ... and ends row-identical to a clean index', 'S6a index --all --resolve-only ran the pass without claiming a re-parse', 'S6b ... names the count owed',
    'S6c ... leaves the old fingerprint', 'S6d the next manifest run parses every file']);
  TDUnitX.RegisterTestFixture(TDLT4as3ResolveOnlyStaleStampGuardTest);

end.
