unit DRagLint.Console.FormCheck;

/// <summary>The form check page of the DL Console: the forms of the project with their findings, a picture of the chosen form, what
/// another font, screen scaling or longer texts would do, and the repair of cut texts with a preview.</summary>
/// <remarks>Main thread only. Every answer comes from a run of the engine; a run can be cancelled. Forms are written only by
/// "Write repair", after a question that names each file, and never a file that is not in the question. The name of the feature
/// is in DRagLint.Report.FormCheckName. The layout is in the form file, so the check can judge this page too.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.ChartView,
  DRagLint.Console.FormCheckData,
  DRagLint.Console.Runner;

type
  /// <summary>The page.</summary>
  /// <remarks>Owns the engine run in progress and the viewer; freeing the page ends both.</remarks>
  TDLFormCheckPage = class(TFrame)
    pnlOptions: TPanel;
    lblFontFrom: TLabel;
    edtFontFrom: TEdit;
    lblFontTo: TLabel;
    cboFontTo: TComboBox;
    lblSizes: TLabel;
    edtSizes: TEdit;
    lblScale: TLabel;
    cboScale: TComboBox;
    lblGrowth: TLabel;
    cboGrowth: TComboBox;
    lblCompiler: TLabel;
    lblFontAs: TLabel;
    cboCompiler: TComboBox;
    edtFontAs: TEdit;
    btnFormCheck: TButton;
    btnFormCancel: TButton;
    btnFormPreview: TButton;
    btnFormRepair: TButton;
    btnFormBrowser: TButton;
    pbFormRun: TProgressBar;
    edtFormCommand: TEdit;
    lvForms: TListView;
    splForms: TSplitter;
    pnlShown: TPanel;
    pnlPicture: TPanel;
    splFindings: TSplitter;
    lvFormFindings: TListView;
    tmrFormRun: TTimer;
    /// <summary>Checks all forms with the change that is filled in.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFormCheckClick(Sender: TObject);
    /// <summary>Ends the run in progress.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFormCancelClick(Sender: TObject);
    /// <summary>Shows how the findings of the chosen form, or of all forms, would be repaired.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFormPreviewClick(Sender: TObject);
    /// <summary>Asks, then writes the repairs of the preview.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFormRepairClick(Sender: TObject);
    /// <summary>Opens the page on screen in the browser.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFormBrowserClick(Sender: TObject);
    /// <summary>Shows the findings and the picture of the chosen form.</summary>
    /// <param name="Sender">The list.</param>
    /// <param name="Item">The row.</param>
    /// <param name="Selected">True when the row was chosen, False when it lost the choice.</param>
    procedure lvFormsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Opens the form file in the editor at the finding.</summary>
    /// <param name="Sender">The list.</param>
    procedure lvFormFindingsDblClick(Sender: TObject);
    /// <summary>Takes the answer of the run in progress.</summary>
    /// <param name="Sender">The timer.</param>
    procedure tmrFormRunTimer(Sender: TObject);
  strict private
    type
      TRunKind = (rkCheck, rkPreview, rkApply);
      { A file of the preview as it was then. }
      TPreviewed = record
        FileName: string;
        Written: TDateTime;
      end;
    var
      FEngine: string;
      FDb: string;
      FView: TChartView;
      FIsViewUsed: Boolean;  { the viewer has a tab }
      FPage: string;         { the page to show }
      FRun: TDLEngineRun;
      FRunKind: TRunKind;
      FRunText: string;
      FRunPage: string;
      FRunStarted: TDateTime; { UTC }
      FAnswer: TDLFormAnswer;
      FPreviewed: TArray<TPreviewed>;
      FPreviewCompiler: string;
      FOnStatus: TGetStrProc;
      FOnFindHost: TFunc<string>;
    function WhatIf: TDLFormWhatIf;
    function ChosenForm: Integer;
    function PagesFolder: string;
    function ChangedSincePreview: string;
    procedure Status(const pText: string);
    procedure UpdateButtons;
    procedure Start(pKind: TRunKind; const pArgs: string);
    procedure CheckDone(pExit: Integer);
    procedure PreviewDone(pExit: Integer);
    procedure ApplyDone(pExit: Integer);
    procedure ShowForms;
    procedure ShowFindings(pForm: Integer);
    procedure ShowPicture(const pPage, pTitle: string);
    procedure ViewerMissing(const pPage: string);
  public
    /// <summary>Builds the page.</summary>
    /// <param name="AOwner">The window.</param>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Ends the engine run, if one is open.</summary>
    destructor Destroy; override;
    /// <summary>Tells the page which index to ask. Another index empties the lists and ends a run on the old one.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none found.</param>
    /// <param name="pDb">The database of the project bar; '' = none.</param>
    /// <remarks>A run that writes is not ended.</remarks>
    procedure Configure(const pEngine, pDb: string);
    /// <summary>Raised with the status text.</summary>
    property OnStatus: TGetStrProc read FOnStatus write FOnStatus;
    /// <summary>Answers the full path of drag-lint-view.exe; '' = not installed.</summary>
    property OnFindHost: TFunc<string> read FOnFindHost write FOnFindHost;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.IOUtils,
  System.Math,
  DragLint.Plugin.ChartHost,
  DRagLint.Report.FormCheckName,
  DRagLint.Console.Confirm,
  DRagLint.Console.Engine,
  DRagLint.Console.OpenAt;

