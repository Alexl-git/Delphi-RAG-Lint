unit DLT.T4e8.PluginCyclefixSummary;

/// <summary>Twin of run_plugin_cyclefix_summary.ps1 (E18 Task 15b): the pure helpers behind the Structure tree's "Fix this cycle
/// (dry run)..." / "Apply cycle fix..." (CycleFixSummary, CycleFixCanApply, CycleFixConfirmText, CycleFixWrittenFiles,
/// CycleFixEditedFiles), fed the captured cycle-fix/1 documents of tests\fixtures\cyclefix; plus the source check that both
/// cycle-fix jobs use the ONE plugin time limit. The runner builds CycleFixHarness.dpr (dcc64 -CC -U plugin dir) and reads
/// its key=value output; the file counts of the SANITY / C3 / W / E checks come from the JSON fixtures.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text.
/// 32 checks and 3 of 2.13 (R1 to R3) -> 35 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_cyclefix_summary.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PluginCyclefixSummaryTest = class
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
    procedure TT4e8PluginCyclefixSummaryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  TAIL_LINES = 4;
  C_BUILD = 'CycleFixHarness.dpr builds (Win64)';
  C_DONE = 'harness ran to completion';
  CHK: array[0..32] of string = (
    'SANITY the dry run edits at least one file',
    'S1 applied', 'S2 refused dirty-baseline names the first dcc line', 'S3 dry run mechanical',
    'S4 a Part A recipe has no single edge: no " cut "', 'S5 stderr notes around the document are ignored', 'S6 rolled back',
    'S7 a refusal on the group', 'S8 no JSON -> unreadable', 'S9 another schema -> unreadable',
    'G1 mechanical dry run, baseline ok -> TRUE', 'G2 an apply document -> FALSE', 'G3 refused dirty-baseline -> FALSE (no dialog)',
    'C1 the question names the cycle units', 'C2 recipe and edge', 'C3 files edited = distinct edits[].file of the fixture',
    'C4 no new unit -> none', 'C5 baseline status and time', 'C6 says what a failed build does', 'C7 Part A: the new unit names',
    'C8 unreadable -> empty',
    'W1 applied: every written[] path', 'W2 ... in the engine order', 'W3 a dry run wrote nothing',
    'E1 the distinct edits[].file of the dry run', 'E2 unreadable -> none',
    'T0 SANITY the two cycle-fix job procedures are found', 'T1 both cycle-fix jobs set Job.TimeoutMs := CYCLE_FIX_TIMEOUT_MS',
    'T2 ... and no other TimeoutMs assignment there', 'T3 no private cycle-fix timeout constant or literal in StructureForm',
    'R1 the Diagnostics root offers the cycle fix without a finding, a finding of another rule does not',
    'R2 the popup and the click ask NodeOffersCycleFix, the root included', 'R3 a unit outside every circle: the note says so');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_DONE];
  for var C: string in CHK do
    Result:= Result + [C];
end;

function Kvv(pKv: TDictionary<string, string>; const pKey: string): string;
begin
  if not pKv.TryGetValue(pKey, Result) then
    Result:= '';
end;

