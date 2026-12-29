unit DRagLint.Lint.SharedScope;

{ SHARED-UNIT-SCOPE (1.41, owner ruling 2026-11-02: UNION). A unit compiled by several
  projects is judged by every project that lists it, not by the one DB a lint run opened.
  Spec: docs\superpowers\specs\2026-11-03-shared-unit-scope-design.md. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>Opens (or returns an already-open) read-only store for a project named by
  /// a manifest section or by a shared unit's `dl:shared` header.</summary>
  /// <param name="AProjectName">The project / manifest section name; case-insensitive.</param>
  /// <returns>An open store, or nil when the name resolves to no configured index or the
  /// index cannot be opened. nil means "could not check", never "not used there".</returns>
  /// <remarks>
  /// The caller owns the returned store's lifetime for the whole run.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintRun.pas), [drag-lint]declaration (DRagLint.Lint.ProjectRules.pas), [drag-lint]declaration (DRagLint.Lint.SharedScope.pas), [drag-lint]declaration (DRagLint.V151.Api.pas), [drag-lint]DRagLint.CLI.LintRun.MakeSiblingStoreResolver (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Lint.ProjectRules.CollectDependentProjectNotRecompiled (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.SharedScope.TSharedScope.Create (DRagLint.Lint.SharedScope.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiblingStoreResolver = reference to function(const AProjectName: string): ISymbolStore;

  /// <summary>Lists every project section name of the manifest the run reads.</summary>
  /// <returns>Section names; empty when no manifest loads.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.LintRun.pas), [drag-lint]declaration (DRagLint.Lint.ProjectRules.pas), [drag-lint]declaration (DRagLint.Lint.SharedScope.pas), [drag-lint]declaration (DRagLint.V151.Api.pas), [drag-lint]DRagLint.CLI.LintRun.MakeSiblingProjectLister (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), [drag-lint]DRagLint.Lint.SharedScope.TSharedScope.Create (DRagLint.Lint.SharedScope.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiblingProjectLister = reference to function: TArray<string>;

  /// <summary>Does ASibling use the symbol under judgement?</summary>
  /// <param name="ASibling">An open store of a project that lists the unit.</param>
  /// <returns>True when the sibling's index shows a use.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.SharedScope.TSharedScope.Judge (DRagLint.Lint.SharedScope.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiblingUse = reference to function(const ASibling: ISymbolStore): Boolean;

  /// <summary>Verdict of TSharedScope.Judge.</summary>
  /// <remarks>
  /// svNotShared: no other project lists the unit -- judge from the own DB alone.
  /// svUsedElsewhere: a listing project uses it -- no finding. svUnusedEverywhere: every
  /// listing project was checked, fresh, and none uses it -- report. svUndecided: a listing
  /// project's index is missing, will not open or is stale -- do not report.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.SharedScope.TSharedScope.Judge (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas), DRagLint.Lint.UsesCertainty.TUsesCertainty.SiblingsKeep (DRagLint.Lint.UsesCertainty.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSharedVerdict = (svNotShared, svUsedElsewhere, svUnusedEverywhere, svUndecided);

  /// <summary>Finds the projects that list a unit and asks each whether a symbol of it
  /// is used.</summary>
  /// <remarks>
  /// The listing set of a unit path P: every name on P's `dl:shared` header, plus every
  /// manifest section whose index holds a `files` row for P (a project index is its
  /// `.dproj` compile closure). The run's own store is excluded. A header-named project
  /// whose index is missing, will not open or is not fresh makes every verdict on P
  /// svUndecided; a manifest section that will not open is ignored (nothing says it lists
  /// P). A `.groupproj` peer with no index whose project file lists P (AddDiscoveredPeers) makes
  /// every verdict on P svUndecided too (1.52 BK-TAILS-ENG). 1.68 NOISE-2: so does a project file with no index
  /// found under the own project's repository folder or the deepest folder holding both the project and P
  /// (ScanPeersFor) that lists P -- one summary stderr line for all of them. LAZY: nothing is opened until the first Judge; the listing set, the self test and
  /// the freshness probe are cached per path / per project for the object's life.
  /// Not thread-safe; one per lint run.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas), DRagLint.V167.RCG4.TUnusedRun.Create (DRagLint.V167.RCG4.pas), DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas), DRagLint.V290.NewaCalls.TKnownCalls.WithoutOtherUsers (DRagLint.V290.NewaCalls.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Lint.ProjectRules, DRagLint.Lint.ReadNeverAssigned, DRagLint.Lint.UnusedGlobal, DRagLint.Lint.UsesCertainty, DRagLint.V152.ATLB, DRagLint.V167.RCG4, DRagLint.V290.LocalOwnUnit, DRagLint.V290.NewaCalls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSharedScope = class
  private
    FStore   : ISymbolStore;
    FResolve : TSiblingStoreResolver;
    FLister  : TSiblingProjectLister;
    FNames   : TArray<string>;
    FNamesOk : Boolean;
    FListing : TDictionary<string, TArray<string>>;
    FWhyNot  : TDictionary<string, string>;
    FUsable  : TDictionary<string, Boolean>;
    FAddsNoFile  : TDictionary<string, Boolean>;
    FBlocked : TDictionary<string, Integer>;  { listing project whose index could not be asked -> verdicts withheld }
    FWhyProj : TDictionary<string, string>;   { unit path -> the project FWhyNot is about }
    FBlocker : string;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->ISymbolStore -- Observed: nil;
    /// FResolve(Trim(AName)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Export.DoExportObsidian (DRagLint.CLI.Export.pas) ?, DRagLint.Doc.CoveredBy.TIndexTests.LoadByConvention (DRagLint.Doc.CoveredBy.pas) ?, DRagLint.FormsMap.GenerateFormsCsvCore (DRagLint.FormsMap.pas) ?, DRagLint.Lint.SharedScope.TSharedScope.Judge (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.SharedScope.TSharedScope.ResolvePath (DRagLint.Lint.SharedScope.pas) (+85 more)</para>
    /// <para>Calls: FResolve, System.SysUtils.Trim</para>
    /// <para>Reads: FResolve</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.AddsNoFile"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.Create"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.Destroy"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.IsSelf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Open(const AName: string): ISymbolStore;
    /// <summary><!-- drag-lint:auto sum -->The run's own DB, reopened through the
    /// manifest. Cheap meta first; a match is confirmed by every own file path being
    /// present in the sibling (two DBs built in one second share a stamp).</summary>
    /// <param name="ASibling"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.SharedScope.TSharedScope.ResolvePath (DRagLint.Lint.SharedScope.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue</para>
    /// <para>Reads: FStore</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.AddsNoFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsSelf(const ASibling: ISymbolStore): Boolean;
    /// <summary>True when every file of ASibling that still exists on disk is also in the run's own index: an older index of the same folder.</summary>
    /// <param name="AName">Section name of the sibling; the verdict is kept per name.</param>
    /// <param name="ASibling">The sibling's open store; must not be nil.</param>
    /// <returns>True when the sibling cannot hold a use the own index lacks, so it must not withhold a finding.</returns>
    function AddsNoFile(const AName: string; const ASibling: ISymbolStore): Boolean;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASibling"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ProbeIndexFreshness(ASibling,
    /// 1).Verdict = fvFresh.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.SharedScope.TSharedScope.Judge (DRagLint.Lint.SharedScope.pas)</para>
    /// <para>Calls: DRagLint.Index.Freshness.ProbeIndexFreshness, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FUsable</para>
    /// <seealso cref="DRagLint.Index.Freshness.ProbeIndexFreshness"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.AddsNoFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsUsable(const AName: string; const ASibling: ISymbolStore): Boolean;
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.SharedScope.TSharedScope.Judge (DRagLint.Lint.SharedScope.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Lint.SharedScope.AnnounceUnindexedPeer, DRagLint.Lint.SharedScope.NoteScanWithheld, DRagLint.Lint.SharedScope.ScanPeersFor, DRagLint.Lint.SharedScope.TSharedScope.AddsNoFile, DRagLint.Lint.SharedScope.TSharedScope.IsSelf, DRagLint.Lint.SharedScope.TSharedScope.Open, DRagLint.Lint.SharedScope.UnindexedPeerListing, DRagLint.Lint.SharedUnit.TSharedUnit.ProjectsOf (+15 more)</para>
    /// <para>Complexity: 27 (cyclomatic, outer body), 90 lines (full implementation)</para>
    /// <para>Reads: FListing, FWhyNot, FWhyProj, FStore, FLister, FNamesOk, FNames   Writes: FNamesOk, FNames</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.AnnounceUnindexedPeer"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.NoteScanWithheld"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.ScanPeersFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ResolvePath(const APath: string);
  public
    /// <summary>Binds the scope to the run's own store and the CLI's resolvers.</summary>
    /// <param name="AStore">The run's own project store.</param>
    /// <param name="AResolve">Opens a project's store by name; nil = no sibling can be opened.</param>
    /// <param name="ALister">Lists the manifest's section names; nil = header names only.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas), DRagLint.V167.RCG4.TUnusedRun.Create (DRagLint.V167.RCG4.pas), DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas), DRagLint.V290.NewaCalls.TKnownCalls.WithoutOtherUsers (DRagLint.V290.NewaCalls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FStore, FResolve, FLister, FListing, FWhyNot, FUsable, FAddsNoFile, FBlocked (+1 more)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.AddsNoFile"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.Destroy"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.IsSelf"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.IsUsable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AStore: ISymbolStore; const AResolve: TSiblingStoreResolver;
                       const ALister: TSiblingProjectLister);
    /// <summary>Frees the caches; the stores belong to the resolver's owner.</summary>
    /// <remarks>
    /// Console processes: first writes one stderr line per listing project whose missing or stale index
    /// made verdicts svUndecided (how many, and the reindex command) -- a withheld finding is never silent.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.SharedScope.AnnounceBlocked, DRagLint.Lint.SharedScope.AnnounceScanWithheld, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.ToArray, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FBlocked, FWhyProj, FUsable, FAddsNoFile, FWhyNot, FListing</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Lint.SharedScope.AnnounceBlocked"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.AnnounceScanWithheld"/>
    /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TKeyCollection.ToArray"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Judges one symbol of the unit at AUnitPath across the projects that list it.</summary>
    /// <param name="AUnitPath">The unit's path as the own store records it.</param>
    /// <param name="AUsed">Asked once per listing project, until one answers True.</param>
    /// <param name="AProjects">Out: the listing projects (comma-separated) for a message;
    /// for svUndecided, why no verdict was reached.</param>
    /// <returns>The verdict; see TSharedVerdict.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.SiblingMayWrite (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas), DRagLint.Lint.UsesCertainty.TUsesCertainty.SiblingsKeep (DRagLint.Lint.UsesCertainty.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) (+3 more)</para>
    /// <para>Calls: AUsed, DRagLint.Lint.SharedScope.NoteAsked, DRagLint.Lint.SharedScope.TSharedScope.IsUsable, DRagLint.Lint.SharedScope.TSharedScope.Open, DRagLint.Lint.SharedScope.TSharedScope.ResolvePath, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.Format/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: svUndecided; svUnusedEverywhere</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 37 lines (full implementation)</para>
    /// <para>Reads: FListing, FWhyNot, FBlocker, FWhyProj, FBlocked   Writes: FBlocker</para>
    /// <para>Mutates: AProjects (out)</para>
    /// <seealso cref="DRagLint.Lint.SharedScope.NoteAsked"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.IsUsable"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.Open"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSharedScope.ResolvePath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Judge(const AUnitPath: string; const AUsed: TSiblingUse; out AProjects: string): TSharedVerdict;
    /// <summary>The project whose missing or stale index made the last Judge answer svUndecided; '' after any other
    /// verdict. Pass it to NoteUndecidedSite.</summary>
    property Blocker: string read FBlocker;
  end;

  /// <summary>One withheld finding site (NoteUndecidedSite).</summary>
  TUndecidedSite = record
    /// <summary>The unit path as the own store records it.</summary>
    FilePath: string;
    /// <summary>The line of the finding that was withheld.</summary>
    Line: Integer;
    /// <summary>The rule id that would have fired.</summary>
    Rule: string;
    /// <summary>The listing project whose index could not be asked.</summary>
    Project: string;
  end;

  /// <summary>The refs of a sibling store that name each of a fixed set of lower-cased names,
  /// read with ONE FindRefsNamingInFiles pass per sibling (chunked) instead of one full refs
  /// scan per name, plus a per-sibling cache of source lines.</summary>
  /// <remarks>
  /// 1.68 LINTPERF2: a TSiblingUse callback that called FindRefsNamingInFiles(All, [Name]) once per
  /// suspect scanned the whole refs table per suspect (lower() defeats every index) -- the
  /// read-never-assigned pass of the all-OFF-rules lint-all spent most of its time there.
  /// A ref is filed under exactly the keys the store's WHERE matches on: lower(name_text), and
  /// the lowered, trimmed receiver text before its first '&lt;'; so RefsNaming(S, N) holds the rows
  /// FindRefsNamingInFiles(S.GetAllFileIds, [N]) returns, in the same order. Stores are keyed by
  /// identity: the sibling resolver keeps each store alive for the whole run. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Lint.InitSections.CollectGlobalNeverFreed (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.Lint.UnusedGlobal.TSiblingRefIndex.Create (DRagLint.Lint.UnusedGlobal.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas), DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Lint.InitSections, DRagLint.Lint.ReadNeverAssigned, DRagLint.Lint.UnusedGlobal, DRagLint.V152.ATLB, DRagLint.V290.LocalOwnUnit, DRagLint.V290.NewaCalls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiblingRefsByName = class
  strict private
    FNames: TArray<string>;
    FByStore: TObjectDictionary<Pointer, TDictionary<string, TArray<TReference>>>;
    FLines: TObjectDictionary<Pointer, TDictionary<Int64, TArray<string>>>;
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <returns><!-- drag-lint:auto -->TDictionary&lt;string,
    /// TArray&lt;TReference&gt;&gt; -- Observed: TDictionary&lt;string,
    /// TArray&lt;TReference&gt;&gt;.Create.</returns>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.SharedScope.TSiblingRefsByName.RefsNaming (DRagLint.Lint.SharedScope.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Interfaces.ISymbolStore.FindRefsNamingInFiles, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds, DRagLint.Lint.SharedScope.TSiblingRefsByName.Load.AddRow, DRagLint.Lint.SharedScope.TSiblingRefsByName.ReceiverKey, Pointer, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.ContainsKey (+8 more)</para>
    /// <para>Reads: FByStore, FNames</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindRefsNamingInFiles"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileIds"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Load.AddRow"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.ReceiverKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Load(const AStore: ISymbolStore): TDictionary<string, TArray<TReference>>;
  public
    /// <summary>Creates the cache for the given names; nothing is read until the first lookup.</summary>
    /// <param name="ALowerNames">The lower-cased names every later lookup asks for; a name outside
    /// this set always answers empty.</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.InitSections.CollectGlobalNeverFreed (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.Lint.UnusedGlobal.TSiblingRefIndex.Create (DRagLint.Lint.UnusedGlobal.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas), DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas) (+1 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.ToArray, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <para>Writes: FNames, FByStore, FLines</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TKeyCollection.ToArray"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const ALowerNames: TArray<string>);
    /// <summary>Frees every cached row and line.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FLines, FByStore</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Create"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.LinesOf"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Load"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.ReceiverKey"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.RefsNaming"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Same-receiver key the refs query matches on.</summary>
    /// <param name="AReceiver">A ref's receiver text.</param>
    /// <returns>The text before the first '&lt;', trimmed of blanks / tab / CR / LF, ASCII lower-cased.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->SQLite: lower(trim(CASE WHEN instr(r, '&lt;') &gt; 0 THEN substr(r,
    /// 1, instr(r, '&lt;') - 1) ELSE r END, ' ' || char(9) || char(10) || char(13))) -- the same
    /// four characters, ASCII lower-casing.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.SharedScope.TSiblingRefsByName.Load (DRagLint.Lint.SharedScope.pas)</para>
    /// <para>Calls: Copy, Pos, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Create"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Destroy"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.LinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ReceiverKey(const AReceiver: string): string; static;
    /// <summary>The refs of ASibling that FindRefsNamingInFiles(all files, [ALow]) would return.</summary>
    /// <param name="ASibling">An open sibling store; must not be nil.</param>
    /// <param name="ALow">One of the names given to Create.</param>
    /// <returns>The matching refs ordered by file id, line, column; empty when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.InitSections.CollectGlobalNeverFreed (DRagLint.Lint.InitSections.pas), DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.SiblingMayWrite (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.Lint.UnusedGlobal.TSiblingRefIndex.NamedElsewhere (DRagLint.Lint.UnusedGlobal.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas), DRagLint.V290.LocalOwnUnit.KeptBySiblings (DRagLint.V290.LocalOwnUnit.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Lint.SharedScope.TSiblingRefsByName.Load, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: nil</para>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Load"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Create"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.Destroy"/>
    /// <seealso cref="DRagLint.Lint.SharedScope.TSiblingRefsByName.LinesOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RefsNaming(const ASibling: ISymbolStore; const ALow: string): TArray<TReference>;
    /// <summary>The lines of one of ASibling's files, read once per run.</summary>
    /// <param name="ASibling">An open sibling store; must not be nil.</param>
    /// <param name="AFileId">A file id of that store.</param>
    /// <returns>The file's lines; nil when it cannot be read.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.SiblingMayWrite (DRagLint.Lint.ReadNeverAssigned.pas)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllLines/1, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, Pointer, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Returns: TSourceFile.ReadAllLines(ASibling.GetFilePath(AFileId)); nil</para>
    /// <para>Reads: FLines</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllLines"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LinesOf(const ASibling: ISymbolStore; AFileId: Int64): TArray<string>;
  end;

/// <summary>Records that the SHARED-UNIT-SCOPE verdict for a finding site was svUndecided, so
/// the finding was withheld and a dl:ok on that line cannot be judged.</summary>
/// <param name="AFile">The unit path as the own store records it.</param>
/// <param name="ALine">The line the finding would have been anchored on.</param>
/// <param name="ARule">The rule id that would have fired.</param>
/// <param name="AProject">The project that could not be asked (TSharedScope.Blocker).</param>
/// <remarks>
/// Thread-safe. Process-wide until ResetUndecidedSites; consulted by the review-marker-unused pass so a marker
/// whose finding was withheld for want of a fresh sibling index reads as "cannot judge", not
/// "suppresses nothing" (DLOK-UNDECIDED).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintJobs.TakeOverNotes (DRagLint.CLI.LintJobs.pas), DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.Lint.ReadNeverAssigned.CollectReadNeverAssigned.SiblingMayWrite (DRagLint.Lint.ReadNeverAssigned.pas), DRagLint.Lint.UnusedGlobal.CollectUnusedGlobal (DRagLint.Lint.UnusedGlobal.pas), DRagLint.V152.ATLB.TV152ATLBRules.CheckProject (DRagLint.V152.ATLB.pas) (+3 more)</para>
/// <para>Calls: DRagLint.Lint.SharedScope.SiteKey, System.Generics.Collections.TDictionary.AddOrSetValue</para>
/// <seealso cref="DRagLint.Lint.SharedScope.SiteKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure NoteUndecidedSite(const AFile: string; ALine: Integer; const ARule, AProject: string);

/// <summary>Forgets every recorded site and every other index asked: a lint-all run starts with none, also in a process that ran one before.</summary>
/// <remarks>
/// Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintJobs.TLintWorker.Open (DRagLint.CLI.LintJobs.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.Clear</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResetUndecidedSites;

/// <summary>The sites recorded since the last ResetUndecidedSites, one per file, line and rule, in no order.</summary>
/// <returns>The sites; nil when nothing was withheld.</returns>
/// <remarks>
/// Thread-safe (a copy).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintJobs.TLintWorker.Closed (DRagLint.CLI.LintJobs.pas), DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.ToArray</para>
/// <para>Returns: GUndecided.Values.ToArray</para>
/// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UndecidedSites: TArray<TUndecidedSite>;

/// <summary>Was NoteUndecidedSite called for this site in this process?</summary>
/// <param name="AFile">A file path; compared after slash and case normalisation.</param>
/// <param name="ALine">The line.</param>
/// <param name="ARule">The rule id; case-insensitive.</param>
/// <returns>True when the site's shared-scope verdict was undecided.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.SharedScope.SiteKey, System.Generics.Collections.TDictionary.ContainsKey</para>
/// <para>Returns: GUndecided.ContainsKey(SiteKey(AFile, ALine, ARule))</para>
/// <seealso cref="DRagLint.Lint.SharedScope.SiteKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsUndecidedSite(const AFile: string; ALine: Integer; const ARule: string): Boolean;

/// <summary>Records the attempt to open another project's index, for OtherIndexNotes.</summary>
/// <param name="AName">The project's name; case-insensitive.</param>
/// <param name="ADb">The index file.</param>
/// <param name="AOpened">False when the file exists and cannot be read as an index.</param>
/// <remarks>
/// Thread-safe. Kept until ResetUndecidedSites.
/// </remarks>
procedure NoteOtherIndex(const AName, ADb: string; AOpened: Boolean);

type
  /// <summary>What this run did with the index of one other project.</summary>
  TOtherIndexUse = record
    /// <summary>The project's name, lower case.</summary>
    Name: string;
    /// <summary>The index file; '' when none was found.</summary>
    Db: string;
    /// <summary>False when the file exists and cannot be read as an index.</summary>
    Opened: Boolean;
    /// <summary>True when at least one check asked it.</summary>
    Asked: Boolean;
    /// <summary>The checks that report nothing because this project uses the symbol.</summary>
    UsedThere: Integer;
  end;

/// <summary>The indexes of other projects this run opened, tried to open or asked (`lint-all --json`).</summary>
/// <returns>One record per project, sorted by name.</returns>
/// <remarks>
/// Thread-safe.
/// </remarks>
function OtherIndexUses: TArray<TOtherIndexUse>;

/// <summary>Adds what a scan process of lint-all --jobs did with the index of one other project.</summary>
/// <param name="AUse">A record of its OtherIndexUses.</param>
/// <remarks>
/// Thread-safe. Afterwards the lists are as if this process had asked that index itself.
/// </remarks>
procedure AddOtherIndexUse(const AUse: TOtherIndexUse);

/// <summary>Judges every unit with the index of its own project only (`lint-all --shared-db none`): no index of another
/// project is asked and none that is missing withholds a check.</summary>
/// <param name="AAlone">True to judge alone; False = the default.</param>
/// <remarks>
/// Set it before the rules run; it holds until the next call.
/// </remarks>
procedure JudgeAlone(AAlone: Boolean);

/// <summary>Which other project indexes this run asked about shared units: one line that names each asked index, its answers
/// "used there" and its file, and one line per index that is declared but could not be opened.</summary>
/// <returns>The lines, sorted by name; nil when no index was asked and none failed to open.</returns>
/// <remarks>
/// Thread-safe. 2.8 SIBLING28: a finding that another project's use suppresses left no trace, and an unreadable index was
/// skipped without a word.
/// </remarks>
function OtherIndexNotes: TArray<string>;

type
  /// <summary>Which other PROGRAM lists a unit: the program files (.dpr, with their .dproj) found around one
  /// project, read once.</summary>
  /// <remarks>A dl:ok for `unit-used-by-no-unit` in a unit two programs list can answer the finding of
  /// the other one, so one program's run cannot call it dead. Reads project files only, no index: the unit must be
  /// named by a DCCReference or an `in '...'` path. Lazy: no folder is read before the first Lists. Folders are those
  /// ScanPeersFor visits (repository folder, deepest common folder). Not thread-safe; owned by the caller.</remarks>
  TOtherPrograms = class
  private
    FOwnProject: string;
    FRoots     : TDictionary<string, Boolean>;
    FProgramOf : TDictionary<string, string>;
  public
    /// <summary>Remembers the own project; reads nothing.</summary>
    /// <param name="AOwnProject">The .dpr / .dproj the run's index was built from; '' = unknown, then no program
    /// is ever named.</param>
    constructor Create(const AOwnProject: string);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The program file of another project that lists the unit.</summary>
    /// <param name="AUnitPath">The unit's path.</param>
    /// <returns>That .dpr or .dproj; '' when none was found or the own project is unknown.</returns>
    function Lists(const AUnitPath: string): string;
  end;

/// <summary>The repository folder of ADir: the nearest ancestor (ADir included) holding a .git or .hg entry.</summary>
/// <param name="ADir">The folder to start from.</param>
/// <returns>That folder; '' when there is none.</returns>
/// <remarks>A drive root is probed as 'C:\.git', never as the drive-relative 'C:.git' (2.4 GENPACWD24).</remarks>
function RepoRootOf(const ADir: string): string;

/// <summary>B16 (1.52 BK-XPROJ): adds the indexes of the projects in the same project group, which need no manifest
/// section, so a unit another project compiles is judged there too.</summary>
/// <param name="APrimaryDb">The run's --db ('' = the manifest picked it).</param>
/// <param name="AProjectPath">The run's --project ('' when none).</param>
/// <param name="AIndexedProject">The project file APrimaryDb was built from ('' = unknown); it stands in for a missing
/// AProjectPath when APrimaryDb is a copy.</param>
/// <param name="AIsCopy">True when APrimaryDb is not a DB the manifest registers.</param>
/// <param name="ANameToDb">Lowercased project name -> DB path; an existing non-empty entry is
/// never replaced.</param>
/// <remarks>
/// Every `.groupproj` in the project folder or up to two parents lists peer `.dproj` files. Where a peer's index is looked
/// for: (a) COPY, --db outside any `_D-RAG` folder: `peer base name.sqlite` beside the copy, never the peer's own index
/// (v1511 F1). (b) REAL, --db in its project's `_D-RAG` folder, or a registered --db with --project:
/// `peer folder\_D-RAG\peer base name.sqlite`. A candidate is only a candidate: TSharedScope still keeps a peer only when
/// its index holds the unit's file, and judges only a fresh one. Reads directory listings and `.groupproj`
/// text; opens no store. Exceptions from the file system are swallowed per entry.
/// 2.8 SIBLING28: any other database beside a copy is NOT a peer. Until 2.7 each one was, so the findings of a project
/// changed with the folder its index lay in. HeaderNamedCopy finds the one a dl:shared header names.
/// 1.52 BK-TAILS-ENG: in case (b) a `.groupproj` peer whose index file does NOT exist is recorded as unindexed
/// (its `.dproj` DCCReference entries and `.dpr` / `.dpk` `in '...'` paths are read); TSharedScope.Judge
/// then answers svUndecided for every unit it lists and writes one stderr line per such peer.
/// 1.52 TAILS-ENG2: the same for every unit in a folder the unindexed peer searches (its own folder and
/// its `.dproj` DCC_UnitSearchPath) -- the peer may compile such a unit without listing it.
/// 1.68 NOISE-2: also records the run's own project file, around which TSharedScope later scans for project
/// files no manifest or group names (a copy run without a project path records none and scans nothing).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.LoadSiblingNameToDb (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.SharedScope.AddGroupPeers, DRagLint.Lint.SharedScope.GroupProjsIn, System.Generics.Collections.TDictionary.Clear, System.SysUtils.ChangeFileExt, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath, System.SysUtils.SameText/2</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 45 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Lint.SharedScope.AddGroupPeers"/>
/// <seealso cref="DRagLint.Lint.SharedScope.GroupProjsIn"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddDiscoveredPeers(const APrimaryDb, AProjectPath, AIndexedProject: string; AIsCopy: Boolean;
  const ANameToDb: TDictionary<string, string>);

