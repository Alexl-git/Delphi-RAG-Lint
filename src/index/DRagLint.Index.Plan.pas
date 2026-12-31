unit DRagLint.Index.Plan;

/// <summary>Resolves a TIndexManifest into a concrete TPlanSection list,
/// performing mode classification, {platform} expansion, absolute-path
/// resolution and cross-section deduplication root assignment.</summary>
/// <remarks>All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

uses
  System.SysUtils
  , System.IOUtils
  , System.Math
  , System.Classes
  , System  .Generics.Collections
  , DRagLint.Core    .Interfaces
  , DRagLint.Index   .Manifest
  , DRagLint.Project .Resolver
  ;

type
  /// <summary>How a manifest section's file set is gathered.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: Config.IndexesFrame.TIndexesFrame.PlanModeDisplayStr (Config.IndexesFrame.pas), declaration (Config.IndexesFrame.pas), [drag-lint]declaration (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.CLI.IndexRun.PlanToJson.ModeStr (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.Index.Plan.ClassifyMode (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanSectionMode = (
    /// <summary>All files under the listed include folders (recursive walk).</summary>
    smFolderTree,
    /// <summary>Closure of a .dpr / .dproj file (transitively used units).</summary>
    smClosure,
    /// <summary>Delphi registry Library + Browsing paths for one platform.</summary>
    smLibrary);

  /// <summary>Concrete resolved build plan for one index section (or one platform
  /// expansion of a library section).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Common.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]declaration (DRagLint.CLI.IndexRunMark.pas) ?, [drag-lint]declaration (DRagLint.CLI.LibraryFresh.pas) ?, [drag-lint]declaration (DRagLint.Index.Plan.pas), [drag-lint]declaration (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.CLI.Common.IndexSectionCommand (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.Common.LibrarySectionDbs (DRagLint.CLI.Common.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.AddPeerFiles (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ApplySectionCompilerVersion (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItem (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ClearSharedRebuildMarks (DRagLint.CLI.IndexRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.FirstItemOnDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.FolderSectionFiles (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.LibrarySectionRoots (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PartialRebuildRefused (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PlanToJson (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PoolWritesDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ProjectRunPeers (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ProjectSectionFiles (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SectionIndexBuild (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SectionLabel (DRagLint.CLI.IndexRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.IndexRun.SectionLibraryPlatform (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SectionNamesOnDb (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SectionNamesText (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SectionTargetStudio (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SelectableSectionLabels (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SharedDbPeers (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRunMark.BeginSectionRunMark (DRagLint.CLI.IndexRunMark.pas) ?, [drag-lint]DRagLint.CLI.LibraryFresh.GatherLibraries (DRagLint.CLI.LibraryFresh.pas) ?, [drag-lint]DRagLint.CLI.LibraryFresh.RunLibraryFresh (DRagLint.CLI.LibraryFresh.pas) ?, [drag-lint]DRagLint.CLI.MigrateDbs.DoMigrateDbs (DRagLint.CLI.MigrateDbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas) ?,
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestRecreate (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.MissingDbBuildCommand (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.Index.Coverage.ComputeCoverage (DRagLint.Index.Coverage.pas), [drag-lint]DRagLint.Index.DbSelect.TDbSelect.Resolve (DRagLint.Index.DbSelect.pas), [drag-lint]DRagLint.Index.Plan.CollectRootsByName (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.CollectRootsExcept (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.Plan.PlanBuildable (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.Index.Plan.PlanSkippedCount (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas),
  /// [drag-lint]DRagLint.Index.ProjectGroup.SectionMember (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.MCP.CliTools.ReadLibraries (DRagLint.MCP.CliTools.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.BuildCrossImpact (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.SectionKind (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.FindRenameOwners (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.OwnerOf (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: Config.IndexesFrame, [drag-lint]DRagLint.CLI.Common, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.IndexRunMark, [drag-lint]DRagLint.CLI.LibraryFresh, [drag-lint]DRagLint.CLI.MigrateDbs, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.Index.Coverage, [drag-lint]DRagLint.Index.DbSelect, [drag-lint]DRagLint.Index.Plan, [drag-lint]DRagLint.Index.ProjectGroup, [drag-lint]DRagLint.MCP.CliTools, [drag-lint]DRagLint.Query.CrossImpact, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPlanSection = record
    /// <summary>Section name from the manifest (same for all platform expansions).</summary>
    Name: string;
    /// <summary>How files are gathered for this section.</summary>
    Mode: TPlanSectionMode;
    /// <summary>Absolute path to the output SQLite database ({platform} already expanded).</summary>
    DbPath: string;
    /// <summary>Platform token for library sections; empty for folder/closure sections.</summary>
    Platform: string;
    /// <summary>Resolved roots: absolute folder paths (smFolderTree/smLibrary) or
    /// absolute .dpr/.dproj paths (smClosure). Library roots may be numerous.</summary>
    Roots: TArray<string>;
    /// <summary>Union of other sections' resolved roots that this section treats as
    /// already-indexed and should exclude from its walk (cross-index dedup).</summary>
    DedupExcludeRoots: TArray<string>;
    /// <summary>Walk filter derived from global + per-section settings.</summary>
    Filter: TWalkFilter;
    /// <summary>The section's "libraryResolve" opt-in (item 4): open the platform library as an
    /// extra store for this section's call-resolve pass. False for library sections.</summary>
    LibraryResolve: Boolean;
    /// <summary>The index file of "libraryResolve": "name or path"; '' for true and false (then the platform library is meant).</summary>
    LibraryResolveDb: string;
    /// <summary>Why the named library is not known; '' otherwise. A section with this is not built.</summary>
    LibraryResolveError: string;
    /// <summary>Library sections: the compiler label the {compiler} token of the
    /// db template expanded to ('D13', 'D12', ...); '' for other sections.</summary>
    CompilerLabel: string;
    /// <summary>Library sections: the name the db template names (the fresh
    /// library-Win32-D13.sqlite) when DbPath fell back to the legacy file
    /// library-Win32.sqlite because only that exists on disk; '' otherwise.
    /// `manifest migrate` (migrate-dbs --apply) renames the legacy file to this.</summary>
    DbAliasFor: string;
    /// <summary>Library sections: True when the section targets a compiler this
    /// engine does not build a library for yet (anything but the default Studio);
    /// the path still resolves, `index --all` leaves the section out.</summary>
    SkipBuild: Boolean;
    /// <summary>2.14: the section's "defines", as the manifest has them (TIndexSection.Defines).</summary>
    Defines: TArray<string>;
  end; // record

  /// <summary>Complete concrete build plan resolved from a TIndexManifest.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Index.Plan.pas), [drag-lint]declaration (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.PlanToJson (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.SelectableSectionLabels (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoLibraryDrift (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.MissingDbBuildCommand (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas) ?, [drag-lint]DRagLint.CLI.Wiring.DoImpactAllProjects (DRagLint.CLI.Wiring.pas) ?, [drag-lint]DRagLint.Index.Coverage.ComputeCoverage (DRagLint.Index.Coverage.pas),
  /// [drag-lint]DRagLint.Index.DbSelect.TDbSelect.Resolve (DRagLint.Index.DbSelect.pas), [drag-lint]DRagLint.Index.Plan.PlanBuildable (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.Index.Plan.PlanSkippedCount (DRagLint.Index.Plan.pas) ?, [drag-lint]DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas), [drag-lint]DRagLint.Index.ProjectGroup.AddLibraries (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.AddProjectFile (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.AddSection (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Index.ProjectGroup.ResolveProjectGroup (DRagLint.Index.ProjectGroup.pas) ?, [drag-lint]DRagLint.Query.CrossImpact.BuildCrossImpact (DRagLint.Query.CrossImpact.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.FindRenameOwners (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: Config.IndexesFrame, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.CLI.Wiring, [drag-lint]DRagLint.Index.Coverage, [drag-lint]DRagLint.Index.DbSelect, [drag-lint]DRagLint.Index.Plan, [drag-lint]DRagLint.Index.ProjectGroup, [drag-lint]DRagLint.Query.CrossImpact, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TIndexPlan = record
    /// <summary>Ordered list of resolved plan sections (library sections are
    /// expanded one entry per platform).</summary>
    Items: TArray<TPlanSection>;
  end;

/// <summary>Resolve a manifest into a concrete build plan. APlatformsFilter nil
/// = all platforms a library section requests; non-nil restricts library
/// expansion to the intersection with APlatformsFilter. AResolver supplies
/// registry platform enumeration and per-platform library path reads.</summary>
/// <param name="AManifest">Parsed, validated manifest. Must have RootDir set.</param>
/// <param name="APlatformsFilter">Optional whitelist of platform names. Pass nil
/// to accept all platforms the section declares. Caller owns the array lifetime.</param>
/// <param name="AResolver">Resolver instance; caller owns + must not free until
/// after this function returns. Must not be nil.</param>
/// <returns>Fully populated TIndexPlan.</returns>
/// <remarks>
/// Mode classification:
/// Source='registry-libraries' -> smLibrary (one TPlanSection per platform);
/// its Roots are the platform's registry library paths PLUS the section's
/// own Include folders (resolved against RootDir).
/// Any Include entry ending with .dpr/.dproj (case-insensitive) -> smClosure.
/// Otherwise -> smFolderTree.
/// DedupAgainst='*' -> union of ALL other sections' roots.
/// Not thread-safe; call from a single thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Common.LibrarySectionDbs (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.LibrarySectionRoots (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ProjectRunPeers (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas) (+11 more)</para>
/// <para>Calls: Default, DRagLint.Index.Manifest.ExpandSectionDb, DRagLint.Index.Manifest.TIndexManifest.FindSection, DRagLint.Index.Plan.AppendUnique, DRagLint.Index.Plan.BuildFilter, DRagLint.Index.Plan.ClassifyMode, DRagLint.Index.Plan.CollectRootsByName, DRagLint.Index.Plan.CollectRootsExcept, DRagLint.Index.Plan.CompilerLabelOfBds, DRagLint.Index.Plan.ExpandDbPath (+12 more)</para>
/// <para>Returns: Default(TIndexPlan)</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 135 lines (full implementation)</para>
/// <seealso cref="DRagLint.Index.Manifest.ExpandSectionDb"/>
/// <seealso cref="DRagLint.Index.Manifest.TIndexManifest.FindSection"/>
/// <seealso cref="DRagLint.Index.Plan.AppendUnique"/>
/// <seealso cref="DRagLint.Index.Plan.BuildFilter"/>
/// <seealso cref="DRagLint.Index.Plan.ClassifyMode"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolvePlan(const AManifest: TIndexManifest; const APlatformsFilter: TArray<string>; AResolver: TProjectResolver): TIndexPlan;

/// <summary>Installs the function that names the Studio a library section uses when its
/// "studio" is unset: the same chain a project takes (settings.studio, else BDS 37.0 when
/// registered, else the newest installed).</summary>
/// <param name="pProvider">Returns a BDS key; nil restores the fixed DEFAULT_BDS_KEY.</param>
/// <remarks>
/// Set once at start-up by the engine CLI. Not thread-safe against a concurrent ResolvePlan;
/// a host that never calls it (the IDE plugin) keeps DEFAULT_BDS_KEY.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetLibraryDefaultBdsProvider(const pProvider: TFunc<string>);

/// <summary>The short compiler label of a RAD Studio BDS key, the text the
/// {compiler} token of a library db template expands to.</summary>
/// <param name="ABdsKey">A BDS key as DEFAULT_BDS_KEY writes it ('37.0', '23.0').</param>
/// <returns>'D13' for 37.0, 'D12' for 23.0, 'D11' for 22.0, 'D10.4' for 21.0 down
/// to 'D10' for 17.0 and 'XE8' for 16.0; 'BDS' + key for a key outside 14..37.</returns>
/// <remarks>
/// Pure. Delphi 13 is BDS 37: the number jumps from 23 (Delphi 12).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Plan.LegacyLibraryDbAlias (DRagLint.Index.Plan.pas), DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas)</para>
/// <para>Calls: Copy, Pos, System.Math.InRange/3, System.SysUtils.TryStrToInt</para>
/// <para>Returns: 'D13'; LABELS[N]; 'BDS' + ABdsKey</para>
/// <seealso cref="System.Math.InRange"/>
/// <seealso cref="System.SysUtils.TryStrToInt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompilerLabelOfBds(const ABdsKey: string): string;

/// <summary>The legacy file a fresh library db name stands in for.</summary>
/// <param name="ADbPath">The expanded db path, e.g. ...\library-Win32-D13.sqlite.</param>
/// <param name="ACompiler">The compiler label the path was expanded with.</param>
/// <returns>The path of an EXISTING library-Win32.sqlite beside ADbPath when ADbPath
/// ends in '-D13.sqlite', does not exist and ACompiler is the default compiler's
/// label; '' in every other case (including a missing legacy file).</returns>
/// <remarks>
/// Alias rule of COND-LIBVER: the D13 fingerprint carries no cv= limb, so the
/// legacy file is the same index under its old name. Nothing is deleted or copied.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.Plan.ResolvePlan (DRagLint.Index.Plan.pas)</para>
/// <para>Calls: Copy, DRagLint.Index.Plan.CompilerLabelOfBds, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.EndsWith/2</para>
/// <para>Returns: ''; Dir + Nm</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Index.Plan.CompilerLabelOfBds"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LegacyLibraryDbAlias(const ADbPath, ACompiler: string): string;

/// <summary>How many sections of the plan `index --all` leaves out.</summary>
/// <param name="APlan">A resolved plan.</param>
/// <returns>The number of items with SkipBuild set.</returns>
function PlanSkippedCount(const APlan: TIndexPlan): Integer;

/// <summary>The plan's items `index --all` builds, in plan order.</summary>
/// <param name="APlan">A resolved plan.</param>
/// <returns>Every item whose SkipBuild is False.</returns>
function PlanBuildable(const APlan: TIndexPlan): TArray<TPlanSection>;

implementation

var
  GLibraryDefaultBds: TFunc<string>;

procedure SetLibraryDefaultBdsProvider(const pProvider: TFunc<string>);
begin
  GLibraryDefaultBds:= pProvider;
end;

function LibraryDefaultBds: string;
begin
  Result:= if Assigned(GLibraryDefaultBds) then GLibraryDefaultBds() else DEFAULT_BDS_KEY;
end;

{ ---------------------------------------------------------------------- }
{  Internal helpers                                                        }
{ ---------------------------------------------------------------------- }

function CompilerLabelOfBds(const ABdsKey: string): string;
const
  FIRST_LABELLED_BDS = 14;
  BDS_D13            = 37;
  BDS_D12            = 23;
  LABELS: array[FIRST_LABELLED_BDS .. BDS_D12] of string =
    ('XE6', 'XE7', 'XE8', 'D10', 'D10.1', 'D10.2', 'D10.3', 'D10.4', 'D11', 'D12');
var
  N: Integer;
begin
  if not TryStrToInt(Copy(ABdsKey, 1, Pos('.', ABdsKey + '.') - 1), N) then Exit('BDS' + ABdsKey);
  if N = BDS_D13 then Result:= 'D13'
  else if InRange(N, FIRST_LABELLED_BDS, BDS_D12) then Result:= LABELS[N]
  else Result:= 'BDS' + ABdsKey;
end;

function PlanSkippedCount(const APlan: TIndexPlan): Integer;
begin
  Result:= 0;
  for var PS: TPlanSection in APlan.Items do
    if PS.SkipBuild then Inc(Result);
end;

function PlanBuildable(const APlan: TIndexPlan): TArray<TPlanSection>;
begin
  Result:= nil;
  for var PS: TPlanSection in APlan.Items do
    if not PS.SkipBuild then Result:= Result + [PS];
end;

function LegacyLibraryDbAlias(const ADbPath, ACompiler: string): string;
const
  FRESH_SUFFIX = '-D13.sqlite';
var
  Dir, Nm: string;
begin
  Result:= '';
  if not SameText(ACompiler, CompilerLabelOfBds(DEFAULT_BDS_KEY)) then Exit;
  Nm:= ExtractFileName(ADbPath);
  if not Nm.EndsWith(FRESH_SUFFIX, True) then Exit;
  if TFile.Exists(ADbPath) then Exit;
  Dir:= ExtractFilePath(ADbPath);
  Nm:= Copy(Nm, 1, Length(Nm) - Length(FRESH_SUFFIX)) + '.sqlite';
  if TFile.Exists(Dir + Nm) then Result:= Dir + Nm;
end;

// Expand {platform} and {compiler} in ATemplate, then make absolute under ABase.
function ExpandDbPath(const ATemplate, APlatform, ACompiler, ABase, AOutDir: string): string;
var
  S: string;
begin
  S:= ATemplate;
  S:= StringReplace(S, '{platform}', APlatform, [rfReplaceAll, rfIgnoreCase]);
  S:= StringReplace(S, '{compiler}', ACompiler, [rfReplaceAll, rfIgnoreCase]);
  // Bare filename -> place under OutDir (which is itself relative to ABase)
  if not TPath.IsPathRooted(S) then
  begin
    // If AOutDir is non-empty, combine with it; else directly with ABase
    if AOutDir <> '' then
    begin
      S:= if TPath.IsPathRooted(AOutDir) then TPath.Combine(AOutDir, S) else TPath.Combine(TPath.Combine(ABase, AOutDir), S);
    end
    else S:= TPath.Combine(ABase, S);
  end;
  try
    S:= TPath.GetFullPath(S);
  except
    // leave as-is if GetFullPath fails (bad path chars)
  end;
  Result:= S;
end; // function

// Determine mode by scanning Include list for .dpr/.dproj entries.
// If any entry ends with .dpr or .dproj -> smClosure; else smFolderTree.
function ClassifyMode(const ASection: TIndexSection): TPlanSectionMode;
var
  Inc: string;
  Ext: string;
begin
  if SameText(ASection.Source, 'registry-libraries') then Exit(smLibrary);
  for Inc in ASection.Include do
  begin
    Ext:= LowerCase(TPath.GetExtension(Inc));
    if (Ext = '.dpr') or (Ext = '.dproj') then Exit(smClosure);
  end;
  Result:= smFolderTree;
end;

// Resolve include entries to absolute paths against ARootDir.
// All entries are returned regardless of mode; the caller (BuildPlanItem)
// decides how to consume them (closure walk vs folder walk).
function ResolveRoots(const ASection: TIndexSection; const ARootDir: string): TArray<string>;
var
  List: TList<string>;
  Inc : string       ;
  Abs : string       ;
begin
  List:= TList<string>.Create;
  try
    for Inc in ASection.Include do
    begin
      Abs:= if TPath.IsPathRooted(Inc) then Inc else TPath.Combine(ARootDir, Inc);
      try
        Abs:= TPath.GetFullPath(Abs);
      except
        // keep as-is
      end;
      // All include entries are added regardless of mode; smClosure vs smFolderTree
      // distinction is handled in BuildPlanItem (closure walk vs folder walk).
      List.Add(Abs);
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end; // try
end; // function

// Build the TWalkFilter for a section, applying global + section settings.
function BuildFilter(const AManifest: TIndexManifest; const ASection: TIndexSection): TWalkFilter;
var
  KB: Integer;
begin
  Result:= TWalkFilter.Create;
  Result.GlobalExclude := AManifest.GlobalExclude;
  Result.SectionExclude:= ASection .Exclude;
  Result.IncludeOnly   := ASection .IncludeOnly;
  Result.UseIgnoreFiles:= ASection .UseIgnoreFiles;
  Result.SqlOnlyMS     := ASection .SqlOnlyMS;
  { Propagate the file-size guard from manifest settings.
    0 in settings means "not set" -> fall back to the TWalkFilter.Create
    default of 2048. A negative value is treated as unlimited (0 in the
    filter). }
  KB:= AManifest.Settings.MaxParseFileKB;
  if KB = 0 then KB:= 2048; // default when manifest omits the key
  if KB < 0 then KB:= 0; // negative = unlimited
  Result.MaxFileKB:= KB;
end;

// Append unique strings from ASrc into ADest (case-insensitive dedup).
procedure AppendUnique(var ADest: TArray<string>; const ASrc: TArray<string>);
var
  S    : string ;
  E    : string ;
  Found: Boolean;
begin
  for S in ASrc do
  begin
    Found:= False;
    for E in ADest do
      if SameText(E, S) then
      begin
        Found:= True;
        Break;
      end;
    if not Found then
    begin
      SetLength(ADest, Length(ADest) + 1);
      ADest[High(ADest)]:= S;
    end;
  end;
end; // procedure

// Union of all Roots from all plan items whose Name matches AName (case-insens).
procedure CollectRootsByName(const AItems: TArray<TPlanSection>; const AName: string; var ADest: TArray<string>);
var
  Item: TPlanSection;
begin
  for Item in AItems do
    if SameText(Item.Name, AName) then AppendUnique(ADest, Item.Roots);
end;

// Union of all Roots from every plan item EXCEPT those named AExcludeName.
procedure CollectRootsExcept(const AItems: TArray<TPlanSection>; const AExcludeName: string; var ADest: TArray<string>);
var
  Item: TPlanSection;
begin
  for Item in AItems do
    if not SameText(Item.Name, AExcludeName) then AppendUnique(ADest, Item.Roots);
end;

// Check if APlatform is in AFilter (case-insensitive). Empty filter = all pass.
function PlatformAllowed(const APlatform: string; const AFilter: TArray<string>): Boolean;
var
  F: string;
begin
  if Length(AFilter) = 0 then Exit(True);
  for F in AFilter do
    if SameText(F, APlatform) then Exit(True);
  Result:= False;
end;

{ ---------------------------------------------------------------------- }
{  ResolvePlan                                                             }
{ ---------------------------------------------------------------------- }

function ResolvePlan(const AManifest: TIndexManifest; const APlatformsFilter: TArray<string>; AResolver: TProjectResolver): TIndexPlan;
var
  Sec         : TIndexSection      ;
  Mode        : TPlanSectionMode   ;
  Items       : TList<TPlanSection>;
  PS          : TPlanSection       ;
  DbTemplate : string             ;
  DbPath      : string             ;
  RegPlatforms: TArray<string>     ;
  SecPlatforms: TArray<string>     ;
  LibRoots    : TArray<string>     ;
  Plat        : string             ;
  I           : Integer            ;
  DA          : string             ;
  DedupRoots  : TArray<string>     ;
begin
  Result:= Default(TIndexPlan);
  Items:= TList<TPlanSection>.Create;
  try
    // --- Pass 1: resolve each section into plan item(s) (no dedup yet) ---
    for Sec in AManifest.Sections do
    begin
      Mode:= ClassifyMode(Sec);

      if Mode = smLibrary then
      begin
        // Platform expansion: determine which platforms to emit
        RegPlatforms:= if (Length(Sec.Platforms) = 1) and (Sec.Platforms[0] = '*') then AResolver.EnumRegistryPlatforms else Sec.Platforms;

        // Apply filter if provided
        if Length(APlatformsFilter) > 0 then
        begin
          SecPlatforms:= nil;
          for Plat in RegPlatforms do
            if PlatformAllowed(Plat, APlatformsFilter) then
            begin
              SetLength(SecPlatforms, Length(SecPlatforms) + 1);
              SecPlatforms[High(SecPlatforms)]:= Plat;
            end;
        end
        else SecPlatforms:= RegPlatforms;

        // Determine DB template: default to '<Name>-{platform}.sqlite'
        DbTemplate:= Sec.Db;
        if DbTemplate = '' then DbTemplate:= Sec.Name + '-{platform}.sqlite';

        // Emit one plan section per platform
        for Plat in SecPlatforms do
        begin
          PS:= Default(TPlanSection);
          PS.Name:= Sec.Name;
          PS.Mode    := smLibrary;
          PS.Platform:= Plat;
          PS.Defines := Sec.Defines;
          { COND-LIBVER: the compiler token is the label of the section's Studio pin
            ("studio": "23.0"), else of the default Studio. Only the default
            compiler's library is built; a pinned other one resolves its path
            and is skipped by index --all. }
          var SecBds: string:= if Sec.Studio <> '' then Sec.Studio else LibraryDefaultBds;
          PS.CompilerLabel:= if Sec.TargetCompiler <> '' then 'D' + Sec.TargetCompiler else CompilerLabelOfBds(SecBds);
          { 2.11: the registry has no library path of the Delphi "targetCompiler" names, so --all must not build it }
          PS.SkipBuild:= (Sec.TargetCompiler <> '') or not SameText(PS.CompilerLabel, CompilerLabelOfBds(LibraryDefaultBds));
          PS.DbPath:= ExpandDbPath(DbTemplate, Plat, PS.CompilerLabel, AManifest.RootDir, AManifest.OutDir);
          var Legacy: string:= LegacyLibraryDbAlias(PS.DbPath, PS.CompilerLabel);
          if Legacy <> '' then
          begin
            PS.DbAliasFor:= PS.DbPath;
            PS.DbPath:= Legacy;
          end;
          LibRoots:= if Sec.TargetCompiler <> '' then nil else AResolver.ReadPlatformLibraryPaths(Plat);
          { T-22 (owner 2026-10-25): a library section's "include" folders are
            library roots too, on every platform the section targets -- the
            place `reconcile-project --apply --to library` writes a third-party
            folder that is on no registry library path (DUnitX). Empty for
            every manifest written before this, so their plans are unchanged. }
          AppendUnique(LibRoots, ResolveRoots(Sec, AManifest.RootDir));
          PS.Roots:= LibRoots;
          PS.Filter:= BuildFilter(AManifest, Sec);
          // DedupExcludeRoots: computed in pass 2
          Items.Add(PS);
        end;
      end // if
      else
      begin
        // smFolderTree or smClosure
        PS:= Default(TPlanSection);
        PS.Name:= Sec.Name;
        PS.Mode    := Mode;
        PS.Platform:= '';

        { NOT ExpandDbPath here (that is the smLibrary path, above): a project
          section with no explicit "db" is anchored to ITS OWN project file, not
          to <OutDir>\<Name>.sqlite -- ExpandSectionDb is the one function that
          knows that (project -> _D-RAG home; folder scan -> the OutDir
          default), and migrate-dbs's manifest rewrite depends on this function
          agreeing with it, or a post-migration `index --all` would recreate a
          second, stale database at the old OutDir location. }
        PS.DbPath:= ExpandSectionDb(AManifest, Sec);
        PS.Roots:= ResolveRoots(Sec, AManifest.RootDir);
        PS.Filter:= BuildFilter(AManifest, Sec);
        PS.LibraryResolve:= Sec.LibraryResolve;
        PS.Defines       := Sec.Defines;
        PS.LibraryResolveDb:= '';
        PS.LibraryResolveError:= '';
        if Sec.LibraryResolveName <> '' then NamedLibraryDb(AManifest, Sec.LibraryResolveName, PS.LibraryResolveDb, PS.LibraryResolveError);
        Items.Add(PS);
      end;
    end; // for

    // --- Pass 2: compute DedupExcludeRoots for each item ---
    // We need a snapshot of all roots per name at this point.
    for I:= 0 to Items.Count - 1 do
    begin
      PS:= Items[I];
      DedupRoots:= nil;

      // Find the matching manifest section's DedupAgainst list
      var MatchSec: TIndexSection;
      if not AManifest.FindSection(PS.Name, MatchSec) then
      begin
        Items[I]:= PS;
        Continue;
      end;

      for DA in MatchSec.DedupAgainst do
      begin
        if DA = '*' then
          // All sections except this one
          CollectRootsExcept(Items.ToArray, PS.Name, DedupRoots)
        else CollectRootsByName(Items.ToArray, DA, DedupRoots);
      end;

      PS.DedupExcludeRoots:= DedupRoots;
      Items[I]:= PS;
    end; // for

    Result.Items:= Items.ToArray;
  finally
    Items.Free;
  end; // try
end; // function

end.
