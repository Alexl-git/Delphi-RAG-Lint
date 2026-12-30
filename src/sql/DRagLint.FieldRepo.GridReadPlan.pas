unit DRagLint.FieldRepo.GridReadPlan;

{ drag-lint 1.60 lane FR-READ -- the repository side of `repo read-grid` (PLAN-160 item 5; contract
  C:\TEMP\claude\lanes\v160\CONTRACTS.md section 4): the change set that brings the columns a grid read found
  (DRagLint.FieldRepo.GridRead) into DL_GRID_COLUMNS, and the unbound entries they show into DL_FIELDS_INFO
  (FIELD_KIND 10, Q160-6 A), the code of the view events into DL_GRID_VIEW_EVENTS (1.69, schema 11), and the applier. Writes go through DRagLint.FieldRepo.GridModel (SaveGridView,
  SaveUnboundEntry). Tests: tests\fieldrepo\GridReadTests.dpr. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.GridRead,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridColumnEvents;

type
  /// <summary>Which repository table a dataset of the form maps to (from the read-dfm resolver).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridRead.GridDatasetTables/3 (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridRead.GridDatasetTables/4 (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadViewEvents (DRagLint.FieldRepo.DfmReadPlan.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.GridReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrDatasetTable = record
    /// <summary>The dataset's component name in the DFM.</summary>
    Dataset: string;
    /// <summary>The repository TABLE_NAME; '' = unresolved.</summary>
    TableName: string;
  end;

  /// <summary>2.14: a DISPLAY_LABEL change `repo read-dfm` planned for a field of the form (an empty caption that gets one).</summary>
  /// <remarks>`repo read-grid` takes those of the fields its views show.</remarks>
  TFrFieldCaptionChange = record
    /// <summary>TABLE_NAME of the field.</summary>
    TableName: string;
    /// <summary>FIELD_NAME of the field.</summary>
    FieldName: string;
    /// <summary>The caption in the repository.</summary>
    OldValue: string;
    /// <summary>The caption the form shows.</summary>
    NewValue: string;
    /// <summary>False = offered only (several captions with equal votes).</summary>
    Checked: Boolean;
  end;

  /// <summary>What one change of a grid-read plan writes; parallel to the change set.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.MakeContainerItem (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.MakeItem (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.Add (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanViewEvents (DRagLint.FieldRepo.GridReadPlan.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridReadItem = record
    /// <summary>Index into Form.Views.</summary>
    ViewIndex: Integer;
    /// <summary>Index into that view's Columns (Containers when IsContainer); -1 for a delete (the row the DFM no longer
    /// has).</summary>
    ColumnIndex: Integer;
    /// <summary>COLUMN_NAME (CONTAINER_NAME when IsContainer) of the row the change writes.</summary>
    ColumnName: string;
    /// <summary>True for the insert of an unbound entry (DL_FIELDS_INFO); False for a DL_GRID_COLUMNS change.</summary>
    IsEntry: Boolean;
    /// <summary>True for a DL_GRID_CONTAINERS change (a band or layout group, schema 7).</summary>
    IsContainer: Boolean;
    /// <summary>1.69: True for a DL_GRID_VIEW_EVENTS change: ViewEvent holds it, ColumnIndex is -1, ColumnName the event.</summary>
    IsViewEvent: Boolean;
    /// <summary>The view event change when IsViewEvent.</summary>
    ViewEvent: TFrViewEventChange;
    /// <summary>1.71: True for a DL_LAYOUT_EVENTS change (a column event): LayoutEvent holds it, ColumnIndex is -1,
    /// ColumnName the column it was read from.</summary>
    IsLayoutEvent: Boolean;
    /// <summary>The column event change when IsLayoutEvent.</summary>
    LayoutEvent: TFrLayoutEventChange;
    /// <summary>2.14: True for the DISPLAY_LABEL of the field a column shows: Caption holds it, ColumnIndex is -1, ColumnName
    /// the field.</summary>
    IsCaption: Boolean;
    /// <summary>The caption change when IsCaption.</summary>
    Caption: TFrFieldCaptionChange;
  end;

  /// <summary>The plan of one grid read.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridRead.ChosenChanges (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.PrintJson (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.PrintText (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.FieldRepo.GridReadPlan.TPlanner.Run (DRagLint.FieldRepo.GridReadPlan.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.GridReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridReadPlan = record
    /// <summary>The form as read, with TableName set on every view and column and the unbound kinds the repository
    /// decides (a dataset without persistent fields).</summary>
    Form: TFrGridReadForm;
    /// <summary>Direction dfm-to-repo. Targets `DL_GRID_COLUMNS FORM|VIEW|COLUMN` (insert: Prop '', NewValue = the
    /// cells; update: Prop = the cell name, one change per cell; delete: a stored column the view no longer has,
    /// unchecked), `DL_FIELDS_INFO TABLE|ENTRY` (insert of an unbound entry the table lacks) and, for a banded or
    /// layout view, `DL_GRID_CONTAINERS FORM|VIEW|CONTAINER` (insert, update per cell, unchecked delete; after the
    /// view's columns). 1.69: `DL_GRID_VIEW_EVENTS FORM|VIEW|EVENT` for each row of Form.ViewEvents (insert, update per
    /// cell) and an unchecked delete for a stored event the view no longer states; below schema 11 a warning instead.</summary>
    ChangeSet: TFrChangeSet;
    /// <summary>Parallel to ChangeSet.Changes.</summary>
    Items: TArray<TFrGridReadItem>;
    /// <summary>The read's warnings plus the plan's (an unbound column whose view has no table).</summary>
    Warnings: TArray<string>;
    /// <summary>16 hex digits naming the DFM bytes, the view filter and the changes; a --select file names it.</summary>
    PlanId: string;
  end;

/// <summary>The table one dataset maps to (1.67 TT-2: public, write-grid asks it too).</summary>
/// <param name="pTables">The pairs of the read-dfm resolver (DRagLint.CLI.RepoGridRead.GridDatasetTables).</param>
/// <param name="pDataset">The dataset's component name (case-insensitive); '' = none.</param>
/// <returns>Its TableName; '' when it is not listed or is unresolved.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.ResolvedTable (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.GridReadPlan.SetGridViewTables (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: VPair.TableName; ''</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GridTableOfDataset(const pTables: TArray<TFrDatasetTable>; const pDataset: string): string;

/// <summary>1.69.1: sets TableName of every view: the table of its dataset, else the one its DescribeKey names.</summary>
/// <param name="pForm">What ReadGridForm found.</param>
/// <param name="pTables">The table of each dataset; a view whose dataset is not listed gets '' or the DescribeKey table.</param>
procedure SetGridViewTables(var pForm: TFrGridReadForm; const pTables: TArray<TFrDatasetTable>);

/// <summary>1.69.1: the DL_GRID_VIEW_EVENTS changes of one view; `repo read-grid` and `repo read-dfm` both plan with it.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pForm">A form after ReadViewEventCode and SetGridViewTables; the events of the view get its TableName.</param>
/// <param name="pView">Index into pForm.Views.</param>
/// <param name="pWarning">Receives why nothing is planned in a repository below schema 11; '' else.</param>
/// <returns>The changes (DiffViewEvents); a delete must be unchecked.</returns>
function PlanGridViewEvents(pConn: TFDConnection; var pForm: TFrGridReadForm; pView: Integer;
  out pWarning: string): TArray<TFrViewEventChange>;

/// <summary>Plans a grid read against the repository.</summary>
/// <param name="pConn">An open repository connection (read-only is enough).</param>
/// <param name="pForm">What ReadGridForm found.</param>
/// <param name="pTables">The table of each dataset; a view whose dataset is not listed has no table.</param>
/// <param name="pColumnEvents">1.71: the DL_LAYOUT_EVENTS changes of the column events that read-dfm planned for the form
/// (DRagLint.CLI.RepoGridRead.GridDatasetTables); those of a view of pForm join the plan after its view events.</param>
/// <returns>The plan. A view whose dataset has no persistent fields in the DFM gets its unbound columns from the
/// repository: a field that is not a data field of the table, or that is an unbound entry of it, is unbound. Every
/// insert and update is checked; a delete is unchecked; nothing is blocked.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 6, or below schema 7 while pForm holds a banded or
/// layout view (run repo migrate --apply).</exception>
/// <remarks>
/// Reads only. The cells compared: TABLE_NAME, FIELD_NAME, COLUMN_INDEX, PROPERTIES_CLASS_NAME, PROPERTIES,
/// VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES; for a banded or layout view also CONTAINER_NAME, ROW_INDEX, COL_INDEX
/// (empty when the column has no container), LAYOUT, and per container CONTAINER_KIND, CONTAINER_INDEX, PARENT_NAME,
/// CAPTION, WIDTH, PROPERTIES. An existing unbound entry is never changed.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.FrViewClassName, DRagLint.FieldRepo.GridReadPlan.HasPlacement, DRagLint.FieldRepo.GridReadPlan.TPlanner.Create, DRagLint.FieldRepo.GridReadPlan.TPlanner.Run, DRagLint.FieldRepo.Schema.RepoSchemaVersion, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: VPlanner.Run(pForm, pTables, pColumnEvents)</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.FrViewClassName"/>
/// <seealso cref="DRagLint.FieldRepo.GridReadPlan.HasPlacement"/>
/// <seealso cref="DRagLint.FieldRepo.GridReadPlan.TPlanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.GridReadPlan.TPlanner.Run"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGridRead(pConn: TFDConnection; const pForm: TFrGridReadForm;
  const pTables: TArray<TFrDatasetTable>; const pColumnEvents: TArray<TFrLayoutEventChange> = nil;
  const pCaptions: TArray<TFrFieldCaptionChange> = nil): TFrGridReadPlan;

