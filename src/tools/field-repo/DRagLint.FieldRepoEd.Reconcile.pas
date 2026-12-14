unit DRagLint.FieldRepoEd.Reconcile;

{ drag-lint 1.69 -- lane TT-RECON-VIEW: the "Reconcile" tab of the field repository editor (spec SPEC-TT-RECON
  section 7, slice 1). Master grid: one row per field x property of `repo reconcile --json`; detail grid: the
  alternatives of the focused row, the engine's preselect focused. The owner picks by double-click / Space / "Use
  value", types a value, keeps the current one, or accepts the preselects in bulk; "Save picks" writes a picks file
  and runs `repo reconcile --apply --select` (the engine makes the backup and writes in one transaction), then shows
  the report again. The view runs no SQL of its own. Not in this slice: filters, grouping, status colours, the
  event-body diff, opening a DFM at a source line. }

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Data.DB,
  DRagLint.FieldRepoEd.ReconcileModel;

type
  /// <summary>The Reconcile tab: its toolbar, banner, master and detail grid, over one repository file.</summary>
  /// <remarks>Owned by the tab sheet it is built on (freed with it). Main thread only. Every engine run is
  /// synchronous; the toolbar is disabled while it runs.</remarks>
  TReconcileView = class(TComponent)  // dl:ok high-response@3230 -- REVIEWED 2026-12-12 TT-RECON-VIEW: a view wires many VCL controls and handlers by nature; the logic lives in TReconcileModel
  private
    FModel: TReconcileModel;
    FBanner: TStaticText;
    FShowAgree: TCheckBox;
    FBar: TPanel;
    FRepoFile: string;
    FEngine: string;
    FIndexDb: string;
    FDfms: TArray<string>;
    FMessage: string;
    FLastKey: string;
    FBusy: Boolean;
    FOnBeforeApply: TNotifyEvent;
    FOnApplied: TNotifyEvent;
    procedure Build(pSheet: TWinControl);
    procedure AddButton(const pCaption: string; pRow, pIndex: Integer; pHandler: TNotifyEvent);
    procedure RowsChanged(pSender: TObject; pField: TField);
    procedure AltsChanged(pSender: TObject; pField: TField);
    procedure UpdateBanner;
    procedure SetBusy(pBusy: Boolean);
    function ReportArgs: TArray<string>;
    function RunEngine(const pArgs: TArray<string>): string;
    procedure Idle;
    procedure Report(const pText: string);
    procedure DfmsClick(pSender: TObject);
    procedure IndexClick(pSender: TObject);
    procedure RunClick(pSender: TObject);
    procedure UseClick(pSender: TObject);
    procedure TypeClick(pSender: TObject);
    procedure KeepClick(pSender: TObject);
    procedure ClearClick(pSender: TObject);
    procedure AcceptPreClick(pSender: TObject);
    procedure AcceptFillClick(pSender: TObject);
    procedure SaveClick(pSender: TObject);
  public
    /// <summary>Builds the tab content on pSheet.</summary>
    /// <param name="pSheet">The tab sheet; owns the view.</param>
    /// <param name="pRepoFile">The repository file the engine reads and writes.</param>
    constructor CreateOn(pSheet: TWinControl; const pRepoFile: string);
    /// <summary>Runs `repo reconcile --json` and shows the report; every pick is dropped.</summary>
    /// <remarks>Needs DFMs or an index (Dfms / IndexDb); without them the banner says so and nothing runs. An engine
    /// failure is shown in the banner (no dialog).</remarks>
    procedure RunReport;
    /// <summary>Writes the picks through `repo reconcile --apply --select` and shows the report the engine prints.</summary>
    /// <remarks>OnBeforeApply runs first (it may raise to refuse); OnApplied runs afterwards, also after a failure.
    /// Nothing picked: the banner says so and nothing runs.</remarks>
    procedure SavePicks;
    /// <summary>The keyboard of the view: Up/Down rows, Left/Right alternatives, Space pick, Ctrl+S save.</summary>
    /// <param name="pKey">Virtual key; set to 0 when handled.</param>
    /// <param name="pShift">Shift state.</param>
    /// <returns>True when the key was handled.</returns>
    function HandleKey(var pKey: Word; pShift: TShiftState): Boolean;
    /// <summary>The banner text: counts, the focused row's winner and how it was chosen, the last message.</summary>
    /// <returns>What the banner shows.</returns>
    function BannerText: string;
    /// <summary>The report and the picks.</summary>
    property Model: TReconcileModel read FModel;
    /// <summary>drag-lint.exe that runs the verb.</summary>
    property Engine: string read FEngine write FEngine;
    /// <summary>DFM files of the report (`--dfm`); wins over IndexDb.</summary>
    property Dfms: TArray<string> read FDfms write FDfms;
    /// <summary>Project index whose DFMs are read (`--project-dfms --db`), used when Dfms is empty.</summary>
    property IndexDb: string read FIndexDb write FIndexDb;
    /// <summary>Runs before an apply; raise to refuse it (e.g. unsaved table edits).</summary>
    property OnBeforeApply: TNotifyEvent read FOnBeforeApply write FOnBeforeApply;
    /// <summary>Runs after an apply attempt (the repository may have changed).</summary>
    property OnApplied: TNotifyEvent read FOnApplied write FOnApplied;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.UITypes,
  System.Variants,
  Winapi.Windows,
  Vcl.Dialogs,
  Vcl.Forms,
  Vcl.Graphics,
  DRagLint.FieldRepoEd.Grid;

