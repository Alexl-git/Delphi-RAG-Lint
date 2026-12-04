unit DLT.T2d3.CyclefixFixitText;

/// <summary>The `Fix it` block of `cycles --plan` and the `fix` object of `cycles --format json --causes` on a copy of
/// circular-demo: header, dry-run / apply commands, requires line, cuts lines, the follow-up of Part A, the
/// placeholder project, agreement with the `--fix --cycle` dry run, and the positive controls (nocut fixture, a missing
/// library).</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_fixit_text.ps1, run with `--library-db none`. NOT twinned: the checks
/// that need the platform library DB (cycle 2 member hand-over: a2 and the cycle-2 halves of a, c2, d2; with the
/// library off, cycle 2 is `not available`, which e5 asserts) and z1 (real library DBs untouched; never opened here).
/// Category t2d3. Every run happens once in SetupFixture.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_cyclefix_fixit_text.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@003b, high-response@003b -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3CyclefixFixitTextTest = class
  strict private
    FWork, FDemo, FProj, FDb, FNoCut, FNProj, FNDb: string;
    FIdxDemo, FIdxNoCut: string;
    FPlan, FPlan2, FNPlan, FNoLibPlan: string;
    FG, FGn, FGBad, FNj, FFx3: TJSONValue;
    FHashBefore, FHashAfter: string;
    function CopyTree(const pFrom, pTo: string): string;
    function CycleText(const pPlan: string; pN: Integer): string;
    function FixBlock(const pCycle: string): string;
    function Gv(pRoot: TJSONValue; pI: Integer; const pPath: string): string;
    function TreeHash(const pDir, pDb: string): string;
    procedure CheckBlock(const pBlock: string; pN: Integer);
  public
    /// <summary>Stages the copies and performs every run once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: both copies indexed with 0 errors.</summary>
    [Test] procedure Sanity_Indexed;
    /// <summary>a0: the plan has three cycles.</summary>
    [Test] procedure A0_ThreeCycles;
    /// <summary>a1: cycle 1 block header, commands and requires line.</summary>
    [Test] procedure A1_Block;
    /// <summary>a3: cycle 3 block header, commands and requires line.</summary>
    [Test] procedure A3_Block;
    /// <summary>a1: Part A cuts line and the Part B follow-up.</summary>
    [Test] procedure A1_CutsAndFollowup;
    /// <summary>a3: cycle 3 cuts line names the routine-call inversion.</summary>
    [Test] procedure A3_CutsLine;
    /// <summary>a5: exactly one Fix it block per cycle.</summary>
    [Test] procedure A5_OneBlockPerCycle;
    /// <summary>a4: the block is the last thing in its cycle.</summary>
    [Test] procedure A4_BlockIsLast;
    /// <summary>b1: without --project the dry run carries the placeholder.</summary>
    [Test] procedure B1_PlaceholderDryRun;
    /// <summary>b2: without --project the apply carries the placeholder.</summary>
    [Test] procedure B2_PlaceholderApply;
    /// <summary>c0: three groups, each with a fix object.</summary>
    [Test] procedure C0_ThreeGroupsWithFix;
    /// <summary>c1: fix.available is true for cycles 1 and 3.</summary>
    [Test] procedure C1_Available;
    /// <summary>c3: dry_run and apply are the two commands.</summary>
    [Test] procedure C3_Commands;
    /// <summary>c4: cycle 3 edges[0] is the chosen routine-inversion edge.</summary>
    [Test] procedure C4_ChosenEdge;
    /// <summary>c5: cycle 1 has part a, no edges and the move-globals follow-up.</summary>
    [Test] procedure C5_PartAFollowup;
    /// <summary>c6: reason is empty when available.</summary>
    [Test] procedure C6_ReasonEmpty;
    /// <summary>c7: without --project the JSON commands carry the placeholder.</summary>
    [Test] procedure C7_JsonPlaceholder;
    /// <summary>c8: a missing library leaves the JSON parseable with three groups.</summary>
    [Test] procedure C8_MissingLibraryParses;
    /// <summary>c8: every fix is unavailable with the library reason.</summary>
    [Test] procedure C8_MissingLibraryReason;
    /// <summary>c8: commands, units and edges are unchanged.</summary>
    [Test] procedure C8_GroupsUnchanged;
    /// <summary>d3: `--fix --cycle 3` plans the edge the block marks chosen.</summary>
    [Test] procedure D3_Agreement;
    /// <summary>e1: nocut text says not available -- construction.</summary>
    [Test] procedure E1_NoCutText;
    /// <summary>e2: nocut text has no dry-run line.</summary>
    [Test] procedure E2_NoCutNoDryRun;
    /// <summary>e3: nocut JSON fix.available false, reason starts with construction.</summary>
    [Test] procedure E3_NoCutJson;
    /// <summary>e4: nocut JSON still carries both commands.</summary>
    [Test] procedure E4_NoCutCommands;
    /// <summary>e5: without the library cycle 2 is not available, cycles 1 and 3 still offer the fix.</summary>
    [Test] procedure E5_NoLibraryCycle2;
    /// <summary>f1: the copies and their DBs are byte-identical after every run.</summary>
    [Test] procedure F1_NothingWritten;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

