unit DLT.V300formv16.Pages;

/// <summary>Form Check in the RAD Studio plugin: drag-lint > Form Check > This form / All forms of the project / Realign preview, the way
/// from a finding to its control, and the way from the preview to the written form.</summary>
/// <remarks>Category v300formv16. FormPageHarness.dpr runs DragLint.Plugin.FormCheck with the real viewer (WebView2), engine and dialog on
/// a desktop of its own. The project is tests\lint-project\visualrealign with its library units as members. What only RAD Studio can show:
/// the menu itself, the designer, and the reload of an open form.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.GuiDriver,
  DLT.V270Fonts27.PageClick;

type
  /// <summary>The three menu entries.</summary>
  [TestFixture]
  [Category('v300formv16')]
  TDLTV300FormPagesTest = class
  strict private
    FBase, FWork, FProject, FView, FUnsaved: string;
    FHarness, FBuildText: string;
    FApp: TDLGuiApp;
    function Browser: string;
    function FormFile(const pName: string): string;
    procedure InWindow(const pForm, pTheme: string; const pBody: TProc);
    procedure WithPage(const pBody: TProc<TDLPageClick>);
    procedure WaitPage(const pExpression, pWanted: string);
    procedure WaitShown;
    procedure ClickPlace(const pControl: string);
    procedure WaitBanner(const pText: string);
  public
    /// <summary>Compiles the harness once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Writes and indexes the sample project and makes an own copy of the viewer.</summary>
    [Setup] procedure Setup;
    /// <summary>This form: the page has the findings of this form only; a click on a line selects its control in the designer; a control
    /// the designer cannot show opens as text. In the dark theme.</summary>
    [Test] procedure Gui_ThisFormJumpsToTheControl;
    /// <summary>A line of a binary form leads to the same control as in its text twin.</summary>
    [Test] procedure Gui_BinaryFormJumpsToTheControl;
    /// <summary>All forms of the project: every form with findings is there, whatever form is in front.</summary>
    [Test] procedure Gui_AllForms;
    /// <summary>Realign preview: nothing is written before Yes; a form with unsaved changes is refused with its name; after Yes the
    /// form has the planned numbers, is loaded again, and the page is drawn again without the button.</summary>
    [Test] procedure Gui_RealignWritesAfterYes;
    /// <summary>A unit saved after the last index run: the realign page and its dialog bring the index up to date themselves, so nothing
    /// is refused as 'newer than the index'. While another run writes the index, as RAD Studio's own does after a save, they wait for it.</summary>
    [Test] procedure Gui_RealignAfterASave;
    /// <summary>The changed lines of `form-realign --preview-json` are the ones --apply writes; refusals have no lines.</summary>
    [Test] procedure PreviewJson;
    /// <summary>The command lines: quoted, each page with its own file, never inside the project, never with --apply.</summary>
    [Test] procedure CommandLines;
    /// <summary>An open form that inherits from the changed one must be closed; the changed one itself may stay open.</summary>
    [Test] procedure OpenHeirs;
    /// <summary>The message of the realign page.</summary>
    [Test] procedure Bridge_RealignForms;
    /// <summary>The three entries stand under drag-lint > Form Check; both units are in the package.</summary>
    [Test] procedure MenuEntries;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.FormCheck,
  DragLint.Plugin.FormDeps,
  DragLint.Plugin.RefactorDialogModel;

