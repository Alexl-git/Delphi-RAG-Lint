unit DLT.V290FontIde29.Pages;

/// <summary>The font pages of the plugin: Reports > Fonts of the project, the question for the new font, the places, and the
/// replacement with its preview, its question and its check for unsaved editors. And the sizes field of the DL Console.</summary>
/// <remarks>Category v290fontide29. FontPageHarness.dpr runs DragLint.Plugin.FontReport with the real viewer (WebView2), engine and
/// dialogs on a desktop of its own. What only RAD Studio can show: the menu itself, the reload of an open form.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver,
  DLT.V270Fonts27.PageClick;

type
  /// <summary>The way from the list of fonts to the changed files.</summary>
  [TestFixture]
  [Category('v290fontide29')]
  TDLV290FontIdeTest = class
  strict private
    FBase, FWork, FProject, FView, FUnsaved: string;
    FHarness, FBuildText: string;
    FApp: TDLGuiApp;
    function Browser: string;
    procedure NeedHarness;
    procedure InWindow(const pExe: string; const pArgs: TArray<string>; const pBody: TProc);
    procedure WithPage(const pBody: TProc<TDLPageClick>);
    procedure OpenPlaces(const pSizes: string; const pTheme: string = 'light');
    procedure WaitBanner(const pText: string);
    procedure RefusedWhileOpen(const pPlace, pChanged, pOpen, pNames: string; pUnsaved: Boolean);
    function Files: string;
  public
    /// <summary>Compiles the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Writes the sample project and an own copy of the viewer.</summary>
    [Setup] procedure Setup;
    /// <summary>Fonts of the project, Replace this font..., two ticked places: Preview shows them, No writes nothing, Yes changes
    /// exactly these two; the page then shows the places that are left.</summary>
    [Test] procedure Gui_ReplacesTheTickedPlaces;
    /// <summary>A file with unsaved changes in its editor is named and nothing is written; after it is saved the same dialog goes on. In the dark theme.</summary>
    [Test] procedure Gui_UnsavedFileIsRefused;
/// <summary>A form is replaced while a form that inherits from it is open with unsaved changes: refused with its name, nothing is
    /// written; after it is closed the same dialog writes, reloads the changed form only and leaves the child as it was. A form without
    /// a link stays open.</summary>
    [Test] procedure Gui_ParentWithOpenChild;
    /// <summary>The same for a grandchild that is open and has no changes.</summary>
    [Test] procedure Gui_ParentWithOpenUnchangedGrandchild;
    /// <summary>The same for a frame and the form that carries it.</summary>
    [Test] procedure Gui_FrameWithOpenHost;
    /// <summary>Which open forms must be closed: the changed one, descendants, hosts of a frame at any depth; every one when the index
    /// does not know.</summary>
    [Test] procedure FormsToCloseRules;
    /// <summary>No answer, a stale index, a cut answer and another shape are "not known".</summary>
    [Test] procedure FormLinksNotKnown;
    /// <summary>The question for the new font refuses an unusable answer; sizes change only when they are given.</summary>
    [Test] procedure Gui_SizesChangeOnlyWhenAsked;
    /// <summary>The sizes field of the DL Console reaches both commands; "Replace this font..." fills in the font there.</summary>
    [Test] procedure Gui_ConsoleHasSizes;
    /// <summary>Reports > Program end: the page is shown, its link leads to the page of the start, and a unit in each opens its
    /// source at the line.</summary>
    [Test] procedure Gui_ProgramEndAndStart;
    /// <summary>Both entries stand under Reports; the two sides have their own page and command line.</summary>
    [Test] procedure ProgramStartAndEndEntries;
    /// <summary>The question for the new font has no cut text and no covered control at 96, 120, 144 and 192 dpi.</summary>
    [Test] procedure QuestionFits;
    /// <summary>What the question for the new font refuses.</summary>
    /// <param name="pTo">The new font.</param>
    /// <param name="pSizes">The sizes.</param>
    /// <param name="pFault">Part of the sentence; '' = accepted.</param>
    [Test]
    [TestCase('accepted', 'Segoe UI||', '|')]
    [TestCase('with sizes', 'Segoe UI|8=9, 10=10|', '|')]
    [TestCase('empty', ' ||Name the new font', '|')]
    [TestCase('same', 'Arial||same as the old', '|')]
    [TestCase('other case is another name', 'ARIAL||', '|')]
    [TestCase('32 characters', 'abcdefghijklmnopqrstuvwxyz012345||at most 31', '|')]
    [TestCase('31 characters', 'abcdefghijklmnopqrstuvwxyz01234||', '|')]
    [TestCase('sizes without =', 'Tahoma|8|old=new', '|')]
    [TestCase('sizes with a gap', 'Tahoma|8=9,|old=new', '|')]
    procedure ChoiceFault(const pTo, pSizes, pFault: string);
    /// <summary>The command lines: quoted, each page with its own file, never inside the project.</summary>
    [Test] procedure CommandLines;
    /// <summary>The message of the list page: the font; without one it is not valid.</summary>
    [Test] procedure Bridge_ChooseFont;
    /// <summary>The menu entry stands under Reports and calls the page; both units are in the package.</summary>
    [Test] procedure MenuEntry;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp,
  DLT.V280FontRepl28.Sample,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.FormDeps;

