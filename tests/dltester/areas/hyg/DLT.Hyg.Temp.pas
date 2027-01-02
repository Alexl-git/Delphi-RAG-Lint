unit DLT.Hyg.Temp;

/// <summary>Pins DLT.Temp (PLAN-dltester-temp-hygiene-and-progress section 1): one run
/// root, per-test folders deleted on PASS, those of a FAIL kept, DLTESTER_KEEP_TEMP=0 deleting failed
/// tests only, the run end deleting the root, the crashed-run sweep and the TEMP redirect.</summary>
/// <remarks>Replaces no PowerShell runner (harness self-test, DTEST-HYG 1.66). Category hyg.
/// Each test builds a PRIVATE TDLTempRun under its own TDLTemp.NewTestDir folder, so the
/// process run the tester itself uses is never disturbed. THygUndeletedTests (1.66 TAILS166-D)
/// works in the process run (TDLWorkDir lives there) and takes only the undeleted notes it made.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLT.Temp contract tests.</summary>
  [TestFixture]
  [Category('hyg')]
  THygTempTests = class
  public
    /// <summary>NewTestDir makes an existing folder under &lt;root&gt;\work.</summary>
    [Test] procedure NewTestDirIsUnderRunRootWork;
    /// <summary>A test-scope folder is deleted when its test passes.</summary>
    [Test] procedure LeaveTestDeletesOnPass;
    /// <summary>A test-scope folder is deleted when its test fails and nothing is to be kept (DLTESTER_KEEP_TEMP=0).</summary>
    [Test] procedure LeaveTestDeletesOnFail;
    /// <summary>Keeping is on: it keeps the failed test's folder and deletes the passed test's.</summary>
    [Test] procedure KeepFailedKeepsOnlyFailedTests;
    /// <summary>A folder made outside a test (SetupFixture) survives the fixture's tests and dies with the fixture.</summary>
    [Test] procedure FixtureScopeOutlivesTestsOnly;
    /// <summary>EndRun deletes the root and counts the items a test left behind.</summary>
    [Test] procedure EndRunDeletesRootAndCountsLeftovers;
    /// <summary>EndRun with a kept folder spares it and deletes the rest.</summary>
    [Test] procedure EndRunSparesKeptFolders;
    /// <summary>SweepStale deletes a dead, old run root only: a young dead one, a live one and a non-run folder stay;
    /// so does a folder without the DLTester run marker or without a run-id name (REVFIX-166: backup-2024).</summary>
    [Test] procedure SweepStaleDeletesDeadOldRootsOnly;
    /// <summary>A run root TDLTempRun makes carries DLT_RUN_MARKER (so a crashed run can be swept).</summary>
    [Test] procedure RunRootCarriesMarker;
    /// <summary>The process run points TEMP, TMP and DRAGLINT_TEMP (and so GetTempPath) at &lt;root&gt;\tmp.</summary>
    [Test] procedure ProcessRunRedirectsTemp;
    /// <summary>The pid is read from the end of a run-root name; a name without one reads 0.</summary>
    [Test] procedure PidOfRunNameParses;
    /// <summary>A base given in 8.3 short form (C:\Users\SOMEON~1\...) yields a LONG-form run root:
    /// the engine canonicalises paths, so a short-form fixture path misses its own DB rows.</summary>
    [Test] procedure RunRootIsLongPathForShortBase;
    /// <summary>DeleteTree removes a tree whose paths pass MAX_PATH (an npm node_modules under a long run root; HYGFIX-168)
    /// and a read-only file in it: it returns True and the folder is gone.</summary>
    [Test] procedure DeleteTreeRemovesOverMaxPathTree;
    /// <summary>A junction inside the tree, and a junction given as the tree, is taken away; the files behind it stay.</summary>
    [Test] procedure DeleteTreeNeverFollowsAJunction;
    /// <summary>The root that holds the folder of a red test is not swept by a later run, however old it is. CONTROL: without a red test it is gone at once.</summary>
    [Test] procedure KeptRootIsNotSwept;
    /// <summary>SweepKept deletes the folders of a red run that ended 48 hours ago, a run root and a work folder of DLBattery. CONTROL: a younger one, one without
    /// the marker, one with the marker of a run that did not end, and one whose name is not the runner's own stay.</summary>
    [Test] procedure OldRedFoldersAreDeleted;
    /// <summary>SweepKept goes through no junction: not through the base, not through a run root, and not through one inside a folder it deletes.</summary>
    [Test] procedure SweepKeptGoesThroughNoJunction;
    /// <summary>A folder that cannot be deleted is named and raises nothing; the next sweep, after the file is free, deletes it, because the marker kept its time.</summary>
    [Test] procedure SweepKeptNamesWhatItCannotDelete;
    /// <summary>A folder a test gives back: gone when the test ends green, still there when it ends red; the same for a fixture. Given back
    /// outside both, or from outside the run root, the caller deletes it himself.</summary>
    /// <param name="pFixture">True = in the fixture's own set-up and tear-down.</param>
    [Test]
    [TestCase('Test', 'False')]
    [TestCase('Fixture', 'True')]
    procedure DroppedFolderWaitsForTheVerdict(pFixture: Boolean);
    /// <summary>A folder made in a red test and never given back stays; one made in a green test lives until the run ends.</summary>
    [Test] procedure ForgottenFolderOfRedTestStays;
    /// <summary>The base folder is never in the user temp folder, whichever variable names it, also below it, in 8.3 form or in other
    /// letters; CONTROL: any other folder is taken as it is, also one whose name only begins like the user temp folder.</summary>
    [Test] procedure BaseIsNeverInUserTemp;
  end;

  /// <summary>TDLTemp.EnsureDir under a concurrent create (INTFIX-167).</summary>
  [TestFixture]
  [Category('hyg')]
  THygEnsureDirTests = class
  public
    /// <summary>EnsureDir tolerates a concurrent create of the same fresh folder: RACE_THREADS threads released together
    /// create one fresh nested folder (its parents missing too), RACE_ROUNDS rounds, and none raises; the folder exists
    /// after each round (positive control). INTFIX-167: the shards of a sharded run start together and all create a
    /// not-yet-existing DLTESTER_TEMP base; one died with EInOutError "Cannot create a file when that file already exists".</summary>
    [Test] procedure EnsureDirToleratesConcurrentCreate;
    /// <summary>The same race on the engine's CreateFolderIfMissing (two sections of index --all, one new output folder): no call raises.</summary>
    [Test] procedure EngineCreateFolderToleratesConcurrentCreate;
    /// <summary>CreateFolderIfMissing raises EInOutError when a file is in the way, and does nothing for ''.</summary>
    [Test] procedure EngineCreateFolderReportsRefusal;
    /// <summary>No unit that parallel processes run makes a folder with TDirectory.CreateDirectory or ForceDirectories: both
    /// fail when another process creates a level at the same moment. DRagLint.Core.DirWalk is the one place that may.</summary>
    [Test] procedure NoRacyFolderCreationInParallelCode;
    /// <summary>16 writers save one JSON file with WriteJsonFileAtomic at once: no save fails, the file is at no moment
    /// missing, it parses afterwards and no temporary file stays.</summary>
    [Test] procedure ParallelJsonSavesNeverLoseTheFile;
    /// <summary>The same for the project settings file (16 TProjectSettings over one anchor, SetValue).</summary>
    [Test] procedure ParallelSettingsSavesNeverLoseTheFile;
  end;

  /// <summary>A folder TDLWorkDir.Drop cannot delete is reported, never silent (1.66 TAILS166-D).</summary>
  [TestFixture]
  [Category('hyg')]
  THygUndeletedTests = class
  public
    /// <summary>A green test's folder that something still pins (here: the process cwd in a
    /// subfolder) is reported -- the note names the folder and what is left in it, the run total
    /// grows; released, the run end deletes it and reports nothing (positive control).
    /// 1.66 TAILS166-D: Drop used to fail silently (TDirectory.Delete never raises).</summary>
    [Test] procedure DropReportsHeldFolder;
    /// <summary>A results-line message carries the undeleted notes after the DUnitX message;
    /// with no notes it is the DUnitX message unchanged.</summary>
    [Test] procedure ResultMessageCarriesUndeleted;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DRagLint.Core.JsonFile,
  DRagLint.Project.Settings,
  DRagLint.Core.DirWalk,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.WorkDir,
  DLT.RunLogger;

