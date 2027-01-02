unit DRagLint.CLI;

interface

/// <summary>Runs the command line and returns the process exit code. A run that
/// would exit 0 exits 3 (one plain sentence on stderr) when its stdout pipe was
/// closed by the reader before the end, even if no write reported the failure;
/// lsp and serve excepted (stdout is their transport).</summary>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: RunCommand(Command); EXIT_FATAL.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, main block (drag-lint.dpr)</para>
/// <para>Calls: DRagLint.CLI.ClosedPipe.EndOnClosedPipe, DRagLint.CLI.ClosedPipe.StdoutReaderGone, DRagLint.CLI.RunAndCleanUp, Flush, System.StrUtils.MatchText</para>
/// <para>Catches: TClosedPipe (swallowed)</para>
/// <seealso cref="DRagLint.CLI.ClosedPipe.EndOnClosedPipe"/>
/// <seealso cref="DRagLint.CLI.ClosedPipe.StdoutReaderGone"/>
/// <seealso cref="DRagLint.CLI.RunAndCleanUp"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Run: Integer;

implementation

uses
  DRagLint.CLI.ClosedPipe, DRagLint.Core.CmdArgs, DRagLint.CLI.JsonGuard   { 2.8 JSON28: under --json stdout is one document },
  DRagLint.CLI.MemoryWatch { 2.16: out of memory never ends with an exit code of an answer },
  DRagLint.CLI.JsonAnswers { 2.8 JSON28: --json aliases },
  DRagLint.CLI.DbArg { 2.8 ASK28: a --db that is not there },
  DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- context_body_token_cap, draglint_description, draglint_extractor_version, draglint_version belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.RenewHint
  , DRagLint.CLI.CodePages { 2.13 }
  , DRagLint.Preprocess.Types { TDefineProfile }
  , DRagLint.CLI.VerbHint
  , DRagLint.Core.DirWalk { TryCreateFolder }
  , DRagLint.Core.FileTime
  , Winapi.Windows
  , DRagLint.CLI.HeapMM { 2.1 PARWALK2: HeapMemoryManagerInstalled for the profile line }
  , DRagLint.Core.CliError  // dl:unit DRagLint.Core.CliError accepted -- cli_err_stale_index, cli_err_unknown_flag, cli_err_unknown_verb belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Query.SyntaxCountVerb { syntax-count verb (GAP-SYNTAXQ, 1.42) }
  , DRagLint.CLI.UsesRecover { uses-recover verb (148 HP): own flags, read-only }
  , DRagLint.CLI.ConfigAnchor
  , DRagLint.CLI.Metrics { v156 W2FRAME: metrics verb (lane MET-1): own flags }
  , DRagLint.CLI.Coverage { v156 G51: import-coverage verb: own flags }
  , DRagLint.CLI.Tests { v210 N20: import-tests and tests verbs: own flags }
  , DRagLint.CLI.CoverageVerb { v210 N24: coverage verb: own flags, read-only }
  , DRagLint.CLI.Sbom { v156 W2FRAME: sbom verb (lane SBOM-1): own flags }
  , DRagLint.CLI.ComponentReport { v311: component-report verb: own flags }
, DRagLint.CLI.FontReport { v270 FONTS27: font-report verb: own flags }
, DRagLint.CLI.ExportTexts { 2.17 TRANSA317: export-texts verb: own flags }
, DRagLint.CLI.ImportTexts { 2.18 TRANSSTEP2: import-texts and check-texts: own flags }
  , DRagLint.CLI.RoutineHistory { v290 HISTORY29: routine-history verb: own flags }
  , DRagLint.CLI.CodeMap { 2.9: codemap verb: own flags }
  , DRagLint.CLI.FormRealign { 2.10 FORM-V14: form-realign verb: own flags }
  , DRagLint.CLI.FormRemoveContainer { 2.13: form-remove-container verb: own flags }
  , DRagLint.CLI.FormColours { 2.11 STYLE311: form-colours verb: own flags }
  , DRagLint.CLI.FormatMethod { 2.12 FMT312: format-method verb: own flags }
  , DRagLint.CLI.UndoChange { 2.12 FMT312: undo-change verb: own flags }
  , DRagLint.CLI.FontReplace { v280 FONTREPL28: font-replace verb: own flags }
  , DRagLint.CLI.FormCheck { v300 FORM-V12: form-check verb: own flags }
  , DRagLint.CLI.MapReport { v169 MAPREPORT (G-49b): map-report verb: own flags }
  , DRagLint.CLI.Site { v160 FRAME: site verb (lane SITE): own flags }
  , DRagLint.CLI.DocCoverage