const
  AREA = 'V300formv16';
  FIXTURES = 'tests\dltester\areas\v300formv16\fixtures';
  SAMPLE = 'tests\lint-project\visualrealign';
  PLUGIN_SRC = 'src\delphi-plugin';
  HARNESS = 'FormPageHarness';
  MEMBERS: array[0..6] of string = ('System.Classes', 'Vcl.Controls', 'Vcl.Forms', 'Vcl.StdCtrls', 'Vcl.ExtCtrls', 'uMoves', 'uGrow');
  WAIT_MS = 240000; { the first browser of an idle test on a full machine needed more than a minute }
  STEP_MS = 200;
  OTHER_RUN_MS = 6000;
  LIGHT = 'light';
  DARK = 'dark';
  NO_FORM = '-';
  TAIL_LINES = 15;
  HAS_BUTTON = 'String(!!document.getElementById("write")&&!document.getElementById("write").hidden)';
  { whether the page has the finding of one control, and its link }
  HAS_PLACE = 'String([...document.querySelectorAll("li")].some(l=>l.textContent.includes("%s ")))';
  CLICK_PLACE = '(()=>{const e=[...document.querySelectorAll("li")].find(l=>l.textContent.includes("%s "));if(!e)return "none";e.querySelector(".rule a").click();return "clicked";})()';

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Deadline:= GetTickCount64 + WAIT_MS;
  repeat
    if pCondition() then Exit(True);
    TThread.Sleep(STEP_MS);
  until GetTickCount64 > Deadline;
  Result:= False;
end;

procedure TDLTV300FormPagesTest.SetupFixture;
begin
  FHarness:= '';
  if not TT4eDcc.Available then Exit;
  var Work:= TDLTemp.NewTestDir(AREA, 'harness');
  var Plug:= TDLPaths.Repo(PLUGIN_SRC);
  var Units:= Plug;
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

procedure TDLTV300FormPagesTest.Setup;
begin
  FBase:= TDLTemp.NewTestDir(AREA, 'pages');
  FWork:= TPath.Combine(FBase, 'a b');
  TDirectory.CreateDirectory(FWork);
  var Uses_:= '';
  var Items:= '';
  for var Name in MEMBERS do
  begin
    var Folder:= TDLPaths.Repo(SAMPLE + (if Name.StartsWith('u') then '\app\' else '\lib\'));
    TFile.Copy(Folder + Name + '.pas', TPath.Combine(FWork, Name + '.pas'));
    if TFile.Exists(Folder + Name + '.dfm') then TFile.Copy(Folder + Name + '.dfm', FormFile(Name));
    Uses_:= Uses_ + (if Uses_ = '' then '' else ',') + sLineBreak + '  ' + Name + ' in ''' + Name + '.pas''';
    Items:= Items + '<DCCReference Include="' + Name + '.pas"/>';
  end;
  TFile.WriteAllText(TPath.Combine(FWork, 'Sample.dpr'), 'program Sample;' + sLineBreak + 'uses' + Uses_ + ';' + sLineBreak + 'begin' + sLineBreak + 'end.' + sLineBreak);
  FProject:= TPath.Combine(FWork, 'Sample.dproj');
  TFile.WriteAllText(FProject, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Sample.dpr</MainSource></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>' + Items + '</ItemGroup></Project>');
  FView:= TPath.Combine(FBase, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView);
  var Loader:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)));
  FUnsaved:= TPath.Combine(FBase, 'unsaved.txt');
  var Built:= TDLEngine.Run(['index', '--project', FProject, '--db', TPath.Combine(FWork, '_D-RAG\Sample.sqlite')], FWork);
  Assert.AreEqual(0, Integer(Built.ExitCode), Built.Both);
end;

function TDLTV300FormPagesTest.Browser: string;
begin
  Result:= TPath.Combine(FBase, 'browser');
end;

function TDLTV300FormPagesTest.FormFile(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName + '.dfm');
end;

procedure TDLTV300FormPagesTest.InWindow(const pForm, pTheme: string; const pBody: TProc);
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  Assert.AreNotEqual('', FHarness, FBuildText);
  TDLPageClick.PrepareBrowser(Browser);
  try
    TDLGuiApp.OnOwnDesktop(
      procedure
      begin
        FApp:= TDLGuiApp.Create(FHarness, [TDLPaths.EngineExe, FView, FProject, pForm, FUnsaved, pTheme]);
        try
          pBody();
          Assert.AreEqual('inside', FApp.Text('edtControl'), 'control: a queued call is seen');
          Assert.AreEqual('', FApp.Text('edtQueued'), 'no window opens inside a queued call: that stops RAD Studio');
        finally
          FreeAndNil(FApp);
        end;
      end);
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