const
  AREA = 'V290FontIde29';
  FIXTURES = 'tests\dltester\areas\v290fontide29\fixtures';
  FIT_UNITS = 'tests\dltester\areas\v280idedpi28\fixtures';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS = 'FontPageHarness';
  OLD_VALUE = ' = ''Arial''';
  NEW_VALUE = ' = ''Segoe UI''';
  WAIT_MS = 60000;
  STEP_MS = 200;
  RUN_MS = 60000;
  CHARTS_TAB = 2;
  LIGHT = 'light';
  DARK = 'dark';
  TAIL_LINES = 15;

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Deadline:= GetTickCount64 + WAIT_MS;
  repeat
    if pCondition() then Exit(True);
    TThread.Sleep(STEP_MS);
  until GetTickCount64 > Deadline;
  Result:= False;
end;

procedure TDLV290FontIdeTest.SetupFixture;
begin
  FHarness:= '';
  if not TT4eDcc.Available then Exit;
  var Work:= TDLTemp.NewTestDir(AREA, 'harness');
  var Plug:= TDLPaths.Repo(PLUGIN_SRC);
  var Units:= Plug + ';' + TDLPaths.Repo(FIT_UNITS);
  for var Dir in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not SameText(Dir, Plug) and not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then
      Units:= Units + ';' + Dir;
  var Built:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'copy /y "' + TDLPaths.Repo('src\common\DRagLint.UI.Dpi.res') + '" "' + Work + '\' + HARNESS + '.res" >nul',
    'dcc64 -Q -B -DDRAGLINT_TEST_REGROOT -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -R"' + Work + '" -E"' + Work +
    '" -N0"' + Work + '" ' + HARNESS + '.dpr']);
  FBuildText:= TT4e9.Tail(Built.StdOut, TAIL_LINES);
  if TT4e9.BuildOk(Built) then FHarness:= TPath.Combine(Work, HARNESS + '.exe');
end;

procedure TDLV290FontIdeTest.NeedHarness;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.AreNotEqual('', FHarness, FBuildText);
end;

procedure TDLV290FontIdeTest.Setup;
begin
  FBase:= TDLTemp.NewTestDir(AREA, 'pages');
  FWork:= TPath.Combine(FBase, 'a b');
  TDirectory.CreateDirectory(FWork);
  FView:= TPath.Combine(FBase, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView);
  var Loader:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)));
  FUnsaved:= TPath.Combine(FBase, 'unsaved.txt');
  FProject:= TFontReplSample.WriteTo(FWork);
end;

function TDLV290FontIdeTest.Browser: string;
begin
  Result:= TPath.Combine(FBase, 'browser');
end;

{ The text of every source file, to compare before and after. }
function TDLV290FontIdeTest.Files: string;
begin
  Result:= '';
  for var Path in TDirectory.GetFiles(FWork) do
    if Path.EndsWith('.dfm') or Path.EndsWith('.pas') then Result:= Result + TFontReplSample.FormText(Path);
end;

