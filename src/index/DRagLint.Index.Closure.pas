unit DRagLint.Index.Closure;

// Compile-closure resolver: given a .dpr/.dproj, returns the set of
// project-local source files that would actually be compiled -- the member
// units, every unit they pull in transitively via `uses` that resolves to a
// project-local file (NOT under a Delphi Library/Browsing path), plus any
// {$I}/{$INCLUDE} include files encountered along the way.
//
// Loose files sitting in the project folders that nothing references are
// NOT included in the closure.  If an `exclude` glob matches a file that IS
// reached via `uses`, the file is still included in Files but a Warning is
// emitted naming the using unit.
//
// Parsing limitation: `uses` extraction is a pragmatic text scan (regex,
// word-boundary, skip inside block comments/string literals as best-effort).
// It handles dotted unit names (System.SysUtils) but treats them as unresolved
// when no matching file is found on the search path.  Conditional compilation
// ({$IFDEF}) is NOT evaluated -- all branches are scanned, so units mentioned
// in the inactive branch may be enqueued but will simply not resolve to a
// project-local file and will be skipped.

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , DRagLint.Preprocess.Types
  ;

type
  /// <summary>One unit that a program or package lists.</summary>
  TListedUnit = record
    /// <summary>The name; for an alias of the .cfg / .dof the unit that is meant.</summary>
    UnitName: string;
    /// <summary>The file of "in", relative to the program; '' without "in".</summary>
    InFile: string;
    /// <summary>Fills both fields.</summary>
    /// <param name="pUnitName">The name.</param>
    /// <param name="pInFile">The file, or ''.</param>
    constructor Create(const pUnitName, pInFile: string);
  end;

  /// <summary>Holds the result of a compile-closure walk.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Index.Closure.pas) ?, [drag-lint]declaration (DRagLint.Index.ListedUnits.pas) ?, [drag-lint]declaration (DRagLint.Project.TargetStudio.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestClosure (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentProject (DRagLint.Doc.Batch.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.ListedUnits.MissingListedUnits (DRagLint.Index.ListedUnits.pas) ?, [drag-lint]DRagLint.Index.Reconcile.TProjectReconciler.Analyze (DRagLint.Index.Reconcile.pas) ?, [drag-lint]DRagLint.Project.TargetStudio.ResolveTargetClosure (DRagLint.Project.TargetStudio.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Index.Closure, [drag-lint]DRagLint.Index.ListedUnits, [drag-lint]DRagLint.Index.Reconcile, [drag-lint]DRagLint.Project.TargetStudio</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClosureResult = record
    /// <summary>What the .cfg and .dof of a program without a .dproj say, as lines for a reader (2.12); nil for a .dproj.</summary>
    OptionNotes: TArray<string>;
    /// <summary>The units the program lists and no file was found for (2.12), Delphi's own among them: DRagLint.Index.ListedUnits judges.</summary>
    Unresolved: TArray<TListedUnit>;
    /// <summary>Absolute .pas/.inc paths in the project-local closure, deduped.</summary>
    Files: TArray<string>;
    /// <summary>Human-readable warnings, e.g. excluded-but-in-closure messages.</summary>
    Warnings: TArray<string>;
    /// <summary>The unit name that pulled each Files[i] into the closure.
    /// Parallel to Files: UsedBy[i] is the using-unit for Files[i].
    /// '&lt;project&gt;' for entries seeded directly from the .dpr/.dproj member list.
    /// Existing callers need not change -- they simply ignore this field.</summary>
    UsedBy: TArray<string>;
    /// <summary>Lane INC: the absolute search path the walk resolved units and
    /// includes against (the project folder first, then the .dproj's
    /// DCC_UnitSearchPath), so an indexer can resolve {$I} names the same way.</summary>
    SearchPaths: TArray<string>;
  end;

  /// <summary>INCR18: one include directive a unit's closure scan tried to
  /// resolve, with the stamp of the file that answered.</summary>
  /// <remarks>
  /// Name / BaseDir / Path are TPPIncludeProbe's (Path '' = no file
  /// answered). Size is the byte size and MTime the last-write FILETIME (100 ns
  /// ticks, UTC) of Path at scan time; both 0 for an unresolved directive.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.Closure.pas) ?, DRagLint.CLI.IndexRun.ClosureCacheRowsOf (DRagLint.CLI.IndexRun.pas) ?, DRagLint.Index.Closure.TClosureResolver.DepStillValid (DRagLint.Index.Closure.pas) ?, DRagLint.Index.Closure.TClosureResolver.ScanStillValid (DRagLint.Index.Closure.pas) ?, DRagLint.Index.Closure.TClosureResolver.StampDeps (DRagLint.Index.Closure.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Index.Closure</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClosureDep = record
    Name   : string;
    BaseDir: string;
    Path   : string;
    Size   : Int64 ;
    MTime  : Int64 ;
  end;

  /// <summary>INCR18: what the closure walk reads out of one unit -- the units
  /// its active uses clauses name and the project-local include files it pulls
  /// in -- together with everything that answer was derived from.</summary>
  /// <remarks>
  /// Path / Size / MTime stamp the unit itself (MTime as in TClosureDep). Deps
  /// lists EVERY include directive the scan tried to resolve, transitively and
  /// in scan order, library includes and unresolved ones too: the scan result
  /// is a function of the unit's bytes, the walk's fingerprint
  /// (TClosureResolver.ScanFingerprint), how each Deps name resolves and the
  /// bytes of each file that answered. Cacheable is False when the scan
  /// depended on anything else (it asked the used-unit source, the preprocess
  /// fell back, a file was modified while the walk ran): such a scan is never
  /// reused and a caller drops the row it stored for Path.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ClosureCacheRowsOf (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.ClosureScansOf (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.Create (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.FreshScans (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas), [drag-lint]DRagLint.Index.Closure.TClosureResolver.ScanStillValid (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.SeedScanCache (DRagLint.Index.Closure.pas) ?, [drag-lint]DRagLint.Index.Closure.TClosureResolver.StampDeps (DRagLint.Index.Closure.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.Index.Closure</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClosureScan = record
    Path     : string             ;
    Size     : Int64              ;
    MTime    : Int64              ;
    UsesList : TArray<string>     ;
    Includes : TArray<string>     ;
    Deps     : TArray<TClosureDep>;
    Cacheable: Boolean            ;
  end;

  /// <summary>Resolves the compile closure of a Delphi .dpr or .dproj project.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Project.TargetStudio.pas) ?, [drag-lint]DRagLint.CLI.FontReport.ProjectFiles (DRagLint.CLI.FontReport.pas), [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ProjectSectionFiles (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoSelfTestClosure (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.PlannerSearchPath (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Doc.Batch.TDocBatch.DocumentProject (DRagLint.Doc.Batch.pas), [drag-lint]DRagLint.Index.Reconcile.TProjectReconciler.Analyze (DRagLint.Index.Reconcile.pas),
  /// [drag-lint]DRagLint.Lint.SharedScope.NoteUnindexedPeer (DRagLint.Lint.SharedScope.pas), [drag-lint]DRagLint.Project.TargetStudio.ResolveTargetClosure (DRagLint.Project.TargetStudio.pas) ?, [drag-lint]DRagLint.Refactor.MultiProjectRename.ClosureUnits (DRagLint.Refactor.MultiProjectRename.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.FontReport, [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Doc.Batch, [drag-lint]DRagLint.Index.Reconcile, [drag-lint]DRagLint.Lint.SharedScope, [drag-lint]DRagLint.Project.TargetStudio, [drag-lint]DRagLint.Refactor.MultiProjectRename</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClosureResolver = class
    strict private
      FLibraryRoots: TArray<string>;
      FLibraryTail : TArray<string>; // GH #13: searched after the project's own paths; see SetLibraryTail

      // PP-Task-10: per-config file discovery. When FPreprocessEnabled, source
      // content is run through the in-process directive preprocessor under
      // FProfile BEFORE its `uses` clause is scanned, so a unit `uses`d only
      // under an inactive branch is blanked to spaces and never discovered.
      // FPreprocessFellBack latches the one-shot fallback log (a per-file
      // preprocess exception falls back to the raw content for that file).
      FPreprocessEnabled : Boolean;
      FProfile           : TDefineProfile;
      FPreprocessFellBack: Boolean;
      FListingOnly       : Boolean;

      // INCR18 scan cache (see EnableScanCache). FScanCache: lowercased unit
      // path -> a scan that was cacheable; FScanFresh: every scan this instance
      // computed; FStampMemo / FIncludeMemo: one stat / one include resolution
      // per path per instance (an include shared by every unit is asked once).
      FScanCacheOn        : Boolean;
      FIgnoreIncludeStamps: Boolean;
      FScanVersionKey     : string;
      FScanFingerprint    : string;
      FScanCache          : TDictionary<string, TClosureScan>;
      FScanFresh          : TList<TClosureScan>;
      FStampMemo          : TDictionary<string, TPair<Int64, Int64>>;
      FIncludeMemo        : TDictionary<string, string>;
      FScanHits           : Integer;
      FScanUncacheable    : Integer;
      FScanStartTicks     : Int64;

      // The byte size and last-write FILETIME of AFile; False when it is not a file.
      /// <summary><!-- drag-lint:auto sum -->The byte size and last-write FILETIME of
      /// AFile; False when it is not a file.</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASize"><!-- drag-lint:auto type -->out Int64</param>
      /// <param name="AMTime"><!-- drag-lint:auto type -->out Int64</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: ASize &gt;= 0.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.DepStillValid (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.ScanStillValid (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.StampDeps (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: GetFileAttributesEx, Int64, PChar, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TPair.Create, System.SysUtils.LowerCase/1</para>
      /// <para>Reads: FStampMemo</para>
      /// <para>Mutates: ASize (out), AMTime (out)</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="System.Generics.Collections.TPair.Create"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FileStamp(const AFile: string; out ASize, AMTime: Int64): Boolean;
      // PPResolveInclude over ASearchPaths, once per (name, base folder).
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: PPResolveInclude(AName,
      /// ABaseDir, SCAN_NEAR_SEARCH, ASearchPaths).</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto -->PPResolveInclude over ASearchPaths, once per (name, base folder).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.DepStillValid (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Preprocess.PPResolveInclude, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
      /// <para>Reads: FIncludeMemo</para>
      /// <seealso cref="DRagLint.Preprocess.PPResolveInclude"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ResolveIncludeOnce(const AName, ABaseDir: string; const ASearchPaths: TArray<string>): string;
      // The fingerprint of a walk over ASearchPaths (see ScanFingerprint).
      /// <summary><!-- drag-lint:auto sum -->The fingerprint of a walk over ASearchPaths
      /// (see ScanFingerprint).</summary>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// THashSHA2.GetHashString(Parts.ToString).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.PrepareScanCache (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: Copy, System.Generics.Collections.TArray.Sort/1, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Join/2</para>
      /// <para>Reads: FProfile, FScanVersionKey, FPreprocessEnabled, FLibraryRoots</para>
      /// <seealso cref="System.Generics.Collections.TArray.Sort"/>
      /// <seealso cref="System.SysUtils.IntToStr"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function BuildScanFingerprint(const ASearchPaths: TArray<string>): string;
      // Sets FScanFingerprint; a changed one empties FScanCache and FIncludeMemo.
      /// <summary><!-- drag-lint:auto sum -->Sets FScanFingerprint; a changed one empties
      /// FScanCache and FIncludeMemo.</summary>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint, System.Generics.Collections.TDictionary.Clear</para>
      /// <para>Reads: FScanCacheOn, FScanFingerprint, FScanCache, FIncludeMemo   Writes: FScanFingerprint</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PrepareScanCache(const ASearchPaths: TArray<string>);
      // True when AScan's unit and every Deps entry still answer as recorded.
      /// <summary><!-- drag-lint:auto sum -->True when AScan's unit and every Deps entry
      /// still answer as recorded.</summary>
      /// <param name="AScan"><!-- drag-lint:auto type -->const TClosureScan</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: FileStamp(AScan.Path, Size,
      /// MTime) and (Size = AScan.Size) and (MTime = AScan.MTime); DepStillValid(D,
      /// ASearchPaths).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Index.Closure.TClosureResolver.DepStillValid, DRagLint.Index.Closure.TClosureResolver.FileStamp</para>
      /// <para>Reads: FIgnoreIncludeStamps</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.FileStamp"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ScanStillValid(const AScan: TClosureScan; const ASearchPaths: TArray<string>): Boolean;
      // True when ADep's name still resolves to the same file (or to none) and that file kept its stamp.
      /// <summary><!-- drag-lint:auto sum -->True when ADep's name still resolves to the
      /// same file (or to none) and that file kept its stamp.</summary>
      /// <param name="ADep"><!-- drag-lint:auto type -->const TClosureDep</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: FileStamp(ADep.Path, Size,
      /// MTime) and (Size = ADep.Size) and (MTime = ADep.MTime).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.ScanStillValid (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Index.Closure.TClosureResolver.FileStamp, DRagLint.Index.Closure.TClosureResolver.ResolveIncludeOnce, System.SysUtils.SameText/2</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.FileStamp"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.ResolveIncludeOnce"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DepStillValid(const ADep: TClosureDep; const ASearchPaths: TArray<string>): Boolean;
      // Fills AScan.Deps from AProbes; False when a probe cannot be recorded or
      // a file that answered is gone or was modified while the walk ran.
      /// <summary><!-- drag-lint:auto sum -->Fills AScan.Deps from AProbes; False when a
      /// probe cannot be recorded or a file that answered is gone or was modified while
      /// the walk ran.</summary>
      /// <param name="AProbes"><!-- drag-lint:auto type -->const TArray&lt;TPPIncludeProbe&gt;</param>
      /// <param name="AScan"><!-- drag-lint:auto type -->var TClosureScan</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: Default, DRagLint.Index.Closure.TClosureResolver.FileStamp, DRagLint.Index.Closure.TClosureResolver.StampIsRacy, System.SysUtils.TStringHelper.Contains/1</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.FileStamp"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.StampIsRacy"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StampDeps(const AProbes: TArray<TPPIncludeProbe>; var AScan: TClosureScan): Boolean;
      // True when AMTime is too close to (or after) the walk's start to trust.
      /// <summary><!-- drag-lint:auto sum -->True when AMTime is too close to (or after)
      /// the walk's start to trust.</summary>
      /// <param name="AMTime"><!-- drag-lint:auto type -->Int64</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: AMTime &gt;=
      /// FScanStartTicks - RACY_WINDOW_TICKS.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.StampDeps (DRagLint.Index.Closure.pas)</para>
      /// <para>Reads: FScanStartTicks</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StampIsRacy(AMTime: Int64): Boolean;

      // Run the directive preprocessor over AContent under FProfile when
      // FPreprocessEnabled, returning the resolved text (inactive-branch bytes
      // blanked to spaces, offsets 1:1). When disabled -- or on a per-file
      // preprocess exception (logged once) -- returns AContent unchanged so the
      // caller falls back to the old all-branch scan for that file.
      /// <summary><!-- drag-lint:auto sum -->Run the directive preprocessor over AContent
      /// under FProfile when FPreprocessEnabled, returning the resolved text
      /// (inactive-branch bytes blanked to spaces, offsets 1:1). When disabled -- or on a
      /// per-file preprocess exception (logged once) -- returns AContent unchanged so the
      /// caller falls back to the old all-branch scan for that file.</summary>
      /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFileLabel"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// TEncoding.UTF8.GetString(Resolved); AContent.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Index.Closure.TClosureResolver.LogFallbackOnce, DRagLint.Preprocess.Preprocess/2, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
      /// <para>Reads: FPreprocessEnabled, FProfile</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.LogFallbackOnce"/>
      /// <seealso cref="DRagLint.Preprocess.Preprocess"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function MaybePreprocess(const AContent, AFileLabel: string): string;

      // Writes the one-shot PREPROCESS FALLBACK line (FPreprocessFellBack latch).
      /// <summary><!-- drag-lint:auto sum -->Writes the one-shot PREPROCESS FALLBACK line
      /// (FPreprocessFellBack latch).</summary>
      /// <param name="AFileLabel"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AError"><!-- drag-lint:auto type -->const Exception</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.MaybePreprocess (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.TryPreprocessWithSites (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: System.SysUtils.Format/2, Writeln</para>
      /// <para>Reads: FPreprocessFellBack   Writes: FPreprocessFellBack</para>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LogFallbackOnce(const AFileLabel: string; const AError: Exception);

      // Lane INC: the include-aware preprocess. Runs 'defines-only' under
      // FProfile with AFilePath's folder as BaseDir and ASearchPaths, returning
      // the resolved text in AScanText (for the uses scan -- defines an include
      // sets now reach the host's later branches) and every ACTIVE include site,
      // nested ones too, in ASites. False when preprocessing is off or the
      // preprocess raised (logged once): the caller then does the old all-branch
      // raw scan for that file.
      /// <summary><!-- drag-lint:auto sum -->Lane INC: the include-aware preprocess. Runs
      /// 'defines-only' under FProfile with AFilePath's folder as BaseDir and
      /// ASearchPaths, returning the resolved text in AScanText (for the uses scan --
      /// defines an include sets now reach the host's later branches) and every ACTIVE
      /// include site, nested ones too, in ASites. False when preprocessing is off or the
      /// preprocess raised (logged once): the caller then does the old all-branch raw
      /// scan for that file.</summary>
      /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFilePath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <param name="AScanText"><!-- drag-lint:auto type -->out string</param>
      /// <param name="ASites"><!-- drag-lint:auto type -->out TArray&lt;TPPIncludeSite&gt;</param>
      /// <param name="AProbes"><!-- drag-lint:auto type -->out TArray&lt;TPPIncludeProbe&gt;</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Index.Closure.TClosureResolver.LogFallbackOnce, DRagLint.Preprocess.PreprocessReport, DRagLint.Preprocess.Types.TPPOptionsDefault, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
      /// <para>Reads: FPreprocessEnabled, FProfile</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Mutates: AScanText (out), ASites (out), AProbes (out)</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.LogFallbackOnce"/>
      /// <seealso cref="DRagLint.Preprocess.PreprocessReport"/>
      /// <seealso cref="DRagLint.Preprocess.Types.TPPOptionsDefault"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function TryPreprocessWithSites(const AContent, AFilePath: string;
        const ASearchPaths: TArray<string>; out AScanText: string;
        out ASites: TArray<TPPIncludeSite>; out AProbes: TArray<TPPIncludeProbe>): Boolean;

      // ---- unit-file resolution helpers ----------------------------------------

      // Return True if AFile is rooted under any library root (case-insensitive).
      /// <summary><!-- drag-lint:auto sum -->Return True if AFile is rooted under any
      /// library root (case-insensitive).</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.SeedListedRefs (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.StringReplace, System.SysUtils.TStringHelper.EndsWith/1, System.SysUtils.TStringHelper.StartsWith/1</para>
      /// <para>Reads: FLibraryRoots</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="System.SysUtils.StringReplace"/>
      /// <seealso cref="System.SysUtils.TStringHelper.EndsWith"/>
      /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function IsLibraryFile(const AFile: string): Boolean;

      // Search ASearchPaths for <AUnitName>.pas (case-insensitive first-file-wins).
      // Returns the full absolute path, or '' if not found.
      /// <summary><!-- drag-lint:auto sum -->Search ASearchPaths for
      /// &lt;AUnitName&gt;.pas (case-insensitive first-file-wins). Returns the full
      /// absolute path, or '' if not found.</summary>
      /// <param name="AUnitName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.FindTailFileOnce (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.FindUnitFileOnce (DRagLint.Index.Closure.pas)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FindUnitFile(const AUnitName: string; const ASearchPaths: TArray<string>): string; static;

      // Search ASearchPaths + the dir of AFromFile for AIncName (as-given, then
      // relative to each search path).  Returns absolute path or ''.
      /// <param name="AIncName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFromDir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ASearchPaths"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto -->Search ASearchPaths + the dir of AFromFile for AIncName (as-given,
      /// then relative to each search path). Returns absolute path or ''.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function FindIncFile(const AIncName, AFromDir: string; const ASearchPaths: TArray<string>): string; static;

      // ---- .dpr/.dproj parsing --------------------------------------------------

      // Parse the .dpr `uses` clause: fill AUnitNames (name) + AUnitFiles
      // (the `in 'path'` specifier when given, or '' when not).
      // Both lists are parallel (same index).
      /// <summary><!-- drag-lint:auto sum -->Parse the .dpr `uses` clause: fill
      /// AUnitNames (name) + AUnitFiles (the `in 'path'` specifier when given, or '' when
      /// not). Both lists are parallel (same index).</summary>
      /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AUnitNames"><!-- drag-lint:auto type -->TStringList</param>
      /// <param name="AUnitFiles"><!-- drag-lint:auto type -->TStringList</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: Copy, DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout, Pos, System.Classes.TStringList.Add, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Trim/0</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 97 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout"/>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure ParseDprUses(const AContent, ABaseDir: string; AUnitNames, AUnitFiles: TStringList); static;

      // Return the `<DCCReference Include="...">` file paths from a .dproj.
      /// <summary><!-- drag-lint:auto sum -->Return the `&lt;DCCReference
      /// Include="..."&gt;` file paths from a .dproj.</summary>
      /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFiles"><!-- drag-lint:auto type -->TStringList</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: System.Classes.TStringList.Add</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure ParseDprojRefs(const AContent, ABaseDir: string; AFiles: TStringList); static;

      // Read search paths from the .dproj's DCC_UnitSearchPath tags.
      /// <summary><!-- drag-lint:auto sum -->Read search paths from the .dproj's
      /// DCC_UnitSearchPath tags.</summary>
      /// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ABaseDir"><!-- drag-lint:auto type -->const string</param>
      /// <param name="APaths"><!-- drag-lint:auto type -->TStringList</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.ProjectSearchPaths (DRagLint.Index.Closure.pas), DRagLint.Index.Closure.TClosureResolver.Resolve (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: System.Classes.TStringList.Add, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.Trim/0</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure ParseDprojSearchPaths(const AContent, ABaseDir: string; APaths: TStringList);

      // ---- source text scanning ------------------------------------------------

      // Strip block comments { } and (* *) and string literals from AText so
      // that `uses`/`{$I}` scanning does not pick up identifiers inside them.
      // Does NOT strip // comments (they end at EOL, and our regex won't cross
      // lines for uses-identifiers anyway).
      /// <summary><!-- drag-lint:auto sum -->Strip block comments { } and (* *) and
      /// string literals from AText so that `uses`/`{$I}` scanning does not pick up
      /// identifiers inside them. Does NOT strip // comments (they end at EOL, and our
      /// regex won't cross lines for uses-identifiers anyway).</summary>
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
      /// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.ExtractUses (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Complexity: 22 (cyclomatic, outer body), 110 lines (full implementation)</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function StripCommentsAndStrings(const AText: string): string; static;

      // Scan AText for uses-clause identifiers (both interface and implementation
      // sections).  Returns a list of dotted unit names.
      /// <summary><!-- drag-lint:auto sum -->Scan AText for uses-clause identifiers (both
      /// interface and implementation sections). Returns a list of dotted unit names.</summary>
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: List.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas)</para>
      /// <para>Calls: Copy, DRagLint.Index.Closure.TClosureResolver.StripCommentsAndStrings, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.SameText/2</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.StripCommentsAndStrings"/>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="System.SysUtils.SameText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ExtractUses(const AText: string): TArray<string>;

      // Scan AText for {$I filename} / {$INCLUDE filename} directives.
      /// <summary><!-- drag-lint:auto sum -->Scan AText for {$I filename} / {$INCLUDE
      /// filename} directives.</summary>
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: List.ToArray.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Index.Closure.TClosureResolver.Resolve.ScanIncludes (DRagLint.Index.Closure.pas)</para>
      /// <para>Pure</para>
      /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringHelper.Trim/0</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.Generics.Collections.TList.Add"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ExtractIncludes(const AText: string): TArray<string>; static;

    public
      /// <summary>Create a resolver that treats files under ALibraryRoots as library
      /// (excluded from the closure).
      /// Pass TProjectResolver.ResolveLibraryPaths as ALibraryRoots.</summary>
      /// <param name="ALibraryRoots"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.FontReport.ProjectFiles (DRagLint.CLI.FontReport.pas), DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ProjectSectionFiles (DRagLint.CLI.IndexRun.pas) (+5 more)</para>
      /// <para>Calls: Default, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
      /// <para>constructor</para>
      /// <para>Writes: FLibraryRoots, FPreprocessEnabled, FProfile, FPreprocessFellBack, FScanCache, FScanFresh, FStampMemo, FIncludeMemo</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="System.Generics.Collections.TList.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const ALibraryRoots: TArray<string>);
      /// <summary>Frees the scan cache.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FIncludeMemo, FStampMemo, FScanFresh, FScanCache</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.ExtractIncludes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Lane INC2: the search path a project's walk resolves units and
      /// includes against, as Resolve builds it for a .dproj: the project folder first,
      /// then each existing DCC_UnitSearchPath directory (macros skipped).</summary>
      /// <param name="ADproj">The .dproj path.</param>
      /// <returns>Absolute directories; just the folder when the file cannot be read.</returns>
      /// <remarks>
      /// Never raises. lint-all uses it to rebuild an include's host context.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.LintRun.InstallLintIncludeContexts (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.PlannerSearchPath (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.SharedScope.NoteUnindexedPeer (DRagLint.Lint.SharedScope.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Index.Closure.TClosureResolver.ParseDprojSearchPaths, DRagLint.Project.LegacyOptions.ReadLegacyOptions, DRagLint.Project.LegacyOptions.TLegacyOptions.IncludePaths, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.SetCaseSensitive, System.Classes.TStrings.AddStrings/1, System.Classes.TStrings.ToStringArray</para>
      /// <para>Returns: Paths.ToStringArray</para>
      /// <para>Catches: Exception (empty)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.ParseDprojSearchPaths"/>
      /// <seealso cref="DRagLint.Project.LegacyOptions.ReadLegacyOptions"/>
      /// <seealso cref="DRagLint.Project.LegacyOptions.TLegacyOptions.IncludePaths"/>
      /// <seealso cref="System.Classes.TStringList.Add"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ProjectSearchPaths(const ADproj: string): TArray<string>;

      /// <summary>PP-Task-10: enable/disable per-config directive preprocessing of source
      /// content before its `uses` clause is scanned. When enabled, a unit
      /// `uses`d only under an inactive {$IFDEF} branch (per AProfile) is NOT
      /// discovered/pulled into the closure. When disabled (the default), the
      /// resolver keeps the prior all-branch scan + brace-stripping unchanged.</summary>
      /// <param name="AEnabled">True runs Preprocess before every uses-scan.</param>
      /// <param name="AProfile">The active define profile (platform built-ins
      /// and/or .dproj-derived DCC_Define). Used only when AEnabled.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.ProjectSectionFiles (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas) (+2 more)</para>
      /// <para>Writes: FPreprocessEnabled, FProfile, FPreprocessFellBack</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);

      /// <summary>Names the folders Resolve searches for a unit after the project's own
      /// search paths and after the using unit's own folder, as dcc reads a library
      /// path. Also searched for include files.</summary>
      /// <param name="ATail">The folders, in search order; nil for none (the default),
      /// which leaves Resolve exactly as it is without a tail.</param>
      /// <remarks>
      /// Stays set for later Resolve calls on this instance. A file under an
      /// ALibraryRoot stays out of the closure even when the tail finds it.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Project.TargetStudio.ResolveTargetClosure (DRagLint.Project.TargetStudio.pas)</para>
      /// <para>Writes: FLibraryTail</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetLibraryTail(const ATail: TArray<string>);

      /// <summary>INCR18: turns the per-unit scan cache on for later Resolve calls:
      /// a unit whose scan is known and still valid is not read and preprocessed
      /// again.</summary>
      /// <param name="AVersionKey">What the caller's engine build contributes to
      /// ScanFingerprint (product and extractor version): scans of another build
      /// are never reused.</param>
      /// <param name="AIgnoreIncludeStamps">TEST SEAM, False in production. True
      /// validates a scan by the unit's own stamp only -- the key that is
      /// unsound once a uses scan depends on include files -- so a guard can show
      /// the include stamps are what keeps the cache right.</param>
      /// <remarks>
      /// Off by default: every other caller keeps the uncached walk. The cache
      /// works only while a used-unit source is installed (PPUnitSource) and
      /// preprocessing is on; while a unit is scanned the installed source is
      /// wrapped to count what the scan asks it, so call this only from a
      /// single-threaded walk with no other preprocess run in flight.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
      /// <para>Calls: GetSystemTimeAsFileTime, Int64</para>
      /// <para>Writes: FScanCacheOn, FScanVersionKey, FIgnoreIncludeStamps, FScanStartTicks</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.ExtractIncludes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure EnableScanCache(const AVersionKey: string; AIgnoreIncludeStamps: Boolean);

      /// <summary>INCR18: hands back scans an earlier walk recorded.</summary>
      /// <param name="AFingerprint">The ScanFingerprint they were recorded under;
      /// when the next Resolve computes another one they are all dropped.</param>
      /// <param name="AScans">The scans; each is used only while its unit and
      /// every one of its Deps still answer as recorded.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
      /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.SysUtils.LowerCase/1</para>
      /// <para>Reads: FScanCache   Writes: FScanFingerprint</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SeedScanCache(const AFingerprint: string; const AScans: TArray<TClosureScan>);

      /// <summary>INCR18: the scans this instance had to compute (new, changed
      /// or uncacheable units), in walk order, over every Resolve so far.</summary>
      /// <returns>Empty while the scan cache is off. An entry with Cacheable =
      /// False must not be stored (drop any stored row of its Path).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
      /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
      /// <para>Returns: FScanFresh.ToArray</para>
      /// <para>Reads: FScanFresh</para>
      /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FreshScans: TArray<TClosureScan>;

      /// <summary>INCR18: what a scan depends on besides the unit and its include
      /// files, as the last Resolve saw it: the version key, whether the
      /// preprocessor runs and its define profile (defines, numeric defines,
      /// switches), the ordered search path the includes resolve on (the library
      /// tail included) and the library roots.</summary>
      /// <returns>A SHA-256 hex digest; '' before the first Resolve with the
      /// scan cache on.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
      /// <para>Returns: FScanFingerprint</para>
      /// <para>Reads: FScanFingerprint</para>
      /// <para>Effect-free (proven)</para>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.BuildScanFingerprint"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Create"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.DepStillValid"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.Destroy"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.EnableScanCache"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ScanFingerprint: string;

      /// <summary>INCR18: how many unit scans the cache answered, over every Resolve so far.</summary>
      property ScanHits: Integer read FScanHits;
      /// <summary>True: Resolve reads the project file and not its units, so Unresolved is complete and Files is not (2.12).</summary>
      property ListingOnly: Boolean read FListingOnly write FListingOnly;
      /// <summary>INCR18: how many computed scans could not be cached.</summary>
      property ScanUncacheable: Integer read FScanUncacheable;

      /// <summary>Resolve the compile closure of a .dpr or .dproj project.
      /// Returns the set of project-local .pas/.inc files that get compiled:
      /// the project member units + transitive project-local uses + {$I} files.
      /// Files under any ALibraryRoot are silently excluded and not recursed.
      /// A file that is reached via uses AND matches an AExclude glob pattern is
      /// still added to Files but also produces a Warning entry. A unit the project
      /// lists (the .dpr's in path first, as dcc reads it, then DCCReference;
      /// case-insensitive, first listing wins, a different second one is a Warning,
      /// so the .dpr file wins and the DCCReference file is left out) is never path-searched,
      /// so a same-named file elsewhere stays out; a listed file missing from disk
      /// binds nothing and the search still answers. Resolving a .dpr, DCCReference
      /// entries bind but do not seed. Files holds full paths, one spelling each.</summary>
      /// <param name="AProjectFile">Absolute or relative path to the .dpr or .dproj.</param>
      /// <param name="AExclude">Glob patterns for "stale" files (still included in
      /// closure but warned). Pass [] for no exclusion warnings.</param>
      /// <returns>TClosureResult with deduped Files list and Warnings.</returns>
      /// <exception cref="EFileNotFoundException"><!-- drag-lint:auto exc -->Project file not found: %s</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.FontReport.ProjectFiles (DRagLint.CLI.FontReport.pas), DRagLint.CLI.IndexRun.DoReconcileProject (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.BuildProjectFileScope (DRagLint.CLI.LintRun.pas), DRagLint.Doc.Batch.TDocBatch.DocumentProject (DRagLint.Doc.Batch.pas), DRagLint.Index.Reconcile.TProjectReconciler.Analyze (DRagLint.Index.Reconcile.pas) (+2 more)</para>
      /// <para>Calls: BindUnit, Default, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Core.Encoding.TSourceFile.TextOrSkip, DRagLint.Index.Closure.TClosureResolver.IsLibraryFile, DRagLint.Index.Closure.TClosureResolver.MaybePreprocess, DRagLint.Index.Closure.TClosureResolver.ParseDprojRefs, DRagLint.Index.Closure.TClosureResolver.ParseDprojSearchPaths, DRagLint.Index.Closure.TClosureResolver.ParseDprUses, DRagLint.Index.Closure.TClosureResolver.PrepareScanCache (+46 more)</para>
      /// <para>Complexity: 41 (cyclomatic, outer body), 470 lines (full implementation)</para>
      /// <para>Reads: FLibraryTail, FListingOnly</para>
      /// <para>Catches: ESourceUnreadable (re-raise); Exception (empty)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.TextOrSkip"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.IsLibraryFile"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.MaybePreprocess"/>
      /// <seealso cref="DRagLint.Index.Closure.TClosureResolver.ParseDprojRefs"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function Resolve(const AProjectFile: string; const AExclude: TArray<string>): TClosureResult;
  end;

