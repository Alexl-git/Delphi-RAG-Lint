unit DRagLint.FieldRepo.RegenPlan;

{ drag-lint 1.64 -- lane RG-A, RG-PLAN (SPEC-db-regeneration sections 2, 3, 4, 5.2 - 5.4): the regeneration planner.
  Pure: the repository's schema model (authority for tables, columns, types, keys, indices, sequences) and, when a
  source database is given, its schema model, row counts and procedural extract go in; the plan comes out -- the
  change list with BLOCKED data-loss changes, the TARGET schema model, the load map and the plan directory files
  with their plan hash. Nothing here touches a database; regen-build (RG-PUMP, 1.65) executes a plan. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.NoneRecord,
  DRagLint.FieldRepo.RegenProc;

const
  /// <summary>The plan manifest; it carries the plan hash of every other file.</summary>
  RG_FILE_PLAN = 'plan.json';
  /// <summary>The canonical schema facts of the target, one per line (what regen-verify compares against).</summary>
  RG_FILE_FACTS = 'schema.facts';
  /// <summary>The load map (spec section 3).</summary>
  RG_FILE_LOAD = '30-load.json';
  /// <summary>The human summary (spec section 3).</summary>
  RG_FILE_REPORT = 'report.txt';
  /// <summary>2.9: the INSERTs of the none records, run after the load; written only when the repository has some.</summary>
  RG_FILE_NONE = '35-none-records.sql';
  /// <summary>Written by regen-build into the plan directory; its presence means a build started from the plan.</summary>
  RG_FILE_JOURNAL = 'journal.txt';
  /// <summary>Load source of a table read from the source database.</summary>
  RG_FROM_SOURCE = 'source';
  /// <summary>Load source of a table read from its seed CSV.</summary>
  RG_FROM_SEED = 'seed';
  /// <summary>A table that starts empty.</summary>
  RG_FROM_EMPTY = 'empty';

type
  /// <summary>Raised for an unusable selection or plan directory.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenPlan.TPlanner.CheckSelection (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.WriteRegenPlan (DRagLint.FieldRepo.RegenPlan.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERgPlanError = class(Exception);

  /// <summary>What a change does to the source shape. rgcObject = a domain / sequence / constraint / index that
  /// differs; those follow the repository and are listed, never blocked, never selectable.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.ChangeKindText (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.AddChange (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.ChangeId (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.PlanBothColumns (DRagLint.FieldRepo.RegenPlan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgChangeKind = (rgcAddTable, rgcDropTable, rgcAddColumn, rgcDropColumn, rgcWidenColumn, rgcChangeColumn,
    rgcAlterColumn, rgcObject);

  /// <summary>One difference between the source and the repository.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.CLI.RepoRegen.PrintPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenPlan.TPlanner.AddChange (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.CheckSelection (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.TPlanner.Create (DRagLint.FieldRepo.RegenPlan.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgChange = record
    /// <summary>Stable id: kind word, ':', TABLE or TABLE.COLUMN (object: 'object:' + the facts key).</summary>
    Id: string;
    /// <summary>The kind.</summary>
    Kind: TRgChangeKind;
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Column name; '' for a table or object change.</summary>
    Column: string;
    /// <summary>Source shape, then repository shape ('' when absent).</summary>
    Detail: string;
    /// <summary>True when applying it would lose source data (spec 5.3): it needs its own id in the selection.</summary>
    Blocked: Boolean;
    /// <summary>Why it is blocked; '' when not.</summary>
    Reason: string;
    /// <summary>True when the target takes the repository shape for it.</summary>
    Selected: Boolean;
  end;

  /// <summary>The row count of one source table (from a read-only count at plan time).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas), declaration (DRagLint.FieldRepo.RegenVerifyFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.ReadSource (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.RgTableCount (DRagLint.FieldRepo.RegenPlan.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenPlan, DRagLint.FieldRepo.RegenVerifyFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgTableCount = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>Rows.</summary>
    Rows: Int64;
  end;

  /// <summary>Everything the planner reads.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.CLI.RepoRegen.ReadSource (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.TPlanner.Create (DRagLint.FieldRepo.RegenPlan.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgPlanInput = record
    /// <summary>The repository's schema (DRagLint.FieldRepo.RegenRepoRead).</summary>
    Repo: TFbSchemaModel;
    /// <summary>The repository file, as shown in plan.json.</summary>
    RepoName: string;
    /// <summary>False = no source database: every repository table is created and loaded from its seed or left empty.</summary>
    HasSource: Boolean;
    /// <summary>The source database's schema (live reader).</summary>
    Source: TFbSchemaModel;
    /// <summary>The source Database value, never a password.</summary>
    SourceName: string;
    /// <summary>True when Procedural holds the source's procedural objects (files 70 / 80 / 90).</summary>
    HasProcedural: Boolean;
    /// <summary>The source's procedural extract (DRagLint.FieldRepo.RegenProcFb.ReadProceduralObjects).</summary>
    Procedural: TRgExtract;
    /// <summary>Source row counts; a table not listed has an unknown count (-1 in the load map).</summary>
    RowCounts: TArray<TRgTableCount>;
    /// <summary>Tables that have a seed CSV (any case).</summary>
    SeedTables: TArray<string>;
    /// <summary>'' or 'all' = every change that is not BLOCKED; otherwise a comma list of change ids, optionally with
    /// 'all'. A BLOCKED change is selected only by its own id.</summary>
    Select: string;
    /// <summary>2.9: the none records of the repository; regen-build adds each one the load did not bring.</summary>
    NoneRecords: TArray<TNoneRecord>;
  end;

  /// <summary>One file of the plan directory.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.FindPlanFile (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.MakeFile (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.ProceduralFile (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.SqlFile (DRagLint.FieldRepo.RegenPlan.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgPlanFile = record
    /// <summary>File name inside the plan directory.</summary>
    Name: string;
    /// <summary>File text: 7-bit ASCII, CRLF.</summary>
    Text: string;
    /// <summary>The statements of a SQL file, without terminator (empty for the other files).</summary>
    Statements: TArray<string>;
  end;

  /// <summary>How one target column is filled by the load.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas), declaration (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenBuild.LoadedColumns (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.ParseBuildLoads (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.TCsvRowSource.OpenTable (DRagLint.FieldRepo.RegenBuildFb.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenPlan, DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgLoadColumn = record
    /// <summary>Target column name.</summary>
    Name: string;
    /// <summary>Select expression over the source row (a quoted name or a CAST); '' = the column default / NULL.</summary>
    Expression: string;
  end;

  /// <summary>The load of one target table (one entry of 30-load.json).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuild.pas) ?, DRagLint.FieldRepo.RegenBuild.LoadedColumns (DRagLint.FieldRepo.RegenBuild.pas) ?, DRagLint.FieldRepo.RegenBuild.ParseBuildLoads (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuild.PumpTable (DRagLint.FieldRepo.RegenBuild.pas) ?, DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas) (+19 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuild, DRagLint.FieldRepo.RegenBuildFb, DRagLint.FieldRepo.RegenPlan, DRagLint.PipeMod.RegenAdapter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgLoad = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>RG_FROM_SOURCE, RG_FROM_SEED or RG_FROM_EMPTY.</summary>
    From: string;
    /// <summary>Stored columns in position order; empty for RG_FROM_EMPTY.</summary>
    Columns: TArray<TRgLoadColumn>;
    /// <summary>Primary key columns (the load order); empty when the table has none.</summary>
    OrderBy: TArray<string>;
    /// <summary>Source row count; -1 when not known or not loaded from the source.</summary>
    ExpectedRows: Int64;
    /// <summary>True when an identity column is GENERATED ALWAYS (the insert needs OVERRIDING SYSTEM VALUE).</summary>
    IdentityAlways: Boolean;
    /// <summary>2.9: the condition that finds the none record regen-build adds to the table; '' = none.</summary>
    NoneKey: string;
  end;

  /// <summary>A regeneration plan.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.CLI.RepoRegen.PrintPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenPlan.BuildLoads (DRagLint.FieldRepo.RegenPlan.pas) ?, DRagLint.FieldRepo.RegenPlan.TPlanner.Run (DRagLint.FieldRepo.RegenPlan.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenPlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgPlan = record
    /// <summary>Every difference, sorted by id.</summary>
    Changes: TArray<TRgChange>;
    /// <summary>Changes with Blocked set (selected or not).</summary>
    BlockedCount: Integer;
    /// <summary>The schema the new database gets.</summary>
    Target: TFbSchemaModel;
    /// <summary>The load map, by table name.</summary>
    Loads: TArray<TRgLoad>;
    /// <summary>Report lines for what is left out (external tables, constraints onto absent tables or columns).</summary>
    Skipped: TArray<string>;
    /// <summary>The plan directory files, sorted by name, plan.json included.</summary>
    Files: TArray<TRgPlanFile>;
    /// <summary>PlanHashOf(Files): SHA-256, lower-case hex.</summary>
    Hash: string;
    /// <summary>2.5: the byte-literal rewrites ByteLiteralModel made on Target (also at the end of report.txt).</summary>
    ByteLiterals: TArray<string>;
    /// <summary>2.9: statements with a character above 127. The files are 7-bit ASCII, so that character is a '?' there. Also at the end of report.txt.</summary>
    LostCharacters: TArray<string>;
  end;

