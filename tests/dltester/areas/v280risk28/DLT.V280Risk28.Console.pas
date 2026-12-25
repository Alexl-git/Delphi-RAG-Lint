unit DLT.V280Risk28.Console;

/// <summary>The repair order in the DL Console: the project page runs `metrics --repair-order` over the index of the project and
/// opens in the Charts tab.</summary>
/// <remarks>Category v280risk28. The console runs on a desktop of its own.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of the repair order in the console.</summary>
  [TestFixture]
  [Category('v280risk28')]
  TDLV280RepairConsoleTest = class
  public
    /// <summary>Project: Repair order shows the page of the indexed sample project; it lists the unit with a finding.</summary>
    [Test] procedure Gui_ShowsThePage;
    /// <summary>metrics --repair-order --html --output typed in the Commands tab is a page; --json is not.</summary>
    [Test] procedure Page_OfATypedCommand;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DLT.WorkDir,
  DRagLint.Console.Results;

const
  QUESTION = 'Project: Repair order (where to start)';
  TOOL_MS = 120000;

procedure TDLV280RepairConsoleTest.Gui_ShowsThePage;
begin
  var Base:= TDLTemp.NewTestDir('V280Risk28', 'console');
  var Project:= TPath.Combine(Base, 'a b\Small.dpr'); { a path with a space }
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Project));
  TDLWorkDir.WriteAsciiCrlf(Project, 'program Small;'#13#10'uses USwallow in ''USwallow.pas'';'#13#10'begin'#13#10'  P;'#13#10'end.'#13#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(TPath.GetDirectoryName(Project), 'USwallow.pas'), 'unit USwallow;'#13#10'interface'#13#10'procedure P;'#13#10
    + 'implementation'#13#10'procedure P;'#13#10'begin'#13#10'  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10);
  var Db:= TPath.Combine(TPath.GetDirectoryName(Project), '_D-RAG\Small.sqlite');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  var Made:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Project, '--db', Db], Base, TOOL_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.Both);
  { the viewer takes WebView2Loader.dll from its own folder only }
  var View:= TPath.Combine(Base, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(View));
  TFile.Copy(ViewHostExe, View);
  TFile.Copy(TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll'), TPath.Combine(TPath.GetDirectoryName(View), 'WebView2Loader.dll'));
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(Base, 'state.json'),
        '--project', Project, '--view-host', View, '--open-log', TPath.Combine(Base, 'open.log')]);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', QUESTION);
        App.Click('btnChartShow');
        var Deadline:= TThread.GetTickCount64 + TOOL_MS;
        while not App.Enabled('btnChartBack') and (TThread.GetTickCount64 < Deadline) do
          TThread.Sleep(200);
        var Command:= App.Text('edtChartCommand');
        Assert.IsTrue(App.Enabled('btnChartBack'), 'the page is shown: ' + App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
        Assert.Contains(Command, 'metrics --repair-order --html --output');
        Assert.Contains(Command, 'Small.sqlite');
        var Page:= Command.Substring(Command.IndexOf('--output ') + Length('--output ')).Trim(['"']);
        Page:= Page.Substring(0, Page.IndexOf('repair-order.html')) + 'repair-order.html';
        Assert.Contains(TFile.ReadAllText(Page, TEncoding.UTF8), '<b>USwallow</b>');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV280RepairConsoleTest.Page_OfATypedCommand;
begin
  Assert.AreEqual('C:\w w\o.html', GraphPageOf('metrics --repair-order --db "C:\w w\a.sqlite" --html --output "C:\w w\o.html"'));
  Assert.AreEqual('', GraphPageOf('metrics --repair-order --db a.sqlite --json --output o.json'), 'no page');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280RepairConsoleTest);

end.
