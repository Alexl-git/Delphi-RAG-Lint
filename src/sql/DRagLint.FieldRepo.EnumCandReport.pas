unit DRagLint.FieldRepo.EnumCandReport;

{ drag-lint 1.64 lane ENUMCAND -- E1 `repo enum-candidates`: across one or more project indexes, which
  columns (and properties / fields) are really enums. Read-only: the project index DBs, the field
  repository and the source files are only read. Evidence per candidate:
    (a) code  -- DRagLint.FieldRepo.EnumCand over every indexed unit: the closed literal set the code
                 compares / tests / case's / assigns, the sites, the taints;
    (b) dfm   -- a data-aware control or grid column bound to the field with a fixed value list
                 (Values.Strings, Items.Strings, Properties.Items Value / Description);
    (c) type  -- the column's SQL type from the field repository (DL_FIELDS_INFO), the index's Firebird
                 snapshot (fb_columns) or, with --connection, the database itself: CHAR(1..2), SMALLINT,
                 D_BYTETAG; plus a name hint (*CODE, *TYPE*, *STATUS*, *KIND*, *STATE*);
    (d) db    -- with --connection (DRagLint.FieldRepo.EnumCandDb): distinct values + counts per column
                 in a read-only snapshot transaction, and the values outside the code / DFM set.
  A site maps to a COLUMN through the facts the index already holds: the literal field name of a
  FieldByName / ['X'] subject, a ds_field_accesses row inside the operand (a persistent TField through
  its DFM FieldName), else to the resolved symbol (refs) -- no new extraction.

  E4 (the helper generator, lane ENUMGEN) consumes TEnumCandidate or the JSON of ToJson
  (format "enum-candidates/1"; see the lane report for the field list). }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.FieldRepo.EnumCand
  ;

const
  /// <summary>The JSON format tag of ToJson.</summary>
  ENUM_CAND_FORMAT = 'enum-candidates/1';
  /// <summary>Identity prefix of a column found by name (FIELD:STATUS).</summary>
  ENUM_ID_FIELD = 'FIELD:';
  /// <summary>Identity prefix of a resolved field / property / variable (SYM:Unit.TClass.FStatus).</summary>
  ENUM_ID_SYMBOL = 'SYM:';
  /// <summary>Identity prefix of a persistent TField the DFM does not name a column for (COMP:QSTATUS).</summary>
  ENUM_ID_COMPONENT = 'COMP:';
  /// <summary>Identity prefix of an unresolved subject, unit-local (TEXT:Unit:key).</summary>
  ENUM_ID_TEXT = 'TEXT:';
  /// <summary>Score at or above which a candidate is "high".</summary>
  ENUM_SCORE_HIGH = 6;
  /// <summary>Score at or above which a candidate is "medium"; below is "low".</summary>
  ENUM_SCORE_MEDIUM = 3;
  /// <summary>Lowest score Score keeps (one weak code use alone is not reported).</summary>
  ENUM_SCORE_KEEP = 2;
  /// <summary>Most distinct database values read per column; one more marks the column capped (not an enum).</summary>
  ENUM_DB_MAX_DISTINCT = 64;
  /// <summary>Most distinct database values that still count as enum evidence.</summary>
  ENUM_DB_ENUM_DISTINCT = 16;

