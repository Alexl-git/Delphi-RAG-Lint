unit DLT.V290SavedMap29.Window;

/// <summary>A map that grows by clicking: in the DL Console and in the window of the plugin; the page in a browser; the command
/// a click means.</summary>
/// <remarks>Category v290savedmap29. CodeMapHarness.dpr runs DragLint.Plugin.CodeMaps. The pages run in the real viewer (WebView2) on a
/// desktop of its own; after each click the data of the page is read, not its message. What only RAD Studio can show: the menu
/// entry itself and the editor that opens.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver,
  DLT.V270Fonts27.PageClick,
  DLT.V290SavedMap29.Common;

type
  /// <summary>Clicks in the pages about maps.</summary>
  [TestFixture]
  [Category('v290savedmap29')]
  TDLV290CodeMapWindowTest = class
  strict private
    FMaps: TCodeMapFx;
    FView, FHarness, FBuildText: string;
    FApp: TDLGuiApp;
    function Browser: string;
    procedure InWindow(const pExe: string; const pArgs: TArray<string>; const pBody: TProc);
    procedure WithPage(const pBody: TProc<TDLPageClick>);
    function Read(const pExpression: string): string;
    procedure WaitPage(const pExpression, pExpected: string);
    procedure ClickPage(const pText: string);
    procedure ClickNode(const pName: string; const pEvent: string = 'click');
    procedure GrowAndSave;
    procedure InHarness(const pTheme: string; const pBody: TProc);
  public
    /// <summary>Compiles the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Writes the project with a map of two nodes and an own copy of the viewer.</summary>
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>DL Console: the list, the map, Show callers puts three on it, one is removed, Save: four nodes in the file.</summary>
    [Test] procedure Gui_ConsoleGrowsAMap;
    /// <summary>The same in the window of the plugin.</summary>
    [Test] procedure Gui_PluginGrowsAMap;
    /// <summary>Group, note, a refused name, a double click, the menu by its kind, a new map, Save as and back to the list; dark.</summary>
    [Test] procedure Gui_PluginOtherSteps;
    /// <summary>In a browser the page has no menus and says that it is read only.</summary>
    [Test] procedure Browser_IsReadOnly;
    /// <summary>Which command a click means, and which clicks mean none.</summary>
    [Test] procedure Clicks_BecomeCommands;
    /// <summary>What draws the page again: never the step itself; after save-as the new map.</summary>
    [Test] procedure Refresh_RepeatsNoStep;
    /// <summary>The message of the page; one without a step is not valid.</summary>
    [Test] procedure Bridge_Message;
    /// <summary>The menu entry stands under Reports and calls the page; the units are in the package.</summary>
    [Test] procedure MenuEntry;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp,
  DRagLint.CodeMap.Steps,
  DragLint.Plugin.ChartHost;

const
  AREA = 'V290SavedMap29';
  FIXTURES = 'tests\dltester\areas\v290savedmap29\fixtures';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS = 'CodeMapHarness';
  WAIT_MS = 90000;
  STEP_MS = 200;
  BROWSER_MS = 60000;
  TAIL_LINES = 15;
  LIGHT = 'light';
  DARK = 'dark';
  CALLS_UNIT = 'unit UCalls;'#10'interface'#10'procedure Target;'#10'procedure A1;'#10'procedure A2;'#10'procedure A3;'#10'implementation'#10 +
    'procedure Target;'#10'begin'#10'end;'#10'procedure A1;'#10'begin'#10'  Target;'#10'end;'#10'procedure A2;'#10'begin'#10'  Target;'#10'end;'#10 +
    'procedure A3;'#10'begin'#10'  Target;'#10'end;'#10'end.'#10;
  NODES = 'JSON.parse(document.getElementById("codemap-data").textContent).nodes.map(n=>n.name).join("|")';
  MARK = 'document.getElementById("mark").textContent';
  TITLE = 'document.querySelector("h1").textContent';

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Deadline: UInt64:= GetTickCount64 + WAIT_MS;
  repeat
    if pCondition() then Exit(True);
    TThread.Sleep(STEP_MS);
  until GetTickCount64 > Deadline;
  Result:= False;
end;

