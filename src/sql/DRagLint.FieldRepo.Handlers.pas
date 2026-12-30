unit DRagLint.FieldRepo.Handlers;

{ drag-lint 1.54 -- lane TT-HANDLERS: code generated from the repository into DLFR regions (design
  2026-11-22-field-repository-v2-design.md section 9).

  Handlers: the bodies of a dataset's calculated fields go into the OnCalcFields handler the DFM names, the stored code
  of a field event (OnGetText, OnSetText, OnValidate, OnChange) into the handler of that event. A macro names the field
  COMPONENT of the dataset; the body carries the member (QTY macro + .AsFloat, ID macro + .IsNull). A new region goes to
  the END of the handler, a calculation before the first hand-written statement that reads one of its fields and behind
  those that set a field it reads (2.13.1, DRagLint.FieldRepo.CalcPlace); an existing one is replaced where it stands,
  a calculation in a wrong place is moved. Hand code survives. A handler is never created and an event never assigned:
  both are reported. Code the handler already holds by hand, statement for statement, is not generated again.

  MAXLEN: the declared lengths of a table's string columns go into region 2a of its interface unit, behind section 2.

  Every edit is checked on the resulting text (same methods, handler still parses, region intact, a second run changes
  nothing); an edit that fails the check is refused and the text stays as it was. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.CalcPlace,
  DRagLint.FieldRepo.DfmRead;

type
  /// <summary>A persistent field of the dataset a handler belongs to.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.HandlerFields (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.FindDataset (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.FindDataset (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.Handlers.FieldsOf (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.NamedFieldsOf (DRagLint.FieldRepo.Handlers.pas) (+29 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.GridEventRegion, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.Handlers, DRagLint.FieldRepo.OrmCalc</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhField = record
    /// <summary>Repository FIELD_NAME; '' = not a field of the dataset's table.</summary>
    Column: string;
    /// <summary>Component name.</summary>
    CompName: string;
    /// <summary>True for calc and internal-calc fields.</summary>
    IsCalc: Boolean;
    /// <summary>CALC_BODY to generate; '' = nothing.</summary>
    Body: string;
  end;

  /// <summary>One stored body, wherever the repository keeps it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Handlers.AddBody (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Handlers.AddRowBodies (DRagLint.FieldRepo.Handlers.pas) ?, DRagLint.FieldRepo.Handlers.BodyOf (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.RepositoryBodies (DRagLint.FieldRepo.Handlers.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhBody = record
    /// <summary>Field name.</summary>
    Field: string;
    /// <summary>OnCalcFields, OnGetText, OnSetText, OnValidate or OnChange.</summary>
    Event: string;
    /// <summary>Pascal statements with field macros.</summary>
    Body: string;
  end;

  /// <summary>One region to bring up to date in one method.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.EventGen.pas) ?, DRagLint.FieldRepo.GridEventRegion.GridEventJob (DRagLint.FieldRepo.GridEventRegion.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanCalc (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanDatasetEvent (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanEvent (DRagLint.FieldRepo.Handlers.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.GridEventRegion, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhJob = record
    /// <summary>Region id, e.g. tblOrders.OnCalcFields.</summary>
    RegionId: string;
    /// <summary>Qualified method, e.g. TfrmOrders.tblOrdersCalcFields.</summary>
    Method: string;
    /// <summary>Parameter names the stored code uses, in order.</summary>
    StdParams: TArray<string>;
    /// <summary>Lines of the region without the handler's indentation, CRLF; '' = the region has nothing to hold.</summary>
    Content: string;
    /// <summary>Components the content assigns: hand code that assigns one too is noted.</summary>
    Assigns: TArray<string>;
    /// <summary>Field components of the dataset: a local name of the handler must not hide one the content uses.</summary>
    Components: TArray<string>;
    /// <summary>True for the volatile OnCalcFields region of repo gen-calc (1.61) and the volatile grid event regions
    /// (1.69): no hash, rewritten on every run, a hashed region of the same id is converted; False for every hashed region
    /// of repo gen-handlers.</summary>
    Volatile: Boolean;
    /// <summary>2.13.1: the calculated fields of the content one by one, for the place of the region among hand code; no Blocks
    /// = a new region goes to the end of the handler and an existing one stays where it is.</summary>
    Place: TFrPlaceJob;
  end;

  /// <summary>What happens to one region.</summary>
  /// <remarks>
  /// fhsSkipped = the form or the repository does not ask for it; fhsRefused = it is wanted and not written.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoHandlers.pas) ?, declaration (DRagLint.FieldRepo.CalcGen.pas) ?, DRagLint.CLI.RepoHandlers.CountState (DRagLint.CLI.RepoHandlers.pas) ?, DRagLint.CLI.RepoHandlers.PrintText (DRagLint.CLI.RepoHandlers.pas), DRagLint.FieldRepo.CalcGen.CountState (DRagLint.FieldRepo.CalcGen.pas) ? (+2 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhState = (fhsUnchanged, fhsInserted, fhsUpdated, fhsSkipped, fhsRefused);

  /// <summary>One region of a plan.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoHandlers.PlanRenumber (DRagLint.CLI.RepoHandlers.pas), DRagLint.CLI.RepoHandlers.RefusedPlan (DRagLint.CLI.RepoHandlers.pas), DRagLint.FieldRepo.Handlers.ApplyHandlerJob (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ApplyMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.Report (DRagLint.FieldRepo.Handlers.pas) (+19 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoHandlers, DRagLint.FieldRepo.CalcGen, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.GridEventRegion, DRagLint.FieldRepo.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhItem = record
    /// <summary>Region id.</summary>
    RegionId: string;
    /// <summary>Method or table the region belongs to.</summary>
    Target: string;
    /// <summary>What happens to it.</summary>
    State: TFrhState;
    /// <summary>Why, for skipped and refused.</summary>
    Reason: string;
    /// <summary>Facts to look at.</summary>
    Notes: TArray<string>;
  end;

  /// <summary>Declared length of a string column.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.ApplyMaxLen (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.MaxLenContent (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.PlanMaxLen (DRagLint.FieldRepo.Handlers.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhLength = record
    /// <summary>Column name.</summary>
    Column: string;
    /// <summary>Characters.</summary>
    Length: Integer;
  end;

  /// <summary>The planned change of one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoHandlers.pas) ?, DRagLint.CLI.RepoHandlers.PlanRenumber (DRagLint.CLI.RepoHandlers.pas), DRagLint.CLI.RepoHandlers.PlanUnits (DRagLint.CLI.RepoHandlers.pas), DRagLint.CLI.RepoHandlers.RefusedPlan (DRagLint.CLI.RepoHandlers.pas), DRagLint.FieldRepo.Handlers.PlanMaxLen (DRagLint.FieldRepo.Handlers.pas) (+13 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoHandlers, DRagLint.FieldRepo.CalcGen, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrhPlan = record
    /// <summary>Full path of the unit.</summary>
    FileName: string;
    /// <summary>Text as read; '' when the unit could not be read.</summary>
    OldText: string;
    /// <summary>Text to write; equal to OldText when nothing changes.</summary>
    NewText: string;
    /// <summary>One entry per region.</summary>
    Items: TArray<TFrhItem>;
  end;

  /// <summary>True when an event of a table's field belongs in the form.</summary>
  /// <remarks>Arguments: table, field, event (OnCalcFields for a calculation body).</remarks>
  TFrhEventWanted = reference to function(const pTable, pField, pEvent: string): Boolean;

  /// <summary>Limits of a PlanHandlersWith run (2.9, repo sync-events).</summary>
  TFrhOptions = record
    /// <summary>The unit's text to plan over; '' = read the unit.</summary>
    UnitText: string;
    /// <summary>Which stored events count; nil = all. A region of an event that does not count is reported as skipped.</summary>
    Wanted: TFrhEventWanted;
    /// <summary>True: a handler with code and without the region is refused, nothing is added to it.</summary>
    KeepHandCode: Boolean;
    /// <summary>Region ids to write; nil = all.</summary>
    Regions: TArray<string>;
    /// <summary>Dataset component -> owner of the dataset events it runs (DL_DATASET_EVENTS.OWNER_NAME), '' = none; nil = every
    /// dataset runs its own (its table, or its dataset home).</summary>
    DatasetOwner: TFunc<string, string>;
  end;

/// <summary>The fields of a dataset for the events of a dataset without one table: a macro names the field of the dataset, not a
/// column of a table (DRagLint.FieldRepo.DatasetEvents).</summary>
/// <param name="pDataset">The dataset of the form that gets the code.</param>
/// <returns>One entry per persistent field; Column is its FieldName in upper case.</returns>
function NamedFieldsOf(const pDataset: TDfmrDataset): TArray<TFrhField>;

const
  /// <summary>Region id of the MAXLEN constants.</summary>
  FRH_MAXLEN_ID = '2a';
  /// <summary>The end of a note: the handler has the stored code without a region.</summary>
  SAME_BY_HAND = ': the handler holds the same code by hand, not generated';

/// <summary>Text of an OnCalcFields region: one block per field with a body, after the fields it reads.</summary>
/// <param name="pFields">Every persistent field of the dataset, in DFM order.</param>
/// <param name="pContent">Receives the lines (CRLF); '' when no field has a body.</param>
/// <param name="pReason">Receives why nothing can be generated.</param>
/// <returns>False for a dependency cycle, a field the dataset does not have or has twice, a body that is not ASCII,
/// holds a directive, leaves a comment or string open, or calls Exit while the block of another field follows.</returns>
/// <remarks>
/// A field that reads itself is no cycle. A macro in a string or a comment is text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanCalcEvent (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.Handlers.TFormPlan.RunCalc (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.Handlers.BlockText, DRagLint.FieldRepo.Handlers.ExpandBody, DRagLint.FieldRepo.Handlers.Rx, DRagLint.FieldRepo.Handlers.TCalcOrder.Create, DRagLint.FieldRepo.Handlers.TCalcOrder.Order, DRagLint.FieldRepo.HandlersRegions.ScanPascal, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pContent (out), pReason (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.BlockText"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.ExpandBody"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.Rx"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TCalcOrder.Create"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TCalcOrder.Order"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcRegionContent(const pFields: TArray<TFrhField>; out pContent, pReason: string): Boolean;

/// <summary>The calculated fields in the order they have to be calculated.</summary>
/// <param name="pFields">The fields; those with a Body are ordered. The macros of every Body can be read.</param>
/// <param name="pCycle">Receives a cycle, `A -> B -> A`; '' when there is none.</param>
/// <returns>The fields with a body, each after the ones it reads; without meaning when there is a cycle.</returns>
/// <remarks>A field that reads itself is no cycle, as in CalcRegionContent.</remarks>
function CalcFieldOrder(const pFields: TArray<TFrhField>; out pCycle: string): TArray<TFrhField>;

/// <summary>Text of a field-event region.</summary>
/// <param name="pFields">Persistent fields of the dataset.</param>
/// <param name="pBody">Stored code with field macros.</param>
/// <param name="pContent">Receives the lines (CRLF).</param>
/// <param name="pReason">Receives why nothing can be generated.</param>
/// <returns>False as CalcRegionContent.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.EventGen.TEventGenPlanner.Content (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanViewEvent (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEntryUpdates (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.Handlers.NewHandlerRegion (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanDatasetEvent (DRagLint.FieldRepo.Handlers.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.Handlers.BlockText, DRagLint.FieldRepo.Handlers.ExpandBody</para>
/// <para>Returns: ExpandBody(pFields, pBody, VCode, pReason)</para>
/// <para>Mutates: pContent (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.BlockText"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.ExpandBody"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EventRegionContent(const pFields: TArray<TFrhField>; const pBody: string; out pContent, pReason: string): Boolean;

/// <summary>Why the stored code of one whole OnCalcFields handler must not be written.</summary>
/// <param name="pFields">The persistent fields a macro can name.</param>
/// <param name="pDataset">The dataset component.</param>
/// <param name="pEvent">The event; only OnCalcFields is looked at.</param>
/// <param name="pBody">The stored code.</param>
/// <returns>'' or `calc cycle A -> B -> A`, or why a macro has no field.</returns>
function WholeCalcProblem(const pFields: TArray<TFrhField>; const pDataset, pEvent, pBody: string): string;

/// <summary>The DLFR region of a field-event handler that does not exist yet, as `repo handlers` would write it into an
/// empty method at column 0.</summary>
/// <param name="pFields">Persistent fields of the dataset (fields that will be added included).</param>
/// <param name="pComponent">Component name of the field; the region id is `pComponent.pEvent`.</param>
/// <param name="pEvent">Event name. A TField event (OnGetText, OnSetText, OnValidate, OnChange) gets a hashed region, any
/// other (a grid event) a volatile one (1.69, owner ruling 2026-12-15).</param>
/// <param name="pBody">Stored code with field macros.</param>
/// <param name="pEol">Line end of the unit.</param>
/// <param name="pText">Receives the region lines, each ending in pEol, indented one level.</param>
/// <param name="pReason">Receives why nothing can be generated (a macro the dataset cannot resolve).</param>
/// <returns>False as EventRegionContent.</returns>
/// <remarks>
/// Used by repo write-dfm (Q1 A, 1.55): a later `repo handlers` run finds the region current.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanColumnEvents (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanDatasetEvent (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanEvents (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanColumn (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.PlanViewEvent (DRagLint.FieldRepo.EventGen.pas) (+2 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DatasetEvents.DatasetEventParams, DRagLint.FieldRepo.Handlers.EventRegionContent, DRagLint.FieldRepo.Handlers.IndentLines, DRagLint.FieldRepo.HandlersRegions.RenderDlfrRegion, DRagLint.FieldRepo.HandlersRegions.RenderVolatileRegion, System.StrUtils.MatchText</para>
/// <para>Returns: EventRegionContent(pFields, pBody, VContent, pReason)</para>
/// <para>Mutates: pText (out)</para>
/// <seealso cref="DRagLint.FieldRepo.DatasetEvents.DatasetEventParams"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.EventRegionContent"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.IndentLines"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.RenderDlfrRegion"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.RenderVolatileRegion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NewHandlerRegion(const pFields: TArray<TFrhField>; const pComponent, pEvent, pBody, pEol: string;
  out pText, pReason: string): Boolean;