/// <summary>Adds the project of an index the caller names itself (--shared-db).</summary>
/// <param name="ANameToDb">Lowercased project name -> DB path; an existing non-empty entry is never replaced.</param>
/// <param name="ADb">The index; its file name without extension is the project's name.</param>
procedure AddNamedPeer(const ANameToDb: TDictionary<string, string>; const ADb: string);

/// <summary>The index of the project a dl:shared header names, beside a copy of the run's own index.</summary>
/// <param name="APrimaryDb">The run's --db.</param>
/// <param name="AProjectName">The name as the header spells it.</param>
/// <returns>`AProjectName.sqlite` in the folder of APrimaryDb when that file exists and is another one; '' otherwise, and
/// always '' for a --db in a `_D-RAG` folder (that folder belongs to one project).</returns>
function HeaderNamedCopy(const APrimaryDb, AProjectName: string): string;

/// <summary>v158 RC-5: when a --db copy sits in a <c>_D-RAG</c> folder of a WORKTREE, finds the
/// registered root it mirrors: the registered DB of the same file name whose path shares the
/// longest tail with the copy's (file, <c>_D-RAG</c>, project folder and up).</summary>
/// <param name="APrimaryDb">The run's --db (the copy).</param>
/// <param name="ARegistered">Every DB path the manifest registers.</param>
/// <param name="ARegRoot">Out: the registered root (e.g. <c>C:\Projects\Repo</c>); '' when none.</param>
/// <param name="ACopyRoot">Out: the copy's root (e.g. <c>C:\TEMP\lanes\X\wt</c>); '' when none.</param>
/// <returns>True when exactly one registered DB shares a tail of at least three components
/// (file, <c>_D-RAG</c>, project folder) and the roots differ.</returns>
/// <remarks>
/// Pure path arithmetic; touches no file. A tie between two registered DBs is no mirror.
/// REV-157 nit 1: a plugin DB in a worktree saw no sibling, because a worktree never keeps
/// the CLI's copy BESIDE it, so a shared unit (Core.Model) was judged by the plugin alone.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.LoadSiblingNameToDb (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFileName, System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 46 lines (full implementation)</para>
/// <para>Mutates: ARegRoot (out), ACopyRoot (out)</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileDir"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WorktreeMirror(const APrimaryDb: string; const ARegistered: TArray<string>;
  out ARegRoot, ACopyRoot: string): Boolean;

