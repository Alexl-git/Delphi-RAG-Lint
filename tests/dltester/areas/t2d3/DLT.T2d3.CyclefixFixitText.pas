unit DLT.T2d3.CyclefixFixitText;

/// <summary>The `Fix it` block of `cycles --plan` and the `fix` object of `cycles --format json --causes` on a copy of
/// circular-demo: header, dry-run / apply commands, requires line, cuts lines, the follow-up of Part A, the
/// placeholder project, agreement with the `--fix --cycle` dry run, and the positive controls (nocut fixture, a missing
/// library).</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_fixit_text.ps1, 42 checks -> 42 tests. The library-backed runs (the runner's a,
/// b, c, d) open the platform library DB READ-ONLY IN PLACE (the runner works on a 3.4 GB copy); z1 compares size + mtime of
/// every C:\Projects\.drag-lint\library-*.sqlite before and after, so a write would fail it. Without the library DB the runner's
/// cycle 2 checks (a2, c2, d2) pass with its SKIP text and the other runs use `--library-db none`. Category t2d3. Every run
/// happens once in SetupFixture.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_cyclefix_fixit_text.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@003b -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3CyclefixFixitTextTest = class
  strict private
    FWork, FDemo, FProj, FDb, FNoCut, FNProj, FNDb: string;
    FIdxDemo, FIdxNoCut: string;
    FPlan, FPlan2, FNPlan, FNoLibPlan: string;
    FG, FGn, FGBad, FNj, FFx3, FFx2: TJSONValue;
    FHashBefore, FHashAfter: string;
    FHaveLib: Boolean;
    FStampBefore, FStampAfter: string;
    function LibStamp: string;
    procedure BlockPart(pN, pPart: Integer);
    procedure CheckAgreement(pN: Integer; pFx: TJSONValue);
    function CopyTree(const pFrom, pTo: string): string;
    function CycleText(const pPlan: string; pN: Integer): string;
    function FixBlock(const pCycle: string): string;
    function Gv(pRoot: TJSONValue; pI: Integer; const pPath: string): string;
    function TreeHash(const pDir, pDb: string): string;
  public
    /// <summary>Stages the copies and performs every run once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>demo: SANITY the copy indexed with 0 errors.</summary>
    [Test] procedure Sanity_DemoIndexed;
    /// <summary>nocut: SANITY the copy indexed with 0 errors.</summary>
    [Test] procedure Sanity_NoCutIndexed;
    /// <summary>a0: the plan has three cycles.</summary>
    [Test] procedure A0_ThreeCycles;
    /// <summary>a1: Header.</summary>
    [Test] procedure A1_Header;
    /// <summary>a1: DryRun.</summary>
    [Test] procedure A1_DryRun;
    /// <summary>a1: Apply.</summary>
    [Test] procedure A1_Apply;
    /// <summary>a1: Requires.</summary>
    [Test] procedure A1_Requires;
    /// <summary>a2: Header.</summary>
    [Test] procedure A2_Header;
    /// <summary>a2: DryRun.</summary>
    [Test] procedure A2_DryRun;
    /// <summary>a2: Apply.</summary>
    [Test] procedure A2_Apply;
    /// <summary>a2: Requires.</summary>
    [Test] procedure A2_Requires;
    /// <summary>a3: Header.</summary>
    [Test] procedure A3_Header;
    /// <summary>a3: DryRun.</summary>
    [Test] procedure A3_DryRun;
    /// <summary>a3: Apply.</summary>
    [Test] procedure A3_Apply;
    /// <summary>a3: Requires.</summary>
    [Test] procedure A3_Requires;
    /// <summary>a2: cuts line (member hand-over, chosen).</summary>
    [Test] procedure A2_CutsLine;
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
    /// <summary>c1: fix.available = true for cycle 1 and 3.</summary>
    [Test] procedure C1_Available;
    /// <summary>c2: fix.available = true for cycle 2.</summary>
    [Test] procedure C2_Available;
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
    /// <summary>d2: --fix --cycle 2 plans the edge the block marks chosen.</summary>
    [Test] procedure D2_Agreement;
    /// <summary>d3: --fix --cycle 3 plans the edge the block marks chosen.</summary>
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
    /// <summary>f1: the copies and their index DBs are byte-identical after every run.</summary>
    [Test] procedure F1_NothingWritten;
    /// <summary>z1: the real library DBs are unchanged (size + mtime).</summary>
    [Test] procedure Z1_LibraryUnchanged;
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

