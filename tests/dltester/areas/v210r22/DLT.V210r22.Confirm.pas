unit DLT.V210r22.Confirm;

/// <summary>GUI acceptance of the DL Console's writes confirmation (owner ruling Q13, 2026-12-20): the question, Cancel
/// writes nothing, "Always run without asking" skips later questions and survives a restart, the Options menu revokes it;
/// plus UTF-8 engine output.</summary>
/// <remarks>The console is launched and driven through window messages (DLT.GuiDriver). Tests that open a dialog or a menu run on a
/// private desktop: Cancel is the default button, so a key the user typed meanwhile could answer the question. Category v210r22.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v210r22')]
  TDLTV210R22ConfirmTest = class
  strict private
    FWork: string;
    FExe: string;
    function Scratch(const pFile: string): string;
    function ApplyLine: string;
    class procedure OnOwnDesktop(const pBody: TProc); static;
  public
    /// <summary>Builds the console; makes a scratch folder with a blank in its name.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The question reads "This command changes files. Run?", has Run and Cancel and an unticked
    /// "Always run without asking"; Cancel writes nothing and starts nothing.</summary>
    [Test] procedure Dialog_AsksAndCancelWritesNothing;
    /// <summary>Ticking "Always run without asking" and Run: it runs, the next writing command does not ask, the
    /// Options item shows the ask is off.</summary>
    [Test] procedure Always_SkipsTheQuestion;
    /// <summary>Cancel with the box ticked remembers nothing.</summary>
    [Test] procedure Always_CancelRemembersNothing;
    /// <summary>The permanent yes is in the state file and holds after a restart.</summary>
    [Test] procedure Always_SurvivesRestart;
    /// <summary>The Options item revokes the permanent yes: the question comes back; revoke persists.</summary>
    [Test] procedure Revoke_RestoresTheQuestion;
    /// <summary>--output-encoding utf8 shows non-ASCII engine text; the default shows a replacement.</summary>
    [Test] procedure Output_Utf8ShowsNonAscii;
    /// <summary>Enter on the highlighted item of the Options drop-down runs it, as a mouse click and the item's letter do;
    /// Esc runs nothing. The menu is opened by Alt+O and by the mouse.</summary>
    /// <param name="pTheme">The --theme value: the style of that theme draws the menu.</param>
    /// <remarks>Runs on a private desktop: no real key press, nothing on the user's screen.</remarks>
    [Test]
    [TestCase('light', 'light')]
    [TestCase('dark', 'dark')]
    procedure Menu_EnterRunsTheHighlightedItem(const pTheme: string);
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  DLT.OwnStation,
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
  LETTER_OPTIONS = 'o';
  E_ACUTE = #$00E9;
  TARGET_TEXT = 'unit uNope;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;

function TDLTV210R22ConfirmTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

{ A writing command against a file the test can compare afterwards. }
function TDLTV210R22ConfirmTest.ApplyLine: string;
begin
  Result := 'drag-lint lint --in "' + Scratch('nope.pas') + '" --fix --apply';
end;

{ DUnitX counts assertions per thread, and the body runs on another one: the last line asserts on this thread. }
class procedure TDLTV210R22ConfirmTest.OnOwnDesktop(const pBody: TProc);
var
  Finished: Boolean;
begin
  Finished := False;
  TDLGuiApp.OnPrivateDesktop(
    procedure
    begin
      pBody();
      Finished := True;
    end);
  Assert.IsTrue(Finished, 'every step ran');
end;

