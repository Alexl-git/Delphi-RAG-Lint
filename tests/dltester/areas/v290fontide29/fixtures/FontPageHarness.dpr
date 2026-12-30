program FontPageHarness;
{ FONTIDE29 (2.9): the font pages of the plugin (DragLint.Plugin.FontReport) in a window of their own, with the real chart panel, the
  real engine and the real refactoring dialog. What RAD Studio adds is replaced: the active project is an argument, and the editors
  with unsaved changes are the lines of a text file.

  FontPageHarness.exe <engine> <viewer> <project> <file with unsaved paths> light|dark [<file with the open forms> <index>]
  FontPageHarness.exe --fit <result file>    lays the font question out at 96, 120, 144 and 192 dpi

  Every control carries the window property 'dl:<name>' for DLT.GuiDriver; one without a name has its caption instead. }
{$R *.res}
uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.IOUtils, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  FitMeasure,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ThemeHook;

const
  MARK_MS = 100;
  LONG_PROJECT = 'C:\Work\AccountingAndOrdersForLargeCompanies.dproj';
  LONG_FONT = 'Segoe UI Variable Display Semib';

type
  THarnessForm = class(TForm)
  private
    FView: TChartView;
    FPages: TFontPages;
    FBanner, FReloaded: TEdit;
    FMarks: TTimer;
    function NewEdit(const pName: string; pTop: Integer): TEdit;
    procedure MarkAll(pSender: TObject);
    procedure MarkControl(pControl: TWinControl);
    procedure ReportClick(pSender: TObject);
    procedure ProgramEndClick(pSender: TObject);
    function Preview(const pSpec: TRefactorDialogSpec): Boolean;
  public
    constructor CreateHarness;
    destructor Destroy; override;
  end;

function UiFont(out pName: string; out pSize: Integer): Boolean;
begin
  pName:= FontName;
  pSize:= FontSize;
  Result:= True;
end;

function IsDark: Boolean;
begin
  Result:= ParamStr(5) = 'dark';
end;

function OpenForms: TArray<string>;
begin
  Result:= if FileExists(ParamStr(6)) then TFile.ReadAllLines(ParamStr(6)) else nil;
end;

function IsUnsaved(const pPath: string): Boolean;
begin
  Result:= False;
  if FileExists(ParamStr(4)) then
    for var Line in TFile.ReadAllLines(ParamStr(4)) do
      if SameText(Line.Trim, pPath) then Exit(True);
end;

constructor THarnessForm.CreateHarness;
begin
  inherited CreateNew(nil);
  Caption:= 'FontPageHarness';
  SetBounds(0, 0, 1000, 700);
  var Button: TButton:= TButton.Create(Self);
  Button.Name:= 'btnReport';
  Button.Caption:= 'Fonts of the project';
  Button.Parent:= Self;
  Button.SetBounds(0, 0, 200, 25);
  Button.OnClick:= ReportClick;
  Button:= TButton.Create(Self);
  Button.Name:= 'btnProgramEnd';
  Button.Caption:= 'Program end';
  Button.Parent:= Self;
  Button.SetBounds(200, 0, 200, 25);
  Button.OnClick:= ProgramEndClick;
  FBanner:= NewEdit('edtBanner', 25);
  FReloaded:= NewEdit('edtReloaded', 50);
  FView:= TChartView.Create(Self);
  FView.Name:= 'pnlView';
  FView.Parent:= Self;
  FView.SetBounds(0, 80, 980, 560);
  FView.OnOpenSource:= procedure(const pFile: string; pLine: Integer) begin FReloaded.Text:= ExtractFileName(pFile) + ':' + pLine.ToString; end;
  FView.OnFindHost:= function: string begin Result:= ParamStr(2); end;
  var Host: TFontPageHost:= Default(TFontPageHost);
  Host.Engine:= function: string begin Result:= ParamStr(1); end;
  Host.Project:= function: string begin Result:= ParamStr(3); end;
  Host.Show:= FView.ShowBundle;
  Host.Preview:= Preview;
  Host.OpenForms:= OpenForms;
  Host.Index:= function(pProject: string): string begin Result:= ParamStr(7); end;
  FPages:= TFontPages.Create(Host);
  FView.OnChooseFont:= procedure(const pFont: string) begin FPages.ChooseFont(FView.ShownPage, pFont); end;
  FView.OnReplaceFonts:= procedure(const pPlan: string; const pIds: TArray<string>) begin FPages.ReplaceSelected(FView.ShownPage, pPlan, pIds); end;
  FMarks:= TTimer.Create(Self);
  FMarks.Interval:= MARK_MS;
  FMarks.OnTimer:= MarkAll;