/// <summary>v158 RC-5: ADb moved from ARegRoot to the same relative place under ACopyRoot.</summary>
/// <param name="ADb">A registered DB path.</param>
/// <param name="ARegRoot">The registered root WorktreeMirror found.</param>
/// <param name="ACopyRoot">The copy's root WorktreeMirror found.</param>
/// <returns>The mirrored path, or '' when ADb is not under ARegRoot (or a root is '').</returns>
/// <remarks>
/// Pure; the caller checks that the file exists.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.LoadSiblingNameToDb (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Copy, System.StrUtils.StartsText, System.SysUtils.ExpandFileName, System.SysUtils.IncludeTrailingPathDelimiter</para>
/// <para>Returns: ''; IncludeTrailingPathDelimiter(ACopyRoot) + Copy(Db, Length(Prefix) + 1, MaxInt)</para>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WorktreeMirrorPath(const ADb, ARegRoot, ACopyRoot: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Lint.SharedUnit,  { TSharedUnit.ProjectsOf -- the header-declared projects }
  DRagLint.Lint.ProjectChecks.Parse,  { ReadDCCReferences / FindSiblingProgramFile -- what an unindexed peer lists }
  DRagLint.Index.Closure,  { TClosureResolver.ProjectSearchPaths -- the folders an unindexed peer searches }
  DRagLint.Project.Resolver,  { TProjectResolver.ResolveProjectOnly -- the same folders, $(MACRO) entries expanded }
  DRagLint.Index.Freshness;  { ProbeIndexFreshness -- a stale sibling proves nothing }

