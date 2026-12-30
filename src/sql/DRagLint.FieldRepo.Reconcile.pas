unit DRagLint.FieldRepo.Reconcile;

{ drag-lint 1.69 -- lane TT-RECON-ENG: the pure half of `repo reconcile` (spec lanes\v168\TT-RECON-SPEC\SPEC-TT-RECON.txt
  sections 3-5, owner ruling OQ15). Facts in -- every value every DFM source states for a repository field, with the
  source -- rows out: one per field x property with the alternatives, their sources and votes, the current repository
  value, a status and the preselected winner. No I/O: DRagLint.FieldRepo.ReconcileRun reads the DFMs and the repository
  and writes the picks; DRagLint.CLI.RepoReconcile prints. }

interface

uses
  System.SysUtils,
  System.JSON;

const
  /// <summary>TRcFact.Prop of a presence fact: the dataset source has the field (the base of TRcRow.Silent).</summary>
  RC_PRESENT = '#present';
  /// <summary>Prefix of a row property that is one line of DL_FIELDS_INFO.FIELD_PROPS: `FIELD_PROPS:Precision`.</summary>
  RC_FIELD_PROPS_PREFIX = 'FIELD_PROPS:';
  /// <summary>The JSON schema name of the report (CONTRACT.md).</summary>
  RC_SCHEMA = 'reconcile/1';

type
  /// <summary>Kind of a source: a persistent dataset field or a DB grid column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcSourceKind = (rskDataset, rskGrid, rskControl);

  /// <summary>One DFM component that states a value.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcOriginText (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.SourceJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.SourceKey (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.TBuildAlt.Create (DRagLint.FieldRepo.Reconcile.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcSource = record
    /// <summary>Dataset field, grid column, or (2.14) a control: its own caption, its label or layout item, a literal of the
    /// unit.</summary>
    Kind: TRcSourceKind;
    /// <summary>The DFM file (full path).</summary>
    Dfm: string;
    /// <summary>The DFM root object name.</summary>
    Form: string;
    /// <summary>Dataset component (rskDataset) or grid view (rskGrid).</summary>
    Owner: string;
    /// <summary>Field component (rskDataset) or column component (rskGrid).</summary>
    Component: string;
    /// <summary>1-based DFM line of the component; 0 = unknown.</summary>
    Line: Integer;
  end;

  /// <summary>One value one source states for one property of one repository field.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcBuildRows (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.FieldRepo.ReconcileRun.MakeFact (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.FieldRepo.ReconcileRun.RowFacts (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcFact = record
    /// <summary>Repository table (a dataset home `@Form.Dataset` included).</summary>
    TableName: string;
    /// <summary>Repository field.</summary>
    FieldName: string;
    /// <summary>Row property: a DL_FIELDS_INFO column, `FIELD_PROPS:<Name>`, or RC_PRESENT.</summary>
    Prop: string;
    /// <summary>The value as the repository would store it.</summary>
    Value: string;
    /// <summary>Who states it.</summary>
    Source: TRcSource;
  end;

  /// <summary>Property class (spec 3.2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcClassOf (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcClass = (rccPresentation, rccBehaviour, rccFormLocal, rccLookup, rccEvent, rccSchema);

  /// <summary>Row status (spec 4): agree, fill (one value, repository empty), drift (one value, repository differs),
  /// conflict (several values, one preselected), tie (several values, none preselected), schema-drift (STRING_SIZE: not
  /// pickable), form-local (Tag, VISIBLE: never preselected).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcStatusName (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.StatusCountsJson (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcStatus = (rcsAgree, rcsFill, rcsDrift, rcsConflict, rcsTie, rcsSchemaDrift, rcsFormLocal);

  /// <summary>One value offered for a row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.Decide (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.TRcRow.FindAlternative (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.TRcRow.Preselect (DRagLint.FieldRepo.Reconcile.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcAlternative = record
    /// <summary>1-based, stable within one report: votes descending, then value ordinal.</summary>
    Id: Integer;
    /// <summary>The value as stored (the first source's text); '' with IsDefault = the class default.</summary>
    Value: string;
    /// <summary>The class default (--absent-votes): the sources that do not state the property.</summary>
    IsDefault: Boolean;
    /// <summary>Distinct sources that state it (for IsDefault: the silent dataset sources).</summary>
    Votes: Integer;
    /// <summary>Equal to the current repository value after normalisation.</summary>
    IsCurrent: Boolean;
    /// <summary>DISPLAY_LABEL only: equal to the field name (CaptionRule.IsDefaultCaption).</summary>
    IsFieldName: Boolean;
    /// <summary>Every source that states it.</summary>
    Sources: TArray<TRcSource>;
    /// <summary>Events only: unified line diff of this value against the row's reference text; '' = none.</summary>
    Diff: string;
  end;

  /// <summary>What the repository holds for one (field, property).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas) ?, declaration (DRagLint.FieldRepo.ReconcileRun.pas) ?, DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas) ?, DRagLint.FieldRepo.ReconcileRun.TCurrentStore.Current (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcCurrent = record
    /// <summary>The field has a DL_FIELDS_INFO row (a pick can be written).</summary>
    HasRow: Boolean;
    /// <summary>The current value; '' = empty or NULL.</summary>
    Value: string;
    /// <summary>A DL_FIELD_PROVENANCE row exists for the (field, property).</summary>
    HasProvenance: Boolean;
    /// <summary>The value that provenance row recorded.</summary>
    ProvenanceValue: string;
    /// <summary>`<decided_by> <decided_at_utc> <origin_kind>[ <origin>]`; '' = none.</summary>
    Provenance: string;
  end;

  /// <summary>Looks up the current repository value of one (field, property).</summary>
  /// <param name="pTable"><!-- drag-lint:auto type -->const string</param>
  /// <param name="pField"><!-- drag-lint:auto type -->const string</param>
  /// <param name="pProp"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->TRcCurrent</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcBuildRows (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcCurrentFunc = reference to function(const pTable, pField, pProp: string): TRcCurrent;

  /// <summary>One reconcile row: one field x one property.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.Decide (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.DiffBodies (DRagLint.FieldRepo.Reconcile.pas) ?, DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcBuildRows (DRagLint.FieldRepo.Reconcile.pas) ? (+9 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcRow = record
    /// <summary>Repository table.</summary>
    TableName: string;
    /// <summary>Repository field.</summary>
    FieldName: string;
    /// <summary>Row property (DL_FIELDS_INFO column or `FIELD_PROPS:<Name>`).</summary>
    Prop: string;
    /// <summary>Property class.</summary>
    PropClass: TRcClass;
    /// <summary>Status (spec 4).</summary>
    Status: TRcStatus;
    /// <summary>The repository side.</summary>
    Current: TRcCurrent;
    /// <summary>Id of the preselected alternative; 0 = none.</summary>
    PreselectId: Integer;
    /// <summary>Why this status / preselect, in words.</summary>
    Why: string;
    /// <summary>Dataset sources that have the field but do not state the property.</summary>
    Silent: Integer;
    /// <summary>Events: every alternative normalises to the same text.</summary>
    Identical: Boolean;
    /// <summary>The values offered, sorted (TRcAlternative.Id).</summary>
    Alternatives: TArray<TRcAlternative>;
    /// <summary>`TABLE|FIELD|PROPERTY`, the picks-file key.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: TableName + KEY_SEP +
    /// FieldName + KEY_SEP + Prop.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Reconcile.RcPlanHash (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RowJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.ApplyReconcilePicks (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.FieldRepo.ReconcileRun.Resolve (DRagLint.FieldRepo.ReconcileRun.pas) (+1 more)</para>
    /// <para>Reads: TableName, FieldName, Prop</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.FindAlternative"/>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Preselect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Key: string;
    /// <summary>The preselected value; '' when none.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; VAlt.Value.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Reconcile.DiffBodies (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RowJson (DRagLint.FieldRepo.Reconcile.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.Reconcile.TRcRow.FindAlternative</para>
    /// <para>Reads: PreselectId</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.FindAlternative"/>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Key"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Preselect: string;
    /// <summary>The alternative of an id.</summary>
    /// <param name="pId">1-based id.</param>
    /// <param name="pAlt">Receives it.</param>
    /// <returns>False when the row has no such id.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.Reconcile.TRcRow.Preselect (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.Resolve (DRagLint.FieldRepo.ReconcileRun.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: Alternatives</para>
    /// <para>Mutates: pAlt (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Key"/>
    /// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Preselect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindAlternative(pId: Integer; out pAlt: TRcAlternative): Boolean;
  end;

  /// <summary>Options of the rule.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoReconcile.pas), declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcBuildRows (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RuleJson (DRagLint.FieldRepo.Reconcile.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcOptions = record
    /// <summary>--absent-votes (OQ-R3 B): for FIELD_PROPS lines and VISIBLE the silent dataset sources vote for the
    /// class default.</summary>
    AbsentVotes: Boolean;
  end;

  /// <summary>Which rows a report lists (the plan hash covers every row regardless).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoReconcile.pas), declaration (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcListed (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.Reconcile</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcFilter = record
    /// <summary>--table: upper-case table names; empty = every table.</summary>
    Tables: TArray<string>;
    /// <summary>--property: row properties (case-insensitive; `Precision` also matches `FIELD_PROPS:Precision`).</summary>
    Props: TArray<string>;
    /// <summary>--only-status: status names (RcStatusName); empty = every status but agree.</summary>
    Statuses: TArray<string>;
    /// <summary>--include-agree: agree rows are listed too.</summary>
    IncludeAgree: Boolean;
  end;

  /// <summary>The report header (JSON top level).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas), declaration (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.CLI.RepoReconcile.Report (DRagLint.CLI.RepoReconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcHeader = record
    /// <summary>Repository file.</summary>
    Repository: string;
    /// <summary>Its schema version.</summary>
    RepositorySchema: Integer;
    /// <summary>The project index of --project-dfms; '' = --dfm.</summary>
    Index: string;
    /// <summary>DFM files read.</summary>
    Dfms: Integer;
    /// <summary>RcPlanHash of the rows.</summary>
    Plan: string;
    /// <summary>The rule options.</summary>
    Options: TRcOptions;
    /// <summary>Read warnings (unresolved datasets, blocked values, ...).</summary>
    Warnings: TArray<string>;
  end;

  /// <summary>What a picks-file line asks for.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcPickKind = (rpkAlternative, rpkTyped, rpkKeep, rpkPreselect);

  /// <summary>One picks-file line: `TABLE|FIELD|PROPERTY<TAB>id | =value | keep | preselect`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Reconcile.pas) ?, declaration (DRagLint.FieldRepo.ReconcileRun.pas) ?, DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas) ?, DRagLint.FieldRepo.Reconcile.RcParsePicks (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.Resolve (DRagLint.FieldRepo.ReconcileRun.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRcPick = record
    /// <summary>Row key (TRcRow.Key, compared case-insensitively).</summary>
    Key: string;
    /// <summary>What is picked.</summary>
    Kind: TRcPickKind;
    /// <summary>rpkAlternative: the alternative id.</summary>
    Id: Integer;
    /// <summary>rpkTyped: the value typed by the owner (`\n` = line break, `\\` = backslash).</summary>
    Value: string;
  end;

  /// <summary>A picks file that cannot be used: a line without TAB, an unknown choice, a key twice, no `# plan` line.
  /// The CLI maps it to exit 2.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas) ?, DRagLint.FieldRepo.Reconcile.RcParsePicks (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.ApplyReconcilePicks (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.FieldRepo.ReconcileRun.Resolve (DRagLint.FieldRepo.ReconcileRun.pas), DRagLint.FieldRepo.ReconcileRun.WriteValue (DRagLint.FieldRepo.ReconcileRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoReconcile, DRagLint.FieldRepo.Reconcile, DRagLint.FieldRepo.ReconcileRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ERcPickError = class(Exception);

