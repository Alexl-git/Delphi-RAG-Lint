unit DLT.T5cs4.V161Fr2menu;

/// <summary>Twin of tests\plugin\run_v161_FR2MENU.ps1 (FR2-MENU, 1.61): the Field Repository rows of slice 2 (22 TTIDE rows,
/// gen-calc / gen-events visible under Field Repository), their argument builders, the in-process apply verdict, and the source
/// anchors (package lists FormApply + FormApplyOta, ApplySelection calls ApplyPlanInProcess for write-dfm only, before RunCliAsync).</summary>
/// <remarks>18 tests: the 12 checks of the runner's generated Fr2MenuCheck.dpr (linked in-process: FormApply + Cmd152 +
/// Cmd.FieldRepo; they replace the runner's H0 build and H1 summary checks -- the DLTester build is the compile gate) and the
/// runner's S1-S6 (S5 / S6 run only when S4 matched in the runner; here they fail with S4). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v161_FR2MENU.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V161Fr2menuTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks and the source anchors once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V161Fr2menuCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DragLint.Plugin.FormApply,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.Cmd.FieldRepo;

const
  CHECKS = 18;
  TTIDE_ROWS = 22;
  PLUG = 'src\delphi-plugin\';

procedure Check(pCond: Boolean; const pWhat: string);
begin
  S3Check(pWhat, pCond);
end;

/// <summary>The generated Fr2MenuCheck.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
var
  lText: string;  // dl:ok local-var-casing@1f7d -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lCmd: TCmd152Command;  // dl:ok local-var-casing@3413 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lCount: Integer;  // dl:ok local-var-casing@db70 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lHasCalc, lHasEvents: Boolean;  // dl:ok local-var-casing@5628 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
begin
  try
    lCount:= 0; lHasCalc:= False; lHasEvents:= False;  // dl:ok multiple-statements-per-line@c947 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    for lCmd in Cmd152Table do
      if lCmd.OwnerLane = 'TTIDE' then
      begin
        Inc(lCount);
        if lCmd.Caption = 'Generate Calculated-Field Handlers...' then lHasCalc:= lCmd.Visible and (lCmd.ParentPath = 'Field Repository');
        if lCmd.Caption = 'Generate Grid Column Events...' then lHasEvents:= lCmd.Visible and (lCmd.ParentPath = 'Field Repository');
      end;
    Check(lCount = TTIDE_ROWS, 'twenty-two TTIDE rows, got ' + IntToStr(lCount));
    Check(lHasCalc, 'gen-calc row visible under Field Repository');
    Check(lHasEvents, 'gen-events row visible under Field Repository');
    Check(FieldRepoCalcGenArgs('C:\a b\f.dfm', 'qry1', False) = '--dfm "C:\a b\f.dfm" --unit "C:\a b\f.pas" --dataset "qry1"', 'calc dry: ' + FieldRepoCalcGenArgs('C:\a b\f.dfm', 'qry1', False));  // dl:ok hardcoded-absolute-path@1c20 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(FieldRepoCalcGenArgs('f.dfm', '', True) = '--dfm "f.dfm" --unit "f.pas" --apply', 'calc apply no dataset: ' + FieldRepoCalcGenArgs('f.dfm', '', True));
    Check(FieldRepoFieldEventArgs('f.dfm', '') = '--from-repository --to "f.dfm"', 'field events: ' + FieldRepoFieldEventArgs('f.dfm', ''));
  Check(FieldRepoFieldEventArgs('f.dfm', 'q1') = '--from-repository --to "f.dfm" --dataset "q1"', 'field events: ' + FieldRepoFieldEventArgs('f.dfm', 'q1'));
  Check(FieldRepoEventGenArgs('f.dfm', 'vw1', False) = '--dfm "f.dfm" --unit "f.pas" --to "vw1"', 'events dry: ' + FieldRepoEventGenArgs('f.dfm', 'vw1', False));
    Check(FieldRepoEventGenArgs('f.dfm', 'vw1', True) = '--dfm "f.dfm" --unit "f.pas" --to "vw1" --apply', 'events apply: ' + FieldRepoEventGenArgs('f.dfm', 'vw1', True));
    Check(InProcessApplyVerdict(faoApplied, 'T', '', lText) and (Pos('applied to the open form (not saved; File > Revert undoes it)', lText) > 0) and (Pos('T', lText) = 1), 'applied: stop + notice: ' + lText);  // dl:ok pos-for-contains@2f2c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check(InProcessApplyVerdict(faoFailed, 'T', 'boom', lText) and (lText = 'T: boom'), 'failed: stop + message: ' + lText);
    Check(not InProcessApplyVerdict(faoFallback, 'T', 'not open', lText) and (lText = 'in-process apply: not open'), 'fallback: run disk path, log text: ' + lText);
  except
    on E: Exception do
      Check(False, 'EXCEPTION: ' + E.ClassName + ': ' + E.Message);
  end;
end;

/// <summary>The runner's S section: source anchors.</summary>
procedure RunAnchors;
begin
  var Dpk: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'dclDragLintWizard.dpk'));
  var Dproj: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'dclDragLintWizard.dproj'));
  Check(C4Rx(Dpk, 'DragLint\.Plugin\.FormApply in ''DragLint\.Plugin\.FormApply\.pas'''), 'S1 dpk contains FormApply');
  Check(C4Rx(Dpk, 'DragLint\.Plugin\.FormApplyOta in ''DragLint\.Plugin\.FormApplyOta\.pas'''), 'S2 dpk contains FormApplyOta');
  Check(C4Rx(Dproj, 'Include="DragLint\.Plugin\.FormApply\.pas"') and C4Rx(Dproj, 'Include="DragLint\.Plugin\.FormApplyOta\.pas"'),
    'S3 dproj references both');
  var Cmd: string:= TFile.ReadAllText(TDLPaths.Repo(PLUG + 'DragLint.Plugin.Cmd.FieldRepo.pas'));
  var M: TMatch:= TRegEx.Match(Cmd, '(?s)procedure ApplySelection\(.*?\nend;');
  Check(M.Success, 'S4 ApplySelection found');
  var B: string:= if M.Success then M.Value else '';
  var Ip: Integer:= B.IndexOf('ApplyPlanInProcess(');
  var Rc: Integer:= B.IndexOf('RunCliAsync(');
  Check(M.Success and (Ip >= 0) and (Rc > Ip), 'S5 ApplyPlanInProcess is called before RunCliAsync');
  Check(M.Success and C4Rx(B, 'SubVerb = SUB_WRITE_DFM'), 'S6 in-process only for write-dfm');
end;

procedure TDLT5cs4V161Fr2menuTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunAnchors;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V161Fr2menuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V161Fr2menuTest.T5cs4V161Fr2menuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V161Fr2menuCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V161Fr2menuTest);

end.
