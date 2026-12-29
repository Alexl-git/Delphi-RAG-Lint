unit DRagLint.FieldRepo.GridRead;

{ drag-lint 1.60 lane FR-READ -- the DFM side of `repo read-grid` (PLAN-160 item 5; owner defaults Q160-3 A and
  Q160-6 A): the columns of the TcxGridDBTableView and TDBGrid views of one text DFM, as rows of the repository grid
  model (DRagLint.FieldRepo.GridModel): Caption, FieldName, Width, editor class and its Properties.* lines, the event
  NAMES of each column, and which columns are unbound (no field, or a field the dataset does not have).
  Only the DFM is read here; the repository side (tables, change set, apply) is DRagLint.FieldRepo.GridReadPlan.
  Banded / layout / card views and event code bodies are 1.61 (Q160-3 A).
  Tests: tests\fieldrepo\GridReadTests.dpr (runner tests\autotest\run_v160_FRREAD_gridread.ps1). }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridViewEvents;

type
  /// <summary>Raised when the form cannot be read for a grid read: the view named by --from is missing, is not a
  /// TcxGridDBTableView or TDBGrid, or belongs to a frame instance.</summary>
  /// <remarks>
  /// A DFM the parser cannot read raises EDfmWriteError (DRagLint.FieldRepo.DfmWrite) instead.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.GridRead.CheckNamedView (DRagLint.FieldRepo.GridRead.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.GridRead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrGridReadError = class(Exception);

  /// <summary>One grid view (or TDBGrid) of a form with the columns read from it.</summary>
  /// <remarks>
  /// A value type. Columns[i].Column.FormName / ViewName are the form and view names; ColumnIndex is the
  /// 0-based DFM order; Column.TableName is TableName.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridRead.PrintText (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.ViewsJson (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridWrite.ResolvedTable (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadViewEvents (DRagLint.FieldRepo.DfmReadPlan.pas) ?, DRagLint.FieldRepo.GridRead.ViewOfObject (DRagLint.FieldRepo.GridRead.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridReadPlan, DRagLint.FieldRepo.GridViewEventRead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridReadView = record
    /// <summary>Component name of the view (TDBGrid: the grid).</summary>
    ViewName: string;
    /// <summary>The view class.</summary>
    ViewClass: TFrGridViewClass;
    /// <summary>The DataSource the view names (`DataController.DataSource` / `DataSource`); '' = none.</summary>
    DataSource: string;
    /// <summary>The DataSet of that data source when it is a component of this DFM; '' otherwise.</summary>
    Dataset: string;
    /// <summary>The repository table the dataset maps to; '' = unknown (set by the plan, not by the DFM read).</summary>
    TableName: string;
    /// <summary>1.64: the TABLE= part of a TFDGPGridTableView's DescribeKey (upper case); '' for any other view. The plan
    /// takes it as TableName when no dataset table is known.</summary>
    DescribeTable: string;
    /// <summary>The FieldName of every persistent field of the dataset in DFM order; nil = the dataset has none in
    /// this DFM (then the repository decides which columns are unbound).</summary>
    DatasetFields: TArray<string>;
    /// <summary>The columns in DFM order (banded: TcxGridDBBandedColumn; layout: TcxGridDBLayoutViewItem).</summary>
    Columns: TArray<TFrGridColumnInfo>;
    /// <summary>The bands (banded view, in Bands order) or the TdxLayoutGroup objects (layout view, DFM order) of the
    /// view; nil for a table view and a TDBGrid.</summary>
    Containers: TArray<TFrGridContainer>;
    /// <summary>1.69: the events of the view object itself (OnCustomDrawCell for every column, OnMouseDown, ...), in DFM
    /// order; nil for a TDBGrid.</summary>
    Events: TArray<TFrColumnEvent>;
  end;

  /// <summary>What a grid read found in one DFM.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas) ?, DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.ViewsJson (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadViewEvents (DRagLint.FieldRepo.DfmReadPlan.pas) ?, DRagLint.FieldRepo.GridRead.ReadGridForm (DRagLint.FieldRepo.GridRead.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridReadPlan, DRagLint.FieldRepo.GridViewEventRead</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridReadForm = record
    /// <summary>Absolute path of the DFM.</summary>
    DfmFile: string;
    /// <summary>The DFM root object name (FORM_NAME).</summary>
    FormName: string;
    /// <summary>1.69: the class of the root object and the name of every component of the DFM, the root left out.</summary>
    FormClass: string;
    Components: TArray<string>;
    /// <summary>SHA-2 of the DFM bytes; part of the plan id.</summary>
    DfmHash: string;
    /// <summary>The view the read was asked for ('' = every view).</summary>
    ViewFilter: string;
    /// <summary>The views in DFM order.</summary>
    Views: TArray<TFrGridReadView>;
    /// <summary>What the read left out and why (one line each).</summary>
    Warnings: TArray<string>;
    /// <summary>1.69: the code of the view events, one row each; nil after ReadGridForm -- ReadViewEventCode
    /// (DRagLint.FieldRepo.GridViewEventRead) fills it from the form unit, PlanGridRead sets TableName.</summary>
    ViewEvents: TArray<TFrViewEvent>;
  end;