/// <summary>The identity of a value for grouping (spec 3.5).</summary>
/// <param name="pProp">Row property: decides how the value is compared.</param>
/// <param name="pValue">The value as stored.</param>
/// <returns>Equal for equal values: bodies by text with LF line ends and no trailing blanks; captions, formats and
/// masks exactly; a quoted DFM string by its text; a number numerically (`100.000` = `100`); an identifier
/// case-insensitively (True = true); for VISIBLE and LOOKUP_CACHE 1 / 0 as True / False.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.Decide (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcBuildRows (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcPlanHash (DRagLint.FieldRepo.Reconcile.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.NormaliseBody, DRagLint.FieldRepo.Reconcile.NormaliseScalar, DRagLint.FieldRepo.Reconcile.RcClassOf, DRagLint.FieldRepo.Reconcile.UnquoteDfm, System.StrUtils.MatchStr, System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: NORM_BODY + NormaliseBody(pValue); NORM_CAPTION + pValue; NORM_RAW + (if UnquoteDfm(VText, VInner) then VInner else VText); NORM_IDENT + (if VText = CODE_TRUE then BOOL_TRUE else BOOL_FALSE); NormaliseScalar(VText)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.NormaliseBody"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.NormaliseScalar"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcClassOf"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.UnquoteDfm"/>
/// <seealso cref="System.StrUtils.MatchStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcNormalise(const pProp, pValue: string): string;

/// <summary>Splits a FIELD_PROPS text into its properties.</summary>
/// <param name="pFieldProps">DL_FIELDS_INFO.FIELD_PROPS (lines `Name = value`, a continued value indented).</param>
/// <returns>Name and value text per property, in text order; a line without ` = ` is left out.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.RcFieldPropValue (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcGridFacts (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.RowFacts (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmReadPlan.FrFieldPropGroups, System.SysUtils.Trim, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Substring/2</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.FrFieldPropGroups"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.IndexOf"/>
/// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcSplitFieldProps(const pFieldProps: string): TArray<TArray<string>>;

/// <summary>The value one FIELD_PROPS property has.</summary>
/// <param name="pFieldProps">DL_FIELDS_INFO.FIELD_PROPS.</param>
/// <param name="pName">Property name (case-insensitive).</param>
/// <returns>The value text; '' when the text does not state the property.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ReconcileRun.TCurrentStore.Current (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.RcSplitFieldProps, System.SysUtils.SameText/2</para>
/// <para>Returns: ''; VPair[1]</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcSplitFieldProps"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcFieldPropValue(const pFieldProps, pName: string): string;

/// <summary>FIELD_PROPS with one property set, replaced or removed, as a set in PropSet order (sorted lines).</summary>
/// <param name="pFieldProps">The current text.</param>
/// <param name="pName">Property name.</param>
/// <param name="pValue">The new value text.</param>
/// <param name="pRemove">Remove the property (the class default) instead.</param>
/// <returns>The new text, CRLF between lines; '' when no property is left.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ReconcileRun.WriteValue (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmReadPlan.FrFieldPropGroups, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStringList.Sort, System.Classes.TStrings.ToStringArray, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Substring/2</para>
/// <para>Returns: string.Join(#13#10, VList.ToStringArray)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadPlan.FrFieldPropGroups"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <seealso cref="System.Classes.TStringList.Create"/>
/// <seealso cref="System.Classes.TStringList.Sort"/>
/// <seealso cref="System.Classes.TStrings.ToStringArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcMergeFieldProp(const pFieldProps, pName, pValue: string; pRemove: Boolean): string;

/// <summary>The field facts of a grid column's Properties.* text (spec 3.3).</summary>
/// <param name="pProperties">TDfmrGridColumn.Properties.</param>
/// <returns>Pairs [row property, value]: DISPLAY_FORMAT (Properties.DisplayFormat), EDIT_FORMAT
/// (Properties.EditFormat), FIELD_PROPS:EditMask (Properties.EditMask), ALIGNMENT (Properties.Alignment.Horz as the
/// TAlignment code 0 / 1 / 2). A quoted value is unquoted.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ReconcileRun.RowFacts (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.RcSplitFieldProps, DRagLint.FieldRepo.Reconcile.UnquoteDfm, System.StrUtils.IndexText, System.StrUtils.MatchText, System.StrUtils.StartsText, System.SysUtils.IntToStr/1, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Substring/1</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcSplitFieldProps"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.UnquoteDfm"/>
/// <seealso cref="System.StrUtils.IndexText"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcGridFacts(const pProperties: string): TArray<TArray<string>>;