procedure TDLV290CodeMapWindowTest.SetupFixture;
begin
  FHarness:= '';
  if not TT4eDcc.Available then Exit;
  var Work: string:= TDLTemp.NewTestDir(AREA, 'harness');
  var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
  var Units: string:= Plug;
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not SameText(Dir, Plug) and not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then Units:= Units + ';' + Dir;
  var Built: TDLProcResult:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'copy /y "' + TDLPaths.Repo('src\common\DRagLint.UI.Dpi.res') + '" "' + Work + '\' + HARNESS + '.res" >nul',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -R"' + Work + '" -E"' + Work +
    '" -N0"' + Work + '" ' + HARNESS + '.dpr']);
  FBuildText:= TT4e9.Tail(Built.StdOut, TAIL_LINES);
  if TT4e9.BuildOk(Built) then FHarness:= TPath.Combine(Work, HARNESS + '.exe');
end;

procedure TDLV290CodeMapWindowTest.Setup;
begin
  FMaps:= TCodeMapFx.Create('savedmap29w');
  FMaps.Fx.Put('src\UCalls.pas', CALLS_UNIT);
  FMaps.Fx.Put('src\p.dpr', 'program p;'#10'uses'#10'  UBase in ''UBase.pas'','#10'  UCalls in ''UCalls.pas'';'#10'begin'#10'end.'#10);
  FMaps.Reindex;
  FMaps.Done(['new', 'orders']);
  FMaps.Done(['add', 'orders', 'UCalls.Target', 'UBase.TStore']);
  FView:= FMaps.Fx.P('view\drag-lint-view.exe');
end;

procedure TDLV290CodeMapWindowTest.TearDown;
begin
  FreeAndNil(FMaps);
end;

function TDLV290CodeMapWindowTest.Browser: string;
begin
  Result:= FMaps.Fx.P('browser');
end;

procedure TDLV290CodeMapWindowTest.InWindow(const pExe: string; const pArgs: TArray<string>; const pBody: TProc);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView, True);
  var Loader: string:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)), True);
  TDLPageClick.PrepareBrowser(Browser);
  try
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        FApp:= TDLGuiApp.Create(pExe, pArgs);
        try
          pBody();
        finally
          FreeAndNil(FApp);
        end;
      end);
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

procedure TDLV290CodeMapWindowTest.InHarness(const pTheme: string; const pBody: TProc);
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.AreNotEqual('', FHarness, FBuildText);
  InWindow(FHarness, [TDLPaths.EngineExe, FView, FMaps.Db, pTheme],
    procedure
    begin
      FApp.Click('btnMaps');
      pBody();
    end);
end;

{ A new connection each time: a step loads a new page. }
procedure TDLV290CodeMapWindowTest.WithPage(const pBody: TProc<TDLPageClick>);
begin
  var Page: TDLPageClick:= nil;
  Assert.IsTrue(WaitFor(
    function: Boolean
    begin
      try
        Page:= TDLPageClick.Create(Browser);
      except  // dl:ok bare-except -- the browser is not listening yet, the wait asks again
        Page:= nil;
      end;
      Result:= Page <> nil;
    end), 'the browser listens');
  try
    pBody(Page);
  finally
    Page.Free;
  end;
end;

function TDLV290CodeMapWindowTest.Read(const pExpression: string): string;
begin
  var Answer: string:= '';
  WithPage(procedure(pPage: TDLPageClick) begin Answer:= pPage.Read(pExpression); end);
  Result:= Answer;
end;

procedure TDLV290CodeMapWindowTest.WaitPage(const pExpression, pExpected: string);
begin
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= Read(pExpression) = pExpected; end),
    Format('%s: wanted "%s", got "%s"; the page says "%s"', [pExpression, pExpected, Read(pExpression), Read('document.getElementById("said").textContent')]));
end;

procedure TDLV290CodeMapWindowTest.ClickPage(const pText: string);
begin
  WithPage(procedure(pPage: TDLPageClick) begin Assert.IsTrue(pPage.Click(pText), pText); end);
end;

procedure TDLV290CodeMapWindowTest.ClickNode(const pName, pEvent: string);
begin
  Assert.AreEqual('done', Read(Format('(()=>{const g=[...document.querySelectorAll(".node")].find(x=>x.querySelector("title").textContent==="%s");if(!g)return "none";' +
    'g.dispatchEvent(new MouseEvent("%s",{bubbles:true}));return "done";})()', [pName, pEvent])), pName);
