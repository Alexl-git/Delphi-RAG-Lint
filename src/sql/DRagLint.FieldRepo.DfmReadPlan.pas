unit DRagLint.FieldRepo.DfmReadPlan;  // dl:ok unit-too-large@0940 -- REVIEWED 2026-11-27 GCR-2: 2617 lines before this lane, which added the public resolver and planner-host declarations with their DocInsight text; splitting planner and applier is a refactor of its own, in no 1.56 row

(* drag-lint 1.54 -- lane TT-DFMREAD: the DFM -> repository change set and its applier (design
  2026-11-22-field-repository-v2-design.md sections 3, 4 and 9; plan 2026-11-23-fr-dfmread.md).

  Facts of every read dataset are collected per repository field, then compared with the repository. A dataset's
  table comes from UpdateOptions.UpdateTableName, TableName or a SELECT over one table; otherwise the dataset is
  reported unresolved and gives no change. Two datasets that disagree give one unchecked change per alternative.
  Only what the DFM states makes a change; a read never deletes a field.
  Grid-column rows (1.60): a stored row whose VIEW_CLASS is TDBGrid belongs to read-grid and is never deleted here; a stored
  row with a VIEW_CLASS set whose column reads TABLE_NAME and FIELD_NAME both empty keeps its stored cells; every other
  binding change updates TABLE_NAME and FIELD_NAME together.

  EVCOLS (rulings 2026-11-23): the TField events and the column events of a DBTable view become event columns of the
  field row (R2); the columns of every table / banded view become DL_GRID_COLUMNS rows (R6), where a column that is gone
  from the form is an unchecked delete.

  1.69.1: the events of the grid views themselves (one OnCustomDrawCell that draws every column) become DL_GRID_VIEW_EVENTS
  rows, read and compared by the routines of repo read-grid (GridRead, GridViewEventRead, GridReadPlan.PlanGridViewEvents), so
  both verbs store the same rows.

  1.56 GC-R (GRIDCOL2): a DL_GRID_COLUMNS row also holds the column's in-place editor, PROPERTIES_CLASS_NAME and
  PROPERTIES (TDfmrGridColumn.PropertiesClassName / Properties), in a repository of schema 5; an older repository is
  read as before, with one warning that counts the columns whose editor was left out.

  1.56 GCR-2: (1) a module the form names (`dmX.tblY`) that is not in the form's folder is found through the units the
  form's unit uses (IDfmrModuleFinder); (2) an `inherited` dataset of an inherited form or module is read as the form
  has it at run time, completed from the ancestor DFM (IDfmrAncestry.FindDataset): its calc bodies come from the unit
  of the form whose DFM states OnCalcFields, the events of a field from the unit of the form whose DFM declares the
  field; (3) TDatasetSource / SourceOf / FieldSource are public: the index (DRagLint.Index.RepoCopy) resolves a
  dataset field to its table column with the SAME routines (one resolver, two callers); (4) a planner extension
  (RegisterDfmrPlanExtension) is called once per plan after the planner's own changes -- the registrant is lane LIN-2
  (DRagLint.FieldRepo.DfmReadDerived: derived fields and their DL_FIELD_INPUTS rows).
  Limits of (2): a property an inherited field overrides is not applied; the calc bodies of an inherited JOIN dataset
  and the link calls (CopyDataSet ...) are read from the descendant's unit only. *)

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmReadSelection,
  DRagLint.FieldRepo.DfmReadSql,
  DRagLint.FieldRepo.RelationGraph,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridColumnEvents,
  DRagLint.FieldRepo.DatasetEvents,
  DRagLint.FieldRepo.CacheOrigin,
  DRagLint.FieldRepo.DfmRead;

type
  /// <summary>Number of persistent fields per kind.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoDfm.pas), declaration (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.CLI.RepoDfm.CountsJson (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfm.CountsText (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfmWrite.CountsText (DRagLint.CLI.RepoDfmWrite.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrKindCounts = array[TFrFieldKind] of Integer;

  /// <summary>One persistent field and the column it belongs to.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadDerived.pas) ?, DRagLint.CLI.RepoDfm.PersistentJson (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TTotals.Add (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.DatasetTable (DRagLint.FieldRepo.DfmReadDerived.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadDataset (DRagLint.FieldRepo.DfmReadPlan.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfm, DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.EventWrites</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrFieldRef = record
    /// <summary>FieldName property, component name and class.</summary>
    FieldName: string;
    CompName: string;
    FieldClass: string;
    /// <summary>Field kind.</summary>
    Kind: TFrFieldKind;
    /// <summary>Table and column; '' = the DFM does not state them.</summary>
    TableName: string;
    Column: string;
  end;

  /// <summary>What was read from one dataset.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TotalsOf (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TTotals.Add (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadDataset (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.Report (DRagLint.FieldRepo.DfmWritePlan.pas) (+38 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfm, DRagLint.CLI.RepoDfmWrite, DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.EventWrites, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrDatasetReport = record
    /// <summary>DFM file name without folder.</summary>
    DfmName: string;
    /// <summary>The DFM as given to the read (path included).</summary>
    DfmFile: string;
    /// <summary>Dataset component and its class.</summary>
    Dataset: string;
    DatasetClass: string;
    /// <summary>Resolved table; '' = unresolved.</summary>
    TableName: string;
    /// <summary>Why the dataset has no table; '' when it has one.</summary>
    Unresolved: string;
    /// <summary>Persistent fields by kind, attributed or not.</summary>
    Counts: TDfmrKindCounts;
    /// <summary>Persistent fields that belong to no table the DFM states.</summary>
    Unattributed: TArray<string>;
    /// <summary>The persistent fields in DFM order, attributed or not.</summary>
    Fields: TArray<TDfmrFieldRef>;
    /// <summary>Calc / internal-calc fields with a storable body, with a blocked body, without a body.</summary>
    BodyOk: Integer;
    BodyBlocked: Integer;
    BodyNone: Integer;
    /// <summary>The FROM tables of a join (a SELECT over several tables), in order; empty = no join. A join has no
    /// TableName and is not unresolved: each field has its own table (design 2026-11-26-join-field-origin).</summary>
    JoinTables: TArray<string>;
    /// <summary>Fields of a join without a table: Name = FieldName, Value = why (never a guess).</summary>
    NoTable: TArray<TDfmrPair>;
    /// <summary>The links followed to the dataset's source (design 2026-11-26-cross-table-fields 3.1), e.g.
    /// `AttachedTo memA > AttachedTo tblChart`; '' = none.</summary>
    Via: string;
    /// <summary>Kind of the first link (AttachedTo, AttachTable, CloneCursor, CopyDataSet, CopyData, AppendData, Data);
    /// '' = the dataset has no link or the link gives no source.</summary>
    LinkKind: string;
    /// <summary>True when the dataset has a link that gives no source (cycle, two sources, no such dataset).</summary>
    LinkFailed: Boolean;
    /// <summary>The dataset home its fields are stored under (schema 9, 1.67 TT-1): @Form.Dataset, also in TableName;
    /// '' = the dataset has a Firebird table, is a join or is unresolved.</summary>
    Home: string;
    /// <summary>The dataset a home is filled from (its one CopyDataSet / AttachedTo link to a dataset that has no table);
    /// '' = none.</summary>
    LinkedFrom: string;
  end;

  /// <summary>Calc fields of joins that read several tables (design 2026-11-26-cross-table-fields 3.1 CHILD END).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrCrossTotals = record
    /// <summary>Placed: a home table and a chosen path to every other table they read.</summary>
    Placed: Integer;
    /// <summary>Not placed: no child end, two child ends, a table joined twice, a path not chosen.</summary>
    Unresolved: Integer;
    /// <summary>Distinct DL_FIELD_INPUTS rows (table, field, alias) the placed fields need.</summary>
    Inputs: Integer;
    /// <summary>Distinct FK relations the inputs' paths use.</summary>
    FkUsed: Integer;
    /// <summary>FORM relations offered (a form's join on a parent key with no FK, ruling XQ6).</summary>
    Offered: Integer;
  end;

  /// <summary>What one change writes; parallel to the change set.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas) ?, DRagLint.CLI.RepoGridRead.GridDatasetTables/4 (DRagLint.CLI.RepoGridRead.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddChange (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddGridChange (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddRowChange (DRagLint.FieldRepo.DfmReadPlan.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.EventSync</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrChangeItem = record
    /// <summary>Key of a DL_FIELDS_INFO change.</summary>
    TableName: string;
    FieldName: string;
    /// <summary>Key of a DL_GRID_COLUMNS change; FormName '' = a DL_FIELDS_INFO change.</summary>
    FormName: string;
    ViewName: string;
    ColumnName: string;
    /// <summary>Columns to write.</summary>
    Columns: TArray<TDfmrPair>;
    /// <summary>DL_RELATIONS or DL_FIELD_INPUTS for a cross-table change (schema 4), DL_DATASET_HOMES for a dataset home
    /// (schema 9), DL_GRID_VIEW_EVENTS for a view event (schema 11, 1.69.1),
    /// DL_DATASET_EVENTS for a dataset event (schema 14, 2.9); '' = a field or grid change.</summary>
    RowTable: string;
    /// <summary>DL_GRID_VIEW_EVENTS only: the change.</summary>
    ViewEvent: TFrViewEventChange;
    /// <summary>1.71: DL_LAYOUT_EVENTS only (a column event, DRagLint.FieldRepo.GridColumnEvents): the change. `repo read-grid`
    /// takes these changes of its form's read.</summary>
    LayoutEvent: TFrLayoutEventChange;
    /// <summary>DL_DATASET_EVENTS only (schema 14, 2.9): the change.</summary>
    DatasetEvent: TFrDatasetEventChange;
    /// <summary>1.71: DL_DATASET_ORIGINS only: the rows of the home TableName after the change (all of them).</summary>
    CacheOrigins: TArray<TFrCacheOrigin>;
    /// <summary>DL_RELATIONS only: the DL_RELATION_COLUMNS rows, Name = CHILD_COLUMN, Value = PARENT_COLUMN, in
    /// position order.</summary>
    SubColumns: TArray<TDfmrPair>;
  end;

  /// <summary>A planned read.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoDfm.DatasetsJson (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.PrintText (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TotalsJson (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TotalsOf (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Execute (DRagLint.FieldRepo.DfmReadPlan.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfm, DRagLint.CLI.RepoGridRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrPlan = record
    /// <summary>Direction dfm-to-repo.</summary>
    ChangeSet: TFrChangeSet;
    /// <summary>Items[i] belongs to ChangeSet.Changes[i].</summary>
    Items: TArray<TDfmrChangeItem>;
    /// <summary>One report per read dataset, in DFM order.</summary>
    Datasets: TArray<TDfmrDatasetReport>;
    /// <summary>Everything read but not turned into a change, and every fact to look at.</summary>
    Warnings: TArray<string>;
    /// <summary>Calc fields of joins over several tables.</summary>
    CrossTable: TDfmrCrossTotals;
    /// <summary>2.9: every dataset event of the read that has code, stored already or not; one with Blocked cannot be stored.
    /// Empty below repository schema 14.</summary>
    DatasetEvents: TArray<TFrDatasetEvent>;
    /// <summary>2.15: PlanDfmReadSkipping only: `file: why` for each form it could not read.</summary>
    Unreadable: TArray<string>;
  end;

  /// <summary>Where the fields of a dataset come from (SourceOf).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas) ?, declaration (DRagLint.Index.RepoCopy.pas) ?, DRagLint.FieldRepo.DfmReadPlan.FieldSource (DRagLint.FieldRepo.DfmReadPlan.pas) ?, DRagLint.FieldRepo.DfmReadPlan.SourceOf (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadLookup (DRagLint.FieldRepo.DfmReadPlan.pas) (+16 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadPlan, DRagLint.Index.RepoCopy</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDatasetSource = record
    /// <summary>Table of the calc / lookup fields, and of the data fields without a SELECT; '' = none (Reason says
    /// why, or IsJoin).</summary>
    TableName: string;
    /// <summary>The SELECT, when HasSql.</summary>
    Sql: TDfmrSqlSource;
    /// <summary>The dataset has SQL and no TableName.</summary>
    HasSql: Boolean;
    /// <summary>Why the dataset has no table; '' when it has one.</summary>
    Reason: string;
    /// <summary>A SELECT over several tables: every field has its own table.</summary>
    IsJoin: Boolean;
    /// <summary>Schema facts for unqualified columns; nil = none.</summary>
    Columns: TDfmrColumnCheck;
    /// <summary>Links followed to the source: `AttachedTo memA > CopyDataSet tblX`; '' = none.</summary>
    Via: string;
    /// <summary>Kind of the first link; '' = none.</summary>
    LinkKind: string;
    /// <summary>The dataset has a link (followed or not).</summary>
    Linked: Boolean;
    /// <summary>Copied data fields the unit writes: Name = upper FieldName, Value = `Unit.pas:line`.</summary>
    Written: TArray<TDfmrPair>;
    /// <summary>No table because the dataset -- or the one dataset its link names -- has no TableName and no SQL: a
    /// dataset home can hold its fields (schema 9). False for a join, a SELECT, a table, and a link that fails (cycle,
    /// two sources, no such dataset).</summary>
    Homeless: Boolean;
    /// <summary>When Homeless through a link: the dataset the link names; '' = no link.</summary>
    LinkedFrom: string;
  end;

  /// <summary>What a planner extension sees of a read, and how it adds to the plan (1.56 GCR-2).</summary>
  /// <remarks>
  /// Valid only during the call of the extension; not thread-safe. The host owns everything it returns; the
  /// repository connection is the plan's: an extension only SELECTs.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadDerived.pas), declaration (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadDerived.HasCandidates (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.PlanDerivedFields (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Create (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadDerived, DRagLint.FieldRepo.DfmReadPlan</para>
  /// <para>Directives: abstract</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrPlanHost = class abstract
  public
    /// <summary>The open repository connection of the plan.</summary>
    /// <returns>The connection; never nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.PlanDerivedFields (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Create (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Graph (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Repo</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Repo: TFDConnection; virtual; abstract;
    /// <summary>The DFM files of the read, as given.</summary>
    /// <returns>The files.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Files</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Files: TArray<string>; virtual; abstract;
    /// <summary>The parsed DFM of a file (cached for the read).</summary>
    /// <param name="pFile">Path of a DFM.</param>
    /// <returns>The form.</returns>
    /// <exception cref="EDfmReadError">The file cannot be read.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Block (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.DatasetTable (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.FormOf</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FormOf(const pFile: string): TDfmrForm; virtual; abstract;
    /// <summary>One report per dataset read so far, in DFM order (DfmFile, Dataset, each field's table and
    /// column).</summary>
    /// <returns>The reports.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.HasCandidates (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.DatasetTable (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Run (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Datasets</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Files"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Datasets: TArray<TDfmrDatasetReport>; virtual; abstract;
    /// <summary>The changes planned so far, the planner's own included; Items[i] belongs to Changes[i].</summary>
    /// <returns>The changes.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Changes</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Files"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Changes: TArray<TFrChange>; virtual; abstract;
    /// <summary>What the changes planned so far write.</summary>
    /// <returns>The items, parallel to Changes.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Items</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Items: TArray<TDfmrChangeItem>; virtual; abstract;
    /// <summary>Adds a change of a DL_FIELDS_INFO row.</summary>
    /// <param name="pOp">fcoInsert = a new row (the applier refuses it when the row exists), fcoUpdate = columns of
    /// an existing row (or of a row an earlier chosen change inserts).</param>
    /// <param name="pTable">TABLE_NAME of the row.</param>
    /// <param name="pField">FIELD_NAME of the row.</param>
    /// <param name="pProp">Column the change shows; '' for a whole-row insert.</param>
    /// <param name="pOld">Value shown as the old one.</param>
    /// <param name="pNew">Value shown as the new one.</param>
    /// <param name="pColumns">Columns to write (Name = column, Value = text, '' = NULL); nil = pProp with pNew.</param>
    /// <param name="pChecked">The change's default mark.</param>
    /// <returns>The 0-based index of the change in Changes; its id is the index + 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.PlanField (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddFieldChange</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Files"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddFieldChange(pOp: TFrChangeOp; const pTable, pField, pProp, pOld, pNew: string;
      const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer; virtual; abstract;
    /// <summary>Adds a change of a DL_FIELD_INPUTS or DL_RELATIONS row, as the planner's own cross-table changes
    /// are.</summary>
    /// <param name="pOp">fcoInsert.</param>
    /// <param name="pRowTable">REPO_TABLE_FIELD_INPUTS or REPO_TABLE_RELATIONS.</param>
    /// <param name="pKey">Key text of the row for the change's target (`TABLE|FIELD|ALIAS`, relation name).</param>
    /// <param name="pProp">Column the change shows; '' for a whole-row insert.</param>
    /// <param name="pOld">Value shown as the old one.</param>
    /// <param name="pNew">Value shown as the new one.</param>
    /// <param name="pColumns">The columns of the row, as ApplyDfmRead reads them for that table.</param>
    /// <param name="pChecked">The change's default mark.</param>
    /// <returns>The 0-based index of the change in Changes; its id is the index + 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.PlanInputs (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddRowChange</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Files"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddRowChange(pOp: TFrChangeOp; const pRowTable, pKey, pProp, pOld, pNew: string;
      const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer; virtual; abstract;
    /// <summary>Adds the insert of a DL_RELATIONS row with its DL_RELATION_COLUMNS rows, as the planner's own
    /// relation changes are; a relation the repository stores or this plan already inserts is not added again.</summary>
    /// <param name="pRelation">The relation: Name, ChildTable, ParentTable, Source, ConstraintName, ParentKey and the
    /// column pairs.</param>
    /// <param name="pChecked">The change's default mark; an extension proposes UNCHECKED.</param>
    /// <returns>The 0-based index of the change in Changes (its id is the index + 1); -1 = the relation is stored or
    /// already planned, nothing added.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.Place (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddRelationChange</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Files"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AddRelationChange(const pRelation: TFrRelation; pChecked: Boolean): Integer; virtual; abstract;
    /// <summary>Adds a warning line of the plan (no line twice).</summary>
    /// <param name="pText">The line.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.PlanDerivedFields (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.PlanField (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.PlanInputs (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.ReadDataset (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Warn</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddFieldChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRelationChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.AddRowChange"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Changes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmrPlanHost.Datasets"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Warn(const pText: string); virtual; abstract;
  end;

  /// <summary>A planner extension: called once per PlanDfmRead, after the planner's own changes are planned.</summary>
  /// <param name="pHost"><!-- drag-lint:auto type -->TDfmrPlanHost</param>
  /// <remarks>
  /// An exception it raises ends the plan with that exception.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.RegisterDfmrPlanExtension (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrPlanExtension = reference to procedure(pHost: TDfmrPlanHost);

  /// <summary>Kind of a source that states a field fact (1.69 TT-RECON-ENG): a persistent field of a dataset, a
  /// DB grid column, or (2.14) a control with a caption or a label, a layout item, or a literal in the unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), declaration (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrFactKind = (dfkDataset, dfkGrid, dfkControl);

  /// <summary>Where one field fact comes from (1.69 TT-RECON-ENG, spec E1: every source, not the first only).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.ReconcileRun.ToSource (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrFactSource = record
    /// <summary>Dataset field or grid column.</summary>
    Kind: TDfmrFactKind;
    /// <summary>The DFM file as read (full path).</summary>
    Dfm: string;
    /// <summary>The DFM's root object name.</summary>
    Form: string;
    /// <summary>The dataset component (dfkDataset) or the grid view (dfkGrid).</summary>
    Owner: string;
    /// <summary>The field component (dfkDataset) or the grid column component (dfkGrid).</summary>
    Component: string;
    /// <summary>1-based DFM line of the component's object header; 0 = unknown.</summary>
    Line: Integer;
  end;

  /// <summary>One value one source states for one repository field (1.69 TT-RECON-ENG).</summary>
  /// <remarks>
  /// Column is a DL_FIELDS_INFO column name as read-dfm plans it (FIELD_KIND for every dataset source = the source has
  /// the field; DISPLAY_LABEL normalised, a label equal to the field name included; FIELD_PROPS whole text; event and
  /// calc bodies normalised with their macros), or DFMR_FACT_GRID_PROPERTIES for the Properties.* text of a grid column.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), declaration (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Observe (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.EventSync.TEventSync.Observe (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.EventSync.TEventSync.ReadSource (DRagLint.FieldRepo.EventSync.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrFact = record
    /// <summary>Repository table (a dataset home included), as read-dfm resolves it.</summary>
    TableName: string;
    /// <summary>Repository field (upper case column).</summary>
    FieldName: string;
    /// <summary>DL_FIELDS_INFO column, or DFMR_FACT_GRID_PROPERTIES.</summary>
    Column: string;
    /// <summary>The value as read-dfm would store it.</summary>
    Value: string;
    /// <summary>Why the value cannot be stored; '' = storable.</summary>
    Blocked: string;
    /// <summary>The source that states it.</summary>
    Source: TDfmrFactSource;
  end;

  /// <summary>Receives every field fact of a PlanDfmRead (RegisterDfmrFactObserver).</summary>
  /// <param name="pFact"><!-- drag-lint:auto type -->const TDfmrFact</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.RegisterDfmrFactObserver (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmrFactObserver = reference to procedure(const pFact: TDfmrFact);

const
  /// <summary>TDfmrFact.Column of the Properties.* text of a grid column (TDfmrGridColumn.Properties).</summary>
  DFMR_FACT_GRID_PROPERTIES = '#GRID_PROPERTIES';
  /// <summary>TDfmrFact.Column of a grid column's own Caption (normalised; only a stated, non-empty one).</summary>
  DFMR_FACT_GRID_CAPTION = '#GRID_CAPTION';

/// <summary>Sets the fact observer (1.69 TT-RECON-ENG): PlanDfmRead hands it every value every dataset field and every
/// DB grid column of the read states, with its source.</summary>
/// <param name="pObserver">The observer; nil = none (the default: read-dfm pays nothing).</param>
/// <remarks>
/// One at a time; call on the main thread around one PlanDfmRead (`repo reconcile` registers, plans, and clears it in
/// a try-finally). It does not change the plan: read-dfm's own output is the same with or without an observer.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventSync.TEventSync.ReadSource (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterDfmrFactObserver(const pObserver: TDfmrFactObserver);

/// <summary>Where the fields of a dataset come from, from what its DFM object states: UpdateOptions.UpdateTableName,
/// then TableName, then a SELECT over one table; a SELECT over several tables is a join.</summary>
/// <param name="pDataset">The dataset as read (links are NOT followed here).</param>
/// <param name="pColumns">Schema facts for unqualified columns of a join; nil = none.</param>
/// <returns>The source; TableName '' with a Reason when the DFM states no table.</returns>
/// <remarks>
/// The one resolver of read-dfm and of the index's repository copy (1.56 GCR-2).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.DatasetTable (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.LinkedSource (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadLookup (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ViewDatasetSource (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.Index.RepoCopy.TRepoCopyRun.ReadDataset (DRagLint.Index.RepoCopy.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.DfmReadSql.CleanTableName, DRagLint.FieldRepo.DfmReadSql.ReadSelectSource, System.SysUtils.Format/2</para>
/// <para>Returns: Default(TDatasetSource)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadSql.CleanTableName"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadSql.ReadSelectSource"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SourceOf(const pDataset: TDfmrDataset; const pColumns: TDfmrColumnCheck = nil): TDatasetSource;

/// <summary>The table and column of a persistent field of a dataset.</summary>
/// <param name="pSource">The dataset's source (SourceOf).</param>
/// <param name="pField">The field: FieldName, Kind and Origin are read.</param>
/// <param name="pTable">Receives the table; '' = none.</param>
/// <param name="pColumn">Receives the column, upper case.</param>
/// <param name="pReason">Receives why there is no table ('' when found).</param>
/// <returns>True when the DFM states the table column: a data field of a SELECT through the select list or its
/// Origin, every other field through the dataset's table. A copied data field the unit writes has none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.CodeContext (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.LookupColumn (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.LookupOrigin (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.JoinOrigins (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadColumn (DRagLint.FieldRepo.DfmReadPlan.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmReadSql.SqlFieldColumn/7, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.UpperCase/1</para>
/// <para>Returns: False; SqlFieldColumn(pSource.Sql, pField.FieldName, pField.Origin, pSource.Columns, pTable, pColumn, pReason); pTable &lt;&gt; ''</para>
/// <para>Mutates: pTable (out), pColumn (out), pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadSql.SqlFieldColumn"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.UpperCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FieldSource(const pSource: TDatasetSource; const pField: TDfmrField; out pTable, pColumn, pReason: string): Boolean;

/// <summary>Sets the planner extension (1.56 GCR-2: the call line lane LIN-2 registers into).</summary>
/// <param name="pExtension">The extension; nil = none. One at a time: a second registration replaces the
/// first.</param>
/// <remarks>
/// Call from a unit's initialization or from a test, on the main thread; PlanDfmRead reads it without a
/// lock.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadDerived.initialization (DRagLint.FieldRepo.DfmReadDerived.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterDfmrPlanExtension(const pExtension: TDfmrPlanExtension);

/// <summary>Reads DFMs and plans the changes that bring the repository in line with them.</summary>
/// <param name="pRepo">Open repository connection, schema 4; only SELECTs run.</param>
/// <param name="pFiles">DFM files; the unit of the same name is read for handler code when it exists.</param>
/// <param name="pDataset">Dataset component name (case-insensitive); '' = every dataset of every file.</param>
/// <param name="pCharset">Character set of the FireDAC connection (option --charset), NONE = it has none; '' = as the DFM files state it.</param>
/// <returns>The plan. 1.71: a lookup whose dataset has no table gets the dataset home as DESTTABLE, the home row and one
/// DL_DATASET_ORIGINS change that says what fills it (traced in the index --db names; unknown is stored as unknown). Every change is checked, except alternatives that contradict each other, a data field the
/// repository knows as calc / lookup, a body or lookup wiring of a field that does not become that kind, and the delete
/// of a grid column that is gone from the form; a value that cannot be stored is blocked.</returns>
/// <exception cref="EDfmReadError">A file cannot be read, or no file holds the dataset.</exception>
/// <exception cref="ERepoError">The repository is schema 1, 2 or 3 (run repo migrate first).</exception>
/// <remarks>
/// Ids are 1-based in plan order: the same DFMs and repository always give the same ids.
/// <para>Cross-table (design 2026-11-26-cross-table-fields 3.1, 3.2; X3): a dataset without a table or SQL takes the
/// source of its AttachedTo (DFM) or of a literal AttachTable / CloneCursor / CopyDataSet / CopyData / AppendData /
/// `Data :=` in its unit, transitively; a cycle, or two different sources, is unresolved. A copied data field the unit
/// also writes has no table. A join calc field reading several tables is placed in the CHILD END (the one table from
/// which every other one is reached up the relation graph); every other table becomes an input alias (ruling XQ2: the
/// table name) whose path is chosen by design 3.2 rules 1-5, with the form's ON / WHERE equalities as rule 2. The
/// plan then inserts the DL_FIELD_INPUTS rows (checked) and the DL_RELATIONS rows their paths need: an FK step
/// checked, a FORM relation offered for a join on a parent key without an FK unchecked (ruling XQ6), and an input that
/// goes through an offered relation unchecked.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoDfm.ReadOnRepo (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoGridRead.GridDatasetTables/4 (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.EventSync.TEventSync.MapDatasets (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.EventSync.TEventSync.ReadSource (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.EventWrites.TFormTables.Reports (DRagLint.FieldRepo.EventWrites.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Create, DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Execute, DRagLint.FieldRepo.Schema.RepoSchemaVersion, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: VRead.Execute(pFiles, pDataset)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.TDfmRead.Execute"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanDfmRead(pRepo: TFDConnection; const pFiles: TArray<string>; const pDataset: string; const pCharset: string = ''): TDfmrPlan;

/// <summary>PlanDfmRead that leaves out a form it cannot read and plans from the others (2.15, repo read-dfm).</summary>
/// <param name="pRepo">Open repository connection, schema 4; only SELECTs run.</param>
/// <param name="pFiles">DFM files.</param>
/// <param name="pDataset">Dataset component name (case-insensitive); '' = every dataset of every file.</param>
/// <param name="pCharset">Character set of the connection, as for PlanDfmRead; '' = from the forms.</param>
/// <param name="pOwnQueries">Classes of the project that descend from a FireDAC query or table: a form states field classes on
/// them as on a TFDQuery. nil = only the TFD* names count.</param>
/// <returns>The plan of the readable forms; Unreadable names the others, one `file: why` line each.</returns>
/// <exception cref="EDfmReadError">No readable file holds the dataset pDataset.</exception>
/// <exception cref="ERepoError">The repository is schema 1, 2 or 3 (run repo migrate first).</exception>
/// <remarks>A caller that needs every form of its list uses PlanDfmRead.</remarks>
function PlanDfmReadSkipping(pRepo: TFDConnection; const pFiles: TArray<string>; const pDataset: string; const pCharset: string = '';
  const pOwnQueries: TArray<string> = nil): TDfmrPlan;

/// <summary>The fields the repository has for a table, as the field selection of a dataset sees them.</summary>
/// <param name="pRepo">Open repository connection, schema 3; only a SELECT runs.</param>
/// <param name="pTable">Table name (case-insensitive).</param>
/// <returns>One record per DL_FIELDS_INFO row, in FIELD_NAME order, graphical columns included; a row with an unknown
/// FIELD_KIND counts as data.</returns>
/// <exception cref="EFrKindError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Kinds.FrKindFromCode: unknown FIELD_KIND code %d</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoDfm.DatasetsJson (DRagLint.CLI.RepoDfm.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Kinds.FrKindCodeKnown, DRagLint.FieldRepo.Kinds.FrKindFromCode, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.Sql.WideBind.OpenWide</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.FrKindCodeKnown"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.FrKindFromCode"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TableFieldsOf(pRepo: TFDConnection; const pTable: string): TArray<TFrSelectionField>;

/// <summary>Applies chosen changes of a plan in one transaction.</summary>
/// <param name="pRepo">Open read-write repository connection, the one the plan was made from.</param>
/// <param name="pPlan">The plan.</param>
/// <param name="pChosen">Changes to apply (the checked ones, or those a --select file named).</param>
/// <returns>One `replacing OLD with NEW` line per applied change.</returns>
/// <exception cref="ERepoError">Two chosen changes set the same value, a chosen change is blocked, or it needs a row
/// whose insert was not chosen (a DL_FIELD_INPUTS row needs its DL_FIELDS_INFO row and every DL_RELATIONS row of its
/// PATH); nothing is written.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoDfm.ReadOnRepo (DRagLint.CLI.RepoDfm.pas), DRagLint.FieldRepo.EventSync.TEventSync.Apply (DRagLint.FieldRepo.EventSync.pas), DRagLint.FieldRepo.EventSync.TEventSync.ReadSource (DRagLint.FieldRepo.EventSync.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.AddColumn.NextFieldPosition, DRagLint.FieldRepo.CacheOrigin.SaveCacheOrigins, DRagLint.FieldRepo.ChangeSet.ApplyLogLine, DRagLint.FieldRepo.DatasetEvents.ApplyDatasetEventChange, DRagLint.FieldRepo.DfmReadPlan.ApplyField, DRagLint.FieldRepo.DfmReadPlan.ApplyGrid, DRagLint.FieldRepo.DfmReadPlan.ApplyHome, DRagLint.FieldRepo.DfmReadPlan.ApplyInput, DRagLint.FieldRepo.DfmReadPlan.ApplyRelation, DRagLint.FieldRepo.DfmReadPlan.CheckChosen, DRagLint.FieldRepo.GridColumnEvents.ApplyLayoutEventChange, DRagLint.FieldRepo.GridViewEvents.ApplyViewEventChange</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 46 lines (full implementation)</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Transaction: starts, commits, rolls back</para>
/// <seealso cref="DRagLint.FieldRepo.AddColumn.NextFieldPosition"/>
/// <seealso cref="DRagLint.FieldRepo.CacheOrigin.SaveCacheOrigins"/>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.ApplyLogLine"/>
/// <seealso cref="DRagLint.FieldRepo.DatasetEvents.ApplyDatasetEventChange"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.ApplyField"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyDfmRead(pRepo: TFDConnection; const pPlan: TDfmrPlan; const pChosen: TArray<TFrChange>): TArray<string>;

/// <summary>The properties of a DL_FIELDS_INFO.FIELD_PROPS text, one entry per property.</summary>
/// <param name="pProps">FIELD_PROPS: text DFM lines, CRLF or LF between them.</param>
/// <returns>A line that does not start with a blank starts an entry; the indented lines after it (a value over several
/// lines) belong to it, joined with CRLF. Blank lines are left out; none for ''.</returns>
/// <remarks>
/// Read-dfm compares two FIELD_PROPS texts as sets of these entries; write-dfm applies them one by one.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadPlan.PropSet (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ApplyFieldProps (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.Reconcile.RcMergeFieldProp (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcSplitFieldProps (DRagLint.FieldRepo.Reconcile.pas)</para>
/// <para>Calls: System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Trim/0</para>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrFieldPropGroups(const pProps: string): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.SchemaFacts,
  DRagLint.FieldRepo.DfmReadCalc,
  DRagLint.FieldRepo.DfmReadLinks,
  DRagLint.FieldRepo.DfmReadInherit,
  DRagLint.FieldRepo.RelationRepo,
  DRagLint.FieldRepo.CrossTable,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridRead,
  DRagLint.FieldRepo.GridReadPlan,
  DRagLint.FieldRepo.GridViewEventRead,
  DRagLint.FieldRepo.CaptionSources,
  DRagLint.FieldRepo.CaptionRule,
  DRagLint.FieldRepo.CacheOriginTrace,
  DRagLint.FieldRepo.AddColumn,
  DRagLint.FieldRepo.CalcLoop,
  DRagLint.FieldRepo.DatasetHome,
  DRagLint.FieldRepo.FieldClass,
  DRagLint.FieldRepo.ConnCharset;

const
  COL_DISPLAY_LABEL = 'DISPLAY_LABEL'; // planned with the OQ3 caption rule (v162 ORM3-FILL)
  KIND_INHERITED = 'inherited'; // TDfmrDataset.ObjKind of a dataset the ancestor DFM declares
  CHAIN_LEVELS = 32;            // ancestor forms followed for handler code; more is a cycle
  FIELDS_TABLE = 'DL_FIELDS_INFO';
  SCHEMA_WITH_INPUTS = 4; // X3 writes DL_FIELD_INPUTS / DL_RELATIONS rows (design 2.3)
  BOOL_FALSE = 'False';
  COL_IS_DEFAULT = 'IS_DEFAULT';
  COL_RELATION = 'RELATION_NAME';
  COL_BINDING = 'BINDING';
  COL_ALIAS = 'ALIAS';
  COL_PATH = 'PATH';
  SQL_RELATION_ROW = 'SELECT * FROM "DL_RELATIONS" WHERE "RELATION_NAME" = :N';
  SQL_RELATION_COLUMNS = 'SELECT * FROM "DL_RELATION_COLUMNS" WHERE "RELATION_NAME" = :N';
  SQL_INPUT_ROW = 'SELECT * FROM "DL_FIELD_INPUTS" WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F AND "BINDING" = :B ' +
    'AND "ALIAS" = :A';
  SQL_STORED_INPUTS = 'SELECT "TABLE_NAME", "FIELD_NAME", "ALIAS", "PATH" FROM "DL_FIELD_INPUTS" WHERE "BINDING" = ''''';
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  COL_KIND = 'FIELD_KIND';
  COL_IS_CALC = 'ISCALCULATED';
  COL_IS_LOOKUP = 'ISLOOKUP';
  NON_DATA_KINDS = [frkCalc, frkLookup, frkInternalCalc, frkAggregate];
  VALUE_TRUE = 'True';
  CODE_TRUE = '1';
  CODE_FALSE = '0';
  COL_BODY = 'CALC_BODY';
  EVENT_CALC = 'OnCalcFields';
  OWNER_NAME_LEN = 128; // DL_DATASET_EVENTS.OWNER_NAME
  COL_SOURCE_KEY = 'SOURCEKEY';
  COL_DEST_TABLE = 'DESTTABLE';
  COL_DEST_KEY = 'DESTKEY';
  COL_DEST_VALUE = 'DESTVALUE';
  COL_VISIBLE = 'VISIBLE';
  FORMAT_COLUMNS: array[0..1] of string = ('DISPLAY_FORMAT', 'EDIT_FORMAT');
  COL_FORM = 'FORM_NAME';
  COL_VIEW = 'VIEW_NAME';
  COL_COLUMN = 'COLUMN_NAME';
  COL_INDEX = 'COLUMN_INDEX';
  OBJECT_KIND = 'object';
  PROP_ORIGIN = 'ORIGIN'; // the one change of DL_DATASET_ORIGINS: all rows of a home
  SQL_ROWS = 'SELECT F.*, D."CHARSET" AS "DOMAIN_CHARSET" FROM "DL_FIELDS_INFO" F LEFT JOIN "DL_DOMAINS" D ' +
    'ON D."DOMAIN_NAME" = F."DOMAIN_NAME"';
  SQL_FIELD_ROW = 'SELECT * FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';
  SQL_HOME_ROW = 'SELECT * FROM "DL_DATASET_HOMES" WHERE "HOME_NAME" = :H';
  SQL_TABLE_FIELDS = 'SELECT "FIELD_NAME", "FIELD_KIND", "SOURCEKEY", "CALC_BODY" FROM "DL_FIELDS_INFO" ' +
    'WHERE UPPER("TABLE_NAME") = UPPER(:T) ORDER BY "FIELD_NAME"';
  SQL_TABLE_FIELDS_PLAIN = 'SELECT "FIELD_NAME", "FIELD_KIND", "SOURCEKEY", "CALC_BODY" FROM "DL_FIELDS_INFO" ' +
    'WHERE UPPER("TABLE_NAME") = UPPER(:T) AND COALESCE("DERIVED_KIND", '''') = '''' ORDER BY "FIELD_NAME"';
  SQL_RECONCILED = 'SELECT "TABLE_NAME", "FIELD_NAME", "PROPERTY", "VALUE", "DECIDED_AT_UTC" FROM "DL_FIELD_PROVENANCE"';
  SQL_GRID_ROW = 'SELECT * FROM "DL_GRID_COLUMNS" WHERE "FORM_NAME" = :F AND "VIEW_NAME" = :V AND "COLUMN_NAME" = :C';
  SQL_GRID_FORM = 'SELECT * FROM "DL_GRID_COLUMNS" WHERE UPPER("FORM_NAME") = UPPER(:F) ORDER BY "VIEW_NAME", "COLUMN_INDEX", "COLUMN_NAME"';
  MULTI_FIELD = ';';
  WARN_VALUE_LEN = 60; // a warning shows the start of a value; the change set has all of it
  { who states a value, as the warning about different values names it (2.15) }
  SHOWN_BY_DATASETS = 'datasets';
  SHOWN_BY_GRIDS = 'grids';
  SHOWN_BY_LABELS = 'labels';
  SHOWN_BY_FORMS = 'forms';

  { Columns the schema owns: written with a new row, never updated from a DFM. }
  INSERT_ONLY: array[0..2] of string = ('FIELD_AS_TYPE', 'VAR_TYPE', 'STRING_SIZE');

type
  { One value a dataset states for a column. }
  TFactValue = record
    Value: string;
    Blocked: string;
    Source: string;
    Count: Integer; // how many components state this value (the OQ3 caption tie-break)
    Shown: Boolean; // 2.14: no persistent field states it, a grid, a control or a label of a form shows it
    Borrowed: Boolean; // 2.14: Shown, and the forms show the same caption for other fields it fits as well or better
    ShownAs: string; // 2.15: Shown only: who shows it (SHOWN_BY_...), for the warning when the values differ
  end;

  { Everything the read datasets state about one column (or event) of a field. }
  TFactColumn = record
    Name: string;
    Values: TArray<TFactValue>;
    procedure Add(const pValue, pBlocked, pSource: string);
    function Good: TArray<TFactValue>;
  end;

  { A caption a form shows for a field without a persistent field that states it (2.14). }
  TShownCaption = record
    Caption: string;
    Source: string;
    IsLabel: Boolean; // a label beside the control, not a caption of its own
    ShownAs: string;  // SHOWN_BY_...
  end;

  { The caption votes of one field, in the order of the read. }
  TShownField = class
    TableName: string;
    FieldName: string;
    Captions: TArray<TShownCaption>;
  end;

  TFieldFacts = class;

  { Told of every value added to a TFieldFacts (the fact observer, 1.69 TT-RECON-ENG). }
  TFactAdded = reference to procedure(pFacts: TFieldFacts; const pColumn, pValue, pBlocked: string);

  TFieldFacts = class
    TableName: string;
    FieldName: string;
    Columns: TArray<TFactColumn>;
    OnAdded: TFactAdded; // nil = no fact observer
    DoubtfulClass: string; // a class FireDAC refuses by default, as write-dfm wrote it before 2.14; '' = none
    DoubtfulSource: string; // the component that states it
    NewColumns: TArray<TFrNewColumn>; // the column each data field would get when the schema has none (2.9 FEV29-D)
    procedure AddNewColumn(const pColumn: TFrNewColumn);
    procedure Add(const pColumn, pValue, pBlocked, pSource: string);
    procedure AddShown(const pCaption, pSource, pShownAs: string; pBorrowed: Boolean);
    function Kinds: TArray<TFactValue>;
  end;

  { A DL_FIELDS_INFO row the repository has. }
  TRepoRow = record
    TableName: string;
    FieldName: string;
    IsColumn: Boolean; // the schema read has a type for it
    Kind: TFrFieldKind;
    FieldType: Integer; // RDB$FIELD_TYPE and what belongs to it, for the class of the field (2.14)
    SubType: Integer;
    Scale: Integer;
    Charset: string;
    Props: string; // FIELD_PROPS
    Body: string; // CALC_BODY
  end;

  { A column of a grid view, read or stored. }
  TGridRow = record
    FormName: string;
    ViewName: string;
    ColumnName: string;
    Owned: Boolean; // a STORED row only: its VIEW_CLASS is set, i.e. read-grid wrote it
    Values: TArray<TDfmrPair>; // TABLE_NAME, FIELD_NAME, COLUMN_INDEX, then in a schema-5 repository PROPERTIES_CLASS_NAME, PROPERTIES; '' = NULL
    function Key: string;
    function Text: string;
  end;

  { A DL_FIELD_INPUTS row a placed cross-table calc field needs (design 2.2, default binding). }
  TPlannedInput = record
    TableName: string;
    FieldName: string;
    Alias: string;
    Target: string;
    Rule: string;
    Source: string;
    Steps: TArray<TFrRelation>;
    function Path: string;
  end;

  { The table and column of one field of a join; Table '' = none, Why says why. }
  TFieldOrigin = record
    Table: string;
    Column: string;
    Why: string;
  end;

  TOrigins = TDictionary<string, TFieldOrigin>; // lower-case component name -> origin

  { The dataset behind a grid view. }
  TViewSource = record
    Found: Boolean;
    Local: Boolean; // the dataset is on the form of the view
    Form: TDfmrForm;
    Dataset: TDfmrDataset;
    Source: TDatasetSource;
    Context: TDfmrCodeContext;
  end;

  { A lookup cache: a dataset home some lookup field names. }
  TCacheRef = record
    Home: string;
    DfmFile: string;
    Dataset: string;
  end;

  TDfmRead = class(TDfmrPlanHost)  // dl:ok high-response@327f, god-class@327f -- REVIEWED 2026-11-23 TT-DFMREAD (2026-11-27 GCR-2: re-read with the nine one-line TDfmrPlanHost overrides): one read = collect facts + compare; private to the unit, its response set is FireDAC, dictionary and string calls
  strict private
    FRepo: TFDConnection;
    FPlan: TDfmrPlan;
    FWarnings: TStringList;
    FRows: TDictionary<string, TRepoRow>;
    FSchemaTables: TDictionary<string, Boolean>;
    FForms: TDictionary<string, TDfmrForm>;
    FRoots: TDictionary<string, string>; // `folder|root object` -> DFM; `folder|` = the folder was listed
    FUnits: TObjectDictionary<string, TDfmrUnit>;
    FFacts: TObjectDictionary<string, TFieldFacts>;
    FOrder: TList<TFieldFacts>;
    FGridRows: TList<TGridRow>;
    FGridSeen: TDictionary<string, Boolean>; // key of every row of FGridRows
    FGridForms: TArray<TFrGridReadForm>; // the forms with view events, in file order (ReadViewEvents)
    FLayoutRows: TArray<TFrLayoutEvent>; // 1.71: the column events of DL_LAYOUT_EVENTS, one per key (ReadLayoutEvents)
    FDatasetEvents: TArray<TFrDatasetEvent>; // 2.9: the events of the datasets themselves (ReadDatasetEvents)
    FDatasetEventsLeftOut: Integer; // datasets with events an older repository cannot hold
    FEditors: Boolean;        // the repository has the editor columns of DL_GRID_COLUMNS (schema 5)
    FEditorsLeftOut: Integer; // read columns with an editor that an older repository cannot hold
    FSlice2: Boolean;         // the repository has LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS (schema 7)
    FSlice2LeftOut: Integer;  // read non-data fields with such a cell that an older repository cannot hold
    FHomes: Boolean;          // the repository has DL_DATASET_HOMES (schema 9, 1.67 TT-1)
    FHomesLeftOut: Integer;   // datasets with no table that an older repository cannot give a home
    FHomeList: TList<TFrDatasetHome>; // the homes of the read, first DFM first
    FHomeSeen: TDictionary<string, string>; // upper home name -> DFM that gave it
    FOrigins: Boolean;        // DESTTABLE holds a home name, DL_DATASET_ORIGINS exists (schema 12, 1.71)
    FCaches: TList<TCacheRef>; // the homes a lookup field of the read takes its values from
    FChanges: TList<TFrChange>;
    FItems: TList<TDfmrChangeItem>;
    FColumns: TDfmrColumnCheck; // the repository's schema facts, for SqlFieldColumn
    FGraph: TFrRelationGraph;                      // the repository's relation graph (design 3.2)
    FBaseRelations: TArray<TFrRelation>;           // FGraph's edges, to copy it with a form's offers
    FKeys: TArray<TFrTableKey>;                    // PK / UNIQUE constraints of the schema facts
    FStoredRelations: TArray<string>;              // upper-case DL_RELATIONS names
    FStoredInputs: TDictionary<string, string>;    // TABLE|FIELD|ALIAS (default binding, upper) -> PATH
    FOffers: TDictionary<string, TFrRelation>;     // upper name -> offered FORM relation
    FOfferOrder: TList<TFrRelation>;
    FInputs: TList<TPlannedInput>;
    FUnitTexts: TDictionary<string, string>;       // lower-case .pas path -> source ('' = none)
    FUnitLinks: TDictionary<string, TArray<TDfmrLink>>;
    FAncestry: IDfmrAncestry; // 1.56 ANCDFM: datasets of an inherited form or module, completed from the ancestor DFM
    FModules: IDfmrModuleFinder; // 1.56 GCR-2: a module that is not in the folder of the form
    FConnCharsets: IConnCharsetFinder; // 2.14: the character set of a dataset's connection
    FTextClasses: TStringList; // form dataset (connection X)=field A -> B, text fields FireDAC refuses (2.14)
    FFiles: TArray<string>;      // the files of the read (TDfmrPlanHost.Files)
    FSkipUnreadable: Boolean;    // 2.15: a form that cannot be read is listed in the plan, not raised
    FOwnQueries: TArray<string>; // 2.15: the project's descendants of a FireDAC query or table
    FCross: TDfmrCrossTotals;
    FUnchecked: TDictionary<string, string>;      // KeyOf(table, field) of a placed field whose input needs an offer -> why
    FFactSource: TDfmrFactSource; // the component whose facts are being read (fact observer, 1.69 TT-RECON-ENG)
    FReconciled: TDictionary<string, string>; // TABLE|FIELD|PROPERTY of a DL_FIELD_PROVENANCE row -> its winner (schema 10)
    FShown: TObjectDictionary<string, TShownField>;  // KeyOf(table, field) -> the captions the forms show (2.14)
    FShownOrder: TList<TShownField>;
    FCaptionTables: TDictionary<string, TArray<TViewSource>>; // `form|data source|dataset|table` -> the datasets behind it
    procedure AddShown(const pTable, pField, pCaption, pSource, pShownAs: string);
    function DataSourceDataset(const pForm: TDfmrForm; const pName: string; out pDataset: string): Boolean;
    function CaptionDatasets(const pForm: TDfmrForm; const pCaption: TCaptionSource): TArray<TViewSource>;
    function CaptionField(const pForm: TDfmrForm; const pCaption: TCaptionSource; const pDataset: string;
      out pTable, pField: string): Boolean;
    function ReportedField(const pView: TViewSource; const pName: string; out pTable, pField: string): Boolean;
    function ComponentField(const pForm: TDfmrForm; const pName: string; out pTable, pField: string): Boolean;
    procedure ReadShown(const pForm: TDfmrForm; const pDataset: string);
    procedure ReadInheritedLabels(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pFields: TArray<TDfmrFieldRef>);
    function BorrowedCaptions: TArray<string>;
    procedure MergeShown;
    procedure LoadReconciled;
    function Reconciled(pFacts: TFieldFacts; const pColumn: string; out pWhy: string): Boolean;
    procedure Observe(const pTable, pField, pColumn, pValue, pBlocked: string);
    procedure LoadRows;
    procedure LoadCrossTable;
    function UnitText(const pFile: string): string;
    function FormChain(const pForm: TDfmrForm): TArray<string>;
    function CodeLinksTo(const pForm: TDfmrForm; const pDataset: TDfmrDataset): TArray<TDfmrLink>;
    function LinkedSource(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pChain, pNames: TArray<string>): TDatasetSource;
    function KeyOfTable(const pTable: string; const pColumns: TArray<string>): string;
    function OfferFor(const pChild, pParent, pKey: string; const pChildColumns, pParentColumns: TArray<string>): TFrRelation;
    function DatasetGraph(const pSource: TDatasetSource; out pFormRelations: TArray<string>): TFrRelationGraph;
    function PlaceSeveral(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;
      const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>; const pKey: string;
      pGraph: TFrRelationGraph; const pFormRelations: TArray<string>; out pWhy: string): Boolean;
    procedure PlaceAllSeveral(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;
      const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>; pSeveral: TList<string>);
    procedure PlanRelations;
    procedure PlanInputs;
    procedure AddHome(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource);
    procedure PlanHomes;
    procedure AddCacheLookup(const pForm: TDfmrForm; const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
    procedure PlanOrigins;
    procedure UncheckOffered;
    procedure UncheckOrphanInputs;
    function HasSchemaColumn(const pTable, pColumn: string; out pKnown: Boolean): Boolean;
    function CalcBodyOf(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pContext: TDfmrCodeContext;
      const pField: TDfmrField): TDfmrBody;
    procedure JoinOrigins(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;
      const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>);
    function Form(const pFile: string): TDfmrForm;
    function ReadableFiles(const pFiles: TArray<string>): TArray<string>;
    function UnitOf(const pFile: string): TDfmrUnit;
    function SiblingForm(const pFile, pRoot: string): string;
    function CodeForm(const pForm: TDfmrForm; const pDataset, pField: string): TDfmrForm;
    function FactsOf(const pTable, pField: string): TFieldFacts;
    function LookupTarget(const pForm: TDfmrForm; const pName: string; out pDataset: TDfmrDataset): Boolean;
    procedure ReadDataset(const pForm: TDfmrForm; const pOwn: TDfmrDataset);
    procedure ReadField(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pOwnerSource: TDatasetSource;
      const pField: TDfmrField; const pTable, pColumn: string);
    procedure ReadLookup(const pForm: TDfmrForm; const pOwner: TDfmrDataset; const pOwnerSource: TDatasetSource;
      const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
    procedure ReadNonDataCells(const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
    procedure ReadCalc(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pBody: TDfmrBody;
      const pField: TDfmrField; pFacts: TFieldFacts; var pReport: TDfmrDatasetReport);
    procedure ReadEvents(const pForm: TDfmrForm; const pContext: TDfmrCodeContext; const pEvents: TArray<TDfmrPair>;
      const pOwner: string; pFacts: TFieldFacts; pOrigins: TOrigins = nil);
    function OwnerForm(const pForm: TDfmrForm; const pName: string; out pOwner: TDfmrForm; out pLocal: string): Boolean;
    function ViewDatasetSource(const pOwner: TDfmrForm; const pDataset: TDfmrDataset): TDatasetSource;
    function ViewSource(const pForm: TDfmrForm; const pView: TDfmrGridView): TViewSource;
    procedure ReadView(const pForm: TDfmrForm; const pView: TDfmrGridView; const pDataset: string);
    procedure ReadColumn(const pForm: TDfmrForm; const pView: TDfmrGridView; const pSource: TViewSource; pIndex: Integer);
    /// <summary>Stores the OnGetDisplayText / OnCustomDrawCell code of a grid column in the field row of
    /// (pTable, pField): a Firebird table or a dataset home ('@Form.Dataset', since 1.69).</summary>
    /// <remarks>A column with no field or with no table is listed in a warning and nothing is stored. A banded column is
    /// skipped: since 1.71 every event of it goes to DL_LAYOUT_EVENTS (ReadLayoutEvents).</remarks>
    procedure ReadColumnEvents(const pForm: TDfmrForm; const pView: TDfmrGridView; const pSource: TViewSource;
      const pColumn: TDfmrGridColumn; const pTable, pField: string);
    procedure WarnEvents(const pWhere, pWhy: string; const pEvents: TArray<TDfmrPair>);
    procedure PlanGridForm(const pForm: string; pDeletes: Boolean);
    procedure PlanGridRow(const pRow: TGridRow; pOld: TDictionary<string, TGridRow>);
    function AddGridChange(pOp: TFrChangeOp; const pRow: TGridRow; const pProp, pOldValue, pNewValue: string): Integer;
    procedure WarnForm(const pWhere: string; const pBody: TDfmrBody);
    function AddChange(pOp: TFrChangeOp; const pFacts: TFieldFacts; const pProp, pOld, pNew: string): Integer;
    procedure WarnNoRow(pFacts: TFieldFacts);
    procedure PlanNew(pFacts: TFieldFacts);
    function LacksColumn(pFacts: TFieldFacts): Boolean;
    function PlanAddColumn(pFacts: TFieldFacts; const pCells: TArray<TDfmrPair>): Boolean;
    procedure ReadNewColumn(const pField: TDfmrField; const pSource: TDatasetSource; pFacts: TFieldFacts; const pWhere: string);
    procedure PlanExisting(pFacts: TFieldFacts; const pRow: TRepoRow);
    procedure PlanDoubtfulClass(pFacts: TFieldFacts; const pStored: string; pFirst: Integer);
    procedure WarnCalcLoops;
    procedure CheckTextClass(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pField: TDfmrField; pFacts: TFieldFacts);
    procedure WarnTextClasses;
    function IsFireDacSet(const pClass: string): Boolean;
    function PropsWithClass(const pDataset: TDfmrDataset; const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string): string;
    procedure ListRoots(const pFolder: string);
    function PlanKind(pFacts: TFieldFacts; const pRow: TRepoRow; pQuery: TFDQuery): TFrFieldKind;
    procedure PlanColumn(pFacts: TFieldFacts; const pColumn: TFactColumn; const pOld: string);
    procedure PlanCaption(pFacts: TFieldFacts; const pColumn: TFactColumn; const pOld: string);
    function NewRowBlock(pFacts: TFieldFacts): string;
    procedure PlanAll(const pFiles: TArray<string>; pDeletes: Boolean);
    procedure ReadViewEvents(const pForm: TDfmrForm; pFirstReport: Integer; const pDataset: string);
    procedure PlanViewEvents(pDeletes: Boolean);
    function ViewContext(const pForm: TDfmrForm; const pViewName: string; var pTable: string): TDfmrCodeContext;
    procedure AddLayoutRow(const pRow: TFrLayoutEvent; const pWhere: string);
    procedure ReadLayoutEvents(const pForm: TDfmrForm; const pGrid: TFrGridReadForm);
    procedure PlanLayoutEventChanges;
    procedure ReadDatasetEvents(const pForm: TDfmrForm; const pOwn, pFull: TDfmrDataset; const pSource: TDatasetSource;
      const pReason: string; pWithCalc: Boolean);
    procedure ReadDatasetEvent(const pForm: TDfmrForm; const pEvent: TDfmrPair; const pContext: TDfmrCodeContext;
      const pRow: TFrDatasetEvent);
    procedure PlanDatasetEventChanges;
  public
    constructor Create(pRepo: TFDConnection; const pCharset: string);
    destructor Destroy; override;
    function Execute(const pFiles: TArray<string>; const pDataset: string): TDfmrPlan;
    property SkipUnreadable: Boolean write FSkipUnreadable;
    property OwnQueries: TArray<string> write FOwnQueries;
    function Repo: TFDConnection; override;
    function Files: TArray<string>; override;
    function FormOf(const pFile: string): TDfmrForm; override;
    function Datasets: TArray<TDfmrDatasetReport>; override;
    function Changes: TArray<TFrChange>; override;
    function Items: TArray<TDfmrChangeItem>; override;
    function AddFieldChange(pOp: TFrChangeOp; const pTable, pField, pProp, pOld, pNew: string;
      const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer; override;
    function AddRowChange(pOp: TFrChangeOp; const pRowTable, pKey, pProp, pOld, pNew: string;
      const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer; override;
    function AddRelationChange(const pRelation: TFrRelation; pChecked: Boolean): Integer; override;
    procedure Warn(const pText: string); override;
  end;

var
  { The planner extension (RegisterDfmrPlanExtension); nil = none. }
  GPlanExtension: TDfmrPlanExtension;
  { The fact observer (RegisterDfmrFactObserver); nil = none. }
  GFactObserver: TDfmrFactObserver;

procedure RegisterDfmrPlanExtension(const pExtension: TDfmrPlanExtension);
begin
  GPlanExtension := pExtension;
end;

procedure RegisterDfmrFactObserver(const pObserver: TDfmrFactObserver);
begin
  GFactObserver := pObserver;
end;

function KeyOf(const pTable, pField: string): string;
begin
  Result := UpperCase(pTable) + '|' + UpperCase(pField);
end;

function MakePair(const pName, pValue: string): TDfmrPair;
begin
  Result.Name := pName;
  Result.Value := pValue;
end;

function SameValue(const pA, pB: string): Boolean;
begin
  Result := pA.Replace(#13#10, #10) = pB.Replace(#13#10, #10);
end;

function FrFieldPropGroups(const pProps: string): TArray<string>;
var
  VLine: string;
begin
  Result := nil;
  for VLine in pProps.Replace(#13#10, #10).Split([#10]) do
    if VLine.Trim = '' then
      Continue
    else if (Length(Result) = 0) or not VLine.StartsWith(' ') then
      Result := Result + [VLine]
    else
      Result[High(Result)] := Result[High(Result)] + #13#10 + VLine;
end;

{ FIELD_PROPS as a set: its entries sorted, `Name = ''` left out (the default of a string property). The RTL streams
  the properties of a field in its own order (and an aggregate's DisplayName = ''), so a written field read back is
  the same set in another order. }
function PropSet(const pProps: string): string;
var
  VList: TStringList;
  VGroup: string;
begin
  VList := TStringList.Create;
  try
    for VGroup in FrFieldPropGroups(pProps) do
      if not VGroup.EndsWith(' = ''''') then
        VList.Add(VGroup);
    VList.Sort;
    Result := VList.Text;
  finally
    VList.Free;
  end;
