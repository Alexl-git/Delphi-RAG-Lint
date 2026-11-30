unit DRagLint.FieldRepo.GridModel;

{ drag-lint 1.60 -- lane FRAME: the repository model of grid columns and of unbound column entries (PLAN-160 items 5
  and 6; owner defaults Q160-3 A and Q160-6 A). FROZEN CONTRACT for lanes FR-READ (repo read-grid) and FR-WRITE
  (repo write-grid); a change goes through C:\TEMP\claude\lanes\v160\REQUESTS.md to FRAME.

  Storage (repository schema 6, DRagLint.FieldRepo.Schema):
  * a grid column = one DL_GRID_COLUMNS row (FORM_NAME, VIEW_NAME, COLUMN_NAME), schema 6 adds VIEW_CLASS, CAPTION,
    WIDTH and EVENT_NAMES to the schema-5 columns;
  * an unbound entry = one DL_FIELDS_INFO row of FIELD_KIND 10 (frkGraphical: a grid column with no data field) on
    its table, reusable by every grid of that table (Q160-6 A); schema 6 adds UNBOUND_KIND ('graphic' / 'text';
    NULL on a FIELD_KIND 10 row reads as 'graphic'). Caption = DISPLAY_LABEL, width = DISPLAY_WIDTH, code =
    GRID_DISPLAYTEXT_BODY / GRID_DRAWCELL_BODY.
  * repository order = DL_GRID_COLUMNS.COLUMN_INDEX for a view the repository holds, else the rowid order of the
    table's DL_FIELDS_INFO rows; columns the target lacks are appended.

  The connection functions are the FRAME commit-2 deliverable; the names, the records and the value encodings below
  do not change. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Kinds;

type
  /// <summary>Raised by the grid model: a repository below schema 6, a malformed EVENT_NAMES cell, an unknown
  /// VIEW_CLASS or UNBOUND_KIND text, or a call of a function this build does not implement yet.</summary>
  EFrGridModelError = class(Exception);

  /// <summary>The grid view classes of the 1.60 slice (Q160-3 A). Banded and layout views arrive in 1.61.</summary>
  /// <remarks>Stored in DL_GRID_COLUMNS.VIEW_CLASS as the Delphi class name (FrViewClassName).</remarks>
  TFrGridViewClass = (fgvCxGridDBTableView, fgvDBGrid);

  /// <summary>The kind of an unbound column entry (Q160-6 A); fukNone marks a column bound to a data field.</summary>
  /// <remarks>Stored in DL_FIELDS_INFO.UNBOUND_KIND as 'graphic' / 'text' (FrUnboundKindName); fukNone is never
  /// stored.</remarks>
  TFrUnboundKind = (fukNone, fukGraphic, fukText);

  /// <summary>One event of a grid column: the event property and the NAME of its handler (Q160-3 A: names only,
  /// the code bodies are 1.61).</summary>
  TFrColumnEvent = record
    /// <summary>The event property as the DFM names it, e.g. OnGetDisplayText.</summary>
    Event: string;
    /// <summary>The handler method name the DFM assigns, e.g. tvOrdersSTATUSGetDisplayText.</summary>
    Handler: string;
  end;

  /// <summary>One grid column as the repository keeps it: the schema-5 row (Column) plus the schema-6 cells.</summary>
  /// <remarks>A value type: no ownership, no connection. For a TDBGrid column Column.ViewName is the grid's
  /// component name and Column.ColumnName is 'Columns[i]' (a TColumn has no component name); Column.PropertiesClassName
  /// and Column.Properties stay ''. An unbound column has Column.FieldName = the EntryName of its unbound entry and
  /// UnboundKind &lt;&gt; fukNone.</remarks>
  TFrGridColumnInfo = record
    /// <summary>FORM_NAME, VIEW_NAME, COLUMN_NAME, TABLE_NAME, FIELD_NAME, COLUMN_INDEX and the editor cells.</summary>
    Column: TFrGridColumn;
    /// <summary>VIEW_CLASS: the class of the view that owns the column.</summary>
    ViewClass: TFrGridViewClass;
    /// <summary>CAPTION: the column's Caption (cxGrid) or Title.Caption (TDBGrid); '' = not stated in the DFM.</summary>
    Caption: string;
    /// <summary>WIDTH: the column's Width in pixels; 0 = not stated in the DFM.</summary>
    Width: Integer;
    /// <summary>EVENT_NAMES: the column's events in DFM order.</summary>
    Events: TArray<TFrColumnEvent>;
    /// <summary>fukNone for a bound column, else the kind of the unbound entry the column shows.</summary>
    UnboundKind: TFrUnboundKind;
    /// <summary>True when the column shows an unbound entry.</summary>
    /// <returns>UnboundKind &lt;&gt; fukNone.</returns>
    function IsUnbound: Boolean;
  end;

  /// <summary>An unbound column entry of a table (Q160-6 A): a DL_FIELDS_INFO row of FIELD_KIND 10.</summary>
  /// <remarks>A value type. Key = (TableName, EntryName) = (TABLE_NAME, FIELD_NAME).</remarks>
  TFrUnboundEntry = record
    /// <summary>TABLE_NAME of the row.</summary>
    TableName: string;
    /// <summary>FIELD_NAME of the row: the entry name, unique per table among data fields and entries.</summary>
    EntryName: string;
    /// <summary>UNBOUND_KIND: fukGraphic or fukText, never fukNone.</summary>
    Kind: TFrUnboundKind;
    /// <summary>DISPLAY_LABEL: the default caption of a column made from the entry.</summary>
    Caption: string;
    /// <summary>DISPLAY_WIDTH: the default width; 0 = none.</summary>
    Width: Integer;
    /// <summary>GRID_DISPLAYTEXT_BODY: the OnGetDisplayText code ('' = none); a text entry usually has it.</summary>
    DisplayTextBody: string;
    /// <summary>GRID_DRAWCELL_BODY: the OnCustomDrawCell code ('' = none); a graphic entry usually has it.</summary>
    DrawCellBody: string;
  end;

/// <summary>The Delphi class name stored in VIEW_CLASS.</summary>
/// <param name="pClass">The view class.</param>
/// <returns>'TcxGridDBTableView' or 'TDBGrid'.</returns>
function FrViewClassName(pClass: TFrGridViewClass): string;

/// <summary>Maps a VIEW_CLASS text (or a DFM class name) to its view class.</summary>
/// <param name="pName">The class name; compared case-insensitively.</param>
/// <param name="pClass">The view class when the result is True; fgvCxGridDBTableView otherwise.</param>
/// <returns>True for TcxGridDBTableView and TDBGrid; False for any other text (a view outside the 1.60 slice).</returns>
function FrViewClassFromName(const pName: string; out pClass: TFrGridViewClass): Boolean;

/// <summary>The text stored in UNBOUND_KIND and printed in the CLI JSON.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>'graphic', 'text', or '' for fukNone.</returns>
function FrUnboundKindName(pKind: TFrUnboundKind): string;

/// <summary>Maps an UNBOUND_KIND cell to its kind.</summary>
/// <param name="pText">The cell text; '' (a NULL cell) reads as fukGraphic, the kind every pre-schema-6
/// FIELD_KIND 10 row has.</param>
/// <returns>fukGraphic for '' and 'graphic', fukText for 'text' (case-insensitive).</returns>
/// <exception cref="EFrGridModelError">Any other text.</exception>
function FrUnboundKindFromName(const pText: string): TFrUnboundKind;

/// <summary>Encodes column events for EVENT_NAMES.</summary>
/// <param name="pEvents">The events in DFM order.</param>
/// <returns>One `Event=Handler` line per event, CRLF between lines, none after the last; '' for none.</returns>
/// <exception cref="EFrGridModelError">An event or handler that is empty or holds '=', a CR or a LF.</exception>
function EncodeColumnEvents(const pEvents: TArray<TFrColumnEvent>): string;

/// <summary>Decodes an EVENT_NAMES cell (the inverse of EncodeColumnEvents; LF alone is accepted as a line break,
/// blank lines are skipped).</summary>
/// <param name="pText">The cell text; '' gives no events.</param>
/// <returns>The events in stored order.</returns>
/// <exception cref="EFrGridModelError">A non-blank line without exactly one '=' or with an empty side.</exception>
function DecodeColumnEvents(const pText: string): TArray<TFrColumnEvent>;

/// <summary>The grid columns the repository holds for one form.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pFormName">FORM_NAME (the DFM root object name); compared case-insensitively.</param>
/// <param name="pViewName">VIEW_NAME; '' = every view of the form.</param>
/// <returns>The columns ordered by VIEW_NAME, then COLUMN_INDEX; empty when there is none.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 6 (message says: run repo migrate --apply).</exception>
function LoadGridColumns(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridColumnInfo>;

/// <summary>Replaces the DL_GRID_COLUMNS rows of one view with pColumns.</summary>
/// <param name="pConn">An open repository connection; the caller owns the transaction.</param>
/// <param name="pFormName">FORM_NAME of every row.</param>
/// <param name="pViewName">VIEW_NAME of every row.</param>
/// <param name="pColumns">The view's columns; their FormName / ViewName must equal the two names; COLUMN_INDEX is
/// written as given.</param>
/// <exception cref="EFrGridModelError">Schema below 6, a column of another form or view, or two columns with the
/// same COLUMN_NAME.</exception>
/// <remarks>Rows of other views are not touched. An empty pColumns deletes the view's rows.</remarks>
procedure SaveGridView(pConn: TFDConnection; const pFormName, pViewName: string;
  const pColumns: TArray<TFrGridColumnInfo>);

/// <summary>The unbound entries of one table in repository (rowid) order.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pTableName">TABLE_NAME; compared case-insensitively.</param>
/// <returns>Every FIELD_KIND 10 row of the table; empty when there is none.</returns>
/// <exception cref="EFrGridModelError">Schema below 6, or an UNBOUND_KIND cell FrUnboundKindFromName rejects.</exception>
function LoadUnboundEntries(pConn: TFDConnection; const pTableName: string): TArray<TFrUnboundEntry>;

/// <summary>Inserts an unbound entry, or updates the one with the same key.</summary>
/// <param name="pConn">An open repository connection; the caller owns the transaction.</param>
/// <param name="pEntry">The entry; Kind must not be fukNone.</param>
/// <exception cref="EFrGridModelError">Schema below 6, Kind = fukNone, or a DATA field row (FIELD_KIND other than
/// 10) with the same key exists.</exception>
/// <remarks>An update writes only the cells of TFrUnboundEntry; every other cell of the row is kept. An insert
/// appends the row (repository order = rowid order).</remarks>
procedure SaveUnboundEntry(pConn: TFDConnection; const pEntry: TFrUnboundEntry);

implementation

const
  NOT_YET = '%s: not implemented in this build (1.60 FRAME scaffold; FRAME commit 2 delivers it)';

function TFrGridColumnInfo.IsUnbound: Boolean;
begin
  Result := UnboundKind <> fukNone;
end;

function FrViewClassName(pClass: TFrGridViewClass): string;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['FrViewClassName']);
end;

function FrViewClassFromName(const pName: string; out pClass: TFrGridViewClass): Boolean;
begin
  pClass := fgvCxGridDBTableView;
  raise EFrGridModelError.CreateFmt(NOT_YET, ['FrViewClassFromName']);
end;

function FrUnboundKindName(pKind: TFrUnboundKind): string;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['FrUnboundKindName']);
end;

function FrUnboundKindFromName(const pText: string): TFrUnboundKind;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['FrUnboundKindFromName']);
end;

function EncodeColumnEvents(const pEvents: TArray<TFrColumnEvent>): string;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['EncodeColumnEvents']);
end;

function DecodeColumnEvents(const pText: string): TArray<TFrColumnEvent>;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['DecodeColumnEvents']);
end;

function LoadGridColumns(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridColumnInfo>;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['LoadGridColumns']);
end;

procedure SaveGridView(pConn: TFDConnection; const pFormName, pViewName: string;
  const pColumns: TArray<TFrGridColumnInfo>);
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['SaveGridView']);
end;

function LoadUnboundEntries(pConn: TFDConnection; const pTableName: string): TArray<TFrUnboundEntry>;
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['LoadUnboundEntries']);
end;

procedure SaveUnboundEntry(pConn: TFDConnection; const pEntry: TFrUnboundEntry);
begin
  raise EFrGridModelError.CreateFmt(NOT_YET, ['SaveUnboundEntry']);
end;

end.
