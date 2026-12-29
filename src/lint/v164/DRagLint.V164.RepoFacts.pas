unit DRagLint.V164.RepoFacts;

{ drag-lint 1.64 -- lane R0 REPO-FACTS (PLAN-RULES-165 section A, "One prerequisite"): the read-only facts of a
  project's field repository for the field-repo lint rules (R1: A1-A5, A14; R2: A6, A7; R3 in 1.65), and the
  "repository key" of every persistent field and grid column of the project's forms.

  Two halves:
    repository -- DL_FIELDS_INFO, DL_GRID_COLUMNS, DL_DATASETS_INFO, DL_ENUMVALUES and DL_EXCEPTIONS of the
                  .dlrepo the project names (DRagLint.Lint.SchemaRules.SchemaRepositoryOf), read once and kept
                  for the process until the file or its -wal changes (the cache shape of
                  DRagLint.V154.SCHEMA.Support.Refresh).
    forms      -- the components and their own (depth 0) properties of each .dfm of the index, from dfm_objects /
                  dfm_properties (no file is parsed), and RepoKeyOf: the repository table and field one component
                  stands for, keyed on what the REPOSITORY recorded, never on a SELECT re-parsed (PLAN risk G2).

  DFM shapes (verified 2026-12-02 on the ORM3 CLIENT index): a grid column is an object with a depth-0
  `DataBinding.FieldName` (TcxGridDBColumn, TcxGridDBBandedColumn, TcxDBTreeListColumn, TFDGPGridColumn), its
  parent_name is the view; a persistent field is an object whose class ends in `Field` with a depth-0 `FieldName`,
  its parent_name is the dataset; a view names `DataController.DataSource` (TDBGrid: `DataSource`) and a data
  source `DataSet`, both as idents; `dm.qry` (another module) is not followed. The form is the root object
  (parent_name ''), which is what DL_GRID_COLUMNS.FORM_NAME records. Values come unquoted.

  Nothing here writes: the repository is opened read-only and closed at once, the index only SELECTed. No
  extraction fact is needed (1.64 rule 11). }

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.FieldRepo.Exceptions
  ;

