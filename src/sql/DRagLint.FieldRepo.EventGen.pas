unit DRagLint.FieldRepo.EventGen;

{ drag-lint 1.61 -- lane FR2-EVENTS: the planner and writer behind `repo gen-events` (PLAN-161 row 5, INBOX R5; design
  docs\superpowers\specs\2026-11-30-fieldrepo-slice2-design.md section 4; contract CONTRACTS-161.md section 5): the
  stored code of a grid column event goes into a NEW handler of the form unit (published declaration + method whose
  body is a DLFR region) and the event is assigned in the DFM. 1.69 (owner 2026-12-15): the region is volatile, as the one
  of `repo gen-calc`; an event whose handler holds the region of this column and event is brought up to date in the unit
  (DRagLint.FieldRepo.GridEventRegion). An event assigned to a handler without that region is the user's own: reported and
  never replaced (Q161-4 A spirit).

  Code lookup (1.53 design 4.5, slice-2 design 4): a TcxGridDBTableView (layout `DBTable`) takes OnGetDisplayText /
  OnCustomDrawCell from the field row (GRID_DISPLAYTEXT_BODY / GRID_DRAWCELL_BODY) and every other column event from
  DL_LAYOUT_EVENTS rows of layout `DBTable` with a FIELD_NAME; a banded view (`DBBanded`) and a layout view
  (`DBLayout`) take every event from DL_LAYOUT_EVENTS of their layout. Events with a known handler signature:
  OnGetDisplayText, OnCustomDrawCell, OnGetDataText, OnGetProperties, OnGetCellHint (the R5 survey of the ORM3 CLIENT
  DFMs), since 1.71 every column event of FR_COLUMN_EVENTS (DRagLint.FieldRepo.GridColumnEvents: OnCustomDrawHeader,
  OnCustomDrawGroupSummaryCell, Properties.OnButtonClick, ...; the handler is named as the IDE does,
  colNOTEPropertiesButtonClick); any other event is a blocked change. Variants: none in 1.61 -- two bodies for one field and event block the
  change and say so (schema 8 adds a VARIANT column when real code needs it).

  The planner reads the bytes of a text DFM and of its unit and renders the new bytes with the byte-level editors of
  DRagLint.FieldRepo.DfmWrite: every byte outside a change is copied unchanged. It writes no file (the caller passes the
  outputs to WriteOutputs, which makes the backups). The repository is read by LoadEventGenRows only.

  View events (1.69, owner 2026-12-15): the code of an event of the VIEW itself (TEventGenRequest.ViewEvents, rows of
  DL_GRID_VIEW_EVENTS) goes into a handler VIEW + event the same way, whole and without macros. A name of its own form the
  code uses and this form and unit lack blocks it.

  Tests: tests\fieldrepo\EventGenTests.dpr (runner tests\autotest\run_v161_FR2EVENTS.ps1: bytes, the CLI, then the
  written form compiles and LOADS and its handlers run). }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridCopy,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridColumnEvents,  // dl:unit DRagLint.FieldRepo.GridColumnEvents accepted -- REVIEWED 2026-12-18 TTCOLEVENTS: the column-event list and its layout names are one set
  DRagLint.FieldRepo.Handlers;

type
  /// <summary>Raised when a plan cannot be made or applied: the view is missing, of a class without column events or
  /// inside a frame instance; an id the plan does not have; a blocked change; a --select file of another plan; a
  /// repository below schema 3.</summary>
  /// <remarks>
  /// Nothing has been changed then. A DFM or unit this model cannot read raises EDfmWriteError instead.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoEventGen.LoadForm (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoEventGen.LoadRequest (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoEventGen.LoadViewEventRows (DRagLint.CLI.RepoEventGen.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.LoadEventGenRows (DRagLint.FieldRepo.EventGen.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEventGen, DRagLint.FieldRepo.EventGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EEventGenError = class(Exception);

  /// <summary>Says which units declare a name: unit names with commas between them, '' = not known (2.19). `.X` asks for the units with a
  /// helper that has the member X, `..X` the same, but '' when another type has a member of that name too (2.20).</summary>
  TFrUnitsOfName = TFunc<string, string>;

  /// <summary>What a unit that gets event code knows besides its own declarations (2.19).</summary>
  /// <remarks>Read only once it is made; not thread-safe. Compiler directives in a uses clause are not evaluated: every unit named
  /// there counts.</remarks>
  TEventNameScope = class
  strict private
    FCode: string;
    FUses: TArray<string>;
    FFromUses: TArray<string>;
    FUnitsOf: TFrUnitsOfName;
    FCoversSource: Boolean;
    function UsesUnit(const pName: string): Boolean;
  public
    /// <summary>Reads the two units.</summary>
    /// <param name="pText">Text of the unit that gets the code.</param>
    /// <param name="pClass">Its form class.</param>
    /// <param name="pFromText">Text of the unit the code comes from; '' = not known.</param>
    /// <param name="pFromClass">Its form class.</param>
    /// <param name="pUnitsOf">Asked last; nil = nobody knows.</param>
    constructor Create(const pText, pClass, pFromText, pFromClass: string; const pUnitsOf: TFrUnitsOfName);
    /// <summary>The names nobody can say compile here.</summary>
    /// <param name="pNames">Names used in the code that the form and its unit do not declare.</param>
    /// <returns>Those no rule explains, a name with the units that declare it in parentheses. Explained is a name of System, one
    /// the unit uses elsewhere, one of a unit it uses, and every name when the source form has the same ancestor class and this
    /// unit uses each unit the source uses.</returns>
    function Unknown(const pNames: TArray<string>): TArray<string>;
    /// <summary>The members in the code that a helper of a unit gives, when this unit does not use that unit (2.20).</summary>
    /// <param name="pCode">The code of an event; `FText[1].IsDigit` needs System.Character, for example.</param>
    /// <returns>Each member once, its units in parentheses.</returns>
    /// <remarks>Without an index only the members of TCharHelper are known. When the source unit is known it has to use the unit of the
    /// helper, else the member belongs to something else; when it is not, no other type may have a member of that name.</remarks>
    function UnknownMembers(const pCode: string): TArray<string>;
  end;

  /// <summary>One stored event body of one field. Made by LoadEventGenRows (or by a test).</summary>
  /// <remarks>
  /// A value type.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.BodyCount (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.Content (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanAssigned (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.ProviderCode (DRagLint.FieldRepo.EventGen.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEventGenRow = record
    /// <summary>FIELD_NAME of the field whose columns get the handler.</summary>
    FieldName: string;
    /// <summary>The event as the DFM names it, e.g. OnGetDisplayText.</summary>
    Event: string;
    /// <summary>Pascal statements with {{FIELD}} component macros (1.54 handler rules).</summary>
    Body: string;
    /// <summary>Where the body is stored, for messages: `DL_FIELDS_INFO.GRID_DISPLAYTEXT_BODY` or
    /// `DL_LAYOUT_EVENTS DBTable`.</summary>
    Source: string;
    /// <summary>2.19: the names of its own form the code uses, as TFrViewEvent.Names; the change is blocked when this form and unit lack
    /// one. '' = not known.</summary>
    Names: string;
  end;

  /// <summary>What to generate.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas) ?, DRagLint.CLI.RepoEventGen.LoadRequest (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoEventGen.LoadViewEventRows (DRagLint.CLI.RepoEventGen.pas) ?, DRagLint.FieldRepo.EventGen.PlanEventGen (DRagLint.FieldRepo.EventGen.pas) ?, DRagLint.FieldRepo.EventGen.TEventGenPlanner.Plan (DRagLint.FieldRepo.EventGen.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoEventGen, DRagLint.FieldRepo.EventGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEventGenRequest = record
    /// <summary>Component name of the TcxGridDBTableView, TcxGridDBBandedTableView or TcxGridDBLayoutView.</summary>
    View: string;
    /// <summary>TABLE_NAME the rows are of; only shown (messages, JSON).</summary>
    TableName: string;
    /// <summary>The stored bodies offered, in repository order (LoadEventGenRows).</summary>
    Rows: TArray<TEventGenRow>;
    /// <summary>1.64: the FIELD_NAMEs of the table (LoadEventGenFields). Read only for a `TFDGPGridTableView`: it has
    /// no design-time dataset, so its macros are checked against these; empty = every macro is blocked.</summary>
    Fields: TArray<string>;
    /// <summary>1.69: the stored events of the view itself, or (gen-events --from) of a view of another form whose code this
    /// view gets. FormName and ViewName of a row say whose code it is.</summary>
    ViewEvents: TArray<TFrViewEvent>;
    /// <summary>1.69: FORM.VIEW of the other views of the same table the repository holds view events of; only named in a
    /// remark, when ViewEvents is empty.</summary>
    OtherViews: TArray<string>;
    /// <summary>2.19: text of the unit the code comes from and its form class; '' = not known. With them column events are checked for
    /// names as view events are, and a name of a unit both use counts as known.</summary>
    FromUnit: string;
    FromClass: string;
    /// <summary>2.19: asked for the units that declare a name; nil = nobody knows.</summary>
    UnitsOf: TFrUnitsOfName;
  end;

  /// <summary>How ApplyEventGen carries out one change. Made by PlanEventGen; read-only for callers.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas) ?, DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas) ?, DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanAssigned (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanColumn (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanViewEvent (DRagLint.FieldRepo.EventGen.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEventGenStep = record
    /// <summary>Id of the change.</summary>
    ChangeId: Integer;
    /// <summary>Component name of the column (1.69: or of the view, for a view event) and the event it gets.</summary>
    Column: string;
    Event: string;
    /// <summary>The new method: name, parameter list without parentheses, lines between begin and end (the DLFR
    /// region `COLUMN.EVENT`).</summary>
    Handler: string;
    Params: string;
    Body: string;
    /// <summary>1.69: True = the handler exists and Job brings its volatile region up to date (Body is '' then, the DFM is
    /// not changed); False = the handler is new.</summary>
    Update: Boolean;
    Job: TFrhJob;
  end;

  /// <summary>The plan of one run.</summary>
  /// <remarks>
  /// A value: it owns nothing but its arrays. The same form bytes and request always give the same change ids
  /// and the same PlanId.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas), DRagLint.CLI.RepoEventGen.ChosenIds (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoEventGen.PrintResult (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoEventGen.RunOptions (DRagLint.CLI.RepoEventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.Plan (DRagLint.FieldRepo.EventGen.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoEventGen, DRagLint.FieldRepo.EventGen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TEventGenPlan = record
    /// <summary>The form and the request the plan was made from.</summary>
    Form: TGridCopyForm;
    Request: TEventGenRequest;
    /// <summary>The DFM root object name, the class of the view and its layout type (DBTable, DBBanded, DBLayout).</summary>
    FormName: string;
    ViewClass: TFrGridViewClass;
    Layout: string;
    /// <summary>1.64: True when the view is an FDGridProvider `TFDGPGridTableView` (ViewClass is then
    /// fgvCxGridDBTableView, Layout DBTable): macros are expanded in the provider dialect (ProviderMacroBody).</summary>
    Provider: Boolean;
    /// <summary>The changes in id order (ids 1..n), one per column and event: op insert, Target `FILE.dfm COLUMN`,
    /// Prop the event, NewValue the new handler; 1.69 op update = the volatile region of an assigned handler is rewritten,
    /// OldValue = NewValue = the handler; the events of the view itself follow, Target `FILE.dfm VIEW`. Blocked = why it can never be applied; every other change is checked, but (1.69) a view
    /// event from another form or view whose code uses names nobody could check.</summary>
    Changes: TArray<TFrChange>;
    /// <summary>One entry per change, same index: where the body is stored; an update adds what the rewrite does (hand edits
    /// overwritten and how many lines go, a hashed region converted).</summary>
    Notes: TArray<string>;
    /// <summary>Remarks about the whole plan: every event assigned already (not replaced), why there is no change, and
    /// (an inherited view) each field with stored code whose column only the ancestor DFM declares, and (1.69.1) each inherited
    /// column with an event here whose field no DFM read names.</summary>
    Remarks: TArray<string>;
    /// <summary>One step per change that is not blocked, in id order.</summary>
    Steps: TArray<TEventGenStep>;
    /// <summary>16 hex digits naming the form bytes, the request and the changes; a --select file names it.</summary>
    PlanId: string;
  end;