const
  BTN_WIDTH = 150;
  BTN_GAP = 4;
  BTN_HEIGHT = 26;
  ROW_HEIGHT = 30;
  BAR_HEIGHT = 2 * ROW_HEIGHT + BTN_GAP;
  BANNER_HEIGHT = 20;
  ALTS_HEIGHT = 200;
  SPLIT_HEIGHT = 5;
  AGREE_WIDTH = 110;
  AGREE_SLOT = 3;  // the check box sits in the 4th button slot of the first row
  DFM_FILTER = 'Delphi forms (*.dfm)|*.dfm|All files (*.*)|*.*';
  DB_FILTER = 'drag-lint project index (*.sqlite)|*.sqlite|All files (*.*)|*.*';
  EXE_FILTER = 'drag-lint.exe|drag-lint.exe|Programs (*.exe)|*.exe';
  HIDDEN_ROW_FIELDS: array[0..2] of string = ('KEY', 'PICKABLE', 'PRESELECT_ID');
  CHOICE_KEEP = 'keep';
  CHOICE_PRESELECT = 'preselect';

constructor TReconcileView.CreateOn(pSheet: TWinControl; const pRepoFile: string);
begin
  inherited Create(pSheet);
  FRepoFile := pRepoFile;
  FModel := TReconcileModel.Create(Self);
  Build(pSheet);
  FModel.RowsSource.OnDataChange := RowsChanged;
  FModel.AltsSource.OnDataChange := AltsChanged;
  FMessage := 'choose DFMs or an index, then Run report';
  UpdateBanner;
end;

procedure TReconcileView.AddButton(const pCaption: string; pRow, pIndex: Integer; pHandler: TNotifyEvent);
var
  Btn: TButton;
begin
  Btn := TButton.Create(FBar);  // dl:ok object-leak@bae3 -- owned by the toolbar panel, freed with the tab
  Btn.Parent := FBar;
  Btn.Caption := pCaption;
  Btn.SetBounds(FBar.ScaleValue(BTN_GAP + pIndex * BTN_WIDTH), FBar.ScaleValue(BTN_GAP + pRow * ROW_HEIGHT),
    FBar.ScaleValue(BTN_WIDTH - BTN_GAP), FBar.ScaleValue(BTN_HEIGHT));
  Btn.OnClick := pHandler;
