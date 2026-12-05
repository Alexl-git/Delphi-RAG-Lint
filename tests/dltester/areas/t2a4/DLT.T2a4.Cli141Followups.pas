unit DLT.T2a4.Cli141Followups;

/// <summary>1.41 lane "cli": four small CLI defects, one RED/GREEN check each: DST-LOGSTAMP (the index log's `stage: X --
/// started HH:MM:SS` is the real local clock), REVCT-OUTPUT (reverse-calltree --output F writes F, stdout stays free of
/// the tree), LOCK-TEXT (a lock refusal names the refused verb), WARM-TMP (warm-rule-cache deletes the .tmp-pid files of a
/// DEAD writer, keeps a live one's).</summary>
/// <remarks>Twin of tests\autotest\run_cli141_followups.ps1 (13 of 16 checks -> 13 tests, same expectations). NOT twinned:
/// SERVE-ALLDBS (3 checks: fixture + 2 serve assertions) -- `serve` reads stdin and runs as its own process, see
/// TWINNED.txt. DRAGLINT_RULE_CACHE_DIR is set for the run and restored. Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cli141_followups.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@fcc6 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a4')]
  TDLT2a4Cli141FollowupsTest = class
  strict private
    FWork: string;
    FIndexLog: string;
    FBefore: TDateTime;
    FAfter: TDateTime;
    FRevExit: Integer;
    FRevOut: string;
    FRevFile: string;
    FRevPlain: string;
    FPurgeExit: Integer;
    FPurgeText: string;
    FIndexLockText: string;
    FCacheFile: string;
    FDeadGone: Boolean;
    FDeadPid: Cardinal;
    FLiveKept: Boolean;
    function DeadPid: Cardinal;
    procedure Spawn(const pArgs: array of string);
  public
    /// <summary>Runs every command once (they share one index and one scratch folder).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>DST-LOGSTAMP: the index log has a "started HH:MM:SS" line.</summary>
    [Test] procedure LogHasStartedLine;
    /// <summary>DST-LOGSTAMP: the stamp is within 5 min of the real local clock.</summary>
    [Test] procedure StampIsLocalClock;
    /// <summary>REVCT-OUTPUT: exit 0.</summary>
    [Test] procedure RevCtExitsZero;
    /// <summary>REVCT-OUTPUT: the --output file exists.</summary>
    [Test] procedure RevCtFileExists;
    /// <summary>REVCT-OUTPUT: the file holds the tree root.</summary>
    [Test] procedure RevCtFileHoldsRoot;
    /// <summary>REVCT-OUTPUT: stdout names the file and does not carry the tree.</summary>
    [Test] procedure RevCtStdoutNamesFile;
    /// <summary>REVCT-OUTPUT POSITIVE CONTROL: without --output the tree is on stdout.</summary>
    [Test] procedure RevCtPlainHasTree;
    /// <summary>LOCK-TEXT: purge-locals is refused (exit 2).</summary>
    [Test] procedure PurgeLocalsRefused;
    /// <summary>LOCK-TEXT: the refusal names purge-locals.</summary>
    [Test] procedure RefusalNamesVerb;
    /// <summary>LOCK-TEXT POSITIVE CONTROL: index still says "ERROR: index:".</summary>
    [Test] procedure IndexRefusalKeepsItsName;
    /// <summary>WARM-TMP: warm-rule-cache wrote its cache file.</summary>
    [Test] procedure WarmWroteCacheFile;
    /// <summary>WARM-TMP: the dead writer's .tmp file is gone.</summary>
    [Test] procedure DeadWriterTmpGone;
    /// <summary>WARM-TMP POSITIVE CONTROL: a live pid's .tmp file is kept.</summary>
    [Test] procedure LiveWriterTmpKept;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2a4.Common;

function TDLT2a4Cli141FollowupsTest.DeadPid: Cardinal;
const
  WAIT_MS = 30000;
  MAX_TRIES = 50;
  SLEEP_MS = 100;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Cmd, App: string;
