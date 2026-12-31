unit DRagLint.FieldRepo.GridWrite;  // dl:ok unit-too-large@6aa2 -- REVIEWED v162 GRIDPROP.1b: the planner shares one DFM state; the property-row helpers already moved to GridWriteProps, the rest is the planner and its JSON

{ drag-lint 1.60 -- lane FR-WRITE: the planner and writer behind `repo write-grid` (PLAN-160 item 6): the columns a
  grid view of a DFM lacks for the data, calculated and lookup fields and the unbound (graphic / text) entries of a
  repository table, as a numbered change set, and the DFM / unit edit (Q160-5 A: add only, never change or delete;
  Q160-6 A: an unbound entry is a FIELD_KIND 10 row of the table; Q160-3 A: TcxGridDBTableView and TDBGrid).
  Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 5. Model: DRagLint.FieldRepo.GridModel.

  The planner reads the bytes of a text DFM (and of its unit) and renders the new bytes of the chosen changes with the
  byte-level editors of DRagLint.FieldRepo.DfmWrite: every byte outside a change is copied unchanged, so an existing
  column keeps every byte it had. It writes no file (the caller passes the outputs to WriteOutputs, which makes the
  backups). The repository is read by LoadGridWriteRows only.

  1.69 (owner 2026-12-15): the handlers of unbound entries carry volatile regions; for an entry the view shows already the
  region is brought up to date (PlanEntryUpdates, DRagLint.FieldRepo.GridEventRegion). A handler without one is left alone.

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
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.Handlers,
  DRagLint.FieldRepo.GridWrite.Untangle;

type
  /// <summary>Raised when a write cannot be planned or applied: the view is missing or of another class, an id the
  /// plan does not have, a blocked change, a --select file of another plan.</summary>
  /// <remarks>
  /// Nothing has been changed then. A DFM or unit this model cannot read raises EDfmWriteError instead.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridWrite.LoadForm (DRagLint.CLI.RepoGridWrite.pas), DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.GridWrite.CheckIds (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.SelectGridWrite (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView (DRagLint.FieldRepo.GridWrite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EGridWriteError = class(Exception);

  /// <summary>1.62 GRIDPROP: a usage error of the column selection: `--columns` names a column the view does not have
  /// (the message lists the view's columns), or a --select file names a property change without the changes it
  /// requires.</summary>
  /// <remarks>
  /// Nothing has been changed then; the CLI exits 2.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoGridWrite.RunRepoGridWriteVerb (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.CheckRequires (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.SelectedColumns (DRagLint.FieldRepo.GridWrite.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EGridWriteSelectError = class(EGridWriteError);

  /// <summary>One row the repository offers for a column: a data, calculated or lookup field of the table, or one of
  /// its unbound entries. Made by LoadGridWriteRows (or by a test).</summary>
  /// <remarks>
  /// A value type.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.LoadGridWriteRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanBanded (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanLayout (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.RowOfColumn (DRagLint.FieldRepo.GridWrite.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteRow = record
    /// <summary>FIELD_NAME: the field a bound column shows, or the name of the unbound entry.</summary>
    FieldName: string;
    /// <summary>frkData, frkCalc, frkLookup, frkInternalCalc, frkAggregate (1.65), or frkGraphical for an unbound entry
    /// (FIELD_KIND 10).</summary>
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
    /// <summary>CONTAINER_NAME, ROW_INDEX, COL_INDEX and LAYOUT the repository holds for this row in the target view
    /// (schema 7; 1.61): the band (Band&lt;n&gt;) of a banded column or the layout group of a layout view item, its
    /// Position.RowIndex / Position.ColIndex, and the other placement lines. '' / 0 = none. Used only for a banded or
    /// layout view; a table view or TDBGrid ignores them.</summary>
    ContainerName: string;
    RowIndex: Integer;
    ColIndex: Integer;
    Layout: string;
    /// <summary>1.62 GRIDPROP: True when the repository holds a DL_GRID_COLUMNS row of the view for this field (its
    /// editor and placement are then stated; without one they are not compared).</summary>
    Stored: Boolean;
    /// <summary>1.62 GRIDPROP: the repository cell Caption / Width came from (`DL_GRID_COLUMNS.CAPTION`,
    /// `DL_FIELDS_INFO.DISPLAY_LABEL`, ...); '' = the value is not stated.</summary>
    CaptionSource: string;
    WidthSource: string;
    /// <summary>The long label, for HeaderHint of a cxGrid column (2.15); '' = no hint is planned. The caller fills it when it was
    /// asked for (`--header-hints`); LoadGridWriteRows leaves it empty.</summary>
    HeaderHint: string;
    /// <summary>True for an unbound entry.</summary>
    /// <returns>UnboundKind &lt;&gt; fukNone.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddGridRow (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.FieldNote (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEntryUpdates (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ProviderCode (DRagLint.FieldRepo.GridWrite.pas)</para>
    /// <para>Returns: UnboundKind &lt;&gt; fukNone</para>
    /// <para>Reads: UnboundKind</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsUnbound: Boolean;
  end;

  /// <summary>What to write.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.GridWrite.PlanGridWrite (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Plan (DRagLint.FieldRepo.GridWrite.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteRequest = record
    /// <summary>Component name of the TcxGridDBTableView or TDBGrid that gets the columns.</summary>
    View: string;
    /// <summary>TABLE_NAME the rows are of; only shown (messages, JSON).</summary>
    TableName: string;
    /// <summary>The rows offered, in repository order (LoadGridWriteRows).</summary>
    Rows: TArray<TGridWriteRow>;
    /// <summary>The bands and layout groups of the view the repository holds (LoadGridWriteContainers); a band or group
    /// the form lacks and a new column needs is made from its row. Only a banded or layout view reads them.</summary>
    Containers: TArray<TFrGridContainer>;
    /// <summary>1.62 GRIDPROP (`--columns`): the existing columns whose properties are compared with the repository:
    /// component names (cxGrid), `Columns[i]` (TDBGrid) or field names, case-insensitive; `*` = every column; empty =
    /// none (the 1.61 add-only plan).</summary>
    Columns: TArray<string>;
  end;



  /// <summary>1.62 GRIDPROP: the text of one DFM object a plan changes, and the hunks of its changes.</summary>
  /// <remarks>
  /// The hunks of one object never overlap; applying the hunks of the chosen ids, in From order (id order at one
  /// insertion point), to Before gives the object text ApplyGridWrite writes. A new column has an empty Before and one
  /// whole-block hunk.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.DfmTextJson (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.PlanJson (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddInsertTexts (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.TextIndex (DRagLint.FieldRepo.GridWrite.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteDfmText = record
    /// <summary>Component name and class of the object.</summary>
    ObjectName: string;
    ObjClass: string;
    /// <summary>The lines of its block as the DFM has them (`object` line to `end`).</summary>
    Before: TArray<string>;
    Hunks: TArray<TGridWriteHunk>;
  end;

  /// <summary>One object block a new layout view item needs: its TcxGridLayoutItem, or a TdxLayoutGroup it sits in.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanGroups (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanLayout (DRagLint.FieldRepo.GridWrite.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteBlock = record
    /// <summary>Component name and class of the new object.</summary>
    Name: string;
    ObjClass: string;
    /// <summary>The lines of the `object` block relative to its `object` line.</summary>
    Lines: TArray<string>;
  end;

  /// <summary>One Bands item a new banded column needs.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.BandItem (DRagLint.FieldRepo.GridWrite.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteBand = record
    /// <summary>Its index in Bands (Band&lt;Index&gt;).</summary>
    Index: Integer;
    /// <summary>The lines of the `item`, relative to the `item` line.</summary>
    Lines: TArray<string>;
  end;

  /// <summary>One handler a new column gets.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.ApplyGridWrite (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanHandler (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanProviderHandler (DRagLint.FieldRepo.GridWrite.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWriteHandler = record
    /// <summary>OnGetDisplayText or OnCustomDrawCell.</summary>
    Event: string;
    /// <summary>The new method: name, parameter list without parentheses, lines between begin and end.</summary>
    Name: string;
    Params: string;
    Body: string;
  end;

  /// <summary>How ApplyGridWrite carries out one change. Made by PlanGridWrite; read-only for callers.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddGridRow (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.BandItem (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanBanded (DRagLint.FieldRepo.GridWrite.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>The class of the new column (TcxGridDBColumn, TcxGridDBBandedColumn or TcxGridDBLayoutViewItem).</summary>
    ObjClass: string;
    /// <summary>Banded view: the Bands items the column needs and the view lacks, from the band of the repository up to
    /// the band the column sits in; ApplyGridWrite adds every index once, in order.</summary>
    Bands: TArray<TGridWriteBand>;
    /// <summary>Layout view: the TdxLayoutGroup blocks the column's group chain lacks (root first), shared with the other
    /// columns: ApplyGridWrite writes a name once.</summary>
    Groups: TArray<TGridWriteBlock>;
    /// <summary>Layout view: the TcxGridLayoutItem the column's LayoutItem names (none when the repository holds no
    /// placement for the column).</summary>
    Boxes: TArray<TGridWriteBlock>;
    /// <summary>The bands and groups of Bands / Groups as repository rows (what the plan adds to DL_GRID_CONTAINERS terms).</summary>
    Containers: TArray<TFrGridContainer>;
  end;

  /// <summary>1.69: one change that rewrites the volatile region of an unbound entry's handler. Made by PlanGridWrite.</summary>
  TGridWriteUpdate = record
    /// <summary>Id of the change.</summary>
    ChangeId: Integer;
    /// <summary>The region and its new content (DRagLint.FieldRepo.GridEventRegion).</summary>
    Job: TFrhJob;
  end;

  /// <summary>The plan of one write.</summary>
  /// <remarks>
  /// A value: it owns nothing but its arrays. The same form bytes and request always give the same change
  /// ids and the same PlanId.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.CLI.RepoGridWrite.ChosenIds (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.CLI.RepoGridWrite.PrintResult (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.CLI.RepoGridWrite.RunOptions (DRagLint.CLI.RepoGridWrite.pas) ?, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Plan (DRagLint.FieldRepo.GridWrite.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGridWritePlan = record
    /// <summary>The form the plan was made from.</summary>
    Form: TGridCopyForm;
    /// <summary>The request the plan was made for.</summary>
    Request: TGridWriteRequest;
    /// <summary>The DFM root object name (FORM_NAME) and the class of the view.</summary>
    FormName: string;
    ViewClass: TFrGridViewClass;
    /// <summary>1.63 FR3-WRITE: True when the view is an FDGridProvider `TFDGPGridTableView` (ViewClass is then
    /// fgvCxGridDBTableView): new columns are `TFDGPGridColumn`, the table may come from its `DescribeKey`
    /// (`TABLE=X|...`) and handler macros are expanded in the provider dialect (ProviderMacroBody).</summary>
    Provider: Boolean;
    /// <summary>The changes in id order (ids 1..n), one per new column: op insert; cxGrid: Target `FILE.dfm COLUMN`,
    /// NewValue `TcxGridDBColumn FIELD` (an unbound entry: `TcxGridDBColumn (graphic ENTRY)`); TDBGrid: Target
    /// `FILE.dfm GRID`, Prop `Columns[i]`, NewValue the field. Blocked = why it can never be applied. Every change
    /// that is not blocked is checked, except a column of a field the dataset does not have (2.13.1). 1.69, an unbound entry the view shows already: op update, Target `FILE.dfm COLUMN`,
    /// Prop the event, OldValue = NewValue = its handler: the volatile region in the unit is rewritten (Updates).</summary>
    Changes: TArray<TFrChange>;
    /// <summary>One entry per change, same index: what the user should know ('' = nothing).</summary>
    Notes: TArray<string>;
    /// <summary>The columns the view can have after an apply: its columns as the DFM has them (New = False), then
    /// the column of every change that is not blocked (New = True), COLUMN_INDEX = position.</summary>
    Columns: TArray<TFrGridColumnInfo>;
    /// <summary>Same index as Columns: True for a column the plan adds.</summary>
    IsNew: TArray<Boolean>;
    /// <summary>Remarks about the whole plan, e.g. why it has no change.</summary>
    Remarks: TArray<string>;
    /// <summary>One step per change that is not blocked, in id order.</summary>
    Steps: TArray<TGridWriteStep>;
    /// <summary>1.69: one entry per update change that is not blocked, in id order.</summary>
    Updates: TArray<TGridWriteUpdate>;
    /// <summary>The bands and groups the plan adds to the view (each once, banded: by index, layout: root group first),
    /// as the repository holds them; empty for a table view or TDBGrid.</summary>
    Containers: TArray<TFrGridContainer>;
    /// <summary>1.62 GRIDPROP: the existing columns the request selected (component names / `Columns[i]`, view
    /// order); empty without `--columns`.</summary>
    Selection: TArray<string>;
    /// <summary>1.62 GRIDPROP: the property rows of the selected columns (ids after the inserts), in view order, then
    /// in the order Caption, Width, PropertiesClassName, Properties.*, Position.BandIndex, ColIndex / RowIndex, the
    /// other Position.* lines. Never checked by default: --apply alone writes the inserts only.</summary>
    PropRows: TArray<TGridWritePropRow>;
    /// <summary>1.62 GRIDPROP: per changed object, its text and the hunks of the changes (property rows and new
    /// columns); empty without `--columns`.</summary>
    DfmText: TArray<TGridWriteDfmText>;
    /// <summary>16 hex digits naming the form bytes, the request and the changes; a --select file names it.</summary>
    PlanId: string;
  end;

/// <summary>The FORM_NAME of a form and the repository table the dataset of one of its views maps to.</summary>
/// <param name="pForm">The form; only the DFM is read.</param>
/// <param name="pView">Component name of the TcxGridDBTableView or TDBGrid.</param>
/// <param name="pFormName">Receives the DFM root object name.</param>
/// <returns>The dataset's `UpdateOptions.UpdateTableName`, else `UpdateTableName`, else `TableName` (upper case,
/// quotes removed); 1.63: for a `TFDGPGridTableView` (no design-time dataset) the `TABLE=` part of its `DescribeKey`
/// (`TABLE=X|BLOBS=0|WHERE=`, the MicroniteTable / DragLintRepo key syntax; upper case); '' when the view has no data source of this form, the dataset states none of them (a query has
/// only SQL), or the form has no such view.</returns>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
/// <exception cref="EGridWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView: :; via DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView: : no grid view</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Create, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.TableName</para>
/// <para>Returns: if VPlanner.OpenView(pView, False) then VPlanner.TableName</para>
/// <para>Mutates: pFormName (out)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.TGridWritePlanner.OpenView"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.TGridWritePlanner.TableName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GridWriteTableOf(const pForm: TGridCopyForm; const pView: string; out pFormName: string): string;

/// <summary>The rows the repository offers for one view, in repository order.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pFormName">FORM_NAME of the view.</param>
/// <param name="pViewName">VIEW_NAME of the view.</param>
/// <param name="pTableName">TABLE_NAME whose fields and entries are offered (case-insensitive).</param>
/// <returns>Every DL_FIELDS_INFO row of the table with FIELD_KIND NULL, 1 (data), 2 (calculated), 3 (lookup), 4
/// (internal calculated, 1.65), 5 (aggregate, 1.65) or 10 (unbound entry: UNBOUND_KIND, GRID_DISPLAYTEXT_BODY, GRID_DRAWCELL_BODY); Caption = DISPLAY_LABEL, Width =
/// DISPLAY_WIDTH. Order: the rows the repository holds a DL_GRID_COLUMNS row of this view for, by COLUMN_INDEX, each
/// with that row's COLUMN_NAME, its CAPTION and WIDTH when stated and its editor; then the other rows in rowid order.
/// 2.15: DISPLAY_WIDTH counts as Width (pixels) for an unbound entry only; for a field it is a number of characters, so a
/// column without a stored WIDTH states none.
/// Empty when the table has no such row.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 6, or an UNBOUND_KIND cell is unknown.</exception>
/// <exception cref="EFrKindError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Kinds.FrKindFromCode: unknown FIELD_KIND code %d</exception>
/// <remarks>
/// 1.61: a stored row also carries its placement (ContainerName, RowIndex, ColIndex, Layout; empty on a
/// schema-6 repository).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.GridModel.FrUnboundKindFromName, DRagLint.FieldRepo.GridModel.LoadGridColumns, DRagLint.FieldRepo.Kinds.FrKindFromCode, DRagLint.Sql.WideBind.BindText, System.Classes.TStrings.SetTextStr, System.SysUtils.SameText/2</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 73 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.FrUnboundKindFromName"/>
/// <seealso cref="DRagLint.FieldRepo.GridModel.LoadGridColumns"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.FrKindFromCode"/>
/// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadGridWriteRows(pConn: TFDConnection; const pFormName, pViewName, pTableName: string): TArray<TGridWriteRow>;

/// <summary>The bands or layout groups the repository holds for a view: TGridWriteRequest.Containers of a banded or
/// layout view.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pFormName">FORM_NAME.</param>
/// <param name="pViewName">VIEW_NAME.</param>
/// <returns>The DL_GRID_CONTAINERS rows of the view (LoadGridContainers); empty when it has none.</returns>
/// <exception cref="EFrGridModelError">The repository is below schema 7: a banded or layout view is stored from schema
/// 7 on; run `repo migrate --apply`.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridModel.LoadGridContainers</para>
/// <para>Returns: LoadGridContainers(pConn, pFormName, pViewName)</para>
/// <seealso cref="DRagLint.FieldRepo.GridModel.LoadGridContainers"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadGridWriteContainers(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridContainer>;

/// <summary>Plans a write; nothing is written. 1.61: a TcxGridDBBandedTableView (TcxGridDBBandedColumn with
/// Position.BandIndex / ColIndex / RowIndex and the other Position.* lines of the row; a band the view lacks becomes a
/// new Bands item, with every band below its index) and a TcxGridDBLayoutView (TcxGridDBLayoutViewItem plus its
/// TcxGridLayoutItem with Parent = the group; a missing group, and its missing parent groups, are created) are views
/// of the slice; a column without placement is added without a band / layout item, and its change's note says so
/// (REVFIX-161). An unbound graphic item of a layout view gets its OnCustomDrawCell handler like any other view.</summary>
/// <param name="pForm">The form: DFM bytes, and the unit's bytes when there is a unit.</param>
/// <param name="pRequest">The view and the rows offered.</param>
/// <returns>The plan: one insert per row the view has no column for, in row order (Q160-5 A: an existing column is
/// never changed, nothing is deleted). A cxGrid column stands for a row when its DataBinding.FieldName is the row's
/// field, or its name is the row's ColumnName or the name a new column would get (view name + field); a TDBGrid item
/// when its FieldName is the field. A new TcxGridDBColumn is named the row's ColumnName, else view name + field (only
/// identifier characters), a number added until no component and no token of the unit has the name; its block
/// states Caption, DataBinding.FieldName (a field only), the editor (only when another item of the DFM already states
/// that PropertiesClassName, else Notes says it was left out), `Options.Editing = False` for a calculated field (1.64:
/// read-only; 1.65: also an internal-calculated or aggregate field and an unbound entry), the handlers, Width; it is
/// declared in the form class after the view's columns. A lookup field's column gets no editor of its own unless the
/// repository stores one (the grid takes the list from the field's lookup definition). An aggregate field's change
/// has a note (every row shows the same value). An unbound entry with code gets OnGetDisplayText / OnCustomDrawCell =
/// COLUMN + event (without On), a new method whose body is the region `repo handlers` writes. A TDBGrid gets `Columns`
/// items with FieldName, `ReadOnly = True` for a calculated, internal-calculated or aggregate field (1.64 / 1.65),
/// Title.Caption, Width (Columns is added when the grid has none). BLOCKED: an unbound entry on a TDBGrid
/// ("TDBGrid has no unbound column"); a cxGrid column without a unit that declares the form class, in a view the DFM
/// inherits, with a handler name the unit has, a handler whose types the interface uses clause lacks
/// (cxGridCustomTableView; cxGraphics for OnCustomDrawCell) or whose code names a field the dataset does not have.
/// A row whose field the dataset's persistent fields lack gets a note. 1.62 GRIDPROP: a banded column the repository
/// places in no band is PLACED -- in the band of the last existing column that has one (else Band0, made when the view
/// has no Bands), ColIndex after the last column of row 0 of that band (counting the columns the plan adds), RowIndex 0
/// -- and its note says so. With pRequest.Columns the plan also holds, after the inserts, one unchecked property row per
/// property of a selected existing column that differs from the repository (PropRows; REPORT-0 section 3: Caption /
/// Title.Caption, Width (not on a layout view), PropertiesClassName and each Properties.* line (a DL_GRID_COLUMNS row
/// only), Position.BandIndex / ColIndex / RowIndex and the other Position.* lines (a banded view, a placed row only)),
/// the selection and the DfmText hunks. A property row is blocked in an inherited view, for an editor class no item of
/// the form uses, for a band the view lacks, and when the edit raises EDfmWriteError on a scratch copy; a missing unit
/// does not block it.</returns>
/// <exception cref="EGridWriteError">The form has no such component, it is not a TcxGridDBTableView / TDBGrid, or it
/// belongs to a frame instance.</exception>
/// <exception cref="EGridWriteSelectError">pRequest.Columns names a column the view does not have.</exception>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.LoadRequest (DRagLint.CLI.RepoGridWrite.pas), DRagLint.CLI.RepoGridWrite.RunOptions (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Create, DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Plan</para>
/// <para>Returns: VPlanner.Plan(pRequest)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Plan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanGridWrite(const pForm: TGridCopyForm; const pRequest: TGridWriteRequest): TGridWritePlan;

/// <summary>The ids of the changes a plan applies by default: every insert that is not blocked (1.62: never a property
/// row -- `--apply` alone adds columns only).</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>The ids in order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.ChosenIds (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWrite.IsPropId</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.IsPropId"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GridWriteDefaultIds(const pPlan: TGridWritePlan): TArray<Integer>;

/// <summary>Resolves the lines of a --select file against a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pLines">One id per line, or `all`; blank lines and lines starting `#` are ignored, except
/// `# plan ID`, which must name this plan.</param>
/// <returns>The chosen ids in order, without duplicates.</returns>
/// <exception cref="EGridWriteError">A `# plan` line names another plan.</exception>
/// <exception cref="EFrChangeSetError">An unknown id, a bad line, or a blocked change named by id.</exception>
/// <exception cref="EGridWriteSelectError">1.62: a property row is chosen without a row it requires.</exception>
/// <remarks>
/// `all` takes the property rows too (ChangeSet semantics).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.ChosenIds (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.SelectChanges, DRagLint.FieldRepo.GridWrite.CheckRequires, System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.SelectChanges"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.CheckRequires"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectGridWrite(const pPlan: TGridWritePlan; const pLines: TArray<string>): TArray<Integer>;

/// <summary>The new bytes of the files a plan changes; no file is written.</summary>
/// <param name="pPlan">A plan of PlanGridWrite.</param>
/// <param name="pIds">The ids of the changes to apply (GridWriteDefaultIds, SelectGridWrite).</param>
/// <returns>One output per changed file (the DFM; the unit when a cxGrid column is added), OldBytes = the plan's
/// bytes; empty when pIds is empty. Pass it to WriteOutputs.</returns>
/// <exception cref="EGridWriteError">An id the plan does not have, or a blocked change.</exception>
/// <exception cref="EGridWriteSelectError">1.62: a property row without a row it requires.</exception>
/// <exception cref="EDfmWriteError">The text around a change is not one item per line, or the RTL cannot convert the
/// new DFM text to binary (the new bytes are checked before they are returned).</exception>
/// <remarks>
/// 1.62: the chosen property rows are recorded first on the same document (a column's editor rows as one
/// SetEditor; a TDBGrid's rows and new items as one Columns value), then the new columns. Property rows alone leave the
/// unit as it is (no unit output).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.RunOptions (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmTextToBinary, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject, DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Output, DRagLint.FieldRepo.GridEventRegion.ApplyGridEventJobs, DRagLint.FieldRepo.GridWrite.AddPlacementObjects, DRagLint.FieldRepo.GridWrite.CheckIds, DRagLint.FieldRepo.GridWrite.IndexOfId, DRagLint.FieldRepo.GridWriteProps.RecordPropEdits</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 104 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmTextToBinary"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyGridWrite(const pPlan: TGridWritePlan; const pIds: TArray<Integer>): TArray<TDfmwOutput>;

/// <summary>A plan as ASCII text.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`# plan ID`, `write-grid TABLE -> VIEW (CLASS) in FILE: N changes, B blocked`, the lines of
/// RenderChangeSetText (direction repo-to-dfm), a `  NOTE: text` line after a change that has a note, then one
/// `NOTE: text` line per remark.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.PrintResult (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.RenderChangeSetText, DRagLint.FieldRepo.GridWrite.BlockedCount, DRagLint.FieldRepo.GridWrite.PlanClassName, System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.RenderChangeSetText"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.BlockedCount"/>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.PlanClassName"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderGridWriteText(const pPlan: TGridWritePlan): TArray<string>;

/// <summary>A plan as the JSON object of CONTRACTS.md section 5, without the run fields.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`{"verb":"write-grid","plan","form","dfm","view","class","table","columns":[..],"changeSet":{..},
/// "notes":[..],"remarks":[..]}` on one line; a column is `{"column","index","field","caption","width",
/// "propertiesClass","properties","events":[{"event","handler"}],"unbound","new"}`; changeSet is RenderChangeSetJson
/// verbatim; notes has one string per change. 1.62 GRIDPROP (frozen in REPORT-0 section 2): `selection` (column
/// names), `propertyChanges` ([{"id","column","field","property","op","current","repository","source","group",
/// "requires" (only when non-empty),"blocked","note"}]) and `dfmText` ([{"object","class","before":[lines],
/// "hunks":[{"id","from","to","lines"}]}]) -- always present, empty without --columns; the plan id leaves them out
/// then, so it is the 1.61 one.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.PrintResult (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWrite.PlanJson</para>
/// <para>Returns: PlanJson(pPlan, True)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.PlanJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderGridWriteJson(const pPlan: TGridWritePlan): string;

/// <summary>1.63 FR3-WRITE: expands the field macros of a stored grid-event body in the FDGridProvider dialect. A
/// provider row holds values, not TField objects: `{{F}}` becomes `TFDGPGridTableView(VIEW).FieldValue(RECORD, 'F')`
/// (a Variant; Null when the row or the field is absent; works for the memtable and the flat-buffer source).</summary>
/// <param name="pBody">The stored body (GRID_DRAWCELL_BODY / GRID_DISPLAYTEXT_BODY) with `{{FIELD}}` macros.</param>
/// <param name="pView">Pascal expression of the grid view in the handler, e.g. `Sender` (OnCustomDrawCell) or
/// `Sender.GridView` (OnGetDisplayText).</param>
/// <param name="pRecord">Pascal expression of the drawn / displayed record, e.g. `AViewInfo.GridRecord` or `ARecord`.</param>
/// <param name="pFields">The fields of the table a macro may name (case-insensitive); the macro keeps its spelling.</param>
/// <param name="pCode">Receives the expanded code (no macro left); '' when the result is False.</param>
/// <param name="pReason">Receives why the body cannot be expanded; '' when the result is True.</param>
/// <returns>True when every macro was expanded. The member after a macro maps as TField would read it, Null-safe:
/// `.Value` / `.AsVariant` = the value, `.IsNull` = `VarIsNull(v)`, `.AsString` / `.Text` / `.DisplayText` =
/// `VarToStr(v)`, `.AsInteger` / `.AsLargeInt` / `.AsFloat` / `.AsCurrency` / `.AsBoolean` / `.AsDateTime` = the value
/// converted, 0 / False when Null (Delphi 13 `if` expression); a macro with no member is the Variant itself.</returns>
/// <remarks>
/// False (the reason names it) for: a macro that is written (`{{F}} :=`, `{{F}}.AsX :=`: grid events read the
/// row), any other member (`.Clear`, `.FieldName`, ...), a field pFields lacks, `{{ALIAS.F}}` (as the TField dialect:
/// not before repo compose-sql) and a malformed macro. A macro in a string or a comment is text. Pure; the caller
/// checks that the unit uses `System.Variants` when the code calls VarIsNull / VarToStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventGen.TEventGenPlanner.ProviderCode (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ProviderCode (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.GridWrite.ProviderMacroText, DRagLint.FieldRepo.Kinds.ForeignMacros, DRagLint.FieldRepo.Kinds.ParseMacros, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.QuotedStr, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: False; True</para>
/// <para>Catches: EFrKindError (swallowed)</para>
/// <para>Mutates: pCode (out), pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWrite.ProviderMacroText"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ForeignMacros"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ParseMacros"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProviderMacroBody(const pBody, pView, pRecord: string; const pFields: TArray<string>;
  out pCode, pReason: string): Boolean;

