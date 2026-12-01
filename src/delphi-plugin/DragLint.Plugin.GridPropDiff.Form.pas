unit DragLint.Plugin.GridPropDiff.Form;

{ drag-lint 1.62 lane GRIDPROP (owner Q162-5 B extended): the Write to Grid diff dialog -- every property that will
  change for the selected columns, and the new columns, in three tabs over ONE tick state
  (DragLint.Plugin.GridPropDiff.Model):
    All changes  Tick | Id | Column | Property | Current | Repository | Source | Op | Note; blocked rows greyed, the reason
                 as the tip, never ticked; a tick follows `requires`.
    By column    one page per selected column, plus "New columns".
    DFM text     object picker, Before / After side by side; After is rebuilt from the ticked hunks on every tick.
  Buttons: Tick all / Untick all (on this page), Write N (disabled at 0), Cancel. Inserts open ticked, property rows
  unticked (controller ruling O1). Plain VCL of the vcl package only (no vclx: no new equires in the dpk), so the dialog also builds in a test exe (tests\plugin\gridprop). }

interface

uses
  System.SysUtils,
  System.Classes,
  System.Math,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  DragLint.Plugin.FieldSelectModel,
  DragLint.Plugin.GridPropDiff.Model;

type
  /// <summary>The diff dialog over one plan.</summary>
  /// <remarks>Does not own the model.</remarks>
  TGridPropDiffForm = class(TForm)
    Pages: TPageControl;
    TabAll: TTabSheet;
    TabColumns: TTabSheet;
    TabText: TTabSheet;
    ListAll: TListView;
    ColumnPages: TPageControl;
    TextTop: TPanel;
    ObjectPick: TComboBox;
    BeforeMemo: TMemo;
    TextSplitter: TSplitter;
    AfterMemo: TMemo;
    ButtonPanel: TPanel;
    TickAllButton: TButton;
    UntickAllButton: TButton;
    WriteButton: TButton;
    CancelButton: TButton;
    procedure TickAllButtonClick(Sender: TObject);
    procedure UntickAllButtonClick(Sender: TObject);
    procedure ObjectPickChange(Sender: TObject);
    procedure TabTextResize(Sender: TObject);
  strict private
    FModel: TGridPropDiffModel;
    FLists: TArray<TListView>;
    FUpdating: Boolean;
    procedure FillList(pList: TListView; const pIds: TArray<Integer>);
    procedure ListItemChecked(Sender: TObject; pItem: TListItem);
    procedure ListInfoTip(Sender: TObject; pItem: TListItem; var pInfoTip: string);
    procedure ListCustomDrawItem(Sender: TCustomListView; pItem: TListItem; pState: TCustomDrawState; var pDefaultDraw: Boolean);
    function PageList: TListView;
    function RowOf(pId: Integer): TGpdRow;
    procedure ShowTicks;
  public
    /// <summary>Builds the dialog for a plan.</summary>
    /// <param name="AOwner">Owner, as for any form.</param>
    /// <param name="pModel">The plan and its tick state; must not be nil; the caller owns it.</param>
    constructor CreateFor(AOwner: TComponent; pModel: TGridPropDiffModel);
    /// <summary>The lists: All changes first, then one per column page.</summary>
    property Lists: TArray<TListView> read FLists;
    /// <summary>The model the dialog ticks.</summary>
    property Model: TGridPropDiffModel read FModel;
  end;

/// <summary>Shows the diff dialog for a write-grid plan and, on Write, copies the ticks into the plan the plugin
/// applies (the --select file then names exactly the ticked changes).</summary>
/// <param name="pPlanJson">Output of `repo write-grid ... --columns NAMES --json` (the dry run).</param>
/// <param name="pPlan">The plan ParseChanges made of the same output; Checked is set from the ticks on Write.</param>
/// <returns>True when the user pressed Write with at least one change ticked.</returns>
/// <exception cref="EGridPropDiffError">The output holds no write-grid plan.</exception>
function ConfirmGridPropDiff(const pPlanJson: string; var pPlan: TFsPlan): Boolean;

