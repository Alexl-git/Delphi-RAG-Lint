unit DragLint.Plugin.RefactorDialog;

{ The ONE refactor dialog every drag-lint refactoring shows (2.1 row F02): input fields described by a
  TRefactorDialogSpec, Preview (the verb's --preview-json, refactor-preview/1), a refusal / summary banner, the
  changed files and their hunks, Apply (runs the preview's apply_cmd) and Close.

  Plan, then preview, then Apply (owner ruling 2026-12-20): Apply is enabled only by a valid, not refused preview
  that changes something and was run with the CURRENT field values; editing a field disables it again. Apply never
  saves: an open target with unsaved changes refuses it (UnsavedTargetRefusal, 1.70 rule).

  A code-built TForm (TForm.CreateNew, no .dfm) of plain VCL controls -- no DevExpress, so no new package
  `requires` (Delphi_IDE_OptionsPage_HOWTO rules 2 and 4). No ToolsAPI here: DLTester creates the form headless
  with a stub runner (area v210refdlg). The IDE wiring (BufferIsModified, stamps, reload) is
  DragLint.Plugin.RefactorDialogIde.ShowIdeRefactorDialog -- command units call that, not this unit. }

interface

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.CheckLst,
  Vcl.Grids,
  DragLint.Plugin.ApplyReload,
  DragLint.Plugin.RefactorDialogModel;

type
  /// <summary>Called with the files an Apply is about to rewrite, before the run starts.</summary>
  /// <param name="pFiles">The preview's file paths.</param>
  TRefactorBeforeApply = reference to procedure(const pFiles: TArray<string>);

  /// <summary>Called on the main thread when an Apply run has ended.</summary>
  /// <param name="pExitCode">The apply run's exit code.</param>
  /// <param name="pOutput">Its output.</param>
  /// <param name="pFiles">The files the preview named.</param>
  /// <returns>A note appended to the banner ('' = none), e.g. which editors were reloaded.</returns>
  TRefactorApplied = reference to function(pExitCode: Integer; const pOutput: string; const pFiles: TArray<string>): string;

  /// <summary>The shared refactor dialog: fields, Preview, banner, file list + hunk view, Apply, Close.</summary>
  /// <remarks>
  /// Create with CreateDialog; show modally (ShowModal) or drive it headless (tests). Main thread only. The dialog
  /// cannot close while a run is in flight; a run's answer that arrives after the dialog is freed is dropped.
  /// Owns its controls; does not own the runner or the callbacks.
  /// </remarks>
  TRefactorDialog = class(TForm)  // dl:ok high-response@3d00, god-class@3d00 -- REVIEWED 2026-12-20 one form owns fields, preview, file list, hunk view and apply; the pure part is in RefactorDialogModel; one form owns fields, row buttons, preview, file list, hunk view and apply; the pure parts are in RefactorDialogModel and ChangeSignatureModel
  strict private
    FSpec: TRefactorDialogSpec;
    FRunner: TRefactorRunner;
    FIsModified: TIsModified;
    FOnBeforeApply: TRefactorBeforeApply;
    FOnApplied: TRefactorApplied;
    FFieldControls: TArray<TControl>;
    FLabelWidth: Integer;
    FPreview: TRefactorPreviewDoc;
    FPreviewedValues: TArray<string>;
    FBusy: Boolean;
    FBanner: TLabel;
    FFileList: TListView;
    FHunkMemo: TMemo;
    FBtnPreview: TButton;
    FBtnApply: TButton;
    FBtnClose: TButton;
    FRowGrid: TStringGrid;
    FRowButtons: array[TRowAction] of TButton;
    FLockedCells: TArray<string>;
    FRowGridInitial: string;
    procedure BuildControls;
    function AddFieldControl(pParent: TWinControl; const pField: TRefactorField; pTop: Integer): Integer;
    function NewButton(pParent: TWinControl; const pCaption: string): TButton;
    class procedure SetChecked(pList: TCheckListBox; const pValue: string); static;
    class procedure FitColumns(pGrid: TStringGrid); static;
    class procedure SetGridRows(pGrid: TStringGrid; const pValue: string; pSpareRows: Integer); static;
    function RowButton(pAction: TRowAction; const pCaption: string; pParent: TWinControl; pTop: Integer): TButton;
    procedure RowButtonClick(Sender: TObject);
    procedure RowGridSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);  // dl:ok param-name-prefix@8167 -- VCL event signature TSelectCellEvent fixes the parameter names
    procedure RefreshRowButtons;
    function SelectedDataRow: Integer;
    class function RowIsEmpty(pGrid: TStringGrid; pRow: Integer): Boolean; static;
    procedure SwapRows(pA, pB: Integer);
    procedure RemoveRow(pRow: Integer);
    function GetRowButtons(pAction: TRowAction): TButton;
    procedure FieldChanged(Sender: TObject);
    procedure UpdateFieldsActive;
    procedure FieldExit(Sender: TObject);
    procedure RefreshFrom(pIndex: Integer);
    procedure GridEdited(Sender: TObject; ACol, ARow: Integer; const AValue: string);
    procedure PreviewClick(Sender: TObject);
    procedure ApplyClick(Sender: TObject);
    procedure FileSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure CloseQueryHandler(Sender: TObject; var ACanClose: Boolean);
    procedure SetBusy(pBusy: Boolean);
    procedure UpdateApplyEnabled;
    procedure ShowPreview(pExitCode: Integer; const pOutput: string);
    procedure Run(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone);
    function GetBannerText: string;
  protected
    /// <summary>Starts the first preview of a dialog with PreviewOnShow.</summary>
    procedure DoShow; override;
    /// <summary>Gives the columns of the grids the new width.</summary>
    procedure Resize; override;
  public
    /// <summary>Builds the dialog for one refactoring.</summary>
    /// <param name="AOwner">The owner (nil for a dialog the caller frees).</param>
    /// <param name="pSpec">Fields, verb, exe and fixed arguments.</param>
    /// <param name="pRunner">Runs a command line (DefaultRefactorRunner in the IDE, a stub in tests); must not be nil.</param>
    /// <param name="pIsModified">Whether a file's editor has unsaved changes (nil = never).</param>
    /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
    /// <exception cref="EArgumentNilException">pRunner is nil.</exception>
    constructor CreateDialog(AOwner: TComponent; const pSpec: TRefactorDialogSpec; const pRunner: TRefactorRunner;
      const pIsModified: TIsModified; pPPI: Integer = 0);
    /// <summary>Unregisters the dialog so a late run answer is dropped.</summary>
    destructor Destroy; override;
    /// <summary>The current value of every field, in field order (checklist: checked items, one per line; grid:
    /// rows by line, cells by #9).</summary>
    /// <returns>One value per field.</returns>
    function FieldValues: TArray<string>;
    /// <summary>Sets one field's value as the user would (and so makes an existing preview stale).</summary>
    /// <param name="pIndex">The field index.</param>
    /// <param name="pValue">The value, in the FieldValues form.</param>
    /// <exception cref="EArgumentOutOfRangeException">pIndex is not a field.</exception>
    procedure SetFieldValue(pIndex: Integer; const pValue: string);
    /// <summary>Whether a toggle-edit field's check box is checked.</summary>
    /// <param name="pIndex">The field index (an rfkToggleEdit field).</param>
    /// <returns>True when checked; False for a field of another kind.</returns>
    function ToggleChecked(pIndex: Integer): Boolean;
    /// <summary>The choices a combo field offers now (after an OnRefresh they are the refreshed ones).</summary>
    /// <param name="pIndex">The field index.</param>
    /// <returns>The items; empty for a field that is not a combo.</returns>
    function FieldItems(pIndex: Integer): TArray<string>;
    /// <summary>Whether a field's control is switched on (a field with WhenField is off while its controlling field differs).</summary>
    /// <param name="pIndex">The field index.</param>
    /// <returns>True when the control is enabled.</returns>
    /// <exception cref="EArgumentOutOfRangeException">pIndex is not a field.</exception>
    function FieldEnabled(pIndex: Integer): Boolean;
    /// <summary>The last preview (Valid = False before the first one).</summary>
    property Preview: TRefactorPreviewDoc read FPreview;
    /// <summary>The banner line (refusal, summary, validation or apply result).</summary>
    property BannerText: string read GetBannerText;
    /// <summary>The Preview button.</summary>
    property BtnPreview: TButton read FBtnPreview;
    /// <summary>The Apply button (enabled only by a fresh, non-refused preview).</summary>
    property BtnApply: TButton read FBtnApply;
    /// <summary>The Close button.</summary>
    property BtnClose: TButton read FBtnClose;
    /// <summary>The grid of the field that has RowButtons (nil when no field has them).</summary>
    property RowGrid: TStringGrid read FRowGrid;
    /// <summary>One row button of that grid (nil when no field has RowButtons).</summary>
    property RowButtons[pAction: TRowAction]: TButton read GetRowButtons;
    /// <summary>One row per previewed file.</summary>
    property FileList: TListView read FFileList;
    /// <summary>The selected file's hunks; after Apply, the apply run's output.</summary>
    property HunkMemo: TMemo read FHunkMemo;
    /// <summary>Called before an Apply run with the files it rewrites (the IDE stamps open files here).</summary>
    property OnBeforeApply: TRefactorBeforeApply read FOnBeforeApply write FOnBeforeApply;
    /// <summary>Called after an Apply run (the IDE reloads the changed editors here).</summary>
    property OnApplied: TRefactorApplied read FOnApplied write FOnApplied;
  end;

/// <summary>The production runner: RunRefactorCliAsync (off the main thread, stall-bounded).</summary>
/// <returns>A runner that calls pDone on the main thread.</returns>
function DefaultRefactorRunner: TRefactorRunner;

/// <summary>Shows a refactor dialog modally and frees it.</summary>
/// <param name="pSpec">The dialog spec.</param>
/// <param name="pRunner">The runner (DefaultRefactorRunner in the IDE).</param>
/// <param name="pIsModified">Unsaved-buffer check (nil = never).</param>
/// <param name="pBeforeApply">Before-apply hook (nil = none).</param>
/// <param name="pApplied">After-apply hook (nil = none).</param>
/// <remarks>Main thread only. Command units use DragLint.Plugin.RefactorDialogIde.ShowIdeRefactorDialog, which
/// passes the IDE hooks.</remarks>
procedure ShowSharedRefactorDialog(const pSpec: TRefactorDialogSpec; const pRunner: TRefactorRunner;
  const pIsModified: TIsModified; const pBeforeApply: TRefactorBeforeApply; const pApplied: TRefactorApplied);

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Dialogs,
  Vcl.Graphics,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.RefactorRun;  // dl:ok uses-global-census@b06d -- REVIEWED 2026-12-21 INT21: uses the unit only for its constants; nothing to move

const
  FORM_WIDTH = 920;
  FORM_HEIGHT = 660;
  MARGIN = 8;
  LABEL_WIDTH = 120;
  LABEL_NUDGE = 4;
  ROW_GAP = 4;
  LIST_HEIGHT = 84;
  GRID_HEIGHT = 124;
  GRID_SPARE_ROWS = 2;
  GRID_ROW_AIR = 7; { the lines of the cells and a little room above and below the text }
  DIGITS_AND_TAILS = '0gy';
  ROW_BUTTON_GAP = 4;
  ROW_BUTTON_CAPTIONS: array[TRowAction] of string = ('Add', 'Remove', 'Up', 'Down', 'Reset');
  FILE_LIST_WIDTH = 300;
  BUTTON_WIDTH = 90;
  MEMO_FONT = 'Consolas';
  MEMO_FONT_SIZE = 9;
  TOGGLE_CHECK_WIDTH = 120;

type
  { rfkToggleEdit: a check box that switches an edit on. Value = the edit's text when checked, else ''. }
  TToggleEdit = class(TPanel)
  strict private
    FCheck: TCheckBox;
    FEdit: TEdit;
    FSuggest: string;
    FOnChanged: TNotifyEvent;
    procedure CheckClicked(Sender: TObject);
    procedure EditChanged(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; const pCaption, pSuggest: string; pOnChanged: TNotifyEvent); reintroduce;
    function Value: string;
    procedure SetValue(const pValue: string);
    function Checked: Boolean;
  end;

constructor TToggleEdit.Create(AOwner: TComponent; const pCaption, pSuggest: string; pOnChanged: TNotifyEvent);
begin
  inherited Create(AOwner);
  FSuggest:= pSuggest;
  FOnChanged:= pOnChanged;
  BevelOuter:= bvNone;
  ShowCaption:= False;
  FCheck:= TCheckBox.Create(Self);
  FCheck.Parent:= Self;
  FCheck.Align:= alLeft;
  FCheck.Width:= ScaleValue(TOGGLE_CHECK_WIDTH);
  FCheck.Caption:= pCaption;
  FCheck.OnClick:= CheckClicked;
  FEdit:= TEdit.Create(Self);
  FEdit.Parent:= Self;
  FEdit.Align:= alClient;
  FEdit.Enabled:= False;
  FEdit.OnChange:= EditChanged;
  Height:= FEdit.Height;
end;

procedure TToggleEdit.CheckClicked(Sender: TObject);
begin
  FEdit.Enabled:= FCheck.Checked;
  if FCheck.Checked and (FEdit.Text = '') then FEdit.Text:= FSuggest;
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

procedure TToggleEdit.EditChanged(Sender: TObject);
begin
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

function TToggleEdit.Checked: Boolean;
begin
  Result:= FCheck.Checked;
end;

function TToggleEdit.Value: string;
begin
  Result:= if FCheck.Checked then Trim(FEdit.Text) else '';
end;

procedure TToggleEdit.SetValue(const pValue: string);
begin
  FCheck.Checked:= pValue <> '';
  FEdit.Enabled:= FCheck.Checked;
  if pValue <> '' then FEdit.Text:= pValue;
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

var
  { Every live dialog; main thread only. A run's answer reaches only a dialog still listed. }
  GLiveDialogs: TList<TObject> = nil;

function DefaultRefactorRunner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      RunRefactorCliAsync(pCmdLine,
        procedure(AExitCode: Integer; const AOutput: string)
        begin
          pDone(AExitCode, AOutput);
        end, pStallMs);
    end;
end;

procedure ShowSharedRefactorDialog(const pSpec: TRefactorDialogSpec; const pRunner: TRefactorRunner;
  const pIsModified: TIsModified; const pBeforeApply: TRefactorBeforeApply; const pApplied: TRefactorApplied);
begin
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, pSpec, pRunner, pIsModified);
  try
    F.OnBeforeApply:= pBeforeApply;
    F.OnApplied:= pApplied;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

{ ---- TRefactorDialog ---- }

constructor TRefactorDialog.CreateDialog(AOwner: TComponent; const pSpec: TRefactorDialogSpec;
  const pRunner: TRefactorRunner; const pIsModified: TIsModified; pPPI: Integer);
begin
  if not Assigned(pRunner) then raise EArgumentNilException.Create('TRefactorDialog: runner is nil');
  inherited CreateScaledNew(AOwner, pPPI);
  ThemeUiFont(Font, CurrentPPI); { before the layout: the rows follow the height of the edits }
  FSpec:= pSpec;
  FRunner:= pRunner;
  FIsModified:= pIsModified;
  FPreview:= Default(TRefactorPreviewDoc);
  if GLiveDialogs <> nil then GLiveDialogs.Add(Self);
  BuildControls;
  RefreshRowButtons;
  UpdateApplyEnabled;
  ThemeForm(Self, TRefactorDialog);
end;

destructor TRefactorDialog.Destroy;
begin
  if GLiveDialogs <> nil then GLiveDialogs.Remove(Self);
  inherited Destroy;
end;

{ The caption of a row's label; a required field is starred. }
function LabelText(const pField: TRefactorField): string;
begin
  Result:= pField.Caption + (if pField.Required then ' *' else '');
end;

procedure TRefactorDialog.BuildControls;
var
  Fields : TPanel;
  Buttons: TPanel;
  Split  : TSplitter;
  Top    : Integer;
begin
  Caption:= FSpec.Title;
  ClientWidth:= ScaleValue(FORM_WIDTH);
  ClientHeight:= ScaleValue(FORM_HEIGHT);
  Position:= poScreenCenter;
  BorderIcons:= [biSystemMenu, biMaximize];
  OnCloseQuery:= CloseQueryHandler;

  Fields:= TPanel.Create(Self);
  Fields.Parent:= Self;
  Fields.Align:= alTop;
  Fields.BevelOuter:= bvNone;
  Top:= ScaleValue(MARGIN);
  { the label column takes the longest label in the font of the IDE }
  Canvas.Font:= Font;
  FLabelWidth:= ScaleValue(LABEL_WIDTH);
  for var Field: TRefactorField in FSpec.Fields do
    if Field.Kind <> rfkCheck then FLabelWidth:= Max(FLabelWidth, Canvas.TextWidth(LabelText(Field)) + ScaleValue(MARGIN));
  SetLength(FFieldControls, Length(FSpec.Fields));
  for var I: Integer:= 0 to High(FSpec.Fields) do
  begin
    Top:= AddFieldControl(Fields, FSpec.Fields[I], Top);
    FFieldControls[I]:= Fields.Controls[Fields.ControlCount - 1];
  end;
  Fields.Height:= Top;

  FBanner:= TLabel.Create(Self);
  FBanner.Parent:= Self;
  FBanner.Align:= alTop;
  FBanner.AlignWithMargins:= True;
  FBanner.WordWrap:= True;
  FBanner.Font.Style:= [fsBold];
  FBanner.Caption:= if FSpec.Notice <> '' then FSpec.Notice else 'Fill in the fields, then Preview.';
  if FSpec.PreviewBlockedReason <> '' then FBanner.Caption:= FSpec.PreviewBlockedReason;

  Buttons:= TPanel.Create(Self);
  Buttons.Parent:= Self;
  Buttons.Align:= alBottom;
  Buttons.AutoSize:= True;
  Buttons.BevelOuter:= bvNone;

  { alRight: the first one created sits rightmost -> Preview | Apply | Close }
  FBtnClose:= NewButton(Buttons, 'Close');
  FBtnClose.Cancel:= True;
  FBtnClose.ModalResult:= mrCancel;
  FBtnApply:= NewButton(Buttons, 'Apply');
  FBtnApply.OnClick:= ApplyClick;
  FBtnPreview:= NewButton(Buttons, 'Preview');
  FBtnPreview.Default:= True;
  FBtnPreview.OnClick:= PreviewClick;
  FBtnPreview.Enabled:= FSpec.PreviewBlockedReason = '';

  FFileList:= TListView.Create(Self);
  FFileList.Parent:= Self;
  FFileList.Align:= alLeft;
  FFileList.Width:= ScaleValue(FILE_LIST_WIDTH);
  FFileList.ViewStyle:= vsReport;
  FFileList.ReadOnly:= True;
  FFileList.RowSelect:= True;
  FFileList.HideSelection:= False;
  FFileList.Columns.Add.Caption:= 'File';
  FFileList.Columns[0].AutoSize:= True;
  FFileList.OnSelectItem:= FileSelected;

  Split:= TSplitter.Create(Self);
  Split.Parent:= Self;
  Split.Align:= alLeft;
  Split.Left:= FFileList.Left + FFileList.Width;

  FHunkMemo:= TMemo.Create(Self);
  FHunkMemo.Parent:= Self;
  FHunkMemo.Align:= alClient;
  FHunkMemo.ReadOnly:= True;
  FHunkMemo.WordWrap:= False;
  FHunkMemo.ScrollBars:= ssBoth;
  if not ThemeCodeFont(FHunkMemo.Font, CurrentPPI) then { IDETHEME25: the hunk is code -- the IDE editor font }
  begin
    FHunkMemo.Font.Name:= MEMO_FONT;  // theme-ok: fallback outside the IDE (test programs), where no editor font exists -- REVIEWED 2026-12-23 IDETHEME25
    FHunkMemo.Font.Size:= MEMO_FONT_SIZE;
  end;
  UpdateFieldsActive;
end;

{ One button of the bottom bar, right-aligned with margins. }
function TRefactorDialog.NewButton(pParent: TWinControl; const pCaption: string): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Parent:= pParent;
  Result.Caption:= pCaption;
  Result.Align:= alRight;
  Result.AlignWithMargins:= True;
  Result.Width:= ScaleValue(BUTTON_WIDTH);
end;

{ One label + control row; returns the next row's top. The control is the panel's last control. }
function TRefactorDialog.AddFieldControl(pParent: TWinControl; const pField: TRefactorField; pTop: Integer): Integer;
var
  Lbl: TLabel;
  H  : Integer;
  Ctl: TControl;
begin
  if pField.Kind <> rfkCheck then { a check box carries its own caption }
  begin
    Lbl:= TLabel.Create(Self);
    Lbl.Parent:= pParent;
    Lbl.Caption:= LabelText(pField);
    Lbl.Left:= ScaleValue(MARGIN);
    Lbl.Top:= pTop + ScaleValue(LABEL_NUDGE);
  end;
  case pField.Kind of
    rfkCombo:
      begin
        var C: TComboBox:= TComboBox.Create(Self);
        C.Parent:= pParent;
        C.Style:= csDropDownList;
        C.Items.AddStrings(pField.Items);
        C.ItemIndex:= C.Items.IndexOf(pField.Value);
        C.OnChange:= FieldChanged;
        Ctl:= C;
        H:= C.Height;
      end;
    rfkChecklist:
      begin
        var C: TCheckListBox:= TCheckListBox.Create(Self);
        C.Parent:= pParent;
        C.Items.AddStrings(pField.Items);
        SetChecked(C, pField.Value);
        C.OnClickCheck:= FieldChanged;
        Ctl:= C;
        H:= ScaleValue(LIST_HEIGHT);
      end;
    rfkToggleEdit:
      begin
        var T: TToggleEdit:= TToggleEdit.Create(Self, 'in a new unit', if Length(pField.Items) > 0 then pField.Items[0] else '', FieldChanged);
        T.Parent:= pParent;
        T.SetValue(pField.Value);
        Ctl:= T;
        H:= T.Height;
      end;
    rfkCheck:
      begin
        var K: TCheckBox:= TCheckBox.Create(Self);
        K.Parent:= pParent;
        K.Caption:= pField.Caption;
        K.Checked:= pField.Value <> '';
        K.OnClick:= FieldChanged;
        Ctl:= K;
        H:= K.Height;
      end;
    rfkGrid:
      begin
        var BtnTop: Integer:= pTop;
        if pField.RowButtons then
        begin
          { created before the grid: the grid must stay the panel's last control (FFieldControls) }
          for var A: TRowAction:= Low(TRowAction) to High(TRowAction) do
          begin
            var B: TButton:= RowButton(A, ROW_BUTTON_CAPTIONS[A], pParent, BtnTop);
            BtnTop:= BtnTop + B.Height + ScaleValue(ROW_BUTTON_GAP);
          end;
        end;
        var G: TStringGrid:= TStringGrid.Create(Self);
        G.Parent:= pParent;
        G.FixedCols:= 0;
        G.ColCount:= Max(1, Length(pField.Columns));
        G.RowCount:= 1 + GRID_SPARE_ROWS;
        G.FixedRows:= 1;
        G.DefaultRowHeight:= Canvas.TextHeight(DIGITS_AND_TAILS) + ScaleValue(GRID_ROW_AIR);
        G.Options:= G.Options + [goEditing, goColSizing];
        for var C: Integer:= 0 to High(pField.Columns) do G.Cells[C, 0]:= pField.Columns[C];
        SetGridRows(G, pField.Value, if pField.RowButtons then 0 else GRID_SPARE_ROWS);
        G.OnSetEditText:= GridEdited;
        Ctl:= G;
        H:= ScaleValue(GRID_HEIGHT);
        if pField.RowButtons then
        begin
          FRowGrid:= G;
          FRowGridInitial:= pField.Value;
          if pField.LockInitialRows then
            for var Row: string in pField.Value.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
              FLockedCells:= FLockedCells + [Row.Split([#9])[0]];
          G.OnSelectCell:= RowGridSelectCell;
          H:= Max(H, BtnTop - pTop);
        end;
      end;
  else
    var E: TEdit:= TEdit.Create(Self);
    E.Parent:= pParent;
    E.Text:= pField.Value;
    E.OnChange:= FieldChanged;
    if pField.RefreshOnChange then E.OnExit:= FieldExit;
    Ctl:= E;
    H:= E.Height;
  end;
  Ctl.Left:= ScaleValue(MARGIN) + FLabelWidth;
  Ctl.Top:= pTop;
  Ctl.Width:= pParent.ClientWidth - Ctl.Left - ScaleValue(MARGIN)
    - (if (pField.Kind = rfkGrid) and pField.RowButtons then ScaleValue(BUTTON_WIDTH + MARGIN) else 0);
  Ctl.Height:= H;
  if Ctl is TStringGrid then FitColumns(TStringGrid(Ctl));
  Ctl.Anchors:= [akLeft, akTop, akRight];
  Result:= pTop + H + ScaleValue(ROW_GAP);
end;

{ Checks exactly the items named in pValue (comma or line separated, any case). }
class procedure TRefactorDialog.SetChecked(pList: TCheckListBox; const pValue: string);
begin
  var Wanted: TArray<string>:= pValue.Split([',', #10, #13], TStringSplitOptions.ExcludeEmpty);
  for var J: Integer:= 0 to pList.Items.Count - 1 do
  begin
    pList.Checked[J]:= False;
    for var S: string in Wanted do
      if SameText(Trim(S), pList.Items[J]) then pList.Checked[J]:= True;
  end;
end;

{ Equal shares of the width: a column of the default width cut its title and the parameter in it. }
class procedure TRefactorDialog.FitColumns(pGrid: TStringGrid);
begin
  pGrid.DefaultColWidth:= Max(1, pGrid.ClientWidth div pGrid.ColCount - pGrid.GridLineWidth);
end;

procedure TRefactorDialog.Resize;
begin
  inherited;
  for var Ctl in FFieldControls do
    if Ctl is TStringGrid then FitColumns(TStringGrid(Ctl));
end;

{ Fills the grid's data rows from pValue (rows by line, cells by #9), keeping GRID_SPARE_ROWS empty rows to type in. }
class procedure TRefactorDialog.SetGridRows(pGrid: TStringGrid; const pValue: string; pSpareRows: Integer);
begin
  var Rows: TArray<string>:= pValue.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty);
  pGrid.RowCount:= pGrid.FixedRows + Max(Length(Rows) + pSpareRows, 1);
  for var R: Integer:= pGrid.FixedRows to pGrid.RowCount - 1 do pGrid.Rows[R].Clear;
  for var R: Integer:= 0 to High(Rows) do
  begin
    var Cells: TArray<string>:= Rows[R].Split([#9]);
    for var C: Integer:= 0 to Min(High(Cells), pGrid.ColCount - 1) do pGrid.Cells[C, R + pGrid.FixedRows]:= Cells[C];
  end;
end;

function TRefactorDialog.FieldValues: TArray<string>;
begin
  SetLength(Result, Length(FFieldControls));
  for var I: Integer:= 0 to High(FFieldControls) do
  begin
    var Ctl: TControl:= FFieldControls[I];
    if Ctl is TComboBox then Result[I]:= TComboBox(Ctl).Text
    else if Ctl is TCheckBox then Result[I]:= if TCheckBox(Ctl).Checked then '1' else ''
    else if Ctl is TCheckListBox then
    begin
      var L: TCheckListBox:= TCheckListBox(Ctl);
      var Parts: TArray<string>:= nil;
      for var J: Integer:= 0 to L.Items.Count - 1 do
        if L.Checked[J] then Parts:= Parts + [L.Items[J]];
      Result[I]:= string.Join(sLineBreak, Parts);
    end
    else if Ctl is TStringGrid then
    begin
      var G: TStringGrid:= TStringGrid(Ctl);
      var Rows: TArray<string>:= nil;
      for var R: Integer:= G.FixedRows to G.RowCount - 1 do
      begin
        var Row: string:= string.Join(#9, G.Rows[R].ToStringArray);
        if Row.Replace(#9, '').Trim <> '' then Rows:= Rows + [Row];
      end;
      Result[I]:= string.Join(sLineBreak, Rows);
    end
    else if Ctl is TToggleEdit then Result[I]:= TToggleEdit(Ctl).Value
    else if Ctl is TEdit then Result[I]:= TEdit(Ctl).Text;
  end;
end;

procedure TRefactorDialog.SetFieldValue(pIndex: Integer; const pValue: string);
begin
  if (pIndex < 0) or (pIndex > High(FFieldControls)) then
    raise EArgumentOutOfRangeException.CreateFmt('TRefactorDialog: no field %d', [pIndex]);
  var Ctl: TControl:= FFieldControls[pIndex];
  if Ctl is TComboBox then TComboBox(Ctl).ItemIndex:= TComboBox(Ctl).Items.IndexOf(pValue)
  else if Ctl is TCheckBox then TCheckBox(Ctl).Checked:= pValue <> ''
  else if Ctl is TCheckListBox then SetChecked(TCheckListBox(Ctl), pValue)
  else if Ctl is TStringGrid then SetGridRows(TStringGrid(Ctl), pValue, if FSpec.Fields[pIndex].RowButtons then 0 else GRID_SPARE_ROWS)
  else if Ctl is TToggleEdit then TToggleEdit(Ctl).SetValue(pValue)
  else if Ctl is TEdit then TEdit(Ctl).Text:= pValue;
  RefreshRowButtons;
  UpdateFieldsActive;
  UpdateApplyEnabled;
  RefreshFrom(pIndex);
end;

function TRefactorDialog.FieldItems(pIndex: Integer): TArray<string>;
begin
  Result:= nil;
  if (pIndex >= 0) and (pIndex <= High(FFieldControls)) and (FFieldControls[pIndex] is TComboBox) then
    Result:= TComboBox(FFieldControls[pIndex]).Items.ToStringArray;
end;

function TRefactorDialog.ToggleChecked(pIndex: Integer): Boolean;
begin
  Result:= InRange(pIndex, 0, High(FFieldControls)) and (FFieldControls[pIndex] is TToggleEdit)
    and TToggleEdit(FFieldControls[pIndex]).Checked;
end;

function TRefactorDialog.FieldEnabled(pIndex: Integer): Boolean;
begin
  if (pIndex < 0) or (pIndex > High(FFieldControls)) then
    raise EArgumentOutOfRangeException.CreateFmt('TRefactorDialog: no field %d', [pIndex]);
  Result:= FFieldControls[pIndex].Enabled;
end;

{ Switches each conditional field's control on or off by its WhenField (a mode combo); the label stays.
  A TToggleEdit fires FieldChanged from SetValue while BuildControls is still filling FFieldControls,
  so a slot can be nil here; BuildControls calls this again once every slot is set. }
procedure TRefactorDialog.UpdateFieldsActive;
begin
  var Values: TArray<string>:= FieldValues;
  for var I: Integer:= 0 to High(FFieldControls) do
    if FFieldControls[I] <> nil then
      FFieldControls[I].Enabled:= RefactorFieldActive(FSpec.Fields, Values, I);
end;

procedure TRefactorDialog.FieldChanged(Sender: TObject);
begin
  UpdateFieldsActive;
  UpdateApplyEnabled;
end;

procedure TRefactorDialog.FieldExit(Sender: TObject);
begin
  for var I: Integer:= 0 to High(FFieldControls) do
    if FFieldControls[I] = Sender then RefreshFrom(I);
end;

{ The field pIndex changed: when the spec asks for it, re-read the data behind the fields and refill the combo it names. }
procedure TRefactorDialog.RefreshFrom(pIndex: Integer);
var
  Me: TObject;
begin
  if not (Assigned(FSpec.OnRefresh) and FSpec.Fields[pIndex].RefreshOnChange) then Exit;
  Me:= Self;
  FSpec.OnRefresh(FieldValues,
    procedure(pFieldIndex: Integer; const pItems: TArray<string>; const pNotice: string)
    begin
      if (GLiveDialogs = nil) or not GLiveDialogs.Contains(Me) then Exit;
      if (pFieldIndex >= 0) and (pFieldIndex <= High(FFieldControls)) and (FFieldControls[pFieldIndex] is TComboBox) then
      begin
        var C: TComboBox:= TComboBox(FFieldControls[pFieldIndex]);
        C.Items.Clear;
        C.Items.AddStrings(pItems);
        C.ItemIndex:= -1;
        FSpec.Fields[pFieldIndex].Items:= pItems;
      end;
      FPreview:= Default(TRefactorPreviewDoc);
      FFileList.Items.Clear;
      FHunkMemo.Clear;
      FBanner.Caption:= if pNotice <> '' then pNotice else 'Fill in the fields, then Preview.';
      UpdateApplyEnabled;
    end);
end;

procedure TRefactorDialog.GridEdited(Sender: TObject; ACol, ARow: Integer; const AValue: string);
begin
  RefreshRowButtons;
  UpdateApplyEnabled;
end;

function TRefactorDialog.GetRowButtons(pAction: TRowAction): TButton;
begin
  Result:= FRowButtons[pAction];
end;

{ One button of the grid's right-hand column; the action rides in Tag. }
function TRefactorDialog.RowButton(pAction: TRowAction; const pCaption: string; pParent: TWinControl; pTop: Integer): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Parent:= pParent;
  Result.Caption:= pCaption;
  Result.Tag:= Ord(pAction);
  Result.Width:= ScaleValue(BUTTON_WIDTH);
  Result.Left:= pParent.ClientWidth - ScaleValue(MARGIN) - Result.Width;
  Result.Top:= pTop;
  Result.Anchors:= [akTop, akRight];
  Result.OnClick:= RowButtonClick;
  FRowButtons[pAction]:= Result;
end;

class function TRefactorDialog.RowIsEmpty(pGrid: TStringGrid; pRow: Integer): Boolean;
begin
  Result:= string.Join('', pGrid.Rows[pRow].ToStringArray).Trim = '';
end;

{ The selected row counted among the non-empty rows (what the values list shows); -1 on an empty row. }
function TRefactorDialog.SelectedDataRow: Integer;
begin
  Result:= -1;
  if (FRowGrid = nil) or (FRowGrid.Row < FRowGrid.FixedRows) or RowIsEmpty(FRowGrid, FRowGrid.Row) then Exit;
  Result:= 0;
  for var R: Integer:= FRowGrid.FixedRows to FRowGrid.Row - 1 do
    if not RowIsEmpty(FRowGrid, R) then Inc(Result);
end;

procedure TRefactorDialog.RefreshRowButtons;
begin
  if FRowGrid = nil then Exit;
  var Allowed: TRowActions:= [raAdd, raRemove, raUp, raDown];
  if Assigned(FSpec.RowActions) then Allowed:= FSpec.RowActions(FieldValues, SelectedDataRow);
  for var A: TRowAction:= Low(TRowAction) to High(TRowAction) do
    if (FRowButtons[A] <> nil) and not FBusy then FRowButtons[A].Enabled:= A in Allowed;
end;

{ A row that was there at the start cannot be typed into; a row added later can. }
procedure TRefactorDialog.RowGridSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  CanSelect:= True;
  var Locked: Boolean:= False;
  for var S: string in FLockedCells do
    if (S <> '') and (S = FRowGrid.Cells[0, ARow]) then Locked:= True;
  if Locked then FRowGrid.Options:= FRowGrid.Options - [goEditing]
  else FRowGrid.Options:= FRowGrid.Options + [goEditing];
  RefreshRowButtons;
end;

procedure TRefactorDialog.SwapRows(pA, pB: Integer);
begin
  for var C: Integer:= 0 to FRowGrid.ColCount - 1 do
  begin
    var Cell: string:= FRowGrid.Cells[C, pA];
    FRowGrid.Cells[C, pA]:= FRowGrid.Cells[C, pB];
    FRowGrid.Cells[C, pB]:= Cell;
  end;
end;

procedure TRefactorDialog.RemoveRow(pRow: Integer);
begin
  for var R: Integer:= pRow to FRowGrid.RowCount - 2 do FRowGrid.Rows[R].Assign(FRowGrid.Rows[R + 1]);
  FRowGrid.Rows[FRowGrid.RowCount - 1].Clear;
  if FRowGrid.RowCount > FRowGrid.FixedRows + 1 then FRowGrid.RowCount:= FRowGrid.RowCount - 1;
end;

procedure TRefactorDialog.RowButtonClick(Sender: TObject);
begin
  if FBusy or (FRowGrid = nil) then Exit;
  var Action: TRowAction:= TRowAction(TButton(Sender).Tag);
  var Row: Integer:= FRowGrid.Row;
  var InData: Boolean:= Row >= FRowGrid.FixedRows;
  case Action of
    raAdd:
      begin
        var Last: Integer:= FRowGrid.RowCount - 1;
        if not RowIsEmpty(FRowGrid, Last) then
        begin
          FRowGrid.RowCount:= FRowGrid.RowCount + 1;
          Last:= FRowGrid.RowCount - 1;
        end;
        FRowGrid.Row:= Last;
        FRowGrid.Col:= 0;
      end;
    raRemove:
      if InData then RemoveRow(Row);
    raUp:
      if InData and (Row > FRowGrid.FixedRows) then
      begin
        SwapRows(Row, Row - 1);
        FRowGrid.Row:= Row - 1;
      end;
    raDown:
      if InData and (Row < FRowGrid.RowCount - 1) then
      begin
        SwapRows(Row, Row + 1);
        FRowGrid.Row:= Row + 1;
      end;
    raReset:
      SetGridRows(FRowGrid, FRowGridInitial, 0);
  end;
  RefreshRowButtons;
  UpdateApplyEnabled;
end;

procedure TRefactorDialog.UpdateApplyEnabled;
begin
  if FBtnApply = nil then Exit;
  FBtnApply.Enabled:= not FBusy and (FSpec.ApplyBlockedReason = '') and CanApplyPreview(FPreview, FPreviewedValues, FieldValues);
end;

procedure TRefactorDialog.SetBusy(pBusy: Boolean);
begin
  FBusy:= pBusy;
  FBtnPreview.Enabled:= not pBusy and (FSpec.PreviewBlockedReason = '');
  FBtnClose.Enabled:= not pBusy;
  if pBusy then
    for var A: TRowAction:= Low(TRowAction) to High(TRowAction) do
      if FRowButtons[A] <> nil then FRowButtons[A].Enabled:= False;
  if not pBusy then RefreshRowButtons;
  UpdateApplyEnabled;
  Screen.Cursor:= if pBusy then crAppStart else crDefault;
end;

function TRefactorDialog.GetBannerText: string;
begin
  Result:= FBanner.Caption;
end;

procedure TRefactorDialog.CloseQueryHandler(Sender: TObject; var ACanClose: Boolean);
begin
  ACanClose:= not FBusy;
end;

{ Runs through the runner; the answer reaches pDone only while this dialog is alive. }
procedure TRefactorDialog.Run(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone);
var
  Me: TObject;
begin
  Me:= Self;
  SetBusy(True);
  FRunner(pCmdLine, pStallMs,
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      if (GLiveDialogs = nil) or not GLiveDialogs.Contains(Me) then Exit;
      SetBusy(False);
      pDone(pExitCode, pOutput);
    end);
end;

procedure TRefactorDialog.DoShow;
begin
  inherited DoShow;
  if not FSpec.PreviewOnShow then Exit;
  FSpec.PreviewOnShow:= False;  { once: a dialog can be shown again after a change of its window }
  PreviewClick(FBtnPreview);
end;

procedure TRefactorDialog.PreviewClick(Sender: TObject);
begin
  if FBusy then Exit;
  if FSpec.PreviewBlockedReason <> '' then
  begin
    FBanner.Caption:= FSpec.PreviewBlockedReason;
    Exit;
  end;
  var Values: TArray<string>:= FieldValues;
  var Why: string:= ValuesError(FSpec, Values);
  if Why <> '' then
  begin
    FBanner.Caption:= Why;
    Exit;
  end;
  FPreview:= Default(TRefactorPreviewDoc);
  FFileList.Items.Clear;
  FHunkMemo.Lines.Text:= 'Running the preview ...';
  FBanner.Caption:= 'Running the preview ...';
  Run(BuildPreviewCmdLine(FSpec, Values), (if FSpec.PreviewStallMs > 0 then FSpec.PreviewStallMs else REFACTOR_STALL_MS),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      FPreviewedValues:= Values;
      ShowPreview(pExitCode, pOutput);
    end);
end;

procedure TRefactorDialog.ShowPreview(pExitCode: Integer; const pOutput: string);
begin
  FPreview:= ParseRefactorPreview(pOutput);
  FBanner.Caption:= PreviewBanner(FPreview, pExitCode);
  { a good preview that Apply may not run (no active project): say why instead of 'then Apply' }
  if (FSpec.ApplyBlockedReason <> '') and FPreview.Valid and not FPreview.Refused and (Length(FPreview.Files) > 0) then
    FBanner.Caption:= FSpec.ApplyBlockedReason;
  FFileList.Items.BeginUpdate;
  try
    FFileList.Items.Clear;
    for var F: TRefactorPreviewFile in FPreview.Files do FFileList.Items.Add.Caption:= PreviewFileCaption(F);
  finally
    FFileList.Items.EndUpdate;
  end;
  { not a preview: the engine's own words are the only explanation }
  FHunkMemo.Lines.Text:= if FPreview.Valid then '' else pOutput;
  if FFileList.Items.Count > 0 then
  begin
    FFileList.Items[0].Selected:= True;
    FHunkMemo.Lines.Text:= PreviewHunkText(FPreview.Files[0]);
  end;
  UpdateApplyEnabled;
end;

procedure TRefactorDialog.FileSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected and (AItem <> nil) and (AItem.Index <= High(FPreview.Files)) then
    FHunkMemo.Lines.Text:= PreviewHunkText(FPreview.Files[AItem.Index]);
end;

procedure TRefactorDialog.ApplyClick(Sender: TObject);
begin
  if FBusy or not CanApplyPreview(FPreview, FPreviewedValues, FieldValues) then Exit;
  var Files: TArray<string>:= FPreview.Paths;
  if Assigned(FSpec.ApplyRefusal) then
  begin
    var Refusal: string:= FSpec.ApplyRefusal(Files);
    if Refusal <> '' then
    begin
      FBanner.Caption:= Refusal;
      FHunkMemo.Lines.Text:= Refusal; { a long list of names has room there }
      Exit;
    end;
  end;
  if Assigned(FIsModified) then
  begin
    var Unsaved: string:= UnsavedTargetRefusal(FSpec.What, Files, FIsModified);
    if Unsaved <> '' then
    begin
      FBanner.Caption:= Unsaved;
      Exit;
    end;
  end;
  if (FSpec.ApplyQuestion <> '') and (IdeMessageDlg(FSpec.ApplyQuestion, mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes) then
  begin
    FBanner.Caption:= 'Not applied. Nothing was written.';
    Exit;
  end;
  if Assigned(FOnBeforeApply) then FOnBeforeApply(Files);
  var Cmd: string:= FPreview.ApplyCmd;
  { the preview is spent: the files change now, a second Apply needs a new Preview }
  FPreview:= Default(TRefactorPreviewDoc);
  FBanner.Caption:= 'Applying ...';
  FHunkMemo.Lines.Text:= 'Applying ...';
  Run(Cmd, (if FSpec.ApplyStallMs > 0 then FSpec.ApplyStallMs else REFACTOR_APPLY_STALL_MS),
    procedure(pExitCode: Integer; const pOutput: string)
    begin
      FHunkMemo.Lines.Text:= pOutput;
      var Note: string:= '';
      if Assigned(FOnApplied) then Note:= FOnApplied(pExitCode, pOutput, Files);
      FBanner.Caption:= ApplyBanner(pExitCode, pOutput) + (if Note <> '' then ' ' + Note else '');
      UpdateApplyEnabled;
    end);
end;

initialization
  GLiveDialogs:= TList<TObject>.Create;

finalization
  FreeAndNil(GLiveDialogs);

end.
