unit DRagLint.FieldRepo.RegenBuild;

{ drag-lint 1.65 -- lane RG-B, RG-PUMP (SPEC-db-regeneration sections 4, 5 and errata E5): the pure half of
  `repo regen-build`. It reads a reviewed plan directory back (hash-checked SQL files split into statements, the load
  map, the selected drops), owns the row pump between an IRegenRowSource and an IRegenRowSink (the seam the 1.67 data
  modules replace, NOTES-167 section 5), the target refusals, the journal and the CSV text of seeds and dropped data.
  Nothing here opens a database; DRagLint.FieldRepo.RegenBuildFb executes. }

interface

uses
  System.SysUtils,
  Data.DB,
  DRagLint.FieldRepo.RegenPlan;  // dl:ok uses-global-census@a629 -- REVIEWED 2026-12-03 INT-165: shares the regen-plan file-name constants on purpose (one plan directory layout)

const
  /// <summary>Folder inside the plan directory that receives the data of a selected drop-column (spec 5.3).</summary>
  RG_DIR_DROPPED = 'dropped';
  /// <summary>Journal word: the target file was created by this plan.</summary>
  RG_J_CREATED = 'CREATED';
  /// <summary>Journal word: every build step ran.</summary>
  RG_J_BUILT = 'BUILT';
  /// <summary>Journal word: regen-verify found nothing.</summary>
  RG_J_VERIFIED = 'VERIFIED';
  /// <summary>Journal word: a step or the verify failed; the target is INCOMPLETE.</summary>
  RG_J_FAILED = 'FAILED';
  /// <summary>Journal word: --discard deleted the target.</summary>
  RG_J_DISCARDED = 'DISCARDED';
  /// <summary>Rows per batch between row source and row sink (SPEC-PIPEMOD R5: fixed batches of 1000 rows).</summary>
  RG_BATCH_ROWS = 1000;
  /// <summary>Journal word: a data module was started for the load (SPEC-PIPEMOD 5.2).</summary>
  RG_J_MODULE = 'MODULE';
  /// <summary>Journal word: a table load starts at row 0.</summary>
  RG_J_TABLE_BEGIN = 'TABLE-BEGIN';
  /// <summary>Journal word: one batch is durable in the target (written after the sink acknowledged it).</summary>
  RG_J_BATCH = 'BATCH';
  /// <summary>Journal word: a table load ended with equal counts.</summary>
  RG_J_TABLE_DONE = 'TABLE-DONE';
  /// <summary>Journal word: an interrupted table load continues (from_rows=N) or starts again (restarted).</summary>
  RG_J_RESUMED = 'RESUMED';

