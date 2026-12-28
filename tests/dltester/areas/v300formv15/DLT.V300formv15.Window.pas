unit DLT.V300formv15.Window;

/// <summary>The form check page in the running DL Console: the lists, the picture, cancelling, and the question before forms are written.</summary>
/// <remarks>The console runs on a desktop of its own. Category v300formv15.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The page, driven from outside.</summary>
  [TestFixture]
  [Category('v300formv15')]
  TDLTV300FormWindowTest = class
  strict private
    FWork: string;
    function NewProject(const pFixture: string): string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The page lists what form-check finds, form by form, then what another font would add; in both themes. Without the chart viewer it says so and no browser opens by itself.</summary>
    [Test]
    [TestCase('Light', 'light')]
    [TestCase('Dark', 'dark')]
    procedure ListsTheFindings(const pTheme: string);
    /// <summary>The picture of the chosen form comes into the window.</summary>
    [Test] procedure ShowsThePicture;
    /// <summary>Cancel ends the engine and everything it started, and the page can be used again.</summary>
    [Test] procedure Cancels;
    /// <summary>The preview writes nothing; the question names the files; Cancel writes nothing; Run writes these files and no other.</summary>
    [Test] procedure RepairsAfterTheQuestion;
    /// <summary>A form that was changed since the preview stops the repair.</summary>
    [Test] procedure ChangedFormStopsTheRepair;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.V270Fonts27.PageClick,
  DLT.WorkDir;

const
  AREA = 'v300formv15';
  FORM_PAGE = 6;
  NO_VIEWER = 'none.exe';
  WAIT_MS = 120000;
  STEP_MS = 100;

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

procedure TDLTV300FormWindowTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV300FormWindowTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ A program that lists the units of the example and of its small VCL, indexed where the console looks for it. }
function TDLTV300FormWindowTest.NewProject(const pFixture: string): string;
begin
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFixture), FWork);
  Result:= TPath.Combine(FWork, 'Forms.dpr');
  var Units: TArray<string>:= nil;
  for var FileName in TDirectory.GetFiles(FWork, '*.pas', TSearchOption.soAllDirectories) do
    Units:= Units + [Format('  %s in ''%s''', [TPath.GetFileNameWithoutExtension(FileName), ExtractRelativePath(Result, FileName)])];
  TFile.WriteAllText(Result, 'program Forms;'#13#10#13#10'uses'#13#10 + string.Join(','#13#10, Units) + ';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  var Ran:= TDLEngine.Run(['index', '--project', Result, '--db', TPath.Combine(FWork, '_D-RAG\Forms.sqlite')], FWork);
  Assert.AreEqual(0, Integer(Ran.ExitCode), Ran.Both);
end;

function ConsoleArguments(const pProject: string; const pMore: TArray<string>): TArray<string>;
begin
  var Folder:= TPath.GetDirectoryName(pProject);
  Result:= ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(Folder, 'state.json'), '--project', pProject,
    '--open-log', TPath.Combine(Folder, 'open.log')];
  Result:= Result + pMore;
end;

procedure AwaitFormPage(const pApp: TDLGuiApp);
begin
  Assert.IsTrue(pApp.WaitText('lblStatus', 'project opened'), pApp.Text('lblStatus'));
  pApp.SelectPage('pcMain', FORM_PAGE);
  Assert.IsTrue(pApp.WaitShown('btnFormCheck'), 'the page');
end;

function WaitStatus(const pApp: TDLGuiApp; const pPart: string): Boolean;
begin
  Result:= WaitFor(function: Boolean begin Result:= pApp.Text('lblStatus').Contains(pPart); end);
end;

{ Findings of all forms, the most on one form, the forms; as form-check says them without the console. }
procedure Expected(const pProject: string; out pAll, pMost, pForms: Integer);
begin
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', TPath.Combine(TPath.GetDirectoryName(pProject), '_D-RAG\Forms.sqlite'), '--json'],
    TPath.GetDirectoryName(pProject));
  var Doc:= TJSONObject.ParseJSONValue(Ran.StdOut);
  try
    Assert.IsNotNull(Doc, Ran.StdOut + Ran.StdErr);
    pAll:= Doc.GetValue<Integer>('findings');
    pMost:= 0;
    for var Form in Doc.GetValue<TJSONArray>('forms') do
      if Form.GetValue<TJSONArray>('findings').Count > pMost then
        pMost:= Form.GetValue<TJSONArray>('findings').Count;
    pForms:= Doc.GetValue<TJSONArray>('forms').Count;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300FormWindowTest.ListsTheFindings(const pTheme: string);