type
  /// <summary>One code site of a candidate.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.CandidateJson (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.ScoreCode (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddSubject (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText (DRagLint.FieldRepo.EnumCandReport.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandSiteRef = record
    /// <summary>Source file as the index stores it.</summary>
    FilePath: string;
    /// <summary>1-based line of the subject.</summary>
    Line: Integer;
    /// <summary>1-based character column of the subject.</summary>
    Col: Integer;
    /// <summary>How the literals meet the subject.</summary>
    Kind: TEnumSiteKind;
    /// <summary>Code values of the site.</summary>
    Values: TArray<string>;
  end;

  /// <summary>A fixed value list of one DFM control or grid column bound to the field.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.CandidateJson (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddDfmLists (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandidate.AllValues (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText (DRagLint.FieldRepo.EnumCandReport.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandDfmList = record
    /// <summary>The .dfm as the index stores it.</summary>
    FilePath: string;
    /// <summary>Component name.</summary>
    Component: string;
    /// <summary>Component class.</summary>
    ComponentClass: string;
    /// <summary>1-based line of the binding property.</summary>
    Line: Integer;
    /// <summary>Stored values (Values.Strings, item Value; else the item texts), in list order.</summary>
    Values: TArray<string>;
    /// <summary>Captions in list order (Items.Strings next to Values.Strings, item Description / Caption); may be nil.</summary>
    Captions: TArray<string>;
  end;

  /// <summary>One database value of a column and how many rows hold it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandDb.ReadValues (DRagLint.FieldRepo.EnumCandDb.pas), DRagLint.FieldRepo.EnumCandReport.DbValuesJson (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.DbValuesText (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.ScoreDb (DRagLint.FieldRepo.EnumCandReport.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCandDb, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandDbValue = record
    /// <summary>The value as text (CHAR right-trimmed); '' with IsNull for NULL.</summary>
    Value: string;
    /// <summary>Rows holding it.</summary>
    Count: Int64;
  end;

  /// <summary>One column a candidate maps to, with its type and (with --connection) its database values.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas) ?, DRagLint.FieldRepo.EnumCandDb.AddDbColumns (DRagLint.FieldRepo.EnumCandDb.pas), DRagLint.FieldRepo.EnumCandDb.ReadValues (DRagLint.FieldRepo.EnumCandDb.pas) ?, DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddIndexColumns (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddRepoColumns (DRagLint.FieldRepo.EnumCandReport.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EnumCandDb, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandColumn = record
    /// <summary>Table name, upper case.</summary>
    TableName: string;
    /// <summary>SQL type as text: CHAR(1), VARCHAR(2), SMALLINT ...; '' when unknown.</summary>
    SqlType: string;
    /// <summary>Domain (field source) name; '' when unknown.</summary>
    Domain: string;
    /// <summary>Length in characters for a CHAR / VARCHAR column, 0 otherwise or when unknown.</summary>
    CharLength: Integer;
    /// <summary>True when the repository already marks the column ISENUM.</summary>
    IsEnum: Boolean;
    /// <summary>The repository ENUMTYPE; '' when none.</summary>
    EnumType: string;
    /// <summary>Where the type came from: 'repo', 'index' or 'database'.</summary>
    Source: string;
    /// <summary>True when the database values were read.</summary>
    DbChecked: Boolean;
    /// <summary>Distinct non-NULL values, most rows first (at most ENUM_DB_MAX_DISTINCT).</summary>
    DbValues: TArray<TEnumCandDbValue>;
    /// <summary>Rows holding NULL.</summary>
    DbNulls: Int64;
    /// <summary>True when the column holds more than ENUM_DB_MAX_DISTINCT distinct values.</summary>
    DbCapped: Boolean;
    /// <summary>Database values outside the candidate's code / DFM set (reported, never mapped: owner rule).</summary>
    OutOfSet: TArray<TEnumCandDbValue>;
    /// <summary>A read error of this column's values ('' when none).</summary>
    DbError: string;
  end;

  /// <summary>One enum candidate: a column (by field name), a resolved symbol, or an unresolved unit-local subject.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandDb.pas) ?, DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas) ?, DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas) ?, DRagLint.FieldRepo.EnumCandDb.AddDbColumns (DRagLint.FieldRepo.EnumCandDb.pas) ?, DRagLint.FieldRepo.EnumCandReport.TCollectRun.IndexOf (DRagLint.FieldRepo.EnumCandReport.pas) (+18 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumCand, DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumCandDb, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandidate = record
    /// <summary>FIELD:NAME, SYM:qualified.name, COMP:name or TEXT:unit:key (see the ENUM_ID_* constants).</summary>
    Identity: string;
    /// <summary>Upper-case column name of a FIELD: candidate, else ''.</summary>
    FieldName: string;
    /// <summary>The subject as written at its first code site (or the DFM component of a DFM-only candidate).</summary>
    Shown: string;
    /// <summary>Kind of the code values.</summary>
    LitKind: TEnumLitKind;
    /// <summary>Distinct code values of all code sites, first-seen order.</summary>
    CodeValues: TArray<string>;
    /// <summary>The code sites.</summary>
    Sites: TArray<TEnumCandSiteRef>;
    /// <summary>Taints summed over all units (see DRagLint.FieldRepo.EnumCand).</summary>
    Taints: Integer;
    /// <summary>Arithmetic uses summed over all units.</summary>
    Arith: Integer;
    /// <summary>Assignments from a non-literal summed over all units.</summary>
    OpaqueWrites: Integer;
    /// <summary>The DFM value lists bound to the field.</summary>
    DfmLists: TArray<TEnumCandDfmList>;
    /// <summary>The columns of that name (repository, index snapshot or database).</summary>
    Columns: TArray<TEnumCandColumn>;
    /// <summary>True when the name matches *CODE, *TYPE*, *STATUS*, *KIND* or *STATE*.</summary>
    NameHint: Boolean;
    /// <summary>Evidence score (see Score).</summary>
    Score: Integer;
    /// <summary>'high', 'medium' or 'low'.</summary>
    Confidence: string;
    /// <summary>One short reason per evidence item, in score order.</summary>
    Reasons: TArray<string>;
    /// <summary>The code values followed by the DFM values not among them.</summary>
    /// <returns>The candidate's whole known value set, first-seen order.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCandReport.CandidateJson (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.ScoreDb (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.SingleValued (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText (DRagLint.FieldRepo.EnumCandReport.pas)</para>
    /// <para>Calls: Copy, DRagLint.FieldRepo.EnumCandReport.AddDistinct</para>
    /// <para>Reads: CodeValues, DfmLists</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.AddDistinct"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AllValues: TArray<string>;
  end;

  /// <summary>What Collect reads.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas) ?, DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.Create (DRagLint.FieldRepo.EnumCandReport.pas) ?, DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Collect (DRagLint.FieldRepo.EnumCandReport.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumCand, DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandOptions = record
    /// <summary>Project index DBs (SQLite); at least one.</summary>
    ProjectDbs: TArray<string>;
    /// <summary>A field repository file (.dlrepo, SQLite) for the column types; '' = none.</summary>
    RepoFile: string;
    /// <summary>Upper-case column names to keep; nil = all.</summary>
    Fields: TArray<string>;
    /// <summary>Keep subjects rooted in a local variable / parameter too (TEXT: candidates).</summary>
    IncludeLocals: Boolean;
  end;

  /// <summary>Counters of one Collect run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EnumCandReport.pas) ?, DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas) ?, DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas) ?, DRagLint.FieldRepo.EnumCandReport.TCollectRun.Create (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Collect (DRagLint.FieldRepo.EnumCandReport.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumCand, DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandStats = record
    /// <summary>Units parsed.</summary>
    Units: Integer;
    /// <summary>Units listed by an index but not on disk (skipped).</summary>
    Missing: Integer;
    /// <summary>Subjects with at least one code site.</summary>
    Subjects: Integer;
  end;

  /// <summary>E1: collects, scores and prints the enum candidates of one or more project indexes.</summary>
  /// <remarks>
  /// Stateless; class methods only. Read-only on every input. Not thread-safe (uses the shared parse cache).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas), DRagLint.FieldRepo.EnumCandDb.AddDbColumns (DRagLint.FieldRepo.EnumCandDb.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddIndexColumns (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddRepoColumns (DRagLint.FieldRepo.EnumCandReport.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEnumCand, DRagLint.CLI.RepoEnumGen, DRagLint.FieldRepo.EnumCandDb, DRagLint.FieldRepo.EnumCandReport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEnumCandReport = class
  public
    /// <summary>Evidence (a), (b) and (c) of every subject and DFM value list of the indexes, scored.</summary>
    /// <param name="AOptions">The inputs.</param>
    /// <param name="AStats">Out: counters.</param>
    /// <returns>Every candidate, NOT scored yet: add the database values with TEnumCandDb.Fill when wanted,
    /// then call Score (which drops the ones without positive evidence and sorts).</returns>
    /// <exception cref="Exception">Raised when an index or the repository cannot be opened.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCandReport.TCollectRun.Create, DRagLint.FieldRepo.EnumCandReport.TCollectRun.Run</para>
    /// <para>Returns: LRun.Run</para>
    /// <para>Mutates: AStats (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TCollectRun.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TCollectRun.Run"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.FbTypeText"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Score"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToJson"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Collect(const AOptions: TEnumCandOptions; out AStats: TEnumCandStats): TArray<TEnumCandidate>; static;
    /// <summary>(Re)computes Score, Confidence, Reasons and each column's OutOfSet, drops candidates scoring below
    /// ENUM_SCORE_KEEP and candidates with exactly one distinct value (an enum needs two), and sorts best first.</summary>
    /// <param name="ACands">Candidates; replaced by the kept ones.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCandReport.ScoreOne, DRagLint.FieldRepo.EnumCandReport.SingleValued, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Sort/1, System.Generics.Collections.TList.ToArray, System.SysUtils.CompareText/2</para>
    /// <para>Mutates: ACands (var)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.ScoreOne"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.SingleValued"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Sort"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Score(var ACands: TArray<TEnumCandidate>); static;
    /// <summary>The candidates as one JSON object (format ENUM_CAND_FORMAT).</summary>
    /// <param name="ACands">Scored candidates.</param>
    /// <param name="AStats">Counters of the run.</param>
    /// <returns>{"format":..,"units":..,"candidates":[..]}.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas), DRagLint.CLI.RepoEnumGen.CollectJson (DRagLint.CLI.RepoEnumGen.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCandReport.CandidateJson, DRagLint.FieldRepo.EnumCandReport.JsonStr, System.SysUtils.Format/2</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.CandidateJson"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.JsonStr"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Collect"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.FbTypeText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ToJson(const ACands: TArray<TEnumCandidate>; const AStats: TEnumCandStats): string; static;
    /// <summary>The candidates as text, one block per candidate.</summary>
    /// <param name="ACands">Scored candidates.</param>
    /// <param name="AStats">Counters of the run.</param>
    /// <returns>Lines ending in CRLF.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoEnumCand.RunRepoEnumCandVerb (DRagLint.CLI.RepoEnumCand.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText, DRagLint.FieldRepo.EnumCandReport.DbValuesText, DRagLint.FieldRepo.EnumCandReport.TEnumCandidate.AllValues, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: LBuilder.ToString</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.FieldRepo.EnumCand.TEnumCandScan.ValuesText"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.DbValuesText"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandidate.AllValues"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ToText(const ACands: TArray<TEnumCandidate>; const AStats: TEnumCandStats): string; static;
    /// <summary>The SQL type text of a Firebird RDB$FIELD_TYPE code.</summary>
    /// <param name="AFieldType">RDB$FIELD_TYPE.</param>
    /// <param name="ACharLength">Length in characters (CHAR / VARCHAR), else ignored.</param>
    /// <returns>CHAR(n), VARCHAR(n), SMALLINT, INTEGER, BIGINT, BOOLEAN, ... or 'TYPE n'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.EnumCandDb.AddDbColumns (DRagLint.FieldRepo.EnumCandDb.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddIndexColumns (DRagLint.FieldRepo.EnumCandReport.pas), DRagLint.FieldRepo.EnumCandReport.TCollectRun.AddRepoColumns (DRagLint.FieldRepo.EnumCandReport.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Returns: 'SMALLINT'; 'INTEGER'; 'BIGINT'; 'BOOLEAN'; Format('CHAR(%d)', [ACharLength]); Format('VARCHAR(%d)', [ACharLength]); Format('TYPE %d', [AFieldType])</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Collect"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.Score"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToJson"/>
    /// <seealso cref="DRagLint.FieldRepo.EnumCandReport.TEnumCandReport.ToText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FbTypeText(AFieldType, ACharLength: Integer): string; static;
  end;