type
  /// <summary>Raised when a plan directory, a flag combination or a target is refused (exit 2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenBuild.CsvText (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseBuildLoads (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseSeedCsv (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas) (+16 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgBuildError = class(Exception);

  /// <summary>One SQL file of the plan, split into statements.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgSqlFile = record
    /// <summary>File name inside the plan directory.</summary>
    Name: string;
    /// <summary>The statements, without terminator, in file order.</summary>
    Statements: TArray<string>;
  end;

  /// <summary>A plan directory as regen-build reads it (only after its plan hash checked out).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas) ?, declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuild.PlanStatements (DRagLint.FieldRepo.RegenBuild.pas) ?, DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ReadPlanJson (DRagLint.FieldRepo.RegenBuild.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgPlanDir = record
    /// <summary>The plan directory, expanded.</summary>
    Dir: string;
    /// <summary>The plan hash plan.json records (and the files match).</summary>
    Hash: string;
    /// <summary>True when the plan was made against a source database.</summary>
    HasSource: Boolean;
    /// <summary>The source Database value plan.json names; '' without a source.</summary>
    SourceName: string;
    /// <summary>SHA-256 of the source's schema facts at plan time; '' without a source.</summary>
    SourceFactsHash: string;
    /// <summary>BLOCKED changes in the plan (selected or not).</summary>
    Blocked: Integer;
    /// <summary>Every SQL file of the plan, by name order.</summary>
    SqlFiles: TArray<TRgSqlFile>;
    /// <summary>The load map (30-load.json).</summary>
    Loads: TArray<TRgLoad>;
    /// <summary>'TABLE.COLUMN' of every SELECTED drop-column change: its data goes to dropped\TABLE.COLUMN.csv.</summary>
    DroppedColumns: TArray<string>;
  end;

  /// <summary>A batch of rows moving from a row source to a row sink.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas) ?, declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TFbRowSource.ReadBatch (DRagLint.FieldRepo.RegenBuildFb.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb, DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgRowBatch = record
    /// <summary>The data type of each column (as the source delivers it); the sink binds parameters with it.</summary>
    Types: TArray<TFieldType>;
    /// <summary>Rows; each row holds one Variant per loaded column (Null = SQL NULL).</summary>
    Rows: TArray<TArray<Variant>>;
  end;

  /// <summary>Where the rows of a regeneration come from (errata E5: the 1.67 data modules implement it too).</summary>
  /// <remarks>
  /// One instance serves one build, on one thread. The calls come in the order BeginLoad, then per table
  /// OpenTable, ReadBatch until it returns False, CloseTable; EndLoad last.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), declaration (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.PumpJournaled (DRagLint.FieldRepo.RegenBuildFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb, DRagLint.PipeMod.RegenAdapter</para>
  /// <para>Implemented by: TCsvRowSource, TFbRowSource, TPipeModRowSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IRegenRowSource = interface
    ['{6B0C2F0E-5A3E-4D8B-9C61-0E7B2A9D41C3}']
    /// <summary>Starts the one consistent read of the whole load (Firebird: a read-only SNAPSHOT transaction).</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.EndLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BeginLoad;
    /// <summary>Starts reading one table.</summary>
    /// <param name="pLoad">The load entry; LoadedColumns(pLoad) are the columns to deliver, in that order.</param>
    /// <returns>The number of rows the source holds for the table now (-1 when it cannot tell).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.BeginLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.EndLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OpenTable(const pLoad: TRgLoad): Int64;
    /// <summary>Reads the next rows.</summary>
    /// <param name="pMax">At most this many rows.</param>
    /// <param name="pBatch">Replaced by the rows read (Types set even when no row is left).</param>
    /// <returns>False when no row was left to read.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.BeginLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.EndLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    /// <summary>Ends the table.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.BeginLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.EndLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CloseTable;
    /// <summary>Ends the consistent read.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.LoadViaModules (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.BeginLoad"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EndLoad;
  end;

  /// <summary>Where the rows of a regeneration go (errata E5).</summary>
  /// <remarks>
  /// One instance serves one build, on one thread; per table OpenTable, WriteBatch any number of times,
  /// CloseTable.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), declaration (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.PumpJournaled (DRagLint.FieldRepo.RegenBuildFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb, DRagLint.PipeMod.RegenAdapter</para>
  /// <para>Implemented by: TFbRowSink, TPipeModRowSink</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IRegenRowSink = interface
    ['{0F3E9B47-2C1D-4A6E-8B55-7D2C9E1A6F08}']
    /// <summary>Prepares the insert of one table.</summary>
    /// <param name="pLoad">The load entry (IdentityAlways = the insert needs OVERRIDING SYSTEM VALUE).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure OpenTable(const pLoad: TRgLoad);
    /// <summary>Writes rows.</summary>
    /// <param name="pBatch">The rows, columns in LoadedColumns order.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WriteBatch(const pBatch: TRgRowBatch);
    /// <summary>Commits the table.</summary>
    /// <returns>Rows written for the table.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CloseTable: Int64;
  end;

  /// <summary>One durable batch of a journaled table load: what a BATCH journal line records (SPEC-PIPEMOD 5.2, 3.8).</summary>
  TRgBatchMark = record
    /// <summary>Batch number inside the table, 0-based; -1 = no batch yet.</summary>
    Batch: Integer;
    /// <summary>Rows of this batch.</summary>
    Rows: Integer;
    /// <summary>Rows of the table that are durable in the target, this batch included.</summary>
    RowsTotal: Int64;
    /// <summary>The table chain after this batch (hex); '' when the sink keeps none.</summary>
    Chain: string;
  end;

  /// <summary>What the journal says about one table's load (read back for a resume).</summary>
  TRgTableJournal = record
    /// <summary>True when a TABLE-BEGIN line for the table was journaled.</summary>
    Begun: Boolean;
    /// <summary>True when the table's TABLE-DONE line was journaled after its last TABLE-BEGIN.</summary>
    Done: Boolean;
    /// <summary>source_rows of the last TABLE-BEGIN line (the source count of the interrupted run).</summary>
    SourceRows: Int64;
    /// <summary>The last BATCH line after that TABLE-BEGIN (Batch = -1 when none).</summary>
    Last: TRgBatchMark;
  end;

  /// <summary>A row source that can start a table at a row number (resume, SPEC-PIPEMOD 5.3 / 3.8).</summary>
  /// <remarks>
  /// Same thread and call order rules as IRegenRowSource; OpenTableAt replaces OpenTable.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.RegenAdapter.pas) ?, DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.PipeMod.RegenAdapter</para>
  /// <para>Implemented by: TPipeModRowSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IRegenRowSourceResumable = interface
    ['{8E5D1A3C-7B42-4F6E-9D08-2C6A4B1E3F75}']
    /// <summary>Starts reading one table after its first pSkipRows rows (in the load's OrderBy order).</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <param name="pSkipRows">Rows to skip (0 = the whole table).</param>
    /// <returns>Rows the source holds for the table now (the whole table, not the rest; -1 when unknown).</returns>
    function OpenTableAt(const pLoad: TRgLoad; pSkipRows: Int64): Int64;
  end;

  /// <summary>A row sink whose WriteBatch is durable when it returns (one transaction per batch, SPEC-PIPEMOD R5).</summary>
  /// <remarks>
  /// Same thread and call order rules as IRegenRowSink; OpenTableAt replaces OpenTable.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.RegenAdapter.pas) ?, DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.RestartReason (DRagLint.FieldRepo.RegenBuild.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.PipeMod.RegenAdapter</para>
  /// <para>Implemented by: TPipeModRowSink</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IRegenRowSinkResumable = interface
    ['{3A9F6C21-D84B-4E07-B5A2-6F1C8E0D7B49}']
    /// <summary>Rows the target holds for the table now.</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <returns>The count.</returns>
    function CommittedRows(const pLoad: TRgLoad): Int64;
    /// <summary>Empties the table (job-owned target only).</summary>
    /// <param name="pLoad">The load entry.</param>
    procedure Truncate(const pLoad: TRgLoad);
    /// <summary>Prepares the insert of one table, continuing after a durable batch.</summary>
    /// <param name="pLoad">The load entry.</param>
    /// <param name="pFrom">The last durable batch (Batch = -1, RowsTotal = 0, Chain = '' for a fresh table).</param>
    procedure OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
    /// <summary>The table chain after the last durable batch.</summary>
    /// <returns>Hex; '' when the sink keeps none.</returns>
    function Chain: string;
  end;

/// <summary>Splits the text of a plan SQL file into statements.</summary>
/// <param name="pText">The file text: either ';'-terminated statements (RegenSql.SqlFileText) or an isql script with
/// SET TERM ^ and a line holding only ^ after each statement (RegenProc.ScriptText).</param>
/// <returns>The statements without terminator, trimmed, in order; comment-only lines between statements dropped.</returns>
/// <remarks>
/// Pure. ';' inside '...' strings, "..." identifiers, -- line comments and /* */ comments does not end a
/// statement.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.SplitIsql, DRagLint.FieldRepo.RegenBuild.SplitTerminated, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.ToUpper/0, System.SysUtils.TStringHelper.Trim/0</para>
/// <para>Returns: SplitIsql(pText); SplitTerminated(pText)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.SplitIsql"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.SplitTerminated"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToUpper"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitPlanSql(const pText: string): TArray<string>;

/// <summary>Reads a 30-load.json fully (every column and its expression).</summary>
/// <param name="pJson">The file text.</param>
/// <returns>The load entries in file order.</returns>
/// <exception cref="ERgBuildError">The text is not a regen-load 1 document.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.JsonText, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONNumber.GetAsInt64, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.Create/1, TJSONArray, TJSONNumber, TJSONObject</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.JsonText"/>
/// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
/// <seealso cref="System.JSON.TJSONArray.TEnumerator.GetCurrent"/>
/// <seealso cref="System.JSON.TJSONArray.TEnumerator.MoveNext"/>
/// <seealso cref="System.JSON.TJSONNumber.GetAsInt64"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseBuildLoads(const pJson: string): TArray<TRgLoad>;