/// <summary>The hashed DLFR region of an OnCalcFields handler that does not exist yet, as `repo gen-handlers` would write it
/// into an empty method at column 0.</summary>
/// <param name="pDataset">The dataset component.</param>
/// <param name="pContent">Text of CalcRegionContent.</param>
/// <param name="pEol">Line end to use.</param>
/// <returns>The region with both markers.</returns>
function NewCalcRegion(const pDataset, pContent, pEol: string): string;

/// <summary>Tests whether a handler holds the DLFR region of a job, hashed or volatile (1.69).</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pFile">Unit path (what the preprocessor sees).</param>
/// <param name="pJob">Names the handler (Method) and the region (RegionId); the other fields are not read.</param>
/// <returns>True when a start marker of that region stands between the begin and the end of the method, also when the region
/// cannot be used (ApplyHandlerJob then gives the reason). False = the handler is the user's own: no such method in the
/// unit, no marker, or the region is in another method.</returns>
function HandlerHasRegion(const pText, pFile: string; const pJob: TFrhJob): Boolean;

/// <summary>The grid events of an EXISTING grid column the repository holds code for and the column has no handler for
/// (GC-H, 1.56): what `repo write-dfm` offers as UNCHECKED changes, never applied by default.</summary>
/// <param name="pRowEvents">The stored event bodies of the field, in FR_EVENT_COLUMNS order (TRepoField.Events); a short
/// array is read as empty past its end.</param>
/// <param name="pAssigned">Names of the events the column already has a handler for (case-insensitive).</param>
/// <returns>The names of the grid events (OnGetDisplayText, OnCustomDrawCell) whose stored body is not blank and that are
/// not in pAssigned, in FR_EVENT_COLUMNS order. The TField events are never listed.</returns>
/// <remarks>
/// Pure: no I/O. The caller adds one unchecked insert per name; an assigned handler is never replaced.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanExistingColumnEvents (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: System.Math.Min/2, System.StrUtils.MatchText, System.SysUtils.Trim</para>
/// <seealso cref="System.Math.Min"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MissingGridEvents(const pRowEvents, pAssigned: TArray<string>): TArray<string>;

/// <summary>The parameter names stored code of a field event uses.</summary>
/// <param name="pEvent">Event name.</param>
/// <returns>Comma-separated, in the order of the event type; '' for another event.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.TFormPlan.PlanEvent (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: System.StrUtils.IndexText</para>
/// <para>Returns: if VIndex &lt; 0 then ''</para>
/// <seealso cref="System.StrUtils.IndexText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FieldEventParams(const pEvent: string): string;

/// <summary>Tests whether a handler runs some code by hand.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pFile">Unit path.</param>
/// <param name="pJob">Names the handler and the region (the region itself is not hand code).</param>
/// <param name="pCode">Statements without macros.</param>
/// <returns>True when consecutive top-level statements of the handler are that code, in a block of its own or not, blanks
/// between words and comments aside.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.SplitHandCode (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanDatasetEvent (DRagLint.FieldRepo.Handlers.pas), DRagLint.FieldRepo.Handlers.TFormPlan.PlanEvent (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Copy, DRagLint.FieldRepo.Handlers.BlockHolds, DRagLint.FieldRepo.Handlers.BlockText, DRagLint.FieldRepo.Handlers.CanonicalCode, DRagLint.FieldRepo.Handlers.WithMethodBlock, DRagLint.FieldRepo.HandlersRegions.DlfrRegionUsable, DRagLint.FieldRepo.HandlersRegions.FindDlfrRegion, DRagLint.FieldRepo.HandlersRegions.ScanPascal, DRagLint.FieldRepo.HandlersRegions.TPasDirective.Finish, System.SysUtils.Trim</para>
/// <para>Returns: False; VHolds</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.BlockHolds"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.BlockText"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.CanonicalCode"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.WithMethodBlock"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.DlfrRegionUsable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HandlerHoldsCode(const pText, pFile: string; const pJob: TFrhJob; const pCode: string): Boolean;

/// <summary>Brings one region of one handler up to date.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pFile">Unit path (what the preprocessor sees).</param>
/// <param name="pJob">What to write.</param>
/// <param name="pItem">Receives the outcome.</param>
/// <returns>The new text; pText itself unless the state is fhsInserted or fhsUpdated.</returns>
/// <remarks>
/// Refused: a hand-edited region, a region outside its handler, a missing or repeated or conditional handler,
/// content that does not parse inside it, a component hidden by a local name, a unit that is not ASCII. A new region is
/// also refused beside a top-level block that looks like one without its markers.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridEventRegion.ApplyGridEventJobs (DRagLint.FieldRepo.GridEventRegion.pas), DRagLint.FieldRepo.GridEventRegion.GridEventState (DRagLint.FieldRepo.GridEventRegion.pas), DRagLint.FieldRepo.Handlers.TFormPlan.Run (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Handlers.EditHandler, DRagLint.FieldRepo.Handlers.FillNotes, DRagLint.FieldRepo.Handlers.IsCalcRegion, DRagLint.FieldRepo.Handlers.VolatileNote, DRagLint.FieldRepo.HandlersRegions.DlfrRegionUsable, DRagLint.FieldRepo.HandlersRegions.FindDlfrRegion, DRagLint.FieldRepo.HandlersRegions.IsAsciiText, System.SysUtils.Format/2</para>
/// <para>Returns: pText; VNew</para>
/// <para>Complexity: 21 (cyclomatic, outer body), 55 lines (full implementation)</para>
/// <para>Mutates: pItem (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.EditHandler"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.FillNotes"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.IsCalcRegion"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.VolatileNote"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.DlfrRegionUsable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyHandlerJob(const pText, pFile: string; const pJob: TFrhJob; out pItem: TFrhItem): string;

/// <summary>Brings the MAXLEN region of an interface unit up to date.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pTable">Table name.</param>
/// <param name="pColumns">Its string columns, in the order to write.</param>
/// <param name="pItem">Receives the outcome; a constant the unit declares by hand is left out and noted when it differs or
/// stands inside a conditional.</param>
/// <returns>The new text; pText itself unless the state is fhsInserted or fhsUpdated.</returns>
/// <remarks>
/// Refused: a unit that does not parse before or after the edit, a place inside another declaration.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Handlers.PlanMaxLen (DRagLint.FieldRepo.Handlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Handlers.EditMaxLen, DRagLint.FieldRepo.Handlers.MaxLenContent, DRagLint.FieldRepo.Handlers.UnitConsts, DRagLint.FieldRepo.Handlers.WithoutRegion, DRagLint.FieldRepo.HandlersRegions.FindDlfrRegion, DRagLint.FieldRepo.HandlersRegions.IsAsciiText</para>
/// <para>Returns: pText; EditMaxLen(pText, VContent, VState, VRegion, pItem)</para>
/// <para>Mutates: pItem (out)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.EditMaxLen"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.MaxLenContent"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.UnitConsts"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.WithoutRegion"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.FindDlfrRegion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyMaxLen(const pText, pTable: string; const pColumns: TArray<TFrhLength>; out pItem: TFrhItem): string;

/// <summary>Plans the handler regions of a form unit.</summary>
/// <param name="pRepo">Open repository, schema 3.</param>
/// <param name="pDfm">DFM path; the unit is the .pas beside it.</param>
/// <param name="pDataset">Dataset component to limit the plan to; '' = all.</param>
/// <returns>The plan; nothing is written.</returns>
/// <exception cref="EDfmReadError">The DFM cannot be read, or has no such dataset.</exception>
/// <exception cref="EDlfrError">The unit does not exist or is not ASCII.</exception>
/// <exception cref="ERepoError">The repository is schema 1 or 2.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.PlanForms (DRagLint.CLI.RepoHandlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Handlers.TFormPlan.Create, DRagLint.FieldRepo.Handlers.TFormPlan.Execute</para>
/// <para>Returns: VPlan.Execute(if pDataset = '' then nil else [pDataset])</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TFormPlan.Create"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TFormPlan.Execute"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanHandlers(pRepo: TFDConnection; const pDfm, pDataset: string): TFrhPlan;

/// <summary>PlanHandlers with limits: some events only, some regions only, and no code added to a handler written by hand.</summary>
/// <param name="pRepo">Open repository, schema 3 or later; read only.</param>
/// <param name="pDfm">The form file; its unit is the .pas beside it.</param>
/// <param name="pOptions">The limits.</param>
/// <returns>As PlanHandlers.</returns>
/// <exception cref="EDlfrError">As PlanHandlers, with its other exceptions.</exception>
function PlanHandlersWith(pRepo: TFDConnection; const pDfm: string; const pOptions: TFrhOptions): TFrhPlan;

/// <summary>Plans the volatile OnCalcFields regions of a form unit (1.61 FR2-CALC, `repo gen-calc`).</summary>
/// <param name="pRepo">Open repository, schema 3 or later.</param>
/// <param name="pDfm">DFM path.</param>
/// <param name="pUnit">The form unit; '' = the .pas beside the DFM.</param>
/// <param name="pDatasets">Dataset components to limit the plan to; nil = every dataset of the form.</param>
/// <returns>The plan, one item per dataset with calc code or an OnCalcFields region: its calc / internal-calc bodies,
/// macros expanded, in dependency order, in ONE volatile region where CalcPlace puts it in the handler the DFM names. A hashed region
/// of the same id is converted (note `converted: ...`), a volatile one rewritten (note `volatile: N hand-edited lines
/// replaced` when its old lines are not all generated again). Refused: a cycle (`calc cycle A -> B -> A`), a handler
/// shared by several events, a hand-edited hashed region, and every refusal of ApplyHandlerJob. Skipped: a dataset whose
/// DFM assigns no OnCalcFields (the handler is reported, never created). Nothing is written.</returns>
/// <exception cref="EDfmReadError">The DFM cannot be read.</exception>
/// <exception cref="EDlfrError">The unit does not exist or is not ASCII.</exception>
/// <exception cref="ERepoError">The repository is schema 1 or 2.</exception>
/// <remarks>
/// Field events (OnGetText ...) are not planned here: `repo gen-handlers` keeps them, and skips the
/// OnCalcFields job of a handler that holds a volatile region.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.CalcGen.CalcGenTextFor (DRagLint.FieldRepo.CalcGen.pas), DRagLint.FieldRepo.CalcGen.PlanCalcGen (DRagLint.FieldRepo.CalcGen.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Handlers.TFormPlan.Create, DRagLint.FieldRepo.Handlers.TFormPlan.Execute</para>
/// <para>Returns: VPlan.Execute(pDatasets)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TFormPlan.Create"/>
/// <seealso cref="DRagLint.FieldRepo.Handlers.TFormPlan.Execute"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanVolatileCalc(pRepo: TFDConnection; const pDfm, pUnit: string; const pDatasets: TArray<string>): TFrhPlan;

/// <summary>Plans the MAXLEN region of a table's interface unit.</summary>
/// <param name="pRepo">Open repository with schema facts.</param>
/// <param name="pFile">The interface unit.</param>
/// <param name="pTable">Table name.</param>
/// <returns>The plan; nothing is written.</returns>
/// <exception cref="EDlfrError">The unit does not exist or is not ASCII.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoHandlers.PlanLengths (DRagLint.CLI.RepoHandlers.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.Handlers.ApplyMaxLen, DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit, DRagLint.FieldRepo.SchemaFacts.ColumnCharLength, DRagLint.Sql.WideBind.OpenWide</para>
/// <para>Returns: Default(TFrhPlan)</para>
/// <seealso cref="DRagLint.FieldRepo.Handlers.ApplyMaxLen"/>
/// <seealso cref="DRagLint.FieldRepo.HandlersRegions.LoadAsciiUnit"/>
/// <seealso cref="DRagLint.FieldRepo.SchemaFacts.ColumnCharLength"/>
/// <seealso cref="DRagLint.Sql.WideBind.OpenWide"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanMaxLen(pRepo: TFDConnection; const pFile, pTable: string): TFrhPlan;

implementation