implementation

uses
  Winapi.Windows              // INCR18: GetFileAttributesEx (size + write time in one call)
  , System.Hash               // INCR18: the scan fingerprint digest
  , DRagLint.Index.Glob
  , DRagLint.Preprocess       // PP-Task-10: Preprocess(bytes, profile)
  , DRagLint.Preprocess.Decls // INCR18: IPPUnitSource, PPUnitSource (the scan's lookup count)
  , DRagLint.Preprocess.Profile // DprojUnitScopes
  , DRagLint.Project.LegacyOptions // 2.12: the .cfg / .dof of a program without a .dproj
  , DRagLint.Preprocess.Expr  // INCR18: TPPValue, TPPNameKind (IPPUnitSource's signature)
  , DRagLint.Core.Encoding    // PP-Task-10: EnsureUtf8Bytes
  { StripPasCommentsKeepLayout -- ONE implementation, shared with
    ParseUsesFromContent, so the .dpr and .pas uses-clause readers cannot drift.
    Despite its unit name this is a pure leaf: its interface pulls in nothing but
    System.*, so there is no dependency cycle and no lint machinery is dragged
    into the indexer. (The name is now wrong for its role; renaming it means
    touching the .dpr and .dproj of four projects, so it is left alone
    deliberately rather than overlooked.) }
  , DRagLint.Lint.ProjectChecks.Parse
  ;

