unit DLT.V280callview28.Panel;

/// <summary>The callers view on screen (DragLint.Plugin.CallViewPanel): its layout at 100, 150 and 200 %, its keys and clicks, and
/// the launched DL Console with the real engine.</summary>
/// <remarks>Every window opens on a desktop of its own.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The panel in this process, with an engine of the test.</summary>
  [TestFixture]
  [Category('v280callview28')]
  TDLTV280CallView28PanelTest = class
  public
    /// <summary>Nothing is cut or overlaps, in a narrow window, with a long notice.</summary>
    /// <param name="pPPI">96, 144, 192.</param>
    [TestCase('100', '96')]
    [TestCase('150', '144')]
    [TestCase('200', '192')]
    procedure Layout_Fits(pPPI: Integer);
    /// <summary>The first two branches are open, a closed row asks for its level and opens when the answer is here.</summary>
    [Test] procedure Tree_OpensLevelByLevel;
    /// <summary>One click on a row opens its file and line, a click on the + does not; Enter opens too.</summary>
    [Test] procedure Click_OpensOnce;
    /// <summary>The button pins and says how to go back.</summary>
    [Test] procedure Pin_Button;
    /// <summary>A panel that is not on screen asks nothing.</summary>
    [Test] procedure Hidden_AsksNothing;
    /// <summary>The colours are the ones of the host's theme, and every control has a name.</summary>
    [Test] procedure Theme_NoFixedColour;
  end;

  /// <summary>The language server client both hosts use.</summary>
  [TestFixture]
  [Category('v280callview28')]
  TDLTV280CallView28ClientTest = class
  public
    /// <summary>The server gets its own pipes only. With a foreign one it would keep a command that runs beside it from ever
    /// ending: the reader waits for the last write end to close.</summary>
    [Test] procedure Start_HandsOverNoForeignPipe;
    /// <summary>The window stands in the drag-lint menu and under View > Tool Windows, and a stale item of an earlier install goes.</summary>
    [Test] procedure Menu_HasBothItems;
  end;

  /// <summary>The launched console: Current file tab, Calls page, real engine.</summary>
  [TestFixture]
  [Category('v280callview28')]
  TDLTV280CallView28ConsoleTest = class
  public
    /// <summary>The place handed over is shown with its callers; a typed name too; Enter on a row opens the editor.</summary>
    [Test] procedure Gui_CallsPage;
    /// <summary>The dark theme starts and shows the page.</summary>
    [Test] procedure Gui_Dark;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Winapi.Messages,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DLT.V280callview28.FakeEngine,
  DragLint.Plugin.CallView,
  DragLint.Plugin.CallViewPanel,
  DragLint.Plugin.LspClient;

const
  LONG_NOTICE = '"fileChanged":true';
  NARROW = 300;
  TEXT_PAD = 8;
  AFTER_REST_MS = 200;
  BUTTON_WIDTH_MIN = 70;
  WAIT_MS = 60000;
  DB_FILE = '_D-RAG\Small.sqlite';

type
  { A form with the panel, an engine of the test, and what was opened. }
  TBench = class
  public
    Form: TForm;
    Engine: TFakeEngine;
    Panel: TCallViewPanel;
    Opened: string;
    constructor Create(pPPI: Integer = USER_DEFAULT_SCREEN_DPI);
    destructor Destroy; override;
    class procedure Pump(pMs: Cardinal);
    procedure ShowMiddle(const pJson: string = MIDDLE);
    function Tree: TTreeView;
    function Named(const pName: string): TWinControl;
    procedure ClickAt(const pPoint: TPoint);
  end;

