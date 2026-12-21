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

  1.61 (lane FRAME2, schema 7, contract C:\TEMP\claude\lanes\v161\CONTRACTS-161.md section 3): banded and layout views,
  a column's placement (CONTAINER_NAME / ROW_INDEX / COL_INDEX / LAYOUT, read and written only on a schema-7 file) and the
  bands / layout groups of a view (DL_GRID_CONTAINERS). A change goes through C:\TEMP\claude\lanes\v161\REQUESTS.md to FRAME2.

  Tests: tests\fieldrepo\GridModelTests.dpr (runner tests\autotest\run_v160_FRAME_gridmodel.ps1). }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Kinds;

type
  /// <summary>Raised by the grid model: a repository below schema 6, a malformed EVENT_NAMES cell, an unknown
  /// VIEW_CLASS or UNBOUND_KIND text, or an argument the contract refuses.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.GridModel.CheckViewColumns (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.CheckViewContainers (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.ContainerKindFromName (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.DecodeColumnEvents (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.EncodeColumnEvents (DRagLint.FieldRepo.GridModel.pas) (+10 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrGridModelError = class(Exception);

  /// <summary>The grid view classes: the 1.60 slice (Q160-3 A) and, from 1.61 (schema 7, lane FR2-VIEWS), the banded and
  /// the layout view of cxGrid.</summary>
  /// <remarks>
  /// Stored in DL_GRID_COLUMNS.VIEW_CLASS as the Delphi class name (FrViewClassName). New values are appended
  /// only: arrays indexed by the type exist in GridWrite.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas) ?, declaration (DRagLint.FieldRepo.GridColumnEvents.pas) ?, DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.FieldRepo.GridColumnEvents.ColumnEventLayout (DRagLint.FieldRepo.GridColumnEvents.pas) ?, DRagLint.FieldRepo.GridModel.FrViewClassFromName (DRagLint.FieldRepo.GridModel.pas) (+6 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridViewClass = (fgvCxGridDBTableView, fgvDBGrid, fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView);

  /// <summary>The kind of a grid container (schema 7, DL_GRID_CONTAINERS.CONTAINER_KIND): a band of a banded view or a
  /// group of a layout view.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridModel.pas) ?, declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridModel.ContainerKindFromName (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridRead.NewContainer (DRagLint.FieldRepo.GridRead.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.FindContainer (DRagLint.FieldRepo.GridWrite.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrContainerKind = (fckBand, fckGroup);

  /// <summary>The kind of an unbound column entry (Q160-6 A); fukNone marks a column bound to a data field.</summary>
  /// <remarks>
  /// Stored in DL_FIELDS_INFO.UNBOUND_KIND as 'graphic' / 'text' (FrUnboundKindName); fukNone is never
  /// stored.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridModel.pas), declaration (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridModel.FrUnboundKindFromName (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.FrUnboundKindName (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridRead.UnboundKindOfEvents (DRagLint.FieldRepo.GridRead.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrUnboundKind = (fukNone, fukGraphic, fukText);

  /// <summary>One event of a grid column: the event property and the NAME of its handler (Q160-3 A: names only,
  /// the code bodies are 1.61).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridModel.pas), DRagLint.CLI.RepoGridRead.ColumnJson (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadLayoutEvents (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.GridModel.DecodeColumnEvents (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.EncodeColumnEvents (DRagLint.FieldRepo.GridModel.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridReadPlan, DRagLint.FieldRepo.GridViewEventRead, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrColumnEvent = record
    /// <summary>The event property as the DFM names it, e.g. OnGetDisplayText.</summary>
    Event: string;
    /// <summary>The handler method name the DFM assigns, e.g. tvOrdersSTATUSGetDisplayText.</summary>
    Handler: string;
  end;

  /// <summary>One grid column as the repository keeps it: the schema-5 row (Column) plus the schema-6 cells.</summary>
  /// <remarks>
  /// A value type: no ownership, no connection. For a TDBGrid column Column.ViewName is the grid's
  /// component name and Column.ColumnName is 'Columns[i]' (a TColumn has no component name); Column.PropertiesClassName
  /// and Column.Properties stay ''. An unbound column has Column.FieldName = the EntryName of its unbound entry and
  /// UnboundKind &lt;&gt; fukNone.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.GridModel.ReadColumn (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridRead.NewColumn (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddColumnInfo (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ReadCxColumns (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ReadGridColumns (DRagLint.FieldRepo.GridWrite.pas) (+29 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridReadPlan, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>CONTAINER_NAME (schema 7): the band key of a banded column (FrBandContainerName of Position.BandIndex) or
    /// the TdxLayoutGroup name of a layout item; '' = a table view / TDBGrid column (stored NULL).</summary>
    ContainerName: string;
    /// <summary>ROW_INDEX (schema 7): Position.RowIndex of a banded column. Read and written only when ContainerName is
    /// not ''; 0 when the DFM states none.</summary>
    RowIndex: Integer;
    /// <summary>COL_INDEX (schema 7): Position.ColIndex of a banded column. Read and written only when ContainerName is
    /// not ''; 0 when the DFM states none.</summary>
    ColIndex: Integer;
    /// <summary>LAYOUT (schema 7): every other placement line of the column as Name=Value lines, CRLF between lines
    /// (banded: Position.LineCount; layout: the layout item's lines); '' = none (stored NULL).</summary>
    Layout: string;
    /// <summary>fukNone for a bound column, else the kind of the unbound entry the column shows. Not a DL_GRID_COLUMNS
    /// cell: LoadGridColumns reads it from the FIELD_KIND 10 row of (TableName, FieldName); SaveGridView ignores it.</summary>
    UnboundKind: TFrUnboundKind;
    /// <summary>True when the column shows an unbound entry.</summary>
    /// <returns>UnboundKind &lt;&gt; fukNone.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoGridRead.PrintText (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.GridReadPlan.RefineColumn (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanView (DRagLint.FieldRepo.GridReadPlan.pas)</para>
    /// <para>Returns: UnboundKind &lt;&gt; fukNone</para>
    /// <para>Reads: UnboundKind</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsUnbound: Boolean;
  end;

  /// <summary>One band of a banded view or one group of a layout view: a DL_GRID_CONTAINERS row (schema 7).</summary>
  /// <remarks>
  /// A value type. Key = (FormName, ViewName, Name). A band has no component name: its Name is
  /// FrBandContainerName(its index in Bands). A group's Name is its TdxLayoutGroup component name.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridRead.ContainerJson (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.CLI.RepoGridRead.ViewsJson (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.FieldRepo.GridModel.ReadContainer (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridRead.NewContainer (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.BandItem (DRagLint.FieldRepo.GridWrite.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridReadPlan, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridContainer = record
    /// <summary>FORM_NAME.</summary>
    FormName: string;
    /// <summary>VIEW_NAME.</summary>
    ViewName: string;
    /// <summary>CONTAINER_NAME.</summary>
    Name: string;
    /// <summary>CONTAINER_KIND.</summary>
    Kind: TFrContainerKind;
    /// <summary>CONTAINER_INDEX: the position among the containers of the same parent (a band's index in Bands, a
    /// group's Index in its parent group).</summary>
    Index: Integer;
    /// <summary>PARENT_NAME: the containing band / group; '' = a root container (stored NULL).</summary>
    ParentName: string;
    /// <summary>CAPTION; '' = not stated.</summary>
    Caption: string;
    /// <summary>WIDTH in pixels; 0 = not stated.</summary>
    Width: Integer;
    /// <summary>PROPERTIES: every other stated line as Name=Value lines, CRLF between lines; '' = none.</summary>
    Properties: string;
  end;

  /// <summary>An unbound column entry of a table (Q160-6 A): a DL_FIELDS_INFO row of FIELD_KIND 10.</summary>
  /// <remarks>
  /// A value type. Key = (TableName, EntryName) = (TABLE_NAME, FIELD_NAME).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridModel.pas) ?, declaration (DRagLint.FieldRepo.GridReadPlan.pas) ?, DRagLint.FieldRepo.GridModel.LoadUnboundEntries (DRagLint.FieldRepo.GridModel.pas) ?, DRagLint.FieldRepo.GridModel.SaveUnboundEntry (DRagLint.FieldRepo.GridModel.pas) ?, DRagLint.FieldRepo.GridReadPlan.EntryOf (DRagLint.FieldRepo.GridReadPlan.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