constructor TListedUnit.Create(const pUnitName, pInFile: string);
begin
  UnitName:= pUnitName;
  InFile  := pInFile;
end;

{ ---- TClosureResolver ------------------------------------------------------- }

constructor TClosureResolver.Create(const ALibraryRoots: TArray<string>);
begin
  inherited Create;
  FLibraryRoots:= ALibraryRoots;
  // PP-Task-10: safe default -- a bare TClosureResolver keeps the pre-Task-10
  // all-branch scan; the CLI opts in via SetPreprocess.
  FPreprocessEnabled := False;
  FProfile           := Default(TDefineProfile);
  FPreprocessFellBack:= False;
  FScanCache  := TDictionary<string, TClosureScan>.Create;
  FScanFresh  := TList<TClosureScan>.Create;
  FStampMemo  := TDictionary<string, TPair<Int64, Int64>>.Create;
  FIncludeMemo:= TDictionary<string, string>.Create;
end;

destructor TClosureResolver.Destroy;
begin
  FIncludeMemo.Free;
  FStampMemo.Free;
  FScanFresh.Free;
  FScanCache.Free;
  inherited Destroy;
end;

const
  // INCR18: bump when the meaning of a stored scan changes without a version change.
  SCAN_CACHE_FORMAT = 'cc2';
  // The field and list separators a stored scan is joined with (see the CLI's
  // row conversion); an include name holding one cannot be recorded.
  SCAN_FIELD_SEP = '|';
  SCAN_LINE_SEP  = #10;
  SCAN_CR        = #13;
  // A file modified this close to the walk's start (or later) may change again
  // without its stamp moving -- FILETIME ticks of 100 ns; two seconds covers the
  // coarsest file system clock (FAT).
  RACY_WINDOW_TICKS = 2 * 10_000_000;
  // The preprocessor's nearest-first include search, as TPPOptionsDefault sets it.
  SCAN_NEAR_SEARCH = True;
  HIGH_DWORD_SHIFT = 32;