/// <summary>The changes a plan applies without a --select file: checked and not blocked.</summary>
/// <param name="pPlan">A plan of PlanGridRead.</param>
/// <returns>The changes in id order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.ChosenChanges (DRagLint.CLI.RepoGridRead.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GridReadDefaultChanges(const pPlan: TFrGridReadPlan): TArray<TFrChange>;

/// <summary>Resolves a --select file against a plan.</summary>
/// <param name="pPlan">A plan of PlanGridRead.</param>
/// <param name="pLines">The file's lines: a `# plan ID` line, then one id per line or `all`.</param>
/// <returns>The selected changes (SelectChanges).</returns>
/// <exception cref="EFrChangeSetError">No `# plan ID` line, a plan id other than pPlan.PlanId, or what SelectChanges
/// refuses.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.ChosenChanges (DRagLint.CLI.RepoGridRead.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.SelectChanges, System.SysUtils.Exception.Create/1, System.SysUtils.QuotedStr, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/2, System.SysUtils.TStringHelper.Substring/1</para>
/// <para>Returns: SelectChanges(pPlan.ChangeSet, pLines)</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.SelectChanges"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.QuotedStr"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectGridRead(const pPlan: TFrGridReadPlan; const pLines: TArray<string>): TArray<TFrChange>;