const
  TWO_HOURS = 2 / 24;
  STALE_SEC = 3600;
  FAKE_PID = 4242;
  HIGH_PID = $7FFFFFF0;
  PID_STEP = 4; { Windows pids are multiples of 4 }
  HOURS_PER_DAY = 24;
  JUNCTION_MS = 30_000;
  RACE_THREADS = 16; { EnsureDirToleratesConcurrentCreate: threads per round }
  RACE_ROUNDS = 40;  { ... and rounds, each on a fresh nested folder }

function PrivateRun(pKeep: Boolean): TDLTempRun;
begin
  Result:= TDLTempRun.Create(TDLTemp.NewTestDir('HygTemp', 'base'), TDLTemp.NewRunId, pKeep);
end;

procedure THygTempTests.NewTestDirIsUnderRunRootWork;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    var D: string:= R.NewTestDir('TFix', 'TestA');
    Assert.IsTrue(TDirectory.Exists(D), 'folder exists');
    Assert.StartsWith(IncludeTrailingPathDelimiter(TPath.Combine(R.Root, 'work')), D, 'under work\');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.LeaveTestDeletesOnPass;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    R.EnterTest;
    var D: string:= R.NewTestDir('TFix', 'Pass');
    TFile.WriteAllText(TPath.Combine(D, 'a.txt'), 'x');
    R.LeaveTest(False);
    Assert.IsFalse(TDirectory.Exists(D), 'deleted on PASS');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.LeaveTestDeletesOnFail;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    R.EnterTest;
    var D: string:= R.NewTestDir('TFix', 'Fail');
    R.LeaveTest(True);
    Assert.IsFalse(TDirectory.Exists(D), 'deleted on FAIL without KEEP_TEMP');
    Assert.AreEqual(0, Integer(Length(R.Kept)), 'nothing kept');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.KeepFailedKeepsOnlyFailedTests;
begin
  var R: TDLTempRun:= PrivateRun(True);
  try
    R.EnterTest;
    var Failed: string:= R.NewTestDir('TFix', 'Failed');
    R.LeaveTest(True);
    R.EnterTest;
    var Passed: string:= R.NewTestDir('TFix', 'Passed');
    R.LeaveTest(False);
    Assert.IsTrue(TDirectory.Exists(Failed), 'failed test kept');
    Assert.IsFalse(TDirectory.Exists(Passed), 'passed test deleted even with KEEP_TEMP');
    Assert.AreEqual(1, Integer(Length(R.Kept)), 'one kept');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.FixtureScopeOutlivesTestsOnly;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    R.EnterFixture;
    var Shared: string:= R.NewTestDir('TFix', 'SetupFixture');
    R.EnterTest;
    R.LeaveTest(False);
    Assert.IsTrue(TDirectory.Exists(Shared), 'fixture folder survives a test end');
    R.LeaveFixture(False);
    Assert.IsFalse(TDirectory.Exists(Shared), 'fixture folder deleted at fixture end');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.EndRunDeletesRootAndCountsLeftovers;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    var Leak: string:= R.NewTestDir('TFix', 'Forgotten'); { run scope: nobody drops it }
    TFile.WriteAllText(TPath.Combine(TPath.Combine(R.Root, 'tmp'), 'stray.sqlite'), 'x');
    Assert.AreEqual(2, R.EndRun, 'leftovers counted: the forgotten folder and the stray tmp file');
    Assert.IsFalse(TDirectory.Exists(R.Root), 'root deleted');
    Assert.IsFalse(TDirectory.Exists(Leak), 'leftover deleted');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.EndRunSparesKeptFolders;
begin
  var R: TDLTempRun:= PrivateRun(True);
  try
    R.EnterTest;
    var Kept: string:= R.NewTestDir('TFix', 'Failed');
    R.LeaveTest(True);
    var Other: string:= R.NewTestDir('TFix', 'Other');
    R.EndRun;
    Assert.IsTrue(TDirectory.Exists(Kept), 'kept folder survives the run end');
    Assert.IsFalse(TDirectory.Exists(Other), 'everything else deleted');
  finally
    R.Free;
  end;
end;

/// <summary>A pid no live process holds: walk down from far above any pid Windows hands out.</summary>
function DeadPid: Cardinal;
begin
  Result:= HIGH_PID;
  while TDLTemp.PidAlive(Result) do Dec(Result, PID_STEP);
end;

procedure THygTempTests.SweepStaleDeletesDeadOldRootsOnly;
begin
  var Base: string:= TDLTemp.NewTestDir('HygTemp', 'sweep');
  var Dead: Cardinal:= DeadPid;
  var OldDead: string:= TPath.Combine(Base, '20261201-000000-' + IntToStr(Dead));
  var YoungDead: string:= TPath.Combine(Base, '20261201-000001-' + IntToStr(Dead));
  var Live: string:= TPath.Combine(Base, '20261201-000002-' + IntToStr(GetCurrentProcessId));
  var NotARun: string:= TPath.Combine(Base, 'notarun');
  { REVFIX-166 (REV-166 should-fix 1): a shared DLTESTER_TEMP holds other folders that end in -<digits> }
  var Backup: string:= TPath.Combine(Base, 'backup-' + IntToStr(Dead));
  var Unmarked: string:= TPath.Combine(Base, '20261201-000003-' + IntToStr(Dead));
  var MarkedOddName: string:= TPath.Combine(Base, 'run-' + IntToStr(Dead));
  for var D: string in [OldDead, YoungDead, Live, NotARun, Backup, Unmarked, MarkedOddName] do TDirectory.CreateDirectory(D);
  for var D: string in [OldDead, YoungDead, Live, MarkedOddName] do TFile.WriteAllText(TPath.Combine(D, DLT_RUN_MARKER), 'x');
  for var D: string in [OldDead, Live, NotARun, Backup, Unmarked, MarkedOddName] do TDirectory.SetCreationTime(D, Now - TWO_HOURS);
  Assert.AreEqual(1, TDLTemp.SweepStale(Base, STALE_SEC), 'one root swept');
  Assert.IsFalse(TDirectory.Exists(OldDead), 'dead + old run root with its marker: swept (positive control)');
  Assert.IsTrue(TDirectory.Exists(YoungDead), 'dead but young: kept');
  Assert.IsTrue(TDirectory.Exists(Live), 'live owner: kept');
  Assert.IsTrue(TDirectory.Exists(NotARun), 'not a run root: kept');
  Assert.IsTrue(TDirectory.Exists(Backup), 'backup-<dead pid>, old, no marker: kept (not a run-id name)');
  Assert.IsTrue(TDirectory.Exists(Unmarked), 'a run-id name without the DLTester marker: kept');
  Assert.IsTrue(TDirectory.Exists(MarkedOddName), 'a marker in a folder whose name is no run id: kept');
end;

procedure THygTempTests.RunRootCarriesMarker;
begin
  var R: TDLTempRun:= PrivateRun(False);
  try
    Assert.IsTrue(TFile.Exists(TPath.Combine(R.Root, DLT_RUN_MARKER)), 'a run root carries the marker the stale sweep looks for');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.ProcessRunRedirectsTemp;
begin
  var Tmp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');
  Assert.AreEqual(Tmp, GetEnvironmentVariable('TEMP'), 'TEMP');  // dl-hyg:ok asserts the redirect itself
  Assert.AreEqual(Tmp, GetEnvironmentVariable('TMP'), 'TMP');  // dl-hyg:ok asserts the redirect itself
  Assert.AreEqual(Tmp, GetEnvironmentVariable('DRAGLINT_TEMP'), 'DRAGLINT_TEMP');
  Assert.AreEqual(IncludeTrailingPathDelimiter(Tmp), TPath.GetTempPath, 'GetTempPath follows TMP');  // dl-hyg:ok asserts the redirect itself
  Assert.AreNotEqual('', TDLTemp.OriginalTemp, 'the original TEMP is remembered');
  Assert.IsFalse(SameText(TDLTemp.OriginalTemp, Tmp), 'and differs from the redirect');
end;

procedure THygTempTests.PidOfRunNameParses;
begin
  Assert.AreEqual(Cardinal(FAKE_PID), TDLTemp.PidOfRunName('20261203-120000-' + IntToStr(FAKE_PID)), 'pid read');
  Assert.AreEqual(Cardinal(0), TDLTemp.PidOfRunName('notarun'), 'no dash');
  Assert.AreEqual(Cardinal(0), TDLTemp.PidOfRunName('results-x'), 'not a number');
end;

procedure THygTempTests.DeleteTreeRemovesOverMaxPathTree;
const
  SEG_LEN = 40; { characters of one nested folder name }
  MIN_LEN = 330; { deepest path length wanted: well past MAX_PATH }
  LONG_PREFIX = '\\?\';  // dl:ok hardcoded-absolute-path@90cd -- REVIEWED 2026-12-09 HYGFIX: the Win32 extended-length prefix, not a location
begin
  var Top: string:= TDLTemp.NewTestDir('HygTemp', 'overmax');
  var Dir: string:= Top;
  var Seg: string:= StringOfChar('d', SEG_LEN);
  while Length(Dir) < MIN_LEN do
  begin
    Dir:= Dir + '\' + Seg;
    Assert.IsTrue(CreateDirectoryW(PChar(LONG_PREFIX + Dir), nil), 'create ' + IntToStr(Length(Dir)));
  end;
  var H: THandle:= CreateFileW(PChar(LONG_PREFIX + Dir + '\ro.txt'), GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_READONLY, 0);
  Assert.AreNotEqual(INVALID_HANDLE_VALUE, H, 'create file');
  CloseHandle(H);
  Assert.IsTrue(TDLTemp.DeleteTree(Top), 'DeleteTree result');
  Assert.IsFalse(TDirectory.Exists(Top), 'folder gone');
end;

{ A folder of a red run that ended so many hours ago. }
function KeptFolder(const pBase, pName: string; pHoursAgo: Integer): string;
begin
  Result:= TPath.Combine(pBase, pName);
  TDirectory.CreateDirectory(TPath.Combine(Result, 'work\TFix.Red'));
  TFile.WriteAllText(TPath.Combine(Result, 'work\TFix.Red\evidence.txt'), 'x');
  var Marker: string:= TPath.Combine(Result, DLT_KEPT_MARKER);
  TFile.WriteAllText(Marker, 'x');
  TFile.SetLastWriteTime(Marker, Now - pHoursAgo / HOURS_PER_DAY);
end;

procedure Junction(const pLink, pTarget: string);
begin
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'mklink', '/J', pLink, pTarget], ExtractFileDir(pLink), JUNCTION_MS);
  Assert.AreEqual(0, R.ExitCode, 'premise: a junction; ' + R.Both);
