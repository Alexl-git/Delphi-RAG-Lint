unit DLT.T4bs1.CyclefixA1Reindex;

/// <summary>Twin of run_cyclefix_a1_reindex.ps1 (plan A1): `cycles --fix` on a project whose indexed file changed on disk. The main arm (`--apply` re-indexes once, applies, builds the copy with the compiler), control 1 a dry run (no --apply) exits 1 with stale-file and never re-indexes, control 2 `--apply --no-reindex` exits 1 with stale-file, control 3 `--apply` with the re-run marker DRAGLINT_CYCLEFIX_REINDEXED=1 exits 1 with stale-file saying "still stale after a re-index", control 4 an untouched copy has no reindex_before, and the re-index scratch is deleted when the run ends.</summary>
/// <remarks>All 9 checks of the runner (main 4, controls 4, scratch 1). Each case is a copy of circular-demo, indexed, then DemoLogger.pas gets a trailing comment line after a 1.1 s pause (mtime and sha change). The engine is SPAWNED (DLT.T3s1.Common); `--apply` builds the copy with the compiler, so those two spawns hold one TT4eDcc.Slot. The re-run marker is set for that one spawn. The scratch check looks in the temp folder of the process (the engine's scratch root) for draglint_cyclefix_* folders whose reindex-before.log names this run's work folder. Category t4bs1.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_a1_reindex.ps1 twin (all 9 checks).</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixA1ReindexTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every arm once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixA1ReindexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Process,
  DLT.Temp,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T4e.Dcc,
  DLT.T4bs1.Common;

type
  /// <summary>A stale copy: its folder and index.</summary>
  TStale = record
    Dir: string;
    Db: string;
  end;

  /// <summary>One `cycles --fix` run: exit, stdout, the refusal kinds of cycle 1, whether reindex_before is present.</summary>
  TFixRun = record
    Code: Integer;
    Out: string;
    Kinds: string;
    HasReindex: Boolean;
    ReindexOk: Boolean;
    Written: Integer;
  end;