type
  // Counts what a unit's scan asks the installed used-unit source; every
  // question is passed on unchanged.
  TCountingUnitSource = class(TInterfacedObject, IPPUnitSource)  // dl:ok interface-reference-cycle@b4c7 -- REVIEWED 2026-12-23 SELFLZ25: IFACECYCLE25: TCountingUnitSource and TRecordingUnitSource are decorators of IPPUnitSource built outside-in around one source (a chain), no ownership cycle
  private
    FInner: IPPUnitSource;
    FAsked: Integer;
  public
    constructor Create(const AInner: IPPUnitSource);
    function LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
    function HasLibraryEvidence: Boolean;
    property Asked: Integer read FAsked;
  end;

constructor TCountingUnitSource.Create(const AInner: IPPUnitSource);
begin
  inherited Create;
  FInner:= AInner;
end;

function TCountingUnitSource.LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
begin
  AtomicIncrement(FAsked);
  Result:= FInner.LookupInUnit(AUnit, AName, AValue);
end;

function TCountingUnitSource.HasLibraryEvidence: Boolean;
begin
  AtomicIncrement(FAsked);
  Result:= FInner.HasLibraryEvidence;
end;

procedure TClosureResolver.EnableScanCache(const AVersionKey: string; AIgnoreIncludeStamps: Boolean);
var
  StartTime: TFileTime;
begin
  FScanCacheOn        := True;
  FScanVersionKey     := AVersionKey;
  FIgnoreIncludeStamps:= AIgnoreIncludeStamps;
  GetSystemTimeAsFileTime(StartTime);
  FScanStartTicks:= Int64(StartTime);
end;

procedure TClosureResolver.SeedScanCache(const AFingerprint: string; const AScans: TArray<TClosureScan>);
begin
  FScanCache.Clear;
  FScanFingerprint:= AFingerprint;
  for var S: TClosureScan in AScans do
    if S.Cacheable then FScanCache.AddOrSetValue(LowerCase(S.Path), S);
end;

function TClosureResolver.FreshScans: TArray<TClosureScan>;
begin
  Result:= FScanFresh.ToArray;
end;

function TClosureResolver.ScanFingerprint: string;
begin
  Result:= FScanFingerprint;
end;

function TClosureResolver.FileStamp(const AFile: string; out ASize, AMTime: Int64): Boolean;
var
  Key  : string;
  Memo : TPair<Int64, Int64>;
  Data : TWin32FileAttributeData;
begin
  Key:= LowerCase(AFile);
  if not FStampMemo.TryGetValue(Key, Memo) then
  begin
    // Size -1 = not a file (absent, a folder, unreadable attributes).
    Memo:= TPair<Int64, Int64>.Create(-1, 0);
    if GetFileAttributesEx(PChar(AFile), GetFileExInfoStandard, @Data)
      and (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0) then
      Memo:= TPair<Int64, Int64>.Create(
        (Int64(Data.nFileSizeHigh) shl HIGH_DWORD_SHIFT) or Data.nFileSizeLow, Int64(Data.ftLastWriteTime));
    FStampMemo.Add(Key, Memo);
  end;
  ASize := Memo.Key;
  AMTime:= Memo.Value;
  Result:= ASize >= 0;
end;

function TClosureResolver.ResolveIncludeOnce(const AName, ABaseDir: string; const ASearchPaths: TArray<string>): string;
var
  Key: string;
begin
  Key:= LowerCase(ABaseDir) + SCAN_FIELD_SEP + AName;
  if not FIncludeMemo.TryGetValue(Key, Result) then
  begin
    Result:= PPResolveInclude(AName, ABaseDir, SCAN_NEAR_SEARCH, ASearchPaths);
    FIncludeMemo.Add(Key, Result);
  end;
end;

function TClosureResolver.BuildScanFingerprint(const ASearchPaths: TArray<string>): string;
var
  Defs : TArray<string>;
  Nums : TArray<string>;
  Parts: TStringBuilder;
begin
  Defs:= Copy(FProfile.Defines);
  TArray.Sort<string>(Defs);
  SetLength(Nums, Length(FProfile.NumericDefines));
  for var I: Integer:= 0 to High(FProfile.NumericDefines) do
    Nums[I]:= FProfile.NumericDefines[I].Key + '=' + IntToStr(FProfile.NumericDefines[I].Value);
  TArray.Sort<string>(Nums);
  Parts:= TStringBuilder.Create;
  try
    Parts.Append(SCAN_CACHE_FORMAT).Append(SCAN_LINE_SEP).Append(FScanVersionKey).Append(SCAN_LINE_SEP);
    Parts.Append('pp=').Append(Ord(FPreprocessEnabled)).Append(SCAN_LINE_SEP);
    Parts.Append('d=').Append(string.Join(',', Defs)).Append(SCAN_LINE_SEP);
    Parts.Append('n=').Append(string.Join(',', Nums)).Append(SCAN_LINE_SEP);
    // Switches keep their order: a later pair for the same letter wins.
    for var Sw: TPair<string, Boolean> in FProfile.Switches do
      Parts.Append('s=').Append(Sw.Key).Append(Ord(Sw.Value)).Append(SCAN_LINE_SEP);
    // Search order decides which file an include name resolves to.
    for var Dir: string in ASearchPaths do
      Parts.Append('p=').Append(LowerCase(Dir)).Append(SCAN_LINE_SEP);
    for var Root: string in FLibraryRoots do
      Parts.Append('l=').Append(LowerCase(Root)).Append(SCAN_LINE_SEP);
    Result:= THashSHA2.GetHashString(Parts.ToString);
  finally
    Parts.Free;
  end;
end;

procedure TClosureResolver.PrepareScanCache(const ASearchPaths: TArray<string>);
var
  Fp: string;
begin
  if not FScanCacheOn then Exit;
  Fp:= BuildScanFingerprint(ASearchPaths);
  if Fp = FScanFingerprint then Exit;
  FScanCache.Clear;
  FIncludeMemo.Clear;
  FScanFingerprint:= Fp;
end;

function TClosureResolver.StampIsRacy(AMTime: Int64): Boolean;
begin
  Result:= AMTime >= FScanStartTicks - RACY_WINDOW_TICKS;
end;

function TClosureResolver.DepStillValid(const ADep: TClosureDep; const ASearchPaths: TArray<string>): Boolean;
var
  Size : Int64;
  MTime: Int64;
begin
  // A new file that now answers the name (or answers it first), or a file that
  // is gone, resolves differently; a changed file fails its stamp.
  if not SameText(ResolveIncludeOnce(ADep.Name, ADep.BaseDir, ASearchPaths), ADep.Path) then Exit(False);
  if ADep.Path = '' then Exit(True);
  Result:= FileStamp(ADep.Path, Size, MTime) and (Size = ADep.Size) and (MTime = ADep.MTime);
end;

function TClosureResolver.ScanStillValid(const AScan: TClosureScan; const ASearchPaths: TArray<string>): Boolean;
var
  Size : Int64;
  MTime: Int64;