end;

destructor THarnessForm.Destroy;
begin
  FreeAndNil(FView); { ends the viewer }
  FPages.Free;
  inherited Destroy;
end;

function THarnessForm.NewEdit(const pName: string; pTop: Integer): TEdit;
begin
  Result:= TEdit.Create(Self);
  Result.Name:= pName;
  Result.Text:= '';
  Result.Parent:= Self;
  Result.SetBounds(0, pTop, 980, 25);
end;

procedure THarnessForm.ProgramEndClick(pSender: TObject);
begin
  FPages.ShowRunOrder('end');
end;

procedure THarnessForm.ReportClick(pSender: TObject);
begin
  FPages.ShowReport;
end;

{ What RunIdeRefactorDialog does, with the names of the reloaded files in an edit. }
function THarnessForm.Preview(const pSpec: TRefactorDialogSpec): Boolean;
begin
  var Applied: Boolean:= False;
  var Before: TDiskStamps:= nil;
  ShowSharedRefactorDialog(pSpec, DefaultRefactorRunner(), IsUnsaved,
    procedure(const pFiles: TArray<string>)
    begin
      Before:= StampFiles(pFiles);
    end,
    function(pExitCode: Integer; const pOutput: string; const pFiles: TArray<string>): string
    begin
      Applied:= True;
      var Names: string:= '';
      for var Path in PlanReload(Before, pFiles, IsUnsaved).Reload do Names:= Names + ExtractFileName(Path) + ';';
      FReloaded.Text:= Names;
      Result:= '';
    end);
  Result:= Applied;
end;

procedure THarnessForm.MarkControl(pControl: TWinControl);
begin
  for var I: Integer:= 0 to pControl.ControlCount - 1 do
    if pControl.Controls[I] is TWinControl then
    begin
      var Child: TWinControl:= TWinControl(pControl.Controls[I]);
      var Key: string:= Child.Name;
      if (Key = '') and (Child is TButton) then Key:= string(TButton(Child).Caption).Replace('&', '');
      if (Key <> '') and Child.HandleAllocated then SetProp(Child.Handle, PChar('dl:' + Key), 1);
      MarkControl(Child);
    end;
end;

procedure THarnessForm.MarkAll(pSender: TObject);
begin
  for var I: Integer:= 0 to Screen.FormCount - 1 do
  begin
    MarkControl(Screen.Forms[I]);
    if Screen.Forms[I] is TRefactorDialog then FBanner.Text:= TRefactorDialog(Screen.Forms[I]).BannerText;
  end;
end;

procedure Fit;
begin
  var Text: string:= '';
  for var PPI in RESOLUTIONS do
  begin
    var Form: TFontChoiceForm:= TFontChoiceForm.CreateFor(LONG_PROJECT, LONG_FONT, PPI);
    try
      Text:= Text + Format('%d %d %s'#13#10, [PPI, Form.ClientHeight, Faults(Form, PPI)]);
    finally
      Form.Free;
    end;
  end;
  TFile.WriteAllText(ParamStr(2), Text);
end;

begin
  Application.Initialize;
  FontName:= 'Segoe UI';
  FontSize:= 9;
  if ParamStr(1) = '--fit' then
  begin
    var Hooks: TThemeHooks:= Default(TThemeHooks);
    Hooks.UiFont:= UiFont;
    SetThemeHooks(Hooks);
    Fit;
    Exit;
  end;
  var Look: TThemeHooks:= Default(TThemeHooks);
  Look.Dark:= IsDark;
  SetThemeHooks(Look);
  var Main: THarnessForm:= THarnessForm.CreateHarness;
  try
    ShowWindow(Main.Handle, SW_SHOWNOACTIVATE);
    Main.Visible:= True;
    Main.MarkAll(nil);
    SetProp(Main.Handle, 'dl:MainForm', 1);
    while not Application.Terminated and Main.Visible do Application.HandleMessage;
  finally
    Main.Free;
  end;
end.