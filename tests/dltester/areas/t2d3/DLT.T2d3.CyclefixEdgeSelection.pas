unit DLT.T2d3.CyclefixEdgeSelection;

/// <summary>Edge selection R3 and the `mvBase` gate F5 of `cycles --plan`: the recommended edge per cycle with its
/// recipe, the base-class refusals for a var parameter / a bare use / a use beside a nil test in a string / an
/// abstract site with no body, the move-globals tie-break, and Part B naming the routine-call inversion.</summary>
/// <remarks>Twin of tests\autotest\run_cyclefix_edge_selection.ps1, 41 checks -> 41 tests. Every `cycles --plan` opens the
/// platform library DB READ-ONLY IN PLACE (the runner works on a 3.4 GB copy); z1 compares size + mtime of every
/// C:\Projects\.drag-lint\library-*.sqlite before and after, so a write would fail it. Without the library DB the runner
/// SKIPs the whole run; every test here passes with that SKIP text. Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections;

type
  /// <summary>One `cycles --plan` run: exit code, text, and the DRAGLINT_TEST_DUMP_PLAN lines.</summary>
  TPlanRun = record
    Exit: Integer;
    Out: string;
    Dump: TArray<string>;
  end;

  /// <summary>run_cyclefix_edge_selection.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@f65e -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  [Category('t2d3')]
  TDLT2d3CyclefixEdgeSelectionTest = class
  strict private
    FWork: string;
    FIdx: string;
    FDemo, FBv, FBb, FBs, FBn, FTb, FPb: TPlanRun;
    FSanityEdits: string;
    FReports: string;
    FIdxBy, FRepBy: TDictionary<string, string>;
    FLib: string;
    FHaveLib: Boolean;
    FStampBefore, FStampAfter: string;
    function LibStamp: string;
    procedure NeedLib;
    procedure SanityIdx(const pTag, pUnitRx: string; pUnits: Integer);
    procedure PlainControl(const pTag: string);
    procedure PlanBlock(const pRun: TPlanRun; pNo: Integer; const pSection, pNeedle: string);
    function CopyTree(const pFrom, pTo: string): string;
    function IndexCopy(const pDir, pDproj, pTag: string): string;
    function GetPlan(const pDb, pTag: string): TPlanRun;
    function Block(const pPlan: string; pNo: Integer; const pSection: string = ''): string;
    function DumpVal(const pRun: TPlanRun; pCycle: Integer; const pKey: string; out pFound: Boolean): string;
  public
    /// <summary>Stages the fixtures and runs every plan once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>demo: SANITY the 10 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_DemoIndexed;
    /// <summary>demo: POSITIVE CONTROL plain report finds the 4-unit group with interface coupling.</summary>
    [Test] procedure Control_Demo;
    /// <summary>demo: cycles --plan exit 0.</summary>
    [Test] procedure A_DemoExit0;
    /// <summary>cycle 2: cuts demouiconnect -> demogageport.</summary>
    [Test] procedure A_Cycle2Cut;
    /// <summary>cycle 2: lists the edge with recipe: member hand-over.</summary>
    [Test] procedure A_Cycle2Recipe;
    /// <summary>cycle 2: the other edge keeps its per-edge reason.</summary>
    [Test] procedure A_Cycle2OtherReason;
    /// <summary>a: cycle 3 cuts demoblueprint -> demoblueprint.viewmodel.</summary>
    [Test] procedure A_Cycle3Cut;
    /// <summary>a: cycle 3 lists the edge with recipe: routine-call inversion.</summary>
    [Test] procedure A_Cycle3Recipe;
    /// <summary>a: cycle 3 lists all three edges.</summary>
    [Test] procedure A_Cycle3ThreeEdges;
    /// <summary>a: cycle 1 Part B still cuts demoaudit -> democonfig.</summary>
    [Test] procedure A_PartBMoveGlobals;
    /// <summary>a: the plan dump has cycle 1.</summary>
    [Test] procedure A_Cycle1DumpPresent;
    /// <summary>a: cycle 1 (Part A, const parameters) is not refused for base-class.</summary>
    [Test] procedure A_Cycle1NotRefusedBaseClass;
    /// <summary>a: cycle 1 still extracts the base class.</summary>
    [Test] procedure A_Cycle1ExtractsBase;
    /// <summary>basevar: SANITY the 4 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_BaseVarIndexed;
    /// <summary>basevar: POSITIVE CONTROL plain report finds the 4-unit group.</summary>
    [Test] procedure Control_BaseVar;
    /// <summary>basebody: SANITY the variant edit applied.</summary>
    [Test] procedure Sanity_BaseBodyEdited;
    /// <summary>basebody: SANITY the 4 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_BaseBodyIndexed;
    /// <summary>basebody: POSITIVE CONTROL plain report finds the 4-unit group.</summary>
    [Test] procedure Control_BaseBody;
    /// <summary>basestring: SANITY the variant edit applied.</summary>
    [Test] procedure Sanity_BaseStringEdited;
    /// <summary>basestring: SANITY the 4 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_BaseStringIndexed;
    /// <summary>basestring: POSITIVE CONTROL plain report finds the 4-unit group.</summary>
    [Test] procedure Control_BaseString;
    /// <summary>basenobody: SANITY the variant edit applied.</summary>
    [Test] procedure Sanity_BaseNoBodyEdited;
    /// <summary>basenobody: SANITY the 4 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_BaseNoBodyIndexed;
    /// <summary>basenobody: POSITIVE CONTROL plain report finds the 4-unit group.</summary>
    [Test] procedure Control_BaseNoBody;
    /// <summary>tiebreak: SANITY the 3 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_TiebreakIndexed;
    /// <summary>partbr1: SANITY the 2 units indexed with 0 errors.</summary>
    [Test] procedure Sanity_PartBr1Indexed;
    /// <summary>z1: the real library DBs are unchanged (size + mtime).</summary>
    [Test] procedure Z1_LibraryUnchanged;
    /// <summary>b: basevar plan exits 0.</summary>
    [Test] procedure B_Exit0;
    /// <summary>b: Part A prints refused: base-class naming DemoLogger.pas.</summary>
    [Test] procedure B_RefusedNamesLogger;
    /// <summary>b: the refusal names the var parameter.</summary>
    [Test] procedure B_RefusalNamesVarParam;
    /// <summary>b: no base-class extraction is offered.</summary>
    [Test] procedure B_NoExtraction;
    /// <summary>b: the plan dump refuses with base-class.</summary>
    [Test] procedure B_DumpRefuses;
    /// <summary>c: basebody refuses base-class at body line 62.</summary>
    [Test] procedure C_BaseBodyRefuses;
    /// <summary>d: basestring refuses base-class at line 62 with a column.</summary>
    [Test] procedure D_BaseStringRefuses;
    /// <summary>e: basenobody refuses (fail closed).</summary>
    [Test] procedure E_BaseNoBodyRefuses;
    /// <summary>f: control, all three tiebreak edges can move globals.</summary>
    [Test] procedure F_TiebreakAllMoveGlobals;
    /// <summary>f: the cut is tieb -> tiec.</summary>
    [Test] procedure F_TiebreakCut;
    /// <summary>g: control, Part B lists both predicted edges.</summary>
    [Test] procedure G_PartBBothEdges;
    /// <summary>g: partbb -> partba is mechanical by routine-call inversion.</summary>
    [Test] procedure G_PartBMechanical;
    /// <summary>g: Part B names the edge and its recipe.</summary>
    [Test] procedure G_PartBNamesRecipe;
    /// <summary>g: no "No edge above can be cut" verdict.</summary>
    [Test] procedure G_NoNoEdgeVerdict;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  /// <summary>Folder of the platform library DBs (the runner's Get-LibStamp scope).</summary>
  LIBRARY_DIR = 'C:\Projects\.drag-lint';  // dl:ok hardcoded-absolute-path@cc77 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  /// <summary>The Win64 platform library DB every plan reads.</summary>
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-18 TESTCONVAH: test twin of a PowerShell runner; value/path mirrors the runner (parts and cycle numbers pinned by the checks, the platform library DB fixed machine path, the twin keeps the runner script in one class)
  SKIP_NOLIB = 'SKIP: no platform library DB';
  UNITS_RX = 'Demo[\w.]+\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors';
  CONTROL_RX = '\[4 units\].*has interface coupling';