/// <summary>Writes the chosen changes of a plan in one transaction.</summary>
/// <param name="pConn">An open, writable repository connection with no transaction active.</param>
/// <param name="pPlan">A plan of PlanGridRead made on the same repository state.</param>
/// <param name="pChosen">Changes of pPlan (GridReadDefaultChanges or SelectGridRead).</param>
/// <returns>The number of changes written.</returns>
/// <exception cref="EFrGridModelError">What SaveGridView / SaveUnboundEntry refuse; nothing is written then.</exception>
/// <remarks>
/// Unbound entries are saved first, then every view a chosen change names: its stored columns with the
/// chosen inserts added, the chosen cells copied and the chosen deletes removed, through SaveGridView; the same for
/// its stored containers through SaveGridContainers when a chosen change names one of them. A view event change (1.69)
/// writes its DL_GRID_VIEW_EVENTS row at once, in the same transaction.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridColumnEvents.ApplyLayoutEventChange, DRagLint.FieldRepo.GridModel.SaveGridContainers, DRagLint.FieldRepo.GridModel.SaveGridView, DRagLint.FieldRepo.GridModel.SaveUnboundEntry, DRagLint.FieldRepo.GridReadPlan.EntryOf, DRagLint.FieldRepo.GridReadPlan.HasView, DRagLint.FieldRepo.GridReadPlan.MergedContainers, DRagLint.FieldRepo.GridReadPlan.MergedView, DRagLint.FieldRepo.GridViewEvents.ApplyViewEventChange</para>
/// <para>Returns: 0; Length(pChosen)</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Transaction: starts, commits, rolls back</para>
/// <seealso cref="DRagLint.FieldRepo.GridColumnEvents.ApplyLayoutEventChange"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.SaveGridContainers"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.SaveGridView"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.SaveUnboundEntry"/>
/// <seealso cref="DRagLint.FieldRepo.GridReadPlan.EntryOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyGridRead(pConn: TFDConnection; const pPlan: TFrGridReadPlan; const pChosen: TArray<TFrChange>): Integer;

implementation

uses
  System.SysUtils,
  DRagLint.Sql.WideBind,
  System.Math,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- the DL_GRID_COLUMNS cell names and the schema-6 gate travel together

const
  REPO_TABLE_FIELDS = 'DL_FIELDS_INFO';
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  COL_INDEX = 'COLUMN_INDEX';
  COL_FIELD_KIND = 'FIELD_KIND';
  COL_DISPLAY_LABEL = 'DISPLAY_LABEL';
  COL_DISPLAY_WIDTH = 'DISPLAY_WIDTH';
  KEY_SEP = '|';
  PLAN_ID_LENGTH = 16;
  PLAN_MARK = '# plan ';
  COL_CONTAINER_KIND = 'CONTAINER_KIND';
  COL_CONTAINER_INDEX = 'CONTAINER_INDEX';
  COL_PARENT_NAME = 'PARENT_NAME';
  SQL_TABLE_FIELDS = 'SELECT "FIELD_NAME", COALESCE("FIELD_KIND", 1) FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T ' +
    'COLLATE NOCASE ORDER BY rowid';

type
  TCell = record
    Name: string;
    Value: string;
  end;

  TTableFields = record
    Data: TArray<string>;    // FIELD_KIND other than 10
    Entries: TArray<string>; // FIELD_KIND 10
  end;

function Cell(const pName, pValue: string): TCell;
begin
  Result.Name := pName;
  Result.Value := pValue;
end;

{ ROW_INDEX / COL_INDEX text: empty outside a container (stored NULL). }
function PlacementIndex(const pColumn: TFrGridColumnInfo; pValue: Integer): string;
begin
  Result := if pColumn.ContainerName = '' then '' else IntToStr(pValue);
end;

function CellsOf(const pColumn: TFrGridColumnInfo; pPlacement: Boolean): TArray<TCell>;
begin
  Result := [Cell(COL_TABLE, pColumn.Column.TableName), Cell(COL_FIELD, pColumn.Column.FieldName),
    Cell(COL_INDEX, IntToStr(pColumn.Column.ColumnIndex)), Cell(REPO_COL_PROPERTIES_CLASS_NAME,
    pColumn.Column.PropertiesClassName), Cell(REPO_COL_PROPERTIES, pColumn.Column.Properties),
    Cell(REPO_COL_VIEW_CLASS, FrViewClassName(pColumn.ViewClass)), Cell(REPO_COL_CAPTION, pColumn.Caption),
    Cell(REPO_COL_WIDTH, IntToStr(pColumn.Width)), Cell(REPO_COL_EVENT_NAMES, EncodeColumnEvents(pColumn.Events))];
  if pPlacement then
    Result := Result + [Cell(REPO_COL_CONTAINER_NAME, pColumn.ContainerName), Cell(REPO_COL_ROW_INDEX,
      PlacementIndex(pColumn, pColumn.RowIndex)), Cell(REPO_COL_COL_INDEX, PlacementIndex(pColumn, pColumn.ColIndex)),
      Cell(REPO_COL_LAYOUT, pColumn.Layout)];
end;

function ContainerCells(const pContainer: TFrGridContainer): TArray<TCell>;
begin
  Result := [Cell(COL_CONTAINER_KIND, if pContainer.Kind = fckBand then REPO_CONTAINER_BAND else REPO_CONTAINER_GROUP),
    Cell(COL_CONTAINER_INDEX, IntToStr(pContainer.Index)), Cell(COL_PARENT_NAME, pContainer.ParentName),
    Cell(REPO_COL_CAPTION, pContainer.Caption), Cell(REPO_COL_WIDTH, IntToStr(pContainer.Width)),
    Cell(REPO_COL_PROPERTIES, pContainer.Properties)];
end;

procedure CopyContainerCell(const pFrom: TFrGridContainer; var pTo: TFrGridContainer; const pName: string);
begin
  if pName = COL_CONTAINER_KIND then pTo.Kind := pFrom.Kind
  else if pName = COL_CONTAINER_INDEX then pTo.Index := pFrom.Index
  else if pName = COL_PARENT_NAME then pTo.ParentName := pFrom.ParentName
  else if pName = REPO_COL_CAPTION then pTo.Caption := pFrom.Caption
  else if pName = REPO_COL_WIDTH then pTo.Width := pFrom.Width
  else if pName = REPO_COL_PROPERTIES then pTo.Properties := pFrom.Properties
  else raise EFrGridModelError.Create('unknown DL_GRID_CONTAINERS cell ' + pName);
end;

{ A view whose columns have a placement and whose containers are planned (schema 7). }
function HasPlacement(const pView: TFrGridReadView): Boolean;
begin
  Result := pView.ViewClass in [fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView];
end;

{ `NAME=value; ...` of the cells that are not empty (WIDTH 0 = not stated). }
function CellsText(const pCells: TArray<TCell>): string;
var
  VCell: TCell;