implementation

uses
  System.Classes
  , System.StrUtils
  , System.Generics.Defaults
  , System.IOUtils
  , System.Math
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , FireDAC.Stan.Def
  , FireDAC.Stan.Async
  , FireDAC.DApt
  , FireDAC.Phys.SQLite
  , FireDAC.Phys.SQLiteDef
  , FireDAC.Stan.ExprFuncs
  , DRagLint.Diagnostics.ParseCache
  ;

const
  BIND_PROPS = '''DataField'', ''DataBinding.FieldName''';
  LIST_PROPS: array[0..4] of string = ('Values.Strings', 'Items.Strings', 'Properties.Values.Strings',
    'Properties.Items.Strings', 'Properties.Items');
  NAME_HINTS: array[0..3] of string = ('TYPE', 'STATUS', 'KIND', 'STATE');
  NAME_HINT_SUFFIX = 'CODE';
  DOMAIN_BYTETAG = 'BYTETAG';
  ENUM_CHAR_MAX = 2;
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_BIGINT = 16;
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  FB_BOOLEAN = 23;
  FB_UTF8_BYTES = 4;
  PARSE_CACHE_BATCH = 200;
  SCORE_CODE = 3;
  SCORE_CODE_WEAK = 1;
  MIN_INT_VALUES = 3;
  SCORE_TAINT = -3;
  SCORE_DFM = 2;
  SCORE_TYPE = 2;
  SCORE_NAME = 1;
  SCORE_DB = 2;
  SCORE_DB_MANY = -3;
  CONF_HIGH = 'high';
  CONF_MEDIUM = 'medium';
  CONF_LOW = 'low';
  SITE_WORDS: array[TEnumSiteKind] of string = ('compare', 'in', 'case', 'assign');
  KIND_WORDS: array[TEnumLitKind] of string = ('none', 'text', 'integer', 'mixed');
  CRLF = #13#10;
  SOURCE_REPO = 'repo';
  SOURCE_INDEX = 'index';
  SOURCE_DATABASE = 'database';
  FB_TEXT_SMALLINT = 'SMALLINT';
  FB_TEXT_CHAR = 'CHAR';
  JSON_PRINTABLE_MIN = $20;
  JSON_PRINTABLE_MAX = $7E;
  JSON_HEX_DIGITS = 4;

type
  { A ds_field_accesses row of one file. }
  TDsRow = record
    Line, Col: Integer;
    FieldName, FieldText: string;
  end;

  { A resolved ref of one file. }
  TRefRow = record
    Line, StartCol, EndCol: Integer;
    QName: string;
  end;

  { Builds the candidates of one Collect run. }
  TCollectRun = class  // dl:ok high-response@bb3b -- REVIEWED 2026-12-02 v164 ENUMCAND: one private E1 run object; the evidence readers share its candidate list and lookups
  private
    FOptions: TEnumCandOptions;
    FCands: TDictionary<string, Integer>;
    FList: TList<TEnumCandidate>;
    FSeen: TDictionary<string, Boolean>;
    FPersistent: TDictionary<string, string>;
    FStats: TEnumCandStats;
    function Wanted(const AField: string): Boolean;
    function IndexOf(const AIdentity: string): Integer;
    procedure LoadPersistentFields(ADb: TFDConnection);
    class procedure LoadFileFacts(ADb: TFDConnection; AFileId: Int64; ADs: TList<TDsRow>; ARefs: TList<TRefRow>); static;
    function PersistentColumn(const AName: string): string;
    function DsIdentity(const AFile: string; const ASite: TEnumSite; ADs: TList<TDsRow>; out AField: string): string;
    function RefIdentity(const AFile: string; const ASite: TEnumSite; ARefs: TList<TRefRow>; out AField: string): string;
    function IdentityOf(const AFile: string; const ASubject: TEnumSubject; const ASite: TEnumSite;
      ADs: TList<TDsRow>; ARefs: TList<TRefRow>; out AField: string): string;
    procedure AddSubject(const AFile: string; const ASubject: TEnumSubject; ADs: TList<TDsRow>; ARefs: TList<TRefRow>);
    procedure ScanDb(ADb: TFDConnection);
    procedure AddDfmLists(ADb: TFDConnection);
    procedure AddColumn(const AField: string; const ACol: TEnumCandColumn);
    procedure AddRepoColumns(ARepo: TFDConnection);
    procedure AddIndexColumns(ADb: TFDConnection);
  public
    constructor Create(const AOptions: TEnumCandOptions);
    destructor Destroy; override;
    function Run: TArray<TEnumCandidate>;
    property Stats: TEnumCandStats read FStats;
  end;

function OpenSqlite(const AFile: string): TFDConnection;
begin
  if not FileExists(AFile) then raise EFileNotFoundException.CreateFmt('no such file: %s', [AFile]);
  Result:= TFDConnection.Create(nil);
  try
    Result.DriverName:= 'SQLite';
    Result.Params.Values['Database']:= AFile;
    { read-write on purpose: a WAL file cannot be opened SQLITE_OPEN_READONLY without its -shm; nothing here writes }
    Result.LoginPrompt:= False;
    Result.Connected:= True;
  except
    Result.Free;
    raise;
  end;
end;

function HasTable(ADb: TFDConnection; const ATable: string): Boolean;
begin
  Result:= Integer(ADb.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = :n',
    [ATable])) > 0;
end;

function NameHintOf(const AName: string): Boolean;
var
  LName: string;
begin
  LName:= UpperCase(AName);
  if LName.Contains('.') then LName:= Copy(LName, LastDelimiter('.', LName) + 1, MaxInt);
  Result:= LName.EndsWith(NAME_HINT_SUFFIX);
  for var LHint: string in NAME_HINTS do
    if LName.Contains(LHint) then Result:= True;
end;

function JsonStr(const AText: string): string;
var
  LBuilder: TStringBuilder;