type
  /// <summary>One DL_FIELDS_INFO row, as the lint rules read it.</summary>
  /// <remarks>
  /// Names (Table, Field, LookupDataset ...) keep the repository's spelling; every lookup by name is
  /// case-insensitive. A column the repository's schema does not have reads as '' / 0 / False.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V164.REPO.Lookup.LookupFact (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.RepoFacts.TLintRepoFacts.FindField (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TLintRepoFacts.ReadFields (DRagLint.V164.RepoFacts.pas), DRagLint.V165.REPO.Ext.FieldFact (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.FieldFact (DRagLint.V165.REPO.Ext2.pas) (+19 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2, DRagLint.V220.TypedRules2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoFieldFact = record
    /// <summary>TABLE_NAME and FIELD_NAME: the key of the row.</summary>
    Table: string;
    Field: string;
    /// <summary>DISPLAY_LABEL; '' = none recorded.</summary>
    DisplayLabel: string;
    /// <summary>VISIBLE (default True).</summary>
    Visible: Boolean;
    /// <summary>DISPLAY_FORMAT and EDIT_FORMAT; '' = none.</summary>
    DisplayFormat: string;
    EditFormat: string;
    /// <summary>NULL_FLAG: 1 = NOT NULL; 0 = nullable or unknown.</summary>
    NullFlag: Integer;
    /// <summary>CHAR_LENGTH of a text column; 0 = unknown or not text.</summary>
    CharLength: Integer;
    /// <summary>FIELD_KIND: 1 data, 2 calc, 3 lookup, 4 internal-calc, 5 aggregate, 10 graphical; 0 = unknown.</summary>
    FieldKind: Integer;
    /// <summary>PRIMARY_KEY.</summary>
    PrimaryKey: Boolean;
    /// <summary>SEQUENCE_NAME; '' = none (a generator fills the field when set).</summary>
    SequenceName: string;
    /// <summary>ISLOOKUP, ISENUM and ENUMTYPE.</summary>
    IsLookup: Boolean;
    IsEnum: Boolean;
    EnumType: string;
    /// <summary>The lookup wiring: DESTTABLE, SOURCEKEY, DESTKEY, DESTVALUE, LOOKUP_DATASET (a component name).</summary>
    DestTable: string;
    SourceKey: string;
    DestKey: string;
    DestValue: string;
    LookupDataset: string;
    /// <summary>UNBOUND_KIND; '' = a bound field.</summary>
    UnboundKind: string;
    /// <summary>The handler bodies the repository stores for the field (v165 R3a, repo-handler-orphan): ONGETTEXT_BODY,
    /// ONSETTEXT_BODY, ONVALIDATE_BODY, ONCHANGE_BODY, GRID_DISPLAYTEXT_BODY, GRID_DRAWCELL_BODY; '' = none or column absent.</summary>
    OnGetTextBody: string;
    OnSetTextBody: string;
    OnValidateBody: string;
    OnChangeBody: string;
    GridDisplayTextBody: string;
    GridDrawCellBody: string;
  end;

  /// <summary>One DL_GRID_COLUMNS row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.REPO.Dfm.CheckCaption (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.FindGridColumn (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TLintRepoFacts.ReadColumns (DRagLint.V164.RepoFacts.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.RepoFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoGridColumn = record
    /// <summary>FORM_NAME (the form's root object name), VIEW_NAME, COLUMN_NAME: the key of the row.</summary>
    Form: string;
    View: string;
    Column: string;
    /// <summary>TABLE_NAME and FIELD_NAME the column was recorded bound to; either may be ''.</summary>
    Table: string;
    Field: string;
    /// <summary>CAPTION; '' = none recorded.</summary>
    Caption: string;
    /// <summary>WIDTH; 0 = none recorded.</summary>
    Width: Integer;
    /// <summary>VIEW_CLASS and PROPERTIES_CLASS_NAME; '' = none recorded.</summary>
    ViewClass: string;
    PropertiesClass: string;
    /// <summary>COLUMN_INDEX.</summary>
    ColumnIndex: Integer;
  end;

  /// <summary>One DL_DATASETS_INFO row. The repository keys it by DS_ID only; lint finds it by UPDATE_TABLE_NAME.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.REPO.Dfm.CheckUpdateTable (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.Create (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.FindDatasetInfo (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TLintRepoFacts.ReadDatasets (DRagLint.V164.RepoFacts.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoDatasetInfo = record
    DsId: Integer;
    UpdateTable: string;
    KeyField: string;
    NameGenerator: string;
    SelectSql: string;
  end;

  /// <summary>One DL_ENUMVALUES row.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.Create (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.EnumValuesOf (DRagLint.V164.RepoFacts.pas) ?, DRagLint.V164.RepoFacts.TLintRepoFacts.ReadEnums (DRagLint.V164.RepoFacts.pas), DRagLint.V165.REPO.Ext2.CheckEnum (DRagLint.V165.REPO.Ext2.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext2, DRagLint.V220.TypedRules2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoEnumValue = record
    EnumType: string;
    Order: Integer;
    Name: string;
    EString: string;
    Value: Integer;
  end;

  /// <summary>The field repository of a project, read-only, as the field-repo lint rules see it.</summary>
  /// <remarks>
  /// Immutable once returned; safe to share between threads. Obtained from LintRepoFactsOf (cached) or
  /// LoadLintRepoFacts (not cached).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.RepoDfmFindings (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.CheckProp (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.REPO.Lookup.LookupFact (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.REPO.Lookup.Silenced (DRagLint.V164.REPO.Lookup.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2, DRagLint.V220.TypedRules2</para>
  /// <para>Implemented by: TLintRepoFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ILintRepoFacts = interface
    ['{6F0C9C3E-2A52-4D7B-9C3B-7E1F5A0D4B21}']
    /// <summary>The repository file the facts were read from.</summary>
    /// <returns>The path as located; never ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RepoFile: string;
    /// <summary>The cache key: file, stamp of the file and of its -wal.</summary>
    /// <returns>&lt;file&gt;|&lt;stamp&gt;|&lt;wal stamp&gt;.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.RepoFacts.FormFor (DRagLint.V164.RepoFacts.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StampKey: string;
    /// <summary>True when DL_FIELDS_INFO has at least one row of the table (case-insensitive).</summary>
    /// <param name="pTable">Table name.</param>
    /// <returns>False for an unknown table.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Resolve (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.RepoFacts.TRepoForm.Resolve (DRagLint.V164.RepoFacts.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function KnowsTable(const pTable: string): Boolean;
    /// <summary>The DL_FIELDS_INFO row of a table and field (case-insensitive).</summary>
    /// <param name="pTable">Table name.</param>
    /// <param name="pField">Field name.</param>
    /// <param name="pFact">The row; Default when not found.</param>
    /// <returns>True when the row exists.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Resolve (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.LookupFact (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.FieldFact (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.CheckDataset (DRagLint.V165.REPO.Ext2.pas), DRagLint.V165.REPO.Ext2.FieldFact (DRagLint.V165.REPO.Ext2.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindField(const pTable, pField: string; out pFact: TRepoFieldFact): Boolean;
    /// <summary>Every DL_FIELDS_INFO row of a table, in repository order; empty when the table is unknown.</summary>
    /// <param name="pTable">Table name.</param>
    /// <returns>The rows; nil when none.</returns>
    function FieldsOf(const pTable: string): TArray<TRepoFieldFact>;
    /// <summary>Every DL_FIELDS_INFO row whose LOOKUP_DATASET is the component (case-insensitive).</summary>
    /// <param name="pLookupDataset">The lookup dataset component name.</param>
    /// <returns>The rows; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.RepoFacts.TRepoForm.Resolve (DRagLint.V164.RepoFacts.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupFieldsOf(const pLookupDataset: string): TArray<TRepoFieldFact>;
    /// <summary>Every DL_FIELDS_INFO row.</summary>
    /// <returns>A copy of the rows, by table and field.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.REPO.Ext2.CheckUnused (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AllFields: TArray<TRepoFieldFact>;
    /// <summary>The DL_GRID_COLUMNS row of a form's column component (case-insensitive; the view is not needed:
    /// component names are unique in a form).</summary>
    /// <param name="pForm">The form's root object name.</param>
    /// <param name="pColumn">The column component name.</param>
    /// <param name="pColumnRow">The row; Default when not found.</param>
    /// <returns>True when the row exists.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.CheckCaption (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.RepoFacts.TRepoForm.RepoKeyOf (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TRepoForm.Resolve (DRagLint.V164.RepoFacts.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindGridColumn(const pForm, pColumn: string; out pColumnRow: TRepoGridColumn): Boolean;
    /// <summary>Every DL_GRID_COLUMNS row of a form.</summary>
    /// <param name="pForm">The form's root object name.</param>
    /// <returns>The rows by view and COLUMN_INDEX; nil when none.</returns>
    function GridColumnsOf(const pForm: string): TArray<TRepoGridColumn>;
    /// <summary>The DL_DATASETS_INFO row whose UPDATE_TABLE_NAME is the table (case-insensitive).</summary>
    /// <param name="pUpdateTable">Table name.</param>
    /// <param name="pInfo">The row; Default when none or more than one row names the table.</param>
    /// <returns>True when exactly one row names the table.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.CheckUpdateTable (DRagLint.V164.REPO.Dfm.pas), DRagLint.V165.REPO.Ext2.CheckDataset (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindDatasetInfo(const pUpdateTable: string; out pInfo: TRepoDatasetInfo): Boolean;
    /// <summary>The DL_ENUMVALUES rows of an enum type, by EORDER; empty when none.</summary>
    /// <param name="pEnumType">ENUMTYPE.</param>
    /// <returns>The rows; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.REPO.Ext2.CheckEnum (DRagLint.V165.REPO.Ext2.pas), DRagLint.V220.TypedRules2.CheckEnumSite (DRagLint.V220.TypedRules2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.Excepted"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EnumValuesOf(const pEnumType: string): TArray<TRepoEnumValue>;
    /// <summary>True when a DL_EXCEPTIONS row silences the finding (DRagLint.FieldRepo.Exceptions.IsExcepted).</summary>
    /// <param name="pFinding">Rule, DatasetKey (`&lt;unit&gt;.&lt;component&gt;`, IRepoForm.DatasetKey), table, field, property.</param>
    /// <returns>True when the finding is to be dropped.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.Silenced (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.Silenced (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.Silenced (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.AllFields"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.EnumValuesOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FieldsOf"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindDatasetInfo"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.ILintRepoFacts.FindField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Excepted(const pFinding: TFrFinding): Boolean;
  end;

  /// <summary>One own (depth 0) property of a DFM component, from dfm_properties.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.REPO.Lookup.IsLookupComponent (DRagLint.V164.REPO.Lookup.pas) ?, DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas) ?, DRagLint.V164.RepoFacts.ReadComponents (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TRepoDfmComponent.Prop (DRagLint.V164.RepoFacts.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoDfmProp = record
    /// <summary>Dotted name as the DFM writes it: `FieldName`, `DataBinding.FieldName`, `Properties.MaxLength`.</summary>
    Name: string;
    /// <summary>The value, unquoted ('' doubled quotes undone).</summary>
    Value: string;
    /// <summary>dfm_properties.value_kind: string, integer, ident, ...</summary>
    Kind: string;
    /// <summary>Where the property stands in the .dfm (1-based, as findings want them).</summary>
    Line: Integer;
    Col: Integer;
    EndLine: Integer;
    EndCol: Integer;
  end;

  /// <summary>What a component is to the field-repo rules.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.RoleOf (DRagLint.V164.RepoFacts.pas), DRagLint.V165.REPO.Ext.EventsOf (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.FormatProp (DRagLint.V165.REPO.Ext2.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoDfmRole = (rdrOther, rdrField, rdrGridColumn);

  /// <summary>One component of a form, from dfm_objects, with its own properties.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V164.REPO.Dfm.IsDataField (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.REPO.Dfm.Resolve (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.RepoFacts.ReadComponents (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TRepoForm.FindComponent (DRagLint.V164.RepoFacts.pas) (+37 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoDfmComponent = record
    Name: string;
    ClassName: string;
    /// <summary>The enclosing object: the dataset of a field, the view of a column; '' for the form.</summary>
    ParentName: string;
    Role: TRepoDfmRole;
    /// <summary>Where the object starts in the .dfm.</summary>
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    /// <summary>Depth-0 properties in DFM order.</summary>
    Props: TArray<TRepoDfmProp>;
    /// <summary>The property of that name (case-insensitive).</summary>
    /// <param name="pName">Dotted property name.</param>
    /// <param name="pProp">The property; Default when not stated.</param>
    /// <returns>False when the DFM does not state it (the published default applies).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.IsLookupComponent (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.RepoFacts.RoleOf (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TRepoDfmComponent.Value (DRagLint.V164.RepoFacts.pas) (+2 more)</para>
    /// <para>Calls: Default, System.SysUtils.SameText/2</para>
    /// <para>Returns: True; False</para>
    /// <para>Reads: Props</para>
    /// <para>Mutates: pProp (out)</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.TRepoDfmComponent.Value"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Prop(const pName: string; out pProp: TRepoDfmProp): Boolean;
    /// <summary>The value of the property.</summary>
    /// <param name="pName">Dotted property name.</param>
    /// <returns>The unquoted value; '' when the DFM does not state it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.CheckCaption (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.CheckRequired (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.CheckSize (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.CheckUpdateTable (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.IsDataField (DRagLint.V164.REPO.Dfm.pas) (+11 more)</para>
    /// <para>Calls: DRagLint.V164.RepoFacts.TRepoDfmComponent.Prop</para>
    /// <para>Returns: if Prop(pName, VProp) then VProp.Value</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.TRepoDfmComponent.Prop"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Value(const pName: string): string;
  end;

  /// <summary>Where the repository table of a dataset came from.</summary>
  /// <remarks>
  /// rtsGridRows: DL_GRID_COLUMNS rows of the columns of views bound to it all record one table;
  /// rtsLookupRows: its persistent lookup fields match DL_FIELDS_INFO rows (FIELD_NAME + LOOKUP_DATASET) of one table;
  /// rtsDfmTable: the DFM states UpdateOptions.UpdateTableName (else TableName) and the repository knows that table;
  /// rtsConflict: two of these, or two rows of one, name different tables -- the rules stay silent.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.RepoFacts.pas), DRagLint.V164.RepoFacts.TRepoForm.DatasetTable (DRagLint.V164.RepoFacts.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoTableSource = (rtsNone, rtsGridRows, rtsLookupRows, rtsDfmTable, rtsConflict);

  /// <summary>The repository coordinates of one persistent field or grid column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.REPO.Dfm.pas) ?, DRagLint.V164.REPO.Lookup.LookupFact (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.RepoFacts.TRepoForm.RepoKeyOf (DRagLint.V164.RepoFacts.pas), DRagLint.V165.REPO.Ext.FieldFact (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.FieldFact (DRagLint.V165.REPO.Ext2.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRepoKey = record
    /// <summary>Repository table, upper case; '' = unresolved (then RepoKeyOf returns False).</summary>
    Table: string;
    /// <summary>The field the DFM binds NOW: FieldName of a field, DataBinding.FieldName of a column.</summary>
    Field: string;
    /// <summary>DL_GRID_COLUMNS.FIELD_NAME recorded for the column; '' for a field or an unrecorded column.</summary>
    RecordedField: string;
    /// <summary>True when a DL_GRID_COLUMNS row exists for the column.</summary>
    ColumnRow: Boolean;
    /// <summary>The dataset component: parent of a field, the view's DataSource.DataSet of a column ('' when it is
    /// in another module or not wired).</summary>
    Dataset: string;
    /// <summary>How Table was found. A recorded column row with a TABLE_NAME gives rtsGridRows directly.</summary>
    TableSource: TRepoTableSource;
  end;

  /// <summary>One form (.dfm) of the index, with the repository keys of its components.</summary>
  /// <remarks>
  /// Immutable; cached per index file and sha256 and per repository stamp. Thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.RepoDfmFindings (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.CheckProp (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas), DRagLint.V164.REPO.Lookup.Silenced (DRagLint.V164.REPO.Lookup.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.V164.REPO.Dfm, DRagLint.V164.REPO.Lookup, DRagLint.V164.RepoFacts, DRagLint.V165.REPO.Ext, DRagLint.V165.REPO.Ext2</para>
  /// <para>Implemented by: TRepoForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IRepoForm = interface
    ['{B3D1E4A7-5C6F-4E21-8A9D-0C2B7F3E6D54}']
    /// <summary>files.id of the .dfm.</summary>
    /// <returns>The id in the index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.MakeFinding (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.MakeFinding (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileId: Int64;
    /// <summary>files.path of the .dfm.</summary>
    /// <returns>The path as indexed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.MakeFinding (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.MakeFinding (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.MakeFinding (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.FileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DfmPath: string;
    /// <summary>The root object name (DL_GRID_COLUMNS.FORM_NAME).</summary>
    /// <returns>'' only for a .dfm without a root object row.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.CheckCaption (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FormName: string;
    /// <summary>The .dfm base name without extension (the unit part of a DL_EXCEPTIONS DatasetKey).</summary>
    /// <returns>For example uCust.</returns>
    function FormUnit: string;
    /// <summary>Every component, root included, in DFM order.</summary>
    /// <returns>A copy of the array.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.CheckForm (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.CheckForm (DRagLint.V165.REPO.Ext2.pas) (+1 more)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.FileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Components: TArray<TRepoDfmComponent>;
    /// <summary>The component of that name (case-insensitive).</summary>
    /// <param name="pName">Component name.</param>
    /// <param name="pComp">The component; Default when not found.</param>
    /// <returns>True when the form has it.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V165.REPO.Ext.ColumnEditable (DRagLint.V165.REPO.Ext.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindComponent(const pName: string; out pComp: TRepoDfmComponent): Boolean;
    /// <summary>The dataset a view or grid is bound to: DataController.DataSource (else DataSource) -> DataSet.</summary>
    /// <param name="pView">View, grid or tree list component name.</param>
    /// <returns>'' when not wired, or wired to a component of another module (`dm.ds`).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.FileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DatasetOfView(const pView: string): string;
    /// <summary>The repository table of a dataset component of this form.</summary>
    /// <param name="pDataset">Dataset component name.</param>
    /// <param name="pTable">Upper-case table; '' unless the result is rtsGridRows, rtsLookupRows or rtsDfmTable.</param>
    /// <returns>Where it came from; rtsNone / rtsConflict = unresolved.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.RecordedTableOf (DRagLint.V164.REPO.Dfm.pas), DRagLint.V165.REPO.Ext2.CheckDataset (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.FileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DatasetTable(const pDataset: string; out pTable: string): TRepoTableSource;
    /// <summary>The repository key of a persistent field or grid column.</summary>
    /// <param name="pComponent">Component name.</param>
    /// <param name="pKey">Filled as far as known even when the result is False.</param>
    /// <returns>True when the component is a field or column, has a FieldName and its table is resolved.</returns>
    /// <remarks>
    /// A column with a recorded DL_GRID_COLUMNS row whose TABLE_NAME is set takes that table; any other
    /// column takes its view's dataset table, a field its parent dataset's (DatasetTable).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Resolve (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.LookupFact (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.FieldFact (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.FieldFact (DRagLint.V165.REPO.Ext2.pas)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetKey"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RepoKeyOf(const pComponent: string; out pKey: TRepoKey): Boolean;
    /// <summary>The DatasetKey of TFrFinding / DL_EXCEPTIONS.</summary>
    /// <param name="pDataset">Dataset component name.</param>
    /// <returns>`&lt;unit&gt;.&lt;dataset&gt;`.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.REPO.Dfm.Report (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.Silenced (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.Silenced (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.CheckDataset (DRagLint.V165.REPO.Ext2.pas), DRagLint.V165.REPO.Ext2.CheckEnum (DRagLint.V165.REPO.Ext2.pas) (+2 more)</para>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.Components"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetOfView"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DatasetTable"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.DfmPath"/>
    /// <seealso cref="DRagLint.V164.RepoFacts.IRepoForm.FileId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DatasetKey(const pDataset: string): string;
  end;

