unit DLT.V270console27.Charts;

/// <summary>GUI acceptance of the Charts tab and of --show: the launched dl-console.exe with the real chart viewer.</summary>
/// <remarks>Every window opens on a desktop of its own. The editor and the browser are replaced by --open-log.
/// The Back button is on only after the viewer reported a page as loaded, so it proves that the chart is on screen.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The launched console, charts.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27ChartsTest = class
  strict private
    FWork: string;
    FProject: string;
    FExe: string;
    FView: string;
    function Scratch(const pFile: string): string;
    procedure Drive(const pName, pShow: string; const pBody: TObject);
  public
    /// <summary>Builds the console, the viewer and a small indexed project in a folder with a blank.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>--show "ask ...": the chart is loaded by the docked viewer, its command line is shown, nothing goes to the browser.</summary>
    [Test] procedure Gui_ShowAskLoadsTheChart;
    /// <summary>Save as writes the picture of the chart on screen.</summary>
    [Test] procedure Gui_SaveWritesTheSvg;
    /// <summary>A question picked in the list and its target give the same chart.</summary>
    [Test] procedure Gui_QuestionFromTheList;
    /// <summary>graph --interactive in the Commands tab opens in the Charts tab.</summary>
    [Test] procedure Gui_GraphPageOpensInTheTab;
    /// <summary>Without the WebView2 runtime the chart opens in the browser.</summary>
    [Test] procedure Gui_NoRuntimeFallsBackToTheBrowser;
    /// <summary>Two consoles at the same time both show their chart; two desktops are the business of area v270viewer27.</summary>
    [Test] procedure Gui_TwoConsolesTwoCharts;
    /// <summary>A viewer that ends after it docked, before it showed the page, does not lose the chart: the browser gets it.</summary>
    [Test] procedure Gui_FailedWebViewFallsBackToTheBrowser;
    /// <summary>A viewer that runs but shows no page: the panel says so and offers Open in browser and Try again, and both work.</summary>
    [Test] procedure Gui_ChartThatDoesNotCome;
    /// <summary>--show of a command that writes runs nothing; the line and the reason are shown.</summary>
    [Test] procedure Gui_ShowRefusesAWrite;
    /// <summary>--show of a query fills the list.</summary>
    [Test] procedure Gui_ShowQueryFillsTheList;
    /// <summary>ChartFileFor: picture, page, and a page without a picture.</summary>
    [Test] procedure Save_PicksTheFileOfTheKind;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.GuiDriver,
  DLT.T4e.BuiltExes,
  DRagLint.Console.ChartsTab;

const
  DB_FILE = '_D-RAG\Small.sqlite';
  ASK = 'ask butterfly --target uSmall.TShape.Draw';
  CHART_MS = 240000; { an upper bound: on a full machine the viewer needs a minute }
  STEP_MS = 100;
  ENV_NO_RUNTIME = 'DRAGLINT_VIEW_NO_RUNTIME';
  ENV_NO_PAGE = 'DRAGLINT_VIEW_NO_PAGE';

type
  { a holder, so that a test can hand its body and extra arguments over as one object }
  TBody = class
    Run: TProc<TDLGuiApp>;
    constructor Create(const pRun: TProc<TDLGuiApp>);
  end;

constructor TBody.Create(const pRun: TProc<TDLGuiApp>);
begin
  inherited Create;
  Run := pRun;
end;

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
var
  Until_: UInt64;
begin
  Until_ := GetTickCount64 + CHART_MS;
  repeat
    if pCondition() then
      Exit(True);
    Sleep(STEP_MS);
  until GetTickCount64 > Until_;
  Result := False;
end;

{ The console may be writing the file: an open that denies nothing, and '' when it cannot be read now. }
function ReadShared(const pFile: string): string;
var
  Stream: TFileStream;
  Bytes: TBytes;
begin
  Result := '';
  if not TFile.Exists(pFile) then
    Exit;
  try
    Stream := TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Bytes, Stream.Size);
      Stream.ReadBuffer(Bytes, Length(Bytes));
      Result := TEncoding.UTF8.GetString(Bytes);
    finally
      Stream.Free;
    end;
  except
    on EFOpenError do
      Result := '';
  end;
end;

function FileHas(const pFile, pPart: string): Boolean;
begin
  Result := ReadShared(pFile).Contains(pPart);
end;

function TDLTV270Console27ChartsTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

{ pName names the log and save files of the test; an empty pShow starts the console without --show. }
procedure TDLTV270Console27ChartsTest.Drive(const pName, pShow: string; const pBody: TObject);
var
  App: TDLGuiApp;
  Args: TArray<string>;
begin
  try
    Args := ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch(pName + '.json'), '--project', FProject,
      '--view-host', FView, '--open-log', Scratch(pName + '.log'), '--save-to', Scratch(pName + '.svg'), '--new-window'];
    if pShow <> '' then
      Args := Args + ['--show', pShow];
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        App := TDLGuiApp.Create(FExe, Args);
        try
          TBody(pBody).Run(App);
        finally
          App.Free;
        end;
      end);
  finally
    pBody.Free;  // dl:ok free-of-parameter@447c -- REVIEWED 2026-12-25 CONSOLE27: the method is given the closure to run and to drop
  end;
