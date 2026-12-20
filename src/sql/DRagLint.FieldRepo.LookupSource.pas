unit DRagLint.FieldRepo.LookupSource;

{ drag-lint 1.62 -- lookup source resolution: which dataset may a lookup field take its values from (spec
  docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md; contract 2026-12-01-contracts-162.md sections
  2 and 2.1-2.3). Owned by lane LOOKUP-RES; lane LOOKUP-SPEC wrote this scaffold (commit 1). Does NOT use LookupLocal /
  LookupLayer*: the fallback reaches the planner through TLookupFallbackProbe / TLookupFallbackPlan. }

interface

uses
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadSql,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.LookupTier,
  DRagLint.FieldRepo.LookupFacts;

type
  /// <summary>How well a candidate's rows are proved to be the whole table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas), declaration (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ProofOf (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupProof = (lpProved, lpAccepted, lpRanked, lpFiltered);
  /// <summary>The outcome of one resolution.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas) ?, declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupSource.Choose (DRagLint.FieldRepo.LookupSource.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupStatus = (lsProved, lsAccepted, lsRanked, lsLayer, lsBlocked);
  /// <summary>Where a candidate holder lives relative to the form.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas), declaration (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ModuleCandidates (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ScanDfm (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ScanDfmFile (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupOrigin = (loSameForm, loInherited, loModuleInUses, loModuleNotInUses, loFrame, loCodeCreated);
  /// <summary>How the lookup is wired: a LookupDataSet DFM item, or a line of code.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas), declaration (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupWiring = (lwDfm, lwCode);
  /// <summary>Is the holder opened at run time?</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas), declaration (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.AncestorTest (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.BlockTest (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.OpenedRank (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupOpened = (opUnknown, opYes, opNo);

  /// <summary>One reason with its place; FileName = '' for a DFM-test reason of the component itself.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.CLI.RepoLookup.CandidateJson (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.PrintLookup (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupSource.Classify (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.CodeSqlDoubt (DRagLint.FieldRepo.LookupSource.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupEvidence = record
    /// <summary>'dfm', 'member', 'escape', 'event', 'unresolved', 'find', 'reach', 'loader', 'stale'.</summary>
    Kind: string;
    /// <summary>True = shows the holder has some rows only (lpFiltered); False = a doubt (lpRanked).</summary>
    Filtered: Boolean;
    /// <summary>'Filter', 'has SQL parameters', 'escapes', ...</summary>
    Text: string;
    /// <summary>The file of the reason; '' = the component's DFM test.</summary>
    FileName: string;
    /// <summary>1-based line; 0 = none.</summary>
    Line: Integer;
  end;

  /// <summary>Where a holder dataset's rows come from (the rules of DfmReadPlan).</summary>
  /// <remarks>
  /// Public twin of the implementation-only TSource of DRagLint.FieldRepo.DfmWritePlan, which this unit
  /// cannot use (DfmWritePlan calls the resolver). LOOKUP-RES may make DfmWritePlan use this one.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.FieldRepo.LookupSource.CodeSqlDoubt (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.FieldRepo.LookupSource.SourceOfDataset (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.SqlTest (DRagLint.FieldRepo.LookupSource.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupDatasetSource = record
    /// <summary>The table the dataset reads; '' = not known.</summary>
    TableName: string;
    /// <summary>The parsed SQL of a query dataset.</summary>
    Sql: TDfmrSqlSource;
    /// <summary>True when Sql holds a statement.</summary>
    HasSql: Boolean;
    /// <summary>Why TableName is '' when it is.</summary>
    Reason: string;
  end;

  /// <summary>One dataset that may supply a lookup's values.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoLookup.CandidateJson (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.CandidateLine (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupSource.CodeCandidates (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupSource.ScanDfmFile (DRagLint.FieldRepo.LookupSource.pas), DRagLint.Lint.LookupSourceFiltered.DoubtfulHolder (DRagLint.Lint.LookupSourceFiltered.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupCandidate = record
    /// <summary>As a DFM names it; for loCodeCreated the code expression from the form ('' = no path).</summary>
    RefName: string;
    /// <summary>Pascal field symbol; '' when no index.</summary>
    FieldQName: string;
    /// <summary>The component class.</summary>
    ComponentClass: string;
    /// <summary>The DFM (or the unit for loCodeCreated) that declares it.</summary>
    OwnerFile: string;
    /// <summary>The table it reads.</summary>
    TableName: string;
    /// <summary>Where it lives relative to the form.</summary>
    Origin: TLookupOrigin;
    /// <summary>How it would be wired.</summary>
    Wiring: TLookupWiring;
    /// <summary>lpAccepted only for the candidate the review covers.</summary>
    Proof: TLookupProof;
    /// <summary>Proved without the code proof (no index).</summary>
    DfmOnly: Boolean;
    /// <summary>The reasons; empty for lpProved.</summary>
    Reasons: TArray<TLookupEvidence>;
    /// <summary>Is it opened at run time?</summary>
    Opened: TLookupOpened;
    /// <summary>The field's LookupDataSet today.</summary>
    IsCurrent: Boolean;
    /// <summary>LOOKUP_DATASET names it.</summary>
    IsStored: Boolean;
    /// <summary>Unit to add to the form unit's uses; '' = none.</summary>
    NeedsUses: string;
    /// <summary>loSameForm..loFrame: for PlanColumnName; Default() for loCodeCreated.</summary>
    Dataset: TDfmrDataset;
    /// <summary>Where its rows come from.</summary>
    Source: TLookupDatasetSource;
    /// <summary>Ranking key K5 (1.63): for a data module candidate 0 = the .dpr auto-creates it BEFORE the form, 1 =
    /// after the form, not auto-created, or the order is not known; 0 for every other candidate (K3 orders those).</summary>
    LoadOrder: Integer;
  end;

  /// <summary>K5 route proof: does the server's lookup cache serve a table?</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas), declaration (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupRouteState = (rsProved, rsNotServed, rsUnknown);

  /// <summary>The answer of LookupRouteProof.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.CLI.RepoLookup.AddRoute (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.RouteText (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupSource.LookupRouteProof (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupRoute = record
    /// <summary>rsProved: the table is in region DL-LOOKUP-TABLES; rsNotServed: the region is read and the table is
    /// not in it; rsUnknown: the unit or its region cannot be read (Reason says why).</summary>
    State: TLookupRouteState;
    /// <summary>The server unit read.</summary>
    UnitFile: string;
    /// <summary>Why rsUnknown; '' otherwise.</summary>
    Reason: string;
    /// <summary>Every table the region lists, in its order; nil when rsUnknown.</summary>
    Tables: TArray<string>;
  end;

  /// <summary>One lookup field to resolve.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoLookup.FormLookups (DRagLint.CLI.RepoLookup.pas), DRagLint.FieldRepo.LookupLayer.LookupLayerPlan (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.FieldRepo.LookupLayer.LookupLayerProbe (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.FieldRepo.LookupLocal.ChooseTarget (DRagLint.FieldRepo.LookupLocal.pas) ?, DRagLint.Lint.LookupSourceFiltered.CollectForm (DRagLint.Lint.LookupSourceFiltered.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupRequest = record
    /// <summary>DESTTABLE.</summary>
    Table: string;
    /// <summary>The form's DFM; '' = project-wide holders (lookup-source --table only).</summary>
    FormFile: string;
    /// <summary>The dataset that owns the lookup field; '' = none.</summary>
    DatasetName: string;
    /// <summary>The lookup field.</summary>
    FieldName: string;
    /// <summary>LookupDataSet in the DFM; '' = none.</summary>
    Current: string;
    /// <summary>LOOKUP_DATASET of the row ('', a reference, '@layer', '@code:&lt;QName&gt;').</summary>
    Stored: string;
  end;

  /// <summary>The review of spec 4.1 for one lookup field.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.FieldRepo.LookupSource.ReviewOf (DRagLint.FieldRepo.LookupSource.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupReview = record
    /// <summary>'' = the field has no declaration: cannot be reviewed.</summary>
    UnitFile: string;
    /// <summary>Declaration line of the lookup field.</summary>
    Line: Integer;
    /// <summary>A dl:ok lookup-source-filtered marker is on that line.</summary>
    Accepted: Boolean;
    /// <summary>The exact comment to add, with its hash, when not accepted.</summary>
    MarkerText: string;
  end;

  /// <summary>What the project's tier offers when no holder is proved.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.LookupLayer.LookupLayerPlan (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.FieldRepo.LookupLayer.LookupLayerProbe (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLocal.LookupLocalPlan (DRagLint.FieldRepo.LookupLocal.pas) ?, DRagLint.FieldRepo.LookupLocal.LookupLocalProbe (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.LookupSource.DefaultFallback (DRagLint.FieldRepo.LookupSource.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupFallback = record
    /// <summary>0 = not set, 1, 2, 3.</summary>
    Tier: Integer;
    /// <summary>'table', 'query', 'layer', 'none'.</summary>
    Kind: string;
    /// <summary>True when the fallback can supply the table.</summary>
    Available: Boolean;
    /// <summary>Why not ('set fieldrepo.lookup.tier ...', 'the connection of X is not stated ...').</summary>
    Reason: string;
    /// <summary>Tiers 1 / 2: the component that would be generated or reused.</summary>
    RefName: string;
  end;

  /// <summary>The answer for one lookup field.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.ChosenText (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.FallbackText (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.PrintLookup (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupSource.ResolveLookupSource (DRagLint.FieldRepo.LookupSource.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupResolution = record
    /// <summary>The request answered.</summary>
    Request: TLookupRequest;
    /// <summary>The outcome.</summary>
    Status: TLookupStatus;
    /// <summary>Index into Candidates; -1 = none.</summary>
    Chosen: Integer;
    /// <summary>The write-dfm default of the wiring.</summary>
    Checked: Boolean;
    /// <summary>'' for lsProved / lsAccepted.</summary>
    Reason: string;
    /// <summary>Ranked; lpFiltered not-chosen ones last.</summary>
    Candidates: TArray<TLookupCandidate>;
    /// <summary>The review of the lookup field.</summary>
    Review: TLookupReview;
    /// <summary>What the tier offers.</summary>
    Fallback: TLookupFallback;
    /// <summary>Settings and resolution warnings.</summary>
    Warnings: TArray<string>;
    /// <summary>'' or 'index: none -- ...' / 'index is older than &lt;file&gt;'.</summary>
    IndexNote: string;
  end;

  /// <summary>Can the tier's fallback supply pRequest.Table to this form? Never writes.</summary>
  /// <param name="pRequest"><!-- drag-lint:auto type -->const TLookupRequest</param>
  /// <returns><!-- drag-lint:auto type -->TLookupFallback</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupLayer.pas), declaration (DRagLint.FieldRepo.LookupLocal.pas), declaration (DRagLint.FieldRepo.LookupSource.pas), DRagLint.FieldRepo.LookupLayer.LookupLayerProbe (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLocal.LookupLocalProbe (DRagLint.FieldRepo.LookupLocal.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupFallbackProbe = reference to function(const pRequest: TLookupRequest): TLookupFallback;

  /// <summary>The file changes of the fallback for one lookup, as the generators plan them; the planner turns each
  /// into one unchecked change and makes the wiring depend on them.</summary>
  /// <param name="pRequest"><!-- drag-lint:auto type -->const TLookupRequest</param>
  /// <param name="pFallback"><!-- drag-lint:auto type -->const TLookupFallback</param>
  /// <param name="pWireLine"><!-- drag-lint:auto type -->out string</param>
  /// <returns><!-- drag-lint:auto type -->TArray&lt;TOrmFileChange&gt;</returns>
  /// <remarks>
  /// pWireLine: '' for lwDfm, the DL-LOOKUP-WIRE line for lwCode.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupLayer.pas), declaration (DRagLint.FieldRepo.LookupLocal.pas), DRagLint.FieldRepo.LookupLayer.LookupLayerPlan (DRagLint.FieldRepo.LookupLayer.pas), DRagLint.FieldRepo.LookupLocal.LookupLocalPlan (DRagLint.FieldRepo.LookupLocal.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupFallbackPlan = reference to function(const pRequest: TLookupRequest; const pFallback: TLookupFallback;
    out pWireLine: string): TArray<TOrmFileChange>;

  /// <summary>Everything a resolution reads besides the request.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupSource.pas) ?, DRagLint.CLI.RepoLookup.FormLookups (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectForm (DRagLint.Lint.LookupSourceFiltered.pas) ?, DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupSource, DRagLint.Lint.LookupSourceFiltered</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupOptions = record
    /// <summary>The index facts; TNoLookupFacts.Create when there is no index.</summary>
    Facts: ILookupFacts;
    /// <summary>The project's lookup settings.</summary>
    Settings: TLookupSettings;
    /// <summary>The tier's probe; nil = no fallback.</summary>
    Fallback: TLookupFallbackProbe;
    /// <summary>Collect the --explain evidence.</summary>
    Explain: Boolean;
  end;