/// <summary>Reads the columns of the TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView and TDBGrid
/// views of a text DFM, with the bands / layout groups of the banded and layout views. 1.64: an FDGridProvider
/// `TFDGPGridTableView` is read as a table view (ViewClass fgvCxGridDBTableView, its TFDGPGridColumn children,
/// DescribeTable = the TABLE= part of its DescribeKey; it has no design-time dataset).</summary>
/// <param name="pDfmBytes">The bytes of the text DFM.</param>
/// <param name="pDfmFile">Its path (absolute, for messages and TFrGridReadForm.DfmFile).</param>
/// <param name="pViewName">'' = every view of the four classes of the form ("Read from All Grids on This Form");
/// else that one view or grid ("Read from Grid or Layout"), compared case-insensitively.</param>
/// <returns>The views in DFM order. Per column: COLUMN_NAME (TDBGrid: `Columns[i]`), FIELD_NAME
/// (DataBinding.FieldName / FieldName), Caption (Caption / Title.Caption), Width, PropertiesClassName and the
/// Properties.* lines (TDfmDocument.TryEditor form; TDBGrid: none), the events (props whose last segment is `On` +
/// a capital, Properties.OnX included, with an identifier value) in DFM order. A column is unbound when it has no
/// field, or when the dataset has persistent fields in this DFM and none of them has the column's field; its
/// FIELD_NAME is then the entry name (the field it names, else the column name without the view name in front) and
/// its kind is graphic when it has OnCustomDrawCell, else text. With pViewName = '' views of a frame instance
/// (`inline`) and of other view classes are skipped (a warning says so).
/// Banded view (1.61): the columns are its TcxGridDBBandedColumn children; ContainerName = Band + Position.BandIndex,
/// RowIndex / ColIndex = Position.RowIndex / ColIndex, Layout = its other Position.* lines (a column with no
/// Position.BandIndex: no container, every Position.* line in Layout); Containers = one fckBand per Bands item, Name
/// Band + its index, ParentName = Band + the item's Position.BandIndex, Caption, Width, the other item lines in
/// Properties. Layout view (1.61): the columns are its TcxGridDBLayoutViewItem children; ContainerName = the Parent of
/// the TcxGridLayoutItem its LayoutItem names, Layout = `LayoutItem = NAME` and that layout item's other lines;
/// Containers = one fckGroup per TdxLayoutGroup or TdxLayoutAutoCreatedGroup child (REVFIX-161), Name = the component, Index, ParentName = Parent, Caption =
/// CaptionOptions.Text, Width = SizeOptions.Width, the other lines in Properties (an auto-created group's Properties
/// end with `AutoCreated = True` -- the IDE streams it without one, the class is its only marker; write-grid keys on
/// the line, DevExpress reads it and ignores it). Every `Name = value` line is written
/// as the DFM states it (TryEditor form: a value over several lines keeps its lines, without the property's
/// indent).</returns>
/// <exception cref="EFrGridReadError">pViewName is not in the DFM, is not a view of the four classes, or is in a frame
/// instance.</exception>
/// <exception cref="EDfmWriteError">The DFM is not a text DFM the parser reads.</exception>
/// <remarks>
/// Pure: reads no file and no repository. Thread-safe (no shared state).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridWrite.ResolvedTable (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadViewEvents (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject, DRagLint.FieldRepo.GridRead.CheckNamedView, DRagLint.FieldRepo.GridRead.InFrameInstance, DRagLint.FieldRepo.GridRead.IsOtherViewClass, DRagLint.FieldRepo.GridRead.IsSliceClass, DRagLint.FieldRepo.GridRead.ViewOfObject</para>
/// <para>Returns: Default(TFrGridReadForm)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject"/>
/// <seealso cref="DRagLint.FieldRepo.GridRead.CheckNamedView"/>
/// <seealso cref="DRagLint.FieldRepo.GridRead.InFrameInstance"/>
/// <seealso cref="DRagLint.FieldRepo.GridRead.IsOtherViewClass"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadGridForm(const pDfmBytes: TBytes; const pDfmFile, pViewName: string): TFrGridReadForm;