function TDLT2d3CyclefixFixitTextTest.CopyTree(const pFrom, pTo: string): string;  // dl:ok duplicate-code@641f -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= pTo;
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
  end;
end;

function TDLT2d3CyclefixFixitTextTest.CycleText(const pPlan: string; pN: Integer): string;
begin
  Result:= TRegEx.Match(pPlan, '(?ms)^## Cycle ' + pN.ToString + ':.*?(?=^## Cycle \d+:|\z)').Value;
end;

function TDLT2d3CyclefixFixitTextTest.FixBlock(const pCycle: string): string;
begin
  Result:= TRegEx.Match(pCycle, '(?ms)^Fix it( \(mechanical.*?|: not available.*?)(?=\r?\n\r?\n|\z)').Value;
end;

function TDLT2d3CyclefixFixitTextTest.Gv(pRoot: TJSONValue; pI: Integer; const pPath: string): string;
begin
  Result:= TDA.Str(pRoot, '[' + pI.ToString + '].' + pPath);
end;

function TDLT2d3CyclefixFixitTextTest.TreeHash(const pDir, pDb: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) + [pDb];
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TDA.Hash(F) + ';';
end;

procedure TDLT2d3CyclefixFixitTextTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d3-fixit');
  FDemo:= CopyTree(TDLPaths.Repo('circular-demo'), TPath.Combine(FWork, 'demo'));
  FProj:= TPath.Combine(FDemo, 'CircularDemo.dproj');
  FDb:= TPath.Combine(FWork, 'demo.sqlite');
  FIdxDemo:= TDA.Run(['index', '--project', FProj, '--db', FDb], FWork).Both;
  FNoCut:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\nocut'), TPath.Combine(FWork, 'nocut'));
  FNProj:= TPath.Combine(FNoCut, 'NoCut.dproj');
  FNDb:= TPath.Combine(FWork, 'nocut.sqlite');
  FIdxNoCut:= TDA.Run(['index', '--project', FNProj, '--db', FNDb], FWork).Both;
  FHashBefore:= TreeHash(FDemo, FDb) + '|' + TreeHash(FNoCut, FNDb);
  FPlan:= TDA.Run(['cycles', '--plan', '--project', FProj, '--db', FDb, '--library-db', 'none'], FWork).Both;
  FPlan2:= TDA.Run(['cycles', '--plan', '--db', FDb, '--library-db', 'none'], FWork).Both;
  FG:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FProj, '--db', FDb, '--library-db', 'none'], FWork).Both);
  FGn:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--db', FDb, '--library-db', 'none'], FWork).Both);
  FGBad:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FProj, '--db', FDb, '--library-db',
    TPath.Combine(FWork, 'no-such-library.sqlite')], FWork).Both);
  FFx3:= TDA.Json(TDA.Run(['cycles', '--fix', '--project', FProj, '--db', FDb, '--cycle', '3', '--no-compile', '--library-db', 'none',
    '--format', 'json'], FWork).Both);
  FNPlan:= TDA.Run(['cycles', '--plan', '--project', FNProj, '--db', FNDb, '--library-db', 'none'], FWork).Both;
  FNj:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FNProj, '--db', FNDb, '--library-db', 'none'], FWork).Both);
  FNoLibPlan:= FPlan;
  FHashAfter:= TreeHash(FDemo, FDb) + '|' + TreeHash(FNoCut, FNDb);