procedure TDLTV210R22ConfirmTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FWork := TPath.Combine(TDLTemp.NewTestDir('V210R22Confirm', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  TFile.WriteAllText(Scratch('nope.pas'), TARGET_TEXT);
end;

procedure TDLTV210R22ConfirmTest.Dialog_AsksAndCancelWritesNothing;
var
  App: TDLGuiApp;
begin
  OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question appears; status: ' + App.Text('lblStatus'));
        Assert.AreEqual('This command changes files. Run?', App.Text('lblConfirmIntro'));
        Assert.AreEqual('Run', App.Text('btnConfirmRun'));
        Assert.AreEqual('Cancel', App.Text('btnConfirmCancel'));
        Assert.AreEqual('Always run without asking', App.Text('chkConfirmAlways'));
        Assert.IsFalse(App.IsChecked('chkConfirmAlways'), 'unticked by default');
        Assert.IsTrue(App.IsDefaultButton('btnConfirmCancel'), 'Cancel is the default button');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
        Assert.AreEqual(0, App.ChildCount, 'nothing started');
        Assert.AreEqual('', App.Text('memOutput'));
        Assert.AreEqual(TARGET_TEXT, TFile.ReadAllText(Scratch('nope.pas')), 'the file is untouched');
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'still asking');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R22ConfirmTest.Always_SkipsTheQuestion;
var
  App: TDLGuiApp;
begin
  OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('chkConfirmAlways'), 'the question appears');
        App.Click('chkConfirmAlways');
        Assert.IsTrue(App.IsChecked('chkConfirmAlways'));
        App.Click('btnConfirmRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), 'it ran (1): ' + App.Text('lblStatus'));
        Assert.IsFalse(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'the Options item shows: not asking');
        { positive control: the second writing command starts at once; no question window }
        App.SetText('edtCommand', ApplyLine + ' --json');
        App.Click('btnRun');
        Assert.IsFalse(App.HasControl('btnConfirmRun'), 'no question the second time');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), 'it ran: ' + App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R22ConfirmTest.Always_CancelRemembersNothing;
var
  App: TDLGuiApp;
begin
  OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('chkConfirmAlways'), 'the question appears');
        App.Click('chkConfirmAlways');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'a cancelled ticked box is no yes');
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'it asks again');
        App.Click('btnConfirmCancel');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R22ConfirmTest.Always_SurvivesRestart;
var
  App: TDLGuiApp;
  State: string;
begin
  OnOwnDesktop(
    procedure
    begin
      State := Scratch('state-keep.json');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('chkConfirmAlways'), 'the question appears');
        App.Click('chkConfirmAlways');
        App.Click('btnConfirmRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), App.Text('lblStatus'));
      finally
        App.Free;
      end;
      Assert.IsTrue(TFile.ReadAllText(State).Contains('"alwaysRunWrites":true'), 'in the state file: ' + TFile.ReadAllText(State));
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        Assert.IsFalse(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'remembered after the restart');
        App.SetText('edtCommand', ApplyLine);
        App.Click('btnRun');
        Assert.IsFalse(App.HasControl('btnConfirmRun'), 'no question');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R22ConfirmTest.Revoke_RestoresTheQuestion;
var
  App: TDLGuiApp;
  State: string;
begin
  OnOwnDesktop(
    procedure
    begin
      State := Scratch('state-revoke.json');
      TFile.WriteAllText(State, '{"alwaysRunWrites":true}');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        Assert.IsFalse(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'starts as "not asking"');
        App.MenuClick(MENU_OPTIONS, ITEM_ASK);
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'revoked');
        App.SetText('edtCommand', ApplyLine);
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question is back; status: ' + App.Text('lblStatus'));
        App.Click('btnConfirmCancel');
      finally
        App.Free;
      end;
      Assert.IsFalse(TFile.ReadAllText(State).Contains('"alwaysRunWrites":true'), 'the revoke is saved: ' + TFile.ReadAllText(State));
    end);
end;