end;

procedure THygTempTests.OldRedFoldersAreDeleted;
var
  Left: TArray<string>;
begin
  var Base: string:= TDLTemp.NewTestDir('HygTemp', 'oldred');
  var Old: TArray<string>:= [KeptFolder(Base, '20261201-000000-4242', DLT_KEPT_HOURS + 1), KeptFolder(Base, 'dltester-run-4242-0A1B2C3D', DLT_KEPT_HOURS + 1),
    KeptFolder(Base, 'dltester-exe-4242-0A1B2C3D', DLT_KEPT_HOURS + 1), KeptFolder(Base, 'draglint_battery_20261201-000000', DLT_KEPT_HOURS + 1)];
  { the name holds the start of the run; what counts is its end }
  var Young: string:= KeptFolder(Base, '20261201-000001-4242', DLT_KEPT_HOURS - 1);
  var NoMarker: string:= KeptFolder(Base, '20261201-000002-4242', DLT_KEPT_HOURS + 1);
  TFile.Delete(TPath.Combine(NoMarker, DLT_KEPT_MARKER));
  var NotEnded: string:= KeptFolder(Base, '20261201-000003-4242', DLT_KEPT_HOURS + 1);
  TFile.Move(TPath.Combine(NotEnded, DLT_KEPT_MARKER), TPath.Combine(NotEnded, DLT_RUN_MARKER));
  var Foreign: string:= KeptFolder(Base, 'backup-4242', DLT_KEPT_HOURS + 1);
  for var D: string in Old + [Young, NoMarker, NotEnded, Foreign] do TDirectory.SetCreationTime(D, Now - 2 * DLT_KEPT_HOURS / HOURS_PER_DAY);
  Assert.AreEqual(Integer(Length(Old)), TDLTemp.SweepKept(Base, DLT_KEPT_HOURS, Left), 'the old ones are deleted');
  Assert.AreEqual('', string.Join(' ', Left), 'nothing is left over');
  for var D: string in Old do Assert.IsFalse(TDirectory.Exists(D), 'gone: ' + D);
  Assert.IsTrue(TFile.Exists(TPath.Combine(Young, 'work\TFix.Red\evidence.txt')), 'its run ended 47 hours ago');
  Assert.IsTrue(TDirectory.Exists(NoMarker), 'no marker');
  Assert.IsTrue(TDirectory.Exists(NotEnded), 'the marker of a run that did not end: SweepStale decides');
  Assert.IsTrue(TDirectory.Exists(Foreign), 'a name the runner does not give');
  Assert.AreEqual(0, TDLTemp.SweepKept(TPath.Combine(Base, 'missing'), DLT_KEPT_HOURS, Left), 'no such base');