/// <summary>Asks which existing columns of a view to compare with the repository (no column is selected in the
/// designer).</summary>
/// <param name="pColumns">The view's columns.</param>
/// <param name="pChosen">The ticked names.</param>
/// <returns>True when the user pressed OK; False on Cancel. OK with nothing ticked is True with an empty pChosen: no
/// --columns, the 1.61 write (insert the missing columns only).</returns>
function PickGridColumns(const pColumns: TArray<string>; out pChosen: TArray<string>): Boolean;

implementation

{$R *.dfm}

const
  NEW_COLUMNS_PAGE = 'New columns';
  WRITE_CAPTION = 'Write %d';
  PICK_WIDTH = 320;
  PICK_HEIGHT = 360;
  PICK_BUTTON_WIDTH = 75;
  PICK_MARGIN = 8;
  PICK_LIST_HEIGHT = PICK_HEIGHT - 48;
  PICK_BUTTON_TOP = PICK_HEIGHT - 30;
  PICK_BUTTON_HEIGHT = 24;
  PICK_OK_LEFT = PICK_WIDTH - 2 * (PICK_BUTTON_WIDTH + PICK_MARGIN);
  PICK_CANCEL_LEFT = PICK_WIDTH - PICK_BUTTON_WIDTH - PICK_MARGIN;
  PICK_LIST_WIDTH = PICK_WIDTH - 2 * PICK_MARGIN;

constructor TGridPropDiffForm.CreateFor(AOwner: TComponent; pModel: TGridPropDiffModel);
var
  VColumn: string;
  VPage: TTabSheet;
  VList: TListView;
  VI: Integer;
  VAll: TArray<Integer>;
  VRow: TGpdRow;
  VListColumn: TListColumn;
begin
  inherited Create(AOwner);
  FModel := pModel;
  Caption := 'Write to Grid -- ' + pModel.View + ': what will change';
  VAll := nil;
  for VRow in pModel.Rows do
    VAll := VAll + [VRow.Id];
  FLists := [ListAll];
  FillList(ListAll, VAll);
  for VColumn in pModel.Selection + [''] do
  begin
    VPage := TTabSheet.Create(Self);
    VPage.PageControl := ColumnPages;
    VPage.Caption := if VColumn = '' then NEW_COLUMNS_PAGE else VColumn;
    VList := TListView.Create(Self);
    VList.Parent := VPage;
    VList.Align := alClient;
    VList.ViewStyle := vsReport;
    VList.Checkboxes := True;
    VList.ReadOnly := True;
    VList.RowSelect := True;
    VList.ShowHint := True;
    for VI := 0 to ListAll.Columns.Count - 1 do
    begin
      VListColumn := VList.Columns.Add;
      VListColumn.Caption := ListAll.Columns[VI].Caption;
      VListColumn.Width := ListAll.Columns[VI].Width;
    end;
    FillList(VList, pModel.IdsOfColumn(VColumn));
    FLists := FLists + [VList];
  end;
  ObjectPick.Items.BeginUpdate;
  try
    for VI := 0 to High(pModel.Texts) do
      ObjectPick.Items.Add(pModel.Texts[VI].ObjectName + ' (' + pModel.Texts[VI].ObjClass + ')');
  finally
    ObjectPick.Items.EndUpdate;
  end;
  if ObjectPick.Items.Count > 0 then
    ObjectPick.ItemIndex := 0;
  ShowTicks;
end;

function TGridPropDiffForm.RowOf(pId: Integer): TGpdRow;
var
  VRow: TGpdRow;
begin
  for VRow in FModel.Rows do
    if VRow.Id = pId then
      Exit(VRow);
  Result := Default(TGpdRow);
end;