/// <summary>The field repository facts of the project an index belongs to, cached for the process.</summary>
/// <param name="pStore">The project index; nil or a non-SQLite store gives nil.</param>
/// <returns>nil when the project names no repository, or it is missing or unreadable (silent: one stderr note per
/// process, always for a configured repository that cannot be read, else only with DRAGLINT_DEBUG; none with --quiet).</returns>
/// <remarks>
/// The repository is located as the schema rules do (SchemaRepositoryOf: --project of the command line,
/// the manifest, or the index's own project) at most every 2 s per index, and re-read only when the file or its
/// -wal changes. A failed read is retried on the next call. Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V164.REPO.Dfm.TV164REPODfmRules.CheckProject (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject (DRagLint.V165.REPO.Ext2.pas), DRagLint.V220.TypedRules2.TV220TypedRules2.CheckFile (DRagLint.V220.TypedRules2.pas)</para>
/// <para>Calls: DRagLint.Lint.SchemaRules.SchemaRepositoryOf, DRagLint.Storage.SQLite.TSQLiteSymbolStore.DbPath, DRagLint.V164.RepoFacts.Refresh, GetTickCount64, System.SysUtils.SameText/2</para>
/// <para>Returns: nil; GFacts</para>
/// <seealso cref="DRagLint.Lint.SchemaRules.SchemaRepositoryOf"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.DbPath"/>
/// <seealso cref="DRagLint.V164.RepoFacts.Refresh"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LintRepoFactsOf(const pStore: ISymbolStore): ILintRepoFacts;

