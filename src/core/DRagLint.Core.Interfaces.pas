unit DRagLint.Core.Interfaces;

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.SourcePages
  , DRagLint.Index.NonUnit
  , DRagLint.Preprocess.Types
  ;

const
  /// <summary>INCRPP: marks an entry of a host's recorded include list
  /// (ISymbolStore.SetFileIncludes) as a path an include the host could NOT resolve
  /// would be found at. The entry is the mark followed by that absolute path; the host
  /// is out of date once a file exists there. A plain entry is a file that exists.</summary>
  UNRESOLVED_INCLUDE_MARK = '?';
  /// <summary>1.52.3 INCRPP-LIMITS: marks an include-list entry as a NEAR-SEARCH rule for an
  /// include the host could not resolve: the mark, the folder the host resolved it from,
  /// '*', then the include name as written. The host is out of date once the include
  /// resolver's near search finds the name there (a subfolder of that folder, or up to
  /// three parent levels and their subfolders). It starts with UNRESOLVED_INCLUDE_MARK,
  /// so an older engine reads it as a candidate path that never exists.</summary>
  UNRESOLVED_NEAR_MARK = '?*';
  /// <summary>1.52.3 INCR-BASEFIELD: the schema_meta key prefix of a file's ancestor-file
  /// list, written by IIndexer.ApplyInheritedFieldFacts: the OTHER files declaring an
  /// ancestor of a class whose routines in the file held names for the facts-inherited
  /// pass. Full key = this plus the lowercased full path; value = paths joined by '|'.
  /// The store's up-to-date test reads it beside the include list: a listed file that is
  /// missing or newer than the file's parse makes the file out of date. An empty value is
  /// stored as no row.</summary>
  ANCESTOR_FILES_META_KEY = 'file_ancestors:';
  /// <summary>2.20: the schema_meta key prefix of the mark "stored, but what its routines take from OTHER files (inherited
  /// fields, UI affinity) is not written yet"; the full key is this plus the lowercased full path. Written in the file's
  /// own transaction (ISymbolStore.MarkFactsPending), removed when IIndexer.ApplyInheritedFieldFacts is through. An include
  /// gets one as well when a file that includes it is stored (MarkIncludePending). An
  /// indexer never skips a file that still has one: its run was stopped in between, and only a parse finds the
  /// candidates again.</summary>
  FACTS_PENDING_META_KEY = 'facts_pending:';
  { schema_meta key of the library databases the last run with a library read (JSON); absent when there was none }
  EXTERNAL_STORES_META_KEY = 'external_stores';