const
  ALL_FORMS = -1;
  MS_PER_SECOND = 1000;
  OUT_FOLDER = 'drag-lint-reports';
  REPAIR_PAGE = 'repair.html';
  SCALES: array[0..6] of Integer = (0, 125, 150, 175, 200, 250, 300);
  GROWTHS: array[0..6] of Integer = (0, 10, 20, 30, 50, 75, 100);
  COMPILERS = '5,6,7,2005,2007,2009,2010,XE,XE2,XE3,XE4,XE5,XE6,XE7,XE8,10,10.1,10.2,10.3,10.4,11,12,13'; { as --target-compiler takes them }
  RUN_WORDS: array[Boolean] of string = ('reading the forms', 'writing the forms');

function PercentOf(const pValues: array of Integer; pIndex: Integer): Integer;
begin
  Result := if InRange(pIndex, 0, High(pValues)) then pValues[pIndex] else 0;
end;

procedure FillPercents(const pBox: TComboBox; const pValues: array of Integer);
begin
  for var Value: Integer in pValues do
    pBox.Items.Add(if Value = 0 then 'as it is' else Format('%d %%', [Value]));
  pBox.ItemIndex := 0;
end;

constructor TDLFormCheckPage.Create(AOwner: TComponent);
begin
  inherited;
  ParentFont := True;  { the form file names the font of the design for the check of this page; the window decides }
  FView := TChartView.Create(Self);
  FView.Name := 'pnlFormView';
  FView.Parent := pnlPicture;
  FView.Align := alClient;
  FView.Status := 'Press Check to see the forms of the project.';
  FView.OnFindHost :=
    function: string
    begin
      Result := if Assigned(FOnFindHost) then FOnFindHost() else '';
    end;
  FView.OnBrowse := ViewerMissing;
  FView.OnOpenSource := OpenAt;
  FView.OnLog := LogView;
  cboFontTo.Items.Assign(Screen.Fonts);
  FillPercents(cboScale, SCALES);
  FillPercents(cboGrowth, GROWTHS);
  cboCompiler.Items.Add('as the index says');
  for var Version: string in string(COMPILERS).Split([',']) do
    cboCompiler.Items.Add('Delphi ' + Version);
  cboCompiler.ItemIndex := 0;
  UpdateButtons;
end;

destructor TDLFormCheckPage.Destroy;
begin
  FreeAndNil(FRun);
  inherited;
end;

procedure TDLFormCheckPage.Status(const pText: string);
begin
  if Assigned(FOnStatus) then
    FOnStatus(pText);
end;

procedure TDLFormCheckPage.UpdateButtons;
begin
  var CanAsk: Boolean := (FRun = nil) and (FEngine <> '') and TFile.Exists(FDb);
  btnFormCheck.Enabled := CanAsk;
  btnFormPreview.Enabled := CanAsk;
  btnFormRepair.Enabled := CanAsk and (FPreviewed <> nil);
  btnFormCancel.Enabled := (FRun <> nil) and (FRunKind <> rkApply);  { half a write is worse than a finished one }
  btnFormBrowser.Enabled := FPage <> '';
  pbFormRun.Visible := FRun <> nil;