{ The page on screen now; the browser must have written down where it listens. }
procedure TDLTV300FormPagesTest.WithPage(const pBody: TProc<TDLPageClick>);
begin
  var Page: TDLPageClick:= nil;
  var Why:= '';
  var Listens:= WaitFor(
    function: Boolean
    begin
      try
        Page:= TDLPageClick.Create(Browser);
      except  // dl:ok try-except-swallowed@ef6a -- the browser is not listening yet, the wait asks again; the last refusal is in the message below
        on E: Exception do Why:= E.ClassName + ': ' + E.Message;
      end;
      Result:= Page <> nil;
    end);
  Assert.IsTrue(Listens, 'the browser listens; ' + Why);
  try
    pBody(Page);
  finally
    Page.Free;
  end;
end;

procedure TDLTV300FormPagesTest.WaitPage(const pExpression, pWanted: string);
begin
  WithPage(
    procedure(pPage: TDLPageClick)
    begin
      var Got:= '';
      WaitFor(function: Boolean begin Got:= pPage.Read(pExpression); Result:= Got = pWanted; end);
      Assert.AreEqual(pWanted, Got, pExpression);
    end);
end;

{ Until the plugin knows which page is on screen: the browser shows a page, and takes clicks on it, before it says that the page is loaded,
  and the plugin does not take a click on a page it does not know for one of its own. }
procedure TDLTV300FormPagesTest.WaitShown;
begin
  WithPage(
    procedure(pPage: TDLPageClick)
    begin
      var OnScreen:= pPage.Read('decodeURIComponent(location.pathname)').Substring(1).Replace('/', '\');
      Assert.AreNotEqual('', OnScreen, 'the browser names its page');
      WaitFor(function: Boolean begin Result:= SameText(OnScreen, FApp.Text('edtShown')); end);
      Assert.AreEqual(OnScreen, FApp.Text('edtShown'), True, 'the plugin knows the page on screen');
    end);
end;

procedure TDLTV300FormPagesTest.ClickPlace(const pControl: string);
begin
  WaitPage(Format(HAS_PLACE, [pControl]), 'true');
  WaitShown;
  WaitPage(Format(CLICK_PLACE, [pControl]), 'clicked');
end;

procedure TDLTV300FormPagesTest.WaitBanner(const pText: string);
begin
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.Text('edtBanner').Contains(pText); end), 'wanted "' + pText + '", got "' + FApp.Text('edtBanner') + '"');
end;

procedure TDLTV300FormPagesTest.Gui_ThisFormJumpsToTheControl;
begin
  InWindow(FormFile('uMoves'), DARK,
    procedure
    begin
      FApp.Click('btnForm');
      WaitPage('document.querySelector("h1")?document.querySelector("h1").textContent:""', 'Form Check: MovesForm');
      Assert.AreEqual(FormFile('uMoves'), FApp.Text('edtAsked'), 'a form with unsaved changes is saved first');
      WaitPage('matchMedia("(prefers-color-scheme: dark)").matches?"dark":"light"', DARK);
      ClickPlace('HitShift');
      Assert.IsTrue(FApp.WaitText('edtPlace', 'uMoves.dfm|HitShift'), FApp.Text('edtPlace'));
      ClickPlace('HitDown');
      Assert.IsTrue(FApp.WaitText('edtPlace', 'uMoves.dfm|line '), FApp.Text('edtPlace'));
    end);
end;

procedure TDLTV300FormPagesTest.Gui_BinaryFormJumpsToTheControl;
begin
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(FormFile('uMoves')));
  var Stored:= TBytesStream.Create;
  try
    ObjectTextToResource(Text, Stored);
    TFile.WriteAllBytes(FormFile('uMoves'), Copy(Stored.Bytes, 0, Stored.Size));
  finally
    Stored.Free;
    Text.Free;
  end;
  var Built:= TDLEngine.Run(['index', '--project', FProject, '--db', TPath.Combine(FWork, '_D-RAG\Sample.sqlite')], FWork);
  Assert.AreEqual(0, Integer(Built.ExitCode), Built.Both);
  InWindow(FormFile('uMoves'), LIGHT,
    procedure
    begin
      FApp.Click('btnForm');
      ClickPlace('HitShift');
      Assert.IsTrue(FApp.WaitText('edtPlace', 'uMoves.dfm|HitShift'), FApp.Text('edtPlace'));
    end);
