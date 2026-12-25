unit DLT.T4e8.PluginHelpLine;

/// <summary>Twin of run_plugin_help_line.ps1: pins the pure half of the IDE help line (help-root URL rules, HelpRoot settings,
/// ShowInfoInline default, the offline feature list, the locator order, the matcher / display text / caption-to-id, F1 on the
/// dock, queue task lines) through HelpLineHarness.dpr (dcc64 -CC -DDRAGLINT_TEST_REGROOT, run with the harness folder and a
/// scratch folder), plus the W / Q7 / Q8 source-text pins on the plugin units.</summary>
/// <remarks>FIXDCC: build through TT4e8.BuildRun (gated, scratch). Without rsvars.bat the tests pass with a SKIP text. An
/// expected-empty value fails when the harness never printed the key (PowerShell: $null -ceq ''). 1 build + 1 completion +
/// 84 harness value checks + L0 + W1..W11 + Q7 + Q8 = 100 checks -> 100 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_plugin_help_line.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8PluginHelpLineTest = class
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
    procedure TT4e8PluginHelpLineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

type
  /// <summary>One value check: runner name, harness key, wanted value ('@key' = the wanted value is the harness value of key).</summary>
  TEq = record
    N, K, W: string;
  end;

const
  TAIL_LINES = 4;
  SITE = 'https://www.delphi-rag-lint.com';
  CYC = 'cycles-report:0|uses-cycle-fix:1|structure-tree:2|call-graph-cyc:3|db-compact:3';
  C_BUILD = 'HelpLineHarness.dpr builds (Win64)';
  C_DONE = 'harness ran to completion';
  C_L0 = 'L0 the locator expectations were printed';
  EQS: array[0..83] of TEq = (
    (N: 'U1 web root: <root>/help/dl/features/<id>/'; K: 'url.web'; W: SITE + '/help/dl/features/ask/'),
    (N: 'U2 a trailing slash on the root gives the same URL'; K: 'url.webslash'; W: SITE + '/help/dl/features/ask/'),
    (N: 'U3 file: root appends index.html (rendered tree)'; K: 'url.file'; W: 'file:///C:/dl-help/help/dl/features/ask/index.html'),
    (N: 'U4 a plain folder root is a file: root'; K: 'url.folder'; W: 'file:///C:/dl-help/help/dl/features/ask/index.html'),
    (N: 'U5 no id -> the all-features page'; K: 'url.noid'; W: SITE + '/help/dl/'),
    (N: 'U6 normalise: folder -> file:///C:/dl-help'; K: 'norm.folder'; W: 'file:///C:/dl-help'),
    (N: 'U7 normalise: empty -> the default root'; K: 'norm.empty'; W: SITE),
    (N: 'U8 normalise: blanks -> the default root'; K: 'norm.blank'; W: SITE),
    (N: 'U9 normalise: trailing slashes stripped'; K: 'norm.webslash'; W: SITE),
    (N: 'U10 normalise: backslashes in a file: URL become /'; K: 'norm.filebs'; W: 'file:///C:/dl-help'),
    (N: 'U11 normalise: an http root keeps its path prefix'; K: 'norm.prefix'; W: 'http://intranet/docs'),
    (N: 'U12 all features, web'; K: 'all.web'; W: SITE + '/help/dl/'),
    (N: 'U13 all features, file'; K: 'all.file'; W: 'file:///C:/dl-help/help/dl/index.html'),
    (N: 'U14 menu tree, web'; K: 'ide.web'; W: SITE + '/help/dl/ide/'),
    (N: 'U15 menu tree, file'; K: 'ide.file'; W: 'file:///C:/dl-help/help/dl/ide/index.html'),
    (N: 'U18 file: root -> its local folder'; K: 'folder.file'; W: 'C:\dl-help'),  // dl:ok hardcoded-absolute-path@4f67 -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
    (N: 'U19 web root -> no local folder'; K: 'folder.web'; W: ''),
    (N: 'U20 DL_DEFAULT_HELP_ROOT is the website'; K: 'default.const'; W: SITE),
    (N: 'S1 DefaultSettings.HelpRoot = the default root'; K: 'settings.default'; W: SITE),
    (N: 'S2 a folder is saved normalised and loads back'; K: 'settings.folder'; W: 'file:///C:/dl-help'),
    (N: 'S3 empty on disk reads as the default'; K: 'settings.empty'; W: SITE),
    (N: 'N1 DefaultSettings.ShowInfoInline is True'; K: 'info.default'; W: 'True'),
    (N: 'N2 a saved 0 still wins: the user stays OFF'; K: 'info.saved_off'; W: 'False'),
    (N: 'N3 no stored value (fresh install) -> ON'; K: 'info.fresh'; W: 'True'),
    (N: 'I1 LoadFromFile succeeds on the fixture'; K: 'index.load'; W: 'True'),
    (N: 'I2 six rows'; K: 'index.count'; W: '6'),
    (N: 'I3 Loaded is True'; K: 'index.loaded'; W: 'True'),
    (N: 'I4 a row with two menus keeps both, in order'; K: 'index.r1.menus';
      W: 'drag-lint > Uses & Deps > Circular > Fix...|drag-lint > Refactor > Fix...'),
    (N: 'I5 an absent verb reads as empty'; K: 'index.r1.verb'; W: ''),
    (N: 'I6 verb + file read'; K: 'index.r0.verb'; W: 'cycles'),
    (N: 'I7 file field read'; K: 'index.r0.file'; W: 'features/cycles-report.md'),
    (N: 'I8 a row without menus has an empty array'; K: 'index.r3.menus'; W: '0'),
    (N: 'I9 ... and without context too'; K: 'index.r3.context'; W: '0'),
    (N: 'I10 context paths read'; K: 'index.r2.context'; W: 'Code Editor > drag-lint > Recycle Cache'),
    (N: 'I11 malformed JSON: LoadFromFile returns False'; K: 'bad.load'; W: 'False'),
    (N: 'I12 ... Loaded False'; K: 'bad.loaded'; W: 'False'),
    (N: 'I13 ... zero rows'; K: 'bad.count'; W: '0'),
    (N: 'I14 ... LastError non-empty'; K: 'bad.error'; W: 'True'),
    (N: 'I15 a missing file: False, no exception'; K: 'missing.load'; W: 'False'),
    (N: 'I16 unchanged file: no reload'; K: 'reload.same'; W: 'False'),
    (N: 'I17 changed size/mtime: reloaded'; K: 'reload.changed'; W: 'True'),
    (N: 'I18 ... with the new rows'; K: 'reload.count'; W: '1'),
    (N: 'L1 engine dir first'; K: 'loc.engine'; W: '@loc.engine.want'),
    (N: 'L2 then the file: help root'; K: 'loc.file'; W: '@loc.file.want'),
    (N: 'L3 a web root is skipped -> the dev tree'; K: 'loc.webroot'; W: '@loc.dev.want'),
    (N: 'L4 no engine dir -> the dev tree'; K: 'loc.noengine'; W: '@loc.dev.want'),
    (N: 'L5 none exists -> empty'; K: 'loc.none'; W: ''),
    (N: 'M1 empty query -> no hits'; K: 'match.empty'; W: '0'),
    (N: 'M2 blank query -> no hits'; K: 'match.blank'; W: '0'),
    (N: 'M3 rank: title prefix < title contains < caption < id/verb; ties by title'; K: 'match.cyc'; W: CYC),
    (N: 'M4 case-insensitive and trimmed'; K: 'match.CYC'; W: CYC),
    (N: 'M5 the summary is never searched'; K: 'match.summary'; W: ''),
    (N: 'M6 a title-only row matches on its title'; K: 'match.title'; W: 'about-box:0'),
    (N: 'M7 at most 12 hits'; K: 'match.cap'; W: '12'),
    (N: 'M8 display: title - menu path'; K: 'display.menu'; W: 'Cycles Report - drag-lint > Reports > Circular Uses Report...'),
    (N: 'M9 display: several menus -> the shortest'; K: 'display.shortest'; W: 'Uses Cycle Fix - drag-lint > Refactor > Fix...'),
    (N: 'M10 display: no menu -> the context path'; K: 'display.context'; W: 'Structure Tree - Code Editor > drag-lint > Recycle Cache'),
    (N: 'M11 display: neither -> the title'; K: 'display.title'; W: 'About drag-lint'),
    (N: 'M12 display: verb only -> CLI: drag-lint <verb>'; K: 'display.cli'; W: 'Database Compaction - CLI: drag-lint recycle'),
    (N: 'M13 a hit carries its display text'; K: 'match.cyc.display0'; W: 'Cycles Report - drag-lint > Reports > Circular Uses Report...'),
    (N: 'M14 caption -> the id whose menu path ends with it'; K: 'caption.fix'; W: 'uses-cycle-fix'),
    (N: 'M15 accelerator & ignored'; K: 'caption.amp'; W: 'uses-cycle-fix'),
    (N: 'M16 caption of a single-menu row'; K: 'caption.graph'; W: 'call-graph-cyc'),
    (N: 'M17 a context path counts too'; K: 'caption.context'; W: 'structure-tree'),
    (N: 'M18 unknown caption -> empty'; K: 'caption.none'; W: ''),
    (N: 'M19 an inner segment is not a caption'; K: 'caption.inner'; W: ''),
    (N: 'M20 resolve: an id in the loaded list -> its page'; K: 'resolve.known'; W: SITE + '/help/dl/features/call-graph-cyc/'),
    (N: 'M21 resolve: an id NOT in the loaded list -> all features'; K: 'resolve.unknown'; W: SITE + '/help/dl/'),
    (N: 'M22 resolve: no list loaded -> the page, unchecked'; K: 'resolve.nolist'; W: SITE + '/help/dl/features/no-such-id/'),
    (N: 'M23 resolve: nil list -> the page, unchecked'; K: 'resolve.nil'; W: SITE + '/help/dl/features/no-such-id/'),
    (N: 'F1 a tab caption that is a menu caption resolves through the list'; K: 'tab.caption'; W: 'call-graph-cyc'),
    (N: 'F2 Structure -> show-structure (fallback table)'; K: 'tab.table'; W: 'show-structure'),
    (N: 'F3 a VCL && caption -> uses-deps-tab'; K: 'tab.amp'; W: 'uses-deps-tab'),
    (N: 'F4 no list: Call Graph -> call-graph-butterfly'; K: 'tab.nolist'; W: 'call-graph-butterfly'),
    (N: 'F5 Search (no grep) -> symbol-search'; K: 'tab.search'; W: 'symbol-search'),
    (N: 'F6 Find Usages -> find-usages'; K: 'tab.usages'; W: 'find-usages'),
    (N: 'F7 Lint Options -> drag-lint-project-rules'; K: 'tab.lint'; W: 'drag-lint-project-rules'),
    (N: 'F8 unknown tab -> the drag-lint tool-window entry'; K: 'tab.unknown'; W: 'drag-lint'),
    (N: 'Q1 depth 0 -> no lines (the strip stays as today)'; K: 'queue.d0'; W: '0'),
    (N: 'Q2 depth 1 -> Now (pct + phase) + Next'; K: 'queue.d1'; W: 'Now: Index project - 45%  uMain.pas|Next: Lint all'),
    (N: 'Q3 depth 3 -> Now + Next + Then + Then'; K: 'queue.d3'; W: 'Now: Index project - 45%|Next: Lint all|Then: Forms CSV|Then: Reindex lib'),
    (N: 'Q4 depth 5 -> ... + "+ 2 more waiting"'; K: 'queue.d5';
      W: 'Now: Index project - 45%|Next: Lint all|Then: Forms CSV|Then: Reindex lib|+ 2 more waiting'),
    (N: 'Q5 percent -1 -> "Now: <title> ..."'; K: 'queue.indet'; W: 'Now: Index project ...|Next: Lint all'),
    (N: 'Q6 nothing running yet -> no Now line'; K: 'queue.idle'; W: 'Next: Lint all'));
  NEW_UNITS: array[0..3] of string = ('DragLint.Plugin.HelpIndex', 'DragLint.Plugin.Help', 'DragLint.Plugin.HelpLine',
    'DragLint.Plugin.QueueText');
  WIRING: array[0..12] of string = (
    'W1 the GitHub-wiki constant is gone (spec 3.1)',
    'W2 both existing Help items open their registry ids',
    'W3 Help > "Help on a feature..." and "All features (web)" exist',
    'W4 the registry-surfaced captions carry no "(wiki)" suffix and match the registry surfaces',
    'W5 the help line is created after the status strip, before the pages',
    'W6 the four new units are in the .dpk contains and the .dproj (HOWTO rule 4)',
    'W7 Options > General: HelpRoot loads and saves through DLNormaliseHelpRoot',
    'W8 the Test button opens the all-features page of the root as typed',
    'W9 the strip renders DLQueueLines and grows by lines * line height (0 lines = one row, as before)',
    'W10 F1: the dock form''s OnKeyDown is chained from HandleInitTimer (no application hook)',
    'W11 F1 opens DLHelpIdForDockTab(active tab caption); the frame also answers WM_HELP; the hook is undone in Destroy',
    'Q7 every QueueDepth write is the one in SyncPendingLocked (paired with PendingTitles)',
    'Q8 StatesEqual compares PendingTitles');

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_DONE];
  for var E: TEq in EQS do
    Result:= Result + [E.N];
  Result:= Result + [C_L0];
  for var W: string in WIRING do
    Result:= Result + [W];