/// <summary>The columns a load fills from its source: the entries with an expression, in order.</summary>
/// <param name="pLoad">The load entry.</param>
/// <returns>The columns.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.TableBeginDetail (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.SelectList (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.DryRun (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.RefuseArrays (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TCsvRowSource.OpenTable (DRagLint.FieldRepo.RegenBuildFb.pas) (+3 more)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadedColumns(const pLoad: TRgLoad): TArray<TRgLoadColumn>;

/// <summary>Reads a plan directory for a build.</summary>
/// <param name="pDir">The plan directory regen-plan wrote.</param>
/// <returns>The plan.</returns>
/// <exception cref="ERgBuildError">The directory has no plan, a file is missing, or the files no longer match the plan
/// hash (edited or stale).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Refusal (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.ParseBuildLoads, DRagLint.FieldRepo.RegenBuild.ReadPlanFile, DRagLint.FieldRepo.RegenBuild.ReadPlanJson, DRagLint.FieldRepo.RegenBuild.SplitPlanSql, DRagLint.FieldRepo.RegenPlan.CheckPlanDir, System.Generics.Collections.TArray.Sort/2, System.SysUtils.CompareStr/2, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileName</para>
/// <para>Returns: Default(TRgPlanDir)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseBuildLoads"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ReadPlanFile"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ReadPlanJson"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.SplitPlanSql"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.CheckPlanDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadPlanDir(const pDir: string): TRgPlanDir;

/// <summary>The statements of one plan SQL file.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pName">File name.</param>
/// <returns>Its statements; empty when the file has none or is not in the plan.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.RunFileEach (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.RunFileInOneTx (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Returns: nil; VFile.Statements</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanStatements(const pPlan: TRgPlanDir; const pName: string): TArray<string>;

/// <summary>The Database value of a ';' separated FireDAC connection string.</summary>
/// <param name="pConnection">The connection string.</param>
/// <returns>The value, trimmed; '' when absent.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.TargetRefusal (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.OpenFb (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Refusal (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ConnValue</para>
/// <para>Returns: ConnValue(pConnection, 'Database')</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConnDatabase(const pConnection: string): string;

/// <summary>Why a target connection string is refused for a build; '' when it is usable.</summary>
/// <param name="pTarget">The --target connection string.</param>
/// <param name="pSourceDatabase">The source Database value ('' without a source).</param>
/// <returns>The reason, printable (never a password).</returns>
/// <remarks>
/// Pure. Refused: no Database; a Server, Port or Protocol key or a host prefix (1.65 builds local files
/// only); a relative path; the source file itself. Whether the file exists is checked by the caller.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Refusal (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ConnDatabase, DRagLint.FieldRepo.RegenBuild.ConnValue, Pos, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: '--target has no Database=&lt;new file&gt;'; Format('--target names %s: regen-build creates a LOCAL file only (1.65); build it here, copy it later', [VKey]); '--target names a server or share (' + VFile + '): regen-build creates a LOCAL file only (1.65)'; '--target needs a full local path with a drive letter: ' + VFile; '--target is the source database: regen-build never writes the source'; ''</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnDatabase"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnValue"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TargetRefusal(const pTarget, pSourceDatabase: string): string;

/// <summary>One journal line.</summary>
/// <param name="pWhen">Local time.</param>
/// <param name="pWord">RG_J_* or a step word.</param>
/// <param name="pDetail">Free text (ASCII).</param>
/// <returns>'yyyy-mm-dd hh:nn:ss WORD detail'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Journal (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: System.SysUtils.FormatDateTime/2</para>
/// <para>Returns: FormatDateTime(JOURNAL_STAMP, pWhen) + ' ' + pWord + (if pDetail = '' then '' else ' ' + pDetail)</para>
/// <seealso cref="System.SysUtils.FormatDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JournalLine(pWhen: TDateTime; const pWord, pDetail: string): string;

/// <summary>True when the journal says this plan created this target and nothing discarded it since.</summary>
/// <param name="pJournal">journal.txt text.</param>
/// <param name="pTargetFile">The target file (compared case-insensitively, expanded).</param>
/// <param name="pHash">The plan hash.</param>
/// <returns>True when --discard may delete the file: created by this plan, not discarded, and not BUILT-and-verified (a BUILT line with no FAILED line after it marks a live database).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.ToUpper/0, System.SysUtils.TStringHelper.TrimRight/1</para>
/// <para>Returns: False; VClean.Contains(PLAN_KEY + pHash)</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToUpper"/>
/// <seealso cref="System.SysUtils.TStringHelper.TrimRight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JournalOwnsTarget(const pJournal, pTargetFile, pHash: string): Boolean;

/// <summary>Parses CSV text: the first row is the header; a quoted field may hold the separator, "" and line breaks;
/// an EMPTY UNQUOTED field is NULL, "" is the empty string. In a ONE-column file an empty line after the header is a
/// NULL row, except blank lines at the very end, which are ignored (a trailing NULL row cannot be told from a stray
/// newline).</summary>
/// <param name="pText">The CSV text (',' separated).</param>
/// <param name="pHeader">The header names.</param>
/// <returns>The data rows; Null for a NULL field, else a string.</returns>
/// <exception cref="ERgBuildError">A row has another number of fields than the header, or a quote is not closed.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.ReadSeedCsv (DRagLint.FieldRepo.RegenBuild.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndField, DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.Last, System.Generics.Collections.TList.ToArray, System.SysUtils.Exception.Create/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.Variants.VarIsNull, Variant, VarToStr</para>
/// <para>Returns: VRows.ToArray</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 95 lines (full implementation)</para>
/// <para>Mutates: pHeader (out)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndField"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Delete"/>
/// <seealso cref="System.Generics.Collections.TList.Last"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseSeedCsv(const pText: string; out pHeader: TArray<string>): TArray<TArray<Variant>>;

/// <summary>ParseSeedCsv of a seed file the user may have edited: UTF-8, else Windows-1252.</summary>
/// <param name="pFile">The CSV file.</param>
/// <param name="pHeader">The first row.</param>
/// <returns>The rows.</returns>
/// <exception cref="ERgBuildError">As ParseSeedCsv.</exception>
function ReadSeedCsv(const pFile: string; out pHeader: TArray<string>): TArray<TArray<Variant>>;

