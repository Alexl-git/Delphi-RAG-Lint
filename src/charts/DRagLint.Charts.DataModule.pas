unit DRagLint.Charts.DataModule;

{ drag-lint 1.67 -- lane DATAMOD-1 (data-module tooling slice D1): what ONE data module (or form) holds and who
  uses it, read from the index -- dfm_objects, dfm_properties, refs, string_literals, data_flows, type_ancestors.
  Nothing is parsed, nothing is extracted. The model behind `datamodule report` (DRagLint.CLI.DataModule).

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
                  through the module (DataSet = dmMain.qryCust: DRagLint.Query.DfmRefs), and the module's own
                  properties that name a component of another module (links out).
    consumers     code: per unit, the lines that name the module instance (refs of the root name, the module's
                  own unit left out); .dfm: per .dfm, the properties that bind one of its components.
    unused        a data component (dataset, data source, connection, transaction, update object) that no code
                  reference names (by name, anywhere: a homonym counts as a use), no .dfm property binds and no
                  string literal spells (FindComponent('qryX')). A CANDIDATE list:
                  `with dmMain do qryX.Open` names qryX, so it is seen; a name built at run time is not.
    code-bound    the DataSet assignments in the module's own unit (dsX.DataSet := FViewModel.Mem, data_flows):
                  where a ViewModel-style unit binds its data in code instead of in the .dfm. }

interface

uses
  System.Generics.Collections, FireDAC.Comp.Client,
  DRagLint.Charts.Index, DRagLint.Charts.FormData, DRagLint.Query.DfmRefs;

type
  /// <summary>The role of one component of a data module.</summary>
  TDmRole = (dmrDataset, dmrDataSource, dmrField, dmrConnection, dmrTransaction, dmrUpdate, dmrOther);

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
  /// <remarks>Obj belongs to the report's TFormDfm; the record never frees it.</remarks>
  TDmComponent = record
    /// <summary>The .dfm object.</summary>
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
    /// <summary>Code references by name, project-wide.</summary>
    CodeRefs: Integer;
    /// <summary>String literals (source code) equal to the name.</summary>
    StringRefs: Integer;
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
  /// <remarks>Owns its TFormDfm (and through it every TFormObject the components point at). Built by
  /// BuildDataModuleReport; read-only afterwards.</remarks>
  TDataModuleReport = class
  private
    { set by BuildDataModuleReport (this unit) only }
    FDfm: TFormDfm;
    FIsDataModule: Boolean;
    FUnitPath: string;
    FComponents: TArray<TDmComponent>;
    FCodeConsumers: TArray<TDmConsumer>;
    FDfmConsumers: TArray<TDmConsumer>;
    FLinksOut: TArray<TDfmBinding>;
    FCodeBindings: TArray<TDmCodeBinding>;
  public
    /// <summary>Constructor: takes ownership of pDfm.</summary>
    /// <param name="pDfm">The module's .dfm; must not be nil.</param>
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
    /// <summary>The module's .dfm.</summary>
    property Dfm: TFormDfm read FDfm;
    /// <summary>True when the root class descends from TDataModule (type_ancestors, followed by name).</summary>
    property IsDataModule: Boolean read FIsDataModule;
    /// <summary>The source unit beside the .dfm (same path, .pas).</summary>
    property UnitPath: string read FUnitPath;
    /// <summary>Every component below the root, in .dfm order.</summary>
    property Components: TArray<TDmComponent> read FComponents;
    /// <summary>Units naming the module instance (the module's own unit left out), by path.</summary>
    property CodeConsumers: TArray<TDmConsumer> read FCodeConsumers;
    /// <summary>Other .dfm files binding one of its components, by path.</summary>
    property DfmConsumers: TArray<TDmConsumer> read FDfmConsumers;
    /// <summary>Properties of the module's own .dfm that name a component of ANOTHER module.</summary>
    property LinksOut: TArray<TDfmBinding> read FLinksOut;
    /// <summary>DataSet assignments in the module's own unit.</summary>
    property CodeBindings: TArray<TDmCodeBinding> read FCodeBindings;  end;

