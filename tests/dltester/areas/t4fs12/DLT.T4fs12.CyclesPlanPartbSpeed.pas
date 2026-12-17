unit DLT.T4fs12.CyclesPlanPartbSpeed;

/// <summary>Twin of run_cycles_plan_partb_speed.ps1 (lane 148 HP2B, hub-SCC spec P2b part b): `cycles --plan --ctor-wide` Part B render speed on a REAL hub group. On a COPY of the Loader index it asserts exit 0, a `### Part B` section, the DRAGLINT_CYCLE_TIMING stage `RenderIntfCycle RenderPartB` printed and under the budget (default 60000 ms), and, with a reference plan, byte-identical stdout. Without a Loader index copy the runner SKIPs (exit 0): a measurement guard with nothing to measure.</summary>
/// <remarks>Twin of run_cycles_plan_partb_speed.ps1. The runner's parameters are read from the environment (DLT_PARTB_DB = -Db, DLT_PARTB_PROJECT = -Project, DLT_PARTB_LIBDB = -LibDb, DLT_PARTB_REFPLAN = -RefPlan, DLT_PARTB_BUDGETMS = -BudgetMs) with the runner's defaults; unset gives the runner's default run, the SKIP. Same arms and conditions: the skip arm (no -Db, a missing -Db, or a missing project), exit 0, Part B, the timing line, the budget, the byte comparison. A -Db or a -LibDb that is a real index location is only ever given to the engine as a TT4fDb.ScratchCopy. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycles_plan_partb_speed.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12CyclesPlanPartbSpeedTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclesPlanPartbSpeedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs12.Common;

const
  IdSkip = 'no Loader index copy (-Db) or project: measurement guard, nothing to measure';
  IdExit = 'cycles --plan exit code 0 (got *)';
  IdPartB = 'the plan prints a Part B section';
  IdTiming = 'DRAGLINT_CYCLE_TIMING printed the RenderPartB stage';
  IdBudget = 'RenderPartB * ms <= budget * ms';
  IdRef = 'plan stdout byte-identical to *';
  DefaultProject = 'C:\Projects\Loader2019\Loader2025.dproj';  // dl:ok hardcoded-absolute-path@01b2 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  DefaultLibDb = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@2472 -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  DefaultBudgetMs = 60000;
  RunTimeoutMs = 1800000;  // dl:ok unreadable-literal@e796 -- REVIEWED 2026-12-09 DTEST4F: fixture text copied from the runner
  TimingVar = 'DRAGLINT_CYCLE_TIMING';

function EnvOr(const pName, pDefault: string): string;
begin
  Result:= GetEnvironmentVariable(pName);
  if Result = '' then
    Result:= pDefault;
end;

procedure TDLT4fs12CyclesPlanPartbSpeedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Db: string:= EnvOr('DLT_PARTB_DB', '');
  var Project: string:= EnvOr('DLT_PARTB_PROJECT', DefaultProject);
  FSkip:= (Db = '') or (not TFile.Exists(Db)) or (not TFile.Exists(Project));
  FRec.Add(IdSkip, FSkip, 'Db=[' + Db + '] Project=[' + Project + ']');
  if FSkip then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-partb');
  try
    var Copy: string:= TT4fDb.ScratchCopy(Db, Fx.Work);
    var LibDb: string:= EnvOr('DLT_PARTB_LIBDB', DefaultLibDb);
    var Budget: Integer:= StrToIntDef(EnvOr('DLT_PARTB_BUDGETMS', ''), DefaultBudgetMs);
    var RefPlan: string:= EnvOr('DLT_PARTB_REFPLAN', '');
    var Args: TArray<string>:= ['cycles', '--plan', '--ctor-wide', '--project', Project, '--db', TT4fDb.Guard(Copy)];
    if TFile.Exists(LibDb) then
    begin
      TDirectory.CreateDirectory(Fx.P('lib'));
      Args:= Args + ['--library-db', TT4fDb.Guard(TT4fDb.ScratchCopy(LibDb, Fx.P('lib')))];
    end;
    SetEnvironmentVariable(TimingVar, '1');
    var R: TDLProcResult;
    try
      R:= TT4s12.Go(TT4s12.EngineCopy(Fx.P('engine')), Fx.Work, Args, RunTimeoutMs);
    finally
      SetEnvironmentVariable(TimingVar, nil);
    end;
    FRec.Add(IdExit, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString);
    FRec.Add(IdPartB, R.StdOut.Contains('### Part B'), 'no Part B section');
    var M: TMatch:= TRegEx.Match(R.StdErr, 'cycles plan timing: RenderIntfCycle RenderPartB (\d+) ms');
    FRec.Add(IdTiming, M.Success, 'no timing line');
    if M.Success then
    begin
      var Ms: Int64:= StrToInt64(M.Groups[1].Value);
      FRec.Add(IdBudget, Ms <= Budget, 'RenderPartB ' + Ms.ToString + ' ms, budget ' + Budget.ToString + ' ms');
    end;
    if RefPlan <> '' then
      FRec.Add(IdRef, C4SameBytes(TFile.ReadAllBytes(RefPlan), TEncoding.UTF8.GetBytes(R.StdOut)), 'plan differs from ' + RefPlan);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12CyclesPlanPartbSpeedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12CyclesPlanPartbSpeedTest.T1CyclesPlanPartbSpeedCheck(const pId: string);
begin
  if pId = IdSkip then
  begin
    if not FSkip then
      Assert.Pass('SKIP: inputs given: the skip arm is not taken');
    FRec.AssertCheck(pId);
    Exit;
  end;
  if FSkip then
    Assert.Pass('SKIP: ' + IdSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclesPlanPartbSpeedCheck', [IdSkip, IdExit, IdPartB, IdTiming, IdBudget, IdRef]);
  TDUnitX.RegisterTestFixture(TDLT4fs12CyclesPlanPartbSpeedTest);

end.