begin
  Result:= 0;
  App:= GetEnvironmentVariable('ComSpec');
  Cmd:= '"' + App + '" /c exit';
  UniqueString(Cmd);
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  if not CreateProcess(PChar(App), PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, nil, Si, Pi) then Exit;
  try
    WaitForSingleObject(Pi.hProcess, WAIT_MS);
    Result:= Pi.dwProcessId;
  finally
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
  // the kernel keeps an exited pid openable until every handle to it is gone (a console host may hold one for a moment):
  // wait (bounded) until it is really gone, or the engine rightly treats it as a live writer
  for var Try_: Integer:= 1 to MAX_TRIES do
  begin
    var H: THandle:= OpenProcess(SYNCHRONIZE, False, Result);
    if H = 0 then Break;
    CloseHandle(H);
    Sleep(SLEEP_MS);
  end;
end;

const
  HALF_DAY_S = 12 * 3600;
  MAX_OFF_S = 300;  // the stamp may differ from the real clock by under five minutes

// WARM-TMP is a process-level cleanup contract: the engine must see the tester as ANOTHER live pid, so it runs spawned.
procedure TDLT2a4Cli141FollowupsTest.Spawn(const pArgs: array of string);
const
  TIMEOUT_MS = 120000;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE)');
  TDLProcess.Run(Exe, pArgs, FWork, TIMEOUT_MS);
end;

procedure TDLT2a4Cli141FollowupsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cli141');
  var CacheDir: string:= TPath.Combine(FWork, 'cache');
  TDirectory.CreateDirectory(CacheDir);
  var OldCache: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR');
  TT2a.SetEnv('DRAGLINT_RULE_CACHE_DIR', CacheDir);
  try
    var Src: string:= TPath.Combine(FWork, 'src');
    TT2a.Put(TPath.Combine(Src, 'ua.pas'), ['unit ua;', 'interface', 'procedure Pa;', 'implementation', 'procedure Pa; begin end;', 'end.']);
    var Db: string:= TPath.Combine(FWork, 'p.sqlite');
    // DST-LOGSTAMP (also builds the index)
    FBefore:= Now;
    var R: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', Db], FWork);
    FAfter:= Now;
    FIndexLog:= R.StdOut + R.StdErr;
    // REVCT-OUTPUT
    FRevFile:= TPath.Combine(FWork, 'tree.txt');
    R:= TDLEngine.Run(['reverse-calltree', '--qname', 'Pa', '--db', Db, '--output', FRevFile], FWork);
    FRevExit:= R.ExitCode;
    FRevOut:= R.StdOut + R.StdErr;
    R:= TDLEngine.Run(['reverse-calltree', '--qname', 'Pa', '--db', Db], FWork);
    FRevPlain:= R.StdOut + R.StdErr;
    // LOCK-TEXT
    // a COPY of the index: an in-process index leaves its own <db>.indexing.lock handle open, so the lock the CLI process would have released cannot be taken on p.sqlite itself
    var LockDb: string:= TPath.Combine(FWork, 'lock.sqlite');
    TFile.Copy(Db, LockDb);
    var Lock: TFileStream:= TFileStream.Create(LockDb + '.indexing.lock', fmCreate or fmShareExclusive);
    try
      R:= TDLEngine.Run(['purge-locals', '--db', LockDb], FWork);
      FPurgeExit:= R.ExitCode;
      FPurgeText:= R.StdOut + R.StdErr;
      R:= TDLEngine.Run(['index', Src, '--db', LockDb], FWork);
      FIndexLockText:= R.StdOut + R.StdErr;
    finally
      Lock.Free;
    end;
    // WARM-TMP
    Spawn(['warm-rule-cache', '--db', Db]);
    FCacheFile:= '';
    for var F: string in TDirectory.GetFiles(CacheDir, 'rules-*.json') do
    begin
      FCacheFile:= F;
      Break;
    end;
    if FCacheFile <> '' then
    begin
      FDeadPid:= DeadPid;
      var DeadTmp: string:= FCacheFile + '.tmp-' + IntToStr(FDeadPid);
      var LiveTmp: string:= FCacheFile + '.tmp-' + IntToStr(GetCurrentProcessId);
      TFile.WriteAllText(DeadTmp, 'x');
      TFile.WriteAllText(LiveTmp, 'x');
      Spawn(['warm-rule-cache', '--db', Db]);
      FDeadGone:= not TFile.Exists(DeadTmp);
      FLiveKept:= TFile.Exists(LiveTmp);
    end;
  finally
    TT2a.SetEnv('DRAGLINT_RULE_CACHE_DIR', OldCache);
  end;
