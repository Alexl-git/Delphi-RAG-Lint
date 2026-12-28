unit DLT.V311Census.Pages;

/// <summary>component-report in the DL Console (Charts, `Project: Components`) and in RAD Studio (drag-lint > Reports > Components of the
/// project): the page opens and a click on a component opens the form file at its line.</summary>
/// <remarks>Category v311census. The console runs on a desktop of its own with the real viewer; the "editor" is a cmd line that writes
/// down what it was started with. The menu of RAD Studio is checked in the source, the command line in the unit that builds it.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The ways to the page.</summary>
  [TestFixture]
  [Category('v311census')]
  TDLTV311CensusPagesTest = class
  strict private
    FWork: TC4Fx;
    function EditorLog: string;
    procedure ClickAComponent(const pView: string);
  public
    /// <summary>Writes the sample.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Project: Components shows the page; the class opens and a click on a component starts the editor at its line.</summary>
    [Test] procedure Gui_ConsoleOpensTheLine;
    /// <summary>component-report --html --output typed in the Commands tab is a page; it reads, so a link may run it.</summary>
    [Test] procedure ConsoleKnowsTheCommand;
    /// <summary>The command of the menu entry, with a page of its own beside the one of the fonts.</summary>
    [Test] procedure PluginCommandLine;
    /// <summary>The entry stands under Reports.</summary>
    [Test] procedure MenuEntry;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.V270Fonts27.PageClick,
  DLT.V311Census.Sample,
  DragLint.Plugin.FontReport,
  DRagLint.Console.Results,
  DRagLint.Console.Show;

const
  WAIT_MS = 60000;
  STEP_MS = 200;

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Deadline:= GetTickCount64 + WAIT_MS;
  repeat
    if pCondition() then
      Exit(True);
    TThread.Sleep(STEP_MS);
  until GetTickCount64 > Deadline;
  Result:= False;
end;

procedure TDLTV311CensusPagesTest.SetupFixture;
begin
  FWork:= CensusSample('v311 pages');
end;

procedure TDLTV311CensusPagesTest.TearDownFixture;
begin
  FWork.Free;
end;

function TDLTV311CensusPagesTest.EditorLog: string;
begin
  Result:= '';
  if TFile.Exists(FWork.P('editor.txt')) then
    try
      Result:= TFile.ReadAllText(FWork.P('editor.txt'));
    except
      on EFOpenError do
        Result:= ''; { the "editor" is writing it: the next look reads it }
    end;
end;

procedure TDLTV311CensusPagesTest.ClickAComponent(const pView: string);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', FWork.P('click.json'),
        '--project', FWork.P('app\App.dpr'), '--view-host', pView, '--open-with', 'cmd.exe /d /c >>"' + FWork.P('editor.txt') + '" echo {file}:{line}']);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', 'Project: Components');
        App.Click('btnChartShow');
        Assert.IsTrue(WaitFor(function: Boolean begin Result:= App.Enabled('btnChartBack'); end),
          'the page is shown: ' + App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
        var Page:= TDLPageClick.Create(FWork.P('browser'));
        try
          Assert.IsFalse(Page.Click('Panel1.Button2:16'), 'control: a closed class shows no component');
          Assert.IsTrue(Page.Click('TOldButton'), 'the class');
          Assert.AreEqual('', EditorLog, 'control: nothing was opened so far');
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= Page.Click('Panel1.Button2:16'); end), 'the component');
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= ContainsText(EditorLog, 'uMain.dfm:16'); end), EditorLog + ' / ' + App.Text('lblStatus'));
        finally
          Page.Free;
        end;
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV311CensusPagesTest.Gui_ConsoleOpensTheLine;
begin
  { the viewer takes WebView2Loader.dll from its own folder only }
  var View:= FWork.P('view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(View));
  TFile.Copy(ViewHostExe, View);
  TFile.Copy(TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll'), FWork.P('view\WebView2Loader.dll'));
  TDLPageClick.PrepareBrowser(FWork.P('browser'));
  try
    ClickAComponent(View);
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

procedure TDLTV311CensusPagesTest.ConsoleKnowsTheCommand;
begin
  Assert.AreEqual('c.html', GraphPageOf('component-report --project A.dpr --html --output c.html'));
  Assert.AreEqual('', GraphPageOf('component-report --project A.dpr --json --output c.json'), 'no page');
  var Plan:= PlanShow('drag-lint component-report --class TButton --fit cxButtons.TcxButton', 'C:\w\A.dproj', 'C:\w\A.sqlite');
  Assert.AreEqual('', Plan.Refusal);
  Assert.Contains(Plan.Args, '--project C:\w\A.dproj');
  Assert.IsFalse(Plan.Args.Contains('--db'), Plan.Args);
  Assert.AreNotEqual('', PlanShow('drag-lint component-report --html --output c.html', 'A.dproj', '').Refusal, 'control: a link does not write a file');
end;

procedure TDLTV311CensusPagesTest.PluginCommandLine;
begin
  var Fonts:= Default(TFontPageRequest);
  Fonts.Project:= 'C:\My Work\App.dproj';
  var Components:= Fonts;
  Components.Components:= True;
  Assert.AreEqual('"C:\dl\drag-lint.exe" component-report --project "C:\My Work\App.dproj" --html --output C:\t\c.html',
    FontPageCmdLine('C:\dl\drag-lint.exe', Components, 'C:\t\c.html'));
  Assert.AreNotEqual(FontPagePath(Fonts), FontPagePath(Components));
end;

procedure TDLTV311CensusPagesTest.MenuEntry;
begin
  Assert.Contains(TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'), TEncoding.ANSI),
    'AddWrappedItem(SubReports, ''' + COMPONENT_REPORT_CAPTION + ''', InvokeProjectComponents);');
end;

initialization

TDUnitX.RegisterTestFixture(TDLTV311CensusPagesTest);

end.
