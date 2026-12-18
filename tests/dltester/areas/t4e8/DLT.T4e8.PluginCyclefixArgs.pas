unit DLT.T4e8.PluginCyclefixArgs;

/// <summary>Twin of run_plugin_cyclefix_args.ps1 (E18 Task 15): pins DragLint.Plugin.CycleFix, the pure half of the IDE's
/// `cycles --fix` surface: A the exact engine command lines (and the plugin source wiring that passes the active platform),
/// T the time limits, L the SCC rows read from a captured `cycles --causes` run, O the one-line outcome rendered from
/// captured cycle-fix/1 documents. The runner builds CycleFixArgsHarness.dpr (dcc64 -CC -U plugin dir) and feeds its
/// key=value output (run with the fixture folder as argument) to the checks.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// 1 build + 1 completion + 8 A + 9 T + 9 L + 10 O checks = 38 checks -> 38 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_cyclefix_args.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PluginCyclefixArgsTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the harness once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8PluginCyclefixArgsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 4;
  DRY = 'cycles --fix --project "<P>" --db "<D>" --platform win32 --cycle 2 --format json';
  C_BUILD = 'CycleFixArgsHarness.dpr builds (Win64)';
  C_DONE = 'harness ran to completion';
  CHK: array[0..35] of string = (
    'A1 Dry run for cycle 2',
    'A2 Apply = the dry run + --apply',
    'A3 the menu runs a text dry run (engine-picked SCC), never --apply',
    'A4 the list query carries --causes (the fix object lives there)',
    'A5 no platform known: the flag is left out (the engine''s win64 default)',
    'A6 the tab''s list, Dry run and Apply and the menu pass the active platform',
    'A7 the Apply question names the group, its units, the backups and the rollback',
    'A8 RunFix asks before it saves or queues anything, and only for Apply',
    'T1 CYCLE_FIX_TIMEOUT_MS is 0 = no limit (owner ruling 2026-10-26; run_cyclefix_timeouts.ps1)',
    'T2 ... and the engine runs IDE jobs without --build-timeout (unbounded builds, Cancel stops them)',
    'T3 the other Uses & Deps sections keep 180 s (ENGINE_TIMEOUT_MS, on all three off-main-thread runs)',
    'T4 the tab''s Dry run / Apply job runs under CYCLE_FIX_TIMEOUT_MS',
    'T5 the menu dry run passes CYCLE_FIX_TIMEOUT_MS; other menu reports keep 180 s',
    'T6 Dry run / Apply go through the JobQueue, not the blocking RunEngine',
    'T7 a second start is refused while a run is in flight',
    'T8 both fix buttons follow the in-flight state',
    'T9 OnDone re-enables first, before any outcome branch (completion, failure, timeout)',
    'L1 one row per SCC (3 on circular-demo), banner + note tolerated',
    'L2 rows are numbered 1..n, the --cycle value',
    'L3 units joined in engine order',
    'L4 fix.available + part read',
    'L5 fixable caption',
    'L6 an unfixable SCC carries fix.reason',
    'L7 unfixable caption says why',
    'L8 an empty array -> no rows',
    'L9 no JSON at all -> no rows, no exception',
    'O1 dirty baseline: readable, refused, baseline error',
    'O2 dirty baseline reads "refused: dirty-baseline -- <first dcc line>"',
    'O3 ... and wrote nothing',
    'O4 per-cycle refusals: kind + file, verdict, baseline, repairs',
    'O5 a clean dry run says nothing was written',
    'O6 ... and leaves nothing to reload',
    'O7 an apply: verified, files written',
    'O8 ... and every written[] path is handed to the reload',
    'O9 no document: unreadable, and NOT reported as nothing written',
    'O10 another verb''s document is not a cycle-fix/1 outcome');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_DONE];
  for var C: string in CHK do
    Result:= Result + [C];
end;

function Between(const pText, pPattern: string): string;
begin
  Result:= TRegEx.Match(pText, pPattern).Value;
