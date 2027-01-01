unit DragLint.Plugin.SetupLikeDialog;

{ 2.14, lane LIKETHAT314: the dialog "Set Up Dataset and Grid Like": which dataset is finished, which one is to be like it. The
  plan itself is shown by DragLint.Plugin.FieldSelectDialog.ConfirmChanges.

  Code-built, no .dfm (see FieldSelectDialog): every measure goes through ScaleValue. The theme and the engine are passed in, so
  the tests build the form without RAD Studio. }

interface

uses
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.FieldSelectDialog,
  DragLint.Plugin.SetupLikeModel;

type
  /// <summary>Names the datasets of a form.</summary>
  /// <param name="pDfm">The .dfm file.</param>
  /// <param name="pDatasets">Its datasets.</param>
  /// <returns>'' or why there are none.</returns>
  TSlLister = reference to function(const pDfm: string; out pDatasets: TArray<TSlDataset>): string;

  /// <summary>What the user wants.</summary>
  TSlAnswer = (
    /// <summary>Nothing.</summary>
    slaCancel,
    /// <summary>The plan.</summary>
    slaPlan,
    /// <summary>The last run taken back.</summary>
    slaUndo);

  /// <summary>The dialog.</summary>
  /// <remarks>Main thread only.</remarks>
  TSetupLikeForm = class(TForm)
  strict private
  type
    { The controls of one side. }
    TSideControls = record
      Datasets: TArray<TSlDataset>;
      DatasetBox: TComboBox;
      TableEdit: TEdit;
      ViewBox: TComboBox;
    end;
  strict private
    FLister: TSlLister;
    FTargetDfm: string;
    FSourceDfm: string;
    FSource, FTarget: TSideControls;
    FFile: TEdit;
    FCharsetBox: TComboBox;
    FStatus: TLabel;
    FPlanButton, FUndoButton: TButton;
    FLoadError: string;
    FAnswer: TSlAnswer;
    procedure BuildSource;
    procedure BuildTarget;
    procedure BuildButtons(pCanUndo: Boolean);
    function AddLabel(const pText: string; pRow: Integer): TLabel;
    function AddBox(pRow: Integer; const pLabel: string): TComboBox;
    function AddButton(const pCaption: string; pLeft, pTop, pWidth: Integer; pClick: TNotifyEvent): TButton;
    procedure FillDatasets(var pSide: TSideControls);
    procedure FillViews(const pSide: TSideControls);
    function AddTableEdit(pRow: Integer): TEdit;
    procedure FillTable(const pSide: TSideControls);
    procedure DatasetChanged(pSender: TObject);
    procedure ViewChanged(pSender: TObject);
    procedure BrowseClick(pSender: TObject);
    procedure PlanClick(pSender: TObject);
    procedure UndoClick(pSender: TObject);
    procedure ShowState;
  public
    /// <summary>Builds the form; the source is the form itself until the user takes another one.</summary>
    /// <param name="pTargetDfm">The form in the editor.</param>
    /// <param name="pSelected">Components selected in the designer: a dataset among them is the one to set up.</param>
    /// <param name="pCanUndo">A run on the form can be taken back.</param>
    /// <param name="pLister">Names the datasets of a form.</param>
    /// <param name="pPpi">PPI to build for; 0 = that of the screen.</param>
    constructor CreateFor(const pTargetDfm: string; const pSelected: TArray<string>; pCanUndo: Boolean; const pLister: TSlLister; pPpi: Integer);
    /// <summary>Takes another form as the source.</summary>
    /// <param name="pDfm">The .dfm file.</param>
    procedure UseSource(const pDfm: string);
    /// <summary>What is chosen now.</summary>
    /// <returns>Names that are not chosen are ''.</returns>
    function Request: TSlRequest;
    /// <summary>The button the user pressed.</summary>
    property Answer: TSlAnswer read FAnswer;
    /// <summary>The boxes of the source dataset and its grid.</summary>
    property SourceBox: TComboBox read FSource.DatasetBox;
    /// <summary>The grid of the source.</summary>
    property SourceViewBox: TComboBox read FSource.ViewBox;
    /// <summary>The boxes of the target dataset and its grid.</summary>
    property TargetBox: TComboBox read FTarget.DatasetBox;
    /// <summary>The grid of the target.</summary>
    property TargetViewBox: TComboBox read FTarget.ViewBox;
    /// <summary>The table of the source: the one its form states, or the one the user types (2.20).</summary>
    property SourceTable: TEdit read FSource.TableEdit;
    /// <summary>The table of the target (2.20).</summary>
    property TargetTable: TEdit read FTarget.TableEdit;
    /// <summary>The character set of the connection; the first line leaves it to the form.</summary>
    property CharsetBox: TComboBox read FCharsetBox;
    /// <summary>Makes the plan; enabled when everything is chosen.</summary>
    property PlanButton: TButton read FPlanButton;
    /// <summary>Takes the last run back.</summary>
    property UndoButton: TButton read FUndoButton;
    /// <summary>What is missing.</summary>
    property Status: TLabel read FStatus;
  end;