/// <summary>Resolves the holder dataset of one lookup field (spec 3-4).</summary>
/// <param name="pRequest">The lookup field.</param>
/// <param name="pOptions">Facts, settings, fallback probe.</param>
/// <returns>The resolution: the candidates ranked (K1 proof, K2 stored, K3 origin, K4 opened, K5 load order, K6 name), the chosen one,
/// the status and the write-dfm default (Checked only for lsProved / lsAccepted). A current dataset that reads the
/// table, or the one LOOKUP_DATASET names, is chosen whatever else exists (a filtered one with a warning); a FILTERED
/// holder nobody named is never chosen; no usable holder = lsLayer when the fallback probe offers one, else lsBlocked
/// naming fieldrepo.lookup.tier.</returns>
/// <remarks>
/// Reads the DFM files (the DFM test never trusts the index) and pOptions.Facts; never writes. An unknown is
/// a doubt (RANKED), never a proof; so is a chosen holder nothing opens (not Active in the DFM, no opening mention
/// in the indexed code): RANKED, reason "never opened" (1.63). Without an index a DFM-clean holder is proved 'DFM only' and keeps the 1.61
/// default (checked) with a warning. DFM scans are cached per file and file age. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.FormLookups (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectForm (DRagLint.Lint.LookupSourceFiltered.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.FieldRepo.DfmRead.LoadDfmForm, DRagLint.FieldRepo.LookupFacts.ILookupFacts.IndexNote, DRagLint.FieldRepo.LookupSource.Choose, DRagLint.FieldRepo.LookupSource.ChooseNamed, DRagLint.FieldRepo.LookupSource.CodeCandidates, DRagLint.FieldRepo.LookupSource.CodeProof, DRagLint.FieldRepo.LookupSource.CompareKeys, DRagLint.FieldRepo.LookupSource.DefaultFallback (+15 more)</para>
/// <para>Returns: Default(TLookupResolution)</para>
/// <para>Complexity: 38 (cyclomatic, outer body), 130 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.DfmRead.LoadDfmForm"/>
/// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.IndexNote"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.Choose"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.ChooseNamed"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.CodeCandidates"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveLookupSource(const pRequest: TLookupRequest; const pOptions: TLookupOptions): TLookupResolution;

/// <summary>Every dataset of the project that reads a table.</summary>
/// <param name="pTable">The table name.</param>
/// <param name="pOptions">Facts, settings.</param>
/// <returns>The holders of every data module, frame and form DFM of the project index plus the code-created ones,
/// each with its proof, ranked; nil without an index (pOptions.Facts.HasIndex = False).</returns>
/// <remarks>
/// Reachability is not tested (there is no form). Reads; never writes. Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.Run (DRagLint.CLI.RepoLookup.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasIndex, DRagLint.FieldRepo.LookupSource.CodeCandidates, DRagLint.FieldRepo.LookupSource.CodeProof, DRagLint.FieldRepo.LookupSource.ModuleCandidates, DRagLint.FieldRepo.LookupSource.ProofOf, DRagLint.FieldRepo.LookupSource.SortCandidates, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.LookupFacts.ILookupFacts.HasIndex"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.CodeCandidates"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.CodeProof"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.ModuleCandidates"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.ProofOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HoldersOfTable(const pTable: string; const pOptions: TLookupOptions): TArray<TLookupCandidate>;

/// <summary>The table a DFM reference reads, for read-dfm's DESTTABLE.</summary>
/// <param name="pFormFile">The form's DFM.</param>
/// <param name="pRefName">The dataset reference as the DFM names it.</param>
/// <param name="pOptions">Facts, settings.</param>
/// <param name="pReason">Why the result is '' when it is.</param>
/// <returns>The table name; '' when not known (the reference is no dataset of the form, an ancestor, a frame it hosts
/// or a reachable data module, or its table is not known).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.FormLookups (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectForm (DRagLint.Lint.LookupSourceFiltered.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupSource.IndexOfRef, DRagLint.FieldRepo.LookupSource.ModuleCandidates, DRagLint.FieldRepo.LookupSource.ScanDfm, System.SysUtils.Format/2</para>
/// <para>Returns: ''; VAll[VI].TableName</para>
/// <para>Mutates: pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.IndexOfRef"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.ModuleCandidates"/>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.ScanDfm"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TableOfRef(const pFormFile, pRefName: string; const pOptions: TLookupOptions; out pReason: string): string;

