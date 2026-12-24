unit DLT.V210n49b.ConsoleSearch;

/// <summary>GUI acceptance of the command search box of dl-console.exe: the program is built and LAUNCHED, the box is
/// typed into and the result tree is read back.</summary>
/// <remarks>The console runs from a catalogue written here (--commands: three verbs, one IDE menu item, two groups), and
/// once from the catalogue beside the engine as the positive control. Controls: edtSearch, trvSearchResults,
/// trvCommands, edtCommand, lblStatus. Ctrl+K is not driven: the driver cannot set the Ctrl key state of the program, so
/// that hotkey is an owner step. Category v210n49b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console and its search box.</summary>
  [TestFixture]
  [Category('v210n49b')]
  TDLTV210n49bConsoleSearchTest = class
  strict private
    FExe: string;
    FCommands: string;
  public
    /// <summary>Builds the console and writes the small catalogue.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>An empty box shows no results; typing fills the tree; clearing it empties the tree again.</summary>
    [Test] procedure Gui_TypeAheadFillsAndClears;
    /// <summary>Initials and a wildcard find the verb; a word that matches nothing gives an empty tree.</summary>
    [Test] procedure Gui_InitialsWildcardNone;
    /// <summary>A group word returns the group node with all its rows, verbs and the IDE menu item.</summary>
    [Test] procedure Gui_GroupHitIsATree;
    /// <summary>Enter in the box runs the best hit: its command is picked in the list, the box empties.</summary>
    [Test] procedure Gui_EnterPicksVerb;
    /// <summary>A leaf chosen in the result tree and Enter there picks that command.</summary>
    [Test] procedure Gui_EnterInTreePicksLeaf;
    /// <summary>A menu row is IDE only: the status says so and no command is picked.</summary>
    [Test] procedure Gui_MenuRowIsIdeOnly;
    /// <summary>Esc clears the box and its results.</summary>
    [Test] procedure Gui_EscClears;
    /// <summary>Positive control: the catalogue beside the engine finds a real verb by its initials.</summary>
    [Test] procedure Gui_RealCatalogueFindsVerb;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver;

const
  BUILD_MS = 300000;
  MIN_GROUP_NODES = 4;
  CATALOGUE =
    '{"groups":[{"id":"query","title":"Query and navigation","order":1},'
    + '{"id":"refactor","title":"Refactoring and code generation","order":2}],'
    + '"verbs":[{"verb":"query find-callers","group":"Query and navigation","groupId":"query",'
    + '"usage":"query find-callers --name <X>","summary":"who calls X","entry":"q1","about":"callers"},'
    + '{"verb":"refactor rename","group":"Refactoring and code generation","groupId":"refactor",'
    + '"usage":"refactor rename --name <X>","summary":"rename","entry":"r1","about":"rename"},'
    + '{"verb":"refactor extract-method","group":"Refactoring and code generation","groupId":"refactor",'
    + '"usage":"refactor extract-method --name <X>","summary":"extract","entry":"r2","about":"extract"}],'
    + '"menus":[{"path":"drag-lint > Refactor > Rename Symbol...","group":"Refactoring and code generation",'
    + '"groupId":"refactor","entry":"r1","about":"rename"}]}';

procedure TDLTV210n49bConsoleSearchTest.SetupFixture;
var
  lRun: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  lRun := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, lRun.ExitCode, lRun.Both);
  FCommands := TPath.Combine(TDLTemp.NewTestDir('V210n49bConsoleSearch', 'fixture'), 'console-commands.json');
  TFile.WriteAllText(FCommands, CATALOGUE, TEncoding.UTF8);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_TypeAheadFillsAndClears;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        Assert.AreEqual(0, lApp.TreeCount('trvSearchResults'), 'empty box, no results');
        lApp.SetText('edtSearch', 'rename');
        Assert.IsTrue(lApp.WaitTreeCount('trvSearchResults', 1), 'results while typing');
        lApp.SetText('edtSearch', '');
        Assert.AreEqual(0, lApp.TreeCount('trvSearchResults'), 'cleared box, no results');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_InitialsWildcardNone;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'fc');
        lApp.SelectTreeItem('trvSearchResults', 'query find-callers');
        lApp.SetText('edtSearch', '*qu*ca*');
        lApp.SelectTreeItem('trvSearchResults', 'query find-callers');
        lApp.SetText('edtSearch', 'zzzzqq');
        Assert.AreEqual(0, lApp.TreeCount('trvSearchResults'), 'nothing matches');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_GroupHitIsATree;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'refactoring');
        { the group node + its 3 rows (2 verbs and the menu item) }
        Assert.IsTrue(lApp.WaitTreeCount('trvSearchResults', MIN_GROUP_NODES), 'group with all its rows');
        lApp.SelectTreeItem('trvSearchResults', 'Rename Symbol');
        lApp.SelectTreeItem('trvSearchResults', 'refactor extract-method');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_EnterPicksVerb;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'qfc');
        lApp.PressKey('edtSearch', VK_RETURN);
        Assert.IsTrue(lApp.WaitText('edtCommand', 'query find-callers'), 'picked: ' + lApp.Text('edtCommand'));
        Assert.AreEqual('', lApp.Text('edtSearch'), 'the box empties');
        Assert.AreEqual(0, lApp.TreeCount('trvSearchResults'), 'the results go away');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_EnterInTreePicksLeaf;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'refactoring');
        Assert.IsTrue(lApp.WaitTreeCount('trvSearchResults', MIN_GROUP_NODES), 'group');
        lApp.SelectTreeItem('trvSearchResults', 'refactor extract-method');
        lApp.PressKey('trvSearchResults', VK_RETURN);
        Assert.IsTrue(lApp.WaitText('edtCommand', 'refactor extract-method'), 'picked: ' + lApp.Text('edtCommand'));
        Assert.AreEqual('', lApp.Text('edtSearch'), 'the box empties');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_MenuRowIsIdeOnly;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'rename symbol');
        lApp.SelectTreeItem('trvSearchResults', 'Rename Symbol');
        lApp.PressKey('trvSearchResults', VK_RETURN);
        Assert.IsTrue(lApp.WaitText('lblStatus', 'IDE only'), lApp.Text('lblStatus'));
        Assert.AreEqual('', lApp.Text('edtCommand'), 'no command is picked');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_EscClears;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--commands', FCommands]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 2), 'list');
        lApp.SetText('edtSearch', 'rename');
        Assert.IsTrue(lApp.WaitTreeCount('trvSearchResults', 1), 'results');
        lApp.PressKey('edtSearch', VK_ESCAPE);
        Assert.AreEqual('', lApp.Text('edtSearch'), 'Esc empties the box');
        Assert.AreEqual(0, lApp.TreeCount('trvSearchResults'), 'and its results');
      finally
        lApp.Free;
      end;
    end);
end;

procedure TDLTV210n49bConsoleSearchTest.Gui_RealCatalogueFindsVerb;
var
  lApp: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      lApp := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(lApp.WaitTreeCount('trvCommands', 200), 'list');  // dl:ok large-magic-number@7883 -- REVIEWED 2026-12-24 SELFLZ26: least number of commands the console must list
        lApp.SetText('edtSearch', 'qfc');
        Assert.IsTrue(lApp.WaitTreeCount('trvSearchResults', 1), 'initials hit on the real catalogue');
        lApp.SelectTreeItem('trvSearchResults', 'query find-callers');
      finally
        lApp.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210n49bConsoleSearchTest);

end.
