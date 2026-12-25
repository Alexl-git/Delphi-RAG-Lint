unit DLT.V270Fonts27.Console;

/// <summary>The font report in the DL Console: the page opens in the Charts tab, and a click on a place opens the file at its
/// line in the editor. The sample project has a .dpr only and no index, as a Delphi 5 project has.</summary>
/// <remarks>Category v270fonts27. The page runs in the real viewer (drag-lint-view.exe, WebView2) on a desktop of its own. The
/// "editor" is a cmd line that writes down what it was started with, so the whole way from the click on the link to the
/// started process is checked.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>GUI tests of the font report in the console.</summary>
  [TestFixture]
  [Category('v270fonts27')]
  TDLV270FontConsoleTest = class
  private
    FExe, FBase, FWork, FProject, FView: string;
    /// <summary>What the "editor" was started with so far: one file:line per start.</summary>
    function EditorLog: string;
    /// <summary>Shows the font page of the sample project and clicks from a font down to its places.</summary>
    procedure ClickThePlaces;
  public
    [SetupFixture] procedure SetupFixture;
    /// <summary>Project: Fonts shows the page; a place in a form and one in code each open the editor at the right line.</summary>
    [Test] procedure Gui_ClickOnAPlaceOpensTheLine;
    /// <summary>Without a project the question asks for one and runs nothing.</summary>
    [Test] procedure Gui_WithoutAProject;
    /// <summary>font-report --html --output typed in the Commands tab is a page too; other formats are not.</summary>
    [Test] procedure Page_OfATypedCommand;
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
  DLT.Temp,
  DLT.V270Fonts27.PageClick,
  DLT.WorkDir,
  DRagLint.Console.Results;

const
  BROWSER_FOLDER = 'browser';
  QUESTION = 'Project: Fonts';
  WAIT_MS = 60000;
  STEP_MS = 200;
  FORM_LINE = 4;
  CODE_LINE = 13;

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

function TDLV270FontConsoleTest.EditorLog: string;
begin
  Result:= '';
  var FileName:= TPath.Combine(FBase, 'editor.txt');
  if TFile.Exists(FileName) then
    try
      Result:= TFile.ReadAllText(FileName);
    except
      on EFOpenError do
        Result:= ''; { the "editor" is writing it: the next look reads it }
    end;
end;

procedure TDLV270FontConsoleTest.SetupFixture;
begin
  FExe:= DlConsoleExe;
  FBase:= TDLTemp.NewTestDir('V270Fonts27', 'console');
  FWork:= TPath.Combine(FBase, 'a b'); { a path with a space, as many users have }
  TDirectory.CreateDirectory(FWork);
  { the viewer takes WebView2Loader.dll from its own folder only }
  FView:= TPath.Combine(FWork, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView);
  var Loader:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)));
  FProject:= TPath.Combine(FWork, 'OldApp.dpr');
  TDLWorkDir.WriteAsciiCrlf(FProject, 'program OldApp;'#13#10'uses Forms, uOrder in ''uOrder.pas'' {OrderForm};'#13#10'begin'#13#10'end.'#13#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uOrder.dfm'), 'object OrderForm: TOrderForm'#13#10'  Caption = ''Order'''#13#10
    + '  Font.Height = -11'#13#10'  Font.Name = ''Verdana'''#13#10'end'#13#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uOrder.pas'), 'unit uOrder;'#13#10'interface'#13#10'uses Forms, StdCtrls;'#13#10
    + 'type TOrderForm = class(TForm)'#13#10'    Label1: TLabel;'#13#10'    procedure Paint2;'#13#10'  end;'#13#10'implementation'#13#10
    + '{$R *.dfm}'#13#10#13#10'procedure TOrderForm.Paint2;'#13#10'begin'#13#10'  Label1.Font.Name := ''Verdana'';'#13#10'end;'#13#10'end.'#13#10);
end;

procedure TDLV270FontConsoleTest.ClickThePlaces;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FBase, 'click.json'),
        '--project', FProject, '--view-host', FView, '--open-with',
        'cmd.exe /d /c >>' + TPath.Combine(FBase, 'editor.txt') + ' echo {file}:{line}']);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', QUESTION);
        Assert.IsFalse(App.Enabled('edtChartTarget'), 'a project page needs no target');
        App.Click('btnChartShow');
        Assert.IsTrue(WaitFor(function: Boolean begin Result:= App.Enabled('btnChartBack'); end),
          'the page is shown: ' + App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
        Assert.Contains(App.Text('edtChartCommand'), '--project');
        Assert.IsFalse(App.Text('edtChartCommand').Contains('--db'), 'read from the files: ' + App.Text('edtChartCommand'));

        var Page:= TDLPageClick.Create(TPath.Combine(FBase, BROWSER_FOLDER));
        try
          Assert.IsFalse(Page.Click('uOrder.dfm:'), 'control: a closed font shows no place');
          Assert.IsTrue(Page.Click('Verdana'), 'the font');
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= Page.Click('uOrder'); end), 'its unit');
          Assert.AreEqual('', EditorLog, 'control: nothing was opened so far');
          for var Place in ['uOrder.dfm:' + FORM_LINE.ToString, 'uOrder.pas:' + CODE_LINE.ToString] do
          begin
            var Link:= Place;
            var Expected:= TPath.Combine(FWork, Link);
            Assert.IsTrue(WaitFor(function: Boolean begin Result:= Page.Click(Link); end), 'the link ' + Link);
            Assert.IsTrue(WaitFor(function: Boolean begin Result:= ContainsText(EditorLog, Expected); end),
              Expected + ' <> ' + EditorLog + ' / ' + App.Text('lblStatus'));
          end;
        finally
          Page.Free;
        end;
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV270FontConsoleTest.Gui_ClickOnAPlaceOpensTheLine;
begin
  TDLPageClick.PrepareBrowser(TPath.Combine(FBase, BROWSER_FOLDER)); { reaches the viewer through the console }
  try
    ClickThePlaces;
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

procedure TDLV270FontConsoleTest.Gui_WithoutAProject;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FBase, 'none.json'),
        '--view-host', FView, '--open-log', TPath.Combine(FBase, 'none.log')]);
      try
        App.SelectCombo('cboChartQuestion', QUESTION);
        App.Click('btnChartShow');
        Assert.IsTrue(App.WaitText('lblStatus', 'open a project first'), App.Text('lblStatus'));
        Assert.AreEqual('', App.Text('edtChartCommand'), 'nothing ran');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV270FontConsoleTest.Page_OfATypedCommand;
begin
  Assert.AreEqual('C:\w w\f.html', GraphPageOf('font-report --project "C:\w w\A.dpr" --html --output "C:\w w\f.html"'));
  Assert.AreEqual('', GraphPageOf('font-report --project A.dpr --json --output f.json'), 'no page');
  Assert.AreEqual('', GraphPageOf('font-report --project A.dpr --html'), 'no output file');
  Assert.AreEqual('', GraphPageOf('graph --html --output g.html'), 'graph has its own switch');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270FontConsoleTest);

end.