end;

{ SameValue, but FIELD_PROPS compares as a set (PropSet). }
function SameCell(const pColumn, pA, pB: string): Boolean;
begin
  Result := if pColumn = REPO_COL_FIELD_PROPS then PropSet(pA) = PropSet(pB) else SameValue(pA, pB);
end;

{ TFactColumn }

procedure TFactColumn.Add(const pValue, pBlocked, pSource: string);
var
  VValue: TFactValue;
begin
  for var VI:= 0 to High(Values) do
    if SameCell(Name, Values[VI].Value, pValue) and (Values[VI].Blocked = pBlocked) then
    begin
      Inc(Values[VI].Count);
      Exit;
    end;
  VValue.Value := pValue;
  VValue.Blocked := pBlocked;
  VValue.Source := pSource;
  VValue.Count := 1;
  VValue.Shown := False;
  VValue.Borrowed := False;
  Values := Values + [VValue];
end;

{ The storable values; every value when none is storable. }
function TFactColumn.Good: TArray<TFactValue>;
var
  VValue: TFactValue;
begin
  Result := nil;
  for VValue in Values do
    if VValue.Blocked = '' then
      Result := Result + [VValue];
  if Length(Result) = 0 then
    Result := Values;
end;

{ TFieldFacts }

procedure AddFact(var pList: TArray<TFactColumn>; const pColumn, pValue, pBlocked, pSource: string);
var
  VColumn: TFactColumn;
