unit DRagLint.Refactor.DmSplit;

{ drag-lint 2.2 -- lane D04 (data modules track B): the PLAN engine of `datamodule split`. Never writes.

  Input: one data module as the DATAMOD-2 model reads it (DRagLint.Charts.DataModule.TDataModuleReport), turned into
  a plain record (TDmSplitInput) by DmSplitInputOf; the partition itself (DmSplitPlan) is pure: record in, plan out,
  no index, no file, no clock -- the same input gives the same plan, byte for byte.

  Partition (PLAN-220-DATAMODULES section 2):
    core        connections, transactions, update objects that two or more atoms name (or none), and every atom no
                other unit or .dfm uses: they stay in the original module; moved datasets point at <Orig>.<conn>.
    atoms       connected components of the module's internal links (a property of one component naming another
                bare: DataSource.DataSet, MasterSource, LookupDataSet, UpdateObject ...); a persistent field counts
                as its dataset; a link to a core component joins nothing. An atom never splits (master / detail,
                lookups, a data source and its dataset).
    signature   per atom, the consumers of its members: other units whose code names a member through the module
                (dmMain.qryCust) and other .dfm files that bind one (DataSet = dmMain.qryCust), by upper file stem
                (FrmA.pas and FrmA.dfm are one consumer).
    clustering  agglomerative: while two clusters have Jaccard(signature A, signature B) >= threshold, merge the
                most similar pair (signatures united); ties go to the pair whose smaller-named atoms come first
                (atom key = its smallest component name, case-insensitive). Threshold 0 merges everything (one
                part); a threshold above 1 merges nothing.
    parts       the clusters, numbered by key; each part is a proposed new module <Module>Part<N>.
    code        an event handler goes with the component it serves; a routine of the module's unit goes with the
                one part whose components it names (none: core). Core components may be named from anywhere.

  Refusals (code, subject): not-a-datamodule (module), inherited-module (module), single-part (module: fewer than
  two parts), shared-handler (handler serving components of two parts, core included), cross-part-code (routine
  naming a component of a part that is not its own home). A plan with a refusal still lists its parts, so the
  reader sees why; Ok is False.

  Slice 1 limits, re-checked by the apply engine (D08): calls between routines of two parts, with-statements and
  FindComponent strings are not seen here. }

interface

uses
  DRagLint.Charts.Index, DRagLint.Charts.DataModule;

const
  /// <summary>Default Jaccard threshold of the clustering.</summary>
  DMSPLIT_DEFAULT_THRESHOLD = 0.5;
  /// <summary>Refusal: the target is a form, a frame or a code holder, not a data module.</summary>
  DMSPLIT_REFUSE_NOT_DATAMODULE = 'not-a-datamodule';
  /// <summary>Refusal: the module's .dfm root is an inherited (or inline) object -- slice 1 splits base modules only.</summary>
  DMSPLIT_REFUSE_INHERITED = 'inherited-module';
  /// <summary>Refusal: the clustering gives fewer than two parts -- nothing to split.</summary>
  DMSPLIT_REFUSE_SINGLE_PART = 'single-part';
  /// <summary>Refusal: one event handler serves components of two parts (the core counts as a part).</summary>
  DMSPLIT_REFUSE_SHARED_HANDLER = 'shared-handler';
  /// <summary>Refusal: a routine of the module's unit names a component of a part that is not its home.</summary>
  DMSPLIT_REFUSE_CROSS_PART_CODE = 'cross-part-code';

