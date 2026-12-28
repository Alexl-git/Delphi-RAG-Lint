unit DRagLint.FieldRepo.GridColumnEvents;

{ drag-lint 1.71 -- lane TTCOLEVENTS (TABLETOOLS PLAN.md section 5, the column half of the slice-2 grid event survey): the events
  of a grid COLUMN that the field repository keeps in DL_LAYOUT_EVENTS, one row per table, field, layout and event (the primary
  key of the table). A TcxGridDBTableView column keeps OnGetDisplayText / OnCustomDrawCell in its field row
  (GRID_DISPLAYTEXT_BODY / GRID_DRAWCELL_BODY) and every other event here, layout DBTable; a banded column (DBBanded) and a
  layout view item (DBLayout) keep every event here. The code is the body as `repo read-dfm` reads a field event: a field
  macro (the field name in double braces) for each field component of the view's dataset, so `repo gen-events` writes it
  back into any form.

  Readers: DRagLint.FieldRepo.DfmReadPlan (`repo read-dfm`; `repo read-grid` takes its changes). Writer of the handlers:
  DRagLint.FieldRepo.EventGen. Tests: tests\dltester\areas\v171ttcolevents. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridViewEvents;

const
  /// <summary>DL_LAYOUT_EVENTS.LAYOUT_TYPE of a column of a TcxGridDBTableView (an FDGridProvider TFDGPGridTableView too).</summary>
  FR_COLUMN_LAYOUT_TABLE = 'DBTable';
  /// <summary>DL_LAYOUT_EVENTS.LAYOUT_TYPE of a column of a TcxGridDBBandedTableView.</summary>
  FR_COLUMN_LAYOUT_BANDED = 'DBBanded';
  /// <summary>DL_LAYOUT_EVENTS.LAYOUT_TYPE of an item of a TcxGridDBLayoutView.</summary>
  FR_COLUMN_LAYOUT_LAYOUT = 'DBLayout';

  /// <summary>The column events DL reads, stores and writes: every On* property of a TcxGrid*Column or TcxGridDBLayoutViewItem
  /// object, Properties.On* (the in-place editor's) included, that a form of the Micronite (M2022) or the ORM3 CLIENT project
  /// assigns (survey 2026-12-18, TABLETOOLS PLAN.md section 5). Parameters as the DevExpress / VCL event type declares them
  /// (library index Win64-D13); Units as TFrViewEventType.Units.</summary>
  FR_COLUMN_EVENTS: array[0..13] of TFrViewEventType = (
    (Event: 'OnGetDisplayText'; Params: 'Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnCustomDrawCell'; Params: 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; ' +
      'AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean'; Units: 'cxGridCustomTableView;cxGraphics'),
    (Event: 'OnGetDataText'; Params: 'Sender: TcxCustomGridTableItem; ARecordIndex: Integer; var AText: string';
      Units: 'cxGridCustomTableView'),
    (Event: 'OnGetProperties'; Params: 'Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; ' +
      'var AProperties: TcxCustomEditProperties'; Units: 'cxGridCustomTableView;cxEdit'),
    (Event: 'OnGetCellHint'; Params: 'Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; ' +
      'ACellViewInfo: TcxGridTableDataCellViewInfo; const AMousePos: TPoint; var AHintText: TCaption; ' +
      'var AIsHintMultiLine: Boolean; var AHintTextRect: TRect';
      Units: 'cxGridCustomTableView;System.Types|Types|Winapi.Windows|Windows;Vcl.Controls|Controls'),
    (Event: 'OnCustomDrawHeader'; Params: 'Sender: TcxGridTableView; ACanvas: TcxCanvas; ' +
      'AViewInfo: TcxGridColumnHeaderViewInfo; var ADone: Boolean'; Units: 'cxGridTableView;cxGraphics'),
    (Event: 'OnCustomDrawGroupSummaryCell'; Params: 'Sender: TObject; ACanvas: TcxCanvas; ARow: TcxGridGroupRow; ' +
      'AColumn: TcxGridColumn; ASummaryItem: TcxDataSummaryItem; AViewInfo: TcxCustomGridViewCellViewInfo; var ADone: Boolean';
      Units: 'cxGridTableView;cxGraphics;cxCustomData;cxGridCustomView'),
    (Event: 'Properties.OnButtonClick'; Params: 'Sender: TObject; AButtonIndex: Integer'; Units: ''),
    (Event: 'Properties.OnValidate'; Params: 'Sender: TObject; var DisplayValue: TcxEditValue; var ErrorText: TCaption; ' +
      'var Error: Boolean'; Units: 'cxEdit;Vcl.Controls|Controls'),
    (Event: 'Properties.OnChange'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'Properties.OnEditValueChanged'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'Properties.OnCloseUp'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'Properties.OnPopup'; Params: 'Sender: TObject'; Units: ''),
    (Event: 'Properties.OnInitPopup'; Params: 'Sender: TObject'; Units: ''));

type
  /// <summary>One DL_LAYOUT_EVENTS row a reader found, with the column it came from.</summary>
  TFrLayoutEvent = record
    /// <summary>TABLE_NAME, FIELD_NAME, LAYOUT_TYPE and EVENT_NAME: the key.</summary>
    TableName: string;
    FieldName: string;
    Layout: string;
    Event: string;
    /// <summary>EVENT_CODE: the handler body with {{FIELD}} macros.</summary>
    Code: string;
    /// <summary>Where it was read (not stored): the view and the column component.</summary>
    ViewName: string;
    ColumnName: string;
  end;

  /// <summary>One change of DL_LAYOUT_EVENTS a form read plans; `repo read-dfm` and `repo read-grid` share it.</summary>
  TFrLayoutEventChange = record
    /// <summary>Insert (a new row) or update (EVENT_CODE). A read never deletes a row: another form may assign the event.</summary>
    Op: TFrChangeOp;
    /// <summary>The read row.</summary>
    Row: TFrLayoutEvent;
    /// <summary>What the change set shows: the stored and the read code (an insert: '' and `EVENT_CODE=code`).</summary>
    OldValue: string;
    NewValue: string;
    /// <summary>The key of the row in a change target.</summary>
    /// <returns>`TABLE|FIELD|LAYOUT|EVENT`.</returns>
    function Key: string;
  end;

/// <summary>The column event DL knows by the property path the DFM names it by.</summary>
/// <param name="pEvent">OnGetDataText, Properties.OnButtonClick, ... (case-insensitive).</param>
/// <param name="pType">Receives the entry of FR_COLUMN_EVENTS; empty when there is none.</param>
/// <returns>True when pEvent is in FR_COLUMN_EVENTS.</returns>
function FindColumnEventType(const pEvent: string; out pType: TFrViewEventType): Boolean;

/// <summary>The DL_LAYOUT_EVENTS.LAYOUT_TYPE of the columns of a view class.</summary>
/// <param name="pClass">The view class a grid read found.</param>
/// <returns>FR_COLUMN_LAYOUT_TABLE, FR_COLUMN_LAYOUT_BANDED or FR_COLUMN_LAYOUT_LAYOUT; '' for a TDBGrid (no column
/// events).</returns>
function ColumnEventLayout(pClass: TFrGridViewClass): string;

/// <summary>True when the event of a column of this layout is stored in DL_LAYOUT_EVENTS: every known column event of a banded
/// or layout view; of a table view every one but OnGetDisplayText and OnCustomDrawCell (they are field-row columns).</summary>
/// <param name="pLayout">FR_COLUMN_LAYOUT_TABLE, FR_COLUMN_LAYOUT_BANDED or FR_COLUMN_LAYOUT_LAYOUT.</param>
/// <param name="pEvent">The event as the DFM names it.</param>
/// <returns>False for an event that is not in FR_COLUMN_EVENTS.</returns>
function IsLayoutColumnEvent(const pLayout, pEvent: string): Boolean;

/// <summary>The changes that bring DL_LAYOUT_EVENTS to the rows read.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pRead">The rows; a key twice is planned once (the caller keeps one row per key).</param>
/// <returns>An insert per row with no stored row, an update per row whose stored EVENT_CODE differs; nothing for an equal row.</returns>
function PlanLayoutEvents(pConn: TFDConnection; const pRead: TArray<TFrLayoutEvent>): TArray<TFrLayoutEventChange>;

/// <summary>Writes one change: an insert adds the row, an update sets its EVENT_CODE (a row deleted since the plan is added).</summary>
/// <param name="pConn">An open repository connection inside the caller's transaction.</param>
/// <param name="pChange">A change of PlanLayoutEvents.</param>
procedure ApplyLayoutEventChange(pConn: TFDConnection; const pChange: TFrLayoutEventChange);

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.Schema;  // dl:unit DRagLint.FieldRepo.Schema accepted -- REVIEWED 2026-12-18 TTCOLEVENTS: REPO_COL_EVENT_CODE names the column the change set shows

const
  SQL_CODE = 'SELECT "EVENT_CODE" FROM "DL_LAYOUT_EVENTS" WHERE UPPER("TABLE_NAME") = UPPER(:T) AND ' +
    'UPPER("FIELD_NAME") = UPPER(:F) AND UPPER("LAYOUT_TYPE") = UPPER(:L) AND UPPER("EVENT_NAME") = UPPER(:E)';
  SQL_DELETE = 'DELETE FROM "DL_LAYOUT_EVENTS" WHERE UPPER("TABLE_NAME") = UPPER(:T) AND UPPER("FIELD_NAME") = UPPER(:F) ' +
    'AND UPPER("LAYOUT_TYPE") = UPPER(:L) AND UPPER("EVENT_NAME") = UPPER(:E)';
  SQL_INSERT = 'INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") ' +
    'VALUES (:T, :F, :L, :E, :C)';
  KEY_SEPARATOR = '|';
  { the two events a table-view column keeps in its field row }
  FIELD_ROW_EVENTS: array[0..1] of string = ('OnGetDisplayText', 'OnCustomDrawCell');
  LAYOUTS: array[TFrGridViewClass] of string = (FR_COLUMN_LAYOUT_TABLE, '', FR_COLUMN_LAYOUT_BANDED, FR_COLUMN_LAYOUT_LAYOUT);

function ColumnEventLayout(pClass: TFrGridViewClass): string;
begin
  Result := LAYOUTS[pClass];
end;

function FindColumnEventType(const pEvent: string; out pType: TFrViewEventType): Boolean;
var
  VType: TFrViewEventType;
begin
  pType := Default(TFrViewEventType);
  for VType in FR_COLUMN_EVENTS do
    if SameText(VType.Event, pEvent) then
    begin
      pType := VType;
      Exit(True);
    end;
  Result := False;
end;

function IsLayoutColumnEvent(const pLayout, pEvent: string): Boolean;
var
  VType: TFrViewEventType;
begin
  Result := FindColumnEventType(pEvent, VType)
    and not (SameText(pLayout, FR_COLUMN_LAYOUT_TABLE) and MatchText(pEvent, FIELD_ROW_EVENTS));
end;

function TFrLayoutEventChange.Key: string;
begin
  Result := string.Join(KEY_SEPARATOR, [Row.TableName, Row.FieldName, Row.Layout, Row.Event]);
end;

{ The stored EVENT_CODE of the row of pRow's key; False = no row. }
function StoredCode(pConn: TFDConnection; const pRow: TFrLayoutEvent; out pCode: string): Boolean;
var
  VQuery: TFDQuery;
begin
  pCode := '';
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    OpenWide(VQuery, SQL_CODE, [pRow.TableName, pRow.FieldName, pRow.Layout, pRow.Event]);
    Result := not VQuery.Eof;
    if Result then
      pCode := VQuery.Fields[0].AsString;
  finally
    VQuery.Free;
  end;
end;

function PlanLayoutEvents(pConn: TFDConnection; const pRead: TArray<TFrLayoutEvent>): TArray<TFrLayoutEventChange>;
var
  VRow: TFrLayoutEvent;
  VChange: TFrLayoutEventChange;
  VStored: string;
begin
  Result := nil;
  for VRow in pRead do
  begin
    VChange := Default(TFrLayoutEventChange);
    VChange.Row := VRow;
    if not StoredCode(pConn, VRow, VStored) then
    begin
      VChange.Op := fcoInsert;
      VChange.NewValue := REPO_COL_EVENT_CODE + '=' + VRow.Code;
    end
    else if VStored <> VRow.Code then
    begin
      VChange.Op := fcoUpdate;
      VChange.OldValue := VStored;
      VChange.NewValue := VRow.Code;
    end
    else
      Continue;
    Result := Result + [VChange];
  end;
end;

procedure ApplyLayoutEventChange(pConn: TFDConnection; const pChange: TFrLayoutEventChange);
var
  VRow: TFrLayoutEvent;
begin
  VRow := pChange.Row;
  ExecWide(pConn, SQL_DELETE, [VRow.TableName, VRow.FieldName, VRow.Layout, VRow.Event]);
  pConn.ExecSQL(SQL_INSERT, [VRow.TableName, VRow.FieldName, VRow.Layout, VRow.Event, VRow.Code],
    [ftWideString, ftWideString, ftWideString, ftWideString, ftWideMemo]);
end;

end.