end;

procedure TReconcileView.Build(pSheet: TWinControl);
var
  AltsPanel: TPanel;
  Split: TSplitter;
  Name: string;
  RowsGrid, AltsGrid: TRepoGrid;
begin
  FBar := TPanel.Create(Self);
  FBar.Parent := pSheet;
  FBar.Align := alTop;
  FBar.Height := FBar.ScaleValue(BAR_HEIGHT);
  FBar.BevelOuter := bvNone;
  AddButton('DFMs...', 0, 0, DfmsClick);
  AddButton('Index...', 0, 1, IndexClick);
  AddButton('Run report', 0, 2, RunClick);
  FShowAgree := TCheckBox.Create(FBar);
  FShowAgree.Parent := FBar;
  FShowAgree.Caption := 'Show agree';
  FShowAgree.SetBounds(FBar.ScaleValue(BTN_GAP + AGREE_SLOT * BTN_WIDTH), FBar.ScaleValue(BTN_GAP),
    FBar.ScaleValue(AGREE_WIDTH), FBar.ScaleValue(BTN_HEIGHT));
  AddButton('Use value', 1, 0, UseClick);
  AddButton('Type a value...', 1, 1, TypeClick);
  AddButton('Keep current', 1, 2, KeepClick);
  AddButton('Clear pick', 1, 3, ClearClick);
  AddButton('Accept all preselected', 1, 4, AcceptPreClick);
  AddButton('Accept all fill', 1, 5, AcceptFillClick);
  AddButton('Save picks', 1, 6, SaveClick);
  FBanner := TStaticText.Create(Self);
  FBanner.Parent := pSheet;
  FBanner.Align := alTop;
  FBanner.Top := FBar.Height;
  FBanner.AutoSize := False;
  FBanner.Height := FBar.ScaleValue(BANNER_HEIGHT);
  FBanner.ShowAccelChar := False;
  AltsPanel := TPanel.Create(Self);
  AltsPanel.Parent := pSheet;
  AltsPanel.Align := alBottom;
  AltsPanel.Height := FBar.ScaleValue(ALTS_HEIGHT);
  AltsPanel.BevelOuter := bvNone;
  Split := TSplitter.Create(Self);  // dl:ok object-leak@2621 -- REVIEWED 2026-12-12 TT-RECON-VIEW: owned by the view (Self), freed with its tab sheet
  Split.Parent := pSheet;
  Split.Align := alBottom;
  Split.Height := FBar.ScaleValue(SPLIT_HEIGHT);
  AltsGrid := CreateRepoViewGrid(Self, AltsPanel, FModel.AltsSource);
  AltsGrid.HideColumn('KEY');
  AltsGrid.OnDblClick := UseClick;
  RowsGrid := CreateRepoViewGrid(Self, pSheet, FModel.RowsSource);
  for Name in HIDDEN_ROW_FIELDS do
    RowsGrid.HideColumn(Name);
end;

function TReconcileView.BannerText: string;
var
  Rows: TDataSet;
  Choice, How: string;
begin
  Rows := FModel.Rows;
  Result := Format('%d rows, %d to decide, %d picked', [FModel.RowCount, FModel.DecideCount, FModel.PickCount]);
  if not Rows.IsEmpty then
  begin
    Choice := Rows.FieldByName('CHOICE').AsString;
    How := if Choice = '' then (if Rows.FieldByName('PRESELECT_ID').AsInteger > 0 then 'preselect' else 'none')
      else if Choice = CHOICE_KEEP then 'keep'
      else if Choice = CHOICE_PRESELECT then 'accepted preselect'
      else if Choice.StartsWith('=') then 'typed'
      else 'pick ' + Choice;
    Result := Result + Format(' | %s %s: winner ''%s'' (%s)', [Rows.FieldByName('KEY').AsString,
      Rows.FieldByName('STATUS').AsString, Rows.FieldByName('WINNER').AsString, How]);
    if not FModel.Alts.IsEmpty then
      Result := Result + ' | alternative ' + FModel.Alts.FieldByName('ID').AsString;
  end;
  if FMessage <> '' then
    Result := Result + ' | ' + FMessage;
