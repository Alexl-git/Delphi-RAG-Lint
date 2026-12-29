unit DLT.V220fixergate.Gate;

/// <summary>The compile gate's baseline-build cache (2.2 FIXERGATE): a loop of one-file gated rewrites pays for ONE
/// baseline build. White box over ApplyGated on scratch copies of v220d07\fixtures\gn, and over the cache unit itself.
/// Count of baseline builds = count of baseline.log files in the runs' log folders (a build writes one; a reused
/// baseline writes none).</summary>
/// <remarks>The build tests hold a TT4eDcc slot and pass (SKIP text) without rsvars.bat. Category v220fixergate.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e8.Common;

type
  /// <summary>ApplyGated baseline reuse, and the cache unit's own contract.</summary>
  [TestFixture]
  [Category('v220fixergate')]
  TDLV220fixergateGateTest = class
  strict private
    FFx: TT4e8Fx;
    FOldCacheDir: string;
    FOldOff: string;
    function CopyFixture(const pName: string): string;
    function CopyWithLibrary(const pName: string; out pLib: string): string;
  public
    /// <summary>Makes the scratch owner and points the cache at a scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees it and restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Three one-file rewrites in a row: ONE baseline.log in the three log folders (the first run's), runs 2 and
    /// 3 report BaselineCached, every run still applied with its own after-build.</summary>
    [Test] procedure ThreeFileLoopBuildsOneBaseline;
    /// <summary>A hand edit between two runs changes the tree: the second run builds its own baseline.</summary>
    [Test] procedure HandEditBetweenRunsIsAMiss;
    /// <summary>A rewrite that does not compile is refused, names the broken file in its first error and is rolled back
    /// byte-equal; the next run still reuses the baseline (the tree is the same again).</summary>
    [Test] procedure FailedRunNamesTheFileAndKeepsTheCache;
    /// <summary>DRAGLINT_GATE_NO_BASELINE_CACHE=1: every run builds its baseline (control for the reuse tests).</summary>
    [Test] procedure SwitchOffBuildsEveryBaseline;
    /// <summary>Fingerprint: same content = same print after a touch; a changed byte, a new .pas and a removed .pas
    /// change it; a .res file and a build-output folder do not.</summary>
    [Test] procedure FingerprintIsContentNotMtime;
    /// <summary>Store then load: the messages come back field for field; a different fingerprint, a damaged file and a
    /// build that was not Ok are misses.</summary>
    [Test] procedure EntryRoundTripAndMisses;
    /// <summary>The inputs fingerprint (2.2 FIXERGATE2): a unit in a search-path folder OUTSIDE the tree changes the
    /// baseline key when its content, its mtime or its folder listing changes, and does not when nothing changed; a change
    /// of the tree alone still changes the key.</summary>
    [Test] procedure SearchPathFolderChangeChangesTheKey;
    /// <summary>A gated run, then a library file on the project's search path edited, then a second run: the second run
    /// builds its own baseline (a stale baseline is not reused). Control: an unchanged library is a hit.</summary>
    [Test] procedure LibraryChangeBetweenRunsIsAMiss;
    /// <summary>No platform given (2.13): a project whose own platform is Win32 is built, and its baseline kept, for Win32; one
    /// that says Win64 for Win64. A platform that is given wins.</summary>
    [Test] procedure NoPlatformGivenTakesTheProjectsOwn;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4e.Dcc,
  DRagLint.Core.Model,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.GateBaselineCache;

const
  FIXTURE = 'tests\dltester\areas\v220d07\fixtures\gn';
  SKIP_TEXT = 'SKIP the build half: no rsvars.bat';
  CRLF = #13#10;

function Ansi(const pText: string): TBytes;
begin
  Result:= TEncoding.ANSI.GetBytes(pText);
end;

function TDLV220fixergateGateTest.CopyFixture(const pName: string): string;
begin
  Result:= FFx.P(pName);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Result);
end;

procedure TDLV220fixergateGateTest.SetupFixture;
begin
  FFx:= TT4e8Fx.Create('v220fixergate');
  FOldCacheDir:= GetEnvironmentVariable(CGateCacheDirVar);
  FOldOff:= GetEnvironmentVariable(CGateCacheOffVar);
  SetEnvironmentVariable(PChar(CGateCacheDirVar), PChar(FFx.P('cache')));
  SetEnvironmentVariable(PChar(CGateCacheOffVar), nil);
end;

