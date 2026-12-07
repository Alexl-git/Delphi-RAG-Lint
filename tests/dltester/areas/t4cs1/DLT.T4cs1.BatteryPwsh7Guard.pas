unit DLT.T4cs1.BatteryPwsh7Guard;

/// <summary>Twin of run_battery_pwsh7_guard.ps1 (GD, wave 148): the battery driver tests\run_battery.ps1 must refuse Windows PowerShell 5 with ONE line, exit 2 and name "pwsh 7"; under pwsh 7 the same driver enumerates (-List) and exits 0 (positive control); tests\README.md and docs\AI-USAGE.md must state "run under pwsh 7".</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check names). The runner is environment-sensitive (run_battery.ps1 prints a NOTE line before the PS5 refusal when DRAGLINT_DOT is unset, so the runner's one-line check is RED there); the twin pins DRAGLINT_DOT for its children when unset, as the battery does. The driver runs in powershell.exe and pwsh.exe children with stderr merged into the text (2&gt;&amp;1 in the runner = TDLProcResult.Both). Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_pwsh7_guard.ps1 twin.</summary>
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
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_PS5_REFUSES = 'PS5: battery refuses, exit 2, names pwsh 7';
  ID_PS5_ONE_LINE = 'PS5: refusal is one line';
  ID_CONTROL = 'CONTROL pwsh 7: -List enumerates and exits 0';
  ID_DOC_README = 'doc states pwsh 7: tests\README.md';
  ID_DOC_USAGE = 'doc states pwsh 7: docs\AI-USAGE.md';
  DOC_RX = 'run under \*\*pwsh 7\*\*|Guards run under pwsh 7';
  REFUSE_EXIT = 2;

/// <summary>Number of non-blank lines.</summary>
function NonBlankLines(const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if Trim(L) <> '' then
      Inc(Result);
end;

procedure TDLT4cs1BatteryPwsh7GuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1pwsh7');
  try
    var Bat: string:= TDLPaths.Repo('tests\run_battery.ps1');
    // the battery driver sets DRAGLINT_DOT itself and prints a NOTE line first when it is unset, which would break the one-line refusal; the battery (and this twin) run with it set
    var HadDot: Boolean:= GetEnvironmentVariable('DRAGLINT_DOT') <> '';
    if not HadDot then
      SetEnvironmentVariable('DRAGLINT_DOT', PChar(TDLPaths.EngineExe));
    try
      var R5: TDLProcResult:= TDLProcess.Run('powershell.exe', ['-NoProfile', '-File', Bat, '-List'], Fx.Work, CHILD_TIMEOUT_MS);
      FRec.Add(ID_PS5_REFUSES, (R5.ExitCode = REFUSE_EXIT) and TT4cs1.Rx(R5.Both, 'pwsh 7'), '(exit ' + IntToStr(R5.ExitCode) + ')');
      FRec.Add(ID_PS5_ONE_LINE, NonBlankLines(R5.Both) = 1, R5.Both);
      var R7: TDLProcResult:= TT4cs1.Pwsh(Fx, ['-File', Bat, '-List']);
      FRec.Add(ID_CONTROL, (R7.ExitCode = 0) and TT4cs1.Rx(R7.Both, 'run_.*\.ps1'), '(exit ' + IntToStr(R7.ExitCode) + ')');
    finally
      if not HadDot then
        SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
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