end;

procedure THygTempTests.SweepKeptGoesThroughNoJunction;
var
  Left: TArray<string>;
begin
  var Top: string:= TDLTemp.NewTestDir('HygTemp', 'keptlink');
  var Other: string:= TPath.Combine(Top, 'other');
  var Base: string:= TPath.Combine(Top, 'base');
  TDirectory.CreateDirectory(Base);
  { elsewhere: a folder that looks exactly like an old red one }
  var Elsewhere: string:= KeptFolder(Other, '20261201-000000-4242', DLT_KEPT_HOURS + 1);
  var Evidence: string:= TPath.Combine(Elsewhere, 'work\TFix.Red\evidence.txt');
  var LinkedRoot: string:= TPath.Combine(Base, '20261201-000001-4242');
  Junction(LinkedRoot, Elsewhere);
  var Mine: string:= KeptFolder(Base, '20261201-000002-4242', DLT_KEPT_HOURS + 1);
  Junction(TPath.Combine(Mine, 'work\link'), Elsewhere);
  Junction(TPath.Combine(Top, 'linkedbase'), Other);
  Assert.AreEqual(1, TDLTemp.SweepKept(Base, DLT_KEPT_HOURS, Left), 'control: the real folder is deleted; ' + string.Join(' ', Left));
  Assert.IsFalse(TDirectory.Exists(Mine), 'control: the real folder');
  Assert.IsTrue(TDirectory.Exists(LinkedRoot), 'a run root that is a junction is not ours');
  Assert.AreEqual(0, TDLTemp.SweepKept(TPath.Combine(Top, 'linkedbase'), DLT_KEPT_HOURS, Left), 'the base is a junction');
  Assert.IsTrue(TFile.Exists(Evidence), 'the files behind the junctions');
  Assert.AreEqual(1, TDLTemp.SweepKept(Other, DLT_KEPT_HOURS, Left), 'control: named directly the same folder goes');