const
  /// <summary>DL_LAYOUT_EVENTS.LAYOUT_TYPE of a TcxGridDBTableView, a TcxGridDBBandedTableView, a TcxGridDBLayoutView.</summary>
  EVENTGEN_LAYOUT_TABLE = FR_COLUMN_LAYOUT_TABLE;
  EVENTGEN_LAYOUT_BANDED = FR_COLUMN_LAYOUT_BANDED;
  EVENTGEN_LAYOUT_LAYOUT = FR_COLUMN_LAYOUT_LAYOUT;

  /// <summary>Starts the note of a change whose code uses names nobody can check; the names follow (2.19).</summary>
  EVENT_NOTE_UNCHECKED = 'not checked, declared in neither form: ';

/// <summary>The handler parameter list of a column event.</summary>
/// <param name="pEvent">Event name (case-insensitive).</param>
/// <returns>The parameter list without parentheses, as the DevExpress event type declares it; '' for an event
/// without a known signature.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanAssigned (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanColumn (DRagLint.FieldRepo.EventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.EventGen.SignatureIndex</para>
/// <para>Returns: if VIndex &lt; 0 then ''</para>
/// <seealso cref="DRagLint.FieldRepo.EventGen.SignatureIndex"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EventGenParams(const pEvent: string): string;

/// <summary>The FORM_NAME, layout type and repository table of one view of a form.</summary>
/// <param name="pForm">The form; only the DFM is read.</param>
/// <param name="pView">Component name of the view.</param>
/// <param name="pFormName">Receives the DFM root object name.</param>
/// <param name="pLayout">Receives DBTable, DBBanded or DBLayout.</param>
/// <returns>The dataset's `UpdateOptions.UpdateTableName`, else `UpdateTableName`, else `TableName` (upper case, quotes
/// removed); 1.64, a `TFDGPGridTableView` (layout DBTable): the `TABLE=` part of its `DescribeKey`; '' when the view's
/// dataset is not on this form or states none of them.</returns>
/// <exception cref="EEventGenError">The form has no such component, it is not a TcxGridDBTableView /
/// TcxGridDBBandedTableView / TcxGridDBLayoutView / TFDGPGridTableView, or it belongs to a frame instance.</exception>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.LoadRequest (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.EventGen.TEventGenPlanner.Create, DRagLint.FieldRepo.EventGen.TEventGenPlanner.FormName, DRagLint.FieldRepo.EventGen.TEventGenPlanner.Layout, DRagLint.FieldRepo.EventGen.TEventGenPlanner.OpenView, DRagLint.FieldRepo.EventGen.TEventGenPlanner.TableName</para>
/// <para>Returns: VPlanner.TableName</para>
/// <para>Mutates: pFormName (out), pLayout (out)</para>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.FormName"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.Layout"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.OpenView"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.TableName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EventGenTableOf(const pForm: TGridCopyForm; const pView: string; out pFormName, pLayout: string): string;

/// <summary>The stored event bodies of one table for one layout type, in repository order.</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pTableName">TABLE_NAME (case-insensitive).</param>
/// <param name="pLayout">DBTable, DBBanded or DBLayout (case-insensitive).</param>
/// <returns>DBTable: per DL_FIELDS_INFO row of the table (rowid order) its non-blank GRID_DISPLAYTEXT_BODY
/// (OnGetDisplayText) and GRID_DRAWCELL_BODY (OnCustomDrawCell); then, for every layout, the DL_LAYOUT_EVENTS rows of
/// the table and layout with a FIELD_NAME and non-blank EVENT_CODE, by FIELD_NAME and EVENT_NAME. View events
/// (FIELD_NAME '') are left out.</returns>
/// <exception cref="EEventGenError">The repository is below schema 3 (no event columns).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.LoadRequest (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.EventGen.AddRow, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.Sql.WideBind.OpenWide, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.FieldRepo.EventGen.AddRow"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.RepoSchemaVersion"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadEventGenRows(pConn: TFDConnection; const pTableName, pLayout: string): TArray<TEventGenRow>;

/// <summary>1.64: the field names of one table, for the macros of a `TFDGPGridTableView` (TEventGenRequest.Fields).</summary>
/// <param name="pConn">An open repository connection (read only is enough).</param>
/// <param name="pTableName">TABLE_NAME (case-insensitive).</param>
/// <returns>The non-blank FIELD_NAMEs of the table's DL_FIELDS_INFO rows, in rowid order (unbound entries included:
/// a macro naming one is still refused by the provider dialect only when the name is not here).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.LoadRequest (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.Sql.WideBind.OpenWide, System.SysUtils.Trim</para>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadEventGenFields(pConn: TFDConnection; const pTableName: string): TArray<string>;

/// <summary>Plans a run; nothing is written.</summary>
/// <param name="pForm">The form: DFM bytes, and the unit's bytes when there is a unit.</param>
/// <param name="pRequest">The view and the stored bodies.</param>
/// <returns>The plan. For every column of the view (DFM order) whose DataBinding.FieldName (1.69.1: of an inherited column that
/// does not state it, the one in pForm.AncestorDfms; so too the dataset of the view) is the field of a row, and
/// per row of that field (row order): an event the column states already is a remark (`COLUMN.EVENT is assigned to
/// HANDLER already: not replaced`) when HANDLER holds no region COLUMN.EVENT, a remark `... already: its region is current`
/// when the region holds the stored code, else (1.69) an update of the region, BLOCKED when the region cannot be rewritten
/// (a hashed region edited by hand, as repo gen-calc refuses it); an event not assigned is an insert of handler COLUMN + event
/// without `On`. BLOCKED: no unit that
/// declares the form class; an event without a known signature; a second body for the same field and event (both
/// changes); (1.69.1) an event not assigned of a column the DFM inherits: the ancestor form may assign it, and a handler here
/// would replace that one; (1.69) a view event whose code uses a component, member or declaration of its own form that this form and unit do
/// not have (each is named; names no form declares are listed in the note of the change when the code comes from another form or
/// view: DL cannot check them); a handler name the unit already has; a handler whose types the interface uses clause lacks
/// (cxGridCustomTableView; cxGraphics for OnCustomDrawCell; cxEdit for OnGetProperties; System.Types / Winapi.Windows
/// and Vcl.Controls for OnGetCellHint); code whose macro names a field the view's dataset does not have.
/// 1.64, a `TFDGPGridTableView`: its `TFDGPGridColumn` items are planned as a table view's columns and the macros
/// are expanded in the provider dialect (ProviderMacroBody: `{{F}}` = `TFDGPGridTableView(VIEW).FieldValue(RECORD,
/// 'F')`; VIEW / RECORD = `Sender` / `AViewInfo.GridRecord` in OnCustomDrawCell, `Sender.GridView` /
/// `Sender.GridView.ViewData.GetRecordByRecordIndex(ARecordIndex)` in OnGetDataText, else `Sender.GridView` /
/// `ARecord`); BLOCKED in addition: a macro naming no field of pRequest.Fields, a written macro or a member the
/// dialect lacks, and code that calls VarIsNull / VarToStr in a unit whose interface lacks System.Variants.</returns>
/// <exception cref="EEventGenError">As EventGenTableOf.</exception>
/// <exception cref="EDfmWriteError">The DFM is binary or cannot be read.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.RunOptions (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.EventGen.TEventGenPlanner.Create, DRagLint.FieldRepo.EventGen.TEventGenPlanner.Plan</para>
/// <para>Returns: VPlanner.Plan(pRequest)</para>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.Create"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.TEventGenPlanner.Plan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanEventGen(const pForm: TGridCopyForm; const pRequest: TEventGenRequest): TEventGenPlan;

