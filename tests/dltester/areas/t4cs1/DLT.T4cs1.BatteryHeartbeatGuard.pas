unit DLT.T4cs1.BatteryHeartbeatGuard;

/// <summary>Twin of run_battery_heartbeat_guard.ps1: the battery announces itself (START / FINISHED banners) and keeps announcing itself while a slow runner blocks the loop (heartbeat naming the runner, no fabricated ETA), the heartbeat is driven by -HeartbeatMin (positive control: 0 gives no beat), and the per-runner timeout budget survived the polled wait (bounded 500 ms slices, deadline computed once, TIMEOUT line against the 3 s budget, exit 1). The TIMEOUT-line regex is itself checked against six malformed lines.</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1 (ids = the runner's Check names, the six malformed-line ids are "malformed line rejected: &lt;line&gt;"). Two driver runs of an arena copy of tests\run_battery.ps1 (DLT.T4cs1.Common) in pwsh children, stdout read; the static checks read the tree's real driver. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_heartbeat_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryHeartbeatGuardTest = class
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
    procedure T1HeartbeatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4cs1.Common;

const
  SLOW = 'run_sleeper';
  ID_DECL = 'run_battery.ps1 declares [double]$HeartbeatMin and defaults it to 10';
  ID_SELECTED = 'the narrowed run actually selected the slow runner';
  ID_START = 'a START banner names the run as started';
  ID_START_HB = 'the START banner states the heartbeat interval';
  ID_FIN = 'a FINISHED banner names the run as over';
  ID_FIN_RED = 'the FINISHED banner states the verdict in a word (RED here -- the runner is killed)';
  ID_FIN_SAFE = 'the FINISHED banner tells the reader it is safe to type again';
  ID_BEAT = 'at least one heartbeat fired while the runner was still blocking';
  ID_BEAT_NAME = 'the heartbeat names the runner currently blocking';
  ID_NOT_FIN = 'the heartbeat says the run is NOT finished';
  ID_NO_ETA = 'the heartbeat does not fabricate an ETA before anything has completed';
  ID_ZERO_NONE = '-HeartbeatMin 0 produces NO heartbeat at all';
  ID_ZERO_BANNERS = '-HeartbeatMin 0 still prints both banners';
  ID_ZERO_DISABLED = '-HeartbeatMin 0 says so in the START banner';
  ID_SLICES = 'the driver still polls in bounded slices rather than one blocking wait';
  ID_DEADLINE = 'the deadline is computed ONCE per runner from the per-runner budget (Max of -TimeoutSec and RunnerBudgetSec)';
  ID_BEAT_BUDGET = 'the heartbeat is given the same per-runner budget, not the bare -TimeoutSec';
  ID_LIVE_BUDGET = 'behaviour: the live heartbeat reports the effective budget (3s for the sleeper)';
  ID_KILLED_LINE = 'behaviour: the killed runner is reported against the 3s budget';
  ID_STILL_TIMEOUT = 'a runner that outlives -TimeoutSec is still reported TIMEOUT';
  ID_EXIT1 = 'a timed-out run still exits 1';
  ID_CTRL_TIMEOUT = 'the control run timed out too (so the two runs differ ONLY in the beat)';
  ID_ONE_LINE = 'the runner name and its result appear on one line';
  ID_GOOD = 'a well-formed TIMEOUT line is accepted';
  MALFORMED_PREFIX = 'malformed line rejected: ';
  DECL_RX = '\[double\]\$HeartbeatMin\s*=\s*10';
  SLICE_RX = 'WaitForExit\(\[Math\]::Min\(\$remainMs,\s*500\)\)';
  DEADLINE_ASSIGN_RX = '\$deadline\s*=\s*\[DateTime\]::UtcNow\.AddSeconds\(';
  DEADLINE_RX = '\$deadline\s*=\s*\[DateTime\]::UtcNow\.AddSeconds\(\[Math\]::Max\(\$TimeoutSec,\s*\[int\]\$RunnerBudgetSec\[\$r\.Name\]\)\)';
  BEAT_BUDGET_RX = 'Test-BatteryHeartbeat\s+\(\$i - 1\)[^\r\n]*\[Math\]::Max\(\$TimeoutSec,\s*\[int\]\$RunnerBudgetSec\[\$r\.Name\]\)\)';
  TIMEOUT_LINE_RX = '(?m)^\[\s*\d+/\d+\] \S*' + SLOW + '\.ps1 \.\.\. TIMEOUT \([34]\.\ds\)\s*$';
  EXPECT_ASSIGNMENTS = 1;
  EXIT_TIMEOUT = 1;
  EXIT_NO_RUNNER = 2;

/// <summary>The six malformed lines of the runner's positive control for the TIMEOUT-line regex.</summary>
function BadLines: TArray<string>;
begin
  Result:= ['TIMEOUT', '[  1/1] ' + SLOW + ' ... PASS (3.1s)', '[  1/1] ' + SLOW + ' ... TIMEOUT',
    'budget 3s TIMEOUT (3.1s)', '[  1/1] other ... TIMEOUT (3.1s)', '[  1/1] ' + SLOW + ' ... TIMEOUT (31.0s)'];
end;

