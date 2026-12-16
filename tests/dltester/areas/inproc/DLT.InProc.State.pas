unit DLT.InProc.State;

/// <summary>INPROC (1.66): an engine run IN-PROCESS -- DLTester1, the MCP / IDE hosts -- must not
/// carry state from one verb call into the next. One test per reported leak, each a pair of calls
/// in this one process.</summary>
/// <remarks>Reports: DTEST1b REPORT-FINAL (lint --fix twice, lint-all keeps the DB open, document
/// cache), DTEST2a (index lock, once-per-process note, document after an in-process index, warm
/// dead-pid race, dl:ok inside a ''' string). Every test runs its verbs through TDLEngine (route W)
/// unless it names the process boundary it checks. Category inproc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Two verb calls, one process: the second must not see the first's leftovers.</summary>
  [TestFixture]
  [Category('inproc')]
  TDLInProcStateTest = class
  public
    /// <summary>Defect 4: an in-process `index` gives back &lt;db&gt;.indexing.lock when it returns.</summary>
    [Test]
    procedure IndexReleasesItsLock;
    /// <summary>Defect 3: an in-process `lint-all --db` closes the database when it returns (the file can be renamed).</summary>
    [Test]
    procedure LintAllClosesTheDb;
    /// <summary>Defect 6: a spawned engine can re-index a database an in-process `index` built.</summary>
    [Test]
    procedure SpawnedIndexAfterInProcessIndex;
    /// <summary>Defect 5: `NOTE: no index owns` is printed by EVERY in-process run, not once per process.</summary>
    [Test]
    procedure NoOwnerNoteEveryRun;
    /// <summary>Defect 2: a second in-process `lint --fix --apply` of the SAME path fixes it again.</summary>
    [Test]
    procedure SecondFixOfSamePath;
    /// <summary>Defect 1: doc-fact memos follow the store's identity: `hover` on database B after
    /// `document` on database A names B's callers, never A's.</summary>
    [Test]
    procedure HoverAfterDocumentOtherDb;
    /// <summary>Defect 7: a rules-*.json.tmp-&lt;pid&gt; whose writer has EXITED is swept even while a
    /// handle to that process is still open (the pid stays openable).</summary>
    [Test]
    procedure SweepDeletesExitedWriterTmp;
    /// <summary>Defect 8: `// dl:ok` text inside a ''' multi-line string literal is not a marker, so
    /// review-marker-unused does not fire there (control: a real unused marker after it does).</summary>
    [Test]
    procedure MarkerTextInMultilineStringIsNotAMarker;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Lint.RuleCache;  // dl:ok used-unit-not-resolvable@a3df -- REVIEWED 2026-12-03 INPROC: engine unit found through DLTester1's search path (..\..\src\lint), not a .dpr member; the tester builds and links it

const
  SPAWN_TIMEOUT_MS = 120000;
  CR = #13#10;

/// <summary>Writes a one-routine unit into pDir.</summary>
procedure PutUnit(const pDir, pName: string);
begin
  TDirectory.CreateDirectory(pDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pDir, pName + '.pas'),
    'unit ' + pName + ';' + CR + 'interface' + CR + 'procedure P' + pName + ';' + CR + 'implementation' + CR +
    'procedure P' + pName + ';' + CR + 'begin' + CR + 'end;' + CR + 'end.' + CR);
end;

/// <summary>Indexes pSrc into pDb in-process and asserts exit 0.</summary>
procedure IndexInProc(const pSrc, pDb, pWork: string);
begin
  var R: TDLRunResult:= TDLEngine.Run(['index', pSrc, '--db', pDb], pWork);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.Both);
end;