end;

procedure THygTempTests.SweepKeptNamesWhatItCannotDelete;
var
  Left: TArray<string>;
begin
  var Base: string:= TDLTemp.NewTestDir('HygTemp', 'keptheld');
  var Held: string:= KeptFolder(Base, '20261201-000000-4242', DLT_KEPT_HOURS + 1);
  var Free: string:= KeptFolder(Base, '20261201-000001-4242', DLT_KEPT_HOURS + 1);
  var Open: TFileStream:= TFileStream.Create(TPath.Combine(Held, 'work\TFix.Red\evidence.txt'), fmOpenRead or fmShareExclusive);
  try
    Assert.AreEqual(1, TDLTemp.SweepKept(Base, DLT_KEPT_HOURS, Left), 'the other one is deleted');
  finally
    Open.Free;
  end;
  Assert.IsFalse(TDirectory.Exists(Free), 'the other one is deleted');
  Assert.AreEqual(1, Integer(Length(Left)), 'one is named');
  Assert.StartsWith(Held, Left[0]);
  Assert.Contains(Left[0], 'evidence.txt', 'with what is left in it');
  Assert.AreEqual(1, TDLTemp.SweepKept(Base, DLT_KEPT_HOURS, Left), 'the next run deletes it');
  Assert.IsFalse(TDirectory.Exists(Held), 'the next run deletes it');
  Assert.AreEqual('', string.Join(' ', Left));
end;

procedure THygTempTests.DeleteTreeNeverFollowsAJunction;
begin
  var Top: string:= TDLTemp.NewTestDir('HygTemp', 'junction');
  var Other: string:= TPath.Combine(Top, 'other');
  var Tree: string:= TPath.Combine(Top, 'tree\sub');
  TDirectory.CreateDirectory(Other);
  TDirectory.CreateDirectory(Tree);
  var Mine: string:= TPath.Combine(Other, 'not-ours.txt');
  TFile.WriteAllText(Mine, 'x');
  for var Link: string in [TPath.Combine(Tree, 'link'), TPath.Combine(Top, 'link')] do
  begin
    var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'mklink', '/J', Link, Other], Top, JUNCTION_MS);
    Assert.IsTrue(TFile.Exists(TPath.Combine(Link, 'not-ours.txt')), 'premise: a junction; ' + R.Both);
  end;
  Assert.IsTrue(TDLTemp.DeleteTree(TPath.Combine(Top, 'tree')), 'the tree is gone');
  Assert.IsTrue(TFile.Exists(Mine), 'the file behind a junction in the tree');
  Assert.IsTrue(TDLTemp.DeleteTree(TPath.Combine(Top, 'link')), 'the junction is gone');
  Assert.IsFalse(TDirectory.Exists(TPath.Combine(Top, 'link')), 'the junction is gone');
  Assert.IsTrue(TFile.Exists(Mine), 'the file behind a junction that was the tree');
end;