/// <summary>Asks for the two datasets.</summary>
/// <param name="pTargetDfm">The form in the editor.</param>
/// <param name="pSelected">Components selected in the designer.</param>
/// <param name="pLister">Names the datasets of a form.</param>
/// <param name="pTheme">Theme of the IDE.</param>
/// <param name="pRequest">What the user chose; complete when the answer is slaPlan.</param>
/// <returns>The button.</returns>
/// <remarks>Modal. Main thread only.</remarks>
function AskSetupLike(const pTargetDfm: string; const pSelected: TArray<string>; const pLister: TSlLister; pTheme: TFsTheme;
  out pRequest: TSlRequest): TSlAnswer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Dialogs;

const
  FORM_WIDTH = 560;
  FORM_HEIGHT = 416;
  STATUS_HEIGHT = 34; // two lines
  MARGIN = 12;
  ROW_HEIGHT = 32;
  ROW_SOURCE_HEAD = 0;
  ROW_FILE = 1;
  ROW_SOURCE = 2;
  ROW_SOURCE_TABLE = 3;
  ROW_SOURCE_VIEW = 4;
  ROW_TARGET_HEAD = 5;
  ROW_TARGET = 6;
  ROW_TARGET_TABLE = 7;
  ROW_TARGET_VIEW = 8;
  ROW_CHARSET = 9;
  ROW_STATUS = 10;
  LABEL_WIDTH = 90;
  LABEL_DROP = 4;
  BUTTON_WIDTH = 100;
  BUTTON_HEIGHT = 26;
  UNDO_WIDTH = 130;
  TEXT_NO_GRID = '(leave the grid alone)';
  TEXT_NO_TABLE = 'the form names none: type it, or match by field names';
  TEXT_CHARSET_OF_FORM = '(as the form states it)';

constructor TSetupLikeForm.CreateFor(const pTargetDfm: string; const pSelected: TArray<string>; pCanUndo: Boolean; const pLister: TSlLister;
  pPpi: Integer);
var
  VI: Integer;
begin
  inherited CreateScaledNew(nil, pPpi);
  FLister := pLister;
  FTargetDfm := pTargetDfm;
  Caption := 'Set Up Dataset and Grid Like Another One';
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  ClientWidth := ScaleValue(FORM_WIDTH);
  ClientHeight := ScaleValue(FORM_HEIGHT);
  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;
  Constraints.MaxHeight := Height;
  BuildSource;
  BuildTarget;
  BuildButtons(pCanUndo);
  FLoadError := FLister(FTargetDfm, FTarget.Datasets);
  FillDatasets(FTarget);
  for VI := 0 to High(FTarget.Datasets) do
    if MatchText(FTarget.Datasets[VI].Name, pSelected) then
      TargetBox.ItemIndex := VI;
  FillViews(FTarget);
  UseSource(FTargetDfm);
