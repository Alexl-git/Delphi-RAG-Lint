unit DLT.T5cs4.V152PlugframeCmdtable;

/// <summary>Twin of tests\plugin\run_v152_PLUGFRAME_cmdtable.ps1: the 1.52 plugin command table -- package membership of
/// Cmd152 and the six command units, one BuildCmd152Menu hook in Editor.pas with every menu-building line identical to the base
/// commit, the headless table (ids, owners, hidden unless enabled, 21 rows) built into a fixture copy of the drag-lint root, and
/// every AfterCaption a row names existing in Editor.pas.</summary>
/// <remarks>109 tests, in the runner's order: 21 package checks (7 units x file / .dpk contains / .dproj), 3 Editor.pas checks
/// (one hook, base extraction positive control, lines identical), 1 headless-buildable Cmd152, 1 row count, 6 required ids, 1
/// hidden-unless-enabled, 1 AfterCaption anchors, then the 75 checks of the runner's generated Cmd152Check.dpr (run with
/// --allow-visible, as the runner does while -EnabledIds is not empty). The table is the process-global Cmd152Table of DLTester1,
/// which links the same headless units (Cmd152, Cmd.CheckInit, Cmd.IdxRange, Cmd.FieldRepo); the base Editor.pas comes from
/// `git show` on this worktree. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v152_PLUGFRAME_cmdtable.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V152PlugframeCmdtableTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the runner's sections and the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V152PlugframeCmdtableCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Vcl.Menus,
  DLT.Paths,
  DLT.Process,
  DLT.T5cs4.Common,
  DragLint.Plugin.Cmd152;