uses
  DRagLint.Sql.WideBind,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  TreeSitter,
  DRagLint.Core.Model,
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Parser.DFM,
  DRagLint.Parser.DFMProps,
  DRagLint.LSP.SyntaxTree,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.SchemaFacts,
  DRagLint.FieldRepo.DfmReadSql,
  DRagLint.FieldRepo.DfmReadPlan,
  DRagLint.FieldRepo.DatasetEvents,
  DRagLint.FieldRepo.GridViewEvents, // its reader of a parameter list
  DRagLint.FieldRepo.OrmNames,
  DRagLint.FieldRepo.HandlersRegions;

const
  LF = #10;
  CR = #13;
  INDENT = '  ';
  EMPTY_STATEMENT = ';';
  N_PROC = 'defProc';
  N_HEAD = 'declProc';
  N_NAME = 'genericDot';
  N_BLOCK = 'block';
  N_TYPE = 'declType';
  N_CONST = 'declConst';
  FIELD_OF_NAME = 'name';
  DFM_IDENT = 'ident';
  DFM_SIGNATURE = 'TPF0';
  CONDITIONALS: array[0..7] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT', 'ELSE', 'ELSEIF', 'ENDIF', 'IFEND');
  KW_BEGIN = 'begin';
  KW_END = 'end';
  KW_REGION = 'REGION';
  PAT_REGION_FRONT = '^DLFR\s+';
  EVENT_CALC = 'OnCalcFields';
  FIELD_EVENTS: array[0..3] of string = ('OnGetText', 'OnSetText', 'OnValidate', 'OnChange');
  EVENT_PARAMS: array[0..3] of string = ('Sender,Text,DisplayText', 'Sender,Text', 'Sender', 'Sender');
  COL_FIELD = 'FIELD_NAME';
  COL_CALC_BODY = 'CALC_BODY';
  PARAM_DATASET = 'DataSet';
  ORM_SECTION_2 = '2';
  PAS_EXT = '.pas';
  OPEN_DIRECTIVE = '{$';
  OPEN_PAREN_DIRECTIVE = '(*$';
  NOTHING_LEFT = 'the repository has nothing for this region any more; it was left (delete it by hand)';
  NOT_WANTED = 'this event does not belong here (or the repository has no code for it any more); the region was left';
  HAND_WRITTEN = 'the handler is written by hand: it is left as it is (repo gen-handlers adds the stored code to its end)';
  DATASET_HAND_WRITTEN = 'the handler is written by hand and holds other code: it is left as it is';
  VOLATILE_SKIP = 'a volatile region holds this code: repo gen-calc writes it';
  HASHED_EDITED = ' (a hand-edited hashed region is not converted to volatile: put back what %s wrote, or delete ' +
    'the region, and run again)';
  CONVERTED_NOTE = 'converted: the hashed region is volatile now';
  REPLACED_NOTE = 'volatile: %d hand-edited lines replaced (the backup keeps them)';
  OVERWRITTEN_NOTE = 'volatile: the region is rewritten, hand edits in it are overwritten (%d lines of its old text go; the ' +
    'backup keeps them)';
  SQL_BODIES = 'SELECT * FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ORDER BY "FIELD_NAME"';
  SQL_FIELDS = 'SELECT "FIELD_NAME" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) ORDER BY "FIELD_NAME"';
  PAT_NO_SEMICOLON_AFTER = '(?:;|\bbegin)$';
  PAT_EMPTY_FIRST_LINE = '^\s*;\s*\n';
  PAT_EXIT = '(?<![.&\w])Exit\b';
  { the rest of these patterns follows a word }
  PAT_ASSIGNED = '\s*\.\s*(?:\w+\s*:=|Clear\b)';
  PAT_DECLARED = '\s*(?:,\s*\w+\s*)*(?::(?!=)|=)';
  PAT_INLINE_FRONT = '\b(?:var|const)\s+(?:\w+\s*,\s*)*';
  PAT_CONST_VALUE = '=\s*([^;]*)';
  PAT_MAXLEN_NAME = '^\s*(\w+_MAXLEN) = ';
  PAT_PARAM_MODE = '^\s*(?:const|var|out)\s+';
  PAT_AFTER_SECTION = '\G\s*end\s*;';
  PAT_NEXT_SECTION = '\G\s*(?:implementation|const|resourcestring|type|var|threadvar|procedure|function|exports)\b';

type
  { The implementation of a method; offsets are 1-based. }
  TMethodSpot = record
    First: Integer;
    BeginPos: Integer;
    EndPos: Integer;    // the 'end' of the body
    MethodCount: Integer; // implementations in the whole unit
    Params: TArray<string>;
  end;

  { A constant declared at unit level. }
  TUnitConst = record
    Name: string;
    Value: string;
    InConditional: Boolean;
  end;

  { The dependency order of the calculated fields. }
  TCalcOrder = class
  strict private
    FFields: TArray<TFrhField>;
    FOrdered: TArray<TFrhField>;
    FDone: TList<Integer>;
    FPath: TList<Integer>;
    FCycle: string;
    procedure Visit(pIndex: Integer);
    procedure NameCycle(pIndex: Integer);
  public
    constructor Create(const pFields: TArray<TFrhField>);
    destructor Destroy; override;
    { The fields with a body; '' or the cycle. }
    function Order(out pCycle: string): TArray<TFrhField>;
  end;

  { Everything PlanHandlers knows about one form. }
  TFormPlan = class
  strict private
    FRepo: TFDConnection;
    FForm: TDfmrForm;
    FPlan: TFrhPlan;
    FUses: TDictionary<string, Integer>;
    FVolatile: Boolean;
    FOptions: TFrhOptions;
    procedure CountUses;
    procedure Report(const pRegionId, pTarget: string; pState: TFrhState; const pReason: string);
    function Shared(const pRegionId, pHandler: string): Boolean;
    procedure Run(const pJob: TFrhJob; const pNotes: TArray<string>);
    procedure RunCalc(const pJob: TFrhJob; pFields: TArray<TFrhField>; pWanted: Integer);
    procedure PlanCalc(const pDataset: TDfmrDataset; pFields: TArray<TFrhField>; const pBodies: TArray<TFrhBody>);
    procedure ReportLeftover(const pRegionId: string);
    procedure PlanEvent(const pFields: TArray<TFrhField>; const pField: TDfmrField; const pBody: TFrhBody);
    procedure PlanDatasetEvent(const pDataset: TDfmrDataset; const pFields: TArray<TFrhField>; const pRow: TFrDatasetEvent);
    function PlanDatasetEvents(const pDataset: TDfmrDataset; const pTable: string): Boolean;
    procedure PlanDataset(const pDataset: TDfmrDataset; const pTable, pUnresolved: string);
  public
    { pUnit '' = the .pas beside the DFM; pVolatile = repo gen-calc: the OnCalcFields regions only, volatile. }
    constructor Create(pRepo: TFDConnection; const pDfm, pUnit: string; pVolatile: Boolean; const pOptions: TFrhOptions);
    destructor Destroy; override;
    function Execute(const pDatasets: TArray<string>): TFrhPlan;
  end;

function Rx(const pPattern: string): TRegEx;
begin
  Result := TRegEx.Create(pPattern, [roIgnoreCase]);
end;

function LinesOf(const pText: string): TArray<string>;
begin
  Result := pText.Replace(DLFR_CRLF, LF).Replace(CR, LF).TrimRight([LF]).Split([LF]);
end;

{ pText with every non-empty line indented. }
function IndentLines(const pText, pIndent, pEol: string): string;
var
  VLine: string;
  VOut: TArray<string>;
begin
  VOut := nil;
  for VLine in LinesOf(pText) do
    VOut := VOut + [(if Trim(VLine) = '' then '' else pIndent + VLine) + pEol];
  Result := string.Join('', VOut);
end;

{ ---- generated code ---- }

{ The component a macro stands for. }
function MacroTarget(const pFields: TArray<TFrhField>; const pName: string; out pTarget, pReason: string): Boolean;
var
  VField: TFrhField;
  VFound: Integer;
begin
  VFound := 0;
  pTarget := '';
  pReason := '';
  for VField in pFields do
    if SameText(VField.Column, pName) then
    begin
      Inc(VFound);
      pTarget := VField.CompName;
    end;
  if VFound = 0 then
    pReason := 'the dataset has no persistent field for ' + pName
  else if VFound > 1 then
    pReason := 'the dataset has more than one persistent field for ' + pName;
  Result := pReason = '';
end;

{ Why expanded code must not go into a region. }
function CodeProblem(const pCode: string): string;
var
  VScan: TPasScan;
begin
  VScan := ScanPascal(pCode);
  Result := VScan.Problem;
  if not IsAsciiText(pCode) then
    Result := 'the code is not 7-bit ASCII'
  else if (Result = '') and (VScan.OpenStrings > 0) then
    Result := 'a string has no closing quote'
  else if (Result = '') and (Length(VScan.Directives) > 0) then
    Result := 'the code holds a compiler directive: ' + VScan.Directives[0].Text;
end;

function ExpandBody(const pFields: TArray<TFrhField>; const pBody: string; out pCode, pReason: string): Boolean;
var
  VMacros: TArray<TFrMacro>;
  VI: Integer;
  VTarget: string;
begin
  pCode := pBody;
  pReason := '';
  VMacros := nil;
  if Length(ForeignMacros(pBody)) > 0 then
  begin
    pReason := 'the code reads fields of other tables (' + string.Join(', ', ForeignMacros(pBody)) +
      '): not generated before repo compose-sql brings them';
    Exit(False);
  end;
  try
    VMacros := ParseMacros(pBody);
  except
    on E: EFrKindError do
      pReason := E.Message;
  end;
  for VI := High(VMacros) downto 0 do
    if (pReason = '') and MacroTarget(pFields, VMacros[VI].Name, VTarget, pReason) then
      pCode := Copy(pCode, 1, VMacros[VI].Offset - 1) + VTarget + Copy(pCode, VMacros[VI].Offset + VMacros[VI].Len);
  if pReason = '' then
    pReason := CodeProblem(pCode);
  Result := pReason = '';
end;

{ The code in a block of its own: stored bodies declare their locals inline. }
function BlockText(const pCode, pTitle: string): string;
begin
  Result := KW_BEGIN + (if pTitle = '' then '' else ' // ' + pTitle) + DLFR_CRLF + IndentLines(pCode, INDENT, DLFR_CRLF) +
    KW_END + EMPTY_STATEMENT + DLFR_CRLF;
end;

{ TCalcOrder }

constructor TCalcOrder.Create(const pFields: TArray<TFrhField>);
begin
  inherited Create;
  FFields := pFields;
  FDone := TList<Integer>.Create;
  FPath := TList<Integer>.Create;
end;

destructor TCalcOrder.Destroy;
begin
  FPath.Free;
  FDone.Free;
  inherited;
end;

procedure TCalcOrder.NameCycle(pIndex: Integer);
var
  VI: Integer;
begin
  for VI := FPath.IndexOf(pIndex) to FPath.Count - 1 do
    FCycle := FCycle + FFields[FPath[VI]].Column + ' -> ';
  FCycle := FCycle + FFields[pIndex].Column;
end;

procedure TCalcOrder.Visit(pIndex: Integer);
var
  VMacro: TFrMacro;
  VI: Integer;
begin
  if (FCycle <> '') or FDone.Contains(pIndex) then
    Exit;
  if FPath.Contains(pIndex) then
  begin
    NameCycle(pIndex);
    Exit;
  end;
  FPath.Add(pIndex);
  for VMacro in ParseMacros(FFields[pIndex].Body) do
    for VI := 0 to High(FFields) do
      if (VI <> pIndex) and (FFields[VI].Body <> '') and SameText(FFields[VI].Column, VMacro.Name) then
        Visit(VI);
  FPath.Delete(FPath.Count - 1);
  FDone.Add(pIndex);
  FOrdered := FOrdered + [FFields[pIndex]];
end;

function TCalcOrder.Order(out pCycle: string): TArray<TFrhField>;
var
  VI: Integer;
begin
  for VI := 0 to High(FFields) do
    if FFields[VI].Body <> '' then
      Visit(VI);
  pCycle := FCycle;
  Result := FOrdered;
end;

function CalcRegionContent(const pFields: TArray<TFrhField>; out pContent, pReason: string): Boolean;
var
  VOrder: TCalcOrder;
  VOrdered: TArray<TFrhField>;
  VField: TFrhField;
  VBlocks: TArray<string>;
  VCode: string;
begin
  pContent := '';
  for VField in pFields do
    if (VField.Body <> '') and not ExpandBody(pFields, VField.Body, VCode, pReason) then
    begin
      pReason := VField.Column + ': ' + pReason;
      Exit(False);
    end;
  VOrder := TCalcOrder.Create(pFields);
  try
    VOrdered := VOrder.Order(pReason);
  finally
    VOrder.Free;
  end;
  if pReason <> '' then
  begin
    pReason := 'calc cycle ' + pReason;
    Exit(False);
  end;
  VBlocks := nil;
  for VField in VOrdered do
    if ExpandBody(pFields, VField.Body, VCode, pReason) then
    begin
      VBlocks := VBlocks + [BlockText(VCode, VField.Column)];
      if (Length(VBlocks) < Length(VOrdered)) and Rx(PAT_EXIT).IsMatch(ScanPascal(VCode).Code) then
      begin
        pReason := VField.Column + ': the body calls Exit, which would skip the fields calculated after it';
        Exit(False);
      end;
    end;
  pContent := string.Join('', VBlocks);
  Result := True;