/// <summary>Builds the rows of a report and decides each (spec 4).</summary>
/// <param name="pFacts">Every fact; RC_PRESENT facts give the silent counts.</param>
/// <param name="pCurrent">The repository side of a (field, property).</param>
/// <param name="pOptions">Rule options.</param>
/// <param name="pIsFieldName">True for a DISPLAY_LABEL value equal to the field name (CaptionRule.IsDefaultCaption).</param>
/// <returns>One row per (table, field, property) with at least one stated value, sorted by table, field, property;
/// alternatives sorted by votes descending, then value.</returns>
/// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Rule (deterministic): votes = distinct sources per normalised value; a DISPLAY_LABEL equal to the field name ranks
/// last (considered only when no other value exists, and then only when the repository caption is empty); the single
/// value with the most votes is preselected; a tie preselects nothing; Tag / VISIBLE are form-local and STRING_SIZE is
/// schema-owned (never preselected); the repository value and absence are no votes (absence is with
/// pOptions.AbsentVotes for FIELD_PROPS lines and VISIBLE). A row whose provenance value is the current value is agree
/// (reconciled) whatever the DFMs say.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.FieldKey, DRagLint.FieldRepo.Reconcile.MakeRow, DRagLint.FieldRepo.Reconcile.RcNormalise, DRagLint.FieldRepo.Reconcile.SourceKey, DRagLint.FieldRepo.Reconcile.TBuildRow.AltOf, DRagLint.FieldRepo.Reconcile.TBuildRow.Create, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryAdd, System.Generics.Collections.TDictionary.TryGetValue (+10 more)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 62 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.FieldKey"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.MakeRow"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcNormalise"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.SourceKey"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.TBuildRow.AltOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcBuildRows(const pFacts: TArray<TRcFact>; const pCurrent: TRcCurrentFunc; const pOptions: TRcOptions;
  const pIsFieldName: TFunc<string, string, Boolean>): TArray<TRcRow>;

/// <summary>A unified line diff (LCS) of two texts.</summary>
/// <param name="pFrom">Reference text.</param>
/// <param name="pTo">Compared text.</param>
/// <returns>One line per line: `  ` kept, `- ` only in pFrom, `+ ` only in pTo, LF between; '' when equal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.DiffBodies (DRagLint.FieldRepo.Reconcile.pas)</para>
/// <para>Calls: Int64, System.Math.Max/2, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: ''; string.Join(#10, VOut)</para>
/// <para>Complexity: 17 (cyclomatic, outer body), 44 lines (full implementation)</para>
/// <seealso cref="System.Math.Max"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcLineDiff(const pFrom, pTo: string): string;

/// <summary>The plan hash of a report: SHA-1 over every row (key, status, normalised values).</summary>
/// <param name="pRows">Every row (not only the listed ones).</param>
/// <returns>40 lower-case hex digits.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.ReconcileRun.BuildReconcileReport (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.RcNormalise, DRagLint.FieldRepo.Reconcile.RcStatusName, DRagLint.FieldRepo.Reconcile.TRcRow.Key, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.UpperCase/1</para>
/// <para>Returns: LowerCase(THashSHA1.GetHashString(VText.ToString))</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcNormalise"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcStatusName"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Key"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcPlanHash(const pRows: TArray<TRcRow>): string;

/// <summary>The JSON name of a status.</summary>
/// <param name="pStatus"><!-- drag-lint:auto type -->TRcStatus</param>
/// <returns>agree, fill, drift, conflict, tie, schemaDrift or formLocal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.RcListed (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcPlanHash (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RowJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.StatusCountsJson (DRagLint.FieldRepo.Reconcile.pas) (+1 more)</para>
/// <para>Returns: STATUS_NAMES[pStatus]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcStatusName(pStatus: TRcStatus): string;

/// <summary>Whether a report lists a row.</summary>
/// <param name="pRow"><!-- drag-lint:auto type -->const TRcRow</param>
/// <param name="pFilter"><!-- drag-lint:auto type -->const TRcFilter</param>
/// <returns>True when it passes --table, --property and --only-status (or, without --only-status, is not agree, or
/// --include-agree is set).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.RcReportJson (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.FieldPropName, DRagLint.FieldRepo.Reconcile.IsFieldPropsProp, DRagLint.FieldRepo.Reconcile.RcStatusName, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True; MatchText(RcStatusName(pRow.Status), pFilter.Statuses); pFilter.IncludeAgree or (pRow.Status &lt;&gt; rcsAgree)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 18 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.FieldPropName"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.IsFieldPropsProp"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcStatusName"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcListed(const pRow: TRcRow; const pFilter: TRcFilter): Boolean;

/// <summary>`<dfm file name> <owner>.<component>` of a source (provenance ORIGIN).</summary>
/// <param name="pSource"><!-- drag-lint:auto type -->const TRcSource</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ExtractFileName(pSource.Dfm) + ' '
/// + pSource.Owner + '.' + pSource.Component.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.RcReportText (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.ReconcileRun.Resolve (DRagLint.FieldRepo.ReconcileRun.pas)</para>
/// <para>Calls: System.SysUtils.ExtractFileName</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcOriginText(const pSource: TRcSource): string;

/// <summary>Parses a picks file (spec 5).</summary>
/// <param name="pLines">Its lines.</param>
/// <param name="pPlan">Receives the hash of its `# plan <hash>` line.</param>
/// <returns>The picks in file order.</returns>
/// <exception cref="ERcPickError">No `# plan` line, a line without TAB, an empty key, an unknown choice, a key twice.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoReconcile.ReconcileOnRepo (DRagLint.CLI.RepoReconcile.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Reconcile.UnescapeTyped, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryAdd, System.StrUtils.StartsText, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TrimLeft (+6 more)</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 54 lines (full implementation)</para>
/// <para>Mutates: pPlan (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.UnescapeTyped"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryAdd"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcParsePicks(const pLines: TArray<string>; out pPlan: string): TArray<TRcPick>;

/// <summary>The report as JSON (schema reconcile/1, CONTRACT.md).</summary>
/// <param name="pHeader">Top-level facts.</param>
/// <param name="pRows">Every row.</param>
/// <param name="pFilter">Which rows are listed.</param>
/// <returns>A new object; the caller frees it.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoReconcile.Report (DRagLint.CLI.RepoReconcile.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Reconcile.FieldJson, DRagLint.FieldRepo.Reconcile.FieldKey, DRagLint.FieldRepo.Reconcile.NullableText, DRagLint.FieldRepo.Reconcile.RcListed, DRagLint.FieldRepo.Reconcile.RowJson, DRagLint.FieldRepo.Reconcile.RuleJson, DRagLint.FieldRepo.Reconcile.StatusCountsJson, DRagLint.FieldRepo.Reconcile.StringsJson, FillChar (+15 more)</para>
/// <para>Returns: TJSONObject.Create</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.FieldJson"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.FieldKey"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.NullableText"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcListed"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RowJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcReportJson(const pHeader: TRcHeader; const pRows: TArray<TRcRow>; const pFilter: TRcFilter): TJSONObject;

/// <summary>The report as text lines: one line per listed row, an indented line per alternative, the totals and the
/// `# plan <hash>` line.</summary>
/// <param name="pHeader">Top-level facts.</param>
/// <param name="pRows">Every row.</param>
/// <param name="pFilter">Which rows are listed.</param>
/// <returns>The lines.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoReconcile.Report (DRagLint.CLI.RepoReconcile.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Reconcile.OneLine, DRagLint.FieldRepo.Reconcile.RcListed, DRagLint.FieldRepo.Reconcile.RcOriginText, DRagLint.FieldRepo.Reconcile.RcStatusName, DRagLint.FieldRepo.Reconcile.TRcRow.Key, FillChar, System.Math.Min/2, System.SysUtils.Format/2, System.SysUtils.IntToStr/1</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 43 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.OneLine"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcListed"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcOriginText"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.RcStatusName"/>
/// <seealso cref="DRagLint.FieldRepo.Reconcile.TRcRow.Key"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcReportText(const pHeader: TRcHeader; const pRows: TArray<TRcRow>; const pFilter: TRcFilter): TArray<string>;

implementation

uses
  DRagLint.FieldRepo.CaptionRule,
  System.Classes,
  System.Math,
  System.StrUtils,
  System.Hash,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.FieldRepo.DfmReadPlan;

type
  TKindVotes = array[TRcSourceKind] of Integer; // votes per kind of source