/// <summary>Reads a field repository file into facts, without the cache.</summary>
/// <param name="pRepoFile">The .dlrepo file; '' = none.</param>
/// <param name="pNote">Why the result is nil; '' when it is not.</param>
/// <returns>nil when the file is '' / missing / unreadable or has no DL_FIELDS_INFO.</returns>
/// <remarks>
/// Opens the file read-only and closes it before returning. For tests and one-off callers.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.V164.RepoFacts.KeyOfRepo, DRagLint.V164.RepoFacts.LoadKeyed</para>
/// <para>Returns: LoadKeyed(pRepoFile, KeyOfRepo(pRepoFile), pNote, VBroken)</para>
/// <seealso cref="DRagLint.V164.RepoFacts.KeyOfRepo"/>
/// <seealso cref="DRagLint.V164.RepoFacts.LoadKeyed"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadLintRepoFacts(const pRepoFile: string; out pNote: string): ILintRepoFacts;  // dl:ok unused-public-symbol@958e -- used by the stand-alone test program of this unit, which no index of the engine holds

/// <summary>Every form (.dfm) of the index with the repository keys of its components.</summary>
/// <param name="pStore">The project index (SQLite); otherwise the result is empty.</param>
/// <param name="pFacts">The repository facts; nil gives an empty result.</param>
/// <returns>One IRepoForm per .dfm that has at least one object row, by path.</returns>
/// <remarks>
/// Cached per (index, file id, sha256, repository stamp); a reindexed or edited form is rebuilt. Thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V164.REPO.Dfm.RepoDfmFindings (DRagLint.V164.REPO.Dfm.pas), DRagLint.V164.REPO.Lookup.TV164RepoLookupRules.CheckProject (DRagLint.V164.REPO.Lookup.pas), DRagLint.V165.REPO.Ext.TV165RepoExtRules.CheckProject (DRagLint.V165.REPO.Ext.pas), DRagLint.V165.REPO.Ext2.TV165RepoExt2Rules.CheckProject (DRagLint.V165.REPO.Ext2.pas)</para>
/// <para>Calls: DRagLint.V164.RepoFacts.FormsWhere</para>
/// <para>Returns: FormsWhere(pStore, pFacts, 0)</para>
/// <seealso cref="DRagLint.V164.RepoFacts.FormsWhere"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoFormsOf(const pStore: ISymbolStore; const pFacts: ILintRepoFacts): TArray<IRepoForm>;

/// <summary>One form of the index by its file id.</summary>
/// <param name="pStore">The project index (SQLite).</param>
/// <param name="pDfmFileId">files.id of a .dfm.</param>
/// <param name="pFacts">The repository facts; nil gives nil.</param>
/// <returns>nil when the id is not a .dfm with object rows.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.V164.RepoFacts.FormsWhere</para>
/// <para>Returns: nil; VForms[0]</para>
/// <seealso cref="DRagLint.V164.RepoFacts.FormsWhere"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RepoFormOf(const pStore: ISymbolStore; pDfmFileId: Int64; const pFacts: ILintRepoFacts): IRepoForm;  // dl:ok unused-public-symbol@26e3 -- used by the stand-alone test program of this unit, which no index of the engine holds

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils
  , System.IOUtils
  , System.DateUtils
  , System.Generics.Collections
  , Winapi.Windows
  , Data.DB
  , FireDAC.Comp.Client
  , FireDAC.Stan.Error
  , FireDAC.Stan.Param
  , DRagLint.Storage.SQLite
  , DRagLint.Lint.SchemaRules
  ;

const
  LOCATE_TTL_MS = 2000;      // how long a located repository path is trusted inside one run
  SQL_DFM_FILES = 'SELECT id, path, sha256 FROM files WHERE lower(path) LIKE ''%.dfm'' ORDER BY path';
  SQL_DFM_FILE = 'SELECT id, path, sha256 FROM files WHERE lower(path) LIKE ''%.dfm'' AND id = :id';
  FIELD_CLASS_SUFFIX = 'Field';
  PROP_FIELD_NAME = 'FieldName';
  PROP_COLUMN_FIELD = 'DataBinding.FieldName';
  PROP_VIEW_SOURCE = 'DataController.DataSource';
  PROP_GRID_SOURCE = 'DataSource';
  PROP_DATASET = 'DataSet';
  PROP_UPDATE_TABLE = 'UpdateOptions.UpdateTableName';
  PROP_TABLE_NAME = 'TableName';
  PROP_FIELD_KIND = 'FieldKind';
  PROP_LOOKUP_DATASET = 'LookupDataSet';
  KIND_LOOKUP = 'fkLookup';
  KEY_SEP = '|';
  MODULE_SEP = '.';
  NO_STAMP = '-';

{ ---- small helpers ---- }

function Up(const pText: string): string;
begin
  Result := UpperCase(Trim(pText));
end;

function Key2(const pA, pB: string): string;
begin
  Result := Up(pA) + KEY_SEP + Up(pB);
end;