const
  /// <summary>Longest SqlHead kept.</summary>
  SQL_HEAD_MAX = 120;
  /// <summary>Role names as `datamodule report --json` writes them.</summary>
  DM_ROLE_NAMES: array[TDmRole] of string = ('dataset', 'datasource', 'field', 'connection', 'transaction', 'update',
    'other');

/// <summary>Builds the report of one data module or form.</summary>
/// <param name="pIndex">The project index, open read-only; not owned.</param>
/// <param name="pConn">A connection to the same index (for DRagLint.Query.DfmRefs); not owned.</param>
/// <param name="pTarget">Root object name, class, or unit / .dfm base name; case-insensitive.</param>
/// <returns>A new report the caller frees; nil when no .dfm of the index matches pTarget.</returns>
/// <remarks>Read-only. A few SELECTs over the whole project (refs, string_literals) -- seconds on a large index.</remarks>
function BuildDataModuleReport(pIndex: TChartsIndex; pConn: TFDConnection; const pTarget: string): TDataModuleReport;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils;

const
  ANCESTOR_DATA_MODULE = 'TDataModule';
  MAX_ANCESTOR_STEPS = 12;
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

function SamePathStem(const pA, pB: string): Boolean;
begin
  Result:= SameText(TPath.ChangeExtension(pA, ''), TPath.ChangeExtension(pB, ''));
end;

function LastIdent(const pText: string): string;
begin
  Result:= Copy(pText, LastDelimiter(NAME_SEP, pText) + 1, MaxInt);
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

{ The root class descends from TDataModule: type_ancestors, followed by class name. }
function DescendsFromDataModule(pIndex: TChartsIndex; const pClass: string): Boolean;
begin
  var Cls: string:= pClass;
  for var Step: Integer:= 1 to MAX_ANCESTOR_STEPS do
  begin
    if SameText(Cls, ANCESTOR_DATA_MODULE) then Exit(True);
    var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT ta.ancestor_name AS a FROM type_ancestors ta ' +
      'JOIN symbols s ON s.id = ta.symbol_id WHERE s.name = ''' + TChartsIndex.SqlText(Cls) + ''' COLLATE NOCASE ' +
      'AND s.kind = ''class'' ORDER BY ta.ordinal LIMIT 1');
    try
      if Rows.Count = 0 then Exit(False);
      Cls:= Rows[0].S('a');
    finally
      Rows.Free;
    end;
  end;
  Result:= False;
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

procedure LoadEvents(pIndex: TChartsIndex; pDfm: TFormDfm; var pComps: TArray<TDmComponent>);
begin
  var Cond: string:= '';
  for var P: string in EVENT_PREFIXES do
    Cond:= Cond + (if Cond = '' then '' else ' OR ') + 'p.name LIKE ''' + P + '%''';
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT o.name AS obj, p.name AS ev, p.value_text AS h ' +
    'FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal ' +
    'WHERE p.file_id = ' + IntToStr(pDfm.FileId) + ' AND p.value_kind = ''ident'' AND p.depth = 0 AND (' + Cond + ') ' +
    'ORDER BY p.ordinal');
  try
    for var R: TIndexRow in Rows do
    begin
      var I: Integer:= EventOwnerIndex(pComps, R.S('obj'));
      if I < 0 then Continue;
      var E: TDmEvent;
      E.ObjectName:= R.S('obj');
      E.EventName:= R.S('ev');
      E.Handler:= R.S('h');
      pComps[I].Events:= pComps[I].Events + [E];
    end;
  finally
    Rows.Free;
  end;
end;

{ The module's own ident properties: a bare value naming one of its components is a local binding, a dotted value
  whose prefix is not the module itself is a link out. }