end;

function Src(const pDir, pName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(pDir, pName));
end;

procedure RecordWiring(pRec: TC4Rec; const pPlugin: string);
begin
  var Ed: string:= Src(pPlugin, 'DragLint.Plugin.Editor.pas');
  var Df: string:= Src(pPlugin, 'DragLint.Plugin.DockForm.pas');
  var Dpk: string:= Src(pPlugin, 'dclDragLintWizard.dpk');
  var Dproj: string:= Src(pPlugin, 'dclDragLintWizard.dproj');
  pRec.Add(WIRING[0], not Ed.Contains('DL_WIKI_BASE_URL'));
  pRec.Add(WIRING[1], Ed.Contains('DLOpenHelp(''ide-menu-reference'')') and Ed.Contains('DLOpenHelp(''effect-summary-legend'')'));
  pRec.Add(WIRING[2], Ed.Contains('AddWrappedItem(SubHelp, ''Help on a feature...'', InvokeHelpOnFeature)') and
    Ed.Contains('AddWrappedItem(SubHelp, ''All features (web)'', InvokeHelpAllFeatures)'));
  pRec.Add(WIRING[3], Ed.Contains('''IDE Menu Reference''') and Ed.Contains('''Effect Summary Legend''') and
    not Ed.Contains('Reference (wiki)') and not Ed.Contains('Legend (wiki)'));
  var Ctor: string:= TRegEx.Match(Df, 'constructor TDragLintDockFrame\.Create[\s\S]*?end; // constructor').Value;
  var ISb: Integer:= Ctor.IndexOf('TDragLintStatusBar.Create');
  var IHl: Integer:= Ctor.IndexOf('TDLHelpLine.Create');
  var IPg: Integer:= Ctor.IndexOf('TPageControl.Create');
  pRec.Add(WIRING[4], (ISb >= 0) and (IHl > ISb) and (IPg > IHl), Format('sb=%d hl=%d pages=%d', [ISb, IHl, IPg]));
  var Missing: string:= '';
  for var U: string in NEW_UNITS do
    if not Dpk.Contains(U + ' in ''' + U + '.pas''') or not Dproj.Contains('<DCCReference Include="' + U + '.pas"/>') then
      Missing:= Missing + U + ', ';
  pRec.Add(WIRING[5], Missing = '', 'missing: ' + Missing);
  var Of_: string:= Src(pPlugin, 'DragLint.Plugin.OptionsFrames.pas');
  pRec.Add(WIRING[6], Of_.Contains('FEdHelpRoot         .Text   := DLNormaliseHelpRoot(FSettings.HelpRoot);') and
    Of_.Contains('ASettings.HelpRoot             := DLNormaliseHelpRoot(FEdHelpRoot.Text);'));
  pRec.Add(WIRING[7], Of_.Contains('DLOpenHelpUrl(DLHelpAllUrl(DLNormaliseHelpRoot(FEdHelpRoot.Text)));'));
  var Sbw: string:= Src(pPlugin, 'DragLint.Plugin.StatusBar.pas');
  var Atl: string:= TRegEx.Match(Sbw, 'procedure TDragLintStatusBar\.ApplyTaskLines[\s\S]*?\r?\nend;').Value;
  pRec.Add(WIRING[8], Atl.Contains('DLQueueLines(AState)') and Atl.Contains('ScaleValue(STRIP_ROW_HEIGHT) + Length(Lines) *') and
    Sbw.Contains('ApplyTaskLines(AState);'));
  var Init: string:= TRegEx.Match(Df, 'procedure TDragLintDockFrame\.HandleInitTimer[\s\S]*?end; // procedure').Value;
  pRec.Add(WIRING[9], Init.Contains('HookDockFormKeys;') and Df.Contains('FPrevFormKeyDown(Sender, Key, Shift)') and
    not Df.Contains('Application.OnMessage') and not Df.Contains('SetWindowsHookEx'));
  pRec.Add(WIRING[10], Df.Contains('DLOpenHelp(DLHelpIdForDockTab(Caption, DLSharedHelpIndex.Entries));') and
    Df.Contains('message WM_HELP;') and
    TRegEx.Match(Df, 'destructor TDragLintDockFrame\.Destroy[\s\S]*?end;').Value.Contains('UnhookDockFormKeys;'));
  var Jq: string:= Src(pPlugin, 'DragLint.Plugin.JobQueue.pas');
  var DepthWrites: Integer:= TRegEx.Matches(Jq, 'FState\.QueueDepth\s*:=').Count;
  pRec.Add(WIRING[11], (DepthWrites = 1) and C4Rx(Jq, 'SetLength\(FState\.PendingTitles') and
    C4Rx(Jq, 'FState\.PendingTitles\[I\]\s*:='), 'QueueDepth writes: ' + DepthWrites.ToString);
  pRec.Add(WIRING[12], C4Rx(TRegEx.Match(Src(pPlugin, 'DragLint.Plugin.StatusBar.pas'),
    'function TDragLintStatusBar\.StatesEqual[\s\S]*?end;').Value, 'PendingTitles'));