procedure TGridPropDiffForm.FillList(pList: TListView; const pIds: TArray<Integer>);
var
  VId: Integer;
  VRow: TGpdRow;
  VItem: TListItem;
begin
  pList.OnItemChecked := ListItemChecked;
  pList.OnInfoTip := ListInfoTip;
  pList.OnCustomDrawItem := ListCustomDrawItem;
  pList.Items.BeginUpdate;
  try
    for VId in pIds do
    begin
      VRow := RowOf(VId);
      VItem := pList.Items.Add;
      VItem.Caption := '';
      VItem.Data := Pointer(NativeInt(VId));
      VItem.SubItems.Add(IntToStr(VRow.Id));
      VItem.SubItems.Add(VRow.Column);
      VItem.SubItems.Add(VRow.PropertyName);
      VItem.SubItems.Add(VRow.Current);
      VItem.SubItems.Add(VRow.Repository);
      VItem.SubItems.Add(VRow.Source);
      VItem.SubItems.Add(VRow.Op);
      VItem.SubItems.Add(if VRow.Blocked <> '' then 'BLOCKED: ' + VRow.Blocked else VRow.Note);
    end;
  finally
    pList.Items.EndUpdate;
  end;
end;

procedure TGridPropDiffForm.ShowTicks;
var
  VList: TListView;
  VI, VText: Integer;
begin
  FUpdating := True;
  try
    for VList in FLists do
      for VI := 0 to VList.Items.Count - 1 do
        VList.Items[VI].Checked := FModel.Ticked(Integer(NativeInt(VList.Items[VI].Data)));
  finally
    FUpdating := False;
  end;
  WriteButton.Caption := Format(WRITE_CAPTION, [Length(FModel.TickedIds)]);
  WriteButton.Enabled := Length(FModel.TickedIds) > 0;
  VText := ObjectPick.ItemIndex;
  if InRange(VText, 0, High(FModel.Texts)) then
  begin
    BeforeMemo.Lines.Text := string.Join(sLineBreak, FModel.Texts[VText].Before);
    AfterMemo.Lines.Text := string.Join(sLineBreak, FModel.AfterLines(VText));
  end;
end;

procedure TGridPropDiffForm.ListItemChecked(Sender: TObject; pItem: TListItem);
begin
  if FUpdating then
    Exit;
  FModel.SetTicked(Integer(NativeInt(pItem.Data)), pItem.Checked);
  ShowTicks;
end;

procedure TGridPropDiffForm.ListInfoTip(Sender: TObject; pItem: TListItem; var pInfoTip: string);
var
  VRow: TGpdRow;
begin
  VRow := RowOf(Integer(NativeInt(pItem.Data)));
  pInfoTip := if VRow.Blocked <> '' then 'Blocked: ' + VRow.Blocked else VRow.Note;
end;

procedure TGridPropDiffForm.ListCustomDrawItem(Sender: TCustomListView; pItem: TListItem; pState: TCustomDrawState;
  var pDefaultDraw: Boolean);
begin
  if RowOf(Integer(NativeInt(pItem.Data))).Blocked <> '' then
    Sender.Canvas.Font.Color := clGrayText;
  pDefaultDraw := True;
end;

function TGridPropDiffForm.PageList: TListView;
begin
  Result := ListAll;
  if (Pages.ActivePage = TabColumns) and (ColumnPages.ActivePageIndex >= 0)
    and (ColumnPages.ActivePageIndex + 1 <= High(FLists)) then
    Result := FLists[ColumnPages.ActivePageIndex + 1];
end;

procedure TGridPropDiffForm.TickAllButtonClick(Sender: TObject);
var
  VList: TListView;
  VI: Integer;
begin
  VList := PageList;
  for VI := 0 to VList.Items.Count - 1 do
    FModel.SetTicked(Integer(NativeInt(VList.Items[VI].Data)), True);
  ShowTicks;
end;