begin
  for var i := 0 to High(pList) do
    if SameText(pList[i].Name, pColumn) then
    begin
      pList[i].Add(pValue, pBlocked, pSource);
      Exit;
    end;
  VColumn := Default(TFactColumn);
  VColumn.Name := pColumn;
  VColumn.Add(pValue, pBlocked, pSource);
  pList := pList + [VColumn];
end;

procedure TFieldFacts.Add(const pColumn, pValue, pBlocked, pSource: string);
var
  VTable: TRepoTable;
  VColumn: TRepoColumn;
  VBlocked: string;
begin
  VBlocked := pBlocked;
  if (VBlocked = '') and FindRepoTable(FIELDS_TABLE, VTable) and VTable.FindColumn(pColumn, VColumn)
    and (VColumn.MaxLen > 0) and (Length(pValue) > VColumn.MaxLen) then
    VBlocked := Format('longer than %s(%d)', [pColumn, VColumn.MaxLen]);
  AddFact(Columns, pColumn, pValue, VBlocked, pSource);
  if Assigned(OnAdded) then
    OnAdded(Self, pColumn, pValue, VBlocked);
end;

{ One entry per type; one without a type only as long as there is no other. }
procedure TFieldFacts.AddNewColumn(const pColumn: TFrNewColumn);
var
  VColumn: TFrNewColumn;
begin
  for VColumn in NewColumns do
    if VColumn.TypeText = pColumn.TypeText then
      Exit;
  if pColumn.Problem = '' then
    NewColumns := NewColumns + [pColumn]
  else
    NewColumns := [pColumn] + NewColumns;
end;

{ True when a persistent field states a caption that names something (not ZZ). }
function StatesCaption(const pColumn: TFactColumn): Boolean;
var
  VValue: TFactValue;
begin
  Result := False;
  for VValue in pColumn.Values do
    Result := Result or not (VValue.Shown or IsPlaceholderCaption(VValue.Value));
end;

{ A caption of a grid, a control or a label. It is a vote for a caption a persistent field states; only when none does it
  is a value of its own. The fact observer has it already (TDfmRead.ReadShown). }
procedure TFieldFacts.AddShown(const pCaption, pSource, pShownAs: string; pBorrowed: Boolean);
var
  VI, VValue: Integer;
  VOnAdded: TFactAdded;
begin
  for VI := 0 to High(Columns) do
    if Columns[VI].Name = COL_DISPLAY_LABEL then
    begin
      for VValue := 0 to High(Columns[VI].Values) do
        if SameCaption(Columns[VI].Values[VValue].Value, pCaption) and (Columns[VI].Values[VValue].Blocked = '') then
        begin
          Inc(Columns[VI].Values[VValue].Count);
          if Columns[VI].Values[VValue].Shown and (Columns[VI].Values[VValue].ShownAs <> pShownAs) then
            Columns[VI].Values[VValue].ShownAs := SHOWN_BY_FORMS;
          Exit;
        end;
      if StatesCaption(Columns[VI]) then
        Exit;
    end;
  VOnAdded := OnAdded;
  OnAdded := nil;
  Add(COL_DISPLAY_LABEL, pCaption, '', pSource);
  OnAdded := VOnAdded;
  for VI := 0 to High(Columns) do
    if Columns[VI].Name = COL_DISPLAY_LABEL then
    begin
      Columns[VI].Values[High(Columns[VI].Values)].Shown := True;
      Columns[VI].Values[High(Columns[VI].Values)].Borrowed := pBorrowed;
      Columns[VI].Values[High(Columns[VI].Values)].ShownAs := pShownAs;
    end;
end;

function TFieldFacts.Kinds: TArray<TFactValue>;
var
  VColumn: TFactColumn;
begin
  Result := nil;
  for VColumn in Columns do
    if VColumn.Name = COL_KIND then
      Exit(VColumn.Good);
end;

{ ---- sources ---- }

function SourceOf(const pDataset: TDfmrDataset; const pColumns: TDfmrColumnCheck = nil): TDatasetSource;
var
  VTable: TDfmrSqlTable;
begin
  Result := Default(TDatasetSource);
  Result.Columns := pColumns;
  Result.HasSql := (pDataset.TableName = '') and (pDataset.Sql <> '');
  if Result.HasSql then
    Result.Sql := ReadSelectSource(pDataset.Sql);
  if pDataset.UpdateTableName <> '' then
    Result.TableName := CleanTableName(pDataset.UpdateTableName)
  else if pDataset.TableName <> '' then
    Result.TableName := CleanTableName(pDataset.TableName)
  else if not Result.HasSql then
  begin
    Result.Reason := 'no TableName and no SQL in the DFM';
    Result.Homeless := True;
  end
  else if Result.Sql.Reason <> '' then
    Result.Reason := Result.Sql.Reason
  else if Length(Result.Sql.Tables) = 1 then
    Result.TableName := Result.Sql.Tables[0].Name
  else
  begin
    Result.IsJoin := True;
    Result.Reason := Format('the SQL reads %d tables:', [Length(Result.Sql.Tables)]);
    for VTable in Result.Sql.Tables do
      Result.Reason := Result.Reason + ' ' + VTable.Name;
  end;
end;

{ The table and column of a persistent field; False = the DFM does not state it. A calc / lookup field of a join gets
  its table from TDfmRead.JoinOrigins, not here. }
function FieldSource(const pSource: TDatasetSource; const pField: TDfmrField; out pTable, pColumn, pReason: string): Boolean;
var
  VWrite: TDfmrPair;
begin
  pTable := pSource.TableName;
  pColumn := UpperCase(Trim(pField.FieldName));
  pReason := pSource.Reason;
  if pField.Kind = frkData then
    for VWrite in pSource.Written do
      if SameText(VWrite.Name, pColumn) then
      begin
        pTable := '';
        pReason := 'written in code after the copy (' + VWrite.Value + ')';
        Exit(False);
      end;
  if (pField.Kind = frkData) and pSource.HasSql and (pSource.Sql.Reason = '') then
    Exit(SqlFieldColumn(pSource.Sql, pField.FieldName, pField.Origin, pSource.Columns, pTable, pColumn, pReason));
  Result := pTable <> '';
end;

{ The macro a field gets in handler code: the column of its own table. In a join every field with a table has one (the
  table of the whole body is checked afterwards); a calc or lookup field of a join is named by its FieldName. }
function CodeContext(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource): TDfmrCodeContext;
var
  VField: TDfmrField;
  VCode: TDfmrCodeField;
  VTable, VColumn, VReason: string;
begin
  Result := Default(TDfmrCodeContext);
  Result.FormClass := pForm.FormClass;
  Result.Dataset := pDataset.Name;
  Result.Components := pForm.Components;
  for VField in pDataset.Fields do
  begin
    VCode.CompName := VField.CompName;
    VCode.DataName := VField.FieldName;
    VCode.IsCalc := VField.Kind in [frkCalc, frkInternalCalc];
    VCode.MacroName := '';
    if pSource.IsJoin and (VField.Kind in [frkCalc, frkInternalCalc, frkLookup]) then
      VColumn := UpperCase(Trim(VField.FieldName))
    else if (not FieldSource(pSource, VField, VTable, VColumn, VReason)) or ((not pSource.IsJoin) and (VTable <> pSource.TableName)) then
      VColumn := '';
    if IsValidIdent(VColumn) then
      VCode.MacroName := VColumn;
    Result.Fields := Result.Fields + [VCode];
  end;
end;

{ TGridRow }

function TGridRow.Key: string;
begin
  Result := UpperCase(FormName + '|' + ViewName + '|' + ColumnName);
end;

{ The stored values, NULLs left out. }
function TGridRow.Text: string;
var
  VPair: TDfmrPair;
begin
  Result := '';
  for VPair in Values do
    if VPair.Value <> '' then
      Result := Result + (if Result = '' then '' else '; ') + VPair.Name + '=' + VPair.Value;
end;

{ The persistent field of a dataset by its FieldName; a data field of that name when it has none. }
function NamedField(const pDataset: TDfmrDataset; const pName: string): TDfmrField;
var
  VField: TDfmrField;
begin
  Result := Default(TDfmrField);
  Result.FieldName := pName;
  for VField in pDataset.Fields do
    if SameText(VField.FieldName, Trim(pName)) then
      Exit(VField);
end;

{ TDfmRead }

constructor TDfmRead.Create(pRepo: TFDConnection; const pCharset: string);
begin
  inherited Create;
  FRepo := pRepo;
  FWarnings := TStringList.Create(dupIgnore, False, False);
  FRows := TDictionary<string, TRepoRow>.Create;
  FSchemaTables := TDictionary<string, Boolean>.Create;
  FForms := TDictionary<string, TDfmrForm>.Create;
  FRoots := TDictionary<string, string>.Create;
  FUnits := TObjectDictionary<string, TDfmrUnit>.Create([doOwnsValues]);
  FFacts := TObjectDictionary<string, TFieldFacts>.Create([doOwnsValues]);
  FShown := TObjectDictionary<string, TShownField>.Create([doOwnsValues]);
  FShownOrder := TList<TShownField>.Create;
  FCaptionTables := TDictionary<string, TArray<TViewSource>>.Create;
  FOrder := TList<TFieldFacts>.Create;
  FGridRows := TList<TGridRow>.Create;
  FGridSeen := TDictionary<string, Boolean>.Create;
  FEditors := RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_DERIVED;
  FSlice2 := RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_SLICE2;
  FHomes := RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_HOMES;
  FHomeList := TList<TFrDatasetHome>.Create;
  FHomeSeen := TDictionary<string, string>.Create;
  FOrigins := RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_ORIGINS;
  FCaches := TList<TCacheRef>.Create;
  FChanges := TList<TFrChange>.Create;
  FItems := TList<TDfmrChangeItem>.Create;
  FColumns := HasSchemaColumn;
  FStoredInputs := TDictionary<string, string>.Create;
  FOffers := TDictionary<string, TFrRelation>.Create;
  FOfferOrder := TList<TFrRelation>.Create;
  FInputs := TList<TPlannedInput>.Create;
  FUnitTexts := TDictionary<string, string>.Create;
  FUnitLinks := TDictionary<string, TArray<TDfmrLink>>.Create;
  FModules := NewDfmrModuleFinder;
  FAncestry := NewDfmrAncestry(Form, FModules);
  FConnCharsets := NewConnCharsetFinder(pCharset);
  FTextClasses := TStringList.Create;
  FUnchecked := TDictionary<string, string>.Create;
  FReconciled := TDictionary<string, string>.Create;
end;

function TDfmRead.HasSchemaColumn(const pTable, pColumn: string; out pKnown: Boolean): Boolean;
var
  VRow: TRepoRow;
begin
  pKnown := FSchemaTables.ContainsKey(UpperCase(pTable));
  Result := pKnown and FRows.TryGetValue(KeyOf(pTable, pColumn), VRow) and VRow.IsColumn;
end;

destructor TDfmRead.Destroy;
begin
  FTextClasses.Free;
  FCaches.Free;
  FHomeSeen.Free;
  FHomeList.Free;
  FUnchecked.Free;
  FReconciled.Free;
  FUnitLinks.Free;
  FUnitTexts.Free;
  FInputs.Free;
  FOfferOrder.Free;
  FOffers.Free;
  FStoredInputs.Free;
  FGraph.Free;
  FItems.Free;
  FChanges.Free;
  FGridSeen.Free;
  FGridRows.Free;
  FOrder.Free;
  FCaptionTables.Free;
  FShownOrder.Free;
  FShown.Free;
  FFacts.Free;
  FUnits.Free;
  FRoots.Free;
  FForms.Free;
  FSchemaTables.Free;
  FRows.Free;
  FWarnings.Free;
  inherited;
end;

procedure TDfmRead.LoadRows;
var
  VQuery: TFDQuery;
  VTable, VField, VType, VKind, VSubType, VScale, VCharset, VOwnCharset, VBody, VProps: TField;
  VRow: TRepoRow;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FRepo;
    VQuery.Open(SQL_ROWS);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    VType := VQuery.FieldByName('FIELD_TYPE');
    VKind := VQuery.FieldByName(COL_KIND);
    VSubType := VQuery.FieldByName('FIELD_SUBTYPE');
    VScale := VQuery.FieldByName('FIELD_SCALE');
    VCharset := VQuery.FieldByName('DOMAIN_CHARSET');
    VOwnCharset := VQuery.FindField(REPO_COL_CHARSET);
    VBody := VQuery.FindField(COL_BODY);
    VProps := VQuery.FindField(REPO_COL_FIELD_PROPS);
    while not VQuery.Eof do
    begin
      VRow.TableName := VTable.AsString;
      VRow.FieldName := VField.AsString;
      VRow.IsColumn := VType.AsInteger <> 0;
      VRow.Kind := if FrKindCodeKnown(VKind.Value) then FrKindFromCode(VKind.Value) else frkData;
      VRow.FieldType := VType.AsInteger;
      VRow.SubType := VSubType.AsInteger;
      VRow.Scale := VScale.AsInteger;
      VRow.Charset := if (VOwnCharset = nil) or (Trim(VOwnCharset.AsString) = '') then Trim(VCharset.AsString) else Trim(VOwnCharset.AsString);
      VRow.Props := if VProps = nil then '' else VProps.AsString;
      VRow.Body := if VBody = nil then '' else VBody.AsString;
      FRows.AddOrSetValue(KeyOf(VRow.TableName, VRow.FieldName), VRow);
      if VRow.IsColumn then
        FSchemaTables.AddOrSetValue(UpperCase(VRow.TableName), True);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  LoadReconciled;
end;

{ 1.69 TT-RECON-ENG (spec E6): the (field, property) pairs `repo reconcile --apply` decided; the repository is their
  source from then on. }
procedure TDfmRead.LoadReconciled;
var
  VQuery: TFDQuery;
begin
  if RepoSchemaVersion(FRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FRepo;
    VQuery.Open(SQL_RECONCILED);
    while not VQuery.Eof do
    begin
      FReconciled.AddOrSetValue(UpperCase(VQuery.Fields[0].AsString + '|' + VQuery.Fields[1].AsString + '|' +
        VQuery.Fields[2].AsString), VQuery.Fields[4].AsString + ': ' + VQuery.Fields[3].AsString);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ True when a change of pColumn would overwrite a reconciled winner: the column itself, or for FIELD_PROPS any of its
  reconciled lines. pWhy = `reconciled <date>: <winner>`. }
function TDfmRead.Reconciled(pFacts: TFieldFacts; const pColumn: string; out pWhy: string): Boolean;
var
  VPair: TPair<string, string>;
  VKey: string;
begin
  pWhy := '';
  if FReconciled.Count = 0 then
    Exit(False);
  VKey := UpperCase(pFacts.TableName + '|' + pFacts.FieldName + '|' + pColumn);
  if FReconciled.TryGetValue(VKey, pWhy) then
  begin
    pWhy := 'reconciled ' + pWhy;
    Exit(True);
  end;
  if pColumn <> REPO_COL_FIELD_PROPS then
    Exit(False);
  for VPair in FReconciled do
    if VPair.Key.StartsWith(VKey + ':') then
      pWhy := pWhy + (if pWhy = '' then 'reconciled ' else '; ') + VPair.Key.Substring(Length(VKey) + 1) + ' ' + VPair.Value;
  Result := pWhy <> '';
end;


{ ---- cross-table (design 2026-11-26-cross-table-fields 3.1, 3.2) ---- }

{ pTables in the order of the FROM clause. }
function InFromOrder(const pSource: TDatasetSource; const pTables: TArray<string>): TArray<string>;
var
  VTable: TDfmrSqlTable;
begin
  Result := nil;
  for VTable in pSource.Sql.Tables do
    if MatchText(VTable.Name, pTables) and (not MatchText(VTable.Name, Result)) then
      Result := Result + [VTable.Name];
end;

function TPlannedInput.Path: string;
var
  VStep: TFrRelation;
begin
  Result := '';
  for VStep in Steps do
    Result := Result + (if Result = '' then '' else REPO_PATH_SEPARATOR) + VStep.Name;
end;

function InputKey(const pTable, pField, pAlias: string): string;
begin
  Result := UpperCase(pTable + '|' + pField + '|' + pAlias);
end;

procedure TDfmRead.LoadCrossTable;
var
  VSkipped: TArray<string>;
  VQuery: TFDQuery;
begin
  FGraph := LoadRelationGraph(FRepo, VSkipped);
  FBaseRelations := FGraph.Relations;
  FKeys := LoadTableKeys(FRepo);
  FStoredRelations := LoadStoredRelationNames(FRepo);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FRepo;
    VQuery.Open(SQL_STORED_INPUTS);
    while not VQuery.Eof do
    begin
      FStoredInputs.AddOrSetValue(InputKey(VQuery.Fields[0].AsString, VQuery.Fields[1].AsString, VQuery.Fields[2].AsString),
        VQuery.Fields[3].AsString);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ The source of a form's unit, '' when there is none (cached: links and writes are read from it). }
function TDfmRead.UnitText(const pFile: string): string;
var
  VPas: string;
begin
  VPas := LowerCase(ChangeFileExt(pFile, '.pas'));
  if FUnitTexts.TryGetValue(VPas, Result) then
    Exit;
  Result := if TFile.Exists(VPas) then TSourceFile.ReadAllText(VPas) else '';
  FUnitTexts.Add(VPas, Result);
end;

{ The DFM of the form, then of each ancestor form it inherits from, nearest first (the units of these DFMs hold the code
  a descendant runs: an inherited component's links, field writes and calc bodies are in the ancestor's unit). }
function TDfmRead.FormChain(const pForm: TDfmrForm): TArray<string>;
var
  VFile: string;
  VLevel: Integer;
begin
  Result := [pForm.FileName];
  VFile := pForm.FileName;
  for VLevel := 1 to CHAIN_LEVELS do
  begin
    VFile := FAncestry.AncestorFile(VFile);
    if (VFile = '') or MatchText(VFile, Result) then
      Exit;
    Result := Result + [VFile];
  end;
end;

{ The literal links whose receiver is the dataset (`X`, `Self.X`) in the form's unit and in the units of its ancestors. }
function TDfmRead.CodeLinksTo(const pForm: TDfmrForm; const pDataset: TDfmrDataset): TArray<TDfmrLink>;
var
  VKey, VFile: string;
  VAll: TArray<TDfmrLink>;
  VLink, VCopy: TDfmrLink;
begin
  Result := nil;
  for VFile in FormChain(pForm) do
  begin
    VKey := LowerCase(VFile);
    if not FUnitLinks.TryGetValue(VKey, VAll) then
    begin
      VAll := ReadCodeLinks(UnitText(VFile));
      FUnitLinks.Add(VKey, VAll);
    end;
    for VLink in VAll do
      if SameText(VLink.Target, pDataset.Name) then
      begin
        VCopy := VLink;
        VCopy.UnitFile := VFile;
        Result := Result + [VCopy];
      end;
  end;
end;
{ The source of a dataset, through AttachedTo and the literal link calls of its unit when it has no table and no SQL
  (design 3.1). pChain holds `file|dataset` of the datasets already on the way (cycle guard), pNames their names. }
function TDfmRead.LinkedSource(const pForm: TDfmrForm; const pDataset: TDfmrDataset;  // dl:ok too-many-exit-points@edb2 -- REVIEWED 2026-11-26 XTABLE X3: each Exit is one reason a link gives no source (none, two sources, no dataset, cycle, source without table, not a copy); guard clauses read in rule order
  const pChain, pNames: TArray<string>): TDatasetSource;
var
  VLinks: TArray<TDfmrLink>;
  VLink: TDfmrLink;
  VSources, VWhere: TArray<string>;
  VOwner: TDfmrForm;
  VSource: TDfmrDataset;
  VSub: TDatasetSource;
  VLocal, VKey, VKind, VFile: string;
  VFound: Boolean;
  VFields, VWrites: TArray<TDfmrPair>;
  VField: TDfmrField;
  VPair: TDfmrPair;
begin
  Result := SourceOf(pDataset, FColumns);
  if (Result.TableName <> '') or Result.HasSql then
    Exit;
  VLinks := CodeLinksTo(pForm, pDataset);
  if pDataset.AttachedTo <> '' then
  begin
    VLink.Kind := dlkAttachedTo;
    VLink.Target := pDataset.Name;
    VLink.Source := pDataset.AttachedTo;
    VLink.Line := 0;
    VLinks := [VLink] + VLinks;
  end;
  if Length(VLinks) = 0 then
    Exit;
  Result.Linked := True;
  Result.Homeless := False; // a link that fails leaves the dataset unresolved
  VSources := nil;
  VWhere := nil;
  for VLink in VLinks do
    if not MatchText(VLink.Source, VSources) then
    begin
      VSources := VSources + [VLink.Source];
      VWhere := VWhere + [DfmrLinkKindName(VLink.Kind) + ' ' + VLink.Source + ' (' + (if VLink.Line = 0
        then ExtractFileName(pForm.FileName) else ExtractFileName(ChangeFileExt(VLink.UnitFile, '.pas')) + ':' + IntToStr(VLink.Line)) + ')'];
    end;
  if Length(VSources) > 1 then
  begin
    Result.Reason := Format('linked to %d sources: %s', [Length(VSources), string.Join(', ', VWhere)]);
    Exit;
  end;
  VLink := VLinks[0];
  VKind := DfmrLinkKindName(VLink.Kind);
  VFound := False;
  VSource := Default(TDfmrDataset);
  if OwnerForm(pForm, VLink.Source, VOwner, VLocal) then
    VFound := FAncestry.FindDataset(VOwner, VLocal, VSource);
  if not VFound then
  begin
    Result.Reason := Format('linked to %s (%s), which is no dataset of the form or of a module beside it', [VLink.Source, VKind]);
    Exit;
  end;
  VKey := LowerCase(VOwner.FileName + '|' + VSource.Name);
  if MatchText(VKey, pChain) then
  begin
    Result.Reason := 'the links ' + string.Join(' > ', pNames) + ' > ' + VSource.Name + ' are a cycle';
    Exit;
  end;
  VSub := LinkedSource(VOwner, VSource, pChain + [VKey], pNames + [VSource.Name]);
  if (VSub.TableName = '') and (not VSub.IsJoin) then
  begin
    Result.Reason := if VSub.Linked then VSub.Reason
      else Format('linked to %s (%s), which has no table: %s', [VLink.Source, VKind, VSub.Reason]);
    Result.Homeless := VSub.Homeless; // 1.67 TT-1: the source has no table either: a home of its own (Q2 A)
    Result.LinkedFrom := if VSub.Homeless then VLink.Source else '';
    Exit;
  end;
  Result := VSub;
  Result.Linked := True;
  Result.LinkKind := VKind;
  Result.Via := VKind + ' ' + VLink.Source + (if VSub.Via = '' then '' else ' > ' + VSub.Via);
  Result.Written := nil;
  if not DfmrLinkIsCopy(VLink.Kind) then
    Exit;
  VFields := nil;
  for VField in pDataset.Fields do
    if VField.Kind = frkData then
      VFields := VFields + [MakePair(VField.CompName, VField.FieldName)];
  for VFile in FormChain(pForm) do
  begin
    VWrites := ReadFieldWrites(UnitText(VFile), pDataset.Name, VFields);
    for VPair in VWrites do
      Result.Written := Result.Written + [MakePair(VPair.Name, ExtractFileName(ChangeFileExt(VFile, '.pas')) + ':' + VPair.Value)];
  end;
end;

{ The PK / UNIQUE constraint of pTable on exactly pColumns (any order); '' = none. }
function TDfmRead.KeyOfTable(const pTable: string; const pColumns: TArray<string>): string;
var
  VKey: TFrTableKey;
  VLeft, VRight: TArray<string>;
begin
  Result := '';
  VLeft := Copy(pColumns);
  TArray.Sort<string>(VLeft, TIStringComparer.Ordinal);
  for VKey in FKeys do
    if SameText(VKey.TableName, pTable) then
    begin
      VRight := Copy(VKey.Columns);
      TArray.Sort<string>(VRight, TIStringComparer.Ordinal);
      if (Length(VLeft) > 0) and SameText(string.Join(',', VLeft), string.Join(',', VRight)) then
        Exit(VKey.ConstraintName);
    end;
end;

{ A FORM relation for a join on a parent key (ruling XQ6): the one already offered for the same child, parent and
  columns, else a new one named `CHILD_PARENT` (`_2`, ... on a clash). }
function TDfmRead.OfferFor(const pChild, pParent, pKey: string; const pChildColumns, pParentColumns: TArray<string>): TFrRelation;
var
  VRel: TFrRelation;
  VBase: string;
  VN: Integer;

  function Taken(const pName: string): Boolean;
  var
    VBaseRel: TFrRelation;
  begin
    Result := FOffers.ContainsKey(UpperCase(pName)) or MatchText(pName, FStoredRelations);
    for VBaseRel in FBaseRelations do
      Result := Result or SameText(VBaseRel.Name, pName);
  end;

begin
  for VRel in FOfferOrder do
    if SameText(VRel.ChildTable, pChild) and SameText(VRel.ParentTable, pParent)
      and SameText(string.Join(',', VRel.ChildColumns), string.Join(',', pChildColumns))
      and SameText(string.Join(',', VRel.ParentColumns), string.Join(',', pParentColumns)) then
      Exit(VRel);
  Result := Default(TFrRelation);
  VBase := UpperCase(pChild + '_' + pParent);
  Result.Name := VBase;
  VN := 1;
  while Taken(Result.Name) do
  begin
    Inc(VN);
    Result.Name := VBase + '_' + IntToStr(VN);
  end;
  Result.ChildTable := pChild;
  Result.ParentTable := pParent;
  Result.Source := REPO_RELATION_FORM;
  Result.ParentKey := pKey;
  Result.ChildColumns := pChildColumns;
  Result.ParentColumns := pParentColumns;
  FOffers.Add(UpperCase(Result.Name), Result);
  FOfferOrder.Add(Result);
end;

function SamePairs(const pChildA, pParentA, pChildB, pParentB: TArray<string>): Boolean;
var
  VA, VB: TArray<string>;
  VI: Integer;
begin
  Result := (Length(pChildA) = Length(pChildB)) and (Length(pChildA) = Length(pParentA)) and
    (Length(pChildB) = Length(pParentB));
  if not Result then
    Exit;
  VA := nil;
  VB := nil;
  for VI := 0 to High(pChildA) do  // dl:ok index-possibly-out-of-range@c1ec -- REVIEWED 2026-11-26 XTABLE X3: the four lengths are compared equal before the loop (Exit otherwise)
  begin
    VA := VA + [UpperCase(pChildA[VI] + '=' + pParentA[VI])];
    VB := VB + [UpperCase(pChildB[VI] + '=' + pParentB[VI])];
  end;
  TArray.Sort<string>(VA);
  TArray.Sort<string>(VB);
  Result := string.Join(',', VA) = string.Join(',', VB);
end;

{ The relations the form's own joins use (design 3.2 rule 2): the equalities between two FROM entries, grouped per
  entry pair, matched to the graph's one-step relations column for column; a group that matches none and ends on a
  parent key is offered as a FORM relation (XQ6). Returns FGraph, or a copy of it with this dataset's offers (the
  caller frees a copy): an offer is no edge for another dataset. }