begin
  Result:= FileStamp(AScan.Path, Size, MTime) and (Size = AScan.Size) and (MTime = AScan.MTime);
  // FIgnoreIncludeStamps is the test seam: the unsound unit-only key stops here.
  if (not Result) or FIgnoreIncludeStamps then Exit;
  for var D: TClosureDep in AScan.Deps do
  begin
    Result:= DepStillValid(D, ASearchPaths);
    if not Result then Exit;
  end;
end;

function TClosureResolver.StampDeps(const AProbes: TArray<TPPIncludeProbe>; var AScan: TClosureScan): Boolean;
var
  Dep: TClosureDep;
begin
  SetLength(AScan.Deps, Length(AProbes));
  for var I: Integer:= 0 to High(AProbes) do
  begin
    if AProbes[I].Name.Contains(SCAN_FIELD_SEP) or AProbes[I].Name.Contains(SCAN_LINE_SEP) or AProbes[I].Name.Contains(SCAN_CR) then
      Exit(False);
    Dep:= Default(TClosureDep);
    Dep.Name   := AProbes[I].Name;
    Dep.BaseDir:= AProbes[I].BaseDir;
    Dep.Path   := AProbes[I].Path;
    if Dep.Path <> '' then
    begin
      if not FileStamp(Dep.Path, Dep.Size, Dep.MTime) then Exit(False);
      if StampIsRacy(Dep.MTime) then Exit(False);
    end;
    AScan.Deps[I]:= Dep;
  end;
  Result:= True;
end;

procedure TClosureResolver.SetPreprocess(AEnabled: Boolean; const AProfile: TDefineProfile);
begin
  FPreprocessEnabled := AEnabled;
  FProfile           := AProfile;
  FPreprocessFellBack:= False;   // reset the one-shot fallback latch per configure
end;

procedure TClosureResolver.SetLibraryTail(const ATail: TArray<string>);
begin
  FLibraryTail:= ATail;
end;

procedure TClosureResolver.LogFallbackOnce(const AFileLabel: string; const AError: Exception);
begin
  if FPreprocessFellBack then Exit;
  FPreprocessFellBack:= True;
  Writeln(ErrOutput, Format(
    '  PREPROCESS FALLBACK (closure): %s -- %s: %s (scanning raw; further fallbacks silent)',
    [AFileLabel, AError.ClassName, AError.Message]));
end;

function TClosureResolver.MaybePreprocess(const AContent, AFileLabel: string): string;
// PP-Task-10: when preprocessing is enabled, resolve compiler-directive branches
// per FProfile BEFORE the caller scans `uses`, so inactive-branch unit names are
// blanked to spaces and never discovered. Offsets do not matter here (the caller
// needs unit NAMES, not spans), so we transcode string->UTF-8 bytes, preprocess,
// and decode back. A per-file preprocess exception falls back to the RAW content
// (logged once) so the closure never hard-fails on one bad file.
var
  Utf8    : TBytes;
  Resolved: TBytes;
begin
  if not FPreprocessEnabled then Exit(AContent);
  try
    Utf8:= EnsureUtf8Bytes(TEncoding.UTF8.GetBytes(AContent));
    Resolved:= Preprocess(Utf8, FProfile);
    Result:= TEncoding.UTF8.GetString(Resolved);
  except
    on E: Exception do
    begin
      LogFallbackOnce(AFileLabel, E);

      Result:= AContent;   // fall back to the raw all-branch scan for this file
    end;
  end;
end;

function TClosureResolver.TryPreprocessWithSites(const AContent, AFilePath: string;
  const ASearchPaths: TArray<string>; out AScanText: string;
  out ASites: TArray<TPPIncludeSite>; out AProbes: TArray<TPPIncludeProbe>): Boolean;
var
  Opts  : TPPOptions;
  Report: TPPReport;
begin
  AScanText:= AContent;
  ASites   := nil;
  AProbes  := nil;
  if not FPreprocessEnabled then Exit(False);
  try
    Opts:= TPPOptionsDefault;
    Opts.Profile    := FProfile;
    Opts.IncludeMode:= 'defines-only';
    Opts.BaseDir    := TPath.GetDirectoryName(AFilePath);
    Opts.SearchPaths:= ASearchPaths;
    Opts.NearSearch := SCAN_NEAR_SEARCH;
    // PreprocessReport = Preprocess(bytes, Opts, sites) plus the report: the
    // same bytes and sites, and every include directive the run tried (INCR18).
    AScanText:= TEncoding.UTF8.GetString(
      PreprocessReport(EnsureUtf8Bytes(TEncoding.UTF8.GetBytes(AContent)), Opts, Report));
    ASites := Report.Sites;
    AProbes:= Report.Probes;
    Result:= True;
  except
    on E: Exception do
    begin
      LogFallbackOnce(AFilePath, E);

      AScanText:= AContent;
      ASites   := nil;
      AProbes  := nil;
      Result   := False;
    end;
  end;
end;

function TClosureResolver.IsLibraryFile(const AFile: string): Boolean;
var
  NormFile: string;
  NormRoot: string;
  Root    : string;