end;

procedure TDLTV270Console27ChartsTest.SetupFixture;
var
  R: TDLProcResult;
  Loader: string;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('V270Console27', 'fixture'), 'a b');
  TDirectory.CreateDirectory(FWork);
  { the viewer takes WebView2Loader.dll from its own folder only }
  FView := Scratch('view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView);
  Loader := TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)));
  FProject := Scratch('Small.dpr');
  TFile.WriteAllText(FProject, 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  SmallHello;'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'type'#13#10'  TShape = class'#13#10'    procedure Draw;'#13#10
    + '    procedure Move;'#13#10'  end;'#13#10'procedure SmallHello;'#13#10'implementation'#13#10'procedure TShape.Draw;'#13#10'begin'#13#10
    + '  Move;'#13#10'end;'#13#10'procedure TShape.Move;'#13#10'begin'#13#10'end;'#13#10'procedure SmallHello;'#13#10'var S: TShape;'#13#10
    + 'begin'#13#10'  S := TShape.Create;'#13#10'  S.Draw;'#13#10'  S.Free;'#13#10'end;'#13#10'end.'#13#10);
  R := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProject, '--db', Scratch(DB_FILE)], FWork);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLTV270Console27ChartsTest.Gui_ShowAskLoadsTheChart;
begin
  Drive('ask', ASK, TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Enabled('btnChartBack'); end),
        'the viewer loaded the chart: ' + ReadShared(Scratch('ask.log.view')) + App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
      Assert.IsTrue(App.Shown('pnlCharts'), 'the Charts tab is in front');
      Assert.IsTrue(App.Text('edtChartCommand').StartsWith('drag-lint ' + ASK), 'the command line is shown: ' + App.Text('edtChartCommand'));
      Assert.Contains(App.Text('memChartAnswer'), 'uSmall.TShape.Move');
      Assert.AreEqual('uSmall.TShape.Draw', App.Text('edtChartTarget'), 'the controls show the question');
      Assert.IsFalse(TFile.Exists(Scratch('ask.log')), 'nothing went to the browser');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_SaveWritesTheSvg;
begin
  Drive('save', ASK, TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Enabled('btnChartBack'); end), 'chart: ' + ReadShared(Scratch('save.log.view')) + App.Text('lblStatus'));
      Assert.IsFalse(TFile.Exists(Scratch('save.svg')), 'positive control: not saved yet');
      App.Click('btnChartSave');
      Assert.IsTrue(FileHas(Scratch('save.svg'), '<svg'), 'an SVG picture: ' + App.Text('lblStatus'));
      Assert.IsTrue(FileHas(Scratch('save.svg'), 'Draw'), 'of this chart');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_QuestionFromTheList;
begin
  Drive('list', '', TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
      Assert.IsTrue(App.ComboCount('cboChartQuestion') >= 46, 'every question of the Reports menu');
      App.SelectCombo('cboChartQuestion', 'Routine: Who calls');
      App.SetText('edtChartTarget', '');
      App.Click('btnChartShow');
      Assert.Contains(App.Text('lblStatus'), 'name the target');
      App.SetText('edtChartTarget', 'uSmall.TShape.Move');
      App.Click('btnChartShow');
      Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Enabled('btnChartBack'); end), 'chart: ' + ReadShared(Scratch('list.log.view')) + App.Text('lblStatus'));
      Assert.Contains(App.Text('edtChartCommand'), 'ask who-calls --target uSmall.TShape.Move');
      Assert.Contains(App.Text('memChartAnswer'), 'uSmall.TShape.Draw');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_GraphPageOpensInTheTab;
begin
  Drive('graph', '', TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
      App.SetText('edtCommand', 'drag-lint graph --format html --interactive --db "' + Scratch(DB_FILE) + '" --output "' + Scratch('g.html') + '"');
      App.Click('btnRun');
      Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Enabled('btnChartBack'); end), 'page: ' + ReadShared(Scratch('graph.log.view')) + App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
      Assert.IsTrue(App.Shown('pnlCharts'), 'the Charts tab is in front');
      Assert.IsFalse(TFile.Exists(Scratch('graph.log')), 'nothing went to the browser');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_NoRuntimeFallsBackToTheBrowser;
begin
  { the variable goes to the console and from there to the viewer }
  SetEnvironmentVariable(ENV_NO_RUNTIME, '1');
  try
    Drive('norun', ASK, TBody.Create(
      procedure(App: TDLGuiApp)
      begin
        Assert.IsTrue(WaitFor(function: Boolean begin Result := FileHas(Scratch('norun.log'), 'index.html:0'); end), 'the browser got the chart: '
          + App.Text('lblStatus'));
        Assert.IsFalse(App.Enabled('btnChartBack'), 'no page in the window');
        App.Click('btnChartSave');
        Assert.IsTrue(FileHas(Scratch('norun.svg'), '<svg'), 'the chart can still be saved');
      end));
  finally
    SetEnvironmentVariable(ENV_NO_RUNTIME, nil);
  end;
