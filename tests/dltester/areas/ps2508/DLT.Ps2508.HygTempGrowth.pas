unit DLT.Ps2508.HygTempGrowth;

/// <summary>Twin of run_v166_DTEST_HYG_temp_growth.ps1 (1.66 DTEST-HYG, plan section 4 "Temp-growth"): after a DLTester run, TEMP gains no new top-level item and the run root &lt;DLTESTER_TEMP&gt;\&lt;runId&gt; is gone.</summary>
/// <remarks>Same checks as the runner, one test each (2 plus the runner's final PASS line). Positive control FIRST: a sandboxed CHILD run of this exe over the category hygplant with DLTESTER_PLANT_LEAK=1 (DLT.Hyg.Plant.PlantedLeak writes a file straight into the TEMP the tester started with, skipping DLT.Temp) must report a problem naming dltester-plant-leak-. Then the real check: the same sandboxed run over hyg,hygplant,selftest,doccache,ported (DL_PS2508_GROWTH_INCLUDE overrides, the runner's -Include) must report none. A problem is a non-zero tester exit, a top-level item left in the child's TEMP, a run root left in its DLTESTER_TEMP 15 s after exit, a new dltester* item in the real TEMP, or no results.tsv. Category ps2508.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>What one sandboxed child run of this tester left.</summary>
  THygChildOutput = record
    /// <summary>Its hygiene problems; empty = clean.</summary>
    Problems: TArray<string>;
    /// <summary>Its exit code.</summary>
    ExitCode: Integer;
    /// <summary>Its NUnit XML; '' when it wrote none.</summary>
    Xml: string;
    /// <summary>Its results.tsv; '' when it wrote none.</summary>
    Results: string;
  end;

  /// <summary>The child run over hyg, hygplant, selftest, doccache and ported that the results twin and the growth twin both judge.</summary>
  /// <remarks>Each of them ran the hyg category in a child of its own until 2.6, minutes of the same tests twice. Not thread-safe.</remarks>
  THygChild = class
  public
    /// <summary>The run; the first caller in this process starts it.</summary>
    /// <returns>What it left.</returns>
    class function Shared: THygChildOutput; static;
  end;

  /// <summary>run_v166_DTEST_HYG_temp_growth.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@ba7a -- REVIEWED 2026-12-23 PS25-08: the DLTester TC4Rec twin pattern: SetupFixture records every check once, each DUnitX case only asserts its recorded verdict
  [Category('ps2508')]
  TDLPs2508HygTempGrowthTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the control and the real sandboxed child once each and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2508HygTempGrowthCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Ps2508.Sandbox;

const
  ID_CTRL = 'control RED';
  ID_REAL = 'no TEMP growth, run root gone';
  ID_PASS = 'PASS (2 checks: control RED, run clean)';
  ENV_INCLUDE = 'DL_PS2508_GROWTH_INCLUDE';
  DEFAULT_INCLUDE = 'hyg,hygplant,selftest,doccache,ported';
  CTRL_INCLUDE = 'hygplant';
  PLANT_ENV = 'DLTESTER_PLANT_LEAK=1';
  PLANT_PREFIX = 'dltester-plant-leak-';
  RUN_TIMEOUT_MS = 2_400_000;
  ROOT_GRACE_MS = 15_000;
  POLL_MS = 250;
  MAX_WHY = 3;

/// <summary>True when the folder holds a top-level 32-hex-digit .tmp (EurekaLog's own DELETE_ON_CLOSE file, held until the tester exits).</summary>
/// <param name="pDir">The folder.</param>
/// <returns>True if such a name exists.</returns>
function HasEurekaTmp(const pDir: string): Boolean;
begin
  Result:= False;
  for var N: string in TPs2508Sandbox.TopNames(pDir) do
    if (Length(N) = 36) and SameText(Copy(N, 33, 4), '.tmp') then
    begin
      Result:= True;
      for var I: Integer:= 1 to 32 do
        if not CharInSet(N[I], ['0'..'9', 'A'..'F', 'a'..'f']) then
          Result:= False;
      if Result then
        Exit;
    end;
end;

/// <summary>The run roots (folders) left in a DLTESTER_TEMP folder.</summary>
/// <param name="pDir">The folder.</param>
/// <returns>Their names.</returns>
function RootDirs(const pDir: string): TArray<string>;
begin
  SetLength(Result, 0);
  if not TDirectory.Exists(pDir) then
    Exit;
  var All: TArray<string>:= TDirectory.GetDirectories(pDir);
  SetLength(Result, Length(All));
  for var I: Integer:= 0 to High(All) do
    Result[I]:= TPath.GetFileName(All[I]);
end;

