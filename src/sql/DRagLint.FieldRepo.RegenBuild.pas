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
  /// <summary>Rows per batch between row source and row sink (spec section 4: 1000 - 5000).</summary>
  RG_BATCH_ROWS = 2000;

type
  /// <summary>Raised when a plan directory, a flag combination or a target is refused (exit 2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.RegenBuild.CsvText (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseBuildLoads (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseSeedCsv (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ReadAscii (DRagLint.FieldRepo.RegenBuild.pas) (+12 more)</para>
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
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas) ?, declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TCsvRowSource.ReadBatch (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuildFb.TFbRowSource.ReadBatch (DRagLint.FieldRepo.RegenBuildFb.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb</para>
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
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), declaration (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <para>Implemented by: TCsvRowSource, TFbRowSource</para>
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
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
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
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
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
    /// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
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
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), declaration (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <para>Implemented by: TFbRowSink</para>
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
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WriteBatch(const pBatch: TRgRowBatch);
    /// <summary>Commits the table.</summary>
    /// <returns>Rows written for the table.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas)</para>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable"/>
    /// <seealso cref="DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CloseTable: Int64;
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
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.SplitIsql, DRagLint.FieldRepo.RegenBuild.SplitTerminated</para>
/// <para>Returns: SplitIsql(pText); SplitTerminated(pText)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.SplitIsql"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.SplitTerminated"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitPlanSql(const pText: string): TArray<string>;  // dl:ok unused-public-symbol@d623 -- REVIEWED 2026-12-02 v165 RG-B: public test seam: tests\fieldrepo\regen\build\RegenBuildTests.dpr (outside the cli project) calls it

/// <summary>Reads a 30-load.json fully (every column and its expression).</summary>
/// <param name="pJson">The file text.</param>
/// <returns>The load entries in file order.</returns>
/// <exception cref="ERgBuildError">The text is not a regen-load 1 document.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.JsonText, TJSONArray, TJSONNumber, TJSONObject</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.JsonText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseBuildLoads(const pJson: string): TArray<TRgLoad>;  // dl:ok unused-public-symbol@5695 -- REVIEWED 2026-12-02 v165 RG-B: public test seam: tests\fieldrepo\regen\build\RegenBuildTests.dpr (outside the cli project) calls it

/// <summary>The columns a load fills from its source: the entries with an expression, in order.</summary>
/// <param name="pLoad">The load entry.</param>
/// <returns>The columns.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.SelectList (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.DryRun (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.RefuseArrays (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TCsvRowSource.OpenTable (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TFbRowSink.OpenTable (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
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
/// <para>Calls: CompareStr, Default, DRagLint.FieldRepo.RegenBuild.ParseBuildLoads, DRagLint.FieldRepo.RegenBuild.ReadAscii, DRagLint.FieldRepo.RegenBuild.ReadPlanJson, DRagLint.FieldRepo.RegenBuild.SplitPlanSql, DRagLint.FieldRepo.RegenPlan.CheckPlanDir, ExpandFileName, ExtractFileName</para>
/// <para>Returns: Default(TRgPlanDir)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseBuildLoads"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ReadAscii"/>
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
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.RunFileEach (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.RunFileInOneTx (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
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
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ConnDatabase, DRagLint.FieldRepo.RegenBuild.ConnValue, ExpandFileName, Format, Pos, SameText</para>
/// <para>Returns: '--target has no Database=&lt;new file&gt;'; Format('--target names %s: regen-build creates a LOCAL file only (1.65); build it here, copy it later', [VKey]); '--target names a server or share (' + VFile + '): regen-build creates a LOCAL file only (1.65)'; '--target needs a full local path with a drive letter: ' + VFile; '--target is the source database: regen-build never writes the source'; ''</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnDatabase"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnValue"/>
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
/// <para>Calls: FormatDateTime</para>
/// <para>Returns: FormatDateTime(JOURNAL_STAMP, pWhen) + ' ' + pWord + (if pDetail = '' then '' else ' ' + pDetail)</para>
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
/// <para>Calls: ExpandFileName</para>
/// <para>Returns: False; VClean.Contains(PLAN_KEY + pHash)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JournalOwnsTarget(const pJournal, pTargetFile, pHash: string): Boolean;

/// <summary>Parses CSV text: the first row is the header; a quoted field may hold the separator, "" and line breaks;
/// an EMPTY UNQUOTED field is NULL, "" is the empty string.</summary>
/// <param name="pText">The CSV text (',' separated).</param>
/// <param name="pHeader">The header names.</param>
/// <returns>The data rows; Null for a NULL field, else a string.</returns>
/// <exception cref="ERgBuildError">A row has another number of fields than the header, or a quote is not closed.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TCsvRowSource.OpenTable (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndField, DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow, Variant, VarIsNull, VarToStr</para>
/// <para>Returns: VRows.ToArray</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 88 lines (full implementation)</para>
/// <para>Mutates: pHeader (out)</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndField"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ParseSeedCsv.EndRow"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseSeedCsv(const pText: string; out pHeader: TArray<string>): TArray<TArray<Variant>>;

/// <summary>One CSV field as ParseSeedCsv reads it back: Null -> empty, anything else quoted with "" doubled; floats and currency in the invariant form, timestamps as 'yyyy-mm-dd hh:nn:ss.zzz'.</summary>
/// <param name="pValue">The value (its string form is written).</param>
/// <returns>The field text.</returns>
/// <exception cref="ERgBuildError">The value is binary or an array (cannot round-trip).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.WriteDropped (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.CsvText, StringReplace, VarIsEmpty, VarIsNull</para>
/// <para>Returns: ''; QUOTE + StringReplace(CsvText(pValue), QUOTE, QUOTE + QUOTE, [rfReplaceAll]) + QUOTE</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.CsvText"/>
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
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.OpenTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSink.WriteBatch, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.CloseTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.OpenTable, DRagLint.FieldRepo.RegenBuild.IRegenRowSource.ReadBatch, Max</para>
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

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Variants,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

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

function ReadAscii(const pDir, pName: string): string;
var
  VPath: string;
begin
  VPath := TPath.Combine(pDir, pName);
  if not TFile.Exists(VPath) then
    raise ERgBuildError.CreateFmt('the plan directory has no %s: %s', [pName, pDir]);
  Result := TEncoding.ASCII.GetString(TFile.ReadAllBytes(VPath));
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
  ReadPlanJson(ReadAscii(Result.Dir, RG_FILE_PLAN), Result);
  Result.Loads := ParseBuildLoads(ReadAscii(Result.Dir, RG_FILE_LOAD));
  for var VName in TDirectory.GetFiles(Result.Dir, '*.sql') do
  begin
    VFile.Name := ExtractFileName(VName);
    VFile.Statements := SplitPlanSql(ReadAscii(Result.Dir, VFile.Name));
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
    Result := VRows.ToArray;
  finally
    VField.Free;
    VRows.Free;
  end;
end;

{ REVFIX-165: the dropped-column CSV is the only copy of the data, so every type is written in one invariant form (never the
  locale's) and a type that cannot round-trip is refused instead of degraded. }
function CsvText(const pValue: Variant): string;
begin
  case VarType(pValue) and varTypeMask of
    varDate:
      Result := FormatDateTime(CSV_TIMESTAMP, VarToDateTime(pValue));
    varSingle, varDouble:
      Result := FloatToStr(Double(pValue), TFormatSettings.Invariant);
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

end.
