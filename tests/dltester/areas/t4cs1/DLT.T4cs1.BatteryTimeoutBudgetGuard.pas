unit DLT.T4cs1.BatteryTimeoutBudgetGuard;

/// <summary>Twin of run_battery_timeout_budget_guard.ps1 (ENGINE wave 4, H1): the battery's TIMEOUT report names the EFFECTIVE budget the runner was given, not the base -TimeoutSec. Hermetic arena: a copy of tests\run_battery.ps1 plus one sleeping runner; -TimeoutSec 2 -Jobs 2 gives an effective 4 s, the sleeper outlives it. Positive control: the same run serial (-Jobs 1) reports the base 2 s.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). The two driver runs are pwsh children (DLT.T4cs1.Common Arena / Battery); stdout only is read, as in the runner. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_timeout_budget_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryTimeoutBudgetGuardTest = class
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
    procedure T1TimeoutBudgetCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4cs1.Common;

const
  ID_TIMED_OUT = 'parallel run timed out the sleeper';
  ID_EFFECTIVE = 'parallel TIMEOUT report names the effective budget 4s';
  ID_NOT_BASE = 'parallel TIMEOUT report does NOT print the base 2s';
  ID_CONTROL = 'POSITIVE CONTROL: serial run reports the base 2s';

procedure TDLT4cs1BatteryTimeoutBudgetGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1tobudget');
  try
    var Arena: string:= TT4cs1.Arena(Fx, 'run_sleeper', 'arena');
    var Par: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'par', ['-Tier', 'all', '-TimeoutSec', '2', '-Jobs', '2', '-HeartbeatMin', '0']);
    var Ser: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'ser', ['-Tier', 'all', '-TimeoutSec', '2', '-Jobs', '1', '-HeartbeatMin', '0']);
    FRec.Add(ID_TIMED_OUT, TT4cs1.Rx(Par.StdOut, 'TIMEOUT') and (Par.ExitCode = 1), 'exit=' + IntToStr(Par.ExitCode));
    FRec.Add(ID_EFFECTIVE, TT4cs1.Rx(Par.StdOut, 'TIMEOUT \(> 4s\)|budget 4s'));
    FRec.Add(ID_NOT_BASE, not TT4cs1.Rx(Par.StdOut, 'TIMEOUT \(> 2s\)'));
    FRec.Add(ID_CONTROL, TT4cs1.Rx(Ser.StdOut, 'TIMEOUT \(> 2s\)|budget 2s'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryTimeoutBudgetGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryTimeoutBudgetGuardTest.T1TimeoutBudgetCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TimeoutBudgetCheck', [ID_TIMED_OUT, ID_EFFECTIVE, ID_NOT_BASE, ID_CONTROL]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryTimeoutBudgetGuardTest);

end.