procedure THygTempTests.DroppedFolderWaitsForTheVerdict(pFixture: Boolean);
begin
  var R: TDLTempRun:= PrivateRun(True);
  try
    for var Red: Boolean in [False, True] do
    begin
      R.EnterFixture;
      if not pFixture then R.EnterTest;
      var D: string:= TPath.Combine(R.Root, 'work\dropped' + Ord(Red).ToString);
      TDirectory.CreateDirectory(TPath.Combine(D, 'sub'));
      Assert.IsFalse(R.GivenBack(D), 'still in use');
      Assert.IsTrue(R.DropLater(D), 'taken over');
      Assert.IsTrue(R.GivenBack(D), 'given back');
      Assert.IsTrue(R.DropLater(TPath.Combine(D, 'sub')), 'a part of it too');
      Assert.IsTrue(TDirectory.Exists(D), 'there until the verdict');
      if not pFixture then R.LeaveTest(Red);
      R.LeaveFixture(Red);
      Assert.AreEqual(Red, TDirectory.Exists(D), 'after the verdict');
    end;
    Assert.AreEqual(1, Integer(Length(R.Kept)), 'one folder, not its part: ' + string.Join(' ', R.Kept));
    Assert.IsFalse(R.DropLater(TPath.Combine(R.Root, 'work\late')), 'no test and no fixture runs');
    R.EnterTest;
    Assert.IsFalse(R.DropLater(R.Base), 'not under work\');
    R.LeaveTest(False);
    R.EndRun;
    Assert.IsTrue(TDirectory.Exists(R.Kept[0]), 'the red one stays after the run');
    Assert.IsTrue(TDirectory.Exists(R.Base), 'the base stays');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.ForgottenFolderOfRedTestStays;
begin
  var R: TDLTempRun:= PrivateRun(True);
  try
    var Dirs: TArray<string>:= nil;
    for var Red: Boolean in [False, True] do
    begin
      R.EnterTest;
      Dirs:= Dirs + [TPath.Combine(R.Root, 'work\made' + Ord(Red).ToString)];
      TDirectory.CreateDirectory(Dirs[High(Dirs)]);
      R.NoteMade(Dirs[High(Dirs)]);
      R.LeaveTest(Red);
    end;
    Assert.IsTrue(TDirectory.Exists(Dirs[0]), 'a later test may still use it');
    R.EndRun;
    Assert.IsFalse(TDirectory.Exists(Dirs[0]), 'green: gone with the run');
    Assert.IsTrue(TDirectory.Exists(Dirs[1]), 'red: stays');
  finally
    R.Free;
  end;
end;

procedure THygTempTests.BaseIsNeverInUserTemp;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  var User: string:= TDLTemp.UserTemp;
  Assert.EndsWith('\Temp', User, 'premise');
  var Own: string:= ExtractFileDrive(ParamStr(0)) + DLT_OWN_TEMP + '\dltester';
  var N: Cardinal:= GetShortPathName(PChar(User), Buf, Length(Buf));
  for var Bad: string in [User, User + '\', User.ToUpper, User + '\a\not there', Copy(string(Buf), 1, N)] do
  begin
    Assert.AreEqual(Own, TDLTemp.BaseFor('', Bad), 'TEMP ' + Bad);
    Assert.AreEqual(Own, TDLTemp.BaseFor(Bad, Bad), 'DLTESTER_TEMP ' + Bad);
  end;
  Assert.AreEqual(Own, TDLTemp.BaseFor('', ''), 'TEMP is not set');
  var Mine: string:= TDLTemp.NewTestDir('HygTemp', 'base');
  Assert.AreEqual(Mine, TDLTemp.BaseFor(Mine, User), 'control: DLTESTER_TEMP elsewhere');
  Assert.AreEqual(Mine + '\dltester', TDLTemp.BaseFor('', Mine), 'control: TEMP elsewhere');
  Assert.AreEqual(User + 'X\dltester', TDLTemp.BaseFor('', User + 'X'), 'control: a neighbour');
end;

procedure THygTempTests.KeptRootIsNotSwept;
begin
  var Base: string:= TDLTemp.NewTestDir('HygTemp', 'keptsweep');
  for var Red: Boolean in [True, False] do
  begin
    var R: TDLTempRun:= TDLTempRun.Create(Base, if Red then '20261201-000000-' + IntToStr(DeadPid) else '20261201-000001-' + IntToStr(DeadPid), True);
    try
      R.EnterTest;
      var D: string:= R.NewTestDir('TFix', 'Kept');
      R.LeaveTest(Red);
      R.EndRun;
      Assert.AreEqual(Red, TDirectory.Exists(D), 'after the run');
      Assert.AreEqual(Red, TDirectory.Exists(R.Root), 'the root after the run');
      if Red then TDirectory.SetCreationTime(R.Root, Now - TWO_HOURS);
      Assert.AreEqual(0, TDLTemp.SweepStale(Base, STALE_SEC), 'a later run sweeps nothing');
      Assert.AreEqual(Red, TDirectory.Exists(D), 'after the sweep');
    finally
      R.Free;
    end;
  end;
end;

procedure THygTempTests.RunRootIsLongPathForShortBase;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  var Long: string:= TPath.Combine(TDLTemp.NewTestDir('HygTemp', 'shortbase'), 'LongEnoughFolderName.ForShortForm');
  TDirectory.CreateDirectory(Long);
  var N: Cardinal:= GetShortPathName(PChar(Long), Buf, Length(Buf));
  var Short: string:= Copy(string(Buf), 1, N);
  if (N = 0) or SameText(Short, Long) then
    Assert.Pass('SKIP: 8.3 names are disabled on this volume, the conversion is not exercised'); { DUnitX in Studio 37 has no Assert.Ignore (misc\TWINNED.txt convention) }
  var R: TDLTempRun:= TDLTempRun.Create(Short, TDLTemp.NewRunId, False);
  try
    Assert.StartsWith(IncludeTrailingPathDelimiter(Long), R.Root, 'run root in long form (short base ' + Short + ')');
  finally
    R.Free;
  end;
end;

/// <summary>pThreads threads released together each call pCreate(pDir) once.</summary>
/// <returns>The errors the threads met (class: message); empty when none raised.</returns>
function RaceCreate(const pDir: string; pThreads: Integer; const pCreate: TProc<string>): TArray<string>;
begin
  var Dir: string:= pDir; { captured by the threads }
  var DoCreate: TProc<string>:= pCreate;
  var Errors: TArray<string>:= nil;
  var Lock: TObject:= TObject.Create;
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Threads: TArray<TThread>:= nil;
  try
    for var I: Integer:= 1 to pThreads do
    begin
      var T: TThread:= TThread.CreateAnonymousThread(
        procedure
        begin
          try
            Go.WaitFor(INFINITE);
            DoCreate(Dir);
          except  // dl:ok try-except-swallowed@959e -- REVIEWED 2026-12-06 INTFIX-167: not swallowed: every raise is appended to Errors under the lock and the test asserts Errors is empty
            on E: Exception do { the raise IS the measurement: recorded for the assertion, never lost }
            begin
              TMonitor.Enter(Lock);
              try
                Errors:= Errors + [E.ClassName + ': ' + E.Message];
              finally
                TMonitor.Exit(Lock);
              end;
            end;
          end;
        end);
      T.FreeOnTerminate:= False;
      Threads:= Threads + [T];
      T.Start;
    end;
    Go.SetEvent;
    for var T: TThread in Threads do
      T.WaitFor;
  finally
    for var T: TThread in Threads do
      T.Free;
    Go.Free;
    Lock.Free;
  end;
  Result:= Errors;
end;

procedure THygEnsureDirTests.EnsureDirToleratesConcurrentCreate;
begin
  var Root: string:= TDLTemp.NewTestDir('HygTemp', 'race');
  var Errors: TArray<string>:= nil;
  var Missing: Integer:= 0;
  for var R: Integer:= 1 to RACE_ROUNDS do
  begin
    var Target: string:= TPath.Combine(Root, Format('r%d\base\dltester', [R]));
    Errors:= Errors + RaceCreate(Target, RACE_THREADS, procedure(pDir: string) begin TDLTemp.EnsureDir(pDir); end);
    if not TDirectory.Exists(Target) then Inc(Missing);
  end;
  Assert.AreEqual(0, Integer(Length(Errors)), Format('%d of %d concurrent EnsureDir calls raised; first: %s',
    [Length(Errors), RACE_ROUNDS * RACE_THREADS, if Length(Errors) > 0 then Errors[0] else '']));
  Assert.AreEqual(0, Missing, 'rounds whose folder does not exist afterwards');
end;

procedure THygEnsureDirTests.EngineCreateFolderToleratesConcurrentCreate;
begin
  var Root: string:= TDLTemp.NewTestDir('HygTemp', 'enginerace');
  var Errors: TArray<string>:= nil;
  for var R: Integer:= 1 to RACE_ROUNDS do
    Errors:= Errors + RaceCreate(TPath.Combine(Root, Format('r%d\base\out', [R])) + '\', RACE_THREADS,
      procedure(pDir: string) begin CreateFolderIfMissing(pDir); end);
  Assert.AreEqual(0, Integer(Length(Errors)), Format('%d concurrent calls raised; first: %s',
    [Length(Errors), if Length(Errors) > 0 then Errors[0] else '']));
  Assert.IsTrue(TDirectory.Exists(TPath.Combine(Root, Format('r%d\base\out', [RACE_ROUNDS]))), 'the folder of the last round');
end;

procedure THygEnsureDirTests.EngineCreateFolderReportsRefusal;
begin
  var F: string:= TPath.Combine(TDLTemp.NewTestDir('HygTemp', 'enginerefuse'), 'afile');
  TFile.WriteAllText(F, 'x');
  Assert.WillRaise(procedure begin CreateFolderIfMissing(TPath.Combine(F, 'sub')); end, EInOutError, 'a file is in the way');
  CreateFolderIfMissing('');   { no folder part: nothing to do, no error }
end;

procedure THygEnsureDirTests.NoRacyFolderCreationInParallelCode;
const
  OUTSIDE = '\delphi-plugin\'; { all of src without the IDE plugin: one process }
  MIN_FILES = 100;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories);
  var Hits: TArray<string>:= nil;
  { a call in code: a quoted name in a rule list and a comment are no hit }
  var Literal: TRegEx:= TRegEx.Create('''[^'']*''');
  var Call: TRegEx:= TRegEx.Create('^[^/{]*\b(TDirectory\.CreateDirectory|ForceDirectories)\s*\(');
  for var F: string in Files do
    if not F.Contains('\tests\') and not F.EndsWith('Core.DirWalk.pas') and not F.Contains(OUTSIDE) then
    begin
      var Lines: TArray<string>:= TFile.ReadAllLines(F);
      for var I: Integer:= 0 to High(Lines) do
        if Call.IsMatch(Literal.Replace(Lines[I], '''''')) then Hits:= Hits + [Format('%s:%d', [ExtractFileName(F), I + 1])];
    end;
  Assert.IsTrue(Length(Files) > MIN_FILES, 'the scan found the sources');
  Assert.AreEqual(0, Integer(Length(Hits)), Format('%d racy folder creations: %s', [Length(Hits), string.Join(' ', Hits)]));
end;

const
  SAVE_THREADS = 16;
  SAVES_PER_THREAD = 25;

/// <summary>SAVE_THREADS threads released together each run pSave(thread, round) SAVES_PER_THREAD times, while one more
/// thread looks whether pTarget is there; then asserts no save raised, pTarget was never missing, is a JSON object and
/// has no temporary file beside it.</summary>
procedure RaceSaves(const pTarget: string; const pSave: TProc<Integer, Integer>);
begin
  var Errors: TArray<string>:= nil;
  var Missing: Integer:= 0;
  var Done: Boolean:= False;
  var Lock: TObject:= TObject.Create;
  var Go: TEvent:= TEvent.Create(nil, True, False, '');
  var Threads: TArray<TThread>:= nil;
  var Watch: TThread:= nil;
  var Save: TProc<Integer, Integer>:= pSave;
  var Target: string:= pTarget;
  try
    var MakeWriter: TFunc<Integer, TThread>:= function(pIndex: Integer): TThread
      begin
        Result:= TThread.CreateAnonymousThread(procedure
          begin
            Go.WaitFor(INFINITE);
            for var R: Integer:= 1 to SAVES_PER_THREAD do
              try
                Save(pIndex, R);
              except  // dl:ok try-except-swallowed@959e -- REVIEWED 2026-12-24 RACE27: not swallowed: the text is recorded and asserted empty
                on E: Exception do
                begin
                  TMonitor.Enter(Lock);
                  try
                    Errors:= Errors + [E.ClassName + ': ' + E.Message];
                  finally
                    TMonitor.Exit(Lock);
                  end;
                end;
              end;
          end);
        Result.FreeOnTerminate:= False;
      end;
    for var I: Integer:= 0 to SAVE_THREADS - 1 do Threads:= Threads + [MakeWriter(I)];
    Watch:= TThread.CreateAnonymousThread(procedure
      begin
        try
          while not Done do
            { Windows shows a file that is being replaced as missing for a moment (86 ms measured): a reader asks SettledFileExists,
              as every reader of settings does since 2.9 }
            if not SettledFileExists(Target) then AtomicIncrement(Missing);
        except  // dl:ok try-except-swallowed@4f26 -- REVIEWED 2026-12-24 RACE27: not swallowed: the text goes into Errors, which is asserted empty
          on E: Exception do Errors:= Errors + ['watcher: ' + E.ClassName + ': ' + E.Message];  { read after WaitFor, asserted empty }
        end;
      end);
    Watch.FreeOnTerminate:= False;
    for var T: TThread in Threads do T.Start;
    Watch.Start;
    Go.SetEvent;
    for var T: TThread in Threads do T.WaitFor;
    Done:= True;
    Watch.WaitFor;
  finally
    for var T: TThread in Threads do T.Free;
    Watch.Free;
    Go.Free;
    Lock.Free;
  end;
  Assert.AreEqual(0, Integer(Length(Errors)), Format('%d of %d saves raised; first: %s',
    [Length(Errors), SAVE_THREADS * SAVES_PER_THREAD, if Length(Errors) > 0 then Errors[0] else '']));
  Assert.AreEqual(0, Missing, 'moments at which the file did not exist');
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pTarget));
  try
    Assert.IsTrue(V is TJSONObject, 'the file is a whole JSON object');
  finally
    V.Free;
  end;
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(ExtractFilePath(pTarget), '*.tmp'))), 'temporary files left');
end;