procedure LoadOwnBindings(pIndex: TChartsIndex; pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.Dfm;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT o.name AS obj, o.class_name AS cls, p.name AS prop, ' +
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

{ Other .dfm files naming a component through the module (DataSet = dmMain.qryCust). }
procedure LoadInbound(pConn: TFDConnection; pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.Dfm;
  for var B: TDfmBinding in DfmBindingsOf(pConn, Dfm.RootName, [Dfm.Path]) do
  begin
    if not B.CrossFile then Continue;
    var I: Integer:= IndexOfComponent(pReport.FComponents, B.TargetName);
    if I >= 0 then pReport.FComponents[I].InboundBindings:= pReport.FComponents[I].InboundBindings + [B];
    var K: Integer:= -1;
    for var J: Integer:= 0 to High(pReport.FDfmConsumers) do
      if SameText(pReport.FDfmConsumers[J].FilePath, B.FilePath) then K:= J;
    if K < 0 then
    begin
      var C: TDmConsumer;
      C.FilePath:= B.FilePath;
      C.Sites:= 0;
      pReport.FDfmConsumers:= pReport.FDfmConsumers + [C];
      K:= High(pReport.FDfmConsumers);
    end;
    Inc(pReport.FDfmConsumers[K].Sites);
  end;
end;

{ Calls of CODE_OPS whose receiver names a component: <module>.<name> anywhere, bare / Self.<name> in the own unit. }
procedure LoadCodeOps(pIndex: TChartsIndex; pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.Dfm;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT f.path AS path, r.start_line AS ln, r.name_text AS op, ' +
    'r.receiver_text AS recv FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' AND r.name_text IN (' +
    SqlList(CODE_OPS) + ') AND r.receiver_text IS NOT NULL AND r.receiver_text <> '''' ORDER BY f.path, r.start_line');
  try
    for var R: TIndexRow in Rows do
    begin
      var Recv: string:= R.S('recv');
      var I: Integer:= IndexOfComponent(pReport.FComponents, LastIdent(Recv));
      if I < 0 then Continue;
      var Prefix: string:= PrefixOf(Recv);
      var OwnUnit: Boolean:= SamePathStem(R.S('path'), Dfm.Path);
      var Hit: Boolean:= SameText(LastIdent(Prefix), Dfm.RootName)
        or (OwnUnit and ((Prefix = '') or SameText(Prefix, SELF_NAME)));
      if not Hit then Continue;
      var Op: TDmCodeOp;
      Op.Op:= R.S('op');
      Op.Receiver:= Recv;
      Op.FilePath:= R.S('path');
      Op.Line:= R.I('ln');
      pReport.FComponents[I].CodeOps:= pReport.FComponents[I].CodeOps + [Op];
    end;
  finally
    Rows.Free;
  end;
end;

{ Code references and string literals by name, for the unused check (data components only). }
procedure LoadNameCounts(pIndex: TChartsIndex; pReport: TDataModuleReport);
begin
  var Names: TArray<string>:= nil;
  for var C: TDmComponent in pReport.FComponents do
    if C.IsDataComponent then Names:= Names + [UpperCase(C.Obj.Name)];
  if Length(Names) = 0 then Exit;
  var InList: string:= TChartsIndex.SqlInList(Names);
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT UPPER(r.name_text) AS n, COUNT(*) AS c FROM refs r ' +
    'WHERE UPPER(r.name_text) IN (' + InList + ') GROUP BY UPPER(r.name_text)');
  try
    for var R: TIndexRow in Rows do
    begin
      var I: Integer:= IndexOfComponent(pReport.FComponents, R.S('n'));
      if I >= 0 then pReport.FComponents[I].CodeRefs:= R.I('c');
    end;
  finally
    Rows.Free;
  end;
  Rows:= pIndex.Query('SELECT UPPER(t.text) AS n, COUNT(*) AS c FROM string_literals t WHERE t.source = ''pas'' ' +
    'AND t.kind = ''literal'' AND UPPER(t.text) IN (' + InList + ') GROUP BY UPPER(t.text)');
  try
    for var R: TIndexRow in Rows do
    begin
      var I: Integer:= IndexOfComponent(pReport.FComponents, R.S('n'));
      if I >= 0 then pReport.FComponents[I].StringRefs:= R.I('c');
    end;
  finally
    Rows.Free;
  end;
end;

{ Units naming the module instance (refs of the root name), its own unit left out. }
procedure LoadCodeConsumers(pIndex: TChartsIndex; pReport: TDataModuleReport);
begin
  var Dfm: TFormDfm:= pReport.Dfm;
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT f.path AS path, COUNT(DISTINCT r.start_line) AS c ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = ''' + TChartsIndex.SqlText(Dfm.RootName) +
    ''' COLLATE NOCASE AND r.kind <> ''type_use'' GROUP BY f.path ORDER BY f.path');
  try
    for var R: TIndexRow in Rows do
    begin
      if SamePathStem(R.S('path'), Dfm.Path) then Continue;
      var C: TDmConsumer;
      C.FilePath:= R.S('path');
      C.Sites:= R.I('c');
      pReport.FCodeConsumers:= pReport.FCodeConsumers + [C];
    end;
  finally
    Rows.Free;
  end;
end;

{ dsX.DataSet := <chain> in the module's own unit (data_flows: one row per source identifier). }
procedure LoadCodeBindings(pIndex: TChartsIndex; pReport: TDataModuleReport);
begin
  var Rows: TObjectList<TIndexRow>:= pIndex.Query('SELECT d.dst_line AS ln, d.dst_receiver AS recv, ' +
    'd.src_name AS src, d.src_col AS col, f.path AS path FROM data_flows d JOIN files f ON f.id = d.file_id ' +
    'WHERE d.dst_name = ''' + PROP_DATASET + ''' COLLATE NOCASE AND d.dst_receiver IS NOT NULL ' +
    'ORDER BY d.dst_line, d.dst_receiver, d.src_col');
  try
    for var R: TIndexRow in Rows do
    begin
      if not SamePathStem(R.S('path'), pReport.Dfm.Path) then Continue;
      var N: Integer:= High(pReport.FCodeBindings);
      if (N >= 0) and (pReport.FCodeBindings[N].Line = R.I('ln')) and SameText(pReport.FCodeBindings[N].Target, R.S('recv')) then
      begin
        if R.S('src') <> '' then
          pReport.FCodeBindings[N].Source:= pReport.FCodeBindings[N].Source +
            (if pReport.FCodeBindings[N].Source = '' then '' else NAME_SEP) + R.S('src');
        Continue;
      end;
      var B: TDmCodeBinding;
      B.Target:= R.S('recv');
      B.Source:= R.S('src');
      B.Line:= R.I('ln');
      pReport.FCodeBindings:= pReport.FCodeBindings + [B];
    end;
  finally
    Rows.Free;
  end;
end;

function BuildDataModuleReport(pIndex: TChartsIndex; pConn: TFDConnection; const pTarget: string): TDataModuleReport;
begin
  var FileId: Integer:= FindFormFile(pIndex, pTarget);
  if FileId < 0 then Exit(nil);
  var Dfm: TFormDfm:= LoadFormDfm(pIndex, FileId);
  if Dfm = nil then Exit(nil);
  Result:= TDataModuleReport.Create(Dfm);
  try
    Result.FUnitPath:= TPath.ChangeExtension(Dfm.Path, '.pas');
    Result.FIsDataModule:= DescendsFromDataModule(pIndex, Dfm.RootClass);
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
      Result.FComponents:= Result.FComponents + [C];
    end;
    for var I: Integer:= 0 to High(Result.FComponents) do
      if Result.FComponents[I].Role = dmrField then
      begin
        var P: Integer:= IndexOfComponent(Result.FComponents, Result.FComponents[I].Obj.ParentName);
        if P >= 0 then Inc(Result.FComponents[P].FieldCount);
      end;
    LoadEvents(pIndex, Dfm, Result.FComponents);
    LoadOwnBindings(pIndex, Result);
    LoadInbound(pConn, Result);
    LoadCodeOps(pIndex, Result);
    LoadNameCounts(pIndex, Result);
    LoadCodeConsumers(pIndex, Result);
    LoadCodeBindings(pIndex, Result);
  except
    Result.Free;
    raise;
  end;
end;

end.
