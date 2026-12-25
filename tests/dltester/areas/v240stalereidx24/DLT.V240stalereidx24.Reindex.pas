unit DLT.V240stalereidx24.Reindex;

/// <summary>2.4 STALEREIDX24 (owner ruling, PLAN-240-FP section 7, RAWBYTESAV24 Q1): lint and lint-all over a STALE project
/// index first run an incremental `index --project` of that index, then lint; `--no-reindex` keeps the 2.3 behaviour.
/// Either way one stderr line `drag-lint: notice: stale-index -- ...` says what happened, and under --json a note row
/// with rule "stale-index" (kind notice once META24's notices channel is in) carries it.
/// s1 lint-all over a stale index reindexes first: a routine added after indexing is in the index after the run.
/// s2 the same for `lint &lt;file&gt; --db`.
/// s3 control: --no-reindex leaves the index as it was, keeps the 2.3 stale note and still prints the notice (reindexed false).
/// s4 control: an up-to-date index is not reindexed and no notice is printed.
/// s5 a read-only index file is never written: the notice says why it was not reindexed.
/// s6 the refresh is announced before it runs (2.8), s7 and says when every file is read again.
/// s8 a refresh that reads every file has no time limit and reports its progress; s9 --reindex-limit ends it and says what
/// remains, the next lint goes on; s10 lint finishes an index run that was stopped, although no file changed on disk;
/// s11 a bad --reindex-limit is refused; s12 the IDE plugin finds the notice of a refresh that did not end;
/// s13 the refresh ends with a lint that is killed.</summary>
/// <remarks>13 tests. Fixture tests\fixtures\v240\stalereidx24 (StaleApp.dpr + uStale.pas), copied to a private temp
/// folder before any index or edit; every DB is a temp copy. In-process the engine home is set to the real engine exe,
/// because the refresh starts a child engine from ParamStr(0). Category v240stalereidx24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>A stale project index is refreshed before lint unless --no-reindex says otherwise.</summary>
  [TestFixture]
  [Category('v240stalereidx24')]
  TDLTV240stalereidx24ReindexTest = class
  strict private
    FTemp: string;
    FOldHome: string;
    function NoticesFile: string;
    function Db: string;
    function Dpr: string;
    function UnitFile: string;
    /// <summary>Indexes the fixture project into Db.</summary>
    procedure IndexProject;
    /// <summary>Adds the routine AddedLater to uStale.pas and moves its mtime on, so the index is stale.</summary>
    procedure MakeStale;
    /// <summary>True when the index holds the routine AddedLater.</summary>
    function IndexHoldsAddedLater: Boolean;
    /// <summary>Adds MANY_UNITS units to the project, so that a full read takes a while with a delay per file.</summary>
    procedure AddManyUnits;
    /// <summary>Makes the index look as if extractor 1.0.0 had built all of it.</summary>
    procedure MakeAllOld;
    /// <summary>The value of a schema_meta key of the index.</summary>
    function Meta(const pKey: string): string;
    /// <summary>How many files of the index still carry the stamp of extractor 1.0.0.</summary>
    function OldFiles: string;
  public
    /// <summary>Copies the fixture into a fresh temp folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>s1: lint-all over a stale index reindexes it first.</summary>
    [Test] procedure S1_LintAllReindexesStaleIndex;
    /// <summary>s2: lint &lt;file&gt; --db over a stale index reindexes it first.</summary>
    [Test] procedure S2_LintReindexesStaleIndex;
    /// <summary>s3: --no-reindex lints the index as it is, keeps the stale note and prints the notice.</summary>
    [Test] procedure S3_NoReindexKeepsOldBehaviour;
    /// <summary>s4: an up-to-date index is not reindexed and no notice is printed.</summary>
    [Test] procedure S4_FreshIndexNotReindexed;
    /// <summary>s5: a read-only index is not written; the notice names why.</summary>
    [Test] procedure S5_ReadOnlyIndexOnlyReported;
    /// <summary>s6: the refresh is announced on stderr BEFORE it runs, with the way to skip it; a redirected stderr has the line at once.</summary>
    [Test] procedure S6_AnnouncedBeforeTheRefresh;
    /// <summary>s7: an index of another engine version is read again as a whole, and both lines say so.</summary>
    [Test] procedure S7_OtherEngineVersionReadsAll;
    /// <summary>s8: when every file is read again the 10-minute limit does not apply, and stderr says how far it is.</summary>
    [Test] procedure S8_FullReadHasNoLimitAndReportsProgress;
    /// <summary>s9: --reindex-limit ends a full read, the notice says what remains, and the next lint goes on.</summary>
    [Test] procedure S9_LimitSaysWhatRemains;
    /// <summary>s10: an index run that was stopped is finished by the next lint, although no file changed on disk.</summary>
    [Test] procedure S10_UnfinishedRunIsFinished;
    /// <summary>s11: a --reindex-limit that is no whole number of seconds is refused with exit 2.</summary>
    [Test] procedure S11_BadLimitRefused;
    /// <summary>s12: the plugin shows the notice of a refresh that did not end, and nothing after one that did.</summary>
    [Test] procedure S12_PluginFindsTheNotice;
    /// <summary>s13: a lint that is killed takes its child index run with it, so nothing holds the index afterwards.</summary>
    [Test] procedure S13_KilledLintLeavesNoIndexRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DragLint.Plugin.DiagList,
  DLT.T4fs1.Sqlite,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DRagLint.Core.IndexRunState,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Versions,
  DRagLint.Storage.SQLite;