/// <returns>'TcxGridDBTableView', 'TDBGrid', 'TcxGridDBBandedTableView' or 'TcxGridDBLayoutView'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.PrintText (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridRead.ViewsJson (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanGridForm (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.EventGen.PlanViewClassName (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridModel.SaveGridView (DRagLint.FieldRepo.GridModel.pas) (+3 more)</para>
/// <para>Returns: VIEW_CLASS_NAMES[pClass]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrViewClassName(pClass: TFrGridViewClass): string;

/// <summary>Maps a VIEW_CLASS text (or a DFM class name) to its view class.</summary>
/// <param name="pName">The class name; compared case-insensitively.</param>
/// <param name="pClass">The view class when the result is True; fgvCxGridDBTableView otherwise.</param>
/// <returns>True for the four class names of TFrGridViewClass; False for any other text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventGen.TEventGenPlanner.OpenView (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridModel.ReadColumn (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridRead.IsSliceClass (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridRead.ViewOfObject (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pClass (out)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrViewClassFromName(const pName: string; out pClass: TFrGridViewClass): Boolean;

/// <summary>The text stored in UNBOUND_KIND and printed in the CLI JSON.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>'graphic', 'text', or '' for fukNone.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.ColumnJson (DRagLint.CLI.RepoGridRead.pas), DRagLint.CLI.RepoGridRead.PrintText (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.GridModel.SaveUnboundEntry (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanEntry (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridWrite.ColumnJson (DRagLint.FieldRepo.GridWrite.pas) (+1 more)</para>
/// <para>Returns: UNBOUND_KIND_NAMES[pKind]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrUnboundKindName(pKind: TFrUnboundKind): string;

/// <summary>Maps an UNBOUND_KIND cell to its kind.</summary>
/// <param name="pText">The cell text; '' (a NULL cell) reads as fukGraphic, the kind every pre-schema-6
/// FIELD_KIND 10 row has.</param>
/// <returns>fukGraphic for '' and 'graphic', fukText for 'text' (case-insensitive).</returns>
/// <exception cref="EFrGridModelError">Any other text.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridModel.LoadUnboundEntries (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridModel.ReadColumn (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridWrite.LoadGridWriteRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
/// <para>Returns: fukGraphic; fukText</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrUnboundKindFromName(const pText: string): TFrUnboundKind;

/// <summary>Encodes column events for EVENT_NAMES.</summary>
/// <param name="pEvents">The events in DFM order.</param>
/// <returns>One `Event=Handler` line per event, CRLF between lines, none after the last; '' for none.</returns>
/// <exception cref="EFrGridModelError">An event or handler that is empty or holds '=', a CR or a LF.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridModel.SaveGridView (DRagLint.FieldRepo.GridModel.pas), DRagLint.FieldRepo.GridReadPlan.CellsOf (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.IsEventPart, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: string.Join(sLineBreak, VLines)</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.IsEventPart"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EncodeColumnEvents(const pEvents: TArray<TFrColumnEvent>): string;