end;

{ ---- the controls ---- }

function TSetupLikeForm.AddLabel(const pText: string; pRow: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.ShowAccelChar := False;
  Result.Caption := pText;
  Result.Left := ScaleValue(MARGIN);
  Result.Top := ScaleValue(MARGIN + pRow * ROW_HEIGHT + LABEL_DROP);
end;

function TSetupLikeForm.AddBox(pRow: Integer; const pLabel: string): TComboBox;
begin
  AddLabel(pLabel, pRow);
  Result := TComboBox.Create(Self);
  Result.Parent := Self;
  Result.Style := csDropDownList;
  Result.SetBounds(ScaleValue(MARGIN + LABEL_WIDTH), ScaleValue(MARGIN + pRow * ROW_HEIGHT), ClientWidth - ScaleValue(LABEL_WIDTH + MARGIN + MARGIN), Result.Height);
  Result.Anchors := [akLeft, akTop, akRight];
end;

function TSetupLikeForm.AddTableEdit(pRow: Integer): TEdit;
begin
  AddLabel('Table:', pRow);
  Result := TEdit.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(ScaleValue(MARGIN + LABEL_WIDTH), ScaleValue(MARGIN + pRow * ROW_HEIGHT), ClientWidth - ScaleValue(LABEL_WIDTH + MARGIN + MARGIN), Result.Height);
  Result.Anchors := [akLeft, akTop, akRight];
  Result.Enabled := False;
  Result.OnChange := ViewChanged;
end;

function TSetupLikeForm.AddButton(const pCaption: string; pLeft, pTop, pWidth: Integer; pClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := pCaption;
  Result.SetBounds(pLeft, pTop, pWidth, ScaleValue(BUTTON_HEIGHT));
  Result.OnClick := pClick;
end;

procedure TSetupLikeForm.BuildSource;
var
  VTop, VLeft: Integer;
begin
  AddLabel('Finished: take fields, captions, events and columns from', ROW_SOURCE_HEAD).Font.Style := [fsBold];
  AddLabel('Form:', ROW_FILE);
  VTop := ScaleValue(MARGIN + ROW_FILE * ROW_HEIGHT);
  VLeft := ClientWidth - ScaleValue(MARGIN + BUTTON_WIDTH);
  FFile := TEdit.Create(Self);
  FFile.Parent := Self;
  FFile.ReadOnly := True;
  FFile.SetBounds(ScaleValue(MARGIN + LABEL_WIDTH), VTop, VLeft - ScaleValue(LABEL_WIDTH + MARGIN + MARGIN), FFile.Height);
  FFile.Anchors := [akLeft, akTop, akRight];
  AddButton('Browse...', VLeft, VTop, ScaleValue(BUTTON_WIDTH), BrowseClick).Anchors := [akTop, akRight];
  FSource.DatasetBox := AddBox(ROW_SOURCE, 'Dataset:');
  FSource.DatasetBox.OnChange := DatasetChanged;
  FSource.TableEdit := AddTableEdit(ROW_SOURCE_TABLE);
  FSource.ViewBox := AddBox(ROW_SOURCE_VIEW, 'Grid:');
  FSource.ViewBox.OnChange := ViewChanged;
end;

procedure TSetupLikeForm.BuildTarget;
begin
  AddLabel('Set up on ' + ExtractFileName(FTargetDfm), ROW_TARGET_HEAD).Font.Style := [fsBold];
  FTarget.DatasetBox := AddBox(ROW_TARGET, 'Dataset:');
  FTarget.DatasetBox.OnChange := DatasetChanged;
  FTarget.TableEdit := AddTableEdit(ROW_TARGET_TABLE);
  FTarget.ViewBox := AddBox(ROW_TARGET_VIEW, 'Grid:');
  FTarget.ViewBox.OnChange := ViewChanged;
  FCharsetBox := AddBox(ROW_CHARSET, 'Character set:');
  FCharsetBox.Hint := 'The character set of the connection. It decides between TStringField and TWideStringField.';
  FCharsetBox.ShowHint := True;
  FCharsetBox.Items.Add(TEXT_CHARSET_OF_FORM);
  FCharsetBox.Items.AddStrings(SL_CHARSETS);
  FCharsetBox.ItemIndex := 0;
end;

procedure TSetupLikeForm.BuildButtons(pCanUndo: Boolean);
var
  VTop: Integer;
  VCancel: TButton;
begin
  FStatus := AddLabel(' ', ROW_STATUS);
  FStatus.AutoSize := False;
  FStatus.WordWrap := True;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.SetBounds(ScaleValue(MARGIN), FStatus.Top, ClientWidth - ScaleValue(MARGIN + MARGIN), ScaleValue(STATUS_HEIGHT));
  FStatus.Anchors := [akLeft, akTop, akRight];
  VTop := ClientHeight - ScaleValue(BUTTON_HEIGHT + MARGIN);
  FUndoButton := AddButton('Undo Last Run', ScaleValue(MARGIN), VTop, ScaleValue(UNDO_WIDTH), UndoClick);
  FUndoButton.Enabled := pCanUndo;
  VCancel := AddButton('Cancel', ClientWidth - ScaleValue(MARGIN + BUTTON_WIDTH), VTop, ScaleValue(BUTTON_WIDTH), nil);
  VCancel.Cancel := True;
  VCancel.ModalResult := mrCancel;
  VCancel.Anchors := [akTop, akRight];
  FPlanButton := AddButton('Show Plan...', VCancel.Left - ScaleValue(MARGIN + BUTTON_WIDTH), VTop, ScaleValue(BUTTON_WIDTH), PlanClick);
  FPlanButton.Default := True;
  FPlanButton.Anchors := [akTop, akRight];
end;

{ ---- the choice ---- }

procedure TSetupLikeForm.FillDatasets(var pSide: TSideControls);
var
  VDataset: TSlDataset;
begin
  pSide.DatasetBox.Items.BeginUpdate;
  try
    pSide.DatasetBox.Items.Clear;
    for VDataset in pSide.Datasets do
      pSide.DatasetBox.Items.Add(Format('%s (%d fields)', [VDataset.Name, VDataset.FieldCount]));
  finally
    pSide.DatasetBox.Items.EndUpdate;
  end;
  FillViews(pSide);
end;

{ The table the form states for the chosen dataset; only without one the user can type it. }
procedure TSetupLikeForm.FillTable(const pSide: TSideControls);
var
  VTable: string;
  VIsChosen: Boolean;
begin
  VIsChosen := pSide.DatasetBox.ItemIndex >= 0;
  VTable := if VIsChosen then pSide.Datasets[pSide.DatasetBox.ItemIndex].Table else '';
  pSide.TableEdit.Enabled := VIsChosen and (VTable = '');
  pSide.TableEdit.TextHint := if pSide.TableEdit.Enabled then TEXT_NO_TABLE else '';
  pSide.TableEdit.Text := VTable;
end;

{ The grids of the chosen dataset; the only one is chosen, of several none is. }
procedure TSetupLikeForm.FillViews(const pSide: TSideControls);
var
  VView, VDefault: string;
begin
  pSide.ViewBox.Items.Clear;
  FillTable(pSide);
  if pSide.DatasetBox.ItemIndex < 0 then
    Exit;
  pSide.ViewBox.Items.BeginUpdate;
  try
    for VView in pSide.Datasets[pSide.DatasetBox.ItemIndex].Views do
      pSide.ViewBox.Items.Add(VView);
    pSide.ViewBox.Items.Add(TEXT_NO_GRID);
  finally
    pSide.ViewBox.Items.EndUpdate;
  end;
  VDefault := SlDefaultView(pSide.Datasets[pSide.DatasetBox.ItemIndex]);
  if VDefault <> '' then
    pSide.ViewBox.ItemIndex := 0; // the only grid, or the line for none
end;

procedure TSetupLikeForm.UseSource(const pDfm: string);
begin
  FSourceDfm := pDfm;
  FFile.Text := pDfm;
  FLoadError := FLister(pDfm, FSource.Datasets);
  FillDatasets(FSource);
  ShowState;
end;

{ The names one side has chosen. }
function SideOf(const pDfm: string; const pDatasets: TArray<TSlDataset>; pDatasetBox, pViewBox: TComboBox; pTableEdit: TEdit): TSlSide;
begin
  Result := Default(TSlSide);
  Result.Dfm := pDfm;
  if pDatasetBox.ItemIndex >= 0 then
  begin
    Result.Dataset := pDatasets[pDatasetBox.ItemIndex].Name;
    Result.OwnTable := pDatasets[pDatasetBox.ItemIndex].Table;
    Result.FieldNames := pDatasets[pDatasetBox.ItemIndex].FieldNames;
  end;
  if Result.OwnTable = '' then
    Result.TypedTable := Trim(pTableEdit.Text);
  if pViewBox.ItemIndex >= 0 then
    Result.View := if pViewBox.Text = TEXT_NO_GRID then SL_NO_VIEW else pViewBox.Text;
end;

function TSetupLikeForm.Request: TSlRequest;
begin
  Result.Source := SideOf(FSourceDfm, FSource.Datasets, FSource.DatasetBox, FSource.ViewBox, FSource.TableEdit);
  Result.Target := SideOf(FTargetDfm, FTarget.Datasets, FTarget.DatasetBox, FTarget.ViewBox, FTarget.TableEdit);
  Result.Charset := if FCharsetBox.ItemIndex > 0 then FCharsetBox.Text else '';
end;

procedure TSetupLikeForm.ShowState;
var
  VProblem: string;
begin
  VProblem := if FLoadError <> '' then FLoadError else Request.Problem;
  FStatus.Caption := if VProblem = '' then Request.MatchText + ' Nothing is written before you apply the plan.' else VProblem;
  FPlanButton.Enabled := VProblem = '';
end;

procedure TSetupLikeForm.DatasetChanged(pSender: TObject);
begin
  FillViews(if pSender = FSource.DatasetBox then FSource else FTarget);
  ShowState;
end;

procedure TSetupLikeForm.ViewChanged(pSender: TObject);
begin
  ShowState;
end;

procedure TSetupLikeForm.BrowseClick(pSender: TObject);
var
  VDialog: TOpenDialog;
begin
  VDialog := TOpenDialog.Create(nil);
  try
    VDialog.Title := 'The form with the finished dataset';
    VDialog.Filter := 'Delphi forms (*.dfm)|*.dfm';
    VDialog.InitialDir := ExtractFilePath(FSourceDfm);
    VDialog.Options := VDialog.Options + [ofFileMustExist];
    if VDialog.Execute(Handle) then
      UseSource(VDialog.FileName);
  finally
    VDialog.Free;
  end;
end;

procedure TSetupLikeForm.PlanClick(pSender: TObject);
begin
  FAnswer := slaPlan;
  ModalResult := mrOk;
end;

procedure TSetupLikeForm.UndoClick(pSender: TObject);
begin
  FAnswer := slaUndo;
  ModalResult := mrOk;
end;

function AskSetupLike(const pTargetDfm: string; const pSelected: TArray<string>; const pLister: TSlLister; pTheme: TFsTheme;
  out pRequest: TSlRequest): TSlAnswer;
var
  VForm: TSetupLikeForm;
begin
  VForm := TSetupLikeForm.CreateFor(pTargetDfm, pSelected, FileExists(SlUndoFile(pTargetDfm)), pLister, 0);
  try
    if Assigned(pTheme) then
      pTheme(VForm, TSetupLikeForm);
    VForm.ShowModal;
    pRequest := VForm.Request;
    Result := VForm.Answer;
  finally
    VForm.Free;
  end;
end;

end.