const
  FIXTURE_DIR = 'tests\fixtures\v240\stalereidx24';
  NOTICE = 'drag-lint: notice: stale-index';
  STALE_NOTE = 'changed since this index was built';
  STARTS = 'reindexing now, before linting';
  ALL_FILES = 'every file is read again';
  RUN_LIMIT_MS = 120000;
  ADDED = 'AddedLater';
  LIMIT_VAR = 'DRAGLINT_TEST_REINDEX_TIMEOUT_MS';
  DELAY_VAR = 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';
  BEAT_VAR = 'DRAGLINT_LINT_HEARTBEAT_SECS';
  MANY_UNITS = 20;
  ALL_COUNT = 'of 22 file(s)'; { MANY_UNITS + uStale.pas + StaleApp.dpr }
  LOCK_FREE_MS = 5000; { far less than the index run of S13 still has to do }
  POLL_MS = 100;
  OLD_STAMP = 'v=1.0.0';
  MTIME_STEP_S = 10; { seconds the edited unit's mtime moves on, past any timestamp granularity }

function TDLTV240stalereidx24ReindexTest.NoticesFile: string;
begin
  Result:= TPath.Combine(FTemp, 'notices.json');
end;

function TDLTV240stalereidx24ReindexTest.Db: string;
begin
  Result:= TPath.Combine(FTemp, 'stale.sqlite');
end;

function TDLTV240stalereidx24ReindexTest.Dpr: string;
begin
  Result:= TPath.Combine(FTemp, 'StaleApp.dpr');
end;

function TDLTV240stalereidx24ReindexTest.UnitFile: string;
begin
  Result:= TPath.Combine(FTemp, 'uStale.pas');
end;

procedure TDLTV240stalereidx24ReindexTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v240stalereidx24', 'Reindex');
  TDirectory.CreateDirectory(FTemp);
  { the refresh is a CHILD engine started from ParamStr(0): in-process that must be the real engine, not the tester }
  FOldHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE_DIR)) do
  begin
    TFile.Copy(F, TPath.Combine(FTemp, TPath.GetFileName(F)));
  end;
end;

procedure TDLTV240stalereidx24ReindexTest.TearDown;
begin
  TDLEngine.SetEngineHome(FOldHome);
  if TFile.Exists(Db) then
  begin
    TFile.SetAttributes(Db, []);
  end;
  if TDirectory.Exists(FTemp) then
  begin
    TDirectory.Delete(FTemp, True);
  end;
end;

procedure TDLTV240stalereidx24ReindexTest.IndexProject;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FTemp);
  Assert.AreEqual(0, R.ExitCode, 'index --project: ' + R.Both);
end;

procedure TDLTV240stalereidx24ReindexTest.MakeStale;
var
  Stamp: TDateTime;