/// <summary>Copies circular-demo, indexes it and edits DemoLogger.pas afterwards (the runner's New-Stale with Touch).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pTag">Name of the copy.</param>
/// <returns>The folder and the index.</returns>
function NewStale(pFx: TC4Fx; const pTag: string; pTouch: Boolean = True): TStale;  // dl:ok boolean-flag-parameter@d70b -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAF: private helper mirroring the runner New-Stale -Touch switch
begin
  Result.Dir:= TT3s5.Tree(pFx, 'circular-demo', pTag, True);
  Result.Db:= pFx.P(pTag + '.sqlite');
  TT3.Go(pFx, ['index', '--project', TPath.Combine(Result.Dir, 'CircularDemo.dproj'), '--db', Result.Db]);
  if not pTouch then
    Exit;
  Sleep(1100);  // dl:ok large-magic-number@5b20, magic-literal@5b20 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
  TFile.AppendAllText(TPath.Combine(Result.Dir, 'DemoLogger.pas'), #13#10'// edited after the index was built'#13#10, TEncoding.ASCII);
end;

/// <summary>The runner's Run-Fix: `cycles --fix` of cycle 1 as JSON, stdout only.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pCase">The stale copy.</param>
/// <param name="pExtra">Extra arguments (--apply ...).</param>
/// <param name="pMarker">True to set DRAGLINT_CYCLEFIX_REINDEXED=1 for the spawn.</param>
/// <returns>The parsed run.</returns>
function RunFix(pFx: TC4Fx; const pCase: TStale; const pExtra: array of string; pMarker: Boolean): TFixRun;  // dl:ok boolean-flag-parameter@3a48 -- REVIEWED 2026-12-06 DTEST4B: private helper mirroring the runner Run-Fix env switch; splitting it would duplicate the whole spawn
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', '1800', '--project', TPath.Combine(pCase.Dir, 'CircularDemo.dproj'), '--db', pCase.Db,
    '--cycle', '1', '--library-db', 'none', '--format', 'json'];
  for var S: string in pExtra do
    A:= A + [S];
  if pMarker then
    SetEnvironmentVariable('DRAGLINT_CYCLEFIX_REINDEXED', '1');
  var R: TDLProcResult;
  try
    R:= TT3.Go(pFx, A, False, 600000);  // dl:ok large-magic-number@2edc, magic-literal@2edc -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
  finally
    if pMarker then
      SetEnvironmentVariable('DRAGLINT_CYCLEFIX_REINDEXED', nil);
  end;
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Kinds:= '';
  Result.HasReindex:= False;
  Result.ReindexOk:= False;
  Result.Written:= 0;
  var B: Integer:= R.StdOut.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
  try
    if J is not TJSONObject then
      Exit;
    var Rb: TJSONValue:= TJSONObject(J).GetValue('reindex_before');
    Result.HasReindex:= Assigned(Rb);
    if Rb is TJSONObject then
      Result.ReindexOk:= (TJSONObject(Rb).GetValue<string>('status', '') = 'ok') and (TJSONObject(Rb).GetValue<Integer>('files', 0) >= 1);
    var Cs: TJSONValue:= TJSONObject(J).GetValue('cycles');
    if (Cs is TJSONArray) and (TJSONArray(Cs).Count > 0) and (TJSONArray(Cs).Items[0] is TJSONObject) then
    begin
      Result.Written:= TJSONObject(TJSONArray(Cs).Items[0]).GetValue<Integer>('written', 0);
      var Rf: TJSONValue:= TJSONObject(TJSONArray(Cs).Items[0]).GetValue('refusals');
      if Rf is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rf) do
          if E is TJSONObject then
            Result.Kinds:= Result.Kinds + ',' + TJSONObject(E).GetValue<string>('kind', '') + ',';
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4bs1CyclefixA1ReindexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1a1');
  try
    var M: TStale:= NewStale(Fx, 'main');
    var RM: TFixRun;
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAF: the reference IS the held gate slot (--apply builds the copy with dcc); dropping it releases the slot
      RM:= RunFix(Fx, M, ['--apply'], False);
    end;
    FRec.Add('main exit 0', RM.Code = 0, 'exit ' + IntToStr(RM.Code) + ' out: ' + RM.Out);
    FRec.Add('main no stale-file refusal', not RM.Kinds.Contains(',stale-file,'), RM.Out);
    FRec.Add('main reindex_before.status = ok, files >= 1', RM.ReindexOk, RM.Out);
    FRec.Add('main the plan was applied (a new unit exists in the copy)',
      (Length(TDirectory.GetFiles(M.Dir, 'DemoLogger.*.pas')) >= 1) or (Length(TDirectory.GetFiles(M.Dir, '*Untangle*.pas')) >= 1) or (RM.Written > 0), RM.Out);
    var C1: TStale:= NewStale(Fx, 'c1');
    var R1: TFixRun:= RunFix(Fx, C1, [], False);
    FRec.Add('control 1 dry run: exit 1, stale-file, no reindex_before', (R1.Code = 1) and R1.Kinds.Contains(',stale-file,') and not R1.HasReindex,
      'exit ' + IntToStr(R1.Code) + ' ' + R1.Out);
    var C2: TStale:= NewStale(Fx, 'c2');
    var R2: TFixRun:= RunFix(Fx, C2, ['--apply', '--no-reindex'], False);
    FRec.Add('control 2 --no-reindex: exit 1, stale-file', (R2.Code = 1) and R2.Kinds.Contains(',stale-file,'), 'exit ' + IntToStr(R2.Code) + ' ' + R2.Out);
    var C3: TStale:= NewStale(Fx, 'c3');
    var R3: TFixRun:= RunFix(Fx, C3, ['--apply'], True);
    FRec.Add('control 3 second pass: exit 1, stale-file "still stale after a re-index"',
      (R3.Code = 1) and R3.Kinds.Contains(',stale-file,') and TT4.Rx(R3.Out, 'still stale after a re-index'), 'exit ' + IntToStr(R3.Code) + ' ' + R3.Out);
    var C4: TStale:= NewStale(Fx, 'c4', False);
    var R4: TFixRun;
    begin
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAF: the reference IS the held gate slot (--apply builds the copy with dcc); dropping it releases the slot
      R4:= RunFix(Fx, C4, ['--apply'], False);
    end;
    FRec.Add('control 4 untouched copy: no reindex_before', not R4.HasReindex, 'exit ' + IntToStr(R4.Code) + ' ' + R4.Out);
    // v152 DDFIX5: the re-index scratch (reindex-before.log, rerun.out) is deleted when the run ends; matched on this run's work-folder name.
    var Leaf: string:= TPath.GetFileName(ExcludeTrailingPathDelimiter(Fx.Work));
    var Left: string:= '';
    for var D: string in TDirectory.GetDirectories(TPath.Combine(TDLTemp.Run.Root, 'tmp'), 'draglint_cyclefix_*') do  // the run's redirected TEMP (= the engine's and every child's)
    begin
      var F: string:= TPath.Combine(D, 'reindex-before.log');
      if TFile.Exists(F) and TFile.ReadAllText(F).ToLower.Contains(Leaf.ToLower) then
        begin
          Left:= Left + D + ', ';  // dl:ok concat-in-loop@1051 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
          TDirectory.Delete(D, True);
        end;
    end;
    FRec.Add('scratch: the A1 re-index scratch (reindex-before.log, rerun.out) is deleted when the run ends', Left = '', Left);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1CyclefixA1ReindexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1CyclefixA1ReindexTest.T1CyclefixA1ReindexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixA1ReindexCheck', ['main exit 0', 'main no stale-file refusal', 'main reindex_before.status = ok, files >= 1',
    'main the plan was applied (a new unit exists in the copy)', 'control 1 dry run: exit 1, stale-file, no reindex_before', 'control 2 --no-reindex: exit 1, stale-file',
    'control 3 second pass: exit 1, stale-file "still stale after a re-index"', 'control 4 untouched copy: no reindex_before',
    'scratch: the A1 re-index scratch (reindex-before.log, rerun.out) is deleted when the run ends']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixA1ReindexTest);

end.