/// <summary>Makes a row count.</summary>
/// <param name="pTable">Table name.</param>
/// <param name="pRows">Rows.</param>
/// <returns>The count.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenVerifyFb.ReadSourceForPlan (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RgTableCount(const pTable: string; pRows: Int64): TRgTableCount;

/// <summary>The statements a 7-bit ASCII file cannot hold as they are: a character above 127 becomes a '?'.</summary>
/// <param name="pFile">Name of the file the statements go to.</param>
/// <param name="pStatements">The statements.</param>
/// <returns>One line 'file: start of the statement as written' for each such statement; nil = none.</returns>
function LostCharactersOf(const pFile: string; const pStatements: TArray<string>): TArray<string>;

/// <summary>Builds the plan.</summary>
/// <param name="pInput">Repository, optional source and selection.</param>
/// <returns>The plan; deterministic: the same input gives the same files and hash.</returns>
/// <exception cref="ERgPlanError">The selection names an id that is not in the change list.</exception>
/// <exception cref="ERgSqlError">A schema fact cannot be written as DDL.</exception>
/// <remarks>
/// Blocked (spec 5.3): dropping a table that holds data, dropping a stored column, a type change that is not
/// a widening (same family, larger length / precision / integer size), NOT NULL on a column that has none, a new NOT
/// NULL column without default. An unselected change keeps the source shape. External tables are left out (reported).
/// A FOREIGN KEY whose referenced table or key is not in the target is left out (reported).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenPlan.BuildLoads, DRagLint.FieldRepo.RegenPlan.CommentStatementsOf, DRagLint.FieldRepo.RegenPlan.ComputedOf, DRagLint.FieldRepo.RegenPlan.ConstraintsOfKind, DRagLint.FieldRepo.RegenPlan.DomainStatementsOf, DRagLint.FieldRepo.RegenPlan.IndexStatementsOf, DRagLint.FieldRepo.RegenPlan.LoadJson, DRagLint.FieldRepo.RegenPlan.MakeFile, DRagLint.FieldRepo.RegenPlan.PlanHashOf, DRagLint.FieldRepo.RegenPlan.PlanJson (+15 more)</para>
/// <para>Returns: VPlanner.Run</para>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.BuildLoads"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.CommentStatementsOf"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.ComputedOf"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.ConstraintsOfKind"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.DomainStatementsOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildRegenPlan(const pInput: TRgPlanInput): TRgPlan;

/// <summary>The canonical schema facts of a model: one line per domain, sequence, table, column, constraint and index,
/// key TAB value, sorted; source texts whitespace-normalised, column positions renumbered per table.</summary>
/// <param name="pModel">The model.</param>
/// <returns>The lines, each ending with CRLF.</returns>
/// <remarks>
/// Owner names and reader stamps are left out, so a live read and a repository read of the same schema give
/// the same text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuildFb.TBuild.ReadSource (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenPlan.BuildRegenPlan (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.PlanJson (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenVerify.VerifyAgainstPlan (DRagLint.FieldRepo.RegenVerify.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenPlan.FactMap, DRagLint.FieldRepo.RegenPlan.SortedKeys, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: VBuilder.ToString</para>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.FactMap"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.SortedKeys"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SchemaFactsText(const pModel: TFbSchemaModel): string;

/// <summary>The plan hash: SHA-256 over name, LF, text, LF of every file except plan.json, in name order.</summary>
/// <param name="pFiles">The files.</param>
/// <returns>Lower-case hex.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetBytes</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.BuildRegenPlan (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.CheckPlanDir (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Calls: Copy, System.Generics.Collections.TArray.Sort/1, System.SysUtils.CompareStr/2, System.SysUtils.LowerCase/1, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1</para>
/// <para>Returns: LowerCase(VHash.HashAsString)</para>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.SysUtils.CompareStr"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanHashOf(const pFiles: TArray<TRgPlanFile>): string;

/// <summary>Finds a plan file by name.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pName">File name.</param>
/// <param name="pFile">The file when found.</param>
/// <returns>True when found.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: Default</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pFile (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindPlanFile(const pPlan: TRgPlan; const pName: string; out pFile: TRgPlanFile): Boolean;

/// <summary>Writes the plan files into a directory (created when missing); files of an older plan are replaced.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pDir">The plan directory.</param>
/// <exception cref="ERgPlanError">The directory holds journal.txt: a build has started from it.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: System.SysUtils.Exception.CreateFmt, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteRegenPlan(const pPlan: TRgPlan; const pDir: string);

/// <summary>Checks a plan directory against the hash its plan.json records.</summary>
/// <param name="pDir">The plan directory.</param>
/// <param name="pHash">The recorded hash ('' when plan.json is missing or has none).</param>
/// <returns>True when plan.json and every file it hashes exist and the recomputed hash equals the recorded one.</returns>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenBuild.ReadPlanDir (DRagLint.FieldRepo.RegenBuild.pas), DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify (DRagLint.FieldRepo.RegenVerifyFb.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.RegenPlan.MakeFile, DRagLint.FieldRepo.RegenPlan.PlanHashOf, Pos, System.StrUtils.PosEx, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetString/1</para>
/// <para>Returns: False; (pHash &lt;&gt; '') and (PlanHashOf(VFiles) = pHash)</para>
/// <para>Mutates: pHash (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.MakeFile"/>
/// <seealso cref="DRagLint.FieldRepo.RegenPlan.PlanHashOf"/>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CheckPlanDir(const pDir: string; out pHash: string): Boolean;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.RegenSql,
  DRagLint.FieldRepo.RegenDdl,
  DRagLint.Core.DirWalk;

const
  KIND_WORDS: array[TRgChangeKind] of string = ('add-table', 'drop-table', 'add-column', 'drop-column', 'widen-column',
    'change-column', 'alter-column', 'object');
  KIND_PK = 'PK';
  KIND_UNIQUE = 'UNIQUE';
  KIND_FK = 'FK';
  KIND_CHECK = 'CHECK';
  SELECT_ALL = 'all';
  CRLF = #13#10;
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_BIGINT = 16;
  FB_INT128 = 26;
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  RANK_SMALLINT = 1;
  RANK_INTEGER = 2;
  RANK_BIGINT = 3;
  RANK_INT128 = 4;
  UNKNOWN_ROWS = -1;
  { the plan files of spec section 3; 35 (2.9) only when the repository has none records }
  F_DATABASE = '00-database.sql';
  F_DOMAINS = '10-domains.sql';
  F_TABLES = '20-tables.sql';
  F_GENERATORS = '25-generators.sql';
  F_KEYS = '40-keys.sql';
  F_COMPUTED = '45-computed.sql';
  OPTIONAL_FILES: array[0..0] of string = (RG_FILE_NONE);
  F_CHECKS = '50-checks.sql';
  F_FKS = '55-fks.sql';
  F_INDICES = '57-indices.sql';
  F_RESTART = '60-generators.sql';
  F_PROCEDURAL = '70-procedural.sql';
  F_GRANTS = '80-grants.sql';
  F_COMMENTS = '90-comments.sql';
  HASHED_FILES: array[0..15] of string = (F_DATABASE, F_DOMAINS, F_TABLES, F_GENERATORS, RG_FILE_LOAD, F_KEYS,
    F_COMPUTED, F_CHECKS, F_FKS, F_INDICES, F_RESTART, F_PROCEDURAL, F_GRANTS, F_COMMENTS, RG_FILE_REPORT, RG_FILE_FACTS);
  HASH_KEY = '"plan_hash": "';

function RgTableCount(const pTable: string; pRows: Int64): TRgTableCount;
begin
  Result.Table := pTable;
  Result.Rows := pRows;
end;

/// <summary>The id word of a change kind (add-table, drop-column, widen-column, ...).</summary>
/// <param name="pKind">The kind.</param>
/// <returns>The word.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.RegenPlan.PlanJson (DRagLint.FieldRepo.RegenPlan.pas), DRagLint.FieldRepo.RegenPlan.TPlanner.ChangeId (DRagLint.FieldRepo.RegenPlan.pas)</para>
/// <para>Returns: KIND_WORDS[pKind]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ChangeKindText(pKind: TRgChangeKind): string;
begin
  Result := KIND_WORDS[pKind];