constructor TBench.Create(pPPI: Integer);
begin
  inherited Create;
  Engine:= TFakeEngine.Create;
  Form:= TForm.CreateNew(nil);
  Form.ClientWidth:= NARROW;  // dl:ok control-fixed-bounds@f60e -- REVIEWED 2026-12-25 CALLVIEW28: the narrow window in pixels is what the test measures; it is scaled a few lines below
  Form.ClientHeight:= NARROW;  // dl:ok control-fixed-bounds@9161 -- REVIEWED 2026-12-25 CALLVIEW28: the narrow window in pixels is what the test measures; it is scaled a few lines below
  Panel:= TCallViewPanel.CreateIn(Form, Engine);
  Panel.OnOpen:= procedure(const pFile: string; pLine: Integer)
    begin
      Opened:= Opened + Format('%s:%d;', [pFile, pLine]);
    end;
  Form.ScaleForPPI(pPPI); { the controls; the window itself keeps its size }
  Form.ClientWidth:= MulDiv(NARROW, pPPI, USER_DEFAULT_SCREEN_DPI);
  Form.ClientHeight:= Form.ClientWidth;
  Form.Show;
  Pump(0);
end;

destructor TBench.Destroy;
begin
  Form.Free;
  inherited;
end;

class procedure TBench.Pump(pMs: Cardinal);
begin
  var Until_:= GetTickCount64 + pMs;
  repeat
    Application.ProcessMessages;  // dl:ok processmessages-in-loop@6635 -- REVIEWED 2026-12-25 CALLVIEW28: the test plays the message loop of the program; nothing else runs in it
    Sleep(5);  // dl:ok sleep-in-vcl@365e -- REVIEWED 2026-12-25 CALLVIEW28: a test waits here for a time limit or another process; there is no user at this window
  until GetTickCount64 >= Until_;
end;

procedure TBench.ShowMiddle(const pJson: string);
begin
  Panel.Session.MoveTo('C:\w\uCore.pas', 32, 1);
  Pump(CALL_VIEW_REST_MS + AFTER_REST_MS);
  Engine.Answer('callView', pJson);
  Engine.Answer('callViewUses', NO_ROWS);
  Engine.Answer('callViewReach', REACHED);
end;

function TBench.Named(const pName: string): TWinControl;
begin
  Result:= Panel.FindComponent(pName) as TWinControl;
end;

function TBench.Tree: TTreeView;
begin
  Result:= Named('tvCallView') as TTreeView;
end;

procedure TBench.ClickAt(const pPoint: TPoint);
begin
  var Where:= MakeLParam(pPoint.X, pPoint.Y);
  PostMessage(Tree.Handle, WM_LBUTTONDOWN, MK_LBUTTON, Where);
  PostMessage(Tree.Handle, WM_LBUTTONUP, 0, Where);
  Pump(100);
end;

procedure OnBench(pPPI: Integer; const pBody: TProc<TBench>);
begin
  TDLGuiApp.OnOwnDesktop(procedure
    begin
      var Bench:= TBench.Create(pPPI);
      try
        pBody(Bench);
      finally
        Bench.Free;
      end;
    end);
end;

function TextWidthOf(pFont: TFont; const pText: string): Integer;
begin
  var Bitmap:= Vcl.Graphics.TBitmap.Create;
  try
    Bitmap.Canvas.Font.Assign(pFont);
    Result:= Bitmap.Canvas.TextWidth(pText);
  finally
    Bitmap.Free;
  end;
end;