/// <summary>One CSV field as ParseSeedCsv reads it back: Null -> empty, anything else quoted with "" doubled; floats and currency in the invariant form, timestamps as 'yyyy-mm-dd hh:nn:ss.zzz'.</summary>
/// <param name="pValue">The value (its string form is written).</param>
/// <returns>The field text.</returns>
/// <exception cref="ERgBuildError">The value is binary or an array (cannot round-trip).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.WriteDropped (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.CsvText, System.SysUtils.StringReplace, System.Variants.VarIsEmpty, System.Variants.VarIsNull</para>
/// <para>Returns: ''; QUOTE + StringReplace(CsvText(pValue), QUOTE, QUOTE + QUOTE, [rfReplaceAll]) + QUOTE</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.CsvText"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <seealso cref="System.Variants.VarIsEmpty"/>
/// <seealso cref="System.Variants.VarIsNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CsvField(const pValue: Variant): string;

/// <summary>Moves one table's rows from a source to a sink in batches.</summary>
/// <param name="pSource">The row source; OpenTable / ReadBatch / CloseTable are called here.</param>
/// <param name="pSink">The row sink; OpenTable / WriteBatch / CloseTable are called here.</param>
/// <param name="pLoad">The load entry.</param>
/// <param name="pBatchRows">Rows per batch (at least 1).</param>
/// <param name="pSourceRows">The source's row count as OpenTable reported it.</param>
/// <returns>Rows the sink wrote.</returns>
/// <remarks>
/// The sink is not closed when the source raises; the caller's error path rolls back.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTableJournaled (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch, System.Math.Max/2</para>
/// <para>Returns: pSink.CloseTable</para>
/// <para>Mutates: pSourceRows (out)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PumpTable(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad; pBatchRows: Integer;
  out pSourceRows: Int64): Int64;

/// <summary>PumpTable with a journal line per durable batch, and the resume of an interrupted table (SPEC-PIPEMOD 3.8).</summary>
/// <param name="pSource">The row source; resumable (IRegenRowSourceResumable) for the journaled path.</param>
/// <param name="pSink">The row sink; resumable (IRegenRowSinkResumable) for the journaled path.</param>
/// <param name="pLoad">The load entry.</param>
/// <param name="pBatchRows">Rows per batch (at least 1).</param>
/// <param name="pJournal">Receives (word, detail) journal lines: TABLE-BEGIN, BATCH after each WriteBatch returned,
/// TABLE-DONE, RESUMED; it must make the line durable before it returns. Not nil.</param>
/// <param name="pResume">The table's journal state of an interrupted run (JournalTableState); Default = a fresh load.</param>
/// <param name="pSourceRows">The source's row count for the table (the whole table).</param>
/// <returns>Rows of the table the target holds at the end (a resumed table counts its earlier batches).</returns>
/// <exception cref="ERgBuildError">A resume was asked but source or sink is not resumable; or the source's count differs
/// from the interrupted run's ("source changed since the interrupted run").</exception>
/// <remarks>
/// Without both resumable interfaces it is PumpTable plus a TABLE-BEGIN line saying "resumable=no". A resume
/// continues mid-table only for a table with OrderBy whose target count equals the journal's rows_total; otherwise the
/// sink's table is truncated and loaded again from row 0 (RESUMED ... restarted). The sink is not closed when a call
/// raises; the caller's error path rolls back.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.PumpJournaled (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch, DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.Chain, DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.OpenTableAt, DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.Truncate, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch, DRagLint.FieldRepo.RegenBuild.IRegenRowSourceResumable.OpenTableAt, DRagLint.FieldRepo.RegenBuild.PumpTable (+7 more)</para>
/// <para>Returns: PumpTable(pSource, pSink, pLoad, pBatchRows, pSourceRows); VStart + pSink.CloseTable</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 65 lines (full implementation)</para>
/// <para>Mutates: pSourceRows (out)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.Chain"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.OpenTableAt"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSinkResumable.Truncate"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PumpTableJournaled(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad;
  pBatchRows: Integer; const pJournal: TProc<string, string>; const pResume: TRgTableJournal; out pSourceRows: Int64): Int64;

/// <summary>Reads one table's load state back from journal text (SPEC-PIPEMOD 5.2 lines).</summary>
/// <param name="pJournal">journal.txt text.</param>
/// <param name="pTable">The table (exact name).</param>
/// <returns>Begun / Done / the source count of the last TABLE-BEGIN / the last BATCH after it (Last.Batch = -1 none).</returns>
/// <remarks>
/// Pure. A TABLE-BEGIN starts the table again (row 0): it resets Done and Last. A RESUMED line changes nothing.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.JournalValue, System.SysUtils.StrToInt64Def, System.SysUtils.StrToIntDef, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.TrimRight/1</para>
/// <para>Returns: Default(TRgTableJournal)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.JournalValue"/>
/// <seealso cref="System.SysUtils.StrToInt64Def"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.TrimRight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JournalTableState(const pJournal, pTable: string): TRgTableJournal;  // dl:ok unused-public-symbol@8c5f -- REVIEWED 2026-12-05 v167 PIPEMOD-FB: the resume reader of SPEC-PIPEMOD 3.8; RegenBuildTests J2-J9 call it (outside the cli project); regen-build --resume (1.68) is its production caller

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Core.OutputEncoding,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Variants,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.CsvText;

const
  CRLF = #13#10;
  SET_TERM = 'SET TERM';
  ISQL_TERM = '^';
  LOAD_FORMAT = 'drag-lint regen-load 1';
  KIND_DROP_COLUMN = 'drop-column';
  ID_SEP = ':';
  QUOTE = '"';
  CSV_SEP = ',';
  CSV_TIMESTAMP = 'yyyy-mm-dd hh:nn:ss.zzz';
  JOURNAL_STAMP = 'yyyy-mm-dd hh:nn:ss';
  TARGET_KEY = 'target=';
  PLAN_KEY = 'plan=';
  HOST_MIN = 2; { 'C:' is a drive, 'host:' is a server }
  REFUSED_KEYS: array[0..2] of string = ('Server', 'Port', 'Protocol');
  { the keys of the SPEC-PIPEMOD 5.2 journal lines (one word each: 'key=value') }
  J_TABLE = 'table=';
  J_SOURCE_ROWS = 'source_rows=';
  J_COLUMNS = 'columns=';
  J_ORDER_BY = 'order_by=';
  J_BATCH_NO = 'batch=';
  J_ROWS = 'rows=';
  J_ROWS_TOTAL = 'rows_total=';
  J_BATCHES = 'batches=';
  J_CHAIN = 'chain=';
  J_FROM_ROWS = 'from_rows=';
  J_RESTARTED = 'restarted';
  J_RESUMABLE_NO = 'resumable=no';
  J_NONE = '-';

