program CodeMapHarness;
{ SAVEDMAP29-B (2.9): the pages about maps of the plugin (DragLint.Plugin.CodeMaps) in a window of their own, with the real chart
  panel and the real engine. What RAD Studio adds is replaced: the index of the active project is an argument, and the editor that
  opens a declaration is an edit.

  CodeMapHarness.exe <engine> <viewer> <index> light|dark

  Every control carries the window property 'dl:<name>' for DLT.GuiDriver. }
{$R *.res}
uses
  Winapi.Windows,
  System.SysUtils, System.Classes,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.CodeMaps,
  DragLint.Plugin.ThemeHook;

const
  ARG_THEME = 4;
  ROW = 25;
  VIEW_TOP = ROW * 2;
  VIEW_WIDTH = 980;
  VIEW_HEIGHT = 600;

type
  THarnessForm = class(TForm)
  private
    FView: TChartView;
    FPages: TCodeMapPages;
    FOpened: TEdit;
    procedure MapsClick(pSender: TObject);
  public
    constructor CreateHarness;
    destructor Destroy; override;
    procedure MarkAll;
  end;

function IsDark: Boolean;
begin
  Result:= ParamStr(ARG_THEME) = 'dark';
end;

constructor THarnessForm.CreateHarness;
begin
  inherited CreateNew(nil);
  Caption:= 'CodeMapHarness';
  ClientWidth:= VIEW_WIDTH;
  ClientHeight:= VIEW_TOP + VIEW_HEIGHT;
  var Button: TButton:= TButton.Create(Self);
  Button.Name:= 'btnMaps';
  Button.Caption:= CODE_MAPS_CAPTION;
  Button.Parent:= Self;
  Button.SetBounds(0, 0, ROW * 8, ROW);
  Button.OnClick:= MapsClick;
  FOpened:= TEdit.Create(Self);
  FOpened.Name:= 'edtOpened';
  FOpened.Text:= '';
  FOpened.Parent:= Self;
  FOpened.SetBounds(0, ROW, VIEW_WIDTH, ROW);
  FView:= TChartView.Create(Self);
  FView.Name:= 'pnlView';
  FView.Parent:= Self;
  FView.SetBounds(0, VIEW_TOP, VIEW_WIDTH, VIEW_HEIGHT);
  FView.OnFindHost:= function: string begin Result:= ParamStr(2); end;
  FView.OnOpenSource:= procedure(const pFile: string; pLine: Integer) begin FOpened.Text:= Format('%s:%d', [pFile, pLine]); end;
  var Host: TCodeMapHost:= Default(TCodeMapHost);
  Host.Engine:= function: string begin Result:= ParamStr(1); end;
  Host.Index:= function: string begin Result:= ParamStr(3); end;
  Host.Show:= FView.ShowBundle;
  FPages:= TCodeMapPages.Create(Host);
  FView.OnCodeMap:= procedure(const pEvent: TChartEvent) begin FPages.Click(FView.ShownPage, pEvent); end;
end;

destructor THarnessForm.Destroy;
begin
  FreeAndNil(FView); { ends the viewer }
  FPages.Free;
  inherited Destroy;
end;

procedure THarnessForm.MapsClick(pSender: TObject);
begin
  FPages.ShowList;
end;

procedure THarnessForm.MarkAll;
begin
  for var I: Integer:= 0 to ControlCount - 1 do
    if Controls[I] is TWinControl then SetProp(TWinControl(Controls[I]).Handle, PChar('dl:' + Controls[I].Name), 1);
  SetProp(Handle, 'dl:MainForm', 1);
end;

begin
  Application.Initialize;
  var Look: TThemeHooks:= Default(TThemeHooks);
  Look.Dark:= IsDark;
  SetThemeHooks(Look);
  var Main: THarnessForm:= THarnessForm.CreateHarness;
  try
    ShowWindow(Main.Handle, SW_SHOWNOACTIVATE);
    Main.Visible:= True;
    Main.MarkAll;
    while not Application.Terminated and Main.Visible do Application.HandleMessage;
  finally
    Main.Free;
  end;
end.