/// <summary>The ids of the changes a plan applies by default: every checked change that is not blocked.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>The ids in order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.ChosenIds (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EventGenDefaultIds(const pPlan: TEventGenPlan): TArray<Integer>;

/// <summary>Resolves the lines of a --select file against a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pLines">One id per line, or `all`; blank lines and lines starting `#` are ignored, except
/// `# plan ID`, which must name this plan.</param>
/// <returns>The chosen ids in order, without duplicates.</returns>
/// <exception cref="EEventGenError">A `# plan` line names another plan.</exception>
/// <exception cref="EFrChangeSetError">An unknown id, a bad line, or a blocked change named by id.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.ChosenIds (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.SelectChanges, System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/2</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.SelectChanges"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectEventGen(const pPlan: TEventGenPlan; const pLines: TArray<string>): TArray<Integer>;

/// <summary>The new bytes of the files a plan changes; no file is written.</summary>
/// <param name="pPlan">A plan of PlanEventGen.</param>
/// <param name="pIds">The ids of the changes to apply (EventGenDefaultIds, SelectEventGen).</param>
/// <returns>The DFM (each chosen column gets `EVENT = HANDLER` after its last property; left out when only updates are
/// chosen) and the unit (the regions of the chosen updates rewritten, each new handler declared after the component
/// declarations and implemented before the final `end.`), OldBytes = the plan's bytes; empty when pIds is empty. Pass it to
/// WriteOutputs.</returns>
/// <exception cref="EEventGenError">An id the plan does not have, or a blocked change.</exception>
/// <exception cref="EDfmWriteError">The text around a change is not one item per line, or the RTL cannot convert the
/// new DFM text to binary (checked before the bytes are returned).</exception>
/// <exception cref="EGridEventRegionError">A region cannot be rewritten in the unit.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.RunOptions (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmTextToBinary, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Output, DRagLint.FieldRepo.EventGen.IndexOfId, DRagLint.FieldRepo.GridEventRegion.ApplyGridEventJobs, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: nil; [VUnitOutput]; [VOutput, VUnitOutput]</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmTextToBinary"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyEventGen(const pPlan: TEventGenPlan; const pIds: TArray<Integer>): TArray<TDfmwOutput>;

/// <summary>A plan as ASCII text.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`# plan ID`, `gen-events TABLE -> VIEW (CLASS, layout LAYOUT) in FILE: N changes, B blocked`, the lines of
/// RenderChangeSetText (direction repo-to-dfm) with a `  NOTE: text` line after each change, then one `NOTE: text`
/// line per remark.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.PrintResult (DRagLint.CLI.RepoEventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.RenderChangeSetText, DRagLint.FieldRepo.EventGen.BlockedCount, DRagLint.FieldRepo.EventGen.PlanViewClassName, System.SysUtils.ExtractFileName, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.RenderChangeSetText"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.BlockedCount"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.PlanViewClassName"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderEventGenText(const pPlan: TEventGenPlan): TArray<string>;

/// <summary>A plan as one JSON object, without the run fields.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>`{"verb":"gen-events","plan","form","dfm","unit","view","class","layout","table",
/// "handlers":[{"id","column","event","handler","op"}],"changeSet":{..},"notes":[..],"remarks":[..]}` on one line;
/// handlers has one entry per change that is not blocked; changeSet is RenderChangeSetJson verbatim.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoEventGen.PrintResult (DRagLint.CLI.RepoEventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.Seal (DRagLint.FieldRepo.EventGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.ChangeSet.RenderChangeSetJson, DRagLint.FieldRepo.EventGen.PlanViewClassName, DRagLint.FieldRepo.EventGen.StringsJson, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONValue.ParseJSONValue/3</para>
/// <para>Returns: VRoot.ToJSON</para>
/// <seealso cref="DRagLint.FieldRepo.ChangeSet.RenderChangeSetJson"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.PlanViewClassName"/>
/// <seealso cref="DRagLint.FieldRepo.EventGen.StringsJson"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderEventGenJson(const pPlan: TEventGenPlan): string;

implementation

uses
  DRagLint.Sql.WideBind,
  System.StrUtils,
  System.Hash,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Stan.Param,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.FieldRepo.DfmReadCalc,
  DRagLint.FieldRepo.GridEventRegion,
  DRagLint.FieldRepo.GridViewEventRead,
  DRagLint.FieldRepo.GridWrite,
  DRagLint.FieldRepo.Schema;

const
  LAYOUTS: array[TFrGridViewClass] of string = (EVENTGEN_LAYOUT_TABLE, '', EVENTGEN_LAYOUT_BANDED, EVENTGEN_LAYOUT_LAYOUT);
  CRLF = #13#10;
  PLAN_ID_LENGTH = 16;
  PLAN_LINE_WORDS = 3; // # plan ID, as the tokens of a --select line
  EVENTS_SCHEMA = 3; // the schema that gave DL_FIELDS_INFO its event columns
  KIND_INLINE = 'inline';
  KIND_INHERITED = 'inherited';
  PROP_FIELD_NAME = 'DataBinding.FieldName';
  PROP_SOURCE = 'DataController.DataSource';
  PROP_DATASET = 'DataSet';
  PROP_FIELD = 'FieldName';
  TABLE_PROPS: array[0..2] of string = ('UpdateOptions.UpdateTableName', 'UpdateTableName', 'TableName');
  EVENT_DISPLAY_TEXT = 'OnGetDisplayText';
  EVENT_DRAW_CELL = 'OnCustomDrawCell';
  SOURCE_DISPLAY_TEXT = 'DL_FIELDS_INFO.GRID_DISPLAYTEXT_BODY';
  SOURCE_DRAW_CELL = 'DL_FIELDS_INFO.GRID_DRAWCELL_BODY';
  SOURCE_LAYOUT = 'DL_LAYOUT_EVENTS ';
  SOURCE_VIEW_EVENT = 'DL_GRID_VIEW_EVENTS %s.%s';
  PAT_USES = '\buses\b([^;]*);';
  PAT_ANCESTOR = '\b%s\s*=\s*class\s*\(\s*([\w.]+)';
  PAT_WORD = '\b%s\b';
  PAT_MEMBER = '\.\s*(\w+)';
  CHAR_UNIT = 'System.Character';
  { of TCharHelper; ToUpper and ToLower are members of the string helper too }
  CHAR_MEMBERS: array[0..10] of string = ('IsDigit', 'IsLetter', 'IsLetterOrDigit', 'IsNumber', 'IsControl', 'IsLower', 'IsUpper',
    'IsPunctuation', 'IsSeparator', 'IsSymbol', 'IsWhiteSpace');
  UNIT_SYSTEM: array[0..1] of string = ('System', 'SysInit');
  { names every unit has }
  SYSTEM_NAMES: array[0..19] of string = ('Self', 'True', 'False', 'nil', 'Exit', 'Break', 'Continue', 'Result', 'Integer',
    'string', 'Boolean', 'Double', 'Variant', 'Inc', 'Dec', 'Length', 'Copy', 'Pos', 'Assigned', 'Round');
  WHY_NO_UNIT = 'no unit: a new handler needs its declaration in the form class';
  WHY_INHERITED = '%s is inherited and the ancestor form may assign %s itself: generate in the ancestor''s DFM and unit';
  WHY_TWO_BODIES = 'the repository holds two bodies for %s %s: one body per field and event (there are no variants)';
  SQL_FIELD_BODIES = 'SELECT "FIELD_NAME", "GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY" FROM "DL_FIELDS_INFO" ' +
    'WHERE UPPER("TABLE_NAME") = UPPER(:T) ORDER BY rowid';
  SQL_LAYOUT_BODIES = 'SELECT "FIELD_NAME", "EVENT_NAME", "EVENT_CODE", "LAYOUT_TYPE" FROM "DL_LAYOUT_EVENTS" ' +
    'WHERE UPPER("TABLE_NAME") = UPPER(:T) AND UPPER("LAYOUT_TYPE") = UPPER(:L) ' +
    'AND TRIM(COALESCE("FIELD_NAME", '''')) <> '''' ORDER BY "FIELD_NAME", "EVENT_NAME"';
  { indexes into the fields of SQL_FIELD_BODIES and SQL_LAYOUT_BODIES }
  COL_FIELD = 0;
  COL_TEXT = 1;
  COL_DRAW = 2;
  COL_EVENT = 1;
  COL_CODE = 2;
  COL_LAYOUT = 3;
  { 1.64: the FDGridProvider view and the expressions its handlers read a row with (ProviderMacroBody) }
  FDGP_VIEW_CLASS = 'TFDGPGridTableView';
  PROP_DESCRIBE_KEY = 'DescribeKey';
  DESCRIBE_SEPARATOR = '|';
  DESCRIBE_TABLE = 'TABLE=';
  FDGP_ITEM_VIEW = 'Sender.GridView';
  FDGP_ITEM_RECORD = 'ARecord';
  FDGP_DRAW_VIEW = 'Sender';
  FDGP_DRAW_RECORD = 'AViewInfo.GridRecord';
  FDGP_DATA_RECORD = 'Sender.GridView.ViewData.GetRecordByRecordIndex(ARecordIndex)';
  EVENT_DATA_TEXT = 'OnGetDataText';
  VARIANT_CALLS: array[0..1] of string = ('VarIsNull(', 'VarToStr(');
  UNIT_VARIANTS: array[0..1] of string = ('System.Variants', 'Variants');
  SQL_FIELD_NAMES = 'SELECT "FIELD_NAME" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ' +
    'AND TRIM(COALESCE("FIELD_NAME", '''')) <> '''' ORDER BY rowid';