begin
  NormFile:= LowerCase(StringReplace(AFile, '/', '\', [rfReplaceAll]));
  for Root in FLibraryRoots do
  begin
    NormRoot:= LowerCase(StringReplace(Root, '/', '\', [rfReplaceAll]));
    if not NormRoot.EndsWith('\') then NormRoot:= NormRoot + '\';
    if NormFile.StartsWith(NormRoot) then Exit(True);
  end;
  Result:= False;
end;

class function TClosureResolver.FindUnitFile(const AUnitName: string; const ASearchPaths: TArray<string>): string;
var
  Dir      : string;
  Candidate: string;
  FileName : string;
begin
  // Dotted names like System.SysUtils become System.SysUtils.pas
  FileName:= AUnitName + '.pas';
  for Dir in ASearchPaths do
  begin
    Candidate:= TPath.Combine(Dir, FileName);
    if TFile.Exists(Candidate) then Exit(TPath.GetFullPath(Candidate));
  end;
  Result:= '';
end;

class function TClosureResolver.FindIncFile(const AIncName, AFromDir: string; const ASearchPaths: TArray<string>): string;
var
  Dir      : string;
  Candidate: string;
begin
  // Try relative to the including file's directory first
  Candidate:= TPath.Combine(AFromDir, AIncName);
  if TFile.Exists(Candidate) then Exit(TPath.GetFullPath(Candidate));
  // Then try each search path
  for Dir in ASearchPaths do
  begin
    Candidate:= TPath.Combine(Dir, AIncName);
    if TFile.Exists(Candidate) then Exit(TPath.GetFullPath(Candidate));
  end;
  Result:= '';
end;

class procedure TClosureResolver.ParseDprUses(const AContent, ABaseDir: string; AUnitNames, AUnitFiles: TStringList);
// Parse:  uses  unitname [in 'file.pas'] [, ...] ;
// Also handles the program/library's own `uses` clause which may span lines.
// We look for the FIRST `uses` block (the program uses) and also any
// subsequent ones (though .dpr files typically have only one).
const
  // Matches: <unitname> [in '<path>']  (dotted names, spaces OK around 'in')
  PAT_ITEM = '([' + RE_NAME_START + '][' + RE_NAME_CHAR + '.]*)\s*(?:in\s*''([^'']*)''\s*)?';
var
  UsesPos  : Integer         ;
  SemiPos  : Integer         ;
  Stripped : string          ;
  ItemPat  : string          ;
  Matches  : TMatchCollection;
  M        : TMatch          ;
  UName    : string          ;
  UFile    : string          ;
begin
  { SCRUB COMMENTS FIRST, over the WHOLE FILE, before anything is located in it.

    (Delimiters named in prose below, not shown: a closing brace inside a braced
    comment ends it early, which is the same trap DRagLint.Lint.SharedUnit's
    header records and it has now cost three builds in this codebase.)

    The ad-hoc stripper that used to live below handled BRACE comments ONLY --
    not slash-slash, not star-paren -- and it ran only AFTER the `uses` clause had
    been located. Both halves were wrong, and both put PHANTOM UNITS INTO THE
    COMPILE CLOSURE, which is the input to project index membership:

      * `\buses\b` was matched against UNSCRUBBED text, so the word "uses" in a
        .dpr header comment anchored the search and everything after it was read
        as a uses clause.
      * a commented-out member inside a real clause --
        `// OldUnit in 'old.pas',` -- survived the brace-only strip and was
        harvested as a live unit.

    A phantom closure member is not cosmetic: the unit is indexed, its symbols
    answer queries, and `lint-all --project` reports on a file the project does
    not compile. A member wrongly DROPPED is the same defect in the quiet
    direction.

    StripPasCommentsKeepLayout blanks every comment form to spaces while keeping
    length and line breaks, so every position computed below is still a position
    in the original text. It is the SAME function ParseUsesFromContent already
    scrubs with (DRagLint.Lint.ProjectChecks.Parse), so the .dpr path and the
    .pas path now agree by construction instead of by coincidence -- this family
    of defect spreads by each site growing its own half-scanner, and the fix is
    to stop having more than one.

    It also subsumes what the removed comment was worried about: a conditional
    directive such as an IFDEF for EurekaLog, and the form-name annotation that
    follows a member, are both braced, so they are blanked too. PAT_ITEM still
    never sees identifiers inside braces, and the
    ERegularExpressionError-on-optional-group-2 path that used to describe stays
    closed. }
  var Scrubbed: string:= StripPasCommentsKeepLayout(AContent);

  { A PACKAGE LISTS ITS UNITS UNDER `contains`, NOT `uses` (X-11, 2026-10-25).
    A .dpk has no uses clause at all, so `index --project P.dpk` resolved a
    closure of the .dpk alone and every member unit was silently left out.
    Its `requires` clause names PACKAGES, never units, and must not be read:
    `contains` follows it, so anchoring on `contains` skips it by position.
    The keyword is chosen by the file's own header, not its extension, so a
    .dpr that happens to use an identifier named `contains` is unaffected. }
  var Keyword: string:= if TRegEx.IsMatch(Scrubbed, '\A\s*package\b', [roIgnoreCase]) then 'contains' else 'uses';
  var Re:= TRegEx.Create('\b' + Keyword + '\b', [roIgnoreCase]);
  var UsesMatch:= Re.Match(Scrubbed);
  if not UsesMatch.Success then Exit;

  UsesPos:= UsesMatch.Index + UsesMatch.Length - 1; // 1-based, end of 'uses'
  // Find the closing semicolon of the uses block
  SemiPos:= Pos(';', Scrubbed, UsesPos);
  if SemiPos = 0 then Exit;

  Stripped:= Copy(Scrubbed, UsesPos + 1, SemiPos - UsesPos - 1);

  ItemPat:= PAT_ITEM;
  Matches:= TRegEx.Matches(Stripped, ItemPat, [roIgnoreCase]);
  for M in Matches do
  begin
    UName:= M.Groups[1].Value.Trim;
    if SameText(UName, '') then Continue;
    // Skip keywords that regex might catch
    if SameText(UName, 'in') then Continue;

    UFile:= '';
    // Guard: PAT_ITEM has 2 capture groups; access group 2 only when present.
    if (M.Groups.Count > 2) and M.Groups[2].Success then
    begin
      UFile:= M.Groups[2].Value.Trim;
      // Rooted too: an `in 'C:\Proj\..\Shared\X.pas'` is a second spelling of a listed file (GH #13).
      if UFile <> '' then UFile:= TPath.GetFullPath(if TPath.IsPathRooted(UFile) then UFile else TPath.Combine(ABaseDir, UFile));
    end;

    AUnitNames.Add(UName);
    AUnitFiles.Add(UFile);
  end; // for
end; // procedure

class procedure TClosureResolver.ParseDprojRefs(const AContent, ABaseDir: string; AFiles: TStringList);
// Matches: <DCCReference Include="some\path.pas"/>
var
  Pat     : string          ;
  Matches : TMatchCollection;
  M       : TMatch          ;
  RefPath : string          ;
  Resolved: string          ;
begin
  Pat:= '<DCCReference\s+Include="([^"]+\.pas)"';
  Matches:= TRegEx.Matches(AContent, Pat, [roIgnoreCase]);
  for M in Matches do
  begin
    RefPath:= M.Groups[1].Value;
    Resolved:= if not TPath.IsPathRooted(RefPath) then TPath.GetFullPath(TPath.Combine(ABaseDir, RefPath)) else TPath.GetFullPath(RefPath);
    AFiles.Add(Resolved);
  end;
end;

class function TClosureResolver.ProjectSearchPaths(const ADproj: string): TArray<string>;
var
  Paths  : TStringList;
  BaseDir: string;
begin
  BaseDir:= TPath.GetDirectoryName(TPath.GetFullPath(ADproj));
  Paths:= TStringList.Create;
  try
    Paths.CaseSensitive:= False;
    Paths.Add(BaseDir);
    Paths.AddStrings(ReadLegacyOptions(ADproj).IncludePaths); { nothing for a .dproj }
    try
      ParseDprojSearchPaths(TSourceFile.ReadAllText(ADproj), BaseDir, Paths);
    except // dl:ok try-except-swallowed@6cec -- REVIEWED 2026-10-27 never raises by contract: an unreadable .dproj gives just its folder
      on E: Exception do ;  // dl:ok empty-on-handler@1c60 -- REVIEWED 2026-10-27: same contract as the except above -- an unreadable .dproj gives just its folder
    end;
    Result:= Paths.ToStringArray;
  finally
    Paths.Free;
  end;
end;

class procedure TClosureResolver.ParseDprojSearchPaths(const AContent, ABaseDir: string; APaths: TStringList);
var
  Pat     : string          ;
  Matches : TMatchCollection;
  M       : TMatch          ;
  RawList : string          ;
  P       : string          ;
  Resolved: string          ;
  Parts   : TArray<string>  ;
begin
  Pat:= '<DCC_UnitSearchPath>(.*?)</DCC_UnitSearchPath>';
  Matches:= TRegEx.Matches(AContent, Pat, [roIgnoreCase, roSingleLine]);
  for M in Matches do
  begin
    RawList:= M.Groups[1].Value;
    Parts:= RawList.Split([';']);
    for P in Parts do
    begin
      Resolved:= P.Trim;
      if Resolved = '' then Continue;
      // Minimal macro expansion: $(BDS) is a library path, skip it
      if Resolved.Contains('$(') then Continue;
      if not TPath.IsPathRooted(Resolved) then Resolved:= TPath.GetFullPath(TPath.Combine(ABaseDir, Resolved));
      if TDirectory.Exists(Resolved) then APaths.Add(Resolved);
    end;
  end;
end; // procedure

class function TClosureResolver.StripCommentsAndStrings(const AText: string): string;
// Replace block comment content with spaces (preserving length so positions
// are not disturbed) and string literal content with spaces.
// This is a best-effort pass; nested comments are not valid Pascal so we
// don't handle them.
var
  I       : Integer       ;
  Len     : Integer       ;
  C       : Char          ;
  InBrace : Boolean       ; // { } comment vs (* *) comment
  InParen : Boolean       ;
  InString: Boolean       ;
  SB      : TStringBuilder;
begin
  SB:= TStringBuilder.Create(Length(AText));
  try
    I:= 1;
    Len:= Length(AText);
    InBrace := False;
    InParen := False;
    InString:= False;
    while I <= Len do
    begin
      C:= AText[I];
      if InString then
      begin
        if C = '''' then
        begin
          // Doubled quote inside string is escaped
          if (I < Len) and (AText[I + 1] = '''') then
          begin
            SB.Append('  ');
            Inc(I, 2);
            Continue;
          end;
          InString:= False;
          SB.Append(' ');
        end
        else SB.Append(' ');
        Inc(I);
        Continue;
      end; // if
      if InBrace then
      begin
        if C = '}' then
        begin
          InBrace:= False;
          SB.Append(' ');
        end
        else SB.Append(' ');
        Inc(I);
        Continue;
      end;
      if InParen then
      begin
        if (C = '*') and (I < Len) and (AText[I + 1] = ')') then
        begin
          InParen:= False;
          SB.Append('  ');
          Inc(I, 2);
          Continue;
        end
        else SB.Append(' ');
        Inc(I);
        Continue;
      end;
      // Not inside any comment or string
      if C = '''' then
      begin
        InString:= True;
        SB.Append(' ');
        Inc(I);
        Continue;
      end;
      if C = '{' then
      begin
        // Check for {$I ...} or {$INCLUDE ...} -- these are DIRECTIVES, not
        // comments, and should NOT be stripped here.  We will pick them up in
        // ExtractIncludes separately on the ORIGINAL text.
        // However to avoid regex picking up words inside ordinary {..} comments
        // we still blank them out in the uses-scan output.
        InBrace:= True;
        SB.Append(' ');
        Inc(I);
        Continue;
      end;
      if (C = '(') and (I < Len) and (AText[I + 1] = '*') then
      begin
        InParen:= True;
        SB.Append('  ');
        Inc(I, 2);
        Continue;
      end;
      // // line comment: skip to end of line
      if (C = '/') and (I < Len) and (AText[I + 1] = '/') then
      begin
        while (I <= Len) and (AText[I] <> #10) do
        begin
          SB.Append(' ');
          Inc(I);
        end;
        Continue;
      end;
      SB.Append(C);
      Inc(I);
    end; // while
    Result:= SB.ToString;
  finally
    SB.Free;
  end; // try
end; // function

function TClosureResolver.ExtractUses(const AText: string): TArray<string>;
// Scan stripped text for ALL `uses` clauses (interface + implementation).
// Each clause: `uses <name> [, <name>]* ;`
// We collect every dotted-identifier list between `uses` and `;`.
var
  Stripped : string          ;
  Clause   : string          ;
  Token    : string          ;
  ReUses   : TRegEx          ;
  ReIdent  : TRegEx          ;
  UsesMatch: TMatch          ;
  Pos      : Integer         ;
  SemiPos  : Integer         ;
  ClauseEnd: Integer         ;
  Matches  : TMatchCollection;
  M        : TMatch          ;
  List     : TList<string>   ;
begin
  Stripped:= StripCommentsAndStrings(AText);
  List:= TList<string>.Create;
  try
    ReUses := TRegEx.Create('\buses\b'               , [roIgnoreCase]);
    ReIdent:= TRegEx.Create('[' + RE_NAME_START + '][' + RE_NAME_CHAR + '.]*');
    var ReDot: TRegEx:= TRegEx.Create('\s*\.\s*');

    UsesMatch:= ReUses.Match(Stripped);
    while UsesMatch.Success do
    begin
      Pos:= UsesMatch.Index + UsesMatch.Length; // 1-based char after 'uses'
      SemiPos:= System.Pos(';', Stripped, Pos);
      if SemiPos = 0 then Break;

      ClauseEnd:= SemiPos - Pos;
      Clause:= Copy(Stripped, Pos, ClauseEnd);

      { COLUMN-ALIGNED qualified names. Whitespace around the dot of a qualified
        unit name is insignificant to the compiler, and this codebase aligns them
        for readability -- DRagLint.CLI.pas alone has 64 entries of the shape

            , DRagLint.Doc        .Batch
            , DRagLint.Core   .Interfaces

        The identifier regex below stops at the space, so such an entry yielded
        TWO junk tokens ("DRagLint.Doc" and "Batch") and never the real unit
        name. Every consumer that asks "is this unit reached via uses?" then
        answered no: `reconcile-project` reported 28 genuinely-used units as
        "EXTRA -- listed but never reached via uses (review)", which invites
        deleting units the build needs.

        The INDEX was never short a file -- the closure also takes the .dproj
        member list, which covers them (closure 108 = indexed 108, measured
        before and after this fix) -- so this changes what is REACHABLE, not
        what is extracted.

        Collapsing the whitespace cannot merge two separate units: a uses clause
        separates entries with commas, so a dot between two identifiers is by
        definition part of one qualified name. Strings and comments are already
        gone (StripCommentsAndStrings above), so no path literal is affected. }
      Clause:= ReDot.Replace(Clause, '.');

      Matches:= ReIdent.Matches(Clause);
      for M in Matches do
      begin
        Token:= M.Value;
        // Skip `in` keyword (appears after unit name in .dpr-style files
        // scanned here -- though that style is usually only in the .dpr itself)
        if SameText(Token, 'in') then Continue;
        List.Add(Token);
      end;

      // Advance past this semicolon
      UsesMatch:= ReUses.Match(Stripped, SemiPos);
    end; // while

    Result:= List.ToArray;
  finally
    List.Free;
  end; // try
end; // function

class function TClosureResolver.ExtractIncludes(const AText: string): TArray<string>;
// Scan the ORIGINAL text (not stripped) for {$I name} and {$INCLUDE name}.
// The directive is inside braces so is a special compiler-directive form.
// Recognises both:   {$I filename}   and   {$INCLUDE filename}
var
  Re     : TRegEx          ;
  Matches: TMatchCollection;
  M      : TMatch          ;
  List   : TList<string>   ;
begin
  List:= TList<string>.Create;
  try
    Re:= TRegEx.Create( '\{\$(?:I|INCLUDE)\s+([^\}\s]+)\s*\}', [roIgnoreCase]);
    Matches:= Re.Matches(AText);
    for M in Matches do
      if M.Groups[1].Success then List.Add(M.Groups[1].Value.Trim);
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

function TClosureResolver.Resolve(const AProjectFile: string; const AExclude: TArray<string>): TClosureResult;
type
  // Queue entry: unit name + resolved file (may be '' = not yet resolved)
  TWorkItem = record
    UnitName : string; // may be '' for inc files enqueued directly
    FilePath : string; // absolute resolved path (may be '' if resolution pending)
    UsingUnit: string; // unit that pulled this in (for warning message)
  end;
var
  ProjectAbs : string                      ;
  BaseDir    : string                      ;
  Ext        : string                      ;
  Content    : string                      ;
  SearchPaths: TStringList                 ; // ordered search-path list
  Visited    : TDictionary<string, Boolean>; // lowercase abs-path -> True
  Files      : TList<string>               ;
  Warnings   : TList<string>               ;
  UsedByList : TList<string>               ; // parallel to Files; using-unit per entry
  Queue      : TQueue<TWorkItem>           ;

  UnitNames    : TStringList;
  UnitFilePaths: TStringList;
  DprojRefFiles: TStringList;

  SearchArr   : TArray<string>; // the project's own paths, then the library tail
  OwnPaths    : TArray<string>; // the project's own paths only: units ask these first
  Item        : TWorkItem     ;
  ResolvedFile: string        ;
  UnitDir     : string        ;
  SubUses     : TArray<string>;
  SubIncs     : TArray<string>;
  IncFile     : string        ;
  SubName     : string        ;
  Wi          : TWorkItem     ;
  BaseName    : string        ;
  ProjSource  : string        ; // lane INC: the .dpr/.dpk whose own includes are scanned too
  UnitFileMemo: TDictionary<string, string>; // unit name AS WRITTEN -> FindUnitFile's answer
  TailFileMemo: TDictionary<string, string>; // the same, over FLibraryTail
  Bindings    : TDictionary<string, string>; // GH #13: lowercase unit name -> the file the project lists for it
  ScopedFiles : TDictionary<string, string>; // 2.9: lowercase dotted unit name -> its file in OwnPaths (FindScopedFile)
  UnitScopes  : TArray<string>             ; // 2.9: DCC_Namespace of the project
  Legacy      : TLegacyOptions             ; // 2.12: the .cfg / .dof of a program without a .dproj; of a .dproj the unit aliases only
  NotFound    : TArray<TListedUnit>        ; // 2.12: Result.Unresolved

  { GH #13: dcc never path-searches a unit the project lists. The first listing of
    a name wins; a different second one is said aloud, because that file now leaves
    the closure. A listed file that is not on disk binds nothing, so the search
    still answers for that name: today's behaviour, with no new diagnostic. }
  procedure BindUnit(const AName, AFile: string);
  var
    LKey     : string;
    LExisting: string;
  begin
    if (AFile = '') or not TFile.Exists(AFile) then Exit;
    LKey:= LowerCase(AName);
    if not Bindings.TryGetValue(LKey, LExisting) then Bindings.Add(LKey, AFile)
    else if not SameText(LExisting, AFile) then
      Warnings.Add(Format('WARN: unit %s is listed twice: %s wins, %s is left out', [AName, LExisting, AFile]));
  end;

  function BoundFile(const AName: string): string;
  begin
    if not Bindings.TryGetValue(LowerCase(AName), Result) then Result:= '';
  end;

  { FindUnitFile over SearchArr, once per name (PR #10, Jonathas Paiva). The walk
    asks for the same library units -- System.SysUtils, Vcl.Forms, Windows -- from
    nearly every member, and each ask is a TFile.Exists per search directory until
    one hits (all of them for a name no directory holds). SearchArr is fixed before
    the first ask, so the answer for a name cannot change within one Resolve. Keyed
    by the name EXACTLY as written: FindUnitFile's path carries the written case,
    and that path is what reaches Files. }
  function FindUnitFileOnce(const AName: string): string;
  begin
    if not UnitFileMemo.TryGetValue(AName, Result) then
    begin
      Result:= FindUnitFile(AName, OwnPaths);
      UnitFileMemo.Add(AName, Result);
    end;
  end;

  { GH #13: the library tail, asked last so a project's own copy always wins. Same
    memo reasoning: nearly every member asks it for the same RTL names. }
  function FindTailFileOnce(const AName: string): string;
  begin
    if not TailFileMemo.TryGetValue(AName, Result) then
    begin
      Result:= FindUnitFile(AName, FLibraryTail);
      TailFileMemo.Add(AName, Result);
    end;
  end;

  { 2.9: a short name no directory holds as written, through the project's unit scope names in their order, as dcc does:
    `uses Thing` with `MyCo` in DCC_Namespace is MyCo.Thing.pas. '' where a scope reaches a library unit first. The
    project's directories are listed once; the library is asked only for a name one of them can answer. }
  function FindScopedFile(const AName: string): string;
  begin
    Result:= '';
    if AName.Contains('.') or (UnitScopes = nil) then Exit;
    if ScopedFiles.Count = 0 then
    begin
      ScopedFiles.Add('', '');
      for var LDir: string in OwnPaths do
        if TDirectory.Exists(LDir) then
          for var LFile: string in TDirectory.GetFiles(LDir, '*.*.pas') do
            ScopedFiles.TryAdd(LowerCase(TPath.GetFileNameWithoutExtension(LFile)), LFile);
    end;
    var LBefore: TArray<string>:= [];
    for var LScope: string in UnitScopes do
    begin
      if ScopedFiles.TryGetValue(LowerCase(LScope + '.' + AName), Result) then Break;
      LBefore:= LBefore + [LScope];
    end;
    if Result = '' then Exit;
    for var LScope: string in LBefore do
      if FindTailFileOnce(LScope + '.' + AName) <> '' then Exit('');
  end;

  procedure EnqueueFile(const AAbsPath, AUsingUnit: string);
  var
    LKey: string   ;
    W2  : TWorkItem;
  begin
    // One spelling per file, whatever route it came by (GH #13): this is the only way into Files.
    var LPath: string:= TPath.GetFullPath(AAbsPath);
    LKey:= LowerCase(LPath);
    if Visited.ContainsKey(LKey) then Exit;
    Visited.Add(LKey, True);
    Files     .Add(LPath     );
    UsedByList.Add(AUsingUnit);
    W2.UnitName := '';
    W2.FilePath := LPath;
    W2.UsingUnit:= AUsingUnit;
    Queue.Enqueue(W2);
    // Exclude-but-in-closure warning
    if TGlob.MatchesAny(TPath.GetFileName(LPath), AExclude) then
      Warnings.Add('WARN: ' + LPath + ' is in the compile closure (used by ' + AUsingUnit + ') but matches an exclude pattern');
  end;

  { GH #13: the .dpr's `in` paths first, because they are what dcc compiles; a
    DCCReference binds a name the .dpr has no `in` for, or whose `in` file is missing. }
  procedure BindListedUnits;
  begin
    for var I: Integer:= 0 to UnitNames.Count - 1 do BindUnit(UnitNames[I], UnitFilePaths[I]);
    for var F: string in DprojRefFiles do BindUnit(TPath.GetFileNameWithoutExtension(F), F);
  end;

  { Only the entry that holds its unit's binding: a second listing of a name stays out. }
  procedure SeedListedRefs;
  begin
    for var F: string in DprojRefFiles do
      if TFile.Exists(F) and not IsLibraryFile(F) and SameText(BoundFile(TPath.GetFileNameWithoutExtension(F)), F) then
        EnqueueFile(F, '<project>');
  end;

  { Lane INC: the project-local include files ARaw (the text of AFile) pulls
    in, and in AScanText the text its uses clause is scanned from. Preprocessing
    on: only ACTIVE includes under the build's profile, nested ones too, with
    every define an include sets applied to the host's later branches.
    Preprocessing off (or a preprocess failure): the old all-branch raw scan,
    one level deep. }
  function ScanIncludes(const AFile, ARaw: string; out AScanText: string;
    out AProbes: TArray<TPPIncludeProbe>; out APreprocessed: Boolean): TArray<string>;
  var
    Sites: TArray<TPPIncludeSite>;
    Site : TPPIncludeSite;
    R    : string;
  begin
    Result:= nil;
    APreprocessed:= TryPreprocessWithSites(ARaw, AFile, SearchArr, AScanText, Sites, AProbes);
    if APreprocessed then
    begin
      for Site in Sites do
        if not IsLibraryFile(Site.Path) then Result:= Result + [Site.Path];
      Exit;
    end;
    AScanText:= MaybePreprocess(ARaw, AFile);
    for var IncName: string in ExtractIncludes(ARaw) do
    begin
      R:= FindIncFile(IncName, TPath.GetDirectoryName(AFile), SearchArr);
      if (R <> '') and not IsLibraryFile(R) then Result:= Result + [R];
    end;
  end;

  { INCR18: the uses names (AUses) and the project-local include files (the
    result) of one unit. With the scan cache on, a recorded scan answers while
    the unit and every include directive it tried still answer as recorded;
    otherwise the unit is read and preprocessed, and the scan is kept when it
    depended on nothing but those files (see TClosureScan). }
  function ScanUnit(const AFile: string; out AUses: TArray<string>): TArray<string>;
  var
    Outer   : IPPUnitSource;
    Counter : TCountingUnitSource;
    Hold    : IPPUnitSource;
    Scan    : TClosureScan;
    Prior   : TClosureScan;
    Text    : string;
    Probes  : TArray<TPPIncludeProbe>;
    PPOk    : Boolean;
    Key     : string;
  begin
    Outer:= nil;
    if FScanCacheOn and FPreprocessEnabled then Outer:= PPUnitSource;
    if Outer = nil then
    begin
      Result:= ScanIncludes(AFile, TSourceFile.TextOrSkip(AFile), Text, Probes, PPOk);
      AUses := ExtractUses(Text);
      Exit;
    end;
    Key:= LowerCase(AFile);
    if FScanCache.TryGetValue(Key, Prior) and ScanStillValid(Prior, SearchArr) then
    begin
      Inc(FScanHits);
      AUses:= Prior.UsesList;
      Exit(Prior.Includes);
    end;
    Scan:= Default(TClosureScan);
    Scan.Path:= AFile;
    // Stamped BEFORE the read: a write in between leaves an older stamp, which
    // the next walk sees as a change.
    Scan.Cacheable:= FileStamp(AFile, Scan.Size, Scan.MTime) and not StampIsRacy(Scan.MTime);
    Counter:= TCountingUnitSource.Create(Outer);
    Hold:= Counter;
    PPSetUnitSource(Hold);
    try
      Result:= ScanIncludes(AFile, TSourceFile.TextOrSkip(AFile), Text, Probes, PPOk);
    finally
      PPSetUnitSource(Outer);
    end;
    AUses:= ExtractUses(Text);
    Scan.UsesList:= AUses;
    Scan.Includes:= Result;
    // Asked > 0: an IF was decided by another unit's constants or the library DB.
    Scan.Cacheable:= Scan.Cacheable and PPOk and (Counter.Asked = 0) and StampDeps(Probes, Scan);
    if Scan.Cacheable then FScanCache.AddOrSetValue(Key, Scan)
    else
    begin
      Inc(FScanUncacheable);
      FScanCache.Remove(Key);
    end;
    FScanFresh.Add(Scan);
  end;

begin
  ProjectAbs:= TPath.GetFullPath(AProjectFile);
  if not TFile.Exists(ProjectAbs) then raise EFileNotFoundException.CreateFmt('Project file not found: %s', [ProjectAbs]);

  BaseDir:= TPath.GetDirectoryName(ProjectAbs);
  Ext:= LowerCase(TPath.GetExtension(ProjectAbs));

  Files     := TList<string>.Create;
  Warnings  := TList<string>.Create;
  UsedByList:= TList<string>.Create;
  Visited:= TDictionary<string, Boolean>.Create;
  Queue:= TQueue<TWorkItem>.Create;
  SearchPaths:= TStringList.Create;
  SearchPaths.CaseSensitive:= False;

  UnitNames    := TStringList.Create;
  UnitFilePaths:= TStringList.Create;
  DprojRefFiles:= TStringList.Create;
  UnitFileMemo := TDictionary<string, string>.Create;
  TailFileMemo := TDictionary<string, string>.Create;
  Bindings     := TDictionary<string, string>.Create;
  ScopedFiles  := TDictionary<string, string>.Create;
  try
    // --- Step 1: build search paths -------------------------------------------
    // Always include the project base directory first
    SearchPaths.Add(BaseDir);

    Content:= TSourceFile.TextOrSkip(ProjectAbs);
    ProjSource:= '';

    if Ext = '.dproj' then
    begin
      ParseDprojSearchPaths(Content, BaseDir, SearchPaths);
      UnitScopes:= DprojUnitScopes(Content);
      Legacy.Aliases:= DprojUnitAliases(Content); { 2.13 }
      // Also try to find the sibling .dpr -- or .dpk for a package project
      // The program the project names in <MainSource> wins (B12); the sibling
      // .dpr/.dpk answers when it names nothing or names a file that is not there.
      var DprPath: string:= '';
      var MainM:= TRegEx.Match(Content, '<MainSource>\s*([^<]+?)\s*</MainSource>', [roIgnoreCase]);
      if MainM.Success then
      begin
        DprPath:= TPath.GetFullPath(TPath.Combine(BaseDir, MainM.Groups[1].Value));
        if not TFile.Exists(DprPath) then DprPath:= '';
      end;
      if DprPath = '' then DprPath:= TPath.ChangeExtension(ProjectAbs, '.dpr');
      if not TFile.Exists(DprPath) then DprPath:= TPath.ChangeExtension(ProjectAbs, '.dpk');
      if TFile.Exists(DprPath) then
      begin
        ProjSource:= DprPath;
        var DprContent:= MaybePreprocess(TSourceFile.TextOrSkip(DprPath), DprPath);
        ParseDprUses(DprContent, TPath.GetDirectoryName(DprPath), UnitNames, UnitFilePaths);
      end;
      // Seed from DCCReference entries
      ParseDprojRefs(Content, BaseDir, DprojRefFiles);
    end
    else // .dpr  (or .dpk)
    begin
      Legacy:= ReadLegacyOptions(ProjectAbs);
      for var LegacyDir: string in Legacy.UnitPaths do
        if SearchPaths.IndexOf(LegacyDir) < 0 then SearchPaths.Add(LegacyDir);
      { SEARCH PATHS COME FROM THE .dproj, EVEN WHEN RESOLVING A .dpr.

        A .dpr carries no search paths -- they live in the .dproj's
        DCC_UnitSearchPath. Without them a unit that sits outside the project
        folder cannot be resolved to a file at all, so it never enters the
        closure.

        That is not cosmetic. TProjectReconciler.Analyze resolves the closure
        from the .dpr NO MATTER which file it was given, so this branch is the
        one reconcile always takes. On this repo it left src\doc off the path,
        DRagLint.Doc.Drift could not be resolved, it was absent from ClosureSet,
        and reconcile reported it as EXTRA -- "listed but never reached via
        uses" -- which was false. Reproduced 2026-08-26.

        DCCReference MEMBERS ARE NOT SEEDED HERE (SeedRefs below). Seeding them
        would make the EXTRA set vacuously empty: every listed unit would be in
        the closure BECAUSE it was listed, and reconcile would go green without
        ever reaching anything through uses. That is the wrong kind of green, and
        it would hide the very defect the verb exists to find. They do BIND
        (GH #13): a unit reached through uses takes its listed file, and a listed
        unit nothing reaches stays out. }
      var SiblingDproj: string := TPath.ChangeExtension(ProjectAbs, '.dproj');
      if TFile.Exists(SiblingDproj) then
        try
          var SiblingContent: string:= TSourceFile.ReadAllText(SiblingDproj);
          ParseDprojSearchPaths(SiblingContent, BaseDir, SearchPaths);
          UnitScopes:= DprojUnitScopes(SiblingContent);
          Legacy.Aliases:= DprojUnitAliases(SiblingContent); { 2.13 }
          ParseDprojRefs(SiblingContent, BaseDir, DprojRefFiles);
        except
          { A malformed .dproj must not take the .dpr walk down; it simply contributes no extra search paths and no
            bindings. An unreadable one ends an index run (2.7 LOCK27): without its paths the closure is another one. }
          on ESourceUnreadable do
            if Assigned(OnUnreadableSource) and not SkipUnreadableSource then raise;
          on Exception do ;  // dl:ok empty-on-handler@17b2 -- REVIEWED 2026-12-24 LOCK27: a malformed .dproj adds no search paths, as before
        end;

      // PP-Task-10: preprocess the .dpr/.dpk source before its uses-scan so the
      // inactive-branch units are blanked (per-config discovery). The .dproj XML
      // branch above is NOT preprocessed (Content there feeds XML parsers).
      ParseDprUses(MaybePreprocess(Content, ProjectAbs), BaseDir, UnitNames, UnitFilePaths);
    end;

    if (ProjSource = '') and (Ext <> '.dproj') then ProjSource:= ProjectAbs;
    OwnPaths:= SearchPaths.ToStringArray;
    if Legacy.IncludeFolders <> nil then
    begin
      { from here on the list is for include files, which dcc32 searches in the -I folders }
      SearchPaths.Clear;
      SearchPaths.Add(BaseDir);
      for var LegacyDir: string in Legacy.IncludePaths do
        if SearchPaths.IndexOf(LegacyDir) < 0 then SearchPaths.Add(LegacyDir);
    end;
    for var TailDir: string in FLibraryTail do
      if SearchPaths.IndexOf(TailDir) < 0 then SearchPaths.Add(TailDir);
    SearchArr:= SearchPaths.ToStringArray;
    PrepareScanCache(SearchArr);

    // --- Step 2: the project's own bindings, before anything asks a path --------
    BindListedUnits;

    // --- Step 3: seed the worklist -------------------------------------------
    // .dproj: seed from DCCReference paths. A .dpr binds from them but never seeds.
    if Ext = '.dproj' then SeedListedRefs;

    // .dpr / sibling .dpr for .dproj: seed from parsed uses clause
    for var Listed: Integer:= 0 to UnitNames.Count - 1 do
    begin
      var UN:= Legacy.AliasTarget(UnitNames[Listed]);
      ResolvedFile:= BoundFile(UN);

      if ResolvedFile = '' then ResolvedFile:= FindUnitFileOnce(UN);
      if ResolvedFile = '' then ResolvedFile:= FindTailFileOnce(UN);
      if ResolvedFile = '' then ResolvedFile:= FindScopedFile(UN);

      if (ResolvedFile <> '') and not IsLibraryFile(ResolvedFile) then
      begin
        Wi.UnitName := UN;
        Wi.FilePath := ResolvedFile;
        Wi.UsingUnit:= '<project>';
        // EnqueueFile handles dedup + warning
        EnqueueFile(ResolvedFile, '<project>');
      end;
      if ResolvedFile = '' then
        NotFound:= NotFound + [TListedUnit.Create(UnitNames[Listed], if UnitFilePaths[Listed] = '' then '' else
          ExtractRelativePath(IncludeTrailingPathDelimiter(if ProjSource <> '' then ExtractFileDir(ProjSource) else BaseDir), UnitFilePaths[Listed]))];
    end; // for

    // Lane INC: the program / package file's OWN includes. It is never a BFS
    // item (its uses were parsed above), so without this an {$I} written in
    // the .dpr was never part of the closure.
    if ProjSource <> '' then
    begin
      var DprScan: string;
      var DprProbes: TArray<TPPIncludeProbe>;
      var DprPreprocessed: Boolean;
      for var PI_: string in ScanIncludes(ProjSource, TSourceFile.TextOrSkip(ProjSource), DprScan, DprProbes, DprPreprocessed) do
        EnqueueFile(PI_, '<project>');
    end;

    if FListingOnly then Queue.Clear;
    // --- Step 4: BFS ---------------------------------------------------------
    while Queue.Count > 0 do
    begin
      Item:= Queue.Dequeue;

      if Item.FilePath = '' then Continue;
      if not TFile.Exists(Item.FilePath) then Continue;

      var FileExt:= LowerCase(TPath.GetExtension(Item.FilePath));
      if FileExt = '.inc' then Continue; // don't recurse into .inc for uses, just leave it in Files

      UnitDir:= TPath.GetDirectoryName(Item.FilePath);
      // PP-Task-10: preprocess the unit source before its uses-scan so a unit
      // pulled in only under an inactive branch of THIS member unit is likewise
      // not discovered (per-config transitive closure). Lane INC: the same
      // preprocess reports the ACTIVE include sites (nested ones too), and the
      // defines those includes set reach the uses scan; with preprocessing off
      // ScanIncludes keeps the old all-branch raw include scan.
      SubIncs:= ScanUnit(Item.FilePath, SubUses);

      // (a) Recurse into `uses` references
      for var UsedName: string in SubUses do
      begin
        if UsedName = '' then Continue;
        SubName:= Legacy.AliasTarget(UsedName);
        ResolvedFile:= BoundFile(SubName);
        if ResolvedFile = '' then ResolvedFile:= FindUnitFileOnce(SubName);
        // Also try relative to the unit's own directory (not always on path)
        if (ResolvedFile = '') and TFile.Exists(IncludeTrailingPathDelimiter(UnitDir) + SubName + '.pas') then ResolvedFile:= TPath.GetFullPath( IncludeTrailingPathDelimiter(UnitDir) + SubName + '.pas');
        if ResolvedFile = '' then ResolvedFile:= FindTailFileOnce(SubName);
        if ResolvedFile = '' then ResolvedFile:= FindScopedFile(SubName);

        if (ResolvedFile <> '') and not IsLibraryFile(ResolvedFile) then
        begin
          // Determine the "using unit" name for warnings
          BaseName:= TPath.GetFileNameWithoutExtension(Item.FilePath);
          EnqueueFile(ResolvedFile, BaseName);
        end;
      end;

      // (b) {$I}/{$INCLUDE} files -- add but don't recurse for uses (ScanIncludes
      // above already followed nested includes when preprocessing is on).
      BaseName:= TPath.GetFileNameWithoutExtension(Item.FilePath);
      for IncFile in SubIncs do EnqueueFile(IncFile, BaseName);
    end; // while

    Result.Files   := Files     .ToArray;
    Result.Warnings:= Warnings  .ToArray;
    Result.UsedBy  := UsedByList.ToArray;
    Result.SearchPaths:= SearchArr;
    Result.OptionNotes:= Legacy.Notes;
    Result.Unresolved := NotFound;
  finally
    ScopedFiles.Free;
    Bindings.Free;
    TailFileMemo.Free;
    UnitFileMemo.Free;
    DprojRefFiles.Free;
    UnitFilePaths.Free;
    UnitNames.Free;
    SearchPaths.Free;
    Queue.Free;
    Visited.Free;
    Warnings.Free;
    UsedByList.Free;
    Files.Free;
  end; // try
end; // begin

end.
