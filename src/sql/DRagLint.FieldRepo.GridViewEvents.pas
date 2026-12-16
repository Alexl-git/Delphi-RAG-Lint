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
  FireDAC.Comp.Client;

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

const
  /// <summary>The view events read and written, most used first: those assigned on two or more forms of the ORM3 CLIENT
  /// (2026-12-15: OnCustomDrawCell 11 forms, the others 2 or 3).</summary>
  FR_VIEW_EVENTS: array[0..7] of TFrViewEventType = (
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
      'AItem: TcxCustomGridTableItem; var AText: string'; Units: 'cxGridCustomTableView'));

/// <summary>The entry of FR_VIEW_EVENTS for an event.</summary>
/// <param name="pEvent">Event name (case-insensitive).</param>
/// <param name="pType">Receives the entry.</param>
/// <returns>False for an event DL does not read or write.</returns>
function FindViewEventType(const pEvent: string; out pType: TFrViewEventType): Boolean;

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

implementation

uses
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

end.
