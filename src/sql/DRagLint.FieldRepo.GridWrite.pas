unit DRagLint.FieldRepo.GridWrite;

{ drag-lint 1.60 -- lane FR-WRITE: the planner and writer behind `repo write-grid` (PLAN-160 item 6): the columns a
  grid view of a DFM lacks for the data, calculated and lookup fields and the unbound (graphic / text) entries of a
  repository table, as a numbered change set, and the DFM / unit edit (Q160-5 A: add only, never change or delete;
  Q160-6 A: an unbound entry is a FIELD_KIND 10 row of the table; Q160-3 A: TcxGridDBTableView and TDBGrid).
  Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 5. Model: DRagLint.FieldRepo.GridModel.

  The planner reads the bytes of a text DFM (and of its unit) and renders the new bytes of the chosen changes with the
  byte-level editors of DRagLint.FieldRepo.DfmWrite: every byte outside a change is copied unchanged, so an existing
  column keeps every byte it had. It writes no file (the caller passes the outputs to WriteOutputs, which makes the
  backups). The repository is read by LoadGridWriteRows only.

  Tests: tests\fieldrepo\GridWriteTests.dpr (runner tests\autotest\run_v160_FRWRITE.ps1: bytes, then the written form
  compiles and LOADS). }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridCopy,
  DRagLint.FieldRepo.GridModel;

type
  /// <summary>Raised when a write cannot be planned or applied: the view is missing or of another class, an id the
  /// plan does not have, a blocked change, a --select file of another plan.</summary>
  /// <remarks>Nothing has been changed then. A DFM or unit this model cannot read raises EDfmWriteError instead.</remarks>
  EGridWriteError = class(Exception);

  /// <summary>One row the repository offers for a column: a data, calculated or lookup field of the table, or one of
  /// its unbound entries. Made by LoadGridWriteRows (or by a test).</summary>
  /// <remarks>A value type.</remarks>
  TGridWriteRow = record
    /// <summary>FIELD_NAME: the field a bound column shows, or the name of the unbound entry.</summary>
    FieldName: string;
    /// <summary>frkData, frkCalc, frkLookup, or frkGraphical for an unbound entry (FIELD_KIND 10).</summary>
    Kind: TFrFieldKind;
    /// <summary>fukNone for a field; fukGraphic / fukText for an unbound entry.</summary>
    UnboundKind: TFrUnboundKind;
    /// <summary>COLUMN_NAME the repository holds for this row in the target view; '' = none (the column is named after
    /// the view and the field).</summary>
    ColumnName: string;
    /// <summary>Caption of a new column; '' = none is written.</summary>
    Caption: string;
    /// <summary>Width of a new column in pixels; 0 = none is written.</summary>
    Width: Integer;
    /// <summary>In-place editor of a new cxGrid column: PropertiesClassName and its `Properties.*` lines in the form
    /// of TFrGridColumn.Properties; '' = none.</summary>
    EditorClass: string;
    Editor: string;
    /// <summary>GRID_DISPLAYTEXT_BODY and GRID_DRAWCELL_BODY: code (with field macros) of the OnGetDisplayText /
    /// OnCustomDrawCell handler a new cxGrid column gets; '' = no handler.</summary>
    DisplayTextBody: string;
    DrawCellBody: string;
    /// <summary>True for an unbound entry.</summary>
    /// <returns>UnboundKind &lt;&gt; fukNone.</returns>
    function IsUnbound: Boolean;
  end;

  /// <summary>What to write.</summary>
  TGridWriteRequest = record
    /// <summary>Component name of the TcxGridDBTableView or TDBGrid that gets the columns.</summary>
    View: string;
    /// <summary>TABLE_NAME the rows are of; only shown (messages, JSON).</summary>
    TableName: string;
    /// <summary>The rows offered, in repository order (LoadGridWriteRows).</summary>
    Rows: TArray<TGridWriteRow>;
  end;

  /// <summary>One handler a new column gets.</summary>
  TGridWriteHandler = record
    /// <summary>OnGetDisplayText or OnCustomDrawCell.</summary>
    Event: string;
    /// <summary>The new method: name, parameter list without parentheses, lines between begin and end.</summary>
    Name: string;
    Params: string;
    Body: string;
  end;

  /// <summary>How ApplyGridWrite carries out one change. Made by PlanGridWrite; read-only for callers.</summary>
  TGridWriteStep = record
    /// <summary>Id of the change.</summary>
    ChangeId: Integer;
    /// <summary>cxGrid: the component name of the new column; TDBGrid: '' (a TColumn has no name).</summary>
    Name: string;
    /// <summary>cxGrid: the lines of the `object` block relative to its `object` line; TDBGrid: the lines of the
    /// collection `item`, relative to the `item` line.</summary>
    Lines: TArray<string>;
    /// <summary>The handlers of the new column (cxGrid unbound entries only).</summary>
    Handlers: TArray<TGridWriteHandler>;
  end;

  /// <summary>The plan of one write.</summary>
  /// <remarks>A value: it owns nothing but its arrays. The same form bytes and request always give the same change
  /// ids and the same PlanId.</remarks>
  TGridWritePlan = record
    /// <summary>The form the plan was made from.</summary>
    Form: TGridCopyForm;
    /// <summary>The request the plan was made for.</summary>
    Request: TGridWriteRequest;
    /// <summary>The DFM root object name (FORM_NAME) and the class of the view.</summary>
    FormName: string;
    ViewClass: TFrGridViewClass;
    /// <summary>The changes in id order (ids 1..n), one per new column: op insert; cxGrid: Target `FILE.dfm COLUMN`,
    /// NewValue `TcxGridDBColumn FIELD` (an unbound entry: `TcxGridDBColumn (graphic ENTRY)`); TDBGrid: Target
    /// `FILE.dfm GRID`, Prop `Columns[i]`, NewValue the field. Blocked = why it can never be applied. Every change
    /// that is not blocked is checked.</summary>
    Changes: TArray<TFrChange>;
    /// <summary>One entry per change, same index: what the user should know ('' = nothing).</summary>
    Notes: TArray<string>;
    /// <summary>The columns the view has after the default apply: its columns as the DFM has them (New = False), then
    /// the column of every change that is not blocked (New = True), COLUMN_INDEX = position.</summary>
    Columns: TArray<TFrGridColumnInfo>;
    /// <summary>Same index as Columns: True for a column the plan adds.</summary>
    IsNew: TArray<Boolean>;
    /// <summary>Remarks about the whole plan, e.g. why it has no change.</summary>
    Remarks: TArray<string>;
    /// <summary>One step per change that is not blocked, in id order.</summary>
    Steps: TArray<TGridWriteStep>;
    /// <summary>16 hex digits naming the form bytes, the request and the changes; a --select file names it.</summary>
    PlanId: string;
  end;

/// <summary>The FORM_NAME of a form and the repository table the dataset of one of its views maps to.</summary>
/// <param name="pForm">The form; only the DFM is read.</param>
/// <param name="pView">Component name of the TcxGridDBTableView or TDBGrid.</param>
/// <param name="pFormName">Receives the DFM root object name.</param>
/// <returns>The dataset's `UpdateOptions.UpdateTableName`, else `UpdateTableName`, else `TableName` (upper case,
/// quotes removed); '' when the view has no data source of this form, the dataset states none of them (a query has
/// only SQL), or the form has no such view.</returns>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
function GridWriteTableOf(const pForm: TGridCopyForm; const pView: string; out pFormName: string): string;

