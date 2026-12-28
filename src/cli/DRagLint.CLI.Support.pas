unit DRagLint.CLI.Support;

/// <summary>What several verbs of the command line share: which index, library and settings a run uses, the compile gate, compiles in project context.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.Core.Model,  // dl:unit DRagLint.Core.Model accepted -- draglint_version belong to the interface of that unit; this unit only reads or sets them there
  Winapi.Windows,
  System.SysUtils,
  DRagLint.Core.Versions,  // dl:unit DRagLint.Core.Versions accepted -- indexer_fingerprint_meta_key, rebuild_in_progress_meta_key belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.Lint.RuleCache,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.Config,  // dl:unit DRagLint.Lint.Config accepted -- house_profiles_file belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.Project.OwnRoots,
  DRagLint.Project.DefineProfile,
  DRagLint.Refactor.TextEdit,
  DRagLint.Doc.Document,
  DRagLint.Doc.Drift,
  DRagLint.Doc.ProjectTags,
  DRagLint.Refactor.CompileGate,  // dl:unit DRagLint.Refactor.CompileGate accepted -- gbuildtimeoutms, gscratchcited, cgatewritefailed belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.Diagnostics.CompileCheck,
  DRagLint.Index.Manifest,
  DRagLint.Index.Reconcile,
  DRagLint.CLI.Common;  // dl:unit DRagLint.CLI.Common accepted -- resolver_fp_key belong to the interface of that unit; this unit only reads or sets them there

const
  { THE PROJECT-LEVEL RULES THAT SHIP OFF BY DEFAULT, IN ONE PLACE.

    These are emitted by TClassMetrics.Run and TProjectLintRules, whose catalog
    default_enabled=False does NOT suppress CLI output on its own -- each verb
    has to list them for the ShouldKeep filter. lint-all listed them; `lint` did
    not, because these rules never ran on the per-file path at all.

    The moment T4 made them run per file, that omission became visible as the
    REVERSE of the parity bug: `lint <f> --db` reported feature-envy and
    missing-doc on a unit where lint-all deliberately says nothing. Measured on
    DataCopy's uMainZeissCopy.pas -- 12 rule ids per-file against lint-all's 10.

    So it is ONE list consumed by both verbs. A third hand-written copy is the
    disease this whole change set is treating. }
  PROJECT_RULES_OFF_BY_DEFAULT: TArray<string> = [
    'middle-man', 'fan-out', 'fan-in', 'feature-envy', 'instability',
    'repeated-type-switch', 'missing-doc'];
    { THE O6 RULING WAS GIVEN 2026-09-14: "lets enable all 3 and see what
      happens." `dfm-property-not-declared` and `dependent-project-not-recompiled`
      were removed from this list on that instruction.

      What the numbers were when it was given, so a later reader can judge it
      rather than just obey it:
        * dfm-property-not-declared -- 321 findings on ORM3 CLIENT before the
          DefineProperties scoping, 2 after. Both survivors are `DockControl` on
          `TdxRibbon` and are UNCONFIRMED (owner test T7 was not run).
        * dependent-project-not-recompiled -- 0 on ORM3 CLIENT, and that zero is
          the GATE not the corpus: ORM3 has no `dl:shared` markers, so the rule
          had nothing to look at.
          MEASURED 2026-09-14 on YADF, which is the corpus it was built for:
          7 `dl:shared` units across YADF / YADFOT / YADFSetup, all three indexes
          fresh. STILL 0 findings, and this time the zero is CORRECT, not a gate:
          YADFOT carries a real compile stamp (2026-09-14 09:45) on all six of
          its shared units, every unit's disk mtime is 2026-08-21 21:44, so
          `Stamp >= DiskUtc` -- that project genuinely is current. YADF,
          YADFSetup, GuardTest and OptionsTest have NO stamps at all (0 of 9, 13,
          8 and 2 files), so they are silent by divergence (2), by design.
          It does NOT flood. Leave it ON.
          THE RESIDUAL, because it is a property of the workflow and not of the
          rule: `last_compiled_unix` is written ONLY by `refresh-findings`, so on
          this box the rule can speak about exactly ONE of the five YADF indexes.
          "ON by default" buys coverage only where that verb has actually run.
          The fire path itself is pinned green by
          the DLTester twin DLT.Ps2513.LintDependentProject.

      THIS LIST AND THE OptIn ARRAYS ARE TWO DIFFERENT GATES and a new
      off-by-default project rule needs BOTH: this one stops the findings being
      PRINTED, the OptIn entry stops the rule being RUN. Missing here, the rule
      reports on a default lint-all before anyone has audited it; missing there,
      it is unreachable and answers "0 finding(s)" for every input, which reads
      as a clean corpus. Both rules keep their OptIn entries -- those make them
      RUN, which is now what we want. }

const
  { Kept as a local alias so the seven existing uses below read unchanged; the
    value now comes from DRagLint.Core.Model so the LSP handshake cannot drift
    away from the CLI banner again -- see DRAGLINT_VERSION. }
  VERSION = DRAGLINT_VERSION;

