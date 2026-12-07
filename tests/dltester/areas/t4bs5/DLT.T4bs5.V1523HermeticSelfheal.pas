unit DLT.T4bs5.V1523HermeticSelfheal;

/// <summary>Twin of run_v1523_hermetic_selfheal.ps1 (1.52.3 TESTS-ENV a): the PowerShell helper Get-HermeticEngine heals an INCOMPLETE cache entry -- H1 a fresh entry holds every companion of the source dir, H2 a planted entry missing sqlite3.dll, tree-sitter.dll and one rules file is healed, H3 the healed call returns the same exe path, H4 a complete entry is returned untouched.</summary>
/// <remarks>The subject is a PowerShell function (tests\autotest\lib\HermeticEngine.ps1) over a fake engine dir, no engine runs: the twin runs the runner's own script body in a pwsh child (TDLProcess) and records each [PASS] / [FAIL] line as one check, H1..H4 (4 = the runner's Check count). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_hermetic_selfheal.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V1523HermeticSelfhealTest = class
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
    procedure T1V1523HermeticSelfhealCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4bs5.Common;

procedure TDLT4bs5V1523HermeticSelfhealTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5heal');
  try
    var R: TDLProcResult:= TT5.Pwsh(Fx, 'tests\autotest\run_v1523_hermetic_selfheal.ps1', []);
    TT5.RecordChecks(FRec, R.Both, '^H\d');
    FRec.Add('runner exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V1523HermeticSelfhealTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V1523HermeticSelfhealTest.T1V1523HermeticSelfhealCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523HermeticSelfhealCheck', ['H1', 'H2', 'H3', 'H4']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V1523HermeticSelfhealTest);

end.