procedure TDLTV280CallView28PanelTest.Layout_Fits(pPPI: Integer);
begin
  OnBench(pPPI, procedure(pBench: TBench)
    begin
      pBench.ShowMiddle(MIDDLE.Replace('"fileChanged":false', LONG_NOTICE));
      pBench.Pump(50);
      Assert.IsTrue(pBench.Named('btnCallViewPin').Width >= MulDiv(BUTTON_WIDTH_MIN, pPPI, USER_DEFAULT_SCREEN_DPI), 'control: the controls are scaled');
      for var Name in ['btnCallViewPin', 'btnCallViewRefresh'] do
      begin
        var Button:= pBench.Named(Name) as TButton;
        Assert.IsTrue(TextWidthOf(Button.Font, 'Refresh') + MulDiv(TEXT_PAD, pPPI, USER_DEFAULT_SCREEN_DPI) <= Button.Width, Name + ' text');
        Assert.IsTrue(Abs(Button.Font.Height) + TEXT_PAD <= Button.Height, Name + ' height');
        Assert.IsTrue(Button.Parent.ClientRect.Contains(Button.BoundsRect), Name + ' inside');
      end;
      var Title:= pBench.Named('lblCallViewTitle') as TStaticText;
      Assert.IsTrue(Title.BoundsRect.Right <= pBench.Named('btnCallViewPin').Left, 'title beside the buttons');
      Assert.IsTrue(Title.Width > 0, 'title has room');
      Assert.IsTrue(Abs(Title.Font.Height) <= Title.Height, 'title height');
      var Notice:= pBench.Named('lblCallViewNotice') as TStaticText;
      Assert.IsTrue(Notice.Visible, 'notice');
      Assert.IsTrue(Notice.Height >= 2 * Abs(Notice.Font.Height), 'the long notice has two lines');
      Assert.IsTrue(Notice.Top >= Title.Parent.BoundsRect.Bottom, 'notice below the title');
      Assert.IsTrue(pBench.Tree.Top >= Notice.BoundsRect.Bottom, 'tree below the notice');
      Assert.IsTrue(pBench.Tree.Height > pBench.Panel.Height div 2, 'the tree has most of the room');
    end);
end;

procedure TDLTV280CallView28PanelTest.Tree_OpensLevelByLevel;
begin
  OnBench(USER_DEFAULT_SCREEN_DPI, procedure(pBench: TBench)
    begin
      pBench.ShowMiddle;
      var Callers:= pBench.Tree.Items[0];
      Assert.AreEqual('Callers (2)', Callers.Text);
      Assert.IsTrue(Callers.Expanded, 'open');
      var Row:= Callers.Item[0];
      Assert.IsTrue(Row.HasChildren, 'a + before anybody asked');
      Row.Expand(False);
      Assert.AreEqual(1, pBench.Engine.Count('callViewLevel'));
      Assert.IsFalse(Row.Expanded, 'not before the answer');
      Assert.IsTrue(Row.Text.EndsWith(' ...'), Row.Text);
      pBench.Engine.Answer('callViewLevel', NO_ROWS);
      Assert.IsTrue(Row.Expanded, 'open now');
      Assert.AreEqual('Callers: none found in this index', Row.Item[0].Text);
      Assert.IsTrue(Callers.Expanded, 'what was open stays open');
    end);
end;

procedure TDLTV280CallView28PanelTest.Click_OpensOnce;
begin
  OnBench(USER_DEFAULT_SCREEN_DPI, procedure(pBench: TBench)
    begin
      pBench.ShowMiddle;
      var Row:= pBench.Tree.Items[0].Item[0];
      var Area:= Row.DisplayRect(True);
      pBench.ClickAt(Point(Area.Left + 10, Area.CenterPoint.Y));
      Assert.AreEqual('C:\w\uForm.pas:14;', pBench.Opened, 'one click');
      pBench.ClickAt(Point(Area.Left - 10, Area.CenterPoint.Y));
      Assert.AreEqual(1, pBench.Engine.Count('callViewLevel'), 'control: the + was hit');
      Assert.AreEqual('C:\w\uForm.pas:14;', pBench.Opened, 'the + opens no file');
      pBench.Tree.Selected:= pBench.Tree.Items[0].Item[1];
      SendMessage(pBench.Tree.Handle, WM_KEYDOWN, VK_RETURN, 0);
      Assert.EndsWith('uForm.dfm:4;', pBench.Opened, 'Enter');
    end);
end;

