unit DLT.V170console.Gui;

/// <summary>GUI acceptance of dl-console.exe: the program is built, LAUNCHED and driven through window messages, and
/// the answers are read from its controls.</summary>
/// <remarks>The console is started minimized without activation, so a run does not take the owner's focus. Controls
/// are found by the window property 'dl:&lt;name&gt;' that <c>--test-names</c> sets. Engine: TDLPaths.EngineExe.
/// Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleGuiTest = class
  strict private
    FWork: string;
    FProject: string;
    FExe: string;
    function Scratch(const pFile: string): string;
  public
    /// <summary>Builds the console and a small indexed project in a folder with a blank.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>The exe carries its manifest: themed controls, hint texts in empty boxes, sharp text on every screen.</summary>
    [Test] procedure Exe_HasManifest;
    /// <summary>The exe carries version info (CompanyName, FileDescription, ProductName) and its FileVersion and
    /// ProductVersion are DRAGLINT_VERSION: the .res is the one build\make_console_res.ps1 wrote, not msbuild's own.</summary>
    [Test] procedure Exe_HasVersionInfo;
    /// <summary>Opening a project fills the database box, and the command list comes from the engine.</summary>
    [Test] procedure Gui_ProjectFillsDbAndList;
    /// <summary>Picking a command shows its fields; the command line follows them; Run shows answer and exit code.</summary>
    [Test] procedure Gui_FormRunShowsAnswer;
    /// <summary>The window answers while a long run works; Cancel ends the engine.</summary>
    [Test] procedure Gui_CancelEndsEngine;
    /// <summary>Closing the window during a run leaves no engine behind.</summary>
    [Test] procedure Gui_CloseEndsEngine;
    /// <summary>Without an engine the window names the path tried and Run stays off.</summary>
    [Test] procedure Gui_EngineMissing;
    /// <summary>The Copy button puts the command line, exactly as shown, on the clipboard.</summary>
    [Test] procedure Gui_CopyPutsCommandOnClipboard;
    /// <summary>A writing command shows the exact command line first; Cancel is the default and starts nothing.</summary>
    [Test] procedure Gui_WriteAsksAndCancelRunsNothing;
    /// <summary>After the owner says yes the writing command runs; a reading command never asks.</summary>
    [Test] procedure Gui_WriteConfirmedRuns;
    /// <summary>The window remembers the project, lists recent projects, and keeps the commands per project.</summary>
    [Test] procedure Gui_RemembersProjectAndCommands;
    /// <summary>Save output is off without output, then writes the answer as the window shows it.</summary>
    [Test] procedure Gui_SaveOutputWritesFile;
    /// <summary>The "?" of a command opens its wiki page; the "?" of a field shows its text; none without text.</summary>
    [Test] procedure Gui_HelpButtons;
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
  STOP_MS = 15000;
  RT_MANIFEST = MakeIntResource(24);
  MIN_COMMANDS = 200;
  MAX_FILTERED = 20;
  DB_FILE = 'Small.sqlite';
  { --watch never ends by itself: only a cancel stops it }
  LONG_COMMAND = 'index --project "%s" --db "%s" --watch';

function TDLTV170ConsoleGuiTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

