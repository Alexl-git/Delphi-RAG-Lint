unit DLT.T2d3.CyclefixDryrun;

/// <summary>`cycles --fix` dry run on a copy of circular-demo: the gate, the verdicts and the cycle-fix/1 JSON
/// document, flag errors, a stale file, an ownRoots refusal, a directive refusal, and the guarantee that the dry run
/// writes nothing.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_dryrun.ps1 (default engine, `--library-db none` except check (b)).
/// 41 checks -> 41 tests. Check (b) (`--unit demogageport` -> member-interface) opens the platform library DB READ-ONLY IN
/// PLACE (the runner works on a 3.4 GB copy); z1 compares size + mtime of every C:\Projects\.drag-lint\library-*.sqlite before
/// and after, so a write would fail it. Without the library DB the (b) tests pass with the runner's SKIP text. Category t2d3.
/// All runs happen once in SetupFixture; each test asserts one recorded outcome.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>One `cycles --fix` run: exit code, merged output and the parsed JSON (nil when none).</summary>
  TFixRun = record
    Exit: Integer;
    Out: string;
    Json: TJSONValue;
  end;

  /// <summary>run_cyclefix_dryrun.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@0359 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2d3')]
  TDLT2d3CyclefixDryrunTest = class
  strict private
    FWork: string;
    FDemo, FDb, FHashBefore, FHashAfter: string;
    FIdxOut: string;
    FA, FE1, FE2, FE3, FE4, FG1, FG2, FG3, FG4, FGPart: TFixRun;
    FCCode: Integer;
    FCOut: string;
    FH1, FH2, FI, FD, FJ1, FJ2: TFixRun;
    FIdxIfdef, FIdxStale, FIdxOwn: string;
    FB: TFixRun;
    FHaveLib: Boolean;
    FStampBefore, FStampAfter: string;
    function CopyTree(const pFrom, pTo: string): string;
    function IndexCopy(const pDir, pTag: string; out pOut: string): string;
    function RunFix(const pDir, pDb: string; const pExtra: array of string; pJson: Boolean = True;
      const pDproj: string = 'CircularDemo.dproj'): TFixRun;
    function LibStamp: string;
    function TreeHash(const pDir, pDb: string): string;
    function Cyc0(const pRun: TFixRun): TJSONValue;
    procedure Release(var pRun: TFixRun);
  public
    /// <summary>Stages the copies and performs every run once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: the demo copy indexed all 10 units with 0 errors.</summary>
    [Test] procedure Sanity_DemoIndexed;
    /// <summary>b: exit 0.</summary>
    [Test] procedure B_Exit0;
    /// <summary>b: recipe = member-interface.</summary>
    [Test] procedure B_Recipe;
    /// <summary>b: edge = demouiconnect->demogageport.</summary>
    [Test] procedure B_Edge;
    /// <summary>outroots: SANITY the 10 units indexed with 0 errors.</summary>
    [Test] procedure Outroots_Sanity;
    /// <summary>stale: SANITY the 10 units indexed with 0 errors.</summary>
    [Test] procedure Stale_Sanity;
    /// <summary>z1: the real library DBs are unchanged (size + mtime).</summary>
    [Test] procedure Z1_LibraryUnchanged;
    /// <summary>a: exit 0.</summary>
    [Test] procedure A_Exit0;
    /// <summary>a: schema cycle-fix/1, mode dry-run.</summary>
    [Test] procedure A_SchemaAndMode;
    /// <summary>a: cycles[0].verdict = mechanical.</summary>
    [Test] procedure A_VerdictMechanical;
    /// <summary>a: cycles[0].part = a.</summary>
    [Test] procedure A_PartA;
    /// <summary>a: 3 new_units.</summary>
    [Test] procedure A_ThreeNewUnits;
    /// <summary>a: 18 edits.</summary>
    [Test] procedure A_EighteenEdits;
    /// <summary>a: every documented field is present.</summary>
    [Test] procedure A_AllFieldsPresent;
    /// <summary>a: refusals/repairs/written/backups are empty arrays.</summary>
    [Test] procedure A_EmptyArrays;
    /// <summary>a: ok = true, exit_code = 0.</summary>
    [Test] procedure A_OkAndExitCode;
    /// <summary>c: --fix without --project exits 2.</summary>
    [Test] procedure C_NoProjectExit2;
    /// <summary>c: the message names --project.</summary>
    [Test] procedure C_NamesProject;
    /// <summary>e: --format text prints the dry-run verdict line.</summary>
    [Test] procedure E_TextVerdict;
    /// <summary>e: without --cycle the unplanned groups are named with a hint.</summary>
    [Test] procedure E_NotPlannedLine;
    /// <summary>e: --cycle 2 prints no Not planned line.</summary>
    [Test] procedure E_Cycle2NoNotPlanned;
    /// <summary>e: a refused group exits 1.</summary>
    [Test] procedure E_RefusedExit1;
    /// <summary>e: a refused group prints Verdict: refused and a refusal line.</summary>
    [Test] procedure E_RefusedLines;
    /// <summary>e: --part b on an interface-coupled group is an error.</summary>
    [Test] procedure E_PartBError;
    /// <summary>e: --apply --no-compile is refused.</summary>
    [Test] procedure E_ApplyNoCompileRefused;
    /// <summary>f: the copy and its index DB are byte-identical after every run.</summary>
    [Test] procedure F_NothingWritten;
    /// <summary>g: --cycle 0 exits 2 with a usage message.</summary>
    [Test] procedure G_CycleZero;
    /// <summary>g: --cycle -3 exits 2.</summary>
    [Test] procedure G_CycleNegative;
    /// <summary>g: --cycle abc exits 2.</summary>
    [Test] procedure G_CycleJunk;
    /// <summary>g: the json error object has error, ok=false, exit_code=2.</summary>
    [Test] procedure G_JsonErrorObject;
    /// <summary>g: --part b on the default scan picks only part-b groups.</summary>
    [Test] procedure G_PartBDefaultScan;
    /// <summary>h: control, without an ownRoots file the plan is mechanical.</summary>
    [Test] procedure H_ControlMechanical;
    /// <summary>h: with ownRoots the group is refused with outside-roots.</summary>
    [Test] procedure H_OutsideRoots;
    /// <summary>i: SANITY ifdefclause indexed with 0 errors.</summary>
    [Test] procedure I_Sanity;
    /// <summary>i: a directive refusal names CfAlpha.pas.</summary>
    [Test] procedure I_DirectiveRefusal;
    /// <summary>i: each refusal is reported once.</summary>
    [Test] procedure I_RefusalsDistinct;
    /// <summary>d: a touched file gives exit 1.</summary>
    [Test] procedure D_Exit1;
    /// <summary>d: refusals[0].kind = stale-file.</summary>
    [Test] procedure D_StaleKind;
    /// <summary>d: the stale refusal names DemoLogger.pas.</summary>
    [Test] procedure D_StaleNamesFile;
    /// <summary>j: a library that does not open gives a cycle-fix/1 error document.</summary>
    [Test] procedure J_JsonErrorDocument;
    /// <summary>j: control, --format text keeps the plain ERROR: line.</summary>
    [Test] procedure J_TextKeepsError;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  /// <summary>Folder of the platform library DBs (the runner's Get-LibStamp scope).</summary>
  LIBRARY_DIR = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@cc77 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  /// <summary>The Win64 platform library DB check (b) reads.</summary>
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  /// <summary>Units of every demo copy the sanity checks count.</summary>
  DEMO_UNITS = 10;
  /// <summary>Pause that moves a fixture file's mtime past the 1-second timestamp granularity.</summary>
  MTIME_TICK_MS = 1100;