implementation

uses
  DRagLint.Sql.WideBind,
  System.StrUtils,
  System.RegularExpressions,
  System.Hash,
  System.JSON,
  System.Math,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.FieldRepo.GridEventRegion,
  DRagLint.FieldRepo.GridWriteProps; // dl:unit DRagLint.FieldRepo.GridWriteProps accepted -- the cx property names and item-open line are GridWriteProps' DFM vocabulary; GridWrite plans with the same names it writes

const
  PLAN_ID_LENGTH = 16;
  EVENT_PREFIX = 'On';
  EVENT_PREFIX_LENGTH = 2;
  KIND_OBJECT = 'object';
  KIND_INLINE = 'inline';
  CLASS_DB_COLUMN = 'TcxGridDBColumn';
  CLASS_BANDED_COLUMN = 'TcxGridDBBandedColumn';
  CLASS_LAYOUT_ITEM = 'TcxGridDBLayoutViewItem';
  CLASS_LAYOUT_BOX = 'TcxGridLayoutItem';
  CLASS_LAYOUT_GROUP = 'TdxLayoutGroup';
  CLASS_DBGRID_COLUMN = 'TColumn';
  CLASS_LAYOUT_AUTO_GROUP = 'TdxLayoutAutoCreatedGroup';
  AUTO_CREATED_LINE = '^\s*AutoCreated\s*=\s*True\s*$';
  COLUMN_CLASS: array[TFrGridViewClass] of string = (CLASS_DB_COLUMN, '', CLASS_BANDED_COLUMN, CLASS_LAYOUT_ITEM);
  UNIT_BANDED = 'cxGridDBBandedTableView';
  UNIT_LAYOUT_VIEW = 'cxGridDBLayoutView';
  UNIT_LAYOUT_BOX = 'cxGridLayoutView';
  UNIT_LAYOUT_GROUP = 'dxLayoutContainer';
  BAND_PREFIX = 'Band';
  PROP_BANDS = 'Bands';
  { REVFIX-161: the plan says when the repository places a column of a banded / layout view nowhere. }
  NOTE_NO_GROUP = 'no layout group in the repository (DL_GRID_COLUMNS): written without a LayoutItem, the view does not show it until it is placed';
  PROP_LAYOUT_ITEM = 'LayoutItem';
  PROP_PARENT = 'Parent';
  PROP_INDEX = 'Index';
  PROP_GROUP_CAPTION = 'CaptionOptions.Text';
  PROP_GROUP_WIDTH = 'SizeOptions.Width';
  LAYOUT_ITEM_LINE = '^LayoutItem\s*=\s*(\S+)\s*$';
  LINE_EQ = ' = ';
  PROP_DATASET = 'DataSet';
  PROP_SOURCE: array[TFrGridViewClass] of string = ('DataController.DataSource', 'DataSource', 'DataController.DataSource',
    'DataController.DataSource');
  TABLE_PROPS: array[0..2] of string = ('UpdateOptions.UpdateTableName', 'UpdateTableName', 'TableName');
  EVENT_DRAW_CELL = 'OnCustomDrawCell';
  EVENT_DISPLAY_TEXT = 'OnGetDisplayText';
  PARAMS_DRAW_CELL = 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; ' +
    'var ADone: Boolean';
  PARAMS_DISPLAY_TEXT = 'Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string';
  { 1.63 FR3-WRITE: the FDGridProvider target and its macro dialect }
  FDGP_VIEW_CLASS = 'TFDGPGridTableView';
  FDGP_COLUMN_CLASS = 'TFDGPGridColumn';
  PROP_DESCRIBE_KEY = 'DescribeKey';
  DESCRIBE_TABLE = 'TABLE=';
  DESCRIBE_SEPARATOR = '|';
  FDGP_VALUE = 'TFDGPGridTableView(%s).FieldValue(%s, %s)';
  FDGP_DRAW_VIEW = 'Sender';
  FDGP_DRAW_RECORD = 'AViewInfo.GridRecord';
  FDGP_TEXT_VIEW = 'Sender.GridView';
  FDGP_TEXT_RECORD = 'ARecord';
  UNIT_VARIANTS: array[0..1] of string = ('System.Variants', 'Variants');
  VARIANT_CALLS: array[0..1] of string = ('VarIsNull(', 'VarToStr(');
  PAT_MEMBER = '^\s*\.\s*([A-Za-z_][A-Za-z0-9_]*)';
  PAT_WRITTEN = '^\s*:=';
  { a member after a provider macro and what it reads (%0:s = the Variant value of the row), Null-safe as TField reads }
  PROVIDER_MEMBERS: array[0..11, 0..1] of string = (
    ('Value', '%0:s'), ('AsVariant', '%0:s'), ('IsNull', 'VarIsNull(%0:s)'), ('AsString', 'VarToStr(%0:s)'),
    ('Text', 'VarToStr(%0:s)'), ('DisplayText', 'VarToStr(%0:s)'),
    ('AsInteger', '(if VarIsNull(%0:s) then 0 else Integer(%0:s))'),
    ('AsLargeInt', '(if VarIsNull(%0:s) then 0 else Int64(%0:s))'),
    ('AsFloat', '(if VarIsNull(%0:s) then 0 else Double(%0:s))'),
    ('AsCurrency', '(if VarIsNull(%0:s) then 0 else Currency(%0:s))'),
    ('AsBoolean', '(if VarIsNull(%0:s) then False else Boolean(%0:s))'),
    ('AsDateTime', '(if VarIsNull(%0:s) then 0 else TDateTime(%0:s))'));
  UNIT_CX_TABLE = 'cxGridCustomTableView';
  UNIT_CX_GRAPHICS = 'cxGraphics';
  UNIT_CX_TABLE_VIEW = 'cxGridTableView';
  KIND_SUFFIX: array[TFrFieldKind] of string = ('', ' (calculated)', ' (lookup)', ' (internal calculated)',
    ' (aggregate)', '');
  WHY_UNBOUND_DBGRID = 'TDBGrid has no unbound column';
  { 1.64 FR-TAILS: a new column of a calculated field is read-only (owner INBOX 2026-11-29 "calc -> read-only") }
  LINE_CX_READ_ONLY = 'Options.Editing = False';
  LINE_DBGRID_READ_ONLY = 'ReadOnly = True';
  { 1.65 FR165: every computed kind is read-only, and an unbound graphic / text entry too (it shows drawn or generated
    content, there is no value to edit); a lookup column is editable: the grid takes its list from the field }
  READ_ONLY_KINDS = [frkCalc, frkInternalCalc, frkAggregate, frkGraphical];
  NOTE_AGGREGATE = 'an aggregate field: every row shows the same value (of the dataset or its group); a footer ' +
    'summary may suit better';
  WHY_INHERITED = 'the grid view is inherited: its columns are in the ancestor''s DFM';
  WHY_NO_UNIT ='no unit: a new column needs its declaration in the form class';
  SQL_ROWS = 'SELECT "FIELD_NAME", "FIELD_KIND", "DISPLAY_LABEL", "DISPLAY_WIDTH", "UNBOUND_KIND", ' +
    '"GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
    'AND ("FIELD_KIND" IS NULL OR "FIELD_KIND" IN (1, 2, 3, 4, 5, 10)) ORDER BY rowid';
  { indexes into the fields of SQL_ROWS, in its column order }
  COL_NAME = 0;
  COL_KIND = 1;
  COL_UNBOUND = 2;
  COL_LABEL = 3;
  COL_WIDTH = 4;
  COL_TEXT = 5;
  COL_DRAW = 6;
  { 1.62 GRIDPROP: the placement of a banded column the repository places nowhere, and the property rows }
  NOTE_PLACED = 'no band in the repository (DL_GRID_COLUMNS): placed in %s after its last column -- move it in the designer if needed';
  SRC_GRID_CAPTION = 'DL_GRID_COLUMNS.CAPTION';
  SRC_GRID_WIDTH = 'DL_GRID_COLUMNS.WIDTH';
  SRC_DISPLAY_LABEL = 'DL_FIELDS_INFO.DISPLAY_LABEL';
  SRC_LONG_LABEL = 'DL_FIELDS_INFO.LONG_LABEL';
  SRC_DISPLAY_WIDTH = 'DL_FIELDS_INFO.DISPLAY_WIDTH';
  SRC_EDITOR_CLASS = 'DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME';
  SRC_EDITOR = 'DL_GRID_COLUMNS.PROPERTIES';
  SRC_CONTAINER = 'DL_GRID_COLUMNS.CONTAINER_NAME';
  SRC_COL_INDEX = 'DL_GRID_COLUMNS.COL_INDEX';
  SRC_ROW_INDEX = 'DL_GRID_COLUMNS.ROW_INDEX';
  SRC_LAYOUT = 'DL_GRID_COLUMNS.LAYOUT';
  GROUP_EDITOR = 'editor:';
  POSITION_PREFIX = 'Position.';
  SELECT_ALL = '*';
  OP_NAMES: array[TFrChangeOp] of string = ('insert', 'update', 'delete', 'add-column');
  WHY_EDITOR_UNUSED ='editor %s: no item of the form uses it, so the form may not load it (write it in the designer first)';
  WHY_NO_SUCH_BAND = 'the view has no %s: moving a column into a band the form lacks is not offered (add the band in the designer)';