procedure THygEnsureDirTests.ParallelJsonSavesNeverLoseTheFile;
begin
  var Target: string:= TPath.Combine(TDLTemp.NewTestDir('HygTemp', 'jsonsave'), 'doc.json');
  TFile.WriteAllText(Target, '{}');
  RaceSaves(Target, procedure(pThread, pRound: Integer)
    begin
      var O: TJSONObject:= TJSONObject.Create;
      try
        O.AddPair('writer', TJSONNumber.Create(pThread * SAVES_PER_THREAD + pRound));
        WriteJsonFileAtomic(Target, O);
      finally
        O.Free;
      end;
    end);
end;

procedure THygEnsureDirTests.ParallelSettingsSavesNeverLoseTheFile;
begin
  var Anchor: string:= TDLTemp.NewTestDir('HygTemp', 'setsave');
  var Stores: TArray<TProjectSettings>:= nil;
  try
    Stores:= [TProjectSettings.Create(Anchor)];
    Stores[0].SetValue('reportsDir', 'start', False);
    while Length(Stores) < SAVE_THREADS do Stores:= Stores + [TProjectSettings.Create(Anchor)];
    var Target: string:= TPath.Combine(Anchor, '_D-RAG\drag-lint-project.json');
    Assert.IsTrue(TFile.Exists(Target), 'the settings file of the first save');
    RaceSaves(Target, procedure(pThread, pRound: Integer)
      begin
        Stores[pThread].SetValue('reportsDir', Format('r%d-%d', [pThread, pRound]), False);
      end);
  finally
    for var S: TProjectSettings in Stores do S.Free;
  end;