type
  /// <summary>What a component is to the partition.</summary>
  TDmSplitKind = (dskData, dskField, dskConnection, dskTransaction, dskUpdate);

  /// <summary>One component of the module, as the partition needs it.</summary>
  TDmSplitComponent = record
    /// <summary>Component name as written in the .dfm.</summary>
    Name: string;
    /// <summary>Its class.</summary>
    ClsName: string;
    /// <summary>Its kind (a dataset, data source or other component is dskData).</summary>
    Kind: TDmSplitKind;
    /// <summary>For a persistent field: its dataset; '' otherwise.</summary>
    Parent: string;
    /// <summary>Components of the same module its own properties name bare (DataSet = qryCust), each once.</summary>
    Links: TArray<string>;
    /// <summary>Upper file stems of the other units and .dfm files that use it through the module, each once.</summary>
    Consumers: TArray<string>;
    /// <summary>Event handlers its .dfm events (and, for a dataset, its fields' events) name, each once.</summary>
    Handlers: TArray<string>;
  end;

  /// <summary>One routine of the module's unit and the components its body names.</summary>
  TDmSplitRoutine = record
    /// <summary>Routine name (symbols.name: qryCustBeforePost, RefreshBoth).</summary>
    Name: string;
    /// <summary>1-based line of the routine in the unit.</summary>
    Line: Integer;
    /// <summary>Component names its body references, each once.</summary>
    Touches: TArray<string>;
  end;

  /// <summary>Everything DmSplitPlan reads: one module, independent of the index.</summary>
  TDmSplitInput = record
    /// <summary>The module's root name (dmMain).</summary>
    Module: string;
    /// <summary>Its class (TdmMain).</summary>
    ModuleClass: string;
    /// <summary>The module's unit (.pas path).</summary>
    UnitPath: string;
    /// <summary>True when the .dfm root descends from TDataModule.</summary>
    IsDataModule: Boolean;
    /// <summary>True when the .dfm root is written `inherited` or `inline`.</summary>
    IsInherited: Boolean;
    /// <summary>Every component below the root.</summary>
    Components: TArray<TDmSplitComponent>;
    /// <summary>Routines of the unit that name at least one component.</summary>
    Routines: TArray<TDmSplitRoutine>;
  end;

  /// <summary>One proposed new module.</summary>
  TDmSplitPart = record
    /// <summary>1-based part number (order of the part's smallest component name).</summary>
    Index: Integer;
    /// <summary>Proposed module name: &lt;Module&gt;Part&lt;Index&gt;.</summary>
    Name: string;
    /// <summary>Its components, fields included, sorted case-insensitively.</summary>
    Components: TArray<string>;
    /// <summary>Its consumer signature (upper file stems, sorted).</summary>
    Consumers: TArray<string>;
    /// <summary>Event handlers that move with it, sorted.</summary>
    Handlers: TArray<string>;
    /// <summary>Other routines that move with it (they name only its components and the core), sorted.</summary>
    Routines: TArray<string>;
  end;

  /// <summary>Why the module cannot be split as planned.</summary>
  TDmSplitRefusal = record
    /// <summary>One of the DMSPLIT_REFUSE_* codes.</summary>
    Code: string;
    /// <summary>What it is about: the module, the handler or the routine.</summary>
    Subject: string;
    /// <summary>1-based line in the unit (a routine); 0 when none.</summary>
    Line: Integer;
    /// <summary>One line naming the parts and components involved.</summary>
    Detail: string;
  end;

  /// <summary>The plan of one split: core, parts, refusals.</summary>
  /// <remarks>A value record; DmSplitPlan fills it, nothing else changes it. Ok is the only test of success.</remarks>
  TDmSplitPlan = record
    /// <summary>Module root name.</summary>
    Module: string;
    /// <summary>Module class.</summary>
    ModuleClass: string;
    /// <summary>Module unit path.</summary>
    UnitPath: string;
    /// <summary>The threshold the plan was made with.</summary>
    Threshold: Double;
    /// <summary>Components that stay in the original module, sorted case-insensitively.</summary>
    Core: TArray<string>;
    /// <summary>Handlers and routines that stay in the original module, sorted.</summary>
    CoreCode: TArray<string>;
    /// <summary>The proposed new modules.</summary>
    Parts: TArray<TDmSplitPart>;
    /// <summary>Refusals, sorted by code, then subject.</summary>
    Refusals: TArray<TDmSplitRefusal>;
    /// <summary>True when the plan has at least two parts and no refusal.</summary>
    /// <returns>False when Refusals is not empty.</returns>
    function Ok: Boolean;
    /// <summary>The part a component goes to.</summary>
    /// <param name="pComponent">Component name; case-insensitive.</param>
    /// <returns>The part's Index; 0 for the core; -1 when the plan does not know the name.</returns>
    function PartOf(const pComponent: string): Integer;
    /// <summary>The plan as text, one fact per line, LF line ends; the same plan gives the same bytes.</summary>
    /// <returns>Header, core, one block per part, one line per refusal.</returns>
    function ToText: string;
  end;