function TGridWriteRow.IsUnbound: Boolean;
begin
  Result := UnboundKind <> fukNone;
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

{ The lines of a stored multi-line cell (LAYOUT, PROPERTIES); none for an empty cell. }
function CellLines(const pText: string): TArray<string>;
begin
  if Trim(pText) = '' then
    Exit(nil);
  Result := pText.Replace(CRLF, #10).Replace(#13, '').Split([#10]);
end;

{ The number n of a band key Band<n>. }
function BandNumber(const pName: string; out pIndex: Integer): Boolean;
begin
  Result := StartsText(BAND_PREFIX, pName) and TryStrToInt(pName.Substring(Length(BAND_PREFIX)), pIndex) and (pIndex >= 0)
    and SameText(FrBandContainerName(pIndex), pName);
end;

function IsPlacedView(pClass: TFrGridViewClass): Boolean;
begin
  Result := pClass in [fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView];
end;

{ The class the text and JSON name: TFDGPGridTableView for an FDGridProvider view (1.63), else the model's name. }
function PlanClassName(const pPlan: TGridWritePlan): string;
begin
  Result := if pPlan.Provider then FDGP_VIEW_CLASS else FrViewClassName(pPlan.ViewClass);
end;

{ ---- 1.62 GRIDPROP: values, editor entries, Columns items, hunks ---- }

{ The plan JSON; pProps = with selection, propertyChanges and dfmText. }
function PlanJson(const pPlan: TGridWritePlan; pProps: Boolean): string; forward;

{ True for the id of a property row (they follow the inserts). }
function IsPropId(const pPlan: TGridWritePlan; pId: Integer): Boolean;
begin
  Result := pId > Length(pPlan.Changes) - Length(pPlan.PropRows);
end;

function PropRowOf(const pPlan: TGridWritePlan; pId: Integer): TGridWritePropRow;
begin
  Result := pPlan.PropRows[pId - 1 - (Length(pPlan.Changes) - Length(pPlan.PropRows))];
end;

{ Every chosen property row comes with the rows it requires. }
procedure CheckRequires(const pPlan: TGridWritePlan; const pIds: TArray<Integer>);
var
  VId, VNeed: Integer;
begin
  for VId in pIds do
    if InRange(VId, 1, Length(pPlan.Changes)) and IsPropId(pPlan, VId) then
      for VNeed in PropRowOf(pPlan, VId).Requires do
        if IndexOfId(pIds, VNeed) < 0 then
          raise EGridWriteSelectError.CreateFmt('change %d (%s %s) requires change %d (%s): choose both', [VId,
            PropRowOf(pPlan, VId).Column, PropRowOf(pPlan, VId).PropertyName, VNeed, pPlan.Changes[VNeed - 1].Prop]);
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
    FBandCount: Integer;
    FDatasetName: string;
    FFields: TArray<TFrhField>;
    FTaken: TArray<string>;
    function Raw(pFrom, pTo: Integer): string;
    function IsEvent(const pProp: TDfmwProp; out pHandler: string): Boolean;
    function PropText(pObject: Integer; const pName: string): string;
    function Children(pObject: Integer): TArray<Integer>;
    procedure FindDataset;
    procedure ReadCxColumns;
    procedure ReadPlacement(pItem: Integer; var pInfo: TFrGridColumnInfo);
    procedure ReadBands;
    procedure ReadGridColumns;
    function UnitProblem: string;
    function UnitLacks(const pUnit: string): string;
    function FindContainer(const pName: string; pKind: TFrContainerKind): Integer;
    function BandItem(pIndex: Integer; var pStep: TGridWriteStep): string;
    function PlanBanded(const pRow: TGridWriteRow; var pStep: TGridWriteStep): string;
    function PlanGroups(const pName: string; var pStep: TGridWriteStep): string;
    function PlanLayout(const pRow: TGridWriteRow; var pStep: TGridWriteStep): string;
    procedure CollectContainers;
    function NameTaken(const pName: string): Boolean;
    function NewName(const pBase: string): string;
    function DefaultName(const pRow: TGridWriteRow): string;
    function StandingColumn(const pRow: TGridWriteRow): Integer;
    procedure PlanEntryUpdates(pColumn: Integer; const pRow: TGridWriteRow);
    function EditorUsed(const pClass: string): Boolean;
    function LacksField(const pRow: TGridWriteRow): Boolean;
    function FieldNote(const pRow: TGridWriteRow): string;
    procedure UncheckLacking(pChangeId: Integer; const pRow: TGridWriteRow);
    function AddChange(const pTarget, pProp, pNew, pBlocked, pNote: string): Integer;
    procedure AddColumnInfo(const pName: string; const pRow: TGridWriteRow; const pEvents: TArray<TFrColumnEvent>;
      const pEditorClass, pEditor: string);
    function PlanHandler(const pColumn, pEvent, pBody: string; out pHandler: TGridWriteHandler): string;
    function PlanProviderHandler(const pColumn, pEvent, pBody: string; var pHandler: TGridWriteHandler): string;
    function ProviderCode(const pEvent, pBody: string; out pCode: string): string;
    procedure AddCxRow(pRow: TGridWriteRow);
    procedure AddGridRow(const pRow: TGridWriteRow);
    procedure PlaceBandless(var pRow: TGridWriteRow);
    function SelectedColumns: TArray<Integer>;
    function RowOfColumn(pColumn: Integer; out pRow: TGridWriteRow): Boolean;
    function AddPropRow(const pBase: TGridWritePropRow; const pProp: string; pOp: TFrChangeOp;
      const pCurrent, pRepository, pSource, pLiteral, pWhy: string): Integer;
    procedure Require(const pIds: TArray<Integer>);
    procedure PlanEditorRows(const pBase: TGridWritePropRow; pObject: Integer; const pRow: TGridWriteRow);
    procedure PlanPositionRows(const pBase: TGridWritePropRow; pObject: Integer; const pRow: TGridWriteRow);
    function HasHeaderHint: Boolean;
    procedure PlanColumnProps(pColumn: Integer; const pRow: TGridWriteRow);
    function ChosenWith(pIndex: Integer): TArray<TGridWritePropRow>;
    function ScratchLines(const pRows: TArray<TGridWritePropRow>; const pObject: string): TArray<string>;
    procedure BlockRow(pIndex: Integer; const pWhy: string);
    function TextIndex(const pObject: string): Integer;
    procedure CheckPropRows;
    procedure AddInsertTexts;
    procedure PlanProps;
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

function TGridWritePlanner.IsEvent(const pProp: TDfmwProp; out pHandler: string): Boolean;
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
  { 1.63 FR3-WRITE: an FDGridProvider view is a table view whose columns are TFDGPGridColumn }
  FPlan.Provider := SameText(FDoc.Objects[FView].ObjClass, FDGP_VIEW_CLASS);
  if FPlan.Provider then
    FPlan.ViewClass := fgvCxGridDBTableView
  else if not FrViewClassFromName(FDoc.Objects[FView].ObjClass, FPlan.ViewClass) then
  begin
    if pRaise then
      raise EGridWriteError.Create(FForm.DfmFile + ': ' + pName + ' is a ' + FDoc.Objects[FView].ObjClass
        + ', not a TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView, TFDGPGridTableView or TDBGrid');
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
  { 1.63 FR3-WRITE: an FDGP view has no design-time dataset; its DescribeKey names the table (TABLE=X|...) }
  if FPlan.Provider then
    for VProp in PropText(FView, PROP_DESCRIBE_KEY).Split([DESCRIBE_SEPARATOR]) do
      if VProp.Trim.StartsWith(DESCRIBE_TABLE, True) then
        Exit(UpperCase(VProp.Trim.Substring(Length(DESCRIBE_TABLE)).Trim));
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
    if IsPlacedView(FPlan.ViewClass) and not SameText(FDoc.Objects[VItem].ObjClass, COLUMN_CLASS[FPlan.ViewClass]) then
      Continue;
    VInfo := Default(TFrGridColumnInfo);
    VInfo.ViewClass := FPlan.ViewClass;
    VInfo.Column.FormName := FPlan.FormName;
    VInfo.Column.ViewName := FPlan.Request.View;
    VInfo.Column.TableName := FPlan.Request.TableName;
    VInfo.Column.ColumnName := FDoc.Objects[VItem].Name;
    ReadPlacement(VItem, VInfo);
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

{ The band (Position.BandIndex, row, column) of an existing banded column, or the group of an existing layout item's
  TcxGridLayoutItem; nothing for a table view. }
procedure TGridWritePlanner.ReadPlacement(pItem: Integer; var pInfo: TFrGridColumnInfo);
var
  VBand, VBox: Integer;
begin
  if FPlan.ViewClass = fgvCxGridDBBandedTableView then
  begin
    VBand := StrToIntDef(PropText(pItem, PROP_BAND_INDEX), -1);
    if VBand >= 0 then
    begin
      pInfo.ContainerName := FrBandContainerName(VBand);
      pInfo.RowIndex := StrToIntDef(PropText(pItem, PROP_ROW_INDEX), 0);
      pInfo.ColIndex := StrToIntDef(PropText(pItem, PROP_COL_INDEX), 0);
    end;
  end
  else if FPlan.ViewClass = fgvCxGridDBLayoutView then
  begin
    VBox := FDoc.FindObject(PropText(pItem, PROP_LAYOUT_ITEM), '');
    if VBox >= 0 then
      pInfo.ContainerName := PropText(VBox, PROP_PARENT);
  end;
end;

{ How many items the view's Bands has: the new bands start at that index. }
procedure TGridWritePlanner.ReadBands;
var
  VProp: TDfmwProp;
  VLine: string;
begin
  FBandCount := 0;
  for VProp in FDoc.Objects[FView].Props do
    if SameText(VProp.Name, PROP_BANDS) then
      for VLine in Raw(VProp.ValueStart, VProp.ValueEnd).Split([#10]) do
        if TRegEx.IsMatch(VLine, ITEM_OPEN_LINE, [roIgnoreCase]) then
          Inc(FBandCount);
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
      except  // not swallowed -- the message becomes the Blocked reason of every new column of the plan
        on E: EDfmWriteError do
          FUnitProblem := E.Message;
      end;
  end;
  Result := FUnitProblem;
end;

{ Why the unit cannot hold a class of pUnit ('' = it can, or there is no unit check to make). }
function TGridWritePlanner.UnitLacks(const pUnit: string): string;
begin
  Result := '';
  if (pUnit <> '') and (FUnit <> nil) and not FUnit.UsesAny([pUnit]) then
    Result := 'the interface section of the unit does not use ' + pUnit;
end;

{ The index in the request's containers of the container of this name and kind; -1 = none. }
function TGridWritePlanner.FindContainer(const pName: string; pKind: TFrContainerKind): Integer;
var
  VI: Integer;
begin
  for VI := 0 to High(FPlan.Request.Containers) do
    if (FPlan.Request.Containers[VI].Kind = pKind) and SameText(FPlan.Request.Containers[VI].Name, pName) then
      Exit(VI);
  Result := -1;
end;

{ The Bands item Band<pIndex>: from its DL_GRID_CONTAINERS row (Caption, the other lines, parent band, Width), else an
  empty item. The result is why it cannot be written. }
function TGridWritePlanner.BandItem(pIndex: Integer; var pStep: TGridWriteStep): string;
var
  VAt, VParent: Integer;
  VBand: TGridWriteBand;
  VCont: TFrGridContainer;
  VLine: string;
begin
  Result := '';
  VBand.Index := pIndex;
  VBand.Lines := ['item'];
  VCont := Default(TFrGridContainer);
  VCont.FormName := FPlan.FormName;
  VCont.ViewName := FPlan.Request.View;
  VCont.Name := FrBandContainerName(pIndex);
  VCont.Kind := fckBand;
  VCont.Index := pIndex;
  VAt := FindContainer(VCont.Name, fckBand);
  if VAt >= 0 then
  begin
    VCont := FPlan.Request.Containers[VAt];
    if VCont.Caption <> '' then
      VBand.Lines := VBand.Lines + [STEP + PROP_CAPTION + ' =' + DfmStringLiteral(VCont.Caption)];
    { REVFIX-161: Position.BandIndex first -- the band's Position.ColIndex / RowIndex (in PROPERTIES) are read relative
      to the parent band, as the IDE streams them. }
    if VCont.ParentName <> '' then
    begin
      if not BandNumber(VCont.ParentName, VParent) then
        Exit('band ' + VCont.Name + ' sits in ' + VCont.ParentName + ', which is no band (Band<n>)');
      VBand.Lines := VBand.Lines + [STEP + PROP_BAND_INDEX + LINE_EQ + IntToStr(VParent)];
    end;
    for VLine in CellLines(VCont.Properties) do
      VBand.Lines := VBand.Lines + [STEP + VLine];
    if VCont.Width > 0 then
      VBand.Lines := VBand.Lines + [STEP + PROP_WIDTH + LINE_EQ + IntToStr(VCont.Width)];
  end;
  VBand.Lines := VBand.Lines + ['end'];
  pStep.Bands := pStep.Bands + [VBand];
  pStep.Containers := pStep.Containers + [VCont];
end;

{ Banded column: Position.BandIndex / ColIndex / the other Position.* lines / RowIndex, and the Bands items from the
  first the view lacks up to the band of the column (and the parent bands those need). }
function TGridWritePlanner.PlanBanded(const pRow: TGridWriteRow; var pStep: TGridWriteStep): string;
var
  VBand, VIndex, VMax, VParent, VAt: Integer;
  VLine: string;
begin
  Result := UnitLacks(UNIT_BANDED);
  if pRow.ContainerName = '' then
  begin
    for VLine in CellLines(pRow.Layout) do
      pStep.Lines := pStep.Lines + [STEP + VLine];
    Exit;
  end;
  if not BandNumber(pRow.ContainerName, VBand) then
    Exit(pRow.ContainerName + ' is no band (Band<n>) of a banded view');
  pStep.Lines := pStep.Lines + [STEP + PROP_BAND_INDEX + LINE_EQ + IntToStr(VBand)];
  if pRow.ColIndex <> 0 then
    pStep.Lines := pStep.Lines + [STEP + PROP_COL_INDEX + LINE_EQ + IntToStr(pRow.ColIndex)];
  for VLine in CellLines(pRow.Layout) do
    pStep.Lines := pStep.Lines + [STEP + VLine];
  if pRow.RowIndex <> 0 then
    pStep.Lines := pStep.Lines + [STEP + PROP_ROW_INDEX + LINE_EQ + IntToStr(pRow.RowIndex)];
  VMax := VBand;
  VIndex := FBandCount;
  while (VIndex <= VMax) and (Result = '') do
  begin
    Result := BandItem(VIndex, pStep);
    VAt := FindContainer(FrBandContainerName(VIndex), fckBand);
    if (VAt >= 0) and BandNumber(FPlan.Request.Containers[VAt].ParentName, VParent) and (VParent > VMax) then
      VMax := VParent;
    Inc(VIndex);
  end;
end;

{ The TdxLayoutGroup blocks the group chain of pName lacks, root first. The result is why it cannot be written. }
function TGridWritePlanner.PlanGroups(const pName: string; var pStep: TGridWriteStep): string;
var
  VChain: TArray<TFrGridContainer>;
  VName, VLine: string;
  VObject, VAt, VGuard: Integer;
  VCont: TFrGridContainer;
  VBlock: TGridWriteBlock;
begin
  Result := '';
  VChain := nil;
  VName := pName;
  VGuard := Length(FPlan.Request.Containers);
  while VName <> '' do
  begin
    VObject := FDoc.FindObject(VName, '');
    if VObject >= 0 then
    begin
      if MatchText(FDoc.Objects[VObject].ObjClass, [CLASS_LAYOUT_GROUP, CLASS_LAYOUT_AUTO_GROUP]) then
        Break;
      Exit(VName + ' is a ' + FDoc.Objects[VObject].ObjClass + ', not a layout group');
    end;
    VAt := FindContainer(VName, fckGroup);
    Dec(VGuard);
    if (VAt < 0) or (VGuard < 0) then
      Exit('the layout group ' + VName + ' is not in the repository (DL_GRID_CONTAINERS) and the form has none');
    if (FUnit <> nil) and (FUnit.Mentions(VName) > 0) then
      Exit('the unit already mentions the layout group ' + VName);
    VChain := [FPlan.Request.Containers[VAt]] + VChain;
    VName := FPlan.Request.Containers[VAt].ParentName;
  end;
  for VCont in VChain do
  begin
    VBlock := Default(TGridWriteBlock);
    VBlock.Name := VCont.Name;
    { REVFIX-161: read-grid stores an auto-created group with its AutoCreated = True line; it is written back as one. }
    VBlock.ObjClass := if TRegEx.IsMatch(VCont.Properties, AUTO_CREATED_LINE, [roIgnoreCase, roMultiLine]) then CLASS_LAYOUT_AUTO_GROUP
      else CLASS_LAYOUT_GROUP;
    VBlock.Lines := ['object ' + VCont.Name + ': ' + VBlock.ObjClass];
    if VCont.ParentName <> '' then
      VBlock.Lines := VBlock.Lines + [STEP + PROP_PARENT + LINE_EQ + VCont.ParentName];
    if VCont.Caption <> '' then
      VBlock.Lines := VBlock.Lines + [STEP + PROP_GROUP_CAPTION + ' =' + DfmStringLiteral(VCont.Caption)];
    for VLine in CellLines(VCont.Properties) do
      VBlock.Lines := VBlock.Lines + [STEP + VLine];
    if VCont.Width > 0 then
      VBlock.Lines := VBlock.Lines + [STEP + PROP_GROUP_WIDTH + LINE_EQ + IntToStr(VCont.Width)];
    VBlock.Lines := VBlock.Lines + [STEP + PROP_INDEX + LINE_EQ + IntToStr(VCont.Index), 'end'];
    pStep.Groups := pStep.Groups + [VBlock];
    pStep.Containers := pStep.Containers + [VCont];
  end;
  if Length(VChain) > 0 then
    Result := UnitLacks(UNIT_LAYOUT_GROUP);
end;

{ Layout view item: `LayoutItem = NAME` and the TcxGridLayoutItem of that name (Parent = the group, the other lines of
  the repository's LAYOUT); nothing when the repository holds no placement for the column. }
function TGridWritePlanner.PlanLayout(const pRow: TGridWriteRow; var pStep: TGridWriteStep): string;
var
  VLine: string;
  VMatch: TMatch;
  VBox: TGridWriteBlock;
  VBoxName: string;
  VRest: TArray<string>;
begin
  Result := UnitLacks(UNIT_LAYOUT_VIEW);
  if (pRow.ContainerName = '') and (Trim(pRow.Layout) = '') then
    Exit;
  VBoxName := '';
  VRest := nil;
  for VLine in CellLines(pRow.Layout) do
  begin
    VMatch := TRegEx.Match(VLine, LAYOUT_ITEM_LINE, [roIgnoreCase]);
    if VMatch.Success then
      VBoxName := VMatch.Groups[1].Value
    else
      VRest := VRest + [STEP + VLine];
  end;
  VBox := Default(TGridWriteBlock);
  VBox.ObjClass := CLASS_LAYOUT_BOX;
  VBox.Name := NewName(if VBoxName <> '' then VBoxName else FPlan.Request.View + PROP_LAYOUT_ITEM);
  VBox.Lines := ['object ' + VBox.Name + ': ' + CLASS_LAYOUT_BOX];
  if pRow.ContainerName <> '' then
  begin
    Result := Joined(Result, PlanGroups(pRow.ContainerName, pStep));
    VBox.Lines := VBox.Lines + [STEP + PROP_PARENT + LINE_EQ + pRow.ContainerName];
  end;
  VBox.Lines := VBox.Lines + VRest + ['end'];
  pStep.Boxes := pStep.Boxes + [VBox];
  pStep.Lines := pStep.Lines + [STEP + PROP_LAYOUT_ITEM + LINE_EQ + VBox.Name];
  Result := Joined(Result, UnitLacks(UNIT_LAYOUT_BOX));
end;

{ The bands and groups of the steps that are not blocked, each once: bands by index, groups root first. }
procedure TGridWritePlanner.CollectContainers;
var
  VStep: TGridWriteStep;
  VCont, VOld: TFrGridContainer;
  VAt: Integer;
  VKnown: Boolean;
begin
  FPlan.Containers := nil;
  for VStep in FPlan.Steps do
    for VCont in VStep.Containers do
    begin
      VKnown := False;
      for VOld in FPlan.Containers do
        VKnown := VKnown or ((VOld.Kind = VCont.Kind) and SameText(VOld.Name, VCont.Name));
      if VKnown then
        Continue;
      VAt := Length(FPlan.Containers);
      if VCont.Kind = fckBand then
        while (VAt > 0) and (FPlan.Containers[VAt - 1].Kind = fckBand) and (FPlan.Containers[VAt - 1].Index > VCont.Index) do
          Dec(VAt);
      Insert(VCont, FPlan.Containers, VAt);
    end;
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

{ The column of the view (as the DFM has it) that stands for the row; -1 = none. }
function TGridWritePlanner.StandingColumn(const pRow: TGridWriteRow): Integer;
var
  VColumn: TFrGridColumn;
begin
  for Result := 0 to High(FPlan.Columns) do
  begin
    VColumn := FPlan.Columns[Result].Column;
    if SameText(VColumn.FieldName, pRow.FieldName) then
      Exit;
    if (FPlan.ViewClass <> fgvDBGrid) and not FPlan.IsNew[Result]
      and (SameText(VColumn.ColumnName, DefaultName(pRow))
        or ((pRow.ColumnName <> '') and SameText(VColumn.ColumnName, pRow.ColumnName))) then
      Exit;
  end;
  Result := -1;
end;

{ 1.69: an unbound entry whose column exists: the stored code of each event whose handler holds its DLFR region is
  compared with that region (repo gen-events sees the columns of fields only). A handler without one is the user's. }
procedure TGridWritePlanner.PlanEntryUpdates(pColumn: Integer; const pRow: TGridWriteRow);
var
  VEvent: TFrColumnEvent;
  VUpdate: TGridWriteUpdate;
  VName, VBody, VCode, VNote, VBlocked: string;
  VState: TFrGridEventState;
begin
  if not pRow.IsUnbound or FPlan.IsNew[pColumn] or (UnitProblem <> '') then
    Exit;
  VName := FPlan.Columns[pColumn].Column.ColumnName;
  for VEvent in FPlan.Columns[pColumn].Events do
  begin
    VBody := if SameText(VEvent.Event, EVENT_DRAW_CELL) then pRow.DrawCellBody
      else if SameText(VEvent.Event, EVENT_DISPLAY_TEXT) then pRow.DisplayTextBody else '';
    if Trim(VBody) = '' then
      Continue;
    VBlocked := if FPlan.Provider then ProviderCode(VEvent.Event, VBody, VCode) else '';
    if not FPlan.Provider then
      VCode := VBody;
    VUpdate.Job := GridEventJob(FFormClass, VEvent.Handler, VName, VEvent.Event,
      if SameText(VEvent.Event, EVENT_DRAW_CELL) then PARAMS_DRAW_CELL else PARAMS_DISPLAY_TEXT, FFields);
    if (VBlocked = '') and not EventRegionContent(if FPlan.Provider then nil else FFields, VCode, VUpdate.Job.Content, VBlocked)
      and (VBlocked = '') then
      VBlocked := 'the ' + VEvent.Event + ' code cannot be generated';
    VState := GridEventState(FForm.UnitBytes, FForm.UnitFile, VUpdate.Job, VNote);
    if VState in [gesOwn, gesCurrent] then
      Continue;
    if (VBlocked = '') and (VState = gesBlocked) then
      VBlocked := VNote;
    VUpdate.ChangeId := AddChange(VName, VEvent.Event, VEvent.Handler, VBlocked, if VBlocked = '' then VNote else '');
    FPlan.Changes[High(FPlan.Changes)].Op := fcoUpdate;
    FPlan.Changes[High(FPlan.Changes)].OldValue := VEvent.Handler;
    if VBlocked = '' then
      FPlan.Updates := FPlan.Updates + [VUpdate];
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

{ The dataset has persistent fields and this is none of them: at run time it has no other. }
function TGridWritePlanner.LacksField(const pRow: TGridWriteRow): Boolean;
var
  VField: TFrhField;
begin
  Result := not pRow.IsUnbound and (FFields <> nil);
  for VField in FFields do
    Result := Result and not SameText(VField.Column, pRow.FieldName);
end;

function TGridWritePlanner.FieldNote(const pRow: TGridWriteRow): string;
begin
  Result := if LacksField(pRow) then FDatasetName + ' has no persistent field ' + pRow.FieldName
    + ': the column shows nothing until it has (Write Field Info into Dataset)' else '';
end;

{ A column of a field the dataset does not have is a choice, never the default (2.13.1). }
procedure TGridWritePlanner.UncheckLacking(pChangeId: Integer; const pRow: TGridWriteRow);
begin
  if LacksField(pRow) then
    FPlan.Changes[pChangeId - 1].Checked := False;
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
  if IsPlacedView(FPlan.ViewClass) then
  begin
    VInfo.ContainerName := pRow.ContainerName;
    VInfo.RowIndex := pRow.RowIndex;
    VInfo.ColIndex := pRow.ColIndex;
    VInfo.Layout := pRow.Layout;
  end;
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
  if FPlan.Provider then
    Exit(PlanProviderHandler(pColumn, pEvent, pBody, pHandler));
  if not NewHandlerRegion(FFields, pColumn, pEvent, pBody, CRLF, pHandler.Body, Result) then
    Exit(if Result = '' then 'the ' + pEvent + ' code cannot be generated' else Result);
  Result := '';
end;

{ 1.63 FR3-WRITE: the body of a handler of an FDGP column -- the macros in the provider dialect (ProviderMacroBody),
  the view and record of the event's parameters; the result is why it cannot be written ('' = it can). }
function TGridWritePlanner.PlanProviderHandler(const pColumn, pEvent, pBody: string;
  var pHandler: TGridWriteHandler): string;
var
  VCode: string;
begin
  Result := ProviderCode(pEvent, pBody, VCode);
  if Result <> '' then
    Exit;
  if not NewHandlerRegion(nil, pColumn, pEvent, VCode, CRLF, pHandler.Body, Result) then
    Exit(if Result = '' then 'the ' + pEvent + ' code cannot be generated' else Result);
  Result := '';
end;

{ The macros of a stored body in the provider dialect; the result is why they cannot be expanded ('' = they are). }
function TGridWritePlanner.ProviderCode(const pEvent, pBody: string; out pCode: string): string;
var
  VRow: TGridWriteRow;
  VFields: TArray<string>;
  VCall, VView, VRecord: string;
begin
  VFields := nil;
  for VRow in FPlan.Request.Rows do
    if not VRow.IsUnbound then
      VFields := VFields + [VRow.FieldName];
  { plain if statements: with two conditional expressions as arguments of this call the first one arrived as ''
    (observed with dcc64, Delphi 13; cause not isolated) }
  if SameText(pEvent, EVENT_DRAW_CELL) then
  begin
    VView := FDGP_DRAW_VIEW;
    VRecord := FDGP_DRAW_RECORD;
  end
  else
  begin
    VView := FDGP_TEXT_VIEW;
    VRecord := FDGP_TEXT_RECORD;
  end;
  if not ProviderMacroBody(pBody, VView, VRecord, VFields, pCode, Result) then
    Exit;
  if FUnit <> nil then
    for VCall in VARIANT_CALLS do
      if pCode.Contains(VCall) and not FUnit.UsesAny([UNIT_VARIANTS[0], UNIT_VARIANTS[1]]) then
        Exit('the interface section of the unit does not use ' + UNIT_VARIANTS[0] + ' (' + pEvent + ' calls '
          + VCall.TrimRight(['(']) + ')');
  Result := '';
end;

procedure TGridWritePlanner.AddCxRow(pRow: TGridWriteRow);
var
  VStep: TGridWriteStep;
  VHandler: TGridWriteHandler;
  VEvents: TArray<TFrColumnEvent>;
  VEvent: TFrColumnEvent;
  VBlocked, VNote, VNew, VEditorClass, VEditor, VLine, VWhy: string;
  VPlaced: Boolean;
begin
  VStep := Default(TGridWriteStep);
  VPlaced := (FPlan.ViewClass = fgvCxGridDBBandedTableView) and (pRow.ContainerName = '');
  if VPlaced then
    PlaceBandless(pRow);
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
  VStep.ObjClass := if FPlan.Provider then FDGP_COLUMN_CLASS else COLUMN_CLASS[FPlan.ViewClass];
  VStep.Lines := ['object ' + VStep.Name + ': ' + VStep.ObjClass];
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
  if pRow.Kind in READ_ONLY_KINDS then
    VStep.Lines := VStep.Lines + [STEP + LINE_CX_READ_ONLY];
  if pRow.Kind = frkAggregate then
    VNote := Joined(VNote, NOTE_AGGREGATE);
  VNew := VStep.ObjClass + ' ' + (if pRow.IsUnbound then '(' + FrUnboundKindName(pRow.UnboundKind) + ' ' + pRow.FieldName + ')'
    else pRow.FieldName + KIND_SUFFIX[pRow.Kind]);
  if IsPlacedView(FPlan.ViewClass) and (pRow.ContainerName <> '') then
    VNew := VNew + ' in ' + pRow.ContainerName;
  if VPlaced then
    VNote := Joined(VNote, Format(NOTE_PLACED, [pRow.ContainerName]))
  else if (FPlan.ViewClass = fgvCxGridDBLayoutView) and (Trim(pRow.Layout) = '') then
    VNote := Joined(VNote, NOTE_NO_GROUP);
  VEvents := nil;
  { REVFIX-161: a layout view item takes OnCustomDrawCell too (published on TcxCustomGridTableItem; repo gen-events
    writes it for TcxGridDBLayoutView) -- the 1.61 block here was false. }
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
  if (pRow.HeaderHint <> '') and HasHeaderHint then
    VStep.Lines := VStep.Lines + [STEP + PROP_HEADER_HINT + ' =' + DfmStringLiteral(pRow.HeaderHint)];
  if (pRow.Width > 0) and (FPlan.ViewClass <> fgvCxGridDBLayoutView) then // a layout view item has no Width (its layout item sizes it)
    VStep.Lines := VStep.Lines + [STEP + PROP_WIDTH + ' = ' + pRow.Width.ToString];
  if FPlan.ViewClass = fgvCxGridDBBandedTableView then
    VWhy := PlanBanded(pRow, VStep)
  else if FPlan.ViewClass = fgvCxGridDBLayoutView then
    VWhy := PlanLayout(pRow, VStep)
  else
    VWhy := '';
  VBlocked := Joined(VBlocked, VWhy);
  VStep.Lines := VStep.Lines + ['end'];
  VStep.ChangeId := AddChange(VStep.Name, '', VNew, VBlocked, VNote);
  UncheckLacking(VStep.ChangeId, pRow);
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
  VStep.ChangeId := AddChange(FPlan.Request.View, VProp, pRow.FieldName + KIND_SUFFIX[pRow.Kind], VBlocked,
    if pRow.Kind = frkAggregate then Joined(FieldNote(pRow), NOTE_AGGREGATE) else FieldNote(pRow));
  UncheckLacking(VStep.ChangeId, pRow);
  if VBlocked <> '' then
    Exit;
  VStep.Lines := ['item', STEP + PROP_FIELD + ' =' + DfmStringLiteral(pRow.FieldName)];
  if pRow.Kind in READ_ONLY_KINDS then // an unbound entry never gets here (blocked above)
    VStep.Lines := VStep.Lines + [STEP + LINE_DBGRID_READ_ONLY];
  if pRow.Caption <> '' then
    VStep.Lines := VStep.Lines + [STEP + PROP_TITLE_CAPTION + ' =' + DfmStringLiteral(pRow.Caption)];
  if pRow.Width > 0 then
    VStep.Lines := VStep.Lines + [STEP + PROP_WIDTH + ' = ' + pRow.Width.ToString];
  VStep.Lines := VStep.Lines + ['end'];
  FPlan.Steps := FPlan.Steps + [VStep];
  AddColumnInfo(VProp, pRow, nil, '', '');
end;

{ 1.62 GRIDPROP (REPORT-0 section 5): a banded column the repository places in no band goes into the band of the last
  existing column that has one (else Band0, made when the view has no Bands), after the last column of row 0 of that
  band, counting the columns this plan adds. }
procedure TGridWritePlanner.PlaceBandless(var pRow: TGridWriteRow);
var
  VI, VBand, VCol: Integer;
begin
  VBand := 0;
  for VI := 0 to High(FPlan.Columns) do
    if not FPlan.IsNew[VI] and BandNumber(FPlan.Columns[VI].ContainerName, VCol) then
      VBand := VCol;
  VCol := -1;
  for var Item in FPlan.Columns do
    if SameText(Item.ContainerName, FrBandContainerName(VBand)) and (Item.RowIndex = 0)
      and (Item.ColIndex > VCol) then
      VCol := Item.ColIndex;
  pRow.ContainerName := FrBandContainerName(VBand);
  pRow.ColIndex := VCol + 1;
  pRow.RowIndex := 0;
end;

{ The existing columns `--columns` names, in view order. }
function TGridWritePlanner.SelectedColumns: TArray<Integer>;
var
  VName: string;
  VNames, VAll: TArray<string>;
  VI: Integer;
  VFound: Boolean;

  function Matches(pIndex: Integer; const pName: string): Boolean;
  begin
    Result := not FPlan.IsNew[pIndex] and ((pName = SELECT_ALL) or SameText(FPlan.Columns[pIndex].Column.ColumnName, pName)
      or ((FPlan.Columns[pIndex].Column.FieldName <> '') and SameText(FPlan.Columns[pIndex].Column.FieldName, pName)));
  end;

begin
  VNames := nil;
  for VName in FPlan.Request.Columns do
    if Trim(VName) <> '' then
      VNames := VNames + [Trim(VName)];
  for VName in VNames do
  begin
    VFound := VName = SELECT_ALL;
    for VI := 0 to High(FPlan.Columns) do
      VFound := VFound or Matches(VI, VName);
    if not VFound then
    begin
      VAll := nil;
      for VI := 0 to High(FPlan.Columns) do
        if not FPlan.IsNew[VI] then
          VAll := VAll + [FPlan.Columns[VI].Column.ColumnName];
      raise EGridWriteSelectError.Create(FPlan.Request.View + ' has no column ' + VName + '; its columns: '
        + (if VAll = nil then '(none)' else string.Join(', ', VAll)));
    end;
  end;
  Result := nil;
  for VI := 0 to High(FPlan.Columns) do
    for VName in VNames do
      if Matches(VI, VName) then
      begin
        Result := Result + [VI];
        Break;
      end;
end;

{ The repository row an existing column stands for: by field, else (cxGrid) by COLUMN_NAME or the default name. }
function TGridWritePlanner.RowOfColumn(pColumn: Integer; out pRow: TGridWriteRow): Boolean;
var
  VColumn: TFrGridColumn;
  VRow: TGridWriteRow;
begin
  VColumn := FPlan.Columns[pColumn].Column;
  pRow := Default(TGridWriteRow);
  for VRow in FPlan.Request.Rows do
    if (VColumn.FieldName <> '') and SameText(VRow.FieldName, VColumn.FieldName) then
    begin
      pRow := VRow;
      Exit(True);
    end;
  if FPlan.ViewClass <> fgvDBGrid then
    for VRow in FPlan.Request.Rows do
      if ((VRow.ColumnName <> '') and SameText(VRow.ColumnName, VColumn.ColumnName))
        or SameText(DefaultName(VRow), VColumn.ColumnName) then
      begin
        pRow := VRow;
        Exit(True);
      end;
  Result := False;
end;

{ Adds a property row and its unchecked change; the result is its index in PropRows. }
function TGridWritePlanner.AddPropRow(const pBase: TGridWritePropRow; const pProp: string; pOp: TFrChangeOp;  // dl:ok too-many-parameters@c001 -- REVIEWED v162 GRIDPROP: the eight cells of one row of REPORT-0 section 2; a record would only be filled field by field at each of the 14 call sites
  const pCurrent, pRepository, pSource, pLiteral, pWhy: string): Integer;
var
  VRow: TGridWritePropRow;
  VChange: TFrChange;
begin
  VRow := pBase;
  VRow.Id := Length(FPlan.Changes) + 1;
  VRow.PropertyName := pProp;
  VRow.Op := pOp;
  VRow.Current := pCurrent;
  VRow.Repository := pRepository;
  VRow.Source := pSource;
  VRow.Literal := pLiteral;
  VRow.Blocked := Joined(pBase.Blocked, pWhy);
  VChange := Default(TFrChange);
  VChange.Id := VRow.Id;
  VChange.Op := pOp;
  VChange.Target := FFileName + ' ' + VRow.Column;
  VChange.Prop := pProp;
  VChange.OldValue := pCurrent;
  VChange.NewValue := pRepository;
  VChange.Blocked := VRow.Blocked;
  VChange.Checked := False;
  FPlan.Changes := FPlan.Changes + [VChange];
  FPlan.Notes := FPlan.Notes + [VRow.Note];
  FPlan.PropRows := FPlan.PropRows + [VRow];
  Result := High(FPlan.PropRows);
end;

{ The rows (indexes in PropRows) require each other: ticked and applied together. }
procedure TGridWritePlanner.Require(const pIds: TArray<Integer>);
var
  VI, VJ: Integer;
begin
  if Length(pIds) < 2 then
    Exit;
  for VI in pIds do
  begin
    FPlan.PropRows[VI].Requires := nil;
    for VJ in pIds do
      if VJ <> VI then
        FPlan.PropRows[VI].Requires := FPlan.PropRows[VI].Requires + [FPlan.PropRows[VJ].Id];
  end;
end;

{ Rows 3 and 4: the editor. Same class both sides: one row per differing Properties entry. Another class (or none on one
  side): the class row and one insert row per entry of the new editor, all requiring each other. }
procedure TGridWritePlanner.PlanEditorRows(const pBase: TGridWritePropRow; pObject: Integer; const pRow: TGridWriteRow);
var
  VBase: TGridWritePropRow;
  VClass, VText, VEntry, VWhy: string;
  VCur, VRepo: TArray<string>;
  VAt: Integer;
  VGroup: TArray<Integer>;
  VOp: TFrChangeOp;
begin
  VBase := pBase;
  VBase.Group := GROUP_EDITOR + pBase.Column;
  FDoc.TryEditor(pObject, VClass, VText);
  VCur := EditorEntries(VText);
  VRepo := EditorEntries(pRow.Editor);
  if SameText(VClass, pRow.EditorClass) then
  begin
    for VEntry in VRepo do
    begin
      VAt := EntryIndex(VCur, EntryKey(VEntry));
      if VAt < 0 then
        AddPropRow(VBase, EntryKey(VEntry), fcoInsert, '', ShownValue(EntryValue(VEntry)), SRC_EDITOR, VEntry, '')
      else if not SameDfmValue(EntryValue(VCur[VAt]), EntryValue(VEntry)) then
        AddPropRow(VBase, EntryKey(VEntry), fcoUpdate, ShownValue(EntryValue(VCur[VAt])), ShownValue(EntryValue(VEntry)),
          SRC_EDITOR, VEntry, '');
    end;
    for VEntry in VCur do
      if EntryIndex(VRepo, EntryKey(VEntry)) < 0 then
        AddPropRow(VBase, EntryKey(VEntry), fcoDelete, ShownValue(EntryValue(VEntry)), '', SRC_EDITOR, '', '');
    Exit;
  end;
  VOp := if VClass = '' then fcoInsert else if pRow.EditorClass = '' then fcoDelete else fcoUpdate;
  VWhy := if (VOp <> fcoDelete) and not EditorUsed(pRow.EditorClass) then Format(WHY_EDITOR_UNUSED, [pRow.EditorClass]) else '';
  VGroup := [AddPropRow(VBase, PROP_EDITOR_CLASS, VOp, VClass, pRow.EditorClass, SRC_EDITOR_CLASS, '', VWhy)];
  if VOp <> fcoDelete then
    for VEntry in VRepo do
      VGroup := VGroup + [AddPropRow(VBase, EntryKey(VEntry), fcoInsert, '', ShownValue(EntryValue(VEntry)), SRC_EDITOR,
        VEntry, VWhy)];
  Require(VGroup);
end;

{ Rows 5-7 of a banded column the repository places: Position.BandIndex (a band the view lacks is blocked), ColIndex /
  RowIndex (they require the BandIndex row: they are read in the new band), the other Position.* lines of LAYOUT. }
procedure TGridWritePlanner.PlanPositionRows(const pBase: TGridWritePropRow; pObject: Integer; const pRow: TGridWriteRow);
var
  VBand, VBandRow, VAt, VValue, VI: Integer;
  VCur, VWhy, VLine, VName: string;
  VStated: Boolean;
  VRepo: TArray<string>;
  VProp: TDfmwProp;
begin
  VBand := -1;
  VBandRow := -1;
  VWhy := '';
  if not BandNumber(pRow.ContainerName, VBand) then
    VWhy := pRow.ContainerName + ' is no band (Band<n>) of a banded view'
  else if VBand >= FBandCount then
    VWhy := Format(WHY_NO_SUCH_BAND, [pRow.ContainerName]);
  VStated := FDoc.TryProp(pObject, PROP_BAND_INDEX, VCur);
  if (VWhy <> '') or not VStated or (StrToIntDef(VCur, -1) <> VBand) then
    VBandRow := AddPropRow(pBase, PROP_BAND_INDEX, if VStated then fcoUpdate else fcoInsert, VCur,
      if VWhy = '' then IntToStr(VBand) else pRow.ContainerName, SRC_CONTAINER, IntToStr(VBand), VWhy);
  for VI := 0 to 1 do
  begin
    VName := if VI = 0 then PROP_COL_INDEX else PROP_ROW_INDEX;
    VValue := if VI = 0 then pRow.ColIndex else pRow.RowIndex;
    VStated := FDoc.TryProp(pObject, VName, VCur);
    if StrToIntDef(VCur, 0) = VValue then
      Continue;
    VAt := AddPropRow(pBase, VName, if VStated then fcoUpdate else fcoInsert, VCur, IntToStr(VValue),
      if VI = 0 then SRC_COL_INDEX else SRC_ROW_INDEX, IntToStr(VValue), VWhy);
    if VBandRow >= 0 then
      FPlan.PropRows[VAt].Requires := [FPlan.PropRows[VBandRow].Id];
  end;
  VRepo := nil;
  for VLine in CellLines(pRow.Layout) do
    if StartsText(POSITION_PREFIX, Trim(VLine)) and VLine.Contains('=')
      and not MatchText(EntryKey(Trim(VLine)), [PROP_BAND_INDEX, PROP_COL_INDEX, PROP_ROW_INDEX]) then
      VRepo := VRepo + [Trim(VLine)];
  for VLine in VRepo do
  begin
    VStated := FDoc.TryProp(pObject, EntryKey(VLine), VCur);
    if VStated and SameDfmValue(VCur, EntryValue(VLine)) then
      Continue;
    AddPropRow(pBase, EntryKey(VLine), if VStated then fcoUpdate else fcoInsert, VCur, ShownValue(EntryValue(VLine)),
      SRC_LAYOUT, EntryValue(VLine), '');
  end;
  for VProp in FDoc.Objects[pObject].Props do
    if StartsText(POSITION_PREFIX, VProp.Name) and not MatchText(VProp.Name, [PROP_BAND_INDEX, PROP_COL_INDEX, PROP_ROW_INDEX])
      and (EntryIndex(VRepo, VProp.Name) < 0) then
      AddPropRow(pBase, VProp.Name, fcoDelete, PropText(pObject, VProp.Name), '', SRC_LAYOUT, '', '');
end;

{ A column of a table or banded view publishes HeaderHint; an item of a layout view and a TDBGrid column do not. }
function TGridWritePlanner.HasHeaderHint: Boolean;
begin
  Result := FPlan.ViewClass in [fgvCxGridDBTableView, fgvCxGridDBBandedTableView];
end;

{ Section 3 for one selected column and the repository row it stands for. }
procedure TGridWritePlanner.PlanColumnProps(pColumn: Integer; const pRow: TGridWriteRow);
var
  VInfo: TFrGridColumnInfo;
  VBase: TGridWritePropRow;
  VObject: Integer;
  VDbGrid, VStated: Boolean;
  VCur: string;
begin
  VInfo := FPlan.Columns[pColumn];
  VDbGrid := FPlan.ViewClass = fgvDBGrid;
  VObject := if VDbGrid then -1 else FDoc.FindObject(VInfo.Column.ColumnName, '');
  if not VDbGrid and (VObject < 0) then
    Exit;
  VBase := Default(TGridWritePropRow);
  VBase.Column := VInfo.Column.ColumnName;
  VBase.Field := VInfo.Column.FieldName;
  VBase.Blocked := if FInherited then WHY_INHERITED else '';
  VBase.ObjectName := if VDbGrid then FPlan.Request.View else VInfo.Column.ColumnName;
  VBase.ItemIndex := if VDbGrid then pColumn else -1;
  if pRow.Caption <> '' then
  begin
    VCur := VInfo.Caption;
    VStated := if VDbGrid then VCur <> '' else FDoc.TryProp(VObject, PROP_CAPTION, VCur);
    if not VStated or (VCur <> pRow.Caption) then
      AddPropRow(VBase, if VDbGrid then PROP_TITLE_CAPTION else PROP_CAPTION, if VStated then fcoUpdate else fcoInsert, VCur,
        pRow.Caption, pRow.CaptionSource, DfmStringLiteral(pRow.Caption), '');
  end;
  if (pRow.HeaderHint <> '') and HasHeaderHint then
  begin
    VStated := FDoc.TryProp(VObject, PROP_HEADER_HINT, VCur);
    VCur := PropText(VObject, PROP_HEADER_HINT);
    if not VStated or (VCur <> pRow.HeaderHint) then
      AddPropRow(VBase, PROP_HEADER_HINT, if VStated then fcoUpdate else fcoInsert, VCur, pRow.HeaderHint, SRC_LONG_LABEL,
        DfmStringLiteral(pRow.HeaderHint), '');
  end;
  if (pRow.Width > 0) and (FPlan.ViewClass <> fgvCxGridDBLayoutView) then
  begin
    VCur := if VInfo.Width > 0 then IntToStr(VInfo.Width) else '';
    VStated := if VDbGrid then VCur <> '' else FDoc.TryProp(VObject, PROP_WIDTH, VCur);
    if not VStated or (StrToIntDef(VCur, -1) <> pRow.Width) then
      AddPropRow(VBase, PROP_WIDTH, if VStated then fcoUpdate else fcoInsert, VCur, IntToStr(pRow.Width), pRow.WidthSource,
        IntToStr(pRow.Width), '');
  end;
  if VDbGrid or not pRow.Stored then
    Exit;
  PlanEditorRows(VBase, VObject, pRow);
  if (FPlan.ViewClass = fgvCxGridDBBandedTableView) and (pRow.ContainerName <> '') then
    PlanPositionRows(VBase, VObject, pRow);
end;

{ The row and, for an editor group whose rows require each other, the rows it requires. }
function TGridWritePlanner.ChosenWith(pIndex: Integer): TArray<TGridWritePropRow>;
var
  VRow: TGridWritePropRow;
begin
  Result := nil;
  for VRow in FPlan.PropRows do
    if (VRow.Id = FPlan.PropRows[pIndex].Id) or (IndexOfId(FPlan.PropRows[pIndex].Requires, VRow.Id) >= 0) then
      Result := Result + [VRow];
end;

{ The lines of one object after the rows are applied to a scratch copy of the form. }
function TGridWritePlanner.ScratchLines(const pRows: TArray<TGridWritePropRow>; const pObject: string): TArray<string>;
var
  VDoc: TDfmDocument;
  VOut: TBytes;
  VObject: Integer;
begin
  VDoc := TDfmDocument.Create(FForm.DfmBytes, FForm.DfmFile);
  try
    RecordPropEdits(VDoc, FForm.DfmBytes, FView, FPlan.ViewClass = fgvDBGrid, pRows, nil);
    VOut := VDoc.Output;
  finally
    VDoc.Free;
  end;
  VObject := FDoc.FindObject(pObject, '');
  Result := BlockLines(VOut, FDoc.Objects[VObject].Start, FDoc.Objects[VObject].Finish + Length(VOut) - Length(FForm.DfmBytes));
end;

{ Blocks a row, and every row of its group that requires it. }
procedure TGridWritePlanner.BlockRow(pIndex: Integer; const pWhy: string);
var
  VI: Integer;
begin
  for VI := 0 to High(FPlan.PropRows) do
    if ((VI = pIndex) or ((FPlan.PropRows[pIndex].Group <> '')
      and (IndexOfId(FPlan.PropRows[pIndex].Requires, FPlan.PropRows[VI].Id) >= 0)))
      and (FPlan.PropRows[VI].Blocked = '') then
    begin
      FPlan.PropRows[VI].Blocked := pWhy;
      FPlan.Changes[FPlan.PropRows[VI].Id - 1].Blocked := pWhy;
    end;
end;

{ The DfmText entry of an object, made (with its lines as the DFM has them) on first use. }
function TGridWritePlanner.TextIndex(const pObject: string): Integer;
var
  VText: TGridWriteDfmText;
  VObject: Integer;
begin
  for Result := 0 to High(FPlan.DfmText) do
    if SameText(FPlan.DfmText[Result].ObjectName, pObject) then
      Exit;
  VObject := FDoc.FindObject(pObject, '');
  VText := Default(TGridWriteDfmText);
  VText.ObjectName := pObject;
  VText.ObjClass := FDoc.Objects[VObject].ObjClass;
  VText.Before := BlockLines(FForm.DfmBytes, FDoc.Objects[VObject].Start, FDoc.Objects[VObject].Finish);
  FPlan.DfmText := FPlan.DfmText + [VText];
  Result := High(FPlan.DfmText);
end;

{ Tries every row on a scratch copy (an unappliable row is blocked, never tickable), makes the hunks, and checks per
  object that the hunks of all rows compose to what one apply of them all writes -- else the object's rows become one
  group with one hunk. }
procedure TGridWritePlanner.CheckPropRows;
var
  VI, VAt: Integer;
  VRow: TGridWritePropRow;
  VRows: TArray<TGridWritePropRow>;
  VAfter, VComposed: TArray<string>;
  VHunk: TGridWriteHunk;
  VHunks: TArray<TGridWriteHunk>;
  VIndexes: TArray<Integer>;
  VMutual: Boolean;
begin
  for VI := 0 to High(FPlan.PropRows) do
  begin
    VRow := FPlan.PropRows[VI];
    VMutual := (VRow.Group <> '') and (Length(VRow.Requires) > 0);
    if (VRow.Blocked <> '') or (VMutual and (VRow.Id > VRow.Requires[0])) then
      Continue;
    if VMutual then
      VRows := ChosenWith(VI)
    else
      VRows := [VRow];
    try
      VAfter := ScratchLines(VRows, VRow.ObjectName);
    except
      on E: EDfmWriteError do
      begin
        BlockRow(VI, E.Message);
        Continue;
      end;
    end;
    VAt := TextIndex(VRow.ObjectName);
    if DiffHunk(VRow.Id, FPlan.DfmText[VAt].Before, VAfter, VHunk) then
      FPlan.DfmText[VAt].Hunks := FPlan.DfmText[VAt].Hunks + [VHunk];
  end;
  for VI := 0 to High(FPlan.PropRows) do
    for VAt in FPlan.PropRows[VI].Requires do
      if (FPlan.PropRows[VI].Blocked = '') and (FPlan.Changes[VAt - 1].Blocked <> '') then
        BlockRow(VI, Format('requires change %d, which is blocked', [VAt]));
  for VAt := 0 to High(FPlan.DfmText) do
  begin
    VRows := nil;
    VIndexes := nil;
    for VI := 0 to High(FPlan.PropRows) do
      if (FPlan.PropRows[VI].Blocked = '') and SameText(FPlan.PropRows[VI].ObjectName, FPlan.DfmText[VAt].ObjectName) then
      begin
        VRows := VRows + [FPlan.PropRows[VI]];
        VIndexes := VIndexes + [VI];
      end;
    VHunks := nil;
    for VHunk in FPlan.DfmText[VAt].Hunks do
      if FPlan.Changes[VHunk.Id - 1].Blocked = '' then
        VHunks := VHunks + [VHunk];
    FPlan.DfmText[VAt].Hunks := VHunks;
    if VRows = nil then
      Continue;
    try
      VAfter := ScratchLines(VRows, FPlan.DfmText[VAt].ObjectName);
    except
      on E: EDfmWriteError do
      begin
        for VI in VIndexes do
          BlockRow(VI, 'the changes of ' + FPlan.DfmText[VAt].ObjectName + ' cannot be made together: ' + E.Message);
        FPlan.DfmText[VAt].Hunks := nil;
        Continue;
      end;
    end;
    VComposed := ComposeHunks(FPlan.DfmText[VAt].Before, VHunks);
    if SameLines(VComposed, VAfter) then
      Continue;
    Require(VIndexes);
    FPlan.DfmText[VAt].Hunks := nil;
    if DiffHunk(VRows[0].Id, FPlan.DfmText[VAt].Before, VAfter, VHunk) then
      FPlan.DfmText[VAt].Hunks := [VHunk];
  end;
end;

{ The text of every new column the plan can write: no lines before, one whole-block hunk. }
procedure TGridWritePlanner.AddInsertTexts;
var
  VStep: TGridWriteStep;
  VText: TGridWriteDfmText;
  VHunk: TGridWriteHunk;
begin
  for VStep in FPlan.Steps do
  begin
    if FPlan.Changes[VStep.ChangeId - 1].Blocked <> '' then
      Continue;  // a blocked step is never applied: no preview hunk for it
    VText := Default(TGridWriteDfmText);
    VText.ObjectName := if VStep.Name <> '' then VStep.Name else FPlan.Changes[VStep.ChangeId - 1].Prop;
    VText.ObjClass := if VStep.ObjClass <> '' then VStep.ObjClass else CLASS_DBGRID_COLUMN;
    VHunk := Default(TGridWriteHunk);
    VHunk.Id := VStep.ChangeId;
    VHunk.From := 0;
    VHunk.LineTo := -1;
    VHunk.Lines := VStep.Lines;
    VText.Hunks := [VHunk];
    FPlan.DfmText := FPlan.DfmText + [VText];
  end;
end;

{ 1.62 GRIDPROP: the property rows of the columns `--columns` selects (ids after the inserts). }
procedure TGridWritePlanner.PlanProps;
var
  VColumn: Integer;
  VRow: TGridWriteRow;
begin
  if Length(FPlan.Request.Columns) = 0 then
    Exit;
  for VColumn in SelectedColumns do
  begin
    FPlan.Selection := FPlan.Selection + [FPlan.Columns[VColumn].Column.ColumnName];
    if RowOfColumn(VColumn, VRow) then
      PlanColumnProps(VColumn, VRow)
    else
      FPlan.Remarks := FPlan.Remarks + [FPlan.Columns[VColumn].Column.ColumnName
        + ': the repository holds no field or entry of ' + FPlan.Request.TableName + ' for it; nothing to compare'];
  end;
  CheckPropRows;
  AddInsertTexts;
end;

procedure TGridWritePlanner.Seal;
var
  VText: string;
begin
  VText := THashSHA2.GetHashString(Raw(0, Length(FForm.DfmBytes))) + #10
    + THashSHA2.GetHashString(BytesText(FForm.UnitBytes, 0, Length(FForm.UnitBytes))) + #10
    + FPlan.Request.View + #10 + FPlan.Request.TableName + #10;
  FPlan.PlanId := '';
  { 1.62 GRIDPROP: without --columns the id is the 1.61 one (the three new keys are left out of the hash) }
  FPlan.PlanId := THashSHA2.GetHashString(VText + PlanJson(FPlan, Length(FPlan.Request.Columns) > 0))
    .Substring(0, PLAN_ID_LENGTH);
end;

function TGridWritePlanner.Plan(const pRequest: TGridWriteRequest): TGridWritePlan;
var
  VRow: TGridWriteRow;
  VColumn: Integer;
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
    if FPlan.ViewClass = fgvCxGridDBBandedTableView then
      ReadBands;
  end;
  for VRow in pRequest.Rows do
  begin
    VColumn := StandingColumn(VRow);
    if VColumn >= 0 then
      PlanEntryUpdates(VColumn, VRow)
    else if FPlan.ViewClass = fgvDBGrid then
      AddGridRow(VRow)
    else
      AddCxRow(VRow);
  end;
  if Length(pRequest.Rows) = 0 then
    FPlan.Remarks := ['the repository has no field or entry of table ' + pRequest.TableName]
  else if Length(FPlan.Changes) = 0 then
    FPlan.Remarks := [pRequest.View + ' has a column for every field and entry of ' + pRequest.TableName + ' already']
  else if (FPlan.ViewClass = fgvDBGrid) and not FHadColumns and (Length(FPlan.Steps) > 0) then
    FPlan.Remarks := [pRequest.View + ' had no persistent columns (it showed every field of its dataset): from now on '
      + 'it shows the columns written'];
  PlanProps;
  CollectContainers;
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
    BindText(VQuery.ParamByName('T'), pTableName);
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
      { 2.15: DISPLAY_WIDTH of a field is TField.DisplayWidth, a number of characters, and no column width; an unbound entry
        has none and holds the pixels of the column it was read from }
      VRow.Width := if VRow.Kind = frkGraphical then VFields[COL_WIDTH].AsInteger else 0;
      VRow.CaptionSource := if VRow.Caption <> '' then SRC_DISPLAY_LABEL else '';
      VRow.WidthSource := if VRow.Width > 0 then SRC_DISPLAY_WIDTH else '';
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
        VRow.Stored := True;
        if VStoredColumn.Caption <> '' then
        begin
          VRow.Caption := VStoredColumn.Caption;
          VRow.CaptionSource := SRC_GRID_CAPTION;
        end;
        if VStoredColumn.Width > 0 then
        begin
          VRow.Width := VStoredColumn.Width;
          VRow.WidthSource := SRC_GRID_WIDTH;
        end;
        VRow.EditorClass := VStoredColumn.Column.PropertiesClassName;
        VRow.Editor := VStoredColumn.Column.Properties;
        VRow.ContainerName := VStoredColumn.ContainerName;
        VRow.RowIndex := VStoredColumn.RowIndex;
        VRow.ColIndex := VStoredColumn.ColIndex;
        VRow.Layout := VStoredColumn.Layout;
        Result := Result + [VRow];
        VUsed[VI] := True;
        Break;
      end;
  for VI := 0 to High(VAll) do
    if not VUsed[VI] then
      Result := Result + [VAll[VI]];
end;

function LoadGridWriteContainers(pConn: TFDConnection; const pFormName, pViewName: string): TArray<TFrGridContainer>;
begin
  Result := LoadGridContainers(pConn, pFormName, pViewName);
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
    if VChange.Checked and (VChange.Blocked = '') and not IsPropId(pPlan, VChange.Id) then
      Result := Result + [VChange.Id];
end;

function SelectGridWrite(const pPlan: TGridWritePlan; const pLines: TArray<string>): TArray<Integer>;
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
  CheckRequires(pPlan, Result);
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
  CheckRequires(pPlan, pIds);
end;

{ The Bands items, layout groups and layout items the chosen banded / layout columns need, each once: Bands items by
  index (the plan gave every step the items from the first the view lacks), a group by name, root first. }
procedure AddPlacementObjects(const pPlan: TGridWritePlan; pDoc: TDfmDocument; pUnit: TDfmUnitDocument; pView: Integer;
  const pFormClass: string; const pSiblings: TArray<string>; const pChosen: TArray<TGridWriteStep>);
var
  VStep: TGridWriteStep;
  VBand: TGridWriteBand;
  VBlock: TGridWriteBlock;
  VBands: TArray<TGridWriteBand>;
  VDone, VAfter, VItems: TArray<string>;
  VAt: Integer;
begin
  VBands := nil;
  for VStep in pChosen do
    for VBand in VStep.Bands do
    begin
      VAt := 0;
      while (VAt < Length(VBands)) and (VBands[VAt].Index < VBand.Index) do
        Inc(VAt);
      if (VAt >= Length(VBands)) or (VBands[VAt].Index <> VBand.Index) then
        Insert(VBand, VBands, VAt);
    end;
  if Length(VBands) > 0 then
  begin
    VItems := nil;
    for VBand in VBands do
      VItems := VItems + VBand.Lines;
    pDoc.SetProp(pView, PROP_BANDS, ColumnsLiteral(pPlan.Form.DfmBytes, pDoc, pView, PROP_BANDS, nil, VItems), nil, True);
  end;
  VAfter := pSiblings + [pDoc.Objects[pView].Name];
  VDone := nil;
  for VStep in pChosen do
    for VBlock in VStep.Groups do
      if not MatchText(VBlock.Name, VDone) then
      begin
        pDoc.InsertChild(pView, VBlock.Lines, pSiblings);
        pUnit.AddField(pFormClass, VBlock.Name, VBlock.ObjClass, VAfter);
        VDone := VDone + [VBlock.Name];
      end;
  for VStep in pChosen do
    for VBlock in VStep.Boxes do
    begin
      pDoc.InsertChild(pView, VBlock.Lines, pSiblings);
      pUnit.AddField(pFormClass, VBlock.Name, VBlock.ObjClass, VAfter);
    end;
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
  VChosen: TArray<TGridWriteStep>;
  VFormClass: string;
  VMethods: Boolean;
  VRow: TGridWritePropRow;
  VEdits: TArray<TGridWritePropRow>;
  VUpdate: TGridWriteUpdate;
  VJobs: TArray<TFrhJob>;
  VUnitBytes: TBytes;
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
  { 1.69: the regions of existing handlers first, on the bytes the plan was made from }
  VJobs := nil;
  for VUpdate in pPlan.Updates do
    if IndexOfId(pIds, VUpdate.ChangeId) >= 0 then
      VJobs := VJobs + [VUpdate.Job];
  VUnitBytes := ApplyGridEventJobs(pPlan.Form.UnitBytes, pPlan.Form.UnitFile, VJobs);
  if Length(VJobs) > 0 then
    VUnitOutput.NewBytes := VUnitBytes;
  if Length(VJobs) = Length(pIds) then  // nothing else chosen: the DFM stays as it is
  begin
    Result := [VUnitOutput];
    Exit;
  end;
  VUnit := nil;
  VDoc := TDfmDocument.Create(pPlan.Form.DfmBytes, pPlan.Form.DfmFile);
  try
    VView := VDoc.FindObject(pPlan.Request.View, '');
    VFormClass := VDoc.Objects[0].ObjClass;
    VEdits := nil;
    for VRow in pPlan.PropRows do
      if IndexOfId(pIds, VRow.Id) >= 0 then
        VEdits := VEdits + [VRow];
    if pPlan.ViewClass = fgvDBGrid then
    begin
      VItems := nil;
      for VStep in pPlan.Steps do
        if IndexOfId(pIds, VStep.ChangeId) >= 0 then
          VItems := VItems + VStep.Lines;
      RecordPropEdits(VDoc, pPlan.Form.DfmBytes, VView, True, VEdits, VItems);
    end
    else
    begin
      { 1.62 GRIDPROP: the property changes first, on the same document; then the new columns }
      RecordPropEdits(VDoc, pPlan.Form.DfmBytes, VView, False, VEdits, nil);
      VUnit := TDfmUnitDocument.Create(VUnitBytes, pPlan.Form.UnitFile);
      VSiblings := nil;
      for VChild := VView + 1 to High(VDoc.Objects) do
        if VDoc.Objects[VChild].Parent = VView then
          VSiblings := VSiblings + [VDoc.Objects[VChild].Name];
      VChosen := nil;
      for VStep in pPlan.Steps do
        if IndexOfId(pIds, VStep.ChangeId) >= 0 then
          VChosen := VChosen + [VStep];
      for VStep in VChosen do
      begin
        VDoc.InsertChild(VView, VStep.Lines, VSiblings);
        VUnit.AddField(VFormClass, VStep.Name, VStep.ObjClass, VSiblings + [pPlan.Request.View]);
        VMethods := VMethods or (Length(VStep.Handlers) > 0);
      end;
      AddPlacementObjects(pPlan, VDoc, VUnit, VView, VFormClass, VSiblings, VChosen);
      if Length(VChosen) > 0 then // property changes alone leave the unit as it is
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
      PlanClassName(pPlan), ExtractFileName(pPlan.Form.DfmFile), Length(pPlan.Changes), BlockedCount(pPlan)])];
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  Result := Result + [RenderChangeSetText(VSet)[0]];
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
  Result.AddPair('container', pColumn.ContainerName);
  Result.AddPair('rowIndex', TJSONNumber.Create(pColumn.RowIndex));
  Result.AddPair('colIndex', TJSONNumber.Create(pColumn.ColIndex));
  Result.AddPair('layout', pColumn.Layout);
  Result.AddPair('propertiesClass', pColumn.Column.PropertiesClassName);
  Result.AddPair('properties', pColumn.Column.Properties);
  VEvents := TJSONArray.Create;
  Result.AddPair('events', VEvents);
  for VEvent in pColumn.Events do
    VEvents.AddElement(TJSONObject.Create.AddPair('event', VEvent.Event).AddPair('handler', VEvent.Handler));
  Result.AddPair('unbound', FrUnboundKindName(pColumn.UnboundKind));
  Result.AddPair('new', TJSONBool.Create(pNew));
end;

function ContainerJson(const pContainer: TFrGridContainer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', pContainer.Name);
  Result.AddPair('kind', if pContainer.Kind = fckBand then 'band' else 'group');
  Result.AddPair('index', TJSONNumber.Create(pContainer.Index));
  Result.AddPair('parent', pContainer.ParentName);
  Result.AddPair('caption', pContainer.Caption);
  Result.AddPair('width', TJSONNumber.Create(pContainer.Width));
  Result.AddPair('properties', pContainer.Properties);
  Result.AddPair('new', TJSONBool.Create(True));
end;

function LinesJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

function PropRowJson(const pRow: TGridWritePropRow): TJSONObject;
var
  VIds: TJSONArray;
  VId: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', TJSONNumber.Create(pRow.Id));
  Result.AddPair('column', pRow.Column);
  Result.AddPair('field', pRow.Field);
  Result.AddPair('property', pRow.PropertyName);
  Result.AddPair('op', OP_NAMES[pRow.Op]);
  Result.AddPair('current', pRow.Current);
  Result.AddPair('repository', pRow.Repository);
  Result.AddPair('source', pRow.Source);
  Result.AddPair('group', pRow.Group);
  if Length(pRow.Requires) > 0 then
  begin
    VIds := TJSONArray.Create;
    for VId in pRow.Requires do
      VIds.Add(VId);
    Result.AddPair('requires', VIds);
  end;
  Result.AddPair('blocked', pRow.Blocked);
  Result.AddPair('note', pRow.Note);
end;

function DfmTextJson(const pText: TGridWriteDfmText): TJSONObject;
var
  VHunks: TJSONArray;
  VHunk: TGridWriteHunk;
begin
  Result := TJSONObject.Create;
  Result.AddPair('object', pText.ObjectName);
  Result.AddPair('class', pText.ObjClass);
  Result.AddPair('before', LinesJson(pText.Before));
  VHunks := TJSONArray.Create;
  Result.AddPair('hunks', VHunks);
  for VHunk in pText.Hunks do
    VHunks.AddElement(TJSONObject.Create.AddPair('id', TJSONNumber.Create(VHunk.Id))
      .AddPair('from', TJSONNumber.Create(VHunk.From)).AddPair('to', TJSONNumber.Create(VHunk.LineTo))
      .AddPair('lines', LinesJson(VHunk.Lines)));
end;

function RenderGridWriteJson(const pPlan: TGridWritePlan): string;
begin
  Result := PlanJson(pPlan, True);
end;

function PlanJson(const pPlan: TGridWritePlan; pProps: Boolean): string;
var
  VContainer: TFrGridContainer;
  VRoot: TJSONObject;
  VList: TJSONArray;
  VSet: TFrChangeSet;
  VI: Integer;
  VText: string;
  VRow: TGridWritePropRow;
  VDfm: TGridWriteDfmText;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', 'write-grid');
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('form', pPlan.FormName);
    VRoot.AddPair('dfm', pPlan.Form.DfmFile);
    VRoot.AddPair('view', pPlan.Request.View);
    VRoot.AddPair('class', PlanClassName(pPlan));
    VRoot.AddPair('table', pPlan.Request.TableName);
    VList := TJSONArray.Create;
    VRoot.AddPair('columns', VList);
    for VI := 0 to High(pPlan.Columns) do
      VList.AddElement(ColumnJson(pPlan.Columns[VI], pPlan.IsNew[VI]));
    VList := TJSONArray.Create;
    VRoot.AddPair('containers', VList);
    for VContainer in pPlan.Containers do
      VList.AddElement(ContainerJson(VContainer));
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
    if pProps then
    begin
      VRoot.AddPair('selection', LinesJson(pPlan.Selection));
      VList := TJSONArray.Create;
      VRoot.AddPair('propertyChanges', VList);
      for VRow in pPlan.PropRows do
        VList.AddElement(PropRowJson(VRow));
      VList := TJSONArray.Create;
      VRoot.AddPair('dfmText', VList);
      for VDfm in pPlan.DfmText do
        VList.AddElement(DfmTextJson(VDfm));
    end;
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

{ The provider text of one macro at pMacro of pCode ('' + pReason when it cannot be expanded); pLen receives the length
  of the source text it replaces (the macro and its member). }
function ProviderMacroText(const pCode, pValue: string; const pMacro: TFrMacro; out pLen: Integer;
  out pReason: string): string;
var
  VTail, VMember: string;
  VMatch: TMatch;
  VI: Integer;
begin
  Result := '';
  pReason := '';
  pLen := pMacro.Len;
  VTail := Copy(pCode, pMacro.Offset + pMacro.Len);
  VMatch := TRegEx.Match(VTail, PAT_MEMBER);
  if not VMatch.Success then
  begin
    if TRegEx.IsMatch(VTail, PAT_WRITTEN) then
      pReason := 'the provider dialect cannot write {{' + pMacro.Name + '}}: grid events read the row'
    else
      Result := pValue;
    Exit;
  end;
  VMember := VMatch.Groups[1].Value;
  if TRegEx.IsMatch(Copy(VTail, VMatch.Length + 1), PAT_WRITTEN) then
  begin
    pReason := 'the provider dialect cannot write {{' + pMacro.Name + '}}.' + VMember + ': grid events read the row';
    Exit;
  end;
  for VI := Low(PROVIDER_MEMBERS) to High(PROVIDER_MEMBERS) do
    if SameText(VMember, PROVIDER_MEMBERS[VI, 0]) then
    begin
      pLen := pMacro.Len + VMatch.Length;
      Exit(Format(PROVIDER_MEMBERS[VI, 1], [pValue]));
    end;
  pReason := 'the provider dialect has no {{' + pMacro.Name + '}}.' + VMember
    + ': a provider row gives values, not TField objects (use .Value, .IsNull, .AsString, .AsInteger, .AsFloat, ...)';
end;

function ProviderMacroBody(const pBody, pView, pRecord: string; const pFields: TArray<string>;
  out pCode, pReason: string): Boolean;
var
  VMacros: TArray<TFrMacro>;
  VI, VLen: Integer;
  VCode, VText: string;
begin
  pCode := '';
  pReason := '';
  if Length(ForeignMacros(pBody)) > 0 then
  begin
    pReason := 'the code reads fields of other tables (' + string.Join(', ', ForeignMacros(pBody)) +
      '): not generated before repo compose-sql brings them';
    Exit(False);
  end;
  try
    VMacros := ParseMacros(pBody);
  except
    on E: EFrKindError do
    begin
      pReason := E.Message;
      Exit(False);
    end;
  end;
  VCode := pBody;
  for VI := High(VMacros) downto 0 do
  begin
    if not MatchText(VMacros[VI].Name, pFields) then
    begin
      pReason := 'the table has no field ' + VMacros[VI].Name + ' ({{' + VMacros[VI].Name + '}})';
      Exit(False);
    end;
    VText := ProviderMacroText(VCode, Format(FDGP_VALUE, [pView, pRecord, QuotedStr(VMacros[VI].Name)]), VMacros[VI],
      VLen, pReason);
    if pReason <> '' then
      Exit(False);
    VCode := Copy(VCode, 1, VMacros[VI].Offset - 1) + VText + Copy(VCode, VMacros[VI].Offset + VLen);
  end;
  pCode := VCode;
  Result := True;
end;

end.