begin
  Result := '';
  for VCell in pCells do
    if (VCell.Value <> '') and not ((VCell.Name = REPO_COL_WIDTH) and (VCell.Value = '0')) then
      Result := Result + (if Result = '' then '' else '; ') + VCell.Name + '=' + VCell.Value;
end;

procedure CopyCell(const pFrom: TFrGridColumnInfo; var pTo: TFrGridColumnInfo; const pName: string);
begin
  if pName = COL_TABLE then pTo.Column.TableName := pFrom.Column.TableName
  else if pName = COL_FIELD then pTo.Column.FieldName := pFrom.Column.FieldName
  else if pName = COL_INDEX then pTo.Column.ColumnIndex := pFrom.Column.ColumnIndex
  else if pName = REPO_COL_PROPERTIES_CLASS_NAME then pTo.Column.PropertiesClassName := pFrom.Column.PropertiesClassName
  else if pName = REPO_COL_PROPERTIES then pTo.Column.Properties := pFrom.Column.Properties
  else if pName = REPO_COL_VIEW_CLASS then pTo.ViewClass := pFrom.ViewClass
  else if pName = REPO_COL_CAPTION then pTo.Caption := pFrom.Caption
  else if pName = REPO_COL_WIDTH then pTo.Width := pFrom.Width
  else if pName = REPO_COL_EVENT_NAMES then pTo.Events := pFrom.Events
  else if pName = REPO_COL_CONTAINER_NAME then pTo.ContainerName := pFrom.ContainerName
  else if pName = REPO_COL_ROW_INDEX then pTo.RowIndex := pFrom.RowIndex
  else if pName = REPO_COL_COL_INDEX then pTo.ColIndex := pFrom.ColIndex
  else if pName = REPO_COL_LAYOUT then pTo.Layout := pFrom.Layout
  else raise EFrGridModelError.Create('unknown DL_GRID_COLUMNS cell ' + pName);
end;

function HasName(const pNames: TArray<string>; const pName: string): Boolean;
var
  VName: string;
begin
  for VName in pNames do
    if SameText(VName, pName) then
      Exit(True);
  Result := False;
end;

function TableFieldsOf(pConn: TFDConnection; const pTable: string): TTableFields;
var
  VQuery: TFDQuery;
  VEntryCode: Integer;
begin
  Result := Default(TTableFields);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    OpenWide(VQuery, SQL_TABLE_FIELDS, [pTable]);
    VEntryCode := FrKindToCode(frkGraphical);
    while not VQuery.Eof do
    begin
      if VQuery.Fields[1].AsInteger = VEntryCode then
        Result.Entries := Result.Entries + [VQuery.Fields[0].AsString]
      else
        Result.Data := Result.Data + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function GridTableOfDataset(const pTables: TArray<TFrDatasetTable>; const pDataset: string): string;
var
  VPair: TFrDatasetTable;
begin
  if pDataset <> '' then
    for VPair in pTables do
      if SameText(VPair.Dataset, pDataset) then
        Exit(VPair.TableName);
  Result := '';
end;

{ The repository's word on bound / unbound; the DFM's word stands when the dataset has persistent fields. }
procedure RefineColumn(const pView: TFrGridReadView; const pFields: TTableFields; var pColumn: TFrGridColumnInfo);
var
  VField: string;
begin
  pColumn.Column.TableName := pView.TableName;
  VField := pColumn.Column.FieldName;
  if pColumn.IsUnbound or (VField = '') then
    Exit;
  if HasName(pFields.Entries, VField) or ((pView.DatasetFields = nil) and (pFields.Data <> nil) and
    not HasName(pFields.Data, VField)) then
    pColumn.UnboundKind := if pColumn.ViewClass = fgvDBGrid then fukText else UnboundKindOfEvents(pColumn.Events);
end;

type
  TPlanner = class
  strict private
    FConn: TFDConnection;
    FPlan: TFrGridReadPlan;
    FEntriesPlanned: TArray<string>;
    FColumnEvents: TArray<TFrLayoutEventChange>;
    procedure Add(pOp: TFrChangeOp; const pTarget, pProp, pOld, pNew: string; const pItem: TFrGridReadItem);
    procedure PlanView(pView: Integer);
    procedure PlanContainers(pView: Integer);
    procedure PlanViewEvents(pView: Integer);
    procedure PlanColumnEvents(pView: Integer);
    procedure PlanCaptions(const pCaptions: TArray<TFrFieldCaptionChange>);
    procedure PlanEntry(pView, pColumn: Integer; const pStored: TArray<TFrUnboundEntry>);
    procedure Seal;
  public
    constructor Create(pConn: TFDConnection);
    function Run(const pForm: TFrGridReadForm; const pTables: TArray<TFrDatasetTable>;
      const pColumnEvents: TArray<TFrLayoutEventChange>; const pCaptions: TArray<TFrFieldCaptionChange>): TFrGridReadPlan;
  end;

constructor TPlanner.Create(pConn: TFDConnection);
begin
  inherited Create;
  FConn := pConn;
end;

procedure TPlanner.Add(pOp: TFrChangeOp; const pTarget, pProp, pOld, pNew: string; const pItem: TFrGridReadItem);
var
  VChange: TFrChange;
begin
  VChange := Default(TFrChange);
  VChange.Id := Length(FPlan.ChangeSet.Changes) + 1;
  VChange.Op := pOp;
  VChange.Target := pTarget;
  VChange.Prop := pProp;
  VChange.OldValue := pOld;
  VChange.NewValue := pNew;
  VChange.Checked := pOp <> fcoDelete;
  FPlan.ChangeSet.Changes := FPlan.ChangeSet.Changes + [VChange];
  FPlan.Items := FPlan.Items + [pItem];
end;