end;

procedure TReconcileView.UpdateBanner;
begin
  FBanner.Caption := BannerText;
end;

procedure TReconcileView.Report(const pText: string);
begin
  FMessage := pText;
  FBanner.Font.Color := if pText.StartsWith('error') then clRed else clWindowText;
  UpdateBanner;
end;

procedure TReconcileView.RowsChanged(pSender: TObject; pField: TField);
var
  Key: string;
  PreId: Integer;
begin
  Key := if FModel.Rows.IsEmpty then '' else FModel.Rows.FieldByName('KEY').AsString;
  if Key <> FLastKey then
  begin
    FLastKey := Key;
    PreId := if Key = '' then 0 else FModel.Rows.FieldByName('PRESELECT_ID').AsInteger;
    if PreId > 0 then
      FModel.Alts.Locate('KEY;ID', VarArrayOf([Key, PreId]), []);
  end;
  UpdateBanner;
end;

procedure TReconcileView.AltsChanged(pSender: TObject; pField: TField);
begin
  UpdateBanner;
end;

procedure TReconcileView.SetBusy(pBusy: Boolean);
begin
  FBusy := pBusy;
  FBar.Enabled := not pBusy;
  Screen.Cursor := if pBusy then crHourGlass else crDefault;
end;

procedure TReconcileView.Idle;
begin
  Application.ProcessMessages;
end;

function TReconcileView.ReportArgs: TArray<string>;
begin
  Result := ['repo', 'reconcile', '--repo', FRepoFile];
  if Length(FDfms) > 0 then  // dl:ok ifthen-to-if-expression@6e44 -- REVIEWED 2026-12-12 TT-RECON-VIEW: an if expression of two TArray<string>.Create calls is refused by dcc64 (E2010 / E2008 when tried)
    Result := Result + ['--dfm', string.Join(';', FDfms)]
  else
    Result := Result + ['--project-dfms', '--db', FIndexDb];
  if FShowAgree.Checked then
    Result := Result + ['--include-agree'];
  Result := Result + ['--json'];
end;

function TReconcileView.RunEngine(const pArgs: TArray<string>): string;
var
  Dlg: TOpenDialog;
  Err: string;
begin
  if not TFile.Exists(FEngine) then
  begin
    Dlg := TOpenDialog.Create(nil);
    try
      Dlg.Filter := EXE_FILTER;
      Dlg.Title := 'Where is drag-lint.exe?';
      if not Dlg.Execute then
        raise EReconcileError.Create('no engine (drag-lint.exe) chosen');
      FEngine := Dlg.FileName;
    finally
      Dlg.Free;
    end;
  end;
  Result := RunReconcileEngine(FEngine, pArgs, Idle, Err);
end;

procedure TReconcileView.RunReport;
begin
  if (Length(FDfms) = 0) and (FIndexDb = '') then
  begin
    Report('choose DFMs or an index first');
    Exit;
  end;
  SetBusy(True);
  try
    try
      Report('running the report...');
      FLastKey := #0;
      FModel.LoadReport(RunEngine(ReportArgs));
      Report(Format('report: %d of %d rows listed', [FModel.RowCount, FModel.AllRows]));
    except
      on E: Exception do
        Report('error: ' + E.Message);
    end;
  finally
    SetBusy(False);
  end;
end;

procedure TReconcileView.SavePicks;
var
  Picks, PicksFile, Json, Backup: string;
  Root: TJSONValue;
  Applied: Integer;
  NoBom: TEncoding;