function TDLT2d3CyclefixEdgeSelectionTest.LibStamp: string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(LIBRARY_DIR, 'library-*.sqlite');
  TArray.Sort<string>(Files);
  for var F: string in Files do
    Result:= Result + TPath.GetFileName(F) + '=' + TFile.GetSize(F).ToString + '@' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F)) + ' ';
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.NeedLib;
begin
  if not FHaveLib then
    Assert.Pass(SKIP_NOLIB);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.SanityIdx(const pTag, pUnitRx: string; pUnits: Integer);
begin
  NeedLib;
  var Idx: string;
  FIdxBy.TryGetValue(pTag, Idx);
  Assert.AreEqual(pUnits, TDA.RxCount(Idx, pUnitRx), pTag + ': ' + Idx);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.PlainControl(const pTag: string);
begin
  NeedLib;
  var Rep: string;
  FRepBy.TryGetValue(pTag, Rep);
  Assert.IsTrue(TDA.Rx(Rep, CONTROL_RX), pTag + ': ' + Rep);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.PlanBlock(const pRun: TPlanRun; pNo: Integer; const pSection, pNeedle: string);
begin
  NeedLib;
  var B: string:= Block(pRun.Out, pNo, pSection);
  Assert.IsTrue(B.Contains(pNeedle), B);