procedure TDLTV280CallView28PanelTest.Pin_Button;
begin
  OnBench(USER_DEFAULT_SCREEN_DPI, procedure(pBench: TBench)
    begin
      var Pin:= pBench.Named('btnCallViewPin') as TButton;
      Assert.AreEqual('Pin', Pin.Caption);
      Pin.Click;
      Assert.IsTrue(pBench.Panel.Session.Pinned);
      Assert.AreEqual('Unpin', Pin.Caption);
      Pin.Click;
      Assert.IsFalse(pBench.Panel.Session.Pinned);
    end);
end;

procedure TDLTV280CallView28PanelTest.Hidden_AsksNothing;
begin
  OnBench(USER_DEFAULT_SCREEN_DPI, procedure(pBench: TBench)
    begin
      pBench.Form.Hide;
      pBench.Panel.Session.MoveTo('C:\w\uCore.pas', 32, 1);
      pBench.Pump(4 * CALL_VIEW_REST_MS);
      Assert.AreEqual(0, Integer(pBench.Engine.Sent.Count), 'hidden');
      pBench.Form.Show;
      pBench.Pump(4 * CALL_VIEW_REST_MS);
      Assert.AreEqual(1, Integer(pBench.Engine.Sent.Count), 'on screen');
    end);
end;

procedure TDLTV280CallView28PanelTest.Theme_NoFixedColour;
begin
  OnBench(USER_DEFAULT_SCREEN_DPI, procedure(pBench: TBench)
    begin
      for var I:= 0 to pBench.Panel.ComponentCount - 1 do
      begin
        if pBench.Panel.Components[I] is TWinControl then
          Assert.IsTrue(pBench.Panel.Components[I].Name <> '', pBench.Panel.Components[I].ClassName + ' has a name');
      end;
      Assert.IsTrue(pBench.Tree.Color < 0, 'a system colour, which a theme maps');
      Assert.IsTrue(pBench.Tree.Font.Color < 0, 'its text too');
    end);
end;

{ TDLTV280CallView28ClientTest }

procedure TDLTV280CallView28ClientTest.Start_HandsOverNoForeignPipe;
begin
  var Security:= Default(TSecurityAttributes);
  Security.nLength:= SizeOf(Security);
  Security.bInheritHandle:= True;
  var ReadEnd, WriteEnd: THandle;
  Win32Check(CreatePipe(ReadEnd, WriteEnd, @Security, 0));
  var Client:= TDragLintLspClient.Create;
  try
    Assert.IsTrue(Client.Start(TDLPaths.EngineExe), Client.LastError);
    CloseHandle(WriteEnd);
    Assert.IsTrue(Client.IsAlive, 'control: the server runs');
    Assert.IsFalse(PeekNamedPipe(ReadEnd, nil, 0, nil, nil, nil), 'nobody else holds the write end');
    Assert.AreEqual(ERROR_BROKEN_PIPE, Integer(GetLastError));
  finally
    Client.Stop;
    Client.Free;
    CloseHandle(ReadEnd);
  end;
end;

procedure TDLTV280CallView28ClientTest.Menu_HasBothItems;
begin
  var Editor:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Editor.pas'));
  Assert.Contains(Editor, 'AddWrappedItem(RootMenu, ''drag-lint Callers (dockable)'', InvokeCallView);');
  Assert.Contains(Editor, 'GCallViewToolWinItem.Caption:= ''drag-lint Callers'';');
  Assert.Contains(Editor, 'RemoveChildrenByCaption(ToolWin, ''drag-lint Callers'');');
end;

{ TDLTV280CallView28ConsoleTest }

function NewProject: string;
begin
  Result:= TPath.Combine(TDLTemp.NewTestDir('V280CallView28', 'console'), 'a b');
  TDirectory.CreateDirectory(Result);
  TFile.WriteAllText(TPath.Combine(Result, 'Small.dpr'), 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'  Top;'#13#10'end.'#13#10);
  TFile.WriteAllText(TPath.Combine(Result, 'uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'procedure Low;'#13#10'procedure Middle;'#13#10
    + 'procedure Top;'#13#10'implementation'#13#10'procedure Low;'#13#10'begin'#13#10'end;'#13#10'procedure Middle;'#13#10'begin'#13#10'  Low;'#13#10
    + 'end;'#13#10'procedure Top;'#13#10'begin'#13#10'  Middle;'#13#10'end;'#13#10'end.'#13#10);
  var R:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'Small.dpr'), '--db', TPath.Combine(Result, DB_FILE)], Result);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