end;

procedure TDLFormCheckPage.Configure(const pEngine, pDb: string);
begin
  var Db: string := pDb.Trim;
  if (FEngine <> pEngine) or not SameText(FDb, Db) then
  begin
    if (FRun <> nil) and (FRunKind <> rkApply) then
    begin
      tmrFormRun.Enabled := False;
      FreeAndNil(FRun);
      Status(FORM_CHECK_TITLE + ': ended, another project was opened');
    end;
    FEngine := pEngine;
    FDb := Db;
    FAnswer := Default(TDLFormAnswer);
    FPreviewed := nil;
    lvForms.Items.Clear;
    lvFormFindings.Items.Clear;
  end;
  UpdateButtons;  { the index file may have been made meanwhile }
end;

function TDLFormCheckPage.WhatIf: TDLFormWhatIf;
begin
  Result.FontFrom := Trim(edtFontFrom.Text);
  Result.FontTo := Trim(cboFontTo.Text);
  Result.Sizes := Trim(edtSizes.Text);
  Result.Scale := PercentOf(SCALES, cboScale.ItemIndex);
  Result.Growth := PercentOf(GROWTHS, cboGrowth.ItemIndex);
  Result.Compiler := if cboCompiler.ItemIndex > 0 then string(COMPILERS).Split([','])[cboCompiler.ItemIndex - 1] else '';
  Result.FontAs := Trim(edtFontAs.Text);
end;

{ Index in FAnswer.Forms; ALL_FORMS for the first row and without a choice. }
function TDLFormCheckPage.ChosenForm: Integer;
begin
  Result := if lvForms.ItemIndex > 0 then lvForms.ItemIndex - 1 else ALL_FORMS;
end;

{ Below the temporary folder, never in the project; one for each index. }
function TDLFormCheckPage.PagesFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_FOLDER), 'console-' + TPath.GetFileNameWithoutExtension(FDb)), FORM_CHECK_VERB);
end;

{ ---------- a run ---------- }

procedure TDLFormCheckPage.Start(pKind: TRunKind; const pArgs: string);
begin
  edtFormCommand.Text := 'drag-lint ' + pArgs;
  var Notice: string := HoldNotice;
  if Notice <> '' then
  begin
    Status(Notice);
    UpdateButtons;
    Exit;
  end;
  FRunKind := pKind;
  FRunText := '';
  FRunStarted := TTimeZone.Local.ToUniversalTime(Now);
  FRun := TDLEngineRun.Create(FEngine, pArgs);
  tmrFormRun.Enabled := True;
  UpdateButtons;
end;

procedure TDLFormCheckPage.btnFormCheckClick(Sender: TObject);
begin
  var Change: TDLFormWhatIf := WhatIf;
  if Change.Problem <> '' then
  begin
    Status('not run: ' + Change.Problem);
    Exit;
  end;
  Start(rkCheck, FormCheckArgs(FDb, Change, PagesFolder));
end;

procedure TDLFormCheckPage.btnFormCancelClick(Sender: TObject);
begin
  if FRun <> nil then
    FRun.Cancel;
end;

procedure TDLFormCheckPage.btnFormPreviewClick(Sender: TObject);
begin
  FPreviewed := nil;
  FPreviewCompiler := WhatIf.Compiler;
  FRunPage := TPath.Combine(PagesFolder, REPAIR_PAGE);
  Start(rkPreview, RepairPreviewArgs(FDb, if ChosenForm = ALL_FORMS then '' else FAnswer.Forms[ChosenForm].FileName, FRunPage, FPreviewCompiler));
end;

{ The first previewed file that is not as it was; '' = none. }
function TDLFormCheckPage.ChangedSincePreview: string;
begin
  Result := '';
  for var Item: TPreviewed in FPreviewed do
    if not TFile.Exists(Item.FileName) or (TFile.GetLastWriteTimeUtc(Item.FileName) <> Item.Written) then
      Exit(Item.FileName);