procedure TDLTV210R22ConfirmTest.Output_Utf8ShowsNonAscii;
var
  App: TDLGuiApp;
  Db: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Db := Scratch('caf' + E_ACUTE + '.sqlite');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        { the engine echoes the missing database path; the default output is ASCII }
        App.SetText('edtCommand', 'drag-lint query --name Foo --db "' + Db + '"');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), App.Text('lblStatus'));
        Assert.IsFalse(App.Text('memOutput').Contains(E_ACUTE), 'positive control: ASCII mode has no accent: ' + App.Text('memOutput'));
        App.SetText('edtCommand', 'drag-lint query --name Foo --db "' + Db + '" --output-encoding utf8');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('memOutput', 'caf' + E_ACUTE), 'UTF-8 shown: ' + App.Text('memOutput'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R22ConfirmTest.Menu_EnterRunsTheHighlightedItem(const pTheme: string);
begin
  TDLOwnStation.RequireInteractive('the keyboard focus: a menu opens by its letter only in the active window');
  OnOwnDesktop(
    procedure
    var
      App: TDLGuiApp;
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--theme', pTheme]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'starts asking');
        { negative control: Esc on the same highlighted item closes the menu and runs nothing }
        Assert.IsTrue(App.MenuOpenByLetter(MENU_OPTIONS, LETTER_OPTIONS), 'Alt+O opens it, first item highlighted');
        App.MenuKey(VK_ESCAPE);
        Assert.IsTrue(App.WaitMenuClosed, 'Esc closes it');
        App.MenuKey(VK_ESCAPE);  { leaves the menu bar }
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'Esc ran nothing');
        { control: the mouse }
        Assert.IsTrue(App.MenuOpenByMouse, 'the mouse opens it');
        App.MenuMouseClick(ITEM_ASK);
        Assert.IsTrue(App.WaitMenuChecked(MENU_OPTIONS, ITEM_ASK, False), 'the click ran the item');
        Assert.IsTrue(App.WaitMenuClosed, 'closed after the click');
        { Enter, menu opened by the keyboard }
        Assert.IsTrue(App.MenuOpenByLetter(MENU_OPTIONS, LETTER_OPTIONS), 'Alt+O again');
        App.MenuKey(VK_RETURN);
        Assert.IsTrue(App.WaitMenuChecked(MENU_OPTIONS, ITEM_ASK, True), 'Enter ran the item (Alt+O)');
        Assert.IsTrue(App.WaitMenuClosed, 'closed after Enter');
        { Enter, menu opened by the mouse }
        Assert.IsTrue(App.MenuOpenByMouse, 'the mouse opens it again');
        App.MenuKey(VK_DOWN);
        Assert.IsTrue(App.WaitMenuHighlight(MENU_OPTIONS, ITEM_ASK), 'Down highlights the first item');
        App.MenuKey(VK_RETURN);
        Assert.IsTrue(App.WaitMenuChecked(MENU_OPTIONS, ITEM_ASK, False), 'Enter ran the item (mouse)');
        Assert.IsTrue(App.WaitMenuClosed, 'closed after Enter (mouse)');
        { the item's own letter }
        Assert.IsTrue(App.MenuOpenByLetter(MENU_OPTIONS, LETTER_OPTIONS), 'Alt+O, then A');
        App.MenuKey(Ord('A'));
        Assert.IsTrue(App.WaitMenuChecked(MENU_OPTIONS, ITEM_ASK, True), 'the letter ran the item');
        Assert.IsTrue(App.WaitMenuClosed, 'closed after the letter');
        { Enter on the second item: the Settings page opens }
        Assert.IsFalse(App.Shown('tsSettings'), 'the Settings page is not open yet');
        Assert.IsTrue(App.MenuOpenByLetter(MENU_OPTIONS, LETTER_OPTIONS), 'Alt+O, then Down');
        App.MenuKey(VK_DOWN);
        Assert.IsTrue(App.WaitMenuHighlight(MENU_OPTIONS, ITEM_SETTINGS), 'Down highlights Settings');
        App.MenuKey(VK_RETURN);
        Assert.IsTrue(App.WaitMenuClosed, 'closed after Enter on Settings');
        Assert.IsTrue(App.WaitShown('tsSettings'), 'Enter opened the Settings page');
        Assert.IsTrue(App.MenuChecked(MENU_OPTIONS, ITEM_ASK), 'and left the other item alone');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R22ConfirmTest);

end.
