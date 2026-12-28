unit DRagLint.FieldRepo.Kinds;

{ drag-lint 1.53 -- lane FR-MODEL: field kinds of the repository model v2 and the calc-body macro
  parser (design 2026-11-22-field-repository-v2-design.md sections 4.1 and 4.3).
  1.54 (rulings 2026-11-23, R2 / R3): the event columns of a field row, and macros that name the field component.
  Pure functions: no repository connection, no I/O. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised for an unknown FIELD_KIND code or a malformed calc-body macro.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas) ?, DRagLint.FieldRepo.GridWrite.ProviderMacroBody (DRagLint.FieldRepo.GridWrite.pas) ?, DRagLint.FieldRepo.Handlers.ExpandBody (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Kinds.FrKindFromCode (DRagLint.FieldRepo.Kinds.pas), DRagLint.FieldRepo.Kinds.ScanMacros (DRagLint.FieldRepo.Kinds.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.Kinds</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrKindError = class(Exception);

  /// <summary>Raised when a body names `{{ALIAS.FIELD}}` with an alias its field does not declare in DL_FIELD_INPUTS
  /// (design 2026-11-26-cross-table-fields-design.md 2.1).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas) ?, DRagLint.FieldRepo.Kinds.ScanMacros (DRagLint.FieldRepo.Kinds.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.Kinds</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFrAliasError = class(EFrKindError);

  /// <summary>One input of a body: an own field (Alias '') or a field of another table reached through a declared
  /// input alias.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckBodies (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckEventBody (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.ForeignTarget (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.CrossTable.CrossTableClosure.Visit (DRagLint.FieldRepo.CrossTable.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.CrossTable, DRagLint.FieldRepo.Kinds</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrInput = record
    /// <summary>'' for an own field, else the alias as written.</summary>
    Alias: string;
    /// <summary>The field name as written.</summary>
    Field: string;
  end;

  /// <summary>The kind of a DL_FIELDS_INFO row (spec 4.1).</summary>
  /// <remarks>
  /// Codes: data 1 (NULL reads as data), calc 2, lookup 3, internal-calc 4, aggregate 5,
  /// graphical 10 (a grid column drawn by events; no data field).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoDfm.CountsJson (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.CountsText (DRagLint.CLI.RepoDfm.pas) ?, DRagLint.CLI.RepoDfm.TTotals.Add (DRagLint.CLI.RepoDfm.pas), DRagLint.FieldRepo.DfmRead.DfmFieldKind (DRagLint.FieldRepo.DfmRead.pas), DRagLint.FieldRepo.EventSync.TEventSync.AddFieldless (DRagLint.FieldRepo.EventSync.pas) (+17 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrFieldKind = (frkData, frkCalc, frkLookup, frkInternalCalc, frkAggregate, frkGraphical);

  /// <summary>One `{{FIELD}}` macro found in a calc body.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.GridWrite.ProviderMacroBody (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.ProviderMacroText (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.Handlers.ExpandBody (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TCalcOrder.Visit (DRagLint.FieldRepo.Handlers.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.Kinds, DRagLint.FieldRepo.OrmCalc</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrMacro = record
    /// <summary>The identifier between the braces, as written; for `{{ALIAS.FIELD}}` the FIELD part.</summary>
    Name: string;
    /// <summary>'' for `{{FIELD}}`; the ALIAS part of `{{ALIAS.FIELD}}` (ParseMacrosWithAliases only).</summary>
    Alias: string;
    /// <summary>1-based offset of the opening `{{` in the body.</summary>
    Offset: Integer;
    /// <summary>Length of the whole macro text including both brace pairs.</summary>
    Len: Integer;
  end;

  /// <summary>An event whose code is a column of the field row (ruling R2).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.Check.CheckRepository (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmRead.ReadEvents (DRagLint.FieldRepo.DfmRead.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadEvents (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.EventSide.DeriveEventSide (DRagLint.FieldRepo.EventSide.pas), DRagLint.FieldRepo.EventSide.StoredEvents.AddFieldRows (DRagLint.FieldRepo.EventSide.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Check, DRagLint.FieldRepo.DfmRead, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.EventSide, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.Kinds, DRagLint.FieldRepo.Schema</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrEventColumn = record
    /// <summary>Event property, e.g. OnGetText.</summary>
    Event: string;
    /// <summary>DL_FIELDS_INFO column, e.g. ONGETTEXT_BODY.</summary>
    Column: string;
    /// <summary>Parameter names stored code uses, in the order of the event type, comma-separated.</summary>
    Params: string;
    /// <summary>True for a column event of a DBTable grid view, False for a TField event.</summary>
    IsGrid: Boolean;
  end;

  /// <summary>A dataset event whose code is a row of DL_DATASET_EVENTS (schema 14).</summary>
  TFrDatasetEventType = record
    /// <summary>Event property, e.g. BeforePost.</summary>
    Event: string;
    /// <summary>The parameters as the event type declares them; '' = they depend on the dataset class, the event is not
    /// stored.</summary>
    Params: string;
  end;

  /// <summary>One DL_GRID_COLUMNS row (schema 5): where a grid column sits and which in-place editor it has.</summary>
  /// <remarks>
  /// The column model the DFM readers, writers and the grid copy share. A value type: no ownership, no
  /// connection. A NULL cell reads as '' (ColumnIndex as 0).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.GridCopy.pas) ?, declaration (DRagLint.FieldRepo.GridModel.pas) ?, DRagLint.FieldRepo.GridCopy.GridViewColumns (DRagLint.FieldRepo.GridCopy.pas) ?, DRagLint.FieldRepo.GridCopy.TGridCopyPlanner.AddColumn (DRagLint.FieldRepo.GridCopy.pas), DRagLint.FieldRepo.GridCopy.TGridCopyPlanner.Columns (DRagLint.FieldRepo.GridCopy.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridModel, DRagLint.FieldRepo.GridWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrGridColumn = record
    /// <summary>FORM_NAME: the form (DFM root object) that owns the grid view.</summary>
    FormName: string;
    /// <summary>VIEW_NAME: component name of the grid view.</summary>
    ViewName: string;
    /// <summary>COLUMN_NAME: component name of the column.</summary>
    ColumnName: string;
    /// <summary>TABLE_NAME of the field row the column shows; '' when it is bound to none.</summary>
    TableName: string;
    /// <summary>FIELD_NAME of the field row the column shows; '' when it is bound to none.</summary>
    FieldName: string;
    /// <summary>COLUMN_INDEX: 0-based position of the column in its view.</summary>
    ColumnIndex: Integer;
    /// <summary>PROPERTIES_CLASS_NAME: the value of the column's `PropertiesClassName` in the DFM without the quotes,
    /// e.g. TcxCurrencyEditProperties; '' = the column has no editor of its own.</summary>
    PropertiesClassName: string;
    /// <summary>PROPERTIES: the column's `Properties.*` lines as the text DFM has them, in DFM order, CRLF between
    /// lines, the indentation of the first line removed from every line (a continuation line of a multi-line value
    /// keeps its extra indentation); no CRLF after the last line. '' = none.</summary>
    Properties: string;
    /// <summary>True when the column names an editor properties class.</summary>
    /// <returns>PropertiesClassName &lt;&gt; ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: PropertiesClassName &lt;&gt; ''</para>
    /// <para>Reads: PropertiesClassName</para>
    /// <para>Effect-free (proven)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasEditor: Boolean;
  end;

const
  /// <summary>DL_FIELDS_INFO.DERIVED_KIND values (design 2026-11-27-derived-field-lineage-design.md section 3): the
  /// field is written by code from other fields. NULL or '' = not derived.</summary>
  FR_DERIVED_DIRECT = 'direct';
  FR_DERIVED_AGGREGATE = 'aggregate';
  FR_DERIVED_UNKNOWN = 'unknown';

  /// <summary>The event columns of DL_FIELDS_INFO, in column order.</summary>
  FR_EVENT_COLUMNS: array[0..5] of TFrEventColumn = (
    (Event: 'OnGetText'; Column: 'ONGETTEXT_BODY'; Params: 'Sender,Text,DisplayText'; IsGrid: False),
    (Event: 'OnSetText'; Column: 'ONSETTEXT_BODY'; Params: 'Sender,Text'; IsGrid: False),
    (Event: 'OnValidate'; Column: 'ONVALIDATE_BODY'; Params: 'Sender'; IsGrid: False),
    (Event: 'OnChange'; Column: 'ONCHANGE_BODY'; Params: 'Sender'; IsGrid: False),
    (Event: 'OnGetDisplayText'; Column: 'GRID_DISPLAYTEXT_BODY'; Params: 'Sender,ARecord,AText'; IsGrid: True),
    (Event: 'OnCustomDrawCell'; Column: 'GRID_DRAWCELL_BODY'; Params: 'Sender,ACanvas,AViewInfo,ADone'; IsGrid: True));

  /// <summary>The parameters of the most dataset events.</summary>
  FR_DATASET_NOTIFY = 'DataSet: TDataSet';
  /// <summary>The parameters of the dataset events about an error.</summary>
  FR_DATASET_ERROR = 'DataSet: TDataSet; E: EDatabaseError; var Action: TDataAction';
  /// <summary>The events of a dataset the repository keeps for its table (2.9), in the order TDataSet publishes them.</summary>
  FR_DATASET_EVENTS: array[0..24] of TFrDatasetEventType = (
    (Event: 'BeforeOpen'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterOpen'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeClose'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterClose'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeInsert'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterInsert'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeEdit'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterEdit'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforePost'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterPost'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeCancel'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterCancel'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeDelete'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterDelete'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeScroll'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterScroll'; Params: FR_DATASET_NOTIFY),
    (Event: 'BeforeRefresh'; Params: FR_DATASET_NOTIFY),
    (Event: 'AfterRefresh'; Params: FR_DATASET_NOTIFY),
    (Event: 'OnCalcFields'; Params: FR_DATASET_NOTIFY),
    (Event: 'OnDeleteError'; Params: FR_DATASET_ERROR),
    (Event: 'OnEditError'; Params: FR_DATASET_ERROR),
    (Event: 'OnFilterRecord'; Params: 'DataSet: TDataSet; var Accept: Boolean'),
    (Event: 'OnNewRecord'; Params: FR_DATASET_NOTIFY),
    (Event: 'OnPostError'; Params: FR_DATASET_ERROR),
    (Event: 'OnUpdateRecord'; Params: ''));

/// <summary>Maps a FIELD_KIND column value to its kind.</summary>
/// <param name="pCode">The column value: Null or Unassigned (a legacy row) or an integer code.</param>
/// <returns>frkData for Null / Unassigned / 1; the kind of codes 2, 3, 4, 5, 10.</returns>
/// <exception cref="EFrKindError">The code is none of the above.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckBodies (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckKindFlags (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckLookups (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.LoadRows (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.NewRowBlock (DRagLint.FieldRepo.DfmReadPlan.pas) (+6 more)</para>
/// <para>Calls: Integer, System.SysUtils.Exception.CreateFmt, System.Variants.VarIsEmpty, System.Variants.VarIsNull</para>
/// <para>Returns: frkData; frkCalc; frkLookup; frkInternalCalc; frkAggregate; frkGraphical</para>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.Variants.VarIsEmpty"/>
/// <seealso cref="System.Variants.VarIsNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrKindFromCode(const pCode: Variant): TFrFieldKind;

/// <summary>Tests whether a FIELD_KIND code is known, without raising.</summary>
/// <param name="pCode">The column value (see FrKindFromCode).</param>
/// <returns>True for Null, Unassigned, 1, 2, 3, 4, 5 and 10.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckBodies (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckKindFlags (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.Check.CheckLookups (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadPlan.TableFieldsOf (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.LoadRows (DRagLint.FieldRepo.DfmReadPlan.pas) (+2 more)</para>
/// <para>Calls: Integer, System.Variants.VarIsEmpty, System.Variants.VarIsNull</para>
/// <para>Returns: True; Integer(pCode) in [CODE_DATA, CODE_CALC, CODE_LOOKUP, CODE_INTERNAL_CALC, CODE_AGGREGATE, CODE_GRAPHICAL]</para>
/// <seealso cref="System.Variants.VarIsEmpty"/>
/// <seealso cref="System.Variants.VarIsNull"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrKindCodeKnown(const pCode: Variant): Boolean;

/// <summary>The FIELD_KIND code a kind is stored with.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>1, 2, 3, 4, 5 or 10.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckKindFlags (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadDerived.TDerivedPlanner.PlanField (DRagLint.FieldRepo.DfmReadDerived.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.LacksColumn (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadField (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.GridModel.SaveUnboundEntry (DRagLint.FieldRepo.GridModel.pas) (+2 more)</para>
/// <para>Returns: CODE_CALC; CODE_LOOKUP; CODE_INTERNAL_CALC; CODE_AGGREGATE; CODE_GRAPHICAL; CODE_DATA</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrKindToCode(pKind: TFrFieldKind): Integer;

/// <summary>Short lower-case name of a kind: data, calc, lookup, internal-calc, aggregate, graphical.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>The name used in `repo check` output.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoDfm.CountsJson (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfm.CountsText (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfm.PersistentJson (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfm.TableFieldsJson (DRagLint.CLI.RepoDfm.pas), DRagLint.CLI.RepoDfmWrite.CountsText (DRagLint.CLI.RepoDfmWrite.pas) (+3 more)</para>
/// <para>Returns: 'calc'; 'lookup'; 'internal-calc'; 'aggregate'; 'graphical'; 'data'</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrKindName(pKind: TFrFieldKind): string;

/// <summary>True for the kinds whose CALC_BODY names other fields: calc, internal-calc, aggregate.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>True when the kind carries a body with dependencies.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckBodies (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadPlan.KindHasColumn (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadSelection.DependenciesOf (DRagLint.FieldRepo.DfmReadSelection.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.InsertBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Returns: pKind in [frkCalc, frkInternalCalc, frkAggregate]</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrKindHasBody(pKind: TFrFieldKind): Boolean;

/// <summary>Tests whether a text is one of the DERIVED_KIND values.</summary>
/// <param name="pText">The cell text; case-sensitive, not trimmed.</param>
/// <returns>True for `direct`, `aggregate` and `unknown`; False for anything else, also for '' (not derived).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: System.StrUtils.MatchStr</para>
/// <para>Returns: MatchStr(pText, [FR_DERIVED_DIRECT, FR_DERIVED_AGGREGATE, FR_DERIVED_UNKNOWN])</para>
/// <seealso cref="System.StrUtils.MatchStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FrDerivedKindKnown(const pText: string): Boolean;  // dl:ok unused-public-symbol@99f9 -- REVIEWED 2026-11-26 GC-S: public API of schema 5, called by tests\fieldrepo\GridCol2SchemaTests.dpr (outside this index) and by the 1.57 lineage slice (repo check derived-kind-invalid)

const
  /// <summary>First character of a dataset home name (schema 9, TT-1): '@' cannot start a Firebird identifier, so a
  /// home never collides with a real table.</summary>
  FR_DATASET_HOME_PREFIX = '@';
  /// <summary>SQL condition, on a table aliased or named with a TABLE_NAME column, that keeps the rows of real tables
  /// only: what every Firebird-side reader (ORM, DataService, gen-const, alter-table) uses to skip dataset homes.</summary>
  FR_SQL_NOT_DATASET_HOME = '"TABLE_NAME" NOT LIKE ''' + FR_DATASET_HOME_PREFIX + '%''';

/// <summary>Tests whether a DL_FIELDS_INFO.TABLE_NAME is a dataset home (`@Form.Dataset`, schema 9), not a Firebird
/// table.</summary>
/// <param name="pTableName">The TABLE_NAME cell; not trimmed.</param>
/// <returns>True when it starts with FR_DATASET_HOME_PREFIX; False for a real table and for ''.</returns>
/// <remarks>
/// The one predicate of spec SPEC-TT-R1 section 4: codegen that targets Firebird skips such a table.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.TableRelations.TTableRelations.LoadRepository (DRagLint.Charts.Q.TableRelations.pas), DRagLint.CLI.RepoAlter.ArgsProblem (DRagLint.CLI.RepoAlter.pas), DRagLint.FieldRepo.Check.CheckLookups (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.PlanExisting (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadDataset (DRagLint.FieldRepo.DfmReadPlan.pas) (+3 more)</para>
/// <para>Calls: System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: pTableName.StartsWith(FR_DATASET_HOME_PREFIX)</para>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsDatasetHome(const pTableName: string): Boolean;

/// <summary>The dataset home name of a dataset that has no Firebird table.</summary>
/// <param name="pFormName">The DFM root component name (frmToolTrack).</param>
/// <param name="pDataset">The dataset component name (memTools).</param>
/// <returns>`@frmToolTrack.memTools`; never truncated (a caller blocks a name longer than the TABLE_NAME column).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.FieldJourney.TFieldJourney.LoadEvents (DRagLint.Charts.Q.FieldJourney.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.AddCacheLookup (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadDataset (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadDatasetEvents (DRagLint.FieldRepo.DfmReadPlan.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ViewDatasetSource (DRagLint.FieldRepo.DfmReadPlan.pas) (+4 more)</para>
/// <para>Returns: FR_DATASET_HOME_PREFIX + pFormName + '.' + pDataset</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DatasetHomeName(const pFormName, pDataset: string): string;

/// <summary>Stored event code with its strings, comments and directives blanked out.</summary>
/// <param name="pBody">Pascal code; `{{FIELD}}` macros stay as they are.</param>
/// <returns>Text of the same length, so an offset in it is an offset in pBody.</returns>
function BlankStringsAndComments(const pBody: string): string;

/// <summary>Finds every `{{FIELD}}` macro of a calc body (grammar of spec 4.3); one in a string or a comment is text.</summary>
/// <param name="pBody">The CALC_BODY text; '' or Pascal text without macros gives an empty array.</param>
/// <returns>The macros in order of appearance.</returns>
/// <exception cref="EFrKindError">`{{` without a closing `}}` (message names the 1-based offset), an
/// empty or malformed identifier, or `{{TABLE.FIELD}}` (reserved, an error in 1.53).</exception>
/// <exception cref="EFrAliasError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Kinds.ScanMacros: macro {{%s}} at offset %d: %s is no declared input alias of this field</exception>
/// <remarks>
/// Grammar: `{{` identifier `}}`, identifier = [A-Za-z_][A-Za-z0-9_$]*. There are no escapes:
/// `{{{{` is an error, a literal `{{` in a string has to be rewritten.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.GridWrite.ProviderMacroBody (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.Handlers.ExpandBody (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TCalcOrder.Visit (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Kinds.CalcDependencies (DRagLint.FieldRepo.Kinds.pas) (+1 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Kinds.ScanMacros</para>
/// <para>Returns: ScanMacros(pBody, False, [])</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ScanMacros"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseMacros(const pBody: string): TArray<TFrMacro>;

/// <summary>The fields a calc body depends on.</summary>
/// <param name="pBody">The CALC_BODY text.</param>
/// <param name="pSelf">The field that owns the body; a macro of that name that is written (`:=`, `.Member :=` or
/// `.Clear` follows) is not a dependency, and neither is a read of it behind a statement that has written it on every
/// path: a write in some branches only, in a loop body or in an anonymous method does not count.</param>
/// <returns>Distinct field names (compared case-insensitively) in order of first appearance, as written.</returns>
/// <exception cref="EFrKindError">As ParseMacros.</exception>
/// <remarks>
/// CalcDependencies('{{TOTAL}}.AsFloat := {{QTY}}.AsInteger * {{PRICE}}.AsFloat;', 'TOTAL') = [QTY, PRICE]. A
/// use of pSelf in its own assignment or before one stays a dependency: `repo check` reports it as a cycle
/// TOTAL -> TOTAL.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.DfmReadSelection.DependenciesOf (DRagLint.FieldRepo.DfmReadSelection.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Kinds.BlankStringsAndComments, DRagLint.FieldRepo.Kinds.ParseMacros, DRagLint.FieldRepo.Kinds.TSelfWalk.FirstRead, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.BlankStringsAndComments"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ParseMacros"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.TSelfWalk.FirstRead"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcDependencies(const pBody, pSelf: string): TArray<string>;

/// <summary>As ParseMacros, but `{{ALIAS.FIELD}}` is legal when ALIAS is one of pAliases (design 2.1, ruling R3 as
/// amended 2026-11-26).</summary>
/// <param name="pBody">A CALC_BODY or event-column body.</param>
/// <param name="pAliases">The input aliases the field declares (its default binding); compared case-insensitively.</param>
/// <returns>The macros in order; Alias is '' for an own field, else the alias as written.</returns>
/// <exception cref="EFrAliasError">ALIAS is not in pAliases.</exception>
/// <exception cref="EFrKindError">As ParseMacros, and for a second dot or an empty alias / field part.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Kinds.CalcInputs (DRagLint.FieldRepo.Kinds.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Kinds.ScanMacros</para>
/// <para>Returns: ScanMacros(pBody, True, pAliases)</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ScanMacros"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseMacrosWithAliases(const pBody: string; const pAliases: array of string): TArray<TFrMacro>;

/// <summary>The `{{ALIAS.FIELD}}` macros of a body, as written (design 2026-11-26-cross-table-fields 2.1): code that
/// reads a row of another table. gen-handlers and write-dfm refuse such a body, with this list as the reason, until
/// a delivery brings those inputs (repo compose-sql).</summary>
/// <param name="pBody">A CALC_BODY or event-column body.</param>
/// <returns>The `{{A.F}}` texts in order, distinct (case-insensitive); empty when there is none. One in a string or a
/// comment is text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmReadSelection.OwnBody (DRagLint.FieldRepo.DfmReadSelection.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.InsertBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWrite.ProviderMacroBody (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.Handlers.ExpandBody (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.OrmCalc.TFevTable.Expand (DRagLint.FieldRepo.OrmCalc.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.Kinds.BlankStringsAndComments, Pos, System.StrUtils.MatchText, System.SysUtils.TStringHelper.Contains/1</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.BlankStringsAndComments"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ForeignMacros(const pBody: string): TArray<string>;

/// <summary>The inputs of a body: own fields as CalcDependencies finds them, plus every `{{ALIAS.FIELD}}`.</summary>
/// <param name="pBody">The body text.</param>
/// <param name="pSelf">The field that owns the body (same rule as CalcDependencies; an aliased macro is never it).</param>
/// <param name="pAliases">The declared input aliases of the field.</param>
/// <returns>Distinct (alias, field) pairs, compared case-insensitively, in order of first appearance, as written.</returns>
/// <exception cref="EFrAliasError">As ParseMacrosWithAliases.</exception>
/// <exception cref="EFrKindError">As ParseMacrosWithAliases.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.BodyInputs (DRagLint.FieldRepo.Check.pas), DRagLint.FieldRepo.CrossTable.CrossTableClosure.Visit (DRagLint.FieldRepo.CrossTable.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Kinds.BlankStringsAndComments, DRagLint.FieldRepo.Kinds.ParseMacrosWithAliases, DRagLint.FieldRepo.Kinds.TSelfWalk.FirstRead, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.FieldRepo.Kinds.BlankStringsAndComments"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.ParseMacrosWithAliases"/>
/// <seealso cref="DRagLint.FieldRepo.Kinds.TSelfWalk.FirstRead"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcInputs(const pBody, pSelf: string; const pAliases: array of string): TArray<TFrInput>;

implementation

uses
  System.StrUtils,
  System.Variants,
  System.RegularExpressions;

const
  CODE_DATA = 1;
  CODE_CALC = 2;
  CODE_LOOKUP = 3;
  CODE_INTERNAL_CALC = 4;
  CODE_AGGREGATE = 5;
  CODE_GRAPHICAL = 10;
  MACRO_OPEN = '{{';
  MACRO_CLOSE = '}}';
  MACRO_OPEN_LEN = 2;
  MACRO_CLOSE_LEN = 2;
  { what the walk over the statements of a body looks at }
  PAT_BODY_TOKEN = '\{\{[^}]*\}\}|\.\s*&?[A-Za-z_]\w*|&?[A-Za-z_]\w*|:=|[;:]';
  WORD_BEGIN = 'begin';
  WORD_DO = 'do';
  WORD_ELSE = 'else';
  WORD_END = 'end';
  WORD_EXCEPT = 'except';
  WORD_FINALLY = 'finally';
  WORD_IF = 'if';
  WORD_OF = 'of';
  WORD_THEN = 'then';
  WORD_UNTIL = 'until';
  STATEMENT_END = ';';
  LABEL_END = ':';
  STATEMENT_STOPS: array[0..5] of string = (STATEMENT_END, WORD_END, WORD_ELSE, WORD_UNTIL, WORD_FINALLY, WORD_EXCEPT);
  ASSIGN_OP = ':=';
  MEMBER_CLEAR = 'Clear';
  { a string over several lines, a string, a comment, or the two braces that open a macro }
  PAT_MACRO_TOKEN = '(?s)(''''''(?:'''')*)(?=[ \t]*\r?\n).*?\n[ \t]*\1(?!'')|''(?:''''|[^''\r\n])*''?|//[^\r\n]*' +
    '|\(\*.*?(?:\*\)|\z)|\{\{|\{.*?(?:\}|\z)';

function IsIdentStart(pC: Char): Boolean;
begin
  Result := CharInSet(pC, ['A'..'Z', 'a'..'z', '_']);
end;

function IsIdentChar(pC: Char): Boolean;
begin
  Result := IsIdentStart(pC) or CharInSet(pC, ['0'..'9', '$']);
end;

function FrKindCodeKnown(const pCode: Variant): Boolean;
begin
  if VarIsNull(pCode) or VarIsEmpty(pCode) then
    Exit(True);
  Result := Integer(pCode) in [CODE_DATA, CODE_CALC, CODE_LOOKUP, CODE_INTERNAL_CALC, CODE_AGGREGATE, CODE_GRAPHICAL];
end;

function FrKindFromCode(const pCode: Variant): TFrFieldKind;
begin
  if VarIsNull(pCode) or VarIsEmpty(pCode) then
    Exit(frkData);
  case Integer(pCode) of
    CODE_DATA: Result := frkData;
    CODE_CALC: Result := frkCalc;
    CODE_LOOKUP: Result := frkLookup;
    CODE_INTERNAL_CALC: Result := frkInternalCalc;
    CODE_AGGREGATE: Result := frkAggregate;
    CODE_GRAPHICAL: Result := frkGraphical;
  else
    raise EFrKindError.CreateFmt('unknown FIELD_KIND code %d', [Integer(pCode)]);
  end;
end;

function FrKindToCode(pKind: TFrFieldKind): Integer;
begin
  case pKind of
    frkCalc: Result := CODE_CALC;
    frkLookup: Result := CODE_LOOKUP;
    frkInternalCalc: Result := CODE_INTERNAL_CALC;
    frkAggregate: Result := CODE_AGGREGATE;
    frkGraphical: Result := CODE_GRAPHICAL;
  else
    Result := CODE_DATA;
  end;
end;

function FrKindName(pKind: TFrFieldKind): string;
begin
  case pKind of
    frkCalc: Result := 'calc';
    frkLookup: Result := 'lookup';
    frkInternalCalc: Result := 'internal-calc';
    frkAggregate: Result := 'aggregate';
    frkGraphical: Result := 'graphical';
  else
    Result := 'data';
  end;
end;

function FrKindHasBody(pKind: TFrFieldKind): Boolean;
begin
  Result := pKind in [frkCalc, frkInternalCalc, frkAggregate];
end;

{ The text with every string and comment blanked, offsets and line breaks kept; a macro is copied as it is. }
function FrDerivedKindKnown(const pText: string): Boolean;
begin
  Result := MatchStr(pText, [FR_DERIVED_DIRECT, FR_DERIVED_AGGREGATE, FR_DERIVED_UNKNOWN]);
end;

function IsDatasetHome(const pTableName: string): Boolean;
begin
  Result := pTableName.StartsWith(FR_DATASET_HOME_PREFIX);
end;

function DatasetHomeName(const pFormName, pDataset: string): string;
begin
  Result := FR_DATASET_HOME_PREFIX + pFormName + '.' + pDataset;
end;

function TFrGridColumn.HasEditor: Boolean;
begin
  Result := PropertiesClassName <> '';
end;

function BlankStringsAndComments(const pBody: string): string;
var
  VPos, VI: Integer;
  VToken: TMatch;
begin
  Result := pBody;
  VPos := 1;
  while VPos <= Length(pBody) do
  begin
    VToken := TRegEx.Match(Copy(pBody, VPos), PAT_MACRO_TOKEN);
    if not VToken.Success then
      Break;
    Inc(VPos, VToken.Index - 1);
    if VToken.Value = MACRO_OPEN then
    begin
      VPos := Pos(MACRO_CLOSE, pBody, VPos + MACRO_OPEN_LEN);
      if VPos = 0 then
        Break;
      Inc(VPos, MACRO_CLOSE_LEN);
      Continue;
    end;
    for VI := VPos to VPos + VToken.Length - 1 do
      if not CharInSet(Result[VI], [#13, #10]) then
        Result[VI] := ' ';
    Inc(VPos, VToken.Length);
  end;
end;

function IsIdent(const pText: string): Boolean;
var
  VI: Integer;
begin
  Result := (pText <> '') and IsIdentStart(pText[1]);
  for VI := 2 to Length(pText) do
    Result := Result and IsIdentChar(pText[VI]);
end;

// The macros of a body; pAllowAliases False = an ALIAS.FIELD macro is the reserved error of 1.53, True = legal when
// ALIAS is in pAliases.
function ScanMacros(const pBody: string; pAllowAliases: Boolean; const pAliases: array of string): TArray<TFrMacro>;
var
  VPos, VClose, VDot: Integer;
  VCode, VInner: string;
  VMacro: TFrMacro;
begin
  Result := nil;
  VCode := BlankStringsAndComments(pBody);
  VPos := Pos(MACRO_OPEN, VCode);
  while VPos > 0 do
  begin
    VClose := Pos(MACRO_CLOSE, VCode, VPos + MACRO_OPEN_LEN);
    if VClose = 0 then
      raise EFrKindError.CreateFmt('unterminated {{ at offset %d', [VPos]);
    VInner := Copy(VCode, VPos + MACRO_OPEN_LEN, VClose - VPos - MACRO_OPEN_LEN);
    if VInner = '' then
      raise EFrKindError.CreateFmt('empty macro {{}} at offset %d', [VPos]);
    VMacro.Alias := '';
    VMacro.Name := VInner;
    VDot := Pos('.', VInner);
    if (VDot > 0) and not pAllowAliases then
      raise EFrKindError.CreateFmt('{{TABLE.FIELD}} is not supported (reserved) at offset %d: {{%s}}', [VPos, VInner]);
    if VDot > 0 then
    begin
      VMacro.Alias := Copy(VInner, 1, VDot - 1);
      VMacro.Name := Copy(VInner, VDot + 1, MaxInt);
      if not (IsIdent(VMacro.Alias) and IsIdent(VMacro.Name)) then
        raise EFrKindError.CreateFmt('invalid macro {{ALIAS.FIELD}} at offset %d: {{%s}}', [VPos, VInner]);
      if not MatchText(VMacro.Alias, pAliases) then
        raise EFrAliasError.CreateFmt('macro {{%s}} at offset %d: %s is no declared input alias of this field',
          [VInner, VPos, VMacro.Alias]);
    end
    else if not IsIdent(VInner) then
      raise EFrKindError.CreateFmt('invalid macro identifier at offset %d: {{%s}}', [VPos, VInner]);
    VMacro.Offset := VPos;
    VMacro.Len := VClose + MACRO_CLOSE_LEN - VPos;
    Result := Result + [VMacro];
    VPos := Pos(MACRO_OPEN, VCode, VClose + MACRO_CLOSE_LEN);
  end;
end;

function ParseMacros(const pBody: string): TArray<TFrMacro>;
begin
  Result := ScanMacros(pBody, False, []);
end;

function ForeignMacros(const pBody: string): TArray<string>;
var
  VCode, VInner: string;
  VPos, VClose: Integer;
begin
  Result := nil;
  VCode := BlankStringsAndComments(pBody);
  VPos := Pos(MACRO_OPEN, VCode);
  while VPos > 0 do
  begin
    VClose := Pos(MACRO_CLOSE, VCode, VPos + MACRO_OPEN_LEN);
    if VClose = 0 then
      Exit;
    VInner := Copy(VCode, VPos + MACRO_OPEN_LEN, VClose - VPos - MACRO_OPEN_LEN);
    if VInner.Contains('.') and not MatchText(MACRO_OPEN + VInner + MACRO_CLOSE, Result) then
      Result := Result + [MACRO_OPEN + VInner + MACRO_CLOSE];
    VPos := Pos(MACRO_OPEN, VCode, VClose + MACRO_CLOSE_LEN);
  end;
end;

function SkipBlanks(const pText: string; pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result <= Length(pText)) and CharInSet(pText[Result], [' ', #9, #13, #10]) do
    Inc(Result);
end;

{ True when the macro is written: ':=', '.Member :=' or '.Clear' follows, blanks skipped; pBody has no strings or
  comments. }
function IsWriteTarget(const pBody: string; const pMacro: TFrMacro): Boolean;
var
  VPos, VFirst: Integer;
begin
  VPos := SkipBlanks(pBody, pMacro.Offset + pMacro.Len);
  Result := False;
  if Copy(pBody, VPos, 1) = '.' then
  begin
    VFirst := SkipBlanks(pBody, VPos + 1);
    VPos := VFirst;
    while (VPos <= Length(pBody)) and IsIdentChar(pBody[VPos]) do
      Inc(VPos);
    Result := SameText(Copy(pBody, VFirst, VPos - VFirst), MEMBER_CLEAR);
    VPos := SkipBlanks(pBody, VPos);
  end;
  Result := Result or (Copy(pBody, VPos, Length(ASSIGN_OP)) = ASSIGN_OP);
end;

type
  TSelfUse = (suNone, suRead, suWrite);

  TBodyToken = record
    Text: string;
    Offset: Integer;
    Use: TSelfUse;
  end;

  { Walks the statements of a body and finds the first read of one field that no statement before it has written on
    every path. Exit and raise are plain statements: a write behind one counts. }
  TSelfWalk = record
  private
    FTokens: TArray<TBodyToken>;
    FPos: Integer;
    FWritten: Boolean;
    FFirstRead: Integer;
    function IsAt(const pWords: array of string): Boolean;
    procedure Skip;
    procedure SkipMethodHead;
    procedure Expression(const pStops: array of string);
    procedure Statement;
    procedure Statements(const pStops: array of string);
    procedure Branch;
    procedure IfStatement;
    procedure CaseStatement;
    procedure TryStatement;
    procedure RepeatStatement;
  public
    function FirstRead(const pCode, pSelf: string): Integer;
  end;

function SelfUse(const pCode, pSelf: string; const pToken: TBodyToken): TSelfUse;
var
  VMacro: TFrMacro;
begin
  if not SameText(pToken.Text, MACRO_OPEN + pSelf + MACRO_CLOSE) then
    Exit(suNone);
  VMacro.Offset := pToken.Offset;
  VMacro.Len := Length(pToken.Text);
  Result := if IsWriteTarget(pCode, VMacro) then suWrite else suRead;
end;

{ 1-based offset of that read, 0 = none. pCode has no strings or comments. }
function TSelfWalk.FirstRead(const pCode, pSelf: string): Integer;
var
  VMatch: TMatch;
  VToken: TBodyToken;
begin
  Self := Default(TSelfWalk);
  for VMatch in TRegEx.Matches(pCode, PAT_BODY_TOKEN) do
  begin
    VToken.Text := VMatch.Value;
    VToken.Offset := VMatch.Index;
    VToken.Use := SelfUse(pCode, pSelf, VToken);
    FTokens := FTokens + [VToken];
  end;
  Statements([]);
  Result := FFirstRead;
end;

function TSelfWalk.IsAt(const pWords: array of string): Boolean;
begin
  Result := (FPos < Length(FTokens)) and MatchText(FTokens[FPos].Text, pWords);
end;

procedure TSelfWalk.Skip;
begin
  if (FPos < Length(FTokens)) and (FTokens[FPos].Use = suRead) and (not FWritten) and (FFirstRead = 0) then
    FFirstRead := FTokens[FPos].Offset;
  Inc(FPos);
end;

{ To the begin of an anonymous method: its declarations hold semicolons. }
procedure TSelfWalk.SkipMethodHead;
begin
  while (FPos < Length(FTokens)) and not IsAt([WORD_BEGIN]) do
    Skip;
end;

{ Up to one of pStops; the then and else of a ternary belong to the expression. A field it writes is written at its end. }
procedure TSelfWalk.Expression(const pStops: array of string);
var
  VTernaries: Integer;
  VWrites: Boolean;
begin
  VTernaries := 0;
  VWrites := False;
  while (FPos < Length(FTokens)) and ((not IsAt(pStops)) or ((VTernaries > 0) and IsAt([WORD_THEN, WORD_ELSE]))) do
  begin
    if IsAt(['procedure', 'function']) then
      SkipMethodHead;
    if IsAt([WORD_BEGIN]) then
    begin
      Branch;
      Continue;
    end;
    if IsAt([WORD_IF]) then
      Inc(VTernaries)
    else if IsAt([WORD_ELSE]) then
      Dec(VTernaries);
    VWrites := VWrites or ((FPos < Length(FTokens)) and (FTokens[FPos].Use = suWrite));
    Skip;
  end;
  FWritten := FWritten or VWrites;
end;

{ A statement that may not run. }
procedure TSelfWalk.Branch;
var
  VBefore: Boolean;
begin
  VBefore := FWritten;
  Statement;
  FWritten := VBefore;
end;

procedure TSelfWalk.Statements(const pStops: array of string);
var
  VStart: Integer;
begin
  while (FPos < Length(FTokens)) and not IsAt(pStops) do
  begin
    VStart := FPos;
    Statement;
    if FPos = VStart then
      Skip;
  end;
end;

procedure TSelfWalk.Statement;
begin
  if IsAt([WORD_BEGIN]) then
  begin
    Skip;
    Statements([WORD_END]);
    Skip;
  end
  else if IsAt([WORD_IF]) then
    IfStatement
  else if IsAt(['case']) then
    CaseStatement
  else if IsAt(['try']) then
    TryStatement
  else if IsAt(['repeat']) then
    RepeatStatement
  else if IsAt(['while', 'for', 'on']) then
  begin
    Expression([WORD_DO]);
    Skip;
    Branch;
  end
  else if IsAt(['with']) then
  begin
    Expression([WORD_DO]);
    Skip;
    Statement;
  end
  else
    Expression(STATEMENT_STOPS);
end;

procedure TSelfWalk.IfStatement;
var
  VBefore, VThen: Boolean;
begin
  Skip;
  Expression([WORD_THEN]);
  Skip;
  VBefore := FWritten;
  Statement;
  VThen := FWritten;
  FWritten := VBefore;
  if not IsAt([WORD_ELSE]) then
    Exit;
  Skip;
  Statement;
  FWritten := FWritten and VThen;
end;

procedure TSelfWalk.CaseStatement;
var
  VBefore, VAll, VElse: Boolean;
begin
  Expression([WORD_OF]);
  Skip;
  VBefore := FWritten;
  VAll := True;
  while (FPos < Length(FTokens)) and not IsAt([WORD_END, WORD_ELSE]) do
  begin
    if IsAt([STATEMENT_END]) then
    begin
      Skip;
      Continue;
    end;
    Expression([LABEL_END, WORD_END, WORD_ELSE]);
    if IsAt([LABEL_END]) then
      Skip;
    FWritten := VBefore;
    Statement;
    VAll := VAll and FWritten;
  end;
  FWritten := VBefore;
  VElse := IsAt([WORD_ELSE]);
  if VElse then
    Skip;
  Statements([WORD_END]);
  Skip;
  FWritten := VBefore or (VElse and VAll and FWritten);
end;

procedure TSelfWalk.TryStatement;
var
  VBefore, VTry, VSelective: Boolean;
begin
  Skip;
  VBefore := FWritten;
  Statements([WORD_FINALLY, WORD_EXCEPT, WORD_END]);
  VTry := FWritten;
  FWritten := VBefore;
  if IsAt([WORD_FINALLY]) then
  begin
    Skip;
    Statements([WORD_END]);
    FWritten := FWritten or VTry;
  end
  else if IsAt([WORD_EXCEPT]) then
  begin
    Skip;
    VSelective := IsAt(['on']);
    Statements([WORD_END]);
    FWritten := if VSelective then VBefore else FWritten and VTry;
  end;
  Skip;
end;

{ Break may leave the loop before the write. }
procedure TSelfWalk.RepeatStatement;
var
  VBefore: Boolean;
begin
  VBefore := FWritten;
  Skip;
  Statements([WORD_UNTIL]);
  Skip;
  Expression(STATEMENT_STOPS);
  FWritten := VBefore;
end;

function CalcDependencies(const pBody, pSelf: string): TArray<string>;
var
  VMacro: TFrMacro;
  VWalk: TSelfWalk;
  VSelfRead: Integer;
begin
  Result := nil;
  VSelfRead := VWalk.FirstRead(BlankStringsAndComments(pBody), pSelf);
  for VMacro in ParseMacros(pBody) do
    if (not SameText(VMacro.Name, pSelf) or (VMacro.Offset = VSelfRead)) and not MatchText(VMacro.Name, Result) then
      Result := Result + [VMacro.Name];
end;

function ParseMacrosWithAliases(const pBody: string; const pAliases: array of string): TArray<TFrMacro>;
begin
  Result := ScanMacros(pBody, True, pAliases);
end;

function CalcInputs(const pBody, pSelf: string; const pAliases: array of string): TArray<TFrInput>;
var
  VMacro: TFrMacro;
  VWalk: TSelfWalk;
  VSelfRead: Integer;
  VInput: TFrInput;
  VSeen: TArray<string>;
  VKey: string;
begin
  Result := nil;
  VSeen := nil;
  VWalk := Default(TSelfWalk);
  VSelfRead := VWalk.FirstRead(BlankStringsAndComments(pBody), pSelf);
  for VMacro in ParseMacrosWithAliases(pBody, pAliases) do
  begin
    if (VMacro.Alias = '') and SameText(VMacro.Name, pSelf) and (VMacro.Offset <> VSelfRead) then
      Continue;
    VKey := VMacro.Alias + '.' + VMacro.Name;
    if MatchText(VKey, VSeen) then
      Continue;
    VSeen := VSeen + [VKey];
    VInput.Alias := VMacro.Alias;
    VInput.Field := VMacro.Name;
    Result := Result + [VInput];
  end;
end;

end.