/// <summary>Decodes an EVENT_NAMES cell (the inverse of EncodeColumnEvents; LF alone is accepted as a line break,
/// blank lines are skipped).</summary>
/// <param name="pText">The cell text; '' gives no events.</param>
/// <returns>The events in stored order.</returns>
/// <exception cref="EFrGridModelError">A non-blank line without exactly one '=' or with an empty side.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridModel.ReadColumn (DRagLint.FieldRepo.GridModel.pas)</para>
/// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.Trim, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DecodeColumnEvents(const pText: string): TArray<TFrColumnEvent>;  // dl:ok unused-public-symbol@5035 -- REVIEWED v160 INT: public for tests\fieldrepo\GridModelTests.dpr, which this project index does not cover

/// <summary>The grid columns the repository holds for one form.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pFormName">FORM_NAME (the DFM root object name); compared case-insensitively.</param>
/// <param name="pViewName">VIEW_NAME; '' = every view of the form.</param>
/// <returns>The columns ordered by VIEW_NAME, then COLUMN_INDEX; empty when there is none. The placement fields are
/// read from a schema-7 file only ('' / 0 on schema 6).</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 6 (message says: run repo migrate --apply).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.GridReadPlan.MergedView (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanView (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridWrite.LoadGridWriteRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.HasPlacement, DRagLint.FieldRepo.GridModel.ReadColumn, DRagLint.FieldRepo.GridModel.RequireGridSchema, System.Classes.TStrings.SetTextStr</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.HasPlacement"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.ReadColumn"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.RequireGridSchema"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadGridColumns(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridColumnInfo>;

/// <summary>Replaces the DL_GRID_COLUMNS rows of one view with pColumns.</summary>
/// <param name="pConn">An open repository connection; the caller owns the transaction.</param>
/// <param name="pFormName">FORM_NAME of every row.</param>
/// <param name="pViewName">VIEW_NAME of every row.</param>
/// <param name="pColumns">The view's columns; their FormName / ViewName must equal the two names; COLUMN_INDEX is
/// written as given.</param>
/// <exception cref="EFrGridModelError">Schema below 6, a column of another form or view, two columns with the
/// same COLUMN_NAME, or (schema 6 only) a column with a ContainerName or Layout, which the file cannot hold.</exception>
/// <remarks>
/// Rows of other views are not touched. An empty pColumns deletes the view's rows. On schema 7 the placement
/// cells are written too: ROW_INDEX / COL_INDEX only for a column with a ContainerName, else NULL.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridReadPlan.ApplyGridRead (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.CheckViewColumns, DRagLint.FieldRepo.GridModel.EncodeColumnEvents, DRagLint.FieldRepo.GridModel.FrViewClassName, DRagLint.FieldRepo.GridModel.HasPlacement, DRagLint.FieldRepo.GridModel.IntOrNull, DRagLint.FieldRepo.GridModel.RequireGridSchema, DRagLint.FieldRepo.GridModel.TextOrNull, DRagLint.FieldRepo.GridModel.WritePlacement, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.CheckViewColumns"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.EncodeColumnEvents"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.FrViewClassName"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.HasPlacement"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.IntOrNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SaveGridView(pConn: TFDConnection; const pFormName, pViewName: string;
  const pColumns: TArray<TFrGridColumnInfo>);

/// <summary>The unbound entries of one table in repository (rowid) order.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pTableName">TABLE_NAME; compared case-insensitively.</param>
/// <returns>Every FIELD_KIND 10 row of the table; empty when there is none.</returns>
/// <exception cref="EFrGridModelError">Schema below 6, or an UNBOUND_KIND cell FrUnboundKindFromName rejects.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanView (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.FrUnboundKindFromName, DRagLint.FieldRepo.GridModel.RequireGridSchema</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.FrUnboundKindFromName"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.RequireGridSchema"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadUnboundEntries(pConn: TFDConnection; const pTableName: string): TArray<TFrUnboundEntry>;

/// <summary>Inserts an unbound entry, or updates the one with the same key.</summary>
/// <param name="pConn">An open repository connection; the caller owns the transaction.</param>
/// <param name="pEntry">The entry; Kind must not be fukNone.</param>
/// <exception cref="EFrGridModelError">Schema below 6, Kind = fukNone, or a DATA field row (FIELD_KIND other than
/// 10) with the same key exists.</exception>
/// <exception cref="EFrKindError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Kinds.FrKindFromCode: unknown FIELD_KIND code %d</exception>
/// <remarks>
/// An update writes only the cells of TFrUnboundEntry; every other cell of the row is kept. An insert
/// appends the row (repository order = rowid order).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridReadPlan.ApplyGridRead (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.FrUnboundKindName, DRagLint.FieldRepo.GridModel.RequireGridSchema, DRagLint.FieldRepo.GridModel.TextOrNull, DRagLint.FieldRepo.Kinds.FrKindCodeKnown, DRagLint.FieldRepo.Kinds.FrKindFromCode, DRagLint.FieldRepo.Kinds.FrKindToCode, System.SysUtils.Exception.CreateFmt, System.Variants.VarIsEmpty, System.Variants.VarIsNull</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.FrUnboundKindName"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.RequireGridSchema"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.TextOrNull"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.FrKindCodeKnown"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.FrKindFromCode"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SaveUnboundEntry(pConn: TFDConnection; const pEntry: TFrUnboundEntry);

/// <summary>The CONTAINER_NAME of a band (schema 7): bands are collection items with no component name.</summary>
/// <param name="pBandIndex">The band's index in the view's Bands (Position.BandIndex of its columns).</param>
/// <returns>'Band' followed by the index, e.g. Band0.</returns>
/// <exception cref="EFrGridModelError">pBandIndex below 0.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridRead.ReadBandedPlacement (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridRead.ReadBands (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.BandNumber (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.BandItem (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlaceBandless (DRagLint.FieldRepo.GridWrite.pas) (+2 more)</para>
/// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.IntToStr/1</para>
/// <para>Returns: BAND_PREFIX + IntToStr(pBandIndex)</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrBandContainerName(pBandIndex: Integer): string;

