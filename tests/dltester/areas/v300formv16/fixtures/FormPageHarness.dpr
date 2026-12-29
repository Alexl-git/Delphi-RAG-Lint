program FormPageHarness;
{ FORM-V16 (2.10): the Form Check pages of the plugin (DragLint.Plugin.FormCheck) in a window of their own, with the real chart panel, the
  real engine and the real refactoring dialog. What RAD Studio adds is replaced: the project and the form in front are arguments, the
  editors with unsaved changes are the lines of a text file, and the designer writes what it was asked to show into an edit.

  FormPageHarness.exe <engine> <viewer> <project> <form in front or -> <file with unsaved paths> light|dark

  Every control carries the window property 'dl:<name>' for DLT.GuiDriver; one without a name has its caption instead. }
{$R *.res}
uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.IOUtils,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.FormCheck,
  DragLint.Plugin.IndexJob,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ThemeHook;

const
  MARK_MS = 100;
  STACK_DEPTH = 60;
  { more than the machine code of CheckSynchronize, less than the distance to anything that could call this program }
  ROUTINE_SIZE = $800;

type
  THarnessForm = class(TForm)
  private
    FView: TChartView;
    FPages: TFormCheckPages;
    FBanner, FReloaded, FPlace, FQueued, FAsked, FControl, FShown: TEdit;
    FMarks: TTimer;
    function NewEdit(const pName: string): TEdit;
    procedure NewButton(const pName: string; pClick: TNotifyEvent);
    procedure MarkAll(pSender: TObject);
    procedure MarkControl(pControl: TWinControl);
    procedure FormClick(pSender: TObject);
    procedure ProjectClick(pSender: TObject);
    procedure RealignClick(pSender: TObject);
    procedure ShowPage(const pPage, pTitle: string; pMode: TChartTabMode);
    procedure RealignForms(pSender: TObject);
    function Preview(const pSpec: TRefactorDialogSpec): Boolean;
  public
    constructor CreateHarness;
    destructor Destroy; override;
  end;

function CaptureStack(pSkip, pCount: DWORD; pFrames, pHash: Pointer): Word; stdcall; external kernel32 name 'RtlCaptureStackBackTrace';

{ Whether the caller runs inside a queued or synchronized call: RAD Studio stops when a window opens there. }
function InsideSynchronize: Boolean;
var
  Frames: array[0..STACK_DEPTH - 1] of NativeUInt;
begin
  Result:= False;
  var Start: NativeUInt:= NativeUInt(@CheckSynchronize);
  for var I: Integer:= 0 to CaptureStack(0, STACK_DEPTH, @Frames, nil) - 1 do
    if (Frames[I] > Start) and (Frames[I] < Start + ROUTINE_SIZE) then Exit(True);
end;

function IsDark: Boolean;
begin
  Result:= ParamStr(6) = 'dark';
end;

function IsUnsaved(const pPath: string): Boolean;
begin
  Result:= False;
  if FileExists(ParamStr(5)) then
    for var Line in TFile.ReadAllLines(ParamStr(5)) do
      if SameText(Line.Trim, pPath) then Exit(True);
end;