end;

{ ---- canonical facts ------------------------------------------------------------------------------------------------ }

function TypeKey(const pColumn: TFbColumn): string;
begin
  try
    Result := ColumnTypeText(pColumn);
  except
    on ERgSqlError do
      Result := Format('type %d/%d/%d', [pColumn.FieldType, pColumn.SubType, pColumn.FieldLength]);
  end;
end;

function DomainTypeKey(const pDomain: TFbDomain): string;
var
  VColumn: TFbColumn;
begin
  VColumn := Default(TFbColumn);
  VColumn.FieldType := pDomain.FieldType;
  VColumn.SubType := pDomain.SubType;
  VColumn.FieldLength := pDomain.FieldLength;
  VColumn.CharLength := pDomain.CharLength;
  VColumn.Scale := pDomain.Scale;
  VColumn.Precision := pDomain.Precision;
  VColumn.Charset := pDomain.Charset;
  Result := TypeKey(VColumn);
end;

function Flag(pValue: Boolean): string;
begin
  Result := if pValue then '1' else '0';
end;

function ColumnValue(const pColumn: TFbColumn; pRank: Integer): string;
begin
  Result := Format('pos=%d type=%s null=%d default=%s computed=%s identity=%d/%d/%d collate=%s desc=%s',
    [pRank, TypeKey(pColumn), pColumn.NullFlag, NormaliseSource(pColumn.OwnDefaultSource),
    NormaliseSource(pColumn.ComputedSource), Ord(pColumn.Identity), pColumn.IdentityStart, pColumn.IdentityIncrement,
    pColumn.Collation, NormaliseSource(pColumn.Description)]);
end;

{ a system index name (RDB$PRIMARY7 ...) is not a fact: Firebird gives a new one in the target }
function UserIndexName(const pName: string): string;
begin
  Result := if pName.StartsWith('RDB$') then '' else pName;
end;

function ConstraintValue(const pConstraint: TFbConstraint): string;
begin
  Result := Format('table=%s kind=%s cols=%s ref=%s/%s upd=%s del=%s check=%s index=%s desc=%s', [pConstraint.TableName,
    pConstraint.Kind, string.Join(',', pConstraint.Columns), pConstraint.RefTable, pConstraint.RefConstraint,
    pConstraint.UpdateRule, pConstraint.DeleteRule, NormaliseSource(pConstraint.CheckSource), UserIndexName(pConstraint.IndexName),
    Flag(pConstraint.IndexDescending)]);
end;

function IndexValue(const pIndex: TFbIndex): string;
begin
  Result := Format('table=%s unique=%s desc=%s inactive=%s expr=%s cols=%s description=%s', [pIndex.TableName,
    Flag(pIndex.Unique), Flag(pIndex.Descending), Flag(pIndex.Inactive), NormaliseSource(pIndex.ExpressionSource),
    string.Join(',', pIndex.Segments), NormaliseSource(pIndex.Description)]);
end;

{ the fact name of a constraint: its own name, or -- for a name Firebird made up (INTEG_n, v165 RG-B) -- table, kind and
  columns (a CHECK: its source), so a regenerated database with other INTEG_ numbers has the same facts }
function ConstraintFactName(const pModel: TFbSchemaModel; const pName: string): string;
begin
  Result := pName;
  if not IsSystemConstraintName(pName) then
    Exit;
  for var VConstraint in pModel.Constraints do
    if VConstraint.Name = pName then
      Exit(VConstraint.TableName + ':' + VConstraint.Kind + ':' + (if VConstraint.Kind = KIND_CHECK then
        NormaliseSource(VConstraint.CheckSource) else string.Join(',', VConstraint.Columns)));
end;

{ key -> value of every fact; keys 'DOMAIN D', 'SEQUENCE G', 'TABLE T', 'COLUMN T.C', 'CONSTRAINT N', 'INDEX I' }
function FactMap(const pModel: TFbSchemaModel): TDictionary<string, string>;
var
  VDomain: TFbDomain;
  VGenerator: TFbGenerator;
  VTable: TFbTable;
  VColumn: TFbColumn;
  VConstraint: TFbConstraint;
  VIndex: TFbIndex;
  VTables: TList<string>;
  VName: string;
  VAll: TArray<TFbColumn>;
  i: Integer;
begin
  Result := TDictionary<string, string>.Create;
  for VDomain in pModel.Domains do
    Result.AddOrSetValue('DOMAIN ' + VDomain.Name, Format('type=%s null=%d default=%s check=%s collate=%s desc=%s',
      [DomainTypeKey(VDomain), VDomain.NullFlag, NormaliseSource(VDomain.DefaultSource), NormaliseSource(VDomain.CheckSource),
      VDomain.Collation, NormaliseSource(VDomain.Description)]));
  for VGenerator in pModel.GeneratorFacts do
    Result.AddOrSetValue('SEQUENCE ' + VGenerator.Name, Format('start=%d inc=%d desc=%s', [VGenerator.InitialValue,
      VGenerator.IncrementBy, NormaliseSource(VGenerator.Description)]));
  VTables := TList<string>.Create;
  try
    for VTable in pModel.Tables do
    begin
      Result.AddOrSetValue('TABLE ' + VTable.Name, Format('kind=%s external=%s desc=%s', [VTable.RelationKind,
        VTable.ExternalFile, NormaliseSource(VTable.Description)]));
      VTables.Add(VTable.Name);
    end;
    for VColumn in pModel.Columns do
      if not VTables.Contains(VColumn.TableName) then
        VTables.Add(VColumn.TableName);
    for VName in VTables do
    begin
      VAll := TableColumns(pModel, VName, False) + TableColumns(pModel, VName, True);
      TArray.Sort<TFbColumn>(VAll, TComparer<TFbColumn>.Construct(
        function(const pLeft, pRight: TFbColumn): Integer
        begin
          Result := pLeft.Position - pRight.Position;
          if Result = 0 then
            Result := CompareStr(pLeft.ColumnName, pRight.ColumnName);
        end));
      for i := 0 to High(VAll) do
        Result.AddOrSetValue('COLUMN ' + VName + '.' + VAll[i].ColumnName, ColumnValue(VAll[i], i));
    end;
  finally
    VTables.Free;
  end;
  for VConstraint in pModel.Constraints do
  begin
    var VFact := VConstraint;
    VFact.RefConstraint := ConstraintFactName(pModel, VConstraint.RefConstraint);
    { TAILS166-F: two identical unnamed constraints share a fact name; count them, a missing duplicate must stay visible }
    var VKey := 'CONSTRAINT ' + ConstraintFactName(pModel, VConstraint.Name);
    if Result.ContainsKey(VKey) then
    begin
      var VCopy := 2;
      while Result.ContainsKey(VKey + ' #' + IntToStr(VCopy)) do
        Inc(VCopy);
      VKey := VKey + ' #' + IntToStr(VCopy);
    end;
    Result.AddOrSetValue(VKey, ConstraintValue(VFact));
  end;
  for VIndex in pModel.Indices do
    Result.AddOrSetValue('INDEX ' + VIndex.Name, IndexValue(VIndex));
end;

function SortedKeys(pMap: TDictionary<string, string>): TArray<string>;
begin
  Result := pMap.Keys.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

function SchemaFactsText(const pModel: TFbSchemaModel): string;
var
  VMap: TDictionary<string, string>;
  VKey, VValue: string;
  VBuilder: TStringBuilder;