begin
  var Project:= NewProject('formcheck');
  var All, Most, Forms: Integer;
  Expected(Project, All, Most, Forms);
  Assert.IsTrue(Most >= 5, 'control: the example has findings');
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ConsoleArguments(Project, ['--theme', pTheme, '--view-host', TPath.Combine(FWork, NO_VIEWER)]));
      try
        AwaitFormPage(App);
        Assert.IsFalse(App.Enabled('btnFormRepair'), 'nothing to write before a preview');
        App.Click('btnFormCheck');
        Assert.IsTrue(WaitStatus(App, Format('%d finding(s) in %d form(s)', [All, Forms])), App.Text('lblStatus'));
        Assert.AreEqual(Forms + 1, App.ViewCount('lvForms'), 'the forms and the row of all forms');
        Assert.AreEqual(Most, App.ViewCount('lvFormFindings'), 'the form with the most findings is chosen');
        Assert.IsFalse(TFile.Exists(TPath.Combine(FWork, 'open.log')), 'no browser by itself');

        App.SetText('edtFontFrom', 'Tahoma');
        App.Click('btnFormCheck');
        Assert.IsTrue(WaitStatus(App, 'not run: name both fonts'), App.Text('lblStatus'));
        App.SetText('cboFontTo', 'Segoe UI');
        App.SetText('edtSizes', '8=12');
        App.Click('btnFormCheck');
        Assert.IsTrue(WaitStatus(App, 'what if: font Tahoma 8 becomes Segoe UI 12'), App.Text('lblStatus'));
        Assert.Contains(App.Text('lblStatus'), ' 2 new;', 'OkFits of OrderForm is too narrow then, OkTitle of CleanForm too low');
        App.Click('btnFormBrowser');
        Assert.IsTrue(WaitFor(function: Boolean begin Result:= TFile.Exists(TPath.Combine(FWork, 'open.log')); end), 'the button opens the page');
        Assert.Contains(TFile.ReadAllText(TPath.Combine(FWork, 'open.log')), 'uOrder.html');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV300FormWindowTest.ShowsThePicture;
begin
  var Project:= NewProject('formcheck');
  var View:= TPath.Combine(FWork, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(View));
  TFile.Copy(ViewHostExe, View);
  var Loader:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(View), TPath.GetFileName(Loader)));
  var Browser:= TPath.Combine(FWork, 'browser');
  TDLPageClick.PrepareBrowser(Browser);
  try
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        var App:= TDLGuiApp.Create(DlConsoleExe, ConsoleArguments(Project, ['--view-host', View]));
        try
          AwaitFormPage(App);
          App.Click('btnFormCheck');
          Assert.IsTrue(WaitStatus(App, 'finding(s) in'), App.Text('lblStatus'));
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= TFile.Exists(TPath.Combine(Browser, 'EBWebView\DevToolsActivePort')); end), 'the viewer has started');
          var Page:= TDLPageClick.Create(Browser);
          try
            { HitButton of OrderForm; the other form has nothing at this line }
            Assert.IsTrue(WaitFor(function: Boolean begin Result:= Page.Click('line 29'); end), 'a link of the page of OrderForm');
          finally
            Page.Free;
          end;
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= TFile.Exists(TPath.Combine(FWork, 'open.log')); end), 'the link opens the form file');
          Assert.Contains(TFile.ReadAllText(TPath.Combine(FWork, 'open.log')), 'uOrder.dfm:29');
        finally
          App.Free;
        end;
      end);
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