end;

function TDLT2d3CyclefixEdgeSelectionTest.CopyTree(const pFrom, pTo: string): string;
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

function TDLT2d3CyclefixEdgeSelectionTest.IndexCopy(const pDir, pDproj, pTag: string): string;
begin
  Result:= TPath.Combine(pDir, pTag + '.sqlite');
  var Idx: string:= TDA.Run(['index', '--project', TPath.Combine(pDir, pDproj), '--db', Result], FWork).Both;
  FIdx:= FIdx + '[' + pTag + '] ' + Idx + #10;
  FIdxBy.AddOrSetValue(pTag, Idx);
  var Rep: string:= TDA.Run(['cycles', '--db', Result], FWork).Both;
  FReports:= FReports + '[' + pTag + '] ' + Rep + #10;
  FRepBy.AddOrSetValue(pTag, Rep);
end;

function TDLT2d3CyclefixEdgeSelectionTest.GetPlan(const pDb, pTag: string): TPlanRun;
begin
  var Dump: string:= TPath.Combine(FWork, 'dump-' + pTag + '.txt');
  TDA.Env('DRAGLINT_TEST_DUMP_PLAN', Dump);
  try
    var R:= TDA.Run(['cycles', '--db', pDb, '--plan', '--library-db', FLib], FWork);
    Result.Exit:= R.ExitCode;
    Result.Out:= R.Both;
  finally
    TDA.Env('DRAGLINT_TEST_DUMP_PLAN', '');
  end;
  Result.Dump:= nil;
  if TFile.Exists(Dump) then
    Result.Dump:= TFile.ReadAllLines(Dump);
end;