end;

procedure TDLT2d3CyclefixFixitTextTest.TearDownFixture;
begin
  FG.Free;
  FGn.Free;
  FGBad.Free;
  FNj.Free;
  FFx3.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CyclefixFixitTextTest.CheckBlock(const pBlock: string; pN: Integer);
begin
  var N: string:= pN.ToString;
  var Cmd: string:= 'drag-lint cycles --fix --project "' + TDA.Esc(FProj) + '" --db "' + TDA.Esc(FDb) + '" --cycle ' + N;
  Assert.IsTrue(TDA.Rx(pBlock, '^Fix it \(mechanical, compile-gated\):'), 'a' + N + ' header: ' + pBlock);
  Assert.IsTrue(TDA.Rx(pBlock, '(?m)^  dry run : ' + Cmd + '\s*$'), 'a' + N + ' dry-run command: ' + pBlock);
  Assert.IsTrue(TDA.Rx(pBlock, '(?m)^  apply   : ' + Cmd + ' --apply\s*$'), 'a' + N + ' apply command: ' + pBlock);
  Assert.IsTrue(TDA.Rx(pBlock, '(?m)^  requires: the project builds with 0 errors before the fix \(the dry run checks this\)\s*$'),
    'a' + N + ' requires line: ' + pBlock);
end;

procedure TDLT2d3CyclefixFixitTextTest.Sanity_Indexed;
begin
  Assert.IsTrue(TDA.Rx(FIdxDemo, ', 0 errors') and not TDA.Rx(FIdxDemo, '[1-9]\d* errors'), 'demo: ' + FIdxDemo);
  Assert.IsTrue(TDA.Rx(FIdxNoCut, ', 0 errors') and not TDA.Rx(FIdxNoCut, '[1-9]\d* errors'), 'nocut: ' + FIdxNoCut);
end;

procedure TDLT2d3CyclefixFixitTextTest.A0_ThreeCycles;
begin
  Assert.IsTrue((CycleText(FPlan, 1) <> '') and (CycleText(FPlan, 2) <> '') and (CycleText(FPlan, 3) <> ''), Copy(FPlan, 1, 400));  // dl:ok large-magic-number@0a46, magic-literal@0a46 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_Block;
begin
  CheckBlock(FixBlock(CycleText(FPlan, 1)), 1);
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_Block;
begin
  CheckBlock(FixBlock(CycleText(FPlan, 3)), 3);  // dl:ok magic-literal@dbff -- REVIEWED 2026-12-04 DLINT: ordinal of the planted cycle / fixture entry this test inspects
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_CutsAndFollowup;
begin
  var B: string:= FixBlock(CycleText(FPlan, 1));
  Assert.IsTrue(TDA.Rx(B, '(?m)^  cuts    : the INTERFACE coupling') and TDA.Rx(B, 'demoaudit -> democonfig \(move globals\)'), B);
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_CutsLine;
begin
  var B: string:= FixBlock(CycleText(FPlan, 3));  // dl:ok magic-literal@a7e8 -- REVIEWED 2026-12-04 DLINT: ordinal of the planted cycle / fixture entry this test inspects
  Assert.IsTrue(TDA.Rx(B, '(?m)^  cuts    : demoblueprint -> demoblueprint\.viewmodel \(routine-call inversion\) \(chosen\)\s*$'), B);
end;

procedure TDLT2d3CyclefixFixitTextTest.A5_OneBlockPerCycle;
begin
  var Counts: string:= '';
  for var I: Integer:= 1 to 3 do  // dl:ok magic-literal@e71a -- REVIEWED 2026-12-04 DLINT: loop bound = the number of cycles the fixture plants
    Counts:= Counts + TDA.RxCount(CycleText(FPlan, I), '(?m)^Fix it').ToString + '/';
  Assert.AreEqual('1/1/1/', Counts, 'Fix it blocks per cycle');
end;

procedure TDLT2d3CyclefixFixitTextTest.A4_BlockIsLast;
begin
  var C2: string:= CycleText(FPlan, 2);
  var B2: string:= FixBlock(C2);
  Assert.IsTrue((B2 <> '') and C2.TrimRight.EndsWith(B2.TrimRight), Copy(C2, Length(C2) - 300, 300));  // dl:ok large-magic-number@ad49, magic-literal@ad49 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixFixitTextTest.B1_PlaceholderDryRun;
