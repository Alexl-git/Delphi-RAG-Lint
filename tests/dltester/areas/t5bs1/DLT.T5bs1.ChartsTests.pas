unit DLT.T5bs1.ChartsTests;

/// <summary>Twin of tests\charts\run_charts_tests.ps1: the charts DUnitX project (tests\charts\ChartsTests.dpr, 500+ tests over the
/// charts core, adapters, text, SQL and trace chains) builds with the CLI's search path plus the DUnitX release units, runs from the
/// repo root against the platform's tree-sitter DLLs and ends with exit code 0 and a summary line "N passed, 0 failed" with N above 0.</summary>
/// <remarks>The runner prints ONE outcome (runner exit code 0); this twin asserts it in three tests: the build, the exit code, and the
/// summary (a run that printed no summary, or "0 passed", is a failure just like in the runner). It is NOT a guard that can pass vacuously:
/// the engine under test is compiled into ChartsTests.exe itself, so a stub engine does not change the verdict and the RED proof is a
/// source mutation of one charts test expectation. The compile goes through the DTEST4E gate (TT4eDcc slot) and the work folder is
/// dropped at the end. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_charts_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1ChartsTestsTest = class
  strict private
    FWork: string;
    FBuildOk: Boolean;
    FBuildLog: string;
    FExit: Integer;
    FOut: string;
  public
    /// <summary>Builds ChartsTests.dpr and runs it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The charts test project compiles.</summary>
    [Test] procedure BuildSucceeds;
    /// <summary>runner exit code 0: the charts test exe exits 0.</summary>
    [Test] procedure RunnerExitCodeZero;
    /// <summary>The exe printed "N passed, 0 failed" with N above 0.</summary>
    [Test] procedure SummaryHasPassesAndNoFailures;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4e10.Common;

const
  DUNITX_LIB = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release';
  DOT_EXE = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';
  RUN_TIMEOUT_MS = 600000;
  TAIL_LEN = 800;
  BUILD_TAIL_LEN = 1500;

procedure TDLT5bs1ChartsTestsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('chartstests');
  var Dcu: string:= TPath.Combine(FWork, 'dcu');
  TDirectory.CreateDirectory(Dcu);
  var Args: string:= TT4e10.CliDccArgs.Replace('-U"', '-U"' + DUNITX_LIB + ';');
  var B: TDLProcResult:= TT4e10.HarnessBuild(TDLPaths.Repo('tests\charts'), 'ChartsTests.dpr', '-B -NU"' + Dcu + '" ' + Args, FWork);
  FBuildOk:= TT4e10.BuildOk(B);
  FBuildLog:= B.StdOut;
  if not FBuildOk then
    Exit;
  TT4e10.CopyTreeSitterDlls(FWork);
  if (GetEnvironmentVariable('DRAGLINT_DOT') = '') and TFile.Exists(DOT_EXE) then
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DOT_EXE));
  var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(FWork, 'ChartsTests.exe'), [], TPath.GetDirectoryName(TDLPaths.Repo('tests')), RUN_TIMEOUT_MS);
  FExit:= R.ExitCode;
  FOut:= R.StdOut + R.StdErr;
end;

procedure TDLT5bs1ChartsTestsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5bs1ChartsTestsTest.BuildSucceeds;
begin
  Assert.IsTrue(FBuildOk, 'compile failed: ' + Copy(FBuildLog, Length(FBuildLog) - BUILD_TAIL_LEN, BUILD_TAIL_LEN));
end;

procedure TDLT5bs1ChartsTestsTest.RunnerExitCodeZero;
begin
  Assert.IsTrue(FBuildOk, 'not reached: the build failed');
  Assert.AreEqual(0, FExit, 'ChartsTests.exe exit code; tail: ' + Copy(FOut, Length(FOut) - TAIL_LEN, TAIL_LEN));
end;

procedure TDLT5bs1ChartsTestsTest.SummaryHasPassesAndNoFailures;
begin
  Assert.IsTrue(FBuildOk, 'not reached: the build failed');
  var M: TMatch:= TRegEx.Match(FOut, '(\d+) passed, 0 failed');
  Assert.IsTrue(M.Success, 'no "N passed, 0 failed" summary in the output; tail: ' + Copy(FOut, Length(FOut) - TAIL_LEN, TAIL_LEN));
  Assert.IsTrue(StrToInt(M.Groups[1].Value) > 0, 'no test ran');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5bs1ChartsTestsTest);

end.