procedure TDLTV170ConsoleGuiTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FWork := TPath.Combine(TDLTemp.NewTestDir('V170ConsoleGui', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  FProject := Scratch('Small.dpr');
  TFile.WriteAllText(FProject, 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'procedure SmallHello;'#13#10
    + 'implementation'#13#10'procedure SmallHello;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProject, '--db', Scratch('_D-RAG\' + DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function VersionString(const pExe, pName: string): string;
var
  Size, Ignored, Len: Cardinal;
  Data: TBytes;
  Value: Pointer;
begin
  Result := '';
  Size := GetFileVersionInfoSize(PChar(pExe), Ignored);
  if Size = 0 then
    Exit;
  SetLength(Data, Size);
  if GetFileVersionInfo(PChar(pExe), 0, Size, Data) and VerQueryValue(Data, PChar('\StringFileInfo\040904B0\' + pName), Value, Len) then
    Result := PChar(Value);
end;

function ProductVersion: string;
var
  Line: string;
  P, Q: Integer;
begin
  Result := '';
  for Line in TFile.ReadAllLines(TDLPaths.Repo('src\core\DRagLint.Core.Model.pas')) do
    if Line.TrimLeft.StartsWith('DRAGLINT_VERSION') and not Line.Contains('EXTRACTOR') then
    begin
      P := Line.IndexOf('''');
      Q := Line.IndexOf('''', P + 1);
      Result := Line.Substring(P + 1, Q - P - 1);
      Exit;
    end;
end;

procedure TDLTV170ConsoleGuiTest.Exe_HasVersionInfo;
begin
  Assert.AreNotEqual('', ProductVersion, 'DRAGLINT_VERSION is found');
  Assert.AreEqual(ProductVersion, VersionString(FExe, 'FileVersion'), 'FileVersion');
  Assert.AreEqual(ProductVersion, VersionString(FExe, 'ProductVersion'), 'ProductVersion');
  Assert.AreEqual('drag-lint DL Console', VersionString(FExe, 'FileDescription'), 'FileDescription');
  Assert.AreEqual('drag-lint', VersionString(FExe, 'ProductName'), 'ProductName');
  Assert.AreEqual('dl-console.exe', VersionString(FExe, 'OriginalFilename'), 'OriginalFilename');
end;
procedure TDLTV170ConsoleGuiTest.Exe_HasManifest;
var
  Image: HMODULE;
begin
  Image := LoadLibraryEx(PChar(FExe), 0, LOAD_LIBRARY_AS_DATAFILE);
  Assert.IsTrue(Image <> 0, SysErrorMessage(GetLastError));
  try
    Assert.IsTrue(FindResource(Image, MAKEINTRESOURCE(1), RT_MANIFEST) <> 0, 'manifest');
  finally
    FreeLibrary(Image);
  end;
end;

procedure TDLTV170ConsoleGuiTest.Gui_ProjectFillsDbAndList;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('edtDb') + ' / ' + App.Text('lblStatus'));
        Assert.Contains(App.Text('edtDb'), '\a b\');
        Assert.IsTrue(App.WaitText('lblEngine', 'drag-lint 2.'), App.Text('lblEngine'));
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), App.TreeCount('trvCommands').ToString);
        App.SetText('edtFilter', 'find-callers');
        Assert.IsTrue(App.TreeCount('trvCommands') in [1..MAX_FILTERED], App.TreeCount('trvCommands').ToString);
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_FormRunShowsAnswer;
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
        App.SetText('prm--name', 'SmallHello');
        App.Click('prm--json');
        Assert.Contains(App.Text('edtCommand'), 'query --name SmallHello --db "' + App.Text('edtDb') + '" --json');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit 0'), App.Text('lblStatus') + #13#10 + App.Text('memOutput'));
        Assert.Contains(App.Text('memOutput'), 'uSmall.pas');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_CancelEndsEngine;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        Assert.IsFalse(App.Enabled('btnCancel'), 'Cancel is off before a run');
        App.SetText('edtCommand', Format(LONG_COMMAND, [FProject, Scratch('watch.sqlite')]));
        App.Click('btnRun');
        Assert.IsTrue(App.WaitChildren(1), 'positive control: an engine child runs');
        Assert.IsTrue(App.Responds, 'the window answers during the run');
        Assert.IsFalse(App.Enabled('btnRun'), 'Run is off during a run');
        App.Click('btnCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'cancelled'), App.Text('lblStatus'));
        Assert.AreEqual(0, App.ChildCount, 'engine children left');
        Assert.IsTrue(App.Enabled('btnRun'), 'Run is on again');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_CloseEndsEngine;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', Format(LONG_COMMAND, [FProject, Scratch('watch2.sqlite')]));
        App.Click('btnRun');
        Assert.IsTrue(App.WaitChildren(1), 'positive control: an engine child runs');
        Assert.AreEqual(0, App.Close(STOP_MS), 'exit code of the console');
        Assert.AreEqual(0, App.ChildCount, 'engine children left');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_EngineMissing;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', Scratch('nope.exe')]);
      try
        Assert.IsTrue(App.WaitText('lblEngine', 'engine not found'), App.Text('lblEngine'));
        Assert.Contains(App.Text('lblEngine'), 'nope.exe');
        Assert.IsFalse(App.Enabled('btnRun'), 'Run');
      finally
        App.Free;
      end;
    end);
end;

function ClipboardText: string;
var
  Data: THandle;
  Ptr: PChar;
begin
  Result := '';
  if not OpenClipboard(0) then
    Exit;
  try
    Data := GetClipboardData(CF_UNICODETEXT);
    if Data = 0 then
      Exit;
    Ptr := GlobalLock(Data);
    if Ptr <> nil then
    try
      Result := Ptr;
    finally
      GlobalUnlock(Data);
    end;
  finally
    CloseClipboard;
  end;
end;

procedure TDLTV170ConsoleGuiTest.Gui_CopyPutsCommandOnClipboard;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        App.SetText('edtCommand', 'drag-lint query --name CopyMe5 --json');
        App.Click('btnCopy');
        Assert.AreEqual('drag-lint query --name CopyMe5 --json', ClipboardText);
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_WriteAsksAndCancelRunsNothing;
var
  App: TDLGuiApp;
  Line: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Line := 'drag-lint lint --in "' + Scratch('nope.pas') + '" --fix --apply';
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends first');
        App.SetText('edtCommand', Line);
        App.ClickAsync('btnRun');  { the handler stays in the question until it is answered }
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question appears; status: ' + App.Text('lblStatus'));
        Assert.AreEqual(Line, App.Text('edtConfirmCommand'), 'the exact command line');
        Assert.Contains(App.Text('lblConfirmReason'), '--apply');
        Assert.IsTrue(App.IsDefaultButton('btnConfirmCancel'), 'Cancel is the default button');
        Assert.IsFalse(App.IsDefaultButton('btnConfirmRun'), 'Run is not');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
        Assert.AreEqual(0, App.ChildCount, 'nothing started');
        Assert.AreEqual('', App.Text('memOutput'));
        Assert.IsTrue(App.Enabled('btnRun'), 'Run is on again');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_WriteConfirmedRuns;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        App.SetText('edtCommand', 'drag-lint lint --in "' + Scratch('nope.pas') + '" --fix --apply');
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmRun'), 'the question appears');
        App.Click('btnConfirmRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), 'it ran: ' + App.Text('lblStatus'));
        { positive control for "never asks": a reading command runs without a question }
        App.SetText('edtCommand', 'drag-lint --version');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('memOutput', 'drag-lint 2.'), App.Text('memOutput'));
      finally
        App.Free;
      end;
    end);
end;

function WaitFileText(const pFile, pPart: string): Boolean;
var
  Tries: Integer;
begin
  for Tries := 1 to 100 do
  begin
    if TFile.Exists(pFile) and TFile.ReadAllText(pFile).Contains(pPart) then
      Exit(True);
    Sleep(100);
  end;
  Result := False;
end;

procedure TDLTV170ConsoleGuiTest.Gui_RemembersProjectAndCommands;
var
  App: TDLGuiApp;
  State: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      State := Scratch('state.json');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State, '--project', FProject]);
      try
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        App.SetText('edtCommand', 'drag-lint --version');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit 0'), App.Text('lblStatus'));
      finally
        App.Free;
      end;
      Assert.IsTrue(WaitFileText(State, 'drag-lint --version'), 'the command is in the state file');
      { second start: no --project, the last one comes back }
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', State]);
      try
        Assert.IsTrue(App.WaitText('edtProject', 'Small.dpr'), 'remembered: ' + App.Text('edtProject'));
        Assert.IsTrue(App.WaitText('edtDb', DB_FILE), 'it opened: ' + App.Text('lblStatus'));
        Assert.AreEqual(1, App.ComboCount('cboRecent'), 'recent projects');
        Assert.AreEqual(1, App.ComboCount('cboHistory'), 'commands of the project');
        App.SelectCombo('cboHistory', 'drag-lint --version');
        Assert.AreEqual('drag-lint --version', App.Text('edtCommand'), 'a pick fills the command line');
        App.SetText('edtProject', '');
        App.SelectCombo('cboRecent', FProject);
        Assert.IsTrue(App.WaitText('edtProject', 'Small.dpr'), 'a recent project is opened');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_SaveOutputWritesFile;
var
  App: TDLGuiApp;
  Target: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Target := Scratch('saved.txt');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('state2.json'),
        '--save-to', Target]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', MIN_COMMANDS), 'list');
        Assert.IsFalse(App.Enabled('btnSave'), 'Save output is off while there is no output');
        App.SetText('edtCommand', 'drag-lint --version');
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('memOutput', 'drag-lint 2.'), App.Text('memOutput'));
        Assert.IsTrue(App.WaitText('lblStatus', 'exit 0'), App.Text('lblStatus'));
        Assert.IsTrue(App.Enabled('btnSave'), 'Save output is on');
        App.Click('btnSave');
        Assert.IsTrue(WaitFileText(Target, 'drag-lint 2.'), 'the file holds the output');
        Assert.IsTrue(App.WaitText('lblStatus', 'saved'), App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleGuiTest.Gui_HelpButtons;
var
  App: TDLGuiApp;
  Commands, UrlLog: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Commands := Scratch('cmds.json');
      UrlLog := Scratch('urls.txt');
      TFile.WriteAllText(Commands, '{"verbs":[{"verb":"query find-callers","usage":"query find-callers --name <Bar> [--json]",'
        + '"summary":"x","wikiPage":"Find-Callers","params":[{"name":"--name","arg":"<Bar>","kind":"value","required":true,'
        + '"help":"The bare member name."},{"name":"--json","kind":"switch"}]}]}');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('state3.json'),
        '--commands', Commands, '--url-log', UrlLog]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        App.SelectTreeItem('trvCommands', 'query find-callers');
        Assert.IsTrue(App.WaitControl('hlp--name'), 'a field with text has a "?"');
        App.Click('hlp--name');
        Assert.Contains(App.Text('memHelp'), 'The bare member name.');
        App.Click('btnHelp');
        Assert.IsTrue(WaitFileText(UrlLog, 'https://github.com/Alexl-git/Delphi-RAG-Lint/wiki/Find-Callers'), 'the wiki page');
        Assert.IsFalse(App.HasControl('hlp--json'), 'a field without text has no "?"');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleGuiTest);

end.