/// <summary>The containers (bands / groups) the repository holds for one view.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pFormName">FORM_NAME; compared case-insensitively.</param>
/// <param name="pViewName">VIEW_NAME; compared case-insensitively.</param>
/// <returns>The rows ordered by PARENT_NAME (roots first), then CONTAINER_INDEX; empty when there is none.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 7 (message says: run repo migrate --apply), or a
/// CONTAINER_KIND cell that is not 'band' / 'group'.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridReadPlan.MergedContainers (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridReadPlan.TPlanner.PlanContainers (DRagLint.FieldRepo.GridReadPlan.pas), DRagLint.FieldRepo.GridWrite.LoadGridWriteContainers (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.ReadContainer, DRagLint.FieldRepo.GridModel.RequireSlice2Schema, System.Classes.TStrings.SetTextStr</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.ReadContainer"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.RequireSlice2Schema"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadGridContainers(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridContainer>;

/// <summary>Replaces the DL_GRID_CONTAINERS rows of one view with pContainers.</summary>
/// <param name="pConn">An open repository connection; the caller owns the transaction.</param>
/// <param name="pFormName">FORM_NAME of every row.</param>
/// <param name="pViewName">VIEW_NAME of every row.</param>
/// <param name="pContainers">The view's containers; FormName / ViewName must equal the two names.</param>
/// <exception cref="EFrGridModelError">Schema below 7, a container of another form or view, two containers with the
/// same Name, an empty Name, or a ParentName that names no container of pContainers.</exception>
/// <remarks>
/// Rows of other views are not touched. An empty pContainers deletes the view's rows.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridReadPlan.ApplyGridRead (DRagLint.FieldRepo.GridReadPlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.CheckViewContainers, DRagLint.FieldRepo.GridModel.IntOrNull, DRagLint.FieldRepo.GridModel.RequireSlice2Schema, DRagLint.FieldRepo.GridModel.TextOrNull</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.CheckViewContainers"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.IntOrNull"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.RequireSlice2Schema"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.TextOrNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SaveGridContainers(pConn: TFDConnection; const pFormName, pViewName: string;
  const pContainers: TArray<TFrGridContainer>);

implementation

uses
  System.Variants,
  Data.DB,
  DRagLint.FieldRepo.Schema;  // dl:ok uses-global-census@7cd7 -- REVIEWED v160 INT: the grid model takes the repository table / column names from the schema unit, the one place that owns them