function MakeItem(pView, pColumn: Integer; const pName: string; pEntry: Boolean): TFrGridReadItem;
begin
  Result.ViewIndex := pView;
  Result.ColumnIndex := pColumn;
  Result.ColumnName := pName;
  Result.IsEntry := pEntry;
  Result.IsContainer := False;
  Result.IsViewEvent := False;
  Result.ViewEvent := Default(TFrViewEventChange);
  Result.IsLayoutEvent := False;
  Result.LayoutEvent := Default(TFrLayoutEventChange);
  Result.IsCaption := False;
  Result.Caption := Default(TFrFieldCaptionChange);
end;

function MakeContainerItem(pView, pContainer: Integer; const pName: string): TFrGridReadItem;
begin
  Result := MakeItem(pView, pContainer, pName, False);
  Result.IsContainer := True;
end;

procedure TPlanner.PlanContainers(pView: Integer);
var
  VView: TFrGridReadView;
  VStored: TArray<TFrGridContainer>;
  VI, VJ, VFound: Integer;
  VNew, VOld: TArray<TCell>;
  VPrefix: string;
begin
  VView := FPlan.Form.Views[pView];
  VStored := LoadGridContainers(FConn, FPlan.Form.FormName, VView.ViewName);
  VPrefix := REPO_TABLE_GRID_CONTAINERS + ' ' + FPlan.Form.FormName + KEY_SEP + VView.ViewName + KEY_SEP;
  for VI := 0 to High(VView.Containers) do
  begin
    VNew := ContainerCells(VView.Containers[VI]);
    VFound := -1;
    for VJ := 0 to High(VStored) do
      if SameText(VStored[VJ].Name, VView.Containers[VI].Name) then
        VFound := VJ;
    if VFound < 0 then
    begin
      Add(fcoInsert, VPrefix + VView.Containers[VI].Name, '', '', CellsText(VNew),
        MakeContainerItem(pView, VI, VView.Containers[VI].Name));
      Continue;
    end;
    VOld := ContainerCells(VStored[VFound]);
    for VJ := 0 to Min(High(VNew), High(VOld)) do
      if VNew[VJ].Value <> VOld[VJ].Value then
        Add(fcoUpdate, VPrefix + VView.Containers[VI].Name, VNew[VJ].Name, VOld[VJ].Value, VNew[VJ].Value,
          MakeContainerItem(pView, VI, VView.Containers[VI].Name));
  end;
  for var Item in VStored do
  begin
    VFound := -1;
    for VI := 0 to High(VView.Containers) do
      if SameText(Item.Name, VView.Containers[VI].Name) then
        VFound := VI;
    if VFound < 0 then
      Add(fcoDelete, VPrefix + Item.Name, '', CellsText(ContainerCells(Item)), '',
        MakeContainerItem(pView, -1, Item.Name));
  end;
end;

function PlanGridViewEvents(pConn: TFDConnection; var pForm: TFrGridReadForm; pView: Integer;
  out pWarning: string): TArray<TFrViewEventChange>;
var
  VView: TFrGridReadView;
  VRead: TArray<TFrViewEvent>;
  VAssigned: TArray<string>;
  VEvent: TFrColumnEvent;
  VI: Integer;
begin
  Result := nil;
  pWarning := '';
  VView := pForm.Views[pView];
  VRead := nil;
  for VI := 0 to High(pForm.ViewEvents) do
    if SameText(pForm.ViewEvents[VI].ViewName, VView.ViewName) then
    begin
      pForm.ViewEvents[VI].TableName := VView.TableName;
      VRead := VRead + [pForm.ViewEvents[VI]];
    end;
  if not HasViewEvents(pConn) then
  begin
    if Length(VRead) > 0 then
      pWarning := Format('%s: the code of %d view events is not stored: the repository is schema %d, view events need ' +
        'schema %d (run repo migrate --apply)', [VView.ViewName, Length(VRead), RepoSchemaVersion(pConn),
        REPO_SCHEMA_VERSION_VIEW_EVENTS]);
    Exit;
  end;
  VAssigned := nil;
  for VEvent in VView.Events do
    VAssigned := VAssigned + [VEvent.Event];
  Result := DiffViewEvents(VRead, VAssigned, LoadViewEvents(pConn, pForm.FormName, VView.ViewName));
end;

procedure SetGridViewTables(var pForm: TFrGridReadForm; const pTables: TArray<TFrDatasetTable>);
var
  VI: Integer;
begin
  for VI := 0 to High(pForm.Views) do
  begin
    pForm.Views[VI].TableName := GridTableOfDataset(pTables, pForm.Views[VI].Dataset);
    if pForm.Views[VI].TableName = '' then // 1.64: an FDGP view has no dataset; its DescribeKey names the table
      pForm.Views[VI].TableName := pForm.Views[VI].DescribeTable;
  end;
end;

procedure TPlanner.PlanViewEvents(pView: Integer);
var
  VChange: TFrViewEventChange;
  VItem: TFrGridReadItem;
  VWarning: string;
begin
  for VChange in PlanGridViewEvents(FConn, FPlan.Form, pView, VWarning) do
  begin
    VItem := MakeItem(pView, -1, VChange.Row.Event, False);
    VItem.IsViewEvent := True;
    VItem.ViewEvent := VChange;
    Add(VChange.Op, REPO_TABLE_GRID_VIEW_EVENTS + ' ' + VChange.Key, VChange.Prop, VChange.OldValue, VChange.NewValue, VItem);
  end;
  if VWarning <> '' then
    FPlan.Warnings := FPlan.Warnings + [VWarning];
end;

{ 1.71: the column-event changes read-dfm planned for the columns of this view. }
procedure TPlanner.PlanColumnEvents(pView: Integer);
var
  VChange: TFrLayoutEventChange;
  VItem: TFrGridReadItem;
begin
  for VChange in FColumnEvents do
    if SameText(VChange.Row.ViewName, FPlan.Form.Views[pView].ViewName) then
    begin
      VItem := MakeItem(pView, -1, VChange.Row.ColumnName, False);
      VItem.IsLayoutEvent := True;
      VItem.LayoutEvent := VChange;
      Add(VChange.Op, REPO_TABLE_LAYOUT_EVENTS + ' ' + VChange.Key, if VChange.Op = fcoUpdate then REPO_COL_EVENT_CODE else '',
        VChange.OldValue, VChange.NewValue, VItem);
    end;
