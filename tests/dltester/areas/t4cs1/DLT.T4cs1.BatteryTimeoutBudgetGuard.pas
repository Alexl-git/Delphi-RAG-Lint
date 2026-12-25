unit DLT.T4cs1.BatteryTimeoutBudgetGuard;

/// <summary>the battery's TIMEOUT report names the EFFECTIVE budget the runner was given, not the base --timeout-sec. A scratch tree with one sleeping runner; --timeout-sec 2 --jobs 2 gives an effective 4 s, the sleeper outlives it. Positive control: the same run serial (--jobs 1) reports the base 2 s.</summary>
/// <remarks>From run_battery_timeout_budget_guard.ps1 (ENGINE wave 4, H1). Two runs of DLBattery.exe (DLT.T4cs1.Common Arena / Battery); stdout is read. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The budget a TIMEOUT report names.</summary>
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
    var Par: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'par', ['--tier', 'all', '--timeout-sec', '2', '--jobs', '2', '--heartbeat-min', '0']);
    var Ser: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'ser', ['--tier', 'all', '--timeout-sec', '2', '--jobs', '1', '--heartbeat-min', '0']);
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