function TDLT2d3CyclefixEdgeSelectionTest.Block(const pPlan: string; pNo: Integer; const pSection: string): string;
begin
  var Lines: TArray<string>:= pPlan.Replace(#13#10, #10).Split([#10]);
  var InCycle: Boolean:= False;
  var InSect: Boolean:= pSection = '';
  Result:= '';
  for var L: string in Lines do
  begin
    var M: TMatch:= TRegEx.Match(L, '^## Cycle (\d+):');
    if M.Success then
    begin
      InCycle:= StrToIntDef(M.Groups[1].Value, -1) = pNo;
      Continue;
    end;
    if not InCycle then
      Continue;
    if (pSection <> '') and L.StartsWith('### ') then
    begin
      InSect:= L.StartsWith('### ' + pSection);
      Continue;
    end;
    if InSect then
      Result:= Result + L + #10;
  end;
end;

function TDLT2d3CyclefixEdgeSelectionTest.DumpVal(const pRun: TPlanRun; pCycle: Integer; const pKey: string;
  out pFound: Boolean): string;
begin
  pFound:= False;
  Result:= '';
  for var L: string in pRun.Dump do
  begin
    var Kv: TArray<string>:= L.Split([#9]);
    var Cyc: string:= '';
    var Val: string:= '';
    var Has: Boolean:= False;
    for var P: string in Kv do
    begin
      var I: Integer:= P.IndexOf('=');
      if I > 0 then
      begin
        if P.Substring(0, I) = 'cycle' then
          Cyc:= P.Substring(I + 1)
        else if P.Substring(0, I) = pKey then
        begin
          Val:= P.Substring(I + 1);
          Has:= True;
        end;
      end;
    end;
    if (StrToIntDef(Cyc, -1) = pCycle) then
    begin
      pFound:= True;
      if Has then
        Result:= Val;
    end;
  end;
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.SetupFixture;
begin
  FIdxBy:= TDictionary<string, string>.Create;
  FRepBy:= TDictionary<string, string>.Create;
  FStampBefore:= LibStamp;
  FHaveLib:= TFile.Exists(LIBRARY_DB);
  FLib:= LIBRARY_DB;
  FWork:= TDLWorkDir.New('t2d3-edgesel');
  if not FHaveLib then
    Exit;
  var DemoDir: string:= CopyTree(TDLPaths.Repo('circular-demo'), TPath.Combine(FWork, 'demo'));
  FDemo:= GetPlan(IndexCopy(DemoDir, 'CircularDemo.dproj', 'demo'), 'demo');
  var BvDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\basevar'), TPath.Combine(FWork, 'basevar'));
  FBv:= GetPlan(IndexCopy(BvDir, 'BaseVar.dproj', 'basevar'), 'basevar');
  // basebody: const parameter, a bare use in the body
  var BbDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\basevar'), TPath.Combine(FWork, 'basebody'));
  var Lg: string:= TPath.Combine(BbDir, 'DemoLogger.pas');
  var Txt: string:= TFile.ReadAllText(Lg).Replace('var pSession: TDemoSession;', 'const pSession: TDemoSession;');
  Txt:= Txt.Replace('LId := if pSession = nil then 0 else pSession.Id;', 'LId := if Assigned(pSession) then pSession.Id else 0;');
  TFile.WriteAllText(Lg, Txt, TEncoding.ASCII);
  if not (Txt.Contains('Assigned(pSession)') and not Txt.Contains('var pSession')) then
    FSanityEdits:= FSanityEdits + 'basebody ';
  FBb:= GetPlan(IndexCopy(BbDir, 'BaseVar.dproj', 'basebody'), 'basebody');
  // basestring: a nil test inside a string beside a bare use
  var BsDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\basevar'), TPath.Combine(FWork, 'basestring'));
  Lg:= TPath.Combine(BsDir, 'DemoLogger.pas');
  Txt:= TFile.ReadAllText(Lg).Replace('var pSession: TDemoSession;', 'const pSession: TDemoSession;');
  Txt:= Txt.Replace('LId := if pSession = nil then 0 else pSession.Id;',
    'LId := if pSession = nil then 0 else 1; Writeln(''pSession = nil: '', Ord(Assigned(pSession)));');
  TFile.WriteAllText(Lg, Txt, TEncoding.ASCII);
  if not (Txt.Contains('Ord(Assigned(pSession))') and not Txt.Contains('var pSession')) then
    FSanityEdits:= FSanityEdits + 'basestring ';
  FBs:= GetPlan(IndexCopy(BsDir, 'BaseVar.dproj', 'basestring'), 'basestring');
  // basenobody: an abstract method with no body to check
  var BnDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\basevar'), TPath.Combine(FWork, 'basenobody'));
  Lg:= TPath.Combine(BnDir, 'DemoLogger.pas');
  Txt:= TFile.ReadAllText(Lg).Replace('var pSession: TDemoSession;', 'const pSession: TDemoSession;');
  Txt:= Txt.Replace('  TDemoLogLevel = (llDebug, llInfo, llWarn, llError);'#13#10,
    '  TDemoLogLevel = (llDebug, llInfo, llWarn, llError);'#13#10#13#10'  /// <summary>A sink nobody implements here.</summary>'#13#10 +
    '  TDemoSink = class'#13#10'    procedure Put(const pSession: TDemoSession); virtual; abstract;'#13#10'  end;'#13#10);
  TFile.WriteAllText(Lg, Txt, TEncoding.ASCII);
  if not (Txt.Contains('virtual; abstract;') and not Txt.Contains('var pSession')) then
    FSanityEdits:= FSanityEdits + 'basenobody ';
  FBn:= GetPlan(IndexCopy(BnDir, 'BaseVar.dproj', 'basenobody'), 'basenobody');
  var TbDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\tiebreak'), TPath.Combine(FWork, 'tiebreak'));
  var TbDb: string:= TPath.Combine(TbDir, 'tiebreak.sqlite');
  var TbIdx: string:= TDA.Run(['index', '--project', TPath.Combine(TbDir, 'TieBreak.dproj'), '--db', TbDb], FWork).Both;
  FIdxBy.AddOrSetValue('tiebreak', TbIdx);
  FIdx:= FIdx + '[tiebreak] ' + TbIdx + #10;
  FTb:= GetPlan(TbDb, 'tiebreak');
  var PbDir: string:= CopyTree(TDLPaths.Repo('tests\fixtures\cyclefix\partbr1'), TPath.Combine(FWork, 'partbr1'));
  var PbDb: string:= TPath.Combine(PbDir, 'partbr1.sqlite');
  var PbIdx: string:= TDA.Run(['index', '--project', TPath.Combine(PbDir, 'PartBR1.dproj'), '--db', PbDb], FWork).Both;
  FIdxBy.AddOrSetValue('partbr1', PbIdx);
  FIdx:= FIdx + '[partbr1] ' + PbIdx + #10;
  FPb:= GetPlan(PbDb, 'partbr1');
  FStampAfter:= LibStamp;
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.TearDownFixture;
begin
  FIdxBy.Free;
  FRepBy.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_DemoIndexed;
begin
  SanityIdx('demo', UNITS_RX, 10);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Control_Demo;
begin
  PlainControl('demo');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseVarIndexed;
begin
  SanityIdx('basevar', UNITS_RX, 4);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Control_BaseVar;
begin
  PlainControl('basevar');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseBodyEdited;
begin
  NeedLib;
  Assert.IsFalse(FSanityEdits.Contains('basebody '), 'variant edit did not apply for: ' + FSanityEdits);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseBodyIndexed;
begin
  SanityIdx('basebody', UNITS_RX, 4);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Control_BaseBody;
begin
  PlainControl('basebody');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseStringEdited;
begin
  NeedLib;
  Assert.IsFalse(FSanityEdits.Contains('basestring '), 'variant edit did not apply for: ' + FSanityEdits);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseStringIndexed;
begin
  SanityIdx('basestring', UNITS_RX, 4);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Control_BaseString;
begin
  PlainControl('basestring');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseNoBodyEdited;
begin
  NeedLib;
  Assert.IsFalse(FSanityEdits.Contains('basenobody '), 'variant edit did not apply for: ' + FSanityEdits);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_BaseNoBodyIndexed;
begin
  SanityIdx('basenobody', UNITS_RX, 4);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Control_BaseNoBody;
begin
  PlainControl('basenobody');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_TiebreakIndexed;
begin
  SanityIdx('tiebreak', 'Tie\w\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors', 3);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Sanity_PartBr1Indexed;
begin
  SanityIdx('partbr1', 'PartB\w\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors', 2);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.Z1_LibraryUnchanged;
begin
  NeedLib;
  Assert.AreEqual(FStampBefore, FStampAfter, 'a platform library DB changed during the run');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle2Cut;
begin
  PlanBlock(FDemo, 2, 'Recommended fix', 'Cut the edge `demouiconnect -> demogageport`');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle2Recipe;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 2, 'Recommended fix');
  Assert.IsTrue(TDA.Rx(B, '(?m)^- `demouiconnect -> demogageport`: recipe: member hand-over'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle2OtherReason;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 2, 'Recommended fix');
  Assert.IsTrue(TDA.Rx(B, '(?m)^- `demogageport -> demouiconnect`: not mechanical: '), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_DemoExit0;
begin
  NeedLib;
  Assert.AreEqual(0, FDemo.Exit, 'exit; ' + Copy(FDemo.Out, 1, 300));  // dl:ok large-magic-number@f4c9, magic-literal@f4c9 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle3Cut;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 3, 'Recommended fix');
  Assert.IsTrue(B.Contains('Cut the edge `demoblueprint -> demoblueprint.viewmodel`'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle3Recipe;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 3, 'Recommended fix');
  Assert.IsTrue(TDA.Rx(B, '(?m)^- `demoblueprint -> demoblueprint\.viewmodel`: recipe: routine-call inversion'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle3ThreeEdges;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 3, 'Recommended fix');
  Assert.AreEqual(3, TDA.RxCount(B, '(?m)^- `demo[\w.]+ -> demo[\w.]+`: '), B);  // dl:ok magic-literal@2760 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_PartBMoveGlobals;
begin
  NeedLib;
  var B: string:= Block(FDemo.Out, 1, 'Part B');
  Assert.IsTrue(B.Contains('The edge it will cut is `demoaudit -> democonfig`.'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle1DumpPresent;
begin
  NeedLib;
  var Found: Boolean;
  DumpVal(FDemo, 1, 'verdict', Found);
  Assert.IsTrue(Found, 'no dump line for cycle 1; dump lines=' + Length(FDemo.Dump).ToString);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle1NotRefusedBaseClass;
begin
  NeedLib;
  var Found: Boolean;
  var Ref: string:= DumpVal(FDemo, 1, 'refusals', Found);
  Assert.IsTrue(Found and not (',' + Ref + ',').Contains(',base-class,'),
    '[' + DumpVal(FDemo, 1, 'verdict', Found) + ' / ' + Ref + ']');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.A_Cycle1ExtractsBase;
begin
  NeedLib;
  Assert.IsTrue(Block(FDemo.Out, 1, 'Step 1').Contains('**extract a base class** and keep `TDemoSession` where it is'),
    Block(FDemo.Out, 1, 'Step 1'));
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.B_Exit0;
begin
  NeedLib;
  Assert.AreEqual(0, FBv.Exit, Copy(FBv.Out, 1, 300));  // dl:ok large-magic-number@1c56, magic-literal@1c56 -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.B_RefusedNamesLogger;
begin
  NeedLib;
  var B: string:= Block(FBv.Out, 1);
  Assert.IsTrue(TDA.Rx(B, '(?m)^.*refused: base-class.*DemoLogger\.pas:\d+'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.B_RefusalNamesVarParam;
begin
  NeedLib;
  var B: string:= Block(FBv.Out, 1);
  Assert.IsTrue(TDA.Rx(B, '(?m)^.*refused: base-class.*pSession.*a `var` parameter'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.B_NoExtraction;
begin
  NeedLib;
  Assert.IsFalse(Block(FBv.Out, 1).Contains('**extract a base class**'), Block(FBv.Out, 1));
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.B_DumpRefuses;
begin
  NeedLib;
  var Found: Boolean;
  var Ref: string:= DumpVal(FBv, 1, 'refusals', Found);
  var Verdict: string:= DumpVal(FBv, 1, 'verdict', Found);
  Assert.IsTrue((Verdict = 'refused') and (',' + Ref + ',').Contains(',base-class,'), '[' + Verdict + ' / ' + Ref + ']');
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.C_BaseBodyRefuses;
begin
  NeedLib;
  var B: string:= Block(FBb.Out, 1);
  Assert.IsTrue(TDA.Rx(B, '(?m)^.*refused: base-class -- `DemoLogger\.pas:\d+`: parameter `pSession` -- line 62 '), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.D_BaseStringRefuses;
begin
  NeedLib;
  var B: string:= Block(FBs.Out, 1);
  Assert.IsTrue(TDA.Rx(B, '(?m)^.*refused: base-class -- `DemoLogger\.pas:\d+`: parameter `pSession` -- line 62 \(column \d+\) uses'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.E_BaseNoBodyRefuses;
begin
  NeedLib;
  var B: string:= Block(FBn.Out, 1);
  Assert.IsTrue(TDA.Rx(B, '(?m)^.*refused: base-class -- `DemoLogger\.pas:\d+`: parameter `pSession` -- .*belongs to no routine body'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.F_TiebreakAllMoveGlobals;
begin
  NeedLib;
  var B: string:= Block(FTb.Out, 1, 'Recommended fix');
  Assert.AreEqual(3, TDA.RxCount(B, '(?m)^- `tie\w -> tie\w`: recipe: move globals'), B);  // dl:ok magic-literal@cd6a -- REVIEWED 2026-12-04 DLINT: expected value (count, exit code or 1-based index) the assertion pins; a named constant would only restate the assertion
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.F_TiebreakCut;
begin
  NeedLib;
  var B: string:= Block(FTb.Out, 1, 'Recommended fix');
  Assert.IsTrue(B.Contains('Cut the edge `tieb -> tiec`'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.G_PartBBothEdges;
begin
  NeedLib;
  var B: string:= Block(FPb.Out, 1, 'Part B');
  Assert.AreEqual(2, TDA.RxCount(B, '(?m)^- `partb\w -> partb\w`: '), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.G_PartBMechanical;
begin
  NeedLib;
  var B: string:= Block(FPb.Out, 1, 'Part B');
  Assert.IsTrue(TDA.Rx(B, '(?m)^- `partbb -> partba`: .* -- mechanical: recipe: routine-call inversion'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.G_PartBNamesRecipe;
begin
  NeedLib;
  var B: string:= Block(FPb.Out, 1, 'Part B');
  Assert.IsTrue(B.Contains('The edge it will cut is `partbb -> partba`. Recipe: routine-call inversion.'), B);
end;

procedure TDLT2d3CyclefixEdgeSelectionTest.G_NoNoEdgeVerdict;
begin
  NeedLib;
  var B: string:= Block(FPb.Out, 1, 'Part B');
  Assert.IsFalse(B.Contains('No edge above can be cut'), B);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CyclefixEdgeSelectionTest);

end.