const
  CHECKS = 109;
  BASE_REF = 'b8b896811';
  EXACT_COUNT = 24;
  MIN_BASE_LINES = 50;
  GIT_TIMEOUT_MS = 60000;
  PLUG = 'src\delphi-plugin\';
  UNITS: array[0..6] of string = ('DragLint.Plugin.Cmd152', 'DragLint.Plugin.Cmd.CheckInit', 'DragLint.Plugin.Cmd.DisableRule',
    'DragLint.Plugin.Cmd.IdxRange', 'DragLint.Plugin.Cmd.FixMarker', 'DragLint.Plugin.Cmd.FieldRepo', 'DragLint.Plugin.Cmd.ExtractConst');
  REQ_IDS: array[0..5] of string = ('check-init', 'disable-rule', 'extract-constant', 'field-repository', 'fix-marker', 'idx-range');
  REQ_LANES: array[0..5] of string = ('HBIDE', 'DISRULE', 'XCONST', 'TTIDE', 'VSFIX', 'IDXRANGE2');
  ENABLED_IDS: array[0..22] of string = ('field-repository', 'field-repository-02-refresh', 'field-repository-03-orm',
    'field-repository-04-dataservice', 'field-repository-05-memtable', 'field-repository-06-paramarray',
    'field-repository-07-read-dataset', 'field-repository-08-read-form', 'field-repository-09-select-fields',
    'field-repository-10-grid-copy', 'field-repository-11-read-grid', 'field-repository-12-read-all-grids',
    'field-repository-13-write-grid', 'field-repository-14-gen-calc', 'field-repository-15-gen-events',
    'field-repository-16-lookup-source', 'field-repository-17-setup-like', 'field-repository-18-suggest-by-name',
    'field-repository-19-preview-change', 'field-repository-20-field-events', 'field-repository-21-undo-field-events',
    'field-repository-22-suggest-by-domain', 'check-init');
  MENU_LINE = '\bAddWrappedItem\(|\bAddSeparator\(|\bAddSectionHeader\(|\.Caption\s*:=';
  HOOK_FACTORY_LINE = 'Result:= AddWrappedItem(AParent, ACaption, AClick);';
  PROGRESS_FORM_LINE = 'Form.Caption:= ''drag-lint Call Graph'';';
  { 1.69 SHOW-GRAPH: the 6 Show as Graph menu lines (featuregen show-graph), added after the base commit. }
  { CLIIDE-3 (owner 2026-12-15): seven items moved to the Refactor submenu; their lines leave both sides of the compare. Where they are now: area v169renamefix. }
  MOVED_LINE = '\bInvoke(Rename|ConvertFieldToProperty|ExtractMethodMenu|SafeDelete|CreateEnumHelper|HelpersOf|AllowFinding)\b|\bSubRefactor\b';
  { 2.7: the pick list of Go to Definition moved to DragLint.Plugin.Dialogs; its lines are no menu lines and leave both sides. Area v270idefix27 lays it out. }
  PICK_LIST_LINE = '\b(Frm|Lbl|BtnOK|BtnNo)\.Caption\s*:=';
  SHOW_GRAPH_LINE = '\bSubShowGraph\b|\bInvokeExportGraphAsGraph\b';
  { 2.0: the Project Explorer item and the caption of its progress window, added after the base commit. Area v200explide pins the item. }
  EXPLORER_LINE = '\bInvokeProjectExplorer\b|^if ACaption <> '''' then Form\.Caption:= ACaption;$';
  { 2.1 N49: the Find Command... root item, added after the base commit. Area v210n49 pins the item. }
  FIND_COMMAND_LINE = '\bInvokeFindCommand\b';
  { 2.2 G14 / G14B: the Communities... item and the interactive-graph item(s), added after the base commit (on purpose). }
  COMMUNITIES_LINE = '\bInvokeCommunities\b|\bInvokeOpenInteractiveGraph\b|\bInvokeInteractiveGraph\b';
  { 2.8: the drag-lint Callers items, added after the base commit (on purpose). Area v280callview28 pins them. }
  CALLERS_LINE = '\bInvokeCallView\b|\bGCallViewToolWinItem\.Caption\b';
  { 2.8: Rebuild Library Index, added after the base commit (on purpose). Area v280viewer28 pins it. }
  REBUILD_LIBRARY_LINE = '\bInvokeRebuildLibraryIndex\b';
  { 2.9: two items of the Reports menu with their headings; 2.11: the components of the project; 2.14: program start and end. Added after the base commit (on purpose). }
  REPORTS_29_LINE = '\bInvokeProject(Fonts|Maps|Components)\b|\bInvokeProgram(Start|End)\b|\bAddSectionHeader\(SubReports, ''(The forms|The program|Kept by you|For testers)''\)';

procedure Check(pCond: Boolean; const pWhat: string);
begin
  S3Check(pWhat, pCond);
end;

function PlugText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(PLUG + pName));
end;

/// <summary>The runner's ToolsAPI test (H5): the unit names ToolsAPI in a uses clause and has no CONSOLE conditional.</summary>
function IdeOnly(const pUnit: string): Boolean;
begin
  var S: string:= PlugText(pUnit + '.pas');
  Result:= C4Rx(S, '(?m)^\s*ToolsAPI\s*[,;]') and not C4Rx(S, '\{\$IFN?DEF CONSOLE\}');
end;

{ a line that a later lane added to the menu on purpose }
function IsHookLine(const pLine: string): Boolean;
begin
  Result:= (pLine = HOOK_FACTORY_LINE) or (pLine = PROGRESS_FORM_LINE);
  for var Pattern: string in [SHOW_GRAPH_LINE, EXPLORER_LINE, FIND_COMMAND_LINE, COMMUNITIES_LINE, CALLERS_LINE, REBUILD_LIBRARY_LINE, REPORTS_29_LINE] do
    Result:= Result or C4Rx(pLine, Pattern);
end;

function MenuLines(const pText: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pText.Split([#13#10, #10]) do
    if C4Rx(L, MENU_LINE) and not C4Rx(L, MOVED_LINE) and not C4Rx(L, PICK_LIST_LINE) then
    begin
      var T: string:= L.Trim;
      if IsHookLine(T) then
        Continue;
      Result:= Result + [T];
    end;
end;

/// <summary>Sections 1 and 2: package membership; Editor.pas hook and menu lines.</summary>
procedure RunSources;
begin
  var Dpk: string:= PlugText('dclDragLintWizard.dpk');
  var Dproj: string:= PlugText('dclDragLintWizard.dproj');
  for var U: string in UNITS do
  begin
    Check(TFile.Exists(TDLPaths.Repo(PLUG + U + '.pas')), 'missing unit file ' + U + '.pas');
    Check(C4Rx(Dpk, '(?m)^\s*' + TRegEx.Escape(U) + '\s+in\s+''' + TRegEx.Escape(U + '.pas') + ''''), U + ' not in .dpk contains');
    Check(C4Rx(Dproj, '<DCCReference Include="' + TRegEx.Escape(U + '.pas') + '"/>'), U + ' not in .dproj');
  end;
  var Editor: string:= PlugText('DragLint.Plugin.Editor.pas');
  var Hooks: Integer:= TRegEx.Matches(Editor, '(?m)^[^{/\r\n]*\bBuildCmd152Menu\s*\(').Count;
  Check(Hooks = 1, 'Editor.pas has ' + IntToStr(Hooks) + ' BuildCmd152Menu calls, expected 1');
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4plugframe');
  try
    var G:= TDLProcess.Run('cmd.exe', ['/c', 'git', '-C', TDLPaths.RepoRoot, 'show', BASE_REF + ':src/delphi-plugin/DragLint.Plugin.Editor.pas'],
      Fx.Work, GIT_TIMEOUT_MS);
    var Was: TArray<string>:= [];
    if G.ExitCode = 0 then
      Was:= MenuLines(G.StdOut);
    var Cur: TArray<string>:= MenuLines(Editor);
    Check(Length(Was) >= MIN_BASE_LINES, 'menu-line extraction saw only ' + IntToStr(Length(Was)) + ' lines at ' + BASE_REF +
      ' (git exit ' + IntToStr(G.ExitCode) + ')');
    var Same: Boolean:= Length(Was) = Length(Cur);
    var FirstDiff: string:= '';
    for var I: Integer:= 0 to (if Length(Was) < Length(Cur) then Length(Was) else Length(Cur)) - 1 do
      if Was[I] <> Cur[I] then
      begin
        Same:= False;
        FirstDiff:= '<= ' + Was[I] + ' / => ' + Cur[I];
        Break;
      end;
    Check(Same, 'Editor.pas menu-building lines differ from base: ' + FirstDiff + Format(' (%d / %d lines)', [Length(Was), Length(Cur)]));
  finally
    Fx.Free;
  end;
end;

/// <summary>Section 3 (table) and 4 (anchors).</summary>
procedure RunTable;
begin
  Check(not IdeOnly('DragLint.Plugin.Cmd152'), 'Cmd152 itself must build headless (no ToolsAPI)');
  var Rows: TArray<TCmd152Command>:= Cmd152Table;
  Check(Length(Rows) = EXACT_COUNT, Format('table has %d rows, expected %d', [Length(Rows), EXACT_COUNT]));
  for var K: Integer:= Low(REQ_IDS) to High(REQ_IDS) do
  begin
    var Found: Boolean:= False;
    var Owner: string:= '';
    for var R: TCmd152Command in Rows do
      if R.Id = REQ_IDS[K] then
      begin
        Found:= True;
        Owner:= R.OwnerLane;
      end;
    if Found then
      Check(Owner = REQ_LANES[K], REQ_IDS[K] + ' owner ''' + Owner + ''', expected ' + REQ_LANES[K])
    else
    begin
      var InIdeUnit: Boolean:= False;
      for var U: string in UNITS do
        if IdeOnly(U) and PlugText(U + '.pas').Contains('''' + REQ_IDS[K] + '''') then
          InIdeUnit:= True;
      Check(InIdeUnit, 'table lacks ' + REQ_IDS[K]);
    end;
  end;
  var Early: string:= '';
  for var R: TCmd152Command in Rows do
    if R.Visible and not S4Has(ENABLED_IDS, R.Id) then
      Early:= Early + ' ' + R.Id;
  Check(Early = '', 'rows visible before their lane enabled them:' + Early);
  var Editor: string:= PlugText('DragLint.Plugin.Editor.pas');
  var Missing: string:= '';
  for var R: TCmd152Command in Rows do
    if (R.AfterCaption <> '') and not Editor.Contains('''' + R.AfterCaption + '''') then
      Missing:= Missing + ' ' + R.Id;
  Check(Missing = '', 'AfterCaption not found in Editor.pas for:' + Missing);
end;

procedure Sub(pParent: TMenuItem; const pCaption: string; const pItems: array of string);
begin
  var lSub: TMenuItem:= S4AddItem(pParent, pCaption, nil);
  for var s in pItems do S4AddItem(lSub, s, nil);
end;

{ Fixture copy of the drag-lint root as RegisterDragLintMenu has built it when the hook runs. }
function Fixture: TMenuItem;
begin
  Result:= TMenuItem.Create(nil);
  for var s in TArray<string>.Create('Full Compile Sweep', '-', 'Show Structure') do S4AddItem(Result, s, nil);
  Sub(Result, 'Refactor', ['Rename Symbol...', 'Allow a Finding on This Line...']);
  for var s in TArray<string>.Create('drag-lint Options...', '-') do S4AddItem(Result, s, nil);
  Sub(Result, 'Uses && Dependencies', ['Uses Audit -- interface->impl moves + unused...']);
  Sub(Result, 'Reports', ['Forms for testers (CSV)...']);
  Sub(Result, 'Inspect Symbol', ['Class Surface...']);
  Sub(Result, 'Code Quality', ['Run Lint All (Full Report)...', 'Project Structure Rules (god-class, layering...)...']);
  Sub(Result, 'Generate && Export', ['Doc Comment Stub (symbol)...']);
  Sub(Result, 'Convert Components', ['Open Conversion Editor...']);
  Sub(Result, 'Bookmarks', ['Go to Bookmark...']);
  Sub(Result, 'Index && Maintenance', ['Rebuild Index for This Project']);
end;

/// <summary>The generated Cmd152Check.dpr main block (run with --allow-visible), verbatim apart from the console output.</summary>
procedure RunProgram;
var
  lTable: TArray<TCmd152Command>;  // dl:ok local-var-casing@fecf -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lRoot: TMenuItem;  // dl:ok local-var-casing@923f -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  lBefore, lAfter, lFull: string;  // dl:ok local-var-casing@ea76 -- REVIEWED 2026-12-07 DTEST5C: names of the test program kept so the twin diffs against it; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
begin
  try
    lTable:= Cmd152Table;
    for var i:= 1 to High(lTable) do Check(CompareText(lTable[i - 1].Id, lTable[i].Id) < 0, 'table sorted by Id');
    for var c in lTable do Check(Assigned(c.Click) and (c.Caption <> ''), c.Id + ' has caption + click');

    lRoot:= Fixture;
    try
      lBefore:= DumpMenuTree(lRoot, True);
      BuildCmd152Menu(lRoot, lTable, S4AddItem);
      lFull:= DumpMenuTree(lRoot, False);
      for var c in lTable do
        Check(Pos(c.Caption, lFull) > 0, c.Id + ' item present in the full tree');  // dl:ok pos-for-contains@5c26 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      Check(Length(lFull) > Length(lBefore), 'full tree grew');
    finally
      lRoot.Free;
    end;

    { positive control: one row switched on must show, with its submenu }
    if Length(lTable) > 0 then
    begin
      lTable[0].Visible:= True;
      lRoot:= Fixture;
      try
        lBefore:= DumpMenuTree(lRoot, True);
        BuildCmd152Menu(lRoot, lTable, S4AddItem);
        lAfter:= DumpMenuTree(lRoot, True);
        Check(lBefore <> lAfter, 'control: a visible row changes the visible tree');
        Check(Pos(lTable[0].Caption, lAfter) > 0, 'control: the visible row is in the visible tree');  // dl:ok pos-for-contains@4450 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
      finally
        lRoot.Free;
      end;
    end;
    { duplicate ids are refused }
    var lRaised: Boolean:= False;
    try RegisterCmd152(lTable[0]); except on EArgumentException do lRaised:= True; end;
    Check(lRaised, 'duplicate Id refused');
  except
    on E: Exception do
      Check(False, 'EXCEPTION: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT5cs4V152PlugframeCmdtableTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunSources;
    RunTable;
    RunProgram;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V152PlugframeCmdtableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V152PlugframeCmdtableTest.T5cs4V152PlugframeCmdtableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V152PlugframeCmdtableCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V152PlugframeCmdtableTest);

end.