end;

procedure TDLFormCheckPage.btnFormRepairClick(Sender: TObject);
begin
  var Files: TArray<string> := nil;
  for var Item: TPreviewed in FPreviewed do
    Files := Files + [Item.FileName];
  var Args: string := RepairApplyArgs(FDb, Files, FPreviewCompiler);
  if Args = '' then
  begin
    Status('not run: too many forms for one command; choose a form in the list and preview its repair');
    Exit;
  end;
  var Always: Boolean;
  var Question: string := string.Join(sLineBreak, Files) + sLineBreak + sLineBreak + 'drag-lint ' + Args;
  if not ConfirmWrite(Self, Question, Format('%d form file(s) will be written, listed below. Each gets a backup beside it; form-realign --undo gives the old content back.',
    [Length(Files)]), Always, False) then
  begin
    Status('not run: you cancelled the repair');
    Exit;
  end;
  { looked at after the question: it can stay open for long }
  var Changed: string := ChangedSincePreview;
  if Changed <> '' then
  begin
    FPreviewed := nil;
    UpdateButtons;
    Status('not run: changed since the preview, preview the repair again: ' + Changed);
    Exit;
  end;
  Start(rkApply, Args);
end;

procedure TDLFormCheckPage.tmrFormRunTimer(Sender: TObject);
begin
  if FRun = nil then
    Exit;
  var Done: Boolean := FRun.Finished;
  FRunText := FRunText + FRun.Drain;
  if not Done then
  begin
    Status(Format('%s: %s, %.1f s', [FORM_CHECK_TITLE, RUN_WORDS[FRunKind = rkApply], FRun.ElapsedMs / MS_PER_SECOND], TFormatSettings.Invariant));
    Exit;
  end;
  tmrFormRun.Enabled := False;
  var ExitCode: Integer := FRun.ExitCode;
  var Cancelled: Boolean := FRun.Cancelled;
  FreeAndNil(FRun);
  if Cancelled then
    Status(FORM_CHECK_TITLE + ': cancelled')
  else
    case FRunKind of
      rkCheck: CheckDone(ExitCode);
      rkPreview: PreviewDone(ExitCode);
      rkApply: ApplyDone(ExitCode);
    end;
  UpdateButtons;
end;

{ ---------- the answers ---------- }

procedure TDLFormCheckPage.CheckDone(pExit: Integer);
begin
  var Answer: TDLFormAnswer := FormAnswerOf(pExit, FRunText);
  if Answer.IsRead then
  begin
    FAnswer := Answer;
    FPreviewed := nil;
    ShowForms;
  end;
  Status(FORM_CHECK_TITLE + ': ' + Answer.Summary);
end;

procedure TDLFormCheckPage.PreviewDone(pExit: Integer);
begin
  var Answer: TDLRepairAnswer := RepairAnswerOf(pExit, FRunText);
  if not Answer.IsRead then
  begin
    Status(FORM_CHECK_TITLE + ': ' + Answer.Problem);
    Exit;
  end;
  for var FileName: string in Answer.Files do
  begin
    var Item: TPreviewed;
    Item.FileName := FileName;
    Item.Written := TFile.GetLastWriteTimeUtc(FileName);
    if Item.Written >= FRunStarted then
      Item.Written := 0;  { changed while the engine read it: ChangedSincePreview then names it }
    FPreviewed := FPreviewed + [Item];
  end;
  ShowPicture(FRunPage, 'Repair');
  Status(Format('%s: preview, nothing written: %d of %d finding(s) can be repaired in %d form file(s)%s', [FORM_CHECK_TITLE, Answer.Repaired, Answer.Findings,
    Length(Answer.Files), if FAnswer.WhatIf = nil then '' else '; for the forms as they are, without the what-if']) + LeftOutText(Answer));
end;

procedure TDLFormCheckPage.ApplyDone(pExit: Integer);
begin
  FPreviewed := nil;
  var Answer: TDLRepairAnswer := RepairAnswerOf(pExit, FRunText);
  Status(FORM_CHECK_TITLE + ': ' + if Answer.IsRead then Format('written: %d form file(s), a backup beside each; press Check for what is left', [Length(Answer.Backups)]) + LeftOutText(Answer)
    else Answer.Problem);
