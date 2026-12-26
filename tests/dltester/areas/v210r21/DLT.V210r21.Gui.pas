unit DLT.V210r21.Gui;

/// <summary>GUI acceptance of the DL Console result list (slice S4-C/D): the launched dl-console.exe is driven through
/// window messages; the row count is read from the list view (LVM_GETITEMCOUNT).</summary>
/// <remarks>Category v210r21. The editor is replaced by --open-log, which appends file:line to a file.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console, curated answers.</summary>
  [TestFixture]
  [Category('v210r21')]
  TDLTV210R21GuiTest = class
  strict private
    FWork: string;
    FProject: string;
    FExe: string;
    function Scratch(const pFile: string): string;
    function DbArg: string;
    function RunLine(const pApp: TObject; const pLine: string): Boolean;
  public
    /// <summary>Builds the console and a small indexed project in a folder with a blank.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>query --json: one symbol is one row of the list; the memo is hidden.</summary>
    [Test] procedure Gui_QueryJsonIsOneRow;
    /// <summary>The same query without --json keeps the plain text memo and no list (positive control).</summary>
    [Test] procedure Gui_QueryTextKeepsMemo;
    /// <summary>find-callers --json: one call is one row.</summary>
    [Test] procedure Gui_FindCallersJsonIsOneRow;
    /// <summary>lint-all --json: as many rows as findings the engine itself reports.</summary>
    [Test] procedure Gui_LintAllJsonRowCountMatchesEngine;
    /// <summary>A double click on a row opens the file at its line.</summary>
    [Test] procedure Gui_DoubleClickOpensFileAndLine;
    /// <summary>The View button flips between the list and the plain text answer.</summary>
    [Test] procedure Gui_ViewButtonShowsText;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver,
  DLT.T4e.BuiltExes;

const
  TEST_MS = 120000;  // hard timeout of the double-click test: the console is killed after it
  DB_FILE = 'Small.sqlite';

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

function TDLTV210R21GuiTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

function TDLTV210R21GuiTest.DbArg: string;
begin
  Result := '--db "' + Scratch('_D-RAG\' + DB_FILE) + '" --json';
end;

function TDLTV210R21GuiTest.RunLine(const pApp: TObject; const pLine: string): Boolean;
var
  App: TDLGuiApp;
begin
  App := TDLGuiApp(pApp);
  App.SetText('edtCommand', 'drag-lint ' + pLine);
  App.Click('btnRun');
  Result := App.WaitText('lblStatus', 'exit ');
end;

procedure TDLTV210R21GuiTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('V210R21Gui', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  FProject := Scratch('Small.dpr');
  TFile.WriteAllText(FProject, 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'procedure SmallHello;'#13#10
    + 'implementation'#13#10'procedure SmallHello;'#13#10'var A: Integer;'#13#10'begin'#13#10'  A := 4242;'#13#10'end;'#13#10'end.'#13#10);
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProject, '--db', Scratch('_D-RAG\' + DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLTV210R21GuiTest.Gui_QueryJsonIsOneRow;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s1.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'query --name SmallHello ' + DbArg), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', 1), 'a row: ' + App.Text('memOutput'));
        Assert.AreEqual(1, App.ViewCount('lvResults'), 'rows');
        Assert.IsTrue(App.Shown('lvResults'), 'the list is shown');
        Assert.IsFalse(App.Shown('memOutput'), 'the memo is hidden');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R21GuiTest.Gui_QueryTextKeepsMemo;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s2.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'query --name SmallHello --db "' + Scratch('_D-RAG\' + DB_FILE) + '"'), App.Text('lblStatus'));
        Assert.Contains(App.Text('memOutput'), 'uSmall');
        Assert.AreEqual(0, App.ViewCount('lvResults'), 'no rows without --json');
        Assert.IsTrue(App.Shown('memOutput'), 'the memo is shown');
        Assert.IsFalse(App.Shown('lvResults'), 'the list is hidden');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R21GuiTest.Gui_FindCallersJsonIsOneRow;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s3.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'query find-callers --name SmallHello ' + DbArg), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', 1), 'a row: ' + App.Text('memOutput'));
        Assert.AreEqual(1, App.ViewCount('lvResults'), 'rows');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R21GuiTest.Gui_LintAllJsonRowCountMatchesEngine;
var
  App: TDLGuiApp;
  R: TDLProcResult;
  Expected: Integer;
  Doc: TJSONValue;
  Text: string;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      { the console runs the default rules, so the count to compare with is the one of a plain run }
      TDLProcess.PlainDefaults := True;
      try
        R := TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Scratch('_D-RAG\' + DB_FILE), '--json'], FWork);
      finally
        TDLProcess.PlainDefaults := False;
      end;
      Text := R.Stdout;
      Doc := TJSONObject.ParseJSONValue(Copy(Text, Pos('[', Text)));
      try
        Assert.IsTrue(Doc is TJSONArray, 'the engine answers a JSON array');
        Expected := TJSONArray(Doc).Count;
      finally
        Doc.Free;
      end;
      Assert.IsTrue(Expected >= 1, 'positive control: the engine reports findings');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s4.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'lint-all ' + DbArg), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', Expected), 'rows');
        Assert.AreEqual(Expected, App.ViewCount('lvResults'), 'rows = engine findings');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV210R21GuiTest.Gui_DoubleClickOpensFileAndLine;
var
  App: TDLGuiApp;
  Log: string;
  Done: TEvent;
  Dog: TThread;
  Killed: Boolean;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      Log := Scratch('open.txt');
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s5.json'), '--open-log', Log]);
      Done := TEvent.Create;
      Killed := False;
      { Hard timeout: a hung console (it hung 26 min once) is killed with its process tree, which also releases a
        SendMessage blocked on it; the test then fails instead of holding the shard. }
      Dog := TThread.CreateAnonymousThread(
        procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-24 SELFLZ26: TThread keeps it in FatalException; the flag the test asserts stays False
        begin
          if Done.WaitFor(TEST_MS) = wrTimeout then
          begin
            Killed := True;
            App.KillTree;
          end;
        end);
      Dog.FreeOnTerminate := False;
      Dog.Start;
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'query find-callers --name SmallHello ' + DbArg), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', 1), 'a row');
        Assert.IsFalse(TFile.Exists(Log), 'positive control: nothing opened before the double click');
        App.DoubleClickRow('lvResults', 0);
        Assert.IsTrue(WaitFileText(Log, 'Small.dpr:4'), 'file:line opened');
        Assert.IsFalse(Killed, 'the console hung and was killed after the hard timeout');
      finally
        Done.SetEvent;
        Dog.WaitFor;
        Dog.Free;
        Done.Free;
        App.Free;
      end;
    end);
end;

procedure TDLTV210R21GuiTest.Gui_ViewButtonShowsText;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch('s6.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'query --name SmallHello ' + DbArg), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', 1), 'a row');
        App.Click('btnView');
        Assert.IsTrue(App.Shown('memOutput'), 'the memo is shown');
        Assert.IsFalse(App.Shown('lvResults'), 'the list is hidden');
        Assert.Contains(App.Text('memOutput'), '"qualified_name"');
        App.Click('btnView');
        Assert.IsTrue(App.Shown('lvResults'), 'the list is back');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R21GuiTest);

end.