unit DLT.V210r19.SettingsGui;

/// <summary>GUI acceptance of the DL Console Settings tab (R19, owner ruling Q13): the tab holds the plugin's option
/// pages and the console's "ask before a command that changes files" switch; a permanent yes is revocable there and the
/// Options menu item follows.</summary>
/// <remarks>The console is launched and driven through window messages (DLT.GuiDriver); the controls are read, not the
/// code. The tests never press "Save plugin settings", so the owner's plugin settings stay as they are. Category v210r19.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v210r19')]
  TDLTV210R19SettingsGuiTest = class
  strict private
    FWork: string;
    FExe: string;
    function Scratch(const pFile: string): string;
    function ApplyLine: string;
  public
    /// <summary>Builds the console; makes a scratch folder with a blank in its name.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Options > Settings shows the tab with the four plugin pages, the Save and Reload buttons and the ask switch ticked.</summary>
    [Test] procedure Tab_HoldsPluginPagesAndAskSwitch;
    /// <summary>Two consoles at once and a console started again each build the Settings tab: no "Component named DLPageFrame already exists", no dialog left on the desktop.</summary>
    [Test] procedure Tab_TwoConsolesAndRestart;
    /// <summary>A permanent yes from the state file shows as an unticked switch; ticking it brings the question back
    /// and clears the state file; the Options item follows both ways.</summary>
    [Test] procedure Revoke_FromTheSettingsTab;
    /// <summary>Unticking the switch in the tab is the permanent yes: no question, state file says so, menu item unticked.</summary>
    [Test] procedure Untick_IsThePermanentYes;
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
  MIN_COMMANDS = 200;
  MENU_OPTIONS = 0;
  ITEM_ASK = 0;
  ITEM_SETTINGS = 1;
  TARGET_TEXT = 'unit uNope;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;

function TDLTV210R19SettingsGuiTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

function TDLTV210R19SettingsGuiTest.ApplyLine: string;
begin
  Result := 'drag-lint lint --in "' + Scratch('nope.pas') + '" --fix --apply';
end;

procedure TDLTV210R19SettingsGuiTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FWork := TPath.Combine(TDLTemp.NewTestDir('V210R19Settings', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  TFile.WriteAllText(Scratch('nope.pas'), TARGET_TEXT);
end;

procedure TDLTV210R19SettingsGuiTest.Tab_HoldsPluginPagesAndAskSwitch;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        App.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
        Assert.IsTrue(App.WaitControl('btnSettingsSave'), 'Save button');
        Assert.IsTrue(App.HasControl('btnSettingsRevert'), 'Reload button');
        Assert.AreEqual('Save plugin settings', App.Text('btnSettingsSave'));
        Assert.IsTrue(App.HasControl('frmGeneralSettings'), 'General page');
        Assert.IsTrue(App.HasControl('frmIndexerSettings'), 'Indexer page');
        Assert.IsTrue(App.HasControl('frmLinterSettings'), 'Linter page');
        Assert.IsTrue(App.HasControl('frmEditorSettings'), 'Editor page');
        Assert.AreEqual('Ask before a command that changes files', App.Text('chkAskBeforeWrites'));
        Assert.IsTrue(App.IsChecked('chkAskBeforeWrites'), 'asks by default');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R19SettingsGuiTest.Tab_TwoConsolesAndRestart;
var
  A, B: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      A := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        B := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
        try
          A.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
          B.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
          Assert.IsTrue(A.WaitControl('frmEditorSettings'), 'first console, Editor page');
          Assert.IsTrue(B.WaitControl('frmEditorSettings'), 'second console, Editor page');
          Assert.IsTrue(A.Responds and B.Responds, 'no modal error box blocks either console');
        finally
          B.Free;
        end;
      finally
        A.Free;
      end;
      A := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        A.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
        Assert.IsTrue(A.WaitControl('frmGeneralSettings'), 'restarted console, General page');
        Assert.IsTrue(A.Responds, 'no modal error box');
      finally
        A.Free;
      end;
    end);
end;

procedure TDLTV210R19SettingsGuiTest.Revoke_FromTheSettingsTab;
var
  App: TDLGuiApp;
  State: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      State := Scratch('state-revoke.json');
      TFile.WriteAllText(State, '{"alwaysRunWrites":true}');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
        Assert.IsTrue(App.WaitControl('chkAskBeforeWrites'));
        Assert.IsFalse(App.IsChecked('chkAskBeforeWrites'), 'the tab shows the permanent yes');
        Assert.IsFalse(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'and so does the menu');
        App.Click('chkAskBeforeWrites');
        Assert.IsTrue(App.IsChecked('chkAskBeforeWrites'));
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'the menu item follows the tab');
        Assert.IsFalse(TFile.ReadAllText(State).Contains('"alwaysRunWrites":true'), 'revoked in the state file: ' + TFile.ReadAllText(State));
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question is back; status: ' + App.Text('lblStatus'));
        App.Click('btnConfirmCancel');
        Assert.AreEqual(TARGET_TEXT, TFile.ReadAllText(Scratch('nope.pas')), 'the file is untouched');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R19SettingsGuiTest.Untick_IsThePermanentYes;
var
  App: TDLGuiApp;
  State: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      State := Scratch('state-untick.json');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.MenuClick(MENU_OPTIONS, ITEM_SETTINGS);
        Assert.IsTrue(App.WaitControl('chkAskBeforeWrites'));
        Assert.IsTrue(App.IsChecked('chkAskBeforeWrites'), 'asking first (positive control)');
        App.Click('chkAskBeforeWrites');
        Assert.IsFalse(App.IsChecked('chkAskBeforeWrites'));
        Assert.IsFalse(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'the menu item follows the tab');
        Assert.IsTrue(TFile.ReadAllText(State).Contains('"alwaysRunWrites":true'), 'state file: ' + TFile.ReadAllText(State));
        App.SetText('edtCommand', ApplyLine);
        App.Click('btnRun');
        Assert.IsFalse(App.HasControl('btnConfirmRun'), 'no question');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R19SettingsGuiTest);

end.