end;

{ The first row stands for all forms: its list holds what is true for the whole project. }
procedure TDLFormCheckPage.ShowForms;
begin
  var IsWhatIf: Boolean := FAnswer.WhatIf <> nil;
  lvForms.Items.BeginUpdate;
  try
    lvForms.Items.Clear;
    var Row: TListItem := lvForms.Items.Add;
    Row.Caption := 'All forms';
    Row.SubItems.Add(FAnswer.FindingCount.ToString);
    Row.SubItems.Add(if IsWhatIf then FAnswer.NewCount.ToString else '');
    for var Form: TDLFormRow in FAnswer.Forms do
    begin
      Row := lvForms.Items.Add;
      Row.Caption := if Form.Name <> '' then Form.Name else TPath.GetFileName(Form.FileName);
      Row.SubItems.Add(Length(Form.Findings).ToString);
      Row.SubItems.Add(if IsWhatIf then Form.NewCount.ToString else '');
    end;
  finally
    lvForms.Items.EndUpdate;
  end;
  { the first form has the most findings }
  lvForms.ItemIndex := if (FAnswer.Forms <> nil) and (FAnswer.Forms[0].Findings <> nil) then 1 else 0;
end;

procedure TDLFormCheckPage.lvFormsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not Selected then
    Exit;
  var Form: Integer := Item.Index - 1;
  ShowFindings(Form);
  if (Form <> ALL_FORMS) and (FAnswer.Forms[Form].Page <> '') then
    ShowPicture(FAnswer.Forms[Form].Page, FAnswer.Forms[Form].Name);
end;

procedure TDLFormCheckPage.ShowFindings(pForm: Integer);

  procedure AddRow(const pNo, pChange, pControl, pText, pRule: string);
  begin
    var Row: TListItem := lvFormFindings.Items.Add;
    Row.Caption := pNo;
    Row.SubItems.AddStrings([pChange, pControl, pText, pRule]);
  end;

begin
  lvFormFindings.Items.BeginUpdate;
  try
    lvFormFindings.Items.Clear;
    if pForm <> ALL_FORMS then
      for var Finding: TDLFormFinding in FAnswer.Forms[pForm].Findings do
        AddRow(Finding.No.ToString, Finding.Change, Finding.Control, Finding.MessageText, Finding.Rule);
    for var Note: string in if pForm = ALL_FORMS then FAnswer.Notes else FAnswer.Forms[pForm].Notes do
      AddRow('', '', '', Note, 'note');
  finally
    lvFormFindings.Items.EndUpdate;
  end;
end;

procedure TDLFormCheckPage.lvFormFindingsDblClick(Sender: TObject);
begin
  var Form: Integer := ChosenForm;
  var Row: Integer := lvFormFindings.ItemIndex;
  if (Form <> ALL_FORMS) and (Row >= 0) and (Row <= High(FAnswer.Forms[Form].Findings)) then
    OpenAt(FAnswer.Forms[Form].FileName, FAnswer.Forms[Form].Findings[Row].Line);
end;

{ One tab: Back in the viewer leads to the form before. Without a viewer no browser window opens by itself for every row. }
procedure TDLFormCheckPage.ShowPicture(const pPage, pTitle: string);
begin
  FPage := pPage;
  btnFormBrowser.Enabled := True;
  if not Assigned(FOnFindHost) or (FOnFindHost() = '') then
  begin
    ViewerMissing(pPage);
    Exit;
  end;
  FView.ShowBundle(pPage, pTitle, if FIsViewUsed then ctmCurrent else ctmNew);
  FIsViewUsed := True;
end;

procedure TDLFormCheckPage.ViewerMissing(const pPage: string);
begin
  FView.Status := 'The picture cannot be shown here: ' + VIEW_HOST_EXE + ' is missing or did not start. Press Open in browser.';
end;

procedure TDLFormCheckPage.btnFormBrowserClick(Sender: TObject);
begin
  OpenPage(FPage);
end;

end.