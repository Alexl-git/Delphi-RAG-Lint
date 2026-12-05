unit DLT.T3s2.Lkmenu;

/// <summary>Twin of the source-anchor part (S1-S9) of run_v163_LKMENU.ps1 (LK-MENU, drag-lint 1.63, K7): the Field Repository field dialog has the Lookup source column and the lookup tier row, the command runs `repo lookup-source --form --json` (a report: no --apply, no --select) before the dialog, the General options page names fieldrepo.lookup.tier, the wiki pages carry the Tiers sections, the dpk still lists the dialog and its model.</summary>
/// <remarks>PARTIAL: 9 of the runner's 11 checks. The runner's M0 / M1 build and run tests\plugin\fieldselect\FieldSelectTests.dpr with dcc64 (build\_build_plugin_fieldselect_tests_local.bat); a compiled helper exe is outside the twin rules (skip list: needs dcc), so the model cases stay in the runner. The twin reads the plugin sources and wiki pages of the tree it runs from; no engine is involved. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_LKMENU.ps1 twin (S1-S9).</summary>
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
    /// <summary>One test per Check of the runner (S part).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LkmenuCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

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
  TC4Registry.Add('T1LkmenuCheck', ['S1 dialog has the Lookup source column', 'S2 dialog hint carries the tier row', 'S3 the cells carry Source in the column order',
    'S4 lookup-source run before the dialog', 'S5 the run is a report: no --apply, no --select', 'S6 settings page names fieldrepo.lookup.tier',
    'S7 repo-lookup-source.md has Tiers', 'S8 field-repository-forms.md has Tiers', 'S9 dpk still lists FieldSelectDialog and Model']);
  TDUnitX.RegisterTestFixture(TDLT3s2LkmenuTest);

end.
