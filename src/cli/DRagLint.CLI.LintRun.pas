unit DRagLint.CLI.LintRun;

/// <summary>The lint verbs: lint, lint-project, lint-all, their gates, fixes, markers and output.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.Core.Model,  // dl:unit DRagLint.Core.Model accepted -- drag_home_dir, draglint_extractor_version, draglint_version belong to the interface of that unit; this unit only reads or sets them there
  Winapi.Windows,
  DRagLint.Lint.MarkerUnion,  // dl:unit DRagLint.Lint.MarkerUnion accepted -- marker_account_env belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.CLI.TeamExport,
  System.SysUtils,
  System.JSON,
  DRagLint.Lint.TargetCompiler,  // dl:unit DRagLint.Lint.TargetCompiler accepted -- assumed_legacy_compiler, default_target_compiler, target_compiler_auto belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.Core.Interfaces,  // dl:unit DRagLint.Core.Interfaces accepted -- unresolved_include_mark belong to the interface of that unit; this unit only reads or sets them there
  DRagLint.Lint.RuleCatalog,
  DRagLint.Lint.Compliance,
  DRagLint.Lint.OwnFilter,
  DRagLint.Preprocess.Types,
  DRagLint.CLI.Common;

const
  /// <summary>The message prefix ParseArgs raises for an argument no flag accepts; Run turns it into the unknown-flag reason.</summary>
  UNKNOWN_ARG_PREFIX = 'Unknown argument: ';
  /// <summary>Exit code of an option the verb does not take (owner ruling A14).</summary>
  EXIT_UNKNOWN_OPTION = 3;
  /// <summary>2.1 F01: the verbs that accept --preview-json and print refactor-preview/1 (DRagLint.Refactor.Preview).</summary>
  PREVIEW_JSON_VERBS: array[0..13] of string = ('create-enum-helper', 'safe-delete', 'extract-method', 'unwith', 'rename',
    'extract-interface', 'lazy-init', 'narrow-param', 'move-member', 'change-signature', 'create-overload', 'lint', 'extract-superclass', 'lint-all');
  /// <summary>The verbs that keep the no-config warning of TManifestIO.Load ("no drag-lint.json found ... no library
  /// index, so rules that need library types report nothing").</summary>
  /// <remarks>GH #31 (1.66): the warning is about LINT RULES. A verb that runs none (query, wiring, context, ...)
  /// answers the same with or without the manifest, so it no longer prints it. Kept: the verbs that run rules or
  /// whose answer IS the manifest. Pinned by DLTester DLT.T170l.V166Gh31 and DLTester DLT.T4cs3.NoManifestWarning.</remarks>
  NO_MANIFEST_NOTE_VERBS: array[0..13] of string = ('lint', 'lint-all', 'lint-project', 'lint-tree', 'index', 'check-unit',
    'check-ast', 'check-init', 'refresh-findings', 'warm-rule-cache', 'serve', 'lsp', 'resolve-dbs', 'manifest');
  TEAM_EXPORT_VERB = 'team-export';
  /// <summary>2.1 F01B: the one lint --fix rule whose plan --preview-json prints (refactor-preview/1); every other fix refuses the flag.</summary>
  PREVIEW_LINT_FIX_RULE = 'extract-constant';
  PR_REPORT_VERB = 'pr-report';
  { The --json note row of the library rules a run could not do: a note, not a finding (no part in --fail-on, the baseline or the exit code). }
  LIBRARY_RULES_ROW = 'library-rules-not-run';
  { 2.5 DPRLESSRULES25: the --json note row of the rules that grade a program file (.dpr) when the index holds none. }
  PROGRAM_FILE_RULES_ROW = 'program-file-rules-not-run';
  { Every rule whose collector starts at a program file: unit-used-by-no-unit grades the units a .dpr lists; init-order-hazard and
    finalization-after-dependency walk the unit order from the .dpr's uses list (an index holding no .dpr has no root and yields
    nothing, DRagLint.Lint.InitSections). Read from the collectors, pinned by DLT.V250dprlessrules25. A .dpk is not a root. }
  PROGRAM_FILE_RULES: array[0..2] of string = ('unit-used-by-no-unit', 'init-order-hazard', 'finalization-after-dependency');

var
  { THE RULE GATE OF THIS RUN (two-way modernize, 1.38). Set once by
    ApplyRunTargetCompiler at the top of lint / lint-all / rules and read by
    FinalizeAndOutput and DoRules. Its zero value is inactive -- Drops and
    ForcesOn answer False for every id -- so a verb that never calls
    ApplyRunTargetCompiler, or a run at the default target, takes no new path. }
  GRunTargetGate: TTargetRuleGate;

  GLegacyAssumptionNoted: Boolean = False;
  { team-export: takes the finished run instead of the report; set by DoTeamExport for the length of its run, nil in every
    other verb. A hook, not a read of Args.Team in FinalizeAndOutput: that read would make lint, lint-project and check-ast
    accept team-export's flags. }
  GLintRunSink: TFunc<TTeamExportRun, Integer>;

type
  /// <summary>2.11: what a `lint FILE --rule RULE` finds, for a verb that needs the answer and not the report.</summary>
  TRuleFindings = record
    /// <summary>True when that run can say that a line has no finding: it ran, and the rule is not one only lint-all judges.</summary>
    Judged: Boolean;
    /// <summary>The findings of the rule, those a dl:ok marker accepts included.</summary>
    Findings: TArray<TLintFinding>;
  end;

/// <summary>Lints one file for one rule and gives the findings instead of printing them.</summary>
/// <param name="AArgs">The arguments of the verb that asks: its index, configuration, profile and rules folder are used.</param>
/// <param name="AFile">The file.</param>
/// <param name="ARule">The rule; it runs also when it is off.</param>
/// <returns>See TRuleFindings.</returns>
/// <remarks>Not thread-safe: one run at a time, like DoLint.</remarks>
function FindingsOfRule(const AArgs: TArgs; const AFile, ARule: string): TRuleFindings;

/// <summary>PP-Task-9: resolve the define profile the indexer preprocesses
/// against. When a .dproj is given, derive the per-config profile from it
/// (ProfileFromDproj: Base + selected-config DCC_Define, unioned with the
/// platform built-ins); otherwise fall back to PlatformBuiltins for the target
/// platform. ADproj '' selects the built-ins path. APlatform '' resolves by
/// EffectiveIndexPlatform (the .dproj's active Platform, else Win32). AConfig '' is
/// treated as Release by ProfileFromDproj.</summary>
/// <param name="ADproj">Path to a .dproj, or '' for the built-ins fallback.</param>
/// <param name="APlatform">Target platform ('Win32'/'Win64'); '' -&gt; the .dproj's, else Win32.</param>
/// <param name="AConfig">'Release'/'Debug'; '' -&gt; Release. Ignored without a .dproj.</param>
/// <returns>The active define profile for the index run.</returns>
function ResolveIndexProfile(const ADproj, APlatform, AConfig: string): TDefineProfile;

/// <summary>The .dproj a run belongs to.</summary>
/// <param name="AArgs">The run's arguments; --project wins.</param>
/// <param name="ADbPath">The project index, or ''.</param>
/// <returns>--project, else the manifest section of the index, else the project beside its _D-RAG folder, else the one the index
/// recorded; '' when there is none or the file is gone.</returns>
function IfdefProjectFile(const AArgs: TArgs; const ADbPath: string): string;

/// <summary>Installs the defines per file for a verb that lints files.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="ADbPaths">The indexes of the run.</param>
/// <param name="AFallback">The profile of a file no project owns.</param>
procedure InstallFileProfileResolver(const AArgs: TArgs; const ADbPaths: TArray<string>; const AFallback: TDefineProfile);

/// <summary>Answers a --rule value that needs no lint run: `help` lists the catalog,
/// and an id the catalog does not have is refused.</summary>
/// <param name="AArgs">Parsed args; Rule, RulesDir and AsJson are read.</param>
/// <param name="AProjectOnly">True for `lint --project` with no unit: the rules that
/// run there are listed apart from those that need a unit.</param>
/// <param name="AExit">Receives the verb's exit code when the result is True.</param>
/// <returns>True when the verb is done: `help` (exit 0), unknown id (exit 2).
/// False for a catalog id, which the run goes on to use.</returns>
function LintRuleArgAnswered(const AArgs: TArgs; AProjectOnly: Boolean; out AExit: Integer): Boolean;

/// <summary>D5-COMPILERVER: says on stderr, once per run, that "auto" found nothing
/// naming the compiler and assumed Delphi 5.</summary>
/// <param name="AToken">The winning target-compiler token.</param>
/// <param name="AProjectFile">The --project value.</param>
procedure NoteLegacyCompilerAssumption(const AToken, AProjectFile: string);

/// <summary>Resolves the run's target compiler, publishes it
/// (SetActiveTargetCompiler) and builds GRunTargetGate from the rule catalog.</summary>
/// <param name="AArgs">--target-compiler, and --project for "auto".</param>
/// <param name="AConfigValue">The lint config's target_compiler (after --profile), or ''.</param>
/// <returns>False after printing the refusal to stderr (an unknown token, or
/// "auto" that cannot be mapped); the verb then exits 2.</returns>
/// <remarks>The project-context hook: the LSP lane passes the .dlcontext.json
/// targetCompiler as the third argument of ResolveTargetCompiler. The catalog
/// is built only for a non-default target.</remarks>
function ApplyRunTargetCompiler(const AArgs: TArgs; const AConfigValue: string): Boolean;

/// <summary>Does rule AInfo run by default at this run's target compiler?</summary>
/// <param name="AInfo">A catalog row.</param>
/// <returns>DefaultEnabled, lifted for a compat rule the target switches on and
/// cleared for a rule the target gates; equal to DefaultEnabled at 37.</returns>
function RuleActiveAtRunTarget(const AInfo: TRuleInfo): Boolean;

/// <summary>JSON form of one rule's compliance labels: `{cwe[],cert[],misra[],weak[],owasp[]}`.</summary>
/// <param name="ALabels">The rule's labels.</param>
/// <param name="AAlways">True = always build the object; False = nil when the rule has no CWE/CERT/MISRA/OWASP id.</param>
/// <returns>A new TJSONObject the caller owns (or nil, see AAlways).</returns>
function ComplianceToJson(const ALabels: TComplianceLabels; AAlways: Boolean): TJSONObject;

/// <summary>2.1 F01: prints a refused refactor-preview/1 (the verb's own refusal) and writes nothing.</summary>
/// <param name="AVerb">The verb.</param>
/// <param name="ATarget">What it acts on.</param>
/// <param name="ACode">The verb's refusal code.</param>
/// <param name="AReason">One sentence.</param>
/// <returns>2 (PREVIEW_EXIT_REFUSED).</returns>
function EmitRefusedPreview(const AVerb, ATarget, ACode, AReason: string): Integer;

/// <summary>The end of every lint run: markers, settings, order, output and exit code.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AFindings">What the rules found.</param>
/// <param name="ADefaultDisabled">Rules that are off by default.</param>
/// <param name="AEmitText">Writes the plain form.</param>
/// <param name="AStore">The index, or nil.</param>
/// <param name="AScannedFiles">The files that were linted.</param>
/// <param name="APrimaryDb">The path of the index, or ''.</param>
/// <param name="AWalkSkipped">The files the walk left out.</param>
/// <param name="AUnjudgedRules">Rules whose markers cannot be judged in this run.</param>
/// <param name="AMarkerUnion">The markers other indexes need, or nil.</param>
/// <param name="AOwnFilter">Which files are the project's own, or nil.</param>
/// <param name="AHintChangedSince">The revision of --changed-since, or ''.</param>
/// <param name="ARunNoteRows">The note rows of the run, or nil.</param>
/// <returns>The exit code.</returns>
function FinalizeAndOutput(const AArgs: TArgs; AFindings: TArray<TLintFinding>; const ADefaultDisabled: TArray<string>; const AEmitText: TProc<TArray<TLintFinding>>;
  const AStore: ISymbolStore = nil; const AScannedFiles: TArray<string> = nil;
  const APrimaryDb: string = ''; const AWalkSkipped: TArray<string> = nil;
  const AUnjudgedRules: TArray<string> = nil; AMarkerUnion: TMarkerUnion = nil; const AOwnFilter: IOwnFilter = nil;
  const AHintChangedSince: string = ''; const ARunNoteRows: TFunc<TArray<TJSONObject>> = nil): Integer;

/// <summary>Writes the answer of a lint verb, a JSON or SARIF document or the text: to the file of --output when given, else to stdout.</summary>
/// <param name="AArgs">The parsed command line; only Output is read.</param>
/// <param name="ADoc">The complete answer, without the last line break.</param>
/// <remarks>The file is UTF-8 without a BOM, like the text report of lint-all. A short note goes to stderr, so stdout stays empty
/// and the destination is visible. EInOutError / EFileStreamError when the file cannot be written.</remarks>
procedure EmitFindingsDoc(const AArgs: TArgs; const ADoc: string);

/// <summary>The library indexes the proof of a rewrite reads.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The open stores; empty for --library-db none.</returns>
function RefactorLibraries(const AArgs: TArgs): TArray<ISymbolStore>;

/// <summary>Opens the memories of the rules for one check: what a file sees, its references, the rows of a name.</summary>
/// <remarks>For lint-all the check is the whole run, for every other verb one file. Closes an open one first. Ask only after the index was
/// brought up to date, and call EndLintMemory before anything writes a file or the index.</remarks>
procedure BeginLintMemory;

/// <summary>Drops everything BeginLintMemory's check has kept; does nothing without one.</summary>
procedure EndLintMemory;

/// <summary>Runs the verb `lint`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLint(const AArgs: TArgs): Integer;

/// <summary>drag-lint unwith --db D [--in F [--line N]] (--plan | --apply --project P) [--platform P] [--rsvars R]
/// [--build-timeout S] [--library-db L|none] [--no-backup] [--json]: removes `with` blocks, proved binding by binding.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>RunUnwith's code; 2 on a usage error.</returns>
/// <remarks>Opens the DB read-only; a stale DB refuses. The platform library comes from --library-db, else the manifest.</remarks>
function DoUnwith(const AArgs: TArgs): Integer;

/// <summary>Refuses --compile-gate without --fix.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AVerb">The verb, for the message.</param>
/// <returns>True = refused, the message is written.</returns>
function RefuseCompileGateWithoutFix(const AArgs: TArgs; const AVerb: string): Boolean;

/// <summary>Runs the verb `lint-all`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLintAll(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `lint-project`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLintProject(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.V280.CompilerNeeds,
  DRagLint.CLI.RenewHint
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.Core.FileTime
  , DRagLint.Lint.SpeculativeGenerality { DropHeirsInCompanions }
  , DRagLint.Lint.EffectFilter
  , DRagLint.Lint.Supersede { 2.4 MARKSUP24: DropSupersededTwins before the marker pass }
  , DRagLint.Core.TextBlocks { HideTextBlockLines -- the marker walk of ApplyLineMarkers }
  , DRagLint.Refactor.Preview { 2.1 F01: --preview-json, refactor-preview/1 }
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Lint.MarkerHash { MarkerVerdict / ExpectedHash -- ApplyLineMarkers: versioned routine-metric markers (v1511 Y4) }  // dl:unit DRagLint.Lint.MarkerHash accepted -- rule_marker_remeasured belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.HouseStyle { THouseStyleFilter -- FinalizeAndOutput: house-style params (2.3 HOUSEPROF23) }
  , DRagLint.Lint.GeneratedCode { DropForGeneratedCode -- FinalizeAndOutput: size / complexity rules skip generator-marked units (v162 ORMGEN5.2 D4) }
  , DRagLint.CLI.ChangedSince { v156 W2FRAME: lint-all --changed-since (lane VCS-1) }
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }
  , DRagLint.Lint.MissingUses { unit-missing-from-uses (lint <file> / lint-all) } // dl:unit DRagLint.Lint.MissingUses accepted -- MISSING_USES_RULE is the rule id the checker reports under, so the id travels with TMissingUsesChecker
  , System.Classes
  , System.IOUtils
  , DRagLint.CLI.LibraryReady { library-first resolve: readiness probe + platform choice (plan 2026-10-28) }
  , System.StrUtils
  , System.DateUtils
  , System.RegularExpressions
  , System.Generics.Collections
  , System.Generics.Defaults { Task 5: TComparer<string>.Construct for the lint-all skip-report sort }
  , System.Diagnostics { TStopwatch -- DRAGLINT_PROFILE per-phase lint-all timing }
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , FireDAC.Comp.Client
  , TreeSitter
  , DRagLint.Lint.RefTypeRules { REF_TYPE_RULES, RefTypeRuleDefaultOff: the opt-in defaults of lint-all / lint-project } // dl:unit DRagLint.Lint.RefTypeRules accepted -- REF_TYPE_RULES travels with RefTypeRuleDefaultOff, the function the opt-in loops call
  , DRagLint.Lint.RuleCache // dl:unit DRagLint.Lint.RuleCache accepted -- CACHED_RULES travels with the cache that defines which rules it may hold, so lint and the indexer warm cannot drift apart
  , DRagLint.Fix.V151.Legacy { SetFixWithLibrary (152 FIXLIB) }
  , DRagLint.Lint.Autofix { IsFixableRule & co. + BuildAutofixEdits -- the autofix registry (lane A0) }  // dl:unit DRagLint.Lint.Autofix accepted -- decline_stale_reason belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.FixTier { 2.4 DLAUTOFIX24: certain / possible / suggestion per --fix row, the pre-fix nets }  // dl:unit DRagLint.Lint.FixTier accepted -- fix_tier_certain, fix_tier_none, fix_tier_possible, fix_tier_suggestion, reason_arm_evaluation, reason_dfm_referenced, reason_dfm_unindexed, reason_stale_edit, reason_with_block, rule_ifthen_both_branches belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Lint.FixProof { SetFixProofLibraries }
  , DRagLint.Lint.FixUsesOrder { SetFixUsesOrderRun }
  , DRagLint.Fix.V152.PTW { SetPtwFixLibrary (v152 PTW) }
  , DRagLint.Refactor.RedundantCast { lane 144 item 1: the gated redundant-cast fix }
  , DRagLint.Project.TargetStudio { GH #13: the library path of the project's Delphi }
  , DRagLint.Storage.SQLite  // dl:unit DRagLint.Storage.SQLite accepted -- file_includes_meta_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Storage.IndexAge { EIndexTooOld: the sentence for an index of an older version }
  , DRagLint.Storage.FileMembership { DbContainsFile: membership probe for resolve-dbs --in; ConnectReadOnly: the raw reader open }  // dl:unit DRagLint.Storage.FileMembership accepted -- gdlonlyedgeshadow belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.Core.ControlChannel // dl:unit DRagLint.Core.ControlChannel accepted -- the wire constants travel with the pipe: the channel behind `stop-now`, and the lsp-only gate
  , DRagLint.Lint.Config
  , DRagLint.Lint.Linter
  , DRagLint.Lint.QueryRules { QueryRuleTimings -- the per-rule .scm breakdown }
  , DRagLint.Lint.ProjectChecks
  , DRagLint.Lint.IfdefUndefined // dl:unit DRagLint.Lint.IfdefUndefined accepted -- the rule id travels with the checker that emits it, so --rule gating and the findings cannot drift apart
  , DRagLint.Lint.PlatformDivergent // dl:unit DRagLint.Lint.PlatformDivergent accepted -- the rule id travels with the checker that emits it, so --rule gating and the findings cannot drift apart
  , DRagLint.Lint.ProjectRules
  , DRagLint.Lint.UnusedGlobal { UNUSED_GLOBAL_ALL_SECTIONS -- the opt-in of the setting sections }
  , DRagLint.Lint.RunPlan { 2.9: the keep answer of a run narrowed by --rule }
  , DRagLint.Lint.PhaseTimer { 2.9: --timings }
  , DRagLint.CLI.LintJobs { 2.9: --jobs }
  , DRagLint.Lint.ScanShard
  , DRagLint.Lint.RuleGuard { 2.7: a rule that raises costs only its own findings }
  , DRagLint.Lint.LayersFile { layering-violation: which file, and why it cannot be used }
  , DRagLint.Lint.SharedScope { TSiblingStoreResolver / TSiblingProjectLister -- SHARED-UNIT-SCOPE (1.41) }
  , DRagLint.Lint.ClassMetrics
  , DRagLint.Lint.TaintRules
  , DRagLint.Lint.DocRules
  , DRagLint.V316.UnseenText
  , DRagLint.V270.OptIn { 2.7 NEWRULE27-A: the project rules lint-all / lint-project opt in }
  , DRagLint.V220.TypedFacts { 2.2 LSPS3: coverage line of the typed rules }
  , DRagLint.Lint.SchemaRules { 1.53 FR-LINT } // dl:unit DRagLint.Lint.SchemaRules accepted -- SCHEMA_LENGTH_BOUND_RULE and SCHEMA_MAXLEN_DRIFT_RULE are the rule ids of the two schema rules; the CLI names them only to route the rule selection (AddAll / LintRuleWants), the rules themselves live in that unit
  , DRagLint.Lint.SharedUnit
  , DRagLint.Lint.ExceptionUnitWriter { exceptions-sync: the managed block in the exceptions unit }
  , DRagLint.Project.Resolver
  , DRagLint.Project.Coherence  // dl:unit DRagLint.Project.Coherence accepted -- project_tag_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.OwnRoots
  , DRagLint.Project.DefineProfile
  , DRagLint.Refactor.BuildOutputs
  , DRagLint.Refactor.TextEdit
  , DRagLint.Refactor.NamingFix
  , DRagLint.FieldRepo.DfmWrite { TDfmwOutput }
  , DRagLint.Refactor.LastChange { 2.12 FMT312: undo-change }
  , DRagLint.Refactor.MultiProjectRename { a naming fix on a unit several project DBs own (lint --fix) }
  , DRagLint.Doc.Facts
  , DRagLint.Doc.SharedFacts { TSharedFacts.ProjectTag / MigrateLegacyPure }
  , DRagLint.Refactor.ExtractMethod
  , DRagLint.CLI.Unwith
  , DRagLint.CLI.FixWrite { 2.10: what a fix pass left in the files }  // dl:unit DRagLint.CLI.FixWrite accepted -- the names of these constants belong to that unit
  , DRagLint.CLI.LooseFix { MSG312: repairs in a file no project knows }
  , DRagLint.Refactor.CompileGate  // dl:unit DRagLint.Refactor.CompileGate accepted -- gbuildtimeoutms, grsvars, cgatecompileerror belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Diagnostics.OncePerCause { ForReading }
  , DRagLint.Diagnostics.AstChecks
  , DRagLint.Diagnostics.NamingChecks
  , DRagLint.Diagnostics.DeadCodeChecks
  , DRagLint.Diagnostics.ControlFlowChecks
  , DRagLint.Diagnostics.ExprChecks
  , DRagLint.Diagnostics.DeclChecks
  , DRagLint.Diagnostics.SizeChecks
  , DRagLint.Diagnostics.ConcurrencyChecks
  , DRagLint.Diagnostics.EnumOrdinalCast { enum-ordinal-cast (lane B-ENUM) }  // dl:unit DRagLint.Diagnostics.EnumOrdinalCast accepted -- enum_ordinal_cast_rule belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Diagnostics.DisallowedChecks
  , DRagLint.Diagnostics.ModernizeChecks
  , DRagLint.Diagnostics.PpChecks
  , DRagLint.Index.NonUnit { IsCSourceInclude }
  , DRagLint.Index.PPUnitSource
  , DRagLint.Doc.ExampleCheck { 2.9 DOCEX29: the rule id }  // dl:ok uses-global-census@27e1 -- the id of the rule belongs to the check
  , DRagLint.CLI.DocExamples { 2.9 DOCEX29: doc-example-does-not-compile }
  , DRagLint.CLI.EdgeMode { 2.2 LSPLINT: edge census, [lsp] attribution, edge-mode guard of baselines }
  , DRagLint.Diagnostics.OwnershipChecks
  , DRagLint.Diagnostics.BoundsNilChecks
  , DRagLint.Diagnostics.ExceptionThreadChecks
  , DRagLint.Diagnostics.DeclParityChecks
  , DRagLint.Diagnostics.ParityExtChecks
  , DRagLint.Diagnostics.LifetimeShapeChecks // dl:unit DRagLint.Diagnostics.LifetimeShapeChecks accepted -- the three *_RULE ids name the gate list; they travel with TLifetimeShapeChecker, the checker this unit calls
  , DRagLint.Diagnostics.CloneChecks  // dl:unit DRagLint.Diagnostics.CloneChecks accepted -- duplicate_code_min_tokens belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.HeapMM { HeapMemoryManagerInstalled }
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.CLI.IndexRules { 2.9 QRULE29 }
  , DRagLint.Lint.InReach { InReachBeginRun / InReachEndRun }
  , DRagLint.V151.Api { v151 lane FRAME: TV151FileCtx / TV151ProjectCtx }
  , DRagLint.V151.APP.Support { 1.54.1 CONSOLE: ProjectHasConsole }
  , DRagLint.V151.Dispatch { v151 lane FRAME: the one entry to the v151 rule lanes }
  , DRagLint.V169.Sonar4 { 1.69 SONAR-4: lint <config file> goes to the secret scan }
  , DRagLint.V200.SqlRules { 2.0: lint <file.sql> goes to the SQL text rules }
  , DRagLint.V210.SchemaRules { 2.1: and to the SQL query, procedure and table rules }
  , DRagLint.V280.FontFiles { 2.8: font-file-shipped reports in setup scripts, which no project file names }  // dl:unit DRagLint.V280.FontFiles accepted -- the rule id belongs to the rule
  , DRagLint.V210.SecretFiles { 2.1 N41: and to the plain-text secret scan by key name }
  , DRagLint.CLI.OldPrograms { 2.10 LEGACY300: a project with only a .dpr, the advice line }
  , DRagLint.Core.LintBudget { 1.52 BUDGET: --no-budget, lint-all's rule-budget summary line }
  , DRagLint.Core.Notices { 2.4 META24: the notice registry, the partition and the notices-file / SARIF writers }
  , DRagLint.CLI.Unreadable { 2.7 LOCK27: a file that cannot be read is named, never silently left out }
  , DRagLint.CLI.StaleReindex { 2.4 STALEREIDX24: lint / lint-all refresh a stale project index first (--no-reindex opts out) }
  , DRagLint.Lint.RepairTime { v162 Q2RULES G-52: lint-all's estimated-repair-time line }
  , DRagLint.Diagnostics.FlowChecks
  , DRagLint.Analysis.DataFlow { DataFlowStats -- the solver iteration counters }
  , DRagLint.Index.Manifest
  , DRagLint.Index.Closure
  , DRagLint.Index.Reconcile
  , DRagLint.Index.Plan
  , DRagLint.Index.DbSelect
  , DRagLint.Index.Freshness { ProbeIndexFreshness -- the 2026-08-13 staleness ruling }
  , DRagLint.Output.Sarif
  , DRagLint.Output.ExitCode
  , DRagLint.Lint.Baseline
  , DRagLint.Lint.FormMarker
  , DRagLint.Lint.ReviewMarker { dl:ok reviewed-marker parse/hash/insert }  // dl:unit DRagLint.Lint.ReviewMarker accepted -- review_mark, review_stamp_default_max_age_days belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.LegacyOptions
  , DRagLint.Preprocess.Profile
  , DRagLint.Report.CyclePlan
  , DRagLint.Convert.UnitRules
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.VerifyEdit { verify-edit verb (1.70 LSPV-4) }
  , DRagLint.Project.Settings
  , DRagLint.FieldRepo.Locate { LocateFieldRepository: the repo line of resolve-dbs --project (1.53 FR-SCHEMA) }
  , DRagLint.CLI.ConfigAnchor { 1.53 BUGS: the lint config of the project an index was built from }
  , DRagLint.CLI.Support  // dl:unit DRagLint.CLI.Support accepted -- indexer_fp_key, project_rules_off_by_default, reconcile_fix_library belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.IndexRun;  // dl:unit DRagLint.CLI.IndexRun accepted -- fp_config_json, fp_limb_config, fp_limb_platform belong to the interface of that unit; this unit only reads or sets them there
function ApplyEditsGatedRetry(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; out ATouched: Integer; out AWrite: TFixWrite; const AAlsoProjects: TArray<string>): Boolean; forward;
{ Forward: DoLint needs the project's scoped closure for unit-not-in-dpr's third
  direction, and BuildProjectFileScope is defined some 3,000 lines below it. }
function BuildProjectFileScope(const AArgs: TArgs): TDictionary<string, Boolean>; forward;
function UsedUnitLibraryDb(const AArgs: TArgs): string; forward;
function DropUnreadableLibraryDb(var ALibDb: string; AQuiet: Boolean = False): Boolean; forward;

const
  { T-22: the third-party half of "used, but neither in the project nor in the
    library". Shared by DoLint, DoLintAll and LintUnevaluatedRules. }
  UNIT_NOT_IN_LIBRARY_RULE_ID = 'unit-not-in-library';
  REDUNDANT_CAST_RULE_ID = 'redundant-cast';
  { 2.17: source bytes of called units whose trees the file scan keeps (TAstParseCache.GetCallee). On the own source
    4 MB spares about 60 % of the second parses a budget without end would spare. }
  CALLEE_TREES_KEPT_BYTES = 4 * 1024 * 1024;
  WITH_STATEMENT_RULE_ID = 'with-statement';
  { v151 FIX-OLD: the with rules whose --fix-rule runs the proven unwith (compile gate + after re-index proof) }
  UNWITH_FIX_RULE_IDS: array[0..2] of string = (WITH_STATEMENT_RULE_ID, 'nested-with', 'with-hides-outer-symbol');

{ Forward: DoLint and DoLintAll run unit-not-in-library; it is implemented beside
  DoReconcileProject, whose analysis it reuses. }
function UnitNotInLibraryFindings(const AProjectFile: string): TArray<TLintFinding>; forward;
{ Forward: 1.54 OWNFILTER -- those roots split for lint-all's third-party filter. }
function OwnFilterLibraryScope(const AProjectFile: string): TLibraryScope; forward;
{ Forward: the naming autofix's stale-index hint (FinalizeAndOutput) lives
  beside IfdefProjectFile, far below. }
function NamingReindexHint(const AArgs: TArgs; const ADbPath: string): string; forward;
function StoreHasProgramFile(const AStore: ISymbolStore): Boolean; forward; { 2.5 DPRLESSRULES25 }
function ProjectRulesNotAsked(const AArgs: TArgs; const ACfg: TLintConfig): TArray<string>; forward;

{ 2.18: the opt-in that lets unused-global judge the interface part too, when the setting sections asks for it. }
function UnusedGlobalSections(const pCfg: TLintConfig): TArray<string>;
begin
  Result:= if SameText(pCfg.RuleParam(RULE_UNUSED_GLOBAL, PARAM_SECTIONS, ''), SECTIONS_ALL) then [UNUSED_GLOBAL_ALL_SECTIONS] else nil;
end;

function MakeSiblingStoreResolver(const AArgs: TArgs;
  const AKeepAlive: TList<ISymbolStore>;
  const AOwned: TObjectList<TObject>): DRagLint.Lint.SharedScope.TSiblingStoreResolver; forward;
procedure LoadSiblingNameToDb(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>); forward;

const
  NO_OTHER_INDEX = 'none'; { --shared-db none }

/// <summary>2.9 W3-6: does this run judge with its own index only?</summary>
/// <param name="AArgs">Parsed args; SharedDbs is read.</param>
/// <returns>True for `--shared-db none`.</returns>
function AsksNoOtherProject(const AArgs: TArgs): Boolean;
begin
  Result:= (Length(AArgs.SharedDbs) = 1) and SameText(AArgs.SharedDbs[0], NO_OTHER_INDEX);
end;

procedure LoadManifestNameToDb(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>); forward;
function PrimaryDbRegistered(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>): Boolean; forward;
procedure PeerTrace(const ALine: string); forward;
function MakeSiblingProjectLister(const AArgs: TArgs): DRagLint.Lint.SharedScope.TSiblingProjectLister; forward;

// v(2026-08-24): THE ONE PLACE the doc-drift lint path decides what options a
// managed facts block is graded under. It exists so the checker and the repairer
// cannot be handed different ones -- historically they were, three times, and
// each time the result was a doc-drift finding that no command could clear:
// <seealso> (514 false findings), the caps (max_return_cases 6 vs 20), and
// AExtraStores (a block documented from two DBs, graded by a checker holding
// one). See TDocFactsRenderOptions.
//
// OpenExtraStores returns EMPTY unless the user passed 2+ --db, and never
// includes the primary, so a single-DB lint run is byte-identical to before.
function DocRenderOptionsFor(const AArgs: TArgs; const APrimaryDb: string): TDocFactsRenderOptions;
begin
  { APrimaryDb = '' means "the caller did not say" -- keep the historical
    AArgs.DbPath exclusion rather than silently treating every --db as extra. }
  var Prim: string:= APrimaryDb;
  if Prim = '' then Prim:= AArgs.DbPath;
  Result:= TDocFactsRenderOptions.Make(AArgs.DocSeeAlso, OpenExtraStoresExcept(AArgs, Prim),
                                       LoadDocMaxReturnCases, LoadDocMaxCallers, LoadDocHandlesOptions);
  AttachDocDriftLibrary(AArgs);
  { WHICH STORES THE CHECKER IS USING IS OTHERWISE INVISIBLE, and getting it
    wrong produces a doc-drift finding no command can clear -- the symptom looks
    like a stale index, not like a store-selection bug. One line under the
    existing profile switch. }
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
    Writeln(ErrOutput, Format('doc-opts: primary=%s extras=%d (of %d --db) seealso=%s caps=%d/%d',
      [ExtractFileName(Prim), Length(Result.ExtraStores), Length(AArgs.DbPaths),
       BoolToStr(Result.IncludeSeeAlso, True), Result.MaxReturnCases, Result.MaxCallers]));
end;

function ResolveIndexProfile(const ADproj, APlatform, AConfig: string): TDefineProfile;
var
  Plat: string;
begin
  Plat:= EffectiveIndexPlatform(APlatform, ADproj); // ruling a3: the project's platform, else Win32
  Result:= if ADproj <> '' then ProfileFromDproj(ADproj, Plat, AConfig) else Default(TDefineProfile);
  if ADproj = '' then Result:= BuiltinsProfile(Plat); // lane INC2: + CompilerVersion and the default switches
end;

{ Installs the per-file define resolver (LSP C10) for a verb that lints files: the
  process-wide profile stays the FALLBACK (built-ins, or --project's profile), so a
  file no .dproj owns is treated exactly as before C10.

  Precedence lives in DRagLint.Project.DefineProfile: an explicit --project
  (AArgs.ProjectPath) wins over the owning .dproj found through DB membership, then
  the .dproj's own folder (one .dproj only); the platform is the project's active
  platform unless --platform was typed. Nothing to Clear: the LSP lint path calls
  ApplyPreprocess on every run (no memo) and TProjectProfileCache re-stamps the
  .dproj / .delphilsp.json on every lookup. No-op under --no-preprocess.
  An explicit --project .dproj makes ITS active build the fallback too, so one run
  never lints the same project with two profiles (a member with the active config, a
  file the --db does not contain with Release). Guard: run_lsp_per_file_defines_guard
  case g. }
procedure InstallFileProfileResolver(const AArgs: TArgs; const ADbPaths: TArray<string>; const AFallback: TDefineProfile);
var
  Fallback: TDefineProfile;
begin
  if AArgs.NoPreprocess then Exit;
  Fallback:= AFallback;
  if (SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') or (ReadLegacyOptions(AArgs.ProjectPath).Files <> nil)) and TFile.Exists(AArgs.ProjectPath) then
    Fallback:= ResolveActiveBuild(AArgs.ProjectPath, AArgs.CheckPlatform, AArgs.BuildConfig, True).Profile;
  TProjectProfileCache.Configure(ADbPaths, AArgs.ProjectPath, AArgs.CheckPlatform, AArgs.BuildConfig, Fallback, True);
  TAstParseCache.SetProfileResolver(
    function(AFile: string): TDefineProfile
    begin
      Result:= TProjectProfileCache.ProfileForFile(AFile);
    end);
end;

/// <summary>True when ADb is a database a LIBRARY section of the manifest this run
/// loads names (RQ-6b, lane 150): the section KIND decides, never the `library-`
/// file-name prefix.</summary>
/// <param name="ADb">The database path to classify.</param>
/// <returns>True for a library-section database; False for any other file, a
/// project DB that merely starts with `library-`, and a manifest that will not
/// load (nothing is then a library).</returns>
/// <remarks>Walks the manifest once per call (ManifestLibraryDbs); callers that
/// classify many DBs call ManifestLibraryDbs themselves and use IsLibrarySectionDb.</remarks>
function IsManifestLibraryDb(const ADb: string): Boolean;
begin
  Result:= IsLibrarySectionDb(ManifestLibraryDbs, ADb);
end;

// INBOX 2.3 (converter-editor team, 2026-08-02): the identity of everything that
// decides WHAT this build extracts from a given byte sequence. The incremental
// skip compares path+mtime+sha -- FILE identity -- and so cannot tell that a
// newer engine would find symbols the stored parse missed. An unchanged file was
// therefore skipped forever after an upgrade, answering 0-match confidently and
// wrongly; `touch` was the only known workaround.
//
// Deliberately NOT part of the sha basis: changing that would invalidate every
// stored sha at once (see TIndexer's own note). This is a separate, per-DB key.
{ SESSION 25 B2: ATTRIBUTION for the per-file scan, which is 144 s of ORM3's
  332 s `lint-all` (43%) and has NEVER been broken down. Nothing is optimised
  here -- this session's whole lesson is what happens when work is aimed at a
  bucket whose name is the only thing known about it.

  Two numbers per check, because they diagnose different defects: TIME, and the
  number of FILES it ran on. And one number that is not per-check -- the cost of
  the `Findings := Findings + <result>` accumulation itself, pooled.

  That accumulation is the note's named suspect: ~20k appends (566 files x ~35
  checks) each copying an array that grows to 54,245 records with string fields.
  It has never actually been measured -- what WAS measured, and reported as
  "never showed up", was the ownership FILTER over the finished array (0.03 s),
  which is a different thing entirely. Timing it separately is the only way to
  stop that confusion recurring.

  The target is a list set once before the loop, so the call sites stay short
  enough to read as a list of checks rather than as instrumentation. v165 LAZYQ:
  it was a pointer to the growing findings ARRAY, and every append copied that
  array -- quadratic in the finding count; a TList appends in amortised O(1). }
const
  SCAN_SLOTS = SCAN_CHECKS; { DRagLint.Lint.RunPlan: SCAN_LABELS names the same slots for --timings }
  V151_PROFILE_TOP = 12;  { 1.68 LINTPERF3: v151 lanes listed by name in each profile breakdown }
  { Slots in execution order, named for the routine that owns each -- a hot slot
    should name code to open, not a rule id that several checks can emit. }
  SCAN_NAMES: array[0..SCAN_SLOTS - 1] of string = (
    'Linter.LintFile (.scm)', 'UnusedLocals', 'SyntaxErrors', 'UnbalancedBeginEnd',
    'RaiseInFinally', 'CodeAfterExit', 'ControlFlowInFinally', 'MissingInherited',
    'RoutineMetrics', 'TypeAware', 'FireDacSqlMismatch', 'UnprotectedFree',
    'UseAfterFree', 'UiThread', 'GlobalFormVars', 'MutableGlobalVars',
    'SeparateQueryFromModifier', 'ShellExec', 'PathTraversal', 'HardcodedPath', 'LoopAtMostOnce',
    'FormatCall', 'SwallowedExcept', 'DatasetOpen', 'CriticalSection',
    'TooManyExitPoints', 'CyclomaticComplexity', 'CognitiveComplexity',
    'VirtualInConstructor', 'FlowChecker.Check',
    { PF2 (150): the old 'NamingChecker.Check' slot was a window over five checkers }
    'AstChecker.CheckWithHiding', 'AstChecker.CheckEnumBareReadScoped',
    'MissingUsesChecker.Check', 'EnumOrdinalCastChecker.Check', 'NamingChecker.Check',
    'DeadCodeChecker.Check',
    { 1.68 LINTPERF3: the old 'DeadCodeChecker.Check' slot also carried the L0 / G0 checker units and every v151 lane }
    'L0/G0 checker units', 'V151Dispatch.CheckFile');
var
  GScanT     : array[0..SCAN_SLOTS - 1] of Int64; { compute ticks per slot   }
  GScanN     : array[0..SCAN_SLOTS - 1] of Int64; { files the slot ran on    }
  GScanRan   : array[0..SCAN_SLOTS - 1] of Boolean; { 2.9: a rule of the run needed the slot }
  GScanDue   : Boolean;                           { 2.9: a gate opened since the last slot was closed }
  GScanAppend: Int64;                             { pooled cost of the appends }
  GProjectRulesSkipped: Integer;                  { 2.5 PROFILECERT25: project-rule ids the run did not hand TProjectLintRules.Run }
  GScanPrev  : Int64;                             { start of the current slot  }
  GScanTgt   : TList<TLintFinding>;               { the scan's findings; nil outside the loop }

{ Close the window that opened at GScanPrev, charge it to AIdx, and leave a new
  window open. For the `for F in X do ScanList.Add(F)` sites, whose
  append cannot be separated without changing what they do. }
procedure ScanMark(AIdx: Integer);
begin
  if GScanTgt = nil then Exit;
  var N: Int64:= TStopwatch.GetTimeStamp;
  Inc(GScanT[AIdx], N - GScanPrev);
  Inc(GScanN[AIdx]);
  GScanPrev:= N;
  GScanRan[AIdx]:= GScanRan[AIdx] or GScanDue;
  GScanDue:= False;
end;

{ Same, but performs the append itself so its cost lands in GScanAppend rather
  than in the next check's window. AF is evaluated by the CALLER before this
  runs, which is exactly why `now - GScanPrev` is the check's own time. }
procedure ScanAdd(AIdx: Integer; const AF: TArray<TLintFinding>);
begin
  if GScanTgt = nil then Exit;
  var N: Int64:= TStopwatch.GetTimeStamp;
  Inc(GScanT[AIdx], N - GScanPrev);
  Inc(GScanN[AIdx]);
  GScanRan[AIdx]:= True;
  GScanDue:= False;
  GScanTgt.AddRange(AF);
  var M: Int64:= TStopwatch.GetTimeStamp;
  Inc(GScanAppend, M - N);
  GScanPrev:= M;
end;

{ 1.54.1 CONSOLE: does the program this run lints for have a console? AProjectPath (--project) names it, else
  the project index does (its project_tag: a folder or library index names no program). The answer is computed
  at the first call and kept for the run. }
function ProgramConsoleProbe(const AStore: ISymbolStore; const ADbPath, AProjectPath: string): TProgramConsoleProbe;
var
  Known, Console: Boolean;
begin
  Known  := False;
  Console:= False;
  Result:=
    function: Boolean
    var
      Projects: TArray<string>;
      Build   : TActiveBuild;
    begin
      if Known then Exit(Console);
      Known   := True;
      Projects:= nil;
      if MatchText(ExtractFileExt(AProjectPath), ['.dproj', '.dpr']) and TFile.Exists(AProjectPath) then
        Projects:= [ExpandFileName(AProjectPath)]
      else if (AStore <> nil) and (Trim(AStore.GetMetaValue(PROJECT_TAG_KEY)) <> '') then
        Projects:= ProjectFilesOfStore(AStore, ADbPath);
      if Length(Projects) > 0 then
      begin
        var Stored: string:= if AStore <> nil then AStore.GetMetaValue(INDEXER_FP_KEY) else '';
        var Config: string:= FingerprintLimbValue(Stored, FP_LIMB_CONFIG);
        if Config = FP_CONFIG_JSON then Config:= '';
        Build  := ResolveIndexBuild(Projects[0], FingerprintLimbValue(Stored, FP_LIMB_PLATFORM), Config);
        Console:= ProjectHasConsole(Projects[0], Build.Platform, Build.Config);
      end;
      Result:= Console;
    end;
end;

function FixRuleRefused(const AArgs: TArgs): Boolean;
begin
  if AArgs.FixRule = '' then Exit(False);
  if AArgs.FixRule.Contains(',') then
  begin
    Writeln(ErrOutput, Format('ERROR: %0:s: --fix-rule takes one rule, not the list "%1:s". For several rules: %0:s ... --rule %1:s --fix', [AArgs.Command, AArgs.FixRule]));
    Exit(True);
  end;
  for var RI: TRuleInfo in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(AArgs.RulesDir, '') do
    if SameText(RI.Id, AArgs.FixRule) then Exit(False);
  Writeln(ErrOutput, Format('ERROR: %s: --fix-rule: unknown rule "%s". "drag-lint rules" lists all of them.', [AArgs.Command, AArgs.FixRule]));
  Result:= True;
end;

function LintRuleArgAnswered(const AArgs: TArgs; AProjectOnly: Boolean; out AExit: Integer): Boolean;
const
  PROJECT_LEVEL_RULES: array[0..1] of string = ('unit-not-in-dpr', UNIT_NOT_IN_LIBRARY_RULE_ID);

  function IsProjectLevel(const AId: string): Boolean;
  begin
    Result:= False;
    for var P: string in PROJECT_LEVEL_RULES do
      if SameText(P, AId) then Exit(True);
  end;

var
  Ids: TArray<string>;
begin
  AExit:= 0;
  Ids:= nil;
  var Known: Boolean:= False;
  for var RI: TRuleInfo in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(AArgs.RulesDir, '') do
  begin
    Ids:= Ids + [RI.Id];
    if SameText(RI.Id, AArgs.Rule) then Known:= True;
  end;
  TArray.Sort<string>(Ids);
  if Known then Exit(False);
  Result:= True;
  if not SameText(AArgs.Rule, 'help') then
  begin
    Writeln(Format('ERROR: unknown rule "%s"', [AArgs.Rule]));
    Writeln(Format('known rules (%d): %s', [Length(Ids), string.Join(', ', Ids)]));
    AExit:= 2;
    Exit;
  end;
  if AArgs.AsJson then
  begin
    var JRoot: TJSONObject:= TJSONObject.Create;
    try
      var JRules: TJSONArray:= TJSONArray.Create;
      for var Id: string in Ids do JRules.Add(Id);
      JRoot.AddPair('rules', JRules);
      if AProjectOnly then
      begin
        var JProject: TJSONArray:= TJSONArray.Create;
        for var P: string in PROJECT_LEVEL_RULES do JProject.Add(P);
        JRoot.AddPair('project_level', JProject);
      end;
      Writeln(JsonDocText(JRoot));
    finally
      JRoot.Free;
    end; // try
    Exit;
  end;
  Writeln(Format('--rule takes one of these %d ids (details: drag-lint rules):', [Length(Ids)]));
  if AProjectOnly then
  begin
    Writeln('run by lint --project with no unit:');
    for var P: string in PROJECT_LEVEL_RULES do Writeln('  ' + P);
    Writeln('need a unit (lint <file> --rule <id>) or lint-all:');
  end;
  for var Id: string in Ids do
    if not (AProjectOnly and IsProjectLevel(Id)) then Writeln('  ' + Id);
end; // function

{ True when a finding of ARule depends on the project's compile closure (a
  project-scope, class-metric, taint, doc-drift or cross-file duplicate rule), so a
  dl:ok for it on a dl:shared unit cannot be judged by one project's index.
  Defined beside the LINT_GATE_* consts. }
function IsClosureDependentMarkerRule(const ARule: string): Boolean; forward;
function IsProjectCompositionRule(const ARuleId: string): Boolean; forward;

/// <summary>The rule ids a `// drag-lint:ignore &lt;id&gt; ...` directive names that
///  are not in the catalogue -- the directive suppresses nothing for them.</summary>
/// <param name="ALineText">One source line, without its terminator.</param>
/// <param name="AIsKnown">Catalogue lookup, case-insensitive.</param>
/// <returns>The unknown ids in written order; empty when the line carries no
///  directive, the directive is bare, or every id it names is known.</returns>
/// <remarks>Host rule review-marker-malformed, widened in v151 RMU (an unknown id
///  in a dl:ok was reported, the same mistake in the legacy directive was not).
///  Only the unambiguous shape is read: the tag must OPEN the `//` comment, so a
///  comment that merely mentions the directive is prose. The list is read token
///  by token (space, comma, tab): a known id continues it, an unknown id WITH a
///  hyphen is reported, and any other token (`--`, a reason word, `&lt;rule-id&gt;`)
///  ends it, because what follows is prose. The two catalogue ids without a
///  hyphen are known and continue the list. Suppression
///  (TReviewMarkers.IgnoreDirectiveCovers) is unchanged; this only reports.</remarks>
function UnknownIgnoreDirectiveIds(const ALineText: string; const AIsKnown: TFunc<string, Boolean>): TArray<string>;
const
  IGNORE_TAG    = 'drag-lint:ignore';
  HYPHENATED_ID = '^[a-z][a-z0-9]*(-[a-z0-9]+)+$';
begin
  Result:= nil;
  { The FIRST `//`, as IgnoreDirectiveCovers reads it; a `//` inside a string
    literal earlier on the line makes this miss the directive -- the safe side. }
  var CStart: Integer:= Pos('//', ALineText);
  if CStart = 0 then Exit;
  var Body: string:= TrimLeft(Copy(ALineText, CStart + 2, MaxInt));
  if not StartsText(IGNORE_TAG, Body) then Exit;
  for var Tok: string in Copy(Body, Length(IGNORE_TAG) + 1, MaxInt).Split([' ', ',', #9],
    TStringSplitOptions.ExcludeEmpty) do
  begin
    if AIsKnown(Tok) then Continue;
    if not TRegEx.IsMatch(Tok, HYPHENATED_ID, [roIgnoreCase]) then Break;
    Result:= Result + [Tok];
  end;
end; // function

var
  { The date review-marker-reason-unreviewed measures stamp age against; 0 = not captured yet. }
  GReviewToday: TDate = 0;

/// <summary>The one "today" a run measures `review-marker-reason-unreviewed` stamp age against (v240 CLIBUGS24-E).</summary>
/// <returns>The date captured on the FIRST call of the process, truncated to a whole day: every marker of the run is
/// judged against the same day, so a run that crosses midnight cannot add findings halfway. The environment variable
/// DRAGLINT_REVIEW_TODAY=yyyy-mm-dd, when it holds a valid date, replaces the system date (tests; reproducible CI).</returns>
/// <remarks>Not thread-safe; the lint run calls it from its one thread. The value is cached for the life of the process.</remarks>
function RunToday: TDate;
begin
  if GReviewToday = 0 then
  begin
    var Override: string:= GetEnvironmentVariable('DRAGLINT_REVIEW_TODAY');
    var Parsed: TDateTime;
    var Iso: TFormatSettings:= TFormatSettings.Create('en-US');
    Iso.DateSeparator:= '-';
    Iso.ShortDateFormat:= 'yyyy-mm-dd';
    if (Override = '') or (not TryStrToDate(Override, Parsed, Iso)) then Parsed:= Date;
    GReviewToday:= Trunc(Parsed);
  end;
  Result:= GReviewToday;
end;
/// <summary>The catalogue id closest to a mistyped one, for a "did you mean"
///  hint on review-marker-malformed.</summary>
/// <param name="AId">The id the marker names; not in the catalogue.</param>
/// <param name="AKnown">Every catalogue id, lowercase.</param>
/// <returns>The single nearest id within edit distance 2 (insert, delete,
///  substitute; case-insensitive), or '' when none is that close or two tie --
///  a guess between two rules would mislead.</returns>
/// <remarks>Ids shorter than 5 characters get no suggestion: at distance 2
///  almost anything is near them.</remarks>
function NearestRuleId(const AId: string; const AKnown: TArray<string>): string;
const
  MAX_DIST = 2;
  MIN_LEN  = 5;
var
  Prev, Cur: TArray<Integer>;
begin
  Result:= '';
  var Id: string:= LowerCase(AId);
  if Length(Id) < MIN_LEN then Exit;
  var Best: Integer:= MAX_DIST + 1;
  var Tie: Boolean:= False;
  for var K: string in AKnown do
  begin
    if Abs(Length(K) - Length(Id)) > MAX_DIST then Continue;
    SetLength(Prev, Length(K) + 1);
    SetLength(Cur, Length(K) + 1);
    for var J: Integer:= 0 to Length(K) do Prev[J]:= J;
    for var I: Integer:= 1 to Length(Id) do
    begin
      Cur[0]:= I;
      for var J: Integer:= 1 to Length(K) do
        Cur[J]:= Min(Min(Prev[J] + 1, Cur[J - 1] + 1), Prev[J - 1] + Ord(Id[I] <> K[J]));
      var Swap: TArray<Integer>:= Prev;
      Prev:= Cur;
      Cur:= Swap;
    end;
    var D: Integer:= Prev[Length(K)];
    if D < Best then
    begin
      Best:= D;
      Result:= K;
      Tie:= False;
    end
    else if (D = Best) and (D <= MAX_DIST) then
      Tie:= True;
  end;
  if Tie then Result:= '';
end; // function

{ Drops findings whose source line records them as reviewed, and reports review
  markers that have gone stale or unused.

  Two marker forms are honoured, and they differ in KIND, not just spelling:

  * `// drag-lint:ignore [<rule-id> ...]` -- the original blanket directive. Bare,
    it silences EVERY rule on that line, permanently, with no record of who
    decided that or whether the code still says what it said when they did.
    Kept working for compatibility; `dl:ok` is the one to reach for.
  * `// dl:ok <rule-id>@<hash> [-- reason]` -- an accountable review. It names the
    rule, carries 4 hex of the line's code-token hash, and RE-REPORTS the finding
    (plus a `review-marker-stale` hint) the moment the line changes. A review that
    outlives the code it reviewed is worse than no review, because it reads as
    one. See DRagLint.Lint.ReviewMarker for the hash's normalisation.

  THE SINGLE SUPPRESSION POINT. FinalizeAndOutput calls this once, ahead of the
  config filter, so every rule in the catalogue inherits the behaviour and no
  future rule can forget to honour a marker. Sitting ahead of the config filter
  also buys a property worth stating: findings from rules that are DISABLED are
  still present here, so a dl:ok naming a disabled rule is still seen as USED and
  is not falsely reported as unused. The two meta-rules emitted here pass through
  the config filter like any other, so `--disable review-marker-unused` works with
  no special-casing.

  AScannedFiles is the full set of files the run examined. It is what makes
  `review-marker-unused` work at all: the finding-driven line cache only ever
  holds files that still PRODUCE findings, so a marker whose finding is gone --
  precisely the case the rule exists to catch -- would be invisible without it.
  Callers that cannot supply it get the degraded behaviour, documented, not a
  silently empty result. The same holds for the two rules added 2026-09-23 that
  also walk the scanned set: `review-marker-placeholder-hash` (a marker whose
  @hash was never computed -- all-zero or malformed, or an all-zero one stranded
  in a block comment where no marker is ever read) and
  `review-marker-reason-unreviewed` (a reason with no current `REVIEWED
  <yyyy-mm-dd>` stamp; OFF by default). AReviewMaxAgeDays is the latter's age
  limit, the rule's threshold in drag-lint-lint.json.

  AUnjudgedRules names rules the CALLER did not evaluate as lint-all would
  (LintUnjudgedMarkerRules); an unaccounted marker for one of them is not
  reported unused. nil -- lint-all, lint-project -- judges every marker.

  AUnion is the evidence of `lint-all --shared-db`; nil keeps the skip for a
  closure-dependent marker on a multi-project dl:shared unit. With it, such a marker
  is judged only when at least as many DBs (this run + peers) scanned the unit as its
  dl:shared lists and none lacked the evidence; it is then unused only if NO DB
  produced its finding, and a peer's review-marker-stale for it is reported here.
  A run started as a peer (MARKER_ACCOUNT_ENV set) writes that evidence on its way out.
  Pinned by DLTester DLT.T3s8.MarkerSharedUnion.

  A marker on a line the preprocessor blanked is not reported unused either: no
  rule saw that line, so the run has no evidence about it (YADF FP #6). Pinned by
  run_marker_unused_inactive_line.ps1.

  ARulesDir is the --rules-dir value ('' = rules beside the exe): the rule ids a dl:ok may name are read from the
  same catalogue the linter runs, so review-marker-malformed never calls a loaded external rule "not a rule id".
  Pinned by the DLTester twin DLT.T4cs3.MarkerRulesDir.

  AAccepted, when given, receives every finding a marker or an ignore directive suppressed (team-export).

  ARulesNotEvaluable (FPFIX25-8) names rules the scanned store cannot evaluate at all (FinalizeAndOutput:
  unit-used-by-no-unit when a lint-all store holds no .dpr); an unaccounted marker for one is not reported unused.
  Unlike AUnjudgedRules it does not switch on the file-scoped behaviour.

  AOwnProject (FPFIX26-5) is the project file the run's index was built from; '' = unknown. An unaccounted
  unit-used-by-no-unit marker in a unit that another program lists too is not reported unused: the finding it
  answers is that program's (ORM3: 128 "reserve bench" markers the SERVER run called dead and the package test
  needed).

  AUnusedAsked (2.11) answers whether the caller keeps a review-marker-unused hint about this rule; nil = every one.
  Without it a --rule run preprocessed each file with a marker again, for hints it then dropped. }
function ApplyLineMarkers(const AFindings: TArray<TLintFinding>;
  const AScannedFiles: TArray<string> = nil;
  AReviewMaxAgeDays: Integer = REVIEW_STAMP_DEFAULT_MAX_AGE_DAYS;
  const AUnjudgedRules: TArray<string> = nil; AUnion: TMarkerUnion = nil;
  const ARulesDir: string = ''; AAccepted: TList<TLintFinding> = nil;
  const ARulesNotEvaluable: TArray<string> = nil; const AOwnProject: string = '';
  const AUnusedAsked: TFunc<string, Boolean> = nil): TArray<TLintFinding>;
const
  { Rules that count a comment as content, so the marker itself stops them
    firing. Measured, not assumed -- see the note at the unused-marker scan. }
  { commented-out-code added 2026-08-13, measured the same way the first two
    were: allowing the two findings at YADF.Layout.pas:2321-2322 -- a doc comment
    showing a before/after EXAMPLE of what the formatter does -- made the rule
    stop firing, and both markers were then reported unused on the next run.
    That is the loop with no exit this list exists to break: the finding is about
    a COMMENT, so appending a marker comment changes the very text the rule
    reads. }
  COMMENT_SENSITIVE: array[0..2] of string = ('empty-except', 'empty-case-branch', 'commented-out-code');
  { Cheap pre-test for UnknownIgnoreDirectiveIds; lowercase. }
  IGNORE_DIRECTIVE_TAG = 'drag-lint:ignore';
  { The rules whose findings carry a TYPE scope (TLintFinding.ScopeFile/ScopeLine),
    and the shape of the enum declaration line their type-level marker sits on. }
  TYPE_SCOPE_RULES: array[0..1] of string = ('unused-enum-value', 'enum-ordinal-cast');
  ENUM_DECL_LINE = '^\s*&?[A-Za-z_][A-Za-z0-9_]*\s*=\s*\(';
var
  LineCache : TDictionary<string, TArray<string>>;
  Lines     : TArray<string>                     ;
  Kept      : TList<TLintFinding>                ;
  Extra     : TList<TLintFinding>                ;
  Accounted : TDictionary<string, Boolean>       ;
  Emitted   : TDictionary<string, Boolean>       ;
  F         : TLintFinding                       ;
  LineTxt   : string                             ;
  Suppressed: Boolean                            ;
  M         : TReviewMarker                      ;
  Want      : string                             ;
  SharedProjects: TDictionary<string, Integer>   ;
  OtherPrograms : TOtherPrograms                 ;
  AccountOut: string                             ;
  PeerStale : TList<TPeerStaleHint>              ;
  PeerUnjudged: TDictionary<string, Boolean>     ;
  LeftUnjudged: Integer                          ;
  PpLineCache   : TDictionary<string, TArray<string>>;
  FormSites     : TFormMarkerSites;

  { The join key between a finding and the marker that suppressed it.

    THE PATH IS NORMALISED, and until 2026-09-16 it was not -- LowerCase was the
    only treatment. The two sides of the join are keyed from DIFFERENT
    variables: the POPULATE side from the finding's F.FilePath, which a
    project-scope rule (high-response, unused-public-symbol, the uses-edge and
    duplicate-global rules) fills ABSOLUTE from the store, and the CHECK side
    from the scanned file's path, which is whatever the caller typed --
    `lint src\refactor\X.pas` is RELATIVE. Two spellings of one file could not
    join, so every legitimately suppressed project-scope finding also earned a
    permanent `review-marker-unused` hint telling the operator to delete the
    marker that was doing its job: the two rules gave contradictory
    instructions and exactly one could be obeyed. Measured both ways in
    docs\INBOX-lint-two-rule-false-positives-on-new-code.md; confirmed at the
    code level in session 98; pinned by DLTester DLT.T4cs3.MarkerUnusedProjectScope,
    whose fixture carries a project-scope AND a file-scope marker in ONE file
    so that a fix normalising only one side cannot pass.

    ExpandFileName absolutises against the process cwd, which is by definition
    the base a relative argument was written against; an already-absolute path
    is returned unchanged. '' is guarded because it would otherwise expand to
    the cwd and turn "no path" into a real one. }
  function MarkerKey(const AFile: string; ALine: Integer; const ARule: string): string;
  begin
    Result:= TMarkerUnion.MarkerKey(AFile, ALine, ARule);
  end;

  { One hint per marker, never one per finding that happened to share the line.
    AMarkerRule is the marked rule id: one `dl:ok` line can review SEVERAL rules,
    and keying on the line alone dropped every stale rule after the first, so the
    re-review loop surfaced them one lint run at a time (N-12). }
  procedure EmitHint(const AFile: string; ALine: Integer; const ARule, AMsg: string; const AMarkerRule: string = '');
  var
    H: TLintFinding;
    K: string      ;
  begin
    K:= ARule + '#' + MarkerKey(AFile, ALine, ARule) + '#' + LowerCase(AMarkerRule);
    if Emitted.ContainsKey(K) then Exit;
    Emitted.Add(K, True);
    H:= Default(TLintFinding);
    H.RuleId   := ARule;
    H.Severity := 'hint';
    H.FilePath := AFile;
    H.StartLine:= ALine;
    H.StartCol:= 1;
    H.EndLine  := ALine;
    H.EndCol  := 1;
    H.Message  := AMsg;
    Extra.Add(H);
    if (AccountOut <> '') and (ARule = 'review-marker-stale') then
    begin
      var PS: TPeerStaleHint:= Default(TPeerStaleHint);
      PS.FilePath  := AFile;
      PS.Line      := ALine;
      PS.MarkerRule:= AMarkerRule;
      PS.Message   := AMsg;
      PeerStale.Add(PS);
    end;
  end;

  function LinesOf(const AFile: string): TArray<string>;
  begin
    if not LineCache.TryGetValue(AFile, Result) then
    begin
      { B07: decode through EnsureUtf8Bytes -- a BOM file with a stray ANSI byte must not die in the strict UTF-8 reader. }
      if TFile.Exists(AFile) then Result:= ReadSourceFileText(AFile).Replace(#13#10, #10).Split([#10]) else SetLength(Result, 0); { 2.6 LOCKENABLE26 }
      LineCache.Add(AFile, Result);
    end;
  end;

  { True when the preprocessor blanked ALine of AFile for this run. Reads through
    TAstParseCache.ApplyPreprocess, the ONE transform the rules read, so this
    answers "did a rule see this line" for the profile and include context the run
    actually used. Blanking keeps byte length and LF, so line numbers agree, and
    the marker makes the raw line non-blank, so a blank result means blanked. With
    preprocessing off, or failing, the bytes come back as they were and every line
    stays judged. Read only for a marker about to be called unused, which is rare. }
  function LineIsPreprocessorInactive(const AFile: string; ALine: Integer): Boolean;
  var
    PpLines: TArray<string>;
  begin
    if not PpLineCache.TryGetValue(AFile, PpLines) then
    begin
      PpLines:= TEncoding.UTF8.GetString(
        TAstParseCache.ApplyPreprocess(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(AFile), AFile), AFile)).Split([#10]);
      PpLineCache.Add(AFile, PpLines);
    end;
    Result:= InRange(ALine, 1, Length(PpLines)) and (Trim(PpLines[ALine - 1]) = '');
  end;

  { The first dl:ok marker for ARule on ANOTHER site of a finding -- a pair's
    other end, a type's declaration -- accounted as used whichever finding it
    then suppresses. AWant is that line's window hash. False when the line is
    out of range or carries no marker for ARule. }
  function SiteMarker(const ASiteFile: string; ASiteLine: Integer; const ARule: string;
    out AMarker: TReviewMarker; out AWant: string): Boolean;
  var
    SLines: TArray<string>;
  begin
    Result:= False;
    AMarker:= Default(TReviewMarker);
    AWant  := '';
    SLines:= LinesOf(ASiteFile);
    if (ASiteLine < 1) or (ASiteLine > Length(SLines)) then Exit;
    if not FindMark(SLines[ASiteLine - 1], ARule, AMarker) then Exit;
    Accounted.AddOrSetValue(MarkerKey(ASiteFile, ASiteLine, AMarker.RuleId), True);
    AWant := TReviewMarkers.HashWindow(SLines, ASiteLine - 1);
    Result:= True;
  end;

begin
  if (Length(AFindings) = 0) and (Length(AScannedFiles) = 0) then Exit(AFindings);
  LineCache:= TDictionary<string, TArray<string>>.Create;
  Kept     := TList<TLintFinding>.Create;
  Extra    := TList<TLintFinding>.Create;
  Accounted:= TDictionary<string, Boolean>.Create;
  Emitted  := TDictionary<string, Boolean>.Create;
  SharedProjects:= TDictionary<string, Integer>.Create;
  OtherPrograms := TOtherPrograms.Create(AOwnProject);
  AccountOut:= GetEnvironmentVariable(MARKER_ACCOUNT_ENV);
  PeerStale := TList<TPeerStaleHint>.Create;
  PeerUnjudged:= TDictionary<string, Boolean>.Create;
  LeftUnjudged:= 0;
  PpLineCache:= TDictionary<string, TArray<string>>.Create;
  FormSites:= TFormMarkerSites.Create;
  try
    for F in AFindings do
    begin
      Lines:= LinesOf(F.FilePath);
      Suppressed:= False;
      if (F.StartLine >= 1) and (F.StartLine <= Length(Lines)) then
      begin
        LineTxt:= Lines[F.StartLine - 1];

        { Legacy blanket directive, on its original naive scan. The predicate
          (and the dl:ok hash below) is shared with the LSP (TReviewMarkers.
          Suppresses), so the gutter and `lint` cannot disagree (C2). }
        Suppressed:= IgnoredByDirective(LineTxt, F.RuleId);

        { The accountable form.

          SPAN, NOT ANCHOR LINE. A trailing `// dl:ok` can only ever be written
          on the line where a statement ENDS -- there is nowhere else to put it
          -- while a rule reports the line where the statement BEGINS. On a
          WRAPPED statement those differ, so the marker never took AND was
          reported dead at the same time: two messages for one reviewed site,
          the second of which advised deleting a legitimate review record.
          Reported by DataCopy 2026-08-31 (concat-in-loop, uFileUtils.pas 2029
          vs 2030), and it generalises to EVERY rule that anchors to a first
          line -- which is why it is fixed here and not in the rule.

          The span is the finding's OWN StartLine..EndLine, so this does not
          decay into 'any marker in the file suppresses anything'; a marker on
          an unrelated line is still reported unused, and the test asserts that
          as a positive control.

          ACCOUNTING USES THE MARKER'S OWN LINE, not the finding's. The unused
          reporter below looks Accounted up by the line the marker sits on, so
          keying it to F.StartLine would suppress the finding and STILL call the
          marker dead -- half a fix, and the more confusing half. }
        if not Suppressed then
        begin
          var MarkHi: Integer:= F.StartLine;
          if (F.EndLine > MarkHi) and (F.EndLine <= Length(Lines)) then MarkHi:= F.EndLine;
          { H2: a finding anchored on a `///` line is reviewed on the declaration the
            block documents -- the only line `allow` can write its marker on. }
          MarkHi:= Max(MarkHi, DRagLint.Lint.RuleCatalog.DocCommentMarkerLine(Lines, F.StartLine));
          for var ML: Integer:= F.StartLine to MarkHi do
          begin
            if Suppressed then Break;
            if FindMark(Lines[ML - 1], F.RuleId, M) then
            begin
              Accounted.AddOrSetValue(MarkerKey(F.FilePath, ML, M.RuleId), True);
              { Window, not line. Hashing LineTxt alone made every bare-except
                marker identical once that rule anchored on the `except` keyword:
                the normalized line is one invariant token, so the hash could never
                go stale and the marker verified forever however the handler was
                rewritten. See docs\INBOX-bare-except-marker-hash-is-now-constant.md. }
              Want:= DRagLint.Lint.MarkerHash.ExpectedHash(Lines, F.RuleId, F.StartLine, F.Metric);
              { A WHOLE-ROUTINE METRIC REVIEW IS BOUND TO ITS NUMBER (T3).

                For these seven rules the hash above is not enough on its own:
                it covers the routine's DECLARATION LINE while the rule's subject
                is the whole routine, so the marker survives any change to the
                body. Measured: allow a 6-exit routine, add a seventh Exit, and
                `lint` reported 0 findings and no stale hint -- the review said
                "6 exits here is fine" and went on answering for 7.

                Folding the metric into the hash INPUT makes it stale exactly
                when the number moves, and not on every edit to the body. A
                body-span hash would do the latter, flagging a renamed local
                across all 58 markers in this class for no reason. }
              var IsMetric: Boolean:= DRagLint.Lint.RuleCatalog.IsRoutineMetricRule(F.RuleId);
              var Verdict: TMarkerVerdict:= mvStale;
              if M.Hash <> '' then
                Verdict:= DRagLint.Lint.MarkerHash.MarkerVerdict(Lines, F.RuleId, M.Hash, F.StartLine, F.Metric);
              if M.Hash = '' then
              begin
                { Hand-written, no hash: honour it, but say that it cannot be
                  verified rather than pretending it was. }
                Suppressed:= True;
                EmitHint(F.FilePath, F.StartLine, 'review-marker-stale',
                  Format('dl:ok marker for "%s" carries no @hash, so it cannot be checked against the code -- re-mark it as %s@%s.',
                         [M.RuleId, M.RuleId, Want]), M.RuleId);
              end
              else if Verdict <> mvStale then
              begin
                { Verified, or re-measured: the routine is unchanged and only the engine's
                  measure-algorithm version moved (Y4, DRagLint.Lint.MarkerHash). A legacy
                  (1.51.0) marker is checked exactly as before. v152 MARK (B3): a marker
                  that answers but was stamped under the 1.51.0 hash or an older algorithm
                  is also reported, once, as the hint review-marker-remeasured. }
                Suppressed:= True;
                if NeedsRestampHint(Verdict) then
                  EmitHint(F.FilePath, ML, RULE_MARKER_REMEASURED,
                    RemeasuredHintText(M.RuleId, Verdict, F.StartLine), M.RuleId);
              end
              else if TReviewMarkers.IsPlaceholderHash(M.Hash) or TReviewMarkers.IsMalformedHash(M.Hash) then
                { A HASH THAT WAS NEVER COMPUTED. Checked only after the real hash
                  failed to match, so a genuine @0000 (1 in 65536) still verifies.
                  Not suppressed -- a placeholder suppresses nothing -- and NOT
                  reported stale: the stale message names two causes, the code
                  changing or the hashing scheme changing, and this is neither.
                  Keyed to the MARKER'S line so the scanned-file walk below, which
                  also sees this marker, dedups against it in EmitHint. }
                EmitHint(F.FilePath, ML, 'review-marker-placeholder-hash',
                  Format('dl:ok marker for "%s" carries @%s, which is a placeholder, not a computed hash -- ' +
                         'it suppresses NOTHING. Re-review, then record it with: allow --fix-line %d --fix-rule %s',
                         [M.RuleId, M.Hash, F.StartLine, M.RuleId]))
              else
              begin
                { The load-bearing case. Report the finding AND say why the marker
                  stopped applying; silently keeping the suppression is how a real
                  defect disappears behind someone's old signature.

                  BUT DO NOT ASSERT A CAUSE THIS CHECK CANNOT ESTABLISH. A hash
                  mismatch has at least three causes:

                    (a) the reviewed code really did change;
                    (b) the marker is not on the finding's ANCHOR, so it was
                        hashed against a different line than the one checked here
                        and can never verify, however untouched the code is;
                    (c) the marker predates a change in HOW markers are hashed
                        (HashLine -> HashWindow, and the bare-except anchor move
                        that forced it).

                  This message used to assert (a) unconditionally -- "the line
                  changed since it was reviewed". DataCopy reported the result on
                  2026-09-01 as "review-marker-stale fires on files nobody
                  touched ... if hashes drift for unchanged text then every stale
                  finding everywhere is suspect", and they were right to escalate
                  it: on uFileUtils.pas:2028 and :2055 -- two byte-identical
                  duplicated blocks -- the markers record @54b7, while this build
                  hashes line 2028 to @ab38 and line 2029 to @1b83. @54b7 is
                  neither, i.e. cause (c), reported as cause (a). A message that
                  names the wrong cause does not just fail to help; it discredits
                  every other finding in the report.

                  (b) IS decidable here, and exactly: if the marker's hash equals
                  the window hash at the MARKER'S OWN line, then that is where it
                  was recorded, and this is misplacement rather than drift. The
                  span walk above made such markers reachable (f709bea) without
                  making them verifiable -- they match positionally and then fail
                  on a hash taken at a different anchor, which is the shape a
                  trailing `// dl:ok` on a WRAPPED statement naturally has.

                  (a) and (c) remain genuinely indistinguishable, so the second
                  message offers both readings instead of picking one. Both name
                  the exact re-record command, which is the other half of what was
                  being asked for -- "which line do I pass to --fix-line" was
                  itself filed as a defect. }
                var SelfHash: string:= '';
                if ML <> F.StartLine then SelfHash:= TReviewMarkers.HashWindow(Lines, ML - 1);
                if (SelfHash <> '') and SameText(M.Hash, SelfHash) then
                  EmitHint(F.FilePath, F.StartLine, 'review-marker-stale',
                    Format('dl:ok marker for "%s" sits on line %d, but this finding anchors at line %d and is ' +
                           'hashed there. @%s is the hash of line %d itself, so the marker was recorded against ' +
                           'the wrong anchor and can never verify -- this is NOT evidence that the code changed. ' +
                           'Remove it and re-record with: allow --fix-line %d --fix-rule %s',
                           [M.RuleId, ML, F.StartLine, M.Hash, ML, F.StartLine, M.RuleId]), M.RuleId)
                else if IsMetric then
                  { For a routine metric there IS one more thing worth saying, and
                    it is the thing the reader needs: the LIVE number. (a) and (c)
                    are still not distinguishable -- a pre-T3 marker on one of
                    these rules mismatches for the scheme change alone -- so the
                    two readings stay, with the measurement appended. }
                  EmitHint(F.FilePath, F.StartLine, 'review-marker-stale',
                    Format('dl:ok marker for "%s" records @%s but this routine now measures %d and hashes to @%s. ' +
                           'Either the routine changed, or the marker predates the metric-bound hash -- this check ' +
                           'cannot tell those apart. Re-review, then: allow --fix-line %d --fix-rule %s',
                           [M.RuleId, M.Hash, F.Metric, Want, F.StartLine, M.RuleId]), M.RuleId)
                else
                  EmitHint(F.FilePath, F.StartLine, 'review-marker-stale',
                    Format('dl:ok marker for "%s" records @%s but line %d now hashes to @%s. Either the reviewed ' +
                           'code changed, or the marker predates a change in how markers are hashed -- this check ' +
                           'cannot tell those apart. Re-review, then: allow --fix-line %d --fix-rule %s',
                           [M.RuleId, M.Hash, F.StartLine, Want, F.StartLine, M.RuleId]), M.RuleId);
              end;
            end;
          end;
        end;
      end; // if
      { THE OTHER END OF A PAIR (D30, 2026-09-24). A duplicate-code finding has
        two sites, and WHICH one is the anchor depends on the scope: `lint
        <file>` pairs the tokens with a copy inside that file, `lint-all` with
        the longest copy anywhere, and EmitPair anchors at the greater (file,
        line). So a marker written from one view sat on the partner in the
        other -- measured on the self index: AstChecks.pas:6021 was the anchor
        per file and the partner of Parser.Delphi13.pas:98 corpus-wide, and was
        reported unused there. A marker on EITHER site now reviews the pair:
        it is accounted whichever end suppresses (so neither end's marker is
        called unused), and it is verified against the line it was hashed on
        -- the partner's own window, not the anchor's. }
      if (F.RelatedLine > 0) and (F.RelatedFile <> '') and SiteMarker(F.RelatedFile, F.RelatedLine, F.RuleId, M, Want)
         and not Suppressed then
      begin
        if (M.Hash = '') or SameText(M.Hash, Want) then Suppressed:= True
        { a placeholder hash suppresses nothing and is reported by the
          scanned-file walk below; only a real, mismatching hash is stale }
        else if not (TReviewMarkers.IsPlaceholderHash(M.Hash) or TReviewMarkers.IsMalformedHash(M.Hash)) then
          EmitHint(F.RelatedFile, F.RelatedLine, 'review-marker-stale',
            Format('dl:ok marker for "%s" (on the other end of this pair) records @%s but line %d now hashes to @%s. ' +
                   'Re-review, then: allow --fix-line %d --fix-rule %s',
                   [M.RuleId, M.Hash, F.RelatedLine, Want, F.RelatedLine, M.RuleId]), M.RuleId);
      end;
      { THE TYPE SCOPE (lane ENUMRULES, owner rule 2026-10-28). A finding ABOUT a
        type -- an unused value of an enum, a hard-coded ordinal cast of it -- also
        honours a marker on that type's declaration line (F.ScopeFile:ScopeLine),
        so ONE `dl:ok <rule-id>` reviews every finding of that rule for the type:
        the 65 filler values that pad a DB-stored ordinal, or every cast of a
        wire-protocol enum, in any unit. Same contract as the pair end above:
        accounted on the MARKER'S line whichever finding it suppresses (so it is
        not called unused), verified against the window hash of the type line
        (a re-shaped declaration re-opens the review), and a hint per marker,
        never per finding (EmitHint's key). Unlike the pair end, a marker with
        no @hash says so, as the finding's own line does. }
      { 2.10: a finding in a FORM FILE has the declaration of its control in the form's unit as that place: a .dfm holds
        no comment (DRagLint.Lint.FormMarker). }
      var ScopeFile: string:= F.ScopeFile;
      var ScopeLine: Integer:= F.ScopeLine;
      if ScopeLine <= 0 then FormSites.Find(F.FilePath, F.StartLine, ScopeFile, ScopeLine);
      if (ScopeLine > 0) and (ScopeFile <> '') and SiteMarker(ScopeFile, ScopeLine, F.RuleId, M, Want)
         and not Suppressed then
      begin
        if M.Hash = '' then
        begin
          Suppressed:= True;
          EmitHint(ScopeFile, ScopeLine, 'review-marker-stale',
            Format('dl:ok marker for "%s" on this declaration carries no @hash, so it cannot be checked ' +
                   'against the code -- re-mark it as %s@%s.', [M.RuleId, M.RuleId, Want]), M.RuleId);
        end
        else if SameText(M.Hash, Want) then
          Suppressed:= True
        else if not (TReviewMarkers.IsPlaceholderHash(M.Hash) or TReviewMarkers.IsMalformedHash(M.Hash)) then
          EmitHint(ScopeFile, ScopeLine, 'review-marker-stale',
            Format('dl:ok marker for "%s" on this declaration records @%s but line %d now hashes to @%s. ' +
                   'Re-review it, then re-mark it as %s@%s.',
                   [M.RuleId, M.Hash, ScopeLine, Want, M.RuleId, Want]), M.RuleId);
      end;
      if not Suppressed then Kept.Add(F)
      else if AAccepted <> nil then AAccepted.Add(F);
    end; // for

    { Markers that suppress nothing. Scanned files are walked in full, because a
      marker whose finding is gone lives, by definition, in a file that may now
      report nothing at all.

      COMMENT_SENSITIVE is the exception, and it is not a guess -- it was
      measured. Some rules treat a comment as content, so writing the marker is
      itself enough to stop the rule firing. Probe of the empty-* family
      (2026-08-12): empty-except and empty-case-branch both go 1 -> 0 findings
      when ANY trailing comment is added. empty-on-handler is NOT in the list:
      a comment between `do` and the `;` used to silence it too, which was a
      defect of its .scm, fixed there in v151 RMU (INBOX review-marker-unused-
      on-handler), not exempted here. Reporting
      those as "unused" would create a loop with no exit -- mark the finding, the
      comment silences the rule, the hint says remove the marker, removing it
      brings the finding back. Marking such a finding is in fact the remedy the
      rule was asking for (an explained empty handler), so the marker has done
      its job and must not be nagged about. }
    { Known rule ids only. Caught by dogfooding: the doc-comment at the top of
      THIS function spells out the marker grammar as
      `// dl:ok <rule-id>@<hash> [-- reason]`, and the scan happily read that as
      a marker for a rule literally named "<rule-id>" and reported it unused.
      Any file that documents the feature -- this one, a README embedded in a
      .pas comment, a spec quoted in source -- has the same shape.

      Validating against the catalogue also closes the typo hole in the safe
      direction: `dl:ok bare-excpet@1234` suppresses nothing (the id never
      matches a finding) and is not claimed to be a marker here either, so the
      original finding stays visible rather than vanishing behind a misspelling. }
    var Known: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      { BuildCatalog, not BuiltinRegistry: the external .scm query rules are more
        than half the catalogue, and leaving them out meant a dl:ok naming one was
        never reported unused -- it fails safe, but it silently under-counts, which
        is exactly wrong when the target is zero findings. BuildCatalog('') reads
        the default <exe-dir>\rules.
        BUILT ON THE FIRST MARKER, NOT UP FRONT (lane PERF2, 2026-10-28): the
        catalogue is every rules\*.json sidecar plus compliance.json, 0.06-0.10 s
        per `lint` process at 95 rules, paid by every file whether or not it holds
        a single dl:ok -- the [after-checkers] phase went 0.03 -> 0.25 s. Only the
        ids are needed here, so the compliance labels are skipped too. Pinned by
        run_rule_load_parallel.ps1 ([after-checkers] median). }
      var KnownBuilt: Boolean:= False;
      var IsKnownRule: TFunc<string, Boolean>:=
        function(AId: string): Boolean
        begin
          if not KnownBuilt then
          begin
            for var RI: TRuleInfo in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(ARulesDir, '', {AWithLabels=}False) do
              Known.AddOrSetValue(LowerCase(RI.Id), True);
            KnownBuilt:= True;
          end;
          Result:= Known.ContainsKey(LowerCase(AId));
        end;
      { " Did you mean "x"?" for a mistyped id, or '' -- see NearestRuleId. Only
        ever called after IsKnownRule, so Known is built. }
      var DidYouMean: TFunc<string, string>:=
        function(AId: string): string
        begin
          var Near: string:= NearestRuleId(AId, Known.Keys.ToArray);
          Result:= if Near = '' then '' else Format(' Did you mean "%s"?', [Near]);
        end;
      for var SF: string in AScannedFiles do
      begin
        Lines:= LinesOf(SF);
        { PROSE ABOUT A MARKER IS NOT A MARKER. This walk sees every line of the
          file, including lines inside a braced header block and inside `///`
          doc-comments quoting the grammar as an example -- and TReviewMarkers.Parse
          takes ONE LINE, so it cannot tell that a brace opened earlier is still
          open. Two findings on the unit that DEFINES the marker syntax came from
          exactly that, on lines carrying no marker, advising the reader to delete
          documentation. MarkerBearingLines carries block-comment state across
          lines and rejects `///`; see its remarks for why this gate is applied to
          the REPORTER only and never to suppression. }
        var CanBear: TArray<Boolean>:= TReviewMarkers.MarkerBearingLines(Lines);
        var InBlock: TArray<Boolean>:= TReviewMarkers.BlockOpenAtLineStart(Lines);
        for var LN: Integer:= 1 to Length(Lines) do
        begin
          { An unknown id in the legacy directive suppresses nothing for that id,
            exactly like one in a dl:ok -- same host rule (v151 RMU). }
          if ((LN > Length(CanBear)) or CanBear[LN - 1])
             and LowerCase(Lines[LN - 1]).Contains(IGNORE_DIRECTIVE_TAG) then
            for var BadId: string in UnknownIgnoreDirectiveIds(Lines[LN - 1], IsKnownRule) do
              EmitHint(SF, LN, 'review-marker-malformed',
                Format('drag-lint:ignore names "%s", which is not a rule id -- it suppresses NOTHING for it.%s '
                     + 'Name rule ids only, or use `dl:ok <rule-id> -- <reason>`.', [BadId, DidYouMean(BadId)]));
          if Pos(REVIEW_MARK, LowerCase(Lines[LN - 1])) = 0 then Continue; { cheap reject }
          var Live: TArray<TReviewMarker>:= nil;
          if (LN > Length(CanBear)) or CanBear[LN - 1] then Live:= TReviewMarkers.Parse(Lines[LN - 1]);
          if Length(Live) = 0 then
          begin
            { A dl:ok THE PARSER NEVER READS. Only a `//` line comment carries a
              marker, so one written in a brace or paren-star block, or in a
              `///` doc comment, suppresses nothing and -- until review-marker-
              placeholder-hash -- was reported by nothing: the LintTree.pas
              shape, a brace comment reading `REVIEWED 2026-09-11, dl:ok
              deep-nesting@0000 -- ...` (INBOX B1).
              Those same comments are where PROSE about markers lives, which is
              why the unused/malformed reporters skip them. So this reports only
              the unambiguous case: a KNOWN rule id with an ALL-ZERO hash. Prose
              quotes a realistic hash (`bare-except@7f3a`) or a placeholder id
              (`<rule-id>`), and neither passes both tests. }
            for M in TReviewMarkers.EmbeddedMarkers(HideTextBlockLines(Lines)[LN - 1], (LN <= Length(InBlock)) and InBlock[LN - 1]) do
              if TReviewMarkers.IsPlaceholderHash(M.Hash) and IsKnownRule(M.RuleId) then
                EmitHint(SF, LN, 'review-marker-placeholder-hash',
                  Format('dl:ok for "%s" sits in a block or doc comment and carries the placeholder @%s -- only a ' +
                         '`//` line comment is read as a marker, so this suppresses NOTHING. Re-review, then ' +
                         'record it on the finding''s line with `drag-lint allow`.', [M.RuleId, M.Hash]));
            Continue;
          end;
          for M in Live do
          begin
            { AN UNPARSEABLE MARKER USED TO `Continue` HERE, AND THAT SILENCE WAS
              THE DEFECT. Reported by DataCopy 2026-08-31 with unusually clean
              evidence: 11 sites written `// dl:ok sleep-in-vcl: headless test`,
              11 sleep-in-vcl findings still reported, and ZERO
              review-marker-unused hints. The marker suppressed nothing and was
              not flagged either -- invisible in both directions.

              Mechanism: SplitReason splits the tail on ` -- ` only, so with a
              colon the WHOLE tail becomes the rule list, and splitting that on
              commas yields ids like `sleep-in-vcl: headless test` and `no UI`.
              Neither is a known rule, so both fell through this Continue.

              THE COMBINATION IS THE WORST ONE AVAILABLE. A marker that fails
              loudly is a nuisance; a marker that fails silently is a lie the
              source tells every future reader -- someone reviewed those sites,
              recorded why, and the file now reads as reviewed while the linter
              has never agreed. `dl:ok` is the mechanism this repo uses to make
              suppression accountable, so a suppression that does not suppress
              defeats the one property it exists to provide.

              Reported rather than accepted-silently ON THE REPORTER'S OWN
              PREFERENCE: given a choice between accepting the colon form and
              reporting the malformed one, they picked reporting, "because it
              catches every future typo, not just the colon". Accepting the
              colon is correct too and lands with the sleep-in-vcl scoping fix,
              so that activating those 11 markers does not launder 11 findings
              they have said they do not accept. }
            if not IsKnownRule(M.RuleId) then
            begin
              EmitHint(SF, LN, 'review-marker-malformed',
                { EVERY accepted form, or this message lies to the one reader who
                  most needs it. The colon form was omitted from 645f70c until
                  2026-09-03, and it is the form people write by hand -- DataCopy
                  used it on all 11 of its sites. The list is pinned against the
                  parser's real capability by
                  DLTester DLT.T4cs3.MarkerMalformedAdvisesEveryForm:
                  every form named here is exercised there, and an accepted form
                  missing from here FAILS that suite. }
                Format('dl:ok names "%s", which is not a rule id -- this marker suppresses NOTHING.%s '
                     + 'Write `dl:ok <rule-id>`, `dl:ok <rule-id>@<hash>`, `dl:ok <rule-id> -- <reason>` '
                     + 'or `dl:ok <rule-id>: <reason>`, or run `drag-lint allow` to format it.',
                     [M.RuleId, DidYouMean(M.RuleId)]));
              Continue;
            end;
            { review-marker-reason-unreviewed (OFF by default; owner ruling OWN-7).
              Every well-formed marker, used or not: the question is whether a
              human has re-read the REASON lately, which the @hash cannot answer
              -- it covers code only. The reason is shared by every entry on the
              line, so EmitHint's per-line key reports it once. }
            var StampDate: TDate;
            var StampMsg: string:= '';
            case TReviewMarkers.ReviewStamp(M.Reason, RunToday, AReviewMaxAgeDays, StampDate) of
              rssMissing  : StampMsg:= Format('dl:ok reason for "%s" carries no REVIEWED <yyyy-mm-dd> stamp -- ' +
                              're-read the reason against the code, then add one, e.g. `-- REVIEWED %s <reason>`.',
                              [M.RuleId, FormatDateTime('yyyy-mm-dd', RunToday)]);
              rssMalformed: StampMsg:= Format('dl:ok reason for "%s" has a REVIEWED keyword with no valid ' +
                              'yyyy-mm-dd date after it -- write it as `REVIEWED %s`.',
                              [M.RuleId, FormatDateTime('yyyy-mm-dd', RunToday)]);
              rssFuture   : StampMsg:= Format('dl:ok reason for "%s" is stamped REVIEWED %s, a date in the future -- ' +
                              'a stamp records a review that happened; date it the day it was done.',
                              [M.RuleId, FormatDateTime('yyyy-mm-dd', StampDate)]);
              rssExpired  : StampMsg:= Format('dl:ok reason for "%s" was last REVIEWED %s, %d days ago (limit %d) -- ' +
                              're-read the reason against the code and re-stamp it.',
                              [M.RuleId, FormatDateTime('yyyy-mm-dd', StampDate), Trunc(RunToday) - Trunc(StampDate),
                               AReviewMaxAgeDays]);
              rssCurrent  : { a current stamp is the goal -- nothing to report } ;
            end;
            if StampMsg <> '' then EmitHint(SF, LN, 'review-marker-reason-unreviewed', StampMsg);
            if MatchStr(LowerCase(M.RuleId), COMMENT_SENSITIVE) then Continue;
            { A placeholder @hash that no finding claimed. With a finding on the
              line the suppression path above has already said so (and Accounted
              the marker); without one this would otherwise read as
              review-marker-unused -- "remove it" -- when the real cause is that
              the hash was never computed. }
            if (TReviewMarkers.IsPlaceholderHash(M.Hash) or TReviewMarkers.IsMalformedHash(M.Hash))
               and not Accounted.ContainsKey(MarkerKey(SF, LN, M.RuleId)) then
            begin
              EmitHint(SF, LN, 'review-marker-placeholder-hash',
                Format('dl:ok marker for "%s" carries @%s, which is a placeholder, not a computed hash, and no ' +
                       '"%s" finding is on this line -- it suppresses NOTHING. Record it on the finding''s own line ' +
                       'with `drag-lint allow`, or remove it.', [M.RuleId, M.Hash, M.RuleId]));
              Continue;
            end;
            { A rule THIS run never evaluated (AUnjudgedRules -- cross-file
              duplicate-code in `lint <file>`, a project rule with no index) cannot
              have accounted its marker, so "no longer matches" would be a claim the
              run has no evidence for. See LintUnjudgedMarkerRules. }
            if MatchStr(LowerCase(M.RuleId), AUnjudgedRules) then Continue;
            { FPFIX25-8: a rule the scanned store cannot evaluate at all (unit-used-by-no-unit on a folder index
              with no .dpr) -- the same "no evidence" argument, for a lint-all run. }
            if MatchStr(LowerCase(M.RuleId), ARulesNotEvaluable) then Continue;
            { A TYPE-SCOPE marker (ENUMRULES) reviews findings that may sit in
              OTHER units -- the casts of an enum declared here. A file-scoped run
              (AUnjudgedRules is never nil there) did not evaluate those units, so
              it cannot judge the marker on an enum declaration line; lint-all can. }
            if (AUnjudgedRules <> nil) and MatchText(M.RuleId, TYPE_SCOPE_RULES)
               and TRegEx.IsMatch(Lines[LN - 1], ENUM_DECL_LINE) then Continue;
            { A dl:shared unit is compiled by several projects, each with its own
              index: a marker for a closure-dependent rule may be live only under
              another project's closure (YADF FP #5, 2026-11-03). Not judged by one
              index; `lint-all --shared-db` judges it across every project's (see
              the header comment). }
            if IsClosureDependentMarkerRule(M.RuleId) then
            begin
              var Listed: Integer;
              if not SharedProjects.TryGetValue(LowerCase(SF), Listed) then
              begin
                Listed:= Length(TSharedUnit.ProjectsOf(SF));
                SharedProjects.Add(LowerCase(SF), Listed);
              end;
              if Listed > 1 then
              begin
                var UKey: string:= MarkerKey(SF, LN, M.RuleId);
                if (AccountOut <> '') and not Accounted.ContainsKey(UKey)
                   and (IsUndecidedSite(SF, LN, M.RuleId) or LineIsPreprocessorInactive(SF, LN)) then
                  PeerUnjudged.AddOrSetValue(UKey, True);
                if AUnion = nil then
                begin
                  if not Accounted.ContainsKey(UKey) then Inc(LeftUnjudged);
                  Continue;
                end;
                if (1 + AUnion.PeersScanning(SF) < Listed) or AUnion.IsUnjudged(UKey) then
                begin
                  AUnion.NoteLeftUnjudged;
                  Continue;
                end;
                AUnion.NoteJudged;
                if AUnion.IsLive(UKey) then Continue;
              end;
            end;
            { DLOK-UNDECIDED: the shared-unit verdict was svUndecided (a listing project's index
              is missing or stale), so the finding was withheld -- the marker cannot be judged. }
            if IsUndecidedSite(SF, LN, M.RuleId) then Continue;
            { FPFIX26-5: the unit is listed by another program as well, and unused there is what the marker may answer.
              Not with a union run: that one asked the other indexes. }
            if (AUnion = nil) and SameText(M.RuleId, PROGRAM_FILE_RULES[0])
               and not Accounted.ContainsKey(MarkerKey(SF, LN, M.RuleId)) and (OtherPrograms.Lists(SF) <> '') then Continue;
            { A line the preprocessor blanked was seen by no rule, so "no longer
              matches" would be a claim the run has no evidence for (YADF FP #6:
              a try..except behind a DECLARED gate with no library to answer it). }
            if not Accounted.ContainsKey(MarkerKey(SF, LN, M.RuleId))
               and (not Assigned(AUnusedAsked) or AUnusedAsked(M.RuleId)) and not LineIsPreprocessorInactive(SF, LN) then
              EmitHint(SF, LN, 'review-marker-unused',
                Format('dl:ok marker for "%s" no longer matches any finding on this line -- remove it.', [M.RuleId]));
          end;
        end;
      end;
    finally
      Known.Free;
    end;

    { A marker whose only finding lives under a peer can go stale only there: the
      peer's hint is the one report of it, so it travels to this run's report. A unit
      this run did not scan is not this run's to report. }
    if AUnion <> nil then
      for var PH: TPeerStaleHint in AUnion.StaleHints do
        if IsClosureDependentMarkerRule(PH.MarkerRule) and (Length(TSharedUnit.ProjectsOf(PH.FilePath)) > 1) then
          for var ScanF: string in AScannedFiles do
            if SameText(TMarkerUnion.NormalPath(ScanF), TMarkerUnion.NormalPath(PH.FilePath)) then
            begin
              EmitHint(PH.FilePath, PH.Line, 'review-marker-stale',
                PH.Message + Format(' (the finding exists under --shared-db %s)', [PH.PeerDb]), PH.MarkerRule);
              Break;
            end;
    if AccountOut <> '' then
      TMarkerUnion.WriteAccount(AccountOut, AScannedFiles, Accounted.Keys.ToArray, PeerUnjudged.Keys.ToArray,
        PeerStale.ToArray)
    { Silence is not a verdict: one index left these standing without looking, and
      `lint-all --shared-db` is what can judge them. lint-all only (AUnjudgedRules =
      nil): `lint <file>` skips far more than this, by contract. }
    else if (LeftUnjudged > 0) and (AUnjudgedRules = nil) then
      Writeln(ErrOutput, Format('lint-all: %d dl:ok marker(s) on dl:shared units left unjudged: their rule depends ' +
        'on the project closure and this run read one index. Pass --shared-db <db> per other project to judge them.',
        [LeftUnjudged]));

    Result:= Kept.ToArray + Extra.ToArray;
  finally
    PeerUnjudged.Free;
    PeerStale.Free;
    PpLineCache.Free;
    FormSites.Free;
    SharedProjects.Free;
    OtherPrograms.Free;
    Emitted.Free;
    Accounted.Free;
    Extra.Free;
    Kept.Free;
    LineCache.Free;
  end; // try
end; // function

type
  /// <summary>Owner handle for the SARIF rule-metadata map, so the lookup closure keeps it alive and frees it with the closure.</summary>
  ISarifMetaMap = interface
    ['{2D656EBC-CB51-44DE-8F01-C11E6B43E8B8}']
    /// <summary>The rule id to metadata map; owned by the handle.</summary>
    function Map: TDictionary<string, TSarifRuleMeta>;
  end;

  /// <summary>Reference-counted owner of the metadata map; frees it when the last reference (the lookup closure) goes.</summary>
  TSarifMetaMap = class(TInterfacedObject, ISarifMetaMap)
  strict private
    FMap: TDictionary<string, TSarifRuleMeta>;
  public
    constructor Create;
    destructor Destroy; override;
    function Map: TDictionary<string, TSarifRuleMeta>;
  end;

constructor TSarifMetaMap.Create;
begin
  inherited Create;
  FMap:= TDictionary<string, TSarifRuleMeta>.Create;
end;

destructor TSarifMetaMap.Destroy;
begin
  FMap.Free;
  inherited;
end;

function TSarifMetaMap.Map: TDictionary<string, TSarifRuleMeta>;
begin
  Result:= FMap;
end;

/// <summary>The rule-metadata lookup the SARIF writer needs (title, category, severity, labels).</summary>
/// <param name="ARulesDir">The --rules-dir value ('' = rules beside the exe).</param>
/// <returns>A lookup over the rule catalog; False for an id the catalog does not know.</returns>
function SarifMetaLookup(const ARulesDir: string): TSarifMetaLookup;
var
  Holder: ISarifMetaMap;
  Meta  : TDictionary<string, TSarifRuleMeta>;
  R     : TRuleInfo;
  M     : TSarifRuleMeta;
begin
  Holder:= TSarifMetaMap.Create;
  Meta:= Holder.Map;
  for R in DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog(ARulesDir, '') do
  begin
    M.Title:= R.Title;
    M.Category:= R.Category;
    M.Severity:= R.DefaultSeverity;
    M.Labels:= R.Compliance;
    Meta.AddOrSetValue(R.Id, M);
  end;
  Result:=
    function(const ARuleId: string; out AMeta: TSarifRuleMeta): Boolean
    begin
      Result:= Holder.Map.TryGetValue(ARuleId, AMeta);
    end;
end;

procedure NoteLegacyCompilerAssumption(const AToken, AProjectFile: string);
begin
  if GLegacyAssumptionNoted or not SameText(Trim(AToken), TARGET_COMPILER_AUTO)
    or not AutoAssumesLegacyCompiler(AProjectFile) then Exit;
  GLegacyAssumptionNoted:= True;
  Writeln(ErrOutput, Format('drag-lint: note: target-compiler: nothing names the compiler of %s (no .dproj beside it); '
    + 'assuming Delphi 5 (VER130, CompilerVersion %d). Name another with --target-compiler.',
    [AProjectFile, ASSUMED_LEGACY_COMPILER]));
end;

function ApplyRunTargetCompiler(const AArgs: TArgs; const AConfigValue: string): Boolean;
var
  V    : Integer;
  Err  : string;
  Dproj: string;
  Cat  : TArray<TRuleInfo>;
  Ids  : TArray<string>;
  Needs: TArray<Integer>;
  Since: TArray<Integer>;
  I    : Integer;
begin
  Dproj:= if MatchText(ExtractFileExt(AArgs.ProjectPath), ['.dproj', '.dpr', '.dpk']) then AArgs.ProjectPath else '';
  if not ResolveTargetCompiler(AArgs.TargetCompiler, AConfigValue, '', Dproj, V, Err) then
  begin
    Writeln(ErrOutput, 'drag-lint: ' + Err);
    Exit(False);
  end;
  NoteLegacyCompilerAssumption(if Trim(AArgs.TargetCompiler) <> '' then AArgs.TargetCompiler else AConfigValue, Dproj);
  SetActiveTargetCompiler(V);
  GRunTargetGate:= Default(TTargetRuleGate);
  GRunTargetGate.Target:= V;
  if V <> DEFAULT_TARGET_COMPILER then
  begin
    Cat:= TRuleCatalog.BuildCatalog(AArgs.RulesDir, '', False);
    SetLength(Ids, Length(Cat));
    SetLength(Needs, Length(Cat));
    SetLength(Since, Length(Cat));
    for I:= 0 to High(Cat) do
    begin
      Ids[I]  := Cat[I].Id;
      Needs[I]:= Cat[I].NeedsCompiler;
      Since[I]:= Cat[I].CompatSince;
    end;
    GRunTargetGate:= TTargetRuleGate.Build(V, Ids, Needs, Since);
  end;
  Result:= True;
end;

function RuleActiveAtRunTarget(const AInfo: TRuleInfo): Boolean;
begin
  Result:= (AInfo.DefaultEnabled or GRunTargetGate.ForcesOn(AInfo.Id)) and not GRunTargetGate.Drops(AInfo.Id);
end;

/// <summary>Runs this engine with the given arguments, nothing on the console, and
/// waits for it.</summary>
/// <param name="ACmdArgs">The command line after the exe name.</param>
/// <param name="AExitCode">The child's exit code; 0 when it could not start.</param>
/// <returns>False when the process could not be started.</returns>
function RunSelfSilently(const ACmdArgs: string; out AExitCode: Cardinal): Boolean;
var
  SA : TSecurityAttributes;
  SI : TStartupInfoW      ;
  PI : TProcessInformation;
  Nul: THandle            ;
  Cmd: string             ;
begin
  AExitCode:= 0;
  ZeroMemory(@SA, SizeOf(SA));
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  Nul:= CreateFileW('NUL', GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
  if Nul = INVALID_HANDLE_VALUE then Exit(False);
  try
    ZeroMemory(@SI, SizeOf(SI));
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES;
    SI.hStdInput := Nul;
    SI.hStdOutput:= Nul;
    SI.hStdError := Nul;
    ZeroMemory(@PI, SizeOf(PI));
    Cmd:= '"' + ParamStr(0) + '" ' + ACmdArgs;
    UniqueString(Cmd);
    Result:= CreateProcessW(nil, PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, SI, PI);
    if not Result then Exit;
    try
      WaitForSingleObject(PI.hProcess, INFINITE);
      GetExitCodeProcess(PI.hProcess, AExitCode);
    finally
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
    end;
  finally
    CloseHandle(Nul);
  end;
end; // function

/// <summary>Finds the peer DBs of a lint-all run that was given no --shared-db: the projects
/// named by the dl:shared header of every scanned unit that carries a dl:ok marker, mapped to
/// their index DBs through the manifest the run reads (LoadSiblingNameToDb).</summary>
/// <param name="AArgs">Parsed args; --config / the machine manifest select the name-to-DB map.</param>
/// <param name="APrimaryDb">The store this run reports from; never returned as its own peer.</param>
/// <param name="AFilePaths">The files this run scans.</param>
/// <returns>Existing DB paths, distinct, in first-seen order; empty when --rule (one id or a
/// comma list) narrows the run to non-marker rules, the --db is not the DB the manifest
/// registers (a copy: v1511 F1, the pass is skipped with a stderr note), no unit qualifies, or the manifest resolves no name.</returns>
/// <remarks>A name the manifest cannot resolve, or whose DB file is missing, is simply not a
/// peer: the marker then keeps the skip because fewer DBs scanned it than its header lists --
/// never "no finding there". Costs one header read per scanned file that mentions dl:ok.</remarks>
function DeriveSharedPeers(const AArgs: TArgs; const APrimaryDb: string;
  const AFilePaths: TArray<string>): TArray<string>;
var
  Names: TDictionary<string, string>;
  Wanted: TDictionary<string, Boolean>;
begin
  Result:= nil;
  { v1511 B16: a --rule a,b list (RuleList) narrows like one id -- before, a list derived
    every peer and ran a whole lint-all on each. }
  var Narrow: string:= if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule;
  if (Narrow <> '') and not ContainsText(Narrow, 'review-marker') then Exit;
  { A peer run (MARKER_ACCOUNT_ENV set by its parent) must not derive peers of its own: --config carries over, so it would recurse without end. }
  if GetEnvironmentVariable(MARKER_ACCOUNT_ENV) <> '' then Exit;
  Names:= TDictionary<string, string>.Create;
  Wanted:= TDictionary<string, Boolean>.Create;
  try
    for var FP: string in AFilePaths do
    begin
      if not FileExists(FP) then Continue;
      var Text: string:= ReadSourceFileText(FP);
      if not Text.Contains('dl:ok') then Continue;
      var Listed: TArray<string>:= TSharedUnit.ProjectsOfText(Text);
      if Length(Listed) < 2 then Continue;
      for var PName: string in Listed do Wanted.AddOrSetValue(LowerCase(PName), True);
    end;
    if Wanted.Count = 0 then Exit;
    LoadManifestNameToDb(AArgs, Names);
    { v1511 F1: on a --db the manifest does not register (a copy), the peers it names are
      the REAL sibling DBs and each would get a whole lint-all: skip the pass. --shared-db
      (explicit peers, e.g. the sibling copies) still runs; RunMarkerPeers never gets here. }
    if not PrimaryDbRegistered(AArgs, Names) then
    begin
      PeerTrace('peers-skipped ' + APrimaryDb);
      Writeln(ErrOutput, 'lint-all: peer DBs skipped: --db ' + APrimaryDb + ' is not the registered project DB, so the ' +
        'manifest''s sibling DBs are not opened; markers on dl:shared units stay unjudged. Pass --shared-db <db> per ' +
        'sibling copy to judge them.');
      Exit;
    end;
    var Primary: string:= LowerCase(ExpandFileName(APrimaryDb));
    var Sorted: TArray<string>:= Wanted.Keys.ToArray;
    TArray.Sort<string>(Sorted);
    for var Key: string in Sorted do
    begin
      var Db: string;
      if not Names.TryGetValue(Key, Db) then Continue;
      Db:= ExpandFileName(Db);
      if (LowerCase(Db) = Primary) or not FileExists(Db) or MatchText(Db, Result) then Continue;
      Result:= Result + [Db];
    end;
  finally
    Wanted.Free;
    Names.Free;
  end;
end; // function
/// <summary>Runs `lint-all --db peer` once per --shared-db and merges what each run
/// learned about review markers.</summary>
/// <param name="AArgs">Parsed args; the rule, config and preprocess selections carry
/// over so a peer answers the same question the primary was asked.</param>
/// <param name="APrimaryDb">The store this run reports from; naming it as a peer adds
/// no witness, so it is skipped with a note.</param>
/// <param name="AFilePaths">The files this run scans; with no --shared-db, the dl:shared
/// headers of those carrying a dl:ok marker name the projects whose DBs become the peers
/// (resolved through the manifest the run reads, see DeriveSharedPeers).</param>
/// <returns>The merged evidence, owned by the caller; nil when no --shared-db was given and
/// the manifest names no peer.</returns>
/// <remarks>A peer that fails, or leaves no complete account, took no part: it is named
/// on stderr and the markers it could have witnessed stay unjudged -- never "no finding
/// there". Peers run one after another, each costing a full lint-all of its DB.</remarks>
function RunMarkerPeers(const AArgs: TArgs; const APrimaryDb: string; const AFilePaths: TArray<string>): TMarkerUnion;
const
  EXIT_FINDINGS_SURVIVED = 1;
var
  CommonArgs: string;
  Seen: TArray<string>;
  Peers: TArray<string>;

  function Quoted(const AValue: string): string;
  begin
    Result:= '"' + AValue + '"';
  end;

  procedure AddFlag(const AFlag, AValue: string);
  begin
    if AValue <> '' then CommonArgs:= CommonArgs + ' ' + AFlag + ' ' + Quoted(AValue);
  end;

begin
  Result:= nil;
  if AsksNoOtherProject(AArgs) then Exit;
  Peers:= AArgs.SharedDbs;
  if Length(Peers) = 0 then Peers:= DeriveSharedPeers(AArgs, APrimaryDb, AFilePaths);
  if Length(Peers) = 0 then Exit;
  Result:= TMarkerUnion.Create;
  CommonArgs:= '--json --quiet';
  { v1511 B16: a --rule a,b list lives in RuleList (Rule is ''), so the peers were
    handed only --enable a,b and each ran a WHOLE lint-all -- the 520 s of the list
    run. The list goes on as --rule; the child's dispatch re-validates and narrows it. }
  AddFlag('--rule', if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule);
  AddFlag('--enable', AArgs.Enable);
  AddFlag('--disable', AArgs.Disable);
  AddFlag('--config', AArgs.ConfigPath);
  AddFlag('--platform', AArgs.CheckPlatform);
  AddFlag('--target-compiler', AArgs.TargetCompiler);
  if AArgs.NoPreprocess then CommonArgs:= CommonArgs + ' --no-preprocess';
  if AArgs.LintThirdParty then CommonArgs:= CommonArgs + ' --lint-third-party';
  for var OwnRoot: string in AArgs.OwnRoots do AddFlag('--own-root', ExpandFileName(OwnRoot));
  Seen:= [ExpandFileName(APrimaryDb)];
  for var Peer: string in Peers do
  begin
    var FullPeer: string:= ExpandFileName(Peer);
    if MatchText(FullPeer, Seen) then
    begin
      EmitNoteLine(AArgs, Format('lint-all: --shared-db %s is already part of this run; it adds no witness.', [Peer]));
      Continue;
    end;
    Seen:= Seen + [FullPeer];
    EmitNoteLine(AArgs, Format('lint-all: --shared-db: running %s ...', [Peer]));
    var AccountFile: string:= TPath.Combine(TPath.GetTempPath,
      'draglint-marker-account-' + TGUID.NewGuid.ToString + '.tsv');
    var ChildExit: Cardinal;
    SetEnvironmentVariable(MARKER_ACCOUNT_ENV, PChar(AccountFile));
    PeerTrace('peer ' + FullPeer);
    try
      var Started: Boolean:= RunSelfSilently('lint-all --db ' + Quoted(Peer) + ' ' + CommonArgs, ChildExit);
      if not (Started and (ChildExit <= EXIT_FINDINGS_SURVIVED) and Result.AddPeerAccount(AccountFile, Peer)) then
        EmitStatusLine(AArgs, Format('lint-all: --shared-db %s took no part (exit %d): the markers it could ' +
          'have witnessed stay unjudged.', [Peer, ChildExit]));
    finally
      SetEnvironmentVariable(MARKER_ACCOUNT_ENV, nil);
      System.SysUtils.DeleteFile(AccountFile); { none is written when a peer dies early; False is fine }
    end;
  end;
end; // function

/// <summary>The root this run's portable fingerprints are relative to (TBaseline.RootFor).</summary>
/// <param name="AArgs">Parsed CLI args (project, path).</param>
/// <param name="ADbPath">The index of the run; '' for none.</param>
/// <returns>The root of the run's project; without one the repository of the linted path, else the index's root, else the
/// path's folder; '' when nothing is known.</returns>
function FingerprintRoot(const AArgs: TArgs; const ADbPath: string): string;
begin
  Result:= DRagLint.Lint.Baseline.TBaseline.RootFor(IfdefProjectFile(AArgs, ADbPath));
  if Result <> '' then Exit;
  if AArgs.Path <> '' then Result:= DRagLint.Lint.Baseline.TBaseline.RepositoryRootOf(ExpandFileName(AArgs.Path));
  if Result = '' then Result:= DRagLint.Lint.Baseline.TBaseline.RootFor(if ADbPath <> '' then ADbPath else AArgs.Path);
end;

/// <summary>Shared output tail for the finding-producing commands. Applies line
/// suppressions, config (severity remap + enable/disable), and the baseline, then
/// emits the survivors as SARIF, JSON, or -- via AEmitText -- the command's own
/// text, and returns the policy exit code.</summary>
/// <param name="AArgs">Parsed CLI args (format, fail-on, baseline, config...).</param>
/// <param name="AFindings">Raw findings the command produced.</param>
/// <param name="ADefaultDisabled">Off-by-default rule ids (TLinter.DefaultDisabledRuleIds), or nil.</param>
/// <param name="AEmitText">Renders the text output for this command; called only on the text path.</param>
/// <returns>The process exit code.</returns>
/// <remarks>v0.81 review Minor: the --fail-on-absent default exit code is derived
/// from the post-ShouldKeep/baseline Survivors set computed inside this function,
/// not from the caller's raw AFindings -- so a bare command whose only matches were
/// OFF-by-default (suppressed) rules prints "0 finding(s)" AND exits 0.</remarks>
{ AScannedFiles: the files this run examined. Optional, and only review-marker-
  unused needs it -- see ApplyLineMarkers for why the finding list alone cannot
  substitute. }
{ APrimaryDb: the path of the store AStore was opened from. Needed because the
  doc-fix paths below must render under the SAME options the checker graded
  under, and "which --db is extra" is defined relative to the primary -- see
  OpenExtraStoresExcept. '' keeps the historical AArgs.DbPath behaviour. }
{ PART (B) of exception-class-unit stage 3: the CALL-SITE rewrite.

  `raise Exception.Create('...')` -> `raise EDerived.Create('...')`, plus the
  exceptions unit in the rewritten file's uses clause.

  THIS half IS a fix-it, and that is the whole reason it lives here rather than
  in `exceptions-sync`. Owner ruling 2026-08-30: a fix-it is per-finding,
  per-file, at a cursor, which is exactly what an LSP code action is -- so the
  rewrite stays on `lint --fix` and stays reachable from the IDE, while the unit
  WRITER, whose input is project-wide and whose output is one file, became its
  own verb.

  IT NEVER DERIVES A NAME. The map is read out of the exceptions unit's managed
  block, so the class this names is the one actually declared -- including a
  human's rename of a mediocre generated name. Re-deriving here would produce
  the ORIGINAL name and emit a reference to a class that no longer exists, and
  it would compile-break the project rather than fail visibly. That is why
  `exceptions-sync` must have been run first, and why saying so is the whole
  content of the note when the unit is missing.

  THE HANDLER-REDIRECTION HAZARD, and why a whole FILE is skipped for it.
  Narrowing a raise from exactly-Exception is safe for handlers: every
  `on E: Exception` still matches, and no more specific handler can lose a raise
  it was already receiving. What is NOT safe is code that tests the class
  EXACTLY -- `E.ClassType = Exception`, `E.ClassNameIs('Exception')` -- because
  that stops being true the moment the raise is narrowed. Those tests can sit
  anywhere in the unit relative to the raise, so the conservative unit of skip
  is the file, and the skip is REPORTED rather than silent. }
function BuildExceptionRewriteEdits(const AArgs: TArgs; const AStore: ISymbolStore;
  const AFindings: TArray<TLintFinding>; out AFixed: Integer;
  out ANotes: TArray<string>): TArray<TTextEdit>;
var
  Cfg      : TLintConfig                 ;
  Linter   : DRagLint.Lint.Linter.TLinter;
  Files    : TStringList                 ;
  Map      : TDictionary<string, string> ;
  UnitPath : string                      ;
  Entries  : TArray<TExcEntry>           ;
  I, J, K  : Integer                     ;
  F        : TLintFinding                ;
  E        : TTextEdit                   ;
  Lines    : TStringList                 ;
  Ln, Low  : string                      ;
  P        : Integer                     ;
  Cls      : string                      ;
  UsesDone : TStringList                 ;
  Skip     : TStringList                 ;
  { ONE TStringList per FILE, not per finding. VARINSP.PAS is 915 KB with 59
    raise sites, and re-reading plus re-splitting it once per finding meant 59
    reads of that file and 59 rebuilds of a ~28,000-entry list to answer 59
    questions about single lines. BuildAutofixEdits next door already caches
    this way; this is the same pattern, not a new idea. }
  LineCache: TObjectDictionary<string, TStringList>;

  function LinesFor(const APath: string): TStringList;
  begin
    if not LineCache.TryGetValue(APath, Result) then
    begin
      Result:= TStringList.Create;
      TSourceFile.LoadLines(Result, APath);
      LineCache.Add(APath, Result);
    end;
  end;

  { The exact-class tests that narrowing would break. Lowercased, whitespace
    squeezed, so `ClassType=Exception` and `ClassType = Exception` both hit. }
  function FileTestsExactException(const AText: string): Boolean;
  var T: string;
  begin
    T:= LowerCase(AText);
    while T.Contains('  ') do T:= StringReplace(T, '  ', ' ', [rfReplaceAll]);
    T:= StringReplace(T, ' = ', '=', [rfReplaceAll]);
    T:= StringReplace(T, '= ' , '=', [rfReplaceAll]);
    T:= StringReplace(T, ' =' , '=', [rfReplaceAll]);
    Result:= (T.Contains('classtype=exception')) or
             (T.Contains('classnameis(''exception'')'));
  end;

begin
  Result:= nil;
  AFixed:= 0;
  ANotes:= nil;
  Cfg:= LoadLintConfig(AArgs);
  if Cfg.ExceptionsUnit = '' then Exit;
  if AStore = nil then Exit;

  { Locate the exceptions unit through the index, the same way the writer does. }
  UnitPath:= '';
  for var Fid: Int64 in AStore.GetUnitFileIds do
  begin
    var P2: string:= AStore.GetFilePath(Fid);
    if SameText(TPath.GetFileNameWithoutExtension(P2), Cfg.ExceptionsUnit) and TFile.Exists(P2) then
      begin
        UnitPath:= P2;
        Break;
      end;
  end;
  if UnitPath = '' then
  begin
    ANotes:= ANotes + [Format('raise-bare-exception: %s.pas is not in this index, so no class names are known yet. ' +
      'Run `drag-lint exceptions-sync --db <db> --apply` first, reindex, then re-run this fix.', [Cfg.ExceptionsUnit])];
    Exit;
  end;
  Entries:= ParseExceptionBlock(ReadSourceFileText(UnitPath));
  if Length(Entries) = 0 then
  begin
    ANotes:= ANotes + [Format('raise-bare-exception: %s declares no generated classes yet -- run `exceptions-sync --apply` first.', [UnitPath])];
    Exit;
  end;

  Files   := TStringList.Create;
  UsesDone:= TStringList.Create;
  Skip    := TStringList.Create;
  Map     := TDictionary<string, string>.Create;
  { Lines is now an ALIAS into LineCache, never owned here -- see LinesFor. }
  LineCache:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  Linter  := DRagLint.Lint.Linter.TLinter.Create(AArgs.RulesDir);
  try
    Files.Duplicates:= dupIgnore;
    Files.Sorted:= True;
    Files.CaseSensitive:= False;
    UsesDone.Duplicates:= dupIgnore;
    UsesDone.Sorted:= True;
    UsesDone.CaseSensitive:= False;
    Skip.Duplicates:= dupIgnore;
    Skip.Sorted:= True;
    Skip.CaseSensitive:= False;
    for I:= 0 to High(Entries) do
      if (Entries[I].Key <> '') and (not Map.ContainsKey(Entries[I].Key)) then
        Map.Add(Entries[I].Key, Entries[I].Name);

    for F in AFindings do
      if SameText(F.RuleId, 'raise-bare-exception') and TFile.Exists(F.FilePath) then
        Files.Add(F.FilePath);
    if Files.Count = 0 then Exit;

    Linter.ExceptionsUnit:= Cfg.ExceptionsUnit;
    for var LItem in Files do Linter.HarvestFile(LItem);

    for F in AFindings do
    begin
      if not SameText(F.RuleId, 'raise-bare-exception') then Continue;
      if not TFile.Exists(F.FilePath) then Continue;
      if Skip.IndexOf(F.FilePath) >= 0 then Continue;

      Lines:= LinesFor(F.FilePath);
      if FileTestsExactException(Lines.Text) then
      begin
        Skip.Add(F.FilePath);
        ANotes:= ANotes + [Format('raise-bare-exception: SKIPPED %s -- it tests the exception class exactly ' +
          '(ClassType = Exception / ClassNameIs), which narrowing a raise would break.', [ExtractFileName(F.FilePath)])];
        Continue;
      end;

      { the harvested site for THIS finding: same file, same raise position }
      Cls:= '';
      for J:= 0 to High(Linter.ExcSites) do
        if (Linter.ExcSites[J].Line = F.StartLine) and (Linter.ExcSites[J].Col = F.StartCol) and
           SameText(Linter.ExcSites[J].FilePath, F.FilePath) then
        begin
          if Linter.ExcSites[J].Msg <> '' then Map.TryGetValue(Linter.ExcSites[J].Msg, Cls);
          Break;
        end;
      { no literal, or a message nothing declares yet -- leave the site alone.
        Inventing a name here is the expensive failure: it would name a class
        that does not exist. }
      if Cls = '' then Continue;

      if (F.StartLine < 1) or (F.StartLine > Lines.Count) then Continue;
      Ln := Lines[F.StartLine - 1];
      Low:= LowerCase(Ln);
      { the `Exception` token to replace is the one that opens the raise, so
        search FORWARD from the raise keyword and require the dot -- a bare
        `Exception` elsewhere on the line is not a constructor call }
      P:= PosEx('exception.', Low, Max(F.StartCol, 1));
      if P <= 0 then Continue;
      { and it must be a whole identifier, not the tail of EMyException. }
      if (P > 1) and CharInSet(Ln[P - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Continue;

      E:= Default(TTextEdit);
      E.FilePath  := F.FilePath;
      E.Kind      := tekReplaceInLine;
      E.Line      := F.StartLine;
      E.Col       := P;
      E.EndCol    := P + Length('Exception');
      E.Text      := Cls;
      { the stale-position guard the applier already honours: if the file moved
        under us, the span no longer reads 'Exception' and the edit is dropped
        rather than corrupting a line }
      E.ExpectText:= 'Exception';
      Result:= Result + [E];
      Inc(AFixed);

      if UsesDone.IndexOf(F.FilePath) < 0 then
      begin
        UsesDone.Add(F.FilePath);
        K:= -1;
        for J:= 0 to Lines.Count - 1 do
        begin
          Low:= LowerCase(Lines[J]);
          if (Pos(LowerCase(Cfg.ExceptionsUnit), Low) > 0) and
             ((Low.Contains('uses')) or (Trim(Lines[J]).StartsWith(Cfg.ExceptionsUnit, True))) then
            begin
              K:= J;
              Break;
            end;
        end;
        if K < 0 then
        begin
          var UE: TTextEdit;
          if BuildImplUsesEdit(F.FilePath, Cfg.ExceptionsUnit, Lines, UE) then Result:= Result + [UE];
        end;
      end;
    end;
  finally
    Linter.Free;
    { LineCache owns every list LinesFor handed out, including whatever Lines
      currently aliases, so Lines must NOT be freed here -- that would be a
      double free the moment doOwnsValues did its job. }
    LineCache.Free;
    Map.Free;
    Skip.Free;
    UsesDone.Free;
    Files.Free;
  end;
end;

{ A WRITE must not reach a file no project compiles.

  `lint <dir>` is a DIRECTORY WALK: TLinter.LintFolder globs *.pas/*.dpr/*.dpk
  and lints whatever it finds. `lint-all` has two filters for exactly this
  (TOwnRoots and --project, the latter added after 989 of 1414 findings turned
  out to come from source no project compiles); the per-file verb has neither.

  That asymmetry was tolerable while `lint <dir>` only REPORTED -- a finding on
  a dead file is noise a human filters. It stopped being tolerable when the same
  verb grew --fix --apply, because the output became an EDIT.

  Measured on ORM3 CLIENT 2026-08-31: 200 files in the compile closure, 284
  .pas/.dpr on disk under CLIENT\, so 84 -- 30% -- outside it, including
  `blueprint4 - copy.pas` and three `*_DELETE_SOON.pas`. A retired copy silently
  diverging from the original it was copied from is worse than leaving it alone:
  the next person to diff them sees a change nobody made deliberately.

  SCOPED TO THE WALK, AND ONLY THE WALK. An explicit `lint <file>` is the user
  POINTING at something and is never filtered -- that path must keep working for
  a file no index covers at all, which is precisely what the IDE does when it
  lints an unsaved buffer through --stand-in-for. The tool choosing files is a
  different act from the user naming one.

  OWNER RULING 2026-08-31: *"* - Copy.pas are not project members so should be
  left alone"*, and asked directly whether that meant writes only or reporting
  too, the answer was REPORTING TOO. So the walk now drops non-member FINDINGS
  as well, which is what `lint-all` has always done through TOwnRoots, and it
  NAMES what it dropped for the same reason lint-all does: a scope filter that
  reports nothing is indistinguishable from a clean codebase.

  This DOES move a number -- `lint <dir>` reports fewer findings than it used
  to. That is the intended effect and not a regression: the dropped ones were
  never this project's quality signal, and a count nobody trusts is the defect
  the owner's standing rule is about. }
{ True when this run is a DIRECTORY WALK that can be scoped: a store to define
  the closure, and a target that is a folder rather than a file the user named.
  Reads Path/InFile because that is where `lint` puts its target -- AArgs.Target
  belongs to check-unit, uses-fix and ghost-check, and reading it here once made
  the whole filter a no-op that looked installed. }
function WalkClosure(const AArgs: TArgs; const AStore: ISymbolStore;
  out AInClosure: TDictionary<string, Boolean>): Boolean;
begin
  Result    := False;
  AInClosure:= nil;
  if AStore = nil then Exit;
  var Target: string:= if AArgs.Path <> '' then AArgs.Path else AArgs.InFile;
  if (Target = '') or (not TDirectory.Exists(Target)) then Exit;
  AInClosure:= TDictionary<string, Boolean>.Create;
  for var Fid: Int64 in AStore.GetAllFileIds do
    AInClosure.AddOrSetValue(LowerCase(ExpandFileName(AStore.GetFilePath(Fid))), True);
  Result:= True;
end;

{ Drop findings the walk reached but no project compiles. Returns the survivors
  and names the files that were dropped. }
function ScopeWalkFindingsToClosure(const AArgs: TArgs; const AStore: ISymbolStore;
  const AFindings: TArray<TLintFinding>; out ADroppedFiles: TArray<string>): TArray<TLintFinding>;
var
  InClosure: TDictionary<string, Boolean>;
  Dropped  : TStringList                 ;
  F        : TLintFinding                ;
begin
  Result       := AFindings;
  ADroppedFiles:= nil;
  if not WalkClosure(AArgs, AStore, InClosure) then Exit;
  Dropped:= TStringList.Create;
  try
    Dropped.Sorted:= True;
    Dropped.Duplicates:= dupIgnore;
    Dropped.CaseSensitive:= False;
    Result:= nil;
    for F in AFindings do
      if InClosure.ContainsKey(LowerCase(ExpandFileName(F.FilePath))) then Result:= Result + [F]
      else Dropped.Add(F.FilePath);
    ADroppedFiles:= Dropped.ToStringArray;
  finally
    Dropped.Free;
    InClosure.Free;
  end;
end;

function ScopeWalkEditsToClosure(const AArgs: TArgs; const AStore: ISymbolStore;
  const AEdits: TArray<TTextEdit>; out ADroppedFiles: TArray<string>): TArray<TTextEdit>;
var
  InClosure: TDictionary<string, Boolean>;
  Dropped  : TStringList                 ;
  E        : TTextEdit                   ;
begin
  Result       := AEdits;
  ADroppedFiles:= nil;
  if Length(AEdits) = 0 then Exit;
  if not WalkClosure(AArgs, AStore, InClosure) then Exit;
  { Defence in depth. Once findings are scoped this is normally a no-op, since
    an edit is built FROM a finding -- but not every edit source is, and an
    edit is the half that writes. }
  Dropped:= TStringList.Create;
  try
    Dropped.Sorted:= True;
    Dropped.Duplicates:= dupIgnore;
    Dropped.CaseSensitive:= False;
    Result:= nil;
    for E in AEdits do
      if InClosure.ContainsKey(LowerCase(ExpandFileName(E.FilePath))) then Result:= Result + [E]
      else Dropped.Add(E.FilePath);
    ADroppedFiles:= Dropped.ToStringArray;
  finally
    Dropped.Free;
    InClosure.Free;
  end;
end;

{ Blank out comments and string literals (same length, so offsets and line
  numbers survive) so a token scan below sees only code. }
procedure BlankRange(var AText: string; AFrom, ATo: Integer);
begin
  for var I:= AFrom to ATo do
    if (AText[I] <> #10) and (AText[I] <> #13) then AText[I]:= ' ';
end;

function MaskNonCode(const AText: string): string;
var
  I, J, N: Integer;
  C, C2  : Char;
begin
  Result:= AText;
  N:= Length(AText);
  I:= 1;
  while I <= N do
  begin
    C:= AText[I];
    C2:= if I < N then AText[I + 1] else #0;
    J:= I;
    if (C = '/') and (C2 = '/') then
    begin
      while (J <= N) and (AText[J] <> #10) do Inc(J);
      BlankRange(Result, I, J - 1);
    end
    else if C = '{' then
    begin
      while (J <= N) and (AText[J] <> '}') do Inc(J);
      BlankRange(Result, I, Min(J, N));
    end
    else if (C = '(') and (C2 = '*') then
    begin
      Inc(J, 2);
      while (J < N) and not ((AText[J] = '*') and (AText[J + 1] = ')')) do Inc(J);
      J:= Min(J + 1, N);
      BlankRange(Result, I, J);
    end
    else if C = '''' then
    begin
      Inc(J);
      while (J <= N) and (AText[J] <> '''') and (AText[J] <> #10) do Inc(J);
      BlankRange(Result, I, Min(J, N));
    end;
    I:= J + 1;
  end;
end;

/// <summary>Is AIdent read or written BARE (not after a dot) inside the body of
/// a `with` statement in AText?</summary>
/// <param name="AText">Pascal source; comments and strings are ignored.</param>
/// <param name="AIdent">The identifier; compared case-insensitively.</param>
/// <returns>True when a `with ... do` body names AIdent without a qualifier.</returns>
/// <remarks>Pure and conservative: it may say True for a name that the `with`
/// target does not own (the fix is then skipped, never wrongly written). The
/// body extent is the `begin..end` block or the statement up to its `;`.</remarks>
function IdentReadBareInWith(const AText, AIdent: string): Boolean;
var
  Toks      : TMatchCollection;
  I, J, Depth: Integer;
  Tok       : string;
begin
  Result:= False;
  Toks:= TRegEx.Matches(MaskNonCode(AText), '[A-Za-z_][A-Za-z0-9_]*|[;().]');
  for I:= 0 to Toks.Count - 1 do
    if SameText(Toks[I].Value, 'with') then
    begin
      J:= I + 1;
      Depth:= 0;
      while (J < Toks.Count) and not ((Depth = 0) and SameText(Toks[J].Value, 'do')) do
      begin
        if Toks[J].Value = '(' then Inc(Depth)
        else if Toks[J].Value = ')' then Dec(Depth);
        Inc(J);
      end;
      Inc(J);
      Depth:= 0;
      while J < Toks.Count do
      begin
        Tok:= Toks[J].Value;
        if SameText(Tok, AIdent) and (Toks[J - 1].Value <> '.') then Exit(True);
        if SameText(Tok, 'begin') or SameText(Tok, 'case') or SameText(Tok, 'try') or SameText(Tok, 'asm') then Inc(Depth)
        else if SameText(Tok, 'end') then
        begin
          if Depth > 0 then Dec(Depth);
          if Depth = 0 then Break;
        end
        else if (Tok = ';') and (Depth = 0) then Break;
        Inc(J);
      end;
    end;
end;

const
  BINARY_FORM_MAGIC = 'TPF0'; // the first bytes of a binary .dfm / .fmx

{ The rename-engine finding's identifier, read from the file's own span. '' when
  the span no longer holds one. }
function NamingFixIdentifier(const AFinding: TLintFinding): string;
begin
  Result:= DRagLint.Refactor.NamingFix.ReadIdentifierAt(AFinding.FilePath, AFinding.StartLine, AFinding.StartCol, AFinding.EndCol);
end;

/// <summary>Does a BINARY form file beside the finding's unit contain the symbol
/// the naming fix is about to rename?</summary>
/// <param name="AFinding">A naming finding.</param>
/// <returns>True for method-pascalcase / type-name-prefix / field-name-prefix
/// when the sibling .dfm / .fmx starts with the binary signature `TPF0` and holds
/// the identifier (case-insensitively, as a substring: conservative).</returns>
/// <remarks>A TEXT form file is not a skip here: the rename engine rewrites its
/// `OnClick = Handler` rows with the .pas edits, and NamingFixReferencedByUnindexedForm
/// skips any other row naming the symbol. A binary one is never
/// rewritten, so the rename would not be complete and is skipped.</remarks>
function NamingFixReferencedByBinaryForm(const AFinding: TLintFinding): Boolean;
var
  Ext, FormFile, Ident, Body: string;
  Bytes: TBytes;
begin
  Result:= False;
  if not (SameText(AFinding.RuleId, 'method-pascalcase') or SameText(AFinding.RuleId, 'type-name-prefix')
       or SameText(AFinding.RuleId, 'field-name-prefix')) then Exit;
  Ident:= NamingFixIdentifier(AFinding);
  if Ident = '' then Exit;
  for Ext in ['.dfm', '.fmx'] do
  begin
    FormFile:= TPath.ChangeExtension(AFinding.FilePath, Ext);
    if not TFile.Exists(FormFile) then Continue;
    Bytes:= TSourceFile.ReadAllBytes(FormFile);
    if (Length(Bytes) < Length(BINARY_FORM_MAGIC)) or (TEncoding.ASCII.GetString(Bytes, 0, Length(BINARY_FORM_MAGIC)) <> BINARY_FORM_MAGIC) then Continue;
    Body:= TSourcePage.ByteText(Bytes);
    if ContainsText(Body, Ident) then Exit(True);
  end;
end;

/// <summary>Does a TEXT form file in the finding's folder name the symbol being
/// renamed in a row the index holds no reference for?</summary>
/// <param name="AFinding">A naming finding.</param>
/// <returns>True for method-pascalcase / type-name-prefix / field-name-prefix when
/// another .dfm / .fmx in the unit's folder holds the identifier as a whole word,
/// or the unit's own form (same base name) holds it in any row other than an
/// <c>On* = Ident</c> event row (case-insensitively).</returns>
/// <remarks>Another form (an inherited form, a form outside the .dproj) is not in
/// the index; in the unit's own form only On* rows are indexed (event-binding refs),
/// so an <c>AfterScroll = Handler</c> or <c>object X: TFoo</c> row is not. The
/// rename engine would leave such a row stale: the .pas compiles and the form dies
/// at load. Skipped, never rewritten (conservative; v162 INT 3b widened it to the
/// own form, pinned by tests\autotest\run_rules_fix_default_on.ps1 A1).</remarks>
function NamingFixReferencedByUnindexedForm(const AFinding: TLintFinding): Boolean;
var
  Ident, Dir, Own, Pattern, FormFile: string;
  Mask: string;
begin
  Result:= False;
  if not (SameText(AFinding.RuleId, 'method-pascalcase') or SameText(AFinding.RuleId, 'type-name-prefix')
       or SameText(AFinding.RuleId, 'field-name-prefix')) then Exit;
  Ident:= NamingFixIdentifier(AFinding);
  if Ident = '' then Exit;
  Dir:= TPath.GetDirectoryName(AFinding.FilePath);
  if (Dir = '') or not TDirectory.Exists(Dir) then Exit;
  Own:= TPath.GetFileNameWithoutExtension(AFinding.FilePath);
  Pattern:= '(?<![A-Za-z0-9_])' + TRegEx.Escape(Ident) + '(?![A-Za-z0-9_])';
  for Mask in ['*.dfm', '*.fmx'] do
    for FormFile in TDirectory.GetFiles(Dir, Mask) do
    begin
      var Bytes: TBytes:= TSourceFile.ReadAllBytes(FormFile);
      if (Length(Bytes) >= Length(BINARY_FORM_MAGIC)) and (TEncoding.ASCII.GetString(Bytes, 0, Length(BINARY_FORM_MAGIC)) = BINARY_FORM_MAGIC) then Continue;
      var Body: string:= TSourcePage.ByteText(Bytes);
      if not SameText(TPath.GetFileNameWithoutExtension(FormFile), Own) then
      begin
        if TRegEx.IsMatch(Body, Pattern, [roIgnoreCase]) then Exit(True);
        Continue;
      end;
      { The unit's own form: only an On* event row is an index reference (event-binding) the rename
        engine rewrites; any other row naming the symbol (AfterScroll = H, object X: TFoo) would stay stale. }
      for var Row: string in Body.Split([#10]) do
        if TRegEx.IsMatch(Row, Pattern, [roIgnoreCase])
          and not TRegEx.IsMatch(Row, '^\s*On[A-Za-z0-9_]*\s*=\s*' + TRegEx.Escape(Ident) + '\s*$', [roIgnoreCase]) then
          Exit(True);
    end;
end;
/// <summary>Is the field a field-name-prefix finding names read bare inside a
/// `with` in its own file?</summary>
/// <param name="AFinding">A naming finding.</param>
/// <returns>True only for field-name-prefix when IdentReadBareInWith holds for
/// the finding's file.</returns>
/// <remarks>The reference index holds no ref for such a read, so a rename would
/// strand it and break the build. Only the declaring file is scanned.</remarks>
function NamingFixReadBareInWith(const AFinding: TLintFinding): Boolean;
var
  Ident: string;
begin
  Result:= False;
  if not SameText(AFinding.RuleId, 'field-name-prefix') then Exit;
  Ident:= NamingFixIdentifier(AFinding);
  if (Ident = '') or not TFile.Exists(AFinding.FilePath) then Exit;
  Result:= IdentReadBareInWith(TSourcePage.ByteText(TSourceFile.ReadAllBytes(AFinding.FilePath)), Ident);
end;

type
  { What PlanMultiOwnerNaming hands back to FinalizeAndOutput. }
  TRenameOutcome = record
    Plans  : TArray<TTargetPlan>; // every plan, for the --json output
    Edits  : TArray<TTextEdit>;   // the applied targets' merged edits
    Applied: Integer;             // targets applied (added to FixCount)
    Refusal: string;              // single fix only: why nothing was renamed
  end;

{ T09 (1.51.1): the .dproj a `lint --fix --apply` compile gate builds. --project when it names an existing .dproj;
  else, for a run that renames, the project of a DB at <folder>\_D-RAG\<base>.sqlite (the IDE passes --db only) --
  a naming rename edits a declaration and every use, so it is built whenever a project can be found, as
  `rename --apply` is. '' = no gate unless --compile-gate. }
function NamingFixGateProject(const AArgs: TArgs; ARenaming: Boolean): string;
begin
  Result:= if SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') and TFile.Exists(AArgs.ProjectPath) then AArgs.ProjectPath else '';
  if (Result = '') and (AArgs.ProjectPath = '') and ARenaming then Result:= ProjectOfDb(AArgs.DbPath);
end;

{ The text of one rename-project line's index= value. }
function RenameIndexText(const AReport: TOwnerReport): string;
begin
  Result:= if AReport.Owner.Kind = okLibrary then 'library' else OwnerFreshnessText(AReport.Freshness);
end;

{ Prints one file's multi-project rename plan in the form the IDE plugin parses
  (spec criteria 8e, 11, 14): rename-owners, one rename-project per owner,
  rename-unknown per unreadable DB, rename-target per target. To stdout, or to
  stderr under --json so the JSON document stays the only thing on stdout. }
procedure EmitRenamePlan(const APlan: TMultiRenamePlan; AToStdErr: Boolean);

  procedure Emit(const ALine: string);
  var
    S: string;
  begin
    S:= StringReplace(StringReplace(ALine, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
    if AToStdErr then Writeln(ErrOutput, S) else Writeln(S);
  end;

var
  R     : TOwnerReport  ;
  TP    : TTargetPlan   ;
  U     : string        ;
  Counts: TArray<string>;
begin
  Emit(Format('rename-owners: %d of %d indexes', [Length(APlan.Discovery.Owners), APlan.Discovery.Probed]));
  for R in APlan.Owners do
    if (R.Reason = '') or (R.Owner.Kind = okLibrary) then Emit('rename-project: ' + R.Owner.SectionName + ' index=' + RenameIndexText(R))
    else Emit('rename-project: ' + R.Owner.SectionName + ' index=' + RenameIndexText(R) + ' (' + R.Reason + ')');
  for U in APlan.Discovery.Unknown do Emit('rename-unknown: ' + U);
  for TP in APlan.Targets do
    if TP.Decision = rdApply then
    begin
      Counts:= nil;
      for R in TP.Owners do Counts:= Counts + [Format('%s=%d', [R.Owner.SectionName, R.RefCount])];
      Emit(Format('rename-target: L%d %s -> %s apply %s', [TP.Target.Finding.StartLine, TP.Target.OldName, TP.NewName, string.Join(' ', Counts)]));
    end
    else Emit(Format('rename-target: L%d %s -> %s dropped %s',
      [TP.Target.Finding.StartLine, TP.Target.OldName, (if TP.NewName <> '' then TP.NewName else '?'), TP.Reason]));
end;

{ The findings of ATargets in the file APath. }
function FindingsInFile(const ATargets: TArray<TLintFinding>; const APath: string): TArray<TLintFinding>;
var
  F: TLintFinding;
begin
  Result:= nil;
  for F in ATargets do
    if SameText(F.FilePath, APath) then Result:= Result + [F];
end;

{ Spec 2026-10-13 (multi-project rename), criteria 1, 2, 9, 10, 15. Splits
  ATargets by file: a file with 2+ owning indexes, or any index that could not
  be read, is planned across EVERY owner (PlanMultiProjectRename) and printed;
  every other finding is handed back in ATargets for the unchanged
  single-store path -- a single-project unit's output is unchanged except for
  `rename-unindexed:` lines naming configured DBs that do not exist (Ruling
  14). Only an --apply run reindexes a stale owner (Ruling 12). Single-finding mode (--fix-line): one dropped target means NO rename
  edits at all and Refusal says why (criterion 9). Batch: the applied
  targets' edits are returned and counted in Applied; dropped ones are only
  reported (criterion 10). Platform for discovery: --platform, else the
  manifest's defaultPlatform. }
function PlanMultiOwnerNaming(const AArgs: TArgs; const APreferredDb: string; const ANaming: TNamingConfig;
  var ATargets: TArray<TLintFinding>): TRenameOutcome;
var
  Manifest: TIndexManifest      ;
  ManifestErr: string           ;
  Plat    : string              ;
  Files   : TStringList         ;
  Single  : TArray<TLintFinding>;
  F       : TLintFinding        ;
  Disc    : TOwnerDiscovery     ;
  Plan    : TMultiRenamePlan    ;
  TP      : TTargetPlan         ;
  Path    : string              ;
  Reasons : TArray<string>      ;
  Unindexed: TStringList        ;
  U       : string              ;
  Reindex : TFunc<string, string, Boolean>;
begin
  Result:= Default(TRenameOutcome);
  { A manifest that did not load COMPLETELY -- Load raised, or kept the
    sections that parsed and recorded LoadError -- hides owners: discovery
    would find fewer than there are and the single-store path would rename
    one project only (fix round 1, I1). Ownership is then UNKNOWN for every
    file: refused in single mode, dropped in batch, never the single path. }
  ManifestErr:= '';
  Manifest   := Default(TIndexManifest);
  try
    Manifest   := TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    ManifestErr:= Manifest.LoadError;
  except
    on E: Exception do ManifestErr:= E.Message;
  end; // try
  Plat  := if AArgs.CheckPlatform <> '' then AArgs.CheckPlatform else Manifest.Settings.DefaultPlatform;
  Single:= nil;
  Unindexed:= TStringList.Create;
  Files := TStringList.Create;
  try
    Files.CaseSensitive:= False;
    Unindexed.CaseSensitive:= False;
    for F in ATargets do
      if Files.IndexOf(F.FilePath) < 0 then Files.Add(F.FilePath);
    for Path in Files do
    begin
      if ManifestErr <> '' then
      begin
        Disc        := Default(TOwnerDiscovery);
        Disc.Unknown:= ['manifest did not load completely: ' + ManifestErr];
      end
      else Disc:= FindRenameOwners(Manifest, Plat, ExpandFileName(Path), APreferredDb);
      for U in Disc.Unindexed do
        if Unindexed.IndexOf(U) < 0 then Unindexed.Add(U);
      if (Length(Disc.Owners) < 2) and (Length(Disc.Unknown) = 0) then
      begin
        Single:= Single + FindingsInFile(ATargets, Path);
        Continue;
      end;
      { Ruling 12: only an --apply run reindexes a stale owner. A preview
        passes no callback: it writes no index, reports the owner
        index=stale and plans on its data as it is. }
      Reindex:= nil;
      if AArgs.Apply then
        Reindex:= function(AProjectFile, ADbPath: string): Boolean
          begin
            Result:= ReindexOwnerProject(AProjectFile, ADbPath, 'rename', AArgs.LibraryDbs);
          end;
      Plan:= PlanMultiProjectRename(Disc, FindingsInFile(ATargets, Path), ANaming, Reindex, RefactorLibraries(AArgs));
      EmitRenamePlan(Plan, AArgs.AsJson or SameText(AArgs.Format, 'json'));
      Result.Plans:= Result.Plans + Plan.Targets;
    end; // for
    { Ruling 14: a configured project whose DB file does not exist was not
      checked -- say so once per run, on whichever path the files took. }
    for U in Unindexed do
      if AArgs.AsJson or SameText(AArgs.Format, 'json') then Writeln(ErrOutput, 'rename-unindexed: ' + U)
      else Writeln('rename-unindexed: ' + U);
  finally
    Unindexed.Free;
    Files.Free;
  end; // try
  ATargets:= Single;

  Reasons:= nil;
  if AArgs.FixLine > 0 then
    for TP in Result.Plans do
      if TP.Decision = rdDropped then Reasons:= Reasons + [TP.Reason];
  Result.Refusal:= string.Join('; ', Reasons);
  if Result.Refusal <> '' then Exit;
  for TP in Result.Plans do
    if TP.Decision = rdApply then
    begin
      Result.Edits:= Result.Edits + TP.Edits;
      Inc(Result.Applied);
    end;
end;

{ Adds the multi-project rename fields to one --fix --json element (spec
  criterion 14): "projects" (objects with name, index, refs) and, for a dropped rename,
  "dropped_reason". Adds nothing when APlans holds no plan for AFinding --
  a single-project unit's JSON is unchanged. }
procedure AddRenameJson(AObj: TJSONObject; const APlans: TArray<TTargetPlan>; const AFinding: TLintFinding);
var
  Key  : string      ;
  RP   : TTargetPlan ;
  RO   : TOwnerReport;
  JProj: TJSONArray  ;
  JP   : TJSONObject ;
begin
  Key:= LowerCase(AFinding.FilePath) + '|' + IntToStr(AFinding.StartLine) + '|' + IntToStr(AFinding.StartCol) + '|' + LowerCase(AFinding.RuleId);
  for RP in APlans do
  begin
    if RP.Target.Key <> Key then Continue;
    JProj:= TJSONArray.Create;
    AObj.AddPair('projects', JProj);
    for RO in RP.Owners do
    begin
      JP:= TJSONObject.Create;
      JProj.AddElement(JP);
      JP.AddPair('name' , RO.Owner.SectionName);
      JP.AddPair('index', RenameIndexText(RO));
      JP.AddPair('refs' , TJSONNumber.Create(RO.RefCount));
    end;
    if RP.Decision = rdDropped then AObj.AddPair('dropped_reason', RP.Reason);
    Break;
  end; // for
end;

{ The write-time all-or-nothing guard for multi-project renames (fix round 1,
  ruling 8). The applier re-checks each edit's ExpectText and drops a stale
  one while writing the rest -- for a rename that crosses projects that is a
  half-rename. So, just before --apply writes, GuardPlansAtWrite turns every
  applied plan whose edit set went stale into dropped -- and in single mode
  (--fix-line, criterion 9) EVERY applied plan of the run once any one is
  (T5). The survivors' edits replace ARename.Edits, `rename-dropped-at-write:`
  is printed per stale plan (stderr under --json), AFixCount loses every
  dropped plan, and in single mode the refusal is set. }
procedure GuardRenameWrites(const AArgs: TArgs; var ARename: TRenameOutcome; var AFixCount: Integer);
var
  I      : Integer        ;
  Was    : TArray<Boolean>;
  Notes  : TArray<string> ;
  Note   : string         ;
  Dropped: Integer        ;
  Reasons: TArray<string> ;
begin
  { A refused single fix already writes no rename edit; its rdApply plans
    must not be put back. }
  if ARename.Refusal <> '' then Exit;
  SetLength(Was, Length(ARename.Plans));
  for I:= 0 to High(ARename.Plans) do Was[I]:= ARename.Plans[I].Decision = rdApply;
  Dropped:= GuardPlansAtWrite(ARename.Plans, AArgs.FixLine > 0, ARename.Edits, Notes);
  for Note in Notes do
    if AArgs.AsJson or SameText(AArgs.Format, 'json') then Writeln(ErrOutput, 'rename-dropped-at-write: ' + Note)
    else Writeln('rename-dropped-at-write: ' + Note);
  Dec(AFixCount, Dropped);
  Dec(ARename.Applied, Dropped);
  Reasons:= nil;
  if AArgs.FixLine > 0 then
    for I:= 0 to High(ARename.Plans) do
      if Was[I] and (ARename.Plans[I].Decision = rdDropped) then Reasons:= Reasons + [ARename.Plans[I].Reason];
  ARename.Refusal:= string.Join('; ', Reasons);
end;

procedure EmitFindingsDoc(const AArgs: TArgs; const ADoc: string);
begin
  if AArgs.Output = '' then Writeln(ADoc)
  else
  begin
    WriteOutputFile(AArgs.Output, ADoc + sLineBreak);
    Writeln(ErrOutput, 'drag-lint: findings written to ' + AArgs.Output);
  end;
end;

{ The same for a document that comes in pieces: a report of half a gigabyte is never one string. }
procedure EmitFindingsPieces(const AArgs: TArgs; const ASource: TTextSource);
begin
  if AArgs.Output = '' then
  begin
    ASource(procedure(const APiece: string) begin Write(APiece); end);
    Writeln;
    Exit;
  end;
  WriteOutputFile(AArgs.Output, procedure(const AEmit: TTextEmit)
    begin
      ASource(AEmit);
      AEmit(sLineBreak);
    end);
  Writeln(ErrOutput, 'drag-lint: findings written to ' + AArgs.Output);
end;

type
  { A JSON array written row by row: the text JsonDocText gives for the whole array, without the array. }
  TJsonRowWriter = class
  strict private
    FEmit: TTextEmit;
    FRows: Integer  ;
  public
    constructor Create(const AEmit: TTextEmit);
    { Writes ARow and frees it. }
    procedure Add(ARow: TJSONObject);
    procedure Finish;
  end;

constructor TJsonRowWriter.Create(const AEmit: TTextEmit);
begin
  inherited Create;
  FEmit:= AEmit;
end;

procedure TJsonRowWriter.Add(ARow: TJSONObject);
const
  OPENING = '[' + sLineBreak;
  CLOSING = sLineBreak + ']';
begin
  var One: TJSONArray:= TJSONArray.Create;
  try
    One.AddElement(ARow);
    var Text: string:= JsonDocText(One);
    FEmit((if FRows = 0 then OPENING else ',' + sLineBreak) + Copy(Text, Length(OPENING) + 1, Length(Text) - Length(OPENING) - Length(CLOSING)));
    Inc(FRows);
  finally
    One.Free;
  end;
end;

procedure TJsonRowWriter.Finish;
begin
  if FRows > 0 then
  begin
    FEmit(sLineBreak + ']');
    Exit;
  end;
  var Empty: TJSONArray:= TJSONArray.Create;
  try
    FEmit(JsonDocText(Empty));
  finally
    Empty.Free;
  end;
end;
{ The text answer of lint and lint-project: one line per finding, then the count. It goes where EmitFindingsDoc puts the
  document; until 2.9 --output was ignored without --json. }
function FindingsTextEmitter(const AArgs: TArgs): TProc<TArray<TLintFinding>>;
begin
  Result:= procedure(ASurv: TArray<TLintFinding>)
    begin
      var Text: TStringBuilder:= TStringBuilder.Create;
      try
        for var F: TLintFinding in ASurv do
          Text.AppendLine(Format('%s:%d:%d  [%s] %s: %s', [F.FilePath, F.StartLine, F.StartCol, F.Severity, F.RuleId, F.Message]));
        Text.Append(Format('%d finding(s)', [Length(ASurv)]) + RuleSkipSummarySuffix);
        EmitFindingsDoc(AArgs, Text.ToString);
      finally
        Text.Free;
      end;
    end;
end;

function ComplianceToJson(const ALabels: TComplianceLabels; AAlways: Boolean): TJSONObject;
  function Arr(const AIds: TArray<string>): TJSONArray;
  var S: string;
  begin
    Result:= TJSONArray.Create;
    for S in AIds do Result.Add(S);
  end;
begin
  if ALabels.IsEmpty and (Length(ALabels.Owasp) = 0) and not AAlways then Exit(nil);
  Result:= TJSONObject.Create;
  Result.AddPair('cwe'  , Arr(ALabels.Cwe  ));
  Result.AddPair('cert' , Arr(ALabels.Cert ));
  Result.AddPair('misra', Arr(ALabels.Misra));
  Result.AddPair('weak' , Arr(ALabels.Weak ));
  Result.AddPair('owasp', Arr(ALabels.Owasp));
end;

function EmitRefusedPreview(const AVerb, ATarget, ACode, AReason: string): Integer;
begin
  var P: TRefactorPreview:= TRefactorPreview.Make(AVerb, ATarget, PreviewApplyCmdOfProcess);
  P.Refuse(ACode, AReason);
  Result:= EmitPreview(P);
end;

{ 2.4 DLAUTOFIX24: the FixOwnerKey of every targeted finding an edit of AEdits belongs to -- an OWNED edit names
  its finding; an unowned one (naming, doc-drift, raise-bare-exception, the per-file fixers) is matched by
  (file, line) to the fixable findings, as the --json rows have always done. }
{ The files are written, without a build: says so and names the backups. }
procedure SayUnbuilt(const ALoose: TLooseCheck; ABackup: Boolean);
begin
  for var Line: string in ALoose.WrittenLines(ABackup) do Writeln(ErrOutput, 'drag-lint: ' + Line);
end;

{ How many edits repeat an earlier one: a parameter is reported at its declaration and at its implementation, and each finding plans
  the whole rename. The writer finds the second one done already and counts it as skipped, but nothing is left out. }
function RepeatedEdits(const AEdits: TArray<TTextEdit>): Integer;
begin
  Result:= 0;
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Edit: TTextEdit in AEdits do
      if (Edit.Kind = tekReplaceInLine) and (Edit.ExpectText <> '') and not SameText(Edit.ExpectText, Edit.Text) and
        not Seen.TryAdd(Format('%s|%d|%d|%d|%s', [LowerCase(Edit.FilePath), Edit.Line, Edit.Col, Edit.EndCol, Edit.Text]), True) then Inc(Result);
  finally
    Seen.Free;
  end;
end;

{ How many multi-project renames were planned and then dropped. }
function DroppedRenames(const APlans: TArray<TTargetPlan>): Integer;
begin
  Result:= 0;
  for var Plan: TTargetPlan in APlans do
    if Plan.Decision = rdDropped then Inc(Result);
end;

{ 2.12 FMT312: the files a fix is about to rewrite, for undo-change. }
function FilesOfEdits(const AEdits: TArray<TTextEdit>): TArray<TDfmwOutput>;
begin
  var Files: TArray<string>:= nil;
  for var Edit: TTextEdit in AEdits do
    Files:= Files + [Edit.FilePath];
  Result:= FilesBefore(Files);
end;


function FixEditedKeys(const AEdits: TArray<TTextEdit>; const ATargeted: TArray<TLintFinding>): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var LineKeys: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Ed: TTextEdit in AEdits do
      if Ed.Owner <> '' then Result.AddOrSetValue(Ed.Owner, True)
      else LineKeys.AddOrSetValue(LowerCase(Ed.FilePath) + '|' + IntToStr(Ed.Line), True);
    for var F: TLintFinding in ATargeted do
      if IsFixableRule(F.RuleId) and LineKeys.ContainsKey(LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine)) then
        Result.AddOrSetValue(FixOwnerKey(F), True);
  finally
    LineKeys.Free;
  end;
end;

{ 2.4 DLAUTOFIX24: fills the tier of every targeted finding no net marked before the fixers ran, from what the
  fixers returned. An edit -> certain. Deferred: superseded_by the precedence winner whose edit covers the same
  lines (2.1a), else certain (the next pass writes it). Declined at write -> possible / stale-edit. A dropped
  multi-project rename -> possible / cross-project-*. A refused rename -> possible / no-library or not-proved.
  Any other fixable finding without an edit -> possible / ReasonForUnfixed. A rule without a fix -> none.
  Returns how many deferred findings were superseded (they are not reported as deferred). }
{ 2.4 DLAUTOFIX24: the precedence winner (2.1a) whose edit covers AFinding's lines; '' when none did. }
function SupersedingRule(const AFinding: TLintFinding; const ATargeted: TArray<TLintFinding>; AEdited: TDictionary<string, Boolean>): string;
begin
  Result:= '';
  var Winners: TArray<string>:= FixPrecedenceWinners(AFinding.RuleId);
  if Length(Winners) = 0 then Exit;
  for var G: TLintFinding in ATargeted do
    if MatchText(G.RuleId, Winners) and SameText(G.FilePath, AFinding.FilePath) and (G.StartLine <= Max(AFinding.EndLine, AFinding.StartLine))
       and (Max(G.EndLine, G.StartLine) >= AFinding.StartLine) and AEdited.ContainsKey(FixOwnerKey(G)) then Exit(G.RuleId);
end;

{ 2.4 DLAUTOFIX24: the possible_reason of a fixable finding that got no edit: a dropped multi-project rename, a refused
  rename proof (no-library / not-proved), else ReasonForUnfixed. }
function UnfixedReason(const AFinding: TLintFinding; const APlans: TArray<TTargetPlan>; const ARefusals: TArray<string>): string;
begin
  Result:= '';
  if IsNamingFixRule(AFinding.RuleId) then
  begin
    var PlanKey: string:= LowerCase(AFinding.FilePath) + '|' + IntToStr(AFinding.StartLine) + '|' + IntToStr(AFinding.StartCol) + '|' +
      LowerCase(AFinding.RuleId);
    for var RP: TTargetPlan in APlans do
      if (RP.Target.Key = PlanKey) and (RP.Decision = rdDropped) then Result:= ReasonOfDroppedRename(RP.Reason);
    if (Result = '') and (Length(ARefusals) > 0) then
    begin
      Result:= ReasonOfRefusal(ARefusals[0]);
      for var N: string in ARefusals do
        if (AFinding.SymbolName <> '') and ContainsText(N, '"' + AFinding.SymbolName + '"') then Result:= ReasonOfRefusal(N);
    end;
  end;
  if Result = '' then Result:= ReasonForUnfixed(AFinding, IsNamingFixRule(AFinding.RuleId));
end;

function ResolveFixTiers(const ABook: IFixTierBook; const ATargeted: TArray<TLintFinding>; AEdited: TDictionary<string, Boolean>;
  const ADeferred, ADeclined: TArray<string>; const APlans: TArray<TTargetPlan>; const ARefusals: TArray<string>): Integer;
var
  Row: TFixTierRow;
begin
  Result:= 0;
  for var F: TLintFinding in ATargeted do
  begin
    var Owner: string:= FixOwnerKey(F); { edits are known by line, }
    var RowKey: string:= FixTierKey(F);   { rows by finding }
    { deferred / declined before AEdited: its (file, line) match also hits a finding whose OWN edit was withheld
      when another fix's unowned edit sits on its line }
    if ABook.TryGet(RowKey, Row) and (Row.Tier <> '') then Continue; { a pre-fix net marked it }
    if not IsFixableRule(F.RuleId) then
      ABook.Mark(RowKey, FIX_TIER_NONE, '')
    else if MatchText(Owner, ADeferred) then
    begin
      var Winner: string:= SupersedingRule(F, ATargeted, AEdited);
      if Winner = '' then ABook.Mark(RowKey, FIX_TIER_CERTAIN, '')
      else
      begin
        ABook.Supersede(RowKey, Winner);
        Inc(Result);
      end;
    end
    else if MatchText(Owner, ADeclined) then
      ABook.Mark(RowKey, FIX_TIER_POSSIBLE, REASON_STALE_EDIT)
    else if AEdited.ContainsKey(Owner) then
      ABook.Mark(RowKey, FIX_TIER_CERTAIN, '')
    else
      ABook.Mark(RowKey, FIX_TIER_POSSIBLE, UnfixedReason(F, APlans, ARefusals));
  end;
end;

{ MSG312: gives every finding whose edits CheckLooseFiles held back its reason in the tier book. The edits of some fixers carry no
  owner: they belong to the finding on their line. pEdits = the edits before the check. Answers the number of findings. }
function MarkHeldFixes(const pBook: IFixTierBook; const pTargeted: TArray<TLintFinding>; const pEdits: TArray<TTextEdit>; const pLoose: TLooseCheck): Integer;
begin
  Result:= 0;
  if pLoose.Held = nil then Exit;
  var Before: TDictionary<string, Boolean>:= FixEditedKeys(pEdits, pTargeted);
  var After: TDictionary<string, Boolean>:= FixEditedKeys(pLoose.Edits, pTargeted);
  try
    for var F: TLintFinding in pTargeted do
    begin
      var Owner: string:= FixOwnerKey(F);
      if not Before.ContainsKey(Owner) or After.ContainsKey(Owner) then Continue;
      var Reason: string:= pLoose.ReasonOf(Owner);
      if Reason = '' then Reason:= pLoose.ReasonOf('');
      if Reason = '' then Continue;
      pBook.Mark(FixTierKey(F), FIX_TIER_POSSIBLE, Reason);
      Inc(Result);
    end;
  finally
    After.Free;
    Before.Free;
  end;
end;

{ 2.4 DLAUTOFIX24: the one summary line of the tiers -- `fix: N certain (applied|dry run), M possible
  (<reason>=k, ...), K suggestion` (none and superseded rows are not counted).
  2.10: a certain fix that this pass leaves for the next one is not called applied: `2 certain (1 applied, 1 left for the next --fix run)`,
  nor is one the compile gate refused or took back: AWrite is what the write left in the files, so the line is made after it.
  A possible fix has an edit only when the run asked for it (--fix-rule): the end of the line says what became of those. }
function FixTierSummaryLine(const ABook: IFixTierBook; const ATargeted: TArray<TLintFinding>; const ADeferred: TArray<string>; AApply: Boolean;
  const AWrite: TFixWrite; const AEdits: TArray<TTextEdit>): string;
var
  Row        : TFixTierRow;
  ByState    : TFixWriteCounts;
  PossibleBy : TFixWriteCounts;
begin
  ByState:= Default(TFixWriteCounts);
  PossibleBy:= Default(TFixWriteCounts);
  var PossibleWritten: Integer:= 0;
  var Certain:= 0;
  var Waiting:= 0;
  var Possible:= 0;
  var Suggest:= 0;
  var Edited: TDictionary<string, Boolean>:= FixEditedKeys(AEdits, ATargeted);
  var Reasons: TStringList:= TStringList.Create;
  try
    Reasons.Sorted:= True;
    for var F: TLintFinding in ATargeted do
    begin
      ABook.TryGet(FixTierKey(F), Row);
      if Row.Tier = FIX_TIER_CERTAIN then
      begin
        Inc(Certain);
        if WaitsForNextPass(F) or MatchText(FixOwnerKey(F), ADeferred) then Inc(Waiting)
        else Inc(ByState[AWrite.StateOf(F.FilePath)]);
      end
      else if Row.Tier = FIX_TIER_SUGGESTION then Inc(Suggest)
      else if Row.Tier = FIX_TIER_POSSIBLE then
      begin
        Inc(Possible);
        if Edited.ContainsKey(FixOwnerKey(F)) and not MatchText(FixOwnerKey(F), ADeferred) then
        begin
          Inc(PossibleWritten);
          Inc(PossibleBy[AWrite.StateOf(F.FilePath)]);
        end;
        var I: Integer:= Reasons.IndexOf(Row.Reason);
        if I < 0 then I:= Reasons.AddObject(Row.Reason, TObject(0));
        Reasons.Objects[I]:= TObject(NativeInt(Reasons.Objects[I]) + 1);
      end;
    end;
    var Parts: TArray<string>:= nil;
    for var I:= 0 to Reasons.Count - 1 do Parts:= Parts + [Format('%s=%d', [Reasons[I], NativeInt(Reasons.Objects[I])])];
    Result:= Format('fix: %d certain (%s), %d possible%s, %d suggestion', [Certain,
      if AApply then FixWriteText(ByState, Waiting, AWrite) else 'dry run',
      Possible, if Length(Parts) = 0 then '' else ' (' + string.Join(', ', Parts) + ')', Suggest]);
    if AApply and (PossibleWritten > 0) then Result:= Result + '; possible fixes of this run: ' + FixWriteText(PossibleBy, 0, AWrite);
  finally
    Reasons.Free;
    Edited.Free;
  end;
end;

{ 2.4 DLAUTOFIX24: the command that carries its own proof for a possible row -- a rename plan for a naming rule,
  the single on-request fix for an IfThen arm; '' when there is none to name. }
function FixPossibleCommand(const AStore: ISymbolStore; const ANaming: TNamingConfig; const AFinding: TLintFinding;
  const ARow: TFixTierRow; const ADb: string): string;
begin
  Result:= '';
  if SameText(ARow.Reason, REASON_ARM_EVALUATION) or MatchText(ARow.Reason, [REASON_RESULT_MAY_DIFFER, REASON_TEXT_MAY_BE_WANTED]) then
    Exit(Format('drag-lint lint "%s" --db "%s" --fix --fix-line %d --fix-rule %s', [AFinding.FilePath, ADb, AFinding.StartLine, AFinding.RuleId]));
  if (AStore = nil) or not IsNamingFixRule(AFinding.RuleId) then Exit;
  for var T: TNamingTarget in DRagLint.Refactor.NamingFix.BuildNamingTargets(AStore, [AFinding], ANaming) do
    if Length(T.Candidates) > 0 then
      Exit(Format('drag-lint rename --kind symbol --name %s --to %s --plan --db "%s"',
        [if T.QName <> '' then T.QName else T.OldName, T.Candidates[0], ADb]));
end;

{ 2.4 DLAUTOFIX24: `lint / lint-all --fix --diff` -- a unified diff of the edits a --apply would write (the certain
  tier only: nothing else reaches the edit set), then a `possible:` section (file:line rule reason, and the command
  that carries its own proof) and a `suggestion:` section. Writes nothing. }
procedure EmitFixDiff(const AEdits: TArray<TTextEdit>; const ATargeted: TArray<TLintFinding>; const ABook: IFixTierBook;
  const AStore: ISymbolStore; const ANaming: TNamingConfig; const ADb: string);
var
  Row: TFixTierRow;
begin
  var P: TRefactorPreview:= TRefactorPreview.Make('lint', 'fix', '');
  PreviewAddEdits(P, AEdits);
  if P.IsRefused then Writeln(Format('diff: refused (%s) -- %s', [P.Refusal.Code, P.Refusal.Reason]));
  for var PF: TPreviewFile in P.Files do
  begin
    Writeln('--- ' + PF.Path);
    Writeln('+++ ' + PF.Path);
    for var H: TPreviewHunk in PF.Hunks do
    begin
      Writeln(Format('@@ -%d,%d +%d,%d @@', [H.OldStart, H.OldLines, H.NewStart, H.NewLines]));
      Writeln(H.Text);
    end;
  end;
  var Header: Boolean:= False;
  for var F: TLintFinding in ATargeted do
  begin
    ABook.TryGet(FixTierKey(F), Row);
    if Row.Tier <> FIX_TIER_POSSIBLE then Continue;
    if not Header then Writeln('possible:');
    Header:= True;
    var Cmd: string:= FixPossibleCommand(AStore, ANaming, F, Row, ADb);
    Writeln(Format('  %s:%d %s %s%s', [F.FilePath, F.StartLine, F.RuleId, Row.Reason, if Cmd = '' then '' else '  -> ' + Cmd]));
  end;
  Header:= False;
  for var F: TLintFinding in ATargeted do
  begin
    ABook.TryGet(FixTierKey(F), Row);
    if Row.Tier <> FIX_TIER_SUGGESTION then Continue;
    if not Header then Writeln('suggestion:');
    Header:= True;
    Writeln(Format('  %s:%d %s -- %s', [F.FilePath, F.StartLine, F.RuleId, SuggestionTextOf(F.RuleId)]));
  end;
end;

{ 2.4 PREVIEWJSON24: the tier rows a --preview-json carries as notes: every targeted finding whose fix is possible or a suggestion. }
procedure PreviewAddTierNotes(var pPreview: TRefactorPreview; const pTargeted: TArray<TLintFinding>; const pBook: IFixTierBook);
var
  Row : TFixTierRow;
  Note: TPreviewNote;
begin
  for var F: TLintFinding in pTargeted do
  begin
    pBook.TryGet(FixTierKey(F), Row);
    if (Row.Tier <> FIX_TIER_POSSIBLE) and (Row.Tier <> FIX_TIER_SUGGESTION) then Continue;
    Note:= Default(TPreviewNote);
    Note.FilePath:= F.FilePath;
    Note.Line:= F.StartLine;
    Note.Rule:= F.RuleId;
    Note.FixTier:= Row.Tier;
    if Row.Tier = FIX_TIER_POSSIBLE then Note.Reason:= Row.Reason else Note.Suggestion:= SuggestionTextOf(F.RuleId);
    pPreview.Notes:= pPreview.Notes + [Note];
  end;
end;

// 1.52 BK-VERIFY: the rename test seam (DRAGLINT_RENAME_TEST_UNGATED=1, every edit under C:\TEMP / %TEMP% / the
// system temp folder) also lifts the B23 no-project refusal: the seam exists for the guards older than the gate,
// whose fixtures have no .dproj and do not compile. Off the seam B23 is unchanged.
function FixEditsUnderTestSeam(const pEdits: TArray<TTextEdit>): Boolean;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED') = '1';
  for var Ed in pEdits do
    if Result and not IsUnderTemp(Ed.FilePath) then Result:= False;
end;

const
  NOTE_WITHOUT_INDEX = 'drag-lint: note: checked without an index: rules that need the whole project did not run; --db <index.sqlite> adds them.';
  NOTE_NOT_IN_INDEX  = 'drag-lint: note: %s does not hold this file: rules that need the whole project did not run for it.';

{ MSG312: the note of a one-file --fix on the rules it cannot repair; their full list has more than a hundred names. }
function LintAllOnlyNote(const pRules: TArray<string>): string;
const
  NAMED = 3;
var
  Names: TStringList;
begin
  Names:= TStringList.Create(dupIgnore, True, False);
  try
    Names.AddStrings(pRules);
    Result:= Format('drag-lint: note: --fix on one file leaves out the %d rule(s) that only lint-all judges (such as %s) ' +
      'and review-marker-unused on a dl:ok naming one of them; lint-all --fix repairs those.',
      [Names.Count, string.Join(', ', Copy(Names.ToStringArray, 0, NAMED))]);
  finally
    Names.Free;
  end;
end;

{ MSG312: how CheckLooseFiles looks at the files of this run. }
function LooseOptionsOf(const pArgs: TArgs): TLooseOptions;
begin
  Result.Unbuilt := pArgs.NoCompileGate;
  Result.Platform:= pArgs.CheckPlatform;
  Result.RsVars  := pArgs.CycleRsVars;
end;

{ One taint path as the --json `path` array: hop 0 = source, last = sink. Shared by `path` and
  each entry of `paths` (TAINTDEDUP 1.52). }
function TaintPathToJson(const pPath: TArray<TLintLocation>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Hop: TLintLocation in pPath do
  begin
    var JHop: TJSONObject:= TJSONObject.Create;
    JHop.AddPair('file_path', Hop.FilePath);
    JHop.AddPair('line'     , TJSONNumber.Create(Hop.Line));
    JHop.AddPair('col'      , TJSONNumber.Create(Hop.Col ));
    JHop.AddPair('routine'  , Hop.Routine);
    JHop.AddPair('note'     , Hop.Note);
    Result.AddElement(JHop);
  end;
end;

/// <summary>NEWONLY-CYCLE (1.70): the circular-uses findings `lint` shows on the units lint-all does not name -- every
/// unit of a reported cycle except its first.</summary>
/// <param name="AFindings">The findings lint-all reports; only circular-uses is read.</param>
/// <param name="AStore">The project index; nil returns nothing.</param>
/// <returns>One finding per unit, at the line `lint FILE` reports it on; empty when no cycle is reported.</returns>
/// <remarks>For --write-baseline only: the IDE's "new only" view filters the per-file findings with the baseline
/// lint-all wrote.</remarks>
function CycleMemberFindings(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore): TArray<TLintFinding>; forward;

/// <summary>LINTSCOPE23: the per-unit circular-uses findings `lint FILE` would report on the OTHER units of each
/// reported cycle, kept only where the finding's line carries a circular-uses review (dl:ok or drag-lint:ignore).</summary>
/// <param name="AFindings">lint-all's findings before the marker pass; its circular-uses findings name the cycles.</param>
/// <param name="AStore">The project index; nil returns nothing.</param>
/// <returns>One finding per reviewed non-anchor unit, at the line and with the message `lint FILE` uses; empty when
/// no cycle is reported or no member carries a review.</returns>
/// <remarks>lint-all reports a cycle once, at its anchor unit, so without these a review on any other unit of the
/// cycle matched nothing there and was called review-marker-unused -- while `lint FILE` on that unit needed it
/// (and lint-all --fix would delete it). Fed to the marker pass, each is suppressed by a verifying review (marker
/// used), or re-reported with review-marker-stale when the review does not verify: what `lint FILE` reports on that
/// line. A unit WITHOUT a review adds nothing, so lint-all keeps one finding per cycle (H2). Where the anchor's own
/// review verifies, `lint FILE` drops the member finding and so does this (marker unused in both scopes).</remarks>
function ReviewedCycleMemberFindings(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore): TArray<TLintFinding>; forward;

{ Is pFinding part of the answer to --rule pIds (one id or a,b; '' = every rule)? A finding of a listed rule is, and so is what a
  review-marker rule says about a marker that names one. }
function AskedFor(const pFinding: TLintFinding; const pIds: string): Boolean;
begin
  var Ids: TArray<string>:= pIds.Split([',']);
  Result:= (pIds = '') or MatchText(pFinding.RuleId, Ids);
  if Result or not StartsText('review-marker-', pFinding.RuleId) then Exit;
  for var Id: string in Ids do
    if ContainsText(pFinding.Message, '"' + Id + '"') then Exit(True);
end;

const
  CAPTURE_ALL = '*';

var
  GCaptureRule: string; { FindingsOfRule: the rule (CAPTURE_ALL: every one) whose findings FinalizeAndOutput hands over; '' = no such run }
  GCaptured   : TRuleFindings;

function FindingsOfRule(const AArgs: TArgs; const AFile, ARule: string): TRuleFindings;
begin
  var Run: TArgs:= AArgs;
  Run.Command:= 'lint';
  Run.Path:= AFile;
  Run.Rule:= ARule;
  Run.Target:= '';
  Run.InFile:= '';
  Run.FixRule:= '';
  Run.FixLine:= 0;
  Run.Fix:= False;
  Run.Apply:= False;
  Run.AsJson:= True;
  Run.Quiet:= True;
  GCaptured:= Default(TRuleFindings);
  GCaptureRule:= ARule;
  try
    DoLint(Run);
  finally
    GCaptureRule:= '';
  end;
  Result:= GCaptured;
  { the rules of a form file run in lint-all only }
  if (Length(Result.Findings) = 0) and MatchText(ExtractFileExt(AFile), ['.dfm', '.fmx']) then Result.Judged:= False;
end;

{ The unit of a form file, '' when AFile is none or has none. }
function UnitOfFormFile(const AFile: string): string;
begin
  Result:= '';
  if not MatchText(ExtractFileExt(AFile), ['.dfm', '.fmx']) then Exit;
  var UnitFile: string:= ChangeFileExt(AFile, '.pas');
  if TFile.Exists(UnitFile) then Result:= UnitFile;
end;

{ The rules of a form run with its unit: what they report for the form file itself, without AKnown (found in the form file already). }
function FormFindingsOfUnit(const AArgs: TArgs; const AForm, AUnit: string; const AKnown: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  Result:= nil;
  var Run: TArgs:= AArgs;
  Run.Path:= AUnit;
  Run.InFile:= '';
  Run.Quiet:= True;
  Run.VerifyEdits:= False;
  Run.CompileGate:= False;
  GCaptured:= Default(TRuleFindings);
  var Outer: string:= GCaptureRule;
  GCaptureRule:= CAPTURE_ALL;
  try
    if DoLint(Run) <> 0 then Exit;
  finally
    GCaptureRule:= Outer;
  end;
  for var F: TLintFinding in GCaptured.Findings do
    if SameText(ExpandFileName(F.FilePath), ExpandFileName(AForm)) then
    begin
      var Known: Boolean:= False;
      for var K: TLintFinding in AKnown do
        Known:= Known or ((K.StartLine = F.StartLine) and (K.StartCol = F.StartCol) and SameText(K.RuleId, F.RuleId));
      if not Known then Result:= Result + [F];
    end;
end;

function FinalizeAndOutput(const AArgs: TArgs; AFindings: TArray<TLintFinding>; const ADefaultDisabled: TArray<string>; const AEmitText: TProc<TArray<TLintFinding>>;
  const AStore: ISymbolStore = nil; const AScannedFiles: TArray<string> = nil;
  const APrimaryDb: string = ''; const AWalkSkipped: TArray<string> = nil;
  const AUnjudgedRules: TArray<string> = nil; AMarkerUnion: TMarkerUnion = nil; const AOwnFilter: IOwnFilter = nil;
  const AHintChangedSince: string = ''; const ARunNoteRows: TFunc<TArray<TJSONObject>> = nil): Integer;
var
  Cfg      : TLintConfig         ;
  Survivors: TArray<TLintFinding>;
  F        : TLintFinding        ;
  MF       : TLintFinding        ;
  IsDefDis : Boolean             ;
  DId      : string              ;
  JArr     : TJSONArray          ;
  JObj     : TJSONObject         ;
  RemeasuredSeen: Integer        ; { NOISEFIX-167: review-marker-remeasured hints before the config filter }
  EdgeCensus: TEdgeCensus        ; { 2.2 LSPLINT: which call edges this run read (guards 1 and 3) }

  { FPFIX25-8: the rules a `lint-all` over this store CANNOT evaluate, so a dl:ok naming one is not judged unused.
    unit-used-by-no-unit grades the units a program file (.dpr) lists; a folder index with no .dpr never runs it
    (236 of 559 DLT.Area.* manifests carried a marker for it and read unused). The taint rules find nothing in an engine
    copy without rules\taint-*.json. A project rule that runs only when it is asked for did not run (2.11). nil elsewhere. }
  function RulesNotEvaluableHere: TArray<string>;
  begin
    Result:= nil;
    if (not Assigned(AStore)) or not SameText(AArgs.Command, 'lint-all') then Exit;
    Result:= TTaintRules.RulesWithoutCatalogue + ProjectRulesNotAsked(AArgs, Cfg);
    if not StoreHasProgramFile(AStore) then Result:= Result + [PROGRAM_FILE_RULES[0], PROGRAM_FILE_RULES[1], PROGRAM_FILE_RULES[2]];
  end;

  { NOISEFIX-167: True when the rule a review-marker-unused hint is about (its message names
    it as `dl:ok marker for "<id>"`) is kept by this run's config. A hint whose rule cannot be
    read from the message is kept, as before. AOffByDefaultOnly: only a rule that is OFF by default counts as not kept. }
  function MarkerRuleKeptByRun(const AMsg: string; AOffByDefaultOnly: Boolean): Boolean;
  begin
    Result:= True;
    var P1: Integer:= Pos('"', AMsg);
    if P1 = 0 then Exit;
    var P2: Integer:= PosEx('"', AMsg, P1 + 1);
    if P2 <= P1 + 1 then Exit;
    var MRule: string:= Copy(AMsg, P1 + 1, P2 - P1 - 1);
    var MDefDis: Boolean:= MatchText(MRule, ADefaultDisabled) and not GRunTargetGate.ForcesOn(MRule);
    Result:= (AOffByDefaultOnly and not MDefDis) or Cfg.ShouldKeep(MRule, MDefDis);
  end;

  { team-export: the run goes into a bundle instead of a report. An accepted finding counts under the same filter as an open one. }
  function HandOverRun(const AAccepted: TArray<TLintFinding>; const ARoot: string): Integer;
  begin
    var Run: TTeamExportRun:= Default(TTeamExportRun);
    Run.DbPath:= if APrimaryDb <> '' then APrimaryDb else AArgs.DbPath;
    Run.ProjectFile:= IfdefProjectFile(AArgs, Run.DbPath);
    Run.Root:= ARoot;
    Run.Open:= Survivors;
    for var Item: TLintFinding in AAccepted do
    begin
      var OffByDefault: Boolean:= MatchText(Item.RuleId, ADefaultDisabled) and not GRunTargetGate.ForcesOn(Item.RuleId);
      if GRunTargetGate.Drops(Item.RuleId) or not Cfg.ShouldKeep(Item.RuleId, OffByDefault)
         or DRagLint.Lint.GeneratedCode.DropForGeneratedCode(Item.RuleId, Item.FilePath, Item.StartLine) then Continue;
      MF:= Item;
      MF.Severity:= Cfg.ApplySeverity(Item.RuleId, Item.Severity);
      Run.Accepted:= Run.Accepted + [MF];
    end;
    Run.Config:= Cfg;
    Run.RulesDir:= AArgs.RulesDir;
    Run.TargetCompiler:= GRunTargetGate.Target;
    for var Info: TRuleInfo in TRuleCatalog.BuildCatalog(AArgs.RulesDir, '', False) do
      if not GRunTargetGate.Drops(Info.Id) and Cfg.ShouldKeep(Info.Id, not RuleActiveAtRunTarget(Info)) then
        Run.Rules:= Run.Rules + [Info.Id];
    Run.HasLibrary:= (Length(AArgs.LibraryDbs) = 0) or not SameText(AArgs.LibraryDbs[0], 'none');
    Run.EdgeMode:= EdgeCensus.Mode; { 2.2 LSPLINT guard 3: the bundle and pr-report know which edges the run read }
    Run.FactsCoverage:= EdgeCensus.CoveragePct;
    if Run.HasLibrary and Assigned(ARunNoteRows) then
      for var NoteRow: TJSONObject in ARunNoteRows() do
      begin
        { the rows also hold the shared-unit note, which says nothing about the library }
        if (NoteRow <> nil) and (NoteRow.GetValue<string>('rule', '') = LIBRARY_RULES_ROW) then Run.HasLibrary:= False;
        NoteRow.Free;
      end;
    Result:= GLintRunSink(Run);
  end;

begin
  RemeasuredSeen:= 0;
  if GCaptureRule <> '' then { FindingsOfRule: the findings are the answer, nothing is printed }
  begin
    GCaptured.Findings:= nil;
    for F in AFindings do
      if (GCaptureRule = CAPTURE_ALL) or SameText(F.RuleId, GCaptureRule) then GCaptured.Findings:= GCaptured.Findings + [F];
    GCaptured.Judged:= not MatchText(GCaptureRule, AUnjudgedRules);
    Exit(0);
  end;
  { 2.2 LSPLINT guard 2: the DL-only collecting pass of RunWithLspAttribution ends here, before any output. }
  if CollectingDlFindings then
  begin
    CollectDlFindings(AFindings);
    Exit(0);
  end;
  { 2.4 META24: a notice made as a finding (rule-skipped-budget) leaves HERE, before the filter, the baseline, --fail-on and the count. }
  var NoticeFindings: TArray<TLintFinding>:= nil;
  if not AArgs.NoticesInFindings then AFindings:= PartitionNotices(AFindings, NoticeFindings)
  else if not (AArgs.AsJson or SameText(AArgs.Format, 'json')) then { the 2.3 shape: a line per file; --json gets its row below }
    for var Late: TLintFinding in RuleSkipFindings do
      if Late.RuleId = RULE_SKIPPED_BUDGET_ID then AFindings:= AFindings + [Late];
  MarkLspFindings(AFindings);
  { 2.2 LSPLINT guard 1: which edges this run read -- stderr for text / SARIF (stdout stays the report), a note row in JSON. }
  EdgeCensus:= TakeEdgeCensus(if APrimaryDb <> '' then APrimaryDb else AArgs.DbPath);
  var EdgesInJson: Boolean:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  var HasIndex: Boolean:= (APrimaryDb <> '') or (AArgs.DbPath <> ''); { MSG312: without one there is nothing to count }
  if SameText(AArgs.Command, 'lint') and HasLintSettingsFile and not EdgesInJson and not AArgs.Quiet then Writeln(ErrOutput, 'lint: ' + LintSettingsLine); { 2.13 }
  if (HasIndex or EdgeCensus.InPlay) and not EdgesInJson then Writeln(ErrOutput, EdgeCensus.Line);
  { 0-: SCOPE THE WALK. A directory walk reaches files no project compiles --
    measured on ORM3 CLIENT as 84 of 284, 30%, including `Blueprint4 - Copy.pas`
    and three `*_DELETE_SOON.pas`. The owner ruled those are not project members
    and are to be left alone, reporting included, which is what lint-all already
    does through TOwnRoots.

    Named, never silent: a scope filter that reports nothing is indistinguishable
    from a clean codebase, and that is the failure this repo has paid for before.
    An explicit `lint <file>` is untouched -- see WalkClosure. }
  var WalkSkipped: TArray<string>:= nil;
  AFindings:= ScopeWalkFindingsToClosure(AArgs, AStore, AFindings, WalkSkipped);
  { Files the walk skipped WITHOUT PARSING (B8) never reach the filter above,
    because they produced no finding for it to drop. They are the same class of
    skip and must be named the same way, so they are merged in here rather than
    reported through a second, differently-worded channel. }
  for var PS: string in AWalkSkipped do
  begin
    var Dup: Boolean:= False;
    for var KS: string in WalkSkipped do
      if SameText(KS, PS) then
      begin
        Dup:= True;
        Break;
      end;
    if not Dup then WalkSkipped:= WalkSkipped + [PS];
  end;
  if Length(WalkSkipped) > 0 then
  begin
    { The count is now files SKIPPED, not files that happened to produce a
      finding. It used to be the latter deliberately, because the walk parsed
      everything and "84 skipped" described no action the reader could see. Since
      B8 the walk really does skip them, so 84 is the true size of what was left
      out -- and the names are capped, because a report is not improved by 84
      lines the reader has to scroll past. }
    EmitStatusLine(AArgs, Format('lint: %d file(s) NOT reported -- reached by the directory walk, but no '
      + 'project in this index compiles them. Name one explicitly to lint it anyway.', [Length(WalkSkipped)]));
    const MAX_NAMED = 10;
    var Shown: Integer:= 0;
    for var WS: string in WalkSkipped do
    begin
      if Shown >= MAX_NAMED then Break;
      EmitStatusLine(AArgs, '  not a project member: ' + WS);
      Inc(Shown);
    end;
    if Length(WalkSkipped) > MAX_NAMED then
      EmitStatusLine(AArgs, Format('  ... and %d more', [Length(WalkSkipped) - MAX_NAMED]));
  end;

  { 0a: drop exact duplicates. Four used-before-assignment findings arrived twice
    in a real report because their file is reached twice by the walk; the same
    (file, line, col, rule, message) is the same finding no matter how many
    routes produced it, and printing it twice makes a report look like it found
    more than it did. Done HERE so every finding-producing command inherits it.
    Order is preserved -- the first occurrence wins. }
  var SeenF: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Uniq: TList<TLintFinding>:= TList<TLintFinding>.Create; { v165 LAZYQ: a per-finding array append was quadratic }
    try
      for F in AFindings do
      begin
        var K: string:= LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine) + '|' + IntToStr(F.StartCol)
                        + '|' + LowerCase(F.RuleId) + '|' + F.Message;
        if SeenF.ContainsKey(K) then Continue;
        SeenF.Add(K, True);
        Uniq.Add(F);
      end;
      AFindings:= Uniq.ToArray;
    finally
      Uniq.Free;
    end;
  finally
    SeenF.Free;
  end;

  { 0: source-level review markers -- dl:ok suppression, plus the stale/unused
    hints. Deliberately ahead of the config filter so disabled rules' findings
    still count as "the marker is doing something".

    DEFENCE IN DEPTH ON THE SCANNED SET (item 1b). The findings above have just
    been scoped to the walk closure; the scanned set must obey the SAME scope or
    review-marker-unused starts reporting markers in files this run drops. The
    `lint` verb already hands over the kept set only, so this is normally a
    no-op -- but the two are computed in different places, and "they agree
    today" is not a property, it is an observation. Same argument the edit-side
    filter (ScopeWalkEditsToClosure) is already written down for. }
  var ScopedScan: TArray<string>:= AScannedFiles;
  if Length(ScopedScan) > 0 then
  begin
    var ScanClosure: TDictionary<string, Boolean>:= nil;
    if WalkClosure(AArgs, AStore, ScanClosure) then
    try
      var KeptScan: TArray<string>:= nil;
      for var SFx: string in ScopedScan do
        if ScanClosure.ContainsKey(LowerCase(ExpandFileName(SFx))) then KeptScan:= KeptScan + [SFx];
      ScopedScan:= KeptScan;
    finally
      ScanClosure.Free;
    end;
  end;
  { Config is loaded BEFORE the marker pass only for review-marker-reason-
    unreviewed's age limit; the filter that USES the config stays at step 1. }
  Cfg:= LoadLintConfig(AArgs);
  { LINTSCOPE23: a review on a non-anchor unit of a cycle is judged as `lint FILE` judges it. }
  if SameText(AArgs.Command, 'lint-all') then AFindings:= AFindings + ReviewedCycleMemberFindings(AFindings, AStore);
  var Accepted: TArray<TLintFinding>:= nil;
  var AcceptedList: TList<TLintFinding>:= if Assigned(GLintRunSink) then TList<TLintFinding>.Create else nil;
  try
    { 2.4 MARKSUP24: a superseded rule's twin row goes BEFORE the markers, so one dl:ok for the superseding rule
      reviews the site; only when the run keeps the superseding rule (step 1 below would drop it otherwise). }
    AFindings:= DropSupersededTwins(AFindings,
      function(pRuleId: string): Boolean
      begin
        Result:= ((AArgs.Rule = '') or SameText(AArgs.Rule, pRuleId))
          and ((AArgs.RuleList = '') or MatchText(pRuleId, AArgs.RuleList.Split([','])))
          and Cfg.ShouldKeep(pRuleId, MatchText(pRuleId, ADefaultDisabled));
      end);
    { 2.14: before the markers, so a finding that is taken back leaves no marker used }
    AFindings:= JudgeRepeatedReads(AFindings, AStore,
      function: ISymbolStore
      begin
        var LWhy: string;
        Result:= OpenLibraryStoreIfCurrent(LintLibraryDb(AArgs), LWhy);
      end);
    AFindings:= ApplyLineMarkers(AFindings, ScopedScan,
      Cfg.ThresholdFor('review-marker-reason-unreviewed', REVIEW_STAMP_DEFAULT_MAX_AGE_DAYS), AUnjudgedRules, AMarkerUnion,
      AArgs.RulesDir, AcceptedList, RulesNotEvaluableHere + IndexRulesNotJudged, ProjectFileOfStore(AStore),
      function(pRuleId: string): Boolean
      begin
        var Hint: TLintFinding:= Default(TLintFinding);
        Hint.RuleId := 'review-marker-unused';
        Hint.Message:= '"' + pRuleId + '"';
        Result:= AskedFor(Hint, if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule);
      end);
    if AcceptedList <> nil then Accepted:= AcceptedList.ToArray;
  finally
    AcceptedList.Free;
  end;

  { v159 LINTCLI: the review-marker-* hints are made by ApplyLineMarkers, AFTER lint-all's --changed-since
    narrowing, so they came out unfiltered (INT: 2433 CLI / 85 plugin). Narrow them the same way. The
    other findings were narrowed already; only the hints go through the filter, and its note is dropped
    (the run's one note, with the counts of the first pass, was printed already). The revision arrives as
    AHintChangedSince, passed by DoLintAll only: --changed-since is a lint-all flag, and reading
    AArgs.ChangedSince here made lint / lint-project / check-ast consume it too (run_flag_verb_map 103 > 100). }
  if AHintChangedSince <> '' then
  begin
    var HintSince: TChangedSinceRequest:= Default(TChangedSinceRequest);
    HintSince.Revision:= AHintChangedSince;
    HintSince.ProjectPath:= AArgs.ProjectPath;
    HintSince.DbPath:= APrimaryDb;
    var Hints, Others: TArray<TLintFinding>;
    for F in AFindings do
      if StartsText('review-marker-', F.RuleId) then Hints:= Hints + [F] else Others:= Others + [F];
    var HintNote: string;
    if (Length(Hints) > 0) and KeepFindingsChangedSince(HintSince, Hints, HintNote) then
      AFindings:= Others + Hints;
  end;

  { 1: config -- severity remap + enable/disable filter.

    --rule NARROWS HERE, after the markers and before the config filter (D4).
    lint and lint-project already emit only the requested rule; lint-all never
    read --rule at all and printed every OTHER rule instead. Filtering at this
    one seam is what makes the verbs agree, and doing it after ApplyLineMarkers
    also drops the review-marker-* findings a --rule run manufactures: a dl:ok
    for another rule has no finding to suppress in a narrowed run, so it would
    otherwise read as unused.

    A review-marker-* finding ABOUT the requested rule stays: every one of them
    names its marker's rule as `"<id>"` (ApplyLineMarkers' messages), and a
    stale dl:ok for the rule being asked about is part of that rule's answer --
    DLTester DLT.T4cs3.MarkerMetricScope check 6 prints its remedy from exactly that line. }
  { 1.38 two-way modernize: ONE stderr line when the run targets an older compiler. }
  if GRunTargetGate.Active then
    Writeln(ErrOutput, Format('target-compiler: %d (%s) -- %d modernize rule(s) gated, %d compat rule(s) on',
      [GRunTargetGate.Target, CompilerDisplayName(GRunTargetGate.Target), Length(GRunTargetGate.Gated), Length(GRunTargetGate.CompatOn)]));
  var SurvivorList: TList<TLintFinding>:= TList<TLintFinding>.Create; { v165 LAZYQ: a per-finding array append was quadratic }
  { 2.3 HOUSEPROF23: the house-style params (missing-begin-end allow-same-line, nil-comparison prefer=equals) }
  var HouseFilter: THouseStyleFilter:= THouseStyleFilter.Create(Cfg);
  try
    for F in AFindings do
    begin
      if DRagLint.Lint.GeneratedCode.DropForGeneratedCode(F.RuleId, F.FilePath, F.StartLine) then Continue;  { v162 ORMGEN5.2 D4: generated code is exempt from the size / complexity rules only }
      if HouseFilter.Active and HouseFilter.Drops(F) then Continue;
      if not AskedFor(F, if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule) then Continue;
      { 1.38: a modernize finding the target compiler cannot take is not advice }
      if GRunTargetGate.Drops(F.RuleId) then Continue;
      { NOISEFIX-167: a dl:ok for a rule this run does not keep (OFF by default and not
        enabled, or --disable'd / config-disabled) cannot be judged unused -- the rule's
        findings never reached the marker check. Noise audit: 19 of 20 sampled ORM3 / DL
        review-marker-unused findings were such markers (undecidable). }
      if SameText(F.RuleId, 'review-marker-unused') and not MarkerRuleKeptByRun(F.Message, {AOffByDefaultOnly=}False) then Continue;
      { 2.12: nor is a stale mark of a rule that is OFF by default reported: its finding is not shown, so there is nothing to
        review again. A rule switched off by hand (--disable) keeps the verdict on its marks, as before. }
      if SameText(F.RuleId, 'review-marker-stale') and not MarkerRuleKeptByRun(F.Message, {AOffByDefaultOnly=}True) then Continue;
      if SameText(F.RuleId, RULE_MARKER_REMEASURED) then Inc(RemeasuredSeen);
      IsDefDis:= False;
      for DId in ADefaultDisabled do
        if SameText(DId, F.RuleId) then
        begin
          IsDefDis:= True;
          Break;
        end;
      { 1.38: a compat rule is OFF by default and ON when the target predates its construct }
      if IsDefDis and GRunTargetGate.ForcesOn(F.RuleId) then IsDefDis:= False;
      { NOISEFIX-167: under --rule X a review-marker-remeasured hint ABOUT X (it survived the
        narrowing above) is part of X's answer, as for every review-marker-* (D4) -- listed. }
      if IsDefDis and (AArgs.Rule + AArgs.RuleList <> '') and SameText(F.RuleId, RULE_MARKER_REMEASURED) then IsDefDis:= False;
      if Cfg.ShouldKeep(F.RuleId, IsDefDis) then
      begin
        MF:= F;
        MF.Severity:= Cfg.ApplySeverity(F.RuleId, F.Severity);
        { 2.4 DLAUTOFIX24 (owner ruling O1): an IfThen arm that dereferences what the condition guards is a
          possible access violation -- the warning says so at that site }
        if SameText(MF.RuleId, RULE_IFTHEN_BOTH_BRANCHES) then MF.Message:= MF.Message + IfThenGuardNote(MF);
        MF.Message:= TCompilerNeeds.MessageFor(MF.RuleId, MF.Message); { 2.8 D5FIX28: advice in the words of the target compiler }
        SurvivorList.Add(MF);
      end;
    end;
    Survivors:= SurvivorList.ToArray;
    { NOISEFIX-167: review-marker-remeasured is housekeeping (the marker is still valid; only
      its stamp is old), so it ships OFF and is summarised here in ONE stderr line instead of
      one finding per marker -- noise audit: 10 of 10 sampled DL findings were no-ops. }
    if RemeasuredSeen > 0 then
    begin
      var Listed: Integer:= 0;
      for MF in Survivors do
        if SameText(MF.RuleId, RULE_MARKER_REMEASURED) then Inc(Listed);
      if Listed = 0 then
        Writeln(ErrOutput, Format('drag-lint: note: %d dl:ok marker(s) are still valid but stamped under an older hash -- ' +
          're-stamp them with `allow`, or list them with --enable %s.', [RemeasuredSeen, RULE_MARKER_REMEASURED]));
    end;
  finally
    HouseFilter.Free;
    SurvivorList.Free;
  end;

  var IsSarif: Boolean:= SameText(AArgs.Format, 'sarif');
  var PrintRoot: string:= if IsSarif or (AArgs.WriteBaseline + AArgs.Baseline <> '') then
    FingerprintRoot(AArgs, if APrimaryDb <> '' then APrimaryDb else AArgs.DbPath) else '';

  if Assigned(GLintRunSink) then Exit(HandOverRun(Accepted, PrintRoot));

  { 2a: --write-baseline records the current (config-filtered) state and exits. }
  if AArgs.WriteBaseline <> '' then
  begin
    var Recorded: TArray<TLintFinding>:= Survivors;
    if SameText(AArgs.Command, 'lint-all') then Recorded:= Recorded + CycleMemberFindings(Survivors, AStore);
    DRagLint.Lint.Baseline.TBaseline.Write(AArgs.WriteBaseline, Recorded, PrintRoot, EdgeCensus.Mode, EdgeCensus.CoveragePct); { 2.2 LSPLINT guard 3 }
    EmitStatusLine(AArgs, Format('baseline written: %d fingerprint(s) -> %s', [Length(Recorded), AArgs.WriteBaseline]));
    Exit(0);
  end;

  { 2b: --baseline keeps only findings absent from the baseline. The SARIF fingerprints are taken BEFORE it: the ordinal of
    a repeated line counts over the whole run, so a filtered run names a finding as an unfiltered one does. }
  var Prints: TArray<string>:= nil;
  if IsSarif then Prints:= DRagLint.Lint.Baseline.TBaseline.PortableFingerprintsOf(Survivors, PrintRoot);
  if AArgs.Baseline <> '' then
  begin
    { 2.2 LSPLINT guard 3: a baseline of another edge mode is refused, never compared (EdgeModeMismatch says why). }
    var BaseInfo: DRagLint.Lint.Baseline.TBaselineInfo;
    var BaseKnown: TDictionary<string, Boolean>:= DRagLint.Lint.Baseline.TBaseline.Load(AArgs.Baseline, BaseInfo);
    BaseKnown.Free; { only its edge mode is read here; KeptIndexes loads the fingerprints }
    var ModeRefusal: string:= if not TFile.Exists(AArgs.Baseline) then '' else EdgeModeMismatch( { a missing file keeps every finding, as before }'baseline ' + AArgs.Baseline, BaseInfo.EdgeMode, BaseInfo.FactsCoverage, EdgeCensus);
    if ModeRefusal <> '' then
    begin
      Writeln(ErrOutput, 'ERROR: ' + ModeRefusal);
      Exit(2);
    end;
    var Kept: TArray<TLintFinding>:= nil;
    var KeptPrints: TArray<string>:= nil;
    for var KeptIndex: Integer in DRagLint.Lint.Baseline.TBaseline.KeptIndexes(AArgs.Baseline, Survivors, PrintRoot) do
    begin
      Kept:= Kept + [Survivors[KeptIndex]];
      if IsSarif then KeptPrints:= KeptPrints + [Prints[KeptIndex]];
    end;
    Survivors:= Kept;
    Prints:= KeptPrints;
  end;

  { 2c: --fix -- apply (or preview) quick-fixes for the config-surviving findings.
    Dry-run by default; --apply writes (with .bak unless --no-backup). }
  if AArgs.Fix then
  begin
    { Minor 2: fix mode cannot emit SARIF. Warn on stderr and fall through to
      JSON/text output rather than silently swallowing --format sarif. }
    if SameText(AArgs.Format, 'sarif') then Writeln(ErrOutput, '--fix does not support SARIF output; using text output.');

    { --compile-gate writes through a build of the --project .dproj (lint, lint-all, lint-project, check-ast share this writer). }
    if AArgs.CompileGate and AArgs.NoCompileGate then
    begin
      Writeln(ErrOutput, 'ERROR: --compile-gate and --no-compile-gate contradict each other: pass one');
      Exit(2);
    end;
    if AArgs.CompileGate and AArgs.Apply and ((not SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj')) or (not TFile.Exists(AArgs.ProjectPath))) then
    begin
      Writeln(ErrOutput, 'ERROR: --fix --apply --compile-gate needs --project <X.dproj>: the compile gate builds it');
      Exit(2);
    end;

    { AutoFix Chunk 1 (Task 3): narrow to a single finding when --fix-line and/or
      --fix-rule are given. Each SET flag filters; an unset flag matches all. With
      neither flag the set is unchanged, so whole-file --fix is byte-identical. }
    var Targeted: TArray<TLintFinding>;
    if (AArgs.FixLine > 0) or (AArgs.FixRule <> '') then
    begin
      Targeted:= nil;
      { FIXLINE23: --fix-line names a finding by its START line; when no finding starts there, a line INSIDE a multi-line
        finding's span picks that finding (the narrowest span when findings nest). }
      var SpanBest: Integer:= MaxInt;
      var StartHit: Boolean:= False;
      for F in Survivors do
        if (AArgs.FixLine > 0) and (F.StartLine = AArgs.FixLine) and ((AArgs.FixRule = '') or SameText(F.RuleId, AArgs.FixRule)) then StartHit:= True;
      for F in Survivors do
        if (AArgs.FixRule = '') or SameText(F.RuleId, AArgs.FixRule) then
          if (AArgs.FixLine = 0) or (F.StartLine = AArgs.FixLine) then Targeted:= Targeted + [F]
          else if (not StartHit) and (F.StartLine < AArgs.FixLine) and (F.EndLine >= AArgs.FixLine) then
          begin
            if F.EndLine - F.StartLine < SpanBest then
            begin
              SpanBest:= F.EndLine - F.StartLine;
              Targeted:= [F];
            end
            else if F.EndLine - F.StartLine = SpanBest then Targeted:= Targeted + [F];
          end;
    end
    else Targeted:= Survivors;

    { Every fix is ON by default (1.37.0, lane A7). The only brake is the config
      key "autofix_off": [...] -- a rule listed there keeps reporting, its fix is
      withheld from a BATCH run. ONE finding asked for by line AND rule is an
      explicit request and wins over the brake. The retired "autofix": [...] key
      is read and ignored, with one note. }
    if Cfg.HasLegacyAutoFix then
      Writeln(ErrOutput, 'drag-lint: note: "autofix" no longer gates fixes -- every fix is on; ' +
        'use "autofix_off": [...] to exclude a rule.');
    var Braked: TArray<TLintFinding>:= nil;
    var BrakedIds: TArray<string>:= nil;
    var ManualIds: TArray<string>:= nil;
    var OptInIds: TArray<string>:= nil;
    for F in Targeted do
      if Cfg.IsAutoFixOff(F.RuleId) and not ((AArgs.FixLine > 0) and SameText(AArgs.FixRule, F.RuleId)) then
      begin
        if not MatchText(F.RuleId, BrakedIds) then BrakedIds:= BrakedIds + [F.RuleId];
      end
      { 1.52 IDXRANGE2 (owner C3): a manual-only fix needs --fix-rule naming its rule }
      else if IsFixManualOnly(F.RuleId) and not SameText(AArgs.FixRule, F.RuleId) then
      begin
        if not MatchText(F.RuleId, ManualIds) then ManualIds:= ManualIds + [F.RuleId];
      end
      { owner card D 2026-11-20: an opt-in fix (param-name-prefix) runs only when the run names the rule }
      else if IsFixOptIn(F.RuleId) and not (SameText(AArgs.FixRule, F.RuleId) or SameText(AArgs.Rule, F.RuleId) or
        MatchText(F.RuleId, AArgs.RuleList.Split([','])) or MatchText(F.RuleId, AArgs.Enable.Split([',']))) then
      begin
        if not MatchText(F.RuleId, OptInIds) then OptInIds:= OptInIds + [F.RuleId];
      end
      else Braked:= Braked + [F];
    Targeted:= Braked;
    if Length(BrakedIds) > 0 then
      Writeln(ErrOutput, Format('drag-lint: note: %d rule(s) here are not fixed because "autofix_off" lists them: %s.',
        [Length(BrakedIds), string.Join(', ', BrakedIds)]));
    if Length(OptInIds) > 0 then
      Writeln(ErrOutput, Format('drag-lint: note: %d rule(s) here have an opt-in fix, applied only when the run names the rule ' +
        '(--rule <id>, --enable <id> or --fix-rule <id>): %s.', [Length(OptInIds), string.Join(', ', OptInIds)]));    if Length(ManualIds) > 0 then
      Writeln(ErrOutput, Format('drag-lint: note: %d rule(s) here have a manual only fix, applied only with --fix-rule <id> (the IDE''s Fix it): %s.',
        [Length(ManualIds), string.Join(', ', ManualIds)]));

    { lane A5B: the store-backed registered fixers (DRagLint.Fix.Store) read the run's store }
    SetAutofixStore(AStore);
    { 152 FIXLIB (B9h): the with fixer resolves a class target through the platform library, as unwith does.
      1.67 IB-C (INBOX-151 #9): opened ONCE per fix run and shared by every store-backed fixer below (one NOTE). }
    var FixLibs: TArray<ISymbolStore>:= RefactorLibraries(AArgs);
    if Length(FixLibs) > 0 then SetFixWithLibrary(FixLibs[0]);
    { v152 PTW: the parameter-type-too-wide fix re-proves each finding; VCL / RTL ancestors need the platform library }
    SetPtwFixLibrary(if Length(FixLibs) > 0 then FixLibs[0] else nil);
    SetFixProofLibraries(FixLibs);
    SetFixUsesOrderRun(Targeted);

    { 2.4 DLAUTOFIX24 (O-FP10): the fix TIER of every targeted finding. Suggestion rules and the findings a
      pre-fix net refuses (TFixNets.PreReason: arm-evaluation, rtti-mapped, name-in-string,
      cross-project-referenced) are kept out of the fixers, so no batch writes them. ONE finding asked for by
      --fix-line AND --fix-rule is a request and still reaches its fixer (O1: the IfThen arm rewrite;
      raise-bare-exception's single-site rewrite). Targeted keeps every finding for the rows and the counts;
      FixSet is what the fixers below are handed. }
    var TierBook: IFixTierBook:= NewFixTierBook;
    var SingleAsk: Boolean:= (AArgs.FixLine > 0) and (AArgs.FixRule <> '');
    var FixSet: TArray<TLintFinding>:= nil;
    var HeldCount: Integer; { 2.8: fixes that wait for --fix-rule }
    var PossibleNote: string:= ''; { 2.7: a fix written on request says that it is no certain one }
    begin
      var CpStores: TArray<ISymbolStore>:= nil;
      var CpOk: Boolean;
      if (AArgs.CounterpartDb <> '') and TFile.Exists(AArgs.CounterpartDb) then
      begin
        var Cp: ISymbolStore:= OpenReadOnlyStore(AArgs.CounterpartDb, CpOk, True);
        if CpOk and (Cp <> nil) then CpStores:= [Cp];
      end;
      var OwnFiles: TArray<string>:= nil;
      for F in Targeted do
        if IndexText(F.FilePath, OwnFiles) < 0 then OwnFiles:= OwnFiles + [F.FilePath];
      var Nets: TFixNets:= TFixNets.Create(AStore, OwnFiles, CpStores);
      try
        for F in Targeted do
          if IsSuggestionFixRule(F.RuleId) then
          begin
            TierBook.Mark(FixTierKey(F), FIX_TIER_SUGGESTION, '');
            if SingleAsk and IsFixableRule(F.RuleId) then FixSet:= FixSet + [F];
          end
          else
          begin
            var PreWhy: string:= if IsFixableRule(F.RuleId) then Nets.PreReason(F) else '';
            if PreWhy = '' then FixSet:= FixSet + [F]
            else
            begin
              TierBook.Mark(FixTierKey(F), FIX_TIER_POSSIBLE, PreWhy);
              if (SingleAsk and SameText(PreWhy, REASON_ARM_EVALUATION))
                { 2.7: --fix-rule naming the rule is the request; without it a batch only lists the row }
                or (MatchText(PreWhy, [REASON_RESULT_MAY_DIFFER, REASON_TEXT_MAY_BE_WANTED]) and SameText(AArgs.FixRule, F.RuleId)) then
              begin
                FixSet:= FixSet + [F];
                if not SameText(PreWhy, REASON_TEXT_MAY_BE_WANTED) then PossibleNote:= POSSIBLE_FIX_NOTE;
              end;
            end;
          end;
        for var Held: string in Nets.NotWrittenLines(AArgs.FixRule) do Writeln(ErrOutput, Held);
        HeldCount:= Nets.NotWrittenCount(AArgs.FixRule);
      finally
        Nets.Free;
      end;
    end;

    { lane 144 item 1: the one fix that needs the compile gate is not part of a batch }
    var GatedCasts: Integer:= 0;
    for F in Targeted do
      if SameText(F.RuleId, REDUNDANT_CAST_RULE_ID) then Inc(GatedCasts);
    if GatedCasts > 0 then
      Writeln(ErrOutput, Format('drag-lint: note: %d redundant-cast finding(s) not fixed here: that fix passes the compile gate. ' +
        'Run lint --fix --fix-rule redundant-cast --db <db> --project <X.dproj> [--apply].', [GatedCasts]));
    var FixCount: Integer                                               ;
    { 2.4 DLAUTOFIX24 2.1a: a precedence winner (manual-min-max over ifthen-to-if-expression, is-not-operator over
      nonminimal-bool) is met first, so DeferConflictingFixes keeps it whatever the pass order was }
    var Edits: TArray<TTextEdit>:= BuildAutofixEdits(OrderByFixPrecedence(FixSet), FixCount);
    if AutofixTargetSkipped > 0 then
      Writeln(ErrOutput, Format('drag-lint: %d fix(es) skipped (target-compiler) -- the fix emits syntax newer than %s; the finding stays.',
        [AutofixTargetSkipped, CompilerDisplayName(ActiveTargetCompiler)]));
    for var Refusal: string in AutofixRefusals do Writeln(ErrOutput, 'drag-lint: ' + Refusal);
    SetAutofixStore(nil);
    SetFixWithLibrary(nil);
    SetPtwFixLibrary(nil);
    SetFixProofLibraries(nil);
    SetFixUsesOrderRun(nil);
    { Naming edits dropped by BuildNamingFixEdits' stale-position guard (the
      recorded site no longer holds the identifier being renamed). Declared out
      here so the autofix summary below can report it -- an invisible skip is
      what made the stale-index corruption a silent, exit-0 failure. }
    var NFSkippedTotal: Integer:= 0;
    { Naming FINDINGS (not edits) whose symbol the index holds in that file but
      not at that position -- the index predates the edit that moved it (spec
      criterion 12). Kept apart from NFSkippedTotal, which counts edits. }
    var NFStaleTotal: Integer:= 0;
    { The DB the reindex hints name: the primary store, else --db. }
    var NFHintDb: string:= if APrimaryDb <> '' then APrimaryDb else AArgs.DbPath;
    { Multi-project rename (spec 2026-10-13): the plans of naming targets in a
      unit several indexes own, their applied edits (kept OUT of the
      walk-closure filter below: each was built from an owner's own closure,
      and filtering them to this DB's closure would leave the other projects
      half renamed), and a single fix's refusal. Empty for a single-project
      unit, which keeps every line below byte-identical for it. }
    var Rename: TRenameOutcome:= Default(TRenameOutcome);
    var NamingRenames: Integer:= 0; // single-project naming renames of this run (the multi-owner ones are Rename.Applied)
    NoteFixRefusal(''); { a run in the same process may have left one }
    var NamingRefusals: TArray<string>:= nil; // 2.4 DLAUTOFIX24: the proof's refusal notes, for the possible_reason

    { ADF Task 8: doc-drift is store-backed, so its fix cannot be produced by the
      pure-text BuildAutofixEdits above -- it needs the store (facts + MergeComment).
      When a store is present AND the surviving set carries a fixable doc-drift
      finding, append the MergeComment-based repair edits (refresh managed facts
      block + add missing <param>/<returns> stubs; hand prose preserved, report-only
      signals untouched). Computed ONCE per decl by FixEditsForDocDrift regardless
      of how many doc-drift findings target it, so the edits do not overlap. }
    if AStore <> nil then
    begin
      var WantDocDrift: Boolean:= False;
      for F in FixSet do
        if MatchText(F.RuleId, ['doc-drift', 'doc-engine-refresh']) then
        begin
          WantDocDrift:= True;
          Break;
        end;
      if WantDocDrift then
      begin
        { Targeted, NOT the bare store. Handing it only the store made it plan
          repairs across every documented decl in the database -- so one
          doc-drift finding in the project's own code emitted edits into
          vendored third-party roots the SAME run had just reported as skipped,
          and wrote .bak files there (measured on YADF -> C:\Projects\DelphiAST,
          2026-08-13). Targeted has already been through the ownership and
          --project filters, so passing it inherits both. See
          TDocLintRules.FixEditsForDocDrift's remarks. }
        { LINTFIX22: a run narrowed to rule X repairs only what X reported: --fix-rule names it, else --rule (one id or a comma list).
          The doc repair rewrites a whole comment, so a decl that also carries another rule's fixable drift is left alone
          and named on stderr (re-run without --rule, or name both rules). }
        var DDOnlyRules: TArray<string>:= nil;
        if AArgs.FixRule <> '' then DDOnlyRules:= [AArgs.FixRule]
        else if AArgs.RuleList <> '' then DDOnlyRules:= AArgs.RuleList.Split([','])
        else if AArgs.Rule <> '' then DDOnlyRules:= [AArgs.Rule];
        var DDSkipped: TArray<string>;
        var DDEdits: TArray<TTextEdit>:= DRagLint.Lint.DocRules.TDocLintRules.FixEditsForDocDrift(AStore, FixSet,
          DocRenderOptionsFor(AArgs, APrimaryDb), DDOnlyRules, DDSkipped);
        if Length(DDSkipped) > 0 then
          Writeln(ErrOutput, Format('drag-lint: note: %d declaration(s) not repaired: --rule %s covers only part of their doc drift, ' +
            'and the doc repair rewrites the whole comment. Run without --rule, or name every rule listed: %s.',
            [Length(DDSkipped), string.Join(',', DDOnlyRules), string.Join('; ', DDSkipped)]));
        if Length(DDEdits) > 0 then
        begin
          Edits:= Edits + DDEdits;
          { Count one fix per repaired doc span.

            A REWRITE emits a delete+insert PAIR per span, so counting inserts
            counts spans without double-counting. That was the whole rule here,
            and it silently dropped the case where the correct repair is a
            REMOVAL: when the fresh render has no facts at all, BuildFor emits a
            DELETE ALONE. Zero inserts meant FixCount stayed 0, which does not
            merely misreport -- the apply below is gated on `FixCount > 0`, so
            the edit was BUILT, added to Edits, and then never written, while the
            summary said `no fixable findings`. Measured 2026-08-25: the trace
            said `FIXDOC OK 1 edit(s)` and the file was untouched.

            Deletes beyond the paired ones are exactly the removal-only repairs,
            so (Ins + unpaired Del) counts every repaired span once, whatever
            shape it took. A pure insert (a block created from nothing) still
            counts 1: Del is 0 and Ins is 1. }
          var DDIns: Integer:= 0;
          var DDDel: Integer:= 0;
          for var DDE: TTextEdit in DDEdits do
            case DDE.Kind of
              tekInsertLines: Inc(DDIns);
              tekDeleteLines: Inc(DDDel);
            end;
          Inc(FixCount, DDIns + Max(0, DDDel - DDIns));
        end;
      end;

      { ADF Task 11c: missing-doc is store-backed like doc-drift, BUT it is
        SINGLE-FIX-ONLY (IsSingleFixOnlyRule) -- its "Fix it" inserts the exact
        document-qname DocInsight comment for ONE targeted decl, and is
        DELIBERATELY excluded from the blanket batch (batch-documenting a whole
        project is `document --project`'s job, not a mass --fix that would inject
        TODO stubs everywhere). THE GATE: append missing-doc's fix ONLY when this
        is a TARGETED single-fix -- i.e. --fix-line and/or --fix-rule narrowed the
        set (AArgs.FixLine > 0 or AArgs.FixRule <> ''). In the blanket batch
        (FixLine = 0 AND FixRule = ''), Targeted = all Survivors and missing-doc is
        SKIPPED. FixEditsForMissingDoc re-resolves each targeted missing-doc
        finding's decl (by file+line) and runs BuildFor once per decl. }
      var IsTargetedFix: Boolean:= (AArgs.FixLine > 0) or (AArgs.FixRule <> '');
      var WantMissingDoc: Boolean:= False;
      if IsTargetedFix then
        for F in FixSet do
          if SameText(F.RuleId, 'missing-doc') and IsSingleFixOnlyRule(F.RuleId) then
          begin
            WantMissingDoc:= True;
            Break;
          end;
      if WantMissingDoc then
      begin
        var MDEdits: TArray<TTextEdit>:= DRagLint.Lint.DocRules.TDocLintRules.FixEditsForMissingDoc(
          AStore, FixSet, DocRenderOptionsFor(AArgs, APrimaryDb));
        if Length(MDEdits) > 0 then
        begin
          Edits:= Edits + MDEdits;
          { One inserted doc-comment per decl -- count the insert edits so FixCount
            reflects the number of decls documented (BuildFor on a fresh decl emits
            an insert). }
          for var MDE: TTextEdit in MDEdits do
            if MDE.Kind = tekInsertLines then Inc(FixCount);
        end;
      end;

      { Naming autofix: store-backed like doc-drift. Covers phase 1 (re-casing:
        method-pascalcase, local-var-casing, const-casing) AND phase 2
        (prefix-adding: field-name-prefix, param-name-prefix, type-name-prefix).
        Default ON since 1.37.0 (lane A7): no config key and no --fix-naming is
        needed. Two per-finding SAFETY NETS replace the old opt-in gate -- a
        finding whose rename the engine cannot prove complete is SKIPPED and
        COUNTED, never written: a symbol a BINARY form file references
        (dfm-referenced; a TEXT .dfm row is rewritten with the .pas), and a
        field read bare inside a `with` (with-block; the index holds no ref for
        it). The only brake is "autofix_off": [...] (applied above). The
        synthesizers + rename engine live in DRagLint.Refactor.NamingFix. }
      var NamingTargets: TArray<TLintFinding>:= nil;
      var DfmSkipped: Integer:= 0;
      var WithSkipped: Integer:= 0;
      var UnindexedSkipped: Integer:= 0;
      for F in FixSet do
        if IsNamingFixRule(F.RuleId) then
        begin
          { 2.4 DLAUTOFIX24: each skip is a possible row with the net's reason }
          if NamingFixReferencedByBinaryForm(F) then
          begin
            Inc(DfmSkipped);
            TierBook.Mark(FixTierKey(F), FIX_TIER_POSSIBLE, REASON_DFM_REFERENCED);
          end
          else if NamingFixReferencedByUnindexedForm(F) then
          begin
            Inc(UnindexedSkipped);
            TierBook.Mark(FixTierKey(F), FIX_TIER_POSSIBLE, REASON_DFM_UNINDEXED);
          end
          else if NamingFixReadBareInWith(F) then
          begin
            Inc(WithSkipped);
            TierBook.Mark(FixTierKey(F), FIX_TIER_POSSIBLE, REASON_WITH_BLOCK);
          end
          else NamingTargets:= NamingTargets + [F];
        end;
      if DfmSkipped > 0 then
        Writeln(ErrOutput, Format('skipped (dfm-referenced): %d -- a binary form file names the symbol, so the rename ' +
          'could not be proved complete; nothing was written for it.', [DfmSkipped]));
      if UnindexedSkipped > 0 then
        Writeln(ErrOutput, Format('skipped (dfm-unindexed): %d -- a text form file beside the unit names the symbol in a row the index holds no reference for (another form, or a non-On* row of its own form), ' +
          'so the rename could not be proved complete; nothing was written for it.', [UnindexedSkipped]));
      if WithSkipped > 0 then
        Writeln(ErrOutput, Format('skipped (with-block): %d -- the field is read bare inside a `with`, a site the index ' +
          'holds no reference for; nothing was written for it.', [WithSkipped]));
      if Length(NamingTargets) > 0 then
      begin
        { Naming-prefix autofixes rewrite the declaration + every use the ref
          index knows about. The index holds a ref for a bare field read in the
          class's own methods (probed, pinned by run_rules_fix_default_on.ps1 C1),
          so no review warning is printed; the one shape it cannot see, a bare
          read inside with, is skipped and counted above. }
        Rename:= PlanMultiOwnerNaming(AArgs, NFHintDb, Cfg.Naming, NamingTargets);
        Inc(FixCount, Rename.Applied);

        var NFCount: Integer;
        var NFSkipped: Integer;
        var NFStale: Integer;
        var NFRefused: TArray<string>;
        var NFEdits: TArray<TTextEdit>:= DRagLint.Refactor.NamingFix.BuildNamingFixEdits(AStore, FixLibs, NamingTargets, Cfg.Naming, NFCount, NFSkipped, NFStale, NFRefused);
        if Length(NFEdits) > 0 then
        begin
          Edits:= Edits + NFEdits;
          Inc(FixCount, NFCount);
          Inc(NamingRenames, NFCount);
        end;
        { E-RENAME-OTHER-PATHS: the proof `rename --apply` runs refused these; a preview says the same as the apply. }
        NamingRefusals:= NFRefused;
        if Length(NFRefused) > 0 then
        begin
          Writeln(ErrOutput, Format('skipped (not-proved): %d -- every occurrence must be decided before a naming fix writes; nothing was written for it.', [Length(NFRefused)]));
          for var NR in NFRefused do Writeln(ErrOutput, 'drag-lint: note: ' + NR);
          if (AArgs.FixLine > 0) and (Rename.Refusal = '') then Rename.Refusal:= string.Join('; ', NFRefused);
        end;
        Inc(NFSkippedTotal, NFSkipped);
        Inc(NFStaleTotal, NFStale);
        { The dry run IS the confirmation now that no opt-in gates a rename: say
          how many symbols are renamed and in how many projects BEFORE --apply
          writes. stderr keeps a --json stdout clean. }
        var RenameOwners: TArray<string>:= nil;
        for var RP: TTargetPlan in Rename.Plans do
          if RP.Decision = rdApply then
            for var RO: TOwnerReport in RP.Owners do
              if (RO.RefCount > 0) and not MatchText(RO.Owner.SectionName, RenameOwners) then
                RenameOwners:= RenameOwners + [RO.Owner.SectionName];
        if Rename.Applied + NFCount > 0 then
          Writeln(ErrOutput, Format('rename: %d symbol(s) across %d project(s)',
            [Rename.Applied + NFCount, Max(1, Length(RenameOwners))]));
        { The single-project naming renames this run makes, for the IDE's Fix all
          confirmation. Only under --fix-naming, so an ordinary run's output is
          unchanged (spec criterion 15); stderr keeps a --json stdout clean. }
        if AArgs.FixNaming then Writeln(ErrOutput, Format('rename-local: %d', [NFCount]));
        { The hint is the PROJECT form, never `index <dir> --db`: a folder
          reindex of a project DB widens it permanently. }
        if NFSkipped > 0 then
          Writeln(ErrOutput, Format('drag-lint: warning: naming autofix skipped %d edit(s) whose recorded position no longer holds '
            + 'the identifier being renamed -- the index is stale for the target file(s). Nothing was written at those sites; '
            + 'reindex (%s) and re-run.', [NFSkipped, NamingReindexHint(AArgs, NFHintDb)]));
        if NFStale > 0 then
          Writeln(ErrOutput, Format('drag-lint: warning: naming autofix skipped %d finding(s) whose symbol the index holds in that file '
            + 'but not at that position -- the index is stale for the target file(s). Nothing was written for them; '
            + 'reindex (%s) and re-run.', [NFStale, NamingReindexHint(AArgs, NFHintDb)]));
      end;
    end;

    { PART (B): the raise-bare-exception CALL-SITE rewrite. Store-backed like
      doc-drift above -- it must read the exceptions unit's managed block to
      learn what each message's class is actually CALLED, so it cannot come out
      of the pure-text BuildAutofixEdits. Targeted, so it inherits the ownership
      and --project filters exactly as the doc-drift edits do. }
    begin
      var WantExcFix: Boolean:= False;
      for F in FixSet do
        if SameText(F.RuleId, 'raise-bare-exception') then
        begin
          WantExcFix:= True;
          Break;
        end;
      if WantExcFix then
      begin
        var ExcCount: Integer            := 0  ;
        var ExcNotes: TArray<string>     := nil;
        var ExcEdits: TArray<TTextEdit>  := BuildExceptionRewriteEdits(AArgs, AStore, FixSet, ExcCount, ExcNotes);
        if Length(ExcEdits) > 0 then
        begin
          Edits:= Edits + ExcEdits;
          { ExcCount counts REWRITTEN SITES, not edits: the uses-clause insertion
            rides along once per file and is not a finding anyone fixed. Counting
            edits instead would inflate the summary by one per file. }
          Inc(FixCount, ExcCount);
        end;
        { Say why nothing happened. The two common cases -- exceptions-sync has
          not been run, and a file skipped for testing the class exactly -- are
          both indistinguishable from "the fix is broken" if reported as silence. }
        for var N: string in ExcNotes do Writeln(ErrOutput, 'drag-lint: ' + N);
      end;
    end;

    { See ScopeWalkEditsToClosure: a directory WALK must not write outside the
      project, and this is the one place every edit builder has finished. }
    var WalkDropped: TArray<string>:= nil;
    Edits:= ScopeWalkEditsToClosure(AArgs, AStore, Edits, WalkDropped);
    if Length(WalkDropped) > 0 then
    begin
      Writeln(ErrOutput, Format('drag-lint: %d file(s) were NOT rewritten -- a directory walk reached them, '
        + 'but no project in this index compiles them. Name one explicitly to fix it anyway.', [Length(WalkDropped)]));
      for var WD: string in WalkDropped do Writeln(ErrOutput, '  skipped: ' + WD);
    end;
    if AArgs.Apply then GuardRenameWrites(AArgs, Rename, FixCount);
    Edits:= Edits + Rename.Edits;
    { P14 (v151 GATE): with --project naming an existing .dproj every write goes through the compile gate BY DEFAULT.
      --no-compile-gate writes unbuilt -- except a naming rename, which edits a declaration and every use and is
      always built (148 RN). Without a .dproj nothing builds, as before. }
    { T09 (1.51.1): a naming rename with only --db is gated by the DB's own project, and a rename in a unit other
      projects compile builds every one of them (NamingFixGateProject, NamingGateAlsoProjects). }
    var GateArgs:= AArgs;
    GateArgs.ProjectPath:= NamingFixGateProject(AArgs, NamingRenames + Rename.Applied > 0);
    var GateProjectKnown: Boolean:= GateArgs.ProjectPath <> '';
    if not GateProjectKnown then GateArgs.ProjectPath:= AArgs.ProjectPath;
    var GateWrite: Boolean:= AArgs.CompileGate
      or (GateProjectKnown and ((not AArgs.NoCompileGate) or (NamingRenames + Rename.Applied > 0)));
    var GateNotes: TArray<string>;
    var GateAlso: TArray<string>:= NamingGateAlsoProjects(Rename.Plans, GateArgs.ProjectPath, GateNotes);
    if GateWrite and AArgs.Apply and not AArgs.CompileGate then
      Writeln(ErrOutput, if AArgs.NoCompileGate
        then 'drag-lint: note: naming renames are written through the compile gate of ' + ExtractFileName(GateArgs.ProjectPath) + ' even with --no-compile-gate'
        else 'drag-lint: note: --fix --apply writes through the compile gate of ' + ExtractFileName(GateArgs.ProjectPath) + ' (--no-compile-gate writes unbuilt)');
    if GateWrite and (Length(GateAlso) > 0) then
      Writeln(ErrOutput, 'drag-lint: note: the compile gate also builds ' + string.Join(', ', GateAlso) + ' -- they compile the renamed unit(s)');
    if GateWrite then
      for var GN in GateNotes do Writeln(ErrOutput, 'drag-lint: note: ' + GN);
    { 1.52 BK-GATE B23 (owner ruling 2026-11-18): with an index (--db) a fix that no project builds is REFUSED,
      not written unbuilt; --no-compile-gate is the explicit opt-out. A loose file with no index is unchanged. }
    var NoProjectCheck: Boolean:= AArgs.Apply and (not GateWrite) and (not AArgs.NoCompileGate);
    if NoProjectCheck and (AArgs.DbPath <> '') and (Length(Edits) > 0) and not FixEditsUnderTestSeam(Edits) then
    begin
      var UnitProject, UnitMsg: string;
      var Seen:= TDictionary<string, Boolean>.Create;
      try
        for var Ed in Edits do
          if Seen.TryAdd(LowerCase(Ed.FilePath), True) then
          begin
            if ResolveFixerGate('lint --fix', '', AArgs.DbPath, Ed.FilePath, False, UnitProject, UnitMsg) = fgvRefused then
            begin
              Writeln(ErrOutput, UnitMsg);
              var Missing:= NoProjectFile(AArgs.ProjectPath);
              if Missing <> '' then Writeln(ErrOutput, 'drag-lint: note: ', Missing);
              Exit(2);
            end;
            if not GateWrite then
            begin
              GateWrite:= True;
              GateArgs.ProjectPath:= UnitProject;
              Writeln(ErrOutput, UnitMsg);
            end;
          end;
      finally
        Seen.Free;
      end;
    end;
    { ONE PASS NEVER WRITES MIXED BYTES: a finding whose edits overlap an earlier
      finding's (two rules rewriting one span) is withheld WHOLE and reported
      deferred; the next --fix pass re-lints and applies it.
      tests\autofix\run_fix_overlap_deferred.ps1. }
    var GateRefused: Boolean:= False;
    var FixWrite: TFixWrite:= Default(TFixWrite); { what the write left in the files; 2.1 N32: with the files the gate's retry left out }
    var DeferredOwners: TArray<string>;
    Edits:= DeferConflictingFixes(Edits, DeferredOwners);
    if Length(DeferredOwners) > 0 then Dec(FixCount, Length(DeferredOwners));
    { lane IATOM: ALL-OR-NOTHING per fix. A fix one of whose edits no longer
      matches the file (stale index, a file changed since it was read) is
      withdrawn WHOLE before anything is written -- never its insert without
      its removal (E2004). DLTester DLT.T4bs4.UsesMovableToImplementation (uJ). }
    var DeclinedOwners: TArray<string>;
    Edits:= TTextEditApplier.WithdrawBrokenFixes(Edits, DeclinedOwners);
    var DeclineSuffix: string:= '';
    if Length(DeclinedOwners) > 0 then
    begin
      Dec(FixCount, Length(DeclinedOwners));
      if FixCount < 0 then FixCount:= 0;
      DeclineSuffix:= Format(', %d declined (%s)', [Length(DeclinedOwners), DECLINE_STALE_REASON]);
      Writeln(ErrOutput, Format('drag-lint: %d fix(es) declined -- %s; none of their edits were written. ' +
        'Reindex and run --fix again.', [Length(DeclinedOwners), DECLINE_STALE_REASON]));
    end;
    { MSG312: neither a project nor an index knows the file, so no build proves the repairs; the unit is compiled by itself }
    var Loose: TLooseCheck:= Default(TLooseCheck);
    var LooseHeld: Integer:= 0;
    if AArgs.Apply and (not GateWrite) and (Length(Edits) > 0) and not FixEditsUnderTestSeam(Edits) then
    begin
      Loose:= CheckLooseFiles(Edits, LooseOptionsOf(AArgs));
      LooseHeld:= MarkHeldFixes(TierBook, Targeted, Edits, Loose);
      Edits:= Loose.Edits;
      FixCount:= Max(0, FixCount - LooseHeld);
      for var LooseLine: string in Loose.Lines do Writeln(ErrOutput, 'drag-lint: ' + LooseLine);
    end;
    { 2.4 DLAUTOFIX24: every row's tier, from what the fixers returned. A deferred fix whose code a precedence
      winner rewrote is superseded (2.1a): it is not reported as deferred -- a second pass would not apply it. }
    var TierEdited: TDictionary<string, Boolean>:= FixEditedKeys(Edits, Targeted);
    var Superseded: Integer;
    try
      Superseded:= ResolveFixTiers(TierBook, Targeted, TierEdited, DeferredOwners, DeclinedOwners, Rename.Plans, NamingRefusals);
    finally
      TierEdited.Free;
    end;
    for var Unsaid: string in UnexplainedLines(TierBook, Targeted) do Writeln(ErrOutput, Unsaid);
    if Length(DeferredOwners) - Superseded > 0 then
      Writeln(ErrOutput, Format('drag-lint: %d fix(es) deferred -- their edits overlap an earlier fix in this pass; ' +
        'run --fix again to apply them.', [Length(DeferredOwners) - Superseded]));
    if Superseded > 0 then
      Writeln(ErrOutput, Format('drag-lint: %d fix(es) superseded -- a more specific rule''s fix rewrites the same code.', [Superseded]));
    { 1.70 LSPV-2: --verify-edits asks DelphiLSP about the new texts before anything is written. }
    var VerifyExit: Integer:= 0;
    if AArgs.VerifyEdits and AArgs.Apply and (FixCount > 0) then
    begin
      var Planned: TPlannedWrite:= Default(TPlannedWrite);
      if SameText(ExtractFileExt(GateArgs.ProjectPath), '.dproj') then Planned.Project:= GateArgs.ProjectPath;
      Planned.DbPath:= AArgs.DbPath;
      Planned.Files:= EditedFiles(Edits);
      Planned.AlsoProjects:= GateAlso;
      var Check: TWriteCheck:= CheckBeforeWrite(AArgs, Planned);
      VerifyExit:= Check.ExitCode;
      if VerifyExit <> 0 then
      begin
        Writeln(ErrOutput, 'REFUSED (verify-edits): lint --fix: ', Check.Refusal);
        GateRefused:= True;
        FixWrite.State:= fwsRefused;
      end;
    end
    else if AArgs.VerifyEdits and not AArgs.Apply then
      Writeln(ErrOutput, 'drag-lint: note: --verify-edits checks an edit before it is written; without --apply nothing is written or checked.');
    { 2.1 F01B: --preview-json -- refactor-preview/1 of the edits the --apply above would write (lint: extract-constant only), or why none.
      2.4 PREVIEWJSON24: lint-all --fix --preview-json prints the whole plan (the certain edits) with the possible / suggestion fixes as
      notes; no edit at all is a valid, empty preview there. }
    if AArgs.PreviewJson then
    begin
      if SameText(AArgs.Command, 'lint-all') then
      begin
        var PlanPreview: TRefactorPreview:= TRefactorPreview.Make('lint-all', 'fix', PreviewApplyCmdOfProcess);
        PreviewAddEdits(PlanPreview, Edits);
        if Length(DeclinedOwners) > 0 then PlanPreview.Refuse(PREVIEW_REFUSE_STALE_FILE, DECLINE_STALE_REASON)
        else PreviewAddTierNotes(PlanPreview, Targeted, TierBook);
        Exit(EmitPreview(PlanPreview));
      end;
      var PreviewTarget: string:= PREVIEW_LINT_FIX_RULE + ' ' + AArgs.InFile + ':' + IntToStr(AArgs.FixLine);
      if Length(Edits) > 0 then
      begin
        var LintPreview: TRefactorPreview:= TRefactorPreview.Make('lint', PreviewTarget, PreviewApplyCmdOfProcess);
        PreviewAddEdits(LintPreview, Edits);
        PreviewAddTierNotes(LintPreview, Targeted, TierBook);
        Exit(EmitPreview(LintPreview));
      end;
      if Length(DeclinedOwners) > 0 then Exit(EmitRefusedPreview('lint', PreviewTarget, PREVIEW_REFUSE_STALE_FILE, DECLINE_STALE_REASON));
      Exit(EmitRefusedPreview('lint', PreviewTarget, PREVIEW_LINT_FIX_RULE + '-refused',
        if LastFixRefusal <> '' then LastFixRefusal else 'no literal to extract at that position'));
    end;
    { 2.16: --apply ends with 1 when a change it was asked for is not written: a refused or dropped rename, a repair of a stale index,
      one the unit does not compile with. It ended with 0, which a script reads as "repaired". }
    var RefusedFix: string:= if FixCount = 0 then LastFixRefusal else '';
    var Refusals: string:= Rename.Refusal + RefusedFix + string.Join('', NamingRefusals + DeclinedOwners);
    var LeftUndone: Boolean:= AArgs.Apply and ((Refusals <> '') or (NFStaleTotal + NFSkippedTotal + LooseHeld + DroppedRenames(Rename.Plans) > 0));
    if AArgs.AsJson or SameText(AArgs.Format, 'json') then
    begin
      { Structured per-finding output so an AI orchestrator can drive fixes
        token-free. Build the JSON from the TARGETED findings, apply (when
        --apply) writing a .bak unless --no-backup, then emit the array.
        Minor 1: 'applied'/'preview' reflect whether an edit was actually
        produced for THIS finding (keyed by file|line), not merely that --apply
        was passed -- a fixable-rule finding whose branch guard produced no edit
        (or a non-fixable finding) reports applied=false. }
      { Key edits by file|line|rule so two findings on the same line are not
        conflated -- BuildAutofixEdits emits at most one edit per fixable finding,
        and the edit's line matches the finding's StartLine, so file|line|rule
        uniquely maps an emitted edit back to its finding. }
      var EditedKeys: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        { Edits carry no rule id, so re-derive the edited keys from the Targeted
          findings whose rule produced a fix: an edit exists at (file, StartLine)
          AND the rule is fixable. This is exact because each fixable finding emits
          one edit on its own StartLine. }
        var EditLineKeys: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
        try
          { OWNED edits first (BuildAutofixEdits stamps Owner = FixOwnerKey of the finding
            whose fixer returned them): a fix that edits away from its line -- a uses
            entry, a FreeAndNil before inherited, doc lines above -- is still its
            finding's. The (file, line) match stays only for UNOWNED edits (the
            store-backed builders: doc-drift, naming, raise-bare-exception, per-file fixers). }
          for var Ed: TTextEdit in Edits do
            if Ed.Owner <> '' then EditedKeys.AddOrSetValue(Ed.Owner, True)
            else EditLineKeys.AddOrSetValue(LowerCase(Ed.FilePath) + '|' + IntToStr(Ed.Line), True);
          for F in Targeted do
            if IsFixableRule(F.RuleId) and EditLineKeys.ContainsKey(LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine)) then
              EditedKeys.AddOrSetValue(FixOwnerKey(F), True);
        finally
          EditLineKeys.Free;
        end;
        if AArgs.Apply and (FixCount > 0) and not GateRefused then
        begin
          var Before: TArray<TDfmwOutput>:= FilesOfEdits(Edits);
          if GateWrite then
          begin
            var GateTouched: Integer;
            { 1.61 GATE: listens on the stand-down channel, as the text path below. }
            if AArgs.DbPath <> '' then OpenGateStandDown('lint --fix', AArgs.DbPath);
            try
              GateRefused:= not ApplyEditsGatedRetry(Edits, 'lint --fix', GateArgs, GateTouched, FixWrite, GateAlso);
            finally
              CloseGateStandDown;
            end;
          end
          else
          begin
            var Unwritten: Integer;
            if (TTextEditApplier.Apply(Edits, not AArgs.NoBackup, Unwritten) = 0) and (Unwritten > 0) then
            begin { 2.14: the writer said why on stderr; nothing is applied }
              GateRefused:= True;
              FixWrite.State:= fwsRefused;
            end
            else SayUnbuilt(Loose, not AArgs.NoBackup);
            if Unwritten > RepeatedEdits(Edits) then LeftUndone:= True;
          end;
          KeepForUndo(Before);
        end;
        JArr:= TJSONArray.Create;
        try
          for F in Targeted do
          begin
            { 2.4 DLAUTOFIX24: a withheld (deferred / declined) fix has no edit even when another fix's unowned edit
              shares its line -- the (file, line) match alone reported it previewed }
            var HasEdit: Boolean:= EditedKeys.ContainsKey(FixOwnerKey(F)) and not WaitsForNextPass(F) and not MatchText(FixOwnerKey(F), DeferredOwners)
              and not MatchText(FixOwnerKey(F), DeclinedOwners);
            JObj:= TJSONObject.Create;
            JObj.AddPair('file' , F.FilePath);
            JObj.AddPair('line' , TJSONNumber.Create(F.StartLine));
            JObj.AddPair('rule' , F.RuleId);
            JObj.AddPair('fixable', TJSONBool.Create(IsFixableRule(F.RuleId)));
            JObj.AddPair('applied', TJSONBool.Create(AArgs.Apply and HasEdit and not GateRefused and
              not MatchText(ExpandFileName(F.FilePath), FixWrite.LeftOut)));
            if AArgs.Apply and HasEdit then JObj.AddPair('write_state', FIX_WRITE_IDS[FixWrite.StateOf(F.FilePath)]); { 2.10 }
            JObj.AddPair('preview', TJSONBool.Create((not AArgs.Apply) and HasEdit));
            JObj.AddPair('risky' , TJSONBool.Create(IsRiskyFixRule(F.RuleId)));
            { 2.4 DLAUTOFIX24: the tier, its reason, the winner of an overlap, the suggestion text }
            var TierRow: TFixTierRow;
            TierBook.TryGet(FixTierKey(F), TierRow);
            JObj.AddPair('fix_tier', if TierRow.Tier = '' then FIX_TIER_NONE else TierRow.Tier);
            if TierRow.Reason <> '' then JObj.AddPair('possible_reason', TierRow.Reason);
            if TierRow.SupersededBy <> '' then JObj.AddPair('superseded_by', TierRow.SupersededBy);
            if TierRow.Tier = FIX_TIER_SUGGESTION then JObj.AddPair('suggestion', SuggestionTextOf(F.RuleId));
            if (MatchText(FixOwnerKey(F), DeferredOwners) or WaitsForNextPass(F)) and (TierRow.SupersededBy = '') then JObj.AddPair('deferred', TJSONBool.Create(True));
            if MatchText(FixOwnerKey(F), DeclinedOwners) then
            begin
              JObj.AddPair('declined', TJSONBool.Create(True));
              JObj.AddPair('decline_reason', DECLINE_STALE_REASON);
            end;
            { Multi-project rename: the owners and, when it applies, why the
              rename was dropped (spec criterion 14). Absent for a
              single-project unit. }
            AddRenameJson(JObj, Rename.Plans, F);
            JArr.AddElement(JObj);
          end;
          for var UnreadRow: TJSONObject in UnreadableNoteRows + RuleSkipRows do { 2.7: what the run left out }
          begin
            MarkNoticeRow(UnreadRow);
            JArr.AddElement(UnreadRow);
          end;
          EmitFindingsDoc(AArgs, JsonDocText(JArr)); { 2.8: --output holds for the fix report too }
        finally
          JArr.Free;
        end; // try
      finally
        EditedKeys.Free;
      end; // try
      Writeln(ErrOutput, FixTierSummaryLine(TierBook, Targeted, DeferredOwners, AArgs.Apply, FixWrite, Edits)); { 2.4 DLAUTOFIX24: stdout stays the array }
      Exit(if VerifyExit <> 0 then VerifyExit else if GateRefused or Loose.Failed or LeftUndone or (FixWrite.LeftOut <> nil) then 1 else 0);
    end; // if
    if VerifyExit <> 0 then Exit(VerifyExit);

    { Empty unless the naming stale-position guard dropped something, so the
      summary line stays byte-identical on the ordinary path. }
    var SkipSuffix: string:= '';
    if NFSkippedTotal > 0 then SkipSuffix:= Format(', %d skipped (stale index)', [NFSkippedTotal]);
    { Stale-position FINDINGS lead; edits keep the historical wording when they
      are the only kind, and say "edit(s)" when both appear so the two units
      are not read as one number. }
    var StaleSuffix: string:= '';
    if NFStaleTotal > 0 then
    begin
      StaleSuffix:= Format(', %d skipped (stale index)', [NFStaleTotal]);
      if NFSkippedTotal > 0 then SkipSuffix:= Format(', %d edit(s) skipped (stale index)', [NFSkippedTotal]);
    end;

    { Multi-project renames this run dropped (an unverified owner, or stale at
      write). Not "no fixable findings": ORM3 BASICS.PAS previewed 75, the apply
      dropped all 75 on an owner it could not verify, and the IDE said "no
      fixable findings (of 91)" -- the user saw nothing happen (2026-10-16). }
    var RenameDropped: Integer:= DroppedRenames(Rename.Plans);
    var DropReason: string:= '';
    for var DP: TTargetPlan in Rename.Plans do
      if (DP.Decision = rdDropped) and (DropReason = '') then DropReason:= DP.Reason;
    var DropSuffix: string:= if RenameDropped > 0 then Format(', %d rename(s) not written', [RenameDropped]) else '';

    { Every naming finding that could have been fixed was lost to a stale index:
      "no fixable findings" would read as "cannot be fixed" (spec criterion 13),
      so say how many were skipped and how to reindex instead. }
    { 2.4 DLAUTOFIX24: --diff -- the reviewable plan (certain hunks, possible rows with their command, suggestions)
      in place of the dry-run listing; writes nothing. }
    if AArgs.ShowDiff and not AArgs.Apply then
    begin
      EmitFixDiff(Edits, Targeted, TierBook, AStore, Cfg.Naming, NFHintDb);
      Writeln(FixTierSummaryLine(TierBook, Targeted, DeferredOwners, False, FixWrite, Edits));
      Exit(0);
    end;
    { 2.4 DLAUTOFIX24: the tiers, ahead of the autofix: line the plugin reads last; 2.10: with --apply after the write }
    if (FixCount = 0) or not AArgs.Apply then Writeln(FixTierSummaryLine(TierBook, Targeted, DeferredOwners, AArgs.Apply, FixWrite, Edits));
    { A refused single-finding rename (spec criterion 9) IS the summary: the
      plugin reads the LAST autofix: line, so the refusal must be it. }
    if (FixCount = 0) and (Rename.Refusal <> '') then
      Writeln('autofix: rename refused -- ' + Rename.Refusal)
    else if (FixCount = 0) and (RenameDropped > 0) then
      Writeln(Format('autofix: nothing written -- %d rename(s) dropped: %s', [RenameDropped, DropReason]))
    else if (FixCount = 0) and (NFStaleTotal + NFSkippedTotal > 0) then
      Writeln(Format('autofix: 0 fixable finding(s)%s%s -- reindex: %s',
        [StaleSuffix, SkipSuffix, NamingReindexHint(AArgs, NFHintDb)]))
    else if (FixCount = 0) and (DeclineSuffix <> '') then
      Writeln(Format('autofix: nothing written%s -- reindex and run --fix again', [DeclineSuffix]))
    else if (FixCount = 0) and (LooseHeld > 0) then
      Writeln(Format('autofix: nothing written -- %d repair(s): %s', [LooseHeld,
        if Loose.Failed then 'the unit does not compile with them' else 'the unit could not be compiled']))
    else if AArgs.Apply and (RefusedFix <> '') then Writeln('autofix: nothing written -- ' + RefusedFix)
    else if FixCount = 0 then Writeln('autofix: no fixable findings (of ' + IntToStr(Length(Targeted)) + ' finding(s))'
      + (if HeldCount > 0 then Format('; %d possible fix(es) are written only with --fix-rule <id>', [HeldCount]) else ''))
    else if AArgs.Apply then
    begin
      { The applier runs the SAME stale-position check a second time, at write
        time -- it can drop an edit the build-time check passed (the file moved
        underneath us in between) or one from a producer that has no build-time
        check of its own. Fold those into the same "skipped (stale index)"
        suffix rather than reporting them separately. }
      var ApplySkipped: Integer;
      var Touched: Integer;
      var LeftOutEdits: Integer:= 0;
      var Repeated: Integer:= 0;
      var Before: TArray<TDfmwOutput>:= FilesOfEdits(Edits);
      if GateWrite then
      begin
        ApplySkipped:= 0;
        { 1.61 GATE: `drag-lint shutdown --db` reaches the build this write waits on (rolled back, exit 1), as B21. }
        if AArgs.DbPath <> '' then OpenGateStandDown('lint --fix', AArgs.DbPath);
        try
          if not ApplyEditsGatedRetry(Edits, 'lint --fix', GateArgs, Touched, FixWrite, GateAlso) then
          begin
            Writeln(FixTierSummaryLine(TierBook, Targeted, DeferredOwners, True, FixWrite, Edits));
            Exit(1);
          end;
        finally
          CloseGateStandDown;
        end;
        { 2.1 N32: the left-out files' edits were not written; they count as neither written nor skipped }
        for var Ed: TTextEdit in Edits do
          if MatchText(ExpandFileName(Ed.FilePath), FixWrite.LeftOut) then Inc(LeftOutEdits);
      end
      else
      begin
        Touched:= TTextEditApplier.Apply(Edits, not AArgs.NoBackup, ApplySkipped);
        if (Touched = 0) and (ApplySkipped > 0) then FixWrite.State:= fwsRefused { 2.14: the writer said why on stderr; nothing is applied }
        else SayUnbuilt(Loose, not AArgs.NoBackup);
        Repeated:= Min(ApplySkipped, RepeatedEdits(Edits));
        Dec(ApplySkipped, Repeated);
        if ApplySkipped > 0 then LeftUndone:= True;
      end;
      KeepForUndo(Before);
      Writeln(FixTierSummaryLine(TierBook, Targeted, DeferredOwners, True, FixWrite, Edits));
      { Report EDITS WRITTEN, not fixable FINDINGS. FixCount counts findings and
        one doc-drift finding emits a delete+insert PAIR, so `applied FixCount`
        overstated the work whenever anything was refused -- it printed
        "autofix: applied 11 fix(es) across 0 file(s), 22 skipped", which is
        self-contradictory on its face: eleven fixes applied to no files. }
      var Written: Integer:= Length(Edits) - ApplySkipped - LeftOutEdits - Repeated;
      if LeftOutEdits > 0 then
        DropSuffix:= DropSuffix + Format(', %d edit(s) in %d file(s) left out (compile error)', [LeftOutEdits, Length(FixWrite.LeftOut)]);
      if ApplySkipped > 0 then
        SkipSuffix:= Format(', %d %sskipped (stale index)', [NFSkippedTotal + ApplySkipped, IfThen(NFStaleTotal > 0, 'edit(s) ', '')]);
      Writeln(Format('autofix: applied %d edit(s) across %d file(s)%s%s%s%s%s', [Written, Touched, StaleSuffix, SkipSuffix, DropSuffix, DeclineSuffix, (if AArgs.NoBackup then '' else if GateWrite then ' (built; no backup kept)' else ' (.bak written)')]) + PossibleNote);
    end
    else
    begin
      Write(TTextEditApplier.RenderDryRun(Edits));
      var HasRisky: Boolean:= False;
      for F in Targeted do
        if IsRiskyFixRule(F.RuleId) then
        begin
          HasRisky:= True;
          Break;
        end;
      if HasRisky then Writeln('[risky] one or more fixes are behaviour-changing -- review before --apply.');
      Writeln(Format('autofix: %d fixable finding(s)%s%s%s%s -- pass --apply to write', [FixCount, StaleSuffix, SkipSuffix, DropSuffix, DeclineSuffix]) + PossibleNote);
    end;
    { Other fixes on the line went ahead; the refused rename still has to be
      the last autofix: line the plugin reads. }
    if (FixCount > 0) and (Rename.Refusal <> '') then Writeln('autofix: rename refused -- ' + Rename.Refusal);
    Exit(if Loose.Failed or LeftUndone or (FixWrite.State = fwsRefused) or (FixWrite.LeftOut <> nil) then 1 else 0);
  end; // if

  { 3: output. Compliance labels (rules\compliance.json): JSON gets a `compliance` object per labelled finding;
    text gets the  [CWE-476] suffix only under `--labels` -- default text is byte-identical to before. }
  var CompTbl: TComplianceTable:= nil;
  var CompErr: string:= '';
  var IsJsonOut: Boolean:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  if (IsJsonOut or AArgs.ShowLabels) and not SameText(AArgs.Format, 'sarif') then
  begin
    CompTbl:= TComplianceTable.Shared(AArgs.RulesDir, CompErr);
    if CompTbl.Missing then Writeln(ErrOutput, 'drag-lint: note: rules\compliance.json not found; compliance labels are empty');
    if CompErr <> '' then Writeln(ErrOutput, 'drag-lint: ' + CompErr);
  end;
  if AArgs.ShowLabels and not IsJsonOut and not SameText(AArgs.Format, 'sarif') then
    for var LI: Integer:= 0 to High(Survivors) do
    begin
      var Lb: TComplianceLabels;
      CompTbl.TryGet(Survivors[LI].RuleId, Lb);
      Survivors[LI].Message:= Survivors[LI].Message + Lb.Suffix;
    end;
  { 2.4 META24: every notice of the run as a row (kind notice): the converted findings, the census, the own-filter rows, the run rows. }
  var NoticeRows: TObjectList<TJSONObject>:= TObjectList<TJSONObject>.Create(True);
  try
    for var NF: TLintFinding in NoticeFindings do NoticeRows.Add(NoticeRowOfFinding(NF));
    if EdgeCensus.InPlay then NoticeRows.Add(EdgeCensus.NoteRow);
    var OwnSkipRow: TJSONObject:= if AOwnFilter = nil then nil else AOwnFilter.JsonRow;
    if OwnSkipRow <> nil then NoticeRows.Add(OwnSkipRow);
    var OwnBadRow: TJSONObject:= if AOwnFilter = nil then nil else AOwnFilter.MalformedRow;
    if OwnBadRow <> nil then NoticeRows.Add(OwnBadRow);
    if Assigned(ARunNoteRows) then
      for var RunRow: TJSONObject in ARunNoteRows() do
        if RunRow <> nil then NoticeRows.Add(RunRow);
    { 2.4 STALEREIDX24 + META24: the stale-index outcome is a notice too (the registry lists it), not a finding }
    for var StaleRow: TJSONObject in StaleIndexNoteRows do
      NoticeRows.Add(StaleRow);
    for var MissRow: TJSONObject in MissingIndexedNoteRows do NoticeRows.Add(MissRow); { 2.5 STALEDBNOTICE25 }
    for var LockRow: TJSONObject in UnreadableNoteRows do NoticeRows.Add(LockRow); { 2.6 LOCKENABLE26 }
    for var SkipRow: TJSONObject in RuleSkipRows do NoticeRows.Add(SkipRow); { 2.7 }
    for var NRow: TJSONObject in NoticeRows do MarkNoticeRow(NRow);
    if AArgs.NoticesFile <> '' then
    begin
      var NJson: TJSONArray:= TJSONArray.Create;
      try
        for var NRow: TJSONObject in NoticeRows do NJson.AddElement(TJSONObject(NRow.Clone));
        WriteOutputFile(AArgs.NoticesFile, JsonDocText(NJson) + sLineBreak);
      finally
        NJson.Free;
      end;
    end;
    { --quiet: a 2>&1 capture of --json must stay one document; the notices are still in --notices-file }
    if (NoticeRows.Count > 0) and not AArgs.NoticesInFindings and not AArgs.Quiet then
      Writeln(ErrOutput, 'drag-lint: ' + NoticesSummaryLine(NoticeRows));
  if SameText(AArgs.Format, 'sarif') then EmitFindingsDoc(AArgs, SarifWithNotifications(DRagLint.Output.Sarif.TSarifWriter.ToJson(Survivors, VERSION, SarifMetaLookup(AArgs.RulesDir), Prints), NoticeRows))
  else if AArgs.AsJson or SameText(AArgs.Format, 'json') then
  begin
    EmitFindingsPieces(AArgs, procedure(const AEmit: TTextEmit)
    begin
      var Rows: TJsonRowWriter:= TJsonRowWriter.Create(AEmit);
      try
      for var Item: TLintFinding in Survivors do
      begin
        var JObj: TJSONObject:= TJSONObject.Create;
        JObj.AddPair('rule'      , Item.RuleId  );
        JObj.AddPair('severity'  , Item.Severity);
        JObj.AddPair('file_path' , Item.FilePath);
        JObj.AddPair('start_line', TJSONNumber.Create(Item.StartLine));
        JObj.AddPair('start_col' , TJSONNumber.Create(Item.StartCol ));
        JObj.AddPair('end_line'  , TJSONNumber.Create(Item.EndLine  ));
        JObj.AddPair('end_col'   , TJSONNumber.Create(Item.EndCol   ));
        JObj.AddPair('message' , Item.Message );
        { Only for the whole-routine metric rules, and only when measured: an
          absent key says "this rule has no metric", which a 0 would not. }
        if Item.Metric > 0 then JObj.AddPair('metric', TJSONNumber.Create(Item.Metric));
        { E18 T15b: the verb that fixes it (per-file circular-uses); absent = no such verb }
        if Item.FixHint <> '' then JObj.AddPair('fix_hint', Item.FixHint);
        var CompLb: TComplianceLabels;
        CompTbl.TryGet(Item.RuleId, CompLb);
        if not CompLb.IsEmpty or (Length(CompLb.Owasp) > 0) then JObj.AddPair('compliance', ComplianceToJson(CompLb, False));
        if Length(Item.Path) > 0 then JObj.AddPair('path', TaintPathToJson(Item.Path));
        { TAINTDEDUP 1.52: every distinct path into this sink (shortest first) when there is more than one }
        if Length(Item.Paths) > 1 then
        begin
          var JPaths: TJSONArray:= TJSONArray.Create;
          for var OnePath: TArray<TLintLocation> in Item.Paths do JPaths.AddElement(TaintPathToJson(OnePath));
          JObj.AddPair('paths', JPaths);
        end;
        if Item.Via <> '' then JObj.AddPair('via', Item.Via); { 2.2 LSPLINT guard 2: only on a finding an lsp edge made }
        if Item.Certainty <> '' then JObj.AddPair('certainty', Item.Certainty); { 2.4 UNUSEDUNIT24: certain / possible }
        Rows.Add(JObj);
      end;
      { 2.4 META24: the notices stay out of the array (--notices-file); --notices-in-findings restores the 2.3 shape,
        without the kind member a 2.3 consumer never saw. The census, own-filter and run rows were built once above. }
      if AArgs.NoticesInFindings then
        for var LegacyRow: TJSONObject in NoticeRows do
        begin
          var Copy23: TJSONObject:= TJSONObject(LegacyRow.Clone);
          Copy23.RemovePair('kind').Free;
          Rows.Add(Copy23);
        end
      else { 2.7 LOCK27: a file that was not read is in the document itself, with its kind member }
        for var UnreadRow: TJSONObject in UnreadableNoteRows + RuleSkipRows do
        begin
          MarkNoticeRow(UnreadRow);
          Rows.Add(UnreadRow);
        end;
      Rows.Finish;
      finally
        Rows.Free;
      end; // try
    end);
  end // if
  else if Assigned(AEmitText) then
  begin
    { 2.2 LSPLINT guard 2: the text line of a finding an lsp edge made ends in [lsp] (a copy: the exit code reads Survivors) }
    var Shown: TArray<TLintFinding>:= Copy(Survivors);
    for var SI: Integer:= 0 to High(Shown) do
      if Shown[SI].Via <> '' then Shown[SI].Message:= Shown[SI].Message + ' [' + Shown[SI].Via + ']';
    AEmitText(Shown);
  end;
  finally
    NoticeRows.Free;
  end;

  { 4: exit code. }
  Result:= ExitCodeFor(Survivors, AArgs.FailOn, IfThen(Length(Survivors) > 0, 1, 0));
end; // function

const
  { THE RULE IDS EACH HEAVY `lint <file>` CHECKER CAN EMIT (D3, INBOX
    defects-found-2026-09-23-rule-work). `lint <file> --rule X` used to run
    every one of these for any X and filter the result, so a one-rule question
    about ArrayHelper.pas -- whose index is the 2 GB platform library -- ran the
    whole-store project pass over ~7,000 library files for 20+ CPU-minutes.

    A checker whose list is SHORT of an id it emits makes `--rule <that id>`
    silently answer 0 -- exactly how D2 hid with-hides-outer-symbol -- so these
    lists are pinned against the emit sites by
    DLTester DLT.T4ds3.LintRuleNarrowsCheckers. Add the id here in the
    same change that adds its emit site. }
  LINT_GATE_TYPE_AWARE: array[0..11] of string = (
    'exhaustive-enum-case', 'float-equality-comparison', 'string-equality-comparison',
    'length-zero-compare', 'freeandnil-on-interface', 'win64-pointer-cast',
    'nativeint-truncation', 'redundant-cast', 'unsafe-typecast-without-is', 'lossy-cast',
    'abstract-method-instantiation', 'interface-object-mixing');
  LINT_GATE_FLOW: array[0..13] of string = (
    'maybe-used-before-assignment', 'maybe-object-leak',
    'used-before-assignment', 'not-assigned-interface', 'double-free', 'function-result-not-set',
    'out-param-not-set', 'overwrite-before-read', 'write-only-local', 'split-variable',
    'loop-var-after-loop', 'object-leak', 'local-only-out-arg', 'dead-store-before-out-arg');
  LINT_GATE_PROJECT_RULES: array[0..57] of string = (
    'unused-public-symbol', 'unused-private-member', 'circular-uses', 'cycle-participant-unit', 'global-only-uses-edge',
    'dfm-property-not-declared', 'dfm-invalid-property-value', 'dfm-class-not-component', 'dependent-project-not-recompiled', 'duplicate-global-decl',
    'uses-global-census', 'discarded-effect-free-result', 'query-name-with-effect',
    'assert-with-side-effect', 'enum-helper-separate-units', 'repeated-type-switch',
    'unused-unit-in-uses', 'god-class', 'enum-ordinal-persisted', 'duplicate-unit-on-search-path',
    'dfm-event-handler-missing', 'dfm-password-edit-unmasked', 'uses-movable-to-implementation', 'virtual-never-overridden',
    'unused-enum-value', 'unused-global', 'read-never-assigned',
    'side-effect-in-short-circuit', 'property-getter-with-effect', 'ui-access-in-thread-transitive',
    'effect-free-in-loop-invariant', 'ancestor-not-in-project', 'opaque-to-analysis', 'datamodule-form-global',
    'global-set-in-initialization-never-freed', 'heavy-initialization', 'finalization-after-dependency', 'init-order-hazard', 'cycle-edge-in-include',
    'is-always-true', 'is-never-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted', 'argument-narrows', 'redundant-cast', 'unsafe-typecast-without-is', 'ui-access-in-thread-typed', 'parameter-type-too-wide', 'quit-from-thread', 'rtti-unavailable', 'data-clump', 'speculative-generality', 'lookup-source-filtered',
    'field-written-never-read', 'reset-misses-field', 'override-changes-default-param',  { 2.7 NEWRULE27-A }
    'global-formatsettings-modified');  { 1.63 FP-TAIL163: its index arm (Inc / var-arg writes) runs in the project pass }
  { The project rules TProjectLintRules.Run gates on OptedIn (global-only-uses-edge,
    uses-global-census, ...). `lint <file>` hands Run NO opt-in list, so even with an
    index it never evaluates them unless --rule names one: a dl:ok for one of them
    cannot be judged unused there (LintUnjudgedMarkerRules). Pinned against the
    OptedIn('<id>') calls in DRagLint.Lint.ProjectRules.pas by
    DLTester DLT.T4cs3.MarkerUnusedOptinGatedRules. }
  PROJECT_RULES_OPTIN_GATED: array[0..42] of string = (
    'global-only-uses-edge', 'uses-global-census', 'dfm-property-not-declared', 'dfm-invalid-property-value', 'dfm-class-not-component',
    'dependent-project-not-recompiled', 'discarded-effect-free-result', 'cycle-participant-unit',
    'query-name-with-effect', 'assert-with-side-effect', 'virtual-never-overridden',
    'unused-enum-value', 'unused-global', 'read-never-assigned',
    'side-effect-in-short-circuit', 'property-getter-with-effect', 'ui-access-in-thread-transitive',
    'effect-free-in-loop-invariant', 'opaque-to-analysis', 'datamodule-form-global',
    'global-set-in-initialization-never-freed', 'heavy-initialization', 'finalization-after-dependency', 'init-order-hazard', 'cycle-edge-in-include',
    'is-always-true', 'is-never-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted', 'argument-narrows', 'redundant-cast', 'unsafe-typecast-without-is', 'ui-access-in-thread-typed', 'parameter-type-too-wide', 'quit-from-thread', 'rtti-unavailable', 'data-clump', 'speculative-generality', 'lookup-source-filtered',
    'field-written-never-read', 'reset-misses-field', 'override-changes-default-param');  { 2.7 NEWRULE27-A }
  { The OptedIn-gated project rules that ship ON, and that `lint <file>` therefore
    opts in itself when a store CONTAINS the file (lane DIRLINT, 2026-10-27). Each
    is answered exactly for one file -- its own call sites, narrowed by AOnlyFileId
    -- so the IDE gutter and lint-all agree. Every other PROJECT_RULES_OPTIN_GATED
    id ships OFF and runs on this verb when --rule names it or the config / --enable turns it on (1.61).
    DLTester DLT.T4ds2.LintFileDiscardedEffectFree. }
  DFM_LOAD_RULES: array[0..1] of string = ('dfm-invalid-property-value', 'dfm-class-not-component');  { 2.7: gated, OFF }
  LINT_FILE_OPTIN_ON: array[0..2] of string = ('discarded-effect-free-result', 'upcast-then-downcast', 'with-on-temporary'); { argument-narrows and redundant-cast are OFF since 2.12 }
  { The store rules of lane B-EFFECT and 1.42 (DRagLint.Lint.EffectRules). Only side-effect-in-short-circuit ships OFF (1.43, owner Q3); the loops below pass that per id. }
  LANE_BEFFECT_RULES: array[0..3] of string = (
    'side-effect-in-short-circuit', 'property-getter-with-effect', 'ui-access-in-thread-transitive',
    'effect-free-in-loop-invariant');
  LINT_GATE_CLASS_METRICS: array[0..9] of string = (
    'too-many-children', 'deep-inheritance', 'high-response', 'high-coupling', 'low-cohesion',
    'middle-man', 'fan-out', 'fan-in', 'instability', 'feature-envy');
  { The multi-id per-file walks, shared by `lint` and `lint-all` (D17) so the
    two verbs cannot gate the same checker on two different lists. They were
    written inline in DoLint, and two were already SHORT: TNamingChecker emits
    local-field-prefix and TDeadCodeChecker emits doc-orphan-block, so
    `lint <file> --rule <either>` answered 0. Pinned against the checkers'
    sources by DLTester DLT.T4ds3.LintRuleNarrowsCheckers, like the lists above. }
  LINT_GATE_WITH_HIDING: array[0..2] of string = ('with-hides-outer-symbol', 'enum-read-inside-with', 'with-takes-newer-member');
  LINT_GATE_ROUTINE_METRICS: array[0..3] of string = (
    'too-many-parameters', 'too-many-locals', 'method-too-long', 'deep-nesting');
  LINT_GATE_FORMAT_CALL: array[0..2] of string = ('format-argument-count', 'format-specifier-type-mismatch', 'format-specifier-invalid');
  LINT_GATE_NAMING: array[0..10] of string = (
    'type-name-prefix', 'field-name-prefix', 'param-name-prefix', 'method-pascalcase', 'const-casing',
    'local-var-casing', 'unit-name-matches-file', 'reserved-word-casing', 'hungarian-or-short-identifier',
    'local-field-prefix', 'confusable-identifier');
  LINT_GATE_DEAD_CODE: array[0..26] of string = (
    'unused-parameter', 'identical-then-else', 'referenced-never-set', 'redundant-parentheses',
    'commented-out-code', 'function-result-ignored', 'destructor-without-override',
    'case-with-too-few-branches', 'boolean-expression-complexity', 'exception-constructed-but-not-raised',
    'duplicate-exception-handler', 'repeated-else-if-condition', 'property-references-itself',
    'unit-too-large', 'weak-random-for-security', 'create-inside-try', 'insecure-temp-file',
    'multiple-statements-per-line', 'magic-literal', 'boolean-flag-parameter', 'message-chain',
    'public-writable-field', 'loop-control-flag', 'default-encoding-io', 'doc-orphan-block',
    'line-too-long', 'division-by-zero-literal');
  { RunDocDrift splits one analysis over four ids (DocRules.IsDocDriftFamily); 1.61 DOCDRIFT added doc-engine-refresh. }
  LINT_GATE_DOC_DRIFT: array[0..3] of string = ('doc-drift', 'doc-engine-refresh', 'doc-param-no-description', 'doc-param-not-in-signature');
  { Clippy-parity wave (L0): one gate per new checker unit. A lane that adds an
    emit site adds nothing here -- the ids are already listed. }
  LINT_GATE_CONTROL_FLOW: array[0..5] of string = (
    'loop-condition-invariant', 'for-bound-modified-in-body', 'infinite-loop-no-exit', 'redundant-continue-exit', 'else-after-exit', 'unconditional-recursion');
  LINT_GATE_EXPR: array[0..6] of string = (
    'bad-bit-mask', 'invalid-regex-literal', 'regex-class-suspicious-range', 'epsilon-too-small', 'double-dictionary-lookup', 'case-same-branches', 'misleading-indentation');
  LINT_GATE_DECL: array[0..2] of string = (
    'missing-const-param', 'local-shadows-field', 'method-could-be-static');
  LINT_GATE_SIZE: array[0..2] of string = (
    'large-stack-local', 'too-many-bool-fields', 'inline-on-large-routine');
  LINT_GATE_CONCURRENCY: array[0..0] of string = (
    'wait-while-holding-lock');
  LINT_GATE_DISALLOWED: array[0..2] of string = (
    'disallowed-method', 'disallowed-type', 'disallowed-name');
  LINT_GATE_MODERNIZE: array[0..0] of string = (
    'index-loop-to-for-in');
  { Gap-rules wave (G0): one gate per new checker unit; same rule as above. }
  LINT_GATE_OWNERSHIP: array[0..4] of string = (
    'field-created-not-freed', 'free-of-owned-item', 'mismatched-alloc-free', 'freeonterminate-then-wait', 'begin-end-pair-not-in-finally');
  LINT_GATE_BOUNDS_NIL: array[0..5] of string = (
    'nil-check-after-dereference', 'address-of-local-returned', 'constant-index-out-of-range', 'copy-paste-assignment',
    'index-possibly-out-of-range', 'fixed-array-counter-unchecked');
  LINT_GATE_EXCEPTION_THREAD: array[0..3] of string = (
    'exception-escapes-thread', 'raise-in-destructor', 'network-client-without-timeout', 'closure-captures-loop-local');
  LINT_GATE_DECL_PARITY: array[0..7] of string = (
    'hides-ancestor-virtual', 'needless-exit', 'free-of-parameter', 'property-accessor-name', 'unused-loop-variable',
    'property-references-itself', 'identical-then-else', 'interface-object-mixing');
  LINT_GATE_PARITY_EXT: array[0..2] of string = (
    'property-references-itself', 'identical-then-else', 'interface-object-mixing');
  { 1.42 lane ruleset: the old ROADMAP candidates (DRagLint.Diagnostics.LifetimeShapeChecks) }
  LINT_GATE_LIFETIME_SHAPE: array[0..2] of string = (
    STREAM_BUFFER_AFTER_FREE_RULE, INTERFACED_OBJECT_NIL_LEAK_RULE, IDENTIFIER_CASE_MISMATCH_RULE);
  { taint wave T2: the store-backed interprocedural taint rules (DRagLint.Lint.TaintRules) }
  LINT_GATE_TAINT: array[0..13] of string = (
    'taint-resource-injection', { 2.9 }
    'taint-sql-injection', 'taint-command-injection', 'taint-path-traversal',
    'taint-deserialization', 'taint-html-output', 'taint-log', { v156 TAINT-1 }
    'taint-format-string', 'taint-open-redirect', 'taint-regex-injection', { v167 RC-G5 }
    'taint-ssrf', { v169 SONAR-3 }
    'credential-exposure', { v200 SEC-012 }
    'taint-mail-header', 'taint-weak-crypto'); { 2.2 CRYPTOSINK }
  { lane INC3: the preprocessor's own report (DRagLint.Diagnostics.PpChecks) }
  LINT_GATE_PP: array[0..0] of string = ('pp-unresolved-if');
{ See the forward declaration before ApplyLineMarkers. }
function IsClosureDependentMarkerRule(const ARule: string): Boolean;
begin
  Result:= MatchText(ARule, LINT_GATE_PROJECT_RULES) or MatchText(ARule, LINT_GATE_CLASS_METRICS)
    or MatchText(ARule, LINT_GATE_TAINT) or MatchText(ARule, LINT_GATE_DOC_DRIFT)
    or MatchText(ARule, ['duplicate-code', 'interface-reference-cycle', 'used-unit-not-resolvable',
                        'unit-not-in-dpr', 'unit-not-in-library'])
    or IsProjectCompositionRule(ARule); { v167 MARKER-FIX G1: unit-used-by-no-unit and the other per-project rules }
end;
{ True when a lint run with --rule ARule needs a checker that emits AIds: always
  for a run with no --rule, otherwise only when ARule is one of them. v1511 B16:
  ARule may be a comma list (lint-all --rule a,b) -- then any listed id counts. }
function LintRuleWants(const ARule: string; const AIds: array of string): Boolean;
begin
  if ARule = '' then Exit(True);
  for var Want: string in ARule.Split([',']) do
    for var Id: string in AIds do
      if SameText(Id, Want) then Exit(True);
  Result:= False;
end;

{ TAILS168: LintRuleWants, and at least one of AIds survives the run's final filter
  (AKept = RuleKeptByRun: --disable, the config, default-off, a marker naming the id).
  A per-file checker whose every id is dropped is not run -- cost only, since the
  filter would have removed all it emits and a marked id is always kept. }
function LintGateOpen(const ARule: string; const AKept: TFunc<string, Boolean>; const AIds: array of string): Boolean;
begin
  if not LintRuleWants(ARule, AIds) then Exit(False);
  for var Id: string in AIds do
    if AKept(Id) then Exit(True);
  Result:= False;
end;

{ 2.7: LintGateOpen as a gate of AGuard: closed for a call that raised in this pass, and for all before it. }
function GateDue(var AGuard: TRuleGuard; const ARule: string; const AKept: TFunc<string, Boolean>; const AIds: array of string): Boolean;
begin
  Result:= AGuard.Open(AIds, LintGateOpen(ARule, AKept, AIds));
  GScanDue:= GScanDue or Result;
end;

{ 2.7: LintRuleWants as a gate of AGuard. }
function WantsDue(var AGuard: TRuleGuard; const ARule: string; const AIds: array of string): Boolean;
begin
  Result:= AGuard.Open(AIds, LintRuleWants(ARule, AIds));
end;

{ v1511 B16: the id to hand a pass that takes ONE narrowing rule id ('' = all of its
  rules), for a run narrowed to ARule. A single id (or '') is returned as is; for a
  comma list, the one listed id among AIds, else '' -- the pass then runs all its
  rules and the report filter (RuleList) keeps the listed ones. Call it only where
  LintRuleWants(ARule, AIds) is True. }
function LintSubRule(const ARule: string; const AIds: array of string): string;
begin
  if not ARule.Contains(',') then Exit(ARule);
  Result:= '';
  var Hits: Integer:= 0;
  for var Want: string in ARule.Split([',']) do
    if MatchText(Want, AIds) then
    begin
      Inc(Hits);
      Result:= Want;
    end;
  if Hits <> 1 then Result:= '';
end;

{ TAILS168E: like LintSubRule, but a comma list keeps EVERY listed id among AIds ('a,b'), so a pass that
  takes a list (TProjectLintRules.Run) narrows to the listed ids instead of running all its rules.
  A single id (or '') is returned as is; no listed id in AIds -> '' (call it only after LintRuleWants). }
function LintListedRules(const ARule: string; const AIds: array of string): string;
begin
  if not ARule.Contains(',') then Exit(ARule);
  Result:= '';
  for var Want: string in ARule.Split([',']) do
    if MatchText(Want, AIds) then Result:= (Result + ',' + Want).TrimLeft([',']);
end;

{ 2.5 PROFILECERT25: the project-rule ids (LINT_GATE_PROJECT_RULES) this run keeps, for TProjectLintRules.Run's
  comma-list narrowing, so a rule block whose findings the report filter (--profile, --disable, the config,
  default-off) would drop is not entered. An id that needs an opt-in (PROJECT_RULES_OPTIN_GATED) and has none is
  not listed: Run would not have computed it either, and listing it WOULD opt it in.
  AList = '' with a True result means every id is kept (Run with no list, as before); False = none kept, skip Run. }
function ProjectRulesKept(const AKept: TFunc<string, Boolean>; const AOptIn: TArray<string>; out AList: string): Boolean;
begin
  AList:= '';
  var Dropped: Integer:= 0;
  for var Id: string in LINT_GATE_PROJECT_RULES do
    if AKept(Id) and (not MatchText(Id, PROJECT_RULES_OPTIN_GATED) or MatchText(Id, AOptIn)) then
      AList:= (AList + ',' + Id).TrimLeft([','])
    else
      Inc(Dropped);
  GProjectRulesSkipped:= Dropped;
  if Dropped = 0 then AList:= '';
  Result:= (AList <> '') or (Dropped = 0);
end;
{ True when at least one taint rule survives this run's config (--disable, the
  config's disabled list, a marker): the taint stage is the most expensive pass and
  runs not at all when every rule it emits would be dropped. }
function TaintWanted(const AKeep: TFunc<string, Boolean>): Boolean;
begin
  for var Id: string in LINT_GATE_TAINT do
    if AKeep(Id) then Exit(True);
  Result:= False;
end;

var
  { one stale-index note per process, however many files `lint` is asked about }
  GTaintStaleNoted: Boolean = False;

/// <summary>Runs the three taint rules (LINT_GATE_TAINT) over AScope and returns the
/// findings the caller keeps.</summary>
/// <param name="AStore">Project store; nil returns nothing (the rules are store-backed).</param>
/// <param name="ALibStore">The platform library store the lint path opened, or nil.</param>
/// <param name="AScope">files.id of the files whose sinks are examined.</param>
/// <param name="ACfg">The lint config; its TaintJson objects extend the built-in catalogues.</param>
/// <param name="ANarrowRule">--rule; '' = every taint rule.</param>
/// <param name="AOnlyPath">Keep only findings in this file ('' = all).</param>
/// <returns>Taint findings with their Path.</returns>
/// <remarks>A scope whose routines have no data_flows rows (a DB indexed before extractor
/// 1.26.0, OR a fresh index whose routines pass no values) prints ONE note to
/// stderr naming both causes, and reports nothing. DRAGLINT_DEBUG / DRAGLINT_PROFILE print the
/// `taint: sinks N, keys N, ...` stats line to stderr.</remarks>
function RunTaintRules(const AStore, ALibStore: ISymbolStore; const AScope: TArray<Int64>;
                       const ACfg: TLintConfig; const ANarrowRule, AOnlyPath: string): TArray<TLintFinding>;
var
  Stats: TTaintStats;
  F    : TLintFinding;
begin
  Result:= nil;
  if AStore = nil then Exit;
  for F in TTaintRules.Check(AStore, ALibStore, AScope, TTaintRules.LoadConfig('', ACfg.TaintJson), Stats) do
    if ((ANarrowRule = '') or SameText(ANarrowRule, F.RuleId))
       and ((AOnlyPath = '') or SameText(F.FilePath, AOnlyPath)) then
      Result:= Result + [F];
  if Stats.StaleIndex and not GTaintStaleNoted then
  begin
    GTaintStaleNoted:= True;
    Writeln(ErrOutput, 'taint: no data_flows rows for the routines in scope -- either the index was built ' +
      'before extractor 1.26.0 (re-index it) or none of them passes a value to a call or writes a ' +
      'field; the taint rules (taint-sql-injection / taint-command-injection / taint-path-traversal / taint-deserialization / taint-html-output / taint-log) have nothing to examine');
  end;
  if (GetEnvironmentVariable('DRAGLINT_DEBUG') <> '') or (GetEnvironmentVariable('DRAGLINT_PROFILE') <> '') then
    Writeln(ErrOutput, Stats.ToLine);
end;
/// <summary>The rule ids named by a suppression marker anywhere in AFiles, lowercased:
/// every `dl:ok &lt;rule&gt;` and every `drag-lint:ignore &lt;rule&gt;`; '*' when a
/// `drag-lint:ignore` names no rule (it suppresses everything on its line).</summary>
/// <param name="AFiles">Source files to scan; a missing file is skipped.</param>
/// <returns>Distinct ids; empty when no file carries a marker.</returns>
/// <remarks>
/// Exists for RuleKeptByRun. ApplyLineMarkers runs BEFORE the config filter on
/// purpose, so a finding of a DISABLED rule still accounts for its marker; a metric
/// that is never computed would leave that marker reading as review-marker-unused.
/// Each file is read the way ApplyLineMarkers reads it, and a line is parsed only
/// when it contains a marker keyword. Deliberately over-inclusive (a marker inside
/// a string literal counts): an extra id only means a metric is computed, as before.
/// </remarks>
function MarkedRuleIds(const AFiles: TArray<string>): TArray<string>;
const
  IGNORE_MARK = 'drag-lint:ignore';
begin
  Result:= nil;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var Path: string in AFiles do
    begin
      if (Path = '') or not TFile.Exists(Path) then Continue;
      { Read EXACTLY as ApplyLineMarkers' LinesOf does -- same call, same
        encoding detection -- so this scan and the marker pass cannot disagree
        about what a file says; a file that pass cannot read fails the run there. }
      for var Line: string in TEncoding.UTF8.GetString(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(Path), Path)).Replace(#13#10, #10).Split([#10]) do
      begin
        var Low: string:= LowerCase(Line);
        if Low.Contains('dl:ok') then
          for var M: TReviewMarker in TReviewMarkers.Parse(Line) do
            Seen.AddOrSetValue(LowerCase(M.RuleId), True);
        var IPos: Integer:= Pos(IGNORE_MARK, Low);
        if IPos = 0 then Continue;
        var Rest: string:= Trim(Copy(Line, IPos + Length(IGNORE_MARK), MaxInt));
        if Rest = '' then Seen.AddOrSetValue('*', True);
        for var Tok: string in Rest.Split([' ', ',', #9]) do
          if Trim(Tok) <> '' then Seen.AddOrSetValue(LowerCase(Trim(Tok)), True);
      end;
    end;
    Result:= WithDividedRules(Seen.Keys.ToArray);
  finally
    Seen.Free;
  end;
end;

/// <summary>The skip predicate for rules a run may avoid computing (TClassMetrics.Run, and the
/// project-rule cache provider): True when the final
/// filter of `lint` / `lint-all` would KEEP a finding of rule AId, or when a
/// marker in the linted scope names AId.</summary>
/// <param name="AArgs">The run's arguments; only Rule is read (--rule opts a rule back in).</param>
/// <param name="ACfg">The run's LoadLintConfig result -- the same one FinalizeAndOutput applies.</param>
/// <param name="AMarked">MarkedRuleIds over the files this run reports on.</param>
/// <returns>A predicate over rule ids.</returns>
/// <remarks>
/// SOUND ONLY WHILE IT IS A SUBSET OF THE FILTER. Its default-disabled set is
/// PROJECT_RULES_OFF_BY_DEFAULT + BUILTIN_RULES_OFF_BY_DEFAULT less --rule, and
/// both verbs hand FinalizeAndOutput a SUPERSET of that (plus the .scm defaults),
/// so this never answers False for a finding the filter would keep -- at worst it
/// computes something that is dropped later, which is what both verbs did before.
/// The ONE consumer ahead of that filter is ApplyLineMarkers, which is why a
/// marked rule is always kept. Pinned by
/// DLTester DLT.T4ds2.LintFileClassMetricsParity (checks P* and M*).
/// </remarks>
function RuleKeptByRun(const AArgs: TArgs; const ACfg: TLintConfig;
  const AMarked: TArray<string>): TFunc<string, Boolean>;
begin
  var Rule  : string        := AArgs.Rule;
  var Cfg   : TLintConfig   := ACfg;
  var Marked: TArray<string>:= AMarked;
  Result:=
    function(AId: string): Boolean
    begin
      if MatchText('*', Marked) or MatchText(AId, Marked) then Exit(True);
      var DefOff: Boolean:= (MatchText(AId, PROJECT_RULES_OFF_BY_DEFAULT) or
                             MatchText(AId, BUILTIN_RULES_OFF_BY_DEFAULT)) and
                            not SameText(AId, Rule);
      Result:= Cfg.ShouldKeep(AId, DefOff);
    end;
end;

const
  LAYERING_RULE = 'layering-violation';

{ layering-violation was named by --rule, --enable or the settings, not only on by default }
function LayeringAsked(const AArgs: TArgs; const ACfg: TLintConfig): Boolean;
begin
  Result:= SameText(AArgs.Rule, LAYERING_RULE) or MatchText(LAYERING_RULE, AArgs.RuleList.Split([','])) or MatchText(LAYERING_RULE, ACfg.EnabledIds);
end;

{ layering-violation cannot run without a file that describes the layers. A file that is named (or lies in the current folder) and
  cannot be used is a failed rule, and so is a rule the user asked for by name without a file: ELayersFile goes to the guard of the
  caller. The rule is on by default, so a project that never set up layers hears nothing. }
function LayeringFindings(const AArgs: TArgs; const ACfg: TLintConfig; const AStore: ISymbolStore): TArray<TLintFinding>;
const
  HOW = 'name one with --layers <file.json> or put drag-lint-layers.json into the current folder';
begin
  Result:= nil;
  var LayersFile: string:= LayersFileOf(AArgs.LayersPath);
  if LayersFile <> '' then Exit(DRagLint.Lint.ProjectRules.TProjectLintRules.CheckLayering(AStore, LayersFile));
  if LayeringAsked(AArgs, ACfg) then
    raise ELayersFile.Create('there is no layers file; ' + HOW);
end;

/// <summary>The .scm query rules that ship OFF and stay OFF in this run: the report filter drops every finding of
/// them, so their queries need not run (2.9 LINTSPEED29).</summary>
/// <param name="AArgs">The run's arguments; a rule that --rule lists runs.</param>
/// <param name="ACfg">The run's LoadLintConfig result; a rule that it enables runs, and so does one that an older target compiler turns on.</param>
/// <param name="AOffByDefault">TLinter.DefaultDisabledRuleIds.</param>
/// <param name="AMarked">MarkedRuleIds of the files the run reports on; a rule that a review marker names runs, so the
/// marker is judged as before.</param>
/// <returns>The ids for TLinter.DisabledRuleIds.</returns>
function QueryRulesLeftOff(const AArgs: TArgs; const ACfg: TLintConfig;
  const AOffByDefault, AMarked: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if MatchText('*', AMarked) then Exit;
  var Listed: TArray<string>:= AArgs.Rule.Split([',']);
  for var I: Integer:= 0 to High(Listed) do Listed[I]:= Trim(Listed[I]);
  for var Id: string in AOffByDefault do
    if not MatchText(Id, AMarked) and not MatchText(Id, Listed) and not GRunTargetGate.ForcesOn(Id)
      and not ACfg.ShouldKeep(Id, {ADefaultDisabled=}True) then Result:= Result + [Id];
end;

{ Prints one `rule-cache:` line under DRAGLINT_PROFILE -- how the guard proves
  that hits really happen and why a miss was a miss. }
procedure RuleCacheTrace(const AMsg: string);
begin
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then Writeln(ErrOutput, '  rule-cache: ' + AMsg);
end;

/// <summary>The cached rules' entry for one `lint &lt;file&gt;` run: served from the
/// cache when its key matches and it holds every rule the run needs, else computed
/// live and -- when the run may -- written back.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The library index actually opened, or nil.</param>
/// <param name="AProjectDb">The project index path (the cache is per index path).</param>
/// <param name="ALibraryDbUsed">The library path behind ALibStore, or ''.</param>
/// <param name="ANarrowRule">The --rule narrowing, or ''.</param>
/// <param name="AKept">RuleKeptByRun for this run.</param>
/// <returns>An entry holding at least every rule the run needs.</returns>
/// <remarks>
/// WRITE ONLY WHAT IS PROVABLY CURRENT. The key is taken before computing and
/// again after; if an index changed in between (a reindex-on-save landed) the
/// entry is used for this run but not cached, so it can never be served under
/// a key it does not match (spec AC9). A --rule run never writes (AC10).
/// </remarks>
function ResolveRuleCacheEntry(const AStore, ALibStore: ISymbolStore;
  const AProjectDb, ALibraryDbUsed, ANarrowRule: string;
  const AKept: TFunc<string, Boolean>): TRuleCacheEntry;
begin
  var Need: TArray<string>:= nil;
  for var R: string in CACHED_RULES do
    if LintRuleWants(ANarrowRule, [R]) and AKept(R) then Need:= Need + [R];
  var KeyBefore: TRuleCacheKey:= TRuleCacheKey.Take(AProjectDb, ALibraryDbUsed);
  var Why: string:= 'disabled';
  { An entry with the SAME key that merely lacks a rule this run needs: its other
    rules are still current, so they are carried into what this run writes rather
    than thrown away (whole-branch review). }
  var Carry : Boolean        := False;
  var Cached: TRuleCacheEntry:= Default(TRuleCacheEntry);
  if TRuleCache.Enabled and not GDlOnlyEdgeShadow then { 2.2 LSPLINT: the cache holds dl+lsp answers; a --dl-only run never reads or writes it }
  begin
    if TRuleCache.TryLoad(AProjectDb, Cached, Why) then
    begin
      Why:= 'key';
      if Cached.Key.SameAs(KeyBefore) then
      begin
        var Missing: string:= '';
        for var R: string in Need do
          if (Missing = '') and not Cached.Holds(R) then Missing:= R;
        if Missing = '' then
        begin
          RuleCacheTrace('hit');
          Exit(Cached);
        end;
        Why  := 'lacks ' + Missing;
        Carry:= True;
      end;
    end;
  end;
  RuleCacheTrace('miss (' + Why + ')');
  Result:= ComputeRuleCacheEntry(AStore, ALibStore, Need);
  Result.Key:= KeyBefore;
  if Carry then
    for var R: string in Cached.RuleIds do
      if not Result.Holds(R) then
      begin
        Result.RuleIds := Result.RuleIds + [R];
        Result.Findings:= Result.Findings + Cached.FindingsFor(R);
      end;
  if GDlOnlyEdgeShadow or not TRuleCache.Enabled then Exit;
  { An entry holding no rule (every cached rule disabled for this run) would only
    overwrite a useful one; there is nothing to cache. }
  if Length(Result.RuleIds) = 0 then
  begin
    RuleCacheTrace('skipped (this run needs none of the cached rules)');
    Exit;
  end;
  if ANarrowRule <> '' then
  begin
    RuleCacheTrace('skipped (--rule run; a partial entry is never written)');
    Exit;
  end;
  if not TRuleCacheKey.Take(AProjectDb, ALibraryDbUsed).SameAs(KeyBefore) then
  begin
    RuleCacheTrace('skipped (an index changed during the run)');
    Exit;
  end;
  var SaveWhy: string;
  if TRuleCache.Save(AProjectDb, Result, SaveWhy) then RuleCacheTrace('written')
  else RuleCacheTrace('skipped (' + SaveWhy + ')');
end;

/// <summary>The AWholeGraph provider `lint &lt;file&gt;` hands TProjectLintRules.Run.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The library index actually opened, or nil.</param>
/// <param name="AProjectDb">The project index path.</param>
/// <param name="ALibraryDbUsed">The library path behind ALibStore, or ''.</param>
/// <param name="ANarrowRule">The --rule narrowing, or ''.</param>
/// <param name="AKept">RuleKeptByRun for this run.</param>
/// <returns>A function from a whole-graph rule id to its findings over the whole index.</returns>
/// <remarks>
/// The CACHED_RULES are resolved once, on first use, through
/// ResolveRuleCacheEntry. repeated-type-switch is never cached -- it parses the
/// SOURCE files, so no index stat can tell when its answer moved -- and is
/// computed live only when AKept says the run keeps it (a marker or an opt-in),
/// which is also what spares the ~3.5 s it cost on every default lint.
/// </remarks>
function WholeGraphProvider(const AStore, ALibStore: ISymbolStore;
  const AProjectDb, ALibraryDbUsed, ANarrowRule: string;
  const AKept: TFunc<string, Boolean>): TFunc<string, TArray<TLintFinding>>;
begin
  var Store  : ISymbolStore            := AStore;
  var Lib    : ISymbolStore            := ALibStore;
  var Db     : string                  := AProjectDb;
  var LibUsed: string                  := ALibraryDbUsed;
  var Narrow : string                  := ANarrowRule;
  var Kept   : TFunc<string, Boolean>  := AKept;
  var Ready  : Boolean                 := False;
  var Entry  : TRuleCacheEntry         := Default(TRuleCacheEntry);
  Result:=
    function(AId: string): TArray<TLintFinding>
    begin
      if not MatchText(AId, CACHED_RULES) then
      begin
        Result:= nil;
        if LintRuleWants(Narrow, [AId]) and Kept(AId) then
          Result:= TProjectLintRules.CollectWholeGraphRule(AId, Store, Lib);
        Exit;
      end;
      if not Ready then
      begin
        Entry:= ResolveRuleCacheEntry(Store, Lib, Db, LibUsed, Narrow, Kept);
        Ready:= True;
      end;
      Result:= Entry.FindingsFor(AId);
    end;
end;

{ The rule a lint run may NARROW its checkers to: ARule, except '' for a
  review-marker-* rule. Those are computed FROM every other rule's findings --
  review-marker-unused means "no finding on this line matches the marker" --
  so skipping the checkers manufactures them: `lint <file> --rule
  review-marker-unused` reported a live, correctly-hashed marker as unused and
  told the reader to delete it. A review-marker run therefore executes every
  checker and is narrowed only at report time.
  1.67 TAILS167-LINT T2: EXCEPT the two marker rules that read the marker text alone
  (MARKER_RULES_TEXT_ONLY: a malformed rule id, a missing / old REVIEWED stamp --
  ApplyLineMarkers judges every well-formed marker for them, used or not). One of
  them in a --rule list switched narrowing off for the WHOLE list: MEASURE-ON's
  OFF-rule run (review-marker-reason-unreviewed is OFF) cost a full lint-all, 88 min
  on drag-lint. Every other review-marker-* id, a future one included, still runs
  every checker: that direction is slow, never wrong. }
function LintNarrowRule(const ARule: string): string;
const
  MARKER_RULES_TEXT_ONLY: array[0..1] of string = ('review-marker-malformed', 'review-marker-reason-unreviewed');
begin
  Result:= ARule;
  for var Id: string in ARule.Split([',']) do { v1511 B16: a lint-all --rule list too }
    if StartsText('review-marker-', Trim(Id)) and not MatchText(Trim(Id), MARKER_RULES_TEXT_ONLY) then Exit('');
end;

/// <summary>The OptedIn-gated project rules a `lint &lt;file&gt;` run on an index opts in: the ON ones
/// (LINT_FILE_OPTIN_ON) unless the config or --disable turns them off, and every OFF one the config
/// or --enable turns on.</summary>
/// <param name="ACfg">The run's lint config (LoadLintConfig).</param>
/// <returns>Rule ids from PROJECT_RULES_OPTIN_GATED, in that order.</returns>
/// <remarks>1.61 LINTSCOPE (row 16, trap 4): only the ON list was offered, so
/// `lint X.pas --enable is-never-true` printed nothing where `--rule is-never-true` and
/// `lint-all --enable is-never-true` reported -- the same ShouldKeep gate lint-all applies.</remarks>
function LintFileOptIn(const ACfg: TLintConfig): TArray<string>;
begin
  Result:= nil;
  for var Id: string in PROJECT_RULES_OPTIN_GATED do
    if ACfg.ShouldKeep(Id, {ADefaultDisabled=}not MatchText(Id, LINT_FILE_OPTIN_ON)) then Result:= Result + [Id];
  Result:= Result + UnusedGlobalSections(ACfg);
end;

{ FPFIX23C (2.3): does this `lint <file>` run the doc rules (doc-drift family, missing-doc)? With
  --project-rules, or when --rule names one of them: `lint X --rule doc-engine-refresh` answered "0 finding(s)"
  for a rule it never ran while lint-all reported the block (SELFLZ22, DRagLint.Analysis.Cfg.pas:97). Same
  exception the OptedIn-gated project rules make for the one --rule names. }
function LintFileRunsDocRules(const AArgs: TArgs): Boolean;
begin
  if AArgs.ProjectRules then Exit(True);
  Result:= (AArgs.Rule + AArgs.RuleList <> '') and (LintRuleWants(AArgs.Rule + AArgs.RuleList, LINT_GATE_DOC_DRIFT)
    or LintRuleWants(AArgs.Rule + AArgs.RuleList, ['missing-doc']));
end;

/// <summary>The rule ids a `lint` run does not evaluate the way lint-all does, so
/// a dl:ok naming one of them cannot be judged unused by that run.</summary>
/// <param name="AArgs">The run's arguments (--project-rules, --project).</param>
/// <param name="AStoreSeen">True when an index covering the linted file was opened
/// and the store-backed project passes ran.</param>
/// <returns>Rule ids, lowercase; never empty -- cross-file duplicate-code and
/// interface-reference-cycle are lint-all answers in every file-scoped run.</returns>
/// <remarks>WHY (docs\INBOX-lint-file-duplicate-code-marker.md): `lint <file>`
/// pairs duplicate-code only WITHIN the file, so a marker on a cross-file pair was
/// never accounted and was reported review-marker-unused -- "remove it" -- while
/// lint-all honoured it, and obeying the hint re-opened the finding. Computing the
/// pair here instead would mean tokenising every project file on each IDE lint,
/// and the whole-graph rule cache does not carry duplicate-code, so the sound
/// answer is to not JUDGE what was not evaluated. Built from the same gate lists
/// DoLint runs its passes on, so the two cannot name different rules. A marker
/// that IS accounted by a finding this run produced (a within-file pair) is
/// unaffected; lint-all still reports an unused marker for every rule here.
/// The OptedIn-gated project rules (PROJECT_RULES_OPTIN_GATED, e.g. uses-global-census) are listed
/// in every run, index or not: Run is handed no opt-in list for them, so none is evaluated (--rule<id>
/// excepted) -- except LINT_FILE_OPTIN_ON, which DoLint opts in whenever the store holds the file.</remarks>
function LintUnjudgedMarkerRules(const AArgs: TArgs; AStoreSeen: Boolean): TArray<string>;
const
  { 2.16: rules of one file that ask the index about a called routine, a type or a member. Without it they find less (measured with and without on
    88 files of four code bases), so a mark of theirs may still be needed. }
  INDEX_ASKING_RULES: array[0..20] of string = ('query-in-loop', 'argument-equals-default', 'assignment-narrows', 'class-passed-as-interface', 'exhaustive-enum-case', 'explicit-default-property-reference',
    'identifier-case-mismatch', 'length-zero-compare', 'local-hides-unit-level-name', 'local-only-out-arg', 'lossy-cast', 'manual-min-max', 'member-hides-ancestor-member',
    'missing-const-param', 'public-writable-field', 'same-variable-two-var-params', 'stream-read-result-ignored', 'unused-parameter', 'var-param-could-be-out',
    'var-param-never-written', 'variant-record-punning');

  procedure AddAll(const AIds: array of string);
  begin
    for var Id: string in AIds do Result:= Result + [LowerCase(Id)];
  end;

begin
  Result:= nil;
  AddAll(['duplicate-code', 'interface-reference-cycle']);
  { MARKSCOPE23 (2.3): project-wide rules a single-file run never evaluates -- a marker for one is lint-all's to judge. }
  AddAll(['unit-used-by-no-unit', 'unused-global', 'unused-public-symbol', 'taint-command-injection', 'taint-deserialization',
    'taint-format-string', 'taint-html-output', 'taint-log', 'taint-mail-header', 'taint-open-redirect', 'taint-path-traversal',
    'taint-regex-injection', 'taint-resource-injection', 'taint-sql-injection', 'taint-ssrf', 'taint-weak-crypto']);
  AddAll(LintAllOnlyRules);
  AddAll([SCHEMA_MAXLEN_DRIFT_RULE, SCHEMA_LENGTH_BOUND_RULE]);   { 1.53 FR-LINT: silent without a field repository }
  if not (AStoreSeen and LintFileRunsDocRules(AArgs)) then
  begin
    AddAll(LINT_GATE_DOC_DRIFT);
    AddAll(['missing-doc']);
  end;
  { OptedIn-gated project rules: not evaluated by a `lint <file>` run, index or not,
    except the one --rule names and, with a store, the ones LintFileOptIn opts in. }
  var OptedIn: TArray<string>:= if AStoreSeen then LintFileOptIn(LoadLintConfig(AArgs)) else nil;
  for var Gated: string in PROJECT_RULES_OPTIN_GATED do
    if (not SameText(Gated, AArgs.Rule)) and not MatchText(Gated, OptedIn) then AddAll([Gated]);
  if AArgs.ProjectPath = '' then AddAll(['unit-not-in-dpr', UNIT_NOT_IN_LIBRARY_RULE_ID]);
  if not AStoreSeen then
  begin
    AddAll(LINT_GATE_PROJECT_RULES);
    AddAll(LINT_GATE_CLASS_METRICS);
    AddAll(['used-unit-not-resolvable']);
    AddAll(INDEX_ASKING_RULES);
  end;
end;

/// <summary>`lint <dir>` progress line: at most one line per interval (10 s; env DRAGLINT_LINT_HEARTBEAT_SECS
/// overrides, for tests) to STDERR, so a long directory run is visibly alive and --format json|sarif stdout stays clean.</summary>
/// <param name="ADone">Files finished so far.</param>
/// <param name="ATotal">Files the run will lint.</param>
/// <param name="ACurrent">File about to be linted.</param>
/// <param name="ALastBeat">Timestamp of the previous line (TStopwatch ticks); updated when a line is written.</param>
/// <remarks>Text: `lint: <done>/<total> files (<pct>%), current: <file>`. Pinned by DLTester v220lintdirhb.</remarks>
procedure LintDirHeartbeat(ADone, ATotal: Integer; const ACurrent: string; var ALastBeat: Int64);
begin
  const CDefaultBeatSecs = 10;
  const CPercentFull = 100;
  var Secs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_LINT_HEARTBEAT_SECS'), CDefaultBeatSecs);
  var Now64: Int64:= TStopwatch.GetTimeStamp;
  if (Now64 - ALastBeat) < Secs * TStopwatch.Frequency then Exit;
  ALastBeat:= Now64;
  Writeln(ErrOutput, Format('lint: %d/%d files (%d%%), current: %s',
    [ADone, ATotal, (if ATotal > 0 then (ADone * CPercentFull) div ATotal else 0), ACurrent]));
  Flush(ErrOutput);
end; // procedure
/// <summary>Does the index at ADb hold AFile? In a lint <dir> run (AProbes <> nil) the answer comes from one
/// kept-open reader per DB, so a directory of N files opens each candidate DB once, not N times (LINTDIR2);
/// a single-file run (AProbes = nil) keeps the one-shot DbContainsFile.</summary>
/// <param name="AProbes">The run's probes keyed by lower-cased DB path; created on demand. nil = one-shot.</param>
/// <param name="ADb">Full path of the candidate index.</param>
/// <param name="AFile">Absolute path of the file asked about.</param>
/// <returns>The same answer as DbContainsFile.</returns>
/// <remarks>The caller owns AProbes and frees it (doOwnsValues) when the run ends.</remarks>
function LintDirDbContains(AProbes: TObjectDictionary<string, TDbMembershipProbe>; const ADb, AFile: string): Boolean;
begin
  if AProbes = nil then Exit(DbContainsFile(ADb, AFile));
  var Probe: TDbMembershipProbe;
  if not AProbes.TryGetValue(LowerCase(ADb), Probe) then
  begin
    Probe:= TDbMembershipProbe.Create(ADb);
    AProbes.Add(LowerCase(ADb), Probe);
  end;
  Result:= Probe.Contains(AFile);
end; // function

const
  STANDIN_DIR_PREFIX = 'drag-lint-standin-';

var
  { The `lint --stand-in-for` directory THIS process materialised into, removed
    in the unit's finalization. Empty when the run used none. }
  GStandInDir: string = '';
  { The dead-owner sweep runs once per process, not once per lint. }
  GStandInSwept: Boolean = False;

{ The stand-in directories of dead processes, once per process. }
procedure SweepDeadStandInDirs(const ATempRoot: string);
begin
  if GStandInSwept then Exit;
  GStandInSwept:= True;
  SweepDeadOwnerDirs(ATempRoot, STANDIN_DIR_PREFIX);
end;

/// <summary>Holds each unused-unit-in-uses finding to the uses clause of the
/// BUFFER being linted: a unit no longer listed there is dropped, and one still
/// listed is re-anchored to the buffer's line.</summary>
/// <param name="AFindings">The single-file lint's findings; only
/// unused-unit-in-uses rows are touched.</param>
/// <param name="ABufferPath">The text actually linted -- the stand-in copy of
/// an editor buffer when there is one.</param>
/// <returns>AFindings with stale unused-unit rows removed or moved.</returns>
/// <remarks>WHY (owner report 2026-10-13, ORM3 BASICS.PAS): the rule reads the
/// uses list and the refs from the INDEX, so the IDE's live lint described the
/// file as of the last reindex -- three units the user had commented out and
/// saved were still reported, at the lines they used to occupy. This repairs
/// the one half the buffer can answer exactly (is the unit still listed, and
/// where); "is it now referenced" still follows the index. A buffer the uses
/// lexer cannot read leaves the findings untouched.</remarks>
function ReconcileUnusedUnitsWithBuffer(const AFindings: TArray<TLintFinding>;
  const ABufferPath: string): TArray<TLintFinding>;
var
  Entries: TArray<TUsesEntryInfo>;
  LineOf : TDictionary<string, Integer>;
  F      : TLintFinding;
  M      : TMatch;
  BufLine: Integer;
begin
  Result:= AFindings;
  if (ABufferPath = '') or not TFile.Exists(ABufferPath) then Exit;
  if not ReadUsesEntries(ABufferPath, TSourceFile.ReadAllText(ABufferPath), Entries) then Exit;
  LineOf:= TDictionary<string, Integer>.Create;
  try
    { the first listing wins: a unit named in both sections is a compile error
      anyway, and the interface entry is the one the rule reports }
    for var En: TUsesEntryInfo in Entries do
      if not LineOf.ContainsKey(LowerCase(En.Name)) then LineOf.Add(LowerCase(En.Name), En.Line);
    Result:= nil;
    for F in AFindings do
    begin
      if not SameText(F.RuleId, 'unused-unit-in-uses') then
      begin
        Result:= Result + [F];
        Continue;
      end;
      M:= TRegEx.Match(F.Message, '^Unit ''([^'']+)''');
      if not M.Success then
      begin
        Result:= Result + [F];
        Continue;
      end;
      if not LineOf.TryGetValue(LowerCase(M.Groups[1].Value), BufLine) then
      begin
        TraceLintChecker('unused-unit-in-uses: ' + M.Groups[1].Value + ' is no longer in the buffer''s uses clause -- dropped');
        Continue;
      end;
      var G: TLintFinding:= F;
      G.EndLine  := BufLine + (G.EndLine - G.StartLine);
      G.StartLine:= BufLine;
      Result:= Result + [G];
    end;
  finally
    LineOf.Free;
  end;
end;

/// <summary>E18 T15b: the circular-uses finding of ONE file's `lint` run -- for every unit of a
/// cycle, at the uses entry a person would edit, with the `cycles --fix` command.</summary>
/// <param name="AFindings">This file's findings so far (already narrowed to AFilePath).</param>
/// <param name="AStore">The project index that contains the file.</param>
/// <param name="AFileId">The file's id in AStore.</param>
/// <param name="AFilePath">The file's path as AStore spells it.</param>
/// <param name="AWholeGraph">circular-uses over the WHOLE index (the rule cache's answer): one
/// finding per cycle at its first unit, the source of the message.</param>
/// <param name="AProject">--project, or '' for the placeholder `&lt;X.dproj&gt;` in the hint.</param>
/// <param name="ADb">The index path named in the hint.</param>
/// <param name="ASccs">The cycles of AStore when the caller already has them; nil computes them.</param>
/// <returns>AFindings with this file's whole-graph circular-uses finding (present only on the
/// cycle's first unit) replaced by ONE finding at the first intra-cycle uses entry of the file
/// (implementation section preferred), same message, FixHint set. On the cycle's anchor unit
/// that line IS the whole-graph finding's line. On any other unit of the cycle the finding is
/// dropped when the anchor carries a verifying `dl:ok circular-uses` (or a covering
/// drag-lint:ignore). AFindings unchanged when the unit is in no cycle, or when the cycle has
/// no whole-graph finding to take the message from.</returns>
/// <remarks>The cycle is ComputeSccs' (the `cycles` pass). lint-all reports one finding per
/// cycle, on its first unit's intra-cycle uses entry (H2, 2026-10-25; it was `:1:1`), so ONE
/// review at that line holds in lint and lint-all alike. Costs one read of every file's uses
/// rows, and only when the index has a cycle at all; plus one read of the anchor file on a
/// non-anchor unit.</remarks>
function CircularUsesForFile(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore;
  AFileId: Int64; const AFilePath: string; const AWholeGraph: TArray<TLintFinding>;
  const AProject, ADb: string; const ASccs: TList<TArray<string>> = nil): TArray<TLintFinding>;
const
  CRule = 'circular-uses';
  CNoProject = '<X.dproj>';

  function StemOf(const APath: string): string;
  begin
    Result:= LowerCase(ChangeFileExt(ExtractFileName(StringReplace(APath, '/', '\', [rfReplaceAll])), ''));
  end;

  { True when AAnchor (a whole-graph finding) carries a review that VERIFIES: the same
    test ApplyLineMarkers applies -- a drag-lint:ignore covering the rule, or a dl:ok for
    it on the anchor span whose hash is empty or equals MarkerExpectedHash. }
  function CycleReviewedAt(const AAnchor: TLintFinding): Boolean;
  begin
    Result:= False;
    if (AAnchor.FilePath = '') or not TFile.Exists(AAnchor.FilePath) then Exit;
    var Lines: TArray<string>:= TSourceFile.ReadAllLines(AAnchor.FilePath);
    if (AAnchor.StartLine < 1) or (AAnchor.StartLine > Length(Lines)) then Exit;
    if TReviewMarkers.IgnoreDirectiveCovers(Lines[AAnchor.StartLine - 1], CRule) then Exit(True);
    var Want: string:= DRagLint.Lint.RuleCatalog.MarkerExpectedHash(Lines, CRule, AAnchor.StartLine, 0);
    for var M in TReviewMarkers.Parse(Lines[AAnchor.StartLine - 1]) do
      if SameText(M.RuleId, CRule) and ((M.Hash = '') or SameText(M.Hash, Want)) then Exit(True);
  end;

var
  Sccs    : TList<TArray<string>>;
  Mine    : TArray<string>;
  MyStem  : string;
  Msg     : string;
  ImplLine: Integer;
  IntfLine: Integer;
  F       : TLintFinding;
begin
  Result:= AFindings;
  Msg:= '';
  for F in AWholeGraph do
    if SameText(F.RuleId, CRule) then
    begin
      Msg:= F.Message;
      Break;
    end;
  if Msg = '' then Exit; { no cycle anywhere: skip the graph read }

  MyStem:= StemOf(AFilePath);
  Mine:= nil;
  Sccs:= if ASccs <> nil then ASccs else ComputeSccs(AStore);
  try
    for var C in Sccs do
      if MatchText(MyStem, C) then
      begin
        Mine:= C;
        Break;
      end;
  finally
    if ASccs = nil then Sccs.Free;
  end;
  if Mine = nil then Exit;

  { the message of THIS cycle: the whole-graph finding anchored at one of its units }
  Msg:= '';
  var Anchor: TLintFinding:= Default(TLintFinding);
  for F in AWholeGraph do
    if SameText(F.RuleId, CRule) and MatchText(StemOf(F.FilePath), Mine) then
    begin
      Msg:= F.Message;
      Anchor:= F;
      Break;
    end;
  if Msg = '' then Exit;

  { H2 (2026-10-25): ONE review per cycle, honoured in both scopes. lint-all reports the
    cycle once, at Anchor (its first unit's intra-cycle uses entry); a dl:ok there must
    also silence this per-unit finding on every OTHER unit of the cycle, or the review
    holds in one scope and not the other. Only a marker that VERIFIES counts -- a stale
    one leaves the finding, and lint-all reports the staleness at the anchor. }
  var IsAnchor: Boolean:= SameText(StemOf(Anchor.FilePath), MyStem);
  if (not IsAnchor) and CycleReviewedAt(Anchor) then
  begin
    Result:= nil;
    for F in AFindings do
      if not (SameText(F.RuleId, CRule) and SameText(F.FilePath, AFilePath)) then Result:= Result + [F];
    Exit;
  end;

  ImplLine:= 0;
  IntfLine:= 0;
  var AnyImpl: Integer:= 0; { first line of ANY uses entry: the fallback anchor }
  var AnyIntf: Integer:= 0;
  for var U in AStore.GetUnitUsesForFile(AFileId) do
  begin
    { N-06: HostLine -- an include row anchors at its directive in THIS file. }
    var HL: Integer:= U.HostLine;
    if HL <= 0 then Continue;
    if U.Section = uusImplementation then
    begin
      if (AnyImpl = 0) or (HL < AnyImpl) then AnyImpl:= HL;
    end
    else if (AnyIntf = 0) or (HL < AnyIntf) then AnyIntf:= HL;
    var Target: string:= LowerCase(U.UnitName);
    if (Target = MyStem) or not MatchText(Target, Mine) then Continue;
    if U.Section = uusImplementation then
    begin
      if (ImplLine = 0) or (HL < ImplLine) then ImplLine:= HL;
    end
    else if (IntfLine = 0) or (HL < IntfLine) then IntfLine:= HL;
  end;
  if ImplLine = 0 then ImplLine:= IntfLine;
  { Fix round 1 (controller ruling): no line-bearing entry names another unit of the cycle --
    the unit is still in it, so it still gets its ONE finding (with the hint): on its uses
    clause (implementation first), else line 1. }
  if ImplLine <= 0 then ImplLine:= AnyImpl;
  if ImplLine <= 0 then ImplLine:= AnyIntf;
  if ImplLine <= 0 then ImplLine:= 1;
  { H2: the anchor unit reports exactly where lint-all does -- by construction, not by a
    second computation that could drift (ProjectRules.CycleUsesLine owns the line). }
  if IsAnchor and (Anchor.StartLine > 0) then ImplLine:= Anchor.StartLine;

  Result:= nil;
  for F in AFindings do
    if not (SameText(F.RuleId, CRule) and SameText(F.FilePath, AFilePath)) then Result:= Result + [F];
  F:= Default(TLintFinding);
  F.RuleId   := CRule;
  F.Severity := 'warning';
  F.FileId   := AFileId;
  F.FilePath := AFilePath;
  F.StartLine:= ImplLine;
  F.StartCol := 1;
  F.EndLine  := ImplLine;
  F.EndCol   := 1;
  F.Message  := WithCycleFixPointer(Msg, AProject, MyStem); { E18 T16: THIS unit and project }
  F.FixHint  := Format('cycles --fix --project "%s" --db "%s" --unit %s',
    [(if AProject <> '' then AProject else CNoProject), ADb, MyStem]);
  Result:= Result + [F];
end;

function CycleMemberFindings(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore): TArray<TLintFinding>;
const
  CRule = 'circular-uses';
begin
  Result:= nil;
  var Reported: TArray<TLintFinding>:= nil;
  for var F: TLintFinding in AFindings do
    if SameText(F.RuleId, CRule) then Reported:= Reported + [F];
  if (Reported = nil) or (AStore = nil) then Exit;
  var Sccs: TList<TArray<string>>:= ComputeSccs(AStore);
  try
    for var Fid: Int64 in AStore.GetAllFileIds do
    begin
      var Path: string:= AStore.GetFilePath(Fid);
      if not MatchText(ExtractFileExt(Path), ['.pas', '.dpr', '.dpk']) then Continue;
      var IsFirst: Boolean:= False;
      for var F: TLintFinding in Reported do IsFirst:= IsFirst or SameText(F.FilePath, Path);
      if not IsFirst then Result:= Result + CircularUsesForFile(nil, AStore, Fid, Path, Reported, '', '', Sccs);
    end;
  finally
    Sccs.Free;
  end;
end;

{ The answer of the report's first section while circular-uses is off: how many circles the uses graph has, and the verb that lists them. }
function CircleCountText(const pStore: ISymbolStore; const pDb: string): string;
begin
  Result:= Format('drag-lint cycles --db "%s" lists the circles of units.', [pDb]);
  try
    var Groups: TList<TArray<string>>:= ComputeSccs(pStore);
    try
      Result:= Format('the units form %d circle(s); ', [Groups.Count]) + Result;
    finally
      Groups.Free;
    end;
  except
    on E: Exception do Result:= Result + ' (not counted here: ' + E.Message + ')';
  end;
end;

function ReviewedCycleMemberFindings(const AFindings: TArray<TLintFinding>; const AStore: ISymbolStore): TArray<TLintFinding>;
const
  CRule = 'circular-uses';
begin
  Result:= nil;
  for var F: TLintFinding in CycleMemberFindings(AFindings, AStore) do
  begin
    if (F.StartLine < 1) or not TFile.Exists(F.FilePath) then Continue;
    var Lines: TArray<string>:= TSourceFile.ReadAllLines(F.FilePath);
    if F.StartLine > Length(Lines) then Continue;
    var Reviewed: Boolean:= TReviewMarkers.IgnoreDirectiveCovers(Lines[F.StartLine - 1], CRule);
    for var M: TReviewMarker in TReviewMarkers.Parse(Lines[F.StartLine - 1]) do
      Reviewed:= Reviewed or SameText(M.RuleId, CRule);
    if Reviewed then Result:= Result + [F];
  end;
end;
{ lane 144: the platform library a rewrite's proof reads, read-only and silent on stdout (a JSON document follows):
  every --library-db, 'none' = none, or every library section the manifest names for the platform (151 RC).

  Lane 150 CQ (RT): with no --library-db the manifest's library for --platform is loaded -- the same
  ResolveLibraryDb `index` uses -- and ONE stderr NOTE names it (or says none was found), so a refusal
  that needs the library is never a silent default. }
function RefactorLibraries(const AArgs: TArgs): TArray<ISymbolStore>;
begin
  Result:= nil;
  var Paths:= AArgs.LibraryDbs;
  if Length(Paths) = 0 then
  begin
    { 151 RC: EVERY library section of the platform, not the first existing one. }
    Paths:= ResolveLibraryDbs(AArgs);
    if Length(Paths) > 0 then
      Writeln(ErrOutput, 'drag-lint: NOTE: no --library-db given; the proof reads the manifest platform library ' +
        string.Join(', ', Paths) +
        ' (pass --library-db <file> to choose another, or --library-db none for none).')
    else
      Writeln(ErrOutput, 'drag-lint: NOTE: no --library-db given and the manifest names no platform library: ' +
        'casts and ancestors that need a library stay refused (pass --library-db <file>). ' + MissingLibraryHint(AArgs));
  end;
  for var P in Paths do
  begin
    if SameText(P, 'none') or not TFile.Exists(P) then Continue;
    var Ok: Boolean;
    var S:= OpenReadOnlyStore(P, Ok, True);
    if Ok then Result:= Result + [S];
  end;
end;

{ lane 144 item 1: `lint --fix --fix-rule redundant-cast` does not lint: it proves the casts from ref_types
  and writes through the compile gate. }
function DoRedundantCastFix(const AArgs: TArgs): Integer;
begin
  var Opts:= Default(TRedundantCastOptions);
  Opts.Project     := AArgs.ProjectPath;
  Opts.Platform    := AArgs.CheckPlatform;
  Opts.RsVars      := AArgs.CycleRsVars;
  Opts.BuildTimeout:= AArgs.CycleBuildTimeout;
  { MSG312: the file that lint is given is the scope. Only --target was read, so --apply changed every file of the index. }
  Opts.Target      := if AArgs.Target <> '' then AArgs.Target else if AArgs.Path <> '' then AArgs.Path else AArgs.InFile;
  Opts.Line        := AArgs.FixLine;
  Opts.Apply       := AArgs.Apply;
  Opts.NoBackup    := AArgs.NoBackup;
  Opts.NoCompile   := AArgs.NoCompile;
  Opts.Json        := AArgs.AsJson or SameText(AArgs.Format, 'json');
  var Problem: string:= if AArgs.DbPath = '' then 'needs --db: it reads the static types the index holds'
    else if AArgs.Apply and AArgs.NoCompileGate then 'cannot take --no-compile-gate: every applied rewrite is built. Nothing written'
    else '';
  if Problem <> '' then
  begin
    Writeln('ERROR: lint --fix --fix-rule redundant-cast ' + Problem);
    Exit(2);
  end;
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  { E-NARROW-CHANNEL + B25 (1.51.1): every run listens, plan runs too; shutdown / Cancel stop the planner or the gate build and roll back. }
  OpenGateStandDown('redundant-cast', AArgs.DbPath);
  try
    Result:= RunRedundantCastFix(Store, RefactorLibraries(AArgs), Opts);
    if not Opts.Json then Writeln('redundant-cast:' + POSSIBLE_FIX_NOTE);
  finally
    CloseGateStandDown;
  end;
end;

{ 2.1 N32: the edited files the after-build's error lines name (dcc names a unit by its file name, sometimes with a path);
  the files of AEdits, expanded, in edit order, each once. }
function GateErrorFiles(const AEdits: TArray<TTextEdit>; const AGate: TGateOutcome; out AFirstError: TArray<string>): TArray<string>;
begin
  Result:= nil;
  AFirstError:= nil;
  for var Ed: TTextEdit in AEdits do
  begin
    var Full: string:= ExpandFileName(Ed.FilePath);
    if MatchText(Full, Result) then Continue;
    for var F: TCompilerFinding in AGate.AfterMessages do
      if SameText(F.Severity, 'Error') and SameText(ExtractFileName(F.RawPath), ExtractFileName(Full)) then
      begin
        Result:= Result + [Full];
        AFirstError:= AFirstError + [Format('%s(%d): %s %s', [ExtractFileName(F.RawPath), F.LineNo, F.Code, F.Message])];
        Break;
      end;
  end;
end;

/// <summary>ApplyEditsGated for a multi-file fix pass (2.1 N32): when the after-build fails with a compile error on SOME
/// of the rewritten files, the gate retries ONCE without those files' edits and keeps the rest when that build is clean.</summary>
/// <param name="AEdits">The pass's edits, any number of files.</param>
/// <param name="AVerb">The verb the progress lines, the backup header and the refusal name.</param>
/// <param name="AArgs">Parsed CLI args, as ApplyEditsGated.</param>
/// <param name="ATouched">Files written; 0 when refused.</param>
/// <param name="AWrite">What the pass left in the files; its LeftOut names the files (expanded paths) whose edits the retry left
/// out, nil when the first attempt was applied or the pass was refused.</param>
/// <param name="AAlsoProjects">As ApplyEditsGated.</param>
/// <returns>True when the edits, or all but the left-out files' edits, are on disk and the project builds; False when
/// refused (the REFUSED line is on stderr and nothing is changed).</returns>
/// <remarks>The retry runs only on the refusal compile-error, when the error lines name at least one rewritten file and
/// not all of them; a file that breaks only through another file's edit is not named, so the pass is refused as before.
/// Each left-out file gets one stderr line `LEFT OUT (compile-error): &lt;verb&gt;: &lt;path&gt;: &lt;first error&gt;`.
/// A retry that fails too is refused with its own reason; the first attempt was already rolled back.</remarks>
function ApplyEditsGatedRetry(const AEdits: TArray<TTextEdit>; const AVerb: string; const AArgs: TArgs; out ATouched: Integer; out AWrite: TFixWrite; const AAlsoProjects: TArray<string>): Boolean;
begin
  AWrite:= Default(TFixWrite);
  var Gate: TGateOutcome;
  Result:= RunEditsGate(AEdits, AVerb, AArgs, AAlsoProjects, False, ATouched, Gate);
  AWrite.Take(Gate);
  if Result then Exit;
  var FirstError: TArray<string>:= nil;
  var Bad: TArray<string>:= nil;
  if (Gate.Refusal = CGateCompileError) and not Gate.RollbackFailed then Bad:= GateErrorFiles(AEdits, Gate, FirstError);
  var AllFiles: TArray<string>:= nil;
  for var Ed: TTextEdit in AEdits do
    if not MatchText(ExpandFileName(Ed.FilePath), AllFiles) then AllFiles:= AllFiles + [ExpandFileName(Ed.FilePath)];
  if (Length(Bad) = 0) or (Length(Bad) >= Length(AllFiles)) then
  begin
    if Gate.Refusal <> '' then Writeln(ErrOutput, 'REFUSED (', Gate.Refusal, '): ', AVerb, ': ', Gate.Detail);
    Exit;
  end;
  var Kept: TArray<TTextEdit>:= nil;
  for var Ed: TTextEdit in AEdits do
    if not MatchText(ExpandFileName(Ed.FilePath), Bad) then Kept:= Kept + [Ed];
  for var I: Integer:= 0 to High(Bad) do
    Writeln(ErrOutput, 'LEFT OUT (', CGateCompileError, '): ', AVerb, ': ', Bad[I], ': ', FirstError[I]);
  Writeln(ErrOutput, Format('compile gate: retry without %d file(s): %d edit(s) left', [Length(Bad), Length(Kept)]));
  Result:= RunEditsGate(Kept, AVerb, AArgs, AAlsoProjects, False, ATouched, Gate);
  AWrite.Take(Gate);
  if Result then AWrite.LeftOut:= Bad
  else if Gate.Refusal <> '' then
    Writeln(ErrOutput, 'REFUSED (', Gate.Refusal, '): ', AVerb, ': ', Gate.Detail, ' (retry without the left-out file(s))');
end;
{ E-UNWITH-LINTFIX: `lint --fix --fix-rule with-statement` does not lint: it is `unwith`, which proves each
  `with` binding from the index and writes through the compile gate. No --apply = `unwith --plan`;
  --apply needs --project and --db, as unwith does. A file TARGET narrows to `--in`, --fix-line to `--line`. }
function DoUnwithFix(const AArgs: TArgs): Integer;
begin
  if AArgs.Apply and AArgs.NoCompileGate then
  begin
    Writeln(ErrOutput, 'ERROR: lint --fix --fix-rule ' + AArgs.FixRule + ' cannot take --no-compile-gate: every applied rewrite is built. Nothing written');
    Exit(2);
  end;
  var U:= AArgs;
  U.Plan:= not AArgs.Apply;
  if (U.InFile = '') and (AArgs.Target <> '') and TFile.Exists(AArgs.Target) then U.InFile:= AArgs.Target;
  if AArgs.FixLine > 0 then U.RefLine:= AArgs.FixLine;
  Result:= DoUnwith(U);
end;
{ O2 (1.45): the type oracle for the .scm rules of `lint <file>`, which run BEFORE the flow store below
  is opened. Same membership rule as that block (the --db first, then ResolveConsumerDbs, the
  index must CONTAIN the file), a second read-only open. nil when no index owns the file: the
  rules then decide as they always did. }
function QueryOracleForFile(const AArgs: TArgs; const AIdent: string): ITypeOracle;
var
  Abs  : string  ;
  Db   : string  ;
  C    : string  ;
  Ok   : Boolean ;
  Store: ISymbolStore;
  Fid  : Int64   ;
begin
  Result:= nil;
  Abs:= ExpandFileName(AIdent);
  Db := '';
  if TFile.Exists(AArgs.DbPath) and DbContainsFile(AArgs.DbPath, Abs) then Db:= AArgs.DbPath;
  if Db = '' then
    for C in ResolveConsumerDbs(AArgs) do
      if TFile.Exists(C) and DbContainsFile(C, Abs) then
      begin
        Db:= C;
        Break;
      end;
  if Db = '' then Exit;
  Store:= OpenReadOnlyStore(Db, Ok, {AQuiet=}True);
  if not Ok then Exit;
  Fid:= Store.FindFileIdByPath(AIdent);
  if Fid <= 0 then Fid:= Store.FindFileIdByPath(Abs);
  var RunArgs: TArgs:= AArgs;
  Result:= CreateStoreTypeOracle(Store, Fid,
    function: ISymbolStore
    var
      Why: string;
    begin
      Result:= OpenLibraryStoreIfCurrent(LintLibraryDb(RunArgs), Why);
    end);
end;

/// <summary>1.52 D1 "Disable in this unit": drops the findings whose rule the project lint config
/// excludes in the finding's unit (`"rule_overrides": { "<rule>": { "exclude_units": [...] } }`).</summary>
/// <param name="ACfg">The run's lint config; no rule_overrides keeps every finding.</param>
/// <param name="AFindings">The lint / lint-all findings.</param>
/// <returns>AFindings without those for which ACfg.IsRuleExcludedInUnit(RuleId, FilePath) is True;
/// a finding without a file path is always kept.</returns>
/// <remarks>Shared by DoLint and DoLintAll so both paths honour the same unit scope.</remarks>
function DropUnitExcludedFindings(const ACfg: TLintConfig; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
begin
  if Length(ACfg.RuleOverrides) = 0 then Exit(AFindings);
  Result:= nil;
  for var F: TLintFinding in AFindings do
    if (F.FilePath = '') or not ACfg.IsRuleExcludedInUnit(F.RuleId, F.FilePath) then Result:= Result + [F];
end;

{ AIds without ARule (case-insensitive); AIds unchanged when ARule is ''. The
  default-disabled list a --rule run hands FinalizeAndOutput (lint and lint-all). }
function ExceptRuleId(const AIds: TArray<string>; const ARule: string): TArray<string>;
begin
  Result:= nil;
  for var Id: string in AIds do
    if (ARule = '') or not SameText(Id, ARule) then Result:= Result + [Id];
end;

{ 2.1: the rules of the rule lanes that are OFF by default. A .sql file skips the lanes' own Wants test. }
function LaneRulesOff: TArray<string>;
begin
  Result:= nil;
  for var Decl: TV151RuleDecl in TV151Dispatch.Decls do
    if (Decl.Kind = vdkNewRule) and (not Decl.Enabled) then Result:= Result + [Decl.Id];
end;

{ DRAGLINT_PROFILE: what each query rule of the run cost. }
procedure PrintQueryRuleTimes;
const
  QUERY_RULES_SHOWN = 15;
begin
  { SESSION 36 (P3): the .scm half broken down PER RULE. The aggregate is the
    largest single item left in lint-all, but "114 queries cost 54 s" is not
    something a fix can be aimed at, and the last two attempts to optimise this
    phase from the aggregate both picked a target worth ~0. Rows are sorted by
    cost and the tail is summarised rather than printed: the head is the point.
    No silent cap -- the elided rows are counted and named as elided. }
  var RuleTimes: TArray<TQueryRuleTiming>:= QueryRuleTimings;
  if Length(RuleTimes) > 0 then
  begin
    var RuleTot: Double:= 0;
    for var RT in RuleTimes do RuleTot:= RuleTot + RT.Seconds;
    Writeln(ErrOutput, Format('    PER-RULE .scm BREAKDOWN (%d rule(s), %.2f s total)',
      [Length(RuleTimes), RuleTot]));
    var RuleShown: Integer:= Min(QUERY_RULES_SHOWN, Length(RuleTimes));
    for var K:= 0 to RuleShown - 1 do
      Writeln(ErrOutput, Format('      %-30s %9.4f s  (%d call(s), %.3f ms/call)',
        [RuleTimes[K].RuleId, RuleTimes[K].Seconds, RuleTimes[K].Calls,
         RuleTimes[K].Seconds * 1000 / Max(1, RuleTimes[K].Calls)]));
    if Length(RuleTimes) > RuleShown then
    begin
      var Rest: Double:= 0;
      for var K:= RuleShown to High(RuleTimes) do Rest:= Rest + RuleTimes[K].Seconds;
      Writeln(ErrOutput, Format('      %-30s %9.4f s  (not listed)',
        [Format('... %d cheaper rule(s)', [Length(RuleTimes) - RuleShown]), Rest]));
    end;
  end;
end;

var
  GNameStores: TArray<INameAnswers>; { the indexes that keep their answers by name until EndLintMemory }

procedure BeginLintMemory;
begin
  EndLintMemory;
  V151BeginRun;                 { 1.68 LINTPERF3: the v151 lanes may use an answer of the index again }
  TAstChecker.BeginRunMemo;     { v170b LINTPERF: enum-bare-read-scoped }
  TExprTypeReader.BeginRunMemo; { 2.0 LINTSPEED: one load of the refs of a file }
  TFlowChecker.BeginRunMemo;    { 2.6 LINTPERF26: helper names }
  InReachBeginRun;              { 2.9: uses clauses and the types of a name }
end;

procedure EndLintMemory;
begin
  for var Asked: INameAnswers in GNameStores do Asked.ForgetNameAnswers;
  GNameStores:= nil;
  InReachEndRun;
  TFlowChecker.EndRunMemo;
  TExprTypeReader.EndRunMemo;
  TAstChecker.EndRunMemo;
  V151EndRun;
end;

{ The index keeps its answers by name until EndLintMemory; nothing for nil. }
procedure KeepNamesOf(const AStore: ISymbolStore);
begin
  var Asked: INameAnswers;
  if not Supports(AStore, INameAnswers, Asked) then Exit;
  Asked.KeepNameAnswers;
  GNameStores:= GNameStores + [Asked];
end;

{ 2.12: the parse trees of a lint run in a heap of their own (TreeSitter.UseOwnHeapForTrees). Not in a program that runs the
  engine in its own process, not when the process has its own memory manager for workers, not under DRAGLINT_TS_HEAP=0. }
procedure GiveTreesTheirOwnHeap;
begin
  if IsInProcessHost or HeapMemoryManagerInstalled or (GetEnvironmentVariable('DRAGLINT_TS_HEAP') = '0') then Exit;
  if not UseOwnHeapForTrees and (GetEnvironmentVariable('DRAGLINT_PROFILE') <> '') then
    Writeln(ErrOutput, 'note: a file was parsed before the run began; the parse trees stay in the Delphi memory manager.');  // dl:ok writeln-in-source@9378 -- REVIEWED 2026-12-28 SPEED312: a line of the profile, on stderr as its other lines
end;

function DoLint(const AArgs: TArgs): Integer;
var
  Linter      : DRagLint.Lint.Linter.TLinter;
  Findings    : TArray<TLintFinding>        ;
  ProjFindings: TArray<TLintFinding>        ;
  F           : TLintFinding                ;
  DefDisabled : TArray<string>              ;
  EffPath     : string                      ;
  Store       : ISymbolStore                ;
  { B8: files the directory walk SKIPPED without parsing. Kept because the
    skip must still be NAMED -- see the scope report in FinalizeAndOutput. }
  WalkSkipped : TArray<string>              ;
  { Item 1b: the files this run actually EXAMINED, which is what makes
    review-marker-unused and review-marker-malformed reachable from the `lint`
    verb. FinalizeAndOutput's finding-driven line cache only ever holds files
    that still PRODUCE findings, so a marker whose finding is gone -- exactly
    the case the rule exists to catch -- is invisible without this list.

    It is the KEPT set, never the raw walk: a directory walk reaches files no
    project compiles (84 of ORM3 CLIENT's 284), and feeding those in here would
    start reporting markers in files the run deliberately does not report on. }
  ScannedFiles: TArray<string>              ;
begin
  GiveTreesTheirOwnHeap;
  BeginSchemaReport;
  var PPScope: IInterface:= PPUnitSourceScope; { 2.3 G1LSPSRC23: the used-unit source this run installs ends with it }  // dl:ok write-only-local@abc0 -- REVIEWED 2026-12-21 G1LSPSRC23: scope guard -- releasing it at the end of the routine restores the outer used-unit source; it is never meant to be read
  SetRuleBudgetDisabled(AArgs.NoBudget);  { 1.52 BUDGET }
  SetRuleBudgetExplicitOnly(False);  { 2.5 NONDET25: lint (the IDE's per-file path) keeps the default budget }
  BeginIndexRules;
  if FixRuleRefused(AArgs) or not ExplicitDbsExist(AArgs, 'lint') then Exit(2);
  if AArgs.ChangedSince <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: lint: --changed-since is a flag of lint-all; lint reports the whole file. Nothing was answered.');
    Exit(2);
  end;
  if AArgs.PreviewJson and ((not AArgs.Fix) or AArgs.Apply or not SameText(AArgs.FixRule, PREVIEW_LINT_FIX_RULE)) then
  begin
    Writeln(ErrOutput, 'ERROR: lint --preview-json needs --fix --fix-rule ' + PREVIEW_LINT_FIX_RULE + ' and no --apply (refactor-preview/1 is wired for that fix only)');
    Exit(2);
  end;
  if AArgs.VerifyEdits then
  begin
    if not AArgs.Fix then
    begin
      Writeln(ErrOutput, 'ERROR: lint --verify-edits / --verify-strict needs --fix (it checks the --apply write)');
      Exit(2);
    end;
    { these two write through a build of their own and never reach the check }
    if AArgs.Apply and (SameText(AArgs.FixRule, REDUNDANT_CAST_RULE_ID) or MatchText(AArgs.FixRule, UNWITH_FIX_RULE_IDS)) then
    begin
      Writeln(ErrOutput, (if AArgs.VerifyStrict then 'ERROR: ' else 'verify-edits: NOT VERIFIED -- '), 'DelphiLSP does not check the ', AArgs.FixRule,
        ' fix; its own compile gate builds the project', (if AArgs.VerifyStrict then '. Nothing written' else ''));
      if AArgs.VerifyStrict then Exit(2);
    end;
  end;
  if AArgs.Fix and SameText(AArgs.FixRule, REDUNDANT_CAST_RULE_ID) then Exit(DoRedundantCastFix(AArgs));
  if AArgs.Fix and MatchText(AArgs.FixRule, UNWITH_FIX_RULE_IDS) then Exit(DoUnwithFix(AArgs));
  if AArgs.CompileGate then
  begin
    if not AArgs.Fix then
    begin
      Writeln(ErrOutput, 'ERROR: lint --compile-gate needs --fix (it gates the --apply write)');
      Exit(2);
    end;
  end;
  if not ApplyRunTargetCompiler(AArgs, LoadLintConfig(AArgs).TargetCompiler) then Exit(2);
  TraceLintChecker('setup');
  { PREPROCESS THE LINT WALK, with the SAME profile resolution the index path
    uses (Indexer.SetPreprocess above does exactly this call). Before this, the
    lint walk never preprocessed at ALL -- Preprocess had three production
    callers and every one was on the index side -- so `lint` reported findings
    in code the compiler never sees: 592 of them, 3.7% of ORM3 SERVER's whole
    lint-all, from a single file inside a never-defined IFDEF.

    `--no-preprocess` was already parsed here and then IGNORED, which is why the
    note measured identical counts with and without it. It now means something
    on this verb.

    When no dproj is resolvable (an ad-hoc `lint <path>`), ResolveIndexProfile
    returns the platform built-ins -- the same answer the indexer would give for
    the same input, which is the point: two entry points, one decision. }
  TAstParseCache.SetPreprocess(not AArgs.NoPreprocess,
    ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  InstallFileProfileResolver(AArgs, AArgs.DbPaths, ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  { Lane INC3: the lint side's IF symbol table -- the same lookup the indexer
    used: project units through the project DB's files, library units from
    the library DB. }
  if not AArgs.NoPreprocess then
    InstallPPUnitSource(ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''), AArgs.DbPaths, [LintLibraryDb(AArgs)]);
  DefDisabled:= nil;
  { AutoFix Chunk 1: accept --file <F> as an alias for the positional <path>.
    The AutoFix spec's fix contract and the IDE spawn (Task 7) both invoke
    `lint --file <FCurrentFile> --fix ...`, but lint otherwise reads its target
    positionally into AArgs.Path. Positional path wins if both are supplied;
    otherwise fall back to AArgs.InFile (--file/--in). Computed once and used for
    every path check below so the whole `lint` command honours --file, not just
    the fix path. }
  EffPath:= if AArgs.Path <> '' then AArgs.Path else AArgs.InFile;
  if (EffPath = '') and (AArgs.ProjectPath = '') then
  begin
    ReportNotFound(AArgs, 'ERROR: lint requires a <path> or --project <file.dproj>');
    Exit(2);
  end;
  if TFile.Exists(EffPath) then
  begin
    if SkipUnreadable(EffPath) then { 2.6 LOCKENABLE26: nothing to analyse; the wrapper exits 2 }
    begin
      Exit(FinalizeAndOutput(AArgs, nil, nil, FindingsTextEmitter(AArgs)));
    end;
  end;
  { 1.69 SONAR-4 (SQ-4): a configuration file (.ini .json .dproj .env ..) is not Pascal -- the parser answered
    parser-error. It goes to the secret scan instead, and to nothing else. }
  var IsSql: Boolean:= TV200SqlRules.IsSqlFile(EffPath);  { 2.0: a .sql file goes to the SQL text rules the same way }
  if (EffPath <> '') and TFile.Exists(EffPath) and (IsSql or TSonar4Checks.IsConfigFile(EffPath)) then
    Exit(FinalizeAndOutput(AArgs, if IsSql then TV200SqlRules.CheckSqlFile(EffPath) + TV210SchemaRules.CheckSqlFile(EffPath) else TSonar4Checks.ScanConfigFile(EffPath) + TSecretFileChecks.ScanConfigFile(EffPath),
      ExceptRuleId(LaneRulesOff, AArgs.Rule), FindingsTextEmitter(AArgs)));
  { --stand-in-for: analyse the snapshot's TEXT under the REAL file's IDENTITY.

    The IDE lints an unsaved buffer by writing %TEMP%\drag-lint-live-<tick>.pas
    and linting that. Every question that is about identity rather than text
    then answers about a temp file nobody has: which index contains me (the
    measured `[flowdb] ... db= store=False fid=0`), what is my file id, does my
    unit name match my file name, and which path do I report.

    THE TEXT IS MATERIALISED UNDER THE REAL BASE NAME rather than teaching each
    checker a second path. unit-name-matches-file compares the unit name to the
    file's base name, so a snapshot called drag-lint-live-1787955386000.pas
    would report EVERY unsaved buffer as misnamed -- a brand-new false positive
    introduced by the change meant to remove false positives. One copy fixes
    that and every other name-derived check at once, with no checker signature
    churn and no second notion of "the path" for them to disagree about.

    The directory is per-PROCESS and the file keeps the real base name, so the
    same buffer reuses one path instead of growing TEMP without bound, and two
    engines running at once cannot collide on it. }
  { Did an index actually cover this file? Recorded in the OUTER scope because
    the store itself lives inside the .pas-only block, and the closing note
    below has to tell the truth about which of two very different runs this
    was: store-backed and at parity, or store-free and quietly narrower. }
  var FlowStoreSeen: Boolean := False;
  { E29: the covering index is the platform library -- see the project-rules gate. }
  var FlowIsLibrary: Boolean := False;
  var StandInLogical: string := '';
  if (AArgs.StandInFor <> '') and (EffPath <> '') then
  begin
    StandInLogical:= AArgs.StandInFor;
    try
      var SiDir: string := IncludeTrailingPathDelimiter(
        TPath.Combine(TPath.GetTempPath, Format(STANDIN_DIR_PREFIX + '%d', [GetCurrentProcessId])));
      SweepDeadStandInDirs(TPath.GetTempPath);
      if not TDirectory.Exists(SiDir) then CreateFolderIfMissing(SiDir);
      GStandInDir:= SiDir; { removed in finalization -- see SweepDeadStandInDirs }
      { BACKSLASH-NORMALISE BEFORE ExtractFileName, AND THIS IS NOT A STYLE FIX.

        ExtractFileName splits on PathDelim and DriveDelim -- '\' and ':' -- and
        NOT on '/'. Handed the perfectly ordinary
        `C:/Projects/DataCopy/Tests/X.pas`, it finds the last ':' at index 2 and
        returns `/Projects/DataCopy/Tests/X.pas`: a ROOTED path. TPath.Combine
        then yields that rooted path instead of joining, and TFile.Copy writes
        it -- driveless, so Windows resolves it against the current drive --
        straight back over C:\Projects\DataCopy\Tests\X.pas. THE USER'S SOURCE
        FILE. Caught in the T2 A/B on 2026-08-28 by an mtime that had no
        business moving; the content happened to be byte-identical, so nothing
        was lost and nothing would have warned. }
      var SiFile: string := TPath.Combine(SiDir,
        ExtractFileName(StringReplace(StandInLogical, '/', '\', [rfReplaceAll])));
      { STRUCTURAL GUARD, deliberately kept even though the line above now
        computes the name correctly. A defect whose failure mode is "silently
        overwrite a source file" does not get to rely on one function behaving;
        the write is confined to the temp directory by CHECKING, so any future
        path shape that fools the split fails the lint instead of the tree. }
      if not StartsText(SiDir, ExpandFileName(SiFile)) then
        raise EInvalidOpException.CreateFmt(
          'stand-in materialisation would write outside %s (computed %s) -- refusing', [SiDir, SiFile]);
      if not SameText(SiFile, EffPath) then TFile.Copy(EffPath, SiFile, True);
      { THE SIBLING .dfm TRAVELS WITH IT. `Only analyse form units -- a sibling
        .dfm is the authoritative signal` (AstChecks.pas:4336-4337), so a unit
        materialised alone is not a form unit any more and global-form-variable
        goes quiet on every form. Found by the A/B, which lost exactly one
        finding on DataCopy's uMainZeissCopy.pas and nothing else.

        Known and deliberate limitation, recorded rather than hidden: include
        directives are resolved RELATIVE to the analysed file and are not copied,
        so a unit whose includes live beside it parses differently here. That is
        not a regression -- the IDE was already linting a bare %TEMP% snapshot
        with no siblings at all -- but it is the reason this is a stand-in and
        not the real thing. }
      var SiDfmSrc: string := ChangeFileExt(StringReplace(StandInLogical, '/', '\', [rfReplaceAll]), '.dfm');
      if TFile.Exists(SiDfmSrc) then
        TFile.Copy(SiDfmSrc, ChangeFileExt(SiFile, '.dfm'), True);
      EffPath:= SiFile;
    except
      { A failed materialisation must never fail the lint. Fall back to
        analysing the snapshot where it lies: the identity questions below still
        use the real path, so only the base-name-derived checks degrade. }
      on E: Exception do
      begin
        if GetEnvironmentVariable('DRAGLINT_DEBUG') <> '' then
          Writeln(ErrOutput, '[standin] materialisation skipped: ' + E.Message);
        StandInLogical:= AArgs.StandInFor;
      end;
    end;
  end;
  { KNOWN-RULE VALIDATION COMES FROM THE CATALOG, NOT A HAND-KEPT LIST.
    This was ~40 lines of "and (AArgs.Rule <> '<id>')" naming the BUILT-IN rules
    only, plus a second copy of the same list inside the error message. The 56
    external .scm/.json query rules appeared in neither, so --rule bare-except --
    a rule the tool ships, documents and reports on every run -- was rejected as
    "unknown", and the error then printed a "known:" list that did not contain
    it. Anyone filtering to a query rule concluded the rule did not exist.

    BuildCatalog is the single source of truth and already merges both
    registries. DoReviewMarkers reached this same conclusion for the same reason
    -- see its "BuildCatalog, not BuiltinRegistry" comment, which notes the .scm
    rules are more than half the catalogue. Passing AArgs.RulesDir rather than ''
    means --rules-dir is honoured here exactly as it is by the pass that will
    actually run the rules, so validation can neither accept a rule the run would
    ignore nor reject one it would have executed.
    See docs\INBOX-lint-rule-filter-leaks-other-rules.md. }
  if AArgs.Rule <> '' then
  begin
    var RuleExit: Integer;
    if LintRuleArgAnswered(AArgs, (AArgs.ProjectPath <> '') and (AArgs.Path = ''), RuleExit) then Exit(RuleExit);
  end;
  { D17: the rule this run NARROWS its checkers to -- AArgs.Rule, except '' for
    a review-marker-* rule (see LintNarrowRule). The report is still filtered to
    AArgs.Rule in FinalizeAndOutput. }
  var NarrowRule: string:= LintNarrowRule(AArgs.Rule);
  { 2.9: the ids the gates let through: NarrowRule, or a --rule a,b list. A checker that takes ONE id still gets NarrowRule
    ('' for a list: all its rules, as for lint-all); FinalizeAndOutput keeps the listed ones. }
  var GateRule: string:= if AArgs.RuleList <> '' then LintNarrowRule(AArgs.RuleList) else NarrowRule;
  Findings:= nil;
  var HeadGuard: TRuleGuard:= TRuleGuard.Start(EffPath); { 2.7: one guard for the passes before the per-file block }
  while HeadGuard.NextPass do
  try
  // Project-level lint: --project triggers DCC/DPR membership check.
  if AArgs.ProjectPath <> '' then
  begin
    if WantsDue(HeadGuard, GateRule, ['unit-not-in-dpr']) then
    begin
      { Give the check the project's own scoped closure so its THIRD direction
        (in the closure, in neither project file) can run here too. Without
        this, `lint --project` and `lint-all --project` would answer the same
        question differently -- and the guard for the rule drives THIS verb, so
        the direction would ship untested. }
      var ScopeDict: TDictionary<string, Boolean> := nil;
      var ClosureList: TArray<string> := nil;
      try
        ScopeDict:= BuildProjectFileScope(AArgs);
        if ScopeDict <> nil then
          for var ScopedFile: string in ScopeDict.Keys do ClosureList:= ClosureList + [ScopedFile];
      except  // dl:ok bare-except@febb -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
        { A closure that cannot be resolved must not take the whole verb down;
          the direction simply does not run. }
        ClosureList:= nil;
      end;
      try
        ProjFindings:= DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr(AArgs.ProjectPath, ClosureList, True,
          UnitNotInDprLibraryRoots(AArgs.ProjectPath));
      finally
        ScopeDict.Free;
      end;
      Findings:= Findings + ProjFindings;
    end;
    { T-22: the same project-level answer lint-all gives, so the rule's guard can
      drive either verb. }
    if WantsDue(HeadGuard, GateRule, [UNIT_NOT_IN_LIBRARY_RULE_ID]) then
      Findings:= Findings + UnitNotInLibraryFindings(AArgs.ProjectPath);
  end;
  { ifdef-undefined-symbol: one file, and only with a project. The snapshot of a
    stand-in lives in a temp folder, so the REAL file's folder is passed for its
    includes; the output seam below rewrites the path back. }
  if WantsDue(HeadGuard, GateRule, [IFDEF_UNDEFINED_RULE_ID]) and TFile.Exists(EffPath) then
  begin
    var IfdefProj: string:= IfdefProjectFile(AArgs, AArgs.DbPath);
    if IfdefProj <> '' then
    begin
      var IfdefIncDirs: TArray<string>:= nil;
      if StandInLogical <> '' then IfdefIncDirs:= [ExtractFilePath(ExpandFileName(StandInLogical))];
      Findings:= Findings + TIfdefUndefinedCheck.CheckFiles([EffPath], IfdefProj,
        LoadLintConfig(AArgs).IfdefAllow, IfdefIncDirs);
    end;
  end;
  { platform-divergent-define: same gate and include plumbing as the rule above. }
  if WantsDue(HeadGuard, GateRule, [PLATFORM_DIVERGENT_RULE_ID]) and TFile.Exists(EffPath) then
  begin
    var DivProj: string:= IfdefProjectFile(AArgs, AArgs.DbPath);
    if DivProj <> '' then
    begin
      var DivIncDirs: TArray<string>:= nil;
      if StandInLogical <> '' then DivIncDirs:= [ExtractFilePath(ExpandFileName(StandInLogical))];
      Findings:= Findings + TPlatformDivergentCheck.CheckFiles([EffPath], DivProj,
        LoadLintConfig(AArgs).PlatformDivergentAllow, DivIncDirs);
    end;
  end;
  except
    on E: Exception do HeadGuard.Failed(E);
  end;
  if EffPath <> '' then
  begin
    Linter:= DRagLint.Lint.Linter.TLinter.Create(AArgs.RulesDir);
    Linter.OnlyRuleId:= GateRule; { D17: narrows execution, not only the report }
    var QueryCfg: TLintConfig:= LoadLintConfig(AArgs);
    { DISABLEFIX-167: --disable narrows execution too; 2.9: so does the OFF state of a query rule }
    Linter.DisabledRuleIds:= QueryCfg.ExplicitlyDisabledIds
      + QueryRulesLeftOff(AArgs, QueryCfg, Linter.DefaultDisabledRuleIds, MarkedRuleIds([EffPath]));
    Linter.CompoundBodiesOnly:= SameText(QueryCfg.RuleParam(RULE_MISSING_BEGIN_END, PARAM_BODIES, ''), BODIES_COMPOUND);
    try
      { Surface the deploy gap instead of silently running with no external rules:
        the exe loads <exe-dir>\rules by default (or --rules-dir). }
      if Linter.ExternalRuleCount = 0 then Writeln(ErrOutput,
        'drag-lint: note: 0 external .scm rules loaded -- place a "rules" folder next to drag-lint.exe, or pass --rules-dir <path> (built-in checks still run).');
      { RULEFLAG 1.70: less the --rule id, as lint-all's ExceptRuleId does -- naming an external rule whose
        JSON says "enabled": false opts it in; before, `lint <f> --rule <it>` ran it and the report dropped it. }
      DefDisabled:= ExceptRuleId(Linter.DefaultDisabledRuleIds, AArgs.Rule); // capture before Free
      { The per-file rules that ship OFF by default. The sixteen ids and the
        reason for each now live ONCE, in
        DRagLint.Lint.RuleCatalog.BUILTIN_RULES_OFF_BY_DEFAULT.

        They used to be written out by hand here AND in lint-all, and the LSP --
        the surface the IDE gutter actually reads -- had no such list at all, so
        it published every one of them: 1,349 spurious marks on this repo. That
        is the third-copy disease PROJECT_RULES_OFF_BY_DEFAULT already records,
        so the fix is the same one: one list, consumed by every surface.

        The `--rule <id>` guard stays exactly as it was -- naming a rule
        explicitly opts it back in for this run. }
      for var BOff: string in BUILTIN_RULES_OFF_BY_DEFAULT do
        if AArgs.Rule <> BOff then DefDisabled:= DefDisabled + [BOff];
      { The project-level rules T4 made reachable from this verb. Same guard
        pattern as the loop above: --rule <id> still opts one back in. }
      for var POff: string in PROJECT_RULES_OFF_BY_DEFAULT do
        if AArgs.Rule <> POff then DefDisabled:= DefDisabled + [POff];
      { --rule MUST gate the external query-rule pass too, not just the built-in
        checks above. Every builtin is wrapped in `if (NarrowRule = '') or
        (NarrowRule = '<id>')`, but these two lines appended the .scm findings
        unconditionally -- so `lint <f> --rule write-only-local` returned
        bare-except findings and no write-only-local ones at all. The filter
        looked like it worked (output shrank) while reporting a rule nobody
        asked for. Filtering the RESULT, rather than teaching the Linter about
        the flag, keeps the one place that knows rule ids (the catalog) in
        charge and cannot fall out of step with the .scm corpus.
        See docs\INBOX-lint-rule-filter-leaks-other-rules.md. }
      { >>> OPEN THE STORE BEFORE THE WALK ASKS IT ANYTHING (T2, 2026-09-03).
        This block used to sit 425 lines BELOW, so `WalkClosure(AArgs, Store, ...)`
        in the directory branch always received Store = nil, always answered "no
        closure", and the pre-parse scope filter B8 shipped was INERT. Every file
        under the folder was still parsed; the non-member DROP that made the
        output look correct was the post-hoc finding filter in FinalizeAndOutput
        doing the whole job by itself.

        Nothing failed, which is why it survived: the 12-control guard asserts on
        the REPORT, and the report was right. Only the cost was wrong -- and, once
        item 1b started deriving the marker scan's scanned-set from this same
        walk, correctness depended on it too.

        QUIET for the non-fix path, and that gate is load-bearing: a non-quiet
        open prints an index-schema warning to STDOUT, and under `--format sarif`
        that line lands inside the document and stops it parsing
        (the DLTester twin t5bs1, DLT.T5bs1.PipelineTests, pins it). }
      Store:= nil;
      if AArgs.Fix and (AArgs.DbPath <> '') and TFile.Exists(AArgs.DbPath) then
      begin
        var StoreOk: Boolean;
        Store:= OpenReadOnlyStore(AArgs.DbPath, StoreOk);
        if not StoreOk then Store:= nil;
      end
      else if (AArgs.DbPath <> '') and TFile.Exists(AArgs.DbPath) and TDirectory.Exists(EffPath) then
      begin
        var WalkStoreOk: Boolean;
        Store:= OpenReadOnlyStore(AArgs.DbPath, WalkStoreOk, {AQuiet=}True);
        if not WalkStoreOk then Store:= nil;
      end;

      var QueryFindings: TArray<TLintFinding>;
      if TFile.Exists(EffPath) then
      begin
        { TAILS168: the oracle lookup probes every manifest index (+1.3 s beside the
          dll-win64 drag-lint.json), so it is timed apart from the rule pass. }
        TraceLintChecker('scm-oracle');
        { O2 (1.45): the .scm predicates may ask the index for a static type or an ancestry. }
        var QueryScope:= TQueryTypeOracleScope.Create(QueryOracleForFile(AArgs, IfThen(StandInLogical <> '', StandInLogical, EffPath)));
        try
          BeginLintMemory;
          TraceLintChecker('scm-rules');
          HeadGuard:= TRuleGuard.Start(EffPath);
          while HeadGuard.NextPass do
          try
            if HeadGuard.Open(['query rules'], True, {ASelfGuarded=}True) then QueryFindings:= Linter.LintFile(EffPath);
          except
            on E: Exception do HeadGuard.Failed(E);
          end;
          { TAILS168: closes scm-rules here -- the flow-store resolution that follows
            also probes the manifest indexes and is not the rule pass. }
          TraceLintChecker('file-setup');
        finally
          EndLintMemory;
          QueryScope.Free;
        end;
        ScannedFiles:= [EffPath];
      end
      else if TDirectory.Exists(EffPath) then
      begin
        { SCOPE THE WALK BEFORE IT PARSES (B8). The non-member DROP already
          existed -- ScopeWalkFindingsToClosure threw those findings away after
          the fact -- so this changes COST, not behaviour: 84 of ORM3 CLIENT's
          284 walked files were parsed only to have their output discarded.

          The skipped names are carried forward because the report must still
          name them. They cannot be recovered later: a file that is never
          parsed produces no finding to infer it from. }
        var InClosure: TDictionary<string, Boolean>:= nil;
        var SkipList : TStringList:= TStringList.Create;
        { Item 1b: the mirror of SkipList. The filter is the ONLY place that
          sees every candidate and its verdict, so recording the kept names here
          is what makes the scanned set equal the scoped set by construction --
          rather than by two pieces of code agreeing about scope, which is how
          they drift. }
        var KeepList : TStringList:= TStringList.Create;
        try
          SkipList.Sorted:= True;
          SkipList.Duplicates:= dupIgnore;
          SkipList.CaseSensitive:= False;
          KeepList.Sorted:= True;
          KeepList.Duplicates:= dupIgnore;
          KeepList.CaseSensitive:= False;
          var HaveClosure: Boolean:= WalkClosure(AArgs, Store, InClosure);
          { ALWAYS assigned now, where it used to be assigned only when a
            closure existed. With no closure the predicate returns True for
            everything, so the walk is unchanged -- it just gets counted. An
            unscoped walk (no --db, or no index covering the folder) is still a
            real scope: it is "every file under this folder", and the markers in
            those files are the markers this run examined. }
          Linter.WalkFilter:=
            function(AFile: string): Boolean
            begin
              if HaveClosure then
              begin
                Result:= InClosure.ContainsKey(LowerCase(ExpandFileName(AFile)));
                if not Result then
                begin
                  SkipList.Add(AFile);
                  Exit;
                end;
              end
              else
                Result:= True;
              if SkipUnreadable(AFile) then Exit(False); { 2.6 LOCKENABLE26 }
              KeepList.Add(AFile);
            end;
          try
            QueryFindings:= Linter.LintFolder(EffPath, True);
          finally
            Linter.WalkFilter:= nil;
          end;
          WalkSkipped := SkipList.ToStringArray;
          ScannedFiles:= KeepList.ToStringArray;
        finally
          SkipList.Free;
          KeepList.Free;
          InClosure.Free;
        end;
      end
      else
      begin
        ReportNotFound(AArgs, 'ERROR: path does not exist: ' + EffPath);
        Exit(2);
      end;
      if NarrowRule <> '' then
      begin
        var KeptQ: TArray<TLintFinding>:= nil;
        for var QF: TLintFinding in QueryFindings do
          if SameText(QF.RuleId, NarrowRule) then KeptQ:= KeptQ + [QF];
        QueryFindings:= KeptQ;
      end;
      Findings:= Findings + QueryFindings;
    finally
      Linter.Free;
    end; // try
    { v0.46: AST checks that need no DB -- single .pas file only. The plugin's
      lint provider runs `lint <buffer>` with no --rule, so all of these surface
      as live edit-time diagnostics. }
    { .dpr joins .pas/.inc: lint-all scans a .dpr with these same AST checks (fixed 2026-08-16),
      so the per-file verb must too or the editor's gutter hides them (1.20.6 T3;
      DLTester DLT.T4ds2.LintDprParity). .dpk stays out: lint-all does not scan it. }
    { A DIRECTORY IS THE UNION OF ITS FILES (lane DIRLINT, 2026-10-27).
      This block used to be gated on TFile.Exists(EffPath), so `lint <dir>` ran
      the .scm pass above and NONE of the built-in checkers below: over
      tests\lint, try-except-swallowed 0 vs 12, nil-check-after-dereference 0
      vs 5, exception-escapes-thread 0 vs 3, while the .scm rules agreed. A
      zero that means "not looked at" read as a clean folder.

      Now every scanned .pas/.inc/.dpr of the walk runs this same block, with
      the same flags, as if it had been linted alone: its own .scm findings are
      handed to it as Findings (the block filters them per file -- the
      string-equality drop, DropNonStringConcat, the buffer reconcile) and its
      result is collected per file, so one file's store cannot filter another
      file's findings. A single file stays byte-identical: one target, no
      bucketing. DLTester DLT.T3s6.LintDirUnionParity. }
    var LintRoot      : string         := EffPath;
    var LintDirMode   : Boolean        := (not TFile.Exists(EffPath)) and TDirectory.Exists(EffPath);
    var PerFileTargets: TArray<string> := nil;
    if LintDirMode then
    begin
      for var PT: string in ScannedFiles do
        if MatchText(ExtractFileExt(PT), ['.pas', '.inc', '.dpr']) then PerFileTargets:= PerFileTargets + [PT];
    end
    else if TFile.Exists(EffPath) and MatchText(ExtractFileExt(EffPath), ['.pas', '.inc', '.dpr']) then
      PerFileTargets:= [EffPath];
    var DirPending: TObjectDictionary<string, TList<TLintFinding>> := nil;
    var DirOut    : TList<TLintFinding>                            := nil;
    { LINTDIRHB: what is the same for every file of a directory run is resolved once, not
      per file (a store open + a config read cost ~10 ms a file; N01 measured ~0.5 s/file on a
      5319-file directory). Single-file runs keep the one-shot path. }
    var DirStores   : TDictionary<string, ISymbolStore> := nil;
    var DirProbes   : TObjectDictionary<string, TDbMembershipProbe> := nil;
    var DirOpens0   : Integer                           := MembershipOpenCount;
    var DirScans0   : Integer                           := MembershipScanCount;
    var DirConsumers: TArray<string>                    := nil;
    var DirConsumersDone: Boolean                       := False;
    var DirCfg      : TLintConfig;
    var DirCfgDone  : Boolean                           := False;
    var DirLibStore : ISymbolStore                      := nil;
    var DirLibDb    : string                            := '';
    var DirLibDone  : Boolean                           := False;
    var DirTotal    : Integer                           := Length(PerFileTargets);
    var DirDone     : Integer                           := 0;
    var DirBeat     : Int64                             := TStopwatch.GetTimestamp;
    try
    if LintDirMode then
    begin
      DirStores := TDictionary<string, ISymbolStore>.Create;
      DirProbes := TObjectDictionary<string, TDbMembershipProbe>.Create([doOwnsValues]);
      DirPending:= TObjectDictionary<string, TList<TLintFinding>>.Create([doOwnsValues]);
      DirOut    := TList<TLintFinding>.Create;
      for var PT: string in PerFileTargets do DirPending.AddOrSetValue(LowerCase(PT), TList<TLintFinding>.Create);
      for var DF: TLintFinding in Findings do
      begin
        var Bucket: TList<TLintFinding>;
        if DirPending.TryGetValue(LowerCase(DF.FilePath), Bucket) then Bucket.Add(DF) else DirOut.Add(DF);
      end;
      Findings:= nil;
      { The two project-file checks above are gated on a FILE target too; they
        already take a file list, so the directory hands them the whole set. }
      var DirProj: string := IfdefProjectFile(AArgs, AArgs.DbPath);
      if (DirProj <> '') and (Length(PerFileTargets) > 0) then
      begin
        HeadGuard:= TRuleGuard.Start('');
        while HeadGuard.NextPass do
        try
        if WantsDue(HeadGuard, GateRule, [IFDEF_UNDEFINED_RULE_ID]) then
          DirOut.AddRange(TIfdefUndefinedCheck.CheckFiles(PerFileTargets, DirProj, LoadLintConfig(AArgs).IfdefAllow, nil));
        if WantsDue(HeadGuard, GateRule, [PLATFORM_DIVERGENT_RULE_ID]) then
          DirOut.AddRange(TPlatformDivergentCheck.CheckFiles(PerFileTargets, DirProj, LoadLintConfig(AArgs).PlatformDivergentAllow, nil));
        except
          on E: Exception do HeadGuard.Failed(E);
        end;
      end;
    end;
    for var PerFile: string in PerFileTargets do
    begin
      EffPath:= PerFile;
      BeginLintMemory; { 2.9: until this file is done; the index was brought up to date before, a fix writes after }
      if LintDirMode then Findings:= DirPending[LowerCase(PerFile)].ToArray;
      TraceLintChecker('config');
      if LintDirMode then LintDirHeartbeat(DirDone, DirTotal, PerFile, DirBeat);
      var Cfg: TLintConfig;
      if LintDirMode and DirCfgDone then Cfg:= DirCfg
      else
      begin
        Cfg:= LoadLintConfig(AArgs);
        DirCfg:= Cfg;
        DirCfgDone:= LintDirMode;
      end;
      TraceLintChecker('store-resolve');
      { THE STORE IS RESOLVED ONCE, HERE, FOR EVERY PER-FILE CHECKER BELOW.

        It used to be resolved further down and handed to TFlowChecker alone,
        while CheckTypeAware, CheckVirtualInConstructor and TNamingChecker.Check
        -- all three of which ALREADY declare an optional store -- were called
        store-less. lint-all passed (Store, fid) to all three, so the two verbs
        answered the SAME question differently about the same file using the
        same index.

        Measured on a two-class fixture: the per-file verb reported
        Class "EFoo" should start with the "T" prefix for EFoo = class(Exception)
        while lint-all was correctly silent -- NamingChecks can only recognise an
        exception class through the store (NamingChecks.pas:616-617), so without
        it the check falls to the plain T-prefix branch. That is a false positive
        painted into the editor gutter on correct code, and it is the REVERSE of
        the parity complaint: a finding the IDE INVENTS rather than one it hides.

        The hoist is the whole fix for that direction -- same resolution, same
        membership rule, merely computed before the first consumer instead of
        after three of them. docs\PLAN-SESSION-47.md T1;
        DLTester DLT.T4ds3.LintStage1StoreParity. }
      var FlowStore: ISymbolStore := nil;
      var FlowFid  : Int64        := 0;
      { MEMBERSHIP is the criterion, not existence and not position. Two traps
        sit on this path and each one alone silently restores the store-free
        behaviour this block exists to end:

        1. AArgs.DbPath USED TO BE defaulted to <cwd>\drag-lint.sqlite, a
           convention the _D-RAG layout retired. That default is GONE (owner
           ruling 2026-08-26) and DbPath is now empty unless --db or a manifest
           section supplies one -- so the specific trap below can no longer be
           armed by ParseArgs itself. The REASONING still stands and is why the
           membership probe is here: a stray index left on any path passes an
           existence test, opens cleanly, reports a current schema, and then
           answers "I do not have that file" for everything. Testing `<> ''` or
           TFile.Exists both take it.
        2. ResolveConsumerDbs' FIRST entry is the manifest's first section when
           the run names no --project -- on this machine an unrelated ORM3
           project. Position is not ownership.

        So ask every candidate the only question that matters: do you contain
        THIS file? DbContainsFile is the same probe `resolve-dbs --in` uses, so
        this verb and that diagnostic now answer with one index by construction. }
      { IDENTITY, not text. Under --stand-in-for these two differ: the text is
        the materialised snapshot, the identity is the real file the index knows
        about. Asking membership about the snapshot is what produced
        `store=False fid=0` and silently dropped the store for every unsaved
        buffer the IDE ever linted. }
      var FlowIdent: string := IfThen(StandInLogical <> '', StandInLogical, EffPath);
      var FlowAbs  : string := ExpandFileName(FlowIdent);
      var FlowDb   : string := '';
      if TFile.Exists(AArgs.DbPath) and LintDirDbContains(DirProbes, AArgs.DbPath, FlowAbs) then
        FlowDb:= AArgs.DbPath;
      if FlowDb = '' then
      begin
        if not (LintDirMode and DirConsumersDone) then
        begin
          DirConsumers:= ResolveConsumerDbs(AArgs);
          DirConsumersDone:= LintDirMode;
        end;
        for var FlowC: string in DirConsumers do
          if TFile.Exists(FlowC) and LintDirDbContains(DirProbes, FlowC, FlowAbs) then
          begin
            FlowDb:= FlowC;
            Break;
          end;
      end;
      if (FlowDb <> '') and TFile.Exists(FlowDb) then
      begin
        var FlowOk: Boolean;
        if LintDirMode and DirStores.TryGetValue(FlowDb, FlowStore) then FlowOk:= FlowStore <> nil
        else
        begin
          FlowStore:= OpenReadOnlyStore(FlowDb, FlowOk, {AQuiet=}True);
          if not FlowOk then FlowStore:= nil;
          if LintDirMode then DirStores.AddOrSetValue(FlowDb, FlowStore);
        end;
        if FlowStore <> nil then
        begin
          { EXPAND FIRST. The index stores absolute, backslash-separated paths,
            so a relative or forward-slash target misses and the store is then
            dropped -- silently restoring the very false positives this block
            exists to remove. Measured on our own CLI.pas: the absolute form
            reports 2 findings (agreeing with lint-all) and the relative form
            `src/cli/DRagLint.CLI.pas` reported 20. Try the path as given first,
            since a caller that already passes the store's own canonical form
            (lint-all does) must not pay an ExpandFileName per file. }
          FlowFid:= FlowStore.FindFileIdByPath(FlowIdent);
          if FlowFid <= 0 then FlowFid:= FlowStore.FindFileIdByPath(ExpandFileName(FlowIdent));
          if FlowFid <= 0 then
          begin
            FlowStore:= nil;
            FlowFid:= 0;
          end;
          { D27: this store runs the doc rules, so its recorded project names the tag. }
          if FlowStore <> nil then TSharedFacts.ProjectTag:= ProjectTagFor(FlowStore, FlowDb, AArgs);
        end;
      end;
      { E29 / LSP C11: decided HERE, before the flow checker, because both the flow
        gate and the project-rules gate below read it -- see those gates. }
      FlowIsLibrary:= (FlowStore <> nil) and (FlowFid > 0) and IsManifestLibraryDb(FlowDb);
      { Say which index answered. Both traps above are INVISIBLE from the output
        -- a dropped store does not fail, it just quietly reports more -- and
        this line is what turned four rebuild-and-guess cycles into one run.
        stderr, so it cannot corrupt --format json|sarif. }
      if GetEnvironmentVariable('DRAGLINT_DEBUG') <> '' then
        Writeln(ErrOutput, Format('[flowdb] eff=%s ident=%s db=%s store=%s fid=%d',
          [EffPath, FlowIdent, FlowDb, BoolToStr(FlowStore <> nil, True), FlowFid]));
      { The platform library store, which lint-all passes to TFlowChecker and
        this verb passed as a bare nil. It answers what a project index cannot
        -- ownership questions such as "does this constructed type descend from
        TComponent" -- so without it the flow checker's ownership reasoning
        degrades exactly here and nowhere else.

        GATED ON FlowStore <> nil, and the gate is a cost decision, not tidiness.
        The library index is ~2.2 GB; opening it is measurable (the hover path
        was once 470-780 ms for precisely this) and the IDE spawns this verb on
        every buffer against a HARD 8 s timeout whose failure branch shows NO
        diagnostics at all. With no project store the run is store-free by
        definition and the library alone cannot make it store-backed, so paying
        that open would buy nothing. No --db therefore costs exactly what it
        cost before.

        Opened but NOT migrated, matching DoLintAll and OpenLibraryStores: it is
        a shared read-mostly index the IDE also holds open, and migrating it as a
        side effect of linting would take a write lock on someone else's 2.2 GB.
        A failure degrades to project-only rather than failing the run. }
      var FlowLibStore: ISymbolStore := nil;
      { The library path ACTUALLY opened ('' when none or stale): the rule-cache key
        must say which library the cached duplicate-global-decl answer was built with. }
      var FlowLibUsed: string := '';
      { ...and only for a run that asks a checker which READS it (D3): the
        with-hiding walk, the flow checker and the project pass, and the
        type-name-prefix ancestry hop (the exception-ancestry chain continues
        into the library index), and param-name-prefix (1.65 FP165: the methods of a
        library interface the class implements, e.g. IInterface / ToolsAPI), and
        property-accessor-name (1.67 L5-LINTFIX: a library ancestor's virtual Get/Set<Prop>) and
        hides-ancestor-virtual (1.68 FP168-MISC ORM3S-17: the same library ancestor walk). }
      if (FlowStore <> nil) and  // dl:ok boolean-expression-complexity@1c27 -- REVIEWED 2026-12-10 FP168-MISC-A: one OR per independent checker family that reads the library store (hides-ancestor-virtual joins property-accessor-name); naming each sub-expression would only restate the rule list
         (LintRuleWants(GateRule, LINT_GATE_WITH_HIDING) or LintRuleWants(GateRule, ['property-accessor-name', 'hides-ancestor-virtual'])
          or LintRuleWants(GateRule, LINT_GATE_FLOW) or LintRuleWants(GateRule, LINT_GATE_PROJECT_RULES)
          or LintRuleWants(GateRule, ['type-name-prefix', 'param-name-prefix', MISSING_USES_RULE])
          or LintRuleWants(GateRule, LINT_GATE_TYPE_AWARE) or LintRuleWants(GateRule, LINT_GATE_DEAD_CODE)
          or LintRuleWants(GateRule, LINT_GATE_EXPR) or LintRuleWants(GateRule, LINT_GATE_CONCURRENCY)
          or LintRuleWants(GateRule, LINT_GATE_EXCEPTION_THREAD) or LintRuleWants(GateRule, ['dataset-open-without-close'])
          or LintRuleWants(GateRule, TV151Dispatch.RuleIds)) then
      begin
        var FlowLibDb: string := LintLibraryDb(AArgs);
        { A STALE library index degrades to project-only exactly like an
          unopenable one -- see OpenLibraryStoreIfCurrent for why a bare Create
          here was an access violation waiting for the next schema bump. }
        var FlowLibWhy: string;
        TraceLintChecker('library-store');
        if LintDirMode and DirLibDone and SameText(DirLibDb, FlowLibDb) then FlowLibStore:= DirLibStore
        else
        begin
          FlowLibStore:= OpenLibraryStoreIfCurrent(FlowLibDb, FlowLibWhy);
          if FlowLibWhy <> '' then EmitStatusLine(AArgs, 'WARNING: ' + FlowLibWhy);
          if LintDirMode then
          begin
            DirLibStore:= FlowLibStore;
            DirLibDb:= FlowLibDb;
            DirLibDone:= True;
          end;
        end;
        if FlowLibStore <> nil then FlowLibUsed:= FlowLibDb;
      end;
      for var Asked: ISymbolStore in [FlowStore, FlowLibStore] do KeepNamesOf(Asked);
      { Mirror of lint-all's drop (see the note above ScanAdd(0) there): when a
        store is present, the PRECISE type-aware string-equality built-in runs
        inside CheckTypeAware below and supersedes the broad .scm rule, whose
        guards are type-blind. Keeping both would double-report and would drag
        the .scm rule's false positives -- `Key = VK_F10`, an enum compared to
        its own const -- back in beside the correct answer.

        This is BELOW the .scm pass rather than beside it because the .scm
        findings are collected before this store exists; filtering the result is
        what keeps the two verbs' rule lists from drifting apart again.

        Reachable only when the rule is force-enabled (--rule or config
        "enabled"), since it otherwise ships in DefDisabled on this path. That
        is why it explains 0 findings today and would explain a divergence the
        first time somebody opts in. }
      if FlowStore <> nil then
      begin
        var KeptSE: TArray<TLintFinding> := nil;
        for var SEF: TLintFinding in Findings do
          if not SameText(SEF.RuleId, 'string-equality-comparison') then KeptSE:= KeptSE + [SEF];
        Findings:= KeptSE;
        { The .scm concat-in-loop query cannot see a type; with a store, drop the
          accumulations whose target is proven non-string (R11). Same filter as
          lint-all and the LSP -- see TAstChecker.DropNonStringConcat. }
        Findings:= DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat(EffPath, FlowStore, FlowFid, Findings);
      end;
      { unused local variables (H2164) }
      { TAILS168: a per-file checker runs only when one id it can emit survives the final
        filter (LintGateOpen) -- --disable, the config and default-off skip the work, not only
        the findings. Read once per file; the flow pass below takes the same predicate. }
      var GateKept: TFunc<string, Boolean>:= RuleKeptByRun(AArgs, Cfg, MarkedRuleIds([EffPath]));
      { 2.7: a checker that raises is named and left out; the pass goes on behind it (TRuleGuard). }
      var Guard: TRuleGuard:= TRuleGuard.Start(EffPath);
      while Guard.NextPass do
      try
      TraceLintChecker('ast-checks');
      if GateDue(Guard, GateRule, GateKept, ['unused-local']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals(EffPath);
      { syntax errors (tree-sitter ERROR/MISSING) -- this is what makes a typed
        syntax error show up in the editor like the IDE's Error Insight. }
      if GateDue(Guard, GateRule, GateKept, ['syntax-error']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors(EffPath);
      { unbalanced begin/end (a common edit-time mistake) }
      if GateDue(Guard, GateRule, GateKept, ['unbalanced-begin-end']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd(EffPath);
      { v0.47: raise inside a finally block (masks the in-flight exception) }
      if GateDue(Guard, GateRule, GateKept, ['raise-in-finally']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally(EffPath);
      { v0.47: unreachable code after Exit/raise/Break/Continue/Halt }
      if GateDue(Guard, GateRule, GateKept, ['code-after-exit']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit(EffPath);
      { v0.47: Exit/Break/Continue/Halt inside a finally block }
      if GateDue(Guard, GateRule, GateKept, ['control-flow-in-finally']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally(EffPath);
      { v0.48: routine size/complexity metrics (conservative defaults: params>7, locals>25, body>120 lines, nesting>5) }
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_ROUTINE_METRICS) then
        for F in RoutineMetricFindings(EffPath, 'method-too-long', Cfg) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { with-scope hiding: ONE walk emits both ids. It used to sit under the
        type-aware gate below, whose id list names enum-read-inside-with but not
        with-hides-outer-symbol, so `--rule with-hides-outer-symbol` never ran it
        (INBOX-defects-found-2026-09-23-rule-work.md, D2). Its own gate now. }
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_WITH_HIDING) then
      begin
        TraceLintChecker('with-hiding');
        for F in DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding(EffPath, FlowStore, FlowLibStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      end;
      { X4: a bare read the index bound to a scoped-enum value (needs the index) }
      if GateDue(Guard, GateRule, GateKept, ['enum-bare-read-scoped']) then
        Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped(EffPath, FlowStore, FlowFid);
      { a name declared in a unit the file does not use (project index + library) }
      if GateDue(Guard, GateRule, GateKept, [MISSING_USES_RULE]) then
        Findings:= Findings + TMissingUsesChecker.Check(EffPath, FlowStore, FlowFid, [FlowStore, FlowLibStore]);
      { B-ENUM: a hard-coded enum ordinal (the index widens what counts as an enum) }
      if GateDue(Guard, GateRule, GateKept, [ENUM_ORDINAL_CAST_RULE]) then
        Findings:= Findings + TEnumOrdinalCastChecker.Check(EffPath, FlowStore, FlowFid);
      { v0.48: type-aware checks (float equality, FreeAndNil-on-interface, v0.52 win64 cast) via a per-file type map.
        Gated on LINT_GATE_TYPE_AWARE (D3); before that it ran for every --rule. }
      { LSP C12: a platform-library unit skips the type map too, for the flow
        ruling's reason (LSP C11, below): its findings -- float equality, lossy
        casts, FreeAndNil on an interface -- are type-correctness of code the
        user cannot edit. Measured on System.IOUtils.pas against library-Win64:
        0 findings for 0.5 s of the per-file budget. The structural AST checks
        that follow keep running; they are what an RTL file still shows.
        tests\autotest\run_lsp_library_margin_guard.ps1. }
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_TYPE_AWARE) and (not FlowIsLibrary) then
      begin
        TraceLintChecker('type-aware');
        for F in DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware(EffPath, FlowStore, FlowFid, FlowLibStore, GateKept) do { 2.5 PROFILECERT26: a dropped id's branch is not computed }
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      end;
      { v0.49: FireDAC Open/ExecSQL vs SQL-kind mismatch }
      if GateDue(Guard, GateRule, GateKept, ['firedac-open-execsql-mismatch']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch(EffPath);
      { v0.50: object created + freed without try-finally (leak on exception) }
      if GateDue(Guard, GateRule, GateKept, ['unprotected-object-free']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree(EffPath);
      { v0.52: use of an object after X.Free (dangling reference) }
      if GateDue(Guard, GateRule, GateKept, ['use-after-free']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUseAfterFree(EffPath, FlowStore, FlowLibStore);
      { v0.56: UI access inside a TThread.Execute (not thread-safe) }
      if GateDue(Guard, GateRule, GateKept, ['ui-access-in-thread']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread(EffPath);
      { v0.61: unit-level global variable whose type is the form class -- potential leak }
      if GateDue(Guard, GateRule, GateKept, ['global-form-variable']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars(EffPath);
      { v0.80: any unit-level writable var -- Fowler "Global Data" refactoring smell (#14) }
      if GateDue(Guard, GateRule, GateKept, ['mutable-global-variable']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars(EffPath, FlowStore, FlowFid);
      { v0.83: value-returning function that also mutates a field -- Command-Query Separation (OFF) }
      if GateDue(Guard, GateRule, GateKept, ['separate-query-from-modifier']) then Findings:= Findings
        + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier(EffPath);
      { v0.63: WinExec/ShellExecute/CreateProcess with a non-literal command -- injection risk }
      if GateDue(Guard, GateRule, GateKept, ['unsafe-shellexecute']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec(EffPath);
      { v0.63: concatenated path to a file API -- path traversal risk }
      if GateDue(Guard, GateRule, GateKept, ['path-traversal']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal(EffPath);
      { v1.10: a hardcoded path PORTION that actually reaches a filesystem sink. Built-in
        because it needs a backward walk a .scm predicate cannot express -- it SUPERSEDES
        and replaces rules\hardcoded-absolute-path.scm, which was deleted in the same
        change, so unlike string-equality-comparison there is no .scm left to filter out. }
      if GateDue(Guard, GateRule, GateKept, ['hardcoded-absolute-path']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath(EffPath, FlowStore);
      { v0.63: loop whose first body statement is Exit/Break/raise -- runs at most once }
      if GateDue(Guard, GateRule, GateKept, ['loop-executes-at-most-once']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce(EffPath);
      { v0.63: Format() specifier/argument count + literal type mismatch (one walk, two ids) }
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_FORMAT_CALL) then
        for F in DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall(EffPath, FlowStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { v0.63: try..except that swallows the exception (no raise/log/HandleException) }
      if GateDue(Guard, GateRule, GateKept, ['try-except-swallowed']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept(EffPath);
      { v0.63: dataset opened without a matching Close in a finally block }
      if GateDue(Guard, GateRule, GateKept, ['dataset-open-without-close']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen(EffPath, FlowStore, FlowFid, FlowLibStore);
      { v0.63: critical section acquired without a matching Leave/Release in finally }
      if GateDue(Guard, GateRule, GateKept, ['criticalsection-not-released']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection(EffPath, FlowStore, FlowFid, FlowLibStore);
      { v0.63: routine with more than 5 Exit statements }
      if GateDue(Guard, GateRule, GateKept, ['too-many-exit-points']) then Findings:= Findings + RoutineMetricFindings(EffPath, 'too-many-exit-points', Cfg);
      if GateDue(Guard, GateRule, GateKept, ['stat-gated-destructive']) then Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive(EffPath);
      { v0.63: cyclomatic complexity over 15 }
      if GateDue(Guard, GateRule, GateKept, ['cyclomatic-complexity']) then Findings:= Findings + RoutineMetricFindings(EffPath, 'cyclomatic-complexity', Cfg);
      if GateDue(Guard, GateRule, GateKept, ['cognitive-complexity']) then Findings:= Findings + RoutineMetricFindings(EffPath, 'cognitive-complexity', Cfg);
      { v0.63: virtual/dynamic method called from a constructor of its own class }
      if GateDue(Guard, GateRule, GateKept, ['virtual-method-in-constructor']) then Findings:= Findings
        + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor(EffPath, FlowStore, FlowFid);
      { M2: flow-sensitive checks (definite-assignment etc.).

        THE STORE IS NOT OPTIONAL HERE. Without it the definite-assignment pass
        cannot tell a RECORD local -- whose own `X.Init` method call DEFINES it,
        a record having no constructor -- from a class reference, where the same
        shape is a nil dereference worth reporting. IsRecordType has no
        naming-convention fallback by design, so store-free it answers False for
        everything and every record local read after its own initialiser call is
        reported as a DEFINITE use-before-assignment.

        Measured 2026-08-26 over this project's own 90 scanned source files:
        store-free emits 23 used-before-assignment ERRORS where lint-all's
        store-backed pass emits 3. The other two numbers are IDENTICAL across
        both paths -- 34 warnings and 29 overwrite-before-read -- so the store is
        the only variable, and the 20 extra errors are all false.

        That is precisely what the editor gutter shows: DragLint.Plugin.
        LiveDiagnostics runs `drag-lint lint "<file>"` with NO --db, and this
        rule has been error-severity since 9f78db3. 20 of 23 red marks on our
        own source were manufactured by the missing store.

        Resolved like every other consumer resolves one (ResolveConsumerDbs
        orders by MEMBERSHIP when the run names a file), and the store is kept
        only when this exact file is IN that index -- a foreign project's
        symbols would answer wrong-but-plausibly, which is the hazard the
        membership ordering exists for. No index, or the file not in it, falls
        back to exactly the previous store-free behaviour.

        Cost was measured BEFORE this was added, not assumed: three runs
        store-free 4.29 s vs 4.07 s with the store -- the open disappears next
        to process start and parse. Opened QUIETLY because OpenReadOnlyStore's
        schema-behind line goes to stdout and would corrupt --format sarif. }
      { LSP C11: A PLATFORM-LIBRARY UNIT GETS NO FLOW PASS EITHER. Measured on
        System.IOUtils.pas against library-Win64 after E29: flow was 9.8 s of a
        17.5 s run (DRAGLINT_PROFILE), so `lsp --full-rules` and the IDE plugin,
        both on an 8 s child budget, timed out and fell back to the subset on
        every RTL file the user opened. The user cannot edit the RTL, so its
        dataflow findings are noise; a project file's store is never named
        `library-`, so its flow run is unchanged.
        DLTester DLT.T4fs3.LspLibraryFlowTimeoutGuard. }
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_FLOW) and (not FlowIsLibrary) then
      begin
        TraceLintChecker('flow');
        for F in DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check(EffPath, FlowStore, FlowFid, FlowLibStore,
                   GateKept, Cfg.ThresholdFor('case-else-assumed-exhaustive', 0) <> 0) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      end;
      { v0.68: naming-convention prefix rules (config-driven). The store enables
        the exception-ancestry sub-check of type-name-prefix + the library store
        continues the chain -- without them EFoo = class(Exception) is reported
        as needing a 'T' prefix. }
      TraceLintChecker('naming');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_NAMING) then
        for F in DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check(EffPath, Cfg.Naming, FlowStore, FlowFid, FlowLibStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { v0.68: dead-code checks (unused-parameter, identical-then-else, referenced-never-set)
        v0.70: + redundant-parentheses + commented-out-code
        v0.71: + function-result-ignored
        v0.72: + destructor-without-override (#5) + case-with-too-few-branches +
        boolean-expression-complexity (#6, thresholds) + exception-constructed-but-not-raised
        + duplicate-exception-handler (#7) -- all from the same TDeadCodeChecker.Check }
      TraceLintChecker('dead-code');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_DEAD_CODE) then
        for F in DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check(
          EffPath, Cfg.ThresholdFor('case-with-too-few-branches', 2), Cfg.ThresholdFor('boolean-expression-complexity', 4), Cfg.ThresholdFor('unit-too-large', 2000),
          Cfg.ThresholdFor('message-chain', 4), FlowStore, FlowFid, FlowLibStore, Cfg.ThresholdFor('unused-parameter-skip-empty-body', 1) <> 0, GateKept) do { 2.5 PROFILECERT26 }
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { Clippy-parity wave (L0): the seven new per-file checker units. }
      TraceLintChecker('controlflow');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_CONTROL_FLOW) then
        for F in DRagLint.Diagnostics.ControlFlowChecks.TControlFlowChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('expr');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_EXPR) then
        for F in DRagLint.Diagnostics.ExprChecks.TExprChecker.Check(EffPath, Cfg, FlowStore, FlowFid, FlowLibStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('decl');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_DECL) then
        for F in DRagLint.Diagnostics.DeclChecks.TDeclChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('size');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_SIZE) then
        for F in DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('concurrency');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_CONCURRENCY) then
        for F in DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check(EffPath, Cfg, FlowStore, FlowFid, FlowLibStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('disallowed');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_DISALLOWED) then
        for F in DRagLint.Diagnostics.DisallowedChecks.TDisallowedChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('modernize');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_MODERNIZE) then
        for F in DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('pp');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_PP) then
        for F in DRagLint.Diagnostics.PpChecks.TPpChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { Gap-rules wave (G0): the five new per-file checker units. }
      TraceLintChecker('ownership');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_OWNERSHIP) then
        for F in DRagLint.Diagnostics.OwnershipChecks.TOwnershipChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('boundsnil');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_BOUNDS_NIL) then
        for F in DRagLint.Diagnostics.BoundsNilChecks.TBoundsNilChecker.Check(EffPath, Cfg, FlowStore, FlowFid,
          LintGateOpen(GateRule, GateKept, ['fixed-array-counter-unchecked'])) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('exceptionthread');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_EXCEPTION_THREAD) then
        for F in DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check(EffPath, Cfg, FlowStore, FlowFid, FlowLibStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('declparity');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_DECL_PARITY) then
        for F in DRagLint.Diagnostics.DeclParityChecks.TDeclParityChecker.Check(EffPath, Cfg, FlowStore, FlowFid, FlowLibStore) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('parityext');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_PARITY_EXT) then
        for F in DRagLint.Diagnostics.ParityExtChecks.TParityExtChecker.Check(EffPath, Cfg, FlowStore, FlowFid) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      TraceLintChecker('lifetimeshape');
      if GateDue(Guard, GateRule, GateKept, LINT_GATE_LIFETIME_SHAPE) then
        for F in TLifetimeShapeChecker.Check(EffPath, FlowStore, FlowFid,
            (NarrowRule = IDENTIFIER_CASE_MISMATCH_RULE) or Cfg.IsNamedByRun(IDENTIFIER_CASE_MISMATCH_RULE)) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { v151 lane FRAME: the v151 rule lanes (DRagLint.V151.Dispatch) -- .pas, its raw
        bytes and its sibling .dfm. Wants is False while no lane declares a rule. }
      TraceLintChecker('v151');
      if Guard.Open(TV151Dispatch.RuleIds, TV151Dispatch.Wants(LintSubRule(GateRule, TV151Dispatch.RuleIds)) and LintGateOpen(GateRule, GateKept, TV151Dispatch.RuleIds), {ASelfGuarded=}True) then { TAILS168 }
      begin
        var FileCtx: TV151FileCtx:= TV151FileCtx.Make(EffPath, Cfg, FlowStore, FlowFid, FlowLibStore, LintSubRule(GateRule, TV151Dispatch.RuleIds));
        if (FlowStore <> nil) or (AArgs.ProjectPath <> '') then
          FileCtx.ProgramHasConsole:= ProgramConsoleProbe(FlowStore, FlowDb, AArgs.ProjectPath);
        FileCtx.FixAsked:= AArgs.FixRule;
        FileCtx.Keep:= GateKept; { 2.6 KNOWN26: as in lint-all; without it the lanes ran every rule and --disable only hid the findings }
        for F in TV151Dispatch.CheckFile(FileCtx) do
          if (NarrowRule = '') or SameText(NarrowRule, F.RuleId) then Findings:= Findings + [F];
      end;
      { v0.77: clone / duplicate-code detection (#6) -- within-file (single-file lint).
        lint-all uses CheckProject instead (LATER task) so within-file clones are
        not double-reported. }
      TraceLintChecker('clone');
      if WantsDue(Guard, GateRule, ['duplicate-code']) and Cfg.IsEnabled('duplicate-code') then { DISABLEFIX-167 }
        for F in DRagLint.Diagnostics.CloneChecks.TCloneChecker.Check(EffPath, Cfg.ThresholdFor('duplicate-code', DRagLint.Diagnostics.CloneChecks.DUPLICATE_CODE_MIN_TOKENS)) do
          if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      { THE PROJECT-WIDE RULES THAT ARE COMPUTABLE FOR ONE FILE.

        This is the 75% of the owner's report the IDE never showed. Measured
        against their own DataCopy lint-report-20260828.txt, 207 of 260 findings
        (79%) came from rules `lint <file>` does not run -- doc-drift 128 (49%),
        unused-unit-in-uses 66 (25%), review-marker-unused 9, unused-public-
        symbol 4. None of them is genuinely whole-project: the INDEX already
        holds the project-wide state, and the two verbs simply never shared it.

        Gated on the store CONTAINING this file, which is the same membership
        rule the flow store uses above. Without an index these questions have no
        answer at all, so the verb degrades to exactly what it did before. }
      FlowStoreSeen:= (FlowStore <> nil) and (FlowFid > 0);
      { E29: A PLATFORM-LIBRARY UNIT GETS NO PROJECT-RULES PASS.
        The library index contains every RTL/VCL unit, so the membership gate
        above hands it this block, whose whole-store passes then ran over ~7,000
        files for one file's answers: `lint System.IOUtils.pas` against
        library-Win64 (or with no --db, which resolves library-Win32) never
        finished -- killed past 490 CPU-s; even unused-private-member alone
        spent 28 s in the two whole-refs scans. The answers are meaningless
        anyway: who calls an RTL routine, or whether an RTL import is used, is
        about the CONSUMERS, which are not in the library index -- the same
        ruling as ResolveFrameworkContextDb, with the same manifest library-section
        test (IsManifestLibraryDb; RQ-6b: no `library-` file-name prefix). The per-file checkers above keep the store.
        tests\autotest\run_lint_library_unit_project_rules_guard.ps1.
        FlowIsLibrary is set after the store is resolved, above the flow gate. }
      if FlowStoreSeen and (not FlowIsLibrary) then
      begin
        { THE INDEX-WIDE RULES, NARROWED TO THIS FILE'S FINDINGS.

          The RELATIONAL questions are still answered over the whole store --
          unused-unit-in-uses asks whether anything references an import,
          unused-public-symbol whether anything calls a routine -- and the
          result is still filtered to this file. What is narrowed (FlowFid) is
          only the per-file LOOP: it used to visit every file in the index and
          throw all but one answer away, 7.6 s of a 36.5 s run on ORM3
          BASICS.PAS for unused-unit-in-uses alone. Every finding that loop
          emits is stamped with its own file and its memos are caches, so this
          file's answer is unchanged -- DLTester DLT.T4ds3.LintFileScopedLoopParity
          compares full tuples against lint-all for every fixture file.

          The whole-store collectors (circular-uses, repeated-type-switch,
          duplicate-global-decl, ...) still run in full: narrowing those is
          steps 2-3 of docs\superpowers\plans\2026-10-14-single-file-lint-scoping-notes.md.
          doc-drift is still NOT here: its cost is per-decl.

          LibStore is load-bearing for unused-unit-in-uses, not optional. A
          PROJECT store cannot see System.IniFiles, so without the library index
          the rule's own is-it-indexed gate answers False for every RTL/VCL
          import and it reports ZERO -- which reads as a clean project. }
        var MyPath: string := FlowStore.GetFilePath(FlowFid);
        var SibKeep : TList<ISymbolStore>  := TList<ISymbolStore>.Create;
        var SibOwned: TObjectList<TObject> := TObjectList<TObject>.Create(True);
        try
          { Each whole-store pass is entered only when --rule can be one of its
            ids (D3), and is HANDED the rule so it narrows inside as well. That
            second half is also what makes an OFF-by-default project rule
            reachable here: TProjectLintRules.OptedIn treats the requested rule
            as opted in, the same contract lint-project and lint-all honour. }
          { Which rules a marker in this file names -- read once, for the two passes
            below that may skip a rule the final filter would drop. }
          var Marked: TArray<string>:= MarkedRuleIds([EffPath, MyPath]);
          if Guard.Open(LINT_GATE_PROJECT_RULES, LintRuleWants(GateRule, LINT_GATE_PROJECT_RULES), {ASelfGuarded=}True) then
          begin
            TraceLintChecker('project-rules');
            { The opt-in-gated rules through the same ShouldKeep gate lint-all uses: the ON ones
              (LINT_FILE_OPTIN_ON) unless disabled, and the OFF ones the config / --enable turns on. }
            var FileOptIn: TArray<string>:= LintFileOptIn(Cfg);
            var WholeGraph: TFunc<string, TArray<TLintFinding>>:=
              WholeGraphProvider(FlowStore, FlowLibStore, FlowDb, FlowLibUsed, GateRule,
                                 RuleKeptByRun(AArgs, Cfg, Marked));
            for F in DRagLint.Lint.ProjectRules.TProjectLintRules.Run(
                       FlowStore, LintListedRules(GateRule, LINT_GATE_PROJECT_RULES), MakeSiblingStoreResolver(AArgs, SibKeep, SibOwned), FlowLibStore,
                       FileOptIn, {AOnlyFileId=}FlowFid, WholeGraph, MakeSiblingProjectLister(AArgs),
                       LoadLintConfig(AArgs).EffectiveIdeRequiredUnits) do
              if SameText(F.FilePath, MyPath) and ((NarrowRule = '') or (NarrowRule = F.RuleId)) then
                Findings:= Findings + [F];
            { E18 T15b: circular-uses for EVERY unit of a cycle, on the uses line, with the
              `cycles --fix` command -- the Structure tree's "Fix this cycle" node. WholeGraph is
              memoised, so the second ask is the same answer Run just used. }
            if LintRuleWants(GateRule, ['circular-uses']) then
              Findings:= CircularUsesForFile(Findings, FlowStore, FlowFid, MyPath, WholeGraph('circular-uses'),
                AArgs.ProjectPath, (if FlowDb <> '' then FlowDb else AArgs.DbPath));
            { the pass above read this file's uses from the INDEX; the buffer is
              what the user is looking at }
            Findings:= ReconcileUnusedUnitsWithBuffer(Findings, EffPath);
          end;
          if WantsDue(Guard, GateRule, ['used-unit-not-resolvable']) then
          begin
            TraceLintChecker('used-unit-resolvable');
            var UnitLibDb: string:= UsedUnitLibraryDb(AArgs);
            DropUnreadableLibraryDb(UnitLibDb);
            for F in DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable(FlowStore, UnitLibDb, AArgs.ProjectPath) do
              if SameText(F.FilePath, MyPath) and ((NarrowRule = '') or (NarrowRule = F.RuleId)) then
                Findings:= Findings + [F];
          end;
          if WantsDue(Guard, GateRule, LINT_GATE_CLASS_METRICS) then
          begin
            TraceLintChecker('class-metrics');
            for F in DRagLint.Lint.ClassMetrics.TClassMetrics.Run(FlowStore, Cfg, NarrowRule,
                       {AOnlyFileId=}FlowFid, RuleKeptByRun(AArgs, Cfg, Marked)) do
              if SameText(F.FilePath, MyPath) and ((NarrowRule = '') or (NarrowRule = F.RuleId)) then
                Findings:= Findings + [F];
          end;          { taint wave T2: the sinks of THIS file; the walk may leave it (callers, fields, library) }
          if WantsDue(Guard, GateRule, LINT_GATE_TAINT) and TaintWanted(RuleKeptByRun(AArgs, Cfg, Marked)) then
          begin
            TraceLintChecker('taint');
            Findings:= Findings + RunTaintRules(FlowStore, FlowLibStore, [FlowFid], Cfg, NarrowRule, MyPath);
          end;
          if WantsDue(Guard, GateRule, [SCHEMA_MAXLEN_DRIFT_RULE, SCHEMA_LENGTH_BOUND_RULE]) then   { 1.53 FR-LINT: field repository facts }
          begin
            var SchemaRun: TSchemaLintResult:= RunSchemaRules(FlowStore, LocateFieldRepository(IfdefProjectFile(AArgs, FlowDb), AArgs.RepoPath), FlowFid);
            ReportSchemaRun(SchemaRun, AArgs.Quiet);
            for F in SchemaRun.Findings do
              if SameText(F.FilePath, MyPath) and ((NarrowRule = '') or (NarrowRule = F.RuleId)) then Findings:= Findings + [F];
          end;
          if Guard.Open(['index rules'], True, {ASelfGuarded=}True) then { 2.9 QRULE29: *.dlrule.json }
          begin
            UseIndexRules(AArgs, FlowDb);
            var IndexKept: TFunc<string, Boolean>:= RuleKeptByRun(AArgs, Cfg, nil);
            Findings:= Findings + IndexRuleFindings(FlowDb,
              function(AId: string): Boolean begin Result:= LintRuleWants(GateRule, [AId]) and IndexKept(AId); end, MyPath, INDEX_RULES_LINT_MS);
          end;
        finally
          SibKeep .Free;
          SibOwned.Free;
        end;
      end;
      if (FlowStore <> nil) and (FlowFid > 0) and LintFileRunsDocRules(AArgs) then
      begin
        var DocDb: string := if FlowDb <> '' then FlowDb else AArgs.DbPath;
        if WantsDue(Guard, GateRule, LINT_GATE_DOC_DRIFT) then
          for F in DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift(
                     FlowStore, DocRenderOptionsFor(AArgs, DocDb), FlowFid) do
            if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
        if WantsDue(Guard, GateRule, ['missing-doc']) then
          for F in DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc(FlowStore, FlowFid) do
            if (NarrowRule = '') or (NarrowRule = F.RuleId) then Findings:= Findings + [F];
      end;
      except
        on E: Exception do Guard.Failed(E);
      end;
      { 152c RINC: a uses-list fragment include is not a parse error -- the rule lint-all
        (DropUsesFragmentParseErrors) and the indexer's DIAG / parse-errors= apply. }
      if (FlowStore <> nil) and SameText(ExtractFileExt(EffPath), '.inc')
         and FlowStore.IncludeIsUsesFragment(TPath.GetFullPath(EffPath)) then
      begin
        var FragKept: TArray<TLintFinding>:= nil;
        for F in Findings do
          if not (MatchText(F.RuleId, ['parser-error', 'syntax-error'])
                  and SameText(TPath.GetFullPath(F.FilePath), TPath.GetFullPath(EffPath))) then FragKept:= FragKept + [F];
        Findings:= FragKept;
      end;
      Findings:= TUnseenText.Keep(FlowStore, Findings);     { 2.16: names in include files and left-out branches }
      Findings:= DropUnitExcludedFindings(Cfg, Findings);   { 1.52 D1 unit-scope rule_overrides }
      { Free cached tree after single-file lint }
      TraceLintChecker('after-checkers');
      DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear;
      EndLintMemory;
      Inc(DirDone);
      if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
      begin
        Writeln(ErrOutput, Format('  [lint] uses clauses read %d time(s)', [InReachUsesReads]));
        PrintQueryRuleTimes;
      end;
      if LintDirMode then
      begin
        DirOut.AddRange(Findings);
        Findings:= nil;
      end;
    end; // for PerFile
    if LintDirMode then
    begin
      Findings:= DirOut.ToArray;
      if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
        Writeln(ErrOutput, Format('  [lint-dir] membership-db-opens %d (files %d)', [MembershipOpenCount - DirOpens0, DirTotal]));
      if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
        Writeln(ErrOutput, Format('  [lint-dir] membership-scans %d (files %d)', [MembershipScanCount - DirScans0, DirTotal]));
    end;
    finally
      EndLintMemory;
      EffPath:= LintRoot;
      DirProbes.Free;
      DirStores.Free;
      DirPending.Free;
      DirOut.Free;
    end;
  end; // if
  { The store-backed quick-fixes -- the six naming rules, doc-drift and
    missing-doc -- all sit behind `if AStore <> nil` in FinalizeAndOutput, and
    this caller used to omit AStore entirely, so it always defaulted to nil.
    Consequence: `lint --file <F> --db <D> --fix` produced NO naming or doc fix
    at all, while `lint-all --db <D> --fix` on the same file, same rule and same
    config produced them. Measured on DataCopy's uFileUtils.pas: 0 of 10
    local-var-casing findings fixable here vs 324 project-wide. That single-file
    command is exactly what the IDE spawns for "Fix it" and "Fix all in this
    file" (DragLint.Plugin.StructureForm), so every store-backed quick-fix was
    dead in the IDE.

    Open the index when --db names one and hand it over. READ-ONLY: a fix run
    must never write to the index, and OpenReadOnlyStore is also the one helper
    that gets the WAL open right. A stale-schema DB (AOk False) degrades to nil
    -- the text-only fixes still apply -- rather than failing the whole run. With
    no --db, Store stays nil and this path is byte-identical to before.

    GATED ON --fix, and that gate is load-bearing, not an optimisation. The store
    is consumed by nothing except the fix block, and OpenReadOnlyStore WRITES TO
    STDOUT when the index schema is behind ("index schema vN < vM: run ..."). On a
    plain `lint --db <older-db> --format sarif` that line lands inside the SARIF
    document and it stops being parseable JSON -- caught by
    the DLTester twin t5bs1 ("sarif parses" / "sarif version
    2.1.0") when this was first written without the gate. }
  { The store was OPENED HERE and USED 425 LINES EARLIER. See OpenLintStore, which
    now runs before the walk. This site is deliberately left as a no-op comment
    rather than deleted, because "why is there no store open in the middle of
    DoLint" is the question a reader will ask at exactly this point. }
  { SAY WHAT THIS VERB CANNOT SEE -- AND SAY IT ACCURATELY.

    The old note claimed "project-wide checks" wholesale, which stopped being
    true in T4: with a store that CONTAINS this file, unused-unit-in-uses,
    unused-public-symbol, circular-uses, class metrics and used-unit-resolvable
    all run here now, scoped to this file. Naming them as missing would be the
    same defect in the opposite direction -- telling the reader to go run
    lint-all for answers they already have.

    A zero that means "I did not look" is indistinguishable from a zero that
    means "nothing is wrong", and this verb is what the IDE plugin calls on
    every buffer, so the note stays. It now names ONLY what is genuinely absent:

    * doc-drift / missing-doc -- computable per file and correct, but rebuilt
      PER DECLARATION at ~16 ms each, so a 53-decl unit costs 0.83 s and a real
      DataCopy unit reached 8.75 s against the plugin's HARD 8 s timeout, whose
      failure branch shows NO diagnostics at all. Opt in with --project-rules.
    * review-marker-unused -- NO LONGER TRUE as of item 1b (2026-09-03). It is
      reported here now: DoLint hands FinalizeAndOutput the scoped scanned set,
      which is the whole of what the rule needed. Kept as a line in this list
      only to say so, because the sentence below is a PRESCRIPTION the reader
      acts on, and this repo has already shipped a runtime string that outlived
      the behaviour it described.
    * cross-file duplicate-code and interface-reference-cycle -- no per-file
      answer can be correct.
    * exception-class enrichment -- a class's message routinely lives in a
      different unit from the bare raise (Linter.pas:174-178).
    * unit-not-in-dpr, unless --project names the project.

    Written to stderr and only in the human path, so JSON consumers and the
    plugin's diagnostic stream are untouched.
    See docs\INBOX-ide-per-unit-view-omits-79pct-of-lint-all.md. }
  var NoIndexNote: string:= ''; { MSG312: said after the findings }
  if (not AArgs.AsJson) and (not AArgs.Quiet) then
  begin
    if FlowIsLibrary then
      Writeln(ErrOutput,
        'drag-lint: note: this file is a platform-library unit, so the project rules ' +
        '(unused-*, circular-uses, ...) did NOT run -- they are questions about its ' +
        'consumers, which the library index does not hold -- and neither did the flow ' +
        'rules (used-before-assignment, ...), whose findings you cannot act on there.')
    else if FlowStoreSeen then
      Writeln(ErrOutput,
        'drag-lint: note: project rules ran for this file. STILL NOT reported here: ' +
        (if LintFileRunsDocRules(AArgs) then '' else 'doc-drift/missing-doc (pass --project-rules), ') +
        'cross-file ' +
        'duplicate-code, interface-reference-cycle, exception-class enrichment, and ' +
        'unit-not-in-dpr without --project.')
    else if (AArgs.ProjectPath <> '') and (AArgs.Path = '') and (AArgs.InFile = '') then
      Writeln(ErrOutput, { 1.44: a project-level run names no file, so "no index covers this file" was a wrong claim about a rule that DID run }
        'drag-lint: note: project-level run (--project, no file): unit-not-in-dpr / unit-not-in-library ' +
        'ran; the per-file store-backed rules need a file argument (and --db).')
    else NoIndexNote:= if AArgs.DbPath = '' then NOTE_WITHOUT_INDEX else Format(NOTE_NOT_IN_INDEX, [AArgs.DbPath]);
    { Both notes are longer than the RTL's 128-byte text buffer, which flushes
      per line only on a console: with stdout and stderr on one pipe the note
      was cut at byte 128 and its tail printed after the findings (Gitea
      drag-lint#6). }
    Flush(ErrOutput);
  end;

  { REPORT THE REAL PATH. Every finding so far names the materialised snapshot,
    which exists only inside this process's temp directory. A consumer -- the
    IDE above all -- maps a diagnostic back to the buffer the user is looking at
    BY PATH, so a snapshot path lands the mark nowhere. Rewriting at this single
    output seam is why no checker had to learn what a stand-in is.

    The guard asserts that NO output line names the snapshot, because a
    half-applied rewrite reads as correct in a spot check and quietly puts marks
    in the wrong file. }
  if StandInLogical <> '' then RenameSkippedFile(EffPath, StandInLogical); { 2.8 }
  if StandInLogical <> '' then
    for var SiI: Integer := 0 to High(Findings) do
    begin
      if SameText(Findings[SiI].FilePath, EffPath) then Findings[SiI].FilePath:= StandInLogical;
      { THE MESSAGE CARRIES PATHS TOO, and rewriting only FilePath is the kind of
        half-fix that reads as correct. duplicate-code says "also at <path>:<line>"
        (CloneChecks.pas:300) and that path is the ANALYSED one, so a stand-in run
        pointed the reader at a temp file that is deleted moments later. It was
        found by the A/B, not by review: the finding COUNTS matched exactly and
        only a byte comparison showed the second path differing. }
      if (Pos(EffPath, Findings[SiI].Message) > 0) then
        Findings[SiI].Message:= StringReplace(Findings[SiI].Message, EffPath, StandInLogical, [rfReplaceAll]);
    end;

  var FormUnit: string:= if StandInLogical = '' then UnitOfFormFile(EffPath) else '';
  if (FormUnit <> '') and AArgs.Fix then
    Writeln(ErrOutput, 'drag-lint: note: the rules of a form run with its unit; to repair their findings: lint ', FormUnit, ' --fix')
  else if FormUnit <> '' then Findings:= Findings + FormFindingsOfUnit(AArgs, EffPath, FormUnit, Findings);

  { See the argument's comment below for why a stand-in run withholds this. }
  var MarkerScanSet: TArray<string>:= ScannedFiles;
  if StandInLogical <> '' then MarkerScanSet:= nil;

  { Here, not in the shared FinalizeAndOutput: --project-rules is a per-file
    `lint` flag, and lint-all / lint-project / check-ast reach that routine too
    (run_flag_verb_map caught the note pointing them at a flag they lack). }
  if AArgs.Fix and AArgs.Apply and (not LintFileRunsDocRules(AArgs)) then
    Writeln(ErrOutput, 'drag-lint: note: --fix --apply without --project-rules: doc-drift/missing-doc findings are not produced, so no doc fixes are applied.');
  { 2.9 DOCEX29: named here it would answer 0 findings, and that is not "every example compiles" }
  if SameText(AArgs.Rule, RULE_DOC_EXAMPLE) then
    EmitStatusLine(AArgs, 'drag-lint: note: ' + RULE_DOC_EXAMPLE + ' runs in lint-all only; for one unit use document --check-examples --unit <file.pas>.');
  { v1511 R10: a one-file --fix was silent that some rules are judged only by lint-all, so
    neither their findings nor a review-marker-unused on a dl:ok naming them is fixed by
    this run. Same list the marker judgement withholds (LintUnjudgedMarkerRules). }
  if AArgs.Fix and not AArgs.Quiet then
  begin
    var LintAllOnly: TArray<string>:= LintUnjudgedMarkerRules(AArgs, FlowStoreSeen and (not FlowIsLibrary));
    if Length(LintAllOnly) > 0 then
      Writeln(ErrOutput, LintAllOnlyNote(LintAllOnly));
  end;

  Result:= FinalizeAndOutput(
    AArgs, Findings, DefDisabled,
    FindingsTextEmitter(AArgs),
    { Item 1b: the scanned set makes review-marker-unused and
      review-marker-malformed reachable from `lint` at all. Both were structurally
      impossible here -- this argument was nil -- so a file could carry a marker
      that suppresses nothing, or a marker whose rule id is a typo, and the
      per-file verb reported neither. See docs\INBOX-lint-verb-cannot-report-unused-markers.md.

      >>> WITHHELD FOR A STAND-IN RUN, DELIBERATELY, AND THIS IS NOT TIMIDITY.
      When StandInLogical <> '' the analysed path is a materialised snapshot in
      this process's temp directory, and the loop above has ALREADY rewritten
      every finding's path back to the buffer the user is looking at. Marker
      findings are created INSIDE FinalizeAndOutput, after that rewrite, so they
      would carry the snapshot path -- and a consumer maps a diagnostic to a
      buffer BY PATH. The IDE would put marks in a file that is deleted moments
      later. That is the precise failure the rewrite loop's own comment warns
      about, and it is worse than the gap this closes, so the stand-in path
      keeps the documented degraded behaviour until the rewrite and the marker
      scan are ordered properly. }
    Store, MarkerScanSet, '', WalkSkipped, LintUnjudgedMarkerRules(AArgs, FlowStoreSeen and (not FlowIsLibrary))
  );
  if NoIndexNote <> '' then
  begin
    Flush(Output); { one pipe for both: the findings first }
    Writeln(ErrOutput, NoIndexNote);
    Flush(ErrOutput);
  end;
  TraceLintChecker('end');
end; // function

function DoUnwith(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@3c6d -- REVIEWED 2026-11-24 INT-W2: one guard per refused flag combination, in the order --help names them; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
begin
  if (if AArgs.PreviewJson then AArgs.Apply or AArgs.Plan else AArgs.Apply = AArgs.Plan) then { 2.1 F01: or --preview-json alone }
  begin
    Writeln(ErrOutput, 'ERROR: unwith needs exactly one of --plan, --apply and --preview-json');
    Exit(2);
  end;
  if AArgs.Apply and (AArgs.ProjectPath = '') then
  begin
    Writeln(ErrOutput, 'ERROR: unwith --apply needs --project <X.dproj>: the compile gate builds it');
    Exit(2);
  end;
  if (AArgs.RefLine > 0) and (AArgs.InFile = '') then
  begin
    Writeln(ErrOutput, 'ERROR: unwith --line needs --in');
    Exit(2);
  end;
  if AArgs.PreviewJson and (AArgs.ProjectPath = '') then { 2.1 F01B: apply_cmd must be an --apply that can run }
    Exit(EmitNoProjectPreview('unwith', if AArgs.InFile = '' then '(project)' else AArgs.InFile));
  if NoDbResolved(AArgs.DbPath, 'unwith') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln(ErrOutput, 'ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  var RoOk: Boolean;
  var Store: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'unwith', AArgs.DbPath) then Exit(2);
  var LibPath:= '';
  if Length(AArgs.LibraryDbs) > 0 then
  begin
    if not SameText(AArgs.LibraryDbs[0], 'none') then LibPath:= AArgs.LibraryDbs[0];
  end
  else
  begin
    var Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    var LibDbs:= LibrarySectionDbs(Manifest);
    var LibRes:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      var LibPlatform: string:= if AArgs.CheckPlatform <> '' then AArgs.CheckPlatform else 'win64';
      ChooseLibrarySections(Manifest, AArgs, LibPlatform);
      for var D in TDbSelect.Resolve(Manifest, LibPlatform, LibRes, True) do
        if (LibPath = '') and IsLibrarySectionDb(LibDbs, D) and TFile.Exists(D) then LibPath:= D;
    finally
      LibRes.Free;
    end;
  end;
  var Lib: ISymbolStore:= nil;
  if LibPath <> '' then
  begin
    var LibOk: Boolean;
    Lib:= OpenReadOnlyStore(LibPath, LibOk);
    if not LibOk then Lib:= nil;
  end;
  TAstParseCache.SetPreprocess(not AArgs.NoPreprocess, ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  InstallFileProfileResolver(AArgs, [AArgs.DbPath], ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  if AArgs.CycleRsVars <> '' then GRsVars:= ExpandFileName(AArgs.CycleRsVars);
  var Secs:= StrToIntDef(AArgs.CycleBuildTimeout, 0);
  if Secs > 0 then GBuildTimeoutMs:= Cardinal(Secs) * MSecsPerSec;
  var Opts: TUnwithRunOptions:= Default(TUnwithRunOptions);
  Opts.InFile:= AArgs.InFile;
  Opts.Line:= AArgs.RefLine;
  Opts.Apply:= AArgs.Apply;
  Opts.Project:= AArgs.ProjectPath;
  Opts.Platform:= AArgs.CheckPlatform;
  Opts.Db:= AArgs.DbPath;
  Opts.NoBackup:= AArgs.NoBackup;
  Opts.PreviewJson:= AArgs.PreviewJson; { 2.1 F01 }
  Opts.Json:= AArgs.AsJson or SameText(AArgs.Format, 'json') or AArgs.PreviewJson;
  Opts.ExcludeUnder:= AArgs.ExcludeUnder;
  { 1.62 OWED-FIX: an --apply run listens on the stand-down channel: `drag-lint shutdown --db` kills the gate's build
    and rolls the rewrite back (exit 1), as extract-method (B21) and lint --fix (GATE 1.61). }
  if Opts.Apply then OpenGateStandDown('unwith', AArgs.DbPath);
  try
    Result:= RunUnwith(Opts, Store, Lib);
  finally
    CloseGateStandDown;
  end;
end;

const
  { B19 (1.52 BK-XPROJ): appended to a project-composition finding kept outside the roots. }
  OUTSIDE_ROOTS_NOTE = 'outside the project roots; kept because the finding is about the project''s composition';

/// <summary>B19 (1.52 BK-XPROJ): True for the rules whose finding is about the PROJECT's
/// composition -- what it lists, needs or cannot resolve -- rather than about the code of
/// the unit it is anchored on.</summary>
/// <param name="ARuleId">A finding's rule id; case-insensitive.</param>
/// <returns>True for unit-not-in-dpr, unit-used-by-no-unit, ancestor-not-in-project,
/// used-unit-not-resolvable, unit-not-in-library and dependent-project-not-recompiled.</returns>
/// <remarks>lint-all --project keeps such a finding when its unit is in the project's
/// closure but outside the project roots; every other rule stays scoped to the roots.</remarks>
function IsProjectCompositionRule(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, ['unit-not-in-dpr', 'unit-used-by-no-unit', 'ancestor-not-in-project',
    'used-unit-not-resolvable', 'unit-not-in-library', 'dependent-project-not-recompiled']);
end;

{ Canonical comparison form for a scope-set path: absolute, all-backslash,
  lower-cased. Delphi paths are case-insensitive and the index stores them with
  backslashes, so anything else produces false misses. }
function ScopeKey(const APath: string): string;
begin
  Result:= APath;
  try Result:= TPath.GetFullPath(Result); except { unparseable: compare as given } end;
  Result:= LowerCase(StringReplace(Result, '/', '\', [rfReplaceAll]));
end;

/// <summary>True: a program that has no unit of its own, only its program file.</summary>
/// <param name="AProject">A .dpr, or a .dproj with the .dpr of the same name beside it.</param>
/// <returns>False when the program file is not there, or when it or the .dproj names a unit file: that file was not found, and
/// the project cannot be judged.</returns>
function IsProgramWithoutUnits(const AProject: string): Boolean;
const
  NAMES_A_UNIT = '(?i)\bin\s*''[^'']+\.pas''|Include="[^"]+\.pas"';
begin
  var Main: string:= TPath.ChangeExtension(AProject, '.dpr');
  if not (TFile.Exists(AProject) and TFile.Exists(Main)) then Exit(False);
  Result:= not TRegEx.IsMatch(TSourceFile.ReadAllText(Main) + TSourceFile.ReadAllText(AProject), NAMES_A_UNIT);
end;

/// <summary>The set of source files a `--project &lt;file&gt;` lint run is scoped
/// to: the project's compile closure, plus each closure unit's sibling .dfm.</summary>
/// <param name="AArgs">Parsed args; ProjectPath, ExcludeGlobs, NoPreprocess and
/// CheckPlatform are read (the same inputs `selftest closure` uses).</param>
/// <returns>A dictionary keyed by ScopeKey, owned by the CALLER; nil when the
/// project resolves to no files at all.</returns>
/// <remarks>The .dfm sibling is included deliberately: TClosureResolver yields
/// .pas/.inc only, so scoping strictly to it would silently drop every form's
/// DFM findings from a project run. Membership is a whitelist -- a file the
/// closure cannot see is out of scope, which is the entire point.
/// The closure is preprocessed against the .dproj's ACTIVE build (its Config /
/// Platform markers; --platform wins), the same build InstallFileProfileResolver
/// gives the run's DEFINES (C10, owner D5), so a unit used only under an {$IFDEF}
/// of the active config is in scope and one used only under an inactive config is
/// not. A .dpr has the platform built-ins and the defines of its .cfg / .dof (2.12). Guard:
/// DLTester DLT.T4e4.LintProjectScopeActiveConfigGuard.</remarks>
function BuildProjectFileScope(const AArgs: TArgs): TDictionary<string, Boolean>;
var
  Resolver    : TClosureResolver                          ;
  ProjResolver: DRagLint.Project.Resolver.TProjectResolver;
  LibRoots    : TArray<string>                            ;
  CR          : TClosureResult                            ;
  F           : string                                    ;
  Dfm         : string                                    ;
begin
  Result:= nil;
  { MEMBERSHIP roots, no tail: this scope answers "what is this project's own code"
    for lint-all and for unit-not-in-dpr's third direction. A unit `index` added
    from the library path (GH #13) is neither to lint nor to list in the .dpr. }
  ProjResolver:= ResolveTargetStudio(AArgs.ProjectPath).OpenResolver;
  try
    LibRoots:= ProjResolver.MembershipLibraryRoots;
  finally
    ProjResolver.Free;
  end;
  Resolver:= TClosureResolver.Create(LibRoots);
  try
    var Dproj: string:= '';
    if SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') then Dproj:= AArgs.ProjectPath;
    var ScopeProfile: TDefineProfile:= ResolveIndexProfile('', AArgs.CheckPlatform, '');
    if (Dproj <> '') and TFile.Exists(Dproj) then
      ScopeProfile:= ResolveActiveBuild(Dproj, AArgs.CheckPlatform, AArgs.BuildConfig, True).Profile;
    ScopeProfile.Defines:= ScopeProfile.Defines + LegacyProjectDefines(AArgs.ProjectPath); { nil for a .dproj }
    Resolver.SetPreprocess(not AArgs.NoPreprocess, ScopeProfile);
    { An unreadable/absent project file must surface as "no scope" -- which the
      caller turns into a usage error -- not as an unhandled exception. }
    CR:= Default(TClosureResult);
    try CR:= Resolver.Resolve(AArgs.ProjectPath, AArgs.ExcludeGlobs); except CR:= Default(TClosureResult); end;  // dl:ok bare-except@a2eb -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
  finally
    Resolver.Free;
  end;
  if (Length(CR.Files) = 0) and not IsProgramWithoutUnits(AArgs.ProjectPath) then Exit;

  Result:= TDictionary<string, Boolean>.Create;
  for F in CR.Files do
  begin
    Result.AddOrSetValue(ScopeKey(F), True);
    if SameText(ExtractFileExt(F), '.pas') then
    begin
      Dfm:= ChangeFileExt(F, '.dfm');
      if TFile.Exists(Dfm) then Result.AddOrSetValue(ScopeKey(Dfm), True);
    end;
  end;
  { The project file itself AND its sibling program file. The closure drops the
    .dpr by design (see run_index_project_scope.ps1), but EVERY unit-not-in-dpr
    finding is anchored to one or the other -- TProjectChecks.CheckUnitsInDpr
    attaches to ProgramPath or the .dproj, never to the offending unit -- so
    without these the one rule that --project explicitly enables would be
    filtered out of its own project's run. }
  Result.AddOrSetValue(ScopeKey(AArgs.ProjectPath), True);
  if SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') then
    for var Sib: string in ['.dpr', '.dpk'] do
    begin
      Dfm:= ChangeFileExt(AArgs.ProjectPath, Sib);
      if TFile.Exists(Dfm) then Result.AddOrSetValue(ScopeKey(Dfm), True);
    end;
end;

{ The .dproj ifdef-undefined-symbol reads its DCC_Defines from, or '' when the
  run has no project -- and '' is the rule's OFF switch, because without the
  build's defines every project define would read as undefined.

  Precedence: --project (a .dpr/.dpk is mapped to its sibling .dproj); else the
  manifest section that owns the --db; else the _D-RAG convention, where
  <dir>\_D-RAG\<base>.sqlite belongs to <dir>\<base>.dproj; else (1.67
  TAILS167-LINT) the project the index recorded about itself -- what a COPY of an
  index, in no manifest and in no _D-RAG, still knows (SchemaRules.
  IndexRecordedProject). An explicit --project that does not exist resolves to ''.
  There is NO default database, so a bare `lint <file>` never reaches a project here. }
function IfdefProjectFile(const AArgs: TArgs; const ADbPath: string): string;
var
  AnchorDir: string;
begin
  Result:= AArgs.ProjectPath;
  if (Result = '') and (ADbPath <> '') then
  begin
    Result:= ManifestProjectFileForDb(ADbPath);
    if Result = '' then
    begin
      AnchorDir:= AnchorDirForDb(ADbPath);
      if AnchorDir <> '' then
        Result:= TPath.Combine(AnchorDir, ChangeFileExt(ExtractFileName(ADbPath), '.dproj'));
    end;
  end;
  if Result <> '' then
  begin
    if not SameText(ExtractFileExt(Result), '.dproj') then Result:= ChangeFileExt(Result, '.dproj');
    Result:= if TFile.Exists(Result) then ExpandFileName(Result) else '';
  end;
  if (Result = '') and (AArgs.ProjectPath = '') and (ADbPath <> '') then
    Result:= IndexRecordedProject(ADbPath);
end;

type
  { 1.67 TAILS167-LINT T1: the project-dependent rules a lint-all run wanted but could not run. }
  TProjectRulesNotRun = record
    Ids   : TArray<string>; { the rules, catalog order }
    Reason: string;         { why, one clause }
    Asked : Boolean;        { one of them was named by --rule, or is an OFF rule the config opts in }
  end;

{ The project-dependent rules (ifdef-undefined-symbol, platform-divergent-define, and the field repository's
  repo-* / schema-* / lookup-* rules) this run wanted but cannot run, so that lint-all SAYS so instead of
  reporting nothing for them: a copy of an index used to drop them silently (MEASURE-ON 1.67: 228 findings that
  only --project showed). AProject is IfdefProjectFile's answer. '' -> every wanted one is listed. A project
  without a readable field repository -> only the repository rules that were ASKED for: a default-ON schema rule on
  a project that simply has no repository is not news on every run. "Wanted" is the run's own filter: the --rule
  list when there is one, else the config over the catalog default. }
function ProjectRulesNotRun(const AArgs: TArgs; const ACfg: TLintConfig; const AProject: string): TProjectRulesNotRun;
const
  REPO_RULE_PREFIXES: array[0..2] of string = ('repo-', 'schema-', 'lookup-');
  FIELD_REPO_CATEGORY = 'field-repo';
begin
  Result:= Default(TProjectRulesNotRun);
  var Listed: TArray<string>:= nil;
  var Asked: string:= if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule;
  for var Id: string in Asked.Split([','], TStringSplitOptions.ExcludeEmpty) do
    Listed:= Listed + [Trim(Id)];
  var RepoFile: string:= if AProject = '' then '' else LocateFieldRepository(AProject, AArgs.RepoPath);
  var NoRepo: Boolean:= (AProject <> '') and ((RepoFile = '') or not TFile.Exists(RepoFile));
  Result.Reason:= if (AProject = '') and (AArgs.ProjectPath <> '') then
      ExtractFileName(AArgs.ProjectPath) + ' has no .dproj beside it, and these rules read the project settings there'
    else if AProject = '' then
      'no project resolves for this index (no --project, no manifest section, not in a _D-RAG folder, no program ' +
      'file recorded); pass --project <file.dproj>'
    else Format('no field repository is readable for the project %s', [ExtractFileName(AProject)]);
  for var Info: TRuleInfo in TRuleCatalog.BuiltinRegistry do
  begin
    var IsRepo: Boolean:= SameText(Info.Category, FIELD_REPO_CATEGORY);
    for var Prefix: string in REPO_RULE_PREFIXES do
      if StartsText(Prefix, Info.Id) then IsRepo:= True;
    if not (IsRepo or MatchText(Info.Id, [IFDEF_UNDEFINED_RULE_ID, PLATFORM_DIVERGENT_RULE_ID])) then Continue;
    var Wanted: Boolean:= if Listed <> nil then MatchText(Info.Id, Listed) else ACfg.ShouldKeep(Info.Id, not Info.DefaultEnabled);
    var Explicit: Boolean:= Wanted and ((Listed <> nil) or not Info.DefaultEnabled);
    if Wanted and ((AProject = '') or (IsRepo and NoRepo and Explicit)) then
    begin
      Result.Ids:= Result.Ids + [Info.Id];
      Result.Asked:= Result.Asked or Explicit;
    end;
  end;
end;

{ 2.8 PREC28-B: the library used-unit-not-resolvable asks: --library-db or the manifest's, else the last of several --db
  (lsp hands its child the active project and the library that way). '' = none, and the rule judges nothing. }
function UsedUnitLibraryDb(const AArgs: TArgs): string;
begin
  Result:= LintLibraryDb(AArgs);
  if (Result = '') and (Length(AArgs.DbPaths) > 1) then Result:= AArgs.DbPaths[High(AArgs.DbPaths)];
end;

const
  { 1.70 LIBWARN: the project rules whose collector TProjectLintRules.Run hands the platform LIBRARY store
    (DRagLint.Lint.ProjectRules.pas). Read from the code, not from memory; pinned by DLT.V170libwarn.
    GATED: the collector exits at once on a nil library -- without one the rule does not run at all. }
  LIBRARY_GATED_RULES: array[0..2] of string = ('ancestor-not-in-project', 'opaque-to-analysis',
    'used-unit-not-resolvable'); { 2.8: without a library every RTL unit was reported, 2220 rows on one project }
  { FED: the collector runs without the library, but every subject only the library can classify (a form that
    descends from TdxRibbonForm, a library ancestor's member, a library global) is unknown to it, so its 0 is not
    "none found": datamodule-form-global gave 0 for 75 on a Loader2025 copy (lane DMGLOBAL). }
  LIBRARY_FED_RULES: array[0..39] of string = (
    'global-only-uses-edge', 'dfm-property-not-declared', 'dfm-invalid-property-value', 'dfm-class-not-component', 'read-never-assigned', 'heavy-initialization',
    'global-set-in-initialization-never-freed', 'datamodule-form-global', 'parameter-type-too-wide',
    'is-always-true', 'is-never-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted',
    'argument-narrows', 'redundant-cast', 'unsafe-typecast-without-is', 'ui-access-in-thread-typed', 'quit-from-thread',
    'rtti-unavailable', 'virtual-never-overridden', 'duplicate-global-decl', 'dfm-event-handler-missing',
    'field-written-never-read', 'reset-misses-field', 'override-changes-default-param',  { 2.7 NEWRULE27-A }
    { measured, not read: an A/B lint-all of a Loader2025 copy with and without the D13 library moved these too
      (their library reads sit in the per-file checks and TProjectChecks, which get LibDb): }
    'unused-unit-in-uses', 'unit-missing-from-uses', 'dataset-open-without-close',
    'explicit-default-property-reference', 'taint-path-traversal',
    { 2.10, measured the same way on five code bases }
    'object-leak', 'maybe-object-leak', 'with-hides-outer-symbol', 'with-takes-newer-member', 'noreturn-contract', 'hides-ancestor-virtual', 'control-fixed-bounds',
    'component-missing-free-notification', 'override-only-inherited');

type
  /// <summary>1.70 LIBWARN: the library-dependent rules a lint-all run wanted while no platform library was
  /// attached.</summary>
  TLibraryRulesNotRun = record
    /// <summary>Rules that do not run at all without a library (LIBRARY_GATED_RULES), catalog order.</summary>
    NotRun: TArray<string>;
    /// <summary>Rules that ran blind to every type only the library knows (LIBRARY_FED_RULES): findings missing (a
    /// 0 is not "none found") or false (used-unit-not-resolvable), catalog order.</summary>
    Degraded: TArray<string>;
    /// <summary>True when the run has a library, or wanted none of these rules: nothing to say.</summary>
    /// <returns>True when both lists are empty.</returns>
    function IsEmpty: Boolean;
    /// <summary>The report line (and the JSON row's message), e.g. 'lint-all: note: no platform library: 1 rule(s) NOT RUN: a; 2 rule(s)
    /// DEGRADED (a type only the library knows is unknown: findings missing or false): b, c -- pass --library-db &lt;lib.sqlite&gt;'.</summary>
    /// <returns>'' when IsEmpty.</returns>
    function NoteLine: string;
    /// <summary>The summary-line suffix ' -- no platform library: N rule(s) not run, M degraded (named in the report)'; '' when IsEmpty.</summary>
    /// <returns>The suffix.</returns>
    function SummarySuffix: string;
    /// <summary>The --json note row: rule 'library-rules-not-run', severity info, reason 'no-platform-library', and
    /// "rules": {"&lt;id&gt;": "not-run" | "degraded"}. The caller owns the object.</summary>
    /// <returns>The row; nil when IsEmpty.</returns>
    function JsonRow: TJSONObject;
  end;

{ The members every run-level --json note row starts with: a finding row's shape, no file and no position, plus the reason. }
procedure AddNoteRowPairs(const ARow: TJSONObject; const ARule, AMessage, AReason: string);
begin
  ARow.AddPair('rule', ARule);
  ARow.AddPair('severity', 'info');
  ARow.AddPair('file_path', '');
  for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do
    ARow.AddPair(Key, TJSONNumber.Create(0));
  ARow.AddPair('message', AMessage);
  ARow.AddPair('reason', AReason);
end;

function TLibraryRulesNotRun.IsEmpty: Boolean;
begin
  Result:= (Length(NotRun) = 0) and (Length(Degraded) = 0);
end;

function TLibraryRulesNotRun.NoteLine: string;
begin
  if IsEmpty then Exit('');
  Result:= 'lint-all: note: no platform library';
  if Length(NotRun) > 0 then
    Result:= Result + Format(': %d rule(s) NOT RUN: %s', [Length(NotRun), string.Join(', ', NotRun)]);
  if Length(Degraded) > 0 then
    Result:= Result + Format('%s %d rule(s) DEGRADED (a type only the library knows is unknown: findings missing or false): %s',
      [(if Length(NotRun) > 0 then ';' else ':'), Length(Degraded), string.Join(', ', Degraded)]);
  Result:= Result + ' -- pass --library-db <lib.sqlite>';
end;

function TLibraryRulesNotRun.SummarySuffix: string;
begin
  Result:= if IsEmpty then '' else Format(' -- no platform library: %d rule(s) not run, %d degraded (named in the report)', [Length(NotRun), Length(Degraded)]);
end;

function TLibraryRulesNotRun.JsonRow: TJSONObject;
begin
  if IsEmpty then Exit(nil);
  Result:= TJSONObject.Create;
  AddNoteRowPairs(Result, LIBRARY_RULES_ROW, NoteLine, 'no-platform-library');
  var Rules: TJSONObject:= TJSONObject.Create;
  for var Id: string in NotRun do Rules.AddPair(Id, 'not-run');
  for var Id: string in Degraded do Rules.AddPair(Id, 'degraded');
  Result.AddPair('rules', Rules);
end;

{ The ids --rules / --rule narrows the run to; nil = not narrowed. }
function AskedRuleIds(const AArgs: TArgs): TArray<string>;
begin
  Result:= nil;
  var Asked: string:= if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule;
  for var Id: string in Asked.Split([','], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + [Trim(Id)];
end;

/// <summary>2.5 DPRLESSRULES25: whether an index holds a program file (.dpr), the root the PROGRAM_FILE_RULES start at.</summary>
/// <param name="AStore">The scanned index; nil has none.</param>
/// <returns>True when a .dpr is among the indexed files.</returns>
function StoreHasProgramFile(const AStore: ISymbolStore): Boolean;
begin
  Result:= False;
  if not Assigned(AStore) then Exit;
  for var Fid: Int64 in AStore.GetAllFileIds do
    if SameText(ExtractFileExt(AStore.GetFilePath(Fid)), '.dpr') then Exit(True);
end;

type
  /// <summary>2.5 DPRLESSRULES25: the program-file rules a lint-all run wanted over an index that holds no .dpr.</summary>
  TProgramFileRulesNotRun = record
    /// <summary>The wanted rules of PROGRAM_FILE_RULES, catalog order.</summary>
    Ids: TArray<string>;
    /// <summary>The note, e.g. 'lint-all: note: no program file (.dpr) in this index: 1 rule(s) NOT RUN: unit-used-by-no-unit -- ...'.</summary>
    /// <returns>'' when Ids is empty.</returns>
    function NoteLine: string;
    /// <summary>The --json note row: rule 'program-file-rules-not-run', severity info, reason 'no-program-file',
    /// "rules": {"&lt;id&gt;": "not-run"}. The caller owns the object.</summary>
    /// <returns>The row; nil when Ids is empty.</returns>
    function JsonRow: TJSONObject;
  end;

function TProgramFileRulesNotRun.NoteLine: string;
begin
  if Length(Ids) = 0 then Exit('');
  Result:= Format('lint-all: note: no program file (.dpr) in this index: %d rule(s) NOT RUN: %s -- they grade the units a program file lists; ' +
    'index with --project <App.dproj> (or add the .dpr) to run them', [Length(Ids), string.Join(', ', Ids)]);
end;

function TProgramFileRulesNotRun.JsonRow: TJSONObject;
begin
  if Length(Ids) = 0 then Exit(nil);
  Result:= TJSONObject.Create;
  AddNoteRowPairs(Result, PROGRAM_FILE_RULES_ROW, NoteLine, 'no-program-file');
  var Rules: TJSONObject:= TJSONObject.Create;
  for var Id: string in Ids do Rules.AddPair(Id, 'not-run');
  Result.AddPair('rules', Rules);
end;

{ 2.9 --timings: the times as a notice row; nil without the flag. The time of writing the report is not in it: the row is
  part of the report. The table on stderr has it. }
function TimingsRow(const ATimer: ILintPhaseTimer): TJSONObject;
begin
  var Times: TJSONObject:= ATimer.ToJson;
  if Times = nil then Exit(nil);
  Result:= TJSONObject.Create;
  AddNoteRowPairs(Result, NOTICE_LINT_TIMINGS, 'where the time of this run went', 'timings-asked');
  Result.AddPair('timings', Times);
end;

/// <summary>2.5 DPRLESSRULES25: the program-file rules this lint-all run wants over an index with no .dpr.</summary>
/// <param name="AArgs">The run's arguments: --rule / --rules narrow "wanted" as in LibraryRulesNotRun.</param>
/// <param name="ACfg">The run's lint config (enable / disable over the catalog default).</param>
/// <param name="AStore">The scanned index.</param>
/// <returns>Empty Ids when the index holds a .dpr; else the wanted rules of PROGRAM_FILE_RULES.</returns>
function ProgramFileRulesNotRun(const AArgs: TArgs; const ACfg: TLintConfig; const AStore: ISymbolStore): TProgramFileRulesNotRun;
begin
  Result:= Default(TProgramFileRulesNotRun);
  if StoreHasProgramFile(AStore) then Exit;
  var Listed: TArray<string>:= AskedRuleIds(AArgs);
  for var Info: TRuleInfo in TRuleCatalog.BuiltinRegistry do
  begin
    if not MatchText(Info.Id, PROGRAM_FILE_RULES) then Continue;
    var Wanted: Boolean:= if Assigned(Listed) then MatchText(Info.Id, Listed) else ACfg.ShouldKeep(Info.Id, not Info.DefaultEnabled);
    if Wanted then Result.Ids:= Result.Ids + [Info.Id];
  end;
end;
/// <summary>1.70 LIBWARN: the library-dependent rules this lint-all run wants while it has no platform library.</summary>
/// <param name="AArgs">The run's arguments: --rule / --rules narrow "wanted" as in ProjectRulesNotRun.</param>
/// <param name="ACfg">The run's lint config (enable / disable over the catalog default).</param>
/// <param name="ALibDb">The library DB the run opens; '' = none.</param>
/// <returns>Empty lists when ALibDb is set; else the wanted rules of LIBRARY_GATED_RULES and LIBRARY_FED_RULES.</returns>
/// <remarks>Said for --library-db none too: the caller chose it, the rules still did not run.</remarks>
function LibraryRulesNotRun(const AArgs: TArgs; const ACfg: TLintConfig; const ALibDb: string): TLibraryRulesNotRun;
begin
  Result:= Default(TLibraryRulesNotRun);
  if ALibDb <> '' then Exit;
  var Listed: TArray<string>:= AskedRuleIds(AArgs);
  for var Info: TRuleInfo in TRuleCatalog.BuiltinRegistry do
  begin
    var Gated: Boolean:= MatchText(Info.Id, LIBRARY_GATED_RULES);
    if not (Gated or MatchText(Info.Id, LIBRARY_FED_RULES)) then Continue;
    var Wanted: Boolean:= if Listed <> nil then MatchText(Info.Id, Listed) else ACfg.ShouldKeep(Info.Id, not Info.DefaultEnabled);
    if not Wanted then Continue;
    if Gated then Result.NotRun:= Result.NotRun + [Info.Id] else Result.Degraded:= Result.Degraded + [Info.Id];
  end;
end;

const
  { The --json note row for checks withheld on shared units: a note, not a finding (as LIBRARY_RULES_ROW). }
  SHARED_WITHHELD_ROW = 'shared-unit-checks-withheld';

type
  /// <summary>1.71 DOCFIX: the checks a lint-all run withheld because another project that lists the unit has no
  /// current index (DRagLint.Lint.SharedScope svUndecided), counted per project.</summary>
  TSharedChecksWithheld = record
    /// <summary>The rules with at least one withheld check, sorted.</summary>
    Rules: TArray<string>;
    /// <summary>The projects whose index is missing or not fresh (lower case, sorted), each with its withheld checks.</summary>
    Projects: TArray<TPair<string, Integer>>;
    /// <summary>All withheld checks.</summary>
    Total: Integer;
    /// <summary>The report line (and the JSON row's message): the count, the rules, each project with its count, the remedy.</summary>
    /// <returns>'' when nothing was withheld.</returns>
    function NoteLine: string;
    /// <summary>The summary-line suffix ' -- N check(s) on shared units withheld (named in the report)'; '' when none.</summary>
    /// <returns>The suffix.</returns>
    function SummarySuffix: string;
    /// <summary>The --json note row: rule 'shared-unit-checks-withheld', severity info, reason 'sibling-index-not-current',
    /// "rules": {"&lt;id&gt;": "withheld"} and "projects": {"&lt;name&gt;": count}. The caller owns the object.</summary>
    /// <returns>The row; nil when nothing was withheld.</returns>
    function JsonRow: TJSONObject;
  end;

/// <summary>The declared projects that --config hides: that file replaces the workspace file, and it declares none.</summary>
/// <param name="AArgs">Parsed args (WorkspaceConfig, SharedDbs, DbPath).</param>
/// <returns>Their names, sorted, without the linted project; nil without --config, with --shared-db, and when the linted
/// index is not one the workspace file declares.</returns>
function ProjectsHiddenByConfig(const AArgs: TArgs): TArray<string>;
var
  Plain: TArgs;
begin
  Result:= nil;
  if (AArgs.WorkspaceConfig = '') or (AArgs.SharedDbs <> nil) then Exit;
  var Named: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    LoadManifestNameToDb(AArgs, Named);
    if Named.Count > 0 then Exit;
    Plain:= AArgs;
    Plain.WorkspaceConfig:= '';
    LoadManifestNameToDb(Plain, Named);
    if not PrimaryDbRegistered(AArgs, Named) then Exit;
    for var P: TPair<string, string> in Named do
      if not SameText(ExpandFileName(P.Value), ExpandFileName(AArgs.DbPath)) then Result:= Result + [P.Key];
    TArray.Sort<string>(Result);
  finally
    Named.Free;
  end;
end;

/// <summary>2.9 W3-6: the notice row on the indexes of other projects: "used" names each one that was asked, its file and
/// the checks that report nothing because that project uses the symbol; "left_out" each one that could not be opened
/// (not-opened) or is missing or older than its sources (not-current).</summary>
/// <param name="AArgs">Parsed args (--shared-db none).</param>
/// <param name="ANotes">The lines stderr got; they are the row's message.</param>
/// <param name="AWithheld">The withheld checks, which name the projects that are not current.</param>
/// <param name="AHidden">ProjectsHiddenByConfig: left out as not-declared.</param>
/// <returns>The row, owned by the caller; nil when no other project was concerned.</returns>
function OtherIndexesRow(const AArgs: TArgs; const ANotes: TArray<string>; const AWithheld: TSharedChecksWithheld;
  const AHidden: TArray<string>): TJSONObject;
var
  Item: TJSONObject;
begin
  var Used: TJSONArray:= TJSONArray.Create;
  var LeftOut: TJSONArray:= TJSONArray.Create;
  var Shut: TArray<string>:= nil;
  for var Use: TOtherIndexUse in OtherIndexUses do
  begin
    if Use.Opened and not Use.Asked then Continue; { it does not list the unit, or it is among AWithheld }
    Item:= TJSONObject.Create;
    Item.AddPair('name', Use.Name);
    if Use.Opened then
    begin
      Item.AddPair('db', Use.Db);
      Item.AddPair('used_there', TJSONNumber.Create(Use.UsedThere));
      Used.AddElement(Item);
      Continue;
    end;
    Item.AddPair('reason', 'not-opened');
    Item.AddPair('db', Use.Db);
    LeftOut.AddElement(Item);
    Shut:= Shut + [Use.Name];
  end;
  for var P: TPair<string, Integer> in AWithheld.Projects do
  begin
    if MatchText(P.Key, Shut) then Continue;
    Item:= TJSONObject.Create;
    Item.AddPair('name', P.Key);
    Item.AddPair('reason', 'not-current');
    Item.AddPair('checks_withheld', TJSONNumber.Create(P.Value));
    LeftOut.AddElement(Item);
  end;
  for var Hidden: string in AHidden do
  begin
    Item:= TJSONObject.Create;
    Item.AddPair('name', Hidden);
    Item.AddPair('reason', 'not-declared');
    LeftOut.AddElement(Item);
  end;
  if (Used.Count = 0) and (LeftOut.Count = 0) and not AsksNoOtherProject(AArgs) then
  begin
    Used.Free;
    LeftOut.Free;
    Exit(nil);
  end;
  Result:= TJSONObject.Create;
  AddNoteRowPairs(Result, NOTICE_OTHER_INDEXES, (if ANotes = nil then AWithheld.NoteLine else string.Join(' ', ANotes)), 'shared-units');
  Result.AddPair('used', Used);
  Result.AddPair('left_out', LeftOut);
end;

function TSharedChecksWithheld.NoteLine: string;
begin
  if Total = 0 then Exit('');
  var Named: TArray<string>:= nil;
  for var P: TPair<string, Integer> in Projects do
    Named:= Named + [Format('%s (%d)', [P.Key, P.Value])];
  Result:= Format('lint-all: note: %d check(s) on shared units withheld (%s): the index of another project that lists the unit is missing '
    + 'or not fresh: %s -- reindex the named project(s), then lint again', [Total, string.Join(', ', Rules), string.Join(', ', Named)]);
end;

function TSharedChecksWithheld.SummarySuffix: string;
begin
  Result:= if Total = 0 then '' else Format(' -- %d check(s) on shared units withheld (named in the report)', [Total]);
end;

function TSharedChecksWithheld.JsonRow: TJSONObject;
begin
  if Total = 0 then Exit(nil);
  Result:= TJSONObject.Create;
  AddNoteRowPairs(Result, SHARED_WITHHELD_ROW, NoteLine, 'sibling-index-not-current');
  var RuleMap: TJSONObject:= TJSONObject.Create;
  for var Id: string in Rules do RuleMap.AddPair(Id, 'withheld');
  Result.AddPair('rules', RuleMap);
  var ProjectMap: TJSONObject:= TJSONObject.Create;
  for var P: TPair<string, Integer> in Projects do ProjectMap.AddPair(P.Key, TJSONNumber.Create(P.Value));
  Result.AddPair('projects', ProjectMap);
end;

/// <summary>1.71 DOCFIX: counts the undecided sites this run would have reported.</summary>
/// <param name="AArgs">The run's arguments: --rule / --rules narrow the rules.</param>
/// <param name="ACfg">The run's lint config (enable / disable over the catalog default).</param>
/// <param name="AReported">True for a file whose findings the run reports (exclude paths, ownership, --project scope).</param>
/// <returns>The counts; Total = 0 when nothing was withheld.</returns>
function SharedChecksWithheld(const AArgs: TArgs; const ACfg: TLintConfig; const AReported: TFunc<string, Boolean>): TSharedChecksWithheld;
begin
  Result:= Default(TSharedChecksWithheld);
  var Sites: TArray<TUndecidedSite>:= UndecidedSites;
  if Length(Sites) = 0 then Exit;
  var Listed: TArray<string>:= AskedRuleIds(AArgs);
  var Wanted: TArray<string>:= nil;
  for var Info: TRuleInfo in TRuleCatalog.BuiltinRegistry do
    if (if Listed <> nil then MatchText(Info.Id, Listed) else ACfg.ShouldKeep(Info.Id, not Info.DefaultEnabled)) then
      Wanted:= Wanted + [Info.Id];
  var PerProject: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Site: TUndecidedSite in Sites do
    begin
      if not MatchText(Site.Rule, Wanted) or not AReported(Site.FilePath) then Continue;
      var N: Integer;
      var Key: string:= LowerCase(Site.Project); { a header and the manifest may spell one project differently }
      if not PerProject.TryGetValue(Key, N) then N:= 0;
      PerProject.AddOrSetValue(Key, N + 1);
      if not MatchText(Site.Rule, Result.Rules) then Result.Rules:= Result.Rules + [Site.Rule];
      Inc(Result.Total);
    end;
    TArray.Sort<string>(Result.Rules);
    var Names: TArray<string>:= PerProject.Keys.ToArray;
    TArray.Sort<string>(Names);
    for var Name: string in Names do
    begin
      var Checks: Integer;
      if PerProject.TryGetValue(Name, Checks) then
        Result.Projects:= Result.Projects + [TPair<string, Integer>.Create(Name, Checks)];
    end;
  finally
    PerProject.Free;
  end;
end;

{ The reindex command the naming autofix prints when the index is stale for the target file: a project form
  or the manifest section, never `index <dir> --db` against a project DB (RenewIndexArgs). --project first,
  else the manifest's project file, else the _D-RAG convention. }
function NamingReindexHint(const AArgs: TArgs; const ADbPath: string): string;
begin
  var Project: string:= AArgs.ProjectPath;
  if (Project = '') and (ADbPath <> '') then Project:= ManifestProjectFileForDb(ADbPath);
  Result:= 'drag-lint ' + RenewIndexArgs(ADbPath, nil, '', Project);
end;

{ Collapse skipped files into the fewest honest lines. Grouping by directory
  would print DelphiAST twice (Source, and Source\SimpleParser) instead of
  naming the dependency once, so each file's group is the HIGHEST ancestor
  directory that is not itself an ancestor of one of our own roots: walking up
  from DelphiAST\Source\SimpleParser stops at C:\Projects\DelphiAST, because the
  next step reaches C:\Projects, which contains our own root C:\Projects\YADF. }
function GroupKeyFor(const AFilePath: string; const AOwn: TOwnRoots): string;
var
  Dir, Parent, R: string;
  Blocked       : Boolean;
begin
  Result:= ExtractFileDir(ExpandFileName(AFilePath));
  while True do
  begin
    Dir   := Result;
    Parent:= ExtractFileDir(Dir);
    if (Parent = '') or SameText(Parent, Dir) then Break;   { drive root }
    Blocked:= False;
    for R in AOwn.Roots do
      if StartsText(IncludeTrailingPathDelimiter(Parent), R) then
      begin
        Blocked:= True;
        Break;
      end;
    if Blocked then Break;
    Result:= Parent;
  end;
end;

{ Fix 1 (2026-08-11 review): the skip-block lines used to be built directly
  inside the EmitStatusLine calls in DoLintAll, so only the console ever saw
  them -- the report file (the archived artifact) stayed silent about scope,
  exactly the "reports nothing is indistinguishable from a clean codebase"
  failure the spec (4.5) warns about. Building the lines ONCE here lets
  DoLintAll feed the identical text to both the console and the report, so
  they cannot drift apart. Returns nil when nothing was skipped. }
{ L2 (2026-09-23): SAY WHICH OWN-ROOTS A RUN USED WHEN NOBODY DECLARED THEM.

  <project>\_D-RAG\drag-lint-project.json is usually UNTRACKED, so a fresh
  clone or a git worktree does not have it. It is not covered by a repository's
  own .gitignore (this repo's ignores only *.sqlite*): what hides it is a
  .gitignore of '*' INSIDE the _D-RAG folder, which DoMigrateDbs writes when it
  moves a database there (this repo's src\cli\_D-RAG has one), and that file is
  itself ignored, so a clone has neither. A _D-RAG folder created by a plain
  index run has no such file, and its drag-lint-project.json shows up as
  untracked. TOwnRoots then defaults -- correctly, per the
  house rule -- to the project file's own folder. For a project whose .dproj
  sits in a subfolder (this repo: src\cli) that default classifies nearly the
  whole codebase as third-party, and lint-all scanned a handful of files. The
  skip lines above give a count, but nothing said the declaration was ABSENT or
  which root was assumed, so the short run read as a small project.

  One line when the default cost nothing, the loud form when it skipped files.
  Nothing for a declared set or an unanchored run. }
{ 1.54 OWNFILTER: the default no longer hides what lies outside -- an unmarked file there is linted
  (AKeptOutside), so the loud form says so and how to leave real third-party code out. }
function OwnRootsDefaultNote(const AOwn: TOwnRoots; AKeptOutside: Integer): TArray<string>;
begin
  Result:= nil;
  if (not AOwn.Active) or AOwn.Declared then Exit;
  var Cfg: string:= TPath.Combine(TPath.Combine(AOwn.Anchor, DRAG_HOME_DIR), 'drag-lint-project.json');
  var Why: string:= if TFile.Exists(Cfg) then 'could not be read or declares no "ownRoots"'
                    else 'does not exist (it is usually untracked, so a fresh clone or a git worktree lacks it)';
  Result:= [
    if AKeptOutside = 0 then
      Format('lint-all: ownRoots = %s (DEFAULT -- %s %s)', [AOwn.Anchor, Cfg, Why])
    else
      Format('lint-all: NOTE: %s %s, so ownRoots DEFAULTED to the project folder %s -- ' +
      'the %d file(s) outside it that nothing marks as third-party ARE linted. To leave third-party ones out, name ' +
      'their folder in "excludeRoots" of that file, or list the project''s folders in "ownRoots" (e.g. ["..\\.."]).',
      [Cfg, Why, AOwn.Anchor, AKeptOutside])];
end;

function BuildSkippedThirdPartyLines(const ASkipped: TArray<string>; const AOwn: TOwnRoots): TArray<string>;
var
  Groups: TDictionary<string, Integer>;
begin
  Result:= nil;
  if Length(ASkipped) = 0 then Exit;
  Result:= Result + [Format('lint-all: %d file(s) outside the project''s own roots skipped', [Length(ASkipped)])];
  Groups:= TDictionary<string, Integer>.Create;
  try
    for var SkPath: string in ASkipped do
    begin
      var K: string:= GroupKeyFor(SkPath, AOwn);
      var N: Integer:= 0;
      Groups.TryGetValue(K, N);
      Groups.AddOrSetValue(K, N + 1);
    end;
    var Keys: TArray<string>:= Groups.Keys.ToArray;
    { TArray.Sort is not stable, and count-only comparison ties whenever two
      groups share a count -- a report that reorders itself on unchanged
      input wastes whoever is diffing it. Break ties on the group name so
      the order is a pure function of the input, not of hash iteration. }
    TArray.Sort<string>(Keys, TComparer<string>.Construct(
      function(const L, R: string): Integer
      begin
        Result:= Groups[R] - Groups[L];
        if Result = 0 then Result:= CompareText(L, R);
      end));
    for var Idx: Integer:= 0 to Min(9, High(Keys)) do
      Result:= Result + [Format('          %6d  %s', [Groups[Keys[Idx]], Keys[Idx]])];
    if Length(Keys) > 10 then
      Result:= Result + [Format('          + %d more root(s)', [Length(Keys) - 10])];
    if AOwn.Anchor <> '' then
      Result:= Result + [Format('          declare in %s to include; --lint-third-party to lint everything',
        [TPath.Combine(TPath.Combine(AOwn.Anchor, DRAG_HOME_DIR), 'drag-lint-project.json')])];
  finally
    Groups.Free;
  end;
end;

{ PERF INSTRUMENTATION -- set DRAGLINT_PROFILE=1 for a per-phase breakdown of
  lint-all on stderr. The indexer has had one since v0.85; the linter had none,
  and the cost of that showed: ORM3-Micronite2027 burned 8,705 CPU-seconds in
  the project-wide phase without finishing, and the only way to say WHICH rule
  was spending it was to guess (docs\INBOX-lint-all-project-wide-phase-dominates-runtime.md).

  Two deliberate choices:

  * Each phase is announced when it OPENS and its cost printed when it CLOSES,
    streaming to stderr rather than accumulating a table for the end. A run that
    never terminates -- which is exactly the case being diagnosed -- prints
    nothing at all under an end-of-run report, so the report has to arrive
    before the stall does. `-> <name> ...` with no matching cost line is the
    phase that hung.
  * stderr, and only when the variable is set, so a normal run stays
    byte-identical on stdout (the reports get diffed).

  Cost when unarmed is one Boolean test per phase, roughly a dozen per run. }
type
  TLintPhaseProfiler = record
  private
    FActive: Boolean;
    FOpen  : string ; { name of the phase in progress, '' when none }
    FMark  : Int64  ; { tick stamp at which FOpen began }
    FStart : Int64  ; { tick stamp of Init, for the TOTAL line }
    FTimer : ILintPhaseTimer; { 2.9 --timings; the same phases }
    procedure CloseOpenPhase;
  public
    /// <summary>Arms the profiler if DRAGLINT_PROFILE is set; otherwise every
    /// method on this record is a no-op.</summary>
    /// <param name="AHeader">Run identification printed above the breakdown.</param>
    /// <param name="ATimer">Gets every phase too (--timings).</param>
    procedure Init(const AHeader: string; const ATimer: ILintPhaseTimer);
    /// <summary>The phase in progress; empty when there is none or the profiler is not armed.</summary>
    function Current: string;
    /// <summary>Closes the phase in progress (printing its cost) and opens AName.</summary>
    procedure Phase(const AName: string);
    /// <summary>Closes the last phase and prints the TOTAL line. Safe to call twice.</summary>
    procedure Done;
  end;

procedure TLintPhaseProfiler.Init(const AHeader: string; const ATimer: ILintPhaseTimer);
begin
  FTimer := ATimer;
  FActive:= GetEnvironmentVariable('DRAGLINT_PROFILE') <> '';
  FOpen  := '';
  if not FActive then Exit;
  FStart:= TStopwatch.GetTimeStamp;
  FMark := FStart;
  Writeln(ErrOutput, 'LINT PROFILE -- ' + AHeader);
  Flush(ErrOutput);
end; // procedure

function TLintPhaseProfiler.Current: string;
begin
  Result:= FOpen;
end;

procedure TLintPhaseProfiler.CloseOpenPhase;
var
  Stamp: Int64;
begin
  if (not FActive) or (FOpen = '') then Exit;
  Stamp:= TStopwatch.GetTimeStamp;
  Writeln(ErrOutput, Format('  %-28s %11.4f s', [FOpen, (Stamp - FMark) / TStopwatch.Frequency]));
  Flush(ErrOutput);
  FMark:= Stamp;
  FOpen:= '';
end; // procedure

procedure TLintPhaseProfiler.Phase(const AName: string);
begin
  BeatStep(AName); { 1.40 heartbeat: every lint-all phase, profiled or not }
  FTimer.Enter(AName);
  if not FActive then Exit;
  CloseOpenPhase;
  FOpen:= AName;
  Writeln(ErrOutput, '  -> ' + AName + ' ...');
  Flush(ErrOutput);
end; // procedure

procedure TLintPhaseProfiler.Done;
begin
  if not FActive then Exit;
  CloseOpenPhase;
  Writeln(ErrOutput, Format('  %-28s %11.4f s', ['TOTAL', (TStopwatch.GetTimeStamp - FStart) / TStopwatch.Frequency]));
  Flush(ErrOutput);
  FActive:= False;
end; // procedure

const
  { The per-file scan is only PART of a lint-all run, so it only gets part of
    the bar. Everything between the scan and the report is the tail, and it is
    not a rounding error: on ORM3 CLIENT the tail is where the user waits.
    LINTALL_TAIL_PHASES must equal the number of LintPhase() calls after the
    scan loop -- it is the divisor, so if a phase is added or removed and this
    is not updated the bar simply stops short of 99 or saturates early. It
    cannot silently skew: DLTester DLT.T4as1.LintallProgressPhases asserts the sequence
    is monotonic and that 100 appears only last. }
  LINTALL_SCAN_PCT    = 90;
  LINTALL_TAIL_PHASES = 15;

/// <summary>152c INCR (M4): drops the parser-error / syntax-error findings of an include file that is
/// only ever included inside a uses clause.</summary>
/// <param name="AStore">The index the findings were produced on; nil or a store without the file-fact
/// tables keeps every finding.</param>
/// <param name="AFindings">The lint-all findings.</param>
/// <returns>AFindings without the parse errors of fragment includes: an .inc whose EVERY file_includes
/// site, over every host of the index, has in_uses = 1 (`uses {$I Entries.inc}`, a bare list of unit
/// names). Such a fragment cannot parse on its own, so the error is the linter's view, not the
/// build's; the same include also included as code (in_uses = 0) is NOT a fragment and keeps its
/// errors, as does a real syntax error in an include that is included as code.</returns>
/// <remarks>Lint side only: the indexer's DIAG line and the summary's parse-errors= still count the
/// fragment (src\index is a hashed surface). Reads one GetIncludeSites per host, and only when some
/// finding is such a parse error on an .inc file.</remarks>
function DropUsesFragmentParseErrors(const AStore: ISymbolStore; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
var
  Cand   : TDictionary<string, Boolean>;
  AsUses : TDictionary<string, Boolean>;
  AsCode : TDictionary<string, Boolean>;
  F      : TLintFinding;
  Fid    : Int64;
  Row    : TFileIncludeRow;
  Key    : string;
  Kept   : TList<TLintFinding>;
begin
  Result:= AFindings;
  if (AStore = nil) or not AStore.HasFileFacts then Exit;
  Cand  := TDictionary<string, Boolean>.Create;
  AsUses:= TDictionary<string, Boolean>.Create;
  AsCode:= TDictionary<string, Boolean>.Create;
  Kept  := TList<TLintFinding>.Create;
  try
    for F in AFindings do
      if MatchText(F.RuleId, ['parser-error', 'syntax-error']) and SameText(ExtractFileExt(F.FilePath), '.inc') then
        Cand.AddOrSetValue(LowerCase(TPath.GetFullPath(F.FilePath)), True);
    if Cand.Count = 0 then Exit;
    for Fid in AStore.GetAllFileIds do
    begin
      if not MatchText(ExtractFileExt(AStore.GetFilePath(Fid)), ['.pas', '.dpr', '.dpk']) then Continue;
      for Row in AStore.GetIncludeSites(Fid) do
      begin
        Key:= LowerCase(TPath.GetFullPath(Row.IncPath));
        if not Cand.ContainsKey(Key) then Continue;
        if Row.InUses then AsUses.AddOrSetValue(Key, True) else AsCode.AddOrSetValue(Key, True);
      end;
    end;
    for F in AFindings do
    begin
      Key:= LowerCase(TPath.GetFullPath(F.FilePath));
      if MatchText(F.RuleId, ['parser-error', 'syntax-error']) and SameText(ExtractFileExt(F.FilePath), '.inc')
         and AsUses.ContainsKey(Key) and not AsCode.ContainsKey(Key) then Continue;
      Kept.Add(F);
    end;
    Result:= Kept.ToArray;
  finally
    Kept.Free;
    AsCode.Free;
    AsUses.Free;
    Cand.Free;
  end;
end;

{ Lane INC2: LINT AN INCLUDE FROM THE BYTES THE INDEXER PARSED. A project index
  parses each .inc from its includer's include site (lane INC, TIndexer.
  SetIncludeContext: the host's live defines at the directive, first host wins),
  so lint-all registers the same bytes with TAstParseCache before the scan: the
  hosts are walked in the index's file order, only those whose recorded include
  list (SetFileIncludes) names an include in AFiles are re-preprocessed, and each
  include takes the first host that reaches it. Positions stay the include's own
  lines (offset identity); the include is linted once however many units include
  it. An include no recorded host reaches is linted standalone -- as it was
  indexed. Returns how many includes got a host context. }
function InstallLintIncludeContexts(const AStore: ISymbolStore; const AFiles: TArray<string>;
  const AProjectPath: string): Integer;
var
  Pending: TDictionary<string, Boolean>;
  Paths  : TDictionary<string, TArray<string>>;
begin
  Result:= 0;
  TAstParseCache.ClearIncludeContexts;
  Pending:= TDictionary<string, Boolean>.Create;
  Paths  := TDictionary<string, TArray<string>>.Create;
  try
    for var F: string in AFiles do
      if SameText(ExtractFileExt(F), '.inc') then Pending.AddOrSetValue(LowerCase(TPath.GetFullPath(F)), True);
    if Pending.Count = 0 then Exit;
    for var Fid: Int64 in AStore.GetAllFileIds do
    begin
      if Pending.Count = 0 then Break;
      var Host: string:= AStore.GetFilePath(Fid);
      if not MatchText(ExtractFileExt(Host), ['.pas', '.dpr', '.dpk']) then Continue;
      var Listed: string:= AStore.GetMetaValue(FILE_INCLUDES_META_KEY + LowerCase(Host));
      var Wanted: Boolean:= False;
      for var L: string in Listed.Split(['|']) do
        if (L <> '') and not L.StartsWith(UNRESOLVED_INCLUDE_MARK) { INCRPP: not a file that exists }
          and Pending.ContainsKey(LowerCase(TPath.GetFullPath(L))) then Wanted:= True;
      if not Wanted then Continue;
      { The build's search path, as the closure walk resolved includes against it. }
      var Dproj: string:= AProjectPath;
      if not SameText(ExtractFileExt(Dproj), '.dproj') then Dproj:= TProjectProfileCache.BuildForFile(Host).Dproj;
      var SP: TArray<string>:= nil;
      if (Dproj <> '') and not Paths.TryGetValue(LowerCase(Dproj), SP) then
      begin
        SP:= TClosureResolver.ProjectSearchPaths(Dproj);
        Paths.Add(LowerCase(Dproj), SP);
      end;
      for var Site: TPPIncludeSite in TAstParseCache.HostIncludeSites(Host, SP) do
      begin
        var Key: string:= LowerCase(TPath.GetFullPath(Site.Path));
        if not Pending.ContainsKey(Key) then Continue;
        TAstParseCache.SetIncludeContext(Site.Path, Site.Resolved);
        Pending.Remove(Key);
        Inc(Result);
      end;
    end;
  finally
    Paths.Free;
    Pending.Free;
  end;
end;

{ --file / --in used to be accepted by lint-all and IGNORED, so a "scoped"
  `lint-all --rule doc-drift --fix --file X` planned the whole project (1.31.5
  B-11). One unit is `lint`'s job; say so instead of pretending. True = refused
  (the message is printed); the caller exits 2. }
function LintAllRefusesFile(const AArgs: TArgs): Boolean;
begin
  Result:= AArgs.InFile <> '';
  if Result then
    Writeln(ErrOutput, Format('lint-all does not take --file (got %s): it lints the whole index. ' +
      'For one unit run: drag-lint lint "%s" --db <db> [--rule <id>] [--fix]', [AArgs.InFile, AArgs.InFile]));
end;

/// <summary>Probes a library index and, when it cannot be opened at all (not a
/// SQLite file, truncated, zeroed header), clears the path so the run continues
/// without a library -- the same degrade lint-project always had.</summary>
/// <param name="ALibDb">In: the library DB path ('' = none). Out: unchanged when
/// readable, absent or ''; '' when the file exists but will not open.</param>
/// <param name="AQuiet">True = no line, for a run that has written it before.</param>
/// <returns>True when the library was dropped; one line
/// `warning: library DB &lt;path&gt; unreadable (&lt;sqlite message&gt;) -- continuing
/// without it` has then gone to stderr.</returns>
/// <remarks>Shared by DoLintAll and DoLintProject so both verbs say the same words.
/// A stale-schema library is NOT dropped here: OpenLibraryStoreIfCurrent owns that
/// case and its own warning. The probe opens read-only and releases at once.</remarks>
function DropUnreadableLibraryDb(var ALibDb: string; AQuiet: Boolean): Boolean;
begin
  Result:= False;
  if (ALibDb = '') or (not TFile.Exists(ALibDb)) then Exit;
  try
    var Probe: ISymbolStore:= TSQLiteSymbolStore.Create(ALibDb, {AReadOnly=}True);  // dl:ok write-only-local@f46f -- v167 LOOPZERO-DL: open-and-release probe: constructing the store IS the check (it raises on an unreadable DB); the reference is dropped at once
    Probe:= nil;
  except
    on E: Exception do
    begin
      if not AQuiet then
        Writeln(ErrOutput, Format('warning: library DB %s unreadable (%s) -- continuing without it', [ALibDb, E.Message]));
      ALibDb:= '';
      Result:= True;
    end;
  end;
end; // function

/// <summary>Counts the indexed files that lost their call edges to a stale index: the source
/// changed since the index, the file makes a call the resolver could bind in this DB, and
/// it holds no call edge. That is what the calls pass leaves when it clears every edge and
/// withholds the re-write for a stale file.</summary>
/// <param name="AStore">The open project store; supplies the changed files.</param>
/// <param name="ADbPath">The same DB, read over a read-only connection.</param>
/// <returns>The file count; 0 on a fresh index, without running the query.</returns>
/// <remarks>A touched file whose edges survive is not counted: the claim would be false.
/// A call already bound to the library (refs.external_target) never has an edge row here,
/// so it does not make a file count. Pinned by DLTester DLT.T4ds3.LintStaleNote.</remarks>
function CountStaleFilesWithoutCallEdges(const AStore: ISymbolStore; const ADbPath: string): Integer;
const
  EDGELESS_FILES_SQL =
    'SELECT f.path FROM files f ' +
    'WHERE EXISTS (SELECT 1 FROM refs r WHERE r.file_id = f.id AND r.kind = ''call'' AND r.external_target IS NULL) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs r JOIN call_edges e ON e.ref_id = r.id WHERE r.file_id = f.id)';
begin
  Result:= 0;
  var ChangedPaths: TArray<string>:= ChangedFilePaths(AStore);
  if Length(ChangedPaths) = 0 then Exit;
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    ConnectReadOnly(Conn, ADbPath);
    Query.Connection:= Conn;
    Query.Sql.Text:= EDGELESS_FILES_SQL;
    Query.Open;
    while not Query.Eof do
    begin
      for var ChangedPath: string in ChangedPaths do
        if SameText(ChangedPath, Query.Fields[0].AsString) then Inc(Result);
      Query.Next;
    end;
  finally
    Query.Free;
    Conn.Free;
  end;
end;

{ --compile-gate gates a --fix --apply write and nothing else (R3). lint-all, lint-project and check-ast
  share the lint option parse, so without --fix the flag would be accepted and silently ignored:
  refuse it instead (controller ruling 2026-11-08, owner may reverse). True = refused, message on stderr. }
function RefuseCompileGateWithoutFix(const AArgs: TArgs; const AVerb: string): Boolean;
begin
  Result:= AArgs.CompileGate and not AArgs.Fix;
  if Result then
    Writeln(ErrOutput, 'ERROR: ' + AVerb + ' --compile-gate needs --fix (it gates the --fix --apply write only)');
end;

{ 1.66 INPROC: the two callbacks of lint-all's ownership filter, built in THIS routine's own
  closure frame. Built inside DoLintAll they shared its frame, and the report closure there
  captures OwnFilter, which holds these callbacks: frame -> OwnFilter -> callback -> frame, a
  reference cycle that kept the frame and its Store alive after lint-all returned (the index
  stayed open in-process). }
procedure SetOwnFilterCallbacks(var ASetup: TOwnFilterSetup; const AProject, AAsked: string;
  const AKept: TFunc<string, Boolean>);
begin
  var Project: string:= AProject;
  var Asked  : string:= AAsked;
  var Kept   : TFunc<string, Boolean>:= AKept;
  ASetup.Libraries:= function: TLibraryScope begin Result:= OwnFilterLibraryScope(Project); end;
  ASetup.Counts:= function(AId: string): Boolean begin Result:= LintRuleWants(Asked, [AId]) and Kept(AId); end;
end;

{ 1.69 SONAR-4 (G-71): the index lint-all --counterpart-db names, opened read-only once per run; nil (with a note on
  stderr) when the flag is absent or the file cannot be opened -- sent-not-handled is then silent, never guessed. }
function OpenCounterpartStore(const AArgs: TArgs): ISymbolStore;
var
  Ok: Boolean;
begin
  Result:= nil;
  if AArgs.CounterpartDb = '' then Exit;
  if TFile.Exists(AArgs.CounterpartDb) then Result:= OpenReadOnlyStore(AArgs.CounterpartDb, Ok) else Ok:= False;
  if Ok then Exit;
  Result:= nil;
  Writeln(ErrOutput, 'drag-lint: note: --counterpart-db ' + AArgs.CounterpartDb + ' could not be opened; sent-not-handled did NOT run and unused-public-symbol counted no references from it');
end;

{ 2.10: the indexes lint-all --companion-db names, open for reading. The user named them, so one that cannot be read ends
  the run: AError says which one and why, and the result is nil. }
function OpenCompanionStores(const AArgs: TArgs; out AError: string): TArray<ISymbolStore>;
begin
  Result:= nil;
  AError:= '';
  for var Path: string in AArgs.CompanionDbs do
  begin
    var Why: string:= 'does not exist';
    if TFile.Exists(Path) then
    try
      var Ok: Boolean;
      var Store: ISymbolStore:= OpenReadOnlyStore(Path, Ok);
      if Ok then
      begin
        Result:= Result + [Store];
        Continue;
      end;
      Why:= 'has the format of an older version; index that project again';
    except
      on E: Exception do Why:= 'cannot be read: ' + E.Message;
    end;
    AError:= Format('ERROR: lint-all: --companion-db %s: %s. Nothing was answered.', [Why, Path]);
    Exit(nil);
  end;
end;

/// <summary>The findings of a lint-all run stopped by a maintenance stand-down, as the JSON array a whole run prints
/// (rule, severity, file_path, start/end line and column, message), then the notices that say what is missing.</summary>
/// <param name="AFindings">The per-file findings gathered before the stand-down.</param>
/// <param name="ANotices">The notice rows; copied.</param>
/// <returns>The array, formatted with an indent of 2.</returns>
/// <remarks>Project-wide rules and the suppression pass did not run, which the run-stopped row and the stderr PARTIAL line say.</remarks>
function PartialFindingsJson(const AFindings: TArray<TLintFinding>; const ANotices: TObjectList<TJSONObject>): string;
begin
  var JArr: TJSONArray:= TJSONArray.Create;
  try
    for var F: TLintFinding in AFindings do
    begin
      var JObj: TJSONObject:= TJSONObject.Create;
      JArr.AddElement(JObj);
      JObj.AddPair('rule', F.RuleId);
      JObj.AddPair('severity', F.Severity);
      JObj.AddPair('file_path', F.FilePath);
      JObj.AddPair('start_line', TJSONNumber.Create(F.StartLine));
      JObj.AddPair('start_col', TJSONNumber.Create(F.StartCol));
      JObj.AddPair('end_line', TJSONNumber.Create(F.EndLine));
      JObj.AddPair('end_col', TJSONNumber.Create(F.EndCol));
      JObj.AddPair('message', F.Message);
    end;
    for var Row: TJSONObject in ANotices do JArr.AddElement(TJSONObject(Row.Clone));
    Result:= JsonDocText(JArr);
  finally
    JArr.Free;
  end;
end;

{ The notices of a lint-all that a stand-down stopped with AMessage; the caller owns the list. }
function StoppedRunNotices(const AMessage: string): TObjectList<TJSONObject>;
begin
  var Stop: TLintFinding:= Default(TLintFinding);
  Stop.RuleId  := NOTICE_RUN_STOPPED;
  Stop.Severity:= 'warning';
  Stop.Message := AMessage;
  var Row: TJSONObject:= NoticeRowOfFinding(Stop);
  Row.AddPair(NOTICE_INCOMPLETE_MEMBER, TJSONBool.Create(True));
  Result:= TObjectList<TJSONObject>.Create({AOwnsObjects=}True);
  Result.Add(Row);
  for var Skipped: TJSONObject in UnreadableNoteRows + RuleSkipRows do
  begin
    MarkNoticeRow(Skipped);
    Result.Add(Skipped);
  end;
end;

{ The project rules TProjectLintRules.Run computes only when they are named to it, as far as this run keeps them. }
function ProjectRulesOptIn(const AArgs: TArgs; const ACfg: TLintConfig): TArray<string>;
begin
  { Rules gated INSIDE Run rather than filtered after it. A rule earns a place
    here by being EXPENSIVE enough that running-then-discarding is itself the
    defect -- global-only-uses-edge is a full refs scan (0.92 s on ORM3
    client), and the post-hoc config filter downstream would have hidden that
    cost perfectly: the report stays correct, it just quietly costs a second.

    The second argument is the DEFAULT of the rule: True = off unless the run,
    the settings file or a profile switches it on (global-only-uses-edge since
    2.8, uses-global-census since 2.12), False = on unless switched off. Cost
    and default state are INDEPENDENT axes. }
  Result:= nil;
  if ACfg.ShouldKeep('global-only-uses-edge', True) then
    Result:= Result + ['global-only-uses-edge'];
  if ACfg.ShouldKeep('uses-global-census', {ADefaultDisabled=}True) then
    Result:= Result + ['uses-global-census'];
  { R1. WITHOUT THIS LINE THE RULE IS UNREACHABLE, not merely off: the gate in
    TProjectLintRules.Run requires OptedIn, this list is the only thing that
    sets it, and --enable feeds the config filter rather than this array. A
    rule missing here answers "0 finding(s)" on every run, for every input,
    and looks exactly like a rule that found nothing. }
  if ACfg.ShouldKeep('dfm-property-not-declared', {ADefaultDisabled=}False) then
    Result:= Result + ['dfm-property-not-declared'];
  for var Dl in DFM_LOAD_RULES do if ACfg.ShouldKeep(Dl, {ADefaultDisabled=}True) then Result:= Result + [Dl];
  if ACfg.ShouldKeep('dependent-project-not-recompiled', {ADefaultDisabled=}False) then
    Result:= Result + ['dependent-project-not-recompiled'];
  { Purity v2 (spec section 14). ADefaultDisabled=True, unlike the four above:
    these two ship OFF, so the id must be in the config's ENABLED set before
    the scan runs at all. That makes the catalogue flag and the runtime gate
    say the same thing -- a bare lint-all never pays for the scan AND never
    prints a finding -- instead of running it and discarding the output the
    way a PROJECT_RULES_OFF_BY_DEFAULT entry would.
    EXCEPT discarded-effect-free-result, ON since 1.20.1 (owner ruling DEC-7,
    2026-09-28: 3/3 real on ORM3). It still goes through ShouldKeep, now with
    False, so --disable or a config "disabled" entry keeps turning it off. }
  if ACfg.ShouldKeep('discarded-effect-free-result', {ADefaultDisabled=}False) then
    Result:= Result + ['discarded-effect-free-result'];
  { cycle-participant-unit is OFF since 2.13: the scan runs only when the rule is asked for. }
  if ACfg.ShouldKeep('cycle-participant-unit', {ADefaultDisabled=}True) then
    Result:= Result + ['cycle-participant-unit'];
  if ACfg.ShouldKeep('query-name-with-effect', {ADefaultDisabled=}True) then
    Result:= Result + ['query-name-with-effect'];
  if ACfg.ShouldKeep('assert-with-side-effect', {ADefaultDisabled=}True) then
    Result:= Result + ['assert-with-side-effect'];
  for var Bx in LANE_BEFFECT_RULES do   { lane B-EFFECT }
    if ACfg.ShouldKeep(Bx, {ADefaultDisabled=}SameText(Bx, 'side-effect-in-short-circuit')) then Result:= Result + [Bx];
  if ACfg.ShouldKeep('opaque-to-analysis', {ADefaultDisabled=}True) then   { 1.42 opaque }
    Result:= Result + ['opaque-to-analysis'];
  if ACfg.ShouldKeep('virtual-never-overridden', {ADefaultDisabled=}True) then   { G8; OFF since 2.8 (PREC28) }
    Result:= Result + ['virtual-never-overridden'];
  if ACfg.ShouldKeep('init-order-hazard', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
    Result:= Result + ['init-order-hazard'];
  if ACfg.ShouldKeep('cycle-edge-in-include', {ADefaultDisabled=}False) then   { 152c lane INCR }
    Result:= Result + ['cycle-edge-in-include'];
  if ACfg.ShouldKeep('finalization-after-dependency', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
    Result:= Result + ['finalization-after-dependency'];
  if ACfg.ShouldKeep('heavy-initialization', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
    Result:= Result + ['heavy-initialization'];
  if ACfg.ShouldKeep('global-set-in-initialization-never-freed', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
    Result:= Result + ['global-set-in-initialization-never-freed'];
  if ACfg.ShouldKeep('datamodule-form-global', {ADefaultDisabled=}False) then   { 1.42 lane ruleset }
    Result:= Result + ['datamodule-form-global'];
  if ACfg.ShouldKeep('rtti-unavailable', {ADefaultDisabled=}False) then   { 152b lane RTTI }
    Result:= Result + ['rtti-unavailable'];
  if ACfg.ShouldKeep('data-clump', {ADefaultDisabled=}True) then   { v162 Q2RULES G-58; OFF since 1.68 (DEFAULTS168) }
    Result:= Result + ['data-clump'];
  if ACfg.ShouldKeep('speculative-generality', {ADefaultDisabled=}True) then   { v162 Q2RULES G-59 }
    Result:= Result + ['speculative-generality'];
  if ACfg.ShouldKeep('parameter-type-too-wide', {ADefaultDisabled=}True) then   { 1.46 lane t4; OFF since 2.8 (PREC28) }
    Result:= Result + ['parameter-type-too-wide'];
  for var Rt in REF_TYPE_RULES do   { 1.44 lane rulesf1 }
    if ACfg.ShouldKeep(Rt, RefTypeRuleDefaultOff(Rt)) then Result:= Result + [Rt];
  if ACfg.ShouldKeep('unused-enum-value', {ADefaultDisabled=}False) then   { B-ENUM; ON since ENUMRULES 2026-10-28 }
    Result:= Result + ['unused-enum-value'];
  if ACfg.ShouldKeep('unused-global', {ADefaultDisabled=}False) then   { 1.40 unusedg }
    Result:= Result + ['unused-global'];
  if ACfg.ShouldKeep('lookup-source-filtered', {ADefaultDisabled=}True) then   { 1.62 lane LOOKUP-LINT }
    Result:= Result + ['lookup-source-filtered'];
  if ACfg.ShouldKeep('read-never-assigned', {ADefaultDisabled=}False) then   { owner request #5b, 1.40 lane flow }
    Result:= Result + ['read-never-assigned'];
  Result:= Result + V270OptIn(ACfg) + UnusedGlobalSections(ACfg);   { 2.7 NEWRULE27-A }
  { --rule <id> opts <id> in, as it does for lint and lint-project (D4). }
  if AArgs.Rule <> '' then Result:= Result + [AArgs.Rule];
  if AArgs.RuleList <> '' then Result:= Result + AArgs.RuleList.Split([',']); { v1511 B16: each listed id, as one }
end;

{ The project rules ProjectRulesOptIn leaves out: they are not computed, so the run cannot say that a marker for one is unused. }
function ProjectRulesNotAsked(const AArgs: TArgs; const ACfg: TLintConfig): TArray<string>;
begin
  Result:= nil;
  var Asked: TArray<string>:= ProjectRulesOptIn(AArgs, ACfg);
  for var Id: string in PROJECT_RULES_OPTIN_GATED do
    if not MatchText(Id, Asked) then Result:= Result + [LowerCase(Id)];
end;

{ What TProjectLintRules.Run is to be called with. ARules = its narrowing list ('' = all), AOptIn as ProjectRulesOptIn.
  False = the run keeps none of its rules. Asked before the scan (--jobs) and at the phase itself. }
function ProjectRulesWanted(const AArgs: TArgs; const ACfg: TLintConfig; const ANarrow: string; const AKept: TFunc<string, Boolean>;
  out AOptIn: TArray<string>; out ARules: string): Boolean;
begin
  AOptIn:= ProjectRulesOptIn(AArgs, ACfg);
  { D17: entered only when --rule can be one of its ids, and HANDED the
    rule so it narrows inside -- the same two halves `lint` uses. }
  ARules:= LintListedRules(ANarrow, LINT_GATE_PROJECT_RULES);
  Result:= LintRuleWants(ANarrow, LINT_GATE_PROJECT_RULES);
  GProjectRulesSkipped:= 0;
  if Result and (ANarrow = '') then { 2.5 PROFILECERT25: hand Run the project ids this run keeps -- a rule block the filter would empty is not entered }
    Result:= ProjectRulesKept(AKept, AOptIn, ARules)
  else if Result and ANarrow.Contains(',') then
  begin { 2.11: the rules a marker names are in the list too, and Run takes a listed id for one the user asked for }
    var Due: string:= '';
    for var Id: string in ARules.Split([',']) do
      if not MatchText(Id, PROJECT_RULES_OPTIN_GATED) or MatchText(Id, AOptIn) then Due:= (Due + ',' + Id).TrimLeft([',']);
    ARules:= Due;
    Result:= Due <> '';
  end;
end;

{ The project-wide rules of a lint-all; AOptIn and ARules as ProjectRulesWanted gave them.
  ALibStore is the platform library index. unused-unit-in-uses needs it because a PROJECT
  store cannot see System.IniFiles: without it the rule's own is-it-indexed gate answered
  False for every RTL/VCL import, and the rule reported ZERO on every project it has ever run on.
  The sibling resolver lets `unused-public-symbol` consult the projects a
  shared unit's own `dl:shared` header names instead of telling the reader to
  do it by hand. Lazy -- a project with no shared units opens nothing. }
function ProjectRuleFindings(const AArgs: TArgs; const ACfg: TLintConfig; const AStore, ALibStore, ACounterpart: ISymbolStore;
  const AOptIn: TArray<string>; const ARules: string): TArray<TLintFinding>;
begin
  var SibKeep : TList<ISymbolStore>:= TList<ISymbolStore>.Create;
  var SibOwned: TObjectList<TObject>:= TObjectList<TObject>.Create(True);
  try
    Result:= DRagLint.Lint.ProjectRules.TProjectLintRules.Run(
      AStore, ARules, MakeSiblingStoreResolver(AArgs, SibKeep, SibOwned), ALibStore, AOptIn, 0, nil,
      MakeSiblingProjectLister(AArgs), ACfg.EffectiveIdeRequiredUnits, ACounterpart);
    var Unread: string;  // DoLintAll refused an unreadable companion before the scan
    Result:= DropHeirsInCompanions(AStore, OpenCompanionStores(AArgs, Unread), Result);
  finally
    SibKeep .Free;
    SibOwned.Free;
  end;
end;

{ Taint over every file of the index; ANarrow = the --rule list of the run. }
function TaintFindings(const AStore, ALibStore: ISymbolStore; const ACfg: TLintConfig; const ANarrow: string): TArray<TLintFinding>;
begin
  Result:= RunTaintRules(AStore, ALibStore, AStore.GetAllFileIds, ACfg, LintSubRule(ANarrow, LINT_GATE_TAINT), '');
end;

{ The library and third-party folders unit-not-in-dpr leaves out; the project file is --project or the one the manifest names. }
function UnitNotInDprRootsOf(const AArgs: TArgs; const AProjectDb: string): TArray<string>;
begin
  Result:= nil;
  var Project: string:= AArgs.ProjectPath;
  if Project = '' then Project:= ManifestProjectFileForDb(AProjectDb);
  if (Project <> '') and TFile.Exists(Project) then Result:= UnitNotInDprLibraryRoots(Project);
end;

function DoLintAll(const AArgs: TArgs): Integer;
var
  Dbs      : TArray<string>              ;
  ProjectDb: string                      ;
  LibDb    : string                      ;
  Store    : ISymbolStore                ;
  LibStore : ISymbolStore                ;
  ScmDefOff: TArray<string>              ; { Linter.DefaultDisabledRuleIds -- captured before Linter.Free }
  Findings : TArray<TLintFinding>        ;
  FilePaths: TArray<string>              ;
  Fid      : Int64                       ;
  PasPath  : string                      ;
  Linter   : DRagLint.Lint.Linter.TLinter;
  F        : TLintFinding                ;
  OutPath  : string                      ;
  FileIdx  : Integer                     ;
  { nil = unscoped (no --project), which is the default and must stay
    byte-identical to the old behaviour. }
  ScopeSet : TDictionary<string, Boolean>;
  Prof     : TLintPhaseProfiler          ;
  TailPhase: Integer                     ;

  { PROGRESS IS A CONTRACT, NOT DECORATION. The IDE plugin parses the digit run
    before '%' out of these lines to drive its progress bar
    (DragLint.Plugin.JobQueue.pas), so the SHAPE `lint-all: ... NN% ...` is
    fixed even though the SCALE below is not.

    THE DEFECT THIS EXISTS FOR: the per-file scan used to run 0..100, so the bar
    hit 100% the moment the last file was scanned and then SAT there through
    every phase below -- project rules, duplicate-code, the three filters and
    the report write -- with no signal at all. On ORM3 that is minutes of
    silence at "100%", which reads as a hang and is the single most common way
    a user concludes the tool is broken when it is working.

    So the scan is scaled into 0..LINTALL_SCAN_PCT and each phase after it
    advances through the remainder, NAMING ITSELF -- "94% duplicate-code" says
    what is running, which "100%" never did. 100% is emitted once, at the end,
    and means done. }
  procedure LintPhase(const AName: string);
  var
    Pct: Integer;
  begin
    var Before: string:= Prof.Current;
    Prof.Phase(AName);
    PassIsOver(Before);
    if AArgs.Quiet or SameText(AArgs.Format, 'sarif') then Exit; { 2.8 JSON28: stderr, so --json shows it too }
    Inc(TailPhase);
    { Ceiling division so the FIRST phase already moves the bar off the scan
      ceiling; the last lands on 99. 100 is reserved for "finished". }
    Pct:= LINTALL_SCAN_PCT +
          ((TailPhase * (99 - LINTALL_SCAN_PCT) + LINTALL_TAIL_PHASES - 1) div LINTALL_TAIL_PHASES);
    if Pct > 99 then Pct:= 99;
    Writeln(ErrOutput, Format('lint-all: %d%% %s', [Pct, AName]));
    Flush(ErrOutput);
  end;

begin
  GiveTreesTheirOwnHeap;
  BeginSchemaReport;
  ResetTypedCounts;
  var PPScope: IInterface:= PPUnitSourceScope; { 2.3 G1LSPSRC23: the used-unit source this run installs ends with it }  // dl:ok write-only-local@abc0 -- REVIEWED 2026-12-21 G1LSPSRC23: scope guard -- releasing it at the end of the routine restores the outer used-unit source; it is never meant to be read
  SetRuleBudgetDisabled(AArgs.NoBudget);  { 1.52 BUDGET }
  { 2.5 NONDET25: a wall-clock budget made lint-all depend on machine load (13513 vs 13514 on one DB); only a
    budget the lint config gives explicitly applies here (else the coarse 60 s ceiling); the guard restores the mode
    when lint-all returns, so a long-running host keeps the lint default (try/finally by interface release) }
  var BudgetScope: IInterface:= RuleBudgetExplicitOnlyScope;  // dl:ok write-only-local@5450 -- REVIEWED 2026-12-23 NONDET25: scope guard, released at the end of the routine to restore the budget mode; never meant to be read
  ResetUndecidedSites;  { 1.71 DOCFIX: the withheld-checks note counts this run only }
  TV151Dispatch.SetProfiling(GetEnvironmentVariable('DRAGLINT_PROFILE') <> '');  { 1.68 LINTPERF3: per-lane rows of the profile }
  if FixRuleRefused(AArgs) or RefuseCompileGateWithoutFix(AArgs, 'lint-all') then Exit(2);
  BeginIndexRules;
  { wave 148 RO: an unknown --rule id was a silent empty report here (lint and lint-project already refuse it). }
  if AArgs.Rule <> '' then
  begin
    var RuleExit: Integer;
    if LintRuleArgAnswered(AArgs, False, RuleExit) then Exit(RuleExit);
  end;
  if not ApplyRunTargetCompiler(AArgs, LoadLintConfig(AArgs).TargetCompiler) then Exit(2);
  if AArgs.PreviewJson and ((not AArgs.Fix) or AArgs.Apply) then
  begin
    Writeln(ErrOutput, 'ERROR: lint-all --preview-json needs --fix and no --apply (it prints the plan --apply would write as refactor-preview/1)');
    Exit(2);
  end;
  if LintAllRefusesFile(AArgs) or not ExplicitDbsExist(AArgs, 'lint-all') then Exit(2);
  if (Length(AArgs.SharedDbs) > 1) and MatchText(NO_OTHER_INDEX, AArgs.SharedDbs) then
  begin
    Writeln(ErrOutput, 'ERROR: lint-all: --shared-db none asks no other project; it cannot stand beside a --shared-db <db>. Nothing was answered.');
    Exit(2);
  end;
  JudgeAlone(AsksNoOtherProject(AArgs));
  if LintJobsRefusal(AArgs) <> '' then
  begin
    EmitStatusLine(AArgs, LintJobsRefusal(AArgs));
    Exit(2);
  end;
  var Worker: ILintWorker:= LintWorkerOfThisProcess; { 2.9: nil unless a lint-all --jobs started this process }
  for var SharedDb: string in AArgs.SharedDbs do
    if not AsksNoOtherProject(AArgs) and not TFile.Exists(SharedDb) then
    begin
      Writeln(ErrOutput, Format('ERROR: lint-all: --shared-db does not exist: %s. Nothing was answered.', [SharedDb]));
      Exit(2);
    end;
  var CompanionError: string;
  OpenCompanionStores(AArgs, CompanionError);
  if CompanionError <> '' then
  begin
    Writeln(ErrOutput, CompanionError);
    Exit(2);
  end;
  if (Length(AArgs.LibraryDbs) > 0) and (not SameText(AArgs.LibraryDbs[0], 'none')) and not TFile.Exists(AArgs.LibraryDbs[0]) then
  begin
    Writeln(ErrOutput, Format('ERROR: lint-all: --library-db does not exist: %s. Nothing was answered.', [AArgs.LibraryDbs[0]]));
    Exit(2);
  end;
  { v156 W2FRAME (lane VCS-1): --changed-since <rev> is refused HERE, before the scan, when the revision or the
    working copy cannot be read -- never guessed, and never after a whole lint-all. }
  var SinceRequest: TChangedSinceRequest:= Default(TChangedSinceRequest);
  if AArgs.ChangedSince <> '' then
  begin
    SinceRequest.Revision:= AArgs.ChangedSince;
    SinceRequest.ProjectPath:= AArgs.ProjectPath;
    SinceRequest.DbPath:= AArgs.DbPath;
    var SinceRefusal: string;
    if not CheckChangedSince(SinceRequest, SinceRefusal) then
    begin
      EmitStatusLine(AArgs, 'ERROR: ' + SinceRefusal);
      Exit(2);
    end;
  end;
  TailPhase:= 0;
  { PREPROCESS THE LINT WALK, with the SAME profile resolution the index path
    uses (Indexer.SetPreprocess above does exactly this call). Before this, the
    lint walk never preprocessed at ALL -- Preprocess had three production
    callers and every one was on the index side -- so `lint` reported findings
    in code the compiler never sees: 592 of them, 3.7% of ORM3 SERVER's whole
    lint-all, from a single file inside a never-defined IFDEF.

    `--no-preprocess` was already parsed here and then IGNORED, which is why the
    note measured identical counts with and without it. It now means something
    on this verb.

    When no dproj is resolvable (an ad-hoc `lint <path>`), ResolveIndexProfile
    returns the platform built-ins -- the same answer the indexer would give for
    the same input, which is the point: two entry points, one decision. }
  TAstParseCache.SetPreprocess(not AArgs.NoPreprocess,
    ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  { Resolve DBs: first existing = project index (ResolveConsumerDbs promotes
    --project's own index to the front, so this is that project's store).

    The second slot is the LIBRARY index SPECIFICALLY, not "whatever DB came
    next". CheckUsedUnitResolvable parses the platform back out of the file name
    (library-Win64.sqlite -> Win64) to find DCU-only units on the Library path.
    Hand it another PROJECT's index instead and two things break at once: that
    project's units count as library units, and the DCU fallback switches itself
    off because the name yields no platform -- so used-unit-not-resolvable fires
    on units the compiler resolves perfectly well. A manifest with many project
    sections put a project DB in second place on every single run.
    An explicit `--db <proj> --db <lib>` keeps its documented meaning. }
  Dbs:= ResolveConsumerDbs(AArgs);
  { The library is never the project store: for a --project with no index of
    its own, linting its closure against the library is "0 file(s) scanned", a
    silent zero -- ProjectDb stays '' and the run refuses below. }
  SplitConsumerDbs(AArgs, Dbs, ProjectDb, LibDb);
  InstallFileProfileResolver(AArgs, Dbs, ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''));
  if not AArgs.NoPreprocess then // lane INC3: as in DoLint
    InstallPPUnitSource(ResolveIndexProfile(AArgs.ProjectPath, AArgs.CheckPlatform, ''), [ProjectDb], [LibDb, LintLibraryDb(AArgs)]);
  if (LibDb = '') and (Length(AArgs.DbPaths) > 1) then
    for var D in AArgs.DbPaths do
      if TFile.Exists(D) and (not SameText(ExpandFileName(D), ExpandFileName(ProjectDb))) then
        begin
          LibDb:= D;
          Break;
        end;
  { Last resort: ask the MANIFEST for this run's library index.

    Reached when ResolveConsumerDbs returned no library slot, which happens
    legitimately on `lint-all --db <project>.sqlite`: an explicit --db is honoured
    without modification, by design, so the list is exactly what was asked for and
    carries no library. The checks that want one -- used-unit-not-resolvable's
    DCU fallback, object-leak's ownership test -- would otherwise degrade in
    silence.

    It must resolve through the manifest for the run's OWN platform, never a
    hardcoded path with a fixed platform preference. Two reasons, both already
    paid for once: the shared library folder is a machine-level setting that
    lives in the manifest (and the per-project DBs moved OUT of it in August), and
    handing a Win32 run the Win64 library is the same class of mis-selection that
    made used-unit-not-resolvable fire 99 times on DataCopy. }
  { --library-db none is the caller saying "no library": it beats the manifest, which would
    otherwise answer from a machine-level setting (int3: opaque-to-analysis, which must stay
    silent without a library, fired on any engine whose manifest names one). }
  { 1.45: a named --library-db wins over a second --db and over the manifest, as on `lint`. Until
    1.45 this verb never read it: the run took the manifest's library, or none, and said nothing.
    A named file that does not exist was refused above. }
  if (Length(AArgs.LibraryDbs) > 0) and SameText(AArgs.LibraryDbs[0], 'none') then LibDb:= ''
  else if Length(AArgs.LibraryDbs) > 0 then LibDb:= AArgs.LibraryDbs[0]
  else if LibDb = '' then LibDb:= ResolveLibraryDb(AArgs);
  DropUnreadableLibraryDb(LibDb);
  { int2 1.44.1: Loader2025 gave 3410 findings against 4210 with its library, and said nothing. --library-db none means it. }
  { FIX165 item 3: stderr never carries the JSON, so the warning is said under --quiet and --json too (a scripted run was the one that dropped findings in silence). }
  { v169 TAILS-CODE: "findings that need library types are dropped" was half the truth -- a rule that stands down only
    on a KNOWN non-matching type (dataset-open-without-close) keeps firing on an unknown one (FP-DESCENT). }
  if (LibDb = '') and (Length(AArgs.LibraryDbs) = 0) then
    Writeln(ErrOutput, 'drag-lint: warning: no platform library for this run (drag-lint.json names none for it, no --library-db): ' +
      'a type whose ancestry lives there stays unknown -- rules that need a known type stay silent on it, rules that ' +
      'stand down only on a known type (dataset-open-without-close) still fire. ' +
      'Say --library-db <lib.sqlite>, or --library-db none if that is meant. ' + MissingLibraryHint(AArgs));
  if ProjectDb = '' then
  begin
    EmitStatusLine(AArgs, 'ERROR: no drag-lint index found. Pass --db <index.sqlite> or build the index first.');
    Exit (2 );
  end;

  { Open project store }
  var Timer: ILintPhaseTimer:= NewPhaseTimer(AArgs.Timings,
    if LintNarrowRule(AArgs.Rule + AArgs.RuleList) <> '' then 'no rule of this run needs it' else 'its rules are switched off');
  Prof.Init('lint-all ' + ExtractFileName(ProjectDb), Timer);
  Prof.Phase('open store');
  { READ-ONLY (D24): lint-all reads the index and writes source only (--fix).
    The writable open plus Migrate rewrote the stamp pages on every run --
    measured on a copy of the self index: md5 moved, zero logical change. }
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(ProjectDb, RoOk);
  if not RoOk then Exit(2);
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, ProjectDb, AArgs); { D27: the index's recorded project, not its file name }
  { The library store, opened ONCE per run (it is ~2.2 GB) and consulted for
    symbols a project index cannot contain -- today, whether a constructed type
    descends from TComponent, which is how object-leak tells an owned VCL
    component from a leak.

    Opened but NOT migrated, matching OpenLibraryStores: this is a shared,
    read-mostly index that other runs and the IDE also hold open, and running
    schema migrations on it as a side effect of linting would take a write lock
    on 2.2 GB of someone else's data. A failure here degrades the answer and is
    reported; it never fails the run, because every other check is still valid
    without it. }
  var LibWhy2: string;
  LibStore:= OpenLibraryStoreIfCurrent(LibDb, LibWhy2);
  if LibWhy2 <> '' then
    EmitStatusLine(AArgs, Format('WARNING: %s -- ownership and DCU checks degrade to project-only, and type-name-prefix ancestry falls silent for unresolved ancestors.', [LibWhy2]));
  var NameAnswers: INameAnswers; { 2.10: the files of a project ask for the same names }
  if not AArgs.Fix then
    for var Asked: ISymbolStore in [Store, LibStore] do
      if Supports(Asked, INameAnswers, NameAnswers) then NameAnswers.KeepNameAnswers;
  NameAnswers:= nil;
  Findings:= nil;

  { --project: restrict the whole run to the units this project actually
    compiles. The flag was accepted and did NOTHING measurable before (674
    findings bare, 675 with --project), which is worse than not offering it.

    Why it matters: one folder legitimately holds several projects.
    C:\Projects\DataCopy contains both DataCopy.dproj and SortTest.dproj, so
    reviewing DataCopy meant wading through 93 findings belonging to a different
    program; with the retired units still present, 989 of 1414 findings came from
    source no project compiles. Per-project INDEXING (index --project) already
    solves membership at index time, but it cannot help a shared or folder-scoped
    DB -- and a per-project DB still pulls in the resolved library roots. So the
    filter has to exist on the LINT side too, which is what this is.

    An empty closure means the project file could not be read or declares no
    units; scoping to nothing would report a clean project, so refuse instead. }
  ScopeSet:= nil;
  if AArgs.ProjectPath <> '' then
  begin
    ScopeSet:= BuildProjectFileScope(AArgs);
    if ScopeSet = nil then
    begin
      EmitStatusLine(AArgs, Format('ERROR: --project %s resolved to NO source files. ' +
        'Refusing to lint (an empty scope would report a clean project). Check the path and its uses clause.',
        [AArgs.ProjectPath]));
      Exit(2);
    end;
  end;

  { Enumerate all indexed .pas files from the project store }
  { The lint config is loaded HERE, before enumeration, rather than after it:
    "exclude_paths" is a SCOPE decision (vendored code is not this codebase's
    quality signal for any rule), so an excluded file must never reach the
    scanner, and the banner below must report the count actually scanned. }
  Prof.Phase('enumerate+scope files');
  var Cfg: TLintConfig:= LoadLintConfig(AArgs);
  if not AArgs.Quiet then EmitStatusLine(AArgs, 'lint-all: ' + LintSettingsLine);
  { Ownership is a SCOPE decision, exactly like exclude_paths, so it belongs
    here -- before the scan, so an out-of-scope file never reaches the scanner
    and the banner counts what was actually scanned. }
  var Own: TOwnRoots:= TOwnRoots.Load(LintAnchorDir(AArgs, ProjectDb));
  if Own.Error <> '' then
  begin
    EmitStatusLine(AArgs, 'ERROR: ' + Own.Error);
    Exit(2);
  end;
  { X-10 (INBOX-2026-09-29 item 3): AN UNANCHORED PROJECT INDEX IS LINTED
    UNSCOPED, AND MUST SAY SO. A project DB at an ad-hoc path (no _D-RAG parent,
    no manifest section) gives LintAnchorDir nothing, so ownership filtering is
    off and every closure unit outside the project -- vendored, shared, a
    sibling library -- is reported as the project's own. The count came out
    several times too large with no hint. The project_tag says the DB IS a
    project index, so one NOTE names the skipped scoping and the remedy. A
    folder-scan DB carries no tag and has no project to scope to: silent.
    Guard: DLTester DLT.T4fs8.LintallUnanchoredNote. }
  if (not Own.Active) and (AArgs.ProjectPath = '') then
  begin
    var UnscopedTag: string:= Trim(Store.GetMetaValue(PROJECT_TAG_KEY));
    if UnscopedTag <> '' then
      EmitNoteLine(AArgs, Format('lint-all: NOTE: %s is the index of project %s, but no project folder could be ' +
        'derived for it (no _D-RAG parent, no manifest section), so no ownership scoping was applied -- every ' +
        'indexed unit is reported, third-party ones included. Pass --project <%s.dproj> to scope the run.',
        [ProjectDb, UnscopedTag, UnscopedTag]));
  end;
  FilePaths:= nil;
  var ExcludedCount: Integer:= 0;
  var SkippedThird : TArray<string>:= nil;
  { 1.54 OWNFILTER: ownRoots / excludeRoots first, then the inferred signals; counts what it drops. }
  var OwnSetup: TOwnFilterSetup:= Default(TOwnFilterSetup);
  OwnSetup.Own    := Own;
  OwnSetup.Cfg    := Cfg;
  OwnSetup.ShowAll:= AArgs.LintThirdParty;
  OwnSetup.FixRun := AArgs.Fix;
  for var CopyRow: TProjectCopyRow in Store.GetProjectCopies do { 1.67 COND-SEL: a copy is library code }
    OwnSetup.Copies:= OwnSetup.Copies + [CopyRow.Path];
  var OwnProject: string:= AArgs.ProjectPath;
  if OwnProject = '' then OwnProject:= ManifestProjectFileForDb(ProjectDb);
  if OwnProject = '' then
    for var OwnExt: string in ['.dproj', '.dpr', '.dpk'] do
    begin
      OwnProject:= TPath.Combine(Own.Anchor, ChangeFileExt(ExtractFileName(ProjectDb), OwnExt));
      if TFile.Exists(OwnProject) then Break;
    end;
  { 2.10 LEGACY300: a project with only a .dpr reports the files in its folder and in the --own-root folders }
  var ScopeRefusal: string:= ScopeOldProgram(AArgs, if TFile.Exists(OwnProject) then OwnProject else IndexedProjectFile(ProjectDb), Own, OwnSetup);
  if ScopeRefusal <> '' then
  begin
    EmitStatusLine(AArgs, 'ERROR: ' + ScopeRefusal);
    Exit(2);
  end;
  OwnSetup.Own:= Own;
  var OwnAsked: string:= if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule;
  var OwnKept : TFunc<string, Boolean>:= RuleKeptByRun(AArgs, Cfg, nil);
  SetOwnFilterCallbacks(OwnSetup, OwnProject, OwnAsked, OwnKept);
  var OwnFilter: IOwnFilter:= MakeOwnFilter(OwnSetup);
  var IndexedFiles : Integer:= 0;
  var MissingFiles : Integer:= 0;
  var MissingExample: string:= '';
  if Worker <> nil then FilePaths:= Worker.FilePaths; { the parent has judged and named them }
  for Fid in (if Worker <> nil then nil else Store.GetAllFileIds) do
  begin
    PasPath:= Store.GetFilePath(Fid);
    { .dpr TOO. A program body is Object Pascal and is indexed like any other
      compiled input, but this filter admitted only '.pas', so every rule that
      works on a file was silently skipped for it. Measured 2026-08-16: a real
      bare `except` inside a .dpr produced NO finding, and a two-file project
      reported "1 file(s) scanned" -- the count agreed with the filter, not with
      the project, so nothing looked wrong. The only rule ever seen on a .dpr in
      our own report was unit-not-in-dpr, a PROJECT-level rule that reports AT
      the .dpr without scanning it, which is what made the gap easy to miss.

      .dpr bodies are where Application.CreateForm, initialization order and
      top-level exception handling live -- exactly the code worth linting.
      See docs\INBOX-lint-all-never-scans-dpr-files.md. }
    { Lane INC2: .dpk and .inc too -- every file the indexer parses as Pascal. An
      include is linted from its includer's context (InstallLintIncludeContexts). }
    var Lintable: Boolean:= MatchText(ExtractFileExt(PasPath), ['.pas', '.dpr', '.dpk', '.inc']);
    if IsCSourceInclude(PasPath) then { 2.10 R6: an index made before the walk left such files out }
    begin
      Writeln(ErrOutput, Format('drag-lint: note: %s is C / C++ source, not Delphi: not linted', [PasPath]));
      Continue;
    end;
    var Present : Boolean:= Lintable and TFile.Exists(PasPath);    { 2.5 STALEDBNOTICE25: an indexed file that is gone from disk is not linted -- say how many, never drop it silently }
    if Lintable and (not Assigned(ScopeSet) or ScopeSet.ContainsKey(ScopeKey(PasPath))) then
    begin
      Inc(IndexedFiles);
      if not Present then
      begin
        Inc(MissingFiles);
        if MissingExample = '' then MissingExample:= PasPath;
      end;
    end;
    if Present then
    begin
      { 1.54 OWNFILTER: a file outside --project's closure is the scope filter's business: on a shared index it is
        neither an exclude_paths nor a third-party skip of THIS project }
      if (ScopeSet <> nil) and not ScopeSet.ContainsKey(ScopeKey(PasPath)) then Continue;
      if Cfg.IsPathExcluded(PasPath) then
      begin
        Inc(ExcludedCount);
        OwnFilter.NoteFile(PasPath, srExcludePaths);
        Continue;
      end;
      OwnFilter.NoteFile(PasPath, OwnFilter.Judge(PasPath));
      if OwnFilter.Judge(PasPath) <> srOwn then
        begin
          SkippedThird:= SkippedThird + [PasPath];
          Continue;
        end;
      if not SkipUnreadable(PasPath) then FilePaths:= FilePaths + [PasPath];
    end;
  end;
  { The banner is prose: on --json / --format sarif it belongs on stderr, or the
    document it precedes will not parse (docs\INBOX-lint-all-json-stdout-banner.md). }
  if MissingFiles > 0 then
  begin
    NoteMissingIndexedFiles(MissingFiles, IndexedFiles, MissingExample, ProjectDb);
    Writeln(ErrOutput, MissingIndexedNoticeLine);
    if MissingFiles = IndexedFiles then
    begin
      Writeln(ErrOutput, 'ERROR: lint-all: nothing to lint -- every indexed file is missing on disk; reindex or point --db at the right tree');
      { 2.5 STALEDBNOTICE25B: the early exit still writes the notice row to --notices-file (and to the --json array on --notices-in-findings) }
      var GoneRows: TObjectList<TJSONObject>:= TObjectList<TJSONObject>.Create(True);
      try
        for var GoneRow: TJSONObject in MissingIndexedNoteRows do GoneRows.Add(GoneRow);
        for var MRow: TJSONObject in GoneRows do MarkNoticeRow(MRow);
        var GoneJson: TJSONArray:= TJSONArray.Create;
        try
          for var NRow: TJSONObject in GoneRows do GoneJson.AddElement(NRow.Clone as TJSONObject);
          if AArgs.NoticesFile <> '' then WriteOutputFile(AArgs.NoticesFile, JsonDocText(GoneJson) + sLineBreak);
          if (AArgs.AsJson or SameText(AArgs.Format, 'json')) and AArgs.NoticesInFindings then
          begin
            for var LRow: TJSONValue in GoneJson do (LRow as TJSONObject).RemovePair('kind').Free;
            EmitFindingsDoc(AArgs, JsonDocText(GoneJson));
          end;
        finally
          GoneJson.Free;
        end;
      finally
        GoneRows.Free;
      end;
      Exit(2);
    end;
  end;
  EmitNoteLine(AArgs, Format('lint-all: scanning %d .pas file(s)', [Length(FilePaths)]));
  { E-BIND-STALE-NOTE: the effect and caller rules read call_edges; say when a stale file has none. Stderr, like the freshness note: a --json / sarif stdout stays one document. }
  var EdgelessStale: Integer:= CountStaleFilesWithoutCallEdges(Store, ProjectDb);
  if EdgelessStale > 0 then
    Writeln(ErrOutput, Format('lint-all: %d file(s) have no call edges (stale index): reindex before trusting effect / caller rules', [EdgelessStale]));
  { Say what was skipped. A scope filter that reports nothing is indistinguishable
    from a clean codebase -- the same failure this session hit when a silent
    no-op reindex made a stale-DB run look like a successful one. }
  if ExcludedCount > 0 then
    EmitNoteLine(AArgs, Format('lint-all: %d file(s) skipped by exclude_paths', [ExcludedCount]));
  { A scope filter that reports nothing is indistinguishable from a clean
    codebase. Name what was dropped, grouped, and say how to include it.
    SkipLines is built once (BuildSkippedThirdPartyLines) and reused below by
    the report-writing closure, so the console and the report file cannot
    say different things -- see Fix 1, 2026-08-11 review. }
  var SkipLines: TArray<string>:= BuildSkippedThirdPartyLines(SkippedThird, Own) + LoneProgramNote(OwnSetup.LoneProgram, Own, SkippedThird, OwnFilter.KeptByName);
  for var SkLine: string in SkipLines do EmitNoteLine(AArgs, SkLine);
  for var OwnLine: string in OwnRootsDefaultNote(Own, OwnFilter.KeptOutside) do EmitNoteLine(AArgs, OwnLine);
  if OwnFilter.MalformedNote <> '' then EmitNoteLine(AArgs, OwnFilter.MalformedNote); { 1.54 OWNFILTER: a malformed declaration widened the report }

  { Per-file rules: external .scm rules + all built-in AST checks.

    D17: `--rule X` NARROWS EXECUTION here, as it does in `lint` -- each checker
    runs only when it can emit X (LintRuleWants over the same LINT_GATE_* lists
    `lint` uses), and the .scm pass runs only X's query (TLinter.OnlyRuleId).
    Before, every checker ran for every file and only the REPORT was filtered,
    so a one-rule question cost a whole lint-all. LintNarrowRule is '' for a review-marker
    rule, which is computed from other rules' findings: then the marked rules run too;
    the report is still filtered to AArgs.Rule in FinalizeAndOutput. }
  { v1511 B16: a --rule a,b list (RuleList; main dispatch clears Rule) narrows execution
    too -- before, Nr was '' for a list and every checker ran (520 s vs 3 s on YADF).
    Passes that take ONE id get LintSubRule(Nr, <their ids>). }
  var Asked: string:= if AArgs.RuleList <> '' then AArgs.RuleList else AArgs.Rule;
  var Nr: string:= LintNarrowRule(Asked);
  var Marked: TArray<string>:= if Worker <> nil then Worker.MarkedRules else nil;
  { 2.11: a marker rule judges the findings of the rules the markers of this run name, so those rules run and no other. }
  if (Nr = '') and (Asked <> '') then
  begin
    if Worker = nil then Marked:= MarkedRuleIds(FilePaths);
    Nr:= Asked + ',' + string.Join(',', Marked);
  end;
  var V151Ids: TArray<string>:= TV151Dispatch.RuleIds;
  var V151Wanted: Boolean:= (Length(V151Ids) > 0) and LintRuleWants(Nr, V151Ids);
  var HasConsole: TProgramConsoleProbe:= ProgramConsoleProbe(Store, ProjectDb, AArgs.ProjectPath);
  { One listed v151 id narrows the dispatch to it. Several run in ONE pass with '' (2.9 LINTSPEED29; before, up to ten ids
    took a pass each, and more than ten ran every v151 rule): the keep answer of the context is what narrows them, and the
    dispatcher does not call a lane that has none of them. The report keeps the listed ids only (RuleList). }
  var V151Nr: string:= if NamesNotice(Nr) then '' else LintSubRule(Nr, V151Ids);
  if not AArgs.NoPreprocess then InstallLintIncludeContexts(Store, FilePaths, AArgs.ProjectPath);
  { PF E-LINTALL-SLOWER: which OFF flow passes this run keeps, read once for the per-file loop.
    2.1 N26: the marker scan reads and lower-cases EVERY file of the run (about 14 s on a 600-unit
    client); FilePaths is fixed from here on and nothing below edits a source before
    FinalizeAndOutput, so the class-metrics and taint gates reuse this one scan.
    2.9 LINTSPEED29: a marker can only keep a rule the filter drops, so a narrowed run whose rules are all kept
    does not look for them. And the answer covers the --rule list: what is not listed is not computed. }
  var RunMarked: TArray<string>:= if (Worker <> nil) or (Marked <> nil) then Marked else if AllKept(Nr, OwnKept) then nil else MarkedRuleIds(FilePaths);
  var FlowKeep: TFunc<string, Boolean>:= NarrowedKeep(Nr, RuleKeptByRun(AArgs, Cfg, RunMarked));
  DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.ResetRuleCounters; { 2.5 PROFILECERT26: per-run rule-work counters }
  DRagLint.Diagnostics.AstChecks.TAstChecker.ResetTypeAwareCounters;
  V151Wanted:= V151Wanted and LintGateOpen(Nr, FlowKeep, V151Ids); { TAILS168: every v151 id dropped -> no dispatch }
  { DEC-13: lint-all listens for a maintenance stand-down; the scan stops between files.
    1.52 B17: --no-stand-down keeps a measurement run whole -- no channel, so BatchStandDownTaken stays False. }
  if not AArgs.NoStandDown and (Worker = nil) then BatchChannelOpen('lint-all', TArray<string>.Create(ExpandFileName(ProjectDb)), DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, IsMachineReadableOutput(AArgs));
  var LintStoodAt: Integer:= -1;
  var LintDelayMs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS'), 0);
  Prof.Phase(Format('per-file scan (%d files)', [Length(FilePaths)]));
  Linter:= DRagLint.Lint.Linter.TLinter.Create(AArgs.RulesDir);
  Linter.OnlyRuleId:= Nr;
  { DISABLEFIX-167: --disable narrows execution too; 2.9: so does the OFF state of a query rule }
  Linter.DisabledRuleIds:= Cfg.ExplicitlyDisabledIds + QueryRulesLeftOff(AArgs, Cfg, Linter.DefaultDisabledRuleIds, RunMarked);
  Linter.CompoundBodiesOnly:= SameText(Cfg.RuleParam(RULE_MISSING_BEGIN_END, PARAM_BODIES, ''), BODIES_COMPOUND);
  Linter.ManyFiles:= Nr = ''; { 2.0 LINTSPEED: merged .scm queries; a run narrowed to a few rules has nothing to merge }
  { exception-class-unit stage 1. Empty unless the lint config carries an
    "exceptions" block with a "unit" key; empty means the harvest never runs. }
  Linter.ExceptionsUnit:= Cfg.ExceptionsUnit;
  var QueryWanted: Boolean:= Linter.WantsPascal; { 2.9: a query rule is among the rules of the run }
  var ScanIdle: Boolean:= False;                { 2.9: the first file showed that no rule of the run is a per-file one }
  FillChar(GScanT, SizeOf(GScanT), 0);
  FillChar(GScanN, SizeOf(GScanN), 0);
  FillChar(GScanRan, SizeOf(GScanRan), 0);
  GScanAppend:= 0;
  { PF2 (150): unit-missing-from-uses' store-wide bound-ref memo, owned by this run }
  var MissingMemo: TMissingUsesMemo:= TMissingUsesMemo.Create;
  var MissingLookups, MissingReads: Int64;
  { Scaled to LINTALL_SCAN_PCT, not 100: the scan is not the whole run, and reporting 100 here is what made the bar sit still. }
  var ScanProgress: TProc<Integer, string>:= ScanProgressLines(AArgs.Quiet or SameText(AArgs.Format, 'sarif') or (Worker <> nil), Length(FilePaths), LINTALL_SCAN_PCT);
  var Pooled: TPooledScan:= Default(TPooledScan);
  var Counterpart: ISymbolStore:= nil;
  var DprLibRoots: TArray<string>:= nil;
  var DprRootsKnown: Boolean:= True;
  { v151 lane FRAME: the v151 rule lanes' project-wide checks, once per run. }
  var V151ProjectFindings: TFunc<TArray<TLintFinding>>:= function: TArray<TLintFinding>
    begin
      Result:= nil;
      { 1.52 BK-XPROJ: the sibling resolver + lister reach the project-wide v151/v152 checks
        (member-could-be-private judges a unit other projects compile through TSharedScope). }
      var V151SibKeep : TList<ISymbolStore>:= TList<ISymbolStore>.Create;
      var V151SibOwned: TObjectList<TObject>:= TObjectList<TObject>.Create(True);
      try
        var PCtx: TV151ProjectCtx:= TV151ProjectCtx.Make(Store, LibStore, Cfg, V151Nr, FilePaths, AArgs.ProjectPath);
        PCtx.SiblingStore:= MakeSiblingStoreResolver(AArgs, V151SibKeep, V151SibOwned);
        PCtx.SiblingNames:= MakeSiblingProjectLister(AArgs);
        PCtx.LibraryRoots:= DprLibRoots;
        var ListKept: TFunc<string, Boolean>:= NarrowedKeep(Nr, OwnKept);
        PCtx.RuleKept:= function(const AId: string): Boolean begin Result:= ListKept(AId); end;  { FIX165 item 4: Wants honours the config + --rule / --enable / --disable }
        PCtx.KeptInFullRun:= OwnKept;
        PCtx.ProgramHasConsole:= HasConsole;  { 1.54.1 INT: the cross-unit ui-call pass asks the program too }
        PCtx.CounterpartStore:= Counterpart;  { 1.69 SONAR-4 (G-71): sent-not-handled; nil without --counterpart-db }
        if V151Wanted then  { both callers ask it too; here it holds for any caller }
          for var PF: TLintFinding in TV151Dispatch.CheckProject(PCtx) do
            if DprRootsKnown or not SameText(PF.RuleId, 'unit-not-in-dpr') then Result:= Result + [PF];
      finally
        V151SibKeep .Free;
        V151SibOwned.Free;
      end;
      if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then  { 1.68 LINTPERF3: the lanes of this pass }
        for var PLine: string in TV151Dispatch.ProfileLines({AProject=}True, V151_PROFILE_TOP) do Writeln(ErrOutput, '    v151 lane ' + PLine);
    end;
  { 2.12: a project-wide pass by its name, in this process or in a scan process }
  var PassFindings: TFunc<string, TArray<TLintFinding>>:= function(AName: string): TArray<TLintFinding>
    begin
      if SameText(AName, PHASE_V151_PROJECT) then Exit(V151ProjectFindings());
      if SameText(AName, PHASE_CLASS_METRICS) then
        Exit(DRagLint.Lint.ClassMetrics.TClassMetrics.Run(Store, Cfg, LintSubRule(Nr, LINT_GATE_CLASS_METRICS), {AOnlyFileId=}0, FlowKeep));
      if SameText(AName, PHASE_DUPLICATE_CODE) then
        Exit(DRagLint.Diagnostics.CloneChecks.TCloneChecker.CheckProject(FilePaths,
          Cfg.ThresholdFor('duplicate-code', DRagLint.Diagnostics.CloneChecks.DUPLICATE_CODE_MIN_TOKENS)));
      if SameText(AName, PHASE_TAINT) then Exit(TaintFindings(Store, LibStore, Cfg, Nr));
      if SameText(AName, PHASE_INTERFACE_CYCLES) then Exit(DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles(FilePaths));
      if SameText(AName, PHASE_MISSING_DOC) then Exit(DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc(Store));
      if not SameText(AName, PHASE_PROJECT_RULES) then raise EArgumentException.Create('no pass ' + AName);
      var OptIn: TArray<string>;
      var Rules: string;
      ProjectRulesWanted(AArgs, Cfg, Nr, FlowKeep, OptIn, Rules); { asked before this pass was begun: it is wanted }
      Result:= ProjectRuleFindings(AArgs, Cfg, Store, LibStore, Counterpart, OptIn, Rules);
    end;
  var ScanList: TList<TLintFinding>:= TList<TLintFinding>.Create; { v165 LAZYQ: see the join after the loop }
  try
    { 2.9 --jobs: other processes scan the files, and what they found is taken over here; the loop below then has none }
    var JobsNote: string:= '';
    var Jobs: Integer:= if Worker <> nil then 1 else LintJobsFor(AArgs, Length(FilePaths), JobsNote);
    if JobsNote <> '' then Writeln(ErrOutput, JobsNote);  // dl:ok writeln-in-source@baaf -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
    var Feed: IScanFeed:= if Worker <> nil then Worker else FilesInOrder(if Jobs > 1 then 0 else Length(FilePaths));
    if Worker <> nil then
    begin
      Counterpart:= OpenCounterpartStore(AArgs);
      Worker.StartScan(ScanList, Linter);
      Worker.DoPhases(function(AName: string): TArray<TLintFinding>
        begin
          Sleep(LintDelayMs); { test seam, as for a file }
          { an error here gives the pass back to the parent, which then knows no folders either }
          if SameText(AName, PHASE_V151_PROJECT) and LintRuleWants(Nr, ['unit-not-in-dpr']) then DprLibRoots:= UnitNotInDprRootsOf(AArgs, ProjectDb);
          Result:= PassFindings(AName);
        end);
    end;
    if Jobs > 1 then
    begin
      { the same questions as at these phases below, without the rule guard }
      var Plan: TScanPlan:= Default(TScanPlan);
      Plan.FilePaths  := FilePaths;
      Plan.MarkedRules:= RunMarked;
      var OptInAsked: TArray<string>;
      var RulesAsked: string;
      if ProjectRulesWanted(AArgs, Cfg, Nr, FlowKeep, OptInAsked, RulesAsked) then Plan.Phases:= Plan.Phases + [PHASE_PROJECT_RULES];
      { they are taken in this order, so the long ones come first }
      if V151Wanted then Plan.Phases:= Plan.Phases + [PHASE_V151_PROJECT];
      if LintRuleWants(Nr, LINT_GATE_CLASS_METRICS) then Plan.Phases:= Plan.Phases + [PHASE_CLASS_METRICS];
      if LintRuleWants(Nr, ['duplicate-code']) and Cfg.IsEnabled('duplicate-code') then Plan.Phases:= Plan.Phases + [PHASE_DUPLICATE_CODE];
      if LintRuleWants(Nr, LINT_GATE_TAINT) and TaintWanted(FlowKeep) then Plan.Phases:= Plan.Phases + [PHASE_TAINT];
      if LintRuleWants(Nr, ['interface-reference-cycle']) then Plan.Phases:= Plan.Phases + [PHASE_INTERFACE_CYCLES];
      if LintRuleWants(Nr, ['missing-doc']) then Plan.Phases:= Plan.Phases + [PHASE_MISSING_DOC];
      Pooled:= ScanInProcesses(Jobs, Plan, ScanList, Linter, Timer, procedure(ADone: Integer; ALast: string)
        begin
          BeatProgress(ADone, Length(FilePaths));
          ScanProgress(ADone, ALast);
        end);
      if (Pooled.Error <> '') and (AArgs.JobsText = '') then
      begin
        { nobody asked for processes: this one does the run, as if there had been none; nothing of theirs has been taken over }
        Writeln(ErrOutput, 'lint-all: note: ' + Pooled.Error + '; one process does the whole run.');  // dl:ok writeln-in-source@48f7 -- REVIEWED 2026-12-27 R8: as JobsNote above
        Pooled:= Default(TPooledScan);
        Jobs:= 1;
        Feed:= FilesInOrder(Length(FilePaths));
      end
      else if Pooled.Error <> '' then
      begin
        EmitStatusLine(AArgs, 'ERROR: lint-all --jobs: ' + Pooled.Error + sLineBreak + 'Nothing is reported. Without --jobs one process does the whole run.');
        Exit(2);
      end;
    end;
    if Jobs > 1 then
    begin
      LintStoodAt:= Pooled.StoppedAt;
      ScanIdle   := not Pooled.AnyRule;
      GScanAppend:= Pooled.AppendTicks;
      for var Slot: Integer:= 0 to High(Pooled.Slots) do
      begin
        GScanT[Slot]  := Pooled.Slots[Slot].Ticks;
        GScanN[Slot]  := Pooled.Slots[Slot].Files;
        GScanRan[Slot]:= Pooled.Slots[Slot].Ran;
      end;
    end;
    { 2.17: the files only read sources, so the trees of called units may outlive the file that asked }
    TAstParseCache.KeepCallees(CALLEE_TREES_KEPT_BYTES);
    while Feed.Next(FileIdx) do
    begin
      if LintDelayMs > 0 then Sleep(LintDelayMs); { test seam, see DLTester DLT.T4fs6.ControlChannelGuard }
      if BatchStandDownTaken then
      begin
        LintStoodAt:= FileIdx;
        Break;
      end;
      PasPath:= FilePaths[FileIdx];
      BeatProgress(FileIdx + 1, Length(FilePaths)); { 1.40 heartbeat }
      try
        { Progress output (throttled by percentage) }
        ScanProgress(FileIdx + 1, PasPath);
        { v12 (M1): the precise store-path string-equality built-in (in CheckTypeAware
          below) supersedes the broad .scm rule when a store is present -- drop the
          .scm findings so we don't double-report and so its type-blind FPs are gone. }
        if ScanIdle then
        begin
          TSourceFile.ReadAllBytes(PasPath); { a file that cannot be read is named in every run }
          Continue;
        end;
        var ScanFid: Int64:= if Store <> nil then Store.FindFileIdByPath(PasPath) else 0; { 2.0 LINTSPEED: one lookup per file, every check below takes it }
        GScanTgt := ScanList;               { B2 attribution -- see ScanAdd }
        GScanPrev:= TStopwatch.GetTimeStamp;
        { 2.7: a checker that raises is named and left out; the pass goes on behind it (TRuleGuard). }
        var Guard: TRuleGuard:= TRuleGuard.Start(PasPath);
        while Guard.NextPass do
        try
        if Guard.Open(['query rules'], QueryWanted, {ASelfGuarded=}True) then
        begin
        var LintF: TArray<TLintFinding>;
        var QueryOracle: ITypeOracle:= nil;
        if Store <> nil then QueryOracle:= CreateStoreTypeOracle(Store, ScanFid, LibStore); { O2 (1.45) }
        var QueryScope:= TQueryTypeOracleScope.Create(QueryOracle);
        try
          LintF:= Linter.LintFile(PasPath);
        finally
          QueryScope.Free;
        end;
        if Store <> nil then
        begin
          var KeptSE: TArray<TLintFinding>;
          for var LF in LintF do
            if not SameText(LF.RuleId, 'string-equality-comparison') then KeptSE:= KeptSE + [LF];
          LintF:= KeptSE;
          { R11: drop concat-in-loop on a proven non-string target, as lint and the LSP do. }
          LintF:= DRagLint.Diagnostics.AstChecks.TAstChecker.DropNonStringConcat(PasPath, Store, ScanFid, LintF);
        end;
        ScanAdd( 0, LintF);
        end;
        if GateDue(Guard, Nr, FlowKeep, ['unused-local']) then
          ScanAdd( 1, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals        (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['syntax-error']) then
          ScanAdd( 2, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSyntaxErrors        (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['unbalanced-begin-end']) then
          ScanAdd( 3, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnbalancedBeginEnd  (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['raise-in-finally']) then
          ScanAdd( 4, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckRaiseInFinally      (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['code-after-exit']) then
          ScanAdd( 5, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCodeAfterExit       (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['control-flow-in-finally']) then
          ScanAdd( 6, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckControlFlowInFinally(PasPath));
        ScanMark(7);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_ROUTINE_METRICS) then
          for F in RoutineMetricFindings(PasPath, 'method-too-long', Cfg) do ScanList.Add(F);
        ScanMark(8);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_TYPE_AWARE) then
          for F in DRagLint.Diagnostics.AstChecks.TAstChecker.CheckTypeAware(PasPath, Store, ScanFid, LibStore, FlowKeep) do { v11 (M1): exact type resolution; 2.5 PROFILECERT26: a dropped id's branch is not computed }
            ScanList.Add(F);
        ScanMark(9);
        if GateDue(Guard, Nr, FlowKeep, ['firedac-open-execsql-mismatch']) then
          ScanAdd(10, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFireDacSqlMismatch       (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['unprotected-object-free']) then
          ScanAdd(11, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnprotectedFree          (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['use-after-free']) then
          ScanAdd(12, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUseAfterFree             (PasPath, Store, LibStore));
        if GateDue(Guard, Nr, FlowKeep, ['ui-access-in-thread']) then
          ScanAdd(13, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUiThread                 (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['global-form-variable']) then
          ScanAdd(14, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckGlobalFormVars           (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['mutable-global-variable']) then
          ScanAdd(15, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckMutableGlobalVars        (PasPath, Store, ScanFid));
        if GateDue(Guard, Nr, FlowKeep, ['separate-query-from-modifier']) then
          ScanAdd(16, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSeparateQueryFromModifier(PasPath)); { v0.83: CQS (OFF) }
        if GateDue(Guard, Nr, FlowKeep, ['unsafe-shellexecute']) then
          ScanAdd(17, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckShellExec                (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['path-traversal']) then
          ScanAdd(18, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckPathTraversal            (PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['hardcoded-absolute-path']) then
          ScanAdd(19, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckHardcodedPath            (PasPath, Store)); { hardcoded-absolute-path: sink-anchored, replaces the retired .scm }  // dl:ok magic-literal@3cff -- the slot number of the fixed order of the checks, as in every line beside it
        if GateDue(Guard, Nr, FlowKeep, ['loop-executes-at-most-once']) then
          ScanAdd(20, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckLoopAtMostOnce           (PasPath));
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_FORMAT_CALL) then
          for F in DRagLint.Diagnostics.AstChecks.TAstChecker.CheckFormatCall(PasPath, Store) do ScanList.Add(F);
        ScanMark(21);
        if GateDue(Guard, Nr, FlowKeep, ['try-except-swallowed']) then
          ScanAdd(22, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckSwallowedExcept(PasPath));
        if GateDue(Guard, Nr, FlowKeep, ['dataset-open-without-close']) then
          ScanAdd(23, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckDatasetOpen    (PasPath, Store, ScanFid, LibStore));  // dl:ok large-magic-number@7909 -- REVIEWED 2026-11-06: the scan-slot number and threshold default every sibling call on this list spells inline; this wave only added an argument; REVIEWED 2026-12-20 v200 LINTSPEED: re-stamped, the line only takes the file id from ScanFid now
        if GateDue(Guard, Nr, FlowKeep, ['criticalsection-not-released']) then
          ScanAdd(24, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckCriticalSection(PasPath, Store, ScanFid, LibStore));
        if GateDue(Guard, Nr, FlowKeep, ['too-many-exit-points']) then
          ScanAdd(25, RoutineMetricFindings(PasPath, 'too-many-exit-points', Cfg));  // dl:ok large-magic-number@0d24 -- REVIEWED 2026-10-18 profiler scan-slot id of the ScanAdd table, not a quantity
        if GateDue(Guard, Nr, FlowKeep, ['stat-gated-destructive']) then
          ScanAdd(25, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckStatGatedDestructive(PasPath)); { stat-gated-destructive: both verbs build their rule lists separately -- see the note at the top of DoLint }
        if GateDue(Guard, Nr, FlowKeep, ['cyclomatic-complexity']) then
          ScanAdd(26, RoutineMetricFindings(PasPath, 'cyclomatic-complexity', Cfg));  // dl:ok large-magic-number@1efd -- REVIEWED 2026-10-18 profiler scan-slot id of the ScanAdd table, not a quantity
        if GateDue(Guard, Nr, FlowKeep, ['cognitive-complexity']) then
          ScanAdd(27, RoutineMetricFindings(PasPath, 'cognitive-complexity', Cfg));  // dl:ok large-magic-number@283d -- REVIEWED 2026-10-18 profiler scan-slot id of the ScanAdd table, not a quantity
        if GateDue(Guard, Nr, FlowKeep, ['virtual-method-in-constructor']) then
          ScanAdd(28, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckVirtualInConstructor(PasPath, Store, ScanFid)); { v12 (M1): cross-unit }  // dl:ok magic-literal@7458 -- the slot number of the fixed order of the checks, as in every line beside it
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_FLOW) then
          ScanAdd(29, DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check(PasPath, Store, ScanFid, LibStore, FlowKeep, Cfg.ThresholdFor('case-else-assumed-exhaustive', 0) <> 0)); { M2: flow checks, store-exact managed types, ownership via library store }  // dl:ok large-magic-number@e1f0 -- REVIEWED 2026-11-08 profiler scan-slot id of the ScanAdd table, not a quantity; REVIEWED 2026-12-20 v200 LINTSPEED: re-stamped, the line only takes the file id from ScanFid now; REVIEWED 2026-12-23 DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
        { with-hides-outer-symbol: the SAME library store, and it is not
          optional here -- the owner's own case (Width/Height on a form)
          lives on TCustomForm, which no project index can resolve. }
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_WITH_HIDING) then
          ScanAdd(30, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckWithHiding(PasPath, Store, LibStore, ScanFid));
        if GateDue(Guard, Nr, FlowKeep, ['enum-bare-read-scoped']) then { X4 }
          ScanAdd(31, DRagLint.Diagnostics.AstChecks.TAstChecker.CheckEnumBareReadScoped(PasPath, Store, ScanFid));  // dl:ok large-magic-number@0658 -- profiler scan-slot id of the ScanAdd table, not a quantity; REVIEWED 2026-12-20 v200 LINTSPEED: re-stamped, the line only takes the file id from ScanFid now
        if GateDue(Guard, Nr, FlowKeep, [MISSING_USES_RULE]) then
          for F in TMissingUsesChecker.Check(PasPath, Store, ScanFid, [Store, LibStore], MissingMemo) do ScanList.Add(F);
        ScanMark(32);
        if GateDue(Guard, Nr, FlowKeep, [ENUM_ORDINAL_CAST_RULE]) then { B-ENUM }
          for F in TEnumOrdinalCastChecker.Check(PasPath, Store, ScanFid) do ScanList.Add(F);
        ScanMark(33);  // dl:ok large-magic-number@0301 -- REVIEWED 2026-11-09 PF2: profiler scan-slot id of the SCAN_NAMES table, not a quantity
        { v0.68: naming-convention prefix rules (store-optional; store enables exception-ancestry sub-check, + library store continues the chain) }
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_NAMING) then
          for F in DRagLint.Diagnostics.NamingChecks.TNamingChecker.Check(PasPath, Cfg.Naming, Store, ScanFid, LibStore) do ScanList.Add(F);
        ScanMark(34);  // dl:ok large-magic-number@6e09 -- REVIEWED 2026-11-09 PF2: profiler scan-slot id of the SCAN_NAMES table, not a quantity
        { v0.68: dead-code checks (unused-parameter, identical-then-else, referenced-never-set);
          v0.70-72: + redundant-parens/commented-out-code/function-result-ignored + #5/#6/#7 rules }
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_DEAD_CODE) then
          for F in DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.Check(
            PasPath, Cfg.ThresholdFor('case-with-too-few-branches', 2), Cfg.ThresholdFor('boolean-expression-complexity', 4), Cfg.ThresholdFor('unit-too-large', 2000),  // dl:ok large-magic-number@489a -- REVIEWED 2026-12-03 INT-165: catalog default thresholds passed through ThresholdFor (the config overrides them)
            Cfg.ThresholdFor('message-chain', 4), Store, ScanFid, LibStore, Cfg.ThresholdFor('unused-parameter-skip-empty-body', 1) <> 0, FlowKeep) do ScanList.Add(F); { 2.5 PROFILECERT26 }
        ScanMark(35);  // dl:ok large-magic-number@4d39 -- REVIEWED 2026-12-09 LINTPERF3: profiler scan-slot id of the SCAN_NAMES table, not a quantity; REVIEWED 2026-12-15 v169 INT-ROLL7: SCAN_NAMES slot id, checked against the table
        { Clippy-parity wave (L0): the seven new per-file checker units. }
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_CONTROL_FLOW) then
          for F in DRagLint.Diagnostics.ControlFlowChecks.TControlFlowChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_EXPR) then
          for F in DRagLint.Diagnostics.ExprChecks.TExprChecker.Check(PasPath, Cfg, Store, ScanFid, LibStore) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_DECL) then
          for F in DRagLint.Diagnostics.DeclChecks.TDeclChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_SIZE) then
          for F in DRagLint.Diagnostics.SizeChecks.TSizeChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_CONCURRENCY) then
          for F in DRagLint.Diagnostics.ConcurrencyChecks.TConcurrencyChecker.Check(PasPath, Cfg, Store, ScanFid, LibStore) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_DISALLOWED) then
          for F in DRagLint.Diagnostics.DisallowedChecks.TDisallowedChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_MODERNIZE) then
          for F in DRagLint.Diagnostics.ModernizeChecks.TModernizeChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_PP) then
          for F in DRagLint.Diagnostics.PpChecks.TPpChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        { Gap-rules wave (G0): the five new per-file checker units. }
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_OWNERSHIP) then
          for F in DRagLint.Diagnostics.OwnershipChecks.TOwnershipChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_BOUNDS_NIL) then
          for F in DRagLint.Diagnostics.BoundsNilChecks.TBoundsNilChecker.Check(PasPath, Cfg, Store, ScanFid,
            LintGateOpen(Nr, FlowKeep, ['fixed-array-counter-unchecked'])) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_EXCEPTION_THREAD) then
          for F in DRagLint.Diagnostics.ExceptionThreadChecks.TExceptionThreadChecker.Check(PasPath, Cfg, Store, ScanFid, LibStore) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_DECL_PARITY) then
          for F in DRagLint.Diagnostics.DeclParityChecks.TDeclParityChecker.Check(PasPath, Cfg, Store, ScanFid, LibStore) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_PARITY_EXT) then
          for F in DRagLint.Diagnostics.ParityExtChecks.TParityExtChecker.Check(PasPath, Cfg, Store, ScanFid) do ScanList.Add(F);
        if GateDue(Guard, Nr, FlowKeep, LINT_GATE_LIFETIME_SHAPE) then
          for F in TLifetimeShapeChecker.Check(PasPath, Store, ScanFid,
              (Nr = IDENTIFIER_CASE_MISMATCH_RULE) or Cfg.IsNamedByRun(IDENTIFIER_CASE_MISMATCH_RULE)) do ScanList.Add(F);
        ScanMark(36);  // dl:ok large-magic-number@e974 -- REVIEWED 2026-12-09 LINTPERF3: profiler scan-slot id of the SCAN_NAMES table, not a quantity; REVIEWED 2026-12-15 v169 INT-ROLL7: SCAN_NAMES slot id, checked against the table
        { v151 lane FRAME: the v151 rule lanes, per file (same hook as DoLint). }
        if Guard.Open(V151Ids, V151Wanted, {ASelfGuarded=}True) then
          begin
            GScanDue:= True;
            var FileCtx: TV151FileCtx:= TV151FileCtx.Make(PasPath, Cfg, Store, ScanFid, LibStore, V151Nr);
            FileCtx.Keep:= FlowKeep; { 2.4 PROFILECERT24: a lane skips an id the run's filter drops }
            FileCtx.Narrowed:= Nr <> '';
            FileCtx.ProgramHasConsole:= HasConsole;
            ScanList.AddRange(TV151Dispatch.CheckFile(FileCtx));
          end;
        ScanMark(37);  // dl:ok large-magic-number@96e9 -- REVIEWED 2026-11-09 PF2: profiler scan-slot id of the SCAN_NAMES table, not a quantity; REVIEWED 2026-12-15 v169 INT-ROLL7: SCAN_NAMES slot id, checked against the table
        except
          on E: Exception do Guard.Failed(E);
        end;
        ScanIdle:= not Guard.AnyOpened;
      except
        on E: EIndexTooOld do raise; { every file would be skipped for it: say it once and report nothing }
        on ESettingsUnreadable do raise; { an ESourceUnreadable, but it ends the run }
        on ESourceUnreadable do ; { 2.7 LOCK27: the reader has named the file }  // dl:ok empty-on-handler@b304 -- REVIEWED 2026-12-25: the shared reader has already named the file and set the exit code
        on E: Exception do NoteRuleSkipped(['every rule'], PasPath, E); { outside every gate: the file has no findings at all }
      end; // try
      { Free cached tree for this file before moving to the next }
      DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear;
    end; // for
    TAstParseCache.KeepCallees(0);
    if Worker <> nil then
    begin
      var Slots: TArray<TShardSlot>;
      SetLength(Slots, SCAN_SLOTS);
      for var Slot: Integer:= 0 to SCAN_SLOTS - 1 do
      begin
        Slots[Slot].Ticks:= GScanT[Slot];
        Slots[Slot].Files:= GScanN[Slot];
        Slots[Slot].Ran  := GScanRan[Slot];
      end;
      { the same question as at the doc-drift phase below, without the rule guard of the parent }
      if LintRuleWants(Nr, LINT_GATE_DOC_DRIFT) and LintGateOpen(Nr, FlowKeep, LINT_GATE_DOC_DRIFT) then Worker.ScanDocs(Store, DocRenderOptionsFor(AArgs, ProjectDb));
      Worker.Finish(Slots, GScanAppend, not ScanIdle);
      Exit(0);
    end;
    { v165 LAZYQ: the scan collects into a TList and joins Findings ONCE, in the same order. Appending
      to the growing array per finding (and per check) copied it every time -- quadratic in the
      finding count, the bulk of the 36+ min self-tree lint-all (INBOX-lint-all-self-slow). }
    Findings:= Findings + ScanList.ToArray;
    { AFTER the loop and BEFORE the linter dies. A class's message routinely
      lives in a different unit from the bare raise, so this cannot be done
      per-file; and Linter.Free below is long before FinalizeAndOutput, so it
      cannot be done there either. No-op unless the project opted in. }
    Linter.EnrichExceptionFindings(Findings);
    { Same reason, same place: the catalogue's own off-by-default set has to be
      read while the linter is alive. `lint` honours it (DoLint captures it at
      the head of its own run), lint-all did NOT -- it passed a HAND-WRITTEN
      literal below, so a rule marked "enabled": false in a sidecar was obeyed
      by one verb and ignored by the other.

      Zero shipped rules use that key today, which is exactly why this went
      unnoticed: it explains 0 findings now and would have split the verbs on
      the FIRST rule anyone opted out of. Folded in rather than transcribed --
      a second hand-written list is the disease, not the cure. }
    ScmDefOff:= Linter.DefaultDisabledRuleIds;
  finally
    Linter.Free;
    MissingLookups:= MissingMemo.Lookups;
    MissingReads  := MissingMemo.StoreReads;
    MissingMemo.Free;
    GScanTgt:= nil; { the list dies below; ScanAdd must not see it again }
    ScanList.Free;
  end; // try
  Timer.Due((Length(FilePaths) = 0) or not ScanIdle);
  for var Slot: Integer:= 0 to SCAN_SLOTS - 1 do Timer.AddCheck(SCAN_LABELS[Slot], GScanT[Slot] / TStopwatch.Frequency, GScanRan[Slot]);
  if LintStoodAt >= 0 then
  begin
    var Stopped: string:= Format('stopped by a maintenance stand-down after %d of %d file(s) -- PARTIAL result (project-wide rules not run); re-run to complete.', [LintStoodAt, Length(FilePaths)]);
    Writeln(ErrOutput, 'lint-all: ' + Stopped);
    { 2.15: no finding so far was [ ], the same document as that of a clean run }
    var StopRows: TObjectList<TJSONObject>:= StoppedRunNotices(Stopped);
    try
      if AArgs.NoticesFile <> '' then WriteOutputFile(AArgs.NoticesFile, PartialFindingsJson(nil, StopRows) + sLineBreak);
      { v210 TAILS21B: --json / --format json|sarif kept printing the partial findings as TEXT lines here }
      if SameText(AArgs.Format, 'sarif') then
        EmitFindingsDoc(AArgs, SarifWithNotifications(DRagLint.Output.Sarif.TSarifWriter.ToJson(Findings, VERSION, SarifMetaLookup(AArgs.RulesDir)), StopRows))
      else if IsMachineReadableOutput(AArgs) then
        EmitFindingsDoc(AArgs, PartialFindingsJson(Findings, StopRows))
      else
        for F in Findings do Writeln(Format('%s:%d:%d  [%s] %s: %s', [F.FilePath, F.StartLine, F.StartCol, F.Severity, F.RuleId, F.Message]));
    finally
      StopRows.Free;
    end;
    Exit(CONTROL_EXIT_STOOD_DOWN);
  end;  { SESSION 25 B2 attribution -- see ScanAdd. Slots are listed in execution
    order and named for the routine that owns them, so a hot slot names the code
    to open rather than a rule id that may come from several. }
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
  begin
    var ScanTot: Int64:= 0;
    for var K:= 0 to SCAN_SLOTS - 1 do Inc(ScanTot, GScanT[K]);
    Writeln(ErrOutput, Format('  PER-FILE SCAN BREAKDOWN (%d file(s))', [Length(FilePaths)]));
    { Sorted by cost: the whole point is to see the head of the distribution, and
      31 rows in source order buries it. }
    var Ord: TArray<Integer>:= nil;
    for var K:= 0 to SCAN_SLOTS - 1 do Ord:= Ord + [K];
    for var A:= 0 to High(Ord) do
      for var B:= A + 1 to High(Ord) do
        if GScanT[Ord[B]] > GScanT[Ord[A]] then
        begin
          var Tmp: Integer:= Ord[A];
          Ord[A]:= Ord[B];
          Ord[B]:= Tmp;
        end;
    for var K in Ord do
      if GScanT[K] > 0 then
        Writeln(ErrOutput, Format('    %-28s %9.4f s  (%d file(s), %.2f ms/file)',
          [SCAN_NAMES[K], GScanT[K] / TStopwatch.Frequency, GScanN[K],
           GScanT[K] * 1000 / (TStopwatch.Frequency * Max(1, GScanN[K]))]));
    for var PLine: string in TV151Dispatch.ProfileLines({AProject=}False, V151_PROFILE_TOP) do  { 1.68 LINTPERF3: the V151Dispatch.CheckFile row by lane }
      Writeln(ErrOutput, '      v151 lane ' + PLine);
    Writeln(ErrOutput, Format('    v151 keep-filter: %d rule request(s) skipped', [V151KeepDropped])); { 2.4 PROFILECERT24 }
    { 2.5 PROFILECERT26: the dead-code and type-aware ids whose work ran, with the files it ran on }
    for var CkId: string in LINT_GATE_DEAD_CODE do
      if DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.RuleEnteredFiles(CkId) > 0 then
        Writeln(ErrOutput, Format('      checker-rule dead-code/%s entered on %d file(s)', [CkId, DRagLint.Diagnostics.DeadCodeChecks.TDeadCodeChecker.RuleEnteredFiles(CkId)]));
    for var CkId: string in LINT_GATE_TYPE_AWARE do
      if DRagLint.Diagnostics.AstChecks.TAstChecker.TypeAwareRuleEnteredFiles(CkId) > 0 then
        Writeln(ErrOutput, Format('      checker-rule type-aware/%s entered on %d file(s)', [CkId, DRagLint.Diagnostics.AstChecks.TAstChecker.TypeAwareRuleEnteredFiles(CkId)]));
    Writeln(ErrOutput, Format('    %-28s %9.4f s  <-- the quadratic accumulation, measured at last',
      ['(Findings append)', GScanAppend / TStopwatch.Frequency]));
    Writeln(ErrOutput, Format('      %-26s %d bound-ref lookup(s), %d store read(s)',
      ['missing-uses memo', MissingLookups, MissingReads]));
    { The .scm slot split into its two halves. Only the PARSE half could be
      recovered by sharing TAstParseCache with the AST checks (TLinter builds its
      own parser, so every file is parsed twice) -- the query half would remain
      whatever it is. Printing both is what stops that being guessed. }
    Writeln(ErrOutput, Format('      %-26s %9.4f s  (%d file(s), %.2f ms/file)',
      ['of which read+parse', DRagLint.Lint.Linter.LinterParseTicks / TStopwatch.Frequency,
       DRagLint.Lint.Linter.LinterParseCount,
       DRagLint.Lint.Linter.LinterParseTicks * 1000 / (TStopwatch.Frequency * Max(1, DRagLint.Lint.Linter.LinterParseCount))]));
    Writeln(ErrOutput, Format('      %-26s %9.4f s',
      ['of which .scm queries', (GScanT[0] - DRagLint.Lint.Linter.LinterParseTicks) / TStopwatch.Frequency]));
    { FLOWCHECKER SUB-BREAKDOWN -- INBOX-flowchecker-is-half-of-lint-all.
      FlowChecker.Check measured 54.1% of this run with NOTHING inside it, and
      that note records four hypotheses about it that measured dead. Printed
      immediately after the slot table so the sub-lines sit next to the total
      they decompose. The sum is printed too: if it drifts far from the slot,
      the phases have stopped covering the routine and the breakdown is lying.

      FOUR DECIMALS, NOT TWO -- DO NOT TIDY THIS BACK. Every timing column in
      this profile prints %9.4f because the sum-vs-slot ratio is a RATIO of two
      printed numbers, and at %8.2f both quantise to 0.01 s resolution. On a
      small corpus the whole slot is 0.01 s and every phase rounds to 0.00, so
      the ratio reads 0 and DLTester DLT.T4bs1.FlowcheckerProfileBreakdown fails an
      assertion about a profiler that was working perfectly. Measured: 1 FAIL
      in 67 recorded battery results -- rare enough that it was written down as
      "a timing flake" for three sessions running and never diagnosed. It is
      not load sensitivity; it is print precision, and a longer run merely
      hides it. }
    var FlowSum: Double:= 0;
    for var FP:= 0 to DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseCount - 1 do
      FlowSum:= FlowSum + DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseSeconds(FP);
    if FlowSum > 0 then
    begin
      Writeln(ErrOutput, Format('    %-28s %9.4f s  (%d routine(s))',
        ['FlowChecker.Check breakdown', FlowSum,
         DRagLint.Diagnostics.FlowChecks.TFlowChecker.RoutinesAnalysed]));
      Writeln(ErrOutput,
        '      (windows, not isolated calls -- each phase carries the emit work that follows its');
      Writeln(ErrOutput,
        '       solve, except `interface derefs`, which is measured exactly because it sits inside');
      Writeln(ErrOutput,
        '       the replay loop and a window there would have swallowed the loop itself)');
      for var FP:= 0 to DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseCount - 1 do
        if DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseSeconds(FP) > 0 then
          Writeln(ErrOutput, Format('      %-26s %9.4f s  (%5.1f%% of the checker)',
            [DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseName(FP),
             DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseSeconds(FP),
             100 * DRagLint.Diagnostics.FlowChecks.TFlowChecker.PhaseSeconds(FP) / FlowSum]));
    end;
    { SOLVER ITERATION COUNTERS -- INBOX-flowchecker-is-half-of-lint-all.
      The two solves are 71.8% of FlowChecker, and the fix that note proposed
      was a reverse-postorder worklist seed. That pays only if blocks are
      actually RE-visited, so `per block` below is the refutation test rather
      than the assumption: at ~1.00 there is no iteration to remove and the cost
      is per-visit lattice work, which the Transfer line then locates. Printed
      even when the ratio is boring -- a measurement that only appears when it
      supports the hypothesis is not a measurement. }
    var DFS: TDataFlowStats:= DataFlowStats;
    if DFS.Solves > 0 then
    begin
      Writeln(ErrOutput, Format('      %-26s %9.4f s  (%d solve(s), %d block(s), %d visit(s) = %.3f per block)',
        ['of which solver', DFS.SolveSeconds, DFS.Solves, DFS.Blocks, DFS.Visits,
         DFS.Visits / Max(Int64(1), DFS.Blocks)]));
      Writeln(ErrOutput, Format('        %-24s %9.4f s  (%d call(s), %.4f ms/call, %5.1f%% of the solver)',
        ['of which Transfer', DFS.TransferSeconds, DFS.Transfers,
         DFS.TransferSeconds * 1000 / Max(Int64(1), DFS.Transfers),
         100 * DFS.TransferSeconds / Max(0.000001, DFS.SolveSeconds)]));
      Writeln(ErrOutput, Format('        %-24s %9.4f s  (Join x%d, Equals x%d, re-enqueue x%d)',
        ['of which Join+Equals+queue', DFS.SolveSeconds - DFS.TransferSeconds,
         DFS.Joins, DFS.Comparisons, DFS.Reenqueues]));
      Writeln(ErrOutput, Format('        %-24s %.3f per block over %d block(s) in one routine',
        ['worst single solve', DFS.WorstRatio, DFS.WorstBlocks]));
      { PER-LATTICE, because the aggregate cannot decide the fix. Memoising a
        gen-only transfer pays in proportion to THAT lattice's own re-visit
        ratio; a pooled 2.388 is equally consistent with one lattice at 1.0 and
        another at 6.0. Sorted by cost, so the row that matters is first. }
      for var LS in DataFlowLatticeStats do
        Writeln(ErrOutput, Format('        %-24s %9.4f s  (%.3f visit(s)/block, Transfer %5.1f%%, %d solve(s))',
          [LS.Name, LS.SolveSeconds, LS.Visits / Max(Int64(1), LS.Blocks),
           100 * LS.TransferSeconds / Max(0.000001, LS.SolveSeconds), LS.Solves]));
    end;

    { THE FLOW ORACLES -- Step 0 of docs\PLAN-flowchecker-transfer.md.

      The C1 candidate (a store-lifetime oracle memo) rests on an INFERENCE
      from the lattice table rather than on a measurement, and this repo has
      never once guessed a flow-perf target correctly. So the decision is made
      from these four rows against the kill line in section 6: oracle seconds
      must reach 50% of (DefAsgn solve + replay + escape solve), or C1 dies.

      MISSES, not calls, are the number that matters. `owns` and `param-mode`
      already memoise -- into dictionaries that are LOCALS of TFlowChecker.
      Check, which runs once per FILE. Every file therefore re-pays its own
      cold misses, and removing exactly that is what C1 would buy. Printed even
      when the rows are boring: a measurement that only appears when it
      supports the hypothesis is not a measurement. }
    var OracleTot: Double:= 0;
    for var OI:= 0 to TFlowChecker.OracleCount - 1 do
      OracleTot:= OracleTot + TFlowChecker.OracleSeconds(OI);
    if OracleTot > 0 then
      for var OI:= 0 to TFlowChecker.OracleCount - 1 do
        Writeln(ErrOutput, Format('      %-26s %9.4f s  (%d call(s), %d miss(es), %.1f%% miss)',
          [TFlowChecker.OracleName(OI), TFlowChecker.OracleSeconds(OI),
           TFlowChecker.OracleCalls(OI), TFlowChecker.OracleMisses(OI),
           100 * TFlowChecker.OracleMisses(OI) / Max(Int64(1), TFlowChecker.OracleCalls(OI))]));
    Writeln(ErrOutput, Format('    %-28s %9.4f s', ['(sum of the slots above)', (ScanTot + GScanAppend) / TStopwatch.Frequency]));
    PrintQueryRuleTimes;
    Flush(ErrOutput);
  end;

  { Project-wide rules. }
  { 1.69 SONAR-4 (G-71): the counterpart index of sent-not-handled, opened once and held for the whole pass;
    2.3 TESTREFS23: unused-public-symbol (project rules below) counts its references too. }
  Counterpart:= OpenCounterpartStore(AArgs);
  { 2.7: the project-wide passes under one guard, as the per-file loop: a rule that raises costs only its own findings. }
  { the findings of a pass: what a scan process brought back, else done here }
  var PassResult: TFunc<string, TArray<TLintFinding>>:= function(AName: string): TArray<TLintFinding>
    begin
      if not TakeOverPhase(Pooled, AName, Result) then Result:= PassFindings(AName);
    end;
  var ProjGuard: TRuleGuard:= TRuleGuard.Start('');
  while ProjGuard.NextPass do
  try
  LintPhase('project-rules');
  var ProjOptIn: TArray<string>;
  var ProjRules: string;
  var ProjWanted: Boolean:= ProjectRulesWanted(AArgs, Cfg, Nr, FlowKeep, ProjOptIn, ProjRules);
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then { after the count is known: the scan table above is printed before it }
    Writeln(ErrOutput, Format('    project-rule keep-filter: %d id(s) not run', [GProjectRulesSkipped])); { 2.5 PROFILECERT25 }  // dl:ok writeln-in-source@b038 -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
  if Timer.Due(ProjGuard.Open(LINT_GATE_PROJECT_RULES, ProjWanted, {ASelfGuarded=}True)) then
  begin
    Findings:= Findings + PassResult(PHASE_PROJECT_RULES);
    { E18 T16: a circular-uses message ends in a `cycles --fix` pointer; --project names the real
      project in it instead of the placeholder (the stem stays the finding's anchor unit). }
    if AArgs.ProjectPath <> '' then
      for var Ci:= 0 to High(Findings) do
        if SameText(Findings[Ci].RuleId, 'circular-uses') then
          Findings[Ci].Message:= WithCycleFixPointer(Findings[Ci].Message, AArgs.ProjectPath,
            LowerCase(ChangeFileExt(ExtractFileName(Findings[Ci].FilePath), '')));
  end;
  { v0.78: CK class metrics (DIT/NOC/CBO/RFC/LCOM4). Project-wide; `lint <file>`
    runs the same pass scoped to its file. RuleKeptByRun skips a metric this
    verb's final filter would drop and no marker names -- on defaults that is
    ComputeAllFanIn. }
  LintPhase('class-metrics');
  if Timer.Due(WantsDue(ProjGuard, Nr, LINT_GATE_CLASS_METRICS)) then
    Findings:= Findings + PassResult(PHASE_CLASS_METRICS);
  { taint wave T2: store-backed interprocedural taint over every file of the index }
  LintPhase('taint');
  if Timer.Due(WantsDue(ProjGuard, Nr, LINT_GATE_TAINT) and TaintWanted(FlowKeep)) then Findings:= Findings + PassResult(PHASE_TAINT);
  { ADF Task 7: missing-doc -- store-backed (symbol_docs join), so it can only
    run where a store is open; ON by default (see RuleCatalog). }
  LintPhase('missing-doc');
  if Timer.Due(WantsDue(ProjGuard, Nr, ['missing-doc'])) then Findings:= Findings + PassResult(PHASE_MISSING_DOC);
  { 1.53 FR-LINT: schema rules read the FIELD REPOSITORY (FR-3); the banner is printed once per run. }
  LintPhase('schema');
  if Timer.Due(WantsDue(ProjGuard, Nr, [SCHEMA_MAXLEN_DRIFT_RULE, SCHEMA_LENGTH_BOUND_RULE])) then
  begin
    var SchemaRun: TSchemaLintResult:= RunSchemaRules(Store, LocateFieldRepository(IfdefProjectFile(AArgs, ProjectDb), AArgs.RepoPath), 0);
    ReportSchemaRun(SchemaRun, AArgs.Quiet);
    Findings:= Findings + SchemaRun.Findings;
  end;
  { ADF Task 8: doc-drift -- store-backed (needs the doc graph + Raises facts);
    ON by default. Its --fix subset is applied in FinalizeAndOutput (Store passed). }
  { The seealso flag MUST match what `document` wrote the managed blocks under,
    or the staleness compare measures the option difference, not drift. }
  LintPhase('doc-drift');
  if Timer.Due(WantsDue(ProjGuard, Nr, LINT_GATE_DOC_DRIFT) and (AArgs.Fix or LintGateOpen(Nr, FlowKeep, LINT_GATE_DOC_DRIFT))) then { 2.4 PROFILECERT24: every doc id dropped (a --profile) -> no doc-drift build }
    Findings:= Findings + (if Pooled.DocsDone then TakeOverDocs(Pooled) else DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift(Store, DocRenderOptionsFor(AArgs, ProjectDb)));
  { 1.68 LINTPERF3: the v151 CheckProject lanes get a row of their own -- doc-drift's row carried them (ORM3 SERVER 532 s, of which TDocDrift 293 s). }
  if WantsDue(ProjGuard, Nr, [RULE_DOC_EXAMPLE]) and OwnKept(RULE_DOC_EXAMPLE) then { 2.9 DOCEX29: starts the compiler, so only when it is asked for }
  begin
    LintPhase(RULE_DOC_EXAMPLE);
    Findings:= Findings + DocExampleFindings(AArgs, Store, FilePaths, IfdefProjectFile(AArgs, ProjectDb));
  end;
  LintPhase('v151 project checks');
  { 1.52.2 Q5 (owner): unit-not-in-dpr covers the whole compile closure minus the library /
    third-party roots; computed once, for the host check below and the v152 PROJ2 lane (O05). }
  if WantsDue(ProjGuard, Nr, ['unit-not-in-dpr']) then
  begin
    DprRootsKnown:= False;
    DprLibRoots:= UnitNotInDprRootsOf(AArgs, ProjectDb);
    DprRootsKnown:= True;
  end;
  Timer.Due(V151Wanted);
  if ProjGuard.Open(V151Ids, V151Wanted, {ASelfGuarded=}True) then Findings:= Findings + PassResult(PHASE_V151_PROJECT);
  LintPhase('rules on the index');
  if ProjGuard.Open(['index rules'], True, {ASelfGuarded=}True) then { 2.9 QRULE29: *.dlrule.json }
  begin
    UseIndexRules(AArgs, ProjectDb);
    Findings:= Findings + IndexRuleFindings(ProjectDb,
      function(AId: string): Boolean begin Result:= LintRuleWants(Nr, [AId]) and FlowKeep(AId); end, '', INDEX_RULES_LINT_ALL_MS);
  end;
  { v0.77: cross-file + within-file clone detection (#6). Runs ONLY here in
    lint-all (never the per-file Check) so within-file clones are reported once. }
  LintPhase('duplicate-code');
  if Timer.Due(WantsDue(ProjGuard, Nr, ['duplicate-code']) and Cfg.IsEnabled('duplicate-code')) then { DISABLEFIX-167 }
    Findings:= Findings + PassResult(PHASE_DUPLICATE_CODE);
  { Interface reference cycles (needs all file paths) }
  LintPhase('interface-cycles');
  if Timer.Due(WantsDue(ProjGuard, Nr, ['interface-reference-cycle'])) then
    Findings:= Findings + PassResult(PHASE_INTERFACE_CYCLES);
  LintPhase('layering');
    { 2.9: with no layers file the check still runs when the rule was asked for by name: it says that the file is missing }
    if Timer.Due(WantsDue(ProjGuard, Nr, [LAYERING_RULE]) and FlowKeep(LAYERING_RULE)
        and ((LayersFileOf(AArgs.LayersPath) <> '') or LayeringAsked(AArgs, Cfg)),
        (if LayersFileOf(AArgs.LayersPath) = '' then 'the project has no layers file' else '')) then
      Findings:= Findings + LayeringFindings(AArgs, Cfg, Store);
  { DPR/dproj membership cross-check (unit-not-in-dpr) }
  LintPhase('unit-not-in-dpr');
  var DprDue: Boolean:= Timer.Due(WantsDue(ProjGuard, Nr, ['unit-not-in-dpr']) and DprRootsKnown);
  if DprDue and (AArgs.ProjectPath <> '') then
    Findings:= Findings + DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr(AArgs.ProjectPath, FilePaths, True, DprLibRoots)
  else if DprDue then
  begin
    { WITHOUT --project this rule was skipped ENTIRELY, so the canonical
      `lint-all --db <db>` never evaluated unit-not-in-dpr at all and a unit
      missing from the .dpr went unreported on every default run.

      The project file is not a new input that has to be supplied: the manifest
      section owning THIS VERY DB already names it, and that is the same lookup
      LintAnchorDir performs for ownRoots.

      The inference is deliberately NARROW -- it feeds this one check and
      nothing else. It must NOT reach ScopeSet, ResolveIndexProfile or the
      report BaseDir, because "no --project" still means UNSCOPED and that
      default has to stay byte-identical. }
    var InferredProj: string:= ManifestProjectFileForDb(ProjectDb);
    if (InferredProj <> '') and TFile.Exists(InferredProj) then
      Findings:= Findings + DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr(InferredProj, FilePaths, True, DprLibRoots);
  end;
  { T-22: used third-party units that are neither project members nor in the
    library. Same project inference as unit-not-in-dpr above, and as narrow. }
  LintPhase(UNIT_NOT_IN_LIBRARY_RULE_ID);
  if Timer.Due(WantsDue(ProjGuard, Nr, [UNIT_NOT_IN_LIBRARY_RULE_ID])) then
  begin
    var LibProj: string:= AArgs.ProjectPath;
    if LibProj = '' then LibProj:= ManifestProjectFileForDb(ProjectDb);
    if (LibProj <> '') and TFile.Exists(LibProj) then
      Findings:= Findings + UnitNotInLibraryFindings(LibProj);
  end;
  { ifdef-undefined-symbol over every scanned unit PLUS the program file, which
    the closure drops by design and which is where a project's own conditional
    tests often sit (Micronite2027.dpr's EurekaLog block). No project -> no run:
    IfdefProjectFile returns '' and the rule reports nothing. }
  LintPhase(IFDEF_UNDEFINED_RULE_ID);
  if Timer.Due(WantsDue(ProjGuard, Nr, [IFDEF_UNDEFINED_RULE_ID])) then
  begin
    var IfdefProj: string:= IfdefProjectFile(AArgs, ProjectDb);
    if IfdefProj <> '' then
    begin
      var IfdefFiles: TArray<string>:= FilePaths;
      for var IfdefSib: string in ['.dpr', '.dpk'] do
        if TFile.Exists(ChangeFileExt(IfdefProj, IfdefSib)) then
          IfdefFiles:= IfdefFiles + [ChangeFileExt(IfdefProj, IfdefSib)];
      Findings:= Findings + TIfdefUndefinedCheck.CheckFiles(IfdefFiles, IfdefProj,
        LoadLintConfig(AArgs).IfdefAllow, nil, Store); { 150 PP: table-first directive scan }
    end;
  end;
  { platform-divergent-define over the same files (units + program file): a
    define one platform build has and the other lacks, where the code tests it. }
  LintPhase(PLATFORM_DIVERGENT_RULE_ID);
  if Timer.Due(WantsDue(ProjGuard, Nr, [PLATFORM_DIVERGENT_RULE_ID])) then
  begin
    var DivProj: string:= IfdefProjectFile(AArgs, ProjectDb);
    if DivProj <> '' then
    begin
      var DivFiles: TArray<string>:= FilePaths;
      for var DivSib: string in ['.dpr', '.dpk'] do
        if TFile.Exists(ChangeFileExt(DivProj, DivSib)) then
          DivFiles:= DivFiles + [ChangeFileExt(DivProj, DivSib)];
      Findings:= Findings + TPlatformDivergentCheck.CheckFiles(DivFiles, DivProj,
        LoadLintConfig(AArgs).PlatformDivergentAllow, nil, Store); { 150 PP: table-first directive scan }
    end;
  end;
  except
    on E: Exception do ProjGuard.Failed(E);
  end;
  { 1.67 TAILS167-LINT T1: a project-dependent rule that could not run is SAID, never dropped silently. Under a
    JSON format only when it was asked for (--rule, or an OFF rule the config opts in): then it is failure
    information and goes to stderr (LINTJSON-STDERR keeps a default run's stderr empty). Counted in the summary. }
  var NotRun: TProjectRulesNotRun:= ProjectRulesNotRun(AArgs, Cfg, IfdefProjectFile(AArgs, ProjectDb));
  if Length(NotRun.Ids) > 0 then
  begin
    var NotRunLine: string:= Format('lint-all: note: %d project rule(s) not run: %s -- %s',
      [Length(NotRun.Ids), string.Join(', ', NotRun.Ids), NotRun.Reason]);
    if NotRun.Asked then EmitStatusLine(AArgs, NotRunLine) else EmitNoteLine(AArgs, NotRunLine);
  end;
  { 1.70 LIBWARN: without a platform library a library-dependent rule's 0 is "not checked", not "none found"
    (datamodule-form-global: 0 for 75 on Loader2025). Counted in the summary line; named in the report and in a --json
    note row (not on the console: text consumers grep finding lines by rule id); the exit code is unchanged. }
  var LibNotRun: TLibraryRulesNotRun:= LibraryRulesNotRun(AArgs, Cfg, (if LibStore = nil then '' else LibDb)); { a stale-schema library is not opened }
  { 2.5 DPRLESSRULES25: an index with no .dpr cannot run the program-file rules: said, never silent. }
  var ProgNotRun: TProgramFileRulesNotRun:= ProgramFileRulesNotRun(AArgs, Cfg, Store);
  if Length(ProgNotRun.Ids) > 0 then EmitNoteLine(AArgs, ProgNotRun.NoteLine);
  var LibDeclined: Boolean:= (Length(AArgs.LibraryDbs) > 0) and SameText(AArgs.LibraryDbs[0], 'none');
  { Used-unit resolvability (used-unit-not-resolvable) }
  LintPhase('used-unit-resolvable');
  ProjGuard:= TRuleGuard.Start('');
  while ProjGuard.NextPass do
  try
    if Timer.Due(WantsDue(ProjGuard, Nr, ['used-unit-not-resolvable'])) then
        Findings := Findings + DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable(Store, LibDb, (if AArgs.ProjectPath <> '' then AArgs.ProjectPath else ManifestProjectFileForDb(ProjectDb)));
  except
    on E: Exception do ProjGuard.Failed(E);
  end;

  { The per-file filter above only narrowed the SCAN. Every rule between the
    scan and here reads the whole store -- god-class, clone detection, layering,
    the doc rules, used-unit-not-resolvable -- so without this the third-party
    findings walk straight back in through the project-wide pass. Exactly the
    failure the --project ScopeSet filter below already documents.
    A finding with no file path belongs to the run, not to a file: keep it.

    Pre-sized, filled by index, trimmed once at the end: `Ours + [F]` on every
    iteration is an O(n^2) allocate-and-copy of a string-bearing record, and
    (unlike the --project ScopeSet block below, which only runs when --project
    is given) this path runs on EVERY default lint-all -- measured on
    ORM3-Micronite2027 as part of an 8,705 CPU-second stall in the
    project-wide phase. Own.IsOurs also does an ExpandFileName + StringReplace
    per call; findings cluster heavily by file, so a per-file memo turns that
    into one real test per distinct FilePath rather than one per finding. }
  { exclude_paths -- the OTHER half of ownership, and the half this post-hoc
    pass never had. The enumeration above tested BOTH settings on adjacent
    lines, but every rule between there and here reads the WHOLE store, so an
    excluded file walks straight back in through them. Measured 2026-08-26 on
    our own source: 207 findings (204 doc-drift, 3 unused-public-symbol)
    against third_party\delphi-tree-sitter in a run that had ALREADY printed
    "3 file(s) skipped by exclude_paths". That banner counts pass 1 only, which
    is precisely why the leak read as a correctly scoped report.

    Deliberately NOT gated on --lint-third-party: that hatch opens ownRoots,
    while exclude_paths means "never touch these at all" -- the same ruling
    --document-third-party already obeys (DLTester DLT.D2b3.HonoursExcludePaths).
    Memoized per path for the reason the ownership filter below is: findings
    cluster heavily by file and each call costs a LowerCase + MatchesMask per
    configured glob. Pinned by
    DLTester DLT.T4fs8.LintallExcludePaths. }
  Findings:= DropUsesFragmentParseErrors(Store, Findings);   { 152c lane INCR (M4) }
  Findings:= TUnseenText.Keep(Store, Findings);              { 2.16: names in include files and left-out branches }
  Findings:= DropUnitExcludedFindings(Cfg, Findings);         { 1.52 D1 unit-scope rule_overrides }
  LintPhase(Format('exclude_paths filter (%d findings)', [Length(Findings)]));
  begin
    var ExclMemo: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      var Kept: TArray<TLintFinding>;
      SetLength(Kept, Length(Findings));
      var KeptCount: Integer:= 0;
      for F in Findings do
      begin
        var Drop: Boolean;
        if F.FilePath = '' then Drop:= False
        else if not ExclMemo.TryGetValue(F.FilePath, Drop) then
        begin
          Drop:= Cfg.IsPathExcluded(F.FilePath);
          ExclMemo.Add(F.FilePath, Drop);
        end;
        if not Drop then
        begin
          Kept[KeptCount]:= F;
          Inc(KeptCount);
        end
        else if (ScopeSet = nil) or ScopeSet.ContainsKey(ScopeKey(F.FilePath)) then OwnFilter.NoteFinding(F.FilePath, F.RuleId, srExcludePaths);
      end;
      SetLength(Kept, KeptCount);
      Findings:= Kept;
    finally
      ExclMemo.Free;
    end;
  end;

  LintPhase(Format('ownership filter (%d findings)', [Length(Findings)]));
  if (not AArgs.LintThirdParty) and Own.Active then
  begin
    var Ours: TArray<TLintFinding>;
    SetLength(Ours, Length(Findings));
    var OursCount: Integer:= 0;
    for F in Findings do
    begin
      { 1.54 OWNFILTER: Judge memoizes per file, as the dictionary that stood here did }
      var Keep: Boolean:= OwnFilter.Judge(F.FilePath) = srOwn;
      { B19 (1.52 BK-XPROJ): a project-COMPOSITION finding (the project lists, needs or
        cannot resolve this unit) is about the project, wherever the unit lies: kept when
        the unit is in this --project's closure, and says so. }
      if (not Keep) and (ScopeSet <> nil) and IsProjectCompositionRule(F.RuleId)
         and ScopeSet.ContainsKey(ScopeKey(F.FilePath)) then
      begin
        Ours[OursCount]:= F;
        if not ContainsText(F.Message, OUTSIDE_ROOTS_NOTE) then
          Ours[OursCount].Message:= F.Message + ' (' + OUTSIDE_ROOTS_NOTE + ')';
        Inc(OursCount);
      end
      else if Keep then
      begin
        Ours[OursCount]:= F;
        Inc(OursCount);
      end
      else if (ScopeSet = nil) or ScopeSet.ContainsKey(ScopeKey(F.FilePath)) then OwnFilter.NoteFinding(F.FilePath, F.RuleId, OwnFilter.Judge(F.FilePath));
    end;
    SetLength(Ours, OursCount);
    Findings:= Ours;
  end;
  { 2.5 GODCLASSVENDOR25: god-class (and only it) skips a vendored / third-party unit. Judge above already dropped
    those of a project run; this is the folder-index run (no project, Judge says srOwn), by the same signals
    (TOwnFilter.VendoredReason). lint-all --lint-third-party and the lint config god_class_include_vendored bring them back. }
  if not (AArgs.LintThirdParty or Cfg.GodClassIncludeVendored) then
  begin
    var GodKept: TArray<TLintFinding>;
    SetLength(GodKept, Length(Findings));
    var GodN: Integer:= 0;
    for F in Findings do
    begin
      var Why: TSkipReason:= srOwn;
      if SameStr(F.RuleId, 'god-class') then Why:= OwnFilter.VendoredReason(F.FilePath);
      if Why = srOwn then
      begin
        GodKept[GodN]:= F;
        Inc(GodN);
      end
      else if (ScopeSet = nil) or ScopeSet.ContainsKey(ScopeKey(F.FilePath)) then OwnFilter.NoteFinding(F.FilePath, F.RuleId, Why);  // dl:ok nil-comparison@99c9 -- REVIEWED 2026-12-23 SELFLZ25: same scope test as the ownership filter above; ScopeSet is a dictionary object, Assigned adds nothing
    end;
    SetLength(GodKept, GodN);
    Findings:= GodKept;
  end;
  { 1.54 OWNFILTER: how many findings, and why -- the same lines on the console and in the report }
  for var DropLine: string in OwnFilter.SummaryLines do
  begin
    EmitNoteLine(AArgs, DropLine);
    SkipLines:= SkipLines + [DropLine];
  end;

  { Scope the PROJECT-WIDE rules too. Filtering FilePaths above only narrowed the
    per-file pass; every rule between here and there reads the whole store (god-
    class, clone detection, layering, doc rules, used-unit-not-resolvable), so
    without this the non-member noise walks straight back in through them.
    A finding carrying no file path is kept -- it belongs to the run, not a file. }
  { 1.71 DOCFIX: counted here, while the scope set is alive, over the files whose findings the filters above and below keep }
  var Withheld: TSharedChecksWithheld:= SharedChecksWithheld(AArgs, Cfg,
    function(AFile: string): Boolean
    begin
      var Ours: Boolean:= AArgs.LintThirdParty or (not Own.Active) or (OwnFilter.Judge(AFile) = srOwn);
      var InScope: Boolean:= (ScopeSet = nil) or ScopeSet.ContainsKey(ScopeKey(AFile));
      Result:= Ours and InScope and not Cfg.IsPathExcluded(AFile);
    end);
  var OtherIndexes: TArray<string>:= OtherIndexNotes;
  if AsksNoOtherProject(AArgs) then OtherIndexes:= ['lint-all: note: --shared-db none: shared units were judged with the index of ' +
    'this project only; a symbol that only another project uses is reported'];  { 2.8 SIBLING28: which other project indexes took part, on stderr and in the report }
  var Hidden: TArray<string>:= ProjectsHiddenByConfig(AArgs);
  if Hidden <> nil then OtherIndexes:= OtherIndexes + [Format('lint-all: note: --config replaces the workspace file and declares no project, so ' +
    '%s was not asked about shared units; a symbol that only another project uses is reported. Name its index with --shared-db <db>',
    [string.Join(', ', Hidden)])];
  for var OtherIndex: string in OtherIndexes do Writeln(ErrOutput, OtherIndex);
  LintPhase('--project scope filter');
  if ScopeSet <> nil then
  begin
    { 2.7 CFGSECRET27: no project file names a configuration file or a .sql script, so the scope set cannot know them. The
      rules read those beside the walked sources; the ones in the project's own folder are kept, the neighbours' are not. }
    var InScope: TArray<TLintFinding>:= nil;
    var Beside: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      var Elsewhere: Integer:= 0;
      for F in Findings do
      begin
        var Key: string:= ScopeKey(F.FilePath);
        var Belongs: Boolean:= (F.FilePath = '') or ScopeSet.ContainsKey(Key) or (F.RuleId = RULE_FONT_FILE);  { it reads the scripts of this project only }
        if (not Belongs) and TSonar4Checks.IsFileBesideSources(F.FilePath) then
        begin
          if not Beside.TryGetValue(Key, Belongs) then
          begin
            Belongs:= TSonar4Checks.LiesInProjectFolder(F.FilePath, AArgs.ProjectPath);
            Beside.Add(Key, Belongs);
          end;
          if not Belongs then Inc(Elsewhere);
        end;
        if Belongs then InScope:= InScope + [F];
      end;
      if Elsewhere > 0 then
        EmitNoteLine(AArgs, Format('lint-all: --project %s -- %d finding(s) in configuration files or .sql scripts outside the ' +
          'project folder, or of another project in it, are left out; lint-all without --project shows them',
          [ExtractFileName(AArgs.ProjectPath), Elsewhere]));
    finally
      Beside.Free;
    end;
    EmitNoteLine(AArgs, Format('lint-all: --project %s -- %d of %d finding(s) belong to the project''s %d source file(s)',
      [ExtractFileName(AArgs.ProjectPath), Length(InScope), Length(Findings), ScopeSet.Count]));
    Findings:= InScope;
    FreeAndNil(ScopeSet);
  end;

  { v156 W2FRAME (lane VCS-1): --changed-since <rev> keeps the findings on lines changed since the revision;
    after the scope filter, before the report, the baseline and the exit code see them. }
  if AArgs.ChangedSince <> '' then
  begin
    LintPhase('--changed-since filter');
    SinceRequest.DbPath:= ProjectDb;
    var SinceMessage: string;
    if not KeepFindingsChangedSince(SinceRequest, Findings, SinceMessage) then
    begin
      EmitStatusLine(AArgs, 'ERROR: ' + SinceMessage);
      Exit(2);
    end;
    if SinceMessage <> '' then EmitNoteLine(AArgs, SinceMessage);
  end;

  { Resolve output path: --output / --report, else lint-report-YYYYMMDD.txt in <temp>\drag-lint\reports\<db base>\.
    1.52 SMALLS: the 148 IX "current directory" default littered whatever folder the caller stood in (VS Code
    workspaces, repo roots). 1.67 TAILS167-LINT T3: its replacement -- beside --project, else beside the DB --
    wrote into the SOURCE TREE (MEASURE-ON: C:\Projects\DB\ORM3\CLIENT\lint-report-20261204.txt; the DB of a
    project lives in its _D-RAG). A report goes where --output says, else to the temp folder; the summary line
    names it. Guards: DLTester DLT.T4fs8.LintallReportInCwdGuard, run_output_encoding_written_files.ps1,
    run_v167_TAILS167_LINT.ps1 (T3). }
  OutPath:= AArgs.Output;
  if OutPath = '' then
  begin
    var ReportDir: string:= TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetTempPath, 'drag-lint'), 'reports'),
      ChangeFileExt(ExtractFileName(ProjectDb), ''));
    if not TDirectory.Exists(ReportDir) then
      try
        CreateFolderIfMissing(ReportDir); { raises when the folder cannot be made: no silent report-less run }
      except
        if not TDirectory.Exists(ReportDir) then raise; { a parallel run made it first }
      end;
    OutPath:= TPath.Combine(ReportDir, 'lint-report-' + FormatDateTime('YYYYMMDD', NowLocal) + '.txt');
  end;

  { The default-disabled set, in three parts and no hand-written copies:

      ScmDefOff                     -- .scm rules whose own JSON says
                                       "enabled": false.
      PROJECT_RULES_OFF_BY_DEFAULT  -- middle-man / fan-out / fan-in /
                                       feature-envy / instability (emitted by
                                       TClassMetrics.Run above), repeated-type-
                                       switch and missing-doc: named for the
                                       ShouldKeep filter; missing-
                                       doc in particular is a TDocLintRules
                                       project rule absent from
                                       Linter.DefaultDisabledRuleIds, and left
                                       off this list it fires the measured
                                       1302-finding wave on every bare lint-all.
      BUILTIN_RULES_OFF_BY_DEFAULT  -- the sixteen per-file ids, defined once in
                                       DRagLint.Lint.RuleCatalog with the reason
                                       for each. This verb and `lint` used to
                                       write them out separately, and the LSP
                                       wrote no list at all.

    Config "enabled":["<id>"] still overrides any of them (opt-in). doc-drift
    stays ON -- do NOT add it. }
  { 2.2 LSPS3: the typed schema rules say how much of the typefacts sidecar they could use; a lint-all that judged none stays quiet }
  if TypedRulesRan and not AArgs.Quiet then Writeln(ErrOutput, TypedCoverageLine(ProjectDb));
  LintPhase('finalize+output');
  var MarkerUnion: TMarkerUnion:= RunMarkerPeers(AArgs, ProjectDb, FilePaths);
  var RepairSurv: TArray<TLintFinding>:= nil; { v162 Q2RULES G-52: the survivors the text callback saw, for the repair-time line }
  try
  Result:= FinalizeAndOutput(
    { ...less the --rule id: naming a rule opts it back in for this run, the
      contract `lint` states at its own DefDisabled build-up (D4). }
    AArgs, Findings, ExceptRuleId(ScmDefOff + PROJECT_RULES_OFF_BY_DEFAULT + BUILTIN_RULES_OFF_BY_DEFAULT, AArgs.Rule),
    { The roll-up counts EVERY severity, not just error-vs-everything-else. It
      used to be `if error then Inc(EC) else Inc(WC)`, so a run of 62 hint + 138
      info + 79 warning reported "0 error(s), 279 warning(s)" -- the one number a
      reader actually looks at, and it was wrong for every finding below warning. }
    procedure(ASurv: TArray<TLintFinding>)
    var
      FF: TLintFinding; EC, WC, IC, HC: Integer; OL: TStringBuilder; Summary: string;
    begin
      EC:= 0;
      WC:= 0;
      IC:= 0;
      HC:= 0;
      for FF in ASurv do
        if SameText(FF.Severity, 'error') then Inc(EC)
        else if SameText(FF.Severity, 'warning') then Inc(WC)
        else if SameText(FF.Severity, 'hint') then Inc(HC)
        else Inc(IC);
      RepairSurv:= ASurv;
      { 2.11: a rule that says the same words many times in one file gets one line; the counts, JSON and SARIF keep every finding }
      var Printed: TArray<TLintFinding>:= ForReading(ASurv);
      var FoldNote: string:= '';
      if Length(Printed) < Length(ASurv) then
        FoldNote:= Format('lint-all: note: %d of the findings stand in the line of another one ("the same at lines ..."); --json lists each.',
          [Length(ASurv) - Length(Printed)]);
      Summary:= Format('lint-all: %d finding(s) -- %d error(s), %d warning(s), %d info, %d hint -- %d file(s) scanned',
        [Length(ASurv), EC, WC, IC, HC, Length(FilePaths)]) + OwnFilter.SummarySuffix
        + (if Length(NotRun.Ids) > 0 then Format(' -- %d project rule(s) not run', [Length(NotRun.Ids)]) else '') { 1.67 TAILS167-LINT T1 }
        + LibNotRun.SummarySuffix { 1.70 LIBWARN }
        + (if Length(ProgNotRun.Ids) > 0 then Format(' -- %d program-file rule(s) not run (no .dpr)', [Length(ProgNotRun.Ids)]) else '') { 2.5 DPRLESSRULES25 }
        + Withheld.SummarySuffix + UnreadableSummarySuffix + RuleSkipSummarySuffix; { 1.71 DOCFIX, 2.8 }
      OL:= TStringBuilder.Create;
      try
        { CIRCULAR USES SECTION, at the TOP of the report (owner request).

          The finding line alone was not an answer to "does this project have
          import cycles?" -- absence of a line is indistinguishable from the rule
          not having run, and a reader who does not already know the rule exists
          cannot tell the difference. So the section states the outcome
          explicitly, including the negative one.

          THE DISABLED BRANCH IS THE POINT. Printing "none detected" when the
          rule was switched off in config would be the exact failure this
          section exists to prevent -- a check whose absence reads as success.
          The report says NOT CHECKED, and says it is not the same as none.

          Cycle findings deliberately REMAIN in ASurv and are listed again
          below: the section owns the narrative, the finding line owns the
          tooling contract (--fail-on, counts, machine-readable output). Both
          are rendered from the same post-suppression survivors, so the two
          surfaces reconcile by construction. }
        var CycF: TArray<TLintFinding> := nil;
        for FF in ASurv do
          if SameText(FF.RuleId, 'circular-uses') then CycF:= CycF + [FF];
        OL.AppendLine('circular unit dependencies');
        OL.AppendLine('--------------------------');
        var CycNamed: Boolean:= SameText(AArgs.Rule, 'circular-uses') or MatchText('circular-uses', AArgs.RuleList.Split([',']));
        if not LoadLintConfig(AArgs).ShouldKeep('circular-uses', {ADefaultDisabled=}not CycNamed) then
          OL.AppendLine('  NOT CHECKED -- circular-uses is off (by default since 2.13, or by config). This is NOT "none found": ' + CircleCountText(Store, ProjectDb))
        { A --rule run narrows ASurv to one rule (D4), so an empty CycF there
          means "not asked", and "none detected" would be the same lie. }
        else if (AArgs.Rule <> '') and not SameText(AArgs.Rule, 'circular-uses') then
          OL.AppendLine(Format('  NOT REPORTED -- this run was narrowed to --rule %s. This is NOT "none found".', [AArgs.Rule]))
        else if (AArgs.RuleList <> '') and not MatchText('circular-uses', AArgs.RuleList.Split([','])) then { v1511 B16 }
          OL.AppendLine(Format('  NOT REPORTED -- this run was narrowed to --rule %s. This is NOT "none found".', [AArgs.RuleList]))
        else if Length(CycF) = 0 then
          OL.AppendLine(Format('  none detected across %d file(s) scanned.', [Length(FilePaths)]))
        else
        begin
          { THE DETAIL IS THE POINT OF THE SECTION (2026-09-13). Naming the units
            in a cycle and then saying "extract the shared code" tells the reader
            nothing they can act on -- the owner's report of this was exact: it
            "mentions units, but not ways to fix". So each cycle now lists its
            edges, which section each goes through, and the declarations that
            actually cross. The interface edges are the ones holding the cycle
            together and are marked; an implementation-only edge can be left
            alone.

            Recomputed here rather than carried on the finding because a finding
            is a single parsed line and a newline in Message would corrupt every
            consumer of that contract. Gated on Length(CycF) > 0, so a project
            with no cycles -- almost all of them -- pays nothing. }
          var Detailed: TArray<TCycleCoupling>:= nil;
          try
            Detailed:= CollectCircularUsesDetailed(Store);
          except
            on E: Exception do
              OL.AppendLine(Format('  (could not compute the per-edge detail: %s: %s)', [E.ClassName, E.Message]));
          end;
          for FF in CycF do
          begin
            OL.AppendLine(Format('  %s:%d  %s', [FF.FilePath, FF.StartLine, FF.Message]));
            for var DC: TCycleCoupling in Detailed do
              if SameText(DC.Finding.FilePath, FF.FilePath) and (DC.Finding.StartLine = FF.StartLine) then
              begin
                for var DL: string in DC.Detail do OL.AppendLine(DL);
                Break;
              end;
            OL.AppendLine('');
          end;
        end;
        OL.AppendLine('');

        for FF in Printed do OL.AppendLine(Format('%s:%d:%d  [%s] %s: %s', [FF.FilePath, FF.StartLine, FF.StartCol, FF.Severity, FF.RuleId, FF.Message]));
        OL.AppendLine(Summary);
        if FoldNote <> '' then OL.AppendLine(FoldNote);
        if not LibNotRun.IsEmpty then OL.AppendLine(LibNotRun.NoteLine); { 1.70 LIBWARN: the rules, by name }
        if Length(ProgNotRun.Ids) > 0 then OL.AppendLine(ProgNotRun.NoteLine); { 2.5 DPRLESSRULES25 }
        if Withheld.Total > 0 then OL.AppendLine(Withheld.NoteLine); { 1.71 DOCFIX: rules and projects, by name }
        for var OtherIndex: string in OtherIndexes do OL.AppendLine(OtherIndex);
        { Fix 1 (2026-08-11 review): the skip-block ("N file(s) outside the
          project's own roots skipped" + per-root breakdown) used to reach only
          the console. The report is the archived artifact -- it gets diffed
          and read later, so per spec 4.5 "the report file gets the same
          block". Placed right under Summary so a reader sees it without
          scrolling past the finding list. SkipLines is nil when nothing was
          skipped, so AppendLine emits nothing extra in the common case. }
        for var SkLine2: string in SkipLines do OL.AppendLine(SkLine2);
        for var Tip: string in ManyFindingsAdvice(AArgs, ASurv) do OL.AppendLine(Tip); { 2.10 LEGACY300 }
        { The report is the answer to "did it actually cover my project?", so it
          names the files it scanned rather than only counting them. }
        OL.AppendLine('');
        OL.AppendLine(Format('scanned %d file(s):', [Length(FilePaths)]));
        for var SP: string in FilePaths do OL.AppendLine('  ' + SP);
        { B8: GetBytes, not WriteAllText(..., TEncoding.UTF8). TEncoding.UTF8
          carries a PREAMBLE, and WriteAllText emits it, so every report opened
          with EF BB BF -- a BOM on a plain-text artefact that `type`, grep and
          half the editors that guess an encoding all have to step over. GetBytes
          returns the same UTF-8 without the preamble, so a report that needs
          non-ASCII (a path can hold it) still round-trips, while the ordinary
          all-ASCII report is now byte-for-byte plain ASCII. Pinned by
          DLTester DLT.T4ds4.ReportEncoding. }
        { v170b REPORTDIR: the DEFAULT path is shared by every run on a same-named DB: write it via a per-run temp + move. }
        if AArgs.Output = '' then WriteSharedOutputFile(OutPath, OL.ToString) else WriteOutputFile(OutPath, OL.ToString);
      finally
        OL.Free;
      end;
      for FF in Printed do Writeln(Format('%s:%d:%d  [%s] %s: %s', [FF.FilePath, FF.StartLine, FF.StartCol, FF.Severity, FF.RuleId, FF.Message]));
      Writeln(Summary + Format(' -- report: %s', [OutPath]));
      if FoldNote <> '' then Writeln(FoldNote);
      for var Tip: string in ManyFindingsAdvice(AArgs, ASurv) do Writeln(Tip);
    end,
    Store, { ADF Task 8: enables the store-backed doc-drift --fix path }
    FilePaths, { the scanned set -- what makes review-marker-unused able to see a
                 marker in a file that now reports nothing }
    ProjectDb, { the store actually opened above -- the doc --fix path renders
                 under options defined relative to it, and lint-all's primary is
                 NOT AArgs.DbPath. See OpenExtraStoresExcept. }
    nil, nil, MarkerUnion, OwnFilter,
    AArgs.ChangedSince, { the review-marker-* hints are narrowed to it too (v159 LINTCLI) }
    { 1.70 LIBWARN: asked only on the --json path, which owns the row. --library-db none declares "no library" and
      keeps the JSON document as it was (the warning line is silenced the same way); the text note still says it. }
    function: TArray<TJSONObject> begin Result:= [(if LibDeclined then nil else LibNotRun.JsonRow), Withheld.JsonRow, ProgNotRun.JsonRow,
          { --notices-in-findings is the 2.3 document for a consumer that never knew this notice }
          (if AArgs.NoticesInFindings then nil else OtherIndexesRow(AArgs, OtherIndexes, Withheld, Hidden)), TimingsRow(Timer)]; end
  );
  if MarkerUnion <> nil then
    EmitNoteLine(AArgs, Format('lint-all: --shared-db: %d marker(s) judged across %d DB(s), %d left unjudged ' +
      '(fewer DBs scan the unit than its dl:shared lists, or one has no evidence).',
      [MarkerUnion.Judged, 1 + MarkerUnion.Peers, MarkerUnion.LeftUnjudged]));
  finally
    MarkerUnion.Free;
  end;
  { 1.52 BUDGET (D9): the rules the per-rule time budget skipped, once per run (each file also got a rule-skipped-budget note) }
  { v169 DFMFLAKY: a machine-readable run gets the line on stderr -- with --rule the per-file note is narrowed
    away too, and a budget skip then dropped findings without a trace (M2022: 568 or 756 on one index) }
  { 2.8: always on stderr; stdout has the summary line, which says "incomplete" }
  if RuleTimeSummaryLine <> '' then Writeln(ErrOutput, 'lint-all: ' + RuleTimeSummaryLine);
  { v162 Q2RULES (G-52): estimated repair time, once per text run; an estimate, labelled as one }
  if RepairSurv <> nil then
  begin
    var RepairLine: string:= RepairTimeSummaryLine(RepairSurv);
    if RepairLine <> '' then EmitNoteLine(AArgs, RepairLine);
  end;
  { 100% means FINISHED -- the report is written and every phase is done. It is
    emitted exactly once, here, so a reader (and the IDE bar) can treat it as a
    completion signal rather than as "the scan loop ended", which is what it
    used to mean. }
  if (not AArgs.Quiet) and (not IsMachineReadableOutput(AArgs)) then
  begin
    Writeln(ErrOutput, 'lint-all: 100% done');
    Flush(ErrOutput);
  end;

  Prof.Done;
  for var TimeLine: string in Timer.Lines do Writeln(ErrOutput, TimeLine);
end; // function

// v0.48: drag-lint lint-project --db <index.sqlite> [--rule <id>] [--json]
// Index-wide ("project") lint rules (god-class, unused-public-symbol) that need
// the whole symbol/refs graph. Exit 1 if any findings, 0 if none, 2 on usage error.
function DoLintProject(const AArgs: TArgs): Integer;
var
  Store      : ISymbolStore         ;
  ProjLibStore: ISymbolStore        ;
  Findings   : TArray<TLintFinding> ;
  DefDisabled: TArray<string>       ;

  { 2.4 CLIBUGS24-B: lint-project ran 4-5 minutes on this repo's own index with nothing on either stream until the
    report, which reads as a hang. One stderr line per phase, before it starts; silent under --quiet and under a
    machine-readable format (the lint-all LintPhase contract). }
  procedure ProjectPhase(const AName: string);
  begin
    if AArgs.Quiet or IsMachineReadableOutput(AArgs) then Exit;
    Writeln(ErrOutput, 'lint-project: ' + AName);
    Flush(ErrOutput);
  end;

begin
  if RefuseCompileGateWithoutFix(AArgs, 'lint-project') then Exit(2);
  if AArgs.Rule <> '' then
  begin
    var RuleExit: Integer;
    if LintRuleArgAnswered(AArgs, False, RuleExit) then Exit(RuleExit);
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s (pass --db <index.sqlite>)', [AArgs.DbPath]));
    Exit(2);
  end;
  { READ-ONLY (D24), for the reason on lint-all's open. }
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2);
  TSharedFacts.ProjectTag:= ProjectTagFor(Store, AArgs.DbPath, AArgs); { D27: the index's recorded project, not its file name }
  BeginIndexRules;
  UseIndexRules(AArgs, AArgs.DbPath); { before the list of the rules that are off }
  { The project-level rules that ship OFF by default -- repeated-type-switch
    (v0.80 review fix: medium name-based FP, see
    .superpowers/sdd/v080-task-4-report.md) and missing-doc (ADF Task 13: a
    TDocLintRules rule, so absent from Linter.DefaultDisabledRuleIds, and
    without this it fires on every bare lint-project) among them. Routing them
    through FinalizeAndOutput is what makes the ShouldKeep filter apply to this
    verb's output at all; before v0.80 it wrote Findings straight to stdout.
    doc-drift stays ON -- it is deliberately not in the list. }
  DefDisabled:= nil;
  for var POff: string in PROJECT_RULES_OFF_BY_DEFAULT do
    if AArgs.Rule <> POff then DefDisabled:= DefDisabled + [POff];
  { Same reasoning, same trap: a BUILT-IN's catalogue default_enabled=false does
    not reach DefDisabled on its own. This line used to name commented-out-code
    alone, which made it a one-element hand-written copy of the list `lint` and
    `lint-all` each wrote out in full -- the drift channel where the same
    question gets a different answer depending on which verb you came through.
    It is the whole set now, from the one definition in the rule catalog.

    None of the other fifteen is reachable from this verb's rule set today (it
    runs the project rules, interface cycles, layering, used-unit-resolvable,
    missing-doc and doc-drift -- no per-file checker), so this is defence in
    depth rather than a behaviour change: verified by diffing lint-project's
    full output over this repo's own DB across the change, 929 lines identical. }
  for var BOff: string in BUILTIN_RULES_OFF_BY_DEFAULT do
    if AArgs.Rule <> BOff then DefDisabled:= DefDisabled + [BOff];
  { Same sibling resolver as DoLintAll -- `lint-project --rule unused-public-symbol`
    must answer the shared-unit question the same way the full run does, or the
    two entry points disagree about whether a routine is dead. }
  var SibKeep2 : TList<ISymbolStore>:= TList<ISymbolStore>.Create;
  var SibOwned2: TObjectList<TObject>:= TObjectList<TObject>.Create(True);
  try
    { The same opt-in gate DoLintAll applies. `--rule <id>` already counts as
      opting in (see OptedIn), so this only covers the no-rule run -- but if the
      two entry points disagreed here, `lint-project` with a config that enables
      the rule would silently report nothing, which is precisely the divergence
      the sibling-resolver comment above exists to prevent. }
    var OptIn2: TArray<string>:= nil;
    if LoadLintConfig(AArgs).ShouldKeep('global-only-uses-edge', True) then
      OptIn2:= OptIn2 + ['global-only-uses-edge'];
    if LoadLintConfig(AArgs).ShouldKeep('uses-global-census', {ADefaultDisabled=}True) then
      OptIn2:= OptIn2 + ['uses-global-census'];
    if LoadLintConfig(AArgs).ShouldKeep('dfm-property-not-declared', {ADefaultDisabled=}False) then
      OptIn2:= OptIn2 + ['dfm-property-not-declared'];
    for var Dl in DFM_LOAD_RULES do if LoadLintConfig(AArgs).ShouldKeep(Dl, {ADefaultDisabled=}True) then OptIn2:= OptIn2 + [Dl];
    if LoadLintConfig(AArgs).ShouldKeep('dependent-project-not-recompiled', {ADefaultDisabled=}False) then
      OptIn2:= OptIn2 + ['dependent-project-not-recompiled'];
    { Purity v2 (spec section 14) -- see DoLintAll for why these two pass True
      where the four above pass False. `--rule <id>` still reaches them: the
      OptedIn gate treats an explicit rule request as opting in.
      discarded-effect-free-result is ON since 1.20.1 (DEC-7), hence False. }
    if LoadLintConfig(AArgs).ShouldKeep('discarded-effect-free-result', {ADefaultDisabled=}False) then
      OptIn2:= OptIn2 + ['discarded-effect-free-result'];
    if LoadLintConfig(AArgs).ShouldKeep('cycle-participant-unit', {ADefaultDisabled=}True) then
      OptIn2:= OptIn2 + ['cycle-participant-unit'];
    if LoadLintConfig(AArgs).ShouldKeep('query-name-with-effect', {ADefaultDisabled=}True) then
      OptIn2:= OptIn2 + ['query-name-with-effect'];
    if LoadLintConfig(AArgs).ShouldKeep('assert-with-side-effect', {ADefaultDisabled=}True) then
      OptIn2:= OptIn2 + ['assert-with-side-effect'];
    for var Bx in LANE_BEFFECT_RULES do   { lane B-EFFECT }
      if LoadLintConfig(AArgs).ShouldKeep(Bx, {ADefaultDisabled=}SameText(Bx, 'side-effect-in-short-circuit')) then OptIn2:= OptIn2 + [Bx];
    if LoadLintConfig(AArgs).ShouldKeep('virtual-never-overridden', {ADefaultDisabled=}True) then   { G8; OFF since 2.8 (PREC28) }
      OptIn2:= OptIn2 + ['virtual-never-overridden'];
    if LoadLintConfig(AArgs).ShouldKeep('opaque-to-analysis', {ADefaultDisabled=}True) then   { 1.42 opaque }
      OptIn2:= OptIn2 + ['opaque-to-analysis'];
    if LoadLintConfig(AArgs).ShouldKeep('init-order-hazard', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
      OptIn2:= OptIn2 + ['init-order-hazard'];
    if LoadLintConfig(AArgs).ShouldKeep('cycle-edge-in-include', {ADefaultDisabled=}False) then   { 152c lane INCR }
      OptIn2:= OptIn2 + ['cycle-edge-in-include'];
    if LoadLintConfig(AArgs).ShouldKeep('finalization-after-dependency', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
      OptIn2:= OptIn2 + ['finalization-after-dependency'];
    if LoadLintConfig(AArgs).ShouldKeep('heavy-initialization', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
      OptIn2:= OptIn2 + ['heavy-initialization'];
    if LoadLintConfig(AArgs).ShouldKeep('global-set-in-initialization-never-freed', {ADefaultDisabled=}False) then   { 1.44 lane rulesf2 }
      OptIn2:= OptIn2 + ['global-set-in-initialization-never-freed'];
    if LoadLintConfig(AArgs).ShouldKeep('datamodule-form-global', {ADefaultDisabled=}False) then   { 1.42 lane ruleset }
      OptIn2:= OptIn2 + ['datamodule-form-global'];
    if LoadLintConfig(AArgs).ShouldKeep('rtti-unavailable', {ADefaultDisabled=}False) then   { 152b lane RTTI }
      OptIn2:= OptIn2 + ['rtti-unavailable'];
    if LoadLintConfig(AArgs).ShouldKeep('data-clump', {ADefaultDisabled=}True) then   { v162 Q2RULES G-58; OFF since 1.68 (DEFAULTS168) }
      OptIn2:= OptIn2 + ['data-clump'];
    if LoadLintConfig(AArgs).ShouldKeep('speculative-generality', {ADefaultDisabled=}True) then   { v162 Q2RULES G-59 }
      OptIn2:= OptIn2 + ['speculative-generality'];
    if LoadLintConfig(AArgs).ShouldKeep('parameter-type-too-wide', {ADefaultDisabled=}True) then   { 1.46 lane t4; OFF since 2.8 (PREC28) }
      OptIn2:= OptIn2 + ['parameter-type-too-wide'];
    for var Rt2 in REF_TYPE_RULES do   { 1.44 lane rulesf1 }
      if LoadLintConfig(AArgs).ShouldKeep(Rt2, RefTypeRuleDefaultOff(Rt2)) then OptIn2:= OptIn2 + [Rt2];
    if LoadLintConfig(AArgs).ShouldKeep('unused-enum-value', {ADefaultDisabled=}False) then   { B-ENUM; ON since ENUMRULES 2026-10-28 }
      OptIn2:= OptIn2 + ['unused-enum-value'];
    if LoadLintConfig(AArgs).ShouldKeep('unused-global', {ADefaultDisabled=}False) then   { 1.40 unusedg }
      OptIn2:= OptIn2 + ['unused-global'];
    if LoadLintConfig(AArgs).ShouldKeep('lookup-source-filtered', {ADefaultDisabled=}True) then   { 1.62 lane LOOKUP-LINT }
      OptIn2:= OptIn2 + ['lookup-source-filtered'];
    if LoadLintConfig(AArgs).ShouldKeep('read-never-assigned', {ADefaultDisabled=}False) then   { owner request #5b, 1.40 lane flow }
      OptIn2:= OptIn2 + ['read-never-assigned'];
    OptIn2:= OptIn2 + V270OptIn(LoadLintConfig(AArgs)) + UnusedGlobalSections(LoadLintConfig(AArgs));   { 2.7 NEWRULE27-A }
    { The platform library index, opened the same lazy, NEVER-MIGRATE,
      warn-and-degrade way DoLintAll opens it. It used to be nil here, and that
      was a real divergence rather than a tidiness point: global-only-uses-edge
      classifies a datamodule member by climbing its ancestry, and a project
      store alone cannot resolve TFDQuery down to TDataSet. Without this,
      lint-project would answer the demotion question "unresolved" where
      lint-all answers "behavioural" -- the two entry points disagreeing about
      whether an edge is blessed, which is exactly what the sibling-resolver
      comment above exists to prevent. Never migrate it: running schema
      migrations as a side effect of linting takes a write lock on gigabytes of
      someone else's data. }
    var ProjLibDb: string:= ResolveLibraryDb(AArgs);
    DropUnreadableLibraryDb(ProjLibDb);
    var ProjLibWhy: string;
    ProjLibStore:= OpenLibraryStoreIfCurrent(ProjLibDb, ProjLibWhy);
    if ProjLibWhy <> '' then
      EmitStatusLine(AArgs, Format('WARNING: %s -- datamodule member classification degrades to project-only.',
                                   [ProjLibWhy]));
    ProjectPhase('project-rules');
    var RunGuard: TRuleGuard:= TRuleGuard.Start('');
    BeginLintMemory;
    while RunGuard.NextPass do
    try
    if RunGuard.Open(LINT_GATE_PROJECT_RULES, True, {ASelfGuarded=}True) then
    Findings:= DRagLint.Lint.ProjectRules.TProjectLintRules.Run(
      Store, AArgs.Rule, MakeSiblingStoreResolver(AArgs, SibKeep2, SibOwned2),
      ProjLibStore, OptIn2, 0, nil, MakeSiblingProjectLister(AArgs), LoadLintConfig(AArgs).EffectiveIdeRequiredUnits);
    except
      on E: Exception do RunGuard.Failed(E);
    end;
  finally
    EndLintMemory;
    SibKeep2 .Free;
    SibOwned2.Free;
  end;
  { v0.51: interface reference cycles -- needs the AST of all project files (parsed here) }
  var Guard: TRuleGuard:= TRuleGuard.Start('');
  while Guard.NextPass do
  try
  if Guard.Open(['interface-reference-cycle'], (AArgs.Rule = '') or (AArgs.Rule = 'interface-reference-cycle')) then
  begin
    ProjectPhase('interface-reference-cycle');
    var Paths: TArray<string>:= nil;
    var Fid2 : Int64               ;
    for Fid2 in Store.GetAllFileIds do Paths:= Paths + [Store.GetFilePath(Fid2)];
    Findings:= Findings + DRagLint.Diagnostics.AstChecks.TAstChecker.CheckInterfaceCycles(Paths);
  end;
  var LayerCfg: TLintConfig:= LoadLintConfig(AArgs);
  if Guard.Open([LAYERING_RULE], LintRuleWants(AArgs.Rule + AArgs.RuleList, [LAYERING_RULE])) and RuleKeptByRun(AArgs, LayerCfg, nil)(LAYERING_RULE) then
    Findings:= Findings + LayeringFindings(AArgs, LayerCfg, Store);
  { used-unit-not-resolvable -- flags used units resolving to no known unit }
  if Guard.Open(['used-unit-not-resolvable'], (AArgs.Rule = '') or (AArgs.Rule = 'used-unit-not-resolvable')) then
  begin
    ProjectPhase('used-unit-not-resolvable');
    var LibDbPath2: string := '';
    { RQ-6b: the library is the --db a manifest library SECTION names, not a `library-` file-name prefix. }
    var LibDbs2: TArray<string>:= nil;
    if Length(AArgs.DbPaths) > 0 then LibDbs2:= ManifestLibraryDbs; // an unreadable manifest names no library: the positional fallback below applies
    for var Item in AArgs.DbPaths do
      if IsLibrarySectionDb(LibDbs2, Item) then
      begin
        LibDbPath2 := Item;
        Break;
      end;
    if (LibDbPath2 = '') and (Length(AArgs.DbPaths) > 1) then LibDbPath2 := AArgs.DbPaths[High(AArgs.DbPaths)];
    if LibDbPath2 = '' then LibDbPath2 := UsedUnitLibraryDb(AArgs);
    DropUnreadableLibraryDb(LibDbPath2, {AQuiet=}True); // the run has named it already
    if LibDbPath2 = '' then
      EmitStatusLine(AArgs, 'NOTE: used-unit-not-resolvable: not judged, no library index -- pass --library-db <lib.sqlite>');
    Findings := Findings + DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable(Store, LibDbPath2, AArgs.ProjectPath);
  end;
  { ADF Task 7: missing-doc -- store-backed (symbol_docs join); ON by default. }
  if Guard.Open(['missing-doc'], (AArgs.Rule = '') or (AArgs.Rule = 'missing-doc')) then
  begin
    ProjectPhase('missing-doc');
    Findings:= Findings + DRagLint.Lint.DocRules.TDocLintRules.RunMissingDoc(Store);
  end;
  { ADF Task 8: doc-drift -- store-backed; ON by default. --fix subset applied in
    FinalizeAndOutput (Store passed below). }
  if Guard.Open(LINT_GATE_DOC_DRIFT, (AArgs.Rule = '') or MatchText(AArgs.Rule, LINT_GATE_DOC_DRIFT)) then
    { The seealso flag MUST match what `document` wrote the managed blocks under,
    or the staleness compare measures the option difference, not drift. }
  { DoLintProject opens AArgs.DbPath itself (see the Create above), so that IS
    its primary. Since the 2026-08-25 first-wins ruling that is the same store
    DoLintAll opens (ResolveConsumerDbs' first existing entry) for an explicit
    --db list; the two verbs no longer grade a block under different stores. }
  begin
    ProjectPhase('doc-drift');
    Findings:= Findings + DRagLint.Lint.DocRules.TDocLintRules.RunDocDrift(Store, DocRenderOptionsFor(AArgs, AArgs.DbPath));
  end;
  if Guard.Open(['index rules'], True, {ASelfGuarded=}True) then { 2.9 QRULE29: *.dlrule.json }
  begin
    ProjectPhase('rules on the index');
    var IndexKept: TFunc<string, Boolean>:= RuleKeptByRun(AArgs, LoadLintConfig(AArgs), nil);
    Findings:= Findings + IndexRuleFindings(AArgs.DbPath,
      function(AId: string): Boolean begin Result:= LintRuleWants(AArgs.Rule, [AId]) and IndexKept(AId); end, '', INDEX_RULES_LINT_ALL_MS);
  end;
  except
    on E: Exception do Guard.Failed(E);
  end;
  ProjectPhase('report');
  Result:= FinalizeAndOutput(
    AArgs, Findings, DefDisabled,
    FindingsTextEmitter(AArgs),
    Store { ADF Task 8: enables the store-backed doc-drift --fix path }
  );
end; // function

{ Fills ANameToDb (lowercased manifest section name -> DB path) from the manifest the run
  reads (--config wins, exactly as DoResolveDbsList treats it -- without this the resolver
  would silently read the MACHINE's manifest while the rest of the run used the one the
  caller named, and a hermetic test could not point it anywhere). A manifest that will not
  load leaves it empty: every name is then unresolvable, which the rules read as "could not
  check". Shared by MakeSiblingStoreResolver and MakeSiblingProjectLister (1.41). }
procedure LoadSiblingNameToDb(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>);
begin
  if AsksNoOtherProject(AArgs) then Exit;
  LoadManifestNameToDb(AArgs, ANameToDb);
  var IsCopy: Boolean:= not PrimaryDbRegistered(AArgs, ANameToDb);
  if IsCopy then
  begin
    { v1511 F1: --db is not the DB the manifest registers (a lane / test COPY): the
      manifest's DBs are the REAL sibling indexes, which a run on a copy must never open.
      Each one is replaced by the file of the same name beside the --db copy when one
      exists (a copy set like v1511\_dbs\ keeps its answers), else dropped -- the rules
      read a missing sibling as "could not check". }
    var CopyDir: string:= ExtractFilePath(ExpandFileName(AArgs.DbPath));
    { v158 RC-5 (REV-157 nit 1): a copy in a WORKTREE's _D-RAG folder finds each sibling's
      copy at the same relative place under the worktree root, not beside itself. }
    var RegRoot, CopyRoot: string;
    var Mirrored: Boolean:= WorktreeMirror(AArgs.DbPath, ANameToDb.Values.ToArray, RegRoot, CopyRoot);
    for var Key: string in ANameToDb.Keys.ToArray do
    begin
      var Cand: string:= TPath.Combine(CopyDir, ExtractFileName(ANameToDb[Key]));
      if SameText(Cand, ExpandFileName(AArgs.DbPath)) or not TFile.Exists(Cand) then Cand:= '';
      if (Cand = '') and Mirrored then
      begin
        Cand:= WorktreeMirrorPath(ANameToDb[Key], RegRoot, CopyRoot);
        if (Cand <> '') and (SameText(Cand, ExpandFileName(AArgs.DbPath)) or not TFile.Exists(Cand)) then Cand:= '';
      end;
      PeerTrace('sibling-remap ' + ANameToDb[Key] + ' -> ' + (if Cand = '' then '(none)' else Cand));
      ANameToDb[Key]:= Cand;
    end;
  end;
  { B16 (1.52 BK-XPROJ): the declared peers no manifest section names -- --shared-db and the .groupproj peers. 2.8
    SIBLING28: a database that only lies beside a --db copy is none. }
  var Before: TDictionary<string, string>:= TDictionary<string, string>.Create(ANameToDb);
  try
    for var Given: string in AArgs.SharedDbs do AddNamedPeer(ANameToDb, Given);
    AddDiscoveredPeers(AArgs.DbPath, AArgs.ProjectPath, (if IsCopy then IndexedProjectFile(AArgs.DbPath) else ''), IsCopy, ANameToDb);
    { 1.68 LINTPERF3: a --library-db of this run is the platform library, never a sibling project --
      a copy set that keeps the library beside its project copies (a lane's db\ folder) had every
      cross-project pass open and scan the multi-GB library as a peer. }
    for var Key: string in ANameToDb.Keys.ToArray do
      if not Before.ContainsKey(Key) then
        for var Lib: string in AArgs.LibraryDbs do
          if (Lib <> '') and SameText(ExpandFileName(Lib), ExpandFileName(ANameToDb[Key])) then
          begin
            PeerTrace('sibling-skipped-library ' + Key + ' -> ' + ANameToDb[Key]);
            ANameToDb.Remove(Key);
            Break;
          end;
    for var Pair: TPair<string, string> in ANameToDb do
      if not Before.ContainsKey(Pair.Key) or (Before[Pair.Key] <> Pair.Value) then
        PeerTrace('sibling-discovered ' + Pair.Key + ' -> ' + Pair.Value);
  finally
    Before.Free;
  end;
end;

/// <summary>v1511 F1: True when the run's primary --db is a DB the manifest registers
/// for some project, or when no --db was given (the default scheme picked a registered
/// one).</summary>
/// <param name="AArgs">Parsed args; DbPath (the first --db) is read.</param>
/// <param name="ANameToDb">The manifest's name -> DB map (LoadManifestNameToDb).</param>
/// <returns>False for a copy, or any DB the manifest does not name.</returns>
function PrimaryDbRegistered(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>): Boolean;
begin
  if AArgs.DbPath = '' then Exit(True);
  var Primary: string:= ExpandFileName(AArgs.DbPath);
  for var Db: string in ANameToDb.Values do
    if SameText(ExpandFileName(Db), Primary) then Exit(True);
  Result:= False;
end;

/// <summary>v1511 F1 test hook: appends one line to the file named by the
/// DRAGLINT_PEER_TRACE environment variable (unset = no-op): every sibling remap,
/// sibling store open, marker peer run and skipped peer pass.</summary>
/// <param name="ALine">The event, e.g. 'peer &lt;db&gt;'.</param>
procedure PeerTrace(const ALine: string);
begin
  var TracePath: string:= GetEnvironmentVariable('DRAGLINT_PEER_TRACE');
  if TracePath = '' then Exit;
  try
    TFile.AppendAllText(TracePath, ALine + sLineBreak, TEncoding.UTF8);
  except  // dl:ok try-except-swallowed@e230 -- a test trace that cannot be written must not fail the lint run
  end;
end;

{ The manifest's lowercased section name -> DB path, as configured (no copy remap). }
procedure LoadManifestNameToDb(const AArgs: TArgs; const ANameToDb: TDictionary<string, string>);
begin
  try
    var Manifest: TIndexManifest:=
      if AArgs.WorkspaceConfig <> '' then
        TManifestIO.ParseText(TSourceFile.ReadAllText(AArgs.WorkspaceConfig), ExtractFilePath(TPath.GetFullPath(AArgs.WorkspaceConfig)))
      else TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    var Platform: string:= AArgs.CheckPlatform;
    if Platform = '' then Platform:= DetectPlatformFromDproj(Manifest, GetCurrentDir);
    if Platform = '' then Platform:= Manifest.Settings.DefaultPlatform;
    var Resolver: DRagLint.Project.Resolver.TProjectResolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      var Plan: TIndexPlan:= ResolvePlan(Manifest, [Platform], Resolver);
      for var PS in Plan.Items do
        if (PS.Name <> '') and (PS.DbPath <> '') then
          ANameToDb.AddOrSetValue(LowerCase(PS.Name), PS.DbPath);
    finally
      Resolver.Free;
    end;
  except  // dl:ok try-except-swallowed@e230 -- a manifest that will not load degrades the lint run to "could not check"; it is not an index build
  end;
end;

{ Lists the manifest's section names for SHARED-UNIT-SCOPE (1.41): the rules ask each
  section's index whether it lists a unit. Lazy: the manifest is read on the first call. }
function MakeSiblingProjectLister(const AArgs: TArgs): DRagLint.Lint.SharedScope.TSiblingProjectLister;
begin
  Result:=
    function: TArray<string>
    var
      NameToDb: TDictionary<string, string>;
    begin
      NameToDb:= TDictionary<string, string>.Create;
      try
        LoadSiblingNameToDb(AArgs, NameToDb);
        Result:= NameToDb.Keys.ToArray;
      finally
        NameToDb.Free;
      end;
    end;
end; // function
{ Maps a project NAME -- as a shared unit's own `dl:shared` header spells it --
  to an open read-only store, for `unused-public-symbol`.

  RESOLUTION IS BY MANIFEST SECTION NAME, and that works because the two
  vocabularies are already the same one: `YADF.Options.pas` opens
  `unit YADF.Options;   // dl:shared YADF, YADFOT, YADFSetup`, and the manifest
  declares sections named exactly `YADF`, `YADFOT`, `YADFSetup`. Nothing is
  guessed and nothing is matched by path shape.

  LAZY AND CACHED. The plan is resolved once, on the first call, and each store
  is opened at most once; a run whose project has no shared units never resolves
  anything at all. That matters -- this box configures ~30 indexes and opening
  them to answer a question about one routine would cost more than the rule
  saves.

  nil for an unknown name or an index that will not open. The rule treats nil as
  "could not check" and still reports, which is the safe direction: an unopened
  index is not evidence that a routine is unreferenced.

  LIFETIME IS EXPLICIT because a closure does not provide one. The captured
  dictionaries must outlive this function and die with the run, so they are
  handed to AOwned rather than to a local try/finally -- freeing them here would
  leave the closure holding dangling pointers, and not freeing them at all leaks
  once per lint run. AKeepAlive holds the opened stores for the same reason.
  Both are the caller's to free, after the rules have run. }
function MakeSiblingStoreResolver(const AArgs: TArgs;
  const AKeepAlive: TList<ISymbolStore>;
  const AOwned: TObjectList<TObject>): DRagLint.Lint.SharedScope.TSiblingStoreResolver;
var
  NameToDb: TDictionary<string, string>;
  Opened  : TDictionary<string, ISymbolStore>;
  Resolved: Boolean;
begin
  NameToDb:= TDictionary<string, string>      .Create;
  Opened  := TDictionary<string, ISymbolStore>.Create;
  AOwned.Add(NameToDb);
  AOwned.Add(Opened  );
  Resolved:= False;

  Result:=
    function(const AProjectName: string): ISymbolStore
    var
      DbPath: string;
      St    : ISymbolStore;
      RoOk  : Boolean;
    begin
      Result:= nil;
      if (AProjectName = '') or AsksNoOtherProject(AArgs) then Exit;
      if not Resolved then
      begin
        Resolved:= True; { one attempt, success or not -- a broken manifest must not be re-parsed per symbol }
        LoadSiblingNameToDb(AArgs, NameToDb);
      end;
      if Opened.TryGetValue(LowerCase(AProjectName), St) then Exit(St);
      if not NameToDb.TryGetValue(LowerCase(AProjectName), DbPath) then DbPath:= '';
      { 2.8 SIBLING28: a name no declaration resolves comes from a dl:shared header; for a copy its copy counts }
      if (DbPath = '') and not PrimaryDbRegistered(AArgs, NameToDb) then DbPath:= HeaderNamedCopy(AArgs.DbPath, AProjectName);
      if not TFile.Exists(DbPath) then Exit;
      PeerTrace('sibling-open ' + DbPath);
      NoteOtherIndex(AProjectName, DbPath, {AOpened=}False);  { stays so when the open raises }
      St:= OpenReadOnlyStore(DbPath, RoOk);
      if not RoOk then St:= nil;
      NoteOtherIndex(AProjectName, DbPath, RoOk);
      Opened.AddOrSetValue(LowerCase(AProjectName), St);
      if St <> nil then AKeepAlive.Add(St);
      Result:= St;
    end;
end; // function
/// <summary>1.54 OWNFILTER: the library folders lint-all's third-party filter knows.</summary>
/// <param name="AProjectFile">The project's .dproj / .dpr / .dpk; a missing one knows no registry roots.</param>
/// <returns>UnitNotInDprLibraryRoots, split into manifest-declared and registry folders, plus the
/// units the project file lists.</returns>
function OwnFilterLibraryScope(const AProjectFile: string): TLibraryScope;
begin
  Result:= MakeLibraryScope(UnitNotInDprLibraryRoots(AProjectFile),
    ManifestLibraryIncludeRoots(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir)), AProjectFile);
end;
/// <summary>unit-not-in-library: one finding per third-party unit the project
/// compiles that is neither a project member nor in the library.</summary>
/// <param name="AProjectFile">The project's .dproj or .dpr.</param>
/// <returns>Warnings anchored to the program file (line 1), as unit-not-in-dpr
/// anchors; nil when the closure cannot be resolved or ownership is unusable --
/// silence beats a wrong answer, the unit-not-in-dpr rule.</returns>
/// <remarks>The analysis IS reconcile-project's (same closure, same library
/// roots: registry paths plus the manifest library "include"), so the rule and
/// the verb cannot disagree. Units under the project's own roots are NOT
/// reported here -- unit-not-in-dpr's third direction owns them. The manifest
/// is the engine's (exe-dir drag-lint.json merged with the .drag-lint.json the
/// working-directory walk finds); --config is the lint configuration in a lint
/// run, not a manifest.</remarks>
function UnitNotInLibraryFindings(const AProjectFile: string): TArray<TLintFinding>;
var
  Manifest  : TIndexManifest;
  Own       : TOwnRoots;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  LibRoots  : TArray<string>;
  Reconciler: TProjectReconciler;
  RR        : TReconcileResult;
  ProjAbs   : string;
  Anchor    : string;
  Finding   : TLintFinding;
begin
  Result:= nil;
  ProjAbs:= TPath.GetFullPath(AProjectFile);
  if not TFile.Exists(ProjAbs) then Exit;
  Own:= TOwnRoots.Load(ExtractFilePath(ProjAbs));
  if Own.Error <> '' then Exit;
  { Load warns about and records a bad file (LoadError) instead of raising. }
  Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
  Resolver:= ResolveTargetStudio(ProjAbs).OpenResolver;
  try
    LibRoots:= Resolver.MembershipLibraryRoots + ManifestLibraryIncludeRoots(Manifest);
  finally
    Resolver.Free;
  end;
  Reconciler:= TProjectReconciler.Create(LibRoots, Manifest.GlobalExclude);
  try
    try
      RR:= Reconciler.Analyze(ProjAbs);
    except
      on E: Exception do
      begin
        { An unresolvable closure must not take lint down: say so, skip the rule. }
        Writeln(ErrOutput, 'drag-lint: note: unit-not-in-library skipped, closure not resolved: ', E.Message);
        Exit;
      end;
    end;
  finally
    Reconciler.Free;
  end;
  Anchor:= ChangeFileExt(ProjAbs, '.dpr');
  if not TFile.Exists(Anchor) then Anchor:= ProjAbs;
  for var Item: TReconcileItem in RR.Missing do
  begin
    if not SameText(TPath.GetExtension(Item.FilePath), '.pas') then Continue;
    if ReconcileSuggestedFix(Own, Item) <> RECONCILE_FIX_LIBRARY then Continue;
    Finding:= Default(TLintFinding);
    Finding.RuleId    := UNIT_NOT_IN_LIBRARY_RULE_ID;
    Finding.Severity  := 'warning';
    Finding.SymbolName:= Item.UnitName;
    Finding.Message   := Format(
      'Unit "%s" (%s, used by %s) is compiled through the search path but is neither a project ' +
      'member nor in the library, and it lies outside the project''s own roots (third-party). ' +
      'Fix: add its folder to the library -- drag-lint reconcile-project "%s" --only %s --apply --to library ' +
      '-- or list it in the project with --apply alone.',
      [Item.UnitName, Item.FilePath,
       (if Item.UsedBy = '' then ExtractFileName(Anchor) else Item.UsedBy),
       ProjAbs, Item.UnitName]);
    Finding.FilePath  := Anchor;
    Finding.StartLine := 1;
    Finding.StartCol  := 1;
    Result:= Result + [Finding];
  end;
end;

initialization

finalization
  { This process's stand-in directory (TH-2). Best-effort: a file another
    process still holds leaves the directory for the next run's sweep. }
  if GStandInDir <> '' then
    try
      TDirectory.Delete(GStandInDir, True);
    except  // dl:ok try-except-swallowed@7954 -- REVIEWED 2026-09-28: finalization must not raise at exit; a directory left behind is removed by the next run's dead-owner sweep
      { Any class: an exception escaping finalization is a runtime error at
        process exit, which would turn a finished lint into a failed one. }
      on E: Exception do GStandInDir:= '';
    end;

end.
