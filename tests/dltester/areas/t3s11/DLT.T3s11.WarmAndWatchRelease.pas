unit DLT.T3s11.WarmAndWatchRelease;

/// <summary>Twin of run_warm_and_watch_release.ps1 (1.39.1): a background rule-cache warm and an `index --watch` no longer pin a database (or the engine image) for their lifetime. K1: `shutdown` (the --db filter of the --all discovery) stops a background warm (`warm-rule-cache --detached`, held by DRAGLINT_TEST_WARM_HOLD_MS), lists its pid labelled warm-rule-cache (not lsp) and the process is gone afterwards. K2: `index --project` of a database stops a stale warm of the SAME database (the marker pid of a stand-in process of the same engine image). K3: `index --watch` holds `&lt;db&gt;.indexing.lock` only during a tick, so a second `index` of the watched database exits 0 (not 2) and the watch runs another tick afterwards.</summary>
/// <remarks>10 runner checks (W0 .. W8 and W1b) -> 10 tests, 1:1 (ids = the runner's Check names). The three long-lived engines run on worker threads (DLT.T3s11.Common TBgRun: TDLProcess.Run, hard limit 150 s) and are observed from outside: "alive" is the thread not having finished, the warm pid is the marker file's content, the stand-in's pid is read from the `shutdown --dry-run` listing of its database. The environment variable DRAGLINT_TEST_WARM_HOLD_MS is set only until the warm's marker shows (the child has its environment then). Every engine is stood down in a finally (`stop-now --db`, then joined); every engine call uses --db of a scratch database, so no other engine of this user is touched. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_warm_and_watch_release.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WarmAndWatchReleaseTest = class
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
    procedure T1WarmWatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DLT.T3s11.Common;

const
  ID_W0 = 'W0 CONTROL: the held warm is alive and wrote its marker';
  ID_W1 = 'W1 shutdown (--db filter of --all) lists the warm and exits 0';
  ID_W1B = 'W1b ... and labels it warm-rule-cache, not lsp';
  ID_W2 = 'W2 ... and the warm process is gone';
  ID_W3 = 'W3 CONTROL: the stand-in stale warm is alive before the index';
  ID_W4 = 'W4 index --project stops the stale warm of its database';
  ID_W5 = 'W5 ... and the index exits 0';
  ID_W6 = 'W6 CONTROL: the watch finished its first tick and is running';
  ID_W7 = 'W7 a second index of the watched database exits 0 (not 2)';
  ID_W8 = 'W8 the watch runs another tick afterwards and is still alive';
  HARD_LIMIT_MS = 150000;
  HOLD_MS_ENV = 'DRAGLINT_TEST_WARM_HOLD_MS';
  HOLD_MS = '60000';
  MARKER_WAIT_S = 15;
  GONE_WAIT_S = 15;
  STALE_GONE_WAIT_S = 10;
  FIRST_TICK_WAIT_S = 30;
  NEXT_TICK_WAIT_S = 20;
  POLL_MS = 200;
  SETTLE_MS = 500;
  LISTED_WAIT_S = 90;
  WATCH_SETTLE_MS = 300;
  WATCH_INTERVAL_S = '3';
  STOP_WAIT_S = '10';
  DPR_TEXT = 'program WW;'#13#10#13#10'uses'#13#10'  UWW in ''UWW.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10;
  UNIT_TEXT = 'unit UWW;'#13#10#13#10'interface'#13#10#13#10'procedure Touch;'#13#10#13#10'implementation'#13#10#13#10'procedure Touch;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>The marker's pid text once the file exists and holds a number ('' on timeout).</summary>
function WaitMarker(const pMarker: string; pSeconds: Integer): string;
begin
  Result:= '';
  var Deadline: TDateTime:= Now + pSeconds / SecsPerDay;
  while (Result = '') and (Now < Deadline) do
  begin
    var T: string:= TDLWorkDir.ReadShared(pMarker).Trim;
    if StrToIntDef(T, 0) > 0 then
      Exit(T);
    TThread.Sleep(POLL_MS);
  end;
end;