/// <summary>Partitions one data module (pure: no index, no file).</summary>
/// <param name="pInput">The module; see TDmSplitInput.</param>
/// <param name="pThreshold">Jaccard threshold, 0..1 (DMSPLIT_DEFAULT_THRESHOLD); above 1 merges nothing.</param>
/// <returns>The plan; Ok is False when a refusal applies (see the unit header).</returns>
/// <remarks>Deterministic: the order of pInput.Components and pInput.Routines does not change the result.</remarks>
function DmSplitPlan(const pInput: TDmSplitInput; pThreshold: Double): TDmSplitPlan;

/// <summary>Jaccard similarity of two sets of strings (case-insensitive).</summary>
/// <param name="pA">First set; duplicates are ignored.</param>
/// <param name="pB">Second set.</param>
/// <returns>|A and B| / |A or B|; 0 when both are empty.</returns>
function DmSplitJaccard(const pA, pB: TArray<string>): Double;

/// <summary>The partition input of one report of the DATAMOD-2 model, plus two facts the report does not carry: the
/// .dfm root's object kind and the routines of the module's unit that name its components (refs.enclosing_symbol_id).</summary>
/// <param name="pIndex">The index the report was built from; open, read-only, not owned.</param>
/// <param name="pReport">A report of TDataModuleModel; not owned, must not be nil.</param>
/// <returns>The input record (Components in .dfm order, Routines by line).</returns>
/// <exception cref="EChartsIndex">Raised when a query of the index fails.</exception>
function DmSplitInputOf(pIndex: TChartsIndex; pReport: TDataModuleReport): TDmSplitInput;

implementation

uses
  System.SysUtils, System.IOUtils, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Charts.FormData, DRagLint.Query.DfmRefs;

{ ---- TDmSplitPlan ---- }

function TDmSplitPlan.Ok: Boolean;
begin
  Result:= (Length(Refusals) = 0) and (Length(Parts) >= 2);
end;

function TDmSplitPlan.PartOf(const pComponent: string): Integer;
begin
  for var S: string in Core do
    if SameText(S, pComponent) then Exit(0);
  for var P: TDmSplitPart in Parts do
    for var S: string in P.Components do
      if SameText(S, pComponent) then Exit(P.Index);
  Result:= -1;
end;

function TDmSplitPlan.ToText: string;
begin
  Result:= '';
end;

{ ---- the partition ---- }

function DmSplitJaccard(const pA, pB: TArray<string>): Double;
begin
  Result:= 0;
end;

function DmSplitPlan(const pInput: TDmSplitInput; pThreshold: Double): TDmSplitPlan;
begin
  Result:= Default(TDmSplitPlan);
  Result.Module:= pInput.Module;
  Result.ModuleClass:= pInput.ModuleClass;
  Result.UnitPath:= pInput.UnitPath;
  Result.Threshold:= pThreshold;
end;

{ ---- the adapter ---- }

function DmSplitInputOf(pIndex: TChartsIndex; pReport: TDataModuleReport): TDmSplitInput;
begin
  Result:= Default(TDmSplitInput);
  Result.Module:= pReport.Dfm.RootName;
  Result.ModuleClass:= pReport.Dfm.RootClass;
  Result.UnitPath:= pReport.UnitPath;
  Result.IsDataModule:= pReport.Kind = dmkDataModule;
end;

end.