var
  { The manifest an `index` / `index --all` run was given with --config, or ''. Set by those two
    verbs only (their --config IS a manifest; lint's is not), read by ResolveLibraryDb so the
    library gate (EvaluateLibraryGate) sees the same manifest as the run instead of the
    engine-dir one. LIBRARY-GATE-IGNORES-CONFIG: a stub json used to mark real DBs pending. }
  GLibraryManifestPath: string = '';

const INDEXER_FP_KEY  = INDEXER_FINGERPRINT_META_KEY; { one spelling, in Core.Model; the LSP reads the same key }

// reconcile-project <App.dpr|.dproj> [--apply] [--only <unit,...>] [--json] [--config <path>]
// Dry-run (default): print MISSING/EXTRA/STALE report, exit 0, write nothing.
// --apply: back up .dpr/.dproj and insert Missing units (Task 2).
// --json: emit a JSON object {missing,extra,stale,applied} to stdout instead
//         of text. `applied` is the OUTCOME of --apply (false on a dry run,
//         and false when --apply had nothing to write), never the flag.
//         With --apply the document also carries `backups` (the .bak paths
//         taken) and `edited` (the project files that actually changed);
//         these are separate because a backup is taken before the edit is
//         attempted and the editors are idempotent. Apply runs BEFORE the
//         document is built; its messages go to ErrOutput so stdout remains
//         one valid JSON object.
// --db <db> [--full]: run the index/findings COHERENCE phase against <db>.
//         For each project member (the compile closure + its sibling .dfm) that
//         is not indexed, index-stale, or compile-stale, re-scan it (and its
//         .dfm), then -- if anything was incoherent (or --full) -- full-recompile
//         and refresh compiler_findings for the project. This self-heals the
//         index WITHOUT editing the .dpr (independent of --apply). The recompile
//         is best-effort: a non-buildable target does not fail reconcile. The
//         report gains a `coherence:` line (text) / `"coherence"` object (JSON).

{ ---------------------------------------------------------------------------
  T-22 (owner ruling 2026-10-25): a unit the project USES that is neither in
  the project nor in the library is judged and fixable two ways.
    DEFAULT      add the unit to the project (.dpr + .dproj) -- TProjectReconciler.Apply
    ALTERNATIVE  add its folder to the library: the manifest library section's
                 "include", which ResolvePlan now walks as library roots
  Judgement: under the project's own roots (TOwnRoots) = a missed project
  unit; outside = third-party, the library is where it belongs.
  --------------------------------------------------------------------------- }
const
  RECONCILE_FIX_PROJECT = 'project';
  RECONCILE_FIX_LIBRARY = 'library';
  RECONCILE_FIX_NONE    = 'none';    // a {$I} include: reported, never a fix target
  { The Source value that makes a manifest section the platform library. }
  LIBRARY_SECTION_SOURCE = 'registry-libraries';

/// <summary>Open the platform LIBRARY index for a lint run, but ONLY when its
/// schema is current. Returns nil (with a reason in AWhy) otherwise.</summary>
/// <remarks>
///  WHY THIS EXISTS -- a crash, not a tidiness point. The four lint entry points
///  each opened the library index with a bare TSQLiteSymbolStore.Create wrapped
///  in `except -> nil`, on the documented "never migrate someone else's
///  gigabytes as a side effect of linting" policy. That is right, and it was
///  also unsafe, because Create does not RAISE on a stale schema -- it returns a
///  CRIPPLED store. The constructor only calls PrepareStatements when
///  IsSchemaCurrent, so on a stale DB every prepared FQ* query stays nil and the
///  first read dereferences one: an access violation inside
///  Data.DB.TDataSet.GetActive, reported as `lint-all: skip &lt;file&gt;` with no
///  hint that the library index was the cause.
///
///  Nothing had ever exercised that path, because the library index was always
///  at the current schema. SCHEMA_VERSION 21 -> 22 made every library index
///  stale until its re-parse, and lint-all crashed on every file. The bump
///  EXPOSED this; it did not introduce it, and any future bump would do the same.
///
///  Degrading is the correct behaviour and the call sites already expect nil --
///  a project store alone cannot resolve TFDQuery down to TDataSet, so
///  datamodule member classification gets weaker, which is exactly what the
///  existing warning at those sites says. Crashing is not a stronger form of
///  that; it is a different outcome entirely.
/// </remarks>
function OpenLibraryStoreIfCurrent(const ADbPath: string; out AWhy: string): ISymbolStore;

// AutoDoc multi-DB (Task 6): resolves every --db the user passed (via
// ResolveConsumerDbs) OTHER than the primary AArgs.DbPath, opens each
// read-only, and returns the ones that opened cleanly. Used to populate
// TDocBatchOptions.ExtraStores / BuildFor's AExtraStores so a symbol's
// name-based callers/used-in facts can span multiple index DBs. A store
// that fails to open (schema stale, file missing) is silently skipped --
// this is a facts-enrichment path, not a hard dependency. Returns an empty
// (non-nil) array when the user passed a single --db or none.
/// <summary>Opens the project indexes of a run beside the primary one, read-only.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="APrimaryDb">The index that is open already.</param>
/// <returns>The stores; the caller holds the references.</returns>
function OpenExtraStoresExcept(const AArgs: TArgs; const APrimaryDb: string): TArray<ISymbolStore>;

/// <summary>The setting docs.max_return_cases of the manifest.</summary>
/// <returns>The cap; the default when the manifest cannot be read.</returns>
function LoadDocMaxReturnCases: Integer;

/// <summary>The setting docs.max_callers of the manifest.</summary>
/// <returns>The cap; the default when the manifest cannot be read.</returns>
function LoadDocMaxCallers: Integer;

/// <summary>Gives the exception check of doc-drift the library index of this run.</summary>
/// <param name="AArgs">The parsed command line.</param>
procedure AttachDocDriftLibrary(const AArgs: TArgs);

/// <summary>The platform an index run works for.</summary>
/// <param name="APlatform">The platform that was named, or ''.</param>
/// <param name="ADproj">The project file, or ''.</param>
/// <returns>The named one, else the project's active one, else Win32.</returns>
/// <remarks>
/// ONE definition of the default, because two callers deriving it separately is
/// precisely the defect this closes (INBOX-indexer-fingerprint-disagrees-between-
/// entry-points). ResolveIndexProfile turned '' into Win64 privately, so a
/// closure section PARSED as Win64 while the fingerprint recorded plat='' -- and
/// the ad-hoc `index &lt;dir&gt; --db` path, which resolves a real token, recorded
/// plat=win64 for the same database. Alternating the two entry points made
/// Prev &lt;&gt; Cur every time and re-parsed every file in scope for no engine
/// change, which silently disabled per-file resume on the manifest path -- the
/// path the 12.5-hour library walk uses.
///
/// The fingerprint must describe what preprocessing ACTUALLY did, and what it
/// did is resolve the token. Recording the unresolved token was the bug; callers
/// that hold a project pass the RESOLVED platform (TActiveBuild.Platform) to the fingerprint.
/// </remarks>
function EffectiveIndexPlatform(const APlatform: string; const ADproj: string = ''): string;

/// <summary>1.70 FIXACC: the project file whose build an index run resolves for ARoot: the
/// .dproj of the same name beside a .dpr / .dpk root when one exists, else ARoot itself.</summary>
/// <param name="ARoot">A .dproj, .dpr or .dpk path, or '' for the built-ins build.</param>
/// <returns>The sibling .dproj, or ARoot unchanged (also for '' and for a .dproj).</returns>
/// <remarks>Never raises. The closure is still walked from ARoot; only the build (platform,
/// config, defines) comes from the .dproj, as the IDE builds that project.</remarks>
function IndexBuildRoot(const ARoot: string): string;

/// <summary>A7-I: the full active build an INDEX run preprocesses a PROJECT section
/// against: the .dproj's ACTIVE Config marker (or AConfig, which wins), the
/// delphilsp.json -D set only when the .dproj has no Config marker (owner D1), the
/// platform built-ins always unioned in.</summary>
/// <param name="ADproj">Path to a .dproj, or '' for the built-ins build (library / folder sections).</param>
/// <param name="APlatform">Section / --platform token. A non-empty token ALWAYS decides the platform: a
/// Win64 library DB must not become Win32 because a project marker says so. '' -&gt; the .dproj's active
/// Platform, else Win32 (EffectiveIndexPlatform, ruling a3).</param>
/// <param name="AConfig">--build-config; '' = the .dproj's own active Config marker.</param>
/// <returns>The resolved build; Dproj = '' and Config = '' for the built-ins build.</returns>
/// <remarks>Never raises. Unlike ResolveIndexProfile (kept as-is for lint / lsp / rename, which
/// resolve Release) this reads the ACTIVE config.
/// 1.70 FIXACC: a .dpr / .dpk with a .dproj of the same name beside it resolves THAT .dproj's
/// build (IndexBuildRoot), so `index --project X.dpr` stamps what `index --project X.dproj`
/// stamps. Before, the .dpr (no Config marker) fell to X.delphilsp.json while it already took the
/// .dproj's platform: ACCEPT-170 found the Loader database flipped between cfg=&lt;json&gt; and
/// cfg=debug, a whole re-parse per switch.</remarks>
function ResolveIndexBuild(const ADproj, APlatform, AConfig: string): TActiveBuild;

/// <summary>The part of a unit a doc write must never change: every line that
/// is not a <c>///</c> comment -- a banner line of four or more slashes is not
/// one -- joined.</summary>
/// <remarks>Compared before and after an apply. Leading whitespace is kept, so
/// a re-indent counts as a change too -- the writer has no business reflowing
/// code either.</remarks>
function DocCodeSkeleton(const AText: string): string;

/// <summary>The setting defaultPlatform of the manifest.</summary>
/// <returns>The platform; '' when it is not set or the manifest cannot be read.</returns>
function ManifestDefaultPlatform: string;

/// <summary>The library-section databases of the manifest this run loads (RQ-6b,
/// lane 150); empty, with one stderr NOTE, when the manifest will not load.</summary>
/// <returns>LibrarySectionDbs of TManifestIO.Load(engine dir, cwd), or nil.</returns>
/// <remarks>A manifest that does not load names no library, so every caller then
/// treats nothing as a library -- the same degradation SplitConsumerDbs makes.</remarks>
function ManifestLibraryDbs: TArray<string>;

/// <summary>The tags [class] and [impl A-B] of a routine in the text rows.</summary>
/// <param name="ASym">The routine.</param>
/// <returns>'' when neither applies.</returns>
function ImplAndClassTags(const ASym: TSymbol): string;

/// <summary>Writes one line of the usage log for a verb that reads.</summary>
/// <param name="AVerb">The verb.</param>
/// <param name="ADbPath">The index.</param>
/// <param name="ATokens">The size of the answer.</param>
/// <param name="AFilePaths">The files the answer stands for.</param>
procedure LogReaderUsage(const AVerb, ADbPath: string; ATokens: Int64; const AFilePaths: TArray<string>);

/// <summary>1.65 ORMQ165 (T14): `query find-callers --name X --receiver-type <mask>` -- the call sites of every
/// routine named X whose receiver's static type matches the mask (e.g. only the Assign calls made on a
/// generated ORM class).</summary>
/// <param name="AArgs">--name (bare routine name), --receiver-type (ReceiverType; a type name, qualified name or
/// `*` / `?` mask, case-insensitive), --json.</param>
/// <param name="APaths">The databases DoQuery resolved; each is opened read-only.</param>
/// <returns>0 when at least one site is kept; 1 when none is (JSON `[]`); 2 when a stale database refuses
/// the run.</returns>
/// <remarks>Resolved sites (call_edges) and library-bound sites (refs.external_target, confidence
/// 'external'); see DRagLint.Query.Callers.ReceiverTypedCallersForName. Pinned by DLTester DLT.T3s10.V165Ormq.</remarks>
function DoFindCallersByReceiverType(const AArgs: TArgs; const APaths: TArray<string>): Integer;

/// <summary>Builds the effective TLintConfig for a command: discovers the config
/// file (--config; else lint.config of the project settings; else beside --project; else the nearest one above
/// the file / the --db; else above the project the --db was indexed from; LAST the CWD, only when no project is known), applies the named --profile,
/// and composes --disable/--enable from the command line.</summary>
/// <exception cref="EUnknownProfile">The profile that --profile, the project setting lint.profile or the config's "profile" key names does not exist.</exception>
function LoadLintConfig(const AArgs: TArgs): TLintConfig;

/// <summary>The files the document verbs leave out.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>A test for one path; True = left out.</returns>
function DocExcludePredicate(const AArgs: TArgs): TFunc<string, Boolean>;

/// <summary>True when stdout is carrying a machine-readable DOCUMENT (JSON or
/// SARIF) rather than human text, so a single line of prose on stdout makes the
/// whole document unparseable.</summary>
/// <param name="AArgs">Parsed CLI args; only the output-format fields are read.</param>
/// <returns>True for --json, --preview-json (one refactor-preview/1 document), --format json and --format sarif.</returns>
/// <remarks>The one predicate every prose writer in a finding-producing command
/// must consult. Two separate regressions (the SARIF store-message and the
/// `lint-all: scanning N` banner) were each fixed by gating THAT writer, which
/// left the class alive for the next writer added; route through
/// <see cref="EmitStatusLine"/> instead of adding another per-site gate.</remarks>
function IsMachineReadableOutput(const AArgs: TArgs): Boolean;

/// <summary>Writes one human-facing status/progress/diagnostic line to stdout on
/// the text path, and to stderr whenever the selected output format is
/// machine-readable.</summary>
/// <param name="AArgs">Parsed CLI args; decides the destination stream.</param>
/// <param name="AText">The line to write, without a trailing newline.</param>
/// <remarks>Text output stays byte-identical -- the redirect only happens on the
/// --json / --format sarif paths, where the line was corrupting the document.</remarks>
procedure EmitStatusLine(const AArgs: TArgs; const AText: string);

/// <summary>Writes one purely informational note (progress, scope, skip counts) to stdout on the text
/// path and NOWHERE under a machine-readable format (--json, --format json|sarif).</summary>
/// <param name="AArgs">Parsed CLI args; decides whether the note is written.</param>
/// <param name="AText">The line, without a trailing newline.</param>
/// <remarks>LINTJSON-STDERR: a consumer that merges stdout and stderr (2&gt;&amp;1) must still get ONE
/// parseable document, so on the success path stderr stays empty under JSON. ERROR and WARNING lines
/// keep using EmitStatusLine (stderr); only notes whose absence loses no failure information use this.</remarks>
procedure EmitNoteLine(const AArgs: TArgs; const AText: string);

/// <summary>Computes the given cacheable rules live into a fresh entry (key unset).</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The library index or nil.</param>
/// <param name="ARules">Rule ids, each one of CACHED_RULES.</param>
/// <returns>The entry: RuleIds = ARules, Findings = their findings in ARules order.</returns>
function ComputeRuleCacheEntry(const AStore, ALibStore: ISymbolStore;
  const ARules: TArray<string>): TRuleCacheEntry;

/// <summary>Names the check that starts, for DRAGLINT_DEBUG and DRAGLINT_PROFILE.</summary>
/// <param name="AName">The check, 'end' to close the last one.</param>
procedure TraceLintChecker(const AName: string);

/// <summary>Removes the work folders whose process has ended.</summary>
/// <param name="ATempRoot">The temporary folder.</param>
/// <param name="APrefix">The start of the folder names, the process id follows it.</param>
procedure SweepDeadOwnerDirs(const ATempRoot, APrefix: string);

/// <summary>Runs the checker that produces the whole-routine metric rule ARuleId
/// over APath at the thresholds lint uses, and returns its findings.</summary>
/// <param name="APath">The .pas file to measure.</param>
/// <param name="ARuleId">One of the seven IsRoutineMetricRule ids. For the four
/// rules CheckRoutineMetrics produces together (too-many-parameters,
/// too-many-locals, method-too-long, deep-nesting) the findings of ALL FOUR come
/// back; callers filter by RuleId.</param>
/// <param name="ACfg">The effective lint config (LoadLintConfig).</param>
/// <returns>The checker's findings, each anchored where lint reports it.</returns>
/// <remarks>THE ONE PLACE lint, lint-all and allow measure these rules (1.31.5
/// B-10/B-11). allow used to re-measure at threshold 1 so "every routine
/// reports", but each checker stops at 200 findings, so on a big file the
/// routine lint reported was past the cap and allow refused the very line the
/// stale hint told the operator to pass. Same function, same thresholds = the
/// same anchor and the same measured value, by construction.</remarks>
function RoutineMetricFindings(const APath, ARuleId: string; const ACfg: TLintConfig): TArray<TLintFinding>;

/// <summary>The files a set of edits rewrites, with their new bytes.</summary>
/// <param name="AEdits">The edits.</param>
/// <returns>One entry per file.</returns>
function EditedFiles(const AEdits: TArray<TTextEdit>): TArray<TGateFile>;

/// <summary>Writes a verb's text edits through the compile gate (E-COMPILEGATE-ADOPT): baseline build,
/// all-or-nothing write under backups, after build, rollback on a compile error.</summary>
/// <param name="AEdits">The verb's edits, any number of files.</param>
/// <param name="AVerb">The verb the progress lines and the backup header name.</param>
/// <param name="AArgs">Parsed CLI args: --project (the .dproj the gate builds), --platform, --rsvars,
/// --build-timeout, --no-backup.</param>
/// <param name="ATouched">Files written; 0 when refused.</param>
/// <param name="AAlsoProjects">T09 (1.51.1): the other .dproj files that compile the edited units (a naming rename in a
/// shared unit); each is built before and after too. nil = --project only.</param>
/// <param name="ABaselineMayFail">1.62 OWED-FIX (find-unit): a project that does not build BEFORE the write is not
/// refused; the write is still kept only when the project builds AFTER it. False = the gate's dirty-baseline refusal.</param>
/// <returns>True when the project builds with the edits applied (and they are on disk); False when refused, the
/// reason is on stderr and nothing is changed.</returns>
/// <remarks>Used only when --apply AND --project are given (lint --fix: by default when --project names an existing
/// .dproj, unless --no-compile-gate). Without --project the verb writes as it always did, with no build: a verb that
/// never needed a project must keep working without one. Writes GateMessageReport to stderr (P14): the error, warning
/// and hint counts of build 1 and build 2, every error line, and the warnings and hints build 2 added.</remarks>
function ApplyEditsGated(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; out ATouched: Integer; const AAlsoProjects: TArray<string> = nil; ABaselineMayFail: Boolean = False): Boolean;

/// <summary>Compiles the edited files before they are written.</summary>
/// <param name="AEdits">The edits.</param>
/// <param name="AVerb">The verb, for the messages.</param>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AAlsoProjects">More projects to compile.</param>
/// <param name="ABaselineMayFail">True when the project may fail before the edit.</param>
/// <param name="ATouched">The number of files.</param>
/// <param name="AGate">What the gate found.</param>
/// <returns>True when the edits may be written.</returns>
function RunEditsGate(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; const AAlsoProjects: TArray<string>; ABaselineMayFail: Boolean; out ATouched: Integer; out AGate: TGateOutcome): Boolean;

/// <summary>Says that an index is not finished, for the verbs that write comments.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AStore">The index.</param>
/// <returns>True = not finished, the message is written.</returns>
function DocIndexUnfinished(const AArgs: TArgs; const AStore: ISymbolStore): Boolean;

/// <summary>The word for what a document run did.</summary>
/// <param name="AAction">The action.</param>
/// <returns>The word.</returns>
function DocActionWord(AAction: DRagLint.Doc.Document.TDocumentAction): string;

/// <summary>The project tag for a database path: its file base name, with every
/// character the tag grammar reserves replaced by '_'.</summary>
/// <param name="ADbPath">The primary index, e.g.
/// `C:\Projects\DataCopy\_D-RAG\DataCopy.sqlite`; '' allowed.</param>
/// <returns>`DataCopy` for the example; '' for ''.</returns>
/// <remarks>
/// Under the _D-RAG layout a project DB is named after the project FILE,
/// so this is the owner's ruled tag ("the .dproj base name") without having to
/// know which .dproj opened it. `[`, `]`, `,` and blanks delimit a tag set
/// (`[A,B]entry`) and cannot appear inside one.
/// </remarks>
function ProjectTagOfDb(const ADbPath: string): string;

{ PROJECT_TAG_KEY and SanitizeProjectTag live in DRagLint.Project.Coherence,
    so the multi-project rename can read the tag without linking this unit. }
/// <summary>The project tag a run writes into, and reaps from, inbound doc-fact
/// entries -- resolved once the run's primary index is open.</summary>
/// <param name="AStore">The run's primary store, already open; nil allowed.</param>
/// <param name="ADbPath">That store's database path.</param>
/// <param name="AArgs">Reads DbPaths and ProjectPath.</param>
/// <returns>'' with more than one --db (facts from several indexes are not one
/// project's to claim); otherwise, first match wins: the explicit --project
/// file's base name, the index's stored `project_tag` (PROJECT_TAG_KEY), the
/// database's base name (ProjectTagOfDb). Always sanitized.</returns>
/// <remarks>
/// WHY THE STORED FACT BEATS THE FILE NAME (D27, 2026-09-24). The tag used to
/// be ProjectTagOfDb alone, which is right only while a DB is named after its
/// project. A scratch copy (`self.sqlite`), a renamed or test DB tagged every
/// reconciled entry with ITS name, and ReconcileContent then read the entries
/// the real project had tagged as another project's -- false doc-drift on
/// every tagged block. Both index paths now stamp the project file's name into
/// schema_meta, so the tag travels with the index. An index built before that
/// has no stamp and keeps the old answer until its next project index run.
/// The dispatcher still sets the DB-name default before any store is open; the
/// doc and lint verbs override it with this once theirs is.
/// </remarks>
function ProjectTagFor(const AStore: ISymbolStore; const ADbPath: string; const AArgs: TArgs): string;

/// <summary>The `.pas`/`.dpr` files `doc-forget --scope` names: the file
/// itself, or every such file under the folder (`__history`/`__recovery`
/// skipped), sorted.</summary>
/// <param name="AScope">A file or a directory.</param>
/// <param name="AFiles">The files, or nil when the scope does not exist.</param>
/// <returns>False when AScope is neither a file nor a directory.</returns>
function DocForgetFiles(const AScope: string; out AFiles: TArray<string>): Boolean;

/// <summary>Prints `doc-forget --list-tags`: every tag in AFiles with its
/// entry count, plus the untagged entries sitting in tagged blocks.</summary>
/// <param name="AFiles">The files in scope.</param>
procedure DocForgetListTags(const AFiles: TArray<string>);

/// <summary>The TDocForgetOptions a `doc-forget` command line asks for.</summary>
/// <param name="AArgs">Reads ProjectPath (as a TAG name), DocForgetRename,
/// DocForgetUntagged.</param>
/// <param name="AOpts">The options; meaningful only when the result is ''.</param>
/// <returns>'' when valid; otherwise the error to print.</returns>
function DocForgetOptions(const AArgs: TArgs; out AOpts: TDocForgetOptions): string;

/// <summary>1.62 OWED-FIX: writes the edits of a text fixer verb (find-unit, safe-delete) through the compile gate, as
/// DoExtractMethod does (1.52 GATE2): the gate builds --project, else the database's project, else the project that
/// names AFile.</summary>
/// <param name="AEdits">The verb's edits; not empty.</param>
/// <param name="AVerb">The verb: names the stderr lines, the backup header and the control channel.</param>
/// <param name="AArgs">Parsed CLI args: --project, --db, --no-compile-gate, --no-backup, --platform, --rsvars,
/// --build-timeout.</param>
/// <param name="AFile">The unit the edits are for; '' skips the walk for its project.</param>
/// <param name="ABaselineMayFail">Passed to ApplyEditsGated: True lets a project that does not build BEFORE the write
/// through (find-unit); the write is kept only when it builds AFTER.</param>
/// <param name="ATouched">Files written; 0 when refused.</param>
/// <param name="AExit">The verb's exit code when the result is False: 2 = no project found (REFUSED (no-project)),
/// 1 = the gate refused or was stood down (rolled back). 0 when the result is True.</param>
/// <returns>True when the edits are on disk: gated and built, or written unbuilt under --no-compile-gate.</returns>
/// <remarks>Writes the gate's note or refusal to stderr. With a --db the stand-down channel listens while the gate
/// builds: `drag-lint shutdown --db` kills the build and rolls the write back. Runner:
/// tests\autotest\run_v162_OWEDFIX.ps1 (N, G, P).</remarks>
function WriteFixerEdits(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; const AFile: string;
  ABaselineMayFail: Boolean; out ATouched, AExit: Integer): Boolean;

/// <summary>The project file that the manifest says owns an index.</summary>
/// <param name="ADbPath">The index.</param>
/// <returns>'' when no section names it.</returns>
function ManifestProjectFileForDb(const ADbPath: string): string;

/// <summary>The folder a lint run takes its settings from.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="ADbPath">The index.</param>
/// <returns>'' when none can be determined.</returns>
function LintAnchorDir(const AArgs: TArgs; const ADbPath: string): string;

/// <summary>Makes the paths of compiler findings absolute and drops repeated ones.</summary>
/// <param name="AFindings">The findings.</param>
/// <param name="ABaseDir">The project's folder.</param>
/// <returns>The findings.</returns>
function NormalizeFindings(const AFindings: TArray<TCompilerFinding>; const ABaseDir: string): TArray<TCompilerFinding>;

/// <summary>A file time as one number.</summary>
/// <param name="AFT">The file time.</param>
/// <returns>Units of 100 nanoseconds.</returns>
function FileTimeToI64(const AFT: TFileTime): Int64;

/// <summary>Reads the time of the last write, exactly.</summary>
/// <param name="APath">The file.</param>
/// <param name="AFT">The time.</param>
/// <returns>False when the file cannot be opened.</returns>
function ReadFileWriteTime(const APath: string; out AFT: TFileTime): Boolean;

/// <summary>Sets the time of the last write, exactly.</summary>
/// <param name="APath">The file.</param>
/// <param name="AFT">The time.</param>
/// <returns>False when the file cannot be opened.</returns>
function SetFileWriteTime(const APath: string; const AFT: TFileTime): Boolean;

/// <summary>Removes this process's dcc work folder, best effort.</summary>
/// <remarks>Called when check-unit ends (also on failure) and at process exit for every other caller of
/// CompileUnitInContext. A file dcc still holds leaves the folder behind; it never raises.</remarks>
procedure DropCheckUnitWorkDir;

/// <summary>Compiles one unit with the search path of its project.</summary>
/// <param name="AUnitPath">The unit.</param>
/// <param name="AProject">The project file.</param>
/// <param name="APlatform">The platform, or ''.</param>
/// <param name="AShadow">A folder whose copy of the unit is compiled instead, or ''.</param>
/// <param name="ADefines">Conditional defines separated by ';', or '' for those of the active build of AProject.</param>
/// <returns>The compiler's findings and exit code.</returns>
function CompileUnitInContext(const AUnitPath, AProject, APlatform, AShadow: string; const ADefines: string = ''): TCompileCheckResult;

/// <summary>The name of a kind of doc drift in the output.</summary>
/// <param name="AKind">The kind.</param>
/// <returns>The name.</returns>
function DocDriftKindStr(AKind: TDocDriftKind): string;

/// <summary>Warns when a 32-bit process opens a large index.</summary>
/// <param name="ADbPath">The index.</param>
/// <param name="ASizeGuardMB">The limit, 0 for every file that is not empty.</param>
/// <param name="AForce32">True behaves like a 32-bit process.</param>
procedure SizeGuardCheck(const ADbPath: string; ASizeGuardMB: Integer; AForce32: Boolean);

/// <summary>The library index of this run's platform, from the manifest.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>'' when there is none.</returns>
function LintLibraryDb     (const AArgs: TArgs): string        ;

/// <summary>The first library index of the run.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>'' when there is none.</returns>
function ResolveLibraryDb(const AArgs: TArgs): string        ;

/// <summary>Every existing LIBRARY index of the manifest for this run's platform, in
/// manifest resolution order (151 RC).</summary>
/// <param name="AArgs">Parsed args; CheckPlatform and ProjectPath pick the platform.</param>
/// <returns>Existing DB paths, no duplicates; empty when the manifest names none or
/// cannot be read.</returns>
/// <remarks>A manifest may split the platform library across several sections (RTL in
/// one, a vendor library in another); a reader that keeps only the first misses every
/// type of the others, and a proof read on a partial library can call a name unique
/// that is not (DLTester DLT.T4fs13.RedundantCastMultiLibrary). ResolveLibraryDb keeps the
/// first for the single-store callers. Never raises.</remarks>
function ResolveLibraryDbs(const AArgs: TArgs): TArray<string>;

/// <summary>The folders a manifest's library section(s) list in "include",
/// as absolute paths without a trailing delimiter.</summary>
/// <param name="AManifest">A parsed manifest; Default() yields none.</param>
/// <returns>One entry per include, in manifest order; relative entries are
/// resolved against the manifest's RootDir.</returns>
/// <remarks>The same resolution ResolvePlan applies when it adds these folders
/// to every library plan item's Roots, so "is in the library" means the same
/// thing to reconcile, to lint and to `index --all`.</remarks>
function ManifestLibraryIncludeRoots(const AManifest: TIndexManifest): TArray<string>;

/// <summary>Which fix the T-22 judgement recommends for one MISSING item.</summary>
/// <param name="AOwn">The project's own roots. An unusable declaration (Error
/// set) recommends the default for every item rather than guessing.</param>
/// <param name="AItem">A MISSING item from TProjectReconciler.Analyze.</param>
/// <returns>RECONCILE_FIX_PROJECT for a unit under the own roots,
/// RECONCILE_FIX_LIBRARY for one outside them, RECONCILE_FIX_NONE for a $I include.</returns>
function ReconcileSuggestedFix(const AOwn: TOwnRoots; const AItem: TReconcileItem): string;

/// <summary>1.52.2 Q5: the folders unit-not-in-dpr leaves out of the compile closure -- the
/// library / third-party roots of AProjectFile's Delphi.</summary>
/// <param name="AProjectFile">The project's .dproj or .dpr.</param>
/// <returns>The registry library paths (MembershipLibraryRoots) plus the manifest Library
/// section's "include" folders; nil when the project file does not exist.</returns>
/// <remarks>The same "in the library" set unit-not-in-library and reconcile-project use. The
/// manifest is the engine's merged with the .drag-lint.json the working-directory walk finds.
/// A library resolver that cannot be opened is not a lint failure: nil (nothing excluded).</remarks>
function UnitNotInDprLibraryRoots(const AProjectFile: string): TArray<string>;

/// <summary>The file of the built-in house-style profiles this run reads.</summary>
/// <param name="AArgs">The run; --rules-dir names another rules folder.</param>
/// <returns>house-profiles.json in the rules folder; the file need not exist.</returns>
function HouseProfilesPath(const AArgs: TArgs): string;

implementation

uses
  DRagLint.CLI.RenewHint
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.Core.RuleFiles { RuleDataFile }
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Query.CopyShadow { 1.67 COND-READ: merging readers drop library rows of a file a project index holds as a conditional copy }
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.LibraryReady { library-first resolve: readiness probe + platform choice (plan 2026-10-28) }
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , System.Diagnostics { TStopwatch -- DRAGLINT_PROFILE per-phase lint-all timing }
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , Data.DB
  , FireDAC.Comp.Client
  , TreeSitter
  , DRagLint.Project.TargetStudio { GH #13: the library path of the project's Delphi }
  , DRagLint.Storage.SQLite
  , DRagLint.Storage.Schema { 150 SC: IsSchemaReadable / SchemaUnreadableReason -- the schema read gate of the library openers }  // dl:unit DRagLint.Storage.Schema accepted -- 150 SC: SCHEMA_READ_MIN (and SCHEMA_VERSION) are the read-compat bounds every read gate compares; they travel with the schema
  , DRagLint.Core.UsageLog { RecordUsage + BuildGainReport behind `gain` }
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.Core.StudioEnv { TStudioEnv: the ONLY source of a RAD Studio path }
  , DRagLint.Lint.RuleCatalog  // dl:unit DRagLint.Lint.RuleCatalog accepted -- default_cognitive_threshold, default_cyclomatic_threshold, default_method_too_long belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.Compliance
  , DRagLint.Lint.ProjectRules
  , DRagLint.Project.Resolver
  , DRagLint.Project.ContextFile
  , DRagLint.Core.ContextDefaults
  , DRagLint.Project.Coherence  // dl:unit DRagLint.Project.Coherence accepted -- project_tag_key belong to the interface of that unit; this unit only reads or sets them there
  , Vcl.Graphics // v0.95 Task 1: clBlack/clRed for DoContrastSelfTest
  , DRagLint.Doc.Harvest
  , DRagLint.Refactor.ExtractMethod
  , DRagLint.Diagnostics.AstChecks
  , DRagLint.Index.Plan
  , DRagLint.Query.Callers { v(hover bundle): shared with the LSP -- find-callers renders from it }
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.Settings { settings verb (1.53 SETTINGS-CORE) }
  , DRagLint.Project.Settings
  , DRagLint.CLI.ConfigAnchor; { 1.53 BUGS: the lint config of the project an index was built from }

function OpenLibraryStoreIfCurrent(const ADbPath: string; out AWhy: string): ISymbolStore;
var
  Found, Expected: Integer;
begin
  Result:= nil;
  AWhy  := '';
  if (ADbPath = '') or (not TFile.Exists(ADbPath)) then Exit;
  try
    Result:= TSQLiteSymbolStore.Create(ADbPath);
  except
    on E: Exception do
    begin
      Result:= nil;
      AWhy  := Format('failed to open library store %s: %s', [ADbPath, E.Message]);
      Exit;
    end;
  end;
  { 150 SC: the schema read gate -- readable (>= SCHEMA_READ_MIN), not current }
  Result.IsSchemaCurrent(Found, Expected);
  if not IsSchemaReadable(Found) then
  begin
    Result:= nil;
    AWhy  := Format('library index %s is schema v%d, this build needs v%d (reads v%d..v%d) -- ' +
                    'skipping it for this run; re-index it to restore full ancestry resolution',
                    [ADbPath, Found, SCHEMA_READ_MIN, SCHEMA_READ_MIN, SCHEMA_VERSION]);
  end;
end;

{ WHICH DB IS "EXTRA" DEPENDS ON WHICH ONE IS PRIMARY, and the two verbs used to
  disagree about that: `document` opened AArgs.DbPath -- the LAST --db, because
  the parser overwrote it -- while `lint-all` opened ResolveConsumerDbs' FIRST
  existing entry. Excluding AArgs.DbPath on the lint path therefore excluded the
  WRONG store: on `lint-all --db A --db B` it dropped B and handed back [A], the
  very store already open as primary, so a cross-DB fact could never be accounted
  for and doc-drift reported the block stale forever. Measured 2026-08-24.

  SINCE 2026-08-25 (owner ruling, ParseArgs) the FIRST --db is the primary for
  BOTH verbs, so AArgs.DbPath and ResolveConsumerDbs[0] name the same store for
  an explicit --db list and the contradiction is gone. The fixture that pins it
  is DLTester DLT.D2b2.DocDriftExtraStores.

  The exclusion stays a PARAMETER regardless: with NO --db, ResolveConsumerDbs
  supplies the manifest set and may spell the primary differently from anything
  in DbPaths, so a caller that knows which store it actually opened must be able
  to say so. A caller that does not gets the AArgs.DbPath default. }
function OpenExtraStoresExcept(const AArgs: TArgs; const APrimaryDb: string): TArray<ISymbolStore>;
var
  D  : string      ;
  EOk: Boolean     ;
  ES : ISymbolStore;
begin
  SetLength(Result, 0);
  if Length(AArgs.DbPaths) < 2 then Exit;

  for D in AArgs.DbPaths do
    { ExpandFileName, not SameText: the primary arrives from ResolveConsumerDbs
      and may be spelled differently from the raw --db the user typed. }
    if not SameText(ExpandFileName(D), ExpandFileName(APrimaryDb)) then
    begin
      { A DB that will not open at all (not a SQLite file) is skipped like a stale
        one: this is facts enrichment, and a corrupt library was already reported
        once by DropUnreadableLibraryDb (CLIFIX C1). }
      try
        ES:= OpenReadOnlyStore(D, EOk);
      except
        on Exception do
        begin
          ES := nil;
          EOk:= False;
        end;
      end;
      if EOk and (ES <> nil) then Result:= Result + [ES];
    end;
end;

// Task 10 (Batch A item 1): reads the docs.max_return_cases cap for the doc
// verbs (document / document --project / document-all). Loads the manifest
// the same way ResolveConsumerDbs/size-guard do (TManifestIO.Load(engine dir
// beside the exe, current working dir walking up for a local override)) and
// returns Manifest.Docs.MaxReturnCases. Best-effort: any load failure (missing
// files, malformed JSON) falls back to 20 (TDocSettings.Defaults), so a doc
// verb never errors out over a manifest problem -- it just enumerates with the
// default cap.
function LoadDocMaxReturnCases: Integer;
var
  DocManifest: TIndexManifest;
begin
  Result:= 20;
  try
    DocManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= DocManifest.Docs.MaxReturnCases;
  except  // dl:ok bare-except@2abd -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    Result:= 20;
  end;
end;

// Whole-Project Auto-Document Phase 1 Task 1: reads the docs.max_callers cap
// for the doc verbs (document / document --project / document-all), mirroring
// LoadDocMaxReturnCases exactly (same manifest discovery: engine dir beside the
// exe + current working dir walking up for a local override). Best-effort: any
// load failure (missing files, malformed JSON) falls back to 5
// (TDocSettings.Defaults.MaxCallers), so a doc verb never errors out over a
// manifest problem -- it just caps "Called from:" at the default 5. Unlike
// LoadDocMaxReturnCases's absent-docs-section default (which must stay 20 for
// back-compat), MaxCallers is a brand-new knob: ParseTextEx already seeds
// Docs.MaxCallers to 5 (TDocSettings.Defaults) whenever a 'docs' block is
// absent, on EVERY load path (global-only/local-only/both/neither) -- so this
// loader's default and the manifest's absent-section default agree.
function LoadDocMaxCallers: Integer;
var
  DocManifest: TIndexManifest;
begin
  Result:= 5;
  try
    DocManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= DocManifest.Docs.MaxCallers;
  except  // dl:ok bare-except@e81c -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    Result:= 5;
  end;
end;

{ Gives the doc-drift exception check the library index of this run (--library-db, else the project's platform library).
  The lint path and the doc-drift verb both need it: with no library a cref on a library class is "cannot verify". }
procedure AttachDocDriftLibrary(const AArgs: TArgs);
begin
  { C9: the doc-drift exception check asks the library about RTL callees. Resolved
    on first use only: ResolveLibraryDb walks the manifest, and most runs never get
    as far as a cref nothing else satisfied. }
  var LibArgs: TArgs:= AArgs;
  var LibDb: string:= '';
  var LibAsked: Boolean:= False;
  TDocDrift.SetLibraryLocator(
    function: ISymbolStore
    var
      Why: string;
    begin
      if not LibAsked then
      begin
        LibDb:= LintLibraryDb(LibArgs);
        LibAsked:= True;
      end;
      Result:= OpenLibraryStoreIfCurrent(LibDb, Why);
    end);
end;

function EffectiveIndexPlatform(const APlatform: string; const ADproj: string = ''): string;
const
  CNoPlatformDefault = 'Win32'; // ruling a3: no platform named anywhere -> Win32
begin
  Result:= APlatform;
  if Result = '' then Result:= PlatformOfDproj(ADproj);
  if (Result = '') and (ADproj <> '') then
  begin
    { a marker-less .dproj: the IDE's <project>.delphilsp.json (dllname dcc32/dcc64) names the
      active platform -- ResolveActiveBuild's own order (marker, delphilsp, default) }
    var LspDefs: TArray<string>;
    var LspNums: TArray<TPair<string, Integer>>;
    var LspSws : TArray<TPair<string, Boolean>>;
    var LspPlat: string;
    if ReadDelphiLspDefines(ADproj, LspPlat, LspDefs, LspNums, LspSws) then Result:= LspPlat;
  end;
  { the manifest's defaultPlatform before the a3 fallback: a platformless .dpr under a manifest that
    says Win64 preprocesses AND picks its library as Win64 (run_library_resolve_marker step d) }
  if Result = '' then Result:= ManifestDefaultPlatform;
  if Result = '' then Result:= CNoPlatformDefault;
end;

function IndexBuildRoot(const ARoot: string): string;
begin
  Result:= ARoot;
  var Ext: string:= ExtractFileExt(ARoot);
  if not (SameText(Ext, '.dpr') or SameText(Ext, '.dpk')) then Exit;
  var Sibling: string:= ChangeFileExt(ARoot, '.dproj');
  if FileExists(Sibling) then Result:= Sibling;
end;

function ResolveIndexBuild(const ADproj, APlatform, AConfig: string): TActiveBuild;
begin
  var Root: string:= IndexBuildRoot(ADproj);
  Result:= ResolveActiveBuild(Root, EffectiveIndexPlatform(APlatform, Root), AConfig, True);
end;

function DocCodeSkeleton(const AText: string): string;
var
  L    : TStringList;
  Keep : TStringList;
begin
  L   := TStringList.Create;
  Keep:= TStringList.Create;
  try
    L.Text:= AText;
    for var LItem in L do
      if not StartsText('///', TrimLeft(LItem)) or IsBannerSlashLine(LItem) then Keep.Add(LItem);
    Result:= Keep.Text;
  finally
    Keep.Free;
    L.Free;
  end;
end;

{ The manifest default platform, the last resort of the library-platform choice; '' when the manifest
  will not load (every caller then lets ResolveLibraryDb's own detection decide). }
function ManifestDefaultPlatform: string;
begin
  Result:= '';
  try
    Result:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir).Settings.DefaultPlatform;
  except
    on E: Exception do Result:= '';
  end;
end;

function ManifestLibraryDbs: TArray<string>;
begin
  try
    Result:= LibrarySectionDbs(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir));
  except
    on E: Exception do
    begin
      Result:= nil;
      Writeln(ErrOutput, Format('NOTE: could not load the manifest (%s: %s); no database is treated as the library.',
                                [E.ClassName, E.Message]));
    end;
  end; // try
end;

{ 1.40: the text-row suffixes the query and outline views share. `[class]` for a
  routine declared with `class` (CLASSCTOR-KIND) -- the kind column stays the
  stored kind so a consumer splitting on it is unaffected; `[impl A-B]` for a
  routine with a body (GAP-OUTLINE-IMPL), the span query --json already gives
  as impl_start_line / impl_end_line. '' when neither applies. }
function ImplAndClassTags(const ASym: TSymbol): string;
begin
  Result:= '';
  if ASym.IsClassMethod then Result:= '  [class]';
  if ASym.ImplStartLine > 0 then
    Result:= Result + System.SysUtils.Format('  [impl %d-%d]', [ASym.ImplStartLine, ASym.ImplEndLine]);
end;

{ XERJ item 1: appends one usage-log line for a reader verb. The source files the
  answer stands in for are summed once each (distinct paths). Best effort and
  silent -- see DRagLint.Core.UsageLog. }
procedure LogReaderUsage(const AVerb, ADbPath: string; ATokens: Int64; const AFilePaths: TArray<string>);
var
  Units: Integer;
  Bytes: Int64  ;
begin
  if not UsageLogEnabled then Exit;
  Bytes:= SumDistinctFileBytes(AFilePaths, Units);
  RecordUsage(AVerb, ChangeFileExt(ExtractFileName(ADbPath), ''), ATokens, Bytes, Units);
end;

function DoFindCallersByReceiverType(const AArgs: TArgs; const APaths: TArray<string>): Integer;
begin
  var RtTally: TReceiverCallerTally:= Default(TReceiverCallerTally);
  var RtRows : TArray<TReceiverCallerRow>:= nil;
  var Shadow: ICopyShadow:= LoadShadow(APaths); { 1.67 COND-READ }
  for var DbPath: string in APaths do
  begin
    var RoOk: Boolean;
    var Store: ISymbolStore:= OpenReadOnlyStore(DbPath, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'query', DbPath) then Exit(2);
      Continue;
    end;
    for var Rt: TReceiverCallerRow in ReceiverTypedCallersForName(Store, AArgs.Name, AArgs.ReceiverType, RtTally) do
      if not Shadow.Drops(DbPath, Rt.FullPath) then RtRows:= RtRows + [Rt]; { 1.67 COND-READ: a library site inside a copied unit }
  end;
  if AArgs.AsJson then
  begin
    var JRt: TJSONArray:= TJSONArray.Create;
    try
      for var Rt: TReceiverCallerRow in RtRows do
      begin
        var JObj:= TJSONObject.Create;
        JObj.AddPair('caller_qname', Rt.CallerQName);
        JObj.AddPair('path'        , Rt.FullPath   );
        JObj.AddPair('line'        , TJSONNumber.Create(Rt.Line));
        JObj.AddPair('col'         , TJSONNumber.Create(Rt.Col ));
        JObj.AddPair('target_qname', Rt.TargetQName);
        JObj.AddPair('receiver_text', Rt.ReceiverText);
        JObj.AddPair('receiver_type', Rt.ReceiverType);
        if Rt.ReceiverTypeQName <> '' then JObj.AddPair('receiver_type_qname', Rt.ReceiverTypeQName);
        JObj.AddPair('confidence'  , Rt.Confidence );
        JRt.AddElement(JObj);
      end;
      Writeln(JsonDocText(JRt));
    finally
      JRt.Free;
    end;
  end
  else
  begin
    for var Rt: TReceiverCallerRow in RtRows do
      Writeln(Format('%s:%d:%d  %s  -> %s  receiver %s  [%s]',
        [Rt.FullPath, Rt.Line, Rt.Col, Rt.CallerQName, Rt.TargetQName, Rt.ReceiverType, Rt.Confidence]));
    Writeln(Format('%d caller(s) with receiver type matching "%s" (left out: %d other-type, %d untyped)',
      [Length(RtRows), AArgs.ReceiverType, RtTally.OtherType, RtTally.Untyped]));
  end;
  Result:= if Length(RtRows) = 0 then 1 else 0;
end; // function

/// <summary>Applies a built-in compliance profile (cwe, cert, misra, cwe-top25) to ACfg: enables the
/// rules labelled under the standard, disables every other rule, and floors the severity of the
/// selected rules at warning (a rule already at warning or error keeps its level).</summary>
/// <param name="ACfg">The config to update; its enabled/disabled lists are replaced.</param>
/// <param name="AProfile">A name accepted by IsComplianceProfile.</param>
/// <param name="ARulesDir">The --rules-dir value ('' = rules beside the exe).</param>
procedure ApplyComplianceProfile(var ACfg: TLintConfig; const AProfile, ARulesDir: string);
var
  R : TRuleInfo;
  En, Dis: TArray<string>;
  Sev: string;
begin
  for R in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(ARulesDir, '') do
    if ComplianceProfileSelects(AProfile, R.Compliance) then
    begin
      En:= En + [R.Id];
      Sev:= ACfg.ApplySeverity(R.Id, R.DefaultSeverity);
      if not (SameText(Sev, 'warning') or SameText(Sev, 'error')) then ACfg.SetSeverityPair(R.Id, 'warning');
    end
    else Dis:= Dis + [R.Id];
  ACfg.SetEnabled(En);
  ACfg.SetDisabled(Dis);
end;

function HouseProfilesPath(const AArgs: TArgs): string;
begin
  Result:= RuleDataFile(HOUSE_PROFILES_FILE, AArgs.RulesDir);
end;

function LoadLintConfig(const AArgs: TArgs): TLintConfig;
var
  Path: string;
  Profile: string;
  SetAnchor: string;
  ProjSettings: TProjectSettings;
begin
  Path:= AArgs.ConfigPath;
  { 1.53 SETTINGS: lint.config / lint.profile / taint.envSource from <anchor>\_D-RAG\drag-lint-project(.local).json }
  SetAnchor:= TProjectSettings.ResolveAnchor(AArgs.ProjectPath, (if AArgs.StandInFor <> '' then AArgs.StandInFor else if AArgs.Path <> '' then AArgs.Path else AArgs.InFile), AArgs.DbPath, '');
  { 1.53 BUGS: only the --db names this run, and the DB may be a copy away from its project: ask the index itself }
  var AnchorDb: string:= DbWhenNoFile(AArgs.DbPath, AArgs.StandInFor + AArgs.Path + AArgs.InFile);
  { 1.61 LINTSCOPE: a FILE run on a --db asks that index too when the file's own walk found
    nothing -- see the config fallback below. }
  SetAnchor:= SettingsAnchorOr(SetAnchor, AArgs.DbPath);
  ProjSettings:= LoadSettingsOrWarn(SetAnchor);
  try
  if (Path = '') and (ProjSettings <> nil) and (ProjSettings.AsString('lint.config') <> '') then Path:= TPath.Combine(SetAnchor, ProjSettings.AsString('lint.config'));
  Profile:= AArgs.Profile;
  if (Profile = '') and (ProjSettings <> nil) then Profile:= Trim(ProjSettings.AsString('lint.profile'));
  var ProfileSource: string:= if AArgs.Profile <> '' then '--profile' else 'the setting lint.profile';

  { DISCOVER THE CONFIG BESIDE THE PROJECT, not only in the CWD.
    Before this, `lint-all --project C:\Projects\YADF\YADF.dproj` ignored
    C:\Projects\YADF\drag-lint-lint.json unless --config named it explicitly,
    because the only fallback was a relative filename resolved against the
    CURRENT directory -- and lint runs are launched from anywhere. An owner
    ruling recorded as a config file therefore did nothing, silently, and the
    only symptom was findings the owner believed were disabled.

    Precedence, most specific first: --config, then beside the .dproj, then the
    project's own _D-RAG folder (where per-project drag-lint state lives), then
    the CWD as before. The CWD fallback is kept LAST so no existing invocation
    changes behaviour unless a project-scoped config actually exists.
    See docs\INBOX-lint-config-not-discovered-beside-project.md. }
  if (Path = '') and (AArgs.ProjectPath <> '') then
  begin
    var ProjDir: string:= ExtractFilePath(TPath.GetFullPath(AArgs.ProjectPath));
    if ProjDir <> '' then
    begin
      var Cand: string:= TPath.Combine(ProjDir, 'drag-lint-lint.json');
      if TFile.Exists(Cand) then Path:= Cand
      else
      begin
        Cand:= TPath.Combine(TPath.Combine(ProjDir, '_D-RAG'), 'drag-lint-lint.json');
        if TFile.Exists(Cand) then Path:= Cand;
      end;
    end;
  end;

  { ANCHOR DISCOVERY TO THE FILE, NOT THE CURRENT DIRECTORY.

    The block above solves this for --project. Bare `lint <file>` had nothing
    but the relative fallback below, which resolves against the CWD -- and the
    IDE plugin spawns the engine with lpCurrentDirectory = nil (CreateProcessW,
    LiveDiagnostics.pas:126), inheriting whatever directory the IDE happens to
    sit in. So a project's disabled-rules and severity rulings governed lint-all
    and reached the per-file runs the user actually sees only by luck.

    THIS REPO SHIPPED THE WORKAROUND RATHER THAN THE FIX, which is how visible
    it was: its own drag-lint-lint.json says "Pass with --config when linting
    this repo from a neutral CWD (the pipeline runs from C:\TEMP, so the
    auto-discovery of a CWD-local drag-lint-lint.json does not find this file)".

    Walks up from the file to the drive root, checking the folder and then its
    _D-RAG, exactly the precedence the --project branch uses. Under
    --stand-in-for the anchor is the REAL path: a snapshot in %TEMP% would
    otherwise walk up through the temp directory and find nothing, which is the
    same silence in a new disguise. Backslash-normalised first -- ExtractFilePath
    splits on '\' and ':' and not '/', the trap that made a forward-slash path
    escape its own directory in T2.

    Still ABOVE the CWD fallback, which is kept last so no existing invocation
    changes behaviour unless a file-anchored config actually exists. }
  if Path = '' then
  begin
    var Anchor: string := AArgs.StandInFor;
    if Anchor = '' then Anchor:= if AArgs.Path <> '' then AArgs.Path else AArgs.InFile;
    { ...AND THE --db PATH, which is the only anchor `lint-all` has.

      T3 anchored the per-file verb to its file and stopped there. `lint-all
      --db <db>` names no file and no project, so it fell straight through to
      the CWD fallback -- and then a project's own drag-lint-lint.json governed
      the run only when the operator happened to be standing in that project's
      directory.

      MEASURED, not reasoned: same --db, same source, same binary, cwd the only
      difference -- `magic-literal` (enabled by the project's config) fires from
      the project directory and does NOT fire from C:\TEMP. Which is exactly how
      it was found: the per-file verb reported 12 rule ids that lint-all did
      not, on ORM3, and the first reading was that the per-file verb was
      over-reporting. It was not. lint-all was reading the WRONG CONFIG, and
      every rule in the gap is in ORM3's own `enabled` list.

      This is not a hypothetical invocation. The battery runs from C:\TEMP on
      purpose, and CLAUDE.md tells every session to invoke the engine by full
      path from wherever it stands.

      The DB path is a reliable anchor because the layout is fixed:
      <project folder>\_D-RAG\<name>.sqlite. The walk-up below therefore needs
      NO new logic -- it checks a folder and then its _D-RAG at each level, so
      starting inside _D-RAG finds the project's config one level up.

      LAST among the anchors, and still above the CWD fallback: an invocation
      that already names a file or a project keeps that more specific answer. }
    if Anchor = '' then Anchor:= AArgs.DbPath;
    Path:= ConfigAboveAnchor(Anchor);
    { 1.61 LINTSCOPE (row 16, traps 1-2): A FILE RUN ON A --db FALLS BACK EXACTLY AS lint-all DOES.
      ORM3 is one program over sibling folders (CLIENT, COMMON, ...); its config sits beside
      CLIENT\Micronite2027.dproj. `lint COMMON\OBJECTS\uPLANLIST.PAS --db <db>` walked up from COMMON,
      found nothing and linted with the defaults (20 param-name-prefix "p, A"), while lint-all on the
      same --db took the indexed project's config (param_prefix "" -> 0). The --db names the project
      the file was linted as part of, so after the file's own walk: the DB folder walk, then the
      indexed project (ConfigPathOr), the same order lint-all uses. }
    if (Path = '') and (AArgs.DbPath <> '') then Path:= ConfigAboveAnchor(AArgs.DbPath);
  end;

  { MSG312: a project given without an index is walked up as well, as an index is; its settings may stand at the root of the repository }
  if Path = '' then Path:= ConfigAboveAnchor(AArgs.ProjectPath);
  Path:= ConfigPathOr(Path, AArgs.ProjectPath, AArgs.DbPath);
  { MSG312: the working folder answers only for a run without a known project. Before, a project without settings of its own had another
    number of findings in every folder the command was started in (1,382 or 3,338 for one index). }
  if Path = '' then Path:= ConfigOfWorkingFolder(AArgs.ProjectPath, AArgs.DbPath);
  NoteNoLintConfig(Path, AArgs.ProjectPath, AnchorDb);
  Result:= TLintConfig.Load(Path, Profile);
  { 2.10 LEGACY300: the config's own "profile" key, below --profile and the project setting lint.profile }
  if (Profile = '') and (Result.ActiveProfile <> '') then
  begin
    Profile:= Result.ActiveProfile;
    ProfileSource:= '"profile" in ' + Path;
    Result:= TLintConfig.Load(Path, Profile);
  end;
  if IsComplianceProfile(Profile) and not Result.UserProfileFound then
    ApplyComplianceProfile(Result, Profile, AArgs.RulesDir)
  else if (Profile <> '') and not Result.UserProfileFound then
    { 2.3 HOUSEPROF23: a built-in house-style profile (dl-house, ...) from rules\house-profiles.json; a config
      profile of the same name wins, as for the compliance profiles }
    if not Result.ApplyHouseProfile(HouseProfilesPath(AArgs), Profile) then
      raise EUnknownProfile.Create(Result.UnknownProfileText(Profile, ProfileSource, HouseProfilesPath(AArgs)));
  NoteLintSettings(Path, Profile, ProfileSource);
  if AArgs.Disable <> '' then Result.AddDisabled(AArgs.Disable.Split([',', ' ', ';']));
  if AArgs.Enable  <> '' then Result.AddEnabled (AArgs.Enable .Split([',', ' ', ';']));
  { --fix-rule names its rule as --enable does: a rule that is off by default would have no finding to fix. A disabled one stays silent. }
  if AArgs.FixRule <> '' then Result.AddEnabled([AArgs.FixRule]);
  { 2.4 FPFIX24-5B: --taint-profile is the LAST taint override, so it beats the config's taint.profile both ways;
    an unknown name raises ELintConfigError in TTaintRules.LoadConfig }
  if AArgs.TaintProfile <> '' then
    Result.TaintJson:= Result.TaintJson + ['{"profile":"' + DRagLint.Core.Model.JsonEscape(AArgs.TaintProfile) + '"}'];
  if ProjSettings <> nil then Result.ApplyProjectSettings(ProjSettings.AsBool('taint.envSource'));
  finally
    ProjSettings.Free;
  end;
end;

{ The "may drag-lint touch this file at all?" half of ownership, as a predicate
  the doc batch can hold. EVERY `document*` command must set
  TDocBatchOptions.IsExcluded from this -- see that field's remarks for what
  happened when the doc path knew about ownRoots and not about exclude_paths.

  It exists as one function rather than four inline closures so that adding a
  fifth document entry point cannot quietly omit it: the omission is then a
  missing call to a named thing, not a missing idea.

  Config DISCOVERY belongs out here, not in the doc unit: LoadLintConfig honours
  --config and falls back to the CWD, and re-deriving that inside Doc.Batch
  would find nothing on precisely the runs that matter (this repo's own config
  sits at the repo root while the pipeline runs from C:\TEMP). }
function DocExcludePredicate(const AArgs: TArgs): TFunc<string, Boolean>;
var
  Cfg: TLintConfig;
begin
  Cfg:= LoadLintConfig(AArgs);
  Result:=
    function(APath: string): Boolean
    begin
      Result:= Cfg.IsPathExcluded(APath);
    end;
end;

function IsMachineReadableOutput(const AArgs: TArgs): Boolean;
begin
  Result:= AArgs.AsJson or AArgs.PreviewJson or SameText(AArgs.Format, 'json') or SameText(AArgs.Format, 'sarif');
end; // function

procedure EmitStatusLine(const AArgs: TArgs; const AText: string);
begin
  if IsMachineReadableOutput(AArgs) then
  begin
    Writeln(ErrOutput, AText);
    Flush(ErrOutput);
  end
  else Writeln(AText);
end; // procedure

procedure EmitNoteLine(const AArgs: TArgs; const AText: string);
begin
  if not IsMachineReadableOutput(AArgs) then Writeln(AText);
end; // procedure

function ComputeRuleCacheEntry(const AStore, ALibStore: ISymbolStore;
  const ARules: TArray<string>): TRuleCacheEntry;
begin
  Result:= Default(TRuleCacheEntry);
  Result.RuleIds:= ARules;
  for var R: string in ARules do
    Result.Findings:= Result.Findings + TProjectLintRules.CollectWholeGraphRule(R, AStore, ALibStore);
end;

{ DRAGLINT_DEBUG trace of which heavy checker a `lint <file>` run entered. The
  only observable for D3: a skipped checker and a checker that found nothing
  print the same findings, so without this a regression back to "run everything
  for any --rule" is invisible except as time. stderr, so it cannot corrupt
  --format json|sarif. }
var
  { T-04: the previous TraceLintChecker stamp, so DRAGLINT_PROFILE can print
    how long the phase that just ENDED took. 0 = no phase open yet. }
  GLintTraceMark: Int64 = 0;
  GLintTracePrev: string = '';

procedure TraceLintChecker(const AName: string);
begin
  if GetEnvironmentVariable('DRAGLINT_DEBUG') <> '' then
    Writeln(ErrOutput, '[lint-checker] ' + AName);
  { T-04: under DRAGLINT_PROFILE each call closes the previous phase, so a
    `lint <file>` run prints where its wall time went (lint-all has its own
    TLintPhaseProfiler). Phase 'end' closes the last one. }
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
  begin
    var Now64: Int64:= TStopwatch.GetTimeStamp;
    if GLintTraceMark <> 0 then
      Writeln(ErrOutput, Format('  [lint-phase] %-24s %8.3f s',
        [GLintTracePrev, (Now64 - GLintTraceMark) / TStopwatch.Frequency]));
    GLintTraceMark:= Now64;
    GLintTracePrev:= AName;
  end;
end;

{ Removes every `<ATempRoot>\<APrefix><pid>` and `<APrefix><pid>_<anything>`
  directory whose owning process no longer exists. Two callers: the stand-in
  directories (drag-lint-standin-<pid>) and, since 1.69.1, the dcc work folders
  of check-unit (draglint_checkunit_<pid>_<guid>).

  THE LEAK (TH-2, 2026-09-28). The stand-in directory is per-PROCESS by design
  -- the same buffer reuses one path, two engines cannot collide -- and nothing
  ever removed it: every `lint --stand-in-for` process (the IDE lints unsaved
  buffers this way) left one behind, 303 in C:\TEMP on this box. The owner now
  removes its own in finalization; this sweep clears what a killed process
  (TerminateProcess skips finalization) or an older engine left.

  A directory is removed only when OpenProcess reports the PID as nonexistent
  (ERROR_INVALID_PARAMETER). A live process of any user -- access denied
  included -- keeps its directory, so a concurrent engine is never touched.
  Best-effort: a directory that cannot be removed is left for the next sweep.
  Pinned by DLTester units DLT.T4ds3.LintStandInFor (B8/B9) and
  DLT.V1691checkunit.Fixes (DeadOwnerFoldersAreSwept). }
procedure SweepDeadOwnerDirs(const ATempRoot, APrefix: string);
var
  Dir : string ;
  Tail: string ;
  Pid : Integer;
  H   : THandle;
begin
  try
    for Dir in TDirectory.GetDirectories(ATempRoot, APrefix + '*') do
    begin
      Tail:= Copy(ExtractFileName(Dir), Length(APrefix) + 1, MaxInt);
      if Tail.Contains('_') then Tail:= Tail.Substring(0, Tail.IndexOf('_'));
      if (not TryStrToInt(Tail, Pid)) or (Pid <= 0) or (Cardinal(Pid) = GetCurrentProcessId) then Continue;
      H:= OpenProcess(SYNCHRONIZE, False, DWORD(Pid));
      if H <> 0 then
      begin
        CloseHandle(H);
        Continue;
      end;
      if GetLastError <> ERROR_INVALID_PARAMETER then Continue;
      try
        TDirectory.Delete(Dir, True);
      except
        on E: Exception do TraceLintChecker('dead-owner sweep kept ' + Dir + ': ' + E.Message);
      end;
    end;
  except
    { The sweep is housekeeping: it must never fail the verb it runs inside. }
    on E: Exception do TraceLintChecker('dead-owner sweep skipped: ' + E.Message);
  end;
end;

function RoutineMetricFindings(const APath, ARuleId: string; const ACfg: TLintConfig): TArray<TLintFinding>;
const
  { The historic defaults lint has always passed; one copy now, here. }
  DEFAULT_MAX_EXIT_POINTS = 5;
  DEFAULT_MAX_PARAMETERS  = 7;
  DEFAULT_MAX_LOCALS      = 25;
  DEFAULT_MAX_NESTING     = 5;
begin
  if SameText(ARuleId, 'too-many-exit-points') then
    Result:= DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTooManyExitPoints(APath, ACfg.ThresholdFor('too-many-exit-points', DEFAULT_MAX_EXIT_POINTS))
  else if SameText(ARuleId, 'cyclomatic-complexity') then
    Result:= DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCyclomaticComplexity(APath, ACfg.ThresholdFor('cyclomatic-complexity', DEFAULT_CYCLOMATIC_THRESHOLD))
  else if SameText(ARuleId, 'cognitive-complexity') then
    Result:= DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCognitiveComplexity(APath, ACfg.ThresholdFor('cognitive-complexity', DEFAULT_COGNITIVE_THRESHOLD))
  else
    Result:= DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRoutineMetrics(APath,
      ACfg.ThresholdFor('too-many-parameters', DEFAULT_MAX_PARAMETERS), ACfg.ThresholdFor('too-many-locals', DEFAULT_MAX_LOCALS),
      ACfg.ThresholdFor('method-too-long', DEFAULT_METHOD_TOO_LONG), ACfg.ThresholdFor('deep-nesting', DEFAULT_MAX_NESTING));
end;
{ The files a set of edits rewrites, with their new bytes: what the compile gate writes and what DelphiLSP verifies. }
function EditedFiles(const AEdits: TArray<TTextEdit>): TArray<TGateFile>;
begin
  Result:= nil;
  var ByFile:= TObjectDictionary<string, TList<TTextEdit>>.Create([doOwnsValues]);
  try
    for var E in AEdits do
    begin
      var Rows: TList<TTextEdit>;
      if not ByFile.TryGetValue(E.FilePath, Rows) then
      begin
        Rows:= TList<TTextEdit>.Create;
        ByFile.Add(E.FilePath, Rows);
      end;
      Rows.Add(E);
    end;
    for var Pair in ByFile do
    begin
      var Text: string;
      var Fmt:= TTextFileFormat.ReadFile(Pair.Key, Text);
      var GF: TGateFile;
      GF.Path := ExpandFileName(Pair.Key);
      GF.Bytes:= Fmt.Encode(TTextEditApplier.ApplyToText(Pair.Key, Text, Pair.Value.ToArray), Pair.Key);
      Result:= Result + [GF];
    end;
  finally
    ByFile.Free;
  end;
end;

function ApplyEditsGated(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; out ATouched: Integer; const AAlsoProjects: TArray<string>; ABaselineMayFail: Boolean): Boolean;
begin
  var Gate: TGateOutcome;
  Result:= RunEditsGate(AEdits, AVerb, AArgs, AAlsoProjects, ABaselineMayFail, ATouched, Gate);
  if not Result and (Gate.Refusal <> '') then Writeln(ErrOutput, 'REFUSED (', Gate.Refusal, '): ', AVerb, ': ', Gate.Detail);
end;

{ The body of ApplyEditsGated without the REFUSED line: AGate is the gate's outcome (Refusal '' when the rewrite itself
  could not be computed -- that refusal is written here). }
function RunEditsGate(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; const AAlsoProjects: TArray<string>; ABaselineMayFail: Boolean; out ATouched: Integer; out AGate: TGateOutcome): Boolean;
begin
  ATouched:= 0;
  AGate:= Default(TGateOutcome);
  var Req:= Default(TGateRequest);
  try
    Req.Files:= EditedFiles(AEdits);
  except
    on Ex: Exception do
    begin
      Writeln(ErrOutput, 'REFUSED (', CGateWriteFailed, '): ', AVerb, ': the rewrite could not be computed: ', Ex.Message, '; nothing written');
      Exit(False);
    end;
  end;
  if AArgs.CycleRsVars <> '' then Req.RsVars:= ExpandFileName(AArgs.CycleRsVars);
  var Secs:= StrToIntDef(AArgs.CycleBuildTimeout, 0);
  GBuildTimeoutMs:= if Secs <= 0 then INFINITE else Cardinal(Secs) * MSecsPerSec;
  Req.Project := ExpandFileName(AArgs.ProjectPath);
  Req.AlsoProjects:= AAlsoProjects;
  Req.Platform:= AArgs.CheckPlatform;
  Req.BaselineMayFail:= ABaselineMayFail; { 1.62 OWED-FIX: find-unit }
  Req.Verb    := AVerb;
  Req.NoBackup:= AArgs.NoBackup;
  Req.Header  := Format('[%s] %s --apply: %d edit(s)', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), AVerb, Length(AEdits)]);
  Req.LogDir  := FreshScratchName('_build');
  var Gate:= ApplyGated(Req);
  { P14: the counts of both builds, every error, and the warnings / hints the write added }
  for var Line in GateMessageReport(Gate) do Writeln(ErrOutput, Line);
  try
    if not GScratchCited and TDirectory.Exists(Req.LogDir) then TDirectory.Delete(Req.LogDir, True);
  except
    on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', Req.LogDir);  // best effort: a locked log must not change the result
  end;
  AGate:= Gate;
  Result:= Gate.Applied;
  if Result then ATouched:= Length(Gate.Tx.Written);
  { 2.5 LINTFIXLITTER25: a lint --fix write that BUILT keeps no .BCK<n> copy and no recovery.txt block beside the source
    (a fix pass is cheap to redo and the build proved it); a write that failed was rolled back by the gate, and a rollback
    that failed keeps both for hand recovery. Other gated verbs keep their backups. }
  if Result and SameText(AVerb, 'lint --fix') and (Length(Gate.Tx.BackupPaths) > 0) then
  begin
    var Left: string:= DiscardBackups(Gate.Tx);
    if Left <> '' then
      Writeln(ErrOutput, 'drag-lint: note: lint --fix: backups not removed: ', Left);
  end;
end;

{ 1.53.1: `document` on an index no run finished (killed before or during its resolve, a --rebuild left
  open, or a run still at work) renders facts from missing edges: callers, reads and exceptions read as "none". --apply is
  REFUSED (True; the verb exits 1, nothing written); a dry run WARNs on stderr and goes on. --strip reads
  no facts and is never asked. }
function DocIndexUnfinished(const AArgs: TArgs; const AStore: ISymbolStore): Boolean;
begin
  if AArgs.DocStrip then Exit(False);
  var Why: string:=
    if AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) <> '' then 'a --rebuild of it'
    else if AStore.GetMetaValue(INDEXER_FP_KEY) = '' then 'its index run'
    else if AStore.GetMetaValue(RESOLVER_FP_KEY) = '' then 'the resolve of its last index run'
    else '';
  Result:= (Why <> '') and AArgs.Apply;
  if Why <> '' then
    Writeln(ErrOutput, Format('doc: %s -- %s is running or did not finish, so callers, reads and exceptions may be missing from the facts.%s ' +
      'If no index run is at work on it, finish it: drag-lint %s ' +
      '(a project index), drag-lint index <folder> (a folder index), or drag-lint index <file> --rebuild (a one-file index).',
      [(if Result then 'REFUSED' else 'WARN'), Why, (if Result then ' NOTHING was written.' else ''), RenewIndexArgs(AArgs.DbPath)]));
end;

// AutoDocument Chunk 1: drag-lint document --qname X [--apply|--json|--no-backup] [--db PATH]
// v(ADP3 T3k, register D1): the word `document --apply` prints for a completed
// action, in TEXT mode. Kept beside the --json 'action' mapping it mirrors so
// the two cannot drift into disagreeing about the same enum -- the JSON side is
// the case expression in DoDocument, and its contract note explains the value
// set. daUnchanged and daNotFound never reach here (both are returned to the
// caller earlier, with their own messages), so they map to the same defensive
// fallback the JSON path uses rather than to a word that would read as a lie.
function DocActionWord(AAction: DRagLint.Doc.Document.TDocumentAction): string;
begin
  case AAction of
    DRagLint.Doc.Document.daCreated : Result:= 'created' ;
    DRagLint.Doc.Document.daExtended: Result:= 'extended';
    DRagLint.Doc.Document.daRemoved : Result:= 'removed' ;
  else
    Result:= 'unknown';
  end;
end;

// Generates or repairs a managed-region DocInsight comment for the symbol. Dry-run
// (prints the edit preview) unless --apply. Exit 0 on ok/unchanged, 1 not found,
// 2 usage/db error. Read-only DB access (writes source files, not the index).
// When --unit is given (instead of --qname), delegates to the whole-unit batch.
// v(ADP3 T2): --strip is checked ONCE here (covers the --project/--unit routes
// below plus the --qname strip path at the bottom) via
// CheckDocStripStubsConflict; document-all has its own call (separate dispatch
// entry, never routed through this function).
function ProjectTagOfDb(const ADbPath: string): string;
begin
  Result:= SanitizeProjectTag(TPath.GetFileNameWithoutExtension(Trim(ADbPath)));
end; // function

function ProjectTagFor(const AStore: ISymbolStore; const ADbPath: string; const AArgs: TArgs): string;
var
  Stored: string;
begin
  if Length(AArgs.DbPaths) > 1 then Exit('');
  if AArgs.ProjectPath <> '' then Exit(SanitizeProjectTag(TPath.GetFileNameWithoutExtension(AArgs.ProjectPath)));
  Stored:= '';
  if AStore <> nil then Stored:= Trim(AStore.GetMetaValue(PROJECT_TAG_KEY));
  if Stored <> '' then Exit(SanitizeProjectTag(Stored));
  Result:= ProjectTagOfDb(ADbPath);
end; // function

function DocForgetFiles(const AScope: string; out AFiles: TArray<string>): Boolean;
begin
  AFiles:= nil;
  if FileExists(AScope) then AFiles:= [AScope]
  else if DirectoryExists(AScope) then
    AFiles:= TDirectory.GetFiles(AScope, '*.*', TSearchOption.soAllDirectories,
      function(const APath: string; const ASearchRec: TSearchRec): Boolean
      begin
        Result:= (SameText(ExtractFileExt(ASearchRec.Name), '.pas') or SameText(ExtractFileExt(ASearchRec.Name), '.dpr'))
                 and (not ContainsText(APath, '\__history')) and (not ContainsText(APath, '\__recovery'));
      end)
  else Exit(False);
  TArray.Sort<string>(AFiles);
  Result:= True;
end; // function

procedure DocForgetListTags(const AFiles: TArray<string>);
var
  Counts: TDictionary<string, Integer>;
  F     : string;
  Tag   : string;
  Keys  : TArray<string>;
  Seen  : Integer;
begin
  Counts:= TDictionary<string, Integer>.Create;
  try
    for F in AFiles do
      for Tag in DRagLint.Doc.ProjectTags.ListTags(TSourceFile.ReadAllText(F)) do
      begin
        if not Counts.TryGetValue(Tag, Seen) then Seen:= 0;
        Counts.AddOrSetValue(Tag, Seen + 1);
      end;
    Keys:= Counts.Keys.ToArray;
    TArray.Sort<string>(Keys);
    for Tag in Keys do
      Writeln(Format('%6d  %s', [Counts[Tag], if Tag = '' then '(untagged, in tagged blocks)' else Tag]));
    Writeln(Format('doc-forget: %d tag name(s) in %d file(s) scanned', [Length(Keys), Length(AFiles)]));
  finally
    Counts.Free;
  end;
end; // procedure

function DocForgetOptions(const AArgs: TArgs; out AOpts: TDocForgetOptions): string;
var
  EqAt: Integer;
begin
  Result  := '';
  AOpts   := Default(TDocForgetOptions);
  AOpts.Project := AArgs.ProjectPath;
  AOpts.Untagged:= AArgs.DocForgetUntagged;
  if AArgs.DocForgetRename <> '' then
  begin
    EqAt:= Pos('=', AArgs.DocForgetRename);
    if (EqAt < 2) or (EqAt = Length(AArgs.DocForgetRename)) then Exit('ERROR: --rename takes <Tag>=<New>');
    if (AOpts.Project <> '') and not SameText(AOpts.Project, Copy(AArgs.DocForgetRename, 1, EqAt - 1)) then
      Exit('ERROR: --project and the left side of --rename name different tags');
    AOpts.Project := Copy(AArgs.DocForgetRename, 1, EqAt - 1);
    AOpts.RenameTo:= SanitizeProjectTag(Copy(AArgs.DocForgetRename, EqAt + 1, MaxInt));
  end;
  if (AOpts.Project = '') and not AOpts.Untagged then
    Result:= 'ERROR: doc-forget needs --project <Tag>, --rename <Tag>=<New>, --untagged or --list-tags';
end; // function

function WriteFixerEdits(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; const AFile: string;
  ABaselineMayFail: Boolean; out ATouched, AExit: Integer): Boolean;
begin
  ATouched:= 0;
  AExit:= 0;
  var GateArgs:= AArgs;
  var GateMsg: string;
  var Verdict:= ResolveFixerGate(AVerb, AArgs.ProjectPath, AArgs.DbPath, AFile, AArgs.NoCompileGate, GateArgs.ProjectPath, GateMsg);
  Writeln(ErrOutput, GateMsg);
  if Verdict = fgvRefused then
  begin
    AExit:= 2;
    Exit(False);
  end;
  if Verdict = fgvUnbuilt then
    ATouched:= TTextEditApplier.Apply(AEdits, not AArgs.NoBackup)
  else
  begin
    if AArgs.DbPath <> '' then OpenGateStandDown(AVerb, AArgs.DbPath);
    try
      Result:= ApplyEditsGated(AEdits, AVerb, GateArgs, ATouched, nil, ABaselineMayFail);
    finally
      CloseGateStandDown;
    end;
    if not Result then
    begin
      AExit:= 1;
      Exit;
    end;
  end;
  { 2.1 F01B: the applier refuses a file whole (overlapping or stale edits) and answers 0 files; never report that as a write. }
  Result:= ATouched > 0;
  if not Result then
  begin
    Writeln(ErrOutput, Format('REFUSED (nothing-written): %s: no file was written -- the edits overlap or no longer match the files.', [AVerb]));
    AExit:= 1;
  end;
end;

{ The PROJECT FILE the manifest says owns ADbPath, or '' when no section claims
  it -- the db -> section -> project reverse lookup.

  LintAnchorDir wants only this file's FOLDER, but unit-not-in-dpr needs the
  file itself, so the walk lives here once instead of being written twice and
  drifting apart.

  A folder-scan section (the Library) yields '' from SectionProjectFile and is
  skipped, so a library DB can never be mistaken for a project. }
function ManifestProjectFileForDb(const ADbPath: string): string;
var
  Manifest: TIndexManifest;
  I       : Integer       ;
  ProjFile: string        ;
begin
  Result:= '';
  if ADbPath = '' then Exit;
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    for I:= 0 to High(Manifest.Sections) do
    begin
      ProjFile:= SectionProjectFile(Manifest, Manifest.Sections[I]);
      if ProjFile = '' then Continue;
      if SameText(ExpandSectionDb(Manifest, Manifest.Sections[I]), ExpandFileName(ADbPath)) then
        Exit(ProjFile);
    end;
  except
    { No manifest, or an unreadable one, is not a lint failure. }
    on E: Exception do Result:= '';
  end;
end; // function ManifestProjectFileForDb

{ The project folder a lint run is anchored to: --project when given, else the
  index's own _D-RAG parent, else the manifest section that claims this DB.
  The manifest step is not dead weight after the migration -- a section may pin
  an explicit "db" outside any _D-RAG (the read-only/network-share escape
  hatch), and such a project would otherwise silently lose its declaration.
  '' means no anchor could be determined, which TOwnRoots.Load turns into
  "filtering off" rather than "own nothing": an ad-hoc --db must keep working
  exactly as it did before this feature existed. }
function LintAnchorDir(const AArgs: TArgs; const ADbPath: string): string;
var
  ProjFile: string;
begin
  if AArgs.ProjectPath <> '' then
    Exit(ExcludeTrailingPathDelimiter(ExtractFilePath(TPath.GetFullPath(AArgs.ProjectPath))));

  Result:= AnchorDirForDb(ADbPath);
  if Result <> '' then Exit;

  ProjFile:= ManifestProjectFileForDb(ADbPath);
  { 1.61 LINTSCOPE (row 16, trap 1): a COPY of a project index (no _D-RAG parent, no manifest
    section) is anchored to the project it was indexed from, as its lint config already is
    (ConfigAnchor, 1.53) -- else ownRoots / excludeRoots were dropped and every closure unit,
    third-party ones included, was reported (ORM3 copy: FDGridProvider units in the report). }
  if ProjFile = '' then ProjFile:= IndexedProjectFile(ADbPath);
  if ProjFile <> '' then
    Result:= ExcludeTrailingPathDelimiter(ExtractFilePath(ProjFile));
end;

// v0.26: drag-lint compile-check <target.dproj|.pas> [--db PATH] [--format json|text]
// Runs a compiler build, parses findings, stores them in the DB (if --db
// points to an existing database), and reports results to stdout.
// Exit 0 = no errors; 1 = errors found; 2 = usage error.
/// <summary>Removes dcc's consequential F2063 "Could not compile used unit" findings when another Error or Fatal
/// finding is present: the F2063 only repeats, on the using unit, that the used unit failed -- the failure itself is
/// the other finding (1.70 COMPILE-COUNT: one undeclared identifier read as "2 error(s)" in Compile &amp; Diagnose).
/// An F2063 with no other error beside it is kept: then it is the only trace of the failure.</summary>
/// <param name="pFindings">The de-duplicated findings; edited in place.</param>
procedure DropCompileCascade(const pFindings: TList<TCompilerFinding>);
const
  CASCADE_CODE = 'F2063';
var
  I: Integer;
  HasRealError: Boolean;
begin
  HasRealError:= False;
  for var F: TCompilerFinding in pFindings do
    if (SameText(F.Severity, 'Error') or SameText(F.Severity, 'Fatal')) and not SameText(F.Code, CASCADE_CODE) then
    begin
      HasRealError:= True;
      Break;
    end;
  if not HasRealError then Exit;
  for I:= pFindings.Count - 1 downto 0 do
    if SameText(pFindings[I].Code, CASCADE_CODE) then pFindings.Delete(I);
end;

{ v0.47: the RAD Studio msbuild dcc wrapper prints findings RELATIVE to the
  project directory and emits each one TWICE (inline + the summary block). Make
  paths absolute (so the IDE can match an open buffer) and de-duplicate. }
function NormalizeFindings(const AFindings: TArray<TCompilerFinding>; const ABaseDir: string): TArray<TCompilerFinding>;
var
  Seen: TDictionary<string, Boolean>;
  Acc : TList<TCompilerFinding>     ;
  F   : TCompilerFinding            ;
  Rec : TCompilerFinding            ;
  Key : string                      ;
  P   : string                      ;
  BaseDir: string;
begin
  { The caller derives ABaseDir via ExtractFilePath(ProjectPath). Delphi's
    ExtractFilePath treats ONLY '\' (and ':') as separators, NOT '/', so a
    forward-slash project path (e.g. a CLI arg 'C:/proj/App.dproj') yields a
    truncated base like 'C:/' -- and bare project-file findings (the RAD msbuild
    wrapper emits 'uMain.pas' with no directory) then absolutize against the
    wrong base (the process CWD), so FindFileIdByPath misses them and every
    project-file hint is silently dropped. Normalize separators to '\' up front
    so absolutization works regardless of how the project path was spelled. }
  BaseDir:= StringReplace(ABaseDir, '/', '\', [rfReplaceAll]);
  Seen:= TDictionary<string, Boolean>.Create;
  Acc:= TList<TCompilerFinding>.Create;
  try
    for F in AFindings do
    begin
      Rec:= F; { F is the for-in loop var (read-only) -- mutate a copy }
      P:= StringReplace(Rec.RawPath, '/', '\', [rfReplaceAll]);
      { bl139: only a BARE name ('uMain.pas', the msbuild wrapper's project file) is
        relative to the project dir. A relative path that already has a dir part
        ('proj\uGreet.pas') is relative to the CWD the compiler ran in -- joining the
        base onto it repeated the directory ('proj\proj\uGreet.pas'). }
      if (P <> '') and (not TPath.IsPathRooted(P)) then
      try
        if ExtractFilePath(P) <> '' then P:= TPath.GetFullPath(P)
        else if BaseDir <> '' then P:= TPath.GetFullPath(TPath.Combine(BaseDir, P));
      except
        { keep P as reported: a malformed path is still shown, never dropped }
      end;
      Rec.RawPath:= P;
      { msbuild appends " [<full>\<project>.dproj]" to every message -- strip ONLY
        that trailing project-file reference, not a legitimate bracketed tail such
        as "[WEAKPACKAGEUNIT]" (over-stripping would also corrupt the dedup key). }
      Rec.Message:= TRegEx.Replace(Rec.Message, '\s*\[[^\]]*\.(?:dproj|dpk|dpr|proj)\]\s*$', '', [roIgnoreCase]);
      Key:= LowerCase(P) + '|' + IntToStr(Rec.LineNo) + '|' + Rec.Code + '|' + Rec.Message;
      if not Seen.ContainsKey(Key) then begin Seen.Add(Key, True); Acc.Add(Rec); end;
    end;
    DropCompileCascade(Acc);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
    Seen.Free;
  end; // try
end; // function

{ Raw last-write FILETIME read/write (100ns ticks). ghost-check restores the
  EXACT original timestamp this way -- a TDateTime round-trip would lose
  sub-second precision and the IDE's "changed on disk" check could then fire. }
function FileTimeToI64(const AFT: TFileTime): Int64;
begin
  Result:= (Int64(AFT.dwHighDateTime) shl 32) or Int64(Cardinal(AFT.dwLowDateTime));
end;

function ReadFileWriteTime(const APath: string; out AFT: TFileTime): Boolean;
var
  H: THandle;
begin
  Result:= False;
  AFT:= Default(TFileTime);
  H:= CreateFile(PChar(APath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try Result:= GetFileTime(H, nil, nil, @AFT); finally CloseHandle(H); end;
end;

function SetFileWriteTime(const APath: string; const AFT: TFileTime): Boolean;
var
  H: THandle;
begin
  Result:= False;
  H:= CreateFile(PChar(APath), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try Result:= SetFileTime(H, nil, nil, @AFT); finally CloseHandle(H); end;
end;

{ The project's OWN prebuilt DCUs, read from <DCC_DcuOutput> in the .dproj.

  MEASURED 2026-09-11 and it is the whole of tier 3's cost. Micronite2027 keeps
  1,465 DCUs (281 MB) in .\Win64\Debug\DCU, and that folder is NOT on
  DCC_UnitSearchPath -- a DCU OUTPUT dir normally is not. So dcc had no way to
  reach a single one of them and recompiled every project unit FROM SOURCE, on
  every one of the 207 per-dependent invocations tier 3 makes. 6m22s, and the
  shared -NU cache came out EMPTY afterwards because the compiles were failing
  before codegen rather than succeeding slowly.

  $(Platform) and $(Config) are expanded from the compile we are actually
  running, not from the .dproj's defaults, because the whole point is to match
  the DCUs the IDE built. A path that does not exist is simply not added --
  a project that has never been built has no DCUs to reuse and must still
  compile from source. }
function ProjectDcuOutputDir(const ADprojPath, APlatform, AConfig: string): string;
var
  Content: string;
  M      : TMatch;
  Rel    : string;
begin
  Result:= '';
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then Exit;
  try Content:= TSourceFile.ReadAllText(ADprojPath); except Exit; end;  // dl:ok try-except-swallowed@d55c, bare-except@d55c -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
  M:= TRegEx.Match(Content, '<DCC_DcuOutput>(.*?)</DCC_DcuOutput>', [roIgnoreCase, roSingleLine]);
  if not M.Success then Exit;
  Rel:= Trim(M.Groups[1].Value);
  if Rel = '' then Exit;
  Rel:= StringReplace(Rel, '$(Platform)', APlatform, [rfReplaceAll, rfIgnoreCase]);
  Rel:= StringReplace(Rel, '$(Config)'  , AConfig  , [rfReplaceAll, rfIgnoreCase]);
  if Rel.Contains('$(') then Exit;   { an unexpanded macro is not a usable path }
  Result:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(ADprojPath), Rel));
  if not TDirectory.Exists(Result) then Result:= '';
end;
// Read DCC_Namespace from a .dproj (so dotted-down 'uses Forms' etc. resolve),
// falling back to a broad default covering the common RTL/VCL roots.
function ReadDccNamespaces(const ADprojPath: string): string;
const
  DEFAULT_NS = 'System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Vcl;' + 'Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Data.Win;Bde;FireDAC';
var
  Content: string;
  M      : TMatch;
begin
  Result:= DEFAULT_NS;
  if (ADprojPath = '') or not TFile.Exists(ADprojPath) then Exit;
  try
    Content:= TSourceFile.ReadAllText(ADprojPath);
  except  // dl:ok try-except-swallowed@8f3b, bare-except@8f3b -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    Exit;
  end;
  M:= TRegEx.Match(Content, '<DCC_Namespace>(.*?)</DCC_Namespace>', [roIgnoreCase, roSingleLine]);
  if M.Success then
  begin
    var NS: string:= M.Groups[1].Value;
    NS:= StringReplace(NS, '$(DCC_Namespace)', DEFAULT_NS, [rfReplaceAll, rfIgnoreCase]);
    NS:= Trim(NS);
    if NS <> '' then Result:= NS;
  end;
end; // function

// v0.43: drag-lint check-unit <unit.pas> [--project <dproj>] [--shadow <dir>]
//        [--resolve-uses] [--db <sqlite>] [--format json|text]
var
  GCheckUnitDir: string; { this process's dcc work folder (cfg + dcu), '' = none yet }

const
  CHECKUNIT_GUID_CHARS = 8; { hex chars of the GUID kept in the work folder name }
  CHECKUNIT_DIR_PREFIX = 'draglint_checkunit_';

/// <summary>1.69.1 CHECKUNIT: the dcc work folder (cfg + DCU cache) of THIS process.</summary>
/// <returns>%TEMP%\draglint_checkunit_&lt;pid&gt;_&lt;guid&gt;, created on first use and reused by every compile of this
/// process (tier 3 compiles hundreds of units and relies on the DCUs the earlier ones left).</returns>
/// <remarks>Per process, not the one fixed %TEMP%\draglint_checkunit of 1.69.0: two parallel check-unit runs overwrote each
/// other's dcc.cfg and DCUs. Removed by DropCheckUnitWorkDir; a killed run cannot do that, so the first use also removes the folders
/// whose process no longer exists. Not thread-safe; the CLI compiles from one thread.</remarks>
function CheckUnitWorkDir: string;
begin
  if GCheckUnitDir = '' then
  begin
    SweepDeadOwnerDirs(TPath.GetTempPath, CHECKUNIT_DIR_PREFIX);
    GCheckUnitDir:= TPath.Combine(TPath.GetTempPath, Format(CHECKUNIT_DIR_PREFIX + '%d_%s', [GetCurrentProcessId, Copy(TGUID.NewGuid.ToString, 2, CHECKUNIT_GUID_CHARS)]));
  end;
  Result:= GCheckUnitDir;
end;

procedure DropCheckUnitWorkDir;
begin
  if GCheckUnitDir = '' then Exit;
  var Dir: string:= GCheckUnitDir;
  GCheckUnitDir:= '';
  try
    if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  except
    { Cleanup must not fail the verb; the next run sweeps a folder left behind. }
    on E: Exception do TraceLintChecker('check-unit work folder kept ' + Dir + ': ' + E.Message);
  end;
end;
const
  { dcc cuts the `path(line) ` prefix of a message at 128 characters (COMPILE-TRUNC, 1.69), so a folder
    this long (plus a unit name and `(line) `) is handed to the compiler in its 8.3 spelling. }
  DCC_DIR_SHORTEN_MIN = 70;

/// <summary>The 8.3 spelling of a folder whose long spelling could push dcc's `path(line) ` message prefix
/// past its 128-character cut.</summary>
/// <param name="ADir">A folder path.</param>
/// <param name="AUsed">Gains a (8.3 spelling, ADir) pair when the folder was shortened, for RestoreLongDirs.</param>
/// <returns>The short spelling when ADir is DCC_DIR_SHORTEN_MIN characters or longer, exists and has a shorter 8.3
/// name; ADir unchanged otherwise (short folders keep their exact output, and a volume without 8.3 names keeps the
/// long path -- TCompileChecker then still reports a failed compile as failed, with file and line unknown).</returns>
function ShortDirIfLong(const ADir: string; var AUsed: TArray<TPair<string, string>>): string;
begin
  Result:= ADir;
  if (Length(ADir) < DCC_DIR_SHORTEN_MIN) or not TDirectory.Exists(ADir) then Exit;
  var N: Integer:= GetShortPathName(PChar(ADir), nil, 0);
  if N = 0 then Exit;
  var Buf: string;
  SetLength(Buf, N);
  N:= GetShortPathName(PChar(ADir), PChar(Buf), N);
  if (N > 0) and (N < Length(Buf)) then SetLength(Buf, N);
  if (N = 0) or (Length(Buf) >= Length(ADir)) then Exit;
  Result:= Buf;
  AUsed:= AUsed + [TPair<string, string>.Create(Buf, ADir)];
end;

/// <summary>Gives every finding the folder spelling the caller passed in, undoing ShortDirIfLong.</summary>
/// <param name="AFindings">Findings of a compile that ran on shortened folders; RawPath is rewritten in place.</param>
/// <param name="AUsed">The pairs ShortDirIfLong recorded.</param>
procedure RestoreLongDirs(var AFindings: TArray<TCompilerFinding>; const AUsed: TArray<TPair<string, string>>);
begin
  for var I: Integer:= 0 to High(AFindings) do
    for var Pair: TPair<string, string> in AUsed do
      if SameText(ExtractFilePath(AFindings[I].RawPath), IncludeTrailingPathDelimiter(Pair.Key)) then
      begin
        AFindings[I].RawPath:= TPath.Combine(Pair.Value, ExtractFileName(AFindings[I].RawPath));
        Break;
      end;
end;

// v0.43: compile ONE unit in full project context (the engine behind
// check-unit, factored so uses-fix can reuse it). AShadow, if set, is put first
// on the unit search path so a modified copy of the unit there is compiled
// instead of the on-disk file. Picks dcc32/dcc64 + that platform's lib to match
// the project (avoids F2048). Returns parsed compiler findings.
function CompileUnitInContext(const AUnitPath, AProject, APlatform, AShadow: string; const ADefines: string = ''): TCompileCheckResult;
var
  Resolver     : DRagLint.Project.Resolver.TProjectResolver;
  Folders      : TArray<string>                            ;
  P            : string                                    ;
  UPath        : string                                    ;
  Namespaces   : string                                    ;
  CompileTarget: string                                    ;
  TargetBase   : string                                    ;
  RsVars       : string                                    ;
  Cmd          : string                                    ;
  BdsDir       : string                                    ;
  LibRelease   : string                                    ;
  Plat         : string                                    ;
  DccExe       : string                                    ;
  PlatDir      : string                                    ;
  WrongDir     : string                                    ;
  CfgDir       : string                                    ;
  DcuDir       : string                                    ;
  TmpRoot      : string                                    ;
  IncPath      : string                                    ;
  UnitFull     : string                                    ;
  ProjFull     : string                                    ;
  ShadowFull   : string                                    ;
begin
  { v159 USESFIX: every path is made ABSOLUTE first. dcc runs after `cd /d <CfgDir>`, so a
    relative --project (uses-fix Orders.pas --project Shop.dproj, run from the project folder)
    resolved its search folders against CfgDir: the project folder never reached -U, and the
    shadow copy could not see its sibling units -- "F2613 Unit 'AppMain' not found" on a
    move that builds. The baseline compiled the real file, whose own folder dcc searches, so
    every move read as a NEW error. Expanded against the caller's cwd, before any cd; the lazy
    if-expression matters: GetFullPath('') raises. }
  UnitFull  := if AUnitPath <> '' then TPath.GetFullPath(AUnitPath) else '';
  ProjFull  := if AProject  <> '' then TPath.GetFullPath(AProject ) else '';
  ShadowFull:= if AShadow   <> '' then TPath.GetFullPath(AShadow  ) else '';
  { Platform FIRST: ResolveCompilePaths needs PlatDir. }
  Plat:= LowerCase(APlatform);
  if (Plat <> 'win32') and (Plat <> 'win64') then Plat:= 'win64';
  DccExe  := IfThen(Plat = 'win32', 'dcc32'  , 'dcc64'  );
  PlatDir := IfThen(Plat = 'win32', 'Win32'  , 'Win64'  );
  WrongDir:= IfThen(Plat = 'win32', '\win64\', '\win32\');
  TargetBase:= ExtractFileName(UnitFull);
  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    { COMPILE paths, not INDEX paths. Resolve() adds the Browsing Path and both
      platforms -- right for indexing, and the reason dcc was rebuilding
      Spring4D from source (Source at -U position 8, its DCUs at 110). }
    Folders:= if ProjFull <> '' then Resolver.ResolveCompilePaths(ProjFull, PlatDir)
      else Resolver.ResolveLibraryPaths;
    { without a project the units beside the original are its neighbours; dcc finds those of the copy only }
    if (ProjFull = '') and (ShadowFull <> '') and (UnitFull <> '') then Folders:= [ExcludeTrailingPathDelimiter(ExtractFilePath(UnitFull))] + Folders;
  finally
    Resolver.Free;
  end;

  { The shadow holds ONLY the edited unit now (dependents are no longer staged --
    staging them shadowed the project's prebuilt DCUs and forced a from-source
    rebuild of every one). So use the shadow copy when it is actually there, and
    otherwise compile the unit where it really lives. The shadow stays FIRST on
    -U either way, which is what makes the edited unit override for dependents. }
  CompileTarget:= UnitFull;
  if ShadowFull <> '' then
  begin
    var Staged: string:= TPath.Combine(ShadowFull, TargetBase);
    if TFile.Exists(Staged) then CompileTarget:= Staged;
  end;
  { the file NAME stays as it is (callers match findings to units by name); only its folder is shortened }
  var Shortened: TArray<TPair<string, string>>:= nil;
  CompileTarget:= TPath.Combine(ShortDirIfLong(ExcludeTrailingPathDelimiter(ExtractFilePath(CompileTarget)), Shortened), ExtractFileName(CompileTarget));



  { See the sibling check-unit path above: one accessor, and a missing Studio is
    an attributable error rather than a wrong -U path. }
  BdsDir:= TStudioEnv.Root;
  LibRelease:= TPath.Combine(BdsDir, 'lib\' + PlatDir + '\release');

  UPath:= '';
  if ShadowFull <> '' then UPath:= ShortDirIfLong(ShadowFull, Shortened);

  if TDirectory.Exists(LibRelease) then
    UPath:= if UPath = '' then LibRelease else UPath + ';' + LibRelease;

  { THE PROJECT'S OWN PREBUILT DCUs, right after the shadow. Micronite2027 keeps
    1,465 of them (281 MB) in .\Win64\Debug\DCU, which is a DCU OUTPUT dir and
    therefore NOT on DCC_UnitSearchPath -- so dcc could not reach one. After the
    shadow, never before it: the unsaved buffer must still win, which
    run_lint_tree_compile_shadow.ps1 case 2 proves by building a stale .dcu
    first. The shared -NU cache goes on too, so 207 per-dependent invocations
    stop discarding the DCUs each other just built. }
  var ProjDcu: string:= ProjectDcuOutputDir(ProjFull, PlatDir, 'Debug');
  if ProjDcu <> '' then
    UPath:= if UPath = '' then ProjDcu else UPath + ';' + ProjDcu;

  { DROP RTL/VCL *SOURCE* DIRS -- THE SIBLING check-unit PATH HAS ALWAYS DONE
    THIS AND THIS ONE NEVER DID. The two drifted, and this is the copy tier 3
    actually calls.

    MEASURED 2026-09-11, and it is the whole of tier 3's cost and noise. The
    registry Browsing path contributes <BDS>\source\... entries -- 51 of them
    here. With those on -U, dcc recompiles System.Variants and friends FROM
    SOURCE against the already-loaded System.dcu and dies with
    'F1026 File not found: System.Variants' / 'E2158 unit out of date or
    corrupted' BEFORE it ever reaches the target unit. So tier 3 spent 6m22s per
    run, wrote ZERO DCUs (every compile died before codegen), and returned 219
    findings of which not one was about the user's code. The sibling's comment
    predicted this exactly; it simply was not applied here.

    Precompiled DCUs only. Project and Library (DCU) paths stay -- the project's
    own \Source\ lives outside <BDS> and is unaffected. }
  var BdsSrc: string:= LowerCase(IncludeTrailingPathDelimiter(BdsDir) + 'source');

  { CLOUD-BACKED ROOTS ARE EXCLUDED BY STRING, never by probing. Enumerating a
    OneDrive folder stalls on hydration -- measured 2026-09-11, 13 MINUTES of
    wall clock for 10 CPU-seconds, twice. dcc pays the same cost we do, and these
    entries sit at -U positions 3-4, so they are probed for nearly every unit
    lookup. They arrive via $(BDSUSERDIR)/$(BDSCatalogRepository) when the
    process inherits the IDE environment. }
  var Cloud: TArray<string>:= ['\onedrive'];
  for var EnvName: string in ['OneDrive', 'OneDriveCommercial', 'OneDriveConsumer'] do
  begin
    var EV: string:= GetEnvironmentVariable(EnvName);
    if EV <> '' then Cloud:= Cloud + [LowerCase(IncludeTrailingPathDelimiter(EV))];
  end;
  for var Extra: string in GetEnvironmentVariable('DRAGLINT_EXCLUDE_ROOTS').Split([';']) do
    if Trim(Extra) <> '' then Cloud:= Cloud + [LowerCase(Trim(Extra))];

  { One filtered pass feeding BOTH -U and -I, with first-position dedup (the
    project DCU dir was appearing twice). }
  var Keep: TStringList:= TStringList.Create;
  try
    Keep.CaseSensitive:= False;
    for P in Folders do
    begin
      if P = '' then Continue;
      var LowP: string:= LowerCase(P);
      if Pos(WrongDir, LowP) > 0 then Continue;
      if Pos(BdsSrc  , LowP) > 0 then Continue;
      var IsCloud: Boolean:= False;
      for var C: string in Cloud do
        if (C <> '') and (Pos(C, LowP) > 0) then IsCloud:= True;
      if IsCloud then Continue;
      if Keep.IndexOf(P) >= 0 then Continue;
      Keep.Add(P);
      UPath:= if UPath = '' then ShortDirIfLong(P, Shortened) else UPath + ';' + ShortDirIfLong(P, Shortened);
    end;

    { THE INCLUDE PATH, and it is why tier 3 returned 219 findings and no real
      ones. GROUND TRUTH, measured 2026-09-11 by dropping -Q and reading dcc:

        DevExpress\VCL\ExpressBars\Sources\dxBar.pas(37)
          Fatal: F1026 File not found: 'cxVer.inc'

      dcc compiles dxBar from source and dies because an include resolves through
      -I, which was never set at all -- so the compile aborts before reaching the
      unit we care about, and no real finding is ever reported. msbuild feeds the
      Library Path to -U and -I alike; this mirrors that.

      Built from the SAME filtered list, so the cloud roots that stalled dcc for
      13 minutes when -I was first attempted cannot return through this door. }
    for P in Keep do
      { MSG312: dcc cuts the message of an include file with a long folder too }
      IncPath:= if IncPath = '' then ShortDirIfLong(P, Shortened) else IncPath + ';' + ShortDirIfLong(P, Shortened);
  finally
    Keep.Free;
  end;
  Namespaces:= ReadDccNamespaces(ProjFull);
  { without them a unit is judged in a build that does not exist: the conditional code of the project was off until 2.9 }
  var Defines: string:= if (ADefines = '') and (ProjFull <> '') then string.Join(';', ResolveActiveBuild(ProjFull, PlatDir, '', True).Profile.Defines) else ADefines;

  TmpRoot:= CheckUnitWorkDir;
  CfgDir:= TPath.Combine(TmpRoot, 'cfg');
  DcuDir:= TPath.Combine(TmpRoot, 'dcu');
  CreateFolderIfMissing(CfgDir);
  CreateFolderIfMissing(DcuDir);
  if GetEnvironmentVariable('DRAGLINT_DEBUG') <> '' then Writeln(ErrOutput, '[check-unit] WORKDIR: ' + TmpRoot);
  { DcuDir was on -NU (output) only, so each of the 207 per-dependent runs wrote
    DCUs the next one could not see. Last on the path: after the shadow and
    after the project's own DCUs, so neither is displaced. }
  var SearchPath: string:= UPath;
  SearchPath:= if SearchPath = '' then DcuDir else SearchPath + ';' + DcuDir;
  TFile.WriteAllText(TPath.Combine(CfgDir, DccExe + '.cfg'), Format('-U"%s"'#13#10'-I"%s"'#13#10'-NS%s'#13#10'-NU"%s"'#13#10'-Q'#13#10, [SearchPath, IncPath, Namespaces, DcuDir]) +
    (if Defines = '' then '' else '-D' + Defines + #13#10));

  RsVars:= TStudioEnv.RsvarsBat;
  Cmd:= Format('cmd.exe /c "call "%s" && cd /d "%s" && %s "%s" 2>&1"', [RsVars, CfgDir, TStudioEnv.CompilerCommand(RsVars, DccExe), CompileTarget]);
  Result:= TCompileChecker.RunCommand(Cmd);
  RestoreLongDirs(Result.Findings, Shortened);
end; // function

// Maps a TDocDriftKind to its exact camelCase identifier for the --json output.
function DocDriftKindStr(AKind: TDocDriftKind): string;
begin
  case AKind of
    ddParamRenamedOrRemoved: Result:= 'ddParamRenamedOrRemoved';
    ddParamMissing         : Result:= 'ddParamMissing';
    ddParamNoDescription   : Result:= 'ddParamNoDescription';
    ddParamVolatileMode    : Result:= 'ddParamVolatileMode';
    ddReturnsButNoValue    : Result:= 'ddReturnsButNoValue';
    ddValueButNoReturns    : Result:= 'ddValueButNoReturns';
    ddReturnTypeChanged    : Result:= 'ddReturnTypeChanged';
    ddExceptionNotRaised   : Result:= 'ddExceptionNotRaised';
    ddIdentifierGone       : Result:= 'ddIdentifierGone';
    ddFactsBlockStale      : Result:= 'ddFactsBlockStale';
    ddHarvestDrift         : Result:= 'ddHarvestDrift';
    else Result:= 'unknown';
  end;
end;

// v0.45 Task 9: 32-bit size guard.
// Emits a WARNING to ErrOutput when the process is 32-bit (or AForce32=True for
// testing) and the DB file exceeds ASizeGuardMB.
// Semantics for ASizeGuardMB:
//   0  -> warn for ANY non-empty file (deterministic threshold for tests)
//   >0 -> warn when file size in MB > ASizeGuardMB
// Does NOT abort; advisory only.
procedure SizeGuardCheck(const ADbPath: string; ASizeGuardMB: Integer; AForce32: Boolean);
var
  Is32Bit   : Boolean;
  FileSizeMB: Int64  ;
  FileSize64: Int64  ;
begin
  {$IFNDEF WIN64}
  Is32Bit:= True;
  {$ELSE}
  Is32Bit:= AForce32;
  {$ENDIF}
  if not Is32Bit then Exit;
  if not TFile.Exists(ADbPath) then Exit;
  try
    FileSize64:= TFile.GetSize(ADbPath);
  except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
    Exit;
  end;
  FileSizeMB:= FileSize64 div (1024 * 1024);
  // ASizeGuardMB=0 -> warn for any non-empty file; else warn when size > threshold.
  if (ASizeGuardMB = 0) or (FileSizeMB > ASizeGuardMB) then
    Writeln(ErrOutput, Format( 'WARNING: %s is %d MB; a 32-bit process may run out of memory. ' + 'Use the Win64 drag-lint.exe (third_party\dll-win64).', [ADbPath, FileSizeMB]));
end; // procedure

{ The LIBRARY index for this run's platform, from the manifest; '' when the
  manifest declares none or cannot be read.

  Separate from ResolveConsumerDbs because that function honours an explicit
  --db WITHOUT MODIFICATION and returns early -- correctly, since `--db a --db b`
  has to mean exactly a and b. But the library index is not a peer of the project
  index; it answers a different question ("what does the RTL/VCL declare?"), and a
  caller that named its project DB explicitly did not thereby decline it. So the
  lookup runs the manifest resolution again, ignoring DbPaths, and keeps only the
  `library-*` slot.

  Platform precedence is deliberately IDENTICAL to ResolveConsumerDbs -- CLI
  --platform, then the project's own folder, then cwd, then the manifest default.
  Divergence here would be invisible: the run would open a project index for one
  platform beside a library index for another, and every cross-DB answer would be
  quietly wrong rather than missing. }
{ The library index `lint` should consult: an EXPLICIT --library-db wins over
  the manifest+platform resolution.

  Why the flag exists at all, and it is not a convenience. `with-hides-outer-symbol`,
  TFlowChecker and the DFM member classification all resolve a member surface
  across TWO stores, and the cross-store hop is the interesting half -- a project
  class descends TForm, the PROJECT index cannot resolve TForm, and the climb
  continues by name in the LIBRARY index. That bridge is what makes the owner's
  own reported case work, since Width and Height live on TCustomForm, which no
  project index carries.

  Before this flag, that bridge was covered by a CORPUS MEASUREMENT and by
  nothing that runs in the battery. A corpus measurement is not a regression
  test: it is not re-run on every change, it depends on someone else's source
  tree, and it cannot fail RED. If the bridge broke silently, every guard stayed
  green and ORM3 quietly lost the findings the rule was built for.

  Repeatable on `index`; `lint` takes the FIRST only. A second library store
  would raise "which one wins" questions that the tested paths do not have, and
  inventing an answer here would be inventing behaviour nothing asked for. }
function LintLibraryDb(const AArgs: TArgs): string;
begin
  Result:= if Length(AArgs.LibraryDbs) > 0 then AArgs.LibraryDbs[0] else ResolveLibraryDb(AArgs);
end;

function ResolveLibraryDb(const AArgs: TArgs): string;
begin
  var All:= ResolveLibraryDbs(AArgs);
  Result:= if Length(All) > 0 then All[0] else '';
end;

function ResolveLibraryDbs(const AArgs: TArgs): TArray<string>;
var
  Manifest : TIndexManifest                            ;
  Resolver : DRagLint.Project.Resolver.TProjectResolver;
  EngineDir: string                                    ;
  Platform : string                                    ;
  Plan     : TIndexPlan                                ;
  D        : string                                    ;
begin
  Result:= nil;
  { 1.68 LIBMIGRATE: the CLI side of the shared fallback -- a central defaults file that still
    names a missing pre-rename library is moved to the -D13 name once, and stderr says so. }
  var Notices: TArray<string>;
  MigrateLegacyLibraryDefaults(DRagLint.Core.ContextDefaults.ContextDefaultsFile, Notices);
  for var N: string in Notices do
    Writeln(ErrOutput, N);
  try
    EngineDir:= ExtractFilePath(ParamStr(0));
    Manifest:= if (GLibraryManifestPath <> '') and TFile.Exists(GLibraryManifestPath)
      then TManifestIO.ParseText(TSourceFile.ReadAllText(GLibraryManifestPath),
             ExtractFilePath(TPath.GetFullPath(GLibraryManifestPath)))
      else TManifestIO.Load(EngineDir, GetCurrentDir);

    Platform:= ReadPlatformFor(Manifest, AArgs.CheckPlatform, AArgs.ProjectPath);
    ChooseLibrarySections(Manifest, AArgs, Platform);

    { ONE ResolvePlan per call (~0.7 s on a 15-project manifest): the LSP --full-rules
      child has an 8 s budget (LintChildTimeoutMs, run_lsp_dlok_filtering_guard).
      151 RC: walked here instead of TDbSelect.Resolve, which then kept only the FIRST
      library section of the platform. 152b DBS (O4): Resolve now returns every library
      section in this same order; this walk stays because it needs no project sections. }
    var PlatFilter: TArray<string>:= if Platform <> '' then [Platform] else nil;
    Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      Plan:= ResolvePlan(Manifest, PlatFilter, Resolver);
    finally
      Resolver.Free;
    end;
    for var PS: TPlanSection in Plan.Items do
    begin
      if (PS.Mode <> smLibrary) or not SameText(PS.Platform, Platform) then Continue;
      D:= PS.DbPath;
      if (D = '') or not TFile.Exists(D) then Continue;
      var Dup:= False;
      for var X in Result do
        if SameText(X, D) then Dup:= True;
      if not Dup then Result:= Result + [D];
    end;
  except  // dl:ok bare-except@3935 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    { A manifest that will not load is not this function's problem to report --
      every caller already treats an empty answer as "no library index" and degrades. }
    Result:= nil;
  end;
end; // function

function ManifestLibraryIncludeRoots(const AManifest: TIndexManifest): TArray<string>;
begin
  Result:= nil;
  for var Sec: TIndexSection in AManifest.Sections do
  begin
    if not SameText(Sec.Source, LIBRARY_SECTION_SOURCE) then Continue;
    for var Inc: string in Sec.Include do
    begin
      var Abs: string:= if TPath.IsPathRooted(Inc) then Inc else TPath.Combine(AManifest.RootDir, Inc);
      { An unusable path stays as written; it then matches nothing. }
      if TPath.HasValidPathChars(Abs, False) then Abs:= TPath.GetFullPath(Abs);
      Result:= Result + [ExcludeTrailingPathDelimiter(Abs)];
    end;
  end;
end;

function ReconcileSuggestedFix(const AOwn: TOwnRoots; const AItem: TReconcileItem): string;
begin
  Result:= if SameText(ExtractFileExt(AItem.FilePath), '.inc') then RECONCILE_FIX_NONE
    else if (AOwn.Error = '') and (not AOwn.IsOurs(AItem.FilePath)) then RECONCILE_FIX_LIBRARY
    else RECONCILE_FIX_PROJECT;
end;

function UnitNotInDprLibraryRoots(const AProjectFile: string): TArray<string>;
begin
  Result:= nil;
  if (AProjectFile = '') or not TFile.Exists(AProjectFile) then Exit;
  try
    var Resolver: DRagLint.Project.Resolver.TProjectResolver:= ResolveTargetStudio(TPath.GetFullPath(AProjectFile)).OpenResolver;
    try
      Result:= Resolver.MembershipLibraryRoots;
    finally
      Resolver.Free;
    end;
    Result:= Result + ManifestLibraryIncludeRoots(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir));
  except
    { No library roots resolvable = exclude nothing (the pre-Q5 answer), never a lint failure. }
    on E: Exception do Result:= nil;
  end;
end;

initialization

finalization
  DropCheckUnitWorkDir; { the dcc work folder of a verb that compiled through CompileUnitInContext (uses-fix, ghost-check, lint tree) }

end.