function Unquote(const pValue: string): string;
begin
  Result := Trim(pValue);
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result := StringReplace(Copy(Result, 2, Length(Result) - 2), '''''', '''', [rfReplaceAll]);
end;

function StampOf(const pFile: string): string;
begin
  Result := if TFile.Exists(pFile) then Format('%d|%d', [DateTimeToUnix(TFile.GetLastWriteTimeUtc(pFile)), TFile.GetSize(pFile)])
    else NO_STAMP;
end;

{ A column of the current row by name; '' when the repository's schema has no such column or it is NULL. }
function ColStr(pQuery: TFDQuery; const pName: string): string;
var
  VField: TField;
begin
  VField := pQuery.FindField(pName);
  Result := if (VField = nil) or VField.IsNull then '' else Trim(VField.AsString);
end;

function ColInt(pQuery: TFDQuery; const pName: string; pDefault: Integer = 0): Integer;
begin
  Result := StrToIntDef(ColStr(pQuery, pName), pDefault);
end;

{ A BOOLEAN column of the repository comes back as ftBoolean (AsString 'True' / 'False'), an older file may hold 0 / 1. }
function ColBool(pQuery: TFDQuery; const pName: string; pDefault: Boolean): Boolean;
var
  VField: TField;
begin
  VField := pQuery.FindField(pName);
  if (VField = nil) or VField.IsNull then
    Result := pDefault
  else if VField.DataType = ftBoolean then
    Result := VField.AsBoolean
  else
    Result := StrToIntDef(Trim(VField.AsString), Ord(pDefault)) <> 0;
end;

type
  { appends to an array held in a dictionary }
  TMapHelp = record
    class procedure AddTo<T>(pMap: TDictionary<string, TArray<T>>; const pKey: string; const pItem: T); static;
  end;

class procedure TMapHelp.AddTo<T>(pMap: TDictionary<string, TArray<T>>; const pKey: string; const pItem: T);
var
  VList: TArray<T>;
begin
  if not pMap.TryGetValue(pKey, VList) then
    VList := nil;
  pMap.AddOrSetValue(pKey, VList + [pItem]);
end;

{ ---- TRepoDfmComponent ---- }

function TRepoDfmComponent.Prop(const pName: string; out pProp: TRepoDfmProp): Boolean;
var
  VProp: TRepoDfmProp;
begin
  for VProp in Props do
    if SameText(VProp.Name, pName) then
    begin
      pProp := VProp;
      Exit(True);
    end;
  pProp := Default(TRepoDfmProp);
  Result := False;
end;

function TRepoDfmComponent.Value(const pName: string): string;
var
  VProp: TRepoDfmProp;
begin
  Result := if Prop(pName, VProp) then VProp.Value else '';
end;

{ ---- the repository ---- }

type
  TLintRepoFacts = class(TInterfacedObject, ILintRepoFacts)
  private
    FRepoFile: string;
    FStampKey: string;
    FFields: TArray<TRepoFieldFact>;
    FFieldIndex: TDictionary<string, Integer>;
    FByTable: TDictionary<string, TArray<TRepoFieldFact>>;
    FByLookup: TDictionary<string, TArray<TRepoFieldFact>>;
    FColumns: TDictionary<string, TRepoGridColumn>;
    FColumnsByForm: TDictionary<string, TArray<TRepoGridColumn>>;
    FDatasets: TDictionary<string, TArray<TRepoDatasetInfo>>;
    FEnums: TDictionary<string, TArray<TRepoEnumValue>>;
    FExceptions: TArray<TFrException>;
    procedure ReadFields(pRepo: TFDConnection);
    procedure ReadColumns(pRepo: TFDConnection);
    procedure ReadDatasets(pRepo: TFDConnection);
    procedure ReadEnums(pRepo: TFDConnection);
  public
    constructor Create(const pRepoFile, pStampKey: string);
    destructor Destroy; override;
    procedure Load(pRepo: TFDConnection);
    function RepoFile: string;
    function StampKey: string;
    function KnowsTable(const pTable: string): Boolean;
    function FindField(const pTable, pField: string; out pFact: TRepoFieldFact): Boolean;
    function FieldsOf(const pTable: string): TArray<TRepoFieldFact>;
    function LookupFieldsOf(const pLookupDataset: string): TArray<TRepoFieldFact>;
    function AllFields: TArray<TRepoFieldFact>;
    function FindGridColumn(const pForm, pColumn: string; out pColumnRow: TRepoGridColumn): Boolean;
    function GridColumnsOf(const pForm: string): TArray<TRepoGridColumn>;
    function FindDatasetInfo(const pUpdateTable: string; out pInfo: TRepoDatasetInfo): Boolean;
    function EnumValuesOf(const pEnumType: string): TArray<TRepoEnumValue>;
    function Excepted(const pFinding: TFrFinding): Boolean;
  end;

function TableExists(pRepo: TFDConnection; const pName: string): Boolean;
var
  VQuery: TFDQuery;
begin
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.SQL.Text := 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = :n';
    BindText(VQuery.ParamByName('n'), pName);
    VQuery.Open;
    Result := not VQuery.Eof;
  finally
    VQuery.Free;
  end;
end;

{ Calls pRow for every row of pSql, a SELECT over the repository table pTable; nothing when the table does not exist
  (an older schema). }
procedure ForEachRow(pRepo: TFDConnection; const pTable, pSql: string; const pRow: TProc<TFDQuery>);
var
  VQuery: TFDQuery;
begin
  if not TableExists(pRepo, pTable) then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(pSql);
    while not VQuery.Eof do
    begin
      pRow(VQuery);
      VQuery.Next;
    end;
    VQuery.Close;
  finally
    VQuery.Free;
  end;
end;

constructor TLintRepoFacts.Create(const pRepoFile, pStampKey: string);
begin
  inherited Create;
  FRepoFile := pRepoFile;
  FStampKey := pStampKey;
  FFieldIndex := TDictionary<string, Integer>.Create;
  FByTable := TDictionary<string, TArray<TRepoFieldFact>>.Create;
  FByLookup := TDictionary<string, TArray<TRepoFieldFact>>.Create;
  FColumns := TDictionary<string, TRepoGridColumn>.Create;
  FColumnsByForm := TDictionary<string, TArray<TRepoGridColumn>>.Create;
  FDatasets := TDictionary<string, TArray<TRepoDatasetInfo>>.Create;
  FEnums := TDictionary<string, TArray<TRepoEnumValue>>.Create;
end;

destructor TLintRepoFacts.Destroy;
begin
  FEnums.Free;
  FDatasets.Free;
  FColumnsByForm.Free;
  FColumns.Free;
  FByLookup.Free;
  FByTable.Free;
  FFieldIndex.Free;
  inherited;
end;

procedure TLintRepoFacts.ReadFields(pRepo: TFDConnection);
begin
  ForEachRow(pRepo, 'DL_FIELDS_INFO', 'SELECT * FROM DL_FIELDS_INFO ORDER BY TABLE_NAME, FIELD_NAME',
    procedure(VQuery: TFDQuery)
    var
      VFact: TRepoFieldFact;
    begin
      VFact := Default(TRepoFieldFact);
      VFact.Table := ColStr(VQuery, 'TABLE_NAME');
      VFact.Field := ColStr(VQuery, 'FIELD_NAME');
      VFact.DisplayLabel := ColStr(VQuery, 'DISPLAY_LABEL');
      VFact.Visible := ColBool(VQuery, 'VISIBLE', True);
      VFact.DisplayFormat := ColStr(VQuery, 'DISPLAY_FORMAT');
      VFact.EditFormat := ColStr(VQuery, 'EDIT_FORMAT');
      VFact.NullFlag := ColInt(VQuery, 'NULL_FLAG');
      VFact.CharLength := ColInt(VQuery, 'CHAR_LENGTH');
      VFact.FieldKind := ColInt(VQuery, 'FIELD_KIND');
      VFact.PrimaryKey := ColBool(VQuery, 'PRIMARY_KEY', False);
      VFact.SequenceName := ColStr(VQuery, 'SEQUENCE_NAME');
      VFact.IsLookup := ColBool(VQuery, 'ISLOOKUP', False);
      VFact.IsEnum := ColBool(VQuery, 'ISENUM', False);
      VFact.EnumType := ColStr(VQuery, 'ENUMTYPE');
      VFact.DestTable := ColStr(VQuery, 'DESTTABLE');
      VFact.SourceKey := ColStr(VQuery, 'SOURCEKEY');
      VFact.DestKey := ColStr(VQuery, 'DESTKEY');
      VFact.DestValue := ColStr(VQuery, 'DESTVALUE');
      VFact.LookupDataset := ColStr(VQuery, 'LOOKUP_DATASET');
      VFact.UnboundKind := ColStr(VQuery, 'UNBOUND_KIND');
      VFact.OnGetTextBody := ColStr(VQuery, 'ONGETTEXT_BODY');
      VFact.OnSetTextBody := ColStr(VQuery, 'ONSETTEXT_BODY');
      VFact.OnValidateBody := ColStr(VQuery, 'ONVALIDATE_BODY');
      VFact.OnChangeBody := ColStr(VQuery, 'ONCHANGE_BODY');
      VFact.GridDisplayTextBody := ColStr(VQuery, 'GRID_DISPLAYTEXT_BODY');
      VFact.GridDrawCellBody := ColStr(VQuery, 'GRID_DRAWCELL_BODY');
      FFieldIndex.AddOrSetValue(Key2(VFact.Table, VFact.Field), Length(FFields));
      FFields := FFields + [VFact];
      TMapHelp.AddTo<TRepoFieldFact>(FByTable, Up(VFact.Table), VFact);
      if VFact.LookupDataset <> '' then
        TMapHelp.AddTo<TRepoFieldFact>(FByLookup, Up(VFact.LookupDataset), VFact);
    end);
end;

procedure TLintRepoFacts.ReadColumns(pRepo: TFDConnection);
begin
  ForEachRow(pRepo, 'DL_GRID_COLUMNS', 'SELECT * FROM DL_GRID_COLUMNS ORDER BY FORM_NAME, VIEW_NAME, COLUMN_INDEX',
    procedure(VQuery: TFDQuery)
    var
      VCol: TRepoGridColumn;
    begin
      VCol := Default(TRepoGridColumn);
      VCol.Form := ColStr(VQuery, 'FORM_NAME');
      VCol.View := ColStr(VQuery, 'VIEW_NAME');
      VCol.Column := ColStr(VQuery, 'COLUMN_NAME');
      VCol.Table := ColStr(VQuery, 'TABLE_NAME');
      VCol.Field := ColStr(VQuery, 'FIELD_NAME');
      VCol.Caption := ColStr(VQuery, 'CAPTION');
      VCol.Width := ColInt(VQuery, 'WIDTH');
      VCol.ViewClass := ColStr(VQuery, 'VIEW_CLASS');
      VCol.PropertiesClass := ColStr(VQuery, 'PROPERTIES_CLASS_NAME');
      VCol.ColumnIndex := ColInt(VQuery, 'COLUMN_INDEX');
      FColumns.AddOrSetValue(Key2(VCol.Form, VCol.Column), VCol);
      TMapHelp.AddTo<TRepoGridColumn>(FColumnsByForm, Up(VCol.Form), VCol);
    end);
end;

procedure TLintRepoFacts.ReadDatasets(pRepo: TFDConnection);
begin
  ForEachRow(pRepo, 'DL_DATASETS_INFO', 'SELECT * FROM DL_DATASETS_INFO ORDER BY DS_ID',
    procedure(VQuery: TFDQuery)
    var
      VInfo: TRepoDatasetInfo;
    begin
      VInfo := Default(TRepoDatasetInfo);
      VInfo.DsId := ColInt(VQuery, 'DS_ID');
      VInfo.UpdateTable := ColStr(VQuery, 'UPDATE_TABLE_NAME');
      VInfo.KeyField := ColStr(VQuery, 'KEY_FIELD');
      VInfo.NameGenerator := ColStr(VQuery, 'NAME_GENERATOR');
      VInfo.SelectSql := ColStr(VQuery, 'SELECT_SQL');
      if VInfo.UpdateTable <> '' then
        TMapHelp.AddTo<TRepoDatasetInfo>(FDatasets, Up(VInfo.UpdateTable), VInfo);
    end);
end;

procedure TLintRepoFacts.ReadEnums(pRepo: TFDConnection);
begin
  ForEachRow(pRepo, 'DL_ENUMVALUES', 'SELECT * FROM DL_ENUMVALUES ORDER BY ENUMTYPE, EORDER',
    procedure(VQuery: TFDQuery)
    var
      VValue: TRepoEnumValue;
    begin
      VValue := Default(TRepoEnumValue);
      VValue.EnumType := ColStr(VQuery, 'ENUMTYPE');
      VValue.Order := ColInt(VQuery, 'EORDER');
      VValue.Name := ColStr(VQuery, 'NAME');
      VValue.EString := ColStr(VQuery, 'ESTRING');
      VValue.Value := ColInt(VQuery, 'EVALUE');
      TMapHelp.AddTo<TRepoEnumValue>(FEnums, Up(VValue.EnumType), VValue);
    end);
end;

procedure TLintRepoFacts.Load(pRepo: TFDConnection);
begin
  ReadFields(pRepo);
  ReadColumns(pRepo);
  ReadDatasets(pRepo);
  ReadEnums(pRepo);
  FExceptions := LoadExceptions(pRepo);
end;

function TLintRepoFacts.RepoFile: string;
begin
  Result := FRepoFile;
end;

function TLintRepoFacts.StampKey: string;
begin
  Result := FStampKey;
end;

function TLintRepoFacts.KnowsTable(const pTable: string): Boolean;
begin
  Result := FByTable.ContainsKey(Up(pTable));
end;

function TLintRepoFacts.FindField(const pTable, pField: string; out pFact: TRepoFieldFact): Boolean;
var
  VAt: Integer;
begin
  Result := FFieldIndex.TryGetValue(Key2(pTable, pField), VAt);
  pFact := if Result then FFields[VAt] else Default(TRepoFieldFact);
end;

function TLintRepoFacts.FieldsOf(const pTable: string): TArray<TRepoFieldFact>;
begin
  if not FByTable.TryGetValue(Up(pTable), Result) then
    Result := nil;
end;

function TLintRepoFacts.LookupFieldsOf(const pLookupDataset: string): TArray<TRepoFieldFact>;
begin
  if not FByLookup.TryGetValue(Up(pLookupDataset), Result) then
    Result := nil;
end;

function TLintRepoFacts.AllFields: TArray<TRepoFieldFact>;
begin
  Result := Copy(FFields);
end;

function TLintRepoFacts.FindGridColumn(const pForm, pColumn: string; out pColumnRow: TRepoGridColumn): Boolean;
begin
  Result := FColumns.TryGetValue(Key2(pForm, pColumn), pColumnRow);
  if not Result then
    pColumnRow := Default(TRepoGridColumn);
end;

function TLintRepoFacts.GridColumnsOf(const pForm: string): TArray<TRepoGridColumn>;
begin
  if not FColumnsByForm.TryGetValue(Up(pForm), Result) then
    Result := nil;
end;

function TLintRepoFacts.FindDatasetInfo(const pUpdateTable: string; out pInfo: TRepoDatasetInfo): Boolean;
var
  VRows: TArray<TRepoDatasetInfo>;
begin
  Result := FDatasets.TryGetValue(Up(pUpdateTable), VRows) and (Length(VRows) = 1);
  pInfo := if Result then VRows[0] else Default(TRepoDatasetInfo);
end;

function TLintRepoFacts.EnumValuesOf(const pEnumType: string): TArray<TRepoEnumValue>;
begin
  if not FEnums.TryGetValue(Up(pEnumType), Result) then
    Result := nil;
end;

function TLintRepoFacts.Excepted(const pFinding: TFrFinding): Boolean;
begin
  Result := IsExcepted(FExceptions, pFinding);
end;

function LoadKeyed(const pRepoFile, pStampKey: string; out pNote: string; out pBroken: Boolean): ILintRepoFacts;
var
  VRepo: TFDConnection;
  VFacts: TLintRepoFacts;
begin
  Result := nil;
  pBroken := False;
  VRepo := OpenSchemaRepository(pRepoFile, pNote);
  if VRepo = nil then
  begin
    pBroken := pRepoFile <> '';
    Exit;
  end;
  try
    try
      VFacts := TLintRepoFacts.Create(pRepoFile, pStampKey);
      Result := VFacts;   // the interface owns it from here, also when Load raises
      VFacts.Load(VRepo);
      if Length(VFacts.FFields) = 0 then
      begin
        Result := nil;
        pNote := Format('field-repo rules: field repository %s has no DL_FIELDS_INFO rows', [pRepoFile]);
      end;
    except
      on E: EFDException do
      begin
        Result := nil;
        pBroken := True;
        pNote := Format('field-repo rules: field repository %s cannot be read: %s', [pRepoFile, E.Message]);
      end;
    end;
  finally
    VRepo.Free;
  end;
end;

function KeyOfRepo(const pRepoFile: string): string;
begin
  Result := string.Join(KEY_SEP, [pRepoFile, StampOf(pRepoFile), StampOf(pRepoFile + '-wal')]);
end;

function LoadLintRepoFacts(const pRepoFile: string; out pNote: string): ILintRepoFacts;
var
  VBroken: Boolean;
begin
  Result := LoadKeyed(pRepoFile, KeyOfRepo(pRepoFile), pNote, VBroken);
end;

{ ---- the process cache of the repository ---- }

var
  GLock: TObject;
  GFacts: ILintRepoFacts;
  GFactsKey: string;
  GWhereDb: string;
  GWhereTick: UInt64;
  GForms: TDictionary<string, IRepoForm>;

function IsQuiet: Boolean;
var
  VAt: Integer;
begin
  Result := False;
  for VAt := 1 to ParamCount do
    if SameText(ParamStr(VAt), '--quiet') then
      Exit(True);
end;

{ One stderr line per process: a configured repository that cannot be read always says so, the ordinary silence
  only with DRAGLINT_DEBUG. Called under GLock. v164 BATTFIX: through ReportSchemaRun, so the schema rules and the
  field-repo rules share ONE line per process (lint-all said "field repository ... not found" twice). }
procedure SayOnce(const pNote: string; pBroken: Boolean);
var
  VSay: TSchemaLintResult;
begin
  VSay := Default(TSchemaLintResult);
  VSay.Note := pNote;
  VSay.Broken := pBroken;
  ReportSchemaRun(VSay, IsQuiet);
end;

procedure Refresh(const pRepoFile: string);
var
  VKey: string;
  VNote: string;
  VBroken: Boolean;
begin
  VKey := KeyOfRepo(pRepoFile);
  if VKey = GFactsKey then
    Exit;
  GFacts := LoadKeyed(pRepoFile, VKey, VNote, VBroken);
  { a failed read leaves no key: the next call tries again although the file is the same }
  GFactsKey := if (GFacts <> nil) or ((not VBroken) and (VNote <> '')) then VKey else '';
  if pRepoFile = '' then
    VNote := 'field-repo rules: the project names no field repository';
  SayOnce(VNote, VBroken);
end;

function LintRepoFactsOf(const pStore: ISymbolStore): ILintRepoFacts;
var
  VDb: string;
begin
  if pStore is not TSQLiteSymbolStore then
    Exit(nil);
  VDb := (pStore as TSQLiteSymbolStore).DbPath;
  TMonitor.Enter(GLock);
  try
    if (GWhereTick = 0) or (not SameText(VDb, GWhereDb)) or (GetTickCount64 - GWhereTick > LOCATE_TTL_MS) then
    begin
      Refresh(SchemaRepositoryOf(pStore));
      GWhereDb := VDb;
      GWhereTick := GetTickCount64;
    end;
    Result := GFacts;
  finally
    TMonitor.Exit(GLock);
  end;
end;

{ ---- forms ---- }

type
  TResolvedTable = record
    Table: string;
    Source: TRepoTableSource;
  end;

  TRepoForm = class(TInterfacedObject, IRepoForm)
  private
    FFileId: Int64;
    FDfmPath: string;
    FFormName: string;
    FFacts: ILintRepoFacts;
    FComps: TArray<TRepoDfmComponent>;
    FIndex: TDictionary<string, Integer>;
    FTables: TDictionary<string, TResolvedTable>;
    FTableLock: TObject;
    function Resolve(const pDataset: string): TResolvedTable;
  public
    constructor Create(pFileId: Int64; const pDfmPath: string; const pFacts: ILintRepoFacts;
      const pComps: TArray<TRepoDfmComponent>);
    destructor Destroy; override;
    function FileId: Int64;
    function DfmPath: string;
    function FormName: string;
    function FormUnit: string;
    function Components: TArray<TRepoDfmComponent>;
    function FindComponent(const pName: string; out pComp: TRepoDfmComponent): Boolean;
    function DatasetOfView(const pView: string): string;
    function DatasetTable(const pDataset: string; out pTable: string): TRepoTableSource;
    function RepoKeyOf(const pComponent: string; out pKey: TRepoKey): Boolean;
    function DatasetKey(const pDataset: string): string;
  end;

constructor TRepoForm.Create(pFileId: Int64; const pDfmPath: string; const pFacts: ILintRepoFacts;
  const pComps: TArray<TRepoDfmComponent>);
var
  VAt: Integer;
begin
  inherited Create;
  FFileId := pFileId;
  FDfmPath := pDfmPath;
  FFacts := pFacts;
  FComps := pComps;
  FIndex := TDictionary<string, Integer>.Create;
  FTables := TDictionary<string, TResolvedTable>.Create;
  FTableLock := TObject.Create;
  for VAt := 0 to High(FComps) do
  begin
    FIndex.TryAdd(Up(FComps[VAt].Name), VAt);
    if (FFormName = '') and (FComps[VAt].ParentName = '') then
      FFormName := FComps[VAt].Name;
  end;
end;

destructor TRepoForm.Destroy;
begin
  FTableLock.Free;
  FTables.Free;
  FIndex.Free;
  inherited;
end;

function TRepoForm.FileId: Int64;
begin
  Result := FFileId;
end;

function TRepoForm.DfmPath: string;
begin
  Result := FDfmPath;
end;

function TRepoForm.FormName: string;
begin
  Result := FFormName;
end;

function TRepoForm.FormUnit: string;
begin
  Result := ChangeFileExt(ExtractFileName(FDfmPath), '');
end;

function TRepoForm.Components: TArray<TRepoDfmComponent>;
begin
  Result := Copy(FComps);
end;

function TRepoForm.FindComponent(const pName: string; out pComp: TRepoDfmComponent): Boolean;
var
  VAt: Integer;
begin
  Result := FIndex.TryGetValue(Up(pName), VAt);
  pComp := if Result then FComps[VAt] else Default(TRepoDfmComponent);
end;

function TRepoForm.DatasetOfView(const pView: string): string;
var
  VView: TRepoDfmComponent;
  VSource: TRepoDfmComponent;
  VName: string;
begin
  Result := '';
  if not FindComponent(pView, VView) then
    Exit;
  VName := VView.Value(PROP_VIEW_SOURCE);
  if VName = '' then
    VName := VView.Value(PROP_GRID_SOURCE);
  if (VName = '') or VName.Contains(MODULE_SEP) or (not FindComponent(VName, VSource)) then
    Exit;
  VName := VSource.Value(PROP_DATASET);
  if not VName.Contains(MODULE_SEP) then
    Result := VName;
end;

procedure AddCandidate(pSet: TDictionary<string, Boolean>; const pTable: string);
begin
  if Trim(pTable) <> '' then
    pSet.AddOrSetValue(Up(pTable), True);
end;

function TRepoForm.Resolve(const pDataset: string): TResolvedTable;
var
  VGrid, VLookup, VDfm, VAll, VOne: TDictionary<string, Boolean>;
  VComp: TRepoDfmComponent;
  VDataset: TRepoDfmComponent;
  VRow: TRepoGridColumn;
  VFact: TRepoFieldFact;
  VTable: string;
begin
  Result := Default(TResolvedTable);
  VGrid := TDictionary<string, Boolean>.Create;
  VLookup := TDictionary<string, Boolean>.Create;
  VDfm := TDictionary<string, Boolean>.Create;
  VAll := TDictionary<string, Boolean>.Create;
  VOne := TDictionary<string, Boolean>.Create;
  try
    for VComp in FComps do
      if (VComp.Role = rdrGridColumn) and SameText(DatasetOfView(VComp.ParentName), pDataset) and
        FFacts.FindGridColumn(FFormName, VComp.Name, VRow) then
        AddCandidate(VGrid, VRow.Table)
      else if (VComp.Role = rdrField) and SameText(VComp.ParentName, pDataset) and
        SameText(VComp.Value(PROP_FIELD_KIND), KIND_LOOKUP) and (VComp.Value(PROP_LOOKUP_DATASET) <> '') then
      begin
        { one lookup field must name one table; two rows of different tables say nothing }
        VOne.Clear;
        for VFact in FFacts.LookupFieldsOf(VComp.Value(PROP_LOOKUP_DATASET)) do
          if SameText(VFact.Field, VComp.Value(PROP_FIELD_NAME)) then
            AddCandidate(VOne, VFact.Table);
        if VOne.Count = 1 then
          for VTable in VOne.Keys do
            AddCandidate(VLookup, VTable)
        else if VOne.Count > 1 then
          AddCandidate(VLookup, '?' + VComp.Name);   // forces a conflict
      end;
    if FindComponent(pDataset, VDataset) then
    begin
      VTable := VDataset.Value(PROP_UPDATE_TABLE);
      if VTable = '' then
        VTable := VDataset.Value(PROP_TABLE_NAME);
      if (VTable <> '') and FFacts.KnowsTable(VTable) then
        AddCandidate(VDfm, VTable);
    end;
    for VTable in VGrid.Keys do
      VAll.AddOrSetValue(VTable, True);
    for VTable in VLookup.Keys do
      VAll.AddOrSetValue(VTable, True);
    for VTable in VDfm.Keys do
      VAll.AddOrSetValue(VTable, True);
    if VAll.Count = 0 then
      Exit;
    if VAll.Count > 1 then
    begin
      Result.Source := rtsConflict;
      Exit;
    end;
    for VTable in VAll.Keys do
      Result.Table := VTable;
    Result.Source := if VGrid.Count > 0 then rtsGridRows else if VLookup.Count > 0 then rtsLookupRows else rtsDfmTable;
  finally
    VOne.Free;
    VAll.Free;
    VDfm.Free;
    VLookup.Free;
    VGrid.Free;
  end;
end;

function TRepoForm.DatasetTable(const pDataset: string; out pTable: string): TRepoTableSource;
var
  VHit: TResolvedTable;
begin
  pTable := '';
  if Trim(pDataset) = '' then
    Exit(rtsNone);
  TMonitor.Enter(FTableLock);
  try
    if not FTables.TryGetValue(Up(pDataset), VHit) then
    begin
      VHit := Resolve(pDataset);
      FTables.Add(Up(pDataset), VHit);
    end;
  finally
    TMonitor.Exit(FTableLock);
  end;
  pTable := VHit.Table;
  Result := VHit.Source;
end;

function TRepoForm.RepoKeyOf(const pComponent: string; out pKey: TRepoKey): Boolean;
var
  VComp: TRepoDfmComponent;
  VRow: TRepoGridColumn;
  VTable: string;
begin
  pKey := Default(TRepoKey);
  if not FindComponent(pComponent, VComp) then
    Exit(False);
  case VComp.Role of
    rdrField:
      begin
        pKey.Field := VComp.Value(PROP_FIELD_NAME);
        pKey.Dataset := VComp.ParentName;
        pKey.TableSource := DatasetTable(pKey.Dataset, VTable);
        pKey.Table := VTable;
      end;
    rdrGridColumn:
      begin
        pKey.Field := VComp.Value(PROP_COLUMN_FIELD);
        pKey.Dataset := DatasetOfView(VComp.ParentName);
        pKey.ColumnRow := FFacts.FindGridColumn(FFormName, VComp.Name, VRow);
        pKey.RecordedField := VRow.Field;
        if pKey.ColumnRow and (VRow.Table <> '') then
        begin
          pKey.Table := Up(VRow.Table);
          pKey.TableSource := rtsGridRows;
        end
        else
        begin
          pKey.TableSource := DatasetTable(pKey.Dataset, VTable);
          pKey.Table := VTable;
        end;
      end;
  else
    Exit(False);
  end;
  Result := (pKey.Field <> '') and (pKey.Table <> '');
end;

function TRepoForm.DatasetKey(const pDataset: string): string;
begin
  Result := FormUnit + MODULE_SEP + pDataset;
end;

{ ---- reading a form from the index ---- }

function RoleOf(const pComp: TRepoDfmComponent): TRepoDfmRole;
var
  VProp: TRepoDfmProp;
begin
  if pComp.Prop(PROP_COLUMN_FIELD, VProp) then
    Result := rdrGridColumn
  else if pComp.ClassName.EndsWith(FIELD_CLASS_SUFFIX, True) and pComp.Prop(PROP_FIELD_NAME, VProp) then
    Result := rdrField
  else
    Result := rdrOther;
end;

function ReadComponents(pIndex: TFDConnection; pFileId: Int64): TArray<TRepoDfmComponent>;
var
  VQuery: TFDQuery;
  VAt: TDictionary<Int64, Integer>;
  VComp: TRepoDfmComponent;
  VProp: TRepoDfmProp;
  VSlot: Integer;
begin
  Result := nil;
  VAt := TDictionary<Int64, Integer>.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pIndex;
    VQuery.SQL.Text := 'SELECT ordinal, name, class_name, parent_name, start_line, start_col, end_col FROM dfm_objects ' +
      'WHERE file_id = :f ORDER BY ordinal';
    VQuery.ParamByName('f').AsLargeInt := pFileId;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VComp := Default(TRepoDfmComponent);
      VComp.Name := VQuery.Fields[1].AsString;
      VComp.ClassName := VQuery.Fields[2].AsString;
      VComp.ParentName := VQuery.Fields[3].AsString;
      VComp.Line := VQuery.Fields[4].AsInteger;
      VComp.Col := VQuery.Fields[5].AsInteger;
      VComp.EndCol := VQuery.Fields[6].AsInteger;
      VAt.AddOrSetValue(VQuery.Fields[0].AsLargeInt, Length(Result));
      Result := Result + [VComp];
      VQuery.Next;
    end;
    VQuery.Close;
    VQuery.SQL.Text := 'SELECT object_ordinal, name, value_text, value_kind, start_line, start_col, end_line, end_col ' +
      'FROM dfm_properties WHERE file_id = :f AND depth = 0 ORDER BY object_ordinal, ordinal';
    VQuery.ParamByName('f').AsLargeInt := pFileId;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      if VAt.TryGetValue(VQuery.Fields[0].AsLargeInt, VSlot) then
      begin
        VProp := Default(TRepoDfmProp);
        VProp.Name := VQuery.Fields[1].AsString;
        VProp.Value := Unquote(VQuery.Fields[2].AsString);
        VProp.Kind := VQuery.Fields[3].AsString;
        VProp.Line := VQuery.Fields[4].AsInteger;
        VProp.Col := VQuery.Fields[5].AsInteger;
        VProp.EndLine := VQuery.Fields[6].AsInteger;
        VProp.EndCol := VQuery.Fields[7].AsInteger;
        Result[VSlot].Props := Result[VSlot].Props + [VProp];
      end;
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VAt.Free;
  end;
  for VSlot := 0 to High(Result) do
    Result[VSlot].Role := RoleOf(Result[VSlot]);
end;

{ The cached form of one file, or a new one. Not under GLock while reading the index. }
function FormFor(const pStore: TSQLiteSymbolStore; pFileId: Int64; const pPath, pSha: string;
  const pFacts: ILintRepoFacts): IRepoForm;
var
  VKey: string;
  VStamp: string;
  VComps: TArray<TRepoDfmComponent>;
begin
  VKey := pStore.DbPath + KEY_SEP + IntToStr(pFileId);
  VStamp := pSha + KEY_SEP + pFacts.StampKey;
  TMonitor.Enter(GLock);
  try
    if GForms.TryGetValue(VKey + KEY_SEP + VStamp, Result) then
      Exit;
  finally
    TMonitor.Exit(GLock);
  end;
  VComps := ReadComponents(pStore.GetConnection, pFileId);
  if VComps = nil then
    Exit(nil);
  Result := TRepoForm.Create(pFileId, pPath, pFacts, VComps);
  TMonitor.Enter(GLock);
  try
    GForms.AddOrSetValue(VKey + KEY_SEP + VStamp, Result);
  finally
    TMonitor.Exit(GLock);
  end;
end;

function FormsWhere(const pStore: ISymbolStore; const pFacts: ILintRepoFacts; pOnlyId: Int64): TArray<IRepoForm>;
var
  VStore: TSQLiteSymbolStore;
  VQuery: TFDQuery;
  VForm: IRepoForm;
  VRows: TArray<TArray<string>>;
  VRow: TArray<string>;
begin
  Result := nil;
  if (pFacts = nil) or (pStore is not TSQLiteSymbolStore) then
    Exit;
  VStore := pStore as TSQLiteSymbolStore;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VStore.GetConnection;
    VQuery.SQL.Text := if pOnlyId <> 0 then SQL_DFM_FILE else SQL_DFM_FILES;
    if pOnlyId <> 0 then
      VQuery.ParamByName('id').AsLargeInt := pOnlyId;
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VRows := VRows + [[VQuery.Fields[0].AsString, VQuery.Fields[1].AsString, VQuery.Fields[2].AsString]];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  for VRow in VRows do
  begin
    VForm := FormFor(VStore, StrToInt64(VRow[0]), VRow[1], VRow[2], pFacts);
    if VForm <> nil then
      Result := Result + [VForm];
  end;
end;

function RepoFormsOf(const pStore: ISymbolStore; const pFacts: ILintRepoFacts): TArray<IRepoForm>;
begin
  Result := FormsWhere(pStore, pFacts, 0);
end;

function RepoFormOf(const pStore: ISymbolStore; pDfmFileId: Int64; const pFacts: ILintRepoFacts): IRepoForm;
var
  VForms: TArray<IRepoForm>;
begin
  Result := nil;
  if pDfmFileId = 0 then
    Exit;
  VForms := FormsWhere(pStore, pFacts, pDfmFileId);
  if VForms <> nil then
    Result := VForms[0];
end;

initialization
  GLock := TObject.Create;
  GForms := TDictionary<string, IRepoForm>.Create;

finalization
  GForms.Free;
  GFacts := nil;
  GLock.Free;

end.