const
  COL_DISPLAY_LABEL = 'DISPLAY_LABEL';
  COL_DISPLAY_FORMAT = 'DISPLAY_FORMAT';
  COL_EDIT_FORMAT = 'EDIT_FORMAT';
  COL_DISPLAY_WIDTH = 'DISPLAY_WIDTH';
  COL_ALIGNMENT = 'ALIGNMENT';
  COL_VISIBLE = 'VISIBLE';
  COL_STRING_SIZE = 'STRING_SIZE';
  COL_LOOKUP_CACHE = 'LOOKUP_CACHE';
  COL_CALC_BODY = 'CALC_BODY';
  BODY_SUFFIX = '_BODY';
  PROP_TAG = 'Tag';
  PROP_EDIT_MASK = 'EditMask';
  LOOKUP_COLUMNS: array[0..5] of string = ('LOOKUP_DATASET', 'LOOKUP_CACHE', 'SOURCEKEY', 'DESTTABLE', 'DESTKEY',
    'DESTVALUE');
  PRESENTATION_COLUMNS: array[0..4] of string = (COL_DISPLAY_LABEL, COL_DISPLAY_FORMAT, COL_EDIT_FORMAT,
    COL_DISPLAY_WIDTH, COL_ALIGNMENT);
  STATUS_NAMES: array[TRcStatus] of string = ('agree', 'fill', 'drift', 'conflict', 'tie', 'schemaDrift', 'formLocal');
  CLASS_NAMES: array[TRcClass] of string = ('presentation', 'behaviour', 'formLocal', 'lookup', 'event', 'schema');
  KIND_NAMES: array[TRcSourceKind] of string = ('dataset', 'grid', 'control');
  ALIGN_NAMES: array[0..2] of string = ('taLeftJustify', 'taRightJustify', 'taCenter');
  GRID_PREFIX = 'Properties.';
  GRID_MAP: array[0..3, 0..1] of string = (('DisplayFormat', COL_DISPLAY_FORMAT), ('EditFormat', COL_EDIT_FORMAT),
    ('EditMask', RC_FIELD_PROPS_PREFIX + PROP_EDIT_MASK), ('Alignment.Horz', COL_ALIGNMENT));
  PROP_SEP = ' = ';
  KEY_SEP = '|';
  QUOTE = '''';
  DIFF_MAX_CELLS = 250000; // LCS table cap: larger bodies diff as whole-text replace
  PICK_KEEP = 'keep';
  PICK_PRESELECT = 'preselect';
  PLAN_PREFIX = '# plan ';
  NO_PRESELECT = 0;
  TEXT_SOURCES_SHOWN = 3;
  NORM_BODY = 'b:';
  NORM_CAPTION = 'c:';
  NORM_STRING = 's:';
  NORM_NUMBER = 'n:';
  NORM_IDENT = 'i:';
  NORM_RAW = 'r:';
  NORM_DEFAULT = '#default';
  BOOL_TRUE = 'true';
  BOOL_FALSE = 'false';
  CODE_TRUE = '1';
  CODE_FALSE = '0';

var
  GInvariant: TFormatSettings;

function RcStatusName(pStatus: TRcStatus): string;
begin
  Result := STATUS_NAMES[pStatus];
end;

function IsFieldPropsProp(const pProp: string): Boolean;
begin
  Result := StartsText(RC_FIELD_PROPS_PREFIX, pProp);
end;

function FieldPropName(const pProp: string): string;
begin
  Result := pProp.Substring(Length(RC_FIELD_PROPS_PREFIX));
end;

/// <summary>The class of a row property (spec 3.2).</summary>
/// <param name="pProp">Row property.</param>
/// <returns>rccSchema for STRING_SIZE, rccFormLocal for VISIBLE and FIELD_PROPS:Tag, rccEvent for CALC_BODY and the
/// *_BODY columns, rccLookup for the lookup wiring, rccPresentation for the label / format / width / alignment /
/// EditMask, rccBehaviour for every other FIELD_PROPS line.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Reconcile.MakeRow (DRagLint.FieldRepo.Reconcile.pas), DRagLint.FieldRepo.Reconcile.RcNormalise (DRagLint.FieldRepo.Reconcile.pas)</para>
/// <para>Calls: System.StrUtils.EndsText, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
/// <para>Returns: rccSchema; rccFormLocal; rccEvent; rccLookup; rccPresentation; rccBehaviour</para>
/// <seealso cref="System.StrUtils.EndsText"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RcClassOf(const pProp: string): TRcClass;
begin
  if SameText(pProp, COL_STRING_SIZE) then
    Exit(rccSchema);
  if SameText(pProp, COL_VISIBLE) or SameText(pProp, RC_FIELD_PROPS_PREFIX + PROP_TAG) then
    Exit(rccFormLocal);
  if SameText(pProp, COL_CALC_BODY) or EndsText(BODY_SUFFIX, pProp) then
    Exit(rccEvent);
  if MatchText(pProp, LOOKUP_COLUMNS) then
    Exit(rccLookup);
  if MatchText(pProp, PRESENTATION_COLUMNS) or SameText(pProp, RC_FIELD_PROPS_PREFIX + PROP_EDIT_MASK) then
    Exit(rccPresentation);
  Result := rccBehaviour;
end;

function NormaliseBody(const pText: string): string;
var
  VLines: TArray<string>;
  VI: Integer;
begin
  VLines := pText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  for VI := 0 to High(VLines) do
    VLines[VI] := TrimRight(VLines[VI]);
  Result := TrimRight(string.Join(#10, VLines));
end;

function IsIdentifier(const pText: string): Boolean;
var
  VCh: Char;
begin
  if (pText = '') or not CharInSet(pText[1], ['A'..'Z', 'a'..'z', '_']) then
    Exit(False);
  for VCh in pText do
    if not CharInSet(VCh, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Exit(False);
  Result := True;
end;

{ A DFM string literal 'a''b' as its text; anything else (a #nn sequence, a concatenation) is kept as written. }
function UnquoteDfm(const pText: string; out pText2: string): Boolean;
var
  VInner: string;
begin
  pText2 := pText;
  Result := (Length(pText) >= 2) and (pText[1] = QUOTE) and (pText[Length(pText)] = QUOTE);
  if not Result then
    Exit;
  VInner := pText.Substring(1, Length(pText) - 2);
  if VInner.Replace(QUOTE + QUOTE, '').Contains(QUOTE) then
    Exit(False);
  pText2 := VInner.Replace(QUOTE + QUOTE, QUOTE);
end;

{ The identity of a scalar value: a quoted string by its text, a number numerically, an identifier case-insensitively. }
function NormaliseScalar(const pText: string): string;
var
  VInner: string;
  VNumber: Double;
begin
  if UnquoteDfm(pText, VInner) then
    Result := NORM_STRING + VInner
  else if TryStrToFloat(pText, VNumber, GInvariant) then
    Result := NORM_NUMBER + FloatToStr(VNumber, GInvariant)
  else if IsIdentifier(pText) then
    Result := NORM_IDENT + LowerCase(pText)
  else
    Result := NORM_RAW + pText;
end;

function RcNormalise(const pProp, pValue: string): string;
var
  VText, VInner: string;
begin
  VText := Trim(pValue);
  if RcClassOf(pProp) = rccEvent then
    Result := NORM_BODY + NormaliseBody(pValue)
  else if SameText(pProp, COL_DISPLAY_LABEL) then
    Result := NORM_CAPTION + pValue
  else if MatchText(pProp, [COL_DISPLAY_FORMAT, COL_EDIT_FORMAT, RC_FIELD_PROPS_PREFIX + PROP_EDIT_MASK]) then
    Result := NORM_RAW + (if UnquoteDfm(VText, VInner) then VInner else VText)
  else if MatchText(pProp, [COL_VISIBLE, COL_LOOKUP_CACHE]) and MatchStr(VText, [CODE_TRUE, CODE_FALSE]) then
    Result := NORM_IDENT + (if VText = CODE_TRUE then BOOL_TRUE else BOOL_FALSE)
  else
    Result := NormaliseScalar(VText);
end;

function RcSplitFieldProps(const pFieldProps: string): TArray<TArray<string>>;
var
  VGroup: string;
  VAt: Integer;
begin
  Result := nil;
  for VGroup in FrFieldPropGroups(pFieldProps) do
  begin
    VAt := VGroup.IndexOf(PROP_SEP);
    if VAt > 0 then
      Result := Result + [[Trim(VGroup.Substring(0, VAt)), VGroup.Substring(VAt + Length(PROP_SEP))]];
  end;
end;

function RcFieldPropValue(const pFieldProps, pName: string): string;
var
  VPair: TArray<string>;
begin
  Result := '';
  for VPair in RcSplitFieldProps(pFieldProps) do
    if SameText(VPair[0], pName) then
      Exit(VPair[1]);
end;

function RcMergeFieldProp(const pFieldProps, pName, pValue: string; pRemove: Boolean): string;
var
  VList: TStringList;
  VGroup: string;
  VAt: Integer;
begin
  VList := TStringList.Create;
  try
    for VGroup in FrFieldPropGroups(pFieldProps) do
    begin
      VAt := VGroup.IndexOf(PROP_SEP);
      if (VAt > 0) and SameText(Trim(VGroup.Substring(0, VAt)), pName) then
        Continue;
      VList.Add(VGroup);
    end;
    if not pRemove then
      VList.Add(pName + PROP_SEP + pValue);
    VList.Sort;
    Result := string.Join(#13#10, VList.ToStringArray);
  finally
    VList.Free;
  end;
end;

function RcGridFacts(const pProperties: string): TArray<TArray<string>>;
var
  VPair: TArray<string>;
  VName, VValue, VInner: string;
  VI: Integer;
begin
  Result := nil;
  for VPair in RcSplitFieldProps(pProperties) do
  begin
    if not StartsText(GRID_PREFIX, VPair[0]) then
      Continue;
    VName := VPair[0].Substring(Length(GRID_PREFIX));
    VValue := Trim(VPair[1]);
    if UnquoteDfm(VValue, VInner) then
      VValue := VInner;
    for VI := Low(GRID_MAP) to High(GRID_MAP) do
      if SameText(VName, GRID_MAP[VI, 0]) then
      begin
        if GRID_MAP[VI, 1] = COL_ALIGNMENT then
        begin
          if not MatchText(VValue, ALIGN_NAMES) then
            Break;
          VValue := IntToStr(IndexText(VValue, ALIGN_NAMES));
        end;
        Result := Result + [[GRID_MAP[VI, 1], VValue]];
      end;
  end;
end;

{ ---- the rule ---- }

type
  TBuildAlt = class
    Value: string;
    Norm: string;
    Sources: TList<TRcSource>;
    Seen: TDictionary<string, Boolean>;
    constructor Create(const pValue, pNorm: string);
    destructor Destroy; override;
  end;

  TBuildRow = class
    TableName, FieldName, Prop: string;
    Alts: TObjectList<TBuildAlt>;
    Stating: TDictionary<string, Boolean>; // dataset sources that state the property
    constructor Create(const pTable, pField, pProp: string);
    destructor Destroy; override;
    function AltOf(const pValue, pNorm: string): TBuildAlt;
  end;

constructor TBuildAlt.Create(const pValue, pNorm: string);
begin
  inherited Create;
  Value := pValue;
  Norm := pNorm;
  Sources := TList<TRcSource>.Create;
  Seen := TDictionary<string, Boolean>.Create;
end;

destructor TBuildAlt.Destroy;
begin
  Seen.Free;
  Sources.Free;
  inherited;
end;

constructor TBuildRow.Create(const pTable, pField, pProp: string);
begin
  inherited Create;
  TableName := pTable;
  FieldName := pField;
  Prop := pProp;
  Alts := TObjectList<TBuildAlt>.Create(True);
  Stating := TDictionary<string, Boolean>.Create;
end;

destructor TBuildRow.Destroy;
begin
  Stating.Free;
  Alts.Free;
  inherited;
end;

function TBuildRow.AltOf(const pValue, pNorm: string): TBuildAlt;
begin
  for Result in Alts do
    if Result.Norm = pNorm then
      Exit;
  Result := TBuildAlt.Create(pValue, pNorm);
  Alts.Add(Result);
end;

function SourceKey(const pSource: TRcSource): string;
begin
  Result := LowerCase(pSource.Dfm + KEY_SEP + pSource.Owner + KEY_SEP + pSource.Component) + KEY_SEP +
    KIND_NAMES[pSource.Kind];
end;

function FieldKey(const pTable, pField: string): string;
begin
  Result := UpperCase(pTable) + KEY_SEP + UpperCase(pField);
end;

function TRcRow.Key: string;
begin
  Result := TableName + KEY_SEP + FieldName + KEY_SEP + Prop;
end;

function TRcRow.FindAlternative(pId: Integer; out pAlt: TRcAlternative): Boolean;
var
  VAlt: TRcAlternative;
begin
  pAlt := Default(TRcAlternative);
  for VAlt in Alternatives do
    if VAlt.Id = pId then
    begin
      pAlt := VAlt;
      Exit(True);
    end;
  Result := False;
end;

function TRcRow.Preselect: string;
var
  VAlt: TRcAlternative;
begin
  Result := '';
  if FindAlternative(PreselectId, VAlt) then
    Result := VAlt.Value;
end;

function AbsentVotesApply(const pProp: string): Boolean;
begin
  Result := IsFieldPropsProp(pProp) or SameText(pProp, COL_VISIBLE);
end;

{ 2.14: the caption repo read-dfm would take (DRagLint.FieldRepo.CaptionRule: spellings of one caption vote together, a
  placeholder is never chosen). False = every caption is the field name or a placeholder: the votes decide as before. }
function DecideCaption(var pRow: TRcRow; pTotal: Integer): Boolean;
var
  VCandidates: TArray<TCaptionCandidate>;
  VI, VBest, VVotes: Integer;
  VTied: Boolean;
begin
  SetLength(VCandidates, Length(pRow.Alternatives));
  for VI := 0 to High(VCandidates) do
  begin
    VCandidates[VI].Caption := if pRow.Alternatives[VI].IsFieldName then '' else pRow.Alternatives[VI].Value;
    VCandidates[VI].Count := pRow.Alternatives[VI].Votes;
  end;
  VBest := BestCaption(pRow.FieldName, VCandidates, VTied);
  Result := (VBest >= 0) and (Length(pRow.Alternatives) > 1);
  if not Result then
    Exit;
  VVotes := 0;
  for VI := 0 to High(VCandidates) do
    if SameCaption(VCandidates[VI].Caption, VCandidates[VBest].Caption) then
      Inc(VVotes, VCandidates[VI].Count);
  if VTied then
  begin
    pRow.Status := rcsTie;
    pRow.Why := Format('tie: several captions with %d votes each', [VVotes]);
    Exit;
  end;
  pRow.Status := rcsConflict;
  pRow.PreselectId := pRow.Alternatives[VBest].Id;
  pRow.Why := Format('majority %d of %d', [VVotes, pTotal]);
  for VI := 0 to High(pRow.Alternatives) do
    if pRow.Alternatives[VI].IsFieldName then
      pRow.Why := Format('majority %d of %d; the field-name caption ranks last', [VVotes, pTotal]);
end;

{ Spec 4: status, preselect and why of a row whose alternatives are sorted. }
procedure Decide(var pRow: TRcRow);
var
  VAlt: TRcAlternative;
  VConsidered: TArray<TRcAlternative>;
  VTotal, VTop, VAtTop, VWinner: Integer;
  VLeftOut: Boolean;
begin
  pRow.PreselectId := NO_PRESELECT;
  VTotal := 0;
  for VAlt in pRow.Alternatives do
    Inc(VTotal, VAlt.Votes);
  if pRow.Current.HasProvenance and (pRow.Current.Value <> '')
    and (RcNormalise(pRow.Prop, pRow.Current.ProvenanceValue) = RcNormalise(pRow.Prop, pRow.Current.Value)) then
  begin
    pRow.Status := rcsAgree;
    pRow.Why := 'reconciled: ' + pRow.Current.Provenance;
    for VAlt in pRow.Alternatives do
      if VAlt.IsCurrent then
        pRow.PreselectId := VAlt.Id;
    Exit;
  end;
  if pRow.PropClass = rccSchema then
  begin
    { no repository size yet (a new row, a dataset home): nothing drifts, read-dfm inserts the size with the row }
    pRow.Status := if (pRow.Current.Value = '') or ((Length(pRow.Alternatives) = 1) and pRow.Alternatives[0].IsCurrent)
      then rcsAgree else rcsSchemaDrift;
    pRow.Why := 'schema-owned: the DFM size is never picked';
    Exit;
  end;
  if pRow.PropClass = rccFormLocal then
  begin
    pRow.Status := if (Length(pRow.Alternatives) = 1) and pRow.Alternatives[0].IsCurrent then rcsAgree else rcsFormLocal;
    pRow.Why := 'form-local: never preselected';
    Exit;
  end;
  if Length(pRow.Alternatives) = 1 then
  begin
    VAlt := pRow.Alternatives[0];
    if VAlt.IsCurrent then
    begin
      pRow.Status := rcsAgree;
      pRow.PreselectId := VAlt.Id;
      pRow.Why := 'one value, the current one';
    end
    else if pRow.Current.Value = '' then
    begin
      pRow.Status := rcsFill;
      pRow.PreselectId := VAlt.Id;
      pRow.Why := 'one value, the repository is empty' + (if VAlt.IsFieldName then ' (the field name)' else '');
    end
    else
    begin
      pRow.Status := rcsDrift;
      if VAlt.IsFieldName then
        pRow.Why := 'one value, the field name: it never overwrites a caption'
      else
      begin
        pRow.PreselectId := VAlt.Id;
        pRow.Why := 'one value, differs from the repository';
      end;
    end;
    Exit;
  end;
  if SameText(pRow.Prop, COL_DISPLAY_LABEL) and DecideCaption(pRow, VTotal) then
    Exit;
  VConsidered := nil;
  for VAlt in pRow.Alternatives do
    if not VAlt.IsFieldName then
      VConsidered := VConsidered + [VAlt];
  VLeftOut := Length(VConsidered) < Length(pRow.Alternatives);
  if (Length(VConsidered) = 0) and (pRow.Current.Value = '') then
    VConsidered := pRow.Alternatives;
  VTop := 0;
  VAtTop := 0;
  VWinner := NO_PRESELECT;
  for VAlt in VConsidered do
    if VAlt.Votes > VTop then
    begin
      VTop := VAlt.Votes;
      VAtTop := 1;
      VWinner := VAlt.Id;
    end
    else if VAlt.Votes = VTop then
      Inc(VAtTop);
  if (VAtTop = 1) and (VWinner <> NO_PRESELECT) then
  begin
    pRow.Status := rcsConflict;
    pRow.PreselectId := VWinner;
    pRow.Why := Format('majority %d of %d', [VTop, VTotal]) + (if VLeftOut then '; the field-name caption ranks last' else '');
  end
  else
  begin
    pRow.Status := rcsTie;
    pRow.Why := if VAtTop = 0 then 'only the field name, and the repository has a caption'
      else Format('tie: %d values with %d votes each', [VAtTop, VTop]);
  end;
end;

{ Events: identical flag and a line diff per alternative against the preselect, else the current, else the first. }
procedure DiffBodies(var pRow: TRcRow);
var
  VRef: string;
  VI: Integer;
begin
  pRow.Identical := Length(pRow.Alternatives) = 1;
  VRef := pRow.Preselect;
  if VRef = '' then
    VRef := pRow.Current.Value;
  if (VRef = '') and (Length(pRow.Alternatives) > 0) then
    VRef := pRow.Alternatives[0].Value;
  for VI := 0 to High(pRow.Alternatives) do
    if NormaliseBody(pRow.Alternatives[VI].Value) <> NormaliseBody(VRef) then
      pRow.Alternatives[VI].Diff := RcLineDiff(NormaliseBody(VRef), NormaliseBody(pRow.Alternatives[VI].Value));
end;

function MakeRow(pBuild: TBuildRow; pPresent: TDictionary<string, TList<string>>; const pCurrent: TRcCurrentFunc;
  const pOptions: TRcOptions; const pIsFieldName: TFunc<string, string, Boolean>): TRcRow;
var
  VAlt: TBuildAlt;
  VOut: TRcAlternative;
  VPresent: TList<string>;
  VKey, VCurrentNorm: string;
  VI: Integer;
begin
  Result := Default(TRcRow);
  Result.TableName := pBuild.TableName;
  Result.FieldName := pBuild.FieldName;
  Result.Prop := pBuild.Prop;
  Result.PropClass := RcClassOf(pBuild.Prop);
  Result.Current := pCurrent(pBuild.TableName, pBuild.FieldName, pBuild.Prop);
  VCurrentNorm := if Result.Current.Value = '' then '' else RcNormalise(pBuild.Prop, Result.Current.Value);
  if pPresent.TryGetValue(FieldKey(pBuild.TableName, pBuild.FieldName), VPresent) then
    for VKey in VPresent do
      if not pBuild.Stating.ContainsKey(VKey) then
        Inc(Result.Silent);
  for VAlt in pBuild.Alts do
  begin
    VOut := Default(TRcAlternative);
    VOut.Value := VAlt.Value;
    VOut.Votes := Integer(VAlt.Sources.Count); // one vote per source, far below 2^31  // dl:ok nativeint-truncation@e704 -- the count or index of a list in memory, far below 2^31
    VOut.Sources := VAlt.Sources.ToArray;
    VOut.IsCurrent := (VCurrentNorm <> '') and (VAlt.Norm = VCurrentNorm);
    VOut.IsFieldName := SameText(pBuild.Prop, COL_DISPLAY_LABEL) and pIsFieldName(pBuild.FieldName, VAlt.Value);
    Result.Alternatives := Result.Alternatives + [VOut];
  end;
  if pOptions.AbsentVotes and AbsentVotesApply(pBuild.Prop) and (Result.Silent > 0) then
  begin
    VOut := Default(TRcAlternative);
    VOut.IsDefault := True;
    VOut.Votes := Result.Silent;
    VOut.IsCurrent := Result.Current.Value = '';
    Result.Alternatives := Result.Alternatives + [VOut];
  end;
  TArray.Sort<TRcAlternative>(Result.Alternatives, TComparer<TRcAlternative>.Construct(
    function(const pA, pB: TRcAlternative): Integer
    begin
      Result := CompareValue(pB.Votes, pA.Votes);
      if Result = 0 then
        Result := CompareStr(pA.Value, pB.Value);
    end));
  for VI := 0 to High(Result.Alternatives) do
    Result.Alternatives[VI].Id := VI + 1;
  Decide(Result);
  if Result.PropClass = rccEvent then
    DiffBodies(Result);
end;

function RcBuildRows(const pFacts: TArray<TRcFact>; const pCurrent: TRcCurrentFunc; const pOptions: TRcOptions;
  const pIsFieldName: TFunc<string, string, Boolean>): TArray<TRcRow>;
var
  VRows: TObjectDictionary<string, TBuildRow>;
  VPresent: TObjectDictionary<string, TList<string>>;
  VOrder: TList<TBuildRow>;
  VFact: TRcFact;
  VRow: TBuildRow;
  VAlt: TBuildAlt;
  VList: TList<string>;
  VKey, VSource: string;
begin
  Result := nil;
  VRows := TObjectDictionary<string, TBuildRow>.Create([doOwnsValues]);
  VPresent := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  VOrder := TList<TBuildRow>.Create;
  try
    for VFact in pFacts do
    begin
      VSource := SourceKey(VFact.Source);
      if VFact.Prop = RC_PRESENT then
      begin
        if VFact.Source.Kind <> rskDataset then
          Continue;
        if not VPresent.TryGetValue(FieldKey(VFact.TableName, VFact.FieldName), VList) then
        begin
          VList := TList<string>.Create;
          VPresent.Add(FieldKey(VFact.TableName, VFact.FieldName), VList);
        end;
        if not VList.Contains(VSource) then
          VList.Add(VSource);
        Continue;
      end;
      VKey := FieldKey(VFact.TableName, VFact.FieldName) + KEY_SEP + UpperCase(VFact.Prop);
      if not VRows.TryGetValue(VKey, VRow) then
      begin
        VRow := TBuildRow.Create(VFact.TableName, VFact.FieldName, VFact.Prop);
        VRows.Add(VKey, VRow);
        VOrder.Add(VRow);
      end;
      VAlt := VRow.AltOf(VFact.Value, RcNormalise(VFact.Prop, VFact.Value));
      if VAlt.Seen.TryAdd(VSource, True) then
        VAlt.Sources.Add(VFact.Source);
      if VFact.Source.Kind = rskDataset then
        VRow.Stating.AddOrSetValue(VSource, True);
    end;
    VOrder.Sort(TComparer<TBuildRow>.Construct(
      function(const pA, pB: TBuildRow): Integer
      begin
        Result := CompareText(pA.TableName, pB.TableName);
        if Result = 0 then
          Result := CompareText(pA.FieldName, pB.FieldName);
        if Result = 0 then
          Result := CompareText(pA.Prop, pB.Prop);
      end));
    for VRow in VOrder do
      Result := Result + [MakeRow(VRow, VPresent, pCurrent, pOptions, pIsFieldName)];
  finally
    VOrder.Free;
    VPresent.Free;
    VRows.Free;
  end;
end;

{ ---- diff, plan, picks ---- }

function RcLineDiff(const pFrom, pTo: string): string;
var
  VA, VB, VOut: TArray<string>;
  VTable: TArray<TArray<Integer>>;
  VI, VJ: Integer;
begin
  if pFrom = pTo then
    Exit('');
  VA := pFrom.Split([#10]);
  VB := pTo.Split([#10]);
  VOut := nil;
  if (Int64(Length(VA)) + 1) * (Length(VB) + 1) > DIFF_MAX_CELLS then
  begin
    for VI := 0 to High(VA) do
      VOut := VOut + ['- ' + VA[VI]];
    for VJ := 0 to High(VB) do
      VOut := VOut + ['+ ' + VB[VJ]];
    Exit(string.Join(#10, VOut));
  end;
  SetLength(VTable, Length(VA) + 1, Length(VB) + 1);
  for VI := High(VA) downto 0 do
    for VJ := High(VB) downto 0 do
      VTable[VI, VJ] := if VA[VI] = VB[VJ] then VTable[VI + 1, VJ + 1] + 1
        else Max(VTable[VI + 1, VJ], VTable[VI, VJ + 1]);
  VI := 0;
  VJ := 0;
  while (VI < Length(VA)) or (VJ < Length(VB)) do
    if (VI < Length(VA)) and (VJ < Length(VB)) and (VA[VI] = VB[VJ]) then
    begin
      VOut := VOut + ['  ' + VA[VI]];
      Inc(VI);
      Inc(VJ);
    end
    else if (VJ < Length(VB)) and ((VI >= Length(VA)) or (VTable[VI, VJ + 1] > VTable[VI + 1, VJ])) then
    begin
      VOut := VOut + ['+ ' + VB[VJ]];
      Inc(VJ);
    end
    else if VI < Length(VA) then
    begin
      VOut := VOut + ['- ' + VA[VI]];
      Inc(VI);
    end;
  Result := string.Join(#10, VOut);
end;

function RcPlanHash(const pRows: TArray<TRcRow>): string;
var
  VText: TStringBuilder;
  VRow: TRcRow;
  VAlt: TRcAlternative;
begin
  VText := TStringBuilder.Create;
  try
    for VRow in pRows do
    begin
      VText.Append(UpperCase(VRow.Key)).Append(#9).Append(RcStatusName(VRow.Status));
      for VAlt in VRow.Alternatives do
        VText.Append(#9).Append(if VAlt.IsDefault then NORM_DEFAULT else RcNormalise(VRow.Prop, VAlt.Value))
          .Append('=').Append(VAlt.Votes);
      VText.Append(#10);
    end;
    Result := LowerCase(THashSHA1.GetHashString(VText.ToString));
  finally
    VText.Free;
  end;
end;

function RcListed(const pRow: TRcRow; const pFilter: TRcFilter): Boolean;
var
  VProp: string;
begin
  if (Length(pFilter.Tables) > 0) and not MatchText(pRow.TableName, pFilter.Tables) then
    Exit(False);
  if Length(pFilter.Props) > 0 then
  begin
    Result := False;
    for VProp in pFilter.Props do
      if SameText(VProp, pRow.Prop) or (IsFieldPropsProp(pRow.Prop) and SameText(VProp, FieldPropName(pRow.Prop))) then
        Result := True;
    if not Result then
      Exit;
  end;
  if Length(pFilter.Statuses) > 0 then
    Exit(MatchText(RcStatusName(pRow.Status), pFilter.Statuses));
  Result := pFilter.IncludeAgree or (pRow.Status <> rcsAgree);
end;

function RcOriginText(const pSource: TRcSource): string;
begin
  Result := ExtractFileName(pSource.Dfm) + ' ' + pSource.Owner + '.' + pSource.Component;
end;

function UnescapeTyped(const pText: string): string;
var
  VI: Integer;
  VOut: TStringBuilder;
begin
  VOut := TStringBuilder.Create;
  try
    VI := 1;
    while VI <= Length(pText) do
    begin
      if (pText[VI] = '\') and (VI < Length(pText)) then
      begin
        Inc(VI);
        VOut.Append(if pText[VI] = 'n' then #13#10 else pText[VI]);
      end
      else
        VOut.Append(pText[VI]);
      Inc(VI);
    end;
    Result := VOut.ToString;
  finally
    VOut.Free;
  end;
end;

function RcParsePicks(const pLines: TArray<string>; out pPlan: string): TArray<TRcPick>;
var
  VLine, VChoice: string;
  VTab, VNumber: Integer;
  VPick: TRcPick;
  VSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  pPlan := '';
  VSeen := TDictionary<string, Boolean>.Create;
  try
    for VLine in pLines do
    begin
      if Trim(VLine) = '' then
        Continue;
      if StartsText(PLAN_PREFIX, TrimLeft(VLine)) then
      begin
        pPlan := Trim(TrimLeft(VLine).Substring(Length(PLAN_PREFIX)));
        Continue;
      end;
      if TrimLeft(VLine).StartsWith('#') then
        Continue;
      VTab := VLine.IndexOf(#9);
      if VTab <= 0 then
        raise ERcPickError.CreateFmt('picks line without a TAB after the key: %s', [VLine]);
      VPick := Default(TRcPick);
      VPick.Key := Trim(VLine.Substring(0, VTab));
      VChoice := VLine.Substring(VTab + 1);
      if VChoice.StartsWith('=') then
      begin
        VPick.Kind := rpkTyped;
        VPick.Value := UnescapeTyped(VChoice.Substring(1));
      end
      else if SameText(Trim(VChoice), PICK_KEEP) then
        VPick.Kind := rpkKeep
      else if SameText(Trim(VChoice), PICK_PRESELECT) then
        VPick.Kind := rpkPreselect
      else if TryStrToInt(Trim(VChoice), VNumber) and (VNumber > 0) then
      begin
        VPick.Kind := rpkAlternative;
        VPick.Id := VNumber;
      end
      else
        raise ERcPickError.CreateFmt('unknown pick "%s" for %s (an alternative id, =value, keep or preselect)',
          [VChoice, VPick.Key]);
      if not VSeen.TryAdd(UpperCase(VPick.Key), True) then
        raise ERcPickError.CreateFmt('the row %s is picked twice', [VPick.Key]);
      Result := Result + [VPick];
    end;
  finally
    VSeen.Free;
  end;
  if pPlan = '' then
    raise ERcPickError.Create('the picks file has no "# plan <hash>" line (copy it from the report it answers)');
end;

{ ---- output ---- }

function SourceJson(const pSource: TRcSource): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', KIND_NAMES[pSource.Kind]);
  Result.AddPair('dfm', pSource.Dfm);
  Result.AddPair('form', pSource.Form);
  Result.AddPair(if pSource.Kind = rskDataset then 'dataset' else 'view', pSource.Owner);
  Result.AddPair(if pSource.Kind = rskDataset then 'component' else 'column', pSource.Component);
  Result.AddPair('line', TJSONNumber.Create(pSource.Line));
end;

function NullableText(const pText: string): TJSONValue;
begin
  Result := if pText = '' then TJSONValue(TJSONNull.Create) else TJSONValue(TJSONString.Create(pText));
end;

function AlternativeJson(const pAlt: TRcAlternative; pEvent: Boolean): TJSONObject;
var
  VSources: TJSONArray;
  VSource: TRcSource;
  VVotes: TKindVotes;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', TJSONNumber.Create(pAlt.Id));
  Result.AddPair('value', if pAlt.IsDefault then TJSONValue(TJSONNull.Create) else TJSONValue(TJSONString.Create(pAlt.Value)));
  Result.AddPair('isDefault', TJSONBool.Create(pAlt.IsDefault));
  Result.AddPair('votes', TJSONNumber.Create(pAlt.Votes));
  VVotes := Default(TKindVotes);
  VSources := TJSONArray.Create;
  for VSource in pAlt.Sources do
  begin
    Inc(VVotes[VSource.Kind]);
    VSources.AddElement(SourceJson(VSource));
  end;
  Result.AddPair('datasetVotes', TJSONNumber.Create(VVotes[rskDataset]));
  Result.AddPair('gridVotes', TJSONNumber.Create(VVotes[rskGrid]));
  Result.AddPair('controlVotes', TJSONNumber.Create(VVotes[rskControl]));
  Result.AddPair('isCurrent', TJSONBool.Create(pAlt.IsCurrent));
  Result.AddPair('isFieldName', TJSONBool.Create(pAlt.IsFieldName));
  Result.AddPair('sources', VSources);
  if pEvent then
    Result.AddPair('diff', NullableText(pAlt.Diff));
end;

function RowJson(const pRow: TRcRow): TJSONObject;
var
  VAlts: TJSONArray;
  VAlt: TRcAlternative;
begin
  Result := TJSONObject.Create;
  Result.AddPair('key', pRow.Key);
  Result.AddPair('property', pRow.Prop);
  Result.AddPair('class', CLASS_NAMES[pRow.PropClass]);
  Result.AddPair('status', RcStatusName(pRow.Status));
  Result.AddPair('pickable', TJSONBool.Create(pRow.Current.HasRow and (pRow.Status not in [rcsSchemaDrift, rcsFormLocal])));
  Result.AddPair('current', NullableText(pRow.Current.Value));
  Result.AddPair('currentProvenance', NullableText(pRow.Current.Provenance));
  Result.AddPair('preselect', if pRow.PreselectId = NO_PRESELECT then TJSONValue(TJSONNull.Create)
    else TJSONValue(TJSONString.Create(pRow.Preselect)));
  Result.AddPair('preselectId', if pRow.PreselectId = NO_PRESELECT then TJSONValue(TJSONNull.Create)
    else TJSONValue(TJSONNumber.Create(pRow.PreselectId)));
  Result.AddPair('why', pRow.Why);
  Result.AddPair('silent', TJSONNumber.Create(pRow.Silent));
  if pRow.PropClass = rccEvent then
    Result.AddPair('identical', TJSONBool.Create(pRow.Identical));
  VAlts := TJSONArray.Create;
  for VAlt in pRow.Alternatives do
    VAlts.AddElement(AlternativeJson(VAlt, pRow.PropClass = rccEvent));
  Result.AddPair('alternatives', VAlts);
end;

function StringsJson(const pItems: TArray<string>): TJSONArray;
var
  VItem: string;
begin
  Result := TJSONArray.Create;
  for VItem in pItems do
    Result.Add(VItem);
end;

type
  TStatusCounts = array[TRcStatus] of Integer;

  TPropCount = record
    Rows: Integer;
    ByStatus: TStatusCounts;
  end;

function StatusCountsJson(const pCounts: TStatusCounts): TJSONObject;
var
  VStatus: TRcStatus;
begin
  Result := TJSONObject.Create;
  for VStatus := Low(TRcStatus) to High(TRcStatus) do
    Result.AddPair(RcStatusName(VStatus), TJSONNumber.Create(pCounts[VStatus]));
end;

function RuleJson(const pOptions: TRcOptions): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('preselect', 'majority');
  Result.AddPair('fieldNameCaption', 'last');
  Result.AddPair('ties', 'unselected');
  Result.AddPair('repositoryVotes', TJSONBool.Create(False));
  Result.AddPair('absentVotes', TJSONBool.Create(pOptions.AbsentVotes));
  Result.AddPair('formLocal', StringsJson([PROP_TAG, COL_VISIBLE]));
end;

function FieldJson(const pRow: TRcRow; out pRows: TJSONArray): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('table', pRow.TableName);
  Result.AddPair('field', pRow.FieldName);
  Result.AddPair('home', TJSONBool.Create(pRow.TableName.StartsWith('@')));
  Result.AddPair('inRepository', TJSONBool.Create(pRow.Current.HasRow));
  pRows := TJSONArray.Create;
  Result.AddPair('rows', pRows);
end;

function RcReportJson(const pHeader: TRcHeader; const pRows: TArray<TRcRow>; const pFilter: TRcFilter): TJSONObject;
var
  VTotals, VByProp, VPropJson: TJSONObject;
  VFields, VFieldRows: TJSONArray;
  VRow: TRcRow;
  VCounts: TStatusCounts;
  VLastField, VProp: string;
  VFieldCount, VListed: Integer;
  VVotes: TKindVotes;
  VAlt: TRcAlternative;
  VSource: TRcSource;
  VPropCounts: TDictionary<string, TPropCount>;
  VPropOrder: TList<string>;
  VPropCount: TPropCount;
begin
  Result := TJSONObject.Create;
  Result.AddPair('schema', RC_SCHEMA);
  Result.AddPair('repository', pHeader.Repository);
  Result.AddPair('repositorySchema', TJSONNumber.Create(pHeader.RepositorySchema));
  Result.AddPair('index', NullableText(pHeader.Index));
  Result.AddPair('dfms', TJSONNumber.Create(pHeader.Dfms));
  Result.AddPair('plan', pHeader.Plan);
  Result.AddPair('rule', RuleJson(pHeader.Options));
  FillChar(VCounts, SizeOf(VCounts), 0);
  VFields := TJSONArray.Create;
  VFieldRows := nil;
  VLastField := '';
  VFieldCount := 0;
  VListed := 0;
  VVotes := Default(TKindVotes);
  VByProp := TJSONObject.Create;
  VPropCounts := TDictionary<string, TPropCount>.Create;
  VPropOrder := TList<string>.Create;
  try
    for VRow in pRows do
    begin
      Inc(VCounts[VRow.Status]);
      for VAlt in VRow.Alternatives do
        for VSource in VAlt.Sources do
          Inc(VVotes[VSource.Kind]);
      if not RcListed(VRow, pFilter) then
        Continue;
      Inc(VListed);
      if not VPropCounts.TryGetValue(VRow.Prop, VPropCount) then
      begin
        VPropCount := Default(TPropCount);
        VPropOrder.Add(VRow.Prop);
      end;
      Inc(VPropCount.Rows);
      Inc(VPropCount.ByStatus[VRow.Status]);
      VPropCounts.AddOrSetValue(VRow.Prop, VPropCount);
      if FieldKey(VRow.TableName, VRow.FieldName) <> VLastField then
      begin
        VLastField := FieldKey(VRow.TableName, VRow.FieldName);
        Inc(VFieldCount);
        VFields.AddElement(FieldJson(VRow, VFieldRows));
      end;
      VFieldRows.AddElement(RowJson(VRow));
    end;
    VPropOrder.Sort;
    for VProp in VPropOrder do
    begin
      VPropCount := VPropCounts[VProp];
      VPropJson := StatusCountsJson(VPropCount.ByStatus);
      VPropJson.AddPair('rows', TJSONNumber.Create(VPropCount.Rows));
      VByProp.AddPair(VProp, VPropJson);
    end;
  finally
    VPropOrder.Free;
    VPropCounts.Free;
  end;
  VTotals := TJSONObject.Create;
  Result.AddPair('totals', VTotals);
  VTotals.AddPair('fields', TJSONNumber.Create(VFieldCount));
  VTotals.AddPair('rows', TJSONNumber.Create(VListed));
  VTotals.AddPair('allRows', TJSONNumber.Create(Length(pRows)));
  VTotals.AddPair('byStatus', StatusCountsJson(VCounts));
  VTotals.AddPair('byProperty', VByProp);
  VTotals.AddPair('sources', TJSONObject.Create.AddPair('dataset', TJSONNumber.Create(VVotes[rskDataset]))
    .AddPair('grid', TJSONNumber.Create(VVotes[rskGrid])).AddPair('control', TJSONNumber.Create(VVotes[rskControl])));
  Result.AddPair('fields', VFields);
  Result.AddPair('warnings', StringsJson(pHeader.Warnings));
end;

function OneLine(const pText: string): string;
begin
  Result := pText.Replace(#13#10, '\n').Replace(#10, '\n');
end;

function RcReportText(const pHeader: TRcHeader; const pRows: TArray<TRcRow>; const pFilter: TRcFilter): TArray<string>;
var
  VRow: TRcRow;
  VAlt: TRcAlternative;
  VCounts: array[TRcStatus] of Integer;
  VStatus: TRcStatus;
  VSources, VTotals, VWarning: string;
  VI, VListed: Integer;
begin
  Result := nil;
  FillChar(VCounts, SizeOf(VCounts), 0);
  VListed := 0;
  for VRow in pRows do
  begin
    Inc(VCounts[VRow.Status]);
    if not RcListed(VRow, pFilter) then
      Continue;
    Inc(VListed);
    Result := Result + [Format('%s  %s  current=%s  preselect=%s  (%s)%s', [VRow.Key, RcStatusName(VRow.Status),
      if VRow.Current.Value = '' then '-' else '"' + OneLine(VRow.Current.Value) + '"',
      if VRow.PreselectId = NO_PRESELECT then '-' else IntToStr(VRow.PreselectId), VRow.Why,
      if VRow.Silent > 0 then Format('  silent=%d', [VRow.Silent]) else ''])];
    for VAlt in VRow.Alternatives do
    begin
      VSources := '';
      for VI := 0 to Min(High(VAlt.Sources), TEXT_SOURCES_SHOWN - 1) do
        VSources := VSources + (if VSources = '' then '' else ', ') + KIND_NAMES[VAlt.Sources[VI].Kind] + ' ' +
          RcOriginText(VAlt.Sources[VI]);
      if Length(VAlt.Sources) > TEXT_SOURCES_SHOWN then
        VSources := VSources + Format(' (+%d more)', [Length(VAlt.Sources) - TEXT_SOURCES_SHOWN]);
      Result := Result + [Format('  [%d] %s  votes=%d%s  %s', [VAlt.Id,
        if VAlt.IsDefault then '(default)' else '"' + OneLine(VAlt.Value) + '"', VAlt.Votes,
        if VAlt.IsCurrent then '  current' else '', VSources])];
    end;
  end;
  VTotals := '';
  for VStatus := Low(TRcStatus) to High(TRcStatus) do
    VTotals := VTotals + (if VTotals = '' then '' else ', ') + Format('%s %d', [RcStatusName(VStatus), VCounts[VStatus]]);
  Result := Result + [Format('reconcile: %d rows listed of %d (%s); %d DFMs', [VListed, Length(pRows), VTotals,
    pHeader.Dfms])];
  for VWarning in pHeader.Warnings do
    Result := Result + ['warning: ' + VWarning];
  Result := Result + [PLAN_PREFIX + pHeader.Plan];
end;

initialization
  GInvariant := TFormatSettings.Invariant;

end.