begin
  LBuilder:= TStringBuilder.Create;
  try
    LBuilder.Append('"');
    for var LCh: Char in AText do
      case LCh of
        '"': LBuilder.Append('\"');
        '\': LBuilder.Append('\\');
        #8: LBuilder.Append('\b');
        #9: LBuilder.Append('\t');
        #10: LBuilder.Append('\n');
        #12: LBuilder.Append('\f');
        #13: LBuilder.Append('\r');
      else
        if not InRange(Ord(LCh), JSON_PRINTABLE_MIN, JSON_PRINTABLE_MAX) then LBuilder.Append('\u' + IntToHex(Ord(LCh), JSON_HEX_DIGITS))
        else LBuilder.Append(LCh);
      end;
    LBuilder.Append('"');
    Result:= LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

function JsonStrArray(const AItems: TArray<string>): string;
var
  LParts: TArray<string>;
begin
  LParts:= nil;
  for var LItem: string in AItems do LParts:= LParts + [JsonStr(LItem)];
  Result:= '[' + string.Join(',', LParts) + ']';
end;

function AddDistinct(const AList: TArray<string>; const AValue: string): TArray<string>;
begin
  Result:= AList;
  if IndexStr(AValue, Result) < 0 then Result:= Result + [AValue];
end;

{ TEnumCandidate }

function TEnumCandidate.AllValues: TArray<string>;
begin
  Result:= Copy(CodeValues);
  for var LList: TEnumCandDfmList in DfmLists do
    for var LValue: string in LList.Values do Result:= AddDistinct(Result, LValue);
end;

{ TCollectRun }

constructor TCollectRun.Create(const AOptions: TEnumCandOptions);
begin
  inherited Create;
  FOptions:= AOptions;
  FCands:= TDictionary<string, Integer>.Create;
  FList:= TList<TEnumCandidate>.Create;
  FSeen:= TDictionary<string, Boolean>.Create;
  FPersistent:= TDictionary<string, string>.Create;
  FStats:= Default(TEnumCandStats);
end;

destructor TCollectRun.Destroy;
begin
  FPersistent.Free;
  FSeen.Free;
  FList.Free;
  FCands.Free;
  inherited Destroy;
end;

function TCollectRun.Wanted(const AField: string): Boolean;
begin
  Result:= (FOptions.Fields = nil) or ((AField <> '') and (IndexText(AField, FOptions.Fields) >= 0));
end;

function TCollectRun.IndexOf(const AIdentity: string): Integer;
var
  LCand: TEnumCandidate;
begin
  if FCands.TryGetValue(AIdentity, Result) then Exit;
  LCand:= Default(TEnumCandidate);
  LCand.Identity:= AIdentity;
  LCand.LitKind:= elkNone;
  Result:= FList.Add(LCand);
  FCands.Add(AIdentity, Result);
end;

{ Persistent TFields of the DFMs: component name (upper) -> FieldName (upper). }
procedure TCollectRun.LoadPersistentFields(ADb: TFDConnection);
var
  LQuery: TFDQuery;
begin
  FPersistent.Clear;
  if not (HasTable(ADb, 'dfm_objects') and HasTable(ADb, 'dfm_properties')) then Exit;
  LQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ADb;
    LQuery.SQL.Text:= 'SELECT UPPER(o.name), UPPER(p.value_text) FROM dfm_objects o JOIN dfm_properties p ' +
      'ON p.file_id = o.file_id AND p.object_ordinal = o.ordinal WHERE p.name = ''FieldName'' AND p.parent = -1 ' +
      'AND o.class_name LIKE ''T%Field''';
    LQuery.Open;
    while not LQuery.Eof do
    begin
      FPersistent.AddOrSetValue(LQuery.Fields[0].AsString, LQuery.Fields[1].AsString);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

class procedure TCollectRun.LoadFileFacts(ADb: TFDConnection; AFileId: Int64; ADs: TList<TDsRow>; ARefs: TList<TRefRow>);
var
  LQuery: TFDQuery;
  LDs: TDsRow;
  LRef: TRefRow;
begin
  ADs.Clear;
  ARefs.Clear;
  LQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ADb;
    if HasTable(ADb, 'ds_field_accesses') then
    begin
      LQuery.SQL.Text:= 'SELECT line, col, UPPER(field_name), UPPER(field_text) FROM ds_field_accesses WHERE file_id = :f';
      LQuery.ParamByName('f').AsLargeInt:= AFileId;
      LQuery.Open;
      while not LQuery.Eof do
      begin
        LDs.Line:= LQuery.Fields[0].AsInteger;
        LDs.Col:= LQuery.Fields[1].AsInteger;
        LDs.FieldName:= LQuery.Fields[2].AsString;
        LDs.FieldText:= LQuery.Fields[3].AsString;
        ADs.Add(LDs);
        LQuery.Next;
      end;
      LQuery.Close;
    end;
    LQuery.SQL.Text:= 'SELECT r.end_line, r.start_col, r.end_col, s.qualified_name FROM refs r JOIN symbols s ' +
      'ON s.id = r.symbol_id WHERE r.file_id = :f AND r.start_line = r.end_line';
    LQuery.ParamByName('f').AsLargeInt:= AFileId;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      LRef.Line:= LQuery.Fields[0].AsInteger;
      LRef.StartCol:= LQuery.Fields[1].AsInteger;
      LRef.EndCol:= LQuery.Fields[2].AsInteger;
      LRef.QName:= LQuery.Fields[3].AsString;
      ARefs.Add(LRef);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

{ The persistent-field column of a component name (last dotted part), or ''. }
function TCollectRun.PersistentColumn(const AName: string): string;
begin
  var LLeaf: string:= UpperCase(Copy(AName, LastDelimiter('.', AName) + 1, MaxInt));
  if not FPersistent.TryGetValue(LLeaf, Result) then Result:= '';
end;

{ FIELD:/COMP: identity from the ds_field_accesses row inside the operand as written; '' when none. }
function TCollectRun.DsIdentity(const AFile: string; const ASite: TEnumSite; ADs: TList<TDsRow>; out AField: string): string;
begin
  Result:= '';
  AField:= '';
  var LFromLine: Integer:= Integer(ASite.OperandStart.row) + 1;
  var LToLine: Integer:= Integer(ASite.OperandEnd.row) + 1;
  var LFromCol: Integer:= TAstParseCache.CharCol(AFile, ASite.OperandStart);
  var LToCol: Integer:= TAstParseCache.CharCol(AFile, ASite.OperandEnd);
  for var LDs: TDsRow in ADs do
  begin
    var LBefore: Boolean:= (LDs.Line < LFromLine) or ((LDs.Line = LFromLine) and (LDs.Col < LFromCol));
    var LAfter: Boolean:= (LDs.Line > LToLine) or ((LDs.Line = LToLine) and (LDs.Col >= LToCol));
    if LBefore or LAfter or ((LDs.FieldName = '') and (LDs.FieldText = '')) then Continue;
    AField:= if LDs.FieldName <> '' then LDs.FieldName else PersistentColumn(LDs.FieldText);
    Result:= if AField <> '' then ENUM_ID_FIELD + AField else ENUM_ID_COMPONENT + UpperCase(Copy(LDs.FieldText,
      LastDelimiter('.', LDs.FieldText) + 1, MaxInt));
    Break;
  end;
end;

{ FIELD:/SYM: identity from the resolved ref that ends where the subject ends; '' when none. }
function TCollectRun.RefIdentity(const AFile: string; const ASite: TEnumSite; ARefs: TList<TRefRow>; out AField: string): string;
begin
  Result:= '';
  AField:= '';
  var LEndLine: Integer:= Integer(ASite.EndPoint.row) + 1;
  var LEndCol: Integer:= TAstParseCache.CharCol(AFile, ASite.EndPoint);
  for var LRef: TRefRow in ARefs do
    if (LRef.Line = LEndLine) and (LRef.EndCol = LEndCol) and (LRef.QName <> '') then
    begin
      AField:= PersistentColumn(LRef.QName);
      Result:= if AField <> '' then ENUM_ID_FIELD + AField else ENUM_ID_SYMBOL + LRef.QName;
      Break;
    end;