function TDLT2d3CyclefixDryrunTest.CopyTree(const pFrom, pTo: string): string;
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

function TDLT2d3CyclefixDryrunTest.IndexCopy(const pDir, pTag: string; out pOut: string): string;
begin
  Result:= TPath.Combine(FWork, pTag + '.sqlite');
  pOut:= TDA.Run(['index', '--project', TPath.Combine(pDir, 'CircularDemo.dproj'), '--db', Result], FWork).Both;
end;

function TDLT2d3CyclefixDryrunTest.RunFix(const pDir, pDb: string; const pExtra: array of string; pJson: Boolean;
  const pDproj: string): TFixRun;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', '1800', '--project', TPath.Combine(pDir, pDproj), '--db', pDb];
  for var E: string in pExtra do
    A:= A + [E];
  if pJson then
    A:= A + ['--format', 'json'];
  var R:= TDA.Run(A, FWork);
  Result.Exit:= R.ExitCode;
  Result.Out:= R.Both;
  Result.Json:= if pJson then TDA.Json(R.Both) else nil;
end;

function TDLT2d3CyclefixDryrunTest.LibStamp: string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(LIBRARY_DIR, 'library-*.sqlite');
  TArray.Sort<string>(Files);
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TFile.GetSize(F).ToString + '@' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F)) + ' ';
end;