end;

function Kvv(pKv: TDictionary<string, string>; const pKey: string): string;
begin
  if not pKv.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure RecordChecks(pRec: TC4Rec; const pOut, pFrame, pEditor: string);
begin
  var Kv: TDictionary<string, string>:= TT4e8.KeyValues(pOut, False);
  try
    pRec.Add(C_DONE, C4Rx(pOut, '(?m)^DONE'), pOut);
    pRec.Add(CHK[0], Kvv(Kv, 'args.dry') = DRY, 'got: ' + Kvv(Kv, 'args.dry'));
    pRec.Add(CHK[1], Kvv(Kv, 'args.apply') = DRY + ' --apply', 'got: ' + Kvv(Kv, 'args.apply'));
    pRec.Add(CHK[2], Kvv(Kv, 'args.menu') = 'cycles --fix --project "<P>" --db "<D>" --platform win32 --format text', 'got: ' + Kvv(Kv, 'args.menu'));
    pRec.Add(CHK[3], Kvv(Kv, 'args.list') = 'cycles --project "<P>" --db "<D>" --platform win32 --format json --causes', 'got: ' + Kvv(Kv, 'args.list'));
    pRec.Add(CHK[4], Kvv(Kv, 'args.dry.noplat') = 'cycles --fix --project "<P>" --db "<D>" --cycle 2 --format json',
      'got: ' + Kvv(Kv, 'args.dry.noplat'));
    pRec.Add(CHK[5], pFrame.Contains('CycleListArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary)') and
      pFrame.Contains('CycleFixApplyArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary, N)') and
      pFrame.Contains('CycleFixDryRunArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary, N)') and
      pEditor.Contains('CycleFixMenuArgs(Proj, Db, GetActivePlatformForLibrary)'));
    pRec.Add(CHK[6], Kvv(Kv, 'confirm.apply') = 'Apply the mechanical fix to circular group 1? |  | ' + Kvv(Kv, 'rows.0.units') +
      ' |  | drag-lint writes the edited and new units into the project (with .BCK backups), builds it and re-indexes it; ' +
      'a failed build is rolled back. Use Dry run first to see the plan.', 'got: ' + Kvv(Kv, 'confirm.apply'));
    var RunFixA: string:= Between(pFrame, 'procedure TCircularUsesSection\.RunFix\([\s\S]*?end; // procedure');
    var AskAt: Integer:= RunFixA.IndexOf('MessageDlg(CycleFixApplyConfirmText(Row), mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes');
    { 1.70 v170b: SaveAllModules(<why>) asks itself before it saves (no silent Save All) }
    pRec.Add(CHK[7], (AskAt > 0) and (AskAt < RunFixA.IndexOf('SaveAllModules(')) and RunFixA.Contains('if AApply then'));

    pRec.Add(CHK[8], Kvv(Kv, 'timeout.cyclefix') = '0', 'got: ' + Kvv(Kv, 'timeout.cyclefix'));
    var NoBt: Boolean:= True;
    for var Val: string in Kv.Values do
      if C4Rx(Val, '--build-timeout') then
        NoBt:= False;
    pRec.Add(CHK[9], NoBt);
    pRec.Add(CHK[10], C4Rx(pFrame, '(?m)^\s*ENGINE_TIMEOUT_MS\s*=\s*180000;') and pFrame.Contains('ENGINE_TIMEOUT_MS, ShowDryRun)') and
      pFrame.Contains('ENGINE_TIMEOUT_MS, ShowCycles)') and pFrame.Contains('end, ENGINE_TIMEOUT_MS)'));
    pRec.Add(CHK[11], C4Rx(pFrame, 'Job\.TimeoutMs\s*:=\s*CYCLE_FIX_TIMEOUT_MS;'));
    pRec.Add(CHK[12], pEditor.Contains('DLRunReport(CycleFixMenuArgs(Proj, Db, GetActivePlatformForLibrary), ' +
      '''drag-lint-circular-uses-fix.txt'', CYCLE_FIX_TIMEOUT_MS);') and C4Rx(pEditor, 'REPORT_TIMEOUT_MS\s*=\s*180000;') and
      pEditor.Contains('RunAndCaptureStdout(Cmd, Output, ATimeoutMs);'));
    var RunFix: string:= Between(pFrame, 'procedure TCircularUsesSection\.RunFix\([\s\S]*?end; // procedure');
    pRec.Add(CHK[13], (RunFix <> '') and RunFix.Contains('JobQueue.Enqueue(Job)') and RunFix.Contains('Job.Busy       := True') and
      not RunFix.Contains('RunEngine('));
    pRec.Add(CHK[14], RunFix.Contains('if FRunning or JobQueueBusy then'));
    var SetRun: string:= Between(pFrame, 'procedure TCircularUsesSection\.SetRunning\([\s\S]*?\r?\nend;');
    pRec.Add(CHK[15], SetRun.Contains('FBtnTickAll.Enabled:= not AValue') and SetRun.Contains('FBtnApply.Enabled  := not AValue'));
    var Finish: string:= Between(pFrame, 'procedure TCircularUsesSection\.FinishFix\([\s\S]*?end; // procedure');
    pRec.Add(CHK[16], (Finish <> '') and (Finish.IndexOf('SetRunning(False)') >= 0) and
      (Finish.IndexOf('SetRunning(False)') < Finish.IndexOf('PROCRUN_TIMED_OUT_EXIT_CODE')));

    pRec.Add(CHK[17], Kvv(Kv, 'rows.count') = '3', 'got: ' + Kvv(Kv, 'rows.count'));
    pRec.Add(CHK[18], (Kvv(Kv, 'rows.0.cycle') = '1') and (Kvv(Kv, 'rows.1.cycle') = '2') and (Kvv(Kv, 'rows.2.cycle') = '3'),
      'got: ' + Kvv(Kv, 'rows.0.cycle') + ',' + Kvv(Kv, 'rows.1.cycle') + ',' + Kvv(Kv, 'rows.2.cycle'));
    pRec.Add(CHK[19], Kvv(Kv, 'rows.0.units') = 'demologger <-> democonfig <-> demoaudit <-> demosession', 'got: ' + Kvv(Kv, 'rows.0.units'));
    pRec.Add(CHK[20], SameText(Kvv(Kv, 'rows.0.fixable'), 'TRUE') and (Kvv(Kv, 'rows.0.part') = 'a'), 'got: ' + Kvv(Kv, 'rows.0.fixable') + ' ' + Kvv(Kv, 'rows.0.part'));
    pRec.Add(CHK[21], Kvv(Kv, 'rows.0.caption') = '1. demologger <-> democonfig <-> demoaudit <-> demosession   -- fixable (part a)',
      'got: ' + Kvv(Kv, 'rows.0.caption'));
    pRec.Add(CHK[22], SameText(Kvv(Kv, 'rows.1.fixable'), 'FALSE') and Kvv(Kv, 'rows.1.reason').StartsWith('receiver-unknown: `TDemoGagePort`'),
      'got: ' + Kvv(Kv, 'rows.1.fixable') + ' ' + Kvv(Kv, 'rows.1.reason'));
    pRec.Add(CHK[23], Kvv(Kv, 'rows.1.caption').StartsWith('2. demouiconnect <-> demogageport   -- not fixable: receiver-unknown: '),
      'got: ' + Kvv(Kv, 'rows.1.caption'));
    pRec.Add(CHK[24], Kvv(Kv, 'rows.empty') = '0', 'got: ' + Kvv(Kv, 'rows.empty'));
    pRec.Add(CHK[25], Kvv(Kv, 'rows.garbage') = '0', 'got: ' + Kvv(Kv, 'rows.garbage'));

    pRec.Add(CHK[26], SameText(Kvv(Kv, 'refused.readable'), 'TRUE') and (Kvv(Kv, 'refused.refusals') = '1') and (Kvv(Kv, 'refused.baseline') = 'error'),
      'got: ' + Kvv(Kv, 'refused.readable') + ' ' + Kvv(Kv, 'refused.refusals') + ' ' + Kvv(Kv, 'refused.baseline'));
    pRec.Add(CHK[27], Kvv(Kv, 'refused.text') = 'cycles --fix (dry run): refused: dirty-baseline -- DemoConfig.pas(1): error E1038: ' +
      'Unit identifier ''DemoConfigX'' does not match file name; baseline error.', 'got: ' + Kvv(Kv, 'refused.text'));
    pRec.Add(CHK[28], SameText(Kvv(Kv, 'refused.wrote'), 'FALSE'));
    pRec.Add(CHK[29], Kvv(Kv, 'cycle.text') = 'cycles --fix (dry run): verdict refused; refused: receiver-unknown -- DemoUIConnect.pas; ' +
      'refused: manual-edit -- DemoGagePort.pas; baseline ok; 0 repair(s).', 'got: ' + Kvv(Kv, 'cycle.text'));
    pRec.Add(CHK[30], Kvv(Kv, 'dry.text') = 'cycles --fix (dry run): verdict mechanical; baseline ok; 0 repair(s); nothing written (dry run) ' +
      '-- press Apply to write and verify.', 'got: ' + Kvv(Kv, 'dry.text'));
    pRec.Add(CHK[31], (Kvv(Kv, 'dry.written') = '0') and SameText(Kvv(Kv, 'dry.wrote'), 'FALSE'), 'got: ' + Kvv(Kv, 'dry.written') + ' ' + Kvv(Kv, 'dry.wrote'));
    pRec.Add(CHK[32], Kvv(Kv, 'applied.text') = 'cycles --fix (apply): verdict mechanical; baseline ok; 0 repair(s); verified; 9 file(s) written.',
      'got: ' + Kvv(Kv, 'applied.text'));
    pRec.Add(CHK[33], (Kvv(Kv, 'applied.written') = '9') and SameText(Kvv(Kv, 'applied.wrote'), 'TRUE') and SameText(Kvv(Kv, 'applied.verified'), 'TRUE'),
      'got: ' + Kvv(Kv, 'applied.written') + ' ' + Kvv(Kv, 'applied.wrote') + ' ' + Kvv(Kv, 'applied.verified'));
    pRec.Add(CHK[34], SameText(Kvv(Kv, 'garbage.readable'), 'FALSE') and C4Rx(Kvv(Kv, 'garbage.text'), 'may or may not have been written'),
      'got: ' + Kvv(Kv, 'garbage.text'));
    pRec.Add(CHK[35], SameText(Kvv(Kv, 'other.readable'), 'FALSE'), 'got: ' + Kvv(Kv, 'other.readable'));
  finally
    Kv.Free;
  end;
end;

procedure TDLT4e8PluginCyclefixArgsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8cfargs');
  try
    try
      var B, R: TDLProcResult;
      var Plugin: string:= TDLPaths.Repo('src\delphi-plugin');
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\cyclefixargs'), 'CycleFixArgsHarness.dpr',
        '-CC -U"' + Plugin + '"', False, [TDLPaths.Repo('tests\fixtures\cyclefix')], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then  // dl:ok negated-condition-with-else@aa3a -- REVIEWED 2026-12-08 DTEST4E-LINT: test branch order mirrors the runner
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness did not build')
      else
        RecordChecks(FRec, R.Both, TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.UsesDepsFrame.pas')),
          TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.Editor.pas')));
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8PluginCyclefixArgsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PluginCyclefixArgsTest.TT4e8PluginCyclefixArgsCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PluginCyclefixArgsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PluginCyclefixArgsTest);

end.
