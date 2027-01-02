unit DRagLint.CLI.OtherVerbs;

/// <summary>The other verbs: info, outline, rules, rename and the refactorings, context, self-tests.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.CLI.Common;  // dl:unit DRagLint.CLI.Common accepted -- resolver_fp_key, rule_cache_warm_marker_suffix belong to the interface of that unit; this unit only reads or sets them there

/// <summary>drag-lint gain [--since yyyy-mm-dd] [--json]: sums the usage log per verb and per day.</summary>
/// <param name="AArgs">Parsed arguments; GainSince and AsJson are used.</param>
/// <returns>0 always; a missing log is an all-zero report.</returns>
function DoGain(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `outline`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoOutline(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `slice`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoSlice(const AArgs: TArgs): Integer;

/// <summary>`drag-lint rules [--json] [--category &lt;name&gt;] [--rule &lt;id&gt;[,&lt;id&gt;]] [--rules-dir &lt;dir&gt;]` --
/// emit the full rule catalog (built-ins + external .scm), or only the --rule ids.
/// Default = grouped text table; --json = the structured catalog + summary.</summary>
/// <returns>0; 2 for an unknown --rule id or a bad --standard.</returns>
function DoRules(const AArgs: TArgs): Integer;

/// <summary>`warm-rule-cache --db &lt;project.sqlite&gt; [--library-db &lt;lib.sqlite&gt;]`:
/// fills the `lint &lt;file&gt;` rule cache for a project index now.</summary>
/// <param name="AArgs">--db is required; --library-db as for `index`.</param>
/// <returns>0 when it ran (warming never fails: a problem is one warning line,
/// and the next lint fills lazily); 2 without a --db that exists.</returns>
/// <remarks>What an index run starts in the background (with --detached, which
/// also sends the output to NUL); by hand it is the synchronous warm.</remarks>
function DoWarmRuleCache(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `narrow-param`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoNarrowParam(const AArgs: TArgs): Integer;

/// <summary>drag-lint move-member --name unit.Symbol --to-unit Unit (--plan | --apply [--project P] | --preview-json) --db D:
/// moves one unit-level routine, const or type to another unit of the project, with the uses entries it needs (2.1 F21).</summary>
/// <param name="AArgs">Parsed arguments: Name, MmToUnit or MmToClass (+ MmVia), Plan / Apply / PreviewJson, ProjectPath,
/// NoCompileGate, NoBackup, AsJson. --to-class (2.2 F23) moves a class member to another class instead.</param>
/// <returns>0 planned or applied; 1 the compile gate refused the write (nothing changed); 2 a refused plan, a usage error,
/// or --apply with no project to build and no --no-compile-gate.</returns>
/// <remarks>--apply is gated like extract-method: by --project, else the database's own project, else the project that
/// names the source file; --no-compile-gate writes unbuilt. The verb listens for a stand-down while it writes.</remarks>
function DoMoveMember(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `extract-interface`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoExtractInterface(const AArgs: TArgs): Integer;

/// <summary>drag-lint extract-superclass --class C --name TBase --members a,b (--plan | --apply --project P | --preview-json)
/// --db D [--base-unit U] [--no-backup] [--no-compile-gate] [--json]: pulls members of a class up into a new base class of
/// the same unit, or (2.2 --base-unit) of a new unit U.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>RunExtractSuperclass's code; 2 on a usage error or a missing DB.</returns>
/// <remarks>Opens the DB read-only; an --apply run listens for a stand-down (shutdown / Cancel) while the gate builds.</remarks>
function DoExtractSuperclass(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `lazy-init`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLazyInit(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `create-overload`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoCreateOverload(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `lint-attributed`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLintAttributed(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `context`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoContext(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `bench-context`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoBenchContext(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `fb-snapshot`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoFbSnapshot(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `link-orm`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLinkOrm(const AArgs: TArgs): Integer;

/// <summary>drag-lint project-context: writes (or with --check verifies) the
/// project-context file beside a project.</summary>
/// <param name="AArgs">ProjectPath (--project) = .dproj or .dpr; CheckPlatform
/// (--platform) and ConfigPath (--config) override the active selection; Output
/// (--out) overrides the destination; AsJson prints the file text; WikiCheck
/// (--check) verifies instead of writing.</param>
/// <returns>0 written / fresh; 1 --check found the file missing, unreadable or stale;
/// 2 usage error (no project, missing file, a .dpr with no .dproj and no
/// --platform/--config).</returns>
/// <remarks>Touches no index and needs no --db. Writes only the context file.</remarks>
function DoProjectContext(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `shared-unit`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoSharedUnit(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `bookmarks`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoBookmarks(const AArgs: TArgs): Integer;

/// <summary>drag-lint info [--json] -- prints engine self-info: version, build
/// date (from the exe's own file timestamp), MIT license, description,
/// tree-sitter ABI numbers AND the on-disk stamp of each loaded grammar DLL,
/// the extractor and resolver versions, the grammar DLLs' content identity (text
/// form; v1511 D01), capabilities (FTS5, CLI verb count), the exe path, and the
/// build platform.
/// Each repeatable --db adds that index's staleness verdict (see
/// ComputeInfoIndexVerdict) -- an `indexes` array under --json, and an
/// `index: <path>  verdict: <v>` line (plus an indented `remedy:` line when one
/// is owed) in the text form. Read-only; no side effects. --json emits the
/// stable schema "info/1"; without it, a human-readable block. Consumed by the
/// IDE About box.</summary>
/// <returns>0 always.</returns>
/// <remarks>v(ADP3 T4f, register K20): the numbers under `tree_sitter` are ABI
/// versions, not grammar versions, and the text form now says so. `dll_delphi13`
/// / `dll_dfm` are ADDITIVE to schema info/1 -- `delphi13` and `dfm` keep their
/// meaning, so an existing consumer (the IDE About box) is unaffected.</remarks>
function DoInfo(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `generate-docs`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoGenerateDocs(const AArgs: TArgs): Integer;

/// <summary>drag-lint create-enum-helper --qname &lt;TEnum&gt; [--apply|--json|
/// --no-backup] [--methods &lt;csv&gt;] [--tostring rtti|case] [--db PATH].
/// Generates a Byte-family record helper for an enum type via
/// TEnumHelperRefactoring.Build (Resolve+Generate+Place). Dry-run (preview)
/// unless --apply. Mirrors the `document --qname` verb's shape.</summary>
/// <param name="AArgs">Consumes QName (--qname), DbPath (--db), Apply,
/// NoBackup, AsJson, EnumMethodsStr (--methods), EnumToString (--tostring).</param>
/// <returns>0 when Action=ehaBuilt (preview, --json, or --apply all succeed);
/// 1 when the enum resolves but Build refuses (ehaExists/ehaNoImplSection) or
/// AEnumQName does not resolve (ehaNotFound) or the compile gate refuses; 2 on a usage/db error or when --apply
/// finds no project to build (REFUSED (no-project); --no-compile-gate writes unbuilt).</returns>
/// <remarks>Idempotent: once the generated helper is indexed, a second
/// --apply run resolves Action=ehaExists and makes no edit (Build never
/// overwrites a hand-written or previously-generated helper). Refusal reasons
/// are written to stderr (and to the JSON 'action'/'file' fields under
/// --json) so scripts can detect them independently of stdout.</remarks>
function DoCreateEnumHelper(const AArgs: TArgs): Integer;

/// <summary>drag-lint helpers-of &lt;T&gt; [--json] [--db PATH]. Prints every
/// record/class helper edge targeting type T by NAME anywhere in the indexed
/// codebase, via ISymbolStore.FindHelpersOfType. Read-only; used by the IDE
/// menu enablement predicate (Task 8). Note: the enum-helper generator's own
/// existing-helper guard uses the symbol-identity-scoped
/// FindHelpersOfTypeSymbol (Task 9b), not this bare-name verb.</summary>
/// <param name="AArgs">Consumes Name (positional &lt;T&gt; or --name), DbPaths
/// (every --db is read; a helper listed twice is one row), AsJson.</param>
/// <returns>0 always (zero edges is a valid, non-error result -- "no helper
/// exists yet" is exactly what the IDE enablement check wants to see); 2 on a
/// usage/db error.</returns>
function DoHelpersOf(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `safe-delete`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoSafeDelete(const AArgs: TArgs): Integer;

/// <summary>drag-lint extract-method --file &lt;F&gt; --from-line &lt;L1&gt;
/// --to-line &lt;L2&gt; --name &lt;N&gt; [--json|--apply|--no-backup]. Pulls the
/// complete-statement run [L1..L2] out of its enclosing routine in F into a
/// new method/procedure named N, replacing the run with a call. Single-file,
/// no index/--db needed (TExtractMethodRefactoring.Build parses F directly).</summary>
/// <param name="AArgs">Parsed CLI args; consumes InFile (--file), FromLine
/// (--from-line), ToLine (--to-line), Name (--name), AsJson, Apply,
/// NoBackup.</param>
/// <returns>0 on success (dry-run preview, --json edit set, or --apply
/// applied); 2 on a refused/unsafe selection or usage error.</returns>
/// <remarks>Dry-run (default) prints TExtractMethodRefactoring.RenderDryRun;
/// --json prints the raw TTextEdit array; --apply writes via
/// TTextEditApplier.Apply (backup unless --no-backup). Every refusal reason
/// is written to stderr so scripts can capture it independently of stdout.</remarks>
function DoExtractMethod(const AArgs: TArgs): Integer;

/// <summary>drag-lint change-signature --name &lt;QName[/N]&gt; (--add "&lt;decl&gt;=&lt;default&gt;" | --remove &lt;param&gt; |
/// --order a,b,c) --db &lt;db&gt; [--plan | --apply] [--position N] [--keep-default] [--project &lt;X.dproj&gt;] [--json]
/// [--no-backup] [--no-compile-gate]: adds, removes or reorders one parameter of a routine, its declaration, its
/// implementation header and every certain call site (2.1 R05).</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>0 planned (or applied); 1 the gate rolled the write back; 2 a usage error, a missing or stale DB, a
/// refusal (stderr: REFUSED (code): reason) or no project to build under --apply.</returns>
/// <remarks>Plan by default; --apply writes all files or none, through the compile gate unless --no-compile-gate
/// (as extract-method). The planner refuses rather than guess: ambiguous callers, method-pointer use, a .dfm
/// handler, an overload collision, an override or interface family, a caller outside the project, a parameter the
/// body reads, a comment the rewrite would lose. Limits: a block comment inside a kept argument moves with it (any
/// other comment in a rewritten list refuses), a multi-line call is joined onto its first line, and any unresolved reference carrying the routine's name refuses the plan.</remarks>
function DoChangeSignature(const AArgs: TArgs): Integer;

/// <summary>drag-lint exception-facts (--target R | --name T) --db D [--json]: which routine raises and
/// handles which exception type, one row per site. Spec 2026-11-06-raise-handle-type-facts, 3.3.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>0 with rows or without; 2 on a usage error or a missing or stale DB.</returns>
/// <remarks>Read-only. An empty answer is exit 0: a routine that raises nothing is an answer.</remarks>
function DoExceptionFacts(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `find-dead-code`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoFindDeadCode(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `lint-tree`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLintTree(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `rename`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoRename(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `compile-check`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoCompileCheck(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `refresh-findings`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoRefreshFindings(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `ghost-recover`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoGhostRecover(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `generate-test`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoGenerateTest(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `check-ast`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoCheckAst(const AArgs: TArgs): Integer;

/// <summary>v0.82: drag-lint dump-refs &lt;file&gt; --db PATH -- diagnostic dump of
/// every indexed reference in &lt;file&gt;, one per line, as
/// name_text|start_line|enclosing_symbol_id|enclosing_symbol_name. The enclosing
/// name is resolved from enclosing_symbol_id (empty when 0/NULL). Used to verify
/// per-file enclosing-method attribution (refs.enclosing_symbol_id).</summary>
/// <param name="AArgs">Parsed CLI args; Target is the source file, DbPath the index.</param>
/// <returns>0 on success, 2 on usage error / missing file / file not indexed / stale db.</returns>
function DoDumpRefs(const AArgs: TArgs): Integer;

/// <summary>PP-Task-2: drag-lint dump-pp-lex --file PATH -- diagnostic dump of
/// the directive lexer output. Reads the file at --file, runs LexDirectives, and
/// prints ONE LINE PER CHUNK as kind|dir|srcStart|srcEnd|line|value-escaped
/// (newline bytes in value rendered as a literal backslash-n so each chunk is one
/// line). Used by tests/preprocess/run_lexer.ps1 to verify the port of lexer.js.</summary>
/// <param name="AArgs">Parsed CLI args; InFile (--file) is the source to lex.</param>
/// <returns>0 on success, 2 on usage error / missing file.</returns>
function DoDumpPpLex(const AArgs: TArgs): Integer;

/// <summary>N-06: drag-lint dump-parse-uses --file PATH -- diagnostic dump of
/// what the Delphi parser reports for one file's uses clauses, WITHOUT
/// preprocessing or an index. Line 1 is implementation_line TAB N (0 = none);
/// then one line per uses entry: use TAB section TAB unit TAB start_line.</summary>
/// <param name="AArgs">Parsed CLI args; InFile (--file) is the source to parse.</param>
/// <returns>0 on success, 2 on usage error / missing file.</returns>
function DoDumpParseUses(const AArgs: TArgs): Integer;

/// <summary>PP-Task-3: drag-lint dump-pp-eval --expr "E" [--define SYM]... [--numeric K=V]...
/// -- diagnostic dump of the {$IF expr} evaluator. Builds a defines dictionary
/// (each --define lowercased -> True) and a numeric dictionary (each --numeric
/// K=V lowercased K -> integer V), calls EvalPPExpr, and prints the lowercase
/// literal 'true' or 'false'. Used by tests/preprocess/run_expr.ps1 to verify the
/// port of evalExpr.js.</summary>
/// <param name="AArgs">Parsed CLI args; PpExpr (--expr) is the expression,
/// PpDefines (--define) the symbols, PpNumeric (--numeric K=V) the numeric map.</param>
/// <returns>Always 0 (the boolean result is on stdout; a bad --numeric token is
/// skipped rather than treated as an error, matching the evaluator's conservatism).</returns>
function DoDumpPpEval(const AArgs: TArgs): Integer;

/// <summary>PP-Task-4/6: drag-lint preprocess-file --file PATH [--define SYM]...
/// [--numeric K=V]... [--include-mode off|defines-only] -- diagnostic dump of the
/// chunk processor. Reads --file as raw BYTES, builds a TDefineProfile from the
/// repeatable --define (lowercased) and --numeric (K=V) flags, and a TPPOptions
/// whose IncludeMode is --include-mode (default 'off') and whose BaseDir is the
/// directory of --file (so a {$I config.inc} resolves next to the source), runs
/// Preprocess, and writes the resulting BYTES to stdout VERBATIM via WriteFile on
/// the raw stdout handle -- no Writeln, so no CR injection, no encoding change, no
/// trailing newline. This keeps the output byte-for-byte comparable to the JS
/// oracle (offset-identity invariant). Used by tests/preprocess/*.ps1.</summary>
/// <param name="AArgs">Parsed CLI args; InFile (--file) is the source; PpDefines
/// (--define) the symbols; PpNumeric (--numeric K=V) the numeric map;
/// PpIncludeMode (--include-mode) the include strategy; PpTolerances
/// (--tolerances, v1.2.1 #5) opts into the dcc-tolerance ';' replacement pass
/// (offset-identity preserved -- replacement, never insertion).</param>
/// <returns>0 on success, 1 when the stdout write fails or is short, 2 on usage error / missing file.</returns>
function DoPreprocessFile(const AArgs: TArgs): Integer;

/// <summary>PP-Task-7: drag-lint pp-profile [--dproj PATH] [--platform Win32|Win64]
/// [--config Release|Debug] [--in FILE [--db DB]] -- diagnostic dump of the define-profile resolver.
/// With --in FILE (LSP C10) it first prints dproj= / platform= / config= /
/// source=builtins|dproj|delphilsp (the .dproj comes first, delphilsp.json only when it has no Config marker) / digest= lines and a blank line, then the symbols of
/// the profile the FILE's own project's ACTIVE build gives it (built-ins when no .dproj owns it).
/// With --dproj it resolves ProfileFromDproj (platform built-ins UNION the .dproj
/// Base + selected-config DCC_Define symbols); without --dproj it dumps
/// PlatformBuiltins for the platform. Prints the resolved defines SORTED, one
/// lowercased symbol per line, so tests/preprocess/run_profile.ps1 can grep for
/// membership; then (lane INC2) the effective values as 'name=value' and the switch
/// states as '$x+' / '$x-' (PpProfileValueLines). --platform defaults to Win64,
/// --config to Release.</summary>
/// <param name="AArgs">Parsed CLI args; PpDproj (--dproj) the project;
/// CheckPlatform (--platform) the target; WorkspaceConfig (--config) the
/// config.</param>
/// <returns>0 always (a missing .dproj degrades to built-ins, never an error).</returns>
function DoPpProfile(const AArgs: TArgs): Integer;

/// <summary>FIX-6 (owner ruling 2026-09-16, C9): drag-lint project-facts
/// --dproj PATH [--platform win32|win64] [--config Release|Debug] [--db PATH]
/// [--json] -- what the project's BUILD does for one platform + config: the
/// defines that are ON and which group, option set or built-in turns each on;
/// every &lt;Import&gt;; the output paths; the runtime packages; and a notice
/// for a post-processor (EurekaLog, madExcept) whose define is on but whose
/// build step no import brings in.</summary>
/// <param name="AArgs">PpDproj (--dproj, required), CheckPlatform
/// (--platform, default Win64), WorkspaceConfig (--config, default Release),
/// DbPath (--db, optional: adds the units that reference each active
/// post-processor), AsJson.</param>
/// <returns>0 on a report; 2 when --dproj is missing or not a file, or --db
/// names a file that does not exist.</returns>
/// <remarks>A report verb, not a lint rule: no index is needed, none is
/// written. Guarded by tests\autotest\run_project_facts.ps1.</remarks>
function DoProjectFacts(const AArgs: TArgs): Integer;

/// <summary>Implements the resolve-dbs command: prints the ordered consumer
/// DB list a tool (query/lsp/serve) would open when invoked with no
/// explicit --db flags.  Useful for scripting and diagnostics.</summary>
/// <param name="AArgs">Parsed CLI arguments; uses CheckPlatform, WorkspaceConfig,
///   AsJson, ProjectPath.  When DbPaths is non-empty (explicit --db flags) those
///   paths are printed as-is (matching ResolveConsumerDbs behaviour).</param>
/// <returns>0 for the list form (always). For the --project form: 0 and one DB
/// path on stdout when exactly one section owns the project; 2 when none or
/// several do, with the reason and the claiming section names on stderr.</returns>
/// <remarks>--project answers "which single DB should a WRITER target for this
/// project", via DRagLint.Index.Manifest.ResolveProjectDb -- the same function
/// the IDE plugin's Rebuild Index action uses, which is what makes that
/// resolution testable outside the IDE.
/// Not thread-safe; call from the main thread only.</remarks>
function DoRegisterProject(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `resolve-dbs-list`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoResolveDbsList(const AArgs: TArgs): Integer;

/// <summary>A self-test: text search is there.</summary>
/// <returns>The exit code.</returns>
function DoSelfTestFts5: Integer;

/// <summary>A self-test: the schema of an index.</summary>
/// <param name="ADbPath">The index.</param>
/// <returns>The exit code.</returns>
function DoSelfTestSchema(const ADbPath: string): Integer;

/// <summary>Runs the verb `test-store-freshness`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoTestStoreFreshness(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `self-test`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoSelfTest(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `library-drift`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoLibraryDrift(const AArgs: TArgs): Integer;

/// <summary>`manifest where [--json]`: which manifest, log folder and library folder this
/// process resolves, and why, plus the local .drag-lint.json found from the working folder and
/// what it does (1.67: an "indexes" block replaces the manifest's whole; JSON key "local").
/// Read-only: it creates, moves and renames nothing.
/// `manifest migrate` is handed to <see cref="DoManifestMigrate"/>.</summary>
/// <param name="AArgs">SubCommand must be `where` or `migrate`; AsJson selects the JSON shape.</param>
/// <returns>0, also when the resolved file does not exist; 3 for any other subcommand.</returns>
function DoManifest(const AArgs: TArgs): Integer;

/// <summary>Runs the verb `health-report`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoHealthReport(const AArgs: TArgs): Integer;

/// <summary>2.2 LSPLINT: lint-all with guard 2 -- RunLintAllOnce, preceded by a quiet DL-only collecting run when an index
/// of the run holds lsp edges (DRagLint.CLI.EdgeMode.RunWithLspAttribution). Each run gets its own run memos.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>The exit code of the real run.</returns>
function RunLintAll(const AArgs: TArgs): Integer;

/// <summary>`team-export`: a lint-all run whose findings go into a bundle (DRagLint.CLI.TeamExport).</summary>
/// <param name="AArgs">Parsed CLI args; Output is the store folder.</param>
/// <returns>0 = written; 1 = failure; 2 = usage error.</returns>
/// <remarks>A flag that narrows the run or writes something else is refused: a bundle always holds the whole result. The
/// per-rule time budget is off, because a rule skipped on a slow machine would look like fixed findings.</remarks>
function DoTeamExport(const AArgs: TArgs): Integer;

/// <summary>`pr-report`: a lint-all run whose findings go into a pull-request comment (DRagLint.CLI.PrReport).</summary>
/// <param name="AArgs">Parsed CLI args; Output is the comment file, PrBase the base revision.</param>
/// <returns>0 = written, status pass; 1 = written, status fail (--fail-on); 2 = usage error or nothing written.</returns>
/// <remarks>Refuses the flags that narrow the run or write something else, like team-export. Never posts anything.</remarks>
function DoPrReport(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.CLI.CodePages,
  DRagLint.Core.DelphiName,
  DRagLint.CLI.JsonAnswers { 2.8 JSON28 },
  DRagLint.CLI.JsonGuard,
  DRagLint.CLI.ApplyResult,
  DRagLint.Core.ReparseEstimate,
  DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- drag_home_dir, draglint_description, draglint_extractor_version, draglint_resolver_version, draglint_version belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.CLI.WriteTarget // dl:unit DRagLint.CLI.WriteTarget accepted -- the refusal code belongs to the unit that decides which file a unit argument or a qualified name writes; this unit only prints it
  , Winapi.Windows
  , DRagLint.Refactor.Preview { 2.1 F01: --preview-json, refactor-preview/1 }
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Query.Regions { 1.56 IDX-U: outline region rows }
  , DRagLint.Charts.TestShow { v210 N21: context's coverage / test-result line }
  , DRagLint.CLI.Communities
  , DRagLint.Graph.Community { v210 G01: communities verb + report section }
  , DRagLint.CLI.TeamExport { team-export verb: the bundle of a lint-all run }
  , DRagLint.CLI.PrReport { pr-report verb: the pull-request comment of a lint-all run }
  , DRagLint.Query.IdentWords { SelfTestIdentWords -- selftest ident-words (concept search, XERJ item 5) }
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }
  , System.SysUtils
  , System.Classes
  , System.Hash
  , System.IOUtils
  , DRagLint.CLI.LibraryReady { library-first resolve: readiness probe + platform choice (plan 2026-10-28) }
  , DRagLint.CLI.LibraryMarker { the project DB's library_resolve_state marker: JSON, decision table, notice }  // dl:unit DRagLint.CLI.LibraryMarker accepted -- libstate_pending belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.HelpText { WriteVerbReference -- the generated verb reference of --help (featuregen, P7) }
  , DRagLint.Core.Versions // dl:unit DRagLint.Core.Versions accepted -- the schema_meta keys travel with the gate that reads them: INDEXER_FINGERPRINT_META_KEY (never-downgrade) and REBUILD_IN_PROGRESS_META_KEY (B-23, cleared on a completed walk)
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.Generics.Collections
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , System.Character { TCharacter.ConvertFromUtf32 -- the convert-apply encoding guard }
  , Data.DB
  , FireDAC.Comp.Client
  , TreeSitter
  , DRagLint.Core.ForwardStub { C2.5: PairForwardStubs/HasChildInSet -- `outline` tags a forward stub row (S6) }
  , DRagLint.Lint.RuleCache
  , DRagLint.Index.LibraryOracle { TLibraryOracle -- find-callees binds a value receiver typed by name to a library routine (item 4) }
  , DRagLint.Lint.Autofix { IsFixableRule & co. + BuildAutofixEdits -- the autofix registry (lane A0) }
  , DRagLint.Lint.FixTier { 2.4 DLAUTOFIX24: certain / possible / suggestion per --fix row, the pre-fix nets }
  , DRagLint.Refactor.NarrowParam { lane 144 item 2: narrow-param }
  , DRagLint.Refactor.ExtractInterface { lane 146 g3: extract-interface }
  , DRagLint.Refactor.LazyInit { lane 146 g3: lazy-init }
  , DRagLint.Lint.TargetCompiler { --target-compiler: ResolveTargetCompiler, TTargetRuleGate (1.38) }  // dl:unit DRagLint.Lint.TargetCompiler accepted -- target_compiler_auto belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.TargetStudio { GH #13: the library path of the project's Delphi }
  { DRagLint.Core.Model moved to the INTERFACE uses (for DRAGLINT_VERSION); it
    must not be listed twice. }
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Indexer
  , DRagLint.Analysis.LintTree
  , DRagLint.Storage.SQLite
  , DRagLint.Storage.FileMembership { DbContainsFile: membership probe for resolve-dbs --in; ConnectReadOnly: the raw reader open }
  , DRagLint.Parser.Delphi13
  , DRagLint.Parser.DFM
  , DRagLint.Parser.Sql
  , DRagLint.Parser.Markdown
  , DRagLint.Parser.TextDoc
  , DRagLint.Sql.FbSnapshot
  , DRagLint.Sql.OrmLinker
  , DRagLint.Core.UsageLog { RecordUsage + BuildGainReport behind `gain` }
  , DRagLint.Core.BackupFile { RequireWritable }
  , DRagLint.FieldRepo.DfmWrite { TDfmwOutput }
  , DRagLint.Refactor.LastChange { undo-change }
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.Core.ControlChannel // dl:unit DRagLint.Core.ControlChannel accepted -- the wire constants travel with the pipe: the channel behind `stop-now`, and the lsp-only gate
  , DRagLint.Core.StudioEnv { TStudioEnv: the ONLY source of a RAD Studio path }
  , DRagLint.Lint.Config
  , DRagLint.Lint.RuleCatalog
  , DRagLint.Lint.Compliance
  , DRagLint.Lint.SharedUnit
  , DRagLint.Lint.Bookmarks { bookmarks verb: dl:bk comment anchors (E-BOOKMARKS) }
  , DRagLint.Project.Resolver
  , DRagLint.Project.ContextFile
  , DRagLint.Project.OwnRoots
  , DRagLint.Project.Facts
  , DRagLint.Project.DefineProfile
  , DRagLint.Context.Bundler
  , DRagLint.Refactor.Rename
  , DRagLint.Refactor.RenameProof
  , DRagLint.Query.NamedInStrings
  , DRagLint.Refactor.DeleteComponent
  , DRagLint.Refactor.TextEdit
  , DRagLint.Refactor.MultiProjectRename { a naming fix on a unit several project DBs own (lint --fix) }
  , DRagLint.Refactor.DocStub
  , DRagLint.Doc.Regions
  , DRagLint.Doc.Harvest
  , DRagLint.Refactor.DeadCode
  , DRagLint.Refactor.TestStub
  , DRagLint.Refactor.ExtractMethod
  , DRagLint.Refactor.ChangeSignature { 2.1 R05: change-signature }
  , DRagLint.Refactor.ChangeSignature.Family { 2.13: UnreadUses }
, DRagLint.CLI.ChangeSignature
  , DRagLint.CLI.AmbigHint
  , DRagLint.CLI.MoveMember { 2.1 F21: move-member }
  , DRagLint.CLI.CreateOverload { 2.1 F15: create-overload }
  , DRagLint.CLI.ExtractSuperclass { 2.1 F18: extract-superclass }
  , DRagLint.Query.ExceptionFacts
  , DRagLint.Refactor.CompileGate
  , DRagLint.Refactor.EnumHelper
  , DRagLint.Diagnostics.CompileCheck
  , DRagLint.Diagnostics.AstChecks
  , DRagLint.CLI.EdgeMode { 2.2 LSPLINT: edge census, [lsp] attribution, edge-mode guard of baselines }
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Core.Notices { 2.4 META24: the notice registry, the partition and the notices-file / SARIF writers }
  , DRagLint.Diagnostics.FlowChecks
  , DRagLint.Index.Manifest
  , DRagLint.Index.ManifestWrite
  , DRagLint.Index.Glob
  , DRagLint.Index.IgnoreFiles
  , DRagLint.Index.Closure
  , DRagLint.Index.Plan
  , DRagLint.Index.DbSelect
  , DRagLint.Index.Drift
  , DRagLint.Index.Freshness { ProbeIndexFreshness -- the 2026-08-13 staleness ruling }
  , DRagLint.Index.Coverage
  , DRagLint.Preprocess.Types
  , DRagLint.Preprocess.Lexer
  , DRagLint.Preprocess.Expr
  , DRagLint.Preprocess
  , DRagLint.Preprocess.Profile
  , DRagLint.CLI.GraphRender // cycles --render (1.69 SHOW-GRAPH)
  , DRagLint.Report.HealthStore // report verb (1.69 CHART-REPORT)
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.VerifyEdit { verify-edit verb (1.70 LSPV-4) }
  , DRagLint.FieldRepo.Locate { LocateFieldRepository: the repo line of resolve-dbs --project (1.53 FR-SCHEMA) }
  , DRagLint.Core.IndexRunState // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser and the wording of its value
  , DRagLint.CLI.CallGraph { call-graph verbs: find-callees / call-path / call-graph / reverse-calltree / butterfly (v1511 SPLIT) }
  , DRagLint.CLI.Support  // dl:unit DRagLint.CLI.Support accepted -- indexer_fp_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.IndexRun
  , DRagLint.CLI.RenameUnit
  , DRagLint.CLI.LintRun;  // dl:unit DRagLint.CLI.LintRun accepted -- glintrunsink, gruntargetgate belong to the interface of that unit; this unit only reads or sets them there
function HintLibraryDb(const AArgs: TArgs): string            ; forward;

/// <summary>ResolveProjectWriteDbIn over the manifest loaded from AStartDir.</summary>
/// <param name="AVerb">Verb name for the message prefix.</param>
/// <param name="AProjectFile">The --project argument.</param>
/// <param name="AStartDir">Where the local-manifest search starts.</param>
/// <returns>The DB path to write, or '' to refuse.</returns>
function ResolveProjectWriteDb(const AVerb, AProjectFile, AStartDir: string): string;
begin
  Result:= '';
  try
    Result:= ResolveProjectWriteDbIn(AVerb, AProjectFile, TManifestIO.Load(ExtractFilePath(ParamStr(0)), AStartDir));
  except
    on E: Exception do
    begin
      Result:= '';
      Writeln(ErrOutput, Format('ERROR: %s: could not load the manifest (%s: %s).', [AVerb, E.ClassName, E.Message]));
    end;
  end; // try
end;

function DoGain(const AArgs: TArgs): Integer;
begin
  Writeln(BuildGainReport(UsageLogPath, AArgs.GainSince, AArgs.AsJson));
  Result:= 0;
end;

// v0.42: drag-lint outline --file <path.pas> [--db <path>] [--format text|json]
// Lists every symbol declared in one file, ordered by position. Backs the
// IDE Structure form (which previously mis-used the class-scoped 'surface').
// JSON shape: [{"kind","name","qname","line","signature","modifiers"}, ...]
// Exit 2 on usage error / db missing, 0 otherwise (empty list is not an error
// -- a file with no indexed symbols legitimately returns []).
{ THE READER-SIDE DB RESOLUTION, KEYED ON THE FILE BEING READ.

  `outline --file X` resolved only through AArgs.DbPath, which is driven by
  --platform / the cwd / the manifest default and knows nothing about X. So a
  file covered by three indexes could be told none existed. Measured
  2026-09-16, and reported INDEPENDENTLY TWICE by the converter team (their
  own ConvRules.Usage.pas, and ORM3's COMMON\OBJECTS\iFOLDERS.PAS):

    resolve-dbs --in ...\iFOLDERS.PAS  -> Micronite2027, MicroniteMW1Service,
                                          TestMicroniteObjects
    outline --file ...\iFOLDERS.PAS    -> "no project database resolves here"

  Two statements about the same file at the same moment, and the second is the
  false one. It is the worse kind of false: it names a REMEDY ("pass --db") for
  a condition that does not hold, so the reader goes looking for a missing
  index instead of a resolution bug.

  This mirrors `resolve-dbs --in` (DoResolveDbsList): the same manifest load,
  the same ResolveReadDbs, the same OrderDbsByMembership with DbContainsFile.
  Kept as a small helper rather than by calling that routine, because
  DoResolveDbsList also PRINTS and carries display-only branches. If the two
  ever disagree, `resolve-dbs` is the authority and THIS is the copy to fix --
  a consumer disagreeing with the verb whose whole job is to answer "which
  database covers this file" is a defect by definition. }
  { Pure: manifest in, ordered DB list out. `resolve-dbs --in` loads its own
    manifest (it honours --config and must exit 2 on a bad one), so the LOAD
    stays with each caller and only the RESOLUTION is shared. Two copies of
    this ordering is precisely how outline and resolve-dbs came to disagree. }
function ResolveReadDbsForFileWith(const AManifest: TIndexManifest; const AArgs: TArgs): TArray<string>;
var
  Paths: TArray<string>;
begin
  Paths:= ResolveReadDbs(AManifest, AArgs.ProjectPath, AArgs.InFile);

  var ActiveDb: string:= '';
  var ActClaimants: TArray<string>:= nil;
  if (AArgs.ProjectPath <> '') and (ResolveProjectDb(AManifest, AArgs.ProjectPath, ActiveDb, ActClaimants) <> pdmUnique) then ActiveDb:= '';
  Paths:= OrderDbsByMembership(Paths, ActiveDb, AArgs.InFile, DbContainsFile);

  { MEMBERSHIP FIRST, FOLDERS ONLY AS A FALLBACK. ResolveReadDbs answers from
    the manifest -- the active project's DB plus the section whose ROOTS contain
    the file's folder -- which is EMPTY for any member unit living outside its
    .dproj's own folder. That is most of ORM3 (COMMON\OBJECTS\iFOLDERS.PAS) and
    most of this repo. So the probe below asks the indexes themselves.

    HOLDERS LEAD, THEY DO NOT REPLACE. run_project_db_resolve.ps1 contracts that
    this resolution is a PERMUTATION of the candidates, never a shorter list, so
    browsing library and third-party source keeps working when membership is
    unknown. Returning holders alone would trade one silent miss for another. }
  var MemberDbs: TArray<string>:= nil;
  var ProbePlatform: string:= AArgs.CheckPlatform;
  if (ProbePlatform = '') and (AArgs.ProjectPath <> '') then ProbePlatform:= PlatformOfDproj(AArgs.ProjectPath); // the project's OWN dproj before the CWD guess (L-C20)
  if ProbePlatform = '' then ProbePlatform:= DetectPlatformFromDproj(AManifest, GetCurrentDir);
  if ProbePlatform = '' then ProbePlatform:= AManifest.Settings.DefaultPlatform;
  try
    var MemResolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      for var Cand: string in TDbSelect.Resolve(AManifest, ProbePlatform, MemResolver, True) do
        if DbContainsFile(Cand, AArgs.InFile) then
        begin
          SetLength(MemberDbs, Length(MemberDbs) + 1);
          MemberDbs[High(MemberDbs)]:= Cand;
        end;
    finally
      MemResolver.Free;
    end;
  except
    on E: Exception do
    begin
      { A probe failure must not turn a working folder answer into no answer. }
      MemberDbs:= nil;
      Writeln(ErrOutput, System.SysUtils.Format('NOTE: membership probe failed (%s: %s); falling back to folder resolution.',
                                [E.ClassName, E.Message]));
    end;
  end;
  if Length(MemberDbs) > 0 then
  begin
    var Merged: TArray<string>:= OrderDbsByMembership(MemberDbs, ActiveDb, AArgs.InFile, DbContainsFile);
    for var Prev: string in Paths do
    begin
      var Already: Boolean:= False;
      for var Have: string in Merged do
        if SameText(Have, Prev) then
        begin
          Already:= True;
          Break;
        end;
      if not Already then
      begin
        SetLength(Merged, Length(Merged) + 1);
        Merged[High(Merged)]:= Prev;
      end;
    end;
    Paths:= Merged;
  end;
  Result:= Paths;
end; // function

function ResolveReadDbsForFile(const AArgs: TArgs): TArray<string>;
var
  Manifest: TIndexManifest;
begin
  Result:= nil;
  { An explicit --db is an instruction, not a hint: honour it untouched. }
  if Length(AArgs.DbPaths) > 0 then Exit(AArgs.DbPaths);
  if AArgs.InFile = '' then Exit;
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
  except  // dl:ok try-except-swallowed@4c6b -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
    { No manifest is not an error here -- the caller falls back to its old
      single-path behaviour and reports that in its own words. }
    on E: Exception do Exit;
  end;
  Result:= ResolveReadDbsForFileWith(Manifest, AArgs);
end; // function

/// <summary>Outlines ONE source file from a fresh parse, into a throw-away database that is
/// deleted before the call returns -- the answer for a path no index holds.</summary>
/// <param name="APath">The source file; read from disk, expanded to a full path.</param>
/// <returns>The file's symbol rows in position order; empty when it parses to none.</returns>
/// <remarks>Used by outline only; never touches a real index.</remarks>
function OutlineFreshParse(const APath: string): TArray<TSymbol>;
var
  TmpDb  : string         ;
  Store  : ISymbolStore   ;
  Indexer: IIndexer       ;
  Full   : string         ;
begin
  Result:= nil;
  Full:= ExpandFileName(APath);
  TmpDb:= TPath.Combine(TPath.GetTempPath, 'dl-outline-' + IntToStr(GetCurrentProcessId) + '.sqlite');
  Store:= TSQLiteSymbolStore.Create(TmpDb);
  try
    Store.Migrate;
    Indexer:= TIndexer.Create(Store, [TDelphi13Parser.Create, TDFMParser.Create, TFirebirdSqlParser.Create, TMarkdownParser.Create, TTextDocParser.Create], Default(TDocConfig));
    Indexer.IndexFile(Full);
    Result:= Store.FindSymbolsByFile(Full);
  finally
    Indexer:= nil;
    Store:= nil;
    for var Ext in ['', '-wal', '-shm', '-journal'] do
      System.SysUtils.DeleteFile(TmpDb + Ext);
  end;
end; // function

{ The first indexed file with the leaf name of pFile, '' when there is none or when pFile itself is indexed. }
function NamesakeOf(const pStore: ISymbolStore; const pFile: string): string;
begin
  Result:= '';
  if pStore.FindFileIdByPath(ExpandFileName(pFile)) >= 0 then Exit; { indexed: a file without symbols }
  for var Stamp: TFileStamp in pStore.GetAllFileStamps do
    if SameText(ExtractFileName(Stamp.Path), ExtractFileName(pFile)) then Exit(Stamp.Path);
end;

function DoOutline(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore   ;
  Syms : TArray<TSymbol>;
  S    : TSymbol        ;
  JArr : TJSONArray     ;
  JObj : TJSONObject    ;
begin
  if AArgs.InFile = '' then
  begin
    ReportNotFoundFor((AArgs.AsJson or SameText(AArgs.Format, 'json')), 'Usage: drag-lint outline --in <path.pas> ' + '[--db <path>] [--format text|json] [--json]');
    Exit(2);
  end;
  { 2.5 OUTLINEMISSING25: a path that is not on disk is answered here, with the CLI's usual not-found exit 2; the region
    scan below reads the file and used to end in a FATAL EFileNotFoundException for an indexed-but-deleted or mistyped path. }
  if not TFile.Exists(AArgs.InFile) then
  begin
    ReportNotFoundFor((AArgs.AsJson or SameText(AArgs.Format, 'json')), 'ERROR: file not found: ' + AArgs.InFile);
    Exit(2);
  end;

  { Resolve from the FILE, not from the cwd. See ResolveReadDbsForFile's header
    for the defect this closes. The old single-path behaviour survives as the
    fallback, so a run with an explicit --db, or with no manifest at all, is
    unchanged. }
  var Dbs: TArray<string>:= ResolveReadDbsForFile(AArgs);
  if Length(Dbs) = 0 then
  begin
    if NoDbResolved(AArgs.DbPath, 'outline') then Exit(2);
    if not TFile.Exists(AArgs.DbPath) then
    begin
      Writeln(ErrOutput, 'ERROR: database not found: ', AArgs.DbPath);
      Writeln(ErrOutput, 'Run "drag-lint index <path>" first.');
      Exit(2);
    end;
    Dbs:= [AArgs.DbPath];
  end;

  { FIRST DB THAT ACTUALLY HOLDS THE FILE WINS -- the same walk hover uses.
    OrderDbsByMembership has already put the containing indexes in front, but
    "ordered first" is not "contains it": a file in no index at all still
    yields a list, and answering from the first entry would print an empty
    outline that looks exactly like a file with no symbols. }
  var RoOk : Boolean;
  var NamesakePath: string:= '';
  Store:= nil;
  SetLength(Syms, 0);
  for var Db in Dbs do
  begin
    if not TFile.Exists(Db) then Continue;
    Store:= OpenReadOnlyStore(Db, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'outline', Db) then Exit(2);
      Store:= nil;
      Continue;
    end;
    Syms:= Store.FindSymbolsByFile(AArgs.InFile);
    if Length(Syms) > 0 then
    begin
      { TAILS166-G: FindSymbolsByFile matches a unique LEAF NAME when the path itself is not
        indexed (built for the IDE buffer). For outline that is an answer about ANOTHER file
        -- a worktree copy would get the main tree's line numbers. Only the file's OWN row
        counts; a namesake is remembered and, if no DB holds the path itself, replaced by a
        fresh parse of the given file. }
      var HeldPath: string:= Store.GetFilePath(Syms[0].FileId);
      if SameText(ExpandFileName(HeldPath), ExpandFileName(AArgs.InFile)) then Break;
      if NamesakePath = '' then NamesakePath:= HeldPath;
      Syms:= nil;
    end
    { 2.9: a namesake with other text is not offered by FindSymbolsByFile any more, so it is looked up here }
    else if NamesakePath = '' then NamesakePath:= NamesakeOf(Store, AArgs.InFile);
    Store:= nil;
  end;

  if (Store = nil) and (NamesakePath <> '') then
  begin
    Syms:= OutlineFreshParse(AArgs.InFile);
    Writeln(ErrOutput, 'path not in DB: ', AArgs.InFile, ' (indexed namesake: ', NamesakePath, ') -- outlined from the file');
  end;

  { 1.70 STRUCTPERF: an index run writing one of these databases RIGHT NOW (a --rebuild's file
    walk, a first index) has not reached the file yet. Answering "no index contains" left the IDE
    Structure panel empty until the next visit fetched again; the file itself is the answer. }
  var FromFile: Boolean:= False;
  if (Store = nil) and (NamesakePath = '') and FileExists(AArgs.InFile) then
    for var Db in Dbs do
      if TFile.Exists(Db + '.indexing.lock') then
      begin
        Syms:= OutlineFreshParse(AArgs.InFile);
        FromFile:= True;
        Writeln(ErrOutput, 'outline: ', Db, ' is being written by an index run and does not hold ', AArgs.InFile,
          ' yet -- outlined from the file');
        Break;
      end;

  if (Store = nil) and (NamesakePath = '') and not FromFile then
  begin
    { GH #26 (1.66): a unit the last index run skipped for size says so, instead of "Index the file". }
    for var Db in Dbs do
    begin
      if not TFile.Exists(Db) then Continue;
      var SkipOk: Boolean;
      var SkipStore: ISymbolStore:= OpenReadOnlyStore(Db, SkipOk);
      var SkipWhy: string:= if SkipOk then OversizeSkippedFor(SkipStore, AArgs.InFile) else '';
      if SkipWhy <> '' then
      begin
        ReportNotFoundFor((AArgs.AsJson or SameText(AArgs.Format, 'json')), 'ERROR: outline: ' + SkipWhy);
        Exit(2);
      end;
    end;
    ReportNotFoundFor((AArgs.AsJson or SameText(AArgs.Format, 'json')), 'ERROR: outline: no index that resolves here contains ' + AArgs.InFile);
    ReportNotFoundFor((AArgs.AsJson or SameText(AArgs.Format, 'json')), System.SysUtils.Format('       Tried %d database(s). Index the file, or pass --db <file.sqlite>.', [Length(Dbs)]));
    Exit(2);
  end;

  { C2.5: a forward stub (`TFoo = class;`) STAYS in the outline -- this is the
    file-structure view and the stub is a line in the file -- but it is tagged
    with the line of the real declaration it completes to (S6). Whole-file rows
    are in hand, so children are answered from Syms, not the store. }
  var StubOf: TArray<Integer>:= PairForwardStubs(Syms, HasChildInSet(Syms));

  { WHICH ROWS (Gitea #38). The whole file is the IDE's Structure view; an agent
    asking "what is in this unit" drowns in it -- UConfig.pas: 1,587 rows, 701 of
    them local_var and 330 param, 94,000 characters. --kind / --no-locals filter,
    --limit caps; with none of them every row is printed, as before. The stubs
    above were paired over the WHOLE file, so a filter never breaks a pairing. }
  var KindSet: TArray<string>:= [];
  for var K: string in AArgs.Kind.Split([',']) do
    if Trim(K) <> '' then KindSet:= KindSet + [Trim(K)];
  var Shown: TArray<Integer>:= [];
  for var Idx:= 0 to High(Syms) do
  begin
    if AArgs.NoLocals and (Syms[Idx].Kind in [skLocalVar, skParam]) then Continue;
    if (Length(KindSet) > 0) and (IndexText(Syms[Idx].Kind.ToText, KindSet) < 0) then Continue;
    Shown:= Shown + [Idx];
  end;
  var Matched: Integer:= Length(Shown);
  if (AArgs.Limit > 0) and (Matched > AArgs.Limit) then SetLength(Shown, AArgs.Limit);
  var CapNote: string:= '';
  if Length(Shown) < Matched then
    CapNote:= System.SysUtils.Format('outline: first %d of %d row(s) (--limit %d)', [Length(Shown), Matched, AArgs.Limit]);
  { v156 IDX-U: the REGION / ENDREGION directive pairs of the file, listed after the symbols as kind `region`
    (the index stores no directives; they are read from the source). A --kind list without `region` leaves them out. }
  var Regions: TArray<TRegionSpan>:= nil;
  if (Length(KindSet) = 0) or (IndexText('region', KindSet) >= 0) then Regions:= FindRegionsInFile(ExpandFileName(AArgs.InFile));

  if (AArgs.AsJson or SameText(AArgs.Format, 'json')) then
  begin
    if CapNote <> '' then Writeln(ErrOutput, CapNote); // stderr: the array stays the document
    JArr:= TJSONArray.Create;
    try
      for var Idx in Shown do
      begin
        S:= Syms[Idx];
        JObj:= TJSONObject.Create;
        JObj.AddPair('kind', S.Kind.ToText);
        JObj.AddPair('name' , S.Name         );
        JObj.AddPair('qname', S.QualifiedName);
        JObj.AddPair('line', TJSONNumber.Create(S.StartLine));
        { 1.40 (GAP-OUTLINE-IMPL): the declaration's end and the routine BODY
          span, as query --json gives them; impl 0 = no body. }
        JObj.AddPair('end_line', TJSONNumber.Create(S.EndLine));
        JObj.AddPair('impl_start_line', TJSONNumber.Create(S.ImplStartLine));
        JObj.AddPair('impl_end_line', TJSONNumber.Create(S.ImplEndLine));
        JObj.AddPair('is_class_method', TJSONBool.Create(S.IsClassMethod)); { 1.40 (CLASSCTOR-KIND) }
        JObj.AddPair('signature', S.Signature);
        JObj.AddPair('modifiers', S.Modifiers);
        JObj.AddPair('directives', S.Directives); { v22: see the query emitter for why this is unconditional }
        { C2.5: present ONLY on a forward stub -- the line of its real declaration. }
        if StubOf[Idx] >= 0 then JObj.AddPair('forward_target_line', TJSONNumber.Create(Syms[StubOf[Idx]].StartLine));
        JArr.AddElement(JObj);
      end;
      for var Rg: TRegionSpan in Regions do
      begin
        JObj:= TJSONObject.Create;
        JObj.AddPair('kind', 'region');
        JObj.AddPair('name', Rg.Id);
        JObj.AddPair('qname', Rg.Id);
        JObj.AddPair('line', TJSONNumber.Create(Rg.StartLine));
        JObj.AddPair('end_line', TJSONNumber.Create(Rg.EndLine));
        JObj.AddPair('depth', TJSONNumber.Create(Rg.Depth));
        JArr.AddElement(JObj);
      end;
      WriteStdoutDocument(JsonDocText(JArr) + sLineBreak); // after every stderr byte (T2i R18)
    finally
      JArr.Free;
    end; // try
  end // if
  else
  begin
    for var Idx in Shown do
    begin
      S:= Syms[Idx];
      { 1.40: ImplAndClassTags -- GAP-OUTLINE-IMPL / CLASSCTOR-KIND }
      var Row: string:= System.SysUtils.Format('%-10s %-40s %d', [S.Kind.ToText, S.QualifiedName, S.StartLine]) + ImplAndClassTags(S);
      if StubOf[Idx] >= 0 then Row:= Row + System.SysUtils.Format('  [forward -> line %d]', [Syms[StubOf[Idx]].StartLine]);
      Writeln(Row);
    end;
    for var Rg: TRegionSpan in Regions do
      Writeln(System.SysUtils.Format('%-10s %-40s %d-%d', ['region', Rg.Id, Rg.StartLine, Rg.EndLine]));
    if CapNote <> '' then Writeln(CapNote);
  end;
  Result:= 0;
end; // function

// v0.17: drag-lint slice --qname <Foo.TBar> [--db <path>] [--format text|json]
// Returns symbol-relevant chunks of the unit:
//   1. unit-header  ? lines 1 through the "interface" keyword line
//   2. class-decl   ? class symbol's start_line..end_line
//   3. impl-method  ? implementation body for each method child
//   4. unit-trailer ? the "end." line
// Text format: chunks separated by "--- <kind> ---" headers.
// JSON format: {"qname":..., "chunks":[{"kind":..., "start_line":...,
//               "end_line":..., "text":...}]}
// Exit 2 on usage error, 1 if symbol not found, 0 on success.
function DoSlice(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore       ;
  Slice: TArray<TSliceChunk>;
  C    : TSliceChunk        ;
  JRoot: TJSONObject        ;
  JArr : TJSONArray         ;
  JObj : TJSONObject        ;
begin
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint slice --qname <Foo.TBar> ' + '[--db <path>] [--format text|json]');
    Exit(2);
  end;
  if NoDbResolved(AArgs.DbPath, 'slice') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Writeln('Run "drag-lint index <path>" first.');
    Exit (2 );
  end;

  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'slice', AArgs.DbPath) then Exit(2);
  Slice:= Store.GetSymbolSlice(AArgs.QName);

  if Length(Slice) = 0 then
  begin
    ReportNotFoundFor(SameText(AArgs.Format, 'json'), System.SysUtils.Format('No slice returned for qname: %s', [AArgs.QName]));
    Exit(1);
  end;

  if SameText(AArgs.Format, 'json') then
  begin
    JRoot:= TJSONObject.Create;
    JArr := TJSONArray .Create;
    try
      JRoot.AddPair('qname', AArgs.QName);
      for C in Slice do
      begin
        JObj:= TJSONObject.Create;
        JObj.AddPair('kind', C.Kind);
        JObj.AddPair('start_line', TJSONNumber.Create(C.StartLine));
        JObj.AddPair('end_line'  , TJSONNumber.Create(C.EndLine  ));
        JObj.AddPair('text', C.Text);
        JArr.AddElement(JObj);
      end;
      JRoot.AddPair('chunks', JArr);
      Writeln(JsonDocText(JRoot));
    finally
      JRoot.Free;
    end; // try
  end // if
  else
  begin
    for C in Slice do
    begin
      Writeln('--- ', C.Kind, ' ---');
      Writeln(C.Text);
    end;
  end;
  Result:= 0;
end; // function

/// <summary>2.1 F01: prints the refactor-preview/1 of a TTextEdit plan (--preview-json) and writes nothing.</summary>
/// <param name="AVerb">The verb.</param>
/// <param name="ATarget">What it acts on.</param>
/// <param name="AEdits">The plan --apply would hand to the applier / the gate.</param>
/// <returns>The preview's exit code: 0, or 2 when refused.</returns>
function EmitEditsPreview(const AVerb, ATarget: string; const AEdits: TArray<TTextEdit>): Integer;
begin
  var P: TRefactorPreview:= TRefactorPreview.Make(AVerb, ATarget, PreviewApplyCmdOfProcess);
  PreviewAddEdits(P, AEdits);
  Result:= EmitPreview(P);
end;

/// <summary>Keeps the rules labelled under one standard (`rules --standard`).</summary>
/// <param name="ACat">The catalog.</param>
/// <param name="AStandard">cwe, cert or misra (already validated).</param>
/// <returns>The labelled subset, order kept.</returns>
function ComplianceFilter(const ACat: TArray<TRuleInfo>; const AStandard: string): TArray<TRuleInfo>;
var R: TRuleInfo;
begin
  Result:= nil;
  for R in ACat do
    if (SameText(AStandard, 'cwe') and (Length(R.Compliance.Cwe) > 0))
      or (SameText(AStandard, 'cert') and (Length(R.Compliance.Cert) > 0))
      or (SameText(AStandard, 'misra') and (Length(R.Compliance.Misra) > 0)) then Result:= Result + [R];
end;

function DoRules(const AArgs: TArgs): Integer;
var
  Cat   : TArray<TRuleInfo>     ;
  Sum   : TCatalogSummary       ;
  R     : TRuleInfo             ;
  P     : TRuleParam            ;
  Pr    : TPair<string, Integer>;
  Sb    : TStringBuilder        ;
  CurCat: string                ;
  procedure AddParamsJson(AObj: TJSONObject; const AParams: TArray<TRuleParam>);
  var
    PA: TJSONArray; Q: TRuleParam; PO: TJSONObject;
  begin
    PA:= TJSONArray.Create;
    for Q in AParams do
    begin
      PO:= TJSONObject.Create;
      PO.AddPair('name' , Q.Name );
      PO.AddPair('type' , Q.ParamType );
      PO.AddPair('default', Q.DefaultVal);
      if Q.Values <> '' then PO.AddPair('values', Q.Values);
      PA.AddElement(PO);
    end;
    AObj.AddPair('params', PA);
  end;
begin
  { rules reads only the command line (and --project for auto): it names no file, so it has no config to discover }
  if not ApplyRunTargetCompiler(AArgs, '') then Exit(2);
  Cat:= TRuleCatalog.BuildCatalog(AArgs.RulesDir, AArgs.RuleCategory);
  if TRuleCatalog.ComplianceError <> '' then
  begin
    Writeln(ErrOutput, 'drag-lint: ' + TRuleCatalog.ComplianceError);
    Exit(2);
  end;
  var CompDummy: string;
  if TComplianceTable.Shared(AArgs.RulesDir, CompDummy).Missing then Writeln(ErrOutput, 'drag-lint: note: rules\compliance.json not found; compliance labels are empty');
  if AArgs.RuleStandard <> '' then
  begin
    if not MatchText(AArgs.RuleStandard, ['cwe', 'cert', 'misra']) then
    begin
      Writeln(ErrOutput, 'drag-lint: --standard must be cwe, cert or misra');
      Exit(2);
    end;
    Cat:= ComplianceFilter(Cat, AArgs.RuleStandard);
  end;
  { v1511 R9: --rule <id> / --rule a,b filters the catalog (it was ignored and the whole
    list printed). One id is validated as lint does (unknown = exit 2, `help` lists the
    ids); a list arrives already validated, in RuleList (main dispatch, wave 148 RO). }
  var RuleIds: TArray<string>:= nil;
  if AArgs.Rule <> '' then
  begin
    var RuleExit: Integer;
    if LintRuleArgAnswered(AArgs, False, RuleExit) then Exit(RuleExit);
    RuleIds:= [AArgs.Rule];
  end
  else if AArgs.RuleList <> '' then RuleIds:= AArgs.RuleList.Split([',']);
  if Length(RuleIds) > 0 then
  begin
    var Kept: TArray<TRuleInfo>:= nil;
    for R in Cat do
      if MatchText(R.Id, RuleIds) then Kept:= Kept + [R];
    Cat:= Kept;
  end;
  Sum:= TRuleCatalog.Summarize(Cat);

  if AArgs.AsJson then
  begin
    var Root: TJSONObject:= TJSONObject.Create;
    try
      { 1.52 DISRULE H2: disabled_by = 'project' or 'unit:<u1,u2>' from the config's rule_overrides }
      { Only the config's LOCATION matters to rule_overrides; --profile / --disable / --enable / --stand-in-for change the
        enabled set, which this listing does not show, so they are not passed (DLTester DLT.T4gs3.RunFlagVerbMap would credit them to rules). }
      var RArgs: TArgs:= Default(TArgs);
      RArgs.ConfigPath:= AArgs.ConfigPath;
      RArgs.ProjectPath:= AArgs.ProjectPath;
      RArgs.DbPath:= AArgs.DbPath;
      RArgs.InFile:= AArgs.InFile;
      RArgs.Path:= AArgs.Path;
      RArgs.RulesDir:= AArgs.RulesDir;
      var RCfg: TLintConfig:= LoadLintConfig(RArgs);
      var Arr: TJSONArray:= TJSONArray.Create;
      for R in Cat do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('id'              , R.Id             );
        var OV: TRuleOverride;
        if RCfg.FindRuleOverride(R.Id, OV) then
          if OV.HasEnabled and not OV.Enabled then O.AddPair('disabled_by', 'project')
          else if Length(OV.ExcludeUnits) > 0 then O.AddPair('disabled_by', 'unit:' + string.Join(',', OV.ExcludeUnits));
        O.AddPair('category'        , R.Category       );
        O.AddPair('title'           , R.Title          );
        O.AddPair('default_severity', R.DefaultSeverity);
        O.AddPair('default_enabled', TJSONBool.Create(R.DefaultEnabled));
        if R.DefaultReason <> '' then O.AddPair('default_reason', R.DefaultReason); { DEFAULTS168: the measured reason, only when recorded }
        if R.SupersededBy <> '' then { 2.4 MARKSUP24: only on a superseded rule }
          O.AddPair('superseded_by', R.SupersededBy);
        O.AddPair('source', R.Source);
        O.AddPair('fixable', TJSONBool.Create(IsFixableRule(R.Id)));
        { 2.4 DLAUTOFIX24: auto / auto-guarded / resolver-certain / suggestion / none }
        O.AddPair('fix_tier', RuleFixTier(R.Id, IsFixableRule(R.Id)));
        O.AddPair('notice', TJSONBool.Create(IsNoticeRule(R.Id))); { 2.4 META24: a run notice (never a finding), not a lint rule }
        { true: the fix runs only when "autofix": [...] opts the rule in }
        O.AddPair('fix_opt_in', TJSONBool.Create(False)); // deprecated: every fix is on by default (1.37.0); emitted for the IDE plugin
        { 1.52 IDXRANGE2: true = the fix runs only when --fix-rule names the rule (never in a batch fix) }
        O.AddPair('fix_manual_only', TJSONBool.Create(IsFixManualOnly(R.Id)));
        { 2.5 RULECONFLICT25: the opposite-style rule this one stands down for when both are enabled }
        var YieldsTo: string:= RuleYieldsTo(R.Id);
        if YieldsTo <> '' then O.AddPair('yields_to', YieldsTo);
        AddParamsJson(O, R.Params);
        O.AddPair('compliance', ComplianceToJson(R.Compliance, True));
        { 1.38 two-way modernize: the gate's inputs, and whether the rule runs by
          default at this run's --target-compiler (= default_enabled at 37) }
        O.AddPair('needs_compiler', TJSONNumber.Create(R.NeedsCompiler));
        O.AddPair('compat_since', TJSONNumber.Create(R.CompatSince));
        O.AddPair('target_active', TJSONBool.Create(RuleActiveAtRunTarget(R)));
        Arr.AddElement(O);
      end;
      Root.AddPair('rules', Arr);
      var SumO: TJSONObject:= TJSONObject.Create;
      SumO.AddPair('total'     , TJSONNumber.Create(Sum.Total     ));
      SumO.AddPair('categories', TJSONNumber.Create(Sum.Categories));
      var PcA: TJSONArray:= TJSONArray.Create;
      for Pr in Sum.PerCategory do
      begin
        var PcO: TJSONObject:= TJSONObject.Create;
        PcO.AddPair('category', Pr.Key);
        PcO.AddPair('count', TJSONNumber.Create(Pr.Value));
        PcA.AddElement(PcO);
      end;
      SumO.AddPair('per_category', PcA );
      Root.AddPair('summary'     , SumO);
      Root.AddPair('target_compiler', TJSONNumber.Create(ActiveTargetCompiler));
      Writeln(Root.ToJson);
    finally
      Root.Free;
    end; // try
    Exit(0);
  end; // if

  { text mode: header + grouped table }
  Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine(Format('%d rules across %d categories', [Sum.Total, Sum.Categories]));
    CurCat:= #1; { sentinel so the first real category prints a header }
    for R in Cat do
    begin
      if R.Category <> CurCat then
      begin
        CurCat:= R.Category;
        Sb.AppendLine('');
        Sb.AppendLine('[' + CurCat + ']');
      end;
      var Flags: string:= R.DefaultSeverity;
      if not R.DefaultEnabled then Flags:= Flags + ', off';
      { 1.38: only under a non-default --target-compiler, so a default run prints what it always did }
      var TgtSuffix: string:= if GRunTargetGate.Drops(R.Id) then ', gated by target'
        else if GRunTargetGate.ForcesOn(R.Id) then ', on for target' else '';
      if Length(R.Params) > 0 then
      begin
        var Names: string:= '';
        for P in R.Params do
        begin
          if Names <> '' then Names:= Names + ',';
          Names:= Names + P.Name + '=' + P.DefaultVal;
        end;
        Flags:= Flags + '; ' + Names;
      end;
      Sb.AppendLine(Format('  %-34s %-8s (%s%s)', [R.Id, R.Source, Flags, TgtSuffix]) + R.Compliance.Suffix);
    end; // for
    Writeln(Sb.ToString);
  finally
    Sb.Free;
  end; // try
  Result:= 0;
end; // begin

function DoWarmRuleCache(const AArgs: TArgs): Integer;
begin
  if (AArgs.DbPath = '') or not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln(ErrOutput, 'ERROR: warm-rule-cache needs --db <project index> that exists.');
    Exit(2);
  end;
  TRuleCache.SweepStaleTmp(AArgs.DbPath); { 1.41 WARM-TMP: leftovers of a warm that was stopped mid-write }
  var Marker: string:= AArgs.DbPath + RULE_CACHE_WARM_MARKER_SUFFIX;
  var Mine  : string:= IntToStr(GetCurrentProcessId);
  if AArgs.WarmDetached then
  begin
    StopStaleWarm(Marker);
    try
      TFile.WriteAllText(Marker, Mine);
    except
      on E: Exception do Marker:= ''; { an unwritable folder costs only the de-duplication }
    end;
  end;
  { 1.39.1: listen for `stop-now` (and an index of this database, StopStaleWarm).
    The warm has no safe point to wait for -- it only reads, and its result is
    disposable -- so the watcher takes a request at once and ends the process. }
  var Ctl    : TControlChannel:= nil;
  var Watcher: TThread        := nil;
  var Quit   : TEvent         := TEvent.Create(nil, {ManualReset=}True, False, '');
  try
    if ControlChannelEnabledFor('warm-rule-cache') then
    begin
      Ctl:= TControlChannel.Create([ExpandFileName(AArgs.DbPath)], DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, 'warm-rule-cache');
      var CtlErr: string;
      if not Ctl.Start(CtlErr) then
      begin
        Writeln('rule-cache: control channel NOT started (' + CtlErr + '); shutdown cannot reach this warm');
        FreeAndNil(Ctl);
      end;
    end;
    if Ctl <> nil then
    begin
      var WCtl: TControlChannel:= Ctl;
      var WMarker: string:= Marker;
      Watcher:= TThread.CreateAnonymousThread(
        procedure
        const
          TAKE_RETRY_MS = 25; { a request withdrawn in the same instant: look again }
        begin
          var Handles: array[0..1] of THandle;
          Handles[0]:= WCtl.RequestEvent;
          Handles[1]:= Quit.Handle;
          while WaitForMultipleObjects(Length(Handles), @Handles[0], False, INFINITE) = WAIT_OBJECT_0 do
          begin
            if not WCtl.StandDownRequested then
            begin
              Sleep(TAKE_RETRY_MS);
              Continue;
            end;
            WCtl.StandDownComplete; { nothing to close: the read-only store dies with the process }
            WCtl.Free;              { waits for the listener to write `exiting` }
            if WMarker <> '' then
            try
              if Trim(TFile.ReadAllText(WMarker)) = Mine then TFile.Delete(WMarker);
            except
              on E: Exception do Writeln('rule-cache: warm marker left alone: ' + E.Message); { gone, or a newer warm owns it }
            end;
            ExitProcess(CONTROL_EXIT_STOOD_DOWN);  // dl:ok halt-in-library@795e -- REVIEWED 2026-10-30: the warm-rule-cache verb's own watcher thread; Halt would run finalization beside the busy main thread
          end;
        end);
      Watcher.FreeOnTerminate:= False;
      Watcher.Start;
    end;
    { Test seam (run_warm_and_watch_release): keep the warm alive long enough to
      be asked. Inert unless the variable names a positive number of ms. }
    var HoldMs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_WARM_HOLD_MS'), 0);
    if HoldMs > 0 then Sleep(HoldMs);  // console CLI test hook, off unless the env var is set
    WarmRuleCache(AArgs.DbPath, RuleCacheLibraryDb(AArgs));
  finally
    Quit.SetEvent;
    if Watcher <> nil then
    begin
      Watcher.WaitFor;
      Watcher.Free;
    end;
    Ctl.Free;
    Quit.Free;
    if AArgs.WarmDetached and (Marker <> '') then
    try
      { No TFile.Exists gate: a missing marker raises in ReadAllText and lands
        below, the same as one a newer warm rewrote. }
      if Trim(TFile.ReadAllText(Marker)) = Mine then TFile.Delete(Marker);
    except
      { gone, or a newer warm owns it now: not ours to delete }
      on E: Exception do Writeln('rule-cache: warm marker left alone: ' + E.Message);
    end;
  end;
  Result:= 0;
end;

{ lane 144 item 2: narrow-param }
function DoNarrowParam(const AArgs: TArgs): Integer;
begin
  var Opts:= Default(TNarrowParamOptions);
  Opts.Routine     := AArgs.NpRoutine;
  Opts.Param       := AArgs.NpParam;
  Opts.All         := AArgs.IndexAll;
  Opts.Project     := AArgs.ProjectPath;
  Opts.Platform    := AArgs.CheckPlatform;
  Opts.RsVars      := AArgs.CycleRsVars;
  Opts.BuildTimeout:= AArgs.CycleBuildTimeout;
  Opts.Apply       := AArgs.Apply;
  Opts.NoBackup    := AArgs.NoBackup;
  Opts.NoCompile   := AArgs.NoCompile;
  Opts.Json        := AArgs.AsJson or SameText(AArgs.Format, 'json');
  Opts.ShowBound   := AArgs.NpShowBound;
  Opts.PreviewJson := AArgs.PreviewJson; { 2.1 F01 }
  Opts.OwnDir      := AnchorDirForDb(AArgs.DbPath); { no --project: the DB's own project bounds the plan }
  if not ExplicitDbsExist(AArgs, 'narrow-param') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'narrow-param') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if Opts.Routine <> '' then
  begin
    { 2.9 WRITEPATH29: overloads in one unit are one routine name; two files are two routines }
    var Several: string:= NamesakeRefusal(Store, Opts.Routine, Store.FindSymbolsByQualifiedName(Opts.Routine));
    if Several <> '' then
    begin
      if Opts.PreviewJson then Exit(EmitRefusedPreview('narrow-param', Opts.Routine, WRITE_TARGET_AMBIGUOUS, Several));
      Writeln(ErrOutput, 'ERROR: narrow-param: ' + Several);
      Exit(2);
    end;
  end;
  { E-NARROW-CHANNEL + B25 (1.51.1): every run listens, plan runs too; shutdown / Cancel stop the planner or the gate build and roll back. }
  OpenGateStandDown('narrow-param', AArgs.DbPath);
  try
    Result:= RunNarrowParam(Store, RefactorLibraries(AArgs), Opts);
  finally
    CloseGateStandDown;
  end;
end;

function DoMoveMember(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@26a3 -- REVIEWED 2026-12-21 v210 INTLINT: guard-clause style dispatch; each Exit is a distinct early refusal or finished branch, merging them would nest the routine deeper
begin
  if AArgs.Plan and AArgs.Apply then
  begin
    Writeln(ErrOutput, 'ERROR: move-member takes one of --plan and --apply, not both');
    Exit(2);
  end;
  if not (AArgs.Plan or AArgs.Apply or AArgs.PreviewJson) or (AArgs.Apply and AArgs.PreviewJson) then
  begin
    Writeln(ErrOutput, 'ERROR: move-member needs exactly one of --plan, --apply and --preview-json');
    Exit(2);
  end;
  if (AArgs.Name = '') or ((AArgs.MmToUnit = '') = (AArgs.MmToClass = '')) or
    (((AArgs.MmVia <> '') or AArgs.MmWiden) and (AArgs.MmToClass = '')) then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint move-member --name <unit.Symbol> (--to-unit <Unit> | --to-class <Class> [--via <Field>] [--widen-visibility]) (--plan | --apply [--project <X.dproj>] | --preview-json) --db <db> [--json] [--no-backup] [--no-compile-gate]');
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'move-member') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'move-member') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  var Opts:= Default(TMoveMemberRunOptions);
  Opts.Name       := AArgs.Name;
  Opts.ToUnit     := AArgs.MmToUnit;
  Opts.ToClass    := AArgs.MmToClass;
  Opts.Via        := AArgs.MmVia;
  Opts.Widen      := AArgs.MmWiden;
  Opts.Apply      := AArgs.Apply;
  Opts.PreviewJson:= AArgs.PreviewJson;
  Opts.Json       := AArgs.AsJson or SameText(AArgs.Format, 'json');
  Opts.Hint       := LibraryHintFor(Store, AArgs.ProjectPath, HintLibraryDb(AArgs));  { 2.5 AMBIGHINT25 }
  var Anchor:= AnchorDirForDb(AArgs.DbPath);
  if Anchor = '' then Anchor:= if AArgs.ProjectPath <> '' then ExtractFileDir(ExpandFileName(AArgs.ProjectPath)) else '';
  if Anchor <> '' then Opts.Roots:= [Anchor];
  OpenGateStandDown('move-member', AArgs.DbPath);
  try
    Result:= RunMoveMember(Store, Opts,
      function(const pEdits: TArray<TTextEdit>): TMoveMemberWrite
      begin
        var GateArgs:= AArgs;
        var GateMsg: string;
        var Verdict:= ResolveFixerGate('move-member', AArgs.ProjectPath, AArgs.DbPath, pEdits[0].FilePath, AArgs.NoCompileGate,
          GateArgs.ProjectPath, GateMsg);
        Writeln(ErrOutput, GateMsg);
        if Verdict = fgvRefused then Exit(mmwNoProject);
        if Verdict = fgvUnbuilt then
        begin
          TTextEditApplier.Apply(pEdits, not AArgs.NoBackup);
          Exit(mmwWritten);
        end;
        var Touched: Integer;
        if not ApplyEditsGated(pEdits, 'move-member', GateArgs, Touched) then Exit(mmwGateRefused);
        Writeln(ErrOutput, Format('move-member: the project builds with the move; %d file(s) written; re-index', [Touched]));
        Result:= mmwWritten;
      end);
  finally
    CloseGateStandDown;
  end;
end;

{ lane 146 g3: extract-interface }
function DoExtractInterface(const AArgs: TArgs): Integer;
begin
  var Opts:= Default(TExtractInterfaceOptions);
  Opts.ClassRef    := AArgs.EiClass;
  Opts.Members     := AArgs.EiMembers;
  Opts.IfaceName   := AArgs.Name;
  Opts.Reparent    := AArgs.EiReparent;
  Opts.NoRefCount  := AArgs.EiNoRefCount;
  Opts.RetypeConsumer:= AArgs.EiRetype;
  Opts.PreviewJson := AArgs.PreviewJson; { 2.1 F01 }
  Opts.OwnUnit     := AArgs.EiOwnUnit;
  Opts.Project     := AArgs.ProjectPath;
  Opts.Platform    := AArgs.CheckPlatform;
  Opts.RsVars      := AArgs.CycleRsVars;
  Opts.BuildTimeout:= AArgs.CycleBuildTimeout;
  Opts.Apply       := AArgs.Apply;
  Opts.NoBackup    := AArgs.NoBackup;
  Opts.NoCompile   := AArgs.NoCompile;
  Opts.Json        := AArgs.AsJson or SameText(AArgs.Format, 'json');
  if not ExplicitDbsExist(AArgs, 'extract-interface') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'extract-interface') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  { E-NARROW-CHANNEL (148 RN): an --apply run listens, so shutdown / Cancel stop its build and roll it back. }
  if Opts.Apply then OpenGateStandDown('extract-interface', AArgs.DbPath);
  try
    Result:= RunExtractInterface(Store, RefactorLibraries(AArgs), Opts);
  finally
    CloseGateStandDown;
  end;
end;

function DoExtractSuperclass(const AArgs: TArgs): Integer;
begin
  var Opts:= Default(TExtractSuperclassRunOptions);
  Opts.ClassRef     := AArgs.EiClass;
  Opts.BaseName     := AArgs.Name;
  Opts.Members      := AArgs.EiMembers;
  Opts.BaseUnit     := AArgs.EiOwnUnit;
  Opts.Apply        := AArgs.Apply;
  Opts.PreviewJson  := AArgs.PreviewJson;
  Opts.Project      := AArgs.ProjectPath;
  Opts.Platform     := AArgs.CheckPlatform;
  Opts.RsVars       := AArgs.CycleRsVars;
  Opts.BuildTimeout := AArgs.CycleBuildTimeout;
  Opts.NoBackup     := AArgs.NoBackup;
  Opts.NoCompileGate:= AArgs.NoCompileGate;
  Opts.Json         := AArgs.AsJson or SameText(AArgs.Format, 'json') or AArgs.PreviewJson;
  if Ord(AArgs.Apply) + Ord(AArgs.Plan) + Ord(AArgs.PreviewJson) <> 1 then
  begin
    Writeln(ErrOutput, 'ERROR: extract-superclass needs exactly one of --plan, --apply and --preview-json');
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'extract-superclass') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'extract-superclass') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if Opts.Apply and not Opts.NoCompileGate then OpenGateStandDown('extract-superclass', AArgs.DbPath);
  try
    Result:= RunExtractSuperclass(Store, Opts);
  finally
    CloseGateStandDown;
  end;
end;

{ lane 146 g3: lazy-init }
function DoLazyInit(const AArgs: TArgs): Integer;
begin
  var Opts:= Default(TLazyInitOptions);
  Opts.UnitName    := AArgs.GhostUnit;
  Opts.All         := AArgs.IndexAll;
  Opts.RoutineName := AArgs.Name;
  Opts.Project     := AArgs.ProjectPath;
  Opts.Platform    := AArgs.CheckPlatform;
  Opts.RsVars      := AArgs.CycleRsVars;
  Opts.BuildTimeout:= AArgs.CycleBuildTimeout;
  Opts.Apply       := AArgs.Apply;
  Opts.NoBackup    := AArgs.NoBackup;
  Opts.NoCompile   := AArgs.NoCompile;
  Opts.Defer       := AArgs.LiDefer;
  Opts.PreviewJson := AArgs.PreviewJson; { 2.1 F01 }
  Opts.Json        := AArgs.AsJson or SameText(AArgs.Format, 'json');
  if not ExplicitDbsExist(AArgs, 'lazy-init') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'lazy-init') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  if Opts.UnitName <> '' then
  begin
    { 2.9 WRITEPATH29: --unit is a path or a name; a name that fits two files is refused }
    var Target: TWriteTarget:= ResolveWriteTarget(Store, Opts.UnitName);
    if Target.Error <> '' then
    begin
      if Opts.PreviewJson then Exit(EmitRefusedPreview('lazy-init', Opts.UnitName, WRITE_TARGET_AMBIGUOUS, Target.Error));
      Writeln(ErrOutput, 'ERROR: lazy-init: ' + Target.Error);
      Exit(2);
    end;
    Opts.UnitPath:= Target.Path;
  end;
  if Opts.Defer then
  begin
    var LibPath: string:= if Length(AArgs.LibraryDbs) > 0 then AArgs.LibraryDbs[0] else ResolveLibraryDb(AArgs);
    var LibOk: Boolean;
    if (LibPath <> '') and TFile.Exists(LibPath) then Opts.LibraryStore:= OpenReadOnlyStore(LibPath, LibOk, True);
  end;
  { E-NARROW-CHANNEL (148 RN): an --apply run listens, so shutdown / Cancel stop its build and roll it back. }
  if Opts.Apply then OpenGateStandDown('lazy-init', AArgs.DbPath);
  try
    Result:= RunLazyInit(Store, Opts);
  finally
    CloseGateStandDown;
  end;
end;
{ 2.1 F15: what is wrong with a create-overload command line; '' = usable. }
function CreateOverloadUsageError(const AArgs: TArgs): string;
begin
  Result:= '';
  if (if AArgs.PreviewJson then AArgs.Apply or AArgs.Plan else AArgs.Apply = AArgs.Plan) then
    Result:= 'ERROR: create-overload needs exactly one of --plan, --apply and --preview-json'
  else if (AArgs.Name = '') or not AArgs.CoSigGiven then
    Result:= 'ERROR: create-overload needs --name <routine> --signature "<parameter list>" [--body-args "<a,b>"]'
  else if AArgs.Apply and (AArgs.ProjectPath = '') and not AArgs.NoCompileGate then
    Result:= 'ERROR: create-overload --apply needs --project <X.dproj>: the compile gate builds it (or --no-compile-gate to write unbuilt)';
end;

{ 2.1 F15: writes a create-overload plan: through the compile gate of --project, or unbuilt with --no-compile-gate. }
function ApplyCreateOverloadEdits(const AArgs: TArgs; const AEdits: TArray<TTextEdit>): Boolean;
begin
  var Touched: Integer;
  var GateArgs:= AArgs;
  var GateMsg: string;
  var Verdict:= ResolveFixerGate('create-overload', AArgs.ProjectPath, AArgs.DbPath, '', AArgs.NoCompileGate,
    GateArgs.ProjectPath, GateMsg);
  Writeln(ErrOutput, GateMsg);
  if Verdict = fgvGated then Result:= ApplyEditsGated(AEdits, 'create-overload', GateArgs, Touched)
  else if Verdict = fgvUnbuilt then Result:= TTextEditApplier.Apply(AEdits, not AArgs.NoBackup) > 0
  else Result:= False;
end;

{ The folders where a used unit outside the index is looked for: the search path of --project, else of the project beside the index. }
function PlannerSearchPath(const AArgs: TArgs): TArray<string>;
begin
  var Project: string:= AArgs.ProjectPath;
  if (Project = '') and SameText(ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(AArgs.DbPath)))), '_D-RAG') then
    Project:= TPath.Combine(ExtractFilePath(ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(AArgs.DbPath)))),
      ChangeFileExt(ExtractFileName(AArgs.DbPath), '.dproj'));
  Result:= if (Project <> '') and TFile.Exists(Project) then TClosureResolver.ProjectSearchPaths(Project) else nil;
end;

{ 2.1 F15: create-overload -- plan (default), --json, --preview-json, or --apply through the compile gate. }
function DoCreateOverload(const AArgs: TArgs): Integer;
begin
  var Usage:= CreateOverloadUsageError(AArgs);
  if Usage <> '' then
  begin
    Writeln(ErrOutput, Usage);
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'create-overload') or NoDbResolved(AArgs.DbPath, 'create-overload') then Exit(2);
  var Ok: Boolean;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);
  var Cfg: TArgs:= AArgs; { the apply closure below captures a copy, not the const parameter }
  var Opts:= Default(TCreateOverloadRunOptions);
  Opts.Name       := AArgs.Name;
  Opts.Signature  := AArgs.CoSignature;
  Opts.BodyArgs   := AArgs.CoBodyArgs;
  Opts.Apply      := AArgs.Apply;
  Opts.PreviewJson:= AArgs.PreviewJson;
  Opts.Json       := AArgs.AsJson or SameText(AArgs.Format, 'json');
  Opts.Hint       := LibraryHintFor(Store, AArgs.ProjectPath, HintLibraryDb(AArgs));  { 2.5 AMBIGHINT25 }
  { the plan may edit the project's own folder only: a routine of a library unit refuses (outside-roots) }
  var Own:= if AArgs.ProjectPath <> '' then ExtractFilePath(ExpandFileName(AArgs.ProjectPath)) else AnchorDirForDb(AArgs.DbPath);
  if Own <> '' then Opts.Roots:= [Own];
  Opts.Line:= AArgs.RefLine;
  Opts.SearchPath:= PlannerSearchPath(AArgs);
  var Libs:= RefactorLibraries(AArgs);
  var Lib: ISymbolStore:= if Length(Libs) > 0 then Libs[0] else nil;
  if Opts.Apply then OpenGateStandDown('create-overload', AArgs.DbPath);
  try
    Result:= RunCreateOverload(Opts, Store, Lib,
      function(const pEdits: TArray<TTextEdit>): Boolean
      begin
        Result:= ApplyCreateOverloadEdits(Cfg, pEdits);
      end);
  finally
    CloseGateStandDown;
  end;
end;

{ 2.2 LSPLINT: lint with guard 2 -- a DL-only collecting pass first when the index holds lsp edges (DRagLint.CLI.EdgeMode). }
function DoLintAttributed(const AArgs: TArgs): Integer;
begin
  Result:= RunWithLspAttribution(AArgs, [AArgs.DbPath] + AArgs.DbPaths,
    function(pRun: TArgs): Integer begin Result:= DoLint(pRun); end);
end; // function

// v0.18: drag-lint context --task "verb qname" [--db <path>]
//   [--format md|json|raw] [--max-callers N] [--context N] [--no-docs] [--max-body-tokens N]
//   [--library-db LIBRARY]
// Builds a TContextBundle and renders it in the requested format.
// RSV-R2: the "Library calls" count also includes calls whose receiver type the
// library oracle binds now (read-only, degrades to the stored-only count when the
// library cannot be opened). The library is --library-db or a second --db, else
// (E-CONTEXT-LIBCALLS) the manifest's for the project DB's platform; --library-db
// none is the opt-out.
// Exit 2 on usage error or a missing/stale db, 1 if symbol not found, 0 on success.

/// <summary>The DB of the first LIBRARY section of AManifest that targets APlatform.</summary>
/// <param name="AManifest">The loaded manifest.</param>
/// <param name="APlatform">The platform name, e.g. Win64; '' answers ''.</param>
/// <returns>The expanded absolute DB path (existence not checked), or ''.</returns>
/// <remarks>Reads only the manifest record: no registry, no project file, no disk. That is
/// the point: ResolvePlan costs a fixed 0.5-0.7 s here, too much for a read verb that wants
/// one path on every call. A section declaring platforms "*" takes any platform.</remarks>
function LibraryDbForPlatform(const AManifest: TIndexManifest; const APlatform: string): string;
begin
  Result:= '';
  if APlatform = '' then Exit;
  for var Sec: TIndexSection in AManifest.Sections do
    if SameText(Sec.Source, 'registry-libraries') then
      for var Plat: string in Sec.Platforms do
        if (Plat = '*') or SameText(Plat, APlatform) then
        begin
          var Lib: TIndexSection:= Sec;
          if Lib.Db = '' then Lib.Db:= Sec.Name + '-{platform}.sqlite';
          Exit(StringReplace(ExpandSectionDb(AManifest, Lib), '{platform}', APlatform, [rfReplaceAll, rfIgnoreCase]));
        end;
end;

/// <summary>The library `context` opens when nobody named one: the manifest's library
/// section for the platform (--platform, else the project DB's plat= stamp, else the
/// manifest default).</summary>
/// <param name="AStore">The open project store.</param>
/// <param name="AArgs">Parsed args; only CheckPlatform is read.</param>
/// <param name="AProjectDb">The project DB; never answered as its own library.</param>
/// <returns>An existing DB path, or '' (no manifest, no such section, no file).</returns>
/// <remarks>The owner's 2026-10-25 no-attach ruling governs what an index run WRITES;
/// this opens a store for one read-only count (E-CONTEXT-LIBCALLS, owner plan 2026-11-06).
/// Skips ResolvePlan on purpose (LibraryDbForPlatform says why). An unreadable manifest
/// degrades to ''; Load has already warned on stderr. Never raises.</remarks>
function ContextDefaultLibraryDb(const AStore: ISymbolStore; const AArgs: TArgs; const AProjectDb: string): string;
begin
  Result:= '';
  try
    var Manifest: TIndexManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    var Source: string;
    var Plat: string:= ChooseLibraryPlatform(AArgs.CheckPlatform, AStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY), '',
      Manifest.Settings.DefaultPlatform, Source);
    var Run: TArgs:= AArgs;
    Run.DbPaths:= [AProjectDb];
    ChooseLibrarySections(Manifest, Run, Plat);
    Result:= LibraryDbForPlatform(Manifest, Plat);
    if (Result <> '') and (SameText(Result, ExpandFileName(AProjectDb)) or not TFile.Exists(Result)) then Result:= '';
  except
    on E: Exception do Result:= '';
  end;
end;

function DoContext(const AArgs: TArgs): Integer;
var
  Store     : ISymbolStore  ;
  Bundle    : TContextBundle;
  IncDocs   : Boolean       ;
  IncSurface: Boolean       ;
  IncImpl   : Boolean       ;
  Oracle    : TLibraryOracle;
begin
  if AArgs.Task = '' then
  begin
    Writeln('Usage: drag-lint context --task "verb qname" [--db PATH] ' + '[--format md|json|raw] [--library-db LIBRARY]');
    Exit(2);
  end;
  if NoDbResolved(AArgs.DbPath, 'context') then Exit(2);
  var ProjectDb: string:= AArgs.DbPath;
  var LibraryDb: string:= FindCalleesLibraryDb(AArgs, ProjectDb);
  if not TFile.Exists(ProjectDb) then
  begin
    Writeln(Format('Database not found: %s', [ProjectDb]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(ProjectDb, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer
  if (LibraryDb = '') and (Length(AArgs.LibraryDbs) = 0) then LibraryDb:= ContextDefaultLibraryDb(Store, AArgs, ProjectDb);
  { The library is opened read-only and never written; one that cannot be opened is
    a stderr NOTE and the stored-only count, never an error (as find-callees). }
  Oracle:= nil;
  if LibraryDb <> '' then
  begin
    var LibOk: Boolean;
    var LibStore: ISymbolStore:= OpenReadOnlyStore(LibraryDb, LibOk, {AQuiet=}True);
    if LibOk then
    begin
      Oracle:= TLibraryOracle.Create([LibStore]);
      Oracle.SetShadow(Store); { 1.67 COND-READ: a chain into a copied library unit is answered from the project copy }
    end
    else Writeln(ErrOutput, 'NOTE: context: the library index could not be opened (', LibraryDb, '); counting stored library calls only.');
  end;
  try
  IncDocs:= not AArgs.NoDocs;
  IncSurface:= AArgs.IncludeClassSurface;
  IncImpl:= SameText(AArgs.Verb, 'modify') or SameText(AArgs.Verb, 'refactor') or SameText(AArgs.Verb, 'extend');
  Bundle:= TContextBundler.Build(
    Store, AArgs.Verb, AArgs.BundleQName, AArgs.ContextLines, AArgs.MaxCallers, IncDocs, IncSurface, IncImpl, {AExcludeDfmFields=}
    not AArgs.FullSurface, {ATaskText=}AArgs.Task, {AOracle=}Oracle, {ABodyTokenCap=}AArgs.MaxBodyTokens);

  { THE OLD TEST HERE WAS `Bundle.QName = ''`, AND IT WAS DEAD. Build stamps
    QName with what the caller asked for BEFORE it looks anything up, so it is
    never empty for a non-empty request: `context --task "modify Nonexistent"`
    printed an empty bundle reading `Token count (estimated): 0` and exited 0 --
    which is exactly the silent empty answer the bare-name fallback inside Build
    was added to stop, surviving one layer up. Resolved is the real answer. }
  if not Bundle.Resolved then
  begin
    { Still RENDER when the phrase named a concept: the ## Wiki section is then
      the useful part of the answer, and throwing it away to print one line of
      apology would be the worse trade. The exit code stays 1 either way,
      because the symbol genuinely was not found. }
    if Length(Bundle.WikiTopics) > 0 then
    begin
      if SameText(AArgs.Format, 'json') then Writeln(TContextBundler.RenderJson(Bundle))
      else Writeln(TContextBundler.RenderMarkdown(Bundle));
      Writeln(ErrOutput, Format('No symbol matched "%s", but the task phrase matches %d wiki topic(s) -- see the bundle.',
                                [AArgs.BundleQName, Length(Bundle.WikiTopics)]));
    end
    else
      ReportNotFoundFor(SameText(AArgs.Format, 'json'), Format('No symbol matched: %s', [AArgs.BundleQName]));
    Exit(1);
  end;

  if SameText(AArgs.Format, 'json') then Writeln(TContextBundler.RenderJson(Bundle))
  else if SameText(AArgs.Format, 'raw') then Writeln(TContextBundler.RenderRaw(Bundle))
  else Writeln(TContextBundler.RenderMarkdown(Bundle));
  if not SameText(AArgs.Format, 'json') and not SameText(AArgs.Format, 'raw') then
  begin { v210 N21: one dated line when coverage / test results were imported; nothing otherwise }
    var TestLine:= ContextTestLine(ProjectDb, Bundle.QName);
    if TestLine <> '' then Writeln(TestLine);
  end;
  if UsageLogEnabled then
  begin
    var UsagePaths: TArray<string>:= nil;
    for var TS: TSymbol in Store.FindSymbolsByQualifiedName(Bundle.QName) do UsagePaths:= UsagePaths + [Store.GetFilePath(TS.FileId)];
    for var BC: TBundleCaller in Bundle.Callers do UsagePaths:= UsagePaths + [BC.FilePath];
    LogReaderUsage('context', AArgs.DbPath, Bundle.TokenEstimate, UsagePaths);
  end;
  Result:= 0;
  finally
    Oracle.Free;
  end; // try
end; // function

// v0.18: drag-lint bench-context [--db PATH] [--n N]
// Lists up to N documented symbols, builds a context bundle for each (verb
// 'modify'), computes bundle token estimate vs source-file baseline
// (chars / 3.7), and prints average reduction ratio.
function DoBenchContext(const AArgs: TArgs): Integer;
var
  Store         : ISymbolStore               ;
  Syms          : TArray<TSymbol>            ;
  Sym           : TSymbol                    ;
  N             : Integer                    ;
  Bundle        : TContextBundle             ;
  FilePath      : string                     ;
  FileCache     : TDictionary<string, string>;
  FileSource    : string                     ;
  BaselineTokens: Double                     ;
  BundleTokens  : Double                     ;
  TotalBundle   : Double                     ;
  TotalBaseline : Double                     ;
  Count         : Integer                    ;
begin
  if NoDbResolved(AArgs.DbPath, 'bench-context') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;

  N:= AArgs.BenchN;
  if N <= 0 then N:= 20;

  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'bench-context', AArgs.DbPath) then Exit(2);

  // Fetch documented symbols (clamped to N).
  Syms:= Store.ListDocumentedSymbols(N);
  if Length(Syms) = 0 then
  begin
    Writeln('No documented symbols found in: ', AArgs.DbPath);
    Exit(1);
  end;

  FileCache:= TDictionary<string, string>.Create;
  TotalBundle  := 0;
  TotalBaseline:= 0;
  Count        := 0;
  try
    for var LItem in Syms do
    begin
      Sym:= LItem;
      FilePath:= Store.GetFilePath(Sym.FileId);
      if (FilePath = '') or (not TFile.Exists(FilePath)) then Continue;

      // Build context bundle for this symbol.
      Bundle:= TContextBundler.Build( Store, 'modify', Sym.QualifiedName, 3, 5, True, True, True);

      // Baseline: entire source file chars / 3.7.
      if not FileCache.TryGetValue(FilePath, FileSource) then
      begin
        try
          FileSource:= ReadSourceFileText(FilePath);
        except  // dl:ok bare-except@159c -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
          FileSource:= '';
        end;
        FileCache.AddOrSetValue(FilePath, FileSource);
      end;

      BundleTokens:= Bundle.TokenEstimate;
      BaselineTokens:= Length(FileSource) / 3.7;

      TotalBundle  := TotalBundle   + BundleTokens;
      TotalBaseline:= TotalBaseline + BaselineTokens;
      Inc(Count);
    end; // for
  finally
    FileCache.Free;
  end; // try

  if Count = 0 then
  begin
    Writeln('No valid symbols with accessible source files.');
    Exit (1 );
  end;

  var AvgBundle  := TotalBundle   / Count;
  var AvgBaseline:= TotalBaseline / Count;
  var Reduction: Double;
  Reduction:= if AvgBundle > 0 then AvgBaseline / AvgBundle else 0;

  Writeln(Format('Bench: %s (N=%d)', [AArgs.DbPath, Count]));
  Writeln(Format('  Average bundle tokens:    %d', [Round(AvgBundle  )]));
  Writeln(Format('  Average baseline tokens:  %d', [Round(AvgBaseline)]));
  Writeln(Format('  Reduction:                %.1fx', [Reduction]));

  Result:= 0;
end; // function

// v0.40.5 Tier 2: drag-lint fb-snapshot --connection "..." --db sql.sqlite
function DoFbSnapshot(const AArgs: TArgs): Integer;
var
  Store : TSQLiteSymbolStore;
  Stats : TFbSnapshotStats  ;
  DbPath: string            ;
begin
  if AArgs.FbConnection = '' then
  begin
    Writeln(ErrOutput, 'fb-snapshot: --connection "Database=...;User=...;Password=...;DriverID=FB" required');
    Exit(2);
  end;
  DbPath:= if Length(AArgs.DbPaths) > 0 then AArgs.DbPaths[0] else AArgs.DbPath;
  if DbPath = '' then
  begin
    Writeln(ErrOutput, 'fb-snapshot: --db <sql.sqlite> required');
    Exit(2);
  end;
  { 1.40 IDX-LOCK: this verb writes the index -- take <db>.indexing.lock like `index` does. }
  if ConfigDbRedirectsWrite('fb-snapshot', AArgs, '') then Exit(2);
  if ForeignDbWriteRefused('fb-snapshot', DbPath) then Exit(2); { 2.4 ISOWRITE: isolated copy vs a machine-manifest DB }
  if not AcquireIndexLock(DbPath, {AQuiet=}False, 'fb-snapshot') then Exit(2);
  Store:= TSQLiteSymbolStore.Create(DbPath);
  try
    Store.Migrate;
    try
      Stats:= TFbSnapshot.Run(AArgs.FbConnection, Store);
      Writeln(Format(
          'fb-snapshot: %d relations, %d columns, %d field_info, %d datasets, %d enums (snapshot_at=%d)',
          [Stats.Relations, Stats.Columns, Stats.FieldInfos, Stats.Datasets, Stats.EnumValues, Stats.SnapshotAt]));
      Result:= 0;
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, 'fb-snapshot FAILED: ', E.ClassName, ': ', E.Message);
        Result:= 3;
      end;
    end;
  finally
    Store.Free;
  end; // try
end; // function

// v0.40.5 Tier 3: drag-lint link-orm --db proj.sqlite --db sql.sqlite
function DoLinkOrm(const AArgs: TArgs): Integer;
var
  Stats: TOrmLinkerStats;
begin
  if Length(AArgs.DbPaths) < 1 then
  begin
    Writeln(ErrOutput, 'link-orm: pass each project + sql DB as --db <path>');
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'link-orm') then Exit(2); { 2.8 ASK28: never an empty index at a wrong path }
  try
    Stats:= TOrmLinker.Run(AArgs.DbPaths);
    Writeln(Format(
        'link-orm: %d class_to_table, %d iface_to_table, %d field_to_column (across %d DBs) -- written to %s',
        [Stats.ClassLinks, Stats.IfaceLinks, Stats.FieldLinks, Length(AArgs.DbPaths), AArgs.DbPaths[High(AArgs.DbPaths)]]));
    Result:= 0;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'link-orm FAILED: ', E.ClassName, ': ', E.Message);
      Result:= 3;
    end;
  end;
end; // function

{ ---------------------------------------------------------------------------
  drag-lint sql -- ONE guarded, read-only SQL statement against an index.

  WHY A PASSTHROUGH RATHER THAN THE NEXT VERB
    Every question drag-lint answers today costs its own verb, its own flags,
    its own --help line, its own README row and its own AI-USAGE entry, and the
    docs-sync guard enforces all of it. That price is paid PER QUESTION and the
    backlog never closes -- stats\draglint-gaps.log exists precisely because
    sessions keep meeting questions no verb answers. One guarded SQL verb pays
    the documentation cost ONCE and makes the answerable set unbounded.

    Owner ruling (2026-08-26): build the SQL passthrough, do NOT build a DSL.
    A second query language would have to be designed, documented, guarded,
    taught and extended forever, aimed at consumers who already speak SQL.

  THE SAFETY MODEL LIVES IN DRagLint.Sql.Guarded, NOT HERE
    Three independent layers, none of them a regex over the query text:
      1. the connection is opened read-only -- PRAGMA query_only = ON, set by
         TSQLiteSymbolStore.Connect;
      2. an sqlite3 AUTHORIZER denies every action but SELECT/READ/RECURSIVE
         (plus safe functions and transaction control). This is what blocks
         ATTACH, which query_only does NOT;
      3. a progress handler enforces a wall-clock cap, so a cartesian join is
         interrupted mid-step instead of wedging the IDE that holds the index.
    Plus a row cap, and a single-statement check that exists only so
    "SELECT 1; DROP TABLE x" reports the real reason instead of an authorizer
    denial about a statement the reader has stopped thinking about.

  IT FAILS CLOSED
    If the guard cannot install itself the query does NOT run. A fallback that
    quietly proceeded unguarded would be indistinguishable from a working guard
    right up to the moment it mattered.

  THE HALLUCINATION HANDSHAKE
    Agents rarely invent table names -- those are discoverable. They invent
    SEMANTICS. So a query that fails in SQLite is answered with a line naming
    `drag-lint schema --db <db> --format json`, which carries the columns AND
    their enumerated vocabularies. A wrong column name then fails loudly and
    self-correctingly rather than returning an empty set that reads as "there
    is no such data".
  --------------------------------------------------------------------------- }


{ ---------------------------------------------------------------------------
  drag-lint project-context -- write / check <base>.dlcontext.json.
  --------------------------------------------------------------------------- }

function DoProjectContext(const AArgs: TArgs): Integer;
var
  Proj, Dproj, Target, Why: string;
  Ctx, Disk, Want: DRagLint.Project.ContextFile.TProjectContext;
begin
  Proj:= AArgs.ProjectPath;
  if Proj = '' then
  begin
    Writeln('ERROR: project-context needs --project <x.dproj|x.dpr>');
    Exit(2);
  end;
  Proj:= TPath.GetFullPath(Proj);
  if not TFile.Exists(Proj) then
  begin
    Writeln('ERROR: project file not found: ', Proj);
    Exit(2);
  end;
  Dproj:= Proj;
  if not SameText(ExtractFileExt(Proj), '.dproj') then
  begin
    Dproj:= TPath.ChangeExtension(Proj, '.dproj');
    if not TFile.Exists(Dproj) then Dproj:= '';
  end;
  if (Dproj = '') and ((AArgs.CheckPlatform = '') or (AArgs.ConfigPath = '')) then
  begin
    Writeln('ERROR: no .dproj: run dl-project-setup.exe or pass --platform/--config');
    Exit(2);
  end;
  Target:= if AArgs.Output <> '' then TPath.GetFullPath(AArgs.Output) else DRagLint.Project.ContextFile.ContextFileFor(Proj);

  if AArgs.WikiCheck then
  begin
    Why:= '';
    if not TFile.Exists(Target) then Why:= 'missing: ' + Target
    else if not DRagLint.Project.ContextFile.TryLoadProjectContext(Target, Disk) then Why:= 'unreadable or wrong schema: ' + Target
    else if Disk.Stale then Why:= 'stale: ' + Disk.SourceFile + ' changed since the context was written (SHA-1 differs)'
    else
    begin
      Want:= DRagLint.Project.ContextFile.BuildProjectContext(if Dproj <> '' then Dproj else Proj, AArgs.CheckPlatform, AArgs.ConfigPath);
      if (AArgs.CheckPlatform <> '') and not SameText(Disk.PlatformName, Want.PlatformName) then
        Why:= 'stale: platform is ' + Disk.PlatformName + ', asked for ' + Want.PlatformName
      else if (AArgs.ConfigPath <> '') and not SameText(Disk.Config, Want.Config) then
        Why:= 'stale: config is ' + Disk.Config + ', asked for ' + Want.Config;
    end;
    if Why <> '' then
    begin
      EmitStatusLine(AArgs, Why);
      Exit(1);
    end;
    if AArgs.AsJson then Writeln(TSourceFile.ReadAllText(Target, TEncoding.UTF8))
    else Writeln('fresh: ', Target);
    Exit(0);
  end;

  Ctx:= DRagLint.Project.ContextFile.BuildProjectContext(if Dproj <> '' then Dproj else Proj, AArgs.CheckPlatform, AArgs.ConfigPath);
  Ctx.GeneratedBy:= 'drag-lint project-context ' + DRAGLINT_VERSION;
  try
    DRagLint.Project.ContextFile.SaveProjectContext(Ctx, Target);
  except
    on E: Exception do
    begin
      Writeln('ERROR: cannot write ', Target, ': ', E.Message);
      Exit(1);
    end;
  end;
  if AArgs.AsJson then Writeln(TSourceFile.ReadAllText(Target, TEncoding.UTF8))
  else Writeln(System.SysUtils.Format('wrote %s (%s, %s, %d defines)', [Target, Ctx.PlatformName, Ctx.Config, Length(Ctx.Defines)]));
  Result:= 0;
end;

{ Local re-declarations of the tree-sitter grammar entry points, mirroring the
  pattern already used by DRagLint.Parser.Delphi13 (interface-visible, so not
  re-declared here) and DRagLint.Lint.Linter (implementation-only, NOT visible
  outside that unit -- so tree_sitter_dfm needs its own local decl here). Both
  DLLs (tree-sitter-delphi13.dll / tree-sitter-dfm.dll) are already runtime
  dependencies of this exe via the indexer/linter, so this adds no new deploy
  requirement. }
function tree_sitter_dfm: PTSLanguage; cdecl;
external 'tree-sitter-dfm' delayed;

const
  CLI_VERB_COUNT = 62; // informational only, not load-bearing; approximate verb count

/// <summary>Returns the tree-sitter ABI version for the given grammar, or
/// 'unknown' if the grammar's entry point cannot be called (never fabricated).</summary>
/// <param name="AGetLanguage">The grammar's cdecl entry-point function pointer
/// (e.g. @tree_sitter_delphi13 or @tree_sitter_dfm).</param>
/// <returns>The integer ABI version as a string, or 'unknown' on any failure.</returns>
function TreeSitterGrammarVersion(AGetLanguage: TTSGetLanguageFunc): string;
var
  Lang: PTSLanguage;
begin
  try
    Lang:= AGetLanguage();
    Result:= if Lang = nil then 'unknown' else IntToStr(Lang.Version);
  except  // dl:ok bare-except@c8fc -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    Result:= 'unknown';
  end;
end;

/// <summary>Best-effort probe for FTS5 + trigram tokenizer availability, using
/// the same in-memory create-and-match check as DoSelfTestFts5 but returning a
/// Boolean instead of printing.</summary>
/// <returns>True if FTS5 with the trigram tokenizer works in this SQLite build;
/// False on any exception.</returns>
function ProbeFts5Available: Boolean;
var
  Conn: TFDConnection;
  Q   : TFDQuery     ;
begin
  Conn:= TFDConnection.Create(nil);
  try
    try
      Conn.DriverName:= 'SQLite';
      Conn.Params.Values['Database']:= ':memory:';
      Conn.Connected:= True;
      Conn.ExecSQL('CREATE VIRTUAL TABLE t USING fts5(x, tokenize=''trigram'')');
      Conn.ExecSQL('INSERT INTO t(rowid, x) VALUES (1, ''Folder not found'')'  );
      Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= Conn;
        Q.Sql.Text:= 'SELECT rowid FROM t WHERE t MATCH ''older'''; // substring
        Q.Open;
        Result:= (not Q.Eof) and (Q.FieldByName('rowid').AsInteger = 1);
      finally
        Q.Free;
      end;
    except  // dl:ok bare-except@79dc -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
      Result:= False;
    end; // try
  finally
    Conn.Free;
  end; // try
end; // function

/// <summary>v(ADP3 T4f, register K20): the ON-DISK identity of a tree-sitter
/// grammar DLL the process has ALREADY LOADED -- its real path, mtime and byte
/// size. Read via GetModuleHandle/GetModuleFileName so it names the module the
/// loader actually bound, not a path this code guesses next to the exe.</summary>
/// <param name="AModule">Module name as the import declares it, e.g.
/// 'tree-sitter-delphi13.dll'.</param>
/// <returns>'&lt;path&gt;  yyyy-mm-dd hh:nn:ss  N bytes', or 'not loaded' when the
/// module is not in this process, or 'unknown' when it is loaded but cannot be
/// stat'ed.</returns>
/// <remarks>WHY THIS EXISTS AT ALL. `info` printed 'tree-sitter: delphi13 14'
/// and that 14 is the tree-sitter ABI number, identical for every grammar at
/// that ABI (dfm prints 14 too) and unchanged as a DLL ages. The grammar team
/// traced a SIX-WEEK drift and an entire false bug report -- filed against a
/// parser that was not the one running -- to exactly this, and T4c had to build
/// a parse-fixture harness because no version string could answer "is this DLL
/// current". mtime + size cannot answer it either, but unlike the ABI number
/// they CHANGE when the DLL does, which is the whole ask. A real
/// tree_sitter_delphi13_grammar_version() export is upstream's standing offer
/// and remains the better fix.</remarks>
function TreeSitterModuleStamp(const AModule: string): string;
var
  H  : HMODULE                    ;
  Buf: array[0..MAX_PATH] of Char ;
  P  : string                     ;
  Age: TDateTime                  ;
  SR : TSearchRec                 ;
  Sz : Int64                      ;
begin
  Result:= 'not loaded';
  H:= GetModuleHandle(PChar(AModule));
  if H = 0 then Exit;
  Result:= 'unknown';
  if GetModuleFileName(H, Buf, Length(Buf)) = 0 then Exit;
  P:= Buf;
  if not FileAge(P, Age) then Exit;
  Sz:= -1;
  if FindFirst(P, faAnyFile, SR) = 0 then
  try
    Sz:= SR.Size;
  finally
    System.SysUtils.FindClose(SR);
  end;
  Result:= P + '  ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Age);
  if Sz >= 0 then Result:= Result + '  ' + IntToStr(Sz) + ' bytes';
end;

{ `drag-lint shared-unit --in <file.pas> [--add-project <name>] [--apply] [--json]`

  Reads -- and optionally extends -- the `dl:shared` marker that declares a unit
  to be compiled by more than one project.

  DRY-RUN BY DEFAULT, like `allow`: without --apply the new line is printed as a
  -/+ pair and nothing is written. Adding a project that is already listed is a
  no-op at every level -- no edit, no write, `was_added:false` -- because the IDE
  menu item behind this will be pressed twice.

  ROUND-TRIP BEFORE WRITE. The text about to be written is re-parsed and must
  report the project back. This is the same check `allow` carries
  (`CLI.pas:15322`) and for the same reason: on YADF a marker appended to line 1
  landed INSIDE the unit's header block comment, the write "succeeded" with exit
  code 0, and the reader never saw it. A marker that does not parse back reads as
  "declared shared" while behaving as unshared. }
function DoSharedUnit(const AArgs: TArgs): Integer;
const
  MAX_7BIT_CHAR = 127;  // the highest code point a marker may carry: the source stays 7-bit ASCII
var
  UnitPath, ProjName, OldText, NewText, Added: string;
  ProjNames: TArray<string>;
  UseJson, WasAdded: Boolean;
  Projects: TArray<string>;
  JRoot: TJSONObject;
  JProjects: TJSONArray;
  C: Char;
  RoundTripped: Boolean;
begin
  Result  := 0;
  UseJson := AArgs.AsJson or SameText(AArgs.Format, 'json');
  UnitPath:= AArgs.InFile;
  { --add-project is repeatable (G3): every name is kept, in order; a repeat is skipped. }
  ProjNames:= [];
  for var Given: string in AArgs.AddProjectNames do
  begin
    ProjName:= TSharedUnit.ProjectName(Given);
    if (ProjName <> '') and not MatchText(ProjName, ProjNames) then
      ProjNames:= ProjNames + [ProjName];
  end;
  WasAdded:= False;

  if UnitPath = '' then
  begin
    ReportNotFoundFor(UseJson, 'Usage: drag-lint shared-unit --in <file.pas> [--add-project <name>] [--apply] [--json]');
    Exit(1);
  end;

  if not FileExists(UnitPath) then
  begin
    ReportNotFoundFor(UseJson, 'error: file not found: ' + UnitPath);
    Exit(2);
  end;

  { 2.9 WRITEPATH29: read and written in the file's own encoding, BOM included }
  var Fmt: TTextFileFormat:= TTextFileFormat.ReadFile(UnitPath, OldText);
  NewText:= OldText;

  for ProjName in ProjNames do
  begin
    if TSharedUnit.AddProjectToText(NewText, ProjName, Added) then
    begin
      { The marker is appended to source that must stay 7-bit; one pass here is
        cheaper than finding it in a later diff. }
      for C in ProjName do
        if Ord(C) > MAX_7BIT_CHAR then
        begin
          ReportNotFoundFor(UseJson, 'Refusing to write: "' + ProjName + '" is not 7-bit ASCII.');
          Exit(1);
        end;

      RoundTripped:= False;
      Projects:= TSharedUnit.ProjectsOfText(Added);
      for var Proj in Projects do
        if SameText(Proj, ProjName) then
        begin
          RoundTripped:= True;
          Break;
        end;
      if not RoundTripped then
      begin
        ReportNotFoundFor(UseJson, Format('Refusing to write: a dl:shared marker on %s would not parse back ' +
          '(the anchor line is inside a block comment or a string literal, so the marker ' +
          'would be invisible). Place the marker by hand on the unit declaration.', [UnitPath]));
        Exit(1);
      end;

      NewText:= Added;
      WasAdded:= True;
    end;
  end;
  if WasAdded and AArgs.Apply then
  begin
    RequireWritable([UnitPath]);
    TFile.WriteAllBytes(UnitPath, Fmt.Encode(NewText, UnitPath));
  end;

  { Report the state as it now stands: after a write that is the new list, after
    a dry run it is the list the write WOULD produce. }
  Projects:= TSharedUnit.ProjectsOfText(NewText);

  if UseJson then
  begin
    JRoot:= TJSONObject.Create;
    try
      JRoot.AddPair('file', UnitPath);
      JRoot.AddPair('is_shared', TJSONBool.Create(TSharedUnit.IsSharedText(NewText)));
      JProjects:= TJSONArray.Create;
      for var Proj in Projects do
        JProjects.Add(Proj);
      JRoot.AddPair('projects', JProjects);
      if Length(ProjNames) > 0 then
      begin
        JRoot.AddPair('was_added', TJSONBool.Create(WasAdded));
        JRoot.AddPair('already_listed', TJSONBool.Create(not WasAdded));
        JRoot.AddPair('applied', TJSONBool.Create(WasAdded and AArgs.Apply));
      end;
      Writeln(JRoot.ToJSON);
    finally
      JRoot.Free;
    end;
    Exit(0);
  end;

  Writeln(Format('%s: %s', [UnitPath,
    IfThen(TSharedUnit.IsSharedText(NewText), 'shared', 'not shared')]));
  if Length(Projects) > 0 then
    Writeln('  projects: ' + string.Join(', ', Projects));

  if Length(ProjNames) > 0 then
  begin
    if not WasAdded then
      Writeln(Format('  "%s" is already listed (no change)', [string.Join(', ', ProjNames)]))
    else if AArgs.Apply then
      Writeln(Format('  added "%s"', [string.Join(', ', ProjNames)]))
    else
      Writeln(Format('  would add "%s" (dry-run, pass --apply to write)', [string.Join(', ', ProjNames)]));
  end;
end;

{ `drag-lint bookmarks --in <file.pas|dir> [--name <code>] [--json]`

  Lists the `// dl:bk<N>` / `// dl:bk:<CODE>` comment anchors of one unit, or of every
  .pas under a directory; --name keeps only the anchors with that code (goto-by-code:
  the answer is file:line). READ-ONLY: it never writes, so there is no dry-run switch.
  Exit 0 with hits, 3 with none (like a query miss), 1 usage, 2 path not found. }
const
  BOOKMARKS_EXIT_NONE = 3; // no anchor found, like a query miss

function DoBookmarks(const AArgs: TArgs): Integer;
var
  Files: TArray<string>;
  F, Txt: string;
  Hits: TArray<TBookmark>;
  B: TBookmark;
  UseJson: Boolean;
  JArr: TJSONArray;
  JObj: TJSONObject;
  Total: Integer;
begin
  UseJson:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  if AArgs.InFile = '' then
  begin
    ReportNotFoundFor(UseJson, 'Usage: drag-lint bookmarks --in <file.pas|dir> [--name <code>] [--json]');
    Exit(1);
  end;
  if TDirectory.Exists(AArgs.InFile) then
    Files:= TDirectory.GetFiles(AArgs.InFile, '*.pas', TSearchOption.soAllDirectories)
  else if FileExists(AArgs.InFile) then
    Files:= [AArgs.InFile]
  else
  begin
    ReportNotFoundFor(UseJson, 'error: path not found: ' + AArgs.InFile);
    Exit(2);
  end;
  Total:= 0;
  JArr := TJSONArray.Create;
  try
    for F in Files do
    begin
      Txt:= ReadSourceFileText(F);
      Hits:= if AArgs.Name <> '' then TBookmarks.Find(Txt, AArgs.Name) else TBookmarks.Scan(Txt);
      for B in Hits do
      begin
        Inc(Total);
        if UseJson then
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('file', F);
          JObj.AddPair('line', TJSONNumber.Create(B.Line));
          JObj.AddPair('kind', B.Kind);
          JObj.AddPair('code', B.Code);
          JObj.AddPair('hash', B.Hash);
          JObj.AddPair('reason', B.Reason);
          JArr.AddElement(JObj);
        end
        else
          Writeln(Format('%s:%d  %s  %s%s%s', [F, B.Line, B.Kind, B.Code,
            if B.Hash <> '' then '  @' + B.Hash else '', if B.Reason <> '' then '  -- ' + B.Reason else '']));
      end;
    end;
    if UseJson then Writeln(JArr.ToJSON);
  finally
    JArr.Free;
  end;
  Result:= if Total > 0 then 0 else BOOKMARKS_EXIT_NONE;
end;
type
  /// <summary>One `info --db` answer: the staleness verdict for one index and
  /// the facts it was computed from. Filled by ComputeInfoIndexVerdict and read
  /// by BOTH output forms of DoInfo, so the text and JSON verdicts cannot
  /// disagree.</summary>
  /// <remarks>Present=False means the file does not exist (verdict `missing`);
  /// Readable=False means it exists but would not open (verdict `unreadable`).
  /// The fingerprint and stale/newer fields are meaningful only when both are
  /// True. Remedy is empty when the verdict owes nothing.</remarks>
  TInfoIndexVerdict = record
    Present         : Boolean;
    Readable        : Boolean;
    IndexerFp       : string;
    ResolverFp      : string;
    ResolverExpected: string;
    IndexerStale    : Boolean;
    ResolverStale   : Boolean;
    IndexerNewer    : Boolean;
    ResolverNewer   : Boolean;
    Verdict         : string;
    Remedy          : string;
    { Library-first resolve: the stored marker (State = '' when none) and, for a pending one, the
      probe's current word on the library (a readiness token, '' when no marker). }
    LibraryMarker   : TLibraryMarker;
    LibraryState    : string;
    { grammar_dlls (151 GD): the stored content identity of the tree-sitter DLLs the index was
      parsed with ('' = not recorded: an index last completed before 1.50), this engine's, and
      whether they differ. ADDITIVE: the verdict is not changed by it (detection, not
      invalidation -- see GRAMMAR_DLLS_META_KEY). }
    GrammarDllsStored: string;
    GrammarDllsLoaded: string;
    GrammarDllsDiffer: Boolean;
    { GH #25 (1.66): indexed files whose on-disk mtime differs from the index (ProbeIndexFreshness,
      the count `sql --json` reports as stale_files); 0 when none changed or the index carries no build stamp. }
    StaleFiles      : Integer;
    Files           : Integer; { 2.8: files in the index, also those that are gone from disk }
    Pages           : TPageReport; { 2.13: the code pages of its files }
    PageLines       : TArray<string>; { 2.13, --code-pages: file by file }
    PageFiles       : TJSONArray; { the same for --json; owned by whoever takes it, nil otherwise }
    IndexRun        : string; { 2.6: why the index is incomplete (an index run that did not finish); '' = it is not }
  end;

/// <summary>Computes the `info --db` staleness verdict for one index file:
/// `missing`, `unreadable`, `index-newer`, `reparse-owed`, `resolve-owed`,
/// `incomplete` (2.6: an index run started and did not finish), `library-resolve-owed`, `files-changed` (GH #25, 1.66: indexed files changed on
/// disk since the build) or `current`, plus the remedy the owed verdicts carry.</summary>
/// <param name="ADbPath">Index file to inspect; opened read-only and never
/// written.</param>
/// <returns>The verdict and the fingerprints it was computed from.</returns>
/// <remarks>THE VERDICT IS COMPUTED HERE, NOT BY THE CALLER. Handing back two
/// fingerprint strings and letting each consumer compare them is how the
/// comparison drifts -- an absent stamp is the case that has already been got
/// wrong once, in the engine itself, where `PrevRfp &lt;&gt; ''` treated a missing
/// resolver stamp as fresh and cancelled the whole feature. The rule is stated
/// once, here: MISSING IS STALE. Since 1.20.4 the text form of `info` reads this
/// same routine; before it, only `--json` reported --db at all.
///
/// The two remedies are priced differently and the verdict says which, because
/// conflating them is the mistake this reports on -- a re-parse is hours, a
/// re-resolve is minutes.
///
/// CHEAP BY CONSTRUCTION: two keyed lookups in schema_meta, read-only, no
/// COUNT. The IDE's About window has a stated contract against counting rows;
/// the measurement it cites (38 s) belongs to `schema --format json`, which
/// counts every table, while an indexed lookup on the same 3 GB file is
/// 0.5 s. GH #25 (1.66) adds the freshness probe every reading verb already runs
/// for its stderr note: one read of the files table and one stat per file row,
/// still no COUNT over refs or symbols.</remarks>
function ComputeInfoIndexVerdict(const ADbPath: string; AWithPages, AAsJson: Boolean): TInfoIndexVerdict;  // dl:ok boolean-flag-parameter -- both name an option of the verb
begin
  Result:= Default(TInfoIndexVerdict);
  Result.Present:= TFile.Exists(ADbPath);
  if not Result.Present then
  begin
    Result.Verdict:= 'missing';
    Exit;
  end;
  { A file that is not a SQLite database RAISES on open or on the first read
    ("file is not a database"). Uncaught, that ended `info` FATAL (exit 3) and
    lost every other --db of the call; it is exactly what 'unreadable' means. }
  var Ok: Boolean:= False;
  var St: ISymbolStore:= nil;
  try
    St:= OpenReadOnlyStore(ADbPath, Ok, {AQuiet=}True);
    Ok:= Ok and (St <> nil);
    if Ok then
    begin
      Result.IndexerFp       := St.GetMetaValue(INDEXER_FP_KEY );
      Result.ResolverFp      := St.GetMetaValue(RESOLVER_FP_KEY);
      Result.ResolverExpected:= ResolverFingerprint(St);
      Result.LibraryMarker   := LibraryMarkerFromJson(St.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY));
      Result.GrammarDllsStored:= St.GetMetaValue(GRAMMAR_DLLS_META_KEY);
      Result.GrammarDllsLoaded:= LoadedGrammarDllsIdentity;
      { Not recorded is NOT a difference: an older index simply never said. }
      Result.GrammarDllsDiffer:= (Result.GrammarDllsStored <> '') and (Result.GrammarDllsStored <> Result.GrammarDllsLoaded);
      { GH #25: the same probe the stderr note and sql --json's stale_files use (one stat per file row). }
      var Fresh: TFreshnessReport:= ProbeIndexFreshness(St, 0);
      Result.StaleFiles:= if Fresh.Verdict = fvStale then Fresh.Changed else 0;
      Result.Files     := Fresh.Checked + Fresh.Missing;
      Result.Pages     := ReadPageReport(St, ADbPath, True);
      if AWithPages and AAsJson then Result.PageFiles:= PageFilesJson(St)
      else if AWithPages then Result.PageLines:= PageFileLines(St);
      var Marks: TArray<TIndexRunMark>:= ParseIndexRunMarks(St.GetMetaValue(INDEX_RUN_STATE_META_KEY));
      if (Length(Marks) > 0) and not IndexRunIsLive(ADbPath) then
      begin
        Result.IndexRun:= IndexRunReason(Marks);
        Result.Remedy  := Marks[0].Command; { kept by the 'incomplete' verdict; every other verdict writes its own }
      end;
    end;
  except
    on E: Exception do Ok:= False;
  end;
  Result.Readable:= Ok;
  if not Result.Readable then
  begin
    Result.Verdict:= 'unreadable';
    Exit;
  end;
  { The stored indexer fingerprint is a compound
    `v=<ver>;schema=<n>;pp=<n>;plat=<p>`; only the version limb is compared,
    because platform and preprocess differences are legitimate per-index facts,
    not staleness. }
  { C2 (2026-09-23): THE DIRECTION IS THE ADVICE. A stamp NEWER than this
    engine is not owed anything -- re-parsing or re-resolving it here would be
    the downgrade RefuseIfEngineOlderThanDb refuses (ENG-2), so advising it
    named a command that fails. Compared with the refusal's own comparison,
    semantically; an absent or unparseable stamp is never newer (MISSING IS
    STALE). }
  var IdxVer: string:= ExtractorVersionOfFingerprint(Result.IndexerFp);
  var ResVer: string:= ResolverVersionOfFingerprint(Result.ResolverFp);
  Result.IndexerNewer := (IdxVer <> '')
    and (CompareDottedVersions(DRAGLINT_EXTRACTOR_VERSION, IdxVer) < 0);
  Result.ResolverNewer:= (ResVer <> '')
    and (CompareDottedVersions(DRAGLINT_RESOLVER_VERSION, ResVer) < 0);
  Result.IndexerStale := (not Result.IndexerNewer) and ((Result.IndexerFp = '')
    or (Pos('v=' + DRAGLINT_EXTRACTOR_VERSION + ';', Result.IndexerFp) <> 1));
  Result.ResolverStale:= (not Result.ResolverNewer)
    and ((Result.ResolverFp = '') or (Result.ResolverFp <> Result.ResolverExpected));
  { index-newer outranks both owed verdicts: this engine may not write the
    index at all, so neither remedy is available to it. }
  if Result.IndexerNewer or Result.ResolverNewer then
  begin
    Result.Verdict:= 'index-newer';
    Result.Remedy := Format('use a newer engine: the index is at extractor %s / resolver %s, ' +
      'this engine is extractor %s / resolver %s (drag-lint %s). Reads work; an index run ' +
      'with this engine is refused (a writer never downgrades an index).',
      [IdxVer, ResVer, DRAGLINT_EXTRACTOR_VERSION, DRAGLINT_RESOLVER_VERSION, DRAGLINT_VERSION]);
  end
  else if Result.IndexerStale then
  begin
    Result.Verdict:= 'reparse-owed';
    Result.Remedy := IndexRemedyFor(St, ADbPath, {AResolveOnly=}False) + '   (a re-parse: ' + ReparseEstimate(Result.Files, SameText(St.GetMetaValue(SCAN_TYPE_KEY), SCAN_TYPE_LIBRARY)) + ')';
  end
  { 2.6: before resolve-owed -- an interrupted walk also leaves the resolver stamp empty, and --resolve-only does not finish it }
  else if Result.IndexRun <> '' then
    Result.Verdict:= 'incomplete'
  else if Result.ResolverStale then
  begin
    Result.Verdict:= 'resolve-owed';
    Result.Remedy := IndexRemedyFor(St, ADbPath, {AResolveOnly=}True) + '   (minutes, no parse becomes wrong)';
  end
  else if Result.LibraryMarker.State = LIBSTATE_PENDING then
  begin
    { The edges are current for THIS resolver but were derived without the platform library. }
    var LWhy, LFp: string;
    Result.LibraryState:= LibraryReadinessToken(ProbeLibraryReadiness(Result.LibraryMarker.LibraryDb, Result.LibraryMarker.Platform, LWhy, LFp));
    Result.Verdict:= 'library-resolve-owed';
    Result.Remedy := IndexRemedyFor(St, ADbPath, {AResolveOnly=}True) + '   (minutes; the platform library was not ready: ' +
      Result.LibraryMarker.Reason + '; library now: ' + Result.LibraryState + ')';
  end
  { GH #25 (1.66): the fingerprints are current but indexed files changed on disk since the build -- the answers
    can be stale, so the verdict is not `current`. Ranked last: any owed verdict above already implies a reindex. }
  else if Result.StaleFiles > 0 then
  begin
    Result.Verdict:= 'files-changed';
    Result.Remedy := Format('%s   (%d indexed file(s) changed since the build; an incremental run re-parses only those)',
      [IndexRemedyFor(St, ADbPath, {AResolveOnly=}False), Result.StaleFiles]);
  end
  else if Result.Pages.Owed > 0 then
  begin
    Result.Verdict:= 'reparse-owed';
    Result.Remedy := Format('%s   (%d file(s) are read in another code page now; an incremental run re-parses only those)',
      [IndexRemedyFor(St, ADbPath, {AResolveOnly=}False), Result.Pages.Owed]);
  end
  else
    Result.Verdict:= 'current';
end;

function DoInfo(const AArgs: TArgs): Integer;
var
  UseJson  : Boolean;
  BuildDate: string;
  Age      : TDateTime;
  ExePath  : string;
  Plat     : string;
  Fts5     : Boolean;
  TsDelphi : string;
  TsDfm    : string;
  TsDelphiDll: string;
  TsDfmDll   : string;
  JRoot, JTs, JCap: TJSONObject;
begin
  Result:= 0;
  UseJson:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  ExePath:= ParamStr(0);
  BuildDate:= if FileAge(ExePath, Age) then FormatDateTime('yyyy-mm-dd hh:nn:ss', Age) else 'unknown';
  {$IFDEF WIN64} Plat:= 'Win64'; {$ELSE} Plat:= 'Win32'; {$ENDIF}
  Fts5:= ProbeFts5Available;                                    { small helper: try/except the FTS5 create, mirrors DoSelfTestFts5 }
  TsDelphi:= TreeSitterGrammarVersion(tree_sitter_delphi13);     { returns 'N' or 'unknown' }
  TsDfm:= TreeSitterGrammarVersion(tree_sitter_dfm);
  TsDelphiDll:= TreeSitterModuleStamp('tree-sitter-delphi13.dll');
  TsDfmDll   := TreeSitterModuleStamp('tree-sitter-dfm.dll'      );

  if UseJson then
  begin
    JRoot:= TJSONObject.Create;
    try
      JRoot.AddPair('schema', 'info/1');
      JRoot.AddPair('name', 'drag-lint');
      JRoot.AddPair('version', VERSION);
      { THE OTHER TWO VERSIONS, because `version` alone cannot answer the
        question anybody actually has about an index.

        ADDITIVE to schema info/1, like dll_delphi13/dll_dfm before them.

        WHY THEY BELONG HERE. The IDE's About window already shells out to this
        verb, so the channel exists and is already used -- what it lacked was
        anything to COMPARE a database against. A DB stores
        `indexer_fingerprint` and `resolver_fingerprint`; the plugin cannot read
        them (it links no SQLite, see DRagLint.Plugin.DbProbe, which is pure
        path math) and, more importantly, it has no business KNOWING them:
        PLUGIN_VERSION is deliberately independent of both constants, and
        collapsing them into one number is the drift the three-way split exists
        to prevent.

        So the engine reports what it is, the engine reads what the database
        says, and the plugin compares two strings it was handed. That keeps the
        knowledge where it is generated. }
      JRoot.AddPair('extractor_version', DRAGLINT_EXTRACTOR_VERSION);
      JRoot.AddPair('resolver_version' , DRAGLINT_RESOLVER_VERSION );
      JRoot.AddPair('build_date', BuildDate);
      JRoot.AddPair('license', 'MIT');
      JRoot.AddPair('description', DRAGLINT_DESCRIPTION);
      JTs:= TJSONObject.Create;
      JTs.AddPair('delphi13', TsDelphi);
      JTs.AddPair('dfm', TsDfm);
      // K20: 'delphi13'/'dfm' above are ABI numbers. These two are the only
      // fields in this block that move when the DLL does.
      JTs.AddPair('abi_note', 'delphi13/dfm are tree-sitter ABI versions, not grammar versions');
      JTs.AddPair('dll_delphi13', TsDelphiDll);
      JTs.AddPair('dll_dfm', TsDfmDll);
      JRoot.AddPair('tree_sitter', JTs);
      JCap:= TJSONObject.Create;
      JCap.AddPair('fts5', TJSONBool.Create(Fts5));
      JCap.AddPair('cli_verbs', TJSONNumber.Create(CLI_VERB_COUNT));
      { 1.20.6: convert-apply applies a book's #unuse / #use / #useswap. The
        converter/editor greys a unit-rules book out unless this is the JSON
        literal TRUE (its HasCapability tests `is TJSONTrue`), so it is always
        emitted, and never as a string or a number. }
      JCap.AddPair('apply_unit_rules', TJSONBool.Create(True));
      { 1.20.6 (T2e), same JSON-literal-true contract: book_depth = a --rules
        book's '#depth N' sets proptree / convert-scaffold depth;
        progress_lines = those two verbs take --progress-interval S (stderr
        JSON lines, off by default); lazy_validate = convert-validate /
        convert-apply resolve rule paths segment by segment and build no tree. }
      JCap.AddPair('book_depth'    , TJSONBool.Create(True));
      JCap.AddPair('progress_lines', TJSONBool.Create(True));
      JCap.AddPair('lazy_validate' , TJSONBool.Create(True));
      { 1.22.0 (C8 N5), same contract: convert-apply skips and reports
        inherited / inline .dfm instances (apply/1 inherited[]) instead of
        refusing the unit; an engine without the key still refuses (R6). }
      JCap.AddPair('inherited_instances', TJSONBool.Create(True));
      { 1.23.0 (C13 b2), same contract: convert-apply takes --unit more than
        once and converts every unit in ONE process -- one rule-book
        validation, one member cache -- emitting apply-batch/1 under JSON. }
      JCap.AddPair('batch_units', TJSONBool.Create(True));
      { 1.33.0 (CONVERTER G1), same contract: convert-apply --progress writes
        one stderr JSON line per finished unit; stdout unchanged; off by default. }
      JCap.AddPair('batch_progress', TJSONBool.Create(True));
      { 1.23.0 (C13 N4), same contract: with --only, a #unuse / #useswap
        removal that would strand ONLY instances --only left out is skipped
        (apply/1 uses[] action 'skipped') instead of refusing the unit. }
      JCap.AddPair('only_skips_unit_rules', TJSONBool.Create(True));
      { 1.48.0 (wave 148 CV, C12 N5): convert-apply --only-type T1,T2 converts every
        instance of those bare #convert From types; exclusive with --only. }
      JCap.AddPair('only_type', TJSONBool.Create(True));
      { 1.27.0 (C9): convert-apply reconciles uses (watch list kept by .dfm needs,
        introduced names added, ambiguity reported, apply/1 kept/moved rows,
        uses_unresolved, uses_reconcile, uses_reindex) }
      JCap.AddPair('uses_reconcile', TJSONBool.Create(True));
      { 1.27.0, same contract: a #link carrying a cast never writes a .pas
        access site -- one items[] cast-not-applied per site (instance, file,
        line, value = the cast); the 1.26.x kind cast-applied is retired. }
      JCap.AddPair('cast_site_refusal', TJSONBool.Create(True));
      { 1.27.0, same contract: apply/1 pas_uses[] -- what the unit's .pas still
        uses that the map does not cover (status mapped | cast-refused |
        same-name | unmapped | global-dangling), dry run and --apply. }
      JCap.AddPair('pas_uses', TJSONBool.Create(True));
      { 1.28.2: pas_uses[] member rows resolve the From class through the
        unit's scope (uses order, book qualification) and carry resolution
        resolved | ambiguous | class-not-found | member-not-found |
        kind-unknown with candidates[] -- never an empty kind as a fact. }
      JCap.AddPair('pas_uses_resolution', TJSONBool.Create(True));
  { owner ruling 2026-10-11: convert-apply infers an ambiguous bare #convert
    class (project framework, .dfm properties) or refuses it with apply/1
    qualify_fixes[] -- ready-to-paste qualified lines }
  JCap.AddPair('convert_qualify_fix', TJSONBool.Create(True));
  { 1.34.1 (CONV-ENC E1'/E2/E3, shipped together): convert-apply refuses a unit whose
    value does not fit the target .pas/.dfm encoding (apply/1 refusal_kind
    encoding_refused + encoding_refused object), --raise-encoding "<path>=utf8-bom",
    and writes #codes in a text .dfm. }
  JCap.AddPair('convert_encoding_guard', TJSONBool.Create(True));
      { 1.27.0 (C15), same contract: the castlib `value strip-db` VALUE cast
        (#link X <- X : StripDB) rewrites a trailing .db off string literals in
        the .dfm and in .pas literal assignments -- items[] value-cast-applied
        (old_value, value) and value-cast-check (no edit, check by hand). }
      JCap.AddPair('value_cast_strip_db', TJSONBool.Create(True));
      { C18 slice 1, same contract: '#migrate Old -> New' and '#migrate Old ->
        DL_NONE' inside a #convert block are applied at the converted
        instances' bound .pas access sites -- items[] migrate-applied,
        deliberate-break (inst.Old -> DL_NONE(inst.Old)), migrate-check;
        pas_uses[] status mapped for the member. }
      JCap.AddPair('migrate_members', TJSONBool.Create(True));
      JCap.AddPair('migrate_identifiers', TJSONBool.Create(True)); { 1.38 (D2): file-scope / type / enum #migrate in code }
    JCap.AddPair('old_platform_enum_map', TJSONBool.Create(True)); { 1.43 ENUMMAP: convert-apply --old-platform-db }
    JCap.AddPair('glyph_stitch', TJSONBool.Create(True)); { 1.56 GLYPH: convert-apply / convert-validate --glyph-stitch promoted }
      { E18 (1.33.0): cycles --fix plans, gates and (with --apply) writes the mechanical
        fix of one circular group -- cycle-fix/1 JSON, exit 0 / 1 / 2. }
      JCap.AddPair('cycle_fix', TJSONBool.Create(True));
      { 1.25.0, same contract: convert-apply lists the descendant units that
        still stream or use an instance it converts (apply/1 descendants[],
        items[] kind descendant-not-converted) -- a warning, never a refusal. }
      JCap.AddPair('descendant_warnings', TJSONBool.Create(True));
      { 1.26.0 (C8 N2 / N2a; name agreed with the converter): an inherited /
        inline instance whose declaring ancestor already has the To type is
        RETYPED, its block and its code access sites converted, and a field a
        converted ancestor declares is followed in code -- apply/1 inherited[]
        gains `action` retyped | code | skipped, items[] kind
        inherited-instance-retyped. }
      JCap.AddPair('inherited_retype', TJSONBool.Create(True));
      { 1.26.7 (converter request): a code-only use of a field an UNCONVERTED
        ancestor declares is listed too -- inherited[] action skipped,
        ancestor_state unconverted, reason 'ancestor not converted' }
      JCap.AddPair('inherited_code_unconverted', TJSONBool.Create(True));
      { 1.26.5 (E17): the '#warn' and '#check-ref' directives -- items[] kinds
        book-warning, ref-path-like, ref-dangling, ref-not-checked. }
      JCap.AddPair('book_warn', TJSONBool.Create(True));
      JCap.AddPair('check_ref', TJSONBool.Create(True));
      JRoot.AddPair('capabilities', JCap);
      JRoot.AddPair('exe_path', ExePath);
      JRoot.AddPair('platform', Plat);

      { `info --db <path>` (repeatable): per-index staleness, so a caller that
        already has a connection to this engine can ask the question in ONE
        spawn instead of learning SQLite. The verdict rule lives in
        ComputeInfoIndexVerdict, shared with the text form below. The key
        order here is the info/1 contract and is unchanged from 1.20.3. }
      if Length(AArgs.DbPaths) > 0 then
      begin
        var JIdx: TJSONArray:= TJSONArray.Create;
        JRoot.AddPair('indexes', JIdx);
        for var DbP: string in AArgs.DbPaths do
        begin
          var V: TInfoIndexVerdict:= ComputeInfoIndexVerdict(DbP, AArgs.CodePages, True);
          var JOne: TJSONObject:= TJSONObject.Create;
          JIdx.AddElement(JOne);
          JOne.AddPair('path', DbP);
          JOne.AddPair('present', TJSONBool.Create(V.Present));
          if V.Readable then
          begin
            JOne.AddPair('indexer_fingerprint' , V.IndexerFp);
            JOne.AddPair('resolver_fingerprint', V.ResolverFp);
            JOne.AddPair('extractor_expected'  , DRAGLINT_EXTRACTOR_VERSION);
            JOne.AddPair('resolver_expected'   , V.ResolverExpected);
            JOne.AddPair('indexer_stale' , TJSONBool.Create(V.IndexerStale));
            JOne.AddPair('resolver_stale', TJSONBool.Create(V.ResolverStale));
            JOne.AddPair('indexer_newer' , TJSONBool.Create(V.IndexerNewer));
            JOne.AddPair('resolver_newer', TJSONBool.Create(V.ResolverNewer));
            JOne.AddPair('grammar_dlls_stored', V.GrammarDllsStored);
            JOne.AddPair('grammar_dlls_loaded', V.GrammarDllsLoaded);
            JOne.AddPair('grammar_dlls_differ', TJSONBool.Create(V.GrammarDllsDiffer));
            JOne.AddPair('files', TJSONNumber.Create(V.Files)); { 2.8: additive; the plugin tells from it how long a re-parse takes }
            JOne.AddPair('stale_files', TJSONNumber.Create(V.StaleFiles)); { GH #25: additive, as sql/1 carries it }
            JOne.AddPair('incomplete', TJSONBool.Create(V.IndexRun <> '')); { 2.6: additive }
            if V.IndexRun <> '' then JOne.AddPair('incomplete_reason', V.IndexRun);
            JOne.AddPair('code_pages', V.Pages.ToJson); { 2.13: additive }
            if V.PageFiles <> nil then JOne.AddPair('code_page_files', V.PageFiles);
          end;
          JOne.AddPair('verdict', V.Verdict);
          if V.Remedy <> '' then
            JOne.AddPair('remedy', V.Remedy);
          if V.LibraryMarker.State <> '' then
          begin
            { Additive to info/1: the stored marker as an object, plus the library's state now. }
            var JLib: TJSONObject:= TJSONObject(TJSONObject.ParseJSONValue(LibraryMarkerToJson(V.LibraryMarker)));
            if V.LibraryState <> '' then JLib.AddPair('library_state', V.LibraryState);
            JOne.AddPair('library_resolve', JLib);
          end;
        end;
      end;

      WriteStdoutDocument(JRoot.ToJSON + sLineBreak); // after every stderr byte (T2i R18)
    finally
      JRoot.Free;
    end;
  end
  else
  begin
    Writeln('drag-lint ', VERSION, '  (built ', BuildDate, ')');
    Writeln('License: MIT');
    Writeln(DRAGLINT_DESCRIPTION);
    // K20: labelled 'ABI' on purpose. This number is the tree-sitter ABI, it is
    // the same for every grammar at that ABI, and it does not move when the
    // grammar is rebuilt -- reading it as a grammar version cost six weeks and a
    // false bug report. The two lines under it are what actually changes.
    Writeln('tree-sitter ABI: delphi13 ', TsDelphi, ' / dfm ', TsDfm, '   (ABI, NOT a grammar version)');
    Writeln('  delphi13 dll: ', TsDelphiDll);
    Writeln('  dfm      dll: ', TsDfmDll);
    { v1511 D01: the text form had lost what --json carries (extractor / resolver), and
      nothing printed the grammar DLLs' content identity -- the value an index records
      (GRAMMAR_DLLS_META_KEY) and the only grammar "version" the DLLs expose. }
    Writeln('extractor: ', DRAGLINT_EXTRACTOR_VERSION);
    Writeln('resolver: ', DRAGLINT_RESOLVER_VERSION);
    Writeln('grammar dlls: ', LoadedGrammarDllsIdentity, '   (content identity: size:sha256-16 per DLL)');
    Writeln('capabilities: FTS5=', BoolToStr(Fts5, True), ', CLI verbs=', CLI_VERB_COUNT);
    Writeln('exe: ', ExePath, '   platform: ', Plat);
    { 1.20.4: --db was honoured by --json only, so the text form silently
      dropped the question it was asked. Same routine, same verdict. }
    for var DbP: string in AArgs.DbPaths do
    begin
      var V: TInfoIndexVerdict:= ComputeInfoIndexVerdict(DbP, AArgs.CodePages, False);
      Writeln('index: ', DbP, '  verdict: ', V.Verdict);
      if V.Remedy <> '' then
        Writeln('  remedy: ', V.Remedy);
      if V.IndexRun <> '' then Writeln('  INCOMPLETE: ', V.IndexRun);
      if V.Pages.Line <> '' then Writeln('  code-pages= ', V.Pages.Line);
      for var FileLine: string in V.PageLines do Writeln('    ', FileLine);
      if V.LibraryMarker.State <> '' then
        Writeln('  library_resolve: ', V.LibraryMarker.State, '  ', V.LibraryMarker.Reason);
      if V.GrammarDllsDiffer then
      begin
        Writeln('  grammar: DIFFERS -- parsed with ', V.GrammarDllsStored);
        Writeln('           this engine loads   ', V.GrammarDllsLoaded);
        Writeln('           remedy: index --rebuild (the verdict above does not see this; an incremental run will not re-parse)');
      end;
    end;
  end;
end; // function

// v0.25: drag-lint generate-docs --qname X [--format xmldoc|pasdoc] [--db PATH]
// Generates a doc stub (XMLDoc or PasDoc format) for the given symbol and
// prints it to stdout. Exit 2 on usage error, 1 if symbol not found, 0 on success.
function DoGenerateDocs(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore  ;
  Fmt  : TDocStubFormat;
  Stub : string        ;
begin
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint generate-docs --qname X [--format xmldoc|pasdoc] [--db PATH]');
    Exit (2 );
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'generate-docs', AArgs.DbPath) then Exit(2);
  Fmt:= if SameText(AArgs.Format, 'pasdoc') then dsfPasDoc else dsfXmlDoc;
  Stub:= TDocStubGenerator.Generate(Store, AArgs.QName, Fmt);
  if Stub = '' then
  begin
    Writeln(Format('No stub generated for %s (symbol not found)', [AArgs.QName]));
    Exit(1);
  end;
  Writeln(Stub);
  Result:= 0;
end; // function

// Task 5: parses the --methods <csv> flag into a TEnumHelperMethods set.
// '' (flag absent) -> all 6 (the documented default). Recognized tokens:
// tobyte,frombyte,tointeger,frominteger,tostring,fromstring (case-insensitive,
// comma-separated, blank entries skipped). Returns False (AMethods undefined)
// on any unrecognized token so the caller can raise a usage error -- this
// mirrors --disable/--enable's CSV-of-ids convention elsewhere in this file,
// but those are validated downstream by the rule catalog; enum-helper methods
// have no catalog to check against, so parsing itself is the validation gate.
function TryParseEnumMethods(const ACsv: string; out AMethods: TEnumHelperMethods): Boolean;
const
  cAllMethods = [ehmToByte, ehmFromByte, ehmToInteger, ehmFromInteger, ehmToString, ehmFromString];
var
  Token: string;
  T    : string;
begin
  if Trim(ACsv) = '' then
  begin
    AMethods:= cAllMethods;
    Exit(True);
  end;
  AMethods:= [];
  for Token in ACsv.Split([',']) do
  begin
    T:= LowerCase(Trim(Token));
    if T = '' then Continue
    else if T = 'tobyte'      then Include(AMethods, ehmToByte)
    else if T = 'frombyte'    then Include(AMethods, ehmFromByte)
    else if T = 'tointeger'   then Include(AMethods, ehmToInteger)
    else if T = 'frominteger' then Include(AMethods, ehmFromInteger)
    else if T = 'tostring'    then Include(AMethods, ehmToString)
    else if T = 'fromstring'  then Include(AMethods, ehmFromString)
    else Exit(False);
  end;
  Result:= True;
end; // function

{ create-enum-helper --apply --json: why no helper was written. pAction and pMessage are the planner's. }
function CreateEnumRefusal(const pAction, pMessage: string; pGateRefused: Boolean): TApplyRefusal;
begin
  if pGateRefused then Exit(RefusalOfLines(SaidOnStdErr, 1));
  Result.Code  := pAction;
  Result.Reason:= pMessage;
end;

function DoCreateEnumHelper(const AArgs: TArgs): Integer;
var
  Store     : ISymbolStore     ;
  Ok        : Boolean          ;
  Methods   : TEnumHelperMethods;
  ToStrMode : TToStringMode    ;
  Res       : TEnumHelperResult;
  O         : TJSONObject      ;
  Applied   : Boolean          ;
  ActionStr : string           ;
begin
  if AArgs.QName = '' then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint create-enum-helper --qname <TEnum> [--apply|--json|--no-backup] [--methods <csv>] [--tostring rtti|case] [--db PATH]');
    Exit(2);
  end;
  if not TryParseEnumMethods(AArgs.EnumMethodsStr, Methods) then
  begin
    Writeln(ErrOutput, Format('ERROR: unrecognized --methods token in "%s" (expected tobyte,frombyte,tointeger,frominteger,tostring,fromstring)', [AArgs.EnumMethodsStr]));
    Exit(2);
  end;
  if SameText(AArgs.EnumToString, 'case') then ToStrMode:= tsmCase
  else if (AArgs.EnumToString = '') or SameText(AArgs.EnumToString, 'rtti') then ToStrMode:= tsmRtti
  else
  begin
    Writeln(ErrOutput, Format('ERROR: --tostring must be rtti or case, got "%s"', [AArgs.EnumToString]));
    Exit(2);
  end;

  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(ErrOutput, Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit(2);

  var Several: string:= NamesakeRefusal(Store, AArgs.QName, EnumsNamed(Store, AArgs.QName)); { 2.9 WRITEPATH29 }
  if Several <> '' then
  begin
    if AArgs.PreviewJson then Exit(EmitRefusedPreview('create-enum-helper', AArgs.QName, WRITE_TARGET_AMBIGUOUS, Several));
    Writeln(ErrOutput, 'REFUSED: ' + Several);
    Exit(2);
  end;
  Res:= TEnumHelperRefactoring.Build(Store, AArgs.QName, Methods, ToStrMode);

  case Res.Action of
    ehaBuilt          : ActionStr:= 'built';
    ehaExists         : ActionStr:= 'exists';
    ehaNoImplSection  : ActionStr:= 'no_impl_section';
    ehaNotFound       : ActionStr:= 'not_found';
    ehaUsesInInclude  : ActionStr:= 'uses_in_include'; { N-06 }
    else                ActionStr:= 'unknown';
  end;

  { 2.1 F01: the preview is the plan --apply would write; any other action is the verb's refusal. }
  if AArgs.PreviewJson then
    Exit(if Res.Action = ehaBuilt then EmitEditsPreview('create-enum-helper', AArgs.QName, Res.Edits)
      else EmitRefusedPreview('create-enum-helper', AArgs.QName, ActionStr, Res.Message));

  Applied:= AArgs.Apply and (Res.Action = ehaBuilt) and (Length(Res.Edits) > 0);
  var GateRefused:= False;
  var GatedWrite:= False;  { B22: the gate keeps .BCK<n> backups, not .bak }
  if Applied then
  begin
    { 1.52 GATE2: gated by default, as extract-method (ResolveFixerGate). }
    var Touched: Integer;
    var GateArgs:= AArgs;
    var GateMsg: string;
    var Verdict:= ResolveFixerGate('create-enum-helper', AArgs.ProjectPath, AArgs.DbPath, Res.FilePath,
      AArgs.NoCompileGate, GateArgs.ProjectPath, GateMsg);
    Writeln(ErrOutput, GateMsg);
    if Verdict = fgvRefused then Exit(2); { --json: DRagLint.CLI.JsonGuard writes the refusal }
    if Verdict = fgvGated then
    begin
      OpenGateStandDown('create-enum-helper', AArgs.DbPath);
      try
        Applied:= ApplyEditsGated(Res.Edits, 'create-enum-helper', GateArgs, Touched);
      finally
        CloseGateStandDown;
      end;
      GateRefused:= not Applied;
      GatedWrite:= True;
    end
    else TTextEditApplier.Apply(Res.Edits, not AArgs.NoBackup);
  end;

  if AArgs.AsJson then
  begin
    O:= TJSONObject.Create;
    try
      O.AddPair('qname' , Res.EnumName);
      O.AddPair('file'  , Res.FilePath);
      O.AddPair('action', ActionStr   );
      O.AddPair('edits' , TJSONNumber.Create(Length(Res.Edits)));
      O.AddPair('applied', TJSONBool.Create(Applied));
      if AArgs.Apply and not Applied then { 2.12: why, not only that }
        O.AddPair('refused', CreateEnumRefusal(ActionStr, Res.Message, GateRefused).ToJson);
      Writeln(O.ToJson);
    finally
      O.Free;
    end; // try
    if (Res.Action <> ehaBuilt) or GateRefused then Exit(1);
    Exit(0);
  end; // if

  if Res.Action <> ehaBuilt then
  begin
    Writeln(ErrOutput, Format('REFUSED: %s', [Res.Message]));
    Exit(1);
  end;
  if GateRefused then Exit(1);  { the compile gate refused: said on stderr, nothing written }

  if AArgs.Apply then
    Writeln(Format('create-enum-helper: %s helper built, %d edit(s) applied%s',
      [Res.EnumName, Length(Res.Edits), (if AArgs.NoBackup then '' else if GatedWrite then ' (.BCK backup written)' else ' (.bak written)')]))
  else
  begin
    Writeln(TTextEditApplier.RenderDryRun(Res.Edits));
    Writeln(Format('create-enum-helper: %d edit(s) for %s -- pass --apply to write', [Length(Res.Edits), Res.EnumName]));
  end;
  Result:= 0;
end; // function

function DoHelpersOf(const AArgs: TArgs): Integer;
type
  THelperRow = record
    Helper: string;
    Target: string;
    UnitPath: string;
  end;
var
  Store     : ISymbolStore       ;
  Ok        : Boolean            ;
  Edges     : TArray<THelperEdge>;
  E         : THelperEdge        ;
  Rows      : TList<THelperRow>  ;
  Seen      : TDictionary<string, Boolean>;
  Row       : THelperRow         ;
  TargetName: string             ;
  HelperSym : TSymbol            ;
  Dbs       : TArray<string>     ;
  Db        : string             ;
begin
  TargetName:= AArgs.Name;
  if TargetName = '' then TargetName:= AArgs.Path; // positional <T> falls into Path (no --name given)
  if TargetName = '' then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint helpers-of <T> [--json] --db <db> [--db <library-db>]');
    Exit(2);
  end;
  { 1.69.1 CHECKUNIT: EVERY --db is read (the project index first, then e.g. the platform library), so a helper declared
    in a later db is found; a helper listed by two dbs, or the same db given twice, is one row. }
  Dbs:= AArgs.DbPaths;
  if Length(Dbs) = 0 then Dbs:= TArray<string>.Create(AArgs.DbPath);
  for Db in Dbs do
    if not FileExists(Db) then
    begin
      Writeln(ErrOutput, Format('Database not found: %s', [Db]));
      Exit(2);
    end;

  Rows:= TList<THelperRow>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for Db in Dbs do
    begin
      Store:= OpenReadOnlyStore(Db, Ok);
      if not Ok then Exit(2);
      Edges:= Store.FindHelpersOfType(TargetName);
      for E in Edges do
      begin
        HelperSym:= Store.GetSymbolById(E.HelperSymbolId);
        Row.Helper  := HelperSym.Name;
        Row.Target  := E.TargetName;
        Row.UnitPath:= Store.GetFilePath(HelperSym.FileId);
        if Seen.TryAdd(LowerCase(Row.Helper + '|' + Row.Target + '|' + Row.UnitPath), True) then Rows.Add(Row);
      end;
    end;

    if AArgs.AsJson then
    begin
      var Arr: TJSONArray:= TJSONArray.Create;
      try
        for Row in Rows do
        begin
          var O: TJSONObject:= TJSONObject.Create;
          O.AddPair('helper', Row.Helper);
          O.AddPair('target', Row.Target);
          O.AddPair('unit'  , Row.UnitPath);
          Arr.AddElement(O);
        end;
        Writeln(Arr.ToJson);
      finally
        Arr.Free;
      end; // try
      Exit(0);
    end; // if

    if Rows.Count = 0 then Writeln(Format('helpers-of %s: no helper found', [TargetName]))
    else
      for Row in Rows do
        Writeln(Format('%s helper for %s in %s', [Row.Helper, Row.Target, Row.UnitPath]));
    Result:= 0;
  finally
    Seen.Free;
    Rows.Free;
  end;
end; // function

// v0.69 D2b: drag-lint safe-delete --name <QName> [--json|--apply|--no-backup] --db <db>
// Deletes the declaration (and impl body) of QName iff it has zero references.
// Exit 0 on success; 2 on refused (referenced symbol) or usage error; 1 on no edit.
function DoSafeDelete(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore; Edits: TArray<TTextEdit>; Reason: string;
begin
  if AArgs.Name = '' then
  begin
    Writeln('ERROR: safe-delete needs --name <QualifiedName>');
    Exit(2);
  end;
  if AArgs.DbPath = '' then
  begin
    Writeln('ERROR: --db required');
    Exit(2);
  end;
  { A read-only open does not CREATE a missing file, so without this the verb
    died "FATAL: unable to open database file" (exit 3) -- fix round 1. }
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  { READ-ONLY (D24): safe-delete edits SOURCE, never the index; a writable open
    plus Migrate rewrote the index's stamp pages on every dry run. }
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2);
  Edits:= nil;
  Reason:= NamesakeRefusal(Store, AArgs.Name, Store.FindSymbolsByQualifiedName(AArgs.Name)); { 2.9 WRITEPATH29 }
  if Reason = '' then Reason:= NamedInStringRefusal(Store, AArgs.Name); { 2.13: FindComponent('Name') needs the component }
  if Reason = '' then Edits:= TSafeDeleteRefactoring.Build(Store, AArgs.Name, Reason);
  { 2.13: a use the index has no row for: in an include file, in a left-out branch, in the expression of an IF directive }
  if Reason = '' then
    for var Place: TCsPlace in UnreadUses((Store as TSQLiteSymbolStore).GetConnection, AArgs.Name.Substring(AArgs.Name.LastIndexOf('.') + 1), True) do
    begin
      Edits:= nil;
      Reason:= Format('"%s" at %s:%d %s -- refusing to delete', [AArgs.Name, Place.Path, Place.Line, Place.Why]);
      Break;
    end;
  if Reason = '' then Reason:= AddFormObject(Store, AArgs.Name, Edits); { 2.13: the object of the form file goes with its field, or nothing goes }
  { 2.1 F01: --preview-json -- the plan WriteFixerEdits would write, or the refusal }
  if AArgs.PreviewJson then
    Exit(if Reason <> '' then EmitRefusedPreview('safe-delete', AArgs.Name, 'safe-delete-refused', Reason)
      else EmitEditsPreview('safe-delete', AArgs.Name, Edits));
  if Reason <> '' then
  begin
    Writeln('REFUSED: ' + Reason);
    Exit(2);
  end;
  if Length(Edits) = 0 then
  begin
    Writeln('No edit computed.');
    Exit(1);
  end;
  if AArgs.AsJson and not AArgs.Apply then
  begin
    var Arr: TJSONArray:= TJSONArray.Create;
    try
      for var E in Edits do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('file', E.FilePath);
        O.AddPair('delete_from', TJSONNumber.Create(E.Line   ));
        O.AddPair('delete_to'  , TJSONNumber.Create(E.EndLine));
        Arr.AddElement(O);
      end;
      Writeln(Arr.ToJson);
    finally Arr.Free; end;
    Exit(0);
  end;
  if not AArgs.Apply then
  begin
    Writeln(TTextEditApplier.RenderDryRun(Edits));
    Writeln(Format('Dry run: delete "%s". Pass --apply to write.', [AArgs.Name]));
    Exit(0);
  end;
  { 1.62 OWED-FIX: through the compile gate by default (see DoFindUnit); the project must build before and after. }
  var Touched: Integer;
  if not WriteFixerEdits(Edits, 'safe-delete', AArgs, Edits[0].FilePath, {pBaselineMayFail=}False, Touched, Result) then Exit;
  Writeln(if AArgs.AsJson then EditsDoneJson('safe-delete', AArgs.Name, Edits) else Format('Deleted "%s" (%d file).', [AArgs.Name, Touched]));
  Result:= 0;
end; // function

function DoExtractMethod(const AArgs: TArgs): Integer;
var
  Edits : TArray<TTextEdit>;
  Refuse: string           ;
begin
  if (AArgs.InFile = '') or (AArgs.FromLine <= 0) or (AArgs.ToLine <= 0) or (AArgs.Name = '') then
  begin
    Writeln(ErrOutput, 'ERROR: extract-method needs --file <F> --from-line <L1> --to-line <L2> --name <N>');
    Exit(2);
  end;
  var Store: ISymbolStore:= nil; { optional: it tells which unit declares a type of the new heading }
  if (AArgs.DbPath <> '') and TFile.Exists(AArgs.DbPath) then
  begin
    var Opened: Boolean;
    Store:= OpenReadOnlyStore(AArgs.DbPath, Opened);
    if not Opened then Store:= nil;
  end;
  Edits:= TExtractMethodRefactoring.Build(AArgs.InFile, AArgs.FromLine, AArgs.ToLine, AArgs.Name, Refuse, Store);
  Store:= nil; { closed before the compile gate builds }
  { 2.1 F01: --preview-json -- the plan the applier / gate would write, or the refusal }
  if AArgs.PreviewJson then
  begin
    var Target: string:= Format('%s:%d-%d', [AArgs.InFile, AArgs.FromLine, AArgs.ToLine]);
    Exit(if Refuse <> '' then EmitRefusedPreview('extract-method', Target, 'extract-method-refused', Refuse)
      else EmitEditsPreview('extract-method', Target, Edits));
  end;
  if Refuse <> '' then
  begin
    Writeln(ErrOutput, 'REFUSED: ' + Refuse);
    Exit(2);
  end;
  if Length(Edits) = 0 then
  begin
    Writeln(ErrOutput, 'No edit computed.');
    Exit(1);
  end;
  if AArgs.AsJson and not AArgs.Apply then
  begin
    var Arr: TJSONArray:= TJSONArray.Create;
    try
      for var E in Edits do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('file', E.FilePath);
        O.AddPair('line'   , TJSONNumber.Create(E.Line   ));
        O.AddPair('col'    , TJSONNumber.Create(E.Col    ));
        O.AddPair('endLine', TJSONNumber.Create(E.EndLine));
        O.AddPair('endCol' , TJSONNumber.Create(E.EndCol ));
        O.AddPair('text', E.Text);
        Arr.AddElement(O);
      end;
      Writeln(Arr.ToJson);
    finally Arr.Free; end;
    Exit(0);
  end; // if
  if not AArgs.Apply then
  begin
    Writeln(TExtractMethodRefactoring.RenderDryRun(Edits));
    Writeln(Format('Dry run: extract "%s". Pass --apply to write.', [AArgs.Name]));
    Exit(0);
  end;
  { 1.52 GATE2: the compile gate is the default -- --project, the DB's project, or the project that names the unit;
    none = REFUSED (no-project), exit 2; --no-compile-gate writes unbuilt. }
  var Touched: Integer;
  var GateArgs:= AArgs;
  var GateMsg: string;
  var Verdict:= ResolveFixerGate('extract-method', AArgs.ProjectPath, AArgs.DbPath, AArgs.InFile, AArgs.NoCompileGate,
    GateArgs.ProjectPath, GateMsg);
  Writeln(ErrOutput, GateMsg);
  if Verdict = fgvRefused then Exit(2);
  if Verdict = fgvGated then
  begin
    { 1.52 BK-GATE B21: `drag-lint shutdown --db` reaches the build this write waits on (rolled back, exit 1). }
    OpenGateStandDown('extract-method', AArgs.DbPath);
    try
      if not ApplyEditsGated(Edits, 'extract-method', GateArgs, Touched) then Exit(1);
    finally
      CloseGateStandDown;
    end;
  end
  else Touched:= TTextEditApplier.Apply(Edits, not AArgs.NoBackup);
  Writeln(if AArgs.AsJson then EditsDoneJson('extract-method', AArgs.Name, Edits) else Format('Applied: extracted "%s" (%d file).', [AArgs.Name, Touched]));
  Result:= 0;
end; // function

{ change-signature: the flags as a planner request; False after the usage / database error is written (exit 2). }
function ChangeSignatureRequestOf(const AArgs: TArgs; out ARequest: TChangeSignatureRequest): Boolean;
begin
  var Flags:= Default(TChangeSignatureFlags);
  Flags.Name       := AArgs.Name;
  Flags.Add        := AArgs.CsAdd;
  Flags.Remove     := AArgs.CsRemove;
  Flags.Order      := AArgs.CsOrder;
  Flags.Position   := AArgs.CsPosition;
  Flags.KeepDefault:= AArgs.CsKeepDefault;
  var Anchor:= if AArgs.ProjectPath <> '' then ExtractFilePath(ExpandFileName(AArgs.ProjectPath)) else AnchorDirForDb(AArgs.DbPath);
  var Usage:= BuildChangeSignatureRequest(Flags, TOwnRoots.Load(Anchor).Roots, ARequest);
  Result:= False;
  if AArgs.Apply and AArgs.Plan then Writeln(ErrOutput, 'ERROR: change-signature takes --plan or --apply, not both')
  else if ExplicitDbsExist(AArgs, 'change-signature') and not NoDbResolved(AArgs.DbPath, 'change-signature') then
  begin
    Result:= Usage = '';
    if not Result then
    begin
      Writeln(ErrOutput, 'ERROR: ' + Usage);
      WriteVerbHelp('change-signature');
    end;
  end;
end;

{ change-signature: a plan that was not applied, as text or one JSON document. }
procedure PrintChangeSignaturePlan(const APlan: TChangeSignaturePlan; AJson: Boolean);
begin
  if AJson then Writeln(ChangeSignaturePlanJson(APlan, False))
  else
  begin
    Writeln(RenderChangeSignaturePlan(APlan));
    Writeln(Format('Plan: %s %s -- %d edit(s) in %d call site(s). Pass --apply to write.',
      [APlan.Target, APlan.After, Length(APlan.Edits), Length(APlan.CallSites)]));
  end;
end;

function DoChangeSignature(const AArgs: TArgs): Integer;
begin
  Result:= 2;
  var Request: TChangeSignatureRequest;
  var Ok: Boolean;
  var Json:= AArgs.AsJson or SameText(AArgs.Format, 'json');
  if not ChangeSignatureRequestOf(AArgs, Request) then Exit;
  var Store:= OpenReadOnlyStore(AArgs.DbPath, Ok);
  if not Ok then Exit;
  var LibPath:= if Length(AArgs.LibraryDbs) > 0 then AArgs.LibraryDbs[0] else ResolveLibraryDb(AArgs);
  if (LibPath <> '') and TFile.Exists(LibPath) then
  begin
    var LibOk: Boolean;
    Request.LibraryStore:= OpenReadOnlyStore(LibPath, LibOk, True);
  end;
  Request.Line:= AArgs.RefLine;
  Request.SearchPath:= PlannerSearchPath(AArgs);
  var Plan:= PlanChangeSignature(Store, Request);
  var Hint: string:= if Plan.Refused then HintForRefusal(ChangeSignatureRefusalCode(Plan.Refusal), LibraryHintFor(Store, AArgs.ProjectPath, HintLibraryDb(AArgs))) else '';  { 2.5 AMBIGHINT25 }
  var Touched: Integer;
  { 2.1 F12: --preview-json prints the plan --apply would write (or the planner's refusal) as refactor-preview/1 and writes nothing. }
  if AArgs.PreviewJson then
    Exit(if Plan.Refused then EmitRefusedPreview('change-signature', Plan.Target, ChangeSignatureRefusalCode(Plan.Refusal), Plan.Reason + (if Hint <> '' then ' (' + Hint + ')' else ''))
      else EmitEditsPreview('change-signature', Plan.Target, Plan.Edits));
  if Plan.Refused then
  begin
    Writeln(ErrOutput, Format('REFUSED (%s): %s', [ChangeSignatureRefusalCode(Plan.Refusal), Plan.Reason]));
    if Hint <> '' then Writeln(ErrOutput, 'hint: ' + Hint);
    if Json then Writeln(ChangeSignaturePlanJson(Plan, False, Hint));
  end
  else if not AArgs.Apply then
  begin
    PrintChangeSignaturePlan(Plan, Json);
    Result:= 0;
  end
  else if WriteFixerEdits(Plan.Edits, 'change-signature', AArgs, Plan.Edits[0].FilePath, {pBaselineMayFail=}False, Touched, Result) then
  begin
    if Json then Writeln(ChangeSignaturePlanJson(Plan, True))
    else
    begin
      for var Line: string in Plan.NotSeen do Writeln('not seen: ' + Line);
      Writeln(Format('Applied: %s now %s (%d file).', [Plan.Target, Plan.After, Touched]));
    end;
    Result:= 0;
  end;
end; // function

function DoExceptionFacts(const AArgs: TArgs): Integer;
begin
  if (AArgs.Target = '') = (AArgs.Name = '') then
  begin
    Writeln(ErrOutput, 'ERROR: exception-facts needs exactly one of --target <routine> and --name <Type>');
    Exit(2);
  end;
  if not ExplicitDbsExist(AArgs, 'exception-facts') then Exit(2);
  if NoDbResolved(AArgs.DbPath, 'exception-facts') then Exit(2);
  var RoOk: Boolean;
  OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then
  begin
    StaleDbRefusesRun(AArgs, 'exception-facts', AArgs.DbPath);
    Exit(2);
  end;
  var Facts:= ExceptionFactsOf(AArgs.DbPath, AArgs.Target, AArgs.Name);
  if AArgs.AsJson then Writeln(ExceptionFactsJson(Facts))
  else WriteExceptionFacts(Facts);
  Result:= 0;
end;

/// <summary>1.67 COND-SEL (SPEC-COND-INDEX 2.6): ASymbols without the ones declared in
/// a conditional copy of a library unit (project_copies) -- vendor code the project
/// index holds only for its defines, never the project's own.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ASymbols">Candidates.</param>
/// <returns>ASymbols itself when the index holds no copy.</returns>
function WithoutCopySymbols(const AStore: ISymbolStore; const ASymbols: TArray<TSymbol>): TArray<TSymbol>;
var
  CopyIds: TDictionary<Int64, Boolean>;
begin
  Result:= ASymbols;
  if not AStore.HasProjectCopies then Exit;
  CopyIds:= TDictionary<Int64, Boolean>.Create;
  try
    for var CopyRow: TProjectCopyRow in AStore.GetProjectCopies do CopyIds.AddOrSetValue(CopyRow.FileId, True);
    if CopyIds.Count = 0 then Exit;
    Result:= nil;
    for var S: TSymbol in ASymbols do
      if not CopyIds.ContainsKey(S.FileId) then Result:= Result + [S];
  finally
    CopyIds.Free;
  end;
end;

// v0.25: drag-lint find-deadcode [--kind K] [--include-private] [--db PATH]
// Lists symbols with no callers in the index. Exit 0 if any found, 1 if none,
// 2 on usage error.
function DoFindDeadCode(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore   ;
  Symbols: TArray<TSymbol>;
begin
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'find-deadcode', AArgs.DbPath) then Exit(2);
  Symbols:= TDeadCodeFinder.Find(Store, AArgs.Kind, AArgs.IncludePrivate);
  Symbols:= WithoutCopySymbols(Store, Symbols); { 1.67 COND-SEL: a copy's unused members are the library's }
  if AArgs.AsJson then WriteDeadCodeJson(Symbols, Store) { 2.8 JSON28 }
  else
  begin
    if Length(Symbols) > 0 then Writeln(TDeadCodeFinder.RenderText(Symbols, Store));
    Writeln(Format('Found %d dead-code candidate(s)', [Length(Symbols)]));
  end;
  Result:= if Length(Symbols) > 0 then 0 else 1;
end; // function

{ lint-tree -- the arg-mapping shim. The engine lives in
  DRagLint.Analysis.LintTree so it can be tested without a CLI, and so the three
  things it needs from the outside world -- a store, a parser, a preprocessor --
  are injected rather than reached for. That is not ceremony: the preprocessor in
  particular MUST be the same one the indexer used, and making it a parameter is
  what stops a second call site quietly parsing with a different profile. }
function DoLintTree(const AArgs: TArgs): Integer;
var
  Options: TLintTreeOptions;
  Output : string;
begin
  Options                  := Default(TLintTreeOptions);
  Options.UnitPath         := AArgs.GhostUnit;
  Options.BufferPath       := AArgs.GhostBuffer;
  Options.ProjectPath      := AArgs.ProjectPath;
  Options.DbPath           := AArgs.DbPath;
  Options.BaselinePath     := AArgs.Baseline;
  Options.WriteBaselinePath:= AArgs.WriteBaseline;
  Options.Platform         := AArgs.CheckPlatform;
  Options.Format           := AArgs.Format;
  Options.WithRules        := AArgs.TreeWithRules;
  Options.Compile          := AArgs.TreeCompile;

  { A single --db, taken from --db or the first of a repeated --db. lint-tree
    deliberately does NOT consult several indexes: a dependent found in another
    project's index is not a dependent of THIS project, and the owner ruling of
    2026-08-13 is that a cross-project name match is noise. }
  if (Options.DbPath = '') and (Length(AArgs.DbPaths) > 0) then
    Options.DbPath:= AArgs.DbPaths[0];

  Result:= RunLintTree(
    Options,
    function(const ADbPath: string): ISymbolStore
    var
      Why: string;
    begin
      { nil makes RunLintTree exit 2 naming the path. A missing file, a schema below
        SCHEMA_READ_MIN and a locked DB are one outcome to the caller (150 SC: the
        schema read gate -- a store with nil prepared queries is never handed out). }
      Result:= TSQLiteSymbolStore.OpenReadable(ADbPath, Why);
      if Result = nil then Writeln(ErrOutput, 'lint-tree: ', Why);
    end,
    function(const AExtension: string): IParser
    begin
      Result:= if SameText(AExtension, '.pas') or SameText(AExtension, '.dpr') or SameText(AExtension, '.dpk') then TDelphi13Parser.Create else nil;
    end,
    function(const AUtf8: TBytes; const AFile: string): TBytes
    begin
      { The SAME call the direct lint path makes (Lint.Linter.pas), so the two
        cannot drift into disagreeing about which branches are live. Blanking
        preserves byte length and LF, so symbol line numbers stay valid. }
      Result:= TAstParseCache.ApplyPreprocess(AUtf8, AFile);
    end,
    function(const AUnitPath, AProjectPath, APlatform, AShadowDir: string):
      TArray<TCompilerFinding>
    begin
      { The SAME entry point ghost-check uses, so the two tiers cannot disagree
        about how a shadow is put in front of the real unit. }
      Result:= CompileUnitInContext(AUnitPath, AProjectPath, APlatform,
                                    AShadowDir).Findings;
    end,
    Output);

  if Output <> '' then
  begin
    if Result = 0 then
      Writeln(Output)
    else
      Writeln(ErrOutput, Output);
  end;
end;

// v0.24: count distinct file paths across edit set.
function CountDistinctFiles(const AEdits: TArray<TRenameEdit>): Integer;
var
  Seen: TDictionary<string, Boolean>;
  E   : TRenameEdit                 ;
begin
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for E in AEdits do Seen.AddOrSetValue(E.FilePath, True);
    Result:= Seen.Count;
  finally
    Seen.Free;
  end;
end;

{ Lane 144 item 3: the platform libraries rename's proof reads, read-only and silent on stdout: every --library-db,
  'none' = none, or the one the manifest names. }
function RenameLibraries(const AArgs: TArgs; pWriting: Boolean): TArray<ISymbolStore>;
begin
  { Q17 (owner 2026-11-19): a WRITE reads a library only when --library-db was passed explicitly; the manifest's
    platform library is never consulted implicitly (dry runs keep the manifest default). }
  if pWriting and (Length(AArgs.LibraryDbs) = 0) then
  begin
    Writeln(ErrOutput, 'drag-lint: NOTE: a rename write reads a library only with an explicit --library-db <file>; none given, so the proof uses no library.');
    Exit(nil);
  end;
  Result:= RefactorLibraries(AArgs);
end;

{ --project, or the project a DB at its proper place belongs to: <folder>\_D-RAG\<base>.sqlite is <folder>\<base>.dproj's
  (the IDE's Rename Symbol passes --db only). '' when neither. }
function RenameGateProject(const AArgs: TArgs): string;
begin
  Result:= if AArgs.ProjectFromConfig then '' else AArgs.ProjectPath;
  if (Result = '') and SameText(ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(AArgs.DbPath))), '_D-RAG') then
  begin
    var Sibling:= TPath.Combine(ExtractFilePath(ExcludeTrailingPathDelimiter(ExtractFilePath(AArgs.DbPath))),
      ChangeFileExt(ExtractFileName(AArgs.DbPath), '.dproj'));
    if TFile.Exists(Sibling) then Result:= Sibling;
  end;
end;

{ E-RENAME-MULTIPROJECT: a rename in a unit other projects compile. pQName = '' is routine-local. Only a real write
  reindexes a stale owner (the naming fix's Ruling 12). }
function RenameReach(const AArgs: TArgs; const pProof: TRenameProof; const pQName: string; pWriting: Boolean): TRenameReach;
begin
  var Req:= Default(TRenameOwnersRequest);
  Req.ExeDir        := ExtractFilePath(ParamStr(0));
  Req.Platform      := AArgs.CheckPlatform;
  Req.PrimaryDb     := AArgs.DbPath;
  Req.PrimaryProject:= RenameGateProject(AArgs);
  Req.QName         := pQName;
  Req.NewName       := AArgs.RenameTo;
  Req.Libraries     := if pQName <> '' then RenameLibraries(AArgs, pWriting) else nil;
  Req.Writing       := pWriting;
  if pWriting then
    Req.Reindex:= function(pProject, pDb: string): Boolean
      begin
        Result:= ReindexOwnerProject(pProject, pDb, 'rename', AArgs.LibraryDbs);
      end;
  Result:= RenameAcrossOwners(Req, pProof);
end;

{ rename --apply --json: the document of a written rename. }
function PrintRenameDone(const pProof: TRenameProof; const pTarget: string): Integer;
begin
  var Done: TApplyDone;
  Done.Verb  := 'rename';
  Done.Target:= pTarget;
  Done.Edits := Length(pProof.Edits);
  Done.Files := nil;
  for var Ed in pProof.Edits do Done.Files:= Done.Files + [Ed.FilePath];
  Writeln(Done.ToJson);
  Result:= 0;
end;

{ Lane 144 item 3: the tail every rename path shares. --plan reports and exits 0; a dry run lists the proved edits and
  notes the rest; --apply refuses whatever is not proved, exit 2, and writes only through the compile gate. }
function FinishRename(const AArgs: TArgs; const pProof: TRenameProof; const pQName: string; pApply: Boolean; const pReach: TRenameReach): Integer; // dl:ok too-many-exit-points@e482, cyclomatic-complexity@16cb -- v210 INTLINT: guard-clause style dispatch; each Exit is a distinct early refusal or finished branch, merging them would nest the routine deeper
const
  CRefused = 'ERROR: cannot rename -- ';
  UNDO_LINE = 'Undo: drag-lint undo-change --in ';
begin
  for var N in pReach.Notes do Writeln(ErrOutput, 'drag-lint: note: ' + N);
  { --json alone lists the edits, also for --qname, which writes without --apply; --apply --json writes }
  var Writes:= pApply and (AArgs.Apply or not AArgs.AsJson);
  if AArgs.VerifyEdits and (AArgs.Plan or not Writes) then
    Writeln(ErrOutput, 'drag-lint: note: --verify-edits checks an edit before it is written; this run writes nothing, so nothing was checked.');
  if AArgs.Plan then
  begin
    if AArgs.AsJson then Writeln(RenamePlanJson(pProof, pQName, AArgs.RenameTo))
    else
    begin
      Writeln(TRenameRefactoring.RenderDryRun(pProof.Edits));
      Writeln(RenderRenamePlan(pProof, pQName, AArgs.RenameTo));
    end;
    { INTROFIX: the plan reads the manifest library, a write does not (Q17) -- say what --apply needs so a "proved" plan does not end in [no-library] }
    if (Length(pProof.Refusals) = 0) and (Length(AArgs.LibraryDbs) = 0) and (pQName <> '') then
    begin
      var NeedLine:= 'apply needs: --library-db <file> besides --project <X.dproj>; a write reads a library only when it is passed explicitly, ' +
        'the plan above used the manifest library, and --apply without it refuses [' + CRefuseNoLibrary + ']';
      if AArgs.AsJson then Writeln(ErrOutput, NeedLine) { stdout stays one JSON document }
      else Writeln(NeedLine);
    end;
    if Length(pReach.AlsoProjects) > 0 then
    begin
      var AlsoLine:= 'also: the gate builds ' + string.Join(', ', pReach.AlsoProjects);
      if AArgs.AsJson then Writeln(ErrOutput, AlsoLine) { stdout stays one JSON document }
      else Writeln(AlsoLine);
    end;
    Exit(0);
  end;
  { 2.1 F01: --preview-json -- the very files the gate would get (RenameGateFiles), refused as --apply refuses: a stale
    ref, or any occurrence not proved. Never reaches the write below, whatever --dry-run says. }
  if AArgs.PreviewJson then
  begin
    var P: TRefactorPreview:= TRefactorPreview.Make('rename', pQName, PreviewApplyCmdOfProcess);
    var PStale: string:= TRenameRefactoring.StaleEditReason(pProof.Edits);
    if PStale <> '' then P.Refuse(PREVIEW_REFUSE_STALE_FILE, PStale)
    else if Length(pProof.Refusals) > 0 then
      P.Refuse('rename-not-proved', Format('%d occurrence(s) not proved; first: %s', [Length(pProof.Refusals),
        DRagLint.Refactor.RenameProof.RefusalLine(pProof.Refusals[0])]))
    else
      for var GF: TGateFile in RenameGateFiles(pProof.Edits) do PreviewAddRewrite(P, GF.Path, GF.Bytes);
    Exit(EmitPreview(P));
  end;
  if not Writes then
    for var R in pProof.Refusals do Writeln(ErrOutput, 'drag-lint: note: ' + RefusalLine(R));
  { a ref that moved on disk after indexing is refused, never retargeted }
  var StaleReason: string:= TRenameRefactoring.StaleEditReason(pProof.Edits);
  if StaleReason <> '' then
  begin
    Writeln(CRefused + StaleReason);
    Exit(2);
  end;
  if AArgs.AsJson and not Writes then
  begin
    var Arr: TJSONArray:= TJSONArray.Create;
    try
      for var Ed in pProof.Edits do
      begin
        var O: TJSONObject:= TJSONObject.Create;
        O.AddPair('file', Ed.FilePath);
        O.AddPair('line', TJSONNumber.Create(Ed.Line));
        O.AddPair('col' , TJSONNumber.Create(Ed.Col ));
        O.AddPair('old', Ed.OldName);
        O.AddPair('new', Ed.NewName);
        Arr.AddElement(O);
      end;
      Writeln(Arr.ToJson);
    finally
      Arr.Free;
    end;
    Exit(0);
  end;
  if not pApply then
  begin
    Writeln(TRenameRefactoring.RenderDryRun(pProof.Edits));
    Writeln(Format('Dry run: %d edit(s) across %d file(s). Pass --apply --project <X.dproj> to write.', [Length(pProof.Edits), CountDistinctFiles(pProof.Edits)]));
    Exit(0);
  end;
  if Length(pProof.Refusals) > 0 then
  begin
    for var R in pProof.Refusals do Writeln(CRefused + RefusalLine(R));
    Writeln(Format('Nothing written: %d occurrence(s) not proved. --plan lists them.', [Length(pProof.Refusals)]));
    Exit(2);
  end;
  if AArgs.NoCompile then
  begin
    Writeln(CRefused + 'refused [' + CRefuseNoCompile + ']: --no-compile is for --plan and a dry run; every write passes the compile gate');
    Exit(2);
  end;
  var GateProject:= RenameGateProject(AArgs);
  var Ungated: Boolean:= RenameUngatedSeam(pProof.Edits);
  if (GateProject = '') and not Ungated then
  begin
    Writeln(CRefused + 'refused [' + CRefuseNoProject + ']: rename --apply writes through the compile gate: pass --project <X.dproj>');
    Exit(2);
  end;
  if AArgs.VerifyEdits then
  begin
    { 1.70 LSPV-2: DelphiLSP sees the new texts before the gate builds them, seconds instead of two builds }
    var Planned: TPlannedWrite:= Default(TPlannedWrite);
    Planned.Project:= GateProject;
    Planned.DbPath:= AArgs.DbPath;
    Planned.Files:= RenameGateFiles(pProof.Edits);
    Planned.Names:= [pProof.Edits[0].OldName, AArgs.RenameTo];
    Planned.AlsoProjects:= pReach.AlsoProjects;
    var Check: TWriteCheck:= CheckBeforeWrite(AArgs, Planned);
    if Check.ExitCode <> 0 then
    begin
      Writeln(CRefused + 'refused [verify-edits]: ' + Check.Refusal);
      Exit(Check.ExitCode);
    end;
  end;
  if Ungated then
  begin
    var Files: TArray<string>:= nil;
    for var Ed in pProof.Edits do Files:= Files + [Ed.FilePath];
    var Before: TArray<TDfmwOutput>:= FilesBefore(Files);
    var Touched: Integer:= TRenameRefactoring.Apply(pProof.Edits, not AArgs.NoBackup);
    KeepForUndo(Before);
    if AArgs.AsJson then Exit(PrintRenameDone(pProof, pQName));
    Writeln(Format('Applied: %d edit(s), %d file(s).', [Length(pProof.Edits), Touched]));
    Writeln(UNDO_LINE + '"' + pProof.Edits[0].FilePath + '"');
    Exit(0);
  end;
  var Opts:= Default(TRenameGateOptions);
  Opts.Project         := GateProject;
  Opts.Platform        := AArgs.CheckPlatform;
  Opts.RsVars          := AArgs.CycleRsVars;
  Opts.BuildTimeoutSecs:= StrToIntDef(AArgs.CycleBuildTimeout, 0);
  Opts.NoBackup        := AArgs.NoBackup;
  Opts.AlsoProjects    := pReach.AlsoProjects;
  var Gate:= ApplyRenameGated(pProof.Edits, Opts);
  for var GateLine in GateMessageReport(Gate) do Writeln(ErrOutput, GateLine); { P16: what the two builds said, as lint --fix prints it }
  if not Gate.Applied then
  begin
    Writeln(CRefused + 'refused [' + Gate.Refusal + ']: ' + Gate.Detail);
    Exit(if Gate.RollbackFailed then 2 else 1);
  end;
  if AArgs.AsJson then Exit(PrintRenameDone(pProof, pQName));
  if Length(pReach.AlsoProjects) > 0 then
    Writeln(Format('Applied: %d edit(s), %d file(s); the compile gate built %d project(s) before and after (%d after-build(s)): %s, %s.',
      [Length(pProof.Edits), CountDistinctFiles(pProof.Edits), Length(pReach.AlsoProjects) + 1, Gate.After.Builds, GateProject, string.Join(', ', pReach.AlsoProjects)]))
  else
    Writeln(Format('Applied: %d edit(s), %d file(s); the compile gate built the project before and after (%d after-build(s)).',
      [Length(pProof.Edits), CountDistinctFiles(pProof.Edits), Gate.After.Builds]));
  for var B in Gate.Tx.Backups do Writeln('  ' + B);
  Writeln(UNDO_LINE + '"' + pProof.Edits[0].FilePath + '"');
  Result:= 0;
end;

// v0.24: drag-lint rename --qname Foo.TBar.Baz --to NewName
//   [--db PATH] [--dry-run] [--no-backup]
// Resolves the symbol, proves every occurrence (RenameProof), then reports, or applies through the compile gate.
/// <summary>2.1 F01B: a plain-text rename refusal: the message on stdout, exit 2 (the usage/refusal code).</summary>
/// <param name="AMessage">The whole line.</param>
/// <returns>2.</returns>
function RenameTextRefusal(const AMessage: string): Integer;
begin
  Writeln(AMessage);
  Result:= 2;
end;

/// <summary>2.1 F01B: a rename refusal that happens before the common tail (reserved word, include-file use, binary .dfm,
/// name conflict): under --preview-json a refused refactor-preview/1 document, else ERROR: cannot rename -- reason.</summary>
/// <param name="AArgs">Parsed CLI args (PreviewJson).</param>
/// <param name="ATarget">The symbol being renamed.</param>
/// <param name="ACode">The refusal code of the preview document.</param>
/// <param name="AReason">One sentence.</param>
/// <returns>2.</returns>
function RenameRefusal(const AArgs: TArgs; const ATarget, ACode, AReason: string): Integer;
begin
  if AArgs.PreviewJson then Exit(EmitRefusedPreview('rename', ATarget, ACode, AReason));
  Result:= RenameTextRefusal('ERROR: cannot rename -- ' + AReason);
end;

function DoRename(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@cd23, cyclomatic-complexity@0f37, cognitive-complexity@b357 -- the rename verb, one Exit per refusal, read top to bottom; splitting it is not for a release branch INT-W2: the rename verb, one Exit per refusal, read top to bottom; splitting it is not for a release branch DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds
var
  Store: ISymbolStore;
  Proof: TRenameProof;
begin
  if VerifyWaitRefused('rename') then Exit(2);
  { v0.69 D2a: --kind symbol|param path (dry-run default, --apply writes, --json edit set).
    Collision notes: --kind parsed into AArgs.Kind; --file parsed into AArgs.InFile.
    Legacy --qname path below is unchanged. }
  if AArgs.Kind <> '' then
  begin
    if SameText(AArgs.Kind, 'param') then
    begin
      if (AArgs.InFile = '') or (AArgs.RefLine <= 0) or (AArgs.RefCol <= 0) or (AArgs.RenameTo = '') then
      begin
        Writeln('ERROR: rename --kind param needs --file --line --col --to');
        Exit   (2                                                          );
      end;
      if TRenameRefactoring.IsReservedWord(AArgs.RenameTo) then
        Exit(if AArgs.PreviewJson then EmitRefusedPreview('rename', AArgs.RenameTo, 'reserved-word', Format('"%s" is a reserved word', [AArgs.RenameTo]))
          else RenameTextRefusal(Format('ERROR: "%s" is a reserved word', [AArgs.RenameTo])));
      if not IsDelphiName(AArgs.RenameTo) then Exit(RenameRefusal(AArgs, AArgs.RenameTo, 'not-a-name', DelphiNameFault(AArgs.RenameTo)));
      var LocalStore: ISymbolStore:= nil;
      if (AArgs.DbPath <> '') and FileExists(AArgs.DbPath) then
      begin
        var LOk: Boolean;
        LocalStore:= OpenReadOnlyStore(AArgs.DbPath, LOk);
        if not LOk then Exit(2);
      end;
      Proof:= ProveLocalRename(LocalStore, AArgs.InFile, AArgs.RefLine, AArgs.RefCol, AArgs.RenameTo, rcEither);
      if not Proof.Found then
      begin
        Writeln('No edits computed: no parameter, local variable or local constant is at that place.');
        Exit(1);
      end;
      { a use under a `with` asks for the members of library classes; a library is opened only then }
      for var Refusal: TRenameRefusal in Proof.Refusals do
        if Refusal.Kind = CRefuseNoLibrary then
        begin
          Proof:= ProveLocalRename(LocalStore, AArgs.InFile, AArgs.RefLine, AArgs.RefCol, AArgs.RenameTo, rcEither, RenameLibraries(AArgs, AArgs.Apply and not AArgs.Plan));
          Break;
        end;
      var LReach:= RenameReach(AArgs, Proof, '', AArgs.Apply and not AArgs.Plan);
      Exit(FinishRename(AArgs, LReach.Proof, AArgs.InFile, AArgs.Apply, LReach));
    end
    else if SameText(AArgs.Kind, 'symbol') then
    begin
      var QN: string:= AArgs.QName;
      if QN = '' then QN:= AArgs.Name;
      if QN = '' then
      begin
        Writeln('ERROR: rename --kind symbol needs --name <QualifiedName> --to <New>');
        Exit(2);
      end;
      if AArgs.RenameTo = '' then
      begin
        Writeln('ERROR: --to required');
        Exit(2);
      end;
      if AArgs.DbPath = '' then
      begin
        Writeln('ERROR: --db required for --kind symbol');
        Exit(2);
      end;
      if not FileExists(AArgs.DbPath) then
      begin
        Writeln(Format('Database not found: %s', [AArgs.DbPath])); { a read-only open would die FATAL, exit 3 }
        Exit(2);
      end;
      { READ-ONLY (D24): rename edits source, never the index. }
      var KOk: Boolean;
      var KStore: ISymbolStore:= OpenReadOnlyStore(AArgs.DbPath, KOk);
      if not KOk then Exit(2);
      var Reason: string:= TRenameRefactoring.ConflictReason(KStore, QN, AArgs.RenameTo);
      if Reason <> '' then Exit(RenameRefusal(AArgs, QN, if TRenameRefactoring.IsReservedWord(AArgs.RenameTo) then 'reserved-word' else 'name-conflict', Reason));
      { stopgap until 1.22 emits include refs: refuse instead of a partial rename }
      Reason:= TRenameRefactoring.IncludeUseReason(KStore, QN);
      if Reason <> '' then Exit(RenameRefusal(AArgs, QN, 'include-file-use', Reason));
      { rename spec 2.2: event bindings are rewritten in TEXT .dfm only }
      Reason:= TRenameRefactoring.BinaryDfmReason(KStore, QN);
      if Reason <> '' then Exit(RenameRefusal(AArgs, QN, 'binary-dfm', Reason));
      { a ref that moved on disk after indexing is refused, never retargeted }
      Reason:= TRenameRefactoring.StaleEditReason(TRenameRefactoring.Build(KStore, QN, AArgs.RenameTo));
      if (Reason <> '') and AArgs.PreviewJson then Exit(EmitRefusedPreview('rename', QN, PREVIEW_REFUSE_STALE_FILE, Reason)); { 2.1 F01 }
      if Reason <> '' then
      begin
        Writeln('ERROR: cannot rename -- ' + Reason);
        Exit(2);
      end;
      Proof:= ProveRename(KStore, RenameLibraries(AArgs, AArgs.Apply and not AArgs.Plan), QN, AArgs.RenameTo);
      if not Proof.Found or ((Length(Proof.Edits) = 0) and (Length(Proof.Refusals) = 0)) then
      begin
        Writeln('No edits computed.');
        Exit(1);
      end;
      var KReach:= RenameReach(AArgs, Proof, QN, AArgs.Apply and not AArgs.Plan);
      Exit(FinishRename(AArgs, KReach.Proof, QN, AArgs.Apply, KReach));
    end // if
    else if SameText(AArgs.Kind, 'unit') then
      Exit(DoRenameUnit(AArgs, RenameGateProject(AArgs), RenameLibraries(AArgs, AArgs.Apply and not AArgs.Plan)))
    else
    begin
      Writeln('ERROR: --kind must be symbol, param or unit');
      Exit(2);
    end;
  end; // if
  { ----- legacy --qname path below (unchanged) ----- }

  if (AArgs.QName = '') or (AArgs.RenameTo = '') then
  begin
    Writeln('Usage: drag-lint rename --qname Foo.TBar.Baz --to NewName ' + '[--db PATH] [--dry-run] [--no-backup]');
    Exit(2);
  end;
  { Exit 2, the usage/environment code every other verb's missing-DB check
    returns -- including this verb's own --kind symbol path above. This one said
    1 ("findings/failure"), so a script could not tell "no database" from a
    rename that ran and failed (TH-4). }
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk); { READ-ONLY (D24): edits source, never the index }
  if not RoOk then Exit(2);
  if not IsDelphiName(AArgs.RenameTo, True) then Exit(RenameRefusal(AArgs, AArgs.QName, 'not-a-name', DelphiNameFault(AArgs.RenameTo, True)));
  { stopgap until 1.22 emits include refs: refuse instead of a partial rename }
  var IncReason: string:= TRenameRefactoring.IncludeUseReason(Store, AArgs.QName);
  if IncReason <> '' then Exit(RenameRefusal(AArgs, AArgs.QName, 'include-file-use', IncReason));
  IncReason:= TRenameRefactoring.BinaryDfmReason(Store, AArgs.QName);
  if IncReason <> '' then Exit(RenameRefusal(AArgs, AArgs.QName, 'binary-dfm', IncReason));
  IncReason:= TRenameRefactoring.StaleEditReason(TRenameRefactoring.Build(Store, AArgs.QName, AArgs.RenameTo));
  if (IncReason <> '') and AArgs.PreviewJson then Exit(EmitRefusedPreview('rename', AArgs.QName, PREVIEW_REFUSE_STALE_FILE, IncReason)); { 2.1 F01 }
  if IncReason <> '' then
  begin
    Writeln('ERROR: cannot rename -- ' + IncReason);
    Exit(2);
  end;
  Proof:= ProveRename(Store, RenameLibraries(AArgs, not AArgs.DryRun and not AArgs.Plan), AArgs.QName, AArgs.RenameTo);
  if not Proof.Found or ((Length(Proof.Edits) = 0) and (Length(Proof.Refusals) = 0)) then
  begin
    Writeln(Format('No edits computed for %s (symbol may not exist)', [AArgs.QName]));
    var Hint: string:= TRenameRefactoring.NotFoundHint(Store, AArgs.QName, AArgs.InFile);
    if Hint <> '' then Writeln(Hint);
    Exit(1);
  end;
  var Reach:= RenameReach(AArgs, Proof, AArgs.QName, not AArgs.DryRun and not AArgs.Plan);
  Result:= FinishRename(AArgs, Reach.Proof, AArgs.QName, not AArgs.DryRun, Reach);
end; // function

{ WHY compile-check RESOLVES ITS OWN DB (2026-09-13).

  The IDE plugin issues `compile-check <project.dproj> --format json` with no
  --db, because every other verb it drives resolves the database from the
  manifest. compile-check did not, so it hit NoDbResolved and exited 2 -- on
  EVERY invocation, for a project whose DB `resolve-dbs --project` resolves
  without complaint. The plugin logged `parsed=False E=0 W=0 H=0`, which is
  indistinguishable from "your project compiles cleanly": auto-compile-on-save
  had been silently dead, and the owner's own broken edit (a property naming a
  getter he had just commented out) was reported by dcc and never shown.

  Resolution is the project's EXACT manifest owner (ResolveProjectDb, the same
  function `resolve-dbs --project` uses), because this verb WRITES: it caches
  compiler findings. It used to go through ResolveReadDbs, whose folder-match
  fallback is documented as READ-path only -- so an editor file inside another
  section's folder cached its findings into that section's DB, and a --project
  run took whatever DB Run had defaulted. Since 1.20.4: an explicit --db, else
  the unique owner of the project (a --project argument, else a .dproj/.dpr/.dpk
  target); otherwise the compile still runs and reports, and nothing is cached. }
function ResolveCompileCheckDb(const AArgs: TArgs; const ATarget: string; out AReasonPrinted: Boolean): string;
var
  Manifest : TIndexManifest;
  Ext      : string        ;
  ProjArg  : string        ;
  ProjDb   : string        ;
  Claimants: TArray<string>;
begin
  Result:= '';
  AReasonPrinted:= False;
  { A HALF-READ CONFIG IS NOT WRITTEN THROUGH (1.20.4 Task 4). The compile
    still runs and reports -- the caller wants dcc's answer -- but nothing is
    cached: the defaults file may be the very thing that supplied --db, and a
    manifest Load had to skip can name the wrong owner. }
  if AArgs.ConfigError <> '' then
  begin
    Writeln(ErrOutput, 'compile-check: the .drag-lint.json defaults could not be parsed (', AArgs.ConfigError, ') -- findings will not be cached.');
    AReasonPrinted:= True;
    Exit;
  end;
  if Length(AArgs.DbPaths) > 0 then Exit(AArgs.DbPath); { an explicit --db always wins }

  Ext:= LowerCase(ExtractFileExt(ATarget));
  ProjArg:= '';
  if (Ext = '.dproj') or (Ext = '.dpr') or (Ext = '.dpk') then ProjArg:= ATarget;
  if AArgs.ProjectPath <> '' then ProjArg:= AArgs.ProjectPath;
  { No target, or an editor file with no project: no owner. A FOLDER match
    would be a guess, and a guess is not written to. }
  if (ATarget = '') or (ProjArg = '') then Exit;

  try
    Manifest:= if AArgs.WorkspaceConfig <> '' then TManifestIO.ParseText(TSourceFile.ReadAllText(AArgs.WorkspaceConfig), ExtractFilePath(TPath.GetFullPath(AArgs.WorkspaceConfig))) else LoadManifestForProject(ExtractFilePath(ParamStr(0)), ProjArg);
  except
    { A manifest that will not load is not a reason to throw away a compile that
      already succeeded -- the caller wants dcc's answer, not ours. }
    on E: Exception do
    begin
      Writeln(ErrOutput, Format('compile-check: could not load the manifest (%s: %s) -- findings will not be cached.', [E.ClassName, E.Message]));
      AReasonPrinted:= True;
      Exit('');
    end;
  end;
  if Manifest.LoadError <> '' then
  begin
    Writeln(ErrOutput, 'compile-check: the manifest could not be parsed (', Manifest.LoadError, ') -- findings will not be cached.');
    AReasonPrinted:= True;
    Exit;
  end;

  { The project DB is the one that owns compiler findings for this target. A
    project section never names a library DB, so none can come back here. }
  { 1.20.4 #4b-3: an unregistered project (pdmNone) caches into its OWN documented default
    <project dir>\_D-RAG\<base>.sqlite when that file exists (the plugin passes no --db). The
    file is never created here: a missing default stays "nothing to cache into". }
  case ResolveOwnProjectDb(Manifest, ProjArg, ProjDb, Claimants) of
    pdmUnique, pdmNone: if (ProjDb <> '') and TFile.Exists(ProjDb) then Result:= ProjDb;
    pdmAmbiguous      : ReportAmbiguousProject('compile-check', ProjArg, Claimants);
  end;
end;

function DoCompileCheck(const AArgs: TArgs): Integer;
var
  Target   : string             ;
  FullTarget: string            ;
  DbPath   : string             ;
  Store    : ISymbolStore       ;
  Res      : TCompileCheckResult;
  ErrCount : Integer            ;
  WarnCount: Integer            ;
  HintCount: Integer            ;
  F        : TCompilerFinding   ;
  Fmt      : string             ;
  Sb       : TStringBuilder     ;
  FilePath : string             ;
begin
  if not ExplicitDbsExist(AArgs, 'compile-check') then Exit(2);
  { 2.3 ISOGUARD2: compile-check records findings in the db; a config-chosen one is not written by a stray engine. }
  if AArgs.DbFromConfig and StrayEngineConfigWriteRefused('compile-check', 'db', AArgs.DbConfigFile) then Exit(2);
  Target:= AArgs.Target;
  if Target = '' then Target:= AArgs.QName; // fallback: --qname used as target
  if Target = '' then
  begin
    Writeln('Usage: drag-lint compile-check <target.dproj or target.pas> ' + '[--db PATH] [--format json|text]');
    Exit(2);
  end;

  Writeln('Compiling: ', Target);
  { bl139: dcc64 handed a RELATIVE target with a dir part ('proj\uGreet.pas')
    reports 'proj\proj\uGreet.pas' -- it prefixes the target's dir onto the path as
    given. Handed the absolute target it reports CWD-relative paths, which
    NormalizeFindings resolves. So the compiler always gets the full path. }
  FullTarget:= StringReplace(Target, '/', '\', [rfReplaceAll]);
  try FullTarget:= TPath.GetFullPath(FullTarget); except { keep as given } end;
  Res:= TCompileChecker.Run(FullTarget);
  { v0.47: absolutize relative paths + drop msbuild's duplicate lines.
    Normalize '/' -> '\' first so ExtractFilePath yields the real project dir for
    a forward-slash target (else bare project findings absolutize to CWD). }
  Res.Findings:= NormalizeFindings(Res.Findings, ExtractFilePath(FullTarget));

  ErrCount:= 0;
  WarnCount:= 0;
  HintCount:= 0;
  for F in Res.Findings do
  begin
    if SameText(F.Severity, 'Error') then Inc(ErrCount)
    else if SameText(F.Severity, 'Warning') then Inc(WarnCount)
    else if SameText(F.Severity, 'Hint') then Inc(HintCount);
  end;

  { THE DB IS A CACHE HERE, NOT THE PRODUCT -- so its absence is a warning, not
    an exit. The old code ran the whole compile and then threw the findings away
    with Exit(2) because a store to RECORD them in had not resolved. The caller
    asked what dcc says; it can be told that whether or not we can cache it.
    Failing here is fail-open in the worst way: the plugin read the empty output
    as zero errors. }
  var NoCacheReasonPrinted: Boolean;
  DbPath:= ResolveCompileCheckDb(AArgs, Target, NoCacheReasonPrinted);
  { The generic line suggests --db, which cannot help when the reason was a
    config that did not parse -- so it is printed only when no reason was. }
  if DbPath = '' then
  begin
    if not NoCacheReasonPrinted then
      Writeln(ErrOutput, 'compile-check: no database resolved for this target -- reporting findings without caching them. Pass --db to cache, or check "drag-lint resolve-dbs".');
  end
  else if TFile.Exists(DbPath) and not ForeignDbWriteRefused('compile-check', DbPath) then { 2.4 ISOWRITEIDX: refused = findings reported, not cached }
  begin
    Store:= TSQLiteSymbolStore.Create(DbPath);
    Store.Migrate;
    { 1.70 HINTS: replaces the stored rows of the units this compile covered (see InsertFindings). }
    TCompileChecker.InsertFindings(Store, Res.Findings, FullTarget);
  end;

  Fmt:= LowerCase(AArgs.Format);

  if Fmt = 'json' then
  begin
    Sb:= TStringBuilder.Create;
    try
      Sb.Append('[');
      var First:= True;
      for F in Res.Findings do
      begin
        if not First then Sb.Append(',');
        First:= False;
        FilePath:= F.RawPath;
        Sb.Append(Format(
            '{"file":"%s","line":%d,"col":%d,' + '"severity":"%s","code":"%s","message":"%s"}',
            [DRagLint.Core.Model.JsonEscape(FilePath), F.LineNo, F.ColNo, DRagLint.Core.Model.JsonEscape(F.Severity), DRagLint.Core.Model.JsonEscape(F.Code), DRagLint.Core.Model.JsonEscape(F.Message)]));
      end;
      Sb.Append(']');
      Writeln(Sb.ToString);
    finally
      Sb.Free;
    end; // try
  end // if
  else
  begin
    for F in Res.Findings do Writeln(Format('%s(%d,%d): %s %s: %s', [F.RawPath, F.LineNo, F.ColNo, F.Severity, F.Code, F.Message]));
    Writeln(Format('Findings: %d errors, %d warnings, %d hints', [ErrCount, WarnCount, HintCount]));
  end;

  Result:= if ErrCount > 0 then 1 else 0;
end; // function

// fresh compiler findings: drag-lint refresh-findings --project <X.dproj|.dpr>
// [--db <db>] [--platform win32|win64] [--full] [--json]
//
// Recompiles only what is STALE (files.mtime_unix newer than
// files.last_compiled_unix) and refreshes compiler_findings for exactly the
// files the compile actually covered, so compiler_findings never drifts stale
// after an edit and never requires a whole-project rescan on every call.
//
// Algorithm (see docs/superpowers/plans/2026-07-14-fresh-compiler-findings.md
// Task 4 brief for the full spec this mirrors 1:1):
//   1. Require --project; the DB is --db, else the project's own (write rule).
//   2. Open the store, Migrate.
//   3. Stale := GetStaleFileIds. Nothing stale and no --full -> noop, exit 0.
//   4. FullBuild := --full or (>= 2 files stale) -- a full build is not much
//      slower than 2 incremental single-unit compiles and is authoritative.
//   5. Compile (incremental Make, or full Build when FullBuild).
//   6. Covered set: FullBuild -> every indexed .pas/.dpr/.dpk file id;
//      incremental -> the one stale file id + every finding's resolved file id.
//   7. If the compile failed with an Error/Fatal finding, still store the
//      findings (so the error is visible; files without a new one keep their
//      old ones, 2.20) but do NOT stamp last_compiled_unix
//      for the covered files -- leave them stale so the next call retries.
//   8. In one transaction: clear the old findings, insert the fresh ones, and
//      (only on the non-failure path) stamp last_compiled_unix = now.
//   9. Print/emit a summary; exit 1 iff an Error-severity finding survived.
function DoRefreshFindings(const AArgs: TArgs): Integer;
var
  Store    : ISymbolStore ;
  Stale    : TArray<Int64>;
  FullBuild: Boolean      ;
  IsJson   : Boolean      ;
  DbPath   : string       ;
begin
  if AArgs.ProjectPath = '' then
  begin
    Writeln('Usage: drag-lint refresh-findings --project <X.dproj|.dpr> [--db <db>] ' +
      '[--platform win32|win64] [--full] [--json]');
    Exit(2);
  end;
  { This verb WRITES compiler findings, so it takes the write rule
    (ResolveIndexDb): an explicit --db, else the project's exact manifest owner,
    else its own <project dir>\_D-RAG\<base>.sqlite -- never a DB that Run or
    manifest order supplied. Two claimants refuse. }
  DbPath:= if Length(AArgs.DbPaths) > 0 then AArgs.DbPath
           else ResolveProjectWriteDb('refresh-findings', AArgs.ProjectPath, AArgs.ProjectPath);
  { '' only when two sections claim the project or the manifest would not load
    -- ResolveProjectWriteDb has already said which, so say nothing more. }
  if DbPath = '' then Exit(2);
  if not TFile.Exists(DbPath) then
  begin
    Writeln('ERROR: database not found: ', DbPath);
    Writeln('       Build the project index first: drag-lint index --project "', AArgs.ProjectPath, '"');
    Exit(2);
  end;

  { 1.40 IDX-LOCK: the recompile writes findings into the index -- take <db>.indexing.lock. }
  if (Length(AArgs.DbPaths) > 0) and ConfigDbRedirectsWrite('refresh-findings', AArgs, AArgs.ProjectPath) then Exit(2);
  if ForeignDbWriteRefused('refresh-findings', DbPath) then Exit(2); { 2.4 ISOWRITE: isolated copy vs a machine-manifest DB }
  if not AcquireIndexLock(DbPath, {AQuiet=}False, 'refresh-findings') then Exit(2);
  Store:= TSQLiteSymbolStore.Create(DbPath);
  Store.Migrate;

  // Step 3: nothing stale and no forced --full -> noop.
  Stale:= Store.GetStaleFileIds;
  IsJson:= (SameText(AArgs.Format, 'json')) or AArgs.AsJson;
  if (Length(Stale) = 0) and (not AArgs.Full) then
  begin
    if IsJson then
      Writeln('{"mode":"noop","compiled":0,"stale":0,"stamped":0,"findings":0}')
    else
      Writeln('0 stale, up to date');
    Exit(0);
  end;

  // Step 4: >= 2 stale files makes a full build cheaper than N incremental
  // single-unit recompiles, and guarantees every affected unit's hints are
  // re-emitted (DCC skips hints for units it considers already up to date).
  FullBuild:= AArgs.Full or (Length(Stale) >= 2);

  // Steps 5-9: shared compile-and-capture core (also driven by the
  // reconcile-project index/findings coherence phase). Emits the summary here.
  Result:= RefreshProjectFindingsCore(Store, AArgs.ProjectPath, FullBuild, Stale, IsJson, True, AArgs.CheckPlatform);
end; // function

function I64ToFileTime(const AValue: Int64): TFileTime;
begin
  Result.dwLowDateTime:= Cardinal(AValue and $FFFFFFFF);
  Result.dwHighDateTime:= Cardinal((AValue shr 32) and $FFFFFFFF);
end;

const
  GHOST_ORIG_EXT = '.ghost-orig';

{ 2.20: why a ghost-journal cannot be carried out; '' = it can. pUnits = how many units it names. }
function GhostJournalProblem(const pJournal, pUnit, pSaved: string; pUnits: Integer): string;
begin
  Result:= '';
  if pUnits > 1 then
    Result:= 'its journal names more than one unit'
  else if (pUnit = '') or (pSaved = '') then
    Result:= 'its journal cannot be read or was not written to the end'
  { the journal lies beside the saved text: another folder there means that this folder is a copy, or was moved }
  else if not SameFile(TPath.Combine(ExtractFileDir(pSaved), ExtractFileName(pJournal)), pJournal) then
    Result:= 'its journal was written in another folder, ' + ExtractFileDir(pSaved) + ', so this folder is a copy or was moved; nothing is written there'
  else if not TFile.Exists(pUnit) then
    Result:= 'the unit is not there any more (renamed, moved or deleted): ' + pUnit
  else if not TFile.Exists(pSaved) then
    Result:= 'the saved text is missing: ' + pSaved + '; the unit can hold the unsaved text of the interrupted check: ' + pUnit;
end;

{ 2.20: names what stays and what to do with it. On stdout, one line each: the IDE plugin shows the lines that begin with KEPT. }
procedure WriteGhostKept(const pSaved, pJournal, pWhy: string);
begin
  Writeln('ghost-recover: KEPT ', if pSaved = '' then pJournal else pSaved, ' -- NOT restored: ', pWhy, '.',
    if pSaved = '' then '' else ' It is the last saved text from before an interrupted compile check: compare it with the unit and copy it over the unit if you need it.',
    if pJournal = '' then ' Then delete it.' else if pSaved = '' then ' Look at the unit, then delete this journal.' else ' Then delete it and its journal ' + pJournal + '.');
end;

{ 2.20: a file name that is free, so that the unsaved text of an earlier crash is never written over. }
function FreeCrashBuffer(const pFile: string): string;
begin
  Result:= pFile;
  var Number: Integer:= 1;
  while TFile.Exists(Result) do
  begin
    Inc(Number);
    Result:= ChangeFileExt(pFile, Format('.%d%s', [Number, ExtractFileExt(pFile)]));
  end;
end;

{ v0.47: ghost-recover -- on IDE startup, scan a project's hidden _D-RAG folder
  for ghost-check journals left by a crash mid-overlay and put the file back. To
  lose NOTHING without a prompt, the crash-time content (current on disk) is first
  copied to _D-RAG\<unit>.crash-buffer, THEN the saved original is restored.
  Exit 1 when a file could not be restored (2.6 KNOWN26: it was 0 beside "FAILED to recover"); its journal stays,
  so a later run tries again. A SKIP (the file was written since) is a decision, not a failure.
  2.20: a journal that cannot be carried out stays with its saved original, both are named, exit 1. An original is
  deleted only after the unit holds its bytes again. }
function DoGhostRecover(const AArgs: TArgs): Integer;
var
  Root     : string        ;
  DragDir  : string        ;
  J        : string        ;
  UnitPath : string        ;
  OrigBak  : string        ;
  MtimeStr : string        ;
  FtStr    : string        ;
  CrashBuf : string        ;
  Ln       : string        ;
  Journals : TArray<string>;
  Lines    : TArray<string>;
  Recovered: Integer       ;
  Failed   : Integer       ;
  FtVal    : Int64         ;
  OvlFtStr : string        ;
  OvlFtVal : Int64         ;
  CurFT    : TFileTime     ;
  Known    : TStringList   ; { the saved texts that a journal accounts for }
  Units    : Integer       ;
  Kept     : Integer       ;
begin
  Root:= AArgs.Target;
  if Root = '' then Root:= AArgs.Path;
  if Root = '' then Root:= GetCurrentDir;
  if SameText(ExtractFileExt(Root), '.dproj') then Root:= ExtractFilePath(Root);
  DragDir:= TPath.Combine(ExpandFileName(if Root = '' then '.' else Root), DRAG_HOME_DIR);
  Recovered:= 0;
  Failed:= 0;
  Kept:= 0;
  if not TDirectory.Exists(DragDir) then
  begin
    Writeln('ghost-recover: nothing pending.');
    Exit (0 );
  end;
  try
    Journals:= TDirectory.GetFiles(DragDir, '*.ghost-journal');
  except  // dl:ok try-except-swallowed@63e5, bare-except@63e5 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    SetLength(Journals, 0);
  end;
  Known:= TStringList.Create;
  try
    for J in Journals do
    begin
      Units:= 0;
      UnitPath:= '';
      OrigBak:= '';
      MtimeStr:= '';
      FtStr:= '';
      OvlFtStr:= '';
      try
        Lines:= TSourceFile.ReadAllLines(J);
        for Ln in Lines do
          if Ln.StartsWith('unit=') then
          begin
            UnitPath:= Copy(Ln, 6, MaxInt);
            Inc(Units);
          end
        else if Ln.StartsWith('orig=' ) then OrigBak := Copy(Ln, 6, MaxInt)
        else if Ln.StartsWith('mtime=') then MtimeStr:= Copy(Ln, 7, MaxInt)
        else if Ln.StartsWith('ovlft=') then OvlFtStr:= Copy(Ln, 7, MaxInt)
        else if Ln.StartsWith('ft=') then FtStr:= Copy(Ln, 4, MaxInt);
      except end;  // dl:ok try-except-swallowed@3be8, empty-except@3be8 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
      var Why: string:= GhostJournalProblem(J, UnitPath, OrigBak, Units);
      if Why <> '' then
      begin
        { the saved text that lies here; never one of another folder }
        var Here: string:= TPath.Combine(DragDir, ExtractFileName(OrigBak));
        if (OrigBak = '') or not TFile.Exists(Here) then Here:= ChangeFileExt(J, GHOST_ORIG_EXT);
        if not TFile.Exists(Here) then Here:= '';
        Known.Add(ExtractFileName(Here));
        WriteGhostKept(Here, J, Why);
        Inc(Kept);
        Continue;
      end;
      Known.Add(ExtractFileName(OrigBak));
      { Same ownership rule as the live restore: only undo an overlay that is still
        OURS. Without this the recovery pass reverted the file to the pre-crash
        original no matter what had happened since -- including a save the user
        made after the crash, which it would silently overwrite. The journal now
        records the timestamp our overlay write left; if the file no longer carries
        it, someone else wrote the file and the journal is not ours to act on. }
      if (UnitPath <> '') and TFile.Exists(UnitPath) and (OvlFtStr <> '')
         and TryStrToInt64(OvlFtStr, OvlFtVal) then
      begin
        if (not ReadFileWriteTime(UnitPath, CurFT)) or (FileTimeToI64(CurFT) <> OvlFtVal) then
        begin
          Writeln('ghost-recover: SKIP ', UnitPath,
            ' -- written since the overlay (timestamp differs); refusing to revert it.');
          Writeln('               Original from before the overlay kept at ', OrigBak, '.');
          Continue;
        end;
      end;
      try
        { keep the crash-time content so nothing is ever lost }
        CrashBuf:= FreeCrashBuffer(TPath.Combine(DragDir, ExtractFileName(UnitPath) + '.crash-buffer'));
        try
          TFile.Copy(UnitPath, CrashBuf);
        except
          on Ex: Exception do
          begin
            Writeln(ErrOutput, 'ghost-recover: WARNING: could not keep the crash-time content of ', UnitPath, ' at ', CrashBuf, ' (', Ex.Message, '); NOT restoring the original so nothing is lost.');
            Inc(Failed);
            Continue;
          end;
        end;
        { restore the saved original + mtime (prefer the exact FILETIME) }
        TFile.Copy(OrigBak, UnitPath, True);
        if not SameBytes(TSourceFile.ReadAllBytes(UnitPath), TSourceFile.ReadAllBytes(OrigBak)) then
          raise EInOutError.Create('the unit does not hold the saved text');
        if (FtStr <> '') and TryStrToInt64(FtStr, FtVal) then
        begin
          if (not SetFileWriteTime(UnitPath, I64ToFileTime(FtVal))) and (MtimeStr <> '') then try TFile.SetLastWriteTime(UnitPath, TDateTime(StrToFloat(MtimeStr, TFormatSettings.Invariant))); except end;  // dl:ok try-except-swallowed@b0d9, empty-except@b0d9 -- SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
        end
        else if MtimeStr <> '' then
        try TFile.SetLastWriteTime(UnitPath, TDateTime(StrToFloat(MtimeStr, TFormatSettings.Invariant))); except end;  // dl:ok empty-except@1530, try-except-swallowed@1530 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        try TFile.Delete(OrigBak); except end;  // dl:ok empty-except@5d18, try-except-swallowed@5d18 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        try TFile.Delete(J); except end;  // dl:ok empty-except@e57f, try-except-swallowed@e57f -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
        Inc(Recovered);
        Writeln('Recovered ', UnitPath, ' (crash content kept at ', CrashBuf, ')');
      except  // dl:ok bare-except@c169 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
        Inc(Failed);
        Writeln('FAILED to recover ', UnitPath, ' -- the original is kept at ', OrigBak);
      end; // try
    end; // for
    for var Lone: string in TDirectory.GetFiles(DragDir, '*' + GHOST_ORIG_EXT) do
      if Known.IndexOf(ExtractFileName(Lone)) < 0 then
      begin
        WriteGhostKept(Lone, '', 'no journal says which unit it belongs to');
        Inc(Kept);
      end;
  finally
    Known.Free;
  end;
  Writeln(Format('ghost-recover: %d file(s) restored.', [Recovered]));
  if Failed > 0 then Writeln(ErrOutput, Format('ERROR: ghost-recover: %d file(s) could NOT be restored; close what holds them and run it again.', [Failed]));
  if Kept > 0 then Writeln(ErrOutput, Format('ERROR: ghost-recover: %d journal(s) or saved text(s) were not carried out; nothing of them was deleted, see KEPT.', [Kept]));
  Result:= if Failed + Kept > 0 then 1 else 0;
end; // function

// v0.27: drag-lint generate-test --qname X [--framework dunitx|dunit] [--db PATH]
// Generates a DUnitX (default) or DUnit test scaffold for the given symbol.
// Exit 2 on usage error, 1 if no stub generated, 0 on success.
function DoGenerateTest(const AArgs: TArgs): Integer;
var
  Store    : ISymbolStore  ;
  Framework: TTestFramework;
  Stub     : string        ;
begin
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint generate-test --qname X [--framework dunitx|dunit] [--db PATH]');
    Exit (2 );
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if (not RoOk) and StaleDbRefusesRun(AArgs, 'generate-test', AArgs.DbPath) then Exit(2);
  Framework:= if SameText(AArgs.TestFramework, 'dunit') then tfDUnit else tfDUnitX;
  Stub:= TTestStubGenerator.Generate(Store, AArgs.QName, Framework);
  if Stub = '' then
  begin
    Writeln(Format('No stub generated for %s', [AArgs.QName]));
    Exit(1);
  end;
  Writeln(Stub);
  Result:= 0;
end; // function

// v0.31: drag-lint check-ast <file> [--db PATH] [--format text|json]
// Runs AST-based diagnostics without requiring dcc.exe.
// Checks: unbalanced begin/end, undeclared identifiers (vs index).
// Exit 0 if no findings, 1 if findings present, 2 on usage error.
function DoCheckAst(const AArgs: TArgs): Integer;
var
  Store   : ISymbolStore        ;
  Findings: TArray<TLintFinding>;
begin
  if RefuseCompileGateWithoutFix(AArgs, 'check-ast') then Exit(2);
  if not ExplicitDbsExist(AArgs, 'check-ast') then Exit(2);
  if AArgs.Target = '' then
  begin
    Writeln('Usage: drag-lint check-ast <file> [--db PATH] [--rule <id>] [--format text|json]');
    Exit(2);
  end;
  if not TFile.Exists(AArgs.Target) then
  begin
    Writeln('ERROR: file not found: ', AArgs.Target);
    Exit(2);
  end;
  if NoDbResolved(AArgs.DbPath, 'check-ast') then Exit(2);
  if TFile.Exists(AArgs.DbPath) then
  begin
    var RoOk: Boolean;
    Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
    if (not RoOk) and StaleDbRefusesRun(AArgs, 'check-ast', AArgs.DbPath) then Exit(2);
  end
  else Store:= nil;
  Findings:= TAstChecker.Check(Store, AArgs.Target);
  { v11 (M1): type-aware rules with exact resolution when a store is present
    (store-bearing path per the M1 plan); heuristic fallback when --db is absent. }
  var TcFid: Int64:= 0;
  if Store <> nil then TcFid:= Store.FindFileIdByPath(AArgs.Target);
  BeginLintMemory;
  try
  Findings:= Findings + TAstChecker.CheckTypeAware           (AArgs.Target, Store, TcFid);
  Findings:= Findings + TAstChecker.CheckVirtualInConstructor(AArgs.Target, Store, TcFid); { v12 (M1) }
  { No library store on this path (check-ast takes one --db), so the ancestry
    bridge is absent and the rule reports FEWER findings here than lint-all
    does. Documented degradation, never a wrong answer. }
  Findings:= Findings + TAstChecker.CheckWithHiding          (AArgs.Target, Store, nil, TcFid);
  Findings:= Findings + DRagLint.Diagnostics.FlowChecks.TFlowChecker.Check(AArgs.Target, Store, TcFid, nil); { M2: flow checks }
  finally
    EndLintMemory;
  end;
  DRagLint.Diagnostics.ParseCache.TAstParseCache.Clear;

  Result:= FinalizeAndOutput(
    AArgs, Findings, nil,
    procedure(ASurv: TArray<TLintFinding>)
    begin
      var Text: TStringBuilder:= TStringBuilder.Create;
      try
        for var FF: TLintFinding in ASurv do
          Text.AppendLine(Format('%s(%d,%d): %s %s: %s', [AArgs.Target, FF.StartLine, FF.StartCol, FF.Severity, FF.RuleId, FF.Message]));
        Text.Append(Format('AST findings: %d', [Length(ASurv)]));
        EmitFindingsDoc(AArgs, Text.ToString);
      finally
        Text.Free;
      end;
    end
  );
end; // function

function DoDumpRefs(const AArgs: TArgs): Integer;
var
  Store : ISymbolStore      ;
  FileId: Int64             ;
  Refs  : TArray<TReference>;
  R     : TReference        ;
  EnclNm: string            ;
begin
  if AArgs.Target = '' then
  begin
    Writeln('Usage: drag-lint dump-refs <file> --db PATH');
    Exit (2 );
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer
  FileId:= Store.FindFileIdByPath(TPath.GetFullPath(AArgs.Target));
  if FileId <= 0 then FileId:= Store.FindFileIdByPath(AArgs.Target);
  if FileId <= 0 then
  begin
    Writeln(Format('File not indexed: %s', [AArgs.Target]));
    Exit(2);
  end;
  Refs:= Store.GetReferencesFromFile(FileId);
  for R in Refs do
  begin
    EnclNm:= if R.EnclosingSymbolId > 0 then Store.GetSymbolById(R.EnclosingSymbolId).Name else '';
    Writeln(Format('%s|%d|%d|%s', [R.NameText, R.StartLine, R.EnclosingSymbolId, EnclNm]));
  end;
  Result:= 0;
end; // function

function DoDumpPpLex(const AArgs: TArgs): Integer;
var
  Src   : string            ;
  Chunks: TArray<TPPChunk>  ;
  C     : TPPChunk          ;
  KindS : string            ;
  Esc   : string            ;
begin
  if AArgs.InFile = '' then
  begin
    Writeln('Usage: drag-lint dump-pp-lex --file PATH');
    Exit(2);
  end;
  if not FileExists(AArgs.InFile) then
  begin
    Writeln(Format('File not found: %s', [AArgs.InFile]));
    Exit(2);
  end;
  Src:= ReadSourceFileText(AArgs.InFile);
  Chunks:= LexDirectives(Src);
  for C in Chunks do
  begin
    KindS:= if C.Kind = ckDirective then 'directive' else 'text';
    // Escape both CR and LF so each chunk stays on one output line. The value
    // field for a directive is its Args; for text it is the raw slice text.
    Esc:= C.Value;
    if C.Kind = ckDirective then Esc:= C.Args;
    Esc:= StringReplace(Esc, #13, '\r', [rfReplaceAll]);
    Esc:= StringReplace(Esc, #10, '\n', [rfReplaceAll]);
    Writeln(Format('%s|%s|%d|%d|%d|%s', [KindS, C.Dir, C.SrcStart, C.SrcEnd, C.Line, Esc]));
  end;
  Result:= 0;
end; // function

function DoDumpParseUses(const AArgs: TArgs): Integer;
var
  P  : IParser;
  Res: TParseResult;
  U  : TUnitUse;
begin
  if AArgs.InFile = '' then
  begin
    Writeln('Usage: drag-lint dump-parse-uses --file PATH');
    Exit(2);
  end;
  if not FileExists(AArgs.InFile) then
  begin
    Writeln(Format('File not found: %s', [AArgs.InFile]));
    Exit(2);
  end;
  P:= TDelphi13Parser.Create;
  Res:= P.Parse(TSourceFile.ReadAllBytes(AArgs.InFile), AArgs.InFile);
  Writeln(Format('implementation_line'#9'%d', [Res.ImplementationLine]));
  for U in Res.UsesEntries do
    Writeln(Format('use'#9'%s'#9'%s'#9'%d', [UnitUseSectionToStr(U.Section), U.UnitName, U.StartLine]));
  Result:= 0;
end; // function

function DoDumpPpEval(const AArgs: TArgs): Integer;
var
  Defines: TDictionary<string, Boolean>;
  Numeric: TDictionary<string, Integer>;
  D      : string ;
  N      : string ;
  EqPos  : Integer;
  Key    : string ;
  ValStr : string ;
  ValInt : Integer;
begin
  Defines:= TDictionary<string, Boolean>.Create;
  Numeric:= TDictionary<string, Integer>.Create;
  try
    for D in AArgs.PpDefines do
      if D <> '' then Defines.AddOrSetValue(D.ToLower, True);
    for N in AArgs.PpNumeric do
    begin
      // Each --numeric token is 'KEY=VALUE'; split on the first '='. A token
      // without '=' or with a non-integer value is skipped (best-effort).
      EqPos:= Pos('=', N);
      if EqPos <= 1 then Continue;
      Key   := Copy(N, 1, EqPos - 1);
      ValStr:= Copy(N, EqPos + 1, Length(N));
      if TryStrToInt(ValStr, ValInt) then Numeric.AddOrSetValue(Key.ToLower, ValInt);
    end;
    if EvalPPExpr(AArgs.PpExpr, Defines, Numeric) then Writeln('true') else Writeln('false');
  finally
    Numeric.Free;
    Defines.Free;
  end;
  Result:= 0;
end; // function

// N-06: lowercase hex MD5 of ABytes (preprocess-file --include-sites digest).
function Md5Hex(const ABytes: TBytes): string;
var
  H: THashMD5;
begin
  H:= THashMD5.Create;
  H.Update(ABytes);
  Result:= LowerCase(H.HashAsString);
end;


function DoPreprocessFile(const AArgs: TArgs): Integer;
var
  InBytes : TBytes           ;
  OutBytes: TBytes           ;
  Options : TPPOptions       ;
  D       : string           ;
  N       : string           ;
  EqPos   : Integer          ;
  ValInt  : Integer          ;
  Pairs   : TList<TPair<string, Integer>>;
  StdOut  : THandle          ;
  Written : DWORD            ;
  Sites   : TArray<TPPIncludeSite>;
  Site    : TPPIncludeSite   ;
begin
  if AArgs.InFile = '' then
  begin
    Writeln('Usage: drag-lint preprocess-file --file PATH [--define SYM]... [--numeric K=V]... [--include-mode off|defines-only] [--no-near-search] [--tolerances] [--include-sites]');
    Exit(2);
  end;
  if not FileExists(AArgs.InFile) then
  begin
    Writeln(Format('File not found: %s', [AArgs.InFile]));
    Exit(2);
  end;

  InBytes:= TSourceFile.ReadAllBytes(AArgs.InFile);

  // Build the define profile: each --define lowercased into Defines; each
  // --numeric 'K=V' (integer V) into NumericDefines (K lowercased on use).
  Options:= Default(TPPOptions); { a local record: every field starts known, not stack garbage }
  for D in AArgs.PpDefines do
    if D <> '' then
    begin
      SetLength(Options.Profile.Defines, Length(Options.Profile.Defines) + 1);
      Options.Profile.Defines[High(Options.Profile.Defines)]:= LowerCase(D);
    end;
  Pairs:= TList<TPair<string, Integer>>.Create;
  try
    for N in AArgs.PpNumeric do
    begin
      EqPos:= Pos('=', N);
      if EqPos <= 1 then Continue;
      if TryStrToInt(Copy(N, EqPos + 1, Length(N)), ValInt) then
        Pairs.Add(TPair<string, Integer>.Create(LowerCase(Copy(N, 1, EqPos - 1)), ValInt));
    end;
    Options.Profile.NumericDefines:= Pairs.ToArray;
  finally
    Pairs.Free;
  end;

  // PP-Task-6: include handling. Default 'off' preserves Task-4/5 behavior; the
  // BaseDir is the source file's directory so a relative {$I} resolves beside it.
  Options.IncludeMode:= if AArgs.PpIncludeMode <> '' then AArgs.PpIncludeMode else 'off';
  Options.BaseDir:= TPath.GetDirectoryName(TPath.GetFullPath(AArgs.InFile));
  // v1.2.1 port change #2: nearest-first include resolution is ON by default
  // (matching the JS oracle's options.nearSearch !== false); --no-near-search
  // restores strict BaseDir-only resolution.
  Options.NearSearch:= not AArgs.PpNoNearSearch;
  // v1.2.1 port change #5: the dcc-tolerance pass is OPT-IN (--tolerances),
  // matching the JS default. Explicit assignment -- Options is a local record,
  // so an unset Boolean would be stack garbage, not False.
  Options.Tolerances:= AArgs.PpTolerances;

  if AArgs.PpIncludeSites then
  begin
    // N-06: one TSV line per active, resolved include site -- site, depth, line,
    // col, resolved byte count, MD5 of the resolved bytes, absolute path.
    Preprocess(InBytes, Options, Sites); // only the sites are printed
    for Site in Sites do
      Writeln(Format('site'#9'%d'#9'%d'#9'%d'#9'%d'#9'%s'#9'%s',
        [Site.Depth, Site.HostLine, Site.HostCol, Length(Site.Resolved),
         Md5Hex(Site.Resolved), Site.Path]));
    Exit(0);
  end;

  OutBytes:= Preprocess(InBytes, Options);

  // Write the resolved bytes VERBATIM to the raw stdout handle so no newline
  // translation / encoding change touches them (Writeln would corrupt the
  // byte-exact compare against the oracle).
  StdOut:= GetStdHandle(STD_OUTPUT_HANDLE);
  if (Length(OutBytes) > 0) and ((not WriteFile(StdOut, OutBytes[0], Length(OutBytes), Written, nil)) or (Integer(Written) <> Length(OutBytes))) then Exit(1); { a failed or short write must not report success to the byte-exact oracle compare }
  Result:= 0;
end; // function

/// <summary>Lane INC2: the value and switch lines pp-profile prints after the
/// defines: each effective numeric value as 'name=value' and each switch state as
/// '$x+' / '$x-' (the last pair per name wins), each group sorted.</summary>
/// <param name="AProfile">The resolved profile.</param>
/// <returns>The lines, values first.</returns>
function PpProfileValueLines(const AProfile: TDefineProfile): TArray<string>;
var
  Nums: TDictionary<string, Integer>;
  Sws : TDictionary<string, Boolean>;
  A, B: TArray<string>;
begin
  A:= nil;
  B:= nil;
  Nums:= TDictionary<string, Integer>.Create;
  Sws := TDictionary<string, Boolean>.Create;
  try
    for var N in AProfile.NumericDefines do Nums.AddOrSetValue(LowerCase(N.Key), N.Value);
    for var S in AProfile.Switches do Sws.AddOrSetValue(LowerCase(S.Key), S.Value);
    for var N in Nums do A:= A + [Format('%s=%d', [N.Key, N.Value])];
    for var S in Sws do B:= B + ['$' + S.Key + (if S.Value then '+' else '-')];
  finally
    Sws.Free;
    Nums.Free;
  end;
  TArray.Sort<string>(A);
  TArray.Sort<string>(B);
  Result:= A + B;
end;
function DoPpProfile(const AArgs: TArgs): Integer;
const
  SourceNames: array[TDefineSource] of string = ('builtins', 'dproj', 'delphilsp');
var
  Platform: string        ;
  Config  : string        ;
  Profile : TDefineProfile;
  Defines : TArray<string>;
  Sym     : string        ;
  Build   : TActiveBuild  ;
  Header  : TArray<string>; { the --in lines }
begin
  Header:= nil;
  Platform:= AArgs.CheckPlatform;
  if Platform = '' then Platform:= 'Win64';
  Config:= AArgs.WorkspaceConfig;
  if Config = '' then Config:= 'Release';

  Profile:= BuiltinsProfile(Platform);
  if AArgs.InFile <> '' then
  begin
    { LSP C10: the profile of the file's OWN project's active build. }
    TProjectProfileCache.Configure(AArgs.DbPaths, AArgs.ProjectPath, AArgs.CheckPlatform,
      AArgs.WorkspaceConfig, Profile, True);
    Build:= TProjectProfileCache.BuildForFile(AArgs.InFile);
    Header:= ['dproj=' + (if Build.Dproj = '' then '-' else Build.Dproj),
      'platform=' + Build.Platform,
      'config=' + (if Build.Config = '' then '-' else Build.Config),
      'source=' + SourceNames[Build.Source],
      'digest=' + (if Build.Digest = '' then '-' else Build.Digest)];
    if not AArgs.AsJson then
    begin
      for Sym in Header do Writeln(Sym);
      Writeln('');
    end;
    Profile:= Build.Profile;
  end
  else if AArgs.PpDproj <> '' then
  begin
    { 1.39.1: describe the compiler `index --project` uses for this same .dproj (its
      ProjectVersion through the one table), not the installed one; an explicit
      --target-compiler was already applied and wins. }
    var PvVersion: Integer;
    var PvErr    : string ;
    if (Trim(AArgs.TargetCompiler) = '') and SameText(ExtractFileExt(AArgs.PpDproj), '.dproj')
      and ResolveTargetCompiler(TARGET_COMPILER_AUTO, '', '', AArgs.PpDproj, PvVersion, PvErr) then
      SetTargetCompilerVersion(PvVersion);
    Profile:= ProfileFromDproj(AArgs.PpDproj, Platform, Config);
  end;

  Defines:= Copy(Profile.Defines, 0, Length(Profile.Defines));
  TArray.Sort<string>(Defines);
  Result:= 0;
  if AArgs.AsJson then { 2.8 JSON28 }
  begin
    WritePpProfileJson(Header, Defines, TArray<string>(PpProfileValueLines(Profile)));
    Exit;
  end;
  for Sym in Defines do
    Writeln(Sym);
  { Lane INC2: then the effective values ('name=value', sorted) and switch states
    ('$x+' / '$x-', sorted) -- never mistakable for a define name. }
  for Sym in PpProfileValueLines(Profile) do
    Writeln(Sym);
end; // function

/// <summary>The files of ADbPath whose uses clause names a unit starting with
/// one of APrefixes (lowercased), as 'path  (Unit)' lines, sorted.</summary>
/// <param name="ADbPath">An index; the caller checked it exists.</param>
/// <param name="APrefixes">Lowercased unit-name prefixes.</param>
/// <returns>One entry per (file, unit) pair; empty when none.</returns>
/// <remarks>Reads unit_uses, which the indexer fills under the project's
/// define profile -- so a use inside an IFDEF appears exactly when that define
/// is ON for the indexed config. READ-ONLY open.</remarks>
function UnitsUsingPrefixes(const ADbPath: string; const APrefixes: TArray<string>): TArray<string>;
var
  Conn: TFDConnection;
  Q   : TFDQuery     ;
  Pfx : string       ;
  Seen: TDictionary<string, Byte>;
  Line: string       ;
begin
  Result:= nil;
  Conn:= TFDConnection.Create(nil);
  Q   := TFDQuery.Create(nil);
  Seen:= TDictionary<string, Byte>.Create;
  try
    ConnectReadOnly(Conn, ADbPath);
    Q.Connection:= Conn;
    Q.SQL.Text  := 'SELECT f.path AS path, u.unit_name AS unit_name FROM unit_uses u ' +
                   'JOIN files f ON f.id = u.file_id WHERE lower(u.unit_name) LIKE :p ' +
                   'ORDER BY f.path, u.unit_name';
    for Pfx in APrefixes do
    begin
      Q.Close;
      Q.ParamByName('p').AsWideString:= Pfx + '%';
      Q.Open;
      var FldPath: TField:= Q.FieldByName('path');
      var FldUnit: TField:= Q.FieldByName('unit_name');
      while not Q.Eof do
      begin
        Line:= Format('%s  (%s)', [FldPath.AsString, FldUnit.AsString]);
        if not Seen.ContainsKey(LowerCase(Line)) then
        begin
          Seen.Add(LowerCase(Line), 0);
          Result:= Result + [Line];
        end;
        Q.Next;
      end;
    end;
    TArray.Sort<string>(Result);
  finally
    Seen.Free;
    Q.Free;
    Conn.Free;
  end; // try
end; // function

function DoProjectFacts(const AArgs: TArgs): Integer;
const
  PACKAGES_SHOWN = 8;
var
  Facts : TProjectFacts           ;
  D     : TProjectDefine          ;
  Imp   : TProjectImport          ;
  N     : string                  ;
  P     : TPostProcessor          ;
  Users : TArray<string>          ;
  JRoot : TJSONObject             ;
  JArr  : TJSONArray              ;
  JOne  : TJSONObject             ;
  JUsers: TJSONObject             ;
  S     : string                  ;
begin
  if (AArgs.PpDproj = '') or not FileExists(AArgs.PpDproj) then
  begin
    Writeln(ErrOutput, 'Usage: drag-lint project-facts --dproj <X.dproj> [--platform win32|win64] ' +
      '[--config Release|Debug] [--db <index.sqlite>] [--json]');
    if AArgs.PpDproj <> '' then Writeln(ErrOutput, 'ERROR: not a file: ' + AArgs.PpDproj);
    Exit(2);
  end;
  if (AArgs.DbPath <> '') and not FileExists(AArgs.DbPath) then
  begin
    Writeln(ErrOutput, 'Database not found: ' + AArgs.DbPath);
    Exit(2);
  end;
  Facts:= ReadProjectFacts(ExpandFileName(AArgs.PpDproj), AArgs.CheckPlatform, AArgs.WorkspaceConfig);

  if AArgs.AsJson then
  begin
    JRoot:= TJSONObject.Create;
    try
      JRoot.AddPair('dproj'   , Facts.DprojPath);
      JRoot.AddPair('platform', Facts.Platform);
      JRoot.AddPair('config'  , Facts.Config);
      JRoot.AddPair('cfg'     , Facts.CfgAlias);
      JArr:= TJSONArray.Create;
      for D in Facts.Defines do
      begin
        JOne:= TJSONObject.Create;
        JOne.AddPair('name', D.Name);
        var JSrc: TJSONArray:= TJSONArray.Create;
        for S in D.Sources do JSrc.Add(S);
        JOne.AddPair('sources', JSrc);
        JArr.AddElement(JOne);
      end;
      JRoot.AddPair('defines', JArr);
      JArr:= TJSONArray.Create;
      for Imp in Facts.Imports do
      begin
        JOne:= TJSONObject.Create;
        JOne.AddPair('project'  , Imp.Project);
        JOne.AddPair('condition', Imp.Condition);
        JOne.AddPair('kind'     , Imp.Kind);
        JArr.AddElement(JOne);
      end;
      JRoot.AddPair('imports'   , JArr);
      JRoot.AddPair('exe_output', Facts.ExeOutput);
      JRoot.AddPair('dcu_output', Facts.DcuOutput);
      JArr:= TJSONArray.Create;
      for S in Facts.UsePackages do JArr.Add(S);
      JRoot.AddPair('packages', JArr);
      JArr:= TJSONArray.Create;
      for S in Facts.Notices do JArr.Add(S);
      JRoot.AddPair('notices', JArr);
      if AArgs.DbPath <> '' then
      begin
        JUsers:= TJSONObject.Create;
        for P in ActivePostProcessors(Facts) do
        begin
          JArr:= TJSONArray.Create;
          for S in UnitsUsingPrefixes(AArgs.DbPath, P.UnitPrefixes) do JArr.Add(S);
          JUsers.AddPair(P.Tool, JArr);
        end;
        JRoot.AddPair('referenced_by', JUsers);
      end;
      Writeln(JRoot.ToJSON);
    finally
      JRoot.Free;
    end; // try
    Exit(0);
  end;

  Writeln(Format('project : %s', [Facts.DprojPath]));
  Writeln(Format('build   : %s %s (%s)', [Facts.Platform, Facts.Config, Facts.CfgAlias]));
  Writeln('');
  Writeln(Format('defines ON (%d):', [Length(Facts.Defines)]));
  for D in Facts.Defines do
    Writeln(Format('  %-32s %s', [D.Name, string.Join(', ', D.Sources)]));
  Writeln('');
  Writeln(Format('imports (%d):', [Length(Facts.Imports)]));
  for Imp in Facts.Imports do
  begin
    Writeln(Format('  [%s] %s', [Imp.Kind, Imp.Project]));
    if Imp.Condition <> '' then Writeln('      if ' + Imp.Condition);
  end;
  Writeln('');
  Writeln('exe output : ' + (if Facts.ExeOutput <> '' then Facts.ExeOutput else '(not set)'));
  Writeln('dcu output : ' + (if Facts.DcuOutput <> '' then Facts.DcuOutput else '(not set)'));
  { A real project lists hundreds of runtime packages (DataCopy: 269); the text
    form names the first few and says where the rest are. }
  S:= string.Join(';', Copy(Facts.UsePackages, 0, PACKAGES_SHOWN));
  if Length(Facts.UsePackages) > PACKAGES_SHOWN then
    S:= S + Format(' (+%d more; --json lists all)', [Length(Facts.UsePackages) - PACKAGES_SHOWN]);
  Writeln(Format('packages   : %d%s', [Length(Facts.UsePackages), (if S <> '' then ' -- ' + S else '')]));
  if AArgs.DbPath <> '' then
    for P in ActivePostProcessors(Facts) do
    begin
      Users:= UnitsUsingPrefixes(AArgs.DbPath, P.UnitPrefixes);
      Writeln('');
      Writeln(Format('%s referenced by (%d, from %s):', [P.Tool, Length(Users), ExtractFileName(AArgs.DbPath)]));
      for N in Users do Writeln('  ' + N);
    end;
  Writeln('');
  if Length(Facts.Notices) = 0 then Writeln('notices    : none')
  else
  begin
    Writeln(Format('notices (%d):', [Length(Facts.Notices)]));
    for N in Facts.Notices do Writeln('  ! ' + N);
  end;
  Result:= 0;
end; // function

/// <summary>2.5 AMBIGHINT25: the platform library DB a refusal hint names -- the manifest's, never an explicit --library-db (that may be 'none').</summary>
/// <param name="AArgs">Parsed args; ProjectPath picks the manifest.</param>
/// <returns>The library DB path; '' when none is configured.</returns>
function HintLibraryDb(const AArgs: TArgs): string;
begin
  var NoExplicit: TArgs:= AArgs;
  NoExplicit.LibraryDbs:= nil;
  Result:= ResolveLibraryDb(NoExplicit);
end;

// v0.45 Task 10: resolve-dbs command.
// Prints the consumer DB list that query/lsp/serve would use when invoked with
// the same --platform / --config flags and no explicit --db.
// Output: one absolute path per line, or a JSON array with --json.
// Platform defaults to manifest defaultPlatform when --platform is omitted.
// Exit 0 always (an empty list prints nothing and still exits 0).
// When --config is given, the manifest is loaded directly from that file
// (matching the behaviour of index --all); otherwise TManifestIO.Load
// performs the standard engine-dir/cwd discovery (matching ResolveConsumerDbs).

{ v(2026-08-24): the missing half of "index a new project".

  Opening a brand-new project and asking the IDE to reindex it produced a dead
  end -- "no index section owns this project ... Add a section for this project
  to the manifest". That refusal is CORRECT (rebuilding a neighbouring index
  would clear another project's source), but there was no way to act on it: the
  engine had no manifest writer at all, so the message named a manual JSON edit
  as the only route.

  Reports rather than writes unless --apply is given. Registration edits config
  the whole machine reads, and a dry run that prints the exact section and every
  file it would touch is cheap. }
function DoRegisterProject(const AArgs: TArgs): Integer;
var
  Proj: string;
  Name: string;
  Res : TRegisterResult;
begin
  Proj:= AArgs.Path;
  if Proj = '' then
  begin
    Writeln(ErrOutput, 'usage: drag-lint register-project <file.dproj> [--name <Section>] [--apply] [--json]');
    Exit(2);
  end;

  Name:= AArgs.Name;   { --name <Section>; blank derives it from the project file }
  Res := RegisterProjectSection(ExtractFilePath(ParamStr(0)), Proj, Name, AArgs.Apply);

  if AArgs.AsJson then
  begin
    var O: TJSONObject:= TJSONObject.Create;
    try
      var OutcomeText: string;
      case Res.Outcome of
        roAdded       : if AArgs.Apply then OutcomeText:= 'added' else OutcomeText:= 'would-add';
        roAlreadyOwned: OutcomeText:= 'already-registered';
        roAmbiguous   : OutcomeText:= 'ambiguous';
        roNoManifest  : OutcomeText:= 'no-manifest';
        roManifestUnparsed: OutcomeText:= 'manifest-unparsed';
      else               OutcomeText:= 'failed';
      end;
      O.AddPair('outcome', OutcomeText);
      O.AddPair('section', Res.Section);
      O.AddPair('message', Res.Message);
      var Arr: TJSONArray:= TJSONArray.Create;
      for var W: string in Res.Written do Arr.Add(W);
      O.AddPair('manifests', Arr);
      var Others: TJSONArray:= TJSONArray.Create;
      for var N: string in Res.NotRead do Others.Add(N);
      O.AddPair('notRead', Others);
      var Cl: TJSONArray:= TJSONArray.Create;
      for var C: string in Res.Claimants do Cl.Add(C);
      O.AddPair('claimants', Cl);
      Writeln(JsonDocText(O));
    finally
      O.Free;
    end;
  end
  else
  begin
    case Res.Outcome of
      roAdded:
        begin
          if AArgs.Apply then Writeln('registered section "', Res.Section, '"')
          else Writeln('WOULD register section "', Res.Section, '"  (dry run -- pass --apply to write)');
          for var W: string in Res.Written do Writeln('  manifest: ', W);
          for var N: string in Res.NotRead do
            Writeln('  not read: ', N, '  (beside another copy of drag-lint; left as it is, its projects are not taken over)');
          if (Length(Res.NotRead) > 0) and not AArgs.Apply then
            Writeln('  To take its projects over instead, run "drag-lint manifest migrate --apply" with that copy first.');
          Writeln;
          Writeln(Res.Json);
          if AArgs.Apply then
          begin
            Writeln;
            Writeln('Next: drag-lint index --all --only ', Res.Section);
          end;
        end;
      roAlreadyOwned:
        begin
          Writeln('already registered -- nothing to do.');
          for var C: string in Res.Claimants do Writeln('  section: ', C);
        end;
      roAmbiguous:
        begin
          Writeln(ErrOutput, 'REFUSED: ', Res.Message);
          for var C: string in Res.Claimants do Writeln(ErrOutput, '  section: ', C);
        end;
      roManifestUnparsed:
        ReportManifestRefusal('register-project', Res.Message);
    else
      Writeln(ErrOutput, 'FAILED: ', Res.Message);
    end;
  end;
  { One rule for both forms: a caller that reads only the code must not take a refusal for a registration. }
  Result:= RegisterExitCode(Res.Outcome);
end;

{ C8: the exact command that builds the missing index AMissing. A manifest section whose
  DbPath is AMissing names its own command (IndexSectionCommand); otherwise the project
  form when a project file is known. Never raises: a manifest the plan cannot be read from
  falls through to the generic form. }
function MissingDbBuildCommand(const AManifest: TIndexManifest; const AMissing, AConfigPath, AProjectFile: string): string;
var
  Resolver: DRagLint.Project.Resolver.TProjectResolver;
  Plan    : TIndexPlan;
  PS      : TPlanSection;
begin
  Result:= '';
  try
    Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      Plan:= ResolvePlan(AManifest, nil, Resolver);
    finally
      Resolver.Free;
    end;
    for PS in Plan.Items do
      if SameText(ExpandFileName(PS.DbPath), ExpandFileName(AMissing)) then
        Exit(IndexSectionCommand(PS, AConfigPath));
  except
    on Exception do Result:= '';
  end;
  Result:= if AProjectFile <> '' then Format('drag-lint index --project "%s" --db "%s"', [AProjectFile, AMissing])
    else Format('drag-lint index --all --only <section> (the section whose db is %s)', [AMissing]);
end;

function DoResolveDbsList(const AArgs: TArgs): Integer;
var
  Manifest  : TIndexManifest                            ;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  EngineDir : string                                    ;
  ConfigPath: string                                    ;
  Platform  : string                                    ;
  Paths     : TArray<string>                            ;
  AllPaths  : TArray<string>                            ;
  NotePlan  : TIndexPlan                                ;
  PS        : TPlanSection                              ;
  P         : string                                    ;
  J         : TJSONArray                                ;
begin
  { A NAMED --config THAT IS NOT THERE IS AN ERROR, not an empty answer.

    Checked once, here, because all three branches below (--in, --project, and
    the bare list) load the manifest separately and only two of them would ever
    have noticed. Measured 2026-08-28: `resolve-dbs --platform Win32 --config
    <missing>` printed a BLANK LINE and exited 0 -- the bare branch swallows IO
    errors into an empty list, and the empty list then falls back to AArgs.DbPath
    which is itself ''. So the caller got one empty string that LOOKS like a path.

    Why that is worse than it sounds: CLAUDE.md tells every session to resolve DB
    paths with this command rather than guess them. An empty answer reads as "no
    index covers this" and sends the reader to Grep -- the exact fallback the
    index exists to remove, and the same failure this file already documents for
    the --in branch. A typo in a scripted --config produced it silently.

    Wording and exit code match DoIndexAll and DoSelfTestDbSelect, which both got
    this right; this verb was the odd one out. }
  if (AArgs.WorkspaceConfig <> '') and (not TFile.Exists(AArgs.WorkspaceConfig)) then
  begin
    Writeln(ErrOutput, 'ERROR: config file not found: ', AArgs.WorkspaceConfig);
    Exit(2);
  end;

  // --- --in <file>: what would a READER open, with this project active? ----
  // Mirrors the IDE's read-side resolution (hover / Find Usages / LSP) exactly:
  // same function, DRagLint.Index.Manifest.ResolveReadDbs. --project may be
  // omitted to model "no active project", which is how the fallback behaviour
  // gets asserted. Prints the ordered list, one path per line; exit 0 always,
  // an empty list printing nothing on stdout and a NOTE on stderr.
  if AArgs.InFile <> '' then
  begin
    EngineDir := ExtractFilePath(ParamStr(0));
    ConfigPath:= AArgs.WorkspaceConfig;
    try
      if ConfigPath <> '' then
      begin
        var RContent:= TSourceFile.ReadAllText(ConfigPath);
        var RRootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
        Manifest:= TManifestIO.ParseText(RContent, RRootDir);
      end
      else Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, Format('ERROR: could not load the manifest: %s: %s', [E.ClassName, E.Message]));
        Exit(2);
      end;
    end; // try

    { ONE resolution, shared with `outline --file` and anything else that
      resolves from the file being read. The manifest load stays HERE because
      this verb honours --config and must exit 2 on a bad one; only the
      ordering is shared. Two copies of that ordering is exactly how
      `outline --file X` came to report "no project database resolves here"
      for a file this verb listed three databases for. }
    Paths:= ResolveReadDbsForFileWith(Manifest, AArgs);
    { An empty list must not be SILENT: it reads as "nothing to report" and
      sends the caller to Grep without saying the index was never asked about
      this file (B-20). stdout stays the bare list and exit stays 0 -- scripts
      capture stdout as paths -- so the explanation goes to stderr. }
    if Length(Paths) = 0 then
      Writeln(ErrOutput, Format('NOTE: no index covers %s -- no manifest section includes it or its folder. ' +
        'Add its project with: drag-lint register-project <file.dproj> --apply', [AArgs.InFile]))
    else
    begin
      { X-10: the config names a root that covers the file, but none of the DB
        files it resolved to exist yet -- the index was never built (or was
        deleted). The path is still printed (scripts capture stdout; a later
        index run creates it); the NOTE says why a query on it will find nothing. }
      var AnyBuilt: Boolean:= False;
      for P in Paths do
        if TFile.Exists(P) then AnyBuilt:= True;
      if not AnyBuilt then
        Writeln(ErrOutput, Format('NOTE: the config covers %s but its index is not built: %s does not exist. ' +
          'Build it with: drag-lint index --all --only <section>', [AArgs.InFile, Paths[0]]));
    end;
    { C8: resolve-dbs stays read-only and stdout stays the bare path list (scripts capture it),
      but EVERY path whose file is missing is marked on stderr with the exact command that builds
      it -- not only the all-missing case above. }
    var MissingCmd: string;
    for P in Paths do
    begin
      if TFile.Exists(P) then Continue;
      MissingCmd:= MissingDbBuildCommand(Manifest, P, ConfigPath, AArgs.ProjectPath);
      Writeln(ErrOutput, Format('NOTE: %s (missing) -- not built yet; build it with: %s', [P, MissingCmd]));
    end;
    if AArgs.AsJson then
    begin
      J:= TJSONArray.Create;
      try
        for P in Paths do J.Add(P);
        Writeln(J.ToString);
      finally
        J.Free;
      end;
    end
    else begin for P in Paths do Writeln(P); end;
    Exit(0);
  end; // if

  // --- --project <file>: which ONE section owns this project? --------------
  // Answers a different question from the bare form. The bare form lists every
  // DB a READER would open; this names the single DB a WRITER must target for
  // one project, and REFUSES rather than guessing when the manifest does not
  // say so unambiguously. The IDE's "Rebuild Index" action resolves the same
  // way through the same function (DRagLint.Index.Manifest.ResolveProjectDb),
  // so this verb is also how that resolution is regression-tested headlessly --
  // a design-time BPL cannot be.
  if AArgs.ProjectPath <> '' then
  begin
    EngineDir := ExtractFilePath(ParamStr(0));
    ConfigPath:= AArgs.WorkspaceConfig;
    try
      if ConfigPath <> '' then
      begin
        var PContent:= TSourceFile.ReadAllText(ConfigPath);
        var PRootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
        Manifest:= TManifestIO.ParseText(PContent, PRootDir);
      end
      else Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, Format('ERROR: could not load the manifest: %s: %s', [E.ClassName, E.Message]));
        Exit(2);
      end;
    end; // try

    var PDb       : string        := '';
    var PClaimants: TArray<string>:= nil;
    var RepoLine: string:= LocateFieldRepository(AArgs.ProjectPath, AArgs.RepoPath, ConfigPath); // 1.53 FR-SCHEMA: spec 1.2 order
    if RepoLine = '' then RepoLine:= 'none';
    case ResolveProjectDb(Manifest, AArgs.ProjectPath, PDb, PClaimants) of
      pdmUnique:
        begin
          if not TFile.Exists(PDb) then
            Writeln(ErrOutput, Format('NOTE: %s (missing) -- not built yet; build it with: drag-lint index --project "%s" --db "%s"',
              [PDb, AArgs.ProjectPath, PDb]));          if AArgs.AsJson then
          begin
            var JO: TJSONObject:= TJSONObject.Create;
            try
              JO.AddPair('project', AArgs.ProjectPath);
              JO.AddPair('section', PClaimants[0]     );
              JO.AddPair('db'     , PDb               );
              JO.AddPair('repo'   , RepoLine          ); // 1.53 FR-SCHEMA: the resolved field repository, 'none' when there is none
              Writeln(JO.ToJSON);
            finally
              JO.Free;
            end;
          end
          else
          begin
            Writeln(PDb);
            Writeln(ErrOutput, 'repo: ' + RepoLine); // stdout stays the bare DB path (scripts capture it)
          end;
          Exit(0);
        end;
      pdmAmbiguous:
        begin
          // Do NOT pick one. Under `index --rebuild` a wrong DB is cleared and
          // refilled, so the right one is never written and the wrong one loses
          // everything it had. Naming the claimants IS the fix instruction.
          Writeln(ErrOutput, Format('ERROR: %d manifest sections claim %s -- refusing to guess which index it belongs to.',
                                    [Length(PClaimants), AArgs.ProjectPath]));
          for P in PClaimants do Writeln(ErrOutput, '  section: ' + P);
          Writeln(ErrOutput, 'Fix the manifest so exactly one section includes this project file.');
          WriteResolveRefusal(AArgs, 'ambiguous-project', PClaimants, RepoLine); { 2.8 JSON28 }
          Exit(2);
        end;
      else
        begin
          Writeln(ErrOutput, Format('ERROR: no manifest section includes %s -- there is no index that owns this project.',
                                    [AArgs.ProjectPath]));
          { 2.8: the index may still lie at the place of the layout; it is named, not taken }
          var LayoutDb: string:= ConventionDbOf(AArgs.ProjectPath);
          if TFile.Exists(LayoutDb) then
            Writeln(ErrOutput, Format('NOTE: there is an index at the usual place beside the project: %s -- pass it with --db.', [LayoutDb]))
          else
            Writeln(ErrOutput, Format('NOTE: no index at the usual place beside the project either; build it with: drag-lint index --project "%s" --db "%s"',
              [AArgs.ProjectPath, LayoutDb]));
          WriteResolveRefusal(AArgs, 'project-not-in-manifest', nil, RepoLine); { 2.8 JSON28 }
          Exit(2);
        end;
    end; // case
  end; // if

  // --- Resolve the DB list -------------------------------------------------
  if Length(AArgs.DbPaths) > 0 then
  begin
    // Explicit --db flags: honour without modification (same as ResolveConsumerDbs).
    Paths:= AArgs.DbPaths;
  end
  else
  begin
    EngineDir:= ExtractFilePath(ParamStr(0));
    ConfigPath:= AArgs.WorkspaceConfig; // --config <path>

    try
      if ConfigPath <> '' then
      begin
        var Content:= TSourceFile.ReadAllText(ConfigPath);
        var RootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
        Manifest:= TManifestIO.ParseText(Content, RootDir);
      end
      else Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);

      // Pick platform: CLI --platform > .dproj detection > manifest defaultPlatform.
      if AArgs.CheckPlatform <> '' then Platform:= AArgs.CheckPlatform
      else
      begin
        Platform:= DetectPlatformFromDproj(Manifest, GetCurrentDir);
        if Platform = '' then Platform:= Manifest.Settings.DefaultPlatform;
      end;
      ChooseLibrarySections(Manifest, AArgs, Platform);

      Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
      try
        Paths:= TDbSelect.Resolve(Manifest, Platform, Resolver, True);
        { A section whose DB has never been built is dropped by ARequireExists,
          silently -- which is how a DataCopy section could sit in the manifest
          for a day while every consumer quietly answered from the wrong set of
          DBs (or from none) and nothing said so. Resolve again WITHOUT the
          existence filter and name the difference. }
        AllPaths:= TDbSelect.Resolve(Manifest, Platform, Resolver, False);
        { The same plan TDbSelect walks, kept so a never-built DB can be mapped
          back to the SECTION that builds it (its name and platform). }
        var NoteFilter: TArray<string>:= nil;
        if Platform <> '' then NoteFilter:= [Platform];
        NotePlan:= ResolvePlan(Manifest, NoteFilter, Resolver);
      finally
        Resolver.Free;
      end;
    except
      { Any manifest parse / IO error: empty list, do not crash -- a consumer
        asking "which DBs cover this?" should not die because the manifest is
        malformed. But it must not be SILENT either: an empty list returned for a
        reason is indistinguishable from an empty list that is the truth, and
        this verb is what sessions are told to trust instead of guessing. The
        missing-file case is caught up front now; this catches the rest. }
      on E: Exception do
      begin
        Writeln(ErrOutput, Format('NOTE: no DBs resolved -- the manifest could not be read (%s: %s)',
                                  [E.ClassName, E.Message]));
        Paths   := nil;
        AllPaths:= nil;
        NotePlan:= Default(TIndexPlan);
      end;
    end; // try

    { Advice keyed on the plan ITEM that owns the DB, never on the file name:
      --only takes the section name, and a library item also needs --platform.
      Guessing from the file name advised `--only library-Win64` and `--only Foo`
      (for section P-Foo), both of which exit 2. }
    for P in AllPaths do
    begin
      if TFile.Exists(P) then Continue;
      for PS in NotePlan.Items do
        if SameText(ExpandFileName(PS.DbPath), ExpandFileName(P)) then
        begin
          EmitStatusLine(AArgs, Format(
            'NOTE: %s is configured in the manifest but has never been built -- run: %s',
            [P, IndexSectionCommand(PS, ConfigPath)]));
          Break;
        end;
    end;

    { COND-LIBVER: a library listed under its legacy name (library-Win32.sqlite) because
      the compiler-labelled name (library-Win32-D13.sqlite) is not on disk yet: say so, once. }
    for PS in NotePlan.Items do
      if (PS.DbAliasFor <> '') and TFile.Exists(PS.DbPath) then
        EmitStatusLine(AArgs, Format(
          'NOTE: %s is the legacy name of %s; run: drag-lint migrate-dbs --apply (renames it, no re-parse)',
          [PS.DbPath, PS.DbAliasFor]));

    { Fallback: preserve pre-Task-9 default when no manifest is found -- but only
      when there is actually a path to fall back TO. AArgs.DbPath is '' unless
      --db was given, so the unguarded form turned "nothing resolved" into a list
      of ONE EMPTY STRING, which this verb then printed as a blank line and a
      JSON [""]. A caller reading Result[0] got '' and opened nothing. }
    if (Length(Paths) = 0) and (AArgs.DbPath <> '') then Paths:= [AArgs.DbPath];
  end; // else

  // --- Emit output ---------------------------------------------------------
  if AArgs.AsJson then
  begin
    J:= TJSONArray.Create;
    try
      for P in Paths do J.Add(P);
      Writeln(J.ToString);
    finally
      J.Free;
    end;
  end
  else begin for P in Paths do Writeln(P); end;

  Result:= 0;
end; // function

// selftest dbselect: load the manifest from --config, resolve DB list via
// TDbSelect.Resolve (ARequireExists=False so library paths can be asserted
// without building the library index), and print each resolved DB path on its
// own line.  Platform is taken from --platform (required).
function DoSelfTestDbSelect(const AArgs: TArgs): Integer;
var
  Manifest  : TIndexManifest                            ;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  ConfigPath: string                                    ;
  Platform  : string                                    ;
  Paths     : TArray<string>                            ;
  P         : string                                    ;
begin
  ConfigPath:= AArgs.WorkspaceConfig;
  if ConfigPath = '' then
  begin
    Writeln(ErrOutput, 'selftest dbselect requires --config <path>');
    Exit(2);
  end;
  if not TFile.Exists(ConfigPath) then
  begin
    Writeln(ErrOutput, 'selftest dbselect: config not found: ', ConfigPath);
    Exit(2);
  end;

  Platform:= AArgs.CheckPlatform;
  if Platform = '' then
  begin
    Writeln(ErrOutput, 'selftest dbselect requires --platform <p>');
    Exit(2);
  end;

  var Content:= TSourceFile.ReadAllText(ConfigPath);
  var RootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
  Manifest:= TManifestIO.ParseText(Content, RootDir);

  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    // ARequireExists=False: assert paths even when library DB is not built.
    Paths:= TDbSelect.Resolve(Manifest, Platform, Resolver, False);
  finally
    Resolver.Free;
  end;

  for P in Paths do Writeln(P);
  Result:= 0;
end; // function

/// <summary>selftest manifest-merge: writes a global manifest (currentProjectsIndexing=perGroup,
/// section Proj) and two local .drag-lint.json files to a temp folder, points DRAGLINT_MANIFEST
/// at the global one for the duration, and runs the REAL TManifestIO.Load from each local folder.</summary>
/// <returns>0 and MERGE-OK when: a local file that declares "indexes" yields its own sections only
/// (Extra) and still inherits currentProjectsIndexing; a settings-only local keeps the global
/// sections (Proj) and overrides maxJobs. Otherwise 1 and MERGE-FAIL: detail.</returns>
/// <remarks>The temp folder is deleted and DRAGLINT_MANIFEST restored on every path.</remarks>
function DoSelfTestManifestMerge: Integer;
const
  GlobalJson = '{"settings":{"currentProjectsIndexing":"perGroup","defaultPlatform":"Win32",' + '"sizeGuardMB":1500,"enginePath":"auto","maxJobs":0},' +
  '"indexes":{"outDir":"OUT","exclude":[],"sections":[' + '{"name":"Proj","include":["proj"]}]}}';
  LocalJson = '{"indexes":{"outDir":"LOCAL","sections":[{"name":"Extra","include":["extra"]}]}}';
  SettingsOnlyJson = '{"settings":{"maxJobs":2}}';
  SETTINGS_ONLY_MAX_JOBS = 2;
var
  Tmp        : string        ;
  LocalDir   : string        ;
  PlainDir   : string        ;
  OldExplicit: string        ;
  WithIdx    : TIndexManifest;
  NoIdx      : TIndexManifest;

  function SectionNames(const AManifest: TIndexManifest): string;
  begin
    Result:= '';
    for var Sec in AManifest.Sections do Result:= Result + (if Result = '' then '' else ',') + Sec.Name;
  end;

begin
  Tmp     := TPath.Combine(TPath.GetTempPath, 'drag-lint-selftest-merge-' + IntToStr(GetCurrentProcessId));
  LocalDir:= TPath.Combine(Tmp, 'local');
  PlainDir:= TPath.Combine(Tmp, 'settings-only');
  OldExplicit:= GetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV);
  try
    CreateFolderIfMissing(LocalDir);
    CreateFolderIfMissing(PlainDir);
    TFile.WriteAllText(TPath.Combine(Tmp, 'drag-lint.json'), GlobalJson, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LocalDir, TManifestIO.LOCAL_CONFIG_NAME), LocalJson, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(PlainDir, TManifestIO.LOCAL_CONFIG_NAME), SettingsOnlyJson, TEncoding.ASCII);
    SetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV, PChar(TPath.Combine(Tmp, 'drag-lint.json')));
    WithIdx:= TManifestIO.Load(Tmp, LocalDir);
    NoIdx  := TManifestIO.Load(Tmp, PlainDir);
  finally
    if OldExplicit = '' then SetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV, nil)
    else SetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV, PChar(OldExplicit));
    if TDirectory.Exists(Tmp) then TDirectory.Delete(Tmp, True);
  end;

  Result:= 1;
  if WithIdx.Settings.CurrentProjectsIndexing <> piPerGroup then
    Writeln('MERGE-FAIL: expected piPerGroup but got ', Ord(WithIdx.Settings.CurrentProjectsIndexing))
  else if SectionNames(WithIdx) <> 'Extra' then
    Writeln('MERGE-FAIL: a local "indexes" block must replace the global sections, got sections=', SectionNames(WithIdx))
  else if SectionNames(NoIdx) <> 'Proj' then
    Writeln('MERGE-FAIL: a settings-only local must keep the global sections, got sections=', SectionNames(NoIdx))
  else if NoIdx.Settings.MaxJobs <> SETTINGS_ONLY_MAX_JOBS then
    Writeln('MERGE-FAIL: a settings-only local must override maxJobs, got ', NoIdx.Settings.MaxJobs)
  else
  begin
    Writeln('MERGE-OK (via TManifestIO.Load: local indexes sections=Extra; settings-only local keeps sections=Proj; currentProjectsIndexing inherited)');
    Result:= 0;
  end;
end; // function

// selftest glob: runs all TGlob.Matches / MatchesAny cases.
// Prints GLOB-FAIL: <desc> and exits 1 on first failure; GLOB-OK and 0 on success.
function DoSelfTestGlob: Integer;

  procedure Expect(const ADesc: string; AActual, AExpected: Boolean);
  begin
    if AActual <> AExpected then
    begin
      Writeln('GLOB-FAIL: ', ADesc);
      Halt(1);  // self-test verb: Halt(1) on the first failed check is the contract  // dl:ok halt-in-library@cd8b
    end;
  end;

begin
  // Single wildcard cases
  Expect('* - Copy.pas'    , TGlob.Matches('Foo - Copy.pas', '* - Copy.pas'), True );
  Expect('*_OLD*.pas true' , TGlob.Matches('Unit_OLD.pas'  , '*_OLD*.pas'  ), True );
  Expect('*BACKUP* true'   , TGlob.Matches('BACKUP_ALL'    , '*BACKUP*'    ), True );
  Expect('*_OLD*.pas false', TGlob.Matches('Unit.pas'      , '*_OLD*.pas'  ), False);
  // Double-star cross-directory
  Expect('**/c.pas', TGlob.Matches('a/b/c.pas', '**/c.pas'), True);
  // SQL extensions
  Expect('MS*.SQL true' , TGlob.Matches('MSData.SQL', 'MS*.SQL'), True );
  Expect('MS*.SQL false', TGlob.Matches('Other.SQL' , 'MS*.SQL'), False);
  // MatchesAny
  Expect('MatchesAny hit' , TGlob.MatchesAny('x.tmp', ['*.bak', '*.tmp']), True );
  Expect('MatchesAny miss', TGlob.MatchesAny('x.pas', ['*.bak', '*.tmp']), False);
  Writeln('GLOB-OK');
  Result:= 0;
end; // begin

// selftest ignore: exercises TIgnoreStack against the fixture tree at
// tests/fixtures/manifest/proj/ (pass --dir <path> to override).
// Prints IGNORE-FAIL: <desc> and exits 1 on first failure; IGNORE-OK on success.
function DoSelfTestIgnoreFiles(const AArgs: TArgs): Integer;
var
  ProjDir: string      ;
  SubDir : string      ;
  Stack  : TIgnoreStack;

  procedure Assert(const ADesc: string; AActual, AExpected: Boolean);
  begin
    if AActual <> AExpected then
    begin
      Writeln('IGNORE-FAIL: ', ADesc, ' (expected=', BoolToStr(AExpected, True), ' got=', BoolToStr(AActual, True), ')');
      Halt(1);  // self-test verb: Halt(1) on the first failed check is the contract  // dl:ok halt-in-library@cd8b
    end;
  end;

begin
  ProjDir:= AArgs.Path;
  if ProjDir = '' then
  begin
    Writeln('IGNORE-FAIL: --dir <proj> required');
    Halt (1 );  // self-test verb: Halt(1) on the first failed check is the contract  // dl:ok halt-in-library@cd8b
  end;
  SubDir:= TPath.Combine(ProjDir, 'sub');

  Stack:= TIgnoreStack.Create;
  try
    // --- Layer 1: proj/.hgignore (*.log, build/) ---
    Stack.PushDir(ProjDir);
    Assert('drop.log ignored'    , Stack.IsIgnored('drop.log', False), True );
    Assert('keep.pas not ignored', Stack.IsIgnored('keep.pas', False), False);
    Assert('build dir ignored'   , Stack.IsIgnored('build'   , True ), True );

    // --- Layer 2: proj/sub/.gitignore (*.tmp, !keep.tmp) ---
    Stack.PushDir(SubDir);
    Assert('a.tmp ignored'    , Stack.IsIgnored('a.tmp'   , False), True );
    Assert('keep.tmp included', Stack.IsIgnored('keep.tmp', False), False);
    Assert('b.pas not ignored', Stack.IsIgnored('b.pas'   , False), False);

    Stack.PopDir;
    Stack.PopDir;
  finally
    Stack.Free;
  end; // try

  Writeln('IGNORE-OK');
  Result:= 0;
end; // begin

// selftest closure: resolves the compile closure of --project <dpr/.dproj>,
// applying any --exclude <glob> patterns, and prints one file per line then
// WARN lines. Used by tests to assert the closure file set.
function DoSelfTestClosure(const AArgs: TArgs): Integer;
var
  Resolver    : TClosureResolver                          ;
  LibRoots    : TArray<string>                            ;
  ProjResolver: DRagLint.Project.Resolver.TProjectResolver;
  CR          : TClosureResult                            ;
  F           : string                                    ;
  W           : string                                    ;
begin
  if AArgs.ProjectPath = '' then
  begin
    Writeln('ERROR: selftest closure requires --project <dpr/.dproj>');
    Exit (2 );
  end;
  var Tail: TArray<string>;
  ProjResolver:= ResolveTargetStudio(AArgs.ProjectPath).OpenResolver;
  try
    LibRoots:= ProjResolver.ClosureLibraryRoots;
    Tail:= ProjResolver.ClosureSearchTail(EffectiveIndexPlatform(AArgs.CheckPlatform));
  finally
    ProjResolver.Free;
  end;
  Resolver:= TClosureResolver.Create(LibRoots);
  try
    // PP-Task-10: honour per-config uses-discovery (default ON; --no-preprocess
    // reverts to the all-branch scan). Same profile rule the index verbs use:
    // ProfileFromDproj when the project is a .dproj, else PlatformBuiltins for
    // the platform (default Win64). A .dpr project without a .dproj has the defines of
    // its .cfg / .dof on top of the platform built-ins (2.12).
    var Dproj: string:= '';
    if SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') or (LegacyProjectDefines(AArgs.ProjectPath) <> nil) then Dproj:= AArgs.ProjectPath;
    Resolver.SetPreprocess(not AArgs.NoPreprocess,
      ResolveIndexBuild(Dproj, AArgs.CheckPlatform, AArgs.BuildConfig).Profile);
    CR:= ResolveTargetClosure(Resolver, AArgs.ProjectPath, AArgs.ExcludeGlobs, Tail);
  finally
    Resolver.Free;
  end;
  for F in CR.Files    do Writeln(F);
  for W in CR.Warnings + CR.OptionNotes do Writeln(W);
  Result:= 0;
end; // function

// selftest files: open the DB at --db read-only and print every distinct path
// from the files table, one per line. Used by tests to assert the indexed
// file set after a filtered index run.
function DoSelfTestFiles(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore ;
  FileIds: TArray<Int64>;
  Id     : Int64        ;
  Path   : string       ;
begin
  if NoDbResolved(AArgs.DbPath, 'self-test-files') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  Store:= TSQLiteSymbolStore.CreateReadable(AArgs.DbPath, {AReadOnly=}False);
  FileIds:= Store.GetAllFileIds;
  for Id in FileIds do
  begin
    Path:= Store.GetFilePath(Id);
    if Path <> '' then Writeln(Path);
  end;
  Result:= 0;
end; // function

// selftest drift: call AnalyzeLibraryDrift with roots from --root flags.
// Prints MISSING <root> for each missing root, then DRIFT-OK or DRIFT-MISSING N.
// Exits 0 in all cases (test assertions are done by the caller script).
// B-02: --exclude <glob> (repeatable) is the walk filter's SectionExclude;
// a root it prunes prints EXCLUDED <root> and is not counted as drift.
function DoSelfTestDrift(const AArgs: TArgs): Integer;
var
  Missing : TArray<string>;
  Excluded: TArray<string>;
  M       : string        ;
  WF      : TWalkFilter   ;
begin
  if NoDbResolved(AArgs.DbPath, 'self-test-drift') then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;
  WF:= TWalkFilter.Create;
  WF.SectionExclude:= AArgs.ExcludeGlobs;
  Missing:= AnalyzeLibraryDrift(AArgs.DbPath, AArgs.Roots, WF, Excluded);
  for M in Excluded do Writeln('EXCLUDED ', M);
  for M in Missing do Writeln('MISSING ', M);
  if Length(Missing) = 0 then Writeln('DRIFT-OK')
  else Writeln('DRIFT-MISSING ', Length(Missing));
  Result:= 0;
end;

// selftest coverage --config <path> --root <dir>
// Load the manifest from --config (WorkspaceConfig), build a TProjectResolver,
// call ComputeCoverage for the directory given by --root (Roots[0]), and print
// one line per item: "<leaf> <kind> <detail>". Exits 0 on success.
function DoSelfTestCoverage(const AArgs: TArgs): Integer;
var
  ConfigPath: string                                    ;
  RootDir   : string                                    ;
  Content   : string                                    ;
  Manifest  : TIndexManifest                            ;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  Items     : TArray<TCoverageItem>                     ;
  Item      : TCoverageItem                             ;
  Leaf      : string                                    ;
  Line      : string                                    ;
begin
  ConfigPath:= AArgs.WorkspaceConfig;
  if ConfigPath = '' then
  begin
    Writeln(ErrOutput, 'selftest coverage requires --config <path>');
    Exit(2);
  end;
  if not TFile.Exists(ConfigPath) then
  begin
    Writeln(ErrOutput, 'selftest coverage: config not found: ', ConfigPath);
    Exit(2);
  end;

  if Length(AArgs.Roots) = 0 then
  begin
    Writeln(ErrOutput, 'selftest coverage requires --root <dir>');
    Exit(2);
  end;
  RootDir:= AArgs.Roots[0];

  Content:= TSourceFile.ReadAllText(ConfigPath);
  Manifest:= TManifestIO.ParseText(Content, TPath.GetDirectoryName(TPath.GetFullPath(ConfigPath)));

  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    Items:= ComputeCoverage(Manifest, RootDir, Resolver);
  finally
    Resolver.Free;
  end;

  for Item in Items do
  begin
    Leaf:= TPath.GetFileName(Item.Folder);
    Line:= Leaf + ' ' + CoverageKindStr(Item.Kind);
    if Item.Detail <> '' then Line:= Line + ' ' + Item.Detail;
    Writeln(Line);
  end;
  Result:= 0;
end; // function

// selftest recreate: build a one-file folder-tree section into a temp DB TWICE
// via BuildPlanItem and assert the symbol count is identical (not doubled).
// Regression for the duplicate-symbol bug where re-running index --all into an
// existing DB accumulated rows. PASS requires Count1 = Count2 = Count3 > 0.
//
// THE CONTRACT IT PINS HAS CHANGED, AND THE ASSERTION IS THE REASON THE TEST IS
// STILL HERE. The doubling was originally fixed by DELETING the section .sqlite
// before every build, so "stable across two builds" was true by construction and
// this test could not have failed. BuildPlanItem now gates on the MODE instead:
// build 2 runs in the DEFAULT mode (--recompile) into the DB build 1 left
// behind, which is exactly the append-into-an-existing-DB situation the
// duplicate-symbol bug lived in -- so the assertion is finally load-bearing.
// Build 3 repeats it with ARebuild=True, because the two modes must agree about
// content and only one of them was ever exercised here.
function DoSelfTestRecreate: Integer;
var
  TmpRoot: string      ;
  SrcDir : string      ;
  DbPath : string      ;
  PasFile: string      ;
  Item   : TPlanSection;
  Docs   : TDocConfig  ;
  Store  : ISymbolStore;
  Count1 : Int64       ;
  Count2 : Int64       ;
  Count3 : Int64       ;
begin
  Result:= 0;
  TmpRoot:= TPath.Combine(TPath.GetTempPath, 'draglint_selftest_recreate_' + IntToStr(Int64(GetTickCount)));
  SrcDir:= TPath.Combine(TmpRoot, 'src');
  CreateFolderIfMissing(SrcDir);
  PasFile:= TPath.Combine(SrcDir, 'UFoo.pas');
  TFile.WriteAllText(
    PasFile, 'unit UFoo;'#13#10 + 'interface'#13#10 + 'type'#13#10 + '  TFoo = class'#13#10 + '  public'#13#10 + '    procedure Bar;'#13#10 + '    function Baz: Integer;'#13#10
      + '  end;'#13#10 + 'implementation'#13#10 + 'procedure TFoo.Bar; begin end;'#13#10 + 'function TFoo.Baz: Integer; begin Result := 0; end;'#13#10 + 'end.'#13#10);
  DbPath:= TPath.Combine(TmpRoot, 'sec.sqlite');

  // Minimal folder-tree section with the standard safe filter defaults.
  Item:= Default(TPlanSection);
  Item.Name  := 'selftest';
  Item.Mode  := smFolderTree;
  Item.DbPath:= DbPath;
  Item.Roots:= [SrcDir];
  Item.Platform:= '';
  Item.Filter:= TWalkFilter.Create;

  Docs:= Default(TDocConfig);

  try
    if not BuildPlanItem(Item, Docs) then
    begin
      Writeln('FAIL recreate: first build failed');
      Exit (1 );
    end;
    // Create() only connects; Migrate() prepares the count statements (and is
    // idempotent against the already-built schema).
    Store:= TSQLiteSymbolStore.Create(DbPath);
    Store.Migrate;
    Count1:= Store.CountSymbols;
    Store:= nil; // close before second build deletes the file

    if not BuildPlanItem(Item, Docs) then
    begin
      Writeln('FAIL recreate: second build failed');
      Exit (1 );
    end;
    Store:= TSQLiteSymbolStore.Create(DbPath);
    Store.Migrate;
    Count2:= Store.CountSymbols;
    Store:= nil;

    { Build 3: the OTHER mode, over the same DB. }
    if not BuildPlanItem(Item, Docs, True, False, True { ARebuild }) then
    begin
      Writeln('FAIL recreate: third build failed');
      Exit (1 );
    end;
    Store:= TSQLiteSymbolStore.Create(DbPath);
    Store.Migrate;
    Count3:= Store.CountSymbols;
    Store:= nil;

    Writeln(Format('recreate: build1=%d build2(recompile)=%d build3(rebuild)=%d symbols', [Count1, Count2, Count3]));
    if Count1 = 0 then
    begin
      Writeln('FAIL recreate: no symbols indexed (parser/setup issue)');
      Result:= 1;
    end
    else if Count1 <> Count2 then
    begin
      Writeln(Format('FAIL recreate: symbol count changed on a recompile into the existing DB (%d -> %d)', [Count1, Count2]));
      Result:= 1;
    end
    else if Count2 <> Count3 then
    begin
      Writeln(Format('FAIL recreate: the two modes disagree about content (recompile=%d rebuild=%d)', [Count2, Count3]));
      Result:= 1;
    end
    else Writeln('PASS recreate: stable symbol count across both modes');
  finally
    Store:= nil;
    try TDirectory.Delete(TmpRoot, True); except end;  // dl:ok try-except-swallowed@8cc5, empty-except@8cc5 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort cleanup or timestamp restore of the check's own overlay, journal or temp file; it must not fail the check and a failure only leaves a stale file
  end; // try
end; // function

// selftest unused-locals: CheckUnusedLocals must flag UnusedX + UnusedZ (each
// occurs only at its declaration) and spare UsedY + AlsoUsed (referenced in the
// body) + the parameter. Regression for the H2164 unused-local-var rule.
function DoSelfTestUnusedLocals: Integer;
var
  TmpDir  : string              ;
  PasFile : string              ;
  Findings: TArray<TLintFinding>;
  F       : TLintFinding        ;
  GotX    : Boolean             ;
  GotZ    : Boolean             ;
  FalsePos: Boolean             ;
begin
  Result:= 0;
  TmpDir:= TPath.Combine(TPath.GetTempPath, 'draglint_unusedlocals_' + IntToStr(Int64(GetTickCount)));
  CreateFolderIfMissing(TmpDir);
  PasFile:= TPath.Combine(TmpDir, 'UTest.pas');
  TFile.WriteAllText(PasFile, 'unit UTest;'#13#10 + 'interface'#13#10 + 'implementation'#13#10 + 'procedure Foo(AParam: Integer);'#13#10 + 'var'#13#10 +
    '  UnusedX: Integer;'#13#10 + // unused -> flag
    '  UsedY: Integer;'#13#10 + // used -> spare
    '  UnusedZ, AlsoUsed: Integer;'#13#10 + // UnusedZ flag, AlsoUsed spare
    'begin'#13#10 + '  UsedY := AParam;'#13#10 + '  AlsoUsed := UsedY + 2;'#13#10 + '  if AlsoUsed > 0 then ;'#13#10 + 'end;'#13#10 + 'end.'#13#10);
  try
    Findings:= DRagLint.Diagnostics.AstChecks.TAstChecker.CheckUnusedLocals(PasFile);
    GotX:= False;
    GotZ:= False;
    FalsePos:= False;
    for F in Findings do
    begin
      if F.Message.Contains('UnusedX') then GotX:= True
      else if F.Message.Contains('UnusedZ') then GotZ:= True
      else FalsePos:= True; // any OTHER var flagged = false positive
    end;
    Writeln(Format('unused-locals: findings=%d (want UnusedX + UnusedZ only)', [Length(Findings)]));
    if GotX and GotZ and not FalsePos then Writeln('PASS unused-locals')
    else
    begin
      Writeln(Format('FAIL unused-locals: UnusedX=%s UnusedZ=%s falsePositive=%s', [BoolToStr(GotX, True), BoolToStr(GotZ, True), BoolToStr(FalsePos, True)]));
      Result:= 1;
    end;
  finally
    try TDirectory.Delete(TmpDir, True); except end;  // dl:ok empty-except@9cf6, try-except-swallowed@9cf6 -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
  end; // try
end; // function

// --selftest-fts5: prove FTS5 + trigram tokenizer are compiled in.
function DoSelfTestFts5: Integer;
var
  Conn: TFDConnection;
  Q   : TFDQuery     ;
begin
  Result:= 1;
  Conn:= TFDConnection.Create(nil);
  try
    try
      Conn.DriverName:= 'SQLite';
      Conn.Params.Values['Database']:= ':memory:';
      Conn.Connected:= True;
      Conn.ExecSQL('CREATE VIRTUAL TABLE t USING fts5(x, tokenize=''trigram'')');
      Conn.ExecSQL('INSERT INTO t(rowid, x) VALUES (1, ''Folder not found'')'  );
      Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= Conn;
        Q.Sql.Text:= 'SELECT rowid FROM t WHERE t MATCH ''older'''; // substring
        Q.Open;
        if (not Q.Eof) and (Q.FieldByName('rowid').AsInteger = 1) then
        begin
          Writeln('FTS5+trigram OK');
          Result:= 0;
        end
        else Writeln('FTS5 present but trigram match failed');
      finally
        Q.Free;
      end;
    except
      on E: Exception do Writeln('FTS5 unavailable: ', E.Message);
    end; // try
  finally
    Conn.Free;
  end; // try
end; // function

// --selftest-schema: open --db and print all table/view names from sqlite_master.
function DoSelfTestSchema(const ADbPath: string): Integer;
var
  Conn: TFDConnection;
  Q   : TFDQuery     ;
begin
  Result:= 1;
  Conn:= TFDConnection.Create(nil);
  try
    try
      ConnectReadOnly(Conn, ADbPath); { a reader: never FireDAC's Exclusive/Delete defaults }
      Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= Conn;
        Q.Sql.Text:= 'SELECT name FROM sqlite_master WHERE type IN (''table'',''view'') ORDER BY name';
        Q.Open;
        while not Q.Eof do
        begin
          Write(Q.Fields[0].AsString, ' ');
          Q.Next;
        end;
        Writeln;
        Result:= 0;
      finally
        Q.Free;
      end;
    except
      on E: Exception do Writeln('selftest-schema error: ', E.Message);
    end; // try
  finally
    Conn.Free;
  end; // try
end; // function

// Hidden self-test verb (not in help text): exercises the Task 2 store
// methods (ClearCompilerFindingsForFile / SetFileCompiledAt /
// GetFileCompiledAt / GetStaleFileIds) end-to-end against --db.
// Exit 0 iff every assertion below passes; exit 1 on the first failure.
function DoTestStoreFreshness(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore    ;
  FileIds: TArray<Int64>   ;
  FileId : Int64           ;
  Finding: TCompilerFinding;
begin
  Result:= 1;
  if AArgs.DbPath = '' then
  begin
    Writeln('ERROR: test-store-freshness requires --db');
    Exit(2);
  end;
  if AArgs.DbFromConfig and StrayEngineConfigWriteRefused('test-store-freshness', 'db', AArgs.DbConfigFile) then Exit(2);
  if not TFile.Exists(AArgs.DbPath) then
  begin
    Writeln('ERROR: database not found: ', AArgs.DbPath);
    Exit(2);
  end;

  Store:= TSQLiteSymbolStore.Create(AArgs.DbPath);
  Store.Migrate;

  FileIds:= Store.GetAllFileIds;
  if Length(FileIds) = 0 then
  begin
    Writeln('FAIL: test-store-freshness: no files in the index (expected the ' +
      'fixture Empty.pas file to have been indexed already)');
    Exit(1);
  end;
  FileId:= FileIds[0];

  // SetFileCompiledAt / GetFileCompiledAt round-trip.
  Store.SetFileCompiledAt(FileId, 1000);
  if Store.GetFileCompiledAt(FileId) <> 1000 then
  begin
    Writeln('FAIL: GetFileCompiledAt did not return the value just set (1000)');
    Exit(1);
  end;

  // ClearCompilerFindingsForFile: insert one finding, clear it, verify empty.
  Finding.FileId  := FileId;
  Finding.RawPath := Store.GetFilePath(FileId);
  Finding.Code    := 'H0000';
  Finding.Severity:= 'Hint';
  Finding.LineNo  := 1;
  Finding.ColNo   := 1;
  Finding.Message := 'test-store-freshness probe finding';
  Store.InsertCompilerFinding(Finding);
  Store.ClearCompilerFindingsForFile(FileId);
  if Length(Store.FindCompilerFindingsForFile(FileId)) <> 0 then
  begin
    Writeln('FAIL: ClearCompilerFindingsForFile did not clear the probe finding');
    Exit(1);
  end;

  // GetStaleFileIds: must return without raising (contents not asserted --
  // staleness depends on mtime_unix vs. the timestamp just written above).
  try
    Store.GetStaleFileIds; { the call is the check: it must not raise }
  except
    on E: Exception do
    begin
      Writeln('FAIL: GetStaleFileIds raised: ', E.Message);
      Exit(1);
    end;
  end;

  Writeln('PASS: test-store-freshness');
  Result:= 0;
end;

// selftest harvest --file <path.pas> --line <n>: run DRagLint.Doc.Harvest.
// HarvestScan over ONE declaration line and print its verdict, machine-readably.
//
// AutoDocument Phase 3 Task 6. The probe exists so the boundary scan can be
// asserted BEFORE Task 7 gives it a consumer: without it, the first thing to
// exercise these guards would be the text transformation built on top of them,
// and a guard's failure would surface as wrong prose three tasks later.
//
// Reads the file with the SAME ANSI reader the doc path uses (TFile.
// ReadAllLines(..., TEncoding.ANSI)), so a Latin-1 byte reaches HarvestScan as
// the char the write path would have to emit -- which is what the hrNonAscii
// guard is about.
//
// Prints exactly one status line
//   REASON=<...> LINES=<n> START=<n> END=<n>
// followed by 'RAW: ' + each accumulated source line.
// Exit 0 on success, 2 on a missing/unreadable file or a missing --line.
function DoSelfTestHarvest(const AArgs: TArgs): Integer;
var
  Lines: TArray<string> ;
  Res  : THarvestResult ;
  S    : string         ;
begin
  if AArgs.InFile = '' then
  begin
    Writeln(ErrOutput, 'selftest harvest requires --file <path.pas>');
    Exit(2);
  end;
  if AArgs.RefLine <= 0 then
  begin
    Writeln(ErrOutput, 'selftest harvest requires --line <n> (1-based declaration line)');
    Exit(2);
  end;
  if not TFile.Exists(AArgs.InFile) then
  begin
    Writeln(ErrOutput, 'selftest harvest: file not found: ', AArgs.InFile);
    Exit(2);
  end;
  try
    Lines:= TSourceFile.ReadAllLines(AArgs.InFile, TSourcePage.Machine);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'selftest harvest: cannot read ', AArgs.InFile, ': ', E.Message);
      Exit(2);
    end;
  end;
  Res:= HarvestScan(Lines, AArgs.RefLine);
  Writeln(Format('REASON=%s LINES=%d START=%d END=%d',
    [HarvestReasonToString(Res.Reason), Length(Res.RawLines), Res.StartLine, Res.EndLine]));
  for S in Res.RawLines do Writeln('RAW: ', S);
  Result:= 0;
end; // function

// selftest section-db: asserts ExpandSectionDb derives <projdir>\_D-RAG\<project
// base>.sqlite for a project section with no "db", that TWO projects in ONE folder
// get distinct files (YADF hosts three), that an explicit "db" still wins, and that
// a folder-scan section keeps <OutDir>\<Name>.sqlite.
// Prints SECTIONDB-OK on success or SECTIONDB-FAIL: <detail>.
function DoSelfTestSectionDb: Integer;
var
  M  : TIndexManifest;
  S  : TIndexSection ;
  Got: string        ;
begin
  M        := Default(TIndexManifest);
  M.RootDir:= 'C:\cfg';  // dl:ok hardcoded-absolute-path@cd37 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  M.OutDir := 'C:\out';  // dl:ok hardcoded-absolute-path@6008 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call

  S        := Default(TIndexSection);
  S.Name   := 'YADF';
  S.Include:= ['C:\Projects\YADF\YADF.dproj'];  // dl:ok hardcoded-absolute-path@b955 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  Got      := ExpandSectionDb(M, S);
  if not SameText(Got, 'C:\Projects\YADF\_D-RAG\YADF.sqlite') then  // dl:ok hardcoded-absolute-path@3b93 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
    begin
      Writeln('SECTIONDB-FAIL: derived ', Got);
      Exit(1);
    end;

  S.Name   := 'YADFOT';
  S.Include:= ['C:\Projects\YADF\YADFOT.dproj'];  // dl:ok hardcoded-absolute-path@f905 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  Got      := ExpandSectionDb(M, S);
  if not SameText(Got, 'C:\Projects\YADF\_D-RAG\YADFOT.sqlite') then  // dl:ok hardcoded-absolute-path@e3ec -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
    begin
      Writeln('SECTIONDB-FAIL: same-folder second project got ', Got);
      Exit(1);
    end;

  S.Db:= 'C:\elsewhere\pinned.sqlite';  // dl:ok hardcoded-absolute-path@33b9 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  Got := ExpandSectionDb(M, S);
  if not SameText(Got, 'C:\elsewhere\pinned.sqlite') then  // dl:ok hardcoded-absolute-path@ca9c -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
    begin
      Writeln('SECTIONDB-FAIL: explicit db did not win, got ', Got);
      Exit(1);
    end;

  S        := Default(TIndexSection);
  S.Name   := 'Library';
  S.Include:= ['C:\Projects\SomeFolder'];  // dl:ok hardcoded-absolute-path@d137 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  Got      := ExpandSectionDb(M, S);
  if not SameText(Got, 'C:\out\Library.sqlite') then  // dl:ok hardcoded-absolute-path@8016 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
    begin
      Writeln('SECTIONDB-FAIL: folder section got ', Got);
      Exit(1);
    end;

  { A .dpr and a .dpk anchor a project just as a .dproj does -- DragLint-Tests
    and the Graph packages are configured that way. }
  S        := Default(TIndexSection);
  S.Name   := 'Tests';
  S.Include:= ['C:\Projects\X\tests\Edge.dpr'];  // dl:ok hardcoded-absolute-path@acd1 -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
  Got      := ExpandSectionDb(M, S);
  if not SameText(Got, 'C:\Projects\X\tests\_D-RAG\Edge.sqlite') then  // dl:ok hardcoded-absolute-path@e6ec -- synthetic input to the selftest verb -- names no real location, reaches no filesystem call
    begin
      Writeln('SECTIONDB-FAIL: .dpr anchor got ', Got);
      Exit(1);
    end;

  Writeln('SECTIONDB-OK');
  Result:= 0;
end; // function

// selftest manifest-save-atomic (review round 2, migrate-dbs finding): a
// plain TFile.WriteAllText truncates the target BEFORE writing new content,
// so a save interrupted mid-write (crash/kill/power loss) used to be able to
// leave drag-lint.json empty or truncated -- and migrate-dbs now calls Save
// up to once per section, up to 27 times in one unattended run, against the
// user's real manifest. TManifestIO.Save now writes a sibling temp file and
// swaps it into place with one atomic filesystem operation. Deterministically
// (no timing/racing needed) forces the swap to fail by making the target
// read-only, then asserts the ORIGINAL content survives completely intact --
// proving a failed save can only fail outright, never corrupt the target.
// Prints SAVEATOMIC-OK on success or SAVEATOMIC-FAIL: <detail>.
function DoSelfTestManifestSaveAtomic: Integer;
var
  M     : TIndexManifest;
  Path  : string        ;
  Before  : string        ;
  After   : string        ;
  Raised  : Boolean       ;
  RawBytes: TBytes        ;
begin
  Result:= 1;
  Path:= TPath.Combine(TPath.GetTempPath, 'draglint-selftest-save-atomic-' + TPath.GetGUIDFileName(False) + '.json');

  M         := Default(TIndexManifest);
  M.Settings:= TIndexSettings.Defaults;
  M.Docs    := TDocSettings.Defaults;
  SetLength(M.Sections, 1);
  M.Sections[0]          := Default(TIndexSection);
  M.Sections[0].Name     := 'Sentinel';
  M.Sections[0].UseIgnoreFiles:= True;
  M.Sections[0].SqlOnlyMS     := True;
  TManifestIO.Save(M, Path);
  Before:= TSourceFile.ReadAllText(Path);
  if not Before.Contains('Sentinel') then
    begin
      Writeln('SAVEATOMIC-FAIL: initial save did not persist');
      Exit;
    end;

  { THE FORM OF THE FILE IS PART OF THE CONTRACT, not decoration.
    drag-lint.json is hand-maintained and lives in a git repository, so a
    writer that minifies it or prepends a BOM damages it without losing a
    single key -- which is exactly why it went unnoticed: TFile.ReadAllText
    skips a BOM on the way in, so drag-lint itself sees nothing wrong while
    jq, git diff and the person maintaining the file all do.

    On 2026-08-27 three copies of the write in the IDE plugin's options
    pages used TFile.WriteAllText(Path, Root.ToJSON, TEncoding.UTF8), one of
    them commented as matching Save 'byte-for-byte'. Pressing OK in Tools >
    Options collapsed a 313-line manifest to one 5 KB line. Nothing failed.
    They now share DRagLint.Core.JsonFile.WriteJsonFileAtomic, and these two assertions are
    what stop it drifting back. }
  RawBytes:= TSourceFile.ReadAllBytes(Path);
  if (Length(RawBytes) >= 3) and (RawBytes[0] = $EF) and (RawBytes[1] = $BB) and
     (RawBytes[2] = $BF) then
    begin
      Writeln('SAVEATOMIC-FAIL: manifest was written with a UTF-8 BOM');
      Exit;
    end;
  if not Before.Contains(#10) then
    begin
      Writeln('SAVEATOMIC-FAIL: manifest was minified onto one line');
      Exit;
    end;

  { Force the atomic swap to fail -- deterministically, no timing required:
    Windows refuses to replace/rename onto a read-only destination. }
  TFile.SetAttributes(Path, [TFileAttribute.faReadOnly]);
  try
    M.Sections[0].Name:= 'ChangedButShouldNotLand';
    Raised:= False;
    try
      TManifestIO.Save(M, Path);
    except  // dl:ok bare-except@1ded -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
      Raised:= True;   { expected: the swap must fail, loudly }
    end;
    if not Raised then
      begin
        Writeln('SAVEATOMIC-FAIL: Save did not raise against a read-only target');
        Exit;
      end;
  finally
    TFile.SetAttributes(Path, []);
  end;

  if Length(TDirectory.GetFiles(ExtractFilePath(Path), ExtractFileName(Path) + '.*.tmp')) > 0 then
    begin
      Writeln('SAVEATOMIC-FAIL: leftover .tmp file after a failed save');
      Exit;
    end;

  After:= TSourceFile.ReadAllText(Path);
  if After <> Before then
    begin
      Writeln('SAVEATOMIC-FAIL: original content was altered by a failed save');
      Exit;
    end;
  if After.Contains('ChangedButShouldNotLand') then
    begin
      Writeln('SAVEATOMIC-FAIL: the failed save''s new content leaked into the target');
      Exit;
    end;

  TFile.Delete(Path);
  Writeln('SAVEATOMIC-OK');
  Result:= 0;
end; // function

{ selftest own-roots, T-01 half: "excludeRoots" carves a vendored subfolder out
  of an owned root. Fixture is the sibling folder own-roots-exclude, kept apart
  so run_lint_own_roots' whole-folder index of own-roots does not change.
  Returns '' when every assertion holds, else the FIRST failure's detail. }
function SelfTestOwnRootsExclude(const AFx: string): string;
var
  Ex : string   ;
  Own: TOwnRoots;

  procedure Expect(ACond: Boolean; const ADetail: string);
  begin
    if (Result = '') and not ACond then Result:= ADetail;
  end;

begin
  Result:= '';
  Ex    := TPath.GetFullPath(TPath.Combine(AFx, '..\own-roots-exclude'));

  Own:= TOwnRoots.Load(TPath.Combine(Ex, 'proj'));
  Expect(Own.Error = '', Own.Error);
  Expect(Length(Own.ExcludeRoots) = 1, 'excludeRoots not read');
  Expect(Own.IsOurs(TPath.Combine(Ex, 'proj\Own.pas')), 'excludeRoots dropped an own file');
  Expect(not Own.IsOurs(TPath.Combine(Ex, 'proj\vendor\Lib\Vend.pas')), 'excluded vendor file counted as ours');
  Expect(Own.IsOurs(TPath.Combine(Ex, 'proj\vendorX\Keep.pas')),
    'exclude "vendor" wrongly matched sibling prefix "vendorX"');

  { excludeRoots without ownRoots narrows the DEFAULT root. }
  Own:= TOwnRoots.Load(TPath.Combine(Ex, 'only-exclude'));
  Expect(Own.Error = '', Own.Error);
  Expect(Own.IsOurs(TPath.Combine(Ex, 'only-exclude\A.pas')), 'exclude-only declaration dropped the default root');
  Expect(not Own.IsOurs(TPath.Combine(Ex, 'only-exclude\vendor\V.pas')), 'exclude-only declaration did not exclude');

  { Present but not an array, and excluding every own root, are Errors: both
    would otherwise lint something the author did not intend. }
  Own:= TOwnRoots.Load(TPath.Combine(Ex, 'bad-exclude'));
  Expect(Own.Error <> '', 'non-array "excludeRoots" must set Error');
  Own:= TOwnRoots.Load(TPath.Combine(Ex, 'all-excluded'));
  Expect(Own.Error <> '', 'excludeRoots covering every own root must set Error');
end;

{ Prints OWNROOTS-FAIL: <ADetail> and returns 1, so a failed assertion is one
  statement: Exit(OwnRootsFail(...)). }
function OwnRootsFail(const ADetail: string): Integer;
begin
  Writeln('OWNROOTS-FAIL: ', ADetail);
  Result:= 1;
end;

// selftest own-roots --dir <fixtures\own-roots>: asserts a declared root list is
// read (including a RELATIVE entry), that a file under a declared root is ours,
// that a sibling folder outside them is not, that an UNDECLARED project defaults
// to its own folder, and that a DB inside a _D-RAG resolves back to its project.
// Also covers (review round 1): a sibling folder whose NAME EXTENDS a declared
// root's name is not a prefix match; an explicit "ownRoots": [] is an Error, not
// a default; and malformed (unparseable) JSON defaults exactly like a missing
// file, never an Error. Also T-01: "excludeRoots" (fixture ..\own-roots-exclude).
// Prints OWNROOTS-OK or OWNROOTS-FAIL: <detail>.
function DoSelfTestOwnRoots(const AArgs: TArgs): Integer;
var
  Fx  : string   ;
  Own : TOwnRoots;
begin
  { --dir lands in TArgs.Path, not a field called Dir (see the parser at :980) --
    the same field `selftest ignore --dir` reads. }
  Fx:= AArgs.Path;
  if Fx = '' then
  begin
    Writeln('OWNROOTS-FAIL: pass --dir <fixtures\own-roots>');
    Exit(1);
  end;
  { Normalized ONCE, here, to an absolute path: AnchorDirForDb always calls
    ExpandFileName internally (so its answer is always absolute), so comparing
    it against an un-normalized Fx-relative expected value below would fail
    for a relative --dir even though behaviour is correct -- reported in
    review round 1. Every other assertion in this function is unaffected
    either way, because TOwnRoots.Load/IsOurs already normalize internally. }
  Fx:= TPath.GetFullPath(Fx);

  Own:= TOwnRoots.Load(TPath.Combine(Fx, 'proj'));
  if not Own.Declared then
  begin
    Writeln('OWNROOTS-FAIL: declaration not read');
    Exit(1);
  end;
  if Own.Error <> '' then
  begin
    Writeln('OWNROOTS-FAIL: ', Own.Error);
    Exit(1);
  end;
  if not Own.IsOurs(TPath.Combine(Fx, 'proj\App.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: own file not ours');
      Exit(1);
    end;
  if not Own.IsOurs(TPath.Combine(Fx, 'shared\Shared.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: relative root "..\shared" not honoured');
      Exit(1);
    end;
  if Own.IsOurs(TPath.Combine(Fx, 'vendor\Vendor.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: vendor file counted as ours');
      Exit(1);
    end;
  { Sibling-name prefix collision (review round 1): "proj" must not own
    "projExtra\..." merely because "projExtra" starts with the string "proj". }
  if Own.IsOurs(TPath.Combine(Fx, 'projExtra\Extra.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: sibling name prefix "projExtra" wrongly counted as ours');
      Exit(1);
    end;

  { An undeclared project owns exactly its own folder. }
  Own:= TOwnRoots.Load(TPath.Combine(Fx, 'vendor'));
  if Own.Declared then
  begin
    Writeln('OWNROOTS-FAIL: vendor has no declaration');
    Exit(1);
  end;
  if not Own.IsOurs(TPath.Combine(Fx, 'vendor\Vendor.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: default root must be the project folder');
      Exit(1);
    end;
  if Own.IsOurs(TPath.Combine(Fx, 'proj\App.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: default root leaked to a sibling');
      Exit(1);
    end;

  { No anchor at all: filtering must be OFF, not empty. }
  Own:= TOwnRoots.Load('');
  if not Own.IsOurs(TPath.Combine(Fx, 'vendor\Vendor.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: an anchorless run must not filter');
      Exit(1);
    end;

  { An explicit "ownRoots": [] is a declared-but-unusable Error -- scoping to
    nothing would silently report a clean project (review round 1). }
  Own:= TOwnRoots.Load(TPath.Combine(Fx, 'empty-decl'));
  if Own.Error = '' then
    begin
      Writeln('OWNROOTS-FAIL: empty "ownRoots" must set Error');
      Exit(1);
    end;

  { Malformed (unparseable) JSON is NOT an Error -- it defaults exactly like a
    missing declaration (review round 1). NOTE: ParseJSONValue's default
    RaiseExc=False overload returns nil (no exception) on unparseable text,
    and `nil as TJSONObject` also evaluates to nil without raising -- so this
    path was never the one Finding 1's leak fix touched; see non-object-decl
    below for that. }
  Own:= TOwnRoots.Load(TPath.Combine(Fx, 'malformed-decl'));
  if Own.Declared then
    begin
      Writeln('OWNROOTS-FAIL: malformed JSON must not count as declared');
      Exit(1);
    end;
  if Own.Error <> '' then
    begin
      Writeln('OWNROOTS-FAIL: malformed JSON must default, not error');
      Exit(1);
    end;
  if not Own.IsOurs(TPath.Combine(Fx, 'malformed-decl\Whatever.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: malformed JSON must still default to the anchor folder');
      Exit(1);
    end;

  { Syntactically VALID JSON whose root is not an object ("ownRoots" is
    unreachable, but there is no parse failure either). This is the actual
    path Finding 1's leak fix touches: ParseJSONValue returns a live
    TJSONValue here, and the old `... as TJSONObject` cast raised
    EInvalidCast on it BEFORE completing the assignment, leaking the parsed
    value on every reload (review round 2 -- malformed-decl above does not
    exercise this). Same contract as malformed JSON: default, never error. }
  Own:= TOwnRoots.Load(TPath.Combine(Fx, 'non-object-decl'));
  if Own.Declared then
    begin
      Writeln('OWNROOTS-FAIL: non-object JSON root must not count as declared');
      Exit(1);
    end;
  if Own.Error <> '' then
    begin
      Writeln('OWNROOTS-FAIL: non-object JSON root must default, not error');
      Exit(1);
    end;
  if not Own.IsOurs(TPath.Combine(Fx, 'non-object-decl\Whatever.pas')) then
    begin
      Writeln('OWNROOTS-FAIL: non-object JSON root must still default to the anchor folder');
      Exit(1);
    end;

  { T-01 excludeRoots (INBOX-ownroots-cannot-exclude-vendor): kept in its own
    function so these assertions add one exit here, not nine. }
  var ExFail: string:= SelfTestOwnRootsExclude(Fx);
  if ExFail <> '' then Exit(OwnRootsFail(ExFail));
  if not SameText(AnchorDirForDb(TPath.Combine(Fx, 'proj\_D-RAG\App.sqlite')),
                  ExcludeTrailingPathDelimiter(TPath.Combine(Fx, 'proj'))) then
    begin
      Writeln('OWNROOTS-FAIL: AnchorDirForDb did not resolve the _D-RAG parent');
      Exit(1);
    end;
  if AnchorDirForDb(TPath.Combine(Fx, 'proj\App.sqlite')) <> '' then
    begin
      Writeln('OWNROOTS-FAIL: a DB outside a _D-RAG has no anchor');
      Exit(1);
    end;

  Writeln('OWNROOTS-OK');
  Result:= 0;
end; // function

// selftest studio-root: the TStudioEnv contract, exercised through the shipping
// binary so the runner tests what users get rather than a re-implementation.
//
// Only the $BDS step is controllable from a test -- the registry and the
// existence-checked fallback are properties of the machine -- so what is
// asserted here is precedence, delimiter normalisation, and COMPOSITION: that
// RsvarsBat is built from Root rather than being a second literal. That last
// one is the whole point of the consolidation, and it is the assertion that
// fails if someone re-introduces a hardcoded rsvars path.
//
// Prints STUDIOROOT-FAIL: <desc> and returns 1 on the first failed assertion;
// STUDIOROOT-OK and 0 on success.
function DoSelfTestStudioRoot: Integer;
var
  Failure: string;
begin
  { The assertions live in TStudioEnv.SelfTest, not here. run_studio_root_guard
    requires that DRagLint.Core.StudioEnv is the ONLY unit naming a Studio path,
    and a test spelling out the expected rsvars composition names one too -- so
    keeping it in the owning unit avoids exempting CLI.pas from the very guard
    this verb exists to serve. }
  if TStudioEnv.SelfTest(Failure) then
  begin
    Writeln('STUDIOROOT-OK');
    Result:= 0;
  end
  else
  begin
    Writeln('STUDIOROOT-FAIL: ', Failure);
    Result:= 1;
  end;
end; // function

// selftest fact-wrap: the WrapFactLine / FoldFactLine / FactLinePrefix
// contract (1.20.5) -- a managed-block fact line over DOC_FACT_MAX_COLS is broken
// at entry boundaries, and every reader folds it back. The cases live in
// SelfTestFactWrap beside the code they pin.
//
// Prints FACTWRAP-FAIL: <case> and returns 1 on the first failed case;
// FACTWRAP-OK and 0 on success.
function DoSelfTestFactWrap: Integer;
var
  Failure: string;
begin
  if SelfTestFactWrap(Failure) then
  begin
    Writeln('FACTWRAP-OK');
    Result:= 0;
  end
  else
  begin
    Writeln('FACTWRAP-FAIL: ', Failure);
    Result:= 1;
  end;
end; // function

/// <summary>selftest ident-words: runs SelfTestIdentWords (concept search splitter).</summary>
/// <returns>0 and IDENTWORDS-OK on success, 1 and IDENTWORDS-FAIL otherwise.</returns>
function DoSelfTestIdentWords: Integer;
var
  Failure: string;
begin
  if SelfTestIdentWords(Failure) then
  begin
    Writeln('IDENTWORDS-OK');
    Result:= 0;
  end
  else
  begin
    Writeln('IDENTWORDS-FAIL: ', Failure);
    Result:= 1;
  end;
end; // function

function DoSelfTest(const AArgs: TArgs): Integer;
begin
  if AArgs.SubCommand      = 'manifest-merge' then Result:= DoSelfTestManifestMerge
  else if AArgs.SubCommand = 'glob' then Result:= DoSelfTestGlob
  else if AArgs.SubCommand = 'ignore'   then Result:= DoSelfTestIgnoreFiles(AArgs)
  else if AArgs.SubCommand = 'files'    then Result:= DoSelfTestFiles      (AArgs)
  else if AArgs.SubCommand = 'closure'  then Result:= DoSelfTestClosure    (AArgs)
  else if AArgs.SubCommand = 'dbselect' then Result:= DoSelfTestDbSelect   (AArgs)
  else if AArgs.SubCommand = 'drift'    then Result:= DoSelfTestDrift      (AArgs)
  else if AArgs.SubCommand = 'coverage' then Result:= DoSelfTestCoverage   (AArgs)
  else if AArgs.SubCommand = 'recreate'      then Result:= DoSelfTestRecreate
  else if AArgs.SubCommand = 'unused-locals' then Result:= DoSelfTestUnusedLocals
  else if AArgs.SubCommand = 'harvest'       then Result:= DoSelfTestHarvest    (AArgs)
  else if AArgs.SubCommand = 'section-db'    then Result:= DoSelfTestSectionDb
  else if AArgs.SubCommand = 'manifest-save-atomic' then Result:= DoSelfTestManifestSaveAtomic
  else if AArgs.SubCommand = 'own-roots'     then Result:= DoSelfTestOwnRoots     (AArgs)
  else if AArgs.SubCommand = 'studio-root'   then Result:= DoSelfTestStudioRoot
  else if AArgs.SubCommand = 'fact-wrap'     then Result:= DoSelfTestFactWrap
  else if AArgs.SubCommand = 'ident-words'   then Result:= DoSelfTestIdentWords
  else
  begin
    Writeln('ERROR: unknown selftest subcommand: ', AArgs.SubCommand);
    Writeln('Available: manifest-merge, glob, ignore, files, closure, dbselect, drift, coverage, recreate, unused-locals, harvest, section-db, manifest-save-atomic, own-roots, studio-root, fact-wrap, ident-words');
    Result:= 2;
  end;
end; // function

// library-drift [--platform <p>] [--config <path>] [--json]
// Resolves the manifest, enumerates library plan items (smLibrary),
// and for each platform whose DB exists reports registry roots that
// have no indexed files in that DB. Exit 2 if any drift, else 0.
function DoLibraryDrift(const AArgs: TArgs): Integer;
var
  EngineDir : string                                    ;
  ConfigPath: string                                    ;
  Manifest  : TIndexManifest                            ;
  Plan      : TIndexPlan                                ;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  Item      : TPlanSection                              ;
  PFilter   : TArray<string>                            ;
  Roots     : TArray<string>                            ;
  Missing   : TArray<string>                            ;
  Excluded  : TArray<string>                            ;
  TotalMiss : Integer                                   ;
  PlatCnt   : Integer                                   ;
  R         : string                                    ;
  JRoot     : TJSONObject                               ;
  JPlatArr  : TJSONArray                                ;
  JPlatObj  : TJSONObject                               ;
  JMissArr  : TJSONArray                                ;
begin
  EngineDir:= ExtractFilePath(ParamStr(0));
  ConfigPath:= AArgs.WorkspaceConfig;

  if ConfigPath <> '' then
  begin
    if not TFile.Exists(ConfigPath) then
    begin
      Writeln(ErrOutput, 'library-drift: config not found: ', ConfigPath);
      Exit(2);
    end;
    var Content:= TSourceFile.ReadAllText(ConfigPath);
    var RootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
    Manifest:= TManifestIO.ParseText(Content, RootDir);
  end
  else Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);

  // Build platform filter from --platform arg.
  if AArgs.CheckPlatform <> '' then
  begin
    SetLength(PFilter, 1);
    PFilter[0]:= AArgs.CheckPlatform;
  end
  else PFilter:= nil;

  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    Plan:= ResolvePlan(Manifest, PFilter, Resolver);

    TotalMiss:= 0;
    PlatCnt  := 0;

    if AArgs.AsJson then
    begin
      JRoot   := TJSONObject.Create;
      JPlatArr:= TJSONArray .Create;
      try
        for Item in Plan.Items do
        begin
          if Item.Mode <> smLibrary then Continue;
          if not TFile.Exists(Item.DbPath) then Continue;
          Inc(PlatCnt);
          Roots:= Resolver.ReadPlatformLibraryPaths(Item.Platform);
          Missing:= AnalyzeLibraryDrift(Item.DbPath, Roots, Item.Filter, Excluded);
          Inc(TotalMiss, Length(Missing));
          JPlatObj:= TJSONObject.Create;
          JPlatObj.AddPair('platform', Item.Platform);
          JPlatObj.AddPair('db'      , Item.DbPath  );
          JMissArr:= TJSONArray.Create;
          for R in Missing do JMissArr.Add(R);
          JPlatObj.AddPair('missingRoots', JMissArr);
          { B-02: roots the section's exclude prunes -- always present, never
            counted toward the exit code. }
          JMissArr:= TJSONArray.Create;
          for R in Excluded do JMissArr.Add(R);
          JPlatObj.AddPair('excludedRoots', JMissArr);
          JPlatArr.AddElement(JPlatObj);
        end; // for
        JRoot.AddPair('platforms', JPlatArr);
        Writeln(JsonDocText(JRoot));
      finally
        JRoot.Free;
      end; // try
    end // if
    else
    begin
      for Item in Plan.Items do
      begin
        if Item.Mode <> smLibrary then Continue;
        if not TFile.Exists(Item.DbPath) then Continue;
        Inc(PlatCnt);
        Roots:= Resolver.ReadPlatformLibraryPaths(Item.Platform);
        Missing:= AnalyzeLibraryDrift(Item.DbPath, Roots, Item.Filter, Excluded);
        Inc(TotalMiss, Length(Missing));
        Writeln('platform: ', Item.Platform, ', db: ', Item.DbPath);
        { Reworded (was a bare "MISSING: <root>"): these roots have indexable
          source files (.pas/.inc/.dfm) on disk but none are in the index --
          i.e. source not yet indexed, NOT a phantom path. A compiled-output
          library root (e.g. Lib\...\Win64) that ships only .dcu + orphan .dfm
          with no companion .pas will show here too; its real .pas source
          usually lives in a sibling Source\ folder -- index that folder. }
        for R in Missing do Writeln('  SOURCE NOT INDEXED (.pas/.inc/.dfm on disk, none in index): ', R);
        { B-02: not drift -- the section's exclude prunes the root itself. }
        for R in Excluded do Writeln('  EXCLUDED BY CONFIG (the walk prunes this root; not counted): ', R);
        if Length(Missing) = 0 then Writeln('  (clean)');
      end;
      Writeln('library-drift: ', PlatCnt, ' platforms checked, ', TotalMiss, ' library root(s) with source not yet indexed');
    end; // else
  finally
    Resolver.Free;
  end; // try

  Result:= if TotalMiss > 0 then 2 else 0;
end; // function

/// <summary>`manifest migrate [--apply] [--json]` (installed layout v2, phase 2): plans,
/// or with --apply performs, the one-time move of the exe-side drag-lint.json to
/// %APPDATA%\drag-lint\drag-lint.json; the old file is renamed, never deleted.</summary>
/// <param name="AArgs">Apply writes; without it (or with --dry-run) nothing is touched.</param>
/// <returns>0 migrated, would migrate or nothing to migrate; 2 refused (target exists,
/// layout off on --apply, explicit manifest, no APPDATA); 1 failed.</returns>
function DoManifestMigrate(const AArgs: TArgs): Integer;
const
  EXIT_REFUSED = 2;
  OUTCOME_NAMES: array[TMigrateOutcome] of string =
    ('migrated', 'nothing-to-migrate', 'target-exists', 'layout-off', 'explicit', 'no-appdata', 'failed');
begin
  var Apply:= AArgs.Apply and not AArgs.DryRun;
  var Res  := MigrateExeManifest(ExtractFilePath(ParamStr(0)), Apply, Now);
  case Res.Outcome of
    mgMigrated, mgNothingToMigrate: Result:= 0;
    mgFailed                      : Result:= 1;
  else
    Result:= EXIT_REFUSED;
  end;
  if AArgs.AsJson then
  begin
    var Root:= TJSONObject.Create;
    try
      Root.AddPair('outcome', OUTCOME_NAMES[Res.Outcome]);
      Root.AddPair('applied', TJSONBool.Create(Apply and (Res.Outcome = mgMigrated)));
      Root.AddPair('source', Res.Source);
      Root.AddPair('target', Res.Target);
      Root.AddPair('renamedTo', Res.RenamedTo);
      Root.AddPair('message', Res.Message);
      Writeln(Root.ToJSON);
    finally
      Root.Free;
    end;
    Exit;
  end;
  Writeln('manifest migrate: ', OUTCOME_NAMES[Res.Outcome], if Apply then '' else ' (dry run; --apply to write)');
  Writeln('  from:      ', Res.Source);
  Writeln('  to:        ', Res.Target);
  if Res.RenamedTo <> '' then Writeln('  rename to: ', Res.RenamedTo);
  Writeln('  ', Res.Message);
end;

function DoManifest(const AArgs: TArgs): Integer;
const
  YES_NO: array[Boolean] of string = ('no', 'yes');
  EXIT_BAD_USAGE = 3;
var
  EngineDir: string;
  Loc      : TManifestLocation;
  Layout   : string;
  Rungs    : array[TManifestOrigin] of TManifestLocation;
  Active   : array[TManifestOrigin] of Boolean;
  Root     : TJSONObject;
  Item     : TJSONObject;
  List     : TJSONArray;
begin
  if AArgs.SubCommand = 'migrate' then Exit(DoManifestMigrate(AArgs));
  if AArgs.SubCommand <> 'where' then
  begin
    Writeln(ErrOutput, 'usage: drag-lint manifest where|migrate [--manifest <path>] [--apply] [--json]');
    Exit(EXIT_BAD_USAGE);
  end;
  EngineDir:= ExtractFilePath(ParamStr(0));
  Loc      := TInstalledLayout.ManifestLocation(EngineDir);
  Layout   := if TInstalledLayout.Enabled then TInstalledLayout.LAYOUT_V2 else 'v1';
  { Each rung asked on its own, so the output shows what the chosen one beat. }
  var Explicit:= GetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV);
  var AppData := GetEnvironmentVariable('APPDATA');
  Rungs[moExplicit]:= Default(TManifestLocation);
  Rungs[moExplicit].Origin:= moExplicit;
  if Explicit <> '' then Rungs[moExplicit]:= TInstalledLayout.ResolveManifest(Explicit, '', EngineDir, False);
  Active[moExplicit]:= Explicit <> '';
  Rungs[moAppData]:= Default(TManifestLocation);
  Rungs[moAppData].Origin:= moAppData;
  if AppData <> '' then
  begin
    Rungs[moAppData].Path  := TPath.Combine(AppData, 'drag-lint\drag-lint.json');
    Rungs[moAppData].Exists:= TFile.Exists(Rungs[moAppData].Path);
  end;
  Active[moAppData]:= TInstalledLayout.Enabled and (AppData <> '') and not TManifestIO.IsIsolated(EngineDir);
  Rungs[moExeDir]:= TInstalledLayout.ResolveManifest('', '', EngineDir, False);
  Active[moExeDir]:= True;
  { 1.67 MANIFEST-SAFE: the local .drag-lint.json Load would read from this folder, and what it
    does: an "indexes" block replaces the manifest's whole; without one only settings / docs. }
  var LocalPath   := TManifestIO.LocalConfigPath(EngineDir, GetCurrentDir);
  var LocalIndexes:= False;
  var LocalEffect := if TManifestIO.IsIsolated(EngineDir) then 'ignored (isolated)'
    else if TManifestIO.IgnoresLocalConfig(EngineDir) then 'ignored (ignoreLocalConfig)' else 'none';
  if LocalPath <> '' then
  try
    var LocalKeys: TSettingsKeySet;
    TManifestIO.ParseTextEx(TSourceFile.ReadAllText(LocalPath), TPath.GetDirectoryName(LocalPath), LocalKeys);
    LocalIndexes:= skIndexes in LocalKeys;
    LocalEffect := if LocalIndexes then 'replaces the manifest''s indexes block whole' else 'settings / docs keys only';
  except
    on E: Exception do LocalEffect:= 'unreadable: ' + E.Message;
  end;
  Result:= 0;
  if AArgs.AsJson then
  begin
    Root:= TJSONObject.Create;
    try
      Root.AddPair('layout', Layout);
      Item:= TJSONObject.Create;
      Item.AddPair('path', Loc.Path);
      Item.AddPair('rootDir', Loc.RootDir);
      Item.AddPair('origin', TInstalledLayout.OriginName(Loc.Origin));
      Item.AddPair('exists', TJSONBool.Create(Loc.Exists));
      Root.AddPair('manifest', Item);
      List:= TJSONArray.Create;
      for var I:= Low(Rungs) to High(Rungs) do
      begin
        Item:= TJSONObject.Create;
        Item.AddPair('origin', TInstalledLayout.OriginName(Rungs[I].Origin));
        Item.AddPair('path', Rungs[I].Path);
        Item.AddPair('exists', TJSONBool.Create(Rungs[I].Exists));
        Item.AddPair('active', TJSONBool.Create(Active[I]));
        List.AddElement(Item);
      end;
      Root.AddPair('candidates', List);
      Item:= TJSONObject.Create;
      Item.AddPair('path', LocalPath);
      Item.AddPair('indexes', TJSONBool.Create(LocalIndexes));
      Item.AddPair('effect', LocalEffect);
      Root.AddPair('local', Item);
      Root.AddPair('logDir', TInstalledLayout.LogDir(EngineDir));
      Root.AddPair('libraryDir', TInstalledLayout.LibraryDir);
      Root.AddPair('migrationPending', TJSONBool.Create(TInstalledLayout.MigrationPending(EngineDir)));
      Writeln(Root.ToJSON);
    finally
      Root.Free;
    end;
    Exit;
  end;
  Writeln('layout:   ', Layout, ' (', TInstalledLayout.LAYOUT_ENV, '=', GetEnvironmentVariable(TInstalledLayout.LAYOUT_ENV), ')');
  Writeln('manifest: ', Loc.Path, ' (origin ', TInstalledLayout.OriginName(Loc.Origin), ', exists: ', YES_NO[Loc.Exists], ')');
  for var I:= Low(Rungs) to High(Rungs) do
  begin
    var Shown:= if Rungs[I].Path = '' then '(unset)' else Rungs[I].Path;
    Writeln('  ', TInstalledLayout.OriginName(Rungs[I].Origin), ': ', Shown,
      ' (exists: ', YES_NO[Rungs[I].Exists], ', active: ', YES_NO[Active[I]], ')');
  end;
  Writeln('local:    ', if LocalPath = '' then '(none)' else LocalPath, ' (', LocalEffect, ')');
  var LibDir:= TInstalledLayout.LibraryDir;
  Writeln('logs:     ', TInstalledLayout.LogDir(EngineDir));
  Writeln('library:  ', if LibDir = '' then '(the manifest''s outDir decides)' else LibDir);
  if TInstalledLayout.MigrationPending(EngineDir) then
    Writeln('migrate:  pending -- run "drag-lint manifest migrate --apply" once (moves the exe-side file to %APPDATA%\drag-lint; DBs stay put)');
end;

{ `drag-lint report` (1.69 CHART-REPORT, GDK-2): the codebase health summary -- god nodes, god units, surprising
  connections, library stubs excluded (DRagLint.Report.Health*). --render lays the folder map out with Graphviz. }
function DoHealthReport(const AArgs: TArgs): Integer;
var
  Text, Err, Fmt: string;
begin
  Fmt:= if AArgs.RenderDir <> '' then 'dot' else if AArgs.AsJson then 'json' else AArgs.Format;
  Result:= RunHealthReport(AArgs.DbPath, if AArgs.LimitGiven then AArgs.Limit else 0, Fmt, Text, Err, if (Fmt = 'dot') or not FileExists(AArgs.DbPath) then Default(TCommunityResult) else ReportCommunities(AArgs.DbPath),
    if (Fmt = 'dot') or not FileExists(AArgs.DbPath) then 0 else ReportCycleGroups(AArgs.DbPath)); { v210 G01 communities section, G04 cycles question }
  if Result <> 0 then
  begin
    Writeln(Err);
    Exit;
  end;
  if AArgs.RenderDir <> '' then Result:= RenderGraphBundle(Text, AArgs.RenderDir, 'Codebase Health')
  else if AArgs.Output <> '' then
  begin
    WriteOutputFile(AArgs.Output, Text);
    Writeln('Wrote ', AArgs.Output);
  end
  else Write(Text);
end;

/// <summary>One lint-all run with the memos that live as long as the run.</summary>
/// <param name="AArgs">Parsed CLI args.</param>
/// <returns>The exit code.</returns>
function RunLintAllOnce(const AArgs: TArgs): Integer;
begin
  BeginLintMemory;
  TProjectProfileCache.BeginRun;
  try
    Result:= DoLintAll(AArgs);
  finally
    TProjectProfileCache.EndRun;
    EndLintMemory;
    BatchChannelClose;
  end;
end;

function RunLintAll(const AArgs: TArgs): Integer;
begin
  var Dbs: TArray<string>:= [AArgs.DbPath] + AArgs.DbPaths;
  if AArgs.DbPath = '' then Dbs:= Dbs + ResolveConsumerDbs(AArgs);
  Result:= RunWithLspAttribution(AArgs, Dbs,
    function(pRun: TArgs): Integer begin Result:= RunLintAllOnce(pRun); end);
end; // function

{ 2.13: circular-uses is off in the default report, and the gate for a NEW circle of units must not end with it. The bundle always holds
  the circles, and pr-report with --previous asks for them; "disabled" in the settings still wins. }
function WithCircles(const pArgs: TArgs): TArgs;
const
  CIRCLE_RULE = 'circular-uses';
begin
  Result:= pArgs;
  Result.Enable:= if pArgs.Enable = '' then CIRCLE_RULE else pArgs.Enable + ',' + CIRCLE_RULE;
end;

function DoTeamExport(const AArgs: TArgs): Integer;
begin
  if (AArgs.Output = '') or ((AArgs.ProjectPath = '') and (AArgs.DbPath = '')) then
  begin
    Writeln(ErrOutput, 'ERROR: team-export: give --project <x.dproj> (or --db <project.sqlite>) and --output <store folder>');
    Exit(2);
  end;
  if (AArgs.Rule + AArgs.RuleList + AArgs.ChangedSince + AArgs.Baseline + AArgs.WriteBaseline <> '') or AArgs.Fix then
  begin
    Writeln(ErrOutput, 'ERROR: team-export: a bundle holds the whole result: drop --rule, --changed-since, --baseline, --write-baseline and --fix');
    Exit(2);
  end;
  var Run: TArgs:= WithCircles(AArgs);
  Run.Format:= 'sarif'; { keeps stdout for the one result line, and makes the fingerprint root }
  Run.NoBudget:= True;
  GLintRunSink:=
    function(pRun: TTeamExportRun): Integer
    begin
      pRun.Options:= Run.Team;
      pRun.Store:= ExpandFileName(Run.Output);
      pRun.Name:= Run.Name;
      Result:= ExportTeamBundle(pRun);
    end;
  try
    Result:= RunLintAll(Run);
  finally
    GLintRunSink:= nil;
  end;
end;

function DoPrReport(const AArgs: TArgs): Integer;
begin
  if (AArgs.Output = '') or (AArgs.PrBase = '') or ((AArgs.ProjectPath = '') and (AArgs.DbPath = '')) then
  begin
    Writeln(ErrOutput, 'ERROR: pr-report: give --project <x.dproj> (or --db <project.sqlite>), --base <rev> and --output <comment file>');
    Exit(2);
  end;
  if (AArgs.Rule + AArgs.RuleList + AArgs.ChangedSince + AArgs.Baseline + AArgs.WriteBaseline <> '') or AArgs.Fix then
  begin
    Writeln(ErrOutput, 'ERROR: pr-report: the comment is made from the whole result: drop --rule, --changed-since, --baseline, --write-baseline and --fix');
    Exit(2);
  end;
  var Run: TArgs:= if AArgs.PrPrevious = '' then AArgs else WithCircles(AArgs);
  var Options: TPrReportOptions:= Default(TPrReportOptions);
  Options.Base:= AArgs.PrBase;
  Options.Previous:= AArgs.PrPrevious;
  Options.MinCoverage:= AArgs.PrMinCoverage;
  Options.Format:= AArgs.Format;
  Options.FailOn:= AArgs.FailOn;
  Options.Output:= ExpandFileName(AArgs.Output);
  Run.Format:= 'sarif'; { keeps stdout for the one result line, and makes the fingerprint root }
  Run.FailOn:= '';
  Run.NoBudget:= True;
  GLintRunSink:=
    function(pRun: TTeamExportRun): Integer
    begin
      Result:= WritePrReport(pRun, Options);
    end;
  try
    Result:= RunLintAll(Run);
  finally
    GLintRunSink:= nil;
  end;
end;

end.