function SignatureIndex(const pEvent: string): Integer;
begin
  for Result := 0 to High(FR_COLUMN_EVENTS) do
    if SameText(FR_COLUMN_EVENTS[Result].Event, pEvent) then
      Exit;
  Result := -1;
end;

{ The events of FR_COLUMN_EVENTS, comma-separated. }
function KnownColumnEvents: string;
var
  VType: TFrViewEventType;
begin
  Result := '';
  for VType in FR_COLUMN_EVENTS do
    Result := Result + (if Result = '' then '' else ', ') + VType.Event;
end;

function EventGenParams(const pEvent: string): string;
var
  VIndex: Integer;
begin
  VIndex := SignatureIndex(pEvent);
  Result := if VIndex < 0 then '' else FR_COLUMN_EVENTS[VIndex].Params;
end;

function BytesText(const pBytes: TBytes; pFrom, pTo: Integer): string;
var
  VI: Integer;
begin
  SetLength(Result, pTo - pFrom);
  for VI := pFrom to pTo - 1 do
    Result[VI - pFrom + 1] := Char(pBytes[VI]);
end;

function IndexOfId(const pIds: TArray<Integer>; pId: Integer): Integer;
begin
  for Result := 0 to High(pIds) do
    if pIds[Result] = pId then
      Exit;
  Result := -1;
end;

{ The objects directly inside an object of a DFM. }
function Children(pDoc: TDfmDocument; pObject: Integer): TArray<Integer>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := pObject + 1 to High(pDoc.Objects) do
    if pDoc.Objects[VI].Parent = pObject then
      Result := Result + [VI];
end;

type
  TEventGenPlanner = class
  strict private
    FForm: TGridCopyForm;
    FDoc: TDfmDocument;
    FChain: TArray<TDfmDocument>; // FDoc, then the DFMs of the ancestor forms, nearest first
    FUnit: TDfmUnitDocument;
    FUnitProblem: string;
    FFormClass: string;
    FFileName: string;
    FPlan: TEventGenPlan;
    FView: Integer;
    FDatasetName: string;
    FFields: TArray<TFrhField>;
    FTaken: TArray<string>;
    FDeclared: TArray<string>; // the names the form and its unit declare (ReadDeclared)
    FScope: TEventNameScope; // made by the first question (UncheckedNames)
    function ChainText(const pObject, pName: string): string;
    function ChainName(const pObject: string): string;
    function IsInherited(pObject: Integer): Boolean;
    function FieldOf(pColumn: Integer): string;
    procedure FindDataset;
    procedure CheckUnit;
    function MissingUnit(const pUnits: string): string;
    function BodyCount(const pField, pEvent: string): Integer;
    function AddChange(const pColumn, pEvent, pHandler, pBlocked, pNote: string): Integer;
    function Content(const pRow: TEventGenRow; out pContent: string): string;
    function ProviderCode(const pRow: TEventGenRow; out pCode: string): string;
    procedure PlanAssigned(const pColumn, pHandler: string; const pRow: TEventGenRow);
    procedure PlanColumn(pColumn: Integer; const pRow: TEventGenRow);
    procedure RemarkAncestorColumns(const pSeen: TArray<string>);
    procedure ReadDeclared;
    function MissingProblem(const pNames, pWhose: string): string;
    function UncheckedNames(const pCode, pNames, pParams: string; pNamesToo: Boolean): string;
    function KnowsUnits: Boolean;
    function RowProblem(const pRow: TEventGenRow): string;
    procedure MarkUnchecked(const pNames: string);
    procedure PlanViewEvent(const pEvent: TFrViewEvent);
    procedure Seal;
  public
    constructor Create(const pForm: TGridCopyForm);
    destructor Destroy; override;
    procedure OpenView(const pName: string);
    function TableName: string;
    function Plan(const pRequest: TEventGenRequest): TEventGenPlan;
    function FormName: string;
    function Layout: string;
  end;

{ TEventNameScope }