end;

{ From the list of the maps to the saved map. }
procedure TDLV290CodeMapWindowTest.GrowAndSave;
begin
  WaitPage(TITLE, 'Maps of the project');
  ClickPage('orders');
  WaitPage(TITLE, 'Map orders');
  Assert.AreEqual('UBase.TStore|UCalls.Target', Read(NODES));
  Assert.AreEqual('saved', Read(MARK));
  ClickNode('UCalls.Target');
  ClickPage('Show callers');
  WaitPage(NODES, 'UBase.TStore|UCalls.A1|UCalls.A2|UCalls.A3|UCalls.Target');
  Assert.AreEqual('unsaved changes', Read(MARK));
  Assert.AreEqual('UBase.TStore|UCalls.Target', FMaps.Nodes('orders'), 'not saved yet');
  ClickNode('UCalls.A2');
  ClickPage('Remove from the map');
  WaitPage(NODES, 'UBase.TStore|UCalls.A1|UCalls.A3|UCalls.Target');
  ClickPage('Save');
  WaitPage(MARK, 'saved');
  Assert.AreEqual('UBase.TStore|UCalls.A1|UCalls.A3|UCalls.Target', FMaps.Nodes('orders'));
end;

procedure TDLV290CodeMapWindowTest.Gui_ConsoleGrowsAMap;
begin
  InWindow(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', FMaps.Fx.P('state.json'), '--project', FMaps.Fx.P('src\p.dpr'), '--view-host', FView],
    procedure
    begin
      Assert.IsTrue(FApp.WaitText('lblStatus', 'project opened'), FApp.Text('lblStatus'));
      FApp.SelectCombo('cboChartQuestion', 'Project: Maps');
      FApp.Click('btnChartShow');
      GrowAndSave;
      ClickNode('UCalls.A1');
      ClickPage('Remove from the map');
      WaitPage(NODES, 'UBase.TStore|UCalls.A3|UCalls.Target');
      Assert.IsTrue(FApp.WaitText('lblStatus', 'shown: '), FApp.Text('lblStatus'));
      FApp.Click('btnChartRefresh');
      Assert.IsTrue(FApp.WaitText('edtChartCommand', '--do open'), FApp.Text('edtChartCommand'));
      WaitPage('document.getElementById("said").textContent', '');
      Assert.AreEqual('UBase.TStore|UCalls.A3|UCalls.Target', Read(NODES), 'Refresh removes nothing more');
    end);
end;

procedure TDLV290CodeMapWindowTest.Gui_PluginGrowsAMap;
begin
  InHarness(LIGHT,
    procedure
    begin
      GrowAndSave;
      Assert.AreEqual('rgb(246, 247, 249)', Read('getComputedStyle(document.body).backgroundColor'), 'the light theme');
    end);
end;