/// <summary>The unbound kind a column's events imply (Q160-6 A).</summary>
/// <param name="pEvents">The column's events.</param>
/// <returns>fukGraphic when an event is OnCustomDrawCell, else fukText.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridRead.ClassifyColumn (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridReadPlan.RefineColumn (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: fukGraphic; fukText</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnboundKindOfEvents(const pEvents: TArray<TFrColumnEvent>): TFrUnboundKind;

implementation

uses
  DRagLint.Core.Encoding,
  System.StrUtils,
  System.Hash,
  DRagLint.FieldRepo.DfmWrite;

const
  CLASS_BANDED_COLUMN = 'TcxGridDBBandedColumn';
  CLASS_LAYOUT_ITEM = 'TcxGridDBLayoutViewItem';
  CLASS_LAYOUT_GROUP = 'TdxLayoutGroup';
  { REVFIX-161: the IDE streams auto-created groups too; an item or group under one names it as Parent. }
  CLASS_LAYOUT_AUTO_GROUP = 'TdxLayoutAutoCreatedGroup';
  { REV-FR 1.63: the marker line write-grid writes a group back as TdxLayoutAutoCreatedGroup by (TdxCustomLayoutGroup
    reads the legacy AutoCreated property and ignores it, so the line also loads). }
  PROP_AUTO_CREATED = 'AutoCreated';
  LINE_AUTO_CREATED = PROP_AUTO_CREATED + ' = True';
  KIND_INLINE = 'inline';
  PROP_CX_FIELD = 'DataBinding.FieldName';
  PROP_CX_CAPTION = 'Caption';
  PROP_WIDTH = 'Width';
  PROP_CX_SOURCE = 'DataController.DataSource';
  PROP_DB_SOURCE = 'DataSource';
  PROP_DATASET = 'DataSet';
  PROP_FIELD_NAME = 'FieldName';
  PROP_DB_COLUMNS = 'Columns';
  PROP_DB_TITLE = 'Title.Caption';
  EVENT_PREFIX = 'On';
  EVENT_DRAW_CELL = 'OnCustomDrawCell';
  WORD_ITEM = 'item';
  WORD_END = 'end';
  LIST_CLOSE = '>';
  CONTINUATION = '+';
  PROP_BANDS = 'Bands';
  PROP_BAND_INDEX = 'Position.BandIndex';
  PROP_COL_INDEX = 'Position.ColIndex';
  PROP_ROW_INDEX = 'Position.RowIndex';
  PREFIX_POSITION = 'Position.';
  PROP_LAYOUT_ITEM = 'LayoutItem';
  PROP_PARENT = 'Parent';
  PROP_INDEX = 'Index';
  PROP_GROUP_CAPTION = 'CaptionOptions.Text';
  PROP_GROUP_WIDTH = 'SizeOptions.Width';
  LINE_EQ = ' = ';
  BYTE_LF = 10;
  { a continuation line of an item value, below its property (the TryEditor form) }
  ITEM_VALUE_INDENT = '  ';
  SLICE_CLASSES = 'TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView, TFDGPGridTableView and TDBGrid';
  { 1.64 FR-TAILS: an FDGridProvider view is read as a table view; its DescribeKey names the table (TABLE=X|...) }
  CLASS_FDGP_VIEW = 'TFDGPGridTableView';
  PROP_DESCRIBE_KEY = 'DescribeKey';
  DESCRIBE_SEPARATOR = '|';
  DESCRIBE_TABLE = 'TABLE=';

{ The entry name of an unbound column without a field: its name without the view name in front, when something is
  left. }
function UnboundEntryName(const pViewName, pColumnName: string): string;
begin
  Result := pColumnName;
  if (Length(pColumnName) > Length(pViewName)) and StartsText(pViewName, pColumnName) then
    Result := pColumnName.Substring(Length(pViewName));
end;

function UnboundKindOfEvents(const pEvents: TArray<TFrColumnEvent>): TFrUnboundKind;
var
  VEvent: TFrColumnEvent;
begin
  for VEvent in pEvents do
    if SameText(VEvent.Event, EVENT_DRAW_CELL) then
      Exit(fukGraphic);
  Result := fukText;
end;

{ An event property: the last segment is On + a capital, the value an identifier. }
function IsEventProp(const pName, pValue: string): Boolean;
var
  VLast: string;
begin
  VLast := pName.Substring(pName.LastIndexOf('.') + 1);
  Result := (Length(VLast) > Length(EVENT_PREFIX)) and VLast.StartsWith(EVENT_PREFIX)
    and CharInSet(VLast[Length(EVENT_PREFIX) + 1], ['A'..'Z']) and IsValidIdent(pValue)
    and not MatchText(pValue, ['True', 'False', 'nil']);
end;