end;

procedure TDLT2a4Cli141FollowupsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4Cli141FollowupsTest.LogHasStartedLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FIndexLog, 'stage: \S+ -- started (\d\d):(\d\d):(\d\d)'), 'no started line in: ' + FIndexLog);
end;

procedure TDLT2a4Cli141FollowupsTest.StampIsLocalClock;
begin
  var M: TMatch:= TRegEx.Match(FIndexLog, 'stage: \S+ -- started (\d\d):(\d\d):(\d\d)');
  Assert.IsTrue(M.Success, 'no started line');
  var Stamp: TDateTime:= Trunc(FBefore) + EncodeTime(StrToInt(M.Groups[1].Value), StrToInt(M.Groups[2].Value), StrToInt(M.Groups[3].Value), 0);
  var Off: Double:= Abs(Stamp - FBefore) * SecsPerDay;
  var Off2: Double:= Abs(Stamp - FAfter) * SecsPerDay;
  if Off2 < Off then Off:= Off2;
  if Off > HALF_DAY_S then Off:= SecsPerDay - Off;
  Assert.IsTrue(Off < MAX_OFF_S, Format('off by %.0f s', [Off]));
end;

procedure TDLT2a4Cli141FollowupsTest.RevCtExitsZero;
begin
  Assert.AreEqual(0, FRevExit, 'exit code; stdout=[' + FRevOut.Trim + ']');
end;

procedure TDLT2a4Cli141FollowupsTest.RevCtFileExists;
begin
  Assert.IsTrue(TFile.Exists(FRevFile), 'missing ' + FRevFile);
end;

procedure TDLT2a4Cli141FollowupsTest.RevCtFileHoldsRoot;
begin
  Assert.IsTrue(TFile.Exists(FRevFile) and TFile.ReadAllText(FRevFile).Contains('Pa'), 'file lacks the tree root');
end;

procedure TDLT2a4Cli141FollowupsTest.RevCtStdoutNamesFile;
begin
  Assert.IsTrue(FRevOut.Contains(FRevFile) and not TT2a.Matches(FRevOut, '^ua\.Pa'), FRevOut);
end;

procedure TDLT2a4Cli141FollowupsTest.RevCtPlainHasTree;
begin
  Assert.IsTrue(FRevPlain.Contains('Pa'), 'tree not on stdout: ' + FRevPlain);
end;

procedure TDLT2a4Cli141FollowupsTest.PurgeLocalsRefused;
begin
  Assert.AreEqual(2, FPurgeExit, 'exit code');
end;

procedure TDLT2a4Cli141FollowupsTest.RefusalNamesVerb;
begin
  Assert.IsTrue(FPurgeText.Contains('ERROR: purge-locals:'), FPurgeText.Trim);
end;

procedure TDLT2a4Cli141FollowupsTest.IndexRefusalKeepsItsName;
begin
  Assert.IsTrue(FIndexLockText.Contains('ERROR: index:'), FIndexLockText.Trim);
end;

procedure TDLT2a4Cli141FollowupsTest.WarmWroteCacheFile;
begin
  Assert.IsTrue(FCacheFile <> '', 'no rules-*.json in the cache dir');
end;

procedure TDLT2a4Cli141FollowupsTest.DeadWriterTmpGone;
begin
  Assert.IsTrue((FCacheFile <> '') and FDeadGone, 'dead writer''s .tmp file is still there (dead pid ' + FDeadPid.ToString + ')');
end;

procedure TDLT2a4Cli141FollowupsTest.LiveWriterTmpKept;
begin
  Assert.IsTrue((FCacheFile <> '') and FLiveKept, 'a live pid''s .tmp file was deleted');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4Cli141FollowupsTest);

end.
