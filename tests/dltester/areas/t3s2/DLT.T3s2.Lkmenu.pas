unit DLT.T3s2.Lkmenu;

/// <summary>Twin of (M0 / M1 and the source anchors S1-S9 of) run_v163_LKMENU.ps1 (LK-MENU, drag-lint 1.63, K7): the Field Repository field dialog has the Lookup source column and the lookup tier row, the command runs `repo lookup-source --form --json` (a report: no --apply, no --select) before the dialog, the General options page names fieldrepo.lookup.tier, the wiki pages carry the Tiers sections, the dpk still lists the dialog and its model.</summary>
/// <remarks>Full twin (11 of 11 checks, 2.2 PSF22D2). M0 / M1 build tests\plugin\fieldselect\FieldSelectTests.dpr with dcc64 (build\_build_plugin_fieldselect_tests_local.bat into a private temp folder) through the DLT.T4e.Dcc gate (TT4eDcc.RunRepoBat holds the checkout mutex and one slot) and run the exe: exit 0, fail=0, the "tier row text 3" line. A missing toolchain or a failed build FAILS M0 (never a skip), as in the runner. The S part reads the plugin sources and wiki pages of the tree it runs from; no engine is involved. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_LKMENU.ps1 twin (M0, M1, S1-S9).</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2LkmenuTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Reads the sources once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner (M0, M1, S1-S9).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LkmenuCheck(const pId: string);
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- test unit: DLT.T4e.Dcc is the shared compile-support unit every DLTester area may use

/// <summary>Reads a repo file as text (the runner's ReadAll).</summary>
function ReadAll(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

/// <summary>PowerShell -match: a case-insensitive regular expression search.</summary>
function Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT3s2LkmenuTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Out: string:= TPath.Combine(TDLTemp.NewTestDir('t3s2', 'lkmenu'), 'dlt-lkmenu-' + TPath.GetGUIDFileName(False));
  var Ok: Boolean:= False;
  try
    TDirectory.CreateDirectory(Out);
    var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_plugin_fieldselect_tests_local.bat'), [Out]);
    var Built: Boolean:= TT4eDcc.BuildOk(B.Both, ['MODEL_EXITCODE=0'], '\[dcc\w*\] Error|Error: E\d+');
    FRec.Add('M0 model tests build', Built, Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok large-magic-number@74bf -- test code: size/timeout literal used once in this check, a named constant adds nothing
    var Bin: string:= TPath.Combine(Out, 'FieldSelectTests.exe');
    if TFile.Exists(Bin) then
    begin
      var R: TDLProcResult:= TDLProcess.Run(Bin, [], Out, T4E_BUILD_TIMEOUT_MS);
      Ok:= (R.ExitCode = 0) and Matches(R.Both, 'fail=0') and Matches(R.Both, 'tier row text 3');
      FRec.Add('M1 model cases pass, TestLookupSource ran', Ok, 'exit ' + R.ExitCode.ToString + ' ' + R.Both);
    end
    else
      FRec.Add('M1 test exe exists', False, Bin);
  except
    on Ex: Exception do
    begin
      FRec.Add('M0 model tests build', False, Ex.ClassName + ': ' + Ex.Message);
      FRec.Add('M1 model cases pass, TestLookupSource ran', False, 'no build');
    end;
  end;
  if Ok then
    try
      TDirectory.Delete(Out, True);
    except  // dl:ok try-except-swallowed@a715 -- a temp folder that stays is no verdict (the runner only NOTEs it)
      on EInOutError do  // dl:ok empty-on-handler@6cc1 -- a temp folder that stays is no verdict (the runner only NOTEs it)
        ;  // dl:ok empty-except -- REVIEWED 2026-12-21 PSF22D2: the runner's "NOTE work folder not deleted"; a temp folder that stays is no verdict
    end;
  const Plug = 'src\delphi-plugin\';
  var Dlg: string:= ReadAll(Plug + 'DragLint.Plugin.FieldSelectDialog.pas');
  var Cmd: string:= ReadAll(Plug + 'DragLint.Plugin.Cmd.FieldRepo.pas');
  var Opt: string:= ReadAll(Plug + 'DragLint.Plugin.OptionsFrames.pas');
  FRec.Add('S1 dialog has the Lookup source column', Matches(Dlg, 'AddColumn\(''Lookup source'''));
  FRec.Add('S2 dialog hint carries the tier row', Matches(Dlg, 'LookupTierText\(pSelection\.LookupTier\)'));
  FRec.Add('S3 the cells carry Source in the column order', Matches(Dlg, 'UsageText\(FSelection\[VI\]\.Used\), FSelection\[VI\]\.Source,'));
  FRec.Add('S4 lookup-source run before the dialog', Matches(Cmd, 'SUB_LOOKUP_SOURCE, Form\.Project,\s+''--form '' \+ AnsiQuotedStr\(Form\.Dfm') and
    Matches(Cmd, 'ApplyLookupSource\(pOutput, Dataset\)') and Matches(Cmd, 'ShowFieldsWithLookup\(Form, Dataset, Title, Selection\)'));
  FRec.Add('S5 the run is a report: no --apply, no --select', not Matches(Cmd, 'SUB_LOOKUP_SOURCE, Form\.Project,[^\r\n]*\r?\n[^\r\n]*(--apply|--select)'));
  FRec.Add('S6 settings page names fieldrepo.lookup.tier', Matches(Opt, 'fieldrepo\.lookup\.tier'));
  FRec.Add('S7 repo-lookup-source.md has Tiers', Matches(ReadAll('docs\wiki\repo-lookup-source.md'), '(?m)^## Tiers'));
  FRec.Add('S8 field-repository-forms.md has Tiers', Matches(ReadAll('docs\wiki\field-repository-forms.md'), '(?m)^## Tiers'));
  var Dpk: string:= ReadAll(Plug + 'dclDragLintWizard.dpk');
  FRec.Add('S9 dpk still lists FieldSelectDialog and Model', Matches(Dpk, 'FieldSelectDialog') and Matches(Dpk, 'FieldSelectModel'));
end;

procedure TDLT3s2LkmenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2LkmenuTest.T1LkmenuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LkmenuCheck', ['M0 model tests build', 'M1 model cases pass, TestLookupSource ran', 'S1 dialog has the Lookup source column', 'S2 dialog hint carries the tier row', 'S3 the cells carry Source in the column order',
    'S4 lookup-source run before the dialog', 'S5 the run is a report: no --apply, no --select', 'S6 settings page names fieldrepo.lookup.tier',
    'S7 repo-lookup-source.md has Tiers', 'S8 field-repository-forms.md has Tiers', 'S9 dpk still lists FieldSelectDialog and Model']);
  TDUnitX.RegisterTestFixture(TDLT3s2LkmenuTest);

end.