function TDfmRead.DatasetGraph(const pSource: TDatasetSource; out pFormRelations: TArray<string>): TFrRelationGraph;
type
  TJoinGroup = record
    ATable, BTable, AAlias, BAlias: string;
    ACols, BCols: TArray<string>;
  end;
var
  VGroups: TArray<TJoinGroup>;
  VGroup: TJoinGroup;
  VJoin: TDfmrSqlJoin;
  VI: Integer;
  VFound, VMatched: Boolean;
  VPath: TFrRelationPath;
  VRel: TFrRelation;
  VOffers: TArray<TFrRelation>;
  VKeyA, VKeyB: string;
begin
  pFormRelations := nil;
  VGroups := nil;
  VOffers := nil;
  for VJoin in pSource.Sql.Joins do
  begin
    if SameText(VJoin.LeftTable, VJoin.RightTable) then
      Continue;
    VGroup := Default(TJoinGroup);
    if CompareText(VJoin.LeftAlias, VJoin.RightAlias) <= 0 then
    begin
      VGroup.ATable := VJoin.LeftTable;
      VGroup.AAlias := VJoin.LeftAlias;
      VGroup.BTable := VJoin.RightTable;
      VGroup.BAlias := VJoin.RightAlias;
      VGroup.ACols := [VJoin.LeftColumn];
      VGroup.BCols := [VJoin.RightColumn];
    end
    else
    begin
      VGroup.ATable := VJoin.RightTable;
      VGroup.AAlias := VJoin.RightAlias;
      VGroup.BTable := VJoin.LeftTable;
      VGroup.BAlias := VJoin.LeftAlias;
      VGroup.ACols := [VJoin.RightColumn];
      VGroup.BCols := [VJoin.LeftColumn];
    end;
    VFound := False;
    for VI := 0 to High(VGroups) do
      if SameText(VGroups[VI].AAlias, VGroup.AAlias) and SameText(VGroups[VI].BAlias, VGroup.BAlias) then
      begin
        VGroups[VI].ACols := VGroups[VI].ACols + VGroup.ACols;
        VGroups[VI].BCols := VGroups[VI].BCols + VGroup.BCols;
        VFound := True;
      end;
    if not VFound then
      VGroups := VGroups + [VGroup];
  end;
  for VGroup in VGroups do
  begin
    VMatched := False;
    for VPath in FGraph.FindPaths(VGroup.ATable, VGroup.BTable, 1) do
      if SamePairs(VPath.Steps[0].ChildColumns, VPath.Steps[0].ParentColumns, VGroup.ACols, VGroup.BCols) then
      begin
        pFormRelations := pFormRelations + [VPath.Steps[0].Name];
        VMatched := True;
      end;
    for VPath in FGraph.FindPaths(VGroup.BTable, VGroup.ATable, 1) do
      if SamePairs(VPath.Steps[0].ChildColumns, VPath.Steps[0].ParentColumns, VGroup.BCols, VGroup.ACols) then
      begin
        pFormRelations := pFormRelations + [VPath.Steps[0].Name];
        VMatched := True;
      end;
    if VMatched then
      Continue;
    VKeyA := KeyOfTable(VGroup.ATable, VGroup.ACols);
    VKeyB := KeyOfTable(VGroup.BTable, VGroup.BCols);
    if (VKeyB <> '') and (VKeyA = '') then
      VRel := OfferFor(VGroup.ATable, VGroup.BTable, VKeyB, VGroup.ACols, VGroup.BCols)
    else if (VKeyA <> '') and (VKeyB = '') then
      VRel := OfferFor(VGroup.BTable, VGroup.ATable, VKeyA, VGroup.BCols, VGroup.ACols)
    else
      Continue;
    VOffers := VOffers + [VRel];
    pFormRelations := pFormRelations + [VRel.Name];
  end;
  if Length(VOffers) = 0 then
    Exit(FGraph);
  Result := TFrRelationGraph.Create;
  for VRel in FBaseRelations do
    Result.AddRelation(VRel);
  for VRel in VOffers do
    Result.AddRelation(VRel);
end;

{ Places a join calc field that reads several tables (design 3.1 CHILD END, 3.2 rules 1-5): the tables of the fields
  its code reads directly; the home is the one of them from which every other is reached; every other table is an
  input alias (XQ2: the table name) with the chosen path; the body is read again with ALIAS.COLUMN macros. False with
  pWhy when it cannot be placed (never a pick). }
function TDfmRead.PlaceSeveral(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;  // dl:ok too-many-parameters@8c40 -- REVIEWED 2026-11-26 XTABLE X3: private step of JoinOrigins; the parameters are its per-dataset state (form, dataset, source, context, origins, bodies, field, graph, form relations, reason)
  const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>; const pKey: string;
  pGraph: TFrRelationGraph; const pFormRelations: TArray<string>; out pWhy: string): Boolean;
var
  VUsed, VTable, VOther, VHome, VField, VPrefix, VStored: string;
  VTables, VHomes, VOrdered: TArray<string>;
  VOrigin: TFieldOrigin;
  VSqlTable: TDfmrSqlTable;
  VCount, VI: Integer;
  VReaches: Boolean;
  VChoice: TFrPathChoice;
  VInput: TPlannedInput;
  VInputs: TArray<TPlannedInput>;
  VContext: TDfmrCodeContext;
  VDfmField: TDfmrField;
  VStep: TFrRelation;
begin
  Result := False;
  pWhy := '';
  VTables := nil;
  VField := '';
  for VDfmField in pDataset.Fields do
    if SameText(VDfmField.CompName, pKey) then
      VField := UpperCase(Trim(VDfmField.FieldName));
  for VUsed in pBodies[pKey].FieldsUsed do
  begin
    if VUsed = pKey then
      Continue;
    if pOrigins.TryGetValue(VUsed, VOrigin) and (VOrigin.Table <> '') then
    begin
      if not MatchText(VOrigin.Table, VTables) then
        VTables := VTables + [VOrigin.Table];
    end
    else
    begin
      for VDfmField in pDataset.Fields do
        if SameText(VDfmField.CompName, VUsed) then
          pWhy := Format('the calc code reads %s, which has no table of its own', [VDfmField.FieldName]);
      Exit;
    end;
  end;
  VOrdered := InFromOrder(pSource, VTables);
  if Length(VOrdered) < 2 then
    Exit;
  VPrefix := Format('the calc code reads %d tables: %s', [Length(VOrdered), string.Join(' ', VOrdered)]);
  for VTable in VOrdered do
  begin
    VCount := 0;
    for VSqlTable in pSource.Sql.Tables do
      if SameText(VSqlTable.Name, VTable) then
        Inc(VCount);
    if VCount > 1 then
    begin
      pWhy := Format('%s; %s is in the FROM %d times', [VPrefix, VTable, VCount]);
      Exit;
    end;
  end;
  VHomes := nil;
  for VTable in VOrdered do
  begin
    VReaches := True;
    for VOther in VOrdered do
      if (not SameText(VOther, VTable)) and (Length(pGraph.FindPaths(VTable, VOther)) = 0) then
        VReaches := False;
    if VReaches then
      VHomes := VHomes + [VTable];
  end;
  if Length(VHomes) = 0 then
    pWhy := Format('%s; no table of %s reaches all the others', [VPrefix, string.Join(' ', VOrdered)])
  else if Length(VHomes) > 1 then
    pWhy := Format('%s; %s each reach all the others (a 1:1 pair)', [VPrefix, string.Join(' ', VHomes)]);
  if pWhy <> '' then
    Exit;
  VHome := VHomes[0];
  VInputs := nil;
  for VOther in VOrdered do
  begin
    if SameText(VOther, VHome) then
      Continue;
    VInput := Default(TPlannedInput);
    VInput.TableName := VHome;
    VInput.FieldName := VField;
    VInput.Alias := DefaultInputAlias(VOther, 1);
    VInput.Target := VOther;
    VInput.Source := ExtractFileName(pForm.FileName) + ' ' + pDataset.Name;
    if not FStoredInputs.TryGetValue(InputKey(VHome, VField, VInput.Alias), VStored) then
      VStored := '';
    VChoice := pGraph.Choose(VHome, VOther, VStored, pFormRelations);
    if VChoice.Chosen < 0 then
    begin
      pWhy := Format('%s; home %s; %d paths to %s, none chosen (asked once)', [VPrefix, VHome, Length(VChoice.Paths), VOther]);
      Exit;
    end;
    VInput.Steps := VChoice.Paths[VChoice.Chosen].Steps;
    VInput.Rule := PathRuleName(VChoice.Rule);
    VInputs := VInputs + [VInput];
  end;
  VContext := pContext;
  VContext.Fields := Copy(pContext.Fields);
  for VI := 0 to High(VContext.Fields) do
    if pOrigins.TryGetValue(LowerCase(VContext.Fields[VI].CompName), VOrigin) and (VOrigin.Table <> '')
      and (not SameText(VOrigin.Table, VHome)) and MatchText(VOrigin.Table, VOrdered) then
      VContext.Fields[VI].MacroName := DefaultInputAlias(VOrigin.Table, 1) + '.' + VOrigin.Column;
  for VDfmField in pDataset.Fields do
    if SameText(VDfmField.CompName, pKey) then
      pBodies[pKey] := CalcBodyOf(pForm, pDataset, VContext, VDfmField);
  VOrigin := Default(TFieldOrigin);
  VOrigin.Table := VHome;
  VOrigin.Column := VField;
  pOrigins.AddOrSetValue(pKey, VOrigin);
  for VInput in VInputs do
  begin
    FInputs.Add(VInput);
    for VStep in VInput.Steps do
      if FOffers.ContainsKey(UpperCase(VStep.Name)) then
        FUnchecked.AddOrSetValue(KeyOf(VHome, VField), Format('its input %s goes through the offered relation %s: ' +
          'choose the relation, the input and the field together', [VInput.Alias, VStep.Name]));
  end;
  Result := True;
end;

