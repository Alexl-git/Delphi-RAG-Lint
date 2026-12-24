unit DLT.V220g14.Gui;

/// <summary>GUI acceptance of the DL Console for the two 2.2 surfaces: the communities answer as a list, and the page of a
/// graph --interactive run opened after the run.</summary>
/// <remarks>Category v220g14. The browser is replaced by --open-log, which appends file:line to a file. The launched console
/// is closed by TDLGuiApp.Free.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The launched console.</summary>
  [TestFixture]
  [Category('v220g14')]
  TDLV220G14GuiTest = class
  strict private
    FFx: TT4e7Fx;
    FExe: string;
  public
    /// <summary>Makes the scratch folder and the indexed shop; builds the console when its exe is missing.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TeardownFixture] procedure TeardownFixture;
    /// <summary>communities --json: one group is one row of the list, as many as the engine reports.</summary>
    [Test] procedure Gui_CommunitiesJsonIsRows;
    /// <summary>A graph --interactive --output run opens its page; the same run without --interactive opens nothing.</summary>
    [Test] procedure Gui_InteractiveGraphRunOpensThePage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.GuiDriver,
  DLT.Explframe.Fixture;

const
  BUILD_MS = 300000;
  WAIT_TRIES = 100;
  WAIT_STEP_MS = 100;

function WaitFileText(const pFile, pPart: string): Boolean;
begin
  for var Tries:= 1 to WAIT_TRIES do
  begin
    if TFile.Exists(pFile) and TFile.ReadAllText(pFile).Contains(pPart) then
      Exit(True);
    Sleep(WAIT_STEP_MS);
  end;
  Result:= False;
end;

function RunLine(const pApp: TObject; const pLine: string): Boolean;
begin
  var App:= TDLGuiApp(pApp);
  App.SetText('edtCommand', 'drag-lint ' + pLine);
  App.Click('btnRun');
  Result:= App.WaitText('lblStatus', 'exit ');
end;

procedure TDLV220G14GuiTest.SetupFixture;
begin
  FExe:= TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  if not TFile.Exists(FExe) then
  begin
    var R:= TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
    Assert.AreEqual(0, R.ExitCode, R.Both);
  end;
  FFx:= TT4e7Fx.Create('v220g14gui');
  TExplorerFixture.IndexShop(FFx, FFx.Db);
end;

procedure TDLV220G14GuiTest.TeardownFixture;
begin
  FFx.Free;
end;

procedure TDLV220G14GuiTest.Gui_CommunitiesJsonIsRows;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Expected: Integer:= TRegEx.Matches(FFx.Run(['communities', '--db', FFx.Db, '--json']).Out, '"id":').Count;
      Assert.IsTrue(Expected > 0, 'positive control: the engine reports groups');
      var App:= TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', FFx.P('s1.json')]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'communities --db "' + FFx.Db + '" --json'), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitViewCount('lvResults', Expected), 'rows: ' + App.Text('memOutput'));
        Assert.AreEqual(Expected, App.ViewCount('lvResults'), 'one row per group');
        Assert.IsTrue(App.Shown('lvResults'), 'the list is shown');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV220G14GuiTest.Gui_InteractiveGraphRunOpensThePage;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Log: string:= FFx.P('open.txt');
      var App:= TDLGuiApp.Create(FExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', FFx.P('s2.json'), '--open-log', Log]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 1), 'list');
        Assert.IsTrue(RunLine(App, 'graph --db "' + FFx.Db + '" --format html --output "' + FFx.P('plain.html') + '"'), App.Text('lblStatus'));
        Assert.IsTrue(TFile.Exists(FFx.P('plain.html')), 'positive control: the plain page was written');
        Assert.IsFalse(TFile.Exists(Log), 'a run without --interactive opens nothing');
        Assert.IsTrue(RunLine(App, 'graph --db "' + FFx.Db + '" --format html --interactive --output "' + FFx.P('inter.html') + '"'), App.Text('lblStatus'));
        Assert.IsTrue(WaitFileText(Log, 'inter.html:0'), 'the page was opened: ' + App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220G14GuiTest);

end.