begin
  Stamp:= TFile.GetLastWriteTime(UnitFile);
  TFile.WriteAllText(UnitFile, TFile.ReadAllText(UnitFile).Replace('end.' + sLineBreak,
    'procedure ' + ADDED + ';' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + sLineBreak + 'end.' + sLineBreak),
    TEncoding.ASCII);
  TFile.SetLastWriteTime(UnitFile, Stamp + MTIME_STEP_S / SecsPerDay);
  Assert.IsFalse(IndexHoldsAddedLater, 'premise: the index does not hold ' + ADDED + ' yet');
end;

function TDLTV240stalereidx24ReindexTest.IndexHoldsAddedLater: Boolean;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(['query', '--name', ADDED, '--db', Db], FTemp);
  Result:= R.StdOut.Contains('uStale.' + ADDED);
end;

procedure TDLTV240stalereidx24ReindexTest.S1_LintAllReindexesStaleIndex;
var
  R: TDLRunResult;
begin
  IndexProject;
  MakeStale;
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--notices-file', NoticesFile], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(NOTICE) and R.StdErr.Contains('reindexed incrementally'),
    'the notice says the index was reindexed: ' + R.StdErr);
  Assert.IsFalse(R.StdErr.Contains(STALE_NOTE), 'no stale note after the reindex: ' + R.StdErr);
  Assert.IsFalse(R.StdOut.Contains('stale-index'), 'a notice is no finding, the findings array holds no stale-index row: ' + R.StdOut);
  var Notices: string:= TFile.ReadAllText(NoticesFile);
  Assert.IsTrue(Notices.Contains('"rule": "stale-index"') and Notices.Contains('"reindexed": true') and Notices.Contains('"kind": "notice"'),
    'the notices file carries the stale-index notice row: ' + Notices);
  Assert.IsTrue(IndexHoldsAddedLater, 'the index holds ' + ADDED + ' after lint-all');
end;

procedure TDLTV240stalereidx24ReindexTest.S2_LintReindexesStaleIndex;
var
  R: TDLRunResult;
begin
  IndexProject;
  MakeStale;
  R:= TDLEngine.Run(['lint', UnitFile, '--db', Db], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(NOTICE) and R.StdErr.Contains('reindexed incrementally'),
    'the notice says the index was reindexed: ' + R.StdErr);
  Assert.IsTrue(IndexHoldsAddedLater, 'the index holds ' + ADDED + ' after lint');
end;

procedure TDLTV240stalereidx24ReindexTest.S3_NoReindexKeepsOldBehaviour;
var
  R: TDLRunResult;
begin
  IndexProject;
  MakeStale;
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json', '--no-reindex', '--notices-file', NoticesFile], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(STALE_NOTE), 'the 2.3 stale note stays: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains(NOTICE) and R.StdErr.Contains('NOT reindexed (--no-reindex)'),
    'the notice says the index was not reindexed and why: ' + R.StdErr);
  Assert.IsFalse(R.StdOut.Contains('stale-index'), 'a notice is no finding, the findings array holds no stale-index row: ' + R.StdOut);
  var Notices: string:= TFile.ReadAllText(NoticesFile);
  Assert.IsTrue(Notices.Contains('"rule": "stale-index"') and Notices.Contains('"reindexed": false') and Notices.Contains('"kind": "notice"'),
    'the notices file carries the stale-index notice row: ' + Notices);
  Assert.IsFalse(R.StdErr.Contains(STARTS), 'nothing is announced that does not run: ' + R.StdErr);
  Assert.IsFalse(IndexHoldsAddedLater, 'the index is left as it was');
end;

procedure TDLTV240stalereidx24ReindexTest.S4_FreshIndexNotReindexed;
var
  R: TDLRunResult;
begin
  IndexProject;
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json'], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsFalse(R.StdErr.Contains('stale-index'), 'no notice over a fresh index: ' + R.StdErr);
  Assert.IsFalse(R.StdOut.Contains('stale-index'), 'no stale-index row over a fresh index: ' + R.StdOut);
  Assert.IsTrue(R.StdOut.TrimLeft.StartsWith('['), 'a JSON array is written: ' + R.Both);
end;

procedure TDLTV240stalereidx24ReindexTest.S5_ReadOnlyIndexOnlyReported;
var
  R: TDLRunResult;