end;

{ FIELD:/COMP:/SYM:/TEXT: identity of one site (see the unit comment); '' = skip (a local). }
function TCollectRun.IdentityOf(const AFile: string; const ASubject: TEnumSubject; const ASite: TEnumSite;
  ADs: TList<TDsRow>; ARefs: TList<TRefRow>; out AField: string): string;
begin
  AField:= ASubject.FieldName;
  if AField <> '' then Result:= ENUM_ID_FIELD + AField
  else if ASubject.IsLocal and not FOptions.IncludeLocals then Result:= ''
  else
  begin
    Result:= DsIdentity(AFile, ASite, ADs, AField);
    if (Result = '') and not ASubject.IsLocal then Result:= RefIdentity(AFile, ASite, ARefs, AField);
    if Result = '' then Result:= ENUM_ID_TEXT + TPath.GetFileNameWithoutExtension(AFile) + ':' + ASubject.Key;
  end;
end;

procedure TCollectRun.AddSubject(const AFile: string; const ASubject: TEnumSubject; ADs: TList<TDsRow>;
  ARefs: TList<TRefRow>);
var
  LField: string;
  LRef: TEnumCandSiteRef;
begin
  if Length(ASubject.Sites) = 0 then Exit;
  var LIdentity: string:= IdentityOf(AFile, ASubject, ASubject.Sites[0], ADs, ARefs, LField);
  if (LIdentity = '') or not Wanted(LField) then Exit;
  if (FOptions.Fields <> nil) and (LField = '') then Exit;
  Inc(FStats.Subjects);
  var LIndex: Integer:= IndexOf(LIdentity);
  var LCand: TEnumCandidate:= FList[LIndex];
  LCand.FieldName:= LField;
  if LCand.Shown = '' then LCand.Shown:= ASubject.Shown;
  if LCand.LitKind = elkNone then LCand.LitKind:= ASubject.LitKind
  else if (ASubject.LitKind <> elkNone) and (ASubject.LitKind <> LCand.LitKind) then LCand.LitKind:= elkMixed;
  for var LValue: string in ASubject.Values do LCand.CodeValues:= AddDistinct(LCand.CodeValues, LValue);
  for var LSite: TEnumSite in ASubject.Sites do
  begin
    LRef.FilePath:= AFile;
    LRef.Line:= Integer(LSite.StartPoint.row) + 1;
    LRef.Col:= TAstParseCache.CharCol(AFile, LSite.StartPoint);
    LRef.Kind:= LSite.Kind;
    LRef.Values:= LSite.Values;
    LCand.Sites:= LCand.Sites + [LRef];
  end;
  Inc(LCand.Taints, ASubject.Taints);
  Inc(LCand.Arith, ASubject.Arith);
  Inc(LCand.OpaqueWrites, ASubject.OpaqueWrites);
  FList[LIndex]:= LCand;
end;

procedure TCollectRun.ScanDb(ADb: TFDConnection);
var
  LQuery: TFDQuery;
  LDs: TList<TDsRow>;
  LRefs: TList<TRefRow>;
  LParsed: TParsedFile;
begin
  LoadPersistentFields(ADb);
  LQuery:= TFDQuery.Create(nil);
  LDs:= TList<TDsRow>.Create;
  LRefs:= TList<TRefRow>.Create;
  try
    LQuery.Connection:= ADb;
    LQuery.SQL.Text:= 'SELECT id, path FROM files WHERE LOWER(path) LIKE ''%.pas'' OR LOWER(path) LIKE ''%.dpr'' ORDER BY path';
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LPath: string:= LQuery.Fields[1].AsString;
      var LKey: string:= LowerCase(LPath);
      if not FSeen.ContainsKey(LKey) then
      begin
        FSeen.Add(LKey, True);
        if not FileExists(LPath) then Inc(FStats.Missing)
        else
        begin
          LParsed:= TAstParseCache.Get(LPath);
          if (LParsed.Tree <> nil) and (LParsed.Src <> nil) then
          begin
            Inc(FStats.Units);
            var LSubjects: TArray<TEnumSubject>:= TEnumCandScan.ScanUnit(LParsed.Src, LParsed.Tree.RootNode);
            if LSubjects <> nil then
            begin
              LoadFileFacts(ADb, LQuery.Fields[0].AsLargeInt, LDs, LRefs);
              for var LSubject: TEnumSubject in LSubjects do AddSubject(LPath, LSubject, LDs, LRefs);
            end;
            if FStats.Units mod PARSE_CACHE_BATCH = 0 then TAstParseCache.Clear;
          end;
        end;
      end;
      LQuery.Next;
    end;
  finally
    LRefs.Free;
    LDs.Free;
    LQuery.Free;
  end;
end;

{ (b): every DFM object bound to a field (DataField / DataBinding.FieldName) that holds a fixed value list. }
procedure TCollectRun.AddDfmLists(ADb: TFDConnection);
var
  LQuery, LItems: TFDQuery;
  LList: TEnumCandDfmList;
  LValues, LCaptions, LTexts: TArray<string>;