/// <summary>Counts the lines of pText that contain pNeedle.</summary>
function CountLines(const pText, pNeedle: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if L.Contains(pNeedle) then
      Inc(Result);
end;

procedure TDLInProcStateTest.IndexReleasesItsLock;
begin
  var Work: string:= TDLWorkDir.New('inproc-lock');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    PutUnit(Src, 'uLk');
    var Db: string:= TPath.Combine(Work, 'lk.sqlite');
    IndexInProc(Src, Db, Work);
    Assert.IsFalse(TFile.Exists(Db + '.indexing.lock'), 'the index lock is still held after the in-process index returned');
    { the second in-process index of the same database must also work (positive control) }
    IndexInProc(Src, Db, Work);
    Assert.IsFalse(TFile.Exists(Db + '.indexing.lock'), 'the index lock is held after the SECOND in-process index');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.LintAllClosesTheDb;
begin
  var Work: string:= TDLWorkDir.New('inproc-lintall');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    PutUnit(Src, 'uLa');
    var Db: string:= TPath.Combine(Work, 'la.sqlite');
    IndexInProc(Src, Db, Work);
    var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', Db, '--output', TPath.Combine(Work, 'report.txt')], Work);
    Assert.IsTrue(R.ExitCode in [0, 1], 'lint-all exit ' + R.ExitCode.ToString + ': ' + R.Both);
    var Moved: string:= Db + '.moved';
    Assert.IsTrue(MoveFile(PChar(Db), PChar(Moved)), 'the database is still open after lint-all returned: ' +
      SysErrorMessage(GetLastError));
    { the same for `lint <file> --db` (its flow pass held the store through a closure cycle) }
    Assert.IsTrue(MoveFile(PChar(Moved), PChar(Db)), 'move back');
    R:= TDLEngine.Run(['lint', TPath.Combine(Src, 'uLa.pas'), '--db', Db], Work);
    Assert.IsTrue(R.ExitCode in [0, 1], 'lint exit ' + R.ExitCode.ToString + ': ' + R.Both);
    Assert.IsTrue(MoveFile(PChar(Db), PChar(Moved)), 'the database is still open after lint <file> returned: ' +
      SysErrorMessage(GetLastError));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.SpawnedIndexAfterInProcessIndex;
begin
  var Exe: string:= TDLPaths.EngineExe;
  Assert.IsTrue(Exe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('inproc-spawn');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    PutUnit(Src, 'uSp');
    var Db: string:= TPath.Combine(Work, 'sp.sqlite');
    IndexInProc(Src, Db, Work);
    PutUnit(Src, 'uSq');
    var P: TDLProcResult:= TDLProcess.Run(Exe, ['index', Src, '--db', Db], Work, SPAWN_TIMEOUT_MS);
    Assert.AreEqual(0, P.ExitCode, 'spawned index after an in-process index: ' + P.StdOut + P.StdErr);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.NoOwnerNoteEveryRun;
begin
  var Work: string:= TDLWorkDir.New('inproc-note');
  try
    var Proj: string:= TPath.Combine(Work, 'proj');
    TDirectory.CreateDirectory(Proj);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Proj, 'App.dproj'),
      '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>' + CR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Proj, 'App.dpr'), 'program App;' + CR + 'begin' + CR + 'end.' + CR);
    var Dproj: string:= TPath.Combine(Proj, 'App.dproj');
    var First: string:= TDLEngine.Run(['lint-all', '--project', Dproj, '--no-create'], Work).Both;
    var Second: string:= TDLEngine.Run(['lint-all', '--project', Dproj, '--no-create'], Work).Both;
    Assert.AreEqual(1, CountLines(First, 'no index owns'), 'first run (positive control): ' + First);
    Assert.AreEqual(1, CountLines(Second, 'no index owns'), 'second in-process run: ' + Second);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.SecondFixOfSamePath;
const
  { a flow-backed fix: its finding comes off the parse-tree cache, keyed by path alone }
  RULE = 'redundant-continue-exit';
  FIXTURE = 'tests\autofix\fixtures\redundant-continue-exit\basic';
begin
  var Work: string:= TDLWorkDir.New('inproc-fix');
  try
    var F: string:= TPath.Combine(Work, 'basic.pas');
    TFile.Copy(TDLPaths.Repo(FIXTURE + '.pas'), F, True);
    var First: TDLRunResult:= TDLEngine.Run(['lint', '--file', F, '--fix', '--fix-rule', RULE, '--apply', '--no-backup'], Work);
    Assert.AreEqual(TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '.fixed.pas')), TFile.ReadAllText(F),
      'first fix (positive control): ' + First.Both);
    { the SAME path again, same process: the fixed file has nothing left to fix }
    var Second: TDLRunResult:= TDLEngine.Run(['lint', '--file', F, '--fix', '--fix-rule', RULE, '--apply', '--no-backup'], Work);
    Assert.Contains(Second.Both, 'autofix: no fixable findings', 'second fix of the same path is a no-op: ' + Second.Both);
    Assert.AreEqual(TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '.fixed.pas')), TFile.ReadAllText(F),
      'second fix left the bytes unchanged');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

const
  SRC_A =
    'unit UnitX;' + CR + CR + 'interface' + CR + CR + 'procedure Target;' + CR + CR + 'implementation' + CR + CR +
    'procedure Target;' + CR + 'begin' + CR + 'end;' + CR + CR +
    'procedure CallerAlpha;' + CR + 'begin' + CR + '  Target;' + CR + 'end;' + CR + CR + 'end.' + CR;
  SRC_B =
    'unit UnitX;' + CR + CR + 'interface' + CR + CR + 'procedure Target;' + CR + CR + 'implementation' + CR + CR +
    'procedure Pad1;' + CR + 'begin' + CR + 'end;' + CR + CR +
    'procedure Pad2;' + CR + 'begin' + CR + 'end;' + CR + CR +
    'procedure Target;' + CR + 'begin' + CR + 'end;' + CR + CR +
    'procedure CallerBeta;' + CR + 'begin' + CR + '  Target;' + CR + 'end;' + CR + CR + 'end.' + CR;