procedure TGridPropDiffForm.UntickAllButtonClick(Sender: TObject);
var
  VList: TListView;
  VI: Integer;
begin
  VList := PageList;
  for VI := 0 to VList.Items.Count - 1 do
    FModel.SetTicked(Integer(NativeInt(VList.Items[VI].Data)), False);
  ShowTicks;
end;

procedure TGridPropDiffForm.ObjectPickChange(Sender: TObject);
begin
  ShowTicks;
end;

procedure TGridPropDiffForm.TabTextResize(Sender: TObject);
begin
  BeforeMemo.Width := (TabText.ClientWidth - TextSplitter.Width) div 2;
end;

function ConfirmGridPropDiff(const pPlanJson: string; var pPlan: TFsPlan): Boolean;
var
  VModel: TGridPropDiffModel;
  VForm: TGridPropDiffForm;
  VI: Integer;
begin
  VModel := TGridPropDiffModel.Create(pPlanJson);
  try
    VForm := TGridPropDiffForm.CreateFor(nil, VModel);
    try
      Result := (VForm.ShowModal = mrOk) and (Length(VModel.TickedIds) > 0);
    finally
      VForm.Free;
    end;
    if Result then
      for VI := 0 to High(pPlan.Changes) do
        pPlan.Changes[VI].Checked := VModel.Ticked(pPlan.Changes[VI].Id);
  finally
    VModel.Free;
  end;
end;

function PickGridColumns(const pColumns: TArray<string>; out pChosen: TArray<string>): Boolean;
var
  VForm: TForm;
  VList: TListView;
  VOk, VCancel: TButton;
  VColumn: string;
  VI: Integer;
begin
  pChosen := nil;
  VForm := TForm.CreateNew(nil);
  try
    VForm.Caption := 'Compare columns with the repository (none ticked: only insert the missing columns)';
    VForm.Position := poScreenCenter;
    VForm.ClientWidth := PICK_WIDTH;
    VForm.ClientHeight := PICK_HEIGHT;
    VList := TListView.Create(VForm);
    VList.Parent := VForm; // dl:ok object-leak@d99f -- REVIEWED v162 GRIDPROP: created with Owner = VForm, freed with it
    VList.SetBounds(PICK_MARGIN, PICK_MARGIN, PICK_LIST_WIDTH, PICK_LIST_HEIGHT);
    VList.ViewStyle := vsList;
    VList.Checkboxes := True;
    VList.ReadOnly := True;
    VList.Items.BeginUpdate;
    try
      for VColumn in pColumns do
        VList.Items.Add.Caption := VColumn;
    finally
      VList.Items.EndUpdate;
    end;
    VOk := TButton.Create(VForm);
    VOk.Parent := VForm; // dl:ok object-leak@88f1 -- REVIEWED v162 GRIDPROP: created with Owner = VForm, freed with it
    VOk.Caption := 'OK';
    VOk.ModalResult := mrOk;
    VOk.Default := True;
    VOk.SetBounds(PICK_OK_LEFT, PICK_BUTTON_TOP, PICK_BUTTON_WIDTH, PICK_BUTTON_HEIGHT);
    VCancel := TButton.Create(VForm);
    VCancel.Parent := VForm; // dl:ok object-leak@7176 -- REVIEWED v162 GRIDPROP: created with Owner = VForm, freed with it
    VCancel.Caption := 'Cancel';
    VCancel.ModalResult := mrCancel;
    VCancel.Cancel := True;
    VCancel.SetBounds(PICK_CANCEL_LEFT, PICK_BUTTON_TOP, PICK_BUTTON_WIDTH, PICK_BUTTON_HEIGHT);
    Result := VForm.ShowModal = mrOk;
    if Result then
      for VI := 0 to VList.Items.Count - 1 do
        if VList.Items[VI].Checked then
          pChosen := pChosen + [VList.Items[VI].Caption];
  finally
    VForm.Free;
  end;
end;

end.