procedure TDLT4cs1BatteryHeartbeatGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1heartbeat');
  try
    var DriverText: string:= TT4cs1.RepoText('tests\run_battery.ps1');
    FRec.Add(ID_DECL, TT4cs1.Rx(DriverText, DECL_RX));
    var Arena: string:= TT4cs1.Arena(Fx, SLOW, 'arena');
    var Beat: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'beat', ['-Include', SLOW, '-TimeoutSec', '3', '-HeartbeatMin', '0.01']);
    var None: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'none', ['-Include', SLOW, '-TimeoutSec', '3', '-HeartbeatMin', '0']);
    var BT: string:= Beat.StdOut;
    var NT: string:= None.StdOut;
    FRec.Add(ID_SELECTED, (Beat.ExitCode <> EXIT_NO_RUNNER) and TT4cs1.Rx(BT, TRegEx.Escape(SLOW)), 'exit=' + IntToStr(Beat.ExitCode));
    FRec.Add(ID_START, TT4cs1.Rx(BT, 'BATTERY STARTED'));
    FRec.Add(ID_START_HB, TT4cs1.Rx(BT, '(?m)heartbeat\s*:'));
    FRec.Add(ID_FIN, TT4cs1.Rx(BT, 'BATTERY FINISHED'));
    FRec.Add(ID_FIN_RED, TT4cs1.Rx(BT, 'BATTERY FINISHED -- RED'));
    FRec.Add(ID_FIN_SAFE, TT4cs1.Rx(BT, 'safe to type the next command'));
    var Beats: Integer:= TRegEx.Matches(BT, 'BATTERY STILL RUNNING -- heartbeat #\d+', [roIgnoreCase]).Count;
    FRec.Add(ID_BEAT, Beats >= 1, 'beats=' + IntToStr(Beats));
    FRec.Add(ID_BEAT_NAME, TT4cs1.Rx(BT, '(?m)running\s*:\s*\S*' + TRegEx.Escape(SLOW)));
    FRec.Add(ID_NOT_FIN, TT4cs1.Rx(BT, 'This run is NOT finished'));
    FRec.Add(ID_NO_ETA, TT4cs1.Rx(BT, 'no runner has completed yet'));
    var NoneBeats: Integer:= TRegEx.Matches(NT, 'BATTERY STILL RUNNING -- heartbeat', [roIgnoreCase]).Count;
    FRec.Add(ID_ZERO_NONE, NoneBeats = 0, 'beats=' + IntToStr(NoneBeats));
    FRec.Add(ID_ZERO_BANNERS, TT4cs1.Rx(NT, 'BATTERY STARTED') and TT4cs1.Rx(NT, 'BATTERY FINISHED'));
    FRec.Add(ID_ZERO_DISABLED, TT4cs1.Rx(NT, 'DISABLED'));
    FRec.Add(ID_SLICES, TT4cs1.Rx(DriverText, SLICE_RX));
    var Assigns: Integer:= TRegEx.Matches(DriverText, DEADLINE_ASSIGN_RX, [roIgnoreCase]).Count;
    FRec.Add(ID_DEADLINE, (Assigns = EXPECT_ASSIGNMENTS) and TT4cs1.Rx(DriverText, DEADLINE_RX), 'assignments=' + IntToStr(Assigns));
    FRec.Add(ID_BEAT_BUDGET, TT4cs1.Rx(DriverText, BEAT_BUDGET_RX));
    FRec.Add(ID_LIVE_BUDGET, TT4cs1.Rx(BT, 'budget 3s'));
    FRec.Add(ID_KILLED_LINE, TT4cs1.Rx(BT, TIMEOUT_LINE_RX));
    FRec.Add(ID_STILL_TIMEOUT, TT4cs1.Rx(BT, TIMEOUT_LINE_RX));
    FRec.Add(ID_EXIT1, Beat.ExitCode = EXIT_TIMEOUT, 'exit=' + IntToStr(Beat.ExitCode));
    FRec.Add(ID_CTRL_TIMEOUT, TT4cs1.Rx(NT, '(?m)TIMEOUT') and (None.ExitCode = EXIT_TIMEOUT), 'exit=' + IntToStr(None.ExitCode));
    FRec.Add(ID_ONE_LINE, TT4cs1.Rx(BT, '(?m)^\[\s*\d+/\d+\]\s+\S*' + TRegEx.Escape(SLOW) + '.*(TIMEOUT|PASS|FAIL)'));
    for var Bad: string in BadLines do
      FRec.Add(MALFORMED_PREFIX + Bad, not TT4cs1.Rx(Bad, TIMEOUT_LINE_RX));
    FRec.Add(ID_GOOD, TT4cs1.Rx('[  1/1] tests/sleepy/' + SLOW + '.ps1 ... TIMEOUT (3.1s)', TIMEOUT_LINE_RX));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryHeartbeatGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryHeartbeatGuardTest.T1HeartbeatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_DECL, ID_SELECTED, ID_START, ID_START_HB, ID_FIN, ID_FIN_RED, ID_FIN_SAFE, ID_BEAT, ID_BEAT_NAME,
    ID_NOT_FIN, ID_NO_ETA, ID_ZERO_NONE, ID_ZERO_BANNERS, ID_ZERO_DISABLED, ID_SLICES, ID_DEADLINE, ID_BEAT_BUDGET, ID_LIVE_BUDGET,
    ID_KILLED_LINE, ID_STILL_TIMEOUT, ID_EXIT1, ID_CTRL_TIMEOUT, ID_ONE_LINE];
  for var Bad: string in BadLines do
    Ids:= Ids + [MALFORMED_PREFIX + Bad];
  Ids:= Ids + [ID_GOOD];
  TC4Registry.Add('T1HeartbeatCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryHeartbeatGuardTest);

end.