/// <summary>The runner's Test-TempGrowth: the problems of one sandboxed run (empty = clean).</summary>
/// <param name="pCategories">DUnitX categories of the child run.</param>
/// <param name="pExtraEnv">Extra environment of the child as NAME=value strings.</param>
/// <returns>The problems and the files of the run.</returns>
function TestTempGrowth(const pCategories: string; const pExtraEnv: array of string): THygChildOutput;
begin
  var Pr: TList<string>:= TList<string>.Create;
  var Sb: TPs2508Sandbox:= TPs2508Sandbox.Create('ps2508grow');
  var RealTemp: string:= GetEnvironmentVariable('TEMP'); // dl-hyg:ok only listed, before and after the child run: the check is that nothing is added there
  try
    var RealBefore: TArray<string>:= TPs2508Sandbox.TopNames(RealTemp);
    var P: TDLProcResult:= Sb.Run(['--exitbehavior:Continue', '--xml:' + Sb.Xml, '--include:' + pCategories], pExtraEnv, RUN_TIMEOUT_MS);
    Result.ExitCode:= P.ExitCode;
    Result.Xml:= if TFile.Exists(Sb.Xml) then TFile.ReadAllText(Sb.Xml, TEncoding.UTF8) else '';
    Result.Results:= if TFile.Exists(Sb.Results) then TFile.ReadAllText(Sb.Results, TEncoding.UTF8) else '';
    if P.ExitCode <> 0 then
    begin
      var Why: TList<string>:= TList<string>.Create;
      try
        for var M: TMatch in TRegEx.Matches(P.StdOut, '^.*Test (Failed|Errored) :.*$', [roMultiLine]) do
          if Why.Count < MAX_WHY then
            Why.Add(M.Value.Trim);
        Pr.Add(Format('tester exit %d: %s', [P.ExitCode, string.Join(' | ', Why.ToArray)]));
      finally
        Why.Free;
      end;
    end;
    // INTPS24: an EurekaLog-built tester holds a <32 hex>.tmp in its start TEMP until the process ends; it gets the
    // same grace as the run root below to vanish, and is reported when it is still there.
    var ElDeadline: TDateTime:= Now + ROOT_GRACE_MS / MSecsPerDay;
    while HasEurekaTmp(Sb.Temp) and (Now < ElDeadline) do
      Sleep(POLL_MS);
    for var N: string in TPs2508Sandbox.TopNames(Sb.Temp) do
      Pr.Add('TEMP gained top-level item: ' + N);
    // A root the tester's own handles kept alive is deleted by its exit cleaner a moment after exit.
    var Deadline: TDateTime:= Now + ROOT_GRACE_MS / MSecsPerDay;
    while (Length(RootDirs(Sb.Dlt)) > 0) and (Now < Deadline) do
      Sleep(POLL_MS);
    for var D: string in RootDirs(Sb.Dlt) do
      Pr.Add('run root not deleted: ' + D);
    var Before: TList<string>:= TList<string>.Create(RealBefore);
    try
      for var N: string in TPs2508Sandbox.TopNames(RealTemp) do
        if not Before.Contains(N) and N.ToLower.StartsWith('dltester') then
          Pr.Add('real TEMP gained tester item: ' + N);
    finally
      Before.Free;
    end;
    if not TFile.Exists(Sb.Results) then
      Pr.Add('no results.tsv written (the run did not reach the hygiene logger)');
    Result.Problems:= Pr.ToArray;
  finally
    Sb.Free;
    Pr.Free;
    // The planted leak escapes the sandbox only when the plant ignores TEMP: clean the real one too (TEMP exists: the
    // tester itself runs in it).
    for var F: string in TDirectory.GetFiles(RealTemp, PLANT_PREFIX + '*') do
      TFile.Delete(F);
  end;
end;

var
  GShared: THygChildOutput;
  GSharedRan: Boolean = False;

class function THygChild.Shared: THygChildOutput;
begin
  if not GSharedRan then GShared:= TestTempGrowth(DEFAULT_INCLUDE, []);
  GSharedRan:= True;
  Result:= GShared;
end;

procedure TDLPs2508HygTempGrowthTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Ctrl: TArray<string>:= TestTempGrowth(CTRL_INCLUDE, [PLANT_ENV]).Problems;
  var CtrlText: string:= string.Join('; ', Ctrl);
  var CtrlRed: Boolean:= (Length(Ctrl) > 0) and CtrlText.Contains(PLANT_PREFIX);
  FRec.Add(ID_CTRL, CtrlRed, if CtrlRed then 'RED: ' + CtrlText else 'control stayed GREEN -- the guard cannot see a leak (' + CtrlText + ')');

  var Inc_: string:= GetEnvironmentVariable(ENV_INCLUDE);
  var Real: TArray<string>:= (if Inc_ = '' then THygChild.Shared else TestTempGrowth(Inc_, [])).Problems;
  FRec.Add(ID_REAL, Length(Real) = 0, string.Join('; ', Real));

  var Failed: string;
  var N: Integer:= FRec.Failures(Failed);
  FRec.Add(ID_PASS, N = 0, if N = 0 then '' else 'failed: ' + Failed);
end;

procedure TDLPs2508HygTempGrowthTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2508HygTempGrowthTest.TPs2508HygTempGrowthCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2508HygTempGrowthCheck', [ID_CTRL, ID_REAL, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2508HygTempGrowthTest);

end.