begin
  VMap := FactMap(pModel);
  VBuilder := TStringBuilder.Create;
  try
    for VKey in SortedKeys(VMap) do
      if VMap.TryGetValue(VKey, VValue) then
        VBuilder.Append(VKey).Append(#9).Append(VValue).Append(CRLF);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
    VMap.Free;
  end;
end;

{ ---- model lookups -------------------------------------------------------------------------------------------------- }

function FindTable(const pModel: TFbSchemaModel; const pName: string; out pTable: TFbTable): Boolean;
var
  VTable: TFbTable;
begin
  for VTable in pModel.Tables do
    if VTable.Name = pName then
    begin
      pTable := VTable;
      Exit(True);
    end;
  pTable := Default(TFbTable);
  Result := False;
end;

function FindColumn(const pModel: TFbSchemaModel; const pTable, pColumn: string; out pCol: TFbColumn): Boolean;
var
  VCol: TFbColumn;
begin
  for VCol in pModel.Columns do
    if (VCol.TableName = pTable) and (VCol.ColumnName = pColumn) then
    begin
      pCol := VCol;
      Exit(True);
    end;
  pCol := Default(TFbColumn);
  Result := False;
end;

function DomainDefault(const pModel: TFbSchemaModel; const pDomain: string): string;
var
  VDomain: TFbDomain;
begin
  Result := '';
  for VDomain in pModel.Domains do
    if VDomain.Name = pDomain then
      Exit(VDomain.DefaultSource);
end;

function IsExternal(const pTable: TFbTable): Boolean;
begin
  Result := pTable.RelationKind = REPO_RELKIND_EXTERNAL;
end;

function IsTemporary(const pTable: TFbTable): Boolean;
begin
  Result := (pTable.RelationKind = REPO_RELKIND_GTT_PRESERVE) or (pTable.RelationKind = REPO_RELKIND_GTT_DELETE);
end;

function TableNames(const pModel: TFbSchemaModel): TArray<string>;
var
  VTable: TFbTable;
begin
  Result := nil;
  for VTable in pModel.Tables do
    Result := Result + [VTable.Name];
end;

function ColumnNames(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  VCol: TFbColumn;
begin
  Result := nil;
  for VCol in pModel.Columns do
    if VCol.TableName = pTable then
      Result := Result + [VCol.ColumnName];
end;

function UnionSorted(const pLeft, pRight: TArray<string>): TArray<string>;
var
  VList: TStringList;
  VName: string;
begin
  VList := TStringList.Create;
  try
    VList.Sorted := True;
    VList.Duplicates := dupIgnore;
    VList.CaseSensitive := True;
    for VName in pLeft do
      VList.Add(VName);
    for VName in pRight do
      VList.Add(VName);
    Result := VList.ToStringArray;
  finally
    VList.Free;
  end;
end;

function Contains(const pList: TArray<string>; const pName: string): Boolean;
var
  VName: string;
begin
  Result := False;
  for VName in pList do
    if VName = pName then
      Exit(True);
end;

{ ---- column classification ------------------------------------------------------------------------------------------ }

function IntRank(pType: Integer): Integer;
begin
  case pType of
    FB_SMALLINT: Result := RANK_SMALLINT;
    FB_INTEGER: Result := RANK_INTEGER;
    FB_BIGINT: Result := RANK_BIGINT;
    FB_INT128: Result := RANK_INT128;
  else
    Result := 0;
  end;
end;

function CharsOf(const pColumn: TFbColumn): Integer;
begin
  Result := if pColumn.CharLength > 0 then pColumn.CharLength else pColumn.FieldLength;
end;

{ True when every source value fits the repository type unchanged (spec 5.3 "widened -> CAST"). }
function IsWidening(const pSource, pRepo: TFbColumn): Boolean;
begin
  Result := False;
  if (pSource.DomainName <> '') or (pRepo.DomainName <> '') then
    Exit;
  if (IntRank(pSource.FieldType) > 0) and (IntRank(pRepo.FieldType) > 0) then
    Exit((IntRank(pRepo.FieldType) >= IntRank(pSource.FieldType)) and (pRepo.Scale = pSource.Scale)
      and ((pSource.Precision = 0) or (pRepo.Precision >= pSource.Precision)));
  if (pSource.FieldType = pRepo.FieldType) and ((pRepo.FieldType = FB_CHAR) or (pRepo.FieldType = FB_VARCHAR)) then
    Result := (pSource.Charset = pRepo.Charset) and (pSource.SubType = pRepo.SubType) and (CharsOf(pRepo) > CharsOf(pSource));
end;

function NeedsValue(const pColumn: TFbColumn; const pModel: TFbSchemaModel): Boolean;
begin
  Result := (pColumn.NullFlag = 1) and (pColumn.Identity = fiNone) and (pColumn.ComputedSource = '')
    and (pColumn.OwnDefaultSource = '') and (DomainDefault(pModel, pColumn.DomainName) = '');
end;

function ShapeOf(const pColumn: TFbColumn): string;
begin
  Result := TypeKey(pColumn) + (if pColumn.NullFlag = 1 then ' NOT NULL' else '')
    + (if pColumn.OwnDefaultSource <> '' then ' ' + pColumn.OwnDefaultSource else '')
    + (if pColumn.ComputedSource <> '' then ' COMPUTED BY ' + pColumn.ComputedSource else '');
end;

{ ---- the planner ---------------------------------------------------------------------------------------------------- }

type
  TPlanner = class
  private
    FIn: TRgPlanInput;
    FChanges: TList<TRgChange>;
    FSkipped: TList<string>;
    FDropped: TList<string>;
    FSelectAll: Boolean;
    FSelected: TArray<string>;
    FTarget: TFbSchemaModel;
    procedure ParseSelection;
    procedure AddChange(pKind: TRgChangeKind; const pTable, pColumn, pDetail, pReason: string; pBlocked: Boolean);
    function IsSelected(const pId: string; pBlocked: Boolean): Boolean;
    class function ChangeId(pKind: TRgChangeKind; const pTable, pColumn: string): string; static;
    procedure PlanTable(const pName: string);
    procedure PlanBothColumns(const pTable: string);
    procedure TakeTableFrom(const pModel: TFbSchemaModel; const pName: string; pWithColumns: Boolean);
    procedure TakeColumn(const pColumn: TFbColumn);
    procedure TakeObjects;
    procedure PlanObjectChanges;
    procedure CheckSelection;
  public
    constructor Create(const pInput: TRgPlanInput);
    destructor Destroy; override;
    function Run: TRgPlan;
  end;

constructor TPlanner.Create(const pInput: TRgPlanInput);
begin
  inherited Create;
  FIn := pInput;
  FChanges := TList<TRgChange>.Create;
  FSkipped := TList<string>.Create;
  FDropped := TList<string>.Create;
  FTarget := Default(TFbSchemaModel);
  FTarget.Source := 'plan';
  FTarget.Database := pInput.RepoName;
  FTarget.FactsVersion := pInput.Repo.FactsVersion;
end;

destructor TPlanner.Destroy;
begin
  FChanges.Free;
  FSkipped.Free;
  FDropped.Free;
  inherited;
end;

procedure TPlanner.ParseSelection;
var
  VToken: string;
begin
  FSelectAll := Trim(FIn.Select) = '';
  FSelected := nil;
  for VToken in FIn.Select.Split([',']) do
    if SameText(Trim(VToken), SELECT_ALL) then
      FSelectAll := True
    else if Trim(VToken) <> '' then
      FSelected := FSelected + [Trim(VToken)];
end;

class function TPlanner.ChangeId(pKind: TRgChangeKind; const pTable, pColumn: string): string;
begin
  Result := ChangeKindText(pKind) + ':' + pTable + (if pColumn <> '' then '.' + pColumn else '');
end;

function TPlanner.IsSelected(const pId: string; pBlocked: Boolean): Boolean;
begin
  Result := Contains(FSelected, pId) or (FSelectAll and not pBlocked);
end;

procedure TPlanner.AddChange(pKind: TRgChangeKind; const pTable, pColumn, pDetail, pReason: string; pBlocked: Boolean);
var
  VChange: TRgChange;
begin
  VChange := Default(TRgChange);
  VChange.Kind := pKind;
  VChange.Table := pTable;
  VChange.Column := pColumn;
  VChange.Id := if pKind = rgcObject then 'object:' + pTable else ChangeId(pKind, pTable, pColumn);
  VChange.Detail := pDetail;
  VChange.Blocked := pBlocked;
  VChange.Reason := pReason;
  VChange.Selected := (pKind = rgcObject) or IsSelected(VChange.Id, pBlocked);
  FChanges.Add(VChange);
end;

procedure TPlanner.TakeColumn(const pColumn: TFbColumn);
begin
  FTarget.Columns := FTarget.Columns + [pColumn];
end;

procedure TPlanner.TakeTableFrom(const pModel: TFbSchemaModel; const pName: string; pWithColumns: Boolean);
var
  VTable: TFbTable;
  VColumn: TFbColumn;
begin
  if FindTable(pModel, pName, VTable) then
    FTarget.Tables := FTarget.Tables + [VTable];
  if pWithColumns then
    for VColumn in pModel.Columns do
      if VColumn.TableName = pName then
        TakeColumn(VColumn);
end;

procedure TPlanner.PlanBothColumns(const pTable: string);
var
  VName, VReason: string;
  VSrc, VRepo: TFbColumn;
  VInSrc, VInRepo, VBlocked: Boolean;
  VKind: TRgChangeKind;
begin
  for VName in UnionSorted(ColumnNames(FIn.Source, pTable), ColumnNames(FIn.Repo, pTable)) do
  begin
    VInSrc := FindColumn(FIn.Source, pTable, VName, VSrc);
    VInRepo := FindColumn(FIn.Repo, pTable, VName, VRepo);
    if VInRepo and not VInSrc then
    begin
      VBlocked := NeedsValue(VRepo, FIn.Repo);
      AddChange(rgcAddColumn, pTable, VName, ' -> ' + ShapeOf(VRepo),
        if VBlocked then 'NOT NULL without a default: the existing rows have no value for it' else '', VBlocked);
      if FChanges.Last.Selected then
        TakeColumn(VRepo);
    end
    else if VInSrc and not VInRepo then
    begin
      VBlocked := VSrc.ComputedSource = '';
      AddChange(rgcDropColumn, pTable, VName, ShapeOf(VSrc) + ' -> ',
        if VBlocked then 'the column holds data that would be lost' else '', VBlocked);
      if FChanges.Last.Selected then
      begin
        if VBlocked then
          FDropped.Add(pTable + '.' + VName);
      end
      else
        TakeColumn(VSrc);
    end
    else if ColumnValue(VSrc, 0) = ColumnValue(VRepo, 0) then
      TakeColumn(VRepo)
    else
    begin
      VReason := '';
      if TypeKey(VSrc) <> TypeKey(VRepo) then
      begin
        VKind := if IsWidening(VSrc, VRepo) then rgcWidenColumn else rgcChangeColumn;
        if VKind = rgcChangeColumn then
          VReason := 'the type change is not a widening: values may not fit (pre-scan by regen-build)';
      end
      else
      begin
        VKind := rgcAlterColumn;
        if (VRepo.NullFlag = 1) and (VSrc.NullFlag = 0) and (VRepo.Identity = fiNone) then
          VReason := 'NOT NULL on a column that allows NULL: existing NULLs would fail the load';
      end;
      AddChange(VKind, pTable, VName, ShapeOf(VSrc) + ' -> ' + ShapeOf(VRepo), VReason, VReason <> '');
      if FChanges.Last.Selected then
        TakeColumn(VRepo)
      else
        TakeColumn(VSrc);
    end;
  end;
end;

procedure TPlanner.PlanTable(const pName: string);
var
  VSrcTable, VRepoTable: TFbTable;
  VInSrc, VInRepo, VBlocked: Boolean;
begin
  VInSrc := FIn.HasSource and FindTable(FIn.Source, pName, VSrcTable);
  VInRepo := FindTable(FIn.Repo, pName, VRepoTable);
  if (VInRepo and IsExternal(VRepoTable)) or (VInSrc and IsExternal(VSrcTable)) then
  begin
    FSkipped.Add('external table ' + pName + ': not recreated (external files are refused)');
    Exit;
  end;
  if not FIn.HasSource then
    TakeTableFrom(FIn.Repo, pName, True)
  else if VInRepo and not VInSrc then
  begin
    AddChange(rgcAddTable, pName, '', ' -> ' + VRepoTable.RelationKind, '', False);
    if FChanges.Last.Selected then
      TakeTableFrom(FIn.Repo, pName, True);
  end
  else if VInSrc and not VInRepo then
  begin
    VBlocked := not IsTemporary(VSrcTable);
    AddChange(rgcDropTable, pName, '', VSrcTable.RelationKind + ' -> ',
      if VBlocked then 'the table holds data that would be lost' else '', VBlocked);
    if FChanges.Last.Selected then
    begin
      if VBlocked then
        FDropped.Add(pName);
    end
    else
      TakeTableFrom(FIn.Source, pName, True);
  end
  else
  begin
    TakeTableFrom(FIn.Repo, pName, False);
    PlanBothColumns(pName);
  end;
end;

{ Constraints and indices: a table whose definition came from the repository takes the repository's, a table kept from
  the source keeps the source's. Anything that names a column or table the target lacks is left out and reported. }
procedure TPlanner.TakeObjects;
var
  VTable: TFbTable;
  VFromSource: TDictionary<string, Boolean>;
  VConstraint, VFk: TFbConstraint;
  VIndex: TFbIndex;
  VCol: TFbColumn;
  VName: string;
  VOk: Boolean;
  VKeys: TList<TFbConstraint>;
  VFks: TList<TFbConstraint>;
  VDomains: TArray<string>;
  VDomain: TFbDomain;
  VGenerator: TFbGenerator;
  VRepoTable: TFbTable;

  function ColumnsExist(const pTable: string; const pNames: TArray<string>): Boolean;
  var
    VN: string;
  begin
    Result := True;
    for VN in pNames do
      Result := Result and FindColumn(FTarget, pTable, VN, VCol);
  end;

  { the referenced key by name; else (a DDL-read repository could not resolve it) the primary key of the table }
  function ResolveKey(var pFk: TFbConstraint): Boolean;
  var
    VK: TFbConstraint;
  begin
    for VK in VKeys do
      if (VK.Name = pFk.RefConstraint) and (VK.TableName = pFk.RefTable) then
        Exit(True);
    for VK in VKeys do
      if (VK.TableName = pFk.RefTable) and (VK.Kind = KIND_PK) then
      begin
        pFk.RefConstraint := VK.Name;
        Exit(True);
      end;
    Result := False;
  end;

begin
  VFromSource := TDictionary<string, Boolean>.Create;
  VKeys := TList<TFbConstraint>.Create;
  VFks := TList<TFbConstraint>.Create;
  try
    for VTable in FTarget.Tables do
      VFromSource.Add(VTable.Name, FIn.HasSource and not FindTable(FIn.Repo, VTable.Name, VRepoTable));
    for VTable in FTarget.Tables do
    begin
      for VConstraint in (if VFromSource[VTable.Name] then FIn.Source.Constraints else FIn.Repo.Constraints) do
        if VConstraint.TableName = VTable.Name then
        begin
          VOk := ColumnsExist(VTable.Name, VConstraint.Columns);
          if not VOk then
            FSkipped.Add(Format('constraint %s on %s: a key column is not in the target', [VConstraint.Name, VTable.Name]))
          else if VConstraint.Kind = KIND_FK then
            VFks.Add(VConstraint)
          else
            VKeys.Add(VConstraint);
        end;
      for VIndex in (if VFromSource[VTable.Name] then FIn.Source.Indices else FIn.Repo.Indices) do
        if VIndex.TableName = VTable.Name then
        begin
          if ColumnsExist(VTable.Name, VIndex.Segments) then
            FTarget.Indices := FTarget.Indices + [VIndex]
          else
            FSkipped.Add(Format('index %s on %s: a segment column is not in the target', [VIndex.Name, VTable.Name]));
        end;
    end;
    for VFk in VFks do
    begin
      VConstraint := VFk;
      if VFromSource.ContainsKey(VConstraint.RefTable) and ResolveKey(VConstraint) then
        VKeys.Add(VConstraint)
      else
        FSkipped.Add(Format('foreign key %s on %s: the referenced %s (%s) is not in the target', [VConstraint.Name,
          VConstraint.TableName, VConstraint.RefTable, VConstraint.RefConstraint]));
    end;
    FTarget.Constraints := VKeys.ToArray;
  finally
    VFks.Free;
    VKeys.Free;
    VFromSource.Free;
  end;
  { domains: the repository's, plus the source domains a kept source column still uses }
  FTarget.Domains := FIn.Repo.Domains;
  VDomains := nil;
  for VDomain in FIn.Repo.Domains do
    VDomains := VDomains + [VDomain.Name];
  for VCol in FTarget.Columns do
    if (VCol.DomainName <> '') and not Contains(VDomains, VCol.DomainName) then
      for VDomain in FIn.Source.Domains do
        if VDomain.Name = VCol.DomainName then
        begin
          FTarget.Domains := FTarget.Domains + [VDomain];
          VDomains := VDomains + [VDomain.Name];
        end;
  { sequences: the repository's, plus the source's it does not have (procedural code may use them) }
  FTarget.GeneratorFacts := FIn.Repo.GeneratorFacts;
  for VName in FIn.Repo.Generators do
    FTarget.Generators := FTarget.Generators + [VName];
  if FIn.HasSource then
    for VGenerator in FIn.Source.GeneratorFacts do
      if not Contains(FTarget.Generators, VGenerator.Name) then
      begin
        FTarget.GeneratorFacts := FTarget.GeneratorFacts + [VGenerator];
        FTarget.Generators := FTarget.Generators + [VGenerator.Name];
      end;
  SortSchemaModel(FTarget);
end;

procedure TPlanner.PlanObjectChanges;
var
  VSrc, VRepo: TDictionary<string, string>;
  VKey, VLeft, VRight: string;
  VKeys: TArray<string>;
begin
  VSrc := FactMap(FIn.Source);
  VRepo := FactMap(FIn.Repo);
  try
    VKeys := UnionSorted(SortedKeys(VSrc), SortedKeys(VRepo));
    for VKey in VKeys do
    begin
      if VKey.StartsWith('TABLE ') or VKey.StartsWith('COLUMN ') then
        Continue;
      if not VSrc.TryGetValue(VKey, VLeft) then
        VLeft := '';
      if not VRepo.TryGetValue(VKey, VRight) then
        VRight := '';
      if VLeft <> VRight then
        AddChange(rgcObject, VKey, '', if VLeft = '' then 'added' else if VRight = '' then 'dropped' else 'changed', '', False);
    end;
  finally
    VSrc.Free;
    VRepo.Free;
  end;
end;

procedure TPlanner.CheckSelection;
var
  VId: string;
  VChange: TRgChange;
  VFound: Boolean;
begin
  for VId in FSelected do
  begin
    VFound := False;
    for VChange in FChanges do
      VFound := VFound or ((VChange.Kind <> rgcObject) and (VChange.Id = VId));
    if not VFound then
      raise ERgPlanError.CreateFmt('--select names %s, which is not a change of this plan', [VId]);
  end;
end;

{ ---- files ---------------------------------------------------------------------------------------------------------- }

function JsonStr(const pText: string): string;
var
  VChar: Char;
  VBuilder: TStringBuilder;
begin
  VBuilder := TStringBuilder.Create;
  try
    VBuilder.Append('"');
    for VChar in pText do
      case VChar of
        '"': VBuilder.Append('\"');
        '\': VBuilder.Append('\\');
        #0..#31: VBuilder.Append(Format('\u%.4x', [Ord(VChar)]));
      else
        VBuilder.Append(VChar);
      end;
    Result := VBuilder.Append('"').ToString;
  finally
    VBuilder.Free;
  end;
end;

function JsonBool(pValue: Boolean): string;
begin
  Result := if pValue then 'true' else 'false';
end;

function JsonList(const pItems: TArray<string>): string;
var
  VParts: TArray<string>;
  i: Integer;
begin
  SetLength(VParts, Length(pItems));
  for i := 0 to High(pItems) do
    VParts[i] := JsonStr(pItems[i]);
  Result := '[' + string.Join(', ', VParts) + ']';
end;

function AsciiOnly(const pText: string): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
begin
  VBuilder := TStringBuilder.Create;
  try
    for VChar in pText do
      if Ord(VChar) > Ord(High(AnsiChar)) div 2 then
        VBuilder.Append('?')
      else
        VBuilder.Append(VChar);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

function MakeFile(const pName, pText: string; const pStatements: TArray<string>): TRgPlanFile;
begin
  Result.Name := pName;
  Result.Text := AsciiOnly(AdjustLineBreaks(pText, tlbsCRLF));
  Result.Statements := pStatements;
end;

function SqlFile(const pName, pTitle: string; const pStatements: TArray<string>): TRgPlanFile;
begin
  Result := MakeFile(pName, SqlFileText(['drag-lint repo regen-plan: ' + pTitle], pStatements), pStatements);
end;

function PkColumns(const pModel: TFbSchemaModel; const pTable: string): TArray<string>;
var
  VConstraint: TFbConstraint;
begin
  Result := nil;
  for VConstraint in pModel.Constraints do
    if (VConstraint.TableName = pTable) and (VConstraint.Kind = KIND_PK) then
      Exit(VConstraint.Columns);
end;

function ConstraintsOfKind(const pModel: TFbSchemaModel; const pKind: string): TArray<string>;
var
  VConstraint: TFbConstraint;
begin
  Result := nil;
  for VConstraint in pModel.Constraints do
    if VConstraint.Kind = pKind then
      Result := Result + [ConstraintStatement(VConstraint, pModel)];
end;

function TPlanner.Run: TRgPlan;
var
  VName: string;
  VChanges: TArray<TRgChange>;
begin
  ParseSelection;
  for VName in UnionSorted(if FIn.HasSource then TableNames(FIn.Source) else nil, TableNames(FIn.Repo)) do
    PlanTable(VName);
  if FIn.HasSource then
    PlanObjectChanges;
  CheckSelection;
  TakeObjects;
  VChanges := FChanges.ToArray;
  TArray.Sort<TRgChange>(VChanges, TComparer<TRgChange>.Construct(
    function(const pLeft, pRight: TRgChange): Integer
    begin
      Result := CompareStr(pLeft.Id, pRight.Id);
    end));
  Result := Default(TRgPlan);
  Result.Changes := VChanges;
  for var VChange in VChanges do
    if VChange.Blocked then
      Inc(Result.BlockedCount);
  Result.Target := FTarget;
  Result.Skipped := FSkipped.ToArray;
end;

function BuildLoads(const pInput: TRgPlanInput; const pPlan: TRgPlan): TArray<TRgLoad>;
var
  VTable, VSrcTable: TFbTable;
  VLoad: TRgLoad;
  VCol, VSrc: TFbColumn;
  VLoadCol: TRgLoadColumn;
  VCount: TRgTableCount;
  VAdded: Boolean;
  VSeed: string;
begin
  Result := nil;
  for VTable in pPlan.Target.Tables do
  begin
    if IsTemporary(VTable) then
      Continue;
    VLoad := Default(TRgLoad);
    VLoad.Table := VTable.Name;
    VLoad.ExpectedRows := UNKNOWN_ROWS;
    VAdded := not (pInput.HasSource and FindTable(pInput.Source, VTable.Name, VSrcTable));
    VLoad.From := RG_FROM_EMPTY;
    if not VAdded then
      VLoad.From := RG_FROM_SOURCE
    else
      for VSeed in pInput.SeedTables do
        if SameText(VSeed, VTable.Name) then
          VLoad.From := RG_FROM_SEED;
    VLoad.OrderBy := PkColumns(pPlan.Target, VTable.Name);
    for VCol in TableColumns(pPlan.Target, VTable.Name, False) do
    begin
      VLoad.IdentityAlways := VLoad.IdentityAlways or (VCol.Identity = fiAlways);
      if VLoad.From = RG_FROM_EMPTY then
        Continue;
      VLoadCol.Name := VCol.ColumnName;
      VLoadCol.Expression := QuoteName(VCol.ColumnName);
      if VLoad.From = RG_FROM_SOURCE then
      begin
        if not FindColumn(pInput.Source, VTable.Name, VCol.ColumnName, VSrc) or (VSrc.ComputedSource <> '') then
          VLoadCol.Expression := ''
        else if TypeKey(VSrc) <> TypeKey(VCol) then
          VLoadCol.Expression := 'CAST(' + QuoteName(VCol.ColumnName) + ' AS ' + ColumnTypeText(VCol) + ')';
      end;
      VLoad.Columns := VLoad.Columns + [VLoadCol];
    end;
    if VLoad.From = RG_FROM_SOURCE then
      for VCount in pInput.RowCounts do
        if VCount.Table = VTable.Name then
          VLoad.ExpectedRows := VCount.Rows;
    Result := Result + [VLoad];
  end;
end;

function LoadJson(const pLoads: TArray<TRgLoad>): string;
var
  VLoad: TRgLoad;
  VCol: TRgLoadColumn;
  VLines, VCols: TArray<string>;
begin
  VLines := nil;
  for VLoad in pLoads do
  begin
    VCols := nil;
    for VCol in VLoad.Columns do
      VCols := VCols + ['{"name": ' + JsonStr(VCol.Name) + ', "expr": ' + (if VCol.Expression = '' then 'null'
        else JsonStr(VCol.Expression)) + '}'];
    VLines := VLines + ['    {"table": ' + JsonStr(VLoad.Table) + ', "from": ' + JsonStr(VLoad.From) + ', "expected_rows": '
      + (if VLoad.ExpectedRows < 0 then 'null' else IntToStr(VLoad.ExpectedRows)) + ', "order_by": ' + JsonList(VLoad.OrderBy)
      + ', "identity_always": ' + JsonBool(VLoad.IdentityAlways)
      + (if VLoad.NoneKey = '' then '' else ', "none_key": ' + JsonStr(VLoad.NoneKey)) + ',' + CRLF + '     "columns": [' + string.Join(', ', VCols) + ']}'];
  end;
  Result := '{' + CRLF + '  "format": "drag-lint regen-load 1",' + CRLF + '  "tables": [' + CRLF
    + string.Join(',' + CRLF, VLines) + (if Length(VLines) > 0 then CRLF else '') + '  ]' + CRLF + '}' + CRLF;
end;

function RestartLines(const pModel: TFbSchemaModel): TArray<string>;
var
  VGenerator: TFbGenerator;
  VCol: TFbColumn;
begin
  Result := ['drag-lint repo regen-plan: 60-generators -- values are computed by regen-build after the load, so this',
    'file holds the formula only (spec section 3): RESTART WITH max(source current value, highest value already used)'];
  for VGenerator in pModel.GeneratorFacts do
    Result := Result + [Format('ALTER SEQUENCE %s RESTART WITH max(source current value of %s)', [QuoteName(VGenerator.Name),
      VGenerator.Name])];
  for VCol in pModel.Columns do
    if VCol.Identity <> fiNone then
      Result := Result + [Format('ALTER TABLE %s ALTER COLUMN %s RESTART WITH max(%s) (identity)', [QuoteName(VCol.TableName),
        QuoteName(VCol.ColumnName), QuoteName(VCol.ColumnName)])];
end;

function ProceduralFile(const pInput: TRgPlanInput; const pName, pTitle: string; const pStatements: TArray<string>): TRgPlanFile;
var
  VHeader: string;
begin
  VHeader := '-- drag-lint repo regen-plan: ' + pTitle + CRLF;
  if not pInput.HasProcedural then
    Exit(MakeFile(pName, VHeader + '-- no procedural extract: no --source was given' + CRLF, nil));
  Result := MakeFile(pName, VHeader + ScriptText(pStatements), pStatements);
end;

function CommentStatementsOf(const pInput: TRgPlanInput; const pModel: TFbSchemaModel): TArray<string>;
var
  VStatement: string;
begin
  Result := SchemaCommentStatements(pModel);
  if pInput.HasProcedural then
    for VStatement in CommentStatements(pInput.Procedural) do
      if not Contains(Result, VStatement) then
        Result := Result + [VStatement];
end;

function ComputedOf(const pModel: TFbSchemaModel): TArray<string>;
var
  VTable: TFbTable;
begin
  Result := nil;
  for VTable in pModel.Tables do
    Result := Result + ComputedStatements(VTable.Name, pModel);
end;

function DomainStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  VDomain: TFbDomain;
begin
  Result := nil;
  for VDomain in pModel.Domains do
    Result := Result + [DomainStatement(VDomain)];
end;

function TableStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  VTable: TFbTable;
begin
  Result := nil;
  for VTable in pModel.Tables do
    Result := Result + [CreateTableStatement(VTable, pModel)];
end;

function SequenceStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  VGenerator: TFbGenerator;
begin
  Result := nil;
  for VGenerator in pModel.GeneratorFacts do
    Result := Result + [SequenceStatement(VGenerator)];
end;

function IndexStatementsOf(const pModel: TFbSchemaModel): TArray<string>;
var
  VIndex: TFbIndex;
begin
  Result := nil;
  for VIndex in pModel.Indices do
    Result := Result + IndexStatements(VIndex);
end;

function ReportText(const pInput: TRgPlanInput; const pPlan: TRgPlan; const pDropped: TArray<string>): string;
var
  VLines: TArray<string>;
  VChange: TRgChange;
  VLoad: TRgLoad;
  VText: string;
begin
  VText := '(none: tables are created from the repository and loaded from seeds)';
  if pInput.HasSource then
    VText := pInput.SourceName;
  VLines := ['drag-lint repo regen-plan report', '', 'repository: ' + pInput.RepoName, 'source: ' + VText,
    Format('changes: %d, BLOCKED: %d', [Length(pPlan.Changes), pPlan.BlockedCount]), ''];
  for VChange in pPlan.Changes do
    if VChange.Blocked then
    begin
      VText := 'not selected: the source shape is kept';
      if VChange.Selected then
        VText := 'SELECTED: applied';
      VLines := VLines + [Format('BLOCKED %s -- %s; %s (%s)', [VChange.Id, VChange.Reason, VText, VChange.Detail])];
    end;
  for VChange in pPlan.Changes do
    if not VChange.Blocked then
    begin
      VText := 'skip';
      if VChange.Selected then
        VText := 'apply';
      VLines := VLines + [Format('%s %s (%s)', [VText, VChange.Id, VChange.Detail])];
    end;
  if Length(pDropped) > 0 then
  begin
    VLines := VLines + ['', 'dropped data, written by regen-build before the build (spec 5.3):'];
    for VText in pDropped do
      VLines := VLines + ['  dropped\' + VText + '.csv'];
  end;
  { v166 RG-C: procedural objects with a skip reason and grants onto / to dropped objects are listed too }
  var VLeftOut: TArray<string> := pPlan.Skipped + pInput.Procedural.LeftOut;
  for var VObject in pInput.Procedural.Objects do
    if VObject.SkipReason <> '' then
      VLeftOut := VLeftOut + [ObjectKey(VObject) + ': not recreated -- ' + VObject.SkipReason];
  if Length(VLeftOut) > 0 then
  begin
    VLines := VLines + ['', 'left out:'];
    for VText in VLeftOut do
      VLines := VLines + ['  ' + VText];
  end;
  VLines := VLines + ['', 'load:'];
  for VLoad in pPlan.Loads do
  begin
    VText := '';
    if VLoad.ExpectedRows >= 0 then
      VText := Format(', %d rows', [VLoad.ExpectedRows]);
    if VLoad.NoneKey <> '' then
      VText := VText + ', none record where ' + VLoad.NoneKey;
    VLines := VLines + [Format('  %s from %s%s', [VLoad.Table, VLoad.From, VText])];
  end;
  VLines := VLines + ['', 'users and other server-level objects are not created (spec 3, 80-grants); the hook statements',
    'and the dropped-data CSV files are written by regen-build (RG-PUMP).'];
  Result := string.Join(CRLF, VLines) + CRLF;
end;

function PlanJson(const pInput: TRgPlanInput; const pPlan: TRgPlan; const pHash: string): string;
var
  VLines, VSteps: TArray<string>;
  VChange: TRgChange;
  VFile: TRgPlanFile;
  VStep: Integer;
begin
  VLines := nil;
  for VChange in pPlan.Changes do
    VLines := VLines + [Format('    {"id": %s, "kind": %s, "blocked": %s, "selected": %s, "reason": %s, "detail": %s}',
      [JsonStr(VChange.Id), JsonStr(ChangeKindText(VChange.Kind)), JsonBool(VChange.Blocked), JsonBool(VChange.Selected),
      JsonStr(VChange.Reason), JsonStr(VChange.Detail)])];
  VSteps := nil;
  VStep := 0;
  for VFile in pPlan.Files do
    if VFile.Name.EndsWith('.sql') or (VFile.Name = RG_FILE_LOAD) then
    begin
      Inc(VStep);
      VSteps := VSteps + [Format('    {"step": %d, "file": %s, "statements": %d}', [VStep, JsonStr(VFile.Name),
        Length(VFile.Statements)])];
    end;
  Result := '{' + CRLF + '  "format": "drag-lint regen-plan 1",' + CRLF + '  ' + HASH_KEY + pHash + '",' + CRLF
    + '  "repository": ' + JsonStr(pInput.RepoName) + ',' + CRLF
    + '  "repository_facts_hash": ' + JsonStr(THashSHA2.GetHashString(SchemaFactsText(pInput.Repo))) + ',' + CRLF
    + '  "source": ' + (if pInput.HasSource then JsonStr(pInput.SourceName) else 'null') + ',' + CRLF
    + '  "source_facts_hash": ' + (if pInput.HasSource then JsonStr(THashSHA2.GetHashString(SchemaFactsText(pInput.Source)))
      else 'null') + ',' + CRLF
    + '  "selection": ' + JsonStr(if Trim(pInput.Select) = '' then SELECT_ALL else pInput.Select) + ',' + CRLF
    + '  "blocked": ' + IntToStr(pPlan.BlockedCount) + ',' + CRLF
    + '  "changes": [' + CRLF + string.Join(',' + CRLF, VLines) + (if Length(VLines) > 0 then CRLF else '') + '  ],' + CRLF
    + '  "steps": [' + CRLF + string.Join(',' + CRLF, VSteps) + CRLF + '  ]' + CRLF + '}' + CRLF;
end;

function PlanHashOf(const pFiles: TArray<TRgPlanFile>): string;
var
  VFile: TRgPlanFile;
  VSorted: TArray<TRgPlanFile>;
  VHash: THashSHA2;
begin
  VSorted := Copy(pFiles);
  TArray.Sort<TRgPlanFile>(VSorted, TComparer<TRgPlanFile>.Construct(
    function(const pLeft, pRight: TRgPlanFile): Integer
    begin
      Result := CompareStr(pLeft.Name, pRight.Name);
    end));
  VHash := THashSHA2.Create;
  for VFile in VSorted do
    if VFile.Name <> RG_FILE_PLAN then
      VHash.Update(TEncoding.ASCII.GetBytes(VFile.Name + #10 + VFile.Text + #10));
  Result := LowerCase(VHash.HashAsString);
end;

function NoneFile(const pNone: TArray<TRgNoneInsert>): TRgPlanFile;
var
  VStatements: TArray<string>;
begin
  VStatements := nil;
  for var VInsert: TRgNoneInsert in pNone do
    VStatements := VStatements + [VInsert.Statement];
  Result := SqlFile(RG_FILE_NONE, '35-none-records (after the load, before the keys; a row the load brought stays as it is)', VStatements);
end;

function LostCharactersOf(const pFile: string; const pStatements: TArray<string>): TArray<string>;
const
  SHOWN = 100;
begin
  Result := nil;
  for var VStatement: string in pStatements do
  begin
    var VOneLine: string := string.Join(' ', VStatement.Split([#13, #10], TStringSplitOptions.ExcludeEmpty));
    var VWritten: string := AsciiOnly(VOneLine);
    if VWritten <> VOneLine then
      Result := Result + [pFile + ': ' + Copy(VWritten, 1, SHOWN)];
  end;
end;

function BuildRegenPlan(const pInput: TRgPlanInput): TRgPlan;
var
  VPlanner: TPlanner;
  VDropped: TArray<string>;
  VFiles: TArray<TRgPlanFile>;
  VByteChanges: TArray<string>;
  VByteReport: string;
  VLostReport: string;
  VNone: TArray<TRgNoneInsert>;
  VNoneLeft: TArray<string>;
begin
  VPlanner := TPlanner.Create(pInput);
  try
    Result := VPlanner.Run;
    VDropped := VPlanner.FDropped.ToArray;
  finally
    VPlanner.Free;
  end;
  { v250 ORMDDL25: a number written into a one-byte binary column is a byte (x'00'), not the character '0' }
  Result.Target := ByteLiteralModel(Result.Target, VByteChanges);
  Result.ByteLiterals := VByteChanges;
  VByteReport := '';
  if Length(VByteChanges) > 0 then
    VByteReport := #13#10'byte literals (one-byte binary columns):'#13#10'  ' + string.Join(#13#10'  ', VByteChanges) + #13#10;
  Result.Loads := BuildLoads(pInput, Result);
  VNone := NoneRecordStatements(Result.Target, pInput.NoneRecords, VNoneLeft);
  Result.Skipped := Result.Skipped + VNoneLeft;
  for var i: Integer := 0 to High(Result.Loads) do
    for var VInsert: TRgNoneInsert in VNone do
      if VInsert.Table = Result.Loads[i].Table then
        Result.Loads[i].NoneKey := VInsert.KeyTest;
  VFiles := [
    MakeFile(F_DATABASE, SqlFileText(['drag-lint repo regen-plan: 00-database -- options as comments only, regen-build',
      'creates the database through the provider, never by script.', 'source: ' + (if pInput.HasSource then pInput.SourceName
      else '(none)'), 'SQL dialect 3, page size and default character set: those of the source, read at build time.'], nil), nil),
    SqlFile(F_DOMAINS, '10-domains', DomainStatementsOf(Result.Target)),
    SqlFile(F_TABLES, '20-tables (stored columns only: keys, checks and computed columns come later)', TableStatementsOf(Result.Target)),
    SqlFile(F_GENERATORS, '25-generators (values are set in step 60)', SequenceStatementsOf(Result.Target)),
    MakeFile(RG_FILE_LOAD, LoadJson(Result.Loads), nil),
    SqlFile(F_KEYS, '40-keys (primary keys, then unique)', ConstraintsOfKind(Result.Target, KIND_PK)
      + ConstraintsOfKind(Result.Target, KIND_UNIQUE)),
    SqlFile(F_COMPUTED, '45-computed', ComputedOf(Result.Target)),
    SqlFile(F_CHECKS, '50-checks', ConstraintsOfKind(Result.Target, KIND_CHECK)),
    SqlFile(F_FKS, '55-fks', ConstraintsOfKind(Result.Target, KIND_FK)),
    SqlFile(F_INDICES, '57-indices', IndexStatementsOf(Result.Target)),
    MakeFile(F_RESTART, SqlFileText(RestartLines(Result.Target), nil), nil),
    ProceduralFile(pInput, F_PROCEDURAL, '70-procedural (empty-body pass first)', ProceduralStatements(pInput.Procedural)),
    ProceduralFile(pInput, F_GRANTS, '80-grants (roles, grants; users are server-level)', GrantStatements(pInput.Procedural)),
    SqlFile(F_COMMENTS, '90-comments', CommentStatementsOf(pInput, Result.Target)),
    MakeFile(RG_FILE_FACTS, SchemaFactsText(Result.Target), nil)];
  if VNone <> nil then
    VFiles := VFiles + [NoneFile(VNone)];
  Result.LostCharacters := nil;
  for var VFile: TRgPlanFile in VFiles do
    Result.LostCharacters := Result.LostCharacters + LostCharactersOf(VFile.Name, VFile.Statements);
  VLostReport := '';
  if Result.LostCharacters <> nil then
    VLostReport := #13#10'statements with a character above 127 (written as ?, correct them before the build):'#13#10'  ' +
      string.Join(#13#10'  ', Result.LostCharacters) + #13#10;
  VFiles := VFiles + [MakeFile(RG_FILE_REPORT, ReportText(pInput, Result, VDropped) + VByteReport + VLostReport, nil)];
  TArray.Sort<TRgPlanFile>(VFiles, TComparer<TRgPlanFile>.Construct(
    function(const pLeft, pRight: TRgPlanFile): Integer
    begin
      Result := CompareStr(pLeft.Name, pRight.Name);
    end));
  Result.Files := VFiles;
  Result.Hash := PlanHashOf(VFiles);
  Result.Files := Result.Files + [MakeFile(RG_FILE_PLAN, PlanJson(pInput, Result, Result.Hash), nil)];
end;

function FindPlanFile(const pPlan: TRgPlan; const pName: string; out pFile: TRgPlanFile): Boolean;
var
  VFile: TRgPlanFile;
begin
  for VFile in pPlan.Files do
    if VFile.Name = pName then
    begin
      pFile := VFile;
      Exit(True);
    end;
  pFile := Default(TRgPlanFile);
  Result := False;
end;

procedure WriteRegenPlan(const pPlan: TRgPlan; const pDir: string);
var
  VFile: TRgPlanFile;
begin
  if TFile.Exists(TPath.Combine(pDir, RG_FILE_JOURNAL)) then
    raise ERgPlanError.CreateFmt('%s holds %s: a build has started from this plan; write the new plan elsewhere',
      [pDir, RG_FILE_JOURNAL]);
  CreateFolderIfMissing(pDir);
  for VFile in pPlan.Files do
    TFile.WriteAllBytes(TPath.Combine(pDir, VFile.Name), TEncoding.ASCII.GetBytes(VFile.Text));
end;

function CheckPlanDir(const pDir: string; out pHash: string): Boolean;
var
  VPlanText, VName, VPath: string;
  VStart, VEnd: Integer;
  VFiles: TArray<TRgPlanFile>;
begin
  pHash := '';
  VPath := TPath.Combine(pDir, RG_FILE_PLAN);
  if not TFile.Exists(VPath) then
    Exit(False);
  VPlanText := TEncoding.ASCII.GetString(TFile.ReadAllBytes(VPath));
  VStart := Pos(HASH_KEY, VPlanText);
  if VStart = 0 then
    Exit(False);
  Inc(VStart, Length(HASH_KEY));
  VEnd := PosEx('"', VPlanText, VStart);
  pHash := Copy(VPlanText, VStart, VEnd - VStart);
  VFiles := nil;
  for VName in HASHED_FILES do
  begin
    VPath := TPath.Combine(pDir, VName);
    if not TFile.Exists(VPath) then
      Exit(False);
    VFiles := VFiles + [MakeFile(VName, TEncoding.ASCII.GetString(TFile.ReadAllBytes(VPath)), nil)];
  end;
  for VName in OPTIONAL_FILES do
  begin
    VPath := TPath.Combine(pDir, VName);
    if TFile.Exists(VPath) then
      VFiles := VFiles + [MakeFile(VName, TEncoding.ASCII.GetString(TFile.ReadAllBytes(VPath)), nil)];
  end;
  Result := (pHash <> '') and (PlanHashOf(VFiles) = pHash);
end;

end.