const
  /// <summary>Folder of the platform library DBs (the runner's Get-LibStamp scope).</summary>
  LIBRARY_DIR = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@cc77 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  /// <summary>The Win64 platform library DB the library-backed runs read.</summary>
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  SKIP_CYCLE2 = 'SKIP: cycle 2 needs the platform library (member hand-over)';

function TDLT2d3CyclefixFixitTextTest.LibStamp: string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(LIBRARY_DIR, 'library-*.sqlite');
  TArray.Sort<string>(Files);
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TFile.GetSize(F).ToString + '@' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F)) + ' ';
end;

function TDLT2d3CyclefixFixitTextTest.CopyTree(const pFrom, pTo: string): string;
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
  FStampBefore:= LibStamp;
  FHaveLib:= TFile.Exists(LIBRARY_DB);
  var Lib: string:= if FHaveLib then LIBRARY_DB else 'none';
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
  FPlan:= TDA.Run(['cycles', '--plan', '--project', FProj, '--db', FDb, '--library-db', Lib], FWork).Both;
  FPlan2:= TDA.Run(['cycles', '--plan', '--db', FDb, '--library-db', Lib], FWork).Both;
  FG:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FProj, '--db', FDb, '--library-db', Lib], FWork).Both);
  FGn:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--db', FDb, '--library-db', Lib], FWork).Both);
  FGBad:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FProj, '--db', FDb, '--library-db',
    TPath.Combine(FWork, 'no-such-library.sqlite')], FWork).Both);
  FFx3:= TDA.Json(TDA.Run(['cycles', '--fix', '--project', FProj, '--db', FDb, '--cycle', '3', '--no-compile', '--library-db', Lib,
    '--format', 'json'], FWork).Both);
  if FHaveLib then
    FFx2:= TDA.Json(TDA.Run(['cycles', '--fix', '--project', FProj, '--db', FDb, '--cycle', '2', '--no-compile', '--library-db', Lib,
      '--format', 'json'], FWork).Both);
  FNPlan:= TDA.Run(['cycles', '--plan', '--project', FNProj, '--db', FNDb, '--library-db', 'none'], FWork).Both;
  FNj:= TDA.JsonAny(TDA.Run(['cycles', '--format', 'json', '--causes', '--project', FNProj, '--db', FNDb, '--library-db', 'none'], FWork).Both);
  FNoLibPlan:= TDA.Run(['cycles', '--plan', '--project', FProj, '--db', FDb, '--library-db', 'none'], FWork).Both;
  FHashAfter:= TreeHash(FDemo, FDb) + '|' + TreeHash(FNoCut, FNDb);
  FStampAfter:= LibStamp;
end;

procedure TDLT2d3CyclefixFixitTextTest.TearDownFixture;
begin
  FG.Free;
  FGn.Free;
  FGBad.Free;
  FNj.Free;
  FFx3.Free;
  FFx2.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CyclefixFixitTextTest.BlockPart(pN, pPart: Integer);
begin
  if (pN = 2) and not FHaveLib then
    Assert.Pass(SKIP_CYCLE2);
  var B: string:= FixBlock(CycleText(FPlan, pN));
  var N: string:= pN.ToString;
  var Cmd: string:= 'drag-lint cycles --fix --project "' + TDA.Esc(FProj) + '" --db "' + TDA.Esc(FDb) + '" --cycle ' + N;
  case pPart of
    0: Assert.IsTrue(TDA.Rx(B, '^Fix it \(mechanical, compile-gated\):'), 'a' + N + ' header: ' + B);  // dl:ok case-magic-numbers@5533 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
    1: Assert.IsTrue(TDA.Rx(B, '(?m)^  dry run : ' + Cmd + '\s*$'), 'a' + N + ' dry-run command: ' + B);  // dl:ok case-magic-numbers@6020 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
    2: Assert.IsTrue(TDA.Rx(B, '(?m)^  apply   : ' + Cmd + ' --apply\s*$'), 'a' + N + ' apply command: ' + B);  // dl:ok case-magic-numbers@ef25 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  else
    Assert.IsTrue(TDA.Rx(B, '(?m)^  requires: the project builds with 0 errors before the fix \(the dry run checks this\)\s*$'),
      'a' + N + ' requires line: ' + B);
  end;
end;