procedure TDLV290CodeMapWindowTest.Gui_PluginOtherSteps;
begin
  InHarness(DARK,
    procedure
    begin
      WaitPage(TITLE, 'Maps of the project');
      Assert.AreEqual('rgb(14, 19, 25)', Read('getComputedStyle(document.body).backgroundColor'), 'the dark theme');
      Assert.AreEqual('false', Read('String(document.getElementById("readonly").checkVisibility())'), 'here the page can be changed');
      Read('document.getElementById("newmap").value="second"');
      ClickPage('New map');
      WaitPage(TITLE, 'Map second');
      Read('document.getElementById("addname").value="UOrders.TOrder.Sav"');
      ClickPage('Add to the map');
      WaitPage('document.getElementById("said").className', 'bad');
      Assert.Contains(Read('document.getElementById("said").textContent'), 'Nearest: UOrders.TOrder.Save');
      Read('document.getElementById("addname").value="UOrders.TOrder"');
      ClickPage('Add to the map');
      WaitPage(NODES, 'UOrders.TOrder');
      ClickNode('UOrders.TOrder', 'dblclick');
      Assert.IsTrue(FApp.WaitText('edtOpened', 'UOrders.pas:6'), FApp.Text('edtOpened'));
      ClickNode('UOrders.TOrder');
      Assert.AreEqual('true', Read('String(document.querySelector("[data-step=ancestors]").checkVisibility())'), 'a class has ancestors');
      ClickPage('Show fields');
      WaitPage(NODES, 'UOrders.TOrder|UOrders.TOrder.FStore|UOrders.TOrder.FTotal');
      ClickNode('UOrders.TOrder.FTotal');
      Assert.AreEqual('false', Read('String(document.querySelector("[data-step=ancestors]").checkVisibility())'), 'a field has none');
      Read('document.getElementById("group").value="money \"q\""');
      ClickPage('Put in group');
      WaitPage('JSON.parse(document.getElementById("codemap-data").textContent).nodes[2].group', 'money ''q''');
      ClickNode('UOrders.TOrder.FTotal');
      Read('document.getElementById("note").value="the sum"');
      ClickPage('Set note');
      WaitPage('JSON.parse(document.getElementById("codemap-data").textContent).nodes[2].note', 'the sum');
      Read('document.getElementById("newname").value="third map"');
      ClickPage('Save as');
      WaitPage(TITLE, 'Map third map');
      Assert.AreEqual('', FMaps.Nodes('second'), 'the map it came from');
      Assert.AreEqual('UOrders.TOrder|UOrders.TOrder.FStore|UOrders.TOrder.FTotal', FMaps.Nodes('third map'));
      ClickNode('UOrders.TOrder.FStore');
      ClickPage('Remove from the map');
      WaitPage(NODES, 'UOrders.TOrder|UOrders.TOrder.FTotal');
      ClickPage('Discard changes');
      Assert.AreEqual('unsaved changes', Read(MARK), 'the first click only asks');
      ClickPage('Discard them?');
      WaitPage(NODES, 'UOrders.TOrder|UOrders.TOrder.FStore|UOrders.TOrder.FTotal');
      ClickPage('All maps');
      WaitPage('document.querySelectorAll("button.open").length+""', '3');
    end);
end;

