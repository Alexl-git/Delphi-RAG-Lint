unit DLT.T5as5.BaselineTests;

/// <summary>Twin of tests\baseline\run_baseline_tests.ps1: BaselineTests.dpr (the baseline fingerprint / filter unit tests) builds
/// with a bare dcc64 and its exe exits 0.</summary>
/// <remarks>The runner has no Check lines: its two verdicts (BUILD FAILED -> exit 1; else the exe's exit code) are the 2 tests.
/// COMPILES (S5 redesign 1): one gated dcc64 per fixture (T5S5.Dcc: HOLD files and the 3-compiler machine cap are waited out,
/// 30 min cap), -NU and -E point into a TDLWorkDir folder, so nothing is written beside the sources (the runner writes the exe
/// into tests\baseline and its DCUs into tests\baseline\_dcu). Without RAD Studio both tests fail, as the runner's build does.
/// Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_baseline_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5BaselineTestsTest = class
  strict private
    FWork: string;
    FBuildOk: Boolean;
    FBuildOut: string;
    FRunCode: Integer;
    FRunOut: string;
  public
    /// <summary>Builds BaselineTests (gated) and runs it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The build log has no error line (the runner's "\bError\b|E2nnn|F2nnn|Fatal" scan).</summary>
    [Test] procedure BaselineBuilds;
    /// <summary>BaselineTests.exe exits 0.</summary>
    [Test] procedure BaselineExeExitsZero;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  TAIL = 1500;

procedure TDLT5as5BaselineTestsTest.SetupFixture;
begin
  FRunCode:= -1;
  FWork:= TDLWorkDir.New('t5as5baseline');
  var B: TDLProcResult:= T5S5.Dcc(TDLPaths.Repo('tests\baseline'), 'BaselineTests.dpr', 'dcc64', FWork, '');
  FBuildOut:= B.Both;
  FBuildOk:= T5S5.HasDelphi and not TRegEx.IsMatch(FBuildOut, '\bError\b|E2\d{3}|F2\d{3}|Fatal', [roIgnoreCase]) and
    FBuildOut.Contains('BUILD_EXITCODE=');
  if not FBuildOk then
    Exit;
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(FWork, 'bin\BaselineTests.exe'), [], FWork);
  FRunCode:= R.ExitCode;
  FRunOut:= R.Both;
end;

procedure TDLT5as5BaselineTestsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as5BaselineTestsTest.BaselineBuilds;
begin
  Assert.IsTrue(FBuildOk, 'BUILD FAILED: ' + Copy(FBuildOut, Length(FBuildOut) - TAIL, TAIL));
end;

procedure TDLT5as5BaselineTestsTest.BaselineExeExitsZero;
begin
  Assert.AreEqual(0, FRunCode, 'BaselineTests.exe exit; output: ' + Copy(FRunOut, Length(FRunOut) - TAIL, TAIL));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as5BaselineTestsTest);

end.
