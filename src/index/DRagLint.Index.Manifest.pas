unit DRagLint.Index.Manifest;

/// <summary>Manifest config types: load / merge (global + local) / validate / save
/// for the drag-lint named-database index manifest (.drag-lint.json).</summary>
/// <remarks>
/// Config discovery:
///   1. Global config: &lt;EngineDir&gt;\drag-lint.json (beside the EXE).
///   2. Local override: .drag-lint.json found by walking AStartDir up to the root.
/// Merge rules: local settings / docs scalars override global ONLY when they are
/// present in the local file. The "indexes" block (outDir, exclude, sections) is
/// never merged (1.67 MANIFEST-SAFE): a local file that declares one replaces the
/// global block whole; a local file without one leaves the global block as it is.
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.
/// </remarks>

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  , DRagLint.Core.Model      // dl:unit DRagLint.Core.Model accepted -- TDocHandlesOptions (the docs.dialog_routines / max_handles knob) and drag_home_dir travel with the manifest that names them
  ;

type
  /// <summary>Governs how projects are partitioned when building indexes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: Config.SettingsFrame.TSettingsFrame.ProjectsIndexingStr (Config.SettingsFrame.pas), Config.SettingsFrame.TSettingsFrame.StrToProjectsIndexing (Config.SettingsFrame.pas), declaration (Config.SettingsFrame.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ParseProjectsIndexing (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ProjectsIndexingToStr (DRagLint.Index.Manifest.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProjectsIndexing = (piPerProject, piPerGroup, piSingle);

  /// <summary>Top-level settings block from the drag-lint manifest.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: Config.MainForm.TMainForm.LoadManifest (Config.MainForm.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TIndexSettings.Defaults (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
  /// <para>Used in units: Config.MainForm, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Index.Manifest</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexSettings = record
    /// <summary>How project folders map to index DBs.</summary>
    CurrentProjectsIndexing: TProjectsIndexing;
    /// <summary>Default platform token used for {platform} expansion and DB selection.</summary>
    DefaultPlatform: string;
    /// <summary>Maximum DB file size (MB) before the 32-bit engine emits a warning.</summary>
    SizeGuardMB: Integer;
    /// <summary>Path to the drag-lint engine EXE, or 'auto' to locate beside the current EXE.</summary>
    EnginePath: string;
    /// <summary>Maximum parallel index jobs. 0 = auto (min(CpuCount, sectionCount)).</summary>
    MaxJobs: Integer;
    /// <summary>Maximum file size in KB that the indexer will hand to the
    /// tree-sitter parser. Files exceeding this threshold are skipped with a
    /// SKIP warning. 0 is normalised to 2048 (the safe default).
    /// Override via CLI: --max-file-kb N (0 = unlimited).</summary>
    MaxParseFileKB: Integer;
    /// <summary>1.67 COND-SEL: settings.conditionalCopies -- 'auto' lets
    /// `index --project` copy a library unit into the project index when the
    /// project's defines select different code in it; 'off' never copies. ''
    /// (key absent) = the engine default (DRagLint.Project.CondSelect).</summary>
    ConditionalCopies: string;
    /// <summary>1.70: settings.ignoreLocalConfig -- the engine reads no .drag-lint.json found by walking up
    /// from the working folder. Carried so a Save does not drop it.</summary>
    IgnoreLocalConfig: Boolean;
    /// <summary>1.70: settings.studio -- the library Studio (BDS key) for every project; '' = not set.
    /// Carried so a Save does not drop it.</summary>
    Studio: string;
    /// <summary>2.2 (G15B): settings.rationaleMask -- False writes the text of `graph` rationale notes as it is in the source; True (the default) masks secret-looking tokens. The flag --no-rationale-mask has the same effect for one run.</summary>
    RationaleMask: Boolean;
    /// <summary>Returns a record with all fields set to their documented defaults.</summary>
    /// <returns><!-- drag-lint:auto -->TIndexSettings -- Observed:
    /// Default(TIndexSettings).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Defaults: TIndexSettings; static;
  end; // record

  /// <summary>Doc-generation settings, parsed from the manifest 'docs' object.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Manifest.pas) ?, DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TDocSettings.Defaults (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.Index.Manifest</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDocSettings = record
    /// <summary>Max distinct return cases enumerated in a generated &lt;returns&gt;
    /// (the "Observed: ..." list). Default 20. 0 or negative disables enumeration
    /// (bare TODO only).</summary>
    MaxReturnCases: Integer;
    /// <summary>Max distinct callers listed on the generated "Called from:" line
    /// (v(ADP1 T1)). Default 5. Callers beyond the cap are summarised as a
    /// trailing "(+N more)" (RenderFactsBlock); the true count is unaffected.
    /// 0 or negative shows no callers (still counted in the "(+N more)" total).</summary>
    MaxCallers: Integer;
    /// <summary>ADP1 T2: threshold (impl body line count, ImplEndLine -
    /// ImplStartLine) at or under which a Get*/Set* method is treated as a
    /// TRIVIAL property accessor and SKIPPED by the batch document verbs
    /// (document --unit/--project, document-all). Default 2. UNLIKE
    /// MaxReturnCases/MaxCallers, this filter is ON BY DEFAULT -- the default
    /// lives in code (TDocSettings.Defaults), and an absent
    /// docs.accessor_trivial_max_lines key does NOT disable the filter, it
    /// just leaves the threshold at 2. --include-accessors (CLI) disables the
    /// filter outright for one run, independent of this threshold. document
    /// --qname (single-symbol) is never filtered by this setting.</summary>
    AccessorTrivialMaxLines: Integer;
    /// <summary>v(ADP2 T3): the McCabe cyclomatic complexity at or above which
    /// a generated DocInsight comment's managed block gets a 'Complexity: N
    /// (cyclomatic), M lines' line (RenderFactsBlock). Default 10. Applied at
    /// RENDER time (see RenderFactsBlock's remarks), NOT at index time -- the
    /// raw Cyclomatic/BodyLoc values are always computed and stored for every
    /// analyzed routine, so changing this threshold takes effect on the very
    /// next `document` run with no reindex required.</summary>
    ComplexityMin: Integer;
    /// <summary>The 'Catches:' fact knob (docs.dialog_routines / docs.max_handles):
    /// which routines count as showing a dialog in an exception handler, and the
    /// cap on rendered entries. An absent dialog_routines key means the built-in
    /// VCL four (TDocHandlesOptions.Defaults); an explicit [] means NONE, which is
    /// the feature's off switch. Applied at doc time like ComplexityMin -- no
    /// reindex is needed for a change to take effect.</summary>
    Handles: TDocHandlesOptions;
    /// <summary>Record with all fields at documented defaults (MaxReturnCases=20, MaxCallers=5, AccessorTrivialMaxLines=2, ComplexityMin=10, Handles=TDocHandlesOptions.Defaults).</summary>
    /// <returns><!-- drag-lint:auto -->TDocSettings -- Observed: Default(TDocSettings).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Model.TDocHandlesOptions.Defaults</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Model.TDocHandlesOptions.Defaults"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Defaults: TDocSettings; static;
  end; // record

  /// <summary>Which top-level settings keys were explicitly present in a parsed JSON block.
  /// Used by the merge logic to distinguish "absent" (keep global) from "present but default".</summary>
  /// <param name="skCurrentProjectsIndexing"><!-- drag-lint:auto --></param>
  /// <param name="skDefaultPlatform"><!-- drag-lint:auto --></param>
  /// <param name="skSizeGuardMB"><!-- drag-lint:auto --></param>
  /// <param name="skEnginePath"><!-- drag-lint:auto --></param>
  /// <param name="skMaxJobs"><!-- drag-lint:auto --></param>
  /// <param name="skMaxParseFileKB"><!-- drag-lint:auto --></param>
  /// <param name="skMaxReturnCases"><!-- drag-lint:auto --></param>
  /// <param name="skMaxCallers"><!-- drag-lint:auto --></param>
  /// <param name="skAccessorTrivialMaxLines"><!-- drag-lint:auto --></param>
  /// <param name="skComplexityMin"><!-- drag-lint:auto --></param>
  /// <param name="skDialogRoutines">docs.dialog_routines was present (an explicit [] counts as present -- it is the off switch).</param>
  /// <param name="skMaxHandles">docs.max_handles was present.</param>
  /// <param name="skConditionalCopies"><!-- drag-lint:auto --></param>
  /// <param name="skIndexes">The "indexes" block was present (1.67 MANIFEST-SAFE: a local file
  /// that has one replaces the global indexes block WHOLE in TManifestIO.Load).</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Manifest.pas), DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseText (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas) (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSettingsKeySet = set of ( skCurrentProjectsIndexing, skDefaultPlatform, skSizeGuardMB, skEnginePath, skMaxJobs, skMaxParseFileKB, skMaxReturnCases, skMaxCallers, skAccessorTrivialMaxLines, skComplexityMin, skDialogRoutines, skMaxHandles, skConditionalCopies, skRationaleMask, skIndexes );

  /// <summary>Describes one named index section within the manifest.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.CLI.ConsumerDbs.ChooseLibrarySections (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.DetectPlatformFromDproj (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.DropNewLibraries (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.IsLibrarySection (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.LibraryFileOf (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.NewLibraryOf (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.OfferedPlatforms (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestExcludesFor (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionLibraryResolve (DRagLint.CLI.IndexRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionsOnDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ResolveIndexDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestSectionDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.LibraryDbForPlatform (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas) ?, [drag-lint]DRagLint.CLI.Sbom.DefaultLibraryDb (DRagLint.CLI.Sbom.pas) ?, [drag-lint]DRagLint.CLI.Support.ManifestLibraryIncludeRoots (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.Index.Coverage.ComputeCoverage (DRagLint.Index.Coverage.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ExpandSectionDb (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ParseSection (DRagLint.Index.Manifest.pas),
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveFolderDb (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveProjectDb (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.SectionProjectFile (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TIndexManifest.FindSection (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ToJson (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Validate (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Plan.BuildFilter (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.ClassifyMode (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas),
  /// [drag-lint]DRagLint.Index.Plan.ResolveRoots (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.OwnerOf (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: Config.IndexesFrame, [drag-lint]DRagLint.CLI.ConsumerDbs, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RenewHint, [drag-lint]DRagLint.CLI.Sbom, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Index.Coverage, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest, [drag-lint]DRagLint.Index.Plan, [drag-lint]DRagLint.Lint.SchemaRules, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexSection = record
    /// <summary>Unique human-readable name used to identify and reference this section.</summary>
    Name: string;
    /// <summary>Output SQLite file. May be empty (default: &lt;OutDir&gt;\&lt;Name&gt;.sqlite),
    /// a bare filename, or a template containing '{platform}'.</summary>
    Db: string;
    /// <summary>Data source: '' = include-list (folder tree); 'registry-libraries' = Delphi registry paths.</summary>
    Source: string;
    /// <summary>Platform tokens this section targets. ['*'] means all known platforms.</summary>
    Platforms: TArray<string>;
    /// <summary>Folder paths or .dpr/.dproj files to index. Relative to RootDir.</summary>
    Include: TArray<string>;
    /// <summary>Per-section glob patterns whose matches are excluded from the walk.</summary>
    Exclude: TArray<string>;
    /// <summary>If non-empty, only files matching one of these globs are indexed.</summary>
    IncludeOnly: TArray<string>;
    /// <summary>When True, .gitignore / .hgignore files found during the walk are honoured.</summary>
    UseIgnoreFiles: Boolean;
    /// <summary>Section names (or '*' for all) whose resolved roots are treated as
    /// already-indexed and excluded from this section's walk (deduplication).</summary>
    DedupAgainst: TArray<string>;
    /// <summary>When True and Source='', only MS*.SQL files pass the SQL file gate.</summary>
    /// <remarks>Applies to folder-tree (non-library) sections only; ignored when Source='registry-libraries'.</remarks>
    SqlOnlyMS: Boolean;
    /// <summary>Item 4 (untypable receivers), manifest key "libraryResolve". When True,
    /// `index --all` / `index --project` open the platform library index READ-ONLY as an
    /// extra store for this section's call-resolve pass, so value receivers typed by name
    /// bind to refs.external_target. Default False: the 2026-10-25 no-attach ruling stands
    /// unless the manifest opts in. Ignored for library sections (a library never resolves
    /// against itself).</summary>
    LibraryResolve: Boolean;
    /// <summary>"libraryResolve" given as a string: the name of the manifest section whose index is the library, or the path of that
    /// index; '' when the key is true, false or absent. LibraryResolve is True whenever the key is a string.</summary>
    /// <remarks>Turned into a file by NamedLibraryDb.</remarks>
    LibraryResolveName: string;
    /// <summary>Manifest key "studio" (COND-LIBVER): the BDS key ('23.0') of the RAD Studio
    /// a library section targets; '' = the default Studio. Names the {compiler} label of
    /// the section's db template (23.0 -> D12). Ignored by non-library sections.</summary>
    Studio: string;
    /// <summary>Manifest key "targetCompiler" (2.11): the Delphi a library section is of, as --target-compiler takes it ('5').
    /// Only projects of that Delphi read the section, and before every other one; '' = for all others.</summary>
    /// <remarks>Such an index is built by hand (index &lt;source folder&gt; --target-compiler 5): `index --all` leaves it alone,
    /// because the registry names no library path for it.</remarks>
    TargetCompiler: string;
    /// <summary>Manifest key "defines" (2.14): conditional symbols the files of a library or folder section are read with, as NAME or
    /// NAME=number, beside those of the compiler. Example: a library that is compiled only with its own symbol.</summary>
    /// <remarks>Not for a project section: its project file names the symbols (a run says so). Another list reads every file of the section again.</remarks>
    Defines: TArray<string>;
  end; // record

  /// <summary>A named set of sections that one question can be asked over: a client, its server and their tools.</summary>
  /// <remarks>Manifest key "indexes.groups": {"app": ["Client", "Server"]}. A name that is no section is kept: the question that reads
  /// the group says so (DRagLint.Index.ProjectGroup), and indexing is not stopped by it.</remarks>
  TIndexGroup = record
    /// <summary>The name `--group` takes.</summary>
    Name: string;
    /// <summary>Section names.</summary>
    Sections: TArray<string>;
  end;

  /// <summary>A set of constants by which two programs talk: one sends a value, the other acts on it.</summary>
  /// <remarks>Manifest key "indexes.protocols": [{"name": "commands", "values": "uProtocol.TCommand", "transport": "named pipe", "send": ["TChannel.Send"]}].
  /// The engine cannot see that two programs are connected: the entry says so.</remarks>
  TIndexProtocol = record
    /// <summary>What the answers call it; Values when the entry has no name.</summary>
    Name: string;
    /// <summary>An enum (Unit.TType), or the constants of a unit whose names begin alike (Unit.PREFIX*).</summary>
    Values: string;
    /// <summary>How the value travels, in the user's words; printed with each link.</summary>
    Transport: string;
    /// <summary>Routines that send, as TClass.Method or a full name; empty = every call that takes the value counts.</summary>
    Send: TArray<string>;
  end;

  /// <summary>Complete parsed and merged manifest for a drag-lint installation.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Common.pas) ?, [drag-lint]declaration (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Index.Coverage.pas), [drag-lint]declaration (DRagLint.Index.DbSelect.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas), [drag-lint]declaration (DRagLint.Index.Plan.pas), [drag-lint]declaration (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]declaration (DRagLint.Project.DefineProfile.pas), [drag-lint]declaration (DRagLint.Query.BorderCandidates.pas) ?, [drag-lint]declaration (DRagLint.Query.BorderLinks.pas) ?, [drag-lint]declaration (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.CLI.CodeMap.DbProblem (DRagLint.CLI.CodeMap.pas), [drag-lint]DRagLint.CLI.Common.LibrarySectionDbs (DRagLint.CLI.Common.pas) ?,
  /// [drag-lint]DRagLint.CLI.Common.ResolveOwnProjectDb (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ChooseLibrarySections (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.DetectPlatformFromDproj (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.DropNewLibraries (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.IndexOfRun (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.LibraryFileOf (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.LoadManifestForProject (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ManifestNoteDbs (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.NewLibraryOf (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.OfferedPlatforms (DRagLint.CLI.ConsumerDbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.ConsumerDbs.ReadPlatformFor (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas) ?, [drag-lint]DRagLint.CLI.CycleOwners.OtherProjectsOf (DRagLint.CLI.CycleOwners.pas) ?, [drag-lint]DRagLint.CLI.DataModule.ResolveDb (DRagLint.CLI.DataModule.pas), [drag-lint]DRagLint.CLI.DocVerbs.LoadDocAccessorMaxLines (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.Explorer.ResolveDb (DRagLint.CLI.Explorer.pas), [drag-lint]DRagLint.CLI.FormProject.TFormProject.Locate (DRagLint.CLI.FormProject.pas), [drag-lint]DRagLint.CLI.GroupQuery.DoBorderLinks (DRagLint.CLI.GroupQuery.pas), [drag-lint]DRagLint.CLI.GroupQuery.GroupOfArgs (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.GroupQuery.ListCandidates (DRagLint.CLI.GroupQuery.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.LibrarySectionRoots (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestExcludesFor (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionLibraryResolve (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionsOnDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ManifestWriteRefused (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PlanToJson (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ProjectRunPeers (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ResolveIndexDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ResolveProjectWriteDbIn (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.UnitNotInLibraryFindings (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ContextDefaultLibraryDb (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestCoverage (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDbSelect (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestMerge (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestMerge.SectionNames (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas),
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestSectionDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.LibraryDbForPlatform (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.MissingDbBuildCommand (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ResolveCompileCheckDb (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFile (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.ResolveFrameworkContextDb (DRagLint.CLI.QueryVerbs.pas) ?, [drag-lint]DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas) ?, [drag-lint]DRagLint.CLI.RepoEnumCand.ResolveDbs (DRagLint.CLI.RepoEnumCand.pas) ?, [drag-lint]DRagLint.CLI.RepoEnumGen.ResolveDbs (DRagLint.CLI.RepoEnumGen.pas) ?,
  /// [drag-lint]DRagLint.CLI.RepoFib.ResolveFibDb (DRagLint.CLI.RepoFib.pas) ?, [drag-lint]DRagLint.CLI.RepoFieldUsage.ResolveUsageDb (DRagLint.CLI.RepoFieldUsage.pas) ?, [drag-lint]DRagLint.CLI.Sbom.DefaultLibraryDb (DRagLint.CLI.Sbom.pas) ?, [drag-lint]DRagLint.CLI.Sbom.Execute (DRagLint.CLI.Sbom.pas) ?, [drag-lint]DRagLint.CLI.Sbom.LoadLibraries (DRagLint.CLI.Sbom.pas) ?, [drag-lint]DRagLint.CLI.Sbom.LoadManifest (DRagLint.CLI.Sbom.pas), [drag-lint]DRagLint.CLI.Sbom.ResolveProjectIndex (DRagLint.CLI.Sbom.pas) ?, [drag-lint]DRagLint.CLI.Site.ResolveDb (DRagLint.CLI.Site.pas), [drag-lint]DRagLint.CLI.Support.LoadDocMaxCallers (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.LoadDocMaxReturnCases (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.ManifestLibraryIncludeRoots (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Support.ManifestProjectFileForDb (DRagLint.CLI.Support.pas) ?,
  /// [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas), [drag-lint]DRagLint.CLI.Workspace.WorkspaceEntryDb (DRagLint.CLI.Workspace.pas), [drag-lint]DRagLint.Index.Coverage.ComputeCoverage (DRagLint.Index.Coverage.pas) ?, [drag-lint]DRagLint.Index.DbSelect.TDbSelect.Resolve (DRagLint.Index.DbSelect.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ExpandSectionDb (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocComplexityMin (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.MergeEdits (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveFolderDb (DRagLint.Index.Manifest.pas) ?,
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveProjectDb (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveReadDbs (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.SectionProjectFile (DRagLint.Index.Manifest.pas) ?, [drag-lint]DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), [dclDragLintWizard]DRagLint.Index.Manifest.TManifestIO.Load.MergeSections (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ParseText (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Save (DRagLint.Index.Manifest.pas),
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.SaveEdits (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ToJson (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Validate (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.Plan.BuildFilter (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.AddLibraries (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.AddProjectFile (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.GroupOfIndex (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.LoadGroupManifest (DRagLint.Index.ProjectGroup.pas),
  /// [drag-lint]DRagLint.Index.ProjectGroup.ResolveProjectGroup (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.UnknownGroupText (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallView.BorderResult (DRagLint.LSP.Feature.CallView.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallView.GroupNameOf (DRagLint.LSP.Feature.CallView.pas) ?, [drag-lint]DRagLint.LSP.Feature.CallView.GroupResult (DRagLint.LSP.Feature.CallView.pas) ?, [drag-lint]DRagLint.LSP.Server.PrivateEngineOutDir (DRagLint.LSP.Server.pas) ?, [drag-lint]DRagLint.MCP.CliTools.ReadLibraries (DRagLint.MCP.CliTools.pas) ?, [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestDbForFile (DragLint.Plugin.DbResolver.pas) ?, [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestDbForProject (DragLint.Plugin.DbResolver.pas) ?,
  /// [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestReadDbs (DragLint.Plugin.DbResolver.pas) ?, [dclDragLintWizard]DragLint.Plugin.DbResolver.TryLoadManifest (DragLint.Plugin.DbResolver.pas), [drag-lint]DRagLint.Project.DefineProfile.DprojForFileWith (DRagLint.Project.DefineProfile.pas), [drag-lint]DRagLint.Project.DefineProfile.LoadManifestSafe (DRagLint.Project.DefineProfile.pas), [drag-lint]DRagLint.Query.BorderCandidates.CandidateOf (DRagLint.Query.BorderCandidates.pas) ?, [drag-lint]DRagLint.Query.BorderCandidates.FindBorderCandidates (DRagLint.Query.BorderCandidates.pas) ?, [drag-lint]DRagLint.Query.BorderLinks.BorderProtocolsFor (DRagLint.Query.BorderLinks.pas) ?, [drag-lint]DRagLint.Query.GroupMcp.GroupToolText (DRagLint.Query.GroupMcp.pas) ?, [drag-lint]DRagLint.Query.UsageScope.GroupMemberDb (DRagLint.Query.UsageScope.pas) ?, [drag-lint]DRagLint.Query.UsageScope.UsageScopeDbs (DRagLint.Query.UsageScope.pas),
  /// [drag-lint]DRagLint.Refactor.MultiProjectRename.FindRenameOwners (DRagLint.Refactor.MultiProjectRename.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.OwnerOf (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: Config.MainForm, [drag-lint]DRagLint.CLI.CodeMap, [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.ConsumerDbs, [drag-lint]DRagLint.CLI.CycleOwners, [drag-lint]DRagLint.CLI.DataModule, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Explorer, [drag-lint]DRagLint.CLI.FormProject, [drag-lint]DRagLint.CLI.GroupQuery, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.MigrateDbs, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.RenewHint, [drag-lint]DRagLint.CLI.RepoEnumCand, [drag-lint]DRagLint.CLI.RepoEnumGen, [drag-lint]DRagLint.CLI.RepoFib, [drag-lint]DRagLint.CLI.RepoFieldUsage, [drag-lint]DRagLint.CLI.Sbom, [drag-lint]DRagLint.CLI.Site, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.CLI.Workspace, [drag-lint]DRagLint.Index.Coverage, [drag-lint]DRagLint.Index.DbSelect,
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest, [drag-lint]DRagLint.Index.ManifestWrite, [drag-lint]DRagLint.Index.Plan, [drag-lint]DRagLint.Index.ProjectGroup, [drag-lint]DRagLint.Lint.SchemaRules, [drag-lint]DRagLint.LSP.Feature.CallView, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.CliTools, [dclDragLintWizard]DragLint.Plugin.DbResolver, [drag-lint]DRagLint.Project.DefineProfile, [drag-lint]DRagLint.Query.BorderCandidates, [drag-lint]DRagLint.Query.BorderLinks, [drag-lint]DRagLint.Query.GroupMcp, [drag-lint]DRagLint.Query.UsageScope, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexManifest = record
    /// <summary>Absolute directory of the resolved config file (used to expand relative paths).</summary>
    RootDir: string;
    /// <summary>Directory where output SQLite DBs are written. Relative to RootDir.</summary>
    OutDir: string;
    /// <summary>Glob patterns applied to every section's walk before section-level excludes.
    /// During merge, local global-excludes are ADDITIVE to global ones (appended after).</summary>
    GlobalExclude: TArray<string>;
    /// <summary>Settings block parsed from the 'settings' key.</summary>
    Settings: TIndexSettings;
    /// <summary>1.70: the top-level "isolated": true flag (the engine reads no shared configuration).
    /// Carried so a Save does not drop it.</summary>
    Isolated: Boolean;
    /// <summary>Doc-generation settings parsed from the 'docs' key.</summary>
    Docs: TDocSettings;
    /// <summary>Ordered list of index sections.</summary>
    Sections: TArray<TIndexSection>;
    /// <summary>The named project groups, in file order. They belong to the "indexes" block and come from the same file as Sections.</summary>
    Groups: TArray<TIndexGroup>;
    /// <summary>The declared protocols, in file order; from the same file as Groups.</summary>
    Protocols: TArray<TIndexProtocol>;
    /// <summary>Why TManifestIO.Load could not parse a config file it found, as
    /// '&lt;file&gt;: &lt;message&gt;' (several joined by '; '); '' when every file
    /// it found parsed. Never set by ParseText/ParseTextEx, which raise instead.</summary>
    /// <remarks>Load keeps going past a bad file (the manifest then holds only
    /// what DID parse) so a READ verb can still answer; a WRITE verb must test
    /// this and refuse, because a bad local file leaves the global manifest in
    /// force and a bad global leaves no sections at all.</remarks>
    LoadError: string;
    /// <summary>Returns True and populates ASection if a section named AName exists (case-insensitive).</summary>
    /// <param name="AName">Section name to look up.</param>
    /// <param name="ASection">Receives a copy of the matched section.</param>
    /// <returns>True if found; False otherwise.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Index.Manifest.TManifestIO.Validate (DRagLint.Index.Manifest.pas), DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas), DRagLint.Refactor.MultiProjectRename.OwnerOf (DRagLint.Refactor.MultiProjectRename.pas)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: Sections</para>
    /// <para>Mutates: ASection (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindSection(const AName: string; out ASection: TIndexSection): Boolean;
  end; // record

  /// <summary>A manifest's JSON is not valid, or a key holds the wrong JSON type.</summary>
  /// <remarks>
  /// The message names the key PATH and both types, e.g.
  /// 'indexes: expected object, got array' or
  /// 'indexes.sections[1].sqlOnlyMS: expected boolean, got string'; unparseable
  /// text reads '(root): not valid JSON -- &lt;parser detail&gt;'. Raised by
  /// TManifestIO.ParseText / ParseTextEx; TManifestIO.Load catches it and
  /// records it in TIndexManifest.LoadError.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.GetTyped (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.MergeEdits (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ParseManifestRoot (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.Index.Manifest</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EManifestError = class(Exception);

  /// <summary>Which rung of the engine-level manifest lookup answered.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Manifest.pas), DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TInstalledLayout.OriginName (DRagLint.Index.Manifest.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TManifestOrigin = (moExplicit, moAppData, moExeDir);

  /// <summary>The engine-level manifest file one process resolved: read and write agree
  /// because both ask <see cref="TInstalledLayout.ManifestLocation"/>.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard]declaration (DragLint.Plugin.ManifestPaths.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation (DRagLint.Index.Manifest.pas) ?, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.ResolveManifest (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.PipeMod.Registry.PmEngineManifestPath (DRagLint.PipeMod.Registry.pas) ?, [dclDragLintWizard]DragLint.Plugin.DbResolver.TryLoadManifest (DragLint.Plugin.DbResolver.pas) ?, [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginManifestIn (DragLint.Plugin.ManifestPaths.pas) ?, [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.LoadContractGlobs (DRagLint.V152.ATLA.Support.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest, [drag-lint]DRagLint.PipeMod.Registry, [dclDragLintWizard]DragLint.Plugin.DbResolver, [dclDragLintWizard]DragLint.Plugin.ManifestPaths, [drag-lint]DRagLint.V152.ATLA.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TManifestLocation = record
    /// <summary>Full path of the file; it need not exist (see Exists).</summary>
    Path: string;
    /// <summary>Folder relative paths in the file resolve against: the folder it was
    /// FOUND in. For moExeDir this is the engine dir string the caller passed.</summary>
    RootDir: string;
    /// <summary>The rung that answered.</summary>
    Origin: TManifestOrigin;
    /// <summary>True when Path exists on disk at resolve time.</summary>
    Exists: Boolean;
  end;

  /// <summary>Path resolution of installed layout v2, phase 1
  /// (docs\superpowers\specs\2026-11-06-installed-layout-v2.md). It only answers paths:
  /// it creates, moves and renames nothing.</summary>
  /// <remarks>
  /// The layout is ON by default since 2.1 (phase 5); DRAGLINT_LAYOUT=v1, or any value other
  /// than v2, keeps the flat v1 layout. The explicit manifest
  /// (DRAGLINT_MANIFEST, set by --manifest) is honoured in BOTH layouts: an explicit request
  /// that was silently ignored would load the real manifest, the failure it exists to stop.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.ApplyManifestSwitch (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas), [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestMerge (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.IsIsolated (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas),
  /// [drag-lint]DRagLint.Index.Manifest.TManifestIO.MachineManifestPaths (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.NoManifestNote (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.FindManifestCopies (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.MigrateExeManifest (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.NotWritableText (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.SectionTargets (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.PipeMod.Registry.PmEngineManifestPath (DRagLint.PipeMod.Registry.pas), [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginLibraryOutDir (DragLint.Plugin.ManifestPaths.pas),
  /// [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginManifestIn (DragLint.Plugin.ManifestPaths.pas), [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginManifestWriteTarget (DragLint.Plugin.ManifestPaths.pas), [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.LoadContractGlobs (DRagLint.V152.ATLA.Support.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.ConsumerDbs, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.MigrateDbs, [drag-lint]DRagLint.CLI.OtherVerbs, [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest, [drag-lint]DRagLint.Index.ManifestWrite, [drag-lint]DRagLint.PipeMod.Registry, [dclDragLintWizard]DragLint.Plugin.ManifestPaths, [drag-lint]DRagLint.V152.ATLA.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TInstalledLayout = class
    public
      const
        /// <summary>Environment variable naming an explicit manifest file.</summary>
        MANIFEST_ENV = 'DRAGLINT_MANIFEST';
        /// <summary>Environment variable holding the layout switch.</summary>
        LAYOUT_ENV = 'DRAGLINT_LAYOUT';
        /// <summary>The only DRAGLINT_LAYOUT value that turns the layout on (case-insensitive).</summary>
        LAYOUT_V2 = 'v2';
        /// <summary>The DRAGLINT_LAYOUT value that keeps the flat v1 layout: the way back now
        /// that the default has flipped (phase 5, 2.1).</summary>
        LAYOUT_V1 = 'v1';
        /// <summary>The layout when DRAGLINT_LAYOUT is unset. The phase-5 flip is this one
        /// constant: True since 2.1 (owner ruling 2026-12-20).</summary>
        DEFAULT_LAYOUT_V2 = True;
        /// <summary>Environment variable that silences the migrate note (any value). Load sets
        /// it after printing, so spawned children (index --all --jobs) do not repeat it.</summary>
        MIGRATE_NOTED_ENV = 'DRAGLINT_MIGRATE_NOTED';

      /// <summary>True when this process runs with the v2 layout switched on.</summary>
      /// <returns>Unset: DEFAULT_LAYOUT_V2 (True). DRAGLINT_LAYOUT=v2: True. Any other value,
      /// v1 included: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.LibraryDir (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.LogDir (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TInstalledLayout.MigrationPending (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.WriteTarget (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.NoManifestNote (DRagLint.Index.Manifest.pas),
      /// [drag-lint]DRagLint.Index.ManifestWrite.MigrateExeManifest (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.NotWritableText (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.SectionTargets (DRagLint.Index.ManifestWrite.pas)</para>
      /// <para>Calls: System.SysUtils.GetEnvironmentVariable, System.SysUtils.SameText/2</para>
      /// <para>Returns: if Value = '' then DEFAULT_LAYOUT_V2</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Enabled: Boolean; static;

      /// <summary>The lookup order itself, with every input passed in: explicit, then
      /// (v2 only) the roaming folder, then the exe dir.</summary>
      /// <param name="pExplicit">Explicit manifest path, '' when none. A missing file is still
      /// the answer: it never falls through to another manifest.</param>
      /// <param name="pAppDataRoot">The %APPDATA% folder, '' when unset (that rung is skipped).</param>
      /// <param name="pEngineDir">The engine exe folder.</param>
      /// <param name="pLayoutV2">The switch; False skips the roaming rung.</param>
      /// <returns>The file to read. The roaming rung answers only when its file exists.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation (DRagLint.Index.Manifest.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.JsonFile.SettledFileExists, System.SysUtils.ExtractFilePath</para>
      /// <para>Returns: Default(TManifestLocation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.JsonFile.SettledFileExists"/>
      /// <seealso cref="System.SysUtils.ExtractFilePath"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ResolveManifest(const pExplicit, pAppDataRoot, pEngineDir: string;
        pLayoutV2: Boolean): TManifestLocation; static;

      /// <summary><see cref="ResolveManifest"/> fed from this process's environment. When the
      /// exe-dir drag-lint.json says <c>"isolated": true</c> (1.70) the %APPDATA% rung is skipped,
      /// so only an explicit manifest can displace that file.</summary>
      /// <param name="pEngineDir">The engine exe folder.</param>
      /// <returns>The manifest TManifestIO.Load reads and the writers rewrite.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas), [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TInstalledLayout.WriteTarget (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.NoManifestNote (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.FindManifestCopies (DRagLint.Index.ManifestWrite.pas),
      /// [drag-lint]DRagLint.PipeMod.Registry.PmEngineManifestPath (DRagLint.PipeMod.Registry.pas), [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginManifestIn (DragLint.Plugin.ManifestPaths.pas), [drag-lint]DRagLint.V152.ATLA.Support.TAtlaChecks.LoadContractGlobs (DRagLint.V152.ATLA.Support.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.ExeDirIsolated, DRagLint.Index.Manifest.TInstalledLayout.Enabled, DRagLint.Index.Manifest.TInstalledLayout.ResolveManifest, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.ExeDirIsolated"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ResolveManifest"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ManifestLocation(const pEngineDir: string): TManifestLocation; static;

      /// <summary>Folder the engine's own logs go to.</summary>
      /// <param name="pEngineDir">The engine exe folder (the answer with the switch off).</param>
      /// <returns>v2: %LOCALAPPDATA%\drag-lint\logs, '' when LOCALAPPDATA is unset. Not created.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TInstalledLayout.Enabled, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Returns: if Local = '' then ''</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LogDir(const pEngineDir: string): string; static;

      /// <summary>Default folder of the library DBs under the new layout.</summary>
      /// <returns>v2: %LOCALAPPDATA%\drag-lint\library, else ''. Reported only in phase 1:
      /// no DB is opened or written there (outDir still decides).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir (DRagLint.Index.Manifest.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TInstalledLayout.Enabled, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Returns: if Enabled and (Local &lt;&gt; '') then TPath.Combine(Local, 'drag-lint\library')</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LibraryDir: string; static;

      /// <summary>The roaming manifest path for an APPDATA root:
      /// &lt;pAppDataRoot&gt;\drag-lint\drag-lint.json.</summary>
      /// <param name="pAppDataRoot">The %APPDATA% folder.</param>
      /// <returns>The path (it need not exist); '' when pAppDataRoot is ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TInstalledLayout.MigrationPending (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TInstalledLayout.WriteTarget (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.MachineManifestPaths (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.NoManifestNote (DRagLint.Index.Manifest.pas) (+2 more)</para>
      /// <para>Returns: if pAppDataRoot = '' then ''</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.LibraryDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.LogDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function AppDataManifestFor(const pAppDataRoot: string): string; static;

      /// <summary>The file a WRITER should write when it may create one (phase 2): the file
      /// the read answered when that exists or was named explicitly; else, with the layout
      /// on, the roaming file; else the exe-side path (today's behaviour).</summary>
      /// <param name="pEngineDir">The engine exe folder.</param>
      /// <returns>Full path of the file to write; it need not exist.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.SectionTargets (DRagLint.Index.ManifestWrite.pas), [dclDragLintWizard]DragLint.Plugin.ManifestPaths.PluginManifestWriteTarget (DragLint.Plugin.ManifestPaths.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor, DRagLint.Index.Manifest.TInstalledLayout.Enabled, DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Returns: Located.Path; Roaming</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function WriteTarget(const pEngineDir: string): string; static;

      /// <summary>E6: expands %NAME% environment references in an `outDir` value. Layout OFF:
      /// the value is returned unchanged (today's behaviour, a literal folder name).</summary>
      /// <param name="pValue">The raw `outDir` text.</param>
      /// <returns>The value with every %NAME% of a SET variable replaced; an unset name, a
      /// lone % and %% stay literal.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), DragLint.Plugin.ManifestPaths.PluginLibraryOutDir (DragLint.Plugin.ManifestPaths.pas)</para>
      /// <para>Calls: Copy, Delete, DRagLint.Index.Manifest.TInstalledLayout.Enabled, Pos, System.SysUtils.GetEnvironmentVariable</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.LibraryDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ExpandOutDir(const pValue: string): string; static;

      /// <summary>Ruling 3: the `outDir` a manifest with none gets. Only a manifest read from
      /// the roaming folder, with the layout on, defaults to <see cref="LibraryDir"/>: its
      /// own folder roams, and DBs must not.</summary>
      /// <param name="pRootDir">The folder the manifest was found in.</param>
      /// <returns>LibraryDir for the roaming manifest under v2; '' otherwise (RootDir decides,
      /// today's behaviour).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), DragLint.Plugin.ManifestPaths.PluginLibraryOutDir (DragLint.Plugin.ManifestPaths.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor, DRagLint.Index.Manifest.TInstalledLayout.Enabled, DRagLint.Index.Manifest.TInstalledLayout.LibraryDir, System.SysUtils.ExtractFileDir, System.SysUtils.GetEnvironmentVariable, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.SameText/2</para>
      /// <para>Returns: ''; LibraryDir</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.LibraryDir"/>
      /// <seealso cref="System.SysUtils.ExtractFileDir"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function DefaultOutDir(const pRootDir: string): string; static;

      /// <summary>Stable text name of a rung: explicit, appdata or exe-dir.</summary>
      /// <param name="pOrigin">The rung.</param>
      /// <returns>The name used by `manifest where`.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Returns: 'explicit'; 'appdata'; 'exe-dir'</para>
      /// <para>Effect-free (proven)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.DefaultOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ExpandOutDir"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.LibraryDir"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function OriginName(pOrigin: TManifestOrigin): string; static;

      /// <summary>True when a v2 engine still reads the flat v1 manifest beside the exe: an
      /// upgrade whose `manifest migrate --apply` has not run yet.</summary>
      /// <param name="pEngineDir">The engine exe folder.</param>
      /// <returns>True only when the layout is v2, no explicit manifest is set, %APPDATA% is
      /// set and holds no drag-lint\drag-lint.json, the exe-side drag-lint.json exists and it
      /// is not "isolated": true. Read-only.</returns>
      class function MigrationPending(const pEngineDir: string): Boolean; static;

      /// <summary>The one-line stderr note for MigrationPending.</summary>
      /// <param name="pExeManifest">Full path of the exe-side drag-lint.json.</param>
      /// <returns>'drag-lint: note: ...' naming the file, the migrate command and the
      /// DRAGLINT_LAYOUT=v1 way back; it says nothing was moved.</returns>
      class function MigrationNote(const pExeManifest: string): string; static;

      /// <summary>True when the migrate note was already shown for this exe-side manifest on
      /// this machine (a persisted marker, so a fresh shell does not repeat it every run).</summary>
      /// <param name="pExeManifest">Full path of the exe-side drag-lint.json.</param>
      /// <returns>True when %LOCALAPPDATA%\drag-lint\migrate-noted.txt lists the path
      /// (case-insensitive). False when LOCALAPPDATA is unset or the marker is absent or
      /// unreadable. Read-only.</returns>
      class function MigrationNoteSeen(const pExeManifest: string): Boolean; static;

      /// <summary>Records that the migrate note was shown for pExeManifest.</summary>
      /// <param name="pExeManifest">Full path of the exe-side drag-lint.json.</param>
      /// <remarks>Appends one line to %LOCALAPPDATA%\drag-lint\migrate-noted.txt; best effort
      /// (an I/O failure is swallowed, the note then simply repeats). It never touches a
      /// manifest, and `manifest migrate --apply` makes the note moot by removing the cause.</remarks>
      class procedure MarkMigrationNoted(const pExeManifest: string); static;
  end;

  /// <summary>Load, parse, validate and save drag-lint index manifests.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.CodeList.IndexPath (DRagLint.CLI.CodeList.pas), [drag-lint]DRagLint.CLI.CodeMap.DbProblem (DRagLint.CLI.CodeMap.pas), [drag-lint]DRagLint.CLI.Common.EngineIsStray (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.Common.ForeignDbWriteOpenBlocked (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.Common.ForeignDbWriteRefused (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.Common.SplitConsumerDbs (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.ConfigAnchor.NoteNoLintConfig (DRagLint.CLI.ConfigAnchor.pas), [drag-lint]DRagLint.CLI.ConsumerDbs.LoadManifestForProject (DRagLint.CLI.ConsumerDbs.pas), [drag-lint]DRagLint.CLI.CycleOwners.OtherProjectsOf (DRagLint.CLI.CycleOwners.pas), [drag-lint]DRagLint.CLI.DataModule.ResolveDb (DRagLint.CLI.DataModule.pas), [drag-lint]DRagLint.CLI.DocCoverage.IndexPath (DRagLint.CLI.DocCoverage.pas), [drag-lint]DRagLint.CLI.DocVerbs.LoadDocAccessorMaxLines (DRagLint.CLI.DocVerbs.pas),
  /// [drag-lint]DRagLint.CLI.Explorer.ResolveDb (DRagLint.CLI.Explorer.pas), [drag-lint]DRagLint.CLI.FontReplace.ProjectIndexOf (DRagLint.CLI.FontReplace.pas), [drag-lint]DRagLint.CLI.FormProject.TFormProject.Locate (DRagLint.CLI.FormProject.pas), [drag-lint]DRagLint.CLI.Graph.RationaleMaskOn (DRagLint.CLI.Graph.pas), [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas), [drag-lint]DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.OwnFilterLibraryScope (DRagLint.CLI.LintRun.pas),
  /// [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.UnitNotInLibraryFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ContextDefaultLibraryDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestCoverage (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDbSelect (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestMerge (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas),
  /// [drag-lint]DRagLint.CLI.OtherVerbs.ResolveCompileCheckDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ResolveProjectWriteDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFile (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.ParseArgs (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.ResolveFrameworkContextDb (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.Sbom.LoadManifest (DRagLint.CLI.Sbom.pas), [drag-lint]DRagLint.CLI.Site.ResolveDb (DRagLint.CLI.Site.pas), [drag-lint]DRagLint.CLI.Support.LoadDocMaxCallers (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.LoadDocMaxReturnCases (DRagLint.CLI.Support.pas),
  /// [drag-lint]DRagLint.CLI.Support.ManifestDefaultPlatform (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ManifestLibraryDbs (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ManifestProjectFileForDb (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.UnitNotInDprLibraryRoots (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoCycles.OpenPlanLibrary (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.CLI.VerifyEdit.IndexOf (DRagLint.CLI.VerifyEdit.pas), [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocComplexityMin (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.MergeEdits (DRagLint.Index.Manifest.pas),
  /// [drag-lint]DRagLint.Index.Manifest.TManifestIO.ToJson (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.ListsProject (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.LocalSectionsFile (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ProjectGroup.LoadGroupManifest (DRagLint.Index.ProjectGroup.pas), [drag-lint]DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas), [drag-lint]DRagLint.LSP.Server.LibrariesVisibleToThisEngine (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.MarkerlessDprojPlatform (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.LSP.Server.PrivateEngineOutDir (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.CliTools.ReadLibraries (DRagLint.MCP.CliTools.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.TryLoadManifest (DragLint.Plugin.DbResolver.pas),
  /// [drag-lint]DRagLint.Project.DefineProfile.LoadManifestSafe (DRagLint.Project.DefineProfile.pas), [drag-lint]DRagLint.Query.UsageScope.UsageScopeDbs (DRagLint.Query.UsageScope.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.CodeList, [drag-lint]DRagLint.CLI.CodeMap, [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.ConfigAnchor, [drag-lint]DRagLint.CLI.ConsumerDbs, [drag-lint]DRagLint.CLI.CycleOwners, [drag-lint]DRagLint.CLI.DataModule, [drag-lint]DRagLint.CLI.DocCoverage, [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Explorer, [drag-lint]DRagLint.CLI.FontReplace, [drag-lint]DRagLint.CLI.FormProject, [drag-lint]DRagLint.CLI.Graph, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LibraryFresh, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.MigrateDbs, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.QueryVerbs, [drag-lint]DRagLint.CLI.RenewHint, [drag-lint]DRagLint.CLI.Sbom, [drag-lint]DRagLint.CLI.Site, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.UsesVerbs, [drag-lint]DRagLint.CLI.VerifyEdit, [drag-lint]DRagLint.CLI.Wiring,
  /// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest, [drag-lint]DRagLint.Index.ManifestWrite, [drag-lint]DRagLint.Index.ProjectGroup, [drag-lint]DRagLint.Lint.SchemaRules, [drag-lint]DRagLint.LSP.Server, [drag-lint]DRagLint.MCP.CliTools, [dclDragLintWizard]DragLint.Plugin.DbResolver, [drag-lint]DRagLint.Project.DefineProfile, [drag-lint]DRagLint.Query.UsageScope, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TManifestIO = class
    public
      /// <summary>True suppresses the no-config warning Load writes when it finds no manifest
      /// at all (1.52.2). The CLI sets it for --quiet, JSON output and the verbs that print
      /// nothing else (init, ask, ...).</summary>
      /// <remarks>Process-wide; set once before the first Load. False by default.</remarks>
      class var QuietNoManifest: Boolean;

      /// <summary>The one-line no-config warning: every place Load looked for a manifest.</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <param name="AStartDir">Directory the upward .drag-lint.json walk starts from.</param>
      /// <returns>'' when a global manifest (DRAGLINT_MANIFEST, %APPDATA%, exe-side) exists or a
      /// .drag-lint.json is found walking up from AStartDir (unless ignoreLocalConfig); otherwise
      /// a 'drag-lint: warning: no drag-lint.json found ...' line naming those paths.</returns>
      /// <remarks>
      /// Without a manifest the run has no library index, so every rule that needs
      /// library types reports nothing, silently (backlog 2026-11-19). Touches: file system.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor, DRagLint.Index.Manifest.TInstalledLayout.Enabled, DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation, DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig, System.SysUtils.GetEnvironmentVariable, System.SysUtils.SameText/2</para>
      /// <para>Returns: ''</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 27 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.AppDataManifestFor"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.Enabled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function NoManifestNote(const AEngineDir, AStartDir: string): string; static;

      /// <summary>True when this engine must not read a user-level <c>.drag-lint.json</c>: the
      /// environment variable NO_USER_DEFAULTS_ENV is set (not '' and not '0'; the CLI switch
      /// --no-user-defaults sets it for the run and its workers), the copy-local marker file
      /// NO_USER_DEFAULTS_MARKER exists in AEngineDir, or the engine-side manifest (the one
      /// TInstalledLayout.ManifestLocation finds for AEngineDir) carries
      /// <c>"settings": {"ignoreLocalConfig": true}</c>, or the engine is isolated
      /// (IsIsolated: top-level <c>"isolated": true</c>, 1.70).</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <returns>True = this engine reads NO <c>.drag-lint.json</c> found by walking up from the
      /// working directory (neither the manifest merge in Load nor the CLI defaults); False when
      /// none of the three is present (key absent, false, not a boolean, or the manifest missing
      /// or unreadable).</returns>
      /// <remarks>
      /// B28 (1.52): a lane-private engine copy runs from a CWD under C:\Projects and used
      /// to merge C:\Projects\.drag-lint.json (a "db" key there became an explicit --db). The key
      /// is opt-in, so a deployed engine behaves exactly as before. 1.69 EXT169-CFG: the env /
      /// switch / marker isolate a copy that has no manifest of its own or must not edit it; all
      /// three are opt-in too. Touches: file system, environment.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.LocalConfigPath (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.NoManifestNote (DRagLint.Index.Manifest.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation, DRagLint.Index.Manifest.TManifestIO.IsIsolated, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.GetEnvironmentVariable, System.SysUtils.Trim, TJSONBool, TJSONObject</para>
      /// <para>Returns: False; (JKey is TJSONBool) and TJSONBool(JKey).AsBoolean</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 21 lines (full implementation)</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.IsIsolated"/>
      /// <seealso cref="System.JSON.TJSONObject.GetValue"/>
      /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function IgnoresLocalConfig(const AEngineDir: string): Boolean; static;

      /// <summary>True when the engine's own manifest declares the top-level key
      /// <c>"isolated": true</c> (1.70 CFGISOLATE): the drag-lint.json beside the exe in
      /// AEngineDir, or the explicit manifest DRAGLINT_MANIFEST / --manifest names.</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <returns>True = the engine is isolated: IgnoresLocalConfig is True (no
      /// <c>.drag-lint.json</c> found by walking up from the working folder is read, neither as
      /// CLI defaults nor as a manifest override) and TInstalledLayout.ManifestLocation keeps the
      /// exe-dir drag-lint.json even when layout v2 has a %APPDATA% manifest. False when the key
      /// is absent or false, or the file is missing or unreadable. FAIL CLOSED (2.2 ISOGUARD): a key that is not a JSON boolean (<c>"true"</c>) or that sits under <c>settings</c> reads as true, and one stderr warning names the file and the fix.</returns>
      /// <remarks>
      /// Precedence under isolation: explicit manifest (DRAGLINT_MANIFEST / --manifest,
      /// a per-run choice) &gt; exe-dir drag-lint.json; nothing else is read. Opt-in: an engine
      /// without the key behaves exactly as before. Touches: file system, environment.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.Common.EngineIsStray (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.ForeignDbWriteOpenBlocked (DRagLint.CLI.Common.pas), DRagLint.CLI.Common.ForeignDbWriteRefused (DRagLint.CLI.Common.pas), DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig (DRagLint.Index.Manifest.pas) (+1 more)</para>
      /// <para>Calls: DRagLint.Index.Manifest.ExeDirIsolated, DRagLint.Index.Manifest.ManifestIsolated, System.SysUtils.GetEnvironmentVariable, System.SysUtils.Trim</para>
      /// <para>Returns: ExeDirIsolated(AEngineDir)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.ExeDirIsolated"/>
      /// <seealso cref="DRagLint.Index.Manifest.ManifestIsolated"/>
      /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function IsIsolated(const AEngineDir: string): Boolean; static;

      /// <summary>2.2 ISOGUARD: is the engine the DEPLOYED build of a repo -- its exe folder is
      /// <c>third_party\dll-win32</c> or <c>third_party\dll-win64</c>?</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <returns>True when the last two folder names are third_party and dll-win32|dll-win64
      /// (case-insensitive). A private copy staged anywhere else (C:\TEMP, a lane folder) is False.</returns>
      /// <remarks>Used with IsIsolated to decide whether a "db" taken from a machine-wide
      /// .drag-lint.json may be WRITTEN: only a deployed or an isolated engine may. Pure string
      /// test, touches no file.</remarks>
      class function EngineIsDeployed(const AEngineDir: string): Boolean; static;

      /// <summary>2.2 ISOGUARD: is the engine one that setup installed (installed layout v2)?</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <returns>True when the exe folder is under Program Files, Program Files (x86) or %LOCALAPPDATA%,
      /// except %LOCALAPPDATA%\Temp. A copy in C:\TEMP, in %LOCALAPPDATA%\Temp or in a lane folder is False,
      /// whether or not a real %APPDATA% manifest exists (2.3 ISOGUARD2: that manifest belongs to the machine,
      /// not to the copy; the exe folder must be an install root).</returns>
      /// <remarks>Such an engine may write a db a defaults file chose, like the deployed build. Touches:
      /// environment.</remarks>
      class function EngineIsInstalled(const AEngineDir: string): Boolean; static;

      /// <summary>The library Studio the engine's own manifest names: the string key
      /// <c>"settings": {"studio": "37.0"}</c> (a BDS key) of the manifest
      /// TInstalledLayout.ManifestLocation finds for AEngineDir (1.70 CFGISOLATE).</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE.</param>
      /// <returns>The trimmed BDS key; '' when the key is absent, not a string, or the manifest is
      /// missing or unreadable.</returns>
      /// <remarks>
      /// Read raw and silently (no warning, no note): Load reports a broken manifest.
      /// A walked-up <c>.drag-lint.json</c> cannot set it -- the library Studio is the engine's
      /// choice. Touches: file system, environment.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.ManifestFileSetting, DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation</para>
      /// <para>Returns: if Located.Exists then ManifestFileSetting(Located.Path, 'studio')</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.ManifestFileSetting"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsDeployed"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsInstalled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ConfiguredStudio(const AEngineDir: string): string; static;

      /// <summary>2.4 ISOWRITE: the manifests that belong to the MACHINE rather than to the engine
      /// copy in AEngineDir -- %APPDATA%\drag-lint\drag-lint.json (installed layout v2) and the
      /// drag-lint.json beside the engine the IDE plugin runs (HKCU\Software\drag-lint\DelphiPlugin,
      /// value ExePath, when it is an absolute path).</summary>
      /// <param name="AEngineDir">Directory containing the running drag-lint EXE.</param>
      /// <returns>Full paths of the files that exist, without duplicates; the engine's own
      /// manifests (beside AEngineDir, or named by DRAGLINT_MANIFEST) are left out.</returns>
      /// <remarks>Read-only. Touches: file system, environment, registry (read).</remarks>
      class function MachineManifestPaths(const AEngineDir: string): TArray<string>; static;

      /// <summary>2.4 ISOWRITE: does a machine manifest (MachineManifestPaths) name ADbPath as the
      /// database of one of its sections (a project or library DB)?</summary>
      /// <param name="AEngineDir">Directory containing the running drag-lint EXE.</param>
      /// <param name="ADbPath">The database a verb is about to write; relative paths resolve against the CWD.</param>
      /// <param name="AManifestFile">Out: the machine manifest that names it ('' when none).</param>
      /// <param name="ASection">Out: that manifest's section name ('' when none).</param>
      /// <returns>True when a machine manifest names ADbPath (case-insensitive full-path compare).
      /// False when none does, ADbPath is '', or every machine manifest fails to parse.</returns>
      /// <remarks>An unparsable machine manifest names nothing (it is skipped, no warning): the guard
      /// protects the DBs a readable manifest lists, it does not stop work on a broken one.
      /// Touches: file system, environment, registry (read).</remarks>
      class function ForeignDbOwner(const AEngineDir, ADbPath: string; out AManifestFile, ASection: string): Boolean; static; // dl:ok primitive-obsession@0ebc -- REVIEWED 2026-12-22 ISOWRITE24: two paths in, two names out; a record would only wrap one call site

      const
        /// <summary>Top-level manifest key that isolates an engine copy (see IsIsolated).</summary>
        ISOLATED_KEY = 'isolated';
        /// <summary>File name of the local config found by walking up from the start folder.</summary>
        LOCAL_CONFIG_NAME = '.drag-lint.json';
        /// <summary>Environment variable that silences Load's "local file replaces the manifest"
        /// note. index --all --jobs sets it before spawning its workers, so the note prints once,
        /// in the parent, not once per worker.</summary>
        SHADOW_NOTED_ENV = 'DRAGLINT_SHADOW_NOTED';
        /// <summary>Environment variable (1.69): set and not '0' = IgnoresLocalConfig is True.
        /// The CLI switch --no-user-defaults sets it, so index --all workers inherit it.</summary>
        NO_USER_DEFAULTS_ENV = 'DRAGLINT_NO_USER_DEFAULTS';
        /// <summary>Copy-local marker (1.69): a file of this name beside the EXE makes
        /// IgnoresLocalConfig True for that engine copy; its content is not read.</summary>
        NO_USER_DEFAULTS_MARKER = 'drag-lint.no-user-defaults';

      /// <summary>The local .drag-lint.json Load would read: the first one found walking up from
      /// AStartDir to the drive root.</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE (asked for ignoreLocalConfig).</param>
      /// <param name="AStartDir">Directory the upward walk starts from.</param>
      /// <returns>Full path of that file; '' when none exists or the engine-side manifest sets
      /// settings.ignoreLocalConfig.</returns>
      /// <remarks>
      /// Read-only. Shared by Load and manifest where, so both name the same file.
      /// Touches: file system.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.ManifestWrite.LocalSectionsFile (DRagLint.Index.ManifestWrite.pas)</para>
      /// <para>Calls: DRagLint.Core.JsonFile.SettledFileExists, DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig</para>
      /// <para>Returns: ''</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.JsonFile.SettledFileExists"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.IgnoresLocalConfig"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsDeployed"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsInstalled"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function LocalConfigPath(const AEngineDir, AStartDir: string): string; static;

      /// <summary>Load: reads the global config (TInstalledLayout.ManifestLocation: explicit,
      /// then %APPDATA% under layout v2, then beside AEngineDir), then walks AStartDir up to the
      /// root for .drag-lint.json. Local settings / docs keys override the global ones key by
      /// key; the "indexes" block (outDir, exclude, sections) is NEVER merged: a local file that
      /// declares one replaces the global block whole and Load says so once on stderr (console
      /// only, naming both files); a local file without one leaves the global block.
      /// Precedence of the indexes block, highest first: a local .drag-lint.json that declares
      /// "indexes" &gt; explicit (DRAGLINT_MANIFEST / --manifest) &gt; %APPDATA%\drag-lint\drag-lint.json
      /// (DRAGLINT_LAYOUT=v2 and the file exists) &gt; drag-lint.json beside the exe.</summary>
      /// <param name="AEngineDir">Directory containing the drag-lint EXE (global config source).</param>
      /// <param name="AStartDir">Directory to begin the upward local-config search.</param>
      /// <returns>Merged TIndexManifest. RootDir is set to the local config dir if found,
      /// else to AEngineDir. A file that fails to parse is left out of the merge,
      /// named on stderr as a WARNING, and recorded in the result's LoadError.</returns>
      /// <remarks>
      /// <para>Load does not raise on a bad file: a READ verb may carry on with
      /// what parsed. A WRITE verb must refuse when LoadError is not ''.</para>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.CodeList.IndexPath (DRagLint.CLI.CodeList.pas), [drag-lint]DRagLint.CLI.CodeMap.DbProblem (DRagLint.CLI.CodeMap.pas), [drag-lint]DRagLint.CLI.Common.SplitConsumerDbs (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.ConsumerDbs.LoadManifestForProject (DRagLint.CLI.ConsumerDbs.pas), [drag-lint]DRagLint.CLI.CycleOwners.OtherProjectsOf (DRagLint.CLI.CycleOwners.pas), [drag-lint]DRagLint.CLI.DataModule.ResolveDb (DRagLint.CLI.DataModule.pas), [drag-lint]DRagLint.CLI.DocCoverage.IndexPath (DRagLint.CLI.DocCoverage.pas), [drag-lint]DRagLint.CLI.DocVerbs.LoadDocAccessorMaxLines (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.Explorer.ResolveDb (DRagLint.CLI.Explorer.pas), [drag-lint]DRagLint.CLI.FontReplace.ProjectIndexOf (DRagLint.CLI.FontReplace.pas), [drag-lint]DRagLint.CLI.FormProject.TFormProject.Locate (DRagLint.CLI.FormProject.pas), [drag-lint]DRagLint.CLI.Graph.RationaleMaskOn (DRagLint.CLI.Graph.pas),
      /// [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LintRun.DoUnwith (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.OwnFilterLibraryScope (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.PlanMultiOwnerNaming (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.UnitNotInLibraryFindings (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ContextDefaultLibraryDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestManifestMerge (DRagLint.CLI.OtherVerbs.pas),
      /// [drag-lint]DRagLint.CLI.OtherVerbs.ResolveProjectWriteDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFile (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.DoQuery (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.ResolveFrameworkContextDb (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas), [drag-lint]DRagLint.CLI.RunCommand (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.Sbom.LoadManifest (DRagLint.CLI.Sbom.pas), [drag-lint]DRagLint.CLI.Site.ResolveDb (DRagLint.CLI.Site.pas), [drag-lint]DRagLint.CLI.Support.LoadDocMaxCallers (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.LoadDocMaxReturnCases (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ManifestDefaultPlatform (DRagLint.CLI.Support.pas),
      /// [drag-lint]DRagLint.CLI.Support.ManifestLibraryDbs (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ManifestProjectFileForDb (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Support.UnitNotInDprLibraryRoots (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.UsesVerbs.DoCycles.OpenPlanLibrary (DRagLint.CLI.UsesVerbs.pas), [drag-lint]DRagLint.CLI.VerifyEdit.IndexOf (DRagLint.CLI.VerifyEdit.pas), [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocComplexityMin (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.LoadDocHandlesOptions (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ProjectGroup.LoadGroupManifest (DRagLint.Index.ProjectGroup.pas),
      /// [drag-lint]DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas), [drag-lint]DRagLint.LSP.Server.MarkerlessDprojPlatform (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.MCP.CliTools.ReadLibraries (DRagLint.MCP.CliTools.pas), [drag-lint]DRagLint.Project.DefineProfile.LoadManifestSafe (DRagLint.Project.DefineProfile.pas), [drag-lint]DRagLint.Query.UsageScope.UsageScopeDbs (DRagLint.Query.UsageScope.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas)</para>
      /// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Index.Manifest.FirstLoadWarning, DRagLint.Index.Manifest.TDocSettings.Defaults, DRagLint.Index.Manifest.TIndexSettings.Defaults, DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation, DRagLint.Index.Manifest.TInstalledLayout.MarkMigrationNoted, DRagLint.Index.Manifest.TInstalledLayout.MigrationNote, DRagLint.Index.Manifest.TInstalledLayout.MigrationNoteSeen, DRagLint.Index.Manifest.TInstalledLayout.MigrationPending (+9 more)</para>
      /// <para>Returns: Default(TIndexManifest); GlobalManifest; LocalManifest</para>
      /// <para>Complexity: 36 (cyclomatic, outer body), 134 lines (full implementation)</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Index.Manifest.FirstLoadWarning"/>
      /// <seealso cref="DRagLint.Index.Manifest.TDocSettings.Defaults"/>
      /// <seealso cref="DRagLint.Index.Manifest.TIndexSettings.Defaults"/>
      /// <seealso cref="DRagLint.Index.Manifest.TInstalledLayout.ManifestLocation"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Load(const AEngineDir, AStartDir: string): TIndexManifest; static;

      /// <summary>Parse a manifest from JSON text and set RootDir to ARootDir.</summary>
      /// <param name="AJson">Raw JSON string (UTF-8 or ASCII).</param>
      /// <param name="ARootDir">Absolute directory associated with this JSON (used for relative paths).</param>
      /// <returns>Populated TIndexManifest. Empty or whitespace-only text gives the defaults.</returns>
      /// <exception cref="EManifestError">The text is not valid JSON, or a key holds
      /// the wrong JSON type; the message names the key path.</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: [drag-lint]DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestCoverage (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestDbSelect (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ResolveCompileCheckDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas),
      /// [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.MergeEdits (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.ListsProject (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ProjectGroup.LoadGroupManifest (DRagLint.Index.ProjectGroup.pas), [drag-lint]DRagLint.LSP.Server.PrivateEngineOutDir (DRagLint.LSP.Server.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.TryLoadManifest (DragLint.Plugin.DbResolver.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TManifestIO.ParseTextEx</para>
      /// <para>Returns: ParseTextEx(AJson, ARootDir, Keys)</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ParseTextEx"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsDeployed"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsInstalled"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ParseText(const AJson, ARootDir: string): TIndexManifest; static;

      /// <summary>Parse a manifest from JSON text, also returning which top-level settings
      /// keys were explicitly present in the JSON. Used by the merge logic.</summary>
      /// <param name="AJson">Raw JSON string (UTF-8 or ASCII).</param>
      /// <param name="ARootDir">Absolute directory associated with this JSON (used for relative paths).</param>
      /// <param name="ASettingsKeys">Receives the set of settings keys that were present.</param>
      /// <returns>Populated TIndexManifest. Empty or whitespace-only text gives the defaults.</returns>
      /// <exception cref="EManifestError">The text is not valid JSON, or a key holds
      /// the wrong JSON type: '&lt;key path&gt;: expected &lt;type&gt;, got &lt;type&gt;'.</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoManifest (DRagLint.CLI.OtherVerbs.pas), DRagLint.Index.Manifest.TManifestIO.Load (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseText (DRagLint.Index.Manifest.pas), DRagLint.Index.ManifestWrite.LocalSectionsFile (DRagLint.Index.ManifestWrite.pas)</para>
      /// <para>Calls: Default, DRagLint.Index.Manifest.GetManifestArray, DRagLint.Index.Manifest.GetManifestNumber, DRagLint.Index.Manifest.GetManifestObject, DRagLint.Index.Manifest.IsolatedKeyIsTrue, DRagLint.Index.Manifest.JsonStrArr, DRagLint.Index.Manifest.JsonTypeName, DRagLint.Index.Manifest.ParseGroups, DRagLint.Index.Manifest.ParseManifestRoot, DRagLint.Index.Manifest.ParseProjectsIndexing (+22 more)</para>
      /// <para>Returns: Default(TIndexManifest)</para>
      /// <para>Complexity: 37 (cyclomatic, outer body), 189 lines (full implementation)</para>
      /// <para>Mutates: ASettingsKeys (out)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.GetManifestArray"/>
      /// <seealso cref="DRagLint.Index.Manifest.GetManifestNumber"/>
      /// <seealso cref="DRagLint.Index.Manifest.GetManifestObject"/>
      /// <seealso cref="DRagLint.Index.Manifest.IsolatedKeyIsTrue"/>
      /// <seealso cref="DRagLint.Index.Manifest.JsonStrArr"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ParseTextEx(const AJson, ARootDir: string; out ASettingsKeys: TSettingsKeySet): TIndexManifest; static;

      /// <summary>Serialise AManifest to a JSON object. Caller owns the returned object and
      /// must free it. Platforms ['*'] is emitted as the bare string "all";
      /// DedupAgainst ['*'] is emitted as the bare string "*".</summary>
      /// <param name="AManifest">Manifest to serialise.</param>
      /// <returns>New TJSONObject; caller must free.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Manifest.MergeEdits (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.Save (DRagLint.Index.Manifest.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.ProjectsIndexingToStr, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONString.Create/1</para>
      /// <para>Returns: TJSONObject.Create</para>
      /// <para>Complexity: 24 (cyclomatic, outer body), 150 lines (full implementation)</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.ProjectsIndexingToStr"/>
      /// <seealso cref="System.JSON.TJSONArray.Add"/>
      /// <seealso cref="System.JSON.TJSONArray.AddElement"/>
      /// <seealso cref="System.JSON.TJSONArray.Create"/>
      /// <seealso cref="System.JSON.TJSONBool.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ToJson(const AManifest: TIndexManifest): TJSONObject; static;

      /// <summary>Serialise AManifest to a .drag-lint.json file at APath,
      /// ATOMICALLY: the full new content is written to a sibling temp file
      /// first, then swapped into place with a single filesystem replace, so
      /// an interruption (crash, kill, power loss) mid-write can never leave
      /// APath truncated or empty -- APath is either the OLD content or the
      /// NEW content, never a partial write. Written as UTF-8 WITHOUT a BOM
      /// (byte-for-byte plain ASCII when the content is all-ASCII), matching
      /// the hand-maintained file this overwrites -- see B8.</summary>
      /// <param name="AManifest">Manifest to write.</param>
      /// <param name="APath">Destination file path.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.CycleFix.TryRepair (DRagLint.CLI.CycleFix.pas) ?, DRagLint.CLI.OtherVerbs.DoSelfTestManifestSaveAtomic (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: DRagLint.Core.JsonFile.WriteJsonFileAtomic, DRagLint.Index.Manifest.TManifestIO.ToJson</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ToJson"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.ConfiguredStudio"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsDeployed"/>
      /// <seealso cref="DRagLint.Index.Manifest.TManifestIO.EngineIsInstalled"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure Save(const AManifest: TIndexManifest; const APath: string); static;

      /// <summary>Write AEdited to APath as AOriginalText with ONLY the edits
      /// applied, atomically like Save. Use it to rewrite a file a user owns;
      /// Save re-serialises the model and loses every key it does not hold.</summary>
      /// <param name="AOriginalText">The file's text as it was parsed into the
      /// manifest that was then edited; '' for a file that does not exist yet.
      /// Must be a JSON object (or empty).</param>
      /// <param name="AEdited">The manifest after the edits. Its RootDir must be
      /// the one AOriginalText was parsed with.</param>
      /// <param name="APath">Destination file.</param>
      /// <exception cref="EManifestError">AOriginalText is not a JSON object.</exception>
      /// <remarks>
      /// The edits are ToJson(ParseText(AOriginalText)) -> ToJson(AEdited).
      /// A modelled key whose value did not change keeps its original text (or
      /// stays absent); a changed key is written; a key the edit removed (an
      /// optional section key such as "db") is removed. Sections are matched by
      /// name: a deleted one is dropped, a new one appended, one the parser never
      /// modelled kept. Keys the parser does not model ("_comment", "scan", a
      /// future setting, a section "_note") are never touched. A renamed section
      /// is a delete plus an add, so its unmodelled keys go with the old name.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.ApplyReconcileToLibrary (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Core.JsonFile.LockForUpdate, DRagLint.Core.JsonFile.SettledFileExists, DRagLint.Core.JsonFile.WriteJsonFileAtomic, DRagLint.Index.Manifest.MergeEdits</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Core.JsonFile.LockForUpdate"/>
      /// <seealso cref="DRagLint.Core.JsonFile.SettledFileExists"/>
      /// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
      /// <seealso cref="DRagLint.Index.Manifest.MergeEdits"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure SaveEdits(const AOriginalText: string; const AEdited: TIndexManifest; const APath: string); static;

      /// <summary>Validate the manifest and return the first human-readable error,
      /// or '' if the manifest is valid.</summary>
      /// <param name="AManifest">Manifest to validate.</param>
      /// <returns>Empty string if valid; first error message otherwise.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas), DRagLint.Index.ProjectGroup.LoadGroupManifest (DRagLint.Index.ProjectGroup.pas)</para>
      /// <para>Calls: DRagLint.Index.Manifest.TIndexManifest.FindSection, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.IndexOf, System.Classes.TStringList.SetCaseSensitive, System.SysUtils.Format/2</para>
      /// <para>Returns: ''; Format('Section %d has an empty name', [I]); Format('Duplicate section name: "%s"', [Sec.Name]); Format('Section "%s" has no include paths and source is not registry-libraries', [Sec.Name]); Format('Section "%s" dedupAgainst references unknown section "%s"', [Sec.Name, DA])</para>
      /// <para>Complexity: 15 (cyclomatic, outer body), 64 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Manifest.TIndexManifest.FindSection"/>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <seealso cref="System.Classes.TStringList.Create"/>
      /// <seealso cref="System.Classes.TStringList.IndexOf"/>
      /// <seealso cref="System.Classes.TStringList.SetCaseSensitive"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Validate(const AManifest: TIndexManifest): string; static;
  end;

  /// <summary>Outcome of resolving a PROJECT FILE to the manifest section that
  /// owns it.</summary>
  /// <remarks>
  /// Three outcomes, not two, because the caller must be able to tell
  /// "no section owns this project" from "several claim it". Collapsing either
  /// onto a chosen DB is what made a project-scoped rebuild destructive: the
  /// wrong DB gets cleared and refilled, and the right one is never written.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Common.pas), [dclDragLintWizard,drag-lint]declaration (DRagLint.Index.Manifest.pas), [dclDragLintWizard]declaration (DragLint.Plugin.DbResolver.pas), [dclDragLintWizard]declaration (DragLint.Plugin.IndexJob.pas), [drag-lint]DRagLint.CLI.Common.ResolveOwnProjectDb (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveProjectDb (DRagLint.Index.Manifest.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.ActiveProjectWriteDb (DragLint.Plugin.DbResolver.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestDbForProject (DragLint.Plugin.DbResolver.pas), [dclDragLintWizard]DragLint.Plugin.IndexJob.ReindexTargetDb (DragLint.Plugin.IndexJob.pas), [drag-lint]DRagLint.Query.UsageScope.GroupMemberDb (DRagLint.Query.UsageScope.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProjectDbMatch = (
    /// <summary>No section's include list names this project file.</summary>
    pdmNone,
    /// <summary>Exactly one section names it; ADb holds that section's DB.</summary>
    pdmUnique,
    /// <summary>Two or more sections name it; the caller must refuse, not choose.</summary>
    pdmAmbiguous);

/// <summary>Resolves a .dpr/.dproj PROJECT FILE to the index DB of the manifest
/// section that owns it, matching the project file EXACTLY rather than by the
/// folder it sits in.</summary>
/// <param name="AManifest">Parsed manifest. Relative include paths are expanded
/// against its RootDir; a relative section Db against its OutDir.</param>
/// <param name="AProjectFile">Absolute or relative path to the .dpr/.dproj whose
/// owning section is wanted. Compared case-insensitively after full-path
/// normalisation, so '..' segments and case differences do not defeat it.</param>
/// <param name="ADb">Receives the absolute DB path on pdmUnique; '' otherwise.
/// The file need not exist -- a section whose DB has never been built still
/// resolves, which is exactly what an indexer (a WRITER) needs.</param>
/// <param name="AClaimants">Receives the names of every section naming this
/// project: one entry on pdmUnique, two or more on pdmAmbiguous, empty on
/// pdmNone. Give these to the user verbatim; they are the manifest edit needed
/// to fix an ambiguity.</param>
/// <returns>pdmUnique, pdmNone or pdmAmbiguous.</returns>
/// <remarks>
/// Only include entries whose extension is .dpr or .dproj are
/// considered, so FOLDER sections (Library, SQL, a whole-tree union) can never
/// match here and keep whatever folder-prefix behaviour the caller applies as
/// its fallback.
/// This exists because folder-prefix matching CANNOT distinguish sibling
/// projects. Several sections legitimately share one directory
/// (ORM3\PACKAGE holds Interfaces.dproj and TestMicroniteObjects.dproj;
/// DataCopy holds DataCopy.dproj and SortTest.dproj), and a resolver that folds
/// each include down to its folder sees one identical key for all of them and
/// silently keeps whichever came first. Harmless while indexing was additive;
/// data loss once the caller passes --rebuild, which clears the whole DB.
/// Pure: no file system access, no globals. Safe to call from any thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Common.ResolveOwnProjectDb (DRagLint.CLI.Common.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.QueryVerbs.ResolveFrameworkContextDb (DRagLint.CLI.QueryVerbs.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveReadDbs (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.ManifestWrite.ListsProject (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ManifestWrite.RegisterProjectSection (DRagLint.Index.ManifestWrite.pas), [drag-lint]DRagLint.Index.ProjectGroup.AddProjectFile (DRagLint.Index.ProjectGroup.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestDbForProject (DragLint.Plugin.DbResolver.pas), [drag-lint]DRagLint.Query.UsageScope.GroupMemberDb (DRagLint.Query.UsageScope.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.ExpandSectionDb, DRagLint.Index.Manifest.NormalizeProjectPath, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2</para>
/// <para>Returns: pdmNone; pdmUnique</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <para>Mutates: ADb (out), AClaimants (out)</para>
/// <seealso cref="DRagLint.Index.Manifest.ExpandSectionDb"/>
/// <seealso cref="DRagLint.Index.Manifest.NormalizeProjectPath"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveProjectDb(const AManifest: TIndexManifest; const AProjectFile: string;
  out ADb: string; out AClaimants: TArray<string>): TProjectDbMatch;

/// <summary>Expands a section's configured output database path to an absolute path.</summary>
/// <param name="AManifest">Parsed manifest; provides RootDir and OutDir context.</param>
/// <param name="ASection">Section whose Db field is to be expanded.</param>
/// <returns>Absolute path to the section's output database file. An explicit
/// ASection.Db always wins. Otherwise, for a PROJECT section (one whose first
/// Include is a .dproj/.dpr/.dpk -- see SectionProjectFile), the default is
/// &lt;project folder&gt;\_D-RAG\&lt;project file base&gt;.sqlite. For a folder-scan
/// section, the default remains &lt;OutDir&gt;\&lt;SectionName&gt;.sqlite.</returns>
/// <remarks>
/// Handles relative paths, empty paths (defaults), and environment variable expansion.
/// Used by DB selection logic to match resolved DBs back to manifest sections.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.ConsumerDbs.LibraryFileOf (DRagLint.CLI.ConsumerDbs.pas), [drag-lint]DRagLint.CLI.IndexRun.ManifestExcludesFor (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionLibraryResolve (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ManifestSectionsOnDb (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestSectionDb (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.LibraryDbForPlatform (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RenewHint.SectionsWritingDb (DRagLint.CLI.RenewHint.pas), [drag-lint]DRagLint.CLI.Sbom.DefaultLibraryDb (DRagLint.CLI.Sbom.pas), [drag-lint]DRagLint.CLI.Support.ManifestProjectFileForDb (DRagLint.CLI.Support.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveFolderDb (DRagLint.Index.Manifest.pas),
/// [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.ResolveProjectDb (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Manifest.TManifestIO.ForeignDbOwner (DRagLint.Index.Manifest.pas), [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas), [drag-lint]DRagLint.Project.DefineProfile.DprojForFileWith (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.SectionProjectFile, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath</para>
/// <seealso cref="DRagLint.Index.Manifest.SectionProjectFile"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExpandSectionDb(const AManifest: TIndexManifest; const ASection: TIndexSection): string;

/// <summary>The index file that "libraryResolve": "name or path" means.</summary>
/// <param name="pManifest">The manifest the section is in.</param>
/// <param name="pName">The value of the key: a section name (case is ignored), or a path. A value with a folder separator, a drive or
/// the extension .sqlite is a path; a relative one starts at the folder of the manifest.</param>
/// <param name="pDb">The full path; '' when the answer is False. The file need not exist: a library not built yet is "not ready".</param>
/// <param name="pError">Why not, with the section names there are; '' when the answer is True.</param>
/// <returns>False for a value that is neither a section name nor a path.</returns>
function NamedLibraryDb(const pManifest: TIndexManifest; const pName: string; out pDb, pError: string): Boolean;

/// <summary>The project file a section is anchored to, expanded to an absolute
/// path, or '' when the section scans a folder tree instead.</summary>
/// <param name="AManifest">Parsed manifest; RootDir anchors a relative include.</param>
/// <param name="ASection">Section to inspect.</param>
/// <returns>Absolute .dproj/.dpr/.dpk path, or '' for a folder-scan section.</returns>
/// <remarks>
/// Only the FIRST include is considered. A section whose target is a
/// project indexes that project's compile closure, so a second project target
/// would be a second section -- which is how the manifest already models it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas), DRagLint.CLI.Support.ManifestProjectFileForDb (DRagLint.CLI.Support.pas), DRagLint.Index.Manifest.ExpandSectionDb (DRagLint.Index.Manifest.pas), DRagLint.Lint.SchemaRules.ProjectOfIndex (DRagLint.Lint.SchemaRules.pas), DRagLint.Project.DefineProfile.DprojForFileWith (DRagLint.Project.DefineProfile.pas) (+1 more)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileExt, System.SysUtils.LowerCase/1</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SectionProjectFile(const AManifest: TIndexManifest; const ASection: TIndexSection): string;

/// <summary>Resolves any file to a section DB by FOLDER: the section whose
/// include folder is the most specific ancestor of AFilePath wins.</summary>
/// <param name="AManifest">Parsed manifest. Relative includes are expanded against
/// its RootDir.</param>
/// <param name="AFilePath">File whose covering section is wanted.</param>
/// <returns>Absolute DB path of the longest-matching section, or '' when no
/// section's include folder is an ancestor.</returns>
/// <remarks>
/// A .dpr/.dproj include is folded to ITS FOLDER here on purpose -- this
/// is the coarse fallback used for an ordinary .pas, which no exact rule can
/// place. Ties go to the FIRST section (the comparison is a strict '&gt;'), which
/// is precisely why this must not be the only rule once two projects share a
/// folder: see ResolveProjectDb and ResolveReadDbs.
/// Pure: no file system access. Safe to call from any thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Manifest.ResolveReadDbs (DRagLint.Index.Manifest.pas), DragLint.Plugin.DbResolver.ManifestDbForFile (DragLint.Plugin.DbResolver.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.ExpandSectionDb, Pos, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFilePath, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
/// <para>Returns: ''; ExpandSectionDb(AManifest, Sec)</para>
/// <para>Complexity: 14 (cyclomatic, outer body), 40 lines (full implementation)</para>
/// <seealso cref="DRagLint.Index.Manifest.ExpandSectionDb"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveFolderDb(const AManifest: TIndexManifest; const AFilePath: string): string;

/// <summary>Ordered list of DBs a READER (hover, Find Usages, LSP) should open
/// for AEditorFile, preferring the index of the ACTIVE PROJECT.</summary>
/// <param name="AManifest">Parsed manifest.</param>
/// <param name="AActiveProjectFile">The .dproj currently active in the IDE, or ''
/// when none is. Resolved with ResolveProjectDb, so only an unambiguous owner
/// counts.</param>
/// <param name="AEditorFile">The file being edited/queried; may be ''.</param>
/// <returns>Up to two paths: the active project's DB first (when it resolves
/// uniquely), then the folder-matched DB for AEditorFile when that is different.
/// Either may be absent; the result may be empty.</returns>
/// <remarks>
/// ORDER IS THE ANSWER, and both entries earn their place.
/// The active project comes FIRST because the editor file alone cannot decide:
/// ORM3's COMMON\ units belong to BOTH the client and the server project, so a
/// folder rule answers such a file from whichever section happens to be listed
/// first, no matter what the developer is actually building. The active project
/// is the only signal available here that says which of several equally valid
/// answers is the wanted one.
/// The folder match is KEPT, not replaced, because the editor file is often
/// outside the active project entirely -- browsing library or third-party source
/// with a project open is routine. Dropping it would trade wrong answers for no
/// answers on exactly those files. A reader passes both to the engine and the
/// first DB that can answer does.
/// Deliberately NOT file-to-project membership, which is the fully correct key
/// and needs the index to say which project claims a given .pas. That is a
/// larger mechanism and its own task; the active project gets the common case
/// right at a fraction of the cost.
/// Pure: no file system access. Safe to call from any thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.ManifestReadDbs (DragLint.Plugin.DbResolver.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.ResolveFolderDb, DRagLint.Index.Manifest.ResolveProjectDb, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.Index.Manifest.ResolveFolderDb"/>
/// <seealso cref="DRagLint.Index.Manifest.ResolveProjectDb"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveReadDbs(const AManifest: TIndexManifest;
  const AActiveProjectFile, AEditorFile: string): TArray<string>;

type
  /// <summary>"Does the index at ADbPath contain a files row for AFilePath?"</summary>
  /// <param name="ADbPath"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// A callback so the ordering rules stay pure and testable while the
  /// actual SQL lives with the storage layer. Implementations must normalise both
  /// sides the way the store does (DRagLint.Storage.FileMembership.DbContainsFile
  /// is the real one).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.OrderDbsByMembership (DRagLint.Index.Manifest.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDbContainsFileFunc = reference to function(const ADbPath, AFilePath: string): Boolean;

/// <summary>Reorders candidate DBs so the ones that ACTUALLY CONTAIN AFilePath
/// come first, with AActiveProjectDb winning ties.</summary>
/// <param name="ACandidates">Candidate DBs in preference order (typically the
/// output of ResolveReadDbs). Returned unchanged when nothing contains the
/// file.</param>
/// <param name="AActiveProjectDb">The active project's DB, used ONLY to break
/// ties between DBs that all contain the file. May be ''.</param>
/// <param name="AFilePath">The open file whose owning index is wanted.</param>
/// <param name="AContains">Membership probe; when nil the candidates are
/// returned unchanged.</param>
/// <returns>A permutation of ACandidates -- same members, never fewer. Callers
/// that read only Result[0] get the DB that can actually answer.</returns>
/// <remarks>
/// WHY MEMBERSHIP AND NOT "WHICH PROJECT IS ACTIVE".
/// Preferring the active project (the previous rule) is right for a file INSIDE
/// that project and wrong for every other file. Most consumers pass the whole
/// list to the engine and are unharmed, but a consumer that reads only the first
/// entry -- TDragLintStructureForm.ResolveDbForFile -- then queries an index that
/// does not contain the open file at all, and gets silence rather than an error.
/// "Callers tolerate an extra DB" only holds for callers that read more than one.
/// The active project stays as the TIEBREAK because membership genuinely is not
/// unique: ORM3's COMMON\ units belong to the client AND the server closure, so
/// two DBs legitimately contain the same file and something has to choose.
/// Order is otherwise STABLE, so the existing preference survives among equals
/// and the no-match case is byte-identical to the old behaviour -- which is what
/// keeps library-source browsing working.
/// Pure apart from AContains. Cost is one probe per candidate (small list).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: AContains, System.SysUtils.SameText/2</para>
/// <para>Returns: ACandidates; Holders + Others</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 53 lines (full implementation)</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrderDbsByMembership(const ACandidates: TArray<string>;
  const AActiveProjectDb, AFilePath: string;
  const AContains: TDbContainsFileFunc): TArray<string>;

/// <summary>Reads the docs.complexity_min threshold used by the doc/hover
/// verbs (`document --qname/--unit/--project`, `document-all`, and
/// `hover`). Gates the 'Complexity:' line at RENDER time (v(ADP2 T3) in
/// DRagLint.Doc.Regions.TDocRegions.RenderFactsBlock/FormatPhase2FactLines --
/// v(ADP2 T9) for hover's call) -- changing this value never needs a
/// reindex, since the raw Cyclomatic/BodyLoc values already live in the
/// index and only this display gate changes. Loads the manifest the same
/// way every other doc-verb loader does (engine dir beside the exe, current
/// working dir walking up for a local .drag-lint.json override). Lives here
/// (not in DRagLint.CLI, where earlier Phase 2 tasks first added it) so
/// BOTH DRagLint.CLI.DoHover and DRagLint.LSP.Server.HandleHover can load
/// the identical threshold `document` uses -- the LSP server does not (and
/// must not, to avoid a unit cycle) depend on the CLI unit.</summary>
/// <returns>The configured docs.complexity_min value. Best-effort: any load
/// failure (missing files, malformed JSON) falls back to 10
/// (TDocSettings.Defaults.ComplexityMin), so a doc/hover verb never errors
/// out over a manifest problem.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.LSP.Server.TLSPServer.ComputeHoverAt (DRagLint.LSP.Server.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Index.Manifest.TManifestIO.Load, ParamStr, System.SysUtils.ExtractFilePath, System.SysUtils.GetCurrentDir</para>
/// <para>Returns: DocManifest.Docs.ComplexityMin; 10</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Index.Manifest.TManifestIO.Load"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.GetCurrentDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadDocComplexityMin: Integer;

/// <summary>Reads the 'Catches:' fact knob (docs.dialog_routines and
/// docs.max_handles) for every renderer of the managed facts block --
/// `document`, doc-drift, `hover` and the LSP -- through the same manifest
/// discovery LoadDocComplexityMin uses, and for the same reason it lives here
/// rather than in DRagLint.CLI: the LSP server must load the IDENTICAL set
/// `document` writes with, or hover and the file disagree.</summary>
/// <returns>The configured options. Best-effort: any load failure falls back
/// to TDocHandlesOptions.Defaults (the VCL four, cap 8), so a doc verb never
/// errors out over a manifest problem.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.DoDocument (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentAll (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentProject (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoDocumentUnit (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.DocRenderOptionsFor (DRagLint.CLI.LintRun.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Core.Model.TDocHandlesOptions.Defaults, DRagLint.Index.Manifest.TManifestIO.Load, ParamStr, System.SysUtils.ExtractFilePath, System.SysUtils.GetCurrentDir</para>
/// <para>Returns: TDocHandlesOptions.Defaults; DocManifest.Docs.Handles</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.Model.TDocHandlesOptions.Defaults"/>
/// <seealso cref="DRagLint.Index.Manifest.TManifestIO.Load"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.GetCurrentDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadDocHandlesOptions: TDocHandlesOptions;

/// <summary>A manifest key's value when it is a JSON OBJECT; nil when the key is absent.</summary>
/// <param name="AParent">The object that holds the key; must not be nil.</param>
/// <param name="AKey">The key name.</param>
/// <param name="AParentPath">AParent's own key path ('' at the root), used only in the message.</param>
/// <returns>The value, owned by AParent; nil when AKey is absent.</returns>
/// <exception cref="EManifestError">AKey is present with another JSON type (null
/// included): '&lt;key path&gt;: expected object, got &lt;type&gt;'.</exception>
/// <remarks>
/// Shared by every reader of a drag-lint JSON config (the manifest and the
/// CLI's .drag-lint.json defaults) so a wrong type is named the same way everywhere.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), DRagLint.Index.ManifestWrite.AppendSectionToText (DRagLint.Index.ManifestWrite.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.GetTyped, TJSONObject</para>
/// <para>Returns: TJSONObject(GetTyped(AParent, AKey, AParentPath, TJSONObject, 'object'))</para>
/// <seealso cref="DRagLint.Index.Manifest.GetTyped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetManifestObject(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONObject;

/// <summary>A manifest key's value when it is a JSON ARRAY; nil when the key is absent.</summary>
/// <param name="AParent">The object that holds the key; must not be nil.</param>
/// <param name="AKey">The key name.</param>
/// <param name="AParentPath">AParent's own key path ('' at the root), used only in the message.</param>
/// <returns>The value, owned by AParent; nil when AKey is absent.</returns>
/// <exception cref="EManifestError">AKey is present with another JSON type:
/// '&lt;key path&gt;: expected array, got &lt;type&gt;'.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Manifest.ParseGroups (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.ParseProtocols (DRagLint.Index.Manifest.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas), DRagLint.Index.ManifestWrite.AppendSectionToText (DRagLint.Index.ManifestWrite.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.GetTyped, TJSONArray</para>
/// <para>Returns: TJSONArray(GetTyped(AParent, AKey, AParentPath, TJSONArray, 'array'))</para>
/// <seealso cref="DRagLint.Index.Manifest.GetTyped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetManifestArray(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONArray;

/// <summary>A manifest key's value when it is a JSON BOOLEAN; nil when the key is absent.</summary>
/// <param name="AParent">The object that holds the key; must not be nil.</param>
/// <param name="AKey">The key name.</param>
/// <param name="AParentPath">AParent's own key path ('' at the root), used only in the message.</param>
/// <returns>The value, owned by AParent; nil when AKey is absent.</returns>
/// <exception cref="EManifestError">AKey is present with another JSON type (a
/// quoted "yes" included): '&lt;key path&gt;: expected boolean, got &lt;type&gt;'.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), DRagLint.Index.Manifest.ParseSection (DRagLint.Index.Manifest.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.GetTyped, TJSONBool</para>
/// <para>Returns: TJSONBool(GetTyped(AParent, AKey, AParentPath, TJSONBool, 'boolean'))</para>
/// <seealso cref="DRagLint.Index.Manifest.GetTyped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetManifestBool(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONBool;

/// <summary>A manifest key's value when it is a JSON NUMBER; nil when the key is absent.</summary>
/// <param name="AParent">The object that holds the key; must not be nil.</param>
/// <param name="AKey">The key name.</param>
/// <param name="AParentPath">AParent's own key path ('' at the root), used only in the message.</param>
/// <returns>The value, owned by AParent; nil when AKey is absent.</returns>
/// <exception cref="EManifestError">AKey is present with another JSON type (a
/// quoted number included): '&lt;key path&gt;: expected number, got &lt;type&gt;'.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LoadConfigDefaults (DRagLint.CLI.pas), DRagLint.Index.Manifest.TManifestIO.ParseTextEx (DRagLint.Index.Manifest.pas)</para>
/// <para>Calls: DRagLint.Index.Manifest.GetTyped, TJSONNumber</para>
/// <para>Returns: TJSONNumber(GetTyped(AParent, AKey, AParentPath, TJSONNumber, 'number'))</para>
/// <seealso cref="DRagLint.Index.Manifest.GetTyped"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GetManifestNumber(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONNumber;

implementation

uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding, { TSourceFile }
  Winapi.Windows           { SetEnvironmentVariable -- the migrate note's once-per-process-tree flag }
  , System.Win.Registry    { MachineManifestPaths: the IDE plugin's ExePath (read-only) }
  , DRagLint.Core.JsonFile   { WriteJsonFileAtomic -- pretty, no BOM, atomic }
  ;

{ ---------------------------------------------------------------------- }
{  Helpers                                                                 }
{ ---------------------------------------------------------------------- }

var
  { One WARNING per bad file per process. A single command loads the manifest
    from several places (Run's --project default, the verb's own resolution,
    the size guard), and the same line three times reads like three problems.
    Guarded because the LSP server loads from more than one thread. }
  GLoadWarned    : TDictionary<string, Boolean>;
  GLoadWarnedLock: TObject;

{ True the FIRST time AKey ('<file>: <message>') is seen in this process. }
function FirstLoadWarning(const AKey: string): Boolean;
begin
  TMonitor.Enter(GLoadWarnedLock);
  try
    Result:= not GLoadWarned.ContainsKey(AKey);
    if Result then GLoadWarned.Add(AKey, True);
  finally
    TMonitor.Exit(GLoadWarnedLock);
  end;
end;

{ FAIL CLOSED (2.2 ISOGUARD): does this manifest root ask for isolation? True when the top-level
  "isolated" is the JSON boolean true -- and ALSO when the key is present but not a boolean
  ("true", 1) or sits under "settings", where the engine never looked: a misspelt isolation must
  not read as "not isolated". Each such case warns ONCE per process on stderr, naming APath
  (skipped when AWarn is False or APath is empty). }
function IsolatedKeyIsTrue(ARoot: TJSONObject; const APath: string; AWarn: Boolean): Boolean;
var
  VTop     : TJSONValue;
  VSettings: TJSONValue;
  Problem  : string;
begin
  Result:= False;
  if ARoot = nil then Exit;
  VTop:= ARoot.GetValue('isolated');
  VSettings:= ARoot.GetValue('settings');
  VSettings:= if VSettings is TJSONObject then TJSONObject(VSettings).GetValue('isolated') else nil;
  Problem:= if (VTop <> nil) and (VTop is not TJSONBool) then 'the "isolated" key must be a JSON boolean (true), not ' + VTop.ToJSON
    else if VSettings <> nil then '"isolated" sits under "settings", where the engine does not read it'
    else '';
  Result:= ((VTop is TJSONBool) and TJSONBool(VTop).AsBoolean) or (Problem <> '');
  if (Problem <> '') and AWarn and (APath <> '') and FirstLoadWarning(APath + ': ' + Problem) then
    Writeln(ErrOutput, 'WARNING: ', APath, ': ', Problem, '. Treating this engine as "isolated": true (fail closed). ' +
      'Fix: write  "isolated": true  as a top-level key of that file, outside "settings" -- or delete the key.');
end;
function JsonStrArr(const AArr: TJSONArray): TArray<string>;
var
  I: Integer;
begin
  if AArr = nil then
  begin
    Result:= nil;
    Exit;
  end;
  SetLength(Result, AArr.Count);
  for I:= 0 to AArr.Count - 1 do Result[I]:= AArr.Items[I].Value;
end;

{ Accept either a bare string or an array of strings.
  The string "all" or "*" maps to ['*']. }
function ParseStringOrArray(const AVal: TJSONValue): TArray<string>;
var
  S: string;
begin
  Result:= nil;
  if AVal = nil then Exit;
  if AVal is TJSONArray then
  begin
    Result:= JsonStrArr(TJSONArray(AVal));
    Exit;
  end;
  S:= AVal.Value;
  if (S = 'all') or (S = '*') then Result:= ['*']
  else Result:= [S];
end;

function ParseProjectsIndexing(const S: string): TProjectsIndexing;
begin
  if SameText(S, 'perGroup') then Result:= piPerGroup
  else if SameText(S, 'single') then Result:= piSingle
  else Result:= piPerProject;
end;

function ProjectsIndexingToStr(const V: TProjectsIndexing): string;
begin
  case V of
    piPerGroup: Result:= 'perGroup';
    piSingle  : Result:= 'single';
    else Result:= 'perProject';
  end;
end;

{ TYPED GETTERS (1.20.4 Task 4). Every read of a typed manifest key goes
  through one of these instead of an unchecked `as`: a wrong type used to raise
  EInvalidCast, whose message ("Invalid class typecast") named neither the key
  nor the file, so a user could not tell which line of their manifest was bad.
  Each getter returns nil when the key is ABSENT (the caller keeps its default)
  and raises EManifestError naming the key path and both types when it is
  PRESENT with the wrong type -- JSON null included, exactly as the old cast
  refused it. }

{ The JSON type name of AValue, in JSON's own vocabulary. TJSONNumber derives
  from TJSONString, so it is tested first. }
function JsonTypeName(const AValue: TJSONValue): string;
begin
  if      AValue is TJSONObject then Result:= 'object'
  else if AValue is TJSONArray  then Result:= 'array'
  else if AValue is TJSONBool   then Result:= 'boolean'
  else if AValue is TJSONNumber then Result:= 'number'
  else if AValue is TJSONString then Result:= 'string'
  else if AValue is TJSONNull   then Result:= 'null'
  else Result:= AValue.ClassName;
end;

{ 'parent.key', or just 'key' at the root. }
function KeyPath(const AParentPath, AKey: string): string;
begin
  Result:= if AParentPath = '' then AKey else AParentPath + '.' + AKey;
end;

{ The key's value, or nil when absent; raises unless it is an AClass. }
function GetTyped(const AParent: TJSONObject; const AKey, AParentPath: string;
  const AClass: TClass; const AExpected: string): TJSONValue;
begin
  Result:= AParent.GetValue(AKey);
  if (Result <> nil) and not (Result is AClass) then
    raise EManifestError.CreateFmt('%s: expected %s, got %s',
      [KeyPath(AParentPath, AKey), AExpected, JsonTypeName(Result)]);
end;

function GetManifestObject(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONObject;
begin
  Result:= TJSONObject(GetTyped(AParent, AKey, AParentPath, TJSONObject, 'object'));
end;

function GetManifestArray(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONArray;
begin
  Result:= TJSONArray(GetTyped(AParent, AKey, AParentPath, TJSONArray, 'array'));
end;

function GetManifestBool(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONBool;
begin
  Result:= TJSONBool(GetTyped(AParent, AKey, AParentPath, TJSONBool, 'boolean'));
end;

function GetManifestNumber(const AParent: TJSONObject; const AKey, AParentPath: string): TJSONNumber;
begin
  Result:= TJSONNumber(GetTyped(AParent, AKey, AParentPath, TJSONNumber, 'number'));
end;

{ The manifest text parsed to its root VALUE, or nil for empty or
  whitespace-only text (a blank file is "no settings", not malformed). Text that
  is not JSON raises EManifestError: ParseJSONValue used to return nil for it
  and ParseTextEx then yielded an EMPTY manifest in silence, so a local file
  with a stray comma quietly handed the run to the global manifest. The caller
  owns the result. }
function ParseManifestRoot(const AJson: string): TJSONValue;
begin
  Result:= nil;
  if Trim(AJson) = '' then Exit;
  try
    Result:= TJSONObject.ParseJSONValue(AJson, False, True);
  except
    on E: Exception do Exception.RaiseOuterException(EManifestError.Create('(root): not valid JSON -- ' + E.Message));
  end;
  if Result = nil then raise EManifestError.Create('(root): not valid JSON');
end;

{ APath is this section's own key path ('indexes.sections[2]'), for messages. }
function ParseSection(const AObj: TJSONObject; const APath: string): TIndexSection;
var
  V: TJSONValue;
  B: TJSONBool ;
begin
  Result:= Default(TIndexSection);
  Result.UseIgnoreFiles:= True;
  Result.SqlOnlyMS     := True;

  V:= AObj.GetValue('name');
  if V <> nil then Result.Name:= V.Value;

  V:= AObj.GetValue('db');
  if V <> nil then Result.Db:= V.Value;

  V:= AObj.GetValue('source');
  if V <> nil then Result.Source:= V.Value;

  V:= AObj.GetValue('platforms');
  if V <> nil then Result.Platforms:= ParseStringOrArray(V);

  V:= AObj.GetValue('include');
  if V is TJSONArray then Result.Include:= JsonStrArr(TJSONArray(V))
  else if (V <> nil) then Result.Include:= [V.Value];

  V:= AObj.GetValue('exclude');
  if V is TJSONArray then Result.Exclude:= JsonStrArr(TJSONArray(V))
  else if (V <> nil) then Result.Exclude:= [V.Value];

  V:= AObj.GetValue('includeOnly');
  if V is TJSONArray then Result.IncludeOnly:= JsonStrArr(TJSONArray(V))
  else if (V <> nil) then Result.IncludeOnly:= [V.Value];

  { useIgnoreFiles: accept also legacy 'useGitignore' key (back-compat) }
  B:= GetManifestBool(AObj, 'useIgnoreFiles', APath);
  if B <> nil then Result.UseIgnoreFiles:= B.AsBoolean
  else
  begin
    B:= GetManifestBool(AObj, 'useGitignore', APath);
    if B <> nil then Result.UseIgnoreFiles:= B.AsBoolean;
  end;

  V:= AObj.GetValue('dedupAgainst');
  if V <> nil then Result.DedupAgainst:= ParseStringOrArray(V);

  B:= GetManifestBool(AObj, 'sqlOnlyMS', APath);
  if B <> nil then Result.SqlOnlyMS:= B.AsBoolean;

  { a string names the library; TJSONNumber is a TJSONString too and stays a type error }
  V:= AObj.GetValue('libraryResolve');
  if (V is TJSONString) and (V is not TJSONNumber) then
  begin
    Result.LibraryResolve:= True;
    Result.LibraryResolveName:= Trim(TJSONString(V).Value);
    if Result.LibraryResolveName = '' then Result.LibraryResolveName:= '""'; { named, but with nothing: the error comes where it is used }
  end
  else
  begin
    B:= GetManifestBool(AObj, 'libraryResolve', APath);
    if B <> nil then Result.LibraryResolve:= B.AsBoolean;
  end;

  V:= AObj.GetValue('studio');
  if V <> nil then Result.Studio:= V.Value;

  V:= AObj.GetValue('targetCompiler');
  if V <> nil then Result.TargetCompiler:= Trim(V.Value);

  V:= AObj.GetValue('defines');
  if V <> nil then Result.Defines:= ParseStringOrArray(V);
end; // function

{ ---------------------------------------------------------------------- }
{  TIndexSettings                                                          }
{ ---------------------------------------------------------------------- }

class function TIndexSettings.Defaults: TIndexSettings;
begin
  Result:= Default(TIndexSettings);
  Result.CurrentProjectsIndexing:= piPerProject;
  Result.DefaultPlatform        := 'Win32';
  Result.SizeGuardMB            := 1500;
  Result.EnginePath             := 'auto';
  Result.MaxJobs                := 0;
  Result.MaxParseFileKB         := 2048;
  Result.RationaleMask           := True;
end;

{ ---------------------------------------------------------------------- }
{  TDocSettings                                                            }
{ ---------------------------------------------------------------------- }

class function TDocSettings.Defaults: TDocSettings;
begin
  Result:= Default(TDocSettings);
  Result.MaxReturnCases          := 20;
  Result.MaxCallers              := 5;
  Result.AccessorTrivialMaxLines := 2;  // ADP1 T2: ON by default (see field comment).
  Result.ComplexityMin           := 10; // ADP2 T3: see field comment.
  Result.Handles                 := TDocHandlesOptions.Defaults; // gap 3: see field comment.
end;

{ ---------------------------------------------------------------------- }
{  TIndexManifest                                                          }
{ ---------------------------------------------------------------------- }

function TIndexManifest.FindSection(const AName: string; out ASection: TIndexSection): Boolean;
var
  I: Integer;
begin
  for I:= 0 to High(Sections) do
    if SameText(Sections[I].Name, AName) then
    begin
      ASection:= Sections[I];
      Exit(True);
    end;
  Result:= False;
  ASection:= Default(TIndexSection);
end;

{ ---------------------------------------------------------------------- }
{  TManifestIO.ParseTextEx                                                 }
{ ---------------------------------------------------------------------- }

function ParseGroups(const pGroups: TJSONObject): TArray<TIndexGroup>;
begin
  Result:= nil;
  if pGroups = nil then
    Exit;
  for var Pair in pGroups do
  begin
    var Group: TIndexGroup;
    Group.Name:= Pair.JsonString.Value;
    var Names:= GetManifestArray(pGroups, Group.Name, 'indexes.groups');
    Group.Sections:= if Names = nil then nil else JsonStrArr(Names);
    Result:= Result + [Group];
  end;
end;

function ParseProtocols(const pProtocols: TJSONArray): TArray<TIndexProtocol>;
begin
  Result:= nil;
  if pProtocols = nil then
    Exit;
  for var Item in pProtocols do
    if Item is TJSONObject then
    begin
      var Protocol: TIndexProtocol;
      Protocol.Values:= Item.GetValue<string>('values', '');
      Protocol.Name:= Item.GetValue<string>('name', Protocol.Values);
      Protocol.Transport:= Item.GetValue<string>('transport', '');
      var Send:= GetManifestArray(TJSONObject(Item), 'send', 'indexes.protocols');
      Protocol.Send:= if Send = nil then nil else JsonStrArr(Send);
      Result:= Result + [Protocol];
    end;
end;

class function TManifestIO.ParseTextEx(const AJson, ARootDir: string; out ASettingsKeys: TSettingsKeySet): TIndexManifest;
var
  RootVal  : TJSONValue ;
  Root     : TJSONObject;
  JSettings: TJSONObject;
  JIndexes : TJSONObject;
  JSections: TJSONArray ;
  V        : TJSONValue ;
  N        : TJSONNumber;
  I        : Integer    ;
begin
  Result:= Default(TIndexManifest);
  Result.RootDir:= ARootDir;
  Result.Settings:= TIndexSettings.Defaults;
  Result.Docs:= TDocSettings.Defaults;
  ASettingsKeys:= [];

  { Parse into the base TJSONValue FIRST and free THAT: `ParseJSONValue(..) as
    TJSONObject` raised EInvalidCast on a root that parses but is not an object
    (e.g. `[]`) before the assignment completed, leaking the parsed value --
    the same leak DRagLint.Project.OwnRoots fixed. }
  RootVal:= ParseManifestRoot(AJson);
  if RootVal = nil then Exit;
  try
    if RootVal is not TJSONObject then
      raise EManifestError.Create('(root): expected object, got ' + JsonTypeName(RootVal));
    Root:= TJSONObject(RootVal);

    { -- settings block -- }
    JSettings:= GetManifestObject(Root, 'settings', '');
    if JSettings <> nil then
    begin
      V:= JSettings.GetValue('currentProjectsIndexing');
      if (V <> nil) and (V.Value <> '') then
      begin
        Result.Settings.CurrentProjectsIndexing:= ParseProjectsIndexing(V.Value);
        Include(ASettingsKeys, skCurrentProjectsIndexing);
      end;

      V:= JSettings.GetValue('defaultPlatform');
      if (V <> nil) and (V.Value <> '') then
      begin
        Result.Settings.DefaultPlatform:= V.Value;
        Include(ASettingsKeys, skDefaultPlatform);
      end;

      N:= GetManifestNumber(JSettings, 'sizeGuardMB', 'settings');
      if N <> nil then
      begin
        Result.Settings.SizeGuardMB:= N.AsInt;
        Include(ASettingsKeys, skSizeGuardMB);
      end;

      V:= JSettings.GetValue('enginePath');
      if (V <> nil) and (V.Value <> '') then
      begin
        Result.Settings.EnginePath:= V.Value;
        Include(ASettingsKeys, skEnginePath);
      end;

      N:= GetManifestNumber(JSettings, 'maxJobs', 'settings');
      if N <> nil then
      begin
        Result.Settings.MaxJobs:= N.AsInt;
        Include(ASettingsKeys, skMaxJobs);
      end;

      N:= GetManifestNumber(JSettings, 'maxParseFileKB', 'settings');
      if N <> nil then
      begin
        { 0 in JSON means "use default 2048"; a negative value disables the
          guard (unlimited). CLI --max-file-kb 0 overrides to unlimited after
          this is applied. }
        var KB:= N.AsInt;
        if KB = 0 then KB:= 2048;
        Result.Settings.MaxParseFileKB:= KB;
        Include(ASettingsKeys, skMaxParseFileKB);
      end;

      { 1.67 COND-SEL: 'auto' / 'off'; the CLI says so when a value is neither. }
      V:= JSettings.GetValue('conditionalCopies');
      if (V <> nil) and (Trim(V.Value) <> '') then
      begin
        Result.Settings.ConditionalCopies:= LowerCase(Trim(V.Value));
        Include(ASettingsKeys, skConditionalCopies);
      end;

      { 1.70: flags the engine reads from the file itself; kept in the model so Save round-trips them. }
      V:= JSettings.GetValue('ignoreLocalConfig');
      Result.Settings.IgnoreLocalConfig:= (V is TJSONBool) and TJSONBool(V).AsBoolean;
      V:= JSettings.GetValue('rationaleMask');
      if V is TJSONBool then
      begin
        Result.Settings.RationaleMask:= TJSONBool(V).AsBoolean;
        Include(ASettingsKeys, skRationaleMask);
      end;
      V:= JSettings.GetValue('studio');
      if (V <> nil) and (Trim(V.Value) <> '') then Result.Settings.Studio:= Trim(V.Value);
    end; // if

    V:= Root.GetValue(ISOLATED_KEY);
    Result.Isolated:= IsolatedKeyIsTrue(Root, '', False);

    { -- docs block -- }
    var JDocs: TJSONObject:= GetManifestObject(Root, 'docs', '');
    if JDocs <> nil then
    begin
      var ND: TJSONNumber:= GetManifestNumber(JDocs, 'max_return_cases', 'docs');
      if ND <> nil then
      begin
        Result.Docs.MaxReturnCases:= ND.AsInt;
        Include(ASettingsKeys, skMaxReturnCases);
      end;

      var NC: TJSONNumber:= GetManifestNumber(JDocs, 'max_callers', 'docs');
      if NC <> nil then
      begin
        Result.Docs.MaxCallers:= NC.AsInt;
        Include(ASettingsKeys, skMaxCallers);
      end;

      // ADP1 T2: docs.accessor_trivial_max_lines -- OVERRIDES the code
      // default of 2 when present; absent leaves Result.Docs.AccessorTrivialMaxLines
      // at the Defaults() value already seeded above (the filter stays ON).
      var NA: TJSONNumber:= GetManifestNumber(JDocs, 'accessor_trivial_max_lines', 'docs');
      if NA <> nil then
      begin
        Result.Docs.AccessorTrivialMaxLines:= NA.AsInt;
        Include(ASettingsKeys, skAccessorTrivialMaxLines);
      end;

      // ADP2 T3: docs.complexity_min -- OVERRIDES the code default of 10 when
      // present; absent leaves Result.Docs.ComplexityMin at the Defaults()
      // value already seeded above.
      var NCx: TJSONNumber:= GetManifestNumber(JDocs, 'complexity_min', 'docs');
      if NCx <> nil then
      begin
        Result.Docs.ComplexityMin:= NCx.AsInt;
        Include(ASettingsKeys, skComplexityMin);
      end;

      // gap 3 (Catches:): docs.dialog_routines -- an ARRAY of routine names.
      // Present REPLACES the built-in set, and an explicit [] is the off
      // switch, so the key is recorded as present even when it is empty --
      // the merge must carry "none" over the global default, not drop it.
      // A non-string element is skipped rather than failing the whole load.
      var JDlg: TJSONArray:= GetManifestArray(JDocs, 'dialog_routines', 'docs');
      if JDlg <> nil then
      begin
        Result.Docs.Handles.DialogRoutines:= nil;
        for var JName in JDlg do
          if (JName is TJSONString) and (Trim(JName.Value) <> '') then
            Result.Docs.Handles.DialogRoutines:= Result.Docs.Handles.DialogRoutines + [Trim(JName.Value)];
        Include(ASettingsKeys, skDialogRoutines);
      end;

      var NH: TJSONNumber:= GetManifestNumber(JDocs, 'max_handles', 'docs');
      if NH <> nil then
      begin
        Result.Docs.Handles.MaxHandles:= NH.AsInt;
        Include(ASettingsKeys, skMaxHandles);
      end;
    end;

    { -- indexes block -- }
    JIndexes:= GetManifestObject(Root, 'indexes', '');
    if JIndexes <> nil then
    begin
      Include(ASettingsKeys, skIndexes);
      V:= JIndexes.GetValue('outDir');
      if (V <> nil) and (V.Value <> '') then Result.OutDir:= TInstalledLayout.ExpandOutDir(V.Value);

      V:= JIndexes.GetValue('exclude');
      if V is TJSONArray then Result.GlobalExclude:= JsonStrArr(TJSONArray(V));

      JSections:= GetManifestArray(JIndexes, 'sections', 'indexes');
      if JSections <> nil then
      begin
        SetLength(Result.Sections, JSections.Count);
        for I:= 0 to JSections.Count - 1 do
          if JSections.Items[I] is TJSONObject then Result.Sections[I]:= ParseSection(TJSONObject(JSections.Items[I]), Format('indexes.sections[%d]', [I]));
      end;
      Result.Groups:= ParseGroups(GetManifestObject(JIndexes, 'groups', 'indexes'));
      Result.Protocols:= ParseProtocols(GetManifestArray(JIndexes, 'protocols', 'indexes'));
    end; // if
    if Result.OutDir = '' then Result.OutDir:= TInstalledLayout.DefaultOutDir(ARootDir);
  finally
    RootVal.Free;
  end; // try
end; // function

{ ---------------------------------------------------------------------- }
{  TManifestIO.ParseText                                                   }
{ ---------------------------------------------------------------------- }

class function TManifestIO.ParseText(const AJson, ARootDir: string): TIndexManifest;
var
  Keys: TSettingsKeySet;
begin
  Result:= ParseTextEx(AJson, ARootDir, Keys);
end;

{ ---------------------------------------------------------------------- }
{  Raw single-key reads (1.70 CFGISOLATE)                                  }
{ ---------------------------------------------------------------------- }

{ The parsed root object of a manifest file; nil when the file is missing, unreadable or not
  a JSON object. The caller frees it. Silent: Load is the one that reports a broken file. }
function ParseManifestFile(const APath: string): TJSONObject;
begin
  Result:= nil;
  if not SettledFileExists(APath) then Exit;
  try
    var Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(APath));
    if Root is TJSONObject then Result:= TJSONObject(Root) else Root.Free;
  except
    on E: Exception do Result:= nil; // an unreadable manifest is reported by Load; the raw read answers "absent"
  end;
end;

{ True when APath's manifest asks for isolation (IsolatedKeyIsTrue: fail closed, warns). }
function ManifestIsolated(const APath: string): Boolean;
begin
  var Root:= ParseManifestFile(APath);
  try
    Result:= IsolatedKeyIsTrue(Root, APath, True);
  finally
    Root.Free;
  end;
end;
{ The trimmed string value of APath's settings.AKey; '' when absent or not a string. }
function ManifestFileSetting(const APath, AKey: string): string;
begin
  Result:= '';
  var Root:= ParseManifestFile(APath);
  try
    var JSettings:= if Root = nil then nil else Root.GetValue('settings');
    var V:= if JSettings is TJSONObject then TJSONObject(JSettings).GetValue(AKey) else nil;
    if V is TJSONString then Result:= Trim(V.Value);
  finally
    Root.Free;
  end;
end;

{ The exe-dir drag-lint.json of pEngineDir says "isolated": true. }
function ExeDirIsolated(const pEngineDir: string): Boolean;
begin
  Result:= (pEngineDir <> '') and
    ManifestIsolated(TPath.Combine(pEngineDir, 'drag-lint.json'));
end;

{ ---------------------------------------------------------------------- }
{  TInstalledLayout                                                        }
{ ---------------------------------------------------------------------- }

class function TInstalledLayout.Enabled: Boolean;
begin
  var Value:= GetEnvironmentVariable(LAYOUT_ENV);
  Result:= if Value = '' then DEFAULT_LAYOUT_V2 else SameText(Value, LAYOUT_V2);
end;

class function TInstalledLayout.AppDataManifestFor(const pAppDataRoot: string): string;
begin
  Result:= if pAppDataRoot = '' then '' else TPath.Combine(pAppDataRoot, 'drag-lint\drag-lint.json');
end;

class function TInstalledLayout.WriteTarget(const pEngineDir: string): string;
begin
  var Located:= ManifestLocation(pEngineDir);
  Result:= Located.Path;
  if Located.Exists or (Located.Origin <> moExeDir) or not Enabled then Exit;
  var Roaming:= AppDataManifestFor(GetEnvironmentVariable('APPDATA'));
  if Roaming <> '' then Result:= Roaming;
end;

class function TInstalledLayout.ExpandOutDir(const pValue: string): string;
begin
  if not Enabled then Exit(pValue);
  Result:= '';
  var Rest:= pValue;
  var Open:= Pos('%', Rest);
  while Open > 0 do
  begin
    var Close:= Pos('%', Rest, Open + 1);
    if Close = 0 then Break;
    var Name := Copy(Rest, Open + 1, Close - Open - 1);
    var Value:= if Name = '' then '' else GetEnvironmentVariable(Name);
    if Value = '' then
    begin
      { unset name or %%: keep the opening % literally, rescan from the closing one }
      Result:= Result + Copy(Rest, 1, Open);  // dl:ok concat-in-loop@57e8 -- REVIEWED 2026-11-08 (X5P): one outDir value (a path, a few % pairs) per manifest load; O(n^2) on n < 300 chars
      Delete(Rest, 1, Open);
    end
    else
    begin
      Result:= Result + Copy(Rest, 1, Open - 1) + Value;
      Delete(Rest, 1, Close);
    end;
    Open:= Pos('%', Rest);
  end;
  Result:= Result + Rest;
end;

class function TInstalledLayout.DefaultOutDir(const pRootDir: string): string;
begin
  Result:= '';
  if (pRootDir = '') or not Enabled then Exit;
  var Roaming:= AppDataManifestFor(GetEnvironmentVariable('APPDATA'));
  if (Roaming <> '') and SameText(IncludeTrailingPathDelimiter(TPath.GetFullPath(pRootDir)),
    IncludeTrailingPathDelimiter(ExtractFileDir(Roaming))) then
    Result:= LibraryDir;
end;

class function TInstalledLayout.ResolveManifest(const pExplicit, pAppDataRoot, pEngineDir: string;
  pLayoutV2: Boolean): TManifestLocation;
const
  MANIFEST_FILE = 'drag-lint.json';
  PRODUCT_DIR = 'drag-lint';
begin
  Result:= Default(TManifestLocation);
  if pExplicit <> '' then
  begin
    Result.Path   := TPath.GetFullPath(pExplicit);
    Result.RootDir:= ExtractFilePath(Result.Path);
    Result.Origin := moExplicit;
    Result.Exists := SettledFileExists(Result.Path);
    Exit;
  end;
  if pLayoutV2 and (pAppDataRoot <> '') then
  begin
    var Candidate:= TPath.Combine(TPath.Combine(pAppDataRoot, PRODUCT_DIR), MANIFEST_FILE);
    if SettledFileExists(Candidate) then
    begin
      Result.Path   := Candidate;
      Result.RootDir:= ExtractFilePath(Candidate);
      Result.Origin := moAppData;
      Result.Exists := True;
      Exit;
    end;
  end;
  Result.Path   := TPath.Combine(pEngineDir, MANIFEST_FILE);
  Result.RootDir:= pEngineDir;
  Result.Origin := moExeDir;
  Result.Exists := SettledFileExists(Result.Path);
end;

class function TInstalledLayout.ManifestLocation(const pEngineDir: string): TManifestLocation;
begin
  { 1.70 CFGISOLATE: an isolated exe-dir manifest is not displaced by the %APPDATA% one. }
  Result:= ResolveManifest(GetEnvironmentVariable(MANIFEST_ENV), GetEnvironmentVariable('APPDATA'),
    pEngineDir, Enabled and not ExeDirIsolated(pEngineDir));
end;

class function TInstalledLayout.LogDir(const pEngineDir: string): string;
begin
  if not Enabled then Exit(pEngineDir);
  var Local:= GetEnvironmentVariable('LOCALAPPDATA');
  Result:= if Local = '' then '' else TPath.Combine(Local, 'drag-lint\logs');
end;

class function TInstalledLayout.LibraryDir: string;
begin
  var Local:= GetEnvironmentVariable('LOCALAPPDATA');
  Result:= if Enabled and (Local <> '') then TPath.Combine(Local, 'drag-lint\library') else '';
end;

class function TInstalledLayout.OriginName(pOrigin: TManifestOrigin): string;
begin
  case pOrigin of
    moExplicit: Result:= 'explicit';
    moAppData : Result:= 'appdata';
  else
    Result:= 'exe-dir';
  end;
end;

class function TInstalledLayout.MigrationPending(const pEngineDir: string): Boolean;
begin
  if not Enabled or (GetEnvironmentVariable(MANIFEST_ENV) <> '') then Exit(False);
  var Roaming:= AppDataManifestFor(GetEnvironmentVariable('APPDATA'));
  Result:= (Roaming <> '') and not TFile.Exists(Roaming) and (pEngineDir <> '') and
    TFile.Exists(TPath.Combine(pEngineDir, 'drag-lint.json')) and not ExeDirIsolated(pEngineDir);
end;

class function TInstalledLayout.MigrationNote(const pExeManifest: string): string;
begin
  Result:= 'drag-lint: note: installed layout v2 is the default since 2.1, but the manifest still sits beside the engine (' +
    pExeManifest + '). Run "drag-lint manifest migrate --apply" once to move it to %APPDATA%\drag-lint (every DB stays ' +
    'where it is), or set DRAGLINT_LAYOUT=v1 to keep the old layout. Nothing was moved.';
end;

class function TInstalledLayout.MigrationNoteSeen(const pExeManifest: string): Boolean;
begin
  Result:= False;
  var Local: string:= GetEnvironmentVariable('LOCALAPPDATA');
  if Local = '' then Exit;
  var Marker: string:= TPath.Combine(Local, 'drag-lint\migrate-noted.txt');
  if not TFile.Exists(Marker) then Exit;
  try
    for var Line: string in TFile.ReadAllLines(Marker) do
      if SameText(Trim(Line), pExeManifest) then Exit(True);
  except
    on E: Exception do Result:= False; // dl:ok catch-all-not-handled@3a55 -- REVIEWED 2026-12-23 MIGRATENOTE24: an unreadable marker only means the note may repeat
  end;
end;

class procedure TInstalledLayout.MarkMigrationNoted(const pExeManifest: string);
begin
  var Local: string:= GetEnvironmentVariable('LOCALAPPDATA');
  if Local = '' then Exit;
  try
    var Marker: string:= TPath.Combine(Local, 'drag-lint\migrate-noted.txt');
    CreateFolderIfMissing(TPath.GetDirectoryName(Marker));
    TFile.AppendAllText(Marker, pExeManifest + sLineBreak);
  except // dl:ok try-except-swallowed@2bb3 -- REVIEWED 2026-12-23 MIGRATENOTE24: the marker is a convenience; a read-only profile only means the note repeats
    on E: Exception do Exit; // dl:ok catch-all-not-handled@ffe9 -- REVIEWED 2026-12-23 MIGRATENOTE24: best effort: a read-only profile just repeats the note
  end;
end;

{ ---------------------------------------------------------------------- }
{  TManifestIO.Load                                                        }
{ ---------------------------------------------------------------------- }

class function TManifestIO.IgnoresLocalConfig(const AEngineDir: string): Boolean;
begin
  var EnvValue: string:= Trim(GetEnvironmentVariable(NO_USER_DEFAULTS_ENV));
  if (EnvValue <> '') and (EnvValue <> '0') then Exit(True);
  if (AEngineDir <> '') and TFile.Exists(TPath.Combine(AEngineDir, NO_USER_DEFAULTS_MARKER)) then Exit(True);
  if IsIsolated(AEngineDir) then Exit(True);
  Result:= False;
  var Located:= TInstalledLayout.ManifestLocation(AEngineDir);
  if not Located.Exists then Exit;
  try
    var Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(Located.Path));
    try
      var JSettings:= if Root is TJSONObject then TJSONObject(Root).GetValue('settings') else nil;
      var JKey:= if JSettings is TJSONObject then TJSONObject(JSettings).GetValue('ignoreLocalConfig') else nil;
      Result:= (JKey is TJSONBool) and TJSONBool(JKey).AsBoolean;
    finally
      Root.Free;
    end;
  except
    on E: Exception do Result:= False; // an unreadable manifest is reported by Load; the opt-in simply stays off
  end;
end;

class function TManifestIO.IsIsolated(const AEngineDir: string): Boolean;
begin
  var Explicit:= Trim(GetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV));
  if (Explicit <> '') and ManifestIsolated(TPath.GetFullPath(Explicit)) then Exit(True);
  Result:= ExeDirIsolated(AEngineDir);
end;

class function TManifestIO.MachineManifestPaths(const AEngineDir: string): TArray<string>;
const
  PLUGIN_KEY = 'Software\drag-lint\DelphiPlugin';
var
  Found: TList<string>;
  Own: TArray<string>;

  procedure AddCandidate(const APath: string);
  begin
    if (APath = '') or TPath.IsRelativePath(APath) or not TFile.Exists(APath) then Exit;
    var Full: string:= ExpandFileName(APath);
    for var O: string in Own do
      if SameText(O, Full) then Exit;
    for var F: string in Found do
      if SameText(F, Full) then Exit;
    Found.Add(Full);
  end;

begin
  Own:= [];
  if AEngineDir <> '' then Own:= Own + [ExpandFileName(TPath.Combine(AEngineDir, 'drag-lint.json'))];
  var Explicit: string:= Trim(GetEnvironmentVariable(TInstalledLayout.MANIFEST_ENV));
  if Explicit <> '' then Own:= Own + [ExpandFileName(Explicit)];
  Found:= TList<string>.Create;
  try
    AddCandidate(TInstalledLayout.AppDataManifestFor(GetEnvironmentVariable('APPDATA')));
    var Reg:= TRegistry.Create(KEY_READ);
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly(PLUGIN_KEY) and Reg.ValueExists('ExePath') then
      begin
        var ExePath: string:= Trim(Reg.ReadString('ExePath'));
        if (ExePath <> '') and not TPath.IsRelativePath(ExePath) then
          AddCandidate(TPath.Combine(ExtractFilePath(ExePath), 'drag-lint.json'));
      end;
    finally
      Reg.Free;
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

class function TManifestIO.ForeignDbOwner(const AEngineDir, ADbPath: string; out AManifestFile, ASection: string): Boolean;
begin
  Result:= False;
  AManifestFile:= '';
  ASection:= '';
  if ADbPath = '' then Exit;
  var Target: string:= ExpandFileName(ADbPath);
  for var M: string in MachineManifestPaths(AEngineDir) do
  begin
    var Manifest: TIndexManifest;
    try
      Manifest:= ParseText(TSourceFile.ReadAllText(M), ExtractFilePath(M));
    except // dl:ok try-except-swallowed@5384 -- REVIEWED 2026-12-22 ISOWRITE24: an unreadable machine manifest names no DB (documented in ForeignDbOwner remarks)
      on E: Exception do Continue; // dl:ok catch-all-not-handled@bce9 -- REVIEWED 2026-12-22 ISOWRITE24: same: skip the unreadable manifest, the guard protects what parses
    end;
    for var S: TIndexSection in Manifest.Sections do
      if SameText(ExpandSectionDb(Manifest, S), Target) then
      begin
        AManifestFile:= M;
        ASection:= S.Name;
        Exit(True);
      end;
  end;
end;

class function TManifestIO.EngineIsDeployed(const AEngineDir: string): Boolean;
begin
  var Dir:= ExcludeTrailingPathDelimiter(AEngineDir);
  Result:= (Dir <> '') and
    (SameText(ExtractFileName(Dir), 'dll-win32') or SameText(ExtractFileName(Dir), 'dll-win64')) and
    SameText(ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(Dir))), 'third_party');
end;
class function TManifestIO.EngineIsInstalled(const AEngineDir: string): Boolean;

  function Under(const ARoot: string): Boolean;
  begin
    var Root:= IncludeTrailingPathDelimiter(Trim(ARoot));
    Result:= (Length(Root) > 3) and
      IncludeTrailingPathDelimiter(TPath.GetFullPath(AEngineDir)).StartsWith(Root, True);
  end;

begin
  Result:= False;
  if AEngineDir = '' then Exit;
  { setup's install roots; a real %APPDATA% manifest does NOT make a copy installed (2.3 ISOGUARD2) }
  var LocalApp: string:= Trim(GetEnvironmentVariable('LOCALAPPDATA'));
  Result:= Under(GetEnvironmentVariable('ProgramFiles')) or Under(GetEnvironmentVariable('ProgramFiles(x86)')) or
    (Under(LocalApp) and not Under(TPath.Combine(LocalApp, 'Temp')));
end;

class function TManifestIO.ConfiguredStudio(const AEngineDir: string): string;
begin
  var Located:= TInstalledLayout.ManifestLocation(AEngineDir);
  Result:= if Located.Exists then ManifestFileSetting(Located.Path, 'studio') else '';
end;

class function TManifestIO.LocalConfigPath(const AEngineDir, AStartDir: string): string;
var
  Dir   : string;
  Parent: string;
begin
  Result:= '';
  if IgnoresLocalConfig(AEngineDir) then Exit;
  Dir:= TPath.GetFullPath(AStartDir);
  while Dir <> '' do
  begin
    var Candidate:= TPath.Combine(Dir, LOCAL_CONFIG_NAME);
    if SettledFileExists(Candidate) then Exit(Candidate);
    Parent:= TPath.GetDirectoryName(Dir);
    if (Parent = '') or (Parent = Dir) then Break;
    Dir:= Parent;
  end;
end;

class function TManifestIO.Load(const AEngineDir, AStartDir: string): TIndexManifest;
var
  GlobalPath    : string         ;
  LocalPath     : string         ;
  GlobalManifest: TIndexManifest ;
  LocalManifest : TIndexManifest ;
  LocalKeys     : TSettingsKeySet;
  Content       : string         ;
  HaveGlobal    : Boolean        ;
  HaveLocal     : Boolean        ;
  Errors        : string         ;

  { A bad file is WARNED about (a read verb carries on with what parsed) and
    RECORDED, so a write verb can refuse -- see TIndexManifest.LoadError. }
  procedure NoteLoadError(const APath, AMessage: string);
  begin
    if FirstLoadWarning(APath + ': ' + AMessage) then
      Writeln(ErrOutput, 'WARNING: could not parse config at ', APath, ': ', AMessage);
    if Errors <> '' then Errors:= Errors + '; ';
    Errors:= Errors + APath + ': ' + AMessage;
  end;

begin
  Result:= Default(TIndexManifest);
  HaveGlobal:= False;
  HaveLocal := False;
  LocalKeys:= [];
  Errors:= '';

  { Try global: explicit > (layout v2) %APPDATA% > <AEngineDir>\drag-lint.json (no leading
    dot -- the EXE-side config). See TInstalledLayout. }
  var Located:= TInstalledLayout.ManifestLocation(AEngineDir);
  GlobalPath:= Located.Path;
  if Located.Exists then
  begin
    try
      Content:= TSourceFile.ReadAllText(GlobalPath);
      GlobalManifest:= ParseText(Content, Located.RootDir);
      HaveGlobal:= True;
    except
      on E: Exception do NoteLoadError(GlobalPath, E.Message);
    end;
    { 2.1 N40: v2 is the default; an un-migrated exe-side manifest gets one note per process
      tree, on a console only (the IDE plugin loads this too). Nothing is moved. }
    if IsConsole and (Located.Origin = moExeDir) and (GetEnvironmentVariable(TInstalledLayout.MIGRATE_NOTED_ENV) = '') and
      TInstalledLayout.MigrationPending(AEngineDir) and FirstLoadWarning('migrate-note') then
    begin
      { 2.4 MIGRATENOTE24: shown once per manifest per machine (persisted marker), not per shell. }
      if not TInstalledLayout.MigrationNoteSeen(GlobalPath) then
      begin
        Writeln(ErrOutput, TInstalledLayout.MigrationNote(GlobalPath));
        TInstalledLayout.MarkMigrationNoted(GlobalPath);
      end;
      SetEnvironmentVariable(PChar(TInstalledLayout.MIGRATE_NOTED_ENV), '1');
    end;
  end
  else if Located.Origin = moExplicit then
    NoteLoadError(GlobalPath, 'the explicit manifest (' + TInstalledLayout.MANIFEST_ENV + ' or --manifest) does not exist');

  { Try local: walk AStartDir .. root for .drag-lint.json }
  LocalPath:= LocalConfigPath(AEngineDir, AStartDir);

  if LocalPath <> '' then
  begin
    try
      Content:= TSourceFile.ReadAllText(LocalPath);
      LocalManifest:= ParseTextEx(Content, TPath.GetDirectoryName(LocalPath), LocalKeys);
      HaveLocal:= True;
    except
      on E: Exception do NoteLoadError(LocalPath, E.Message);
    end;
  end;

  if HaveGlobal and HaveLocal then
  begin
    { 1.67 MANIFEST-SAFE (owner ruling 2026-12-06): the "indexes" block -- outDir, exclude,
      sections -- comes from ONE file, never a merge. A local file that declares "indexes"
      replaces the global block whole; a local file without one (CLI defaults only, e.g.
      C:\Projects\.drag-lint.json) leaves the global block as it is. Settings / docs below
      keep their designed per-key override. Incident 2026-12-05: a fixture's local sections
      were appended to the 39 real ones and `index --all` re-indexed real DBs. }
    Result:= GlobalManifest;
    if skIndexes in LocalKeys then
    begin
      Result.OutDir       := LocalManifest.OutDir;
      Result.GlobalExclude:= LocalManifest.GlobalExclude;
      Result.Sections     := LocalManifest.Sections;
      Result.Groups       := LocalManifest.Groups;
      Result.Protocols    := LocalManifest.Protocols;
      { Once per process tree: index --all --jobs sets SHADOW_NOTED_ENV before it spawns its
        workers, which reload this same pair of files. }
      if IsConsole and (GetEnvironmentVariable(SHADOW_NOTED_ENV) = '') and FirstLoadWarning('shadow:' + LocalPath) then
        Writeln(ErrOutput, 'drag-lint: note: ', LocalPath, ' replaces ', GlobalPath,
          ' (its "indexes" block wins whole: only its sections are used, none are merged)');
    end;
    { Settings: local scalars override ONLY when the key was present in the local file }
    if skDefaultPlatform         in LocalKeys then Result.Settings.DefaultPlatform        := LocalManifest.Settings.DefaultPlatform;
    if skEnginePath              in LocalKeys then Result.Settings.EnginePath             := LocalManifest.Settings.EnginePath;
    if skSizeGuardMB             in LocalKeys then Result.Settings.SizeGuardMB            := LocalManifest.Settings.SizeGuardMB;
    if skMaxJobs                 in LocalKeys then Result.Settings.MaxJobs                := LocalManifest.Settings.MaxJobs;
    if skCurrentProjectsIndexing in LocalKeys then Result.Settings.CurrentProjectsIndexing:= LocalManifest.Settings.CurrentProjectsIndexing;
    if skMaxParseFileKB          in LocalKeys then Result.Settings.MaxParseFileKB         := LocalManifest.Settings.MaxParseFileKB;
    if skConditionalCopies       in LocalKeys then Result.Settings.ConditionalCopies      := LocalManifest.Settings.ConditionalCopies;
    if skRationaleMask           in LocalKeys then Result.Settings.RationaleMask          := LocalManifest.Settings.RationaleMask;
    // Docs.* merges PER FIELD (like every Settings.* line above), not as one
    // whole-record copy: a local .drag-lint.json that overrides ONLY
    // max_callers (say) must not silently reset max_return_cases back to
    // LocalManifest's own default -- each key overrides independently.
    if skMaxReturnCases          in LocalKeys then Result.Docs.MaxReturnCases            := LocalManifest.Docs.MaxReturnCases;
    if skMaxCallers              in LocalKeys then Result.Docs.MaxCallers                := LocalManifest.Docs.MaxCallers;
    if skAccessorTrivialMaxLines in LocalKeys then Result.Docs.AccessorTrivialMaxLines   := LocalManifest.Docs.AccessorTrivialMaxLines;
    if skComplexityMin           in LocalKeys then Result.Docs.ComplexityMin             := LocalManifest.Docs.ComplexityMin;
    if skDialogRoutines          in LocalKeys then Result.Docs.Handles.DialogRoutines    := LocalManifest.Docs.Handles.DialogRoutines;
    if skMaxHandles              in LocalKeys then Result.Docs.Handles.MaxHandles        := LocalManifest.Docs.Handles.MaxHandles;
    Result.RootDir:= LocalManifest.RootDir;
  end // if
  else if HaveLocal  then Result:= LocalManifest
  else if HaveGlobal then Result:= GlobalManifest
  else
  begin
    { Neither found: return defaults. Docs must be defaulted explicitly here too
      (Task 10 bugfix) -- Result started as Default(TIndexManifest) above, which
      zero-fills Docs.MaxReturnCases to 0 (enumeration disabled); every OTHER
      branch (HaveLocal, HaveGlobal, both) gets Docs from a ParseText/ParseTextEx
      call that already sets Result.Docs:= TDocSettings.Defaults, so only this
      neither-found fallback was missing it. }
    Result.Settings:= TIndexSettings.Defaults;
    Result.Docs:= TDocSettings.Defaults;
    Result.RootDir:= AStartDir;
    { 1.52.2: say so, once per process, on a console only (the IDE plugin loads this too). }
    if IsConsole and not QuietNoManifest and (Errors = '') and FirstLoadWarning('no-manifest') then
      Writeln(ErrOutput, NoManifestNote(AEngineDir, AStartDir));
  end;
  Result.LoadError:= Errors;
end; // begin

class function TManifestIO.NoManifestNote(const AEngineDir, AStartDir: string): string;
const
  LOCAL_FILE = '.drag-lint.json';
begin
  Result:= '';
  var Located:= TInstalledLayout.ManifestLocation(AEngineDir);
  if Located.Exists then Exit;
  var Walk:= not IgnoresLocalConfig(AEngineDir);
  if Walk then
  begin
    var Dir:= TPath.GetFullPath(AStartDir);
    while Dir <> '' do
    begin
      if TFile.Exists(TPath.Combine(Dir, LOCAL_FILE)) then Exit;
      var Parent:= TPath.GetDirectoryName(Dir);
      if (Parent = '') or (Parent = Dir) then Break;
      Dir:= Parent;
    end;
  end;
  var Looked:= Located.Path;
  var Roaming:= TInstalledLayout.AppDataManifestFor(GetEnvironmentVariable('APPDATA'));
  if TInstalledLayout.Enabled and (Roaming <> '') and not SameText(Roaming, Looked) then
    Looked:= Roaming + ', ' + Looked;
  if Walk then Looked:= Looked + ', and ' + LOCAL_FILE + ' from ' + TPath.GetFullPath(AStartDir) + ' up to the root';
  Result:= 'drag-lint: warning: no drag-lint.json found (looked at ' + Looked + '). Running on defaults: ' +
    'no library index, so rules that need library types report nothing. Put a drag-lint.json beside the ' +
    'engine or set ' + TInstalledLayout.MANIFEST_ENV + ' (--quiet hides this note).';
end;

{ ---------------------------------------------------------------------- }
{  TManifestIO.Validate                                                    }
{ ---------------------------------------------------------------------- }

class function TManifestIO.Validate(const AManifest: TIndexManifest): string;
var
  Names: TStringList  ;
  I    : Integer      ;
  Sec  : TIndexSection;
  DA   : string       ;
  Found: Boolean      ;
  DSec : TIndexSection;
begin
  Result:= '';
  if AManifest.Docs.MaxReturnCases < 0 then Exit('docs.max_return_cases must be >= 0');
  if AManifest.Docs.MaxCallers < 0 then Exit('docs.max_callers must be >= 0');
  if AManifest.Docs.AccessorTrivialMaxLines < 0 then Exit('docs.accessor_trivial_max_lines must be >= 0');
  if AManifest.Docs.ComplexityMin < 0 then Exit('docs.complexity_min must be >= 0');
  if AManifest.Docs.Handles.MaxHandles < 0 then Exit('docs.max_handles must be >= 0');
  Names:= TStringList.Create;
  Names.CaseSensitive:= False;
  try
    { Each section must have a non-empty unique name }
    for I:= 0 to High(AManifest.Sections) do
    begin
      Sec:= AManifest.Sections[I];
      if Sec.Name = '' then
      begin
        Result:= Format('Section %d has an empty name', [I]);
        Exit;
      end;
      if Names.IndexOf(Sec.Name) >= 0 then
      begin
        Result:= Format('Duplicate section name: "%s"', [Sec.Name]);
        Exit;
      end;
      Names.Add(Sec.Name);
    end;

    { Each section must have either Include paths or Source='registry-libraries' }
    for I:= 0 to High(AManifest.Sections) do
    begin
      Sec:= AManifest.Sections[I];
      if (Sec.Source <> 'registry-libraries') and (Length(Sec.Include) = 0) then
      begin
        Result:= Format('Section "%s" has no include paths and source is not registry-libraries', [Sec.Name]);
        Exit;
      end;
    end;

    { Every dedupAgainst name (other than '*') must resolve to a known section }
    for I:= 0 to High(AManifest.Sections) do
    begin
      Sec:= AManifest.Sections[I];
      for DA in Sec.DedupAgainst do
      begin
        if DA = '*' then Continue;
        Found:= AManifest.FindSection(DA, DSec);
        if not Found then
        begin
          Result:= Format('Section "%s" dedupAgainst references unknown section "%s"', [Sec.Name, DA]);
          Exit;
        end;
      end;
    end;
  finally
    Names.Free;
  end; // try
end; // function

{ ---------------------------------------------------------------------- }
{  TManifestIO.ToJson                                                      }
{ ---------------------------------------------------------------------- }

class function TManifestIO.ToJson(const AManifest: TIndexManifest): TJSONObject;
var
  JSettings  : TJSONObject  ;
  JIndexes   : TJSONObject  ;
  JSections  : TJSONArray   ;
  JExclude   : TJSONArray   ;
  JInclude   : TJSONArray   ;
  JSecExclude: TJSONArray   ;
  JIncOnly   : TJSONArray   ;
  JPlats     : TJSONArray   ;
  JDedup     : TJSONArray   ;
  Sec        : TIndexSection;
  S          : string       ;
begin
  Result:= TJSONObject.Create;
  { 1.70: written only when set, like conditionalCopies. }
  if AManifest.Isolated then Result.AddPair(TManifestIO.ISOLATED_KEY, TJSONBool.Create(True));

  { settings }
  JSettings:= TJSONObject.Create;
  Result.AddPair('settings', JSettings);
  JSettings.AddPair('currentProjectsIndexing', ProjectsIndexingToStr(AManifest.Settings.CurrentProjectsIndexing));
  JSettings.AddPair('defaultPlatform', AManifest.Settings.DefaultPlatform);
  JSettings.AddPair('sizeGuardMB', TJSONNumber.Create(AManifest.Settings.SizeGuardMB));
  JSettings.AddPair('enginePath', AManifest.Settings.EnginePath);
  JSettings.AddPair('maxJobs'       , TJSONNumber.Create(AManifest.Settings.MaxJobs       ));
  JSettings.AddPair('maxParseFileKB', TJSONNumber.Create(AManifest.Settings.MaxParseFileKB));
  { 1.67 COND-SEL: written only when set, so a save does not pin today's default into the file. }
  if AManifest.Settings.ConditionalCopies <> '' then
    JSettings.AddPair('conditionalCopies', AManifest.Settings.ConditionalCopies);
  if AManifest.Settings.IgnoreLocalConfig then JSettings.AddPair('ignoreLocalConfig', TJSONBool.Create(True));
  if AManifest.Settings.Studio <> '' then JSettings.AddPair('studio', AManifest.Settings.Studio);
  if not AManifest.Settings.RationaleMask then JSettings.AddPair('rationaleMask', TJSONBool.Create(False));

  { docs }
  var JDocs:= TJSONObject.Create;
  Result.AddPair('docs', JDocs);
  JDocs.AddPair('max_return_cases', TJSONNumber.Create(AManifest.Docs.MaxReturnCases));
  JDocs.AddPair('max_callers', TJSONNumber.Create(AManifest.Docs.MaxCallers));
  JDocs.AddPair('accessor_trivial_max_lines', TJSONNumber.Create(AManifest.Docs.AccessorTrivialMaxLines));
  JDocs.AddPair('complexity_min', TJSONNumber.Create(AManifest.Docs.ComplexityMin));
  { gap 3: written back verbatim, INCLUDING an empty list -- an explicit []
    is the off switch and a round-trip must not turn it back into the default. }
  var JDlg:= TJSONArray.Create;
  for var Name in AManifest.Docs.Handles.DialogRoutines do JDlg.Add(Name);
  JDocs.AddPair('dialog_routines', JDlg);
  JDocs.AddPair('max_handles', TJSONNumber.Create(AManifest.Docs.Handles.MaxHandles));

  { indexes }
  JIndexes:= TJSONObject.Create;
  Result.AddPair('indexes', JIndexes);
  JIndexes.AddPair('outDir', AManifest.OutDir);

  JExclude:= TJSONArray.Create;
  JIndexes.AddPair('exclude', JExclude);
  for S in AManifest.GlobalExclude do JExclude.AddElement(TJSONString.Create(S));

  JSections:= TJSONArray.Create;
  JIndexes.AddPair('sections', JSections);
  for Sec in AManifest.Sections do
  begin
    var JSecObj:= TJSONObject.Create;
    JSections.AddElement(JSecObj);
    JSecObj.AddPair('name', Sec.Name);
    if Sec.Db     <> '' then JSecObj.AddPair('db'    , Sec.Db    );
    if Sec.Source <> '' then JSecObj.AddPair('source', Sec.Source);

    if Length(Sec.Platforms) > 0 then
    begin
      if (Length(Sec.Platforms) = 1) and (Sec.Platforms[0] = '*') then JSecObj.AddPair('platforms', 'all')
      else
      begin
        JPlats:= TJSONArray.Create;
        JSecObj.AddPair('platforms', JPlats);
        for S in Sec.Platforms do JPlats.AddElement(TJSONString.Create(S));
      end;
    end;

    if Length(Sec.Include) > 0 then
    begin
      JInclude:= TJSONArray.Create;
      JSecObj.AddPair('include', JInclude);
      for S in Sec.Include do JInclude.AddElement(TJSONString.Create(S));
    end;

    if Length(Sec.Exclude) > 0 then
    begin
      JSecExclude:= TJSONArray.Create;
      JSecObj.AddPair('exclude', JSecExclude);
      for S in Sec.Exclude do JSecExclude.AddElement(TJSONString.Create(S));
    end;

    if Length(Sec.IncludeOnly) > 0 then
    begin
      JIncOnly:= TJSONArray.Create;
      JSecObj.AddPair('includeOnly', JIncOnly);
      for S in Sec.IncludeOnly do JIncOnly.AddElement(TJSONString.Create(S));
    end;

    JSecObj.AddPair('useIgnoreFiles', TJSONBool.Create(Sec.UseIgnoreFiles));

    if Length(Sec.DedupAgainst) > 0 then
    begin
      if (Length(Sec.DedupAgainst) = 1) and (Sec.DedupAgainst[0] = '*') then JSecObj.AddPair('dedupAgainst', '*')
      else
      begin
        JDedup:= TJSONArray.Create;
        JSecObj.AddPair('dedupAgainst', JDedup);
        for S in Sec.DedupAgainst do JDedup.AddElement(TJSONString.Create(S));
      end;
    end;

    JSecObj.AddPair('sqlOnlyMS', TJSONBool.Create(Sec.SqlOnlyMS));
    if Sec.LibraryResolveName <> '' then JSecObj.AddPair('libraryResolve', Sec.LibraryResolveName)
    else if Sec.LibraryResolve then JSecObj.AddPair('libraryResolve', TJSONBool.Create(True));
    if Sec.Studio <> '' then JSecObj.AddPair('studio', Sec.Studio);
    if Sec.TargetCompiler <> '' then JSecObj.AddPair('targetCompiler', Sec.TargetCompiler);
    if Length(Sec.Defines) > 0 then
    begin
      var JDefines: TJSONArray:= TJSONArray.Create;
      JSecObj.AddPair('defines', JDefines);
      for S in Sec.Defines do JDefines.AddElement(TJSONString.Create(S));
    end;
  end; // for

  if AManifest.Groups <> nil then
  begin
    var JGroups:= TJSONObject.Create;
    JIndexes.AddPair('groups', JGroups);
    for var Group in AManifest.Groups do
    begin
      var JNames:= TJSONArray.Create;
      for S in Group.Sections do JNames.Add(S);
      JGroups.AddPair(Group.Name, JNames);
    end;
  end;
  if AManifest.Protocols <> nil then
  begin
    var JProtocols:= TJSONArray.Create;
    JIndexes.AddPair('protocols', JProtocols);
    for var Protocol in AManifest.Protocols do
    begin
      var JProtocol:= TJSONObject.Create;
      JProtocols.AddElement(JProtocol);
      JProtocol.AddPair('name', Protocol.Name);
      JProtocol.AddPair('values', Protocol.Values);
      if Protocol.Transport <> '' then
        JProtocol.AddPair('transport', Protocol.Transport);
      if Protocol.Send <> nil then
      begin
        var JSend:= TJSONArray.Create;
        for S in Protocol.Send do
          JSend.Add(S);
        JProtocol.AddPair('send', JSend);
      end;
    end;
  end;
end; // function

{ ---------------------------------------------------------------------- }
{  TManifestIO.Save                                                        }
{ ---------------------------------------------------------------------- }

class procedure TManifestIO.Save(const AManifest: TIndexManifest; const APath: string);
var
  Root: TJSONObject;
begin
  Root:= ToJson(AManifest);
  try
    { The one implementation lives in src\core so the IDE plugin can share it
      without reaching into the extraction surface -- see that unit's header. }
    WriteJsonFileAtomic(APath, Root);
  finally
    Root.Free;
  end;
end;

{ ---------------------------------------------------------------------- }
{  TManifestIO.SaveEdits -- write only what changed                         }
{ ---------------------------------------------------------------------- }

function SameJson(const A, B: TJSONValue): Boolean;
begin
  Result := (A <> nil) and (B <> nil) and (A.ToJSON = B.ToJSON);
end;

// Replace (or add) ADest's AKey with AValue, which ADest then owns.
procedure SetKey(const ADest: TJSONObject; const AKey: string;
  const AValue: TJSONValue);
var
  Pair: TJSONPair;
begin
  Pair := ADest.Get(AKey);
  if Pair <> nil then
    Pair.JsonValue := AValue
  else
    ADest.AddPair(AKey, AValue);
end;

function FindSectionByName(const AArr: TJSONArray; const AName: string): TJSONObject;
var
  V: TJSONValue;
  N: TJSONValue;
begin
  Result := nil;
  if AArr = nil then
    Exit;
  for V in AArr do
    if V is TJSONObject then
    begin
      N := TJSONObject(V).GetValue('name');
      if (N is TJSONString) and SameText(N.Value, AName) then
        Exit(TJSONObject(V));
    end;
end;

procedure PatchObject(const ADest, AOld, ANew: TJSONObject); forward;

// The sections array, in the EDITED order: an unchanged section keeps its
// original object verbatim; a changed one is the original patched; a new one
// is the edited object; one the parser never modelled (not in AOld) is kept.
function PatchSections(const ADest, AOld, ANew: TJSONArray): TJSONArray;
var
  V: TJSONValue;
  NewSec, OldSec, DestSec: TJSONObject;
  Name: string;
begin
  Result := TJSONArray.Create;
  try
    for V in ANew do
    begin
      NewSec := V as TJSONObject;
      Name := NewSec.GetValue('name').Value;
      OldSec := FindSectionByName(AOld, Name);
      DestSec := FindSectionByName(ADest, Name);
      if (DestSec <> nil) and (OldSec <> nil) then
      begin
        DestSec := TJSONObject(DestSec.Clone);
        Result.AddElement(DestSec);
        PatchObject(DestSec, OldSec, NewSec);
      end
      else if (OldSec = nil) or not SameJson(OldSec, NewSec) then { an untouched one that the file lacks was deleted by somebody else }
        Result.AddElement(TJSONValue(NewSec.Clone));
    end;
    if ADest <> nil then
      for V in ADest do
        if (V is TJSONObject) and (TJSONObject(V).GetValue('name') is TJSONString) and
          (FindSectionByName(AOld, TJSONObject(V).GetValue('name').Value) = nil) then
          Result.AddElement(TJSONValue(V.Clone));
  except
    Result.Free;
    raise;
  end;
end;

// Apply the difference AOld -> ANew (both TManifestIO.ToJson output) to ADest
// (the file as the user wrote it). Keys only ADest has are never touched.
procedure PatchObject(const ADest, AOld, ANew: TJSONObject);
var
  Pair: TJSONPair;
  Key: string;
  NV, OV, DV: TJSONValue;
begin
  for Pair in ANew do
  begin
    Key := Pair.JsonString.Value;
    NV := Pair.JsonValue;
    OV := AOld.GetValue(Key);
    if SameJson(OV, NV) then
      Continue;
    DV := ADest.GetValue(Key);
    if (Key = 'sections') and (NV is TJSONArray) then
      SetKey(ADest, Key, PatchSections(DV as TJSONArray, OV as TJSONArray, TJSONArray(NV)))
    else if (NV is TJSONObject) and (OV is TJSONObject) and ((DV = nil) or (DV is TJSONObject)) then
    begin
      if DV = nil then
      begin
        DV := TJSONObject.Create;
        ADest.AddPair(Key, DV);
      end;
      PatchObject(TJSONObject(DV), TJSONObject(OV), TJSONObject(NV));
    end
    else
      SetKey(ADest, Key, TJSONValue(NV.Clone));
  end;
  for Pair in AOld do
    if ANew.GetValue(Pair.JsonString.Value) = nil then
      ADest.RemovePair(Pair.JsonString.Value).Free;
end;

// ACurrentText with the edits that lead from AOriginalText to AEdited, as a new object the caller owns.
function MergeEdits(const AOriginalText, ACurrentText: string; const AEdited: TIndexManifest): TJSONObject;
var
  Parsed: TJSONValue;
  OldJ, NewJ: TJSONObject;
begin
  if Trim(ACurrentText) = '' then
    Result := TJSONObject.Create
  else
  begin
    Parsed := TJSONObject.ParseJSONValue(ACurrentText, False, True);
    if Parsed is not TJSONObject then
    begin
      Parsed.Free;
      raise EManifestError.Create('(root): not a JSON object');
    end;
    Result := TJSONObject(Parsed);
  end;
  try
    OldJ := nil;
    NewJ := nil;
    try
      OldJ := TManifestIO.ToJson(TManifestIO.ParseText(AOriginalText, AEdited.RootDir));
      NewJ := TManifestIO.ToJson(AEdited);
      PatchObject(Result, OldJ, NewJ);
    finally
      NewJ.Free;
      OldJ.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

class procedure TManifestIO.SaveEdits(const AOriginalText: string; const AEdited: TIndexManifest; const APath: string);
var
  Root: TJSONObject;
begin
  { the file may have changed since the caller read AOriginalText: the edits go into what is there now }
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  var Current: string:= if SettledFileExists(APath) then TSourceFile.ReadAllText(APath) else AOriginalText;
  Root:= MergeEdits(AOriginalText, Current, AEdited);
  try
    WriteJsonFileAtomic(APath, Root);
  finally
    Root.Free;
  end;
end;

{ ---------------------------------------------------------------------- }
{  ResolveProjectDb                                                        }
{ ---------------------------------------------------------------------- }

{ Case-folded absolute form of APath, with a relative path first anchored to
  ABaseDir (NOT the process CWD -- manifest includes are documented relative to
  RootDir, and a resolver whose answer depended on the caller's current
  directory would be non-deterministic). ExpandFileName rather than
  TPath.GetFullPath because it collapses '..' segments without raising on a
  malformed path -- there is nothing useful to do with such an exception here
  except swallow it, and swallowing is what this codebase's own lint forbids. }
function NormalizeProjectPath(const APath, ABaseDir: string): string;
var
  P: string;
begin
  Result:= '';
  if APath = '' then Exit;
  P:= APath;
  if TPath.IsRelativePath(P) and (ABaseDir <> '') then P:= TPath.Combine(ABaseDir, P);
  Result:= LowerCase(ExpandFileName(P));
end;

function SectionProjectFile(const AManifest: TIndexManifest; const ASection: TIndexSection): string;
var
  Ext: string;
begin
  Result:= '';
  if Length(ASection.Include) = 0 then Exit;
  Result:= ASection.Include[0];
  if Result = '' then Exit;
  if TPath.IsRelativePath(Result) and (AManifest.RootDir <> '') then
    Result:= TPath.Combine(AManifest.RootDir, Result);
  Result:= ExpandFileName(Result);
  Ext   := LowerCase(ExtractFileExt(Result));
  if (Ext <> '.dproj') and (Ext <> '.dpr') and (Ext <> '.dpk') then Result:= '';
end;

function ExpandSectionDb(const AManifest: TIndexManifest; const ASection: TIndexSection): string;
var
  OutBase : string;
  ProjFile: string;
begin
  Result:= ASection.Db;
  { An omitted Db on a PROJECT section resolves to that project's own _D-RAG
    home, named after the PROJECT FILE. Not the folder and not the section name:
    five folders here host two or three projects (YADF, YADFOT and YADFSetup all
    live in C:\Projects\YADF), so a folder-derived name would collide.
    An explicit Db still wins -- the escape hatch for a read-only or network
    source tree that cannot host a database. }
  if Result = '' then
  begin
    ProjFile:= SectionProjectFile(AManifest, ASection);
    if ProjFile <> '' then
      Exit(TPath.Combine(TPath.Combine(ExtractFilePath(ProjFile), DRAG_HOME_DIR),
                         TPath.GetFileNameWithoutExtension(ProjFile) + '.sqlite'));
    Result:= ASection.Name + '.sqlite';
  end;
  if not TPath.IsRelativePath(Result) then Exit(ExpandFileName(Result));
  OutBase:= AManifest.OutDir;
  if OutBase = '' then OutBase:= AManifest.RootDir
  else if TPath.IsRelativePath(OutBase) then OutBase:= TPath.Combine(AManifest.RootDir, OutBase);
  Result:= ExpandFileName(TPath.Combine(OutBase, Result));
end;

function NamedLibraryDb(const pManifest: TIndexManifest; const pName: string; out pDb, pError: string): Boolean;
begin
  pDb:= '';
  pError:= '';
  var Names: TArray<string>:= nil;
  for var Section: TIndexSection in pManifest.Sections do
  begin
    if SameText(Section.Name, pName) then
    begin
      pDb:= ExpandSectionDb(pManifest, Section);
      Exit(True);
    end;
    Names:= Names + [Section.Name];
  end;
  if (pName.IndexOfAny(['\', '/', ':']) >= 0) or SameText(ExtractFileExt(pName), '.sqlite') then
  begin
    pDb:= pName.Replace('/', '\');
    if TPath.IsRelativePath(pDb) and (pManifest.RootDir <> '') then pDb:= TPath.Combine(pManifest.RootDir, pDb);
    pDb:= ExpandFileName(pDb);
    Exit(True);
  end;
  pError:= Format('"libraryResolve": "%s" names no section of drag-lint.json and is no path; the sections are: %s',
    [pName, string.Join(', ', Names)]);
  Result:= False;
end;

function ResolveProjectDb(const AManifest: TIndexManifest; const AProjectFile: string;
  out ADb: string; out AClaimants: TArray<string>): TProjectDbMatch;
var
  Target : string       ;
  FoundDb: string       ;
  Ext    : string       ;
  Sec    : TIndexSection;
  I      : Integer      ;
  J      : Integer      ;
begin
  ADb       := '';
  AClaimants:= nil;
  Result    := pdmNone;
  if AProjectFile = '' then Exit;

  Target := NormalizeProjectPath(AProjectFile, '');
  FoundDb:= '';

  for I:= 0 to High(AManifest.Sections) do
  begin
    Sec:= AManifest.Sections[I];
    for J:= 0 to High(Sec.Include) do
    begin
      { FOLDER includes are skipped outright -- they are the fallback's business,
        not this function's. Only a .dpr/.dproj/.dpk entry can name a project
        (.dpk: X-11 -- SectionProjectFile already accepted it). }
      Ext:= ExtractFileExt(Sec.Include[J]);
      if not (SameText(Ext, '.dproj') or SameText(Ext, '.dpr') or SameText(Ext, '.dpk')) then Continue;
      if NormalizeProjectPath(Sec.Include[J], AManifest.RootDir) <> Target then Continue;

      SetLength(AClaimants, Length(AClaimants) + 1);
      AClaimants[High(AClaimants)]:= Sec.Name;
      if Length(AClaimants) = 1 then FoundDb:= ExpandSectionDb(AManifest, Sec);
      { One claim per SECTION: a section that lists the same project twice is
        sloppy, not ambiguous, and must not be reported as a conflict with
        itself. }
      Break;
    end; // for
  end; // for

  if Length(AClaimants) = 0 then Exit(pdmNone);
  if Length(AClaimants) >  1 then Exit(pdmAmbiguous);
  ADb   := FoundDb;
  Result:= pdmUnique;
end; // function

{ ---------------------------------------------------------------------- }
{  ResolveFolderDb / ResolveReadDbs                                        }
{ ---------------------------------------------------------------------- }

function ResolveFolderDb(const AManifest: TIndexManifest; const AFilePath: string): string;
var
  FileNorm: string       ;
  IncRaw  : string       ;
  IncNorm : string       ;
  Sec     : TIndexSection;
  BestLen : Integer      ;
  I       : Integer      ;
  J       : Integer      ;
begin
  Result:= '';
  if AFilePath = '' then Exit;
  FileNorm:= LowerCase(IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(AFilePath))));
  BestLen := -1;

  for I:= 0 to High(AManifest.Sections) do
  begin
    Sec:= AManifest.Sections[I];
    { A section with no include list (registry-libraries) has nothing to match. }
    for J:= 0 to High(Sec.Include) do
    begin
      IncRaw:= Sec.Include[J];
      if IncRaw = '' then Continue;
      { An include may be a folder OR a project file -- use the project's folder. }
      if SameText(ExtractFileExt(IncRaw), '.dproj') or SameText(ExtractFileExt(IncRaw), '.dpr')
         or SameText(ExtractFileExt(IncRaw), '.dpk') then
        IncRaw:= ExtractFilePath(IncRaw);
      if IncRaw = '' then Continue;
      if TPath.IsRelativePath(IncRaw) and (AManifest.RootDir <> '') then
        IncRaw:= TPath.Combine(AManifest.RootDir, IncRaw);
      IncNorm:= LowerCase(IncludeTrailingPathDelimiter(ExpandFileName(IncRaw)));
      { Length > 1 rejects a degenerate root-only include, which would otherwise
        be an ancestor of everything. }
      if (Length(IncNorm) > 1) and (Pos(IncNorm, FileNorm) = 1) and (Length(IncNorm) > BestLen) then
      begin
        Result := ExpandSectionDb(AManifest, Sec);
        BestLen:= Length(IncNorm);
      end;
    end; // for
  end; // for
end; // function

function ResolveReadDbs(const AManifest: TIndexManifest;
  const AActiveProjectFile, AEditorFile: string): TArray<string>;
var
  ProjDb   : string        ;
  FolderDb : string        ;
  Claimants: TArray<string>;
begin
  Result:= nil;

  { Only an UNAMBIGUOUS owner is preferred. An ambiguous project falls through to
    the folder rule rather than refusing: this is the READ path, where a slightly
    too-broad DB is a cosmetic problem, not the destructive one the WRITE path
    faces. }
  ProjDb:= '';
  if ResolveProjectDb(AManifest, AActiveProjectFile, ProjDb, Claimants) <> pdmUnique then ProjDb:= '';
  if ProjDb <> '' then
  begin
    SetLength(Result, 1);
    Result[0]:= ProjDb;
  end;

  { Kept as a SECOND entry, never as an override: an editor file outside the
    active project (library / third-party source) is answered by nothing else. }
  FolderDb:= ResolveFolderDb(AManifest, AEditorFile);
  if (FolderDb <> '') and (not SameText(FolderDb, ProjDb)) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)]:= FolderDb;
  end;
end; // function

{ ---------------------------------------------------------------------- }
{  OrderDbsByMembership                                                    }
{ ---------------------------------------------------------------------- }

function OrderDbsByMembership(const ACandidates: TArray<string>;
  const AActiveProjectDb, AFilePath: string;
  const AContains: TDbContainsFileFunc): TArray<string>;
var
  Holders: TArray<string>;
  Others : TArray<string>;
  Db     : string        ;
  I      : Integer       ;
  ActIdx : Integer       ;
begin
  Result:= ACandidates;
  if (Length(ACandidates) < 2) or (AFilePath = '') or (not Assigned(AContains)) then Exit;

  Holders:= nil;
  Others := nil;
  for Db in ACandidates do
  begin
    if AContains(Db, AFilePath) then
    begin
      SetLength(Holders, Length(Holders) + 1);
      Holders[High(Holders)]:= Db;
    end
    else
    begin
      SetLength(Others, Length(Others) + 1);
      Others[High(Others)]:= Db;
    end;
  end; // for

  { Nothing holds the file: leave the caller's order completely alone. This is
    the library-source case, and "unchanged" is the whole promise. }
  if Length(Holders) = 0 then Exit;

  { Tie-break among holders ONLY -- promote the active project's DB to the front
    of the holders. A file in two closures (ORM3\COMMON) is a real tie, not a
    defect, and this is the one signal that resolves it. }
  ActIdx:= -1;
  if AActiveProjectDb <> '' then
    for I:= 0 to High(Holders) do
      if SameText(Holders[I], AActiveProjectDb) then
      begin
        ActIdx:= I;
        Break;
      end;

  if ActIdx > 0 then
  begin
    Db:= Holders[ActIdx];
    for I:= ActIdx downto 1 do Holders[I]:= Holders[I - 1];
    Holders[0]:= Db;
  end;

  Result:= Holders + Others;
end; // function

{ ---------------------------------------------------------------------- }
{  LoadDocComplexityMin                                                    }
{ ---------------------------------------------------------------------- }

// v(ADP2 T3): reads the docs.complexity_min threshold for the doc/hover
// verbs (see the interface declaration's DocInsight comment for the full
// rationale). v(ADP2 T9): RELOCATED here from DRagLint.CLI (where it was a
// private implementation-only function) so BOTH DRagLint.CLI.DoHover and
// DRagLint.LSP.Server.HandleHover can call the SAME loader -- LSP.Server
// must not depend on the CLI unit (CLI already depends on LSP.Server), and
// this unit (DRagLint.Index.Manifest) sits below both in the dependency
// graph. Behavior is unchanged from the original CLI.pas copy: same
// manifest discovery (engine dir beside the exe + current working dir
// walking up for a local override), same 10 fallback on any load failure.
function LoadDocComplexityMin: Integer;
var
  DocManifest: TIndexManifest;
begin
  try
    DocManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= DocManifest.Docs.ComplexityMin;
  except  // dl:ok bare-except@b952 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Result:= 10;
  end;
end;

function LoadDocHandlesOptions: TDocHandlesOptions;
var
  DocManifest: TIndexManifest;
begin
  Result:= TDocHandlesOptions.Defaults;
  try
    DocManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    Result:= DocManifest.Docs.Handles;
  except
    on Exception do Result:= TDocHandlesOptions.Defaults; { best-effort, as every loader above }
  end;
end;

initialization
  GLoadWarnedLock:= TObject.Create;
  GLoadWarned    := TDictionary<string, Boolean>.Create;

finalization
  GLoadWarned.Free;
  GLoadWarnedLock.Free;

end.