procedure TDLV290FontIdeTest.InWindow(const pExe: string; const pArgs: TArray<string>; const pBody: TProc);
begin
  TDLPageClick.PrepareBrowser(Browser);
  try
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        FApp:= TDLGuiApp.Create(pExe, pArgs);
        try
          pBody();
        finally
          FreeAndNil(FApp);
        end;
      end);
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

{ The page on screen now; the browser must have written down where it listens. }
procedure TDLV290FontIdeTest.WithPage(const pBody: TProc<TDLPageClick>);
begin
  var Page: TDLPageClick:= nil;
  Assert.IsTrue(WaitFor(
    function: Boolean
    begin
      try
        Page:= TDLPageClick.Create(Browser);
      except  // dl:ok bare-except@13cf -- REVIEWED 2026-12-25 FONTIDE29: the browser is not listening yet, the wait asks again
        Page:= nil;
      end;
      Result:= Page <> nil;
    end), 'the browser listens');
  try
    pBody(Page);
  finally
    Page.Free;
  end;
end;

procedure TDLV290FontIdeTest.WaitBanner(const pText: string);
begin
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.Text('edtBanner').Contains(pText); end), 'wanted "' + pText + '", got "' + FApp.Text('edtBanner') + '"');
end;

{ From the menu entry to the page with the places of Arial. }
procedure TDLV290FontIdeTest.OpenPlaces(const pSizes, pTheme: string);
begin
  FApp.Click('btnReport');
  WithPage(
    procedure(pPage: TDLPageClick)
    begin
      Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Read('document.querySelectorAll("#fonts>details").length') <> '0'; end), 'the list of fonts');
      Assert.AreEqual('Arial,Arial Narrow,Courier New,Tahoma,Verdana',
        pPage.Read('[...document.querySelectorAll("#fonts>details>summary>b")].map(b=>b.textContent).sort().join(",")'));
      Assert.AreEqual(pTheme, pPage.Read('matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light"'), 'the theme of the IDE');
      Assert.IsTrue(pPage.Click('Arial'), 'open the font');
      Assert.IsTrue(pPage.Click('Replace this font'), 'its button is shown in the viewer');
    end);
  Assert.IsTrue(FApp.WaitControl('btnFontShow'), 'the question for the new font');
  FApp.Click('btnFontShow');
  Assert.IsTrue(FApp.HasControl('btnFontShow'), 'without a name the question stays');
  FApp.SetText('cboNewFont', 'Segoe UI');
  FApp.SetText('edtSizes', pSizes);
  FApp.Click('btnFontShow');
  WithPage(
    procedure(pPage: TDLPageClick)
    begin
      Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Read('String(document.getElementById("go")!==null)') = 'true'; end), 'the page with the places');
      Assert.IsTrue(pPage.Click('Tick none'));
      Assert.IsTrue(pPage.Click('BinForm.LabelB.Font') or pPage.Click('LabelB.Font'), 'the binary form');
    end);
end;

procedure TDLV290FontIdeTest.Gui_ReplacesTheTickedPlaces;
begin
  NeedHarness;
  InWindow(FHarness, [TDLPaths.EngineExe, FView, FProject, FUnsaved, LIGHT],
    procedure
    begin
      OpenPlaces('');
      var Before:= Files;
      var FormA:= TPath.Combine(FWork, 'FrBin.dfm');
      var FormB:= TPath.Combine(FWork, 'FaPart.dfm');
      var OldA:= TFontReplSample.FormText(FormA);
      var OldB:= TFontReplSample.FormText(FormB);
      var Count: Integer:= 0;
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(pPage.Click('PartFrame.LabelPart.Font') or pPage.Click('LabelPart.Font'), 'the frame');
          Count:= pPage.Read('String(document.querySelectorAll("input[data-id]").length)').ToInteger;
          Assert.IsTrue(pPage.Click('Replace selected (2)'), 'two places');
        end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('2 file(s)');
      Assert.AreEqual(Before, Files, 'the preview writes nothing');
      FApp.ClickAsync('Apply');
      Assert.IsTrue(FApp.WaitControl('No'), 'the question');
      FApp.Click('No');
      WaitBanner('Not applied');
      Assert.AreEqual(Before, Files, 'No writes nothing');
      FApp.ClickAsync('Apply');
      Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.HasControl('Yes'); end), 'the question again');
      FApp.Click('Yes');
      WaitBanner('Applied.');
      Assert.AreEqual(OldA.Replace(OLD_VALUE, NEW_VALUE), TFontReplSample.FormText(FormA));
      Assert.AreEqual(OldB.Replace(OLD_VALUE, NEW_VALUE), TFontReplSample.FormText(FormB));
      Assert.AreEqual(Before.Replace(OldA, '').Replace(OldB, ''),
        Files.Replace(TFontReplSample.FormText(FormA), '').Replace(TFontReplSample.FormText(FormB), ''), 'no other file');
      Assert.Contains(FApp.Text('edtReloaded'), 'FrBin.dfm');
      Assert.Contains(FApp.Text('edtReloaded'), 'FaPart.dfm');
      FApp.Click('Close');
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Read('String(document.querySelectorAll("input[data-id]").length)') = (Count - 2).ToString; end),
            'the page is drawn again with the places that are left');
        end);
    end);
