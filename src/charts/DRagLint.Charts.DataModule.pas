unit DRagLint.Charts.DataModule;

{ drag-lint 1.67 -- lanes DATAMOD-1 / DATAMOD-2 (data-module tooling, slices D1 and D2): what a data module (or a
  form, or a class that owns its datasets in code) holds and who uses it, read from the index -- dfm_objects,
  dfm_properties, refs, string_literals, data_flows, type_ancestors, symbols, unit_uses. Nothing is parsed,
  nothing is extracted. The model behind `datamodule report` / `datamodule list` (DRagLint.CLI.DataModule), the
  chart datamodule-map (DRagLint.Charts.Q.DataModuleMap) and the D2 rules (DRagLint.V167.DataModule).

  Target: the root object name (dmMain), the class (TdmMain) or the unit / .dfm base name (DmMain), as the chart
  questions name a form (DRagLint.Charts.FormData.FindFormFile).

  What is gathered:
    components    every object below the root with its role: dataset, data source, field (a persistent field;
                  its dataset is the enclosing object), connection (class ending in Connection or Database),
                  transaction (ending in Transaction), update object (UpdateSQL, UpdateObject, SchemaAdapter), other.
    grouping      a component's Connection / Database / DatabaseName / SQLConnection value and its Transaction
                  value, as written; a dotted value (frmMain.IBD) is a component of ANOTHER module (external).
    per dataset   persistent fields, tables (FormData.TablesOf), the first SQL text, UpdateObject, MasterSource,
                  the .dfm events of the dataset and of its fields, and the code calls on it: Open / Post /
                  ApplyUpdates ... (refs kind call) whose receiver ends in the dataset's name and is either
                  <module>.<name> from any unit, or the bare name / Self.<name> inside the module's own unit.
    .dfm bindings the module's own .dfm naming a component bare (Connection = conn), every other .dfm naming one
                  through the module (DataSet = dmMain.qryCust: the reading of DRagLint.Query.DfmRefs for a root
                  target, done here once for all modules), and the module's own properties that name a component
                  of another module (links out).
    consumers     code: per unit, the lines that name the module instance (refs of the root name, the module's
                  own unit left out); .dfm: per .dfm, the properties that bind one of its components.
    code files    per component, the other units whose code names it through the module (dmMain.qryCust: a ref
                  of the component's name whose receiver ends in the root name) -- who uses that one dataset.
    unused        a data component (dataset, data source, connection, transaction, update object) that no code
                  reference names (by name, anywhere: a homonym counts as a use), no .dfm property binds and no
                  string literal spells (FindComponent('qryX')). A CANDIDATE list:
                  `with dmMain do qryX.Open` names qryX, so it is seen; a name built at run time is not.
    code-bound    the DataSet assignments in the module's own unit (dsX.DataSet := FViewModel.Mem, data_flows):
                  where a ViewModel-style unit binds its data in code instead of in the .dfm.
    declarations  the line of the root class and of each component's field in the module's unit (the anchors of
                  the D2 rules).

  Code holder (DATAMOD-2, owner Q1 default B): a unit or class with NO .dfm whose class fields are data components,
  at least one of them a dataset or data source (an ORM3 ViewModel: FMemTable: TFDMemTable; a class holding only a
  connection -- an ORM3 pipe client -- is none). Its components are those fields (role by type name, as for a .dfm
  object); code calls and DataSet assignments come from its own unit; its consumers are the units that list it in
  their uses clause; a field counts as used only by a reference in its OWN unit (a private field cannot be named
  anywhere else, and FMemTable is a name every ViewModel shares).

  TDataModuleModel shares the project-wide scans (code calls, name references, string literals, references of the
  module names, dotted .dfm values, DataSet assignments) between the reports it builds: `datamodule list`, the
  chart and the rules build every module through one model, so a scan runs once per run, not once per module. }

interface

uses
  System.Generics.Collections,
  DRagLint.Charts.Index, DRagLint.Charts.FormData, DRagLint.Query.DfmRefs;

type
  /// <summary>The role of one component of a data module.</summary>
  TDmRole = (dmrDataset, dmrDataSource, dmrField, dmrConnection, dmrTransaction, dmrUpdate, dmrOther);

  /// <summary>What a report describes: a data module (its .dfm root descends from TDataModule), a form (any other
  /// .dfm) or a holder built in code (no .dfm; see the unit header).</summary>
  TDmKind = (dmkDataModule, dmkForm, dmkCode);

  /// <summary>A code call on a dataset or connection (Open, Post, ApplyUpdates, ExecSQL ...).</summary>
  TDmCodeOp = record
    /// <summary>The method called.</summary>
    Op: string;
    /// <summary>The receiver as written (dmMain.qryCust).</summary>
    Receiver: string;
    /// <summary>Source path of the call.</summary>
    FilePath: string;
    /// <summary>1-based line of the call.</summary>
    Line: Integer;
  end;

  /// <summary>A .dfm event of a component (BeforePost = qryCustBeforePost).</summary>
  TDmEvent = record
    /// <summary>The object the event belongs to (the dataset or one of its fields).</summary>
    ObjectName: string;
    /// <summary>The event property.</summary>
    EventName: string;
    /// <summary>The handler the .dfm names.</summary>
    Handler: string;
  end;

  /// <summary>One component of the module with what the index says about it.</summary>
  /// <remarks>
  /// Obj belongs to the report's TFormDfm; the record never frees it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleReport.GroupKeys (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.TDataModuleReport.GroupMembers (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.TDataModuleReport.OfRole (DRagLint.Charts.DataModule.pas) ? (+15 more)</para>
  /// <para>Used in units: DRagLint.Charts.DataModule, DRagLint.Charts.Q.DataModuleMap, DRagLint.CLI.DataModule, DRagLint.Refactor.DmSplit, DRagLint.V167.DataModule</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDmComponent = record
    /// <summary>The .dfm object (for a code holder: one object per data field, built from the declaration).</summary>
    Obj: TFormObject;
    /// <summary>Its role.</summary>
    Role: TDmRole;
    /// <summary>Connection / Database / DatabaseName / SQLConnection value as written; '' when none.</summary>
    Connection: string;
    /// <summary>Transaction value as written; '' when none.</summary>
    Transaction: string;
    /// <summary>Tables a dataset reads (upper case).</summary>
    Tables: TArray<string>;
    /// <summary>Persistent fields below a dataset.</summary>
    FieldCount: Integer;
    /// <summary>The SQL text of a dataset, blanks collapsed, at most SQL_HEAD_MAX characters.</summary>
    SqlHead: string;
    /// <summary>UpdateObject value; '' when none.</summary>
    UpdateObject: string;
    /// <summary>MasterSource value; '' when none.</summary>
    MasterSource: string;
    /// <summary>Events of the component and, for a dataset, of its persistent fields.</summary>
    Events: TArray<TDmEvent>;
    /// <summary>Code calls on it.</summary>
    CodeOps: TArray<TDmCodeOp>;
    /// <summary>Properties of the module's own .dfm that name it bare.</summary>
    LocalBindings: TArray<TDfmBinding>;
    /// <summary>Properties of OTHER .dfm files that name it through the module.</summary>
    InboundBindings: TArray<TDfmBinding>;
    /// <summary>Code references by name, project-wide (a code holder: in its own unit only).</summary>
    CodeRefs: Integer;
    /// <summary>String literals (source code) equal to the name.</summary>
    StringRefs: Integer;
    /// <summary>1-based line of the component's field declaration in the module's unit; 0 when the unit declares
    /// none.</summary>
    DeclLine: Integer;
    /// <summary>Other units whose code names the component through the module (dmMain.qryCust), by path, each once.</summary>
    CodeFiles: TArray<string>;
    /// <summary>True for a data component nothing is seen to use (see the unit header).</summary>
    /// <returns>False for a field, an "other" component or anything with a use.</returns>
    function Unused: Boolean;
    /// <summary>True for a dataset, data source, connection, transaction or update object.</summary>
    /// <returns>False for a field or an "other" component.</returns>
    function IsDataComponent: Boolean;
  end;

  /// <summary>A unit or .dfm that uses the module, with its number of sites.</summary>
  TDmConsumer = record
    /// <summary>files.path.</summary>
    FilePath: string;
    /// <summary>Code: lines that name the module instance; .dfm: properties that bind one of its components.</summary>
    Sites: Integer;
  end;

  /// <summary>A code assignment of a DataSet in the module's own unit (dsX.DataSet := FViewModel.Mem).</summary>
  TDmCodeBinding = record
    /// <summary>The receiver of DataSet (the data source).</summary>
    Target: string;
    /// <summary>The source chain as written, dotted.</summary>
    Source: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
  end;

  /// <summary>Everything `datamodule report` prints about one module.</summary>
  /// <remarks>
  /// Owns its TFormDfm (and through it every TFormObject the components point at). Built by
  /// TDataModuleModel; read-only afterwards.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.FillComponents (DRagLint.Charts.DataModule.pas) ?, DRagLint.Charts.DataModule.TDataModuleModel.Build (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleModel.BuildCodeAt (DRagLint.Charts.DataModule.pas), DRagLint.Charts.DataModule.TDataModuleModel.LoadEvents (DRagLint.Charts.DataModule.pas) ? (+31 more)</para>
  /// <para>Used in units: DRagLint.Charts.DataModule, DRagLint.Charts.Q.DataModuleMap, DRagLint.CLI.DataModule, DRagLint.Refactor.DmSplit, DRagLint.Refactor.DmSplitApply, DRagLint.V167.DataModule</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataModuleReport = class
  private
    { set by TDataModuleModel (this unit) only }
    FDfm: TFormDfm;
    FKind: TDmKind;
    FUnitPath: string;
    FUnitFileId: Integer;
    FClassLine: Integer;
    FComponents: TArray<TDmComponent>;
    FCodeConsumers: TArray<TDmConsumer>;
    FDfmConsumers: TArray<TDmConsumer>;
    FLinksOut: TArray<TDfmBinding>;
    FCodeBindings: TArray<TDmCodeBinding>;
    function GetIsDataModule: Boolean;
  public
    /// <summary>Constructor: takes ownership of pDfm.</summary>
    /// <param name="pDfm">The module's .dfm (or the form built for a code holder); must not be nil.</param>
    constructor Create(pDfm: TFormDfm);
    /// <summary>Frees the .dfm.</summary>
    destructor Destroy; override;
    /// <summary>Components of one role, in .dfm order.</summary>
    /// <param name="pRole">The role.</param>
    /// <returns>Copies of the records (their Obj still belongs to this report).</returns>
    function OfRole(pRole: TDmRole): TArray<TDmComponent>;
    /// <summary>The distinct Connection values (or Transaction values) of the components, first seen first.</summary>
    /// <param name="pTransaction">True for Transaction values.</param>
    /// <returns>Values as written; '' is left out.</returns>
    function GroupKeys(pTransaction: Boolean): TArray<string>;
    /// <summary>The names of the components whose Connection (or Transaction) is pKey.</summary>
    /// <param name="pKey">A value of GroupKeys.</param>
    /// <param name="pTransaction">True to group by Transaction.</param>
    /// <returns>Component names in .dfm order.</returns>
    function GroupMembers(const pKey: string; pTransaction: Boolean): TArray<string>;
    /// <summary>The data components Unused says nothing uses.</summary>
    /// <returns>Copies of the records.</returns>
    function UnusedComponents: TArray<TDmComponent>;
    /// <summary>The module's .dfm (a code holder: the form built from its declarations; Path is the .pas).</summary>
    property Dfm: TFormDfm read FDfm;
    /// <summary>Data module, form or code holder.</summary>
    property Kind: TDmKind read FKind;
    /// <summary>True when the root class descends from TDataModule (type_ancestors, followed by name).</summary>
    property IsDataModule: Boolean read GetIsDataModule;
    /// <summary>The source unit beside the .dfm (same path, .pas); a code holder: its unit.</summary>
    property UnitPath: string read FUnitPath;
    /// <summary>files.id of the unit; 0 when the index does not hold it.</summary>
    property UnitFileId: Integer read FUnitFileId;
    /// <summary>1-based line of the root class declaration in the unit; 0 when the unit declares none.</summary>
    property ClassLine: Integer read FClassLine;
    /// <summary>Every component below the root, in .dfm order.</summary>
    property Components: TArray<TDmComponent> read FComponents;
    /// <summary>Units naming the module instance (the module's own unit left out), by path. A code holder: the
    /// units listing it in their uses clause.</summary>
    property CodeConsumers: TArray<TDmConsumer> read FCodeConsumers;
    /// <summary>Other .dfm files binding one of its components, by path.</summary>
    property DfmConsumers: TArray<TDmConsumer> read FDfmConsumers;
    /// <summary>Properties of the module's own .dfm that name a component of ANOTHER module.</summary>
    property LinksOut: TArray<TDfmBinding> read FLinksOut;
    /// <summary>DataSet assignments in the module's own unit.</summary>
    property CodeBindings: TArray<TDmCodeBinding> read FCodeBindings;
  end;

  /// <summary>A name reference with a receiver, kept for the code files of a component.</summary>
  TDmNameUse = record
    /// <summary>The receiver's last identifier, upper case (DMMAIN for dmMain.qryCust).</summary>
    Receiver: string;
    /// <summary>files.path of the reference.</summary>
    FilePath: string;
  end;

  /// <summary>Builds reports over one index, sharing the project-wide scans between them (see the unit header).</summary>
  /// <remarks>
  /// Does not own the index. Every scan is lazy and runs once per model. The reports it returns belong
  /// to the caller. Not thread-safe; one owning thread.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.DataModule.BuildDataModuleReport (DRagLint.Charts.DataModule.pas), DRagLint.CLI.DataModule.RunList (DRagLint.CLI.DataModule.pas), DRagLint.Refactor.DmSplitApply.TSplitBuilder.LoadPlan (DRagLint.Refactor.DmSplitApply.pas), DRagLint.V167.DataModule.DataModuleFindings (DRagLint.V167.DataModule.pas), DRagLint.V167.DataModule.TV167DataModuleRules.AddUnused (DRagLint.V167.DataModule.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Charts.DataModule, DRagLint.CLI.DataModule, DRagLint.Refactor.DmSplitApply, DRagLint.V167.DataModule</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDataModuleModel = class
  strict private
    FIndex: TChartsIndex;
    FDmClasses: TDictionary<string, Boolean>;
    FCodeOps: TDictionary<string, TArray<TDmCodeOp>>;
    FNameCounts: TDictionary<string, Integer>;
    FNameUses: TDictionary<string, TArray<TDmNameUse>>;
    FStringCounts: TDictionary<string, Integer>;
    FRootRefs: TDictionary<string, TArray<TDmConsumer>>;
    FDotted: TDictionary<string, TArray<TDfmBinding>>;
    FFlows: TDictionary<string, TArray<TDmCodeBinding>>;
    FDfmStems: TDictionary<string, Boolean>;
    procedure EnsureDmClasses;
    procedure EnsureCodeOps;
    procedure EnsureDotted;
    procedure EnsureFlows;
    procedure EnsureDfmStems;
    procedure PrimeNames(const pNames: TArray<string>);
    procedure PrimeRoots(const pRoots: TArray<string>);
    procedure LoadEvents(pReport: TDataModuleReport);
    procedure LoadOwnBindings(pReport: TDataModuleReport);
    procedure LoadInbound(pReport: TDataModuleReport);
    procedure LoadCodeOps(pReport: TDataModuleReport);
    procedure LoadNameCounts(pReport: TDataModuleReport);
    procedure LoadCodeConsumers(pReport: TDataModuleReport);
    procedure LoadUnitConsumers(pReport: TDataModuleReport);
    procedure LoadCodeBindings(pReport: TDataModuleReport);
    procedure LoadDeclarations(pReport: TDataModuleReport);
    function BuildCodeAt(pFileId: Integer; const pPath, pRootName, pClass: string): TDataModuleReport;
  public
    /// <summary>A model over an open index.</summary>
    /// <param name="pIndex">The project index, open read-only; not owned, must outlive the model.</param>
    constructor Create(pIndex: TChartsIndex);
    /// <summary>Frees the caches (never the index, never a report).</summary>
    destructor Destroy; override;
    /// <summary>True when the class descends from TDataModule (type_ancestors, followed by name).</summary>
    /// <param name="pClass">A class name; case-insensitive.</param>
    /// <returns>True for TDataModule itself too.</returns>
    function IsDataModuleClass(const pClass: string): Boolean;
    /// <summary>The .dfm files of the index whose root is (or is not) a data module, by path.</summary>
    /// <param name="pDataModules">True for data modules, False for every other .dfm (forms, frames).</param>
    /// <returns>files.id values.</returns>
    function DfmFileIds(pDataModules: Boolean): TArray<Integer>;
    /// <summary>Units with no .dfm that declare a class with data fields (code holders), by path.</summary>
    /// <returns>files.path values.</returns>
    function CodeHolderUnits: TArray<string>;
    /// <summary>Loads the name and module-name scans for many .dfm files at once (optional: Build loads what it
    /// misses one module at a time).</summary>
    /// <param name="pFileIds">files.id of .dfm files.</param>
    procedure Prime(const pFileIds: TArray<Integer>);
    /// <summary>The report of one .dfm.</summary>
    /// <param name="pFileId">files.id of a .dfm of the index.</param>
    /// <returns>A new report the caller frees; nil when the file has no object row.</returns>
    function Build(pFileId: Integer): TDataModuleReport;
    /// <summary>The report of a code holder: a class, or a unit (by base name or path) with no .dfm.</summary>
    /// <param name="pTarget">Class name, unit name or .pas path; case-insensitive.</param>
    /// <returns>A new report the caller frees; nil when no class or unit of that name owns a data field.</returns>
    function BuildCode(const pTarget: string): TDataModuleReport;
    /// <summary>A .dfm first (root name, class, base name), else a code holder.</summary>
    /// <param name="pTarget">As for BuildDataModuleReport.</param>
    /// <returns>A new report the caller frees; nil when neither matches.</returns>
    function Find(const pTarget: string): TDataModuleReport;
    /// <summary>The index the model reads.</summary>
    property Index: TChartsIndex read FIndex;
  end;

const
  /// <summary>Longest SqlHead kept.</summary>
  SQL_HEAD_MAX = 120;
  /// <summary>Role names as `datamodule report --json` writes them.</summary>
  DM_ROLE_NAMES: array[TDmRole] of string = ('dataset', 'datasource', 'field', 'connection', 'transaction', 'update',
    'other');
  /// <summary>Kind names as `datamodule report / list` write them.</summary>
  DM_KIND_NAMES: array[TDmKind] of string = ('data module', 'form', 'code');

/// <summary>Builds the report of one data module, form or code holder.</summary>
/// <param name="pIndex">The project index, open read-only; not owned.</param>
/// <param name="pTarget">Root object name, class, or unit / .dfm base name; case-insensitive. With no .dfm of that
/// name, a class or unit whose class fields are data components (a code holder).</param>
/// <returns>A new report the caller frees; nil when neither a .dfm nor a code holder matches pTarget.</returns>
/// <remarks>
/// Read-only. A few SELECTs over the whole project (refs, string_literals) -- seconds on a large index.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.DataModuleMap.TDataModuleMap.Run (DRagLint.Charts.Q.DataModuleMap.pas), DRagLint.CLI.DataModule.RunReport (DRagLint.CLI.DataModule.pas), DRagLint.CLI.DataModule.RunSplit (DRagLint.CLI.DataModule.pas)</para>
/// <para>Calls: DRagLint.Charts.DataModule.TDataModuleModel.Create, DRagLint.Charts.DataModule.TDataModuleModel.Find</para>
/// <para>Returns: Model.Find(pTarget)</para>
/// <seealso cref="DRagLint.Charts.DataModule.TDataModuleModel.Create"/>
/// <seealso cref="DRagLint.Charts.DataModule.TDataModuleModel.Find"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildDataModuleReport(pIndex: TChartsIndex; const pTarget: string): TDataModuleReport;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils;

const
  ANCESTOR_DATA_MODULE = 'TDataModule';
  NAME_SEP = '.';
  SELF_NAME = 'Self';
  CONNECTION_PROPS: array[0..3] of string = ('Connection', 'Database', 'DatabaseName', 'SQLConnection');
  PROP_TRANSACTION = 'Transaction';
  PROP_UPDATE_OBJECT = 'UpdateObject';
  PROP_MASTER = 'MasterSource';
  SQL_PROPS: array[0..3] of string = ('SQL.Strings', 'SelectSQL.Strings', 'SQL', 'SelectSQL');
  CONNECTION_SUFFIXES: array[0..1] of string = ('CONNECTION', 'DATABASE');
  TRANSACTION_SUFFIX = 'TRANSACTION';
  UPDATE_MARKS: array[0..2] of string = ('UPDATESQL', 'UPDATEOBJECT', 'SCHEMAADAPTER');
  { dataset / connection methods whose call sites the report lists }
  CODE_OPS: array[0..17] of string = ('Open', 'Close', 'Post', 'Edit', 'Insert', 'Append', 'Delete', 'Cancel',
    'ApplyUpdates', 'CommitUpdates', 'CancelUpdates', 'ExecSQL', 'Execute', 'Refresh', 'Prepare', 'StartTransaction',
    'Commit', 'Rollback');
  EVENT_PREFIXES: array[0..2] of string = ('On', 'Before', 'After');
  PROP_DATASET = 'DataSet';
  ELLIPSIS = '...';
  PAS_EXT = '.pas';
  { type-name tails a code holder's field must end in to be a data field candidate (RoleOf decides) }
  CODE_FIELD_TAILS: array[0..10] of string = ('QUERY', 'TABLE', 'DATASET', 'MEMTABLE', 'STOREDPROC', 'DATASOURCE',
    'CONNECTION', 'DATABASE', 'TRANSACTION', 'UPDATESQL', 'SCHEMAADAPTER');

{ TDmComponent }

function TDmComponent.IsDataComponent: Boolean;
begin
  Result:= Role in [dmrDataset, dmrDataSource, dmrConnection, dmrTransaction, dmrUpdate];
end;

function TDmComponent.Unused: Boolean;
begin
  Result:= IsDataComponent and (CodeRefs = 0) and (StringRefs = 0) and (Length(LocalBindings) = 0)
    and (Length(InboundBindings) = 0);
end;

{ TDataModuleReport }

constructor TDataModuleReport.Create(pDfm: TFormDfm);
begin
  inherited Create;
  FDfm:= pDfm;
end;

destructor TDataModuleReport.Destroy;
begin
  FDfm.Free;
  inherited;
end;

function TDataModuleReport.GetIsDataModule: Boolean;
begin
  Result:= FKind = dmkDataModule;
end;

function TDataModuleReport.OfRole(pRole: TDmRole): TArray<TDmComponent>;
begin
  Result:= nil;
  for var C: TDmComponent in Components do
    if C.Role = pRole then Result:= Result + [C];
end;

function TDataModuleReport.GroupKeys(pTransaction: Boolean): TArray<string>;
begin
  Result:= nil;
  for var C: TDmComponent in Components do
  begin
    var K: string:= if pTransaction then C.Transaction else C.Connection;
    if (K <> '') and (IndexText(K, Result) < 0) then Result:= Result + [K];
  end;
end;

function TDataModuleReport.GroupMembers(const pKey: string; pTransaction: Boolean): TArray<string>;
begin
  Result:= nil;
  for var C: TDmComponent in Components do
    if SameText(if pTransaction then C.Transaction else C.Connection, pKey) then Result:= Result + [C.Obj.Name];
end;

function TDataModuleReport.UnusedComponents: TArray<TDmComponent>;
begin
  Result:= nil;
  for var C: TDmComponent in Components do
    if C.Unused then Result:= Result + [C];
end;

{ helpers }

function EndsWithAny(const pText: string; const pSuffixes: array of string): Boolean;
begin
  var U: string:= UpperCase(pText);
  for var S: string in pSuffixes do
    if U.EndsWith(S) then Exit(True);
  Result:= False;
end;

function ContainsAny(const pText: string; const pMarks: array of string): Boolean;
begin
  var U: string:= UpperCase(pText);
  for var S: string in pMarks do
    if U.Contains(S) then Exit(True);
  Result:= False;
end;

function PathStem(const pPath: string): string;
begin
  Result:= UpperCase(TPath.ChangeExtension(pPath, ''));
end;

function SamePathStem(const pA, pB: string): Boolean;
begin
  Result:= PathStem(pA) = PathStem(pB);
end;

function LastIdent(const pText: string): string;
begin
  Result:= Copy(pText, LastDelimiter(NAME_SEP, pText) + 1, MaxInt);
end;

function FirstIdent(const pText: string): string;
begin
  var P: Integer:= Pos(NAME_SEP, pText);
  Result:= if P > 0 then Copy(pText, 1, P - 1) else pText;
end;

function PrefixOf(const pText: string): string;
begin
  var P: Integer:= LastDelimiter(NAME_SEP, pText);
  Result:= if P > 0 then Copy(pText, 1, P - 1) else '';
end;

function SqlList(const pItems: array of string): string;
begin
  var A: TArray<string>:= nil;
  for var S: string in pItems do A:= A + [S];
  Result:= TChartsIndex.SqlInList(A);
end;

function RoleOf(pDfm: TFormDfm; pObj: TFormObject): TDmRole;
begin
  if pDfm.IsField(pObj) then Result:= dmrField
  else if pDfm.IsDataSource(pObj) then Result:= dmrDataSource
  else if ContainsAny(pObj.ClsName, UPDATE_MARKS) then Result:= dmrUpdate
  else if EndsWithAny(pObj.ClsName, CONNECTION_SUFFIXES) then Result:= dmrConnection
  else if UpperCase(pObj.ClsName).EndsWith(TRANSACTION_SUFFIX) then Result:= dmrTransaction
  else if pDfm.IsDataset(pObj) then Result:= dmrDataset
  else Result:= dmrOther;
end;

function SqlHeadOf(pObj: TFormObject): string;
begin
  Result:= pObj.FirstValue(SQL_PROPS);
  while Result.Contains('  ') do Result:= Result.Replace('  ', ' ');
  Result:= Result.Trim;
  if Length(Result) > SQL_HEAD_MAX then Result:= Copy(Result, 1, SQL_HEAD_MAX - Length(ELLIPSIS)) + ELLIPSIS;
end;

function IndexOfComponent(const pComps: TArray<TDmComponent>; const pName: string): Integer;
begin
  for var I: Integer:= 0 to High(pComps) do
    if SameText(pComps[I].Obj.Name, pName) then Exit(I);
  Result:= -1;
end;

{ The component a field's event belongs to: the field's dataset, else the object itself. }
function EventOwnerIndex(const pComps: TArray<TDmComponent>; const pObject: string): Integer;
begin
  Result:= IndexOfComponent(pComps, pObject);
  if (Result >= 0) and (pComps[Result].Role = dmrField) then
  begin
    var Parent: Integer:= IndexOfComponent(pComps, pComps[Result].Obj.ParentName);
    if Parent >= 0 then Result:= Parent;
  end;
end;

procedure AddConsumerSite(var pList: TArray<TDmConsumer>; const pPath: string; pSites: Integer);
begin
  for var J: Integer:= 0 to High(pList) do
    if SameText(pList[J].FilePath, pPath) then
    begin
      Inc(pList[J].Sites, pSites);
      Exit;
    end;
  var C: TDmConsumer;
  C.FilePath:= pPath;
  C.Sites:= pSites;
  pList:= pList + [C];
end;

{ Every component of the report from its form objects (the root left out), with role, grouping, tables, SQL. }
procedure FillComponents(pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.FDfm;
  for var O: TFormObject in Dfm.Objects do
  begin
    if SameText(O.Name, Dfm.RootName) and (O.ParentName = '') then Continue;
    var C: TDmComponent:= Default(TDmComponent);
    C.Obj:= O;
    C.Role:= RoleOf(Dfm, O);
    C.Connection:= O.FirstValue(CONNECTION_PROPS);
    C.Transaction:= O.Value(PROP_TRANSACTION);
    C.UpdateObject:= O.Value(PROP_UPDATE_OBJECT);
    C.MasterSource:= O.Value(PROP_MASTER);
    if C.Role = dmrDataset then
    begin
      C.Tables:= Dfm.TablesOf(O);
      C.SqlHead:= SqlHeadOf(O);
    end;
    pReport.FComponents:= pReport.FComponents + [C];
  end;
  for var I: Integer:= 0 to High(pReport.FComponents) do
    if pReport.FComponents[I].Role = dmrField then
    begin
      var P: Integer:= IndexOfComponent(pReport.FComponents, pReport.FComponents[I].Obj.ParentName);
      if P >= 0 then Inc(pReport.FComponents[P].FieldCount);
    end;
end;

{ The upper-case names of pNames, each once, that pKnown does not hold yet. }
function NewKeys(const pNames: TArray<string>; const pKnown: TFunc<string, Boolean>): TArray<string>;
begin
  Result:= nil;
  for var N: string in pNames do
  begin
    var U: string:= UpperCase(N);
    if (U <> '') and not pKnown(U) and (IndexStr(U, Result) < 0) then Result:= Result + [U];
  end;
end;

{ TDataModuleModel }

constructor TDataModuleModel.Create(pIndex: TChartsIndex);
begin
  inherited Create;
  FIndex:= pIndex;
  FNameCounts:= TDictionary<string, Integer>.Create;
  FNameUses:= TDictionary<string, TArray<TDmNameUse>>.Create;
  FStringCounts:= TDictionary<string, Integer>.Create;
  FRootRefs:= TDictionary<string, TArray<TDmConsumer>>.Create;
end;

destructor TDataModuleModel.Destroy;
begin
  FDfmStems.Free;
  FFlows.Free;
  FDotted.Free;
  FRootRefs.Free;
  FStringCounts.Free;
  FNameUses.Free;
  FNameCounts.Free;
  FCodeOps.Free;
  FDmClasses.Free;
  inherited;
end;

{ The upper-case names of TDataModule and every class that descends from it (type_ancestors, followed by name). }
procedure TDataModuleModel.EnsureDmClasses;
begin
  if FDmClasses <> nil then Exit;
  FDmClasses:= TDictionary<string, Boolean>.Create;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('WITH RECURSIVE d(n) AS (SELECT ''' +
    UpperCase(ANCESTOR_DATA_MODULE) + ''' UNION SELECT UPPER(s.name) FROM type_ancestors ta ' +
    'JOIN symbols s ON s.id = ta.symbol_id JOIN d ON UPPER(ta.ancestor_name) = d.n WHERE s.kind = ''class'') ' +
    'SELECT n FROM d');
  try
    for var R: TIndexRow in Rows do FDmClasses.AddOrSetValue(R.S('n'), True);
  finally
    Rows.Free;
  end;
end;

function TDataModuleModel.IsDataModuleClass(const pClass: string): Boolean;
begin
  EnsureDmClasses;
  Result:= FDmClasses.ContainsKey(UpperCase(Trim(pClass)));
end;

procedure TDataModuleModel.EnsureDfmStems;
begin
  if FDfmStems <> nil then Exit;
  FDfmStems:= TDictionary<string, Boolean>.Create;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT DISTINCT f.path AS p FROM dfm_objects o JOIN files f ' +
    'ON f.id = o.file_id WHERE o.depth = 0');
  try
    for var R: TIndexRow in Rows do FDfmStems.AddOrSetValue(PathStem(R.S('p')), True);
  finally
    Rows.Free;
  end;
end;

function TDataModuleModel.DfmFileIds(pDataModules: Boolean): TArray<Integer>;
begin
  Result:= nil;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.file_id AS fid, o.class_name AS c FROM dfm_objects o ' +
    'JOIN files f ON f.id = o.file_id WHERE o.depth = 0 AND o.ordinal = (SELECT MIN(r.ordinal) FROM dfm_objects r ' +
    'WHERE r.file_id = o.file_id AND r.depth = 0) ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
      if IsDataModuleClass(R.S('c')) = pDataModules then Result:= Result + [R.I('fid')];
  finally
    Rows.Free;
  end;
end;

{ Every CODE_OPS call with a receiver, grouped by the receiver's last identifier (upper case). }
procedure TDataModuleModel.EnsureCodeOps;
begin
  if FCodeOps <> nil then Exit;
  FCodeOps:= TDictionary<string, TArray<TDmCodeOp>>.Create;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.path AS path, r.start_line AS ln, r.name_text AS op, ' +
    'r.receiver_text AS recv FROM refs r JOIN files f ON f.id = r.file_id WHERE ' + TChartsIndex.CallRefSql('r') + ' AND r.name_text IN (' +
    SqlList(CODE_OPS) + ') AND r.receiver_text IS NOT NULL AND r.receiver_text <> '''' ORDER BY f.path, r.start_line');
  try
    for var R: TIndexRow in Rows do
    begin
      var Op: TDmCodeOp;
      Op.Op:= R.S('op');
      Op.Receiver:= R.S('recv');
      Op.FilePath:= R.S('path');
      Op.Line:= R.I('ln');
      var Key: string:= UpperCase(LastIdent(Op.Receiver));
      var List: TArray<TDmCodeOp>;
      if not FCodeOps.TryGetValue(Key, List) then List:= nil;
      FCodeOps.AddOrSetValue(Key, List + [Op]);
    end;
  finally
    Rows.Free;
  end;
end;

{ Every dotted ident value of every .dfm (DataSet = dmMain.qryCust), grouped by its first segment (upper case). }
procedure TDataModuleModel.EnsureDotted;
begin
  if FDotted <> nil then Exit;
  FDotted:= TDictionary<string, TArray<TDfmBinding>>.Create;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.path AS path, p.start_line AS ln, p.start_col AS col, ' +
    'o.name AS obj, o.class_name AS cls, p.name AS prop, p.value_text AS val FROM dfm_properties p ' +
    'JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal JOIN files f ON f.id = p.file_id ' +
    'WHERE p.value_kind = ''ident'' AND INSTR(p.value_text, ''.'') > 0 ORDER BY f.path, p.start_line, p.start_col');
  try
    for var R: TIndexRow in Rows do
    begin
      var B: TDfmBinding:= Default(TDfmBinding);
      B.FilePath:= R.S('path');
      B.Line:= R.I('ln');
      B.Col:= R.I('col');
      B.ObjectName:= R.S('obj');
      B.ObjectClass:= R.S('cls');
      B.PropName:= R.S('prop');
      B.ValueText:= R.S('val');
      B.TargetName:= LastIdent(B.ValueText);
      var Key: string:= UpperCase(FirstIdent(B.ValueText));
      var List: TArray<TDfmBinding>;
      if not FDotted.TryGetValue(Key, List) then List:= nil;
      FDotted.AddOrSetValue(Key, List + [B]);
    end;
  finally
    Rows.Free;
  end;
end;

{ dsX.DataSet := <chain> (data_flows: one row per source identifier), merged per assignment, grouped by unit stem. }
procedure TDataModuleModel.EnsureFlows;
begin
  if FFlows <> nil then Exit;
  FFlows:= TDictionary<string, TArray<TDmCodeBinding>>.Create;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT d.dst_line AS ln, d.dst_receiver AS recv, ' +
    'd.src_name AS src, f.path AS path FROM data_flows d JOIN files f ON f.id = d.file_id ' +
    'WHERE d.dst_name = ''' + PROP_DATASET + ''' COLLATE NOCASE AND d.dst_receiver IS NOT NULL ' +
    'ORDER BY f.path, d.dst_line, d.dst_receiver, d.src_col');
  try
    for var R: TIndexRow in Rows do
    begin
      var Key: string:= PathStem(R.S('path'));
      var List: TArray<TDmCodeBinding>;
      if not FFlows.TryGetValue(Key, List) then List:= nil;
      var N: Integer:= High(List);
      if (N >= 0) and (List[N].Line = R.I('ln')) and SameText(List[N].Target, R.S('recv')) then
      begin
        if R.S('src') <> '' then
          List[N].Source:= List[N].Source + (if List[N].Source = '' then '' else NAME_SEP) + R.S('src');
      end
      else
      begin
        var B: TDmCodeBinding;
        B.Target:= R.S('recv');
        B.Source:= R.S('src');
        B.Line:= R.I('ln');
        List:= List + [B];
      end;
      FFlows.AddOrSetValue(Key, List);
    end;
  finally
    Rows.Free;
  end;
end;

{ Code references (with the receivers of those that have one) and string literals of names not loaded yet. }
procedure TDataModuleModel.PrimeNames(const pNames: TArray<string>);
begin
  var Missing: TArray<string>:= NewKeys(pNames, function(pKey: string): Boolean begin Result:= FNameCounts.ContainsKey(pKey); end);
  if Length(Missing) = 0 then Exit;
  for var U: string in Missing do
  begin
    FNameCounts.AddOrSetValue(U, 0);
    FStringCounts.AddOrSetValue(U, 0);
  end;
  var InList: string:= TChartsIndex.SqlInList(Missing);
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT UPPER(r.name_text) AS n, r.receiver_text AS recv, ' +
    'f.path AS path FROM refs r JOIN files f ON f.id = r.file_id WHERE UPPER(r.name_text) IN (' + InList + ')');
  try
    for var R: TIndexRow in Rows do
    begin
      var U: string:= R.S('n');
      var Count: Integer;
      if not FNameCounts.TryGetValue(U, Count) then Count:= 0;
      FNameCounts.AddOrSetValue(U, Count + 1);
      if R.S('recv') = '' then Continue;
      var Use: TDmNameUse;
      Use.Receiver:= UpperCase(LastIdent(R.S('recv')));
      Use.FilePath:= R.S('path');
      var List: TArray<TDmNameUse>;
      if not FNameUses.TryGetValue(U, List) then List:= nil;
      FNameUses.AddOrSetValue(U, List + [Use]);
    end;
  finally
    Rows.Free;
  end;
  Rows:= FIndex.Query('SELECT UPPER(t.text) AS n, COUNT(*) AS c FROM string_literals t WHERE t.source = ''pas'' ' +
    'AND t.kind NOT IN (''comment'', ''doc'') AND UPPER(t.text) IN (' + InList + ') GROUP BY UPPER(t.text)');
  try
    for var R: TIndexRow in Rows do FStringCounts.AddOrSetValue(R.S('n'), R.I('c'));
  finally
    Rows.Free;
  end;
end;

{ The files naming each module root (refs of the root name, type uses left out), roots not loaded yet. }
procedure TDataModuleModel.PrimeRoots(const pRoots: TArray<string>);
begin
  var Missing: TArray<string>:= NewKeys(pRoots, function(pKey: string): Boolean begin Result:= FRootRefs.ContainsKey(pKey); end);
  if Length(Missing) = 0 then Exit;
  for var U: string in Missing do FRootRefs.AddOrSetValue(U, nil);
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT UPPER(r.name_text) AS n, f.path AS path, ' +
    'COUNT(DISTINCT r.start_line) AS c FROM refs r JOIN files f ON f.id = r.file_id WHERE UPPER(r.name_text) IN (' +
    TChartsIndex.SqlInList(Missing) + ') AND r.kind <> ''type_use'' GROUP BY UPPER(r.name_text), f.path ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
    begin
      var C: TDmConsumer;
      C.FilePath:= R.S('path');
      C.Sites:= R.I('c');
      var List: TArray<TDmConsumer>;
      if not FRootRefs.TryGetValue(R.S('n'), List) then List:= nil;
      FRootRefs.AddOrSetValue(R.S('n'), List + [C]);
    end;
  finally
    Rows.Free;
  end;
end;

procedure TDataModuleModel.Prime(const pFileIds: TArray<Integer>);
begin
  if Length(pFileIds) = 0 then Exit;
  var Ids: string:= '';
  for var Id: Integer in pFileIds do Ids:= Ids + (if Ids = '' then '' else ',') + IntToStr(Id);
  var Names: TArray<string>:= nil;
  var Roots: TArray<string>:= nil;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.name AS n, o.depth AS d, o.class_name AS c ' +
    'FROM dfm_objects o WHERE o.file_id IN (' + Ids + ')');
  try
    for var R: TIndexRow in Rows do
      if R.I('d') = 0 then Roots:= Roots + [R.S('n')]
      else if not UpperCase(R.S('c')).EndsWith('FIELD') then Names:= Names + [R.S('n')];
  finally
    Rows.Free;
  end;
  PrimeNames(Names);
  PrimeRoots(Roots);
end;

procedure TDataModuleModel.LoadEvents(pReport: TDataModuleReport);
begin
  var Cond: string:= '';
  for var P: string in EVENT_PREFIXES do
    Cond:= Cond + (if Cond = '' then '' else ' OR ') + 'p.name LIKE ''' + P + '%''';
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.name AS obj, p.name AS ev, p.value_text AS h ' +
    'FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.file_id = ' + IntToStr(pReport.FDfm.FileId) + ' AND p.value_kind = ''ident'' AND p.depth = 0 AND (' +
    Cond + ') ORDER BY p.ordinal');
  try
    for var R: TIndexRow in Rows do
    begin
      var I: Integer:= EventOwnerIndex(pReport.FComponents, R.S('obj'));
      if I < 0 then Continue;
      var E: TDmEvent;
      E.ObjectName:= R.S('obj');
      E.EventName:= R.S('ev');
      E.Handler:= R.S('h');
      pReport.FComponents[I].Events:= pReport.FComponents[I].Events + [E];
    end;
  finally
    Rows.Free;
  end;
end;

{ The module's own ident properties: a bare value naming one of its components is a local binding, a dotted value
  whose prefix is not the module itself is a link out. }
procedure TDataModuleModel.LoadOwnBindings(pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.FDfm;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.name AS obj, o.class_name AS cls, p.name AS prop, ' +
    'p.value_text AS val, p.start_line AS ln, p.start_col AS col FROM dfm_properties p ' +
    'JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.file_id = ' + IntToStr(Dfm.FileId) + ' AND p.value_kind = ''ident'' ORDER BY p.start_line, p.start_col');
  try
    for var R: TIndexRow in Rows do
    begin
      var Value: string:= R.S('val');
      var Prefix: string:= PrefixOf(Value);
      var B: TDfmBinding:= Default(TDfmBinding);
      B.FilePath:= Dfm.Path;
      B.Line:= R.I('ln');
      B.Col:= R.I('col');
      B.ObjectName:= R.S('obj');
      B.ObjectClass:= R.S('cls');
      B.PropName:= R.S('prop');
      B.ValueText:= Value;
      B.TargetName:= LastIdent(Value);
      if Prefix = '' then
      begin
        var I: Integer:= IndexOfComponent(pReport.FComponents, Value);
        if I < 0 then Continue; { an enum value, a handler name }
        B.TargetDfm:= Dfm.Path;
        B.TargetRoot:= Dfm.RootName;
        pReport.FComponents[I].LocalBindings:= pReport.FComponents[I].LocalBindings + [B];
      end
      else if not SameText(Prefix, Dfm.RootName) then
      begin
        B.TargetRoot:= Prefix;
        B.CrossFile:= True;
        pReport.FLinksOut:= pReport.FLinksOut + [B];
      end;
    end;
  finally
    Rows.Free;
  end;
end;

{ Other .dfm files naming a component through the module (DataSet = dmMain.qryCust): every dotted value whose first
  segment is the root name, from another .dfm (DfmBindingsOf's root-target reading, for all modules at once). }
procedure TDataModuleModel.LoadInbound(pReport: TDataModuleReport);
begin
  EnsureDotted;
  var Dfm: TFormDfm:= pReport.FDfm;
  var Rows: TArray<TDfmBinding>;
  if not FDotted.TryGetValue(UpperCase(Dfm.RootName), Rows) then Exit;
  for var Row: TDfmBinding in Rows do
  begin
    if SameText(Row.FilePath, Dfm.Path) then Continue;
    var B: TDfmBinding:= Row;
    B.TargetDfm:= Dfm.Path;
    B.TargetRoot:= Dfm.RootName;
    B.CrossFile:= True;
    B.ViaRoot:= True;
    var I: Integer:= IndexOfComponent(pReport.FComponents, B.TargetName);
    if I >= 0 then pReport.FComponents[I].InboundBindings:= pReport.FComponents[I].InboundBindings + [B];
    AddConsumerSite(pReport.FDfmConsumers, B.FilePath, 1);
  end;
end;

{ Calls of CODE_OPS whose receiver names a component: <module>.<name> anywhere, bare / Self.<name> in the own unit. }
procedure TDataModuleModel.LoadCodeOps(pReport: TDataModuleReport);
begin
  EnsureCodeOps;
  var Dfm: TFormDfm:= pReport.FDfm;
  for var I: Integer:= 0 to High(pReport.FComponents) do
  begin
    var Ops: TArray<TDmCodeOp>;
    if not FCodeOps.TryGetValue(UpperCase(pReport.FComponents[I].Obj.Name), Ops) then Continue;
    for var Op: TDmCodeOp in Ops do
    begin
      var Prefix: string:= PrefixOf(Op.Receiver);
      var OwnUnit: Boolean:= SamePathStem(Op.FilePath, Dfm.Path);
      var Hit: Boolean:= ((pReport.FKind <> dmkCode) and SameText(LastIdent(Prefix), Dfm.RootName))
        or (OwnUnit and ((Prefix = '') or SameText(Prefix, SELF_NAME)));
      if Hit then pReport.FComponents[I].CodeOps:= pReport.FComponents[I].CodeOps + [Op];
    end;
  end;
end;

{ Code references and string literals by name, for the unused check (data components only); the code files of each
  component (references whose receiver ends in the root name, the own unit left out). A code holder counts the
  references in its own unit only. }
procedure TDataModuleModel.LoadNameCounts(pReport: TDataModuleReport);
begin
  var Names: TArray<string>:= nil;
  for var C: TDmComponent in pReport.FComponents do
    if C.IsDataComponent then Names:= Names + [UpperCase(C.Obj.Name)];
  if Length(Names) = 0 then Exit;
  if pReport.FKind = dmkCode then
  begin
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT UPPER(r.name_text) AS n, COUNT(*) AS c FROM refs r ' +
      'WHERE r.file_id = ' + IntToStr(pReport.FUnitFileId) + ' AND UPPER(r.name_text) IN (' +
      TChartsIndex.SqlInList(Names) + ') GROUP BY UPPER(r.name_text)');
    try
      { two classes of one unit may each declare a field of the same name (FMemTable): every one gets the count }
      for var R: TIndexRow in Rows do
        for var I: Integer:= 0 to High(pReport.FComponents) do
          if SameText(pReport.FComponents[I].Obj.Name, R.S('n')) then pReport.FComponents[I].CodeRefs:= R.I('c');
    finally
      Rows.Free;
    end;
    Exit;
  end;
  PrimeNames(Names);
  var Root: string:= UpperCase(pReport.FDfm.RootName);
  for var I: Integer:= 0 to High(pReport.FComponents) do
  begin
    if not pReport.FComponents[I].IsDataComponent then Continue;
    var U: string:= UpperCase(pReport.FComponents[I].Obj.Name);
    var Count: Integer;
    if FNameCounts.TryGetValue(U, Count) then pReport.FComponents[I].CodeRefs:= Count;
    if FStringCounts.TryGetValue(U, Count) then pReport.FComponents[I].StringRefs:= Count;
    var Uses_: TArray<TDmNameUse>;
    if not FNameUses.TryGetValue(U, Uses_) then Continue;
    for var Use: TDmNameUse in Uses_ do
      if (Use.Receiver = Root) and not SamePathStem(Use.FilePath, pReport.FDfm.Path)
        and (IndexText(Use.FilePath, pReport.FComponents[I].CodeFiles) < 0) then
        pReport.FComponents[I].CodeFiles:= pReport.FComponents[I].CodeFiles + [Use.FilePath];
  end;
end;

{ Units naming the module instance (refs of the root name), its own unit left out. }
procedure TDataModuleModel.LoadCodeConsumers(pReport: TDataModuleReport);
begin
  var Root: string:= UpperCase(pReport.FDfm.RootName);
  PrimeRoots([Root]);
  var List: TArray<TDmConsumer>;
  if not FRootRefs.TryGetValue(Root, List) then Exit;
  for var C: TDmConsumer in List do
    if not SamePathStem(C.FilePath, pReport.FDfm.Path) then pReport.FCodeConsumers:= pReport.FCodeConsumers + [C];
end;

{ A code holder's consumers: the units that list its unit in a uses clause (a program or package file lists every
  unit and is left out); sites = their references of the holder's class (at least the uses line). }
procedure TDataModuleModel.LoadUnitConsumers(pReport: TDataModuleReport);
begin
  var UnitName: string:= TPath.GetFileNameWithoutExtension(pReport.FUnitPath);
  var Cls: string:= pReport.FDfm.RootClass;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.path AS path, (SELECT COUNT(DISTINCT r.start_line) ' +
    'FROM refs r WHERE r.file_id = u.file_id AND r.name_text = ''' + TChartsIndex.SqlText(Cls) + ''' COLLATE NOCASE) AS c ' +
    'FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE u.unit_name = ''' + TChartsIndex.SqlText(UnitName) +
    ''' COLLATE NOCASE AND u.file_id <> ' + IntToStr(pReport.FUnitFileId) + ' AND LOWER(f.path) NOT LIKE ''%.dpr'' ' +
    'AND LOWER(f.path) NOT LIKE ''%.dpk'' GROUP BY f.path ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
    begin
      var C: TDmConsumer;
      C.FilePath:= R.S('path');
      C.Sites:= if R.I('c') > 0 then R.I('c') else 1;
      pReport.FCodeConsumers:= pReport.FCodeConsumers + [C];
    end;
  finally
    Rows.Free;
  end;
end;

procedure TDataModuleModel.LoadCodeBindings(pReport: TDataModuleReport);
begin
  EnsureFlows;
  var List: TArray<TDmCodeBinding>;
  if FFlows.TryGetValue(PathStem(pReport.FDfm.Path), List) then pReport.FCodeBindings:= List;
end;

{ The unit beside the .dfm: its files.id, the line of the root class and of each component's field. }
procedure TDataModuleModel.LoadDeclarations(pReport: TDataModuleReport);
begin
  if pReport.FUnitFileId = 0 then
  begin
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT id, path FROM files WHERE path = ''' +
      TChartsIndex.SqlText(pReport.FUnitPath) + ''' COLLATE NOCASE LIMIT 1');
    try
      if Rows.Count = 0 then Exit;
      pReport.FUnitFileId:= Rows[0].I('id');
      pReport.FUnitPath:= Rows[0].S('path');
    finally
      Rows.Free;
    end;
  end;
  if pReport.FDfm.RootClass = '' then Exit;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT s.kind AS k, s.name AS n, s.start_line AS ln FROM symbols s ' +
    'LEFT JOIN symbols c ON c.id = s.parent_id WHERE s.file_id = ' + IntToStr(pReport.FUnitFileId) + ' AND ((s.kind = ' +
    '''class'' AND s.name = ''' + TChartsIndex.SqlText(pReport.FDfm.RootClass) + ''' COLLATE NOCASE) OR (s.kind = ' +
    '''field'' AND c.name = ''' + TChartsIndex.SqlText(pReport.FDfm.RootClass) + ''' COLLATE NOCASE)) ' +
    'ORDER BY s.start_line');
  try
    for var R: TIndexRow in Rows do
      if R.S('k') = 'class' then
      begin
        if pReport.FClassLine = 0 then pReport.FClassLine:= R.I('ln');
      end
      else
      begin
        var I: Integer:= IndexOfComponent(pReport.FComponents, R.S('n'));
        if (I >= 0) and (pReport.FComponents[I].DeclLine = 0) then pReport.FComponents[I].DeclLine:= R.I('ln');
      end;
  finally
    Rows.Free;
  end;
end;

function TDataModuleModel.Build(pFileId: Integer): TDataModuleReport;
begin
  var Dfm: TFormDfm:= LoadFormDfm(FIndex, pFileId);
  if Dfm = nil then Exit(nil);
  Result:= TDataModuleReport.Create(Dfm);
  try
    Result.FUnitPath:= TPath.ChangeExtension(Dfm.Path, PAS_EXT);
    Result.FKind:= if IsDataModuleClass(Dfm.RootClass) then dmkDataModule else dmkForm;
    FillComponents(Result);
    LoadEvents(Result);
    LoadOwnBindings(Result);
    LoadInbound(Result);
    LoadCodeOps(Result);
    LoadNameCounts(Result);
    LoadCodeConsumers(Result);
    LoadCodeBindings(Result);
    LoadDeclarations(Result);
  except
    Result.Free;
    raise;
  end;
end;

{ A code holder in one unit: every class field whose type RoleOf calls a data component (pClass '' = every class
  of the unit). nil when there is none. }
function TDataModuleModel.BuildCodeAt(pFileId: Integer; const pPath, pRootName, pClass: string): TDataModuleReport;
begin
  Result:= nil;
  var Cond: string:= '';
  for var T: string in CODE_FIELD_TAILS do
    Cond:= Cond + (if Cond = '' then '' else ' OR ') + 'UPPER(s.signature) LIKE ''%' + T + '''';
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT s.name AS n, TRIM(s.signature) AS t, s.start_line AS ln, ' +
    'c.name AS cls, c.start_line AS cln FROM symbols s JOIN symbols c ON c.id = s.parent_id WHERE s.file_id = ' +
    IntToStr(pFileId) + ' AND s.kind = ''field'' AND c.kind = ''class''' +
    (if pClass <> '' then ' AND c.name = ''' + TChartsIndex.SqlText(pClass) + ''' COLLATE NOCASE' else '') +
    ' AND (' + Cond + ') ORDER BY s.start_line');
  var Objs: TObjectList<TFormObject>:= TObjectList<TFormObject>.Create(True);
  try
    var Classes: TArray<string>:= nil;
    var ClassLine: Integer:= 0;
    var HoldsData: Boolean:= False;
    { RoleOf asks the form only its class-name tests; an empty one answers them }
    var Probe: TFormDfm:= TFormDfm.Create;
    try
      for var R: TIndexRow in Rows do
      begin
        var O: TFormObject:= TFormObject.Create(Objs.Count, R.I('ln'), R.S('n'), R.S('t'), R.S('cls'));
        var Role: TDmRole:= RoleOf(Probe, O);
        if Role = dmrOther then
        begin
          O.Free;
          Continue;
        end;
        HoldsData:= HoldsData or (Role in [dmrDataset, dmrDataSource]);
        Objs.Add(O);
        if IndexText(R.S('cls'), Classes) < 0 then
        begin
          Classes:= Classes + [R.S('cls')];
          if ClassLine = 0 then ClassLine:= R.I('cln');
        end;
      end;
    finally
      Probe.Free;
    end;
    { a class holding only a connection (an ORM3 pipe client) is no data container }
    if not HoldsData then Exit;
    var One: Boolean:= Length(Classes) = 1;
    var Dfm: TFormDfm:= TFormDfm.CreateCode(pFileId, pPath, if One and (pClass <> '') then Classes[0] else pRootName,
      if One then Classes[0] else '');
    while Objs.Count > 0 do Dfm.Objects.Add(Objs.Extract(Objs[0]));
    Result:= TDataModuleReport.Create(Dfm);
    try
      Result.FKind:= dmkCode;
      Result.FUnitPath:= pPath;
      Result.FUnitFileId:= pFileId;
      Result.FClassLine:= ClassLine;
      FillComponents(Result);
      for var I: Integer:= 0 to High(Result.FComponents) do
        Result.FComponents[I].DeclLine:= Result.FComponents[I].Obj.Line;
      LoadCodeOps(Result);
      LoadNameCounts(Result);
      LoadUnitConsumers(Result);
      LoadCodeBindings(Result);
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    Objs.Free;
    Rows.Free;
  end;
end;

function TDataModuleModel.BuildCode(const pTarget: string): TDataModuleReport;
begin
  Result:= nil;
  var T: string:= Trim(pTarget);
  EnsureDfmStems;
  if T.Contains(PathDelim) then
  begin
    { a full unit path (datamodule list --all) }
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.id AS fid, f.path AS path FROM files f WHERE f.path = ''' +
      TChartsIndex.SqlText(T) + ''' COLLATE NOCASE LIMIT 1');
    try
      if (Rows.Count > 0) and not FDfmStems.ContainsKey(PathStem(Rows[0].S('path'))) then
        Result:= BuildCodeAt(Rows[0].I('fid'), Rows[0].S('path'), TPath.GetFileNameWithoutExtension(Rows[0].S('path')), '');
    finally
      Rows.Free;
    end;
    Exit;
  end;
  if SameText(TPath.GetExtension(T), PAS_EXT) then T:= TPath.GetFileNameWithoutExtension(T);
  if T = '' then Exit;
  { a class of that name }
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT s.name AS n, s.file_id AS fid, f.path AS path FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.kind = ''class'' AND s.name = ''' + TChartsIndex.SqlText(T) +
    ''' COLLATE NOCASE ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
    begin
      if FDfmStems.ContainsKey(PathStem(R.S('path'))) then Continue;
      Result:= BuildCodeAt(R.I('fid'), R.S('path'), R.S('n'), R.S('n'));
      if Result <> nil then Exit;
    end;
  finally
    Rows.Free;
  end;
  { a unit of that name }
  Rows:= FIndex.Query('SELECT f.id AS fid, f.path AS path FROM files f WHERE UPPER(f.path) LIKE ''%\' +
    TChartsIndex.SqlText(UpperCase(T) + UpperCase(PAS_EXT)) + ''' ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
    begin
      if FDfmStems.ContainsKey(PathStem(R.S('path'))) then Continue;
      Result:= BuildCodeAt(R.I('fid'), R.S('path'), TPath.GetFileNameWithoutExtension(R.S('path')), '');
      if Result <> nil then Exit;
    end;
  finally
    Rows.Free;
  end;
end;

function TDataModuleModel.CodeHolderUnits: TArray<string>;
begin
  Result:= nil;
  EnsureDfmStems;
  var Cond: string:= '';
  for var T: string in CODE_FIELD_TAILS do
    Cond:= Cond + (if Cond = '' then '' else ' OR ') + 'UPPER(s.signature) LIKE ''%' + T + '''';
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT DISTINCT f.path AS path FROM symbols s JOIN symbols c ' +
    'ON c.id = s.parent_id JOIN files f ON f.id = s.file_id WHERE s.kind = ''field'' AND c.kind = ''class'' AND (' +
    Cond + ') ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
      if not FDfmStems.ContainsKey(PathStem(R.S('path'))) then Result:= Result + [R.S('path')];
  finally
    Rows.Free;
  end;
end;

function TDataModuleModel.Find(const pTarget: string): TDataModuleReport;
begin
  var FileId: Integer:= FindFormFile(FIndex, pTarget);
  if FileId >= 0 then Exit(Build(FileId));
  Result:= BuildCode(pTarget);
end;

function BuildDataModuleReport(pIndex: TChartsIndex; const pTarget: string): TDataModuleReport;
begin
  var Model: TDataModuleModel:= TDataModuleModel.Create(pIndex);
  try
    Result:= Model.Find(pTarget);
  finally
    Model.Free;
  end;
end;

end.