procedure TDLInProcStateTest.HoverAfterDocumentOtherDb;
begin
  var Work: string:= TDLWorkDir.New('inproc-doc');
  try
    var DbA: string:= TPath.Combine(Work, 'A.sqlite');
    var DbB: string:= TPath.Combine(Work, 'B.sqlite');
    TDirectory.CreateDirectory(TPath.Combine(Work, 'A'));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'B'));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(TPath.Combine(Work, 'A'), 'UnitX.pas'), SRC_A);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(TPath.Combine(Work, 'B'), 'UnitX.pas'), SRC_B);
    IndexInProc(TPath.Combine(Work, 'A'), DbA, Work);
    IndexInProc(TPath.Combine(Work, 'B'), DbB, Work);
    var D: TDLRunResult:= TDLEngine.Run(['document', '--qname', 'UnitX.Target', '--db', DbA], Work);
    Assert.AreEqual(0, D.ExitCode, 'document A: ' + D.Both);
    Assert.Contains(D.StdOut, 'CallerAlpha', 'document A names its caller (positive control)');
    var H: TDLRunResult:= TDLEngine.Run(['hover', '--qname', 'UnitX.Target', '--db', DbB, '--format', 'md'], Work);
    Assert.AreEqual(0, H.ExitCode, 'hover B: ' + H.Both);
    Assert.DoesNotContain(H.StdOut, 'CallerAlpha', 'hover on B names A''s caller: ' + H.StdOut);
    Assert.Contains(H.StdOut, 'CallerBeta', 'hover on B names its own caller: ' + H.StdOut);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.SweepDeletesExitedWriterTmp;
const
  WAIT_MS = 30000;
begin
  var Work: string:= TDLWorkDir.New('inproc-sweep');
  var OldCache: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR');
  SetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR', PChar(Work));
  try
    var Db: string:= TPath.Combine(Work, 'w.sqlite');
    var Cache: string:= TRuleCache.PathFor(Db);
    Assert.IsTrue(Cache <> '', 'no rule-cache path');
    TDirectory.CreateDirectory(ExtractFileDir(Cache));
    var Si: TStartupInfo;
    var Pi: TProcessInformation;
    var App: string:= GetEnvironmentVariable('ComSpec');
    var Cmd: string:= '"' + App + '" /c exit';
    UniqueString(Cmd);
    FillChar(Si, SizeOf(Si), 0);
    Si.cb:= SizeOf(Si);
    Assert.IsTrue(CreateProcess(PChar(App), PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, nil, Si, Pi), 'spawn cmd');
    try
      WaitForSingleObject(Pi.hProcess, WAIT_MS);
      { Pi.hProcess stays OPEN here: the writer has exited, but its pid is still openable -- the
        moment a console host or a debugger still holds a handle (the DTEST2a race). }
      var DeadTmp: string:= Cache + '.tmp-' + IntToStr(Pi.dwProcessId);
      var LiveTmp: string:= Cache + '.tmp-' + IntToStr(GetCurrentProcessId);
      TFile.WriteAllText(DeadTmp, 'x');
      TFile.WriteAllText(LiveTmp, 'x');
      TRuleCache.SweepStaleTmp(Db);
      Assert.IsFalse(TFile.Exists(DeadTmp), 'the exited writer''s .tmp survived the sweep (pid ' + IntToStr(Pi.dwProcessId) + ')');
      Assert.IsTrue(TFile.Exists(LiveTmp), 'a live writer''s .tmp was swept (control)');
    finally
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR', if OldCache = '' then nil else PChar(OldCache));
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLInProcStateTest.MarkerTextInMultilineStringIsNotAMarker;
begin
  var Q3: string:= StringOfChar('''', 3);
  var Work: string:= TDLWorkDir.New('inproc-mlstr');
  try
    var F: string:= TPath.Combine(Work, 'uMl.pas');
    TDLWorkDir.WriteAsciiCrlf(F,
      'unit uMl;' + CR +
      'interface' + CR +
      'const' + CR +
      '  CText = ' + Q3 + CR +
      '    x := 1; // dl:ok magic-literal -- quoted inside a string, not a marker' + CR +
      '    { an open brace inside the string opens no comment' + CR +
      '    ' + Q3 + ';' + CR +
      'implementation' + CR +
      'procedure P;' + CR +
      'begin' + CR +
      'end; // dl:ok magic-literal -- control: a real marker with no finding' + CR +
      'end.' + CR);
    var R: TDLRunResult:= TDLEngine.Run(['lint', F, '--enable', 'magic-literal'], Work);  // a marker for a rule that is OFF is not judged (1.67 NOISEFIX)
    Assert.AreEqual(1, CountLines(R.StdOut, 'review-marker-unused'),
      'exactly ONE review-marker-unused (the real marker on line 11, not the string text on line 5): ' + R.Both);
    Assert.AreEqual(1, CountLines(R.StdOut, ':11:'), 'the one finding sits on line 11: ' + R.StdOut);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLInProcStateTest);

end.