end;

function CalcFieldOrder(const pFields: TArray<TFrhField>; out pCycle: string): TArray<TFrhField>;
var
  VOrder: TCalcOrder;
begin
  VOrder := TCalcOrder.Create(pFields);
  try
    Result := VOrder.Order(pCycle);
  finally
    VOrder.Free;
  end;
end;

function EventRegionContent(const pFields: TArray<TFrhField>; const pBody: string; out pContent, pReason: string): Boolean;
var
  VCode: string;
begin
  pContent := '';
  Result := ExpandBody(pFields, pBody, VCode, pReason);
  if Result then
    pContent := BlockText(VCode, '');
end;

function NewHandlerRegion(const pFields: TArray<TFrhField>; const pComponent, pEvent, pBody, pEol: string;
  out pText, pReason: string): Boolean;
var
  VContent: string;
begin
  pText := '';
  Result := EventRegionContent(pFields, pBody, VContent, pReason);
  if Result then
    pText := if MatchText(pEvent, FIELD_EVENTS) or (DatasetEventParams(pEvent) <> '') then
      RenderDlfrRegion(pComponent + '.' + pEvent, IndentLines(VContent, INDENT, pEol), INDENT, pEol)
      else RenderVolatileRegion(pComponent + '.' + pEvent, IndentLines(VContent, INDENT, pEol), INDENT, pEol);
end;

function NewCalcRegion(const pDataset, pContent, pEol: string): string;
begin
  Result := RenderDlfrRegion(pDataset + '.' + EVENT_CALC, IndentLines(pContent, INDENT, pEol), INDENT, pEol);
end;

{ ---- stored bodies ---- }

function MissingGridEvents(const pRowEvents, pAssigned: TArray<string>): TArray<string>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 0 to Min(High(FR_EVENT_COLUMNS), High(pRowEvents)) do
    if FR_EVENT_COLUMNS[VI].IsGrid and (Trim(pRowEvents[VI]) <> '') and not MatchText(FR_EVENT_COLUMNS[VI].Event, pAssigned) then
      Result := Result + [FR_EVENT_COLUMNS[VI].Event];
end;

function FieldEventParams(const pEvent: string): string;
var
  VIndex: Integer;
begin
  VIndex := IndexText(pEvent, FIELD_EVENTS);
  Result := if VIndex < 0 then '' else EVENT_PARAMS[VIndex];
end;

procedure AddBody(var pBodies: TArray<TFrhBody>; const pField, pEvent, pBody: string);
var
  VBody: TFrhBody;
begin
  if Trim(pBody) = '' then
    Exit;
  VBody.Field := pField;
  VBody.Event := pEvent;
  VBody.Body := pBody;
  pBodies := pBodies + [VBody];
end;

procedure AddRowBodies(pRow: TFDQuery; var pBodies: TArray<TFrhBody>);
var
  VEvent: TFrEventColumn;
begin
  AddBody(pBodies, pRow.FieldByName(COL_FIELD).AsString, EVENT_CALC, pRow.FieldByName(COL_CALC_BODY).AsString);
  for VEvent in FR_EVENT_COLUMNS do
    if not VEvent.IsGrid then
      AddBody(pBodies, pRow.FieldByName(COL_FIELD).AsString, VEvent.Event, pRow.FieldByName(VEvent.Column).AsString);
end;

{ The bodies the repository holds for a table: CALC_BODY and the TField event columns of DL_FIELDS_INFO. }
function RepositoryBodies(pRepo: TFDConnection; const pTable: string): TArray<TFrhBody>;
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_BODIES, [pTable]);
    while not VQuery.Eof do
    begin
      AddRowBodies(VQuery, Result);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ ---- methods of a unit ---- }
function NodeText(const pText: string; const pNode: TTSNode): string;
begin
  Result := Copy(pText, Integer(pNode.StartByte) + 1, Integer(pNode.EndByte) - Integer(pNode.StartByte));
end;

function ChildOfType(const pNode: TTSNode; const pType: string; out pChild: TTSNode): Boolean;
var
  VI: Integer;
begin
  Result := False;
  pChild := pNode;
  for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
    if pNode.NamedChild(VI).NodeType = pType then
    begin
      pChild := pNode.NamedChild(VI);
      Result := True; // the last one: the block behind the declarations
    end;
end;

{ Every method implementation, the ones inside another left out. }
procedure CollectMethods(const pNode: TTSNode; pList: TList<TTSNode>);
var
  VI: Integer;
begin
  if pNode.NodeType = N_PROC then
    pList.Add(pNode)
  else
    for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
      CollectMethods(pNode.NamedChild(VI), pList);
end;

function IsMethod(const pText: string; const pNode: TTSNode; const pMethod: string): Boolean;
var
  VHead, VName: TTSNode;
begin
  Result := ChildOfType(pNode, N_HEAD, VHead) and ChildOfType(VHead, N_NAME, VName) and
    SameText(NodeText(pText, VName).Replace(' ', ''), pMethod);
end;

{ Parameter names of a method header; pHead is blanked text. }
function ParamNames(const pHead: string): TArray<string>;
var
  VFirst, VLast: Integer;
  VGroup, VName: string;
begin
  Result := nil;
  VFirst := Pos('(', pHead);
  VLast := Pos(')', pHead);
  if (VFirst = 0) or (VLast < VFirst) then
    Exit;
  for VGroup in Copy(pHead, VFirst + 1, VLast - VFirst - 1).Split([';']) do
    for VName in Rx(PAT_PARAM_MODE).Replace(VGroup.Split([':'])[0], '').Split([',']) do
      Result := Result + [Trim(VName)];
end;

{ The one method node of that name; '' or why there is none. }
function OneMethod(const pText: string; pMethods: TList<TTSNode>; const pMethod: string; var pNode: TTSNode): string;
var
  VNode: TTSNode;
  VFound: Integer;
begin
  VFound := 0;
  for VNode in pMethods do
    if IsMethod(pText, VNode, pMethod) then
    begin
      Inc(VFound);
      pNode := VNode;
    end;
  Result := '';
  if VFound = 0 then
    Result := pMethod + ' is not in the unit'
  else if VFound > 1 then
    Result := pMethod + ' is in the unit more than once'
  else if pNode.HasError then
    Result := pMethod + ' does not parse';
end;

{ '' or why the method cannot take a region. }
function ReadSpot(const pText, pMethod: string; const pScan: TPasScan; const pNode: TTSNode; var pSpot: TMethodSpot): string;
var
  VBlock: TTSNode;
  VBody: string;
begin
  if not ChildOfType(pNode, N_BLOCK, VBlock) then
    Exit(pMethod + ' has no begin .. end body');
  VBody := NodeText(pText, VBlock).TrimRight([' ', EMPTY_STATEMENT, CR, LF]);
  if not (StartsText(KW_BEGIN, VBody) and EndsText(KW_END, VBody)) then
    Exit(pMethod + ' has no begin .. end body');
  pSpot.First := Integer(pNode.StartByte) + 1;
  pSpot.BeginPos := Integer(VBlock.StartByte) + 1;
  pSpot.EndPos := pSpot.BeginPos + Length(VBody) - Length(KW_END);
  pSpot.Params := ParamNames(Copy(pScan.Code, pSpot.First, pSpot.BeginPos - pSpot.First));
  Result := if (pScan.IfDepthAt(pSpot.First) > 0) or (pScan.IfDepthAt(pSpot.EndPos) > 0) then
    pMethod + ' is inside a conditional' else '';
end;

function FindMethodSpot(const pText, pFile, pMethod: string; const pScan: TPasScan; out pSpot: TMethodSpot): string;
var
  VTree: TTSTree;
  VMethods: TList<TTSNode>;
  VNode: TTSNode;
begin
  pSpot := Default(TMethodSpot);
  VTree := ParseDelphiUtf8(TEncoding.ASCII.GetBytes(pText), pFile);
  if VTree = nil then
    Exit('the unit does not parse');
  VMethods := TList<TTSNode>.Create;
  try
    CollectMethods(VTree.RootNode, VMethods);
    pSpot.MethodCount := VMethods.Count;
    Result := OneMethod(pText, VMethods, pMethod, VNode);
    if Result = '' then
      Result := ReadSpot(pText, pMethod, pScan, VNode, pSpot);
  finally
    VMethods.Free;
    VTree.Free;
  end;
end;

{ ---- one job ---- }

function LineIndent(const pText: string; pPos: Integer): string;
var
  VFirst, VLast: Integer;
