unit DLT.V210r22.Confirm;

/// <summary>GUI acceptance of the DL Console's writes confirmation (owner ruling Q13, 2026-12-20): the question, Cancel
/// writes nothing, "Always run without asking" skips later questions and survives a restart, the Options menu revokes it;
/// plus UTF-8 engine output.</summary>
/// <remarks>The console is launched and driven through window messages (DLT.GuiDriver). Category v210r22.</remarks>

interface

uses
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
end;

procedure TDLTV210R22ConfirmTest.Always_SkipsTheQuestion;
var
  App: TDLGuiApp;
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
end;

procedure TDLTV210R22ConfirmTest.Always_CancelRemembersNothing;
var
  App: TDLGuiApp;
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
end;

procedure TDLTV210R22ConfirmTest.Always_SurvivesRestart;
var
  App: TDLGuiApp;
  State: string;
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
end;

procedure TDLTV210R22ConfirmTest.Revoke_RestoresTheQuestion;
var
  App: TDLGuiApp;
  State: string;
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
end;

procedure TDLTV210R22ConfirmTest.Output_Utf8ShowsNonAscii;
var
  App: TDLGuiApp;
  Db: string;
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
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R22ConfirmTest);

end.