procedure TDLV220fixergateGateTest.TearDownFixture;
begin
  SetEnvironmentVariable(PChar(CGateCacheDirVar), if FOldCacheDir = '' then nil else PChar(FOldCacheDir));
  SetEnvironmentVariable(PChar(CGateCacheOffVar), if FOldOff = '' then nil else PChar(FOldOff));
  FreeAndNil(FFx);
end;

{ One gated run that rewrites GnMain.pas: the fixture text plus pTail (a comment, or a statement that breaks). }
function RunOne(const pDir, pTag, pTail: string; out pLogDir: string): TGateOutcome;
begin
  var Req:= Default(TGateRequest);
  Req.Project:= TPath.Combine(pDir, 'Gn.dproj');
  Req.Platform:= 'win64';
  Req.Verb:= 'v220fixergate';
  Req.Header:= '[v220fixergate] ' + pTag;
  pLogDir:= TPath.Combine(pDir, '..\' + ExtractFileName(pDir) + '_logs_' + pTag);
  Req.LogDir:= pLogDir;
  var Old:= TFile.ReadAllText(TPath.Combine(pDir, 'GnMain.pas'), TEncoding.ANSI);
  var New:= Old.Replace('end.', pTail + 'end.');
  var F:= Default(TGateFile);
  F.Path:= TPath.Combine(pDir, 'GnMain.pas');
  F.Bytes:= Ansi(New);
  Req.Files:= [F];
  Result:= ApplyGated(Req);
end;

function BaselineLogs(const pLogDirs: array of string): Integer;
begin
  Result:= 0;
  for var D: string in pLogDirs do
    if TFile.Exists(TPath.Combine(D, 'baseline.log')) then Inc(Result);
end;

procedure TDLV220fixergateGateTest.ThreeFileLoopBuildsOneBaseline;
var
  L1, L2, L3: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('three');
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    var O1:= RunOne(Dir, 'r1', '{ one }' + CRLF, L1);
    var O2:= RunOne(Dir, 'r2', '{ two }' + CRLF, L2);
    var O3:= RunOne(Dir, 'r3', '{ three }' + CRLF, L3);
    Assert.IsTrue(O1.Applied, 'run 1: ' + O1.Refusal + ': ' + O1.Detail);
    Assert.IsTrue(O2.Applied, 'run 2: ' + O2.Refusal + ': ' + O2.Detail);
    Assert.IsTrue(O3.Applied, 'run 3: ' + O3.Refusal + ': ' + O3.Detail);
    Assert.IsFalse(O1.BaselineCached, 'run 1 has no cache entry yet');
    Assert.IsTrue(O2.BaselineCached, 'run 2 reuses run 1''s build 2');
    Assert.IsTrue(O3.BaselineCached, 'run 3 reuses run 2''s build 2');
    Assert.AreEqual<Int64>(1, BaselineLogs([L1, L2, L3]), 'one baseline build in the three gate logs');
    Assert.IsTrue(O3.AfterBuilt and O3.After.Ok, 'the after-build ran and was clean in the last run');
    Assert.IsTrue(Length(TDirectory.GetFiles(L3, '*.log')) > 0, 'run 3 has an after-build log');
    Assert.IsTrue(TFile.ReadAllText(TPath.Combine(Dir, 'GnMain.pas')).Contains('{ three }'), 'the last rewrite is on disk');
  finally
    Held:= nil;
  end;
end;

procedure TDLV220fixergateGateTest.HandEditBetweenRunsIsAMiss;
var
  L1, L2: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('handedit');
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    var O1:= RunOne(Dir, 'r1', '{ one }' + CRLF, L1);
    TFile.AppendAllText(TPath.Combine(Dir, 'GnMain.pas'), CRLF + '{ edited by hand }' + CRLF, TEncoding.ANSI);
    var O2:= RunOne(Dir, 'r2', '{ two }' + CRLF, L2);
    Assert.IsTrue(O1.Applied and O2.Applied, O1.Detail + ' / ' + O2.Detail);
    Assert.IsFalse(O2.BaselineCached, 'the tree changed between the runs');
    Assert.AreEqual<Int64>(2, BaselineLogs([L1, L2]), 'both runs built a baseline');
  finally
    Held:= nil;
  end;
end;

procedure TDLV220fixergateGateTest.FailedRunNamesTheFileAndKeepsTheCache;
var
  L1, L2, L3: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('failed');
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    var O1:= RunOne(Dir, 'r1', '{ one }' + CRLF, L1);
    var Before:= TFile.ReadAllBytes(TPath.Combine(Dir, 'GnMain.pas'));
    var O2:= RunOne(Dir, 'r2', 'procedure Broken;' + CRLF + 'begin' + CRLF + '  NoSuchIdentifierFg;' + CRLF + 'end;' + CRLF, L2);
    Assert.IsTrue(O1.Applied, O1.Detail);
    Assert.IsFalse(O2.Applied, 'a broken rewrite is refused');
    Assert.AreEqual<string>(CGateCompileError, O2.Refusal, O2.Detail);
    Assert.IsTrue(O2.BaselineCached, 'the broken run still reused the baseline');
    Assert.IsTrue(O2.RolledBack, 'rolled back: ' + O2.Detail);
    Assert.IsTrue(Length(O2.After.Errors) > 0, 'the errors are reported');
    Assert.IsTrue(O2.After.Errors[0].Contains('GnMain.pas'), 'the first error names the broken file: ' + O2.After.Errors[0]);
    var After:= TFile.ReadAllBytes(TPath.Combine(Dir, 'GnMain.pas'));
    Assert.IsTrue((Length(After) = Length(Before)) and CompareMem(@After[0], @Before[0], Length(Before)), 'the file is byte-equal after the rollback');
    var O3:= RunOne(Dir, 'r3', '{ three }' + CRLF, L3);
    Assert.IsTrue(O3.Applied, O3.Detail);
    Assert.IsTrue(O3.BaselineCached, 'the restored tree is the cached one: a rollback is no change');
    Assert.AreEqual<Int64>(1, BaselineLogs([L1, L2, L3]), 'one baseline build for the whole sequence');
  finally
    Held:= nil;
  end;
end;

procedure TDLV220fixergateGateTest.SwitchOffBuildsEveryBaseline;
var
  L1, L2: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Dir:= CopyFixture('off');
  SetEnvironmentVariable(PChar(CGateCacheOffVar), '1');
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    var O1:= RunOne(Dir, 'r1', '{ one }' + CRLF, L1);
    var O2:= RunOne(Dir, 'r2', '{ two }' + CRLF, L2);
    Assert.IsTrue(O1.Applied and O2.Applied, O1.Detail + ' / ' + O2.Detail);
    Assert.IsFalse(O2.BaselineCached, 'cache switched off');
    Assert.AreEqual<Int64>(2, BaselineLogs([L1, L2]), 'a baseline build per run');
  finally
    Held:= nil;
    SetEnvironmentVariable(PChar(CGateCacheOffVar), nil);
  end;
end;

procedure TDLV220fixergateGateTest.FingerprintIsContentNotMtime;
begin
  var Dir:= CopyFixture('print');
  var Proj:= TPath.Combine(Dir, 'Gn.dproj');
  var A:= GateTreeFingerprint(Proj);
  Assert.AreEqual<Integer>(40, Length(A), 'SHA-1 hex');  // dl:ok large-magic-number@e675 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  TFile.SetLastWriteTime(TPath.Combine(Dir, 'GnMain.pas'), IncDay(Now, 1));
  Assert.AreEqual<string>(A, GateTreeFingerprint(Proj), 'a touch is no change');
  TFile.WriteAllText(TPath.Combine(Dir, 'Gn.res'), 'x');
  TDirectory.CreateDirectory(TPath.Combine(Dir, 'Win64'));
  TFile.WriteAllText(TPath.Combine(Dir, 'Win64\Out.pas'), 'x');
  Assert.AreEqual<string>(A, GateTreeFingerprint(Proj), 'a .res file and a build-output folder are not sources');
  TFile.AppendAllText(TPath.Combine(Dir, 'GnMain.pas'), ' ', TEncoding.ANSI);
  var B:= GateTreeFingerprint(Proj);
  Assert.AreNotEqual<string>(A, B, 'one byte changes it');
  TFile.WriteAllText(TPath.Combine(Dir, 'New.pas'), 'x');
  var C:= GateTreeFingerprint(Proj);
  Assert.AreNotEqual<string>(B, C, 'a new unit changes it');
  TFile.Delete(TPath.Combine(Dir, 'New.pas'));
  Assert.AreEqual<string>(B, GateTreeFingerprint(Proj), 'removing it again restores it');
end;

{ A copy of the fixture whose project reads a library folder BESIDE it (outside the project folder, so outside the tree
  fingerprint): returns the project folder; pLib is the library folder. }
function TDLV220fixergateGateTest.CopyWithLibrary(const pName: string; out pLib: string): string;
begin
  Result:= CopyFixture(pName);
  pLib:= FFx.P(pName + '_lib');
  TDirectory.CreateDirectory(pLib);
  TFile.WriteAllText(TPath.Combine(pLib, 'GnLib.pas'), 'unit GnLib;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'end.' + CRLF, TEncoding.ANSI);
  var Proj:= TPath.Combine(Result, 'Gn.dproj');
  var Text:= TFile.ReadAllText(Proj, TEncoding.ANSI);
  Assert.IsTrue(Text.Contains('<DCC_E>false</DCC_E>'), 'the fixture project carries the anchor line');
  TFile.WriteAllText(Proj, Text.Replace('<DCC_E>false</DCC_E>', '<DCC_E>false</DCC_E><DCC_UnitSearchPath>..\' + ExtractFileName(pLib) + ';$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'), TEncoding.ANSI);
end;

procedure TDLV220fixergateGateTest.SearchPathFolderChangeChangesTheKey;
begin
  var Lib: string;
  var Dir:= CopyWithLibrary('inputs', Lib);
  var Proj:= TPath.Combine(Dir, 'Gn.dproj');
  var Unit_:= TPath.Combine(Lib, 'GnLib.pas');
  var A:= GateBaselineKey(Proj, 'win64');
  Assert.AreEqual<Integer>(40, Length(A), 'SHA-1 hex');
  Assert.AreEqual<string>(A, GateBaselineKey(Proj, 'win64'), 'nothing changed: the same key (a hit)');
  Assert.AreEqual<string>(GateInputsFingerprint(Proj, 'win64'), GateInputsFingerprint(Proj, 'Win64'), 'the platform is case-blind');
  { content change of the same length: caught through the mtime of the listing }
  TFile.SetLastWriteTime(Unit_, IncMinute(TFile.GetLastWriteTime(Unit_), 5));
  var B:= GateBaselineKey(Proj, 'win64');
  Assert.AreNotEqual<string>(A, B, 'a library file with a new mtime changes the key');
  TFile.AppendAllText(Unit_, '{ x }', TEncoding.ANSI);
  var C:= GateBaselineKey(Proj, 'win64');
  Assert.AreNotEqual<string>(B, C, 'a library file with a new size changes the key');
  TFile.WriteAllText(TPath.Combine(Lib, 'GnLib2.pas'), 'x', TEncoding.ANSI);
  Assert.AreNotEqual<string>(C, GateBaselineKey(Proj, 'win64'), 'a new unit in the folder changes the key');
  { control: the tree alone still moves the key, the library listing alone does not touch the tree fingerprint }
  var Tree:= GateTreeFingerprint(Proj);
  TFile.WriteAllText(TPath.Combine(Lib, 'GnLib3.pas'), 'x', TEncoding.ANSI);
  Assert.AreEqual<string>(Tree, GateTreeFingerprint(Proj), 'the library is outside the tree fingerprint');
  var D:= GateBaselineKey(Proj, 'win64');
  TFile.AppendAllText(TPath.Combine(Dir, 'GnMain.pas'), ' ', TEncoding.ANSI);
  Assert.AreNotEqual<string>(D, GateBaselineKey(Proj, 'win64'), 'a tree change changes the key');
  Assert.AreNotEqual<string>(GateInputsFingerprint(Proj, 'win64'), GateInputsFingerprint(TPath.Combine(CopyFixture('inputs0'), 'Gn.dproj'), 'win64'), 'a project without the library path has other inputs');
end;

procedure TDLV220fixergateGateTest.LibraryChangeBetweenRunsIsAMiss;
var
  L1, L2, L3: string;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass(SKIP_TEXT);
    Exit;
  end;
  var Lib: string;
  var Dir:= CopyWithLibrary('libmiss', Lib);
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    var O1:= RunOne(Dir, 'r1', '{ one }' + CRLF, L1);
    var O2:= RunOne(Dir, 'r2', '{ two }' + CRLF, L2);
    TFile.AppendAllText(TPath.Combine(Lib, 'GnLib.pas'), CRLF + '{ a library change }' + CRLF, TEncoding.ANSI);
    var O3:= RunOne(Dir, 'r3', '{ three }' + CRLF, L3);
    Assert.IsTrue(O1.Applied and O2.Applied and O3.Applied, O1.Detail + ' / ' + O2.Detail + ' / ' + O3.Detail);
    Assert.IsTrue(O2.BaselineCached, 'control: an unchanged library is a hit');
    Assert.IsFalse(O3.BaselineCached, 'a library file changed between the runs: its own baseline');
    Assert.AreEqual<Int64>(2, BaselineLogs([L1, L2, L3]), 'baseline builds: run 1 and run 3');
  finally
    Held:= nil;
  end;
end;

procedure TDLV220fixergateGateTest.NoPlatformGivenTakesTheProjectsOwn;
const
  MARKER = '<Platform Condition="''$(Platform)''==''''">';
begin
  var Dir:= CopyFixture('platform');
  var Proj:= TPath.Combine(Dir, 'Gn.dproj');
  Assert.AreEqual<string>(GateCacheFile(Proj, 'win64'), GateCacheFile(Proj, ''), 'control: a project that says Win64');
  TFile.WriteAllText(Proj, TFile.ReadAllText(Proj, TEncoding.ANSI).Replace(MARKER + 'Win64', MARKER + 'Win32'), TEncoding.ANSI);
  Assert.AreEqual<string>(GateCacheFile(Proj, 'win32'), GateCacheFile(Proj, ''), 'the baseline of a project that says Win32');
  Assert.AreEqual<string>(GateInputsFingerprint(Proj, 'win32'), GateInputsFingerprint(Proj, ''), 'its inputs');
  if not TT4eDcc.Available then Exit;
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- the reference IS the held compiler slot
  try
    Assert.Contains(RunMsBuild(Proj, '', FFx.P('platform_own.log')).Log, 'Delphi for Win32', 'the build');
    Assert.Contains(RunMsBuild(Proj, 'win64', FFx.P('platform_given.log')).Log, 'Delphi for Win64', 'a platform that is given');
  finally
    Held:= nil;
  end;
end;

procedure TDLV220fixergateGateTest.EntryRoundTripAndMisses;
begin
  var Dir:= CopyFixture('entry');
  var File_:= GateCacheFile(TPath.Combine(Dir, 'Gn.dproj'), 'Win64');
  Assert.AreEqual<string>(File_, GateCacheFile(TPath.Combine(Dir, 'Gn.dproj'), ''), 'win64 is the default platform');
  Assert.AreNotEqual<string>(File_, GateCacheFile(TPath.Combine(Dir, 'Gn.dproj'), 'win32'), 'a platform of its own');
  var B:= Default(TBuildOutcome);
  B.Ok:= True;
  var M:= Default(TCompilerFinding);
  M.RawPath:= 'C:\x\GnMain.pas';  // dl:ok hardcoded-absolute-path@a8f2 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  M.Code:= 'H2077';
  M.Severity:= 'Hint';
  M.LineNo:= 12;
  M.ColNo:= 3;
  M.Message:= 'Value assigned to ''X'' never used';
  B.Messages:= [M];
  StoreGateBaseline(File_, 'abc', B);
  var Got: TBuildOutcome;
  Assert.IsTrue(TryLoadGateBaseline(File_, 'abc', Got), 'hit');
  Assert.IsTrue(Got.Ok, 'Ok');
  Assert.AreEqual<Int64>(1, Length(Got.Messages), 'one message');
  Assert.AreEqual<string>(M.Message, Got.Messages[0].Message);
  Assert.AreEqual<string>(M.Code + '|' + M.Severity + '|' + M.RawPath, Got.Messages[0].Code + '|' + Got.Messages[0].Severity + '|' + Got.Messages[0].RawPath);
  Assert.AreEqual<Integer>(M.LineNo * 100 + M.ColNo, Got.Messages[0].LineNo * 100 + Got.Messages[0].ColNo);
  Assert.IsFalse(TryLoadGateBaseline(File_, 'abd', Got), 'another fingerprint is a miss');
  Assert.IsFalse(Got.Ok, 'a miss leaves an empty outcome');
  TFile.WriteAllText(File_, '{ damaged', TEncoding.UTF8);
  Assert.IsFalse(TryLoadGateBaseline(File_, 'abc', Got), 'a damaged entry is a miss');
  TFile.Delete(File_);
  B.Ok:= False;
  StoreGateBaseline(File_, 'abc', B);
  Assert.IsFalse(TFile.Exists(File_), 'a build that was not Ok is not stored');
  B.Ok:= True;
  B.TimedOut:= True;
  StoreGateBaseline(File_, 'abc', B);
  Assert.IsFalse(TFile.Exists(File_), 'a timed-out build is not stored');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220fixergateGateTest);

end.