end;

procedure TDLV290FontIdeTest.Gui_UnsavedFileIsRefused;
begin
  NeedHarness;
  InWindow(FHarness, [TDLPaths.EngineExe, FView, FProject, FUnsaved, DARK],
    procedure
    begin
      TFile.WriteAllText(FUnsaved, TPath.Combine(FWork, 'FrBin.dfm'));
      OpenPlaces('', DARK);
      var Before:= Files;
      WithPage(procedure(pPage: TDLPageClick) begin Assert.IsTrue(pPage.Click('Replace selected (1)'), 'one place'); end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('1 file(s)');
      FApp.ClickAsync('Apply');
      WaitBanner('unsaved changes');
      Assert.Contains(FApp.Text('edtBanner'), 'FrBin.dfm');
      Assert.IsFalse(FApp.HasControl('Yes'), 'no question for something that cannot be done');
      Assert.AreEqual(Before, Files, 'nothing is written');
      TFile.Delete(FUnsaved);
      FApp.ClickAsync('Apply');
      Assert.IsTrue(FApp.WaitControl('Yes'), 'saved: the question comes');
      FApp.Click('Yes');
      WaitBanner('Applied.');
      Assert.AreNotEqual(Before, Files, 'control: now it is written');
    end);
end;

{ pPlace of the page is replaced while pOpen is in the designer, beside FrBin, which has no link to it. }
procedure TDLV290FontIdeTest.RefusedWhileOpen(const pPlace, pChanged, pOpen, pNames: string; pUnsaved: Boolean);
begin
  NeedHarness;
  var Db: string:= TPath.Combine(FBase, 'index.sqlite');
  var Built:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', FProject, '--db', Db], FWork, RUN_MS);
  Assert.AreEqual(0, Built.ExitCode, Built.StdOut);
  var OpenList: string:= TPath.Combine(FBase, 'open.txt');
  var Other: string:= TPath.Combine(FWork, 'FrBin.pas');
  var Opened: string:= TPath.Combine(FWork, pOpen);
  TFile.WriteAllLines(OpenList, [Other, Opened]);
  if pUnsaved then TFile.WriteAllText(FUnsaved, Opened);
  InWindow(FHarness, [TDLPaths.EngineExe, FView, FProject, FUnsaved, LIGHT, OpenList, Db],
    procedure
    begin
      OpenPlaces('');
      var Before:= Files;
      var OldOpen:= TFontReplSample.FormText(ChangeFileExt(Opened, '.dfm'));
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(pPage.Click('Tick none'));
          Assert.IsTrue(pPage.Click(pPlace), pPlace);
          Assert.IsTrue(pPage.Click('Replace selected (1)'), 'one place');
        end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('1 file(s)');
      FApp.ClickAsync('Apply'); { a question that comes by mistake must not stop the test }
      WaitBanner('close these forms first: ' + pNames + '. ');
      Assert.IsFalse(FApp.HasControl('Yes'), 'no question');
      Assert.AreEqual(Before, Files, 'nothing is written');
      { the user closes the form; the one without a link stays open }
      TFile.WriteAllLines(OpenList, [Other]);
      FApp.ClickAsync('Apply');
      Assert.IsTrue(FApp.WaitControl('Yes'), 'closed: the question comes');
      FApp.Click('Yes');
      WaitBanner('Applied.');
      Assert.AreNotEqual(Before, Files, 'now it is written');
      Assert.AreEqual(OldOpen, TFontReplSample.FormText(ChangeFileExt(Opened, '.dfm')), 'the file of the other form is as it was');
      Assert.AreEqual(pChanged + ';', FApp.Text('edtReloaded'), 'only the changed file is reloaded');
    end);
end;

procedure TDLV290FontIdeTest.Gui_ParentWithOpenChild;
begin
  RefusedWhileOpen('BaseForm.Font', 'FrBase.dfm', 'FrChild.pas', 'FrChild', True);
end;

procedure TDLV290FontIdeTest.Gui_ParentWithOpenUnchangedGrandchild;
begin
  RefusedWhileOpen('BaseForm.Font', 'FrBase.dfm', 'FrGrand.pas', 'FrGrand', False);
end;

procedure TDLV290FontIdeTest.Gui_FrameWithOpenHost;
begin
  RefusedWhileOpen('LabelPart.Font', 'FaPart.dfm', 'FrHost.pas', 'FrHost', False);
end;

procedure TDLV290FontIdeTest.FormsToCloseRules;
const
  { Mid has no form of its own; Sub inherits from Host, which carries Part }
  ROWS = '["form","C:\\P\\Base.dfm","TBase"],["form","C:\\P\\Child.dfm","TChild"],["form","C:\\P\\Part.dfm","TPart"],["form","C:\\P\\Host.dfm","THost"],' +
    '["form","C:\\P\\Sub.dfm","TSub"],["form","C:\\P\\Free.dfm","TFree"],["part","C:\\P\\Host.dfm","TPart"],' +
    '["class","TBase","TForm"],["class","TMid","Base.TBASE"],["class","TChild","TMid"],["class","TSub","THost"],["class","TFree","TForm"]';
  OPEN: TArray<string> = ['c:\p\base.pas', 'C:\P\Child.pas', 'C:\P\Part.pas', 'C:\P\Host.pas', 'C:\P\Sub.pas', 'C:\P\Free.pas'];
begin
  var Links: TFormLinks:= ParseFormLinks(0, '{"rows":[' + ROWS + '],"stale":false,"truncated":false}');
  Assert.IsTrue(Links.Known);
  var Held: TFunc<string, string>:=
    function(pChanged: string): string
    begin
      Result:= string.Join(' ', FormsToClose([pChanged], OPEN, Links)).Replace('C:\P\', '', [rfReplaceAll, rfIgnoreCase]);
    end;
  Assert.AreEqual('base.pas Child.pas', Held('C:\P\Base.dfm'));
  Assert.AreEqual('Part.pas Host.pas Sub.pas', Held('C:\P\Part.dfm'));
  Assert.AreEqual('Free.pas', Held('C:\P\Free.dfm'));
  Assert.AreEqual('base.pas', Held('C:\P\Base.pas'), 'code of a form: only the form itself');
  Assert.AreEqual('', Held('C:\P\Tools.pas'), 'code without a form');
  Assert.AreEqual(Length(OPEN), Length(FormsToClose(['C:\P\New.dfm'], OPEN, Links)), 'a changed form the index does not have');
  Assert.AreEqual('C:\Q\Other.pas', string.Join(' ', FormsToClose(['C:\P\Tools.pas'], ['C:\Q\Other.pas'], Links)), 'an open form the index does not have');
  Assert.AreEqual(Length(OPEN), Length(FormsToClose(['C:\P\Tools.pas'], OPEN, Default(TFormLinks))), 'no index');
  Assert.AreEqual('', OpenFormsRefusal('Replace Font', nil, True));
  Assert.Contains(OpenFormsRefusal('Replace Font', ['C:\P\A.pas', 'C:\P\B.dfm'], True), 'close these forms first: A, B.');
  Assert.Contains(OpenFormsRefusal('Replace Font', ['C:\P\A.pas'], False), 'index');
end;

procedure TDLV290FontIdeTest.FormLinksNotKnown;
begin
  Assert.IsTrue(ParseFormLinks(0, '{"rows":[],"stale":false,"truncated":false}').Known, 'control');
  Assert.IsFalse(ParseFormLinks(1, '{"rows":[],"stale":false,"truncated":false}').Known, 'exit code');
  Assert.IsFalse(ParseFormLinks(0, '{"rows":[],"stale":true,"truncated":false}').Known, 'stale');
  Assert.IsFalse(ParseFormLinks(0, '{"rows":[],"stale":false,"truncated":true}').Known, 'cut');
  Assert.IsFalse(ParseFormLinks(0, '{"rows":[]}').Known, 'no word about the age');
  Assert.IsFalse(ParseFormLinks(0, '{"rows":[["form","x"]],"stale":false,"truncated":false}').Known, 'another shape');
  Assert.IsFalse(ParseFormLinks(0, 'error').Known, 'no JSON');
end;

procedure TDLV290FontIdeTest.Gui_SizesChangeOnlyWhenAsked;
begin
  NeedHarness;
  InWindow(FHarness, [TDLPaths.EngineExe, FView, FProject, FUnsaved, LIGHT],
    procedure
    begin
      OpenPlaces('8=9');
      var FormA:= TPath.Combine(FWork, 'FrBin.dfm');
      var OldA:= TFontReplSample.FormText(FormA);
      WithPage(procedure(pPage: TDLPageClick) begin Assert.IsTrue(pPage.Click('Replace selected (1)'), 'one place'); end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('1 file(s)');
      FApp.ClickAsync('Apply');
      Assert.IsTrue(FApp.WaitControl('Yes'), 'the question');
      FApp.Click('Yes');
      WaitBanner('Applied.');
      { LabelA has the same height and another font: it stays }
      var At:= OldA.IndexOf('object LabelB');
      Assert.AreEqual(OldA.Substring(0, At) + OldA.Substring(At).Replace(OLD_VALUE, NEW_VALUE).Replace('Font.Height = -11', 'Font.Height = -12'),
        TFontReplSample.FormText(FormA));
    end);
end;

procedure TDLV290FontIdeTest.Gui_ConsoleHasSizes;
begin
  InWindow(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FBase, 'state.json'), '--project', FProject, '--view-host', FView],
    procedure
    begin
      Assert.IsTrue(FApp.WaitText('lblStatus', 'project opened'), FApp.Text('lblStatus'));
      FApp.SelectPage('pcMain', CHARTS_TAB);
      Assert.IsTrue(FApp.WaitShown('cboChartQuestion'), 'the Charts tab');
      FApp.SelectCombo('cboChartQuestion', 'Project: Fonts');
      Assert.IsFalse(FApp.Shown('edtChartSizes'), 'the list of fonts has no sizes');
      FApp.Click('btnChartShow');
      Assert.IsTrue(FApp.WaitText('lblStatus', 'shown:'), FApp.Text('lblStatus'));
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Click('Arial'); end), 'the list of fonts');
          Assert.IsTrue(pPage.Click('Replace this font'));
        end);
      Assert.IsTrue(FApp.WaitText('edtChartTarget', 'Arial'), 'the font is filled in');
      Assert.IsTrue(FApp.WaitShown('edtChartSizes'), 'the sizes');
      FApp.SetText('edtChartTo', 'Segoe UI');
      FApp.SetText('edtChartSizes', '8=9');
      FApp.Click('btnChartShow');
      Assert.IsTrue(FApp.WaitText('lblStatus', 'font-replace.html'), FApp.Text('lblStatus') + ' / ' + FApp.Text('memChartAnswer'));
      Assert.Contains(FApp.Text('edtChartCommand'), '--size-map 8=9');
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Click('Tick none'); end), 'the page with the places');
          Assert.IsTrue(pPage.Click('BinForm.LabelB.Font') or pPage.Click('LabelB.Font'));
          Assert.IsTrue(pPage.Click('Replace selected (1)'));
        end);
      Assert.IsTrue(FApp.WaitControl('btnConfirmRun'), 'the question: ' + FApp.Text('lblStatus'));
      Assert.Contains(FApp.Text('edtConfirmCommand'), '--size-map 8=9');
      FApp.Click('btnConfirmRun');
      Assert.IsTrue(FApp.WaitText('lblStatus', 'replaced;'), FApp.Text('lblStatus') + ' / ' + FApp.Text('memChartAnswer'));
      Assert.Contains(TFontReplSample.FormText(TPath.Combine(FWork, 'FrBin.dfm')), 'Font.Height = -12');
    end);