/// <summary>The rows the repository offers for one view, in repository order.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pFormName">FORM_NAME of the view.</param>
/// <param name="pViewName">VIEW_NAME of the view.</param>
/// <param name="pTableName">TABLE_NAME whose fields and entries are offered (case-insensitive).</param>
/// <returns>Every DL_FIELDS_INFO row of the table with FIELD_KIND NULL, 1 (data), 2 (calculated), 3 (lookup) or 10
/// (unbound entry: UNBOUND_KIND, GRID_DISPLAYTEXT_BODY, GRID_DRAWCELL_BODY); Caption = DISPLAY_LABEL, Width =
/// DISPLAY_WIDTH. Order: the rows the repository holds a DL_GRID_COLUMNS row of this view for, by COLUMN_INDEX, each
/// with that row's COLUMN_NAME, its CAPTION and WIDTH when stated and its editor; then the other rows in rowid order.
/// Empty when the table has no such row.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 6, or an UNBOUND_KIND cell is unknown.</exception>
function LoadGridWriteRows(pConn: TFDConnection; const pFormName, pViewName, pTableName: string): TArray<TGridWriteRow>;

/// <summary>Plans a write; nothing is written.</summary>
/// <param name="pForm">The form: DFM bytes, and the unit's bytes when there is a unit.</param>
/// <param name="pRequest">The view and the rows offered.</param>
/// <returns>The plan: one insert per row the view has no column for, in row order (Q160-5 A: an existing column is
/// never changed, nothing is deleted). A cxGrid column stands for a row when its DataBinding.FieldName is the row's
/// field, or its name is the row's ColumnName or the name a new column would get (view name + field); a TDBGrid item
/// when its FieldName is the field. A new TcxGridDBColumn is named the row's ColumnName, else view name + field (only
/// identifier characters), a number added until no component and no token of the unit has the name; its block
/// states Caption, DataBinding.FieldName (a field only), the editor (only when another item of the DFM already states
/// that PropertiesClassName, else Notes says it was left out), the handlers, Width; it is declared in the form class
/// after the view's columns. An unbound entry with code gets OnGetDisplayText / OnCustomDrawCell = COLUMN + event
/// (without On), a new method whose body is the region `repo handlers` writes. A TDBGrid gets `Columns` items with
/// FieldName, Title.Caption, Width (Columns is added when the grid has none). BLOCKED: an unbound entry on a TDBGrid
/// ("TDBGrid has no unbound column"); a cxGrid column without a unit that declares the form class, in a view the DFM
/// inherits, with a handler name the unit has, a handler whose types the interface uses clause lacks
/// (cxGridCustomTableView; cxGraphics for OnCustomDrawCell) or whose code names a field the dataset does not have.
/// A row whose field the dataset's persistent fields lack gets a note.</returns>
/// <exception cref="EGridWriteError">The form has no such component, it is not a TcxGridDBTableView / TDBGrid, or it
/// belongs to a frame instance.</exception>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
function PlanGridWrite(const pForm: TGridCopyForm; const pRequest: TGridWriteRequest): TGridWritePlan;

/// <summary>The ids of the changes a plan applies by default: every change that is not blocked.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>The ids in order.</returns>
function GridWriteDefaultIds(const pPlan: TGridWritePlan): TArray<Integer>;

/// <summary>Resolves the lines of a --select file against a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pLines">One id per line, or `all`; blank lines and lines starting `#` are ignored, except
/// `# plan ID`, which must name this plan.</param>
/// <returns>The chosen ids in order, without duplicates.</returns>
/// <exception cref="EGridWriteError">A `# plan` line names another plan.</exception>
/// <exception cref="EFrChangeSetError">An unknown id, a bad line, or a blocked change named by id.</exception>
function SelectGridWrite(const pPlan: TGridWritePlan; const pLines: TArray<string>): TArray<Integer>;

/// <summary>The new bytes of the files a plan changes; no file is written.</summary>
/// <param name="pPlan">A plan of PlanGridWrite.</param>
/// <param name="pIds">The ids of the changes to apply (GridWriteDefaultIds, SelectGridWrite).</param>
/// <returns>One output per changed file (the DFM; the unit when a cxGrid column is added), OldBytes = the plan's
/// bytes; empty when pIds is empty. Pass it to WriteOutputs.</returns>
/// <exception cref="EGridWriteError">An id the plan does not have, or a blocked change.</exception>
/// <exception cref="EDfmWriteError">The text around a change is not one item per line, or the RTL cannot convert the
/// new DFM text to binary (the new bytes are checked before they are returned).</exception>
function ApplyGridWrite(const pPlan: TGridWritePlan; const pIds: TArray<Integer>): TArray<TDfmwOutput>;

/// <summary>A plan as ASCII text.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`# plan ID`, `write-grid TABLE -> VIEW (CLASS) in FILE: N changes, B blocked`, the lines of
/// RenderChangeSetText (direction repo-to-dfm), a `  NOTE: text` line after a change that has a note, then one
/// `NOTE: text` line per remark.</returns>
function RenderGridWriteText(const pPlan: TGridWritePlan): TArray<string>;

/// <summary>A plan as the JSON object of CONTRACTS.md section 5, without the run fields.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`{"verb":"write-grid","plan","form","dfm","view","class","table","columns":[..],"changeSet":{..},
/// "notes":[..],"remarks":[..]}` on one line; a column is `{"column","index","field","caption","width",
/// "propertiesClass","properties","events":[{"event","handler"}],"unbound","new"}`; changeSet is RenderChangeSetJson
/// verbatim; notes has one string per change.</returns>
function RenderGridWriteJson(const pPlan: TGridWritePlan): string;

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  System.Hash,
  System.JSON,
  System.Variants,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Handlers;