end;

procedure RecordChecks(pRec: TC4Rec; const pOut, pPlugin: string);
begin
  var Kv: TDictionary<string, string>:= TT4e8.KeyValues(pOut, False);
  try
    pRec.Add(C_DONE, C4Rx(pOut, '(?m)^DONE'), pOut);
    var Got: string;
    for var E: TEq in EQS do
    begin
      var Want: string:= E.W;
      var HaveWant: Boolean:= True;
      if Want.StartsWith('@') then
        HaveWant:= Kv.TryGetValue(Want.Substring(1), Want);
      var Have: Boolean:= Kv.TryGetValue(E.K, Got);
      pRec.Add(E.N, HaveWant and Have and (Got = Want), 'want: ' + Want + ' | got: ' + (if Have then Got else '<absent>'));
    end;
    var A: string;
    var B: string;
    pRec.Add(C_L0, Kv.TryGetValue('loc.engine.want', A) and (A <> '') and Kv.TryGetValue('loc.dev.want', B) and (B <> ''));
  finally
    Kv.Free;
  end;
  RecordWiring(pRec, pPlugin);
end;

procedure TDLT4e8PluginHelpLineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8helpline');
  try
    try
      var B, R: TDLProcResult;
      var Plugin: string:= TDLPaths.Repo('src\delphi-plugin');
      var HarnessDir: string:= TDLPaths.Repo('tests\autotest\fixtures\helpline');
      var Scratch: string:= Fx.P('scratch');
      TDirectory.CreateDirectory(Scratch);
      var Ok: Boolean:= TT4e8.BuildRun(Fx, HarnessDir, 'HelpLineHarness.dpr',
        '-CC -DDRAGLINT_TEST_REGROOT -U"' + Plugin + ';' + TDLPaths.Repo('src\core') + '"', False, [HarnessDir, Scratch], B, R);
      FRec.Add(C_BUILD, Ok, TT4e8.Tail(B.StdOut, TAIL_LINES));
      if not Ok then  // dl:ok negated-condition-with-else@aa3a -- REVIEWED 2026-12-08 DTEST4E-LINT: test branch order mirrors the runner
        TT4e8.NotReached(FRec, Ids, FRec.Count, 'harness did not build')
      else
        RecordChecks(FRec, R.Both, Plugin);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8PluginHelpLineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8PluginHelpLineTest.TT4e8PluginHelpLineCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8PluginHelpLineCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8PluginHelpLineTest);

end.