function InFrameInstance(pDoc: TDfmDocument; pObject: Integer): Boolean;
var
  VParent: Integer;
begin
  VParent := pDoc.Objects[pObject].Parent;
  while VParent > 0 do
  begin
    if SameText(pDoc.Objects[VParent].Kind, KIND_INLINE) then
      Exit(True);
    VParent := pDoc.Objects[VParent].Parent;
  end;
  Result := False;
end;

function PropText(pDoc: TDfmDocument; pObject: Integer; const pName: string): string;
begin
  if not pDoc.TryProp(pObject, pName, Result) then
    Result := '';
  Result := Trim(Result);
end;

function PropInt(pDoc: TDfmDocument; pObject: Integer; const pName: string): Integer;
begin
  Result := StrToIntDef(PropText(pDoc, pObject, pName), 0);
end;

{ The dataset of a data source of this DFM, and the FieldName of its persistent fields. }
procedure ReadDataset(pDoc: TDfmDocument; var pView: TFrGridReadView);
var
  VSource, VSet, VI: Integer;
  VField: string;
begin
  pView.Dataset := '';
  pView.DatasetFields := nil;
  VSource := if pView.DataSource = '' then -1 else pDoc.FindObject(pView.DataSource, '');
  if VSource < 0 then
    Exit;
  pView.Dataset := PropText(pDoc, VSource, PROP_DATASET);
  VSet := if pView.Dataset = '' then -1 else pDoc.FindObject(pView.Dataset, '');
  if VSet < 0 then
  begin
    pView.Dataset := '';
    Exit;
  end;
  for VI := VSet + 1 to High(pDoc.Objects) do
    if (pDoc.Objects[VI].Parent = VSet) and pDoc.TryProp(VI, PROP_FIELD_NAME, VField) and (VField <> '') then
      pView.DatasetFields := pView.DatasetFields + [VField];
end;

function HasField(const pFields: TArray<string>; const pName: string): Boolean;
var
  VName: string;
begin
  for VName in pFields do
    if SameText(VName, pName) then
      Exit(True);
  Result := False;
end;

