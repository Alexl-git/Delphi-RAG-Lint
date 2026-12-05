unit DLT.T3s1.Fr3menu;

/// <summary>Twin (PARTIAL) of run_v162_FR3MENU.ps1 (FR3-MENU 1.62): the Write to Grid diff dialog is wired into the Field Repository menu. Source anchors S1-S7: dclDragLintWizard.dpk and .dproj list both GridPropDiff units, write-grid asks through ConfirmGridPropDiff, picks columns through PickGridColumns when nothing is selected, passes the SAME --columns to the dry run and the apply run, row 16 lookup-source is registered and is a pure report (no --select, no --apply).</summary>
/// <remarks>Seven of the runner's checks (S1-S7 -> 7 tests). NOT twinned: part M (M0 builds tests\plugin\gridrepo\GridRepoModelTests.dpr with build\_build_plugin_gridrepo_tests_local.bat = dcc64, M1 runs the exe): needs a compiler build. No engine is run; the source files are read as the runner reads them. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_FR3MENU.ps1 twin (source anchors only).</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Fr3menuTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Fr3menuCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

/// <summary>A plugin source file as text.</summary>
function Plug(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pName));
end;

procedure TDLT3s1Fr3menuTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Cmd: string:= Plug('DragLint.Plugin.Cmd.FieldRepo.pas');
  var Dpk: string:= Plug('dclDragLintWizard.dpk');
  var Dpj: string:= Plug('dclDragLintWizard.dproj');
  FRec.Add('S1 dpk lists Model and Form',
    C4Rx(Dpk, 'GridPropDiff\.Model in ''DragLint\.Plugin\.GridPropDiff\.Model\.pas''') and C4Rx(Dpk, 'GridPropDiff\.Form in ''DragLint\.Plugin\.GridPropDiff\.Form\.pas'' \{GridPropDiffForm\}'));
  FRec.Add('S2 dproj lists Model and Form',
    C4Rx(Dpj, 'Include="DragLint\.Plugin\.GridPropDiff\.Model\.pas"') and C4Rx(Dpj, 'Include="DragLint\.Plugin\.GridPropDiff\.Form\.pas"'));
  FRec.Add('S3 write-grid asks through ConfirmGridPropDiff', C4Rx(Cmd, 'ConfirmGridPropDiff\(pOutput, pPlan\)'));
  FRec.Add('S4 no selection -> PickGridColumns over the existing columns', C4Rx(Cmd, 'PickGridColumns\(Existing, Chosen\)'));
  FRec.Add('S5 dry run and apply run carry the same --columns',
    C4Rx(Cmd, 'GridArgs\(SUB_WRITE_GRID, Form\.Dfm, View, True\) \+ Columns') and C4Rx(Cmd, 'GridArgs\(SUB_WRITE_GRID, pForm\.Dfm, pView, False\) \+ pColumns'));
  FRec.Add('S6 the lookup-source row is registered',
    C4Rx(Cmd, 'RegisterRow\(''field-repository-16-lookup-source'', ''Lookup Sources of This Form\.\.\.'', True, InvokeLookupSource\)'));
  FRec.Add('S7 lookup-source is a report: no --select, no --apply', not C4Rx(Cmd, 'SUB_LOOKUP_SOURCE[^\r\n]*(--apply|SelectArg)'));
end;

procedure TDLT3s1Fr3menuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Fr3menuTest.T1Fr3menuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Fr3menuCheck', ['S1 dpk lists Model and Form', 'S2 dproj lists Model and Form', 'S3 write-grid asks through ConfirmGridPropDiff',
    'S4 no selection -> PickGridColumns over the existing columns', 'S5 dry run and apply run carry the same --columns', 'S6 the lookup-source row is registered',
    'S7 lookup-source is a report: no --select, no --apply']);
  TDUnitX.RegisterTestFixture(TDLT3s1Fr3menuTest);

end.