procedure TDLV290CodeMapWindowTest.Browser_IsReadOnly;
begin
  var Edge: string:= '';
  for var Root: string in ['ProgramFiles(x86)', 'ProgramFiles'] do
    if (Edge = '') and TFile.Exists(TPath.Combine(GetEnvironmentVariable(Root), 'Microsoft\Edge\Application\msedge.exe')) then
      Edge:= TPath.Combine(GetEnvironmentVariable(Root), 'Microsoft\Edge\Application\msedge.exe');
  if Edge = '' then Assert.Pass('SKIP: no Microsoft Edge');
  FMaps.Done(['edit', 'orders', '--do', 'open', '--output', FMaps.Fx.P('page.html')]);
  FMaps.Done(['list', '--html', '--output', FMaps.Fx.P('list.html')]);
  for var Name: string in ['page', 'list'] do
  begin
    var Ran: TDLProcResult:= TDLProcess.Run(Edge, ['--headless=new', '--disable-gpu', '--no-first-run', '--user-data-dir=' + FMaps.Fx.P('edge'), '--dump-dom',
      'file:///' + FMaps.Fx.P(Name + '.html').Replace('\', '/')], '', BROWSER_MS);
    Assert.Contains(Ran.StdOut, 'This page is read only here', Name);
    Assert.Contains(Ran.StdOut, '<div id="bar" hidden="">', Name + ': no buttons');
    Assert.DoesNotContain(Ran.StdOut, 'class="live"', Name);
    Assert.DoesNotContain(Ran.StdOut, 'tabindex="0"', Name);
    Assert.IsFalse(Ran.StdOut.Contains('id="readonly" hidden'), Name + ': the notice is shown');
  end;
end;

function Words(const pText: string): TArray<string>;
begin
  Result:= pText.Split([' ']);
end;

procedure TDLV290CodeMapWindowTest.Clicks_BecomeCommands;

  function Command(const pDrawn, pMap, pStep, pName, pText: string): string;
  begin
    Result:= string.Join(' ', CodeMapCommand(Words(pDrawn), TCodeMapClick.Create(pMap, pStep, pName, pText)));
  end;

const
  MAP_PAGE = 'codemap edit orders --do open --output C:\t\p.html --db C:\x\_D-RAG\p.sqlite';
  LIST_PAGE = 'codemap list --html --output C:\t\l.html --project C:\x\p.dproj';
begin
  Assert.AreEqual('codemap edit orders U.TA.B(Integer) --do callers --db C:\x\_D-RAG\p.sqlite', Command(MAP_PAGE, 'orders', 'callers', 'U.TA.B(Integer)', ''));
  Assert.AreEqual('codemap edit orders U --do group --text g --db C:\x\_D-RAG\p.sqlite', Command(MAP_PAGE, 'orders', 'group', 'U', 'g'));
  Assert.AreEqual('codemap edit orders U --do note --text ''x'' --db C:\x\_D-RAG\p.sqlite', Command(MAP_PAGE, 'orders', 'note', 'U', '"x"'), 'ParamStr has no double quote');
  Assert.AreEqual('codemap edit orders --do save --db C:\x\_D-RAG\p.sqlite', Command(MAP_PAGE, 'orders', 'save', '', ''));
  Assert.AreEqual('codemap list --html --db C:\x\_D-RAG\p.sqlite', Command(MAP_PAGE, 'orders', 'list', '', ''));
  Assert.AreEqual('codemap edit other --do open --project C:\x\p.dproj', Command(LIST_PAGE, '', 'open', 'other', ''));
  Assert.AreEqual('', Command(MAP_PAGE, 'other', 'save', '', ''), 'an old page of another map');
  Assert.AreEqual('', Command(MAP_PAGE, 'orders', 'delete', '', ''), 'no such step');
  Assert.AreEqual('', Command(MAP_PAGE, 'orders', 'add', '--db', ''), 'a name is no flag');
  Assert.AreEqual('', Command(MAP_PAGE, 'orders', 'group', 'U', '--apply'), 'a text is no flag');
  Assert.AreEqual('', Command(LIST_PAGE, '', 'save', '', ''), 'the list has no map to save');
  Assert.AreEqual('', Command('font-report --html --project C:\x\p.dproj', '', 'open', 'm', ''), 'a page of another verb');
  Assert.AreEqual('', Command('', '', 'open', 'm', ''), 'no page');
end;

procedure TDLV290CodeMapWindowTest.Refresh_RepeatsNoStep;

  function Shown(const pRan: string; pExit: Integer): string;
  begin
    Result:= string.Join(' ', CodeMapShown(Words(pRan), pExit));
  end;

begin
  Assert.AreEqual('codemap edit m --do open --db d', Shown('codemap edit m U --do remove --db d --output p', 0));
  Assert.AreEqual('codemap edit n --do open --db d', Shown('codemap edit m --do save-as --text n --db d', 0));
  Assert.AreEqual('codemap edit m --do open --db d', Shown('codemap edit m --do save-as --text n --db d', 1), 'refused');
  Assert.AreEqual('codemap list --html --db d', Shown('codemap list --html --output p --db d', 0));
  Assert.AreNotEqual(CodeMapPageFile(Words('codemap edit m --do open')), CodeMapPageFile(Words('codemap edit n --do open')), 'a page per map');
  Assert.AreEqual('map team', CodeMapPageTitle(Words('codemap edit C:\x\team.dlmap.json --do open')));
end;

procedure TDLV290CodeMapWindowTest.Bridge_Message;
var
  Event: TChartEvent;
begin
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"codemap","map":"orders","step":"group","name":"U.TA","text":"a \"b\""}', Event));
  Assert.AreEqual(Ord(cekCodeMap), Ord(Event.Kind));
  Assert.AreEqual('orders/group/U.TA/a "b"', string.Join('/', [Event.Map, Event.Step, Event.Node, Event.Text]));
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"codemap","map":"orders"}', Event), 'no step');
  Assert.IsFalse(DecodeChartEvent('{"v":2,"kind":"codemap","map":"orders","step":"save"}', Event), 'another version');
end;

procedure TDLV290CodeMapWindowTest.MenuEntry;
begin
  Assert.Contains(TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Editor.pas')), 'AddWrappedItem(SubReports, ''Maps of the project'', InvokeProjectMaps)');
  for var UnitName: string in ['DragLint.Plugin.CodeMaps.pas', 'DragLint.Plugin.CodeMapsIde.pas', 'DRagLint.CodeMap.Steps.pas'] do
    for var Project: string in ['dclDragLintWizard.dpk', 'dclDragLintWizard.dproj'] do
      Assert.Contains(TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\' + Project)), UnitName, Project);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290CodeMapWindowTest);

end.