, DRagLint.CLI.CodeList
  , DRagLint.CLI.Explorer { v200 EXPLFRAME: explorer verb: own flags }
  , DRagLint.CLI.Communities { v210 G01: communities verb + report section }
  , DRagLint.CLI.TeamSite { team-site verb: own flags }
  , DRagLint.CLI.DataModule { v167 DATAMOD-1: datamodule verb (slice D1): own flags }
  , DRagLint.CLI.Data { v167 PIPEMOD-HOST: data verb (plug-in data modules): own flags }
  , DRagLint.CLI.RunOrder { v314 STARTEND314: run-order verb: own flags }
  , DRagLint.CLI.HappensBefore { v156 W2FRAME: happens-before verb (lane HB4): own flags }
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }  // dl:unit DRagLint.Core.OutputEncoding accepted -- the flag name, config key and value list are the CLI surface of that unit; ParseArgs and the config reader use all three
  , System.SysUtils
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.HelpText { WriteVerbReference -- the generated verb reference of --help (featuregen, P7) }
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.Generics.Collections
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , FireDAC.Phys.SQLite
  , FireDAC.Stan.Async
  , FireDAC.Stan.Def
  , FireDAC.Stan.Param
  { v0.42: lets TFDParam.SetAsX inline (was H2443) }
  , FireDAC.DApt
  , TreeSitter
  , DRagLint.Lint.TargetCompiler { --target-compiler: ResolveTargetCompiler, TTargetRuleGate (1.38) }  // dl:unit DRagLint.Lint.TargetCompiler accepted -- target_compiler_auto belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.Config { EUnknownProfile }
  , DRagLint.Project.TargetStudio { GH #13: the library path of the project's Delphi }
  { DRagLint.Core.Model moved to the INTERFACE uses (for DRAGLINT_VERSION); it
    must not be listed twice. }
  , DRagLint.Core.Indexer
  , DRagLint.Storage.SQLite  // dl:unit DRagLint.Storage.SQLite accepted -- casesensitivelookups, gfiletxgate belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Storage.IndexAge { EIndexTooOld: the sentence for an index of an older version }
  , DRagLint.Storage.FileMembership { DbContainsFile: membership probe for resolve-dbs --in; ConnectReadOnly: the raw reader open }  // dl:unit DRagLint.Storage.FileMembership accepted -- gdlonlyedgeshadow belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.ControlChannel // dl:unit DRagLint.Core.ControlChannel accepted -- the wire constants travel with the pipe: the channel behind `stop-now`, and the lsp-only gate
  , DRagLint.Core.StudioEnv { TStudioEnv: the ONLY source of a RAD Studio path }
  , DRagLint.CLI.Bookmarks { bookmarks-strip / bookmarks-restore (E-BOOKMARKS phase 2) }
  , DRagLint.MCP.Server
  , DRagLint.LSP.Server
  , DRagLint.Core.ThreadEnd // ThreadLeftBehind
  , DRagLint.LSP.Proxy // v1.7 Task 1: `lsp --proxy` relay in front of DelphiLSP  // dl:unit DRagLint.LSP.Proxy accepted -- lsp_bits_32, lsp_bits_64, lsp_merge_budget_default_ms belong to the interface of that unit; this unit only reads or sets them there
  , Vcl.Graphics // v0.95 Task 1: clBlack/clRed for DoContrastSelfTest
  , DRagLint.Doc.Facts
  , DRagLint.Doc.Document
  , DRagLint.Doc.SharedFacts { TSharedFacts.ProjectTag / MigrateLegacyPure }
  , DRagLint.Index.PPUnitSource
  , DRagLint.Preprocess.Decls { 2.3 G1UNITSRC: IPPUnitSource, PPUnitSource / PPSetUnitSource (BuildPlanItem) }
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V154.SCHEMA.Support { 2.15: ResetSchemaFacts }
  , DRagLint.V151.DFMA.Support { 1.66 INPROC: ResetDfmaRunCaches }
  , DRagLint.CLI.RuleWatch
  , DRagLint.CLI.WriteFlags { 2.10: IgnoredWriteFlag }
    , DRagLint.Core.RuleFiles { 2.10: UseRulesFolder }
  , DRagLint.CLI.Unreadable { 2.7 LOCK27: a file that cannot be read is named, never silently left out }
  , DRagLint.CLI.StaleReindex { 2.4 STALEREIDX24: lint / lint-all refresh a stale project index first (--no-reindex opts out) }
  , DRagLint.Index.Manifest
  , DRagLint.Index.Plan
  , DRagLint.Preprocess.Profile
  , DRagLint.Report.Overview
  , DRagLint.Refactor.BuildOutputs  // dl:unit DRagLint.Refactor.BuildOutputs accepted -- the switch --build-in-project and its value belong to the unit that decides where a check build writes
  , DRagLint.Report.CyclePlan
  , DRagLint.Charts.AskVerb { RunAskVerbFromCommandLine: the `ask` verb }
  , DRagLint.Ai.Verbs { RunDescribeVerbFromCommandLine / RunAiCredentialVerbFromCommandLine: the `describe` and `ai-credential` verbs }
  , DRagLint.Core.ProtocolReg { RunProtocolVerbFromCommandLine: the `protocol` verb }
  , DRagLint.MCP.ClientConfig { RunMcpConfigVerbFromCommandLine: the `mcp-config` verb }
  , DRagLint.CLI.Common { TArgs + the shared store / lock / database-resolution helpers (v1511 SPLIT) }  // dl:unit DRagLint.CLI.Common accepted -- gdlonlyread belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.Convert { proptree / convert-validate / -reemit / -scaffold / glyph-vacuum verbs (v1511 SPLIT) }
  , DRagLint.CLI.ConvertApply { convert-apply verb (v1511 SPLIT) }
  , DRagLint.CLI.CheckInit { check-init verb (1.52 FRAME; lane HBSKEL) }
  , DRagLint.CLI.VerifyIndex { verify-index verb (1.53.0 LSP1-VERB) }
  , DRagLint.CLI.TypeFacts { typefacts verb (2.2 LSPS01) }
  , DRagLint.CLI.LspStats { lsp-stats verb (2.2 LSPSTATS) }
  , DRagLint.CLI.VerifyEdit { verify-edit verb (1.70 LSPV-4) }
  , DRagLint.CLI.Repo { repo verb family (1.52 FRAME; lane TTE) }
  , DRagLint.CLI.Settings { settings verb (1.53 SETTINGS-CORE) }
  , DRagLint.CLI.Explain { explain verb (1.52 FRAME; lane EXPLAIN) }
  , DRagLint.CLI.RuleScope { rules disable / enable (1.52 FRAME; lane DISRULE) }
  , DRagLint.CLI.Compare { compare verb (v1511 SPLIT) }
  , DRagLint.CLI.MigrateReports { v156 QE-3 } // dl:unit DRagLint.CLI.MigrateReports accepted -- migrate_reports_verb is the verb name the dispatcher routes to that unit
  , DRagLint.CLI.MigrateDbs { migrate-dbs verb + the manifest pair rule (v1511 SPLIT) }
  , DRagLint.CLI.Workspace { workspace / forms-csv / menu-tree / menu-drift verbs (v1511 SPLIT) }
  , DRagLint.CLI.Sql { sql verb (v1511 SPLIT) }
  , DRagLint.CLI.IndexDefines { 2.14: DefineRefusal }
  , DRagLint.CLI.IndexRules { 2.9 QRULE29: rule-check, the rules on the index }
  , DRagLint.CLI.Wiki { wiki verb (v1511 SPLIT) }
  , DRagLint.CLI.StartWatch { 2.9: a wait before the database is open is named and has an end }
  , DRagLint.CLI.IndexRunMark { 2.6: the started-not-finished mark of an index run }
  , DRagLint.CLI.Shutdown { ide-release / shutdown verbs (v1511 SPLIT) }
  , DRagLint.CLI.Schema { schema verb (v1511 SPLIT) }
  , DRagLint.CLI.Export { export / top / import-log / query hints verbs (v1511 SPLIT) }
  , DRagLint.CLI.UsesReport { uses-report / deps-report verbs (v1511 SPLIT) }
  , DRagLint.CLI.Graph { graph / arch-diagram / diff / todos verbs (v1511 SPLIT) }
  , DRagLint.CLI.Hover { hover verb + contrast self-test (v1511 SPLIT) }
  , DRagLint.CLI.CallGraph { call-graph verbs: find-callees / call-path / call-graph / reverse-calltree / butterfly (v1511 SPLIT) }
  , DRagLint.CLI.Flow { flow: what can run after a routine (2.7) }
  , DRagLint.CLI.Wiring { wiring / implementors / impact / surface verbs (v1511 SPLIT) }
  , DRagLint.CLI.GroupQuery { impact --group }
  , DRagLint.Core.EditorArgs { --in from a Tools menu }
  , DRagLint.CLI.Format { purge-locals / format verbs (v1511 SPLIT) }
  , DRagLint.CLI.Support
  , DRagLint.CLI.QueryVerbs
  , DRagLint.CLI.IndexRun  // dl:unit DRagLint.CLI.IndexRun accepted -- grulecachewarm, gstagestallexitmin belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.LintRun  // dl:unit DRagLint.CLI.LintRun accepted -- no_manifest_note_verbs, pr_report_verb, preview_json_verbs, team_export_verb, unknown_arg_prefix belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.UsesVerbs
  , DRagLint.CLI.DocVerbs
  , DRagLint.CLI.OtherVerbs;

type
  /// <summary>One environment variable a drag-lint binary reads: its name and a
  /// one-line purpose for the ENVIRONMENT section of --help (leftovers O3).</summary>
  TEnvVarHelp = record
    Name   : string;
    Purpose: string;
  end; // record

const
  /// <summary>EVERY DRAGLINT_* environment variable read by a binary built from
  /// src\ (engine, LSP / MCP, charts, drag-lint-open.exe), one entry each, sorted.
  /// "test hook" entries exist for guards and are never set in production.</summary>
  /// <remarks>Single source of the ENVIRONMENT section of --help. Pinned by
  /// DLT.T1682.EnvHelpTableRunner (tests\dltester\areas\t1682): every quoted 'DRAGLINT_*' literal
  /// under src\ must be a Name here and --help must print every Name. A new
  /// variable is added HERE in the same change, or that guard fails.</remarks>
  ENV_VARS_HELP: array[0..151] of TEnvVarHelp = (
    (Name: 'DRAGLINT_AI_DESCRIBE';                    Purpose: 'organisation kill switch of the AI chart description layer: 0 disables it whatever the settings say'),
    (Name: 'DRAGLINT_AI_KEY';                         Purpose: 'API key the AI chart description layer falls back on when the credential store has none (CI, headless)'),
    (Name: 'DRAGLINT_BUSY_TIMEOUT_MS';                Purpose: 'writer busy timeout in ms (overrides the built-in default; a non-negative integer)'),
    (Name: 'DRAGLINT_CHARTS_ALLOW_LIVE_DB';           Purpose: 'charts: lets CloneDb accept a non-clone (live) database'),
    (Name: 'DRAGLINT_CHARTS_DIR';                     Purpose: 'charts: folder of the charts scripts'),
    (Name: 'DRAGLINT_CMDHELP_BOX';                    Purpose: 'test hook: 1 = the setup and loader programs show their command help as a message box even when a console output is there'),
    (Name: 'DRAGLINT_COND_SEED';                      Purpose: 'index: 0 switches off the seed cache of the conditional library copies (a new index then parses and resolves every copy itself)'),
    (Name: 'DRAGLINT_CONTEXT_DEFAULTS';               Purpose: 'test hook: path of the central context-defaults file'),
    (Name: 'DRAGLINT_CYCLEFIX_ALL_CHILD';             Purpose: 'test hook (project under TEMP): the exe the cycle-fix --part all children run'),
    (Name: 'DRAGLINT_CYCLEFIX_ALL_PLANT';             Purpose: 'test hook (project under TEMP): a file copied over each --part all child output'),
    (Name: 'DRAGLINT_CYCLEFIX_BREAK';                 Purpose: 'test hook (project under TEMP): 1-4 breaks the cycle-fix plan before staging'),
    (Name: 'DRAGLINT_CYCLEFIX_BUILD_TIMEOUT_MS';      Purpose: 'test hook: compile-gate build timeout in ms'),
    (Name: 'DRAGLINT_CYCLEFIX_KEEP_SCRATCH';          Purpose: '1 keeps the cycle-fix default scratch folder'),
    (Name: 'DRAGLINT_CYCLEFIX_REINDEXED';             Purpose: 'internal: set for the one cycle-fix re-run after its pre-plan re-index'),
    (Name: 'DRAGLINT_CYCLEFIX_REPAIR_PROBE';          Purpose: 'test hook: cycle-fix repair-probe spec (|-separated)'),
    (Name: 'DRAGLINT_CYCLEFIX_TEST_TAMPER';           Purpose: 'test hook: cycle-fix tampers with a staged file (|-separated spec)'),
    (Name: 'DRAGLINT_CYCLES_PP';                     Purpose: 'cycles: scan = brace scan instead of the stored pp_regions; when set, stderr names the path taken'),
    (Name: 'DRAGLINT_CYCLE_TIMING';                   Purpose: 'cycles: per-stage timings on stderr'),
    (Name: 'DRAGLINT_DEBUG';                          Purpose: 'extra diagnostics on stderr'),
    (Name: 'DRAGLINT_DOC_SELFTEST_DAMAGE';            Purpose: 'test hook: 1 appends one synthetic code-deleting doc edit'),
    (Name: 'DRAGLINT_DOT';                            Purpose: 'charts: path of dot.exe (first step of the dot lookup)'),
    (Name: 'DRAGLINT_EXCLUDE_ROOTS';                  Purpose: 'extra ;-separated search roots the compile-in-context path skips (like cloud-backed roots)'),
    (Name: 'DRAGLINT_EXE';                            Purpose: 'the engine exe featuregen and the test runners use instead of their default (a git worktree must name one)'),
    (Name: 'DRAGLINT_FIXDOC_TRACE';                   Purpose: 'traces doc-drift fix edits on stderr'),
    (Name: 'DRAGLINT_FONT_AS';                        Purpose: 'visual rules: fonts that stand in for others, Old=New, several with ; between them; beats the option font_as and is what form-check --font-as sets'),
    (Name: 'DRAGLINT_FORIN_INTRINSIC_OFF';            Purpose: 'test hook: 1 = index binds no for-in over an array / string / set to System.@intrinsic.ForIn.* (positive control)'),
    (Name: 'DRAGLINT_FRESH_MB_PER_JOB';               Purpose: 'library fresh: free-memory budget per parallel job in MB (default 3072; a value below 1 uses the default)'),
    (Name: 'DRAGLINT_FULLRULES_CHILD_EXE';            Purpose: 'test hook: the LSP full-rules child exe'),
    (Name: 'DRAGLINT_GATE_CACHE_DIR';                 Purpose: 'compile gate: folder that holds the cached clean-build baselines'),
    (Name: 'DRAGLINT_GATE_NO_BASELINE_CACHE';         Purpose: 'compile gate: 1 = no baseline cache (every gate run builds its own baseline)'),
    (Name: 'DRAGLINT_GATE_TEST_BREAK';                Purpose: 'test hook: breaks the compile gate'),
    (Name: 'DRAGLINT_GHOST_DFM';                      Purpose: 'IDE plugin: 1 = overlay an unsaved form designer into the module index (off by default; a failure falls back to the .pas-only overlay)'),
    (Name: 'DRAGLINT_HOVER_SETBY_MAX_ROUTINES';        Purpose: 'hover Set by: routine (CFG) budget, a whole number >= 1 (overrides the built-in HOVER_SETBY_MAX_ROUTINES)'),
    (Name: 'DRAGLINT_HOVER_SETBY_MAX_SECONDS';         Purpose: 'hover Set by: wall-clock cap in seconds, a number > 0 (overrides the built-in HOVER_SETBY_MAX_SECONDS)'),
    (Name: 'DRAGLINT_HOVER_TIMING';                    Purpose: 'LSP: 1 writes one ''hover-timing <section> <ms>'' line per hover section to stderr'),
    (Name: 'DRAGLINT_INDEX_ALL_CHILD';                Purpose: 'internal: index --all sets it to 1 for its child runs; a child leaves the shared-database clear and the closing steps to the parent'),
    (Name: 'DRAGLINT_INDEX_TEST_FAIL_FILE';           Purpose: 'test hook: index fails on the named file'),
    (Name: 'DRAGLINT_INDEX_TEST_WORKER_FAIL';         Purpose: 'test hook: an index extraction worker fails on the file with this leaf name'),
    (Name: 'DRAGLINT_INDEX_TEST_WORKER_JITTER';       Purpose: 'test hook: index extraction workers wait up to this many ms per file (0 = off), so they finish out of walk order'),
    (Name: 'DRAGLINT_INDEX_WORKERS';                  Purpose: 'index: number of extraction workers (as --workers N; capped to the logical processors - 2 and to what the free memory carries; 1 or unset = no workers); the resolve pass stays on one thread'),
    (Name: 'DRAGLINT_INDIRECT_LOG';                   Purpose: 'index: 1 prints the indirect-call edges counters line to stdout'),
    (Name: 'DRAGLINT_LAYOUT';                         Purpose: 'installed-layout switch: unset or v2 = layout v2 (the default since 2.1: manifest in %APPDATA%\drag-lint, logs and library in %LOCALAPPDATA%\drag-lint); v1 or any other value = the flat layout beside the exe'),
    (Name: 'DRAGLINT_LIBRARY_EFFECTS';                Purpose: 'purity stage: 0 = no library effect summaries for the run; a path = that library DB (measurements); unset = the first opening external_stores library'),
    (Name: 'DRAGLINT_LIBRARY_EFFECTS_TRUST';          Purpose: 'purity stage: 1 = trust library summaries unsoundly (measurement-only arm)'),
    (Name: 'DRAGLINT_LIBRARY_POLL_MS';                Purpose: '--wait-library poll interval in ms (default 30000)'),
    (Name: 'DRAGLINT_LINT_HEARTBEAT_SECS';            Purpose: 'lint <dir> progress line to stderr at most every N seconds (default 10; 0 = one line per file); also the pace of the lines while lint refreshes a stale index'),
    (Name: 'DRAGLINT_LINT_JOBS';                      Purpose: 'lint-all without --jobs: number of scan processes (1 = this process does everything; unset = one for each 40 files, at most 8)'),
    (Name: 'DRAGLINT_LSP_REINDEX_EXE';                Purpose: 'test hook: the exe the LSP reindex runs'),
    (Name: 'DRAGLINT_LSP_TEST_MARK_INCOMPLETE';       Purpose: 'test hook: LSP marks its answer incomplete'),
    (Name: 'DRAGLINT_LSP_TEST_RAISE';                 Purpose: 'test hook: LSP raises inside a request'),
    (Name: 'DRAGLINT_MANIFEST';                       Purpose: 'explicit drag-lint.json manifest path (what --manifest sets for the process)'),
    (Name: 'DRAGLINT_MARKER_ACCOUNT_OUT';             Purpose: 'internal to lint-all --shared-db: the file a peer writes its marker account to'),
    (Name: 'DRAGLINT_MCP_PROBE_TTL_MS';               Purpose: 'MCP: staleness-probe window per DB in ms'),
    (Name: 'DRAGLINT_MERGE_TEST_ANSWER_GATE';         Purpose: 'test hook: the LSP proxy holds an answer job on the named Windows event'),
    (Name: 'DRAGLINT_MERGE_TEST_ANSWER_INLINE';       Purpose: 'test hook: merge answers inline'),
    (Name: 'DRAGLINT_LINT_SCAN_WORKER';               Purpose: 'internal: lint-all --jobs N sets it for each scan process it starts (folder|number)'),
    (Name: 'DRAGLINT_MERGE_TEST_EMPTY_REPLACEMENT';   Purpose: 'test hook: merge gets an empty replacement'),
    (Name: 'DRAGLINT_MERGE_TEST_FASTPATH';            Purpose: 'test hook: merge fast path'),
    (Name: 'DRAGLINT_MERGE_TEST_HOVER_AFTER_REPLY';   Purpose: 'test hook: the LSP proxy computes hover only after DelphiLSP''s reply is forwarded (1 = on)'),
    (Name: 'DRAGLINT_MERGE_TEST_HOVER_GATE';          Purpose: 'test hook: the LSP proxy holds a hover job on the named Windows event'),
    (Name: 'DRAGLINT_MERGE_TEST_LINT_DELAY_MS';       Purpose: 'test hook: every LSP diagnostics lint sleeps N ms first'),
    (Name: 'DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS';   Purpose: 'test hook: the LSP proxy delays each server-to-client write by N ms'),
    (Name: 'DRAGLINT_MIGRATE_NOTED';                  Purpose: 'any value silences the layout-v2 "run manifest migrate --apply" note (printed once per manifest per machine); the engine sets it after printing the note, so its children stay quiet'),
    (Name: 'DRAGLINT_NO_ALIAS';                       Purpose: '1 = index stores no alias facts (A/B base of the alias extraction, test only)'),
    (Name: 'DRAGLINT_NO_AUTOCREATE';                  Purpose: '1 = a query verb never builds a missing project index on first use'),
    (Name: 'DRAGLINT_NO_BUDGET';                       Purpose: 'lint: any value other than 0 turns the per-rule time budget off for the process (as --no-budget)'),
    (Name: 'DRAGLINT_NO_CLOSURE_CACHE';               Purpose: 'any value makes index --project walk the compile closure cold: no stored unit scan is read or written (A/B)'),
    (Name: 'DRAGLINT_NO_FILE_FACTS';                  Purpose: 'forces the text read of a .dfm instead of the stored file facts'),
    (Name: 'DRAGLINT_NO_SCOPED_PURITY';               Purpose: 'any value makes the purity stage re-derive every routine, also after a scoped resolve pass (A/B)'),
    (Name: 'DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE';     Purpose: '1|on|yes|true switches off the scoped receiver closure of the resolve pass (A/B)'),
    (Name: 'DRAGLINT_NO_SCOPED_RESOLVE';              Purpose: 'any value switches the scoped resolve pass off (whole-database A/B)'),
    (Name: 'DRAGLINT_NO_SYMBOL_ID_REUSE';             Purpose: '1|on|yes|true: index writes a re-parsed file the 1.52 way, delete + insert, new symbol ids (A/B)'),
    (Name: 'DRAGLINT_NO_USER_DEFAULTS';               Purpose: 'set and not 0: read no .drag-lint.json found above the CWD (as --no-user-defaults; also the marker file drag-lint.no-user-defaults beside the exe)'),
    (Name: 'DRAGLINT_PEER_TRACE';                     Purpose: 'path of a file that receives a trace of every sibling remap (unset = no trace)'),
    (Name: 'DRAGLINT_PLUGIN_LOG_DIR';                 Purpose: 'IDE plugin: redirects every plugin log to this folder (test drivers)'),
    (Name: 'DRAGLINT_PP_TABLE';                      Purpose: '0 = ifdef-undefined ignores the stored directive table'),
    (Name: 'DRAGLINT_PP_TRACE';                       Purpose: 'preprocessor trace: 1/true/yes = a file under %TEMP%, else the named file'),
    (Name: 'DRAGLINT_LAST_CHANGE_DIR';                Purpose: 'folder of the copies undo-change takes back (default: %LOCALAPPDATA%\drag-lint\last-change)'),
    (Name: 'DRAGLINT_PROFILE';                        Purpose: 'per-stage timings on stderr'),
    (Name: 'DRAGLINT_PROFILE_CALLS';                  Purpose: 'call-resolver profile sections on stderr'),
    (Name: 'DRAGLINT_PROTOCOL_TEST_ROOT';             Purpose: 'test hook: protocol-handler root'),
    (Name: 'DRAGLINT_RENAME_TEST_UNGATED';            Purpose: 'test hook: rename skips its gate'),
    (Name: 'DRAGLINT_REVIEW_TODAY';                   Purpose: 'yyyy-mm-dd: the one day review-marker-reason-unreviewed judges stamp age against (default: the run''s start date)'),
    (Name: 'DRAGLINT_STATUSBAR_GUARD';                Purpose: 'RAD Studio plugin: 0 = do not hold back a new window of the editor status bar while it paints (also a check box of the options)'),
    (Name: 'DRAGLINT_TS_HEAP';                        Purpose: '0 = lint: the parse trees stay in the Delphi memory manager instead of a heap of their own (the way of 2.11)'),
    (Name: 'DRAGLINT_TEST_KEPT_TREES_MB';             Purpose: 'test hook: lint-all: MB of source whose parse trees stay from one project-wide pass to the next (64)'),
    (Name: 'DRAGLINT_TEST_START_NOTE_MS';             Purpose: 'test hook: index start, ms without processor time before the line that names the step'),
    (Name: 'DRAGLINT_TEST_START_LIMIT_MS';            Purpose: 'test hook: index start, ms without processor time before the run ends with exit 8'),
    (Name: 'DRAGLINT_TEST_START_HANG';                Purpose: 'test hook: index start, the step whose name holds this text waits for ever'),
    (Name: 'DRAGLINT_RULE_CACHE';                     Purpose: '0 disables the lint rule cache'),
    (Name: 'DRAGLINT_RULE_CACHE_DIR';                 Purpose: 'folder of the lint rule cache'),
    (Name: 'DRAGLINT_RULE_CACHE_WARM';                Purpose: 'rule-cache warm mode when --rule-cache-warm is not given'),
    (Name: 'DRAGLINT_SCOPED_LOCAL_NAMES';             Purpose: '1|on|yes|true keeps local / parameter names in the scoped resolve pass (the scope before 1.52.1; A/B)'),
    (Name: 'DRAGLINT_SCOPED_RESOLVE_ADDITIONS';       Purpose: 'scoped-resolve escape hatch (unset = widened; an unknown value = off)'),
    (Name: 'DRAGLINT_SCOPED_RESOLVE_REMOVALS';        Purpose: 'scoped-resolve escape hatch (unset = widened; an unknown value = off)'),
    (Name: 'DRAGLINT_SHADOW_NOTED';                   Purpose: 'internal: index --all --jobs N sets it so the local .drag-lint.json shadow note prints once, in the parent; any value silences the note'),
    (Name: 'DRAGLINT_STAGE_HEARTBEAT_MS';             Purpose: 'test hook: stage heartbeat period in ms'),
    (Name: 'DRAGLINT_STAGE_STALL_EXIT_MS';            Purpose: 'test hook: --stall-exit-min in ms'),
    (Name: 'DRAGLINT_STAGE_STALL_WARN_MS';            Purpose: 'test hook: stall-warning threshold in ms (default 15 min)'),
    (Name: 'DRAGLINT_STORE_TEST_LOSE_TX_FILE';        Purpose: 'test hook: the store ends the open transaction while the file with this name is written'),
    (Name: 'DRAGLINT_TEST_AVAIL_PHYS_MB';             Purpose: 'test hook: pretends this much free physical memory'),
    (Name: 'DRAGLINT_TEST_BDS_REGISTRY';              Purpose: 'test hook: replaces the BDS registry lookup'),
    (Name: 'DRAGLINT_TEST_BEAT_MOVES';                Purpose: 'test hook: heartbeat moves'),
    (Name: 'DRAGLINT_TEST_BEAT_RAISE_ONCE';           Purpose: 'test hook: heartbeat raises once'),
    (Name: 'DRAGLINT_TEST_CALLS_START_DELAY_MS';      Purpose: 'test hook: delay before the calls stage'),
    (Name: 'DRAGLINT_TEST_DUMP_PLAN';                 Purpose: 'test hook: dumps the plan'),
    (Name: 'DRAGLINT_TEST_FAIL_ROLLBACK';             Purpose: 'test hook: fails the rollback'),
    (Name: 'DRAGLINT_TEST_FAIL_WRITE_AT';             Purpose: 'test hook: fails a write at the named step'),
    (Name: 'DRAGLINT_TEST_FAULT';                     Purpose: 'test hook: comma list of rule ids (id/exception class) or one rule group that raise, to prove that one failing rule is skipped and named'),
    (Name: 'DRAGLINT_TEST_FRESH_HELD';                Purpose: 'test hook: 1 = index --all --fresh waits two minutes after the start of each child process'),
    (Name: 'DRAGLINT_TEST_GATE_';                     Purpose: 'test hook: DRAGLINT_TEST_GATE_<name> = a folder; TestGate writes <name>.reached there and waits (20 ms polls, 60 s cap) for <name>.go'),
    (Name: 'DRAGLINT_TEST_HANG_STORE_CLOSE_MS';       Purpose: 'test hook: hangs the store close'),
    (Name: 'DRAGLINT_TEST_HOVER_SLOW_MS';              Purpose: 'test hook: ms of cancellable artificial work in the slow section of a full LSP hover'),
    (Name: 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS';       Purpose: 'test hook: delay per indexed file'),
    (Name: 'DRAGLINT_TEST_LINT_FILE_DELAY_MS';        Purpose: 'test hook: delay per linted file'),
    (Name: 'DRAGLINT_TEST_LINT_SCAN_FAULT';           Purpose: 'test hook: lint-all --jobs: exit/<n>, start/<n>, held/<n>, cut/<n>, memory/<n> or phase/<n> = scan process n ends early, cannot start, leaves half a result, takes memory without end, raises in a project-wide pass'),
    (Name: 'DRAGLINT_TEST_LINT_SCAN_MB';              Purpose: 'test hook: lint-all --jobs: memory limit per scan process in MB'),
    (Name: 'DRAGLINT_TEST_MAX_PIECE_CHARS';           Purpose: 'test hook: longest piece of text (characters) a document writer may emit at once'),
    (Name: 'DRAGLINT_TEST_METRIC_ALGO_BUMP';          Purpose: 'test hook: bumps the routine-metric marker hash version'),
    (Name: 'DRAGLINT_TEST_REINDEX_TIMEOUT_MS';       Purpose: 'test hook: reindex timeout'),
    (Name: 'DRAGLINT_TEST_CC_STAMP_ONLY';             Purpose: 'test hook: a stored closure scan is validated by the unit stamp only, not its include files (an unsound key)'),
    (Name: 'DRAGLINT_TEST_PURITY_SEEDS_ONLY';         Purpose: 'test hook: 1 = a scoped purity run does not follow its seeds to their callers (an unsound scope)'),
    (Name: 'DRAGLINT_TEST_RESOLVE_DELAY_MS';          Purpose: 'test hook: delay in the resolve pass'),
    (Name: 'DRAGLINT_RULES_LEFT_OUT';                  Purpose: 'lint, lint-all: set by a run for the one it starts again: the rules that never came back, with their files'),
    (Name: 'DRAGLINT_TEST_RULE_STANDSTILL_MS';         Purpose: 'test hook: milliseconds after which a rule counts as standing still'),
    (Name: 'DRAGLINT_TEST_RULE_WORK_MS';               Purpose: 'test hook: ''<rule-id>=<ms>'' the rule uses that much processor time the first time it starts on a file'),
    (Name: 'DRAGLINT_TEST_RULE_SLEEP_MS';              Purpose: 'test hook: ''<rule-id>=<ms>'' the rule waits that long, without processor time, the first time it starts on a file'),
    (Name: 'DRAGLINT_TEST_SECTION_RAISE';             Purpose: 'test hook: 1 = an index --all section raises right after its database opens'),
    (Name: 'DRAGLINT_TEST_SECTION_RELEASE_GRACE_MS';  Purpose: 'test hook: replaces the 120 s a failed section may take to close its database before the process exits'),
    (Name: 'DRAGLINT_TEST_SECTION_RELEASE_HANG_MS';   Purpose: 'test hook: a failed section sleeps this long before it closes its database (a close that hangs)'),
    (Name: 'DRAGLINT_TEST_SCRATCH_PID';               Purpose: 'test hook: scratch-folder owner pid'),
    (Name: 'DRAGLINT_TEST_SEARCH_HOLD_MS';            Purpose: 'test hook: holds the filled search index uncommitted'),
    (Name: 'DRAGLINT_TEST_STORE_CLOSE_GRACE_MS';      Purpose: 'test hook: store-close grace period'),
    (Name: 'DRAGLINT_TEST_SCOPE_NO_NAMES';            Purpose: 'test hook: the scoped resolve pass re-resolves the changed files only (a wrong scope)'),
    (Name: 'DRAGLINT_TEST_STREAM_COUNT_DELAY_MS';     Purpose: 'test hook: delay in the stream count'),
    (Name: 'DRAGLINT_TEST_V156_DFHOOK';               Purpose: 'test hook: the data-flow facts unit registers its three self-test hooks'),
    (Name: 'DRAGLINT_TEST_V156_STORE';                Purpose: 'test hook: 1 seeds one row per 1.56 fact and reads it back (store self-check)'),
    (Name: 'DRAGLINT_TEST_SYMID_NO_FP';               Purpose: 'test hook: every claimed symbol reads as unchanged (positive control of the GH18 symbol-id twin DLT.T4fs16.Gh18Symid)'),
    (Name: 'DRAGLINT_TEST_WARM_DELAY_MS';             Purpose: 'test hook: delay in the rule-cache warm'),
    (Name: 'DRAGLINT_TEST_WARM_HOLD_MS';              Purpose: 'test hook: hold in the rule-cache warm'),
    (Name: 'DRAGLINT_UNWITH_TEST_SKIP_PREFIX';        Purpose: 'test hook: unwith skips this prefix'),
    (Name: 'DRAGLINT_URI_TEST_LOG';                   Purpose: 'test hook of drag-lint-open.exe: its log file'),
    (Name: 'DRAGLINT_URI_TEST_TIMEOUT';               Purpose: 'test hook of drag-lint-open.exe: timeout (default 1000)'),
    (Name: 'DRAGLINT_URI_TEST_WHATIF';                Purpose: 'test hook of drag-lint-open.exe: 1 = report, start nothing'),
    (Name: 'DRAGLINT_USAGE_LOG';                      Purpose: '0 disables the usage log'),
    (Name: 'DRAGLINT_VERIFY_GEN';                     Purpose: 'flow analysis: generator self-verification mode (diagnostic)'),
    (Name: 'DRAGLINT_VERIFY_ORACLE';                  Purpose: 'flow analysis: oracle self-verification mode (diagnostic)'),
    (Name: 'DRAGLINT_VIEW_NO_PAGE';                   Purpose: 'test hook, chart viewer: while the file this names exists, the viewer starts but opens no page'),
    (Name: 'DRAGLINT_VIEW_TRACE';                     Purpose: 'chart viewer: a file name; each viewer writes its start steps there, its process id is added to the name'),
    (Name: 'DRAGLINT_VIEW_NO_RUNTIME';                Purpose: 'drag-lint-view.exe: 1 = behave as if the WebView2 runtime were missing (exit 3, no window); tests the plugin fallback to the browser'),
    (Name: 'DRAGLINT_VIEW_USER_DATA';                 Purpose: 'drag-lint-view.exe: the folder WebView2 keeps its data in; default a folder of its own under %LOCALAPPDATA%'),
    (Name: 'DRAGLINT_WHOLEDB_SLOW_REFS';              Purpose: 'refs count above which a whole-database resolve is reported slow (default 1000000)')
  );

/// <summary>Writes the "Environment variables" section of --help from ENV_VARS_HELP,
/// one line per variable.</summary>
procedure WriteEnvironmentHelp;
const
  NAME_COL = 40;  { longer than every name: PadRight adds nothing to a name that fills the column }
begin
  Writeln('');
  Writeln('Environment variables (every DRAGLINT_* a drag-lint binary reads; "test hook" = for guards, never set in production):');
  for var EV: TEnvVarHelp in ENV_VARS_HELP do
    Writeln('  ', EV.Name.PadRight(NAME_COL), EV.Purpose);
end; // procedure

procedure PrintHelp;
begin
  Writeln('drag-lint ', VERSION, ' - ', DRAGLINT_DESCRIPTION);
  Writeln('');
  { COMMON QUESTIONS, and why this table is FIRST.

    Two grep-fallback audits from DataCopy (2026-09-02) counted, honestly, what
    their sessions reached for grep to answer. The second one is the reason this
    exists: of ten greps over Delphi source, EIGHT were answerable by a verb
    that already shipped, and the reporter did not know the command. Their own
    conclusion: "the agent could not find the feature costs the same as the
    feature does not exist, and the fix is cheaper."

    The diagnosis was specific, and it was about SHAPE, not content -- the help
    below is complete and correct, and that is the problem: 110 lines that read
    as a reference, so a reader in a hurry greps instead. `outline`, the answer
    to the single most common question anyone asks about a unit, was invisible
    in it.

    So: questions, not verbs; the ten that actually get asked; the traps that
    turn a right command into a silent zero inline with the command they trap.
    Under the DOCS-IN-SYNC RULE this table also lives in README.md and
    docs\AI-USAGE.md, and those three must agree. }
  Writeln('COMMON QUESTIONS -- the shortest command for each. Full reference below.');
  Writeln('');
  Writeln('  What is in this unit?                 drag-lint outline --in <U.pas> --db <db>');
  Writeln('  Is this report still true?            drag-lint compare --in <U.pas> --line <L>');
  Writeln('  Which unit declares X?                drag-lint find-unit --name X --in <U.pas> --db <db>');
  Writeln('       ^ for an RTL/VCL/third-party X, point --db at the PLATFORM LIBRARY database');
  Writeln('         (resolve-dbs --platform win64) -- a project DB holds only that project''s units.');
  Writeln('  Where is X, what is its signature?    drag-lint query --name X --db <db>');
  Writeln('  Who calls X?                          drag-lint query find-callers --name X --db <db>');
  Writeln('  Who calls X in all my projects?       drag-lint query find-callers --qname Unit.X --group all');
  Writeln('       ^ plain form: the BARE member name (--name Bar; --name TFoo.Bar matches nothing there).');
  Writeln('         --resolved --name TClass.Method (or --qname Unit.TClass.Method) narrows to ONE class;');
  Writeln('         --resolved --name Bar lists the callers of EVERY Bar in the project.');
  Writeln('  Which program handles the command this one sends?');
  Writeln('                                        drag-lint query border-links --group app --name cmdLoad');
  Writeln('  The project has no index yet?         a query verb with --project <x.dproj> and no --db builds it on first use (stderr says so); --no-create skips that');
  Writeln('       ^ never with --db or from a private engine copy; resolve-dbs only marks each missing path and prints the index command.');
  Writeln('  Change X without reading the file     drag-lint context --task "modify <Unit.TType.X>" --db <db> --format markdown');
  Writeln('       ^ ~60x leaner than the source. Add --full-surface ONLY for DFM/component/event work.');
  Writeln('  Is unit U part of project P?          drag-lint query --name U --db <P.sqlite> --exact');
  Writeln('       ^ a project DB IS the compile closure, so a hit is membership and a MISS is non-membership.');
  Writeln('  What are the members of a type?       drag-lint surface --qname <Unit.TType> --db <db>');
  Writeln('       ^ names, TYPES and trailing comments. outline --in lists them with line numbers.');
  Writeln('  Where does a DOC COMMENT say this?    drag-lint query find --doc-contains "<phrase>" --db <db>');
  Writeln('       ^ case-insensitive, over /// blocks and harvested // above a declaration.');
  Writeln('  Which DECLARATIONS say this?          drag-lint query find --decl-contains "stored IsFontStored" --kind property --db <db>');
  Writeln('       ^ declaration clauses the index does not model. `query --text` sees string literals');
  Writeln('         and comment prose, not declaring lines -- this reads the declaring line instead.');
  Writeln('  Where is this message/caption/SQL?    drag-lint query --text "<phrase>" --db <db>');
  Writeln('       ^ STRING LITERALS, DFM, SQL *and COMMENT PROSE* -- // { } (* *) and ///.');
  Writeln('         Filter with --kind: literal|const|resourcestring|format|comment|doc|dfm-prop|sql-exception|sql-joined|name-ref.');
  Writeln('         --kind literal is what this returned before comments were indexed.');
  Writeln('  Find by meaning / doc prose (name unknown)?  drag-lint query --concept "<words>" --db <db>');
  Writeln('       ^ BM25-ranked over identifier words (ApplyDelta = "apply delta") + doc summary/remarks.');
  Writeln('  Which files reference unit U?         drag-lint query unit-usage --unit U --db <db>');
  Writeln('       ^ omit --in for the project-wide answer; add --in <F.pas> to ask about ONE file.');
  Writeln('       ^ for an RTL/VCL/third-party unit pass the platform library DB too');
  Writeln('         (--db <proj> --db <library>) for the reference breakdown. With the project');
  Writeln('         DB alone you still get the importer list; only the --in form exits 2.');
  Writeln('  Which database covers this file?      drag-lint resolve-dbs --in <U.pas>');
  Writeln('       ^ never guess a DB path. Also --project <P.dproj> and --platform <win32|win64>.');
  Writeln('  What is wrong with this file?         drag-lint lint <U.pas>');
  Writeln('  ...with the whole project?            drag-lint lint-all --db <db>');
  Writeln('  ...only on what changed since a revision?  drag-lint lint-all --db <db> --changed-since <rev>');
  Writeln('       ^ lint <file> is a strict SUBSET: project-wide rules can only fire in lint-all.');
  Writeln('  Record that a finding was reviewed    drag-lint allow <U.pas> --fix-line <L> --fix-rule <id> --apply');
  Writeln('  Re-hash a stale review marker         drag-lint allow <U.pas> --fix-line <L> --fix-rule review-marker-stale --apply');
  Writeln('  Repair what the linter can repair     drag-lint lint-all --db <db> --fix          (preview)');
  Writeln('                                        drag-lint lint-all --db <db> --fix --apply (write)');
  Writeln('');
  Writeln('  Under --json stdout is exactly one JSON document -- success and nothing found (a usage error leaves it empty); notes to');
  Writeln('  stderr (2.8). cycles, find-deadcode, pp-profile and uses-report take --json too.');
  Writeln('  Add --json to any query for machine-readable output. A "note: N of M indexed file(s)');
  Writeln('  changed since this index was built" line means REINDEX FIRST -- the answer may be stale.');
  Writeln('  That note is on stderr, never in a JSON document; the reverse-calltree, butterfly, callgraph,');
  Writeln('  sql, schema and deps-report envelopes also carry "stale" and "stale_files".');
  Writeln('  lint-all --json / --format json|sarif: stdout is one document and the success path writes NOTHING');
  Writeln('  to stderr (no progress, no control-channel line), so a 2>&1 capture still parses.');
  Writeln('');
  Writeln('Usage:');
  { The verb reference below is GENERATED (featuregen build --all) from the cli surfaces of features\entries: each surface carries
    its verbatim --help block (helpOrder + help). Edit the entry, not this unit. The comments that sat inside the hand-written
    reference are kept here because they explain wording choices:
    // v(ADP3 T15): this line used to read "summary/param left as to-do ... add
    // --stubs to also create all-to-do stub comments". Both halves went stale in
    // v(ADP3 T3), which deleted the to-do placeholders outright: an empty tag is
    // now not written at all, a <param> never gets a skeleton, and a <summary> is
    // only written when one can be HARVESTED from a nearby // comment. --stubs
    // survives but means something narrower now -- keep a fresh comment even when
    // it carries no managed facts block.
  }
  WriteVerbReference;
  WriteFlagAliases;
  Writeln('Databases (--db is repeatable, on every verb that takes it):');
  Writeln('  THE FIRST --db IS THE PRIMARY. Every later --db is an EXTRA store.');
  Writeln('  The primary answers the query and is the only store that contributes RESOLVED');
  Writeln('  call edges; extras are searched by NAME for callers and used-in units. So the');
  Writeln('  db that OWNS the code you are asking about goes first -- typically the project');
  Writeln('  index, with the platform library after it.');
  Writeln('  The same order holds for document, lint-all, lint-project and the exporters, so');
  Writeln('  ONE --db list works across verbs: a block written by "document --db P --db L" is');
  Writeln('  accepted by "lint-all --db P --db L". Passing them the other way round made');
  Writeln('  doc-drift report a block no command could clear (fixed 2026-08-25).');
  Writeln('  A second --db of lint-all is that library slot, not another project: to judge a dl:ok');
  Writeln('  on a dl:shared unit across projects, name them with --shared-db <db> (repeatable).');
  Writeln('  lint-all --library-db <lib.sqlite> names the library slot (wins over a second --db and the');
  Writeln('  manifest; a file that does not exist refuses, exit 2); --library-db none means no library.');
  Writeln('  Omit --db entirely and the manifest resolver supplies the full set in order.');
  Writeln('  [--size-guard-mb N] [--force32] apply wherever a db is OPENED (index, query, lsp, serve):');
  Writeln('  the 32-bit build refuses a database larger than the guard because it would run out of');
  Writeln('  address space mid-answer; --size-guard-mb moves the threshold and --force32 overrides the');
  Writeln('  refusal outright. On the Win64 build neither is normally needed.');
  Writeln('  AN EXPLICIT --db MUST EXIST. If any path you name is not there the verb prints');
  Writeln('  the path, its position (--db #2 of 3) and the repair on stderr and exits 2 --');
  Writeln('  it never answers from the databases that happened to open. A narrowed answer is');
  Writeln('  indistinguishable from a complete one, which is how a conversion rule gets');
  Writeln('  validated against a corpus smaller than you asked for. Manifest-resolved runs');
  Writeln('  (no --db) are unaffected: absent files are dropped there before the verb runs.');
  Writeln('  A --db that is not there is named on stderr with resolve-dbs; no verb makes a database at');
  Writeln('  such a path (only index and the verbs that build one), and a placeholder like <db> exits 2.');
  Writeln('  AN EXPLICIT --db MUST ALSO BE AT THE CURRENT SCHEMA. A database that exists but');
  Writeln('  was written by an older build cannot answer, so naming one is refused the same');
  Writeln('  way (exit 2, reason and both migrate commands on stderr) instead of being');
  Writeln('  skipped. Migrate it -- "index --project <x.dproj> --db <db>" for a project index,');
  Writeln('  "index <dir> --db <db>" for a library one -- or drop it from the list.');
  Writeln('');
  Writeln('Exit codes of the read-only query verbs (grep-style):');
  Writeln('  0  answered, with results.');
  Writeln('  1  answered, and the answer is EMPTY or NOT FOUND -- a valid result, not an error.');
  Writeln('     query --name/--qname/--text/find, query find-callers, ancestors, descendants,');
  Writeln('     context, call-path and reverse-calltree answer this way.');
  Writeln('  2  usage error, or a --db that is missing or at an OLD SCHEMA: nothing was answered.');
  Writeln('     So is a manifest-resolved list whose every database is stale.');
  Writeln('     So is error[write-protected]: a file that --apply has to change is read-only; nothing is written.');
  Writeln('  3  FATAL: an unrecognised flag, a word without a flag that the command does not read, or an');
  Writeln('     unexpected exception (message on stderr).');
  Writeln('     A stdout pipe the reader closed early (| head) ends with 3 too, with one plain sentence on stderr: a truncated run never exits 0.');
  Writeln('  These answer 0 even when EMPTY: find-callees (once --qname resolves), usages,');
  Writeln('  outline, ambiguous-calls, query name-like|type-usage|unit-usage.');
  Writeln('  lint / lint-all use the opposite polarity: 1 = findings survived (see --fail-on).');
  Writeln('  With --fix --apply they end with 1 when a change was refused or left out, 0 when all of them were written.');
  Writeln('  So do document and document-all with --apply when a comment was refused.');
  Writeln('  A source file that cannot be opened (locked) is named on stderr and in the --json document; such a run exits 2,');
  Writeln('  never 0. A settings file that cannot be read ends the run: error[unreadable-settings], exit 2, nothing linted.');
  Writeln('  A rule that raises costs only its own findings for that unit: named on stderr and in --json (rule-skipped-error); a run');
  Writeln('  that would exit 0 then exits 2. The same holds for a rule that ran over its time budget (rule-skipped-budget): the count');
  Writeln('  line then says "incomplete" and names the rules.');
  Writeln('');
  Writeln('Defaults:');
  Writeln('  --db   no default. A verb with no --db resolves its database from the');
  Writeln('         manifest (see resolve-dbs); if none resolves it FAILS rather');
  Writeln('         than adopting or creating one in the current directory.');
  Writeln('         index with no --db writes to <target>\_D-RAG\<name>.sqlite');
  Writeln('         --project (or index <x.dpr|.dproj>) with no --db: the project''s');
  Writeln('         OWN database only -- its exact manifest owner, else');
  Writeln('         <project dir>\_D-RAG\<base>.sqlite -- plus, for readers that use');
  Writeln('         the consumer DB list, the platform library; no sibling project DB.');
  Writeln('         Exceptions: outline --in also opens DBs that hold or folder-match');
  Writeln('         the file, and lint''s dl:shared check opens the sibling projects a');
  Writeln('         unit declares. index <x.dpr|.dproj> refreshes ONLY that one file');
  Writeln('         (use --project for the compile-closure scan). index and');
  Writeln('         refresh-findings refuse when two sections claim the project.');
  Writeln('         A "db" in .drag-lint.json counts as an explicit --db.');
  Writeln('         Destructive purge-locals always needs an explicit --db');
  Writeln('         (on the command line or a .drag-lint.json "db").');
  Writeln('');
  Writeln('Output encoding (every verb; stdout and stderr):');
  Writeln('  --output-encoding ascii|utf8|utf16   default ascii, or "outputEncoding" in .drag-lint.json.');
  Writeln('  ascii: 7-bit only; each non-ASCII UTF-16 code unit is written \uXXXX (lower-case hex,');
  Writeln('         a surrogate pair outside the BMP) -- the JSON escape, so --json decodes exactly.');
  Writeln('  utf8 / utf16: UTF-8 / UTF-16LE, no BOM. Files a verb writes (--output) obey it too; ascii runs that lose characters warn once on stderr.');
  Writeln('');
  Writeln('User defaults (every verb):');
  Writeln('  --no-user-defaults   read no .drag-lint.json found by walking up from the CWD (no "(loaded defaults from ...)");');
  Writeln('                       same as env DRAGLINT_NO_USER_DEFAULTS=1, a file drag-lint.no-user-defaults beside the exe,');
  Writeln('                       or "settings": {"ignoreLocalConfig": true} in the engine''s own drag-lint.json. For engine copies.');
  Writeln('  "isolated": true     (top-level key of the drag-lint.json beside the exe) FULL isolation: no walked-up .drag-lint.json');
  Writeln('                       AND no %APPDATA% manifest (layout v2); only DRAGLINT_MANIFEST / --manifest can replace that file.');
  Writeln('  "settings": {"studio": "37.0"}   the library Studio (BDS key) for every project; beats a .dproj ProjectVersion,');
  Writeln('                       --target-compiler beats it. Unset: BDS 37.0 when registered, else the newest installed BDS.');
  WriteEnvironmentHelp;
end; // procedure

/// <summary>True when ASwitch appears verbatim on the command line.</summary>
/// <remarks>For the handful of decisions that must be made BEFORE ParseArgs has
/// run -- today just --quiet, which LoadConfigDefaults needs while it is loading
/// the very config that ParseArgs will later override. Exact equality, not a
/// prefix test: every switch it will ever be asked about is valueless, so a
/// prefix match could only ever create false positives.</remarks>
function HasSwitch(const ASwitch: string): Boolean;
var i: Integer;
begin
  Result:= False;
  for i:= 1 to ParamCount do
    if SameText(ParamStr(i), ASwitch) then Exit(True);
end;

/// <summary>True when argv asks for a machine-readable stdout document: --json,
/// or --format json|sarif.</summary>
/// <remarks>Read from ParamStr like HasSwitch (config load runs before ParseArgs).
/// Merged-stream consumers (converter RunCapture, the editor) read stdout and
/// stderr as one pipe, so under these modes no advisory note may be written.</remarks>
function JsonOutputRequested: Boolean;
var i: Integer;
begin
  Result:= HasSwitch('--json');
  if Result then Exit;
  for i:= 1 to ParamCount - 1 do
    if SameText(ParamStr(i), '--format') and (SameText(ParamStr(i + 1), 'json') or SameText(ParamStr(i + 1), 'sarif')) then Exit(True);
end;

// v0.14: load defaults from `.drag-lint.json` in cwd (or any parent),
// before CLI flags. Recognized keys:
//   { "db": "...", "project": "...", "path": "...", "rule": "...",
//     "watch": { "interval": N },
//     "docs": { "captureLooseComments": bool, "allowBlankLineGap": N,
//               "implPrecedence": "interface" } }
// CLI flags override config values. Missing file is silently ignored.
procedure LoadConfigDefaults(var AArgs: TArgs);
const
  { every key read below -- the set a convert verb names when it ignores the file }
  DefaultsKeys: array[0..6] of string = ('db', 'project', 'path', 'rule', 'watch', 'docs', OUTPUT_ENCODING_CONFIG_KEY);
var
  OutEnc   : TOutputEncoding;
  Dir      : string     ;
  Candidate: string     ;
  Content  : string     ;
  J        : TJSONObject;
  JWatch   : TJSONObject;
  JDocs    : TJSONObject;
  V        : TJSONValue ;
  N        : TJSONNumber;
  B        : TJSONBool  ;
begin
  { B28 (1.52): an engine whose own manifest says settings.ignoreLocalConfig reads no defaults file found by walking up from the CWD. }
  if TManifestIO.IgnoresLocalConfig(ExtractFilePath(ParamStr(0))) then Exit;
  Dir      := GetCurrentDir;
  Candidate:= '';
  while Dir <> '' do
  begin
    if TFile.Exists(TPath.Combine(Dir, '.drag-lint.json')) then
    begin
      Candidate:= TPath.Combine(Dir, '.drag-lint.json');
      Break;
    end;
    if SameText(Dir, ExtractFilePath(Dir.TrimRight(['\','/']))) then Break;
    Dir:= ExtractFilePath(Dir.TrimRight(['\','/']));
  end;
  if Candidate = '' then Exit;
  AArgs.DefaultsFile:= Candidate;
  try
    Content:= TSourceFile.ReadSettings(Candidate); { 2.7 LOCK27 }
    J:= TJSONObject.ParseJSONValue(Content) as TJSONObject;
  except
    on ESettingsUnreadable do raise; { locked is not absent }
    on Exception do Exit;  // dl:ok catch-all-not-handled@85fa -- REVIEWED 2026-12-24 LOCK27: a malformed defaults file counts as absent, as before; a locked one is raised above
  end;
  if J = nil then Exit;
  { CONVERT-* VERBS DO NOT READ A DEFAULTS FILE (1.26.2). The file is found by
    walking up from the CWD, not from the exe, so a PINNED engine copy staged in
    C:\TEMP and run from a project folder picked up C:\Projects\.drag-lint.json
    and said so on every run -- and a "db" key there would have become an
    EXPLICIT --db of convert-apply, letting a shared file choose the index a
    form is rewritten on. A convert verb takes its databases, rules and units
    from its own command line. When the file holds a key this reader would have
    applied, one note names the file and the keys; a file contributing nothing
    (the C:\Projects one) is silent. Every other verb is unchanged. }
  {
    The VERB is the parsed one (AArgs.Command, set by ParseArgs before this
    runs), not a re-read of argv. What the ignored file held is RECORDED here and
    judged in CheckConvertIgnoredDefaults once the command line is parsed: only
    then is it known whether an explicit --db was given. }
  if AArgs.Command.StartsWith('convert-', True) then
  begin
    try
      for var Key: string in DefaultsKeys do
        if J.GetValue(Key) <> nil then
        begin
          AArgs.ConvertIgnoredKeys:= AArgs.ConvertIgnoredKeys +
            (if AArgs.ConvertIgnoredKeys = '' then '' else ', ') + '"' + Key + '"';
          if (AArgs.ConvertIgnoredIndexKey = '') and MatchText(Key, ['db', 'project']) then
            AArgs.ConvertIgnoredIndexKey:= '"' + Key + '"';
        end;
      if AArgs.ConvertIgnoredKeys <> '' then AArgs.ConvertIgnoredFile:= Candidate;
    finally
      J.Free;
    end;
    Exit;
  end;
  try
    try
      { "db" is an EXPLICIT --db, so it goes into DbPaths too: every write verb
        tells "explicit" from "defaulted" by DbPaths, and a config db left only
        in DbPath would be ignored as if Run had guessed it. }
      V:= J.GetValue('db');
      if (V <> nil) and (V.Value <> '') then
      begin
        AArgs.DbPath      := NativePath(V.Value);
        AArgs.DbPaths     := [AArgs.DbPath];
        AArgs.DbFromConfig:= True;
        AArgs.DbConfigFile:= Candidate;
      end;
      V:= J.GetValue('project');
      if (V <> nil) and (V.Value <> '') then
      begin
        AArgs.ProjectPath      := NativePath(V.Value);
        AArgs.ProjectFromConfig:= True;
      end;
      V:= J.GetValue('path');
      if (V <> nil) and (V.Value <> '') then
      begin
        AArgs.Path          := V.Value;
        AArgs.PathFromConfig:= True;
      end;
      { "rule" NARROWS A RUN, SO IT MAY NOT DO IT SILENTLY OR PROJECT-WIDE (L1).
        It used to set AArgs.Rule for EVERY verb, so a "rule" left in a
        .drag-lint.json anywhere above the CWD turned every lint-all into a
        one-rule run whose report read as a clean project -- and nothing said so
        (this file's banner is printed on every run and names no key).

        Decided 2026-09-23: the key is a default for `lint` only, where the run is
        the file or folder the user named, and it is ANNOUNCED on stderr. Every
        other verb -- lint-all and lint-project above all, which are whole-project
        questions -- IGNORES it and says so. --rule on the command line is the one
        way to narrow those. ParamStr(1) rather than TArgs because this runs
        before ParseArgs (see the --quiet note below). }
      V:= J.GetValue('rule');
      if (V <> nil) and (V.Value <> '') and not HasSwitch('--rule') then
      begin
        if SameText(AArgs.Command, 'lint') then
        begin
          AArgs.Rule:= V.Value;
          Writeln(ErrOutput, Format('drag-lint: note: this run is narrowed to rule "%s" by the "rule" key in %s' +
            ' -- only that rule is reported. Pass --rule to choose another.', [V.Value, Candidate]));
        end
        else
          Writeln(ErrOutput, Format('drag-lint: note: ignoring "rule": "%s" in %s for `%s` -- a defaults file ' +
            'does not narrow a whole-project run. Pass --rule %s to narrow it deliberately.',
            [V.Value, Candidate, AArgs.Command, V.Value]));
      end;
      { "outputEncoding" (2026-10-26): the stdout/stderr encoding when the
        command line names none. Applied here, so the banner below is already
        written in it. A bad value is named and the default kept. }
      V:= J.GetValue(OUTPUT_ENCODING_CONFIG_KEY);
      if (V <> nil) and not HasSwitch(OUTPUT_ENCODING_SWITCH) then
        if TryParseOutputEncoding(V.Value, OutEnc) then InstallOutputEncoding(OutEnc)
        else Writeln(ErrOutput, Format('drag-lint: note: ignoring "%s": "%s" in %s -- expected %s.',
          [OUTPUT_ENCODING_CONFIG_KEY, V.Value, Candidate, OUTPUT_ENCODING_VALUES]));
      V:= J.GetValue('watch');
      if V is TJSONObject then
      begin
        JWatch:= TJSONObject(V);
        AArgs.Watch:= True;
        N:= GetManifestNumber(JWatch, 'interval', 'watch');
        if N <> nil then AArgs.Interval:= N.AsInt;
      end;
      // v0.16 Task 13: "docs" section
      V:= J.GetValue('docs');
      if V is TJSONObject then
      begin
        JDocs:= TJSONObject(V);
        B:= GetManifestBool(JDocs, 'captureLooseComments', 'docs');
        if B <> nil then AArgs.Docs.CaptureLooseComments:= B.AsBoolean;
        N:= GetManifestNumber(JDocs, 'allowBlankLineGap', 'docs');
        if N <> nil then AArgs.Docs.AllowBlankLineGap:= N.AsInt;
        V:= JDocs.GetValue('implPrecedence');
        if (V <> nil) and (V.Value <> '') then AArgs.Docs.ImplPrecedence:= V.Value;
      end;
    except
      { A WRONG-TYPED KEY (1.20.4 Task 4) used to escape as EInvalidCast and kill
        EVERY verb with a FATAL that named neither the key nor the file. Now it is
        named, the keys read before it stay applied, a reader carries on, and Run
        makes the write verbs refuse (ConfigError). }
      on E: EManifestError do
      begin
        AArgs.ConfigError:= Candidate + ': ' + E.Message;
        Writeln(ErrOutput, 'WARNING: could not parse config at ', Candidate, ': ', E.Message);
      end;
    end; // try
  finally
    J.Free;
  end; // try
  { INBOX 2.8: --quiet suppresses this. The banner is already on stderr and
    stdout alone is clean JSON, but the conversion team's RunCapture MERGES the
    two streams (SI.hStdError := WritePipe), which corrupts the JSON -- they work
    around it with a balanced-bracket scan. A flag is kinder than documenting it.

    Read from ParamStr rather than TArgs because this runs during config load,
    BEFORE ParseArgs -- there is no TArgs yet. Scanning argv directly is the only
    thing available here, and it is exact: --quiet takes no value, so a bare
    match cannot collide with another switch's argument. }
  if not (HasSwitch('--quiet') or JsonOutputRequested) then
    Writeln(ErrOutput, '(loaded defaults from ', Candidate, ')');
end; // procedure

type
  /// <summary>A convert-* command line that cannot run as given (1.26.2): an
  /// argument error, reported like every ParseArgs error (exit 3).</summary>
  EConvertArgs = class(Exception);

/// <summary>Judges a defaults file a convert-* verb ignored (1.26.2), once the
/// command line is parsed: a refusal when the file held "db" or "project" and
/// no --db was given, else one stderr note naming the file and its keys.</summary>
/// <param name="AArgs">Parsed arguments; reads Command, DbPaths and the
/// ConvertIgnored* fields LoadConfigDefaults recorded.</param>
/// <exception cref="EConvertArgs">Raised -- an argument error, exit 3 -- when the
/// ignored file names an index ("db" / "project") and no --db was passed:
/// letting the verb resolve an index on its own could rewrite the form on a
/// DIFFERENT database than the one that file names.</exception>
procedure CheckConvertIgnoredDefaults(const AArgs: TArgs);
begin
  if AArgs.ConvertIgnoredFile = '' then Exit;
  if (AArgs.ConvertIgnoredIndexKey <> '') and (Length(AArgs.DbPaths) = 0) then
    raise EConvertArgs.CreateFmt('%s: %s holds %s, which a convert verb does not read -- and with no --db it ' +
      'would resolve an index on its own, which may not be the one that file names. Pass --db explicitly.',
      [AArgs.Command, AArgs.ConvertIgnoredFile, AArgs.ConvertIgnoredIndexKey]);
  Writeln(ErrOutput, Format('drag-lint: note: ignoring %s in %s for `%s` -- a convert verb reads only its ' +
    'own command line; pass --db explicitly.', [AArgs.ConvertIgnoredKeys, AArgs.ConvertIgnoredFile, AArgs.Command]));
end;

/// <summary>Lets a POSITIONAL project file (.dpr / .dproj / .dpk) win over a
/// .drag-lint.json "project" key (X-11).</summary>
/// <param name="AArgs">The parsed arguments; ProjectPath is cleared when it came
/// only from the defaults file and the positional path names a project file.</param>
/// <remarks>The command line beats the config file, as it does for "db"
/// (DbFromConfig). Without this, every `if ProjectPath &lt;&gt; ''` test downstream
/// let the defaults key replace the file the user typed: `index App.dpr` indexed
/// the config's project instead. An explicit --project already cleared
/// ProjectFromConfig in ParseArgs, so it is never touched here. One note on
/// stderr names the override. Guard: DLTester DLT.T2e1.DpkProjectTarget.</remarks>
procedure ApplyPositionalProjectPrecedence(var AArgs: TArgs);
begin
  if not AArgs.ProjectFromConfig then Exit;
  if not MatchText(ExtractFileExt(AArgs.Path), ['.dpr', '.dproj', '.dpk']) then Exit;
  Writeln(ErrOutput, Format('drag-lint: note: the positional project %s overrides the "project" key (%s) ' +
    'of the defaults file.', [AArgs.Path, AArgs.ProjectPath]));
  AArgs.ProjectPath      := '';
  AArgs.ProjectFromConfig:= False;
end;

{ THE ONE PLACE THAT DECIDES WHAT "ASK FOR HELP" LOOKS LIKE. INBOX
  `per-verb-help-fatals`. Three call sites in ParseArgs need this answer -- the
  first token, the optional subcommand slot, and the flag loop -- and the whole
  defect was that they disagreed:

    drag-lint --help          -> banner, exit 0   (only this one ever worked)
    drag-lint lint --help     -> FATAL, exit 3    (fell through to the raise)
    drag-lint lint -h         -> "path does not exist: -h", exit 2
    drag-lint query -h        -> taken as the SUBCOMMAND, exit 2

  The last two share one cause: '-h' and '-?' do not start with '--', so every
  branch written as "not A.StartsWith('--')" claims them. Hard-coding the token
  list at each site is what let three sites drift apart in the first place, so
  it is asked here or nowhere. }
function IsHelpToken(const A: string): Boolean;
begin
  Result:= (A = '--help') or (A = '-h') or (A = '-?');
end;

/// <summary>True when the command line's verb takes --save (2.6 KNOWN26).</summary>
/// <param name="AVerb">The verb, ParamStr(1).</param>
/// <returns>True for compare, metrics, repo ddl, repo gen-orm, repo update-orm and repo gen-dataservice; every other verb ignored the switch
/// without a word, so ParseArgs refuses it there.</returns>
function SaveFlagTaken(const AVerb: string): Boolean;
begin
  Result:= MatchText(AVerb, ['compare', 'metrics']);
  if SameText(AVerb, 'repo') then
    for var K: Integer:= 2 to ParamCount do
      Result:= Result or MatchText(ParamStr(K), ['ddl', 'gen-orm', 'update-orm', 'gen-dataservice']);
end;

/// <summary>Prints the own help of a menu verb (menu-tree --help / menu-drift --help): the `help` line of its surface in features\entries\menu-tree.json, not the global banner.</summary>
/// <param name="AVerb">menu-tree or menu-drift.</param>
/// <remarks>The text is generated from the registry entry (WriteVerbHelp); DLTester DLT.T4bs2.MenuVerbHelp fails on drift and on a hard-coded copy.</remarks>
procedure PrintMenuVerbHelp(const AVerb: string);
begin
  { X-26: the text is GENERATED (WriteVerbHelp in DRagLint.CLI.HelpText, featuregen from the entry's help lines); nothing is hard-coded here. }
  if not WriteVerbHelp(AVerb) then PrintHelp;
end; // procedure
const
  { 2.16: commands that read no word without a flag before it. They dropped the first one in silence (`lint-all Unit1.pas` checked the
    whole project) and refused only the second. A command that is not in the list reads such a word or parses its own command line. }
  NO_BARE_WORD: array[0..45] of string = ('rename', 'safe-delete', 'change-signature', 'lint-all', 'lint-project', 'find-callees', 'impact',
    'usages', 'outline', 'surface', 'find-deadcode', 'cycles', 'unwith', 'document', 'document-all', 'doc-drift', 'context',
    'extract-interface', 'lazy-init', 'narrow-param', 'hover', 'find-unit', 'implementors', 'call-path', 'flow', 'slice', 'schema',
    'uses-report', 'resolve-dbs', 'resolve-uses', 'generate-test', 'generate-docs', 'create-overload', 'move-member',
    'extract-superclass', 'create-enum-helper', 'extract-method', 'overview', 'top', 'info', 'callgraph', 'reverse-calltree',
    'butterfly', 'wiring', 'ambiguous-calls', 'exceptions-sync');
  BARE_WORD_NOTE = ' (this command reads no word without a flag before it)';

{ The value of a time flag, pUnit = what it counts. Anything but a whole number from 0 to pMost used to mean the default, without a word. }
function TimeFlagValue(const pFlag, pValue, pUnit: string; pMost: Integer = MaxInt): Integer;
begin
  Result:= StrToIntDef(pValue, -1);
  if (Result < 0) or (Result > pMost) then
    raise EArgumentException.CreateFmt('%s must be a whole number of %s, 0%s, got: %s', [pFlag, pUnit, if pMost = MaxInt then ' or more' else ' to ' + IntToStr(pMost), pValue]);
end;

function ParseArgs: TArgs;
var
  i: Integer;
  A: string ;
begin
  Result:= Default(TArgs);
  GDlOnlyRead:= False; { 2.2 LSPS7P: set again below from --dl-only; never carried into an in-process host's next run }
  GDlOnlyEdgeShadow:= False; { 2.2 LSPLINT: the same flag for every reader open (lint, lint-all, charts) }
  { NO DEFAULT DATABASE (owner ruling 2026-08-26). DbPath stays EMPTY unless
    --db is given or a manifest section resolves one.

    This used to seed <cwd>\drag-lint.sqlite -- a path retired when the _D-RAG
    layout landed. It did not merely go stale, it kept REGENERATING: a folder
    scan run from anywhere without --db created an index there, gitignored, so
    invisible rather than harmless. It then opened cleanly, reported a current
    schema, and answered 'not mine' to everything.

    It also made roughly fifteen 'requires --db' guards DEAD CODE, because
    DbPath could never be empty -- including purge-locals, which was measured
    on 2026-08-26 silently adopting a stray and running a purge against it.
    Emptying the default is what revives every one of those guards. }
  Result.Docs               := DefaultDocConfig;
  Result.Depth              := 3;
  Result.MaxCallers         := 5;
  Result.MaxBodyTokens      := CONTEXT_BODY_TOKEN_CAP;
  Result.IncludeClassSurface:= True;
  { PHASE C B5: honour .gitignore/.hgignore BY DEFAULT. This was opt-in behind
    --use-ignore while a manifest SECTION defaulted UseIgnoreFiles to True
    (Index.Manifest), so the same product answered the same question two ways
    depending on which entry point you came through -- and the ad-hoc
    `drag-lint index <dir> --db <db>` path, which is what a human types and what
    the IDE plugin runs, was the one that ignored the repo's own rules.

    Measured consequence, and it is the review's B5: YADF's .gitignore has
    excluded `.private/` since forever, yet five archived files under it were in
    the index, one an entire pre-fork snapshot of YADF.Layout.pas sharing 30
    routine names with the live unit. Every name-based bucket -- callers,
    Used by, Covered by -- was drawing on both, and since attribution renders a
    BASENAME a reader could not tell which file a row meant.

    A repo's ignore file is a statement about which files are part of the repo,
    so honouring it is the conservative default, not an aggressive one.
    --no-use-ignore restores the old behaviour for anyone indexing a tree whose
    ignore rules exclude sources they nonetheless want indexed. }
  Result.UseIgnore          := True;
  { <seealso> ON BY DEFAULT (Phase C doc pass). It was opt-in behind --seealso,
    which meant the cross-reference links a reader most wants -- the sibling
    overloads and the closely related symbols -- were absent from every doc
    block anyone actually generated, because nobody passes an opt-in flag they
    have to know about first.

    Unlike --since, this costs nothing to compute: the related set comes from
    the call graph and the sibling scan, both already in the index. --since is
    the one that stays opt-in, because it SPAWNS GIT per declaration.

    --no-seealso restores the old behaviour. }
  Result.DocSeeAlso         := True;
  Result.ContextLines       := 3;
  Result.BenchN             := 20;
  Result.MaxDepth           := 20;        // v14 (D5 T11): call-path BFS safety cap
  Result.Direction          := '';        // per-verb default applied in DoCallGraph/DoReverseCallTree (empty = unset)
  Result.ToPersistent       := True;       // proptree: stop ancestor climb at TPersistent/TObject unless --no-to-persistent
  Result.RefsAsLeaves       := False;      // proptree: expand TComponent refs (legacy); --refs-as-leaves treats them as leaves
  Result.NoWriteBack        := False;      // proptree: without effect
  Result.MinVisibility      := '';        // proptree: --min-visibility unset = emit ALL leaves (back-compat)
  Result.FromBlockFile      := '';        // convert-reemit: --from-block <file>
  if ParamCount > 0 then Result.Command:= ParamStr(1); { LoadConfigDefaults keys on the verb }
  { 1.69 EXT169-CFG: --no-user-defaults is applied BEFORE the defaults file is looked for, and through
    the environment, so TManifestIO.Load, LoadConfigDefaults and every index --all worker see it. }
  if HasSwitch('--no-user-defaults') then SetEnvironmentVariable(TManifestIO.NO_USER_DEFAULTS_ENV, '1');
  { `ask`, `protocol` and `mcp-config` parse their own flags (DRagLint.Charts.AskVerb, DRagLint.Core.ProtocolReg,
    DRagLint.MCP.ClientConfig) and print nothing else: no defaults note on stderr }
  { 1.52.2: the no-config warning (TManifestIO.Load) stays off where stderr must stay clean. }
  if Result.Command = MIGRATE_REPORTS_VERB then
  begin { v156 QE-3: own flags, DRagLint.CLI.MigrateReports }
    TManifestIO.QuietNoManifest:= True;
    Exit;
  end;
  var SelfParsing:= MatchStr(Result.Command, ['ask', 'describe' { v220 AIDESC2: DRagLint.Ai.Verbs }, 'ai-credential' { v220 AIDESC2 }, 'protocol', 'mcp-config', 'init', 'syntax-count', 'uses-recover',
    'metrics', 'sbom', 'map-report' { v169 MAPREPORT: DRagLint.CLI.MapReport }, 'font-report' { v270: DRagLint.CLI.FontReport }, 'export-texts' { 2.17: DRagLint.CLI.ExportTexts },
      'import-texts', 'check-texts' { 2.18: DRagLint.CLI.ImportTexts },
      'component-report' { v311: DRagLint.CLI.ComponentReport }, 'codemap' { v290: DRagLint.CLI.CodeMap }, 'form-check' { v300: DRagLint.CLI.FormCheck }, 'form-realign' { v300: DRagLint.CLI.FormRealign }, 'form-colours' { v311: DRagLint.CLI.FormColours }, 'form-remove-container' { v314: DRagLint.CLI.FormRemoveContainer }, 'format-method' { v312: DRagLint.CLI.FormatMethod }, 'undo-change' { v312 FMT312: DRagLint.CLI.UndoChange }, 'font-replace' { v280: DRagLint.CLI.FontReplace }, 'routine-history' { v290: DRagLint.CLI.RoutineHistory }, 'happens-before', 'run-order' { v314: DRagLint.CLI.RunOrder }, 'import-coverage', 'import-tests', 'tests', 'coverage' { v210 N20: DRagLint.CLI.Tests }, 'doc-coverage' { DRagLint.CLI.DocCoverage }, 'code-list' { DRagLint.CLI.CodeList } { v156 W2FRAME: DRagLint.CLI.Metrics / .Sbom / .HappensBefore },
      'site' { v160 FRAME: DRagLint.CLI.Site }, 'explorer' { v200 EXPLFRAME: DRagLint.CLI.Explorer }, 'communities' { v210 G01: DRagLint.CLI.Communities }, 'team-site' { DRagLint.CLI.TeamSite }, 'datamodule' { v167 DATAMOD-1: DRagLint.CLI.DataModule }, 'data' { v167 PIPEMOD-HOST: DRagLint.CLI.Data }]);
  TManifestIO.QuietNoManifest:= SelfParsing or HasSwitch('--quiet') or JsonOutputRequested
    or not MatchStr(Result.Command, NO_MANIFEST_NOTE_VERBS); { GH #31: no lint rules, no lint warning }
  if SelfParsing then Exit;
  LoadConfigDefaults(Result);
  if ParamCount = 0 then
  begin
    Result.ShowHelp:= True;
    Exit;
  end;
  Result.Command:= ParamStr(1);
  if IsHelpToken(Result.Command) then
  begin
    Result.ShowHelp:= True;
    Exit;
  end;
  if Result.Command = '--version' then
  begin
    Result.ShowVersion:= True;
    Exit;
  end;

  // Optional subcommand: ParamStr(2) if it doesn't start with '--'.
  i:= 2;
  { 1.52 FRAME: check-init <QName>, repo <sub-verb>, explain <rule-id>, rules disable|enable (only
    those two words: every other `rules` argument keeps its old meaning) }
  if (MatchText(Result.Command, ['query', 'export', 'workspace', 'selftest', 'manifest', 'check-init', 'repo', 'explain', 'settings'])
      or ((Result.Command = 'rules') and MatchText(ParamStr(2), ['disable', 'enable']))) and (ParamCount >= 2) then
  begin
    A:= ParamStr(2);
    { `not StartsWith('--')` is what made `drag-lint query -h` take '-h' as the
      SUBCOMMAND and never reach the loop below, so the help check there could
      not see it. The verbs with subcommands are the only ones that had this
      third failure shape. }
    if (A <> '') and (not A.StartsWith('--')) and (not IsHelpToken(A)) then
    begin
      Result.SubCommand:= A;
      i:= 3;
    end;
  end;

  while i <= ParamCount do
  begin
    A:= ParamStr(i);
    { HELP WINS, WHEREVER IT APPEARS ON THE LINE. INBOX `per-verb-help-fatals`.

      This check did not exist, so `--help` fell all the way through the chain
      below to the `Unknown argument` raise: EVERY verb answered the single most
      natural discovery move -- `drag-lint lint --help` -- with a
      stack-trace-shaped FATAL and exit 3, which reads as "this verb is broken"
      rather than "help lives elsewhere". `drag-lint --help` with no verb worked
      all along, which is exactly why nothing ever said so.

      The SHORT forms were worse, not merely equal. '-h' and '-?' do not start
      with '--', so the positional-Path branch at the bottom of this chain
      claimed them: `drag-lint lint -h` answered "path does not exist: -h" with
      exit 2 -- an exit code a wrapper script reads as "the verb ran and found
      nothing". That is why this sits at the TOP of the loop and not beside the
      other flag branches.

      Help stays unreachable only behind a flag that CONSUMES the next token
      (`--rule --help` takes --help as the rule id), which is correct.

      EXIT immediately rather than setting the flag and parsing on: once help is
      asked for nothing later on the line can change the answer, and continuing
      could still raise on a neighbouring token -- turning a help request back
      into the FATAL this fixes.

      Routing is deliberately to the WHOLE banner for every verb. Per-verb help
      TEXT is a separate product decision with its own docs-sync cost (a third
      surface for run_docs_sync_guard.ps1 to police); not crashing is not. }
    if IsHelpToken(A) then
    begin
      Result.ShowHelp:= True;
      if (Result.Command = 'menu-tree') or (Result.Command = 'menu-drift') then Result.HelpVerb:= Result.Command;
      Exit;
    end;
    if (A = '--db') and (i < ParamCount) then
    begin
      Inc(i);
      { THE FIRST --db IS THE PRIMARY. Owner ruling 2026-08-25.

        This line used to be an unconditional `Result.DbPath:= ParamStr(i)`, so
        DbPath ended up holding the LAST --db -- every flag overwrote the one
        before it. DbPaths (below) kept them all, in order.

        That made the CLI contradict itself. Verbs reading DbPaths[0] via
        ResolveConsumerDbs -- lint-all, typeat, convert-apply -- treated the
        FIRST --db as primary; verbs reading DbPath -- document, lint-project,
        the exporters -- treated the LAST one as primary. A user passing ONE
        --db list to `document` and `lint-all` could not satisfy both, and the
        visible symptom was a doc-drift finding NO command could clear:
        `document --db A --db B --apply` rendered a resolved call edge from B,
        then `lint-all --db A --db B` graded that block against A and reported
        it stale forever. A resolved edge is contributed ONLY by the primary
        store, never by an extra (extras are searched by NAME), so the two verbs
        could not agree while they disagreed about which store was primary.

        `find-unit` and `resolve-uses` had the same defect in a different dress
        and were fixed in 16456a2 -- there, last-wins made the answer depend on
        flag order the caller had every reason to think commutative, and it
        answered "no such symbol" confidently and wrongly. This is that fix
        generalised to the remaining verbs, which is why the rule is stated once
        here rather than per-verb.

        FIRST, not last, because that is what was already documented
        (docs\AI-USAGE.md: "Repeat --db to search multiple indexes (first one
        wins)") and what the majority of verbs already did. It also matches the
        standing authoritative-set advice, where the project DB is named first
        and the platform library after it.

        OpenExtraStores/OpenExtraStoresExcept exclude AArgs.DbPath, so they
        follow this automatically: the first --db is primary, every later one is
        an extra. A single --db is unaffected in every verb.

        Guard: DLTester DLT.D2b2.DocDriftExtraStores. }
      if Result.DbFromConfig then
      begin
        { the command line replaces a .drag-lint.json "db"; it does not add to it }
        Result.DbPaths     := nil;
        Result.DbFromConfig:= False;
        Result.DbConfigFile:= '';
      end;
      if Length(Result.DbPaths) = 0 then Result.DbPath:= NativePath(ParamStr(i));
      SetLength(Result.DbPaths, Length(Result.DbPaths) + 1);
      Result.DbPaths[High(Result.DbPaths)]:= NativePath(ParamStr(i));
    end
    else if (A = '--library-db') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.LibraryDbs, Length(Result.LibraryDbs) + 1);
      Result.LibraryDbs[High(Result.LibraryDbs)]:= NativePath(ParamStr(i));
    end
    else if (A = '--name') and (i < ParamCount) then begin Inc(i); Result.Name:= ParamStr(i); end  // dl:ok multiple-statements-per-line@09d8 -- REVIEWED 2026-12-25 INT28: one line per option, as the options around it
    else if ((A = '--in') or (A = '--file')) and (i < ParamCount) then begin Inc(i); Result.InFile:= NativeIfPath(FileFromArgs(ParamStr, ParamCount, i)); end  // dl:ok multiple-statements-per-line@2629 -- REVIEWED 2026-12-25 INT28: one line per option, as in the whole table
    else if (A = '--names'     ) and (i < ParamCount) then
    begin
      Inc(i);
      Result.TypeNames:= ParamStr(i);
    end
    else if (A = '--names-file') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NamesFile:= ParamStr(i);
    end
    { NO `--unit` HANDLER HERE. There is exactly one, further down, and it routes
      by Result.Command (document/document-all -> DocUnit, query -> UnitName,
      otherwise -> GhostUnit).

      A second handler was added at this position in 571d006 and, being EARLIER in
      the same else-if chain, shadowed it. Its guards tested Result.SubCommand,
      but `document` and `ghost-check` are COMMANDS, not subcommands, so both
      guards were always true: `--unit` was consumed here, DocUnit was never set,
      and `document --unit` fell through to its usage banner and exit 2. That took
      out 66 battery tests -- the whole autodoc suite -- while every CONTENT
      assertion in them still passed, because the verb never ran at all. }
    else if (A = '--qname') and (i < ParamCount) then
    begin
      Inc(i);
      Result.QName:= ParamStr(i);
    end
    else if (A = '--of') and (i < ParamCount) then { v11 (M1): query ancestors --of }
    begin
      Inc(i);
      Result.OfName:= ParamStr(i);
    end
    else if (A = '--rule') and (i < ParamCount) then
    begin
      Inc(i);
      if (Result.Rule <> '') and (not SameText(Result.Rule, ParamStr(i))) and (Result.RuleConflict = '') then
        Result.RuleConflict:= Result.Rule + ', ' + ParamStr(i);
      Result.Rule:= ParamStr(i);
    end
    else if (A = '--exclude-under') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.ExcludeUnder, Length(Result.ExcludeUnder) + 1);
      Result.ExcludeUnder[High(Result.ExcludeUnder)]:= ParamStr(i);
    end
    else if A = '--deep' then
    begin
      Result.Deep:= True;
      Result.DeepExplicit:= True;
    end
    else if A = '--shallow' then
    begin
      Result.Deep:= False;
      Result.DeepExplicit:= True;
    end
    else if A = '--no-preprocess' then Result.NoPreprocess:= True { PP-Task-9: revert index to raw all-branch parsing }
    else if (A = '--build-config') and (i < ParamCount) then begin Inc(i); Result.BuildConfig:= ParamStr(i); end  // dl:ok multiple-statements-per-line@902e -- REVIEWED 2026-10-26: the ParseArgs one-line value-flag arm shape shared by every sibling arm
    else if (A = '--width') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Width:= ParamStr(i);
    end
    { 1.52 FUSCOPE: usages --scope / --group (before the generic --scope arm, which is doc forget's) }
    else if (A = '--scope') and (Result.Command = 'usages') and (i < ParamCount) then
    begin
      Inc(i);
      Result.UsagesScope:= ParamStr(i);
    end
    else if (A = '--group') and MatchText(Result.Command, ['usages', 'query', 'impact']) and (i < ParamCount) then
    begin
      Inc(i);
      Result.UsagesGroup:= ParamStr(i);
    end
    else if (A = '--project') and (i < ParamCount) then begin Inc(i); Result.ProjectPath:= ProjectFileOf(NativePath(ParamStr(i))); Result.ProjectFromConfig:= False; end  // dl:ok multiple-statements-per-line@7e06 -- REVIEWED 2026-10-25: the ParseArgs one-line value-flag arm shape shared by every sibling arm; X-11 adds the config-flag reset to it
    else if (A = '--also-project') and (i < ParamCount) then
    begin
      Inc(i);
      for var Project in ParamStr(i).Split([';'], TStringSplitOptions.ExcludeEmpty) do Result.AlsoProjects:= Result.AlsoProjects + [ProjectFileOf(NativePath(Project))];
    end
    else if (A = '--rules-dir') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RulesDir:= ParamStr(i);
    end
    else if (A = '--category') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RuleCategory:= ParamStr(i);
    end
    else if (A = '--standard') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RuleStandard:= ParamStr(i);
    end
    else if A = '--labels' then Result.ShowLabels:= True
    else if A = '--disable' then { 2.4 LINTJSON24: as --enable -- a missing / empty value is the empty list }
    begin
      if (i < ParamCount) and not ParamStr(i + 1).StartsWith('--') then
      begin
        Inc(i);
        Result.Disable:= ParamStr(i);
      end;
    end
    else if (A = '--layers') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LayersPath:= ParamStr(i);
    end
    else if A = '--json'    then Result.AsJson:= True
    else if A = '--full'    then Result.Full  := True // refresh-findings: force a full build
    // INBOX 2.3: re-parse every walked file even when path+mtime+sha are
    // unchanged. --no-skip is the name consumers reached for first; both work.
    else if (A = '--force-reparse') or (A = '--no-skip') then Result.ForceReparse:= True
    { The MODE axis. --rebuild IMPLIES --force-reparse: after the wipe every file
      in scope is new to the DB anyway, so the fingerprint gate has nothing left
      to skip -- setting it keeps the two from ever disagreeing about what was
      parsed this run. --recompile sets no behaviour: it names the default. }
    else if A = '--rebuild'   then
    begin
      Result.Rebuild:= True;
      Result.ForceReparse:= True;
    end
    else if A = '--recompile' then Result.Recompile:= True
    // INBOX 2.10: exact name lookups are case-INSENSITIVE by default, because
    // Delphi identifiers are. This restores byte-exact matching for a caller who
    // genuinely wants to distinguish TEdit from tEdit. Set on the storage unit's
    // process-wide switch (see CaseSensitiveLookups) rather than carried in
    // TArgs: every store-opening site would otherwise have to pass it through.
    else if A = '--case-sensitive' then DRagLint.Storage.SQLite.CaseSensitiveLookups:= True
    // INBOX 2.4: no fuzzy suggestions -- zero rows means "no such symbol".
    else if A = '--exact' then Result.ExactOnly:= True
    else if A = '--dry-run' then Result.DryRun:= True
    else if A = '--revoke' then Result.Revoke:= True
    else if A = '--diff' then Result.ShowDiff:= True
    else if A = '--quiet'   then Result.Quiet := True
    else if A = '--no-user-defaults' then { applied at the top of ParseArgs (environment), nothing to record }
    else if A = '--output-encoding' then { = OUTPUT_ENCODING_SWITCH; spelled out for the docs-sync flag scan }
    begin
      var OutEnc: TOutputEncoding;
      if (i = ParamCount) or not TryParseOutputEncoding(ParamStr(i + 1), OutEnc) then
        raise Exception.CreateFmt('%s: expected %s', [OUTPUT_ENCODING_SWITCH, OUTPUT_ENCODING_VALUES]);  // dl:ok raise-bare-exception@755b -- ParseArgs' contract: every bad argument raises Exception, DoRun maps it to exit 3 (cf. --delphi-lsp-bits)
      Inc(i); { the value was applied by Run, before ParseArgs }
    end
    else if (A = '--manifest') and (i < ParamCount) then
      Inc(i) { every verb: applied by Run, before ParseArgs (ApplyManifestSwitch) }
    else if A = '--no-locals' then Result.NoLocals:= True
    else if A = '--lint-third-party' then Result.LintThirdParty:= True
    else if A = '--no-tips' then Result.NoTips:= True  { 2.10 LEGACY300 }
    else if (A = '--own-root') and (i < ParamCount) then
    begin
      Inc(i);
      Result.OwnRoots:= Result.OwnRoots + [ParamStr(i)];
    end
    else if A = '--no-stand-down' then Result.NoStandDown:= True
    else if A = '--timings' then Result.Timings:= True
    else if A = '--no-budget' then Result.NoBudget:= True  { 1.52 BUDGET (D9): lint / lint-all without the per-rule time budget }
    else if (A = '--notices-file') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NoticesFile:= ParamStr(i);
    end
    { 2.4 META24: run notices leave the findings array }
    else if A = '--notices-in-findings' then Result.NoticesInFindings:= True { 2.4 META24: the 2.3 shape, kept until a later release }
    else if (Result.Command = TEAM_EXPORT_VERB) and (A = '--revision') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Team.Revision:= ParamStr(i);
    end
    else if (Result.Command = TEAM_EXPORT_VERB) and (A = '--branch') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Team.Branch:= ParamStr(i);
    end
    else if (Result.Command = TEAM_EXPORT_VERB) and (A = '--commit-time') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Team.CommitTime:= ParamStr(i);
    end
    else if (Result.Command = TEAM_EXPORT_VERB) and (A = '--author') then Result.Team.Author:= True
    else if (Result.Command = TEAM_EXPORT_VERB) and (A = '--no-messages') then Result.Team.NoMessages:= True
    else if (Result.Command = PR_REPORT_VERB) and (A = '--base') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PrBase:= ParamStr(i);
    end
    else if (Result.Command = PR_REPORT_VERB) and (A = '--previous') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PrPrevious:= ParamStr(i);
    end
    else if (Result.Command = PR_REPORT_VERB) and (A = '--min-new-coverage') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PrMinCoverage:= ParamStr(i);
    end
    else if (A = '--shared-db') and (i < ParamCount) then
    begin
      { lint-all only: a verb that accepted and ignored it would read as "judged". }
      if Result.Command <> 'lint-all' then raise Exception.Create(UNKNOWN_ARG_PREFIX + A + ' (lint-all only)');  // dl:ok raise-bare-exception@2522 -- the handler in Run matches this prefix for the unknown-flag reason, like the raise at the end of this chain
      Inc(i);
      Result.SharedDbs:= Result.SharedDbs + [ParamStr(i)];
    end
    else if (A = '--companion-db') and (i < ParamCount) and (Result.Command = 'lint-all') then { 2.10; another verb: an unknown flag }
    begin
      Inc(i);
      Result.CompanionDbs:= Result.CompanionDbs + [ParamStr(i)];
    end
    else if A = '--document-third-party' then Result.DocumentThirdParty:= True
    else if (A = '--scan-libraries') or (A = '--scan-libraries-win') then Result.ScanLibraries:= True // Win32 + Win64 (--scan-libraries is the back-compat alias)
    else if A = '--scan-libraries-all' then
    begin
      Result.ScanLibraries   := True;
      Result.ScanLibrariesAll:= True; // every registered platform
    end
    else if A = '--watch' then Result.Watch:= True
    else if A = '--open'  then Result.Open := True
    else if (A = '--interval') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Interval:= StrToIntDef(ParamStr(i), 5);
    end
    else if (A = '--format') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Format:= ParamStr(i);
    end
    else if (A = '--fail-on') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FailOn:= ParamStr(i);
    end
    else if (A = '--baseline') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Baseline:= ParamStr(i);
    end
    else if (A = '--write-baseline') and (i < ParamCount) then
    begin
      Inc(i);
      Result.WriteBaseline:= ParamStr(i);
    end
    else if (A = '--counterpart-db') and (i < ParamCount) then  { 1.69 SONAR-4: lint-all sent-not-handled }
    begin
      Inc(i);
      Result.CounterpartDb:= ParamStr(i);
    end
    { v156 W2FRAME: lint-all --changed-since <rev>; read by DRagLint.CLI.ChangedSince (lane VCS-1) }
    else if (A = '--changed-since') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ChangedSince:= ParamStr(i);
    end
    { v156 W2FRAME: --place <list> on query --name / --text and find-unit (lane TS-N, DRagLint.Query.PlaceRows).
      query --concept reads the same value from ParamStr (DRagLint.Query.ConceptRepo, lane CON-Q). }
    else if (A = '--place') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Place:= ParamStr(i);
    end
    else if A = '--compile'      then Result.TreeCompile  := True
    else if A = '--with-rules'   then Result.TreeWithRules:= True
    else if (A = '--config') and (i < ParamCount) then
    begin
      Inc(i);
      { --config is shared: lint/lint-all/check-ast read ConfigPath (drag-lint-lint.json);
        index/workspace/reconcile/library-drift/selftest read WorkspaceConfig (the manifest).
        A single CLI run targets one command, so populating both is harmless. }
      Result.ConfigPath     := ParamStr(i);
      Result.WorkspaceConfig:= ParamStr(i);
    end
    { 2.4 LINTJSON24: the RTL's ParamStr drops an empty argument, so --enable '' reaches this loop as a bare --enable. A
      value that is the next flag (or no value at all) is the empty list: --enable stays empty and the flag after it is not
      consumed (it used to be swallowed as the list, losing --json, or died as "Unknown argument: --enable"). }
    else if A = '--enable' then
    begin
      if (i < ParamCount) and not ParamStr(i + 1).StartsWith('--') then
      begin
        Inc(i);
        Result.Enable:= ParamStr(i);
      end;
    end
    else if (A = '--profile') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Profile:= ParamStr(i);
    end
    else if (A = '--taint-profile') and (i < ParamCount) then begin Inc(i); Result.TaintProfile:= ParamStr(i); end  // dl:ok multiple-statements-per-line@fc0e -- REVIEWED 2026-12-23 FPFIX24-5B: one flag of the ParseArgs chain, written as every sibling flag is; flag names are case-sensitive on purpose
    else if (A = '--codepage') and (i < ParamCount) and (Result.Command = 'index') then
    begin
      Inc(i);
      Result.CodePage:= ParamStr(i);
    end
    else if (A = '--code-pages') and (Result.Command = 'info') then Result.CodePages:= True
    else if (A = '--target-compiler') and (i < ParamCount) then
    begin
      Inc(i);
      Result.TargetCompiler:= ParamStr(i);
    end
    else if (A = '--with-report') and (Result.Command = 'graph') then Result.GraphReport:= True
    else if (A = '--members') and (Result.Command = 'graph') then Result.GraphMembers:= True
    else if (A = '--communities') and (Result.Command = 'graph') then Result.GraphCommunities:= True
    else if (A = '--interactive') and (Result.Command = 'graph') then Result.GraphInteractive:= True
    else if (A = '--node-limit') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphNodeLimit:= ParamStr(i);
    end
    else if (A = '--community') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphCommunityScope:= ParamStr(i);
    end
    else if (A = '--symbol-budget') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphSymbolBudget:= ParamStr(i);
      end
    else if (A = '--no-rationale-mask') and (Result.Command = 'graph') then Result.GraphNoMask:= True
    else if (A = '--rationale-max') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphRationaleMax:= ParamStr(i);
    end
    else if (A = '--rationale') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphRationale:= ParamStr(i);
    end
    else if (A = '--with-docs') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphDocs:= ParamStr(i);
    end
    else if (A = '--level') and (Result.Command = 'graph') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GraphLevel:= ParamStr(i);
    end
    else if ((A = '--output') or (A = '--out') or (A = '--report')) and (i < ParamCount) then
    begin
      Inc(i);
      Result.Output:= ParamStr(i);
    end
    else if (A = '--output-dir') and (i < ParamCount) then
    begin
      Inc(i);
      Result.OutputDir:= ParamStr(i);
    end
    else if (A = '--render') and (i < ParamCount) then begin Inc(i); Result.RenderDir:= ParamStr(i); end  // dl:ok multiple-statements-per-line@01f8 -- REVIEWED 2026-12-12 FIX-INT1: one line per flag, the shape of every other row of this parser table
    else if A = '--include-external' then Result.IncludeExternal:= True
    else if A = '--all-sources'      then Result.AllSources     := True
    // NOTE: --edges is parsed once, near --resolve-uses/--causes (originally
    // for 'cycles'); deps-report reuses that same Result.Edges field.
    else if A = '--all'              then Result.IndexAll       := True
    else if A = '--fresh'            then Result.Fresh          := True
    else if (A = '--fresh-into') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FreshInto:= ParamStr(i);
    end
    else if A = '--sequential'       then Result.FreshSequential:= True
    else if A = '--no-keep'          then Result.FreshNoKeep    := True
    else if (A = '--progress-sec') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FreshProgressSec:= StrToIntDef(ParamStr(i), 0);
    end
    else if A = '--prune'            then Result.Prune          := True
    else if A = '--no-prune'         then Result.NoPrune        := True
    else if (A = '--only-type') and (i < ParamCount) then
    begin
      Inc(i);
      for var TP in ParamStr(i).Split([',']) do
      begin
        var TT:= Trim(TP);
        if TT <> '' then Result.OnlyTypes:= Result.OnlyTypes + [TT];
      end;
    end
    else if (A = '--only') and (i < ParamCount) then
    begin
      Inc(i);
      // Split comma-separated section names, trim each, skip empties.
      var Parts:= ParamStr(i).Split([',']);
      for var P in Parts do
      begin
        var T:= Trim(P);
        if T <> '' then
        begin
          SetLength(Result.OnlySections, Length(Result.OnlySections) + 1);
          Result.OnlySections[High(Result.OnlySections)]:= T;
        end;
      end;
    end
    else if (A = '--exclude') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.ExcludeGlobs, Length(Result.ExcludeGlobs) + 1);
      Result.ExcludeGlobs[High(Result.ExcludeGlobs)]:= ParamStr(i);
    end
    else if (A = '--include-only') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.IncludeOnlyGlobs, Length(Result.IncludeOnlyGlobs) + 1);
      Result.IncludeOnlyGlobs[High(Result.IncludeOnlyGlobs)]:= ParamStr(i);
    end
    else if A = '--use-ignore'    then Result.UseIgnore:= True  { now the default; kept so existing scripts still parse }
    else if A = '--no-use-ignore' then Result.UseIgnore:= False { PHASE C B5 opt-out }
    else if A = '--no-sql-ms'  then Result.NoSqlMS  := True
    else if (A = '--jobs') and (i < ParamCount) then
    begin
      Inc(i);
      Result.JobsText:= ParamStr(i);
      Result.Jobs:= StrToIntDef(Result.JobsText, 0);
    end
    else if A = '--force32' then Result.Force32:= True
    else if (A = '--size-guard-mb') and (i < ParamCount) then
    begin
      Inc(i);
      Result.SizeGuardMB:= StrToIntDef(ParamStr(i), 0);
      Result.SizeGuardMBSet:= True;
    end
    else if (A = '--workers') and (i < ParamCount) then
    begin
      Inc(i);
      Result.WorkersText:= ParamStr(i);
      SetEnvironmentVariable(INDEX_WORKERS_ENV, PChar(Result.WorkersText)); { 1.71 PARWALK: the process and its index children }
    end
    else if (A = '--max-file-kb') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxFileKB:= StrToIntDef(ParamStr(i), 2048);
      Result.MaxFileKBSet:= True;
    end
    else if (A = '--connection') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FbConnection:= ParamStr(i);
    end
    else if (A = '--limit') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Limit     := StrToIntDef(ParamStr(i), 50);
      Result.LimitGiven:= True;
    end
    else if (A = '--max-rows') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxRows:= StrToIntDef(ParamStr(i), 0);
    end
    else if (A = '--name-like') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NameLike:= ParamStr(i);
    end
    else if (A = '--seconds') and (i < ParamCount) then
    begin
      Inc(i);
      Result.HoldSeconds:= StrToIntDef(ParamStr(i), 0);
      { 0 stands for "not given": a typed 0, a negative or a word used to hold for the default time }
      if Result.HoldSeconds < 1 then
        raise Exception.CreateFmt('--seconds must be a whole number of seconds, 1 or more, got: %s', [ParamStr(i)]);  // dl:ok raise-bare-exception@6c49 -- INT37: ParseArgs answers every bad argument with Exception; the caller prints the message and ends with code 3
    end
    else if A = '--resume' then Result.Resume:= True
    else if A = '--status' then Result.StatusOnly:= True
    else if (A = '--owner') and (i < ParamCount) then
    begin
      Inc(i);
      Result.HoldOwner:= ParamStr(i);
    end
    else if (A = '--exe-dir') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ExeDir   := ParamStr(i);
      Result.ExeDirSet:= True;
    end
    else if (A = '--wait') and (i < ParamCount) then
    begin
      Inc(i);
      Result.WaitSeconds:= StrToIntDef(ParamStr(i), -1);
      if Result.WaitSeconds < 0 then
        raise Exception.CreateFmt('--wait must be a whole number of seconds, 0 or more (0 = ask once, do not wait), got: %s', [ParamStr(i)]);  // dl:ok raise-bare-exception@1ad0 -- ParseArgs' contract: every bad argument raises Exception, DoRun maps it to exit 3 (cf. --merge-budget-ms)
      Result.WaitGiven:= True;
    end
    else if (A = '--stall-exit-min') and (i < ParamCount) then
    begin
      Inc(i);
      Result.StallExitMin:= TimeFlagValue(A, ParamStr(i), 'minutes');
    end
    else if A = '--force' then Result.ForceKill:= True
    else if (A = '--query') and (i < ParamCount) then
    begin
      Inc(i);
      Result.SqlQuery:= ParamStr(i);
    end
    else if (A = '--timeout-ms') and (i < ParamCount) then
    begin
      Inc(i);
      Result.TimeoutMs:= StrToIntDef(ParamStr(i), 0);
      if Result.TimeoutMs < 1 then Result.TimeoutMs:= -1; // given and no time; 0 = not given
    end
    else if (A = '--term') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Term:= ParamStr(i);
    end
    else if A = '--list'  then Result.WikiList := True
    else if A = '--check' then Result.WikiCheck:= True
    else if (A = '--by') and (i < ParamCount) then
    begin
      Inc(i);
      Result.SortBy:= ParamStr(i);
    end
    else if (A = '--doc-tag') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocTag:= ParamStr(i);
    end
    else if (A = '--doc-contains') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocContains:= ParamStr(i);
    end
    else if (A = '--decl-contains') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DeclContains:= ParamStr(i);
    end
    else if (A = '--no-docs') then Result.NoDocs:= True
    else if (A = '--kind') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Kind:= ParamStr(i);
    end
    else if (A = '--public') then Result.PublicOnly:= True
    else if (A = '--depth') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Depth     := StrToIntDef(ParamStr(i), Result.Depth); { unparsable keeps the default }
      Result.DepthGiven:= True;
      Result.DepthRaw  := ParamStr(i);
    end
    // 1.20.6 (T2e): progress lines on stderr -- ONLY the two tree-expanding
    // verbs take it; on every other verb (convert-apply / convert-validate
    // above all) it falls through to the Unknown-argument raise, exit 3.
    // As the LAST argument (no value) it is given-but-empty, which
    // ResolveProgressInterval rejects with exit 2 like any bad value (T2i).
    else if (A = '--progress-interval') and
      ((Result.Command = 'proptree') or (Result.Command = 'convert-scaffold')) then
    begin
      Result.ProgressIntervalGiven:= True;
      Result.ProgressIntervalRaw  := '';
      if i < ParamCount then
      begin
        Inc(i);
        Result.ProgressIntervalRaw:= ParamStr(i);
      end;
    end
    else if A = '--include-impl'   then Result.IncludeImpl   := True
    else if A = '--full-surface'   then Result.FullSurface   := True
    else if A = '--all-visibility' then Result.AllVisibility := True
    else if A = '--coverage'       then Result.WiringCoverage:= True
    else if (A = '--context') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ContextLines:= StrToIntDef(ParamStr(i), 0);
    end
    else if A = '--resolved' then Result.Resolved:= True // v14 (D5 T8): find-callers --resolved
    else if A = '--only-project' then Result.OnlyProject:= True // 2.7 FLOW28: flow leaves out what is outside the project
    else if (A = '--min-confidence') and (i < ParamCount) then // 2.8 FLOW28
    begin
      Inc(i);
      Result.MinConfidence:= ParamStr(i);
    end
    else if A = '--deadlocks' then Result.Deadlocks:= True // 2.9 DEADLOCK29: flow
    else if A = '--run-time' then Result.RunTimeLinks:= True // 2.8 FLOW28: call-path
    else if A = '--unused-files' then Result.UnusedFiles:= True // 2.13 FLOW314: reconcile-project
    else if A = '--candidates' then Result.Candidates:= True // 2.8 query border-links: likely protocols
    else if A = '--meaning' then Result.Meaning:= True // 2.14 TREEREP314: diff
    else if A = '--calls-only' then Result.CallsOnly:= True // 1.68 READ168: tree / path verbs skip address edges
    else if A = '--dl-only' then  // 2.2 LSPS7P: read verbs hide lsp edges (OpenReadOnlyStore)
    begin
      Result.DlOnly:= True;
      GDlOnlyRead:= True;
      GDlOnlyEdgeShadow:= True; { 2.2 LSPLINT: lint, lint-all and charts read DL edges alone too }
    end
    else if A = '--rw' then Result.UsagesRw:= True
    else if (A = '--receiver-type') and (i < ParamCount) then // 1.65 T14: find-callers
    begin
      Inc(i);
      Result.ReceiverType:= ParamStr(i);
    end
    else if (A = '--region') and (i < ParamCount) then // 1.65 T13: query regions
    begin
      Inc(i);
      Result.RegionFilter:= ParamStr(i);
    end
    // v14 (D5 T11): call-path / callgraph traversal flags.
    else if (A = '--from') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CallFrom:= ParamStr(i);
    end
    else if (A = '--max-depth') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxDepth:= StrToIntDef(ParamStr(i), 20);
    end
    else if (A = '--direction') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Direction:= ParamStr(i);
    end
    else if A = '--no-to-persistent' then Result.ToPersistent:= False // proptree: climb past TPersistent/TObject
    else if A = '--refs-as-leaves' then Result.RefsAsLeaves:= True // proptree: TComponent-typed props are reference leaves
    else if A = '--no-write-back' then Result.NoWriteBack:= True // proptree: accepted, without effect
    else if (A = '--min-visibility') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MinVisibility:= ParamStr(i);
    end // proptree/2: --min-visibility published|public
    else if (A = '--surface') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Surface:= ParamStr(i);
    end // convert-scaffold (Task 5): --surface dfm|pas
    else if A = '--only-used' then Result.OnlyUsed:= True // convert-scaffold
    else if A = '--all-paths' then Result.AllPaths:= True // convert-scaffold
    else if (A = '--rules') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RulesFile:= ParamStr(i);
    end // convert-validate: rules DSL file
    else if (A = '--append') then Result.AppendOut:= True // glyph-vacuum: merge into --output
    else if A = '--glyph-stitch' then Result.GlyphStitch:= True // convert-apply, convert-validate: realise G-links
    else if (A = '--castlib') and (i < ParamCount) then // convert-*: .castlib (class + enum casts)
    begin
      Inc(i);
      Result.CastLibFile:= ParamStr(i);
    end
    else if (A = '--from-block') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FromBlockFile:= ParamStr(i);
    end // convert-reemit: F DFM object block file
    else if A = '--no-reconcile-uses' then Result.NoReconcileUses:= True // convert-apply (C9): no uses reconciliation
    else if A = '--no-reindex' then Result.NoReindex:= True // convert-apply (C9): skip the post-apply project-DB refresh
    else if (A = '--progress') and (Result.Command = 'convert-apply') then Result.UnitProgress:= True // 1.33.0 G1: per-unit stderr lines
    else if (A = '--raise-encoding') and (i < ParamCount) and (Result.Command = 'convert-apply') then // 1.34.1 E2: repeatable "<path>=utf8-bom"
    begin
      Inc(i);
      Result.RaiseEncoding:= Result.RaiseEncoding + [ParamStr(i)];
    end
    else if (A = '--old-platform-db') and (i < ParamCount) and (Result.Command = 'convert-apply') then // 1.43 ENUMMAP: repeatable
    begin
      Inc(i);
      Result.OldPlatformDbs:= Result.OldPlatformDbs + [ParamStr(i)];
    end
    else if A = '--no-warn-unlinked' then Result.NoWarnUnlinked:= True // convert-apply: silence the per-(type,property) unlinked warnings; the json count stays
    else if A = '--print-parsed' then Result.PrintParsed:= True // convert-validate: dump parsed rules
    else if (A = '--task') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Task:= ParamStr(i);
      // Parse "verb qname" or just "qname".
      // Recognized verbs: modify, inspect, refactor, delete, extend.
      var SpPos:= Pos(' ', Result.Task);
      if SpPos > 0 then
      begin
        var FirstToken:= LowerCase(Copy(Result.Task, 1, SpPos - 1));
        if (FirstToken = 'modify') or (FirstToken = 'inspect') or (FirstToken = 'refactor') or (FirstToken = 'delete') or (FirstToken = 'extend') then
        begin
          Result.Verb:= FirstToken;
          Result.BundleQName:= Trim(Copy(Result.Task, SpPos + 1, MaxInt));
        end
        else
        begin
          Result.Verb:= 'modify';
          Result.BundleQName:= Result.Task;
        end;
      end
      else
      begin
        Result.Verb:= 'modify';
        Result.BundleQName:= Result.Task;
      end;
    end // if
    else if (A = '--max-callers') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxCallers:= StrToIntDef(ParamStr(i), 5);
    end
    else if (A = '--max-body-tokens') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxBodyTokens:= StrToIntDef(ParamStr(i), CONTEXT_BODY_TOKEN_CAP);
    end
    else if (A = '--n') and (i < ParamCount) then
    begin
      Inc(i);
      Result.BenchN:= StrToIntDef(ParamStr(i), 20);
    end
    else if (A = '--to') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RenameTo:= ParamStr(i);
    end
    else if A = '--no-backup' then Result.NoBackup:= True
    else if A = '--no-create' then Result.NoCreate:= True
    // 2.1 F01: refactor-preview/1 -- only the verbs that print it accept it (any other verb: unknown argument, exit 3)
    else if (A = '--preview-json') and MatchText(Result.Command, PREVIEW_JSON_VERBS) then Result.PreviewJson:= True
    // cycles --fix
    else if (A = '--cycle') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FixCycle:= StrToIntDef(ParamStr(i), 0);
      Result.FixCycleGiven:= True;
    end
    else if (A = '--part') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FixPart:= LowerCase(ParamStr(i));
    end
    else if A = '--no-compile' then Result.NoCompile:= True
    else if A = '--compile-gate' then Result.CompileGate:= True
    else if A = '--no-compile-gate' then Result.NoCompileGate:= True
    else if (A = '--verify-edits') and MatchText(Result.Command, ['rename', 'lint']) then Result.VerifyEdits:= True
    else if (A = '--verify-strict') and MatchText(Result.Command, ['rename', 'lint']) then
    begin
      Result.VerifyEdits:= True;
      Result.VerifyStrict:= True;
    end
    else if (A = '--shadow-out') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ShadowOut:= ParamStr(i);
    end
    else if (A = '--rsvars') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CycleRsVars:= ParamStr(i);
    end
    else if A = '--ctor-wide' then SetCycleCtorWide(True) // cycles --plan / --fix: the wider constructor-inversion whitelist; process-wide, default off
    else if A = '--build-in-project' then GBuildInProject:= True // every command with a check build; process-wide, default off
    else if (A = '--reindex-limit') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ReindexLimit:= ParamStr(i);
    end
    else if (A = '--build-timeout') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CycleBuildTimeout:= ParamStr(i);
      if Result.Command <> 'cycles' then TimeFlagValue(A, ParamStr(i), 'seconds', CMaxBuildTimeoutS); // cycles --fix has its own refusal, also in its JSON
    end
    // v0.69 D2a: rename --kind param positional args
    // Note: --kind  already parsed into Result.Kind   (line ~638)
    //       --file  already parsed into Result.InFile (line ~433)
    else if (A = '--line') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RefLine:= StrToIntDef(ParamStr(i), 0);
    end
    else if (A = '--col' ) and (i < ParamCount) then
    begin
      Inc(i);
      Result.RefCol := StrToIntDef(ParamStr(i), 0);
    end
    // v0.84: extract-method --from-line/--to-line (1-based, inclusive)
    else if (A = '--from-line') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FromLine:= StrToIntDef(ParamStr(i), 0);
    end
    else if (A = '--to-line'  ) and (i < ParamCount) then
    begin
      Inc(i);
      Result.ToLine  := StrToIntDef(ParamStr(i), 0);
    end
    // AutoFix Chunk 1 (Task 3): single-finding fix targeting (lint --fix)
    else if (A = '--fix-line') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FixLine:= StrToIntDef(ParamStr(i), 0);
    end
    else if (A = '--fix-rule') and (i < ParamCount) then
    begin
      Inc(i);
      Result.FixRule:= ParamStr(i);
    end
    else if (A = '--class') and MatchText(Result.Command, ['extract-interface', 'extract-superclass']) and (i < ParamCount) then
    begin
      Inc(i);
      Result.EiClass:= ParamStr(i);
    end
    else if (A = '--members') and MatchText(Result.Command, ['extract-interface', 'extract-superclass']) and (i < ParamCount) then
    begin
      Inc(i);
      Result.EiMembers:= ParamStr(i);
    end
    else if (A = '--retype-consumer') and (Result.Command = 'extract-interface') and (i < ParamCount) then
    begin
      Inc(i);
      Result.EiRetype:= ParamStr(i);
    end
    else if (A = '--own-unit') and (Result.Command = 'extract-interface') and (i < ParamCount) then
    begin
      Inc(i);
      Result.EiOwnUnit:= ParamStr(i);
    end
    else if (A = '--base-unit') and (Result.Command = 'extract-superclass') and (i < ParamCount) then
    begin
      Inc(i);
      Result.EiOwnUnit:= ParamStr(i);  { 2.2 REFLIM: the new unit of the base class; shares extract-interface's field }
    end
    else if A = '--reparent-interfaced' then Result.EiReparent:= True
    else if A = '--reparent-interfaced=norefcount' then
    begin
      Result.EiReparent:= True;
      Result.EiNoRefCount:= True;
    end
    else if A = '--defer' then Result.LiDefer:= True
    else if (A = '--add') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CsAdd:= ParamStr(i);
    end
    else if (A = '--remove') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CsRemove:= ParamStr(i);
    end
    else if (A = '--position') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CsPosition:= ParamStr(i);
    end
    else if A = '--keep-default' then Result.CsKeepDefault:= True
    else if (A = '--routine') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NpRoutine:= ParamStr(i);
    end
    else if (A = '--param') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NpParam:= ParamStr(i);
    end
    else if A = '--show-bound' then Result.NpShowBound:= True
    else if (A = '--to-unit') and (i < ParamCount) and (Result.Command = 'move-member') then
    begin
      Inc(i);
      Result.MmToUnit:= ParamStr(i);
    end
    else if (A = '--to-class') and (i < ParamCount) and (Result.Command = 'move-member') then
    begin
      Inc(i);
      Result.MmToClass:= ParamStr(i);
    end
    else if (A = '--via') and (i < ParamCount) and (Result.Command = 'move-member') then
    begin
      Inc(i);
      Result.MmVia:= ParamStr(i);
    end
    else if (A = '--widen-visibility') and (Result.Command = 'move-member') then Result.MmWiden:= True
    else if A = '--fix-naming' then Result.FixNaming:= True
    else if (A = '--stand-in-for') and (i < ParamCount) then
    begin
      Inc(i);
      Result.StandInFor:= ParamStr(i);
    end
    else if A = '--project-rules' then Result.ProjectRules:= True
    else if A = '--include-private' then Result.IncludePrivate:= True
    else if (A = '--target') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Target:= ParamStr(i);
    end
    else if A = '--uses' then Result.IfrUses:= True
    else if (A = '--signature') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CoSignature:= ParamStr(i);
      Result.CoSigGiven:= True;
    end
    else if (A = '--body-args') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CoBodyArgs:= ParamStr(i);
    end
    else if (A = '--max-sites') and (i < ParamCount) then
    begin
      Inc(i);
      Result.IfrMaxSites:= StrToIntDef(ParamStr(i), -1);
    end
    else if A = '--include-library' then Result.IncludeLibrary:= True
    else if A = '--all-projects' then Result.AllProjects:= True
    else if (A = '--add-project') and (i < ParamCount) then
    begin
      Inc(i);
      Result.AddProjectNames:= Result.AddProjectNames + [NativeIfPath(ParamStr(i))];
    end
    else if (A = '--shadow') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Shadow:= ParamStr(i);
    end
    else if (A = '--in-place') and (Result.Command = 'ghost-check') then Result.GhostInPlace:= True
    else if A = '--resolve-uses'  then Result.ResolveUsesFlag:= True
    else if A = '--edges'         then Result.Edges          := True
    else if A = '--causes'        then Result.Causes         := True
    else if A = '--plan'          then Result.Plan           := True
    else if A = '--f2047'         then Result.F2047          := True
    else if A = '--hub'           then Result.Hub            := True
    else if A = '--hub-surface'   then Result.HubSurface     := True
    else if A = '--no-hub-surface' then Result.NoHubSurface  := True
    else if A = '--apply'         then Result.Apply          := True
    else if A = '--fix'           then Result.Fix            := True
    else if A = '--remove-unused' then Result.RemoveUnused   := True
    else if A = '--with-dfm'      then Result.WithDfm        := True
    else if (A = '--platform') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CheckPlatform:= ParamStr(i);
    end
    else if (A = '--framework') and (i < ParamCount) then
    begin
      Inc(i);
      Result.TestFramework:= ParamStr(i);
    end
    else if (A = '--yadf-path') and (i < ParamCount) then
    begin
      Inc(i);
      Result.YadfPath:= ParamStr(i);
    end
    else if (A = '--unproved') and (i < ParamCount) then
    begin
      Inc(i);
      Result.UnprovedOut:= ParamStr(i);
    end
    else if (A = '--registry') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RegistryDir:= ParamStr(i);
    end
    else if (A = '--root') and (i < ParamCount) then
    begin
      Inc(i);
      if (Result.Command = 'selftest') or (Result.Command = 'library-drift') or (Result.Command = 'glyph-vacuum') then
      begin
        SetLength(Result.Roots, Length(Result.Roots) + 1);
        Result.Roots[High(Result.Roots)]:= ParamStr(i);
      end
      else Result.RootForm:= ParamStr(i);
    end
    else if (Result.Command = 'typeat') and (Result.Position = '') and (not A.StartsWith('--')) then Result.Position:= A
    else if ((Result.Command = 'compile-check') or (Result.Command = 'ghost-check') or (Result.Command = 'ghost-recover'))
            and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if ((Result.Command = 'check-unit') or (Result.Command = 'uses-audit') or (Result.Command = 'uses-fix')) and (Result.Target = '') and (not A.StartsWith('--')) then
      Result.Target:= A
    else if (Result.Command = 'verify-edit') and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if (Result.Command = 'check-ast') and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if (Result.Command = 'dump-refs') and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if (Result.Command = 'format'   ) and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if (Result.Command = 'allow'    ) and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    { ALLOWREASON (2.2): a second bare word after allow's file is never an argument of the verb. It used to be taken as the
      scan path and dropped without a word, so a caller whose shell split `--reason "a, b"` into `a,` and `b` (PowerShell
      array splatting) got a shortened reason and no hint. Say so on stderr; the run itself carries on unchanged. }
    else if (Result.Command = 'allow') and (not A.StartsWith('--')) then
      Writeln(ErrOutput, Format('drag-lint: warning: allow ignored the extra argument "%s". A value with spaces or commas ' +
        'must reach the engine as ONE argument: quote it (--reason "a, b, c"); in PowerShell pass it as a single array element.', [A]))
    else if (Result.Command = 'workspace') and (Result.SubCommand = 'add') and (Result.Target = '') and (not A.StartsWith('--')) then Result.Target:= A
    else if (A = '--dir') and (i < ParamCount) then begin Inc(i); Result.Path:= NativeIfPath(ParamStr(i)); Result.PathFromConfig:= False; end  // dl:ok multiple-statements-per-line@0219 -- REVIEWED 2026-10-25: the ParseArgs one-line value-flag arm shape shared by every sibling arm; W5-C adds the config-flag reset to it
    else if (A = '--parent-pid') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ParentPid:= Cardinal(StrToInt64Def(ParamStr(i), 0));
    end
    { v1.7 Task 1: LSP merge proxy. --delphi-lsp names the child to spawn and
      exists chiefly so the guard can substitute a stub server; without it the
      relay could only be tested against a real RAD Studio install, which is
      the one environment where a failure costs the owner their working day. }
    else if A = '--proxy' then Result.LspProxy:= True
    else if A = '--no-project-settings' then Result.LspNoProjectSettings:= True
    else if (A = '--delphi-lsp') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LspDelphiExe:= ParamStr(i);
    end
    else if (A = '--trace') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LspTraceFile:= ParamStr(i);
    end
    else if (A = '--delphi-lsp-bits') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LspDelphiBits:= StrToIntDef(ParamStr(i), 0);
      if (Result.LspDelphiBits <> DRagLint.LSP.Proxy.LSP_BITS_32) and (Result.LspDelphiBits <> DRagLint.LSP.Proxy.LSP_BITS_64) then
        raise Exception.CreateFmt('--delphi-lsp-bits must be 32 or 64, got: %s', [ParamStr(i)]);  // dl:ok raise-bare-exception@feb5 -- ParseArgs' contract: every bad argument raises Exception, DoRun maps it to exit 3 (cf. the Unknown argument raise)
    end
    else if A = '--merge-diagnostics' then Result.LspMergeDiagnostics:= True
    else if A = '--merge-completion' then Result.LspMergeCompletion:= True
    else if A = '--merge-hover' then Result.LspMergeHover:= True
    else if A = '--merge-definition' then Result.LspMergeDefinition:= True
    else if A = '--merge-navigation' then Result.LspMergeNavigation:= True
    else if A = '--full-rules' then Result.LspFullRules:= True
    else if A = '--typefacts-on-save' then Result.LspTypeFactsOnSave:= True
    else if (A = '--typefacts-budget-ms') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LspTypeFactsBudgetMs:= StrToIntDef(ParamStr(i), -1);
      if Result.LspTypeFactsBudgetMs < 0 then
        raise Exception.CreateFmt('--typefacts-budget-ms must be a non-negative whole number of milliseconds, got: %s', [ParamStr(i)]);  // dl:ok raise-bare-exception@f3b0 -- REVIEWED 2026-12-21 LZ22-2: ParseArgs contract: every bad argument raises Exception, DoRun maps it to exit 3 (cf. --merge-budget-ms)
    end
    else if A = '--no-exception-facts' then Result.LspNoExceptionFacts:= True
    else if (A = '--merge-budget-ms') and (i < ParamCount) then
    begin
      Inc(i);
      Result.LspMergeBudgetMs := StrToIntDef(ParamStr(i), -1);
      if Result.LspMergeBudgetMs < 0 then
        raise Exception.CreateFmt('--merge-budget-ms must be a non-negative whole number of milliseconds, got: %s', [ParamStr(i)]);  // dl:ok raise-bare-exception@aeb0 -- ParseArgs' contract: every bad argument raises Exception, DoRun maps it to exit 3 (cf. --delphi-lsp-bits)
      Result.LspMergeBudgetSet:= True;
    end
    else if A = '--resolve-only' then Result.ResolveOnly:= True
    else if A = '--require-library' then Result.RequireLibrary:= True
    else if (A = '--wait-library') and (i < ParamCount) then
    begin
      Inc(i);
      Result.WaitLibraryMin:= TimeFlagValue(A, ParamStr(i), 'minutes');
    end
    else if (A = '--rule-cache-warm') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RuleCacheWarm:= LowerCase(ParamStr(i));
    end
    else if A = '--detached' then Result.WarmDetached:= True
    { LSP TRANSPORT FLAGS -- ACCEPTED AND IGNORED, NOT REJECTED.
      vscode-languageclient appends a transport flag to argv from the client's
      `transport:` declaration (node/main.js: `args.push('--stdio')`), so the
      VS Code extension launches `drag-lint lsp --stdio` even though its own
      args array is just ['lsp']. ParseArgs' strict catch-all killed the process
      during arg parsing, before the `lsp` command was ever dispatched -- so the
      client got EPIPE, retried, and latched its circuit breaker after five
      tries. The extension has therefore NEVER completed a start since it landed
      on 2026-08-11; commit 587546e did not cause that, it only moved the fatal
      off stdout so the message became readable.

      stdio is the only transport this server implements, so the flag is a
      truthful no-op. Accepting it here fixes every already-installed extension
      build without republishing a .vsix, and matches how most LSP servers
      behave. --clientProcessId is accepted for the same reason: several clients
      append it unconditionally. --node-ipc/--pipe/--socket are deliberately NOT
      accepted -- this server cannot speak them, and silently ignoring a
      transport it will not honour would hang the client instead of failing it.
      See docs\INBOX-lsp-rejects-the-stdio-flag-its-own-client-appends.md. }
    else if A = '--stdio' then { accepted, no-op: the only transport we speak }
    else if A.StartsWith('--clientProcessId') then
    begin
      { Both spellings: `--clientProcessId=<n>` and `--clientProcessId <n>`. }
      if (A = '--clientProcessId') and (i < ParamCount) then Inc(i);
    end
    // --unit routes to DocUnit for the `document` command (whole-unit batch),
    // to UnitName for query commands (unit-usage), else to GhostUnit (ghost-check overlay).
    // Distinct fields avoid a collision.
    else if (A = '--unit') and (i < ParamCount) then
    begin
      Inc(i);
      var Named: string:= NativeIfPath(ParamStr(i));
      if (Result.Command = 'document') or (Result.Command = 'document-all') then
      begin
        if (Result.DocUnit <> '') and (not SameText(Result.DocUnit, Named)) and (Result.DocUnitConflict = '') then
          Result.DocUnitConflict:= Result.DocUnit + ', ' + Named;
        Result.DocUnit:= Named;
      end
      else if Result.Command = 'query' then Result.UnitName:= Named
      else
      begin
        Result.GhostUnit   := Named;
        Result.ConvertUnits:= Result.ConvertUnits + [Named];
      end;
    end
    // AutoDocument batch: --stubs opt-in (flips the facts-only default for
    // document / document --project / document-all).
    else if A = '--stubs' then Result.DocStubs:= True
    // AutoDocument Phase 3 T2: --strip removes engine output instead of
    // generating it (see TArgs.DocStrip's own comment).
    else if A = '--strip' then Result.DocStrip:= True
    // v220 AIDESC3: --describe-in-remarks <bundle> copies a bundle's AI description into --qname's doc block.
    else if (A = '--describe-in-remarks') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocDescribeBundle:= ParamStr(i);
    end
    // ADP1 T2: --include-accessors disables the batch modes' trivial-
    // property-accessor skip filter for this run (see TDocBatchOptions.IncludeAccessors).
    else if A = '--include-accessors' then Result.DocIncludeAccessors:= True
    // 2.2 DOCREFRESH: --only-stale (see TArgs.DocOnlyStale).
    else if A = '--only-stale' then Result.DocOnlyStale:= True
    // ADP1: --reindex (CLI self-freshening for document --project --apply).
    else if A = '--reindex' then Result.DocReindex:= True
    // AutoDocument (ADF T4): --seealso opts in the <seealso> doc-source.
    else if A = '--seealso' then Result.DocSeeAlso:= True // now the default; kept so existing scripts do not break
    else if A = '--no-seealso' then Result.DocSeeAlso:= False
    // AutoDocument (ADF T5): --since opts in the git <since> doc-source; --base-dir
    // sets the repo root for the git lookup (defaults to the file's own dir).
    else if (A = '--since') and (Result.Command = 'gain') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GainSince:= ParamStr(i);
    end
    else if A = '--since' then Result.DocSince:= True
    else if A = '--migrate-pure' then Result.DocMigratePure:= True
    else if A = '--check-examples' then Result.DocCheckExamples:= True
    { 1.52 FRAME F2: flags of check-init, repo, explain and rules disable / enable (verbs in their own units) }
    else if (A = '--scope') and (Result.Command = 'rules') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RuleScope:= ParamStr(i);
    end
    else if (A = '--reason') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Reason:= ParamStr(i);
    end
    else if (A = '--at') and (i < ParamCount) then
    begin
      Inc(i);
      Result.At:= ParamStr(i);
    end
    else if A = '--explain' then Result.HbExplain:= True
    else if (A = '--max-routines') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxRoutines:= StrToIntDef(ParamStr(i), -1);
    end
    else if (A = '--max-seconds') and (i < ParamCount) then
    begin
      Inc(i);
      Result.MaxSeconds:= ParamStr(i);
    end
    else if (A = '--repo') and (i < ParamCount) then
    begin
      Inc(i);
      Result.RepoPath:= ParamStr(i);
    end
    else if A = '--replace' then Result.Replace:= True
    else if A = '--prepare-queries' then // repo gen-param-array: DRagLint.CLI.RepoParamArray reads it from ParamStr
    { repo gen-const / check-const: DRagLint.CLI.RepoConstGen reads both values from ParamStr }
    else if (A = '--datamodule') and (i < ParamCount) then Inc(i)
    else if (A = '--unit-file') and (i < ParamCount) then Inc(i)
    { repo gen-param-array: DRagLint.CLI.RepoParamArray reads these values from ParamStr. One branch per flag: they are
      four different options, and an OR-group reads as an alias group to DLTester DLT.T4gs3.RunFlagVerbMap (features\flag-aliases.json). }
    else if (A = '--dfm') and (i < ParamCount) then Inc(i)
    { 1.53.0 LSP1-VERB: verify-index's own flags; DRagLint.CLI.VerifyIndex reads their values from ParamStr }
    else if (A = '--sample') and (i < ParamCount) then Inc(i)
    else if (A = '--seed') and (i < ParamCount) then Inc(i)
    else if (A = '--warmup-ms') and (i < ParamCount) then Inc(i)
    else if (A = '--delphi-lsp-config') and (i < ParamCount) then Inc(i)
    { 2.2 LSPS01: typefacts' own flags; DRagLint.CLI.TypeFacts reads their values from ParamStr }
    else if (A = '--sites') and (i < ParamCount) then Inc(i)
    else if (A = '--sites-file') and (i < ParamCount) then Inc(i)
    else if (A = '--budget-s') and (i < ParamCount) then Inc(i)
    else if (A = '--in-flight') and (i < ParamCount) then Inc(i)
    else if (A = '--facts') and (i < ParamCount) then Inc(i)
    { 2.2 LSPSTATS: lsp-stats' own flags; DRagLint.CLI.LspStats reads their values from ParamStr }
    else if (A = '--trend') and (Result.Command = 'lsp-stats') then Result.LspStatsTrend:= True
    else if (A = '--no-record') and (Result.Command = 'lsp-stats') then Result.LspStatsNoRecord:= True
    else if (A = '--examples') and (Result.Command = 'lsp-stats') and (i < ParamCount) then Inc(i)
    else if (A = '--dl-version') and (Result.Command = 'lsp-stats') and (i < ParamCount) then Inc(i)
    { 1.70 LSPV-4: verify-edit's own flags; DRagLint.CLI.VerifyEdit reads them from ParamStr }
    else if (A = '--max-dependants') and (i < ParamCount) then Inc(i)
    else if (A = '--stdin') and (Result.Command = 'verify-edit') then Result.FromStdIn:= True
    else if (A = '--ddl') and (i < ParamCount) then Inc(i) // repo seed-fb / refresh-schema: DRagLint.CLI.RepoSchema reads it from ParamStr
    { 2.4 FIELDIMP24: repo import-fields' own flags; DRagLint.CLI.RepoImportFields reads them from ParamStr }
    else if (A = '--conn-file') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--conn-env') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--table-prefix') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--zone') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--text-size') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i) { 2.6 FIELDIMP26 }
    else if (A = '--password-stdin') and (Result.Command = 'repo') then { switch, read from ParamStr }
    else if (A = '--dataset') and (i < ParamCount) then Inc(i) // repo read-dfm: DRagLint.CLI.RepoDfm reads it from ParamStr
    else if (A = '--select') and (i < ParamCount) then Inc(i) // repo seed-fb / refresh-schema: the change-set id file, read from ParamStr
    else if (A = '--table') and (i < ParamCount) then Inc(i)
    { 2.9 FEV29-A: repo event-side and repo describe --event-sides; read from ParamStr }
    else if (A = '--set') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    { 2.14 LIKETHAT314: repo setup-like; read from ParamStr }
    else if (A = '--to-dataset') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--to-view') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--undo') and (Result.Command = 'repo') then { switch, read from ParamStr }
    else if (A = '--from-repository') and (Result.Command = 'repo') then { 2.16 FIELDREPO316: switch of repo sync-events, read from ParamStr }
    else if (A = '--offers-only') and (Result.Command = 'repo') then { 2.14 SUGGEST315: switch of repo suggest-by-name, read from ParamStr }
    { 2.9 FEV29-C: repo sync-events; read from ParamStr }
    else if (A = '--to-server') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--targets') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--server-project') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i)
    else if (A = '--size') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i) { 2.9 FEV29-D: repo read-orm }
    else if (A = '--derive') and (Result.Command = 'repo') then { switch, read from ParamStr }
    else if (A = '--event-sides') and (Result.Command = 'repo') then { switch, read from ParamStr }
    else if (A = '--field-marks') and (Result.Command = 'repo') then { 2.15 SCHEMA315: repo describe; switch, read from ParamStr }
    else if (A = '--header-hints') and (Result.Command = 'repo') then { 2.15 SCHEMA315: repo write-grid; switch, read from ParamStr }
    else if (A = '--mode') and (Result.Command = 'repo') and (i < ParamCount) then Inc(i) // repo gen-fib-consumer (v163 RG-FIB): DRagLint.CLI.RepoFibConsumer reads it from ParamStr
    else if (A = '--form') and (i < ParamCount) then Inc(i) // repo describe (v162 FR3-CLI): DRagLint.FieldRepo.Describe reads it from ParamStr
    else if (A = '--view') and (i < ParamCount) then Inc(i) // repo describe: ditto
    else if (A = '--kinds') and (i < ParamCount) then Inc(i) // repo describe: ditto
    else if (A = '--fields') and (i < ParamCount) then Inc(i) { v156 FUSAGE: repo field-usage reads it from ParamStr }
    { repo alter-table (1.54): DRagLint.CLI.RepoAlter reads these from ParamStr }
    else if (A = '--order') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CsOrder:= ParamStr(i);
    end
    else if (A = '--hook') and (i < ParamCount) then Inc(i)
    { v162 LOOKUP-RES: repo lookup-source reads these from ParamStr (DRagLint.CLI.RepoLookup); --form is the FR3-CLI arm above }
    else if A = '--tables' then { repo lookup-source: flag }
    else if (A = '--field') and (i < ParamCount) then Inc(i)
    else if (A = '--server-unit') and (i < ParamCount) then Inc(i) { v163 LK-PROOF K5: repo lookup-source reads it from ParamStr }
    { v156 GCP-C: repo copy-grid reads these values from ParamStr (DRagLint.CLI.RepoGridCopy); --dfm, --unit, --from, --to, --select, --apply, --dry-run, --list are parsed above }
    else if (A = '--event') and (i < ParamCount) then Inc(i)
    else if (A = '--from-column') and (i < ParamCount) then Inc(i)
    else if (A = '--to-column') and (i < ParamCount) then Inc(i)
    else if (A = '--columns') and (i < ParamCount) then Inc(i) // v162 GRIDPROP: repo write-grid reads it from ParamStr (DRagLint.CLI.RepoGridWrite)
    else if A = '--stats' then // repo paths (1.55): a bare switch, DRagLint.CLI.RepoPaths reads it from ParamStr
    else if A = '--safe-path' then // repo alter-table: a bare switch, DRagLint.CLI.RepoAlter reads it from ParamStr
    { v156 WIKIGEN } else if A = '--per-field' then // repo gen-wiki: a bare switch, DRagLint.CLI.RepoWiki reads it from ParamStr
    else if (A = '--step-size') and (i < ParamCount) then Inc(i)
    else if (A = '--progress-form') and (i < ParamCount) then Inc(i)
    else if (A = '--scope') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocForgetScope:= NativeIfPath(ParamStr(i));
    end
    else if (A = '--rename') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocForgetRename:= ParamStr(i);
    end
    else if A = '--list-tags' then Result.DocForgetList:= True
    else if A = '--untagged' then Result.DocForgetUntagged:= True
    // Task 5: create-enum-helper --methods <csv> / --tostring rtti|case.
    // Kept as raw strings here; DoCreateEnumHelper parses/validates them (usage
    // errors need access to Writeln/Exit, which the arg parser does not use).
    else if (A = '--methods') and (i < ParamCount) then
    begin
      Inc(i);
      Result.EnumMethodsStr:= ParamStr(i);
    end
    else if (A = '--tostring') and (i < ParamCount) then
    begin
      Inc(i);
      Result.EnumToString:= ParamStr(i);
    end
    else if (A = '--base-dir') and (i < ParamCount) then
    begin
      Inc(i);
      Result.DocBaseDir:= ParamStr(i);
    end
    else if (A = '--buffer') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GhostBuffer:= ParamStr(i);
    end
    else if (A = '--overlays') and (i < ParamCount) then
    begin
      Inc(i);
      Result.GhostOverlays:= ParamStr(i);
    end
    // v0.57: text-constant search flags
    else if (A = '--text') and (i < ParamCount) then
    begin
      Inc(i);
      Result.TextQuery:= ParamStr(i);
    end
    else if (A = '--scm') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ScmQuery:= ParamStr(i);
    end
    else if (A = '--pattern') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ScmPattern:= ParamStr(i);
    end
    else if (A = '--concept') and (i < ParamCount) then
    begin
      Inc(i);
      Result.ConceptQuery:= ParamStr(i);
    end
    { v156 CON-Q } else if (A = '--links') and (i < ParamCount) then Inc(i) { query --concept: DRagLint.Query.ConceptRepo reads the two values from ParamStr; this arm only keeps them from being taken as the path }
    else if (A = '--source') and (i < ParamCount) then
    begin
      Inc(i);
      Result.TextSource:= ParamStr(i);
    end
    else if A = '--any-order' then Result.TextAnyOrder := True
    else if A = '--substring' then Result.TextSubstring:= True
    else if (A = '--near') and (i < ParamCount) then
    begin
      Inc(i);
      Result.NearQName:= ParamStr(i);
    end
    else if (A = '--hops') and (i < ParamCount) then
    begin
      Inc(i);
      Result.HopsRaw:= ParamStr(i);
    end
    else if A = '--hops-uses' then Result.HopsUses:= True
    else if A = '--near-boost' then Result.NearBoost:= True
    // PP-Task-3: dump-pp-eval flags. --expr is the expression; --define and
    // --numeric are repeatable and accumulate into TArrays (parsed in DoDumpPpEval).
    else if (A = '--expr') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PpExpr:= ParamStr(i);
    end
    else if (A = '--define') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.PpDefines, Length(Result.PpDefines) + 1);
      Result.PpDefines[High(Result.PpDefines)]:= ParamStr(i);
    end
    else if (A = '--numeric') and (i < ParamCount) then
    begin
      Inc(i);
      SetLength(Result.PpNumeric, Length(Result.PpNumeric) + 1);
      Result.PpNumeric[High(Result.PpNumeric)]:= ParamStr(i);
    end
    // PP-Task-6: preprocess-file include handling mode (off | defines-only).
    else if (A = '--include-mode') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PpIncludeMode:= ParamStr(i);
    end
    // v1.2.1 port change #2: opt out of nearest-first include resolution.
    else if A = '--no-near-search' then Result.PpNoNearSearch:= True
    // v1.2.1 port change #5: opt into the dcc-tolerance pass.
    else if A = '--tolerances' then Result.PpTolerances:= True
    else if A = '--include-sites' then Result.PpIncludeSites:= True
    // PP-Task-7: pp-profile define-profile resolver -- the project whose config
    // defines to resolve (--platform reuses CheckPlatform, --config reuses
    // WorkspaceConfig from the shared arg handlers above).
    else if (A = '--dproj') and (i < ParamCount) then
    begin
      Inc(i);
      Result.PpDproj:= ParamStr(i);
    end
    // compare (charts step 1)
    else if (A = '--old') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CompareOld:= ParamStr(i);
    end
    else if (A = '--new') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CompareNew:= ParamStr(i);
    end
    else if (A = '--old-db') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CompareOldDb:= ParamStr(i);
    end
    else if (A = '--command') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CompareCommand:= ParamStr(i);
    end
    else if (A = '--question') and (i < ParamCount) then
    begin
      Inc(i);
      Result.Question:= ParamStr(i);
    end
    else if (A = '--show') and (i < ParamCount) then
    begin
      Inc(i);
      Result.CompareShow:= ParamStr(i);
    end
    else if (A = '--snapshot-dir') and (i < ParamCount) then
    begin
      Inc(i);
      Result.SnapshotDir:= ParamStr(i);
    end
    else if (A = '--out-root') and (i < ParamCount) then begin Inc(i); Result.CompareOutRoot:= ParamStr(i); end // dl:ok multiple-statements-per-line@6fd9 -- REVIEWED 2026-10-26: the ParseArgs one-line value-flag arm shape shared by every sibling arm
    else if A = '--auto' then Result.CompareAuto:= True
    else if A = '--save' then
    begin
      if not SaveFlagTaken(Result.Command) then
        raise EArgumentException.Create(UNKNOWN_ARG_PREFIX + A + ' (only compare, metrics, repo ddl, repo gen-orm, repo update-orm and repo gen-dataservice take it)');
      Result.CompareSave:= True;
    end
    else if A = '--update-doc' then Result.UpdateDoc:= True
    { 1.53 SETTINGS-CORE: settings key/value words and --local are read from ParamStr by DRagLint.CLI.Settings }
    else if (Result.Command = 'settings') and ((A = '--local') or not A.StartsWith('--')) then begin end
    else if (A <> '') and not A.StartsWith('--') and MatchStr(Result.Command, NO_BARE_WORD) then
      raise EArgumentException.Create(UNKNOWN_ARG_PREFIX + A + BARE_WORD_NOTE
        + (if (Result.InFile <> '') and not TFile.Exists(Result.InFile) then ', and there is no file ' + Result.InFile + ' (a name with a blank needs quotes)' else ''))
    else if ((Result.Path = '') or Result.PathFromConfig) and (not A.StartsWith('--')) then
    begin
      Result.Path          := NativeIfPath(A);
      Result.PathFromConfig:= False;
    end
    { 1.52 TTGEN: repo gen-orm / update-orm / gen-dataservice read these values with ParamStr (CLI.Repo) }
    else if (Result.Command = 'repo') and (A = '--code-dir') and (i < ParamCount) then Inc(i)
    { 1.54 ALTERBK: repo backup / alter-table; DRagLint.CLI.RepoBackup reads the values with ParamStr }
    else if (Result.Command = 'repo') and (A = '--backup-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--backup-name') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--verify') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--keep') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--server-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--client-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--impl') and (i < ParamCount) then Inc(i) { v162 LOOKUP-LAYER: gen-lookup-layer, read by CLI.RepoLookupLayer }
    { v164 RG-A: repo regen-plan / regen-verify; DRagLint.CLI.RepoRegen reads the values with ParamStr }
    else if (Result.Command = 'repo') and (A = '--plan-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--seed-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--backup-manifest') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--for-swap') then { switch, read by DRagLint.CLI.RepoRegen with ParamStr }
    else if (Result.Command = 'repo') and (A = '--discard') then { v165 RG-B: regen-build switch, read by DRagLint.CLI.RepoRegen with ParamStr }
    else if (Result.Command = 'repo') and (A = '--via-modules') then { v167 PIPEMOD-FB: regen-build switch, read by DRagLint.CLI.RepoRegen with ParamStr }
    { v250 ORMDDL25: repo ddl; DRagLint.CLI.RepoRegen reads both with ParamStr }
    else if (Result.Command = 'repo') and (A = '--phase') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--constraints-late') then { switch }
    else if (Result.Command = 'repo') and (A = '--none-record') and (i < ParamCount) then Inc(i) { 2.6 ORMNONE26: repeatable, read by CLI.RepoRegen with ParamStr }
    { v164 ENUMGEN: repo enum-gen; DRagLint.CLI.RepoEnumGen reads every --legacy with ParamStr }
    else if (Result.Command = 'repo') and (A = '--legacy') and (i < ParamCount) then Inc(i)
    { v165 ORMT-C: repo alter-table --to-bytetag (E3); DRagLint.CLI.RepoAlter reads both with ParamStr }
    else if (Result.Command = 'repo') and (A = '--map') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--to-bytetag') then { switch }
    else if (Result.Command = 'repo') and (A = '--overwrite-edited') then begin if i < ParamCount then Inc(i); end { 1.55 UPDORM: update-orm; without a value CLI.Repo says what it wants }
    else if (Result.Command = 'repo') and (A = '--include-edited') then { 1.65 ORMT-B: adopt-regions switch, read by CLI.Repo with ParamStr }
    else if (Result.Command = 'repo') and (A = '--project-dfms') then { 1.67 TT-1: read-dfm switch, read by CLI.RepoDfm with ParamStr }
    else if (Result.Command = 'repo') and (A = '--charset') then begin if i < ParamCount then Inc(i); end { 2.14 FIELDCLASS314: read-dfm and write-dfm, read by their units with ParamStr; without a value they say what they want }
    else if (Result.Command = 'repo') and (A = '--skip') and (i < ParamCount) then Inc(i) { 2.14 REPOCHECK314: repo check-all and compare-db, read by their units with ParamStr }
    { 2.14 PREVIEW315: repo preview-change, read by CLI.RepoPreview with ParamStr }
    else if (Result.Command = 'repo') and (A = '--change') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--max-places') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--html') then { switch }
    else if (Result.Command = 'repo') and (A = '--other-connection') and (i < ParamCount) then Inc(i) { 2.14 REPOCHECK314: repo compare-db, read by CLI.RepoCompareDb with ParamStr }
    { 1.69 TT-RECON-ENG: repo reconcile; DRagLint.CLI.RepoReconcile reads them with ParamStr }
    else if (Result.Command = 'repo') and (A = '--property') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--only-status') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--include-agree') then { switch }
    else if (Result.Command = 'repo') and (A = '--absent-votes') then { switch }
    { v166 ORMT2-B: verify-preserve / restore --run / the run manifest; DRagLint.CLI.RepoPreserve and CLI.Repo read them with ParamStr }
    else if (Result.Command = 'repo') and (A = '--before') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--after') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--run') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--run-dir') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--no-manifest') then { switch }
    else if (Result.Command = 'repo') and (A = '--legacy-exit-codes') then { 2.6: update-orm switch, read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--clean-uses') then { 2.18: update-orm switch, read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--new-key-reply') then { 2.12: update-orm / gen-dataservice switch, read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--list-delete') then { 2.14: gen-dataservice switch, read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--fix-callers') then { 1.66 ORMT2-D: upgrade-orm-headers switch, read by CLI.Repo with ParamStr }
    else if (Result.Command = 'repo') and (A = '--tests-dir') and (i < ParamCount) then Inc(i) { 1.66 ORMT2-C: gen-orm-tests, read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--timestamp-bind') and (i < ParamCount) then Inc(i) { 2.5 ORMBINDTS25 }
    else if (Result.Command = 'repo') and (A = '--domain-bind') and (i < ParamCount) then Inc(i) { 2.6 ORMBIND26: repeatable, read by CLI.Repo with ParamStr }
    else if (Result.Command = 'repo') and (A = '--stream-form') and (i < ParamCount) then Inc(i) { 2.7 ORMBIN27: read by CLI.Repo, as the next one }
    else if (Result.Command = 'repo') and (A = '--field-events') and (i < ParamCount) then Inc(i) { 2.9 FEV29-B: read by CLI.Repo }
    else if (Result.Command = 'repo') and (A = '--base-units') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--begin-end') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--field-labels') and (i < ParamCount) then Inc(i)
    else if (Result.Command = 'repo') and (A = '--save-form') and (i < ParamCount) then Inc(i) { --table: the gen-param-array branch above already consumes it }
    else raise EArgumentException.Create(UNKNOWN_ARG_PREFIX + A);
    Inc(i);
  end; // while
  ApplyPositionalProjectPrecedence(Result);
  CheckConvertIgnoredDefaults(Result);
end; // function

{ v0.47: parent-process exit watcher. When --parent-pid is passed (by the IDE
  plugin for the long-running lsp server), a thread blocks on the parent process
  handle and force-exits THIS process when the parent dies -- so a crashed or
  Task-Manager-killed IDE never leaves an orphaned engine. Raw CreateThread (no
  RTL TThread) keeps it dependency-free and immune to a hung main thread;
  TerminateProcess(self) guarantees teardown. Complements the BPL job object. }
function ParentWatchProc(P: Pointer): DWORD; stdcall;
var
  H: THandle;
begin
  Result:= 0;
  H:= OpenProcess(SYNCHRONIZE, False, DWORD(NativeUInt(P)));
  if H = 0 then Exit;
  try
    if WaitForSingleObject(H, INFINITE) = WAIT_OBJECT_0 then TerminateProcess(GetCurrentProcess, 0);  // dl:ok halt-in-library@8e95 -- REVIEWED 2026-11-19 SLZ-MARK: parent-process watchdog: TerminateProcess/Halt is the intent when the parent dies
  finally
    CloseHandle(H);
  end;
end;

procedure StartParentExitWatch(APid: Cardinal);
var
  Tid: DWORD  ;
  H  : THandle;
begin
  if APid = 0 then Exit;
  H:= CreateThread(nil, 0, @ParentWatchProc, Pointer(NativeUInt(APid)), 0, Tid);
  if H <> 0 then CloseHandle(H);
end;

// ADP2 T3 / v(ADP2 T9): LoadDocComplexityMin moved to DRagLint.Index.Manifest
// (still reachable here unqualified via the existing `uses DRagLint.Index
// .Manifest` below) so DRagLint.LSP.Server.HandleHover can call the SAME
// loader `document`/DoHover use without depending on this CLI unit -- see
// that function's DocInsight comment in DRagLint.Index.Manifest.pas for the
// full rationale. Every call site in this file (DoDocumentQName/Unit/
// Project/DoHover below) is unchanged: the identifier still resolves, now
// via the import instead of a local declaration.

{ THE LSP LINT SETUP, shared by plain `lsp` (at startup) and `lsp --proxy` (lazily,
  on the merge worker, through TLspProxyOptions.PrepareLint) -- one routine, so the
  two modes cannot drift (C14: the proxy branch returned before the C8/C10 setup
  and merged findings linted from the RAW bytes).

  PREPROCESS THE LSP'S LINT, exactly as `lint` does (the SetPreprocess call in the
  lint verb): didOpen/didSave lint through TAstParseCache, and without this call
  it linted the RAW bytes, so every routine with $IFDEF MSWINDOWS / $IFDEF POSIX
  alternative bodies published a false parser-error on its second `end;` (79 on
  the RTL's System.IOUtils.pas, where `lint` reports 0). The server is not bound
  to one .dproj, so the profile is the platform built-ins unless --project names
  one; then the per-file resolver (C10). Guards: run_lsp_preprocess_guard.ps1,
  DLTester DLT.T4fs4.LspProxyPreprocessGuard. }
procedure ConfigureLspLint(const AArgs: TArgs; const ADbPaths: TArray<string>);
begin
  TAstParseCache.SetPreprocess(not AArgs.NoPreprocess,
    ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  InstallFileProfileResolver(AArgs, ADbPaths, ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  { Lane IFCONST: the IF symbol table `lint` installs (lane INC3) -- an IF directive
    naming a const of a USED unit (project unit through the DBs' files, library
    unit from the library DB) must evaluate here too, else the name reads as
    unknown = False and the inactive branch's parser-error is published.
    Guard: DLTester DLT.T4fs3.LspIfSourceconstGuard. }
  if not AArgs.NoPreprocess then
    InstallPPUnitSource(ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''), ADbPaths, [LintLibraryDb(AArgs)]);
end;

/// <summary>PR #8 / x139: the CompilerVersion the PREPROCESSOR describes
/// (VER&lt;N&gt;0, CompilerVersion, RTLVersion) for this run. First source that
/// names one wins: --target-compiler (a version token; "auto" reads --project's
/// ProjectVersion), then the ProjectVersion of --project's .dproj (pp-profile
/// --dproj applies the same rule itself, DoPpProfile -- 1.39.1), then the
/// installed RAD Studio (set at start-up from TStudioEnv), then 37.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>False after printing the refusal to stderr when an EXPLICIT
/// --target-compiler version token (not "auto") cannot be resolved (the run then exits 2, as lint / lint-all /
/// rules always did); True otherwise.</returns>
/// <remarks>A ProjectVersion that maps to nothing stays silent and leaves the
/// installed Delphi's number in place. Each section of `index --all` takes its own
/// .dproj's: ApplySectionCompilerVersion (x11).</remarks>
function ApplyPreprocessCompilerVersion(const AArgs: TArgs): Boolean;
var
  V  : Integer;
  Err: string ;
  Tok: string ;
begin
  Result:= True;
  Tok:= Trim(AArgs.TargetCompiler);
  var Explicit: Boolean:= Tok <> '';
  { a .dpr / .dpk with a .dproj beside it is built as that .dproj says; without this one index was stamped with two versions in turn,
    and every change of the file named re-read the whole project }
  var Project: string:= IndexBuildRoot(AArgs.ProjectPath);
  if (Tok = '') and SameText(ExtractFileExt(Project), '.dproj') then Tok:= TARGET_COMPILER_AUTO;
  if Tok = '' then Exit;
  if ResolveTargetCompiler(Tok, '', '', Project, V, Err) then
  begin
    SetTargetCompilerVersion(V);
    NoteLegacyCompilerAssumption(Tok, Project);
  end
  else if Explicit and not SameText(Tok, TARGET_COMPILER_AUTO) then { an unmappable "auto" stays silent: index --all resolves it per section }
  begin
    { whole-branch review 1.39: `index --target-compiler 99` used to run silently at
      the installed Delphi and stamp that cv= into the fingerprint. }
    Writeln(ErrOutput, 'drag-lint: ' + Err);
    Result:= False;
  end;
end;

{ Does the project build DEBUG DCUs? Load-bearing for the compile path.

{ The `lsp --proxy` lazy DB resolver, built over a COPY of the parsed arguments.

  This lives OUTSIDE Run on purpose. When Run's own anonymous method captured
  Args (A3, 24531333), Args moved into the closure's heap frame, so
  `Args:= ParseArgs` began to go through a compiler temporary that is copied
  back only on a NORMAL return. A ParseArgs that raised (`lsp --db`, the
  incident reproduction) therefore left Args.Command empty, and the fatal
  breadcrumb read `cmd=` -- the command was lost exactly when it is needed.
  DLTester DLT.T4fs4.LspStdoutHygiene pins `cmd=lsp`. Capturing a local
  copy here keeps Run's Args an ordinary stack variable. }
function MakeConsumerDbResolver(const pArgs: TArgs): DRagLint.LSP.Proxy.TLspDbResolver;
var
  Snapshot: TArgs;
begin
  Snapshot:= pArgs;
  Result:= function: TArray<string> begin Result:= ResolveConsumerDbs(Snapshot); end;
end;

{ C14: `lsp --proxy`'s TLspProxyOptions.PrepareLint -- ConfigureLspLint, the
  routine plain `lsp` runs at startup, deferred to the merge worker so the relay's
  startup path resolves no database. The DB list (--db, else the consumer
  resolution) feeds only the per-file resolver's ownership probes. Snapshot for
  the same reason as MakeConsumerDbResolver. }
function MakeLspLintSetup(const pArgs: TArgs): DRagLint.LSP.Proxy.TLspLintSetup;
var
  Snapshot: TArgs;
begin
  Snapshot:= pArgs;
  Result:=
    procedure
    begin
      ConfigureLspLint(Snapshot,
        if Length(Snapshot.DbPaths) > 0 then Snapshot.DbPaths else ResolveConsumerDbs(Snapshot));
    end;
end;

type
  { The used-unit source of one lint: this thread reads it until the scope ends. Of the thread, not of the process:
    the quick lane of `lsp --proxy` parses other files while the slow one lints. }
  TLintThreadSource = class(TInterfacedObject)
  strict private
    FSource: IPPUnitSource; { keeps the source alive until the scope ends: the thread's reference is weak }
  public
    constructor Create(const pSource: IPPUnitSource);
    destructor Destroy; override;
  end;

constructor TLintThreadSource.Create(const pSource: IPPUnitSource);
begin
  inherited Create;
  FSource:= pSource;
  PPSetThreadUnitSource(FSource);
end;

destructor TLintThreadSource.Destroy;
begin
  PPSetThreadUnitSource(nil);
  inherited Destroy;
end;

{ 2.3 G1LSPSRC23: plain `lsp`'s per-file used-unit source (TLSPServer.LintUnitScope). ConfigureLspLint
  installs ONE source at startup over the whole DB list, first DB first, so a long-lived server answered
  every file's IF Ver >= 2 from the first project that declares uConsts -- project B linted with A's
  constants and published a parser-error `lint --db B` does not. Each lint now runs with the owning
  project DB FIRST, then the rest of the startup list (every lookup the startup source had stays), and
  the startup source is put back after the lint. A file no project DB owns keeps the startup source.
  One source is cached (the last owner), so consecutive lints of one project build nothing new.
  Guard: DLTester DLT.V230g1lspsrc23.LspUnitSource. }
function MakeLspLintUnitScope(const pArgs: TArgs; const pDbList: TArray<string>): DRagLint.LSP.Server.TLspLintUnitScope;
var
  Snapshot: TArgs;
  LastKey : string;
  LastSrc : IPPUnitSource;
  DbList  : TArray<string>;
begin
  Snapshot:= pArgs;
  DbList  := pDbList;
  LastKey := '';
  LastSrc := nil;
  Result:=
    function(const APath: string; const ADbs: DRagLint.LSP.Server.TLspDbSet): IInterface
    begin
      Result:= nil;
      if Snapshot.NoPreprocess or (ADbs.ProjectDb = '') then Exit;
      if not SameText(LastKey, ADbs.ProjectDb) then
      begin
        var Dbs: TArray<string>:= [ADbs.ProjectDb];
        for var D: string in DbList do
          if not SameText(ExpandFileName(D), ExpandFileName(ADbs.ProjectDb)) then Dbs:= Dbs + [D];
        LastSrc:= TPPUnitSourceResolver.Create(ResolveIndexProfile(Snapshot.ProjectPath, Snapshot.CheckPlatform, ''), nil,
          Dbs, [LintLibraryDb(Snapshot)]);
        LastKey:= ADbs.ProjectDb;
      end;
      Result:= TLintThreadSource.Create(LastSrc);
    end;
end;

{ 2.3 LSPPROXYSRC23: the proxy's per-file used-unit source -- MakeLspLintUnitScope over the DB list resolved lazily
  on the first lint (DbPaths, else the consumer-DB resolution the merge uses), keyed by the owning project DB the
  merge server names. }
function MakeProxyLintUnitScope(const pArgs: TArgs): DRagLint.LSP.Proxy.TLspProxyUnitScope;
var
  Snapshot: TArgs;
  Inner   : DRagLint.LSP.Server.TLspLintUnitScope;
begin
  Snapshot:= pArgs;
  Inner   := nil;
  Result:=
    function(const APath, AProjectDb: string): IInterface
    var
      Db: DRagLint.LSP.Server.TLspDbSet;
    begin
      if not Assigned(Inner) then
        Inner:= MakeLspLintUnitScope(Snapshot, if Length(Snapshot.DbPaths) > 0 then Snapshot.DbPaths else ResolveConsumerDbs(Snapshot));
      Db:= Default(DRagLint.LSP.Server.TLspDbSet);
      Db.ProjectDb:= AProjectDb;
      Result:= Inner(APath, Db);
    end;
end;

{ LSP-1 CORE: plain `lsp`'s per-file context DB resolver -- the SAME
  ResolveConsumerDbs + SplitConsumerDbs a `--project X --platform P` read verb
  runs (so `resolve-dbs --project X --platform P` names the same pair), over a
  snapshot for the reason MakeConsumerDbResolver gives. AProject = '' asks for
  the platform library only. }
function MakeLspContextDbResolver(const pArgs: TArgs): DRagLint.LSP.Server.TLspContextDbResolver;
var
  Snapshot: TArgs;
begin
  Snapshot:= pArgs;
  Snapshot.DbPaths:= nil;
  Snapshot.Path   := '';
  Snapshot.InFile := '';
  Result:=
    function(const AProject, APlatform: string): DRagLint.LSP.Server.TLspDbSet
    var
      A     : TArgs;
      ProjDb: string;
      LibDb : string;
    begin
      A:= Snapshot;
      A.ProjectPath  := AProject;
      A.CheckPlatform:= APlatform;
      var All: TArray<string>:= ResolveConsumerDbs(A);
      SplitConsumerDbs(A, All, ProjDb, LibDb);
      Result.ProjectDb:= if AProject <> '' then ProjDb else '';
      Result.LibraryDb:= LibDb;
      { 152b DBS (O4): the platform's further library sections. TDbSelect.Resolve puts
        every library section LAST, in manifest order, and no file is named here
        (InFile / Path cleared, so no membership reorder): everything after LibDb is one. }
      Result.ExtraLibraryDbs:= nil;
      var AfterLib: Boolean:= False;
      for var D: string in All do
      begin
        if AfterLib then Result.ExtraLibraryDbs:= Result.ExtraLibraryDbs + [D];
        if (LibDb <> '') and SameText(D, LibDb) then AfterLib:= True;
      end;
    end;
end;

/// <summary>`--manifest <path>`: publishes the path as DRAGLINT_MANIFEST for this process and
/// the engine children it spawns. Every verb and child therefore reads one source, the
/// environment; a flag alone would not reach a spawned index child, which would then load
/// the real manifest.</summary>
procedure ApplyManifestSwitch;
begin
  for var I:= 1 to ParamCount - 1 do
    if ParamStr(I) = '--manifest' then
      SetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV, PChar(TPath.GetFullPath(ParamStr(I + 1))));
end;

{ 2.2 ISOGUARD: "repo migrate --apply" rewrites the repository file; when that file came from the "project"
  key of a defaults file (no --repo, no --project typed) only a deployed or isolated engine may do it. Reads and
  the dry run (no --apply) stay allowed. True = refused, the message is on stderr, the caller exits 2. }
function RepoMigrateFromDefaultsRefused(const AArgs: TArgs): Boolean;
begin
  Result:= False;
  { one string compare: featuregen's subcommand harvest reads a SubCommand literal test as a subcommand of every verb that reaches this gate (INT22: 'check-init migrate') }
  if not SameText(AArgs.Command + ' ' + AArgs.SubCommand, 'repo migrate') then Exit;
  if (AArgs.RepoPath <> '') or not AArgs.ProjectFromConfig then Exit;
  var Applies: Boolean:= False;
  for var I: Integer:= 1 to ParamCount do
    if SameText(ParamStr(I), '--apply') then Applies:= True;
  Result:= Applies and StrayEngineConfigWriteRefused('repo migrate --apply', 'project', AArgs.DefaultsFile);
end;
{ The whole command line run; Run below adds the closed-stdout verdict.
  pCommand receives the parsed verb (empty when ParseArgs never returned). }
function RunCommand(var pCommand: string; out pWatch: IInterface): Integer;
const
  SELFTEST_SCHEMA_DB_ARG = 3; // ParamStr index of the DB path after --selftest-schema <sub>
var
  Args: TArgs;
  OutEnc: TOutputEncoding;
  OutEncText: string;
begin
  Args:= Default(TArgs); { the fatal handler reads Args.Command when ParseArgs itself raised }
  ApplyManifestSwitch;
  { A background warm (WarmRuleCacheAfterIndex) has no console: writing to its
    invalid std handles would raise. NUL, before anything -- ParseArgs itself
    can print (the defaults-file note) -- and before InstallOutputEncoding, which
    opens and flushes both files: on the invalid handles that killed the detached
    warm before it wrote anything. }
  if SameText(ParamStr(1), 'warm-rule-cache') and HasSwitch('--detached') then
  begin
    AssignFile(Output, 'NUL');
    Rewrite(Output);
    AssignFile(ErrOutput, 'NUL');
    Rewrite(ErrOutput);
  end;
  { --output-encoding FIRST, before anything is written: the config banner and
    every ParseArgs note go out in it. Default ascii (owner ruling 2026-10-26);
    a bad value leaves ascii here and ParseArgs refuses it (exit 3). }
  OutputEncodingOnCommandLine(OutEnc, OutEncText);
  InstallOutputEncoding(OutEnc);
  SetVerbOptions(VerbOptions);
  SetClosedPipeAction(if MatchText(ParamStr(1), ['lsp', 'serve']) then cpaError else cpaStop);
  BeginJsonGuard; { 2.8 JSON28: under --json stdout is one document -- DRagLint.CLI.JsonGuard }
  { 2.17: ParamStr leaves an empty value out and the next option became the value. The repo commands end with 1 for a bad argument. }
  if EmptyValueRefused(ValueOptions) then Exit(if SameText(ParamStr(1), 'repo') then 1 else EXIT_UNKNOWN_OPTION);
  if (ParamStr(1) = '--selftest-fts5') then Exit(DoSelfTestFts5);
  if (ParamStr(1) = '--selftest-schema') then Exit(DoSelfTestSchema(ParamStr(SELFTEST_SCHEMA_DB_ARG)));
  { PR #8 (extractor 1.27.0): preprocess for the Delphi the environment names. $BDS (or
    the registry) resolving to ...\Studio\20.0 means Delphi 10.3, whose code is
    compiled with VER330 / CompilerVersion 33; the built-ins used to say 37
    whatever the project was built with. Silent when no Studio resolves -- the
    default stays 37. }
  SetTargetCompilerVersion(CompilerVersionOfStudioRoot(TStudioEnv.RootOrEmpty));
  try
    Args:= ParseArgs; { a statement of its own: a raising ParseArgs must leave Args.Command (see MakeConsumerDbResolver) }
    UseHintManifest(Args.WorkspaceConfig); { --config: the re-index hints name that manifest }
    Args:= JsonAliasArgs(Args); { 2.8 JSON28: --json for the verbs that knew only --format json }
    pCommand:= Args.Command;
    if DbArgRefused(Args.Command) then Exit(2); { 2.8 ASK28 }
    BeginReadWatch(Args); { 2.7 LOCK27; Run ends it }
    pWatch:= WatchRules(Args); { 2.10: a rule that never ends }
    if not ApplyPreprocessCompilerVersion(Args) then Exit(2);
    SetRunTargetCompilerArg(Args.TargetCompiler);
    { 1.70 CFGISOLATE: settings.studio of the engine's own manifest names the library Studio. }
    SetRunConfiguredStudio(TManifestIO.ConfiguredStudio(ExtractFilePath(ParamStr(0))));
    { 1.70.1 CFG2: a library section with no "studio" takes the same default chain as a project. }
    SetLibraryDefaultBdsProvider(function: string begin Result:= ResolveTargetStudio('').UsedBds end);
    if Args.ShowHelp then
    begin
      if Args.HelpVerb <> '' then PrintMenuVerbHelp(Args.HelpVerb)
      else PrintHelp;
      Exit(0);
    end;
    if Args.ShowVersion then
    begin
      Writeln('drag-lint ', VERSION);
      Exit(0);
    end;

    { A .drag-lint.json DEFAULTS FILE THAT COULD NOT BE READ (1.20.4 Task 4):
      LoadConfigDefaults has warned and kept only the keys before the bad one.
      A reader carries on with that; a verb that WRITES an index or a manifest
      refuses, because the half it read may be the very "db" it would write.
      compile-check computes and skips its cache instead (ResolveCompileCheckDb).
      The SOURCE writers refuse too (INBOX 2026-09-29 item 5): `document --apply`
      and `lint --fix --apply` render from the docs keys, and would otherwise
      write the default for the key that failed to parse. Their dry runs read. }
    var WritesSource: Boolean:= (SameText(Args.Command, 'document') and Args.Apply) or
                                (SameText(Args.Command, 'lint') and Args.Fix and Args.Apply);
    if (Args.ConfigError <> '') and
       (WritesSource or MatchText(Args.Command, ['index', 'refresh-findings', 'purge-locals', 'register-project'])) then
    begin
      ReportManifestRefusal(Args.Command, Args.ConfigError);
      Exit(2);
    end;

    { N-02: one --rule per run. A second, different id used to REPLACE the first
      without a word, so its findings vanished and the run read as clean. }
    if Args.RuleConflict <> '' then
    begin
      Writeln(ErrOutput, Format('ERROR: --rule given more than once (%s). One --rule per run -- ' +
        'run once per rule, or drop --rule to report every enabled rule.', [Args.RuleConflict]));
      Exit(2);
    end;

    { 152b DOCU2: one --unit per `document` run, same reason as N-02 above. A
      second, different file REPLACED the first, so only the last unit was
      documented and the run exited 0. Refused, not looped: each unit's run must
      see a fresh index (DoDocumentUnit refuses facts read from a file changed
      since indexing), so a list would stop at the second unit anyway. }
    if Args.DocUnitConflict <> '' then
    begin
      Writeln(ErrOutput, Format('ERROR: --unit given more than once (%s). document takes ONE --unit per run -- ' +
        'run it once per unit, reindexing between runs that --apply, or use document --project <file.dproj> for every unit.',
        [Args.DocUnitConflict]));
      Exit(2);
    end;

    UseRulesFolder(Args.RulesDir);
    var Ignored: string:= IgnoredWriteFlag(Args); { 2.10: a flag about writing that the command would not obey }
    if Ignored <> '' then
    begin
      Writeln(ErrOutput, Ignored);
      Exit(2);
    end;

    if MatchText(Args.Command, ['lint', 'lint-all', 'lint-project', 'rules', 'explain', 'allow', 'review-markers', 'rule-check', 'team-export']) then UseIndexRules(Args); { 2.9 QRULE29 }
    { --rule a,b,c (wave 148 RO): a comma list limits the report to those rules AND enables
      each one (an explicit request, like --enable). Every id is validated first, so an
      unknown id is still exit 2 and never a silent empty report. Rule is cleared: the
      checkers are not narrowed, FinalizeAndOutput filters by RuleList. }
    if Args.Rule.Contains(',') then
    begin
      var ListArgs: TArgs:= Args;
      for var RuleId: string in Args.Rule.Split([',']) do
      begin
        ListArgs.Rule:= Trim(RuleId);
        var ListExit: Integer;
        if (ListArgs.Rule = '') or LintRuleArgAnswered(ListArgs, False, ListExit) then
        begin
          if ListArgs.Rule = '' then Writeln(ErrOutput, 'ERROR: --rule list has an empty id.');
          Exit(2);
        end;
      end;
      Args.RuleList:= StringReplace(Args.Rule, ' ', '', [rfReplaceAll]);
      Args.Enable := ((Args.Enable + ',') + Args.RuleList).TrimLeft([',']);
      Args.Rule   := '';
    end;

    if LibraryDbArgRefused(Args, MatchText(Args.Command, ['index', 'find-callees', 'context', 'lint', 'implementors', 'warm-rule-cache'])) then Exit(2);

    { THE DEFAULT SCHEME: a project's own index + the platform library index.
      Owner ruling, 2026-08-13 -- "by default and maybe always", overridable only
      where a user says otherwise, which is exactly three places: an explicit
      --db, a manifest section's explicit "db", and a "db" in a .drag-lint.json.

      Applied HERE rather than per verb, because it kept being missed one verb at
      a time. `lint-all` was fixed on its own and `document --project` still
      opened <cwd>\drag-lint.sqlite -- i.e. whatever the shell happened to be
      standing in -- and bailed with "index schema v19 < v21" from a completely
      unrelated project's database. Every project-scoped verb (document,
      refresh-findings, forms-csv, uses-fix, check-unit...) reads AArgs.DbPath,
      so defaulting it once covers all of them and the next one added.

      Only when the user gave NO explicit --db (DbPaths empty), and only to the
      project's OWN database (ResolveOwnProjectDb: the manifest's exact owner,
      else <project dir>\_D-RAG\<base>.sqlite) when it exists. This used to take
      ResolveConsumerDbs(Args)[0], which for a project the manifest does not
      register is simply the FIRST section whose DB exists -- and `index
      --project` then wrote an unregistered project into Micronite2027.sqlite
      (1.20.4). DbPaths stays empty, so every verb can still tell an explicit
      --db from this default; a WRITE verb must test DbPaths, never DbPath. }
    { doc-forget reads --project as a TAG NAME, never a project file. }
    if (Args.ProjectPath <> '') and (Length(Args.DbPaths) = 0) and (Args.Command <> 'doc-forget') then
    begin
      var OwnDb: string:= '';
      var OwnClaimants: TArray<string>:= nil;
      try
        if ResolveOwnProjectDb(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir),
                               Args.ProjectPath, OwnDb, OwnClaimants) = pdmAmbiguous then OwnDb:= '';
      except
        on E: Exception do
        begin
          { No manifest, no default: each verb then reports its own missing DB. }
          OwnDb:= '';
          Writeln(ErrOutput, Format('NOTE: --project: could not load the manifest (%s: %s); no project database defaulted.',
                                    [E.ClassName, E.Message]));
        end;
      end; // try
      if (OwnDb <> '') and TFile.Exists(OwnDb) then Args.DbPath:= OwnDb;
    end;
    { THE PROJECT TAG (2026-09-23): the name this run writes into, and reaps
      from, inbound fact entries on a reconciled block -- the primary DB's base
      name, which under the _D-RAG layout IS the project file's base name. Left
      empty with more than one --db: facts from several indexes are not one
      project's to claim, and an empty tag writes none and removes none.
      Only the DEFAULT since D27 (2026-09-24): no store is open yet here, so the
      doc and lint verbs replace it with ProjectTagFor -- the project the index
      RECORDS -- once theirs is, and a DB not named after its project stops
      tagging entries with its own file name. }
    TSharedFacts.ProjectTag:= if Length(Args.DbPaths) > 1 then '' else ProjectTagOfDb(Args.DbPath);
    { 1.40 heartbeat: the verbs the IDE waits on publish their status record on a status-only pipe; it closes
      at exit (the unit's finalization). Advisory -- a run without one is judged the old way. }
    if Args.Command = 'index' then StartWatchStep(Args.Command, 'loading sqlite3.dll'); { 2.9: ended when the database is open }
    if BeatChannelEnabledFor(Args.Command) then LoadSqliteEarly; { before the status thread of the next line starts }
    BeatChannelOpen(if (Args.Command = 'cycles') and Args.Fix then 'cycles --fix' else Args.Command, // 142-cyc D4: only the fix run reports
      DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION);
    GStageStallExitMin:= Args.StallExitMin;
    if Args.Command = 'index' then
    begin
      { The MODE flags name opposite intents, so passing both is a usage error
        rather than a precedence rule nobody can remember. Checked HERE so both
        index forms (single-root/--project and --all) reject it identically. }
      if Args.Rebuild and Args.Recompile then
      begin
        Writeln(ErrOutput, 'ERROR: --rebuild and --recompile are mutually exclusive ' +
          '(--rebuild clears every indexed file from the DB first; --recompile updates it in place).');
        Exit(2);
      end;
      var NoWorkers: string:= IndexWorkersRefusal(Args);
      if NoWorkers <> '' then
      begin
        Writeln(ErrOutput, NoWorkers);
        Exit(2);
      end;
      { 2.14: --define was read for other verbs and had no effect here }
      var NoDefine: string:= DefineRefusal(Args.PpDefines, Args.IndexAll, if Args.ProjectPath <> '' then Args.ProjectPath else Args.Path);
      if NoDefine <> '' then
      begin
        Writeln(ErrOutput, 'ERROR: index: ' + NoDefine);
        Exit(2);
      end;
      var WarmMode: string:= Args.RuleCacheWarm;
      var WarmFrom: string:= '--rule-cache-warm';
      if WarmMode = '' then
      begin
        WarmMode:= LowerCase(Trim(GetEnvironmentVariable('DRAGLINT_RULE_CACHE_WARM')));
        WarmFrom:= 'DRAGLINT_RULE_CACHE_WARM';
      end;
      if not MatchText(WarmMode, ['', 'background', 'wait', 'off']) then
      begin
        Writeln(ErrOutput, 'ERROR: ' + WarmFrom + ' takes background, wait or off (got "' + WarmMode + '").');
        Exit(2);
      end;
      GRuleCacheWarm:= WarmMode;
      try
        Result:= if Args.IndexAll then DoIndexAll(Args) else DoIndex(Args);
      finally
        GFileTxGate:= nil;
        ForgetIndexRunMark;
        GBatchStandDownExit:= nil; { 1.69 L-CTRLPIPE: the in-work safe points are an index run's only }
        BatchChannelClose; { DEC-13: every store is closed by now }
      end
    end
    else if Args.Command = 'warm-rule-cache' then Result:= DoWarmRuleCache(Args)
    else if Args.Command = 'query'             then Result:= DoQuery           (Args)
    else if (Args.Command = 'rules') and MatchText(Args.SubCommand, ['disable', 'enable']) then Result:= RunRuleScope(LowerCase(Args.SubCommand), Args.Rule, Args.RuleScope, Args.InFile, Args.RefLine, Args.Reason, Args.ProjectPath, Args.ConfigPath, Args.AsJson or SameText(Args.Format, 'json'), LineJudgeFor(Args)) { 1.52 FRAME: DRagLint.CLI.RuleScope }
    else if Args.Command = 'rules'             then Result:= DoRules           (Args)
    else if Args.Command = 'verify-index'      then Result:= if NoDbResolved(Args.DbPath, 'verify-index') then 2 else RunVerifyIndexVerb(Args) { 1.53.0 LSP1-VERB: DRagLint.CLI.VerifyIndex }
    else if Args.Command = 'lsp-stats'         then Result:= if NoDbResolved(Args.DbPath, 'lsp-stats') then 2 else RunLspStatsVerb(Args) { 2.2 LSPSTATS: DRagLint.CLI.LspStats }
    else if Args.Command = 'typefacts'         then Result:= if NoDbResolved(Args.DbPath, 'typefacts') then 2 else RunTypeFactsVerb(Args) { 2.2 LSPS01: DRagLint.CLI.TypeFacts }
    else if Args.Command = 'verify-edit'       then Result:= RunVerifyEditVerb(Args) { 1.70 LSPV-4: DRagLint.CLI.VerifyEdit }
    else if Args.Command = 'check-init'        then Result:= RunCheckInit(if Args.SubCommand <> '' then Args.SubCommand else Args.QName, Args.At, Args.DbPath, Args.ProjectPath, Args.AsJson or SameText(Args.Format, 'json'), Args.HbExplain, Args.MaxRoutines, Args.MaxSeconds) { 1.52 FRAME: DRagLint.CLI.CheckInit; v152 HBFIX --max-seconds }
    else if RepoMigrateFromDefaultsRefused(Args) then Result:= 2 { 2.2 ISOGUARD }
    else if Args.Command = 'repo'              then Result:= RunRepoVerb(Args.SubCommand, Args.RepoPath, Args.ProjectPath, Args.FbConnection, Args.InFile, Args.Output, Args.Replace, Args.AsJson or SameText(Args.Format, 'json')) { 1.52 FRAME: DRagLint.CLI.Repo }
    else if Args.Command = 'settings'          then Result:= RunSettingsVerb(Args.SubCommand, (if Args.ProjectFromConfig then '' else Args.ProjectPath), (if Args.DbFromConfig then '' else Args.DbPath), Args.InFile, Args.AsJson or SameText(Args.Format, 'json')) { 1.53 SETTINGS-CORE: DRagLint.CLI.Settings }
    else if Args.Command = 'explain'           then Result:= RunExplain(if Args.SubCommand <> '' then Args.SubCommand else Args.Rule, Args.RulesDir, Args.AsJson or SameText(Args.Format, 'json')) { 1.52 FRAME: DRagLint.CLI.Explain }
    else if Args.Command = 'lint'              then Result:= RunWithStaleReindex(Args, 'lint', DoLintAttributed) { 2.4 STALEREIDX24 } // dl:ok missing-begin-end@45ce -- REVIEWED 2026-12-22 STALEREIDX24: one line of the verb dispatch chain, whose every branch is this shape
    else if Args.Command = 'allow'             then Result:= DoAllow           (Args)
    else if Args.Command = 'export'            then Result:= DoExport          (Args)
    else if Args.Command = 'top'               then Result:= DoTop             (Args)
    else if Args.Command = 'gain'              then Result:= DoGain            (Args)
    else if Args.Command = 'overview'          then Result:= RunOverview       (Args.DbPath, Args.MaxRows, Args.AsJson)
    else if Args.Command = 'report'            then Result:= DoHealthReport    (Args)
    else if Args.Command = 'import-log'        then Result:= DoImportLog       (Args)
    else if Args.Command = 'graph'             then Result:= DoGraph           (Args)
    else if Args.Command = 'arch-diagram'      then Result:= DoArchDiagram     (Args)
    else if Args.Command = 'todos'             then Result:= DoTodos           (Args)
    else if Args.Command = 'hover'             then Result:= DoHover           (Args)
    else if Args.Command = 'contrast-selftest' then Result:= DoContrastSelfTest
    else if Args.Command = 'impact'            then Result:= if Args.UsagesGroup <> '' then DoImpactInGroup(Args) else if Args.AllProjects then DoImpactAllProjects(Args) else DoImpact(Args)
    else if Args.Command = 'implementors'      then Result:= DoImplementors    (Args)
    else if Args.Command = 'wiring'            then Result:= DoWiring          (Args)
    else if Args.Command = 'surface'           then Result:= DoSurface         (Args)
    else if Args.Command = 'outline'           then Result:= DoOutline         (Args)
    else if Args.Command = 'compare'           then Result:= DoCompare         (Args)
    else if Args.Command = 'ask'               then Result:= RunAskVerbFromCommandLine
    else if Args.Command = 'describe'          then Result:= RunDescribeVerbFromCommandLine
    else if Args.Command = 'ai-credential'     then Result:= RunAiCredentialVerbFromCommandLine
    else if Args.Command = 'protocol'          then Result:= RunProtocolVerbFromCommandLine
    else if Args.Command = 'mcp-config'        then Result:= RunMcpConfigVerbFromCommandLine
    else if Args.Command = 'init'              then Result:= RunInitVerbFromCommandLine
    else if Args.Command = 'syntax-count'      then Result:= RunSyntaxCountVerb { GAP-SYNTAXQ: own flags, DRagLint.Query.SyntaxCountVerb }
    else if Args.Command = 'uses-recover'      then Result:= RunUsesRecoverVerb { 148 HP: own flags, DRagLint.CLI.UsesRecover }
    else if Args.Command = 'metrics'           then Result:= RunMetricsVerb(ConfigOfIndex) { v156 W2FRAME: own flags, DRagLint.CLI.Metrics (lane MET-1) }
    else if Args.Command = 'site'              then Result:= RunSiteVerb { v160 FRAME: own flags, DRagLint.CLI.Site (lane SITE) }
    else if Args.Command = 'explorer'          then Result:= RunExplorerVerb { v200 EXPLFRAME: own flags, DRagLint.CLI.Explorer }
    else if Args.Command = 'communities'       then Result:= RunCommunitiesVerb { v210 G01: own flags, DRagLint.CLI.Communities }
    else if Args.Command = 'team-site'         then Result:= RunTeamSiteVerb { own flags, DRagLint.CLI.TeamSite }
    else if Args.Command = 'data'              then Result:= RunDataVerb { v167 PIPEMOD-HOST: own flags, DRagLint.CLI.Data }
    else if Args.Command = 'import-coverage'   then Result:= RunCoverageVerb { v156 G51: own flags, DRagLint.CLI.Coverage }
    else if Args.Command = 'import-tests'      then Result:= RunImportTestsVerb { v210 N20: own flags, DRagLint.CLI.Tests }
    else if Args.Command = 'tests'             then Result:= RunTestsVerb { v210 N20: own flags, DRagLint.CLI.Tests }
    else if Args.Command = 'routine-history'   then Result:= RunRoutineHistoryVerb
    else if Args.Command = 'code-list'         then Result:= RunCodeListVerb
  else if Args.Command = 'doc-coverage'      then Result:= RunDocCoverageVerb
    else if Args.Command = 'coverage'          then Result:= RunCoverageGateVerb { v210 N24: own flags, DRagLint.CLI.CoverageVerb }
    else if Args.Command = 'datamodule'        then Result:= RunDataModuleVerb { v167 DATAMOD-1: own flags, DRagLint.CLI.DataModule (slice D1) }
    else if Args.Command = 'sbom'              then Result:= RunSbomVerb { v156 W2FRAME: own flags, DRagLint.CLI.Sbom (lane SBOM-1) }
    else if Args.Command = 'font-report'       then Result:= RunFontReportVerb { v270 FONTS27 }
    else if Args.Command = 'export-texts'      then Result:= RunExportTextsVerb { 2.17 TRANSA317 }
    else if Args.Command = 'import-texts'      then Result:= RunImportTextsVerb { 2.18 TRANSSTEP2 }
    else if Args.Command = 'check-texts'       then Result:= RunCheckTextsVerb { 2.18 TRANSSTEP2 }
  else if Args.Command = 'component-report'  then Result:= RunComponentReportVerb { v311 CENSUS311 }
    else if Args.Command = 'codemap'           then Result:= RunCodeMapVerb { v290 }
    else if Args.Command = 'form-realign'      then Result:= RunFormRealignVerb { v300 FORM-V14 }
    else if Args.Command = 'form-colours'      then Result:= RunFormColoursVerb { v311 STYLE311 }
    else if Args.Command = 'form-remove-container' then Result:= RunFormRemoveContainerVerb { v314 ORMCONT314 }
    else if Args.Command = 'format-method'     then Result:= RunFormatMethodVerb { v312 FMT312 }
    else if Args.Command = 'undo-change'       then Result:= RunUndoChangeVerb { v312 FMT312 }
    else if Args.Command = 'font-replace'      then Result:= RunFontReplaceVerb { v280 FONTREPL28 }
    else if Args.Command = 'form-check'        then Result:= RunFormCheckVerb { v300 FORM-V12 }
    else if Args.Command = 'map-report'        then Result:= RunMapReportVerb { v169 MAPREPORT (G-49b): own flags, DRagLint.CLI.MapReport }
    else if Args.Command = 'run-order'         then Result:= RunRunOrderVerb { v314 STARTEND314 }
    else if Args.Command = 'happens-before'    then Result:= RunHappensBeforeVerb { v156 W2FRAME: own flags, DRagLint.CLI.HappensBefore (lane HB4) }
    else if Args.Command = 'migrate-reports'   then Result:= RunMigrateReportsVerb { literal: the docs-sync guard reads the dispatch by literal; = MIGRATE_REPORTS_VERB. v156 QE-3: own flags, DRagLint.CLI.MigrateReports }
    else if Args.Command = 'usages'            then Result:= DoUsages          (Args)
    else if Args.Command = 'exception-facts'   then Result:= DoExceptionFacts  (Args)
    else if Args.Command = 'slice'             then Result:= DoSlice           (Args)
    else if Args.Command = 'context'           then Result:= DoContext         (Args)
    else if Args.Command = 'bench-context'     then Result:= DoBenchContext    (Args)
    else if Args.Command = 'typeat'            then Result:= DoTypeAt          (Args)
    else if Args.Command = 'uses-report'       then Result:= DoUsesReport      (Args)
    else if Args.Command = 'deps-report'       then Result:= DoDepsReport      (Args)
    else if Args.Command = 'schema'            then Result:= DoSchema          (Args)
    else if Args.Command = 'sql'               then Result:= DoSql             (Args)
    else if Args.Command = 'rule-check'        then Result:= DoRuleCheck       (Args)
    else if Args.Command = 'rule-allow'        then Result:= DoRuleAllow       (Args)
    else if Args.Command = 'wiki'              then Result:= DoWiki            (Args)
    else if Args.Command = 'ide-release'       then Result:= DoIdeRelease      (Args)
    else if Args.Command = 'manifest'          then Result:= DoManifest        (Args)
    else if Args.Command = 'project-context'   then Result:= DoProjectContext  (Args)
    else if (Args.Command = 'stop-now') or (Args.Command = 'shutdown') then Result:= DoShutdown (Args) { 'shutdown' = hidden alias (1.52 Q15: the autonomy guard matches the old name) }
    else if Args.Command = 'shared-unit'       then Result:= DoSharedUnit      (Args)
    else if Args.Command = 'bookmarks'         then Result:= DoBookmarks       (Args)
    else if Args.Command = 'bookmarks-strip'   then Result:= RunBookmarksStrip(Args.InFile, Args.Output, Args.Name, Args.Apply, Args.AsJson or SameText(Args.Format, 'json'))
    else if Args.Command = 'bookmarks-restore' then Result:= RunBookmarksRestore(Args.CallFrom, Args.Apply, Args.AsJson or SameText(Args.Format, 'json'))
    else if Args.Command = 'info'              then Result:= DoInfo            (Args)
    else if Args.Command = 'resolve-uses'      then Result:= DoResolveUses     (Args)
    else if Args.Command = 'fb-snapshot'       then Result:= DoFbSnapshot      (Args)
    else if Args.Command = 'link-orm'          then Result:= DoLinkOrm         (Args)
    else if Args.Command = 'rename'            then Result:= DoRename          (Args)
    else if Args.Command = 'generate-docs'     then Result:= DoGenerateDocs    (Args)
    else if (Args.Command = 'document') and (Args.DocDescribeBundle <> '') then Result:= DoDocumentDescribeInRemarks(Args) // v220 AIDESC3
    else if Args.Command = 'document'          then Result:= DoDocument        (Args)
    else if Args.Command = 'document-all'      then Result:= DoDocumentAll     (Args)
    else if Args.Command = 'doc-forget'        then Result:= DoDocForget       (Args)
    else if Args.Command = 'create-enum-helper' then Result:= DoCreateEnumHelper(Args)
    else if Args.Command = 'helpers-of'         then Result:= DoHelpersOf       (Args)
    else if Args.Command = 'find-unit'         then Result:= DoFindUnit        (Args)
    else if Args.Command = 'safe-delete'       then Result:= DoSafeDelete      (Args)
    else if Args.Command = 'extract-method'    then Result:= DoExtractMethod   (Args)
    else if Args.Command = 'change-signature'  then Result:= DoChangeSignature (Args)
    else if Args.Command = 'unwith'            then Result:= DoUnwith          (Args)
    else if Args.Command = 'move-member'       then Result:= DoMoveMember      (Args)
    else if Args.Command = 'find-deadcode'     then Result:= DoFindDeadCode    (Args)
    else if Args.Command = 'compile-check'     then Result:= DoCompileCheck    (Args)
    else if Args.Command = 'refresh-findings'  then Result:= DoRefreshFindings (Args)
    else if Args.Command = 'ghost-check'       then Result:= DoGhostCheck      (Args)
    else if Args.Command = 'ghost-recover'     then Result:= DoGhostRecover    (Args)
    else if Args.Command = 'check-unit'        then Result:= DoCheckUnit       (Args)
    else if Args.Command = 'lint-all'          then Result:= RunWithStaleReindex(Args, 'lint-all', RunLintAll) { 2.4 STALEREIDX24 } // dl:ok missing-begin-end@015e -- REVIEWED 2026-12-22 STALEREIDX24: one line of the verb dispatch chain, whose every branch is this shape
    else if Args.Command = 'team-export'       then Result:= DoTeamExport      (Args)
    else if Args.Command = 'pr-report'         then Result:= DoPrReport        (Args)
  else if Args.Command = 'lint-tree'         then Result:= DoLintTree        (Args)
    else if Args.Command = 'exceptions-sync'   then Result:= DoExceptionsSync  (Args)
    else if Args.Command = 'lint-project'      then Result:= DoLintProject     (Args)
    else if Args.Command = 'cycles'            then Result:= DoCycles          (CyclesArgs(Args))
    else if Args.Command = 'narrow-param'      then Result:= DoNarrowParam     (Args)
    else if Args.Command = 'extract-interface' then Result:= DoExtractInterface(Args)
    else if Args.Command = 'extract-superclass' then Result:= DoExtractSuperclass(Args)
    else if Args.Command = 'lazy-init'         then Result:= DoLazyInit        (Args)
    else if Args.Command = 'create-overload'   then Result:= DoCreateOverload  (Args)
    else if Args.Command = 'uses-audit'        then Result:= DoUsesAudit       (Args)
    else if Args.Command = 'uses-fix'          then Result:= DoUsesFix         (Args)
    else if Args.Command = 'forms-csv'         then Result:= DoFormsCsv        (Args)
    else if Args.Command = 'menu-tree'         then Result:= DoMenuTree        (Args)
    else if Args.Command = 'menu-drift'        then Result:= DoMenuDrift       (Args)
    else if Args.Command = 'generate-test'     then Result:= DoGenerateTest    (Args)
    else if Args.Command = 'format'            then Result:= DoFormat          (Args)
    else if Args.Command = 'check-ast'         then Result:= DoCheckAst        (Args)
    else if Args.Command = 'dump-refs'         then Result:= DoDumpRefs        (Args)
    else if Args.Command = 'doc-drift'         then Result:= DoDocDrift        (Args)
    else if Args.Command = 'dump-pp-lex'       then Result:= DoDumpPpLex       (Args)
    else if Args.Command = 'dump-parse-uses'   then Result:= DoDumpParseUses   (Args)
    else if Args.Command = 'dump-pp-eval'      then Result:= DoDumpPpEval      (Args)
    else if Args.Command = 'preprocess-file'   then Result:= DoPreprocessFile  (Args)
    else if Args.Command = 'pp-profile'        then Result:= DoPpProfile       (Args)
    else if Args.Command = 'project-facts'     then Result:= DoProjectFacts    (Args)
    else if Args.Command = 'dump-call-edges'   then Result:= DoDumpCallEdges   (Args)
    else if Args.Command = 'find-callees'      then Result:= DoFindCallees     (Args)
    else if Args.Command = 'ambiguous-calls'   then Result:= DoAmbiguousCalls  (Args)
    else if Args.Command = 'flow'              then Result:= DoFlow           (Args)
    else if Args.Command = 'call-path'         then Result:= if Args.IfrUses then DoUsesPath(Args) else if Args.RunTimeLinks then DoFlowPath(Args) else DoCallPath(Args)
    else if Args.Command = 'callgraph'         then Result:= DoCallGraph       (Args)
    else if Args.Command = 'reverse-calltree'  then Result:= DoReverseCallTree (Args)
    else if Args.Command = 'proptree'          then Result:= DoPropTree        (Args)
    else if Args.Command = 'convert-validate'  then Result:= DoConvertValidate (Args)
    else if Args.Command = 'convert-scaffold'  then Result:= DoConvertScaffold (Args)
    else if Args.Command = 'convert-reemit'    then Result:= DoConvertReemit   (Args)
    else if Args.Command = 'convert-apply'     then Result:= DoConvertApply    (Args)
    else if Args.Command = 'glyph-vacuum'      then Result:= DoGlyphVacuum     (Args)
    else if Args.Command = 'butterfly'         then Result:= DoButterfly       (Args)
    else if Args.Command = 'purge-locals'      then Result:= DoPurgeLocals     (Args)
    else if Args.Command = 'diff'              then Result:= DoDiff            (Args)
    else if Args.Command = 'workspace'         then Result:= DoWorkspace       (Args)
    else if Args.Command = 'selftest'          then Result:= DoSelfTest        (Args)
    else if Args.Command = 'test-store-freshness' then Result:= DoTestStoreFreshness(Args)
    else if Args.Command = 'doc-facts-selftest' then Result:= DoDocFactsSelfTest(Args)
    else if Args.Command = 'reconcile-project' then Result:= DoReconcileProject(Args)
    else if Args.Command = 'library-drift'     then Result:= DoLibraryDrift    (Args)
    else if Args.Command = 'migrate-dbs'       then Result:= DoMigrateDbs      (Args)
    else if Args.Command = 'register-project' then Result:= DoRegisterProject(Args)
    else if Args.Command = 'resolve-dbs' then
      // v0.45 Task 10: print the consumer DB list (same as query/lsp/serve use).
      Result:= DoResolveDbsList(Args)
    else if Args.Command = 'lsp' then
    begin
      { v0.40.3: forward EVERY --db flag to the LSP server. Multi-DB
        query support inside TLSPServer iterates all stores.
        v0.45 Task 9: when no --db given, resolve from manifest.
        Cleanup 2: run size guard for each resolved DB at startup.
        Writes to ErrOutput only -- must NOT pollute the JSON-RPC stdout stream. }
      { Self-exit if the spawning IDE dies (no-op when --parent-pid absent). }
      StartParentExitWatch(Args.ParentPid);
      { v1.7 Task 1: --proxy is the transparent relay in front of DelphiLSP.
        It returns BEFORE any database is resolved or size-guarded, deliberately:
        the relay answers nothing of its own, so opening indexes would buy
        nothing and would add two failure modes (a locked DB, a slow open) to
        the startup path of the IDE's only Code Insight provider. }
      if Args.LspProxy then
      begin
        var ProxyOpt:= Default(DRagLint.LSP.Proxy.TLspProxyOptions);
        ProxyOpt.DelphiLspExe:= Args.LspDelphiExe;
        ProxyOpt.DelphiLspBits:= if Args.LspDelphiBits = DRagLint.LSP.Proxy.LSP_BITS_32 then DRagLint.LSP.Proxy.LSP_BITS_32 else DRagLint.LSP.Proxy.LSP_BITS_64;
        ProxyOpt.ChildArgs   := '';
        ProxyOpt.TraceFile   := Args.LspTraceFile;
        ProxyOpt.ProjectSettings:= not Args.LspNoProjectSettings;
        ProxyOpt.MergeDiagnostics:= Args.LspMergeDiagnostics;
        ProxyOpt.MergeBudgetMs   := if Args.LspMergeBudgetSet then Args.LspMergeBudgetMs else DRagLint.LSP.Proxy.LSP_MERGE_BUDGET_DEFAULT_MS;
        ProxyOpt.MergeCompletion := Args.LspMergeCompletion;
        ProxyOpt.MergeHover      := Args.LspMergeHover;
        ProxyOpt.MergeDefinition := Args.LspMergeDefinition;
        ProxyOpt.MergeNavigation := Args.LspMergeNavigation;
        ProxyOpt.FullRules       := Args.LspFullRules;
        if Args.LspTypeFactsOnSave then
        begin
          var FactsWhy: string;
          ProxyOpt.TypeFacts:= MakeTypeFactsOnSave(Args, FactsWhy);   { 2.2 LSPS8: a zeroed record = off, and FactsWhy says why }
          if FactsWhy <> '' then Writeln(ErrOutput, 'drag-lint lsp --proxy: --typefacts-on-save is off: ', FactsWhy);
        end;
        ProxyOpt.DbPaths         := Args.DbPaths;
        ProxyOpt.ResolveDbs      := MakeConsumerDbResolver(Args);   { P0 review I1: lazy, on the merge worker }
        ProxyOpt.PrepareLint     := MakeLspLintSetup(Args);         { C14: plain lsp's lint setup, lazily }
        ProxyOpt.LintUnitScope   := MakeProxyLintUnitScope(Args);   { 2.3 LSPPROXYSRC23: per-file used-unit source }
        { v165 LSP-B: the proxy listens on the maintenance control channel too, so
          `stop-now` (and stage-engine.ps1 / a re-parse) can stand down a VS Code or
          IDE proxy that holds the index open. Up to 1.64 only plain lsp listened. The
          stores named are the --db list (the merge engine resolves the rest lazily, so
          a proxy without --db is reached by `stop-now --all`, not by --db). }
        var ProxyCtl: TControlChannel:= nil;
        try
          if ControlChannelEnabledFor(Args.Command) then
          begin
            var CtlDbs: TArray<string>:= nil;
            for var CtlDb in Args.DbPaths do CtlDbs:= CtlDbs + [ExpandFileName(CtlDb)];
            ProxyCtl:= TControlChannel.Create(CtlDbs, DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, 'lsp');
            var ProxyCtlErr: string;
            if ProxyCtl.Start(ProxyCtlErr) then
              Writeln(ErrOutput, 'drag-lint lsp --proxy: control channel listening on ', ProxyCtl.PipeName,
                ' (DACL: ', ProxyCtl.OwnerSid, ' only; local named pipe; accepts status and shutdown)')
            else
            begin
              Writeln(ErrOutput, 'drag-lint lsp --proxy: control channel NOT started: ', ProxyCtlErr);
              FreeAndNil(ProxyCtl);
            end;
          end;
          ProxyOpt.ControlChannel:= ProxyCtl;
          Result:= DRagLint.LSP.Proxy.RunLspProxy(ProxyOpt);
        finally
          if (ProxyCtl <> nil) and (IsInProcessHost or not DRagLint.LSP.Proxy.LspProxyJobStillRuns) then
          begin
            ProxyCtl.StandDownComplete;
            ProxyCtl.Free;
          end;
          { an error of the relay goes past the line below: the program then ends by the exit procedure }
          if DRagLint.LSP.Proxy.LspProxyJobStillRuns and not IsInProcessHost then ThreadLeftBehind;
        end;
        if DRagLint.LSP.Proxy.LspProxyJobStillRuns and not IsInProcessHost then
          TerminateProcess(GetCurrentProcess, Cardinal(Result));  // dl:ok halt-in-library@1a95 -- REVIEWED 2026-12-27 R2: a merge job still runs on its thread; Halt would finalize the units beside it
        Exit;
      end;
      var DbList: TArray<string>;
      DbList:= ResolveConsumerDbs(Args);
      var LspSGMB: Integer;
      if Args.SizeGuardMBSet then LspSGMB:= Args.SizeGuardMB
      else
      begin
        LspSGMB:= 1500;
        try
          var LspM:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
          LspSGMB:= LspM.Settings.SizeGuardMB;
        except
          // ignore -- advisory only
        end;
      end;
      for var LspDb in DbList do SizeGuardCheck(LspDb, LspSGMB, Args.Force32);
      { Preprocess the LSP's lint (C8) + per-file defines (C10): ConfigureLspLint,
        the routine `lsp --proxy` runs too. }
      ConfigureLspLint(Args, DbList);
      var LSP:= DRagLint.LSP.Server.TLSPServer.Create(DbList);
      LSP.FullRules:= Args.LspFullRules;
      LSP.ExceptionFacts:= not Args.LspNoExceptionFacts; { D1: owner ruling, ON unless --no-exception-facts }
      if not Args.ProjectFromConfig then LSP.StartupProject:= Args.ProjectPath;
      LSP.StartupPlatform:= Args.CheckPlatform;
      LSP.StartupTargetCompiler:= Args.TargetCompiler; { 1.38: beats config + context per file }
      LSP.ExplicitDbs    := Length(Args.DbPaths) > 0;            { LSP-1 CORE: per-file context sets }
      LSP.DbResolver     := MakeLspContextDbResolver(Args);
      LSP.LintUnitScope  := MakeLspLintUnitScope(Args, DbList); { 2.3 G1LSPSRC23 }
      var Ctl: TControlChannel:= nil;
      try
        { docs\PLAN-maintenance-shutdown-channel.md (W3): the maintenance
          control channel. ControlChannelEnabledFor is THE ONE place that
          decides which modes listen (lsp, cycles, index, lint-all; DEC-13). Started after
          the stores are open so `status` names what is really held, and
          signalled after LSP.Free so `exiting` never precedes a closed store.
          Failing to listen is reported and is not fatal: an editor without a
          control channel is the pre-W3 state, not a broken one. }
        if ControlChannelEnabledFor(Args.Command) then
        begin
          Ctl:= TControlChannel.Create(LSP.StorePaths, DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, 'lsp');
          var CtlErr: string;
          if Ctl.Start(CtlErr) then
            Writeln(ErrOutput, 'drag-lint LSP: control channel listening on ', Ctl.PipeName,
              ' (DACL: ', Ctl.OwnerSid, ' only; local named pipe; accepts status and shutdown)')
          else
          begin
            Writeln(ErrOutput, 'drag-lint LSP: control channel NOT started: ', CtlErr);
            FreeAndNil(Ctl);
          end;
          LSP.ControlChannel:= Ctl;
        end;
        LSP.Run;
        Result:= 0;
      finally
        LSP.Free; { every store closes here -- the reply below must follow it }
        if Ctl <> nil then
        begin
          Ctl.StandDownComplete;
          Ctl.Free;
        end;
      end;
    end // if
    else if Args.Command = 'serve' then
    begin
      // Start MCP server. Reads JSON-RPC 2.0 over stdin, writes responses
      // to stdout. Holds the --db open for the lifetime of the session.
      // v0.45 Task 9: when no --db given, resolve from manifest.
      // Cleanup 2: run size guard for each resolved DB at startup.
      // Writes to ErrOutput only -- must NOT pollute the JSON-RPC stdout stream.
      var DbList: TArray<string>;
      DbList:= ResolveConsumerDbs(Args);
      var ServeSGMB: Integer;
      if Args.SizeGuardMBSet then ServeSGMB:= Args.SizeGuardMB
      else
      begin
        ServeSGMB:= 1500;
        try
          var ServeM:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
          ServeSGMB:= ServeM.Settings.SizeGuardMB;
        except
          // ignore -- advisory only
        end;
      end;
      { 1.41 SERVE-ALLDBS: with no --db, the manifest resolves EVERY database of the exe-dir drag-lint.json
        (38 here), but TMCPServer opens only the first and used to print one "ignored:" line per other
        one. Conservative fix, behaviour unchanged: serve the first, hand the server only that one, and say
        once -- on stderr, never the JSON-RPC stdout -- how to choose. Lazy-opening or refusing without a
        scope would break MCP configs that rely on the current pick. An explicit --db list is untouched. }
      { v151 SERVE (OQ3, owner): serve uses ALL RELEVANT databases -- the first one (the project's
        own index) plus EVERY library section of the platform -- and the server opens each of them.
        Other projects' indexes the manifest also lists stay out (authoritative set = project DB +
        platform library, owner 2026-08-13), and that is said once on stderr. An explicit --db list
        is served as given; --project already resolves to exactly project + libraries. }
      if (Length(Args.DbPaths) = 0) and (Length(DbList) > 1) then
      begin
        var ServeLibs: TArray<string>:= nil;
        try
          ServeLibs:= LibrarySectionDbs(LoadManifestForProject(ExtractFilePath(ParamStr(0)), Args.ProjectPath));
        except
          on E: Exception do
          begin
            ServeLibs:= nil; // without the manifest's library list only the first DB is served -- and that is said
            Writeln(ErrOutput, 'drag-lint serve: NOTE -- the manifest could not be read again (' + E.Message + '); serving only the first database.');
          end;
        end;
        var ServeKept: TArray<string>:= [DbList[0]];
        for var I:= 1 to High(DbList) do
          if IsLibrarySectionDb(ServeLibs, DbList[I]) then ServeKept:= ServeKept + [DbList[I]];
        if Length(ServeKept) < Length(DbList) then
          Writeln(ErrOutput, Format('drag-lint serve: NOTE -- no --db given; serving the FIRST (%s) and its %d library section(s); ' +
            '%d other database(s) of the manifest are not served. Pass --db <file.sqlite> (or --project) to choose.',
            [DbList[0], Length(ServeKept) - 1, Length(DbList) - Length(ServeKept)]));
        DbList:= ServeKept;
      end;
      for var ServeDb in DbList do SizeGuardCheck(ServeDb, ServeSGMB, Args.Force32);
      { Before Create, not after: TSQLiteSymbolStore opens the path for write, and
        SQLite CREATES an empty database for one that is not there. So a typo in an
        MCP config used to manufacture a brand-new, authoritative-looking, entirely
        empty index -- which then answers "nothing found" to every question an agent
        asks, convincingly and forever. }
      if not ExplicitDbsExist(Args, 'serve') then Exit(2);
      var Server:= DRagLint.MCP.Server.TMCPServer.Create(DbList);
      try
        Server.Run;
        Result:= 0;
      finally
        Server.Free;
      end;
    end // if
    else begin
      var Meant: string:= QuerySubHint(Args.Command);
      WriteCliError(CLI_ERR_UNKNOWN_VERB, 'unknown command: ' + Args.Command + (if Meant <> '' then ' -- ' + Meant else ''), Args.AsJson, 'verb', Args.Command);
      if not Args.AsJson then
      begin
        Writeln(ErrOutput, 'ERROR: unknown command: ', Args.Command);
        if Meant <> '' then Writeln(ErrOutput, Meant) else PrintHelp;
      end;
      Result:= 2;
    end;
  except
    { A reader that stops early (`| head`) is no fault of the engine: one sentence, nothing in the fatal log. The exit code stays 3, see EXIT_CLOSED_PIPE. }
    on TClosedPipe do Result:= EndOnClosedPipe;
    on E: Exception do
    begin
      if IsClosedPipe(E) then Exit(EndOnClosedPipe);
      { ErrOutput, NOT stdout. For `lsp` and `serve` stdout IS the JSON-RPC
        transport -- both branches above say so in as many words -- so the bare
        Writeln that used to be here injected the ONE line explaining the death
        straight into the wire. The client read `FATAL: ...` where a
        Content-Length header belongs, tore the connection down, reported
        `write EPIPE`, and after five restarts inside three minutes latched
        vscode-languageclient's circuit breaker. Net effect: a dead language
        server, no diagnostic anywhere, and no recovery short of reloading the
        window. The crash destroyed its own evidence, which is why the incident
        of 2026-08-14 could be reproduced but never attributed.

        Reported from the tree-sitter-delphi13 workstream with a byte-for-byte
        reproduction (`drag-lint lsp --db < init.txt` -- a trailing bare --db
        fatals in argument parsing, before the first store opens, which is why a
        healthy start's 32 `FTS5 probe:` lines were absent from the transcript).

        stderr is the right channel for a fatal under EVERY command, not just
        those two, so this needs no is-stdout-a-protocol mode flag.
        DLTester DLT.T4fs4.LspStdoutHygiene now fails the build if a bare
        Writeln reappears on either of these two paths -- the invariant lived
        only in a comment before, and was violated ~60 lines below the comment
        that stated it. }
      { The reason first (owner ruling A14): exit 3 is also the stale-index code, so an unknown
        flag says so in a stable token; --json gets the JSON object only, not the FATAL prose. }
      var BadFlag:= '';
      if E.Message.StartsWith(UNKNOWN_ARG_PREFIX) then BadFlag:= E.Message.Substring(Length(UNKNOWN_ARG_PREFIX));
      if BadFlag <> '' then { a slip of the user, no fault of the engine: no FATAL, nothing in the fatal log }
      begin
        WriteUnknownOption(BadFlag);
        Exit(EXIT_UNKNOWN_OPTION);
      end;
      var WriteExit: Integer;
      if StoppedByFailedWrite(E, WriteExit) then Exit(WriteExit); { 2.16: a full disk is no fault of the engine }
      if RefusedForWriteProtection(E) then Exit(2); { 2.16: nor is a write-protected file }
      if RefusedForUnreadable(E) then Exit(2); { 2.7 LOCK27: a locked file is no fault of the engine either }
      if E is ETextNotWritten then
      begin
        Writeln(ErrOutput, 'REFUSED (not-written): ', E.Message);
        Exit(2);
      end;
      { 2.10: nor is a profile name that does not exist }
      if E is EUnknownProfile then
      begin
        WriteCliError(CLI_ERR_UNKNOWN_PROFILE, E.Message, CommandLineWantsJson, '', '');
        Exit(2);
      end;
      { An index built by an older version is no fault of the engine: one sentence, nothing in the fatal log, exit 2 (nothing was answered). }
      if E is EIndexTooOld then
      begin
        WriteCliError(CLI_ERR_STALE_INDEX, E.Message, CommandLineWantsJson, '', '');
        Exit(2);
      end;
      Writeln(ErrOutput, 'FATAL: ', E.ClassName, ': ', E.Message);
      { A breadcrumb that survives a broken transport. Without this, a TRANSIENT
        fatal is unfalsifiable after the fact: there is no --log-file, and
        stderr is only as durable as whoever happened to be capturing it.
        Best-effort and swallowed -- a diagnostic that throws is worse than none,
        and this runs while an exception is already in flight. }
      try
        var FatalDir:= TInstalledLayout.LogDir(ExtractFilePath(ParamStr(0)));
        if (FatalDir <> '') and TryCreateFolder(FatalDir) then
        begin
          TFile.AppendAllText(TPath.Combine(FatalDir, 'drag-lint-fatal.log'),
            Format('%s  cmd=%s  %s: %s'#13#10,
              [FormatDateTime('yyyy-mm-dd hh:nn:ss', NowLocal), Args.Command, E.ClassName, E.Message]));
        end;
      except
        { deliberately empty }
      end;
      Result:= 3;
    end;
  end; // try
end; // function

{ The command, and what every run leaves behind it. }
function RunAndCleanUp(out pCommand: string): Integer;
var
  Watch: IInterface;
begin
  pCommand:= '';
  AnswerFromCommandLine; { 2.13: the code page of a file without an open index }
  if DRagLint.CLI.HeapMM.HeapMemoryManagerInstalled then
    DRagLint.Core.Indexer.SetIndexMemoryManagerName('process heap'); { 2.1 PARWALK2: the profile line names it }
  BeginMemoryWatch;
  try
    Result:= RunCommand(pCommand, Watch);
  finally
    Watch:= nil; { 2.10: the last rule is done }
    { 1.66 INPROC: what a CLI process drops at its exit, an in-process host (DLTester, the IDE /
      MCP hosts) must drop here, or the next Run inherits it: the index locks this run still
      holds, the once-per-run notes, the parse-tree cache (keyed by path alone: a file a
      `--fix --apply` or `document --apply` rewrote was linted from its OLD tree by the next Run),
      and the doc-fact memos (memory only -- their keys carry the store's identity, see
      DRagLint.Doc.Facts StoreKey). }
    ReportSkippedCallers; { 1.66 TAILS166-D: this Run's skipped-caller note goes to THIS Run's stderr, not to the host's exit }
    DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear;
    DRagLint.Diagnostics.ParseCache.TAstParseCache.ClearIncludeContexts;
    { 2.15: the defines of a lint or index run too. A verb that reads the plain text (extract-method) saw that run's blanked branches. }
    DRagLint.Diagnostics.ParseCache.TAstParseCache.SetProfileResolver(nil);
    DRagLint.Diagnostics.ParseCache.TAstParseCache.SetPreprocess(False, Default(DRagLint.Preprocess.Types.TDefineProfile));
    EndCliRunState;
    ResetConsumerNotes;
    ClearDocFactsMemos;
    ResetSharedFactsRunState;
    ResetExistingDocMemo;
    ResetDfmaRunCaches;
    ResetSchemaFacts;
    Result:= EndReadWatch(Result); { 2.7 LOCK27: last, it may write to a stdout whose reader is gone }
    if not MatchText(pCommand, ['lsp', 'serve']) then Result:= EndMemoryWatch(Result); { 2.16: a server answers its requests one by one and goes on }
    Result:= EndJsonGuard(Result); { 2.8 JSON28: after it -- the outer hold }
  end;
end;

function Run: Integer;
begin
  try
    var Command: string;
    Result:= RunAndCleanUp(Command);
    Flush(Output);
    { A closed stdout pipe ends with 3 (owner ruling 2026-10-30), also when no write FAILED: Windows can report a pending WriteFile on the pipe as fully
      written although its reader closed the pipe meanwhile (v151: `rules` wrote 16384 + 12174 bytes, the second "succeeded" after the reader read 64 chars
      and closed; 5671 bytes in its place fail with 109). lsp and serve own stdout as their transport; a client that hangs up is their normal end, not a
      truncated run. }
    if (Result = 0) and not MatchText(Command, ['lsp', 'serve']) and StdoutReaderGone then Result:= EndOnClosedPipe;
  except
    on TClosedPipe do Result:= EndOnClosedPipe; { a write before or behind the command }
    { 2.16: the clean-up needs memory too; unhandled it would end with 1, which means "nothing found" }
    on E: EOutOfMemory do Result:= EndMemoryWatch(3);
  end;
end;

end.