function TDLT2d3CyclefixDryrunTest.TreeHash(const pDir, pDb: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) + [pDb];
  TArray.Sort<string>(Files);
  Result:= '';
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TDA.Hash(F) + ';';
end;

function TDLT2d3CyclefixDryrunTest.Cyc0(const pRun: TFixRun): TJSONValue;
begin
  Result:= TDA.Node(pRun.Json, 'cycles[0]');
end;

procedure TDLT2d3CyclefixDryrunTest.Release(var pRun: TFixRun);
begin
  pRun.Json.Free;
  pRun.Json:= nil;
end;

procedure TDLT2d3CyclefixDryrunTest.SetupFixture;
begin
  FStampBefore:= LibStamp;
  FHaveLib:= TFile.Exists(LIBRARY_DB);
  FWork:= TDLWorkDir.New('t2d3-dryrun');
  var Src: string:= TDLPaths.Repo('circular-demo');
  FDemo:= CopyTree(Src, TPath.Combine(FWork, 'demo'));
  FDb:= IndexCopy(FDemo, 'demo', FIdxOut);
  FHashBefore:= TreeHash(FDemo, FDb);
  FA:= RunFix(FDemo, FDb, ['--no-compile', '--library-db', 'none']);
  var NoProj: TDLRunResult:= TDA.Run(['cycles', '--fix', '--build-timeout', '1800', '--db', FDb, '--library-db', 'none'], FWork);
  FCCode:= NoProj.ExitCode;
  FCOut:= NoProj.Both;
  if FHaveLib then
    FB:= RunFix(FDemo, FDb, ['--unit', 'demogageport', '--no-compile', '--library-db', LIBRARY_DB]);
  FE1:= RunFix(FDemo, FDb, ['--no-compile', '--library-db', 'none'], False);
  FE2:= RunFix(FDemo, FDb, ['--cycle', '2', '--no-compile', '--library-db', 'none'], False);
  FE3:= RunFix(FDemo, FDb, ['--cycle', '1', '--part', 'b', '--no-compile', '--library-db', 'none'], False);
  FE4:= RunFix(FDemo, FDb, ['--apply', '--no-compile', '--library-db', 'none'], False);
  FHashAfter:= TreeHash(FDemo, FDb);
  FG1:= RunFix(FDemo, FDb, ['--cycle', '0', '--library-db', 'none'], False);
  FG2:= RunFix(FDemo, FDb, ['--cycle', '-3', '--library-db', 'none'], False);
  FG3:= RunFix(FDemo, FDb, ['--cycle', 'abc', '--library-db', 'none'], False);
  FG4:= RunFix(FDemo, FDb, ['--cycle', '0', '--library-db', 'none']);
  FGPart:= RunFix(FDemo, FDb, ['--part', 'b', '--no-compile', '--library-db', 'none']);
  var Own: string:= CopyTree(Src, TPath.Combine(FWork, 'outroots'));
  var OwnDb: string:= IndexCopy(Own, 'outroots', FIdxOwn);
  FH1:= RunFix(Own, OwnDb, ['--cycle', '1', '--no-compile', '--library-db', 'none']);
  TDirectory.CreateDirectory(TPath.Combine(Own, 'owned'));
  TDirectory.CreateDirectory(TPath.Combine(Own, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(Own, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["owned"] }');
  FH2:= RunFix(Own, OwnDb, ['--cycle', '1', '--no-compile', '--library-db', 'none']);
  var Fx: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\ifdefclause'), TPath.Combine(FWork, 'ifdef'));
  var FDb2: string:= TPath.Combine(FWork, 'ifdef.sqlite');
  FIdxIfdef:= TDA.Run(['index', '--project', TPath.Combine(Fx, 'IfdefClause.dproj'), '--db', FDb2], FWork).Both;
  FI:= RunFix(Fx, FDb2, ['--cycle', '1', '--no-compile', '--library-db', 'none'], True, 'IfdefClause.dproj');
  var St: string:= CopyTree(Src, TPath.Combine(FWork, 'stale'));
  var StDb: string:= IndexCopy(St, 'stale', FIdxStale);
  Sleep(MTIME_TICK_MS);
  var Logger: string:= TPath.Combine(St, 'DemoLogger.pas');
  TFile.WriteAllText(Logger, TFile.ReadAllText(Logger) + #13#10);
  FD:= RunFix(St, StDb, ['--cycle', '1', '--no-compile', '--library-db', 'none']);
  var NoLib: string:= TPath.Combine(FWork, 'no-such-library.sqlite');
  FJ1:= RunFix(St, StDb, ['--cycle', '1', '--no-compile', '--library-db', NoLib]);
  FJ2:= RunFix(St, StDb, ['--cycle', '1', '--no-compile', '--library-db', NoLib], False);
  FStampAfter:= LibStamp;
end;

procedure TDLT2d3CyclefixDryrunTest.TearDownFixture;
begin
  Release(FA);
  Release(FB);
  Release(FG4);
  Release(FGPart);
  Release(FH1);
  Release(FH2);
  Release(FI);
  Release(FD);
  Release(FJ1);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CyclefixDryrunTest.Sanity_DemoIndexed;
begin
  Assert.AreEqual(10, TDA.RxCount(FIdxOut, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), FIdxOut);  // dl:ok magic-literal@d82c -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixDryrunTest.B_Exit0;
begin
  if not FHaveLib then
    Assert.Pass('SKIP b: no platform library DB on disk');
  Assert.AreEqual(0, FB.Exit, FB.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.B_Recipe;
begin
  if not FHaveLib then
    Assert.Pass('SKIP b: no platform library DB on disk');
  Assert.AreEqual('member-interface', TDA.Str(Cyc0(FB), 'recipe'), FB.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.B_Edge;
begin
  if not FHaveLib then
    Assert.Pass('SKIP b: no platform library DB on disk');
  Assert.AreEqual('demouiconnect->demogageport', TDA.Str(Cyc0(FB), 'edge'), FB.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.Outroots_Sanity;
begin
  Assert.AreEqual(DEMO_UNITS, TDA.RxCount(FIdxOwn, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), FIdxOwn);
end;

procedure TDLT2d3CyclefixDryrunTest.Stale_Sanity;
begin
  Assert.AreEqual(DEMO_UNITS, TDA.RxCount(FIdxStale, 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), FIdxStale);
end;

procedure TDLT2d3CyclefixDryrunTest.Z1_LibraryUnchanged;
begin
  Assert.AreEqual(FStampBefore, FStampAfter, 'a platform library DB changed during the run');
end;
procedure TDLT2d3CyclefixDryrunTest.A_Exit0;
begin
  Assert.AreEqual(0, FA.Exit, FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.A_SchemaAndMode;
begin
  Assert.IsTrue((TDA.Str(FA.Json, 'schema') = 'cycle-fix/1') and (TDA.Str(FA.Json, 'mode') = 'dry-run'), FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.A_VerdictMechanical;
begin
  Assert.AreEqual('mechanical', TDA.Str(Cyc0(FA), 'verdict'), FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.A_PartA;
begin
  Assert.AreEqual('a', TDA.Str(Cyc0(FA), 'part'), FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.A_ThreeNewUnits;
begin
  Assert.AreEqual(3, TDA.Count(Cyc0(FA), 'new_units'), 'new_units count');
end;

procedure TDLT2d3CyclefixDryrunTest.A_EighteenEdits;
begin
  Assert.AreEqual(18, TDA.Count(Cyc0(FA), 'edits'), 'edits count');  // dl:ok large-magic-number@982e -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixDryrunTest.A_AllFieldsPresent;
const
  NEED: array[0..21] of string = ('n', 'units', 'interface_edges', 'edges', 'part', 'verdict', 'recipe', 'edge',
    'refusals', 'moves', 'uses', 'new_units', 'edits', 'compile', 'baseline', 'repairs', 'written', 'backups',
    'reindex', 'predicted', 'actual', 'verified');
begin
  var Missing: string:= '';
  var C: TJSONValue:= Cyc0(FA);
  for var N: string in NEED do
    if (C is not TJSONObject) or (TJSONObject(C).GetValue(N) = nil) then
      Missing:= Missing + N + ',';
  Assert.AreEqual('', Missing, 'missing fields: ' + Missing);
end;

procedure TDLT2d3CyclefixDryrunTest.A_EmptyArrays;
begin
  var C: TJSONValue:= Cyc0(FA);
  Assert.IsTrue((TDA.Node(C, 'refusals') is TJSONArray) and (TDA.Count(C, 'refusals') = 0) and (TDA.Count(C, 'repairs') = 0) and
    (TDA.Count(C, 'written') = 0) and (TDA.Count(C, 'backups') = 0), FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.A_OkAndExitCode;
begin
  Assert.IsTrue((TDA.Str(FA.Json, 'ok') = 'true') and (TDA.Str(FA.Json, 'exit_code') = '0'), FA.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.C_NoProjectExit2;
begin
  Assert.AreEqual(2, FCCode, FCOut);
end;

procedure TDLT2d3CyclefixDryrunTest.C_NamesProject;
begin
  Assert.IsTrue(FCOut.Contains('cycles --fix needs --project <X.dproj>'), FCOut);
end;

procedure TDLT2d3CyclefixDryrunTest.E_TextVerdict;
begin
  Assert.IsTrue(TDA.Rx(FE1.Out, 'Verdict: mechanical \(dry run; add --apply to write\)'), FE1.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_NotPlannedLine;
begin
  Assert.IsTrue(TDA.Rx(FE1.Out, '(?m)^Not planned: cycle\(s\) 2, 3 -- this run plans one group; add --cycle <n> to plan another\r?$'), FE1.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_Cycle2NoNotPlanned;
begin
  Assert.IsFalse(FE2.Out.Contains('Not planned:'), FE2.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_RefusedExit1;
begin
  Assert.AreEqual(1, FE2.Exit, FE2.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_RefusedLines;
begin
  Assert.IsTrue(TDA.Rx(FE2.Out, '(?m)^Verdict: refused') and TDA.Rx(FE2.Out, '(?m)^  - [\w-]+: '), FE2.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_PartBError;
begin
  Assert.AreEqual(2, FE3.Exit, FE3.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.E_ApplyNoCompileRefused;
begin
  Assert.AreEqual(2, FE4.Exit, FE4.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.F_NothingWritten;
begin
  Assert.AreEqual(FHashBefore, FHashAfter, 'a file of the copy or its DB changed during the dry runs');
end;

procedure TDLT2d3CyclefixDryrunTest.G_CycleZero;
begin
  Assert.IsTrue((FG1.Exit = 2) and TDA.Rx(FG1.Out, '--cycle needs a group number'), FG1.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.G_CycleNegative;
begin
  Assert.AreEqual(2, FG2.Exit, FG2.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.G_CycleJunk;
begin
  Assert.AreEqual(2, FG3.Exit, FG3.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.G_JsonErrorObject;
begin
  Assert.IsTrue((FG4.Exit = 2) and TDA.Rx(TDA.Str(FG4.Json, 'error'), '--cycle') and (TDA.Str(FG4.Json, 'ok') = 'false') and
    (TDA.Str(FG4.Json, 'exit_code') = '2'), FG4.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.G_PartBDefaultScan;
begin
  var Parts: TArray<string>:= TDA.Pluck(FGPart.Json, 'cycles', 'part');
  var NotB: Integer:= 0;
  for var P: string in Parts do
    if P <> 'b' then
      Inc(NotB);
  var LastIdx: Integer:= TDA.Count(FGPart.Json, 'cycles') - 1;
  Assert.IsTrue((FGPart.Exit = 0) and (Length(Parts) >= 1) and (NotB = 0) and
    (TDA.Str(FGPart.Json, 'cycles[' + LastIdx.ToString + '].verdict') = 'mechanical'), FGPart.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.H_ControlMechanical;
begin
  Assert.AreEqual(0, FH1.Exit, FH1.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.H_OutsideRoots;
begin
  var Kinds: string:= TDA.Join(TDA.Pluck(FH2.Json, 'cycles[0].refusals', 'kind'), ',');
  Assert.IsTrue((FH2.Exit = 1) and Kinds.Contains('outside-roots'), 'kinds=' + Kinds + ' ' + FH2.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.I_Sanity;
begin
  Assert.IsTrue(TDA.Rx(FIdxIfdef, ', 0 errors') and not TDA.Rx(FIdxIfdef, '[1-9]\d* errors'), FIdxIfdef);
end;

procedure TDLT2d3CyclefixDryrunTest.I_DirectiveRefusal;
begin
  var Hit: Boolean:= False;
  for var I: Integer:= 0 to TDA.Count(Cyc0(FI), 'refusals') - 1 do
    if (TDA.Str(Cyc0(FI), 'refusals[' + I.ToString + '].kind') = 'directive') and
       TDA.Str(Cyc0(FI), 'refusals[' + I.ToString + '].file').EndsWith('CfAlpha.pas', True) then
      Hit:= True;
  Assert.IsTrue((FI.Exit = 1) and (TDA.Str(Cyc0(FI), 'verdict') = 'refused') and Hit, FI.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.I_RefusalsDistinct;
begin
  var Keys: TStringList:= TStringList.Create;
  try
    Keys.Sorted:= True;
    Keys.Duplicates:= dupIgnore;
    var N: Integer:= TDA.Count(Cyc0(FI), 'refusals');
    for var I: Integer:= 0 to N - 1 do
    begin
      var P: string:= 'refusals[' + I.ToString + '].';
      Keys.Add(TDA.Str(Cyc0(FI), P + 'kind') + '|' + TDA.Str(Cyc0(FI), P + 'file') + '|' + TDA.Str(Cyc0(FI), P + 'line'));
    end;
    Assert.IsTrue((N > 0) and (Keys.Count = N), 'refusals=' + N.ToString + ' distinct=' + Keys.Count.ToString + ' ' + FI.Out);
  finally
    Keys.Free;
  end;
end;

procedure TDLT2d3CyclefixDryrunTest.D_Exit1;
begin
  Assert.AreEqual(1, FD.Exit, FD.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.D_StaleKind;
begin
  Assert.AreEqual('stale-file', TDA.Str(FD.Json, 'cycles[0].refusals[0].kind'), FD.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.D_StaleNamesFile;
begin
  Assert.IsTrue(TDA.Str(FD.Json, 'cycles[0].refusals[0].file').EndsWith('DemoLogger.pas', True), FD.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.J_JsonErrorDocument;
begin
  Assert.IsTrue((FJ1.Exit = 2) and (TDA.Str(FJ1.Json, 'schema') = 'cycle-fix/1') and (TDA.Str(FJ1.Json, 'ok') = 'false') and
    (TDA.Str(FJ1.Json, 'exit_code') = '2') and TDA.Str(FJ1.Json, 'error').Contains('no-such-library.sqlite'), FJ1.Out);
end;

procedure TDLT2d3CyclefixDryrunTest.J_TextKeepsError;
begin
  Assert.IsTrue((FJ2.Exit = 2) and TDA.Rx(FJ2.Out, '(?m)^ERROR: .*no-such-library\.sqlite'), FJ2.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CyclefixDryrunTest);

end.