begin
  IndexProject;
  MakeStale;
  TFile.SetAttributes(Db, [TFileAttribute.faReadOnly]);
  R:= TDLEngine.Run(['lint-all', '--db', Db, '--json'], FTemp);
  TFile.SetAttributes(Db, []);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(NOTICE) and R.StdErr.Contains('NOT reindexed (the index file is read-only)'),
    'the notice says why the index was not reindexed: ' + R.StdErr);
  Assert.IsFalse(IndexHoldsAddedLater, 'a read-only index is never written');
end;

procedure TDLTV240stalereidx24ReindexTest.S6_AnnouncedBeforeTheRefresh;
begin
  IndexProject;
  MakeStale;
  var Lint: TDLAsyncProcess:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['lint', UnitFile, '--db', Db], FTemp);
  try
    var Announced: string:= '';
    while Lint.Running and (Lint.ElapsedMs < RUN_LIMIT_MS) and not Announced.Contains(STARTS) do Announced:= Lint.StdErrSoFar;
    Assert.IsTrue(Lint.WaitOrKill(RUN_LIMIT_MS), 'the run ends');
    Assert.IsTrue(Announced.Contains(NOTICE) and Announced.Contains(STARTS) and Announced.Contains('--no-reindex'),
      'announced with the way to skip it: ' + Lint.StdErrSoFar);
    Assert.IsFalse(Announced.Contains('reindexed incrementally'), 'announced while the refresh still runs: ' + Announced);
    Assert.IsFalse(Announced.Contains(ALL_FILES), 'control: the same engine reads the changed files only: ' + Announced);
    Assert.IsTrue(Lint.StdErrSoFar.Contains('reindexed incrementally'), 'and the result line stays: ' + Lint.StdErrSoFar);
  finally
    Lint.Free;
  end;
end;

procedure TDLTV240stalereidx24ReindexTest.S7_OtherEngineVersionReadsAll;
var
  R: TDLRunResult;
begin
  IndexProject;
  MakeStale;
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, False);
  var Stamp: string:= Store.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
  Store.SetMetaValue(INDEXER_FINGERPRINT_META_KEY, 'v=1.0.0' + Stamp.Substring(Stamp.IndexOf(';')));
  Store:= nil;
  R:= TDLEngine.Run(['lint', UnitFile, '--db', Db], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(STARTS) and R.StdErr.Contains(ALL_FILES) and R.StdErr.Contains('1.0.0'),
    'the announcement says that and why every file is read: ' + R.StdErr);
  Assert.IsFalse(R.StdErr.Contains('reindexed incrementally'), 'a full read is not called incremental: ' + R.StdErr);
  Assert.IsTrue(IndexHoldsAddedLater, 'the index holds ' + ADDED + ' after lint');
end;