end;

procedure TDLTV270Console27ChartsTest.Gui_TwoConsolesTwoCharts;
begin
  Drive('desk1', ASK, TBody.Create(
    procedure(First: TDLGuiApp)
    begin
      Assert.IsTrue(WaitFor(function: Boolean begin Result := First.Enabled('btnChartBack'); end), 'first: ' + ReadShared(Scratch('desk1.log.view')) + ' / ' + First.Text('lblStatus') + ' / ' + First.Text('memChartAnswer'));
      Drive('desk2', ASK, TBody.Create(
        procedure(Second: TDLGuiApp)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result := Second.Enabled('btnChartBack'); end), 'second: ' + ReadShared(Scratch('desk2.log.view')) + ' / ' + Second.Text('lblStatus') + ' / ' + Second.Text('memChartAnswer'));
        end));
      Assert.IsFalse(TFile.Exists(Scratch('desk2.log')), 'nothing went to the browser');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_FailedWebViewFallsBackToTheBrowser;
var
  Was: string;
begin
  { a file where the folder should be: the viewer starts and docks, WebView2 cannot be created }
  Was := System.SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  SetEnvironmentVariable('LOCALAPPDATA', PChar(FProject));
  try
    Drive('nowebview', ASK, TBody.Create(
      procedure(App: TDLGuiApp)
      begin
        Assert.IsTrue(WaitFor(function: Boolean begin Result := FileHas(Scratch('nowebview.log'), 'index.html:0'); end),
          'the browser got the chart: ' + App.Text('lblStatus'));
      end));
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Was));
  end;
end;

procedure TDLTV270Console27ChartsTest.Gui_ChartThatDoesNotCome;
begin
  TFile.WriteAllText(Scratch('nopage'), '');
  SetEnvironmentVariable(ENV_NO_PAGE, PChar(Scratch('nopage')));
  try
    Drive('nopage', ASK, TBody.Create(
      procedure(App: TDLGuiApp)
      begin
        Assert.IsTrue(WaitFor(function: Boolean begin Result := FileHas(Scratch('nopage.log.view'), 'viewer docked'); end), 'docked');
        Assert.IsFalse(App.Shown('btnChartRetry'), 'nothing is said while the chart may still come');
        Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Shown('btnChartRetry'); end), 'the panel says that the chart did not come');
        App.Click('btnChartOutside');
        Assert.IsTrue(WaitFor(function: Boolean begin Result := FileHas(Scratch('nopage.log'), 'index.html:0'); end), 'the browser got the chart');
        TFile.Delete(Scratch('nopage'));
        App.Click('btnChartRetry');
        Assert.IsTrue(WaitFor(function: Boolean begin Result := App.Enabled('btnChartBack'); end), 'the chart came: ' + ReadShared(Scratch('nopage.log.view')));
        Assert.IsFalse(App.Shown('btnChartRetry'), 'the offer is gone');
      end));
  finally
    SetEnvironmentVariable(ENV_NO_PAGE, nil);
  end;
end;

procedure TDLTV270Console27ChartsTest.Gui_ShowRefusesAWrite;
const
  WRITES = 'drag-lint graph --output refused.dot';
begin
  Drive('refuse', WRITES, TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(App.WaitText('lblStatus', 'not run: '), App.Text('lblStatus'));
      Assert.AreEqual(WRITES, App.Text('edtCommand'), 'the user sees what was asked');
      Assert.AreEqual('', App.Text('memOutput'), 'nothing ran');
      Assert.IsFalse(TFile.Exists(Scratch('refused.dot')), 'nothing was written');
    end));
end;

procedure TDLTV270Console27ChartsTest.Gui_ShowQueryFillsTheList;
begin
  Drive('query', 'query --name SmallHello', TBody.Create(
    procedure(App: TDLGuiApp)
    begin
      Assert.IsTrue(App.WaitViewCount('lvResults', 1), 'a row: ' + App.Text('lblStatus') + App.Text('memOutput'));
      Assert.Contains(App.Text('edtCommand'), 'query --name SmallHello --db ');
      Assert.IsTrue(App.Shown('lvResults'), 'the list is in front');
    end));
end;

procedure TDLTV270Console27ChartsTest.Save_PicksTheFileOfTheKind;
var
  Page: string;
begin
  TDirectory.CreateDirectory(Scratch('bundle'));
  Page := Scratch('bundle\index.html');
  TFile.WriteAllText(Page, 'x');
  TFile.WriteAllText(Scratch('bundle\graph.svg'), 'x');
  Assert.AreEqual(Scratch('bundle\graph.svg'), ChartFileFor(Page, 'c.SVG'));
  Assert.AreEqual(Page, ChartFileFor(Page, 'c.html'));
  Assert.AreEqual('', ChartFileFor(Page, 'c.png'), 'no such picture beside this page');
  Assert.AreEqual('', ChartFileFor(Page, 'c.txt'), 'not a kind');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Console27ChartsTest);

end.