/// <summary>The runner's Wait-Until over "the run has ended".</summary>
function WaitEnded(pRun: TBgRun; pSeconds: Integer): Boolean;
begin
  var Deadline: TDateTime:= Now + pSeconds / SecsPerDay;
  while (not pRun.Finished) and (Now < Deadline) do
    TThread.Sleep(POLL_MS);
  Result:= pRun.Finished;
end;

/// <summary>How many times a pattern matches in a shared-read log.</summary>
function LogCount(const pLog, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(TDLWorkDir.ReadShared(pLog), pPattern, [roIgnoreCase]).Count;
end;

/// <summary>The runner's Wait-Until over "the log holds a match".</summary>
function WaitLog(const pLog, pPattern: string; pAtLeast, pSeconds: Integer): Boolean;
begin
  var Deadline: TDateTime:= Now + pSeconds / SecsPerDay;
  while (LogCount(pLog, pPattern) < pAtLeast) and (Now < Deadline) do
    TThread.Sleep(POLL_MS);
  Result:= LogCount(pLog, pPattern) >= pAtLeast;
end;

/// <summary>The pid of the one engine listed for a database by `shutdown --dry-run` (0 when none is listed).</summary>
function ListedPid(pFx: TC4Fx; const pDb: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(TT3.Go(pFx, ['shutdown', '--db', pDb, '--dry-run']).Both, '(?m)^\s*pid (\d+)\s', [roIgnoreCase]);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else 0);
end;

/// <summary>Waits until the engine of a database is listed: on a full machine it needs more than a few seconds to start.</summary>
function WaitListedPid(pFx: TC4Fx; const pDb: string; pRun: TBgRun; pSeconds: Integer): Integer;
begin
  var Deadline: TDateTime:= Now + pSeconds / SecsPerDay;
  repeat
    TThread.Sleep(SETTLE_MS);
    Result:= ListedPid(pFx, pDb);
  until (Result > 0) or pRun.Finished or (Now >= Deadline);
end;

/// <summary>Stands the engine of one database down and joins its run (the run is freed by the caller).</summary>
procedure StandDown(pFx: TC4Fx; const pDb: string; pRun: TBgRun);
begin
  if pRun = nil then
    Exit;
  if not pRun.Finished then
    TT3.Go(pFx, ['stop-now', '--db', pDb, '--wait', STOP_WAIT_S]);
  pRun.WaitFor;
end;

procedure TDLT3s11WarmAndWatchReleaseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11warm');
  var Warm: TBgRun:= nil;
  var Stale: TBgRun:= nil;
  var Watch: TBgRun:= nil;
  var Db: string:= Fx.P('ww.sqlite');
  var OtherDb: string:= Fx.P('other.sqlite');
  try
    Fx.Put('p\WW.dpr', DPR_TEXT);
    Fx.Put('p\UWW.pas', UNIT_TEXT);
    var Dpr: string:= Fx.P('p\WW.dpr');
    var Marker: string:= Db + '.rule-cache-warm.pid';
    var Fixture: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--rule-cache-warm', 'off']);
    if Fixture.ExitCode <> 0 then
      raise EInvalidOpException.Create('fixture index failed (' + IntToStr(Fixture.ExitCode) + '): ' + Fixture.Both);

    // K1: shutdown stops a background warm
    SetEnvironmentVariable(HOLD_MS_ENV, HOLD_MS);
    try
      Warm:= TBgRun.Create(TT3.Exe, ['warm-rule-cache', '--detached', '--db', Db], Fx.Work, HARD_LIMIT_MS);
      Warm.Start;
      var WarmPid: string:= WaitMarker(Marker, MARKER_WAIT_S);
      SetEnvironmentVariable(HOLD_MS_ENV, nil);  // the child has its environment once its marker shows
      TThread.Sleep(SETTLE_MS);
      FRec.Add(ID_W0, (WarmPid <> '') and not Warm.Finished, 'pid ' + WarmPid + ' exited=' + BoolToStr(Warm.Finished, True) + ' ' + Warm.Error);
      var SD: TDLProcResult:= TT3.Go(Fx, ['shutdown', '--db', Db, '--wait', STOP_WAIT_S]);
      FRec.Add(ID_W1, (SD.ExitCode = 0) and (WarmPid <> '') and C4Rx(SD.Both, 'pid ' + WarmPid + '\b'), 'exit=' + IntToStr(SD.ExitCode) + ' ' + SD.Both);
      FRec.Add(ID_W1B, (WarmPid <> '') and C4Rx(SD.Both, '(?m)^\s*pid ' + WarmPid + '\s+warm-rule-cache\s'), SD.Both);
      FRec.Add(ID_W2, WaitEnded(Warm, GONE_WAIT_S), 'exited=' + BoolToStr(Warm.Finished, True));
    finally
      SetEnvironmentVariable(HOLD_MS_ENV, nil);
    end;

    // K2: index stops a stale warm of the same database. Stand-in stale warm: a long-lived process of THIS engine image.
    Stale:= TBgRun.Create(TT3.Exe, ['index', Fx.P('p'), '--db', OtherDb, '--watch', '--interval', '60'], Fx.Work, HARD_LIMIT_MS);
    Stale.Start;
    var StalePid: Integer:= WaitListedPid(Fx, OtherDb, Stale, LISTED_WAIT_S);
    TFile.WriteAllText(Marker, IntToStr(StalePid), TEncoding.ASCII);
    FRec.Add(ID_W3, not Stale.Finished and (StalePid > 0), 'pid ' + IntToStr(StalePid) + ' ' + Stale.Error);
    var O5: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--rule-cache-warm', 'off']);
    FRec.Add(ID_W4, WaitEnded(Stale, STALE_GONE_WAIT_S), 'pid ' + IntToStr(StalePid) + ' exited=' + BoolToStr(Stale.Finished, True));
    FRec.Add(ID_W5, O5.ExitCode = 0, 'exit=' + IntToStr(O5.ExitCode) + ' ' + (if O5.ExitCode <> 0 then O5.Both.Trim else ''));

    // K3: index --watch holds the lock only during a tick
    var WatchLog: string:= Fx.P('watch.out');
    TFile.WriteAllText(WatchLog, '');
    Watch:= TBgRun.Create('cmd.exe', ['/c', TT3.Exe, 'index', '--project', Dpr, '--db', Db, '--watch', '--interval', WATCH_INTERVAL_S, '--rule-cache-warm', 'off', '>', WatchLog, '2>&1'],
      Fx.Work, HARD_LIMIT_MS);
    Watch.Start;
    var Tick1: Boolean:= WaitLog(WatchLog, 'Done\.', 1, FIRST_TICK_WAIT_S);
    TThread.Sleep(WATCH_SETTLE_MS);
    FRec.Add(ID_W6, Tick1 and not Watch.Finished, 'exited=' + BoolToStr(Watch.Finished, True) + ' ' + Watch.Error);
    var O7: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--rule-cache-warm', 'off']);
    FRec.Add(ID_W7, O7.ExitCode = 0, 'exit=' + IntToStr(O7.ExitCode) + ' ' + (if O7.ExitCode <> 0 then O7.Both.Trim else ''));
    var TicksBefore: Integer:= LogCount(WatchLog, 'Indexing tick');
    var Deadline: TDateTime:= Now + NEXT_TICK_WAIT_S / SecsPerDay;
    while ((LogCount(WatchLog, 'Done\.') < 2) or (LogCount(WatchLog, 'Indexing tick') <= TicksBefore)) and (Now < Deadline) do
      TThread.Sleep(POLL_MS);
    var More: Boolean:= (LogCount(WatchLog, 'Done\.') >= 2) and (LogCount(WatchLog, 'Indexing tick') > TicksBefore);
    FRec.Add(ID_W8, More and not Watch.Finished, 'ticks=' + IntToStr(TicksBefore) + ' exited=' + BoolToStr(Watch.Finished, True));
  finally
    SetEnvironmentVariable(HOLD_MS_ENV, nil);
    StandDown(Fx, Db, Warm);
    StandDown(Fx, OtherDb, Stale);
    StandDown(Fx, Db, Watch);
    Warm.Free;
    Stale.Free;
    Watch.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s11WarmAndWatchReleaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WarmAndWatchReleaseTest.T1WarmWatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WarmWatchCheck', [ID_W0, ID_W1, ID_W1B, ID_W2, ID_W3, ID_W4, ID_W5, ID_W6, ID_W7, ID_W8]);
  TDUnitX.RegisterTestFixture(TDLT3s11WarmAndWatchReleaseTest);

end.