procedure TDLTV240stalereidx24ReindexTest.AddManyUnits;
begin
  var UsesLines: TArray<string>:= nil;
  for var I: Integer:= 1 to MANY_UNITS do
  begin
    var Name: string:= Format('uMany%.2d', [I]);
    TFile.WriteAllText(TPath.Combine(FTemp, Name + '.pas'), Format('unit %0:s;' + sLineBreak + 'interface' + sLineBreak + 'procedure Run%0:s;' + sLineBreak +
      'implementation' + sLineBreak + 'procedure Run%0:s;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + 'end.' + sLineBreak, [Name]), TEncoding.ASCII);
    UsesLines:= UsesLines + [Format('%0:s in ''%0:s.pas'',', [Name])];
  end;
  var Source: string:= TFile.ReadAllText(Dpr);
  var At: Integer:= Source.IndexOf('uStale in ');
  Assert.IsTrue(At > 0, 'premise: the fixture program lists uStale');
  TFile.WriteAllText(Dpr, Source.Insert(At, string.Join(sLineBreak + '  ', UsesLines) + sLineBreak + '  '), TEncoding.ASCII);
end;

procedure TDLTV240stalereidx24ReindexTest.MakeAllOld;
begin
  var Stamp: string:= Meta(INDEXER_FINGERPRINT_META_KEY);
  Stamp:= OLD_STAMP + Stamp.Substring(Stamp.IndexOf(';'));
  TT4fSqlite.Exec(Db, Format('UPDATE schema_meta SET value=''%s'' WHERE key=''%s''', [Stamp, INDEXER_FINGERPRINT_META_KEY]));  // dl:ok sql-injection-format@2060 -- REVIEWED 2026-12-25 PALGAP28: a test writes its own scratch index; the values are constants and the stamp it has just read
  TT4fSqlite.Exec(Db, Format('UPDATE files SET indexed_at_fingerprint=''%s''', [Stamp]));  // dl:ok sql-injection-format@fe56 -- REVIEWED 2026-12-25 PALGAP28: a test writes its own scratch index; the values are constants and the stamp it has just read
end;

function TDLTV240stalereidx24ReindexTest.Meta(const pKey: string): string;
begin
  Result:= TT4fSqlite.Scalar(Db, Format('SELECT value FROM schema_meta WHERE key=''%s''', [pKey]));
end;

function TDLTV240stalereidx24ReindexTest.OldFiles: string;
begin
  Result:= TT4fSqlite.Scalar(Db, Format('SELECT COUNT(*) FROM files WHERE indexed_at_fingerprint LIKE ''%s;%%''', [OLD_STAMP]));
end;

procedure TDLTV240stalereidx24ReindexTest.S8_FullReadHasNoLimitAndReportsProgress;
var
  R: TDLRunResult;
begin
  AddManyUnits;
  IndexProject;
  MakeStale;
  MakeAllOld;
  SetEnvironmentVariable(LIMIT_VAR, '3000');
  SetEnvironmentVariable(DELAY_VAR, '400');
  SetEnvironmentVariable(BEAT_VAR, '1');
  try
    R:= TDLEngine.Run(['lint', UnitFile, '--db', Db], FTemp);
  finally
    SetEnvironmentVariable(LIMIT_VAR, nil);
    SetEnvironmentVariable(DELAY_VAR, nil);
    SetEnvironmentVariable(BEAT_VAR, nil);
  end;
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsFalse(R.StdErr.Contains('did not finish within'), 'a full read is not cut off: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('reindexed completely'), 'it runs to its end: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('no time limit') and R.StdErr.Contains('index --project'), 'the announcement says so and names the command: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains(ALL_COUNT + ' read, '), 'progress: files done of all files: ' + R.StdErr);
  Assert.AreEqual('0', OldFiles, 'every file was read again');
end;

procedure TDLTV240stalereidx24ReindexTest.S9_LimitSaysWhatRemains;
var
  R: TDLRunResult;
begin
  AddManyUnits;
  IndexProject;
  MakeStale;
  MakeAllOld;
  SetEnvironmentVariable(DELAY_VAR, '1500');
  try
    R:= TDLEngine.Run(['lint', UnitFile, '--db', Db, '--reindex-limit', '10'], FTemp);
  finally
    SetEnvironmentVariable(DELAY_VAR, nil);
  end;
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsFalse(R.StdErr.Contains('no time limit'), 'nothing promises more time than the flag gives: ' + R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('NOT reindexed (stopped after 10 s') and R.StdErr.Contains(ALL_COUNT + ' are read and stay') and R.StdErr.Contains(' remain'),
    'the notice says what is done and what remains: ' + R.StdErr);
  Assert.AreNotEqual('0', OldFiles, 'premise: the first lint left files unread');
  R:= TDLEngine.Run(['lint', UnitFile, '--db', Db], FTemp);
  Assert.IsTrue(R.StdErr.Contains('reindexed completely'), 'the next lint goes on: ' + R.StdErr);
  Assert.AreEqual('0', OldFiles, 'and reads the rest');
  Assert.AreEqual('', Meta(INDEX_RUN_STATE_META_KEY), 'and the index is complete');
end;

procedure TDLTV240stalereidx24ReindexTest.S10_UnfinishedRunIsFinished;
const
  MARK = '[{"target":"x","command":"drag-lint index","started":1700000000,"phase":"files","files_done":1,"files_total":2,"total_is_min":false}]';
var
  R: TDLRunResult;
begin
  IndexProject;
  TT4fSqlite.Exec(Db, Format('INSERT OR REPLACE INTO schema_meta(key,value) VALUES(''%s'',''%s'')', [INDEX_RUN_STATE_META_KEY, MARK]));  // dl:ok sql-injection-format@8fa1 -- REVIEWED 2026-12-25 PALGAP28: a test writes its own scratch index; the values are constants and the stamp it has just read
  R:= TDLEngine.Run(['lint', UnitFile, '--db', Db, '--no-reindex'], FTemp);
  Assert.IsTrue(R.StdErr.Contains('is INCOMPLETE'), 'control: the index reads as incomplete: ' + R.StdErr);
  Assert.AreNotEqual('', Meta(INDEX_RUN_STATE_META_KEY), 'control: --no-reindex leaves the index as it is');
  R:= TDLEngine.Run(['lint', UnitFile, '--db', Db], FTemp);
  Assert.AreEqual('', R.Escaped, 'no exception escapes the CLI');
  Assert.IsTrue(R.StdErr.Contains(NOTICE) and R.StdErr.Contains('did not finish (at least 1 of 2 file(s) were done)') and R.StdErr.Contains(STARTS),
    'the notice says why the index is refreshed: ' + R.StdErr);
  Assert.AreEqual('', Meta(INDEX_RUN_STATE_META_KEY), 'lint finished the run');
  Assert.IsFalse(R.StdErr.Contains('is INCOMPLETE'), 'so it does not lint an incomplete index: ' + R.StdErr);
end;

procedure TDLTV240stalereidx24ReindexTest.S11_BadLimitRefused;
const
  EXIT_USAGE = 2;
var
  R: TDLRunResult;
begin
  IndexProject;
  for var Bad: string in TArray<string>.Create('ten', '-5') do
  begin
    R:= TDLEngine.Run(['lint', UnitFile, '--db', Db, '--reindex-limit', Bad], FTemp);
    Assert.AreEqual(EXIT_USAGE, R.ExitCode, Bad + ': ' + R.Both);
    Assert.IsTrue(R.StdErr.Contains('--reindex-limit'), 'the flag is named: ' + R.Both);
  end;
end;

procedure TDLTV240stalereidx24ReindexTest.S13_KilledLintLeavesNoIndexRun;
begin
  AddManyUnits;
  IndexProject;
  MakeStale;
  MakeAllOld;
  SetEnvironmentVariable(DELAY_VAR, '1500');
  try
    var Lint: TDLAsyncProcess:= TDLAsyncProcess.Start(TDLPaths.EngineExe, ['lint', UnitFile, '--db', Db], FTemp);
    try
      while Lint.Running and (Lint.ElapsedMs < RUN_LIMIT_MS) and not IndexRunIsLive(Db) do Sleep(POLL_MS);
      Assert.IsTrue(IndexRunIsLive(Db), 'premise: the child index run writes the index: ' + Lint.StdErrSoFar);
      Lint.KillRoot; { the lint process only, as Task Manager or a closed terminal does }
      var Killed: UInt64:= GetTickCount64;
      while IndexRunIsLive(Db) and (GetTickCount64 - Killed < LOCK_FREE_MS) do Sleep(POLL_MS);
      Assert.IsFalse(IndexRunIsLive(Db), 'the child index run ended with lint');
      Assert.AreNotEqual('0', OldFiles, 'control: it was ended, it had not finished');
    finally
      Lint.Free;
    end;
  finally
    SetEnvironmentVariable(DELAY_VAR, nil);
  end;
end;

procedure TDLTV240stalereidx24ReindexTest.S12_PluginFindsTheNotice;
const
  HEAD = 'stale-index -- 1 of 9 indexed file(s) had changed since the index was built; ';
  STOPPED = HEAD + 'NOT reindexed (stopped after 600 s: 5 of 9 file(s) are read and stay, 4 remain): findings may describe the code as it was.';
begin
  Assert.AreEqual(STOPPED, NotReindexedNotice('lint-all: 5 of 9 file(s) read, 55% refreshing the index' + sLineBreak + 'drag-lint: notice: ' + STOPPED + sLineBreak + '3 finding(s)'));
  Assert.AreEqual('', NotReindexedNotice('drag-lint: notice: ' + HEAD + 'reindexed completely before linting (x).' + sLineBreak + '3 finding(s)'), 'a refresh that ended needs no word');
  Assert.AreEqual('', NotReindexedNotice('3 finding(s)'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240stalereidx24ReindexTest);

end.
