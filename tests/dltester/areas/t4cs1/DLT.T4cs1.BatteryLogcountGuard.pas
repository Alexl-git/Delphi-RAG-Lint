unit DLT.T4cs1.BatteryLogcountGuard;

/// <summary>Twin of run_battery_logcount_guard.ps1 (1.62 TESTINFRA3): lib\BatteryLogCount.ps1 Get-RunnerFailCount must not count a PASS line that merely contains the word FAIL, must count the real FAIL lines, and 0 for a missing log. Two planted logs (a clean one with three PASS/SKIP lines containing FAIL, a bad one with three real fail lines); the old plain-text counter (every line containing FAIL) is applied in this unit as the positive control that the clean log can tell the two counters apart.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). The counter under test runs in a pwsh child that dot-sources the tree's lib\BatteryLogCount.ps1. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_battery_logcount_guard.ps1 twin.</summary>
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
  System.IOUtils,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_OLD = 'positive control: the old plain-text counter over-counts the clean log';
  ID_CLEAN = 'clean log (PASS lines containing FAIL) counts 0';
  ID_BAD = 'bad log counts the 3 real fail lines';
  ID_MISSING = 'missing log counts 0';
  EXPECT_OLD = 3;
  EXPECT_BAD = 3;

/// <summary>Get-RunnerFailCount of one log in a pwsh child.</summary>
function RunnerFailCount(pFx: TC4Fx; const pLog: string): string;
begin
  var Cmd: string:= '. ''' + TDLPaths.Repo('tests\autotest\lib\BatteryLogCount.ps1') + '''; Get-RunnerFailCount -Path ''' + pLog + '''';
  Result:= Trim(TT4cs1.Pwsh(pFx, ['-Command', Cmd]).StdOut);
end;

/// <summary>The old counter: lines containing FAIL (case-insensitive simple match).</summary>
function OldCount(const pLog: string): Integer;
begin
  Result:= 0;
  for var L: string in TFile.ReadAllLines(pLog) do
    if L.ToUpper.Contains('FAIL') then
      Inc(Result);
end;

procedure TDLT4cs1BatteryLogcountGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1logcount');
  try
    var Clean: string:= Fx.P('clean.log');
    TFile.WriteAllText(Clean, '  PASS  exe alone FAILS (positive control)'#13#10'[PASS] x FAILED as planned'#13#10'  SKIP  FAIL words'#13#10, TEncoding.ASCII);
    var Bad: string:= Fx.P('bad.log');
    TFile.WriteAllText(Bad, '  PASS  ok'#13#10'  FAIL  real one'#13#10'[FAIL] another'#13#10'FAILED sections (1 of 3)'#13#10, TEncoding.ASCII);
    var Old: Integer:= OldCount(Clean);
    FRec.Add(ID_OLD, Old >= EXPECT_OLD, 'old=' + IntToStr(Old));
    var C: string:= RunnerFailCount(Fx, Clean);
    FRec.Add(ID_CLEAN, C = '0', 'got ' + C);
    var B: string:= RunnerFailCount(Fx, Bad);
    FRec.Add(ID_BAD, B = IntToStr(EXPECT_BAD), 'got ' + B);
    var M: string:= RunnerFailCount(Fx, Fx.P('nope.log'));
    FRec.Add(ID_MISSING, M = '0', 'got ' + M);
  finally
    Fx.Free;
  end;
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