end;

procedure TDLV290FontIdeTest.Gui_ProgramEndAndStart;
var
  Page: string;
begin
  NeedHarness;
  var Program_: string:= TPath.Combine(FWork, 'RunOrder.dpr');
  for var Path in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\run-order')) do TFile.Copy(Path, TPath.Combine(FWork, TPath.GetFileName(Path)));
  InWindow(FHarness, [TDLPaths.EngineExe, FView, Program_, FUnsaved, 'light'],
    procedure
    begin
      FApp.Click('btnProgramEnd');
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Read('document.title') = 'Program end - RunOrder'; end), 'the end: ' + pPage.Read('document.title'));
          Assert.IsTrue(pPage.Click('Text'), 'the text view');
          Assert.AreEqual('', FApp.Text('edtReloaded'), 'control: nothing was opened so far');
          Assert.IsTrue(pPage.Click('RoBeta: finalization'), 'a step');
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.Text('edtReloaded').StartsWith('RoBeta.pas:'); end), FApp.Text('edtReloaded'));
          Assert.IsTrue(pPage.Click('Program start'), 'the link to the other page');
        end);
      WithPage(
        procedure(pPage: TDLPageClick)
        begin
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= pPage.Read('document.title') = 'Program start - RunOrder'; end), 'the start: ' + pPage.Read('document.title'));
          Assert.IsTrue(pPage.Click('Text'), 'the text view');
          Assert.IsTrue(pPage.Click('RoGamma: initialization'), 'a step');
          Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.Text('edtReloaded').StartsWith('RoGamma.pas:'); end), FApp.Text('edtReloaded'));
        end);
    end);
  var Request: TFontPageRequest:= Default(TFontPageRequest);
  Request.Project:= Program_;
  Request.ProgramSide:= 'end';
  Page:= FontPagePath(Request);
  Assert.IsTrue(TFile.Exists(Page), Page);
  Assert.IsTrue(TFile.Exists(ChangeFileExt(Page, '') + '-start.html'), 'the other page stands beside it');
  TDirectory.Delete(TPath.GetDirectoryName(Page), True);
