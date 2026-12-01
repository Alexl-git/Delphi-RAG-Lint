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
  TLookupProof = (lpProved, lpAccepted, lpRanked, lpFiltered);
  /// <summary>The outcome of one resolution.</summary>
  TLookupStatus = (lsProved, lsAccepted, lsRanked, lsLayer, lsBlocked);
  /// <summary>Where a candidate holder lives relative to the form.</summary>
  TLookupOrigin = (loSameForm, loInherited, loModuleInUses, loModuleNotInUses, loFrame, loCodeCreated);
  /// <summary>How the lookup is wired: a LookupDataSet DFM item, or a line of code.</summary>
  TLookupWiring = (lwDfm, lwCode);
  /// <summary>Is the holder opened at run time?</summary>
  TLookupOpened = (opUnknown, opYes, opNo);

  /// <summary>One reason with its place; FileName = '' for a DFM-test reason of the component itself.</summary>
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
  /// <remarks>Public twin of the implementation-only TSource of DRagLint.FieldRepo.DfmWritePlan, which this unit
  /// cannot use (DfmWritePlan calls the resolver). LOOKUP-RES may make DfmWritePlan use this one.</remarks>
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
  end;

  /// <summary>One lookup field to resolve.</summary>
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
  TLookupFallbackProbe = reference to function(const pRequest: TLookupRequest): TLookupFallback;

  /// <summary>The file changes of the fallback for one lookup, as the generators plan them; the planner turns each
  /// into one unchecked change and makes the wiring depend on them.</summary>
  /// <remarks>pWireLine: '' for lwDfm, the DL-LOOKUP-WIRE line for lwCode.</remarks>
  TLookupFallbackPlan = reference to function(const pRequest: TLookupRequest; const pFallback: TLookupFallback;
    out pWireLine: string): TArray<TOrmFileChange>;

  /// <summary>Everything a resolution reads besides the request.</summary>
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
/// <returns>The resolution. Scaffold: Status lsBlocked, Chosen -1, Reason 'lookup source resolution is not built
/// yet'.</returns>
/// <remarks>Reads; never writes. Not thread-safe.</remarks>
function ResolveLookupSource(const pRequest: TLookupRequest; const pOptions: TLookupOptions): TLookupResolution;

/// <summary>Every dataset of the project that reads a table.</summary>
/// <param name="pTable">The table name.</param>
/// <param name="pOptions">Facts, settings.</param>
/// <returns>The candidates, ranked. Scaffold: nil.</returns>
function HoldersOfTable(const pTable: string; const pOptions: TLookupOptions): TArray<TLookupCandidate>;

/// <summary>The table a DFM reference reads, for read-dfm's DESTTABLE.</summary>
/// <param name="pFormFile">The form's DFM.</param>
/// <param name="pRefName">The dataset reference as the DFM names it.</param>
/// <param name="pOptions">Facts, settings.</param>
/// <param name="pReason">Why the result is '' when it is.</param>
/// <returns>The table name; '' when not known. Scaffold: '' with a reason.</returns>
function TableOfRef(const pFormFile, pRefName: string; const pOptions: TLookupOptions; out pReason: string): string;

implementation

const
  NOT_BUILT = 'lookup source resolution is not built yet';
  NO_CHOICE = -1;

function ResolveLookupSource(const pRequest: TLookupRequest; const pOptions: TLookupOptions): TLookupResolution;
begin
  Result:= Default(TLookupResolution);
  Result.Request:= pRequest;
  Result.Status:= lsBlocked;
  Result.Chosen:= NO_CHOICE;
  Result.Reason:= NOT_BUILT;
  Result.Warnings:= pOptions.Settings.Warnings;
end;

function HoldersOfTable(const pTable: string; const pOptions: TLookupOptions): TArray<TLookupCandidate>;  // dl:ok unused-parameter@4e07 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= nil;
end;

function TableOfRef(const pFormFile, pRefName: string; const pOptions: TLookupOptions; out pReason: string): string;  // dl:ok unused-parameter@174c -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  pReason:= NOT_BUILT;
  Result:= '';
end;

end.