begin
  if not (HasTable(ADb, 'dfm_objects') and HasTable(ADb, 'dfm_properties')) then Exit;
  LQuery:= TFDQuery.Create(nil);
  LItems:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ADb;
    LItems.Connection:= ADb;
    LQuery.SQL.Text:= 'SELECT b.file_id, b.object_ordinal, f.path, o.name, o.class_name, b.start_line, UPPER(b.value_text) ' +
      'FROM dfm_properties b JOIN dfm_objects o ON o.file_id = b.file_id AND o.ordinal = b.object_ordinal ' +
      'JOIN files f ON f.id = b.file_id WHERE b.name IN (' + BIND_PROPS + ') AND b.parent = -1 AND b.value_text <> '''' ' +
      'ORDER BY f.path, b.start_line';
    LItems.SQL.Text:= 'SELECT p.name, c.ordinal, c.name, c.value_text, g.name, g.value_text FROM dfm_properties p ' +
      'JOIN dfm_properties c ON c.file_id = p.file_id AND c.parent = p.ordinal ' +
      'LEFT JOIN dfm_properties g ON g.file_id = c.file_id AND g.parent = c.ordinal ' +
      'WHERE p.file_id = :f AND p.object_ordinal = :o AND p.parent = -1 AND p.name IN (''' +
      string.Join(''', ''', LIST_PROPS) + ''') ORDER BY p.ordinal, c.ordinal, g.ordinal';
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LField: string:= LQuery.Fields[6].AsString;
      if Wanted(LField) then
      begin
        LItems.ParamByName('f').AsLargeInt:= LQuery.Fields[0].AsLargeInt;
        LItems.ParamByName('o').AsInteger:= LQuery.Fields[1].AsInteger;
        LItems.Open;  // dl:ok query-in-loop@bc8a -- REVIEWED 2026-12-02 v164 ENUMCAND: one prepared query per DFM control bound to a field (its list items); a join of all lists would read every DFM list of the project
        LValues:= nil;
        LCaptions:= nil;
        LTexts:= nil;
        var LLastItem: Integer:= -1;
        while not LItems.Eof do
        begin
          var LProp: string:= LItems.Fields[0].AsString;
          if SameText(LProp, 'Properties.Items') then
          begin
            if SameText(LItems.Fields[4].AsString, 'Value') then LValues:= LValues + [LItems.Fields[5].AsString]
            else if MatchText(LItems.Fields[4].AsString, ['Description', 'Caption']) then
              LCaptions:= LCaptions + [LItems.Fields[5].AsString];
          end
          else if LItems.Fields[1].AsInteger <> LLastItem then
          begin
            LLastItem:= LItems.Fields[1].AsInteger;
            if LProp.EndsWith('Values.Strings', True) then LValues:= LValues + [LItems.Fields[3].AsString]
            else LTexts:= LTexts + [LItems.Fields[3].AsString];
          end;
          LItems.Next;
        end;
        LItems.Close;
        if LValues = nil then LValues:= LTexts
        else if LCaptions = nil then LCaptions:= LTexts;
        if LValues <> nil then
        begin
          LList.FilePath:= LQuery.Fields[2].AsString;
          LList.Component:= LQuery.Fields[3].AsString;
          LList.ComponentClass:= LQuery.Fields[4].AsString;
          LList.Line:= LQuery.Fields[5].AsInteger;
          LList.Values:= LValues;
          LList.Captions:= LCaptions;
          var LIndex: Integer:= IndexOf(ENUM_ID_FIELD + LField);
          var LCand: TEnumCandidate:= FList[LIndex];
          LCand.FieldName:= LField;
          if LCand.Shown = '' then LCand.Shown:= LList.Component + '.' + LField;
          LCand.DfmLists:= LCand.DfmLists + [LList];
          FList[LIndex]:= LCand;
        end;
      end;
      LQuery.Next;
    end;
  finally
    LItems.Free;
    LQuery.Free;
  end;
end;

{ Adds ACol to the FIELD: candidate named AField, unless it has a column of that table already. }
procedure TCollectRun.AddColumn(const AField: string; const ACol: TEnumCandColumn);
var
  LIndex: Integer;
begin
  if not FCands.TryGetValue(ENUM_ID_FIELD + AField, LIndex) then Exit;
  var LCand: TEnumCandidate:= FList[LIndex];
  for var LExisting: TEnumCandColumn in LCand.Columns do
    if SameText(LExisting.TableName, ACol.TableName) then Exit;
  LCand.Columns:= LCand.Columns + [ACol];
  FList[LIndex]:= LCand;
end;

{ (c) from the field repository: every DL_FIELDS_INFO row, read once. }
procedure TCollectRun.AddRepoColumns(ARepo: TFDConnection);
var
  LQuery: TFDQuery;
  LCol: TEnumCandColumn;
begin
  if not HasTable(ARepo, 'DL_FIELDS_INFO') then Exit;
  LQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ARepo;
    LQuery.SQL.Text:= 'SELECT * FROM DL_FIELDS_INFO ORDER BY TABLE_NAME';
    LQuery.Open;
    var LTable: TField:= LQuery.FieldByName('TABLE_NAME');
    var LName: TField:= LQuery.FieldByName('FIELD_NAME');
    var LIsEnum: TField:= LQuery.FieldByName('ISENUM');
    var LEnumType: TField:= LQuery.FieldByName('ENUMTYPE');
    var LType: TField:= LQuery.FindField('FIELD_TYPE');
    var LLength: TField:= LQuery.FindField('FIELD_LENGTH');
    var LChars: TField:= LQuery.FindField('CHAR_LENGTH');
    var LDomain: TField:= LQuery.FindField('DOMAIN_NAME');
    while not LQuery.Eof do
    begin
      LCol:= Default(TEnumCandColumn);
      LCol.Source:= SOURCE_REPO;
      LCol.TableName:= UpperCase(Trim(LTable.AsString));
      if (LChars <> nil) and not LChars.IsNull then LCol.CharLength:= LChars.AsInteger;
      if (LType <> nil) and not LType.IsNull then
      begin
        if (LCol.CharLength = 0) and (LLength <> nil) then LCol.CharLength:= LLength.AsInteger;
        if LType.AsInteger not in [FB_CHAR, FB_VARCHAR] then LCol.CharLength:= 0;
        LCol.SqlType:= TEnumCandReport.FbTypeText(LType.AsInteger, LCol.CharLength);
      end;
      if LDomain <> nil then LCol.Domain:= Trim(LDomain.AsString);
      LCol.IsEnum:= (not LIsEnum.IsNull) and LIsEnum.AsBoolean;  { ISENUM is a boolean column of the repository (schema 8) }
      LCol.EnumType:= Trim(LEnumType.AsString);
      AddColumn(UpperCase(Trim(LName.AsString)), LCol);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

{ (c) from the index's last Firebird snapshot (fb_columns), read once, for tables the repository did not name. }
procedure TCollectRun.AddIndexColumns(ADb: TFDConnection);
var
  LQuery: TFDQuery;
  LCol: TEnumCandColumn;
begin
  if not (HasTable(ADb, 'fb_columns') and HasTable(ADb, 'fb_relations')) then Exit;
  LQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= ADb;
    LQuery.SQL.Text:= 'SELECT UPPER(c.name), UPPER(r.name), c.field_type, c.field_length, c.field_source FROM fb_columns c ' +
      'JOIN fb_relations r ON r.id = c.relation_id WHERE c.snapshot_at = (SELECT MAX(snapshot_at) FROM fb_columns) ' +
      'ORDER BY r.name';
    LQuery.Open;
    while not LQuery.Eof do
    begin
      LCol:= Default(TEnumCandColumn);
      LCol.Source:= SOURCE_INDEX;
      LCol.TableName:= Trim(LQuery.Fields[1].AsString);
      LCol.Domain:= Trim(LQuery.Fields[4].AsString);
      if LQuery.Fields[2].AsInteger in [FB_CHAR, FB_VARCHAR] then LCol.CharLength:= LQuery.Fields[3].AsInteger;
      LCol.SqlType:= TEnumCandReport.FbTypeText(LQuery.Fields[2].AsInteger, LCol.CharLength);
      AddColumn(Trim(LQuery.Fields[0].AsString), LCol);
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

function TCollectRun.Run: TArray<TEnumCandidate>;
var
  LDb, LRepo: TFDConnection;
begin
  for var LFile: string in FOptions.ProjectDbs do
  begin
    LDb:= OpenSqlite(LFile);
    try
      ScanDb(LDb);
      AddDfmLists(LDb);  // dl:ok query-in-loop@5186 -- REVIEWED 2026-12-02 v164 ENUMCAND: the loop is over the --db values (one per project index, 1-3)
    finally
      LDb.Free;
    end;
  end;
  TAstParseCache.Clear;
  if FOptions.RepoFile <> '' then
  begin
    LRepo:= OpenSqlite(FOptions.RepoFile);
    try
      AddRepoColumns(LRepo);
    finally
      LRepo.Free;
    end;
  end;
  for var LFile: string in FOptions.ProjectDbs do
  begin
    LDb:= OpenSqlite(LFile);
    try
      AddIndexColumns(LDb);  // dl:ok query-in-loop@3047 -- REVIEWED 2026-12-02 v164 ENUMCAND: the loop is over the --db values (one per project index, 1-3)
    finally
      LDb.Free;
    end;
  end;
  Result:= FList.ToArray;
end;

{ TEnumCandReport }

class function TEnumCandReport.FbTypeText(AFieldType, ACharLength: Integer): string;
begin
  case AFieldType of
    FB_SMALLINT: Result:= 'SMALLINT';
    FB_INTEGER: Result:= 'INTEGER';
    FB_BIGINT: Result:= 'BIGINT';
    FB_BOOLEAN: Result:= 'BOOLEAN';
    FB_CHAR: Result:= Format('CHAR(%d)', [ACharLength]);
    FB_VARCHAR: Result:= Format('VARCHAR(%d)', [ACharLength]);
  else
    Result:= Format('TYPE %d', [AFieldType]);
  end;
end;

class function TEnumCandReport.Collect(const AOptions: TEnumCandOptions; out AStats: TEnumCandStats): TArray<TEnumCandidate>;
var
  LRun: TCollectRun;
begin
  LRun:= TCollectRun.Create(AOptions);
  try
    Result:= LRun.Run;
    AStats:= LRun.Stats;
  finally
    LRun.Free;
  end;
end;

{ A column whose type can hold a byte-sized code: CHAR / VARCHAR of 1..2 characters (up to 8 bytes when the
  length came as bytes from a repository / index row), SMALLINT, a BYTETAG domain. }
function EnumSized(const ACol: TEnumCandColumn): Boolean;
begin
  var LByteTag: Boolean:= ACol.Domain.ToUpper.Contains(DOMAIN_BYTETAG) or (ACol.SqlType = FB_TEXT_SMALLINT);
  var LShortChar: Boolean:= InRange(ACol.CharLength, 1, ENUM_CHAR_MAX);
  var LShortBytes: Boolean:= (ACol.Source <> SOURCE_DATABASE) and ACol.SqlType.StartsWith(FB_TEXT_CHAR) and
    InRange(ACol.CharLength, 1, ENUM_CHAR_MAX * FB_UTF8_BYTES);
  Result:= LByteTag or LShortChar or LShortBytes;
end;

procedure AddReason(var ACand: TEnumCandidate; AScore: Integer; const AReason: string);
begin
  Inc(ACand.Score, AScore);
  ACand.Reasons:= ACand.Reasons + [AReason];
end;

{ (a): a closed set scores SCORE_CODE (same test as the E5 rule), a taint SCORE_TAINT, anything else SCORE_CODE_WEAK. }
procedure ScoreCode(var ACand: TEnumCandidate);
begin
  if ACand.Sites = nil then Exit;
  var LReads: Integer:= 0;
  var LCase: Boolean:= False;
  for var LSite: TEnumCandSiteRef in ACand.Sites do
  begin
    if LSite.Kind <> eskAssign then Inc(LReads);
    LCase:= LCase or (LSite.Kind = eskCase);
  end;
  var LCount: Integer:= Length(ACand.CodeValues);
  var LSmallSet: Boolean:= InRange(LCount, 2, ENUM_MAX_VALUES) and (LReads > 0);
  var LIntOk: Boolean:= (ACand.LitKind <> elkInteger) or ((ACand.Arith = 0) and (LCase or (LCount >= MIN_INT_VALUES)));
  if ACand.Taints > 0 then AddReason(ACand, SCORE_TAINT, Format('code: %d use(s) outside a closed set', [ACand.Taints]))
  else if ACand.LitKind = elkMixed then AddReason(ACand, 0, 'code: text and integer literals mixed')
  else if LSmallSet and LIntOk then
    AddReason(ACand, SCORE_CODE, Format('code: closed set of %d value(s) at %d site(s)', [LCount, Length(ACand.Sites)]))
  else
    AddReason(ACand, SCORE_CODE_WEAK, Format('code: %d value(s) at %d site(s)', [LCount, Length(ACand.Sites)]));
end;

{ (b) and (c): DFM lists, the column type, the repository's ISENUM, the name. }
procedure ScoreDeclared(var ACand: TEnumCandidate);
begin
  if ACand.DfmLists <> nil then AddReason(ACand, SCORE_DFM, Format('dfm: %d fixed value list(s)', [Length(ACand.DfmLists)]));
  var LSized: Boolean:= False;
  var LAlready: Boolean:= False;
  for var LCol: TEnumCandColumn in ACand.Columns do
  begin
    LSized:= LSized or EnumSized(LCol);
    LAlready:= LAlready or LCol.IsEnum;
  end;
  if LSized then AddReason(ACand, SCORE_TYPE, 'type: byte-sized column (CHAR(1..2) / SMALLINT / BYTETAG)');
  if LAlready then AddReason(ACand, 0, 'repo: already ISENUM');
  ACand.NameHint:= NameHintOf(if ACand.FieldName <> '' then ACand.FieldName else ACand.Identity);
  if ACand.NameHint then AddReason(ACand, SCORE_NAME, 'name: *CODE / *TYPE* / *STATUS* / *KIND* / *STATE*');
end;

{ (d): the database values of every read column; fills each column's OutOfSet. }
procedure ScoreDb(var ACand: TEnumCandidate);
begin
  var LAll: TArray<string>:= ACand.AllValues;
  var LChecked: Boolean:= False;
  var LMany: Boolean:= False;
  var LSmall: Boolean:= True;
  for var I: Integer:= 0 to High(ACand.Columns) do
  begin
    if not ACand.Columns[I].DbChecked then Continue;
    LChecked:= True;
    LMany:= LMany or ACand.Columns[I].DbCapped;
    LSmall:= LSmall and (Length(ACand.Columns[I].DbValues) <= ENUM_DB_ENUM_DISTINCT);
    ACand.Columns[I].OutOfSet:= nil;
    if LAll <> nil then
      for var LValue: TEnumCandDbValue in ACand.Columns[I].DbValues do
        if IndexStr(LValue.Value, LAll) < 0 then ACand.Columns[I].OutOfSet:= ACand.Columns[I].OutOfSet + [LValue];
  end;
  if LChecked and LMany then AddReason(ACand, SCORE_DB_MANY, Format('db: more than %d distinct values', [ENUM_DB_MAX_DISTINCT]))
  else if LChecked and LSmall then AddReason(ACand, SCORE_DB, Format('db: at most %d distinct values', [ENUM_DB_ENUM_DISTINCT]));
end;

procedure ScoreOne(var ACand: TEnumCandidate);
begin
  ACand.Score:= 0;
  ACand.Reasons:= nil;
  ScoreCode(ACand);
  ScoreDeclared(ACand);
  ScoreDb(ACand);
  if ACand.Score >= ENUM_SCORE_HIGH then ACand.Confidence:= CONF_HIGH
  else if ACand.Score >= ENUM_SCORE_MEDIUM then ACand.Confidence:= CONF_MEDIUM
  else ACand.Confidence:= CONF_LOW;
end;

{ An enum needs at least two distinct values: a candidate whose code / DFM values and database values name exactly one is no enum. }
function SingleValued(const ACand: TEnumCandidate): Boolean;
begin
  var LDistinct: Integer:= Length(ACand.AllValues);
  for var LCol: TEnumCandColumn in ACand.Columns do LDistinct:= Max(LDistinct, Length(LCol.DbValues));
  Result:= LDistinct = 1;
end;

class procedure TEnumCandReport.Score(var ACands: TArray<TEnumCandidate>);
var
  LKept: TList<TEnumCandidate>;
begin
  LKept:= TList<TEnumCandidate>.Create;
  try
    for var I: Integer:= 0 to High(ACands) do
    begin
      ScoreOne(ACands[I]);
      if (ACands[I].Score >= ENUM_SCORE_KEEP) and not SingleValued(ACands[I]) then LKept.Add(ACands[I]);
    end;
    LKept.Sort(TComparer<TEnumCandidate>.Construct(
      function(const A, B: TEnumCandidate): Integer
      begin
        Result:= B.Score - A.Score;
        if Result = 0 then Result:= CompareText(A.Identity, B.Identity);
      end));
    ACands:= LKept.ToArray;
  finally
    LKept.Free;
  end;
end;

function DbValuesJson(const AValues: TArray<TEnumCandDbValue>): string;
var
  LParts: TArray<string>;
begin
  LParts:= nil;
  for var LValue: TEnumCandDbValue in AValues do
    LParts:= LParts + [Format('{"value":%s,"count":%d}', [JsonStr(LValue.Value), LValue.Count])];
  Result:= '[' + string.Join(',', LParts) + ']';
end;

function CandidateJson(const ACand: TEnumCandidate): string;
var
  LSites, LLists, LCols: TArray<string>;
begin
  LSites:= nil;
  for var LSite: TEnumCandSiteRef in ACand.Sites do
    LSites:= LSites + [Format('{"file":%s,"line":%d,"col":%d,"kind":%s,"values":%s}', [JsonStr(LSite.FilePath),
      LSite.Line, LSite.Col, JsonStr(SITE_WORDS[LSite.Kind]), JsonStrArray(LSite.Values)])];
  LLists:= nil;
  for var LList: TEnumCandDfmList in ACand.DfmLists do
    LLists:= LLists + [Format('{"file":%s,"line":%d,"component":%s,"class":%s,"values":%s,"captions":%s}',
      [JsonStr(LList.FilePath), LList.Line, JsonStr(LList.Component), JsonStr(LList.ComponentClass),
      JsonStrArray(LList.Values), JsonStrArray(LList.Captions)])];
  LCols:= nil;
  for var LCol: TEnumCandColumn in ACand.Columns do
    LCols:= LCols + [Format('{"table":%s,"sqlType":%s,"domain":%s,"charLength":%d,"isEnum":%s,"enumType":%s,' +
      '"source":%s,"dbChecked":%s,"dbValues":%s,"dbNulls":%d,"dbCapped":%s,"outOfSet":%s,"dbError":%s}',
      [JsonStr(LCol.TableName), JsonStr(LCol.SqlType), JsonStr(LCol.Domain), LCol.CharLength,
      BoolToStr(LCol.IsEnum, True).ToLower, JsonStr(LCol.EnumType), JsonStr(LCol.Source),
      BoolToStr(LCol.DbChecked, True).ToLower, DbValuesJson(LCol.DbValues), LCol.DbNulls,
      BoolToStr(LCol.DbCapped, True).ToLower, DbValuesJson(LCol.OutOfSet), JsonStr(LCol.DbError)])];
  Result:= Format('{"identity":%s,"field":%s,"shown":%s,"literalKind":%s,"values":%s,"codeValues":%s,' +
    '"confidence":%s,"score":%d,"reasons":%s,"nameHint":%s,"taints":%d,"arith":%d,"opaqueWrites":%d,' +
    '"sites":[%s],"dfm":[%s],"columns":[%s]}',
    [JsonStr(ACand.Identity), JsonStr(ACand.FieldName), JsonStr(ACand.Shown), JsonStr(KIND_WORDS[ACand.LitKind]),
    JsonStrArray(ACand.AllValues), JsonStrArray(ACand.CodeValues), JsonStr(ACand.Confidence), ACand.Score,
    JsonStrArray(ACand.Reasons), BoolToStr(ACand.NameHint, True).ToLower, ACand.Taints, ACand.Arith,
    ACand.OpaqueWrites, string.Join(',', LSites), string.Join(',', LLists), string.Join(',', LCols)]);
end;

class function TEnumCandReport.ToJson(const ACands: TArray<TEnumCandidate>; const AStats: TEnumCandStats): string;
var
  LItems: TArray<string>;
begin
  LItems:= nil;
  for var LCand: TEnumCandidate in ACands do LItems:= LItems + [CandidateJson(LCand)];
  Result:= Format('{"format":%s,"units":%d,"missingUnits":%d,"subjects":%d,"candidates":[%s]}',
    [JsonStr(ENUM_CAND_FORMAT), AStats.Units, AStats.Missing, AStats.Subjects, string.Join(',', LItems)]);
end;

function DbValuesText(const AValues: TArray<TEnumCandDbValue>): string;
var
  LParts: TArray<string>;
begin
  LParts:= nil;
  for var LValue: TEnumCandDbValue in AValues do LParts:= LParts + [QuotedStr(LValue.Value) + '=' + IntToStr(LValue.Count)];
  Result:= string.Join(' ', LParts);
end;

class function TEnumCandReport.ToText(const ACands: TArray<TEnumCandidate>; const AStats: TEnumCandStats): string;
var
  LBuilder: TStringBuilder;
begin
  LBuilder:= TStringBuilder.Create;
  try
    LBuilder.Append(Format('repo enum-candidates: %d candidate(s); %d unit(s) scanned, %d subject(s) with a code literal',
      [Length(ACands), AStats.Units, AStats.Subjects]));
    if AStats.Missing > 0 then LBuilder.Append(Format(', %d indexed unit(s) not on disk', [AStats.Missing]));
    LBuilder.Append(CRLF);
    for var LCand: TEnumCandidate in ACands do
    begin
      LBuilder.Append(Format('%-6s %s  values %s', [UpperCase(LCand.Confidence), LCand.Identity,
        TEnumCandScan.ValuesText(LCand.AllValues, if LCand.LitKind = elkInteger then elkInteger else elkText)]));
      LBuilder.Append(CRLF);
      LBuilder.Append('       ' + string.Join('; ', LCand.Reasons) + CRLF);
      for var LCol: TEnumCandColumn in LCand.Columns do
      begin
        LBuilder.Append(Format('       column %s.%s %s%s [%s]', [LCol.TableName, LCand.FieldName, LCol.SqlType,
          (if LCol.Domain <> '' then ' ' + LCol.Domain else ''), LCol.Source]));
        if LCol.DbChecked then
          LBuilder.Append(Format('  db %s NULL=%d%s', [DbValuesText(LCol.DbValues), LCol.DbNulls,
            (if LCol.DbCapped then ' (more values)' else '')]));
        if LCol.OutOfSet <> nil then LBuilder.Append('  OUT OF SET ' + DbValuesText(LCol.OutOfSet));
        if LCol.DbError <> '' then LBuilder.Append('  db error: ' + LCol.DbError);
        LBuilder.Append(CRLF);
      end;
      for var LList: TEnumCandDfmList in LCand.DfmLists do
        LBuilder.Append(Format('       dfm %s:%d %s: %s %s', [LList.FilePath, LList.Line, LList.Component,
          LList.ComponentClass, string.Join(', ', LList.Values)]) + CRLF);
      for var LSite: TEnumCandSiteRef in LCand.Sites do
        LBuilder.Append(Format('       %s:%d:%d %s %s', [LSite.FilePath, LSite.Line, LSite.Col, SITE_WORDS[LSite.Kind],
          string.Join(', ', LSite.Values)]) + CRLF);
    end;
    Result:= LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

end.