end;

procedure TDLV290FontIdeTest.ProgramStartAndEndEntries;
begin
  var Menu: string:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.Contains(Menu, 'AddWrappedItem(SubReports, ''' + PROGRAM_START_CAPTION + ''', InvokeProgramStart);');
  Assert.Contains(Menu, 'AddWrappedItem(SubReports, ''' + PROGRAM_END_CAPTION + ''', InvokeProgramEnd);');
  var AtEnd: TFontPageRequest:= Default(TFontPageRequest);
  AtEnd.Project:= 'C:\My Work\App.dproj';
  AtEnd.ProgramSide:= 'end';
  Assert.AreEqual('"C:\dl\drag-lint.exe" run-order end --project "C:\My Work\App.dproj" --html --output C:\t\e.html',
    FontPageCmdLine('C:\dl\drag-lint.exe', AtEnd, 'C:\t\e.html'));
  var AtStart: TFontPageRequest:= AtEnd;
  AtStart.ProgramSide:= 'start';
  Assert.Contains(FontPageCmdLine('x', AtStart, 'y'), ' run-order start ');
  Assert.AreNotEqual(FontPagePath(AtStart), FontPagePath(AtEnd));
end;

procedure TDLV290FontIdeTest.QuestionFits;
begin
  NeedHarness;
  var Answer:= TPath.Combine(FBase, 'fit.txt');
  TDLGuiApp.OnOwnDesktop(procedure begin TDLProcess.Run(FHarness, ['--fit', Answer], FBase, RUN_MS); end);
  var Lines:= TFile.ReadAllLines(Answer);
  Assert.AreEqual<Integer>(4, Length(Lines));
  var Small:= 0;
  for var Line in Lines do
  begin
    var Parts:= Line.Split([' '], 3);
    Assert.AreEqual('', Parts[2].Trim, Line);
    Assert.IsTrue(Parts[1].ToInteger > Small, 'it grows with the resolution: ' + Line);
    Small:= Parts[1].ToInteger;
  end;
end;

procedure TDLV290FontIdeTest.ChoiceFault(const pTo, pSizes, pFault: string);
begin
  var Fault:= FontChoiceFault('Arial', pTo, pSizes);
  if pFault = '' then Assert.AreEqual('', Fault) else Assert.Contains(Fault, pFault);
end;

procedure TDLV290FontIdeTest.CommandLines;
begin
  var Fonts:= Default(TFontPageRequest);
  Fonts.Project:= 'C:\My Work\App.dproj';
  Assert.AreEqual('"C:\dl\drag-lint.exe" font-report --project "C:\My Work\App.dproj" --html --output C:\t\f.html',
    FontPageCmdLine('C:\dl\drag-lint.exe', Fonts, 'C:\t\f.html'));
  var Change:= Fonts;
  Change.FromFont:= 'MS "Odd" Sans';
  Change.ToFont:= 'Tahoma';
  Assert.AreEqual('"C:\dl\drag-lint.exe" font-replace --project "C:\My Work\App.dproj" --from "MS \"Odd\" Sans" --to Tahoma --html --output C:\t\f.html',
    FontPageCmdLine('C:\dl\drag-lint.exe', Change, 'C:\t\f.html'), 'no --size-map: sizes stay');
  var Sized:= Change;
  Sized.SizeMap:= '8=9';
  Assert.Contains(FontPageCmdLine('x', Sized, 'y'), ' --size-map 8=9 ');
  var Spec:= FontReplaceSpec('x', Sized, 'C:\t\s.txt', 2);
  Assert.AreEqual('--project|C:\My Work\App.dproj|--from|MS "Odd" Sans|--to|Tahoma|--size-map|8=9|--select|C:\t\s.txt', string.Join('|', Spec.FixedArgs));
  Assert.Contains(Spec.ApplyQuestion, '2 places');
  Assert.Contains(Spec.ApplyQuestion, '8=9');
  Assert.Contains(FontReplaceSpec('x', Change, 's', 1).ApplyQuestion, 'Every size stays');
  var Other:= Fonts;
  Other.Project:= 'D:\Old\App.dproj';
  Assert.AreNotEqual(FontPagePath(Fonts), FontPagePath(Other), 'two projects of the same name');
  Assert.AreNotEqual(FontPagePath(Change), FontPagePath(Sized));
  Assert.AreNotEqual(FontPagePath(Fonts), FontPagePath(Change));
  Assert.StartsWith(TPath.GetTempPath, FontPagePath(Fonts));  // dl-hyg:ok compares a name; nothing is written
end;

procedure TDLV290FontIdeTest.Bridge_ChooseFont;
var
  Event: TChartEvent;
begin
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"choose-font","font":"MS Sans Serif"}', Event));
  Assert.AreEqual(Ord(cekChooseFont), Ord(Event.Kind));
  Assert.AreEqual('MS Sans Serif', Event.Font);
  for var Text in ['{"v":1,"kind":"choose-font"}', '{"v":1,"kind":"choose-font","font":""}', '{"v":1,"kind":"choose-font","font":7}',
    '{"v":2,"kind":"choose-font","font":"Arial"}'] do
    Assert.IsFalse(DecodeChartEvent(Text, Event), Text);
end;

procedure TDLV290FontIdeTest.MenuEntry;
begin
  var Menu:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.Contains(Menu, 'AddWrappedItem(SubReports, ''' + FONT_REPORT_CAPTION + ''', InvokeProjectFonts);');
  for var Name in ['dclDragLintWizard.dpk', 'dclDragLintWizard.dproj'] do
  begin
    var Text:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\' + Name));
    Assert.Contains(Text, 'DragLint.Plugin.FontReport.pas', Name);
    Assert.Contains(Text, 'DragLint.Plugin.FontReportIde.pas', Name);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290FontIdeTest);

end.