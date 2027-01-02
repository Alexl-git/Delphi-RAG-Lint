unit DRagLint.CLI.IndexRun;

/// <summary>The index verb: plans, walks, link stages, library runs, sections and reconcile-project.</summary>
/// <remarks>Cut out of DRagLint.CLI.pas in 2.7 without a change of the code. A unit of this group uses only the ones before it: Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs.</remarks>

interface

uses
  DRagLint.Core.Model,  // dl:unit DRagLint.Core.Model accepted -- drag_home_dir, draglint_extractor_version, draglint_resolver_version, draglint_version belong to the interface of that unit; this unit only reads or sets them there
  Winapi.Windows,
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Index.Manifest,
  DRagLint.Index.Plan,
  DRagLint.CLI.Common;  // dl:unit DRagLint.CLI.Common accepted -- out_of_closure_key, oversize_skipped_meta_key, resolver_fp_key, scan_type_library belong to the interface of that unit; this unit only reads or sets them there

var
  { index --stall-exit-min; 0 = warn only. Set once in Run before any stage. }
  GStageStallExitMin: Integer = 0;

const
  FP_LIMB_PLATFORM = 'plat=';
  FP_LIMB_CONFIG   = 'cfg=';
  FP_LIMB_MIXED    = 'mixed=1'; { a folder DB holding a file parsed with another build: FinishOneFileRun }
  FP_CONFIG_JSON   = '<json>';  { IndexCfgLimb's word for a delphilsp.json define set: no named config }

var
  { How an index run warms the rule cache (--rule-cache-warm, else
    DRAGLINT_RULE_CACHE_WARM): 'wait' (the default, also ''), 'background' or
    'off'. Set once by Run for `index`; the --all section builder has no TArgs
    of its own, so it reads this too. }
  GRuleCacheWarm: string = '';

/// <summary>Runs one stage of an index run with its start line, its heartbeat and its end line.</summary>
/// <param name="AIndent">What each line starts with.</param>
/// <param name="ALabel">The stage's name.</param>
/// <param name="AProc">The work.</param>
procedure Stage(const AIndent, ALabel: string; AProc: TProc);

/// <summary>The stages that link an index after the walk: uses, ancestry, calls and what depends on them.</summary>
/// <param name="AIndent">What each line starts with.</param>
/// <param name="AStore">The index.</param>
/// <param name="AIndexer">The indexer of the run.</param>
procedure RunLinkStages(const AIndent: string; const AStore: ISymbolStore; const AIndexer: IIndexer);

const
  INDEX_WORKERS_ENV = 'DRAGLINT_INDEX_WORKERS'; { --workers sets it, for this process and the ones it starts }

/// <summary>Why the number of workers cannot be used.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>'' when --workers, or without it DRAGLINT_INDEX_WORKERS, is a whole number from 1, or neither is given; else the line for the user.</returns>
function IndexWorkersRefusal(const AArgs: TArgs): string;

/// <summary>How many of the asked workers this computer can carry.</summary>
/// <param name="AAsked">The number that was asked for.</param>
/// <param name="AProcessors">The logical processors.</param>
/// <param name="AFreeMB">The free memory in megabytes.</param>
/// <param name="ANote">'' when all of them run, else the line that says how many, and why.</param>
/// <returns>1 or more, never more than AAsked (1 for less than 1).</returns>
/// <remarks>Two processors stay free, 2048 MB of memory stay free, and each worker counts as WORKER_MB. The 32-bit engine takes at most 8.</remarks>
function FittingIndexWorkers(AAsked, AProcessors: Integer; AFreeMB: Int64; out ANote: string): Integer;

/// <summary>The threads that extract files, from DRAGLINT_INDEX_WORKERS, as many as processors and memory allow.</summary>
/// <returns>1 when nothing is set.</returns>
/// <remarks>Says on stderr when it takes fewer than were asked for.</remarks>
function IndexWorkersSetting: Integer;

/// <summary>Builds one `index --all` plan section (BuildPlanItemInScope) with the used-unit source scoped to it.</summary>
/// <param name="AItem">The plan section to build.</param>
/// <param name="ADocs">The doc settings of the run.</param>
/// <param name="APreprocess">False for --no-preprocess.</param>
/// <param name="AForceReparse">Re-parse every file of the section.</param>
/// <param name="ARebuild">Rebuild the section DB from scratch.</param>
/// <param name="ANoPrune">Keep rows of files that left the section.</param>
/// <param name="AResolveOnly">Run the resolve passes only, no walk.</param>
/// <param name="ABuildConfig">--config override of the section's build configuration.</param>
/// <param name="AWaitLibraryMin">Minutes to wait for the platform library.</param>
/// <param name="ARequireLibrary">Refuse the section when the platform library is not ready.</param>
/// <param name="ACondCopies">The manifest's conditionalCopies setting.</param>
/// <returns>True when the section built with no failed file.</returns>
/// <remarks>2.3 G1UNITSRC: the used-unit source that answers {$IF Declared(X)} and a used unit's constant is
/// process-wide (PPSetUnitSource). A project section installs the platform library DB as that source; it was
/// never removed, so in one sequential `index --all` a folder or library section that ran after a project
/// section parsed with the project's lookups, and its symbols and fingerprints depended on section order. Each
/// section now starts with NO source (a section that needs one installs its own) and the caller's source is
/// put back when the section ends, by exception too. Not thread-safe: the sequential path builds one section at
/// a time; --jobs N runs each section in its own child process.</remarks>
function BuildPlanItem(const AItem: TPlanSection; const ADocs: TDocConfig; APreprocess: Boolean = True;
  AForceReparse: Boolean = False; ARebuild: Boolean = False; ANoPrune: Boolean = False;
  AResolveOnly: Boolean = False; const ABuildConfig: string = ''; AWaitLibraryMin: Integer = 0;
  ARequireLibrary: Boolean = False; const ACondCopies: string = ''): Boolean;

/// <summary>THE one wording of a write verb's refusal of a config it could not
/// parse -- a manifest (Load, --config) or the .drag-lint.json defaults file --
/// so every path prints, and the docs quote, the same two lines.</summary>
/// <param name="AVerb">Verb name for the message prefix.</param>
/// <param name="AError">'&lt;file&gt;: &lt;key path&gt;: expected &lt;type&gt;, got &lt;type&gt;'.</param>
procedure ReportManifestRefusal(const AVerb, AError: string);

/// <summary>Runs the verb `index-all`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoIndexAll(const AArgs: TArgs): Integer;

/// <summary>The WRITE rule's manifest half, shared by index --project and
/// refresh-findings: the project's own DB, or '' (having said why on stderr)
/// when the manifest will not load or two sections claim the project.</summary>
/// <param name="AVerb">Verb name for the message prefix.</param>
/// <param name="AProjectFile">The --project argument.</param>
/// <param name="AManifest">The manifest the caller loaded (reused, not reloaded).</param>
/// <returns>The DB path to write, or '' to refuse.</returns>
/// <remarks>The explicit --db half is the caller's: test DbPaths first.</remarks>
function ResolveProjectWriteDbIn(const AVerb, AProjectFile: string; const AManifest: TIndexManifest): string;

/// <summary>Computes which routines have no effect, with the library's effects when there is a library index.</summary>
/// <param name="AStore">The index.</param>
procedure RunPurityStage(const AStore: ISymbolStore);

/// <summary>The extractor version in a stored fingerprint.</summary>
/// <param name="AFingerprint">The fingerprint.</param>
/// <returns>'' when there is none.</returns>
function ExtractorVersionOfFingerprint(const AFingerprint: string): string;

/// <summary>Names the loaded grammar DLLs by their hash.</summary>
/// <returns>The same text for the same DLLs; computed once.</returns>
function LoadedGrammarDllsIdentity: string;

/// <summary>Runs the verb `index`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoIndex(const AArgs: TArgs): Integer;

/// <summary>The library index an indexer should warm the rule cache WITH: the one a
/// plain `lint &lt;file&gt;` will open.</summary>
/// <param name="AArgs">The index run's arguments; only LibraryDbs is read.</param>
/// <returns>An explicit --library-db when given, else the manifest's library for a
/// run with no --project and no --platform; '' when there is none.</returns>
/// <remarks>The IDE spawns `lint "&lt;file&gt;"` with neither flag, so its library comes
/// from the manifest default -- resolving from the INDEX run's own --project could pick
/// another platform's library, and every warm entry would then miss on the library part
/// of its key. A wrong guess costs a lazy fill, never a wrong answer.</remarks>
function RuleCacheLibraryDb(const AArgs: TArgs): string;

/// <summary>Fills the rule cache for a project index the caller has just finished
/// writing, so the next `lint &lt;file&gt;` is a hit.</summary>
/// <param name="AProjectDb">The project index; the caller's write connection must be released.</param>
/// <param name="ALibraryDb">RuleCacheLibraryDb for the run, or ''.</param>
/// <remarks>Opens both indexes read-only and computes the CACHED_RULES. Writes
/// only if no index changed while it ran (same check as a lint run). NEVER fails the
/// index run: every problem is one warning line, and the next lint fills lazily.</remarks>
procedure WarmRuleCache(const AProjectDb, ALibraryDb: string);

/// <summary>Refreshes the index of the unit before its comments are written.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <param name="AIndexArgs">The command line of the index run.</param>
/// <returns>The exit code of the index run.</returns>
function DoIndexForDoc(const AArgs, AIndexArgs: TArgs): Integer;

/// <summary>Compile-and-capture core shared by refresh-findings and
/// reconcile-project's index/findings coherence phase -- steps 5-9 of the
/// refresh-findings algorithm. Recompiles AProjectPath (full or incremental),
/// normalizes the findings, resolves the covered file_id set (AFullBuild -> all
/// indexed .pas/.dpr/.dpk; incremental -> AStale plus every finding's resolved
/// file), then puts their new compiler_findings in the place of the old ones, all
/// or nothing (2.20), and -- only when the compile did not fail with an Error --
/// stamps last_compiled_unix = now. After a failed compile only the files with a
/// new finding are replaced. Operates on the ALREADY-OPEN AStore (no second connection is opened on
/// the same DB file). AJson selects the JSON vs text summary shape.
/// AEmitSummary=False silences ALL stdout (the 'Compiling:' line and the
/// summary) so a caller that owns its own output stream -- e.g.
/// reconcile-project's single-JSON-object report -- is never corrupted.</summary>
/// <param name="AStore">Open, migrated symbol store to read and update.</param>
/// <param name="AProjectPath">.dproj/.dpr/.dpk target to compile.</param>
/// <param name="AFullBuild">True forces a full rebuild covering every indexed unit.</param>
/// <param name="AStale">Incremental-mode stale file ids; ignored when AFullBuild.</param>
/// <param name="AJson">True emits the machine JSON summary; False the text summary.</param>
/// <param name="AEmitSummary">False suppresses all stdout for a caller-owned stream.</param>
/// <param name="ATargetPlatform">Platform to compile for; '' takes the project's own.</param>
/// <returns>1 iff an Error-severity finding survived, else 0.</returns>
function RefreshProjectFindingsCore(const AStore: ISymbolStore;
  const AProjectPath: string; AFullBuild: Boolean; const AStale: TArray<Int64>;
  AJson: Boolean; AEmitSummary: Boolean; const ATargetPlatform: string = ''): Integer;

/// <summary>Runs the verb `reconcile-project`.</summary>
/// <param name="AArgs">The parsed command line.</param>
/// <returns>The exit code.</returns>
function DoReconcileProject(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.CLI.RenewHint
  , DRagLint.CLI.CodePages
  , DRagLint.CLI.MemoryWatch
  , DRagLint.Core.BackupFile
  , DRagLint.CLI.StartWatch { 2.9: a wait before the database is open is named and has an end }
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.Core.FileTime
  , DRagLint.Core.Encoding { EnsureUtf8Bytes -- ApplyLineMarkers reads a file the way the rules did }
  , DRagLint.Core.OutputEncoding { --output-encoding / "outputEncoding": stdout + stderr bytes (2026-10-26) }  // dl:unit DRagLint.Core.OutputEncoding accepted -- the flag name, config key and value list are the CLI surface of that unit; ParseArgs and the config reader use all three
  , System.Classes
  , System.Hash
  , System.IOUtils
  , DRagLint.CLI.LibraryFresh { 1.68 LIBFRESH: index --all --fresh orchestrator }
  , DRagLint.CLI.IndexDefines { 2.14: --define and "defines" of a section }
  , DRagLint.Index.NonUnit   { TLeftOutCounts }
  , DRagLint.CLI.LibraryReady { library-first resolve: readiness probe + platform choice (plan 2026-10-28) }
  , DRagLint.CLI.LibraryMarker { the project DB's library_resolve_state marker: JSON, decision table, notice }  // dl:unit DRagLint.CLI.LibraryMarker accepted -- libstate_bound, libstate_pending belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Core.Versions // dl:unit DRagLint.Core.Versions accepted -- the schema_meta keys travel with the gate that reads them: INDEXER_FINGERPRINT_META_KEY (never-downgrade) and REBUILD_IN_PROGRESS_META_KEY (B-23, cleared on a completed walk)
  , System.JSON
  , System.StrUtils
  , System.DateUtils
  , System.Generics.Collections
  , System.Diagnostics { TStopwatch -- DRAGLINT_PROFILE per-phase lint-all timing }
  , System.SyncObjs { TEvent -- the resolve-stage heartbeat's interruptible wait }
  , System.Math
  , System.Character { TCharacter.ConvertFromUtf32 -- the convert-apply encoding guard }
  , Data.DB
  , FireDAC.Comp.Client
  , TreeSitter
  , DRagLint.Lint.RuleCache // dl:unit DRagLint.Lint.RuleCache accepted -- CACHED_RULES travels with the cache that defines which rules it may hold, so lint and the indexer warm cannot drift apart
  , DRagLint.Lint.TargetCompiler { --target-compiler: ResolveTargetCompiler, TTargetRuleGate (1.38) }  // dl:unit DRagLint.Lint.TargetCompiler accepted -- target_compiler_auto belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.TargetStudio { GH #13: the library path of the project's Delphi }
  , DRagLint.Core.Indexer
  , DRagLint.Analysis.PurityStage { Purity v2: TPurityStage.Run after the `calls` stage at every index site }
  , DRagLint.Storage.SQLite  // dl:unit DRagLint.Storage.SQLite accepted -- gfiletxgate belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Storage.Schema { 150 SC: IsSchemaReadable / SchemaUnreadableReason -- the schema read gate of the library openers }
  , DRagLint.Storage.FileMembership { DbContainsFile: membership probe for resolve-dbs --in; ConnectReadOnly: the raw reader open }  // dl:unit DRagLint.Storage.FileMembership accepted -- gdlonlyedgeshadow belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Parser.Delphi13
  , DRagLint.Parser.DFM
  , DRagLint.Parser.Sql
  , DRagLint.Parser.Markdown
  , DRagLint.Parser.TextDoc
  , DRagLint.Core.DirWalk { CreateFolderIfMissing }
  , DRagLint.Core.ControlChannel // dl:unit DRagLint.Core.ControlChannel accepted -- the wire constants travel with the pipe: the channel behind `stop-now`, and the lsp-only gate
  , DRagLint.Core.StudioEnv { TStudioEnv: the ONLY source of a RAD Studio path }
  , DRagLint.Lint.ProjectChecks
  , DRagLint.Project.Resolver
  , DRagLint.Project.Members
  , DRagLint.CLI.UnusedFiles  , DRagLint.Project.Coherence  // dl:unit DRagLint.Project.Coherence accepted -- project_tag_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Project.OwnRoots
  , DRagLint.Project.DefineProfile
  , DRagLint.Project.CondSelect
  , DRagLint.Project.CondSeed { 1.70 LIBSPEED: the finished rows of the conditional library copies, kept for the next new index }
  , DRagLint.Refactor.MultiProjectRename { a naming fix on a unit several project DBs own (lint --fix) }
  , DRagLint.Diagnostics.CompileCheck
  , DRagLint.Index.PPUnitSource
  , DRagLint.Preprocess { 2.10: PPKeepFolderNames }
  , DRagLint.Preprocess.Decls { 2.3 G1UNITSRC: IPPUnitSource, PPUnitSource / PPSetUnitSource (BuildPlanItem) }
  , DRagLint.Index.LspEdges { 2.2 LSPS7P: the lsp-edges stage and --dl-only }
  , DRagLint.LSP.TypeFactsStore { 2.2 LSPS7P: TypeFactsPathFor, ETypeFactsStore }
  , DRagLint.Index.Glob
  , DRagLint.Index.Closure
  , DRagLint.Index.ListedUnits
  , DRagLint.CLI.LibraryListed
  , DRagLint.Index.Reconcile
  , DRagLint.Index.Freshness { ProbeIndexFreshness -- the 2026-08-13 staleness ruling }  // dl:unit DRagLint.Index.Freshness accepted -- indexed_at_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Preprocess.Types
  , DRagLint.Preprocess.Profile  // dl:unit DRagLint.Preprocess.Profile accepted -- default_compiler_version belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.Convert.PropTree  // dl:unit DRagLint.Convert.PropTree accepted -- prop_types_format, prop_types_meta_key belong to the interface of that unit; this unit only reads or sets them there
  , DRagLint.CLI.ConsumerDbs { ResolveConsumerDbs + platform detection + project index auto-create (v1511 SPLIT) }
  , DRagLint.CLI.VerifyIndex { verify-index verb (1.53.0 LSP1-VERB) }
  , DRagLint.CLI.MigrateDbs { migrate-dbs verb + the manifest pair rule (v1511 SPLIT) }
  , DRagLint.CLI.IndexRunMark { 2.6: the started-not-finished mark of an index run }
  , DRagLint.CLI.Support;  // dl:unit DRagLint.CLI.Support accepted -- glibrarymanifestpath, indexer_fp_key, library_section_source, reconcile_fix_library, reconcile_fix_none, reconcile_fix_project belong to the interface of that unit; this unit only reads or sets them there
procedure WarmRuleCacheAfterIndex(const AProjectDb, ALibraryDb: string); forward;
function OpenLibraryStores(const AArgs: TArgs): TArray<ISymbolStore>; forward;
function CondSelectLibraryDbs(const AArgs: TArgs; const APlatform: string): TArray<string>; forward;
function CondSeedKeyOf(const AOptions, AFingerprint, AProfileDigest: string): string; forward; { 1.70 LIBSPEED2: the seed key of index --all too }
function IndexerFingerprint(const AStore: ISymbolStore; APreprocess: Boolean; const APlatform, ACfgLimb: string): string; forward;

// v0.45 Task 6: serialise a TIndexPlan to a TJSONObject alongside the settings
// echo from the manifest. Shape:
//   { "settings": { "currentProjectsIndexing": "...", ... },
//     "sections": [ { "name": ..., "mode": ..., "db": ...,
//                     "platform": ..., "roots"|"rootsCount": ...,
//                     "dedupExcludeRoots": [...] }, ... ] }
// Library sections emit rootsCount (integer) instead of the full roots array
// to keep output sane (libraries have hundreds of folders).
// Caller owns + must free the returned object.
function SectionIndexBuild(const AItem: TPlanSection; const ABuildConfig: string): TActiveBuild; forward;

/// <summary>The Studio key a closure section reads: as ApplySectionCompilerVersion
/// chooses the section's defines, from the .dproj of its first root.</summary>
/// <param name="AItem">The plan section.</param>
/// <returns>The default key for anything but a closure section.</returns>
function SectionTargetStudio(const AItem: TPlanSection): TTargetStudio;
var
  Dproj: string;
begin
  Dproj:= '';
  if (AItem.Mode = smClosure) and (Length(AItem.Roots) > 0) then Dproj:= AItem.Roots[0];
  if SameText(ExtractFileExt(Dproj), '.dpr') then Dproj:= ChangeFileExt(Dproj, '.dproj');
  Result:= ResolveTargetStudio(Dproj);
end;

function PlanToJson(const AManifest: TIndexManifest; const APlan: TIndexPlan; const ABuildConfig: string = ''): TJSONObject;
var
  SecBuild : TActiveBuild ;
  JSettings: TJSONObject ;
  JSecObj  : TJSONObject ;
  JSections: TJSONArray  ;
  JRoots   : TJSONArray  ;
  JDedup   : TJSONArray  ;
  PS       : TPlanSection;
  S        : string      ;

  function ModeStr(M: TPlanSectionMode): string;
  begin
    case M of
      smFolderTree: Result:= 'folderTree';
      smClosure   : Result:= 'closure';
      smLibrary   : Result:= 'library';
      else Result:= 'folderTree';
    end;
  end;

begin
  Result:= TJSONObject.Create;

  // Settings echo (preserves "currentProjectsIndexing":"perProject" assertion)
  JSettings:= TJSONObject.Create;
  Result.AddPair('settings', JSettings);
  JSettings.AddPair(
    'currentProjectsIndexing',
    (function: string begin case AManifest.Settings.CurrentProjectsIndexing of piPerGroup: Result:= 'perGroup'; piSingle: Result:= 'single'; else Result:= 'perProject'; end; end)()
  );
  JSettings.AddPair('defaultPlatform', AManifest.Settings.DefaultPlatform);
  JSettings.AddPair('sizeGuardMB', TJSONNumber.Create(AManifest.Settings.SizeGuardMB));
  JSettings.AddPair('enginePath', AManifest.Settings.EnginePath);
  JSettings.AddPair('maxJobs', TJSONNumber.Create(AManifest.Settings.MaxJobs));

  // Plan sections
  JSections:= TJSONArray.Create;
  Result.AddPair('sections', JSections);
  for PS in APlan.Items do
  begin
    JSecObj:= TJSONObject.Create;
    JSections.AddElement(JSecObj);
    JSecObj.AddPair('name', PS.Name);
    JSecObj.AddPair('mode', ModeStr(PS.Mode));
    JSecObj.AddPair('db'      , PS.DbPath  );
    JSecObj.AddPair('platform', PS.Platform);
    { COND-LIBVER: the compiler label, the fresh name a legacy-file fallback stands in for,
      and whether index --all builds this section. Library sections only. }
    if PS.CompilerLabel <> '' then
    begin
      JSecObj.AddPair('compiler', PS.CompilerLabel);
      if PS.DbAliasFor <> '' then JSecObj.AddPair('db_alias_for', PS.DbAliasFor);
      JSecObj.AddPair('skip_build', TJSONBool.Create(PS.SkipBuild));
    end;
    { A7-I: the build config the section would be parsed with ('' = no .dproj:
      library / folder sections), so a dry run names the cause of a re-parse. }
    SecBuild:= SectionIndexBuild(PS, ABuildConfig);
    if SecBuild.Dproj = '' then JSecObj.AddPair('cfg', '')
    else if SecBuild.Source = dsDelphiLsp then JSecObj.AddPair('cfg', '<json>')
    else JSecObj.AddPair('cfg', SecBuild.Config);
    JSecObj.AddPair('defs', SecBuild.Digest);
    var SecStudio: TTargetStudio:= SectionTargetStudio(PS);
    if PS.Mode = smClosure then
    begin
      JSecObj.AddPair('requested_bds', SecStudio.RequestedBds);
      JSecObj.AddPair('used_bds', SecStudio.UsedBds);
      JSecObj.AddPair('library_note', SecStudio.Note);
    end;

    if PS.Mode = smLibrary then
      // Library sections: emit count only (hundreds of folders)
      JSecObj.AddPair('rootsCount', TJSONNumber.Create(Length(PS.Roots)))
    else
    begin
      JRoots:= TJSONArray.Create;
      JSecObj.AddPair('roots', JRoots);
      for S in PS.Roots do JRoots.AddElement(TJSONString.Create(S));
    end;

    JDedup:= TJSONArray.Create;
    JSecObj.AddPair('dedupExcludeRoots', JDedup);
    for S in PS.DedupExcludeRoots do JDedup.AddElement(TJSONString.Create(S));
  end; // for
end; // begin

{ v0.46 built each `index --all` section by DELETING its .sqlite (plus the
  -wal/-shm/-journal sidecars) first, because re-running a build into an existing
  DB doubled symbols. That fixed the doubling and bought three problems with it:
  every `index --all` was an unconditional full rebuild, so --recompile could
  only be accepted and ignored; the file handle was dropped underneath anyone
  holding the DB open, and the IDE design-time plugin holds one for a whole
  session; and the schema, its migrations and any settings stored beside them
  were thrown away and rebuilt every run.

  RecreateSectionDb is gone. The MODE decides now, exactly as it does for the
  single-root `index` arm: --rebuild calls ClearAllFiles (deletes ROWS, keeps the
  file and its handle), --recompile (the default) walks incrementally and lets
  out-of-scope eviction remove what has left the section. The doubling that
  motivated the delete is what eviction now handles properly -- and `selftest
  recreate` still pins the count. }

/// <summary>The eviction ROOTS for a project scan: the directory of every file
/// in the expanded scope, plus the project file's own directory, deduped
/// case-insensitively.</summary>
/// <param name="AProjectFile">The .dpr/.dpk/.dproj this scope came from; ''
/// contributes nothing.</param>
/// <param name="AScope">ExpandProjectScope's result -- FILES, not folders.</param>
/// <returns>Absolute directory paths; empty when the scope is empty.</returns>
/// <remarks>Eviction is bounded to these roots, so they decide what a project
/// reindex is allowed to delete. DIRECTORIES OF THE SCOPE FILES, not just the
/// project's own folder: a unit dropped from the .dproj may well live in a
/// shared subfolder, and a root that did not cover it would leave exactly the
/// rows this exists to remove. The project's own directory is added even when
/// the closure is empty of files from it, so a project that resolves to nothing
/// but its own program file still has a root.
///
/// The bound is what keeps a shared DB safe: another project's units, indexed
/// into the same .sqlite from a directory this scope never mentions, lie outside
/// every root and are never considered.</remarks>
function ProjectScopeRoots(const AProjectFile: string; const AScope: TArray<string>): TArray<string>;
var
  Seen: TDictionary<string, Boolean>;
  Dirs: TList<string>               ;
  F, D: string                      ;

  procedure AddDir(const APath: string);
  begin
    if APath = '' then Exit;
    if Seen.ContainsKey(LowerCase(APath)) then Exit;
    Seen.Add(LowerCase(APath), True);
    Dirs.Add(APath);
  end;

begin
  Seen:= TDictionary<string, Boolean>.Create;
  Dirs:= TList<string>.Create;
  try
    for F in AScope do
    begin
      D:= ExtractFileDir(F);
      if D <> '' then AddDir(D);
    end;
    if AProjectFile <> '' then
    begin
      D:= '';
      try D:= ExtractFileDir(TPath.GetFullPath(AProjectFile)); except { unparseable: skip } end;
      if D <> '' then AddDir(D);
    end;
    Result:= Dirs.ToArray;
  finally
    Dirs.Free;
    Seen.Free;
  end;
end;

/// <summary>The build an `index --all` section preprocesses with: the active build of the
/// FIRST .dproj root of a closure section (manifest order), else of its first .dpr root, the
/// built-ins build otherwise.</summary>
/// <param name="AItem">The plan section.</param>
/// <param name="ABuildConfig">--build-config; '' = the project's own active config.</param>
/// <returns>The resolved build (Dproj = '' for library / folder sections and for a closure
/// section that lists neither a .dproj nor a .dpr).</returns>
/// <remarks>1.68.2 lane IDX: a multi-root closure section (DragLint-Cli = drag-lint.dproj +
/// ChartsTests.dpr) used to get the built-ins build, i.e. the manifest's defaultPlatform (Win32)
/// and no cfg limb, while `index --project drag-lint.dproj` on the SAME database resolved the
/// .dproj's Win64 Debug build. The two fingerprints differed, so every switch between the entry
/// points re-parsed the whole database. Taking the first .dproj root makes `index --all` stamp
/// exactly what `index --project &lt;that .dproj&gt;` stamps; the other roots are preprocessed with
/// that project's defines (a database carries ONE build).
/// 1.69 EXT169-CFG: a closure section that lists NO .dproj takes its FIRST .dpr root the same
/// way. `index --project X.dpr` resolves the build of X.dpr itself (cfg=release, and the
/// platform of a .dproj beside it), while `index --all` used the built-ins (no cfg limb,
/// manifest defaultPlatform): all six .dpr-root sections of the shipped manifest re-parsed on
/// every switch (measured 2026-12-11 with --dry-run on both entry points).</remarks>
function SectionIndexBuild(const AItem: TPlanSection; const ABuildConfig: string): TActiveBuild;
var
  Dproj: string;
begin
  Dproj:= '';
  if AItem.Mode = smClosure then
  begin
    for var Root: string in AItem.Roots do
      if SameText(ExtractFileExt(Root), '.dproj') then
      begin
        Dproj:= Root;
        Break;
      end;
    if Dproj = '' then
      for var Root: string in AItem.Roots do
        if SameText(ExtractFileExt(Root), '.dpr') then
        begin
          Dproj:= Root;
          Break;
        end;
  end;
  Result:= ResolveIndexBuild(Dproj, AItem.Platform, ABuildConfig);
end;

/// <summary>1.67 COND-EXT: the define digest an index run stores per host file as
/// file_build.profile_digest -- the project build's Digest, '' for a built-ins build (library /
/// folder sections), the same split IndexCfgLimb makes for the fingerprint.</summary>
/// <param name="ABuild">The build the index run preprocesses with.</param>
/// <returns>ABuild.Digest, or '' when ABuild names no .dproj.</returns>
function IndexProfileDigest(const ABuild: TActiveBuild): string;
begin
  Result:= if ABuild.Dproj = '' then '' else ABuild.Digest;
end;

/// <summary>The fingerprint limb a PROJECT build adds: ';cfg=&lt;config&gt;;defs=&lt;digest&gt;'.</summary>
/// <param name="ABuild">The build the index run preprocesses with.</param>
/// <returns>'' for a built-ins build (library / folder sections: their fingerprint stays
/// byte-identical); ';cfg=&lt;json&gt;;defs=&lt;digest&gt;' LITERALLY when the define set came from
/// delphilsp.json (Config is '' there: the IDE's effective set is no named config);
/// otherwise the lowercased config name.</returns>
/// <remarks>Changing the active config or the define set changes this limb, so the
/// fingerprint gate re-parses exactly that DB; no extractor-version bump is involved.</remarks>
function IndexCfgLimb(const ABuild: TActiveBuild): string;
var
  Cfg: string;
begin
  Result:= '';
  if ABuild.Dproj = '' then Exit;
  Cfg:= if ABuild.Source = dsDelphiLsp then '<json>' else LowerCase(ABuild.Config);
  Result:= Format(';cfg=%s;defs=%s', [Cfg, ABuild.Digest]);
end;

/// <summary>The `defines cfg=.. source=.. defs=..` text naming where a project build's
/// define set came from (cfg is the literal `&lt;json&gt;` for a delphilsp.json set).</summary>
/// <param name="ABuild">The resolved build.</param>
/// <returns>The text, without a prefix.</returns>
function IndexDefinesText(const ABuild: TActiveBuild): string;
const SOURCE_NAMES: array[TDefineSource] of string = ('builtins', 'dproj', 'delphilsp');
var
  Cfg: string;
begin
  Cfg:= if ABuild.Source = dsDelphiLsp then '<json>' else ABuild.Config;
  Result:= Format('defines cfg=%s source=%s defs=%s', [Cfg, SOURCE_NAMES[ABuild.Source], ABuild.Digest]);
end;

/// <summary>Prints the one-line cause record of a section's define profile.</summary>
/// <param name="ABuild">The resolved build.</param>
/// <remarks>Silent for built-ins builds (library / folder sections).</remarks>
procedure WriteIndexDefinesLine(const ABuild: TActiveBuild);
begin
  if ABuild.Dproj = '' then Exit;
  Writeln(ErrOutput, 'index: ' + IndexDefinesText(ABuild));
end;

{ 2.14: the "defines" of a library or folder section. }
function SectionDefineList(const AItem: TPlanSection): TArray<string>;
begin
  Result:= nil;
  if Length(AItem.Defines) = 0 then Exit;
  if AItem.Mode = smClosure then
  begin
    Writeln(ErrOutput, Format('WARNING: section %s: "defines" is for library and folder sections and is not used; the project file names the symbols of a project.', [AItem.Name]));
    Exit;
  end;
  var Bad: string;
  Result:= ReadDefines(AItem.Defines, Bad);
  if Bad <> '' then raise EArgumentException.Create(Format('section %s: "defines" holds "%s"; it takes names, or NAME=number', [AItem.Name, Bad]));
  Writeln(Format('defines: %s, from section %s', [string.Join(', ', Result), AItem.Name]));
end;

{ 2.14: the extra defines of a run over a folder or one file: typed, else those of the manifest section that owns the index, else those the
  index was built with, so that a renewal does not read other branches. --rebuild without --define drops the stored ones. }
function RunDefines(const AArgs: TArgs; const AManifest: TIndexManifest; const ADb, AStored: string): TArray<string>;
begin
  var Bad: string;
  Result:= ReadDefines(AArgs.PpDefines, Bad); { DefineRefusal has checked them }
  if (Length(Result) > 0) or (AArgs.ProjectPath <> '') then Exit;
  Result:= ReadDefines(ManifestDefines(AManifest, ADb), Bad);
  if Bad <> '' then raise EArgumentException.Create(Format('the manifest holds "%s" in "defines" of the section of this index; it takes names, or NAME=number', [Bad]));
  var From: string:= 'from the manifest section of this index';
  if (Length(Result) = 0) and not AArgs.Rebuild then
  begin
    Result:= StoredDefines(AStored);
    From  := 'as this index was built (--define changes them, --rebuild drops them)';
  end;
  if Length(Result) > 0 then Writeln(Format('defines: %s, %s', [string.Join(', ', Result), From]));
end;

// v0.45 Task 7: build one plan item into its SQLite database.
// Creates the Store + Indexer, applies filter + dedup roots, walks per mode,
// then calls ResolveUnitUseTargets. Writes a one-line summary to stdout.
// Returns True on success, False (and prints the error) on failure.
// PP-Task-9: APreprocess (default True) enables per-config directive
// resolution for this section's index. The profile is derived from the
// section's platform (library sections carry it; a closure section takes its .dproj's, else Win32)
// -- unioned with a .dproj's config defines when the section is a single-project
// closure. --no-preprocess (from index --all) passes False for a raw all-branch
// build.
{ WHAT KIND OF INDEX THIS DATABASE IS -- the owner's two-type model, 2026-09-02.

  A LIBRARY index scans every file under the folders it names. A PROJECT index
  scans only a project's members, which may span several folders and which
  deliberately exclude loose .pas files parked among them.

  Until this key existed the distinction lived ONLY in the manifest, derived at
  plan time from an include's file extension -- so a database could not say what
  it was, and `index <dir> --db <projectDb>` had nothing to refuse on. See the
  refusal in DoIndex.

  Written only after a run that COMPLETED, alongside the fingerprints, for the
  same reason they are: an interrupted run must not leave a claim about a scope
  it never finished walking.

  DECLARED further up (beside RESOLVER_FP_KEY) because Pascal needs it: the
  manifest path (index --all) stamps it several thousand lines before DoIndex
  does, and NoteIndexFreshnessOnce -- earlier still -- now READS it to decide
  which repair command to advise. }

{ INBOX 2.3: defined with DoIndex (the single-root path) but needed here too;
  forward-declared rather than moved so the fingerprint policy stays next to the
  comment that explains it. }
function ApplyIndexerFingerprint(const AStore: ISymbolStore; const AIndexer: IIndexer;
  AForceArg, ARebuild, APreprocess: Boolean; const APlatform, ACfgLimb: string;
  AResolveOnly: Boolean): Boolean; forward;
{ The other half of the fingerprint gate: called ONLY after a walk finishes.
  See CommitIndexerFingerprint's own comment for why the stamp cannot happen up
  front. }
procedure CommitIndexerFingerprint(const AStore: ISymbolStore;
  APreprocess: Boolean; const APlatform, ACfgLimb: string; AKeepRebuildMark: Boolean = False); forward;
{ What a completed --resolve-only may stamp: it walked nothing. See its own comment. }
procedure CommitAfterResolveOnly(const AStore: ISymbolStore;
  APreprocess: Boolean; const APlatform, ACfgLimb: string; const AWhat: string = 'Resolve-only'); forward;


/// <summary>
/// Expands a compile closure into the full INDEX scope of a project: the closure
/// itself, the sibling .dfm of every closure unit, the project file(s), and the
/// Markdown files directly beside the project file (text nodes, E-PARITY-GRAPHIFY), and (1.69 GDK-1)
/// the SQL scripts, .ini / .json configuration files and PDF documents directly beside it.
/// </summary>
/// <param name="AProjectFile">The .dpr/.dpk/.dproj the closure was resolved from.</param>
/// <param name="AClosureFiles">TClosureResult.Files, in closure order.</param>
/// <returns>The scope, closure order first, deduped case-insensitively.</returns>
/// <remarks>
/// TWO things TClosureResolver cannot give us, both load-bearing, both learned
/// the hard way from Loader.sqlite -- the only closure-built DB in existence
/// before this change -- measuring 84 files with dfm 0 and dpr 0, against
/// folder-built DataCopy.sqlite / TableTools.sqlite which each carry .dfm rows:
///
/// 1. THE SIBLING .dfm. The closure walks `uses` and {$I}, which reach .pas and
///    .inc only. A VCL form's .dfm is pulled in by {$R *.dfm} and is every bit as
///    much a compiled input. Without it the wizard's structure view, DFM event
///    wiring and forms-csv see ZERO forms in a project full of them and report a
///    clean result -- silence that reads as success.
///
/// 2. THE PROJECT FILE. TClosureResolver seeds FROM the .dpr and never returns
///    it (Resolve reads it, never enqueues it). But the .dpr IS the root of the
///    closure, and every `unit-not-in-dpr` finding anchors to the program file or
///    the .dproj rather than to the offending unit -- so leaving them out of scope
///    drops those findings from their own project's run.
///
/// Both arms that index a project (`index --project` and the manifest's
/// smClosure sections) call this, so the two paths cannot drift apart again.
/// Caller-supplied excludes are NOT re-applied here: a .dfm sibling belongs to a
/// unit the closure already admitted, and the project file is the closure's root.
/// </remarks>
function ExpandProjectScope(const AProjectFile: string; const AClosureFiles: TArray<string>): TArray<string>;
var
  Seen: TDictionary<string, Boolean>;
  Scope: TList<string>              ;
  F   : string                      ;
  Dfm : string                      ;

  procedure AddOnce(const APath: string);
  begin
    if APath = '' then Exit;
    if Seen.ContainsKey(LowerCase(APath)) then Exit;
    Seen.Add(LowerCase(APath), True);
    Scope.Add(APath);
  end;

  // The project SOURCE beside a .dproj: App.dproj -> App.dpr, or App.dpk for a
  // package project. Returns '' when neither is on disk.
  function SiblingProjectSource(const ADproj: string): string;
  begin
    Result:= TPath.ChangeExtension(ADproj, '.dpr');
    if TFile.Exists(Result) then Exit;
    Result:= TPath.ChangeExtension(ADproj, '.dpk');
    if TFile.Exists(Result) then Exit;
    Result:= '';
  end;

begin
  Seen:= TDictionary<string, Boolean>.Create;
  Scope:= TList<string>.Create;
  try
    for F in AClosureFiles do
    begin
      if SameText(ExtractFileExt(F), '.inc') then Continue; // lane INC: added last, below
      AddOnce(F);
      if SameText(ExtractFileExt(F), '.pas') then
      begin
        Dfm:= TPath.ChangeExtension(F, '.dfm');
        if TFile.Exists(Dfm) then AddOnce(Dfm);
        Dfm:= TPath.ChangeExtension(F, '.fmx'); { 1.69 FWREC-3: an FMX form unit's form file }
        if TFile.Exists(Dfm) then AddOnce(Dfm);
      end;
    end;

    if AProjectFile <> '' then
    begin
      var ProjAbs: string:= TPath.GetFullPath(AProjectFile);
      if SameText(ExtractFileExt(ProjAbs), '.dproj') then
      begin
        AddOnce(SiblingProjectSource(ProjAbs));
        { The .dproj itself has no registered parser today (TDelphi13Parser takes
          .pas/.dpr/.dpk/.inc), so IndexFile skips it and it contributes no row.
          It is still named as scope, deliberately: it is where the project's
          member list lives, it is a legitimate finding anchor, and the day a
          .dproj parser exists this becomes correct without another scope edit. }
        AddOnce(ProjAbs);
      end
      else if TFile.Exists(ProjAbs) then AddOnce(ProjAbs); // a bare .dpr/.dpk
      { E-PARITY-GRAPHIFY: the project's own Markdown -- every *.md directly
        beside the project file, sorted, no subfolders -- as text nodes. }
      var MdDir: string:= TPath.GetDirectoryName(ProjAbs);
      if TDirectory.Exists(MdDir) then
      begin
        var MdFiles: TArray<string>:= TDirectory.GetFiles(MdDir, '*.md', TSearchOption.soTopDirectoryOnly);
        TArray.Sort<string>(MdFiles);
        for var MdFile in MdFiles do
          if SameText(ExtractFileExt(MdFile), '.md') then AddOnce(MdFile); { the mask also matches *.mdx }
        { 1.69 GDK-1: SQL scripts, configuration files and PDFs beside the project file, same rule (sorted per
          extension, no subfolders). A .sql parses as SQL (its tables become sql_table symbols); the others are
          text nodes (DRagLint.Parser.TextDoc). The exact-extension check drops what a 3-letter mask also matches. }
        var DocExts: TArray<string>:= ['.sql', '.ini', '.json', '.pdf'];
        for var DocExt in DocExts do
        begin
          var DocFiles: TArray<string>:= TDirectory.GetFiles(MdDir, '*' + DocExt, TSearchOption.soTopDirectoryOnly);
          TArray.Sort<string>(DocFiles);
          for var DocFile in DocFiles do
            if SameText(ExtractFileExt(DocFile), DocExt) then AddOnce(DocFile);
        end;
      end;
    end;

    { Lane INC: include files LAST, after every host (the program file too), so
      the indexer has seen each includer's include site -- and parses the .inc
      under that host's defines -- before it reaches the .inc itself. }
    for F in AClosureFiles do
      if SameText(ExtractFileExt(F), '.inc') then AddOnce(F);

    Result:= Scope.ToArray;
  finally
    Scope.Free;
    Seen.Free;
  end; // try
end; // function

/// <summary>Drops the documents beside a project file (.md, .sql, .ini, .json, .pdf) that an exclude glob names.</summary>
/// <param name="AScope">The result of ExpandProjectScope.</param>
/// <param name="AExclude">--exclude plus the manifest's global and section `exclude`; matched, like a folder walk
/// does, against the file name, and also against the full path.</param>
/// <returns>AScope without the named documents, order kept.</returns>
/// <remarks>MASK-169. A compile-closure unit is never dropped: an exclude glob only marks it stale (owner OQ4). An already
/// indexed document that is dropped here leaves the index through the out-of-scope eviction of the same run.</remarks>
function DropExcludedDocs(const AScope, AExclude: TArray<string>): TArray<string>;
begin
  if Length(AExclude) = 0 then Exit(AScope);
  Result:= [];
  for var F: string in AScope do
  begin
    var IsDoc: Boolean:= IsTextDocExt(ExtractFileExt(F)) or SameText(ExtractFileExt(F), '.sql');
    if not (IsDoc and (TGlob.MatchesAny(ExtractFileName(F), AExclude) or TGlob.MatchesAny(F, AExclude))) then Result:= Result + [F];
  end;
end;

/// <summary>The exclude globs the manifest gives a database: the global ones plus those of the section that owns it.</summary>
/// <param name="AManifest">The manifest the run loaded.</param>
/// <param name="ADb">The DB the run writes.</param>
/// <returns>The global globs alone for a DB no section owns.</returns>
function ManifestExcludesFor(const AManifest: TIndexManifest; const ADb: string): TArray<string>;
begin
  Result:= AManifest.GlobalExclude;
  for var Sec: TIndexSection in AManifest.Sections do
    if (Sec.Source <> 'registry-libraries') and SameText(ExpandFileName(ExpandSectionDb(AManifest, Sec)), ExpandFileName(ADb)) then
      Result:= Result + Sec.Exclude;
end;

/// <summary>True when an expanded project scope holds at least one file the
/// indexer can actually parse, i.e. anything other than the bare .dproj
/// anchor.</summary>
/// <param name="AScope">The result of ExpandProjectScope. An empty array
/// answers False.</param>
/// <returns>True when the scope would contribute at least one row to the
/// index.</returns>
/// <remarks>
/// THE DISTINCTION BOTH INDEX ARMS GUARD ON, and it is not the one they used to
/// guard on. They tested Length(CR.Files) -- the PROJECT-LOCAL closure -- and
/// treated 0 as a hard failure. That is right for a .dproj that is missing,
/// unparseable, or names a program file which is not on disk. It is WRONG for a
/// single-file program whose `uses` names only library units: its project-local
/// closure is empty BY CONSTRUCTION (every unit it names belongs in
/// library-Win32/Win64.sqlite), yet its scope -- the program file, which
/// ExpandProjectScope always contributes -- is a perfectly legitimate index of
/// one file. Real casualties, both reported 0 files and FAILED their manifest
/// section: OCRPDF-App (a bare .dpr over System.SysUtils/IOUtils/Winapi.Windows)
/// and ORM3-TestCachedUpdates (a .dproj whose only member is its MainSource).
///
/// Testing Length(scope) instead would be a hole rather than a fix: for a
/// .dproj ExpandProjectScope names the .dproj itself unconditionally, so a
/// missing or member-less .dproj still yields a scope of one and would sail
/// past. The .dproj is also the ONE entry no parser claims (see
/// ExpandProjectScope's remarks: it is named as a finding anchor, not as
/// content), which is exactly why excluding it here is both the parse test and
/// the failure test. Should a .dproj parser ever be registered, this predicate
/// must be revisited along with that comment.
/// </remarks>
function ScopeHasIndexableFile(const AScope: TArray<string>): Boolean;
var
  F: string;
begin
  for F in AScope do
    if not SameText(ExtractFileExt(F), '.dproj') then Exit(True);
  Result:= False;
end; // function

{ How many paths a sweep report prints before it stops counting out loud. A
  sweep over the shared Library corpora can name six figures of files, and a
  preview nobody can scroll is not a preview: the COUNT is the number an
  operator decides on, the sample only has to make the list recognisable. }
const
  SWEEP_SAMPLE_MAX = 20;

/// <summary>Prints a sweep's paths under an already-printed headline: at most
///  SWEEP_SAMPLE_MAX of them, then a "... and N more" tail.</summary>
/// <param name="APaths">The removed -- or, for a dry look, would-be-removed --
///  paths. Empty prints nothing.</param>
/// <param name="AIndent">Leading whitespace, so the manifest arm's per-section
///  indentation and the single-root arm's flush output both read correctly.</param>
/// <remarks>Shared by prune and eviction, real and dry, so the four reports
///  cannot drift into four different shapes.</remarks>
procedure PrintSweepSample(const APaths: TArray<string>; const AIndent: string);
var
  i: Integer;
begin
  for i:= 0 to High(APaths) do
  begin
    if i >= SWEEP_SAMPLE_MAX then
    begin
      Writeln(Format('%s... and %d more', [AIndent, Length(APaths) - SWEEP_SAMPLE_MAX]));
      Break;
    end;
    Writeln(AIndent, APaths[i]);
  end;
end; // procedure

/// <summary>Prints the scan scope of an index run -- the compile closure or the
///  resolved library folders -- under its already-printed headline.</summary>
/// <param name="APaths">The scope entries, in walk order.</param>
/// <param name="AFull">True under --dry-run: every entry is printed, because
///  there the list IS the answer (and run_index_project_scope.ps1 parses it).</param>
/// <remarks>A real run caps the list at SWEEP_SAMPLE_MAX. The uncapped listing
///  printed all 2,249 paths of a project closure before every incremental run
///  -- over 100k tokens of output for an agent that only needed the summary
///  lines at the end -- so the count stays, the sample makes the scope
///  recognisable, and --dry-run is named as the way to see all of it.</remarks>
procedure PrintScopeListing(const APaths: TArray<string>; AFull: Boolean);
begin
  if AFull then
  begin
    for var P: string in APaths do Writeln('  ', P);
    Exit;
  end;
  PrintSweepSample(APaths, '  ');
  if Length(APaths) > SWEEP_SAMPLE_MAX then
    Writeln(Format('  (--dry-run lists all %d)', [Length(APaths)]));
end; // procedure

{ PER-FILE ISOLATION -- index one file, surviving a failure in it.

  The two index paths disagreed about whether a parse failure is fatal, and that
  disagreement, not the parse failure itself, is what produced the worst outcome
  this project has had. The folder walk (Indexer.WalkAndIndex) wraps every
  IndexFile in a try/except and prints SKIP; the project-closure loop below did
  not. So the SAME bad file -- PDFlibStampAnnot.pas, whose 810-operand
  concatenation chain overflowed the parser's recursive Walk -- was a survivable
  SKIP with exit 0 through one path, and a fatal 0xC0000005 through the other.

  The fatal arm was the damaging one precisely because it looked fine: no FATAL
  line, no ERROR line, and a DB that passed every health check while holding 0
  call_edges, so find-callers / reverse-calltree / butterfly and every
  edge-based lint rule silently answered nothing on the flagship project.

  ANY recursion ceiling is eventually exceeded by some input; the MAXSTACKSIZE
  directive raised this one by roughly 46x and an iterative Walk will raise it
  further, but neither makes a corpus safe. Isolation is what makes exceeding it
  survivable, which is why this is the primary fix and the stack work is only
  the mitigation. (The directive is named without its braces on purpose: written
  in full inside a brace comment it TERMINATES the comment and breaks the
  build.)

  Deliberately does NOT fail the section, matching the folder walk exactly: one
  unparseable file out of hundreds should cost that file, not the index. The
  SKIP line is the record, and it goes to the same place the walk's does. }
type
  /// <summary>Prints a periodic "still running" line for a long resolve stage
  /// until it is stopped.</summary>
  /// <remarks>
  /// <para>Exists because the post-parse phase is the ONLY part of an index run
  /// with no natural per-item output: the file walk prints a line per file, and
  /// then the four cross-unit resolve passes print nothing for as long as they
  /// take. Measured 2026-09-08 on a full library re-parse: 62 minutes of total
  /// silence -- 17% of a 6-hour run -- during which the process was at 99% CPU
  /// and indistinguishable from a hang.</para>
  /// <para>A stage announcement alone answers "what is it doing"; it does NOT
  /// answer "is it still alive" once the stage has been running for an hour.
  /// This does, and it is deliberately coarse -- one line a minute, not per
  /// item. The resolve passes have no cheap denominator to report a percentage
  /// against, so elapsed time is the honest signal.</para>
  /// <para>Thread-safety: Stage stops and JOINS this thread before printing its
  /// own completion line, so the beat never races the frame around it. It CAN
  /// race the pass itself: the storage layer writes from the owning thread
  /// mid-pass (`resolve: calls ... starting WHOLE-DB pass`, and the `N file(s)
  /// WITHHELD` notice), so a beat landing in the same instant could interleave.
  /// Unlocked deliberately -- the alternative is a lock reaching into the
  /// storage layer's every write, and at one beat a minute against a handful of
  /// mid-pass lines the exposure is a garbled line, not lost information.
  /// Measured on a 200-unit corpus at a 1 ms interval: 38 beats, none shredded.
  /// If mid-pass output ever becomes chatty, revisit this.</para>
  /// </remarks>
  TStageHeartbeat = class(TThread)
  private
    FLabel : string;
    FIndent: string;
    FWatch : TStopwatch;
    FStop  : TEvent;
    FLastN : Int64;
    FLastAt: UInt64;
    FLastStep: string;
    FSeq    : Int64;
    FMovedAt: UInt64;
    FWarnAt : UInt64;
    /// <summary>The ", step N of M, R/s" tail of a beat line, from the status record.</summary>
    /// <returns>'' when the current step has reported no counter.</returns>
    function ProgressSuffix: string;
    /// <summary>The progress test, run once a beat: prints a LOW MEMORY or NO PROGRESS reason line, and
    /// ends the process when --stall-exit-min is armed and the counter has stood still that long.</summary>
    /// <remarks>Progress means the status record's Seq moved, never that this timer ran: a heartbeat
    /// proves only that its own thread is alive. A stage whose counter moves is never stopped, however
    /// slow and however short memory is. Off by default: without the flag it only prints.</remarks>
    procedure CheckStall;
    /// <summary>Reports one beat that raised, and swallows anything the report itself raises.</summary>
    /// <param name="E">The exception the beat body raised; owned by the except block that passes it.</param>
    procedure BeatFailed(E: Exception);
  protected
    procedure Execute; override;
  public
    constructor Create(const AIndent, ALabel: string);
    destructor Destroy; override;
    /// <summary>Signals the beat to stop and waits for it to finish.</summary>
    procedure StopAndWait;
  end;

const
  { One line a minute. Long enough that a 20-second stage stays silent (nothing
    to say), short enough that an operator watching a multi-hour pass never
    waits more than a minute for proof of life. }
  STAGE_HEARTBEAT_DEFAULT_MS = 60000;
  { TEST SEAM, and it earns its keep. A heartbeat whose interval is only ever 60
    s cannot be exercised by any test that finishes in less than a minute, so it
    would ship unverified -- and a heartbeat that never fires is indistinguishable
    from the silence it exists to break. Overriding this is the only way a runner
    can prove the beat actually beats. Undocumented in --help on purpose: it is a
    test hook, not a feature. }
  STAGE_HEARTBEAT_ENV = 'DRAGLINT_STAGE_HEARTBEAT_MS';
  { Minutes a counter may stand still before a warning. Longer than any counter-less step measured on a
    library index (purity fixpoint, facts-inherited: under 13 minutes). }
  STAGE_MS_PER_SECOND         = 1000;
  STAGE_MS_PER_MINUTE         = 60000;
  STAGE_BYTES_PER_MB          = 1024 * 1024;
  STAGE_STALL_WARN_MINUTES    = 15;
  STAGE_STALL_WARN_DEFAULT_MS = STAGE_STALL_WARN_MINUTES * STAGE_MS_PER_MINUTE;
  STAGE_STALL_WARN_ENV        = 'DRAGLINT_STAGE_STALL_WARN_MS';   { test seam, as above }
  STAGE_STALL_EXIT_ENV        = 'DRAGLINT_STAGE_STALL_EXIT_MS';   { test seam: --stall-exit-min in ms }
  STAGE_AVAIL_PHYS_ENV        = 'DRAGLINT_TEST_AVAIL_PHYS_MB';    { test seam: pretend free RAM }
  STAGE_BEAT_RAISE_ENV        = 'DRAGLINT_TEST_BEAT_RAISE_ONCE';  { test seam: '1' = the first beat raises }
  STAGE_CRITICAL_FREE_MB      = 512;
  { Short of memory, a standing counter is given a quarter of the armed limit. }
  STAGE_LOWMEM_LIMIT_DIVISOR  = 4;
  EXIT_STAGE_STALLED          = 8; { --stall-exit-min: no progress for the limit }
  EXIT_STAGE_STALLED_LOWMEM   = 9; { the same, with free RAM under STAGE_CRITICAL_FREE_MB }

/// <summary>The heartbeat interval in ms -- the env override when set to a
/// positive integer, otherwise one minute.</summary>
function StageHeartbeatMs: Cardinal;
var
  V: string;
  N: Integer;
begin
  Result:= STAGE_HEARTBEAT_DEFAULT_MS;
  V:= GetEnvironmentVariable(STAGE_HEARTBEAT_ENV);
  if (V <> '') and TryStrToInt(V, N) and (N > 0) then Result:= Cardinal(N);
end;

constructor TStageHeartbeat.Create(const AIndent, ALabel: string);
begin
  inherited Create(False);
  FreeOnTerminate:= False;
  FIndent:= AIndent;
  FLabel := ALabel;
  FWatch := TStopwatch.StartNew;
  FStop  := TEvent.Create(nil, True, False, '');
end;

destructor TStageHeartbeat.Destroy;
begin
  FStop.Free;
  { dl:ok inherited-bare -- the standard destructor idiom. A bare `inherited` in
    a destructor is the ONLY correct form: naming Destroy explicitly would call
    it non-virtually and skip TThread's own teardown. }
  inherited;
end;

function TStageHeartbeat.ProgressSuffix: string;
var
  B   : TEngineBeat;
  Tick: UInt64;
begin
  B   := BeatSnapshot;
  Tick:= GetTickCount64;
  Result:= '';
  { 148 IX: a step other than the stage's own label is named even before it counts anything, so a
    stream counting its rows says "<step> (counting rows) 0" instead of nothing. }
  if (B.Step <> '') and ((B.N > 0) or (B.Total > 0) or not SameStr(B.Step, FLabel)) then
  begin
    Result:= ', ' + B.Step + ' ' + IntToStr(B.N);
    if B.Total > 0 then Result:= Result + ' of ' + IntToStr(B.Total);
    if SameStr(B.Step, FLastStep) and (Tick > FLastAt) then
      Result:= Result + Format(', %.0f/s', [(B.N - FLastN) * STAGE_MS_PER_SECOND / (Tick - FLastAt)]);
  end;
  FLastStep:= B.Step;
  FLastN   := B.N;
  FLastAt  := Tick;
end;

procedure TStageHeartbeat.CheckStall;
var
  B        : TEngineBeat;
  Mem      : TMemoryStatusEx;
  Tick     : UInt64;
  Stalled  : UInt64;
  AvailMb  : Int64;
  TotalMb  : Int64;
  Low      : Boolean;
  WarnMs   : Int64;
  ExitMs   : Int64;
  Where    : string;
  Text     : string;
begin
  B   := BeatSnapshot;
  Tick:= GetTickCount64;
  if B.Seq <> FSeq then
  begin
    FSeq    := B.Seq;
    FMovedAt:= Tick;
    FWarnAt := 0;
  end;
  Stalled:= Tick - FMovedAt;
  Mem:= Default(TMemoryStatusEx);
  Mem.dwLength:= SizeOf(Mem);
  GlobalMemoryStatusEx(Mem);
  AvailMb:= StrToInt64Def(GetEnvironmentVariable(STAGE_AVAIL_PHYS_ENV), Int64(Mem.ullAvailPhys div STAGE_BYTES_PER_MB));
  TotalMb:= Int64(Mem.ullTotalPhys div STAGE_BYTES_PER_MB);
  Low    := AvailMb < STAGE_CRITICAL_FREE_MB;
  Where  := if B.Step = '' then FLabel else B.Step;
  Where  := Where + ' ' + IntToStr(B.N) + if B.Total > 0 then ' of ' + IntToStr(B.Total) else '';
  Where  := Where + WriteLockWaitText;
  if Low then
  begin
    Writeln(Format('%sstage: %s -- LOW MEMORY: %d MB free of %d MB, at %s', [FIndent, FLabel, AvailMb, TotalMb, Where]));
    Flush(Output);
  end;
  WarnMs:= StrToInt64Def(GetEnvironmentVariable(STAGE_STALL_WARN_ENV), STAGE_STALL_WARN_DEFAULT_MS);
  if (Stalled >= UInt64(WarnMs)) and ((FWarnAt = 0) or (Tick - FWarnAt >= UInt64(WarnMs))) then
  begin
    FWarnAt:= Tick;
    Writeln(Format('%sstage: %s -- NO PROGRESS for %d s at %s (seq %d); %d MB free of %d MB',
      [FIndent, FLabel, Stalled div STAGE_MS_PER_SECOND, Where, B.Seq, AvailMb, TotalMb]));
    Flush(Output);
  end;
  ExitMs:= StrToInt64Def(GetEnvironmentVariable(STAGE_STALL_EXIT_ENV), Int64(GStageStallExitMin) * STAGE_MS_PER_MINUTE);
  if ExitMs <= 0 then Exit;
  if Low then ExitMs:= ExitMs div STAGE_LOWMEM_LIMIT_DIVISOR;
  if Stalled < UInt64(ExitMs) then Exit;
  Text:= Format('%sstage: %s -- STALLED: no progress for %d s at %s (seq %d), %d MB free of %d MB; exiting with code %d. ' +
    'The open transaction rolls back. The parse survives: the next plain index skips the files already parsed and re-derives the edges.',
    [FIndent, FLabel, Stalled div STAGE_MS_PER_SECOND, Where, B.Seq, AvailMb, TotalMb,
     if Low then EXIT_STAGE_STALLED_LOWMEM else EXIT_STAGE_STALLED]);
  Writeln(Text);
  Flush(Output);
  Writeln(ErrOutput, Text);
  Flush(ErrOutput);
  { ExitProcess, not Halt: this is not the main thread, and finalization would race the pass that is
    still running on it. SQLite recovers the open transaction exactly as after a kill. }
  ExitProcess(if Low then EXIT_STAGE_STALLED_LOWMEM else EXIT_STAGE_STALLED);  // dl:ok halt-in-library@1989 -- REVIEWED 2026-11-04: the opt-in --stall-exit-min contract is exactly this exit; the CLI is the process's owner
end;

procedure TStageHeartbeat.Execute;
var
  Elapsed  : Double;
  RaiseOnce: Boolean;
begin
  FMovedAt:= GetTickCount64;
  RaiseOnce:= GetEnvironmentVariable(STAGE_BEAT_RAISE_ENV) = '1';
  { WaitFor, not Sleep: a stage that finishes in 3 s must not keep the process
    alive for the rest of the minute waiting to say so. }
  while FStop.WaitFor(StageHeartbeatMs) = wrTimeout do
  begin
    { 148 IX (wave-147 B5: one LOW MEMORY line, then 2 h 43 m of silence): an exception here --
      EOutOfMemory in Format / Writeln -- used to end the thread silently (TThread keeps it in
      FatalException), so "no beat" could mean "dead beat". Catch, say so, keep beating.
      Guard: DLTester DLT.T4as3.StageBeatSurvivesGuard. }
    try
      if RaiseOnce then
      begin
        RaiseOnce:= False;
        raise EInvalidOpException.Create('test seam ' + STAGE_BEAT_RAISE_ENV);
      end;
      Elapsed:= FWatch.Elapsed.TotalSeconds;
      { %.2d, NOT %02d. Delphi's Format reads the 0 as part of the WIDTH and pads
        with spaces, so %02d yields '0m 0s'; zero-padding is the PRECISION form.
        Caught by the runner asserting the rendered shape rather than merely that
        a beat occurred. }
      Writeln(Format('%sstage: %s -- still running, %dm%.2ds elapsed%s',
        [FIndent, FLabel, Trunc(Elapsed) div SecsPerMin, Trunc(Elapsed) mod SecsPerMin, ProgressSuffix + WriteLockWaitText]));
      Flush(Output);
      CheckStall;
    except
      on E: Exception do BeatFailed(E);
    end;
  end;
end;

procedure TStageHeartbeat.BeatFailed(E: Exception);
begin
  try
    Writeln(FIndent + 'stage: ' + FLabel + ' -- heartbeat line failed (' + E.ClassName + ': ' + E.Message +
      '); the beat continues');
    Flush(Output);
  except
    { Nothing left to report with: the next beat tries again. }
  end;
end;

procedure TStageHeartbeat.StopAndWait;
begin
  FStop.SetEvent;
  WaitFor;
end;

/// <summary>Runs one resolve pass, announcing it before it starts and timing it
/// when it ends.</summary>
/// <param name="AIndent">Leading whitespace, so a line matches the indentation
/// its call site already uses.</param>
/// <param name="ALabel">The stage's name, e.g. 'calls'. Named individually and
/// not as one blanket "resolving" line, because WHICH pass is slow is the
/// question that matters -- the call pass is ~99% of this phase (2,252 s
/// against ~21 s for the other three together on a library corpus).</param>
/// <param name="AProc">The pass itself.</param>
/// <remarks>Announces BEFORE running, and flushes: a line buffered until the
/// stage completes would report the silence rather than break it. Exceptions
/// propagate unchanged -- the heartbeat is stopped in a finally so a failing
/// pass cannot leave a thread beating over the error message.</remarks>
{ INCR18 CLOSURE CACHE: TClosureScan (the walk's view) <-> TClosureCacheRow (the
  store's row). Lists are joined with '|' -- no unit name, Windows path or
  recorded include name holds one (TClosureResolver refuses to record a name
  that does) -- and a dependency per LF-terminated line. A stored row that does
  not split back into whole dependencies is left out: its unit is scanned again. }
const
  CLOSURE_LIST_SEP   = '|';
  CLOSURE_LINE_SEP   = #10;
  CLOSURE_DEP_FIELDS = 5;
  CLOSURE_DEP_NAME   = 0;
  CLOSURE_DEP_BASE   = 1;
  CLOSURE_DEP_PATH   = 2;
  CLOSURE_DEP_SIZE   = 3;
  CLOSURE_DEP_MTIME  = 4;

function ClosureScansOf(const ARows: TArray<TClosureCacheRow>): TArray<TClosureScan>;
var
  List : TList<TClosureScan>;
  Scan : TClosureScan;
  Lines: TArray<string>;
  Parts: TArray<string>;
  Whole: Boolean;
begin
  List:= TList<TClosureScan>.Create;
  try
    for var Row: TClosureCacheRow in ARows do
    begin
      Scan:= Default(TClosureScan);
      Scan.Path     := Row.Path;
      Scan.Size     := Row.Size;
      Scan.MTime    := Row.MTime;
      Scan.UsesList := Row.UsesText.Split([CLOSURE_LIST_SEP], TStringSplitOptions.ExcludeEmpty);
      Scan.Includes := Row.IncludesText.Split([CLOSURE_LIST_SEP], TStringSplitOptions.ExcludeEmpty);
      Scan.Cacheable:= True;
      Lines:= Row.DepsText.Split([CLOSURE_LINE_SEP], TStringSplitOptions.ExcludeEmpty);
      SetLength(Scan.Deps, Length(Lines));
      Whole:= True;
      for var I: Integer:= 0 to High(Lines) do
      begin
        Parts:= Lines[I].Split([CLOSURE_LIST_SEP]);
        Whole:= (Length(Parts) = CLOSURE_DEP_FIELDS)
          and TryStrToInt64(Parts[CLOSURE_DEP_SIZE], Scan.Deps[I].Size)
          and TryStrToInt64(Parts[CLOSURE_DEP_MTIME], Scan.Deps[I].MTime);
        if not Whole then Break;
        Scan.Deps[I].Name   := Parts[CLOSURE_DEP_NAME];
        Scan.Deps[I].BaseDir:= Parts[CLOSURE_DEP_BASE];
        Scan.Deps[I].Path   := Parts[CLOSURE_DEP_PATH];
      end;
      if Whole then List.Add(Scan);
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

function ClosureCacheRowsOf(const AScans: TArray<TClosureScan>): TArray<TClosureCacheRow>;
var
  Deps: TStringBuilder;
begin
  SetLength(Result, Length(AScans));
  Deps:= TStringBuilder.Create;
  try
    for var I: Integer:= 0 to High(AScans) do
    begin
      Result[I].Path        := AScans[I].Path;
      Result[I].Size        := AScans[I].Size;
      Result[I].MTime       := AScans[I].MTime;
      Result[I].Cacheable   := AScans[I].Cacheable;
      Result[I].UsesText    := string.Join(CLOSURE_LIST_SEP, AScans[I].UsesList);
      Result[I].IncludesText:= string.Join(CLOSURE_LIST_SEP, AScans[I].Includes);
      Deps.Clear;
      for var D: TClosureDep in AScans[I].Deps do
        Deps.Append(D.Name).Append(CLOSURE_LIST_SEP).Append(D.BaseDir).Append(CLOSURE_LIST_SEP).Append(D.Path)
          .Append(CLOSURE_LIST_SEP).Append(D.Size).Append(CLOSURE_LIST_SEP).Append(D.MTime).Append(CLOSURE_LINE_SEP);
      Result[I].DepsText:= Deps.ToString;
    end;
  finally
    Deps.Free;
  end;
end;

procedure Stage(const AIndent, ALabel: string; AProc: TProc);
var
  T0  : TStopwatch;
  Beat: TStageHeartbeat;
begin
  Writeln(Format('%sstage: %s -- started %s', [AIndent, ALabel, FormatDateTime('hh:nn:ss', NowLocal)]));
  Flush(Output);
  T0  := TStopwatch.StartNew;
  TestGate('stage-' + ALabel); { test seam: a run that is stopped at the begin of any stage }
  BeatStep(ALabel); { a stage without counters must not show the previous stage's step and N }
  Beat:= TStageHeartbeat.Create(AIndent, ALabel);
  try
    AProc();
  finally
    Beat.StopAndWait;
    Beat.Free;
  end;
  Writeln(Format('%sstage: %s -- done in %.1fs', [AIndent, ALabel, T0.Elapsed.TotalSeconds]));
  Flush(Output);
end;

/// <summary>The calls pass, with the full edge clear a stale resolver or --resolve-only asks for
/// done INSIDE the pass's own transaction (1.41 IDX-HALFREAD; 1.42 CALLSLOW: no outer batch).</summary>
/// <param name="AStore">The writer store of this run; must not be nil.</param>
/// <param name="AClearFirst">True = drop every call edge and refs.symbol_id first (ClearCallEdges).</param>
/// <param name="ALibs">Extra (library) stores for ResolveCallTargets.</param>
/// <remarks>The clear used to run in AUTOCOMMIT before the pass, so for the whole pass (~37 min on a
/// 2 GB index) every reader saw ZERO resolved refs. The pass now clears inside its own transaction, so
/// readers keep the previous complete edges until one COMMIT, and a pass that raises rolls the clear
/// back too. NOT by wrapping the pass in the store's batch: that made its transaction a SAVEPOINT and
/// every row write quadratic (see ISymbolStore.ResolveCallTargets). Guards
/// DLTester DLT.T2f1.IndexHalfreadGuard (HR1/HR2), DLTester DLT.T2a3.CallsPassNoSavepoint.
/// <para>1.69 L-CTRLPIPE: a maintenance stand-down taken inside the pass (EStandDownTaken, after the pass's
/// rollback) ends the run here through BatchStandDownExit -- exit CONTROL_EXIT_STOOD_DOWN, previous edges
/// kept, resolver stamp cleared. Test: DLTester area v169cli168a T2.</para></remarks>
procedure ResolveCallsClearingFirst(const AStore: ISymbolStore; AClearFirst: Boolean;
  const ALibs: TArray<ISymbolStore>);
begin
  { Test seam (DLTester DLT.T4cs2.IndexKillResolveGuard): holds every run here, so a real kill lands before the pass commits. }
  var StartDelayMs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_CALLS_START_DELAY_MS'), 0);
  if StartDelayMs > 0 then TThread.Sleep(StartDelayMs);
  { 2.12: a run that ends between this pass and the end of the dispatch stage leaves no resolver stamp, so the next one repeats
    both. A changed file already took the stamp away (InstallIndexStandDownGate); a changed library alone did not, and the pass
    itself writes down the new library. Every way to the end of a run stamps again. }
  AStore.SetMetaValue(RESOLVER_FP_KEY, '');
  TestGate('calls'); { test seam (v312speed, v312tails): a lock taken here is met inside the stage }
  try
    AStore.ResolveCallTargets(ALibs, AClearFirst);
  except
    on EStandDownTaken do
    begin
      { 1.69 L-CTRLPIPE: the pass rolled its transaction back; close the store and end the run (exit 4). }
      BatchStandDownExit(AStore as TObject);
      raise;
    end;
  end;
end;

/// <summary>Runs the post-walk LINK stages, in their one valid order:
/// uses-targets, ancestry, facts-inherited, helpers, prop-types.</summary>
/// <param name="AIndent">Leading whitespace for the stage lines (see Stage).</param>
/// <param name="AStore">The store the walk just wrote; must not be nil.</param>
/// <param name="AIndexer">The indexer that parsed THIS run; must not be nil. Its
/// held unclassified names are what facts-inherited resolves, so it must be
/// the same instance that ran the walk.</param>
/// <remarks>THE ONLY COPY of this list (B-24). Every site that re-parses files
/// into an index -- DoIndex, BuildPlanItem (index --all), IndexDictionary and
/// the reconcile-project --db heal -- calls it; the call and purity stages
/// stay at the sites because each gates them differently. Four hand-copied
/// lists drifted: the reconcile heal had no facts-inherited, so a healed unit
/// lost every inherited field from reads_fields / writes_fields and kept that
/// loss through later incremental runs (its files row was fresh). Pinned by
/// DLTester DLT.T4e5.IndexStageListFactsInherited.
/// facts-inherited needs RESOLVED ancestry (v23, spec F2), and a run that
/// parsed nothing makes it a no-op (F7).</remarks>
{ 2.2 LSPS7P (S7): the lsp-edges stage -- binds, from the typefacts sidecar beside ADbPath, the call sites the DL resolver
  left unbound (DRagLint.Index.LspEdges.ApplyLspEdges). Absent sidecar: one skip line, nothing written, so an index
  without facts is today's index. A sidecar of another schema is a warning, never a failed index. }
procedure RunLspEdgeStage(const AIndent: string; const AStore: ISymbolStore; const ADbPath: string);
begin
  var FactsPath: string:= TypeFactsPathFor(ADbPath);
  if not FileExists(FactsPath) then
  begin
    Writeln(AIndent + 'stage: lsp-edges -- skipped, no typefacts sidecar.');
    Exit;
  end;
  Stage(AIndent, 'lsp-edges',
    procedure
    var
      Counts: TLspEdgeCounts;
    begin
      try
        ApplyLspEdges((AStore as TSQLiteSymbolStore).GetConnection, FactsPath, Counts);
        Writeln(AIndent + LspEdgeSummary(Counts));
      except
        on E: ETypeFactsStore do Writeln(ErrOutput, 'WARNING: lsp-edges: ' + E.Message + '; no lsp edge written.');
      end;
    end);
end;
procedure RunLinkStages(const AIndent: string; const AStore: ISymbolStore; const AIndexer: IIndexer);
begin
  AStore.RelinkCompilerFindings; { 2.20: --rebuild took the file from each of them }
  Stage(AIndent, 'uses-targets',    procedure begin AStore.ResolveUnitUseTargets; end);
  Stage(AIndent, 'ancestry',        procedure begin AStore.ResolveAncestry; end); { v11 (M1): link class/interface heritage cross-unit }
  var Marker   := AStore.GetMetaValue(PROP_TYPES_META_KEY);
  var FormatOk := Marker.StartsWith(PROP_TYPES_FORMAT + ';');
  { 2.1 FACTSPEED3: facts-inherited and prop-types climb class chains through GetTransitiveAncestors, one
    type_ancestors query per hop; after the ancestry stage nothing below writes type_ancestors, so one in-memory
    copy serves all three stages. Skipped when no file was parsed and prop-types is skipped too (nothing climbs). }
  { 2.20: a run that was stopped after it stored its files left no resolver stamp. This one may parse nothing, and the
    bare properties of those files still wait for their types. }
  var Moved: Boolean:= (AIndexer.ParsedFiles > 0) or (AStore.GetMetaValue(RESOLVER_FP_KEY) = '');
  var Bulk: Boolean:= Moved or not FormatOk;
  if Bulk then AStore.BeginAncestorBulk;
  try
  Stage(AIndent, 'facts-inherited', procedure begin AIndexer.ApplyInheritedFieldFacts; end);
  Stage(AIndent, 'helpers',         procedure begin AStore.ResolveHelpers; end);  { v15: link record/class helper targets cross-unit }
  { 2026-10-29: store the declared type of every bare re-published property
    ('published property Text;') so hover / the read-only LSP / library DBs
    need no runtime climb. Needs resolved ancestry, so it runs last. An index
    built before this pass existed is filled by its next plain `index` run.
    The marker is '<format>;<unix time the last pass started>'. A matching
    format on a run that parsed nothing skips the stage; a run that parsed
    re-checks only the bare rows its changes can affect (files parsed since
    that time, and same-named rows of the properties they declare); no marker
    or another format re-checks every bare row. }
  var Since: Int64:= 0;
  if FormatOk then Since:= StrToInt64Def(Copy(Marker, Length(PROP_TYPES_FORMAT) + 2, MaxInt), 0);
  if not Moved and FormatOk then
    Writeln(AIndent + 'stage: prop-types -- skipped, no file changed and this index already holds the filled types.')
  else
    Stage(AIndent, 'prop-types', procedure
      var
        S    : TPropTypeFillStats;
        Start: Int64;
      begin
        Start:= NowUnixUtc;
        S:= FillBarePropertyTypes(AStore, Since);
        AStore.SetMetaValue(PROP_TYPES_META_KEY, PROP_TYPES_FORMAT + ';' + IntToStr(Start));
        Writeln(Format('%s  prop-types: %d bare re-publication(s), %d filled, %d unresolved, %d bridged',
                       [AIndent, S.Candidates, S.Filled, S.Unresolved, S.Bridged]));
      end);
  finally
    if Bulk then AStore.EndAncestorBulk;
  end;
end;

{ 1.71 PARWALK: extraction threads for an index walk: DRAGLINT_INDEX_WORKERS (set by --workers), default 1: more than one
  also puts the process on the Windows heap, and there the resolve pass takes longer than the workers save (2.10: +16 % CPU on 1155 files).
  TIndexer.SetWorkers caps it to the logical processors - 2. }
function IndexWorkersSetting: Integer;
begin
  Result:= StrToIntDef(GetEnvironmentVariable(INDEX_WORKERS_ENV), 1);
  if Result <= 1 then Exit(1);
  var Note: string;
  Result:= FittingIndexWorkers(Result, TThread.ProcessorCount, FreeMemoryMB, Note);
  if Note <> '' then Writeln(ErrOutput, Note);
end;

function IndexWorkersRefusal(const AArgs: TArgs): string;
begin
  var Said: string:= GetEnvironmentVariable(INDEX_WORKERS_ENV); { --workers has set it }
  var Count: Integer;
  if (Said = '') or TryStrToInt(Said, Count) and (Count >= 1) then Exit('');
  Result:= Format('ERROR: index: %s "%s": a whole number from 1 is expected (the number of threads that read files). Nothing was indexed.',
    [if AArgs.WorkersText <> '' then '--workers' else INDEX_WORKERS_ENV, Said]);
end;

function FittingIndexWorkers(AAsked, AProcessors: Integer; AFreeMB: Int64; out ANote: string): Integer;
const
  FREE_PROCESSORS = 2;
  RESERVE_MB      = 2048; { as lint-all --jobs: for the writer, its queue and the rest of the computer }
  WORKER_MB       = 128;  { measured on 662 files: 20 to 50 MB each; a unit of some MB takes more }
  MOST_32         = 8;    { 2.16: each thread takes 64 MB of addresses for its stack }
begin
  ANote := '';
  var Why: string:= Format('this computer has %d logical processors, %d stay free', [AProcessors, FREE_PROCESSORS]);
  Result:= Min(AAsked, AProcessors - FREE_PROCESSORS);
  {$IFDEF CPU32BITS}
  if Result > MOST_32 then
  begin
    Result:= MOST_32;
    Why:= 'the 32-bit engine has no addresses for more';
  end;
  {$ENDIF}
  var ByMemory: Int64:= (AFreeMB - RESERVE_MB) div WORKER_MB;
  if Result > ByMemory then
  begin
    Result:= ByMemory;
    Why:= Format('%d MB of memory are free, %d MB stay free and a worker needs about %d MB', [AFreeMB, RESERVE_MB, WORKER_MB]);
  end;
  Result:= Max(1, Result);
  if Result < AAsked then ANote:= Format('NOTE: index: --workers %d: %d used: %s', [AAsked, Result, Why]);
end;

function IndexOneFileTolerant(const AIndexer: IIndexer; const APath: string): Boolean;
begin
  Result:= True;
  try
    AIndexer.IndexFile(APath);
  except
    on E: EIndexWorkerFailed do { 2.1 PARWALK2: an EARLIER file failed on a worker; APath itself is queued }
      Writeln(Format('  SKIP %s: %s: %s', [E.FilePath, E.FailClass, E.FailText]));
    on E: Exception do
    begin
      Writeln(Format('  SKIP %s: %s: %s', [APath, E.ClassName, E.Message]));
      Result:= False;
    end;
  end;
end;

{ 2.1 PARWALK2: Drain for a tolerant walk: a file whose worker failed is skipped with the line a
  one-thread walk prints for it, and the drain goes on. }
procedure DrainTolerant(const AIndexer: IIndexer);
begin
  repeat
    try
      AIndexer.Drain;
      Exit;
    except
      on E: EIndexWorkerFailed do
        Writeln(Format('  SKIP %s: %s: %s', [E.FilePath, E.FailClass, E.FailText]));
    end;
  until False;
end;

{ 2.9 W3-3: a file edited while the walk was going is read once more, so that the resolve passes meet the source they
  were parsed from. A file that cannot be extracted is skipped with its line, as in a tolerant walk. }
procedure RereadEdited(const AStore: ISymbolStore; const AIndexer: IIndexer; const AIndent: string);
begin
  AStore.BeginFileBatch;
  try
    try
      for var Path: string in AIndexer.RereadEditedFiles do
        Writeln(Format('%sread again, edited during this run: %s', [AIndent, Path]));
    except
      on E: EIndexWorkerFailed do
        Writeln(Format('%sSKIP %s: %s: %s', [AIndent, E.FilePath, E.FailClass, E.FailText]));
    end;
  finally
    AStore.EndFileBatch;
  end;
end;

{ ARebuild selects the MODE, and False is the default because --recompile is:
  a caller that passes nothing gets an incremental refresh, not a wipe. See the
  note where RecreateSectionDb used to live for what this replaced. }
{ ANoPrune is the caller's --no-prune, and it had to become a parameter: this
  function did not receive it, so `index --all` evicted UNCONDITIONALLY while
  the help text promised one "delete nothing" switch for both arms. It does not
  suppress the sweep, it makes it DRY -- the section still computes what it
  would have removed and reports it, which is the only way an operator can
  review an eviction over the multi-gigabyte Library sections before approving
  it. }
{ AResolveOnly reaches here because `--all` is the ONLY command that covers every
  section, so it is the one place the cheap remedy actually needs to be
  reachable. It was accepted on the command line and then silently dropped by
  this path -- neither the ClearCallEdges nor the resolve gate below carried a
  ResolveOnly term -- so `index --all --resolve-only` ran a walk and skipped the
  very pass it names. That is the same shape as the flag's own bring-up note:
  a flag that announces a re-derive and then does not do it is worse than no
  flag, because the operator believes the edges were rebuilt. }
/// <summary>Directory base names a LIBRARY section for platform APlatform must
/// not descend into: every OTHER registered platform token.</summary>
/// <param name="APlatform">The platform this section is being built for. '' returns
///  nothing -- an unknown platform must never prune, or a folder section would
///  silently lose its whole tree.</param>
/// <param name="ARegisteredPlatforms">Every platform token the IDE has registered
///  (TProjectResolver.EnumRegistryPlatforms).</param>
/// <returns>Base-name globs for TWalkFilter.SectionExclude, which
///  TIndexer.ShouldPruneDir matches case-insensitively against a directory's base
///  name at any depth.</returns>
/// <remarks>
///  WHY THIS IS COMPUTED AND NOT A HAND-WRITTEN LIST. A registry Search Path may
///  name the PARENT of a vendor's per-platform folders, and a library root is
///  walked RECURSIVELY -- the compiler does not walk it that way. Measured on
///  this machine: the Win32 Search Path lists '$(DXVCL)\Library\RS37', whose
///  children include 'WinArm64EC' and 'Win64x'. That put 2,462 foreign-platform
///  DevExpress files into library-Win32.sqlite, gave 21,265 class qnames a
///  same-qualified-name twin, and left 16,748 ancestor edges unresolved --
///  TcxGrid showed 103 top-level members against Win64's 471.
///  Both 'Win64x' and 'WinArm64EC' ARE registry Library subkeys (verified
///  2026-09-09), so deriving the list from the registry catches this by
///  construction. A hard-coded pair would fix this vendor on this machine and
///  nothing else.
///  THE ONE THING THIS MUST NEVER DO is prune the section's OWN platform:
///  'RS37\Win32' (165 files) is legitimately part of the Win32 library. That is
///  guaranteed here by construction rather than by a caller remembering it.
/// </remarks>
function SiblingPlatformExcludes(const APlatform: string;
  const ARegisteredPlatforms: TArray<string>): TArray<string>;
var
  P: string;
begin
  Result:= nil;
  if Trim(APlatform) = '' then Exit;
  for P in ARegisteredPlatforms do
    if (Trim(P) <> '') and (not SameText(P, APlatform)) then
      Result:= Result + [P];
end;

/// <summary>Drop every root that lies INSIDE another root of the same section,
/// so an overlapping pair is walked once instead of twice.</summary>
/// <param name="ARoots">The section's resolved roots, in manifest order.</param>
/// <param name="ADropped">Receives the roots removed, for reporting. Never nil-checked
///  by callers that do not care -- it is an out parameter, always assigned.</param>
/// <returns>ARoots minus the strict descendants, original order preserved.</returns>
/// <remarks>
///  The walk de-dups its VISITED LIST on the lowercased path, so a doubly-covered
///  file is never committed twice and `walked=` stays correct. What the de-dup
///  does NOT stop is the second IndexFile call running the whole skip/parse path:
///  on an incremental run the file satisfies MayResume + FileIsUpToDate and lands
///  in `up-to-date=`, and on a --rebuild it is genuinely RE-PARSED. Measured ~900
///  redundant IndexFile calls per platform, roughly 10% of a 5.5 h rebuild.
///  Real overlapping pairs on this machine: 'source\rtl\win' contains
///  'source\rtl\win\winrt'; 'spring4d\Source' contains 17 roots that are
///  themselves listed; 'OmniThreadLibrary' contains 'OmniThreadLibrary\src';
///  'EurekaLog 7\Source' contains 'EurekaLog 7\Source\Extras'.
///  DROPPING THE DESCENDANT LOSES NOTHING because the ancestor's walk is
///  recursive and already reaches it -- this is a collapse, not an exclusion, and
///  it must never be confused with one. The dropped root is still handed to the
///  eviction scope by the caller, so what a section OWNS is unchanged; only the
///  number of times it is visited changes.
///  The observable signature, from docs\INBOX-nested-library-roots-double-walk.md:
///  `attempted + up-to-date + oversize - walked` on a real library section is
///  ~900 before this and must be 0 after.
/// </remarks>
function CollapseNestedRoots(const ARoots: TArray<string>;
  out ADropped: TArray<string>): TArray<string>;
var
  I, J  : Integer;
  Norm  : TArray<string>;
  Nested: Boolean;
begin
  Result := nil;
  ADropped:= nil;
  SetLength(Norm, Length(ARoots));
  for I:= 0 to High(ARoots) do
    Norm[I]:= LowerCase(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(Trim(ARoots[I]))));
  for I:= 0 to High(ARoots) do
  begin
    Nested:= False;
    for J:= 0 to High(ARoots) do
    begin
      if I = J then Continue;
      { STRICT descendant only. Two roots spelled identically are NOT nested --
        if that counted, each would drop the other and the pair would vanish
        entirely. An exact duplicate is left to the walk's own visited-set. }
      if (Norm[I] <> Norm[J]) and Norm[I].StartsWith(Norm[J]) then
      begin
        Nested:= True;
        Break;
      end;
    end;
    if Nested then ADropped:= ADropped + [ARoots[I]]
    else            Result  := Result   + [ARoots[I]];
  end;
end;

{ Milliseconds between --wait-library probes: 30 s; DRAGLINT_LIBRARY_POLL_MS overrides (tests). }
function LibraryPollMs: Integer;
const
  DEFAULT_POLL_MS = 30000;
begin
  Result:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_LIBRARY_POLL_MS'), DEFAULT_POLL_MS);
end;

type
  /// <summary>How EvaluateLibraryGate behaves: how long to wait, whether a not-ready library refuses, whether to print.</summary>
  TLibraryGateOptions = record
    WaitMin: Integer;
    Require: Boolean;
    Notify : Boolean;
    NamedDb: string; { "libraryResolve": "name or path": this index instead of the platform library }
  end;

function LibraryGateOptions(AWaitMin: Integer; ARequire, ANotify: Boolean): TLibraryGateOptions;
begin
  Result.WaitMin:= AWaitMin;
  Result.Require:= ARequire;
  Result.Notify := ANotify;
  Result.NamedDb:= '';
end;

function QuietLibraryGate: TLibraryGateOptions;
begin
  Result:= LibraryGateOptions(0, False, False);
end;

/// <summary>Evaluates the platform library an index run would consult: which platform, which DB, ready or not
/// (library-first resolve, plan 2026-10-28 s.2.1/s.2.2/s.2.5 line 1).</summary>
/// <param name="AEnabled">The section opted in with "libraryResolve": true.</param>
/// <param name="AExplicitLibDb">The --library-db the user named, or ''. Wins; is printed but never waited on or refused.</param>
/// <param name="APlatformArg">--platform, or the section's platform token ('' for a project section).</param>
/// <param name="ADproj">The project's .dproj/.dpr, or ''.</param>
/// <param name="AOwnDb">The DB being built; a library that IS this DB is not active.</param>
/// <param name="AStore">The project DB's store (its indexer_fingerprint plat= limb names the platform), or nil.</param>
/// <param name="AOpt">WaitMin: --wait-library minutes (probe every 30 s); Require: --require-library (not ready sets Refuse, the caller exits 2); Notify: print the one pre-walk `library:` line, the wait progress and the refusal.</param>
/// <returns>The gate; Active=False when the run did not opt in.</returns>
/// <remarks>Reads the library read-only. Default with a not-ready library is continue + mark + say so.</remarks>
function EvaluateLibraryGate(AEnabled: Boolean; const AExplicitLibDb, APlatformArg, ADproj, AOwnDb: string;
  const AStore: ISymbolStore; const AOpt: TLibraryGateOptions): TLibraryGate;
begin
  var AWaitMin: Integer:= AOpt.WaitMin;
  var ARequire: Boolean:= AOpt.Require;
  var ANotify : Boolean:= AOpt.Notify;
  Result:= Default(TLibraryGate);
  if not AEnabled and (AExplicitLibDb = '') then Exit;
  Result.Explicit:= AExplicitLibDb <> '';
  var ProjFp: string:= '';
  if AStore <> nil then ProjFp:= AStore.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
  Result.Platform:= ChooseLibraryPlatform(APlatformArg, ProjFp, ADproj, ManifestDefaultPlatform, Result.PlatformSource);
  if Result.Explicit then Result.LibDb:= AExplicitLibDb
  else if AOpt.NamedDb <> '' then Result.LibDb:= AOpt.NamedDb
  else
  begin
    var LibArgs: TArgs:= Default(TArgs);
    LibArgs.CheckPlatform:= Result.Platform;
    Result.LibDb:= ResolveLibraryDb(LibArgs);
  end;
  if (Result.LibDb <> '') and SameText(ExpandFileName(Result.LibDb), ExpandFileName(AOwnDb)) then Exit;
  Result.Active:= True;
  var CheckPlat: string:= if Result.Explicit or (AOpt.NamedDb <> '') then '' else Result.Platform;
  Result.State:= ProbeLibraryReadiness(Result.LibDb, CheckPlat, Result.Why, Result.StampFp);
  if ANotify and (Result.State <> lrReady) and not Result.Explicit and (AWaitMin > 0) then
  begin
    var Deadline: TDateTime:= IncMinute(Now, AWaitMin);
    var Probe   : Integer  := 1;
    while (Result.State <> lrReady) and (Now < Deadline) do
    begin
      Writeln(Format('library: waiting for %s (probe %d: %s)', [Result.LibDb, Probe, Result.Why]));
      Flush(Output); { a redirected stdout is block-buffered: a poll line must be visible while the wait runs }
      TThread.Sleep(LibraryPollMs);
      Inc(Probe);
      Result.State:= ProbeLibraryReadiness(Result.LibDb, CheckPlat, Result.Why, Result.StampFp);
    end;
    Writeln(Format('library: probe %d: %s', [Probe, LibraryReadinessToken(Result.State)]));
  end;
  if Result.State <> lrReady then Result.Refuse:= ARequire and not Result.Explicit;
  if not ANotify then Exit;
  if Result.State = lrReady then
    Writeln(Format('library: %s (%s) READY %s', [Result.LibDb, Result.Platform, Result.Why]))
  else if Result.Refuse then
    Writeln(Format('ERROR: library: %s (%s) NOT READY -- %s; --require-library refuses to continue',
      [Result.LibDb, Result.Platform, Result.Why]))
  else
    Writeln(Format('library: %s (%s) NOT READY -- %s; this run resolves %s',
      [Result.LibDb, Result.Platform, Result.Why,
       (if Result.Explicit then 'against the named library anyway' else 'against the project only and is marked pending')]));
end;

/// <summary>The extra (library) stores a manifest section's call-resolve pass opens when the
/// section opts in with "libraryResolve": true (item 4).</summary>
/// <param name="ALibraryResolve">The section's key; False returns no store at all.</param>
/// <param name="APlatformArg">--platform / the section's platform token ('' = project-authoritative choice).</param>
/// <param name="ADproj">The project file, for the platform choice; '' when none.</param>
/// <param name="AOwnDb">The DB being built; a library that IS this DB is never opened against itself.</param>
/// <param name="AStore">The project DB's store (its fingerprint names the platform), or nil.</param>
/// <param name="AGate">Out: the readiness verdict (re-probed now, quietly) for the marker writer.</param>
/// <param name="pNamedDb">The index "libraryResolve" names; '' = the platform library.</param>
/// <returns>The platform library opened like --library-db (read-only use, never written) when it is
/// READY; an empty array when it is not (continue; FinishLibraryResolve marks and says so).</returns>
/// <remarks>Default OFF: the 2026-10-25 ruling is that no run attaches a library nobody named.
/// The key is the explicit, per-section, reviewable form of naming it.</remarks>
function ManifestLibraryStores(ALibraryResolve: Boolean; const APlatformArg, ADproj, AOwnDb: string;
  const AStore: ISymbolStore; out AGate: TLibraryGate; const pNamedDb: string): TArray<ISymbolStore>;
begin
  Result:= nil;
  var Options: TLibraryGateOptions:= QuietLibraryGate;
  Options.NamedDb:= pNamedDb;
  AGate := EvaluateLibraryGate(ALibraryResolve, '', APlatformArg, ADproj, AOwnDb, AStore, Options);
  if not AGate.Active then Exit;
  if AGate.State = lrReady then
  begin
    var LibArgs: TArgs:= Default(TArgs);
    LibArgs.LibraryDbs:= [AGate.LibDb];
    Result:= OpenLibraryStores(LibArgs);
    if Length(Result) = 0 then AGate.State:= lrUnreadable;
  end;
  if Length(Result) = 0 then
  begin
    if AGate.State = lrMissing then
      Writeln('  NOTE: libraryResolve is on but no library index was found', (if pNamedDb <> '' then ' at ' + pNamedDb else ''), '; resolving without it.');
  end;
end;

/// <summary>True when the manifest section that owns ADb opts in with "libraryResolve".</summary>
/// <param name="AManifest">The manifest the run loaded.</param>
/// <param name="ADb">The DB the run writes.</param>
/// <returns>False for library sections (never resolved against a library) and for any DB no section owns.</returns>
function ManifestSectionLibraryResolve(const AManifest: TIndexManifest; const ADb: string): Boolean;
begin
  Result:= False;
  for var Sec: TIndexSection in AManifest.Sections do
    if Sec.LibraryResolve and (Sec.Source <> 'registry-libraries') and
       SameText(ExpandFileName(ExpandSectionDb(AManifest, Sec)), ExpandFileName(ADb)) then Exit(True);
end;

/// <summary>The index named by "libraryResolve": "..." of the section that owns pDb.</summary>
/// <param name="pManifest">The manifest the run loaded.</param>
/// <param name="pDb">The DB the run writes.</param>
/// <param name="pError">Out: why the name is not known; '' otherwise.</param>
/// <returns>'' when the section says true or false, when no section owns pDb, and with an error.</returns>
function ManifestSectionNamedLibrary(const pManifest: TIndexManifest; const pDb: string; out pError: string): string;
begin
  Result:= '';
  pError:= '';
  for var Section: TIndexSection in pManifest.Sections do
    if (Section.LibraryResolveName <> '') and (Section.Source <> 'registry-libraries') and
       SameText(ExpandFileName(ExpandSectionDb(pManifest, Section)), ExpandFileName(pDb)) then
    begin
      NamedLibraryDb(pManifest, Section.LibraryResolveName, Result, pError);
      Exit;
    end;
end;

type
  /// <summary>One section's library-first plan: what the marker says, what the probe says, and
  /// the decision that follows (library-first resolve plan s.2.3/2.4).</summary>
  TLibraryRun = record
    Wanted  : Boolean;
    Ready   : Boolean;
    LibDb   : string;
    Platform: string;
    Reason  : string;
    Fp      : string;
    Old     : TLibraryMarker;
    Decision: TLibraryDecision;
  end;

/// <summary>Reads the DB's library marker, probes the platform library and decides whether this
/// writer run must re-resolve (the extra RanCalls term).</summary>
/// <param name="AStore">The project DB, open for writing.</param>
/// <param name="AWanted">The section opted in with libraryResolve AND no explicit --library-db named a store.</param>
/// <param name="APlatform">The section's platform token ('' = manifest default).</param>
/// <param name="AOwnDb">The DB being built; a library that IS this DB is never a library for it.</param>
/// <param name="AProject">The project file; with ATargetCompiler it tells which library fits (ChooseLibrarySections).</param>
/// <param name="ATargetCompiler">--target-compiler, or ''.</param>
/// <param name="pNamedDb">The index "libraryResolve" names; '' = the platform library.</param>
/// <returns>The plan; Decision.RunPass is True when the DB is pending (or never bound) and the library is now ready.</returns>
/// <remarks>Writers only: it prints nothing and writes nothing; FinishLibraryResolve does both.</remarks>
function PlanLibraryResolve(const AStore: ISymbolStore; AWanted: Boolean; const APlatform, AOwnDb, AProject, ATargetCompiler,
  pNamedDb: string): TLibraryRun;
begin
  Result:= Default(TLibraryRun);
  Result.Old:= LibraryMarkerFromJson(AStore.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY));
  Result.Platform:= APlatform;
  if AWanted then
  begin
    var LibArgs: TArgs:= Default(TArgs);
    LibArgs.CheckPlatform:= APlatform;
    LibArgs.ProjectPath:= AProject;
    LibArgs.TargetCompiler:= ATargetCompiler;
    Result.LibDb:= if pNamedDb <> '' then pNamedDb else ResolveLibraryDb(LibArgs);
    if pNamedDb <> '' then Result.Platform:= ''; { the marker's platform is what `info` checks the library against }
    AWanted:= (Result.LibDb = '') or not SameText(ExpandFileName(Result.LibDb), ExpandFileName(AOwnDb));
  end;
  Result.Wanted:= AWanted;
  if AWanted then
  begin
    var State: TLibraryReadiness:= ProbeLibraryReadiness(Result.LibDb, Result.Platform, Result.Reason, Result.Fp);
    Result.Ready:= State = lrReady;
    if not Result.Ready then Result.Reason:= LibraryReadinessToken(State) + ': ' + Result.Reason;
  end;
  Result.Decision:= DecideLibraryResolve(Result.Wanted, Result.Old.State,
    AStore.GetMetaValue('external_stores') <> '', Result.Ready);
end;

/// <summary>Writes the marker the run ends with and tells the user the state.</summary>
/// <param name="AStore">The project DB, open for writing.</param>
/// <param name="ARun">The plan PlanLibraryResolve returned for this run.</param>
/// <param name="ARanCalls">The resolve pass ran this run.</param>
/// <param name="AOpened">The pass got a library store.</param>
/// <param name="APrefix">Indent for the stdout line.</param>
/// <param name="ADb">The project DB path (for the remedy text).</param>
/// <remarks>pending -> a stderr NOTE that the result is incomplete, with the exact remedy; bound ->
/// one stdout line. A section that no longer uses libraryResolve has its marker deleted.</remarks>
procedure FinishLibraryResolve(const AStore: ISymbolStore; const ARun: TLibraryRun; ARanCalls, AOpened: Boolean;
  const APrefix, ADb: string);
var
  M: TLibraryMarker;
begin
  if not ARun.Wanted then
  begin
    if ARun.Old.State <> '' then AStore.SetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY, '');
    Exit;
  end;
  var NowUnix: Int64:= NowUnixUtc;
  M:= Default(TLibraryMarker);
  M.Platform     := ARun.Platform;
  M.LibraryDb    := ARun.LibDb;
  M.FpSeen       := ARun.Fp;
  M.Engine       := DRAGLINT_VERSION;
  M.LastCheckUnix:= NowUnix;
  if ARun.Ready and ((not ARanCalls) or AOpened) then
  begin
    M.State    := LIBSTATE_BOUND;
    M.SinceUnix:= if ARun.Old.State = LIBSTATE_BOUND then ARun.Old.SinceUnix else NowUnix;
    { 149 IC (148 IX item 8): also rewritten while bound when the library's fingerprint moved, so
      library_fingerprint_seen means the LAST fingerprint seen, not the one that first bound it. }
    if (ARun.Old.State <> LIBSTATE_BOUND) or (ARun.Old.FpSeen <> ARun.Fp) then
      AStore.SetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY, LibraryMarkerToJson(M));
    if ARanCalls then Writeln(APrefix, 'library: bound (', ExtractFileName(ARun.LibDb), ')');
    Exit;
  end;
  M.State    := LIBSTATE_PENDING;
  M.Reason   := if ARun.Ready then 'library could not be opened' else ARun.Reason;
  M.SinceUnix:= if ARun.Old.State = LIBSTATE_PENDING then ARun.Old.SinceUnix else NowUnix;
  AStore.SetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY, LibraryMarkerToJson(M));
  Writeln(ErrOutput, APrefix, 'library: PENDING (', M.Reason, ') -- stored call edges are project-local; the result is INCOMPLETE. ',
    'Re-resolve once the library is ready: drag-lint ', IndexRemedyFor(AStore, ADb, {AResolveOnly=}True));
end;

resourcestring { 2.6 INDEXTAIL26-2: sections that share one database }
  RSharedNothingEvicted = '  scope: nothing evicted -- section %s shares this database and its project resolved no source.';
  RSharedRebuildRefused = 'ERROR: --rebuild refused: %s is shared with section(s) %s, which this run does not build.';
  RSharedRebuildAll     = '  To rebuild the whole database:     index --all%s --only "%s" --rebuild';
  RSharedReparseNamed   = '  To re-parse only what you named:   index --all%s --only "%s" --force-reparse';
  RSharedRebuildWhy     = '  --rebuild clears the WHOLE database before the walk, so the files of those sections would be lost. Nothing was changed.';
  RSharedReparseProject = '  To re-parse only this project:     index --project "%s" --db "%s" --force-reparse';
  RSharedOutsideClosure = 'scope: %d indexed file(s) are outside this project''s compile closure (NOT evicted -- the database is shared with section(s) %s).';
  RSharedMarkStays      = 'note: %s stays marked as an unfinished rebuild: it is shared by several sections. Finish it with: index --all --only "%s"';
  RSharedMarkNotCleared = 'ERROR: %s: the rebuild_in_progress mark could not be cleared: %s: %s';

var
  { The explicit --platform of this `index --all` run ('' = none). TPlanSection.Platform
    is '' for closure / folder sections (ResolvePlan, src\index -- extractor-hashed, so not
    touched), so the explicit choice has to reach BuildPlanItem some other way. }
  GIndexAllPlatformArg: string = '';
  { 2.6 INDEXTAIL26-2: every section the manifest of this `index --all` run builds, BEFORE --only. A section
    finds the other sections on its database here (SharedDbPeers). nil outside index --all. Not a TPlanSection
    field, for the same reason as above. }
  GIndexAllPlan: TArray<TPlanSection> = nil;

/// <summary>The platform whose library a manifest section resolves against.</summary>
/// <param name="AItem">The plan item; closure roots are the .dpr/.dproj the section builds.</param>
/// <returns>Explicit --platform, else the item's own platform, else the active platform of the
/// section's .dproj. '' (after one visible NOTE) when none is known; never a silent Win32.</returns>
/// <remarks>Before this a closure section arrived with Platform = '' and the library was picked
/// from the CWD / manifest default, so a Win64 project could bind against library-Win32.</remarks>
function SectionLibraryPlatform(const AItem: TPlanSection): string;
begin
  Result:= GIndexAllPlatformArg;
  if Result = '' then Result:= AItem.Platform;
  if Result = '' then
    for var Root in AItem.Roots do
    begin
      var Dproj: string:= ChangeFileExt(Root, '.dproj');
      if TFile.Exists(Dproj) then Result:= PlatformFromDprojFile(Dproj);
      if Result <> '' then Break;
    end;
  if Result = '' then
    Writeln('  NOTE: platform of section "', AItem.Name, '" is unknown (no --platform, no .dproj platform); ',
            'the library is picked from the manifest default platform -- pass --platform.');
end;

{ Defined beside IndexerFingerprint, below; BuildPlanItem is its first caller. }
function RefuseIfEngineOlderThanDb(const AStore: ISymbolStore; const ADbPath: string): Boolean; forward;

{ The idle wait of `index --watch` between ticks: AIntervalSec seconds, cut short by a
  maintenance stand-down. Returns True when one was taken (the watch must stop). }
function WatchIdle(AIntervalSec: Integer): Boolean;
const
  WATCH_POLL_MS = 100;
  MS_PER_SEC    = 1000;
begin
  var Slept: Integer:= 0;
  while (Slept < AIntervalSec * MS_PER_SEC) and not BatchStandDownTaken do
  begin
    Sleep(WATCH_POLL_MS);  // dl:ok sleep-in-vcl@da43 -- REVIEWED 2026-10-30: console CLI, no VCL message loop; the --watch idle wait
    Inc(Slept, WATCH_POLL_MS);
  end;
  Result:= BatchStandDownTaken;
end;

{ The refusal text for `index <folder>` aimed at a PROJECT database, shared by
  the early read-only check and the original one in DoIndex. }
procedure WriteFolderIntoProjectRefusal(const ADbPath, AFolder: string);
begin
  Writeln(ErrOutput, 'ERROR: refusing to index a FOLDER into a PROJECT database.');
  Writeln(ErrOutput, '  database: ' + ADbPath);
  Writeln(ErrOutput, '  folder  : ' + AFolder);
  Writeln(ErrOutput, '');
  Writeln(ErrOutput, 'A project index holds the project''s MEMBERS, which may span several folders');
  Writeln(ErrOutput, 'and deliberately exclude loose .pas files sitting beside them. Indexing a');
  Writeln(ErrOutput, 'folder into it would add those loose files and then adopt the widened set as');
  Writeln(ErrOutput, 'the database''s own scope -- silently, and until the next section rebuild.');
  Writeln(ErrOutput, '');
  Writeln(ErrOutput, 'Use instead:');
  Writeln(ErrOutput, '  drag-lint ' + RenewIndexArgs(ADbPath));
end;

{ 1.70 FIXR1 test seams of a failed index --all section (ReleaseFailedSection). }
const
  SECTION_RAISE_ENV         = 'DRAGLINT_TEST_SECTION_RAISE';
  SECTION_RELEASE_HANG_ENV  = 'DRAGLINT_TEST_SECTION_RELEASE_HANG_MS';
  SECTION_RELEASE_GRACE_ENV = 'DRAGLINT_TEST_SECTION_RELEASE_GRACE_MS';
  SECTION_RELEASE_GRACE_MS  = 120000;  { how long a failed section may take to close its database }
  SECTION_RELEASE_HUNG_EXIT = 1;       { the exit code when it could not: the run failed, as ReportFailedSections says }
  SECTION_MS_PER_SECOND     = 1000;

type
  { 1.70 FIXR1: ends the process when a failed section's close does not return within the grace. }
  TFailedSectionWatchdog = class(TThread)
  strict private
    FDone : TEvent;
    FLabel: string;
    FGrace: Cardinal;
  protected
    procedure Execute; override;
  public
    constructor Create(const ALabel: string; AGraceMs: Cardinal);
    destructor Destroy; override;
    procedure Disarm;
  end;

constructor TFailedSectionWatchdog.Create(const ALabel: string; AGraceMs: Cardinal);
begin
  inherited Create(False);
  FreeOnTerminate:= False;
  FLabel:= ALabel;
  FGrace:= AGraceMs;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TFailedSectionWatchdog.Destroy;
begin
  Disarm;
  WaitFor;
  FDone.Free;
  { dl:ok inherited-bare -- the standard destructor idiom: TThread's own teardown runs through it }
  inherited;
end;

procedure TFailedSectionWatchdog.Disarm;
begin
  FDone.SetEvent;
end;

procedure TFailedSectionWatchdog.Execute;
begin
  try
    if FDone.WaitFor(FGrace) <> wrTimeout then Exit;
    try
      Writeln(ErrOutput, Format('ERROR: section %s could not close its database within %d s after the failure; ' +
        'the process exits now (exit %d)', [FLabel, FGrace div SECTION_MS_PER_SECOND, SECTION_RELEASE_HUNG_EXIT]));
      Flush(ErrOutput);
    finally
      ExitProcess(SECTION_RELEASE_HUNG_EXIT); // dl:ok halt-in-library@46ed -- REVIEWED 2026-12-18 FIXR1: the main thread is stuck in the close; only ending the process ends the run (the Win64 library run sat idle 40 min)
    end;
  except
    { The message failed (no stderr left): the finally above has already ended the process. }
  end;
end;
/// <summary>1.70 FIXR1: closes what a failed `index --all` section still holds -- its indexer, its store and its
/// index lock -- under a watchdog, so a close that hangs ends the process with a non-zero exit code instead of
/// leaving it idle.</summary>
/// <param name="ALabel">The section's name and platform, for the message.</param>
/// <param name="ADbPath">The section's database (its index lock is released).</param>
/// <param name="AIndexer">Released here; nil afterwards.</param>
/// <param name="AStore">Released here; nil afterwards.</param>
/// <remarks>The Win64 library run raised in the purity stage and then sat at 0 % CPU for 40 minutes: the store,
/// left mid-Open by the exception, was released when BuildPlanItem returned and never came back. The grace is
/// SECTION_RELEASE_GRACE_MS (test seam DRAGLINT_TEST_SECTION_RELEASE_GRACE_MS); DRAGLINT_TEST_SECTION_RELEASE_HANG_MS
/// simulates the hang.</remarks>
procedure ReleaseFailedSection(const ALabel, ADbPath: string; var AIndexer: IIndexer; var AStore: ISymbolStore);
begin
  var Grace: Integer:= StrToIntDef(GetEnvironmentVariable(SECTION_RELEASE_GRACE_ENV), SECTION_RELEASE_GRACE_MS);
  var Watchdog: TFailedSectionWatchdog:= TFailedSectionWatchdog.Create(ALabel, Cardinal(Max(1, Grace)));
  try
    TThread.Sleep(StrToIntDef(GetEnvironmentVariable(SECTION_RELEASE_HANG_ENV), 0));
    AIndexer:= nil;
    AStore:= nil;
    ReleaseIndexLock(ADbPath);
  finally
    Watchdog.Free;
  end;
end;


/// <summary>The other sections of this `index --all` manifest that write a section's database (2.6 INDEXTAIL26-2).</summary>
/// <param name="AItem">The section asked about.</param>
/// <returns>Its peers in plan order, whether or not --only selected them; nil when the database is its own.</returns>
/// <remarks>Reads GIndexAllPlan, which DoIndexAll fills; a library section's platforms are separate items.</remarks>
function SharedDbPeers(const AItem: TPlanSection): TArray<TPlanSection>;
begin
  Result:= nil;
  for var Other: TPlanSection in GIndexAllPlan do
    if SameFileName(ExpandFileName(Other.DbPath), ExpandFileName(AItem.DbPath))
       and not (SameText(Other.Name, AItem.Name) and SameText(Other.Platform, AItem.Platform)) then
      Result:= Result + [Other];
end;

/// <summary>The files a folder or library section admits, without indexing anything.</summary>
/// <param name="APeer">The section.</param>
/// <param name="AWalker">A fresh indexer used only for this walk; its filter and exclude roots are set here.</param>
/// <returns>What the section's own walk would visit, under its own filter and dedup roots.</returns>
function FolderSectionFiles(const APeer: TPlanSection; const AWalker: IIndexer): TArray<string>;
begin
  Result:= nil;
  AWalker.SetWalkFilter(APeer.Filter);
  for var Covered: string in APeer.DedupExcludeRoots do AWalker.AddExcludeRoot(Covered);
  for var Root: string in APeer.Roots do
    if TDirectory.Exists(Root) then Result:= Result + AWalker.AdmittedFiles(Root, True)
    else if TFile.Exists(Root) then Result:= Result + [Root];
end;

/// <summary>The files a project section covers, without indexing anything.</summary>
/// <param name="APeer">The section; its roots are project files.</param>
/// <param name="APlatform">The platform whose library paths end the unit search.</param>
/// <param name="AFiles">The closure of every root, expanded as the section's own walk expands it.</param>
/// <returns>False when a project file is missing or yields no source: AFiles is then partial.</returns>
/// <remarks>The closure is resolved over ALL conditional branches (no define profile), so it is a superset of what
/// the section indexes: a caller that spares these files never evicts one the section needs.</remarks>
function ProjectSectionFiles(const APeer: TPlanSection; const APlatform: string; out AFiles: TArray<string>): Boolean;
begin
  AFiles:= nil;
  Result:= True;
  var ExcludeGlobs: TArray<string>:= Concat(APeer.Filter.GlobalExclude, APeer.Filter.SectionExclude);
  var Resolver: DRagLint.Project.Resolver.TProjectResolver:= SectionTargetStudio(APeer).OpenResolver;
  try
    var Tail: TArray<string>:= Resolver.ClosureSearchTail(APlatform);
    var Closure: TClosureResolver:= TClosureResolver.Create(Resolver.ClosureLibraryRoots);
    try
      Closure.SetPreprocess(False, Default(TDefineProfile));
      for var Root: string in APeer.Roots do
      begin
        if not TFile.Exists(Root) then Exit(False);
        var Scope: TArray<string>:= DropExcludedDocs(ExpandProjectScope(Root, ResolveTargetClosure(Closure, Root, ExcludeGlobs, Tail).Files), ExcludeGlobs);
        if not ScopeHasIndexableFile(Scope) then Exit(False);
        AFiles:= AFiles + Scope;
      end;
    finally
      Closure.Free;
    end;
  finally
    Resolver.Free;
  end;
end;

/// <summary>Adds what the other sections on a database cover to an eviction scope (2.6 INDEXTAIL26-2, KNOWN26).</summary>
/// <param name="APeers">The other sections (SharedDbPeers or ProjectRunPeers); nil adds nothing.</param>
/// <param name="AStore">The shared database.</param>
/// <param name="AParser">The run's Delphi parser; a folder section's walk needs it to know the file types.</param>
/// <param name="ADocs">The run's documentation settings.</param>
/// <param name="ABuildConfig">The run's --config-name, or empty.</param>
/// <param name="AScope">The run's own files; the peers' files are appended.</param>
/// <returns>False when a peer's project resolved no source (said on stdout): what it covers is then unknown, so the
/// caller must not evict.</returns>
function AddPeerFiles(const APeers: TArray<TPlanSection>; const AStore: ISymbolStore; const AParser: IParser;
  const ADocs: TDocConfig; const ABuildConfig: string; var AScope: TArray<string>): Boolean;
begin
  Result:= True;
  for var Peer: TPlanSection in APeers do
    if Peer.Mode = smClosure then
    begin
      var PeerFiles: TArray<string>;
      if not ProjectSectionFiles(Peer, SectionIndexBuild(Peer, ABuildConfig).Platform, PeerFiles) then
      begin
        Result:= False;
        Writeln(Format(RSharedNothingEvicted, [Peer.Name]));
      end;
      AScope:= AScope + PeerFiles;
    end
    else
    begin
      var Walker: IIndexer:= TIndexer.Create(AStore,
        [AParser, TDFMParser.Create, TFirebirdSqlParser.Create, TMarkdownParser.Create, TTextDocParser.Create], ADocs);
      AScope:= AScope + FolderSectionFiles(Peer, Walker);
    end;
end;

/// <summary>The names of the manifest's sections that write a database (2.6 KNOWN26).</summary>
/// <param name="AManifest">The manifest the run loaded.</param>
/// <param name="ADb">The database, in any spelling.</param>
/// <returns>The names in manifest order.</returns>
function ManifestSectionsOnDb(const AManifest: TIndexManifest; const ADb: string): TArray<string>;
begin
  Result:= nil;
  for var Sec: TIndexSection in AManifest.Sections do
    if SameFileName(ExpandFileName(ExpandSectionDb(AManifest, Sec)), ExpandFileName(ADb)) then Result:= Result + [Sec.Name];
end;

/// <summary>The manifest's other sections on the database an `index --project` run writes (2.6 KNOWN26).</summary>
/// <param name="AManifest">The manifest the run loaded.</param>
/// <param name="ADb">The database the run writes.</param>
/// <param name="AProject">The project it indexes; the section of exactly this project (.dpr or .dproj) is not a peer.</param>
/// <returns>The peers in plan order; nil unless at least two sections name the database.</returns>
/// <remarks>The --project form of SharedDbPeers. A database only one section names is that project's own, whatever
/// project is indexed into it: the project_tag check speaks for that case.</remarks>
function ProjectRunPeers(const AManifest: TIndexManifest; const ADb, AProject: string): TArray<TPlanSection>;
begin
  Result:= nil;
  if Length(ManifestSectionsOnDb(AManifest, ADb)) < 2 then Exit; { the usual case costs no plan }
  var Own: string:= ChangeFileExt(ExpandFileName(AProject), '');
  var Resolver: DRagLint.Project.Resolver.TProjectResolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    for var Item: TPlanSection in PlanBuildable(ResolvePlan(AManifest, nil, Resolver)) do
      if SameFileName(ExpandFileName(Item.DbPath), ExpandFileName(ADb)) and
         not ((Item.Mode = smClosure) and (Length(Item.Roots) = 1) and SameFileName(ChangeFileExt(ExpandFileName(Item.Roots[0]), ''), Own)) then
        Result:= Result + [Item];
  finally
    Resolver.Free;
  end;
end;

/// <summary>The names of plan sections, comma-separated, each once.</summary>
/// <param name="AItems">The sections; a library section has one item per platform.</param>
/// <returns>The names in plan order.</returns>
function SectionNamesText(const AItems: TArray<TPlanSection>): string;
begin
  var Names: TArray<string>:= nil;
  for var Item: TPlanSection in AItems do
    if not MatchText(Item.Name, Names) then Names:= Names + [Item.Name];
  Result:= string.Join(',', Names);
end;

{ Names the listed units without a file and forgets them, so a watch says it once. }
procedure WriteMissingUnits(var pLines: TArray<string>);
begin
  if pLines = nil then Exit;
  Writeln(Format('WARNING: %d unit(s) that the program lists are missing from the index:', [Length(pLines)]));
  for var Line: string in pLines do Writeln('  ', Line);
  pLines:= nil;
end;

{ 2.14: the file of a listed unit that the library has read without a result; '' = the library does not know it, or knows its symbols. }
function UnreadableLibraryUnit(const ALibraryDb, AUnitName: string): string;
begin
  Result:= '';
  if (ALibraryDb = '') or not TFile.Exists(ALibraryDb) then Exit;
  var Why: string;
  var Lib: ISymbolStore:= OpenLibraryStoreIfCurrent(ALibraryDb, Why);
  if Lib <> nil then Result:= Lib.UnreadableUnitFile(AUnitName);
end;

{ 2.14: what the summary line only counts: where the parse errors are, what was left out, and the units that gave nothing. }
procedure WriteLeftOut(const ALeftOut: TLeftOutCounts);
const
  MAX_NAMED = 20;
begin
  if ALeftOut.Sentence <> '' then Writeln(ALeftOut.Sentence);
  if Length(ALeftOut.Unreadable) = 0 then Exit;
  Writeln(Format('WARNING: %d unit(s) were found, but nothing could be read from them:', [Length(ALeftOut.Unreadable)]));
  for var I: Integer:= 0 to Min(MAX_NAMED, Length(ALeftOut.Unreadable)) - 1 do Writeln('  ', ALeftOut.Unreadable[I].Replace('|', ': '));
  if Length(ALeftOut.Unreadable) > MAX_NAMED then Writeln(Format('  ... and %d more', [Length(ALeftOut.Unreadable) - MAX_NAMED]));
end;

function BuildPlanItemInScope(const AItem: TPlanSection; const ADocs: TDocConfig; APreprocess: Boolean = True;  // dl:ok cognitive-complexity@18d5, cyclomatic-complexity@7ca5, method-too-long@f5c5, too-many-parameters@5cab, boolean-flag-parameter@3261, deep-nesting@9c8a, too-many-locals@f4ea -- D5PATH312: a few lines more for the missing units, the reason stands SELFLZ29: grown to method-too-long 656, the reason stands W33 (re-read after its edit, the reason stands) LZ23-1: pre-existing size of the section builder; the lane only renamed it to BuildPlanItemInScope (signature line); splitting it is a behaviour-risk refactor outside a lint tail SELFLZ26: the value of the index option --preprocess, handed through by the one caller INT27: larger by the 2.7 index lanes, same reason
  AForceReparse: Boolean = False; ARebuild: Boolean = False; ANoPrune: Boolean = False;
  AResolveOnly: Boolean = False; const ABuildConfig: string = ''; AWaitLibraryMin: Integer = 0;
  ARequireLibrary: Boolean = False; const ACondCopies: string = ''): Boolean;
var
  Store          : ISymbolStore                              ;
  Indexer        : IIndexer                                  ;
  DParser        : TDelphi13Parser                           ;
  Cl             : TClosureResolver                          ;
  Resolver       : DRagLint.Project.Resolver.TProjectResolver;
  CR             : TClosureResult                            ;
  F              : string                                    ;
  W              : string                                    ;
  ExDir          : string                                    ;
  T0             : TStopwatch                                ;
  Elapsed        : Double                                    ;
  ProjectFile    : string                                    ;
  ExcludePatterns: TArray<string>                            ;
  Scope          : TArray<string>                            ; { ExpandProjectScope's result: what the guard tests AND what gets indexed }
  { One formatted reason per project file in this section that yielded NO source,
    e.g. 'project file NOT FOUND: C:\...\X.dproj'. Reasons rather than bare paths
    so the ERROR line says which of the two failures happened -- a missing file
    and a file that resolves to nothing want different fixes. Collected rather
    than raised so one bad root cannot starve the healthy roots of the same
    section: the section still indexes what it can, then fails. }
  DeadProjects   : TArray<string>                            ;
  MissingUnits   : TArray<string>                            ; { 2.12: listed units without a file, named after the summary line }
  { The section's in-scope set and the roots eviction is bounded to. For a
    closure section both are accumulated across the section's project files; for
    a folder/library section the walk itself answers the first (VisitedFiles). }
  SectionScope   : TArray<string>                            ;
  EvictRoots     : TArray<string>                            ;
  Evicted        : TArray<string>                            ;
  { A2: roots dropped from the WALK because another root of this same section
    already contains them. They keep their eviction standing -- see the use site. }
  DroppedRoots   : TArray<string>                            ;
  SectionSearchPaths: TArray<string>                         ; { 1.67 COND-SEL }
  CondRun        : TCondSelectRun                            ; { 1.67 COND-SEL: the project-copy stage }
begin
  // Ensure output directory exists before creating the SQLite file.
  CreateFolderOf(AItem.DbPath);  { parallel sections share the folder }

  T0:= TStopwatch.StartNew;
  try
    try
      StartWatchStep('index', 'taking the lock ' + AItem.DbPath + '.indexing.lock');
      if not AcquireIndexLock(AItem.DbPath) then Exit(False); { #17: another run owns this database }
      StartWatchStep('index', 'opening the database ' + AItem.DbPath);
      Store:= TSQLiteSymbolStore.Create(AItem.DbPath);
    finally
      StartWatchEnd;
    end;
    if GetEnvironmentVariable(SECTION_RAISE_ENV) = '1' then raise EInvalidOpException.Create('test seam ' + SECTION_RAISE_ENV);
    (Store as TSQLiteSymbolStore).ProjectScoped:= AItem.Mode = smClosure; { 1.69 FWREC-2: see LinkFormFiles }
    { Ruling 1: never downgrade. Before Migrate, so a refusal leaves the file
      byte-identical; False here is reported by the section roll-up like any
      other failed section, and the OLD fingerprint stays in place. }
    if RefuseIfEngineOlderThanDb(Store, AItem.DbPath) then Exit(False);
    Store.Migrate;
    { V-C (1.31.5): a section DB with no files yet has no stale stamp to report. }
    var SecDbWasEmpty: Boolean:= Store.CountFiles = 0;
    var Peers: TArray<TPlanSection>:= SharedDbPeers(AItem); { 2.6 INDEXTAIL26-2 }
    { Library-first resolve: say BEFORE the walk whether the platform library is ready (and wait or
      refuse when asked); the resolve stage below re-probes. }
    var ItemDproj: string:= '';
    if (AItem.Mode = smClosure) and (Length(AItem.Roots) > 0) then ItemDproj:= AItem.Roots[0];
    { lf-order: the section's library platform, computed ONCE (SectionLibraryPlatform may print a NOTE)
      and used by this pre-walk gate AND the resolve stage below. With AItem.Platform here the gate fell
      back to the project DB's plat= stamp and named library-Win64 while `--platform Win32` bound Win32. }
    var SecPlatform: string:= if AItem.LibraryResolve and (AItem.Mode <> smLibrary) then SectionLibraryPlatform(AItem) else AItem.Platform;
    if AItem.LibraryResolveError <> '' then
    begin
      Writeln('  ERROR: section "', AItem.Name, '": ', AItem.LibraryResolveError);
      Exit(False);
    end;
    var SectionOptions: TLibraryGateOptions:= LibraryGateOptions(AWaitLibraryMin, ARequireLibrary, True);
    SectionOptions.NamedDb:= AItem.LibraryResolveDb;
    var PreGate: TLibraryGate:= EvaluateLibraryGate(AItem.LibraryResolve and (AItem.Mode <> smLibrary), '',
      SecPlatform, ItemDproj, AItem.DbPath, Store, SectionOptions);
    if PreGate.Refuse then Exit(False);

    { THE OPENING HALF OF A PAIR. The section already announces how it ENDED;
      until now it never announced that it had BEGUN, and the difference is not
      cosmetic. On 2026-09-08 a library platform finished normally and its
      worker exited, and from outside that was indistinguishable from a crash --
      because a summary can only ever prove success AFTER the fact. A BEGIN with
      no matching summary is unambiguous while the run is still in flight, and
      it is the only in-flight death signal there can be.

      Deliberately carries the wall-clock START time: every other duration in
      this output is relative, so without one absolute stamp per section a log
      read the next morning cannot be aligned against anything else that
      happened on the box. }
    var BeginPlat: string:= '';
    if AItem.Platform <> '' then BeginPlat:= ' [' + AItem.Platform + ']';
    Writeln(Format('=== %s%s BEGIN -> %s : started %s ===',
      [AItem.Name, BeginPlat, AItem.DbPath, FormatDateTime('hh:nn:ss', NowLocal)]));
    Flush(Output);

    { MODE. --rebuild empties the index of source before the walk; --recompile
      (the default) updates in place and lets the eviction below remove what has
      left the section. ROWS, not the file: the schema, its migrations and any
      settings survive, and no open handle is dropped -- the IDE design-time
      plugin holds one on these very DBs for a whole session, and a background
      `index --all` used to delete the file out from under it.

      A clear that FAILS aborts the section rather than indexing into a DB that
      still holds the old rows: the caller asked for a rebuild and would
      otherwise get a silent recompile reported as success. }
    if ARebuild then
    begin
      var Cleared: Integer:= Store.ClearAllFiles;
      Writeln(Format('  --rebuild: cleared %d indexed file(s) from %s', [Cleared, AItem.DbPath]));
    end;

    DParser:= TDelphi13Parser.Create;
    // Library sections: shallow (no usage refs -- would ~double the DB size).
    DParser.EmitUsageRefs:= (AItem.Mode <> smLibrary);
    Indexer:= TIndexer.Create(Store, [DParser, TDFMParser.Create, TFirebirdSqlParser.Create, TMarkdownParser.Create, TTextDocParser.Create], ADocs);
    Indexer.SetWorkers(IndexWorkersSetting); { 1.71 PARWALK }
    Indexer.SetLibraryFiles(AItem.Mode = smLibrary); { 2.14 }

    // PP-Task-9: per-config directive resolution for this section (default ON).
    // A closure section resolves defines from its first .dproj root (1.68.2 IDX:
    // multi-root sections too, so `index --project` agrees; 1.69: else its first .dpr
    // root, as `index --project X.dpr` does); every other section
    // uses the platform built-ins (library sections carry their platform; folder
    // sections and a project naming none are Win32 -- ruling a3).

    // Resolve the section profile ONCE and reuse it for both the indexer and
    // (PP-Task-10) the closure resolver, so uses-discovery and symbol-extraction
    // honour the SAME active define profile.
    var SectionBuild: TActiveBuild:= SectionIndexBuild(AItem, ABuildConfig);
    var SectionProfile: TDefineProfile:= SectionBuild.Profile;
    var SectionDefines: TArray<string>:= SectionDefineList(AItem);
    AddDefines(SectionBuild, SectionDefines);
    SectionProfile:= SectionBuild.Profile;
    var SectionCfgLimb: string:= IndexCfgLimb(SectionBuild) + DefinesLimb(SectionDefines);
    Indexer.SetPreprocess(APreprocess, SectionProfile, IndexProfileDigest(SectionBuild)); { 1.67 COND-EXT: file_build.profile_digest }
    if APreprocess then WriteIndexDefinesLine(SectionBuild);
    { INBOX 2.3: same fingerprint gate as the single-root path -- the manifest
      path is the one that builds the big shared indexes, so it is the one where
      a silently stale parse survives longest. }
    BeginSectionRunMark(Store, Indexer, AItem, AResolveOnly);
    ApplyIndexerFingerprint(Store, Indexer, AForceReparse, ARebuild, APreprocess, SectionBuild.Platform, SectionCfgLimb, AResolveOnly); // the platform the section PREPROCESSED with (ruling a3)
    var PageRefusal: string;
    var PagesRun: IInterface:= BeginIndexPages(Store, if (AItem.Mode = smFolderTree) and (Length(AItem.Roots) > 0) then AItem.Roots[0] else '',  // dl:ok write-only-local@59b1 -- scope guard: the pages hold until this routine returns
      SectionBuild, '', AResolveOnly, PageRefusal);
    if PageRefusal <> '' then
    begin
      Writeln(ErrOutput, Format('ERROR: section %s: %s', [AItem.Name, PageRefusal]));
      Exit(False);
    end;

    { RESOLVER STALENESS -- and this path needs it MORE than the single-root one,
      not less. `index --all --only <Section>` is what tools\reindex-all.ps1
      drives, so it is the path every project index is actually rebuilt through.
      On 2026-08-30 it re-ran all 31 sections to pick up a resolve fix and the
      calls pass executed in THREE of them, because scope is decided by changed
      FILES and a changed resolver is not one. Putting the check only in DoIndex
      would have left exactly that path unprotected. }
    { AN ABSENT STAMP IS STALE, NOT FRESH. This clause used to read
      `(PrevRfp <> '') and (PrevRfp <> CurRfp)`, grandfathering a DB with no
      stored value on the reasoning that "protection begins at the next
      resolve". It does not. There IS no next resolve: the run adopts the
      current stamp on its way out, so from then on PrevRfp = CurRfp and the
      DB matches forever. The grandfather clause did not DEFER protection, it
      CANCELLED it for every index that existed before the stamp shipped --
      which, the release the stamp shipped in, is all of them.

      MEASURED, not reasoned: `index --all` over 31 project sections printed
      "resolve: calls skipped" 25 times, ran the calls pass 0 times, printed
      "Resolver changed" 0 times, and stamped all 31 as current. Forcing the
      pass on ONE of them afterwards took refs.symbol_id from 4,522 to 28,011
      -- 84% of the resolved rows were missing from a database that was
      reporting itself freshly resolved.

      AND THE MISS WAS SELF-CONCEALING, which is what made it expensive: once
      the stamp is written, no later build can tell that the pass never ran.
      Recovery needs the forced flag, not a fixed comparison.

      The analogy to the indexer fingerprint, which the old comment leaned on,
      does not carry. The indexer has per-file mtime/sha as an INDEPENDENT
      staleness signal, so grandfathering its fingerprint blinds nothing. The
      resolver has no second signal -- this stamp is the only one -- so
      grandfathering it is total.

      The cost this bought was one re-resolve per index on the first run under
      a build that stamps: minutes each, and the same charge the release note
      already tells operators to expect. }
    var ResolverStale: Boolean:= False;
    var PrevRfp: string:= Store.GetMetaValue(RESOLVER_FP_KEY);
    var CurRfp : string:= ResolverFingerprint(Store);
    if PrevRfp <> CurRfp then
    begin
      ResolverStale:= True;
      if SecDbWasEmpty then
        Writeln(Format('  New database (resolver %s).', [CurRfp]))
      else if PrevRfp = '' then
        Writeln(Format('  This DB carries no resolver stamp (-> %s): re-deriving every edge.',
                       [CurRfp]))
      else
        Writeln(Format('  Resolver changed since this DB was resolved (%s -> %s): re-deriving every edge.',
                       [PrevRfp, CurRfp]));
    end;

    { A2: a LIBRARY section must not descend into another platform's folders.
      Computed here, in the CLI, and deliberately NOT in DRagLint.Index.Plan or
      TIndexer.ShouldPruneDir: DLT.T4fs1.ExtractorVersionGuard hashes ALL of
      src\parser, src\preprocess and src\index plus src\core\DRagLint.Core.Indexer.pas,
      so either of those placements would move DRAGLINT_EXTRACTOR_VERSION and bill
      a ~5 h full re-parse for a change that alters no parse. (INBOX-nested-library-
      roots-double-walk.md guessed the Plan side "could be argued as no-bump"; the
      guard as written says otherwise, and the guard is the authority.)
      The globs go into SectionExclude, which ShouldPruneDir matches against a
      directory's BASE NAME at any depth -- the same mechanism a hand-written
      manifest `exclude` entry uses, so this is the automatic form of that
      stopgap and survives a --rebuild from a manifest that never listed it. }
    var LibFilter: TWalkFilter:= AItem.Filter;
    if AItem.Mode = smLibrary then
    begin
      var SibExcl: TArray<string>;
      var PlatResolver: DRagLint.Project.Resolver.TProjectResolver:=
        DRagLint.Project.Resolver.TProjectResolver.Create;
      try
        SibExcl:= SiblingPlatformExcludes(AItem.Platform, PlatResolver.EnumRegistryPlatforms);
      finally
        PlatResolver.Free;
      end;
      if Length(SibExcl) > 0 then
      begin
        LibFilter.SectionExclude:= LibFilter.SectionExclude + SibExcl;
        Writeln(Format('  Platform scope: pruning %d sibling-platform folder(s) from this %s walk (%s).',
                       [Length(SibExcl), AItem.Platform, string.Join(', ', SibExcl)]));
      end;
    end;

    // Apply walk filter from the resolved plan item.
    Indexer.SetWalkFilter(LibFilter);

    // Cross-index dedup: exclude roots already covered by other sections.
    for ExDir in AItem.DedupExcludeRoots do Indexer.AddExcludeRoot(ExDir);

    { --resolve-only skips the walk here for the same reason DoIndex does: the
      walk is skipped OUTRIGHT rather than made a no-op, so the intent is legible
      in the output and a corpus whose files ARE newer is not silently re-parsed
      by a flag that promised not to. The resolve below still runs -- it joins
      the gate on AResolveOnly precisely because ParsedFiles is 0 here. }
    if AResolveOnly then
      Writeln('  Resolve-only: skipping the walk; re-deriving edges from the stored parses.')
    else
    begin
    { PR #10: one outer transaction around the walk, committed a group of files
      at a time -- see FILE BATCH in DRagLint.Storage.SQLite. Closed before the
      eviction below, the first writer after the walk. }
    Store.BeginFileBatch;
    try
    case AItem.Mode of
      smFolderTree, smLibrary:
      begin
        { A2 shape 1: collapse roots that nest inside other roots of this same
          section. The descendant is still added to EvictRoots below, so what the
          section OWNS is unchanged -- only how many times it is VISITED changes.
          Skipping this made ~900 files per platform take the whole skip/parse
          path twice, and on --rebuild parse twice: ~10% of a 5.5 h walk. }
        var WalkRoots: TArray<string>:= CollapseNestedRoots(AItem.Roots, DroppedRoots);
        if Length(DroppedRoots) > 0 then
          Writeln(Format('  Root scope: %d of %d root(s) nest inside another root of this section and are walked via it (%s).',
                         [Length(DroppedRoots), Length(AItem.Roots), string.Join(', ', DroppedRoots)]));
        { The collapsed roots keep their eviction standing. Eviction is bounded to
          EvictRoots, so dropping a nested root from that list would narrow what
          this section may prune and strand rows a rebuild should have removed. }
        for F in DroppedRoots do
          if TDirectory.Exists(F) or TFile.Exists(F) then EvictRoots:= EvictRoots + [F];
        { 2.3 G4LIBDECL: IF Declared(X) / IF X = n name units of the SAME walk; answer them from those
          units' source, as dcc does, instead of the no-evidence heuristic (no DB is asked: the
          section's own DB is the one being written). BuildPlanItem restores the outer source. }
        if APreprocess or (AItem.Mode = smLibrary) then
        begin
          var WalkFiles: TArray<string>:= nil;
          for F in WalkRoots do
            if TDirectory.Exists(F) then WalkFiles:= WalkFiles + Indexer.AdmittedFiles(F, True)
            else if TFile.Exists(F) then WalkFiles:= WalkFiles + [F];
          if APreprocess then InstallPPUnitSource(SectionProfile, nil, nil).AddUnitFiles(WalkFiles, nil);
          { 2.20: Delphi keeps many forms under lib and under source; one of two equal files is enough }
          if AItem.Mode = smLibrary then
          begin
            var Doubled: TArray<string>:= DoubledForms(WalkFiles);
            Indexer.LeaveOutFiles(Doubled);
            if Length(Doubled) > 0 then
              Writeln(Format('  Forms: %d equal copies of a form left out (same name, same content).', [Length(Doubled)]));
          end;
        end;
        for F in WalkRoots do
        begin
          if TDirectory.Exists(F) then begin
            ExpectIndexRunFolder(F = WalkRoots[High(WalkRoots)]);
            Indexer.IndexFolder(F);
            EvictRoots:= EvictRoots + [F];
          end
          { A single-FILE root gets the same isolation the folder walk gives every
            file it visits -- without it, the one arm of this case statement that
            does not go through WalkAndIndex was still unprotected. }
          else if TFile.Exists(F) then
          begin
            IndexOneFileTolerant(Indexer, F);
            EvictRoots:= EvictRoots + [F];
          end
          else Writeln(Format('  (skip, not found) %s', [F]));
        end;
        { The in-scope set of a folder walk is whatever the walk ADMITTED, after
          the exclude globs, the include-only list, the ignore files and the
          dedup roots. Asking the indexer is the only way to get that without a
          second copy of all of those rules. }
        SectionScope:= Indexer.VisitedFiles;
      end;

      smClosure:
      begin
        // AItem.Roots for closure = the .dpr/.dproj paths.
        // Build library roots for exclusion from the closure walk.
        var SecStudio: TTargetStudio:= SectionTargetStudio(AItem);
        if SecStudio.SummaryLine <> '' then Writeln('  ', SecStudio.SummaryLine);
        if SecStudio.Note <> '' then Writeln('  ', SecStudio.Note);
        Resolver:= SecStudio.OpenResolver;
        try
          var SecTail: TArray<string>:= Resolver.ClosureSearchTail(SectionBuild.Platform);
          Cl:= TClosureResolver.Create(Resolver.ClosureLibraryRoots);
          try  // dl:ok nested-try-depth@80fc -- each level frees one object of this one step (store, run, resolver, closure); a routine per level would pass all locals along
            // PP-Task-10: per-config uses-discovery -- honour the SAME profile
            // the indexer uses for this section (default ON; --no-preprocess -> False).
            Cl.SetPreprocess(APreprocess, SectionProfile);
            { Lane INC3: IF names resolve in the used units -- project files
              scanned (registered per closure below), library units from the
              platform library DB. }
            var PPSrc: TPPUnitSourceResolver:= nil;
            var SectionLibrary: string:= '';
            if APreprocess then
            begin
              var PPLibArgs: TArgs:= Default(TArgs);
              PPLibArgs.CheckPlatform:= SectionBuild.Platform;
              if Length(AItem.Roots) > 0 then PPLibArgs.ProjectPath:= AItem.Roots[0];
              SectionLibrary:= if AItem.LibraryResolveDb <> '' then AItem.LibraryResolveDb else ResolveLibraryDb(PPLibArgs);
              PPSrc:= InstallPPUnitSource(SectionProfile, nil, [SectionLibrary]);
            end;
            for F in AItem.Roots do
            begin
              { A project file that is not there is a FAILURE, not a skip. It was
                a skip, and that is the same silent-success bug the standalone
                arm's guard exists to kill: a mistyped path in the manifest gave
                a section that reported success over an index it never wrote. }
              if not TFile.Exists(F) then
              begin
                DeadProjects:= DeadProjects + [Format('project file NOT FOUND: %s', [F])];
                Writeln('  ', DeadProjects[High(DeadProjects)]);
                Continue;
              end;
              // Combine global + section exclude patterns for the closure.
              ExcludePatterns:= Concat( AItem.Filter.GlobalExclude, AItem.Filter.SectionExclude);
              CR:= ResolveTargetClosure(Cl, F, ExcludePatterns, SecTail);
              if PPSrc <> nil then // lane INC3: second pass as in DoIndex
              begin
                var PPMissed: Boolean:= PPSrc.UnknownAnswers > 0;
                PPSrc.AddUnitFiles(CR.Files, CR.SearchPaths);
                if PPMissed then CR:= ResolveTargetClosure(Cl, F, ExcludePatterns, SecTail);
              end;
              for W in CR.Warnings + CR.OptionNotes do Writeln('  ', W);
              var SectionLibDbs: TArray<string>:= nil; { a unit of the library this section resolves against is not missing }
              if PreGate.Active then SectionLibDbs:= [PreGate.LibDb];
              AddListedUnitLines(MissingListedUnits(CR, Resolver.ReadPlatformLibraryPaths(SectionBuild.Platform)), SectionLibDbs,
                ExtractFileName(F) + ': ', MissingUnits,
                function(pName: string): string
                begin
                  Result:= UnreadableLibraryUnit(SectionLibrary, pName);
                end);
              Indexer.SetIncludeContext(APreprocess, CR.SearchPaths); // lane INC: as in DoIndex
              SectionSearchPaths:= CR.SearchPaths; { 1.67 COND-SEL: the copies' include context (last root) }
              if PPSrc <> nil then PPSrc.AddUnitFiles(CR.Files, CR.SearchPaths); // lane INC3
              { Same scope expansion as `index --project` (sibling .dfm + the
                project file). Before this, closure sections indexed .pas/.inc
                only: Loader.sqlite held 84 files, dfm 0, dpr 0. }
              Scope:= DropExcludedDocs(ExpandProjectScope(F, CR.Files), ExcludePatterns);
              { The same fail-loudly rule the standalone `index --project` arm
                applies (DoIndex), unified here so the two arms agree about
                FAILURE as well as about scope. Tested on the EXPANDED SCOPE, not
                on CR.Files: a single-file program over library units only has an
                empty project-local closure by construction and is still a
                legitimate one-file index (OCRPDF-App, ORM3-TestCachedUpdates).
                See ScopeHasIndexableFile for why the test is not Length(Scope).

                Unlike the standalone arm this does NOT exit -- `index --all`
                builds many sections, and one mistyped path must not stop every
                other index from refreshing. The section is failed instead
                (Result := False below), which the caller already turns into a
                non-zero process exit -- and, since 2026-08-28, into a named
                entry in the FAILED sections roll-up. See ReportFailedSections. }
              if not ScopeHasIndexableFile(Scope) then
              begin
                DeadProjects:= DeadProjects + [Format('project file resolved no indexable source: %s', [F])];
                Writeln('  ', DeadProjects[High(DeadProjects)]);
                Continue;
              end;
              { Per file, not per project: one unparseable unit costs itself, and
                the other N-1 members of the closure still index. }
              ExpectIndexRunFiles(Length(Scope));
              for ProjectFile in Scope do IndexOneFileTolerant(Indexer, ProjectFile);
              { Accumulated across the section's project files, so a section that
                names several projects evicts against the UNION of their scopes.
                Per-project eviction would have each project delete the previous
                one's units out of the shared section DB. }
              SectionScope:= Concat(SectionScope, Scope);
              EvictRoots  := Concat(EvictRoots  , ProjectScopeRoots(F, Scope));
            end;
          finally
            Cl.Free;
          end; // try
        finally
          Resolver.Free;
        end; // try
      end; // begin
    end; // case
    DrainTolerant(Indexer); { 1.71 PARWALK: every queued file stored inside the batch }
    finally
      Store.EndFileBatch;
    end; // try
    RereadEdited(Store, Indexer, '  ');
    end;

    { 1.67 COND-SEL (SPEC-COND-INDEX 2.3): the project-copy stage, as in DoIndex --
      after the walk, before the eviction (the copies join SectionScope). A section
      with a dead project skips it: its scope is known to be partial. }
    CondRun:= Default(TCondSelectRun);
    if (AItem.Mode = smClosure) and (not AResolveOnly) and (Length(DeadProjects) = 0) and (Length(SectionScope) > 0) then
    begin
      var CondIn: TCondSelectInputs:= Default(TCondSelectInputs);
      CondIn.Setting    := ACondCopies;
      CondIn.LibraryResolve:= AItem.LibraryResolve; { OD-4: auto copies only for a libraryResolve section }
      if AItem.LibraryResolveDb <> '' then CondIn.LibraryDbs:= [AItem.LibraryResolveDb]
      else CondIn.LibraryDbs:= CondSelectLibraryDbs(Default(TArgs), SectionBuild.Platform);
      CondIn.Build      := SectionBuild;
      CondIn.SearchPaths:= SectionSearchPaths;
      CondIn.Scope      := SectionScope;
      CondIn.DryEvict   := ANoPrune;
      for var Peer: TPlanSection in Peers do
        if Peer.Mode = smClosure then CondIn.KeepOthers:= True; { its copies are in the same project_copies table }
      { 1.70 LIBSPEED2: a NEW section index bound against a READY platform library may take the copies' finished rows
        from a seed, as `index --project --library-db` does. The library the calls pass will bind against (the pre-walk
        gate's) joins the key; the stage below adopts only when that same library is attached. }
      var SeedLibReady: Boolean:= PreGate.Active and (PreGate.State = lrReady) and (PreGate.LibDb <> '') and TFile.Exists(PreGate.LibDb);
      if SecDbWasEmpty and not (ARebuild or AForceReparse) and SeedLibReady then
      begin
        CondIn.SeedKeyBase  := CondSeedKeyOf(string.Join('|', ['all', BoolToStr(DParser.EmitUsageRefs, True),
          BoolToStr(ADocs.CaptureLooseComments, True), ADocs.ImplPrecedence, ADocs.AllowBlankLineGap.ToString,
          string.Join(';', LibFilter.GlobalExclude + LibFilter.SectionExclude + LibFilter.IncludeOnly + AItem.DedupExcludeRoots),
          BoolToStr(LibFilter.UseIgnoreFiles, True), BoolToStr(LibFilter.SqlOnlyMS, True), LibFilter.MaxFileKB.ToString]),
          IndexerFingerprint(Store, APreprocess, SectionBuild.Platform, SectionCfgLimb) + '|' + CurRfp, IndexProfileDigest(SectionBuild));
        CondIn.SeedLibraries:= [PreGate.LibDb];
      end;
      CondRun:= RunCondSelectStage(Store, Indexer, CondIn);
      for var CondLine: string in CondRun.Lines do Writeln('  ', CondLine);
      SectionScope:= SectionScope + CondRun.CopyPaths;
    end;

    { OUT-OF-SCOPE EVICTION -- drop rows for files that still EXIST and are no
      longer part of this section. Without it a --recompile of a manifest section
      could only ever ADD, so a unit removed from a .dproj or a tree a new
      `exclude` now covers would answer queries forever.

      BEFORE the resolve passes, the same ordering PruneMissingFiles uses, so
      unit_uses.target_file_id and the ancestry / helper / call edges are
      recomputed against the survivors.

      SKIPPED WHEN A PROJECT FILE FAILED TO RESOLVE. The section is failing
      anyway (below), and SectionScope then holds only the healthy projects'
      files -- while EvictRoots may still cover a sibling directory the dead
      project's units live in. Evicting on a scope that is known to be partial is
      how a typo in a manifest turns into data loss.

      --no-prune MAKES IT DRY, IT DOES NOT MAKE IT SILENT. The sweep is still
    computed and still reported -- as "would remove" -- and nothing is deleted.
    A flag that merely skipped the call would leave an operator facing a
    multi-gigabyte Library sweep with no way to see what it is about to take. }
    { 2.6 INDEXTAIL26-2: sections that share this database must not evict each other's files, so what the
      peers cover joins the scope. A peer whose project cannot be resolved covers an unknown set: nothing is
      evicted then, for the reason given above for this section's own dead projects. }
    var PeersKnown: Boolean:= True;
    if (Length(DeadProjects) = 0) and (Length(SectionScope) > 0) then
      PeersKnown:= AddPeerFiles(Peers, Store, DParser, ADocs, ABuildConfig, SectionScope);
    if (Length(DeadProjects) = 0) and PeersKnown and (Length(SectionScope) > 0) then
    begin
      Evicted:= Store.EvictOutOfScopeFiles(EvictRoots, SectionScope, ANoPrune);
      if Length(Evicted) > 0 then
      begin
        if ANoPrune then
          Writeln(Format('  scope: WOULD REMOVE %d indexed file(s) no longer in this section (suppressed by --no-prune):', [Length(Evicted)]))
        else
          Writeln(Format('  scope: evicted %d indexed file(s) no longer in this section:', [Length(Evicted)]));
        PrintSweepSample(Evicted, '    ');
      end;
    end;

    { GUARDED, v0.86 -- see the long note at the DoIndex call site for why, and
      for the rule that this condition must name every writer above it. This
      function's writers are ClearAllFiles (ARebuild), the Indexer.IndexFolder
      walk, and EvictOutOfScopeFiles; there is no prune here. No extra stores
      term either: this call resolves against THIS section's database only.

      THIS is the site that produced the multi-hour "hang". A Library section
      re-run with --recompile finds every file up to date, prints nothing at all
      because skipping is silent, and then spent 2,252 s on the call pass alone
      re-deriving links that already held over a 2 GB corpus.

      Only the call pass is guarded -- see the DoIndex note for why the other
      three stay unconditional (they are the repair path, and they cost ~21 s
      together on that same index). }
    { 2.2 LSPS7P: every lsp edge goes BEFORE the DL stages, so they derive from DL edges alone (DRagLint.Index.LspEdges). }
    DropLspEdges((Store as TSQLiteSymbolStore).GetConnection);
    IndexRunFilesDone(Store);
    RunLinkStages('  ', Store, Indexer); { B-24: the one stage list }
    { CallEdgesNeedRebuild: see the DoIndex site for the full argument. Short
      version -- "no file changed" only implies "every edge still holds" if the
      edges existed to begin with, and this is the path `index --all` takes, so
      omitting it here would leave every manifest-driven reindex unable to repair
      a dropped or emptied call_edges. }
    { A STALE RESOLVER VOIDS THE EDGES, so they are dropped rather than
      re-derived in place. Two reasons, and the first is correctness: edges this
      build would no longer produce must not survive because their file happened
      not to change. The second is that ResolveCallTargets picks its own scope
      from what changed, so without the clear it would run a SCOPED pass over
      the handful of changed files and leave the rest of the database on the old
      resolver -- which is precisely the 2026-08-30 failure, reproduced by the
      fix meant to prevent it. ClearCallEdges also nulls refs.symbol_id. }
    { 1.41 IDX-HALFREAD: the clear is DEFERRED into the calls pass's transaction
      (ResolveCallsClearingFirst), so readers never see the cleared state. RanCalls
      below is True whenever this is. }
    { 1.67 COND-SEL (COND-ORACLE request): a changed copy set moves edges of unchanged files too -- re-derive all. }
    var ClearEdgesInPass: Boolean:= ResolverStale or AResolveOnly or CondRun.SetChanged;
    { A sweep writes no file, so the gate's mark did not fire; same reason (InstallIndexStandDownGate). }
    if (Length(Evicted) > 0) or (Length(CondRun.Evicted) > 0) then Store.SetMetaValue(RESOLVER_FP_KEY, '');
    { Library-first resolve: a DB marked `pending` whose library is ready now re-resolves even when no file changed. }
    { SecPlatform: computed once, before the pre-walk gate (lf-order). }
    var LibRun: TLibraryRun:= PlanLibraryResolve(Store, AItem.LibraryResolve and (AItem.Mode <> smLibrary), SecPlatform, AItem.DbPath, ItemDproj, '',
      AItem.LibraryResolveDb);
    { 1.67 COND-SEL: an evicted or a changed copy set moved the corpus as a sweep does. }
    var SectionMoved: Boolean:= (Length(Evicted) > 0) or (Length(CondRun.Evicted) > 0) or CondRun.SetChanged;
    var RanCalls: Boolean:= (Indexer.ParsedFiles > 0) or ARebuild or SectionMoved or
       Store.CallEdgesNeedRebuild or ResolverStale or AResolveOnly or LibRun.Decision.RunPass;
    var SectionLibs: TArray<ISymbolStore>:= nil;
    var SectionGate: TLibraryGate:= Default(TLibraryGate);
    if RanCalls then
    begin
      { item 4: the opt-in library store, opened once for both stages; none when the key is off or the
        library is not READY (lf-ready's gate re-probes quietly). LibRun (lf-marker) decided RunPass above
        and FinishLibraryResolve writes the marker below; SecPlatform (lf-order) names the platform. }
      SectionLibs:= ManifestLibraryStores(LibRun.Wanted, SecPlatform, ItemDproj, AItem.DbPath, Store, SectionGate, AItem.LibraryResolveDb);
      { 1.70 LIBSPEED2: adopted copies keep their bindings when the seed's library is the one attached; the pass is scoped
        to the section's own files. Else the new index's stale resolver clears and re-derives every edge, as without a seed. }
      if CondRun.Seed.Adopted and (Length(SectionLibs) > 0) and SameText(ExpandFileName(SectionGate.LibDb), ExpandFileName(PreGate.LibDb)) then
        ClearEdgesInPass:= False;
      Stage('  ', 'calls', procedure begin ResolveCallsClearingFirst(Store, ClearEdgesInPass, SectionLibs); end); { v14 (D5): resolve call sites to target symbols }
      Stage('  ', 'dispatch', procedure begin Store.ResolveDispatch(SectionLibs); end); { 2026-10-26: overrides / implements / classref args, derived from the edges }
    end
    else
      Writeln('  stage: calls -- skipped, no file changed, so every call edge already holds.');
    FinishLibraryResolve(Store, LibRun, RanCalls, Length(SectionLibs) > 0, '  ', AItem.DbPath);
    { v156 INT (CON-I request, spec 2.5): index --all refreshes the field repository copy + caption concepts of a project section too }
    if (AItem.Mode <> smLibrary) and (ItemDproj <> '') and not AResolveOnly then TIndexPassHooks.RunRepoCopy(Store, ExpandFileName(ItemDproj));
    { Purity v2: a VERDICT is derived from the edges, so it runs whenever they
      were re-derived -- and ALSO when a per-file reindex recreated symbol_facts
      rows with NULL verdicts while the calls pass was skipped (PurityNeedsRun). }
    if RanCalls or Store.PurityNeedsRun then
      Stage('  ', 'purity', procedure begin RunPurityStage(Store); end)
    else
      Writeln('  stage: purity -- skipped, calls did not run and every routine already carries a verdict.');
    { xj-5: concept-search table; incremental, backfills from existing rows (no re-parse). }
    Stage('  ', 'search', procedure begin Store.BuildSymbolSearch; end);
    RunLspEdgeStage('  ', Store, AItem.DbPath); { 2.2 LSPS7P: LAST, after every DL-derived stage }
    { The checkpoint below folds the -wal in and is NOT free on a multi-gigabyte
      index, so it is announced too: it is the last thing between the operator
      and the section summary, and an unannounced pause there reads exactly like
      the hang this instrumentation exists to rule out. }
    Elapsed:= T0.Elapsed.TotalSeconds;

    var PlatSuffix:= '';
    if AItem.Platform <> '' then PlatSuffix:= ' [' + AItem.Platform + ']';
    { A section whose project file resolved nothing FAILS, and says so in a shape
      no reader can mistake for "this project is just small". The healthy roots of
      the same section have already been indexed above, and the sections after
      this one still run. }
    if Length(DeadProjects) > 0 then
    begin
      for ProjectFile in DeadProjects do
        Writeln(ErrOutput, Format('ERROR: section %s%s: %s', [AItem.Name, PlatSuffix, ProjectFile]));
      Writeln(Format('=== %s%s -> %s : FAILED, %d project file(s) yielded no source (files=%d symbols=%d) [%.1fs] ===',
                     [AItem.Name, PlatSuffix, AItem.DbPath, Length(DeadProjects), Store.CountFiles, Store.CountSymbols, Elapsed]));
      Exit(False);
    end;
    { The section walked to completion, so the parse in this DB really was
      produced by THIS engine -- only now may the fingerprint be recorded. A
      section that failed above exits before this point and deliberately leaves
      the OLD fingerprint in place, so the next run re-parses it. A --resolve-only
      section walked nothing: it stamps only what it can vouch for. }
    if AResolveOnly then CommitAfterResolveOnly(Store, APreprocess, SectionBuild.Platform, SectionCfgLimb)
    else CommitIndexerFingerprint(Store, APreprocess, SectionBuild.Platform, SectionCfgLimb, Length(Peers) > 0);
    FinishIndexRunMark(Store);
    { The manifest path must stamp the scan type too, and this is the site that
      matters MOST: nearly every project database is built through
      `index --all --only <Section>`, not through a bare `index`. Stamping only
      in DoIndex would have left the common case unmarked and the refusal there
      falling back to the _D-RAG folder heuristic for ever.

      smClosure is the project model -- the section's roots are .dpr/.dproj
      paths and its files are that project's members. smFolderTree and
      smLibrary both walk folders, which is the library model. }
    if AItem.Mode = smClosure then
      Store.SetMetaValue(SCAN_TYPE_KEY, SCAN_TYPE_PROJECT)
    else
      Store.SetMetaValue(SCAN_TYPE_KEY, SCAN_TYPE_LIBRARY);
    if (AItem.Mode = smClosure) and not AResolveOnly then
    begin
      var Typed: TIndexBuildOptions:= Default(TIndexBuildOptions); { what a renewal has to repeat }
      if Length(AItem.Roots) = 1 then Typed.ProjectExt:= ExtractFileExt(AItem.Roots[0]);
      Typed.Config      := ABuildConfig;
      Typed.NoPreprocess:= not APreprocess;
      Store.SetMetaValue(INDEX_BUILD_META_KEY, Typed.AsMark);
    end;
    { D27: the project tag, from the ONE project file a closure section roots at.
      A multi-root or folder section names no single project, so it records none
      and its readers fall back to the DB base name, as before.

      "Records none" must CLEAR, not merely skip (TH-3, 2026-09-28): a DB stamped
      while its section had one root kept that project's name after the section
      grew a second, so every fact written through it claimed a project the
      section no longer is. Pinned by DLTester DLT.T4cs2.IndexAllProjectTagStamp. }
    if (AItem.Mode = smClosure) and (Length(AItem.Roots) = 1) then
      Store.SetMetaValue(PROJECT_TAG_KEY, SanitizeProjectTag(TPath.GetFileNameWithoutExtension(AItem.Roots[0])))
    else
      Store.SetMetaValue(PROJECT_TAG_KEY, '');
    { Item 1a: everything above -- the fingerprints and the scan_type stamp
      especially -- can still be sitting in the -wal at this point. Fold it in
      so the section's database is self-contained the moment the section
      finishes, rather than whenever this process happens to close. `index
      --all` builds many sections in one process and is exactly the run someone
      copies a database out of while it is still going. }
    { 1.70 LIBSPEED2: a section that parsed and resolved its copies itself against the seed's library writes the seed }
    if (Length(SectionLibs) > 0) and (CondRun.Seed.Path <> '') and (Indexer.FailedFiles = 0) and
       SameText(ExpandFileName(SectionGate.LibDb), ExpandFileName(PreGate.LibDb)) then
    begin
      var SeedLine: string:= SaveCondSeed(Store, CondRun.Seed);
      if SeedLine <> '' then Writeln('  ', SeedLine);
    end;
    Stage('  ', 'checkpoint', procedure begin Store.Checkpoint; end);
      { ONE Format, ONE Writeln -- deliberately. Concurrent section workers
      interleave on this stream and SHRED multi-part output: the 2026-09-08
      re-parse log has mangled lines at 815 and 1072 among others, and a summary
      that can be torn in half is a summary a searcher can miss. Building the
      whole line first makes the write atomic in practice.

      refs joins files/symbols because "did this section actually extract
      anything" is not answerable from files+symbols alone -- a section can
      index every file and still resolve nothing.

      files= is a STOCK -- rows in the database, whatever run wrote them --
      while walked/attempted/up-to-date are FLOWS this run actually paid for.
      They were once labelled parsed=/skipped=, which read as if they measured
      the same population as files= and did not. `parsed` is incremented BEFORE
      the parse, by contract (see IIndexer: deliberately an upper bound, so the
      caller can gate the whole-DB resolve passes), so it counts files whose
      parse RAISED and never got a row -- which is how a HEALTHY run printed
      parsed=7003 against files=6993 and read as arithmetic gone wrong.
      `skipped` meanwhile named a population DISJOINT from the log's own SKIP
      lines: it counts up-to-date skips only, never the size-guard skip nor a
      parse failure. Same numbers, honest labels.

      walked= is Length(VisitedFiles): unique paths ADMITTED to the walk,
      recorded before every skip. It is what makes files= readable, because
      files - walked is the rows this run never visited and never evicted --
      eviction is bounded to EvictRoots, so a row outside them survives forever.

      Throughput is here so the NEXT run can be estimated from the last one
      instead of guessed. The 12.5-hour figure in this repo's own history was
      wrong by more than 2x against a measured 6 h 04 m, and nobody could tell,
      because no run ever reported a rate.

      Per-file store failures (IIndexer.FailedFiles, F1 2026-10-25) are NOT a
      field here: the trailer's shape is pinned by guards, and a failure must be
      LOUD, so it gets its own stderr line below and fails the section. }
    { The rate's numerator is ATTEMPTED, not the row count. Store.CountFiles is
      a stock, so using it here divided the WHOLE CORPUS by this run's wall
      clock: an incremental run that re-parsed three files claimed hundreds of
      files/min, and --resolve-only quoted a rate for a walk that never
      happened. When nothing was attempted there is no rate to report and 'n/a'
      is the honest answer rather than a large and meaningless number. Elapsed
      spans the four whole-DB resolve passes and the checkpoint as well as the
      walk, so this is a SECTION rate, not a parser rate. }
    var RateStr: string:= 'n/a';
    if (Elapsed > 0) and (Indexer.ParsedFiles > 0) then
      RateStr:= Format('%.0f attempted/min', [Indexer.ParsedFiles / Elapsed * SecsPerMin]);
    { DEC-15 committed=: attempted files whose rows actually LANDED this run.
      attempted is an upper bound by contract (counted before the parse); the
      only way an attempt ends without a commit is a rolled-back file
      transaction, which IIndexer.FailedFiles counts, so committed =
      attempted - failed. Derived HERE (not in TIndexer) so the extraction
      surface stays untouched. Appended AFTER up-to-date= to keep the existing
      field order; fields keep their meanings. }
    var SectionFailedFiles: Integer:= Indexer.FailedFiles;
    var SectionCommitted: Integer:= Max(0, Indexer.ParsedFiles - SectionFailedFiles);
    var SectionLeftOut: TLeftOutCounts:= Indexer.LeftOut; { a section has an indexer of its own }
    Writeln(Format('=== %s%s -> %s : files=%d symbols=%d refs=%d walked=%d attempted=%d up-to-date=%d committed=%d [%.1fs, %s] parse-errors=%d skipped-non-unit=%d%s ===',  // dl:ok locale-sensitive-conversion@292c -- REVIEWED 2026-12-23 v250 LIBNONUNIT25: the %.1f elapsed is pre-existing; this change only appended skipped-non-unit=
      [AItem.Name, PlatSuffix, AItem.DbPath, Store.CountFiles, Store.CountSymbols,
       Store.CountReferences, Length(Indexer.VisitedFiles), Indexer.ParsedFiles,
       Indexer.SkippedUpToDate, SectionCommitted, Elapsed, RateStr, SectionLeftOut.ParseErrors, Indexer.SkippedNonUnitFiles, SectionLeftOut.Fields(' ')]));
    WriteLeftOut(SectionLeftOut);
    WriteIndexPages(Store, AItem.DbPath, '    ');
    WriteMissingUnits(MissingUnits);
    { F1: a section with a file that failed to store is a FAILED section -- the
      failed file keeps its old rows. Read the count before the warm below
      releases the indexer. The rule cache is still warmed: the rows that did
      commit are real. }
    if SectionFailedFiles > 0 then
    begin
      Flush(Output);
      Writeln(ErrOutput, Format('ERROR building section %s%s: %d file(s) FAILED to index (see the ERROR indexing lines above)',
        [AItem.Name, PlatSuffix, SectionFailedFiles]));
      Flush(ErrOutput);
    end;
    { Warm the `lint <file>` rule cache for a PROJECT section, after releasing this
      section's write connection (see the same block in DoIndex). A library
      section has no project rules to cache. }
    Indexer:= nil; { it holds its own reference to the store -- see DoIndex }
    Store:= nil;
    { The section's writes are over: the next section, or another run, may index
      this database now (a sequential --all held every section's lock to the end). }
    ReleaseIndexLock(AItem.DbPath);
    if AItem.Mode = smClosure then
      WarmRuleCacheAfterIndex(AItem.DbPath, RuleCacheLibraryDb(Default(TArgs)));
    Result:= SectionFailedFiles = 0;
  except
    on E: Exception do
    begin
      var PlatSuffix:= '';
      if AItem.Platform <> '' then PlatSuffix:= ' [' + AItem.Platform + ']';
      Writeln(ErrOutput, Format( 'ERROR building section %s%s: %s: %s', [AItem.Name, PlatSuffix, E.ClassName, E.Message]));
      Flush(ErrOutput);
      ReleaseFailedSection(AItem.Name + PlatSuffix, AItem.DbPath, Indexer, Store);
      Result:= False;
    end;
  end; // try
end; // function

function BuildPlanItem(const AItem: TPlanSection; const ADocs: TDocConfig; APreprocess: Boolean = True;  // dl:ok too-many-parameters@ca1e -- REVIEWED 2026-12-21 v230 G1UNITSRC: the scoping wrapper repeats BuildPlanItemInScope's signature 1:1 so every caller stays unchanged
  AForceReparse: Boolean = False; ARebuild: Boolean = False; ANoPrune: Boolean = False;
  AResolveOnly: Boolean = False; const ABuildConfig: string = ''; AWaitLibraryMin: Integer = 0;
  ARequireLibrary: Boolean = False; const ACondCopies: string = ''): Boolean;
begin
  var OuterSource: IPPUnitSource:= PPUnitSource;
  PPSetUnitSource(nil);
  try
    Result:= BuildPlanItemInScope(AItem, ADocs, APreprocess, AForceReparse, ARebuild, ANoPrune, AResolveOnly,
      ABuildConfig, AWaitLibraryMin, ARequireLibrary, ACondCopies);
  finally
    PPSetUnitSource(OuterSource);
  end;
end;
/// <summary>Waits for ANY child in the --jobs pool to finish and reaps it: reads
/// its exit code, closes its handle and compacts the pool.</summary>
/// <param name="AHandles">The pool of child process handles; only the first ACount are live.</param>
/// <param name="AItemIdx">The plan item of each pooled handle, kept parallel to AHandles.</param>
/// <param name="ACount">Live entries, 1..MAXIMUM_WAIT_OBJECTS; decremented on success.</param>
/// <param name="AItem">The plan item index of the reaped child (success only).</param>
/// <param name="AExitCode">The reaped child's exit code (success only).</param>
/// <returns>False when the wait itself failed (WAIT_FAILED, or any result outside
/// the signalled range); the pool is then left untouched.</returns>
/// <remarks>F9 (deep review 2026-10-25): both pool loops used to map a failed wait
/// to slot 0, read a STILL-RUNNING child's exit code (259, counted as a failure)
/// and close its handle. On False this has written the wait result and
/// GetLastError to stderr; the caller decides what the unknown outcomes mean.</remarks>
function ReapOneChild(var AHandles: TArray<THandle>; var AItemIdx: TArray<Integer>; var ACount: Integer;
  out AItem: Integer; out AExitCode: DWORD): Boolean;
begin
  AItem    := -1;
  AExitCode:= 0;
  var WaitRes: DWORD:= WaitForMultipleObjects(DWORD(ACount), @AHandles[0], False { bWaitAll }, INFINITE);
  { WAIT_OBJECT_0 is 0, so the lower bound of the signalled range is implicit
    for a DWORD (an explicit `>=` is W1022, always true). }
  if WaitRes >= WAIT_OBJECT_0 + DWORD(ACount) then
  begin
    var Err: DWORD:= GetLastError;
    Writeln(ErrOutput, Format('ERROR: index --all --jobs: WaitForMultipleObjects returned %d (GetLastError=%d: %s); '
      + 'the outcome of the %d running section(s) is unknown', [WaitRes, Err, SysErrorMessage(Err), ACount]));
    Exit(False);
  end;
  var Slot: Integer:= Integer(WaitRes - WAIT_OBJECT_0);
  GetExitCodeProcess(AHandles[Slot], AExitCode);
  CloseHandle(AHandles[Slot]);
  { Read the plan item BEFORE the compaction swap below overwrites this slot. }
  AItem:= AItemIdx[Slot];
  if Slot < ACount - 1 then
  begin
    AHandles[Slot]:= AHandles[ACount - 1];
    AItemIdx[Slot]:= AItemIdx[ACount - 1];
  end;
  Dec(ACount);
  Result:= True;
end;

{ ONE PLACE THAT DECIDES WHAT A FAILED RUN LOOKS LIKE, so the two driver loops
  below cannot drift apart in what they report. They already have separate
  bookkeeping and separate exit-code arithmetic; giving them separate wording
  for the same event is how a summary ends up existing on one path only.

  WHY A ROLL-UP AT ALL, when every failure is already announced. It is announced
  ONCE, inline, at the moment it happens. `index --all` over the real manifest
  builds 27 sections and prints thousands of lines, so a section that failed
  early is off the top of the scrollback long before the run ends -- and the run
  then finishes with an ordinary per-section trailer that looks like success.
  Exit code 1 says SOMETHING failed and never says what, which leaves the
  operator's last question -- "did anything fail, and which?" -- answerable only
  by scrolling. On a scripted sweep nobody scrolls.

  SILENT WHEN NOTHING FAILED, deliberately. A roll-up printed unconditionally is
  one more line nobody reads, and it would make the loud case look exactly like
  the quiet one. tests\autotest\run_index_all_failed_section_summary.ps1 pins
  that as N2, alongside N1 -- that the list names only what actually failed.

  NOT A BEHAVIOUR CHANGE. Both loops already continued past a failing section
  and already returned 1; measured against the engine before this was written.
  This adds the missing report, and the guard's C1/C2/C3 pin the continuing and
  the exit code so the report cannot be bought by making a failure fatal. }
function ReportFailedSections(const AFailed: TArray<string>; ATotal: Integer): Integer;
begin
  if Length(AFailed) = 0 then Exit(0);
  { FLUSH STDOUT FIRST, and this is not defensive noise -- it was measured.
    The per-section trailers go to Output and the roll-up to ErrOutput. When
    stdout is a CONSOLE or a FILE the two interleave in real time and the
    roll-up lands last, where it belongs. When stdout is a PIPE it becomes
    fully buffered while stderr stays unbuffered, so the roll-up overtakes
    trailers that have not been written yet and appears in the MIDDLE of the
    log -- observed doing exactly that. A pipe is how a scripted sweep
    captures this, which is the reader this line exists for. }
  Flush(Output);
  Writeln(ErrOutput, Format('FAILED sections (%d of %d): %s',
                            [Length(AFailed), ATotal, string.Join(', ', AFailed)]));
  Flush(ErrOutput);
  Result:= 1;
end;

{ The section's name as the operator sees it EVERYWHERE ELSE: BuildPlanItem
  suffixes the platform in exactly this shape, and a roll-up spelled differently
  would not grep against the inline ERROR line it summarises. The suffix is also
  what makes the list unambiguous -- two sections may share a Name and differ
  only by Platform. }
function SectionLabel(const AItem: TPlanSection): string;
begin
  Result:= AItem.Name;
  if AItem.Platform <> '' then Result:= Result + ' [' + AItem.Platform + ']';
end;

/// <summary>The distinct section names of APlan, sorted, as the "selectable"
/// hint of `index --all --only` prints them.</summary>
/// <param name="APlan">The plan after --platform filtering and before --only.</param>
/// <returns>One entry per section NAME (case-insensitive). A name the plan
/// expanded for more than one platform reads "Library (Win32, Win64)"; a name
/// with one platform or none reads as the bare name, which is what --only takes.</returns>
/// <remarks>ResolvePlan emits one item per platform for a library section, so
/// listing Plan.Items verbatim printed "Library, Library" when no --platform
/// narrowed it -- two entries for one selectable name. The count the hint
/// prints is Length(Result), i.e. the number of distinct names.</remarks>
function SelectableSectionLabels(const APlan: TIndexPlan): TArray<string>;
var
  Names: TArray<string>;
  Plats: TArray<TArray<string>>;
  PS   : TPlanSection;
  Found: Integer;
  i    : Integer;
begin
  Names:= nil;
  Plats:= nil;
  for PS in APlan.Items do
  begin
    Found:= -1;
    for i:= 0 to High(Names) do
      if (Found < 0) and SameText(Names[i], PS.Name) then Found:= i;
    if Found < 0 then
    begin
      Names:= Names + [PS.Name];
      SetLength(Plats, Length(Names));
      Found:= High(Names);
    end;
    if PS.Platform <> '' then Plats[Found]:= Plats[Found] + [PS.Platform];
  end;
  SetLength(Result, Length(Names));
  for i:= 0 to High(Names) do
    Result[i]:= if Length(Plats[i]) > 1 then Format('%s (%s)', [Names[i], string.Join(', ', Plats[i])]) else Names[i];
  TArray.Sort<string>(Result);
end;

procedure ReportManifestRefusal(const AVerb, AError: string);
begin
  Writeln(ErrOutput, 'ERROR: ', AVerb, ': refusing to write -- the manifest could not be parsed: ', AError);
  Writeln(ErrOutput, '       Fix that file and re-run. A write verb does not fall back to the part that did parse.');
end;

/// <summary>A WRITE verb's refusal of a manifest that TManifestIO.Load could not
/// fully parse (1.20.4 Task 4).</summary>
/// <param name="AVerb">Verb name for the message prefix.</param>
/// <param name="AManifest">What Load returned.</param>
/// <returns>True (having said why on stderr) when AManifest.LoadError is set;
/// the caller then exits 2.</returns>
/// <remarks>Load keeps going past a bad file so a READ verb can still answer,
/// but what it returns is then only the part that parsed: a bad LOCAL
/// .drag-lint.json leaves the GLOBAL manifest in force, and a bad global leaves
/// no sections. A write must never run on that silently.</remarks>
function ManifestWriteRefused(const AVerb: string; const AManifest: TIndexManifest): Boolean;
begin
  Result:= AManifest.LoadError <> '';
  if Result then ReportManifestRefusal(AVerb, AManifest.LoadError);
end;

/// <summary>Closes the index store of a run whose stand-down was taken and ends the process (DEC-13).</summary>
/// <param name="AStore">The writer store; no transaction may be open on it.</param>
/// <param name="ALine">The stderr line that says where the run stopped.</param>
/// <remarks>Clears the resolver stamp (the next run re-derives every edge), CloseForStandDown (the open file
/// batch commits, the deferred text indexes are finished, the WAL is checkpointed), answers `exiting` and
/// Halts with CONTROL_EXIT_STOOD_DOWN. Never returns.</remarks>
procedure StandDownIndexStore(AStore: TObject; const ALine: string); noreturn;
begin
  Writeln(ErrOutput, ALine);
  if AStore is TSQLiteSymbolStore then
  begin
    try
      TSQLiteSymbolStore(AStore).SetMetaValue(RESOLVER_FP_KEY, '');
    except
      { best effort: the stamp only makes the next run re-resolve }
    end;
    FlushIndexRunMark(AStore); { 2.6: the database says how far this run came }
    TSQLiteSymbolStore(AStore).CloseForStandDown;
  end;
  Flush(Output);
  Flush(ErrOutput);
  BatchChannelClose;
  Halt(CONTROL_EXIT_STOOD_DOWN);  // dl:ok halt-in-library@dcbb -- REVIEWED 2026-11-19 SLZ-MARK: control-channel stand-down must end the process after the flush
end;

/// <summary>Installs the between-files stand-down gate on the storage layer (DEC-13).</summary>
/// <remarks>Once the batch channel's request is taken, the next file the walk is about to
/// open stops the run: the resolver stamp is cleared (the next run re-derives every edge,
/// because the files written so far were never resolved), the WAL is checkpointed, the
/// connection is closed, `exiting` is answered and the process ends with
/// CONTROL_EXIT_STOOD_DOWN. No file transaction is open at that point, so no file row is
/// half written; every committed file is up to date and the same command resumes.
/// <para>THE GATE ALSO MARKS THE RESOLVE INCOMPLETE. Before the first file a run writes, it clears
/// the resolver stamp; CommitIndexerFingerprint writes it back once the resolve pass completed. A
/// file's re-parse cascades its call edges away and its up-to-date row commits before the pass does,
/// so a run killed in between used to leave a next plain run with nothing to re-parse, a matching
/// stamp and "calls -- skipped": those edges stayed lost until the file next changed. An absent
/// stamp is stale, so that run now re-derives every edge. A run that writes no file never fires
/// this. Installed with or without a batch channel. Guard:
/// DLTester DLT.T4cs2.IndexKillResolveGuard.</para></remarks>
procedure InstallIndexStandDownGate;
begin
  { Test seam (DLTester DLT.T4fs6.ControlChannelGuard): slows each file so a stand-down can land mid-walk. }
  var FileDelayMs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS'), 0);
  GFileTxGate:= procedure(AStore: TObject)
    begin
      if FileDelayMs > 0 then Sleep(FileDelayMs);
      if (AStore is TSQLiteSymbolStore) and (TSQLiteSymbolStore(AStore).GetMetaValue(RESOLVER_FP_KEY) <> '') then
        TSQLiteSymbolStore(AStore).SetMetaValue(RESOLVER_FP_KEY, '');
      TickIndexRunMark(AStore);
      if not BatchStandDownTaken then Exit;
      StandDownIndexStore(AStore, 'index: stopped by a maintenance stand-down between files; the database is consistent. Re-run the same command to resume.');
    end;
  { 1.69 L-CTRLPIPE: the same close for a stand-down taken INSIDE a file or the calls stage, once the
    caller rolled its transaction back (DRagLint.Core.ControlChannel.BatchStandDownExit). }
  GBatchStandDownExit:= procedure(AStore: TObject)
    begin
      StandDownIndexStore(AStore, 'index: stopped by a maintenance stand-down inside a file or the calls stage (that work was rolled back); the database is consistent. Re-run the same command to resume.');
    end;
end;

/// <summary>Asks every child of an `index --all --jobs N` pool to stand down (the parent stops spawning).</summary>
/// <param name="AHandles">Process handles of the running children.</param>
/// <param name="ACount">How many entries of AHandles are live.</param>
procedure ForwardStandDownToChildren(const AHandles: TArray<THandle>; ACount: Integer);
const
  CONNECT_MS = 2000;
begin
  for var K:= 0 to ACount - 1 do
  begin
    var Reply, Err: string;
    ControlRequest(ControlPipeNameFor(GetProcessId(AHandles[K])), CONTROL_MSG_SHUTDOWN, CONNECT_MS, Reply, Err);
  end;
end;
/// <summary>x11 (idea: outside PR #11, Jonathas Paiva, "the project's own
/// Delphi"): sets the PREPROCESSOR's CompilerVersion (VER&lt;N&gt;0,
/// CompilerVersion, RTLVersion) for ONE manifest section of `index --all`.
/// --target-compiler wins (already applied run-wide by
/// ApplyPreprocessCompilerVersion, so nothing is changed); else the
/// ProjectVersion of the section's .dproj (a .dpr root: its sibling .dproj);
/// else the installed RAD Studio.</summary>
/// <param name="AItem">The plan section about to be built.</param>
/// <param name="AArgs">The parsed command line (--target-compiler).</param>
/// <remarks>Process-wide state: call it before EACH BuildPlanItem of a
/// sequential loop, so a section never inherits the previous section's
/// Delphi. A `--jobs N` child runs that same loop for its one section.
/// Silent: an unmappable ProjectVersion falls back to the installed Delphi.</remarks>
procedure ApplySectionCompilerVersion(const AItem: TPlanSection; const AArgs: TArgs);
var
  V    : Integer;
  Err  : string ;
  Dproj: string ;
begin
  if Trim(AArgs.TargetCompiler) <> '' then Exit;
  Dproj:= '';
  if (AItem.Mode = smClosure) and (Length(AItem.Roots) > 0) then Dproj:= AItem.Roots[0];
  if SameText(ExtractFileExt(Dproj), '.dpr') then Dproj:= ChangeFileExt(Dproj, '.dproj');
  if not (SameText(ExtractFileExt(Dproj), '.dproj') and TFile.Exists(Dproj)
    and ResolveTargetCompiler(TARGET_COMPILER_AUTO, '', '', Dproj, V, Err)) then
    V:= CompilerVersionOfStudioRoot(TStudioEnv.RootOrEmpty);
  SetTargetCompilerVersion(V);
end;
/// <summary>Index of the first plan item that writes a database (2.6 INDEXTAIL26).</summary>
/// <param name="AItems">The plan, in run order.</param>
/// <param name="ADbPath">The database, in any spelling.</param>
/// <returns>The item's index, -1 when no item writes that database.</returns>
/// <remarks>--rebuild clears the WHOLE database, so only the first section on it may clear it: a later one would
/// delete the rows the earlier sections of the same run have just written. The later one still re-parses its files,
/// because --rebuild implies --force-reparse.</remarks>
function FirstItemOnDb(const AItems: TArray<TPlanSection>; const ADbPath: string): Integer;
begin
  for var K: Integer:= 0 to High(AItems) do
    if SameFileName(ExpandFileName(AItems[K].DbPath), ExpandFileName(ADbPath)) then Exit(K);
  Result:= -1;
end;

const
  { Set by a --jobs parent for its children: the parent has checked the whole run (PartialRebuildRefused). }
  INDEX_ALL_CHILD_ENV = 'DRAGLINT_INDEX_ALL_CHILD';

/// <summary>The distinct names of the manifest's sections on one database, in plan order (2.6 INDEXTAIL26-2).</summary>
/// <param name="ADbPath">The database, in any spelling.</param>
/// <returns>The names; nil when no section of GIndexAllPlan writes it.</returns>
function SectionNamesOnDb(const ADbPath: string): TArray<string>;
begin
  Result:= nil;
  for var Item: TPlanSection in GIndexAllPlan do
    if SameFileName(ExpandFileName(Item.DbPath), ExpandFileName(ADbPath)) and not MatchText(Item.Name, Result) then
      Result:= Result + [Item.Name];
end;

/// <summary>Refuses `index --all --only ... --rebuild` when it would clear rows of sections it does not build
/// (2.6 INDEXTAIL26-2).</summary>
/// <param name="AItems">The sections this run builds.</param>
/// <param name="AArgs">The parsed command line; --config and --platform are repeated in the suggested commands.</param>
/// <returns>True when the run must stop: the reason, the other sections and the command that rebuilds all of them
/// are on stderr, and nothing was written.</returns>
/// <remarks>The --all form of IDXSUBREBUILD24's refusal: --rebuild clears the WHOLE database. A database that does
/// not exist yet holds nothing to lose and is not refused.</remarks>
function PartialRebuildRefused(const AItems: TArray<TPlanSection>; const AArgs: TArgs): Boolean;
begin
  Result:= False;
  if (not AArgs.Rebuild) or (GetEnvironmentVariable(INDEX_ALL_CHILD_ENV) <> '') then Exit;
  var Built: TArray<string>:= nil;
  for var Item: TPlanSection in AItems do Built:= Built + [Item.Name];
  var Common: string:= (if AArgs.WorkspaceConfig <> '' then ' --config "' + AArgs.WorkspaceConfig + '"' else '')
    + (if AArgs.CheckPlatform <> '' then ' --platform ' + AArgs.CheckPlatform else '');
  for var K: Integer:= 0 to High(AItems) do
  begin
    if (FirstItemOnDb(AItems, AItems[K].DbPath) <> K) or not TFile.Exists(AItems[K].DbPath) then Continue;
    var All   : TArray<string>:= SectionNamesOnDb(AItems[K].DbPath);
    var Named : TArray<string>:= nil;
    var Others: TArray<string>:= nil;
    for var Name: string in All do
      if MatchText(Name, Built) then Named:= Named + [Name] else Others:= Others + [Name];
    if Length(Others) = 0 then Continue;
    Result:= True;
    Writeln(ErrOutput, Format(RSharedRebuildRefused,
      [AItems[K].DbPath, string.Join(', ', Others)]));
    Writeln(ErrOutput, RSharedRebuildWhy);
    Writeln(ErrOutput, Format(RSharedRebuildAll, [Common, string.Join(',', All)]));
    Writeln(ErrOutput, Format(RSharedReparseNamed, [Common, string.Join(',', Named)]));
  end;
end;

/// <summary>Ends an `index --all` run for the databases that several sections share: clears rebuild_in_progress
/// where every section on the database was built and succeeded (2.6 INDEXTAIL26-2).</summary>
/// <param name="AItems">The sections this run built.</param>
/// <param name="AFailed">SectionLabel of each one that failed.</param>
/// <param name="AResolveOnly">True for --resolve-only: nothing was walked, so no mark is cleared.</param>
/// <returns>False when a mark that should go could not be read or cleared (said on stderr).</returns>
/// <remarks>A single section never clears the mark of a shared database (CommitIndexerFingerprint's
/// AKeepRebuildMark), so a failed or missing one leaves the database reading as unfinished; a note then names the
/// run that finishes it. Call it when no section is running any more.</remarks>
function ClearSharedRebuildMarks(const AItems: TArray<TPlanSection>; const AFailed: TArray<string>; AResolveOnly: Boolean): Boolean;
begin
  Result:= True;
  if GetEnvironmentVariable(INDEX_ALL_CHILD_ENV) <> '' then Exit; { the --jobs parent does this, after its last child }
  for var K: Integer:= 0 to High(AItems) do
  begin
    var Db: string:= AItems[K].DbPath;
    if (FirstItemOnDb(AItems, Db) <> K) or (Length(SharedDbPeers(AItems[K])) = 0) or not TFile.Exists(Db) then Continue;
    var Done: TArray<string>:= nil;
    for var Item: TPlanSection in AItems do
      if not MatchText(SectionLabel(Item), AFailed) then Done:= Done + [SectionLabel(Item)];
    var Complete: Boolean:= not AResolveOnly;
    for var Item: TPlanSection in SharedDbPeers(AItems[K]) + [AItems[K]] do
      Complete:= Complete and MatchText(SectionLabel(Item), Done);
    try
      var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(Db, {AReadOnly=}True);  // dl:ok query-in-loop@f7f3 -- REVIEWED 2026-12-24 INDEXTAIL26-2: one open per shared database of the manifest, not per row
      var Marked: Boolean:= Store.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) <> '';
      Store:= nil;
      if not Marked then Continue;
      if Complete then
      begin
        Store:= TSQLiteSymbolStore.Create(Db);
        Store.SetMetaValue(REBUILD_IN_PROGRESS_META_KEY, '');
        Store.Checkpoint;
      end
      else
        Writeln(ErrOutput, Format('note: %s stays marked as an unfinished rebuild: not every section on it was built. Finish it with: index --all --only "%s"',
          [Db, string.Join(',', SectionNamesOnDb(Db))]));
    except
      on E: Exception do
      begin
        Result:= False;
        Writeln(ErrOutput, Format(RSharedMarkNotCleared, [Db, E.ClassName, E.Message]));
      end;
    end;
  end;
end;

/// <summary>True when a child still in the pool writes the given database (2.6 INDEXTAIL26).</summary>
/// <param name="AItems">The plan the pool was filled from.</param>
/// <param name="APooled">Plan index per pool slot; the first ACount are live.</param>
/// <param name="ACount">How many slots are live.</param>
/// <param name="ADbPath">The database of the section about to be spawned.</param>
/// <returns>True while a new child on ADbPath would be refused by the database's index lock.</returns>
function PoolWritesDb(const AItems: TArray<TPlanSection>; const APooled: TArray<Integer>; ACount: Integer; const ADbPath: string): Boolean;
begin
  for var Slot: Integer:= 0 to ACount - 1 do
    if SameFileName(ExpandFileName(AItems[APooled[Slot]].DbPath), ExpandFileName(ADbPath)) then Exit(True);
  Result:= False;
end;

// v0.45: index --all [--config <path>] [--dry-run [--json]] [--only <Secs>] [--platform <P>]
// Loads the manifest (from --config if given, else TManifestIO.Load(enginedir, cwd)),
// validates it, resolves the build plan, optionally filters by --only / --platform,
// then builds each section sequentially. Returns 0 if all sections succeeded.
function DoIndexAll(const AArgs: TArgs): Integer;
var
  Manifest  : TIndexManifest                            ;
  EngineDir : string                                    ;
  ConfigPath: string                                    ;
  ErrMsg    : string                                    ;
  JRoot     : TJSONObject                               ;
  Plan      : TIndexPlan                                ;
  Resolver  : DRagLint.Project.Resolver.TProjectResolver;
  PlatFilter: TArray<string>                            ;
  FailedNames: TArray<string>                           ;
  i         : Integer                                   ;

  { --recompile used to be accepted here and silently ignored -- BuildPlanItem
    deleted each section's .sqlite before the walk -- so this function carried a
    WARNING saying so. The flag is honoured now (BuildPlanItem gates on the mode
    and only --rebuild clears rows), and a warning about a defect that no longer
    exists is worse than none. What must NOT come back is a note on a run where
    the mode was merely DEFAULTED: a warning on every run is a warning nobody
    reads. DLTester DLT.T4fs2.IndexRebuildRecompile group 7 pins both halves. }

begin
  if AArgs.CodePage <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: --codepage names the page of one project; index --all takes it from the setting source.codePage of each.');
    Exit(2);
  end;
  var FolderNames: IInterface:= PPKeepFolderNames;  // dl:ok write-only-local@e2e9 -- REVIEWED 2026-12-27 R8: scope guard -- the names are kept until this routine returns
  StartWatchEnd; { every section watches its own start }
  EngineDir:= ExtractFilePath(ParamStr(0));
  ConfigPath:= AArgs.WorkspaceConfig; // --config <path>

  if ConfigPath <> '' then
  begin
    if not TFile.Exists(ConfigPath) then
    begin
      Writeln('ERROR: config file not found: ', ConfigPath);
      Exit(2);
    end;
    GLibraryManifestPath:= ConfigPath;
    var Content:= TSourceFile.ReadAllText(ConfigPath);
    var RootDir:= ExtractFilePath(TPath.GetFullPath(ConfigPath));
    try
      Manifest:= TManifestIO.ParseText(Content, RootDir);
    except
      on E: EManifestError do
      begin
        ReportManifestRefusal('index --all', ConfigPath + ': ' + E.Message);
        Exit(2);
      end;
    end; // try
  end
  else
  begin
    Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);
    if ManifestWriteRefused('index --all', Manifest) then Exit(2);
  end;

  ErrMsg:= TManifestIO.Validate(Manifest);
  if ErrMsg <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: manifest invalid: ', ErrMsg);
    Exit(2);
  end;


  // Build platform filter from --platform (reuses CheckPlatform field).
  if AArgs.CheckPlatform <> '' then PlatFilter:= [AArgs.CheckPlatform]
  else PlatFilter:= nil;
  GIndexAllPlatformArg:= AArgs.CheckPlatform;

  // Resolve the full build plan.
  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    Plan:= ResolvePlan(Manifest, PlatFilter, Resolver);
  finally
    Resolver.Free;
  end;

  // v0.46: CLI --max-file-kb overrides the filter on every plan item.
  // 0 = unlimited (explicit opt-out); positive = new limit.
  if AArgs.MaxFileKBSet then
    for i:= 0 to High(Plan.Items) do
    begin
      var PS2:= Plan.Items[i];
      PS2.Filter.MaxFileKB:= AArgs.MaxFileKB;
      Plan.Items[i]:= PS2;
    end;

  GIndexAllPlan:= PlanBuildable(Plan);

  // Apply --only filter: keep only items whose Name is in OnlySections.
  if Length(AArgs.OnlySections) > 0 then
  begin
    { Capture the selectable names BEFORE filtering -- after it, Plan.Items is
      exactly what matched, so there is nothing left to tell the user about. }
    var Selectable: TArray<string>:= nil;
    for i:= 0 to High(Plan.Items) do Selectable:= Selectable + [Plan.Items[i].Name];
    var SelectableLabels: TArray<string>:= SelectableSectionLabels(Plan);

    var Filtered: TArray<TPlanSection>;
    for i:= 0 to High(Plan.Items) do
    begin
      var PS:= Plan.Items[i];
      var Keep:= False;
      for var OnlyName in AArgs.OnlySections do
        if SameText(PS.Name, OnlyName) then
        begin
          Keep:= True;
          Break;
        end;
      if Keep then
      begin
        SetLength(Filtered, Length(Filtered) + 1);
        Filtered[High(Filtered)]:= PS;
      end;
    end;
    Plan.Items:= Filtered;

    { A --only name matching no section used to leave Plan.Items EMPTY and then
      run to completion: no output, exit 0. A typo, a renamed section or a stale
      script was therefore indistinguishable from a successful incremental index
      with nothing to do. That cost one entire invalid pipeline measurement -- a
      reported +163-finding lint regression and a failed convergence gate that
      were both artifacts of indexing nothing.

      Reported per unmatched selector, because `--only A,B` with A valid and B a
      typo is the case a bare "matched nothing" check misses entirely: A alone
      would satisfy it while B is silently dropped.

      Selectable names are listed from the plan AFTER --platform filtering, so a
      section that exists in the manifest but belongs to the other platform reads
      as unavailable here -- which is true for this invocation, and the hint says
      so rather than claiming the section does not exist.
      See docs\INBOX-index-only-nonmatching-section-is-a-silent-noop.md. }
    var Unmatched: TArray<string>:= nil;
    for var OnlyName in AArgs.OnlySections do
    begin
      var Hit:= False;
      for var SelName in Selectable do
        if SameText(SelName, OnlyName) then
        begin
          Hit:= True;
          Break;
        end;
      if not Hit then Unmatched:= Unmatched + [OnlyName];
    end;
    if Length(Unmatched) > 0 then
    begin
      Writeln(ErrOutput, Format('ERROR: --only matched no configured section: %s',
        [string.Join(', ', Unmatched)]));
      { "for this platform" only when --platform chose one: without it the plan
        holds every platform, and the library is one entry naming them all. }
      Writeln(ErrOutput, Format('%s (%d): %s',
        [(if AArgs.CheckPlatform <> '' then 'selectable for this platform' else 'selectable'),
         Length(SelectableLabels), string.Join(', ', SelectableLabels)]));
      Writeln(ErrOutput, 'nothing was indexed.');
      Exit(2);
    end;
  end; // if

  { Library-first (owner 2026-10-28, library-first-resolve plan s.2.6): every smLibrary item
    runs before any project item, always -- a project section's resolve pass can then find its
    platform library READY. A stable partition done here, not in Index.Plan.pas (extractor-hashed). }
  begin
    var Ordered: TArray<TPlanSection>:= nil;
    for var Lib in Plan.Items do if Lib.Mode = smLibrary then Ordered:= Ordered + [Lib];
    for var Prj in Plan.Items do if Prj.Mode <> smLibrary then Ordered:= Ordered + [Prj];
    Plan.Items:= Ordered;
  end;

  { 1.68 LIBFRESH: --fresh hands the platform libraries to the orchestrator (one child per
    platform, each building into <db>.fresh, swapped in on success); --fresh-into is that
    child, which builds its ONE library section into the named file instead of the live DB. }
  if AArgs.FreshInto <> '' then
  begin
    if (Length(Plan.Items) <> 1) or (Plan.Items[0].Mode <> smLibrary) then
    begin
      Writeln(ErrOutput, Format('ERROR: --fresh-into needs exactly one library section (--only <Library> --platform <p>); the plan has %d section(s)',
        [Length(Plan.Items)]));
      Exit(2);
    end;
    Plan.Items[0].DbPath:= ExpandFileName(AArgs.FreshInto);
    Plan.Items[0].DbAliasFor:= '';
  end
  else if AArgs.Fresh then
  begin
    var Libs: TArray<TPlanSection>:= nil;
    var NotLib: TArray<string>:= nil;
    for var FS in Plan.Items do
      if FS.Mode = smLibrary then Libs:= Libs + [FS]
      else if Length(AArgs.OnlySections) > 0 then NotLib:= NotLib + [FS.Name];
    if Length(NotLib) > 0 then
    begin
      Writeln(ErrOutput, Format('ERROR: --fresh rebuilds platform libraries only; --only names project section(s): %s',
        [string.Join(', ', NotLib)]));
      Exit(2);
    end;
    var LibPlan: TIndexPlan:= Plan;
    LibPlan.Items:= Libs;
    Exit(RunLibraryFresh(PlanBuildable(LibPlan), FreshOptionsOf(AArgs)));
  end;

  if AArgs.DryRun then
  begin
    for var PS: TPlanSection in Plan.Items do
      if (PS.LibraryResolveError <> '') and (PS.Mode <> smLibrary) then
      begin
        Writeln(ErrOutput, 'ERROR: section "', PS.Name, '": ', PS.LibraryResolveError);
        Exit(2);
      end;
    if AArgs.AsJson then
    begin
      JRoot:= PlanToJson(Manifest, Plan, AArgs.BuildConfig);
      try
        Writeln(JsonDocText(JRoot));
      finally
        JRoot.Free;
      end;
      Exit(0);
    end
    else
    begin
      // Text dry-run: print a human-readable summary
      Writeln('Index manifest (dry-run):');
      Writeln('  RootDir: ', Manifest.RootDir);
      Writeln('  OutDir:  ', Manifest.OutDir );
      Writeln(Format('  Sections to build: %d', [Length(Plan.Items) - PlanSkippedCount(Plan)]));
      { The dry run prints the A2 scope decisions because they are the only place
        a walk's shape is decided BEFORE the walk, and a multi-hour library run is
        far too expensive to be the first place an operator learns what it will
        prune. tests\autotest\run_library_sibling_platform_guard.ps1 asserts on
        exactly these two lines, and both are rendered from the SAME functions the
        walk calls -- printing a separately-computed answer here would be a guard
        that pins the printer instead of the behaviour. }
      var DryResolver: DRagLint.Project.Resolver.TProjectResolver:=
        DRagLint.Project.Resolver.TProjectResolver.Create;
      try
        for var PS in Plan.Items do
        begin
          Writeln(Format(
            '    [%s] mode=%s db=%s', [
              PS.Name + (if PS.Platform <> '' then '[' + PS.Platform + ']' else ''),
              (function: string begin case PS.Mode of smFolderTree: Result:= 'folderTree'; smClosure: Result:= 'closure'; smLibrary: Result:= 'library'; else Result:= '?'; end; end)(),
              PS.DbPath]));
          if PS.SkipBuild then Writeln('        skip-build: compiler ', PS.CompilerLabel, ' (only the default Studio''s library is built)');
          if PS.DbAliasFor <> '' then Writeln('        legacy-name: ', PS.DbAliasFor, ' is the fresh name; migrate-dbs --apply renames');
          var DryBuild: TActiveBuild:= SectionIndexBuild(PS, AArgs.BuildConfig);
          if DryBuild.Dproj <> '' then
            Writeln('        ', IndexDefinesText(DryBuild));
          var DryStudio: TTargetStudio:= SectionTargetStudio(PS);
          if DryStudio.SummaryLine <> '' then Writeln('        ', DryStudio.SummaryLine);
          if DryStudio.Note <> '' then Writeln('        ', DryStudio.Note);
          if PS.Mode = smLibrary then
          begin
            var DrySib: TArray<string>:= SiblingPlatformExcludes(PS.Platform, DryResolver.EnumRegistryPlatforms);
            Writeln(Format('        sibling-platform-prune: %d [%s]',
                           [Length(DrySib), string.Join(', ', DrySib)]));
          end;
          if PS.LibraryResolve and (PS.Mode <> smLibrary) then
          begin
            var DryStore: ISymbolStore:= nil;
            if TFile.Exists(PS.DbPath) then
              try
                DryStore:= TSQLiteSymbolStore.CreateReadable(PS.DbPath, {AReadOnly=}True);
              except
                on E: Exception do DryStore:= nil;
              end;
            var DryDproj: string:= '';
            if (PS.Mode = smClosure) and (Length(PS.Roots) > 0) then DryDproj:= PS.Roots[0];
            var DryOptions: TLibraryGateOptions:= QuietLibraryGate;
            DryOptions.NamedDb:= PS.LibraryResolveDb;
            var DryGate: TLibraryGate:= EvaluateLibraryGate(True, '', PS.Platform, DryDproj, PS.DbPath, DryStore, DryOptions);
            if DryGate.Active then
              Writeln(Format('        library: %s (%s, %s)', [DryGate.LibDb, DryGate.Platform, LibraryReadinessToken(DryGate.State)]));
          end;
          if PS.Mode in [smLibrary, smFolderTree] then
          begin
            var DryDropped: TArray<string>;
            var DryWalk   : TArray<string>:= CollapseNestedRoots(PS.Roots, DryDropped);
            Writeln(Format('        roots: %d total, %d walked, %d nested-collapsed',
                           [Length(PS.Roots), Length(DryWalk), Length(DryDropped)]));
          end;
        end;
      finally
        DryResolver.Free;
      end;
      Exit(0);
    end; // else
  end; // if

  { COND-LIBVER: a library section pinned to a Studio other than the default resolves its
    path (resolve-dbs, the dry run above) but is not built: only the default compiler's
    library exists. Dropped here, after the dry run, so the dry run still names it. }
  Plan.Items:= PlanBuildable(Plan);

  if PartialRebuildRefused(Plan.Items, AArgs) then Exit(2);

  // Build each section: sequential or parallel based on --jobs / manifest.maxJobs.
  { DEC-13: `index --all` listens too. In-process sections stop at the storage gate; the
    parent of a --jobs pool stops spawning and forwards the stand-down to its children. }
  begin
    var AllDbs: TArray<string>:= nil;
    for var PlanSec in Plan.Items do AllDbs:= AllDbs + [ExpandFileName(PlanSec.DbPath)];
    for var PlanDb: string in AllDbs do
    begin
      { 2.4 ISOWRITEIDX: a copied real manifest names real DBs }
      if ForeignDbWriteRefused('index --all', PlanDb) then Exit(2);
    end;
    BatchChannelOpen('index', AllDbs, DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION);
    InstallIndexStandDownGate;
  end;
  // Compute effective job count.
  // Priority: --jobs CLI > manifest.settings.maxJobs > auto (min(CpuCount, sections)).
  var EffJobs  : Integer;
  var NSections: Integer;
  var SysInfo2 : TSystemInfo;
  var CpuCount : Integer;
  NSections:= Length(Plan.Items);
  if AArgs.Jobs > 0 then EffJobs:= AArgs.Jobs
  else if Manifest.Settings.MaxJobs > 0 then EffJobs:= Manifest.Settings.MaxJobs
  else
  begin
    // Auto: use Windows GetSystemInfo; avoids pulling in System.Threading.
    GetSystemInfo(SysInfo2);
    CpuCount:= Integer(SysInfo2.dwNumberOfProcessors);
    if CpuCount < 1 then CpuCount:= 1;
    EffJobs:= CpuCount;
    if NSections < EffJobs then EffJobs:= NSections;
  end;
  if EffJobs < 1 then EffJobs:= 1;
  if EffJobs > 63 then EffJobs:= 63; // WaitForMultipleObjects caps at 64 handles

  // Sequential path (jobs <= 1): existing in-process build.
  if EffJobs <= 1 then
  begin
    FailedNames:= nil;
    for i:= 0 to High(Plan.Items) do
    begin
      if BatchStandDownTaken then Exit(CONTROL_EXIT_STOOD_DOWN);
      ApplySectionCompilerVersion(Plan.Items[i], AArgs);
      if not BuildPlanItem(Plan.Items[i], AArgs.Docs, not AArgs.NoPreprocess, AArgs.ForceReparse, AArgs.Rebuild and (FirstItemOnDb(Plan.Items, Plan.Items[i].DbPath) = i), AArgs.NoPrune, AArgs.ResolveOnly, AArgs.BuildConfig, AArgs.WaitLibraryMin, AArgs.RequireLibrary,
        Manifest.Settings.ConditionalCopies) then FailedNames:= FailedNames + [SectionLabel(Plan.Items[i])];
    end;
    Result:= ReportFailedSections(FailedNames, Length(Plan.Items));
    if not ClearSharedRebuildMarks(Plan.Items, FailedNames, AArgs.ResolveOnly) then Result:= 1;
    Exit;
  end;

  { Parallel path: --jobs N > 1. It used to DOWNGRADE ITSELF TO SEQUENTIAL
    whenever --config was absent --

      NOTE: --jobs >1 requires --config <path>; running sequentially.

    -- on the stated reasoning that the child needs "a deterministic config
    path". The premise was wrong twice over. The command has ALREADY resolved
    the manifest by this line, without --config, from (EngineDir, CWD); and a
    single --config path could not even express what it resolved, because
    TManifestIO.Load MERGES <engine>\drag-lint.json with the nearest
    .drag-lint.json walking up from the CWD. Passing one of the two files would
    hand the child a DIFFERENT manifest than the parent built its plan from.

    Letting the child rediscover is therefore not a fallback, it is the FAITHFUL
    option: the child is spawned as ParamStr(0) (same EngineDir) with
    lpCurrentDirectory = nil (inherits the CWD), so Load() there sees the same
    two inputs and reproduces the same merge. --config is forwarded only when
    the caller actually gave one, in which case it IS the whole manifest.

    WHAT IT COST, and why a downgrade is worse than a refusal: three documents
    -- including C:\Projects\CLAUDE.md -- taught the bare `index --all --jobs 0`
    as the way to build every index, so the mandatory post-extractor-bump
    reindex ran SINGLE-THREADED for 28 minutes before anyone noticed the note,
    which had already scrolled off. The run looks healthy the whole way: every
    file reports 0 errors and progress is continuous. Measured 2026-09-03 on
    3 sections x 250 units -- `--jobs 3` reached 1 concurrent process without
    --config and 4 with it. See
    DLTester DLT.T3s6.IndexAllJobsSpawnsWorkers, which now pins the
    process count itself rather than the absence of the note. }

  // Spawn one child process per plan item, throttled to EffJobs concurrent.
  // Each child runs: "<self>" index --all --only "<Name>" [--platform "<P>"]
  //                             --config "<cfg>" --jobs 1
  var SelfExe: string               ;
  var TotalSections: Integer;
  var ProcHandles: TArray<THandle>;
  var ProcItemIdx: TArray<Integer>;
  var PoolCount : Integer;
  var WaitBroken: Boolean; { F9: a WaitForMultipleObjects failed -- see ReapOneChild }
  var DoneItem  : Integer;
  var ExitCode  : DWORD;
  var SpawnSI   : TStartupInfoW;
  var SpawnPI   : TProcessInformation;
  var ChildCmdLine: string          ;
  var ChildCmdBuf: array of WideChar;
  var OkCount: Integer              ;
  SelfExe:= ParamStr(0);
  { 1.67 MANIFEST-SAFE: the workers reload the same manifest pair; the parent already said
    whether a local .drag-lint.json replaces the manifest, so they stay quiet about it. }
  SetEnvironmentVariable(TManifestIO.SHADOW_NOTED_ENV, '1');
  SetEnvironmentVariable(INDEX_ALL_CHILD_ENV, '1'); { taken back in the finally below: this process may run the verb again }
  TotalSections:= NSections;
  FailedNames  := nil;
  SetLength(ProcHandles, TotalSections);
  SetLength(ProcItemIdx, TotalSections);
  PoolCount:= 0;
  WaitBroken:= False;

  // Inner helpers inline because Delphi nested procs cannot follow inline var decls.
  // Use local labels and gotos instead -- actually just inline all pool operations below.

  try
    for i:= 0 to TotalSections - 1 do
    begin
      if BatchStandDownTaken then
      begin
        ForwardStandDownToChildren(ProcHandles, PoolCount);
        for var k:= i to TotalSections - 1 do FailedNames:= FailedNames + [SectionLabel(Plan.Items[k])];
        Break;
      end;
      { Phase barrier: the last library child must be reaped before the first project child
        starts (library-first). A failed wait is handled by the WaitBroken block below. }
      if (i > 0) and (Plan.Items[i - 1].Mode = smLibrary) and (Plan.Items[i].Mode <> smLibrary) then
        while (PoolCount > 0) and not WaitBroken do
        begin
          WaitBroken:= not ReapOneChild(ProcHandles, ProcItemIdx, PoolCount, DoneItem, ExitCode);
          if (not WaitBroken) and (ExitCode <> 0) then FailedNames:= FailedNames + [SectionLabel(Plan.Items[DoneItem])];
        end;
      // Drain one slot from pool if it is full, or while a running child writes this section's database
      // (2.6 INDEXTAIL26: the index lock allows one writer, so the second child would only be refused).
      while (PoolCount >= EffJobs) or PoolWritesDb(Plan.Items, ProcItemIdx, PoolCount, Plan.Items[i].DbPath) do
      begin
        { F9: a failed wait names no slot. Every running section's outcome is
          unknown and nothing more can be scheduled, so all of them -- running
          and not yet started -- are reported failed, and the handles are left
          to the finally below (closing one does not stop its child). }
        WaitBroken:= not ReapOneChild(ProcHandles, ProcItemIdx, PoolCount, DoneItem, ExitCode);
        if WaitBroken then Break;
        { NAMED, not merely counted: ReapOneChild hands back the plan item the
          reaped handle belonged to. }
        if ExitCode <> 0 then FailedNames:= FailedNames + [SectionLabel(Plan.Items[DoneItem])];
      end; // while
      if WaitBroken then
      begin
        for var k:= 0 to PoolCount - 1 do FailedNames:= FailedNames + [SectionLabel(Plan.Items[ProcItemIdx[k]])];
        for var k:= i to TotalSections - 1 do FailedNames:= FailedNames + [SectionLabel(Plan.Items[k])];
        Break;
      end;

      // Build child command line.
      ChildCmdLine:= '"' + SelfExe + '" index --all --only "' + Plan.Items[i].Name + '"';
      if Plan.Items[i].Platform <> '' then ChildCmdLine:= ChildCmdLine + ' --platform "' + Plan.Items[i].Platform + '"'
      else if AArgs.CheckPlatform <> '' then ChildCmdLine:= ChildCmdLine + ' --platform "' + AArgs.CheckPlatform + '"';
      { Only when the caller gave one -- see the block above. With no --config
        the child rediscovers the SAME manifest from the EngineDir and CWD it
        inherits, which is what the parent did. }
      if AArgs.WorkspaceConfig <> '' then ChildCmdLine:= ChildCmdLine + ' --config "' + AArgs.WorkspaceConfig + '"';
      ChildCmdLine:= ChildCmdLine + ' --jobs 1';
      // PP-Task-9: propagate --no-preprocess to the child so a parallel --all
      // build honours the raw all-branch request across every spawned worker.
      if AArgs.NoPreprocess then ChildCmdLine:= ChildCmdLine + ' --no-preprocess';
      if AArgs.BuildConfig <> '' then ChildCmdLine:= ChildCmdLine + ' --build-config "' + AArgs.BuildConfig + '"';
      if AArgs.WaitLibraryMin > 0 then ChildCmdLine:= ChildCmdLine + ' --wait-library ' + IntToStr(AArgs.WaitLibraryMin);
      if AArgs.RequireLibrary then ChildCmdLine:= ChildCmdLine + ' --require-library';
      { The MODE has to travel with the section, and did not have to before: when
        every section was recreated unconditionally there was nothing to
        propagate. A child that defaulted to --recompile would turn
        `index --all --rebuild --jobs 4` into an incremental refresh, reported as
        a rebuild. --rebuild also implies --force-reparse in the child's own
        ParseArgs, so the reparse travels with it. Only the FIRST section on a
        database may clear it (FirstItemOnDb); a later one gets --force-reparse,
        added below. }
      if AArgs.Rebuild and (FirstItemOnDb(Plan.Items, Plan.Items[i].DbPath) = i) then ChildCmdLine:= ChildCmdLine + ' --rebuild';
      { And so does --no-prune, for the same reason: the child re-parses its own
        arguments, so a flag left off this line simply does not exist over there
        -- `index --all --no-prune --jobs 4` would evict from every section it
        was told not to touch, and report nothing. }
      if AArgs.NoPrune then ChildCmdLine:= ChildCmdLine + ' --no-prune';
      { THE SAME OMISSION, THREE MORE TIMES, found by reading this list against
        the sequential call two screens up. That call passes AArgs.ResolveOnly,
        AArgs.ForceReparse and the --max-file-kb override; none of the three
        travelled, so `--jobs N` did not merely run the same work in parallel,
        it ran DIFFERENT WORK and reported success:

          --resolve-only   the worst of them. The sequential path re-runs the
                           resolve pass over an existing index; a child without
                           the flag performs a FULL INDEX instead -- minutes of
                           unasked-for parsing, and every stored parse rewritten
                           on a run whose whole point was not to touch them.
          --force-reparse  silently downgraded to the incremental skip, which is
                           exactly the flag's opposite. (--rebuild already
                           implies it in the child's own ParseArgs, so it is
                           forwarded on its own account too.)
          --max-file-kb    the parent applies it to every plan item AFTER
                           ResolvePlan; the child re-resolves from the manifest
                           and got the manifest's limit back.

        The pattern is now four for four -- --no-preprocess, --rebuild,
        --no-prune and these -- so state the rule rather than the instances:
        THE CHILD RE-PARSES ITS OWN ARGUMENTS, so anything the sequential path
        reads out of AArgs must be put on this line or it does not exist over
        there. }
      if AArgs.ResolveOnly  then ChildCmdLine:= ChildCmdLine + ' --resolve-only';
      if AArgs.StallExitMin > 0 then ChildCmdLine:= ChildCmdLine + ' --stall-exit-min ' + IntToStr(AArgs.StallExitMin);
      if AArgs.ForceReparse then ChildCmdLine:= ChildCmdLine + ' --force-reparse';
      if AArgs.MaxFileKBSet then ChildCmdLine:= ChildCmdLine + ' --max-file-kb ' + IntToStr(AArgs.MaxFileKB);
      { x11: and --target-compiler -- without it a child preprocessed its section for
        the section's ProjectVersion, not for the target the caller named. }
      if Trim(AArgs.TargetCompiler) <> '' then ChildCmdLine:= ChildCmdLine + ' --target-compiler "' + Trim(AArgs.TargetCompiler) + '"';
      if AArgs.RuleCacheWarm <> '' then ChildCmdLine:= ChildCmdLine + ' --rule-cache-warm ' + AArgs.RuleCacheWarm;
      { The child writes to the SAME stdout/stderr, so it must write the same bytes. }
      if CurrentOutputEncoding <> oeAscii then
        ChildCmdLine:= ChildCmdLine + ' ' + OUTPUT_ENCODING_SWITCH + ' ' + OutputEncodingName(CurrentOutputEncoding);

      SetLength(ChildCmdBuf, Length(ChildCmdLine) + 1);
      Move(PChar(ChildCmdLine)^, ChildCmdBuf[0], (Length(ChildCmdLine) + 1) * SizeOf(WideChar));

      ZeroMemory(@SpawnSI, SizeOf(SpawnSI));
      SpawnSI.cb:= SizeOf(SpawnSI);
      ZeroMemory(@SpawnPI, SizeOf(SpawnPI));

      // Inherit console handles so child output interleaves on same stdout/stderr.
      if not CreateProcessW(nil, @ChildCmdBuf[0], nil, nil, True { bInheritHandles }, 0 { dwCreationFlags }, nil, nil, SpawnSI, SpawnPI) then
      begin
        Writeln(ErrOutput, 'ERROR: failed to spawn child for section "', Plan.Items[i].Name, '": GetLastError=', GetLastError);
        FailedNames:= FailedNames + [SectionLabel(Plan.Items[i])];
        Continue;
      end;

      // Close thread handle; keep only the process handle.
      CloseHandle(SpawnPI.hThread);
      ProcHandles[PoolCount]:= SpawnPI.hProcess;
      ProcItemIdx[PoolCount]:= i;
      Inc(PoolCount);
    end; // for

    // Drain remaining pool. After a failed wait above (WaitBroken) every
    // pooled section is already named failed; do not wait on them again.
    while (PoolCount > 0) and not WaitBroken do
    begin
      WaitBroken:= not ReapOneChild(ProcHandles, ProcItemIdx, PoolCount, DoneItem, ExitCode);
      if WaitBroken then
        { F9: see the spawn loop -- report every still-pooled section, touch no slot. }
        for var k:= 0 to PoolCount - 1 do FailedNames:= FailedNames + [SectionLabel(Plan.Items[ProcItemIdx[k]])]
      else if ExitCode <> 0 then
        FailedNames:= FailedNames + [SectionLabel(Plan.Items[DoneItem])];
    end; // while

  finally
    SetEnvironmentVariable(INDEX_ALL_CHILD_ENV, nil);
    // Safety net: close any handles still open after an exception.
    for i:= 0 to PoolCount - 1 do CloseHandle(ProcHandles[i]);
    PoolCount:= 0;
  end; // try

  { Length(FailedNames) IS the failure count -- there is no second counter to
    disagree with it. The two used to be separate, which is one `Inc` away from
    a run that reports "27/27 sections OK" under a roll-up naming three. }
  OkCount:= TotalSections - Length(FailedNames);
  Writeln(Format('parallel build: %d/%d sections OK (jobs=%d)', [OkCount, TotalSections, EffJobs]));

  Result:= ReportFailedSections(FailedNames, TotalSections);
  var MarksOk: Boolean:= True;
  if not (WaitBroken or BatchStandDownTaken) then MarksOk:= ClearSharedRebuildMarks(Plan.Items, FailedNames, AArgs.ResolveOnly);
  if not MarksOk then Result:= 1;
  if BatchStandDownTaken then Result:= CONTROL_EXIT_STOOD_DOWN;
end; // function

function ResolveProjectWriteDbIn(const AVerb, AProjectFile: string; const AManifest: TIndexManifest): string;
var
  Claimants: TArray<string>;
begin
  Result:= '';
  { "will not load" includes a file Load had to skip: ownership asked of the
    part that DID parse can miss the section that claims this project. }
  if ManifestWriteRefused(AVerb, AManifest) then Exit;
  if ResolveOwnProjectDb(AManifest, AProjectFile, Result, Claimants) = pdmAmbiguous then
    ReportAmbiguousProject(AVerb, AProjectFile, Claimants);
end;

/// <summary>Resolves the database an `index` run WRITES.</summary>
/// <param name="AArgs">Parsed arguments. An explicit --db (DbPaths non-empty)
/// short-circuits everything; a --project argument selects the project rule.</param>
/// <param name="AIndexPath">Without --project, the folder or file being indexed
/// (used for prefix matching).</param>
/// <param name="AManifest">The manifest DoIndex loaded from AIndexPath, reused
/// rather than reloaded; DoIndex has already refused it if it did not parse.</param>
/// <returns>Absolute DB path, or '' when nothing defensible resolves (the
/// caller refuses).</returns>
/// <remarks>
/// <para>THE WRITE RULE for a --project run, and for a positional
/// .dpr/.dproj/.dpk (a SINGLE-FILE refresh, not a closure scan, but the file
/// belongs to the same project's database): (1) an explicit --db (the
/// command line, or a "db" key in a .drag-lint.json), else (2) the exact
/// manifest owner of the project file (pdmUnique, ExpandSectionDb naming), else
/// (3) &lt;project dir&gt;\_D-RAG\&lt;project base name&gt;.sqlite -- even when
/// the project sits under a FOLDER section. Two sections claiming the project
/// (pdmAmbiguous) is a refusal naming both -- never a pick. See
/// ResolveOwnProjectDb.</para>
/// <para>AArgs.DbPath alone is NOT an explicit --db: Run may have defaulted it.
/// Honouring a defaulted DbPath "as if explicit" is exactly how an unregistered
/// project was indexed into the first manifest section's DB.</para>
/// <para>Any other target (a folder, a unit): the longest manifest include
/// prefixing AIndexPath (library sections skipped), else
/// &lt;target&gt;\_D-RAG\&lt;name&gt;.sqlite.</para>
/// </remarks>
function ResolveIndexDb(const AArgs: TArgs; const AIndexPath: string; const AManifest: TIndexManifest): string;
var
  DbBase: string;
  Sec      : TIndexSection  ;
  IncPath  : string         ;
  PathNorm : string         ;
  IncNorm  : string         ;
  BestLen  : Integer        ;
  BestDb   : string         ;
  OutDir   : string         ;
  DbRaw    : string         ;
begin
  // Explicit --db always wins.
  if Length(AArgs.DbPaths) > 0 then Exit(AArgs.DbPath);

  { A --project run writes the project's OWN database, never one chosen by
    manifest order or by a folder prefix. The folder loop below cannot name it
    anyway: a project include never prefixes a folder, and it names the DB with
    the pre-_D-RAG OutDir\<section>.sqlite rule rather than ExpandSectionDb. }
  { A POSITIONAL project file is NOT a --project run: DoIndex walks just that
    one file (Folders:= [AArgs.Path]) with no project defines, because only
    --project (or a .drag-lint.json "project" key) sets ProjectPath. The file
    still belongs to that project, so it is written into the project's OWN
    database by the same rule. Through the folder loop it got the dead
    OutDir\<Section>.sqlite name, resolved includes against the process CWD,
    and a project under a FOLDER section landed in that section's DB.
    `index --project X` is the closure scan. }
  var ProjFile: string:= AArgs.ProjectPath;
  if (ProjFile = '') and MatchText(ExtractFileExt(AIndexPath), ['.dpr', '.dproj', '.dpk']) then ProjFile:= AIndexPath;
  if ProjFile <> '' then Exit(ResolveProjectWriteDbIn('index', ProjFile, AManifest));

  BestLen:= -1;
  BestDb:= '';
  try
    PathNorm:= IncludeTrailingPathDelimiter( TPath.GetFullPath(AIndexPath)).ToLower;

    for Sec in AManifest.Sections do
    begin
      // Skip library sections -- never auto-select them for index.
      if SameText(Sec.Source, 'registry-libraries') then Continue;
      for IncPath in Sec.Include do
      begin
        IncNorm:= IncludeTrailingPathDelimiter( TPath.GetFullPath(IncPath)).ToLower;
        if PathNorm.StartsWith(IncNorm) and (Length(IncNorm) > BestLen) then
        begin
          BestLen:= Length(IncNorm);
          // Resolve Db to absolute using manifest OutDir/RootDir if relative.
          DbRaw:= Sec.DB;
          if DbRaw = '' then DbRaw:= Sec.Name + '.sqlite';
          if TPath.IsPathRooted(DbRaw) then
            BestDb:= DbRaw
          else
          begin
            OutDir:= AManifest.OutDir;
            if OutDir <> '' then
            begin
              BestDb:= if TPath.IsPathRooted(OutDir) then TPath.Combine(OutDir, DbRaw) else TPath.Combine(TPath.Combine(AManifest.RootDir, OutDir), DbRaw);
            end
            else BestDb:= TPath.Combine(AManifest.RootDir, DbRaw);
          end;
        end; // if
      end; // for IncPath
    end; // for Sec
  except
    // Manifest unavailable -- fall through to default.
  end; // try

  if BestDb <> '' then Exit(BestDb);
  { No `DbPath <> ''` fallback here. An explicit --db already returned above;
    a DbPath that is set without DbPaths was DEFAULTED, and is not this run's
    to write. }

  { THE INDEX LIVES BESIDE WHAT IT INDEXES. This used to fall back to the cwd
    default, so a scan of a folder outside every manifest section wrote its
    index wherever the shell happened to be standing -- which is how the repo
    root acquired a 4-file index of a temp fixture folder.

    index is the CREATOR verb, so unlike a consumer it should not refuse: it
    should write somewhere defensible. The layout already says where -- the
    same _D-RAG rule ExpandSectionDb applies to a manifest section. }
  if AIndexPath <> '' then
  begin
    if TDirectory.Exists(AIndexPath) then
    begin
      DbBase:= ExcludeTrailingPathDelimiter(AIndexPath);
      Exit(TPath.Combine(TPath.Combine(DbBase, DRAG_HOME_DIR),
                         TPath.GetFileName(DbBase) + '.sqlite'));
    end;
    DbBase:= ExcludeTrailingPathDelimiter(ExtractFilePath(AIndexPath));
    if DbBase <> '' then
      Exit(TPath.Combine(TPath.Combine(DbBase, DRAG_HOME_DIR),
                         TPath.GetFileNameWithoutExtension(AIndexPath) + '.sqlite'));
  end;
  Result:= '';
end; // function ResolveIndexDb

{ E-BIND-LIB-EFFECTS (v151 LIBFX): the library whose summaries the purity stage takes for
  library-bound calls. ON by default: the first library named in this DB's own external_stores
  meta (the stores its call edges, hence every external_target, were resolved against) that
  exists and opens. DRAGLINT_LIBRARY_EFFECTS=0 turns it off for the run; any other value names
  the library DB itself (measurements); DRAGLINT_LIBRARY_EFFECTS_TRUST=1 is the measurement-only
  unsound arm. Set for this one Run and cleared after it, so an `index --all` or a --watch tick
  never carries one project's library into another's verdicts. }
function PurityLibraryPath(const AStore: ISymbolStore): string;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_LIBRARY_EFFECTS');
  if Result = '0' then Exit('');
  if Result <> '' then Exit;
  var Stored: string:= AStore.GetMetaValue('external_stores');
  if Stored = '' then Exit;
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(Stored);
  try
    if Json is TJSONArray then
      for var Item: TJSONValue in TJSONArray(Json) do
      begin
        var P: string:= '';
        if (Item is TJSONObject) and Item.TryGetValue<string>('path', P) and FileExists(P) then Exit(P);
      end;
  finally
    Json.Free;
  end;
end;

procedure RunPurityStage(const AStore: ISymbolStore);
begin
  var LibPath: string:= PurityLibraryPath(AStore);
  if LibPath <> '' then
  begin
    var Ok: Boolean;
    var Lib: ISymbolStore:= OpenReadOnlyStore(LibPath, Ok, True);
    if Ok then
    begin
      TPurityStage.LibraryEffects:= Lib;
      { INCR18 step 4: what a scoped purity run compares with the previous run's library. }
      TPurityStage.LibraryEffectsStamp:= LibraryDbStamp(LibPath);
    end
    else Writeln(ErrOutput, 'NOTE: purity: the library for effects could not be opened: ', LibPath);
    TPurityStage.LibraryEffectsTrustFree:= GetEnvironmentVariable('DRAGLINT_LIBRARY_EFFECTS_TRUST') = '1';
  end;
  try
    TPurityStage.Run(AStore);
  finally
    TPurityStage.LibraryEffects:= nil;
    TPurityStage.LibraryEffectsStamp:= '';
    TPurityStage.LibraryEffectsTrustFree:= False;
  end;
end;

function IndexerFingerprint(const AStore: ISymbolStore; APreprocess: Boolean; const APlatform, ACfgLimb: string): string;
var
  Found, Expected: Integer;
begin
  { IsSchemaCurrent yields the engine's expected schema without importing the
    schema unit here; the DB's own stored value is irrelevant to OUR identity. }
  { EXTRACTOR version, not the product version -- see DRAGLINT_EXTRACTOR_VERSION.
    This string decides whether every stored parse is thrown away, so it must
    name what this build EXTRACTS, not what the release is called. Using
    DRAGLINT_VERSION here made every release re-parse every database: cutting
    v1.4.0-alpha cost ~7,000 library files plus every project index for a
    release that changed nothing the parser sees.

    The two constants are equal at the moment of the split, so this refactor
    leaves the fingerprint string byte-identical and invalidates nothing. }
  AStore.IsSchemaCurrent(Found, Expected);
  { NORMALISED, and this is the whole fix for the entry-point disagreement: the
    token recorded is the EFFECTIVE preprocess platform, not whatever spelling
    the caller happened to hold. Measured before choosing (2026-08-17, every DB
    in `resolve-dbs`): 30 of 32 databases carried plat= and 2 carried plat=win64,
    so normalising toward the resolved token leaves the two big ones -- the
    6,993-file library-Win64 above all -- UNTOUCHED, and costs a one-time
    re-parse of ~1,968 files spread over small project DBs, 1,077 of which are
    on an older engine version and would re-parse on their next index anyway.
    Normalising the other way (dropping the token) would have invalidated the
    library index instead, i.e. the 12.5-hour walk. That is why the note said
    measure first. }
  Result:= Format('v=%s;schema=%d;pp=%d;plat=%s',
                  [DRAGLINT_EXTRACTOR_VERSION, Expected, Ord(APreprocess),
                   LowerCase(EffectiveIndexPlatform(APlatform))]) + ACfgLimb;
  { A7-I: ACfgLimb is ';cfg=<config>;defs=<digest>' for a PROJECT section and ''
    for library / folder / ad-hoc sections, whose string is therefore byte-
    identical to what it was before the limb existed. }
  { PR #8 (extractor 1.27.0): the compiler version picks IFDEF branches as surely as
    the platform does, so an index built for 10.3 (VER330) must not be read as
    current by a Delphi 13 run. Appended only when it is not the default, so a
    Delphi 13 index keeps the stamp it has always had. }
  if APreprocess and (TargetCompilerVersion <> DEFAULT_COMPILER_VERSION) then
    Result:= Result + Format(';cv=%d', [TargetCompilerVersion]);
end;

{ The `v=` limb of a stored indexer fingerprint, or '' when the stamp is absent
  or not in the `v=<ver>;...` form (a pre-fingerprint database, grandfathered
  by ApplyIndexerFingerprint). }
function ExtractorVersionOfFingerprint(const AFingerprint: string): string;
const
  VERSION_LIMB_PREFIX = 'v=';
begin
  Result:= FingerprintVersionLimb(AFingerprint, VERSION_LIMB_PREFIX);
end;

{ NEVER DOWNGRADE -- the owner's ruling 1 of 2026-09-14
  (docs\PLAN-multi-client-index-safety.md), enforced at the extractor's write
  path, i.e. the two places that can re-parse: DoIndex and BuildPlanItem. Runs
  BEFORE Migrate, so a refused run leaves the file byte-identical.

  THE HAZARD. ApplyIndexerFingerprint compares the stored fingerprint for
  INEQUALITY only: any difference forces a full re-parse, and the run then
  stamps ITS OWN version. So an engine OLDER than the one that built the index
  -- the VS Code extension's private copy sat at extractor 1.15.0 while the
  canonical engine had just written 1.16.0 in a 7-hour re-parse; a stale CLI on
  someone's PATH is the same shape -- would re-parse every file with the older
  extractor and stamp the database DOWN, exit 0, evidence gone. This is what
  protects that re-parse, from every client and not only the one we know.

  engine OLDER than the stamp  -> True: REFUSE (both versions named, stderr).
  engine EQUAL                 -> False: proceed.
  engine NEWER                 -> False: proceed (the ordinary bump-and-re-parse).

  COMPARED SEMANTICALLY (CompareDottedVersions), never as strings: '1.9.0'
  sorts above '1.10.0' lexically, and that is precisely the pair that would let
  an old engine through. The schema stamp is checked the same way, as an
  integer, because Migrate would write it down too. No flag overrides this --
  not --rebuild, not --force-reparse: both would still produce a downgraded
  database. The way back is the engine that built the index, or a delete.
  Pinned by DLTester DLT.T4fs8.IndexNeverDowngrades.

  THREE AXES since 2026-09-23: extractor, RESOLVER (resolver_fingerprint's r=
  limb vs DRAGLINT_RESOLVER_VERSION -- see the check below), and schema. }
function RefuseIfEngineOlderThanDb(const AStore: ISymbolStore; const ADbPath: string): Boolean;
var
  Stamp, DbVer   : string ;
  Found, Expected: Integer;
begin
  Result:= False;
  Stamp:= AStore.GetMetaValue(INDEXER_FP_KEY);
  DbVer:= ExtractorVersionOfFingerprint(Stamp);
  if (DbVer <> '') and (CompareDottedVersions(DRAGLINT_EXTRACTOR_VERSION, DbVer) < 0) then
  begin
    Writeln(ErrOutput, Format('ERROR: refusing to write %s', [ADbPath]));
    Writeln(ErrOutput, Format('  the index was built by extractor %s; this engine is extractor %s (drag-lint %s) -- OLDER.',
                              [DbVer, DRAGLINT_EXTRACTOR_VERSION, DRAGLINT_VERSION]));
    Writeln(ErrOutput, '  A writer never downgrades an index: re-parsing with an older extractor would throw away');
    Writeln(ErrOutput, '  the newer parse and stamp the database down, silently. Run the engine that built it,');
    Writeln(ErrOutput, '  or delete the index and rebuild it with this one. No flag overrides this.');
    Exit(True);
  end;
  { THE RESOLVER AXIS (ENG-2, docs\INBOX-URGENT-resolver-downgrade-not-refused.md).
    The resolver fingerprint is compared for INEQUALITY too: any difference
    clears every call edge, re-derives them with THIS engine's resolver and
    stamps ITS version. So an engine on resolver 1.5.1 re-resolving an index
    stamped 1.6.0 undid the newer resolve silently -- and --resolve-only, the
    one write that touches nothing BUT the resolver's output, was the purest
    form of it. Same semantics as the extractor check above: older refuses,
    equal or newer proceeds, an absent stamp is stale (never newer), compared
    semantically, and no flag -- --resolve-only included -- overrides it.
    Pinned by DLTester DLT.T4fs8.IndexNeverDowngradesResolver. }
  DbVer:= ResolverVersionOfFingerprint(AStore.GetMetaValue(RESOLVER_FP_KEY));
  if (DbVer <> '') and (CompareDottedVersions(DRAGLINT_RESOLVER_VERSION, DbVer) < 0) then
  begin
    Writeln(ErrOutput, Format('ERROR: refusing to write %s', [ADbPath]));
    Writeln(ErrOutput, Format('  the index was resolved by resolver %s; this engine is resolver %s (drag-lint %s) -- OLDER.',
                              [DbVer, DRAGLINT_RESOLVER_VERSION, DRAGLINT_VERSION]));
    Writeln(ErrOutput, '  A writer never downgrades an index: re-deriving with an older resolver would throw away');
    Writeln(ErrOutput, '  the newer call edges and stamp the database down, silently. Run the engine that resolved it,');
    Writeln(ErrOutput, '  or delete the index and rebuild it with this one. No flag overrides this, --resolve-only included.');
    Exit(True);
  end;
  AStore.IsSchemaCurrent(Found, Expected);
  if Found > Expected then
  begin
    Writeln(ErrOutput, Format('ERROR: refusing to write %s', [ADbPath]));
    Writeln(ErrOutput, Format('  the index is at schema v%d; this engine is schema v%d (drag-lint %s) -- OLDER.',
                              [Found, Expected, DRAGLINT_VERSION]));
    Writeln(ErrOutput, '  A writer never downgrades an index. Run the engine that built it, or delete the index');
    Writeln(ErrOutput, '  and rebuild it with this one.');
    Exit(True);
  end;
end;

// Decides whether this run re-parses everything, and records the current
// fingerprint. Returns True when the incremental skip is bypassed.
//
// NO STORED FINGERPRINT (2.20): no run into this DB ever came to its end. Until
// 2.20 the run took such a DB as its own, and a file another engine had stored
// before the stop, or a one-file run without the project's defines after it, was
// skipped as up to date for good. Now the stamps of the files decide: when one
// differs, the run reads those files again and keeps the ones at its own stamp.
function ApplyIndexerFingerprint(const AStore: ISymbolStore; const AIndexer: IIndexer;
  AForceArg, ARebuild, APreprocess: Boolean; const APlatform, ACfgLimb: string;
  AResolveOnly: Boolean): Boolean;
var
  Cur, Prev: string;
begin
  Cur := IndexerFingerprint(AStore, APreprocess, APlatform, ACfgLimb);
  Prev:= AStore.GetMetaValue(INDEXER_FP_KEY);
  var Others: Int64:= 0; { files of a DB without a stamp that another engine or another build stored }
  if (Prev = '') and not AResolveOnly then Others:= AStore.CountFilesNotStampedWith(Cur);
  Result:= AForceArg or (Others > 0) or ((Prev <> '') and (Prev <> Cur));
  { Say which of the three reasons actually applies. --rebuild sets ForceReparse
    (after the wipe every file is new anyway), so reporting it as
    "--force-reparse" would name a flag the caller never passed and hide the
    thing that really happened -- the index is about to be emptied. }
  if Result then
    if ARebuild then Writeln('Rebuild: ON (--rebuild; the index is cleared before the walk, so every file in scope is parsed fresh)')
    else if AForceArg then Writeln('Force reparse: ON (--force-reparse; ignoring the up-to-date skip)')
    else if Others > 0 then Writeln(Format('No index run into this DB came to its end, and %d file(s) in it were read by another engine or with other settings; those this run reaches are read again.', [Others]))
    else if AResolveOnly then Writeln(Format('Indexer changed since this DB was built (%s -> %s): --resolve-only parses nothing, the stored parses stay.', [Prev, Cur]))
    else Writeln(Format('Indexer changed since this DB was built (%s -> %s): re-parsing every file in scope.', [Prev, Cur]));
  AIndexer.SetForceReparse(Result);

  { PER-FILE RESUME (INBOX-index-runs-are-not-resumable).

    Every file this run commits is stamped with the current fingerprint --
    unconditionally, including on an ordinary incremental run, because a stamp is
    only useful to a LATER run and there is no way to know now which run will be
    the one that gets killed.

    Resuming, though, is permitted for exactly ONE of the three reasons a reparse
    can be forced. The distinction is the whole correctness argument:
      * the FINGERPRINT CHANGED -- resumable. A file stamped with the current
        fingerprint was already re-parsed by this engine, by an earlier run that
        did not finish, so skipping it is correct rather than merely cheap.
      * --force-reparse -- NOT resumable. The flag's meaning is "ignore the
        skip". Honouring a stamp would silently disobey the thing the caller
        typed.
      * --rebuild -- NOT resumable, and moot: the index is cleared before the
        walk, so no stamp survives to match.
    ARebuild and AForceArg are exactly what distinguishes them, and they are
    already in hand here. Anywhere else this would have to be re-derived, which
    is how the two would drift apart. }
  AStore.SetIndexerFingerprint(Cur);
  if Result and (not ARebuild) and (not AForceArg) then AIndexer.SetResumeFingerprint(Cur);
  { The DB-LEVEL stamp DELIBERATELY does not happen here -- see
    CommitIndexerFingerprint. Per-file stamps and the database-level one answer
    different questions: the per-file stamps say what has been done, the
    database-level one says the walk RAN TO COMPLETION. Only the second may be
    written up front, and it is not. }
end;

{ Stamps the current indexer fingerprint. Called ONLY once a walk has run to
  completion.

  It used to be stamped inside ApplyIndexerFingerprint, i.e. BEFORE the walk
  started, which inverted the whole point of the gate. An engine/schema/platform
  change correctly forced a full re-parse -- but the new fingerprint was already
  recorded, so if that long run was interrupted (Ctrl-C, a crash, a machine
  restart, and these runs are measured in HOURS on the library indexes) the NEXT
  run read Prev = Cur, concluded nothing had changed, and took the incremental
  up-to-date skip over every file the killed run never reached. Those files kept
  content parsed by the OLD engine, silently and with no diagnostic -- strictly
  worse than re-parsing from the beginning, because the index looked complete.

  Stamping after the walk makes an interrupted run cost time and nothing else:
  the fingerprint still reads stale, so the next run re-parses. The failure mode
  becomes "does redundant work", never "silently keeps stale parses".

  This does NOT give per-file resumability -- an interrupted run still restarts
  from the beginning. That needs the per-file indexed_at_version column tracked
  in INBOX-index-runs-are-not-resumable; this is the correctness half only.

  1.42, FINGERPRINT-STAMP-AFTER-WALK: IT STAYS AT END OF RUN, MEASURED. The proposal
  was to stamp right after the walk so a kill during resolve never forces a
  re-parse. It never did: the per-file stamps (ApplyIndexerFingerprint) are
  committed before the resolve, so the next run parses 0 files and resolves
  (run_index_kill_resolve_guard K4). Moving this stamp would buy nothing and would
  make ProbeLibraryReadiness read a library killed mid-resolve as finished.

  1.43: --resolve-only does not call this unconditionally. It walks nothing, so it
  cannot claim a walk completed: see CommitAfterResolveOnly. }
/// <summary>The CONTENT identity of the tree-sitter DLLs this process has loaded, in
/// the GRAMMAR_DLLS_META_KEY format: 'name=&lt;size&gt;:&lt;first 16 hex of SHA-256&gt;' per
/// module, ';'-joined, fixed order (runtime, delphi13, dfm).</summary>
/// <returns>The identity; a module not loaded reads 'name=not-loaded', one that cannot
/// be read 'name=unknown'.</returns>
/// <remarks>Path and mtime are left out on purpose (unlike TreeSitterModuleStamp): every
/// lane and VS Code copy of the engine has its own path and copy time, and the question
/// is "same bytes?". Hashes ~4.5 MB; called once per committed index run and once per
/// `info`.</remarks>
var
  GLoadedGrammarDlls: string; { LoadedGrammarDllsIdentity's cache: a loaded module does not change in-process }

function LoadedGrammarDllsIdentity: string;
const
  MODS: array[0..2] of string = ('tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll');
  HASH_HEX_LEN = 16; { first 16 hex chars of the SHA-256: enough to tell two builds apart }
var
  Buf: array[0..MAX_PATH] of Char;
  Parts: array[0..2] of string;
begin
  if GLoadedGrammarDlls <> '' then Exit(GLoadedGrammarDlls);
  for var I: Integer:= Low(MODS) to High(MODS) do
  begin
    var M: string:= MODS[I];
    var Part: string:= 'not-loaded';
    var H: HMODULE:= GetModuleHandle(PChar(M));
    if H <> 0 then
    begin
      Part:= 'unknown';
      if GetModuleFileName(H, Buf, Length(Buf)) <> 0 then
      try
        var P: string:= Buf;
        Part:= IntToStr(TFile.GetSize(P)) + ':' + Copy(THashSHA2.GetHashStringFromFile(P), 1, HASH_HEX_LEN);
      except
        on E: Exception do Part:= 'unknown';
      end;
    end;
    Parts[I]:= M + '=' + Part;
  end;
  Result:= string.Join(';', Parts);
  GLoadedGrammarDlls:= Result;
end;

/// <summary>Decides whether CommitIndexerFingerprint may (re)write the grammar_dlls stamp.</summary>
/// <param name="AStored">The stamp the DB holds ('' = none yet).</param>
/// <param name="ALoaded">LoadedGrammarDllsIdentity of this process.</param>
/// <param name="ARebuilding">A --rebuild is completing (every file was parsed by this run).</param>
/// <param name="AFingerprintChanged">The indexer fingerprint changes in this commit, so every
/// file was re-parsed under it.</param>
/// <returns>True to write ALoaded; False keeps AStored, which then still differs and `info`
/// keeps reporting it until a run that re-parsed everything.</returns>
/// <remarks>An incremental run that parsed a few files must NOT relabel the rest: that is
/// exactly how a wrong-grammar re-parse would read as healed after the DLL was put back.
/// A first stamp ('' stored) can only claim the current DLLs -- older parses are unknowable.</remarks>
function MayStampGrammarDlls(const AStored, ALoaded: string; ARebuilding, AFingerprintChanged: Boolean): Boolean;
begin
  Result:= (AStored = '') or (AStored = ALoaded) or ARebuilding or AFingerprintChanged;
end;

procedure CommitIndexerFingerprint(const AStore: ISymbolStore;
  APreprocess: Boolean; const APlatform, ACfgLimb: string; AKeepRebuildMark: Boolean = False);  // dl:ok boolean-flag-parameter@2cee -- REVIEWED 2026-12-24 INDEXTAIL26-2: the one stamp of the set a shared database's section may not write; splitting would let a caller forget it
begin
  var NewFp: string:= IndexerFingerprint(AStore, APreprocess, APlatform, ACfgLimb);
  { grammar_dlls: read the PREVIOUS fingerprint and the rebuild flag before either is rewritten. }
  var Loaded: string:= LoadedGrammarDllsIdentity;
  var StoredDlls: string:= AStore.GetMetaValue(GRAMMAR_DLLS_META_KEY);
  if MayStampGrammarDlls(StoredDlls, Loaded,
       AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) <> '',
       AStore.GetMetaValue(INDEXER_FP_KEY) <> NewFp) then
    AStore.SetMetaValue(GRAMMAR_DLLS_META_KEY, Loaded)
  else
    Writeln(ErrOutput, 'note: this index was parsed with other tree-sitter DLLs (', StoredDlls,
      ') than this engine loads (', Loaded, '); an incremental run does not re-parse for that -- ',
      'run index --rebuild to re-parse with these.');
  AStore.SetMetaValue(INDEXER_FP_KEY, NewFp);
  CommitIndexPages(AStore);
  { The freshness stamp rides the fingerprint's guarantee rather than getting a
    site of its own: BOTH are written only after a walk that ran to completion,
    so an interrupted run leaves both untouched and the next run still knows it
    must look. Stamped separately from the per-file mtimes because it answers a
    different question -- "was this DB ever completed by an engine that records
    freshness at all" -- which is what lets a pre-upgrade index report UNKNOWN
    instead of being judged against evidence it never stored. }
  AStore.SetMetaValue(INDEXED_AT_KEY, IntToStr(NowUnixUtc));
  { The RESOLVER stamp rides the same guarantee, and for the same reason: it is
    written only after a run whose resolve pass completed. See
    ResolverFingerprint for why it is separate from the indexer one. }
  AStore.SetMetaValue(RESOLVER_FP_KEY, ResolverFingerprint(AStore));
  { B-23: the walk completed, so a --rebuild that cleared this DB is over and
    DbMembership may answer member / notmember again. Same guarantee as above:
    a killed rebuild never reaches here and its DB keeps reading UNKNOWN.
    2.6 INDEXTAIL26-2: one section of a SHARED database cannot say that; index --all does, after the
    last of them (ClearSharedRebuildMarks). }
  if not AKeepRebuildMark then AStore.SetMetaValue(REBUILD_IN_PROGRESS_META_KEY, '');
end;

{ 1.43 RESOLVE-ONLY-STAMPS-OVER-STALE-PARSES. The stamp after a --resolve-only run,
  which walked nothing and so may not simply claim that a walk completed: stamping
  the current fingerprint over stale parses made the next plain run read
  Prev = Cur and keep them for ever, silently.

    rebuild marker set, or no stored fingerprint  -> the walk was never known to
        complete: resolver stamp only. With no stored fingerprint the next plain
        run adopts one (grandfathered, ApplyIndexerFingerprint).
    stored = current                              -> the parses are as good as they
        were: the full stamp, as before (idempotent).
    stored <> current, every file stamped current -> a run killed in its resolve:
        the walk finished, the parses are this engine's, and this pass finished the
        resolve. The full stamp: this is how a killed re-parse recovers.
    stored <> current, some file not current      -> resolver stamp only. The next
        plain run re-parses just those files (resume keeps the good parses).

  The resolver stamp is written on every path because the pass really completed.
  Pinned by DLTester DLT.T4as3.ResolveOnlyStaleStampGuard.

  1.53.1: a ONE-FILE run into a database that already holds an index is the same case -- it walked one
  file, so it may not claim the others (AWhat names the run in the note). See TOneFilePlan. }
procedure CommitAfterResolveOnly(const AStore: ISymbolStore;
  APreprocess: Boolean; const APlatform, ACfgLimb: string; const AWhat: string = 'Resolve-only');
var
  Cur, Prev: string;
  NotCurrent: Int64;
begin
  Cur:= IndexerFingerprint(AStore, APreprocess, APlatform, ACfgLimb);
  Prev:= AStore.GetMetaValue(INDEXER_FP_KEY);
  NotCurrent:= AStore.CountFilesNotStampedWith(Cur);
  if (AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '') and (Prev <> '') and ((Prev = Cur) or (NotCurrent = 0)) then
  begin
    CommitIndexerFingerprint(AStore, APreprocess, APlatform, ACfgLimb);
    Exit;
  end;
  AStore.SetMetaValue(RESOLVER_FP_KEY, ResolverFingerprint(AStore));
  if AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) <> '' then
    Writeln(AWhat, ': an interrupted --rebuild is still open; the next plain index finishes its walk.')
  else if Prev = '' then
    Writeln(AWhat, ': this DB records no indexer fingerprint yet; the next project or folder index, or one with --rebuild, records it.')
  else
    Writeln(Format('%s: %d file(s) not at the current indexer fingerprint; the next plain index re-parses them (resuming, good parses kept).', [AWhat, NotCurrent]));
end;

type
  { 1.53.1 (AUTODOC review HIGH-1 / M1 / M2): how a ONE-FILE index run into a database that already
    holds an index parses its file. The stored fingerprint names the build every other file was parsed
    with, so that build is taken from it; the DB-level stamp stays what it was (FinishOneFileRun). }
  TOneFilePlan = record
    Applies     : Boolean; { one file, into a database already indexed (or left open by a killed run) }
    IsProject   : Boolean; { the database is a project's index }
    Stored      : string ; { its indexer_fingerprint, '' = no run ever completed it }
    Platform    : string ; { stored platform, '' = none }
    Config      : string ; { stored build config, '' = none named }
    BuildDproj  : string ; { the project file whose defines it was built with, '' = built-ins }
    ScopeProject: string ; { the project file whose include / used-unit context applies, '' = none }
    NoPreprocess: Boolean;
    CompilerVer : Integer;
  end;

{ The fingerprint limbs that name the BUILD: everything but the engine's own v= / schema= and the
  mixed mark. }
function BuildLimbsOf(const AFingerprint: string): string;
begin
  Result:= '';
  for var L: string in AFingerprint.Split([';']) do
    if not (L.StartsWith('v=') or L.StartsWith('schema=') or (L = FP_LIMB_MIXED)) then Result:= Result + L + ';';
end;

{ 2.8 D5FIX28. A project with only a .dpr / .dpk names no compiler version; the first index run got it from
  --target-compiler. A renewal without that option (the hint after an edit, the re-index of lint, a chart) keeps
  it: the newest compiler would take other $IFDEF branches. A .dproj names its version itself and is not touched. }
procedure KeepStoredCompiler(const pStored: string; const pArgs: TArgs);
begin
  if (Trim(pArgs.TargetCompiler) <> '') or not MatchText(ExtractFileExt(pArgs.ProjectPath), ['.dpr', '.dpk']) or
     TFile.Exists(ChangeFileExt(pArgs.ProjectPath, '.dproj')) then Exit;
  var Kept: Integer:= StrToIntDef(FingerprintLimbValue(pStored, 'cv='), 0);
  if (Kept = 0) or (Kept = TargetCompilerVersion) then Exit;
  SetTargetCompilerVersion(Kept);
  Writeln(Format('target compiler: %s, as this index was built (%s names no version; --target-compiler changes it)',
    [CompilerDisplayName(Kept), ExtractFileName(pArgs.ProjectPath)]));
end;

{ Reads how the database was built (TOneFilePlan). Inactive for a project / folder run, for --rebuild
  (it clears the database and walks afresh) and for a database nothing was ever indexed into. }
function PlanOneFileIndex(const AStore: ISymbolStore; const ADbPath: string; const AArgs: TArgs; ADbWasEmpty: Boolean): TOneFilePlan;
begin
  Result:= Default(TOneFilePlan);
  if (AArgs.ProjectPath <> '') or AArgs.ScanLibraries or AArgs.Rebuild or not TFile.Exists(AArgs.Path) then Exit;
  Result.Stored:= AStore.GetMetaValue(INDEXER_FP_KEY);
  if ADbWasEmpty and (Result.Stored = '') and (AStore.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '') then Exit;
  Result.Applies  := True;
  var Cfg: string := FingerprintLimbValue(Result.Stored, FP_LIMB_CONFIG);
  Result.IsProject:= (Cfg <> '') or SameText(AStore.GetMetaValue(SCAN_TYPE_KEY), SCAN_TYPE_PROJECT) or
    (Trim(AStore.GetMetaValue(PROJECT_TAG_KEY)) <> '') or ((Result.Stored = '') and (ProjectOfDb(ADbPath) <> ''));
  if Result.Stored = '' then Exit;
  Result.Platform    := FingerprintLimbValue(Result.Stored, FP_LIMB_PLATFORM);
  Result.NoPreprocess:= FingerprintLimbValue(Result.Stored, 'pp=') = '0';
  Result.CompilerVer := StrToIntDef(FingerprintLimbValue(Result.Stored, 'cv='), DEFAULT_COMPILER_VERSION);
  if not Result.IsProject then Exit;
  if Cfg <> FP_CONFIG_JSON then Result.Config:= Cfg;
  var Projects: TArray<string>:= ProjectFilesOfStore(AStore, ADbPath);
  if Length(Projects) = 0 then Exit;
  var Proj: string:= Projects[0];
  if Cfg <> '' then
  begin
    { a .dpr and the .dproj beside it are two builds: the one that gives the stored limbs built the index }
    for var Candidate: string in Projects do
    begin
      var Build: TActiveBuild:= ResolveIndexBuild(Candidate, Result.Platform, Result.Config);
      if not BuildLimbsOf(Result.Stored).Contains(IndexCfgLimb(Build) + ';') then Continue;
      Proj:= Candidate;
      Break;
    end;
    Result.BuildDproj:= Proj;
  end;
  if MatchText(ExtractFileExt(AArgs.Path), ['.pas', '.inc']) then Result.ScopeProject:= Proj;
end;

{ Why a one-file run must not write a PROJECT index: '' = it may. A folder / ad-hoc database is never
  refused. ACur is the fingerprint this run would parse with. }
function OneFileRefusal(const APlan: TOneFilePlan; const ACur: string): string;
begin
  Result:= '';
  if not (APlan.Applies and APlan.IsProject) then Exit;
  if APlan.Stored = '' then Exit('no index run ever completed it, so the build its files are parsed with is unknown');
  if (FingerprintLimbValue(APlan.Stored, FP_LIMB_CONFIG) <> '') and (APlan.BuildDproj = '') then
    Exit('its project file is not on disk, so the defines it was built with cannot be read');
  if BuildLimbsOf(ACur) <> BuildLimbsOf(APlan.Stored) then
    Result:= Format('it was built as %s, this run would parse the file as %s', [APlan.Stored, ACur]);
end;

{ The end of a one-file run: never a claim about the files it did not walk (CommitAfterResolveOnly's
  rule). A folder database whose file was parsed with ANOTHER build (an explicit --platform /
  --no-preprocess) keeps its stamp plus the mixed mark, so the next folder run sees a difference and
  re-parses exactly the files not at its fingerprint. }
procedure FinishOneFileRun(const AStore: ISymbolStore; APreprocess: Boolean; const APlatform, ACfgLimb: string);
begin
  CommitAfterResolveOnly(AStore, APreprocess, APlatform, ACfgLimb, 'One file');
  var Stored: string:= AStore.GetMetaValue(INDEXER_FP_KEY);
  if (Stored = '') or Stored.Contains(FP_LIMB_MIXED) then Exit;
  if BuildLimbsOf(Stored) <> BuildLimbsOf(IndexerFingerprint(AStore, APreprocess, APlatform, ACfgLimb)) then
    AStore.SetMetaValue(INDEXER_FP_KEY, Stored + ';' + FP_LIMB_MIXED);
end;

{ v21: opens --library-db paths as read-only extra stores for cross-DB call
  resolution. Failures are SKIPPED with a warning rather than fatal: a missing or
  stale library index must degrade the answer, never break the index run -- the
  primary index is still perfectly valid without it.
  149 INT: a STALE schema is skipped too. TSQLiteSymbolStore.Create does not raise on one -- it
  returns a store whose prepared queries are nil -- and the calls stage then died in
  TDataSet.GetActive (FindSymbolsByExactName via TLibraryOracle) on every index run against a
  library still at the previous SCHEMA_VERSION (23 -> 24 in 149). Same rule as
  OpenLibraryStoreIfCurrent; guard tests\autotest\run_index_stale_library_guard.ps1. }
function OpenLibraryStores(const AArgs: TArgs): TArray<ISymbolStore>;
var
  P: string;
  S: ISymbolStore;
  Found, Expected: Integer;
begin
  Result:= nil;
  for P in AArgs.LibraryDbs do
  begin
    if not TFile.Exists(P) then
    begin
      Writeln(ErrOutput, '  (library-db skipped, not found) ', P);
      Continue;
    end;
    try
      S:= TSQLiteSymbolStore.Create(P); { 2.4 ISOWRITE25: a machine-manifest DB opens read-only in an isolated copy (GWriteOpenGuard) }
      { 150 SC: READABLE, not current -- a library one additive version old is used, not skipped }
      S.IsSchemaCurrent(Found, Expected);
      if not IsSchemaReadable(Found) then
      begin
        Writeln(ErrOutput, Format('  (library-db skipped, %s) %s', [SchemaUnreadableReason(Found), P]));
        Continue;
      end;
      Result:= Result + [S];
      Writeln('  + library-db ', P);
    except
      on E: Exception do
        Writeln(ErrOutput, '  (library-db skipped, ', E.ClassName, ') ', P);
    end;
  end;
end;

/// <summary>The run's library-path facts, for `index --project`: the line naming a
/// foreign Studio, the fallback note, and with --json one object an agent can read.</summary>
/// <param name="AStudio">The project's choice.</param>
/// <param name="AAsJson">--json.</param>
/// <param name="AStore">The store for the counts; nil on a dry run, which has none.</param>
/// <remarks>Prints nothing at all for a project on the default Studio without --json,
/// so a Delphi 13 run's output is what it always was.</remarks>
procedure WriteIndexStudioSummary(const AStudio: TTargetStudio; AAsJson: Boolean; const AStore: ISymbolStore);
var
  JRoot: TJSONObject;
  JLib : TJSONObject;
begin
  if AStudio.SummaryLine <> '' then Writeln(AStudio.SummaryLine);
  if AStudio.Note <> '' then Writeln(AStudio.Note);
  if not AAsJson then Exit;
  JRoot:= TJSONObject.Create;
  try
    JRoot.AddPair('schema', 'drag-lint/index/1');
    if AStore <> nil then
    begin
      JRoot.AddPair('files', TJSONNumber.Create(AStore.CountFiles));
      JRoot.AddPair('symbols', TJSONNumber.Create(AStore.CountSymbols));
      JRoot.AddPair('refs', TJSONNumber.Create(AStore.CountReferences));
      JRoot.AddPair('code_pages', ReadPageReport(AStore, '', False).ToJson); { 2.13: additive }
    end;
    JLib:= TJSONObject.Create;
    JRoot.AddPair('library_path', JLib);
    JLib.AddPair('requested_bds', AStudio.RequestedBds);
    JLib.AddPair('used_bds', AStudio.UsedBds);
    JLib.AddPair('note', AStudio.Note);
    Writeln(JRoot.ToJSON);
  finally
    JRoot.Free;
  end;
end;

/// <summary>Returns every path that lies under one of the --exclude-under roots.</summary>
/// <param name="APaths">Scope list (files) a project index is about to walk.</param>
/// <param name="ARoots">The --exclude-under values; empty means no path is under one.</param>
/// <returns>The entries of APaths under an excluded root (case-insensitive, whole path segments).</returns>
/// <remarks>v151 EXCL (owner OQ4): a project's members are its listed units plus every non-library unit
/// reached through `uses`; folder location counts for platform libraries only. So `index --project` no longer
/// DROPS these paths (E-UNWITH-EXCLUDE did): DoIndex keeps them and names them in a note. Both sides are
/// normalised (`/` -> `\`, a relative root expanded against the current directory), as 152b R16 required.
/// Pinned by DLTester DLT.T2f1.IndexExcludeUnderSlashForms and DLTester DLT.T4as4.V151ExclClosureLinks.</remarks>
function PathsUnderExcludeRoots(const APaths, ARoots: TArray<string>): TArray<string>;
begin
  Result:= [];
  if Length(ARoots) = 0 then Exit;
  var Norm: TArray<string>:= [];
  for var R in ARoots do
    if R <> '' then
      Norm:= Norm + [LowerCase(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(
        ExpandFileName(R.Replace('/', '\')))))];
  for var P in APaths do
  begin
    var L: string:= LowerCase(P.Replace('/', '\'));
    var Hit: Boolean:= False;
    for var N in Norm do
      if StartsStr(N, L) then Hit:= True;
    if Hit then Result:= Result + [P];
  end;
end;

/// <summary>Every folder a LIBRARY section of AManifest indexes, for every platform the
/// section expands to, as absolute paths (STRAY, OQ14).</summary>
/// <param name="AManifest">The manifest this run loaded.</param>
/// <returns>The library roots; empty when the manifest has no library section.</returns>
/// <remarks>Keyed on the section KIND (smLibrary), like LibrarySectionDbs.</remarks>
function LibrarySectionRoots(const AManifest: TIndexManifest): TArray<string>;
var
  Resolver: DRagLint.Project.Resolver.TProjectResolver;
  PS      : TPlanSection;
begin
  Result:= nil;
  Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
  try
    for PS in ResolvePlan(AManifest, nil, Resolver).Items do
      if PS.Mode = smLibrary then Result:= Result + PS.Roots;
  finally
    Resolver.Free;
  end; // try
end;

/// <summary>The library root that contains AFile, or '' when none does (STRAY, OQ14).</summary>
/// <param name="ARoots">From LibrarySectionRoots.</param>
/// <param name="AFile">The project file (.dproj / .dpr / .dpk) a project index was asked for.</param>
/// <returns>The first containing library root, as given; '' when the file lies under none.</returns>
function LibraryRootContaining(const ARoots: TArray<string>; const AFile: string): string;
begin
  Result:= '';
  var L: string:= LowerCase(ExpandFileName(AFile).Replace('/', '\'));
  for var R: string in ARoots do
  begin
    if R = '' then Continue;
    var Norm: string:= LowerCase(IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(
      ExpandFileName(R.Replace('/', '\')))));
    if StartsStr(Norm, L) then Exit(R);
  end;
end;

/// <summary>True when ADb is a library database: a library section of the manifest names it,
/// or its file name is `library-*.sqlite` (STRAY, OQ14).</summary>
/// <param name="ALibraryDbs">From LibrarySectionDbs.</param>
/// <param name="ADb">The database path a project index would write.</param>
/// <returns>True for a library database.</returns>
function IsLibraryDbForProjectRefusal(const ALibraryDbs: TArray<string>; const ADb: string): Boolean;
begin
  var Nm: string:= LowerCase(ExtractFileName(ADb));
  Result:= IsLibrarySectionDb(ALibraryDbs, ADb) or (StartsStr('library-', Nm) and EndsStr('.sqlite', Nm));
end;

/// <summary>1.70 LIBSPEED: everything of an index run that shapes the rows of its conditional library copies,
/// apart from the copies and the library themselves (CondSeedPath adds those).</summary>
/// <param name="AArgs">The run's arguments: the doc, size, filter and usage-ref options enter.</param>
/// <param name="AFingerprint">The indexer and the resolver fingerprint of the run.</param>
/// <param name="AProfileDigest">The digest of the project's active defines.</param>
/// <returns>The key text; '' for a run without a named library (--library-db).</returns>
/// <remarks>The engine's own size and time are part of it, so two builds never share a seed, and so is every
/// DRAGLINT_* variable but the profile switches: a test seam must never be answered from a seed.</remarks>
function CondSeedKeyBase(const AArgs: TArgs; const AFingerprint, AProfileDigest: string): string;
begin
  if Length(AArgs.LibraryDbs) = 0 then Exit('');
  for var D: string in AArgs.LibraryDbs do
    if not TFile.Exists(D) then Exit('');
  Result:= CondSeedKeyOf(string.Join('|', [BoolToStr(AArgs.Docs.CaptureLooseComments, True), AArgs.Docs.ImplPrecedence,
    AArgs.Docs.AllowBlankLineGap.ToString, BoolToStr(AArgs.DeepExplicit and not AArgs.Deep, True),
    string.Join(';', AArgs.ExcludeGlobs + AArgs.ExcludeUnder + AArgs.IncludeOnlyGlobs), BoolToStr(AArgs.UseIgnore, True),
    AArgs.MaxFileKB.ToString]), AFingerprint, AProfileDigest);
end;

/// <summary>1.70 LIBSPEED2: the seed key text shared by `index --project --library-db` (CondSeedKeyBase) and the
/// sections of `index --all`: the engine (product and extractor version, its exe's size and time, the grammar
/// DLLs), the indexer and resolver fingerprint, the defines, the run's parse options and every DRAGLINT_* variable but
/// the profile switches.</summary>
/// <param name="AOptions">The run's options that shape the rows of a parse, as one text.</param>
/// <param name="AFingerprint">The indexer and the resolver fingerprint of the run.</param>
/// <param name="AProfileDigest">The digest of the project's active defines.</param>
/// <returns>The key text; CondSeedPath adds the library databases (size and time, -wal included) and the copies.</returns>
/// <remarks>A test seam (a DRAGLINT_* variable) must never be answered from a seed, and two engine builds never share
/// one.</remarks>
function CondSeedKeyOf(const AOptions, AFingerprint, AProfileDigest: string): string;
begin
  var Env: TStringList:= TStringList.Create;
  try
    var Block: PChar:= GetEnvironmentStrings;
    try
      var P: PChar:= Block;
      while P^ <> #0 do
      begin
        var V: string:= P;
        if StartsText('DRAGLINT_', V) and not StartsText('DRAGLINT_PROFILE', V) then Env.Add(V);
        Inc(P, Length(V) + 1);
      end;
    finally
      FreeEnvironmentStrings(Block);
    end;
    Env.Sort;
    Result:= string.Join('|', [DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION, TFile.GetSize(ParamStr(0)).ToString,
      DateTimeToUnix(TFile.GetLastWriteTimeUtc(ParamStr(0))).ToString, LoadedGrammarDllsIdentity, AFingerprint, AProfileDigest,
      AOptions, Env.Text]);
  finally
    Env.Free;
  end;
end;

function DoIndex(const AArgs: TArgs): Integer;
var
  IdxStudio: TTargetStudio                             ;
  Store    : ISymbolStore                              ;
  Indexer  : IIndexer                                  ;
  Parser   : IParser                                   ;
  StartTime: TStopwatch                                ;
  Elapsed  : Double                                    ;
  Resolver : DRagLint.Project.Resolver.TProjectResolver;
  Folders  : TArray<string>                            ;
  F        : string                                    ;
begin
  var FolderNames: IInterface:= PPKeepFolderNames;  // dl:ok write-only-local@e2e9 -- REVIEWED 2026-12-27 R8: scope guard -- the names are kept until this routine returns
  var PPScope: IInterface:= PPUnitSourceScope; { 2.3 G1LSPSRC23: the used-unit source this run installs ends with it }  // dl:ok write-only-local@abc0 -- REVIEWED 2026-12-21 G1LSPSRC23: scope guard -- releasing it at the end of the routine restores the outer used-unit source; it is never meant to be read
  if (AArgs.Path = '') and (AArgs.ProjectPath = '') and (not AArgs.ScanLibraries) then
  begin
    { 146 k1 / 148 LS: --resolve-only walks nothing, so "requires a <path>" read as a contradiction.
      Say what the scope argument is FOR, and name the form that needs none (--all). }
    if AArgs.ResolveOnly then
      Writeln('ERROR: index --resolve-only parses nothing, but it re-derives the edges of ONE section, so it ' +
        'still needs the scope that DB was indexed from: --project <file.dproj> (a project DB) or <path> ' +
        '(a library / folder DB), with --db <file.sqlite>. Every manifest section at once: index --all --resolve-only')
    else
      Writeln('ERROR: index requires a <path>, --project <file.dproj>, ' + 'or --scan-libraries');
    Exit(2);
  end;
  if AArgs.Path <> '' then
    if not (TDirectory.Exists(AArgs.Path) or TFile.Exists(AArgs.Path)) then
    begin
      Writeln('ERROR: path does not exist: ', AArgs.Path);
      Exit(2);
    end;
  if AArgs.ProjectPath <> '' then
    if not TFile.Exists(AArgs.ProjectPath) then
    begin
      Writeln('ERROR: .dproj not found: ', AArgs.ProjectPath);
      Exit(2);
    end;

  { The manifest search starts at what is being indexed: the positional path,
    else the --project file, else the CWD. }
  var IndexTarget: string:= AArgs.Path;
  if IndexTarget = '' then IndexTarget:= AArgs.ProjectPath;
  if IndexTarget = '' then IndexTarget:= GetCurrentDir;
  { A WRITE REFUSES A MANIFEST IT COULD NOT PARSE (1.20.4 Task 4) -- even with
    an explicit --db, because this run still reads the manifest (the size
    guard) and a broken one is the user's to fix, not ours to half-read. BOTH
    walks this verb makes are checked: from the target (DB selection, below)
    and from the CWD (the size guard). Each is loaded ONCE and reused. }
  StartWatchStep('index', 'reading the manifest for ' + IndexTarget);
  var TargetManifest: TIndexManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), IndexTarget);
  if ManifestWriteRefused('index', TargetManifest) then Exit(2);
  var CwdManifest: TIndexManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
  if ManifestWriteRefused('index', CwdManifest) then Exit(2);
  { A CWD "db" KEY MAY NOT REDIRECT A WRITE THAT IS NOT UNDER IT (INBOX 2026-09-29 4b-1;
    guard DLTester DLT.T2f1.IndexCwdConfigDbAnchor). The .drag-lint.json found by walking up
    from the CWD can belong to a different tree; honouring its "db" for a target outside
    that tree overwrote another project's index. Ignored with a warning; --db still wins. }
  var IdxArgs: TArgs:= AArgs;
  if IdxArgs.DbFromConfig then
  begin
    var CfgDir: string:= IncludeTrailingPathDelimiter(TPath.GetFullPath(ExtractFilePath(IdxArgs.DbConfigFile)));
    if not IncludeTrailingPathDelimiter(TPath.GetFullPath(IndexTarget)).StartsWith(CfgDir, True) then
    begin
      Writeln(ErrOutput, 'WARNING: index: ignoring the "db" key of ', IdxArgs.DbConfigFile,
        ' -- the target ', IndexTarget, ' is not under that file''s folder; pass --db to choose the database.');
      IdxArgs.DbPaths     := nil;
      IdxArgs.DbPath      := '';
      IdxArgs.DbFromConfig:= False;
    end;
  end;
  { 2.2 ISOGUARD: a db the defaults file chose is never WRITTEN by a stray engine copy (owner: fail closed). }
  if IdxArgs.DbFromConfig and StrayEngineConfigWriteRefused('index', 'db', IdxArgs.DbConfigFile) then Exit(2);
  { STRAY (OQ14): a project may not live under a library root -- the library index already walks
    that folder, so a second project index of it would double-count it. Refused before any write. }
  var IsProjectTarget: Boolean:= (AArgs.ProjectPath <> '') or MatchText(ExtractFileExt(IndexTarget), ['.dpr', '.dproj', '.dpk']);
  if IsProjectTarget then
  begin
    var LibRoot: string:= LibraryRootContaining(LibrarySectionRoots(TargetManifest), IndexTarget);
    if LibRoot <> '' then
    begin
      Writeln(ErrOutput, 'ERROR: index: the project ', ExpandFileName(IndexTarget), ' lies under the library root ', LibRoot, '.');
      Writeln(ErrOutput, '       A project may not live in a library folder (known limitation). Move the project out of that folder,');
      Writeln(ErrOutput, '       or remove the folder from the manifest''s library section, then index it again.');
      Exit(2);
    end;
  end;
  var ResolvedDb: string:= ResolveIndexDb(IdxArgs, IndexTarget, TargetManifest);
  { STRAY (OQ14): a library database is never the write target of a PROJECT index. }
  if IsProjectTarget and (ResolvedDb <> '') and
     IsLibraryDbForProjectRefusal(LibrarySectionDbs(TargetManifest), ResolvedDb) then
  begin
    Writeln(ErrOutput, 'ERROR: index: ', ResolvedDb, ' is a library database and cannot hold a project index.');
    Writeln(ErrOutput, '       Pass the project''s own database: drag-lint resolve-dbs --project <x.dproj>  (or --db <Project>.sqlite).');
    Exit(2);
  end;
  if ResolvedDb = '' then
  begin
    { A project target's refusal (two claimants, or no manifest) was already
      printed by ResolveProjectWriteDb; one message, not two. }
    if (AArgs.ProjectPath = '') and not MatchText(ExtractFileExt(IndexTarget), ['.dpr', '.dproj', '.dpk']) then
    begin
      Writeln('ERROR: index: no --db given and no index location resolves for this target.');
      Writeln('       Run "drag-lint resolve-dbs" or pass --db <file.sqlite>.');
    end;
    Exit(2);
  end;
  { 2.4 ISOWRITEIDX: an isolated engine copy never writes a machine-manifest DB (incident 2026-12-05); --dry-run writes nothing. }
  if (not AArgs.DryRun) and ForeignDbWriteRefused('index', ResolvedDb) then Exit(2);
  Writeln('Database: ', ResolvedDb);
  { A "db" key found by walking up from the CWD decides this write although the
    user typed no --db -- and it may belong to another project's tree (INBOX
    2026-09-29 item 4b). Say where it came from, on its own line so a reader of
    the Database: line is unaffected. }
  if IdxArgs.DbFromConfig and SameText(ResolvedDb, IdxArgs.DbPath) then
    Writeln('          (the "db" key of ', IdxArgs.DbConfigFile, '; pass --db to write elsewhere)');
  { ORM3DB-WRITER: a directory index with no --db silently CREATED a database in a project root
    (C:\Projects\DB\ORM3\drag-lint.sqlite, 192 MB). Refusing would break the documented
    `index <folder>` use, so a database this run is about to create, with no --db to name it,
    says so on its own line (the Database: line above is unchanged). }
  if (not AArgs.DryRun) and (Length(IdxArgs.DbPaths) = 0) and (not TFile.Exists(ResolvedDb)) then
    Writeln('          (new database: this file does not exist yet and no --db was given, so this run CREATES it; ',
            'pass --db <file.sqlite> to write elsewhere)');

  { CREATE THE _D-RAG HOME BEFORE OPENING. The --all path already does this
    for a manifest item; this single-target path never did, because the old
    cwd default always pointed at a directory that already existed. Now that a
    folder scan resolves to <target>\_D-RAG\<name>.sqlite, the home usually
    does NOT exist yet, and SQLite answers 'unable to open database file' --
    measured 2026-08-26, and it reads like a permissions problem rather than a
    missing directory. }

  { --dry-run MUST NOT TOUCH THE DISK (W5-C): no _D-RAG home, no DB file, no Migrate or
    fingerprint stamp on an existing one. The pipeline below needs a store to report what it
    would do, so a dry run gets a throw-away in-memory one. The cost: a dry run does not
    preview refusals that read the stored DB (project-tag conflict, engine older than DB). }
  StartWatchStep('index', 'checking the folder and the state of ' + ResolvedDb);
  if not AArgs.DryRun then CreateFolderOf(ResolvedDb);

  { REFUSE A FOLDER INTO A PROJECT DATABASE BEFORE ANYTHING WRITES. The same
    refusal further down ran after Migrate, the fingerprint stamp and --rebuild's
    ClearAllFiles, so `index <dir> --db <projectDb> --rebuild` EMPTIED the
    project index and then refused (Gitea drag-lint#22). It also has to come
    before the one-writer lock: a folder aimed at a project index is refused
    for what it is, whether or not another run is writing. A read-only peek at
    the stamp; the later check stays for the unstamped-database NOTE. }
  var EarlyProjectScoped: Boolean:= (AArgs.ProjectPath <> '') or
    SameText(ExtractFileExt(AArgs.Path), '.dpr') or SameText(ExtractFileExt(AArgs.Path), '.dproj');
  if (not EarlyProjectScoped) and (not AArgs.ResolveOnly) and TDirectory.Exists(AArgs.Path)
     and TFile.Exists(ResolvedDb) then
  begin
    var PeekScanType: string:= '';
    try
      var Peek: ISymbolStore:= TSQLiteSymbolStore.Create(ResolvedDb, {AReadOnly=}True);
      PeekScanType:= Peek.GetMetaValue(SCAN_TYPE_KEY);
    except  // dl:ok bare-except@75f9 -- REVIEWED 2026-10-30: read-only peek; any failure means not-known-to-be-a-project-DB and the later checks report it
      PeekScanType:= ''; { unreadable here: the checks below report it as before }
    end;
    if SameText(PeekScanType, SCAN_TYPE_PROJECT) then
    begin
      WriteFolderIntoProjectRefusal(ResolvedDb, AArgs.Path);
      Exit(2);
    end;
  end;

  { IDXSUBREBUILD24: --rebuild calls ClearAllFiles, which empties the WHOLE database, and the walk
    then re-indexes only the target. A folder or file target narrower than what the database holds
    (`index rtl\sys --rebuild --db <library>`) therefore deleted every other root's rows -- measured:
    a whole platform library cleared for a one-folder re-parse. REFUSED, before any write, rather
    than narrowing the clear to the target: a scoped clear would be a second row-deleting path with
    its own rebuild-in-progress and resolve-ordering rules, while the refusal changes nothing and
    the narrow intent already has a flag (--force-reparse re-parses the target, keeps the rest).
    Project-scoped targets (--project, a .dpr/.dproj/.dpk path) keep the whole-DB clear: the
    project DB IS the project, and that clear is how an out-of-scope file leaves it.
    --scan-libraries names its own (whole) scope and is not checked. A peek that cannot read the
    database refuses too: the safe answer for a flag that deletes rows. }
  var RebuildTargetIsNarrowable: Boolean:= (AArgs.ProjectPath = '') and (not AArgs.ScanLibraries) and (AArgs.Path <> '')
    and not MatchText(ExtractFileExt(AArgs.Path), ['.dpr', '.dproj', '.dpk']);
  if AArgs.Rebuild and RebuildTargetIsNarrowable and TFile.Exists(ResolvedDb) then
  begin
    const OUTSIDE_SAMPLE: Integer = 3; { paths named in the refusal }
    var Outside: TArray<string>:= nil;
    var OutCount: Integer:= 0;
    try
      var Peek: ISymbolStore:= TSQLiteSymbolStore.Create(ResolvedDb, {AReadOnly=}True);
      OutCount:= (Peek as TSQLiteSymbolStore).FilesOutsideRoots([AArgs.Path], OUTSIDE_SAMPLE, Outside);
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, Format('ERROR: --rebuild refused: cannot read %s to check what it holds outside %s: %s: %s',
                                  [ResolvedDb, AArgs.Path, E.ClassName, E.Message]));
        Exit(2);
      end;
    end;
    if OutCount > 0 then
    begin
      Writeln(ErrOutput, Format('ERROR: --rebuild refused: %s holds %d indexed file(s) outside %s (e.g. %s).',
                                [ResolvedDb, OutCount, AArgs.Path, string.Join(', ', Outside)]));
      Writeln(ErrOutput, '  --rebuild clears the WHOLE database before the walk, and this walk would re-index only '
                       + 'the target, so those files would be lost. Nothing was changed.');
      Writeln(ErrOutput, Format('  To re-parse only the target:  index %s --db %s --force-reparse', [AArgs.Path, ResolvedDb]));
      Writeln(ErrOutput, '  To rebuild the whole database: name its whole scope -- the root(s) it was built from, '
                       + '`index --all --only <Section> --rebuild`, or `index --project <file.dproj> --rebuild`.');
      Exit(2);
    end;
  end;

  { 2.6 KNOWN26: the protections `index --all` has for a database that several sections share (INDEXTAIL26). }
  var RunPeers: TArray<TPlanSection>:= nil;
  if AArgs.ProjectPath <> '' then RunPeers:= ProjectRunPeers(TargetManifest, ResolvedDb, AArgs.ProjectPath);
  if AArgs.Rebuild and (Length(RunPeers) > 0) and TFile.Exists(ResolvedDb) then
  begin
    Writeln(ErrOutput, Format(RSharedRebuildRefused, [ResolvedDb, SectionNamesText(RunPeers)]));
    Writeln(ErrOutput, RSharedRebuildWhy);
    Writeln(ErrOutput, Format(RSharedRebuildAll, ['', string.Join(',', ManifestSectionsOnDb(TargetManifest, ResolvedDb))]));
    Writeln(ErrOutput, Format(RSharedReparseProject, [AArgs.ProjectPath, ResolvedDb]));
    Exit(2);
  end;

  { #17: another run owns this database. --dry-run writes nothing (an in-memory
    store), so it never takes the lock and runs beside a writer. }
  StartWatchStep('index', 'taking the lock ' + ResolvedDb + '.indexing.lock');
  if (not AArgs.DryRun) and (not AcquireIndexLock(ResolvedDb)) then Exit(2);
  StartWatchStep('index', 'opening the database ' + ResolvedDb);
  Store:= TSQLiteSymbolStore.Create(if AArgs.DryRun then ':memory:' else ResolvedDb);
  StartWatchEnd;
  { Ruling 1: never downgrade. Before Migrate, so a refusal leaves the file
    byte-identical. Exit 2, the code every other refusal in this verb uses. }
  if RefuseIfEngineOlderThanDb(Store, ResolvedDb) then Exit(2);
  { A PROJECT INDEX REFUSES ANOTHER PROJECT'S DATABASE (1.31.2).

    2026-10-16: the IDE plugin paired the active project with the last-OPENED
    project's DB, and every save ran `index --project Micronite2027.dproj --db
    Delphi13MigrationAssistant.sqlite`. This verb took it -- the second DB was
    overwritten with the first project's closure and restamped, the right DB was
    never refreshed, and nothing failed. The DB already said whose it was: the
    project_tag every project-scoped run stamps (D27).

    BEFORE Migrate, so a refusal leaves the file byte-identical. A blank tag (a
    fresh DB, a folder scan, an index older than 1.18.0) carries no claim and
    proceeds.

    --rebuild PROCEEDS, with a NOTE. It is the documented remedy for exactly this
    state -- the multi-project rename's REASON_TAG_MISMATCH tells the operator to
    run it, and it is how the 2026-10-16 DB gets its own closure back -- and it
    cannot mix closures: it clears every row first and restamps. The harm being
    refused is the SILENT incremental overwrite; a rebuild is typed on purpose,
    and no plugin path issues one without resolving the DB from the manifest. }
  begin
    var TagProject: string:= AArgs.ProjectPath;
    if (TagProject = '') and MatchText(ExtractFileExt(AArgs.Path), ['.dpr', '.dproj', '.dpk']) then TagProject:= AArgs.Path;
    if TagProject <> '' then
    begin
      { GetMetaValue answers '' for a DB with no schema_meta yet -- untagged. }
      var StoredTag: string:= Trim(Store.GetMetaValue(PROJECT_TAG_KEY));
      if ProjectTagConflicts(StoredTag, TagProject) and AArgs.Rebuild then
        Writeln(ErrOutput, Format('NOTE: %s was the index of project %s; --rebuild replaces it with %s''s closure.',
          [ResolvedDb, StoredTag, SanitizeProjectTag(TPath.GetFileNameWithoutExtension(TagProject))]))
      else if ProjectTagConflicts(StoredTag, TagProject) then
      begin
        Writeln(ErrOutput, 'ERROR: refusing to index a project into ANOTHER project''s database.');
        Writeln(ErrOutput, '  database: ' + ResolvedDb + ' (project_tag ' + StoredTag + ')');
        Writeln(ErrOutput, '  project : ' + TagProject + ' (would stamp '
                           + SanitizeProjectTag(TPath.GetFileNameWithoutExtension(TagProject)) + ')');
        Writeln(ErrOutput, '');
        Writeln(ErrOutput, 'Indexing it would replace ' + StoredTag + '''s closure with this project''s and');
        Writeln(ErrOutput, 'restamp the database, while this project''s own index stays stale. If this');
        Writeln(ErrOutput, 'database really is this project''s (resolve-dbs below names it), re-run with');
        Writeln(ErrOutput, '--rebuild to replace the other closure wholesale.');
        Writeln(ErrOutput, '');
        Writeln(ErrOutput, 'Find the database that owns this project:');
        Writeln(ErrOutput, '  drag-lint resolve-dbs --project "' + TagProject + '"');
        Exit(2);
      end;
    end;
  end;
  Store.Migrate;
  { DEC-13: a long one-shot run listens for a maintenance stand-down (a dry run touches no disk, so it does not). }
  if not AArgs.DryRun then
  begin
    BatchChannelOpen('index', TArray<string>.Create(ExpandFileName(ResolvedDb)), DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION);
    InstallIndexStandDownGate;
  end;
  { V-C (1.31.5): a DB with no files before this run (created by it, or never
    filled) has nothing stale -- the stamp / scan_type notes below are real
    warnings only on a DB that already holds an index. Read before any rebuild
    clears the files, so a --rebuild of an old DB is not mistaken for new. }
  var DbWasEmpty: Boolean:= Store.CountFiles = 0;
  { v0.42: deep scan emits identifier usage refs. Default deep, except a
    --scan-libraries scan defaults shallow (libraries are queried by call/type,
    and usage-refs would ~double the 1.3 GB library DB). --deep/--shallow wins.
    Set on the concrete parser before it's held as IParser. }
  var DP: TDelphi13Parser:= TDelphi13Parser.Create;
  DP.EmitUsageRefs:= if AArgs.DeepExplicit then AArgs.Deep else not AArgs.ScanLibraries;
  Writeln('Usage refs (deep): ', BoolToStr(DP.EmitUsageRefs, True));
  Parser:= DP;
  // v0.16 Task 13: pass docs config from .drag-lint.json so the indexer
  // applies AllowBlankLineGap and CaptureLooseComments when associating
  // doc regions to symbols.
  { v0.40.5 Tier 1: register the Firebird SQL parser alongside Delphi/DFM. }
  Indexer:= TIndexer.Create(Store, [Parser, TDFMParser.Create, TFirebirdSqlParser.Create, TMarkdownParser.Create, TTextDocParser.Create], AArgs.Docs);
  Indexer.SetWorkers(IndexWorkersSetting); { 1.71 PARWALK }
  Indexer.SetLibraryFiles(IsLibraryDbForProjectRefusal(LibrarySectionDbs(CwdManifest), ResolvedDb)); { 2.14 }
  Indexer.SetDepthCheck(AArgs.DeepExplicit, DP.EmitUsageRefs); { 2.4 IDXFLAGS24: --deep over a shallow parse re-parses }

  // PP-Task-9: enable the in-process directive preprocessor by default so
  // conditional-compilation branches are resolved PER-CONFIG before parsing;
  // --no-preprocess reverts to the prior raw all-branch behaviour. Profile comes
  // from --project (a .dproj -> per-config defines) when given, else the platform
  // built-ins (--platform, else the project's active Platform, else Win32 -- ruling a3).
  // 1.53.1: one file into an already indexed database is parsed with the build the DB's fingerprint
  // names (INBOX-orm3-server-153 item 3, AUTODOC review HIGH-1 / M1 / M2) -- see TOneFilePlan.
  var OneFile: TOneFilePlan:= PlanOneFileIndex(Store, ResolvedDb, AArgs, DbWasEmpty);
  var NoPp: Boolean:= AArgs.NoPreprocess or OneFile.NoPreprocess;
  if OneFile.Applies and (OneFile.Stored <> '') and (Trim(AArgs.TargetCompiler) = '') then
    SetTargetCompilerVersion(OneFile.CompilerVer);
  KeepStoredCompiler(Store.GetMetaValue(INDEXER_FP_KEY), AArgs);
  var IdxBuild: TActiveBuild:= ResolveIndexBuild((if OneFile.Applies then OneFile.BuildDproj else AArgs.ProjectPath),
    (if AArgs.CheckPlatform <> '' then AArgs.CheckPlatform else OneFile.Platform),
    (if AArgs.BuildConfig <> '' then AArgs.BuildConfig else OneFile.Config));
  var ExtraDefines: TArray<string>:= RunDefines(AArgs, CwdManifest, ResolvedDb, Store.GetMetaValue(INDEXER_FP_KEY));
  AddDefines(IdxBuild, ExtraDefines);
  var PpPlatform: string:= IdxBuild.Platform;
  var IdxCfgLimb: string:= IndexCfgLimb(IdxBuild) + DefinesLimb(ExtraDefines);
  var Refusal: string:= OneFileRefusal(OneFile, IndexerFingerprint(Store, not NoPp, PpPlatform, IdxCfgLimb));
  if (Refusal <> '') and not AArgs.ResolveOnly then
  begin
    Writeln(ErrOutput, 'ERROR: index: refusing to index one file into the project index ', ResolvedDb, ': ', Refusal, '.');
    Writeln(ErrOutput, '       Nothing was parsed. Run: drag-lint ', RenewIndexArgs(ResolvedDb));
    Exit(2);
  end;
  Indexer.SetPreprocess(not NoPp, IdxBuild.Profile, IndexProfileDigest(IdxBuild)); { 1.67 COND-EXT: file_build.profile_digest }
  if not NoPp then WriteIndexDefinesLine(IdxBuild);
  { SIZE GUARD ON THE INDEX PATH TOO (INBOX-library-reindex-25x-slower-on-large-db).

    SizeGuardCheck was wired only into the CONSUMER commands (lint / lsp /
    serve), so the one command that actually MAKES a database large never warned
    about it. That is why a 1500 MB guard sat silent while the platform library
    index grew past 2 GB -- the only runs touching it were index runs, and they
    were the ones not checking.

    A 32-bit process is where this bites (the Win32 exe OOMs well before the
    Win64 one does), and SizeGuardCheck already no-ops outside that case, so the
    call is free on a normal Win64 run. Emitted BEFORE the walk, while the
    warning can still change what the operator does. }
  begin
    var IdxGuardMB: Integer:= if AArgs.SizeGuardMBSet then AArgs.SizeGuardMB else CwdManifest.Settings.SizeGuardMB;
    SizeGuardCheck(ResolvedDb, IdxGuardMB, AArgs.Force32);
  end;
  if NoPp then Writeln('Preprocess: OFF  (--no-preprocess: raw all-branch parsing)')
  else Writeln('Preprocess: ON  (per-config directive resolution; platform=', PpPlatform, ')');
  { INBOX 2.3: an engine/platform/preprocess change invalidates the stored parse
    even when every byte on disk is identical. }
  ApplyIndexerFingerprint(Store, Indexer, AArgs.ForceReparse, AArgs.Rebuild, not NoPp, PpPlatform, IdxCfgLimb, AArgs.ResolveOnly);
  var PageRefusal: string;
  var PagesRun: IInterface:= BeginIndexPages(Store, if TDirectory.Exists(AArgs.Path) then AArgs.Path else '', IdxBuild, AArgs.CodePage,  // dl:ok write-only-local@2171 -- scope guard: the pages hold until this routine returns
    AArgs.ResolveOnly or OneFile.Applies, PageRefusal);
  if PageRefusal <> '' then
  begin
    Writeln(ErrOutput, 'ERROR: index: ', PageRefusal);
    Exit(2);
  end;

  { RESOLVER STALENESS -- the sibling question, asked separately because its
    remedy is minutes rather than the ~5 hours a reparse costs.

    THE INCIDENT THIS EXISTS FOR, 2026-08-30: the post-reindex sequence re-ran
    all 31 project sections specifically so they would pick up an enum-candidate
    resolve fix. `resolve: calls` executed in THREE of them. Incremental scope is
    decided by CHANGED FILES, and a changed resolver is not a changed file -- so
    the manual workaround for the missing stamp was defeated by exactly the thing
    the stamp exists to catch, and nothing said so.

    NOT GRANDFATHERED, and the comment here used to say the opposite. "A DB with
    no stored value adopts the current one silently ... protection begins at the
    next resolve" was wrong in its second half: adopting the stamp is what makes
    every subsequent run match, so there is no next resolve to be protected by.
    See the long note on the same clause in the --all section path for the
    measurement that settled it (4,522 -> 28,011 resolved refs on a database
    that was reporting itself freshly resolved). An absent stamp is stale. }
  var ResolverStale: Boolean:= False;
  var PrevResolverFp: string:= Store.GetMetaValue(RESOLVER_FP_KEY);
  var CurResolverFp : string:= ResolverFingerprint(Store);
  if PrevResolverFp <> CurResolverFp then
  begin
    ResolverStale:= True;
    if DbWasEmpty then
      Writeln(Format('New database (resolver %s).', [CurResolverFp]))
    else if PrevResolverFp = '' then
      Writeln(Format('This DB carries no resolver stamp (-> %s): re-deriving every edge.',
                     [CurResolverFp]))
    else
      Writeln(Format('Resolver changed since this DB was resolved (%s -> %s): re-deriving every edge.',
                     [PrevResolverFp, CurResolverFp]));
  end;

  { v0.42: cross-dictionary dedup -- exclude any subtree the caller says is
    already covered by another index (library / active-project DB). }
  for var ExDir in AArgs.ExcludeUnder do
  begin
    Indexer.AddExcludeRoot(ExDir);
    Writeln('Excluding subtree: ', ExDir);
  end;

  { v0.45/v0.46: apply walk filter when any filter flag is present. Start from
    TWalkFilter.Create (SqlOnlyMS=True, MaxFileKB=2048 by default) so the
    safe defaults are preserved; --no-sql-ms clears SqlOnlyMS;
    --max-file-kb N overrides MaxFileKB (0 = unlimited). }
  { PHASE C B5: UseIgnore now defaults True, so this branch is effectively always
    taken. That is a no-op for everything else it sets -- SectionExclude and
    IncludeOnly are empty by default, SqlOnlyMS lands on the same True that
    TWalkFilter.Create already gives it, and MaxFileKB is only touched when the
    caller actually passed --max-file-kb. The condition is left standing rather
    than deleted because it still documents which flags own this filter. }
  if (Length(AArgs.ExcludeGlobs) > 0) or (Length(AArgs.IncludeOnlyGlobs) > 0) or AArgs.UseIgnore or AArgs.NoSqlMS or AArgs.MaxFileKBSet then
  begin
    var WF: TWalkFilter:= TWalkFilter.Create;
    WF.SectionExclude:= AArgs.ExcludeGlobs;
    WF.IncludeOnly   := AArgs.IncludeOnlyGlobs;
    WF.UseIgnoreFiles:= AArgs.UseIgnore;
    WF.SqlOnlyMS:= not AArgs.NoSqlMS;
    if AArgs.MaxFileKBSet then WF.MaxFileKB:= AArgs.MaxFileKB; // 0 = unlimited (caller opted out)
    Indexer.SetWalkFilter(WF);
  end;

  IdxStudio:= Default(TTargetStudio); { read by the summary only when --project resolved it below }
  var IdxSearchPaths: TArray<string>:= nil; { 1.67 COND-SEL: the closure's search path, for the copies' includes }
  var MissingUnits: TArray<string>:= nil; { 2.12: listed units without a file, named after the Done line }
  var LostUnits: TArray<TListedUnit>:= nil; { judged when the library of the run is known }
  // Resolve target folders once (--scan-libraries / --project) or fall back
  // to the explicit path. The watch loop re-walks these on every tick;
  // unchanged files are skipped via mtime+sha256.
  if AArgs.ScanLibraries then
  begin
    if AArgs.ScanLibrariesAll then Writeln('Scope: Delphi Library + Browsing paths (registry, ALL platforms)')
    else Writeln('Scope: Delphi Library + Browsing paths (registry, Win32+Win64)');
    Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      Folders:= Resolver.ResolveLibraryPaths(AArgs.ScanLibrariesAll);
    finally
      Resolver.Free;
    end;
    Writeln(Format('Resolved %d unique library/browsing folders:', [Length(Folders)]));
    PrintScopeListing(Folders, AArgs.DryRun);
  end
  else if (AArgs.ProjectPath <> '') or (OneFile.ScopeProject <> '') then
  begin
    { a one-file run resolves the closure for its CONTEXT only (include search path, used-unit constants) }
    var ScopeProject: string:= if AArgs.ProjectPath <> '' then AArgs.ProjectPath else OneFile.ScopeProject;
    if AArgs.ProjectPath <> '' then Writeln('Project: ', AArgs.ProjectPath);
    { A project's index must hold exactly that project's COMPILE CLOSURE.

      This arm used to resolve the project's search-path FOLDERS
      (TProjectResolver.ResolveProjectOnly) and walk them recursively. That was
      already the second attempt. The first walked TProjectResolver.Resolve,
      whose unconditional registry Library/Browsing tail turned
      `index --project DataCopy.dproj` -- a 12-unit project declaring no search
      paths of its own -- into a 153-folder scan of the whole RAD Studio source
      tree, Raize, Spring4D and OmniThreadLibrary's tests\ and examples\: over
      an hour in, only 3.5% of the indexed files belonged to the project.
      Dropping the library tail fixed the SCALE but not the KIND of the error --
      a folder walk has no notion of membership, so every loose .pas beside the
      .dproj (a unit retired from the project, a scratch copy, a vendored tree
      that only one config compiles) still landed in the project's index and was
      then linted, counted by coverage, and offered to the doc engine as project
      API.

      The manifest's smClosure sections (BuildOneSection, above) have always
      resolved the real thing. Both paths now go through TClosureResolver, so
      `index --project X.dproj` and an `include: ["X.dproj"]` manifest section
      finally agree about what X is. Library units stay out: they live in
      library-Win32.sqlite / library-Win64.sqlite, which a consumer reaches by
      passing a second --db. }
    IdxStudio:= ResolveTargetStudio(ScopeProject);
    Resolver:= IdxStudio.OpenResolver;
    try
      var IdxTail: TArray<string>:= Resolver.ClosureSearchTail(IdxBuild.Platform);
      var Cl: TClosureResolver:= TClosureResolver.Create(Resolver.ClosureLibraryRoots);
      try
        { PP-Task-10: uses-discovery must honour the SAME define profile the
          indexer was handed above, or the closure and the symbol extraction
          disagree about which $IFDEF branch is live -- a unit reachable only
          from an inactive branch would be pulled in and then parsed as though
          it were not compiled, and vice versa. }
        Cl.SetPreprocess(not NoPp, IdxBuild.Profile);
        { Lane INC3: IF names resolve in the used units -- the closure's
          project files are scanned (order-independent), library units come
          from the library DB (--library-db, else the manifest's). }
        var PPSrc: TPPUnitSourceResolver:= nil;
        if not NoPp then
        begin
          var LibArgs: TArgs:= AArgs;
          if OneFile.Applies then LibArgs.CheckPlatform:= IdxBuild.Platform; { the library the project run reads }
          var PPNamedError: string; { the unknown name is refused below }
          var PPNamed: string:= ManifestSectionNamedLibrary(TargetManifest, ResolvedDb, PPNamedError);
          PPSrc:= InstallPPUnitSource(IdxBuild.Profile, nil,
            [if (PPNamed <> '') and (Length(AArgs.LibraryDbs) = 0) then PPNamed else LintLibraryDb(LibArgs)]);
        end;
        { INCR18 CLOSURE CACHE: what the last walk read out of each unit, reused
          while the unit, every include file its scan read and the walk's
          fingerprint are unchanged (TClosureResolver.EnableScanCache). Not on a
          dry run (its store is in memory) and not with --no-preprocess (the
          walk then has no used-unit source to count against). --rebuild walks
          cold and replaces what is stored. DRAGLINT_NO_CLOSURE_CACHE: neither
          read nor written. }
        var UseClosureCache: Boolean:= (PPSrc <> nil) and (not AArgs.DryRun)
          and (GetEnvironmentVariable('DRAGLINT_NO_CLOSURE_CACHE') = '');
        if UseClosureCache then
        begin
          Cl.EnableScanCache(DRAGLINT_VERSION + '|' + DRAGLINT_EXTRACTOR_VERSION,
            GetEnvironmentVariable('DRAGLINT_TEST_CC_STAMP_ONLY') <> '');
          if not AArgs.Rebuild then
          begin
            var StoredFp: string;
            var StoredScans: TArray<TClosureScan>:= ClosureScansOf(Store.LoadClosureCache(StoredFp));
            Cl.SeedScanCache(StoredFp, StoredScans);
          end;
        end;
        var CR: TClosureResult:= ResolveTargetClosure(Cl, ScopeProject, AArgs.ExcludeGlobs, IdxTail);
        { The first pass could not see the project's own units yet; when an IF
          asked for a name it could not answer, resolve once more with them. }
        if PPSrc <> nil then
        begin
          var PPMissed: Boolean:= PPSrc.UnknownAnswers > 0;
          PPSrc.AddUnitFiles(CR.Files, CR.SearchPaths);
          if PPMissed then
          begin
            CR:= ResolveTargetClosure(Cl, ScopeProject, AArgs.ExcludeGlobs, IdxTail);
            PPSrc.AddUnitFiles(CR.Files, CR.SearchPaths);
          end;
        end;
        if UseClosureCache then
        begin
          var FreshScans: TArray<TClosureScan>:= Cl.FreshScans;
          { Best effort: the walk's answer is already in CR. Rows a failed save
            leaves behind are validated like any other before they are used. }
          try
            Store.SaveClosureCache(Cl.ScanFingerprint, ClosureCacheRowsOf(FreshScans));
          except
            on E: Exception do
              Writeln(ErrOutput, Format('NOTE: the closure cache was not stored (%s: %s); the next index walks those units again.',
                [E.ClassName, E.Message]));
          end;
          if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
            Writeln(ErrOutput, Format('CLOSURE CACHE: %d unit scan(s) reused, %d computed (%d not cacheable)',
              [Cl.ScanHits, Length(FreshScans), Cl.ScanUncacheable]));
        end;
        { Lane INC: each .inc is parsed in its includer's define context, with
          include names resolved on the same search path the closure used. }
        Indexer.SetIncludeContext(not NoPp, CR.SearchPaths);
        IdxSearchPaths:= CR.SearchPaths;
        for var W: string in CR.Warnings + CR.OptionNotes do Writeln('  ', W);
        if AArgs.ProjectPath <> '' then
          LostUnits:= LostUnits + MissingListedUnits(CR, Resolver.ReadPlatformLibraryPaths(IdxBuild.Platform));

        if OneFile.Applies then Folders:= [AArgs.Path]
        else
        begin
          { The closure is .pas/.inc only; ExpandProjectScope adds each unit's
            sibling .dfm and the project file(s). See its remarks for why both are
            load-bearing. }
          Folders:= DropExcludedDocs(ExpandProjectScope(AArgs.ProjectPath, CR.Files), AArgs.ExcludeGlobs + ManifestExcludesFor(TargetManifest, ResolvedDb));
          { v151 EXCL (owner OQ4): a project index never drops a closure unit. --exclude-under prunes
            library (folder) walks only; a closure unit under such a root stays and is named here. }
          var KeptUnder: TArray<string>:= PathsUnderExcludeRoots(Folders, AArgs.ExcludeUnder);
          if Length(KeptUnder) > 0 then
          begin
            Writeln(Format('  NOTE: --exclude-under prunes library walks only; a project index keeps every ' +
              'compile-closure unit. Kept %d file(s) under an excluded root:', [Length(KeptUnder)]));
            for var K: string in KeptUnder do Writeln('    ', K);
          end;
          { v151 EXCL (owner OQ4): closure units the project files do not list are members all the same;
            say so now, so they are added (lint --rule unit-not-in-dpr, reconcile-project --apply). }
          if SameText(ExtractFileExt(AArgs.ProjectPath), '.dproj') then
            for var PF: TLintFinding in DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr(
              AArgs.ProjectPath, CR.Files, False, UnitNotInDprLibraryRoots(AArgs.ProjectPath)) do
              Writeln(Format('  unit-not-in-dpr: %s', [PF.Message]));

          { FAIL LOUDLY. A project that resolves to nothing must NOT fall back to
            a folder walk -- that fallback is the defect above returning -- and
            must not quietly write an empty index either. Lint, coverage and the
            doc engine all report a clean bill of health over an empty DB, so a
            silent empty index is the most dangerous artefact this tool can
            produce.

            Guarded on the EXPANDED SCOPE, not on CR.Files. A single-file program
            whose `uses` names only library units has an empty project-local
            closure by construction, and indexing its program file is the correct
            outcome -- the CR.Files test failed OCRPDF.dpr and
            TestCachedUpdates.dproj, both legitimate. ScopeHasIndexableFile
            explains why the test is not simply Length(Folders) = 0. }
          if not ScopeHasIndexableFile(Folders) then
          begin
            Writeln(ErrOutput, Format('ERROR: %s resolves to an EMPTY compile scope -- no ' +
              'DCCReference entries, no resolvable .dpr member units, and no program file on ' +
              'disk. Refusing to write an empty index; a folder walk is NOT a fallback (it ' +
              'indexes files the project does not compile).', [AArgs.ProjectPath]));
            Exit(2);
          end;
        end;
      finally
        Cl.Free;
      end; // try
    finally
      Resolver.Free;
    end; // try

    { NOTE: Folders now holds FILES, not directories. The walk loop below already
      branches on TFile.Exists, but the --prune default at the bottom of the tick
      keys off TDirectory.Exists and therefore no longer self-arms for --project.
      That is fine: a unit that left the CLOSURE has usually not left the disk,
      so prune was never the mechanism for it. Out-of-scope eviction, below,
      is -- and it takes Folders as its in-scope set. }
    if AArgs.ProjectPath <> '' then
    begin
      Writeln(Format('Compile closure: %d file(s):', [Length(Folders)]));
      PrintScopeListing(Folders, AArgs.DryRun);
      if AArgs.DryRun then WriteIndexStudioSummary(IdxStudio, AArgs.AsJson, nil);
    end;
  end
  else Folders:= [AArgs.Path];

  { PROJECT-scoped: `--project` (the compile-closure scan above) or a bare
    .dpr/.dproj/.dpk path. The bare path does NOT reach the closure arm -- it walks
    only that one file (Folders:= [AArgs.Path]) with the platform built-in
    defines -- but it is counted here, so it stamps the scope and the project
    tag as a --project run does. Everything else -- an explicit folder,
    --scan-libraries-* -- is a LIBRARY scan. }
  var IsProjectScopedTarget: Boolean:=
    (AArgs.ProjectPath <> '') or
    MatchText(ExtractFileExt(AArgs.Path), ['.dpr', '.dproj', '.dpk']);
  { 1.69 FWREC-2: the framework fallback (LinkFormFiles) needs the scope BEFORE the scan_type stamp below lands. }
  (Store as TSQLiteSymbolStore).ProjectScoped:= IsProjectScopedTarget;

  { Library-first resolve: say BEFORE the walk whether the platform library is ready; wait or refuse on
    request. A dry run prints the state and never waits or refuses. }
  var IdxDproj: string:= AArgs.ProjectPath;
  if (IdxDproj = '') and MatchText(ExtractFileExt(AArgs.Path), ['.dpr', '.dproj']) then IdxDproj:= AArgs.Path;
  var IdxExplicit: string:= '';
  if Length(AArgs.LibraryDbs) > 0 then IdxExplicit:= AArgs.LibraryDbs[0];
  var IdxNamedError: string;
  var IdxNamedDb: string:= ManifestSectionNamedLibrary(TargetManifest, ResolvedDb, IdxNamedError);
  if (IdxNamedError <> '') and (IdxExplicit = '') then { --library-db names the library itself and wins }
  begin
    Writeln('ERROR: ', IdxNamedError);
    Exit(2);
  end;
  var IdxOptions: TLibraryGateOptions:= LibraryGateOptions((if AArgs.DryRun then 0 else AArgs.WaitLibraryMin),
    AArgs.RequireLibrary and not AArgs.DryRun, True);
  IdxOptions.NamedDb:= IdxNamedDb;
  var IdxGate: TLibraryGate:= EvaluateLibraryGate(ManifestSectionLibraryResolve(TargetManifest, ResolvedDb), IdxExplicit,
    AArgs.CheckPlatform, IdxDproj, ResolvedDb, Store, IdxOptions);
  if IdxGate.Refuse then Exit(2);

  var MissingLibDbs: TArray<string>:= AArgs.LibraryDbs;
  if (MissingLibDbs = nil) and IdxGate.Active then MissingLibDbs:= [IdxGate.LibDb];
  var UnreadableDb: string:= if (IdxNamedDb <> '') and (Length(AArgs.LibraryDbs) = 0) then IdxNamedDb else LintLibraryDb(AArgs);
  AddListedUnitLines(LostUnits, MissingLibDbs, '', MissingUnits,
    function(pName: string): string
    begin
      Result:= UnreadableLibraryUnit(UnreadableDb, pName);
    end);
  if AArgs.DryRun then WriteMissingUnits(MissingUnits);
  if AArgs.DryRun then
  begin
    Writeln('--dry-run: NOT indexing. Re-run without --dry-run to index.');
    Result:= 0;
    Exit;
  end;

  { MODE: --rebuild empties the index of source before the walk, so the run
    starts from nothing. This is the only way rows for a file that has left the
    SCOPE can go away -- --prune only knows about files that have left the DISK.
    --recompile (the default) does nothing here: it names today's behaviour.

    POSITION IS LOAD-BEARING, three times over:
      * AFTER the --dry-run exit. "Show me what you would do" that empties the
        index on the way past is the worst available reading of the flag.
      * AFTER the closure guard above, which exits 2 for a project that resolves
        to nothing. A mistyped --project must not cost the caller the index they
        already had.
      * OUTSIDE the watch loop. A tick that wiped the DB every interval would
        re-parse the whole scope forever and serve an empty index in between.

    A clear that FAILS (read-only or locked DB) stops the run with exit 2 rather
    than indexing into a DB that still holds the old rows -- the caller asked for
    a rebuild and would otherwise get a silent recompile. }
  if AArgs.Rebuild then
  begin
    try
      var Cleared: Integer:= Store.ClearAllFiles;
      Writeln(Format('--rebuild: cleared %d indexed file(s) from the database.', [Cleared]));
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, Format('ERROR: --rebuild could not clear %s: %s: %s',
                                  [ResolvedDb, E.ClassName, E.Message]));
        Exit(2);
      end;
    end;
  end;

  { =====================================================================
    A FOLDER TARGET IS VALID ONLY FOR A LIBRARY DATABASE.

    Owner ruling, 2026-09-02: there are exactly two kinds of index. A LIBRARY
    scans every file under the folders it names. A PROJECT scans only the
    files belonging to a project -- which may span several folders, and which
    deliberately EXCLUDES loose .pas files parked in those folders.

    `index <dir> --db <projectDb>` violated that. It took the directory as the
    whole scope and added every .pas beneath it; then out-of-scope eviction set
    the in-scope set from the walk it had just done, so the widened set became
    the database's own definition of itself. Silent, and sticky until somebody
    happened to run a section rebuild.

    Measured twice on 2026-09-02, both from agents following the documented
    post-build recipe: DataCopy 39 -> 72 files (lint-all 393 -> 1123 findings
    over 38 -> 70 files), and this repository's own self-index 198 -> 200.

    HOW THE DATABASE KNOWS WHAT IT IS, in order:

      1. SCAN_TYPE_KEY, written at the end of every completed run. A database
         indexed by this build or later says what it is, in its own words.
      2. No key -> PROCEED, with a NOTE naming the risk. It is NOT refused.

    WHY THERE IS NO PATH HEURISTIC HERE, and there was one for about an hour.

    The first version also treated a `_D-RAG` parent as proof of a project
    database, on the strength of the documented layout
    <project folder>\_D-RAG\<project>.sqlite. That is wrong, and the battery
    said so immediately: NINE existing runners deliberately index a FOLDER into
    a `_D-RAG`-located database, because that path is what the config anchor
    walk keys off. `_D-RAG` says where a project database LIVES. It does not say
    how the database was BUILT, and a folder scan may legitimately write there.

    The mistake is worth naming because it is the mirror of the one the comment
    originally cited: reading an ABSENT stamp as a positive claim. "Missing is
    not fresh" cuts both ways -- absence is not evidence of "library", and it is
    not evidence of "project" either. Only the stamp is evidence.

    THE COST, stated plainly: a project database written before this key existed
    is unprotected until something re-indexes it project-scoped, which
    `index --all --only <Section>` or `index --project` does routinely. The NOTE
    is what covers the gap in the meantime.
    ===================================================================== }
  { A DIRECTORY target only. A single FILE target is not the same operation and
    must keep working: `index <file.pas> --db <projectDb>` refreshes ONE member
    of a project, which is the ordinary incremental move after editing a unit,
    and it cannot widen a scope the way a folder walk does -- IndexFolder walks
    and adopts, IndexFile touches one row.

    Refusing file targets was a real over-reach, and the guard did not catch it
    because it only ever exercised folders. The battery did:
    run_index_rebuild_recompile POLLUTES a project DB with one out-of-root FILE
    on purpose, to prove --rebuild evicts it again, and the refusal blocked the
    setup rather than the defect. The owner's ruling names `index <dir>`. }
  { --resolve-only IS EXEMPT, and the exemption is structural rather than a
    convenience. It skips the walk entirely (see the gate further down) and
    re-derives edges from parses the index ALREADY holds, so it cannot add a
    loose file and cannot adopt a widened set as the scope. The harm this
    refusal exists to prevent is absent by construction.

    It was refused until now -- measured, exit 2 -- and that was the worst
    possible case to refuse: `index <dir> --db <db> --resolve-only` is what the
    resolver-staleness note prints, so the advice failed exactly when the
    operator needed it. }
  if (not IsProjectScopedTarget) and (not AArgs.ResolveOnly)
     and TDirectory.Exists(AArgs.Path) then
  begin
    var DbScanType: string:= '';
    try DbScanType:= Store.GetMetaValue(SCAN_TYPE_KEY); except DbScanType:= ''; end;  // dl:ok bare-except@eea9 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file

    if SameText(DbScanType, SCAN_TYPE_PROJECT) then
    begin
      WriteFolderIntoProjectRefusal(ResolvedDb, AArgs.Path);
      Exit(2);
    end;

    if (DbScanType = '') and (not DbWasEmpty) then
      Writeln(ErrOutput, 'NOTE: this database records no scan_type (it predates the stamp), so a '
                       + 'folder scan cannot be refused on evidence. If it is a PROJECT index, stop '
                       + 'and re-run as `index --project <file.dproj|.dpr|.dpk> --db <db>` or '
                       + '`index --all --only <Section>` -- a folder walk would add every loose .pas '
                       + 'beneath the folder and then adopt that widened set as the scope.');
  end;

  var Interval:= AArgs.Interval;
  if AArgs.Watch and (Interval <= 0) then Interval:= 5;
  var AnyFileFailed: Boolean:= False;

  while True do
  begin
    { 1.39.1: --watch holds the one-writer lock only DURING a tick (it held it for its whole
      lifetime, so every other `index` of the database exited 2 until the watch ended).
      A tick whose lock another run holds is skipped, not failed: the next one catches up. }
    if AArgs.Watch and (not AArgs.DryRun) and not AcquireIndexLock(ResolvedDb, {AQuiet=}True) then
    begin
      Writeln(Format('[%s] tick skipped: another index run is writing %s; next try in %ds', [FormatDateTime('hh:nn:ss', NowLocal), ResolvedDb, Interval]));
      if WatchIdle(Interval) then Break;
      Continue;
    end;
    StartTime:= TStopwatch.StartNew;
    { Indexer.ParsedFiles is CUMULATIVE over the indexer's life, and --watch keeps
      one indexer: measured against 0, every idle tick after the first "parsed"
      files and ran the whole-database calls pass (run_watch_scope_reset W4). }
    var ParsedBeforeTick: Integer:= Indexer.ParsedFiles;
    var SkippedBeforeTick: Integer:= Indexer.SkippedUpToDate;  // cumulative like ParsedFiles; the Done line reports this tick's delta
    var FailedBeforeTick: Integer:= Indexer.FailedFiles;       // F1: same delta rule as SkippedBeforeTick
    var DepthBeforeTick: Integer:= Indexer.DepthReparsed;      // 2.4 IDXFLAGS24: same delta rule
    var OversizeBeforeTick: Integer:= Length(Indexer.OversizeSkipped); // GH #26: same delta rule
    var ParseErrBeforeTick: Integer:= Indexer.ParseErrorFiles; // v1511 D02: same delta rule
    var NonUnitBeforeTick: Integer:= Indexer.SkippedNonUnitFiles; // 2.5 LIBNONUNIT25: same delta rule
    var LeftOutBeforeTick: TLeftOutCounts:= Indexer.LeftOut;     // 2.14: same delta rule
    if AArgs.Watch then Writeln(Format('[%s] Indexing tick (interval=%ds)...', [FormatDateTime('hh:nn:ss', NowLocal), Interval]))
    else if not AArgs.ResolveOnly then Writeln('Indexing...');
    { --resolve-only: re-derive the edges from parses the index ALREADY holds,
      without walking a single file.

      The cheap remedy for a resolver_fingerprint mismatch. A resolve change
      costs minutes to redo; the ~5 hours a re-parse costs buys nothing, because
      not one stored parse became wrong -- only the edges derived from them did.
      The walk is skipped rather than made a no-op so the intent is legible in
      the output, and so a corpus whose files ARE newer is not silently
      re-parsed by a flag that promised not to.

      It is deliberately NOT a synonym for a normal run: `index <dir>` on an
      unchanged corpus already skips every file (0.05s for 22) and then
      resolves, so this exists for the case where you want the edges rebuilt and
      explicitly do NOT want the walk -- a huge library index, or a corpus
      mid-edit whose partial saves you do not want indexed yet. }
    BeginTargetRunMark(Store, Indexer, AArgs, ResolvedDb);
    if AArgs.ResolveOnly then
      Writeln('Resolve-only: skipping the walk; re-deriving edges from the stored parses.')
    else
    begin
      { PR #10: one outer transaction around the walk -- see FILE BATCH in
        DRagLint.Storage.SQLite. Closed before prune, the first writer after it. }
      if IsProjectScopedTarget then ExpectIndexRunFiles(Length(Folders));
      Store.BeginFileBatch;
      try
        for F in Folders do
        begin
          if not TFile.Exists(F) then ExpectIndexRunFolder(F = Folders[High(Folders)]);
          if TFile.Exists(F) then Indexer.IndexFile(F)
          else Indexer.IndexFolder(F, True);
        end;
        Indexer.Drain; { 1.71 PARWALK }
      finally
        Store.EndFileBatch;
      end; // try
      RereadEdited(Store, Indexer, '');
    end;
    { 1.67 COND-SEL (SPEC-COND-INDEX 2.3): after the project walk, so the project's
      own uses rows are current; before prune / eviction, so the copies join the
      in-scope set (CondScope) and a deselected copy is evicted with the others. A
      WRITER of this function: its parse counts in ParsedFiles, its evictions in
      SweptRows below. Not for one file, --resolve-only or a folder walk. }
    var CondRun: TCondSelectRun:= Default(TCondSelectRun);
    if (AArgs.ProjectPath <> '') and (not OneFile.Applies) and (not AArgs.ResolveOnly) then
    begin
      var CondIn: TCondSelectInputs:= Default(TCondSelectInputs);
      CondIn.Setting    := TargetManifest.Settings.ConditionalCopies;
      CondIn.LibraryResolve:= (Length(AArgs.LibraryDbs) > 0) or ManifestSectionLibraryResolve(TargetManifest, ResolvedDb); { OD-4 }
      if (IdxNamedDb <> '') and (Length(AArgs.LibraryDbs) = 0) then CondIn.LibraryDbs:= [IdxNamedDb]
      else CondIn.LibraryDbs:= CondSelectLibraryDbs(AArgs, IdxBuild.Platform);
      CondIn.Build      := IdxBuild;
      CondIn.SearchPaths:= IdxSearchPaths;
      CondIn.Scope      := Folders;
      CondIn.DryEvict   := AArgs.NoPrune;
      for var Peer: TPlanSection in RunPeers do
        if Peer.Mode = smClosure then CondIn.KeepOthers:= True; { 2.6 KNOWN26: its copies are in the same project_copies table }
      { 1.70 LIBSPEED: a NEW index bound against named libraries may take the copies' finished rows from a seed }
      if DbWasEmpty and not AArgs.Watch and not AArgs.ForceReparse and not AArgs.Rebuild then
      begin
        CondIn.SeedKeyBase  := CondSeedKeyBase(AArgs, IndexerFingerprint(Store, not NoPp, PpPlatform, IdxCfgLimb) + '|' + CurResolverFp,
                                               IndexProfileDigest(IdxBuild));
        CondIn.SeedLibraries:= AArgs.LibraryDbs;
      end;
      CondRun:= RunCondSelectStage(Store, Indexer, CondIn);
      for var CondLine: string in CondRun.Lines do Writeln(CondLine);
    end;
    var CondScope: TArray<string>:= Folders + CondRun.CopyPaths;
    { 2.1 IDXDIFF2: --resolve-only runs no copy stage (CopyPaths is empty), but the stored copies
      are meant to be in the index: they are in scope, not "outside the closure". }
    if (AArgs.ProjectPath <> '') and AArgs.ResolveOnly then
      for var StoredCopy: TProjectCopyRow in Store.GetProjectCopies do
        CondScope:= CondScope + [StoredCopy.Path];
    { --prune: drop rows for source that has been deleted, moved or renamed since
      the last run. The incremental walk adds and refreshes but has no notion of
      a file that went away, so without this the linter goes on reporting against
      paths that do not exist (measured: ~249 of 674 findings on a project after
      the user moved 10 retired units into a Backup folder).

      Runs BEFORE the resolve passes below, so unit_uses.target_file_id and the
      ancestry/helper/call edges are recomputed against the surviving set rather
      than left pointing at rows that just vanished. Scoped to the folders THIS
      run walked -- `index <subdir>` must never purge the rest of the DB. }
    { Pruning is now the DEFAULT for a walk of whole FOLDERS, opt-out via
      --no-prune. It shipped opt-in and nothing ever passed it -- least of all
      the IDE reindex -- so ghost rows kept outliving their files and every
      reference-derived artefact (facts blocks, unused-public-symbol,
      find-callers) was quietly computed against source that is not there.
      A flag nobody passes is not a fix.

      Still skipped when the walk targets a single FILE (`index <file.pas>`):
      the roots are then that one file, so there is nothing to sweep, and
      "delete everything under this root that is missing" is not a sentence that
      makes sense for one path the caller just named. Deletion is still bounded
      to the walked roots either way. }
    { --no-prune MAKES THE SWEEP DRY, it no longer skips it: the same predicate
      over the same rows still runs, the result is still reported -- as "would
      remove" -- and nothing is deleted. A flag that deleted nothing and said
      nothing left the caller with no way to see what the sweep is about to
      take, which is the whole reason to reach for it before a big run. }
    var WalksAFolder: Boolean:= False;
    for F in Folders do
      if TDirectory.Exists(F) then
      begin
        WalksAFolder:= True;
        Break;
      end;
    var DrySweep : Boolean:= AArgs.NoPrune                ;
    var WantPrune: Boolean:= AArgs.Prune or WalksAFolder  ;
    { Rows either sweep reported. Feeds the resolve-pass guard below, which is
      why a DRY sweep is counted too: over-counting costs a redundant pass,
      under-counting serves stale edges. }
    var SweptRows: Integer:= Length(CondRun.Evicted); { 1.67 COND-SEL: an evicted copy moved the corpus too }
    if WantPrune then
    begin
      var Pruned: TArray<string>:= Store.PruneMissingFiles(Folders, DrySweep);
      Inc(SweptRows, Length(Pruned));
      if Length(Pruned) = 0 then
      begin
        { Only the real sweep says "nothing to do": a --no-prune run that found
          nothing has nothing to preview, and a line per run is a line nobody
          reads. }
        if not DrySweep then Writeln('--prune: no vanished files to remove.');
      end
      else
      begin
        if DrySweep then
          Writeln(Format('--prune: WOULD REMOVE %d file(s) no longer on disk (suppressed by --no-prune):', [Length(Pruned)]))
        else
          Writeln(Format('--prune: removed %d file(s) no longer on disk:', [Length(Pruned)]));
        PrintSweepSample(Pruned, '  ');
      end;
    end;

    { OUT-OF-SCOPE EVICTION -- the other half of --prune, and the half nothing
      did before. Prune deletes rows for source that left the DISK; this deletes
      rows for source that still exists and left the SCOPE: a unit dropped from
      the .dproj, an archive copy under a folder .gitignore covers, a tree a
      newly added --exclude now matches. Measured on YADF: 5 `.private\` copies
      and 104 files from a sibling repo survived every reindex, and one stale
      archived copy of a single unit accounted for 157 of 321 apparently
      unresolved call refs.

      Runs BEFORE the resolve passes, next to prune and for the same reason.

      THE IN-SCOPE SET DEPENDS ON THE SCAN TYPE:
        * PROJECT -- Folders IS the expanded compile closure (files, not
          folders), and the roots are the directories those files live in.
        * FOLDER/LIBRARY -- the walk answers, via Indexer.VisitedFiles: "in
          scope" here means whatever survived the excludes, the include-only
          list and the ignore files, and recomputing that outside the walk would
          be a second copy of all of them.

      Bounded to the roots THIS run walked, exactly like prune, so indexing one
      project can never purge another's rows from a shared DB. Reported only
      when something WAS evicted: a run over a corpus that is already correct has
      nothing to announce, and `index --all` would otherwise print a line per
      section saying so.

      --no-prune SUPPRESSES THIS TOO. Out of scope is a strictly wider predicate
      than gone from disk -- a file the walk cannot find is not in VisitedFiles
      either -- so an eviction that ignored the flag would delete the very rows
      --no-prune exists to protect, and the flag would silently stop working.
      One opt-out for every row-deleting sweep is also the only version of this
      a caller can remember. Suppresses the DELETE, not the LOOK: like prune
      above, the sweep is computed and reported as "would remove". }
    begin
      var EvictRoots: TArray<string>;
      var InScope   : TArray<string>;
      if AArgs.ProjectPath <> '' then
      begin
        InScope   := CondScope; { the closure + this run's copies (1.67 COND-SEL) }
        EvictRoots:= ProjectScopeRoots(AArgs.ProjectPath, Folders);
      end
      else
      begin
        InScope   := Indexer.VisitedFiles;
        EvictRoots:= Folders;
        { 2.4 IDXFLAGS24 (DEEPLIB24 finding 2): --exclude-under means "do not walk this tree", the tree
          an earlier run or another section indexed (v0.42). Not walking it must not delete it: a
          library walk with --exclude-under <rtl\win> evicted every rtl\win row. The rows under such a
          root stay in scope; an --exclude glob still evicts what it now matches. }
        if Length(AArgs.ExcludeUnder) > 0 then
        begin
          var KeptUnder: TArray<string>:=
            PathsUnderExcludeRoots(Store.EvictOutOfScopeFiles(EvictRoots, InScope, True), AArgs.ExcludeUnder);
          if Length(KeptUnder) > 0 then
          begin
            InScope:= InScope + KeptUnder;
            Writeln(Format('scope: kept %d indexed file(s) under an --exclude-under root (not walked, not evicted).', [Length(KeptUnder)]));
          end;
        end;
      end;
      { 2.6 KNOWN26: what the other sections on this database cover is in scope too. Their files are listed only when
        a dry sweep finds something to evict, so an unchanged run (and every --watch tick) costs one query. }
      var PeersKnown: Boolean:= True;
      if (Length(RunPeers) > 0) and (Length(Store.EvictOutOfScopeFiles(EvictRoots, InScope, True)) > 0) then
        PeersKnown:= AddPeerFiles(RunPeers, Store, Parser, AArgs.Docs, AArgs.BuildConfig, InScope);
      var Evicted: TArray<string>:= if PeersKnown then Store.EvictOutOfScopeFiles(EvictRoots, InScope, DrySweep) else nil;
      Inc(SweptRows, Length(Evicted));
      if Length(Evicted) > 0 then
      begin
        if DrySweep then
          Writeln(Format('scope: WOULD REMOVE %d indexed file(s) that are no longer in scope (suppressed by --no-prune):', [Length(Evicted)]))
        else
          Writeln(Format('scope: evicted %d indexed file(s) that are no longer in scope:', [Length(Evicted)]));
        PrintSweepSample(Evicted, '  ');
      end;
    end;
    { OUT-OF-CLOSURE ROWS: REPORT THEM, because eviction deliberately will not.

      EvictOutOfScopeFiles above is bounded to ProjectScopeRoots -- the
      directories of the closure files plus the project dir -- and its own
      remark says why on purpose: "another project's units, indexed into the
      same .sqlite from a directory this scope never mentions, lie outside every
      root and are never considered". That protection predates the
      one-DB-per-project ruling and is still the right default, because a
      shared DB must not have another project's rows silently deleted.

      The consequence is that such rows are IMMORTAL and INVISIBLE. `index
      --project` walks the compile closure so it never refreshes them; eviction
      never removes them; and the freshness sweep still COUNTS them, so the
      linter prints "N file(s) changed" for ever and the remedy it advises does
      nothing. That is the reported symptom, and on this repo's own self-index
      it is 81 of 199 rows (54 src\delphi-plugin, 19 src\tools, 8 src\config --
      three other projects' units, none of them in the CLI's closure).

      So: SAY SO, and do not delete. Deleting reverses a documented protection
      and changes the lint-all denominator, which is an owner's call, not this
      function's. The count is also stamped into the DB so the freshness note
      can be honest about what --project is able to fix.

      The folder-into-project REFUSAL now stops new widening, so these rows are
      legacy. Reported only when there are some: a correct DB says nothing. }
    if AArgs.ProjectPath <> '' then
    begin
      var ClosureSet: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var CF in CondScope do { a copy is in this project's scope (1.67 COND-SEL) }
          ClosureSet.AddOrSetValue(LowerCase(CF), True);
        var Outside: TArray<string>:= nil;
        for var Stamp in Store.GetAllFileStamps do
          if not ClosureSet.ContainsKey(LowerCase(Stamp.Path)) then
            Outside:= Outside + [Stamp.Path];
        Store.SetMetaValue(OUT_OF_CLOSURE_KEY, IntToStr(Length(Outside)));
        if (Length(Outside) > 0) and (Length(RunPeers) > 0) then
          Writeln(Format(RSharedOutsideClosure, [Length(Outside), SectionNamesText(RunPeers)]))
        else if Length(Outside) > 0 then
        begin
          Writeln(Format('scope: %d indexed file(s) are outside this project''s compile closure ' +
            '(NOT evicted -- they lie outside every eviction root; pass --rebuild to drop them):',
            [Length(Outside)]));
          PrintSweepSample(Outside, '  ');
        end;
      finally
        ClosureSet.Free;
      end;
    end;


    { v0.40.4: post-pass resolves target_file_id for every unit_uses row.
      Done here (not inside the per-file transaction) because resolution
      needs to see every file the indexer has just written.

      GUARDED, v0.86: all four passes scan the WHOLE database however few files
      this run touched, and each is a pure function of the stored corpus -- so on
      a corpus this run did not change they rewrite byte-identical rows. On a
      multi-gigabyte index that is minutes per pass of silent scanning for
      nothing, which is precisely the pathology that was mistaken for a livelock
      (docs/INBOX-indexer-livelock-when-two-platforms-run-concurrently.md):
      `--recompile` skipped every up-to-date file without printing a word and
      went straight into four full-corpus resolutions.

      THE PRECONDITION IS THE COMPLETE LIST OF THIS FUNCTION'S WRITERS, not a
      guess: DoIndex mutates the store in exactly four places -- ClearAllFiles
      (--rebuild), the Indexer.IndexFile/IndexFolder walk, PruneMissingFiles and
      EvictOutOfScopeFiles -- and every one of them is represented below. Add a
      writer above this line and it must be added here too, or the passes will be
      skipped over its rows.

      EVERY TERM ERRS TOWARD RUNNING. ParsedFiles counts files that got past the
      up-to-date skip, before the parse rather than after the commit; SweptRows
      counts a DRY sweep's would-remove rows as though they had been removed. A
      redundant pass costs time; a skipped one serves stale ancestry and call
      edges, which is silent and much worse.

      A CHANGED LIBRARY FORCES THE PASS. ResolveCallTargets consults the library
      databases, and those are outside everything counted here -- a library
      reindexed since this project was last resolved changes the answer with no
      local file having changed. So a named library is opened first and asked
      whether it is the one, in the state, the stored edges were bound against
      (TSQLiteSymbolStore.BoundAgainst); a --library-db that fails to open is
      not, and the pass runs.

      ONLY THE CALL-TARGET PASS IS GUARDED, and the asymmetry is deliberate.
      These passes are not merely an incremental update -- they RECOMPUTE, which
      is what lets a plain re-index REPAIR a value that went wrong behind the
      indexer's back (see ResolveUnitUseTargets' header: filling only NULL rows
      would have left 122 measured wrong dotted targets in place forever, and
      tests/autotest/run_unit_uses_targets.ps1 pins exactly that by poisoning the
      column with raw SQL and re-running `index`). Skipping them on an unchanged
      corpus would quietly retire that repair. On the largest index in use --
      2.09 GB, 7,412 files, 2.24M symbols -- the three of them together cost
      about 21 s (1.9 + 8.0 + 11.6), so keeping them unconditional is nearly
      free. The fourth cost 2,252 s on that same index, which is the whole
      reason any of this exists, and it is the only one worth a guard.

      THE RESIDUAL, stated rather than hidden: on a run that wrote nothing, an
      out-of-band change that ResolveUnitUseTargets then REPAIRS could in
      principle leave a call edge that was derived from the broken uses graph.
      `--force-reparse` re-runs everything, and DRAGLINT_NO_SCOPED_RESOLVE=1
      forces the full-corpus call pass; both are one flag away. }
    { 2.2 LSPS7P: every lsp edge goes BEFORE the DL stages, so they derive from DL edges alone (DRagLint.Index.LspEdges). }
    DropLspEdges((Store as TSQLiteSymbolStore).GetConnection);
    IndexRunFilesDone(Store);
    RunLinkStages('', Store, Indexer); { B-24: the one stage list }
    { A MISSING EDGE SET ALSO FORCES THE PASS. Every other term here asks "did
      anything change?", and the skip message's premise -- no file changed, so
      every call edge already holds -- is only true if the edges were there in
      the first place. A pre-D5 index, one whose call_edges the schema migration
      above just recreated, or one an interrupted pass emptied has nothing on
      disk to change, so it would skip the rebuild on THIS run and on every run
      after it, leaving `find-callers --resolved` silently answering nothing.
      CallEdgesNeedRebuild is two LIMIT 1 probes and is False on a healthy
      index, so the guard this sits inside keeps its 2,252s-to-17s saving. }
    { ResolverStale joins the other terms rather than replacing any of them: it
      is the one that fires when NOTHING on disk changed but the code that
      derives edges did. Without it the skip message below -- "no file changed,
      so every call edge already holds" -- is false in exactly the case nobody
      can see. }
    { See the manifest path for why a stale resolver DROPS the edges rather than
      re-deriving in place: otherwise the pass scopes itself to changed files and
      leaves the rest of the database on the old resolver. }
    { --resolve-only joins ResolverStale here for the same reason it joins the
      clear above: with the walk skipped ParsedFiles is 0, so without this the
      flag would announce a re-derive and then skip it -- the one outcome worse
      than not having the flag. }
    { 1.41 IDX-HALFREAD: deferred into the calls pass's transaction (ResolveCallsClearingFirst). }
    { 1.67 COND-SEL (COND-ORACLE request): a changed copy set moves edges of unchanged files too -- re-derive all. }
    var ClearEdgesInPass: Boolean:= ResolverStale or AArgs.ResolveOnly or CondRun.SetChanged;
    { A sweep writes no file, so the gate's mark did not fire; same reason (InstallIndexStandDownGate). }
    if SweptRows > 0 then Store.SetMetaValue(RESOLVER_FP_KEY, '');
    var CorpusMoved: Boolean:= (Indexer.ParsedFiles > ParsedBeforeTick) or AArgs.Rebuild or (SweptRows > 0) or CondRun.SetChanged;
    { Library-first resolve: an explicit --library-db names the store itself and clears any marker. }
    var LibRun: TLibraryRun:= PlanLibraryResolve(Store,
      (Length(AArgs.LibraryDbs) = 0) and ManifestSectionLibraryResolve(TargetManifest, ResolvedDb), AArgs.CheckPlatform, ResolvedDb,
      AArgs.ProjectPath, AArgs.TargetCompiler, IdxNamedDb);
    { 2.11: `--library-db none` names no library, so there is nothing outside this index that could have changed }
    var RanCalls: Boolean:= CorpusMoved or LibRun.Decision.RunPass or Store.CallEdgesNeedRebuild or ResolverStale or AArgs.ResolveOnly;
    var RunLibs: TArray<ISymbolStore>:= nil;
    { 2.12: a named library asks for the pass only when it is not the one, in the state, the edges were bound against.
      A library that does not open is no such library: the pass runs. }
    if NamesLibrary(AArgs.LibraryDbs) then
    begin
      RunLibs := OpenLibraryStores(AArgs);
      RanCalls:= RanCalls or not (Store as TSQLiteSymbolStore).BoundAgainst(RunLibs);
    end;
    if RanCalls then
    begin
      { item 4: --library-db wins; else the section's "libraryResolve" opt-in (LibRun.Wanted: no --library-db,
        the key on, the library is not this DB), opened only when READY; else no extra store. }
      var IdxResolveGate: TLibraryGate;
      if Length(RunLibs) = 0 then
        RunLibs:= ManifestLibraryStores(LibRun.Wanted, AArgs.CheckPlatform, IdxDproj, ResolvedDb, Store, IdxResolveGate, IdxNamedDb);
      { v1511 F3: a DB resolved against a library before (external_stores meta) re-resolved
        with none -- typically a copy outside the manifest. 1.52 EXTR: the library bindings of the last
        library run are KEPT (not refreshed); say so. }
      if (Length(RunLibs) = 0) and (Store.GetMetaValue('external_stores') <> '') then
        Writeln(ErrOutput, 'WARNING: index: no library store attached: library bindings are kept from the last library run, not refreshed; pass --library-db <library.sqlite>.');
      { 1.70 LIBSPEED: adopted copies keep their bindings; the pass is scoped to the project's own files }
      if CondRun.Seed.Adopted and (Length(RunLibs) > 0) then ClearEdgesInPass:= False;
      Stage('', 'calls', procedure begin ResolveCallsClearingFirst(Store, ClearEdgesInPass, RunLibs); end); { v14 (D5) + v21 cross-DB }
      TestGate('dispatch'); { TEST SEAM (v312speed): a run that is ended between the two stages }
      Stage('', 'dispatch', procedure begin Store.ResolveDispatch(RunLibs); end); { 2026-10-26: libraries only recognise a library `class of` param type }
    end
    else if Length(RunLibs) > 0 then
      Writeln('stage: calls -- skipped, no file changed and the library is the one the call edges were bound against.')
    else
      Writeln('stage: calls -- skipped, no file changed, so every call edge already holds.');
    FinishLibraryResolve(Store, LibRun, RanCalls, Length(RunLibs) > 0, '', ResolvedDb);
    { Purity v2: a VERDICT is derived from the edges, so it runs whenever they
      were re-derived -- and ALSO when a per-file reindex recreated symbol_facts
      rows with NULL verdicts while the calls pass was skipped (PurityNeedsRun).
      Before CommitIndexerFingerprint on purpose: an interrupted purity pass must
      leave the stamp absent so the next run repeats it. }
    if RanCalls or Store.PurityNeedsRun then
      Stage('', 'purity', procedure begin RunPurityStage(Store); end)
    else
      Writeln('stage: purity -- skipped, calls did not run and every routine already carries a verdict.');
    { xj-5: concept-search table; incremental, backfills from existing rows (no re-parse). }
    Stage('', 'search', procedure begin Store.BuildSymbolSearch; end);
    RunLspEdgeStage('', Store, ResolvedDb); { 2.2 LSPS7P: LAST, after every DL-derived stage }
    { Walk + resolve both finished -- see CommitIndexerFingerprint for why the
      stamp waits until here rather than happening before the walk. }
    if AArgs.ResolveOnly then CommitAfterResolveOnly(Store, not NoPp, PpPlatform, IdxCfgLimb)
    else if OneFile.Applies then FinishOneFileRun(Store, not NoPp, PpPlatform, IdxCfgLimb)
    { 2.6 KNOWN26: one project cannot say that a rebuild of a SHARED database is over. A --rebuild that reaches this
      point created the database, so there it can. }
    else CommitIndexerFingerprint(Store, not NoPp, PpPlatform, IdxCfgLimb, (Length(RunPeers) > 0) and not AArgs.Rebuild);
    if (Length(RunPeers) > 0) and (Store.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) <> '') then
      Writeln(ErrOutput, Format(RSharedMarkStays, [ResolvedDb, string.Join(',', ManifestSectionsOnDb(TargetManifest, ResolvedDb))]));
    FinishIndexRunMark(Store);
    { --watch: ResolverStale was read ONCE, before the loop. This tick derived
      the edges with the current resolver and stamped it, so a later tick must
      not clear every edge again (it did, on every tick of a new or restamped DB,
      and no tick could scope -- run_watch_scope_reset W2). }
    ResolverStale:= False;
    { Rides the same completed-run guarantee as the fingerprints above: a
      database that says "project" was walked as a project, all the way through.
      This is what lets the next `index <dir> --db` refuse instead of guessing
      from the folder layout.

      --resolve-only MUST NOT WRITE IT. It walks nothing, so it establishes no
      scope and has nothing to claim. Writing it here anyway would take the
      target's shape -- a FOLDER, since that is the form the resolver-staleness
      note advises -- and restamp a project database as `library`, destroying
      the one piece of evidence the refusal runs on. The next folder scan would
      then be permitted and the database would inflate exactly as before.

      This was live for the length of one build: exempting --resolve-only from
      the refusal (above) opened the path, and the guard's own project-staleness
      assertion failed because the DB it had just resolve-only'd no longer said
      `project`. A silent downgrade of a safety stamp, caught only because the
      assertion that noticed was about something else. }
    { A SINGLE FILE TARGET IS THE SAME HAZARD, and it is the likelier one.

      `index <member.pas> --db <projectDb>` is the ordinary incremental move
      after editing a unit -- endorsed a few hundred lines up, and deliberately
      exempted from the refusal because it cannot widen a scope. But it is not
      project-scoped either, so it fell to the `library` arm and restamped a
      project database as a library one. The next folder scan would then be
      permitted, which is precisely the corruption the stamp exists to prevent.

      A stamp is a claim about SCOPE, so only a run that established one may
      write it: a project target, or a folder walk. Anything narrower -- one
      file, or a resolve-only pass -- leaves the existing claim alone. }
    if (not AArgs.ResolveOnly) and IsProjectScopedTarget then
      Store.SetMetaValue(SCAN_TYPE_KEY, SCAN_TYPE_PROJECT)
    else if (not AArgs.ResolveOnly) and TDirectory.Exists(AArgs.Path) then
      Store.SetMetaValue(SCAN_TYPE_KEY, SCAN_TYPE_LIBRARY);
    { D27: a project scan also records WHICH project, the tag its doc facts
      carry -- same guard as the scope stamp above (a scope-establishing run). }
    if (not AArgs.ResolveOnly) and IsProjectScopedTarget then
    begin
      var Typed: TIndexBuildOptions:= Default(TIndexBuildOptions); { what a renewal has to repeat }
      Typed.ProjectExt    := ExtractFileExt(if AArgs.ProjectPath <> '' then AArgs.ProjectPath else AArgs.Path);
      Typed.Platform      := AArgs.CheckPlatform;
      Typed.Config        := AArgs.BuildConfig;
      Typed.TargetCompiler:= Trim(AArgs.TargetCompiler);
      Typed.NoPreprocess  := AArgs.NoPreprocess;
      Store.SetMetaValue(INDEX_BUILD_META_KEY, Typed.AsMark);
    end;
    if (not AArgs.ResolveOnly) and IsProjectScopedTarget then
      Store.SetMetaValue(PROJECT_TAG_KEY, SanitizeProjectTag(TPath.GetFileNameWithoutExtension(
        if AArgs.ProjectPath <> '' then AArgs.ProjectPath else AArgs.Path)))
    { A folder walk establishes a scope that names no project: clear a stale
      tag, as the manifest path does for a multi-root section (TH-3). }
    else if (not AArgs.ResolveOnly) and TDirectory.Exists(AArgs.Path) then
      Store.SetMetaValue(PROJECT_TAG_KEY, '');
    { Item 1a: UNCONDITIONAL, unlike the stamp above. The stamp is a claim about
      SCOPE and only a run that established one may write it; a checkpoint
      claims nothing, it just makes whatever this run DID write durable in the
      main file. So --resolve-only and single-file runs check point too -- they
      wrote fingerprints and edges, and stranding those in a sidecar is the same
      bug wearing a smaller hat.

      This is the site that reproduces: under --watch the loop below does NOT
      break, so without this the connection stays open indefinitely and a copy
      of the .sqlite alone is empty of everything this run just did. }
    if (not AArgs.ResolveOnly) and IsProjectScopedTarget and (IdxDproj <> '') then TIndexPassHooks.RunRepoCopy(Store, ExpandFileName(IdxDproj)); { v156 CON-I: field repository copy + caption concepts, after the resolve stages }
    { GH #26 (1.66): a SCOPED walk (project or folder) saw every member, so its size skips replace the stored
      list; a single-file run walks one file and leaves the list alone. }
    var TickOversize: TArray<string>:= Copy(Indexer.OversizeSkipped, OversizeBeforeTick, MaxInt);
    if (not AArgs.ResolveOnly) and (IsProjectScopedTarget or TDirectory.Exists(AArgs.Path)) then
      Store.SetMetaValue(OVERSIZE_SKIPPED_META_KEY, string.Join(#10, TickOversize));
    if (Length(RunLibs) > 0) and (Indexer.FailedFiles = FailedBeforeTick) then
    begin
      var SeedLine: string:= SaveCondSeed(Store, CondRun.Seed); { 1.70 LIBSPEED }
      if SeedLine <> '' then Writeln(SeedLine);
    end;
    Store.Checkpoint;
    Elapsed:= StartTime.Elapsed.TotalSeconds;
    { F1 (deep review 2026-10-25): a file whose store phase raised was rolled
      back and keeps its OLD rows. It used to be one stdout line among the
      progress and an exit 0; now the Done line counts it and the run exits 1
      (the --all "something failed, the run carried on" code; 2 stays "refused,
      nothing done"). Guarded by DLTester DLT.T2f1.IndexFileFailureExit. }
    var TickFailed: Integer:= Indexer.FailedFiles - FailedBeforeTick;
    { GH #26: size skips are counted on the Done line (not a failure: the exit code is unchanged). }
    var SizeNote: string:= if Length(TickOversize) > 0 then
      Format(', %d skipped over the size limit (%s KB)', [Length(TickOversize), TickOversize[0].Split(['|'])[1]]) else '';
    var FailedNote: string:= (if TickFailed > 0 then Format(', %d file(s) FAILED to index', [TickFailed]) else '') + SizeNote;
    { v1511 D02: parse-errors= (files whose tree had ERROR/MISSING nodes this tick), LAST
      on the line as on the manifest-section summary, so every 'Done. Files: N,' and
      'skipped M up-to-date' parser keeps matching. }
    var ParseErrNote: string:= ', parse-errors=' + IntToStr(Indexer.ParseErrorFiles - ParseErrBeforeTick);
    { 1.67 COND-SEL: a project run says copies= always (spec 6: a fail-open stage must be visible), after
      parse-errors= so every existing 'parse-errors=N' parser keeps matching. }
    if CondRun.Field <> '' then ParseErrNote:= ParseErrNote + ', ' + CondRun.Field;
    { 2.4 IDXFLAGS24: an explicit --deep / --shallow re-parsed files whose stored parse had the other depth. }
    if Indexer.DepthReparsed - DepthBeforeTick > 0 then
    begin
      Writeln(Format('Depth: re-parsed %d file(s) whose stored parse was %s (this run is %s).',
        [Indexer.DepthReparsed - DepthBeforeTick, if DP.EmitUsageRefs then 'shallow' else 'deep', if DP.EmitUsageRefs then '--deep' else '--shallow']));
    end;
    { 2.5 LIBNONUNIT25: a folder walk's non-units, last and only when there are any. }
    if Indexer.SkippedNonUnitFiles - NonUnitBeforeTick > 0 then
      ParseErrNote:= ParseErrNote + ', skipped-non-unit=' + IntToStr(Indexer.SkippedNonUnitFiles - NonUnitBeforeTick);
    var LeftOut: TLeftOutCounts:= Indexer.LeftOut.Since(LeftOutBeforeTick);
    ParseErrNote:= ParseErrNote + LeftOut.Fields(', ');
    if Indexer.SkippedUpToDate - SkippedBeforeTick > 0 then Writeln(Format(
        'Done. Files: %d, Symbols: %d, Refs: %d, skipped %d up-to-date%s, %.2fs%s', [Store.CountFiles, Store.CountSymbols, Store.CountReferences, Indexer.SkippedUpToDate - SkippedBeforeTick, FailedNote, Elapsed, ParseErrNote]))
    else Writeln(Format('Done. Files: %d, Symbols: %d, Refs: %d%s, %.2fs%s', [Store.CountFiles, Store.CountSymbols, Store.CountReferences, FailedNote, Elapsed, ParseErrNote]));  // dl:ok locale-sensitive-conversion@f9e5 -- REVIEWED 2026-11-16 v1511 D02: the Done line's %.2f elapsed is pre-existing (its sibling above is identical); this change only appended ParseErrNote
    WriteLeftOut(LeftOut);
    WriteIndexPages(Store, ResolvedDb, '');
    WriteMissingUnits(MissingUnits);
    if (AArgs.ProjectPath <> '') or AArgs.AsJson then WriteIndexStudioSummary(IdxStudio, AArgs.AsJson, Store); { 2.8 JSON28: --json has a document for a folder too }
    AnyFileFailed:= AnyFileFailed or (TickFailed > 0);
    if not AArgs.Watch then Break;
    ReleaseIndexLock(ResolvedDb); { 1.39.1: between ticks another index may write }
    if WatchIdle(Interval) then Break; { idle between ticks: nothing open, stop cleanly }
  end; // while

  { WARM THE `lint <file>` RULE CACHE for a project index, AFTER releasing the
    write connection: a checkpoint on close would otherwise move the index's
    stat after the key was taken, and every first lint would miss. Project
    targets only -- a one-file or --resolve-only run leaves the next lint to fill
    it lazily (its key no longer matches). }
  if IsProjectScopedTarget and not AArgs.ResolveOnly then
  begin
    { TIndexer holds its OWN reference to the store (FStore): releasing only Store
      would leave the write connection open through the warm (whole-branch review). }
    Indexer:= nil;
    Store:= nil;
    ReleaseIndexLock(ResolvedDb); { the warm only reads }
    WarmRuleCacheAfterIndex(ResolvedDb, RuleCacheLibraryDb(AArgs));
  end;
  Result:= if AnyFileFailed then 1 else 0;
end; // function

function RuleCacheLibraryDb(const AArgs: TArgs): string;
begin
  if Length(AArgs.LibraryDbs) > 0 then Exit(AArgs.LibraryDbs[0]);
  Result:= ResolveLibraryDb(Default(TArgs));
end;

procedure WarmRuleCache(const AProjectDb, ALibraryDb: string);
begin
  if GDlOnlyEdgeShadow or not TRuleCache.Enabled then Exit; { 2.2 LSPLINT: never warm from a --dl-only read }
  var Sw: TStopwatch:= TStopwatch.StartNew;
  try
    var Ok: Boolean;
    var Store: ISymbolStore:= OpenReadOnlyStore(AProjectDb, Ok, {AQuiet=}True);
    if (not Ok) or (Store = nil) then
    begin
      Writeln('WARNING: rule-cache not warmed: the project index could not be opened read-only');
      Exit;
    end;
    var LibUsed: string:= '';
    var Lib    : ISymbolStore:= nil;
    if ALibraryDb <> '' then
    begin
      var LibWhy: string;
      Lib:= OpenLibraryStoreIfCurrent(ALibraryDb, LibWhy);
      if Lib <> nil then LibUsed:= ALibraryDb;
    end;
    var Rules: TArray<string>:= nil;
    for var R: string in CACHED_RULES do Rules:= Rules + [R];
    var KeyBefore: TRuleCacheKey:= TRuleCacheKey.Take(AProjectDb, LibUsed);
    var Entry: TRuleCacheEntry:= ComputeRuleCacheEntry(Store, Lib, Rules);
    Entry.Key:= KeyBefore;
    if not TRuleCacheKey.Take(AProjectDb, LibUsed).SameAs(KeyBefore) then
    begin
      Writeln('rule-cache: not warmed -- an index changed while warming; the next lint fills it');
      Exit;
    end;
    var Why: string;
    if TRuleCache.Save(AProjectDb, Entry, Why) then
      Writeln(Format('rule-cache: warmed %d finding(s) in %.1fs', [Length(Entry.Findings), Sw.Elapsed.TotalSeconds]))
    else
      Writeln('WARNING: rule-cache not warmed: ' + Why);
  except
    on E: Exception do Writeln('WARNING: rule-cache not warmed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ Starts this engine again as a DETACHED process running ACmdArgs, with NO
  handle inherited: an inherited stdout pipe would keep the CALLER waiting for
  EOF until the child exits -- exactly the wait the background warm removes.
  The child has no console, so it sends its own output to NUL (see Run).
  Breaks away from the caller's job when the job allows it, so a harness that
  kills its job on exit does not take the warm down with it. }
function StartDetachedSelf(const ACmdArgs: string; out APid: Cardinal): Boolean;
const
  CREATE_BREAKAWAY_FROM_JOB = $01000000;
var
  SI : TStartupInfoW      ;
  PI : TProcessInformation;
  Cmd: string             ;
  Buf: array of WideChar  ;
begin
  APid:= 0;
  Cmd:= '"' + ParamStr(0) + '" ' + ACmdArgs;
  SetLength(Buf, Length(Cmd) + 1);
  Move(PChar(Cmd)^, Buf[0], (Length(Cmd) + 1) * SizeOf(WideChar));
  ZeroMemory(@SI, SizeOf(SI));
  SI.cb:= SizeOf(SI);
  ZeroMemory(@PI, SizeOf(PI));
  Result:= CreateProcessW(nil, @Buf[0], nil, nil, False,
    DETACHED_PROCESS or CREATE_NEW_PROCESS_GROUP or CREATE_BREAKAWAY_FROM_JOB, nil, nil, SI, PI);
  if not Result then { a job without JOB_OBJECT_LIMIT_BREAKAWAY_OK refuses the breakaway }
    Result:= CreateProcessW(nil, @Buf[0], nil, nil, False,
      DETACHED_PROCESS or CREATE_NEW_PROCESS_GROUP, nil, nil, SI, PI);
  if not Result then Exit;
  APid:= PI.dwProcessId;
  CloseHandle(PI.hThread);
  CloseHandle(PI.hProcess);
end; // function

/// <summary>Warms the rule cache after an index run, the way --rule-cache-warm says.</summary>
/// <param name="AProjectDb">The project index just written; its write connection is released.</param>
/// <param name="ALibraryDb">RuleCacheLibraryDb for the run, or ''.</param>
/// <remarks>WHY A BACKGROUND MODE (2026-10-15). The warm recomputes the three
/// CACHED_RULES over the whole project, and its key is the index's file stat, which
/// every index run moves -- so it runs in full on every run, nothing changed
/// included: 252 s on the 2,218-file ProjectA closure, against an index of 1 to 7 s.
/// 'background' hands it to a detached child that computes exactly what WarmRuleCache
/// computes and keeps its rule of writing only if no index moved meanwhile.
/// WHY NOT THE DEFAULT. The child holds the index OPEN until it ends, and Windows
/// refuses to delete an open file: tools\score-cycle-playbook.ps1 indexes a scratch
/// DB, reads it and deletes it, and under load the delete failed while the warm still
/// ran (the battery's run_score_cycle_playbook_selftest). 'wait' -- the previous
/// behaviour -- stays the default; 'off' skips the warm.</remarks>
procedure WarmRuleCacheAfterIndex(const AProjectDb, ALibraryDb: string);
begin
  if not TRuleCache.Enabled then Exit;
  if GRuleCacheWarm = 'off' then
  begin
    Writeln('rule-cache: not warmed (--rule-cache-warm off); the next lint fills it');
    Exit;
  end;
  if GRuleCacheWarm <> 'background' then
  begin
    { Test hook (run_index_lock_released_before_warm): stretch the window between
      the end of the writes and the warm so a second run can be started inside it. }
    var WarmDelayMs: Integer:= StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_WARM_DELAY_MS'), 0);
    if WarmDelayMs > 0 then Sleep(WarmDelayMs);  // dl:ok sleep-in-vcl@8477 -- REVIEWED 2026-11-04: console CLI test hook, off unless the env var is set
    WarmRuleCache(AProjectDb, ALibraryDb);
    Exit;
  end;
  var CmdArgs: string:= 'warm-rule-cache --detached --db "' + AProjectDb + '"';
  { the manifest may name a library that is not built yet; the child refuses a missing --library-db }
  if SameText(ALibraryDb, 'none') or TFile.Exists(ALibraryDb) then CmdArgs:= CmdArgs + ' --library-db "' + ALibraryDb + '"';
  var Pid: Cardinal;
  if StartDetachedSelf(CmdArgs, Pid) then
    Writeln(Format('rule-cache: warming in the background (pid %d); until it finishes the next lint fills it', [Pid]))
  else
    Writeln('WARNING: rule-cache not warmed: the background warm could not start (' +
      SysErrorMessage(GetLastError) + '); the next lint fills it');
end;

{ 1.52 FINDOC2: runs the in-process DoIndex of a doc verb. DoIndex reports
  stage: / Done. / rule-cache: lines on stdout, which broke the single-JSON-
  document --json contract on every in-process reindex (the DOCU5 rescan, the
  D-2 retry, --apply --reindex). Under a machine-readable format (decided by
  AArgs, the doc verb's own args) stdout goes to NUL for the call, as
  reconcile-project does; stderr is untouched. Returns DoIndex's exit code. }
function DoIndexForDoc(const AArgs, AIndexArgs: TArgs): Integer;
begin
  if not IsMachineReadableOutput(AArgs) then Exit(DoIndex(AIndexArgs));
  var SavedOut: TTextRec;
  Flush(Output);
  Move(TTextRec(Output), SavedOut, SizeOf(TTextRec));
  AssignFile(Output, 'NUL');
  Rewrite(Output);
  try
    Result:= DoIndex(AIndexArgs);
  finally
    CloseFile(Output);
    Move(SavedOut, TTextRec(Output), SizeOf(TTextRec)); // restore stdout
  end; // try
end; // function

function RefreshProjectFindingsCore(const AStore: ISymbolStore;
  const AProjectPath: string; AFullBuild: Boolean; const AStale: TArray<Int64>;
  AJson: Boolean; AEmitSummary: Boolean; const ATargetPlatform: string = ''): Integer;
var
  Res          : TCompileCheckResult;
  Covered      : TDictionary<Int64, Boolean>;
  AllFileIds   : TArray<Int64>      ;
  FileId       : Int64              ;
  FilePath     : string             ;
  Ext          : string             ;
  F            : TCompilerFinding   ;
  Rec          : TCompilerFinding   ;
  HasErrorFind : Boolean            ;
  CompileFailed: Boolean            ;
  NowUnix      : Int64              ;
  FindingsByFid: TDictionary<Int64, TList<TCompilerFinding>>;
  FidList      : TList<TCompilerFinding>;
  StampedCount : Integer            ;
  FindingCount : Integer            ;
  ModeStr      : string             ;
  Pair         : TPair<Int64, TList<TCompilerFinding>>;
begin
  // Step 5: compile + normalize (absolutize paths, drop msbuild dupes).
  // ExtractFilePath treats only '\' as a separator, so normalize '/' first --
  // a forward-slash --project would otherwise yield a truncated base dir ('C:/'),
  // dropping every bare-filename project finding (see NormalizeFindings).
  if AEmitSummary then
    Writeln('Compiling: ', AProjectPath, IfThen(AFullBuild, ' (full build)', ' (incremental)'));
  Res:= TCompileChecker.Run(AProjectPath, AFullBuild, '', '', ATargetPlatform);
  Res.Findings:= NormalizeFindings(Res.Findings,
    ExtractFilePath(StringReplace(AProjectPath, '/', '\', [rfReplaceAll])));

  // Step 6: determine the covered file_id set.
  Covered:= TDictionary<Int64, Boolean>.Create;
  try
    if AFullBuild then
    begin
      AllFileIds:= AStore.GetAllFileIds;
      for FileId in AllFileIds do
      begin
        FilePath:= AStore.GetFilePath(FileId);
        Ext:= LowerCase(ExtractFileExt(FilePath));
        if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dpk') then
          Covered.AddOrSetValue(FileId, True);
      end;
    end
    else
    begin
      for FileId in AStale do Covered.AddOrSetValue(FileId, True);
      for F in Res.Findings do
      begin
        FileId:= AStore.FindFileIdByPath(F.RawPath);
        if FileId > 0 then Covered.AddOrSetValue(FileId, True);
      end;
    end;

    // Step 7: compile-failure gate -- detect whether an Error/Fatal finding
    // survived. (NormalizeFindings/ParseLine already canonicalize severity to
    // 'Error' for both raw 'error' and 'fatal' lines -- see
    // TCompileChecker.NormalizeSeverity.)
    HasErrorFind:= False;
    for F in Res.Findings do
      if SameText(F.Severity, 'Error') then
      begin
        HasErrorFind:= True;
        Break;
      end;
    CompileFailed:= (Res.ExitCode <> 0) and HasErrorFind;

    // Step 8: per covered file, clear + insert + (on success) stamp.
    // Bucket findings by resolved file_id first (one pass) instead of
    // rescanning Res.Findings once per covered file.
    FindingsByFid:= TDictionary<Int64, TList<TCompilerFinding>>.Create;
    try
      for F in Res.Findings do
      begin
        FileId:= AStore.FindFileIdByPath(F.RawPath);
        if FileId <= 0 then Continue; // not indexed; nothing to bucket it under
        if not FindingsByFid.TryGetValue(FileId, FidList) then
        begin
          FidList:= TList<TCompilerFinding>.Create;
          FindingsByFid.Add(FileId, FidList);
        end;
        Rec:= F;
        Rec.FileId:= FileId;
        FidList.Add(Rec);
      end;

      NowUnix:= NowUnixUtc;
      { 2.20: a compile that failed stopped somewhere: of a file without a new finding it says nothing, so its old ones stay }
      if CompileFailed then
      begin
        Covered.Clear;
        for FileId in FindingsByFid.Keys do Covered.Add(FileId, True);
      end;
      var Fresh: TArray<TCompilerFinding>:= nil;
      for FileId in Covered.Keys do
        if FindingsByFid.TryGetValue(FileId, FidList) then Fresh:= Fresh + FidList.ToArray;
      AStore.ReplaceCompilerFindings(Covered.Keys.ToArray, Fresh, if CompileFailed then 0 else NowUnix);
      FindingCount:= Length(Fresh);
      StampedCount:= if CompileFailed then 0 else Covered.Count;
    finally
      for Pair in FindingsByFid do Pair.Value.Free;
      FindingsByFid.Free;
    end; // try
  finally
    Covered.Free;
  end; // try

  // Step 9: summary (suppressed when the caller owns the output stream).
  if AEmitSummary then
  begin
    ModeStr:= if AFullBuild then 'full' else 'incremental';
    if AJson then
      Writeln(Format('{"mode":"%s","compiled":%d,"stale":%d,"stamped":%d,"findings":%d,"exitCode":%d}',
        [ModeStr, IfThen(CompileFailed, 0, 1), Length(AStale), StampedCount, FindingCount, Res.ExitCode]))
    else
    begin
      Writeln(Format('refresh-findings: mode=%s stale=%d stamped=%d findings=%d exitCode=%d',
        [ModeStr, Length(AStale), StampedCount, FindingCount, Res.ExitCode]));
      if CompileFailed then Writeln('Compile FAILED -- files left stale for retry.');
    end;
  end;

  Result:= if HasErrorFind then 1 else 0;
end; // function

/// <summary>1.67 COND-SEL: the library indexes the project-copy stage compares a
/// project against -- every --library-db given, else every library index of the
/// manifest for APlatform (a manifest may split the library across sections).</summary>
/// <param name="AArgs">Parsed args (LibraryDbs; ProjectPath picks the manifest).</param>
/// <param name="APlatform">The platform the project builds.</param>
/// <returns>DB paths; empty when none is configured. Never raises.</returns>
function CondSelectLibraryDbs(const AArgs: TArgs; const APlatform: string): TArray<string>;
begin
  if Length(AArgs.LibraryDbs) > 0 then Exit(AArgs.LibraryDbs);
  var LibArgs: TArgs:= AArgs;
  LibArgs.CheckPlatform:= APlatform;
  Result:= ResolveLibraryDbs(LibArgs);
end;

/// <summary>The owner label the report shows for a recommended fix.</summary>
/// <param name="AFix">A RECONCILE_FIX_* value.</param>
/// <returns>'third-party' for the library fix, 'project' otherwise.</returns>
function ReconcileOwnerLabel(const AFix: string): string;
begin
  Result:= if AFix = RECONCILE_FIX_LIBRARY then 'third-party' else if AFix = RECONCILE_FIX_NONE then 'include' else 'project';
end;

/// <summary>Prints the two fix commands, each narrowed with --only to the units
/// the judgement assigns it; prints nothing when MISSING holds no unit.</summary>
/// <param name="AProjectFile">The project file as the caller named it.</param>
/// <param name="AOwn">The project's own roots.</param>
/// <param name="ARR">The analysis; only its .pas MISSING items are named.</param>
procedure WriteReconcileSuggestedFixes(const AProjectFile: string; const AOwn: TOwnRoots;
  const ARR: TReconcileResult);
var
  ProjUnits: TArray<string>;
  LibUnits : TArray<string>;
begin
  ProjUnits:= nil;
  LibUnits := nil;
  for var Item: TReconcileItem in ARR.Missing do
  begin
    if not SameText(TPath.GetExtension(Item.FilePath), '.pas') then Continue;
    if ReconcileSuggestedFix(AOwn, Item) = RECONCILE_FIX_LIBRARY then LibUnits:= LibUnits + [Item.UnitName]
    else ProjUnits:= ProjUnits + [Item.UnitName];
  end;
  if (Length(ProjUnits) = 0) and (Length(LibUnits) = 0) then Exit;
  Writeln('SUGGESTED FIXES (the judgement: own roots = project unit, outside = third-party):');
  if Length(ProjUnits) > 0 then
    Writeln(Format('  project units (%d):     drag-lint reconcile-project "%s" --only %s --apply',
      [Length(ProjUnits), AProjectFile, string.Join(',', ProjUnits)]));
  if Length(LibUnits) > 0 then
    Writeln(Format('  third-party units (%d): drag-lint reconcile-project "%s" --only %s --apply --to library',
      [Length(LibUnits), AProjectFile, string.Join(',', LibUnits)]));
end;

/// <summary>The ALTERNATIVE fix: adds the folder of every selected MISSING unit
/// to the manifest library section's "include" list.</summary>
/// <param name="AArgs">--config names the manifest to rewrite; without it the
/// drag-lint.json beside the exe (the DoMigrateDbs rule: never the MERGED
/// manifest, which would inline one file into the other).</param>
/// <param name="ARR">The analysis, already narrowed by --only.</param>
/// <param name="ARes">Receives Applied / Backups / Edited / Refused, with the
/// meaning TReconcileApplyResult documents.</param>
/// <param name="AAdded">Receives the folders actually added.</param>
/// <returns>'' on success (including "nothing to add"); otherwise why nothing
/// was written -- the caller exits 2.</returns>
/// <remarks>Only .pas items count; an {$I} include is refused, as the project
/// fix refuses it. A folder already included (case-insensitive, after
/// expansion) is not added twice. The file is backed up to &lt;cfg&gt;.bak and
/// rewritten with TManifestIO.SaveEdits, so every key the parser does not
/// model survives; a dll-win32 / dll-win64 sibling manifest is mirrored, as
/// DoMigrateDbs does, and named in Edited. Writes nothing to stdout, so a
/// --json document stays the only thing there.</remarks>
function ApplyReconcileToLibrary(const AArgs: TArgs; const ARR: TReconcileResult;
  var ARes: TReconcileApplyResult; out AAdded: TArray<string>): string;
var
  CfgPath : string        ;
  OrigText: string        ;
  M       : TIndexManifest;
  LibIdx  : Integer       ;
  Have    : TArray<string>;
begin
  Result:= '';
  AAdded:= nil;
  ARes:= Default(TReconcileApplyResult);
  CfgPath:= AArgs.WorkspaceConfig;
  if CfgPath = '' then CfgPath:= TInstalledLayout.ManifestLocation(ExtractFilePath(ParamStr(0))).Path;
  CfgPath:= TPath.GetFullPath(CfgPath);
  if not TFile.Exists(CfgPath) then Exit('manifest not found: ' + CfgPath + ' (pass --config <drag-lint.json>)');

  var Held: IInterface:= LockForUpdate(CfgPath); { the include list is written whole: no other program may change it from here on }  // dl:ok write-only-local@9a58 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  OrigText:= TSourceFile.ReadAllText(CfgPath);
  M:= TManifestIO.ParseText(OrigText, ExtractFilePath(CfgPath));
  LibIdx:= -1;
  for var I: Integer:= 0 to High(M.Sections) do
    if SameText(M.Sections[I].Source, LIBRARY_SECTION_SOURCE) then
    begin
      LibIdx:= I;
      Break;
    end;
  if LibIdx < 0 then Exit(Format('no library section (source "%s") in %s', [LIBRARY_SECTION_SOURCE, CfgPath]));

  Have:= ManifestLibraryIncludeRoots(M);
  for var Item: TReconcileItem in ARR.Missing do
  begin
    if not SameText(TPath.GetExtension(Item.FilePath), '.pas') then
    begin
      ARes.Refused:= ARes.Refused + [Item.FilePath];
      Continue;
    end;
    var Folder: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(ExtractFileDir(Item.FilePath)));
    var Known: Boolean:= False;
    for var H: string in Have + AAdded do
      if SameText(H, Folder) then
      begin
        Known:= True;
        Break;
      end;
    if Known then Continue;
    AAdded:= AAdded + [Folder];
    M.Sections[LibIdx].Include:= M.Sections[LibIdx].Include + [Folder];
  end;
  if Length(AAdded) = 0 then Exit;

  ARes.Backups:= [KeepBackupOf(CfgPath)];
  TManifestIO.SaveEdits(OrigText, M, CfgPath);
  ARes.Edited:= [CfgPath];
  var Sibling: string:= PairedManifestPath(CfgPath);
  if (Sibling <> '') and TFile.Exists(Sibling) then
  begin
    WriteFileAtomic(Sibling, TSourceFile.ReadAllBytes(CfgPath));
    ARes.Edited:= ARes.Edited + [Sibling];
  end;
  ARes.Applied:= True;
end;

{ WHY nothing was written -- one reason per outcome, instead of one hardcoded
  sentence covering three.

  The message used to assert flatly that "every MISSING unit was already
  listed". That became FALSE the moment Apply started refusing non-unit closure
  entries: a project whose only MISSING entries are $I includes would be told
  its units were already listed, when in truth nothing was ever eligible to be
  written. A confidently WRONG reason is worse than a vague one -- it sends the
  reader somewhere there is nothing to find. }
function ReconcileNothingWrittenReason(const ARes: TReconcileApplyResult; const AApplyTo: string): string;
var
  Suffix: string;
begin
  if AApplyTo = RECONCILE_FIX_LIBRARY then
    Exit('Applied: nothing to write -- every selected folder is already a library include (or nothing was selected).');
  if Length(ARes.Refused) = 0 then
    Exit('Applied: nothing to write -- every MISSING unit was already listed.');
  Suffix:= if Length(ARes.Refused) = 1 then 'y' else 'ies';
  Result:= Format('Applied: nothing to write -- %d closure entr%s refused as non-unit ' +
                  '(listed below); no MISSING unit remained to add.',
                  [Length(ARes.Refused), Suffix]);
end; // function ReconcileNothingWrittenReason

function DoReconcileProject(const AArgs: TArgs): Integer;
var
  ProjectFile : string                                    ;
  EngineDir   : string                                    ;
  Reconciler  : TProjectReconciler                        ;
  LibRoots    : TArray<string>                            ;
  LibPaths    : TArray<string>                            ;
  NotFound    : TArray<TListedUnit>                       ;
  StaleGlobs  : TArray<string>                            ;
  Manifest    : TIndexManifest                            ;
  ProjResolver: DRagLint.Project.Resolver.TProjectResolver;
  RR          : TReconcileResult                          ;
  Item        : TReconcileItem                            ;
  JRoot       : TJSONObject                               ;
  JObj        : TJSONObject                               ;
  JMissing    : TJSONArray                                ;
  JExtra      : TJSONArray                                ;
  JStale      : TJSONArray                                ;
  JCoh        : TJSONObject                               ;
  Store       : ISymbolStore                              ;
  DP2         : TDelphi13Parser                           ;
  Indexer2    : IIndexer                                  ; { interface, not TIndexer: RunLinkStages takes IIndexer, and a temp interface ref on a bare object would free it }
  Members     : TArray<TProjectMember>                    ;
  Coh         : TArray<TMemberCoherence>                  ;
  MI          : Integer                                   ;
  CohMembers  : Integer                                   ;
  CohIncoher  : Integer                                   ;
  CohNotIdx   : Integer                                   ;
  CohIdxStale : Integer                                   ;
  CohCompStale: Integer                                   ;
  CohScanned  : Integer                                   ;
  CohRecomp   : Boolean                                   ;
  HaveCoh     : Boolean                                   ;
  DbParentDir : string                                    ;
  ProfileTgt  : string                                    ;
  SavedOut    : TTextRec                                  ;
  CohDbPath   : string                                    ;
  { What --apply actually wrote. Populated by the single Apply call below;
    Default() when --apply was not passed, so `applied` is false without a
    special case. }
  AppRes      : TReconcileApplyResult                     ;
  { --only names that matched no MISSING unit. Held until the JSON is built so a
    machine caller learns of a typo from the document, not from stderr. nil when
    --only was not passed. }
  Unmatched   : TStringList                               ;
  { T-22: which fix --apply writes (RECONCILE_FIX_*), and whose units are ours. }
  ApplyTo     : string                                    ;
  Own         : TOwnRoots                                 ;
  LibAdded    : TArray<string>                            ;
begin
  if AArgs.UnusedFiles then Exit(DoUnusedFiles(AArgs)); { 2.13: a report of its own, about a folder }
  // Accept either positional arg (AArgs.Path) or explicit --project.
  ProjectFile:= AArgs.Path;
  if (ProjectFile = '') and (AArgs.ProjectPath <> '') then ProjectFile:= AArgs.ProjectPath;
  if ProjectFile = '' then
  begin
    Writeln('ERROR: reconcile-project requires a .dpr or .dproj file path');
    Exit (2 );
  end;
  if not TFile.Exists(ProjectFile) then
  begin
    Writeln('ERROR: project file not found: ', ProjectFile);
    Exit(2);
  end;

  { --to picks the fix --apply writes: project (the default) or library. Refused
    before anything is read or written, so a typo can never fall back to the
    default and edit the project files the caller meant to leave alone. }
  ApplyTo:= LowerCase(AArgs.RenameTo);
  if ApplyTo = '' then ApplyTo:= RECONCILE_FIX_PROJECT;
  if (ApplyTo <> RECONCILE_FIX_PROJECT) and (ApplyTo <> RECONCILE_FIX_LIBRARY) then
  begin
    Writeln(ErrOutput, Format('ERROR: reconcile-project --to must be "%s" or "%s", got "%s"',
      [RECONCILE_FIX_PROJECT, RECONCILE_FIX_LIBRARY, AArgs.RenameTo]));
    Exit(2);
  end;

  // Load manifest stale globs from indexes.exclude.
  // Use --config if given; else auto-discover (engine dir + cwd walk).
  StaleGlobs:= nil;
  Manifest:= Default(TIndexManifest);
  try
    EngineDir:= ExtractFilePath(ParamStr(0));
    if AArgs.WorkspaceConfig <> '' then
    begin
      if TFile.Exists(AArgs.WorkspaceConfig) then
      begin
        var Content:= TSourceFile.ReadAllText(AArgs.WorkspaceConfig);
        var RootDir:= ExtractFilePath(TPath.GetFullPath(AArgs.WorkspaceConfig));
        Manifest:= TManifestIO.ParseText(Content, RootDir);
      end;
    end
    else Manifest:= TManifestIO.Load(EngineDir, GetCurrentDir);
    StaleGlobs:= Manifest.GlobalExclude;
  except  // dl:ok bare-except@75f3 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
    // Advisory: if manifest load fails, proceed with built-in globs only.
    StaleGlobs:= nil;
    Manifest:= Default(TIndexManifest);
  end; // try

  { Library roots exclude library files from the closure: the registry library
    paths, plus (T-22) every folder the manifest's library section includes --
    so a folder `--apply --to library` wrote stops being reported at once. }
  var RecStudio: TTargetStudio:= ResolveTargetStudio(ProjectFile);
  if RecStudio.Note <> '' then Writeln(ErrOutput, 'reconcile-project: ', RecStudio.Note);
  ProjResolver:= RecStudio.OpenResolver;
  try
    LibRoots:= ProjResolver.MembershipLibraryRoots + ManifestLibraryIncludeRoots(Manifest);
    LibPaths:= ProjResolver.ReadPlatformLibraryPaths(EffectiveIndexPlatform(AArgs.CheckPlatform, ProjectFile));
  finally
    ProjResolver.Free;
  end;

  { Whose unit is it? The project's own roots (drag-lint-project.json "ownRoots",
    else the project folder) make a MISSING unit a missed PROJECT unit; anything
    outside is third-party and wants the library. An unusable declaration is
    named and every unit falls back to the default fix rather than a guess. }
  Own:= TOwnRoots.Load(ExtractFilePath(TPath.GetFullPath(ProjectFile)));
  if Own.Error <> '' then
    Writeln(ErrOutput, 'reconcile-project: ownRoots unusable, every MISSING unit is judged a project unit: ', Own.Error);

  Unmatched:= nil; { before the try: Analyze can raise, and the finally frees it }
  Reconciler:= TProjectReconciler.Create(LibRoots, StaleGlobs);
  try
    RR:= Reconciler.Analyze(ProjectFile);
    { 2.12: in the build that the index is made for: a unit of an inactive branch is not asked for }
    var Listing: TClosureResolver:= TClosureResolver.Create(LibRoots);
    try
      Listing.SetPreprocess(True, ResolveIndexBuild(ProjectFile, AArgs.CheckPlatform, AArgs.BuildConfig).Profile);
      Listing.ListingOnly:= True;
      NotFound:= MissingListedUnits(Listing.Resolve(ProjectFile, []), LibPaths + ManifestLibraryIncludeRoots(Manifest));
    finally
      Listing.Free;
    end;

    { NIL IT EXPLICITLY. Delphi zero-initialises managed types (strings,
      interfaces, dynamic arrays) but NOT plain object references, so without
      this the `Unmatched.Free` in the finally below runs on a garbage pointer
      whenever --only was not passed -- which is every existing caller.
      Measured: an EAccessViolation on `reconcile-project --json`, i.e. the
      common path, from a line that only ever meant to tidy up. }
    { Unmatched is nil from before the try (above): see why there. }

    { --only <unit,...>: restrict the actionable set to a reviewed selection.

      WHY IT FILTERS RR ITSELF, and this early. TProjectReconciler.Apply writes
      whatever is in Missing, so narrowing Missing here is the whole feature --
      the reconciler keeps sole ownership of the rewrite, and the IDE never
      reimplements it to get a partial apply. Filtering here also means the
      REPORT and the WRITE are narrowed by one act: a dry run with --only is an
      exact preview of the apply, because there is no second place where "the
      selected set" could be computed differently.

      MISSING ONLY. Apply adds missing units and touches nothing else (it exits
      early when Missing is empty, and never reads Extra or Stale), so those two
      sections stay unfiltered: they are advisory, and filtering an advisory
      list by what you intend to WRITE hides findings instead of deferring them.

      An unmatched name is REPORTED, not ignored. A typo would otherwise look
      exactly like a clean run against an already-reconciled project. }
    if Length(AArgs.OnlySections) > 0 then
    begin
      var Kept   : TArray<TReconcileItem>;
      var Matched: TStringList:= TStringList.Create;
      Unmatched:= TStringList.Create;
      try
        Matched.Sorted:= True;
        Matched.Duplicates:= dupIgnore;
        Matched.CaseSensitive:= False;
        for var MItem in RR.Missing do
          for var Sel in AArgs.OnlySections do
            if SameText(MItem.UnitName, Sel) then
            begin
              SetLength(Kept, Length(Kept) + 1);
              Kept[High(Kept)]:= MItem;
              Matched.Add(Sel);
              Break;
            end;
        { UNMATCHED NAMES GO TO STDERR, NEVER STDOUT.
          Measured 2026-09-07: writing this notice to stdout put a bare text line
          AHEAD of the --json document, so `--only <typo> --json` produced output
          no parser accepts -- and the caller it broke is the one this flag
          exists for. stdout carries the document; commentary belongs on stderr.
          The names are ALSO carried inside the JSON (see 'unmatched' below), so
          a machine caller does not have to read stderr to learn of a typo. }
        for var Sel in AArgs.OnlySections do
          if Matched.IndexOf(Sel) < 0 then
          begin
            Unmatched.Add(Sel);
            Writeln(ErrOutput, Format('  --only: "%s" matches no MISSING unit -- ignored.', [Sel]));
          end;
        RR.Missing:= Kept;
      finally
        Matched.Free;
      end;
    end;

    // Index/findings coherence phase (only with an EXPLICIT --db): ensure every
    // project member is indexed + compile-fresh in <db>, healing missing/stale
    // entries WITHOUT editing the .dpr. Must run BEFORE the report is emitted
    // so the coherence summary can be folded into the same text/JSON output.
    // NOTE: AArgs.DbPath is NEVER '' -- ParseArgs defaults it to
    // <cwd>/drag-lint.sqlite -- so the discriminator for "--db was actually
    // passed" is AArgs.DbPaths (only populated by the --db switch itself; see
    // ResolveIndexDb/:1525, DoFbSnapshot/:5566, DoSchema/:6215 for the same
    // idiom). Guarding on DbPath instead made this phase fire on every plain
    // `reconcile-project` call, silently creating a DB, indexing, and
    // recompiling as an unrequested side effect.
    HaveCoh   := False;
    CohMembers:= 0;
    CohIncoher:= 0;
    CohNotIdx:= 0;
    CohIdxStale:= 0;
    CohCompStale:= 0;
    CohScanned:= 0;
    CohRecomp := False;
    if Length(AArgs.DbPaths) > 0 then
    begin
      CohDbPath:= AArgs.DbPaths[0];
      DbParentDir:= ExtractFilePath(TPath.GetFullPath(CohDbPath));
      if (DbParentDir <> '') and (not TDirectory.Exists(DbParentDir)) then
        // Error to stderr so a --json run's stdout stays one valid JSON object.
        Writeln(ErrOutput, 'reconcile-project: --db parent directory missing, skipping coherence phase: ', DbParentDir)
      else if not TFile.Exists(CohDbPath) then { 2.8 ASK28: never an empty index at a wrong path }
        Writeln(ErrOutput, 'reconcile-project: --db does not exist, skipping coherence phase: ', CohDbPath)
      else
      begin
        // Migrate bootstraps a missing DB file -- acceptable; reconcile's job is
        // to ensure coherence. ONE connection is shared by the scan (TIndexer)
        // and the recompile (RefreshProjectFindingsCore) -- no second store.
        { 1.40 IDX-LOCK: this phase rescans and recompiles INTO the index -- take <db>.indexing.lock. }
        if ConfigDbRedirectsWrite('reconcile-project', AArgs, ProjectFile) then Exit(2);
        if ForeignDbWriteRefused('reconcile-project', CohDbPath) then Exit(2); { 2.4 ISOWRITE: isolated copy vs a machine-manifest DB }
        if not AcquireIndexLock(CohDbPath, {AQuiet=}False, 'reconcile-project') then Exit(2);
        Store:= TSQLiteSymbolStore.Create(CohDbPath);
        Store.Migrate;
        HaveCoh:= True;

        // Mirror the CLI index site: Delphi + DFM + Firebird parsers, usage refs
        // on, per-config preprocess profile from the project.
        DP2:= TDelphi13Parser.Create;
        DP2.EmitUsageRefs:= True;
        Indexer2:= TIndexer.Create(Store, [DP2, TDFMParser.Create, TFirebirdSqlParser.Create, TMarkdownParser.Create, TTextDocParser.Create], AArgs.Docs);
        try
          // The shared TIndexer reports per-file progress ('... -> N symbols') on
          // stdout; redirect stdout to the null device for the whole scan+recompile
          // so reconcile owns its report stream (mandatory for the single-JSON-
          // object --json contract). Restored in the finally, even on exception.
          // Kept as the FIRST statements inside this try (not before it) so a
          // failed Rewrite still reaches the finally that restores stdout,
          // instead of leaking the redirect on an exception.
          Move(TTextRec(Output), SavedOut, SizeOf(TTextRec));
          AssignFile(Output, 'NUL');
          Rewrite(Output);

          ProfileTgt:= AArgs.ProjectPath;
          if ProfileTgt = '' then ProfileTgt:= ProjectFile;
          var RecBuild: TActiveBuild:= ResolveIndexBuild(ProfileTgt, AArgs.CheckPlatform, AArgs.BuildConfig);
          Indexer2.SetPreprocess(not AArgs.NoPreprocess, RecBuild.Profile, IndexProfileDigest(RecBuild)); { 1.67 COND-EXT }
          var PageRefusal: string;
          var PagesRun: IInterface:= BeginIndexPages(Store, '', RecBuild, '', True, PageRefusal);  // dl:ok write-only-local@d4ea -- scope guard: the pages hold until the heal is over

          Members:= PairDfmSiblings(RR.ClosureFiles);
          Coh:= ComputeCoherence(Store, Members);
          CohMembers:= Length(Coh);

          // Re-scan each incoherent member's .pas (and sibling .dfm) so the
          // index regains a fresh files row for it -- the motivating fix.
          for MI:= 0 to High(Coh) do
            if IsIncoherent(Coh[MI]) then
            begin
              Inc(CohIncoher);
              { WHICH KIND of incoherent. IsIncoherent ORs three orthogonal
                causes, and collapsing them into one number made the metric
                uninformative exactly when it mattered: a reconcile run straight
                after a full reindex reported members=105 incoherent=105, which
                READS like a broken index and was in fact CORRECT. A reindex
                refreshes files.mtime, but only a compile sweep writes
                last_compiled_unix, so every member is compile-stale by
                definition at that moment. Counting the causes separately is
                what tells 'the index is garbage' apart from 'you just
                reindexed'. Attribution is ordered and exclusive, so the three
                always sum to CohIncoher. }
              if      not Coh[MI].Indexed    then Inc(CohNotIdx)
              else if not Coh[MI].IndexFresh then Inc(CohIdxStale)
              else                                Inc(CohCompStale);
              Indexer2.IndexFile(Coh[MI].Member.UnitPath);
              Inc(CohScanned);
              if Coh[MI].Member.HasDfm then
              begin
                Indexer2.IndexFile(Coh[MI].Member.DfmPath);
                Inc(CohScanned);
              end;
            end;

          // Resolve cross-unit links for what we just scanned (mirror the
          // index site's post-pass) so unit_uses / ancestry / calls resolve.
          if CohScanned > 0 then
          begin
            { 2.2 LSPS7P: every lsp edge goes BEFORE the DL stages, so they derive from DL edges alone (DRagLint.Index.LspEdges). }
            DropLspEdges((Store as TSQLiteSymbolStore).GetConnection);
            RunLinkStages('  ', Store, Indexer2); { B-24: the one stage list (facts-inherited was missing here) }
            Stage('  ', 'calls',        procedure begin Store.ResolveCallTargets; end);
            Stage('  ', 'dispatch',     procedure begin Store.ResolveDispatch; end);     { 2026-10-26: derived from the edges just written }
            Stage('  ', 'purity',       procedure begin RunPurityStage(Store); end);   { Purity v2: verdicts follow the edges; no gate, this block already runs only when files were scanned }
            Stage('  ', 'search',       procedure begin Store.BuildSymbolSearch; end);   { xj-5: concept-search table, incremental }
            RunLspEdgeStage('  ', Store, CohDbPath); { 2.2 LSPS7P }
          end;

          // Recompile + refresh compiler_findings for the whole project when
          // anything was incoherent (or --full forces it). Best-effort: the
          // target may not be msbuild-buildable, so a compile failure/exception
          // must NOT fail reconcile -- the scan above already healed the index.
          // AEmitSummary=False keeps the core silent so our report stream stays
          // clean (one JSON object in --json mode).
          if (CohIncoher > 0) or AArgs.Full then
          begin
            try
              // AJson=False: dead when AEmitSummary=False (core emits no
              // summary in either shape), so pass the literal for clarity
              // rather than AArgs.AsJson.
              RefreshProjectFindingsCore(Store, ProjectFile, True, nil, False, False, AArgs.CheckPlatform);
              CohRecomp:= True;
            except  // dl:ok bare-except@91b0 -- REVIEWED 2026-11-19 SLZ-MARK: own-file best-effort read or cleanup; the handler falls back or exits and a failure leaves at worst a stale file
              CohRecomp:= False;
            end;
          end;
        finally
          Flush(Output);
          CloseFile(Output);
          Move(SavedOut, TTextRec(Output), SizeOf(TTextRec)); // restore stdout
          Indexer2:= nil; // refcounted: releases the indexer (and its store reference)
          Store:= nil; // release the shared connection
        end; // try
      end;
    end;

    { WRITE FIRST, THEN REPORT -- one Apply call for both output shapes.

      Previously each branch made its own Apply call at the END, so the JSON
      document was emitted BEFORE the write it was describing and could not
      say whether one happened. `applied` would have had to report the FLAG,
      which is precisely the defect found in uses-fix on 2026-09-07: --apply
      against an already-reconciled project claimed a write, and offered a
      revert for a .bak that was never taken.

      Ordering against the coherence phase is UNCHANGED (it still runs
      first), so the recompile continues to see the pre-apply project. Only
      the report now trails the write instead of leading it. }
    AppRes:= Default(TReconcileApplyResult);
    LibAdded:= nil;
    if AArgs.Apply and (ApplyTo = RECONCILE_FIX_LIBRARY) then
    begin
      var LibErr: string:= ApplyReconcileToLibrary(AArgs, RR, AppRes, LibAdded);
      if LibErr <> '' then
      begin
        Writeln(ErrOutput, 'ERROR: reconcile-project --to library: ', LibErr);
        Exit(2);
      end;
    end
    else if AArgs.Apply then AppRes:= Reconciler.Apply(ProjectFile, RR);

    if AArgs.AsJson then
    begin
      // JSON output: { "missing": [...], "extra": [...], "stale": [...] }
      // stdout stays valid JSON; --apply messages go to ErrOutput.
      JRoot:= TJSONObject.Create;
      try
        JRoot.AddPair('requested_bds', RecStudio.RequestedBds);
        JRoot.AddPair('used_bds', RecStudio.UsedBds);
        JRoot.AddPair('library_note', RecStudio.Note);
        JMissing:= TJSONArray.Create;
        for Item in RR.Missing do
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('unit'   , Item.UnitName);
          JObj.AddPair('file'   , Item.FilePath);
          JObj.AddPair('relPath', Item.RelPath );
          JObj.AddPair('usedBy' , Item.UsedBy  );
          { T-22: the judgement and the folder the library fix would add. }
          var Fix: string:= ReconcileSuggestedFix(Own, Item);
          JObj.AddPair('owner'       , ReconcileOwnerLabel(Fix));
          JObj.AddPair('suggestedFix', Fix);
          JObj.AddPair('folder'      , ExtractFileDir(Item.FilePath));
          JMissing.AddElement(JObj);
        end;
        JRoot.AddPair('missing', JMissing);

        { 2.12: the units the program lists and no file was found for; "file" is that of "in", or '' }
        var JLost: TJSONArray:= TJSONArray.Create;
        for var Lost: TListedUnit in NotFound do
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('unit', Lost.UnitName);
          JObj.AddPair('file', Lost.InFile);
          JLost.AddElement(JObj);
        end;
        JRoot.AddPair('unitsNotFound', JLost);

        { Folders --apply --to library actually added; present only for that run. }
        if AArgs.Apply and (ApplyTo = RECONCILE_FIX_LIBRARY) then
        begin
          var JLib: TJSONArray:= TJSONArray.Create;
          for var LPath in LibAdded do JLib.Add(LPath);
          JRoot.AddPair('libraryFolders', JLib);
        end;

        { Closure entries reported as MISSING but refused by the write (today,
          $I includes). Present only when --apply actually refused something,
          so the document's shape does not change for existing callers -- the
          same rule `unmatched` below follows. A caller diffing the `missing`
          count against `edited` needs this to explain the difference. }
        if Length(AppRes.Refused) > 0 then
        begin
          var JRef: TJSONArray:= TJSONArray.Create;
          for var RPath in AppRes.Refused do JRef.Add(RPath);
          JRoot.AddPair('refused', JRef);
        end;

        { --only names that matched nothing. Present only when --only was given,
          so the document's shape does not change for existing callers. This is
          the machine-readable half of the stderr notice: a caller reading only
          stdout still learns that its selection contained a typo, rather than
          seeing a short 'missing' list and concluding the project is clean. }
        if Assigned(Unmatched) and (Unmatched.Count > 0) then
        begin
          var JUnm: TJSONArray:= TJSONArray.Create;
          for var UName in Unmatched do JUnm.Add(UName);
          JRoot.AddPair('unmatched', JUnm);
        end;

        JExtra:= TJSONArray.Create;
        for Item in RR.Extra do
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('unit'   , Item.UnitName);
          JObj.AddPair('file'   , Item.FilePath);
          JObj.AddPair('relPath', Item.RelPath );
          JObj.AddPair('usedBy' , Item.UsedBy  );
          JExtra.AddElement(JObj);
        end;
        JRoot.AddPair('extra', JExtra);

        JStale:= TJSONArray.Create;
        for Item in RR.Stale do
        begin
          JObj:= TJSONObject.Create;
          JObj.AddPair('unit'   , Item.UnitName);
          JObj.AddPair('file'   , Item.FilePath);
          JObj.AddPair('relPath', Item.RelPath );
          JObj.AddPair('usedBy' , Item.UsedBy  );
          JObj.AddPair('reason' , Item.StaleReason);  // 1.66 TAILS166: which pattern matched, and its source
          JStale.AddElement(JObj);
        end;
        JRoot.AddPair('stale', JStale);

        { THE OUTCOME, NOT THE FLAG. Always present, including on a dry run,
          where it is false: exit 0 covered BOTH "applied" and "nothing to
          do", so a caller reading only the document could not tell a
          successful write from a project that needed none.

          Always-present rather than emitted-only-when-true, because an
          absent key is exactly what a caller mis-reads: `@($null).Count` is
          1 in PowerShell, so a missing field can measure as one entry. }
        JRoot.AddPair('applied', TJSONBool.Create(AppRes.Applied));

        { The paths, present only when --apply was actually passed -- a dry
          run has nothing to say about them and the shape stays as it was
          for every existing dry-run caller.

          BACKUPS AND EDITED ARE SEPARATE ON PURPOSE. A .bak is taken before
          the edit is attempted and both editors are idempotent, so a run can
          leave a backup on disk having changed nothing. A caller offering
          "revert" must key on `backups`; one reporting "N units added"
          must key on `edited`. Collapsing them into one field is what would
          make a revert button appear for a write that never happened. }
        if AArgs.Apply then
        begin
          var JBak: TJSONArray:= TJSONArray.Create;
          for var BPath in AppRes.Backups do JBak.Add(BPath);
          JRoot.AddPair('backups', JBak);

          var JEd: TJSONArray:= TJSONArray.Create;
          for var EPath in AppRes.Edited do JEd.Add(EPath);
          JRoot.AddPair('edited', JEd);
        end;

        // Coherence summary (only when --db ran the phase) -- same JRoot so
        // stdout stays ONE valid JSON object.
        if HaveCoh then
        begin
          JCoh:= TJSONObject.Create;
          JCoh.AddPair('members'   , TJSONNumber.Create(CohMembers));
          JCoh.AddPair('incoherent', TJSONNumber.Create(CohIncoher));
          { Added ALONGSIDE `incoherent`, which stays as the sum: the --json
            contract is one valid object on stdout and existing keys are
            load-bearing. }
          JCoh.AddPair('notIndexed'  , TJSONNumber.Create(CohNotIdx));
          JCoh.AddPair('indexStale'  , TJSONNumber.Create(CohIdxStale));
          JCoh.AddPair('compileStale', TJSONNumber.Create(CohCompStale));
          JCoh.AddPair('scanned'   , TJSONNumber.Create(CohScanned));
          JCoh.AddPair('recompiled', TJSONBool.Create(CohRecomp));
          JRoot.AddPair('coherence', JCoh);
        end;

        Writeln(JsonDocText(JRoot));
      finally
        JRoot.Free;
      end; // try

      { The write already happened above. Commentary only, and to stderr so
        stdout stays one JSON object -- the document itself carries
        `applied`, `backups` and `edited`. }
      if AArgs.Apply then
        if AppRes.Applied and (ApplyTo = RECONCILE_FIX_LIBRARY) then
          Writeln(ErrOutput, Format('Applied: %d folder(s) added to the library include of %d manifest file(s) (%d .bak backup(s) written).', [Length(LibAdded), Length(AppRes.Edited), Length(AppRes.Backups)]))
        else if AppRes.Applied then Writeln(ErrOutput, Format('Applied: Missing units added to %d project file(s) (%d .bak backup(s) written).', [Length(AppRes.Edited), Length(AppRes.Backups)]))
        else                   Writeln(ErrOutput, ReconcileNothingWrittenReason(AppRes, ApplyTo));
      { Named, not silent. Without this the reported MISSING count and the
        written count differ with no stated reason. }
      if AArgs.Apply and (Length(AppRes.Refused) > 0) then
        for var RPath in AppRes.Refused do
          Writeln(ErrOutput, 'Refused: ' + RPath + ' -- an {$I} include is not a unit and cannot be a project member.');
    end // if
    else
    begin
      // Text report.
      Writeln(Format('MISSING (%d) - used but neither listed nor in the library (fix: --apply adds to the project, --apply --to library adds the folder to the library):', [Length(RR.Missing)]));
      for Item in RR.Missing do
      begin
        { THIS LIST IS THE REVIEW SURFACE -- it is what a human reads to choose
          --only names -- so an entry --apply will refuse must say so HERE, not
          only after the write. The header's "will be added" is not true of a
          $I include, and an unmarked include is exactly the name someone
          would hand to --only and then wonder why nothing happened. }
        var NotAUnit: string;
        if not SameText(TPath.GetExtension(Item.FilePath), '.pas') then
          NotAUnit:= '   [not a unit -- refused by --apply]'
        else if ReconcileSuggestedFix(Own, Item) = RECONCILE_FIX_LIBRARY then
          NotAUnit:= '   [third-party -> library: --apply --to library]'
        else
          NotAUnit:= '   [project unit -> --apply]';
        if Item.UsedBy <> '' then Writeln(Format('  %s -> %s   (used by %s)%s', [Item.UnitName, Item.RelPath, Item.UsedBy, NotAUnit]))
        else Writeln(Format('  %s -> %s%s', [Item.UnitName, Item.RelPath, NotAUnit]));
      end;

      if NotFound <> nil then
      begin
        Writeln(Format('NOT FOUND (%d) - listed, but there is no such file (correct the path or remove the unit):', [Length(NotFound)]));
        for var Lost: TListedUnit in NotFound do Writeln('  ' + MissingUnitLine(Lost));
      end;

      Writeln(Format('EXTRA (%d) - listed but never reached via uses (review):', [Length(RR.Extra)]));
      for Item in RR.Extra do Writeln(Format('  %s -> %s', [Item.UnitName, Item.RelPath]));

      Writeln(Format('STALE (%d) - used but looks stale (investigate):', [Length(RR.Stale)]));
      for Item in RR.Stale do
      begin
        // 1.66 TAILS166: name the matched pattern; an indexes.exclude glob may be wider than the user meant
        var Why:= if Item.StaleReason <> '' then '   [' + Item.StaleReason + ']' else '';
        if Item.UsedBy <> '' then Writeln(Format('  %s -> %s   (used by %s)%s', [Item.UnitName, Item.RelPath, Item.UsedBy, Why]))
        else Writeln(Format('  %s -> %s%s', [Item.UnitName, Item.RelPath, Why]));
      end;

      { T-22: the two fixes as commands, each pre-narrowed to the units the
        judgement assigns it -- what a reviewer copies, not what they retype. }
      WriteReconcileSuggestedFixes(ProjectFile, Own, RR);

      Writeln('Run a full project build to verify after --apply.');

      // Coherence summary line (only when --db ran the phase).
      if HaveCoh then
      begin
        Writeln(Format('coherence: members=%d incoherent=%d '
                     + '(notIndexed=%d indexStale=%d compileStale=%d) '
                     + 'scanned=%d recompiled=%s',
          [CohMembers, CohIncoher, CohNotIdx, CohIdxStale, CohCompStale,
           CohScanned, IfThen(CohRecomp, 'true', 'false')]));
        if (CohCompStale > 0) and (CohNotIdx = 0) and (CohIdxStale = 0) then
          Writeln('           (compile-stale only: every member is indexed and fresh. '
                + 'A full reindex resets compile-freshness, so this is expected '
                + 'straight after one.)');
      end;

      { --apply already wrote (above). Report WHAT HAPPENED, not what was
        asked for: the old unconditional line claimed units had been added to
        both project files even when Missing was empty, when the .dpr had no
        uses clause to splice into, or when every DCCReference was already
        present -- three no-ops that read as a successful write. }
      if AArgs.Apply then
      begin
        if AppRes.Applied then
          for var EPath in AppRes.Edited do Writeln('Applied: updated ' + EPath)
        else Writeln(ReconcileNothingWrittenReason(AppRes, ApplyTo));
        { Named, not silent -- see the JSON arm. }
        for var RPath in AppRes.Refused do
          Writeln('Refused: ' + RPath + ' -- an {$I} include is not a unit and cannot be a project member.');
        { Backups are listed WHETHER OR NOT anything was edited. They are taken
          before the edit is attempted, so a no-op run still leaves .bak files
          beside the project; not naming them left the user with unexplained
          files and no idea which run made them. }
        for var BPath in AppRes.Backups do Writeln('Backup:  ' + BPath);
      end;
    end; // else
  finally
    Reconciler.Free;
    Unmatched.Free; { nil unless --only was passed; Free on nil is a no-op }
  end; // try

  Result:= 0;
end; // function

end.