end;

procedure TDLTV300FormPagesTest.Gui_AllForms;
begin
  InWindow(NO_FORM, LIGHT,
    procedure
    begin
      FApp.Click('btnProject');
      WaitPage('[...document.querySelectorAll("section[id^=f]>h2")].map(h=>h.textContent).sort().join(",")', 'GrowForm,MovesForm');
      Assert.AreEqual('', FApp.Text('edtAsked'), 'the project is read from the files');
      ClickPlace('HitGrow');
      Assert.IsTrue(FApp.WaitText('edtPlace', 'uGrow.dfm|HitGrow'), FApp.Text('edtPlace'));
    end);
end;

procedure TDLTV300FormPagesTest.Gui_RealignWritesAfterYes;
begin
  InWindow(FormFile('uMoves'), DARK,
    procedure
    begin
      var Before:= TFile.ReadAllText(FormFile('uMoves'));
      var Other:= TFile.ReadAllText(FormFile('uGrow'));
      TFile.WriteAllText(FUnsaved, FormFile('uMoves'));
      FApp.Click('btnRealign');
      WaitPage(HAS_BUTTON, 'true');
      WaitPage('String(document.querySelectorAll("h2").length)', '1');
      WaitShown;
      WithPage(procedure(pPage: TDLPageClick) begin Assert.IsTrue(pPage.Click('Write these changes'), 'the button'); end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('1 file(s)');
      Assert.AreEqual(Before, TFile.ReadAllText(FormFile('uMoves')), 'the preview writes nothing');
      FApp.ClickAsync('Apply');
      WaitBanner('unsaved changes');
      Assert.Contains(FApp.Text('edtBanner'), 'uMoves.dfm');
      Assert.IsFalse(FApp.HasControl('Yes'), 'no question for something that cannot be done');
      Assert.AreEqual(Before, TFile.ReadAllText(FormFile('uMoves')), 'refused: nothing is written');
      TFile.Delete(FUnsaved);
      FApp.ClickAsync('Apply');
      Assert.IsTrue(FApp.WaitControl('No'), 'the question');
      FApp.Click('No');
      WaitBanner('Not applied');
      Assert.AreEqual(Before, TFile.ReadAllText(FormFile('uMoves')), 'No writes nothing');
      FApp.ClickAsync('Apply');
      Assert.IsTrue(WaitFor(function: Boolean begin Result:= FApp.HasControl('Yes'); end), 'the question again');
      FApp.Click('Yes');
      WaitBanner('Applied.');
      Assert.AreNotEqual(Before, TFile.ReadAllText(FormFile('uMoves')), 'written');
      Assert.AreEqual(Other, TFile.ReadAllText(FormFile('uGrow')), 'the other form is not touched');
      Assert.AreEqual('uMoves.dfm;', FApp.Text('edtReloaded'), 'the written form is loaded again');
      FApp.Click('Close');
      WaitPage('document.body.textContent.includes("0 can be repaired")?"none left":"some left"', 'none left');
      WaitPage(HAS_BUTTON, 'false');
    end);
end;

procedure TDLTV300FormPagesTest.Gui_RealignAfterASave;
begin
  var UnitFile:= FormFile('uMoves').Replace('.dfm', '.pas');
  var Save: TProc:= procedure begin TFile.AppendAllText(UnitFile, '{ saved }' + sLineBreak); end;
  Save();
  var Stale:= TDLEngine.Run(['form-realign', '--project', FProject, '--form', FormFile('uMoves')], FWork);
  Assert.Contains(Stale.Both, 'newer than the index', 'control: the engine alone refuses');
  InWindow(FormFile('uMoves'), LIGHT,
    procedure
    begin
      var Lock:= CreateFile(PChar(TPath.Combine(FWork, '_D-RAG\Sample.sqlite.indexing.lock')), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_FLAG_DELETE_ON_CLOSE, 0);
      Assert.IsTrue(Lock <> INVALID_HANDLE_VALUE, 'control: the index is taken');
      try
        FApp.Click('btnRealign');
        TThread.Sleep(OTHER_RUN_MS);
        Assert.IsFalse(TFile.Exists(TPath.Combine(Browser, 'EBWebView\DevToolsActivePort')), 'no page while another run writes the index');
      finally
        CloseHandle(Lock);
      end;
      WaitPage('String(document.body.textContent.includes("can be repaired"))', 'true');
      WaitPage('String(document.body.textContent.includes("newer than the index"))', 'false');
      WaitPage(HAS_BUTTON, 'true');
      WaitShown;
      Save();
      WithPage(procedure(pPage: TDLPageClick) begin Assert.IsTrue(pPage.Click('Write these changes'), 'the button'); end);
      Assert.IsTrue(FApp.WaitControl('Apply'), 'the refactoring dialog');
      WaitBanner('1 file(s)');
      FApp.Click('Close');
    end);
end;

procedure TDLTV300FormPagesTest.PreviewJson;
begin
  var Command: TArray<string>:= ['form-realign', '--project', FProject, '--form'];
  var Shown:= TDLEngine.Run(Command + [FormFile('uMoves'), '--preview-json'], FWork);
  Assert.AreEqual(0, Integer(Shown.ExitCode), Shown.Both);
  var Doc:= ParseRefactorPreview(Shown.StdOut);
  Assert.IsTrue(Doc.Valid, Doc.ParseError);
  Assert.IsFalse(Doc.Refused);
  Assert.AreEqual(FormFile('uMoves'), string.Join('|', Doc.Paths));
  Assert.Contains(Doc.ApplyCmd, '--apply');
  Assert.DoesNotContain(Doc.ApplyCmd, '--preview-json');
  var Wanted: TArray<string>:= nil;
  for var Hunk in Doc.Files[0].Hunks do
    for var Line in Hunk.Text.Split([#10]) do
      if Line.StartsWith('+') then Wanted:= Wanted + [Line.Substring(1)];
  Assert.IsTrue(Length(Wanted) > 0, 'changed lines');
  var Old:= TFile.ReadAllLines(FormFile('uMoves'));
  Assert.AreEqual(0, Integer(TDLEngine.Run(Command + [FormFile('uMoves'), '--apply'], FWork).ExitCode));
  var New:= TFile.ReadAllLines(FormFile('uMoves'));
  var Written: TArray<string>:= nil;
  for var I:= 0 to High(New) do
    if New[I] <> Old[I] then Written:= Written + [New[I]];
  Assert.AreEqual(string.Join(#10, Written), string.Join(#10, Wanted));
  Assert.AreEqual(0, Integer(Length(ParseRefactorPreview(TDLEngine.Run(Command + [FormFile('uGrow'), '--preview-json'], FWork).StdOut).Files)), 'only a refused finding');
  for var Wrong in ['--json', '--html', '--apply', '--undo'] do
    Assert.AreEqual(2, Integer(TDLEngine.Run(['form-realign', '--project', FProject, '--preview-json', Wrong], FWork).ExitCode), Wrong);
end;

procedure TDLTV300FormPagesTest.CommandLines;
begin
  var All:= Default(TFormPageRequest);
  All.Project:= 'C:\My Work\App.dproj';
  var One:= All;
  One.Form:= 'C:\My Work\Order.dfm';
  Assert.AreEqual('"C:\dl\drag-lint.exe" form-check --project "C:\My Work\App.dproj" --html C:\t\f.html', FormPageCmdLine('C:\dl\drag-lint.exe', All, 'C:\t\f.html'));
  Assert.AreEqual('"C:\dl\drag-lint.exe" form-check "C:\My Work\Order.dfm" --project "C:\My Work\App.dproj" --html C:\t\f.html',
    FormPageCmdLine('C:\dl\drag-lint.exe', One, 'C:\t\f.html'));
  var Realign:= One;
  Realign.Realign:= True;
  Assert.AreEqual('"C:\dl\drag-lint.exe" form-realign --project "C:\My Work\App.dproj" --form "C:\My Work\Order.dfm" --html --output C:\t\f.html',
    FormPageCmdLine('C:\dl\drag-lint.exe', Realign, 'C:\t\f.html'));
  var Spec:= FormRealignSpec('x', Realign);
  Assert.AreEqual('--project|C:\My Work\App.dproj|--form|C:\My Work\Order.dfm', string.Join('|', Spec.FixedArgs));
  Assert.Contains(Spec.ApplyQuestion, 'Order.dfm');
  Assert.Contains(FormRealignSpec('x', All).ApplyQuestion, 'the forms of App.dproj');
  Assert.AreNotEqual(FormPagePath(All), FormPagePath(One));
  Assert.AreNotEqual(FormPagePath(One), FormPagePath(Realign));
  Assert.StartsWith(TPath.GetTempPath, FormPagePath(All));  // dl-hyg:ok compares a name; nothing is written
end;

procedure TDLTV300FormPagesTest.OpenHeirs;
const
  ROWS = '["form","C:\\P\\Base.dfm","TBase"],["form","C:\\P\\Child.dfm","TChild"],["form","C:\\P\\Free.dfm","TFree"],["class","TChild","TBase"]';
  BASE = 'C:\P\Base.pas';
  FREE = 'C:\P\Free.pas';
  CHANGED: TArray<string> = ['C:\P\Base.dfm'];
begin
  var Links: TFormLinks:= ParseFormLinks(0, '{"rows":[' + ROWS + '],"stale":false,"truncated":false}');
  Assert.IsTrue(Links.Known, 'control');
  Assert.AreEqual('', OpenHeirsFault(CHANGED, nil, Links));
  Assert.AreEqual('', OpenHeirsFault(CHANGED, [BASE, FREE], Links), 'the changed form and one without a link stay open');
  Assert.Contains(OpenHeirsFault(CHANGED, [BASE, 'C:\P\Child.pas', FREE], Links), 'close these forms first: Child. ');
  Assert.AreEqual('', OpenHeirsFault(CHANGED, [BASE], Default(TFormLinks)), 'only the changed form is open: no index is needed');
  Assert.Contains(OpenHeirsFault(CHANGED, [BASE, FREE], Default(TFormLinks)), 'close these forms first: Free. The project index');
end;

procedure TDLTV300FormPagesTest.Bridge_RealignForms;
var
  Event: TChartEvent;
begin
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"realign-forms"}', Event));
  Assert.AreEqual(Ord(cekRealignForms), Ord(Event.Kind));
  Assert.IsFalse(DecodeChartEvent('{"v":2,"kind":"realign-forms"}', Event), 'another version');
end;

procedure TDLTV300FormPagesTest.MenuEntries;
begin
  var Menu:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\DragLint.Plugin.Editor.pas'), TEncoding.ANSI);
  Assert.Contains(Menu, 'SubFormCheck.Caption:= ''' + FORM_CHECK_MENU + ''';');
  for var Entry in [FORM_CHECK_THIS_CAPTION, FORM_CHECK_ALL_CAPTION, FORM_REALIGN_CAPTION] do
    Assert.Contains(Menu, 'AddWrappedItem(SubFormCheck, ''' + Entry + '''', Entry);
  for var Name in ['dclDragLintWizard.dpk', 'dclDragLintWizard.dproj'] do
  begin
    var Text:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN_SRC + '\' + Name));
    Assert.Contains(Text, 'DragLint.Plugin.FormCheck.pas', Name);
    Assert.Contains(Text, 'DragLint.Plugin.FormCheckIde.pas', Name);
    Assert.Contains(Text, 'DragLint.Plugin.MessageLoop.pas', Name);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FormPagesTest);

end.