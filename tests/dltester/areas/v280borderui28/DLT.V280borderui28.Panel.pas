unit DLT.V280borderui28.Panel;

/// <summary>"Sent by" and "Handled by" on screen: the panel in this process, and the launched DL Console with the real engine.</summary>
/// <remarks>Every window opens on a desktop of its own.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Clicks and scaling.</summary>
  [TestFixture]
  [Category('v280borderui28')]
  TDLTV280BorderUi28PanelTest = class
  public
    /// <summary>A double click on a handler of another project opens its file and line, once.</summary>
    /// <param name="pPPI">96, 144, 192.</param>
    [TestCase('100', '96')]
    [TestCase('150', '144')]
    [TestCase('200', '192')]
    procedure DoubleClick_OpensTheOtherProject(pPPI: Integer);
    /// <summary>The filled branches are open, and the rows keep the colours of the tree.</summary>
    [Test] procedure Branches_AreOpen;
    /// <summary>DL Console on a program of a group: the constant shows both sides, Enter opens the file of the other program; in both themes.</summary>
    /// <param name="pTheme">light or dark.</param>
    [TestCase('light', 'light')]
    [TestCase('dark', 'dark')]
    procedure Console_BothSides(const pTheme: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Vcl.ComCtrls,
  Vcl.Forms,
  Winapi.Messages,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.T4fs1.Common,
  DLT.V280border28.Fixture,
  DLT.V280borderui28.Session,
  DLT.V280callview28.FakeEngine,
  DragLint.Plugin.CallView,
  DragLint.Plugin.CallViewPanel;

const
  WINDOW_SIZE = 500;
  AFTER_REST_MS = 200;
  WAIT_MS = 60000;

procedure Pump(pMs: Cardinal);
begin
  var Until_:= GetTickCount64 + pMs;
  repeat
    Application.ProcessMessages;
    Sleep(5);
  until GetTickCount64 >= Until_;
end;

{ The panel with the constant on screen; pBody gets the tree and the places that were opened. }
procedure OnPanel(pPPI: Integer; const pBody: TProc<TTreeView, TStringList>);
begin
  TDLGuiApp.OnOwnDesktop(procedure
    begin
      var Opened:= TStringList.Create;
      var Form:= TForm.CreateNew(nil);
      try
        var Engine:= TFakeEngine.Create;
        var Panel:= TCallViewPanel.CreateIn(Form, Engine);
        Panel.OnOpen:= procedure(const pFile: string; pLine: Integer)
          begin
            Opened.Add(Format('%s:%d', [pFile, pLine]));
          end;
        Form.ScaleForPPI(pPPI);
        Form.ClientWidth:= MulDiv(WINDOW_SIZE, pPPI, USER_DEFAULT_SCREEN_DPI);
        Form.ClientHeight:= Form.ClientWidth;
        Form.Show;
        Panel.Session.MoveTo('C:\w\uProto.pas', 8, 1);
        Pump(CALL_VIEW_REST_MS + AFTER_REST_MS);
        Engine.Answer('callView', CONSTANT_VIEW);
        Engine.Answer('callViewBorder', CONSTANT_BORDER);
        Engine.Answer('callViewUses', NO_ROWS);
        Engine.Answer('callViewReach', REACHED);
        pBody(Panel.FindComponent('tvCallView') as TTreeView, Opened);
      finally
        Form.Free;
        Opened.Free;
      end;
    end);
end;

function NodeOf(pTree: TTreeView; const pPrefix: string): TTreeNode;
begin
  for Result in pTree.Items do
    if Result.Text.StartsWith(pPrefix) then
      Exit;
  Result:= nil;
end;

procedure TDLTV280BorderUi28PanelTest.DoubleClick_OpensTheOtherProject(pPPI: Integer);
begin
  OnPanel(pPPI, procedure(pTree: TTreeView; pOpened: TStringList)
    begin
      var Row:= NodeOf(pTree, 'uServer.TServer.Handle');
      Assert.IsNotNull(Row, 'the handler is listed');
      var Area:= Row.DisplayRect(True);
      Assert.IsTrue(pTree.ClientRect.Contains(Area.TopLeft), 'on screen without scrolling');
      var Where:= MakeLParam(Area.Left + 10, Area.CenterPoint.Y);
      PostMessage(pTree.Handle, WM_LBUTTONDOWN, MK_LBUTTON, Where);
      PostMessage(pTree.Handle, WM_LBUTTONUP, 0, Where);
      PostMessage(pTree.Handle, WM_LBUTTONDBLCLK, MK_LBUTTON, Where);
      PostMessage(pTree.Handle, WM_LBUTTONUP, 0, Where);
      Pump(AFTER_REST_MS);
      Assert.AreEqual('C:\w\server\uServer.pas:51', pOpened.CommaText);
    end);
end;

procedure TDLTV280BorderUi28PanelTest.Branches_AreOpen;
begin
  OnPanel(USER_DEFAULT_SCREEN_DPI, procedure(pTree: TTreeView; pOpened: TStringList)
    begin
      Assert.IsTrue(NodeOf(pTree, 'Sent by (1)').Expanded);
      Assert.IsTrue(NodeOf(pTree, 'Handled by (1)').Expanded);
      Assert.IsTrue(pTree.Color < 0, 'a system colour, which a theme maps');
    end);
end;

function WaitLog(const pFile, pPart: string): Boolean;
begin
  var Until_:= GetTickCount64 + WAIT_MS;
  repeat
    if TFile.Exists(pFile) and TFile.ReadAllText(pFile).Contains(pPart) then
      Exit(True);
    Sleep(100);
  until GetTickCount64 > Until_;
  Result:= False;
end;

procedure TDLTV280BorderUi28PanelTest.Console_BothSides(const pTheme: string);
const
  MANIFEST_VARIABLE = 'DRAGLINT_MANIFEST';
begin
  var Fx:= TBorderFx.Create;
  try
    SetEnvironmentVariable(MANIFEST_VARIABLE, PChar(Fx.Config));
    { the console looks for the index where the naming rule puts it; the manifest has the same project there }
    TDLGuiApp.OnOwnDesktop(procedure
      begin
        var App:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--theme', pTheme, '--engine', TDLPaths.EngineExe, '--state', Fx.P('unit.json'), '--project',
          Fx.P('client\Client.dpr'), '--open-log', Fx.P('unit.log'), '--show', 'outline --in "' + Fx.P('client\uClient.pas') + '"']);
        try
          Assert.IsTrue(App.WaitText('lblStatus', 'uClient.pas: ready'), App.Text('lblStatus'));
          App.SetText('edtFileSymbol', 'uProto.TCommand.cmdLoad');
          App.Click('btnFileSymbol');
          Assert.IsTrue(App.WaitText('lblCallViewTitle', 'uProto.TCommand.cmdLoad'), App.Text('lblCallViewTitle'));
          { callers (none), the group, Sent by + 1, Handled by + 1, uses + 2, events, tests }
          Assert.IsTrue(App.WaitTreeCount('tvCallView', 11), App.TreeCount('tvCallView').ToString);
          App.SelectTreeItem('tvCallView', 'uServer.TServer.Handle');
          App.PressKey('tvCallView', VK_RETURN);
          Assert.IsTrue(WaitLog(Fx.P('unit.log'), Format('uServer.pas:%d', [TT4s1.LineOf(Fx.Text('server\uServer.pas'), CASE_LOAD)])), 'the handler opens in the editor');
        finally
          App.Free;
        end;
      end);
  finally
    SetEnvironmentVariable(MANIFEST_VARIABLE, nil);
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280BorderUi28PanelTest);

end.