const
  VIEW_CLASS_NAMES: array[TFrGridViewClass] of string = ('TcxGridDBTableView', 'TDBGrid', 'TcxGridDBBandedTableView',
    'TcxGridDBLayoutView');
  BAND_PREFIX = 'Band';
  CONTAINER_KIND_NAMES: array[TFrContainerKind] of string = (REPO_CONTAINER_BAND, REPO_CONTAINER_GROUP);
  UNBOUND_KIND_NAMES: array[TFrUnboundKind] of string = ('', 'graphic', 'text');
  EVENT_SEP = '=';
  GRID_COLUMNS_SQL = '"DL_GRID_COLUMNS"';
  FIELDS_SQL = '"DL_FIELDS_INFO"';
  { a FIELD_KIND 10 row of the column's table and field: the unbound entry it shows }
  SELECT_COLUMNS = 'SELECT G."FORM_NAME", G."VIEW_NAME", G."COLUMN_NAME", G."TABLE_NAME", G."FIELD_NAME", G."COLUMN_INDEX", ' +
    'G."PROPERTIES_CLASS_NAME", G."PROPERTIES", G."VIEW_CLASS", G."CAPTION", G."WIDTH", G."EVENT_NAMES", ' +
    'F."FIELD_KIND" AS "ENTRY_KIND", F."UNBOUND_KIND" FROM ' + GRID_COLUMNS_SQL + ' G LEFT JOIN ' + FIELDS_SQL +
    ' F ON F."TABLE_NAME" = G."TABLE_NAME" COLLATE NOCASE AND F."FIELD_NAME" = G."FIELD_NAME" COLLATE NOCASE ' +
    'AND F."FIELD_KIND" = 10 WHERE G."FORM_NAME" = :FORM COLLATE NOCASE';
  WHERE_VIEW = ' AND G."VIEW_NAME" = :VIEW COLLATE NOCASE';
  ORDER_COLUMNS = ' ORDER BY G."VIEW_NAME", G."COLUMN_INDEX"';
  { schema 7: the placement cells, read and written only on a schema-7 file }
  SELECT_PLACEMENT = ', G."CONTAINER_NAME", G."ROW_INDEX", G."COL_INDEX", G."LAYOUT"';
  UPDATE_PLACEMENT = 'UPDATE ' + GRID_COLUMNS_SQL + ' SET "CONTAINER_NAME" = :CONT, "ROW_INDEX" = :ROWI, "COL_INDEX" = :COLI, ' +
    '"LAYOUT" = :LAY WHERE "FORM_NAME" = :FORM AND "VIEW_NAME" = :VIEW AND "COLUMN_NAME" = :COL';
  CONTAINERS_SQL = '"DL_GRID_CONTAINERS"';
  SELECT_CONTAINERS = 'SELECT "FORM_NAME", "VIEW_NAME", "CONTAINER_NAME", "CONTAINER_KIND", "CONTAINER_INDEX", "PARENT_NAME", ' +
    '"CAPTION", "WIDTH", "PROPERTIES" FROM ' + CONTAINERS_SQL + ' WHERE "FORM_NAME" = :FORM COLLATE NOCASE AND ' +
    '"VIEW_NAME" = :VIEW COLLATE NOCASE ORDER BY "PARENT_NAME" IS NOT NULL, "PARENT_NAME", "CONTAINER_INDEX", rowid';
  DELETE_CONTAINERS = 'DELETE FROM ' + CONTAINERS_SQL + ' WHERE "FORM_NAME" = :FORM COLLATE NOCASE AND "VIEW_NAME" = :VIEW ' +  // dl:ok sql-injection-concat@6e31 -- REVIEWED 2026-11-30 v161 FRAME2: a constant made of constants; every value is a parameter
    'COLLATE NOCASE';
  INSERT_CONTAINER = 'INSERT INTO ' + CONTAINERS_SQL + ' ("FORM_NAME", "VIEW_NAME", "CONTAINER_NAME", "CONTAINER_KIND", ' +  // dl:ok sql-injection-concat@71c6 -- REVIEWED 2026-11-30 v161 FRAME2: a constant made of constants; every value is a parameter
    '"CONTAINER_INDEX", "PARENT_NAME", "CAPTION", "WIDTH", "PROPERTIES") VALUES (:FORM, :VIEW, :NAME, :KIND, :IDX, :PARENT, ' +
    ':CAP, :WIDTH, :PROPS)';
  DELETE_VIEW = 'DELETE FROM ' + GRID_COLUMNS_SQL + ' WHERE "FORM_NAME" = :FORM COLLATE NOCASE AND "VIEW_NAME" = :VIEW COLLATE NOCASE';  // dl:ok sql-injection-concat@a56a -- REVIEWED 2026-11-29 v160 FRAME: a constant made of constants; every value is a parameter
  INSERT_COLUMN = 'INSERT INTO ' + GRID_COLUMNS_SQL + ' ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +  // dl:ok sql-injection-concat@9787 -- REVIEWED 2026-11-29 v160 FRAME: a constant made of constants; every value is a parameter
    '"COLUMN_INDEX", "PROPERTIES_CLASS_NAME", "PROPERTIES", "VIEW_CLASS", "CAPTION", "WIDTH", "EVENT_NAMES") VALUES (:FORM, ' +
    ':VIEW, :COL, :TAB, :FLD, :IDX, :PCLASS, :PROPS, :VCLASS, :CAP, :WIDTH, :EVENTS)';
  SELECT_ENTRIES = 'SELECT "TABLE_NAME", "FIELD_NAME", "UNBOUND_KIND", "DISPLAY_LABEL", "DISPLAY_WIDTH", "GRID_DISPLAYTEXT_BODY", ' +
    '"GRID_DRAWCELL_BODY" FROM ' + FIELDS_SQL + ' WHERE "TABLE_NAME" = :TAB COLLATE NOCASE AND "FIELD_KIND" = 10 ORDER BY rowid';
  SELECT_KIND = 'SELECT COALESCE("FIELD_KIND", 1) FROM ' + FIELDS_SQL + ' WHERE "TABLE_NAME" = :TAB COLLATE NOCASE AND "FIELD_NAME" = :FLD COLLATE NOCASE';  // dl:ok sql-injection-concat@eb97 -- REVIEWED 2026-11-29 v160 FRAME: a constant made of constants; every value is a parameter
  UPDATE_ENTRY = 'UPDATE ' + FIELDS_SQL + ' SET "UNBOUND_KIND" = :KIND, "DISPLAY_LABEL" = :CAP, "DISPLAY_WIDTH" = :WIDTH, ' +
    '"GRID_DISPLAYTEXT_BODY" = :TXT, "GRID_DRAWCELL_BODY" = :DRAW WHERE "TABLE_NAME" = :TAB COLLATE NOCASE AND ' +
    '"FIELD_NAME" = :FLD COLLATE NOCASE';
  INSERT_ENTRY = 'INSERT INTO ' + FIELDS_SQL + ' ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "UNBOUND_KIND", "DISPLAY_LABEL", ' +  // dl:ok sql-injection-concat@5477 -- REVIEWED 2026-11-29 v160 FRAME: a constant made of constants; every value is a parameter
    '"DISPLAY_WIDTH", "GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY") VALUES (:TAB, :FLD, :FKIND, :KIND, :CAP, :WIDTH, :TXT, :DRAW)';

function TFrGridColumnInfo.IsUnbound: Boolean;
begin
  Result := UnboundKind <> fukNone;
end;

function FrViewClassName(pClass: TFrGridViewClass): string;
begin
  Result := VIEW_CLASS_NAMES[pClass];
end;

function FrViewClassFromName(const pName: string; out pClass: TFrGridViewClass): Boolean;
var
  VClass: TFrGridViewClass;
begin
  pClass := fgvCxGridDBTableView;
  for VClass := Low(TFrGridViewClass) to High(TFrGridViewClass) do
    if SameText(pName, VIEW_CLASS_NAMES[VClass]) then
    begin
      pClass := VClass;
      Exit(True);
    end;
  Result := False;
end;

function FrUnboundKindName(pKind: TFrUnboundKind): string;
begin
  Result := UNBOUND_KIND_NAMES[pKind];
end;

function FrUnboundKindFromName(const pText: string): TFrUnboundKind;
begin
  if (pText = '') or SameText(pText, UNBOUND_KIND_NAMES[fukGraphic]) then
    Exit(fukGraphic);
  if SameText(pText, UNBOUND_KIND_NAMES[fukText]) then
    Exit(fukText);
  raise EFrGridModelError.CreateFmt('unknown UNBOUND_KIND "%s" (graphic or text)', [pText]);
end;

function IsEventPart(const pText: string): Boolean;
begin
  Result := (pText <> '') and not pText.Contains(EVENT_SEP) and not pText.Contains(#13) and not pText.Contains(#10);
end;

function EncodeColumnEvents(const pEvents: TArray<TFrColumnEvent>): string;
var
  VEvent: TFrColumnEvent;
  VLines: TArray<string>;
begin
  VLines := nil;
  for VEvent in pEvents do
  begin
    if not (IsEventPart(VEvent.Event) and IsEventPart(VEvent.Handler)) then
      raise EFrGridModelError.CreateFmt('column event "%s" = "%s": both must be non-empty, without "=" or a line break',
        [VEvent.Event, VEvent.Handler]);
    VLines := VLines + [VEvent.Event + EVENT_SEP + VEvent.Handler];
  end;
  Result := string.Join(sLineBreak, VLines);
end;

function DecodeColumnEvents(const pText: string): TArray<TFrColumnEvent>;
var
  VLine: string;
  VParts: TArray<string>;
  VEvent: TFrColumnEvent;
begin
  Result := nil;
  for VLine in pText.Replace(#13, '').Split([#10]) do
  begin
    if Trim(VLine) = '' then
      Continue;
    VParts := VLine.Split([EVENT_SEP]);
    if (Length(VParts) <> 2) or (VParts[0] = '') or (VParts[1] = '') then
      raise EFrGridModelError.CreateFmt('malformed EVENT_NAMES line "%s" (Event=Handler)', [VLine]);
    VEvent.Event := VParts[0];
    VEvent.Handler := VParts[1];
    Result := Result + [VEvent];
  end;
end;

procedure RequireGridSchema(pConn: TFDConnection);
var
  VVersion: Integer;
begin
  VVersion := RepoSchemaVersion(pConn);
  if VVersion < REPO_SCHEMA_VERSION_GRID then
    raise EFrGridModelError.CreateFmt('the repository is schema %d: grid columns need schema %d; run repo migrate --apply',
      [VVersion, REPO_SCHEMA_VERSION_GRID]);
end;

{ '' as NULL: a cell the DFM does not state stays NULL. }
function TextOrNull(const pText: string): Variant;
begin
  if pText = '' then  // dl:ok ifthen-to-if-expression@ad50 -- REVIEWED 2026-11-29 v160 FRAME: a Variant ternary with Null does not compile (E2010 Variant vs string)
    Result := Null
  else
    Result := pText;
end;

function IntOrNull(pValue: Integer): Variant;
begin
  if pValue = 0 then  // dl:ok ifthen-to-if-expression@83bc -- REVIEWED 2026-11-29 v160 FRAME: a Variant ternary with Null does not compile (E2010 Variant vs Integer)
    Result := Null
  else
    Result := pValue;
end;

{ True on a schema-7 file: the placement cells exist. }
function HasPlacement(pConn: TFDConnection): Boolean;
begin
  Result := RepoSchemaVersion(pConn) >= REPO_SCHEMA_VERSION_SLICE2;
end;

procedure RequireSlice2Schema(pConn: TFDConnection);
var
  VVersion: Integer;
begin
  VVersion := RepoSchemaVersion(pConn);
  if VVersion < REPO_SCHEMA_VERSION_SLICE2 then
    raise EFrGridModelError.CreateFmt('the repository is schema %d: bands and layout groups need schema %d; run repo migrate --apply',
      [VVersion, REPO_SCHEMA_VERSION_SLICE2]);
end;

function ReadColumn(pQuery: TFDQuery; pPlacement: Boolean): TFrGridColumnInfo;
begin
  Result := Default(TFrGridColumnInfo);
  Result.Column.FormName := pQuery.FieldByName('FORM_NAME').AsString;
  Result.Column.ViewName := pQuery.FieldByName('VIEW_NAME').AsString;
  Result.Column.ColumnName := pQuery.FieldByName('COLUMN_NAME').AsString;
  Result.Column.TableName := pQuery.FieldByName('TABLE_NAME').AsString;
  Result.Column.FieldName := pQuery.FieldByName('FIELD_NAME').AsString;
  Result.Column.ColumnIndex := pQuery.FieldByName('COLUMN_INDEX').AsInteger;
  Result.Column.PropertiesClassName := pQuery.FieldByName(REPO_COL_PROPERTIES_CLASS_NAME).AsString;
  Result.Column.Properties := pQuery.FieldByName(REPO_COL_PROPERTIES).AsString;
  if not FrViewClassFromName(pQuery.FieldByName(REPO_COL_VIEW_CLASS).AsString, Result.ViewClass) and
    not pQuery.FieldByName(REPO_COL_VIEW_CLASS).IsNull then
    raise EFrGridModelError.CreateFmt('unknown VIEW_CLASS "%s" of %s.%s', [pQuery.FieldByName(REPO_COL_VIEW_CLASS).AsString,
      Result.Column.ViewName, Result.Column.ColumnName]);
  Result.Caption := pQuery.FieldByName(REPO_COL_CAPTION).AsString;
  Result.Width := pQuery.FieldByName(REPO_COL_WIDTH).AsInteger;
  Result.Events := DecodeColumnEvents(pQuery.FieldByName(REPO_COL_EVENT_NAMES).AsString);
  Result.UnboundKind := if pQuery.FieldByName('ENTRY_KIND').IsNull then fukNone
    else FrUnboundKindFromName(pQuery.FieldByName(REPO_COL_UNBOUND_KIND).AsString);
  if pPlacement then
  begin
    Result.ContainerName := pQuery.FieldByName(REPO_COL_CONTAINER_NAME).AsString;
    Result.RowIndex := pQuery.FieldByName(REPO_COL_ROW_INDEX).AsInteger;
    Result.ColIndex := pQuery.FieldByName(REPO_COL_COL_INDEX).AsInteger;
    Result.Layout := pQuery.FieldByName(REPO_COL_LAYOUT).AsString;
  end;
end;

function LoadGridColumns(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridColumnInfo>;
var
  VQuery: TFDQuery;
  VPlacement: Boolean;
begin
  RequireGridSchema(pConn);
  VPlacement := HasPlacement(pConn);
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.SQL.Text := SELECT_COLUMNS.Replace(' FROM ', (if VPlacement then SELECT_PLACEMENT else '') + ' FROM ', []) +
      (if pViewName = '' then '' else WHERE_VIEW) + ORDER_COLUMNS;
    VQuery.ParamByName('FORM').AsString := pFormName;
    if pViewName <> '' then
      VQuery.ParamByName('VIEW').AsString := pViewName;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      Result := Result + [ReadColumn(VQuery, VPlacement)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure CheckViewColumns(const pFormName, pViewName: string; const pColumns: TArray<TFrGridColumnInfo>);
var
  VI, VJ: Integer;
begin
  for VI := 0 to High(pColumns) do
  begin
    if not (SameText(pColumns[VI].Column.FormName, pFormName) and SameText(pColumns[VI].Column.ViewName, pViewName)) then
      raise EFrGridModelError.CreateFmt('column %s.%s.%s is not a column of %s.%s', [pColumns[VI].Column.FormName,
        pColumns[VI].Column.ViewName, pColumns[VI].Column.ColumnName, pFormName, pViewName]);
    for VJ := 0 to VI - 1 do
      if SameText(pColumns[VI].Column.ColumnName, pColumns[VJ].Column.ColumnName) then
        raise EFrGridModelError.CreateFmt('column %s twice in view %s.%s', [pColumns[VI].Column.ColumnName, pFormName,
          pViewName]);
  end;
end;

{ A position inside a container; NULL for a column that sits in none. }
function PositionOrNull(const pContainer: string; pValue: Integer): Variant;
begin
  if pContainer = '' then  // dl:ok ifthen-to-if-expression@3784 -- REVIEWED 2026-11-30 v161 FRAME2: a Variant ternary with Null does not compile (E2010 Variant vs Integer)
    Result := Null
  else
    Result := pValue;
end;

{ Schema 7 placement of one saved column; ROW_INDEX / COL_INDEX only beside a container. }
procedure WritePlacement(pConn: TFDConnection; const pFormName, pViewName: string; const pCol: TFrGridColumnInfo);
begin
  pConn.ExecSQL(UPDATE_PLACEMENT, [TextOrNull(pCol.ContainerName), PositionOrNull(pCol.ContainerName, pCol.RowIndex),
    PositionOrNull(pCol.ContainerName, pCol.ColIndex), TextOrNull(pCol.Layout), pFormName, pViewName, pCol.Column.ColumnName],
    [ftWideString, ftInteger, ftInteger, ftWideMemo, ftWideString, ftWideString, ftWideString]);
end;

procedure SaveGridView(pConn: TFDConnection; const pFormName, pViewName: string;
  const pColumns: TArray<TFrGridColumnInfo>);
var
  VCol: TFrGridColumnInfo;
  VPlacement: Boolean;
begin
  RequireGridSchema(pConn);
  CheckViewColumns(pFormName, pViewName, pColumns);
  VPlacement := HasPlacement(pConn);
  if not VPlacement then
    for VCol in pColumns do
      if (VCol.ContainerName <> '') or (VCol.Layout <> '') then
        raise EFrGridModelError.CreateFmt('column %s has a band / layout placement: it needs schema %d; run repo migrate ' +
          '--apply', [VCol.Column.ColumnName, REPO_SCHEMA_VERSION_SLICE2]);
  pConn.ExecSQL(DELETE_VIEW, [pFormName, pViewName]);
  for VCol in pColumns do
    pConn.ExecSQL(INSERT_COLUMN, [pFormName, pViewName, VCol.Column.ColumnName, TextOrNull(VCol.Column.TableName),
      TextOrNull(VCol.Column.FieldName), VCol.Column.ColumnIndex, TextOrNull(VCol.Column.PropertiesClassName),
      TextOrNull(VCol.Column.Properties), FrViewClassName(VCol.ViewClass), TextOrNull(VCol.Caption), IntOrNull(VCol.Width),
      TextOrNull(EncodeColumnEvents(VCol.Events))], [ftWideString, ftWideString, ftWideString, ftWideString, ftWideString,
      ftInteger, ftWideString, ftWideMemo, ftWideString, ftWideString, ftInteger, ftWideMemo]);
  if VPlacement then
    for VCol in pColumns do
      WritePlacement(pConn, pFormName, pViewName, VCol);
end;

function LoadUnboundEntries(pConn: TFDConnection; const pTableName: string): TArray<TFrUnboundEntry>;
var
  VQuery: TFDQuery;
  VEntry: TFrUnboundEntry;
begin
  RequireGridSchema(pConn);
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.Open(SELECT_ENTRIES, [pTableName]);
    { SELECT_ENTRIES column order }
    var VTable: TField := VQuery.Fields[0];
    var VName: TField := VQuery.Fields[1];
    var VKind: TField := VQuery.Fields[2];
    var VCaption: TField := VQuery.Fields[3];
    var VWidth: TField := VQuery.Fields[4];
    var VText: TField := VQuery.Fields[5];
    var VDraw: TField := VQuery.Fields[6];
    while not VQuery.Eof do
    begin
      VEntry.TableName := VTable.AsString;
      VEntry.EntryName := VName.AsString;
      VEntry.Kind := FrUnboundKindFromName(VKind.AsString);
      VEntry.Caption := VCaption.AsString;
      VEntry.Width := VWidth.AsInteger;
      VEntry.DisplayTextBody := VText.AsString;
      VEntry.DrawCellBody := VDraw.AsString;
      Result := Result + [VEntry];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

procedure SaveUnboundEntry(pConn: TFDConnection; const pEntry: TFrUnboundEntry);
var
  VKind: Variant;
begin
  RequireGridSchema(pConn);
  if pEntry.Kind = fukNone then
    raise EFrGridModelError.CreateFmt('unbound entry %s.%s has no kind (graphic or text)', [pEntry.TableName, pEntry.EntryName]);
  VKind := pConn.ExecSQLScalar(SELECT_KIND, [pEntry.TableName, pEntry.EntryName]);
  if VarIsNull(VKind) or VarIsEmpty(VKind) then
    pConn.ExecSQL(INSERT_ENTRY, [pEntry.TableName, pEntry.EntryName, FrKindToCode(frkGraphical),
      FrUnboundKindName(pEntry.Kind), TextOrNull(pEntry.Caption), pEntry.Width, TextOrNull(pEntry.DisplayTextBody),
      TextOrNull(pEntry.DrawCellBody)], [ftWideString, ftWideString, ftInteger, ftWideString, ftWideString, ftInteger, ftWideMemo,
      ftWideMemo])
  else if not FrKindCodeKnown(VKind) or (FrKindFromCode(VKind) <> frkGraphical) then
    raise EFrGridModelError.CreateFmt('%s.%s is a field of the table, not an unbound entry', [pEntry.TableName, pEntry.EntryName])
  else
    pConn.ExecSQL(UPDATE_ENTRY, [FrUnboundKindName(pEntry.Kind), TextOrNull(pEntry.Caption), pEntry.Width,
      TextOrNull(pEntry.DisplayTextBody), TextOrNull(pEntry.DrawCellBody), pEntry.TableName, pEntry.EntryName], [ftWideString,
      ftWideString, ftInteger, ftWideMemo, ftWideMemo, ftWideString, ftWideString]);
end;

function FrBandContainerName(pBandIndex: Integer): string;
begin
  if pBandIndex < 0 then
    raise EFrGridModelError.CreateFmt('a band index is 0 or more, not %d', [pBandIndex]);
  Result := BAND_PREFIX + IntToStr(pBandIndex);
end;

function ContainerKindFromName(const pText, pName: string): TFrContainerKind;
var
  VKind: TFrContainerKind;
begin
  for VKind := Low(TFrContainerKind) to High(TFrContainerKind) do
    if SameText(pText, CONTAINER_KIND_NAMES[VKind]) then
      Exit(VKind);
  raise EFrGridModelError.CreateFmt('unknown CONTAINER_KIND "%s" of %s', [pText, pName]);
end;

function ReadContainer(pQuery: TFDQuery): TFrGridContainer;
begin
  Result := Default(TFrGridContainer);
  Result.FormName := pQuery.FieldByName('FORM_NAME').AsString;
  Result.ViewName := pQuery.FieldByName('VIEW_NAME').AsString;
  Result.Name := pQuery.FieldByName('CONTAINER_NAME').AsString;
  Result.Kind := ContainerKindFromName(pQuery.FieldByName('CONTAINER_KIND').AsString, Result.Name);
  Result.Index := pQuery.FieldByName('CONTAINER_INDEX').AsInteger;
  Result.ParentName := pQuery.FieldByName('PARENT_NAME').AsString;
  Result.Caption := pQuery.FieldByName(REPO_COL_CAPTION).AsString;
  Result.Width := pQuery.FieldByName(REPO_COL_WIDTH).AsInteger;
  Result.Properties := pQuery.FieldByName(REPO_COL_PROPERTIES).AsString;
end;

function LoadGridContainers(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridContainer>;
var
  VQuery: TFDQuery;
begin
  RequireSlice2Schema(pConn);
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    VQuery.SQL.Text := SELECT_CONTAINERS;
    VQuery.ParamByName('FORM').AsString := pFormName;
    VQuery.ParamByName('VIEW').AsString := pViewName;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      Result := Result + [ReadContainer(VQuery)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function HasContainer(const pContainers: TArray<TFrGridContainer>; const pName: string): Boolean;
var
  VItem: TFrGridContainer;
begin
  for VItem in pContainers do
    if SameText(VItem.Name, pName) then
      Exit(True);
  Result := False;
end;

procedure CheckViewContainers(const pFormName, pViewName: string; const pContainers: TArray<TFrGridContainer>);
var
  VI, VJ: Integer;
begin
  for VI := 0 to High(pContainers) do
  begin
    if not (SameText(pContainers[VI].FormName, pFormName) and SameText(pContainers[VI].ViewName, pViewName)) then
      raise EFrGridModelError.CreateFmt('container %s.%s.%s is not a container of %s.%s', [pContainers[VI].FormName,
        pContainers[VI].ViewName, pContainers[VI].Name, pFormName, pViewName]);
    if pContainers[VI].Name = '' then
      raise EFrGridModelError.CreateFmt('a container of %s.%s has no name', [pFormName, pViewName]);
    for VJ := 0 to VI - 1 do
      if SameText(pContainers[VI].Name, pContainers[VJ].Name) then
        raise EFrGridModelError.CreateFmt('container %s twice in view %s.%s', [pContainers[VI].Name, pFormName, pViewName]);
    if (pContainers[VI].ParentName <> '') and not HasContainer(pContainers, pContainers[VI].ParentName) then
      raise EFrGridModelError.CreateFmt('container %s names the parent %s, which view %s.%s does not have',
        [pContainers[VI].Name, pContainers[VI].ParentName, pFormName, pViewName]);
  end;
end;

procedure SaveGridContainers(pConn: TFDConnection; const pFormName, pViewName: string;
  const pContainers: TArray<TFrGridContainer>);
var
  VItem: TFrGridContainer;
begin
  RequireSlice2Schema(pConn);
  CheckViewContainers(pFormName, pViewName, pContainers);
  pConn.ExecSQL(DELETE_CONTAINERS, [pFormName, pViewName]);
  for VItem in pContainers do
    pConn.ExecSQL(INSERT_CONTAINER, [pFormName, pViewName, VItem.Name, CONTAINER_KIND_NAMES[VItem.Kind], VItem.Index,
      TextOrNull(VItem.ParentName), TextOrNull(VItem.Caption), IntOrNull(VItem.Width), TextOrNull(VItem.Properties)],
      [ftWideString, ftWideString, ftWideString, ftWideString, ftInteger, ftWideString, ftWideString, ftInteger, ftWideMemo]);
end;

end.