procedure TDLT2d3CyclefixFixitTextTest.CheckAgreement(pN: Integer; pFx: TJSONValue);
begin
  if (pN = 2) and not FHaveLib then
    Assert.Pass(SKIP_CYCLE2);
  var Chosen: TJSONValue:= TDA.Find(FG, '[' + (pN - 1).ToString + '].fix.edges', 'chosen', 'true');
  Assert.IsNotNull(Chosen, 'no chosen edge in cycle ' + pN.ToString);
  Assert.AreEqual('mechanical', TDA.Str(pFx, 'cycles[0].verdict'), 'verdict');
  Assert.AreEqual(TDA.Str(Chosen, 'from') + '->' + TDA.Str(Chosen, 'to'), TDA.Str(pFx, 'cycles[0].edge'), 'planned edge');
  Assert.AreEqual(TDA.Str(Chosen, 'recipe'), TDA.Str(pFx, 'cycles[0].recipe'), 'planned recipe');
end;
procedure TDLT2d3CyclefixFixitTextTest.Sanity_DemoIndexed;
begin
  Assert.IsTrue(TDA.Rx(FIdxDemo, ', 0 errors') and not TDA.Rx(FIdxDemo, '[1-9]\d* errors'), 'demo: ' + FIdxDemo);
end;

procedure TDLT2d3CyclefixFixitTextTest.Sanity_NoCutIndexed;
begin
  Assert.IsTrue(TDA.Rx(FIdxNoCut, ', 0 errors') and not TDA.Rx(FIdxNoCut, '[1-9]\d* errors'), 'nocut: ' + FIdxNoCut);
end;
procedure TDLT2d3CyclefixFixitTextTest.A0_ThreeCycles;
begin
  Assert.IsTrue((CycleText(FPlan, 1) <> '') and (CycleText(FPlan, 2) <> '') and (CycleText(FPlan, 3) <> ''), Copy(FPlan, 1, 400));  // dl:ok large-magic-number@0a46, magic-literal@0a46 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_Header;
begin
  BlockPart(1, 0);
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_DryRun;
begin
  BlockPart(1, 1);
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_Apply;
begin
  BlockPart(1, 2);
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_Requires;
begin
  BlockPart(1, 3);  // dl:ok magic-literal@9365 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A2_Header;
begin
  BlockPart(2, 0);
end;

procedure TDLT2d3CyclefixFixitTextTest.A2_DryRun;
begin
  BlockPart(2, 1);
end;

procedure TDLT2d3CyclefixFixitTextTest.A2_Apply;
begin
  BlockPart(2, 2);
end;

procedure TDLT2d3CyclefixFixitTextTest.A2_Requires;
begin
  BlockPart(2, 3);  // dl:ok magic-literal@73c3 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_Header;
begin
  BlockPart(3, 0);  // dl:ok magic-literal@c4bf -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_DryRun;
begin
  BlockPart(3, 1);  // dl:ok magic-literal@2e55 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_Apply;
begin
  BlockPart(3, 2);  // dl:ok magic-literal@c45a -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A3_Requires;
begin
  BlockPart(3, 3);  // dl:ok magic-literal@d029 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
end;

procedure TDLT2d3CyclefixFixitTextTest.A1_CutsAndFollowup;
begin
  var B: string:= FixBlock(CycleText(FPlan, 1));
  Assert.IsTrue(TDA.Rx(B, '(?m)^  cuts    : the INTERFACE coupling') and TDA.Rx(B, 'demoaudit -> democonfig \(move globals\)'), B);
end;

procedure TDLT2d3CyclefixFixitTextTest.A2_CutsLine;
begin
  if not FHaveLib then
    Assert.Pass(SKIP_CYCLE2);
  var B: string:= FixBlock(CycleText(FPlan, 2));
  Assert.IsTrue(TDA.Rx(B, '(?m)^  cuts    : demouiconnect -> demogageport \(member hand-over through an extracted interface\) \(chosen\)\s*$'), B);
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

procedure TDLT2d3CyclefixFixitTextTest.C2_Available;
begin
  if not FHaveLib then
    Assert.Pass(SKIP_CYCLE2);
  Assert.AreEqual('true', Gv(FG, 1, 'fix.available'), 'cycle 2 fix.available');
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

procedure TDLT2d3CyclefixFixitTextTest.D2_Agreement;
begin
  CheckAgreement(2, FFx2);
end;

procedure TDLT2d3CyclefixFixitTextTest.D3_Agreement;
begin
  CheckAgreement(3, FFx3);  // dl:ok magic-literal@a6d7 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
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

procedure TDLT2d3CyclefixFixitTextTest.Z1_LibraryUnchanged;
begin
  Assert.AreEqual(FStampBefore, FStampAfter, 'a platform library DB changed during the run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CyclefixFixitTextTest);

end.