constructor TEventNameScope.Create(const pText, pClass, pFromText, pFromClass: string; const pUnitsOf: TFrUnitsOfName);

  function UnitsIn(const pCode: string): TArray<string>;
  var
    VMatch: TMatch;
    VItem: string;
  begin
    Result := nil;
    for VMatch in TRegEx.Matches(pCode, NamePattern(PAT_USES), [roIgnoreCase]) do
      for VItem in VMatch.Groups[1].Value.Split([',']) do
        Result := Result + [(VItem.Trim + ' ').Split([' ', #9, #13, #10])[0]]; // without `in '...'`
  end;

  function AncestorIn(const pCode, pOf: string): string;
  var
    VMatch: TMatch;
  begin
    VMatch := TRegEx.Match(pCode, NamePattern(Format(PAT_ANCESTOR, [pOf])), [roIgnoreCase]);
    Result := if VMatch.Success then VMatch.Groups[1].Value.Substring(VMatch.Groups[1].Value.LastIndexOf('.') + 1) else '';
  end;

var
  VFrom, VName: string;
begin
  inherited Create;
  FUnitsOf := pUnitsOf;
  FCode := ScanPascal(pText).Code;
  FUses := UnitsIn(FCode);
  if pFromText = '' then
    Exit;
  VFrom := ScanPascal(pFromText).Code;
  FCoversSource := (AncestorIn(FCode, pClass) <> '') and SameText(AncestorIn(FCode, pClass), AncestorIn(VFrom, pFromClass));
  FFromUses := UnitsIn(VFrom);
  for VName in FFromUses do
    FCoversSource := FCoversSource and UsesUnit(VName);
end;

{ True for a unit in a uses clause, also with its namespace on one side only (Graphics, Vcl.Graphics). }
function IsUnitIn(const pName: string; const pUses: TArray<string>): Boolean;
var
  VUnit: string;
begin
  Result := MatchText(pName, UNIT_SYSTEM) or MatchText(pName, pUses);
  for VUnit in pUses do
    Result := Result or EndsText('.' + VUnit, pName) or EndsText('.' + pName, VUnit);
end;

function TEventNameScope.UsesUnit(const pName: string): Boolean;
begin
  Result := IsUnitIn(pName, FUses);
end;

function TEventNameScope.UnknownMembers(const pCode: string): TArray<string>;
var
  VMatch: TMatch;
  VName, VUnits, VUnit: string;
  VAsked: TArray<string>;
  VIsKnown, VIsOfSource, VHasSource: Boolean;
begin
  Result := nil;
  if FCoversSource then
    Exit;
  VHasSource := FFromUses <> nil;
  VAsked := nil;
  for VMatch in TRegEx.Matches(ScanPascal(pCode).Code, NamePattern(PAT_MEMBER)) do
  begin
    VName := VMatch.Groups[1].Value;
    if MatchText(VName, VAsked) then
      Continue;
    VAsked := VAsked + [VName];
    VUnits := if Assigned(FUnitsOf) then FUnitsOf((if VHasSource then '.' else '..') + VName) else '';
    if (VUnits = '') and MatchText(VName, CHAR_MEMBERS) then
      VUnits := CHAR_UNIT;
    VIsKnown := False;
    VIsOfSource := not VHasSource and (VUnits <> '');
    for VUnit in VUnits.Split([','], TStringSplitOptions.ExcludeEmpty) do
    begin
      VIsKnown := VIsKnown or UsesUnit(VUnit);
      VIsOfSource := VIsOfSource or IsUnitIn(VUnit, FFromUses);
    end;
    if VIsOfSource and not VIsKnown then
      Result := Result + [VName + ' (' + VUnits.Replace(',', ', ') + ')'];
  end;
end;

function TEventNameScope.Unknown(const pNames: TArray<string>): TArray<string>;
var
  VName, VUnits, VUnit: string;
  VIsKnown: Boolean;
begin
  Result := nil;
  if FCoversSource then
    Exit;
  for VName in pNames do
  begin
    if MatchText(VName, SYSTEM_NAMES) or TRegEx.IsMatch(FCode, NamePattern(Format(PAT_WORD, [VName])), [roIgnoreCase]) then
      Continue;
    VUnits := if Assigned(FUnitsOf) then FUnitsOf(VName) else '';
    VIsKnown := False;
    for VUnit in VUnits.Split([','], TStringSplitOptions.ExcludeEmpty) do
      VIsKnown := VIsKnown or UsesUnit(VUnit);
    if not VIsKnown then
      Result := Result + [VName + (if VUnits = '' then '' else ' (' + VUnits.Replace(',', ', ') + ')')];
  end;
end;

{ TEventGenPlanner }

constructor TEventGenPlanner.Create(const pForm: TGridCopyForm);
var
  VBytes: TBytes;
begin
  inherited Create;
  FForm := pForm;
  FDoc := TDfmDocument.Create(pForm.DfmBytes, pForm.DfmFile);
  FChain := [FDoc];
  FFileName := ExtractFileName(pForm.DfmFile);
  if Length(FDoc.Objects) > 0 then
  begin
    FFormClass := FDoc.Objects[0].ObjClass;
    FPlan.FormName := FDoc.Objects[0].Name;
  end;
  FView := -1;
  try
    for VBytes in pForm.AncestorDfms do
      FChain := FChain + [TDfmDocument.Create(VBytes, 'an ancestor of ' + pForm.DfmFile)];
  except  // not lost -- the chain ends at an ancestor DFM nobody can read, as at one that is not found; FieldOf then says which columns are not checked
    on EDfmWriteError do
      Exit;
  end;
end;

destructor TEventGenPlanner.Destroy;
var
  VI: Integer;
begin
  FScope.Free;
  FUnit.Free;
  for VI := 1 to High(FChain) do
    FChain[VI].Free;
  FDoc.Free;
  inherited;
end;

{ 1.69.1: a property as the form has it at run time: the nearest DFM of the chain that states it, up to the one that declares
  the object (an `inherited` object states only what it changes). '' = stated nowhere. }
function TEventGenPlanner.ChainText(const pObject, pName: string): string;
var
  VDoc: TDfmDocument;
  VObject: Integer;
begin
  if pObject <> '' then
    for VDoc in FChain do
    begin
      VObject := VDoc.FindObject(pObject, '');
      if VObject < 0 then
        Continue;
      if VDoc.TryProp(VObject, pName, Result) then
        Exit;
      if not SameText(VDoc.Objects[VObject].Kind, KIND_INHERITED) then
        Break;
    end;
  Result := '';
end;

{ The component's name as the nearest DFM of the chain spells it; '' = no DFM has it. }
function TEventGenPlanner.ChainName(const pObject: string): string;
var
  VDoc: TDfmDocument;
  VObject: Integer;
begin
  for VDoc in FChain do
  begin
    VObject := VDoc.FindObject(pObject, '');
    if VObject >= 0 then
      Exit(VDoc.Objects[VObject].Name);
  end;
  Result := '';
end;

function TEventGenPlanner.IsInherited(pObject: Integer): Boolean;
begin
  Result := SameText(FDoc.Objects[pObject].Kind, KIND_INHERITED);
end;

{ The field of a column. An inherited one that no DFM read gives a field and that has an event here gets a remark. }
function TEventGenPlanner.FieldOf(pColumn: Integer): string;
var
  VSignature: TFrViewEventType;
  VDoc: TDfmDocument;
  VObject: Integer;
  VHandler: string;
begin
  Result := ChainText(FDoc.Objects[pColumn].Name, PROP_FIELD_NAME);
  if (Result <> '') or not IsInherited(pColumn) then
    Exit;
  for VDoc in FChain do
  begin
    VObject := VDoc.FindObject(FDoc.Objects[pColumn].Name, '');
    if (VObject >= 0) and not SameText(VDoc.Objects[VObject].Kind, KIND_INHERITED) then
      Exit; // declared there without a field
  end;
  for VSignature in FR_COLUMN_EVENTS do
    if FDoc.TryProp(pColumn, VSignature.Event, VHandler) then
    begin
      FPlan.Remarks := FPlan.Remarks + [FDoc.Objects[pColumn].Name + ' is inherited and no DFM of an ancestor that names its '
        + 'field was read: its events are not checked'];
      Exit;
    end;
end;

function TEventGenPlanner.FormName: string;
begin
  Result := FPlan.FormName;
end;

function TEventGenPlanner.Layout: string;
begin
  Result := FPlan.Layout;
end;

{ The view, its class and layout type; EEventGenError when it is no view with column events. }
procedure TEventGenPlanner.OpenView(const pName: string);
var
  VParent: Integer;
begin
  FView := if pName = '' then -1 else FDoc.FindObject(pName, '');
  if FView < 0 then
    raise EEventGenError.Create(FForm.DfmFile + ': no grid view ' + pName);
  { 1.64: an FDGridProvider view is a table view (layout DBTable) whose columns are TFDGPGridColumn }
  FPlan.Provider := SameText(FDoc.Objects[FView].ObjClass, FDGP_VIEW_CLASS);
  if FPlan.Provider then
    FPlan.ViewClass := fgvCxGridDBTableView
  else if not FrViewClassFromName(FDoc.Objects[FView].ObjClass, FPlan.ViewClass) or (LAYOUTS[FPlan.ViewClass] = '') then
    raise EEventGenError.Create(FForm.DfmFile + ': ' + pName + ' is a ' + FDoc.Objects[FView].ObjClass
      + ', not a TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView or TFDGPGridTableView (only their '
      + 'columns have events)');
  VParent := FDoc.Objects[FView].Parent;
  while VParent > 0 do
  begin
    if SameText(FDoc.Objects[VParent].Kind, KIND_INLINE) then
      raise EEventGenError.Create(FForm.DfmFile + ': ' + pName + ' belongs to the frame instance '
        + FDoc.Objects[VParent].Name + ': generate in the frame''s own DFM and unit');
    VParent := FDoc.Objects[VParent].Parent;
  end;
  FPlan.Layout := LAYOUTS[FPlan.ViewClass];
  FindDataset;
end;

function HasComponent(const pFields: TArray<TFrhField>; const pName: string): Boolean;
var
  VField: TFrhField;
begin
  for VField in pFields do
    if SameText(VField.CompName, pName) then
      Exit(True);
  Result := False;
end;

{ The dataset behind the view's data source, and its persistent fields as handler macros see them; in an inherited form also
  those only an ancestor's DFM has. }
procedure TEventGenPlanner.FindDataset;
var
  VDoc: TDfmDocument;
  VDataset, VChild: Integer;
  VField: TFrhField;
  VName: string;
begin
  FDatasetName := '';
  FFields := nil;
  VName := ChainText(FDoc.Objects[FView].Name, PROP_SOURCE);
  VName := if IsValidIdent(VName) then ChainText(VName, PROP_DATASET) else '';
  if IsValidIdent(VName) then
    FDatasetName := ChainName(VName);
  if FDatasetName = '' then
    Exit;
  for VDoc in FChain do
  begin
    VDataset := VDoc.FindObject(FDatasetName, '');
    if VDataset < 0 then
      Continue;
    for VChild in Children(VDoc, VDataset) do
      if VDoc.TryProp(VChild, PROP_FIELD, VName) and (VName <> '') and not HasComponent(FFields, VDoc.Objects[VChild].Name) then
      begin
        VField := Default(TFrhField);
        VField.CompName := VDoc.Objects[VChild].Name;
        VField.Column := UpperCase(VName);
        FFields := FFields + [VField];
      end;
  end;
end;

function TEventGenPlanner.TableName: string;
var
  VProp: string;
begin
  Result := '';
  for VProp in TABLE_PROPS do
  begin
    Result := UpperCase(Trim(ChainText(FDatasetName, VProp))).Replace('"', '').Replace('[', '').Replace(']', '');
    if Result <> '' then
      Exit;
  end;
  { 1.64: an FDGP view has no design-time dataset; its DescribeKey names the table (TABLE=X|...), as write-grid reads it }
  if FPlan.Provider then
    for VProp in ChainText(FDoc.Objects[FView].Name, PROP_DESCRIBE_KEY).Split([DESCRIBE_SEPARATOR]) do
      if VProp.Trim.StartsWith(DESCRIBE_TABLE, True) then
        Exit(UpperCase(VProp.Trim.Substring(Length(DESCRIBE_TABLE)).Trim));
end;

{ Why no handler can be added; '' = the unit declares the form class. }
procedure TEventGenPlanner.CheckUnit;
begin
  if Length(FForm.UnitBytes) = 0 then
    FUnitProblem := WHY_NO_UNIT
  else
    try
      FUnit := TDfmUnitDocument.Create(FForm.UnitBytes, FForm.UnitFile);
      FUnit.Declarations(FFormClass);
    except  // not swallowed -- the message becomes the Blocked reason of every change of the plan
      on E: EDfmWriteError do
        FUnitProblem := E.Message;
    end;
end;

{ The first unit group of an event's signature the interface uses clause lacks; '' = none. }
function TEventGenPlanner.MissingUnit(const pUnits: string): string;
var
  VGroup: string;
begin
  Result := '';
  if FUnit = nil then
    Exit;
  for VGroup in pUnits.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    if not FUnit.UsesAny(VGroup.Split(['|'])) then
      Exit(VGroup.Replace('|', ' or '));
end;

function TEventGenPlanner.BodyCount(const pField, pEvent: string): Integer;
var
  VRow: TEventGenRow;
begin
  Result := 0;
  for VRow in FPlan.Request.Rows do
    if SameText(VRow.FieldName, pField) and SameText(VRow.Event, pEvent) then
      Inc(Result);
end;

function TEventGenPlanner.AddChange(const pColumn, pEvent, pHandler, pBlocked, pNote: string): Integer;
var
  VChange: TFrChange;
begin
  VChange := Default(TFrChange);
  VChange.Id := Length(FPlan.Changes) + 1;
  VChange.Op := fcoInsert;
  VChange.Target := FFileName + ' ' + pColumn;
  VChange.Prop := pEvent;
  VChange.NewValue := pHandler;
  VChange.Blocked := pBlocked;
  VChange.Checked := pBlocked = '';
  FPlan.Changes := FPlan.Changes + [VChange];
  FPlan.Notes := FPlan.Notes + [pNote];
  Result := VChange.Id;
end;

{ 1.64: the code of an FDGP column -- the macros in the provider dialect, the view and record expressions of
  the event's parameters (OnGetDataText has a record index only: the view data's record of that index, nil -> Null);
  the result is why it cannot be generated ('' = it can). }
function TEventGenPlanner.ProviderCode(const pRow: TEventGenRow; out pCode: string): string;
var
  VView, VRecord, VCall: string;
begin
  pCode := '';
  VView := FDGP_ITEM_VIEW;
  VRecord := FDGP_ITEM_RECORD;
  if SameText(pRow.Event, EVENT_DRAW_CELL) then
  begin
    VView := FDGP_DRAW_VIEW;
    VRecord := FDGP_DRAW_RECORD;
  end
  else if SameText(pRow.Event, EVENT_DATA_TEXT) then
    VRecord := FDGP_DATA_RECORD;
  if not ProviderMacroBody(pRow.Body, VView, VRecord, FPlan.Request.Fields, pCode, Result) then
    Exit;
  if FUnit <> nil then
    for VCall in VARIANT_CALLS do
      if pCode.Contains(VCall) and not FUnit.UsesAny([UNIT_VARIANTS[0], UNIT_VARIANTS[1]]) then
        Exit('the interface section of the unit does not use ' + UNIT_VARIANTS[0] + ' (' + pRow.Event + ' calls '
          + VCall.TrimRight(['(']) + ')');
  Result := '';
end;

{ The region content of a stored body, macros expanded; the result is why there is none ('' = there is). }
function TEventGenPlanner.Content(const pRow: TEventGenRow; out pContent: string): string;
var
  VCode: string;
  VDone: Boolean;
begin
  pContent := '';
  if FPlan.Provider then
  begin
    Result := ProviderCode(pRow, VCode);
    if Result <> '' then
      Exit;
    VDone := EventRegionContent(nil, VCode, pContent, Result);
  end
  else
    VDone := EventRegionContent(FFields, pRow.Body, pContent, Result);
  Result := if VDone then '' else if Result = '' then 'the ' + pRow.Event + ' code cannot be generated' else Result;
end;

{ 1.69: one stored body for a column whose event is assigned. The region COLUMN.EVENT in the handler is DL's: current = a
  remark, else an update; a handler without it is the user's own: a remark. }
procedure TEventGenPlanner.PlanAssigned(const pColumn, pHandler: string; const pRow: TEventGenRow);
var
  VStep: TEventGenStep;
  VState: TFrGridEventState;
  VBlocked, VNote: string;
begin
  VStep := Default(TEventGenStep);
  VStep.Column := pColumn;
  VStep.Event := pRow.Event;
  VStep.Handler := pHandler;
  VStep.Params := EventGenParams(pRow.Event);
  VStep.Update := True;
  VStep.Job := GridEventJob(FFormClass, pHandler, pColumn, pRow.Event, VStep.Params, FFields);
  VState := gesOwn;
  VNote := '';
  VBlocked := '';
  if (FUnitProblem = '') and (VStep.Params <> '') then
  begin
    VBlocked := if BodyCount(pRow.FieldName, pRow.Event) > 1 then Format(WHY_TWO_BODIES, [pRow.FieldName, pRow.Event])
      else Content(pRow, VStep.Job.Content);
    VState := GridEventState(FForm.UnitBytes, FForm.UnitFile, VStep.Job, VNote);
  end;
  if VState in [gesOwn, gesCurrent] then
  begin
    FPlan.Remarks := FPlan.Remarks + [pColumn + '.' + pRow.Event + ' is assigned to ' + pHandler + ' already: '
      + (if VState = gesOwn then 'not replaced' else 'its region is current')];
    Exit;
  end;
  if (VBlocked = '') and (VState = gesBlocked) then
    VBlocked := VNote;
  if VBlocked = '' then
    VBlocked := RowProblem(pRow);
  VStep.ChangeId := AddChange(pColumn, pRow.Event, pHandler, VBlocked,
    pRow.Source + (if VBlocked = '' then '; ' + VNote else ''));
  if VBlocked = '' then
    MarkUnchecked(UncheckedNames(pRow.Body, pRow.Names, VStep.Params, KnowsUnits));
  FPlan.Changes[High(FPlan.Changes)].Op := fcoUpdate;
  FPlan.Changes[High(FPlan.Changes)].OldValue := pHandler;
  if VBlocked = '' then
    FPlan.Steps := FPlan.Steps + [VStep];
end;

{ One stored body for one column: PlanAssigned when the event is assigned, else one insert. }
procedure TEventGenPlanner.PlanColumn(pColumn: Integer; const pRow: TEventGenRow);
var
  VStep: TEventGenStep;
  VName, VAssigned, VBlocked, VReason, VUnitName, VCode: string;
begin
  VName := FDoc.Objects[pColumn].Name;
  if FDoc.TryProp(pColumn, pRow.Event, VAssigned) then
  begin
    PlanAssigned(VName, Trim(VAssigned), pRow);
    Exit;
  end;
  VStep := Default(TEventGenStep);
  VStep.Column := VName;
  VStep.Event := pRow.Event;
  VStep.Handler := VName + ViewEventHandlerSuffix(pRow.Event); // 1.71: Properties.OnButtonClick -> colXPropertiesButtonClick
  VBlocked := FUnitProblem;
  if (VBlocked = '') and (SignatureIndex(pRow.Event) < 0) then
    VBlocked := 'no handler signature is known for ' + pRow.Event + ' (known: ' + KnownColumnEvents + ')';
  if (VBlocked = '') and (BodyCount(pRow.FieldName, pRow.Event) > 1) then
    VBlocked := Format(WHY_TWO_BODIES, [pRow.FieldName, pRow.Event]);
  { the ancestor's handler does not show in this DFM; a new one here would replace it at run time }
  if (VBlocked = '') and IsInherited(pColumn) then
    VBlocked := Format(WHY_INHERITED, [VName, pRow.Event]);
  if (VBlocked = '') and (MatchText(VStep.Handler, FTaken) or (FUnit.Mentions(VStep.Handler) > 0)) then
    VBlocked := ExtractFileName(FForm.UnitFile) + ': the unit already has ' + VStep.Handler;
  if VBlocked = '' then
  begin
    VUnitName := MissingUnit(FR_COLUMN_EVENTS[SignatureIndex(pRow.Event)].Units);
    if VUnitName <> '' then
      VBlocked := 'the interface section of the unit does not use ' + VUnitName + ' (' + pRow.Event + ')';
  end;
  if (VBlocked = '') and FPlan.Provider then
    VBlocked := ProviderCode(pRow, VCode)
  else
    VCode := pRow.Body;
  if (VBlocked = '') and not NewHandlerRegion(if FPlan.Provider then nil else FFields, VName, pRow.Event, VCode, CRLF,
    VStep.Body, VReason) then
    VBlocked := if VReason = '' then 'the ' + pRow.Event + ' code cannot be generated' else VReason;
  VStep.Params := EventGenParams(pRow.Event);
  if VBlocked = '' then
    VBlocked := RowProblem(pRow);
  VStep.ChangeId := AddChange(VName, pRow.Event, VStep.Handler, VBlocked, pRow.Source);
  if VBlocked = '' then
    MarkUnchecked(UncheckedNames(pRow.Body, pRow.Names, VStep.Params, KnowsUnits));
  if VBlocked <> '' then
    Exit;
  FTaken := FTaken + [VStep.Handler];
  FPlan.Steps := FPlan.Steps + [VStep];
end;

{ REV-FR 1.63 (REV-GAP E2): a view the descendant DFM restates (`inherited`) lists only the columns it changes; one
  remark per field with stored code and no column here, so the missing changes are explained, not silent. }
procedure TEventGenPlanner.RemarkAncestorColumns(const pSeen: TArray<string>);
var
  VRow: TEventGenRow;
  VDone: TArray<string>;
begin
  if not IsInherited(FView) then
    Exit;
  VDone := nil;
  for VRow in FPlan.Request.Rows do
    if not MatchText(VRow.FieldName, pSeen) and not MatchText(VRow.FieldName, VDone) then
    begin
      VDone := VDone + [VRow.FieldName];
      FPlan.Remarks := FPlan.Remarks + [FPlan.Request.View + ' is inherited: ' + VRow.FieldName
        + ' has stored column event code but no column in ' + FFileName + ' (it is declared in the ancestor form only) '
        + '-- generate in the ancestor''s DFM and unit'];
    end;
end;

{ ---- 1.69: the events of the view itself ---- }

procedure TEventGenPlanner.ReadDeclared;
var
  VUnit: TDfmrUnit;
  VObject: TDfmwObject;
  VComponents: TArray<string>;
begin
  if FDeclared <> nil then
    Exit;
  VComponents := nil;
  for VObject in FDoc.Objects do
    if VObject.Name <> '' then
      VComponents := VComponents + [VObject.Name];
  VUnit := TDfmrUnit.CreateFromText(BytesText(FForm.UnitBytes, 0, Length(FForm.UnitBytes)), FForm.UnitFile);
  try
    FDeclared := FormDeclaredNames(VUnit, FFormClass, VComponents);
  finally
    VUnit.Free;
  end;
end;

{ Names of its own form the code uses that this form and its unit lack, as the reason of a blocked change; '' = none. }
function TEventGenPlanner.MissingProblem(const pNames, pWhose: string): string;
var
  VName: string;
  VMissing: TArray<string>;
begin
  if pNames = '' then
    Exit('');
  ReadDeclared;
  VMissing := nil;
  for VName in pNames.Split([VIEW_EVENT_NAME_SEPARATOR], TStringSplitOptions.ExcludeEmpty) do
    if not MatchText(VName, FDeclared) then
      VMissing := VMissing + [VName];
  Result := if VMissing = nil then '' else FFormClass + ' and its unit have no ' + string.Join(', ', VMissing) + ': the code of ' + pWhose + ' uses it';
end;

{ Whether the names in the code of a column can be judged: the source unit or an index is there. What TCharHelper gives is known without. }
function TEventGenPlanner.KnowsUnits: Boolean;
begin
  Result := (FPlan.Request.FromUnit <> '') or Assigned(FPlan.Request.UnitsOf);
end;

{ Code of another form or view: the names neither form declares and nothing says that this unit knows them (TEventNameScope), and the
  members of a helper this unit does not use. }
function TEventGenPlanner.UncheckedNames(const pCode, pNames, pParams: string; pNamesToo: Boolean): string;
var
  VUse: TDfmrNameUse;
  VUses: TArray<TDfmrNameUse>;
  VOwn, VFree: TArray<string>;
begin
  ReadDeclared;
  VOwn := pNames.Split([VIEW_EVENT_NAME_SEPARATOR], TStringSplitOptions.ExcludeEmpty) + FDeclared;
  VFree := nil;
  EventNameUses(pCode, pParams, FFormClass, '', VUses); // the read of the source blocks code that does not parse
  for VUse in VUses do
    if not MatchText(VUse.Name, VOwn) and not MatchText(VUse.Name, VFree) then
      VFree := VFree + [VUse.Name];
  if FScope = nil then
    FScope := TEventNameScope.Create(BytesText(FForm.UnitBytes, 0, Length(FForm.UnitBytes)), FFormClass, FPlan.Request.FromUnit,
      FPlan.Request.FromClass, FPlan.Request.UnitsOf);
  if not pNamesToo then
    VFree := nil;
  Result := string.Join(', ', FScope.Unknown(VFree) + FScope.UnknownMembers(pCode));
end;

{ Why the code of a column cannot be used here: a name of its own form this one lacks; '' = nothing is known against it. }
function TEventGenPlanner.RowProblem(const pRow: TEventGenRow): string;
begin
  Result := MissingProblem(pRow.Names, pRow.FieldName + ' ' + pRow.Event);
end;

{ The last change uses names nobody can check: it is written only when a --select file names it. }
procedure TEventGenPlanner.MarkUnchecked(const pNames: string);
begin
  if pNames = '' then
    Exit;
  FPlan.Changes[High(FPlan.Changes)].Checked := False;
  FPlan.Notes[High(FPlan.Notes)] := FPlan.Notes[High(FPlan.Notes)] + '; ' + EVENT_NOTE_UNCHECKED + pNames;
end;

{ One stored event of the view: a remark when the view has the user's own handler or the region is current, an update of the
  region, or a new handler VIEW + event. }
procedure TEventGenPlanner.PlanViewEvent(const pEvent: TFrViewEvent);
var
  VStep: TEventGenStep;
  VType: TFrViewEventType;
  VState: TFrGridEventState;
  VAssigned, VBlocked, VNote, VWhy, VReason, VUnchecked: string;
begin
  VUnchecked := '';
  VStep := Default(TEventGenStep);
  VStep.Column := FDoc.Objects[FView].Name;
  VStep.Event := pEvent.Event;
  VStep.Update := FDoc.TryProp(FView, pEvent.Event, VAssigned);
  VStep.Handler := if VStep.Update then Trim(VAssigned) else VStep.Column + ViewEventHandlerSuffix(pEvent.Event);
  VBlocked := FUnitProblem;
  if not FindViewEventType(pEvent.Event, VType) and (VBlocked = '') then
    VBlocked := 'no handler signature is known for the view event ' + pEvent.Event;
  VStep.Params := VType.Params;
  VStep.Job := GridEventJob(FFormClass, VStep.Handler, VStep.Column, pEvent.Event, VStep.Params, FFields);
  if VBlocked = '' then
  begin
    if not EventRegionContent(nil, pEvent.Code, VStep.Job.Content, VBlocked) and (VBlocked = '') then
      VBlocked := 'the ' + pEvent.Event + ' code cannot be generated';
    if VBlocked = '' then
      VBlocked := MissingProblem(pEvent.Names, pEvent.FormName + '.' + pEvent.ViewName);
  end;
  VNote := Format(SOURCE_VIEW_EVENT, [pEvent.FormName, pEvent.ViewName]);
  if VStep.Update then
  begin
    VState := if FUnitProblem <> '' then gesOwn else GridEventState(FForm.UnitBytes, FForm.UnitFile, VStep.Job, VWhy);
    if VState in [gesOwn, gesCurrent] then
    begin
      FPlan.Remarks := FPlan.Remarks + [VStep.Column + '.' + pEvent.Event + ' is assigned to ' + VStep.Handler + ' already: '
        + (if VState = gesOwn then 'not replaced' else 'its region is current')];
      Exit;
    end;
    if VBlocked = '' then
      if VState = gesBlocked then
        VBlocked := VWhy
      else
        VNote := VNote + '; ' + VWhy;
  end
  else if VBlocked = '' then
  begin
    VWhy := MissingUnit(VType.Units);
    { an event the ancestor form assigns does not show in this DFM: a handler here would replace it at run time }
    if IsInherited(FView) then
      VBlocked := Format(WHY_INHERITED, [VStep.Column, pEvent.Event])
    else if MatchText(VStep.Handler, FTaken) or (FUnit.Mentions(VStep.Handler) > 0) then
      VBlocked := ExtractFileName(FForm.UnitFile) + ': the unit already has ' + VStep.Handler
    else if VWhy <> '' then
      VBlocked := 'the interface section of the unit does not use ' + VWhy + ' (' + pEvent.Event + ')'
    else if not NewHandlerRegion(nil, VStep.Column, pEvent.Event, pEvent.Code, CRLF, VStep.Body, VReason) then
      VBlocked := VReason;
  end;
  if (VBlocked = '') and not (SameText(pEvent.FormName, FPlan.FormName) and SameText(pEvent.ViewName, VStep.Column)) then
    VUnchecked := UncheckedNames(pEvent.Code, pEvent.Names, VStep.Params, True);
  VStep.ChangeId := AddChange(VStep.Column, pEvent.Event, VStep.Handler, VBlocked, VNote);
  MarkUnchecked(VUnchecked);
  if VStep.Update then
  begin
    FPlan.Changes[High(FPlan.Changes)].Op := fcoUpdate;
    FPlan.Changes[High(FPlan.Changes)].OldValue := VStep.Handler;
  end;
  if VBlocked <> '' then
    Exit;
  FTaken := FTaken + [VStep.Handler];
  FPlan.Steps := FPlan.Steps + [VStep];
end;

procedure TEventGenPlanner.Seal;
var
  VText: string;
  VBytes: TBytes;
begin
  VText := THashSHA2.GetHashString(BytesText(FForm.DfmBytes, 0, Length(FForm.DfmBytes))) + #10
    + THashSHA2.GetHashString(BytesText(FForm.UnitBytes, 0, Length(FForm.UnitBytes))) + #10
    + FPlan.Request.View + #10 + FPlan.Request.TableName + #10;
  for VBytes in FForm.AncestorDfms do
    VText := VText + THashSHA2.GetHashString(BytesText(VBytes, 0, Length(VBytes))) + #10;
  FPlan.PlanId := '';
  FPlan.PlanId := THashSHA2.GetHashString(VText + RenderEventGenJson(FPlan)).Substring(0, PLAN_ID_LENGTH);
end;

function TEventGenPlanner.Plan(const pRequest: TEventGenRequest): TEventGenPlan;
var
  VColumn: Integer;
  VField: string;
  VRow: TEventGenRow;
  VEvent: TFrViewEvent;
  VDone, VSeen: TArray<string>;
begin
  FPlan.Form := FForm;
  FPlan.Request := pRequest;
  OpenView(pRequest.View);
  CheckUnit;
  VSeen := nil;
  for VColumn in Children(FDoc, FView) do
  begin
    VField := FieldOf(VColumn);
    if VField = '' then
      Continue;
    VSeen := VSeen + [VField];
    VDone := nil;
    for VRow in pRequest.Rows do
      if SameText(VRow.FieldName, VField) and not MatchText(VRow.Event, VDone) then
      begin
        VDone := VDone + [VRow.Event];
        PlanColumn(VColumn, VRow);
      end;
  end;
  RemarkAncestorColumns(VSeen);
  for VEvent in pRequest.ViewEvents do
    PlanViewEvent(VEvent);
  if (Length(pRequest.ViewEvents) = 0) and (Length(pRequest.OtherViews) > 0) then
    FPlan.Remarks := FPlan.Remarks + ['the repository holds view events of ' + string.Join(', ', pRequest.OtherViews)
      + ' for this table, none of ' + FPlan.FormName + '.' + pRequest.View + ': --from FORM.VIEW takes them'];
  if (Length(pRequest.Rows) = 0) and (pRequest.TableName <> '') then
    FPlan.Remarks := FPlan.Remarks + ['the repository holds no ' + FPlan.Layout + ' column event code for table '
      + pRequest.TableName]
  else if (Length(pRequest.Rows) > 0) and (Length(FPlan.Changes) = 0) then
    FPlan.Remarks := FPlan.Remarks + ['no column of ' + pRequest.View + ' lacks a handler the repository holds code for'];
  Seal;
  Result := FPlan;
end;

{ ---- the public functions ---- }

function EventGenTableOf(const pForm: TGridCopyForm; const pView: string; out pFormName, pLayout: string): string;
var
  VPlanner: TEventGenPlanner;
begin
  VPlanner := TEventGenPlanner.Create(pForm);
  try
    VPlanner.OpenView(pView);
    pFormName := VPlanner.FormName;
    pLayout := VPlanner.Layout;
    Result := VPlanner.TableName;
  finally
    VPlanner.Free;
  end;
end;

procedure AddRow(var pRows: TArray<TEventGenRow>; const pField, pEvent, pBody, pSource: string);
var
  VRow: TEventGenRow;
begin
  if Trim(pBody) = '' then
    Exit;
  VRow.FieldName := Trim(pField);
  VRow.Event := Trim(pEvent);
  VRow.Body := pBody;
  VRow.Source := pSource;
  pRows := pRows + [VRow];
end;

function LoadEventGenRows(pConn: TFDConnection; const pTableName, pLayout: string): TArray<TEventGenRow>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  if RepoSchemaVersion(pConn) < EVENTS_SCHEMA then
    raise EEventGenError.CreateFmt('the repository is at schema %d; column event code needs schema %d or later: '
      + 'run repo migrate --apply', [RepoSchemaVersion(pConn), EVENTS_SCHEMA]);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    if SameText(pLayout, EVENTGEN_LAYOUT_TABLE) then
    begin
      OpenWide(VQuery, SQL_FIELD_BODIES, [pTableName]);
      while not VQuery.Eof do
      begin
        AddRow(Result, VQuery.Fields[COL_FIELD].AsString, EVENT_DISPLAY_TEXT, VQuery.Fields[COL_TEXT].AsString,
          SOURCE_DISPLAY_TEXT);
        AddRow(Result, VQuery.Fields[COL_FIELD].AsString, EVENT_DRAW_CELL, VQuery.Fields[COL_DRAW].AsString,
          SOURCE_DRAW_CELL);
        VQuery.Next;
      end;
      VQuery.Close;
    end;
    OpenWide(VQuery, SQL_LAYOUT_BODIES, [pTableName, pLayout]);
    while not VQuery.Eof do
    begin
      AddRow(Result, VQuery.Fields[COL_FIELD].AsString, VQuery.Fields[COL_EVENT].AsString,
        VQuery.Fields[COL_CODE].AsString, SOURCE_LAYOUT + VQuery.Fields[COL_LAYOUT].AsString);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function LoadEventGenFields(pConn: TFDConnection; const pTableName: string): TArray<string>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    OpenWide(VQuery, SQL_FIELD_NAMES, [pTableName]);
    while not VQuery.Eof do
    begin
      Result := Result + [Trim(VQuery.Fields[COL_FIELD].AsString)];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ The class the text and JSON name: TFDGPGridTableView for an FDGridProvider view (1.64), else the model's name. }
function PlanViewClassName(const pPlan: TEventGenPlan): string;
begin
  Result := if pPlan.Provider then FDGP_VIEW_CLASS else FrViewClassName(pPlan.ViewClass);
end;

function PlanEventGen(const pForm: TGridCopyForm; const pRequest: TEventGenRequest): TEventGenPlan;
var
  VPlanner: TEventGenPlanner;
begin
  VPlanner := TEventGenPlanner.Create(pForm);
  try
    Result := VPlanner.Plan(pRequest);
  finally
    VPlanner.Free;
  end;
end;

function EventGenDefaultIds(const pPlan: TEventGenPlan): TArray<Integer>;
var
  VChange: TFrChange;
begin
  Result := nil;
  for VChange in pPlan.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange.Id];
end;

function SelectEventGen(const pPlan: TEventGenPlan; const pLines: TArray<string>): TArray<Integer>;
var
  VSet: TFrChangeSet;
  VLine: string;
  VChange: TFrChange;
  VWords: TArray<string>;
begin
  Result := nil;
  for VLine in pLines do
  begin
    VWords := Trim(VLine).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
    if (Length(VWords) = PLAN_LINE_WORDS) and (VWords[0] = '#') and SameText(VWords[1], 'plan') and not SameText(VWords[2], pPlan.PlanId) then
      raise EEventGenError.Create('the selection is of plan ' + VWords[2] + ', this is plan ' + pPlan.PlanId
        + ': make the selection from a new dry run');
  end;
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  for VChange in SelectChanges(VSet, pLines) do
    Result := Result + [VChange.Id];
end;

function ApplyEventGen(const pPlan: TEventGenPlan; const pIds: TArray<Integer>): TArray<TDfmwOutput>;
var
  VDoc: TDfmDocument;
  VUnit: TDfmUnitDocument;
  VStep: TEventGenStep;
  VOutput, VUnitOutput: TDfmwOutput;
  VId: Integer;
  VFormClass: string;
  VNew: TArray<TEventGenStep>;
  VJobs: TArray<TFrhJob>;
begin
  Result := nil;
  VNew := nil;
  VJobs := nil;
  for VId in pIds do
  begin
    if (VId < 1) or (VId > Length(pPlan.Changes)) then
      raise EEventGenError.CreateFmt('the plan has no change %d', [VId]);
    if pPlan.Changes[VId - 1].Blocked <> '' then
      raise EEventGenError.CreateFmt('change %d is blocked: %s', [VId, pPlan.Changes[VId - 1].Blocked]);
  end;
  if Length(pIds) = 0 then
    Exit;
  VOutput.FileName := pPlan.Form.DfmFile;
  VOutput.OldBytes := pPlan.Form.DfmBytes;
  VUnitOutput.FileName := pPlan.Form.UnitFile;
  VUnitOutput.OldBytes := pPlan.Form.UnitBytes;
  for VStep in pPlan.Steps do
    if IndexOfId(pIds, VStep.ChangeId) >= 0 then
      if VStep.Update then
        VJobs := VJobs + [VStep.Job]
      else
        VNew := VNew + [VStep];
  { the regions first, on the bytes the plan was made from; then the new methods }
  VUnitOutput.NewBytes := ApplyGridEventJobs(pPlan.Form.UnitBytes, pPlan.Form.UnitFile, VJobs);
  if Length(VNew) = 0 then
  begin
    Result := [VUnitOutput];
    Exit;
  end;
  VDoc := TDfmDocument.Create(pPlan.Form.DfmBytes, pPlan.Form.DfmFile);
  try
    VUnit := TDfmUnitDocument.Create(VUnitOutput.NewBytes, pPlan.Form.UnitFile);
    try
      VFormClass := VDoc.Objects[0].ObjClass;
      for VStep in VNew do
      begin
        VDoc.SetProp(VDoc.FindObject(VStep.Column, ''), VStep.Event, VStep.Handler, nil);
        VUnit.AddMethod(VFormClass, VStep.Handler, VStep.Params, VStep.Body);
      end;
      VOutput.NewBytes := VDoc.Output;
      VUnitOutput.NewBytes := VUnit.Output;
    finally
      VUnit.Free;
    end;
  finally
    VDoc.Free;
  end;
  DfmTextToBinary(VOutput.NewBytes);
  Result := [VOutput, VUnitOutput];
end;

function BlockedCount(const pPlan: TEventGenPlan): Integer;
var
  VChange: TFrChange;
begin
  Result := 0;
  for VChange in pPlan.Changes do
    if VChange.Blocked <> '' then
      Inc(Result);
end;

function RenderEventGenText(const pPlan: TEventGenPlan): TArray<string>;
var
  VI, VLine: Integer;
  VSet: TFrChangeSet;
  VLines: TArray<string>;
  VRemark: string;
begin
  Result := ['# plan ' + pPlan.PlanId,
    Format('gen-events %s -> %s (%s, layout %s) in %s: %d changes, %d blocked', [pPlan.Request.TableName,
      pPlan.Request.View, PlanViewClassName(pPlan), pPlan.Layout, ExtractFileName(pPlan.Form.DfmFile),
      Length(pPlan.Changes), BlockedCount(pPlan)])];
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := pPlan.Changes;
  VLines := RenderChangeSetText(VSet);
  Result := Result + [VLines[0]];
  for VI := 0 to High(pPlan.Changes) do
  begin
    VSet.Changes := [pPlan.Changes[VI]];
    VLines := RenderChangeSetText(VSet);
    for VLine := 1 to High(VLines) do
      Result := Result + [VLines[VLine]];
    Result := Result + ['  NOTE: ' + pPlan.Notes[VI]];
  end;
  for VRemark in pPlan.Remarks do
    Result := Result + ['NOTE: ' + VRemark];
end;

function StringsJson(const pItems: TArray<string>): TJSONArray;
var
  VText: string;
begin
  Result := TJSONArray.Create;
  for VText in pItems do
    Result.Add(VText);
end;

function RenderEventGenJson(const pPlan: TEventGenPlan): string;
var
  VRoot: TJSONObject;
  VList: TJSONArray;
  VSet: TFrChangeSet;
  VStep: TEventGenStep;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', 'gen-events');
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('form', pPlan.FormName);
    VRoot.AddPair('dfm', pPlan.Form.DfmFile);
    VRoot.AddPair('unit', pPlan.Form.UnitFile);
    VRoot.AddPair('view', pPlan.Request.View);
    VRoot.AddPair('class', PlanViewClassName(pPlan));
    VRoot.AddPair('layout', pPlan.Layout);
    VRoot.AddPair('table', pPlan.Request.TableName);
    VList := TJSONArray.Create;
    VRoot.AddPair('handlers', VList);
    for VStep in pPlan.Steps do
      VList.AddElement(TJSONObject.Create.AddPair('id', TJSONNumber.Create(VStep.ChangeId)).AddPair('column', VStep.Column)
        .AddPair('event', VStep.Event).AddPair('handler', VStep.Handler).AddPair('op', if VStep.Update then 'update' else 'insert'));
    VSet.Direction := fdRepoToDfm;
    VSet.Changes := pPlan.Changes;
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(VSet)) as TJSONObject);
    VRoot.AddPair('notes', StringsJson(pPlan.Notes));
    VRoot.AddPair('remarks', StringsJson(pPlan.Remarks));
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

end.