begin
  Picks := FModel.PicksText;
  if Picks = '' then
  begin
    Report('nothing picked');
    Exit;
  end;
  PicksFile := TPath.Combine(TPath.GetTempPath, Format('dl-field-repo-picks-%d.txt', [GetCurrentProcessId]));
  SetBusy(True);
  try
    try
      if Assigned(FOnBeforeApply) then
        FOnBeforeApply(Self);
      NoBom := TUTF8Encoding.Create(False);
      try
        TFile.WriteAllText(PicksFile, Picks, NoBom);
      finally
        NoBom.Free;
      end;
      Report('writing the picks...');
      try
        Json := RunEngine(ReportArgs + ['--apply', '--select', PicksFile]);
      finally
        TFile.Delete(PicksFile);
        if Assigned(FOnApplied) then
          FOnApplied(Self);
      end;
      Applied := 0;
      Backup := '';
      Root := TJSONObject.ParseJSONValue(Json);
      try
        if Root is TJSONObject then
        begin
          Root.TryGetValue<Integer>('applied', Applied);
          Root.TryGetValue<string>('backup', Backup);
        end;
      finally
        Root.Free;
      end;
      FLastKey := #0;
      FModel.LoadReport(Json);
      Report(Format('applied %d picks; backup %s', [Applied, ExtractFileName(Backup)]));
    except
      on E: Exception do
        Report('error: ' + E.Message);
    end;
  finally
    SetBusy(False);
  end;
end;

function TReconcileView.HandleKey(var pKey: Word; pShift: TShiftState): Boolean;
begin
  Result := not FBusy;
  if not Result then
    Exit;
  case pKey of
    VK_UP: FModel.Rows.Prior;
    VK_DOWN: FModel.Rows.Next;
    VK_LEFT: FModel.Alts.Prior;
    VK_RIGHT: FModel.Alts.Next;
    VK_SPACE: UseClick(Self);
    Ord('S'):
      if ssCtrl in pShift then
        SavePicks
      else
        Result := False;
  else
    Result := False;
  end;
  if Result then
    pKey := 0;
end;

procedure TReconcileView.DfmsClick(pSender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := DFM_FILTER;
    Dlg.Options := Dlg.Options + [ofAllowMultiSelect, ofFileMustExist];
    if Dlg.Execute then
    begin
      FDfms := Dlg.Files.ToStringArray;
      RunReport;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TReconcileView.IndexClick(pSender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := DB_FILTER;
    if Dlg.Execute then
    begin
      FIndexDb := Dlg.FileName;
      FDfms := nil;
      RunReport;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TReconcileView.RunClick(pSender: TObject);
begin
  RunReport;
end;

procedure TReconcileView.UseClick(pSender: TObject);
begin
  if not FModel.PickCurrentAlternative then
    Report('this row cannot be picked (schema drift, form-local or no repository row)');
end;

procedure TReconcileView.TypeClick(pSender: TObject);
var
  Value: string;
begin
  if FModel.Rows.IsEmpty then
    Exit;
  Value := FModel.Rows.FieldByName('WINNER').AsString;
  if InputQuery('Type a value', FModel.Rows.FieldByName('KEY').AsString, Value) and not FModel.PickTypedValue(Value) then
    Report('this row cannot be picked');
end;

procedure TReconcileView.KeepClick(pSender: TObject);
begin
  if not FModel.KeepCurrent then
    Report('this row cannot be picked');
end;

procedure TReconcileView.ClearClick(pSender: TObject);
begin
  FModel.ClearPick;
end;

procedure TReconcileView.AcceptPreClick(pSender: TObject);
begin
  Report(Format('accepted %d preselects', [FModel.AcceptAllPreselected]));
end;

procedure TReconcileView.AcceptFillClick(pSender: TObject);
begin
  Report(Format('accepted %d fill rows', [FModel.AcceptAllFill]));
end;

procedure TReconcileView.SaveClick(pSender: TObject);
begin
  SavePicks;
end;

end.