end;

procedure THygUndeletedTests.DropReportsHeldFolder;
begin
  var R: TDLTempRun:= PrivateRun(True);
  try
    R.EnterTest;
    var Dir: string:= R.NewTestDir('TFix', 'held');
    var Pinned: string:= TPath.Combine(Dir, 'pinned');
    TDirectory.CreateDirectory(Pinned);
    TFile.WriteAllText(TPath.Combine(Pinned, 'x.sqlite'), 'x');
    { An in-process open file does not keep its folder on this platform (the delete goes through);
      the process cwd does -- the shape a straggler leaves when it sits in a work folder. }
    var OldCwd: string:= GetCurrentDir;
    Assert.IsTrue(SetCurrentDir(Pinned), 'precondition: cwd into the folder');
    try
      Assert.IsTrue(R.DropLater(Dir), 'given back twice is given back once');
      R.LeaveTest(False);
      Assert.IsTrue(TDirectory.Exists(Dir), 'precondition: the pinned folder survives the delete');
      var Notes: TArray<string>:= R.TakeUndeleted;
      Assert.AreEqual(1, Integer(Length(Notes)), 'the folder that could not be deleted is reported, once');
      Assert.Contains(Notes[0], Dir, 'the note names the folder');
      Assert.Contains(Notes[0], 'pinned', 'the note names what is left in it');
      Assert.AreEqual(1, R.UndeletedTotal, 'the run total counts it');
    finally
      SetCurrentDir(OldCwd);
    end;
    R.EndRun;
    Assert.IsFalse(TDirectory.Exists(R.Root), 'released: the run end deletes it');
    Assert.AreEqual(0, Integer(Length(R.TakeUndeleted)), 'and reports nothing');
  finally
    R.Free;
  end;
end;

procedure THygUndeletedTests.ResultMessageCarriesUndeleted;
begin
  Assert.AreEqual('boom', TDLRunLogger.WithUndeleted('boom', []), 'no notes: message unchanged');
  Assert.AreEqual('undeleted: dirA -- left: a.sqlite', TDLRunLogger.WithUndeleted('', ['dirA -- left: a.sqlite']),
    'a pass names its undeleted folder');
  Assert.AreEqual('boom | undeleted: A; B', TDLRunLogger.WithUndeleted('boom', ['A', 'B']), 'after the failure text');
end;

initialization
  TDUnitX.RegisterTestFixture(THygTempTests);
  TDUnitX.RegisterTestFixture(THygUndeletedTests);
  TDUnitX.RegisterTestFixture(THygEnsureDirTests);

end.