procedure TDLTV300FormWindowTest.Cancels;
begin
  var Project:= NewProject('formcheck');
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ConsoleArguments(Project, ['--view-host', TPath.Combine(FWork, NO_VIEWER)]));
      try
        AwaitFormPage(App);
        Assert.IsTrue(App.WaitNoChildren, 'the questions at the start have ended');
        Assert.IsFalse(App.Enabled('btnFormCancel'), 'nothing runs');
        App.Click('btnFormCheck');
        Assert.IsTrue(App.Enabled('btnFormCancel'), 'a run can be cancelled');
        Assert.IsTrue(App.Shown('pbFormRun'), 'progress');
        App.Click('btnFormCancel');
        Assert.IsTrue(WaitStatus(App, 'cancelled'), App.Text('lblStatus'));
        Assert.IsTrue(App.WaitNoChildren, 'the engine has ended');
        Assert.AreEqual(0, App.ViewCount('lvForms'));
        Assert.IsFalse(App.Shown('pbFormRun'), 'no progress any more');
        App.Click('btnFormCheck');
        Assert.IsTrue(WaitStatus(App, 'finding(s) in'), 'and again: ' + App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

{ Every form file with its content, one text for each. }
function FormsIn(const pFolder: string): TStringList;
begin
  Result:= TStringList.Create;
  for var FileName in TDirectory.GetFiles(pFolder, '*.dfm', TSearchOption.soAllDirectories) do
    Result.Values[TPath.GetFileName(FileName)]:= TFile.ReadAllText(FileName).Replace(#13#10, '|');
end;

procedure TDLTV300FormWindowTest.RepairsAfterTheQuestion;
begin
  var Project:= NewProject('visualrealign');
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Before:= FormsIn(FWork);
      var App:= TDLGuiApp.Create(DlConsoleExe, ConsoleArguments(Project, ['--view-host', TPath.Combine(FWork, NO_VIEWER)]));
      try
        AwaitFormPage(App);
        App.Click('btnFormPreview');
        Assert.IsTrue(WaitStatus(App, 'preview, nothing written'), App.Text('lblStatus'));
        App.ClickAsync('btnFormRepair');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question: ' + App.Text('lblStatus'));
        var Question:= App.Text('edtConfirmCommand');
        Assert.IsFalse(App.Shown('chkConfirmAlways'), 'this question is asked every time');
        Assert.IsTrue(App.IsDefaultButton('btnConfirmCancel'), 'Enter does not write');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(WaitStatus(App, 'you cancelled'), App.Text('lblStatus'));
        var After:= FormsIn(FWork);
        Assert.AreEqual(Before.Text, After.Text, 'preview and Cancel write nothing');
        After.Free;

        App.ClickAsync('btnFormRepair');
        Assert.IsTrue(App.WaitControl('btnConfirmRun'), 'the question again');
        App.Click('btnConfirmRun');
        Assert.IsTrue(WaitStatus(App, 'written: '), App.Text('lblStatus'));
        After:= FormsIn(FWork);
        var Written:= 0;
        for var I:= 0 to Before.Count - 1 do
        begin
          var IsChanged:= Before[I] <> After[I];
          Assert.AreEqual(Question.Contains(Before.Names[I]), IsChanged, 'the question names exactly what is written: ' + Before.Names[I]);
          Inc(Written, Ord(IsChanged));
        end;
        Assert.IsTrue((Written > 0) and (Written < Before.Count), 'control: some forms, not all');
        After.Free;
        Assert.IsFalse(App.Enabled('btnFormRepair'), 'a written preview is used up');
      finally
        App.Free;
        Before.Free;
      end;
    end);
end;

procedure TDLTV300FormWindowTest.ChangedFormStopsTheRepair;
begin
  var Project:= NewProject('visualrealign');
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ConsoleArguments(Project, ['--view-host', TPath.Combine(FWork, NO_VIEWER)]));
      try
        AwaitFormPage(App);
        App.Click('btnFormPreview');
        Assert.IsTrue(WaitStatus(App, 'preview, nothing written'), App.Text('lblStatus'));
        TFile.SetLastWriteTimeUtc(TPath.Combine(FWork, 'app\uMoves.dfm'), Now + 1);
        var Before:= FormsIn(FWork);
        App.ClickAsync('btnFormRepair');
        Assert.IsTrue(App.WaitControl('btnConfirmRun'), 'the question');
        App.Click('btnConfirmRun');
        Assert.IsTrue(WaitStatus(App, 'changed since the preview'), App.Text('lblStatus'));
        Assert.Contains(App.Text('lblStatus'), 'uMoves.dfm');
        var After:= FormsIn(FWork);
        Assert.AreEqual(Before.Text, After.Text, 'nothing is written');
        After.Free;
        Before.Free;
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FormWindowTest);

end.