begin
  VFirst := pPos;
  while (VFirst > 1) and (pText[VFirst - 1] <> LF) do
    Dec(VFirst);
  VLast := VFirst;
  while (VLast < pPos) and CharInSet(pText[VLast], [' ', #9]) do
    Inc(VLast);
  Result := Copy(pText, VFirst, VLast - VFirst);
end;

function HandlerHasRegion(const pText, pFile: string; const pJob: TFrhJob): Boolean;
var
  VScan: TPasScan;
  VSpot: TMethodSpot;
  VDirective: TPasDirective;
  VMarker: TRegEx;
begin
  VScan := ScanPascal(pText);
  if FindMethodSpot(pText, pFile, pJob.Method, VScan, VSpot) <> '' then
    Exit(False);
  VMarker := Rx(PAT_REGION_FRONT + TRegEx.Escape(pJob.RegionId) + '(?:\s|$)');
  Result := False;
  for VDirective in VScan.Directives do
    if (VDirective.Start > VSpot.BeginPos) and (VDirective.Start < VSpot.EndPos) and (VDirective.Keyword = KW_REGION)
      and VMarker.IsMatch(VDirective.RegionName) then
      Exit(True);
end;

{ True when the handler has statements and none of them is in the region of the job: a person wrote it. }
function IsHandWritten(const pText, pFile: string; const pJob: TFrhJob): Boolean;
var
  VScan: TPasScan;
  VSpot: TMethodSpot;
  VDirective: TPasDirective;
  VFirst: Integer;
begin
  VScan := ScanPascal(pText);
  if (FindMethodSpot(pText, pFile, pJob.Method, VScan, VSpot) <> '') or HandlerHasRegion(pText, pFile, pJob) then
    Exit(False);
  VFirst := VSpot.BeginPos + Length(KW_BEGIN);
  Result := Trim(Copy(VScan.Code, VFirst, VSpot.EndPos - VFirst)) <> '';
  for VDirective in VScan.Directives do // an include may hold the code
    Result := Result or ((VDirective.Start > VSpot.BeginPos) and (VDirective.Start < VSpot.EndPos));
end;

{ '' or the standard parameter the content uses under a name the handler does not have. }
function ParamProblem(const pJob: TFrhJob; const pSpot: TMethodSpot): string;
var
  VI: Integer;
  VCode: string;
begin
  Result := '';
  VCode := ScanPascal(pJob.Content).Code;
  for VI := 0 to High(pJob.StdParams) do
    if Rx('\b' + pJob.StdParams[VI] + '\b').IsMatch(VCode)
      and ((VI > High(pSpot.Params)) or not SameText(pSpot.Params[VI], pJob.StdParams[VI])) then
      Exit(Format('the code uses the parameter %s, which %s does not have under that name', [pJob.StdParams[VI], pJob.Method]));
end;

{ '' or the component of the dataset that a name of the handler or of the content hides from the content. }
function HiddenProblem(const pJob: TFrhJob; const pScan: TPasScan; const pSpot: TMethodSpot): string;
var
  VName, VCode, VDecl, VAll: string;
begin
  Result := '';
  VCode := ScanPascal(pJob.Content).Code;
  VDecl := Copy(pScan.Code, pSpot.First, pSpot.BeginPos - pSpot.First);
  VAll := Copy(pScan.Code, pSpot.First, pSpot.EndPos - pSpot.First) + VCode;
  for VName in pJob.Components do
    if Rx('(?<![.&\w])' + VName + '\b').IsMatch(VCode)
      and (Rx('(?<![.&\w])' + VName + PAT_DECLARED).IsMatch(VDecl) or Rx(PAT_INLINE_FRONT + VName + '\b').IsMatch(VAll)) then
      Exit(Format('%s is also a local name of %s: the code would not reach the component', [VName, pJob.Method]));
end;

function HasConditional(const pScan: TPasScan; pFirst, pLast: Integer): Boolean;
var
  VDirective: TPasDirective;
begin
  Result := False;
  for VDirective in pScan.Directives do
    if (VDirective.Start >= pFirst) and (VDirective.Start < pLast) and MatchStr(VDirective.Keyword, CONDITIONALS) then
      Exit(True);
end;

function InsertRegion(const pText: string; const pJob: TFrhJob; const pScan: TPasScan; const pSpot: TMethodSpot): string;
var
  VEol, VIndent, VContent: string;
  VPos: Integer;
begin
  VEol := EolOf(pText);
  VPos := pSpot.EndPos;
  VIndent := LineIndent(pText, VPos);
  VContent := IndentLines(pJob.Content, VIndent + INDENT, VEol);
  if HasConditional(pScan, pSpot.BeginPos, VPos) or not Rx(PAT_NO_SEMICOLON_AFTER).IsMatch(Copy(pScan.Code, pSpot.BeginPos, VPos - pSpot.BeginPos).TrimRight) then
    VContent := VIndent + INDENT + EMPTY_STATEMENT + VEol + VContent;
  VContent := if pJob.Volatile then RenderVolatileRegion(pJob.RegionId, VContent, VIndent + INDENT, VEol)
    else RenderDlfrRegion(pJob.RegionId, VContent, VIndent + INDENT, VEol);
  if (VPos - Length(VIndent) > 1) and (pText[VPos - Length(VIndent) - 1] = LF) then
    Dec(VPos, Length(VIndent)) // the end stands alone on its line: the region goes above that line
  else
    VContent := VEol + VContent;
  Result := Copy(pText, 1, VPos - 1) + VContent + Copy(pText, VPos);
end;

function UpdateRegion(const pText: string; const pJob: TFrhJob; const pRegion: TDlfrRegion): string;
var
  VEol, VIndent, VContent: string;
begin
  VEol := EolOf(pText);
  VIndent := LineIndent(pText, pRegion.Start.Start);
  VContent := IndentLines(pJob.Content, VIndent, VEol);
  if Rx(PAT_EMPTY_FIRST_LINE).IsMatch(pRegion.Content(pText)) then
    VContent := VIndent + EMPTY_STATEMENT + VEol + VContent;
  Result := if pJob.Volatile then ReplaceVolatileContent(pText, pRegion, VContent) else ReplaceDlfrContent(pText, pRegion, VContent);
end;

function IsInMethod(const pRegion: TDlfrRegion; const pSpot: TMethodSpot): Boolean;
begin
  Result := (pRegion.Start.Start > pSpot.BeginPos) and (pRegion.Finish.Finish <= pSpot.EndPos);
end;

{ '' or why the edited text must not be kept. }
function ResultProblem(const pNew, pFile: string; const pJob: TFrhJob; pMethodCount: Integer): string;
var
  VSpot: TMethodSpot;
  VRegion: TDlfrRegion;
begin
  VRegion := Default(TDlfrRegion);
  Result := FindMethodSpot(pNew, pFile, pJob.Method, ScanPascal(pNew), VSpot);
  if Result <> '' then
    Exit;
  var VState: TDlfrRegionState := FindDlfrRegion(pNew, pJob.RegionId, VRegion, Result); { fills VRegion first }
  if not DlfrRegionUsable(VState, VRegion, pJob.Volatile) then
    Exit(if Result = '' then 'the region is lost' else Result);
  Result := '';
  if (VSpot.MethodCount <> pMethodCount) or not IsInMethod(VRegion, VSpot) then
    Result := 'the code does not stay inside the handler'
  else if UpdateRegion(pNew, pJob, VRegion) <> pNew then
    Result := 'a second run would write again';
end;

{ Hand code around the region that a reader should know of. }
function HandNotes(const pText: string; const pJob: TFrhJob; const pSpot: TMethodSpot; const pRegion: TDlfrRegion): TArray<string>;
var
  VAll, VCode, VName: string;
begin
  Result := nil;
  VAll := ScanPascal(pText).Code;
  VCode := Copy(VAll, pSpot.BeginPos, pRegion.Start.Start - pSpot.BeginPos);
  if Rx(PAT_EXIT).IsMatch(VCode) then
    Result := ['hand code can Exit before the region'];
  if Rx(PAT_EXIT).IsMatch(Copy(VAll, pRegion.Body.First, pRegion.Body.Last - pRegion.Body.First))
    and (Copy(VAll, pRegion.Finish.Finish, pSpot.EndPos - pRegion.Finish.Finish).Trim([' ', EMPTY_STATEMENT, CR, LF]) <> '') then
    Result := Result + ['the region can Exit before the hand code behind it'];
  for VName in pJob.Assigns do
    if Rx('\b' + VName + PAT_ASSIGNED).IsMatch(VCode) then
      Result := Result + ['hand code before the region assigns ' + VName + ' too; the region runs after it'];
end;

{ Code without comments, every run of blanks outside a string one blank. Directives stay. }
function CanonicalCode(const pCode: string): string;
var
  VScan: TPasScan;
  VSpan: TPasSpan;
  VOpen: string;
  VOut, VGap: TArray<string>; // VGap = code and blanks for comments since the last string
  VPos: Integer;
begin
  VScan := ScanPascal(pCode);
  VOut := nil;
  VGap := nil;
  VPos := 1;
  for VSpan in VScan.Spans do
  begin
    VGap := VGap + [Copy(pCode, VPos, VSpan.First - VPos)];
    VOpen := Copy(pCode, VSpan.First, Length(OPEN_PAREN_DIRECTIVE));
    if VOpen.StartsWith('''') or VOpen.StartsWith(OPEN_DIRECTIVE) or (VOpen = OPEN_PAREN_DIRECTIVE) then
    begin
      VOut := VOut + [Rx('\s+').Replace(string.Join('', VGap), ' '), Copy(pCode, VSpan.First, VSpan.Last - VSpan.First)];
      VGap := nil;
    end
    else
      VGap := VGap + [' '];
    VPos := VSpan.Last;
  end;
  Result := (string.Join('', VOut) + Rx('\s+').Replace(string.Join('', VGap) + Copy(pCode, VPos), ' ')).Trim([' ', EMPTY_STATEMENT]);
end;

{ True when statements of the block that follow one another are pWanted. }
function BlockHolds(const pText: string; const pScan: TPasScan; const pBlock: TTSNode; const pWanted: string): Boolean;
var
  VFirst, VLast, VStart: Integer;
  VCode: string;
begin
  Result := False;
  for VFirst := 0 to Integer(pBlock.NamedChildCount) - 1 do
  begin
    VStart := Integer(pBlock.NamedChild(VFirst).StartByte) + 1;
    if pScan.IfDepthAt(VStart) = 0 then
      for VLast := VFirst to Integer(pBlock.NamedChildCount) - 1 do
      begin
        VCode := CanonicalCode(Copy(pText, VStart, Integer(pBlock.NamedChild(VLast).EndByte) + 1 - VStart));
        if VCode = pWanted then
          Exit(True);
        if Length(VCode) > Length(pWanted) then
          Break;
      end;
  end;
end;

{ Calls pVisit with the body of the method; not at all when there is no such method. }
procedure WithMethodBlock(const pText, pFile, pMethod: string; const pVisit: TProc<TTSNode>);
var
  VTree: TTSTree;
  VMethods: TList<TTSNode>;
  VNode, VBlock: TTSNode;
begin
  VTree := ParseDelphiUtf8(TEncoding.ASCII.GetBytes(pText), pFile);
  if VTree = nil then
    Exit;
  VMethods := TList<TTSNode>.Create;
  try
    CollectMethods(VTree.RootNode, VMethods);
    if (OneMethod(pText, VMethods, pMethod, VNode) = '') and ChildOfType(VNode, N_BLOCK, VBlock) then
      pVisit(VBlock);
  finally
    VMethods.Free;
    VTree.Free;
  end;
end;

function HandlerHoldsCode(const pText, pFile: string; const pJob: TFrhJob; const pCode: string): Boolean;
var
  VRegion: TDlfrRegion;
  VText, VReason: string;
  VHolds: Boolean;
  VState: TDlfrRegionState;
begin
  if Trim(pCode) = '' then
    Exit(False);
  VText := pText;
  VState := FindDlfrRegion(VText, pJob.RegionId, VRegion, VReason);
  if DlfrRegionUsable(VState, VRegion, pJob.Volatile) or (pJob.Volatile and (VState = drsIntact)) then // a hashed one is converted
    VText := Copy(VText, 1, VRegion.Start.Start - 1) + Copy(VText, VRegion.Finish.Finish);
  VHolds := False;
  WithMethodBlock(VText, pFile, pJob.Method,
    procedure(pBlock: TTSNode)
    begin
      VHolds := BlockHolds(VText, ScanPascal(VText), pBlock, CanonicalCode(pCode))
        or BlockHolds(VText, ScanPascal(VText), pBlock, CanonicalCode(BlockText(pCode, '')));
    end);
  Result := VHolds;
end;

{ '' or why a new region may double code: a top-level block that can be a region whose markers were deleted. Only the
  blocks that assign one of the fields count in a handler of a whole dataset. The parser leaves out branches of a
  conditional, so the code without its directives is read too. }
function UnmarkedProblem(const pText, pFile: string; const pJob: TFrhJob): string;
var
  VFound: Boolean;

  procedure Look(const pCode: string);
  begin
    WithMethodBlock(pCode, pFile, pJob.Method,
      procedure(pBlock: TTSNode)
      var
        VI: Integer;
        VCode, VName: string;
      begin
        for VI := 0 to Integer(pBlock.NamedChildCount) - 1 do
          if pBlock.NamedChild(VI).NodeType = N_BLOCK then
          begin
            VCode := ScanPascal(NodeText(pCode, pBlock.NamedChild(VI))).Code;
            VFound := VFound or (pJob.Assigns = nil);
            for VName in pJob.Assigns do
              VFound := VFound or Rx('\b' + VName + PAT_ASSIGNED).IsMatch(VCode);
          end;
      end);
  end;

begin
  VFound := False;
  Look(pText);
  Look(ScanPascal(pText).Code);
  Result := if VFound then
    'the handler holds a begin .. end block that may be this region without its markers: delete the block or put the markers back'
    else '';
end;

{ ---- the place of the calculated fields (2.13.1) ---- }

{ The unit without the region, its lines gone as a whole. A region that starts with the semicolon the hand code before it
  lacks leaves that semicolon when hand code follows. }
function WithoutCalcRegion(const pText: string; pState: TDlfrRegionState; const pRegion: TDlfrRegion): TFrPlaceText;
var
  VFirst, VLast: Integer;
  VCode, VGlue: string;
begin
  Result := Default(TFrPlaceText);
  Result.Text := pText;
  if pState <> drsIntact then
    Exit;
  VFirst := pRegion.Start.Start - Length(LineIndent(pText, pRegion.Start.Start));
  VLast := pRegion.Finish.Finish;
  while (VLast <= Length(pText)) and CharInSet(pText[VLast], [' ', #9, CR]) do
    Inc(VLast);
  if (VLast <= Length(pText)) and (pText[VLast] = LF) and ((VFirst = 1) or (pText[VFirst - 1] = LF)) then
    Inc(VLast)
  else
  begin
    VFirst := pRegion.Start.Start;
    VLast := pRegion.Finish.Finish;
  end;
  VGlue := '';
  VCode := ScanPascal(pText).Code;
  if Rx(PAT_EMPTY_FIRST_LINE).IsMatch(pRegion.Content(pText)) and not Rx(PAT_NO_SEMICOLON_AFTER).IsMatch(Copy(VCode, 1, VFirst - 1).TrimRight)
    and not Rx('^\s*' + KW_END + '\b').IsMatch(Copy(VCode, VLast)) then
    VGlue := INDENT + EMPTY_STATEMENT + EolOf(pText);
  Result.Text := Copy(pText, 1, VFirst - 1) + VGlue + Copy(pText, VLast);
  Result.Current := VFirst + Length(VGlue);
  Result.Lines := Copy(pText, VFirst, VLast - VFirst).CountChar(LF) - VGlue.CountChar(LF);
end;

{ The region in front of the statement at pPos, above the comment lines that belong to it. }
function InsertRegionAt(const pText: string; const pJob: TFrhJob; pPos: Integer): string;
var
  VEol, VIndent, VContent, VLine: string;
  VFirst, VAbove: Integer;
begin
  VEol := EolOf(pText);
  VIndent := LineIndent(pText, pPos);
  VFirst := pPos - Length(VIndent);
  if (VFirst > 1) and (pText[VFirst - 1] <> LF) then
  begin
    VIndent := VIndent + INDENT; // other code stands before it on its line
    VContent := IndentLines(pJob.Content, VIndent, VEol);
    VContent := if pJob.Volatile then RenderVolatileRegion(pJob.RegionId, VContent, VIndent, VEol)
      else RenderDlfrRegion(pJob.RegionId, VContent, VIndent, VEol);
    Exit(Copy(pText, 1, pPos - 1) + VEol + VContent + VIndent + Copy(pText, pPos));
  end;
  repeat
    VAbove := VFirst - 1;
    while (VAbove > 1) and (pText[VAbove - 1] <> LF) do
      Dec(VAbove);
    VLine := Trim(Copy(pText, VAbove, VFirst - VAbove));
    if not (VLine.StartsWith('//') or (VLine.StartsWith('{') and not VLine.StartsWith(OPEN_DIRECTIVE) and (VLine.IndexOf('}') = Length(VLine) - 1))) then
      Break;
    VFirst := VAbove;
  until False;
  VContent := IndentLines(pJob.Content, VIndent, VEol);
  VContent := if pJob.Volatile then RenderVolatileRegion(pJob.RegionId, VContent, VIndent, VEol)
    else RenderDlfrRegion(pJob.RegionId, VContent, VIndent, VEol);
  Result := Copy(pText, 1, VFirst - 1) + VContent + Copy(pText, VFirst);
end;

{ '' or why the new text must not be kept: hand code changed, or the region does not stand right. }
function PlaceProblem(const pOld: TFrPlaceText; const pNew: string; const pJob: TFrhJob): string;
var
  VRegion: TDlfrRegion;
  VText: TFrPlaceText;
  VPlace: TFrPlace;
begin
  VRegion := Default(TDlfrRegion);
  if FindDlfrRegion(pNew, pJob.RegionId, VRegion, Result) = drsAbsent then
    Exit('the region is lost');
  VText := WithoutCalcRegion(pNew, drsIntact, VRegion);
  if Rx('\s+').Replace(VText.Text, '') <> Rx('\s+').Replace(pOld.Text, '') then
    Exit('the hand-written code would change');
  VPlace := PlaceCalcRegion(VText, pJob.Place);
  Result := if VPlace.Keep then '' else if VPlace.Reason <> '' then VPlace.Reason else 'a second run would move the region again';
end;

{ A region of calculated fields: among the hand code where its values are right. }
function EditCalc(const pText, pFile: string; const pJob: TFrhJob; pState: TDlfrRegionState; const pRegion: TDlfrRegion;
  const pScan: TPasScan; const pSpot: TMethodSpot; out pReason: string; var pNotes: TArray<string>): string;
var
  VOld: TFrPlaceText;
  VPlace: TFrPlace;
  VSpot: TMethodSpot;
begin
  VOld := WithoutCalcRegion(pText, pState, pRegion);
  VPlace := PlaceCalcRegion(VOld, pJob.Place);
  pReason := VPlace.Reason;
  pNotes := VPlace.Notes;
  if pReason <> '' then
    Exit('');
  if VPlace.Keep then
    Exit(UpdateRegion(pText, pJob, pRegion));
  if VPlace.Position > 0 then
    Result := InsertRegionAt(VOld.Text, pJob, VPlace.Position)
  else if pState <> drsIntact then
    Result := InsertRegion(pText, pJob, pScan, pSpot)
  else
  begin
    pReason := FindMethodSpot(VOld.Text, pFile, pJob.Method, ScanPascal(VOld.Text), VSpot);
    if pReason <> '' then
      Exit('');
    Result := InsertRegion(VOld.Text, pJob, ScanPascal(VOld.Text), VSpot);
  end;
  if pState = drsIntact then
    pNotes := pNotes + ['moved: the region stood where its values, or the ones it reads, were not calculated yet'];
  pReason := PlaceProblem(VOld, Result, pJob);
end;

{ The edited text, or '' with the reason. }
function EditHandler(const pText, pFile: string; const pJob: TFrhJob; pState: TDlfrRegionState; const pRegion: TDlfrRegion;
  out pReason: string; var pNotes: TArray<string>): string;
var
  VScan: TPasScan;
  VSpot: TMethodSpot;
begin
  Result := '';
  VScan := ScanPascal(pText);
  pReason := FindMethodSpot(pText, pFile, pJob.Method, VScan, VSpot);
  if pReason = '' then
    pReason := ParamProblem(pJob, VSpot);
  if pReason = '' then
    pReason := HiddenProblem(pJob, VScan, VSpot);
  if (pReason = '') and (pState = drsAbsent) then
    pReason := UnmarkedProblem(pText, pFile, pJob);
  if (pReason = '') and (pState = drsIntact) and not IsInMethod(pRegion, VSpot) then
    pReason := 'the region is not inside ' + pJob.Method;
  if pReason <> '' then
    Exit;
  if pJob.Place.Blocks <> nil then
    Result := EditCalc(pText, pFile, pJob, pState, pRegion, VScan, VSpot, pReason, pNotes)
  else
    Result := if pState = drsIntact then UpdateRegion(pText, pJob, pRegion) else InsertRegion(pText, pJob, VScan, VSpot);
  if pReason = '' then
    pReason := ResultProblem(Result, pFile, pJob, VSpot.MethodCount);
end;

procedure FillNotes(const pText, pFile: string; const pJob: TFrhJob; var pItem: TFrhItem);
var
  VSpot: TMethodSpot;
  VRegion: TDlfrRegion;
  VReason: string;
begin
  var VState: TDlfrRegionState := FindDlfrRegion(pText, pJob.RegionId, VRegion, VReason); { fills VRegion first }
  if DlfrRegionUsable(VState, VRegion, pJob.Volatile)
    and (FindMethodSpot(pText, pFile, pJob.Method, ScanPascal(pText), VSpot) = '') then
    pItem.Notes := HandNotes(pText, pJob, VSpot, VRegion);
end;

function IsCalcRegion(const pRegionId: string): Boolean;
begin
  Result := EndsText('.' + EVENT_CALC, pRegionId);
end;

{ Volatile (1.61): how many lines of the old region the rewrite dropped. A grid event region (1.69) says on every rewrite
  that hand edits are lost: without a hash an edit that only moves or deletes lines cannot be told from an older body. }
procedure VolatileNote(const pOld, pNew, pRegionId: string; const pOldRegion: TDlfrRegion; var pItem: TFrhItem);
var
  VRegion: TDlfrRegion;
  VReason: string;
  VCount: Integer;
begin
  if FindDlfrRegion(pNew, pRegionId, VRegion, VReason) = drsAbsent then
    Exit;
  VCount := ReplacedLineCount(pOldRegion.Content(pOld), VRegion.Content(pNew));
  if not IsCalcRegion(pRegionId) then
  begin
    if pItem.State = fhsUpdated then
      pItem.Notes := pItem.Notes + [Format(OVERWRITTEN_NOTE, [VCount])];
  end
  else if VCount > 0 then
    pItem.Notes := pItem.Notes + [Format(REPLACED_NOTE, [VCount])];
end;

function ApplyHandlerJob(const pText, pFile: string; const pJob: TFrhJob; out pItem: TFrhItem): string;
var
  VRegion: TDlfrRegion;
  VState: TDlfrRegionState;
  VNew: string;
  VConverted: Boolean;
  VPlaceNotes: TArray<string>;
begin
  Result := pText;
  VPlaceNotes := nil;
  pItem := Default(TFrhItem);
  pItem.RegionId := pJob.RegionId;
  pItem.Target := pJob.Method;
  pItem.State := fhsRefused;
  VState := drsUnusable;
  VRegion := Default(TDlfrRegion);
  VConverted := False;
  if IsAsciiText(pText) then
  begin
    VState := FindDlfrRegion(pText, pJob.RegionId, VRegion, pItem.Reason);
    if (VState = drsEdited) and VRegion.Volatile and not pJob.Volatile then
    begin
      pItem.State := fhsSkipped;
      pItem.Reason := VOLATILE_SKIP;
      Exit;
    end;
    VConverted := pJob.Volatile and (VState = drsIntact);
    if DlfrRegionUsable(VState, VRegion, pJob.Volatile) then
    begin
      VState := drsIntact;
      pItem.Reason := '';
    end
    else if pJob.Volatile and (VState = drsEdited) then
      pItem.Reason := pItem.Reason + Format(HASHED_EDITED, [if IsCalcRegion(pJob.RegionId) then 'gen-handlers' else 'gen-events'
        + ' or write-grid']);
    if (pJob.Content = '') and (VState in [drsAbsent, drsUnusable]) then
    begin
      pItem.State := fhsUnchanged;
      pItem.Reason := '';
    end
    else if VState in [drsAbsent, drsIntact] then
      if pJob.Content = '' then
        pItem.Reason := NOTHING_LEFT
      else
        VNew := EditHandler(pText, pFile, pJob, VState, VRegion, pItem.Reason, VPlaceNotes);
  end
  else
    pItem.Reason := 'the unit is not 7-bit ASCII';
  if (pItem.Reason <> '') or (pJob.Content = '') then
    Exit;
  Result := VNew;
  pItem.State := if VNew = pText then fhsUnchanged else if VState = drsAbsent then fhsInserted else fhsUpdated;
  FillNotes(Result, pFile, pJob, pItem);
  if VConverted then
    pItem.Notes := pItem.Notes + [CONVERTED_NOTE]
  else if pJob.Volatile and (VState = drsIntact) then
    VolatileNote(pText, Result, pJob.RegionId, VRegion, pItem);
  pItem.Notes := pItem.Notes + VPlaceNotes;
end;

{ ---- MAXLEN ---- }

function MaxLenName(const pTable, pColumn: string): string;
begin
  Result := OrmIdentifier((pTable + '_' + pColumn + '_MAXLEN').ToUpper);
end;

{ Constants of the unit itself; those of methods and types are other names. }
procedure CollectConsts(const pText: string; const pNode: TTSNode; const pScan: TPasScan; var pConsts: TArray<TUnitConst>);
var
  VI: Integer;
  VConst: TUnitConst;
  VMatch: TMatch;
begin
  if pNode.NodeType = N_CONST then
  begin
    VConst.Name := NodeText(pText, pNode.ChildByField(FIELD_OF_NAME));
    VMatch := Rx(PAT_CONST_VALUE).Match(ScanPascal(NodeText(pText, pNode)).Code);
    VConst.Value := if VMatch.Success then Trim(VMatch.Groups[1].Value) else '';
    VConst.InConditional := pScan.IfDepthAt(Integer(pNode.StartByte) + 1) > 0;
    pConsts := pConsts + [VConst];
  end
  else if not MatchStr(pNode.NodeType, [N_PROC, N_TYPE]) then
    for VI := 0 to Integer(pNode.NamedChildCount) - 1 do
      CollectConsts(pText, pNode.NamedChild(VI), pScan, pConsts);
end;

{ False = the unit does not parse. }
function UnitConsts(const pText: string; out pConsts: TArray<TUnitConst>): Boolean;
var
  VTree: TTSTree;
begin
  pConsts := nil;
  VTree := ParseDelphiUtf8(TEncoding.ASCII.GetBytes(pText));
  if VTree = nil then
    Exit(False);
  try
    Result := not VTree.RootNode.HasError;
    if Result then
      CollectConsts(pText, VTree.RootNode, ScanPascal(pText), pConsts);
  finally
    VTree.Free;
  end;
end;

{ The constant of a name; False = none. }
function FindConst(const pConsts: TArray<TUnitConst>; const pName: string; out pConst: TUnitConst): Boolean;
var
  VConst: TUnitConst;
begin
  Result := False;
  pConst := Default(TUnitConst);
  for VConst in pConsts do
    if SameText(VConst.Name, pName) then
    begin
      pConst := VConst;
      Exit(True);
    end;
end;

{ True when something inside a conditional looks like a declaration of the constant: a build may have it or not. }
function InConditional(const pScan: TPasScan; const pName: string): Boolean;
var
  VMatch: TMatch;
begin
  Result := False;
  for VMatch in Rx('\b' + pName + '\b\s*(?::\s*\w+\s*)?=').Matches(pScan.Code) do
    Result := Result or (pScan.IfDepthAt(VMatch.Index) > 0);
end;

{ '' or why the new text must not be kept: it parses and every generated constant is one of the unit. }
function MaxLenProblem(const pNew, pContent: string): string;
var
  VConsts: TArray<TUnitConst>;
  VFound: TUnitConst;
  VMatch: TMatch;
begin
  if not UnitConsts(pNew, VConsts) then
    Exit('the unit would not parse');
  Result := '';
  for VMatch in TRegEx.Create(PAT_MAXLEN_NAME, [roMultiLine]).Matches(pContent) do
    if not FindConst(VConsts, VMatch.Groups[1].Value, VFound) then
      Result := VMatch.Groups[1].Value + ' would not be a constant of the unit';
end;

{ pText with the region blanked. }
function WithoutRegion(const pText: string; const pRegion: TDlfrRegion): string;
begin
  Result := Copy(pText, 1, pRegion.Start.Start - 1) + StringOfChar(' ', pRegion.Finish.Finish - pRegion.Start.Start) +
    Copy(pText, pRegion.Finish.Finish);
end;

{ pText = the unit without the region. }
function MaxLenContent(const pText, pTable: string; const pConsts: TArray<TUnitConst>; const pColumns: TArray<TFrhLength>; var pItem: TFrhItem): string;
var
  VScan: TPasScan;
  VColumn: TFrhLength;
  VName, VEol: string;
  VHand: TUnitConst;
  VLines: TArray<string>;
begin
  VLines := nil;
  VScan := ScanPascal(pText);
  VEol := EolOf(pText);
  for VColumn in pColumns do
  begin
    VName := MaxLenName(pTable, VColumn.Column);
    if not IsValidIdent(VName) then
      pItem.Notes := pItem.Notes + [VName + ' is not an identifier: left out']
    else if InConditional(VScan, VName) then
      pItem.Notes := pItem.Notes + [VName + ' is declared inside a conditional: left out']
    else if not FindConst(pConsts, VName, VHand) then
      VLines := VLines + [Format('%s/// <summary>Declared length of %s.%s in characters.</summary>%s%s%s = %d;%s',
        [INDENT, pTable, VColumn.Column, VEol, INDENT, VName, VColumn.Length, VEol])]
    else if VHand.Value <> IntToStr(VColumn.Length) then
      pItem.Notes := pItem.Notes + [Format('%s is declared by hand as %s, the repository says %d', [VName, VHand.Value, VColumn.Length])];
  end;
  Result := if VLines = nil then '' else 'const' + VEol + string.Join('', VLines);
end;

{ Offset of the line behind the interface type that holds section 2; 0 with the reason. }
function MaxLenSpot(const pText: string; const pScan: TPasScan; out pReason: string): Integer;
var
  VSection: TDlfrRegion;
  VEnd: TMatch;
begin
  Result := 0;
  pReason := 'section 2 (DB-RAD 2 or DLFR 2) is not in the unit';
  if not FindOrmRegion(pText, ORM_SECTION_2, VSection) then
    Exit;
  pReason := 'section 2 is inside a conditional';
  if (VSection.Start.IfDepth > 0) or (VSection.Finish.IfDepth > 0) then
    Exit;
  pReason := 'section 2 is not the end of its type';
  VEnd := Rx(PAT_AFTER_SECTION).Match(pScan.Code, VSection.Finish.Finish);
  if not VEnd.Success then
    Exit;
  pReason := 'another declaration of the same section follows the type of section 2';
  if not Rx(PAT_NEXT_SECTION).IsMatch(pScan.Code, VEnd.Index + VEnd.Length) then
    Exit;
  Result := Pos(LF, pText, VEnd.Index + VEnd.Length);
  if (Result = 0) or pScan.IsInside(Result + 1) or (Trim(Copy(pScan.Code, VEnd.Index + VEnd.Length, Result - VEnd.Index - VEnd.Length)) <> '')
    or (pScan.IfDepthAt(Result + 1) > 0) then
  begin
    pReason := 'there is no free line behind the type of section 2';
    Exit(0);
  end;
  Inc(Result);
  pReason := '';
end;

{ The new text; pText with the reason in pItem when it is refused. }
function EditMaxLen(const pText, pContent: string; pState: TDlfrRegionState; const pRegion: TDlfrRegion; var pItem: TFrhItem): string;
var
  VPos: Integer;
  VCheck: TDlfrRegion;
  VReason: string;
begin
  Result := pText;
  if pState = drsIntact then
    Result := ReplaceDlfrContent(pText, pRegion, pContent)
  else
  begin
    VPos := MaxLenSpot(pText, ScanPascal(pText), pItem.Reason);
    if VPos = 0 then
      Exit;
    Result := Copy(pText, 1, VPos - 1) + RenderDlfrRegion(FRH_MAXLEN_ID, pContent, '', EolOf(pText)) + Copy(pText, VPos);
  end;
  if (FindDlfrRegion(Result, FRH_MAXLEN_ID, VCheck, VReason) = drsIntact) and (VCheck.Content(Result) = pContent) then
    VReason := MaxLenProblem(Result, pContent)
  else if VReason = '' then
    VReason := 'the region is lost';
  if VReason = '' then
    pItem.State := if Result = pText then fhsUnchanged else if pState = drsIntact then fhsUpdated else fhsInserted
  else
  begin
    pItem.Reason := VReason;
    Result := pText;
  end;
end;

function ApplyMaxLen(const pText, pTable: string; const pColumns: TArray<TFrhLength>; out pItem: TFrhItem): string;
var
  VRegion: TDlfrRegion;
  VState: TDlfrRegionState;
  VConsts: TArray<TUnitConst>;
  VHand, VContent: string;
begin
  Result := pText;
  pItem := Default(TFrhItem);
  pItem.RegionId := FRH_MAXLEN_ID;
  pItem.Target := pTable;
  pItem.State := fhsRefused;
  if not IsAsciiText(pText) then
  begin
    pItem.Reason := 'the unit is not 7-bit ASCII';
    Exit;
  end;
  VState := FindDlfrRegion(pText, FRH_MAXLEN_ID, VRegion, pItem.Reason);
  if VState in [drsEdited, drsUnusable] then
    Exit;
  VHand := if VState = drsIntact then WithoutRegion(pText, VRegion) else pText;
  if not UnitConsts(VHand, VConsts) then
  begin
    pItem.Reason := 'the unit does not parse';
    Exit;
  end;
  VContent := MaxLenContent(VHand, pTable, VConsts, pColumns, pItem);
  if VContent <> '' then
    Result := EditMaxLen(pText, VContent, VState, VRegion, pItem)
  else if VState = drsAbsent then
    pItem.State := fhsUnchanged
  else
    pItem.Reason := NOTHING_LEFT;
end;

function PlanMaxLen(pRepo: TFDConnection; const pFile, pTable: string): TFrhPlan;
var
  VQuery: TFDQuery;
  VColumns: TArray<TFrhLength>;
  VColumn: TFrhLength;
  VItem: TFrhItem;
begin
  Result := Default(TFrhPlan);
  Result.FileName := pFile;
  Result.OldText := LoadAsciiUnit(pFile);
  VColumns := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_FIELDS, [pTable]);
    while not VQuery.Eof do
    begin
      VColumn.Column := VQuery.Fields[0].AsString;
      VColumn.Length := ColumnCharLength(pRepo, pTable, VColumn.Column);
      if VColumn.Length > 0 then
        VColumns := VColumns + [VColumn];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  Result.NewText := ApplyMaxLen(Result.OldText, pTable, VColumns, VItem);
  Result.Items := [VItem];
end;

{ The property rows of a DFM, binary or text. }
function DfmRows(const pFile: string; pBinary: Boolean): TArray<TDfmPropertyRow>;
var
  VRaw: TBytes;
  VIn, VOut: TBytesStream;
  VParser: TDFMParser;
begin
  VRaw := TSourceFile.ReadAllBytes(pFile);
  if pBinary then
  begin
    VIn := TBytesStream.Create(FormInItsPage(VRaw, pFile));
    VOut := TBytesStream.Create;
    try
      VIn.Position := Max(0, Pos(DFM_SIGNATURE, TEncoding.ASCII.GetString(VRaw)) - 1);
      ObjectBinaryToText(VIn, VOut);
      VRaw := CodesToCharacters(Copy(VOut.Bytes, 0, VOut.Size), nil);
    finally
      VOut.Free;
      VIn.Free;
    end;
  end;
  VRaw := EnsureUtf8Bytes(VRaw, pFile);
  VParser := TDFMParser.Create;
  try
    Result := ExtractDfmPropertyRows(pFile, TEncoding.UTF8.GetString(VRaw), VParser.Parse(VRaw, pFile).DfmObjects);
  finally
    VParser.Free;
  end;
end;

{ The stored body of one event; Body '' = none. }
function BodyOf(const pBodies: TArray<TFrhBody>; const pField, pEvent: string): TFrhBody;
var
  VBody: TFrhBody;
begin
  Result := Default(TFrhBody);
  for VBody in pBodies do
    if SameText(VBody.Field, pField) and (VBody.Event = pEvent) then
      Exit(VBody);
end;

{ The persistent fields with the column each stands for (the rule of the DFM reader). }
function FieldsOf(const pDataset: TDfmrDataset; const pTable: string): TArray<TFrhField>;
var
  VSource: TDfmrSqlSource;
  VHasSql: Boolean;
  VField: TDfmrField;
  VOut: TFrhField;
  VTable, VReason: string;
begin
  Result := nil;
  VHasSql := (pDataset.TableName = '') and (pDataset.Sql <> '');
  if VHasSql then
    VSource := ReadSelectSource(pDataset.Sql);
  for VField in pDataset.Fields do
  begin
    VOut := Default(TFrhField);
    VOut.CompName := VField.CompName;
    VOut.IsCalc := VField.Kind in [frkCalc, frkInternalCalc];
    VOut.Column := UpperCase(Trim(VField.FieldName));
    if (VField.Kind = frkData) and VHasSql and (VSource.Reason = '')
      and not (SqlFieldColumn(VSource, VField.FieldName, VField.Origin, VTable, VOut.Column, VReason) and SameText(VTable, pTable)) then
      VOut.Column := '';
    Result := Result + [VOut];
  end;
end;

function ComponentsOf(const pFields: TArray<TFrhField>): TArray<string>;
var
  VField: TFrhField;
begin
  Result := nil;
  for VField in pFields do
    Result := Result + [VField.CompName];
end;

function HasRegion(const pText, pId: string): Boolean;
var
  VRegion: TDlfrRegion;
  VReason: string;
begin
  Result := FindDlfrRegion(pText, pId, VRegion, VReason) in [drsIntact, drsEdited];
end;

{ True when the unit holds the region as a volatile one (1.61). }
function HasVolatileRegion(const pText, pId: string): Boolean;
var
  VRegion: TDlfrRegion;
  VReason: string;
begin
  VRegion := Default(TDlfrRegion);
  var VState: TDlfrRegionState := FindDlfrRegion(pText, pId, VRegion, VReason); { fills VRegion first }
  Result := DlfrRegionUsable(VState, VRegion, True);
end;

{ What the handler already does by hand is left out of the fields; the rest is what the region assigns. }
procedure SplitHandCode(const pText, pFile: string; var pFields: TArray<TFrhField>; var pJob: TFrhJob; out pNotes: TArray<string>);
var
  VCode, VReason: string;
  VI: Integer;
begin
  pNotes := nil;
  for VI := 0 to High(pFields) do
    if (pFields[VI].Body <> '') and ExpandBody(pFields, pFields[VI].Body, VCode, VReason) then
      if HandlerHoldsCode(pText, pFile, pJob, VCode) then
      begin
        pNotes := pNotes + [pFields[VI].Column + SAME_BY_HAND];
        pFields[VI].Body := '';
      end
      else
        pJob.Assigns := pJob.Assigns + [pFields[VI].CompName];
end;

function PlaceFieldsOf(const pFields: TArray<TFrhField>): TArray<TFrPlaceField>;
var
  VField: TFrhField;
  VOut: TFrPlaceField;
begin
  Result := nil;
  for VField in pFields do
  begin
    VOut.Component := VField.CompName;
    VOut.FieldName := VField.Column;
    VOut.IsCalc := VField.IsCalc;
    Result := Result + [VOut];
  end;
end;

{ What PlaceCalcRegion needs; the fields the handler calculates by hand have no body any more. }
function PlaceJobOf(const pMethod, pDataset: string; const pFields: TArray<TFrhField>): TFrPlaceJob;
var
  VField: TFrhField;
  VBlock: TFrPlaceBlock;
  VCycle, VReason: string;
begin
  Result := Default(TFrPlaceJob);
  Result.Method := pMethod;
  Result.Dataset := pDataset;
  Result.Fields := PlaceFieldsOf(pFields);
  for VField in CalcFieldOrder(pFields, VCycle) do
    if ExpandBody(pFields, VField.Body, VBlock.Code, VReason) then
    begin
      VBlock.Component := VField.CompName;
      Result.Blocks := Result.Blocks + [VBlock];
    end;
end;

function WholeCalcProblem(const pFields: TArray<TFrhField>; const pDataset, pEvent, pBody: string): string;
var
  VCode: string;
begin
  Result := '';
  if SameText(pEvent, EVENT_CALC) and ExpandBody(pFields, pBody, VCode, Result) then
    Result := CalcCodeCycle(VCode, pDataset, PlaceFieldsOf(pFields));
end;

{ TFormPlan }

function NamedFieldsOf(const pDataset: TDfmrDataset): TArray<TFrhField>;
var
  VField: TDfmrField;
  VOut: TFrhField;
begin
  Result := nil;
  for VField in pDataset.Fields do
  begin
    VOut := Default(TFrhField);
    VOut.CompName := VField.CompName;
    VOut.Column := UpperCase(Trim(VField.FieldName));
    Result := Result + [VOut];
  end;
end;

{ A region the repository has no code for any more. }
procedure TFormPlan.ReportLeftover(const pRegionId: string);
begin
  if HasRegion(FPlan.OldText, pRegionId) then
    if Assigned(FOptions.Wanted) then
      Report(pRegionId, ExtractFileName(FPlan.FileName), fhsSkipped, NOT_WANTED)
    else
      Report(pRegionId, ExtractFileName(FPlan.FileName), fhsRefused, NOTHING_LEFT);
end;

constructor TFormPlan.Create(pRepo: TFDConnection; const pDfm, pUnit: string; pVolatile: Boolean; const pOptions: TFrhOptions);
begin
  inherited Create;
  FRepo := pRepo;
  FVolatile := pVolatile;
  FOptions := pOptions;
  FUses := TDictionary<string, Integer>.Create;
  FForm := LoadDfmForm(pDfm);
  FPlan.FileName := if pUnit = '' then ChangeFileExt(FForm.FileName, PAS_EXT) else ExpandFileName(pUnit);
  FPlan.OldText := if pOptions.UnitText = '' then LoadAsciiUnit(FPlan.FileName) else pOptions.UnitText;
  FPlan.NewText := FPlan.OldText;
  CountUses;
end;

destructor TFormPlan.Destroy;
begin
  FUses.Free;
  inherited;
end;

{ How many properties of the whole form name each handler: any event of any component counts. }
procedure TFormPlan.CountUses;
var
  VRow: TDfmPropertyRow;
  VUses: Integer;
begin
  for VRow in DfmRows(FForm.FileName, FForm.IsBinary) do
    if VRow.ValueKind = DFM_IDENT then
    begin
      if not FUses.TryGetValue(VRow.ValueText.ToUpper, VUses) then
        VUses := 0;
      FUses.AddOrSetValue(VRow.ValueText.ToUpper, VUses + 1);
    end;
end;

procedure TFormPlan.Report(const pRegionId, pTarget: string; pState: TFrhState; const pReason: string);
var
  VItem: TFrhItem;
begin
  VItem := Default(TFrhItem);
  VItem.RegionId := pRegionId;
  VItem.Target := pTarget;
  VItem.State := pState;
  VItem.Reason := pReason;
  FPlan.Items := FPlan.Items + [VItem];
end;

{ One handler for several events: the code of one field would run for the others too. }
function TFormPlan.Shared(const pRegionId, pHandler: string): Boolean;
begin
  Result := FUses[pHandler.ToUpper] > 1;
  if Result then
    Report(pRegionId, pHandler, fhsRefused, 'the DFM uses this handler for more than one event');
end;

procedure TFormPlan.Run(const pJob: TFrhJob; const pNotes: TArray<string>);
var
  VItem: TFrhItem;
begin
  if (FOptions.Regions <> nil) and not MatchText(pJob.RegionId, FOptions.Regions) then
    Exit;
  if FOptions.KeepHandCode and (pJob.Content <> '') and IsHandWritten(FPlan.NewText, FPlan.FileName, pJob) then
  begin
    Report(pJob.RegionId, pJob.Method, fhsRefused, HAND_WRITTEN);
    Exit;
  end;
  FPlan.NewText := ApplyHandlerJob(FPlan.NewText, FPlan.FileName, pJob, VItem);
  VItem.Notes := pNotes + VItem.Notes;
  FPlan.Items := FPlan.Items + [VItem];
end;

procedure TFormPlan.RunCalc(const pJob: TFrhJob; pFields: TArray<TFrhField>; pWanted: Integer);
var
  VJob: TFrhJob;
  VNotes: TArray<string>;
  VReason: string;
begin
  VJob := pJob;
  SplitHandCode(FPlan.OldText, FPlan.FileName, pFields, VJob, VNotes);
  if not CalcRegionContent(pFields, VJob.Content, VReason) then
    Report(VJob.RegionId, VJob.Method, fhsRefused, VReason)
  else if pWanted > 0 then
  begin
    VJob.Place := PlaceJobOf(VJob.Method, LeftStr(VJob.RegionId, Length(VJob.RegionId) - Length(EVENT_CALC) - 1), pFields);
    Run(VJob, VNotes);
  end
  else
    ReportLeftover(VJob.RegionId);
end;

procedure TFormPlan.PlanCalc(const pDataset: TDfmrDataset; pFields: TArray<TFrhField>; const pBodies: TArray<TFrhBody>);
var
  VBody: TFrhBody;
  VJob: TFrhJob;
  VI, VWanted: Integer;
begin
  VJob := Default(TFrhJob);
  VJob.RegionId := pDataset.Name + '.' + EVENT_CALC;
  VJob.Method := FForm.FormClass + '.' + pDataset.OnCalcFields;
  VJob.StdParams := [PARAM_DATASET];
  VJob.Volatile := FVolatile;
  if not FVolatile and HasVolatileRegion(FPlan.OldText, VJob.RegionId) then
  begin
    Report(VJob.RegionId, VJob.Method, fhsSkipped, VOLATILE_SKIP);
    Exit;
  end;
  VJob.Components := ComponentsOf(pFields);
  VWanted := 0;
  for VI := 0 to High(pFields) do
    for VBody in pBodies do
      if pFields[VI].IsCalc and (VBody.Event = EVENT_CALC) and SameText(VBody.Field, pFields[VI].Column) then
      begin
        pFields[VI].Body := VBody.Body;
        Inc(VWanted);
      end;
  if (VWanted > 0) and (pDataset.OnCalcFields = '') then
    Report(VJob.RegionId, pDataset.Name, fhsSkipped, 'the DFM assigns no OnCalcFields handler: assign one and run again');
  if (pDataset.OnCalcFields <> '') and not ((VWanted > 0) and Shared(VJob.RegionId, pDataset.OnCalcFields)) then
    RunCalc(VJob, pFields, VWanted);
end;

procedure TFormPlan.PlanEvent(const pFields: TArray<TFrhField>; const pField: TDfmrField; const pBody: TFrhBody);
var
  VEvent: TDfmrPair;
  VJob: TFrhJob;
  VHandler, VCode, VReason: string;
  VNotes: TArray<string>;
begin
  VHandler := '';
  for VEvent in pField.Events do
    if VEvent.Name = pBody.Event then
      VHandler := VEvent.Value;
  VJob := Default(TFrhJob);
  VJob.RegionId := pField.CompName + '.' + pBody.Event;
  VJob.Method := FForm.FormClass + '.' + VHandler;
  VJob.StdParams := FieldEventParams(pBody.Event).Split([',']);
  VJob.Components := ComponentsOf(pFields);
  VNotes := nil;
  if VHandler = '' then
    Report(VJob.RegionId, pField.CompName, fhsSkipped, 'the DFM assigns no ' + pBody.Event + ' handler: assign one and run again')
  else if Shared(VJob.RegionId, VHandler) then
    Exit
  else if not EventRegionContent(pFields, pBody.Body, VJob.Content, VReason) then
    Report(VJob.RegionId, VJob.Method, fhsRefused, VReason)
  else
  begin
    if ExpandBody(pFields, pBody.Body, VCode, VReason) and HandlerHoldsCode(FPlan.OldText, FPlan.FileName, VJob, VCode) then
    begin
      VNotes := [pField.CompName + SAME_BY_HAND];
      VJob.Content := '';
    end;
    Run(VJob, VNotes);
  end;
end;

{ 2.9: the region of one dataset event. It is brought up to date, or put into an empty handler; the code a person wrote
  stays alone, for a dataset event it is most often another code for the same table. }
procedure TFormPlan.PlanDatasetEvent(const pDataset: TDfmrDataset; const pFields: TArray<TFrhField>; const pRow: TFrDatasetEvent);
var
  VEvent: TDfmrPair;
  VJob: TFrhJob;
  VHandler, VCode, VReason: string;
begin
  VHandler := '';
  for VEvent in pDataset.Events do
    if SameText(VEvent.Name, pRow.Event) then
      VHandler := VEvent.Value;
  VJob := Default(TFrhJob);
  VJob.RegionId := pDataset.Name + '.' + pRow.Event;
  VJob.Method := FForm.FormClass + '.' + VHandler;
  VJob.StdParams := EventParamNames(DatasetEventParams(pRow.Event));
  VJob.Components := ComponentsOf(pFields);
  if VHandler = '' then
    Report(VJob.RegionId, pDataset.Name, fhsSkipped, 'the DFM assigns no ' + pRow.Event + ' handler: assign one and run again')
  else if Shared(VJob.RegionId, VHandler) then
    Exit
  else if ExpandBody(pFields, pRow.Code, VCode, VReason) and HandlerHoldsCode(FPlan.OldText, FPlan.FileName, VJob, VCode) then
    Run(VJob, [pDataset.Name + SAME_BY_HAND])
  else if IsHandWritten(FPlan.NewText, FPlan.FileName, VJob) then
    Report(VJob.RegionId, VJob.Method, if FOptions.KeepHandCode then fhsRefused else fhsSkipped, DATASET_HAND_WRITTEN)
  else if WholeCalcProblem(pFields, pDataset.Name, pRow.Event, pRow.Code) <> '' then
    Report(VJob.RegionId, VJob.Method, fhsRefused, WholeCalcProblem(pFields, pDataset.Name, pRow.Event, pRow.Code))
  else if not EventRegionContent(pFields, pRow.Code, VJob.Content, VReason) then
    Report(VJob.RegionId, VJob.Method, fhsRefused, VReason)
  else
    Run(VJob, nil);
end;

{ The regions of the events of a dataset; pTable '' = it has no single table. True = the whole OnCalcFields handler is one of
  them: the code of the calculated fields is part of it. }
function TFormPlan.PlanDatasetEvents(const pDataset: TDfmrDataset; const pTable: string): Boolean;
var
  VOwner: string;
  VFields: TArray<TFrhField>;
  VRow: TFrDatasetEvent;
  VEvent: TDfmrPair;
  VPlanned: TArray<string>;
begin
  VOwner := if Assigned(FOptions.DatasetOwner) then FOptions.DatasetOwner(pDataset.Name)
    else if pTable <> '' then pTable
    else DatasetHomeName(FForm.FormName, pDataset.Name);
  VFields := if SameText(VOwner, pTable) and not IsDatasetHome(pTable) then FieldsOf(pDataset, pTable) else NamedFieldsOf(pDataset);
  VPlanned := nil;
  if VOwner <> '' then
    for VRow in LoadDatasetEvents(FRepo, VOwner) do
      if not Assigned(FOptions.Wanted) or FOptions.Wanted(VRow.Owner, '', VRow.Event) then
      begin
        PlanDatasetEvent(pDataset, VFields, VRow);
        VPlanned := VPlanned + [VRow.Event];
      end;
  for VEvent in pDataset.Events do
    if (VEvent.Name <> EVENT_CALC) and not MatchText(VEvent.Name, VPlanned) then
      ReportLeftover(pDataset.Name + '.' + VEvent.Name);
  Result := MatchText(EVENT_CALC, VPlanned);
end;

procedure TFormPlan.PlanDataset(const pDataset: TDfmrDataset; const pTable, pUnresolved: string);
var
  VFields: TArray<TFrhField>;
  VBodies: TArray<TFrhBody>;
  VBody: TFrhBody;
  VEvent: string;
  VI: Integer;
  VHasWholeCalc: Boolean;
begin
  VHasWholeCalc := not FVolatile and PlanDatasetEvents(pDataset, pTable);
  if pTable = '' then
  begin
    Report(pDataset.Name, pDataset.Name, fhsSkipped, 'no table: ' + pUnresolved);
    Exit;
  end;
  VFields := FieldsOf(pDataset, pTable);
  VBodies := nil;
  for VBody in RepositoryBodies(FRepo, pTable) do
    if not Assigned(FOptions.Wanted) or FOptions.Wanted(pTable, VBody.Field, VBody.Event) then
      VBodies := VBodies + [VBody];
  if not VHasWholeCalc then
    PlanCalc(pDataset, Copy(VFields), VBodies);
  if FVolatile then
    Exit;
  for VI := 0 to High(VFields) do
    for VEvent in FIELD_EVENTS do
    begin
      VBody := BodyOf(VBodies, VFields[VI].Column, VEvent);
      if VBody.Body <> '' then
        PlanEvent(VFields, pDataset.Fields[VI], VBody)
      else
        ReportLeftover(pDataset.Fields[VI].CompName + '.' + VEvent);
    end;
end;

function TFormPlan.Execute(const pDatasets: TArray<string>): TFrhPlan;
var
  VReport: TDfmrDatasetReport;
  VDataset: TDfmrDataset;
  VSkip: Boolean;
begin
  for VReport in PlanDfmRead(FRepo, [FForm.FileName], if Length(pDatasets) = 1 then pDatasets[0] else '').Datasets do
    for VDataset in FForm.Datasets do
    begin
      VSkip := FVolatile and (VDataset.OnCalcFields = '') and (VReport.TableName = '');
      if SameText(VDataset.Name, VReport.Dataset) and ((pDatasets = nil) or MatchText(VDataset.Name, pDatasets)) and not VSkip then
        PlanDataset(VDataset, VReport.TableName, VReport.Unresolved);
    end;
  Result := FPlan;
end;

function PlanHandlers(pRepo: TFDConnection; const pDfm, pDataset: string): TFrhPlan;
var
  VPlan: TFormPlan;
begin
  VPlan := TFormPlan.Create(pRepo, pDfm, '', False, Default(TFrhOptions));
  try
    Result := VPlan.Execute(if pDataset = '' then nil else [pDataset]);
  finally
    VPlan.Free;
  end;
end;

function PlanHandlersWith(pRepo: TFDConnection; const pDfm: string; const pOptions: TFrhOptions): TFrhPlan;
var
  VPlan: TFormPlan;
begin
  VPlan := TFormPlan.Create(pRepo, pDfm, '', False, pOptions);
  try
    Result := VPlan.Execute(nil);
  finally
    VPlan.Free;
  end;
end;

function PlanVolatileCalc(pRepo: TFDConnection; const pDfm, pUnit: string; const pDatasets: TArray<string>): TFrhPlan;
var
  VPlan: TFormPlan;
begin
  VPlan := TFormPlan.Create(pRepo, pDfm, pUnit, True, Default(TFrhOptions));
  try
    Result := VPlan.Execute(pDatasets);
  finally
    VPlan.Free;
  end;
end;

end.