function Has(const pItems: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if SameText(S, pItem) then
      Exit(True);
end;

/// <summary>The last cycle object of a cycle-fix/1 fixture file.</summary>
function LastCycle(const pJson: TJSONValue): TJSONObject;
begin
  var Cy: TJSONArray:= (pJson as TJSONObject).GetValue('cycles') as TJSONArray;
  Result:= Cy.Items[Cy.Count - 1] as TJSONObject;
end;

procedure RecordChecks(pRec: TC4Rec; const pOut, pFixDir, pStruct: string);
begin
  var Kv: TDictionary<string, string>:= TT4e8.KeyValues(pOut, False);
  var Dry: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(pFixDir, 'outcome-15b-dryrun.json')));
  var App: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(pFixDir, 'outcome-15b-applied.json')));
  try
    pRec.Add(C_DONE, C4Rx(pOut, '(?m)^DONE'), pOut);
    var Files: TStringList:= TStringList.Create;
    try
      Files.Sorted:= True;
      Files.Duplicates:= dupIgnore;
      var Edits: TJSONArray:= LastCycle(Dry).GetValue('edits') as TJSONArray;
      if Edits <> nil then
        for var E: TJSONValue in Edits do
          Files.Add(LowerCase((E as TJSONObject).GetValue<string>('file')));
      var DryFiles: Integer:= Files.Count;
      pRec.Add(CHK[0], DryFiles > 0);

      pRec.Add(CHK[1], Kvv(Kv, 'sum.applied') = 'applied: demoblueprint, democontrolplan, demoblueprint.viewmodel -- routine-inversion ' +
        'cut demoblueprint->demoblueprint.viewmodel; 3 file(s) written, 0 new; compile ok (4.4 s); verified', 'got: ' + Kvv(Kv, 'sum.applied'));
      pRec.Add(CHK[2], SameText(Kvv(Kv, 'sum.dirty'), 'refused: dirty-baseline -- DemoConfig.pas(1): error E1038: Unit identifier ' +
        '''DemoConfigX'' does not match file name [C:\w\demo\CircularDemo.dproj]'), 'got: ' + Kvv(Kv, 'sum.dirty'));
      pRec.Add(CHK[3], SameText(Kvv(Kv, 'sum.dry'), 'dry run: mechanical -- routine-inversion cut demoblueprint->demoblueprint.viewmodel; ' +
        'baseline ok (1.8 s); add --apply'), 'got: ' + Kvv(Kv, 'sum.dry'));
      pRec.Add(CHK[4], SameText(Kvv(Kv, 'sum.parta'), 'dry run: mechanical -- move-globals; baseline ok (2.1 s); add --apply'),
        'got: ' + Kvv(Kv, 'sum.parta'));
      pRec.Add(CHK[5], SameText(Kvv(Kv, 'sum.interleaved'), Kvv(Kv, 'sum.dry')), 'got: ' + Kvv(Kv, 'sum.interleaved'));
      pRec.Add(CHK[6], SameText(Kvv(Kv, 'sum.rolled'), 'rolled back: build error: E2003 Undeclared identifier'), 'got: ' + Kvv(Kv, 'sum.rolled'));
      pRec.Add(CHK[7], SameText(Kvv(Kv, 'sum.grouprefused'), 'refused: receiver-unknown -- Sender has no static class'),
        'got: ' + Kvv(Kv, 'sum.grouprefused'));
      pRec.Add(CHK[8], SameText(Kvv(Kv, 'sum.garbage'), 'cycle fix: unreadable output'), 'got: ' + Kvv(Kv, 'sum.garbage'));
      pRec.Add(CHK[9], SameText(Kvv(Kv, 'sum.otherschema'), 'cycle fix: unreadable output'), 'got: ' + Kvv(Kv, 'sum.otherschema'));

      pRec.Add(CHK[10], SameText(Kvv(Kv, 'can.dry'), 'TRUE'), 'got: ' + Kvv(Kv, 'can.dry'));
      pRec.Add(CHK[11], SameText(Kvv(Kv, 'can.applied'), 'FALSE'), 'got: ' + Kvv(Kv, 'can.applied'));
      pRec.Add(CHK[12], SameText(Kvv(Kv, 'can.dirty'), 'FALSE'), 'got: ' + Kvv(Kv, 'can.dirty'));

      var Ct: TArray<string>:= Kvv(Kv, 'confirm.dry').Split(['|']);
      var Ct0: string:= (if Length(Ct) > 0 then Ct[0] else '');
      pRec.Add(CHK[13], SameText(Ct0, 'Apply the cycle fix to demoblueprint, democontrolplan, demoblueprint.viewmodel?'), 'got: ' + Ct0);
      pRec.Add(CHK[14], Has(Ct, 'Recipe: routine-inversion, cutting demoblueprint->demoblueprint.viewmodel'), 'got: ' + Kvv(Kv, 'confirm.dry'));
      pRec.Add(CHK[15], Has(Ct, 'Files edited: ' + DryFiles.ToString), 'want ' + DryFiles.ToString + ' got: ' + Kvv(Kv, 'confirm.dry'));
      pRec.Add(CHK[16], Has(Ct, 'New units: none'), 'got: ' + Kvv(Kv, 'confirm.dry'));
      pRec.Add(CHK[17], Has(Ct, 'Baseline build: ok (1.8 s)'), 'got: ' + Kvv(Kv, 'confirm.dry'));
      pRec.Add(CHK[18], C4Rx(Kvv(Kv, 'confirm.dry'), 'rolled back when the build after the edit fails'), 'got: ' + Kvv(Kv, 'confirm.dry'));
      pRec.Add(CHK[19], Has(Kvv(Kv, 'confirm.parta').Split(['|']), 'New units: DemoSession.Untangle, DemoLogger.Untangle, DemoAudit.Untangle'),
        'got: ' + Kvv(Kv, 'confirm.parta'));
      pRec.Add(CHK[20], Kvv(Kv, 'confirm.garbage') = '[]', 'got: ' + Kvv(Kv, 'confirm.garbage'));

      var Written: TJSONArray:= LastCycle(App).GetValue('written') as TJSONArray;
      pRec.Add(CHK[21], Kvv(Kv, 'written.count') = Written.Count.ToString, 'got: ' + Kvv(Kv, 'written.count'));
      pRec.Add(CHK[22], SameText(Kvv(Kv, 'written.first'), Written.Items[0].Value), 'got: ' + Kvv(Kv, 'written.first'));
      pRec.Add(CHK[23], Kvv(Kv, 'written.dry') = '0', 'got: ' + Kvv(Kv, 'written.dry'));
      pRec.Add(CHK[24], Kvv(Kv, 'edited.dry') = DryFiles.ToString, 'want ' + DryFiles.ToString + ' got: ' + Kvv(Kv, 'edited.dry'));
      pRec.Add(CHK[25], Kvv(Kv, 'edited.garbage') = '0', 'got: ' + Kvv(Kv, 'edited.garbage'));
    finally
      Files.Free;
    end;
    var A: Integer:= pStruct.IndexOf('procedure EnqueueCycleFixApply');
    var B: Integer:= pStruct.IndexOf('function TDragLintStructureForm.NodeIsCycleFinding');
    var Region: string:= (if (A >= 0) and (B > A) then pStruct.Substring(A, B - A) else '');
    pRec.Add(CHK[26], Region <> '');
    pRec.Add(CHK[27], TRegEx.Matches(Region, 'Job\.TimeoutMs\s*:=\s*CYCLE_FIX_TIMEOUT_MS\s*;', [roIgnoreCase]).Count = 2);
    pRec.Add(CHK[28], TRegEx.Matches(Region, 'TimeoutMs\s*:=', [roIgnoreCase]).Count = 2);
    pRec.Add(CHK[29], not C4Rx(pStruct, 'CCycleFixTimeoutMs') and not C4Rx(Region, '\b\d{4,}\b'));
    { 2.13: circular-uses is off by default, so no finding may be there to click on }
    pRec.Add(CHK[30], SameText(Kvv(Kv, 'offers.root'), 'TRUE') and SameText(Kvv(Kv, 'offers.finding'), 'TRUE') and SameText(Kvv(Kv, 'offers.other'), 'FALSE'),
      'got: ' + Kvv(Kv, 'offers.root') + ' ' + Kvv(Kv, 'offers.finding') + ' ' + Kvv(Kv, 'offers.other'));
    pRec.Add(CHK[31], pStruct.Contains('OffersFix: Boolean:= NodeOffersCycleFix(Node);') and pStruct.Contains('FItemCycleApply.Enabled:= OffersFix;') and
      pStruct.Contains('OnRoot: Boolean:= NodeIsDiagnosticsRoot(ANode)') and pStruct.Contains('if not NodeOffersCycleFix(FTree.Selected) then Exit;'));
    pRec.Add(CHK[32], Kvv(Kv, 'sum.nogroup') = 'this unit is in no circle of units', 'got: ' + Kvv(Kv, 'sum.nogroup'));
  finally
    App.Free;
    Dry.Free;
    Kv.Free;
  end;
end;

procedure TDLT4e8PluginCyclefixSummaryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8cfsum');
  try
    try
      var B, R: TDLProcResult;
      var Plugin: string:= TDLPaths.Repo('src\delphi-plugin');
      var FixDir: string:= TDLPaths.Repo('tests\fixtures\cyclefix');
      var Ok: Boolean:= TT4e8.BuildRun(Fx, TDLPaths.Repo('tests\autotest\fixtures\cyclefix-summary'), 'CycleFixHarness.dpr',
        '-CC -U"' + Plugin + '"', False, [FixDir], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then  // dl:ok negated-condition-with-else@aa3a -- REVIEWED 2026-12-08 DTEST4E-LINT: test branch order mirrors the runner
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness did not build')
      else
        RecordChecks(FRec, R.Both, FixDir, TFile.ReadAllText(TPath.Combine(Plugin, 'DragLint.Plugin.StructureForm.pas')));
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8PluginCyclefixSummaryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PluginCyclefixSummaryTest.TT4e8PluginCyclefixSummaryCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PluginCyclefixSummaryCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PluginCyclefixSummaryTest);

end.