type
  /// <summary>1.68 EXT168-STORE (no-tx masking): raised by ISymbolStore.RollbackFileTx when
  /// SQLite had already ended the transaction on its own (SQLITE_FULL / IOERR / BUSY / NOMEM /
  /// INTERRUPT) and the open FILE BATCH went with it.</summary>
  /// <remarks>
  /// Raised AFTER the store resynchronised its connection and reopened the batch, so
  /// the walk can go on. LostFiles = the files committed earlier in that batch whose rows are
  /// gone (their resume stamps went with them: the next run re-parses them); the failing file
  /// itself is not counted. The indexer adds LostFiles to its failed-file count.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.RollbackFileTx (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFileBatchLost = class(Exception)
  strict private
    FLostFiles: Integer;
  public
    /// <summary>Builds the message that names the lost files.</summary>
    /// <param name="pLostFiles">Files of the batch whose committed rows SQLite rolled back.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.RollbackFileTx (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.SysUtils.Exception.CreateFmt</para>
    /// <para>constructor</para>
    /// <para>Writes: FLostFiles</para>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor CreateLost(pLostFiles: Integer);
    /// <summary>Files of the batch whose committed rows SQLite rolled back (>= 1).</summary>
    property LostFiles: Integer read FLostFiles;
  end;

  /// <summary>Walk-filter settings passed to IIndexer.SetWalkFilter.
  /// Controls which files and directories are included or excluded during
  /// a folder-tree index walk.</summary>
  /// <remarks>
  /// Use TWalkFilter.Create to obtain the safe default (SqlOnlyMS=True,
  /// all other fields empty/False). A bare Default(TWalkFilter) zero-inits the
  /// record and leaves SqlOnlyMS=False, which indexes every .sql file --
  /// callers must not rely on Default(TWalkFilter) for the safe default.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas) ?, [drag-lint]declaration (DRagLint.Index.Drift.pas) ?, [drag-lint]declaration (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDrift (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestRecreate (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Core.Indexer.DirPrunedByFilter (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.SetWalkFilter (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Interfaces.TWalkFilter.Create (DRagLint.Core.Interfaces.pas), [drag-lint]DRagLint.Index.Drift.AnalyzeLibraryDrift/2 (DRagLint.Index.Drift.pas),
  /// [drag-lint]DRagLint.Index.Drift.AnalyzeLibraryDrift/4 (DRagLint.Index.Drift.pas) ?, [drag-lint]DRagLint.Index.Plan.BuildFilter (DRagLint.Index.Plan.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.CLI.OtherVerbs, DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Index.Drift, DRagLint.Index.Plan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TWalkFilter = record
    /// <summary>Glob patterns applied to both file names and directory names.
    /// Any file or dir whose name matches is skipped globally.</summary>
    GlobalExclude: TArray<string>;
    /// <summary>Additional glob patterns for files and dirs to skip in this
    /// particular index section (union with GlobalExclude).</summary>
    SectionExclude: TArray<string>;
    /// <summary>Allow-list of glob patterns. When non-empty, only files whose
    /// name matches at least one pattern are indexed; non-matching files are
    /// skipped. Directories are not affected by this filter.</summary>
    IncludeOnly: TArray<string>;
    /// <summary>When True, .gitignore and .hgignore files found while
    /// descending the tree are loaded and honoured.</summary>
    UseIgnoreFiles: Boolean;
    /// <summary>When True (the default via Create), .sql files must match the
    /// MS*.SQL naming convention to be indexed. Set to False to index all SQL
    /// files regardless of name.</summary>
    SqlOnlyMS: Boolean;
    /// <summary>Maximum file size in KB that the indexer will hand to the
    /// tree-sitter parser. Files exceeding this threshold are skipped
    /// with a warning. 0 = no limit (unlimited). 2.7: a form file counts as text
    /// without the data of its pictures.
    /// Default via Create: 2048 (2 MB). Applies to all parsed extensions
    /// (.pas, .inc, .dfm, .sql).</summary>
    /// <remarks>The guard exists because tree-sitter recurses on large flat
    /// literals and can overflow the native stack (segfault, not catchable by
    /// Delphi's EExternal handler). 2 MB is well above any hand-written
    /// source file and safely below the files that trigger the crash.</remarks>
    MaxFileKB: Integer;
    /// <summary>Returns a TWalkFilter with the safe defaults: SqlOnlyMS=True,
    /// MaxFileKB=2048, all other fields empty/False. Prefer this over
    /// Default(TWalkFilter), which leaves SqlOnlyMS=False and MaxFileKB=0.</summary>
    /// <returns><!-- drag-lint:auto -->TWalkFilter -- Observed: Default(TWalkFilter).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoSelfTestDrift (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoSelfTestRecreate (DRagLint.CLI.OtherVerbs.pas), DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Index.Drift.AnalyzeLibraryDrift/2 (DRagLint.Index.Drift.pas) (+1 more)</para>
    /// <para>Calls: Default</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Create: TWalkFilter; static;
  end; // record

  /// <summary>Store-lifetime memo for the five TFlowChecker flow oracles
  /// (C1b, docs\PLAN-flowchecker-transfer.md section 7).</summary>
  /// <remarks>
  /// <para>OWNED BY THE STORE, AND THAT IS THE INVALIDATION ARGUMENT. Every
  /// answer here is derived from what one store instance holds -- symbol rows,
  /// signatures, ancestry -- so the store's own lifecycle is the one place
  /// where invalidation is already solved. Cleared where FAnchorCache is
  /// cleared (TSQLiteSymbolStore.ResolveAncestry), which is the pass that
  /// rewrites the tables these answers are read from.</para>
  /// <para>WHY NOT A PROCESS-WIDE MEMO: RecDef/RecType/Managed keys carry a
  /// FILE ID, and a file id means nothing except relative to the store that
  /// issued it. A global memo would let two stores collide on the same
  /// integer; this cannot.</para>
  /// <para>KNOWN CONSTRAINT -- ParamMd IS A FUNCTION OF TWO STORES. The
  /// param-mode oracle falls back to the LIBRARY store when the project store
  /// is silent, so its answer depends on the (AStore, ALibStore) pair while
  /// this cache is keyed by AStore alone. Sound today because every caller
  /// builds a fresh store per verb (drag-lint check-ast passes no library
  /// store and opens its own store), so no instance is ever reused across a
  /// different pairing. A future long-lived host that reuses ONE store across
  /// both pairings must key this cache by the library store's identity too --
  /// otherwise lint-all could inherit check-ast's library-free answers and
  /// silently report FEWER findings. Ruled 2026-09-06: documented, not keyed.</para>
  /// <para>ParamMd stores Ord(TParamMode); the enum lives in
  /// DRagLint.Analysis.Flow.Lattices, which this unit must not depend on.</para>
  /// <para>Not thread-safe; one store instance belongs to one thread.</para>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FlowOracles (DRagLint.Storage.SQLite.pas) ?</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFlowOracleCache = class
  strict private
    FOwns   : TDictionary<string, Boolean>;
    FParamMd: TDictionary<string, Integer>;
    FRecDef : TDictionary<string, Boolean>;
    FRecType: TDictionary<string, Boolean>;
    FManaged: TDictionary<string, Boolean>;
  public
    /// <summary>Constructor. Creates the five empty maps; the instance owns
    /// them and frees them.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FOwns, FParamMd, FRecDef, FRecType, FManaged</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Clear"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>Frees the five maps.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FOwns, FParamMd, FRecDef, FRecType, FManaged</para>
    /// <para>Pure</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Clear"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Empties every map. Called when the store invalidates the tables
    /// these answers derive from.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Sql.EmitLine (DRagLint.CLI.Sql.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.PutSymbolFacts.SetNullableText (DRagLint.Storage.SQLite.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveAncestry (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
    /// <para>Reads: FOwns, FParamMd, FRecDef, FRecType, FManaged</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Create"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TFlowOracleCache.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Clear;
    { READ-ONLY properties over the maps, not public fields. The CONTENTS are
      meant to be mutated by the oracles -- that is the point -- but the map
      objects themselves are owned here and must never be swapped out from
      under the store that frees them. }
    /// <summary>callee name + '#' + arg index -> the argument escapes/is owned.
    /// Case-SENSITIVE on the callee, matching the case-sensitive symbol lookup
    /// the answer is computed from.</summary>
    property Owns   : TDictionary<string, Boolean> read FOwns;
    /// <summary>callee name + '#' + index -> Ord(TParamMode). Case-SENSITIVE
    /// for the same reason as Owns; see the param-mode oracle for what a
    /// case-folded key cost.</summary>
    property ParamMd: TDictionary<string, Integer> read FParamMd;
    /// <summary>file id + '#' + type text + '#' + member -> member is a callable
    /// record method. The file id is load-bearing: see the remarks.</summary>
    property RecDef : TDictionary<string, Boolean> read FRecDef;
    /// <summary>file id + '#' + type text -> the type resolves to a record.</summary>
    property RecType: TDictionary<string, Boolean> read FRecType;
    /// <summary>file id + '#' + type text -> the type is compiler-managed.</summary>
    property Managed: TDictionary<string, Boolean> read FManaged;
  end;

  /// <summary>One ranked answer of ISymbolStore.SearchConcept (query --concept):
  /// a symbol whose identifier words or doc prose match a natural-language
  /// question.</summary>
  /// <remarks>
  /// Score is the FTS5 bm25() value NEGATED so that larger = better;
  /// it is comparable only within one result set. Matched names the
  /// symbol_search columns that contain at least one query term, comma
  /// separated, from {tokens, summary, remarks}.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.CLI.QueryVerbs.DoQueryConcept (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.ConceptRepo.TConceptRun.SymbolHits (DRagLint.Query.ConceptRepo.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.SearchConcept (DRagLint.Storage.SQLite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.QueryVerbs, DRagLint.Core.Interfaces, DRagLint.Query.ConceptRepo, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConceptHit = record
    /// <summary>symbols.id of the hit.</summary>
    SymbolId     : Int64;
    /// <summary>symbols.qualified_name.</summary>
    QualifiedName: string;
    /// <summary>symbols.kind (method, function, class, ...).</summary>
    Kind         : string;
    /// <summary>files.path of the declaring file.</summary>
    FilePath     : string;
    /// <summary>symbols.start_line (1-based).</summary>
    Line         : Integer;
    /// <summary>-bm25(symbol_search_fts, 3.0, 2.0, 1.0); larger ranks first.</summary>
    Score        : Double;
    /// <summary>Columns that matched: 'tokens', 'summary', 'remarks', comma separated.</summary>
    Matched      : string;
    /// <summary>True when every query term matched (the AND pass); False for
    /// an OR-pass fill row.</summary>
    AllTerms     : Boolean;
  end;

  /// <summary>1.52 EXTINC (owner ruling B9i, schema 27): one inclusion of an include file -- the
  /// host that includes it and the define context it is parsed in there (an inc_variants row).</summary>
  /// <remarks>
  /// An include is parsed once per DISTINCT context; hosts whose context bytes are equal
  /// share one Variant (1-based within the include). A symbols / refs row of the include carries
  /// inc_variant = 0 when every variant has it, else the one variant that has it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Core.Indexer.IncVariantRows (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.CollectIncVariants (DRagLint.Core.Indexer.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.PutIncVariants (DRagLint.Storage.SQLite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIncVariantRow = record
    /// <summary>files.path of the host unit (absolute).</summary>
    HostPath: string;
    /// <summary>1-based variant number within the include file.</summary>
    Variant : Integer;
    /// <summary>SHA-256 of the context bytes (the include as the host's preprocess left it);
    /// '' when the host has no stored row yet.</summary>
    CtxSha  : string;
  end;

  /// <summary>1.52 EXTINC (schema 27): a variant-tagged row of an include and one host it
  /// belongs to -- read by the resolver, which resolves the row under those hosts only.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Index.CallResolver.TCallResolver.LoadIncVariantHosts (DRagLint.Index.CallResolver.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetIncVariantRefHosts (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.ReadIncVariantHosts (DRagLint.Storage.SQLite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Index.CallResolver, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIncVariantHost = record
    /// <summary>refs.id or symbols.id of the tagged row.</summary>
    RowId     : Int64;
    /// <summary>files.id of the include.</summary>
    IncFileId : Int64;
    /// <summary>files.id of a host whose context has the row.</summary>
    HostFileId: Int64;
  end;
  /// <summary>INCR18: one stored compile-closure scan (table closure_cache) --
  /// DRagLint.Index.Closure.TClosureScan with its lists joined to text.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.CLI.IndexRun.ClosureCacheRowsOf (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ClosureScansOf (DRagLint.CLI.IndexRun.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.LoadClosureCache (DRagLint.Storage.SQLite.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClosureCacheRow = record
    Path        : string ;
    Size        : Int64  ;
    MTime       : Int64  ;
    UsesText    : string ;
    IncludesText: string ;
    DepsText    : string ;
    Cacheable   : Boolean;
  end;

  /// <summary>INCR18 step 4: what the scoped call-target passes of one store
  /// instance can have moved since its last purity write -- the input of the
  /// scoped purity stage (ISymbolStore.LastCallsScope).</summary>
  /// <remarks>
  /// FileIds: every file a pass re-resolved because the run rewrote it.
  /// Names: every name in the passes' name scope, lowercased (the names the
  /// rewritten files declared before or after, plus the type widenings).
  /// EnclosingIds: the routine around every ref whose binding a pass CHANGED
  /// (refs.symbol_id / external_kind / external_target / receiver_text /
  /// enclosing_symbol_id / kind, its call_edges target, its member_accesses
  /// member or mode -- compared before and after the pass, so a ref that was
  /// re-read and bound as before is not here), and around every ref that was
  /// bound to a symbol of a rewritten file before the rewrite. Ids of routines
  /// that no longer exist may be present; a reader skips them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas) ?, declaration (DRagLint.Storage.SQLite.pas) ?, DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas) ?, DRagLint.Storage.SQLite.TSQLiteSymbolStore.LastCallsScope (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Analysis.PurityStage, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallsScope = record
    FileIds     : TArray<Int64> ;
    Names       : TArray<string>;
    EnclosingIds: TArray<Int64> ;
  end;

  /// <summary>INCR18 step 4: one (calling routine, called routine) pair of the
  /// call graph (ISymbolStore.DumpCallerTargets).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), declaration (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.DumpCallerTargets (DRagLint.Storage.SQLite.pas)</para>
  /// <para>Used in units: DRagLint.Core.Interfaces, DRagLint.Storage.SQLite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCallerTarget = record
    CallerId: Int64;
    TargetId: Int64;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.LintTree.pas) ?, DRagLint.Analysis.LintTree.BuildFindings (DRagLint.Analysis.LintTree.pas) ?, DRagLint.Analysis.LintTree.BuildIndexSide (DRagLint.Analysis.LintTree.pas) ?, DRagLint.Analysis.LintTree.NameIsAmbiguous (DRagLint.Analysis.LintTree.pas) ?, DRagLint.CLI.IndexRunMark.WriteMarkOf (DRagLint.CLI.IndexRunMark.pas) (+1836 more)</para>
  /// <para>Used in units: DRagLint.Analysis.LintTree, DRagLint.Analysis.PurityStage, DRagLint.Analysis.SurfaceAdapters, DRagLint.Charts.AskVerb, DRagLint.Charts.Compare, DRagLint.Charts.Facts, DRagLint.Charts.MemberAccess, DRagLint.Charts.Producer.Delphi, DRagLint.Charts.Q.Architecture, DRagLint.Charts.Q.Butterfly (+331 more)</para>
  /// <para>Implemented by: TSQLiteSymbolStore</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ISymbolStore = interface
    ['{6B9F8AC4-3F19-4E1A-9D38-1A2C3B7EF501}']
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.Format.DoPurgeLocals (DRagLint.CLI.Format.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas) (+6 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Migrate;
    // v0.86 Task 4: read-only, no-DDL schema-version probe. AFound receives the
    // DB's stored schema_version (0 when absent); AExpected receives the engine's
    // SCHEMA_VERSION. Returns AFound >= AExpected. Read verbs call this after a
    // read-only open to emit the actionable stale-schema message instead of
    // running a query against a pre-current schema.
    /// <summary><!-- drag-lint:auto sum -->v0.86 Task 4: read-only, no-DDL schema-version
    /// probe. AFound receives the DB's stored schema_version (0 when absent); AExpected
    /// receives the engine's SCHEMA_VERSION. Returns AFound &gt;= AExpected. Read verbs
    /// call this after a read-only open to emit the actionable stale-schema message
    /// instead of running a query against a pre-current schema.</summary>
    /// <param name="AFound"><!-- drag-lint:auto type -->out Integer</param>
    /// <param name="AExpected"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CheckInit.DbUsable (DRagLint.CLI.CheckInit.pas), DRagLint.CLI.Common.AnyDbSchemaCurrent (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.DbHoldsNoSchema (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.NoteIndexFreshnessOnce (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.OpenReadOnlyStore (DRagLint.CLI.Common.pas) (+15 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsSchemaCurrent(out AFound, AExpected: Integer): Boolean;
    // v0.4: returns True if this file is already indexed at exactly this
    // mtime AND sha256 - so the indexer can skip re-parsing it.
    /// <summary><!-- drag-lint:auto sum -->v0.4: returns True if this file is already
    /// indexed at exactly this mtime AND sha256 - so the indexer can skip re-parsing it.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMtimeUnix"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ASha"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CycleFix.FileStampIsCurrent (DRagLint.CLI.CycleFix.pas), DRagLint.Convert.Apply.FileStampIsCurrent (DRagLint.Convert.Apply.pas), DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Index.CallResolver.TCallResolver.LinesOf (DRagLint.Index.CallResolver.pas), DRagLint.Index.DispatchResolver.TDispatchResolver.LinesOf (DRagLint.Index.DispatchResolver.pas) (+3 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileIsUpToDate(const APath: string; AMtimeUnix: Int64; const ASha: string): Boolean                          ;
    /// <summary>True when the files row of APath records this write time and
    /// this byte size -- the indexer's no-read up-to-date test (PR #10 stamp fast
    /// path). False for a row that recorded no size.</summary>
    /// <param name="APath">The file, any spelling; matched as FileIsUpToDate matches it.</param>
    /// <param name="AMtimeUnix">The file's write time, Unix seconds.</param>
    /// <param name="ASize">The file's byte size.</param>
    /// <returns>True when both match the stored row.</returns>
    /// <remarks>
    /// A rewrite that keeps both the second and the byte count is not seen by
    /// this test alone; since 2.1 the indexer records a size only from a read that
    /// started after the write time's second (git's racy-index rule), so such a
    /// rewrite always finds the row's size unsettled and is hashed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Lint.IfdefUndefined.CurrentDirectiveRows (DRagLint.Lint.IfdefUndefined.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileStampIsCurrent(const APath: string; AMtimeUnix, ASize: Int64): Boolean;
    /// <summary>Records the byte size of the content the files row of APath
    /// describes (a no-op when it already says so). Arms FileStampIsCurrent.</summary>
    /// <param name="APath">The file, any spelling.</param>
    /// <param name="ASize">The byte size of the bytes last hashed for the row (0 or more).</param>
    /// <param name="ASettled">False when the bytes were read before the second of the file's write time had
    /// ended. The size is still kept (GetAllFileStamps reports it, so the freshness sweep still sees a
    /// length change), but FileStampIsCurrent answers False for the row until a settled call records it.</param>
    /// <remarks>
    /// <para>2.1 STAMPHASH: a same-length rewrite inside the second of the stored write time keeps both stamp
    /// halves, so a row read inside that second must not arm the no-read test; the next run hashes the bytes.
    /// Storage detail: an unsettled size is stored as -(ASize + 1).</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RecordFileSize(const APath: string; ASize: Int64; ASettled: Boolean = True);
    /// <summary>2.11: keeps whether the file was parsed with usage references (a deep scan) or without them.</summary>
    /// <param name="AFileId">files.id, inside the file's own transaction.</param>
    /// <param name="ADeep">TParseResult.Deep of the parse whose rows are being written.</param>
    procedure RecordFileDepth(AFileId: Int64; ADeep: Boolean);
    /// <summary>2.13: keeps in which code page the file was read and what decided it.</summary>
    /// <param name="APage">Path names the row; no row, no effect.</param>
    procedure RecordFilePage(const APage: TFilePage);
    /// <summary>2.13: the code page of every indexed file.</summary>
    /// <param name="ADeclaredOnly">True: only files whose page somebody declared.</param>
    /// <returns>Without the rows written before 2.13; nil from an index that has no such column yet.</returns>
    function GetFilePages(ADeclaredOnly: Boolean): TArray<TFilePage>;
    /// <summary>2.13: tells TSourcePages what this index knows, so every reader of this process sees its files in their pages.</summary>
    /// <remarks>Done when an index is opened and at the end of an index run.</remarks>
    procedure PublishSourcePages;
    /// <summary>2.11: True when the stored rows of the file come from a deep scan.</summary>
    /// <param name="AFileId">files.id of a Pascal source.</param>
    /// <returns>What RecordFileDepth kept; for a row written before 2.11, whether the file has a `read` or
    /// `member-access` reference, which only a deep scan stores.</returns>
    /// <remarks>So a deep file that reads nothing (declarations only) counts as shallow until it is indexed again.</remarks>
    function FileIsDeep(AFileId: Int64): Boolean;
    /// <summary>Content-hash skip: True when APath is stored with this sha256, whatever its mtime.</summary>
    /// <param name="APath">The file, as for FileIsUpToDate.</param>
    /// <param name="ASha">sha256 of the file's current raw bytes.</param>
    /// <returns>True when the stored row's sha256 equals ASha (the bytes are unchanged even if the mtime moved).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), DRagLint.Doc.SharedFacts.InactiveCode (DRagLint.Doc.SharedFacts.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.EditedSinceIndexed (DRagLint.Lint.UsesAudit.pas), DRagLint.LSP.UsesOnSave.TUsesOnSave.ComputeDropGate (DRagLint.LSP.UsesOnSave.pas), DRagLint.Query.ProjectNotes.FindProjectBuilds (DRagLint.Query.ProjectNotes.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileShaMatches(const APath: string; const ASha: string): Boolean;
    /// <summary>Content-hash skip: stores AMtimeUnix as APath's mtime without touching anything else, so the next run takes the plain up-to-date path.</summary>
    /// <param name="APath">The file, as for FileIsUpToDate.</param>
    /// <param name="AMtimeUnix">The file's current mtime, unix seconds.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RefreshFileMtime(const APath: string; AMtimeUnix: Int64);
    /// <summary>N-06: True when APath took a uses clause from an include file
    /// (a unit_uses row with origin_path) and that include is now missing or
    /// was modified after APath's last parse -- so the host must be re-parsed
    /// even though its own bytes are unchanged.</summary>
    /// <param name="APath">The host file, as for FileIsUpToDate.</param>
    /// <returns>False for a host with no include rows, an unindexed path, or a
    /// DB without the origin columns.</returns>
    /// <remarks>
    /// Lane INC: also watches every include recorded for APath by
    /// SetFileIncludes (consts, code, defines -- not only uses-bearing ones), so
    /// in a project DB editing or deleting any include re-parses each includer.
    /// Read-only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IncludeOriginsChanged(const APath: string): Boolean;
    /// <summary>Lane INC: records the include files AHostPath took in its last
    /// parse (every active include, nested ones too), replacing any earlier list.
    /// IncludeOriginsChanged reads it back.</summary>
    /// <param name="AHostPath">The host file, as for FileIsUpToDate.</param>
    /// <param name="AIncludes">Absolute include paths; empty clears the record. INCRPP:
    /// may also hold the project unit files an IF of the host read (a plain entry: the
    /// host is stale once the file is newer than its parse) and UNRESOLVED_INCLUDE_MARK
    /// entries (the host is stale once a file exists at that path).</param>
    /// <remarks>
    /// Stored in schema_meta under the key 'file_includes:' plus the
    /// lowercased stored host path (one row per host, values separated by '|'),
    /// so no schema change is needed. A row for a host that later leaves the DB
    /// is inert: it is only read for that host's own path.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.RememberIncludeSites (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetFileIncludes(const AHostPath: string; const AIncludes: TArray<string>);    // INBOX 2.2/2.3 (converter-editor team, 2026-08-02): read/write an arbitrary    // INBOX 2.2/2.3 (converter-editor team, 2026-08-02): read/write an arbitrary
    // schema_meta key. Used to carry the INDEXER FINGERPRINT -- see
    // TIndexer.ForceReparse -- so an engine upgrade can invalidate an otherwise
    // byte-identical file. '' when the key (or the table) is absent.
    /// <summary><!-- drag-lint:auto sum -->schema_meta key. Used to carry the INDEXER
    /// FINGERPRINT -- see TIndexer.ForceReparse -- so an engine upgrade can invalidate an
    /// otherwise byte-identical file. '' when the key (or the table) is absent.</summary>
    /// <param name="AKey"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.Execute (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.SurfaceAdapters.IndexProfileOf (DRagLint.Analysis.SurfaceAdapters.pas), DRagLint.CLI.Common.AddLibraryPendingNotes (DRagLint.CLI.Common.pas) (+74 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetMetaValue(const AKey: string): string                                                                     ;
    /// <summary>INITDEP (1.52.1): the init-dependency facts of one unit -- the OTHER units its
    /// initialization section reaches, directly or through a same-file routine it calls
    /// (spec docs\superpowers\specs\2026-11-19-init-dependency-facts-design.md).</summary>
    /// <param name="AUnitSymbolId">The unit's skUnit symbol id in THIS store.</param>
    /// <param name="ATargets">Out: the distinct target unit names; '?' marks an unbound reached
    /// ref (the facts are then incomplete).</param>
    /// <returns>False when this store carries no init-dependency facts (no init_deps_format stamp:
    /// an index built before 1.52.1); ATargets is then empty and means nothing.</returns>
    /// <remarks>
    /// Read-only. A stamped store returns True with an empty ATargets for a unit whose
    /// section reaches no other unit, or which has no initialization section. Written by the
    /// calls pass, so the facts are as fresh as the last resolve.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run.InitDepVerdict (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetInitDeps(const AUnitSymbolId: Int64; out ATargets: TArray<string>): Boolean;
    /// <param name="AKey"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AValue"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ClearSharedRebuildMarks (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.CommitAfterResolveOnly (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.CommitIndexerFingerprint (DRagLint.CLI.IndexRun.pas) (+10 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetMetaValue(const AKey, AValue: string)                                                                    ;
    /// <summary>Folds the write-ahead log back into the main database file, so
    /// the `.sqlite` is self-contained on disk without its `-wal` / `-shm`
    /// sidecars.</summary>
    /// <remarks>
    /// <para>Call at the END of a COMPLETED index run, after the fingerprints
    /// and `scan_type` are stamped. Until then the whole run may live in the
    /// sidecar: measured 2026-09-03 on a 3-member fixture whose run had
    /// finished and stamped -- main file 8 KB, `-wal` 758 KB, and a copy of the
    /// `.sqlite` alone carried no `scan_type` and no `files` rows at all.</para>
    /// <para>WHY IT IS NOT REDUNDANT WITH SQLite's OWN CHECKPOINT-ON-CLOSE. A
    /// one-shot run does checkpoint when the last connection closes, and there
    /// the stamp is durable. The hazard is every run whose process does NOT
    /// close cleanly straight after: `--watch`, an orphaned or killed engine, a
    /// resident LSP holding the same database, or any copy taken while a run is
    /// in flight. In those states a `.sqlite`-only copy silently reports
    /// "records no scan_type", which downgrades the database to UNKNOWN, where
    /// a folder scan into a PROJECT database is NOT refused -- the exact
    /// corruption that refusal exists to prevent.</para>
    /// <para>Best-effort: a checkpoint that cannot run must not fail the run
    /// that produced the data, for the same reason
    /// <see cref="DRagLint.Core.Interfaces.ISymbolStore.SetMetaValue"/> swallows
    /// its own failure.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ClearSharedRebuildMarks (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Checkpoint                                                                                                  ;
    /// <summary>Opens one outer transaction around a walk (PR #10 FILE BATCH): each
    /// file's own transaction then runs as a SAVEPOINT, and the outer one is
    /// committed every 256 files or 5 s. A no-op when one is open or the store is
    /// read-only.</summary>
    /// <remarks>
    /// Close it with EndFileBatch before any writer that is not a file
    /// transaction (prune, eviction, the resolve passes); Checkpoint closes it too.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.RereadEdited (DRagLint.CLI.IndexRun.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.Checkpoint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BeginFileBatch                                                                                              ;
    /// <summary>Commits and closes the batch BeginFileBatch opened; a no-op when none is.</summary>
    /// <exception cref="Exception">Re-raised after a rollback when the commit fails;
    /// the batch's files then re-parse on the next run.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.RereadEdited (DRagLint.CLI.IndexRun.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EndFileBatch                                                                                                ;
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMtimeUnix"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ASha"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALanguage"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TFileTxToken</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OpenFileTx(const APath: string; AMtimeUnix: Int64; const ASha: string; const ALanguage: string): TFileTxToken;
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="ASymbol"><!-- drag-lint:auto type -->const TSymbol</param>
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreSymbols (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UpsertSymbol(const AToken: TFileTxToken; const ASymbol: TSymbol): Int64                                      ;
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="ARef"><!-- drag-lint:auto type -->const TReference</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpsertReference(const AToken: TFileTxToken; const ARef  : TReference);
    procedure UpsertChunk    (const AToken: TFileTxToken; const AChunk: TChunk    );
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CommitFileTx  (const AToken: TFileTxToken);
    /// <summary>Sets the indexer fingerprint that CommitFileTx will stamp onto
    /// every file it commits from now on. '' (the default) disables stamping
    /// entirely.</summary>
    /// <param name="AFingerprint">The engine identity string --
    /// DRagLint.CLI.IndexerFingerprint's format, e.g.
    /// 'v=1.3.0-alpha;schema=21;pp=1;plat=win64'. Pass '' to stop stamping.</param>
    /// <remarks>
    /// Enables PER-FILE RESUME: an interrupted run leaves every file it
    /// finished stamped with the current engine, so the next run re-parses only
    /// the remainder instead of starting again. A 12.5-hour library walk that
    /// reached 4,748 of 6,978 files previously restarted from file 1.
    /// THE STAMP IS WRITTEN INSIDE THE PER-FILE TRANSACTION, which is the whole
    /// safety property: a kill commits the rows and the stamp together or
    /// neither. A caller that stamps outside that transaction recreates, per
    /// file, the silent-staleness bug fixed at database level in session 22 --
    /// rows marked done that were never parsed, skipped by the next run, with
    /// the index looking complete.
    /// Not stamping is always SAFE: a NULL stamp reads as "unknown" and the file
    /// is re-parsed. Wrongly stamping is not.
    /// Not thread-safe; call from the owning thread only.
    /// 1.56: a writable store also builds the additive index idx_refs_file_line here (the call
    /// marks the start of an index run), when it does not exist yet.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.ApplyIndexerFingerprint (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetIndexerFingerprint(const AFingerprint: string);
    /// <summary>The indexer fingerprint this file's rows were produced by, or ''
    /// when the file is absent from the index or was written before stamping
    /// existed.</summary>
    /// <param name="AFilePath">Any spelling of the path; matched exactly as
    /// FileIsUpToDate matches it, so the two always agree about which row a
    /// file is.</param>
    /// <returns>The stored fingerprint, or '' for "unknown -- re-parse it".</returns>
    /// <remarks>
    /// '' must never be read as "matches": that inverts the safe
    /// default and would skip files no engine has ever parsed.
    /// Not thread-safe; call from the owning thread only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileIndexedFingerprint(const AFilePath: string): string;
    /// <summary>Counts the indexed files a walk under AFingerprint has not parsed.</summary>
    /// <param name="AFingerprint">The fingerprint to compare each file's stamp with.</param>
    /// <returns>Files whose indexed_at_fingerprint differs from AFingerprint; a NULL
    /// stamp counts, because it means "unknown -- re-parse it".</returns>
    /// <remarks>
    /// Read-only. Not thread-safe; call from the owning thread only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.CommitAfterResolveOnly (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountFilesNotStampedWith(const AFingerprint: string): Int64;
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RollbackFileTx(const AToken: TFileTxToken);

    /// <summary>Every symbol whose bare name is AName (exact match first, a
    /// case-insensitive retry only on zero rows), in a TOTAL order a first-pick
    /// consumer can rely on: a real class/interface declaration BEFORE a
    /// forward-declaration stub of the same name (a stub -- `TFoo = class;` --
    /// has empty heritage and a single-line span, no members and no ancestor
    /// rows), then qualified_name, then an implemented routine before an
    /// unimplemented overload, then file_id, start_line, id.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// Result[0] is therefore never a stub when a body of the same name exists
    /// anywhere in the index, and is the lone stub when nothing else exists
    /// (a class whose body sits in an inactive $IFDEF branch still resolves as
    /// a class with no ancestors, never as some other class). Two REAL
    /// declarations of one name in two units keep qualified_name order.
    /// Pinned by tests\autotest\run_forward_decl_shadow.ps1.
    /// v23 (spec G7): AName may carry a generic parameter list as written in
    /// source ('TList&lt;T&gt;'); the lookup matches the BARE name and, when
    /// more than one row matches, prefers rows of the same arity, falling back
    /// to every row when none has that arity. Pinned by
    /// DLTester DLT.T4ds2.GenericSymbolNames.
    /// A DOTTED AName is tried VERBATIM first (generics stripped per segment,
    /// dots kept): a unit's name carries its dots ('A.Lib', 'Vcl.Controls'),
    /// so 'A.Lib' answers the unit row. Only when that finds nothing is it
    /// split per segment: the name match and the arity preference are the
    /// LAST segment's, and the rows are kept to those whose qualified name
    /// equals the stripped path or ends with it at a '.' boundary -- so
    /// 'TList&lt;T&gt;.Add' answers the METHOD gnB.TList.Add and 'gnA.TList'
    /// exactly gnA.TList, never gnB.TList. Both orders are pinned by the same
    /// guard (the unit case through `query unit-usage`, which has no
    /// qualified-name fallback of its own).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.RoutinesOfBareName (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.QueryVerbs.DoResolveUses (DRagLint.CLI.QueryVerbs.pas) (+202 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByExactName    (const AName : string): TArray<TSymbol>;
    /// <summary>Every symbol whose bare name is <paramref name="AName"/> under
    /// Delphi's case-INSENSITIVE identifier rule: the rows spelled exactly like
    /// AName first, in FindSymbolsByExactName's order, then the rows spelled in
    /// any other case, in that same order. For the lookups that DECIDE A
    /// BINDING (the index-time library oracle, the store's type resolvers, the
    /// query-time resolver).</summary>
    /// <param name="AName">The name as written at the site; dotted names,
    /// generic argument lists and forward stubs are handled as in
    /// FindSymbolsByExactName.</param>
    /// <returns>The case-insensitive row set; empty when nothing matches.</returns>
    /// <remarks>
    /// WHY (1.67 STORE-CASE, INBOX-store-exact-case): FindSymbolsByExactName
    /// retries case-insensitively only when the exact pass finds NOTHING, so a
    /// parameter or field spelled exactly like a call (`power`) hid
    /// System.Math.Power from `power(...)`. A binding lookup cannot use that
    /// contract; a display lookup keeps it.
    /// <para>Exact-case rows FIRST, so a consumer that takes the first row of a
    /// kind keeps the winner it had whenever the exact spelling has one; the
    /// other-case rows only add candidates the language says are the same
    /// identifier.</para>
    /// <para>Ignores CaseSensitiveLookups: that switch shapes what a query SHOWS,
    /// and binding follows the language.</para>
    /// <para>One NOCASE statement, served by idx_symbols_name_nocase. On a
    /// database that lacks that index (never opened writable since its DDL) the
    /// answer is FindSymbolsByExactName's, with its one-time stderr note,
    /// rather than a full-table scan per call.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen.IsLent (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding.VisibleEnumValue (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.CollectInterfaceImplNames.ListedInterfaceAsks (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.DeclaredOnlyReads (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.OnlyCalled (DRagLint.Diagnostics.DeadCodeChecks.pas) (+53 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByNameAnyCase(const AName: string): TArray<TSymbol>;
    /// <summary>1.70 LIBSPEED: the rows of FindSymbolsByNameAnyCase (or of FindSymbolsByExactName) whose kind
    /// is in <paramref name="AKinds"/>, in the same order -- filtered by the database, not by the caller.</summary>
    /// <param name="AName">The name as written at the site, as for the two unfiltered readers.</param>
    /// <param name="AKinds">The kinds wanted; an empty set answers no row.</param>
    /// <param name="AAnyCase">True = FindSymbolsByNameAnyCase's contract; False = FindSymbolsByExactName's, its
    /// retry rule included: the other spellings answer only when NO row of any kind has the exact one.</param>
    /// <returns>Exactly the unfiltered answer minus the rows of other kinds.</returns>
    /// <remarks>
    /// For a lookup that wants a type or a routine: a common name (Value, Sender) has thousands of
    /// parameter and local rows in a platform library, and reading them to drop them was most of the cost.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.DefaultPropOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ElementIsFunction.Meaning (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.IsCastName (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibOperatorsOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.NamedTypeClass.FromStore (DRagLint.Analysis.PurityStage.pas) (+72 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByNameOfKinds(const AName: string; const AKinds: TSymbolKindFilter; AAnyCase: Boolean = True): TArray<TSymbol>;
    /// <summary>Every symbol whose qualified_name equals <paramref name="AQName"/>
    /// exactly. A qualified name is NOT unique, so this routinely returns several
    /// rows.</summary>
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns>Rows ordered: a real declaration before a forward-declaration
    /// stub (class/interface, empty heritage, end_line &lt;= start_line -- the same
    /// predicate ResolveTypeNameToClass's IsStub and PropTree's
    /// IsForwardDeclClass apply after the fact), then a row carrying an
    /// implementation body, then file_id/start_line/id. Empty array when the name
    /// is not indexed.</returns>
    /// <remarks>
    /// The order is TOTAL -- id is unique, so no two rows can tie and one
    /// database always answers the same Result[0]. NOT guaranteed stable across a
    /// REBUILD: file_id and id are reassigned when the index is rebuilt, so two
    /// rows separated only by those can swap. It also does NOT decide which of two
    /// duplicate full definitions in two different files is the RIGHT one -- only
    /// which one comes first. Callers needing the right one must disambiguate by
    /// scope themselves.
    /// v23 (spec G7): AQName may carry a generic parameter list ('Unit.TBox&lt;K, V&gt;');
    /// the lookup matches the bare qualified name and prefers rows of the same
    /// arity, exactly as FindSymbolsByExactName does.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.CalleeSignatures (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.EdgeCall (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.OperatorsOf (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas) (+84 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByQualifiedName(const AQName: string): TArray<TSymbol>;
    // v0.42: file outline - every symbol declared in one file, ordered by
    // position. Backs the Structure form (was mis-using class-scoped surface).
    /// <summary><!-- drag-lint:auto sum -->v0.42: file outline - every symbol declared in
    /// one file, ordered by position. Backs the Structure form (was mis-using
    /// class-scoped surface).</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.BuildIndexSide (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.SurfaceAdapters.TryFingerprintOfIndex (DRagLint.Analysis.SurfaceAdapters.pas), DRagLint.CLI.ComponentReport.HoldsProject (DRagLint.CLI.ComponentReport.pas), DRagLint.CLI.DocExamples.CheckScope (DRagLint.CLI.DocExamples.pas) (+91 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByFile(const APath: string): TArray<TSymbol>                       ;
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.CollectRoutineFindings (DRagLint.Analysis.LintTree.pas), DRagLint.Convert.GlyphVacuum.CountRuntimeRefs (DRagLint.Convert.GlyphVacuum.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars.WritesOf (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.OnlyCalled (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Fix.Store.IsDeletableRoutine (DRagLint.Fix.Store.pas) (+8 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindReferencesTo(ASymbolId: Int64): TArray<TReference>                        ;
    /// <param name="ACalleeName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.WhoCalls.EmitTree (DRagLint.Charts.Q.WhoCalls.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Fix.Store.IsDeletableRoutine (DRagLint.Fix.Store.pas), DRagLint.LSP.Feature.ExecuteCommand.ShowCallers (DRagLint.LSP.Feature.ExecuteCommand.pas) (+18 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindCallersByName(const ACalleeName: string): TArray<TReference>              ;
    /// <summary>1.51.1 INC2 (B10, owner ruling OQ18): the refs bound to ASymbolId PER HOST only --
    /// written inside a code include that several units include, where this symbol is what one
    /// host binds while refs.symbol_id is NULL because another host binds elsewhere
    /// (ref_host_bindings, schema 26).</summary>
    /// <param name="ASymbolId">symbols.id of the target.</param>
    /// <returns>refs.id values, ascending; empty when there are none or the index predates the table.</returns>
    /// <remarks>
    /// A ref whose hosts agree is NOT listed: it carries refs.symbol_id like any other
    /// bound ref. FindCallersByName returns such a per-host ref with SymbolId 0.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Query.Callers.UsageRefsForName (DRagLint.Query.Callers.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetHostBoundRefIds(ASymbolId: Int64): TArray<Int64>;
    /// <summary>For each name, the number of DISTINCT call sites FindCallersByName would
    /// return for it, counted in ONE query per call instead of one materialised row set
    /// per name.</summary>
    /// <param name="ANames">Callee names; matched COLLATE NOCASE, like FindCallersByName.
    /// Duplicates are allowed and each gets its own slot. An empty array answers an empty
    /// array without touching the database.</param>
    /// <returns>Result[I] = count of distinct (file, start line) pairs among the refs whose
    /// name_text equals ANames[I]; same length and order as ANames.</returns>
    /// <remarks>
    /// <para>A call site is (file_id, start_line) WITHIN this store -- the same dedup
    /// draglint/callerCounts applies to FindCallersByName's rows (a `T.Run;` carries both a
    /// 'call' and a 'member-access' ref on one line). Counting across several stores still
    /// needs the rows: a site seen by two stores is one site.</para>
    /// <para>Exists because draglint/callerCounts asked FindCallersByName once per routine
    /// and resolved a path per returned row: 4.25 million rows and as many path queries for
    /// DevExpress dxBar.pas, 13 minutes. Read-only; served by idx_refs_name_nocase.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V152.UNCONN.Support.UcNamesReferenced (DRagLint.V152.UNCONN.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountCallerSitesByNames(const ANames: TArray<string>): TArray<Integer>        ;
    /// <summary>Every symbol id that appears as the target of at least one reference.</summary>
    /// <returns>Distinct non-zero refs.symbol_id values; empty if the index has no refs.</returns>
    /// <remarks>
    /// The set form of FindReferencesTo for callers that only ask "is this
    /// referenced AT ALL?" of many symbols. One scan answers the question for every
    /// symbol, where the per-symbol call costs one query each.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetReferencedSymbolIds: TArray<Int64>                                         ;
    /// <summary>Every distinct reference name in the index, lowercased.</summary>
    /// <returns>Distinct LowerCase(refs.name_text); empty if the index has no refs.</returns>
    /// <remarks>
    /// The set form of FindCallersByName, for the same reason. Lowercased
    /// because the query it replaces matches COLLATE NOCASE, and both that collation
    /// and Delphi's default LowerCase fold ASCII only -- so a lookup on
    /// LowerCase(Name) accepts exactly the rows the query would have returned.
    /// refs.name_text carries NO index, so FindCallersByName is a full table scan
    /// EVERY call: replacing N of those with one scan is the whole point.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V210.KeyRules.OperatorsMayBeUsed (DRagLint.V210.KeyRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetReferencedNamesLower: TArray<string>                                       ;
    /// <summary>True if this index could contain a test routine at all -- a
    /// once-per-run precondition for the per-symbol "Covered by:" walk.</summary>
    /// <returns>False only when NO file path contains 'Test' AND no recorded type
    /// ancestor is named 'TTestCase'. False is a PROOF that
    /// DRagLint.Doc.SymbolFacts.IsTestRoutine cannot return True for any symbol.</returns>
    /// <remarks>
    /// Deliberately a SUPERSET of the real test: it matches 'Test' anywhere
    /// in the path, not just in the file's base name, so it can only ever be too
    /// permissive. A gate that over-answers True costs one wasted walk; one that
    /// under-answers False would silently drop a real fact.
    /// Same shape as GetReferencedSymbolIds/GetReferencedNamesLower above -- a
    /// question asked once per run instead of once per symbol. Implementations
    /// MUST cache the answer per store: callers invoke it once per declaration
    /// and neither underlying column is indexed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.CoveredBy.TIndexTests.Create (DRagLint.Doc.CoveredBy.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasTestRoutineMarkers: Boolean                                                ;
    /// <summary>True when this index holds a type_ancestors row or a symbol named 'TTestCase'
    /// (case-insensitive) -- the only two sources a GetTransitiveAncestors row can satisfy
    /// TTypeAncestor.MatchesName('TTestCase') from: Name is a stored ancestor_name, ResolvedName
    /// the name of a symbol of this index (152b O6F).</summary>
    /// <returns>False is a PROOF that no ancestor walk over this store reaches TTestCase, by name or
    /// as an alias target, so DRagLint.Doc.SymbolFacts.IsTestRoutine's ancestry rule is False for
    /// every routine.</returns>
    /// <remarks>
    /// Not cached by the store: DRagLint.Doc.SymbolFacts memoizes it per run (cleared by
    /// ClearCoveredByMemos). type_ancestors.ancestor_name carries no index, so a call is one
    /// scan of that table at worst.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.CoveredBy.TIndexTests.Create (DRagLint.Doc.CoveredBy.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasTestCaseAncestryNames: Boolean;
    /// <param name="APattern"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ATopK"><!-- drag-lint:auto type -->Integer = 10</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Server.TLSPServer.ComputeWorkspaceSymbols (DRagLint.LSP.Server.pas), DRagLint.MCP.Server.TMCPServer.FindSymbolsInAll (DRagLint.MCP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsFuzzy(const APattern: string; ATopK: Integer = 10): TArray<TSymbol>;
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ReadFileLines (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.StoreUnitOf (DRagLint.CLI.CallGraph.pas) (+442 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFilePath(AFileId: Int64): string                                           ;
    /// <summary>From now on a bare unit name (`uses Knobs`) that fits a Vcl.* and an FMX.* unit is settled by the framework the
    /// index stored for the using file (its form file, else its project) before the ancestors of the file's classes are asked.</summary>
    /// <remarks>For readers only, once per store: what an earlier question derived is dropped. The index passes never call it, so
    /// what they write does not change. A unit whose own name begins with Vcl or FMX is judged by that name as before.</remarks>
    procedure UseStoredFrameworks                                                          ;
    /// <summary>The index file this store reads (the connection's Database parameter).</summary>
    /// <returns>The path as opened, or '' for a store with no file behind it (an in-memory
    /// database). Callers that need the file itself (check-init, a write-time cache key)
    /// test it with TFile.Exists.</returns>
    /// <remarks>
    /// v152 BK-VSHOVER (B51): replaces the hover's RTTI read of the private
    /// FConn field. Cheap, no query; safe from any thread that may use the store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Hover.DoHover (DRagLint.CLI.Hover.pas), DRagLint.CLI.Unwith.RunUnwith (DRagLint.CLI.Unwith.pas), DRagLint.Fix.V151.Legacy.FixWith (DRagLint.Fix.V151.Legacy.pas), DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) (+37 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DbPath: string;
    /// <summary>Every stored doc block carrying the <c>dl:wiki</c> marker,
    /// joined to its owning symbol and file.</summary>
    /// <returns>Candidate rows ordered by file then line; empty is a normal
    /// answer, and the common one -- most indexes have no wiki blocks.</returns>
    /// <remarks>
    /// On the INTERFACE rather than only the concrete store because
    /// TContextBundler.Build consumes it, and src\context must not acquire a
    /// dependency on src\storage to do so. The marker test is a pre-filter;
    /// DRagLint.Doc.Wiki.TWikiParser decides what is actually a topic.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Context.Bundler.TContextBundler.Build.MatchWikiTopics (DRagLint.Context.Bundler.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindWikiDocBlocks: TArray<TWikiDocRow>                                        ;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Int64&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ComponentReport.IndexedForms (DRagLint.CLI.ComponentReport.pas), DRagLint.CLI.ConfigAnchor.FindProjectFile (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.DocExamples.CheckScope (DRagLint.CLI.DocExamples.pas), DRagLint.CLI.DocVerbs.DoExceptionsSync (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.FormProject.TFormProject.Open (DRagLint.CLI.FormProject.pas) (+78 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetAllFileIds: TArray<Int64>                                                  ; { v0.43: for cycles / cross-file scans }
    /// <summary>GetAllFileIds without the .pas files MarkNonUnit marked: the rows a unit NAME may be looked up in.</summary>
    /// <returns>files.id in GetAllFileIds order; empty for an empty index.</returns>
    /// <remarks>A folder / library walk keeps the files row of a non-unit (a template, a script sample:
    /// DRagLint.Index.NonUnit) and stores no symbols from it. A map from file stem to file must be built from this
    /// list, else such a file takes the place of the real unit of that name, or stands for a unit that is not indexed
    /// (2.5 LIBBIND25). A real unit without symbols (a failed parse) is returned, and so is every other extension.</remarks>
    function GetUnitFileIds: TArray<Int64>;
    /// <summary>Path + recorded mtime for every indexed file, in ONE query.</summary>
    /// <returns>One entry per row of `files`, unordered. Empty for an empty index.</returns>
    /// <remarks>
    /// Backs the index-freshness sweep. Deliberately NOT built from
    /// GetAllFileIds + GetFilePath + GetFileMTime: that is 2N round trips, and a
    /// freshness check that is too slow to run on every command is a check that
    /// does not run. Says nothing about whether the files still exist on disk --
    /// that is the caller's comparison to make.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.Load (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.ChangedSince.CommonSourceFolder (DRagLint.CLI.ChangedSince.pas), DRagLint.CLI.ConvertApply.ReindexPreview (DRagLint.CLI.ConvertApply.pas), DRagLint.CLI.CycleFix.CountStaleFiles (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.CycleFix.ReindexTargetProblem (DRagLint.CLI.CycleFix.pas) (+12 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetAllFileStamps: TArray<TFileStamp>                                          ;
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.CollectNameJoinFindings (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.PurityStage.TPurityRun.ScanFiles (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.OtherVerbs.DoDumpRefs (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.QueryVerbs.DoQueryTypeUsage (DRagLint.CLI.QueryVerbs.pas) (+64 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetReferencesFromFile(AFileId: Int64): TArray<TReference>                     ; { v0.43: uses-audit }
    /// <summary>The ref in AFileId whose name span covers (ALine, ACol) on one line -- the
    /// indexed binding of the identifier under a cursor.</summary>
    /// <param name="AFileId">The file; 0 or unknown returns Default(TReference).</param>
    /// <param name="ALine">1-based line.</param>
    /// <param name="ACol">1-based column (refs.start_col is 1-based, end_col exclusive).</param>
    /// <returns>Id, SymbolId, Kind, NameText, span, ReceiverText, ReceiverTypeText, ExternalTarget and
    /// ExternalKind of the narrowest covering ref, a bound one before an unbound one of the same span;
    /// Id = 0 when no ref covers the position.</returns>
    /// <remarks>
    /// 1.52 EXTGAPS (D7b): typeat/hover answer a bare identifier from the resolver's
    /// binding first, not from a by-name lookup. Read-only, one indexed query.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.UnassignedProof.UnassignedProved.IsDeclared (DRagLint.Diagnostics.UnassignedProof.pas), DRagLint.Fix.Stmt.SameSpelledUses (DRagLint.Fix.Stmt.pas), DRagLint.Lint.Autofix.EndsInCall (DRagLint.Lint.Autofix.pas), DRagLint.Lint.FixPlace.RoutineOf (DRagLint.Lint.FixPlace.pas) (+12 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindReferenceAt(AFileId: Int64; ALine, ACol: Integer): TReference;
    /// <summary>The refs in AFileIds whose NAME, or whose receiver's base type
    /// (the receiver text before any generic argument list), is one of
    /// ALowerNames -- compared ASCII-case-insensitively, as SameText compares.</summary>
    /// <param name="AFileIds">The files to read; empty returns nothing.</param>
    /// <param name="ALowerNames">The names, already lowered A-Z only.</param>
    /// <param name="AEnclosingId">Only the refs inside this routine (2.11: found by its own index, not by reading the file's refs); 0 = all.</param>
    /// <returns>Matching refs (receiver_text read), by file, line and column.</returns>
    /// <remarks>
    /// Gitea drag-lint#39: `query unit-usage` read EVERY ref of every
    /// importing file to keep a few; the filter now runs inside SQLite.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas), DRagLint.Doc.BareCalls.ReadsUnboundName (DRagLint.Doc.BareCalls.pas), DRagLint.Doc.Drift.CallbackArgumentRaises (DRagLint.Doc.Drift.pas), DRagLint.Doc.Drift.RoutineStillCallsLibrary (DRagLint.Doc.Drift.pas), DRagLint.Lint.ClassMetrics.TClassMetrics.Run.FanInSourceFiles (DRagLint.Lint.ClassMetrics.pas) (+7 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindRefsNamingInFiles(const AFileIds: TArray<Int64>; const ALowerNames: TArray<string>; AEnclosingId: Int64 = 0): TArray<TReference>;
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WriteIndexStudioSummary (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoSelfTestRecreate (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountSymbols   : Int64;
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WriteIndexStudioSummary (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountReferences: Int64;
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WriteIndexStudioSummary (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryFresh.CountLiveFiles (DRagLint.CLI.LibraryFresh.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CountFiles     : Int64;

    /// <summary>Deletes every indexed file whose path lies under one of ARoots
    /// and NO LONGER EXISTS on disk, together with everything that hangs off it
    /// (symbols, refs, uses, docs, DI bindings, string literals, ...).</summary>
    /// <param name="ARoots">The roots just walked. A file outside all of them is
    /// left alone no matter what: indexing one subfolder must never purge the
    /// rest of the DB. An empty array prunes NOTHING.</param>
    /// <param name="ADryRun">True COMPUTES the sweep and deletes NOTHING: the
    /// same paths come back, the index is left exactly as it was. This is what
    /// makes `--no-prune` a preview rather than a silent no-op -- a caller about
    /// to sweep a multi-gigabyte corpus can see the list first.</param>
    /// <returns>The paths removed -- or, under ADryRun, the paths that WOULD be
    /// removed -- in the order encountered; empty if none.</returns>
    /// <remarks>
    /// An incremental walk adds new files and refreshes changed ones but
    /// has no notion of a file that went away, so rows for deleted/moved/renamed
    /// source outlive it and keep feeding the linter -- findings get reported
    /// against paths that do not exist, and the totals used to judge a cleanup are
    /// wrong. "Does not exist on disk" is the only deletion predicate; a file that
    /// is merely out of the walk's filter is never touched.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PruneMissingFiles(const ARoots: TArray<string>; ADryRun: Boolean = False): TArray<string>;

    /// <summary>Deletes every indexed file whose path lies under one of ARoots
    /// and is NOT named in AInScopeAbsPaths, together with everything that hangs
    /// off it (symbols, refs, uses, docs, DI bindings, string literals and their
    /// FTS5 shadow rows).</summary>
    /// <param name="ARoots">The roots this run walked. A file outside all of
    /// them is left alone whatever the scope says: indexing one project must
    /// never purge another's rows from a shared DB. An empty array evicts
    /// NOTHING.</param>
    /// <param name="AInScopeAbsPaths">Every file the run considers in scope --
    /// for a PROJECT scan the expanded compile closure, for a LIBRARY scan the
    /// files the walk admitted after its excludes and ignore rules. Absolute
    /// paths; matched case-insensitively on the same canonical spelling as
    /// files.path. An EMPTY array evicts NOTHING (see remarks).</param>
    /// <param name="ADryRun">True COMPUTES the sweep and deletes NOTHING: the
    /// same paths come back, the index is left exactly as it was. `--no-prune`
    /// passes it, which is what turns that flag from a silent no-op into the
    /// preview the CLI help promises -- eviction over the shared Library
    /// corpora is otherwise unreviewable before the fact.</param>
    /// <returns>The paths removed -- or, under ADryRun, the paths that WOULD be
    /// removed -- in the order encountered; empty if none.</returns>
    /// <exception cref="EDatabaseError">Raised when the delete cannot be applied
    /// (a read-only or locked DB). The sweep is one transaction, so the index is
    /// left exactly as it was.</exception>
    /// <remarks>
    /// The counterpart to PruneMissingFiles, and the one it cannot
    /// stand in for: prune deletes a file that has left the DISK, this deletes a
    /// file that still EXISTS and has left the SCOPE. Nothing did that before,
    /// so a unit dropped from a .dproj, an archive copy under an ignored folder,
    /// or a tree a newly added `exclude` glob now covers kept answering queries
    /// forever -- from source the project does not compile. Measured: the YADF
    /// index carried 5 `.private\` copies and 104 files from a sibling repo
    /// through every reindex, and one stale archived copy of a single unit
    /// accounted for 157 of 321 apparently-unresolved call refs.
    /// AN EMPTY IN-SCOPE SET EVICTS NOTHING, deliberately. "The walk admitted no
    /// file" is far more often a mistyped root, an unreadable directory or a
    /// half-failed run than a genuine "everything left scope", and the cost of
    /// the two readings is not symmetric: guessing wrong here empties a corpus.
    /// A caller that really means "drop everything" has ClearAllFiles.
    /// Call it AFTER the walk and BEFORE the resolve passes, the ordering
    /// PruneMissingFiles uses, so unit_uses.target_file_id and the ancestry /
    /// helper / call edges are recomputed against the survivors instead of being
    /// left pointing at rows that just went away.
    /// Not thread-safe; call on the indexing thread with no walk in flight.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EvictOutOfScopeFiles(const ARoots, AInScopeAbsPaths: TArray<string>;
      ADryRun: Boolean = False): TArray<string>;

    /// <summary>Deletes EVERY row in `files` and everything that hangs off it
    /// (symbols, refs, uses, docs, DI bindings, string literals and their FTS5
    /// shadow rows, ...), leaving an index that holds no source at all.</summary>
    /// <returns>The number of `files` rows removed; 0 when the DB was already
    /// empty.</returns>
    /// <exception cref="EDatabaseError">Raised when the delete cannot be
    /// applied (a read-only or locked DB). The caller must NOT then proceed to
    /// index: a half-cleared DB is worse than either mode.</exception>
    /// <remarks>
    /// The MODE axis of indexing: `--rebuild` calls this before the
    /// walk so the run starts from nothing, which is the only way a file that
    /// has LEFT the scope (as opposed to left the disk -- that is
    /// PruneMissingFiles) can be got rid of.
    /// ROWS, NOT THE FILE. Deleting the .sqlite would be simpler and is wrong
    /// twice over: the schema, its applied migrations and any settings stored
    /// beside them would go with it, and the file handle would be dropped
    /// underneath whoever else has the DB open -- the IDE design-time plugin
    /// holds one for the whole session.
    /// Tables that do not descend from `files` (the fb_* Firebird metadata
    /// snapshot, orm_links, schema_meta/meta) are NOT touched: they were not
    /// produced by a source walk, so a source rebuild has no business
    /// discarding them.
    /// Not thread-safe; call on the indexing thread with no walk in flight.
    /// Stamps schema_meta REBUILD_IN_PROGRESS_META_KEY = '1' (in the clearing
    /// commit), so DbMembership reads the DB as unknown until a completed walk
    /// clears the stamp (B-23).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ClearAllFiles: Integer;

    // v0.17: blast-radius pack
    /// <summary><!-- drag-lint:auto sum -->v0.17: blast-radius pack</summary>
    /// <param name="ASymbolName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADepth"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TImpactLevel&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoUsages (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.LSP.Server.TLSPServer.HandleUsages (DRagLint.LSP.Server.pas), DRagLint.Query.CrossImpact.AnswerProject (DRagLint.Query.CrossImpact.pas) (+2 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindTransitiveCallers(const ASymbolName: string; ADepth: Integer): TArray<TImpactLevel>            ;
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIncludeImpl"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AAllVisibility"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSurfaceLine&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Wiring.DoSurface (DRagLint.CLI.Wiring.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetClassSurface(const AQName: string; AIncludeImpl, AAllVisibility: Boolean): TArray<TSurfaceLine> ;
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSliceChunk&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSlice (DRagLint.CLI.OtherVerbs.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolSlice(const AQName: string): TArray<TSliceChunk>                                          ;
    /// <param name="ACalleeName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AContextLines"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.MCP.Server.TMCPServer.FindCallersText (DRagLint.MCP.Server.pas), DRagLint.Query.Callers.NameCallersForName (DRagLint.Query.Callers.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindCallersByNameWithContext(const ACalleeName: string; AContextLines: Integer): TArray<TReference>;

    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ADoc"><!-- drag-lint:auto type -->const TParsedDoc</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreSymbols (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpsertSymbolDoc(const AToken: TFileTxToken; ASymbolId: Int64; const ADoc: TParsedDoc);
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TParsedDoc</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Context.Bundler.TContextBundler.Build (DRagLint.Context.Bundler.pas), DRagLint.Doc.Drift.ContractClasses (DRagLint.Doc.Drift.pas), DRagLint.Doc.ExampleCheck.CheckedExamples (DRagLint.Doc.ExampleCheck.pas), DRagLint.Doc.FromBase.ShownDoc (DRagLint.Doc.FromBase.pas), DRagLint.LSP.Completion.TLspCompletion.MakeCompletionItem (DRagLint.LSP.Completion.pas) (+7 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolDoc(ASymbolId: Int64): TParsedDoc;

    // v0.40.4: uses-clause persistence + queries.
    /// <summary><!-- drag-lint:auto sum -->v0.40.4: uses-clause persistence + queries.</summary>
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="AUse"><!-- drag-lint:auto type -->const TUnitUse</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpsertUnitUse(const AToken: TFileTxToken; const AUse: TUnitUse);
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DeleteUnitUsesForFile(AFileId: Int64);
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TUnitUse&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.BuildIndexSide (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.SurfaceAdapters.TryFingerprintOfIndex (DRagLint.Analysis.SurfaceAdapters.pas), DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.LintRun.CircularUsesForFile (DRagLint.CLI.LintRun.pas), DRagLint.CLI.QueryVerbs.DoResolveUses (DRagLint.CLI.QueryVerbs.pas) (+80 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetUnitUsesForFile(AFileId: Int64): TArray<TUnitUse>          ;
    /// <param name="AUnitNameNorm"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TUnitUse&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryUnitUsageProjectWide (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.ProjectNotes.UsesUnit (DRagLint.Query.ProjectNotes.pas), DRagLint.Refactor.DeadCode.TDeadCodeFinder.Find (DRagLint.Refactor.DeadCode.pas), DRagLint.Refactor.Rename.TRenameRefactoring.IncludeUseReason (DRagLint.Refactor.Rename.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindUsersOfUnit(const AUnitNameNorm: string): TArray<TUnitUse>;
    /// <summary>Unit pairs whose ONLY dependency link is one or more interface-section
    /// global variables -- relocating them deletes the uses edge (and injecting
    /// them, when every one of them is interface-typed).</summary>
    /// <returns>One row per (reader, declarer) pair; empty when none or on a pre-v13 DB.</returns>
    /// <remarks>
    /// The approved di-globals shape (owner ruling 2026-08-30). NOT 'flag global reads',
    /// which was refuted at 1,987 client / 745 server reads; this asks the narrower
    /// decoupling question and measures 8 / 29 / 0 on ORM3 server / client / this repo.
    /// Reference rows carry symbol_id NULL, so the join is BY NAME. Two mitigations keep
    /// that honest, both biased to UNDER-count: a name declared in more than one file is
    /// discarded as ambiguous rather than guessed at, and a name the reading unit also
    /// declares is discarded because it would shadow. A pair must additionally exist in
    /// unit_uses, so the rule can never advise deleting an edge that is not there.
    /// Sub-second on a 144 MB index (measured 0.92 s), but it is a full refs scan --
    /// call it only when the rule is actually enabled.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.CollectGlobalOnlyUsesEdges (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindGlobalOnlyUsesEdges: TArray<TGlobalOnlyEdge>;

    /// <summary>Every DECLARING SITE of an interface-section, unit-level const
    /// or var name that is declared in two or more indexed units -- the
    /// hazard being that Delphi resolves the unqualified name through the uses
    /// clause in reverse order, so reordering a uses entry silently changes
    /// which declaration compiles.</summary>
    /// <returns>Site rows ordered by (lower(name), lower(path), start_line) so
    /// the caller can group by name in one pass; empty when the project has no
    /// duplicates. Never raises.</returns>
    /// <remarks>
    /// Backs the 'duplicate-global-decl' rule. Symbols-only -- it does
    /// not join refs, so it costs 0.05 s on a 144 MB index and needs no opt-in
    /// gate.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDuplicateGlobalDecls: TArray<TDuplicateDeclSite>;

    /// <summary>EVERY interface-section, unit-level declaring site in this
    /// store -- the same population FindDuplicateGlobalDecls draws from, without
    /// the "in two or more units" requirement.</summary>
    /// <returns>Site rows ordered by (lower(name), lower(path), start_line) so
    /// the caller can group by name in one pass; empty when the store has none
    /// or is too old to answer. Never raises.</returns>
    /// <remarks>
    /// Backs the LIBRARY tier of 'duplicate-global-decl' (2026-09-16): the
    /// project's globals are enumerated here and each name is then looked up in
    /// the library store by FindSymbolsByExactName, which is indexed. Called on
    /// the PROJECT store only; a library-sized store would return millions of
    /// rows, and nothing needs that.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.CollectLibraryMasking (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDuplicateGlobalDecls.LoadDeclSites (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindGlobalDeclSites: TArray<TDuplicateDeclSite>;

    /// <summary>For every resolved uses edge, how many DISTINCT unambiguous
    /// interface-section unit-level vars and consts of the target the reader
    /// actually references -- the coupling census.</summary>
    /// <returns>One row per (reader, target) pair that draws at least one such
    /// name, heaviest first; empty when none. Never raises.</returns>
    /// <remarks>
    /// Backs the 'uses-global-census' rule. Same full-refs-scan cost
    /// class as FindGlobalOnlyUsesEdges (1.26 s on a 144 MB index), so its
    /// caller is gated on OptedIn rather than filtered afterwards.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.CollectUsesGlobalCensus (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindUsesGlobalCensus: TArray<TUsesCensusEdge>;
    /// <summary>The GUI framework this index's own code actually writes in its
    /// `uses` clauses -- the leading namespace segment ('Vcl' or 'FMX', the
    /// pair being DRagLint.Core.Model.IsGuiFrameworkPrefix's to name), or ''
    /// when the index names neither or names both equally often.</summary>
    /// <returns>The winning segment, spelled as the source spells it; '' for
    /// "no answer", which callers must treat as "do not prefer either".</returns>
    /// <remarks>
    /// Ask this of a PROJECT index only. A LIBRARY index carries both
    /// frameworks by construction -- the IDE Library Path holds Vcl.* and FMX.*
    /// alike -- so its answer describes the RTL rather than any consumer and
    /// means nothing.
    /// Counted over unit_uses, so it reports what the indexed code WRITES, not
    /// what it links. A tie returns '': a project that genuinely uses both has
    /// no single framework to prefer, and inventing one is precisely the silent
    /// pick this exists to avoid.
    /// Not thread-safe; call from the owning thread only.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GuiFrameworkInUse: string;
    /// <summary>Whole-DB post-index pass: RECOMPUTES unit_uses.target_file_id
    /// for every row, from the used unit's name and the set of indexed file
    /// names. Idempotent.</summary>
    /// <remarks>
    /// Two rules, in order: (A) the used unit's name equals a file's
    /// lowercased basename stem ('Vcl.Controls' -&gt; Vcl.Controls.pas); or
    /// (B) for a BARE name only, exactly one indexed stem carries that name as
    /// its last dotted segment AND that stem is not in a GUI framework
    /// namespace ('Grids' -&gt; Data.Grids.pas -- Delphi's unit scope names).
    /// Anything else is left NULL.
    /// CLEARS THE COLUMN FIRST, so it REPAIRS a stale or wrong value instead of
    /// only filling gaps -- an incremental re-index that does not re-parse a
    /// file would otherwise preserve that file's old targets forever. Runs in
    /// one transaction, so a failure rolls back to the previous values. Any
    /// caller holding a target_file_id across this call must re-read it.
    /// GUARANTEES that rule B never resolves a row to a Vcl.* or FMX.* file
    /// (criterion 5, structural -- not a property of what happens to be
    /// indexed). Rule A is a name equality the unit itself stated and is
    /// deliberately not restricted that way.
    /// GUARANTEES that a resolved target is a <c>.pas</c> file, and NOTHING
    /// beyond that: any other extension is excluded (.dfm, .dpr, .dpk and .inc
    /// among them) before a stem is computed. The test is case-insensitive, so an
    /// uppercase <c>.PAS</c> path is still a candidate.
    /// It is an EXTENSION test and no more. It does NOT guarantee that the target
    /// declares a unit at all, let alone a unit of that name: a .pas holding only
    /// a <c>program</c> or <c>library</c> header, an include-style fragment
    /// named .pas, or one the parser failed on all satisfy it.
    /// GUARANTEES ONLY that some indexed .pas is named after the used unit --
    /// NOT that it is the file the compiler would have picked. Two indexed
    /// copies of one unit collide on a stem and an arbitrary one wins.
    /// ANCESTOR RESOLUTION DOES NOT READ THIS COLUMN (ResolveAncestry scopes
    /// textually), so an index predating this pass is not thereby wrong about
    /// ancestry. ResolveHelpers, the call resolver and the deps report do read
    /// it.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas), DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveUnitUseTargets;
    // v11 (M1): type & hierarchy resolution. ResolveAncestry is a whole-DB
    // post-index pass (run after ResolveUnitUseTargets) that splits each
    // class/interface's `heritage` text, resolves each ancestor to a defining
    // symbol in the scope of the declaring unit -- textually, by the shared
    // rule PickAncestorCandidateByScope, so it needs no resolved uses graph --
    // and writes type_ancestors edges. An ancestor it cannot disambiguate is
    // written unresolved (ancestor_kind '?'), never guessed.
    /// <summary><!-- drag-lint:auto sum -->v11 (M1): type &amp; hierarchy resolution.
    /// ResolveAncestry is a whole-DB post-index pass (run after ResolveUnitUseTargets)
    /// that splits each class/interface's `heritage` text, resolves each ancestor to a
    /// defining symbol in the scope of the declaring unit -- textually, by the shared
    /// rule PickAncestorCandidateByScope, so it needs no resolved uses graph -- and
    /// writes type_ancestors edges. An ancestor it cannot disambiguate is written
    /// unresolved (ancestor_kind '?'), never guessed.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas), DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveAncestry;
    /// <summary>v15: whole-DB helper-resolution pass (run after ResolveAncestry).
    /// Links each record/class helper's target type name to its defining symbol,
    /// resolving cross-unit via the units-in-scope graph. Committed to
    /// type_helpers table.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas), DRagLint.LSP.Server.TLSPServer.BuildEphemeralStore (DRagLint.LSP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveHelpers;
    /// <summary>v14 (D5): whole-DB call-resolution pass (run after ResolveAncestry,
    /// which it depends on for the ancestor chain). Wipes call_edges, then types
    /// the receiver of every 'call' ref and writes a resolved edge (target symbol +
    /// 'certain'|'ambiguous' confidence) for each site it can resolve; unresolved
    /// sites get no row (FP-conservative). Rebuilds all edges each run.</summary>
    /// <param name="AExtraStores">v21: other open indexes -- the platform
    /// LIBRARY db in practice -- consulted ONLY for calls this index cannot
    /// resolve. A hit is recorded as a qualified NAME on refs.external_target,
    /// never as a call_edges row, because target_symbol_id is a NOT NULL FK
    /// into THIS db. Empty (the default) keeps the pre-v21 behaviour exactly.</param>
    /// <param name="AClearFirst">True = drop every call edge and refs.symbol_id first (a stale resolver
    /// or --resolve-only). The clear runs INSIDE the pass's own transaction, so readers keep the previous
    /// complete edges until the one COMMIT, a pass that raises rolls the clear back too, and the pass is
    /// always whole-database. It must stay inside: this pass must be the OUTERMOST transaction. Nested
    /// (as a SAVEPOINT) every row write releases a statement savepoint at a non-zero sub-journal offset,
    /// and SQLite walks the in-memory sub-journal from its head each time, which is quadratic in the
    /// pass (1.42 re-parse: 343 s -> 2348 s on a 450k-ref index; run_calls_pass_no_savepoint_guard).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ResolveCallsClearingFirst (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveCallTargets(const AExtraStores: TArray<ISymbolStore> = nil; AClearFirst: Boolean = False);
    /// <summary>Rebuilds dispatch_edges (base method -> override / implementing
    /// method) and classref_args (call site -> class passed to a `class of`
    /// parameter) from the stored parse and call_edges. Run right after
    /// ResolveCallTargets.</summary>
    /// <param name="AExtraStores">Library stores, consulted only to recognise a
    /// library class-reference type (Vcl.Forms.TFormClass); may be nil.</param>
    /// <remarks>
    /// Wipes both tables and writes them in one transaction; logs one
    /// `dispatch:` ResolveLog line with the row and decline counts. Spec
    /// docs\superpowers\specs\2026-10-26-extract-polymorphic-form-launches.md.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolveDispatch(const AExtraStores: TArray<ISymbolStore> = nil);
    /// <summary>True when call_edges holds no rows although the index does hold
    /// call-site refs -- i.e. the edge set is missing rather than genuinely
    /// empty.</summary>
    /// <returns>True for a pre-D5 index, one whose call_edges a schema migration
    /// just recreated, or one an interrupted pass emptied. False for a healthy
    /// index and for a corpus with no call sites at all.</returns>
    /// <remarks>
    /// Callers that skip ResolveCallTargets because nothing changed ON
    /// DISK must consult this first: "no file changed" only implies "every edge
    /// still holds" if the edges were there to begin with. Without it such a
    /// database stays broken across every future reindex, and
    /// `find-callers --resolved` answers nothing without erroring.
    /// Errs towards True -- rebuilding costs time, not correctness.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.Checkpoint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallEdgesNeedRebuild: Boolean;
    /// <summary>Transitive ancestor closure of the symbol (resolved edges are
    /// walked recursively; unresolved ones are name-only leaves). Cycle-safe,
    /// hop-capped.</summary>
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TTypeAncestor&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.AncestorsOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Charts.Q.Hierarchy.AncestorsOf (DRagLint.Charts.Q.Hierarchy.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Convert.Apply.BoundAccessSites.ScopeOf (DRagLint.Convert.Apply.pas), DRagLint.Convert.Apply.FindClassMember.Search (DRagLint.Convert.Apply.pas) (+89 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetTransitiveAncestors(ASymbolId: Int64): TArray<TTypeAncestor>;
    /// <summary>2.1 FACTSPEED: until the matching EndAncestorBulk, GetTransitiveAncestors reads the direct ancestor
    /// rows of every symbol from one in-memory copy of type_ancestors, loaded here, instead of one query per hop.
    /// The walk and its answers are unchanged.</summary>
    /// <remarks>For a phase that asks for the ancestors of very many types and writes no type_ancestors row
    /// meanwhile (a write is not seen until EndAncestorBulk). Calls nest; the copy goes with the outermost End.
    /// Owning writer thread only.</remarks>
    procedure BeginAncestorBulk;
    /// <summary>Ends the BeginAncestorBulk it matches; the outermost one drops the copy.</summary>
    procedure EndAncestorBulk;
    /// <summary>2.1 FACTSPEED3: every param and every local_var symbol of the index in one read, in id order -- the
    /// rows FindSymbolsByKind('param' / 'local_var', False, MaxInt) returns, with only Id, Kind, ParentId, Name,
    /// StartLine and StartCol filled (every other field is Default).</summary>
    /// <param name="AParams">The param rows.</param>
    /// <param name="ALocals">The local_var rows.</param>
    /// <remarks>For the purity contexts, which read no other field. Owning writer thread only.</remarks>
    procedure FindParamAndLocalBriefs(out AParams, ALocals: TArray<TSymbol>);
    /// <summary>True when class/interface AClassName (resolved in-scope of
    /// AFileId) has AAncestorName anywhere in its transitive ancestor closure.</summary>
    /// <param name="AClassName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAncestorName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Diagnostics.FlowChecks.ConstructorTransfersOwnership (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.DescendsViaSplitChain (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.SlLeakingClass (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.LifetimeShapeChecks.TShapeRun.DescendsFrom (DRagLint.Diagnostics.LifetimeShapeChecks.pas) (+16 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsDescendantOf(const AClassName, AAncestorName: string; AFileId: Int64): Boolean;
    /// <summary>The name-only leaves of AClassName's ancestor closure -- every
    /// edge THIS index could not link to a defining symbol. Distinct, in walk
    /// order. The other half of a SPLIT ANCESTRY CHAIN: when a project class
    /// descends a library class, the project walk stops here, and these are the
    /// names the climb must continue from in the library index.</summary>
    /// <param name="AClassName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// Candidate-scoped identically to IsDescendantOf (same
    /// TypeCandidateIds), so the two cannot disagree about which type the name
    /// meant. Query-side reader: it writes nothing and never runs from a
    /// resolve walk.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.DescendsViaSplitChain (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.SlLeakingClass (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.NamingChecks.ClassifyClassOrigin (DRagLint.Diagnostics.NamingChecks.pas), DRagLint.Lint.ProjectRules.ProjChainMembers (DRagLint.Lint.ProjectRules.pas), DRagLint.Query.LockSites.TLockSiteLoader.LockTypeOf (DRagLint.Query.LockSites.pas) (+7 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnresolvedAncestorNames(const AClassName: string; AFileId: Int64): TArray<string>;
    /// <summary>Every class whose transitive ancestor set includes AAncestorName
    /// (the reverse of IsDescendantOf). Distinct class names, sorted. Backed by a
    /// single indexed lookup on type_ancestors.ancestor_name. The walk crosses a
    /// plain TYPE ALIAS standing in heritage position (`TcxBaseButton =
    /// TCustomButton; TcxCustomButton = class(TcxBaseButton)`), but an alias
    /// name is never part of the answer -- only names reached as a class are.</summary>
    /// <param name="AAncestorName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// A strong alias (`= type TBase`) carries no heritage row and is neither
    /// crossed nor emitted. Pinned by tests\autotest\run_descendants_alias_hop.ps1.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Hierarchy.DescendantsOf (DRagLint.Charts.Q.Hierarchy.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.RepoDfmWrite.IndexedBdeClasses (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.Convert.Apply.FindDescendantUses.CollectClassesAndFields (DRagLint.Convert.Apply.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds (DRagLint.Convert.PropTree.pas) (+18 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDescendantNames(const AAncestorName: string): TArray<string>;
    /// <summary>Transitive descendants of AAncestorName, restricted to symbols
    /// of AKind ('class' or 'interface'), sorted and case-insensitively
    /// distinct.</summary>
    /// <param name="AAncestorName">Bare type name. Matched COLLATE NOCASE.</param>
    /// <param name="AKind">The symbols.kind to EMIT -- 'class' or 'interface'.
    /// It does not restrict the WALK.</param>
    /// <returns>Sorted distinct names; empty when nothing of that kind
    /// descends from AAncestorName.</returns>
    /// <remarks>
    /// <para>NOT a generalisation of <see cref="FindDescendantNames"/>, and the
    /// difference is load-bearing. FindDescendantNames admits only 'class' and
    /// 'type' rows INTO THE WALK, so a chain that passes THROUGH an interface
    /// is cut: IFIBDataSet -> IFIBSQLObject -> IFIBObject yields nothing for
    /// IFIBObject. That is correct for its caller -- it backs the conversion
    /// editor's class pickers, which must never be offered an interface -- so
    /// its behaviour is deliberately left alone rather than widened.</para>
    /// <para>This routine admits 'class', 'type' AND 'interface' rows into the
    /// walk and filters only what it EMITS, which is what lets an interface
    /// hierarchy answer at all. Measured 2026-09-16: on library-Win64,
    /// `query descendants --of IFIBObject` returns nothing while the index
    /// holds IFIBConnect, IFIBSQLObject and IFIBTransaction.</para>
    /// <para>Aliases: a weak alias (`TA = TB;`) carries its own heritage row and
    /// is crossed; it is emitted only when AKind is 'type'. A strong alias
    /// (`= type TB`) carries no heritage row and is neither crossed nor
    /// emitted -- the same rule FindDescendantNames documents.</para>
    /// <para>Not thread-safe; call from the owning thread only.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Lint.SpeculativeGenerality.TFileMemo.ClassesBelow (DRagLint.Lint.SpeculativeGenerality.pas), DRagLint.Query.CrossImpact.AnswerLibraryImplementors (DRagLint.Query.CrossImpact.pas), DRagLint.Query.Implementors.AddLibrary (DRagLint.Query.Implementors.pas), DRagLint.Query.Implementors.ImplementingClassesOfCtx (DRagLint.Query.Implementors.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDescendantNamesOfKind(const AAncestorName, AKind: string): TArray<string>;
    /// <summary>True when AClassName's transitive closure reaches AInterfaceName
    /// via an interface-kind edge (i.e. AClassName implements that interface).</summary>
    /// <param name="AClassName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AInterfaceName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ImplementsInterface(const AClassName, AInterfaceName: string; AFileId: Int64): Boolean;
    /// <summary>Resolve a type name to its broad category: intrinsics by name
    /// first, then a declared class/interface/enum/record symbol's kind, chasing
    /// `type X = Y` aliases to a fixpoint. AFileId disambiguates same-named types
    /// (prefer the one declared in that file). tcUnknown when unresolvable.</summary>
    /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TTypeCategory</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check.CheckRoutine (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Lint.ClassMetrics.TClassMetrics.Run.RTC (DRagLint.Lint.ClassMetrics.pas), DRagLint.Lint.InReach.CategoryInReach (DRagLint.Lint.InReach.pas), DRagLint.Lint.InReach.CategoryInReach.CategoryOf (DRagLint.Lint.InReach.pas) (+4 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeCategory(const ATypeName: string; AFileId: Int64): TTypeCategory;
    /// <summary>Lowercased names of every virtually-dispatched method visible on
    /// AClassName -- its own virtuals plus those inherited from resolved ancestors
    /// (cross-unit). Backs cross-unit virtual-method-in-constructor.</summary>
    /// <param name="AClassName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.AddNamedFromStore (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Diagnostics.DeclParityChecks.TParityRun.LibVirtOf (DRagLint.Diagnostics.DeclParityChecks.pas), DRagLint.Diagnostics.DeclParityChecks.TParityRun.StoreVirtOf (DRagLint.Diagnostics.DeclParityChecks.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetVirtualMethodsIncludingAncestors(const AClassName: string; AFileId: Int64): TArray<string>;
    /// <summary>v15: all helpers (record/class) whose target type name matches
    /// ATargetName (whole-DB), compared case-insensitively as Delphi compares
    /// names (`class helper for TMemINIFile` targets TMemIniFile). Empty when
    /// no helper targets that type.
    /// NAME-ONLY match: two unrelated same-named types in different units
    /// (e.g. two distinct `TColor` enums) are indistinguishable to this call
    /// -- prefer FindHelpersOfTypeSymbol when the candidate's own symbol id
    /// is known, to avoid cross-linking unrelated same-named types.</summary>
    /// <param name="ATargetName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;THelperEdge&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoHelpersOf (DRagLint.CLI.OtherVerbs.pas), DRagLint.Diagnostics.FlowChecks.RecordHelperMethod (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Index.CallResolver.ProjectHelperHides (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.ActiveTypeHelper (DRagLint.Index.CallResolver.pas), DRagLint.Index.CallResolver.TCallResolver.NamedHelperEdges (DRagLint.Index.CallResolver.pas) (+6 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindHelpersOfType(const ATargetName: string): TArray<THelperEdge>;
    /// <summary>Task 9b (FP fix): all helpers (record/class) whose edge
    /// resolved its target to the EXACT symbol ATargetSymbolId (identity
    /// match via type_helpers.target_symbol_id, not the target's bare name).
    /// Only edges with a RESOLVED target_symbol_id can match -- an edge whose
    /// target never resolved at index time (heritage name didn't uniquely
    /// resolve in scope) is excluded, since it cannot be proven to target
    /// ATargetSymbolId rather than some other same-named type. Use this
    /// instead of FindHelpersOfType(name) whenever the candidate type's own
    /// symbol id is known and false cross-links between same-named types in
    /// different units must be avoided (enum-helper-separate-units lint rule,
    /// enum-helper generator's existing-helper guard).</summary>
    /// <param name="ATargetSymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;THelperEdge&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.HelperEdgesOf (DRagLint.Index.CallResolver.pas), DRagLint.Lint.ProjectRules.CollectEnumHelperSeparateUnits (DRagLint.Lint.ProjectRules.pas), DRagLint.Refactor.EnumHelper.TEnumHelperRefactoring.Resolve (DRagLint.Refactor.EnumHelper.pas), DRagLint.Refactor.Unwith.TAnalyzer.BuildClosure.AddHelpers (DRagLint.Refactor.Unwith.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindHelpersOfTypeSymbol(ATargetSymbolId: Int64): TArray<THelperEdge>;
    /// <summary>Member names of every type helper DECLARED IN the given unit --
    /// the methods and properties a `.ToUpper` / `.Contains` call site names
    /// without naming anything else from that unit.</summary>
    /// <param name="AUnitSymbolId">Symbol id of the unit (kind = skUnit).</param>
    /// <returns>Bare member names, lowercased, deduplicated. Empty when the
    /// unit declares no helper.</returns>
    /// <remarks>
    /// Exists for unused-unit-in-uses, whose export surface is
    /// otherwise the unit's interface-section children BY NAME. That is right
    /// for ordinary types -- a method name is not addressable without its
    /// receiver's type, and folding members in would keep any unit alive that
    /// happened to export a symbol named `Add`. A HELPER member is the exception
    /// and the reason for this method: it is invoked by bare name on a receiver
    /// of the extended type, so `TPath.GetFileName(X).ToUpper` is a genuine use
    /// of System.SysUtils while naming nothing from it. Measured on
    /// library-Win64: 236 helper rows, System.SysUtils alone carrying 20 helpers
    /// and 484 members.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.UsesReconcile.TUsesUnitIndex.ExportNames (DRagLint.Convert.UsesReconcile.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ExportNamesFor.CollectFrom (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.UsesCertainty.TUsesCertainty.ClassifyMovable (DRagLint.Lint.UsesCertainty.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindHelperMemberNamesInUnit(AUnitSymbolId: Int64): TArray<string>;
    /// <param name="ATag"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryFind (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindByDocTag(const ATag: string): TArray<TSymbol>                           ;
    /// <param name="AKind"><!-- drag-lint:auto type -->const string</param>
    /// <param name="APublicOnly"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryFind (DRagLint.CLI.QueryVerbs.pas), DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc (DRagLint.Lint.DocRules.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Query.DocCoverage.DocSurface (DRagLint.Query.DocCoverage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindUndocumented(const AKind: string; APublicOnly: Boolean): TArray<TSymbol>;

    /// <summary>Every symbol of kind AKind, capped at ALimit rows.</summary>
    /// <param name="AKind">Symbol kind to match exactly (e.g. 'property',
    /// 'field', 'method'). Must not be '': an unbounded scan of a 1.5M-symbol
    /// library index is not a query anyone wants by accident.</param>
    /// <param name="APublicOnly">True to exclude private and protected members,
    /// using the same modifiers test as <see cref="FindUndocumented"/>.</param>
    /// <param name="ALimit">Maximum rows. Values below 1 answer nothing.</param>
    /// <returns>The matching symbols, unordered beyond the store's own row
    /// order.</returns>
    /// <remarks>
    /// Backs `query find --decl-contains`, which re-reads each
    /// candidate's declaring line -- so the cap is a real cost control, not
    /// politeness: the caller does file I/O per row. Deliberately NOT a
    /// substring or fuzzy match; the kind is exact, and an unknown kind
    /// answers empty rather than everything.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ImplicitStamp (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.Load (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.QueryVerbs.QueryFindByDecl (DRagLint.CLI.QueryVerbs.pas), DRagLint.Lint.AncestorNotInProject.CollectAncestorNotInProject (DRagLint.Lint.AncestorNotInProject.pas) (+19 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByKind(const AKind: string; APublicOnly: Boolean;
      ALimit: Integer): TArray<TSymbol>;
    /// <param name="ASubstring"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryFind (DRagLint.CLI.QueryVerbs.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindByDocContains(const ASubstring: string): TArray<TSymbol>                ;
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DeleteFileDocs(AFileId: Int64);

    // v0.18: bench-context. v(ADP3 T3d, register D4): "documented" here means
    // "has a symbol_docs row", the exact complement of FindUndocumented -- NOT
    // the old "has a non-null summary", which silently excluded a comment made
    // only of <remarks>/<param>/<returns>/<example>/<seealso>/<since> and left
    // it reported by NEITHER missing-doc nor doc-drift.
    /// <summary><!-- drag-lint:auto sum -->v0.18: bench-context. v(ADP3 T3d, register
    /// D4): "documented" here means "has a symbol_docs row", the exact complement of
    /// FindUndocumented -- NOT the old "has a non-null summary", which silently excluded
    /// a comment made only of
    /// &lt;remarks&gt;/&lt;param&gt;/&lt;returns&gt;/&lt;example&gt;/&lt;seealso&gt;/&lt;since&gt;
    /// and left it reported by NEITHER missing-doc nor doc-drift.</summary>
    /// <param name="ALimit"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoBenchContext (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.DocRules.DocumentedPublicDecls (DRagLint.Lint.DocRules.pas), DRagLint.Query.DocCoverage.DocSurface (DRagLint.Query.DocCoverage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ListDocumentedSymbols(ALimit: Integer): TArray<TSymbol>;

    // v0.19: type-at-position helpers
    /// <summary><!-- drag-lint:auto sum -->v0.19: type-at-position helpers</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreLiterals (DRagLint.Core.Indexer.pas), DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas), DRagLint.Query.CallView.AroundSubject (DRagLint.Query.CallView.pas), DRagLint.Resolver.TypeAt.TTypeAtResolver.Resolve/4 (DRagLint.Resolver.TypeAt.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindContainingSymbol(AFileId: Int64; ALine: Integer): TSymbol        ;
    /// <param name="AId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.SymbolById (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.CallGraph.BuildCallGraphJson (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.CalleeSteps (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoCallPath (DRagLint.CLI.CallGraph.pas) (+286 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolById(AId: Int64): TSymbol                                   ;
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.BuildIndexSide (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas), DRagLint.Analysis.SurfaceAdapters.TryFingerprintOfIndex (DRagLint.Analysis.SurfaceAdapters.pas), DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas) (+103 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindFileIdByPath             (const APath: string): Int64;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ClosureClassIds (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas), DRagLint.Doc.Facts.ForeignReceiverType (DRagLint.Doc.Facts.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolByExactNameAnywhere(const AName: string): TSymbol;
    /// <summary>The child of <paramref name="AParentId"/> named
    /// <paramref name="AName"/>, compared Delphi-case-INSENSITIVELY: a child
    /// spelled exactly like AName wins, then one spelled in any other case
    /// (1.67 STORE-CASE). Default(TSymbol) (Id = 0) when the parent has no such
    /// child.</summary>
    /// <param name="AParentId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.AccessorOf (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.AddInheritedUse (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.DeclaringAncestorOfField (DRagLint.Analysis.PurityStage.pas), DRagLint.Charts.Q.WhoCalls.DropRefsThatCannotBeCallers (DRagLint.Charts.Q.WhoCalls.pas), DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas) (+79 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindChildSymbolByName(AParentId: Int64; const AName: string): TSymbol;
    /// <summary>Resolve a type NAME to its defining class/interface/record symbol
    /// AS SEEN FROM AScopeFileId, FOLLOWING type-alias chains (type X = Y) to the
    /// underlying declared type. Mirrors ResolveAncestry's resolution policy -- a
    /// unique in-scope candidate wins, else a single global definition -- but adds
    /// two things ResolveAncestry cannot: (a) it accepts a type-alias candidate and
    /// chases it to the real class (ResolveAncestry's candidate set is
    /// class/interface only, so an alias ancestor such as
    /// 'cxButtons.TcxBaseButton = Vcl.StdCtrls.TCustomButton' is left unresolved),
    /// and (b) scope is matched by the reference file's uses-clause UNIT NAMES
    /// (textual, resolved or not) against each candidate's unit-qualified prefix, so
    /// two same-named types in different frameworks (e.g. Vcl.StdCtrls.TCustomButton
    /// vs FMX.StdCtrls.TCustomButton) are disambiguated even when the uses target
    /// file never resolved. Forward-declaration stubs are dropped when a real body
    /// exists. Returns a class/interface/record symbol (Id&gt;0) or Default (Id=0)
    /// when it cannot be resolved unambiguously (no worse than an unresolved edge).
    /// Cross-unit safe; the alias chain is cycle-guarded and hop-capped.
    /// v23: when <paramref name="AArity"/> &gt;= 0 the candidate set is FILTERED to
    /// symbols declaring exactly that many generic parameters BEFORE any scope
    /// rule (including the lone-candidate short-circuit) runs; a filter that
    /// empties the set is a DECLINE (Id=0), never a fall-through to the
    /// unfiltered set, so 'TList&lt;T&gt;' cannot bind to an arity-0 TList.</summary>
    /// <param name="ATypeName">Bare type name to resolve (e.g. 'TCustomButton').</param>
    /// <param name="AScopeFileId">File whose uses-clause disambiguates same-named
    /// candidates; 0 disables scope preference (single-global fallback only).</param>
    /// <param name="AArity">Number of type arguments the reference was written
    /// with ('TObjectList&lt;TFoo&gt;' = 1), or -1 (the default) when the reference
    /// carried none -- then no arity filter runs and every pre-v23 outcome on an
    /// argument-less reference is preserved.</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.TPropMemberResolver.ResolveTypeInScope (DRagLint.Convert.PropTree.pas), DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor.AddFromStore (DRagLint.Diagnostics.AstChecks.pas), DRagLint.Doc.Facts.ForeignReceiverType (DRagLint.Doc.Facts.pas), DRagLint.Doc.Facts.OwnerNamesAncestor (DRagLint.Doc.Facts.pas), DRagLint.Lint.InReach.ClassInReach (DRagLint.Lint.InReach.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolveTypeNameToClass(const ATypeName: string; AScopeFileId: Int64; AArity: Integer = -1): TSymbol;
    /// <summary>Memoize a resolved property type by writing ': '+ATypeName as the
    /// signature of property symbol ASymbolId (which previously carried an
    /// empty/typeless signature -- a bare inherited redeclaration such as
    /// 'property Align;'). Called while the index is made (2.16: no report writes).
    /// A later proptree/type query reads the type as a plain hit instead of
    /// re-walking (and re-bridging) the ancestry every time.
    /// No-op returning False on a read-only (query_only) handle, when ASymbolId&lt;=0,
    /// when ATypeName is blank, or when the row is not a property. Idempotent: once
    /// written, ParseTypeToken(signature) yields a type so the resolver never
    /// recomputes it. Best-effort: a write failure is swallowed (returns False) so a
    /// query never fails merely because the index could not be updated.</summary>
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
    /// <returns>True when exactly one property row was updated; False otherwise.</returns>
    /// <remarks>
    /// Not thread-safe; call from the owning thread on a writable store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.MemoizeChainBetween (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.ResolvePropertyDeclaredType (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.PropagateBareType (DRagLint.Convert.PropTree.pas), DRagLint.Convert.PropTree.TPropMemberResolver.ResolveMembers (DRagLint.Convert.PropTree.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemoizePropertyType(ASymbolId: Int64; const ATypeName: string): Boolean;
    /// <summary>2.10 R1: takes back what MemoizePropertyType wrote, for a property whose ancestors no longer give it a type.</summary>
    /// <param name="ASymbolId">The property; a signature that is not such a stored type is kept.</param>
    /// <returns>True when a stored type was removed.</returns>
    /// <remarks>Not thread-safe; call from the owning thread on a writable store.</remarks>
    function ForgetPropertyType(ASymbolId: Int64): Boolean;
    /// <summary>The bare re-published property rows the index-time type fill
    /// (DRagLint.Convert.PropTree.FillBarePropertyTypes) must (re)check: no
    /// accessor, and a signature that is empty or a ': T' memo.</summary>
    /// <param name="ASinceUnix">0 = every such row. Otherwise only rows a
    /// change since that time can affect: rows of files parsed at or after it,
    /// plus rows whose name matches a property DECLARED (typed, not a memo) in
    /// such a file.</param>
    /// <returns>The rows, in id order.</returns>
    /// <remarks>
    /// Read-only. A rename/removal of the declaring property or a
    /// re-parented class is not seen by the name filter; a --rebuild (or a
    /// fill-format bump) re-checks everything.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.PropTree.FillBarePropertyTypes (DRagLint.Convert.PropTree.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindPropertyFillCandidates(ASinceUnix: Int64): TArray<TSymbol>;
    /// <summary>The innermost routine (procedure/function/method/constructor/
    /// destructor) whose IMPLEMENTATION BODY span (impl_start_line..impl_end_line)
    /// contains ALine in AFileId. Empty (Id=0) when the line is in no routine body.
    /// Unlike FindContainingSymbol (which matches the DECLARATION span), this finds
    /// the routine you are standing INSIDE -- needed to scope a bare identifier to
    /// that routine's params/locals.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TSymbol</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.LSP.Completion.EnclosingTypeDescendsFrom (DRagLint.LSP.Completion.pas), DRagLint.Query.CallView.AroundSubject (DRagLint.Query.CallView.pas), DRagLint.Report.CycleEdge.CallRefusal (DRagLint.Report.CycleEdge.pas), DRagLint.Report.CycleEdge.TMemberPlan.AsHelperAnchor (DRagLint.Report.CycleEdge.pas), DRagLint.Resolver.TypeAt.RoutineScopeChain (DRagLint.Resolver.TypeAt.pas) (+5 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindEnclosingRoutineByImpl(AFileId: Int64; ALine: Integer): TSymbol;

    // v0.20: completion helpers
    /// <summary>Symbols whose name starts with APrefix (LIKE scan, at most ALimit
    /// rows read). C2.5, completion path: a forward stub and its real declaration
    /// are folded into the real row (ForwardLine = the stub's line), the same
    /// rule FindSymbolsByExactName / FindSymbolsByQualifiedName apply, so the
    /// bare-identifier completion never offers a type twice.</summary>
    /// <param name="APrefix"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALimit"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.NameIsAmbiguous (DRagLint.Analysis.LintTree.pas), DRagLint.CLI.QueryVerbs.QueryFindByDecl (DRagLint.CLI.QueryVerbs.pas), DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsByPrefix(const APrefix: string; ALimit: Integer): TArray<TSymbol>;
    /// <param name="AParentId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ClassMemberNames (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.CollectContextSymbols (DRagLint.Analysis.PurityStage.pas), DRagLint.Analysis.PurityStage.TPurityRun.DefaultPropOf (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.QueryVerbs.ResolveUnitExportSurface (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.UsesVerbs.DoUsesFix.ForcedInitKnown (DRagLint.CLI.UsesVerbs.pas) (+85 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindAllChildSymbols(AParentId: Int64): TArray<TSymbol>                      ;

    // v0.25: dead-code finder
    /// <summary><!-- drag-lint:auto sum -->v0.25: dead-code finder</summary>
    /// <param name="AKind"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIncludePrivate"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Refactor.DeadCode.TDeadCodeFinder.Find (DRagLint.Refactor.DeadCode.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsWithNoCallers(const AKind: string; AIncludePrivate: Boolean): TArray<TSymbol>;

    // v0.26: compiler diagnostics
    /// <summary><!-- drag-lint:auto sum -->v0.26: compiler diagnostics</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TCompilerFinding&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), DRagLint.V156.OOA1.Support.TNarrowScan.Run (DRagLint.V156.OOA1.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindCompilerFindingsForFile(AFileId: Int64): TArray<TCompilerFinding>;
    procedure ClearCompilerFindings;
    /// <summary>Stores one compiler finding. Idempotent (1.70): a row with the same raw path, code, line, column
    /// and message is already that finding and is not stored twice.</summary>
    /// <param name="AFinding"><!-- drag-lint:auto type -->const TCompilerFinding</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas), DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings (DRagLint.Diagnostics.CompileCheck.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure InsertCompilerFinding(const AFinding: TCompilerFinding);
    /// <summary>Deletes only the compiler_findings rows for one file, so a
    /// single-unit recompile can replace that file's findings without touching
    /// others. (Whole-DB ClearCompilerFindings is unchanged.)</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas), DRagLint.Diagnostics.CompileCheck.TCompileChecker.InsertFindings (DRagLint.Diagnostics.CompileCheck.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClearCompilerFindingsForFile(AFileId: Int64);
    /// <summary>Puts the findings of a finished compile in the place of the old ones, all or nothing.</summary>
    /// <param name="AFileIds">The files whose old findings go.</param>
    /// <param name="AFindings">The new findings; also of other files and with FileId -1 (a path that is not indexed).</param>
    /// <param name="ACompiledAt">The moment of the compile (Unix seconds), stored with each of AFileIds; 0 = not stored, the files stay stale.</param>
    /// <exception cref="Exception">Of the database; the old findings are then all still there.</exception>
    /// <remarks>One transaction (2.20): a run that is stopped or crashes in the middle leaves the old findings, and a reader never sees a part.</remarks>
    procedure ReplaceCompilerFindings(const AFileIds: TArray<Int64>; const AFindings: TArray<TCompilerFinding>; ACompiledAt: Int64);
    /// <summary>Gives the compiler findings that lost their file the file of the same path again.</summary>
    /// <returns>How many paths were found.</returns>
    /// <remarks>2.20: index --rebuild clears the files table, which takes file_id from every finding; without a file nobody
    /// shows the finding, and its row kept the same new finding out.</remarks>
    function RelinkCompilerFindings: Integer;
    /// <summary>The indexed files that hold at least one stored Error or Fatal compiler finding (1.70 lane HINTS).
    /// A unit with an error has no up-to-date DCU, so the next successful compile of its project recompiled it:
    /// compile-check uses this list to clear such rows once the error is fixed.</summary>
    /// <returns>Distinct files.id values; rows with a NULL file_id (unindexed paths) are not listed.</returns>
    function FileIdsWithCompilerErrors: TArray<Int64>;
    /// <summary>Stamps files.last_compiled_unix for one file (Unix seconds).</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AUnix"><!-- drag-lint:auto type -->Int64</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RefreshProjectFindingsCore (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetFileCompiledAt(AFileId: Int64; AUnix: Int64);
    /// <summary>Returns files.last_compiled_unix for one file, or 0 when NULL.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.ProjectRules.CollectDependentProjectNotRecompiled (DRagLint.Lint.ProjectRules.pas), DRagLint.Project.Coherence.ComputeCoherence (DRagLint.Project.Coherence.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFileCompiledAt(AFileId: Int64): Int64;
    /// <summary>Returns files.mtime_unix for one file, or 0 when NULL/absent.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.CollectUnchecked (DRagLint.Analysis.LintTree.pas), DRagLint.Lint.UsesAudit.TUsesAuditor.EditedSinceIndexed (DRagLint.Lint.UsesAudit.pas), DRagLint.Project.Coherence.ComputeCoherence (DRagLint.Project.Coherence.pas), DRagLint.Query.CallView.CallViewFileChanged (DRagLint.Query.CallView.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFileMTime(AFileId: Int64): Int64;
    /// <summary>Returns file_ids whose findings are STALE: last_compiled_unix is
    /// NULL or older than mtime_unix. Pascal source files only.</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;Int64&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRefreshFindings (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.DoTestStoreFreshness (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetStaleFileIds: TArray<Int64>;

    // v8: Spring4D DI edges.
    /// <summary><!-- drag-lint:auto sum -->v8: Spring4D DI edges.</summary>
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="ABinding"><!-- drag-lint:auto type -->const TDiBindingRow</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpsertDiBinding(const AToken: TFileTxToken; const ABinding: TDiBindingRow);
    procedure DeleteDiBindingsForFile(AFileId: Int64);
    /// <param name="AInterfaceName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TDiBindingRow&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Wiring.Emit (DRagLint.Charts.Q.Wiring.pas), DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas), DRagLint.Wiring.BuildWiringJson (DRagLint.Wiring.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindImplementationsOf( const AInterfaceName: string): TArray<TDiBindingRow>;
    /// <summary>v(ADP3 T14): the DI registrations whose IMPL type is AImplName,
    /// i.e. the reverse of FindImplementationsOf. Answers "what is this class
    /// registered as, and with what lifetime" for the doc/hover
    /// 'Registered as:' line. Empty when the class is not registered.</summary>
    /// <param name="AImplName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TDiBindingRow&gt;</returns>
    /// <remarks>
    /// Matched case-insensitively on impl_name, which idx_di_impl
    /// already indexes. Ordered by file_id then start_line so a class
    /// registered more than once renders in a stable order.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.SymbolFacts.ComputeWiring (DRagLint.Doc.SymbolFacts.pas), DRagLint.V152.PROJ2.Support.RegistersInContainer (DRagLint.V152.PROJ2.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDiBindingsForImpl(const AImplName: string): TArray<TDiBindingRow>;
    /// <summary>v(ADP3 T14): the Firebird relations the orm-link pass tied to
    /// ASymbolId, each with up to AMaxColumns leading columns in declaration
    /// order. Empty when the symbol has no orm_links row, which is the normal
    /// case for any index the orm-link pass has not been run against.</summary>
    /// <param name="ASymbolId">The Delphi symbol (orm_links.delphi_symbol_id).</param>
    /// <param name="AMaxColumns">Column cap per relation; the row is
    /// display-ready, so the cap lives here rather than in the renderer.</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TOrmDatasetLink&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.SymbolFacts.ComputeWiring.AddDatasetLinks (DRagLint.Doc.SymbolFacts.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindOrmDatasetLinks(ASymbolId: Int64; AMaxColumns: Integer = 4): TArray<TOrmDatasetLink>;
    /// <param name="AInterfaceName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference &gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Wiring.Emit (DRagLint.Charts.Q.Wiring.pas), DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas), DRagLint.Wiring.BuildWiringJson (DRagLint.Wiring.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDiResolveSites   ( const AInterfaceName: string): TArray<TReference   >;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Wiring.DoWiring (DRagLint.CLI.Wiring.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDiUnresolved: TArray<TReference>                                       ;
    /// <summary>DFM event handlers of a form/class: its child methods bound to a
    /// component event (kind='event-binding'). NameText is the handler method;
    /// FileId/StartLine point at the .dfm OnXxx line.</summary>
    /// <param name="AFormName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TReference&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Wiring.Emit (DRagLint.Charts.Q.Wiring.pas), DRagLint.Wiring.FormEventHandlers (DRagLint.Wiring.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindEventHandlersForForm( const AFormName: string): TArray<TReference>;

    // v10: string-content (text) index.
    /// <summary>Insert one string-literal occurrence into the text index for
    /// the file identified by AToken. AToken.FileId must already exist.</summary>
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="ALit"><!-- drag-lint:auto type -->const TStringLiteral</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreLiterals (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpsertStringLiteral(const AToken: TFileTxToken; const ALit: TStringLiteral);
    /// <summary>Remove all string-literal rows (and their FTS entries) for the
    /// given file. Call before re-indexing a file to avoid duplicates.</summary>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreLiterals (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DeleteStringLiteralsForFile(AFileId: Int64);
    /// <summary>Full-text search over indexed string literals. AMode selects the
    /// FTS strategy: 'phrase' (default, exact order), 'anyorder' (all words any
    /// order), 'substring' (trigram-based). ASource filters by source language
    /// ('pas'|'dfm'|'sql'); '' = all. Returns up to ALimit hits, ranked: a row
    /// whose whole text equals the query first, then string kinds before
    /// 'comment'/'doc' prose, then by path and line (B-27). A query wrapped in
    /// Pascal quotes ('x') is unquoted first, since stored text has no quotes.
    /// 2.13: a query that is a number also returns the numbers written as an argument of a call,
    /// source and kind 'number', compared as written; ASource 'number' or AKind 'number' = those alone.</summary>
    /// <param name="AQuery"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMode"><!-- drag-lint:auto type -->string</param>
    /// <param name="ASource"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALimit"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AKind"><!-- drag-lint:auto type -->const string = ''</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TStringLitMatch&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryText (DRagLint.CLI.QueryVerbs.pas), DRagLint.CLI.RepoFib.SearchFibHits (DRagLint.CLI.RepoFib.pas), DRagLint.V152.PROJ2.Support.ClassNamedElsewhere (DRagLint.V152.PROJ2.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SearchText(const AQuery: string; AMode: string; const ASource: string; ALimit: Integer;
      const AKind: string = ''): TArray<TStringLitMatch>;
    /// <summary>The call-graph neighbourhood of one symbol, for
    /// `query --text --near`: every symbol reachable from the seed within
    /// AHops hops, CALLERS and CALLEES alike (one hop = one resolved call
    /// edge), each with the fewest hops that reach it.</summary>
    /// <param name="ASeedId">symbols.id of the seed; it comes back at hop 0.</param>
    /// <param name="AHops">Maximum hop count; callers pass 1..3.</param>
    /// <param name="AUsesEdges">True also adds unit-uses edges: every routine
    /// (a symbol with an implementation body) of a unit that uses, or is used
    /// by, a unit within AHops uses-hops of the seed's unit, at that hop.</param>
    /// <returns>One row per distinct qualified name (overloads collapse to the
    /// smallest hop); the seed alone when it has no edges.</returns>
    /// <remarks>
    /// Read-only; one recursive CTE over call_edges and refs. Names,
    /// not ids, are returned because a text hit carries its routine's qualified
    /// name, not its id.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.CollectNearHops (DRagLint.CLI.QueryVerbs.pas), DRagLint.MCP.Server.NeighborsText (DRagLint.MCP.Server.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsWithinHops(ASeedId: Int64; AHops: Integer;
      AUsesEdges: Boolean): TArray<TSymbolHop>;

    // v14 (D5): resolved call-target edges (call_edges table).
    /// <summary>Insert or replace the resolved call edge for one ref (ref_id is
    /// the natural key -- a ref resolves to at most one target). NULLs
    /// ReceiverTypeSymbolId when it is &lt;= 0 (unknown receiver type).</summary>
    /// <param name="AToken"><!-- drag-lint:auto type -->const TFileTxToken</param>
    /// <param name="AEdge"><!-- drag-lint:auto type -->const TCallEdge</param>
    procedure UpsertCallEdge(const AToken: TFileTxToken; const AEdge: TCallEdge);
    /// <summary>Wipes the entire call_edges table. Called once at the start of
    /// the whole-DB ResolveCallTargets pass, which then rebuilds every edge.</summary>
    procedure ClearCallEdges;
    /// <summary>The Called-from query: every resolved caller of ATargetSymbolId,
    /// most-confident first. Backs the AutoDocument Called-from facts block.</summary>
    /// <param name="ATargetSymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TResolvedCaller&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.CallerSteps (DRagLint.CLI.CallGraph.pas), DRagLint.Doc.CoveredBy.MemoResolvedCallers (DRagLint.Doc.CoveredBy.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Lint.EffectRules.CollectEffectFreeInLoopInvariant (DRagLint.Lint.EffectRules.pas), DRagLint.LSP.Feature.CallHierarchy.Incoming (DRagLint.LSP.Feature.CallHierarchy.pas) (+17 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindResolvedCallers(ATargetSymbolId: Int64): TArray<TResolvedCaller>;
    /// <summary>The property accesses that ran the METHOD accessor
    /// AAccessorSymbolId: every member_accesses row whose accessor_symbol_id is
    /// it and whose accessor_kind is 'method', ordered by property name then
    /// enclosing routine. Backs the 'Used in (via property X):' doc/hover line
    /// of a getter or setter (wave 148 UP, spec 2026-09-14 sec 8.1).</summary>
    /// <param name="AAccessorSymbolId">The getter/setter routine's symbols.id in
    /// THIS store.</param>
    /// <returns>One row per access site; empty when nothing reaches the routine
    /// through a property, or on a DB without member_accesses.</returns>
    /// <remarks>
    /// Read-only display reader; nothing in the resolve pass calls it.
    /// A FIELD accessor is not an echo (FindResolvedCallers already lists those
    /// accesses on the field itself).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindAccessorEchoUses(AAccessorSymbolId: Int64): TArray<TAccessorEchoUse>;
    /// <summary>v14 (D5): the AutoDocument '?' bucket -- every CALL-SITE ref
    /// (kind = REF_KIND_CALL) whose name_text = AName AND that has NO call_edges
    /// row (its receiver could not be typed, so the resolver emitted no edge).
    /// Each returned TResolvedCaller carries Confidence = 'unverified' so the
    /// renderer marks it ' ?' (honest: might or might not be the documented
    /// symbol). Ordered by file path then start line to mirror
    /// FindCallersByName's first-seen ordering. Location is file-name-only
    /// (idempotency: no volatile ':line'); EnclosingQName is '' when the ref has
    /// no enclosing routine.</summary>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ACallSitesOnly">True (the default, and what every
    /// call-graph consumer wants) restricts the scan to CALL-SITE refs. False
    /// restores the historic kind-blind scan -- see the remarks.</param>
    /// <param name="AReachableToFileId">USES-SCOPE FILTER (INBOX-datacopy
    /// 2026-08-06 section 7). Pass the file id of the file DECLARING the symbol
    /// being asked about and only refs made from a file that can reach it
    /// through the uses graph -- itself, a direct user, or a transitive one --
    /// are returned. 0 (the default) disables the filter and restores the
    /// historic whole-DB scan. The rule it encodes is a Delphi language rule,
    /// not a heuristic: a call from unit U to a symbol declared in unit T
    /// requires T in U's uses, directly or (for an inherited member) through
    /// the unit that does. Without it a bare-name bucket attributes every
    /// unresolved <c>Create</c> in the index to every constructor in it, which
    /// is what section 7 measured -- 28 unresolved 'Create' call refs, 0
    /// call_edges rows, one Called-from list naming five routines in units that
    /// CANNOT use the target (uZeissRoutines' implementation uses uFileUtils, so
    /// uFileUtils cannot use uZeissRoutines). Only the '?' bucket is affected;
    /// resolved call_edges callers never pass through here. PASS 0 FOR AN EXTRA
    /// (cross-DB) STORE: file ids are per-DB keys, so a primary-store id names a
    /// different file -- usually none -- in another store's files table, and the
    /// reachable set would collapse to empty. See the extra-store loop in
    /// DRagLint.Doc.Facts.</param>
    /// <param name="AOwnerTypeName">v20: the LEAF NAME of the type that owns the
    /// target ('TOnlyOnce' for TOnlyOnce.Create), or '' for a free routine and
    /// for any caller that cannot supply it. Non-empty enables the RECEIVER
    /// filter: a ref is kept only when its call site was written against this
    /// type, was unqualified, or was `Self`.
    /// 
    /// '' preserves the pre-v20 behaviour exactly, so an existing caller is not
    /// silently changed by adding the parameter. Rows whose receiver_text is
    /// NULL are ALWAYS kept: NULL means the DB has never been resolved by a v20
    /// engine, and treating "not recorded" as "no receiver" would drop every
    /// genuine caller on a stale index. Reindex to make the filter effective --
    /// do not loosen the predicate, the same rule the uses-scope filter carries
    /// a few lines below.</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TResolvedCaller&gt;</returns>
    /// <remarks>
    /// v(ADP3 T3i review round 4): THIS DECLARATION IS THE SINGLE
    /// SOURCE for what ACallSitesOnly means and for who may pass it. The
    /// implementation's own header and block comment in
    /// DRagLint.Storage.SQLite, and the two call sites in DRagLint.Doc.Facts,
    /// POINT HERE and state no version of the contract themselves -- because
    /// three consecutive T3i review rounds each corrected one copy of this text
    /// and left another asserting the retired wording. A comment that defers to
    /// another comment while also paraphrasing it is worse than either being
    /// stale alone. If the contract changes it changes HERE, and the pointers
    /// stay pointers.
    /// <para>v(ADP3 T3i, register E1): with ACallSitesOnly the kind
    /// restriction is part of the CONTRACT, not an optimisation -- this bucket
    /// is the complement of FindResolvedCallers within the universe
    /// ResolveCallTargets walks, and that universe is call-site refs alone. A
    /// usage ref (read/write/type_use/member-access) can never own a call_edges
    /// row, so counting one here would report it as an unresolved call forever.
    /// Consequently a paren-less dotted invocation in EXPRESSION position,
    /// which today emits no call ref at all, is not reached; see the block
    /// comment above REF_KIND_CALL in DRagLint.Core.Model. Name-based discovery
    /// (FindCallersByName) is kind-blind and still finds it.</para>
    /// <para>ACallSitesOnly=False is NOT a general escape hatch. The parameter
    /// is passed EXPLICITLY at exactly TWO call sites, both in
    /// DRagLint.Doc.Facts' CalledFrom gather -- the primary store and the
    /// extra-store fan-out -- and both pass the SAME expression,
    /// <c>CanBeCallTarget(ASym.Kind)</c>, so False is reached exactly when the
    /// documented symbol is of a NON-ROUTINE kind. Every OTHER caller takes the
    /// default, including DRagLint.Doc.SymbolFacts' ComputeCoveredBy, which
    /// records that it does so deliberately. The two explicit sites must stay in
    /// step, or a symbol's fact would depend on which DB a reference happened to
    /// live in. Do not add callers.</para>
    /// <para>No kind list appears here ON PURPOSE. "Which kinds are exempt, and
    /// why" is owned by CanBeCallTarget's own header in DRagLint.Doc.Facts;
    /// every enumeration of that set written anywhere else has so far been
    /// wrong -- as a code literal in T3i review round 1, and as a five-kind
    /// paraphrase in this very block until round 4, which was narrower than the
    /// predicate because hover resolves properties, fields, locals and SQL
    /// symbols into the same branch.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Doc.CoveredBy.UnresolvedCallers (DRagLint.Doc.CoveredBy.pas), DRagLint.Doc.Facts.TDocFactsBuilder.Build (DRagLint.Doc.Facts.pas), DRagLint.Query.CallView.CallersJson (DRagLint.Query.CallView.pas), DRagLint.Query.GroupCallers.TGroupAsker.AskProject (DRagLint.Query.GroupCallers.pas), DRagLint.V200.RuleSec2.TSec2RoleCheck.OpenPath (DRagLint.V200.RuleSec2.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindUnresolvedNameCallers(const AName: string;
      ACallSitesOnly: Boolean = True;
      AReachableToFileId: Int64 = 0;
      const AOwnerTypeName: string = ''): TArray<TResolvedCaller>;
    /// <summary>Find-callees: every call edge whose ref is enclosed by
    /// AEnclosingSymbolId (i.e. every resolved call made from inside that
    /// routine's body).</summary>
    /// <param name="AEnclosingSymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TCallEdge&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Path.EnginePath (DRagLint.Charts.Q.Path.pas), DRagLint.CLI.CallGraph.CalleeSteps (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.PathConditions.ConditionsOnPath (DRagLint.CLI.PathConditions.pas), DRagLint.Doc.Drift.CallEdgesOf (DRagLint.Doc.Drift.pas) (+24 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetCallEdgesFromSymbol(AEnclosingSymbolId: Int64): TArray<TCallEdge>;
    /// <summary>The dispatch_edges rows touching ASymbolId (RB-5 P1).</summary>
    /// <param name="ASymbolId">An implementing/overriding method (AToBases) or
    /// a base interface/virtual method (not AToBases).</param>
    /// <param name="AToBases">True: rows where ASymbolId is the impl, returning
    /// the BASES. False: rows where it is the base, returning the IMPLEMENTORS.</param>
    /// <returns>The far-end symbols with edge kind and confidence; empty on a
    /// database without dispatch_edges.</returns>
    /// <remarks>
    /// Read-only. The callers of a returned base are
    /// FindResolvedCallers(OtherId); this method never walks them itself.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Wiring.DoImpact (DRagLint.CLI.Wiring.pas), DRagLint.Doc.FromBase.BasesOf (DRagLint.Doc.FromBase.pas), DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.BodyTells (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ProjectRules.CollectDiscardedEffectFreeResult.OverrideMayAct (DRagLint.Lint.ProjectRules.pas), DRagLint.Query.CallPath.FindShortestCallPath (DRagLint.Query.CallPath.pas) (+8 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDispatchLinks(ASymbolId: Int64; AToBases: Boolean): TArray<TDispatchLink>;
    /// <summary>The complement of GetCallEdgesFromSymbol: every call-site ref
    /// enclosed by AEnclosingSymbolId that has NO call_edges row, i.e. the
    /// calls this index could not resolve (RTL, cross-DB, unknown).</summary>
    /// <param name="AEnclosingSymbolId">The calling routine's symbol id.</param>
    /// <returns>One TReference per unresolved call site, in source order, with
    /// Kind, NameText, ReceiverText, line/column and EnclosingSymbolId filled;
    /// empty when every call resolved or the routine calls nothing.</returns>
    /// <remarks>
    /// Read-only, query-time. Added for the doc-facts known-raiser
    /// table (TDocFactsBuilder.MineCalleeRaises, owner ruling D2 2026-10-25):
    /// an unresolved call carries only its name text, and that text is the
    /// only evidence a `RaiseLastOSError` call leaves in a project DB.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: [drag-lint]DRagLint.Analysis.PurityStage.TPurityRun.LibTargetOf (DRagLint.Analysis.PurityStage.pas), [drag-lint]DRagLint.CLI.CallGraph.EmitExternalCallees (DRagLint.CLI.CallGraph.pas), [drag-lint]DRagLint.Context.Bundler.CollectLibraryCalls (DRagLint.Context.Bundler.pas), [drag-lint]DRagLint.Doc.Drift.UnresolvedCallsOf (DRagLint.Doc.Drift.pas), [drag-lint]DRagLint.Doc.Facts.TDocFactsBuilder.MineCalleeRaises (DRagLint.Doc.Facts.pas), [drag-lint]DRagLint.Lint.EffectRules.CallsUnprovenLibraryRoutine (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.CallsAreMemo (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.TMemoChainJudge.StateCallsAreFills (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.EffectRules.UnresolvedCallsAreFree (DRagLint.Lint.EffectRules.pas), [drag-lint]DRagLint.Lint.InitSections.CollectHeavyInitialization.LoadBound (DRagLint.Lint.InitSections.pas),
    /// [drag-lint]DRagLint.Lint.InitSections.TFreeingCalls.LibraryRoutine (DRagLint.Lint.InitSections.pas), [drag-lint]DRagLint.Lint.OpaqueToAnalysis.CollectOpaqueToAnalysis (DRagLint.Lint.OpaqueToAnalysis.pas), [drag-lint]DRagLint.Query.CallView.CallsOut (DRagLint.Query.CallView.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetUnresolvedCallsFromSymbol(AEnclosingSymbolId: Int64): TArray<TReference>;
    /// <summary>Total row count in call_edges. Diagnostic/test probe.</summary>
    /// <returns><!-- drag-lint:auto type -->Int64</returns>
    function CountCallEdges: Int64;
    /// <summary>v14 (D5): SIZE ESCAPE HATCH -- delete every skLocalVar/skParam
    /// symbol (kind IN 'local_var','param') then VACUUM to reclaim the freed
    /// pages. Returns the number of local/param symbols removed. Once
    /// ResolveCallTargets has populated call_edges, these numerous per-local /
    /// per-param symbols have done their job (they let the resolver type
    /// call-site receivers); purging them slims the index. SAFETY: call_edges
    /// references call TARGETS (methods -&gt; ON DELETE CASCADE) and receiver
    /// TYPES (classes -&gt; ON DELETE SET NULL), NEVER a local/param, so no
    /// call_edges row can cascade-delete; the resolved call graph is unchanged.
    /// A ref that pointed at a purged local's declaration gets its symbol_id
    /// NULLed (refs.symbol_id ON DELETE SET NULL) -- the ref row survives, so
    /// call_edges.ref_id is intact too. NOT part of any auto-index path -- a
    /// reindex re-emits locals/params and rebuilds call_edges; this is a
    /// manual, point-in-time slim only. Idempotent: a second call removes 0.
    /// Must run OUTSIDE a transaction (SQLite rejects VACUUM in a tx); the
    /// bare autocommit ExecSQL path satisfies this.</summary>
    /// <returns>Count of local_var/param symbols deleted (0 if none remained).</returns>
    /// <remarks>
    /// Not thread-safe; call from the owning thread on a writable store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Format.DoPurgeLocals (DRagLint.CLI.Format.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PurgeLocals: Int64;
    /// <summary>v14 (D5): every class/interface/record/type/enum/classref symbol (id, file_id,
    /// parent_id, kind, name populated; parent_id 0 = no parent). Bulk read that backs
    /// TCallResolver's name-candidate map for receiver typing -- the same candidate set ResolveAncestry builds
    /// inline, exposed so the resolver can prepare it once.</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TSymbol&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetTypeCandidates: TArray<TSymbol>;
    /// <summary>v14 (D5): every resolved uses-scope edge (file_id -&gt;
    /// target_file_id) from unit_uses where the target is resolved. Backs
    /// TCallResolver's per-file in-scope set (mirrors ResolveAncestry's
    /// FileScope). Unresolved uses rows (NULL target) are excluded.</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TFileScopeEdge&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas), DRagLint.V152.PROJ2.Support.FindUnitsUsedByNoUnit (DRagLint.V152.PROJ2.Support.pas), DRagLint.V152.PROJ2.Support.FindUnlistedClosureOutsideRoots (DRagLint.V152.PROJ2.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetUnitScopeEdges: TArray<TFileScopeEdge>;
    /// <summary>Every unit that reaches <paramref name="AFileId"/> through its
    /// uses clauses -- the fan-out an interface change has to be checked
    /// against.</summary>
    /// <param name="AFileId">files.id of the unit whose interface changed.</param>
    /// <returns>Direct users first, then transitive ones, each ordered by path.
    /// The target itself is never included. Empty when nothing uses it.</returns>
    /// <remarks>
    /// Closure direction is USER-ward (dependents), not dependency-ward.
    /// See TDependentFile for why there is no depth column.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetDependentFiles(AFileId: Int64): TArray<TDependentFile>;
    /// <summary>Every indexed text span of one KIND in one file -- the
    /// enumeration `string_literals` has no reader for.</summary>
    /// <param name="AFileId">files.id to read.</param>
    /// <param name="AKind">A `string_literals.kind` value, e.g. `dfm-prop`.
    /// Empty returns every kind.</param>
    /// <returns>Rows in (start_line, start_col) order; empty when none.</returns>
    /// <remarks>
    /// `SearchText` is FTS and answers "where is this phrase"; this answers
    /// "what does this file declare of this kind", which no FTS query can do
    /// without a phrase to search for. Needed by `dfm-property-not-declared`,
    /// which must walk EVERY dfm-prop row of a form rather than look one up.
    /// The table name understates it: since the comment corpus landed it also
    /// holds comment prose and DFM type tokens, so ALWAYS discriminate on kind.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.TConvertTreeCache.RefFactsFor (DRagLint.Convert.Apply.pas), DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check.IsDfmBoundName (DRagLint.Diagnostics.DeadCodeChecks.pas), DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check.IsDfmBoundHandler (DRagLint.Diagnostics.NamingChecks.pas), DRagLint.Lint.DfmLoad.CollectDfmPropertyNotDeclared (DRagLint.Lint.DfmLoad.pas), DRagLint.Lint.DfmLoad.TDfmClasses.LiteralsOf (DRagLint.Lint.DfmLoad.pas) (+4 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetLiteralsByKind(AFileId: Int64;
                               const AKind: string): TArray<TStringLiteral>;
    /// <summary>Option 4: every UNIT-LEVEL routine -- a procedure/function whose
    /// parent symbol is the unit itself -- or, since 150 X4, the program / library / package
    /// root of a .dpr / .dpk (id, file_id, name, signature, section
    /// populated). Backs TCallResolver's unit-level rung for a BARE call, which
    /// is the step Delphi takes after the lexical scopes and the enclosing
    /// class's methods, and which no other candidate set covers.</summary>
    /// <returns>Empty when the index holds no unit-level routines. Methods
    /// (parent = a class/record/interface) and nested routines (parent = a
    /// routine) are excluded by construction -- those rungs belong to
    /// LookupMethodOnType and LookupInLexicalScopes respectively.</returns>
    /// <remarks>
    /// Section is load-bearing for the caller, not decoration: an
    /// implementation-section routine is reachable only from its OWN unit,
    /// while a bare call from another unit may bind only to an interface-section
    /// one. Returning both and letting the caller filter keeps that visibility
    /// rule in one place.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetUnitLevelRoutines: TArray<TSymbol>;
    /// <summary>2026-09-23 (enum-value-ref-binding): every enum_value symbol in
    /// the index, with the columns the enum-value resolve pass keys on. One bulk
    /// read; TCallResolver builds its lowercased name map from it in BuildMaps,
    /// exactly as it does from GetUnitLevelRoutines.</summary>
    /// <returns>Empty when the index holds no enum values. Each row carries
    /// qualified_name and the declaration span (rule 0 groups on the first and
    /// compares the second) plus OwnerTypeId -- the class/record/interface that
    /// declares the parent enum, or 0 for a unit-level enum.</returns>
    /// <remarks>
    /// OwnerTypeId is computed in the SQL rather than left to the caller because
    /// it costs one LEFT JOIN here and a query per candidate there: the value's
    /// parent is the enum, and the enum's parent is the declaring type -- two
    /// hops the resolver would otherwise walk per ref over a whole-DB pass.
    ///
    /// Returning EVERY enum value and letting the caller apply visibility keeps
    /// the R1/R2/R3 rules in one place (TCallResolver), which is the same
    /// division GetUnitLevelRoutines makes with Section.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetEnumValueSymbols: TArray<TEnumValueDecl>;
    /// <summary>2026-09-23 (enum-value-ref-binding): every unit-level const and
    /// var -- a const/var symbol whose parent is the unit itself. This is the
    /// SHADOW set rule R3(c) declines against, not a candidate set.</summary>
    /// <returns>Empty when the index holds none. Same shape as
    /// GetUnitLevelRoutines: Id, FileId, ParentId, Kind, Name, Signature and
    /// Section are filled.</returns>
    /// <remarks>
    /// Section is load-bearing for the same reason it is on GetUnitLevelRoutines:
    /// an implementation-section const shadows the enum value only inside its own
    /// unit, while an interface-section one shadows it in every unit that uses
    /// that one. The caller applies R1 to this set exactly as it does to the
    /// routine set, so both shadow arms share one visibility rule.
    ///
    /// The parent-kind join is what makes this exact: filtering on kind alone
    /// would sweep in class constants and record fields, which R3(b) already
    /// covers through the enclosing-class chain and which are NOT unit-scoped.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildMaps (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetUnitLevelValueDecls: TArray<TSymbol>;
    /// <summary>v14 (D5): every call_edges row (ref_id, target_symbol_id,
    /// confidence, receiver_type_symbol_id), unordered. Diagnostic dump backing
    /// the dump-call-edges verb / tests; not for production queries (use
    /// FindResolvedCallers / GetCallEdgesFromSymbol for those).</summary>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TCallEdge&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LoadBindings (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.CallGraph.DoDumpCallEdges (DRagLint.CLI.CallGraph.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DumpAllCallEdges: TArray<TCallEdge>;
    /// <summary>v14 (D5 T9): the ambiguous-calls resolver-coverage diagnostic --
    /// every CALL-SITE ref (kind = REF_KIND_CALL, i.e. exactly what
    /// ResolveCallTargets walks -- v(ADP3 T3i), register E1) that NAMES a known
    /// routine/method symbol (kind IN procedure,
    /// function, method, constructor, destructor) AND that the resolver did NOT
    /// pin to a single certain target: either it has a call_edges row with
    /// confidence='ambiguous', or it has NO call_edges row at all (untypable
    /// receiver). Confidence on the returned TResolvedCaller is 'ambiguous' or
    /// 'unverified' respectively. Optionally scoped to AQName&lt;>'' (the calling
    /// routine's qualified name) or AFilePath&lt;>'' (refs in that file); pass both
    /// '' for the whole-DB coverage view. Location is file-name-only;
    /// EnclosingQName is '' when the ref has no enclosing routine.</summary>
    /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TResolvedCaller&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.CallGraph.DoAmbiguousCalls (DRagLint.CLI.CallGraph.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetAmbiguousCalls(const AQName, AFilePath: string): TArray<TResolvedCaller>;

    // v(ADP2 T1): index-time analysis facts (symbol_facts table).
    /// <summary>Reads back the analysis-facts row for ASymbolId. Present=False
    /// (all other fields zeroed) when no symbol_facts row exists for
    /// ASymbolId -- the renderer's cue to omit every derived doc-comment
    /// line.</summary>
    /// <param name="ASymbolId"><!-- drag-lint:auto type -->Int64</param>
    /// <returns><!-- drag-lint:auto type -->TSymbolFacts</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LibCallee (DRagLint.Analysis.PurityStage.pas), DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas), DRagLint.Core.Indexer.SelfCheckMustWrites (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity (DRagLint.Core.Indexer.pas) (+11 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolFacts(ASymbolId: Int64): TSymbolFacts;
    /// <summary>Inserts or replaces the analysis-facts row for
    /// AFacts.SymbolId (UPSERT keyed on symbol_id -- at most one row per
    /// symbol).</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TSymbolFacts</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.DoDocFactsSelfTest (DRagLint.CLI.DocVerbs.pas), DRagLint.Core.Indexer.TIndexer.ApplyInheritedFieldFacts (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.ApplyUiAffinity (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutSymbolFacts(const AFacts: TSymbolFacts);
    /// <summary>Purity v2: writes the three effect columns for every row in
    /// ARows in ONE transaction (UPDATE by symbol_id; a row with no
    /// symbol_facts entry is silently skipped). The only writer of
    /// effect_free / effect_summary / effect_witness -- PutSymbolFacts leaves
    /// them alone on purpose, so a per-file reindex resets them to NULL and
    /// the stage restores them.</summary>
    /// <param name="ARows">Verdicts; may be empty.</param>
    /// <exception cref="EInvalidOperation">The store has no effect_* columns
    /// (Migrate has not run on it -- a read-only open). Defensive; never a silent no-op.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.WriteVerdicts (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutEffectFacts(const ARows: TArray<TEffectFactRow>);
    { ---- data_flows (taint wave T0, 2026-10-27) ------------------------------ }
    /// <summary>Writes the data_flows rows of ONE routine inside the open file
    /// transaction (one prepared INSERT per row). Called by the indexer right
    /// after PutSymbolFacts.</summary>
    /// <param name="AToken">The open file tx; supplies file_id (each row's FileId is ignored).</param>
    /// <param name="ARows">The routine's rows (TDataFlowFacts.Collect); may be empty (no-op).
    /// Every row's SymbolId must be a symbols.id written in this tx.</param>
    /// <remarks>
    /// No delete: a per-file reindex drops the old rows through
    /// data_flows.symbol_id ON DELETE CASCADE when OpenFileTx deletes the file's
    /// symbols. A no-op when the table is absent (read-only open of a DB that
    /// predates it). Part of the extractor guard's emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreRoutine (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutDataFlows(const AToken: TFileTxToken; const ARows: TArray<TDataFlowRow>);
    /// <summary>True when this database has the data_flows table (probed once).</summary>
    /// <returns>False on a DB that predates extractor 1.26.0 and was opened read-only.
    /// A present-but-EMPTY table means "indexed before 1.26.0": the taint rules print
    /// ONE stale-index note and report nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.TaintRules.TTaintRules.Check/6 (DRagLint.Lint.TaintRules.pas), DRagLint.V156.TAINTEXC.TV156TaintExc.Check (DRagLint.V156.TAINTEXC.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasDataFlows: Boolean;
    /// <summary>149 EX2 (schema v24): replaces the file's rows in the three
    /// file-fact tables -- file_includes, dfm_objects and pp_regions -- with the
    /// given ones. Called once per indexed file, inside its file tx, after its
    /// symbols are written.</summary>
    /// <param name="AToken">The open file tx; supplies file_id.</param>
    /// <param name="AIncludes">The file's resolved include directives (may be empty).</param>
    /// <param name="ADfmObjects">The file's .dfm object blocks (empty for a non-.dfm).</param>
    /// <param name="APpRegions">The file's conditional-compilation branches (may be empty).</param>
    /// <param name="APpDirectives">150 PP: the file's define / undef / test /
    /// include directives (may be empty); written to pp_directives when that
    /// table exists (HasPpDirectives).</param>
    /// <param name="ADfmProperties">151 ST: the .dfm's property rows (empty for a
    /// non-.dfm); written to dfm_properties when HasDfmProperties.</param>
    /// <param name="AComments">151 ST: the file's comments; written to
    /// comment_facts when HasCommentFacts.</param>
    /// <param name="ASymbolIds">Maps an index into TParseResult.Symbols to the
    /// symbols.id just written; resolves TDfmObjectRow.SymbolIdx and
    /// TCommentFactRow.AnchorSymbolIdx (a missing entry stores NULL). May be nil
    /// when ADfmObjects and AComments are empty.</param>
    /// <param name="AAttributes">1.52 BK-EXTRA (B09): the file's custom attributes;
    /// written to the attributes table when HasAttributes. TAttributeRow.SymbolIdx
    /// is resolved through ASymbolIds.</param>
    /// <remarks>
    /// Each optional table (pp_directives, dfm_properties, comment_facts) is
    /// probed on its own and skipped when absent, so a DB built before it existed
    /// is written without error.
    /// The old rows are deleted first, also when all three arrays are empty, so
    /// a file that lost its includes / regions loses its rows. A no-op when the
    /// tables are absent (HasFileFacts False). Part of the extractor guard's
    /// emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutFileFacts(const AToken: TFileTxToken; const AIncludes: TArray<TFileIncludeRow>;
      const ADfmObjects: TArray<TDfmObjectRow>; const APpRegions: TArray<TPpRegionRow>;
      const APpDirectives: TArray<TPpDirectiveRow>; const ADfmProperties: TArray<TDfmPropertyRow>;
      const AComments: TArray<TCommentFactRow>; const ASymbolIds: TDictionary<Integer, Int64>;
      const AAttributes: TArray<TAttributeRow>);
    /// <summary>151 ST: True when this database has the dfm_properties table;
    /// probed once.</summary>
    /// <returns>False on a schema 23 / 24 DB opened read-only: readers then fall
    /// back to reading the .dfm text.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.RepoCopy.TRepoCopyRun.WriteDerivedPart (DRagLint.Index.RepoCopy.pas), DRagLint.Lint.DfmLoad.CollectDfmInvalidPropertyValue (DRagLint.Lint.DfmLoad.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasDfmProperties: Boolean;
    /// <summary>151 ST: the dfm_properties rows of one .dfm, in ordinal order.</summary>
    /// <param name="AFileId">files.id of the .dfm.</param>
    /// <returns>Empty when the file has none, was indexed by an engine that did
    /// not write the table, or HasDfmProperties is False -- a reader must treat
    /// empty as "not recorded" and read the text.</returns>
    function GetDfmProperties(AFileId: Int64): TArray<TDfmPropertyRow>;
    /// <summary>151 ST: True when this database has the comment_facts table;
    /// probed once.</summary>
    /// <returns>False on a schema 23 / 24 DB opened read-only: readers then fall
    /// back to scanning the source text.</returns>
    function HasCommentFacts: Boolean;
    /// <summary>151 ST: the comment_facts rows of one file, in source order.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <returns>Empty when the file has none, was indexed by an engine that did
    /// not write the table, or HasCommentFacts is False. Each row has
    /// AnchorSymbolIdx -1 and AnchorSymbolId the stored id (0 = NULL).</returns>
    function GetCommentFacts(AFileId: Int64): TArray<TCommentFactRow>;
    /// <summary>1.52 BK-ATTRRULES (B48): True when this database has the attributes
    /// table (BK-EXTRA, B09); probed once.</summary>
    /// <returns>False on an index built before 1.52 and opened read-only: readers
    /// then fall back to reading the source text.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeFeatureEnvy (DRagLint.Lint.ClassMetrics.pas), DRagLint.Lint.ClassMetrics.TClassMetrics.Run.IsTestFixtureClass (DRagLint.Lint.ClassMetrics.pas), DRagLint.Lint.DocRules.IsFixtureTestMethod (DRagLint.Lint.DocRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V152.ATLB.Support.TDebugDisplayCheck.Check (DRagLint.V152.ATLB.Support.pas) (+5 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasAttributes: Boolean;
    /// <summary>1.52 BK-ATTRRULES (B48): the attributes rows of one file, in source order.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <returns>Empty when the file has no attribute, or HasAttributes is False. Each
    /// row has SymbolIdx -1 and SymbolId the decorated symbol's id (0 = no symbol).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ClassMetrics.TClassMetrics.Run.ComputeFeatureEnvy (DRagLint.Lint.ClassMetrics.pas), DRagLint.Lint.ClassMetrics.TClassMetrics.Run.IsTestFixtureClass (DRagLint.Lint.ClassMetrics.pas), DRagLint.Lint.DocRules.IsFixtureTestMethod (DRagLint.Lint.DocRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V152.ATLB.Support.TDebugDisplayCheck.Check (DRagLint.V152.ATLB.Support.pas) (+5 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetAttributes(AFileId: Int64): TArray<TAttributeRow>;
    /// <summary>1.56 (lane EXT-S): True when this database has the four per-file 1.56 fact tables
    /// (symbol_extras, ds_field_accesses, loop_facts, call_literal_args); probed once.</summary>
    /// <returns>False on an index no 1.56 writer has opened (read-only open of an older index):
    /// PutExtFacts is then a no-op and every Get* of these tables answers empty.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas), DRagLint.Index.RepoCopy.TRepoCopyRun.EmitCodeLinks (DRagLint.Index.RepoCopy.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasV156Facts: Boolean;
    /// <summary>1.56: REPLACES the file's rows of symbol_extras, ds_field_accesses, loop_facts and
    /// call_literal_args with AFacts, inside the open file transaction.</summary>
    /// <param name="AToken">The open file tx; supplies file_id.</param>
    /// <param name="AFacts">The file's facts; an empty array clears that table for the file. A row's
    /// Ordinal / FileId are ignored: the ordinal written is the row's index in its array.</param>
    /// <param name="ASymbolIds">Parse index -> symbols.id (the indexer's IdxToId); maps
    /// TSymbolExtraRow.SymbolIdx. A row whose index has no id is skipped. May be nil when
    /// AFacts.SymbolExtras is empty.</param>
    /// <remarks>
    /// No-op when HasV156Facts is False. Two symbol_extras rows for one symbol: the later
    /// wins. A TCallLiteralArgRow.SymbolId of 0 is stored NULL.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreExtFacts (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutExtFacts(const AToken: TFileTxToken; const AFacts: TExtFileFacts;
      const ASymbolIds: TDictionary<Integer, Int64>);
    /// <summary>1.56 B1 / B2 / B8: the symbol_extras row of one symbol.</summary>
    /// <param name="ASymbolId">symbols.id.</param>
    /// <returns>The row; when the symbol has none (or HasV156Facts is False) the defaults:
    /// NoReturn NORETURN_NONE, VariantPart 0, VariantTag False, ParamMode '', ParamIndex -1, VariantPath ''
    /// (also '' on a row of an index no 1.63 writer opened: HasVariantPath False).
    /// SymbolIdx is -1, SymbolId is ASymbolId.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas), DRagLint.V156.FACTA.Support.TNoReturnFacts.LibraryNeverReturns (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnFacts.NameNeverReturns (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnFacts.SymbolNeverReturns (DRagLint.V156.FACTA.Support.pas), DRagLint.V156.FACTA.Support.TNoReturnRun.CompilerKnowsDirective (DRagLint.V156.FACTA.Support.pas) (+2 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolExtra(ASymbolId: Int64): TSymbolExtraRow;
    /// <summary>1.56 B1 / B2 / B8: every symbol_extras row of one file, by symbol id.</summary>
    /// <param name="AFileId">files.id.</param>
    /// <returns>Empty when the file has none or HasV156Facts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetSymbolExtras(AFileId: Int64): TArray<TSymbolExtraRow>;
    /// <summary>1.56 B14-1: ds_field_accesses rows of a file or of one routine, in ordinal order.</summary>
    /// <param name="AFileId">files.id; 0 = any file (then ASymbolId must be given).</param>
    /// <param name="ASymbolId">symbols.id of the enclosing routine; 0 = every routine of the file.</param>
    /// <returns>Empty when both are 0, nothing matches, or HasV156Facts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetDsFieldAccesses(AFileId, ASymbolId: Int64): TArray<TDsFieldAccessRow>;
    /// <summary>1.56 B14-5: loop_facts rows of a file or of one routine, in ordinal order.</summary>
    /// <param name="AFileId">files.id; 0 = any file (then ASymbolId must be given).</param>
    /// <param name="ASymbolId">symbols.id of the enclosing routine; 0 = every routine of the file.</param>
    /// <returns>Empty when both are 0, nothing matches, or HasV156Facts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetLoopFacts(AFileId, ASymbolId: Int64): TArray<TLoopFactRow>;
    /// <summary>1.56 C-1: the literal arguments of one call, or of every call of a file.</summary>
    /// <param name="AFileId">files.id.</param>
    /// <param name="ACallLine">Line of the call ref (refs.start_line); 0 = every call of the file.</param>
    /// <param name="ACallCol">Column of the call ref; ignored when ACallLine is 0.</param>
    /// <returns>Rows in ordinal order; empty when none or HasV156Facts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas), DRagLint.Core.Indexer.TIndexer.VerifyStoreSelfCheck (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetCallLiteralArgs(AFileId: Int64; ACallLine, ACallCol: Integer): TArray<TCallLiteralArgRow>;
    /// <summary>1.56 C-1: every call of a routine NAME with a literal argument, across the index
    /// (`FieldByName` + 'TOTAL').</summary>
    /// <param name="ACalleeName">Leaf callee name, compared without case.</param>
    /// <param name="AValue">The literal value, compared without case; '' = any value.</param>
    /// <returns>Rows ordered by file, then ordinal; empty when none or HasV156Facts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas), DRagLint.Lint.DfmLoad.CollectDfmClassNotComponent (DRagLint.Lint.DfmLoad.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindCallLiteralArgs(const ACalleeName, AValue: string): TArray<TCallLiteralArgRow>;
    /// <summary>1.56 B5: True when this database has the indirect_edges table; probed once.</summary>
    /// <returns>False on an index no 1.56 writer has opened.</returns>
    function HasIndirectEdges: Boolean;
    /// <summary>1.56 B5: replaces the WHOLE indirect_edges table with ARows, in one transaction
    /// of its own.</summary>
    /// <param name="ARows">Every edge of the index; an empty array empties the table. RefId /
    /// CallerId of 0 are stored NULL.</param>
    /// <remarks>
    /// No-op on a read-only store or when HasIndirectEdges is False. Called by
    /// ResolveDispatch with the rows of the registered TIndexPassHooks indirect-edges hook.
    /// </remarks>
    procedure ReplaceIndirectEdges(const ARows: TArray<TIndirectEdgeRow>);
    /// <summary>1.56 B5: indirect_edges rows by calling routine and / or target routine.</summary>
    /// <param name="ACallerId">symbols.id of the routine holding the call site; 0 = any.</param>
    /// <param name="ATargetId">symbols.id of the routine that may run; 0 = any.</param>
    /// <returns>Rows in id order (both 0 = the whole table); empty when HasIndirectEdges is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.StoreSelfCheckIndirect (DRagLint.Core.Indexer.pas), DRagLint.V200.RuleSec2.TSec2RoleCheck.OpenPath (DRagLint.V200.RuleSec2.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIndirectEdges(ACallerId, ATargetId: Int64): TArray<TIndirectEdgeRow>;
    /// <summary>1.56 CONCEPT: True when this database has repo_copy, concept_fields, concept_texts
    /// and concept_links; probed once.</summary>
    /// <returns>False on an index written before 1.56 ("repository: not copied yet").</returns>
    /// <remarks>
    /// The FTS5 mirror concept_texts_fts is NOT part of this answer (absent on a SQLite
    /// build without FTS5); its readers probe for it themselves.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.RepoCopy.TRepoCopyRun.Execute (DRagLint.Index.RepoCopy.pas), DRagLint.Query.ConceptRepo.TConceptRun.Run (DRagLint.Query.ConceptRepo.pas), DRagLint.Query.PlaceRows.RepoNote (DRagLint.Query.PlaceRows.pas), DRagLint.Query.PlaceRows.WithCopy (DRagLint.Query.PlaceRows.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasConceptTables: Boolean;
    /// <summary>150 PP: True when this database has the pp_directives table;
    /// probed once.</summary>
    /// <returns>False on a schema-23 DB (or a 149-built v24 DB) opened
    /// read-only: readers then fall back to scanning the source text.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.IfdefUndefined.CurrentDirectiveRows (DRagLint.Lint.IfdefUndefined.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasPpDirectives: Boolean;
    /// <summary>150 PP: the pp_directives rows of one file, source order.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <returns>Empty when the file has no such directive, when the file was
    /// indexed by an engine that did not write the table, or when
    /// HasPpDirectives is False -- a reader cannot tell these apart and must
    /// treat empty as "not recorded" (scan the text).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.IfdefUndefined.CurrentDirectiveRows (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Report.CyclePlan.TCyclePlanner.IncludeSitesOf.Walk (DRagLint.Report.CyclePlan.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetPpDirectives(AFileId: Int64): TArray<TPpDirectiveRow>;
    /// <summary>1.67 COND-EXT: True when this database has file_conditionals
    /// and file_build (SPEC-COND-INDEX 1.1 / 1.2); probed once.</summary>
    /// <returns>False on an index built before 1.67 opened read-only (a
    /// writable open adds the tables in Migrate).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.CondSelect.RunCondSelectStage.OpenLibraries (DRagLint.Project.CondSelect.pas), DRagLint.Query.ProjectNotes.FindProjectBuilds (DRagLint.Query.ProjectNotes.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasCondFacts: Boolean;
    /// <summary>1.67 COND-EXT: replaces one file's conditional header
    /// (file_conditionals) and active-code fingerprint (file_build). Called once
    /// per indexed file, inside its file tx.</summary>
    /// <param name="AToken">The open file tx; supplies file_id.</param>
    /// <param name="AConditionals">The header rows (may be empty).</param>
    /// <param name="AProfileDigest">The define digest the file was indexed with
    /// (TActiveBuild.Digest); '' for a built-ins (library / folder) run.</param>
    /// <param name="AActiveFp">TPPReport.ActiveFp of the file's preprocess; ''
    /// writes no file_build row (not preprocessed, not a host unit).</param>
    /// <remarks>
    /// The old rows are deleted first, also when both are empty, so a
    /// file that lost its header loses its rows. A no-op when HasCondFacts is
    /// False. Part of the extractor guard's emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutCondFacts(const AToken: TFileTxToken; const AConditionals: TArray<TFileConditionalRow>;
      const AProfileDigest, AActiveFp: string);
    /// <summary>1.69 COND-SEL-INACT: replaces one host's file_includes_inactive rows -- the includes
    /// its preprocess only scanned for their directives (reached through an inactive branch or past
    /// the depth cap) and never entered. Called once per indexed file, inside its file tx.</summary>
    /// <param name="AToken">The open file tx; supplies file_id.</param>
    /// <param name="APaths">Resolved include paths in first-seen order, none also entered actively
    /// (those are file_includes rows); empty deletes the host's rows.</param>
    /// <remarks>
    /// The old rows are deleted first, also when APaths is empty. A no-op on a store without
    /// the table (pre-1.69). Read by the incremental re-parse check (IncludeOriginsChanged) and the
    /// COND-SEL library staleness check; never by the active-include readers (GetIncludeSites and
    /// the rest read file_includes only). Part of the extractor guard's emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutInactiveIncludes(const AToken: TFileTxToken; const APaths: TArray<string>);
    /// <summary>1.69 PP-INC: replaces one host's links to the conditional branches of the includes
    /// it entered (pp_inc_hosts), storing each distinct answer once (pp_inc_variants /
    /// pp_inc_regions). Called once per indexed file, inside its file tx.</summary>
    /// <param name="AToken">The open file tx of the HOST; supplies file_id.</param>
    /// <param name="ARows">The branch rows, grouped by Entry; an include without conditionals has
    /// none, so it costs no row. Empty deletes the host's links.</param>
    /// <remarks>
    /// The rows of one (IncPath, Entry) form one answer; an answer identical to one already
    /// stored for that include (same branch rows) reuses its variant, so N hosts compiled under the
    /// same defines cost one variant plus N link rows. A variant left with no host after the
    /// replace is deleted. A no-op on a store without the tables. Part of the extractor guard's
    /// emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutIncludeRegions(const AToken: TFileTxToken; const ARows: TArray<TPpIncRegionRow>);
    /// <summary>1.69 PP-INC: the distinct conditional-branch answers stored for one include file,
    /// each with the hosts that produced it.</summary>
    /// <param name="AIncPath">The include's path (normalised like a stored path, case-insensitive).</param>
    /// <returns>One TPpIncVariant per distinct answer, ordered by its first host; empty when no
    /// indexed host entered the include, the include has no conditionals, or the store predates
    /// the tables.</returns>
    function GetIncludeRegionVariants(const AIncPath: string): TArray<TPpIncVariant>;
    /// <summary>1.67 COND-EXT: one file's conditional header, ordered by symbol.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <returns>Empty when the file tests nothing, was indexed without the
    /// preprocessor or before 1.67, or when HasCondFacts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.CondSelect.CompareCandidate (DRagLint.Project.CondSelect.pas), DRagLint.Query.ProjectNotes.TestedSymbolsOf (DRagLint.Query.ProjectNotes.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFileConditionals(AFileId: Int64): TArray<TFileConditionalRow>;
    /// <summary>1.67 COND-EXT: one file's file_build row.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <param name="AProfileDigest">The stored define digest ('' = built-ins).</param>
    /// <param name="AActiveFp">The stored active-code fingerprint.</param>
    /// <returns>False (both out values '') when the file has no row or HasCondFacts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.CondSelect.CompareCandidate (DRagLint.Project.CondSelect.pas), DRagLint.Query.ProjectNotes.FindProjectBuilds (DRagLint.Query.ProjectNotes.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFileBuild(AFileId: Int64; out AProfileDigest, AActiveFp: string): Boolean;
    /// <summary>1.67 COND-EXT: True when this database has project_copies
    /// (SPEC-COND-INDEX 1.3); probed once.</summary>
    /// <returns>False on an index built before 1.67 opened read-only; an absent
    /// table reads as "no copy" everywhere (today's behaviour).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.WithoutCopySymbols (DRagLint.CLI.OtherVerbs.pas), DRagLint.Doc.Batch.WithoutProjectCopies (DRagLint.Doc.Batch.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas), DRagLint.Index.LibraryOracle.Lookup.TLibraryOracleLookup.SetShadow (DRagLint.Index.LibraryOracle.Lookup.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas) (+2 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasProjectCopies: Boolean;
    /// <summary>1.67 COND-EXT: replaces the WHOLE project_copies table with ARows
    /// (the copies the project-copy stage selected this run), in one transaction.</summary>
    /// <param name="ARows">One row per copied unit; FileId is ignored, the files
    /// row is found by Path (a path with no files row is skipped).</param>
    /// <remarks>
    /// Deletes no files row: evicting a copy that was not selected is
    /// the caller's job. A no-op when HasProjectCopies is False. Not an extractor
    /// emit (the indexer never calls it).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutProjectCopies(const ARows: TArray<TProjectCopyRow>);
    /// <summary>1.67 COND-EXT: every project_copies row, ordered by path.</summary>
    /// <returns>Empty when there is none or HasProjectCopies is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.WithoutCopySymbols (DRagLint.CLI.OtherVerbs.pas), DRagLint.Doc.Batch.WithoutProjectCopies (DRagLint.Doc.Batch.pas), DRagLint.Index.CallResolver.TCallResolver.Create (DRagLint.Index.CallResolver.pas) (+5 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetProjectCopies: TArray<TProjectCopyRow>;
    /// <summary>True when this database has the schema v24 file-fact tables
    /// (file_includes, dfm_objects, pp_regions); probed once.</summary>
    /// <returns>False on a DB below schema v24 opened read-only.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DropUsesFragmentParseErrors (DRagLint.CLI.LintRun.pas), DRagLint.Convert.Apply.DfmDeclaresComponentVia (DRagLint.Convert.Apply.pas), DRagLint.Lint.IncludeCycleRules.CollectCycleEdgeInInclude (DRagLint.Lint.IncludeCycleRules.pas), DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ProjectRules.CollectCycleEdgeInIncludeRule (DRagLint.Lint.ProjectRules.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasFileFacts: Boolean;
    /// <summary>The dfm_objects rows of one .dfm, source order.</summary>
    /// <param name="AFileId">files.id of the .dfm.</param>
    /// <returns>Empty when the file has none or HasFileFacts is False.
    /// SymbolIdx of each row is -1 (the stored link is symbol_id, not an index).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Convert.Apply.DfmDeclaresComponentVia (DRagLint.Convert.Apply.pas), DRagLint.Lint.DfmLoad.DfmFiles (DRagLint.Lint.DfmLoad.pas), DRagLint.Lint.RttiRules.TRttiScan.StreamedByDfm (DRagLint.Lint.RttiRules.pas), DRagLint.Wiring.DropForeignFormBindings (DRagLint.Wiring.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetDfmObjects(AFileId: Int64): TArray<TDfmObjectRow>;
    /// <summary>150 Y2: True when this database has the dfm_nav_nodes and
    /// dfm_nav_props tables (schema v24, additive); probed once.</summary>
    /// <returns>False on a DB built before the tables existed, opened read-only.</returns>
    function HasDfmNav: Boolean;
    /// <summary>150 Y2: replaces one .dfm's dfm_nav_nodes / dfm_nav_props rows
    /// (delete, then insert in array order) inside the open file tx.</summary>
    /// <param name="AToken">The open file tx of the .dfm.</param>
    /// <param name="ANodes">TParseResult.DfmNavNodes; empty deletes only.</param>
    /// <param name="AProps">TParseResult.DfmNavProps.</param>
    /// <remarks>
    /// No-op when HasDfmNav is False. Called for every parsed .dfm, so a
    /// .dfm that became binary or empty loses its old rows.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutDfmNav(const AToken: TFileTxToken; const ANodes: TArray<TDfmNavNodeRow>;
      const AProps: TArray<TDfmNavPropRow>);
    /// <summary>150 Y2: the dfm_nav_nodes / dfm_nav_props rows of one .dfm, in
    /// the order PutDfmNav wrote them.</summary>
    /// <param name="AFileId">files.id of the .dfm.</param>
    /// <param name="ANodes">Out: the nodes, by Ordinal.</param>
    /// <param name="AProps">Out: the properties, in .dfm order.</param>
    /// <returns>False (both empty) when HasDfmNav is False or the file has no node rows.</returns>
    function GetDfmNav(AFileId: Int64; out ANodes: TArray<TDfmNavNodeRow>;
      out AProps: TArray<TDfmNavPropRow>): Boolean;
    /// <summary>The pp_regions rows of one file, ordered by region, branch.</summary>
    /// <param name="AFileId">files.id of the file.</param>
    /// <returns>Empty when the file has none or HasFileFacts is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.ReadFileLines (DRagLint.Analysis.PurityStage.pas), DRagLint.Doc.SharedFacts.InactiveCode (DRagLint.Doc.SharedFacts.pas), DRagLint.Lint.DirectiveNames.THiddenNames.OfIndexed (DRagLint.Lint.DirectiveNames.pas), DRagLint.Lint.InitSections.OrderDependsOnConfig (DRagLint.Lint.InitSections.pas), DRagLint.LSP.Feature.InactiveRegions.TLspInactiveRegionsFeature.Handle (DRagLint.LSP.Feature.InactiveRegions.pas) (+3 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetPpRegions(AFileId: Int64): TArray<TPpRegionRow>;
    /// <summary>152c INCR: the file_includes rows of one host, in source order -- every
    /// {$I} / {$INCLUDE} directive of the host the preprocessor followed, nested ones too.</summary>
    /// <param name="AFileId">files.id of the host.</param>
    /// <returns>One TFileIncludeRow per directive (IncPath is the absolute .inc path, HostLine /
    /// HostCol the directive in the host for Depth 0, InUses True for a uses-list include).
    /// Empty when the host has none or HasFileFacts is False.</returns>
    /// <remarks>
    /// Reader of the cycle-edge-in-include rule (DRagLint.Lint.IncludeCycleRules).
    /// Named apart from the removed 149 reader GetFileIncludes on purpose: this one has a caller.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DropUsesFragmentParseErrors (DRagLint.CLI.LintRun.pas), DRagLint.Lint.IncludeCycleRules.TIncludeCycleScan.SitesOf (DRagLint.Lint.IncludeCycleRules.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run.ExportNamesFor.CollectFrom (DRagLint.Lint.ProjectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncludeSites(AFileId: Int64): TArray<TFileIncludeRow>;
    /// <summary>152c RINC: every (include file, host unit) pair whose include is included as
    /// code (in_uses = 0) and is itself a files row of this index.</summary>
    /// <returns>One TIncludeHostRow per pair, hosts in id order; a nested include carries the
    /// section of the depth-0 directive before it. Empty when HasFileFacts is False.</returns>
    /// <remarks>
    /// Read once per resolve by TCallResolver.BuildMaps.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncludeHosts: TArray<TIncludeHostRow>;
    /// <summary>152c RINC: True when AIncPath is a uses-list fragment -- it has at least one
    /// file_includes site and EVERY site, over every host of the index, stands in a uses clause
    /// (in_uses = 1).</summary>
    /// <param name="AIncPath">Absolute path of the include file (compared case-insensitively).</param>
    /// <returns>False for an include with no recorded site, one included as code anywhere, or
    /// when HasFileFacts is False.</returns>
    /// <remarks>
    /// Such a fragment cannot parse on its own, so the indexer's DIAG / parse-errors=
    /// and `lint &lt;file&gt;` do not report its parse error (the rule lint-all applies, 152c INCR M4).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.Core.Indexer.TIndexer.ReportFileDiagnostics (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IncludeIsUsesFragment(const AIncPath: string): Boolean;
    /// <summary>152c RINC: the top-level declarations of include files -- every parentless,
    /// non-unit symbol whose file is an include included as code somewhere in the index.</summary>
    /// <returns>Id, FileId (the include), Kind, Name, Signature and the stored Section ('' --
    /// the caller supplies the host's) of each symbol.</returns>
    /// <remarks>
    /// Read once per resolve by TCallResolver.BuildMaps; the include's routines and
    /// const / var join the unit-level candidate maps as members of their host.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.BuildIncludeScope (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncludeTopLevelSymbols: TArray<TSymbol>;
    /// <summary>1.69 INC-QNAME: the unit an include belongs to when AHostPath includes it as code
    /// at depth 0 -- the host's root symbol and the host section of the directive.</summary>
    /// <param name="AHostPath">The host file (.pas / .dpr / .dpk), already indexed.</param>
    /// <param name="AIncPath">The include file, as file_includes.inc_path holds it (full path).</param>
    /// <param name="AUnitId">Out: the host's unit / program / package symbol id.</param>
    /// <param name="AUnitName">Out: that symbol's qualified name.</param>
    /// <param name="ASection">Out: 'interface', 'implementation' or '' (file_includes.section).</param>
    /// <returns>False when the host has no root symbol or no code site of the include at depth 0
    /// (a uses-list fragment, a nested include, a host not indexed yet).</returns>
    /// <remarks>
    /// Read by TIndexer.IndexFileBody before an include is parsed in its host's
    /// context. Case-insensitive on both paths; the first site (file_includes.ordinal) wins.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncludeHostUnit(const AHostPath, AIncPath: string; out AUnitId: Int64;
      out AUnitName, ASection: string): Boolean;
    /// <summary>1.69 INC-QNAME: pairs the implementation half of a routine (a body in an include of
    /// the implementation section) with its interface half declared in another file of the same
    /// host, by writing the body's lines onto the declaration.</summary>
    /// <param name="AHostUnitId">The host's unit symbol id (the declaration's parent).</param>
    /// <param name="AImplFileId">The include holding the body; a declaration in it is not a match.</param>
    /// <param name="AQualifiedName">The routine's qualified name (case-insensitive).</param>
    /// <param name="AKind">The routine's kind text ('procedure' / 'function').</param>
    /// <param name="AImplStart">First line of the body (in the include AImplFileId).</param>
    /// <param name="AImplEnd">Last line of the body.</param>
    /// <returns>The declaration's symbol id, or 0 when there is not exactly ONE interface
    /// declaration of that name and kind under AHostUnitId (nothing is written then).</returns>
    /// <remarks>
    /// Called inside the include's file tx. The declaration's impl_start_line /
    /// impl_end_line then count lines of the include, not of its own file: the one symbol of an
    /// interface / implementation pair split over two files.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreSymbols (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PairIncludeImplHalf(AHostUnitId, AImplFileId: Int64; const AQualifiedName, AKind: string;
      AImplStart, AImplEnd: Integer): Int64;
    /// <summary>1.52 EXTINC (owner ruling B9i, schema 27): replaces the inc_variants rows of the
    /// include file in AToken with ARows -- which host includes it in which define context.</summary>
    /// <param name="AToken">The include's open file tx; supplies file_id.</param>
    /// <param name="ARows">One row per (host, variant); a host path with no files row is skipped.
    /// Empty clears the include's rows (an include parsed without host context).</param>
    /// <remarks>
    /// Called inside the file tx. A no-op when the index predates the table.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutIncVariants(const AToken: TFileTxToken; const ARows: TArray<TIncVariantRow>);
    /// <summary>True when the last parse of the file marked it as a non-unit (MarkNonUnit).</summary>
    /// <param name="AFileId">files.id.</param>
    /// <returns>False for an unknown id and for an index built before the mark existed.</returns>
    function IsNonUnitFile(AFileId: Int64): Boolean;
    /// <summary>2.14: the file of a unit that this index has read without getting a symbol out of it.</summary>
    /// <param name="AUnitName">The unit, without a path.</param>
    /// <returns>Its path; '' when the index has no such file, or has symbols of one.</returns>
    /// <remarks>Lets an answer say "found, but not readable" where it would say "not found".</remarks>
    function UnreadableUnitFile(const AUnitName: string): string;
    /// <summary>2.5 LIBBIND25: marks the open file as a non-unit (DRagLint.Index.NonUnit), so no unit name binds to it,
    /// and removes what an earlier parse stored for it (uses entries, literals, settings, every other per-file row).</summary>
    /// <param name="AToken">The file's open tx; supplies file_id.</param>
    /// <param name="AKind">The kind text (NonUnitKindText).</param>
    /// <remarks>Called inside the file tx. OpenFileTx removes the mark, so every parse decides again.</remarks>
    procedure MarkNonUnit(const AToken: TFileTxToken; const AKind: string);
    /// <summary>2.20: says whether the facts of the open file wait for the end of the walk (FACTS_PENDING_META_KEY).</summary>
    /// <param name="AToken">The file's open tx; supplies file_id.</param>
    /// <param name="APending">True writes the mark. False removes it, and with it the ancestor-file list of an earlier
    /// parse: a file that waits for nothing has no ancestor in another file either.</param>
    /// <exception cref="Exception">Any database error: the file must not be committed without its mark.</exception>
    /// <remarks>Called inside the file tx, so that the mark and the rows it speaks of are one commit.</remarks>
    procedure MarkFactsPending(const AToken: TFileTxToken; APending: Boolean);
    /// <summary>2.20: marks an include as waiting for its parse: a file that includes it was read, and what the include
    /// means there may be another text now, though its own bytes are the same.</summary>
    /// <param name="AIncludePath">The include; one this index does not hold gets no mark (it is parsed anyway).</param>
    /// <exception cref="Exception">Any database error.</exception>
    /// <remarks>Written before the including file is stored, so a stop between the two costs one parse. The include's own
    /// parse removes the mark (MarkFactsPending).</remarks>
    procedure MarkIncludePending(const AIncludePath: string);
    /// <summary>2.20: the files whose facts an earlier, stopped run left unfinished.</summary>
    /// <returns>Lowercased full paths, in no order; empty after a run that came to its end.</returns>
    function FactsPendingFiles: TArray<string>;
    /// <summary>2.20: removes the marks of MarkFactsPending, in one transaction.</summary>
    /// <param name="APaths">The files, any case; one without a mark is no error.</param>
    /// <exception cref="Exception">Any database error; then every mark stays.</exception>
    /// <remarks>Call it only after the facts of these files are written.</remarks>
    procedure ClearFactsPending(const APaths: TArray<string>);
    /// <summary>1.52 EXTINC: every current host of an include (file_includes) with the context
    /// hash stored for it by the include's last parse.</summary>
    /// <param name="AIncPath">Absolute path of the include (compared case-insensitively).</param>
    /// <returns>One row per (host, stored variant); CtxSha '' for a host with no stored row.
    /// Variant is the stored variant (0 when none).</returns>
    /// <remarks>
    /// Lets an incremental run re-parse the include in the contexts of hosts it skipped.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.CollectIncVariants (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncVariantHosts(const AIncPath: string): TArray<TIncVariantRow>;
    /// <summary>1.52 EXTINC: tags a just-written symbol of an include as present in one define
    /// context only (symbols.inc_variant).</summary>
    /// <param name="AToken">The include's open file tx.</param>
    /// <param name="ASymbolId">symbols.id returned by UpsertSymbol.</param>
    /// <param name="AVariant">1-based variant number; 0 is the default and needs no call.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreSymbols (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure TagSymbolIncVariant(const AToken: TFileTxToken; ASymbolId: Int64; AVariant: Integer);
    /// <summary>1.52 EXTINC: tags the reference written by the LAST UpsertReference call as
    /// present in one define context only (refs.inc_variant).</summary>
    /// <param name="AToken">The include's open file tx.</param>
    /// <param name="AVariant">1-based variant number.</param>
    /// <remarks>
    /// Must follow its UpsertReference directly (it keys on last_insert_rowid()).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure TagLastRefIncVariant(const AToken: TFileTxToken; AVariant: Integer);
    /// <summary>1.52 EXTINC: every variant-tagged ref of an include with each host of its variant.</summary>
    /// <returns>One row per (ref, host); empty when no include has more than one define context
    /// or the index predates schema 27.</returns>
    /// <remarks>
    /// Read once per resolve by TCallResolver.BuildMaps.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LoadIncVariantHosts (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncVariantRefHosts: TArray<TIncVariantHost>;
    /// <summary>1.52 EXTINC: every variant-tagged symbol of an include with each host of its variant.</summary>
    /// <returns>One row per (symbol, host); empty as for GetIncVariantRefHosts.</returns>
    /// <remarks>
    /// Read once per resolve by TCallResolver.BuildMaps.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.CallResolver.TCallResolver.LoadIncVariantHosts (DRagLint.Index.CallResolver.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetIncVariantSymbolHosts: TArray<TIncVariantHost>;
    /// <summary>150 EX3: replaces one setting's project_settings rows of the file in
    /// AToken (a .dpr / .dpk) with AValues, one row per value in order (ordinal 0..).</summary>
    /// <param name="AToken">The open file tx; supplies file_id.</param>
    /// <param name="ASetting">The setting name, e.g. 'DCC_Namespace'.</param>
    /// <param name="AValues">The values in project order; empty deletes the setting's rows.</param>
    /// <remarks>
    /// Called inside the file tx, so a rolled-back parse keeps the old rows. A no-op when
    /// the table is absent (a DB below schema v24 opened read-only). Part of the extractor
    /// guard's emit list.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile.StoreFileRows (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PutProjectSettings(const AToken: TFileTxToken; const ASetting: string; const AValues: TArray<string>);
    /// <summary>150 EX3: the project_settings values of one setting, ordered by file, then
    /// ordinal.</summary>
    /// <param name="ASetting">The setting name, e.g. 'DCC_Namespace'.</param>
    /// <param name="AFileId">files.id of the .dpr / .dpk; 0 = every project file of the DB
    /// (a project DB holds one).</param>
    /// <returns>Empty when the table is absent, the project has no .dproj or names no value.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.DprojFactsChanged (DRagLint.Core.Indexer.pas), DRagLint.Index.CallResolver.TCallResolver.ProjectNamespaces (DRagLint.Index.CallResolver.pas), DRagLint.Project.CondSelect.ProgramView (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetProjectSettings(const ASetting: string; AFileId: Int64 = 0): TArray<string>;
    /// <summary>Rows whose destination is AT one site (an 'arg' / 'write' call or
    /// member-write ref position, or a field/global/result/outparam write site).</summary>
    /// <param name="AFileId">files.id of the site.</param>
    /// <param name="ALine">dst_line (refs.start_line of the site).</param>
    /// <param name="ACol">dst_col (refs.start_col of the site).</param>
    /// <param name="ADstKind">A DF_DST_* constant, or '' for every kind.</param>
    /// <returns>Matching rows ordered by (dst_index, src_kind, src_line, src_col); empty
    /// when none or when the table is absent.</returns>
    function GetDataFlowsAt(AFileId: Int64; ALine, ACol: Integer; const ADstKind: string): TArray<TDataFlowRow>;
    /// <summary>Rows of ONE routine with one destination kind -- the routine's
    /// summary ('result', 'outparam', 'field', 'global' rows).</summary>
    /// <param name="ASymbolId">symbols.id of the routine.</param>
    /// <param name="ADstKind">A DF_DST_* constant, or '' for every kind.</param>
    /// <returns>Rows ordered by (dst_kind, dst_index, dst_line, dst_col); empty when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.SelfCheckRoutineReaders (DRagLint.Core.Indexer.pas), DRagLint.Lint.TaintRules.TTaintWalker.RowsOfUncached (DRagLint.Lint.TaintRules.pas), DRagLint.V156.TAINTEXC.TExcRun.RowsOf (DRagLint.V156.TAINTEXC.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetDataFlowsOf(ASymbolId: Int64; const ADstKind: string): TArray<TDataFlowRow>;
    /// <summary>Every row writing field AName in a routine owned by one of AOwnerIds
    /// (the caller passes the class, its ancestors and descendants): dst_kind='field',
    /// plus dst_kind='write' with an empty dst_receiver -- a bare write of a field the
    /// owner inherits, which the extractor emits by name.</summary>
    /// <param name="AOwnerIds">data_flows.owner_id values to match; empty returns nothing.</param>
    /// <param name="AName">Field name, compared case-insensitively against dst_name.</param>
    /// <returns>Rows ordered by (file_id, dst_line, dst_col).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.TaintRules.TTaintWalker.FieldWritersOf (DRagLint.Lint.TaintRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetFieldWriters(const AOwnerIds: TArray<Int64>; const AName: string): TArray<TDataFlowRow>;
    /// <summary>Every dst_kind='global' row writing unit variable AName.</summary>
    /// <param name="AName">Variable name, compared case-insensitively against dst_name.</param>
    /// <param name="AFileId">Restrict to rows of this files.id; 0 (or less) = every file.</param>
    /// <returns>Rows ordered by (file_id, dst_line, dst_col).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.TaintRules.TTaintWalker.GlobalWritersOf (DRagLint.Lint.TaintRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetGlobalWriters(const AName: string; AFileId: Int64): TArray<TDataFlowRow>;
    /// <summary>True when at least one routine with a body has no purity
    /// verdict yet (effect_free IS NULL) -- the gate that makes the `purity`
    /// stage run after a per-file reindex even when the calls stage was
    /// skipped. False on a DB with no routines.</summary>
    /// <returns>True when a symbol_facts row has
    /// effect_free IS NULL, and True when the DB has no effect_* columns yet
    /// (pre-purity index: a writable open migrates them in first).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function PurityNeedsRun: Boolean;
    /// <summary>INCR18 step 4: what the call-target passes of THIS store
    /// instance can have moved since its last PutEffectFacts.</summary>
    /// <param name="AScope">Receives the accumulated scope; empty when the
    /// result is False.</param>
    /// <returns>True only when at least one call-target pass finished on this
    /// instance since the last PutEffectFacts, every one of them ran SCOPED,
    /// and no file was written or removed after the last of them. False means
    /// "anything may have moved": the purity stage then re-derives every
    /// routine.</returns>
    /// <remarks>
    /// Reads no table: the passes collect the scope as they commit.
    /// Same thread as the writer.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LastCallsScope(out AScope: TCallsScope): Boolean;
    /// <summary>INCR18 step 4: the routines that hold a call_edges row whose
    /// target is ATargetId.</summary>
    /// <param name="ATargetId">symbols.id of the called routine.</param>
    /// <returns>Distinct refs.enclosing_symbol_id values; empty when nothing
    /// calls it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.Checkpoint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallerRoutinesOf(ATargetId: Int64): TArray<Int64>;
    /// <summary>INCR18 step 4: the whole reverse call graph, CallerRoutinesOf's
    /// predicate for every target at once.</summary>
    /// <returns>Distinct (caller routine, target) pairs.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.DetermineScope (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DumpCallerTargets: TArray<TCallerTarget>;
    /// <summary>INCR18 step 4: DumpAllCallEdges restricted to the refs of the
    /// given files.</summary>
    /// <param name="AFileIds">files.id values; an empty list returns nothing.</param>
    /// <returns>The call_edges rows whose ref lives in one of the files.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LoadBindings (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DumpCallEdgesInFiles(const AFileIds: TArray<Int64>): TArray<TCallEdge>;
    /// <summary>INCR18 step 4: DumpAllMemberAccesses restricted to the refs of
    /// the given files.</summary>
    /// <param name="AFileIds">files.id values; an empty list returns nothing.</param>
    /// <returns>The member_accesses rows whose ref lives in one of the files.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LoadBindings (DRagLint.Analysis.PurityStage.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DumpMemberAccessesInFiles(const AFileIds: TArray<Int64>): TArray<TCallEdge>;
    /// <summary>INCR18: the compile-closure scans an earlier index run stored
    /// (table closure_cache) and the fingerprint they were stored under.</summary>
    /// <param name="AFingerprint">Receives schema_meta closure_cache_fp, '' when
    /// nothing was stored.</param>
    /// <returns>Every stored row that carries its include dependencies; none on
    /// a database without the table. A cache, not index data: only the closure
    /// walk reads it, and it validates each row before use.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LoadClosureCache(out AFingerprint: string): TArray<TClosureCacheRow>;
    /// <summary>INCR18: stores closure scans under AFingerprint, one row per
    /// path (a row with Cacheable = False deletes the stored row of its path).</summary>
    /// <param name="AFingerprint">The walk's scan fingerprint; when it differs
    /// from the stored one every stored row is deleted first.</param>
    /// <param name="ARows">The scans the walk computed; nothing is written when
    /// the list is empty and the fingerprint is unchanged.</param>
    /// <remarks>
    /// One transaction. A no-op on a read-only store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveClosureCache(const AFingerprint: string; const ARows: TArray<TClosureCacheRow>);
    /// <summary>Concept-search stage (XERJ item 5): brings the derived
    /// symbol_search table (and, through its triggers, symbol_search_fts) in
    /// line with symbols. Deletes rows whose symbol is gone, then inserts one
    /// row per searchable symbol (kinds in CONCEPT_SEARCH_KINDS) that has none:
    /// tokens = SplitIdentifierWords(name) + parent name split + lower(name),
    /// summary/remarks = symbol_docs, else the tag-stripped doc-comment
    /// literal.</summary>
    /// <returns>Rows inserted (0 on an up-to-date table, and 0 when the
    /// sqlite3.dll has no FTS5 -- the table is then never created).</returns>
    /// <remarks>
    /// Derived data only: never touches symbols, refs or any
    /// extracted row, so it costs no re-parse and no SCHEMA_VERSION bump.
    /// One transaction: a reader keeps the state from before the stage until the
    /// commit, and a killed run leaves it, so the next run fills again.
    /// Idempotent. A re-indexed file deletes its symbols, whose rows cascade out of
    /// symbol_search, so the NOT-EXISTS fill keeps incremental runs consistent.
    /// When many rows are missing the triggers are dropped, the rows written and
    /// symbol_search_fts rebuilt in one pass, then the triggers restored.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.Checkpoint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BuildSymbolSearch: Integer;
    /// <summary>True when SearchConcept can answer: FTS5 is available, the
    /// symbol_search_fts table exists, and symbol_search is non-empty or the
    /// DB has no searchable symbol.</summary>
    /// <returns>False on a DB indexed before concept search existed (the
    /// next `index` run backfills it, no re-parse).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryConcept (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.ConceptRepo.TConceptRun.LibraryHits (DRagLint.Query.ConceptRepo.pas), DRagLint.Query.ConceptRepo.TConceptRun.Run (DRagLint.Query.ConceptRepo.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ConceptSearchReady: Boolean;
    /// <summary>Ranked natural-language search over identifier words and
    /// doc prose (query --concept).</summary>
    /// <param name="AWords">Free text; each word is split like an identifier
    /// (so "ApplyDelta" and "apply delta" are the same query), lower-cased,
    /// stop words dropped, and FTS-quoted (no MATCH syntax leaks through).</param>
    /// <param name="ALimit">Maximum rows returned; values &lt; 1 mean 20.</param>
    /// <param name="AKinds">Comma-separated symbols.kind filter; '' = all
    /// searchable kinds.</param>
    /// <returns>AND-pass hits (every term matched) by score, then OR-pass
    /// hits not already returned, by score; empty when nothing matches or
    /// ConceptSearchReady is False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.QueryVerbs.DoQueryConcept (DRagLint.CLI.QueryVerbs.pas), DRagLint.Query.ConceptRepo.TConceptRun.SymbolHits (DRagLint.Query.ConceptRepo.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SearchConcept(const AWords: string; ALimit: Integer; const AKinds: string = ''): TArray<TConceptHit>;
    /// <summary>Every symbol_facts row, Present = True on each. Bulk read for
    /// the purity stage (one query instead of one per routine).</summary>
    /// <returns>All rows; EffectFree is -1 where the column is NULL or ABSENT (pre-purity DB).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.Load (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.EffectRules.PurityAllFacts (DRagLint.Lint.EffectRules.pas), DRagLint.V152.APP2.Support.CollectSeeds (DRagLint.V152.APP2.Support.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function GetAllSymbolFacts: TArray<TSymbolFacts>;
    /// <summary>Every symbol that owns a symbol_facts row (a body of one line has body_loc 0) --
    /// the population the purity stage judges.</summary>
    /// <returns>The symbols, ordered by file then id.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.Load (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.EffectRules.PurityRoutines (DRagLint.Lint.EffectRules.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSymbolsWithFacts: TArray<TSymbol>;
    /// <summary>Every member_accesses row as a TCallEdge: RefId, TargetSymbolId
    /// = member_symbol_id, MemberMode, AccessorSymbolId, AccessorKind. Empty
    /// when the DB has no member_accesses table (pre-1.3.0 resolve).</summary>
    /// <returns>One edge per row; nil when the table is absent.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.PurityStage.TPurityRun.LoadBindings (DRagLint.Analysis.PurityStage.pas), DRagLint.Lint.TaintRules.TTaintWalker.MemberOf (DRagLint.Lint.TaintRules.pas), DRagLint.Report.CycleHubSurface.THubSurfacePlanner.VarArgSites (DRagLint.Report.CycleHubSurface.pas), DRagLint.Report.CyclePlan.TCyclePlanner.MemberAccessOf (DRagLint.Report.CyclePlan.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DumpAllMemberAccesses: TArray<TCallEdge>;
    /// <summary>This store's flow-oracle memo, created with the store and
    /// living exactly as long as it. Never nil.</summary>
    /// <returns>The store's own TFlowOracleCache; the store owns it and the
    /// caller must NOT free it.</returns>
    /// <remarks>
    /// C1b. The cache is cleared by the store itself when a pass
    /// invalidates the tables the answers derive from -- callers neither clear
    /// it nor reason about its lifetime. See TFlowOracleCache.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Diagnostics.FlowChecks.IsRecordType (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.MakeStoreParamMode (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.ManagedMemo (DRagLint.Diagnostics.FlowChecks.pas), DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check (DRagLint.Diagnostics.FlowChecks.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginAncestorBulk"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BuildSymbolSearch"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallEdgesNeedRebuild"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CallerRoutinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FlowOracles: TFlowOracleCache;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.SurfaceAdapters.pas), [drag-lint]declaration (DRagLint.Convert.UsesReconcile.pas), [drag-lint]declaration (DRagLint.Core.Indexer.pas) ?, [drag-lint]declaration (DRagLint.Core.Interfaces.pas), [drag-lint]declaration (DRagLint.Parser.Delphi13.pas), [drag-lint]declaration (DRagLint.Parser.DFM.pas), [drag-lint]declaration (DRagLint.Parser.Markdown.pas) ?, [drag-lint]declaration (DRagLint.Parser.Sql.pas), [drag-lint]declaration (DRagLint.Parser.TextDoc.pas) ?, [drag-lint]DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas), [drag-lint]DRagLint.Analysis.SurfaceAdapters.FingerprintOfParse (DRagLint.Analysis.SurfaceAdapters.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.ReindexText (DRagLint.Convert.UsesReconcile.pas) ?, [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.CollectNames (DRagLint.Convert.UsesReconcile.pas),
  /// [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.DecideWatch (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.Degrade (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Convert.UsesReconcile.TReconciler.Reconcile (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Core.Indexer.IncVariantEnclosingMaps (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.MergeIncVariantFacts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.MergeIncVariantParses (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.MergeIncVariantV163Facts (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.ParseIncVariants (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.Core.Indexer.ParseInHost (DRagLint.Core.Indexer.pas) ?, [drag-lint]DRagLint.FieldRepo.DfmRead.LoadRows (DRagLint.FieldRepo.DfmRead.pas) ?, [drag-lint]DRagLint.Format.Yadf.TYadfFormatter.SymbolFingerprint (DRagLint.Format.Yadf.pas),
  /// [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/5 (DRagLint.Index.IncludeUses.pas) ?, [drag-lint]DRagLint.Parser.Delphi13.TDelphi13Parser.Parse (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.Delphi13.TDelphi13Parser.ParseAsInclude (DRagLint.Parser.Delphi13.pas), [drag-lint]DRagLint.Parser.DFM.TDFMParser.Parse (DRagLint.Parser.DFM.pas), [drag-lint]DRagLint.Parser.Markdown.TMarkdownParser.Parse (DRagLint.Parser.Markdown.pas), [drag-lint]DRagLint.Parser.Sql.TFirebirdSqlParser.Parse (DRagLint.Parser.Sql.pas), [drag-lint]DRagLint.Parser.TextDoc.TTextDocParser.Parse (DRagLint.Parser.TextDoc.pas), [drag-lint]DRagLint.Query.Flow.Forms.ReadForm (DRagLint.Query.Flow.Forms.pas) ?, [drag-lint]DRagLint.V154.SCHEMA.Support.ReadForm (DRagLint.V154.SCHEMA.Support.pas) ?, [drag-lint]DRagLint.V154.SqlText.ReadDfm (DRagLint.V154.SqlText.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.Analysis.SurfaceAdapters, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Convert.UsesReconcile, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Core.Interfaces, [drag-lint]DRagLint.FieldRepo.DfmRead, [drag-lint]DRagLint.Format.Yadf, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Parser.Delphi13, [drag-lint]DRagLint.Parser.DFM, [drag-lint]DRagLint.Parser.Markdown, [drag-lint]DRagLint.Parser.Sql, [drag-lint]DRagLint.Parser.TextDoc, [drag-lint]DRagLint.Query.Flow.Forms, [drag-lint]DRagLint.V154.SCHEMA.Support, [drag-lint]DRagLint.V154.SqlText</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TParseResult = record
    Symbols    : TArray<TSymbol>   ;
    References : TArray<TReference>;
    Chunks     : TArray<TChunk>    ;
    Diagnostics: TArray<string>    ;
    // v0.40.4: uses-clause entries captured per file. Section disambiguates
    // interface vs implementation vs program/package; FileId is filled by
    // the indexer post-parse from the files table.
    UsesEntries: TArray<TUnitUse>     ;
    DiBindings : TArray<TDiBindingRow>; // v8: Spring4D DI registrations
    Literals   : TArray<TStringLiteral>; // v10: indexed string content (text search)
    // N-06: 1-based line of the unit's `implementation` keyword; 0 for a
    // program / package / library or a unit without one. Lets the indexer give a
    // {$I} uses clause the host section its directive sits in.
    ImplementationLine: Integer;
    // 2.11: the parse stored usage references too (files.deep); Delphi parser only.
    Deep: Boolean;
    // 149 EX2 (schema v24): file facts. DfmObjects is filled by the DFM parser;
    // Includes and PpRegions by the indexer from the preprocess report (a
    // parser never sees an include). All three go to ISymbolStore.PutFileFacts.
    DfmObjects: TArray<TDfmObjectRow> ;
    Includes  : TArray<TFileIncludeRow>;
    PpRegions : TArray<TPpRegionRow>  ;
    // 150 PP: the file's define / undef / test / include directives (pp_directives).
    PpDirectives: TArray<TPpDirectiveRow>;
    // 150 Y2: the .dfm navigation tree (dfm_nav_nodes / dfm_nav_props), DFM parser only.
    DfmNavNodes: TArray<TDfmNavNodeRow>;
    DfmNavProps: TArray<TDfmNavPropRow>;
    // 151 ST: dfm_properties / comment_facts rows, filled by the indexer from the
    // producers DRagLint.Parser.DFMProps / DRagLint.Index.CommentFacts.
    DfmProperties: TArray<TDfmPropertyRow>;
    CommentFacts : TArray<TCommentFactRow>;
    // 1.52 EXTINC (B9i, schema 27): filled by the indexer when an include is parsed in more than
    // one define context; parallel to Symbols / References, 0 = in every context, k = context k
    // only. nil (every parser, every other file) = all 0.
    SymIncVariants: TArray<Integer>;
    RefIncVariants: TArray<Integer>;
    // 1.52 BK-EXTRA (B09): custom attributes and the symbol each decorates (attributes table),
    // Delphi parser only; written by ISymbolStore.PutFileFacts.
    Attributes: TArray<TAttributeRow>;
    // 1.56 (lane EXT-S): B1 noreturn / B2 variant part / B8 parameter mode, Delphi parser only
    // (lane EXT-A1); SymbolIdx indexes Symbols. Written by ISymbolStore.PutExtFacts.
    SymbolExtras: TArray<TSymbolExtraRow>;
    // 1.56 (SPEC-SEARCH C-1): "this literal is argument k of that call", Delphi parser only.
    // The indexer resolves SymbolId (enclosing routine) and hands the rows to PutExtFacts.
    CallLiteralArgs: TArray<TCallLiteralArgRow>;
    // 1.63 X6-2 (EXT163-FACTS): string_exprs parts, Delphi parser only; Ordinal / PartIndex set by
    // the parser, SymbolId resolved by the indexer (enclosing routine by line).
    StringExprs: TArray<TStringExprPartRow>;
    // 1.63 X6-3: member_string_writes rows; SymbolId resolved by the indexer like StringExprs.
    MemberStringWrites: TArray<TMemberStringWriteRow>;
    // 1.63 X6-5: call_arg_counts rows, one per 'call' ref whose argument list the parser saw.
    CallArgCounts: TArray<TCallArgCountRow>;
    // 2.8: value_uses rows, one per name that is passed on, stored or tested; a deep scan of Delphi source only.
    ValueUses: TArray<TValueUseRow>;
    // 1.71: the syntax tree the rows were read from, Delphi parser only (query it for ISourceTree,
    // DRagLint.Parser.Delphi13); nil from every other parser. Freed with the last reference, so a
    // holder that is done with it sets this to nil. The merge of an include's contexts keeps the first one.
    SourceTree: IInterface;
  end;

  /// <summary>1.56 B5 (lane EXT-C2): computes every indirect-call edge of the index after the calls
  /// and dispatch passes have written their rows.</summary>
  /// <param name="AStore">The project store (writable).</param>
  /// <param name="AExtraStores">The library stores of the run; may be nil.</param>
  /// <returns>Every edge; the caller replaces indirect_edges with them.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges (DRagLint.Core.Interfaces.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndirectEdgesHook = function(const AStore: ISymbolStore;
    const AExtraStores: TArray<ISymbolStore>): TArray<TIndirectEdgeRow>;

  /// <summary>1.56 CONCEPT: refreshes the copy of the project's field repository (repo_copy,
  /// concept_*) at the end of an `index --project` run and prints its own `repository: ..` line.</summary>
  /// <param name="AStore">The project store (writable).</param>
  /// <param name="AProjectFile">Full path of the .dproj the run was started with.</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Core.Interfaces.pas), DRagLint.Core.Interfaces.TIndexPassHooks.RegisterRepoCopy (DRagLint.Core.Interfaces.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoCopyHook = procedure(const AStore: ISymbolStore; const AProjectFile: string);

  /// <summary>1.56 (lane EXT-S): the two whole-index pass hooks of the 1.56 bump. The unit that
  /// owns a pass registers it from its `initialization`; the store / the index verb call it through
  /// here, so neither names the pass unit.</summary>
  /// <remarks>
  /// Not thread-safe: register during unit initialization only. One hook per pass; a
  /// second registration replaces the first. The per-routine extraction hooks are on TIndexer
  /// (RegisterRoutineFactsHook), because they take syntax-tree nodes.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Index.IndirectCalls.initialization (DRagLint.Index.IndirectCalls.pas), DRagLint.Index.RepoCopy.initialization (DRagLint.Index.RepoCopy.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Core.Indexer, DRagLint.Index.IndirectCalls, DRagLint.Index.RepoCopy, DRagLint.Storage.SQLite</para>
  /// <para>Directives: sealed</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexPassHooks = class sealed
  strict private
    class var FIndirectEdges: TIndirectEdgesHook;
    class var FRepoCopy     : TRepoCopyHook;
  public
    /// <summary>Installs the indirect-edges pass (DRagLint.Index.IndirectCalls).</summary>
    /// <param name="AHook">The pass; nil removes it.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), DRagLint.Index.IndirectCalls.initialization (DRagLint.Index.IndirectCalls.pas)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.CollectIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.IndirectEdgesRegistered"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterRepoCopy"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RunRepoCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure RegisterIndirectEdges(AHook: TIndirectEdgesHook); static;
    /// <summary>Installs the repository-copy step (DRagLint.Index.RepoCopy).</summary>
    /// <param name="AHook">The step; nil removes it.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.RepoCopy.initialization (DRagLint.Index.RepoCopy.pas)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.CollectIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.IndirectEdgesRegistered"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RunRepoCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure RegisterRepoCopy(AHook: TRepoCopyHook); static;
    /// <summary>True when an indirect-edges pass is installed.</summary>
    /// <returns>False until RegisterIndirectEdges was called with a non-nil hook.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Returns: Assigned(FIndirectEdges)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.CollectIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterRepoCopy"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RunRepoCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IndirectEdgesRegistered: Boolean; static;
    /// <summary>Runs the installed indirect-edges pass.</summary>
    /// <param name="AStore">The project store.</param>
    /// <param name="AExtraStores">The library stores of the run; may be nil.</param>
    /// <returns>The pass's rows; nil when none is installed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.ResolveDispatch (DRagLint.Storage.SQLite.pas)</para>
    /// <para>Calls: FIndirectEdges</para>
    /// <para>Returns: if Assigned(FIndirectEdges) then FIndirectEdges(AStore, AExtraStores)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.IndirectEdgesRegistered"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterRepoCopy"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RunRepoCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CollectIndirectEdges(const AStore: ISymbolStore;
      const AExtraStores: TArray<ISymbolStore>): TArray<TIndirectEdgeRow>; static;
    /// <summary>Runs the installed repository-copy step.</summary>
    /// <param name="AStore">The project store.</param>
    /// <param name="AProjectFile">Full path of the .dproj.</param>
    /// <returns>False when no step is installed (nothing was done).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <para>Calls: FRepoCopy</para>
    /// <para>Returns: Assigned(FRepoCopy)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.CollectIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.IndirectEdgesRegistered"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterIndirectEdges"/>
    /// <seealso cref="DRagLint.Core.Interfaces.TIndexPassHooks.RegisterRepoCopy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RunRepoCopy(const AStore: ISymbolStore; const AProjectFile: string): Boolean; static;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Analysis.LintTree.pas), [drag-lint]declaration (DRagLint.Core.Indexer.pas), [drag-lint]declaration (DRagLint.Index.IncludeUses.pas), [drag-lint]declaration (DRagLint.Parser.Delphi13.pas), [drag-lint]declaration (DRagLint.Parser.DFM.pas), [drag-lint]declaration (DRagLint.Parser.Markdown.pas), [drag-lint]declaration (DRagLint.Parser.Sql.pas), [drag-lint]declaration (DRagLint.Parser.TextDoc.pas), [drag-lint]DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas), [drag-lint]DRagLint.Charts.FieldEvents.CallsOfEventCode (DRagLint.Charts.FieldEvents.pas), [drag-lint]DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLintTree (DRagLint.CLI.OtherVerbs.pas),
  /// [drag-lint]DRagLint.Convert.UsesReconcile.ReindexText (DRagLint.Convert.UsesReconcile.pas), [drag-lint]DRagLint.Core.Indexer.ParseIncVariants (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.ParseInHost (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.AdmitFile (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.Create/2 (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.Create/3 (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Core.Indexer.TIndexer.ParserFor (DRagLint.Core.Indexer.pas), [drag-lint]DRagLint.Format.Yadf.TYadfFormatter.SymbolFingerprint (DRagLint.Format.Yadf.pas), [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/4 (DRagLint.Index.IncludeUses.pas), [drag-lint]DRagLint.Index.IncludeUses.ExtractIncludeUses/5 (DRagLint.Index.IncludeUses.pas), [drag-lint]DRagLint.Query.Flow.Forms.ReadForm (DRagLint.Query.Flow.Forms.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.Analysis.LintTree, [drag-lint]DRagLint.Charts.FieldEvents, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Convert.UsesReconcile, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Format.Yadf, [drag-lint]DRagLint.Index.IncludeUses, [drag-lint]DRagLint.Parser.Delphi13, [drag-lint]DRagLint.Parser.DFM, [drag-lint]DRagLint.Parser.Markdown, [drag-lint]DRagLint.Parser.Sql, [drag-lint]DRagLint.Parser.TextDoc, [drag-lint]DRagLint.Query.Flow.Forms</para>
  /// <para>Used in classes: TDFMParser, TFirebirdSqlParser</para>
  /// <para>Implemented by: TDelphi13Parser, TDFMParser, TFirebirdSqlParser, TMarkdownParser, TTextDocParser</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IParser = interface
    ['{8C45D5A2-1B6E-4C2D-A3E8-9F0E7B41E612}']
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.StoreFile (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.FileExtensions"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.Parse"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LanguageName: string                                               ;
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TIndexer.ParserFor (DRagLint.Core.Indexer.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.LanguageName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.Parse"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileExtensions: TArray<string>                                     ;
    /// <param name="ASource"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TParseResult</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.LintTree.RunLintTree (DRagLint.Analysis.LintTree.pas), DRagLint.Charts.FieldEvents.CallsOfEventCode (DRagLint.Charts.FieldEvents.pas), DRagLint.CLI.OtherVerbs.DoDumpParseUses (DRagLint.CLI.OtherVerbs.pas), DRagLint.Convert.UsesReconcile.ReindexText (DRagLint.Convert.UsesReconcile.pas), DRagLint.Core.Indexer.ParseInHost (DRagLint.Core.Indexer.pas) (+3 more)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.FileExtensions"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IParser.LanguageName"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Parse(const ASource: TBytes; const AFilePath: string): TParseResult;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.IndexRun.pas), [drag-lint]declaration (DRagLint.CLI.IndexRunMark.pas), [drag-lint]declaration (DRagLint.Core.Indexer.pas), [drag-lint]declaration (DRagLint.Project.CondSelect.pas), [drag-lint]DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ApplyIndexerFingerprint (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DrainTolerant (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.FolderSectionFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.IndexOneFileTolerant (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ReleaseFailedSection (DRagLint.CLI.IndexRun.pas),
  /// [drag-lint]DRagLint.CLI.IndexRun.RereadEdited (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRunMark.BeginIndexRunMark (DRagLint.CLI.IndexRunMark.pas), [drag-lint]DRagLint.CLI.IndexRunMark.BeginSectionRunMark (DRagLint.CLI.IndexRunMark.pas), [drag-lint]DRagLint.CLI.IndexRunMark.BeginTargetRunMark (DRagLint.CLI.IndexRunMark.pas), [drag-lint]DRagLint.CLI.IndexRunMark.SkippedSoFar (DRagLint.CLI.IndexRunMark.pas), [drag-lint]DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.IndexRunMark, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Core.Indexer, [drag-lint]DRagLint.Project.CondSelect</para>
  /// <para>Implemented by: TIndexer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IIndexer = interface
    ['{2D8E7AC5-0F33-4B19-B25A-83C176D8EE7C}']
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ARecursive"><!-- drag-lint:auto type -->Boolean = True</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure IndexFolder(const APath: string; ARecursive: Boolean = True);
    /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.IndexOneFileTolerant (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.OutlineFreshParse (DRagLint.CLI.OtherVerbs.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure IndexFile(const AFilePath: string);
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRunMark.BeginIndexRunMark (DRagLint.CLI.IndexRunMark.pas), DRagLint.CLI.IndexRunMark.SkippedSoFar (DRagLint.CLI.IndexRunMark.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SkippedUpToDate: Integer;
    /// <summary>How many files this indexer got PAST the incremental
    /// up-to-date skip for -- i.e. an upper bound on the files whose rows it may
    /// have rewritten.</summary>
    /// <returns>0 when every walked file was already current, so the database
    /// this indexer writes to is provably unchanged by it.</returns>
    /// <remarks>
    /// Exists so a caller can decide whether the four whole-database
    /// resolve passes (ISymbolStore.ResolveUnitUseTargets / ResolveAncestry /
    /// ResolveHelpers / ResolveCallTargets) are worth running at all. Those
    /// passes are pure functions of the stored corpus, so on an unchanged
    /// corpus they rewrite the identical rows -- and on a multi-gigabyte index
    /// that costs minutes of silent full-table scanning per pass. A
    /// <c>--recompile</c> run where nothing had changed paid all four for
    /// nothing, which is what was mistaken for a livelock across two sessions.
    /// DELIBERATELY AN UPPER BOUND, counted before the parse rather than after
    /// the commit: over-counting wastes a pass, under-counting serves stale
    /// ancestry and call edges. It is NOT the whole precondition -- a caller
    /// that also prunes or evicts rows must include those counts, and a
    /// <c>--rebuild</c> has cleared the corpus before the walk even starts.
    /// CUMULATIVE over the indexer's lifetime, matching VisitedFiles.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ParsedFiles: Integer;
    /// <summary>How many files this indexer FAILED to store: the per-file
    /// emit raised, the file's transaction was rolled back and the error was
    /// written to stderr as <c>ERROR indexing &lt;path&gt;: &lt;class&gt;: &lt;message&gt;</c>.</summary>
    /// <returns>The failure count; 0 on a clean run. CUMULATIVE over the
    /// indexer's lifetime, matching ParsedFiles.</returns>
    /// <remarks>
    /// A failed file keeps whatever rows it had BEFORE the run (or none), so a
    /// query over it answers from an old parse with no stale note. The walk
    /// carries on past it; the CALLER must fail the run: <c>index</c> prints
    /// the count in its <c>Done.</c> line and exits 1, and an <c>index --all</c>
    /// section with a failure is reported in the FAILED sections roll-up.
    /// A parse that raises is NOT counted here -- it propagates out of IndexFile.
    /// Guarded by DLTester DLT.T2f1.IndexFileFailureExit.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FailedFiles: Integer;
    /// <summary>The files this indexer LEFT OUT because they exceed the walk filter's size limit
    /// (<c>--max-file-kb</c>, default 2048 KB).</summary>
    /// <returns>One <c>size_kb|limit_kb|path</c> entry per skipped file, in walk order. CUMULATIVE over the
    /// indexer's lifetime, matching FailedFiles; empty on a run that skipped none.</returns>
    /// <remarks>
    /// GH #26 (1.66): each skip is also a stderr warning. <c>index</c> counts this run's entries in
    /// its <c>Done.</c> line and stores them in schema_meta (OVERSIZE_SKIPPED_META_KEY) so outline, query and
    /// find-callers can say a unit was skipped for size instead of answering as if it did not exist.
    /// A skip is not a failure: the exit code is unchanged. Pinned by DLTester DLT.T4as5.V166Gh26.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OversizeSkipped: TArray<string>;
    /// <summary>How many files, among those this indexer parsed, came back with
    /// ERROR or MISSING nodes in their syntax tree (the parser's <c>parse error [..]</c>
    /// diagnostics). The index is otherwise silent on such files.</summary>
    /// <returns>The cumulative count; 0 when every parsed file was syntactically clean.</returns>
    /// <remarks>
    /// Reported as <c>parse-errors=N</c> on the index summary line. Not a failure: the file's rows were committed.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ParseErrorFiles: Integer;
    /// <summary>Files a folder / library walk classified as non-units this indexer's lifetime: they failed to parse
    /// and are not compilation units (a script sample, a %NAME% template, a unit header without interface, an .inc
    /// fragment; DRagLint.Index.NonUnit).</summary>
    /// <returns>The cumulative count; such a file is NOT also counted in ParseErrorFiles.</returns>
    /// <remarks>Reported as <c>skipped-non-unit=N</c> on the index summary line. The file keeps its files row (an
    /// incremental run skips it) but no symbols, references or facts.</remarks>
    function SkippedNonUnitFiles: Integer;
    /// <summary>2.14: what this indexer could not read, by its reason, since it was created.</summary>
    /// <returns>ParseErrors = ParseErrorFiles; the other counts are files that are no errors, and the units that gave no symbol.</returns>
    /// <remarks>Waits for the files that are still being read.</remarks>
    function LeftOut: TLeftOutCounts;
    /// <summary>2.14: says whether the files read from now on are library files, so that their parse errors are counted as such.</summary>
    /// <param name="AValue">True for a library section and for the copies of library units in a project index.</param>
    procedure SetLibraryFiles(AValue: Boolean);
    /// <summary>2.20: files the folder walks from now on pass over, as if they were not there.</summary>
    /// <param name="AFiles">Full paths as the walk names them (AdmittedFiles).</param>
    /// <remarks>They are not in VisitedFiles, so rows an earlier run stored for them go with the files that left the section.</remarks>
    procedure LeaveOutFiles(const AFiles: TArray<string>);
    /// <summary>Every file this indexer ADMITTED since it was created -- the
    /// walk's in-scope set, in the spelling the walk produced.</summary>
    /// <returns>The admitted paths, in visit order, with duplicates collapsed.</returns>
    /// <remarks>
    /// Feeds ISymbolStore.EvictOutOfScopeFiles for a LIBRARY scan,
    /// where "in scope" is not a list the caller has -- it is whatever survived
    /// the exclude globs, the include-only allow-list, the .gitignore/.hgignore
    /// stack and the built-in directory prunes. Recomputing that outside the
    /// walk would mean a second copy of every one of those rules; asking the
    /// walk what it admitted cannot disagree with itself.
    /// ADMITTED, NOT PARSED. A file skipped by the incremental up-to-date check
    /// is still in scope (that is the whole point of an incremental run), and so
    /// is one skipped by the file-size guard: it is in the project, merely too
    /// big to parse, and evicting it would silently delete a unit's symbols
    /// because the unit grew. A file no PARSER claims is not listed -- it never
    /// had a row to lose.
    /// CUMULATIVE over the indexer's lifetime, so a --watch loop's later ticks
    /// see the union of every tick. That errs toward keeping rows, which is the
    /// safe direction for a deletion predicate.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function VisitedFiles: TArray<string>;
    /// <summary>2.9 W3-3: reads every visited file again whose write time or size is no longer what this run saw. An
    /// edit between the walk and the resolve passes would else leave the file without call edges until the next run.</summary>
    /// <returns>The files read once more, in walk order; empty when nothing was edited.</returns>
    /// <exception cref="EIndexWorkerFailed">Raised as by Drain when a file could not be extracted.</exception>
    /// <remarks>Call it after the walk, inside a file batch, before the first resolve pass. One round: a file edited later
    /// still has its edges withheld, the run and every query name it as changed.</remarks>
    function RereadEditedFiles: TArray<string>;
    /// <summary>2.3 G4LIBDECL: the files a walk of APath WOULD index, without indexing any.</summary>
    /// <param name="APath">The folder to walk.</param>
    /// <param name="ARecursive">Descend into sub folders.</param>
    /// <returns>Every file the walk admits (the walk filter, the exclude roots and the ignore files
    /// applied exactly as IndexFolder applies them), in walk order.</returns>
    /// <remarks>Uses IndexFolder's count-only pass, so the two can never disagree. Stores nothing.</remarks>
    function AdmittedFiles(const APath: string; ARecursive: Boolean): TArray<string>;
    // v0.42: register a directory whose subtree must NOT be scanned (used for
    // cross-dictionary dedup -- e.g. exclude folders already covered by the
    // library or active-project indexes). Repeatable.
    /// <summary><!-- drag-lint:auto sum -->v0.42: register a directory whose subtree must
    /// NOT be scanned (used for cross-dictionary dedup -- e.g. exclude folders already
    /// covered by the library or active-project indexes). Repeatable.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.FolderSectionFiles (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.FailedFiles"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddExcludeRoot(const APath: string);
    /// <summary>INBOX 2.3: bypass the incremental up-to-date skip for this whole
    /// run, re-parsing every walked file even when path+mtime+sha are unchanged.
    /// Set when the caller detects an indexer-fingerprint change (a different
    /// engine build, schema, platform or preprocess profile would extract
    /// different symbols from identical bytes) or when the user passes
    /// --force-reparse.</summary>
    /// <param name="AValue"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.ApplyIndexerFingerprint (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetForceReparse(AValue: Boolean);
    /// <summary>2.4 IDXFLAGS24: makes an explicit --deep / --shallow run re-parse a file whose stored parse
    /// has the other depth, although its bytes and the indexer fingerprint did not change.</summary>
    /// <param name="AOn">True for a run that named its depth (--deep or --shallow); False (the default)
    /// keeps the plain up-to-date skip, so a run that did not name a depth costs nothing extra.</param>
    /// <param name="ADeep">The run's depth: True = deep (usage refs), False = shallow.</param>
    /// <remarks>The depth of a stored parse is read from its refs, as the purity stage reads it: a
    /// .pas/.dpr/.dpk file with a read or member-access ref was parsed deep, one without was parsed
    /// shallow. Nothing is stamped, so no existing database changes fingerprint. Other file types are
    /// never re-parsed for depth. Once, before the walk.</remarks>
    procedure SetDepthCheck(AOn, ADeep: Boolean);
    /// <summary>2.4 IDXFLAGS24: the files of this run whose stored parse had the other depth (each one is
    /// re-parsed, whatever else changed).</summary>
    /// <returns>0 or more; always 0 without SetDepthCheck(True, ..).</returns>
    function DepthReparsed: Integer;
    /// <summary>1.71 PARWALK: extract files on worker threads; admission and every store write stay on
    /// the caller's thread, in walk order, so the rows are those of a one-thread run.</summary>
    /// <param name="AWorkers">Requested threads, capped to the logical processors - 2, in a 32-bit program also to 8; 1 or less = none.</param>
    /// <param name="AQueueMB">Most source megabytes admitted but not stored yet; 0 = 32.</param>
    /// <remarks>Once, before the walk. With workers IndexFile may return before the file is stored: call
    /// Drain before reading the store or ending the file batch.</remarks>
    procedure SetWorkers(AWorkers: Integer; AQueueMB: Integer = 0);
    /// <summary>1.71 PARWALK: stores every file still queued, in walk order; a no-op without workers.</summary>
    procedure Drain;
    /// <summary>1.71 PARWALK: the number of extraction threads in use (1 = none).</summary>
    /// <returns>1 or more.</returns>
    function Workers: Integer;
    /// <summary>Permits PER-FILE RESUME for this run: while AFingerprint is
    /// non-empty, a file already stamped with it may still take the up-to-date
    /// skip even though SetForceReparse(True) was called. '' (the default)
    /// disables resuming.</summary>
    /// <param name="AFingerprint">The engine identity this run parses with --
    /// the same string handed to ISymbolStore.SetIndexerFingerprint.</param>
    /// <remarks>
    /// SET IT ONLY WHEN THE RUN WAS FORCED BECAUSE THE INDEXER
    /// FINGERPRINT CHANGED. SetForceReparse is called for three different
    /// reasons and only that one may resume:
    /// a fingerprint change is resumable, because a file already parsed by THIS
    /// engine is genuinely current; --force-reparse is NOT, because the flag
    /// means "ignore the skip" and honouring a stamp would silently disobey it;
    /// --rebuild is NOT, and is moot anyway since the index is wiped first.
    /// Only the caller can tell the three apart, which is why this is a separate
    /// call rather than something the indexer infers.
    /// Leaving it '' is always SAFE -- it costs a redundant re-parse. Setting it
    /// when the run was forced for either other reason is not.
    /// Not thread-safe; call from the owning thread only.
    /// 1.56: a writable store also builds the additive index idx_refs_file_line here (the call
    /// marks the start of an index run), when it does not exist yet.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.ApplyIndexerFingerprint (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetResumeFingerprint(const AFingerprint: string);
    /// <summary>Apply glob-based file/dir filtering to subsequent IndexFolder
    /// calls. Must be called before the first IndexFolder; has no effect on
    /// IndexFile. SqlOnlyMS defaults to True if never called.</summary>
    /// <param name="AFilter">Filter settings; caller may leave unused fields
    /// at their zero-value defaults.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.FolderSectionFiles (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetWalkFilter(const AFilter: TWalkFilter);
    /// <summary>PP-Task-9: enable/disable the in-process compiler-directive
    /// preprocessor for subsequent IndexFile/IndexFolder calls, and set the
    /// active define profile. When enabled, each file's UTF-8 bytes are passed
    /// through Preprocess(bytes, AProfile) before parsing, so inactive
    /// conditional branches (per config) are blanked and the parser sees only
    /// the live branch. Offsets stay 1:1 (blanking preserves byte length), so
    /// symbol/ref spans map back to the original file with no remapping. A
    /// per-file preprocess exception falls back to the RAW UTF-8 for that file
    /// (logged once). Must be called before the first IndexFile/IndexFolder to
    /// take effect for that run.</summary>
    /// <param name="AEnabled">True enables preprocessing (default indexing
    /// path); False reverts to the prior raw all-branch behaviour.</param>
    /// <param name="AProfile">The active define profile (platform built-ins or
    /// a .dproj-derived config); ignored when AEnabled is False.</param>
    /// <param name="AProfileDigest">1.67 COND-EXT: the digest that names AProfile
    /// (TActiveBuild.Digest of a project build), stored per host file as
    /// file_build.profile_digest; '' (the default) for a built-ins (library /
    /// folder) run.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile; const AProfileDigest: string = '');
    /// <summary>Lane INC: turns on include-context indexing for a PROJECT
    /// run. A host unit's active include sites (nested ones too) are
    /// remembered; when the walk then reaches that .inc it is parsed from the
    /// bytes the preprocessor produced UNDER THE HOST'S live defines at the
    /// directive, not standalone, and it is always re-parsed (its context can
    /// change while its own bytes do not). Each host also records the includes
    /// it took (ISymbolStore.SetFileIncludes), so editing or deleting one
    /// re-parses every includer.</summary>
    /// <param name="AEnabled">True for a project-scoped run with preprocessing
    /// on. False (the default) keeps the standalone .inc parse.</param>
    /// <param name="ASearchPaths">The build's absolute search path; an include
    /// name is tried there after the includer's own folder.</param>
    /// <remarks>
    /// Call before the walk. The walk must reach a host before its
    /// includes (ExpandProjectScope orders .inc files last); an .inc reached
    /// first is parsed standalone. When several hosts include one .inc, the
    /// first host parsed this run supplies its context.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.ApplyInheritedFieldFacts"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetIncludeContext(AEnabled: Boolean; const ASearchPaths: TArray<string>);
    /// <summary>v23 (spec F2): the facts-inherited post-pass. For every routine
    /// this run analysed that HELD unclassified identifiers, resolves the
    /// owning class's transitive ancestors (GetTransitiveAncestors -- which
    /// late-resolves, so it sees what the ancestry stage just wrote), collects
    /// their field children nearest-first, and appends every held name that
    /// matches a field to reads_fields / writes_fields after the own-class
    /// names (F3). Must run AFTER ResolveAncestry. Clears the held list.</summary>
    /// <returns>Number of symbol_facts rows rewritten. 0 on a run that parsed
    /// nothing (F7), and then it prints nothing.</returns>
    /// <remarks>
    /// Reach is the SAME database: a base class in the platform
    /// library is out of reach from a project index (F6). An ancestor gaining
    /// a field does not re-facts descendants in unchanged files on an
    /// incremental run -- the periodic rebuild covers that.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.RunLinkStages (DRagLint.CLI.IndexRun.pas)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AddExcludeRoot"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.AdmittedFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.DepthReparsed"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
    /// <seealso cref="DRagLint.Core.Interfaces.IIndexer.FailedFiles"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ApplyInheritedFieldFacts: Integer;
  end;

  ILinter = interface
    ['{F1C7E8D6-9A24-4F08-B7D2-46AC0E532D89}']
    function Run(const ARuleId: string = ''): TArray<TLintFinding>;
  end;

  IQueryEngine = interface
    ['{4A30E1B9-8F25-46D7-BCE1-2D5B97A4C4E0}']
    function FindCallers  (const ASymbolName: string): TArray<TReference>;
    function FindOverrides(const ASymbolName: string): TArray<TSymbol   >;
    function FindByName(const AName: string; AFuzzy: Boolean = False): TArray<TSymbol>;
  end;

implementation

constructor EFileBatchLost.CreateLost(pLostFiles: Integer);
begin
  inherited CreateFmt('SQLite had ended the open file batch on its own: %d file(s) committed earlier in ' +
                      'that batch were rolled back with it and are not stored (the next index run re-parses them)',
                      [pLostFiles]);
  FLostFiles:= pLostFiles;
end;

class function TWalkFilter.Create: TWalkFilter;
begin
  Result:= Default(TWalkFilter);
  Result.SqlOnlyMS:= True;
  Result.MaxFileKB:= 2048;
end;

{ TIndexPassHooks }

class procedure TIndexPassHooks.RegisterIndirectEdges(AHook: TIndirectEdgesHook);
begin
  FIndirectEdges:= AHook;
end;

class procedure TIndexPassHooks.RegisterRepoCopy(AHook: TRepoCopyHook);
begin
  FRepoCopy:= AHook;
end;

class function TIndexPassHooks.IndirectEdgesRegistered: Boolean;
begin
  Result:= Assigned(FIndirectEdges);
end;

class function TIndexPassHooks.CollectIndirectEdges(const AStore: ISymbolStore;
  const AExtraStores: TArray<ISymbolStore>): TArray<TIndirectEdgeRow>;
begin
  Result:= if Assigned(FIndirectEdges) then FIndirectEdges(AStore, AExtraStores) else nil;
end;

class function TIndexPassHooks.RunRepoCopy(const AStore: ISymbolStore; const AProjectFile: string): Boolean;
begin
  Result:= Assigned(FRepoCopy);
  if Result then FRepoCopy(AStore, AProjectFile);
end;
{ ----- TFlowOracleCache ----- }

constructor TFlowOracleCache.Create;
begin
  inherited Create;
  FOwns   := TDictionary<string, Boolean>.Create;
  FParamMd:= TDictionary<string, Integer>.Create;
  FRecDef := TDictionary<string, Boolean>.Create;
  FRecType:= TDictionary<string, Boolean>.Create;
  FManaged:= TDictionary<string, Boolean>.Create;
end;

destructor TFlowOracleCache.Destroy;
begin
  FOwns.Free;
  FParamMd.Free;
  FRecDef.Free;
  FRecType.Free;
  FManaged.Free;
  inherited Destroy;
end;

procedure TFlowOracleCache.Clear;
begin
  FOwns.Clear;
  FParamMd.Clear;
  FRecDef.Clear;
  FRecType.Clear;
  FManaged.Clear;
end;

end.
