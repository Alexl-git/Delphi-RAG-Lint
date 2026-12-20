unit DLT.T210c4.CsvDriverTests;

/// <summary>Twin of run_csv_driver_tests.ps1 : CsvDriverTests.exe (dl-data-csv driver unit tests): the build, the exe, no SKIP, a SUMMARY line with fail=0 and at least 88 passed checks, plus the runner's three verdict controls.</summary>
/// <remarks>Build-and-run runner -> TT4eExe (DLT.T4e.Dcc): the build goes through the machine-wide dcc gate, a fresh repo exe is reused; one test per failure exit of the runner, and the three controls of its Test-Summary function become three tests on the very regex the verdict uses (SummaryAlsoRx). The exe gets a NEW scratch root as argument 1. Category t210c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_csv_driver_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c4')]
  TDLT210c4CsvDriverTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs the test exe once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per failure exit of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T210c4CsvDriverCheck(const pId: string);
    /// <summary>control: SUMMARY fail=1 is rejected.</summary>
    [Test] procedure ControlFailIsRejected;
    /// <summary>control: SUMMARY below the floor is rejected.</summary>
    [Test] procedure ControlBelowFloorIsRejected;
    /// <summary>control: SUMMARY at the floor is accepted.</summary>
    [Test] procedure ControlAtFloorIsAccepted;
  end;

implementation

uses
  System.RegularExpressions,
  DLT.T4e.Dcc;

const
  FLOOR_RX = 'pass=(8[89]|9\d|[1-9]\d{2,})\b';

{ The verdict of the runner's Test-Summary: fail=0 and at least 88 checks passed }
function Accepts(const pLine: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pLine, '^SUMMARY ') and TRegEx.IsMatch(pLine, 'fail=0\b') and TRegEx.IsMatch(pLine, FLOOR_RX);
end;

function Spec: TT4eExeSpec;
begin
  var S: TT4eExeSpec;
  S:= TT4eExeSpec.Std('src\tools\data-modules\csv\tests\build_csv_tests.bat', 'src\tools\data-modules\csv\tests\bin\Win64\CsvDriverTests.exe');
  S.ExeArgs:= ['{out}\scratch'];
  S.ErrorRx:= '\[dcc\w*\] Error|: error |Fatal: | Error: ';
  S.SummaryAlsoRx:= FLOOR_RX;
  Result:= S;
end;

procedure TDLT210c4CsvDriverTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4eExe.Check(FRec, Spec, 't210c4csvdriver');
end;

procedure TDLT210c4CsvDriverTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c4CsvDriverTestsTest.T210c4CsvDriverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT210c4CsvDriverTestsTest.ControlFailIsRejected;
begin
  Assert.IsFalse(Accepts('SUMMARY pass=88 fail=1'), 'SUMMARY fail=1 must be rejected');
end;

procedure TDLT210c4CsvDriverTestsTest.ControlBelowFloorIsRejected;
begin
  Assert.IsFalse(Accepts('SUMMARY pass=3 fail=0'), 'SUMMARY below the floor must be rejected');
end;

procedure TDLT210c4CsvDriverTestsTest.ControlAtFloorIsAccepted;
begin
  Assert.IsTrue(Accepts('SUMMARY pass=88 fail=0'), 'SUMMARY at the floor must be accepted');
end;

initialization
  TC4Registry.Add('T210c4CsvDriverCheck', TT4eExe.Ids(Spec.Verdict));
  TDUnitX.RegisterTestFixture(TDLT210c4CsvDriverTestsTest);

end.