end;

{ The first view with a column of the field; -1 = no view shows it. }
function ViewWithField(const pForm: TFrGridReadForm; const pTable, pField: string): Integer;
var
  VI: Integer;
  VColumn: TFrGridColumnInfo;
begin
  Result := -1;
  for VI := 0 to High(pForm.Views) do
    if SameText(pForm.Views[VI].TableName, pTable) then
      for VColumn in pForm.Views[VI].Columns do
        if SameText(VColumn.Column.FieldName, pField) then
          Exit(VI);
end;

{ 2.14: the captions read-dfm planned for the fields the views show. }
procedure TPlanner.PlanCaptions(const pCaptions: TArray<TFrFieldCaptionChange>);
var
  VCaption: TFrFieldCaptionChange;
  VItem: TFrGridReadItem;
  VView: Integer;
begin
  for VCaption in pCaptions do
  begin
    VView := ViewWithField(FPlan.Form, VCaption.TableName, VCaption.FieldName);
    if VView < 0 then
      Continue;
    VItem := MakeItem(VView, -1, VCaption.FieldName, False);
    VItem.IsCaption := True;
    VItem.Caption := VCaption;
    Add(fcoUpdate, REPO_TABLE_FIELDS + ' ' + VCaption.TableName + KEY_SEP + VCaption.FieldName, COL_DISPLAY_LABEL, VCaption.OldValue,
      VCaption.NewValue, VItem);
    FPlan.ChangeSet.Changes[High(FPlan.ChangeSet.Changes)].Checked := VCaption.Checked;
  end;
end;