begin
  Assert.IsTrue(TDA.Rx(FPlan2, '(?m)^  dry run : drag-lint cycles --fix --project <your\.dproj> --db "[^"]+" --cycle 1\s*$'), FPlan2);
end;

procedure TDLT2d3CyclefixFixitTextTest.B2_PlaceholderApply;
begin
  Assert.IsTrue(TDA.Rx(FPlan2, '--project <your\.dproj> --db "[^"]+" --cycle 3 --apply'), FPlan2);
end;

procedure TDLT2d3CyclefixFixitTextTest.C0_ThreeGroupsWithFix;
begin
  Assert.AreEqual(3, TDA.Count(FG, ''), 'groups');
  for var I: Integer:= 0 to 2 do
    Assert.IsNotNull(TDA.Node(FG, '[' + I.ToString + '].fix'), 'group ' + I.ToString + ' has no fix object');
end;

procedure TDLT2d3CyclefixFixitTextTest.C1_Available;
begin
  Assert.IsTrue((Gv(FG, 0, 'fix.available') = 'true') and (Gv(FG, 2, 'fix.available') = 'true'),
    'cycle1=' + Gv(FG, 0, 'fix.available') + ' cycle3=' + Gv(FG, 2, 'fix.available'));
end;

procedure TDLT2d3CyclefixFixitTextTest.C3_Commands;
begin
  var Dry: string:= 'drag-lint cycles --fix --project "' + FProj + '" --db "' + FDb + '" --cycle 3';
  Assert.AreEqual(Dry, Gv(FG, 2, 'fix.dry_run'), 'dry_run');
  Assert.AreEqual(Dry + ' --apply', Gv(FG, 2, 'fix.apply'), 'apply');
end;

procedure TDLT2d3CyclefixFixitTextTest.C4_ChosenEdge;
begin
  Assert.AreEqual('demoblueprint|demoblueprint.viewmodel|routine-inversion|true',
    Gv(FG, 2, 'fix.edges[0].from') + '|' + Gv(FG, 2, 'fix.edges[0].to') + '|' + Gv(FG, 2, 'fix.edges[0].recipe') + '|' +
    Gv(FG, 2, 'fix.edges[0].chosen'), 'cycle 3 edges[0]');
end;

procedure TDLT2d3CyclefixFixitTextTest.C5_PartAFollowup;
begin
  Assert.AreEqual('a|0|demoaudit|democonfig|move-globals',
    Gv(FG, 0, 'fix.part') + '|' + TDA.Count(FG, '[0].fix.edges').ToString + '|' + Gv(FG, 0, 'fix.followup.from') + '|' +
    Gv(FG, 0, 'fix.followup.to') + '|' + Gv(FG, 0, 'fix.followup.recipe'), 'cycle 1 fix');
end;

procedure TDLT2d3CyclefixFixitTextTest.C6_ReasonEmpty;
begin
  Assert.AreEqual('', Gv(FG, 2, 'fix.reason'), 'reason of an available fix');
end;

procedure TDLT2d3CyclefixFixitTextTest.C7_JsonPlaceholder;
begin
  Assert.IsTrue(Gv(FGn, 2, 'fix.dry_run').Contains('--project <your.dproj> --db '), Gv(FGn, 2, 'fix.dry_run'));
end;

procedure TDLT2d3CyclefixFixitTextTest.C8_MissingLibraryParses;
begin
  Assert.AreEqual(3, TDA.Count(FGBad, ''), 'groups with a missing library');
end;

procedure TDLT2d3CyclefixFixitTextTest.C8_MissingLibraryReason;
begin
  var Bad: Integer:= 0;
  for var I: Integer:= 0 to 2 do
  begin
    var R: string:= Gv(FGBad, I, 'fix.reason');
    if (Gv(FGBad, I, 'fix.available') <> 'false') or not R.StartsWith('library unavailable: library database not found: ') or
       not R.EndsWith('no-such-library.sqlite') then
      Inc(Bad);
  end;
  Assert.AreEqual(0, Bad, 'groups whose fix is not unavailable-with-library-reason; reason[0]=' + Gv(FGBad, 0, 'fix.reason'));
