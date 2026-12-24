unit DLT.V220r20gui.McpTab;

/// <summary>GUI acceptance of the MCP tools tab: the console is LAUNCHED and driven through window messages, the answers
/// are read from its controls.</summary>
/// <remarks>The tab starts the engine's MCP server (drag-lint serve), lists its tools, shows the form of the chosen tool
/// and the answer of a call; Stop ends the server. Engine: TDLPaths.EngineExe. Category v220r20gui.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console, MCP tab.</summary>
  [TestFixture]
  [Category('v220r20gui')]
  TDLTV220r20guiMcpTabTest = class
  strict private
    FWork: string;
    FProject: string;
    FExe: string;
    function Scratch(const pFile: string): string;
  public
    /// <summary>Builds the console and a small indexed project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Before Start only Start is on; Start lists the tools and turns Stop on.</summary>
    [Test] procedure Gui_McpStartListsTools;
    /// <summary>Picking find_symbol shows its form; Call tool shows the answer naming the symbol.</summary>
    [Test] procedure Gui_McpCallShowsAnswer;
    /// <summary>Stop ends the server: the list empties and Call tool goes off.</summary>
    [Test] procedure Gui_McpStopEndsServer;
    /// <summary>With a command form on the Commands tab and a tool form on the MCP tab, each field is found by its own
    /// name (Commands prm--*, MCP mcp--*); typing in one leaves the other.</summary>
    [Test] procedure Gui_McpFieldNamesDoNotClashWithCommands;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver;

const
  BUILD_MS = 300000;
  DB_FILE = 'Small.sqlite';
  MIN_TOOLS = 10;
  FIND_SYMBOL = 'find_symbol';
  SYMBOL = 'SmallHello';
  CMD_VALUE = 'FromCommands';
  MIN_COMMANDS = 200;

function TDLTV220r20guiMcpTabTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV220r20guiMcpTabTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FWork := TPath.Combine(TDLTemp.NewTestDir('V220r20gui', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  FProject := Scratch('Small.dpr');
  TFile.WriteAllText(FProject, 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'procedure SmallHello;'#13#10
    + 'implementation'#13#10'procedure SmallHello;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProject, '--db', Scratch('_D-RAG\' + DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLTV220r20guiMcpTabTest.Gui_McpStartListsTools;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('lblStatus'));
        Assert.IsTrue(App.HasControl('lstMcpTools'), 'the MCP tab exists');
        Assert.IsTrue(App.Enabled('btnMcpStart'), 'Start is on');
        Assert.IsFalse(App.Enabled('btnMcpCall'), 'Call is off before Start');
        Assert.IsFalse(App.Enabled('btnMcpStop'), 'Stop is off before Start');
        App.Click('btnMcpStart');
        Assert.IsTrue(App.WaitListCount('lstMcpTools', MIN_TOOLS), App.Text('lblMcpState'));
        Assert.IsTrue(App.WaitText('lblMcpState', ' tools'), App.Text('lblMcpState'));
        Assert.IsFalse(App.Enabled('btnMcpStart'), 'Start is off while the server runs');
        Assert.IsTrue(App.Enabled('btnMcpStop'), 'Stop is on');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV220r20guiMcpTabTest.Gui_McpCallShowsAnswer;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('lblStatus'));
        App.Click('btnMcpStart');
        Assert.IsTrue(App.WaitListCount('lstMcpTools', MIN_TOOLS), App.Text('lblMcpState'));
        Assert.IsTrue(App.WaitText('lblMcpState', ' tools'), App.Text('lblMcpState'));
        App.SelectItem('lstMcpTools', FIND_SYMBOL);
        Assert.IsTrue(App.WaitControl('mcp--name'), 'the form of the tool is drawn: ' + App.Text('lblMcpState'));
        Assert.IsTrue(App.Enabled('btnMcpCall'), 'Call is on once a tool is picked');
        App.SetText('mcp--name', SYMBOL);
        App.Click('btnMcpCall');
        Assert.IsTrue(App.WaitText('memMcpResult', SYMBOL), App.Text('lblMcpState') + #13#10 + App.Text('memMcpResult'));
        Assert.IsTrue(App.WaitText('lblMcpState', 'call done'), App.Text('lblMcpState'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV220r20guiMcpTabTest.Gui_McpStopEndsServer;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('lblStatus'));
        App.Click('btnMcpStart');
        Assert.IsTrue(App.WaitListCount('lstMcpTools', MIN_TOOLS), App.Text('lblMcpState'));
        Assert.IsTrue(App.WaitText('lblMcpState', ' tools'), App.Text('lblMcpState'));
        App.Click('btnMcpStop');
        Assert.AreEqual(0, App.ListCount('lstMcpTools'), 'the list is empty');
        Assert.IsFalse(App.Enabled('btnMcpCall'), 'Call is off');
        Assert.IsTrue(App.Enabled('btnMcpStart'), 'Start is on again');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV220r20guiMcpTabTest.Gui_McpFieldNamesDoNotClashWithCommands;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        App.SelectTreeItem('trvCommands', 'query --name');
        App.SetText('prm--name', CMD_VALUE);
        App.Click('btnMcpStart');
        Assert.IsTrue(App.WaitListCount('lstMcpTools', MIN_TOOLS), App.Text('lblMcpState'));
        Assert.IsTrue(App.WaitText('lblMcpState', ' tools'), App.Text('lblMcpState'));
        App.SelectItem('lstMcpTools', FIND_SYMBOL);
        Assert.IsTrue(App.WaitControl('mcp--name'), 'the tool form field has its own name: ' + App.Text('lblMcpState'));
        App.SetText('mcp--name', SYMBOL);
        Assert.AreEqual(SYMBOL, App.Text('mcp--name'), 'MCP field');
        Assert.AreEqual(CMD_VALUE, App.Text('prm--name'), 'the Commands field kept its own text');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV220r20guiMcpTabTest);

end.