const
  CRLF = #13#10;
  STEP = '  ';
  ITEM_STEP = '    '; // a collection item below its object: the property line, then the item
  BYTE_LF = 10;
  BYTE_CR = 13;
  PLAN_ID_LENGTH = 16;
  EVENT_PREFIX = 'On';
  EVENT_PREFIX_LENGTH = 2;
  KIND_OBJECT = 'object';
  KIND_INLINE = 'inline';
  CLASS_DB_COLUMN = 'TcxGridDBColumn';
  PROP_FIELD_NAME = 'DataBinding.FieldName';
  PROP_EDITOR_CLASS = 'PropertiesClassName';
  PROP_CAPTION = 'Caption';
  PROP_TITLE_CAPTION = 'Title.Caption';
  PROP_WIDTH = 'Width';
  PROP_COLUMNS = 'Columns';
  PROP_FIELD = 'FieldName';
  PROP_DATASET = 'DataSet';
  PROP_SOURCE: array[TFrGridViewClass] of string = ('DataController.DataSource', 'DataSource', 'DataController.DataSource',
    'DataController.DataSource');
  TABLE_PROPS: array[0..2] of string = ('UpdateOptions.UpdateTableName', 'UpdateTableName', 'TableName');
  EVENT_DRAW_CELL = 'OnCustomDrawCell';
  EVENT_DISPLAY_TEXT = 'OnGetDisplayText';
  PARAMS_DRAW_CELL = 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; ' +
    'var ADone: Boolean';
  PARAMS_DISPLAY_TEXT = 'Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string';
  UNIT_CX_TABLE = 'cxGridCustomTableView';
  UNIT_CX_GRAPHICS = 'cxGraphics';
  UNIT_CX_TABLE_VIEW = 'cxGridTableView';
  KIND_SUFFIX: array[TFrFieldKind] of string = ('', ' (calculated)', ' (lookup)', ' (internal calculated)',
    ' (aggregate)', '');
  WHY_UNBOUND_DBGRID = 'TDBGrid has no unbound column';
  WHY_INHERITED = 'the grid view is inherited: its columns are in the ancestor''s DFM';
  WHY_NO_UNIT = 'no unit: a new column needs its declaration in the form class';
  SQL_ROWS = 'SELECT "FIELD_NAME", "FIELD_KIND", "DISPLAY_LABEL", "DISPLAY_WIDTH", "UNBOUND_KIND", ' +
    '"GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
    'AND ("FIELD_KIND" IS NULL OR "FIELD_KIND" IN (1, 2, 3, 10)) ORDER BY rowid';
  { indexes into the fields of SQL_ROWS, in its column order }
  COL_NAME = 0;
  COL_KIND = 1;
  COL_UNBOUND = 2;
  COL_LABEL = 3;
  COL_WIDTH = 4;
  COL_TEXT = 5;
  COL_DRAW = 6;

function TGridWriteRow.IsUnbound: Boolean;
begin
  Result := UnboundKind <> fukNone;
end;

function BytesText(const pBytes: TBytes; pFrom, pTo: Integer): string;
var
  VI: Integer;
begin
  SetLength(Result, pTo - pFrom);
  for VI := pFrom to pTo - 1 do
    Result[VI - pFrom + 1] := Char(pBytes[VI]);
end;

function IndexOfId(const pIds: TArray<Integer>; pId: Integer): Integer;
begin
  for Result := 0 to High(pIds) do
    if pIds[Result] = pId then
      Exit;
  Result := -1;
end;

function Joined(const pLeft, pRight: string): string;
begin
  Result := if pLeft = '' then pRight else if pRight = '' then pLeft else pLeft + '; ' + pRight;
end;

type
  TGridWritePlanner = class  // dl:ok high-response@b015 -- REVIEWED 2026-11-29 FR-WRITE: one planner per write; DFM reader, unit check, dataset facts and the plan share its state (as TGridCopyPlanner)
  strict private
    FForm: TGridCopyForm;
    FDoc: TDfmDocument;
    FUnit: TDfmUnitDocument;
    FUnitChecked: Boolean;
    FUnitProblem: string;
    FFormClass: string;
    FFileName: string;
    FPlan: TGridWritePlan;
    FView: Integer;
    FInherited: Boolean;
    FHadColumns: Boolean;
    FDatasetName: string;
    FFields: TArray<TFrhField>;
    FTaken: TArray<string>;
    function Raw(pFrom, pTo: Integer): string;
    function IsEvent(const pProp: TDfmwProp; out pHandler: string): Boolean;
    function PropText(pObject: Integer; const pName: string): string;
    function Children(pObject: Integer): TArray<Integer>;
    procedure FindDataset;
    procedure ReadCxColumns;
    procedure ReadGridColumns;
    function UnitProblem: string;
    function NameTaken(const pName: string): Boolean;
    function NewName(const pBase: string): string;
    function DefaultName(const pRow: TGridWriteRow): string;
    function Stands(const pRow: TGridWriteRow): Boolean;
    function EditorUsed(const pClass: string): Boolean;
    function FieldNote(const pRow: TGridWriteRow): string;
    function AddChange(const pTarget, pProp, pNew, pBlocked, pNote: string): Integer;
    procedure AddColumnInfo(const pName: string; const pRow: TGridWriteRow; const pEvents: TArray<TFrColumnEvent>;
      const pEditorClass, pEditor: string);
    function PlanHandler(const pColumn, pEvent, pBody: string; out pHandler: TGridWriteHandler): string;
    procedure AddCxRow(const pRow: TGridWriteRow);
    procedure AddGridRow(const pRow: TGridWriteRow);
    procedure Seal;
  public
    constructor Create(const pForm: TGridCopyForm);
    destructor Destroy; override;
    function OpenView(const pName: string; pRaise: Boolean): Boolean;
    function TableName: string;
    function Plan(const pRequest: TGridWriteRequest): TGridWritePlan;
    property Doc: TDfmDocument read FDoc;
  end;

constructor TGridWritePlanner.Create(const pForm: TGridCopyForm);
begin
  inherited Create;
  FForm := pForm;
  FDoc := TDfmDocument.Create(pForm.DfmBytes, pForm.DfmFile);
  FFileName := ExtractFileName(pForm.DfmFile);
  if Length(FDoc.Objects) > 0 then
    FFormClass := FDoc.Objects[0].ObjClass;
  FView := -1;
end;

destructor TGridWritePlanner.Destroy;
begin
  FUnit.Free;
  FDoc.Free;
  inherited;
end;

function TGridWritePlanner.Raw(pFrom, pTo: Integer): string;
begin
  Result := BytesText(FForm.DfmBytes, pFrom, pTo);
end;

function TGridWritePlanner.IsEvent(const pProp: TDfmwProp; out pHandler: string): Boolean;  // dl:ok duplicate-code@6fec -- REVIEWED v160 INT: planner and DFM writer walk the same view shape; extracting it is a refactor for 1.61
var
  VLast: string;
begin
  VLast := pProp.Name.Substring(pProp.Name.LastIndexOf('.') + 1);
  pHandler := Raw(pProp.ValueStart, pProp.ValueEnd).Trim;
  Result := (Length(VLast) > EVENT_PREFIX_LENGTH) and VLast.StartsWith(EVENT_PREFIX)
    and CharInSet(VLast[EVENT_PREFIX_LENGTH + 1], ['A'..'Z']) and IsValidIdent(pHandler)
    and not MatchText(pHandler, ['True', 'False', 'nil']);
end;

function TGridWritePlanner.PropText(pObject: Integer; const pName: string): string;
begin
  if (pObject < 0) or not FDoc.TryProp(pObject, pName, Result) then
    Result := '';
end;

function TGridWritePlanner.Children(pObject: Integer): TArray<Integer>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := pObject + 1 to High(FDoc.Objects) do
    if FDoc.Objects[VI].Parent = pObject then
      Result := Result + [VI];
end;

{ The view, its class and whether it is inherited; False (or EGridWriteError) when it is no view of the slice. }
function TGridWritePlanner.OpenView(const pName: string; pRaise: Boolean): Boolean;
var
  VParent: Integer;