end;

procedure TDLT2d3CyclefixFixitTextTest.C8_GroupsUnchanged;
begin
  var UnitsBad, UnitsOk: string;
  for var I: Integer:= 0 to 2 do
  begin
    UnitsBad:= UnitsBad + TDA.Join(TDA.Pluck(FGBad, '[' + I.ToString + '].units', ''), ',') + ';';
    UnitsOk:= UnitsOk + TDA.Join(TDA.Pluck(FG, '[' + I.ToString + '].units', ''), ',') + ';';
  end;
  Assert.IsTrue(Gv(FGBad, 1, 'fix.dry_run').EndsWith('--cycle 2'), 'cycle 2 dry_run: ' + Gv(FGBad, 1, 'fix.dry_run'));
  Assert.AreEqual(UnitsOk, UnitsBad, 'units per group');
  Assert.IsTrue(TDA.Count(FGBad, '[2].edges') = TDA.Count(FG, '[2].edges'), 'edges of group 3');
  Assert.IsTrue(TDA.Count(FGBad, '[2].edges') > 0, 'group 3 edges are empty');
end;

procedure TDLT2d3CyclefixFixitTextTest.D3_Agreement;
begin
  var Chosen: TJSONValue:= TDA.Find(FG, '[2].fix.edges', 'chosen', 'true');
  Assert.IsNotNull(Chosen, 'no chosen edge in cycle 3');
  Assert.AreEqual('mechanical', TDA.Str(FFx3, 'cycles[0].verdict'), 'verdict');
  Assert.AreEqual(TDA.Str(Chosen, 'from') + '->' + TDA.Str(Chosen, 'to'), TDA.Str(FFx3, 'cycles[0].edge'), 'planned edge');
  Assert.AreEqual(TDA.Str(Chosen, 'recipe'), TDA.Str(FFx3, 'cycles[0].recipe'), 'planned recipe');
end;

procedure TDLT2d3CyclefixFixitTextTest.E1_NoCutText;
begin
  Assert.IsTrue(TDA.Rx(FNPlan, '(?m)^Fix it: not available -- construction'), FNPlan);
end;

procedure TDLT2d3CyclefixFixitTextTest.E2_NoCutNoDryRun;
begin
  Assert.IsFalse(TDA.Rx(FNPlan, 'dry run :'), FNPlan);
end;

procedure TDLT2d3CyclefixFixitTextTest.E3_NoCutJson;
begin
  Assert.IsTrue((Gv(FNj, 0, 'fix.available') = 'false') and Gv(FNj, 0, 'fix.reason').StartsWith('construction'),
    'available=' + Gv(FNj, 0, 'fix.available') + ' reason=' + Gv(FNj, 0, 'fix.reason'));
end;

procedure TDLT2d3CyclefixFixitTextTest.E4_NoCutCommands;
begin
  Assert.IsTrue(Gv(FNj, 0, 'fix.dry_run').EndsWith('--cycle 1') and Gv(FNj, 0, 'fix.apply').EndsWith('--cycle 1 --apply'),
    Gv(FNj, 0, 'fix.dry_run') + ' | ' + Gv(FNj, 0, 'fix.apply'));
end;

procedure TDLT2d3CyclefixFixitTextTest.E5_NoLibraryCycle2;
begin
  Assert.IsTrue(TDA.RxCs(FixBlock(CycleText(FNoLibPlan, 2)), '^Fix it: not available -- '), 'cycle 2: ' + FixBlock(CycleText(FNoLibPlan, 2)));
  Assert.IsTrue(TDA.RxCs(FixBlock(CycleText(FNoLibPlan, 1)), '^Fix it \(mechanical'), 'cycle 1: ' + FixBlock(CycleText(FNoLibPlan, 1)));
  Assert.IsTrue(TDA.RxCs(FixBlock(CycleText(FNoLibPlan, 3)), '^Fix it \(mechanical'), 'cycle 3: ' + FixBlock(CycleText(FNoLibPlan, 3)));  // dl:ok magic-literal@dd3b -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixFixitTextTest.F1_NothingWritten;
begin
  Assert.AreEqual(FHashBefore, FHashAfter, 'a file of a copy or its index DB changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CyclefixFixitTextTest);

end.
