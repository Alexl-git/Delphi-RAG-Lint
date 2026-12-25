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
/// s6 the refresh is announced before it runs (2.8), s7 and says when every file is read again.</summary>
/// <remarks>7 tests. Fixture tests\fixtures\v240\stalereidx24 (StaleApp.dpr + uStale.pas), copied to a private temp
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
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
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

initialization
  TDUnitX.RegisterTestFixture(TDLTV240stalereidx24ReindexTest);

end.