begin
  FView := if pName = '' then -1 else FDoc.FindObject(pName, '');
  Result := False;
  if FView < 0 then
  begin
    if pRaise then
      raise EGridWriteError.Create(FForm.DfmFile + ': no grid view ' + pName);
    Exit;
  end;
  if (not FrViewClassFromName(FDoc.Objects[FView].ObjClass, FPlan.ViewClass))
    or (FPlan.ViewClass in [fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView]) then // 1.61 FR2-VIEWS lifts this
  begin
    if pRaise then
      raise EGridWriteError.Create(FForm.DfmFile + ': ' + pName + ' is a ' + FDoc.Objects[FView].ObjClass
        + ', not a TcxGridDBTableView or a TDBGrid');
    Exit;
  end;
  VParent := FDoc.Objects[FView].Parent;
  while VParent > 0 do
  begin
    if SameText(FDoc.Objects[VParent].Kind, KIND_INLINE) then
      raise EGridWriteError.Create(FForm.DfmFile + ': ' + pName + ' belongs to the frame instance '
        + FDoc.Objects[VParent].Name + ': write in the DFM of the frame');
    VParent := FDoc.Objects[VParent].Parent;
  end;
  FInherited := not SameText(FDoc.Objects[FView].Kind, KIND_OBJECT);
  FindDataset;
  Result := True;
end;

