unit DLT.T4cs1.BatteryLogcountGuard;

/// <summary>The battery's count of failed tests must not count a pass whose name or text merely contains the word FAIL, must count the real failures, and 0 for an empty file. Two planted result files (a clean one with three such passes, a bad one with three failures); the old plain-text counter (every line containing FAIL) is applied to the clean file as the positive control that it can tell the two counters apart.</summary>
/// <remarks>From run_battery_logcount_guard.ps1 (1.62 TESTINFRA3), which tested a counter over log lines. The driver counts the test cases of the result file instead (DLB.TestXml). No child process. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Counting failed tests.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1BatteryLogcountGuardTest = class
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
    procedure T1LogcountCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLB.TestXml;

const
  ID_OLD = 'positive control: the old plain-text counter over-counts the clean file';
  ID_CLEAN = 'clean file (passes whose names contain FAIL) counts 0';
  ID_BAD = 'bad file counts the 3 real failures';
  ID_MISSING = 'empty file counts 0';
  EXPECT_OLD = 3;
  EXPECT_BAD = 3;

/// <summary>A result file with one test case per name; the names in pBad failed.</summary>
function ResultFile(const pGood, pBad: array of string): string;
begin
  Result:= '<test-results><test-suite name="T"><results>'#13#10;
  for var N: string in pGood do
    Result:= Result + '<test-case name="' + N + '" result="Success" success="True" />'#13#10;  // dl:ok concat-in-loop@2708 -- REVIEWED 2026-12-24 PSINFRA26: a few hundred short entries at most, once per run
  for var N: string in pBad do
    Result:= Result + '<test-case name="' + N + '" result="Failure" success="False"><failure><message>no</message></failure></test-case>'#13#10;  // dl:ok concat-in-loop@915f -- REVIEWED 2026-12-24 PSINFRA26: a few hundred short entries at most, once per run
  Result:= Result + '</results></test-suite></test-results>';
end;

/// <summary>The failed cases of a result file.</summary>
function FailCount(const pXml: string): Integer;
begin
  Result:= 0;
  for var C: TDLBTestCase in TDLBTestXml.Cases(pXml, '') do
    if C.Verdict = tvFail then
      Inc(Result);
end;

/// <summary>The old counter: lines containing FAIL (case-insensitive simple match).</summary>
function OldCount(const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if L.ToUpper.Contains('FAIL') then
      Inc(Result);
end;

procedure TDLT4cs1BatteryLogcountGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Clean: string:= ResultFile(['ExeAloneFAILS', 'X_FAILED_AsPlanned', 'FAIL_Words'], []);
  var Old: Integer:= OldCount(Clean);
  FRec.Add(ID_OLD, Old >= EXPECT_OLD, 'old=' + IntToStr(Old));
  var N: Integer:= FailCount(Clean);
  FRec.Add(ID_CLEAN, N = 0, 'got ' + IntToStr(N));
  N:= FailCount(ResultFile(['Ok'], ['One', 'Two', 'Three']));
  FRec.Add(ID_BAD, N = EXPECT_BAD, 'got ' + IntToStr(N));
  N:= FailCount('');
  FRec.Add(ID_MISSING, N = 0, 'got ' + IntToStr(N));
end;

procedure TDLT4cs1BatteryLogcountGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1BatteryLogcountGuardTest.T1LogcountCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LogcountCheck', [ID_OLD, ID_CLEAN, ID_BAD, ID_MISSING]);
  TDUnitX.RegisterTestFixture(TDLT4cs1BatteryLogcountGuardTest);

end.
