unit DLT.T4cs1.BatteryPwsh7Guard;

/// <summary>The run_*.ps1 runners need PowerShell 7. A battery that has one to run and no pwsh.exe refuses before the first runner, with exit 2 and a line that names PowerShell 7. Control: with pwsh.exe the same runner runs. tests\README.md and docs\AI-USAGE.md state it.</summary>
/// <remarks>From run_battery_pwsh7_guard.ps1 (GD, wave 148), which checked that the script driver itself refused Windows PowerShell 5. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The battery and PowerShell 7.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryPwsh7GuardTest = class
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
    procedure T1Pwsh7Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4cs1.Common;

const
  ID_PS5_REFUSES = 'no pwsh.exe: the battery refuses, exit 2, and names PowerShell 7';
  ID_PS5_ONE_LINE = 'no pwsh.exe: no runner is started';
  ID_CONTROL = 'CONTROL pwsh 7: the same runner passes';
  ID_DOC_README = 'doc states pwsh 7: tests\README.md';
  ID_DOC_USAGE = 'doc states pwsh 7: docs\AI-USAGE.md';
  DOC_RX = 'run under \*\*pwsh 7\*\*|Guards run under pwsh 7';
  REFUSE_EXIT = 2;

procedure TDLT4cs1BatteryPwsh7GuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1pwsh7');
  try
    Fx.Put('arena\tests\one\run_quick.ps1', 'exit 0'#13#10);
    var Arena: string:= Fx.P('arena');
    var No: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'nopwsh', ['--tier', 'all', '--pwsh', Arena + '\no\pwsh-7.exe']);
    FRec.Add(ID_PS5_REFUSES, (No.ExitCode = REFUSE_EXIT) and No.Both.Contains('PowerShell 7'), No.Both);
    FRec.Add(ID_PS5_ONE_LINE, not No.Both.Contains('BATTERY STARTED'), No.Both);
    var Yes: TDLProcResult:= TT4cs1.Battery(Fx, Arena, 'pwsh', ['--tier', 'all']);
    FRec.Add(ID_CONTROL, TT4cs1.Rx(Yes.Both, '1 pass / 0 skip / 0 fail'), Yes.Both);
    FRec.Add(ID_DOC_README, TT4cs1.Rx(TT4cs1.RepoText('tests\README.md'), DOC_RX));
    FRec.Add(ID_DOC_USAGE, TT4cs1.Rx(TT4cs1.RepoText('docs\AI-USAGE.md'), DOC_RX));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1BatteryPwsh7GuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryPwsh7GuardTest.T1Pwsh7Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Pwsh7Check', [ID_PS5_REFUSES, ID_PS5_ONE_LINE, ID_CONTROL, ID_DOC_README, ID_DOC_USAGE]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryPwsh7GuardTest);

end.