{ Writes the caption unless somebody else wrote one since the plan was made. }
procedure ApplyCaption(pConn: TFDConnection; const pCaption: TFrFieldCaptionChange);
begin
  ExecWide(pConn, 'UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = :NEWCAPTION WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F '
    + 'AND COALESCE("DISPLAY_LABEL", '''') = :OLDCAPTION', [pCaption.NewValue, pCaption.TableName, pCaption.FieldName, pCaption.OldValue]);
end;

procedure TPlanner.PlanEntry(pView, pColumn: Integer; const pStored: TArray<TFrUnboundEntry>);
var
  VView: TFrGridReadView;
  VCol: TFrGridColumnInfo;
  VEntry: TFrUnboundEntry;
  VKey: string;
begin
  VView := FPlan.Form.Views[pView];
  VCol := VView.Columns[pColumn];
  if VCol.Column.FieldName = '' then
  begin
    FPlan.Warnings := FPlan.Warnings + [Format('%s.%s: an unbound column without a FieldName: no unbound entry',
      [VView.ViewName, VCol.Column.ColumnName])];
    Exit;
  end;
  if VView.TableName = '' then
  begin
    FPlan.Warnings := FPlan.Warnings + [Format('%s.%s: unbound entry %s not stored: the view''s dataset has no ' +
      'repository table', [VView.ViewName, VCol.Column.ColumnName, VCol.Column.FieldName])];
    Exit;
  end;
  for VEntry in pStored do
    if SameText(VEntry.EntryName, VCol.Column.FieldName) then
      Exit;
  VKey := UpperCase(VView.TableName + KEY_SEP + VCol.Column.FieldName);
  if HasName(FEntriesPlanned, VKey) then
    Exit;
  FEntriesPlanned := FEntriesPlanned + [VKey];
  Add(fcoInsert, REPO_TABLE_FIELDS + ' ' + VView.TableName + KEY_SEP + VCol.Column.FieldName, '', '',
    CellsText([Cell(COL_FIELD_KIND, IntToStr(FrKindToCode(frkGraphical))), Cell(REPO_COL_UNBOUND_KIND,
    FrUnboundKindName(VCol.UnboundKind)), Cell(COL_DISPLAY_LABEL, VCol.Caption), Cell(COL_DISPLAY_WIDTH,
    IntToStr(VCol.Width))]), MakeItem(pView, pColumn, VCol.Column.ColumnName, True));
end;

procedure TPlanner.PlanView(pView: Integer);
var
  VView: TFrGridReadView;
  VStored: TArray<TFrGridColumnInfo>;
  VEntries: TArray<TFrUnboundEntry>;
  VI, VJ, VFound: Integer;
  VNew, VOld: TArray<TCell>;
  VTarget: string;
  VPlace: Boolean;
begin
  VView := FPlan.Form.Views[pView];
  VPlace := HasPlacement(VView);
  VStored := LoadGridColumns(FConn, FPlan.Form.FormName, VView.ViewName);
  VEntries := if VView.TableName = '' then nil else LoadUnboundEntries(FConn, VView.TableName);
  var VDataFields: TArray<string> := if VView.TableName = '' then nil else TableFieldsOf(FConn, VView.TableName).Data;
  for VI := 0 to High(VView.Columns) do
  begin
    { 2.15: unbound by the DFM, but a field of the table: the dataset lacks the persistent field. It is no unbound entry, and as
      a bound column it shows nothing: the column is left out, a stored one stays as it is }
    if VView.Columns[VI].IsUnbound and HasName(VDataFields, VView.Columns[VI].Column.FieldName) then
    begin
      FPlan.Warnings := FPlan.Warnings + [Format('%s.%s: column skipped: the dataset has no persistent field %s, which is a ' +
        'field of table %s (add the field to the dataset, then run repo read-grid again)', [VView.ViewName,
        VView.Columns[VI].Column.ColumnName, VView.Columns[VI].Column.FieldName, VView.TableName])];
      Continue;
    end;
    if VView.Columns[VI].IsUnbound then
      PlanEntry(pView, VI, VEntries);
    VTarget := REPO_TABLE_GRID_COLUMNS + ' ' + FPlan.Form.FormName + KEY_SEP + VView.ViewName + KEY_SEP +
      VView.Columns[VI].Column.ColumnName;
    VNew := CellsOf(VView.Columns[VI], VPlace);
    VFound := -1;
    for VJ := 0 to High(VStored) do
      if SameText(VStored[VJ].Column.ColumnName, VView.Columns[VI].Column.ColumnName) then
        VFound := VJ;
    if VFound < 0 then
    begin
      Add(fcoInsert, VTarget, '', '', CellsText(VNew), MakeItem(pView, VI, VView.Columns[VI].Column.ColumnName, False));
      Continue;
    end;
    VOld := CellsOf(VStored[VFound], VPlace);
    for VJ := 0 to Min(High(VNew), High(VOld)) do
      if VNew[VJ].Value <> VOld[VJ].Value then
        Add(fcoUpdate, VTarget, VNew[VJ].Name, VOld[VJ].Value, VNew[VJ].Value,
          MakeItem(pView, VI, VView.Columns[VI].Column.ColumnName, False));
  end;
  for var Item in VStored do
  begin
    VFound := -1;
    for VI := 0 to High(VView.Columns) do
      if SameText(Item.Column.ColumnName, VView.Columns[VI].Column.ColumnName) then
        VFound := VI;
    if VFound < 0 then
      Add(fcoDelete, REPO_TABLE_GRID_COLUMNS + ' ' + FPlan.Form.FormName + KEY_SEP + VView.ViewName + KEY_SEP +
        Item.Column.ColumnName, '', CellsText(CellsOf(Item, VPlace)), '',
        MakeItem(pView, -1, Item.Column.ColumnName, False));
  end;
  if VPlace then
    PlanContainers(pView);
  PlanViewEvents(pView);
  PlanColumnEvents(pView);
end;

procedure TPlanner.Seal;
var
  VText: string;
begin
  VText := FPlan.Form.DfmHash + #10 + FPlan.Form.ViewFilter + #10 + RenderChangeSetJson(FPlan.ChangeSet);
  FPlan.PlanId := THashSHA2.GetHashString(VText).Substring(0, PLAN_ID_LENGTH);
end;

function TPlanner.Run(const pForm: TFrGridReadForm; const pTables: TArray<TFrDatasetTable>;
  const pColumnEvents: TArray<TFrLayoutEventChange>; const pCaptions: TArray<TFrFieldCaptionChange>): TFrGridReadPlan;
var
  VI, VJ: Integer;
  VFields: TTableFields;
begin
  FPlan := Default(TFrGridReadPlan);
  FPlan.Form := pForm;
  FPlan.ChangeSet.Direction := fdDfmToRepo;
  FPlan.Warnings := pForm.Warnings;
  FColumnEvents := pColumnEvents;
  SetGridViewTables(FPlan.Form, pTables);
  for VI := 0 to High(FPlan.Form.Views) do
  begin
    VFields := if FPlan.Form.Views[VI].TableName = '' then Default(TTableFields)
      else TableFieldsOf(FConn, FPlan.Form.Views[VI].TableName);
    for VJ := 0 to High(FPlan.Form.Views[VI].Columns) do
      RefineColumn(FPlan.Form.Views[VI], VFields, FPlan.Form.Views[VI].Columns[VJ]);
  end;
  for VI := 0 to High(FPlan.Form.Views) do
    PlanView(VI);
  PlanCaptions(pCaptions);
  Seal;
  Result := FPlan;
end;

function PlanGridRead(pConn: TFDConnection; const pForm: TFrGridReadForm;
  const pTables: TArray<TFrDatasetTable>; const pColumnEvents: TArray<TFrLayoutEventChange>;
  const pCaptions: TArray<TFrFieldCaptionChange>): TFrGridReadPlan;
var
  VPlanner: TPlanner;
  VVersion: Integer;
  VView: TFrGridReadView;
begin
  VVersion := RepoSchemaVersion(pConn);
  if VVersion < REPO_SCHEMA_VERSION_GRID then
    raise EFrGridModelError.CreateFmt('the repository is schema %d: repo read-grid needs schema %d; run repo migrate --apply',
      [VVersion, REPO_SCHEMA_VERSION_GRID]);
  for VView in pForm.Views do
    if HasPlacement(VView) and (VVersion < REPO_SCHEMA_VERSION_SLICE2) then
      raise EFrGridModelError.CreateFmt('the repository is schema %d: %s is a %s, which repo read-grid stores in schema %d; ' +
        'run repo migrate --apply', [VVersion, VView.ViewName, FrViewClassName(VView.ViewClass), REPO_SCHEMA_VERSION_SLICE2]);
  VPlanner := TPlanner.Create(pConn);
  try
    Result := VPlanner.Run(pForm, pTables, pColumnEvents, pCaptions);
  finally
    VPlanner.Free;
  end;
end;

function GridReadDefaultChanges(const pPlan: TFrGridReadPlan): TArray<TFrChange>;
var
  VChange: TFrChange;
begin
  Result := nil;
  for VChange in pPlan.ChangeSet.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange];
end;

function SelectGridRead(const pPlan: TFrGridReadPlan; const pLines: TArray<string>): TArray<TFrChange>;
var
  VLine, VId: string;
  VSeen: Boolean;
begin
  VSeen := False;
  for VLine in pLines do
    if Trim(VLine).StartsWith(PLAN_MARK, True) then
    begin
      VSeen := True;
      VId := Trim(Trim(VLine).Substring(Length(PLAN_MARK)));
      if not SameText(VId, pPlan.PlanId) then
        raise EFrChangeSetError.Create('the selection is of plan ' + VId + ', this is plan ' + pPlan.PlanId +
          ': make the selection from a new dry run. Nothing written');
    end;
  if not VSeen then
    raise EFrChangeSetError.Create('the --select file has no line ' + QuotedStr(PLAN_MARK + '<id>') +
      ': copy it from the dry run the ids are from. Nothing written');
  Result := SelectChanges(pPlan.ChangeSet, pLines);
end;

function EntryOf(const pView: TFrGridReadView; const pColumn: TFrGridColumnInfo): TFrUnboundEntry;
begin
  Result := Default(TFrUnboundEntry);
  Result.TableName := pView.TableName;
  Result.EntryName := pColumn.Column.FieldName;
  Result.Kind := pColumn.UnboundKind;
  Result.Caption := pColumn.Caption;
  Result.Width := pColumn.Width;
end;

{ The stored columns of one view with the chosen changes of that view applied. }
function MergedView(pConn: TFDConnection; const pPlan: TFrGridReadPlan; pView: Integer;
  const pChosen: TArray<TFrChange>): TArray<TFrGridColumnInfo>;
var
  VView: TFrGridReadView;
  VChange: TFrChange;
  VItem: TFrGridReadItem;
  VList: TList<TFrGridColumnInfo>;
  VI, VAt: Integer;
  VCol: TFrGridColumnInfo;
begin
  VView := pPlan.Form.Views[pView];
  VList := TList<TFrGridColumnInfo>.Create;
  try
    VList.AddRange(LoadGridColumns(pConn, pPlan.Form.FormName, VView.ViewName));
    for VChange in pChosen do
    begin
      VItem := pPlan.Items[VChange.Id - 1];
      if VItem.IsEntry or VItem.IsContainer or VItem.IsViewEvent or VItem.IsLayoutEvent or (VItem.ViewIndex <> pView) then
        Continue;
      VAt := -1;
      for VI := 0 to VList.Count - 1 do
        if SameText(VList[VI].Column.ColumnName, VItem.ColumnName) then
          VAt := VI;
      case VChange.Op of
        fcoInsert:
          if VAt < 0 then
            VList.Add(VView.Columns[VItem.ColumnIndex]);
        fcoUpdate:
          if VAt >= 0 then
          begin
            VCol := VList[VAt];
            CopyCell(VView.Columns[VItem.ColumnIndex], VCol, VChange.Prop);
            VList[VAt] := VCol;
          end;
        fcoDelete:
          if VAt >= 0 then
            VList.Delete(VAt);
      end;
    end;
    VList.Sort(TComparer<TFrGridColumnInfo>.Construct(
      function(const pLeft, pRight: TFrGridColumnInfo): Integer
      begin
        Result := pLeft.Column.ColumnIndex - pRight.Column.ColumnIndex;
      end));
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

{ The stored containers of one view with the chosen container changes of that view applied. }
function MergedContainers(pConn: TFDConnection; const pPlan: TFrGridReadPlan; pView: Integer;
  const pChosen: TArray<TFrChange>): TArray<TFrGridContainer>;
var
  VView: TFrGridReadView;
  VChange: TFrChange;
  VItem: TFrGridReadItem;
  VList: TList<TFrGridContainer>;
  VI, VAt: Integer;
  VCont: TFrGridContainer;
begin
  VView := pPlan.Form.Views[pView];
  VList := TList<TFrGridContainer>.Create;
  try
    VList.AddRange(LoadGridContainers(pConn, pPlan.Form.FormName, VView.ViewName));
    for VChange in pChosen do
    begin
      VItem := pPlan.Items[VChange.Id - 1];
      if (not VItem.IsContainer) or (VItem.ViewIndex <> pView) then
        Continue;
      VAt := -1;
      for VI := 0 to VList.Count - 1 do
        if SameText(VList[VI].Name, VItem.ColumnName) then
          VAt := VI;
      case VChange.Op of
        fcoInsert:
          if VAt < 0 then
            VList.Add(VView.Containers[VItem.ColumnIndex]);
        fcoUpdate:
          if VAt >= 0 then
          begin
            VCont := VList[VAt];
            CopyContainerCell(VView.Containers[VItem.ColumnIndex], VCont, VChange.Prop);
            VList[VAt] := VCont;
          end;
        fcoDelete:
          if VAt >= 0 then
            VList.Delete(VAt);
      end;
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function HasView(const pViews: TArray<Integer>; pView: Integer): Boolean;
var
  VView: Integer;
begin
  for VView in pViews do
    if VView = pView then
      Exit(True);
  Result := False;
end;

function ApplyGridRead(pConn: TFDConnection; const pPlan: TFrGridReadPlan; const pChosen: TArray<TFrChange>): Integer;
var
  VChange: TFrChange;
  VItem: TFrGridReadItem;
  VViews, VContViews: TArray<Integer>;
  VView: Integer;
begin
  Result := 0;
  VContViews := nil;
  if Length(pChosen) = 0 then
    Exit;
  VViews := nil;
  pConn.StartTransaction;
  try
    for VChange in pChosen do
    begin
      VItem := pPlan.Items[VChange.Id - 1];
      if VItem.IsViewEvent then
        ApplyViewEventChange(pConn, VItem.ViewEvent)
      else if VItem.IsLayoutEvent then
        ApplyLayoutEventChange(pConn, VItem.LayoutEvent)
      else if VItem.IsCaption then
        ApplyCaption(pConn, VItem.Caption)
      else if VItem.IsEntry then
        SaveUnboundEntry(pConn, EntryOf(pPlan.Form.Views[VItem.ViewIndex],
          pPlan.Form.Views[VItem.ViewIndex].Columns[VItem.ColumnIndex]))
      else if VItem.IsContainer then
      begin
        if not HasView(VContViews, VItem.ViewIndex) then
          VContViews := VContViews + [VItem.ViewIndex];
      end
      else if not HasView(VViews, VItem.ViewIndex) then
        VViews := VViews + [VItem.ViewIndex];
    end;
    for VView in VContViews do
      SaveGridContainers(pConn, pPlan.Form.FormName, pPlan.Form.Views[VView].ViewName,
        MergedContainers(pConn, pPlan, VView, pChosen));
    for VView in VViews do
      SaveGridView(pConn, pPlan.Form.FormName, pPlan.Form.Views[VView].ViewName, MergedView(pConn, pPlan, VView, pChosen));
    pConn.Commit;
  except
    pConn.Rollback;
    raise;
  end;
  Result := Length(pChosen);
end;

end.