{ Unbound by the DFM alone: no field, or a field the dataset's persistent fields lack. }
procedure ClassifyColumn(const pView: TFrGridReadView; var pColumn: TFrGridColumnInfo);
var
  VUnbound: Boolean;
begin
  VUnbound := (pColumn.Column.FieldName = '') or
    ((pView.DatasetFields <> nil) and not HasField(pView.DatasetFields, pColumn.Column.FieldName));
  if not VUnbound then
    Exit;
  pColumn.UnboundKind := if pColumn.ViewClass = fgvDBGrid then fukText else UnboundKindOfEvents(pColumn.Events);
  if pColumn.Column.FieldName = '' then
    pColumn.Column.FieldName := if pColumn.ViewClass = fgvDBGrid then ''
      else UnboundEntryName(pView.ViewName, pColumn.Column.ColumnName);
end;

function NewColumn(const pFormName: string; const pView: TFrGridReadView): TFrGridColumnInfo;
begin
  Result := Default(TFrGridColumnInfo);
  Result.Column.FormName := pFormName;
  Result.Column.ViewName := pView.ViewName;
  Result.Column.ColumnIndex := Length(pView.Columns);
  Result.ViewClass := pView.ViewClass;
end;

{ `Name = value` of a stated property as the file writes it; the lines of a value over several lines lose the
  indentation of the property (the TryEditor form). }
function PropLine(const pBytes: TBytes; const pProp: TDfmwProp): string;
var
  VLineStart, VI: Integer;
  VIndent: string;
  VLines: TArray<string>;
begin
  VLineStart := pProp.Start;
  while (VLineStart > 0) and (pBytes[VLineStart - 1] <> BYTE_LF) do
    Dec(VLineStart);
  VIndent := TSourcePage.ByteText(pBytes, VLineStart, pProp.Start - VLineStart);
  VLines := TSourcePage.ByteText(pBytes, pProp.Start, pProp.ValueEnd - pProp.Start).Replace(#13, '').Split([#10]);
  for VI := 0 to High(VLines) do
  begin
    if (VI > 0) and VLines[VI].StartsWith(VIndent) then
      VLines[VI] := VLines[VI].Substring(Length(VIndent));
    VLines[VI] := TrimRight(VLines[VI]);
  end;
  Result := string.Join(sLineBreak, VLines);
end;

procedure AddLine(var pText: string; const pLine: string);
begin
  pText := if pText = '' then pLine else pText + sLineBreak + pLine;
end;

{ The PropLine of every stated property of an object but the names in pSkip, in DFM order. }
function LinesExcept(pDoc: TDfmDocument; const pBytes: TBytes; pObject: Integer; const pSkip: array of string): string;
var
  VProp: TDfmwProp;
begin
  Result := '';
  for VProp in pDoc.Objects[pObject].Props do
    if not MatchText(VProp.Name, pSkip) then
      AddLine(Result, PropLine(pBytes, VProp));
end;

{ Banded column: the band (Position.BandIndex), row and column; the other Position.* lines go to Layout. A column
  with no band keeps every Position.* line in Layout. }
procedure ReadBandedPlacement(pDoc: TDfmDocument; const pBytes: TBytes; pObject: Integer; var pColumn: TFrGridColumnInfo);
var
  VProp: TDfmwProp;
  VBand: Integer;
begin
  VBand := StrToIntDef(PropText(pDoc, pObject, PROP_BAND_INDEX), -1);
  if VBand >= 0 then
  begin
    pColumn.ContainerName := FrBandContainerName(VBand);
    pColumn.RowIndex := PropInt(pDoc, pObject, PROP_ROW_INDEX);
    pColumn.ColIndex := PropInt(pDoc, pObject, PROP_COL_INDEX);
  end;
  for VProp in pDoc.Objects[pObject].Props do
    if StartsText(PREFIX_POSITION, VProp.Name) and
      ((VBand < 0) or not MatchText(VProp.Name, [PROP_BAND_INDEX, PROP_ROW_INDEX, PROP_COL_INDEX])) then
      AddLine(pColumn.Layout, PropLine(pBytes, VProp));
end;

{ Layout view item: `LayoutItem = NAME`, then the lines of that TcxGridLayoutItem but its Parent, which is the
  container. }
procedure ReadLayoutPlacement(pDoc: TDfmDocument; const pBytes: TBytes; pObject: Integer; var pColumn: TFrGridColumnInfo);
var
  VName: string;
  VItem: Integer;
begin
  VName := PropText(pDoc, pObject, PROP_LAYOUT_ITEM);
  if VName = '' then
    Exit;
  pColumn.Layout := PROP_LAYOUT_ITEM + LINE_EQ + VName;
  VItem := pDoc.FindObject(VName, pDoc.Objects[pDoc.Objects[pObject].Parent].Name);
  if VItem < 0 then
    Exit;
  pColumn.ContainerName := PropText(pDoc, VItem, PROP_PARENT);
  AddLine(pColumn.Layout, LinesExcept(pDoc, pBytes, VItem, [PROP_PARENT]));
end;

{ The columns of a cxGrid view: every child of a table view; only the column class of a banded / layout view. }
procedure ReadCxColumns(pDoc: TDfmDocument; const pBytes: TBytes; pViewObject: Integer; const pFormName: string;
  var pView: TFrGridReadView);
var
  VI: Integer;
  VColumn: TFrGridColumnInfo;
  VProp: TDfmwProp;
  VEvent: TFrColumnEvent;
  VClass, VProps, VColumnClass: string;
begin
  VColumnClass := if pView.ViewClass = fgvCxGridDBBandedTableView then CLASS_BANDED_COLUMN
    else if pView.ViewClass = fgvCxGridDBLayoutView then CLASS_LAYOUT_ITEM else '';
  for VI := pViewObject + 1 to High(pDoc.Objects) do
  begin
    if pDoc.Objects[VI].Parent <> pViewObject then
      Continue;
    if (VColumnClass <> '') and not SameText(pDoc.Objects[VI].ObjClass, VColumnClass) then
      Continue;
    VColumn := NewColumn(pFormName, pView);
    VColumn.Column.ColumnName := pDoc.Objects[VI].Name;
    VColumn.Column.FieldName := PropText(pDoc, VI, PROP_CX_FIELD);
    VColumn.Caption := PropText(pDoc, VI, PROP_CX_CAPTION);
    VColumn.Width := PropInt(pDoc, VI, PROP_WIDTH);
    if pDoc.TryEditor(VI, VClass, VProps) then
    begin
      VColumn.Column.PropertiesClassName := VClass;
      VColumn.Column.Properties := VProps;
    end;
    for VProp in pDoc.Objects[VI].Props do
    begin
      VEvent.Event := VProp.Name;
      VEvent.Handler := PropText(pDoc, VI, VProp.Name);
      if IsEventProp(VEvent.Event, VEvent.Handler) then
        VColumn.Events := VColumn.Events + [VEvent];
    end;
    if pView.ViewClass = fgvCxGridDBBandedTableView then
      ReadBandedPlacement(pDoc, pBytes, VI, VColumn)
    else if pView.ViewClass = fgvCxGridDBLayoutView then
      ReadLayoutPlacement(pDoc, pBytes, VI, VColumn);
    ClassifyColumn(pView, VColumn);
    pView.Columns := pView.Columns + [VColumn];
  end;
end;

{ The value of one `Name = value` line of a collection item, with its continuation lines. }
function ItemValue(const pLines: TArray<string>; var pLine: Integer; const pFirst: string): string;
var
  VOpen: Char;
  VClose: string;
begin
  Result := pFirst;
  if (Result = '') and (pLine < High(pLines)) then
  begin
    { a long string starts on the line after `Name =` }
    Inc(pLine);
    Result := Trim(pLines[pLine]);
  end;
  if Result.EndsWith(CONTINUATION) then
  begin
    while Result.EndsWith(CONTINUATION) and (pLine < High(pLines)) do
    begin
      Inc(pLine);
      Result := Result + sLineBreak + Trim(pLines[pLine]);
    end;
    Exit;
  end;
  if Result = '' then
    Exit;
  VOpen := Result[1];
  VClose := if VOpen = '(' then ')' else if VOpen = '{' then '}' else '';
  if VClose = '' then
    Exit;
  while (not Result.EndsWith(VClose)) and (pLine < High(pLines)) do
  begin
    Inc(pLine);
    Result := Result + sLineBreak + Trim(pLines[pLine]);
  end;
end;

{ `Columns = < item ... end item ... end>`: the props of each item, Name=value pairs in DFM order. }
function CollectionItems(const pRaw: string): TArray<TArray<TArray<string>>>;
var
  VLines: TArray<string>;
  VLine: Integer;
  VText, VName: string;
  VItem: TArray<TArray<string>>;
  VInItem: Boolean;
  VEq: Integer;
begin
  Result := nil;
  VItem := nil;
  VInItem := False;
  VLines := pRaw.Replace(#13, '').Split([#10]);
  VLine := 0;
  while VLine <= High(VLines) do
  begin
    VText := Trim(VLines[VLine]);
    if VText.StartsWith('<') then
      VText := Trim(VText.Substring(1));
    if SameText(VText, WORD_ITEM) then
    begin
      VInItem := True;
      VItem := nil;
    end
    else if VInItem and (SameText(VText, WORD_END) or SameText(VText, WORD_END + LIST_CLOSE)) then
    begin
      Result := Result + [VItem];
      VInItem := False;
    end
    else if VInItem then
    begin
      VEq := VText.IndexOf('=');
      if VEq > 0 then
      begin
        VName := Trim(VText.Substring(0, VEq));
        VItem := VItem + [[VName, ItemValue(VLines, VLine, Trim(VText.Substring(VEq + 1)))]];
      end;
    end;
    Inc(VLine);
  end;
end;

function ItemProp(const pItem: TArray<TArray<string>>; const pName: string): string;
var
  VPair: TArray<string>;
begin
  for VPair in pItem do
    if SameText(VPair[0], pName) then
      Exit(Trim(DfmLiteralText(VPair[1])));
  Result := '';
end;

procedure ReadDbGridColumns(pDoc: TDfmDocument; pGrid: Integer; const pFormName: string; var pView: TFrGridReadView);
var
  VRaw: string;
  VItem: TArray<TArray<string>>;
  VColumn: TFrGridColumnInfo;
  VIdx: Integer;
begin
  VIdx := -1;
  if not pDoc.TryProp(pGrid, PROP_DB_COLUMNS, VRaw) then
    Exit;
  for VItem in CollectionItems(VRaw) do
  begin
    Inc(VIdx);
    VColumn := NewColumn(pFormName, pView);
    VColumn.Column.ColumnName := PROP_DB_COLUMNS + '[' + IntToStr(VIdx) + ']';
    VColumn.Column.FieldName := ItemProp(VItem, PROP_FIELD_NAME);
    VColumn.Caption := ItemProp(VItem, PROP_DB_TITLE);
    VColumn.Width := StrToIntDef(ItemProp(VItem, PROP_WIDTH), 0);
    ClassifyColumn(pView, VColumn);
    pView.Columns := pView.Columns + [VColumn];
  end;
end;

function NewContainer(const pView: TFrGridReadView; const pFormName, pName: string; pKind: TFrContainerKind;
  pIndex: Integer): TFrGridContainer;
begin
  Result := Default(TFrGridContainer);
  Result.FormName := pFormName;
  Result.ViewName := pView.ViewName;
  Result.Name := pName;
  Result.Kind := pKind;
  Result.Index := pIndex;
end;

{ The Bands items of a banded view: Band<i>, the parent band from Position.BandIndex, Caption, Width; the other item
  lines in Properties. }
procedure ReadBands(pDoc: TDfmDocument; pViewObject: Integer; const pFormName: string; var pView: TFrGridReadView);
var
  VRaw: string;
  VItem: TArray<TArray<string>>;
  VPair: TArray<string>;
  VBand: TFrGridContainer;
  VIdx, VParent: Integer;
begin
  VIdx := -1;
  if not pDoc.TryProp(pViewObject, PROP_BANDS, VRaw) then
    Exit;
  for VItem in CollectionItems(VRaw) do
  begin
    Inc(VIdx);
    VBand := NewContainer(pView, pFormName, FrBandContainerName(VIdx), fckBand, VIdx);
    for VPair in VItem do
    begin
      VParent := if SameText(VPair[0], PROP_BAND_INDEX) then StrToIntDef(VPair[1], -1) else -1;
      if SameText(VPair[0], PROP_CX_CAPTION) then
        VBand.Caption := Trim(DfmLiteralText(VPair[1]))
      else if SameText(VPair[0], PROP_WIDTH) then
        VBand.Width := StrToIntDef(VPair[1], 0)
      else if VParent >= 0 then
        VBand.ParentName := FrBandContainerName(VParent)
      else
        AddLine(VBand.Properties, VPair[0] + LINE_EQ + VPair[1].Replace(sLineBreak, sLineBreak + ITEM_VALUE_INDENT));
    end;
    pView.Containers := pView.Containers + [VBand];
  end;
end;

{ The TdxLayoutGroup and TdxLayoutAutoCreatedGroup children of a layout view, in DFM order. }
procedure ReadGroups(pDoc: TDfmDocument; const pBytes: TBytes; pViewObject: Integer; const pFormName: string;
  var pView: TFrGridReadView);
var
  VI: Integer;
  VGroup: TFrGridContainer;
begin
  for VI := pViewObject + 1 to High(pDoc.Objects) do
    if (pDoc.Objects[VI].Parent = pViewObject)
      and MatchText(pDoc.Objects[VI].ObjClass, [CLASS_LAYOUT_GROUP, CLASS_LAYOUT_AUTO_GROUP]) then
    begin
      VGroup := NewContainer(pView, pFormName, pDoc.Objects[VI].Name, fckGroup,
        StrToIntDef(PropText(pDoc, VI, PROP_INDEX), 0));
      VGroup.ParentName := PropText(pDoc, VI, PROP_PARENT);
      VGroup.Caption := PropText(pDoc, VI, PROP_GROUP_CAPTION);
      VGroup.Width := PropInt(pDoc, VI, PROP_GROUP_WIDTH);
      VGroup.Properties := LinesExcept(pDoc, pBytes, VI, [PROP_PARENT, PROP_INDEX, PROP_GROUP_CAPTION, PROP_GROUP_WIDTH]);
      if SameText(pDoc.Objects[VI].ObjClass, CLASS_LAYOUT_AUTO_GROUP) and not ContainsText(VGroup.Properties, PROP_AUTO_CREATED) then
        AddLine(VGroup.Properties, LINE_AUTO_CREATED);
      pView.Containers := pView.Containers + [VGroup];
    end;
end;

{ 1.64: the TABLE= part of an FDGP view's DescribeKey, upper case; '' for any other view or no such part. }
function DescribeTableOf(pDoc: TDfmDocument; pObject: Integer): string;
var
  VPart: string;
begin
  Result := '';
  if not SameText(pDoc.Objects[pObject].ObjClass, CLASS_FDGP_VIEW) then
    Exit;
  for VPart in PropText(pDoc, pObject, PROP_DESCRIBE_KEY).Split([DESCRIBE_SEPARATOR]) do
    if VPart.Trim.StartsWith(DESCRIBE_TABLE, True) then
      Exit(UpperCase(VPart.Trim.Substring(Length(DESCRIBE_TABLE)).Trim));
end;

{ 1.69: the events the view object states; 1.70: a nested one (DataController.OnCompare) when DL reads it. }
function ViewEventsOf(pDoc: TDfmDocument; pObject: Integer): TArray<TFrColumnEvent>;
var
  VProp: TDfmwProp;
  VEvent: TFrColumnEvent;
  VType: TFrViewEventType;
begin
  Result := nil;
  for VProp in pDoc.Objects[pObject].Props do
  begin
    VEvent.Event := VProp.Name;
    VEvent.Handler := PropText(pDoc, pObject, VProp.Name);
    if (not VProp.Name.Contains('.') or FindViewEventType(VProp.Name, VType)) and IsEventProp(VProp.Name, VEvent.Handler) then
      Result := Result + [VEvent];
  end;
end;

function ViewOfObject(pDoc: TDfmDocument; const pBytes: TBytes; pObject: Integer; const pFormName: string): TFrGridReadView;
begin
  Result := Default(TFrGridReadView);
  Result.ViewName := pDoc.Objects[pObject].Name;
  if SameText(pDoc.Objects[pObject].ObjClass, CLASS_FDGP_VIEW) then
    Result.ViewClass := fgvCxGridDBTableView
  else
    FrViewClassFromName(pDoc.Objects[pObject].ObjClass, Result.ViewClass);
  Result.DescribeTable := DescribeTableOf(pDoc, pObject);
  Result.DataSource := PropText(pDoc, pObject, if Result.ViewClass = fgvDBGrid then PROP_DB_SOURCE else PROP_CX_SOURCE);
  ReadDataset(pDoc, Result);
  if Result.ViewClass = fgvDBGrid then
    ReadDbGridColumns(pDoc, pObject, pFormName, Result)
  else
    ReadCxColumns(pDoc, pBytes, pObject, pFormName, Result);
  if Result.ViewClass = fgvCxGridDBBandedTableView then
    ReadBands(pDoc, pObject, pFormName, Result)
  else if Result.ViewClass = fgvCxGridDBLayoutView then
    ReadGroups(pDoc, pBytes, pObject, pFormName, Result);
  if Result.ViewClass <> fgvDBGrid then
    Result.Events := ViewEventsOf(pDoc, pObject);
end;

{ One of the four view classes of TFrGridViewClass. }
function IsSliceClass(const pClass: string): Boolean;
var
  VClass: TFrGridViewClass;
begin
  Result := FrViewClassFromName(pClass, VClass) or SameText(pClass, CLASS_FDGP_VIEW);
end;

{ A grid view class read-grid does not read: another TcxGrid*View, e.g. a card or chart view. }
function IsOtherViewClass(const pClass: string): Boolean;
begin
  Result := StartsText('TcxGrid', pClass) and EndsText('View', pClass) and not IsSliceClass(pClass);
end;

procedure CheckNamedView(pDoc: TDfmDocument; pObject: Integer; const pDfmFile, pViewName: string);
begin
  if pObject < 0 then
    raise EFrGridReadError.Create(pDfmFile + ': no grid view or grid ' + pViewName);
  if not IsSliceClass(pDoc.Objects[pObject].ObjClass) then
    raise EFrGridReadError.Create(pDfmFile + ': ' + pViewName + ' is a ' + pDoc.Objects[pObject].ObjClass +
      '; read-grid reads ' + SLICE_CLASSES);
  if InFrameInstance(pDoc, pObject) then
    raise EFrGridReadError.Create(pDfmFile + ': ' + pViewName + ' belongs to a frame instance: read the DFM of the frame');
end;

function ReadGridForm(const pDfmBytes: TBytes; const pDfmFile, pViewName: string): TFrGridReadForm;
var
  VDoc: TDfmDocument;
  VI, VNamed: Integer;
  VClass: string;
  VHash: THashSHA2;
begin
  Result := Default(TFrGridReadForm);
  Result.DfmFile := pDfmFile;
  Result.ViewFilter := pViewName;
  VHash := THashSHA2.Create;
  VHash.Update(pDfmBytes);
  Result.DfmHash := VHash.HashAsString;
  VDoc := TDfmDocument.Create(pDfmBytes, pDfmFile);
  try
    if Length(VDoc.Objects) = 0 then
      Exit;
    Result.FormName := VDoc.Objects[0].Name;
    Result.FormClass := VDoc.Objects[0].ObjClass;
    for VI := 1 to High(VDoc.Objects) do
      if VDoc.Objects[VI].Name <> '' then
        Result.Components := Result.Components + [VDoc.Objects[VI].Name];
    if pViewName <> '' then
    begin
      VNamed := VDoc.FindObject(pViewName, '');
      CheckNamedView(VDoc, VNamed, pDfmFile, pViewName);
      Result.Views := [ViewOfObject(VDoc, pDfmBytes, VNamed, Result.FormName)];
      Exit;
    end;
    for VI := 1 to High(VDoc.Objects) do
    begin
      VClass := VDoc.Objects[VI].ObjClass;
      if IsSliceClass(VClass) and InFrameInstance(VDoc, VI) then
        Result.Warnings := Result.Warnings + [VDoc.Objects[VI].Name + ' (' + VClass +
          ') is in a frame instance: not read (read the DFM of the frame)']
      else if IsSliceClass(VClass) then
        Result.Views := Result.Views + [ViewOfObject(VDoc, pDfmBytes, VI, Result.FormName)]
      else if IsOtherViewClass(VClass) then
        Result.Warnings := Result.Warnings + [VDoc.Objects[VI].Name + ' (' + VClass +
          ') not read: read-grid reads ' + SLICE_CLASSES]
    end;
  finally
    VDoc.Free;
  end;
end;

end.