const
  { 1.52 TAILS-ENG2: GUnindexedPeerOf key prefix of a FOLDER an unindexed peer searches (vs a listed file) }
  SEARCH_DIR_KEY = 'dir:';

type
  /// <summary>What this run did with one other project's index.</summary>
  TOtherIndex = record
    Db       : string;
    Opened   : Boolean;
    Asked    : Boolean;
    UsedThere: Integer;  { Judge verdicts svUsedElsewhere this index gave }
  end;

var
  GUndecided: TDictionary<string, TUndecidedSite>;
  { 2.8 SIBLING28: lowercased project name -> its index in this run. Guarded by itself. }
  GOtherIndex: TDictionary<string, TOtherIndex>;
  { 2.9 W3-6: lint-all --shared-db none. Written before the rules run, only read by them. }
  GJudgeAlone: Boolean;
  { 1.52 BK-TAILS-ENG: lowercased full unit path -> the .dproj of a .groupproj peer that LISTS the unit
    but has no index; rebuilt by every AddDiscoveredPeers. }
  GUnindexedPeerOf: TDictionary<string, string>;
  { lowercased .dproj -> its info line was written (once per process) }
  GPeerAnnounced: TDictionary<string, Boolean>;
  { 1.68 FP168-MISC NOISE-2: the run's own project file ('' = no scan), the folders already scanned for
    project files, and the scanned peers that withheld a verdict (peer -> count). Guarded by GUnindexedPeerOf. }
  GScanOwnProject: string;
  GScannedRoots  : TDictionary<string, Boolean>;
  GScanPeerOf    : TDictionary<string, Integer>;

function SiteKey(const AFile: string; ALine: Integer; const ARule: string): string;
var
  P: string;