{ Every join calc field of pSeveral (pass 1 found several tables), in DFM order, until none more is placed: a field
  placed may let a field that reads it be placed. Offers of the dataset's joins are made even when no field needs them. }
procedure TDfmRead.PlaceAllSeveral(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;
  const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>; pSeveral: TList<string>);
var
  VGraph: TFrRelationGraph;
  VFormRelations, VOrder: TArray<string>;
  VField: TDfmrField;
  VKey, VWhy: string;
  VPlaced: TDictionary<string, string>; // key -> '' placed, else why not
  VChanged: Boolean;
  VOrigin: TFieldOrigin;
begin
  VGraph := DatasetGraph(pSource, VFormRelations);
  VPlaced := TDictionary<string, string>.Create;
  try
    VOrder := nil;
    for VField in pDataset.Fields do
      if pSeveral.Contains(LowerCase(VField.CompName)) then
        VOrder := VOrder + [LowerCase(VField.CompName)];
    repeat
      VChanged := False;
      for VKey in VOrder do
        if not (VPlaced.TryGetValue(VKey, VWhy) and (VWhy = '')) then
          if PlaceSeveral(pForm, pDataset, pSource, pContext, pOrigins, pBodies, VKey, VGraph, VFormRelations, VWhy) then
          begin
            VPlaced.AddOrSetValue(VKey, '');
            VChanged := True;
          end
          else
            VPlaced.AddOrSetValue(VKey, if VWhy = '' then '-' else VWhy);
    until not VChanged;
    for VKey in VOrder do
      if VPlaced[VKey] = '' then
        Inc(FCross.Placed)
      else
      begin
        Inc(FCross.Unresolved);
        if (VPlaced[VKey] <> '-') and pOrigins.TryGetValue(VKey, VOrigin) then
        begin
          VOrigin.Why := VPlaced[VKey];
          pOrigins.AddOrSetValue(VKey, VOrigin);
        end;
      end;
  finally
    VPlaced.Free;
    if VGraph <> FGraph then
      VGraph.Free;
  end;
end;

function TDfmRead.Form(const pFile: string): TDfmrForm;
var
  VText: string;
begin
  if FForms.TryGetValue(LowerCase(pFile), Result) then
    Exit;
  Result := LoadDfmForm(pFile);
  for VText in Result.Diagnostics do
    FWarnings.Add(ExtractFileName(pFile) + ': ' + VText);
  FForms.Add(LowerCase(pFile), Result);
end;

{ The parsed unit of a form, nil when there is no .pas beside the DFM. }
function TDfmRead.UnitOf(const pFile: string): TDfmrUnit;
var
  VPas: string;
begin
  VPas := ChangeFileExt(pFile, '.pas');
  if FUnits.TryGetValue(LowerCase(VPas), Result) then
    Exit;
  Result := nil;
  if TFile.Exists(VPas) then
    Result := TDfmrUnit.Create(VPas)
  else
    FWarnings.Add(ExtractFileName(pFile) + ': no unit beside the DFM, handler code not read');
  FUnits.Add(LowerCase(VPas), Result);
end;

{ Root objects of the DFMs of a folder; a DFM that cannot be read is a warning. }
procedure TDfmRead.ListRoots(const pFolder: string);
var
  VFile, VRoot: string;
begin
  for VFile in TDirectory.GetFiles(pFolder, '*.dfm') do
    try
      VRoot := LowerCase(pFolder + '|' + DfmRootName(VFile));
      FRoots.AddOrSetValue(VRoot, if FRoots.ContainsKey(VRoot) then '' else VFile);
    except
      on E: EDfmReadError do
        FWarnings.Add('lookup datasets: ' + E.Message);
    end;
end;

{ The one DFM of the same folder whose root object is pRoot ('' = more than one). When the folder has none: the DFM of a
  unit the form's unit uses, anywhere in the project folder (1.56 GCR-2, IDfmrModuleFinder); '' = none or two. }
function TDfmRead.SiblingForm(const pFile, pRoot: string): string;
var
  VFolder: string;
begin
  VFolder := TPath.GetDirectoryName(TPath.GetFullPath(pFile));
  if FRoots.TryAdd(LowerCase(VFolder) + '|', '') then
    ListRoots(VFolder);
  if not FRoots.TryGetValue(LowerCase(VFolder + '|' + pRoot), Result) then
    Result := FModules.ModuleFile(pFile, pRoot);
end;

{ The form whose unit holds the code of an inherited dataset: pForm, or the nearest ancestor of it whose own DFM declares
  the persistent field pField of the dataset (pField '' = states the dataset's OnCalcFields). pForm when no form of the
  chain does. }
function TDfmRead.CodeForm(const pForm: TDfmrForm; const pDataset, pField: string): TDfmrForm;
var
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VFile: string;
  VLevel: Integer;
begin
  Result := pForm;
  VForm := pForm;
  for VLevel := 0 to CHAIN_LEVELS do
  begin
    for VDataset in VForm.Datasets do
      if SameText(VDataset.Name, pDataset) then
      begin
        if (pField = '') and (VDataset.OnCalcFields <> '') then
          Exit(VForm);
        for VField in VDataset.Fields do
          if (pField <> '') and SameText(VField.CompName, pField) then
            Exit(VForm);
      end;
    VFile := FAncestry.AncestorFile(VForm.FileName);
    if VFile = '' then
      Exit;
    VForm := Form(VFile);
  end;
end;

function TDfmRead.FactsOf(const pTable, pField: string): TFieldFacts;
begin
  if FFacts.TryGetValue(KeyOf(pTable, pField), Result) then
    Exit;
  Result := TFieldFacts.Create;
  FFacts.Add(KeyOf(pTable, pField), Result);
  Result.TableName := pTable;
  Result.FieldName := pField;
  if Assigned(GFactObserver) then
    Result.OnAdded :=
      procedure(pFacts: TFieldFacts; const pColumn, pValue, pBlocked: string)
      begin
        Observe(pFacts.TableName, pFacts.FieldName, pColumn, pValue, pBlocked);
      end;
  FOrder.Add(Result);
end;

{ Hands one fact of the component being read (FFactSource) to the fact observer. }
procedure TDfmRead.Observe(const pTable, pField, pColumn, pValue, pBlocked: string);
var
  VFact: TDfmrFact;
begin
  if not Assigned(GFactObserver) then
    Exit;
  VFact.TableName := pTable;
  VFact.FieldName := pField;
  VFact.Column := pColumn;
  VFact.Value := pValue;
  VFact.Blocked := pBlocked;
  VFact.Source := FFactSource;
  GFactObserver(VFact);
end;

{ The form that owns `Name` (this one) or `Module.Name` (a form of the same folder), and the name there. }
function TDfmRead.OwnerForm(const pForm: TDfmrForm; const pName: string; out pOwner: TDfmrForm; out pLocal: string): Boolean;
var
  VFile: string;
  VDot: Integer;
begin
  pOwner := pForm;
  pLocal := pName;
  VDot := pName.IndexOf('.');
  if VDot <= 0 then
    Exit(True);
  VFile := SiblingForm(pForm.FileName, pName.Substring(0, VDot));
  Result := VFile <> '';
  if not Result then
    Exit;
  pOwner := Form(VFile);
  pLocal := pName.Substring(VDot + 1);
end;

{ The dataset `Name` of this form or `Module.Name` of a form of the same folder. }
function TDfmRead.LookupTarget(const pForm: TDfmrForm; const pName: string; out pDataset: TDfmrDataset): Boolean;
var
  VForm: TDfmrForm;
  VName: string;
begin
  pDataset := Default(TDfmrDataset);
  Result := False;
  if OwnerForm(pForm, pName, VForm, VName) then
    Result := FAncestry.FindDataset(VForm, VName, pDataset);
end;

{ The column behind a dataset field a lookup names; pBlocked = why it is none of the dataset's table. An unresolved dataset
  states nothing: the name as written. }
function LookupColumn(const pDataset: TDfmrDataset; const pSource: TDatasetSource; const pName: string;
  out pBlocked: string): string;
var
  VTable, VColumn: string;
begin
  pBlocked := '';
  Result := UpperCase(Trim(pName));
  if pSource.TableName = '' then
    Exit;
  if FieldSource(pSource, NamedField(pDataset, pName), VTable, VColumn, pBlocked) and SameText(VTable, pSource.TableName) then
    Exit(VColumn);
  pBlocked := Format('%s is not a column of %s (%s)', [Result, pSource.TableName,
    if pBlocked = '' then 'it comes from ' + VTable else pBlocked]);
end;

procedure TDfmRead.ReadLookup(const pForm: TDfmrForm; const pOwner: TDfmrDataset; const pOwnerSource: TDatasetSource;
  const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
var
  VDataset: TDfmrDataset;
  VSource: TDatasetSource;
  VMulti, VBlocked, VTable, VKey, VResult: string;
  VPk: TArray<string>;
begin
  VSource := Default(TDatasetSource);
  if LookupTarget(pForm, pField.LookupDataSet, VDataset) then
    VSource := SourceOf(VDataset, FColumns)
  else
    VSource.Reason := 'not found in the DFMs of this folder';
  VTable := VSource.TableName;
  VMulti := if pField.KeyFields.Contains(MULTI_FIELD) or pField.LookupKeyFields.Contains(MULTI_FIELD)
    then 'multi-field lookup key' else '';
  if pField.KeyFields <> '' then
  begin
    VKey := LookupColumn(pOwner, pOwnerSource, pField.KeyFields, VBlocked);
    pFacts.Add(COL_SOURCE_KEY, VKey, if VMulti = '' then VBlocked else VMulti, pSource);
  end;
  VKey := LookupColumn(VDataset, VSource, pField.LookupKeyFields, VBlocked);
  if pField.LookupKeyFields <> '' then
    pFacts.Add(COL_DEST_KEY, VKey, if VMulti = '' then VBlocked else VMulti, pSource);
  if pField.LookupResult <> '' then
  begin
    VResult := LookupColumn(VDataset, VSource, pField.LookupResult, VBlocked);
    pFacts.Add(COL_DEST_VALUE, VResult, VBlocked, pSource);
  end;
  if VTable <> '' then
    pFacts.Add(COL_DEST_TABLE, VTable, '', pSource)
  else if VSource.Homeless then
    AddCacheLookup(pForm, pField, pFacts, pSource)
  else if pField.LookupDataSet <> '' then
    pFacts.Add(COL_DEST_TABLE, pField.LookupDataSet, 'unresolved lookup dataset ' + pField.LookupDataSet + ': ' + VSource.Reason, pSource)
  else
    FWarnings.Add(pSource + ': lookup field without LookupDataSet');
  if (VTable = '') or (pField.LookupKeyFields = '') then
    Exit;
  VPk := PrimaryKey(FRepo, VTable);
  if (Length(VPk) > 0) and ((Length(VPk) > 1) or (not SameText(VPk[0], VKey))) then
    FWarnings.Add(Format('%s: lookup key %s is not the primary key of %s (%s)', [pSource, pField.LookupKeyFields, VTable,
      string.Join(',', VPk)]));
end;

{ 1.71 LOOKUPCACHE: the lookup dataset has no table of its own (a memory table code fills). DESTTABLE is its dataset home,
  which gets a row even when its own fields are read as copies of a table; PlanOrigins says what fills it. }
procedure TDfmRead.AddCacheLookup(const pForm: TDfmrForm; const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
var
  VOwner: TDfmrForm;
  VDataset: TDfmrDataset;
  VHome: TDatasetSource;
  VCache: TCacheRef;
  VLocal, VBlock: string;
begin
  OwnerForm(pForm, pField.LookupDataSet, VOwner, VLocal); // ReadLookup found the dataset through both calls
  FAncestry.FindDataset(VOwner, VLocal, VDataset);
  VCache.Home := DatasetHomeName(VOwner.FormName, VDataset.Name);
  VCache.DfmFile := VOwner.FileName;
  VCache.Dataset := VDataset.Name;
  if not FOrigins then
  begin
    pFacts.Add(COL_DEST_TABLE, pField.LookupDataSet, Format('the lookup dataset %s has no table; a repository of schema %d stores ' +
      'it with its origin (run repo migrate --apply)', [pField.LookupDataSet, REPO_SCHEMA_VERSION_ORIGINS]), pSource);
    Exit;
  end;
  VBlock := DatasetHomeBlock(VCache.Home);
  pFacts.Add(COL_DEST_TABLE, VCache.Home, VBlock, pSource);
  if VBlock <> '' then
    Exit;
  VHome := LinkedSource(VOwner, VDataset, [LowerCase(VOwner.FileName + '|' + VDataset.Name)], [VDataset.Name]);
  VHome.TableName := VCache.Home;
  AddHome(VOwner, VDataset, VHome);
  FCaches.Add(VCache);
end;

procedure TDfmRead.WarnForm(const pWhere: string; const pBody: TDfmrBody);
begin
  if (pBody.Blocked = '') and (Length(pBody.FormNames) > 0) then
    FWarnings.Add(pWhere + ': the code names form components: ' + string.Join(', ', pBody.FormNames));
end;

{ The slice of the dataset's OnCalcFields that computes pField; empty when there is no handler or no unit. }
function TDfmRead.CalcBodyOf(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pContext: TDfmrCodeContext;
  const pField: TDfmrField): TDfmrBody;
var
  VUnit: TDfmrUnit;
begin
  Result := Default(TDfmrBody);
  VUnit := UnitOf(pForm.FileName);
  if (pDataset.OnCalcFields <> '') and (VUnit <> nil) then
    Result := VUnit.CalcBody(pContext, pDataset.OnCalcFields, pField.CompName);
end;

procedure TDfmRead.ReadCalc(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pBody: TDfmrBody;
  const pField: TDfmrField; pFacts: TFieldFacts; var pReport: TDfmrDatasetReport);
var
  VUnit: TDfmrUnit;
  VBody: TDfmrBody;
  VWhere: string;
begin
  VWhere := pReport.DfmName + ' ' + pField.CompName;
  VBody := pBody;
  VUnit := UnitOf(pForm.FileName);
  if VBody.Text = '' then
  begin
    Inc(pReport.BodyNone);
    if VBody.Blocked <> '' then
      FWarnings.Add(VWhere + ': no CALC_BODY: ' + VBody.Blocked)
    else if pDataset.OnCalcFields = '' then
      FWarnings.Add(VWhere + ': no CALC_BODY: the dataset has no OnCalcFields')
    else if VUnit <> nil then
      FWarnings.Add(VWhere + ': no CALC_BODY: ' + pDataset.OnCalcFields + ' does not assign it');
    Exit;
  end;
  if VBody.Blocked = '' then
    Inc(pReport.BodyOk)
  else
    Inc(pReport.BodyBlocked);
  pFacts.Add(COL_BODY, VBody.Text, VBody.Blocked, VWhere);
  WarnForm(VWhere, VBody);
end;

{ The code of assigned events (pOwner = component) as facts of the field's event columns. }
{ Join fields the code names that are not of pTable: `OQ (ORDERS)`, `Dbl (no table)`; '' = none. }
function OtherTableFields(const pContext: TDfmrCodeContext; const pUsed: TArray<string>; pOrigins: TOrigins;
  const pTable: string): string;
var
  VUsed: string;
  VCode: TDfmrCodeField;
  VOrigin: TFieldOrigin;
begin
  Result := '';
  for VUsed in pUsed do
  begin
    if not pOrigins.TryGetValue(VUsed, VOrigin) then
      VOrigin := Default(TFieldOrigin);
    if SameText(VOrigin.Table, pTable) then
      Continue;
    for VCode in pContext.Fields do
      if SameText(VCode.CompName, VUsed) then
        Result := Result + (if Result = '' then '' else ', ') + VCode.DataName + ' ('
          + (if VOrigin.Table = '' then 'no table' else VOrigin.Table) + ')';
  end;
end;

procedure TDfmRead.ReadEvents(const pForm: TDfmrForm; const pContext: TDfmrCodeContext; const pEvents: TArray<TDfmrPair>;
  const pOwner: string; pFacts: TFieldFacts; pOrigins: TOrigins);
var
  VEvent: TDfmrPair;
  VColumn: TFrEventColumn;
  VUnit: TDfmrUnit;
  VBody: TDfmrBody;
  VWhere, VOther: string;
begin
  if Length(pEvents) = 0 then
    Exit;
  VUnit := UnitOf(pForm.FileName);
  if VUnit = nil then
    Exit;
  for VEvent in pEvents do
    for VColumn in FR_EVENT_COLUMNS do
      if VColumn.Event = VEvent.Name then
      begin
        VWhere := ExtractFileName(pForm.FileName) + ' ' + pOwner + '.' + VEvent.Name;
        VBody := VUnit.EventBody(pContext, VEvent.Value, VColumn.Params.Split([',']));
        VOther := if (pOrigins = nil) or (VBody.Text = '') then ''
          else OtherTableFields(pContext, VBody.FieldsUsed, pOrigins, pFacts.TableName);
        if VOther <> '' then
          VBody.Blocked := VBody.Blocked + (if VBody.Blocked = '' then '' else '; ')
            + 'the code reads fields of another table: ' + VOther;
        if VBody.Text = '' then
          FWarnings.Add(VWhere + ': not read: ' + (if VBody.Blocked = '' then 'the handler is empty' else VBody.Blocked))
        else
          pFacts.Add(VColumn.Column, VBody.Text, VBody.Blocked, VWhere);
        WarnForm(VWhere, VBody);
      end;
end;

{ 2.15: a FireDAC query or table, or a descendant that the index of the project knows }
function TDfmRead.IsFireDacSet(const pClass: string): Boolean;
begin
  Result := IsFireDacQuery(pClass) or MatchText(pClass, FOwnQueries);
end;

{ 2.14: the FIELD_PROPS of a data field and, for a FireDAC query or table, the class the form states when it is not the one
  FireDAC gives the column. A class only an older write-dfm gives is kept aside (PlanDoubtfulClass). A form that says nothing
  about the class (BDE and other datasets have classes of their own) leaves the stored one as it is. '' = nothing to store. }
function TDfmRead.PropsWithClass(const pDataset: TDfmrDataset; const pField: TDfmrField; pFacts: TFieldFacts;
  const pSource: string): string;
var
  VRow: TRepoRow;
  VUsual, VStored, VStates: string;
begin
  Result := pField.Props;
  if (pField.Kind <> frkData) or not FRows.TryGetValue(KeyOf(pFacts.TableName, pFacts.FieldName), VRow) then
    Exit;
  VStored := StoredFieldClass(VRow.Props);
  VStates := '';
  VUsual := FireDacFieldClass(VRow.FieldType, VRow.SubType, VRow.Scale, VRow.Charset);
  if IsFireDacSet(pDataset.DatasetClass) and IsSameFieldSort(pField.FieldClass, VUsual) and not SameText(pField.FieldClass, VStored) then
    if IsDoubtfulClass(pField.FieldClass, VRow.FieldType, VRow.SubType, VRow.Scale, VRow.Charset) then
    begin
      pFacts.DoubtfulClass := pField.FieldClass;
      pFacts.DoubtfulSource := pSource;
    end
    else if (VStored <> '') or not IsSameFieldClass(pField.FieldClass, VUsual) then
      VStates := pField.FieldClass;
  if VStates <> '' then
    Result := WithFieldClass(if Result = '' then VRow.Props else Result, VStates)
  else if (Result <> '') and (VStored <> '') then
    Result := WithFieldClass(Result, VStored);
end;

{ 2.14: a string field whose class FireDAC refuses under the connection the DFM (or --charset) states. The class of a text field
  is never stored, so there is nothing to change; without a known character set nothing is said. }
procedure TDfmRead.CheckTextClass(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pField: TDfmrField; pFacts: TFieldFacts);
var
  VRow: TRepoRow;
  VUsual, VWanted: string;
  VConn: TConnCharset;
begin
  if not (IsStringClass(pField.FieldClass) and IsFireDacSet(pDataset.DatasetClass))
    or not FRows.TryGetValue(KeyOf(pFacts.TableName, pFacts.FieldName), VRow) then
    Exit;
  VUsual := FireDacFieldClass(VRow.FieldType, VRow.SubType, VRow.Scale, VRow.Charset);
  if not IsStringClass(VUsual) then
    Exit;
  VConn := FConnCharsets.Find(pForm, pDataset.Name);
  VWanted := TextColumnClass(VUsual, VRow.Charset, VConn);
  if (VWanted <> '') and not SameText(VWanted, pField.FieldClass) then
    FTextClasses.Add(Format('%s %s (connection character set %s)=%s %s -> %s', [ExtractFileName(pForm.FileName), pDataset.Name, VConn.Name,
      pField.CompName, pField.FieldClass, VWanted]));
end;

{ One warning per dataset. }
procedure TDfmRead.WarnTextClasses;
var
  VI, VJ: Integer;
  VFields: TArray<string>;
begin
  VI := 0;
  while VI < FTextClasses.Count do
  begin
    VFields := nil;
    VJ := VI;
    while (VJ < FTextClasses.Count) and (FTextClasses.Names[VJ] = FTextClasses.Names[VI]) do
    begin
      VFields := VFields + [FTextClasses.ValueFromIndex[VJ]];
      Inc(VJ);
    end;
    FWarnings.Add(Format('%s: text field classes that FireDAC refuses when the dataset is opened (Type mismatch for field): %s. The class is '
      + 'not stored; repo write-dfm offers the right one', [FTextClasses.Names[VI], string.Join(', ', VFields)]));
    VI := VJ;
  end;
end;

procedure TDfmRead.ReadField(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pOwnerSource: TDatasetSource;
  const pField: TDfmrField; const pTable, pColumn: string);
var
  VFacts: TFieldFacts;
  VPair: TDfmrPair;
  VSource, VProps: string;
begin
  VSource := ExtractFileName(pForm.FileName) + ' ' + pField.CompName;
  VFacts := FactsOf(pTable, pColumn);
  VFacts.Add(COL_KIND, IntToStr(FrKindToCode(pField.Kind)), '', VSource);
  for VPair in pField.Stated do
    if VPair.Name <> COL_DISPLAY_LABEL then
      VFacts.Add(VPair.Name, VPair.Value, '', VSource)
    else if IsDefaultCaption(pColumn, NormaliseCaption(VPair.Value)) then
      Observe(pTable, pColumn, VPair.Name, NormaliseCaption(VPair.Value), '') // OQ3: says nothing to read-dfm; reconcile ranks it last
    else
      VFacts.Add(VPair.Name, NormaliseCaption(VPair.Value), '', VSource);
  for VPair in pField.Typed do
    VFacts.Add(VPair.Name, VPair.Value, '', VSource);
  if pField.Kind in NON_DATA_KINDS then
    ReadNonDataCells(pField, VFacts, VSource)
  else if FSlice2 then
  begin
    VProps := PropsWithClass(pDataset, pField, VFacts, VSource);
    if VProps <> '' then
      VFacts.Add(REPO_COL_FIELD_PROPS, VProps, '', VSource); // 1.67 TT-1 part B: Required, EditMask, ReadOnly, ...
  end;
  if pField.Kind = frkData then
  begin
    CheckTextClass(pForm, pDataset, pField, VFacts);
    ReadNewColumn(pField, pOwnerSource, VFacts, VSource);
  end;
  if pField.Kind = frkLookup then
    ReadLookup(pForm, pDataset, pOwnerSource, pField, VFacts, VSource);
  if (pField.Kind = frkAggregate) and (pField.Expression <> '') then
    VFacts.Add(COL_BODY, pField.Expression, '', VSource);
end;

{ The column the field would get when the schema has none (2.9 FEV29-D). A dataset that takes its rows from another one, or
  whose SQL is not read, proves no column of the table. }
procedure TDfmRead.ReadNewColumn(const pField: TDfmrField; const pSource: TDatasetSource; pFacts: TFieldFacts;
  const pWhere: string);
var
  VColumn: TFrNewColumn;
begin
  VColumn := ColumnOfDatasetField(pField);
  FitToRepository(FRepo, VColumn);
  VColumn.Source := pField.FieldClass + ' (' + pWhere + ')';
  if pSource.Linked or (pSource.Via <> '') then
    VColumn.Problem := 'the dataset of ' + pWhere + ' takes its rows from another dataset'
  else if pSource.HasSql and (pSource.Sql.Reason <> '') then
    VColumn.Problem := 'the SQL of the dataset of ' + pWhere + ' is not read: ' + pSource.Sql.Reason
  else if NewColumnNameProblem(pFacts.FieldName) <> '' then
    VColumn.Problem := NewColumnNameProblem(pFacts.FieldName);
  pFacts.AddNewColumn(VColumn);
end;

{ The schema-7 cells of a non-data field (CONTRACTS-161 2.1): LOOKUP_DATASET and LOOKUP_CACHE of a lookup as the DFM
  states them, FIELD_PROPS = every other stated line. An older repository counts the field instead (one warning). }
procedure TDfmRead.ReadNonDataCells(const pField: TDfmrField; pFacts: TFieldFacts; const pSource: string);
var
  VLookup: Boolean;
begin
  VLookup := (pField.Kind = frkLookup) and ((pField.LookupDataSet <> '') or (pField.LookupCache <> ''));
  if (not VLookup) and (pField.Props = '') then
    Exit;
  if not FSlice2 then
  begin
    Inc(FSlice2LeftOut);
    Exit;
  end;
  if VLookup and (pField.LookupDataSet <> '') then
    pFacts.Add(REPO_COL_LOOKUP_DATASET, pField.LookupDataSet, '', pSource);
  if VLookup and (pField.LookupCache <> '') then
    pFacts.Add(REPO_COL_LOOKUP_CACHE, if SameText(pField.LookupCache, VALUE_TRUE) then CODE_TRUE else CODE_FALSE, '', pSource);
  if pField.Props <> '' then
    pFacts.Add(REPO_COL_FIELD_PROPS, pField.Props, '', pSource);
end;

{ The table of a lookup field of a join: the one table of its key fields. }
function LookupOrigin(const pDataset: TDfmrDataset; const pSource: TDatasetSource; const pField: TDfmrField): TFieldOrigin;
var
  VKey, VTable, VColumn, VReason: string;
  VTables: TArray<string>;
begin
  Result := Default(TFieldOrigin);
  VTables := nil;
  if Trim(pField.KeyFields) = '' then
    Result.Why := 'the lookup has no KeyFields';
  for VKey in pField.KeyFields.Split([MULTI_FIELD], TStringSplitOptions.ExcludeEmpty) do
    if not FieldSource(pSource, NamedField(pDataset, VKey), VTable, VColumn, VReason) then
    begin
      Result.Why := Format('the key field %s has no table: %s', [Trim(VKey), VReason]);
      Exit;
    end
    else if not MatchText(VTable, VTables) then
      VTables := VTables + [VTable];
  if Length(VTables) > 1 then
    Result.Why := Format('the key fields come from %d tables: %s', [Length(VTables), string.Join(' ', InFromOrder(pSource, VTables))])
  else if Length(VTables) = 1 then
  begin
    Result.Table := VTables[0];
    Result.Column := UpperCase(Trim(pField.FieldName));
  end;
end;

{ Origins of every field of a join (design 2026-11-26-join-field-origin 2.1-2.3): data fields from the SELECT, lookups from
  their key fields, calc fields from the table fields their code reads, also through other calc fields. pBodies receives
  the calc bodies, keyed like pOrigins. }
procedure TDfmRead.JoinOrigins(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource;
  const pContext: TDfmrCodeContext; pOrigins: TOrigins; pBodies: TDictionary<string, TDfmrBody>);
var
  VField: TDfmrField;
  VOrigin, VUsedOrigin: TFieldOrigin;
  VBody: TDfmrBody;
  VKey, VUsed, VMissing, VName: string;
  VTables, VCalcs: TArray<string>;
  VI: Integer;
  VNames: TDictionary<string, string>;
  VResults: TOrigins;
  VQueue, VSeveral: TList<string>;
begin
  VNames := TDictionary<string, string>.Create;
  try
    for VField in pDataset.Fields do
    begin
      VKey := LowerCase(VField.CompName);
      VNames.AddOrSetValue(VKey, VField.FieldName);
      VOrigin := Default(TFieldOrigin);
      case VField.Kind of
        frkData:
          if not FieldSource(pSource, VField, VOrigin.Table, VOrigin.Column, VOrigin.Why) then
            VOrigin.Table := '';
        frkLookup:
          VOrigin := LookupOrigin(pDataset, pSource, VField);
        frkCalc, frkInternalCalc:
          begin
            pBodies.AddOrSetValue(VKey, CalcBodyOf(CodeForm(pForm, pDataset.Name, VField.CompName), pDataset, pContext, VField));
            Continue;
          end;
      else
        VOrigin.Why := 'a field of this kind in a join is not placed';
      end;
      pOrigins.AddOrSetValue(VKey, VOrigin);
    end;
    { A calc field gets the tables of the table fields its code reads, directly or through other calc fields of the
      dataset (breadth first; a calc field already visited adds nothing, so a cycle is no error). }
    VResults := TOrigins.Create;
    VQueue := TList<string>.Create;
    VSeveral := TList<string>.Create;
    try
      for VKey in pBodies.Keys do
      begin
        VOrigin := Default(TFieldOrigin);
        VTables := nil;
        VMissing := '';
        VCalcs := nil;
        VQueue.Clear;
        VQueue.Add(VKey);
        VI := 0;
        while VI < VQueue.Count do
        begin
          VBody := pBodies[VQueue[VI]];
          if (VI > 0) and (VBody.Text = '') and (VMissing = '') then
            VMissing := VNames[VQueue[VI]];
          for VUsed in VBody.FieldsUsed do
            if VQueue.Contains(VUsed) then
              Continue
            else if pBodies.ContainsKey(VUsed) then
            begin
              VQueue.Add(VUsed);
              if VI = 0 then
                VCalcs := VCalcs + [VNames[VUsed]];
            end
            else if pOrigins.TryGetValue(VUsed, VUsedOrigin) and (VUsedOrigin.Table <> '') then
            begin
              if not MatchText(VUsedOrigin.Table, VTables) then
                VTables := VTables + [VUsedOrigin.Table];
            end
            else if (VMissing = '') and VNames.TryGetValue(VUsed, VName) then
              VMissing := VName;
          Inc(VI);
        end;
        VBody := pBodies[VKey];
        if (VBody.Text <> '') and (VMissing = '') and (Length(VTables) = 1) then
        begin
          VOrigin.Table := VTables[0];
          VOrigin.Column := UpperCase(Trim(VNames[VKey]));
        end
        else if VBody.Text = '' then
          VOrigin.Why := 'no calc code: ' + (if VBody.Blocked <> '' then VBody.Blocked
            else if pDataset.OnCalcFields = '' then 'the dataset has no OnCalcFields'
            else pDataset.OnCalcFields + ' does not assign it')
        else if VMissing <> '' then
          VOrigin.Why := Format('the calc code reads %s, which has no table', [VMissing])
        else if Length(VTables) > 1 then
        begin
          VOrigin.Why := Format('the calc code reads %d tables: %s', [Length(VTables), string.Join(' ', InFromOrder(pSource, VTables))]);
          VSeveral.Add(VKey);
        end
        else if Length(VCalcs) > 0 then
          VOrigin.Why := 'the calc code reads no table field, only calc fields: ' + string.Join(', ', VCalcs)
        else
          VOrigin.Why := 'the calc code reads no field of the dataset';
        VResults.Add(VKey, VOrigin);
      end;
      for VKey in VResults.Keys do
        pOrigins.AddOrSetValue(VKey, VResults[VKey]);
      PlaceAllSeveral(pForm, pDataset, pSource, pContext, pOrigins, pBodies, VSeveral);
    finally
      VSeveral.Free;
      VQueue.Free;
      VResults.Free;
    end;
  finally
    VNames.Free;
  end;
end;

function HasCalcField(const pDataset: TDfmrDataset): Boolean;
var
  VField: TDfmrField;
begin
  Result := False;
  for VField in pDataset.Fields do
    Result := Result or (VField.Kind in [frkCalc, frkInternalCalc]);
end;

{ pOwn is the dataset as the DFM of pForm states it. An `inherited` one is read as the form has it at run time: completed
  from the ancestor DFM (1.56 GCR-2); when no ancestor is found it is read as stated, and is unresolved. }
procedure TDfmRead.ReadDataset(const pForm: TDfmrForm; const pOwn: TDfmrDataset);
var
  VReport: TDfmrDatasetReport;
  VSource, VHome: TDatasetSource;
  VContext: TDfmrCodeContext;
  VFull: TDfmrDataset;
  VCalcForm, VFieldForm: TDfmrForm;
  VInherited: Boolean;
  VField: TDfmrField;
  VRef: TDfmrFieldRef;
  VSqlTable: TDfmrSqlTable;
  VTable, VColumn, VReason: string;
  VFound: Boolean;
  VOrigin: TFieldOrigin;
  VOrigins: TOrigins;
  VBodies: TDictionary<string, TDfmrBody>;
  VBody: TDfmrBody;
  VOwnReason: string;
  VIsCalcBlocked: Boolean;
begin
  VFull := pOwn;
  VInherited := SameText(pOwn.ObjKind, KIND_INHERITED) and FAncestry.FindDataset(pForm, pOwn.Name, VFull)
    and (FAncestry.AncestorFile(pForm.FileName) <> '');
  VCalcForm := if VInherited then CodeForm(pForm, VFull.Name, '') else pForm;
  VSource := LinkedSource(pForm, VFull, [LowerCase(pForm.FileName + '|' + VFull.Name)], [VFull.Name]);
  VOwnReason := VSource.Reason;
  if VSource.Homeless and (SameText(VFull.ObjKind, OBJECT_KIND) or VInherited) then
  begin
    if FHomes then
    begin
      VSource.TableName := DatasetHomeName(pForm.FormName, VFull.Name); // 1.67 TT-1: the fields get a dataset home
      VSource.Reason := '';
      AddHome(pForm, VFull, VSource);
    end
    else
      Inc(FHomesLeftOut);
  end;
  VContext := CodeContext(pForm, VFull, VSource);
  VReport := Default(TDfmrDatasetReport);
  VReport.DfmName := ExtractFileName(pForm.FileName);
  VReport.DfmFile := pForm.FileName;
  VReport.Dataset := VFull.Name;
  VReport.DatasetClass := VFull.DatasetClass;
  VReport.TableName := VSource.TableName;
  VReport.Via := VSource.Via;
  VReport.LinkKind := VSource.LinkKind;
  VReport.LinkFailed := VSource.Linked and (VSource.Via = '');
  if IsDatasetHome(VSource.TableName) then
  begin
    VReport.Home := VSource.TableName;
    VReport.LinkedFrom := VSource.LinkedFrom;
  end;
  if VSource.IsJoin then
    for VSqlTable in VSource.Sql.Tables do
      if not MatchText(VSqlTable.Name, VReport.JoinTables) then
        VReport.JoinTables := VReport.JoinTables + [VSqlTable.Name];
  if (VSource.TableName = '') and (not VSource.IsJoin) then
    VReport.Unresolved := VSource.Reason + (if VFull.ObjKind = 'object' then '' else ' (' + VFull.ObjKind
      + ': its own properties are in the ancestor''s DFM)');
  VOrigins := nil;
  VBodies := nil;
  VIsCalcBlocked := False;
  if VSource.IsJoin then
  begin
    VOrigins := TOrigins.Create;
    VBodies := TDictionary<string, TDfmrBody>.Create;
  end;
  try
    if VSource.IsJoin then
      JoinOrigins(pForm, VFull, VSource, VContext, VOrigins, VBodies);
    for VField in VFull.Fields do
    begin
      Inc(VReport.Counts[VField.Kind]);
      VRef := Default(TDfmrFieldRef);
      VRef.FieldName := VField.FieldName;
      VRef.CompName := VField.CompName;
      VRef.FieldClass := VField.FieldClass;
      VRef.Kind := VField.Kind;
      if VSource.IsJoin then
      begin
        VOrigins.TryGetValue(LowerCase(VField.CompName), VOrigin);
        VTable := VOrigin.Table;
        VColumn := VOrigin.Column;
        VReason := VOrigin.Why;
        VFound := VTable <> '';
        if not VFound then
          VReport.NoTable := VReport.NoTable + [MakePair(VField.FieldName, VReason)];
      end
      else
      begin
        VFound := FieldSource(VSource, VField, VTable, VColumn, VReason);
        if (not VFound) and VReason.StartsWith('conflict') then
          FWarnings.Add(Format('%s %s %s: %s', [VReport.DfmName, VFull.Name, VField.FieldName, VReason]))
        else if (not VFound) and VReason.StartsWith('written in code') then
          FWarnings.Add(Format('%s %s %s: no table: %s', [VReport.DfmName, VFull.Name, VField.FieldName, VReason]));
      end;
      if VFound then
      begin
        VRef.TableName := VTable;
        VRef.Column := VColumn;
      end;
      VReport.Fields := VReport.Fields + [VRef];
      if VRef.TableName = '' then
      begin
        VReport.Unattributed := VReport.Unattributed + [VField.FieldName];
        Continue;
      end;
      VHome := VSource;
      VHome.TableName := VTable;
      FFactSource.Kind := dfkDataset;
      FFactSource.Dfm := pForm.FileName;
      FFactSource.Form := pForm.FormName;
      FFactSource.Owner := VFull.Name;
      FFactSource.Component := VField.CompName;
      FFactSource.Line := VField.Line;
      ReadField(pForm, VFull, VHome, VField, VTable, VColumn);
      if VField.Kind in [frkCalc, frkInternalCalc] then
      begin
        if (VBodies = nil) or (not VBodies.TryGetValue(LowerCase(VField.CompName), VBody)) then
          VBody := CalcBodyOf(VCalcForm, VFull, CodeContext(VCalcForm, VFull, VSource), VField);
        ReadCalc(VCalcForm, VFull, VBody, VField, FactsOf(VTable, VColumn), VReport);
        VIsCalcBlocked := VIsCalcBlocked or (VBody.Blocked <> '');
      end;
      VFieldForm := if VInherited then CodeForm(pForm, VFull.Name, VField.CompName) else pForm;
      ReadEvents(VFieldForm, if VInherited then CodeContext(VFieldForm, VFull, VSource) else VContext, VField.Events,
        VField.CompName, FactsOf(VTable, VColumn), VOrigins);
    end;
  finally
    VBodies.Free;
    VOrigins.Free;
  end;
  if Length(VFull.InheritedFields) > 0 then
    FWarnings.Add(Format('%s %s: %d inherited fields not read (FieldName is in the ancestor''s DFM): %s', [VReport.DfmName,
      VFull.Name, Length(VFull.InheritedFields), string.Join(', ', VFull.InheritedFields)]));
  ReadInheritedLabels(pForm, pOwn, VReport.Fields);
  ReadDatasetEvents(pForm, pOwn, VFull, VSource, VOwnReason, VIsCalcBlocked or not HasCalcField(VFull));
  FPlan.Datasets := FPlan.Datasets + [VReport];
end;

{ 2.9: the events of the dataset itself. They belong to its table; a dataset without one table keeps them under its home
  name, and the code then names the fields of the dataset, not the columns of a table. pWithCalc = OnCalcFields too: a
  calculated field whose part could not be cut out of it would else be lost. }
procedure TDfmRead.ReadDatasetEvents(const pForm: TDfmrForm; const pOwn, pFull: TDfmrDataset; const pSource: TDatasetSource;
  const pReason: string; pWithCalc: Boolean);
var
  VEvent: TDfmrPair;
  VEvents: TArray<TDfmrPair>;
  VContext: TDfmrCodeContext;
  VRow: TFrDatasetEvent;
  VI: Integer;
begin
  VEvents := nil;
  for VEvent in pOwn.Events do
    if pWithCalc or (VEvent.Name <> EVENT_CALC) then
      VEvents := VEvents + [VEvent];
  if VEvents = nil then
    Exit;
  if RepoSchemaVersion(FRepo) < REPO_SCHEMA_VERSION_DATASET_EVENTS then
  begin
    Inc(FDatasetEventsLeftOut);
    Exit;
  end;
  VContext := CodeContext(pForm, pFull, pSource);
  VContext.KeepsNames := True;
  VRow := Default(TFrDatasetEvent);
  VRow.Owner := pSource.TableName;
  VRow.Dataset := pFull.Name;
  VRow.Source := ExtractFileName(pForm.FileName) + ' ' + pFull.Name;
  if (VRow.Owner = '') or IsDatasetHome(VRow.Owner) then
  begin
    VRow.Owner := DatasetHomeName(pForm.FormName, pFull.Name);
    VRow.Note := if pReason = '' then 'the dataset has no table' else pReason;
    for VI := 0 to High(VContext.Fields) do
      VContext.Fields[VI].MacroName := if IsValidIdent(VContext.Fields[VI].DataName.Trim) then VContext.Fields[VI].DataName.Trim.ToUpper else '';
  end;
  for VEvent in VEvents do
    ReadDatasetEvent(pForm, VEvent, VContext, VRow);
end;

{ The fields a body touches, by the names its macros have. }
function TouchedFields(const pContext: TDfmrCodeContext; const pBody: TDfmrBody): string;
var
  VComp: string;
  VField: TDfmrCodeField;
  VNames: TArray<string>;
begin
  VNames := nil;
  for VComp in pBody.FieldsUsed do
    for VField in pContext.Fields do
      if SameText(VField.CompName, VComp) then
        VNames := VNames + [if VField.MacroName = '' then VField.DataName.ToUpper else VField.MacroName];
  Result := string.Join(', ', VNames + pBody.NamesUsed);
end;

{ pRow = the owner and the source of the event; adds the row to FDatasetEvents, or says why there is none. }
procedure TDfmRead.ReadDatasetEvent(const pForm: TDfmrForm; const pEvent: TDfmrPair; const pContext: TDfmrCodeContext;
  const pRow: TFrDatasetEvent);
var
  VUnit: TDfmrUnit;
  VBody: TDfmrBody;
  VRow, VOther: TFrDatasetEvent;
  VWhere, VParams: string;
begin
  VWhere := pRow.Source + '.' + pEvent.Name;
  VParams := DatasetEventParams(pEvent.Name);
  VUnit := UnitOf(pForm.FileName);
  if (VUnit = nil) or (VParams = '') then
  begin
    FWarnings.Add(VWhere + ': not stored: ' + (if VUnit = nil then 'the form has no unit' else
      'its parameters depend on the dataset class'));
    Exit;
  end;
  VBody := VUnit.EventBody(pContext, pEvent.Value, EventParamNames(VParams));
  if VBody.Text = '' then
  begin
    if pEvent.Name <> EVENT_CALC then // the calculated fields say it already
      FWarnings.Add(VWhere + ': not stored: ' + (if VBody.Blocked = '' then 'the handler is empty' else VBody.Blocked));
    Exit;
  end;
  WarnForm(VWhere, VBody);
  VRow := pRow;
  VRow.Event := pEvent.Name;
  VRow.Code := VBody.Text;
  VRow.Fields := TouchedFields(pContext, VBody);
  VRow.Blocked := VBody.Blocked;
  if Length(VRow.Owner) > OWNER_NAME_LEN then
    VRow.Blocked := Format('longer than OWNER_NAME(%d)', [OWNER_NAME_LEN]);
  for VOther in FDatasetEvents do
    if SameText(VOther.Owner, VRow.Owner) and SameText(VOther.Event, VRow.Event) and (VOther.Code <> VRow.Code) then
      FWarnings.Add(Format('%s: other code for %s.%s than %s', [VWhere, VRow.Owner, VRow.Event, VOther.Source]));
  FDatasetEvents := FDatasetEvents + [VRow];
end;

{ 2.9: the DL_DATASET_EVENTS changes of the read; like every read it never deletes a row. }
procedure TDfmRead.PlanDatasetEventChanges;
var
  VEvent: TFrDatasetEventChange;
  VChange: Integer;
begin
  if FDatasetEventsLeftOut > 0 then
    FWarnings.Add(Format('the repository is schema %d: the events of %d datasets (BeforePost, ...) are not read (run repo ' +
      'migrate --apply)', [RepoSchemaVersion(FRepo), FDatasetEventsLeftOut]));
  if FDatasetEvents = nil then
    Exit;
  for VEvent in PlanDatasetEvents(FRepo, FDatasetEvents) do
  begin
    VChange := AddRowChange(VEvent.Op, REPO_TABLE_DATASET_EVENTS, VEvent.Key, if VEvent.Op = fcoUpdate then REPO_COL_EVENT_CODE
      else '', VEvent.OldValue, VEvent.NewValue, nil, (VEvent.Row.Blocked = '') and not VEvent.IsAlternative);
    FItems.List[VChange].DatasetEvent := VEvent;
    FChanges.List[VChange].Blocked := VEvent.Row.Blocked;
  end;
end;

{ ---- grid views ---- }

procedure TDfmRead.WarnEvents(const pWhere, pWhy: string; const pEvents: TArray<TDfmrPair>);
var
  VEvent: TDfmrPair;
begin
  for VEvent in pEvents do
    FWarnings.Add(Format('%s.%s = %s: not stored (%s)', [pWhere, VEvent.Name, VEvent.Value, pWhy]));
end;

{ 1.67 TT-2: the source of the dataset a view shows, as ReadDataset resolves it: its own table or SQL; else the table its
  one CopyDataSet / AttachedTo link reaches; else (schema 9) its dataset home -- so the columns of a grid on a dataset
  with no table are keyed by the home its fields are stored under. Unresolved: the plain source (no table). }
function TDfmRead.ViewDatasetSource(const pOwner: TDfmrForm; const pDataset: TDfmrDataset): TDatasetSource;
var
  VFull: TDfmrDataset;
  VInherited: Boolean;
  VLinked: TDatasetSource;
begin
  Result := SourceOf(pDataset, FColumns);
  if (Result.TableName <> '') or Result.HasSql then
    Exit;
  VFull := pDataset;
  VInherited := SameText(pDataset.ObjKind, KIND_INHERITED) and FAncestry.FindDataset(pOwner, pDataset.Name, VFull)
    and (FAncestry.AncestorFile(pOwner.FileName) <> '');
  VLinked := LinkedSource(pOwner, VFull, [LowerCase(pOwner.FileName + '|' + VFull.Name)], [VFull.Name]);
  if VLinked.Homeless and FHomes and (SameText(VFull.ObjKind, OBJECT_KIND) or VInherited) then
  begin
    VLinked.TableName := DatasetHomeName(pOwner.FormName, VFull.Name);
    VLinked.Reason := '';
  end;
  if VLinked.TableName <> '' then
    Result := VLinked;
end;

{ ---- captions the forms show (2.14, CAPTIONS314) ---- }

{ The DataSet of a data source of the form, or of the ancestor form that declares it (2.14). }
function TDfmRead.DataSourceDataset(const pForm: TDfmrForm; const pName: string; out pDataset: string): Boolean;
var
  VFile: string;
  VPair: TDfmrPair;
begin
  pDataset := '';
  for VFile in FormChain(pForm) do
    for VPair in Form(VFile).DataSources do
      if SameText(VPair.Name, pName) and (VPair.Value <> '') then
      begin
        pDataset := VPair.Value;
        Exit(True);
      end;
  Result := False;
end;

{ The datasets behind a caption: the one of its data source, else each one the units of the form give to the data source. }
function TDfmRead.CaptionDatasets(const pForm: TDfmrForm; const pCaption: TCaptionSource): TArray<TViewSource>;
var
  VKey, VLocal, VFile, VName, VDataset: string;
  VNames: TArray<string>;
  VOwner, VTargetForm: TDfmrForm;
  VView: TViewSource;
begin
  VKey := LowerCase(string.Join('|', [pForm.FileName, pCaption.DataSource, pCaption.DataSet, pCaption.TableName]));
  if FCaptionTables.TryGetValue(VKey, Result) then
    Exit;
  Result := nil;
  VNames := nil;
  VOwner := pForm;
  if pCaption.TableName <> '' then
  begin
    VView := Default(TViewSource);
    VView.Found := True;
    VView.Source.TableName := pCaption.TableName;
    Result := [VView];
  end
  else if pCaption.DataSet <> '' then
    VNames := [pCaption.DataSet]
  else if OwnerForm(pForm, pCaption.DataSource, VOwner, VLocal) then
    if DataSourceDataset(VOwner, VLocal, VDataset) then
      VNames := [VDataset]
    else
      for VFile in FormChain(VOwner) do
        VNames := VNames + DatasetsGivenTo(UnitText(VFile), VLocal);
  for VName in VNames do
  begin
    VView := Default(TViewSource);
    VView.Found := LookupTarget(VOwner, VName, VView.Dataset) and OwnerForm(VOwner, VName, VTargetForm, VLocal);
    if not VView.Found then
      Continue;
    VView.Form := VTargetForm;
    VView.Local := SameText(VTargetForm.FileName, pForm.FileName);
    VView.Source := ViewDatasetSource(VTargetForm, VView.Dataset);
    Result := Result + [VView];
  end;
  FCaptionTables.Add(VKey, Result);
end;

{ The table and column read-dfm gave the persistent field of a dataset of this read: also a calc field of a join. }
function TDfmRead.ReportedField(const pView: TViewSource; const pName: string; out pTable, pField: string): Boolean;
var
  VReport: TDfmrDatasetReport;
  VRef: TDfmrFieldRef;
begin
  Result := False;
  for VReport in FPlan.Datasets do
    if SameText(VReport.Dataset, pView.Dataset.Name) and SameText(VReport.DfmFile, pView.Form.FileName) then
      for VRef in VReport.Fields do
        if SameText(VRef.FieldName, Trim(pName)) then
        begin
          pTable := VRef.TableName;
          pField := VRef.Column;
          Exit(pTable <> '');
        end;
end;

{ The table and column behind a persistent field component (`tblXQTY`, `dmX.tblXQTY`) the unit names. }
function TDfmRead.ComponentField(const pForm: TDfmrForm; const pName: string; out pTable, pField: string): Boolean;
var
  VOwner: TDfmrForm;
  VLocal: string;
  VReport: TDfmrDatasetReport;
  VRef: TDfmrFieldRef;
begin
  Result := False;
  if not OwnerForm(pForm, pName, VOwner, VLocal) then
    Exit;
  for VReport in FPlan.Datasets do
    if SameText(VReport.DfmFile, VOwner.FileName) then
      for VRef in VReport.Fields do
        if SameText(VRef.CompName, VLocal) then
        begin
          pTable := VRef.TableName;
          pField := VRef.Column;
          Exit(pTable <> '');
        end;
end;

{ The one table and column a caption is about. A data source that gets several datasets counts when all that are found
  lead to the same column. pDataset = only a dataset of that name on this form ('' = any). }
function TDfmRead.CaptionField(const pForm: TDfmrForm; const pCaption: TCaptionSource; const pDataset: string;
  out pTable, pField: string): Boolean;
var
  VView: TViewSource;
  VTable, VField, VReason: string;
begin
  pTable := '';
  pField := '';
  if pCaption.FieldComponent <> '' then
    Exit((pDataset = '') and ComponentField(pForm, pCaption.FieldComponent, pTable, pField));
  for VView in CaptionDatasets(pForm, pCaption) do
  begin
    if (pDataset <> '') and not (VView.Local and SameText(VView.Dataset.Name, pDataset)) then
      Exit(False);
    if not ReportedField(VView, pCaption.FieldName, VTable, VField)
      and not FieldSource(VView.Source, NamedField(VView.Dataset, pCaption.FieldName), VTable, VField, VReason) then
      Exit(False);
    if (pTable <> '') and not (SameText(pTable, VTable) and SameText(pField, VField)) then
      Exit(False);
    pTable := VTable;
    pField := VField;
  end;
  Result := (pTable <> '') and (pField <> '');
end;

procedure TDfmRead.AddShown(const pTable, pField, pCaption, pSource, pShownAs: string);
var
  VField: TShownField;
  VOne: TShownCaption;
begin
  if IsDefaultCaption(pField, pCaption) then
    Exit;
  if not FShown.TryGetValue(KeyOf(pTable, pField), VField) then
  begin
    VField := TShownField.Create;
    FShown.Add(KeyOf(pTable, pField), VField);
    VField.TableName := pTable;
    VField.FieldName := pField;
    FShownOrder.Add(VField);
  end;
  VOne.Caption := pCaption;
  VOne.Source := pSource;
  VOne.IsLabel := pShownAs = SHOWN_BY_LABELS;
  VOne.ShownAs := pShownAs;
  VField.Captions := VField.Captions + [VOne];
end;

{ The captions one form shows. Runs after every file was read: a module may follow the form that uses it. }
procedure TDfmRead.ReadShown(const pForm: TDfmrForm; const pDataset: string);
var
  VOne: TCaptionSource;
  VTable, VField: string;
begin
  for VOne in pForm.Captions + ReadCodeCaptions(UnitText(pForm.FileName)) do
    if CaptionField(pForm, VOne, pDataset, VTable, VField) then
    begin
      AddShown(VTable, VField, VOne.Caption, ExtractFileName(pForm.FileName) + ' ' + VOne.Component,
        if VOne.Kind = cskLabel then SHOWN_BY_LABELS else if VOne.Kind = cskGrid then SHOWN_BY_GRIDS else SHOWN_BY_FORMS);
      if VOne.InView then
        Continue; // ReadColumn told the observer
      FFactSource.Kind := if VOne.Kind = cskGrid then dfkGrid else dfkControl;
      FFactSource.Dfm := if VOne.Kind = cskCode then ChangeFileExt(pForm.FileName, '.pas') else pForm.FileName;
      FFactSource.Form := pForm.FormName;
      FFactSource.Owner := VOne.Owner;
      FFactSource.Component := VOne.Component;
      FFactSource.Line := VOne.Line;
      Observe(VTable, VField, DFMR_FACT_GRID_CAPTION, VOne.Caption, '');
    end;
end;

{ The DisplayLabel a form states for a field its ancestor declares: the caption this form shows (2.14). }
procedure TDfmRead.ReadInheritedLabels(const pForm: TDfmrForm; const pDataset: TDfmrDataset;
  const pFields: TArray<TDfmrFieldRef>);
var
  VLabel: TDfmrPair;
  VRef: TDfmrFieldRef;
begin
  for VLabel in pDataset.InheritedLabels do
    for VRef in pFields do
      if SameText(VRef.CompName, VLabel.Name) and (VRef.TableName <> '') then
      begin
        AddShown(VRef.TableName, VRef.Column, NormaliseCaption(VLabel.Value), ExtractFileName(pForm.FileName) + ' ' + VLabel.Name,
          SHOWN_BY_DATASETS);
        FFactSource.Kind := dfkDataset;
        FFactSource.Component := VRef.CompName;
        Observe(VRef.TableName, VRef.Column, COL_DISPLAY_LABEL, NormaliseCaption(VLabel.Value), '');
      end;
end;

{ `table|field|caption` in lower case. }
function CaptionKey(pField: TShownField; const pCaption: string): string;
begin
  Result := LowerCase(string.Join('|', [pField.TableName, pField.FieldName, pCaption]));
end;

{ True for a label that starts with a small letter, or is one short word with a full stop. }
function IsPartOfSentence(const pLabel: string): Boolean;
begin
  Result := TRegEx.IsMatch(pLabel, '^(?:[a-z].*|\w{1,4}\.)$');
end;

{ The captions that share no word with their field and that the forms show for two other fields of the table too, or for
  one whose name it fits: labels copied with their edit and filled at run time ("Company" beside 16 edits). Also a label that is
  a part of a sentence or a unit ("[30] over [5]", "every [2] Hrs."). }
function TDfmRead.BorrowedCaptions: TArray<string>;
const
  MANY_FIELDS = 3;
var
  VUses, VFits: TDictionary<string, Integer>; // `table|caption` -> fields that show it, and those of them it fits
  VField: TShownField;
  VOne: TShownCaption;
  VText: string;
  VCount: Integer;
  VSeen, VResult: TStringList;
begin
  VUses := TDictionary<string, Integer>.Create;
  VFits := TDictionary<string, Integer>.Create;
  VSeen := TStringList.Create(dupIgnore, True, False);
  VResult := TStringList.Create(dupIgnore, True, False);
  try
    for VField in FShownOrder do
      for VOne in VField.Captions do
      begin
        if VSeen.IndexOf(CaptionKey(VField, VOne.Caption)) >= 0 then
          Continue;
        VSeen.Add(CaptionKey(VField, VOne.Caption));
        VText := LowerCase(VField.TableName + '|' + VOne.Caption);
        if not VUses.TryGetValue(VText, VCount) then
          VCount := 0;
        VUses.AddOrSetValue(VText, VCount + 1);
        if CaptionAffinity(VField.FieldName, VOne.Caption) > 0 then
          VFits.AddOrSetValue(VText, 1);
      end;
    for VField in FShownOrder do
      for VOne in VField.Captions do
      begin
        VText := LowerCase(VField.TableName + '|' + VOne.Caption);
        if (CaptionAffinity(VField.FieldName, VOne.Caption) = 0) and (VFits.ContainsKey(VText) or (VUses[VText] >= MANY_FIELDS)
          or (VOne.IsLabel and IsPartOfSentence(VOne.Caption))) then
          VResult.Add(CaptionKey(VField, VOne.Caption));
      end;
    Result := VResult.ToStringArray;
  finally
    VResult.Free;
    VSeen.Free;
    VFits.Free;
    VUses.Free;
  end;
end;

{ Hands the shown captions to the fields the plan or the repository knows. One that is too long for the column is a
  warning, no change: it could never be stored and would be planned again by every read. }
procedure TDfmRead.MergeShown;
var
  VTable: TRepoTable;
  VColumn: TRepoColumn;
  VField: TShownField;
  VOne: TShownCaption;
  VKey: string;
  VBorrowed: TArray<string>;
begin
  VBorrowed := BorrowedCaptions;
  for VField in FShownOrder do
  begin
    VKey := KeyOf(VField.TableName, VField.FieldName);
    if FFacts.ContainsKey(VKey) or FRows.ContainsKey(VKey) then
      for VOne in VField.Captions do
        if FindRepoTable(FIELDS_TABLE, VTable) and VTable.FindColumn(COL_DISPLAY_LABEL, VColumn)
          and (Length(VOne.Caption) > VColumn.MaxLen) then
          FWarnings.Add(Format('%s.%s %s: not stored: "%s" is longer than %d characters (%s)', [VField.TableName,
            VField.FieldName, COL_DISPLAY_LABEL, VOne.Caption, VColumn.MaxLen, VOne.Source]))
        else
          FactsOf(VField.TableName, VField.FieldName).AddShown(VOne.Caption, VOne.Source, VOne.ShownAs,
            MatchStr(CaptionKey(VField, VOne.Caption), VBorrowed));
  end;
end;

{ The dataset behind the data source of a view. Event code names the fields of a dataset on another form by that form, so
  the context has no fields then. }
function TDfmRead.ViewSource(const pForm: TDfmrForm; const pView: TDfmrGridView): TViewSource;
var
  VName, VDataset: string;
  VOwner: TDfmrForm;
begin
  Result := Default(TViewSource);
  Result.Context.FormClass := pForm.FormClass;
  Result.Context.Components := pForm.Components;
  if (pView.DataSource = '') or not OwnerForm(pForm, pView.DataSource, VOwner, VName) then
    Exit;
  if DataSourceDataset(VOwner, VName, VDataset) then
  begin
    Result.Found := LookupTarget(VOwner, VDataset, Result.Dataset);
    Result.Local := SameText(VOwner.FileName, pForm.FileName) and not VDataset.Contains('.');
  end;
  if not Result.Found then
    Exit;
  Result.Form := VOwner;
  Result.Source := ViewDatasetSource(VOwner, Result.Dataset);
  if Result.Local then
    Result.Context := CodeContext(pForm, Result.Dataset, Result.Source);
end;

procedure TDfmRead.ReadColumnEvents(const pForm: TDfmrForm; const pView: TDfmrGridView; const pSource: TViewSource;
  const pColumn: TDfmrGridColumn; const pTable, pField: string);
var
  VWhere: string;
begin
  VWhere := ExtractFileName(pForm.FileName) + ' ' + pColumn.Name;
  if pView.Kind <> dvkTable then
    Exit // 1.71 TTCOLEVENTS: a banded column keeps every event in DL_LAYOUT_EVENTS (ReadLayoutEvents)
  else if pField = '' then
    WarnEvents(VWhere, 'the column has no field', pColumn.Events)
  else if pTable = '' then
    WarnEvents(VWhere, 'the column has no table', pColumn.Events)
  else if Length(pColumn.Events) > 0 then // 1.69 TT-GRID-EVENTS: a dataset home (@Form.Dataset) is a table here
    ReadEvents(pForm, pSource.Context, pColumn.Events, pColumn.Name, FactsOf(pTable, pField));
end;

procedure TDfmRead.ReadColumn(const pForm: TDfmrForm; const pView: TDfmrGridView; const pSource: TViewSource; pIndex: Integer);
var
  VColumn: TDfmrGridColumn;
  VRow: TGridRow;
  VTable, VField, VReason: string;
begin
  VColumn := pView.Columns[pIndex];
  VTable := '';
  VField := UpperCase(VColumn.FieldName);
  if pSource.Found and (VField <> '')
    and not FieldSource(pSource.Source, NamedField(pSource.Dataset, VColumn.FieldName), VTable, VField, VReason) then
  begin
    VTable := '';
    VField := UpperCase(VColumn.FieldName);
  end;
  VRow.FormName := pForm.FormName;
  VRow.ViewName := pView.Name;
  VRow.ColumnName := VColumn.Name;
  VRow.Values := [MakePair(COL_TABLE, VTable), MakePair(COL_FIELD, VField), MakePair(COL_INDEX, IntToStr(pIndex))];
  if FEditors then
    VRow.Values := VRow.Values + [MakePair(REPO_COL_PROPERTIES_CLASS_NAME, VColumn.PropertiesClassName),
      MakePair(REPO_COL_PROPERTIES, VColumn.Properties)]
  else if (VColumn.PropertiesClassName <> '') or (VColumn.Properties <> '') then
    Inc(FEditorsLeftOut);
  if VColumn.Name = '' then
    FWarnings.Add(Format('%s %s: column %d has no name: not stored', [ExtractFileName(pForm.FileName), pView.Name, pIndex]))
  else if FGridSeen.TryAdd(VRow.Key, True) then
    FGridRows.Add(VRow)
  else
    FWarnings.Add(Format('%s %s.%s: another DFM with the form name %s has this column: not stored', [ExtractFileName(pForm.FileName),
      pView.Name, VColumn.Name, pForm.FormName]));
  FFactSource.Kind := dfkGrid;
  FFactSource.Dfm := pForm.FileName;
  FFactSource.Form := pForm.FormName;
  FFactSource.Owner := pView.Name;
  FFactSource.Component := VColumn.Name;
  FFactSource.Line := VColumn.Line;
  if VTable <> '' then
  begin
    if NormaliseCaption(VColumn.Caption) <> '' then
      Observe(VTable, VField, DFMR_FACT_GRID_CAPTION, NormaliseCaption(VColumn.Caption), '');
    if VColumn.Properties <> '' then
      Observe(VTable, VField, DFMR_FACT_GRID_PROPERTIES, VColumn.Properties, '');
  end;
  ReadColumnEvents(pForm, pView, pSource, VColumn, VTable, VField);
end;

procedure TDfmRead.ReadView(const pForm: TDfmrForm; const pView: TDfmrGridView; const pDataset: string);
var
  VSource: TViewSource;
  VWhere: string;
  VI: Integer;
begin
  VWhere := ExtractFileName(pForm.FileName) + ' ' + pView.Name;
  VSource := ViewSource(pForm, pView);
  if (pDataset <> '') and not (VSource.Local and SameText(VSource.Dataset.Name, pDataset)) then
    Exit;
  if pView.ObjKind <> OBJECT_KIND then
    FWarnings.Add(VWhere + ': inherited grid view not read (its own properties are in the ancestor''s DFM)')
  else if pView.Kind = dvkOther then
    FWarnings.Add(VWhere + ' (' + pView.ViewClass + '): column order not read')
  else
  begin
    if not VSource.Found then
      FWarnings.Add(VWhere + ': the dataset of its data source ' + pView.DataSource + ' is not found: no table for its columns');
    for VI := 0 to High(pView.Columns) do
      ReadColumn(pForm, pView, VSource, VI);
  end;
end;

{ ---- change set ---- }

function TDfmRead.AddChange(pOp: TFrChangeOp; const pFacts: TFieldFacts; const pProp, pOld, pNew: string): Integer;
var
  VChange: TFrChange;
  VItem: TDfmrChangeItem;
begin
  Result := FChanges.Count;
  VChange := Default(TFrChange);
  VChange.Id := Result + 1;
  VChange.Op := pOp;
  VChange.Target := FIELDS_TABLE + ' ' + pFacts.TableName + '|' + pFacts.FieldName;
  VChange.Prop := pProp;
  VChange.OldValue := pOld;
  VChange.NewValue := pNew;
  VChange.Checked := True;
  VItem := Default(TDfmrChangeItem);
  VItem.TableName := pFacts.TableName;
  VItem.FieldName := pFacts.FieldName;
  if pProp <> '' then
    VItem.Columns := [MakePair(pProp, pNew)];
  FChanges.Add(VChange);
  FItems.Add(VItem);
end;

{ True for the one storable value a new row takes with its insert. A placeholder caption (ZZ) is offered, not taken. }
function IsAgreed(const pColumn: TFactColumn; const pValues: TArray<TFactValue>): Boolean;
begin
  Result := (Length(pValues) = 1) and (pValues[0].Blocked = '')
    and ((pColumn.Name <> COL_DISPLAY_LABEL) or not (pValues[0].Borrowed or IsPlaceholderCaption(pValues[0].Value)));
end;

{ 2.14: the format more than half of the components state; -1 = none. Only a format: a width belongs to its form. }
function MajorityFormat(const pColumn: TFactColumn; const pValues: TArray<TFactValue>; const pOld: string): Integer;
var
  VI, VTotal: Integer;
begin
  Result := -1;
  if (pOld <> '') or not MatchText(pColumn.Name, FORMAT_COLUMNS) then
    Exit;
  VTotal := 0;
  for VI := 0 to High(pValues) do
    Inc(VTotal, pValues[VI].Count);
  for VI := 0 to High(pValues) do
    if (pValues[VI].Count * 2 > VTotal) and (pValues[VI].Blocked = '') then
      Result := VI;
end;

{ One change per value the datasets state for a column: checked when there is one, unchecked alternatives otherwise. }
procedure TDfmRead.PlanColumn(pFacts: TFieldFacts; const pColumn: TFactColumn; const pOld: string);
var
  VValues: TArray<TFactValue>;
  VValue: TFactValue;
  VI, VMajority: Integer;
begin
  if pColumn.Name = COL_DISPLAY_LABEL then
  begin
    PlanCaption(pFacts, pColumn, pOld);
    Exit;
  end;
  VValues := pColumn.Good;
  if (Length(VValues) = 1) and SameCell(pColumn.Name, VValues[0].Value, pOld) then
    Exit;
  VMajority := MajorityFormat(pColumn, VValues, pOld);
  for VValue in VValues do
  begin
    if SameCell(pColumn.Name, VValue.Value, pOld) and (VValue.Blocked = '') then
      Continue;
    VI := AddChange(fcoUpdate, pFacts, pColumn.Name, pOld, VValue.Value);
    FChanges.List[VI].Blocked := VValue.Blocked;
    FChanges.List[VI].Checked := ((Length(VValues) = 1) or ((VMajority >= 0) and (VValues[VMajority].Value = VValue.Value)))
      and (VValue.Blocked = '');
  end;
  if Length(VValues) > 1 then
    for VValue in VValues do
      FWarnings.Add(Format('%s.%s %s: datasets disagree: %s says %s', [pFacts.TableName, pFacts.FieldName, pColumn.Name,
        VValue.Source, Copy(VValue.Value.Replace(#13#10, ' '), 1, WARN_VALUE_LEN)]));
end;

{ Who states the values that differ: the datasets (persistent fields), the grids, the labels, or forms when they are mixed. }
function WhoDisagrees(const pValues: TArray<TFactValue>): string;
var
  VValue: TFactValue;
  VWho: string;
begin
  Result := '';
  for VValue in pValues do
  begin
    VWho := if VValue.Shown then VValue.ShownAs else SHOWN_BY_DATASETS;
    if (Result <> '') and (Result <> VWho) then
      Exit(SHOWN_BY_FORMS);
    Result := VWho;
  end;
end;

{ DISPLAY_LABEL by the OQ3 caption rule (DRagLint.FieldRepo.CaptionRule): a real repository caption wins -- a DFM
  label that differs is an unchecked alternative; a default one (empty or the field name) takes the best DFM label
  (BestCaption: most components, then ordinal), the others unchecked. The fact values are normalised and never default
  (ReadField). }
procedure TDfmRead.PlanCaption(pFacts: TFieldFacts; const pColumn: TFactColumn; const pOld: string);
var
  VValues: TArray<TFactValue>;
  VCandidates: TArray<TCaptionCandidate>;
  VRepoWins, VTied: Boolean;
  VBest, VI, VChange: Integer;
begin
  VValues := pColumn.Good;
  VRepoWins := not IsDefaultCaption(pFacts.FieldName, pOld);
  SetLength(VCandidates, Length(VValues));
  for VI := 0 to High(VValues) do
  begin
    { A grid titles a column with the field name (AttrCode) unless somebody wrote a title: that is no vote against one. }
    VCandidates[VI].Caption := if VValues[VI].Shown and (Length(VValues) > 1) and SameText(VValues[VI].Value, pFacts.FieldName)
      then '' else VValues[VI].Value;
    VCandidates[VI].Count := VValues[VI].Count;
  end;
  VBest := BestCaption(pFacts.FieldName, VCandidates, VTied);
  if VRepoWins or ((VBest >= 0) and VValues[VBest].Shown and (VTied or VValues[VBest].Borrowed)) then
    VBest := -1; // 2.14: a caption no persistent field states is only offered when others tie with it or it is borrowed
  for VI := 0 to High(VValues) do
  begin
    if VRepoWins and VValues[VI].Shown then
      Continue;
    if (NormaliseCaption(pOld) = VValues[VI].Value) and (VValues[VI].Blocked = '') then
      Continue;
    VChange := AddChange(fcoUpdate, pFacts, pColumn.Name, pOld, VValues[VI].Value);
    FChanges.List[VChange].Blocked := VValues[VI].Blocked;
    FChanges.List[VChange].Checked := (VI = VBest) and (VValues[VI].Blocked = '');
    if VRepoWins then
      FWarnings.Add(Format('%s.%s %s: repository caption kept (OQ3): %s says %s', [pFacts.TableName, pFacts.FieldName,
        pColumn.Name, VValues[VI].Source, Copy(VValues[VI].Value, 1, WARN_VALUE_LEN)]))
    else if Length(VValues) > 1 then
      FWarnings.Add(Format('%s.%s %s: %s disagree: %s says %s (%d)', [pFacts.TableName, pFacts.FieldName,
        pColumn.Name, WhoDisagrees(VValues), VValues[VI].Source, Copy(VValues[VI].Value, 1, WARN_VALUE_LEN), VValues[VI].Count]));
  end;
end;

{ A data field of a table whose columns the repository knows, and this is none of them. }
function TDfmRead.LacksColumn(pFacts: TFieldFacts): Boolean;
var
  VKinds: TArray<TFactValue>;
begin
  VKinds := pFacts.Kinds;
  Result := (Length(VKinds) = 1) and (VKinds[0].Value = IntToStr(FrKindToCode(frkData)))
    and FSchemaTables.ContainsKey(UpperCase(pFacts.TableName));
end;

{ One unchecked add-column per type the forms state (2.9 FEV29-D), with the agreed cells of the field; False = no type. }
function TDfmRead.PlanAddColumn(pFacts: TFieldFacts; const pCells: TArray<TDfmrPair>): Boolean;
var
  VColumn: TFrNewColumn;
  VTypeCells: TArray<TDfmrPair>;
  VCell, VTypeCell: TDfmrPair;
  VText: string;
  VOwned: Boolean;
  VI: Integer;
begin
  Result := False;
  for VColumn in pFacts.NewColumns do
  begin
    if VColumn.Problem <> '' then
      Continue;
    VTypeCells := NewColumnCells(FRepo, VColumn.DataType);
    VText := VColumn.TypeText + '; from ' + VColumn.Source;
    VI := AddChange(fcoAddColumn, pFacts, '', '', '');
    for VCell in pCells do
    begin
      VOwned := False; // the class of the form field says AsFloat where the column needs AsBCD: the type decides
      for VTypeCell in VTypeCells do
        VOwned := VOwned or (VTypeCell.Name = VCell.Name);
      if VOwned then
        Continue;
      FItems.List[VI].Columns := FItems.List[VI].Columns + [VCell];
      VText := VText + '; ' + VCell.Name + '=' + VCell.Value;
    end;
    FItems.List[VI].Columns := FItems.List[VI].Columns + VTypeCells;
    FChanges.List[VI].NewValue := VText;
    FChanges.List[VI].Checked := False;
    if Result then
      FWarnings.Add(Format('%s.%s: the forms disagree about the type of the new column: select one', [pFacts.TableName,
        pFacts.FieldName]));
    Result := True;
  end;
end;

{ Why a field row the repository does not have cannot be inserted. }
function TDfmRead.NewRowBlock(pFacts: TFieldFacts): string;
var
  VKinds: TArray<TFactValue>;
  VKind: TFactValue;
  VTable: TRepoTable;
  VColumn: TRepoColumn;
begin
  Result := '';
  VKinds := pFacts.Kinds;
  if Length(VKinds) > 1 then
  begin
    Result := 'datasets disagree about the kind:';
    for VKind in VKinds do
      Result := Result + ' ' + VKind.Source + ' = ' + FrKindName(FrKindFromCode(StrToInt(VKind.Value)));
  end
  else if LacksColumn(pFacts) then
    Result := 'not a column of ' + pFacts.TableName + ' in the repository schema facts' +
      (if pFacts.NewColumns = nil then '' else '; ' + pFacts.NewColumns[0].Problem)
  else if FindRepoTable(FIELDS_TABLE, VTable) and VTable.FindColumn(COL_FIELD, VColumn)
    and ((Length(pFacts.FieldName) > VColumn.MaxLen) or (Length(pFacts.TableName) > VColumn.MaxLen)) then
    Result := 'name too long';
end;

{ Facts without a persistent field: code of a grid column whose field the repository does not have. }
procedure TDfmRead.WarnNoRow(pFacts: TFieldFacts);
var
  VColumn: TFactColumn;
begin
  for VColumn in pFacts.Columns do
    FWarnings.Add(Format('%s.%s %s: not stored: the repository has no row for the field (%s)', [pFacts.TableName, pFacts.FieldName,
      VColumn.Name, VColumn.Values[0].Source]));
end;

{ A new row: the storable agreed values travel with the insert, the rest follows as its own changes. }
procedure TDfmRead.PlanNew(pFacts: TFieldFacts);
var
  VColumn: TFactColumn;
  VValues: TArray<TFactValue>;
  VCols: TArray<TDfmrPair>;
  VPair: TDfmrPair;
  VSummary, VBlock: string;
  VI: Integer;
begin
  if Length(pFacts.Kinds) = 0 then
  begin
    WarnNoRow(pFacts);
    Exit;
  end;
  VCols := nil;
  VSummary := '';
  for VColumn in pFacts.Columns do
  begin
    VValues := VColumn.Good;
    if IsAgreed(VColumn, VValues) then
      VCols := VCols + [MakePair(VColumn.Name, VValues[0].Value)];
  end;
  if LacksColumn(pFacts) and PlanAddColumn(pFacts, VCols) then
    Exit;
  for VPair in VCols do
    VSummary := VSummary + (if VSummary = '' then '' else '; ') + VPair.Name + '=' + VPair.Value;
  VI := AddChange(fcoInsert, pFacts, '', '', VSummary);
  FItems.List[VI].Columns := VCols;
  VBlock := NewRowBlock(pFacts);
  FChanges.List[VI].Blocked := VBlock;
  FChanges.List[VI].Checked := VBlock = '';
  if VBlock <> '' then
    Exit;
  for VColumn in pFacts.Columns do
  begin
    VValues := VColumn.Good;
    if not IsAgreed(VColumn, VValues) then
      PlanColumn(pFacts, VColumn, '');
  end;
end;

{ A kind change of an existing row; FIELD_KIND carries ISCALCULATED and ISLOOKUP with it. Returns the kind the row has
  when the checked changes are applied. }
function TDfmRead.PlanKind(pFacts: TFieldFacts; const pRow: TRepoRow; pQuery: TFDQuery): TFrFieldKind;
var
  VKind: TFactValue;
  VNew: TFrFieldKind;
  VI, VCount: Integer;
begin
  Result := pRow.Kind;
  VCount := Length(pFacts.Kinds);
  for VKind in pFacts.Kinds do
  begin
    VNew := FrKindFromCode(StrToInt(VKind.Value));
    if VNew = pRow.Kind then
      Continue;
    VI := AddChange(fcoUpdate, pFacts, COL_KIND, pQuery.FieldByName(COL_KIND).AsString, VKind.Value);
    if pRow.IsColumn and (pRow.Kind = frkData) then
      FChanges.List[VI].Blocked := Format('%s is a real column of %s; %s makes it %s',
        [pFacts.FieldName, pFacts.TableName, VKind.Source, FrKindName(VNew)]);
    FChanges.List[VI].Checked := (VCount = 1) and (VNew <> frkData) and (FChanges.List[VI].Blocked = '');
    if FChanges.List[VI].Checked then
      Result := VNew;
  end;
end;

{ True when a field of a kind has the column: a body or lookup wiring means nothing on a data field. }
function KindHasColumn(pKind: TFrFieldKind; const pColumn: string): Boolean;
begin
  Result := True;
  if pColumn = COL_BODY then
    Result := FrKindHasBody(pKind)
  else if MatchText(pColumn, [COL_SOURCE_KEY, COL_DEST_TABLE, COL_DEST_KEY, COL_DEST_VALUE, REPO_COL_LOOKUP_DATASET,
    REPO_COL_LOOKUP_CACHE]) then
    Result := pKind = frkLookup;
end;

{ 2.14: the class only an older write-dfm gives, as an unchecked change of FIELD_PROPS. It holds what the checked change of the
  same column would store, so that choosing both loses nothing. pFirst = the first change of the field. }
procedure TDfmRead.PlanDoubtfulClass(pFacts: TFieldFacts; const pStored: string; pFirst: Integer);
var
  VProps: string;
  VI: Integer;
begin
  if (pFacts.DoubtfulClass = '') or SameText(StoredFieldClass(pStored), pFacts.DoubtfulClass) then
    Exit;
  VProps := pStored;
  for VI := pFirst to FChanges.Count - 1 do
    if FChanges[VI].Checked and (FChanges[VI].Prop = REPO_COL_FIELD_PROPS) then
      VProps := FChanges[VI].NewValue;
  VI := AddChange(fcoUpdate, pFacts, REPO_COL_FIELD_PROPS, pStored, WithFieldClass(VProps, pFacts.DoubtfulClass));
  FChanges.List[VI].Checked := False;
  FWarnings.Add(Format('%s: %s is not stored: FireDAC refuses this class for the column when the dataset is opened (Type mismatch for '
    + 'field), and write-dfm wrote it before 2.14. Select change %d if the form opens, because FormatOptions maps the type',
    [pFacts.DoubtfulSource, pFacts.DoubtfulClass, FChanges[VI].Id]));
end;

{ 2.14: the loops between calculated fields that would be stored and that a field of this read is part of. }
procedure TDfmRead.WarnCalcLoops;
var
  VFacts: TFieldFacts;
  VColumn: TFactColumn;
  VRow: TRepoRow;
  VBodies: TDictionary<string, TDictionary<string, string>>;
  VOfTable: TDictionary<string, string>;
  VRead: TDictionary<string, Boolean>;
  VTable: TPair<string, TDictionary<string, string>>;
  VField: TPair<string, string>;
  VFields: TArray<TFrCalcBody>;
  VOne: TFrCalcBody;
  VLoop, VName: string;
  VIsRead: Boolean;
begin
  VRead := TDictionary<string, Boolean>.Create;
  VBodies := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  try
    for VFacts in FOrder do
      for VColumn in VFacts.Columns do
        if (VColumn.Name = COL_BODY) and (Length(VColumn.Values) > 0) then
        begin
          if not VBodies.TryGetValue(UpperCase(VFacts.TableName), VOfTable) then
          begin
            VOfTable := TDictionary<string, string>.Create;
            VBodies.Add(UpperCase(VFacts.TableName), VOfTable);
          end;
          VOfTable.AddOrSetValue(UpperCase(VFacts.FieldName), VColumn.Values[0].Value);
          VRead.AddOrSetValue(KeyOf(VFacts.TableName, VFacts.FieldName), True);
        end;
    { what the repository has already closes a loop with what is read now }
    for VRow in FRows.Values do
      if (VRow.Body <> '') and (VRow.Kind in [frkCalc, frkInternalCalc]) and VBodies.TryGetValue(UpperCase(VRow.TableName), VOfTable) then
        VOfTable.TryAdd(UpperCase(VRow.FieldName), VRow.Body);
    for VTable in VBodies do
    begin
      VFields := nil;
      for VField in VTable.Value do
      begin
        VOne.FieldName := VField.Key;
        VOne.Body := VField.Value;
        VFields := VFields + [VOne];
      end;
      for VLoop in CalcLoops(VFields) do
      begin
        VIsRead := False;
        for VName in VLoop.Split([' -> ']) do
          VIsRead := VIsRead or VRead.ContainsKey(KeyOf(VTable.Key, VName));
        if VIsRead then
          FWarnings.Add(Format('%s: calculated fields need each other: %s. Their code is stored as the forms have it, but none of them has '
            + 'a value to start from; repo check reports it as calc-cycle', [VTable.Key, VLoop]));
      end;
    end;
  finally
    VBodies.Free;
    VRead.Free;
  end;
end;

procedure TDfmRead.PlanExisting(pFacts: TFieldFacts; const pRow: TRepoRow);
var
  VQuery: TFDQuery;
  VColumn: TFactColumn;
  VKind: TFrFieldKind;
  VI, VFirst: Integer;
  VWhy: string;
begin
  pFacts.TableName := pRow.TableName;
  pFacts.FieldName := pRow.FieldName;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FRepo;
    OpenWide(VQuery, SQL_FIELD_ROW, [pRow.TableName, pRow.FieldName]);
    VKind := PlanKind(pFacts, pRow, VQuery);
    VFirst := FChanges.Count;
    for VColumn in pFacts.Columns do
      if (VColumn.Name <> COL_KIND) and (not MatchText(VColumn.Name, INSERT_ONLY)) then
        PlanColumn(pFacts, VColumn, VQuery.FieldByName(VColumn.Name).AsString);
    for VI := VFirst to FChanges.Count - 1 do
    begin
      FChanges.List[VI].Checked := FChanges.List[VI].Checked and KindHasColumn(VKind, FChanges.List[VI].Prop);
      { 1.71: a table somebody stored for a lookup on a cache is kept; the cache is the unchecked alternative }
      if (FChanges.List[VI].Prop = COL_DEST_TABLE) and IsDatasetHome(FChanges.List[VI].NewValue)
        and (FChanges.List[VI].OldValue <> '') and not IsDatasetHome(FChanges.List[VI].OldValue) then
        FChanges.List[VI].Checked := False;
      if Reconciled(pFacts, FChanges.List[VI].Prop, VWhy) then
      begin
        FChanges.List[VI].Checked := False; // 1.69 TT-RECON-ENG (E6): never auto-checked again
        FWarnings.Add(Format('%s.%s %s: %s; the DFM value stays unchecked', [pFacts.TableName, pFacts.FieldName,
          FChanges.List[VI].Prop, VWhy]));
      end;
    end;
    if FSlice2 then
      PlanDoubtfulClass(pFacts, VQuery.FieldByName(REPO_COL_FIELD_PROPS).AsString, VFirst);
  finally
    VQuery.Free;
  end;
end;

function TDfmRead.AddGridChange(pOp: TFrChangeOp; const pRow: TGridRow; const pProp, pOldValue, pNewValue: string): Integer;
var
  VChange: TFrChange;
  VItem: TDfmrChangeItem;
begin
  Result := FChanges.Count;
  VChange := Default(TFrChange);
  VChange.Id := Result + 1;
  VChange.Op := pOp;
  VChange.Target := REPO_TABLE_GRID_COLUMNS + ' ' + pRow.FormName + '|' + pRow.ViewName + '|' + pRow.ColumnName;
  VChange.Prop := pProp;
  VChange.OldValue := pOldValue;
  VChange.NewValue := pNewValue;
  VChange.Checked := pOp <> fcoDelete;
  VItem := Default(TDfmrChangeItem);
  VItem.FormName := pRow.FormName;
  VItem.ViewName := pRow.ViewName;
  VItem.ColumnName := pRow.ColumnName;
  if pProp <> '' then
    VItem.Columns := [MakePair(pProp, pNewValue)]
  else if pOp = fcoInsert then
    VItem.Columns := pRow.Values;
  FChanges.Add(VChange);
  FItems.Add(VItem);
end;

{ Why a grid row cannot be stored. }
function GridRowBlock(const pRow: TGridRow): string;
var
  VTable: TRepoTable;
  VColumn: TRepoColumn;
  VPair: TDfmrPair;
begin
  Result := '';
  if not FindRepoTable(REPO_TABLE_GRID_COLUMNS, VTable) then
    Exit;
  for VPair in pRow.Values + [MakePair(COL_FORM, pRow.FormName), MakePair(COL_VIEW, pRow.ViewName), MakePair(COL_COLUMN, pRow.ColumnName)] do
    if VTable.FindColumn(VPair.Name, VColumn) and (VColumn.MaxLen > 0) and (Length(VPair.Value) > VColumn.MaxLen) then
      Exit(Format('longer than %s(%d)', [VPair.Name, VColumn.MaxLen]));
end;

{ One read column against its stored row, which is taken out of pOld. }
procedure TDfmRead.PlanGridRow(const pRow: TGridRow; pOld: TDictionary<string, TGridRow>);
var
  VOld: TGridRow;
  VI, VChange: Integer;
  VBlock: string;
  VKeepEmpty: Boolean;
begin
  VBlock := GridRowBlock(pRow);
  if not pOld.TryGetValue(pRow.Key, VOld) then
  begin
    VChange := AddGridChange(fcoInsert, pRow, '', '', pRow.Text);
    FChanges.List[VChange].Blocked := VBlock;
    FChanges.List[VChange].Checked := VBlock = '';
    Exit;
  end;
  pOld.Remove(pRow.Key);
  { A read-grid row (stored VIEW_CLASS set) whose column reads BOTH TABLE_NAME and FIELD_NAME empty keeps the cells read-grid stored,
    they order new columns. Any other read changes TABLE_NAME and FIELD_NAME together, never one beside the old other. }
  VKeepEmpty := VOld.Owned and (pRow.Values[0].Value = '') and (pRow.Values[1].Value = '');
  for VI := 0 to High(pRow.Values) do
    if (pRow.Values[VI].Value <> VOld.Values[VI].Value) and not (VKeepEmpty and (VI <= 1)) then
    begin
      VChange := AddGridChange(fcoUpdate, VOld, pRow.Values[VI].Name, VOld.Values[VI].Value, pRow.Values[VI].Value);
      FChanges.List[VChange].Blocked := VBlock;
      FChanges.List[VChange].Checked := VBlock = '';
    end;
end;

{ The columns of one form; with pDeletes the stored columns the form no longer has. }
procedure TDfmRead.PlanGridForm(const pForm: string; pDeletes: Boolean);
var
  VQuery: TFDQuery;
  VForm, VView, VColumn, VTable, VField, VIndex, VClass, VProps: TField;
  VOld: TDictionary<string, TGridRow>;
  VNotMine: TDictionary<string, Boolean>;
  VOrder: TArray<TGridRow>;
  VRow: TGridRow;
  VViewClass: TField;
begin
  VOld := TDictionary<string, TGridRow>.Create;
  VNotMine := TDictionary<string, Boolean>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := FRepo;
    OpenWide(VQuery, SQL_GRID_FORM, [pForm]);
    VViewClass := VQuery.FindField(REPO_COL_VIEW_CLASS);
    VForm := VQuery.FieldByName(COL_FORM);
    VView := VQuery.FieldByName(COL_VIEW);
    VColumn := VQuery.FieldByName(COL_COLUMN);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    VIndex := VQuery.FieldByName(COL_INDEX);
    VClass := if FEditors then VQuery.FieldByName(REPO_COL_PROPERTIES_CLASS_NAME) else nil;
    VProps := if FEditors then VQuery.FieldByName(REPO_COL_PROPERTIES) else nil;
    VOrder := nil;
    while not VQuery.Eof do
    begin
      VRow.FormName := VForm.AsString;
      VRow.ViewName := VView.AsString;
      VRow.ColumnName := VColumn.AsString;
      VRow.Owned := (VViewClass <> nil) and (VViewClass.AsString <> '');
      VRow.Values := [MakePair(COL_TABLE, VTable.AsString), MakePair(COL_FIELD, VField.AsString), MakePair(COL_INDEX, VIndex.AsString)];
      if FEditors then
        VRow.Values := VRow.Values + [MakePair(REPO_COL_PROPERTIES_CLASS_NAME, VClass.AsString),
          MakePair(REPO_COL_PROPERTIES, VProps.AsString)];
      VOld.AddOrSetValue(VRow.Key, VRow);
      { read-dfm reads the columns of table and banded cx views only: a stored TDBGrid row belongs to read-grid, never a delete here. }
      if (VViewClass <> nil) and SameText(VViewClass.AsString, FrViewClassName(fgvDBGrid)) then
        VNotMine.AddOrSetValue(VRow.Key, True);
      VOrder := VOrder + [VRow];
      VQuery.Next;
    end;
    for VRow in FGridRows do
      if SameText(VRow.FormName, pForm) then
        PlanGridRow(VRow, VOld);
    if pDeletes then
      for VRow in VOrder do
        if VOld.ContainsKey(VRow.Key) and not VNotMine.ContainsKey(VRow.Key) then
          AddGridChange(fcoDelete, VRow, '', VRow.Text, '');
  finally
    VQuery.Free;
    VNotMine.Free;
    VOld.Free;
  end;
end;

{ ---- dataset homes (schema 9, 1.67 TT-1) ---- }

const
  { The DL_DATASET_HOMES columns a read states, column order (HOME_NAME is the key). }
  HOME_COLUMNS: array[0..5] of string = (REPO_COL_FORM_NAME, REPO_COL_DATASET_NAME, REPO_COL_DATASET_CLASS,
    REPO_COL_DFM_PATH, REPO_COL_LINKED_FROM, REPO_COL_FIELD_DEFS);

{ The text of one HOME_COLUMNS column of a home; '' for any other name. }
function HomeValue(const pHome: TFrDatasetHome; const pColumn: string): string;
begin
  if pColumn = REPO_COL_FORM_NAME then
    Result := pHome.FormName
  else if pColumn = REPO_COL_DATASET_NAME then
    Result := pHome.Dataset
  else if pColumn = REPO_COL_DATASET_CLASS then
    Result := pHome.DatasetClass
  else if pColumn = REPO_COL_DFM_PATH then
    Result := pHome.DfmPath
  else if pColumn = REPO_COL_LINKED_FROM then
    Result := pHome.LinkedFrom
  else if pColumn = REPO_COL_FIELD_DEFS then
    Result := pHome.FieldDefs
  else
    Result := '';
end;

{ The stored columns of a home, column order, empty values left out (the change-set summary and the insert). }
function HomeColumns(const pHome: TFrDatasetHome): TArray<TDfmrPair>;
var
  VColumn: string;
begin
  Result := nil;
  for VColumn in HOME_COLUMNS do
    if HomeValue(pHome, VColumn) <> '' then
      Result := Result + [MakePair(VColumn, HomeValue(pHome, VColumn))];
end;

{ pSource.TableName is the home of pDataset. A home two DFMs give (two forms with one root name) is stored once, from
  the first, with a warning (spec Q5 A: the row is shared). }
procedure TDfmRead.AddHome(const pForm: TDfmrForm; const pDataset: TDfmrDataset; const pSource: TDatasetSource);
var
  VHome: TFrDatasetHome;
  VFirst: string;
begin
  if FHomeSeen.TryGetValue(UpperCase(pSource.TableName), VFirst) then
  begin
    if not SameText(VFirst, pForm.FileName) then
      FWarnings.Add(Format('%s: the dataset home %s is also given by %s; the first is stored', [ExtractFileName(pForm.FileName),
        pSource.TableName, VFirst]));
    Exit;
  end;
  FHomeSeen.Add(UpperCase(pSource.TableName), pForm.FileName);
  VHome.Name := pSource.TableName;
  VHome.FormName := pForm.FormName;
  VHome.Dataset := pDataset.Name;
  VHome.DatasetClass := pDataset.DatasetClass;
  VHome.DfmPath := DatasetHomeDfmPath(FRepo.Params.Database, pForm.FileName);
  VHome.LinkedFrom := pSource.LinkedFrom;
  VHome.FieldDefs := pDataset.FieldDefs;
  FHomeList.Add(VHome);
end;

{ A new home is one insert (blocked when its name is too long); a stored one gets one update per column the read
  states otherwise. }
procedure TDfmRead.PlanHomes;
var
  VHome, VStored: TFrDatasetHome;
  VPair: TDfmrPair;
  VSummary, VColumn: string;
  VI: Integer;
begin
  for VHome in FHomeList do
  begin
    if not FindDatasetHome(FRepo, VHome.Name, VStored) then
    begin
      VSummary := '';
      for VPair in HomeColumns(VHome) do
        VSummary := VSummary + (if VSummary = '' then '' else '; ') + VPair.Name + '=' + VPair.Value;
      VI := AddRowChange(fcoInsert, REPO_TABLE_DATASET_HOMES, VHome.Name, '', '', VSummary, HomeColumns(VHome), True);
      FItems.List[VI].TableName := VHome.Name;
      FChanges.List[VI].Blocked := DatasetHomeBlock(VHome.Name);
      FChanges.List[VI].Checked := FChanges.List[VI].Blocked = '';
      Continue;
    end;
    for VColumn in HOME_COLUMNS do
      if HomeValue(VHome, VColumn) <> HomeValue(VStored, VColumn) then
      begin
        VI := AddRowChange(fcoUpdate, REPO_TABLE_DATASET_HOMES, VHome.Name, VColumn, HomeValue(VStored, VColumn),
          HomeValue(VHome, VColumn), [MakePair(VColumn, HomeValue(VHome, VColumn))], True);
        FItems.List[VI].TableName := VHome.Name;
      end;
  end;
end;

{ The value of --db on the command line; '' = the read has no project index (as DRagLint.FieldRepo.DfmReadDerived). }
function IndexOfCommandLine: string;
const
  INDEX_FLAG = '--db';
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), INDEX_FLAG) then
      Exit(ParamStr(VI + 1));
end;

{ 1.71 LOOKUPCACHE: the origins of every lookup cache of the read, all rows of a home as one change. An origin that is
  stored is not replaced by an unknown one: without an index nothing is planned, with one the change is unchecked. }
procedure TDfmRead.PlanOrigins;
var
  VCache: TCacheRef;
  VTracer: IFrCacheOriginTracer;
  VIndex: string;
  VSeen: TArray<string>;
  VNew, VOld: TArray<TFrCacheOrigin>;
  VI: Integer;
  VLost: Boolean;
begin
  if FCaches.Count = 0 then
    Exit;
  VIndex := IndexOfCommandLine;
  VTracer := NewCacheOriginTracer(VIndex,
    function(const pName: string): Boolean
    begin
      Result := FSchemaTables.ContainsKey(UpperCase(pName));
    end);
  VSeen := nil;
  for VCache in FCaches do
  begin
    if MatchText(VCache.Home, VSeen) then
      Continue;
    VSeen := VSeen + [VCache.Home];
    VNew := VTracer.Trace(VCache.DfmFile, VCache.Dataset);
    VOld := LoadCacheOrigins(FRepo, VCache.Home);
    VLost := CacheOriginsUnknown(VNew) and not CacheOriginsUnknown(VOld);
    if (VLost and (VIndex = '')) or ((VOld <> nil) and (CacheOriginsText(VNew) = CacheOriginsText(VOld))) then
      Continue;
    VI := AddRowChange(if VOld = nil then fcoInsert else fcoUpdate, REPO_TABLE_DATASET_ORIGINS, VCache.Home,
      if VOld = nil then '' else PROP_ORIGIN, CacheOriginsText(VOld), CacheOriginsText(VNew), nil, not VLost);
    FItems.List[VI].TableName := VCache.Home;
    FItems.List[VI].CacheOrigins := VNew;
  end;
end;

procedure TDfmRead.PlanAll(const pFiles: TArray<string>; pDeletes: Boolean);
var
  VFacts: TFieldFacts;
  VRow: TRepoRow;
  VFile: string;
  VForms: TArray<string>;
begin
  MergeShown;
  for VFacts in FOrder do
    if FRows.TryGetValue(KeyOf(VFacts.TableName, VFacts.FieldName), VRow) then
      PlanExisting(VFacts, VRow)
    else
      PlanNew(VFacts);
  WarnCalcLoops;
  VForms := nil;
  for VFile in pFiles do
    if not MatchText(Form(VFile).FormName, VForms) then
    begin
      VForms := VForms + [Form(VFile).FormName];
      PlanGridForm(Form(VFile).FormName, pDeletes);
    end;
  PlanHomes;
  PlanOrigins;
  PlanRelations;
  PlanInputs;
end;

{ 1.69.1: the code of the events of the grid views themselves, read as repo read-grid reads it. pFirstReport = the first
  dataset report of this file. An inherited view counts too: the events its DFM states have their code in this unit. }
procedure TDfmRead.ReadViewEvents(const pForm: TDfmrForm; pFirstReport: Integer; const pDataset: string);
var
  VGrid: TFrGridReadForm;
  VView: TFrGridReadView;
  VViews: TArray<TFrGridReadView>;
  VTables: TArray<TFrDatasetTable>;
  VTable: TFrDatasetTable;
  VI: Integer;
  VLine: string;
begin
  try
    VGrid := ReadGridForm(TSourceFile.ReadAllBytes(pForm.FileName), pForm.FileName, '');
  except
    on E: EDfmWriteError do
    begin
      if Length(pForm.Views) > 0 then
        FWarnings.Add(ExtractFileName(pForm.FileName) + ': the events of its grid views are not read: ' + E.Message);
      Exit;
    end;
  end;
  VViews := nil;
  for VView in VGrid.Views do
    if (pDataset = '') or SameText(VView.Dataset, pDataset) then
      VViews := VViews + [VView];
  if Length(VViews) = 0 then
    Exit;
  VGrid.Views := VViews;
  VGrid.Warnings := nil; // about views read-grid leaves out; ReadView names those of read-dfm
  ReadViewEventCode(VGrid, ChangeFileExt(pForm.FileName, '.pas'));
  for VLine in VGrid.Warnings do
    FWarnings.Add(ExtractFileName(pForm.FileName) + ' ' + VLine);
  VTables := nil;
  for VI := pFirstReport to High(FPlan.Datasets) do
  begin
    VTable.Dataset := FPlan.Datasets[VI].Dataset;
    VTable.TableName := FPlan.Datasets[VI].TableName;
    VTables := VTables + [VTable];
  end;
  SetGridViewTables(VGrid, VTables);
  ReadLayoutEvents(pForm, VGrid);
  FGridForms := FGridForms + [VGrid];
end;

{ 1.71 TTCOLEVENTS: the code context of the view named pViewName (field macros of its dataset when it is on this form); the
  form's names only when read-dfm does not list the view. pTable '' gets the table read-dfm resolves for the view's dataset
  (one of a data module too, as ReadView does). }
function TDfmRead.ViewContext(const pForm: TDfmrForm; const pViewName: string; var pTable: string): TDfmrCodeContext;
var
  VView: TDfmrGridView;
  VSource: TViewSource;
begin
  for VView in pForm.Views do
    if SameText(VView.Name, pViewName) then
    begin
      VSource := ViewSource(pForm, VView);
      if (pTable = '') and VSource.Found then
        pTable := VSource.Source.TableName;
      Exit(VSource.Context);
    end;
  Result := Default(TDfmrCodeContext);
  Result.FormClass := pForm.FormClass;
  Result.Components := pForm.Components;
end;

{ One row per key: the first column read wins; another column with other code for the same key is a warning. }
procedure TDfmRead.AddLayoutRow(const pRow: TFrLayoutEvent; const pWhere: string);
var
  VRow: TFrLayoutEvent;
begin
  for VRow in FLayoutRows do
    if SameText(VRow.TableName, pRow.TableName) and SameText(VRow.FieldName, pRow.FieldName)
      and SameText(VRow.Layout, pRow.Layout) and SameText(VRow.Event, pRow.Event) then
    begin
      if VRow.Code <> pRow.Code then
        FWarnings.Add(Format('%s: not stored: %s.%s stores other code for %s.%s %s', [pWhere, VRow.ViewName, VRow.ColumnName,
          pRow.TableName, pRow.FieldName, pRow.Event]));
      Exit;
    end;
  FLayoutRows := FLayoutRows + [pRow];
end;

{ 1.71 TTCOLEVENTS: the code of the column events DL keeps in DL_LAYOUT_EVENTS (IsLayoutColumnEvent), read as a field event
  is (TDfmrUnit.EventBody: field macros of the view's dataset). Every view class read-grid reads, layout views included. }
procedure TDfmRead.ReadLayoutEvents(const pForm: TDfmrForm; const pGrid: TFrGridReadForm);
var
  VView: TFrGridReadView;
  VColumn: TFrGridColumnInfo;
  VEvent: TFrColumnEvent;
  VType: TFrViewEventType;
  VRow: TFrLayoutEvent;
  VUnit: TDfmrUnit;
  VBody: TDfmrBody;
  VWhere, VWhy, VTable: string;
  VContext: TDfmrCodeContext;
begin
  for VView in pGrid.Views do
  begin
    VTable := VView.TableName;
    VContext := ViewContext(pForm, VView.ViewName, VTable);
    for VColumn in VView.Columns do
      for VEvent in VColumn.Events do
      begin
        VRow := Default(TFrLayoutEvent);
        VRow.Layout := ColumnEventLayout(VView.ViewClass);
        if not IsLayoutColumnEvent(VRow.Layout, VEvent.Event) then
          Continue;
        VWhere := ExtractFileName(pForm.FileName) + ' ' + VColumn.Column.ColumnName + '.' + VEvent.Event;
        VUnit := UnitOf(pForm.FileName);
        VBody := Default(TDfmrBody);
        VWhy := if VTable = '' then 'the view has no table' else if VColumn.Column.FieldName = '' then
          'the column has no field' else if VUnit = nil then 'the form has no unit' else '';
        if VWhy = '' then
        begin
          FindColumnEventType(VEvent.Event, VType);
          VBody := VUnit.EventBody(VContext, VEvent.Handler, EventParamNames(VType.Params));
          VWhy := if VBody.Blocked <> '' then VBody.Blocked else if VBody.Text = '' then 'the handler is empty' else '';
        end;
        if VWhy <> '' then
        begin
          FWarnings.Add(VWhere + ': not stored: ' + VWhy);
          Continue;
        end;
        VRow.TableName := VTable;
        VRow.FieldName := UpperCase(VColumn.Column.FieldName);
        VRow.Event := VEvent.Event;
        VRow.Code := VBody.Text;
        VRow.ViewName := VView.ViewName;
        VRow.ColumnName := VColumn.Column.ColumnName;
        AddLayoutRow(VRow, VWhere);
      end;
  end;
end;

{ The DL_LAYOUT_EVENTS changes: inserts and updates only (a read never deletes a row: another form may assign the event). As
  the field-row events: a field the repository has no row for, and this read plans none (no persistent field), is a warning
  (`repo check` would report the row as layout-event-unknown-field). }
procedure TDfmRead.PlanLayoutEventChanges;
var
  VEvent: TFrLayoutEventChange;
  VRow: TFrLayoutEvent;
  VRows: TArray<TFrLayoutEvent>;
  VFacts: TFieldFacts;
  VChange: Integer;
begin
  VRows := nil;
  for VRow in FLayoutRows do
    if FRows.ContainsKey(KeyOf(VRow.TableName, VRow.FieldName)) or (FFacts.TryGetValue(KeyOf(VRow.TableName, VRow.FieldName),
      VFacts) and (Length(VFacts.Kinds) > 0)) then
      VRows := VRows + [VRow]
    else
      FWarnings.Add(Format('%s.%s %s: not stored: the repository has no row for the field (%s.%s)', [VRow.TableName,
        VRow.FieldName, VRow.Event, VRow.ViewName, VRow.ColumnName]));
  if Length(VRows) = 0 then
    Exit;
  for VEvent in PlanLayoutEvents(FRepo, VRows) do
  begin
    VChange := AddRowChange(VEvent.Op, REPO_TABLE_LAYOUT_EVENTS, VEvent.Key, if VEvent.Op = fcoUpdate then REPO_COL_EVENT_CODE
      else '', VEvent.OldValue, VEvent.NewValue, nil, True);
    FItems.List[VChange].LayoutEvent := VEvent;
  end;
end;

{ The change set of the view events; without pDeletes (a read of one dataset) no stored event is proposed for deletion. }
procedure TDfmRead.PlanViewEvents(pDeletes: Boolean);
var
  VForm, VView, VChange: Integer;
  VSeen: TArray<string>;
  VKey, VWarning: string;
  VEvent: TFrViewEventChange;
begin
  VSeen := nil;
  for VForm := 0 to High(FGridForms) do  { PlanGridViewEvents takes the element as var }
    for VView := 0 to High(FGridForms[VForm].Views) do
    begin
      VKey := FGridForms[VForm].FormName + '|' + FGridForms[VForm].Views[VView].ViewName;
      if MatchText(VKey, VSeen) then
      begin
        FWarnings.Add(Format('%s %s: another DFM with the form name %s has this view: its events are not stored',
          [ExtractFileName(FGridForms[VForm].DfmFile), FGridForms[VForm].Views[VView].ViewName, FGridForms[VForm].FormName]));
        Continue;
      end;
      VSeen := VSeen + [VKey];
      for VEvent in PlanGridViewEvents(FRepo, FGridForms[VForm], VView, VWarning) do
        if pDeletes or (VEvent.Op <> fcoDelete) then
        begin
          VChange := AddRowChange(VEvent.Op, REPO_TABLE_GRID_VIEW_EVENTS, VEvent.Key, VEvent.Prop, VEvent.OldValue,
            VEvent.NewValue, nil, VEvent.Op <> fcoDelete);
          FItems.List[VChange].ViewEvent := VEvent;
        end;
      if VWarning <> '' then
        FWarnings.Add(ExtractFileName(FGridForms[VForm].DfmFile) + ' ' + VWarning);
    end;
end;

function TDfmRead.AddRowChange(pOp: TFrChangeOp; const pRowTable, pKey, pProp, pOld, pNew: string;  // dl:ok too-many-parameters@d7a5 -- REVIEWED 2026-11-26 XTABLE X3 (2026-11-27 GCR-2: now the override of TDfmrPlanHost.AddRowChange, same parameters): one change = op, table, key, prop, old, new, columns, checked, as TFrChange and TDfmrChangeItem hold them
  const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer;
var
  VChange: TFrChange;
  VItem: TDfmrChangeItem;
begin
  Result := FChanges.Count;
  VChange := Default(TFrChange);
  VChange.Id := Result + 1;
  VChange.Op := pOp;
  VChange.Target := pRowTable + ' ' + pKey;
  VChange.Prop := pProp;
  VChange.OldValue := pOld;
  VChange.NewValue := pNew;
  VChange.Checked := pChecked;
  VItem := Default(TDfmrChangeItem);
  VItem.RowTable := pRowTable;
  VItem.Columns := pColumns;
  FChanges.Add(VChange);
  FItems.Add(VItem);
end;

{ ---- TDfmrPlanHost ---- }

function TDfmRead.Repo: TFDConnection;
begin
  Result := FRepo;
end;

function TDfmRead.Files: TArray<string>;
begin
  Result := FFiles;
end;

function TDfmRead.FormOf(const pFile: string): TDfmrForm;
begin
  Result := Form(pFile);
end;

function TDfmRead.Datasets: TArray<TDfmrDatasetReport>;
begin
  Result := FPlan.Datasets;
end;

function TDfmRead.Changes: TArray<TFrChange>;
begin
  Result := FChanges.ToArray;
end;

function TDfmRead.Items: TArray<TDfmrChangeItem>;
begin
  Result := FItems.ToArray;
end;

function TDfmRead.AddFieldChange(pOp: TFrChangeOp; const pTable, pField, pProp, pOld, pNew: string;  // dl:ok too-many-parameters@f223 -- REVIEWED 2026-11-27 GCR-2: one change = op, row key, prop, old, new, columns, checked, as TFrChange and TDfmrChangeItem hold them (the shape of AddRowChange)
  const pColumns: TArray<TDfmrPair>; pChecked: Boolean): Integer;
var
  VFacts: TFieldFacts;
begin
  VFacts := TFieldFacts.Create;
  try
    VFacts.TableName := pTable;
    VFacts.FieldName := pField;
    Result := AddChange(pOp, VFacts, pProp, pOld, pNew);
  finally
    VFacts.Free;
  end;
  FChanges.List[Result].Checked := pChecked;
  if Length(pColumns) > 0 then
    FItems.List[Result].Columns := pColumns;
end;

function TDfmRead.AddRelationChange(const pRelation: TFrRelation; pChecked: Boolean): Integer;
var
  VCols, VSub: TArray<TDfmrPair>;
  VPairs, VText: string;
  VI: Integer;
begin
  Result := -1;
  if MatchText(pRelation.Name, FStoredRelations) then
    Exit;
  for VI := 0 to FItems.Count - 1 do
    if (FItems[VI].RowTable = REPO_TABLE_RELATIONS) and (Length(FItems[VI].Columns) > 0)
      and SameText(FItems[VI].Columns[0].Value, pRelation.Name) then
      Exit;
  VPairs := '';
  VSub := nil;
  for VI := 0 to High(pRelation.ChildColumns) do
  begin
    VPairs := VPairs + (if VI = 0 then '' else ',') + pRelation.ChildColumns[VI] + '=' + pRelation.ParentColumns[VI];
    VSub := VSub + [MakePair(pRelation.ChildColumns[VI], pRelation.ParentColumns[VI])];
  end;
  VCols := [MakePair(COL_RELATION, pRelation.Name), MakePair('CHILD_TABLE', pRelation.ChildTable),
    MakePair('PARENT_TABLE', pRelation.ParentTable), MakePair('SOURCE', pRelation.Source),
    MakePair('CONSTRAINT_NAME', pRelation.ConstraintName), MakePair('PARENT_KEY', pRelation.ParentKey),
    MakePair(COL_IS_DEFAULT, BOOL_FALSE)];
  VText := pRelation.ChildTable + ' > ' + pRelation.ParentTable + '; SOURCE=' + pRelation.Source +
    (if pRelation.ConstraintName = '' then '' else '; CONSTRAINT_NAME=' + pRelation.ConstraintName) +
    '; PARENT_KEY=' + pRelation.ParentKey + '; IS_DEFAULT=' + BOOL_FALSE + '; COLUMNS=' + VPairs;
  Result := AddRowChange(fcoInsert, REPO_TABLE_RELATIONS, pRelation.Name, '', '', VText, VCols, pChecked);
  FItems.List[Result].SubColumns := VSub;
end;

procedure TDfmRead.Warn(const pText: string);
begin
  FWarnings.Add(pText);
end;

{ A placed field whose input goes through an offered FORM relation is stored only together with that relation and the
  input: its own changes are unchecked too (otherwise repo check finds an undeclared alias). }
procedure TDfmRead.UncheckOffered;
var
  VI: Integer;
  VWhy: string;
begin
  for VI := 0 to FItems.Count - 1 do
    if (FItems[VI].RowTable = '') and (FItems[VI].FormName = '') and FChanges[VI].Checked
      and FUnchecked.TryGetValue(KeyOf(FItems[VI].TableName, FItems[VI].FieldName), VWhy) then
    begin
      FChanges.List[VI].Checked := False;
      FWarnings.Add(Format('%s.%s: unchecked: %s', [FItems[VI].TableName, FItems[VI].FieldName, VWhy]));
    end;
end;

{ A change is applied only with its prerequisites (TAILS161 W1, 1.62): a checked DL_FIELD_INPUTS row whose DL_FIELDS_INFO
  row is neither stored nor a CHECKED insert of this plan, or whose path has a DL_RELATIONS step that is neither stored
  nor a CHECKED insert, would make a plain --apply abort (ApplyInput); it is unchecked and a warning names why.
  Runs after every other step has set its marks (UncheckOffered, the plan extension). }
procedure TDfmRead.UncheckOrphanInputs;
var
  VI: Integer;
  VPair: TDfmrPair;
  VTable, VField, VStep, VWhy: string;
  VChecked: TDictionary<string, Boolean>;
  VOk: Boolean;
begin
  VChecked := TDictionary<string, Boolean>.Create;
  try
    for VI := 0 to FItems.Count - 1 do
      if FChanges[VI].Op = fcoInsert then
        VChecked.AddOrSetValue(UpperCase(FChanges[VI].Target), FChanges[VI].Checked);
    for VI := 0 to FItems.Count - 1 do
      if (FItems[VI].RowTable = REPO_TABLE_FIELD_INPUTS) and FChanges[VI].Checked then
      begin
        VTable := '';
        VField := '';
        VWhy := '';
        for VPair in FItems[VI].Columns do
          if VPair.Name = COL_TABLE then
            VTable := VPair.Value
          else if VPair.Name = COL_FIELD then
            VField := VPair.Value
          else if VPair.Name = COL_PATH then
            for VStep in SplitInputPath(VPair.Value) do
              if (VWhy = '') and not MatchText(VStep, FStoredRelations) and
                not (VChecked.TryGetValue(UpperCase(REPO_TABLE_RELATIONS + ' ' + VStep), VOk) and VOk) then
                VWhy := 'its relation ' + VStep + ' is not checked';
        if (VWhy = '') and not FRows.ContainsKey(KeyOf(VTable, VField)) and
          not (VChecked.TryGetValue(UpperCase(FIELDS_TABLE + ' ' + VTable + '|' + VField), VOk) and VOk) then
          VWhy := 'its field row ' + VTable + '.' + VField + ' is not checked';
        if VWhy <> '' then
        begin
          FChanges.List[VI].Checked := False;
          FWarnings.Add(Format('%s.%s input: unchecked: %s', [VTable, VField, VWhy]));
        end;
      end;
  finally
    VChecked.Free;
  end;
end;

{ The DL_RELATIONS rows the planned inputs need (design 2.3: an FK step gets its row when a binding first uses it;
  checked) and every offered FORM relation (XQ6: unchecked, confirmed once by choosing it). }
procedure TDfmRead.PlanRelations;
var
  VInput: TPlannedInput;
  VStep: TFrRelation;
  VNeeded: TList<TFrRelation>;
  VSeen, VFk: TDictionary<string, Boolean>;
begin
  VNeeded := TList<TFrRelation>.Create;
  VSeen := TDictionary<string, Boolean>.Create;
  VFk := TDictionary<string, Boolean>.Create;
  try
    for VInput in FInputs do
      for VStep in VInput.Steps do
      begin
        if SameText(VStep.Source, REPO_RELATION_FK) then
          VFk.AddOrSetValue(UpperCase(VStep.Name), True);
        if (not MatchText(VStep.Name, FStoredRelations)) and VSeen.TryAdd(UpperCase(VStep.Name), True) then
          VNeeded.Add(VStep);
      end;
    for VStep in FOfferOrder do
      if VSeen.TryAdd(UpperCase(VStep.Name), True) then
        VNeeded.Add(VStep);
    FCross.FkUsed := VFk.Count;
    FCross.Offered := FOfferOrder.Count;
    for VStep in VNeeded do
      AddRelationChange(VStep, SameText(VStep.Source, REPO_RELATION_FK));
  finally
    VFk.Free;
    VSeen.Free;
    VNeeded.Free;
  end;
end;

{ One DL_FIELD_INPUTS change per (table, field, alias) of the default binding whose path is new or changed: an
  insert is checked unless its path goes through an offered relation; a changed path, and datasets that disagree,
  are unchecked alternatives. }
procedure TDfmRead.PlanInputs;
var
  VKeys: TList<string>;
  VByKey: TObjectDictionary<string, TList<TPlannedInput>>;
  VList: TList<TPlannedInput>;
  VInput, VOther: TPlannedInput;
  VKey, VOld, VKeyText: string;
  VStored, VOffered, VSeen: Boolean;
  VStep: TFrRelation;
  VCols: TArray<TDfmrPair>;
begin
  VKeys := TList<string>.Create;
  VByKey := TObjectDictionary<string, TList<TPlannedInput>>.Create([doOwnsValues]);
  try
    for VInput in FInputs do
    begin
      VKey := InputKey(VInput.TableName, VInput.FieldName, VInput.Alias);
      if not VByKey.TryGetValue(VKey, VList) then
      begin
        VList := TList<TPlannedInput>.Create;
        VByKey.Add(VKey, VList);
        VKeys.Add(VKey);
      end;
      VSeen := False;
      for VOther in VList do
        VSeen := VSeen or SameText(VOther.Path, VInput.Path);
      if not VSeen then
        VList.Add(VInput);
    end;
    FCross.Inputs := VKeys.Count;
    for VKey in VKeys do
    begin
      VList := VByKey[VKey];
      VStored := FStoredInputs.TryGetValue(VKey, VOld);
      if (VList.Count = 1) and VStored and SameText(VOld, VList[0].Path) then
        Continue;
      for VInput in VList do
      begin
        VOffered := False;
        for VStep in VInput.Steps do
          VOffered := VOffered or FOffers.ContainsKey(UpperCase(VStep.Name));
        VKeyText := VInput.TableName + '|' + VInput.FieldName + '||' + VInput.Alias;
        VCols := [MakePair(COL_TABLE, VInput.TableName), MakePair(COL_FIELD, VInput.FieldName), MakePair(COL_BINDING, ''),
          MakePair(COL_ALIAS, VInput.Alias), MakePair(COL_PATH, VInput.Path), MakePair('TARGET_TABLE', VInput.Target)];
        if VStored then
          AddRowChange(fcoUpdate, REPO_TABLE_FIELD_INPUTS, VKeyText, COL_PATH, VOld, VInput.Path, VCols, False)
        else
          AddRowChange(fcoInsert, REPO_TABLE_FIELD_INPUTS, VKeyText, '', '', Format('PATH=%s; TARGET_TABLE=%s (rule %s)',
            [VInput.Path, VInput.Target, VInput.Rule]), VCols, (VList.Count = 1) and not VOffered);
        if VList.Count > 1 then
          FWarnings.Add(Format('%s.%s input %s: datasets disagree: %s says %s', [VInput.TableName, VInput.FieldName,
            VInput.Alias, VInput.Source, VInput.Path]));
      end;
    end;
  finally
    VByKey.Free;
    VKeys.Free;
  end;
end;

{ pFiles without those that cannot be read; FPlan.Unreadable gets `file: why` for each of these. }
function TDfmRead.ReadableFiles(const pFiles: TArray<string>): TArray<string>;
var
  VFile: string;
begin
  Result := nil;
  for VFile in pFiles do
    try
      Form(VFile.Replace('/', PathDelim));
      Result := Result + [VFile];
    except
      on E: Exception do
        FPlan.Unreadable := FPlan.Unreadable + [VFile + ': ' + E.Message];
    end;
end;

function TDfmRead.Execute(const pFiles: TArray<string>; const pDataset: string): TDfmrPlan;
var
  VFiles: TArray<string>;
  VFile: string;
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VView: TDfmrGridView;
  VFirstReport: Integer;
begin
  FPlan := Default(TDfmrPlan);
  FPlan.ChangeSet.Direction := fdDfmToRepo;
  VFiles := pFiles;
  if FSkipUnreadable then
    VFiles := ReadableFiles(pFiles);
  FFiles := nil;
  for VFile in VFiles do
    FFiles := FFiles + [VFile.Replace('/', PathDelim)]; // a forward-slash --dfm names the file like a backslash one
  LoadRows;
  LoadCrossTable;
  for VFile in FFiles do
  begin
    VForm := Form(VFile);
    VFirstReport := Length(FPlan.Datasets);
    for VDataset in VForm.Datasets do
      if (pDataset = '') or SameText(pDataset, VDataset.Name) then
        ReadDataset(VForm, VDataset);
    for VView in VForm.Views do
      ReadView(VForm, VView, pDataset);
    ReadViewEvents(VForm, VFirstReport, pDataset);
    FUnits.Clear;
  end;
  if FEditorsLeftOut > 0 then
    FWarnings.Add(Format('the repository is schema %d: the editor properties of %d grid columns are not read (run repo migrate --apply)',
      [RepoSchemaVersion(FRepo), FEditorsLeftOut]));
  if FSlice2LeftOut > 0 then
    FWarnings.Add(Format('the repository is schema %d: the lookup dataset, lookup cache and other properties of %d ' +
      'non-data fields are not read (run repo migrate --apply)', [RepoSchemaVersion(FRepo), FSlice2LeftOut]));
  if FHomesLeftOut > 0 then
    FWarnings.Add(Format('the repository is schema %d: the fields of %d datasets with no table are not read (run repo ' +
      'migrate --apply)', [RepoSchemaVersion(FRepo), FHomesLeftOut]));
  if (pDataset <> '') and (Length(FPlan.Datasets) = 0) then
    raise EDfmReadError.CreateFmt('no dataset %s in the DFM%s', [pDataset,
      if FPlan.Unreadable = nil then '' else '; not read: ' + string.Join('; ', FPlan.Unreadable)]);
  for VFile in FFiles do
    ReadShown(Form(VFile), pDataset);
  PlanAll(VFiles, pDataset = '');
  if Assigned(GPlanExtension) then
    GPlanExtension(Self); { v156 GCR-2: the LIN-2 call line (DRagLint.FieldRepo.DfmReadDerived registers) }
  UncheckOffered;
  UncheckOrphanInputs;
  PlanViewEvents(pDataset = '');
  PlanLayoutEventChanges;
  PlanDatasetEventChanges;
  WarnTextClasses;
  FWarnings.AddStrings(FAncestry.Notes);
  FWarnings.AddStrings(FModules.Notes);
  FPlan.ChangeSet.Changes := FChanges.ToArray;
  FPlan.Items := FItems.ToArray;
  FPlan.Warnings := FWarnings.ToStringArray;
  FPlan.CrossTable := FCross;
  FPlan.DatasetEvents := FDatasetEvents;
  Result := FPlan;
end;

function RunDfmRead(pRepo: TFDConnection; const pFiles: TArray<string>; const pDataset, pCharset: string; pSkipUnreadable: Boolean;
  const pOwnQueries: TArray<string>): TDfmrPlan;
var
  VRead: TDfmRead;
begin
  if RepoSchemaVersion(pRepo) < SCHEMA_WITH_INPUTS then
    raise ERepoError.CreateFmt('the repository is schema %d: run repo migrate first', [RepoSchemaVersion(pRepo)]);
  VRead := TDfmRead.Create(pRepo, pCharset);
  try
    VRead.SkipUnreadable := pSkipUnreadable;
    VRead.OwnQueries := pOwnQueries;
    Result := VRead.Execute(pFiles, pDataset);
  finally
    VRead.Free;
  end;
end;

function PlanDfmRead(pRepo: TFDConnection; const pFiles: TArray<string>; const pDataset, pCharset: string): TDfmrPlan;
begin
  Result := RunDfmRead(pRepo, pFiles, pDataset, pCharset, False, nil);
end;

function PlanDfmReadSkipping(pRepo: TFDConnection; const pFiles: TArray<string>; const pDataset: string; const pCharset: string;
  const pOwnQueries: TArray<string>): TDfmrPlan;
begin
  Result := RunDfmRead(pRepo, pFiles, pDataset, pCharset, True, pOwnQueries);
end;

function TableFieldsOf(pRepo: TFDConnection; const pTable: string): TArray<TFrSelectionField>;
var
  VQuery: TFDQuery;
  VName, VKind, VKey, VBody: TField;
  VItem: TFrSelectionField;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    // design 2.8: a derived row (DERIVED_KIND set) is computed by code, not table data: never offered as a column
    OpenWide(VQuery, if RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_DERIVED then SQL_TABLE_FIELDS_PLAIN else SQL_TABLE_FIELDS,
      [pTable]);
    VName := VQuery.FieldByName(COL_FIELD);
    VKind := VQuery.FieldByName(COL_KIND);
    VKey := VQuery.FieldByName(COL_SOURCE_KEY);
    VBody := VQuery.FieldByName(COL_BODY);
    while not VQuery.Eof do
    begin
      VItem.Name := VName.AsString;
      VItem.Kind := if FrKindCodeKnown(VKind.Value) then FrKindFromCode(VKind.Value) else frkData;
      VItem.SourceKey := VKey.AsString;
      VItem.Body := VBody.AsString;
      Result := Result + [VItem];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ ---- apply ---- }

procedure SetColumn(pQuery: TFDQuery; const pName, pValue: string);
begin
  if pValue = '' then
    pQuery.FieldByName(pName).Clear
  else
    pQuery.FieldByName(pName).AsString := pValue;
end;

procedure SetKind(pQuery: TFDQuery; pKind: TFrFieldKind);
begin
  pQuery.FieldByName(COL_IS_CALC).AsBoolean := pKind in [frkCalc, frkInternalCalc];
  pQuery.FieldByName(COL_IS_LOOKUP).AsBoolean := pKind = frkLookup;
end;

procedure WriteColumns(pQuery: TFDQuery; const pItem: TDfmrChangeItem);
var
  VPair: TDfmrPair;
begin
  for VPair in pItem.Columns do
  begin
    SetColumn(pQuery, VPair.Name, VPair.Value);
    if VPair.Name = COL_KIND then
      SetKind(pQuery, FrKindFromCode(StrToInt(VPair.Value)));
  end;
end;

{ pPosition: FIELD_POSITION of an add-column; below 0 = the repository has none. }
procedure ApplyField(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TDfmrChangeItem; pPosition: Integer);
begin
  OpenWide(pQuery, SQL_FIELD_ROW, [pItem.TableName, pItem.FieldName]);
  if (pChange.Op in [fcoInsert, fcoAddColumn]) <> pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: the row of %s %s', [pChange.Id, pChange.Target,
      if pQuery.Eof then 'does not exist (select its insert too)' else 'already exists']);
  if pChange.Op <> fcoUpdate then
  begin
    pQuery.Append;
    pQuery.FieldByName(COL_TABLE).AsString := pItem.TableName;
    pQuery.FieldByName(COL_FIELD).AsString := pItem.FieldName;
    pQuery.FieldByName(COL_VISIBLE).AsBoolean := True; // TField.Visible defaults to True
  end
  else
    pQuery.Edit;
  WriteColumns(pQuery, pItem);
  if pChange.Op = fcoAddColumn then
    CompleteNewRow(pQuery, pPosition);
  pQuery.Post;
end;

{ A DL_DATASET_HOMES row (schema 9, 1.67 TT-1): an insert of its columns, or an update of one. }
procedure ApplyHome(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TDfmrChangeItem);
begin
  OpenWide(pQuery, SQL_HOME_ROW, [pItem.TableName]);
  if (pChange.Op = fcoInsert) <> pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: the row of %s %s', [pChange.Id, pChange.Target,
      if pQuery.Eof then 'does not exist' else 'already exists']);
  if pChange.Op = fcoInsert then
  begin
    pQuery.Append;
    pQuery.FieldByName(REPO_COL_HOME_NAME).AsString := pItem.TableName;
  end
  else
    pQuery.Edit;
  WriteColumns(pQuery, pItem);
  pQuery.Post;
end;

procedure ApplyGrid(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TDfmrChangeItem);
begin
  OpenWide(pQuery, SQL_GRID_ROW, [pItem.FormName, pItem.ViewName, pItem.ColumnName]);
  if (pChange.Op = fcoInsert) <> pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: the row of %s %s', [pChange.Id, pChange.Target,
      if pQuery.Eof then 'does not exist' else 'already exists']);
  if pChange.Op = fcoDelete then
  begin
    pQuery.Delete;
    Exit;
  end;
  if pChange.Op = fcoInsert then
  begin
    pQuery.Append;
    pQuery.FieldByName(COL_FORM).AsString := pItem.FormName;
    pQuery.FieldByName(COL_VIEW).AsString := pItem.ViewName;
    pQuery.FieldByName(COL_COLUMN).AsString := pItem.ColumnName;
  end
  else
    pQuery.Edit;
  WriteColumns(pQuery, pItem);
  pQuery.Post;
end;

procedure ApplyRelation(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TDfmrChangeItem);
var
  VPair: TDfmrPair;
  VName: string;
  VI: Integer;
  VRel, VPos, VChild, VParent: TField;
begin
  VName := pItem.Columns[0].Value;
  OpenWide(pQuery, SQL_RELATION_ROW, [VName]);
  if not pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: the row of %s already exists', [pChange.Id, pChange.Target]);
  pQuery.Append;
  for VPair in pItem.Columns do
    if VPair.Name = COL_IS_DEFAULT then
      pQuery.FieldByName(VPair.Name).AsBoolean := SameText(VPair.Value, 'True')
    else
      SetColumn(pQuery, VPair.Name, VPair.Value);
  pQuery.Post;
  pQuery.Close;
  OpenWide(pQuery, SQL_RELATION_COLUMNS, [VName]);
  VRel := pQuery.FieldByName(COL_RELATION);
  VPos := pQuery.FieldByName('POSITION');
  VChild := pQuery.FieldByName('CHILD_COLUMN');
  VParent := pQuery.FieldByName('PARENT_COLUMN');
  for VI := 0 to High(pItem.SubColumns) do
  begin
    pQuery.Append;
    VRel.AsString := VName;
    VPos.AsInteger := VI + 1;
    VChild.AsString := pItem.SubColumns[VI].Name;
    VParent.AsString := pItem.SubColumns[VI].Value;
    pQuery.Post;
  end;
end;

function ItemValue(const pItem: TDfmrChangeItem; const pName: string): string;
var
  VPair: TDfmrPair;
begin
  Result := '';
  for VPair in pItem.Columns do
    if VPair.Name = pName then
      Exit(VPair.Value);
end;

{ A DL_FIELD_INPUTS row; its field row and every relation of its PATH must be in the repository by then. }
procedure ApplyInput(pQuery: TFDQuery; const pChange: TFrChange; const pItem: TDfmrChangeItem);
var
  VPair: TDfmrPair;
  VStep, VTable, VField: string;
begin
  VTable := ItemValue(pItem, COL_TABLE);
  VField := ItemValue(pItem, COL_FIELD);
  OpenWide(pQuery, SQL_FIELD_ROW, [VTable, VField]);
  if pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: %s needs the row DL_FIELDS_INFO %s|%s (select its insert too)',
      [pChange.Id, pChange.Target, VTable, VField]);
  pQuery.Close;
  for VStep in SplitInputPath(ItemValue(pItem, COL_PATH)) do
  begin
    OpenWide(pQuery, SQL_RELATION_ROW, [VStep]);  // loop runs over the few steps of one relation path
    if pQuery.Eof then
      raise ERepoError.CreateFmt('change %d: %s needs the relation %s in DL_RELATIONS (select its insert too)',
        [pChange.Id, pChange.Target, VStep]);
    pQuery.Close;
  end;
  OpenWide(pQuery, SQL_INPUT_ROW, [VTable, VField, ItemValue(pItem, COL_BINDING), ItemValue(pItem, COL_ALIAS)]);
  if (pChange.Op = fcoInsert) <> pQuery.Eof then
    raise ERepoError.CreateFmt('change %d: the row of %s %s', [pChange.Id, pChange.Target,
      if pQuery.Eof then 'does not exist' else 'already exists']);
  if pChange.Op = fcoInsert then
    pQuery.Append
  else
    pQuery.Edit;
  for VPair in pItem.Columns do
    pQuery.FieldByName(VPair.Name).AsString := VPair.Value; // BINDING '' is the default binding, not NULL
  pQuery.Post;
end;

{ Refuses a blocked change and two changes of one value. }
procedure CheckChosen(const pChosen: TArray<TFrChange>);
var
  VChange: TFrChange;
  VSeen: TDictionary<string, Integer>;
begin
  VSeen := TDictionary<string, Integer>.Create;
  try
    for VChange in pChosen do
    begin
      if VChange.Blocked <> '' then
        raise ERepoError.CreateFmt('change %d is blocked: %s', [VChange.Id, VChange.Blocked]);
      if not VSeen.TryAdd(VChange.Target + ' ' + VChange.Prop, VChange.Id) then
        raise ERepoError.CreateFmt('changes %d and %d set the same value (%s %s): select one',
          [VSeen[VChange.Target + ' ' + VChange.Prop], VChange.Id, VChange.Target, VChange.Prop]);
    end;
  finally
    VSeen.Free;
  end;
end;

function ApplyDfmRead(pRepo: TFDConnection; const pPlan: TDfmrPlan; const pChosen: TArray<TFrChange>): TArray<string>;
var
  VChange: TFrChange;
  VQuery: TFDQuery;
begin
  Result := nil;
  CheckChosen(pChosen);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.UpdateOptions.CheckRequired := False; // a NOT NULL column that is not set takes its SQL default
    pRepo.StartTransaction;
    try
      for VChange in pChosen do
      begin
        if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_DATASET_HOMES then
          ApplyHome(VQuery, VChange, pPlan.Items[VChange.Id - 1])
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_DATASET_ORIGINS then
          SaveCacheOrigins(pRepo, pPlan.Items[VChange.Id - 1].TableName, pPlan.Items[VChange.Id - 1].CacheOrigins)
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_RELATIONS then
          ApplyRelation(VQuery, VChange, pPlan.Items[VChange.Id - 1])
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_FIELD_INPUTS then
          ApplyInput(VQuery, VChange, pPlan.Items[VChange.Id - 1])
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_GRID_VIEW_EVENTS then
          ApplyViewEventChange(pRepo, pPlan.Items[VChange.Id - 1].ViewEvent)
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_LAYOUT_EVENTS then
          ApplyLayoutEventChange(pRepo, pPlan.Items[VChange.Id - 1].LayoutEvent)
        else if pPlan.Items[VChange.Id - 1].RowTable = REPO_TABLE_DATASET_EVENTS then
          ApplyDatasetEventChange(pRepo, pPlan.Items[VChange.Id - 1].DatasetEvent)
        else if pPlan.Items[VChange.Id - 1].FormName = '' then
          ApplyField(VQuery, VChange, pPlan.Items[VChange.Id - 1],
            if VChange.Op = fcoAddColumn then NextFieldPosition(pRepo, pPlan.Items[VChange.Id - 1].TableName) else -1)
        else
          ApplyGrid(VQuery, VChange, pPlan.Items[VChange.Id - 1]);
        VQuery.Close;
        Result := Result + [ApplyLogLine(VChange)];
      end;
      pRepo.Commit;
    except
      VQuery.Close;
      pRepo.Rollback;
      raise;
    end;
  finally
    VQuery.Free;
  end;
end;

end.