{ ---- SQL files ------------------------------------------------------------------------------------------------------ }

function SplitIsql(const pText: string): TArray<string>;
var
  VLine, VCurrent: string;
begin
  Result := nil;
  VCurrent := '';
  for VLine in pText.Split([#10]) do
  begin
    var VClean := VLine.TrimRight([#13]);
    if VClean.Trim = ISQL_TERM then
    begin
      if VCurrent.Trim <> '' then
        Result := Result + [VCurrent.Trim];
      VCurrent := '';
    end
    else if (VCurrent = '') and (VClean.Trim.StartsWith('--') or VClean.Trim.ToUpper.StartsWith(SET_TERM)
      or (VClean.Trim = '')) then
      Continue
    else
      VCurrent := VCurrent + VClean + CRLF;
  end;
end;

function SplitTerminated(const pText: string): TArray<string>;
var
  VBuilder: TStringBuilder;
  i: Integer;
  VChar: Char;
  VQuote: Char;

  procedure Flush;
  begin
    var VStatement := VBuilder.ToString.Trim;
    if VStatement <> '' then
      Result := Result + [VStatement];
    VBuilder.Clear;
  end;

  procedure SkipLineComment;
  begin
    while (i <= Length(pText)) and (pText[i] <> #10) do
      Inc(i);
  end;

begin
  Result := nil;
  VBuilder := TStringBuilder.Create;
  try
    VQuote := #0;
    i := 1;
    while i <= Length(pText) do
    begin
      VChar := pText[i];
      if VQuote <> #0 then
      begin
        VBuilder.Append(VChar);
        if VChar = VQuote then
          VQuote := #0;
      end
      else if (VChar = '-') and (i < Length(pText)) and (pText[i + 1] = '-') then
      begin
        { a comment before a statement is dropped; inside one it is kept (it may be part of a source text) }
        if VBuilder.ToString.Trim = '' then
        begin
          SkipLineComment;
          VBuilder.Clear;
          Continue;
        end;
        var VStart := i;
        SkipLineComment;
        VBuilder.Append(Copy(pText, VStart, i - VStart));
        Continue;
      end
      else if (VChar = '/') and (i < Length(pText)) and (pText[i + 1] = '*') then
      begin
        var VEnd := Pos('*/', pText, i + 2);
        if VEnd = 0 then
          VEnd := Length(pText) - 1;
        VBuilder.Append(Copy(pText, i, VEnd + 2 - i));
        i := VEnd + 2;
        Continue;
      end
      else if (VChar = '''') or (VChar = QUOTE) then
      begin
        VQuote := VChar;
        VBuilder.Append(VChar);
      end
      else if VChar = ';' then
        Flush
      else
        VBuilder.Append(VChar);
      Inc(i);
    end;
    Flush;
  finally
    VBuilder.Free;
  end;
end;

function SplitPlanSql(const pText: string): TArray<string>;
begin
  for var VLine in pText.Split([#10]) do
    if VLine.Trim.ToUpper.StartsWith(SET_TERM + ' ' + ISQL_TERM) then
      Exit(SplitIsql(pText));
  Result := SplitTerminated(pText);
end;

{ ---- load map / plan.json ------------------------------------------------------------------------------------------ }

function JsonText(pValue: TJSONValue): string;
begin
  Result := if (pValue = nil) or (pValue is TJSONNull) then '' else pValue.Value;
end;

function ParseBuildLoads(const pJson: string): TArray<TRgLoad>;
var
  VRoot: TJSONValue;
  VLoad: TRgLoad;
  VColumn: TRgLoadColumn;
begin
  Result := nil;
  VRoot := TJSONObject.ParseJSONValue(pJson);
  try
    if (VRoot is not TJSONObject) or (JsonText(TJSONObject(VRoot).Values['format']) <> LOAD_FORMAT)
      or (TJSONObject(VRoot).Values['tables'] is not TJSONArray) then
      raise ERgBuildError.Create('30-load.json is not a "' + LOAD_FORMAT + '" document');
    for var VItem in TJSONArray(TJSONObject(VRoot).Values['tables']) do
    begin
      var VObject := VItem as TJSONObject;
      VLoad := Default(TRgLoad);
      VLoad.Table := JsonText(VObject.Values['table']);
      VLoad.From := JsonText(VObject.Values['from']);
      var VRows := VObject.Values['expected_rows'];
      VLoad.ExpectedRows := if VRows is TJSONNumber then TJSONNumber(VRows).AsInt64 else -1;
      VLoad.IdentityAlways := VObject.Values['identity_always'] is TJSONTrue;
      for var VKey in VObject.Values['order_by'] as TJSONArray do
        VLoad.OrderBy := VLoad.OrderBy + [VKey.Value];
      for var VCol in VObject.Values['columns'] as TJSONArray do
      begin
        VColumn.Name := JsonText(TJSONObject(VCol).Values['name']);
        VColumn.Expression := JsonText(TJSONObject(VCol).Values['expr']);
        VLoad.Columns := VLoad.Columns + [VColumn];
      end;
      Result := Result + [VLoad];
    end;
  finally
    VRoot.Free;
  end;
end;

function LoadedColumns(const pLoad: TRgLoad): TArray<TRgLoadColumn>;
begin
  Result := nil;
  for var VColumn in pLoad.Columns do
    if VColumn.Expression <> '' then
      Result := Result + [VColumn];
end;

function ReadPlanFile(const pDir, pName: string): string;
var
  VPath: string;
begin
  VPath := TPath.Combine(pDir, pName);
  if not TFile.Exists(VPath) then
    raise ERgBuildError.CreateFmt('the plan directory has no %s: %s', [pName, pDir]);
  Result := TextOfScript(TFile.ReadAllBytes(VPath));
end;

procedure ReadPlanJson(const pText: string; var pPlan: TRgPlanDir);
var
  VRoot: TJSONValue;
begin
  VRoot := TJSONObject.ParseJSONValue(pText);
  try
    if VRoot is not TJSONObject then
      raise ERgBuildError.Create('plan.json is not a JSON object');
    var VObject := TJSONObject(VRoot);
    pPlan.SourceName := JsonText(VObject.Values['source']);
    pPlan.HasSource := pPlan.SourceName <> '';
    pPlan.SourceFactsHash := JsonText(VObject.Values['source_facts_hash']);
    var VBlocked := VObject.Values['blocked'];
    pPlan.Blocked := if VBlocked is TJSONNumber then TJSONNumber(VBlocked).AsInt else 0;
    if VObject.Values['changes'] is TJSONArray then
      for var VItem in TJSONArray(VObject.Values['changes']) do
      begin
        var VChange := VItem as TJSONObject;
        var VId := JsonText(VChange.Values['id']);
        if (JsonText(VChange.Values['kind']) = KIND_DROP_COLUMN) and (VChange.Values['selected'] is TJSONTrue) then
          pPlan.DroppedColumns := pPlan.DroppedColumns + [Copy(VId, Pos(ID_SEP, VId) + 1, MaxInt)];
      end;
  finally
    VRoot.Free;
  end;
end;

function ReadPlanDir(const pDir: string): TRgPlanDir;
var
  VHash: string;
  VFile: TRgSqlFile;
begin
  Result := Default(TRgPlanDir);
  Result.Dir := ExpandFileName(pDir);
  if not TFile.Exists(TPath.Combine(Result.Dir, RG_FILE_PLAN)) then
    raise ERgBuildError.CreateFmt('no plan in %s (write one with repo regen-plan --output)', [Result.Dir]);
  if not CheckPlanDir(Result.Dir, VHash) then
    raise ERgBuildError.CreateFmt('the plan directory %s does not match its plan hash %s: a file was edited or is ' +
      'missing; write the plan again and review it', [Result.Dir, VHash]);
  Result.Hash := VHash;
  ReadPlanJson(ReadPlanFile(Result.Dir, RG_FILE_PLAN), Result);
  Result.Loads := ParseBuildLoads(ReadPlanFile(Result.Dir, RG_FILE_LOAD));
  for var VName in TDirectory.GetFiles(Result.Dir, '*.sql') do
  begin
    VFile.Name := ExtractFileName(VName);
    VFile.Statements := SplitPlanSql(ReadPlanFile(Result.Dir, VFile.Name));
    Result.SqlFiles := Result.SqlFiles + [VFile];
  end;
  TArray.Sort<TRgSqlFile>(Result.SqlFiles, TComparer<TRgSqlFile>.Construct(
    function(const pLeft, pRight: TRgSqlFile): Integer
    begin
      Result := CompareStr(pLeft.Name, pRight.Name);
    end));
end;

function PlanStatements(const pPlan: TRgPlanDir; const pName: string): TArray<string>;
begin
  Result := nil;
  for var VFile in pPlan.SqlFiles do
    if VFile.Name = pName then
      Exit(VFile.Statements);
end;

{ ---- target refusals ------------------------------------------------------------------------------------------------- }

function ConnValue(const pConnection, pKey: string): string;
begin
  Result := '';
  for var VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if SameText(Trim(Copy(VPair, 1, Pos('=', VPair + '=') - 1)), pKey) then
      Result := Trim(Copy(VPair, Pos('=', VPair) + 1, MaxInt));
end;

function ConnDatabase(const pConnection: string): string;
begin
  Result := ConnValue(pConnection, 'Database');
end;

function TargetRefusal(const pTarget, pSourceDatabase: string): string;
var
  VFile: string;
begin
  VFile := ConnDatabase(pTarget);
  if VFile = '' then
    Exit('--target has no Database=<new file>');
  for var VKey in REFUSED_KEYS do
    if ConnValue(pTarget, VKey) <> '' then
      Exit(Format('--target names %s: regen-build creates a LOCAL file only (1.65); build it here, copy it later', [VKey]));
  if (Pos(':', VFile) > HOST_MIN) or VFile.StartsWith('\\') then
    Exit('--target names a server or share (' + VFile + '): regen-build creates a LOCAL file only (1.65)');
  if not TPath.IsPathRooted(VFile) or (Pos(':', VFile) <> HOST_MIN) then
    Exit('--target needs a full local path with a drive letter: ' + VFile);
  if (pSourceDatabase <> '') and SameText(ExpandFileName(VFile), ExpandFileName(pSourceDatabase)) then
    Exit('--target is the source database: regen-build never writes the source');
  Result := '';
end;

{ ---- journal --------------------------------------------------------------------------------------------------------- }

function JournalLine(pWhen: TDateTime; const pWord, pDetail: string): string;
begin
  Result := FormatDateTime(JOURNAL_STAMP, pWhen) + ' ' + pWord + (if pDetail = '' then '' else ' ' + pDetail);
end;

function JournalOwnsTarget(const pJournal, pTargetFile, pHash: string): Boolean;
var
  VTarget: string;
  VBuilt: Boolean;
begin
  Result := False;
  VBuilt := False;
  VTarget := ExpandFileName(pTargetFile);
  for var VLine in pJournal.Split([#10]) do
  begin
    var VClean := VLine.TrimRight([#13]) + ' ';
    { a FAILED line (verify found differences) carries no target= key; it makes a BUILT target discardable again }
    if VClean.Contains(' ' + RG_J_FAILED + ' ') then
    begin
      VBuilt := False;
      Continue;
    end;
    if not VClean.ToUpper.Contains((TARGET_KEY + VTarget + ' ').ToUpper) then
      Continue;
    if VClean.Contains(' ' + RG_J_CREATED + ' ') then
    begin
      Result := VClean.Contains(PLAN_KEY + pHash);
      VBuilt := False;
    end
    else if VClean.Contains(' ' + RG_J_DISCARDED + ' ') then
      Result := False
    else if VClean.Contains(' ' + RG_J_BUILT + ' ') then
      VBuilt := True;
  end;
  { REVFIX-165: a BUILT target that never failed verification is a live database -- never deletable by --discard }
  if VBuilt then
    Result := False;
end;

{ ---- CSV ------------------------------------------------------------------------------------------------------------- }

function ReadSeedCsv(const pFile: string; out pHeader: TArray<string>): TArray<TArray<Variant>>;
begin
  Result := ParseSeedCsv(TSourceFile.ReadUserText(pFile), pHeader);
end;

function ParseSeedCsv(const pText: string; out pHeader: TArray<string>): TArray<TArray<Variant>>;
var
  VRows: TList<TArray<Variant>>;
  VRow: TArray<Variant>;
  VField: TStringBuilder;
  VQuoted, VInQuote, VAny: Boolean;
  i: Integer;

  procedure EndField;
  begin
    VRow := VRow + [if VQuoted or (VField.Length > 0) then Variant(VField.ToString) else Null];
    VField.Clear;
    VQuoted := False;
  end;

  procedure EndRow;
  begin
    EndField;
    { a one-column file writes a NULL as an empty line (CsvField): after the header that is a row, not a blank line }
    if (Length(VRow) = 1) and VarIsNull(VRow[0]) and ((pHeader = nil) or (Length(pHeader) <> 1)) then
    begin
      VRow := nil; { a blank line }
      Exit;
    end;
    if pHeader = nil then
    begin
      for var VName in VRow do
        pHeader := pHeader + [VarToStr(VName)];
    end
    else if Length(VRow) <> Length(pHeader) then
      raise ERgBuildError.CreateFmt('CSV row %d has %d field(s), the header %d', [VRows.Count + 1, Length(VRow),
        Length(pHeader)])
    else
      VRows.Add(VRow);
    VRow := nil;
  end;

begin
  pHeader := nil;
  VRows := TList<TArray<Variant>>.Create;
  VField := TStringBuilder.Create;
  try
    VRow := nil;
    VQuoted := False;
    VInQuote := False;
    VAny := False;
    i := 1;
    while i <= Length(pText) do
    begin
      var VChar := pText[i];
      VAny := True;
      if VInQuote then
      begin
        if (VChar = QUOTE) and (i < Length(pText)) and (pText[i + 1] = QUOTE) then
        begin
          VField.Append(QUOTE);
          Inc(i);
        end
        else if VChar = QUOTE then
          VInQuote := False
        else
          VField.Append(VChar);
      end
      else if VChar = QUOTE then
      begin
        VInQuote := True;
        VQuoted := True;
      end
      else if VChar = CSV_SEP then
        EndField
      else if VChar = #10 then
      begin
        EndRow;
        VAny := False;
      end
      else if VChar <> #13 then
        VField.Append(VChar);
      Inc(i);
    end;
    if VInQuote then
      raise ERgBuildError.Create('CSV: a quoted field is not closed');
    if VAny then
      EndRow;
    { a one-column file: blank lines at the END are stray (an editor's extra newline), not NULL rows -- a NOT NULL key
      column would otherwise load null; an interior blank line stays a NULL row }
    if Length(pHeader) = 1 then
    begin
      while (VRows.Count > 0) and VarIsNull(VRows.Last[0]) do
        VRows.Delete(VRows.Count - 1);
    end;
    Result := VRows.ToArray;
  finally
    VField.Free;
    VRows.Free;
  end;
end;

{ REVFIX-165: the dropped-column CSV is the only copy of the data, so every type is written in one invariant form (never the
  locale's) and a type that cannot round-trip is refused instead of degraded. }
{ 1.67 PIPEMOD-FB: a float in the data-module CSV dialect (DRagLint.PipeMod.CsvText): the shortest decimal that reads
  back to the same bits, else the lossless C99 hex form (the RTL's own float text is not correctly rounded). 15
  significant digits alone lost bits: 0.1 + 0.2 came back as 0.3, MaxDouble did not read back at all. }
function RoundTripFloat(const pValue: Variant): string;
var
  VColumn: TPipeModColumn;
begin
  VColumn := Default(TPipeModColumn);
  VColumn.Wire := if VarType(pValue) and varTypeMask = varSingle then pwF32 else pwF64;
  Result := PmCsvFieldOf(VColumn, TPipeModValue.OfFloat(Double(pValue))).Text;
end;

function CsvText(const pValue: Variant): string;
begin
  case VarType(pValue) and varTypeMask of
    varDate:
      Result := FormatDateTime(CSV_TIMESTAMP, VarToDateTime(pValue));
    varSingle, varDouble:
      Result := RoundTripFloat(pValue);
    varCurrency:
      Result := CurrToStr(Currency(pValue), TFormatSettings.Invariant);
  else
    if VarIsArray(pValue) then
      raise ERgBuildError.Create('CSV: a binary / array value cannot be written to the dropped-column backup without loss');
    Result := VarToStr(pValue);
  end;
end;

function CsvField(const pValue: Variant): string;
begin
  if VarIsNull(pValue) or VarIsEmpty(pValue) then
    Exit('');
  Result := QUOTE + StringReplace(CsvText(pValue), QUOTE, QUOTE + QUOTE, [rfReplaceAll]) + QUOTE;
end;

{ ---- the pump -------------------------------------------------------------------------------------------------------- }

function PumpTable(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad; pBatchRows: Integer;
  out pSourceRows: Int64): Int64;
var
  VBatch: TRgRowBatch;
begin
  pSourceRows := pSource.OpenTable(pLoad);
  try
    pSink.OpenTable(pLoad);
    VBatch := Default(TRgRowBatch);
    while pSource.ReadBatch(Max(1, pBatchRows), VBatch) do
      if Length(VBatch.Rows) > 0 then
        pSink.WriteBatch(VBatch);
    Result := pSink.CloseTable;
  finally
    pSource.CloseTable;
  end;
end;

function TableBeginDetail(const pLoad: TRgLoad; pSourceRows: Int64; const pExtra: string): string;
begin
  Result := Format('%s%s %s%d %s%d %s%s', [J_TABLE, pLoad.Table, J_SOURCE_ROWS, pSourceRows, J_COLUMNS,
    Length(LoadedColumns(pLoad)), J_ORDER_BY, if pLoad.OrderBy = nil then J_NONE else string.Join(',', pLoad.OrderBy)]) + pExtra;
end;

{ SPEC-PIPEMOD 3.8 steps 2-4: whether the interrupted table goes on mid-table; '' = yes, else why it starts again }
function RestartReason(const pSink: IRegenRowSinkResumable; const pLoad: TRgLoad; const pResume: TRgTableJournal): string;
var
  VHeld: Int64;
begin
  if pLoad.OrderBy = nil then
    Exit('the table has no key (no deterministic order)');
  VHeld := pSink.CommittedRows(pLoad);
  Result := if VHeld = pResume.Last.RowsTotal then '' else Format('the target holds %d row(s), the journal %d', [VHeld,
    pResume.Last.RowsTotal]);
end;

function PumpTableJournaled(const pSource: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad;
  pBatchRows: Integer; const pJournal: TProc<string, string>; const pResume: TRgTableJournal; out pSourceRows: Int64): Int64;
var
  VSource: IRegenRowSourceResumable;
  VSink: IRegenRowSinkResumable;
  VMark: TRgBatchMark;
  VBatch: TRgRowBatch;
  VReason: string;
  VResume: Boolean;
  VStart: Int64;
begin
  VResume := pResume.Begun and not pResume.Done;
  if not (Supports(pSource, IRegenRowSourceResumable, VSource) and Supports(pSink, IRegenRowSinkResumable, VSink)) then
  begin
    if VResume then
      raise ERgBuildError.CreateFmt('%s: the row source or sink is not resumable -- discard the target and build again',
        [pLoad.Table]);
    pJournal(RG_J_TABLE_BEGIN, TableBeginDetail(pLoad, -1, ' ' + J_RESUMABLE_NO));
    Exit(PumpTable(pSource, pSink, pLoad, pBatchRows, pSourceRows));
  end;
  VMark := Default(TRgBatchMark);
  VMark.Batch := -1;
  VReason := '';
  if VResume then
  begin
    VReason := RestartReason(VSink, pLoad, pResume);
    if VReason = '' then
      VMark := pResume.Last;
  end;
  pSourceRows := VSource.OpenTableAt(pLoad, VMark.RowsTotal);
  try
    if VResume and (pSourceRows <> pResume.SourceRows) then
      raise ERgBuildError.CreateFmt('%s: source changed since the interrupted run (%d row(s), then %d) -- discard the ' +
        'target and build again', [pLoad.Table, pSourceRows, pResume.SourceRows]);
    if VResume and (VReason <> '') then
    begin
      VSink.Truncate(pLoad);
      pJournal(RG_J_RESUMED, J_TABLE + pLoad.Table + ' ' + J_RESTARTED + ' reason=' + VReason);
    end
    else if VResume then
      pJournal(RG_J_RESUMED, Format('%s%s %s%d', [J_TABLE, pLoad.Table, J_FROM_ROWS, VMark.RowsTotal]));
    if VMark.Batch < 0 then
      pJournal(RG_J_TABLE_BEGIN, TableBeginDetail(pLoad, pSourceRows, ''));
    VSink.OpenTableAt(pLoad, VMark);
    VStart := VMark.RowsTotal;
    VBatch := Default(TRgRowBatch);
    while pSource.ReadBatch(Max(1, pBatchRows), VBatch) do
      if Length(VBatch.Rows) > 0 then
      begin
        pSink.WriteBatch(VBatch);
        Inc(VMark.Batch);
        VMark.Rows := Length(VBatch.Rows);
        Inc(VMark.RowsTotal, VMark.Rows);
        VMark.Chain := VSink.Chain;
        pJournal(RG_J_BATCH, Format('%s%s %s%d %s%d %s%d %s%s', [J_TABLE, pLoad.Table, J_BATCH_NO, VMark.Batch, J_ROWS,
          VMark.Rows, J_ROWS_TOTAL, VMark.RowsTotal, J_CHAIN, if VMark.Chain = '' then J_NONE else VMark.Chain]));
      end;
    { the sink's own count of this session, on top of what the earlier run made durable }
    Result := VStart + pSink.CloseTable;
    if Result = pSourceRows then
      pJournal(RG_J_TABLE_DONE, Format('%s%s %s%d %s%d %s%s', [J_TABLE, pLoad.Table, J_ROWS, Result, J_BATCHES,
        VMark.Batch + 1, J_CHAIN, if VMark.Chain = '' then J_NONE else VMark.Chain]));
  finally
    pSource.CloseTable;
  end;
end;

{ the value of 'key=' among the words of a journal line; '' when absent }
function JournalValue(const pWords: TArray<string>; const pKey: string): string;
begin
  Result := '';
  for var VWord in pWords do
    if VWord.StartsWith(pKey) then
      Exit(Copy(VWord, Length(pKey) + 1, MaxInt));
end;

function JournalTableState(const pJournal, pTable: string): TRgTableJournal;
const
  WORD_AT = 2; { 'yyyy-mm-dd hh:nn:ss WORD ...': the third word }
begin
  Result := Default(TRgTableJournal);
  Result.Last.Batch := -1;
  for var VLine in pJournal.Split([#10]) do
  begin
    var VWords := VLine.TrimRight([#13]).Split([' ']);
    if (Length(VWords) <= WORD_AT) or (JournalValue(VWords, J_TABLE) <> pTable) then
      Continue;
    var VWord := VWords[WORD_AT];
    if VWord = RG_J_TABLE_BEGIN then
    begin
      Result.Begun := True;
      Result.Done := False;
      Result.SourceRows := StrToInt64Def(JournalValue(VWords, J_SOURCE_ROWS), -1);
      Result.Last := Default(TRgBatchMark);
      Result.Last.Batch := -1;
    end
    else if VWord = RG_J_BATCH then
    begin
      Result.Last.Batch := StrToIntDef(JournalValue(VWords, J_BATCH_NO), -1);
      Result.Last.Rows := StrToIntDef(JournalValue(VWords, J_ROWS), 0);
      Result.Last.RowsTotal := StrToInt64Def(JournalValue(VWords, J_ROWS_TOTAL), 0);
      Result.Last.Chain := JournalValue(VWords, J_CHAIN);
      if Result.Last.Chain = J_NONE then
        Result.Last.Chain := '';
    end
    else if VWord = RG_J_TABLE_DONE then
      Result.Done := True;
  end;
end;

end.