/// <summary>K5 (PLAN-163; LOOKUP spec 5.4 rev 2): proves from the committed ORM3 server cache unit that the server's
/// lookup route serves a table.</summary>
/// <param name="pServerUnit">The server cache unit (uDLLookupCache_SERVER.PAS); read only, never written.</param>
/// <param name="pTable">The lookup table; compared without case.</param>
/// <returns>rsProved when the ONE region `// region DL-LOOKUP-TABLES` .. `// endregion DL-LOOKUP-TABLES` of the unit
/// lists `TableName: '&lt;pTable&gt;'`; rsNotServed when that region is read and does not list it; rsUnknown (with the
/// reason) when the file is missing or unreadable, or the region is absent, repeated, unterminated or lists no
/// table -- an unknown is never a proof.</returns>
/// <remarks>
/// Reads the file text as it is on disk (the working copy, not the version control state). The route is
/// the generic cmdTableLoad route with SRC=LOOKUP (spec 5.4): the region IS its whitelist, since
/// DLLookupAnswerTableLoad answers only the tables the region registers. Never raises; thread-safe (no state).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.AddRoute (DRagLint.CLI.RepoLookup.pas), DRagLint.CLI.RepoLookup.RouteText (DRagLint.CLI.RepoLookup.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.FieldRepo.LookupSource.InList, Pos, System.SysUtils.FileExists</para>
/// <para>Returns: Default(TLookupRoute)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.LookupSource.InList"/>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LookupRouteProof(const pServerUnit, pTable: string): TLookupRoute;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.DfmReadInherit,
  DRagLint.Lint.MarkerHash;

