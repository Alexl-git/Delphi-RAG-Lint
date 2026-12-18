unit DRagLint.FieldRepo.GridViewEvents;

{ drag-lint 1.69 -- lane TT-DFM-EVENTS (owner ruling 2026-12-15; design 2026-11-16-tabletools-into-dl-design.md sections
  13.2 and 13.3): the events of a grid VIEW (the one OnCustomDrawCell that draws every column, OnFocusedRecordChanged, ...)
  in the field repository. One row of DL_GRID_VIEW_EVENTS (schema 11) per form, view and event holds the WHOLE handler body,
  word for word: it is neither split per column nor expanded with field macros, because it belongs to its form. With it go
  the names of the form and its unit the body uses, so that a writer can tell what another form lacks.

  Reading the handler: DRagLint.FieldRepo.DfmReadCalc (TDfmrUnit.WholeBody). Tests: tests\dltester\areas\v169ttdfmevents. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet;

type
  /// <summary>Raised when a repository cannot hold view events.</summary>
  EGridViewEventError = class(Exception);

  /// <summary>A view event DL reads and writes.</summary>
  TFrViewEventType = record
    /// <summary>The event as the DFM names it.</summary>
    Event: string;
    /// <summary>The parameter list without parentheses, as the event type declares it.</summary>
    Params: string;
    /// <summary>The units the interface uses clause needs for it: groups separated by `;`, alternatives by `|`.</summary>
    Units: string;
  end;

  /// <summary>One DL_GRID_VIEW_EVENTS row.</summary>
  TFrViewEvent = record
    /// <summary>The DFM root object name, the view's component name and the event: the key.</summary>
    FormName: string;
    ViewName: string;
    Event: string;
    /// <summary>The repository table the view shows; '' = not known.</summary>
    TableName: string;
    /// <summary>The statements between begin and end of the handler, local variables as inline declarations.</summary>
    Code: string;
    /// <summary>Names the body uses that its own form or unit declares: components, fields, methods, types, constants, ...;
    /// sorted, separated by `;`.</summary>
    Names: string;
  end;

  /// <summary>1.69.1: one change of DL_GRID_VIEW_EVENTS a form read plans; `repo read-grid` and `repo read-dfm` share it.</summary>
  TFrViewEventChange = record
    /// <summary>Insert (a new row), update (one cell) or delete (the view no longer assigns the event).</summary>
    Op: TFrChangeOp;
    /// <summary>The read row; for a delete the stored one. Its form, view and event are the key.</summary>
    Row: TFrViewEvent;
    /// <summary>The column an update changes; '' for an insert and a delete.</summary>
    Prop: string;
    /// <summary>What the change set shows: the cell of an update, `NAME=value; ...` of the whole row else.</summary>
    OldValue: string;
    NewValue: string;
    /// <summary>The key of the row in a change target.</summary>
    /// <returns>`FORM|VIEW|EVENT`.</returns>
    function Key: string;
  end;

const
  /// <summary>The view events read and written: every top-level event of a TcxGrid*View object that a form of the Micronite
  /// (M2022) or the ORM3 CLIENT project assigns (survey 2026-12-18, TABLETOOLS PLAN.md slice 2; the first eight are the
  /// 1.69 set, the ORM3 CLIENT events of two or more forms). Parameters as the DevExpress / VCL event type declares them.</summary>
  FR_VIEW_EVENTS: array[0..33] of TFrViewEventType = (
    (Event: 'OnCustomDrawCell'; Params: 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; ' +
      'AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean'; Units: 'cxGridCustomTableView;cxGraphics'),
    (Event: 'OnFocusedRecordChanged'; Params: 'Sender: TcxCustomGridTableView; APrevFocusedRecord, ' +
      'AFocusedRecord: TcxCustomGridRecord; ANewItemRecordFocusingChanged: Boolean'; Units: 'cxGridCustomTableView'),
    (Event: 'OnMouseDown'; Params: 'Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer';
      Units: 'Vcl.Controls|Controls|System.UITypes;System.Classes|Classes'),
    (Event: 'OnCellDblClick'; Params: 'Sender: TcxCustomGridTableView; ACellViewInfo: TcxGridTableDataCellViewInfo; ' +
      'AButton: TMouseButton; AShift: TShiftState; var AHandled: Boolean';
      Units: 'cxGridCustomTableView;Vcl.Controls|Controls|System.UITypes;System.Classes|Classes'),
    (Event: 'OnDragDrop'; Params: 'Sender, Source: TObject; X, Y: Integer'; Units: ''),
    (Event: 'OnDragOver'; Params: 'Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean';
      Units: 'Vcl.Controls|Controls|System.UITypes'),
    (Event: 'OnStartDrag'; Params: 'Sender: TObject; var DragObject: TDragObject'; Units: 'Vcl.Controls|Controls'),
    (Event: 'OnGetDragDropText'; Params: 'Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord; ' +
      'AItem: TcxCustomGridTableItem; var AText: string'; Units: 'cxGridCustomTableView'),
    (Event: 'OnKeyDown'; Params: 'Sender: TObject; var Key: Word; Shift: TShiftState'; Units: 'System.Classes|Classes'),
    (Event: 'OnKeyUp'; Params: 'Sender: TObject; var Key: Word; Shift: TShiftState'; Units: 'System.Classes|Classes'),
    (Event: 'OnKeyPress'; Params: 'Sender: TObject; var Key: Char'; Units: ''),
    (Event: 'OnMouseUp'; Params: 'Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer';
      Units: 'Vcl.Controls|Controls|System.UITypes;System.Classes|Classes'),
    (Event: 'OnMouseMove'; Params: 'Sender: TObject; Shift: TShiftState; X, Y: Integer'; Units: 'System.Classes|Classes'),
    (Event: 'OnMouseEnter'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'OnDblClick'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'OnEndDrag'; Params: 'Sender, Target: TObject; X, Y: Integer'; Units: ''),
    (Event: 'OnCellClick'; Params: 'Sender: TcxCustomGridTableView; ACellViewInfo: TcxGridTableDataCellViewInfo; ' +
      'AButton: TMouseButton; AShift: TShiftState; var AHandled: Boolean';
      Units: 'cxGridCustomTableView;Vcl.Controls|Controls|System.UITypes;System.Classes|Classes'),
    (Event: 'OnSelectionChanged'; Params: 'Sender: TcxCustomGridTableView'; Units: 'cxGridCustomTableView'),
    (Event: 'OnFocusedItemChanged'; Params: 'Sender: TcxCustomGridTableView; APrevFocusedItem, ' +
      'AFocusedItem: TcxCustomGridTableItem'; Units: 'cxGridCustomTableView'),
    (Event: 'OnColumnSizeChanged'; Params: 'Sender: TcxGridTableView; AColumn: TcxGridColumn'; Units: 'cxGridTableView'),
    (Event: 'OnColumnPosChanged'; Params: 'Sender: TcxGridTableView; AColumn: TcxGridColumn'; Units: 'cxGridTableView'),
    (Event: 'OnColumnHeaderClick'; Params: 'Sender: TcxGridTableView; AColumn: TcxGridColumn'; Units: 'cxGridTableView'),
    (Event: 'OnInitEdit'; Params: 'Sender: TcxCustomGridTableView; AItem: TcxCustomGridTableItem; AEdit: TcxCustomEdit';
      Units: 'cxGridCustomTableView;cxEdit'),
    (Event: 'OnCanFocusRecord'; Params: 'Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord; var AAllow: Boolean';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnCanSelectRecord'; Params: 'Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord; var AAllow: Boolean';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnCustomDrawGroupCell'; Params: 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; ' +
      'AViewInfo: TcxGridTableCellViewInfo; var ADone: Boolean'; Units: 'cxGridCustomTableView;cxGraphics'),
    (Event: 'OnCustomDrawColumnHeader'; Params: 'Sender: TcxGridTableView; ACanvas: TcxCanvas; ' +
      'AViewInfo: TcxGridColumnHeaderViewInfo; var ADone: Boolean'; Units: 'cxGridTableView;cxGraphics'),
    (Event: 'OnEditValueChanged'; Params: 'Sender: TcxCustomGridTableView; AItem: TcxCustomGridTableItem';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnEditChanged'; Params: 'Sender: TcxCustomGridTableView; AItem: TcxCustomGridTableItem';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnEditing'; Params: 'Sender: TcxCustomGridTableView; AItem: TcxCustomGridTableItem; var AAllow: Boolean';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnFilterCustomization'; Params: 'Sender: TcxCustomGridTableView; var ADone: Boolean';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnGetStoredProperties'; Params: 'Sender: TcxCustomGridView; AProperties: TStrings';
      Units: 'cxGridCustomView;System.Classes|Classes'),
    (Event: 'OnGetStoredPropertyValue'; Params: 'Sender: TcxCustomGridView; const AName: string; var AValue: Variant';
      Units: 'cxGridCustomView'),
    (Event: 'OnSetStoredPropertyValue'; Params: 'Sender: TcxCustomGridView; const AName: string; const AValue: Variant';
      Units: 'cxGridCustomView'));

/// <summary>The entry of FR_VIEW_EVENTS for an event.</summary>
/// <param name="pEvent">Event name (case-insensitive).</param>
/// <param name="pType">Receives the entry.</param>
/// <returns>False for an event DL does not read or write.</returns>
function FindViewEventType(const pEvent: string; out pType: TFrViewEventType): Boolean;

/// <summary>The parameter names of an event's parameter list.</summary>
/// <param name="pParams">The list without parentheses, e.g. `Sender: TObject; var AText: string`.</param>
/// <returns>The names in order.</returns>
function EventParamNames(const pParams: string): TArray<string>;

/// <summary>True when the repository has the table DL_GRID_VIEW_EVENTS (schema 11).</summary>
/// <param name="pConn">An open repository connection.</param>
/// <returns>False for an older schema: `repo migrate --apply` makes the table.</returns>
function HasViewEvents(pConn: TFDConnection): Boolean;

/// <summary>The stored view events of one view, or of every view.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pFormName">FORM_NAME (case-insensitive); '' = every form.</param>
/// <param name="pViewName">VIEW_NAME (case-insensitive); '' = every view.</param>
/// <returns>The rows by form, view and event; nil for a repository below schema 11.</returns>
function LoadViewEvents(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrViewEvent>;

/// <summary>Writes one row: inserts it or replaces the one of the same form, view and event.</summary>
/// <param name="pConn">An open, writable repository connection.</param>
/// <param name="pEvent">The row.</param>
/// <exception cref="EGridViewEventError">The repository is below schema 11.</exception>
procedure SaveViewEvent(pConn: TFDConnection; const pEvent: TFrViewEvent);

/// <summary>Deletes the row of one form, view and event; nothing happens when there is none.</summary>
/// <param name="pConn">An open, writable repository connection.</param>
/// <param name="pEvent">FormName, ViewName and Event name the row.</param>
procedure DeleteViewEvent(pConn: TFDConnection; const pEvent: TFrViewEvent);

/// <summary>The changes that bring the stored events of one view in line with the read ones.</summary>
/// <param name="pRead">The events of the view whose code was read.</param>
/// <param name="pAssigned">The names of all events the DFM assigns in the view: a stored one among them whose code could not be
/// read is neither changed nor deleted.</param>
/// <param name="pStored">The stored rows of the view.</param>
/// <returns>Inserts and cell updates in the order of pRead, then the deletes in the order of pStored.</returns>
function DiffViewEvents(const pRead: TArray<TFrViewEvent>; const pAssigned: TArray<string>;
  const pStored: TArray<TFrViewEvent>): TArray<TFrViewEventChange>;

/// <summary>Writes one change; an update replaces its one cell of the stored row.</summary>
/// <param name="pConn">An open, writable repository connection; the caller owns the transaction.</param>
/// <param name="pChange">A change of DiffViewEvents.</param>
/// <exception cref="EGridViewEventError">The repository is below schema 11.</exception>
procedure ApplyViewEventChange(pConn: TFDConnection; const pChange: TFrViewEventChange);

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- REVIEWED 2026-12-15 TT-DFM-EVENTS: the schema gate belongs to the unit that owns the schema numbers

const
  SQL_LOAD = 'SELECT "FORM_NAME", "VIEW_NAME", "EVENT_NAME", "TABLE_NAME", "EVENT_CODE", "FORM_NAMES" ' +
    'FROM "DL_GRID_VIEW_EVENTS" WHERE (:F = '''' OR UPPER("FORM_NAME") = UPPER(:F)) AND (:V = '''' OR UPPER("VIEW_NAME") = UPPER(:V)) ' +
    'ORDER BY "FORM_NAME", "VIEW_NAME", "EVENT_NAME"';
  SQL_DELETE = 'DELETE FROM "DL_GRID_VIEW_EVENTS" WHERE UPPER("FORM_NAME") = UPPER(:F) AND UPPER("VIEW_NAME") = UPPER(:V) ' +
    'AND UPPER("EVENT_NAME") = UPPER(:E)';
  SQL_INSERT = 'INSERT INTO "DL_GRID_VIEW_EVENTS" ("FORM_NAME", "VIEW_NAME", "EVENT_NAME", "TABLE_NAME", "EVENT_CODE", ' +
    '"FORM_NAMES") VALUES (:F, :V, :E, NULLIF(:T, ''''), :C, NULLIF(:N, ''''))';
  MSG_SCHEMA = 'the repository is at schema %d; grid view events need schema %d: run repo migrate --apply';
  { the fields of SQL_LOAD }
  COL_FORM = 0;
  COL_VIEW = 1;
  COL_EVENT = 2;
  COL_TABLE = 3;
  COL_CODE = 4;
  COL_NAMES = 5;
  PAT_PARAM_MODE = '^\s*(?:const|var|out)\s+';
  KEY_SEPARATOR = '|';
  NAME_TABLE = 'TABLE_NAME';

type
  { the cells of a row that are compared }
  TViewEventCell = (vecTable, vecCode, vecNames);
  TViewEventCells = array[TViewEventCell] of string;

const
  CELL_NAMES: TViewEventCells = (NAME_TABLE, REPO_COL_EVENT_CODE, REPO_COL_FORM_NAMES);

function FindViewEventType(const pEvent: string; out pType: TFrViewEventType): Boolean;
var
  VType: TFrViewEventType;
begin
  pType := Default(TFrViewEventType);
  Result := False;
  for VType in FR_VIEW_EVENTS do
    if SameText(VType.Event, pEvent) then
    begin
      pType := VType;
      Exit(True);
    end;
end;

function EventParamNames(const pParams: string): TArray<string>;
var
  VGroup, VName: string;
begin
  Result := nil;
  for VGroup in pParams.Split([';']) do
    for VName in TRegEx.Replace(VGroup.Split([':'])[0], PAT_PARAM_MODE, '', [roIgnoreCase]).Split([',']) do
      Result := Result + [Trim(VName)];
end;

function HasViewEvents(pConn: TFDConnection): Boolean;
begin
  Result := RepoSchemaVersion(pConn) >= REPO_SCHEMA_VERSION_VIEW_EVENTS;
end;

function LoadViewEvents(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrViewEvent>;
var
  VQuery: TFDQuery;
  VEvent: TFrViewEvent;
begin
  Result := nil;
  if not HasViewEvents(pConn) then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.Open(SQL_LOAD, [pFormName, pViewName]);
    while not VQuery.Eof do
    begin
      VEvent.FormName := VQuery.Fields[COL_FORM].AsString;
      VEvent.ViewName := VQuery.Fields[COL_VIEW].AsString;
      VEvent.Event := VQuery.Fields[COL_EVENT].AsString;
      VEvent.TableName := VQuery.Fields[COL_TABLE].AsString;
      VEvent.Code := VQuery.Fields[COL_CODE].AsString;
      VEvent.Names := VQuery.Fields[COL_NAMES].AsString;
      Result := Result + [VEvent];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure DeleteViewEvent(pConn: TFDConnection; const pEvent: TFrViewEvent);
begin
  pConn.ExecSQL(SQL_DELETE, [pEvent.FormName, pEvent.ViewName, pEvent.Event]);
end;

procedure SaveViewEvent(pConn: TFDConnection; const pEvent: TFrViewEvent);
begin
  if not HasViewEvents(pConn) then
    raise EGridViewEventError.CreateFmt(MSG_SCHEMA, [RepoSchemaVersion(pConn), REPO_SCHEMA_VERSION_VIEW_EVENTS]);
  DeleteViewEvent(pConn, pEvent);
  pConn.ExecSQL(SQL_INSERT, [pEvent.FormName, pEvent.ViewName, pEvent.Event, pEvent.TableName, pEvent.Code, pEvent.Names],
    [ftWideString, ftWideString, ftWideString, ftWideString, ftWideMemo, ftWideMemo]);
end;

function TFrViewEventChange.Key: string;
begin
  Result := Row.FormName + KEY_SEPARATOR + Row.ViewName + KEY_SEPARATOR + Row.Event;
end;

{ The values of CELL_NAMES. }
function CellValues(const pEvent: TFrViewEvent): TViewEventCells;
begin
  Result[vecTable] := pEvent.TableName;
  Result[vecCode] := pEvent.Code;
  Result[vecNames] := pEvent.Names;
end;

{ `NAME=value; ...` of the cells that are not empty. }
function RowText(const pEvent: TFrViewEvent): string;
var
  VCell: TViewEventCell;
  VValues: TViewEventCells;
begin
  Result := '';
  VValues := CellValues(pEvent);
  for VCell := Low(TViewEventCell) to High(TViewEventCell) do
    if VValues[VCell] <> '' then
      Result := Result + (if Result = '' then '' else '; ') + CELL_NAMES[VCell] + '=' + VValues[VCell];
end;

function IndexOfEvent(const pEvents: TArray<TFrViewEvent>; const pEvent: string): Integer;
begin
  for Result := 0 to High(pEvents) do
    if SameText(pEvents[Result].Event, pEvent) then
      Exit;
  Result := -1;
end;

function DiffViewEvents(const pRead: TArray<TFrViewEvent>; const pAssigned: TArray<string>;
  const pStored: TArray<TFrViewEvent>): TArray<TFrViewEventChange>;
var
  VRow: TFrViewEvent;
  VChange: TFrViewEventChange;
  VNew, VOld: TViewEventCells;
  VCell: TViewEventCell;
  VFound: Integer;
begin
  Result := nil;
  for VRow in pRead do
  begin
    VChange := Default(TFrViewEventChange);
    VChange.Row := VRow;
    VFound := IndexOfEvent(pStored, VRow.Event);
    if VFound < 0 then
    begin
      VChange.Op := fcoInsert;
      VChange.NewValue := RowText(VRow);
      Result := Result + [VChange];
      Continue;
    end;
    VChange.Op := fcoUpdate;
    VNew := CellValues(VRow);
    VOld := CellValues(pStored[VFound]);
    for VCell := Low(TViewEventCell) to High(TViewEventCell) do
      if VNew[VCell] <> VOld[VCell] then
      begin
        VChange.Prop := CELL_NAMES[VCell];
        VChange.OldValue := VOld[VCell];
        VChange.NewValue := VNew[VCell];
        Result := Result + [VChange];
      end;
  end;
  for VRow in pStored do
    if not MatchText(VRow.Event, pAssigned) then
    begin
      VChange := Default(TFrViewEventChange);
      VChange.Op := fcoDelete;
      VChange.Row := VRow;
      VChange.OldValue := RowText(VRow);
      Result := Result + [VChange];
    end;
end;

procedure ApplyViewEventChange(pConn: TFDConnection; const pChange: TFrViewEventChange);
var
  VRow: TFrViewEvent;
  VStored: TArray<TFrViewEvent>;
  VFound: Integer;
begin
  if pChange.Op = fcoDelete then
  begin
    DeleteViewEvent(pConn, pChange.Row);
    Exit;
  end;
  VRow := pChange.Row;
  if pChange.Op = fcoUpdate then
  begin
    VStored := LoadViewEvents(pConn, VRow.FormName, VRow.ViewName);
    VFound := IndexOfEvent(VStored, VRow.Event);
    if VFound >= 0 then
      VRow := VStored[VFound];
    if pChange.Prop = NAME_TABLE then
      VRow.TableName := pChange.NewValue
    else if pChange.Prop = REPO_COL_EVENT_CODE then
      VRow.Code := pChange.NewValue
    else
      VRow.Names := pChange.NewValue;
  end;
  SaveViewEvent(pConn, VRow);
end;

end.