constructor THarnessForm.CreateHarness;
begin
  inherited CreateNew(nil);
  Caption:= 'FormPageHarness';
  SetBounds(0, 0, 1000, 800);
  NewButton('btnForm', FormClick);
  NewButton('btnProject', ProjectClick);
  NewButton('btnRealign', RealignClick);
  FBanner:= NewEdit('edtBanner');
  FReloaded:= NewEdit('edtReloaded');
  FPlace:= NewEdit('edtPlace');
  FQueued:= NewEdit('edtQueued');
  FControl:= NewEdit('edtControl');
  FAsked:= NewEdit('edtAsked');
  FShown:= NewEdit('edtShown');
  FView:= TChartView.Create(Self);
  FView.Name:= 'pnlView';
  FView.Parent:= Self;
  FView.SetBounds(0, 250, 980, 500);
  FView.OnFindHost:= function: string begin Result:= ParamStr(2); end;
  var Host: TFormCheckHost:= Default(TFormCheckHost);
  Host.Engine:= function: string begin Result:= ParamStr(1); end;
  Host.CurrentForm:= function: string begin Result:= if ParamStr(4) = '-' then '' else ParamStr(4); end;
  Host.Project:= function(pForm: string): string begin Result:= ParamStr(3); end;
  Host.SaveFirst:= function(pForm: string): Boolean begin FAsked.Text:= pForm; Result:= True; end;
  Host.Show:= ShowPage;
  Host.Preview:= Preview;
  Host.OpenForms:= function: TArray<string> begin Result:= [ParamStr(4)]; end;
  Host.Index:= function(pProject: string): string begin Result:= ExtractFilePath(pProject) + '_D-RAG\' + ChangeFileExt(ExtractFileName(pProject), '.sqlite'); end;
  Host.Refresh:=
    function(pProject: string): TIndexRefresh
    begin
      Result.Db:= Host.Index(pProject);
      Result.CmdLine:= BuildProjectIndexCmdLine(ParamStr(1), pProject, Result.Db, '');
    end;
  Host.ShowForm:=
    function(pFile, pComponent: string): Boolean
    begin
      { the designer of this harness does not show this one: its line opens as text }
      Result:= pComponent <> 'HitDown';
      if Result then FPlace.Text:= ExtractFileName(pFile) + '|' + pComponent;
      if InsideSynchronize then FQueued.Text:= FQueued.Text + 'designer;';
    end;
  Host.ShowText:= procedure(pFile: string; pLine: Integer) begin FPlace.Text:= ExtractFileName(pFile) + '|line ' + IntToStr(pLine); end;
  FPages:= TFormCheckPages.Create(Host);
  FView.OnOpenSource:=
    procedure(const pFile: string; pLine: Integer)
    begin
      if not FPages.ShowPlace(FView.ShownPage, pFile, pLine) then FPlace.Text:= 'not a form: ' + ExtractFileName(pFile);
    end;
  FView.OnRealignForms:= RealignForms;
  { control of InsideSynchronize }
  TThread.ForceQueue(nil, procedure begin FControl.Text:= if InsideSynchronize then 'inside' else 'missed'; end);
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

function THarnessForm.NewEdit(const pName: string): TEdit;
begin
  Result:= TEdit.Create(Self);
  Result.Name:= pName;
  Result.Text:= '';
  Result.Parent:= Self;
  Result.SetBounds(0, 25 * (ControlCount - 1), 980, 25);
end;

procedure THarnessForm.NewButton(const pName: string; pClick: TNotifyEvent);
begin
  var Button: TButton:= TButton.Create(Self);
  Button.Name:= pName;
  Button.Parent:= Self;
  Button.SetBounds(0, 25 * (ControlCount - 1), 200, 25);
  Button.OnClick:= pClick;
end;

procedure THarnessForm.FormClick(pSender: TObject);
begin
  FPages.CheckForm;
end;

procedure THarnessForm.ProjectClick(pSender: TObject);
begin
  FPages.CheckProject;
end;

procedure THarnessForm.RealignClick(pSender: TObject);
begin
  FPages.PreviewRealign;
end;

procedure THarnessForm.ShowPage(const pPage, pTitle: string; pMode: TChartTabMode);
begin
  if InsideSynchronize then FQueued.Text:= FQueued.Text + 'page;';
  FView.ShowBundle(pPage, pTitle, pMode);
end;

procedure THarnessForm.RealignForms(pSender: TObject);
begin
  FPages.WriteRealign(FView.ShownPage);
end;

{ What RunIdeRefactorDialog does, with the names of the reloaded files in an edit. }
function THarnessForm.Preview(const pSpec: TRefactorDialogSpec): Boolean;
begin
  if InsideSynchronize then FQueued.Text:= FQueued.Text + 'dialog;';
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
  FShown.Text:= FView.ShownPage;
  for var I: Integer:= 0 to Screen.FormCount - 1 do
  begin
    MarkControl(Screen.Forms[I]);
    if Screen.Forms[I] is TRefactorDialog then FBanner.Text:= TRefactorDialog(Screen.Forms[I]).BannerText;
  end;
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
    Main.MarkAll(nil);
    SetProp(Main.Handle, 'dl:MainForm', 1);
    while not Application.Terminated and Main.Visible do Application.HandleMessage;
  finally
    Main.Free;
  end;
end.