begin
  P:= StringReplace(AFile, '/', '\', [rfReplaceAll]);
  if P <> '' then P:= ExpandFileName(P);
  Result:= LowerCase(P) + '|' + IntToStr(ALine) + '|' + LowerCase(ARule);
end;

procedure NoteUndecidedSite(const AFile: string; ALine: Integer; const ARule, AProject: string);
var
  Site: TUndecidedSite;
begin
  Site.FilePath:= AFile;
  Site.Line    := ALine;
  Site.Rule    := ARule;
  Site.Project := AProject;
  TMonitor.Enter(GUndecided);
  try
    GUndecided.AddOrSetValue(SiteKey(AFile, ALine, ARule), Site);
  finally
    TMonitor.Exit(GUndecided);
  end;
end;

procedure ResetUndecidedSites;
begin
  TMonitor.Enter(GUndecided);
  try
    GUndecided.Clear;
  finally
    TMonitor.Exit(GUndecided);
  end;
  TMonitor.Enter(GOtherIndex);
  try
    GOtherIndex.Clear;
  finally
    TMonitor.Exit(GOtherIndex);
  end;
end;

procedure NoteOtherIndex(const AName, ADb: string; AOpened: Boolean);
var
  Entry: TOtherIndex;
begin
  TMonitor.Enter(GOtherIndex);
  try
    if not GOtherIndex.TryGetValue(LowerCase(AName), Entry) then Entry:= Default(TOtherIndex);
    Entry.Db    := ADb;
    Entry.Opened:= AOpened;
    GOtherIndex.AddOrSetValue(LowerCase(AName), Entry);
  finally
    TMonitor.Exit(GOtherIndex);
  end;
end;

{ One verdict asked from the index of AName; AUsed = that project uses the symbol, so no finding is reported. }
procedure NoteAsked(const AName: string; AUsed: Boolean);
var
  Entry: TOtherIndex;
begin
  TMonitor.Enter(GOtherIndex);
  try
    if not GOtherIndex.TryGetValue(LowerCase(AName), Entry) then Entry:= Default(TOtherIndex);
    Entry.Opened:= True;
    Entry.Asked := True;
    if AUsed then Inc(Entry.UsedThere);
    GOtherIndex.AddOrSetValue(LowerCase(AName), Entry);
  finally
    TMonitor.Exit(GOtherIndex);
  end;
end;

function OtherIndexNotes: TArray<string>;
var
  Entry: TOtherIndex;
begin
  Result:= nil;
  var Asked: TArray<string>:= nil;
  TMonitor.Enter(GOtherIndex);
  try
    var Names: TArray<string>:= GOtherIndex.Keys.ToArray;
    TArray.Sort<string>(Names);
    for var Name: string in Names do
    begin
      if not GOtherIndex.TryGetValue(Name, Entry) then Continue;
      if Entry.Asked then Asked:= Asked + [Format('%s (used there: %d) %s', [Name, Entry.UsedThere, Entry.Db])];
      if not Entry.Opened then
        Result:= Result + [Format('lint-all: note: the index of %s could not be opened: %s -- units it shares with this project were judged ' +
          'without it; reindex %0:s, then lint again', [Name, Entry.Db])];
    end;
  finally
    TMonitor.Exit(GOtherIndex);
  end;
  if Asked = nil then Exit;
  Result:= [Format('lint-all: note: shared units were also judged by %d other %s: %s -- "used there" = a check that reports nothing because that ' +
    'project uses the symbol', [Length(Asked), (if Length(Asked) = 1 then 'index' else 'indexes'), string.Join('; ', Asked)])] + Result;
end;

function OtherIndexUses: TArray<TOtherIndexUse>;
var
  Entry: TOtherIndex;
  Use  : TOtherIndexUse;
begin
  Result:= nil;
  TMonitor.Enter(GOtherIndex);
  try
    var Names: TArray<string>:= GOtherIndex.Keys.ToArray;
    TArray.Sort<string>(Names);
    for var Name: string in Names do
    begin
      if not GOtherIndex.TryGetValue(Name, Entry) then Continue;
      Use.Name     := Name;
      Use.Db       := Entry.Db;
      Use.Opened   := Entry.Opened;
      Use.Asked    := Entry.Asked;
      Use.UsedThere:= Entry.UsedThere;
      Result:= Result + [Use];
    end;
  finally
    TMonitor.Exit(GOtherIndex);
  end;
end;

procedure AddOtherIndexUse(const AUse: TOtherIndexUse);
var
  Entry: TOtherIndex;
begin
  TMonitor.Enter(GOtherIndex);
  try
    if not GOtherIndex.TryGetValue(AUse.Name, Entry) then Entry:= Default(TOtherIndex);
    if AUse.Db <> '' then Entry.Db:= AUse.Db;
    Entry.Opened:= AUse.Opened;
    Entry.Asked := Entry.Asked or AUse.Asked;
    Inc(Entry.UsedThere, AUse.UsedThere);
    GOtherIndex.AddOrSetValue(AUse.Name, Entry);
  finally
    TMonitor.Exit(GOtherIndex);
  end;
end;

procedure JudgeAlone(AAlone: Boolean);
begin
  GJudgeAlone:= AAlone;
end;

function UndecidedSites: TArray<TUndecidedSite>;
begin
  TMonitor.Enter(GUndecided);
  try
    Result:= GUndecided.Values.ToArray;
  finally
    TMonitor.Exit(GUndecided);
  end;
end;

function IsUndecidedSite(const AFile: string; ALine: Integer; const ARule: string): Boolean;
begin
  TMonitor.Enter(GUndecided);
  try
    Result:= GUndecided.ContainsKey(SiteKey(AFile, ALine, ARule));
  finally
    TMonitor.Exit(GUndecided);
  end;
end;

const
  DRAG_DIR = '_D-RAG';
  GROUPPROJ_PARENT_LEVELS = 2;  { the project folder, its parent and grandparent }
  { v158 RC-5: the shortest common tail that makes a worktree mirror: file, _D-RAG, project folder }
  WORKTREE_MIRROR_MIN_TAIL = 3;

procedure AddPeer(const ANameToDb: TDictionary<string, string>; const AName, ADb: string);
var
  Cur: string;
begin
  if (AName = '') or (ADb = '') then Exit;
  if ANameToDb.TryGetValue(LowerCase(AName), Cur) and (Cur <> '') then Exit;
  for var Known: string in ANameToDb.Values do  { a manifest section already opens this DB }
    if SameText(ExpandFileName(Known), ExpandFileName(ADb)) then Exit;
  ANameToDb.AddOrSetValue(LowerCase(AName), ADb);
end;

procedure AddNamedPeer(const ANameToDb: TDictionary<string, string>; const ADb: string);
begin
  AddPeer(ANameToDb, ChangeFileExt(ExtractFileName(ADb), ''), ADb);
end;

function HeaderNamedCopy(const APrimaryDb, AProjectName: string): string;
begin
  Result:= '';
  var Name: string:= Trim(AProjectName);
  if (APrimaryDb = '') or (Name = '') or not TPath.HasValidFileNameChars(Name, False) then Exit;
  var Primary: string:= ExpandFileName(APrimaryDb);
  if SameText(ExtractFileName(ExtractFileDir(Primary)), DRAG_DIR) then Exit;
  var Db: string:= TPath.Combine(ExtractFilePath(Primary), Name + '.sqlite');
  if TFile.Exists(Db) and not SameText(Db, Primary) then Result:= Db;
end;

{ 1.52 BK-TAILS-ENG: records every unit the unindexed peer ADproj LISTS -- its .dproj DCCReference entries
  and its .dpr / .dpk `in '...'` paths -- so TSharedScope reads a verdict on such a unit as undecidable.
  1.52 TAILS-ENG2: also every folder it searches (its own folder + DCC_UnitSearchPath, via
  TClosureResolver.ProjectSearchPaths): a unit in one of them MAY be compiled by the peer unlisted, so it
  is undecidable too. Deliberately over-approximate (no closure walk without an index).
  1.52.3 EXT-RES-TAILS: a search-path entry written as a $(MACRO) (an IDE Environment Variable or a process
  environment variable) is expanded too (TProjectResolver.ResolveProjectOnly). A unit on the IDE LIBRARY
  path needs no entry here: lint-all treats a unit under a library root as library and reports nothing on it. }
{ 1.68.3 TAILS: a reference the scan read out of a project file or program text is TEXT, not a checked path -- the
  `in '...'` regex also matches string literals that span lines, so a ref can hold CR/LF, quotes or wildcards, and
  TPath.Combine raised EInOutArgumentException ("Invalid characters in path") out of lint-all's project-rules phase
  (any repository holding such a .dpr, e.g. DL's own tests\). A ref that is no path names no unit: '' = skip it. }
function RefFullPath(const ADir, ARef: string): string;
begin
  Result:= '';
  if (ARef = '') or not TPath.HasValidPathChars(ARef, False) then Exit;
  Result:= LowerCase(ExpandFileName(TPath.Combine(ADir, ARef)));
end;

procedure NoteUnindexedPeer(const ADproj: string);
var
  Dir : string;
  Refs: TArray<string>;
  Prog: string;
begin
  Dir:= ExtractFilePath(ADproj);
  Prog:= '';
  try
    Refs:= ReadDCCReferences(ADproj);
    var ProgFile: string:= FindSiblingProgramFile(ADproj);
    if ProgFile <> '' then Prog:= StripPasCommentsKeepLayout(TSourceFile.ReadAllText(ProgFile));
  except  // dl:ok try-except-swallowed@2bb3 -- an unreadable peer project lists nothing; the run judges as before
    on E: Exception do Exit;
  end;
  for var M: TMatch in TRegEx.Matches(Prog, '\bin\s+''([^'']+)''', [roIgnoreCase]) do
    Refs:= Refs + [M.Groups[1].Value];
  { 1.52 TAILS-ENG2: the folders the compiler searches for this peer -- its own folder and its
    DCC_UnitSearchPath. A unit there may be compiled by the peer without being listed. }
  var SearchDirs: TArray<string>:= TClosureResolver.ProjectSearchPaths(ADproj);
  { 1.52.3 EXT-RES-TAILS: the same search path with $(MACRO) entries expanded (ProjectSearchPaths skips them). }
  var Resolver: TProjectResolver:= TProjectResolver.Create;
  try
    try
      SearchDirs:= SearchDirs + Resolver.ResolveProjectOnly(ADproj);
    except  // dl:ok try-except-swallowed@6cec -- REVIEWED 2026-11-20 EXT-RES-TAILS: an unreadable peer .dproj keeps the unexpanded folders above; the run judges as before
      on E: Exception do ;  // dl:ok empty-on-handler@1c60 -- REVIEWED 2026-11-20 EXT-RES-TAILS: same contract as the except above
    end;
  finally
    Resolver.Free;
  end;
  TMonitor.Enter(GUnindexedPeerOf);
  try
    for var Ref: string in Refs do
    begin
      var Full: string:= RefFullPath(Dir, Ref);
      if (Full <> '') and not GUnindexedPeerOf.ContainsKey(Full) then GUnindexedPeerOf.Add(Full, ADproj);
    end;
    for var SDir: string in SearchDirs do
    begin
      var SFull: string:= RefFullPath(Dir, SDir);
      if SFull = '' then Continue;
      var Key: string:= SEARCH_DIR_KEY + ExcludeTrailingPathDelimiter(SFull);
      if not GUnindexedPeerOf.ContainsKey(Key) then GUnindexedPeerOf.Add(Key, ADproj);
    end;
  finally
    TMonitor.Exit(GUnindexedPeerOf);
  end;
end;

{ The .dproj of an unindexed peer that lists APath, or (1.52 TAILS-ENG2) whose search path holds its
  folder (AViaSearchPath); '' when none does. }
function UnindexedPeerListing(const APath: string; out AViaSearchPath: Boolean): string;
begin
  AViaSearchPath:= False;
  var Full: string:= LowerCase(ExpandFileName(StringReplace(APath, '/', '\', [rfReplaceAll])));
  TMonitor.Enter(GUnindexedPeerOf);
  try
    if GUnindexedPeerOf.TryGetValue(Full, Result) then Exit;
    AViaSearchPath:= GUnindexedPeerOf.TryGetValue(SEARCH_DIR_KEY + ExcludeTrailingPathDelimiter(ExtractFilePath(Full)), Result);
    if not AViaSearchPath then Result:= '';
  finally
    TMonitor.Exit(GUnindexedPeerOf);
  end;
end;

{ One stderr line per unindexed peer per process: which project could not be asked and how to fix it.
  Console processes only -- a GUI host has no ErrOutput to write to. }
procedure AnnounceUnindexedPeer(const ADproj: string);
begin
  TMonitor.Enter(GPeerAnnounced);
  try
    if GPeerAnnounced.ContainsKey(LowerCase(ADproj)) then Exit;
    GPeerAnnounced.Add(LowerCase(ADproj), True);
  finally
    TMonitor.Exit(GPeerAnnounced);
  end;
  if not IsConsole then Exit;
  try
    Writeln(ErrOutput, Format('drag-lint: cross-project: project %s (%s) lists units of this run but has no index -- ' +
      'unused-global / unused-public / member-could-be-private findings on those units are withheld as undecidable. ' +
      'Index it: drag-lint index --project "%s"', [ChangeFileExt(ExtractFileName(ADproj), ''), ADproj, ADproj]));
  except  // dl:ok try-except-swallowed@2bb3 -- an info line that cannot be written must not fail the lint run
    on E: Exception do Exit;
  end;
end;

const
  { 1.68 FP168-MISC NOISE-2: a scan that would visit more folders than this is dropped whole (a root that is
    too wide -- a drive, a folder of many repositories -- proves nothing about THIS project's siblings) }
  PEER_SCAN_MAX_DIRS = 4000;
  { a scan root needs this many path components ('C:\Projects\DB' = 3): never a drive or a top-level folder }
  PEER_SCAN_MIN_DEPTH = 3;
  PEER_SCAN_SKIP_DIRS: array[0..5] of string = ('win32', 'win64', 'debug', 'release', 'node_modules', 'lanes');

{ 1.68 NOISE-2: True for a folder the project-file scan does not enter -- hidden / tool folders ('.git',
  '.claude' worktrees, '_D-RAG', '__history', '_backup'), build output, and anything named like a backup. }
function SkipScanDir(const AName: string): Boolean;
var
  Low: string;
begin
  Low:= LowerCase(AName);
  Result:= (Low = '') or (Low[1] = '.') or (Low[1] = '_') or Low.Contains('backup') or (IndexStr(Low, PEER_SCAN_SKIP_DIRS) >= 0);
end;

{ 1.68 NOISE-2: the repository folder of ADir -- the nearest ancestor (ADir included) holding a .git or .hg
  entry; '' when there is none. }
function RepoRootOf(const ADir: string): string;
var
  D, Up: string;
begin
  Result:= '';
  D:= ExcludeTrailingPathDelimiter(ADir);
  while D <> '' do
  begin
    { IncludeTrailingPathDelimiter, not TPath.Combine: 'C:' + '.git' is relative to the current folder of C: }
    if TDirectory.Exists(IncludeTrailingPathDelimiter(D) + '.git') or TFile.Exists(IncludeTrailingPathDelimiter(D) + '.git')
       or TDirectory.Exists(IncludeTrailingPathDelimiter(D) + '.hg') then Exit(D);
    Up:= ExtractFileDir(D);
    if SameText(Up, D) then Break;
    D:= Up;
  end;
end;

{ 1.68 NOISE-2: the deepest folder holding both A and B; '' when they share no drive. }
function CommonFolder(const A, B: string): string;
var
  PA, PB: TArray<string>;
  I     : Integer;
begin
  Result:= '';
  PA:= ExcludeTrailingPathDelimiter(A).Split([PathDelim]);
  PB:= ExcludeTrailingPathDelimiter(B).Split([PathDelim]);
  I:= 0;
  while (I < Length(PA)) and (I < Length(PB)) and SameText(PA[I], PB[I]) do Inc(I);
  if I > 0 then Result:= string.Join(PathDelim, Copy(PA, 0, I));
end;

{ The full lower-cased paths of the units a project file lists -- a .dproj's DCCReference entries and its program
  file's `in '...'` paths, or those of a bare .dpr / .dpk; '' for a reference that is no path. AProgram = the
  program file read ('' when there is none). An unreadable project lists nothing. }
function UnitsListedBy(const AProjFile: string; out AProgram: string): TArray<string>;
var
  Refs: TArray<string>;
begin
  Result:= nil;
  Refs:= nil;
  AProgram:= '';
  try
    AProgram:= AProjFile;
    if SameText(ExtractFileExt(AProjFile), '.dproj') then
    begin
      Refs:= ReadDCCReferences(AProjFile);
      AProgram:= FindSiblingProgramFile(AProjFile);
    end;
    if AProgram <> '' then
      for var M: TMatch in TRegEx.Matches(StripPasCommentsKeepLayout(TSourceFile.ReadAllText(AProgram)), '\bin\s+''([^'']+)''', [roIgnoreCase]) do
        Refs:= Refs + [M.Groups[1].Value];
  except  // dl:ok try-except-swallowed@2bb3 -- an unreadable scanned project lists nothing; the run judges as before
    on E: Exception do Exit;
  end;
  for var Ref: string in Refs do Result:= Result + [RefFullPath(ExtractFilePath(AProjFile), Ref)];
end;

{ 1.68 NOISE-2: records the units a project file found by the scan LISTS -- a .dproj's DCCReference entries
  and its program file's `in '...'` paths, or those of a bare .dpr / .dpk -- as listed by an unindexed peer.
  Unlike NoteUnindexedPeer its search path is NOT read: a scanned test or tool project that searches the
  whole source tree would otherwise make every unit undecidable. }
procedure NoteScannedPeer(const AProjFile: string);
var
  Prog: string;
begin
  for var Full: string in UnitsListedBy(AProjFile, Prog) do
  begin
    if (Full <> '') and not GUnindexedPeerOf.ContainsKey(Full) then GUnindexedPeerOf.Add(Full, AProjFile);
    if not GScanPeerOf.ContainsKey(LowerCase(AProjFile)) then GScanPeerOf.Add(LowerCase(AProjFile), 0);
  end;
end;

{ 1.68 NOISE-2: the index files in ADir (a project's _D-RAG folder); empty when there are none or it cannot be listed. }
function DbsIn(const ADir: string): TArray<string>;
begin
  try
    Result:= if TDirectory.Exists(ADir) then TDirectory.GetFiles(ADir, '*.sqlite') else nil;
  except  { a folder that cannot be listed holds no index for this scan }
    on E: Exception do Result:= nil;
  end;
end;

{ 1.68 NOISE-2: the files of ADir; empty when it cannot be listed. }
function FilesOrNone(const ADir: string): TArray<string>;
begin
  try
    Result:= TDirectory.GetFiles(ADir);
  except  { a folder that cannot be listed holds no project for this scan }
    on E: Exception do Result:= nil;
  end;
end;

{ 1.68 NOISE-2: the sub-folders of ADir; empty when it cannot be listed. }
function DirsOrNone(const ADir: string): TArray<string>;
begin
  try
    Result:= TDirectory.GetDirectories(ADir);
  except  { a folder that cannot be listed holds no project for this scan }
    on E: Exception do Result:= nil;
  end;
end;

{ 1.68 NOISE-2: the project files under ARoot: every .dproj, and a .dpr / .dpk with no .dproj of the same
  name beside it; SkipScanDir folders are not entered. nil when the walk passes PEER_SCAN_MAX_DIRS. }
function ProjectFilesUnder(const ARoot: string): TArray<string>;
var
  Stack: TStack<string>;
  Dirs : Integer;
begin
  Result:= nil;
  Dirs:= 0;
  Stack:= TStack<string>.Create;
  try
    Stack.Push(ARoot);
    while Stack.Count > 0 do
    begin
      var D: string:= Stack.Pop;
      Inc(Dirs);
      if Dirs > PEER_SCAN_MAX_DIRS then Exit(nil);
      for var F: string in FilesOrNone(D) do
      begin
        var Ext: string:= LowerCase(ExtractFileExt(F));
        if (Ext = '.dproj')
           or (((Ext = '.dpr') or (Ext = '.dpk')) and not TFile.Exists(ChangeFileExt(F, '.dproj'))) then
          Result:= Result + [F];
      end;
      for var S: string in DirsOrNone(D) do
        if not SkipScanDir(ExtractFileName(S)) then Stack.Push(S);
    end;
  finally
    Stack.Free;
  end;
end;

{ The folders to look for other projects in: the own project's repository folder and the deepest folder holding
  both the project and the unit; one that is too close to the drive root is left out. }
function PeerScanRoots(const AOwnProject, AUnitPath: string): TArray<string>;
begin
  Result:= nil;
  var OwnDir: string:= ExtractFileDir(AOwnProject);
  var Roots: TArray<string>:= [RepoRootOf(OwnDir), CommonFolder(OwnDir, ExtractFileDir(ExpandFileName(AUnitPath)))];
  for var Root: string in Roots do
    if (Root <> '') and (Length(Root.Split([PathDelim])) >= PEER_SCAN_MIN_DEPTH) then Result:= Result + [Root];
end;

constructor TOtherPrograms.Create(const AOwnProject: string);
begin
  inherited Create;
  FOwnProject:= if AOwnProject = '' then '' else ExpandFileName(AOwnProject);
  FRoots     := TDictionary<string, Boolean>.Create;
  FProgramOf := TDictionary<string, string>.Create;
end;

destructor TOtherPrograms.Destroy;
begin
  FProgramOf.Free;
  FRoots.Free;
  inherited Destroy;
end;

function TOtherPrograms.Lists(const AUnitPath: string): string;
var
  Prog: string;
begin
  Result:= '';
  if FOwnProject = '' then Exit;
  for var Root: string in PeerScanRoots(FOwnProject, AUnitPath) do
  begin
    if FRoots.ContainsKey(LowerCase(Root)) then Continue;
    FRoots.Add(LowerCase(Root), True);
    for var P: string in ProjectFilesUnder(Root) do
    begin
      if SameText(ChangeFileExt(P, ''), ChangeFileExt(FOwnProject, '')) then Continue;
      var Listed: TArray<string>:= UnitsListedBy(P, Prog);
      { a package lists units too, but the rule grades the units of a program file only }
      if not SameText(ExtractFileExt(Prog), '.dpr') then Continue;
      for var U: string in Listed do
        if U <> '' then FProgramOf.TryAdd(U, P);
    end;
  end;
  if not FProgramOf.TryGetValue(LowerCase(ExpandFileName(AUnitPath)), Result) then Result:= '';
end;

{ 1.68 FP168-MISC NOISE-2 (INBOX noise-audit-legacy-rules: "exempt units listed in other projects' .dproj").
  Before a unit's listing set is resolved, scans for the projects that may list it although no manifest
  section, `.groupproj` or dl:shared header names them -- DL's test and tool projects, ORM3's TESTER /
  PACKAGE: the own project's repository folder and the deepest folder holding both the project and the unit.
  Each root once per run. A project whose folder holds an index (any `_D-RAG\*.sqlite`: a DB need not carry the
  project's name) is skipped -- the own project, and a sibling the manifest / group pass asks when registered. }
procedure ScanPeersFor(const AUnitPath: string);
var
  OwnStem: string;
begin
  if GScanOwnProject = '' then Exit;
  OwnStem:= LowerCase(ChangeFileExt(GScanOwnProject, ''));
  for var Root: string in PeerScanRoots(GScanOwnProject, AUnitPath) do
  begin
    TMonitor.Enter(GUnindexedPeerOf);
    try
      if GScannedRoots.ContainsKey(LowerCase(Root)) then Continue;
      GScannedRoots.Add(LowerCase(Root), True);
      for var P: string in ProjectFilesUnder(Root) do
      begin
        if LowerCase(ChangeFileExt(P, '')) = OwnStem then Continue;
        if Length(DbsIn(TPath.Combine(ExtractFilePath(P), DRAG_DIR))) > 0 then Continue;
        NoteScannedPeer(P);
      end;
    finally
      TMonitor.Exit(GUnindexedPeerOf);
    end;
  end;
end;

{ 1.68 NOISE-2: True (and counted) when APeer was found by ScanPeersFor -- its withheld verdicts go into one
  summary line (AnnounceScanWithheld) instead of a line per peer: a repository can hold hundreds of them. }
function NoteScanWithheld(const APeer: string): Boolean;
var
  N: Integer;
begin
  TMonitor.Enter(GUnindexedPeerOf);
  try
    Result:= GScanPeerOf.TryGetValue(LowerCase(APeer), N);
    if Result then GScanPeerOf[LowerCase(APeer)]:= N + 1;
  finally
    TMonitor.Exit(GUnindexedPeerOf);
  end;
end;

{ 1.68 NOISE-2: one stderr line naming how many verdicts the scanned peers withheld, and up to three of them. }
procedure AnnounceScanWithheld;
const
  NAMED_MAX = 3;
var
  Total, Peers: Integer;
  Named       : TArray<string>;
begin
  Total:= 0;
  Peers:= 0;
  Named:= nil;
  TMonitor.Enter(GUnindexedPeerOf);
  try
    for var P: TPair<string, Integer> in GScanPeerOf do
      if P.Value > 0 then
      begin
        Inc(Total, P.Value);
        Inc(Peers);
        if Length(Named) < NAMED_MAX then Named:= Named + [ChangeFileExt(ExtractFileName(P.Key), '')];
      end;
    for var K: string in GScanPeerOf.Keys.ToArray do GScanPeerOf[K]:= 0;
  finally
    TMonitor.Exit(GUnindexedPeerOf);
  end;
  if Total = 0 then Exit;
  try
    Writeln(ErrOutput, Format('drag-lint: note: cross-project: %d check(s) on units that %d other project(s) with no index list ' +
      '(found beside this project, e.g. %s) were withheld as undecidable -- unused-global / unused-public findings on those units ' +
      'are not reported. Index those projects (or name them in the manifest) to have them judged.', [Total, Peers, string.Join(', ', Named)]));
  except  // dl:ok try-except-swallowed@2bb3 -- an info line that cannot be written must not fail the lint run
    on E: Exception do Exit;
  end;
end;

{ ACopyDir: the folder of a --db copy, where the peers' copies lie beside it ('' = the peers' own indexes). }
procedure AddGroupPeers(const AGroupProj, AOwnBase, APrimary, ACopyDir: string;
  const ANameToDb: TDictionary<string, string>);
var
  Text: string;
begin
  try
    Text:= TSourceFile.ReadAllText(AGroupProj);
  except  // dl:ok try-except-swallowed@2bb3 -- an unreadable .groupproj names no peer; the run judges as before
    on E: Exception do Exit;
  end;
  for var M: TMatch in TRegEx.Matches(Text, '<Projects\s+Include="([^"]+)"', [roIgnoreCase]) do
  begin
    var Peer: string:= ExpandFileName(TPath.Combine(ExtractFilePath(AGroupProj), M.Groups[1].Value));
    if not SameText(ExtractFileExt(Peer), '.dproj') then Continue;
    var Base: string:= ChangeFileExt(ExtractFileName(Peer), '');
    if SameText(Base, AOwnBase) then Continue;
    if ACopyDir <> '' then
    begin
      AddPeer(ANameToDb, Base, HeaderNamedCopy(APrimary, Base));
      Continue;
    end;
    var Db: string:= TPath.Combine(TPath.Combine(ExtractFilePath(Peer), DRAG_DIR), Base + '.sqlite');
    if SameText(Db, APrimary) then Continue;
    if not TFile.Exists(Db) then
    begin
      NoteUnindexedPeer(Peer);  { 1.52 BK-TAILS-ENG: no index to ask -- its units are undecidable }
      Continue;
    end;
    AddPeer(ANameToDb, Base, Db);
  end;
end;

{ The .groupproj files directly in ADir; empty when the folder cannot be listed. }
function GroupProjsIn(const ADir: string): TArray<string>;
begin
  try
    Result:= TDirectory.GetFiles(ADir, '*.groupproj');
    TArray.Sort<string>(Result); { the file system promises no order, and the first peer of a name wins }
  except  { a folder that cannot be listed names no peer }
    on E: Exception do Result:= nil;
  end;
end;

function WorktreeMirror(const APrimaryDb: string; const ARegistered: TArray<string>;
  out ARegRoot, ACopyRoot: string): Boolean;
var
  Primary, Reg, A, B: string;
  N, Best: Integer;
  Ambiguous: Boolean;
begin
  ARegRoot := '';
  ACopyRoot:= '';
  Result   := False;
  if APrimaryDb = '' then Exit;
  Primary:= ExpandFileName(APrimaryDb);
  if not SameText(ExtractFileName(ExtractFileDir(Primary)), DRAG_DIR) then Exit;
  Best:= 0;
  Ambiguous:= False;
  for var R: string in ARegistered do
  begin
    if R = '' then Continue;
    Reg:= ExpandFileName(R);
    if SameText(Reg, Primary) or not SameText(ExtractFileName(Reg), ExtractFileName(Primary)) then Continue;
    { strip the common tail, component by component, up to the first that differs }
    A:= Primary;
    B:= Reg;
    N:= 0;
    while (ExtractFileName(A) <> '') and SameText(ExtractFileName(A), ExtractFileName(B)) do
    begin
      A:= ExtractFileDir(A);
      B:= ExtractFileDir(B);
      Inc(N);
    end;
    if N > Best then
    begin
      Best:= N;
      ARegRoot := B;
      ACopyRoot:= A;
      Ambiguous:= False;
    end
    else if N = Best then Ambiguous:= True;
  end;
  Result:= (Best >= WORKTREE_MIRROR_MIN_TAIL) and not Ambiguous and (ARegRoot <> '') and
           (ACopyRoot <> '') and not SameText(ARegRoot, ACopyRoot);
  if not Result then
  begin
    ARegRoot := '';
    ACopyRoot:= '';
  end;
end;

function WorktreeMirrorPath(const ADb, ARegRoot, ACopyRoot: string): string;
var
  Prefix, Db: string;
begin
  Result:= '';
  if (ADb = '') or (ARegRoot = '') or (ACopyRoot = '') then Exit;
  Db    := ExpandFileName(ADb);
  Prefix:= IncludeTrailingPathDelimiter(ARegRoot);
  if StartsText(Prefix, Db) then
    Result:= IncludeTrailingPathDelimiter(ACopyRoot) + Copy(Db, Length(Prefix) + 1, MaxInt);
end;

procedure AddDiscoveredPeers(const APrimaryDb, AProjectPath, AIndexedProject: string; AIsCopy: Boolean;
  const ANameToDb: TDictionary<string, string>);
var
  Primary, DbDir, Dir, OwnBase: string;
  InDRag: Boolean;
begin
  TMonitor.Enter(GUnindexedPeerOf);  { 1.52 BK-TAILS-ENG: this run's unindexed peers only }
  try
    GUnindexedPeerOf.Clear;
    GScannedRoots.Clear;
    GScanPeerOf.Clear;
    { 1.68 NOISE-2: the project ScanPeersFor scans around; '' (no scan) for a copy without --project }
    GScanOwnProject:= if AProjectPath <> '' then ExpandFileName(AProjectPath)
      else if (APrimaryDb <> '') and SameText(ExtractFileName(ExtractFileDir(ExpandFileName(APrimaryDb))), DRAG_DIR)
        then TPath.Combine(ExtractFileDir(ExtractFileDir(ExpandFileName(APrimaryDb))), ChangeFileExt(ExtractFileName(APrimaryDb), '.dproj'))
      else '';
  finally
    TMonitor.Exit(GUnindexedPeerOf);
  end;
  Primary:= if APrimaryDb = '' then '' else ExpandFileName(APrimaryDb);
  DbDir  := if Primary = '' then '' else ExcludeTrailingPathDelimiter(ExtractFilePath(Primary));
  InDRag := (DbDir <> '') and SameText(ExtractFileName(DbDir), DRAG_DIR);
  { 2.8 SIBLING28: a copy asks the copies of its group peers, found beside it; no other file of that folder counts }
  var CopyDir: string:= if AIsCopy and not InDRag then DbDir else '';
  var Project: string:= if (AProjectPath = '') and (CopyDir <> '') then AIndexedProject else AProjectPath;
  if Project <> '' then
  begin
    Dir    := ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(Project)));
    OwnBase:= ChangeFileExt(ExtractFileName(Project), '');
  end
  else if InDRag then
  begin
    Dir    := ExtractFileDir(DbDir);
    OwnBase:= ChangeFileExt(ExtractFileName(Primary), '');
  end
  else Exit;
  for var Level: Integer:= 0 to GROUPPROJ_PARENT_LEVELS do
  begin
    if (Dir = '') or not TDirectory.Exists(Dir) then Break;
    for var G: string in GroupProjsIn(Dir) do
      AddGroupPeers(G, OwnBase, Primary, CopyDir, ANameToDb);
    var Up: string:= ExtractFileDir(Dir);
    if SameText(Up, Dir) then Break;
    Dir:= Up;
  end;
end;

const
  META_INDEXED_AT = 'indexed_at_unix';
  META_PROJECT_TAG = 'project_tag';

{ INBOX-orm3-server-153 item 2: one stderr line per listing project that could not be asked. Without it a
  stale sibling (every shared unit rewritten by `document --apply`, only this project reindexed) emptied
  unused-global / unused-public-symbol and read as "fixed". }
procedure AnnounceBlocked(const AName: string; ACount: Integer);
begin
  try
    Writeln(ErrOutput, Format('drag-lint: note: cross-project: %d check(s) on units shared with %s were withheld as undecidable -- ' +
      'the index of %s is missing or not fresh, so unused-global / unused-public findings on those units are not reported. ' +
      'Reindex %s, then lint again.', [ACount, AName, AName, AName]));
  except  // dl:ok try-except-swallowed@2bb3 -- an info line that cannot be written must not fail the lint run
    on E: Exception do Exit;
  end;
end;

constructor TSharedScope.Create(const AStore: ISymbolStore; const AResolve: TSiblingStoreResolver;
  const ALister: TSiblingProjectLister);
begin
  inherited Create;
  FStore  := AStore;
  FResolve:= AResolve;
  FLister := ALister;
  FListing:= TDictionary<string, TArray<string>>.Create;
  FWhyNot := TDictionary<string, string>.Create;
  FUsable := TDictionary<string, Boolean>.Create;
  FAddsNoFile := TDictionary<string, Boolean>.Create;
  FBlocked:= TDictionary<string, Integer>.Create;
  FWhyProj:= TDictionary<string, string>.Create;
end;

destructor TSharedScope.Destroy;
begin
  if IsConsole and (FBlocked <> nil) then
  begin
    var Names: TArray<string>:= FBlocked.Keys.ToArray;
    TArray.Sort<string>(Names);
    var Withheld: Integer;
    for var Name: string in Names do
      if FBlocked.TryGetValue(Name, Withheld) then AnnounceBlocked(Name, Withheld);
  end;
  if IsConsole then AnnounceScanWithheld;
  FWhyProj.Free;
  FBlocked.Free;
  FUsable.Free;
  FAddsNoFile.Free;
  FWhyNot.Free;
  FListing.Free;
  inherited Destroy;
end;

function TSharedScope.Open(const AName: string): ISymbolStore;
begin
  Result:= nil;
  if (not Assigned(FResolve)) or (Trim(AName) = '') then Exit;
  try
    Result:= FResolve(Trim(AName));
  except  { a sibling index that will not open is "could not check" (nil), never an aborted lint run }
    on E: Exception do Result:= nil;
  end;
end;

{ The run's own DB, reopened through the manifest. Cheap meta first; a match is confirmed by
  every own file path being present in the sibling (two DBs built in one second share a stamp). }
function TSharedScope.IsSelf(const ASibling: ISymbolStore): Boolean;
var
  Ids: TArray<Int64>;
begin
  Result:= False;
  if (ASibling = nil) or (FStore = nil) then Exit;
  if (ASibling.GetMetaValue(META_INDEXED_AT) <> FStore.GetMetaValue(META_INDEXED_AT)) or
     (ASibling.GetMetaValue(META_PROJECT_TAG) <> FStore.GetMetaValue(META_PROJECT_TAG)) then Exit;
  Ids:= FStore.GetAllFileIds;
  if Length(Ids) <> Length(ASibling.GetAllFileIds) then Exit;
  for var Fid in Ids do
    if ASibling.FindFileIdByPath(FStore.GetFilePath(Fid)) <= 0 then Exit;
  Result:= True;
end;

function TSharedScope.AddsNoFile(const AName: string; const ASibling: ISymbolStore): Boolean;
begin
  if FAddsNoFile.TryGetValue(LowerCase(AName), Result) then Exit;
  Result:= True;
  for var Fid in ASibling.GetAllFileIds do
  begin
    var Path: string:= ASibling.GetFilePath(Fid);
    if (FStore.FindFileIdByPath(Path) <= 0) and TFile.Exists(Path) then
    begin
      Result:= False;
      Break;
    end;
  end;
  FAddsNoFile.Add(LowerCase(AName), Result);
end;

function TSharedScope.IsUsable(const AName: string; const ASibling: ISymbolStore): Boolean;
begin
  if FUsable.TryGetValue(LowerCase(AName), Result) then Exit;
  Result:= ProbeIndexFreshness(ASibling, 1).Verdict = fvFresh;
  FUsable.Add(LowerCase(AName), Result);
end;

procedure TSharedScope.ResolvePath(const APath: string);
var
  Names: TList<string>;
  Seen : TDictionary<string, Boolean>;
  Why  : string;
  WhyOf: string;
  St   : ISymbolStore;
begin
  if GJudgeAlone then
  begin
    FListing.AddOrSetValue(LowerCase(APath), nil);
    FWhyNot .AddOrSetValue(LowerCase(APath), '');
    FWhyProj.AddOrSetValue(LowerCase(APath), '');
    Exit;
  end;
  Names:= TList<string>.Create;
  Seen := TDictionary<string, Boolean>.Create;
  try
    Why:= '';
    WhyOf:= '';
    var OwnTag: string:= if Assigned(FStore) then Trim(FStore.GetMetaValue(META_PROJECT_TAG)) else '';
    { 1. the header: a declared relationship, so an index that cannot answer blocks the verdict }
    for var N in TSharedUnit.ProjectsOf(APath) do
    begin
      if (Trim(N) = '') or Seen.ContainsKey(LowerCase(Trim(N))) then Continue;
      Seen.Add(LowerCase(Trim(N)), True);
      if SameText(Trim(N), OwnTag) then Continue;  { 2.8 SIBLING28: the run's own project; a copy has no index of that name to open }
      St:= Open(N);
      if St = nil then
      begin
        if Why = '' then
        begin
          Why  := Format('the index of %s (named on its dl:shared header) could not be opened', [Trim(N)]);
          WhyOf:= Trim(N);
        end;
        Continue;
      end;
      if IsSelf(St) then Continue;
      Names.Add(Trim(N));
    end;
    { 2. the manifest: a section lists the unit when its index holds the file }
    if Assigned(FLister) and not FNamesOk then
    begin
      FNamesOk:= True;
      try
        FNames:= FLister();
        TArray.Sort<string>(FNames); { keys of a dictionary: which project is asked first must not depend on their order }
      except
        on E: Exception do FNames:= nil;
      end;
    end;
    for var N in FNames do
    begin
      if (Trim(N) = '') or Seen.ContainsKey(LowerCase(Trim(N))) then Continue;
      Seen.Add(LowerCase(Trim(N)), True);
      St:= Open(N);
      if (St = nil) or (St.FindFileIdByPath(APath) <= 0) or IsSelf(St) then Continue;
      { 1.52 BK-XPROJ: another DB of THIS project (an older copy beside a --db copy, the same
        folder indexed twice) is not a sibling project -- its stale answer must not withhold. }
      { 2.5 SHAREDTAG25: only a SET tag names a project. A folder / multi-root section index records a BLANK tag, and two blank
        tags are no evidence of one project -- the same DB twice is already dropped by IsSelf, and an older index of the same
        folder (INT25-B) by AddsNoFile: it holds no file this index lacks. }
      if Assigned(FStore) and (Trim(FStore.GetMetaValue(META_PROJECT_TAG)) <> '') and
         SameText(Trim(St.GetMetaValue(META_PROJECT_TAG)), Trim(FStore.GetMetaValue(META_PROJECT_TAG))) then Continue;
      if Assigned(FStore) and (Trim(FStore.GetMetaValue(META_PROJECT_TAG)) = '') and (Trim(St.GetMetaValue(META_PROJECT_TAG)) = '') and
         AddsNoFile(Trim(N), St) then Continue;
      Names.Add(Trim(N));
    end;
    { 3. 1.52 BK-TAILS-ENG: a .groupproj peer that lists the unit but has no index cannot be asked -- as
      undecidable as a header-named project whose index is missing (AddDiscoveredPeers records them). }
    if Why = '' then
    begin
      ScanPeersFor(APath);  { 1.68 NOISE-2: projects no manifest / group / header names }
      var ViaSearchPath: Boolean;
      var Peer: string:= UnindexedPeerListing(APath, ViaSearchPath);
      if Peer <> '' then
      begin
        WhyOf:= ChangeFileExt(ExtractFileName(Peer), '');
        Why:= Format('project %s %s but has no index (%s)', [ChangeFileExt(ExtractFileName(Peer), ''),
          (if ViaSearchPath then 'may compile the unit through its search path' else 'lists the unit'), Peer]);
        if not NoteScanWithheld(Peer) then AnnounceUnindexedPeer(Peer);
      end;
    end;
    FListing.AddOrSetValue(LowerCase(APath), Names.ToArray);
    FWhyNot.AddOrSetValue(LowerCase(APath), Why);
    FWhyProj.AddOrSetValue(LowerCase(APath), WhyOf);
  finally
    Seen.Free;
    Names.Free;
  end;
end;

function TSharedScope.Judge(const AUnitPath: string; const AUsed: TSiblingUse; out AProjects: string): TSharedVerdict;
var
  Listing: TArray<string>;
  Why    : string;
  St     : ISymbolStore;
begin
  AProjects:= '';
  FBlocker := '';
  if AUnitPath = '' then Exit(svNotShared);
  if not FListing.ContainsKey(LowerCase(AUnitPath)) then ResolvePath(AUnitPath);
  Listing:= FListing[LowerCase(AUnitPath)];
  Why:= FWhyNot[LowerCase(AUnitPath)];  // dl:ok dictionary-get-without-check@14e0 -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  if Why <> '' then
  begin
    AProjects:= Why;
    if not FWhyProj.TryGetValue(LowerCase(AUnitPath), FBlocker) then FBlocker:= '';
    Exit(svUndecided);
  end;
  if Length(Listing) = 0 then Exit(svNotShared);
  AProjects:= string.Join(', ', Listing);
  for var N in Listing do
  begin
    St:= Open(N);
    if (St = nil) or not IsUsable(N, St) then
    begin
      var Withheld: Integer;
      if not FBlocked.TryGetValue(N, Withheld) then Withheld:= 0;
      FBlocked.AddOrSetValue(N, Withheld + 1);
      AProjects:= Format('the index of %s is missing or not fresh', [N]);
      FBlocker := N;
      Exit(svUndecided);
    end;
    var UsedThere: Boolean:= AUsed(St);
    NoteAsked(N, UsedThere);
    if UsedThere then Exit(svUsedElsewhere);
  end;
  Result:= svUnusedEverywhere;
end;

const
  { names per FindRefsNamingInFiles call: each call is a full refs scan, so few large calls; 20000 names stay far
    below SQLite's 1 MB SQL-length limit }
  SIBLING_REF_NAME_CHUNK = 20000;

function TSiblingRefsByName.Load(const AStore: ISymbolStore): TDictionary<string, TArray<TReference>>;
var
  Ids  : TArray<Int64>;
  Chunk: TArray<string>;
  InSet: TDictionary<string, Boolean>;
  I    : Integer;
  K1, K2: string;
  Acc  : TObjectDictionary<string, TList<TReference>>;
  L    : TList<TReference>;

  procedure AddRow(const AKey: string; const ARef: TReference);
  begin
    if not Acc.TryGetValue(AKey, L) then
    begin
      L:= TList<TReference>.Create;
      Acc.Add(AKey, L);
    end;
    L.Add(ARef);
  end;

begin
  if FByStore.TryGetValue(Pointer(AStore), Result) then Exit;
  Result:= TDictionary<string, TArray<TReference>>.Create;
  FByStore.Add(Pointer(AStore), Result);
  Ids:= AStore.GetAllFileIds;
  Acc:= TObjectDictionary<string, TList<TReference>>.Create([doOwnsValues]);
  InSet:= TDictionary<string, Boolean>.Create;
  try
    I:= 0;
    while I <= High(FNames) do
    begin
      Chunk:= Copy(FNames, I, SIBLING_REF_NAME_CHUNK);
      Inc(I, SIBLING_REF_NAME_CHUNK);
      InSet.Clear;
      for var N: string in Chunk do InSet.AddOrSetValue(N, True);
      { rows come back ordered by file, line, column, so each name's list keeps that order }
      for var R in AStore.FindRefsNamingInFiles(Ids, Chunk) do
      begin
        K1:= LowerCase(R.NameText);
        K2:= if R.ReceiverText <> '' then ReceiverKey(R.ReceiverText) else '';
        if InSet.ContainsKey(K1) then AddRow(K1, R);
        if (K2 <> '') and (K2 <> K1) and InSet.ContainsKey(K2) then AddRow(K2, R);
      end;
    end;
    for var P in Acc do Result.Add(P.Key, P.Value.ToArray);
  finally
    InSet.Free;
    Acc.Free;
  end;
end;

constructor TSiblingRefsByName.Create(const ALowerNames: TArray<string>);
begin
  inherited Create;
  { each name once: a name in two chunks would file its refs twice }
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var N: string in ALowerNames do Seen.AddOrSetValue(N, True);
    FNames:= Seen.Keys.ToArray;
  finally
    Seen.Free;
  end;
  FByStore:= TObjectDictionary<Pointer, TDictionary<string, TArray<TReference>>>.Create([doOwnsValues]);
  FLines  := TObjectDictionary<Pointer, TDictionary<Int64, TArray<string>>>.Create([doOwnsValues]);
end;

destructor TSiblingRefsByName.Destroy;
begin
  FLines.Free;
  FByStore.Free;
  inherited Destroy;
end;

{ SQLite: lower(trim(CASE WHEN instr(r, '<') > 0 THEN substr(r, 1, instr(r, '<') - 1) ELSE r END,
  ' ' || char(9) || char(10) || char(13))) -- the same four characters, ASCII lower-casing. }
class function TSiblingRefsByName.ReceiverKey(const AReceiver: string): string;
var
  P, A, B: Integer;
begin
  Result:= AReceiver;
  P:= Pos('<', Result);
  if P > 0 then Result:= Copy(Result, 1, P - 1);
  A:= 1;
  B:= Length(Result);
  while (A <= B) and CharInSet(Result[A], [' ', #9, #10, #13]) do Inc(A);
  while (B >= A) and CharInSet(Result[B], [' ', #9, #10, #13]) do Dec(B);
  Result:= LowerCase(Copy(Result, A, B - A + 1));
end;

function TSiblingRefsByName.RefsNaming(const ASibling: ISymbolStore; const ALow: string): TArray<TReference>;
begin
  if not Load(ASibling).TryGetValue(ALow, Result) then Result:= nil;
end;

function TSiblingRefsByName.LinesOf(const ASibling: ISymbolStore; AFileId: Int64): TArray<string>;
var
  ByFile: TDictionary<Int64, TArray<string>>;
begin
  if not FLines.TryGetValue(Pointer(ASibling), ByFile) then
  begin
    ByFile:= TDictionary<Int64, TArray<string>>.Create;
    FLines.Add(Pointer(ASibling), ByFile);
  end;
  if ByFile.TryGetValue(AFileId, Result) then Exit;
  try
    Result:= TSourceFile.ReadAllLines(ASibling.GetFilePath(AFileId));
  except
    on Exception do Result:= nil;  { unreadable: no evidence from this file }
  end;
  ByFile.Add(AFileId, Result);
end;

initialization
  GUndecided:= TDictionary<string, TUndecidedSite>.Create;
  GOtherIndex:= TDictionary<string, TOtherIndex>.Create;
  GUnindexedPeerOf:= TDictionary<string, string>.Create;
  GPeerAnnounced:= TDictionary<string, Boolean>.Create;
  GScannedRoots:= TDictionary<string, Boolean>.Create;
  GScanPeerOf:= TDictionary<string, Integer>.Create;

finalization
  GScanPeerOf.Free;
  GScannedRoots.Free;
  GPeerAnnounced.Free;
  GUnindexedPeerOf.Free;
  GOtherIndex.Free;
  GUndecided.Free;

end.