const
  NO_CHOICE = -1;
  RULE_ID = 'lookup-source-filtered';
  OBJECT_KIND = 'object';
  DFM_EXT = '.dfm';
  PAS_EXT = '.pas';
  MAX_ANCESTORS = 8;
  NO_METRIC = 0;
  { spec 3.2: members that leave the row set of a dataset as it is; edits are safe on purpose (N4) }
  SAFE_MEMBERS: TArray<string> = ['Open', 'Close', 'Active', 'Refresh', 'Prepare', 'Unprepare', 'Prepared',
    'FetchAll', 'First', 'Last', 'Next', 'Prior', 'MoveBy', 'Eof', 'Bof', 'RecordCount', 'RecNo', 'IsEmpty', 'Locate',
    'Lookup', 'FieldByName', 'FindField', 'Fields', 'FieldCount', 'FieldValues', 'DisableControls', 'EnableControls',
    'ControlsDisabled', 'GetBookmark', 'GotoBookmark', 'FreeBookmark', 'Bookmark', 'BookmarkValid', 'State', 'Name',
    'Tag', 'Owner', 'ClassName', 'CheckBrowseMode', 'Edit', 'Insert', 'Append', 'Post', 'Cancel', 'Delete',
    'UpdateStatus', 'ApplyUpdates', 'CommitUpdates', 'CancelUpdates', 'ChangeCount', 'CachedUpdates'];
  { spec 3.2: members that make a dataset hold some rows only }
  FILTER_MEMBERS: TArray<string> = ['Filter', 'Filtered', 'OnFilterRecord', 'SetRange', 'ApplyRange', 'MasterSource',
    'MasterFields', 'Params', 'ParamByName', 'Macros', 'MacroByName'];
  { spec 3.2: a bare mention that only hands the dataset to a lookup / data source, or tests it }
  PASS_CONTEXTS: TArray<string> = ['assign:DataSet', 'assign:LookupDataSet', 'arg:Assigned'];
  { spec 3.2: what a table loader does to the dataset it fills (O6) }
  LOADER_MEMBERS: TArray<string> = ['LoadFromStream', 'EmptyDataSet', 'CachedUpdates'];
  MASTER_PROPS: TArray<string> = ['MasterSource', 'MasterFields', 'DataSource', 'DataSetField'];
  OPEN_MEMBERS: TArray<string> = ['Open', 'Active'];
  { 1.63 X6-1: filter members whose READ changes no rows (a value, not an object the code can change through) }
  READ_SAFE_MEMBERS: TArray<string> = ['Filter', 'Filtered', 'MasterFields', 'OnFilterRecord'];
  ACCESS_READ = 'read';
  { the bare write a code-created holder's one creating assignment gives (TLookupMention.Context) }
  ASSIGN_CONTEXT = 'assign:';
  { a loader whose name is not known (no mention context names it) }
  LOADER_UNNAMED = '?';
  { K5: a data module the .dpr auto-creates before the form / anything else }
  LOAD_BEFORE = 0;
  LOAD_OTHER = 1;
  REGION_BEGIN = '// region DL-LOOKUP-TABLES';
  REGION_END = '// endregion DL-LOOKUP-TABLES';
  RECS_PROPS: TArray<string> = ['FetchOptions.RecsMax', 'FetchOptions.RecsSkip'];
  KIND_DATAMODULE = 'datamodule';
  KIND_FRAME = 'frame';

type
  { One DFM read once: its datasets as candidates of every table. }
  TScanned = record
    Age: TDateTime;
    { The ancestor DFMs read for this scan, and their ages then: an edit of an ancestor makes the scan stale. }
    Ancestors: TArray<string>;
    AncestorAges: TArray<TDateTime>;
    Candidates: TArray<TLookupCandidate>;
    Notes: TArray<string>;
  end;

var
  { DFM file -> its scan; a file that changed on disk is read again. Not thread-safe (as the unit). }
  GScans: TDictionary<string, TScanned>;

function Ev(const pKind, pText: string; pFiltered: Boolean; const pFile: string = ''; pLine: Integer = 0): TLookupEvidence;
begin
  Result.Kind := pKind;
  Result.Text := pText;
  Result.Filtered := pFiltered;
  Result.FileName := pFile;
  Result.Line := pLine;
end;

function InList(const pName: string; const pList: TArray<string>): Boolean;
var
  VItem: string;
begin
  Result := False;
  for VItem in pList do
    if SameText(VItem, pName) then
      Exit(True);
end;

function LastPart(const pRef: string): string;
begin
  Result := pRef.Substring(pRef.LastIndexOf('.') + 1);
end;

{ A SQL text without strings, quoted names and comments. }
function BareSql(const pSql: string): string;
begin
  Result := TRegEx.Replace(pSql, '''[^'']*''|"[^"]*"|/\*.*?\*/|--[^\r\n]*', ' ', [roSingleLine]);
end;

{ The twin of DfmWritePlan.SourceOf (the rules of DfmReadPlan). }
function SourceOfDataset(const pDataset: TDfmrDataset): TLookupDatasetSource;
begin
  Result := Default(TLookupDatasetSource);
  Result.HasSql := (pDataset.TableName = '') and (pDataset.Sql <> '');
  if Result.HasSql then
    Result.Sql := ReadSelectSource(pDataset.Sql);
  if pDataset.UpdateTableName <> '' then
    Result.TableName := CleanTableName(pDataset.UpdateTableName)
  else if pDataset.TableName <> '' then
    Result.TableName := CleanTableName(pDataset.TableName)
  else if not Result.HasSql then
    Result.Reason := 'no TableName and no SQL in the DFM'
  else if Result.Sql.Reason <> '' then
    Result.Reason := Result.Sql.Reason
  else if Length(Result.Sql.Tables) = 1 then
    Result.TableName := Result.Sql.Tables[0].Name
  else
    Result.Reason := Format('the SQL reads %d tables', [Length(Result.Sql.Tables)]);
end;

{ ---- the DFM test (spec 3.1) ---- }

{ What the properties of one DFM block say: master link, filter, row limits, Active. }
procedure BlockTest(pDoc: TDfmDocument; pObject: Integer; var pEvidence: TArray<TLookupEvidence>; var pOpened: TLookupOpened);
var
  VProp, VText: string;
begin
  for VProp in MASTER_PROPS do
    if pDoc.TryProp(pObject, VProp, VText) then
      pEvidence := pEvidence + [Ev('dfm', 'is bound to a master (' + VProp + ')', True)];
  if pDoc.TryProp(pObject, 'Filtered', VText) and SameText(VText, 'True') then
    pEvidence := pEvidence + [Ev('dfm', 'is filtered (Filtered = True)', True)];
  if pDoc.TryProp(pObject, 'OnFilterRecord', VText) then
    pEvidence := pEvidence + [Ev('dfm', 'has OnFilterRecord (' + VText + ')', True)];
  for VProp in RECS_PROPS do
    if pDoc.TryProp(pObject, VProp, VText) and (StrToIntDef(VText, 0) > 0) then
      pEvidence := pEvidence + [Ev('dfm', 'has ' + VProp + ' = ' + VText, True)];
  if pDoc.TryProp(pObject, 'Active', VText) and SameText(VText, 'True') then
    pOpened := opYes;
end;

{ What the SELECT (or the missing one) says about the rows of the dataset's table. }
procedure SqlTest(const pDataset: TDfmrDataset; const pSource: TLookupDatasetSource; var pEvidence: TArray<TLookupEvidence>);
var
  VBare: string;
  VMatch: TMatch;
begin
  if not pSource.HasSql then
  begin
    if (pDataset.TableName = '') and (pDataset.UpdateTableName = '') then
      pEvidence := pEvidence + [Ev('dfm', 'has no SELECT in the DFM: its rows are set in code', False)];
    Exit;
  end;
  VBare := BareSql(pDataset.Sql);
  if TRegEx.IsMatch(VBare, ':\s*[A-Za-z_]') then
    pEvidence := pEvidence + [Ev('dfm', 'has SQL parameters', True)];
  if TRegEx.IsMatch(VBare, '[&!]\s*[A-Za-z_]') then
    pEvidence := pEvidence + [Ev('dfm', 'has SQL macros', False)]
  else if pSource.Sql.Reason <> '' then
    pEvidence := pEvidence + [Ev('dfm', 'has a SELECT that is not understood: ' + pSource.Sql.Reason, False)]
  else if (Length(pSource.Sql.Tables) <> 1) or not SameText(pSource.Sql.Tables[0].Name, pSource.TableName) then
    pEvidence := pEvidence + [Ev('dfm', 'has a SELECT that does not read ' + pSource.TableName + ' alone', False)];
  VMatch := TRegEx.Match(VBare, '\b(WHERE|HAVING|FIRST|SKIP|ROWS|FETCH|OFFSET)\b', [roIgnoreCase]);
  if VMatch.Success then
    pEvidence := pEvidence + [Ev('dfm', 'has a SELECT that may not return all rows (' + UpperCase(VMatch.Value) + ')', True)];
end;

function FindBlock(pDoc: TDfmDocument; const pName: string): Integer;
begin
  for Result := 1 to Length(pDoc.Objects) - 1 do
    if SameText(pDoc.Objects[Result].Name, pName) then
      Exit;
  Result := -1;
end;

function LoadForm(const pFile: string): TDfmrForm;
begin
  Result := LoadDfmForm(pFile);
end;

{ An inherited dataset: the properties of every ancestor block are tested too, and the SELECT is the merged one. }
procedure AncestorTest(const pFile: string; const pForm: TDfmrForm; var pDataset: TDfmrDataset;
  var pEvidence: TArray<TLookupEvidence>; var pOpened: TLookupOpened);
var
  VAncestry: IDfmrAncestry;
  VMerged: TDfmrDataset;
  VFile, VNext: string;
  VDoc: TDfmDocument;
  VDepth, VBlock: Integer;
begin
  VAncestry := NewDfmrAncestry(LoadForm, NewDfmrModuleFinder);
  VFile := pFile;
  VDepth := 0;
  repeat
    VNext := VAncestry.AncestorFile(VFile);
    if VNext = '' then
    begin
      if VDepth = 0 then
        pEvidence := pEvidence + [Ev('dfm', 'an ancestor DFM is not readable: ' + string.Join('; ', VAncestry.Notes), False)];
      Break;
    end;
    VDoc := TDfmDocument.Create(TFile.ReadAllBytes(VNext), ExtractFileName(VNext));
    try
      VBlock := FindBlock(VDoc, pDataset.Name);
      if VBlock > 0 then
        BlockTest(VDoc, VBlock, pEvidence, pOpened);
      if (VBlock > 0) and (VDoc.Objects[VBlock].Kind = OBJECT_KIND) then
        Break;
    finally
      VDoc.Free;
    end;
    VFile := VNext;
    Inc(VDepth);
  until VDepth >= MAX_ANCESTORS;
  if VAncestry.FindDataset(pForm, pDataset.Name, VMerged) then
    pDataset := VMerged;
end;

{ Every dataset of one DFM as a candidate of its own table, with the DFM test done. }
function ScanDfmFile(const pFile, pPrefix: string; pTopOrigin: TLookupOrigin; out pNotes: TArray<string>): TArray<TLookupCandidate>;
var
  VForm: TDfmrForm;
  VDoc: TDfmDocument;
  VDataset: TDfmrDataset;
  VCand: TLookupCandidate;
  VNext, VParent: Integer;
begin
  Result := nil;
  pNotes := nil;
  VDoc := nil;
  try
    try
      VForm := LoadDfmForm(pFile);
      VDoc := TDfmDocument.Create(TFile.ReadAllBytes(pFile), ExtractFileName(pFile));
      VNext := 1;
      for VDataset in VForm.Datasets do
      begin
        while (VNext < Length(VDoc.Objects)) and not (SameText(VDoc.Objects[VNext].Name, VDataset.Name)
          and SameText(VDoc.Objects[VNext].ObjClass, VDataset.DatasetClass)) do
          Inc(VNext);
        if VNext >= Length(VDoc.Objects) then
        begin
          pNotes := pNotes + [ExtractFileName(pFile) + ': the two DFM readers disagree about ' + VDataset.Name];
          Break;
        end;
        VParent := VDoc.Objects[VNext].Parent;
        VCand := Default(TLookupCandidate);
        VCand.RefName := pPrefix + (if VParent > 0 then VDoc.Objects[VParent].Name + '.' else '') + VDataset.Name;
        VCand.ComponentClass := VDataset.DatasetClass;
        VCand.OwnerFile := pFile;
        VCand.Origin := if VParent > 0 then loFrame else pTopOrigin;
        VCand.Wiring := lwDfm;
        VCand.Opened := opUnknown;
        VCand.Dataset := VDataset;
        BlockTest(VDoc, VNext, VCand.Reasons, VCand.Opened);
        if VDataset.ObjKind <> OBJECT_KIND then
        begin
          if VCand.Origin = loSameForm then
            VCand.Origin := loInherited;
          AncestorTest(pFile, VForm, VCand.Dataset, VCand.Reasons, VCand.Opened);
        end;
        VCand.Source := SourceOfDataset(VCand.Dataset);
        VCand.TableName := VCand.Source.TableName;
        SqlTest(VCand.Dataset, VCand.Source, VCand.Reasons);
        Result := Result + [VCand];
        Inc(VNext);
      end;
    except
      on E: Exception do
        pNotes := pNotes + ['lookup datasets: ' + ExtractFileName(pFile) + ': ' + E.Message];
    end;
  finally
    VDoc.Free;
  end;
end;

function AncestorFiles(const pFormFile: string): TArray<string>; forward;

{ True when the scan is still valid: the file and every ancestor DFM it read have the age they had then. }
function ScanIsCurrent(const pScan: TScanned; const pAge: TDateTime): Boolean;
var
  VI: Integer;
  VAge: TDateTime;
begin
  Result := pScan.Age = pAge;  // dl:ok float-equality-comparison@efc1 -- REVIEWED 2026-12-01 INT-3: both ages are the FileAge stamp of the same file; equality means the stamp is unchanged, an exact identity test, not arithmetic
  for VI := 0 to High(pScan.Ancestors) do
    if Result and not (FileAge(pScan.Ancestors[VI], VAge) and (VAge = pScan.AncestorAges[VI])) then  // dl:ok float-equality-comparison@f004 -- REVIEWED 2026-12-01 INT-3: FileAge stamp identity of an ancestor form, exact by design
      Result := False;
end;

{ ScanDfmFile, once per file, file age and ancestor ages. }
function ScanDfm(const pFile, pPrefix: string; pTopOrigin: TLookupOrigin; var pWarnings: TArray<string>): TArray<TLookupCandidate>;
var
  VKey: string;
  VScan: TScanned;
  VAge: TDateTime;
  VI: Integer;
begin
  VKey := UpperCase(ExpandFileName(pFile)) + '|' + UpperCase(pPrefix) + '|' + IntToStr(Ord(pTopOrigin));
  if not FileAge(pFile, VAge) then
  begin
    pWarnings := pWarnings + ['lookup datasets: ' + pFile + ' is missing'];
    Exit(nil);
  end;
  if not (GScans.TryGetValue(VKey, VScan) and ScanIsCurrent(VScan, VAge)) then
  begin
    VScan.Age := VAge;
    VScan.Candidates := ScanDfmFile(pFile, pPrefix, pTopOrigin, VScan.Notes);
    VScan.Ancestors := AncestorFiles(pFile);
    SetLength(VScan.AncestorAges, Length(VScan.Ancestors));
    for VI := 0 to High(VScan.Ancestors) do
      if not FileAge(VScan.Ancestors[VI], VScan.AncestorAges[VI]) then
        VScan.AncestorAges[VI] := 0;
    GScans.AddOrSetValue(VKey, VScan);
  end;
  pWarnings := pWarnings + VScan.Notes;
  Result := Copy(VScan.Candidates);
  for VI := 0 to High(Result) do
    Result[VI].Reasons := Copy(Result[VI].Reasons);
end;

{ ---- the code proof (spec 3.2) ---- }

function IsSafe(const pMember: string; const pSettings: TLookupSettings): Boolean;
begin
  Result := (InList(pMember, SAFE_MEMBERS) or InList(pMember, pSettings.SafeMembers))
    and not InList(pMember, pSettings.UnsafeMembers);
end;

{ 1.63 X6-3: the SQL a mention's statement sets in code, tested like a DFM SELECT (spec 3.1); False = it passes. }
function CodeSqlDoubt(const pMention: TLookupMention; const pKind, pPrefix, pTable: string;
  out pEvidence: TLookupEvidence): Boolean;
var
  VDataset: TDfmrDataset;
  VSource: TLookupDatasetSource;
  VFound: TArray<TLookupEvidence>;
  VItem: TLookupEvidence;
begin
  pEvidence := Default(TLookupEvidence);
  VDataset := Default(TDfmrDataset);
  VDataset.Sql := pMention.CodeSql;
  VSource := SourceOfDataset(VDataset);
  VFound := nil;
  if (VSource.TableName <> '') and not SameText(VSource.TableName, pTable) then
    VFound := [Ev(pKind, 'the SQL set in code reads ' + VSource.TableName + ', not ' + pTable, False)]
  else
  begin
    VSource.TableName := pTable;
    SqlTest(VDataset, VSource, VFound);
  end;
  Result := Length(VFound) > 0;
  if not Result then
    Exit;
  pEvidence := VFound[0];
  for VItem in VFound do
    if VItem.Filtered then
    begin
      pEvidence := VItem;
      Break;
    end;
  pEvidence := Ev(pKind, pPrefix + 'SQL set in code ' + pEvidence.Text.Replace(' in the DFM', ''), pEvidence.Filtered,
    pMention.FileName, pMention.Line);
end;

{ The verdict on one mention; False = it passes. pLoader: '' = the holder is no code-created one; else it is filled by a
  loader -- its bare name, or LOADER_UNNAMED -- and its one creating write, LoadFromStream / EmptyDataSet / CachedUpdates
  and passing the field to that loader are its load. }
function Classify(const pMention: TLookupMention; const pKind, pPrefix, pTable: string; const pSettings: TLookupSettings;
  const pLoader: string; out pEvidence: TLookupEvidence): Boolean;
begin
  pEvidence := Default(TLookupEvidence);
  Result := True;
  if pMention.Member <> '' then
  begin
    if IsSafe(pMention.Member, pSettings) then
    begin
      Result := SameText(pMention.Member, 'Open') and (pMention.ArgCount > 0);
      pEvidence := Ev(pKind, pPrefix + 'Open with an argument (replaces the SQL)', False, pMention.FileName, pMention.Line);
    end
    else if InList(pMention.Member, FILTER_MEMBERS) and not InList(pMention.Member, pSettings.SafeMembers) then
    begin
      { 1.63 X6-1: reading a filter value (`if X.Filtered then`) changes no rows }
      Result := not (InList(pMention.Member, READ_SAFE_MEMBERS) and SameText(pMention.Access, ACCESS_READ));
      if Result then
        pEvidence := Ev(pKind, pPrefix + pMention.Member, True, pMention.FileName, pMention.Line);
    end
    else if (pLoader <> '') and InList(pMention.Member, LOADER_MEMBERS) then
      Result := False
    else if SameText(pMention.Member, 'SQL') and pMention.CodeSqlKnown then
      Result := CodeSqlDoubt(pMention, pKind, pPrefix, pTable, pEvidence)
    else
      pEvidence := Ev(pKind, pPrefix + pMention.Member, False, pMention.FileName, pMention.Line);
  end
  else if InList(pMention.Context, PASS_CONTEXTS) then
    Result := False
  else if (pLoader <> '') and ((pMention.Context = ASSIGN_CONTEXT) or SameText(pMention.Context, 'arg:' + pLoader)) then
    Result := False
  else
    pEvidence := Ev(if pKind = 'member' then 'escape' else pKind, pPrefix + 'escapes'
      + (if pMention.Context <> '' then ' (' + pMention.Context + ')' else ''), False, pMention.FileName, pMention.Line);
end;

procedure CodeProof(var pCand: TLookupCandidate; const pOptions: TLookupOptions; const pLoader: string);
var
  VFacts: ILookupFacts;
  VMention: TLookupMention;
  VEvidence: TLookupEvidence;
  VHandler, VComponent: string;
  VOpened: Boolean;
begin
  VFacts := pOptions.Facts;
  if (VFacts = nil) or not VFacts.HasIndex then
  begin
    pCand.DfmOnly := pCand.Origin <> loCodeCreated;
    Exit;
  end;
  VComponent := LastPart(pCand.RefName);
  if pCand.Origin <> loCodeCreated then
    pCand.FieldQName := VFacts.FieldOfComponent(pCand.OwnerFile, VComponent);
  VOpened := False;
  if pCand.FieldQName = '' then
    pCand.Reasons := pCand.Reasons + [Ev('member', 'the index has no field for ' + VComponent + ': its code was not searched', False)]
  else
    for VMention in VFacts.Mentions(pCand.FieldQName) do
    begin
      VOpened := VOpened or InList(VMention.Member, OPEN_MEMBERS);
      if Classify(VMention, 'member', '', pCand.TableName, pOptions.Settings, pLoader, VEvidence) then
        pCand.Reasons := pCand.Reasons + [VEvidence];
    end;
  if pCand.Origin <> loCodeCreated then
  begin
    for VHandler in VFacts.EventHandlers(pCand.OwnerFile, VComponent) do
      for VMention in VFacts.HandlerMentions(VHandler) do
        if Classify(VMention, 'event', VHandler + ' ', pCand.TableName, pOptions.Settings, '', VEvidence) then
          pCand.Reasons := pCand.Reasons + [VEvidence];
    for VMention in VFacts.UnresolvedMentions(VComponent) do
      pCand.Reasons := pCand.Reasons + [if SameText(VMention.Context, 'arg:FindComponent') then
        Ev('find', 'FindComponent(''' + VComponent + ''')', False, VMention.FileName, VMention.Line)
        else Ev('unresolved', 'unresolved mention' + (if VMention.Member <> '' then ' (' + VMention.Member + ')' else ''),
        False, VMention.FileName, VMention.Line)];
    if VFacts.IsStale(pCand.OwnerFile) then
      pCand.Reasons := pCand.Reasons + [Ev('stale', 'index is older than ' + ExtractFileName(pCand.OwnerFile), False)];
  end;
  if VOpened then
    pCand.Opened := opYes
  else if pCand.Opened = opUnknown then
    pCand.Opened := opNo;
end;

function ProofOf(const pReasons: TArray<TLookupEvidence>): TLookupProof;
var
  VEvidence: TLookupEvidence;
begin
  Result := lpProved;
  for VEvidence in pReasons do
    if VEvidence.Filtered then
      Exit(lpFiltered)
    else
      Result := lpRanked;
end;

function EvidenceText(const pEvidence: TLookupEvidence): string;
begin
  Result := if pEvidence.FileName <> '' then Format('%s:%d %s', [ExtractFileName(pEvidence.FileName), pEvidence.Line,
    pEvidence.Text]) else pEvidence.Text;
end;

{ The first reason of a candidate, filtered ones first. }
function FirstReason(const pCand: TLookupCandidate): string;
var
  VEvidence: TLookupEvidence;
begin
  for VEvidence in pCand.Reasons do
    if VEvidence.Filtered then
      Exit(EvidenceText(VEvidence));
  Result := if Length(pCand.Reasons) > 0 then EvidenceText(pCand.Reasons[0]) else '';
end;

{ ---- the search (spec 2) ---- }

procedure ModuleReach(var pCand: TLookupCandidate; const pModule: TLookupModule);
begin
  if not SameText(pModule.GlobalVar, pModule.RootName) then
    pCand.Reasons := pCand.Reasons + [Ev('reach', 'the data module ' + pModule.UnitName + ' declares no global variable '
      + pModule.RootName + ': the name may not resolve when the form loads', False)]
  else if pModule.CreateSites > 0 then
    pCand.Reasons := pCand.Reasons + [Ev('reach', Format('the data module is created in code (%d sites): its name may not '
      + 'resolve when the form loads', [pModule.CreateSites]), False)]
  else if pModule.CreateSites < 0 then
    pCand.Reasons := pCand.Reasons + [Ev('reach', 'the construction sites of the data module are not known', False)];
end;

{ Does the unit text name a unit (the 1.61 same-folder rule without an index)? }
function UnitMentions(const pUnitText, pUnitName: string): Boolean;
begin
  Result := (pUnitText <> '') and TRegEx.IsMatch(pUnitText, '\b' + TRegEx.Escape(LastPart(pUnitName)) + '\b', [roIgnoreCase]);
end;

function ReadText(const pFile: string): string;
begin
  Result := if FileExists(pFile) then TFile.ReadAllText(pFile) else '';
end;

{ The DFMs of the ancestor chain of a form (they are the form itself at run time, never a module of it). }
function AncestorFiles(const pFormFile: string): TArray<string>;
var
  VAncestry: IDfmrAncestry;
  VFile: string;
  VDepth: Integer;
begin
  Result := nil;
  VAncestry := NewDfmrAncestry(LoadForm, NewDfmrModuleFinder);
  VFile := VAncestry.AncestorFile(pFormFile);
  VDepth := 0;
  while (VFile <> '') and (VDepth < MAX_ANCESTORS) do
  begin
    Result := Result + [ExpandFileName(VFile)];
    VFile := VAncestry.AncestorFile(VFile);
    Inc(VDepth);
  end;
end;

{ The datasets of the data modules a form can reach: every data module of the project (index), or the DFMs of the
  form's folder that its unit names (no index, the 1.61 rule). }
function ModuleCandidates(const pFormFile: string; const pOptions: TLookupOptions; pAllKinds: Boolean;
  var pWarnings: TArray<string>): TArray<TLookupCandidate>;
var
  VModule: TLookupModule;
  VCands: TArray<TLookupCandidate>;
  VOrigin: TLookupOrigin;
  VFile, VUnitText, VUnitFile: string;
  VAncestors: TArray<string>;
  VI, VFormOrdinal: Integer;
begin
  Result := nil;
  VUnitFile := ChangeFileExt(pFormFile, PAS_EXT);
  if pOptions.Facts.HasIndex then
  begin
    VFormOrdinal := NO_CHOICE;
    for VModule in pOptions.Facts.Modules do
      if (pFormFile <> '') and SameText(ExpandFileName(VModule.DfmFile), ExpandFileName(pFormFile)) then
        VFormOrdinal := VModule.DprOrdinal;
    for VModule in pOptions.Facts.Modules do
    begin
      if ((not pAllKinds) and not SameText(VModule.Kind, KIND_DATAMODULE))
        or SameText(ExpandFileName(VModule.DfmFile), ExpandFileName(pFormFile)) then
        Continue;
      VOrigin := if SameText(VModule.Kind, KIND_DATAMODULE) then
          (if (pFormFile <> '') and not pOptions.Facts.UnitUses(VUnitFile, VModule.UnitName) then loModuleNotInUses
           else loModuleInUses)
        else if SameText(VModule.Kind, KIND_FRAME) then loFrame
        else loSameForm;
      VCands := ScanDfm(VModule.DfmFile, VModule.RootName + '.', VOrigin, pWarnings);
      for VI := 0 to High(VCands) do
      begin
        if SameText(VModule.Kind, KIND_DATAMODULE) then
        begin
          ModuleReach(VCands[VI], VModule);
          { K5 (X6-4): the .dpr creates the data module before the form }
          VCands[VI].LoadOrder := if (VModule.DprOrdinal >= 0) and (VFormOrdinal >= 0)
            and (VModule.DprOrdinal < VFormOrdinal) then LOAD_BEFORE else LOAD_OTHER;
        end;
        if VOrigin = loModuleNotInUses then
          VCands[VI].NeedsUses := VModule.UnitName;
      end;
      Result := Result + VCands;
    end;
    Exit;
  end;
  if pFormFile = '' then
    Exit;
  VUnitText := ReadText(VUnitFile);
  if VUnitText = '' then
    Exit;
  VAncestors := AncestorFiles(pFormFile);
  for VFile in TDirectory.GetFiles(ExtractFilePath(pFormFile), '*' + DFM_EXT) do
    if (not SameText(VFile, pFormFile)) and not InList(ExpandFileName(VFile), VAncestors)
      and UnitMentions(VUnitText, TPath.GetFileNameWithoutExtension(VFile)) then
      Result := Result + ScanDfm(VFile, DfmRootName(VFile) + '.', loModuleInUses, pWarnings);
end;

{ O6: code-held datasets loaded with the table (S1). }
function CodeCandidates(const pTable, pUnitName, pFormClass: string; const pOptions: TLookupOptions;
  var pWarnings: TArray<string>): TArray<TLookupCandidate>;
var
  VLoad: TLookupLoadCall;
  VCand: TLookupCandidate;
  VPrefix: string;
begin
  Result := nil;
  if not pOptions.Facts.HasIndex then
    Exit;
  VPrefix := if pFormClass <> '' then pUnitName + '.' + pFormClass + '.' else '';
  for VLoad in pOptions.Facts.CodeDatasets(pTable) do
  begin
    if Length(pOptions.Facts.FieldWrites(VLoad.FieldQName)) <> 1 then
    begin
      pWarnings := pWarnings + [Format('code-created %s, table not proved: not exactly one write to the field', [VLoad.FieldQName])];
      Continue;
    end;
    VCand := Default(TLookupCandidate);
    VCand.FieldQName := VLoad.FieldQName;
    VCand.OwnerFile := VLoad.FileName;
    VCand.TableName := pTable;
    VCand.Origin := loCodeCreated;
    VCand.Wiring := lwCode;
    VCand.Opened := opYes;
    VCand.Source.TableName := pTable;
    if (VPrefix <> '') and StartsText(VPrefix, VLoad.FieldQName) then
      VCand.RefName := VLoad.FieldQName.Substring(Length(VPrefix))
    else
      VCand.Reasons := VCand.Reasons + [Ev('reach', 'no path from the form to ' + VLoad.FieldQName, False)];
    if VLoad.RolesGuessed then
      VCand.Reasons := VCand.Reasons + [Ev('loader', 'loader roles are guessed: name it in fieldrepo.lookup.loaders', False,
        VLoad.FileName, VLoad.Line)];
    if not VLoad.WhereKnown then
      VCand.Reasons := VCand.Reasons + [Ev('loader', 'the where argument is not known', False, VLoad.FileName, VLoad.Line)]
    else if not VLoad.WhereIsEmptyLiteral then
      VCand.Reasons := VCand.Reasons + [Ev('loader', 'loads with a where argument', True, VLoad.FileName, VLoad.Line)];
    CodeProof(VCand, pOptions, if VLoad.Loader <> '' then VLoad.Loader else LOADER_UNNAMED);
    Result := Result + [VCand];
  end;
end;

{ ---- ranking (spec 4) ---- }

function OpenedRank(pOpened: TLookupOpened): Integer;
begin
  Result := if pOpened = opYes then 0 else if pOpened = opUnknown then 1 else 2;
end;

{ K1-K5 (K5 since 1.63: the .dpr's CreateForm order, LoadOrder); 0 = equal. }
function CompareKeys(const pA, pB: TLookupCandidate): Integer;
begin
  Result := Ord(pA.Proof) - Ord(pB.Proof);
  if Result = 0 then
    Result := Ord(pB.IsStored) - Ord(pA.IsStored);
  if Result = 0 then
    Result := Ord(pA.Origin) - Ord(pB.Origin);
  if Result = 0 then
    Result := OpenedRank(pA.Opened) - OpenedRank(pB.Opened);
  if Result = 0 then
    Result := pA.LoadOrder - pB.LoadOrder;
end;

procedure SortCandidates(var pCands: TArray<TLookupCandidate>);
begin
  TArray.Sort<TLookupCandidate>(pCands, TComparer<TLookupCandidate>.Construct(
    function(const pA, pB: TLookupCandidate): Integer
    begin
      Result := CompareKeys(pA, pB);
      if Result = 0 then
        Result := CompareText(pA.RefName, pB.RefName);
    end));
end;

{ ---- review (spec 4.1) ---- }

function LookupComponent(const pFormFile, pDataset, pField: string): string;
var
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
begin
  Result := '';
  if (pFormFile = '') or not FileExists(pFormFile) then
    Exit;
  try
    VForm := LoadDfmForm(pFormFile);
  except  // dl:ok try-except-swallowed@0d05 -- REVIEWED 2026-12-01 INT-2A: a form the readers cannot load yields no form facts; the caller already reports the missing facts as a note, so the load error itself adds nothing
    on Exception do
      Exit;
  end;
  for VDataset in VForm.Datasets do
    if SameText(VDataset.Name, pDataset) then
      for VField in VDataset.Fields do
        if SameText(VField.FieldName, pField) then
          Exit(VField.CompName);
end;

function ReviewOf(const pRequest: TLookupRequest; const pOptions: TLookupOptions): TLookupReview;
var
  VComponent, VQName: string;
  VLines: TArray<string>;
  VI: Integer;
begin
  Result := Default(TLookupReview);
  VComponent := LookupComponent(pRequest.FormFile, pRequest.DatasetName, pRequest.FieldName);
  if VComponent = '' then
    Exit;
  VQName := if pOptions.Facts.HasIndex then pOptions.Facts.FieldOfComponent(pRequest.FormFile, VComponent) else '';
  if not ((VQName <> '') and pOptions.Facts.FieldDeclaration(VQName, Result.UnitFile, Result.Line)) then
  begin
    Result.UnitFile := ChangeFileExt(pRequest.FormFile, PAS_EXT);
    Result.Line := 0;
    if FileExists(Result.UnitFile) then
    begin
      VLines := TFile.ReadAllLines(Result.UnitFile);
      for VI := 0 to High(VLines) do
        if TRegEx.IsMatch(VLines[VI], '^\s*' + TRegEx.Escape(VComponent) + '\s*:', [roIgnoreCase]) then
        begin
          Result.Line := VI + 1;
          Break;
        end;
    end;
    if Result.Line = 0 then
    begin
      Result.UnitFile := '';
      Exit;
    end;
  end;
  VLines := if FileExists(Result.UnitFile) then TFile.ReadAllLines(Result.UnitFile) else nil;
  Result.Accepted := pOptions.Facts.HasReviewMarker(Result.UnitFile, Result.Line, RULE_ID)
    or ((Result.Line <= Length(VLines)) and TRegEx.IsMatch(VLines[Result.Line - 1], '\bdl:ok\b[^\r\n]*\b' + RULE_ID + '\b'));
  if (not Result.Accepted) and (Result.Line <= Length(VLines)) then
    Result.MarkerText := Format('// dl:ok %s@%s -- REVIEWED %s: <why this lookup may show some rows only>',
      [RULE_ID, ExpectedHash(VLines, RULE_ID, Result.Line, NO_METRIC), FormatDateTime('yyyy-mm-dd', Date)]);
end;

{ ---- the resolution ---- }

function DefaultFallback(const pSettings: TLookupSettings): TLookupFallback;
begin
  Result := Default(TLookupFallback);
  Result.Tier := pSettings.Tier;
  case pSettings.Tier of
    1, 2:  // dl:ok case-magic-numbers@93b1 -- REVIEWED 2026-12-01 INT-2A: 1, 2 and 3 are the documented values of the fieldrepo.lookup.tier setting (spec 2.1), not arbitrary numbers
      Result.Kind := pSettings.LocalComponent;
    3:  // dl:ok case-magic-numbers@d94a -- REVIEWED 2026-12-01 INT-2A: 3 is the documented tier-3 value of the fieldrepo.lookup.tier setting (spec 2.1)
      Result.Kind := 'layer';
  else
    Result.Kind := 'none';
  end;
  Result.Reason := if pSettings.Tier = 0 then
    'set fieldrepo.lookup.tier (1, 2 or 3) in drag-lint-project.json to generate a lookup source'
    else Format('the tier %d generator is not available in this run', [pSettings.Tier]);
end;

function IndexOfRef(const pCands: TArray<TLookupCandidate>; const pRef: string): Integer;
var
  VI, VHits: Integer;
begin
  for Result := 0 to High(pCands) do
    if SameText(pCands[Result].RefName, pRef) then
      Exit;
  Result := NO_CHOICE;
  VHits := 0;
  if not pRef.Contains('.') then
    for VI := 0 to High(pCands) do
      if EndsText('.' + pRef, pCands[VI].RefName) then
      begin
        Inc(VHits);
        Result := VI;
      end;
  if VHits > 1 then
    Result := NO_CHOICE;
end;

function OriginReason(const pCand: TLookupCandidate): string;
begin
  case pCand.Origin of
    loModuleNotInUses:
      Result := Format('%s is in a data module the form unit does not use: adds %s to its uses', [pCand.RefName, pCand.NeedsUses]);
    loFrame:
      Result := Format('%s is inside a frame', [pCand.RefName]);
    loCodeCreated:
      Result := Format('%s is created in code: wired in code', [pCand.FieldQName]);
  else
    Result := '';
  end;
end;

{ 1.63 REVFIX A (owner default RANKED): a dataset nothing opens (Opened = opNo: not Active in the DFM, no
  opening mention in the indexed code) proves nothing about the rows the lookup will see -- PROVED drops to
  RANKED, unchecked, reason "never opened". A dynamic open the index cannot see is the reason it stays a
  candidate at all. }
procedure Choose(var pResult: TLookupResolution; pIndex: Integer; pStatus: TLookupStatus; const pReason: string);
const
  NEVER_OPENED = 'never opened';
var
  VCand: TLookupCandidate;
  VStatus: TLookupStatus;
begin
  VCand := pResult.Candidates[pIndex];
  VStatus := pStatus;
  pResult.Chosen := pIndex;
  pResult.Reason := pReason;
  if (VStatus = lsProved) and (VCand.Opened = opNo) then
  begin
    VStatus := lsRanked;
    pResult.Reason := if pReason = '' then NEVER_OPENED else pReason + '; ' + NEVER_OPENED;
  end;
  pResult.Status := VStatus;
  pResult.Checked := VStatus in [lsProved, lsAccepted];
  if VCand.DfmOnly then
    pResult.Warnings := pResult.Warnings + ['code was not searched: pass --project'];
  if VCand.Opened = opNo then
    pResult.Warnings := pResult.Warnings + [Format('%s is never opened in the indexed code', [VCand.RefName])];
end;

{ The owner's choice (current dataset, or LOOKUP_DATASET): it stays, whatever else exists. }
procedure ChooseNamed(var pResult: TLookupResolution; pIndex: Integer);
var
  VCand: TLookupCandidate;
begin
  VCand := pResult.Candidates[pIndex];
  case VCand.Proof of
    lpProved:
      Choose(pResult, pIndex, if OriginReason(VCand) = '' then lsProved else lsRanked, OriginReason(VCand));
    lpAccepted:
      Choose(pResult, pIndex, lsAccepted, '');
  else
    Choose(pResult, pIndex, lsRanked, FirstReason(VCand));
    pResult.Warnings := pResult.Warnings + [Format('filtered lookup: %s %s; accept with dl:ok %s%s', [VCand.RefName,
      FirstReason(VCand), RULE_ID, if pResult.Review.UnitFile <> '' then Format(' on %s:%d', [ExtractFileName(
      pResult.Review.UnitFile), pResult.Review.Line]) else ' (the field has no declaration: it cannot be accepted)'])];
  end;
end;

function FilteredList(const pCands: TArray<TLookupCandidate>): string;
var
  VCand: TLookupCandidate;
  VParts: TArray<string>;
begin
  VParts := nil;
  for VCand in pCands do
    VParts := VParts + [VCand.RefName + ' ' + FirstReason(VCand)];
  Result := if Length(VParts) > 0 then ' (' + string.Join(', ', VParts) + ')' else '';
end;

procedure NoHolder(var pResult: TLookupResolution; const pTable: string);
begin
  pResult.Chosen := NO_CHOICE;
  pResult.Checked := False;
  if pResult.Fallback.Available then
  begin
    pResult.Status := lsLayer;
    pResult.Reason := Format('no dataset holds %s unfiltered: the tier %d fallback supplies it', [pTable, pResult.Fallback.Tier]);
  end
  else
  begin
    pResult.Status := lsBlocked;
    pResult.Reason := Format('no dataset of the form, its ancestors, its frames or the project''s data modules holds %s '
      + 'unfiltered%s; %s', [pTable, FilteredList(pResult.Candidates), pResult.Fallback.Reason]);
  end;
end;

function ResolveLookupSource(const pRequest: TLookupRequest; const pOptions: TLookupOptions): TLookupResolution;  // dl:ok cyclomatic-complexity@773d -- REVIEWED 2026-12-01 INT-2A: one ordered resolution pipeline (spec 2.1-2.3) whose branches are the spec rows; splitting it would scatter the order the spec fixes // dl:ok too-many-exit-points@7f1a -- REVIEWED 2026-12-01 INT-2A: the guard-clause exits are the early verdicts of that pipeline
var
  VOptions: TLookupOptions;
  VAll, VCands: TArray<TLookupCandidate>;
  VCand: TLookupCandidate;
  VForm: TDfmrForm;
  VI, VCurrent, VBest, VSecond: Integer;
  VFormClass, VUnitName, VQName: string;
begin
  VOptions := pOptions;
  if VOptions.Facts = nil then
    VOptions.Facts := TNoLookupFacts.Create;
  Result := Default(TLookupResolution);
  Result.Request := pRequest;
  Result.Chosen := NO_CHOICE;
  Result.Warnings := Copy(VOptions.Settings.Warnings);
  Result.IndexNote := VOptions.Facts.IndexNote;
  Result.Fallback := if Assigned(VOptions.Fallback) then VOptions.Fallback(pRequest) else DefaultFallback(VOptions.Settings);
  Result.Review := ReviewOf(pRequest, VOptions);
  if SameText(pRequest.Stored, '@layer') then
  begin
    NoHolder(Result, pRequest.Table);
    Exit;
  end;
  { the search }
  VAll := nil;
  VFormClass := '';
  if pRequest.FormFile <> '' then
  begin
    for VCand in ScanDfm(pRequest.FormFile, '', loSameForm, Result.Warnings) do
      if VCand.RefName.Contains('.') or not SameText(VCand.RefName, pRequest.DatasetName) then
        VAll := VAll + [VCand];
    try
      VForm := LoadDfmForm(pRequest.FormFile);
      VFormClass := VForm.FormClass;
    except
      on Exception do
        VFormClass := '';
    end;
  end;
  VAll := VAll + ModuleCandidates(pRequest.FormFile, VOptions, False, Result.Warnings);
  { step 0: the current dataset }
  VCurrent := if pRequest.Current <> '' then IndexOfRef(VAll, pRequest.Current) else NO_CHOICE;  // dl:ok index-possibly-out-of-range@24fb -- REVIEWED 2026-12-01 INT 3b:
  if (pRequest.Current <> '') and (VCurrent = NO_CHOICE) then
  begin
    Result.Status := lsBlocked;
    Result.Reason := Format('the current lookup dataset %s is not in the form, an ancestor, a frame it hosts or a data '
      + 'module of the project: its table is not known', [pRequest.Current]);
    Exit;
  end;
  if (VCurrent <> NO_CHOICE) and (VAll[VCurrent].TableName = '') then
  begin
    Result.Status := lsBlocked;
    Result.Reason := Format('the table of the current lookup dataset %s is not known: %s', [pRequest.Current,
      VAll[VCurrent].Source.Reason]);
    Exit;
  end;
  VCands := nil;
  for VI := 0 to High(VAll) do
    if SameText(VAll[VI].TableName, pRequest.Table) then
    begin
      VCand := VAll[VI];
      VCand.IsCurrent := VI = VCurrent;
      VCands := VCands + [VCand];
    end;
  VUnitName := TPath.GetFileNameWithoutExtension(pRequest.FormFile);
  VCands := VCands + CodeCandidates(pRequest.Table, VUnitName, VFormClass, VOptions, Result.Warnings);
  { proof, stored, review }
  for VI := 0 to High(VCands) do
  begin
    if VCands[VI].Origin <> loCodeCreated then
      CodeProof(VCands[VI], VOptions, '');
    VCands[VI].Proof := ProofOf(VCands[VI].Reasons);
  end;
  if StartsText('@code:', pRequest.Stored) then
  begin
    VQName := pRequest.Stored.Substring(Length('@code:'));
    for VI := 0 to High(VCands) do
      VCands[VI].IsStored := SameText(VCands[VI].FieldQName, VQName);
  end
  else if pRequest.Stored <> '' then
  begin
    VI := IndexOfRef(VCands, pRequest.Stored);
    if VI <> NO_CHOICE then
      VCands[VI].IsStored := True
    else
      Result.Warnings := Result.Warnings + [Format('the stored lookup dataset %s is not in %s (not a dataset of it, of a '
        + 'module in the project, or of a frame it hosts)', [pRequest.Stored, ExtractFileName(pRequest.FormFile)])];
  end;
  for VI := 0 to High(VCands) do
    if (VCands[VI].IsStored or VCands[VI].IsCurrent) and (VCands[VI].Proof in [lpRanked, lpFiltered])
      and Result.Review.Accepted then
      VCands[VI].Proof := lpAccepted;
  SortCandidates(VCands);
  Result.Candidates := VCands;
  { step 0 / the owner's name }
  for VI := 0 to High(VCands) do
    if VCands[VI].IsCurrent then
    begin
      ChooseNamed(Result, VI);
      Exit;
    end;
  for VI := 0 to High(VCands) do
    if VCands[VI].IsStored then
    begin
      ChooseNamed(Result, VI);
      Exit;
    end;
  { steps 1 and 2 }
  VBest := NO_CHOICE;
  VSecond := NO_CHOICE;
  for VI := 0 to High(VCands) do
    if VCands[VI].Proof <> lpFiltered then
      if VBest = NO_CHOICE then
        VBest := VI
      else if VSecond = NO_CHOICE then
        VSecond := VI;
  if VBest = NO_CHOICE then
  begin
    NoHolder(Result, pRequest.Table);
    Exit;
  end;
  if VCands[VBest].Proof <> lpProved then
    Choose(Result, VBest, lsRanked, FirstReason(VCands[VBest]))
  else if (VSecond <> NO_CHOICE) and (CompareKeys(VCands[VBest], VCands[VSecond]) = 0) then
    Choose(Result, VBest, lsRanked, Format('2 equal candidates: %s, %s', [VCands[VBest].RefName, VCands[VSecond].RefName]))
  else if OriginReason(VCands[VBest]) <> '' then
    Choose(Result, VBest, lsRanked, OriginReason(VCands[VBest]))
  else
    Choose(Result, VBest, lsProved, '');
end;

function HoldersOfTable(const pTable: string; const pOptions: TLookupOptions): TArray<TLookupCandidate>;
var
  VAll: TArray<TLookupCandidate>;
  VCand: TLookupCandidate;
  VWarnings: TArray<string>;
  VI: Integer;
begin
  Result := nil;
  if (pOptions.Facts = nil) or not pOptions.Facts.HasIndex then
    Exit;
  VWarnings := nil;
  VAll := ModuleCandidates('', pOptions, True, VWarnings);
  for VCand in VAll do
    if SameText(VCand.TableName, pTable) then
      Result := Result + [VCand];
  Result := Result + CodeCandidates(pTable, '', '', pOptions, VWarnings);
  for VI := 0 to High(Result) do
  begin
    if Result[VI].Origin <> loCodeCreated then
      CodeProof(Result[VI], pOptions, '');
    Result[VI].Proof := ProofOf(Result[VI].Reasons);
  end;
  SortCandidates(Result);
end;

function TableOfRef(const pFormFile, pRefName: string; const pOptions: TLookupOptions; out pReason: string): string;
var
  VOptions: TLookupOptions;
  VAll: TArray<TLookupCandidate>;
  VWarnings: TArray<string>;
  VI: Integer;
begin
  VOptions := pOptions;
  if VOptions.Facts = nil then
    VOptions.Facts := TNoLookupFacts.Create;
  VWarnings := nil;
  VAll := ScanDfm(pFormFile, '', loSameForm, VWarnings); { the form first: both add to VWarnings }
  VAll := VAll + ModuleCandidates(pFormFile, VOptions, False, VWarnings);
  VI := IndexOfRef(VAll, pRefName);
  if VI = NO_CHOICE then
  begin
    pReason := Format('%s is not a dataset of the form, an ancestor, a frame it hosts or a data module of the project',
      [pRefName]);
    Exit('');
  end;
  Result := VAll[VI].TableName;
  pReason := if Result = '' then VAll[VI].Source.Reason else '';
end;

function LookupRouteProof(const pServerUnit, pTable: string): TLookupRoute;
var
  VText: string;
  VStart, VStop: Integer;
  VMatch: TMatch;
begin
  Result := Default(TLookupRoute);
  Result.UnitFile := pServerUnit;
  Result.State := rsUnknown;
  VText := '';
  if not FileExists(pServerUnit) then
    Result.Reason := 'the server unit is not found: ' + pServerUnit
  else
    try
      VText := TFile.ReadAllText(pServerUnit);
    except
      on E: Exception do
        Result.Reason := 'the server unit is not readable: ' + E.Message;
    end;
  VStart := Pos(REGION_BEGIN, VText);
  VStop := if VStart > 0 then Pos(REGION_END, VText, VStart) else 0;
  if Result.Reason <> '' then
    Exit;
  if VStart = 0 then
    Result.Reason := 'the server unit has no region DL-LOOKUP-TABLES'
  else if Pos(REGION_BEGIN, VText, VStart + Length(REGION_BEGIN)) > 0 then
    Result.Reason := 'the server unit has region DL-LOOKUP-TABLES twice'
  else if VStop = 0 then
    Result.Reason := 'region DL-LOOKUP-TABLES has no endregion'
  else
  begin
    for VMatch in TRegEx.Matches(Copy(VText, VStart, VStop - VStart), 'TableName\s*:\s*''([^'']*)''', [roIgnoreCase]) do
      Result.Tables := Result.Tables + [VMatch.Groups[1].Value];
    if Length(Result.Tables) = 0 then
      Result.Reason := 'region DL-LOOKUP-TABLES lists no table'
    else
      Result.State := if InList(pTable, Result.Tables) then rsProved else rsNotServed;
  end;
end;
initialization
  GScans := TDictionary<string, TScanned>.Create;

finalization
  GScans.Free;

end.