{ The dataset behind the view's data source, and its persistent fields as handler macros see them. }
procedure TGridWritePlanner.FindDataset;
var
  VSource, VDataset, VChild: Integer;
  VField: TFrhField;
  VName: string;
begin
  FDatasetName := '';
  FFields := nil;
  VName := PropText(FView, PROP_SOURCE[FPlan.ViewClass]);
  VSource := if IsValidIdent(VName) then FDoc.FindObject(VName, '') else -1;
  VName := PropText(VSource, PROP_DATASET);
  VDataset := if IsValidIdent(VName) then FDoc.FindObject(VName, '') else -1;
  if VDataset < 0 then
    Exit;
  FDatasetName := FDoc.Objects[VDataset].Name;
  for VChild in Children(VDataset) do
    if PropText(VChild, PROP_FIELD) <> '' then
    begin
      VField := Default(TFrhField);
      VField.CompName := FDoc.Objects[VChild].Name;
      VField.Column := UpperCase(PropText(VChild, PROP_FIELD));
      FFields := FFields + [VField];
    end;
end;

function TGridWritePlanner.TableName: string;
var
  VDataset: Integer;
  VProp: string;
begin
  Result := '';
  VDataset := if FDatasetName = '' then -1 else FDoc.FindObject(FDatasetName, '');
  for VProp in TABLE_PROPS do
  begin
    Result := UpperCase(Trim(PropText(VDataset, VProp))).Replace('"', '').Replace('[', '').Replace(']', '');
    if Result <> '' then
      Exit;
  end;
end;

procedure TGridWritePlanner.ReadCxColumns;
var
  VItem: Integer;
  VInfo: TFrGridColumnInfo;
  VProp: TDfmwProp;
  VEvent: TFrColumnEvent;
  VClass, VProps: string;
begin
  for VItem in Children(FView) do
  begin
    VInfo := Default(TFrGridColumnInfo);
    VInfo.ViewClass := FPlan.ViewClass;
    VInfo.Column.FormName := FPlan.FormName;
    VInfo.Column.ViewName := FPlan.Request.View;
    VInfo.Column.TableName := FPlan.Request.TableName;
    VInfo.Column.ColumnName := FDoc.Objects[VItem].Name;
    VInfo.Column.FieldName := PropText(VItem, PROP_FIELD_NAME);
    VInfo.Column.ColumnIndex := Length(FPlan.Columns);
    if FDoc.TryEditor(VItem, VClass, VProps) then
    begin
      VInfo.Column.PropertiesClassName := VClass;
      VInfo.Column.Properties := VProps;
    end;
    VInfo.Caption := PropText(VItem, PROP_CAPTION);
    VInfo.Width := StrToIntDef(PropText(VItem, PROP_WIDTH), 0);
    for VProp in FDoc.Objects[VItem].Props do
      if IsEvent(VProp, VEvent.Handler) then
      begin
        VEvent.Event := VProp.Name;
        VInfo.Events := VInfo.Events + [VEvent];
      end;
    if VInfo.Column.FieldName = '' then
      VInfo.UnboundKind := fukText;
    for VEvent in VInfo.Events do
      if (VInfo.Column.FieldName = '') and SameText(VEvent.Event, EVENT_DRAW_CELL) then
        VInfo.UnboundKind := fukGraphic;
    FPlan.Columns := FPlan.Columns + [VInfo];
    FPlan.IsNew := FPlan.IsNew + [False];
  end;
end;

{ The items of a TDBGrid's Columns: FieldName, Title.Caption and Width of each `item`. }
procedure TGridWritePlanner.ReadGridColumns;
var
  VProp: TDfmwProp;
  VLine, VName: string;
  VMatch: TMatch;
  VInfo: TFrGridColumnInfo;
  VOpen: Boolean;
begin
  FHadColumns := False;
  VOpen := False;
  VInfo := Default(TFrGridColumnInfo);
  for VProp in FDoc.Objects[FView].Props do
    if SameText(VProp.Name, PROP_COLUMNS) then
    begin
      FHadColumns := True;
      for VLine in Raw(VProp.ValueStart, VProp.ValueEnd).Split([#10]) do
      begin
        if TRegEx.IsMatch(VLine, '^\s*<?\s*item\s*$', [roIgnoreCase]) then
        begin
          VInfo := Default(TFrGridColumnInfo);
          VInfo.ViewClass := fgvDBGrid;
          VInfo.Column.FormName := FPlan.FormName;
          VInfo.Column.ViewName := FPlan.Request.View;
          VInfo.Column.TableName := FPlan.Request.TableName;
          VInfo.Column.ColumnIndex := Length(FPlan.Columns);
          VInfo.Column.ColumnName := Format('%s[%d]', [PROP_COLUMNS, VInfo.Column.ColumnIndex]);
          VOpen := True;
          Continue;
        end;
        if VOpen and TRegEx.IsMatch(VLine, '^\s*end>?\s*$', [roIgnoreCase]) then
        begin
          FPlan.Columns := FPlan.Columns + [VInfo];
          FPlan.IsNew := FPlan.IsNew + [False];
          VOpen := False;
          Continue;
        end;
        VMatch := TRegEx.Match(VLine, '^\s*(FieldName|Title\.Caption|Width)\s*=\s*(.*?)\s*$', [roIgnoreCase]);
        if not (VOpen and VMatch.Success) then
          Continue;
        VName := VMatch.Groups[1].Value;
        if SameText(VName, PROP_FIELD) then
          VInfo.Column.FieldName := DfmLiteralText(VMatch.Groups[2].Value)
        else if SameText(VName, PROP_TITLE_CAPTION) then
          VInfo.Caption := DfmLiteralText(VMatch.Groups[2].Value)
        else
          VInfo.Width := StrToIntDef(VMatch.Groups[2].Value, 0);
      end;
    end;
end;

{ Why no column can be declared; '' = the unit declares the form class. Opens the unit once. }
function TGridWritePlanner.UnitProblem: string;
begin
  if not FUnitChecked then
  begin
    FUnitChecked := True;
    if Length(FForm.UnitBytes) = 0 then
      FUnitProblem := WHY_NO_UNIT
    else
      try
        FUnit := TDfmUnitDocument.Create(FForm.UnitBytes, FForm.UnitFile);
        FUnit.Declarations(FFormClass);
      except  // dl:ok try-except-swallowed@4259 -- REVIEWED 2026-11-29 FR-WRITE: not swallowed -- the message becomes the Blocked reason of every new column of the plan
        on E: EDfmWriteError do
          FUnitProblem := E.Message;
      end;
  end;
  Result := FUnitProblem;
end;

function TGridWritePlanner.NameTaken(const pName: string): Boolean;
var
  VObject: TDfmwObject;
begin
  Result := MatchText(pName, FTaken) or ((FUnit <> nil) and (FUnit.Mentions(pName) > 0));
  if not Result then
    for VObject in FDoc.Objects do
      if SameText(VObject.Name, pName) then
        Exit(True);
end;

function TGridWritePlanner.NewName(const pBase: string): string;
var
  VNumber: Integer;
begin
  Result := pBase;
  VNumber := 0;
  while NameTaken(Result) do
  begin
    Inc(VNumber);
    Result := pBase + VNumber.ToString;
  end;
  FTaken := FTaken + [Result];
end;

function TGridWritePlanner.DefaultName(const pRow: TGridWriteRow): string;
begin
  Result := FPlan.Request.View + TRegEx.Replace(pRow.FieldName, '[^A-Za-z0-9_]', '');
end;

{ Does a column of the view (as the DFM has it) stand for the row? }
function TGridWritePlanner.Stands(const pRow: TGridWriteRow): Boolean;
var
  VI: Integer;
  VColumn: TFrGridColumn;
begin
  Result := False;
  for VI := 0 to High(FPlan.Columns) do
  begin
    VColumn := FPlan.Columns[VI].Column;
    if SameText(VColumn.FieldName, pRow.FieldName) then
      Exit(True);
    if (FPlan.ViewClass = fgvCxGridDBTableView) and not FPlan.IsNew[VI]
      and (SameText(VColumn.ColumnName, DefaultName(pRow))
        or ((pRow.ColumnName <> '') and SameText(VColumn.ColumnName, pRow.ColumnName))) then
      Exit(True);
  end;
end;

{ True when an item of the form states the editor class: then the form loads it (its unit is used). }
function TGridWritePlanner.EditorUsed(const pClass: string): Boolean;
var
  VI: Integer;
begin
  for VI := 0 to High(FDoc.Objects) do
    if SameText(PropText(VI, PROP_EDITOR_CLASS), pClass) then
      Exit(True);
  Result := False;
end;

function TGridWritePlanner.FieldNote(const pRow: TGridWriteRow): string;
var
  VField: TFrhField;
begin
  Result := '';
  if pRow.IsUnbound or (FFields = nil) then
    Exit;
  for VField in FFields do
    if SameText(VField.Column, pRow.FieldName) then
      Exit;
  Result := FDatasetName + ' has no persistent field ' + pRow.FieldName
    + ': the column shows nothing until it has (Write Field Info into Dataset)';
end;

function TGridWritePlanner.AddChange(const pTarget, pProp, pNew, pBlocked, pNote: string): Integer;
var
  VChange: TFrChange;
begin
  VChange := Default(TFrChange);
  VChange.Id := Length(FPlan.Changes) + 1;
  VChange.Op := fcoInsert;
  VChange.Target := FFileName + ' ' + pTarget;
  VChange.Prop := pProp;
  VChange.NewValue := pNew;
  VChange.Blocked := pBlocked;
  VChange.Checked := pBlocked = '';
  FPlan.Changes := FPlan.Changes + [VChange];
  FPlan.Notes := FPlan.Notes + [pNote];
  Result := VChange.Id;
end;

procedure TGridWritePlanner.AddColumnInfo(const pName: string; const pRow: TGridWriteRow;
  const pEvents: TArray<TFrColumnEvent>; const pEditorClass, pEditor: string);
var
  VInfo: TFrGridColumnInfo;
begin
  VInfo := Default(TFrGridColumnInfo);
  VInfo.ViewClass := FPlan.ViewClass;
  VInfo.Column.FormName := FPlan.FormName;
  VInfo.Column.ViewName := FPlan.Request.View;
  VInfo.Column.ColumnName := pName;
  VInfo.Column.TableName := FPlan.Request.TableName;
  VInfo.Column.FieldName := pRow.FieldName;
  VInfo.Column.ColumnIndex := Length(FPlan.Columns);
  VInfo.Column.PropertiesClassName := pEditorClass;
  VInfo.Column.Properties := pEditor;
  VInfo.Caption := pRow.Caption;
  VInfo.Width := pRow.Width;
  VInfo.Events := pEvents;
  VInfo.UnboundKind := pRow.UnboundKind;
  FPlan.Columns := FPlan.Columns + [VInfo];
  FPlan.IsNew := FPlan.IsNew + [True];
end;

{ The handler of one event of a new column; the result is why it cannot be written ('' = it can). }
function TGridWritePlanner.PlanHandler(const pColumn, pEvent, pBody: string; out pHandler: TGridWriteHandler): string;
var
  VUnit: string;
  VUnits: TArray<string>;
begin
  pHandler := Default(TGridWriteHandler);
  pHandler.Event := pEvent;
  pHandler.Name := NewName(pColumn + pEvent.Substring(EVENT_PREFIX_LENGTH));
  if not SameText(pHandler.Name, pColumn + pEvent.Substring(EVENT_PREFIX_LENGTH)) then
    Exit(ExtractFileName(FForm.UnitFile) + ': the unit already has ' + pColumn + pEvent.Substring(EVENT_PREFIX_LENGTH));
  pHandler.Params := if SameText(pEvent, EVENT_DRAW_CELL) then PARAMS_DRAW_CELL else PARAMS_DISPLAY_TEXT;
  VUnits := [UNIT_CX_TABLE];
  if SameText(pEvent, EVENT_DRAW_CELL) then
    VUnits := VUnits + [UNIT_CX_GRAPHICS, UNIT_CX_TABLE_VIEW];
  if FUnit <> nil then
    for VUnit in VUnits do
      if not FUnit.UsesAny([VUnit]) then
        Exit('the interface section of the unit does not use ' + VUnit + ' (' + pEvent + ')');
  if not NewHandlerRegion(FFields, pColumn, pEvent, pBody, CRLF, pHandler.Body, Result) then
    Exit(if Result = '' then 'the ' + pEvent + ' code cannot be generated' else Result);
  Result := '';
end;

procedure TGridWritePlanner.AddCxRow(const pRow: TGridWriteRow);
var
  VStep: TGridWriteStep;
  VHandler: TGridWriteHandler;
  VEvents: TArray<TFrColumnEvent>;
  VEvent: TFrColumnEvent;
  VBlocked, VNote, VNew, VEditorClass, VEditor, VLine, VWhy: string;
begin
  VStep := Default(TGridWriteStep);
  VStep.Name := NewName(if pRow.ColumnName <> '' then pRow.ColumnName else DefaultName(pRow));
  VBlocked := if FInherited then WHY_INHERITED else UnitProblem;
  VNote := FieldNote(pRow);
  VEditorClass := '';
  VEditor := '';
  if (pRow.EditorClass <> '') and EditorUsed(pRow.EditorClass) then
  begin
    VEditorClass := pRow.EditorClass;
    VEditor := DfmEditorText(pRow.Editor);
  end
  else if pRow.EditorClass <> '' then
    VNote := Joined(VNote, 'editor ' + pRow.EditorClass + ' left out: no item of the form uses it, so the form may not load it');
  VStep.Lines := ['object ' + VStep.Name + ': ' + CLASS_DB_COLUMN];
  if pRow.Caption <> '' then
    VStep.Lines := VStep.Lines + [STEP + PROP_CAPTION + ' =' + DfmStringLiteral(pRow.Caption)];
  if not pRow.IsUnbound then
    VStep.Lines := VStep.Lines + [STEP + PROP_FIELD_NAME + ' =' + DfmStringLiteral(pRow.FieldName)];
  if VEditorClass <> '' then
    try
      for VLine in DfmEditorBlock(VEditorClass, VEditor) do
        VStep.Lines := VStep.Lines + [STEP + VLine];
    except
      on E: EDfmWriteError do
        VBlocked := Joined(VBlocked, 'the editor of ' + pRow.FieldName + ': ' + E.Message);
    end;
  VNew := CLASS_DB_COLUMN + ' ' + (if pRow.IsUnbound then '(' + FrUnboundKindName(pRow.UnboundKind) + ' ' + pRow.FieldName + ')'
    else pRow.FieldName + KIND_SUFFIX[pRow.Kind]);
  VEvents := nil;
  if pRow.IsUnbound and (Trim(pRow.DrawCellBody) <> '') then
  begin
    VWhy := PlanHandler(VStep.Name, EVENT_DRAW_CELL, pRow.DrawCellBody, VHandler);
    VBlocked := if VBlocked = '' then VWhy else VBlocked;
    VStep.Handlers := VStep.Handlers + [VHandler];
  end;
  if pRow.IsUnbound and (Trim(pRow.DisplayTextBody) <> '') then
  begin
    VWhy := PlanHandler(VStep.Name, EVENT_DISPLAY_TEXT, pRow.DisplayTextBody, VHandler);
    VBlocked := if VBlocked = '' then VWhy else VBlocked;
    VStep.Handlers := VStep.Handlers + [VHandler];
  end;
  for VHandler in VStep.Handlers do
  begin
    VStep.Lines := VStep.Lines + [STEP + VHandler.Event + ' = ' + VHandler.Name];
    VNew := VNew + ' ' + VHandler.Event + ' = ' + VHandler.Name;
    VEvent.Event := VHandler.Event;
    VEvent.Handler := VHandler.Name;
    VEvents := VEvents + [VEvent];
  end;
  if pRow.Width > 0 then
    VStep.Lines := VStep.Lines + [STEP + PROP_WIDTH + ' = ' + pRow.Width.ToString];
  VStep.Lines := VStep.Lines + ['end'];
  VStep.ChangeId := AddChange(VStep.Name, '', VNew, VBlocked, VNote);
  if VBlocked <> '' then
    Exit;
  FPlan.Steps := FPlan.Steps + [VStep];
  AddColumnInfo(VStep.Name, pRow, VEvents, VEditorClass, VEditor);
end;

procedure TGridWritePlanner.AddGridRow(const pRow: TGridWriteRow);
var
  VStep: TGridWriteStep;
  VBlocked, VProp: string;
begin
  VBlocked := if pRow.IsUnbound then WHY_UNBOUND_DBGRID else if FInherited then WHY_INHERITED else '';
  VProp := if VBlocked = '' then Format('%s[%d]', [PROP_COLUMNS, Length(FPlan.Columns)]) else PROP_COLUMNS;
  VStep := Default(TGridWriteStep);
  VStep.ChangeId := AddChange(FPlan.Request.View, VProp, pRow.FieldName + KIND_SUFFIX[pRow.Kind], VBlocked, FieldNote(pRow));
  if VBlocked <> '' then
    Exit;
  VStep.Lines := ['item', STEP + PROP_FIELD + ' =' + DfmStringLiteral(pRow.FieldName)];
  if pRow.Caption <> '' then
    VStep.Lines := VStep.Lines + [STEP + PROP_TITLE_CAPTION + ' =' + DfmStringLiteral(pRow.Caption)];
  if pRow.Width > 0 then
    VStep.Lines := VStep.Lines + [STEP + PROP_WIDTH + ' = ' + pRow.Width.ToString];
  VStep.Lines := VStep.Lines + ['end'];
  FPlan.Steps := FPlan.Steps + [VStep];
  AddColumnInfo(VProp, pRow, nil, '', '');
end;

procedure TGridWritePlanner.Seal;
var
  VText: string;
begin
  VText := THashSHA2.GetHashString(Raw(0, Length(FForm.DfmBytes))) + #10
    + THashSHA2.GetHashString(BytesText(FForm.UnitBytes, 0, Length(FForm.UnitBytes))) + #10
    + FPlan.Request.View + #10 + FPlan.Request.TableName + #10;
  FPlan.PlanId := '';
  FPlan.PlanId := THashSHA2.GetHashString(VText + RenderGridWriteJson(FPlan)).Substring(0, PLAN_ID_LENGTH);
end;

function TGridWritePlanner.Plan(const pRequest: TGridWriteRequest): TGridWritePlan;
var
  VRow: TGridWriteRow;
begin
  FPlan := Default(TGridWritePlan);
  FPlan.Form := FForm;
  FPlan.Request := pRequest;
  FPlan.FormName := if Length(FDoc.Objects) > 0 then FDoc.Objects[0].Name else '';
  OpenView(pRequest.View, True);
  if FPlan.ViewClass = fgvDBGrid then
    ReadGridColumns
  else
  begin
    ReadCxColumns;
    UnitProblem;
  end;
  for VRow in pRequest.Rows do
    if not Stands(VRow) then
      if FPlan.ViewClass = fgvDBGrid then
        AddGridRow(VRow)
      else
        AddCxRow(VRow);
  if Length(pRequest.Rows) = 0 then
    FPlan.Remarks := ['the repository has no field or entry of table ' + pRequest.TableName]
  else if Length(FPlan.Changes) = 0 then
    FPlan.Remarks := [pRequest.View + ' has a column for every field and entry of ' + pRequest.TableName + ' already']
  else if (FPlan.ViewClass = fgvDBGrid) and not FHadColumns and (Length(FPlan.Steps) > 0) then
    FPlan.Remarks := [pRequest.View + ' had no persistent columns (it showed every field of its dataset): from now on '
      + 'it shows the columns written'];
  Seal;
  Result := FPlan;
end;

{ ---- the public functions ---- }

function GridWriteTableOf(const pForm: TGridCopyForm; const pView: string; out pFormName: string): string;
var
  VPlanner: TGridWritePlanner;
begin
  VPlanner := TGridWritePlanner.Create(pForm);
  try
    pFormName := if Length(VPlanner.Doc.Objects) > 0 then VPlanner.Doc.Objects[0].Name else '';
    Result := if VPlanner.OpenView(pView, False) then VPlanner.TableName else '';
  finally
    VPlanner.Free;
  end;
end;

function LoadGridWriteRows(pConn: TFDConnection; const pFormName, pViewName, pTableName: string): TArray<TGridWriteRow>;
var
  VStored: TArray<TFrGridColumnInfo>;
  VStoredColumn: TFrGridColumnInfo;
  VAll: TArray<TGridWriteRow>;
  VUsed: TArray<Boolean>;
  VRow: TGridWriteRow;
  VQuery: TFDQuery;
  VFields: TArray<TField>;
  VI: Integer;
begin
  VStored := LoadGridColumns(pConn, pFormName, pViewName);
  VAll := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.SQL.Text := SQL_ROWS;
    VQuery.ParamByName('T').AsString := pTableName;
    VQuery.Open;
    VFields := [VQuery.FieldByName('FIELD_NAME'), VQuery.FieldByName('FIELD_KIND'), VQuery.FieldByName('UNBOUND_KIND'),
      VQuery.FieldByName('DISPLAY_LABEL'), VQuery.FieldByName('DISPLAY_WIDTH'), VQuery.FieldByName('GRID_DISPLAYTEXT_BODY'),
      VQuery.FieldByName('GRID_DRAWCELL_BODY')];
    while not VQuery.Eof do
    begin
      VRow := Default(TGridWriteRow);
      VRow.FieldName := VFields[COL_NAME].AsString;
      VRow.Kind := FrKindFromCode(VFields[COL_KIND].Value);
      if VRow.Kind = frkGraphical then
        VRow.UnboundKind := FrUnboundKindFromName(VFields[COL_UNBOUND].AsString);
      VRow.Caption := VFields[COL_LABEL].AsString;
      VRow.Width := VFields[COL_WIDTH].AsInteger;
      VRow.DisplayTextBody := VFields[COL_TEXT].AsString;
      VRow.DrawCellBody := VFields[COL_DRAW].AsString;
      VAll := VAll + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  SetLength(VUsed, Length(VAll));
  Result := nil;
  for VStoredColumn in VStored do
    for VI := 0 to High(VAll) do
      if not VUsed[VI] and SameText(VAll[VI].FieldName, VStoredColumn.Column.FieldName) then
      begin
        VRow := VAll[VI];
        VRow.ColumnName := VStoredColumn.Column.ColumnName;
        if VStoredColumn.Caption <> '' then
          VRow.Caption := VStoredColumn.Caption;
        if VStoredColumn.Width > 0 then
          VRow.Width := VStoredColumn.Width;
        VRow.EditorClass := VStoredColumn.Column.PropertiesClassName;
        VRow.Editor := VStoredColumn.Column.Properties;
        Result := Result + [VRow];
        VUsed[VI] := True;
        Break;
      end;
  for VI := 0 to High(VAll) do
    if not VUsed[VI] then
      Result := Result + [VAll[VI]];
end;

function PlanGridWrite(const pForm: TGridCopyForm; const pRequest: TGridWriteRequest): TGridWritePlan;
var
  VPlanner: TGridWritePlanner;
begin
  VPlanner := TGridWritePlanner.Create(pForm);
  try
    Result := VPlanner.Plan(pRequest);
  finally
    VPlanner.Free;
  end;
end;

function GridWriteDefaultIds(const pPlan: TGridWritePlan): TArray<Integer>;
var
  VChange: TFrChange;
begin
  Result := nil;
  for VChange in pPlan.Changes do
    if VChange.Blocked = '' then
      Result := Result + [VChange.Id];
end;

function SelectGridWrite(const pPlan: TGridWritePlan; const pLines: TArray<string>): TArray<Integer>;  // dl:ok duplicate-code@abd4 -- REVIEWED v160 INT: planner and DFM writer walk the same view shape; extracting it is a refactor for 1.61
var
  VSet: TFrChangeSet;
  VLine: string;
  VMatch: TMatch;
  VChange: TFrChange;
begin
  Result := nil;
  for VLine in pLines do
  begin
    VMatch := TRegEx.Match(VLine, '^#\s*plan\s+(\S+)\s*$');
    if VMatch.Success and not SameText(VMatch.Groups[1].Value, pPlan.PlanId) then
      raise EGridWriteError.Create('the selection is of plan ' + VMatch.Groups[1].Value + ', this is plan '
        + pPlan.PlanId + ': make the selection from a new dry run');
  end;
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  for VChange in SelectChanges(VSet, pLines) do
    Result := Result + [VChange.Id];
end;

procedure CheckIds(const pPlan: TGridWritePlan; const pIds: TArray<Integer>);
var
  VId: Integer;
begin
  for VId in pIds do
  begin
    if (VId < 1) or (VId > Length(pPlan.Changes)) then
      raise EGridWriteError.CreateFmt('the plan has no change %d', [VId]);
    if pPlan.Changes[VId - 1].Blocked <> '' then
      raise EGridWriteError.CreateFmt('change %d is blocked: %s', [VId, pPlan.Changes[VId - 1].Blocked]);
  end;
end;

{ The value of a TDBGrid's Columns with the new items appended, as SetProp takes it: the old items byte for byte. }
function ColumnsLiteral(const pPlan: TGridWritePlan; pDoc: TDfmDocument; pGrid: Integer;
  const pItems: TArray<string>): string;
var
  VProp: TDfmwProp;
  VIndent, VLine: string;
  VStart: Integer;
  VLines: TArray<string>;
begin
  VStart := pDoc.Objects[pGrid].Start;
  while (VStart > 0) and (pPlan.Form.DfmBytes[VStart - 1] not in [BYTE_LF, BYTE_CR]) do
    Dec(VStart);
  VIndent := BytesText(pPlan.Form.DfmBytes, VStart, pDoc.Objects[pGrid].Start);
  Result := '<';
  for VProp in pDoc.Objects[pGrid].Props do
    if SameText(VProp.Name, PROP_COLUMNS) then
    begin
      VLines := BytesText(pPlan.Form.DfmBytes, VProp.ValueStart, VProp.ValueEnd).Split([#10]);
      Result := '';
      for VLine in VLines do
        Result := Result + (if Result = '' then '' else CRLF)
          + (if (Result <> '') and VLine.StartsWith(VIndent) then VLine.Substring(Length(VIndent)) else VLine).TrimRight([#13]);
      Result := Result.Substring(0, Length(Result) - 1); // the closing '>'
    end;
  for VLine in pItems do
    Result := Result + CRLF + ITEM_STEP + VLine;
  Result := Result + '>';
end;

function ApplyGridWrite(const pPlan: TGridWritePlan; const pIds: TArray<Integer>): TArray<TDfmwOutput>;
var
  VDoc: TDfmDocument;
  VUnit: TDfmUnitDocument;
  VStep: TGridWriteStep;
  VHandler: TGridWriteHandler;
  VOutput, VUnitOutput: TDfmwOutput;
  VView, VChild: Integer;
  VSiblings, VItems: TArray<string>;
  VFormClass: string;
  VMethods: Boolean;
begin
  Result := nil;
  CheckIds(pPlan, pIds);
  if Length(pIds) = 0 then
    Exit;
  VOutput.FileName := pPlan.Form.DfmFile;
  VOutput.OldBytes := pPlan.Form.DfmBytes;
  VUnitOutput.FileName := pPlan.Form.UnitFile;
  VUnitOutput.OldBytes := pPlan.Form.UnitBytes;
  VUnitOutput.NewBytes := nil;
  VMethods := False;
  VUnit := nil;
  VDoc := TDfmDocument.Create(pPlan.Form.DfmBytes, pPlan.Form.DfmFile);
  try
    VView := VDoc.FindObject(pPlan.Request.View, '');
    VFormClass := VDoc.Objects[0].ObjClass;
    if pPlan.ViewClass = fgvDBGrid then
    begin
      VItems := nil;
      for VStep in pPlan.Steps do
        if IndexOfId(pIds, VStep.ChangeId) >= 0 then
          VItems := VItems + VStep.Lines;
      VDoc.SetProp(VView, PROP_COLUMNS, ColumnsLiteral(pPlan, VDoc, VView, VItems), nil);
    end
    else
    begin
      VUnit := TDfmUnitDocument.Create(pPlan.Form.UnitBytes, pPlan.Form.UnitFile);
      VSiblings := nil;
      for VChild := VView + 1 to High(VDoc.Objects) do
        if VDoc.Objects[VChild].Parent = VView then
          VSiblings := VSiblings + [VDoc.Objects[VChild].Name];
      for VStep in pPlan.Steps do
        if IndexOfId(pIds, VStep.ChangeId) >= 0 then
        begin
          VDoc.InsertChild(VView, VStep.Lines, VSiblings);
          VUnit.AddField(VFormClass, VStep.Name, CLASS_DB_COLUMN, VSiblings + [pPlan.Request.View]);
          VMethods := VMethods or (Length(VStep.Handlers) > 0);
        end;
      VUnitOutput.NewBytes := VUnit.Output;
    end;
    VOutput.NewBytes := VDoc.Output;
  finally
    VUnit.Free;
    VDoc.Free;
  end;
  { handlers in a second pass over the new unit, so that a method is declared after every new field }
  if VMethods then
  begin
    VUnit := TDfmUnitDocument.Create(VUnitOutput.NewBytes, pPlan.Form.UnitFile);
    try
      for VStep in pPlan.Steps do
        if IndexOfId(pIds, VStep.ChangeId) >= 0 then
          for VHandler in VStep.Handlers do
            VUnit.AddMethod(VFormClass, VHandler.Name, VHandler.Params, VHandler.Body);
      VUnitOutput.NewBytes := VUnit.Output;
    finally
      VUnit.Free;
    end;
  end;
  DfmTextToBinary(VOutput.NewBytes);
  Result := [VOutput];
  if VUnitOutput.NewBytes <> nil then
    Result := Result + [VUnitOutput];
end;

function BlockedCount(const pPlan: TGridWritePlan): Integer;
var
  VChange: TFrChange;
begin
  Result := 0;
  for VChange in pPlan.Changes do
    if VChange.Blocked <> '' then
      Inc(Result);
end;

function RenderGridWriteText(const pPlan: TGridWritePlan): TArray<string>;
var
  VI, VLine: Integer;
  VSet, VOne: TFrChangeSet;
  VLines: TArray<string>;
  VRemark: string;
begin
  Result := ['# plan ' + pPlan.PlanId,
    Format('write-grid %s -> %s (%s) in %s: %d changes, %d blocked', [pPlan.Request.TableName, pPlan.Request.View,
      FrViewClassName(pPlan.ViewClass), ExtractFileName(pPlan.Form.DfmFile), Length(pPlan.Changes), BlockedCount(pPlan)])];
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  Result := Result + [RenderChangeSetText(VSet)[0]];  // dl:ok duplicate-code@fd5b -- REVIEWED v160 INT: planner and DFM writer walk the same view shape; extracting it is a refactor for 1.61
  VOne.Direction := fdRepoToDfm;
  for VI := 0 to High(pPlan.Changes) do
  begin
    VOne.Changes := [pPlan.Changes[VI]];
    VLines := RenderChangeSetText(VOne);
    for VLine := 1 to High(VLines) do
      Result := Result + [VLines[VLine]];
    if pPlan.Notes[VI] <> '' then
      Result := Result + ['  NOTE: ' + pPlan.Notes[VI]];
  end;
  for VRemark in pPlan.Remarks do
    Result := Result + ['NOTE: ' + VRemark];
end;

function ColumnJson(const pColumn: TFrGridColumnInfo; pNew: Boolean): TJSONObject;
var
  VEvents: TJSONArray;
  VEvent: TFrColumnEvent;
begin
  Result := TJSONObject.Create;
  Result.AddPair('column', pColumn.Column.ColumnName);
  Result.AddPair('index', TJSONNumber.Create(pColumn.Column.ColumnIndex));
  Result.AddPair('field', pColumn.Column.FieldName);
  Result.AddPair('caption', pColumn.Caption);
  Result.AddPair('width', TJSONNumber.Create(pColumn.Width));
  Result.AddPair('propertiesClass', pColumn.Column.PropertiesClassName);
  Result.AddPair('properties', pColumn.Column.Properties);
  VEvents := TJSONArray.Create;
  Result.AddPair('events', VEvents);
  for VEvent in pColumn.Events do
    VEvents.AddElement(TJSONObject.Create.AddPair('event', VEvent.Event).AddPair('handler', VEvent.Handler));
  Result.AddPair('unbound', FrUnboundKindName(pColumn.UnboundKind));
  Result.AddPair('new', TJSONBool.Create(pNew));
end;

function RenderGridWriteJson(const pPlan: TGridWritePlan): string;
var
  VRoot: TJSONObject;
  VList: TJSONArray;
  VSet: TFrChangeSet;
  VI: Integer;
  VText: string;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', 'write-grid');
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('form', pPlan.FormName);
    VRoot.AddPair('dfm', pPlan.Form.DfmFile);
    VRoot.AddPair('view', pPlan.Request.View);
    VRoot.AddPair('class', FrViewClassName(pPlan.ViewClass));
    VRoot.AddPair('table', pPlan.Request.TableName);
    VList := TJSONArray.Create;
    VRoot.AddPair('columns', VList);
    for VI := 0 to High(pPlan.Columns) do
      VList.AddElement(ColumnJson(pPlan.Columns[VI], pPlan.IsNew[VI]));
    VSet.Direction := fdRepoToDfm;
    VSet.Changes := pPlan.Changes;
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(VSet)) as TJSONObject);
    VList := TJSONArray.Create;
    VRoot.AddPair('notes', VList);
    for VText in pPlan.Notes do
      VList.Add(VText);
    VList := TJSONArray.Create;
    VRoot.AddPair('remarks', VList);
    for VText in pPlan.Remarks do
      VList.Add(VText);
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

end.
