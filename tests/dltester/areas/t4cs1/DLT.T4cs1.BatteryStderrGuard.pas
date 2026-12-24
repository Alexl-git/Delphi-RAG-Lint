unit DLT.T4cs1.BatteryStderrGuard;

/// <summary>`DLBattery.exe --list` ends with exit 0, writes nothing to stderr and has gone through its precondition block (the rule catalogue line). Controls: a wrong argument gives exit 2 and says so.</summary>
/// <remarks>From run_battery_stderr_guard.ps1. That runner looked for a script line whose backslashes had been eaten and which PowerShell then ran as an unknown command, with exit 0 (2026-09-09); a compiled driver cannot fail that way, so its three checks of a corrupt script are gone. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A listing is clean.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryStderrGuardTest = class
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
    procedure T1StderrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.T4cs1.Common;

const
  ID_EXISTS = 'the driver exists';
  ID_EXIT0 = 'the --list probe exits 0';
  ID_NO_STDERR = 'the --list probe writes NOTHING to stderr';
  ID_EXECUTED = 'the probe went through the precondition block';
  ID_BAD_ARG = 'control: an unknown argument is refused with exit 2 and named';
  BAD_ARG = '--no-such-switch';
  REFUSED = 2;

procedure TDLT4cs1BatteryStderrGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Exe: string:= DLBatteryExe;
  FRec.Add(ID_EXISTS, TFile.Exists(Exe), Exe);
  var L: TDLProcResult:= RunDLBattery(['--list', '--tier', 'all'], '', CHILD_TIMEOUT_MS);
  FRec.Add(ID_EXIT0, L.ExitCode = 0, 'exit=' + IntToStr(L.ExitCode));
  FRec.Add(ID_NO_STDERR, L.StdErr = '', L.StdErr);
  FRec.Add(ID_EXECUTED, TT4cs1.Rx(L.StdOut, 'rule catalogue'), L.StdOut);
  var B: TDLProcResult:= RunDLBattery(['--list', BAD_ARG], '', CHILD_TIMEOUT_MS);
  FRec.Add(ID_BAD_ARG, (B.ExitCode = REFUSED) and B.Both.Contains(BAD_ARG), 'exit=' + IntToStr(B.ExitCode) + ' ' + B.Both);
end;

procedure TDLT4cs1BatteryStderrGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryStderrGuardTest.T1StderrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StderrCheck', [ID_EXISTS, ID_EXIT0, ID_NO_STDERR, ID_EXECUTED, ID_BAD_ARG]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryStderrGuardTest);

end.