function WaitLog(const pFile, pPart: string): Boolean;
begin
  var Until_:= GetTickCount64 + WAIT_MS;
  repeat
    if TFile.Exists(pFile) and TFile.ReadAllText(pFile).Contains(pPart) then
      Exit(True);
    Sleep(100);  // dl:ok sleep-in-vcl@f48a -- REVIEWED 2026-12-25 CALLVIEW28: a test waits here for a time limit or another process; there is no user at this window
  until GetTickCount64 > Until_;
  Result:= False;
end;

procedure RunConsole(const pWork: string; const pMore: TArray<string>; const pBody: TProc<TDLGuiApp>);
begin
  TDLGuiApp.OnOwnDesktop(procedure
    begin
      var Args: TArray<string>:= ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(pWork, 'unit.json'), '--project',
        TPath.Combine(pWork, 'Small.dpr'), '--open-log', TPath.Combine(pWork, 'unit.log'), '--show',
        'outline --in "' + TPath.Combine(pWork, 'uSmall.pas') + '"'];
      var App:= TDLGuiApp.Create(DlConsoleExe, Args + pMore);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'uSmall.pas: ready'), App.Text('lblStatus'));
        pBody(App);
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV280CallView28ConsoleTest.Gui_CallsPage;
begin
  var Work:= NewProject;
  RunConsole(Work, [], procedure(pApp: TDLGuiApp)
    begin
      pApp.SetText('edtFileLine', '12');
      pApp.Click('btnFileShow');
      Assert.IsTrue(pApp.WaitText('lblCallViewTitle', 'uSmall.Middle'), 'the routine around line 12: ' + pApp.Text('lblCallViewTitle'));
      Assert.IsTrue(pApp.WaitTreeCount('tvCallView', 7), 'five branches, one caller, one callee: ' + pApp.TreeCount('tvCallView').ToString);
      pApp.SetText('edtFileSymbol', 'uSmall.Low');
      pApp.Click('btnFileSymbol');
      Assert.IsTrue(pApp.WaitText('lblCallViewTitle', 'uSmall.Low'), pApp.Text('lblCallViewTitle'));
      pApp.SelectTreeItem('tvCallView', 'uSmall.Middle');
      pApp.PressKey('tvCallView', VK_RETURN);
      Assert.IsTrue(WaitLog(TPath.Combine(Work, 'unit.log'), 'uSmall.pas:12'), 'the call opens in the editor');
      pApp.SetText('edtFileSymbol', 'NoSuchName');
      pApp.Click('btnFileSymbol');
      Assert.IsTrue(pApp.WaitText('lblCallViewTitle', 'NoSuchName is not in this index'), pApp.Text('lblCallViewTitle'));
    end);
end;

procedure TDLTV280CallView28ConsoleTest.Gui_Dark;
begin
  RunConsole(NewProject, ['--theme', 'dark'], procedure(pApp: TDLGuiApp)
    begin
      pApp.SetText('edtFileSymbol', 'uSmall.Low');
      pApp.Click('btnFileSymbol');
      Assert.IsTrue(pApp.WaitText('lblCallViewTitle', 'uSmall.Low'), pApp.Text('lblCallViewTitle'));
      Assert.IsTrue(pApp.TreeCount('tvCallView') > 0);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280CallView28PanelTest);
  TDUnitX.RegisterTestFixture(TDLTV280CallView28ClientTest);
  TDUnitX.RegisterTestFixture(TDLTV280CallView28ConsoleTest);

end.