unit DRagLint.V210.ThreadRules;

{ 2.1 thread rules (category concurrency; every rule needs --db). Which code runs on a worker thread: DRagLint.V210.ThreadCode.

  thread-execute-called-directly (CWE-572): X.Execute where X is a TThread. The body runs on the caller's thread; no thread starts.
  com-in-thread-without-coinitialize (CWE-665): a thread body creates a COM object (CreateOleObject, CreateComObject,
    CoCreateInstance, a type library's CoXxx.Create, an ADO component, the default MSXML document) and nothing it reaches calls
    CoInitialize / CoInitializeEx / OleInitialize. An initialising call in the thread's constructor does not count: it runs on
    the creating thread. Silent when the body names a routine or class of the project that initialises COM, when the project sets
    InitializeCOM of a task pool (tasks), or chooses its own DOM vendor (XML).
  shared-database-component-in-thread (CWE-362): a thread body uses a connection or dataset (TCustomConnection, TDataSet) of a
    data module or form that is reached through a unit-level variable, `DM.Conn`. FireDAC and the other VCL data layers allow
    one thread at a time per connection, its datasets included. Silent under a lock, for a module the body creates itself, for
    settings a thread reads to open its own connection (Params, ConnectionDefName, ..) and for `Assigned` / `= nil` tests.

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: Execute of a thread object called like a plain method.</summary>
  RULE_EXECUTE_DIRECT = 'thread-execute-called-directly';
  /// <summary>Rule id: a COM object created on a worker thread that never initialised COM.</summary>
  RULE_COM_INIT = 'com-in-thread-without-coinitialize';
  /// <summary>Rule id: a connection or dataset of a global data module used on a worker thread.</summary>
  RULE_SHARED_DB = 'shared-database-component-in-thread';

type
  /// <summary>Checker entry points of the 2.1 thread rules; called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. A method that has nothing to check returns nil.</remarks>
  TV210ThreadRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>Called once at start-up; touches no file and no store.</remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one .pas with the rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store nil means no finding.</param>
    /// <returns>Findings; nil when none, without an index or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , TreeSitter
  , FireDAC.Stan.Param
  , FireDAC.Comp.Client
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V151.THRB.Support
  , DRagLint.V210.ThreadCode
  ;

const
  CATEGORY = 'concurrency';
  SEVERITY = 'warning';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_ARGS = 'args';
  CLASS_THREAD = 'tthread';
  NAME_EXECUTE = 'execute';

  NAME_CREATE = 'create';
  P_NAME = 'n';
  { refs.name_text has a NOCASE index }
  SQL_NAMED = 'SELECT 1 FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :n COLLATE NOCASE ' +
    'AND f.path NOT LIKE ''%\Embarcadero\Studio\%'' LIMIT 1';
  SQL_INIT_OWNERS =
    'SELECT DISTINCT LOWER(s.name), LOWER(COALESCE(c.name, '''')) FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'LEFT JOIN symbols c ON c.id = s.parent_id AND c.kind = ''class'' ' +
    'WHERE r.name_text = :n COLLATE NOCASE AND r.kind = ''call''';

  COM_INIT: array[0..2] of string = ('coinitialize', 'coinitializeex', 'oleinitialize');
  COM_CALLS: array[0..5] of string = ('createoleobject', 'getactiveoleobject', 'createcomobject', 'cocreateinstance',
    'cocreateinstanceex', 'cogetclassobject');
  XML_CALLS: array[0..2] of string = ('loadxmldocument', 'loadxmldata', 'newxmldocument');
  XML_CLASS = 'txmldocument';
  ADO_CLASSES: array[0..6] of string = ('tadoconnection', 'tadocommand', 'tcustomadodataset', 'tadoquery', 'tadodataset',
    'tadotable', 'tadostoredproc');
  DOM_VENDOR: array[0..1] of string = ('defaultdomvendor', 'domvendor');
  NAME_INIT_COM_POOL = 'initializecom';
  COCLASS_PREFIX = 'co';
  COCLASS_REMOTE = 'CreateRemote';  { only a type library import gives a class this method }

  N_ASSIGN = 'assignment';
  N_BINARY = 'exprBinary';
  N_ARGS = 'exprArgs';
  NAME_ASSIGNED = 'assigned';
  { the two ancestors, then the usual components by name: their ancestry is known only with a library index }
  DB_CLASSES: array[0..14] of string = ('tcustomconnection', 'tdataset', 'tfdcustomcommand', 'tfdconnection', 'tfdquery',
    'tfdtable', 'tfdstoredproc', 'tfdcommand', 'tfdmemtable', 'tadoconnection', 'tadoquery', 'tadodataset', 'tsqlconnection',
    'tsqlquery', 'tclientdataset');
  MODULE_CLASSES: array[0..2] of string = ('tdatamodule', 'tcustomform', 'tcustomframe');
  { what a thread reads to set up its own connection, and plain state }
  DB_READ_ONLY: array[0..9] of string = ('params', 'connectiondefname', 'drivername', 'connectionstring', 'connectionname',
    'name', 'tag', 'classname', 'connected', 'active');

  MSG_SHARED_DB = '%s belongs to the global module %s and is used on a worker thread (%s): a connection and its datasets can ' +
    'serve one thread at a time, so this races with the main thread and every other thread (CWE-362). Give the thread its own ' +
    'connection and query (FireDAC: ConnectionDefName of a pooled definition)';

  MSG_COM = '%s creates a COM object on a worker thread (%s), and nothing on the way there calls CoInitialize: COM is ' +
    'initialised per thread, so the call fails with "CoInitialize has not been called" (CWE-665). Call CoInitializeEx at the ' +
    'start of the thread code and CoUninitialize in its finally%s';
  MSG_COM_TASK = ', or set InitializeCOM of the thread pool';

  MSG_EXECUTE = '%s.Execute runs the thread''s code here, on the calling thread: no thread is started, and the caller waits ' +
    'until it ends (CWE-572); call %0:s.Start';

type
  { The checks over one unit. }
  TThreadChecks = class
  strict private
    FPath: string;
    FCode: TThreadCode;
    FOut: TList<TLintFinding>;
    FStore: ISymbolStore;
    FLibStore: ISymbolStore;
    FInitOwners: TStringList;  // lower-case routine and class names of the project that initialise COM; nil until asked
    function NamedInProject(const AName: string): Boolean;
    function HasOwnRoutine(const AName: string): Boolean;
    function InitOwners: TStringList;
    function IsCoClass(const AName: string): Boolean;
    function CreatesCom(const ANode: TTSNode; out AWhat: string): Boolean;
    function IsGlobalModule(const ANode: TTSNode; const APart: TThreadPart): Boolean;
    function CreatedIn(const ABody: TThreadBody; const AName: string): Boolean;
    function IsHarmlessUse(const ANode: TTSNode): Boolean;
    function InitialisesCom(const ABody: TThreadBody): Boolean;
    procedure Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
  public
    constructor Create(const ACtx: TV151FileCtx);
    destructor Destroy; override;
    procedure ExecuteDirect;
    procedure ComWithoutInit;
    procedure SharedDatabase;
    function Findings: TArray<TLintFinding>;
  end;

{ The part after the last dot of a called expression's node; a null node when it has no dot. }
function Receiver(const ANode: TTSNode): TTSNode;
begin
  var LEntity: TTSNode:= if ANode.NodeType = N_CALL then ANode.ChildByField(F_ENTITY) else ANode;
  Result:= if (not LEntity.IsNull) and (LEntity.NodeType = N_DOT) then LEntity.ChildByField(F_LHS) else Default(TTSNode);
end;

{ The number of arguments of a call node. }
function ArgCount(const ANode: TTSNode): Integer;
begin
  Result:= 0;
  if ANode.NodeType <> N_CALL then Exit;
  var LArgs: TTSNode:= ANode.ChildByField(F_ARGS);
  if not LArgs.IsNull then Result:= LArgs.NamedChildCount;
end;

{ TThreadChecks }

constructor TThreadChecks.Create(const ACtx: TV151FileCtx);
begin
  inherited Create;
  FPath:= ACtx.Path;
  FStore:= ACtx.Store;
  FLibStore:= ACtx.LibStore;
  FOut:= TList<TLintFinding>.Create;
  FCode:= TThreadCode.Create(ACtx);
end;

destructor TThreadChecks.Destroy;
begin
  FInitOwners.Free;
  FCode.Free;
  FOut.Free;
  inherited;
end;

procedure TThreadChecks.Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
begin
  FOut.Add(CmpFinding(FPath, ARule, SEVERITY, AMessage, ANode, ANode));
end;

function TThreadChecks.Findings: TArray<TLintFinding>;
begin
  Result:= FOut.ToArray;
end;

procedure TThreadChecks.ExecuteDirect;
begin
  if not FCode.Ready then Exit;
  for var N: TTSNode in FCode.Source.Nodes do
  begin
    { the entity of a call is a name too: CallName answers for the call node and for a bare statement only }
    if (ThrbLeaf(FCode.CallName(N)) <> NAME_EXECUTE) or (ArgCount(N) > 0) then Continue;
    var LReceiver: TTSNode:= Receiver(N);
    if LReceiver.IsNull or SameText(FCode.Source.Text(LReceiver), 'Self') then Continue;
    if FCode.IsOfType(LReceiver, [CLASS_THREAD]) then
      Emit(RULE_EXECUTE_DIRECT, N, Format(MSG_EXECUTE, [FCode.Source.Text(LReceiver)]));
  end;
end;

{ True when the project mentions AName anywhere. A store that cannot be asked answers True: the caller then stays silent. }
function TThreadChecks.NamedInProject(const AName: string): Boolean;
begin
  if FStore is not TSQLiteSymbolStore then Exit(True);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    LQuery.SQL.Text:= SQL_NAMED;
    LQuery.ParamByName(P_NAME).AsString:= AName;
    LQuery.Open;
    Result:= not LQuery.Eof;
  finally
    LQuery.Free;
  end;
end;

{ True when code of the project declares a routine AName that hides the RTL's one. }
function TThreadChecks.HasOwnRoutine(const AName: string): Boolean;
begin
  Result:= False;
  for var S: TSymbol in FStore.FindSymbolsByNameOfKinds(AName, [skProcedure, skFunction, skMethod]) do
    if not (StartsText('System.', S.QualifiedName) or StartsText('Winapi.', S.QualifiedName) or StartsText('Xml.', S.QualifiedName)) then
      Exit(True);
end;

function TThreadChecks.InitOwners: TStringList;
begin
  if FInitOwners <> nil then Exit(FInitOwners);
  FInitOwners:= TStringList.Create(dupIgnore, True, False);
  Result:= FInitOwners;
  if FStore is not TSQLiteSymbolStore then Exit;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    LQuery.SQL.Text:= SQL_INIT_OWNERS;
    for var LName: string in COM_INIT do
    begin
      LQuery.Close;
      LQuery.ParamByName(P_NAME).AsString:= LName;
      LQuery.Open;
      while not LQuery.Eof do
      begin
        { a constructor is found through its class: the name Create says nothing }
        if LQuery.Fields[0].AsString <> NAME_CREATE then FInitOwners.Add(LQuery.Fields[0].AsString);
        if LQuery.Fields[1].AsString <> '' then FInitOwners.Add(LQuery.Fields[1].AsString);
        LQuery.Next;
      end;
    end;
  finally
    LQuery.Free;
  end;
end;

{ True for a class a type library import declared: it has the class functions Create and CreateRemote. }
function TThreadChecks.IsCoClass(const AName: string): Boolean;
begin
  Result:= False;
  if not StartsText(COCLASS_PREFIX, AName) then Exit;
  var LEnd: string:= '.' + AName + '.' + COCLASS_REMOTE;
  for var LStore: ISymbolStore in [FStore, FLibStore] do
    if LStore <> nil then
      for var LSymbol: TSymbol in LStore.FindSymbolsByNameOfKinds(COCLASS_REMOTE, [skMethod, skFunction]) do
        if EndsText(LEnd, '.' + LSymbol.QualifiedName) then Exit(True);
end;

{ True when a call node creates a COM object; AWhat names the call. }
function TThreadChecks.CreatesCom(const ANode: TTSNode; out AWhat: string): Boolean;
begin
  var LName: string:= FCode.CallName(ANode);
  var LLeaf: string:= ThrbLeaf(LName);
  Result:= False;
  if LLeaf = '' then Exit;
  var LReceiver: string:= ThrbLeaf(ThrbReceiver(LName));
  AWhat:= Trim(FCode.Source.Text(if ANode.NodeType = N_CALL then ANode.ChildByField(F_ENTITY) else ANode));
  if LLeaf = NAME_CREATE then
    Result:= (LReceiver <> '') and not FCode.IsLocalAt(ANode, LReceiver) and (FCode.Descends(LReceiver, ADO_CLASSES)
      or ((LReceiver = XML_CLASS) and not (NamedInProject(DOM_VENDOR[0]) or NamedInProject(DOM_VENDOR[1]))) or IsCoClass(LReceiver))
  else if ThcInList(LLeaf, COM_CALLS) then
    { a routine of the project with the same name is not the RTL's }
    Result:= not HasOwnRoutine(LLeaf)
  else if ThcInList(LLeaf, XML_CALLS) then
    Result:= not (HasOwnRoutine(LLeaf) or NamedInProject(DOM_VENDOR[0]) or NamedInProject(DOM_VENDOR[1]));
end;

{ True when the body may have initialised COM: it calls an initialiser, names a routine or class of the project that does, or
  belongs to a class with such an ancestor. }
function TThreadChecks.InitialisesCom(const ABody: TThreadBody): Boolean;
begin
  Result:= False;
  for var P: TThreadPart in ABody.Parts do
    for var N: TTSNode in FCode.NodesOf(P.Scope) do
    begin
      if N.NodeType <> N_IDENT then Continue;
      var LName: string:= FCode.Source.Canon(N);
      if ThcInList(LName, COM_INIT) or (InitOwners.IndexOf(LName) >= 0) then Exit(True);
    end;
  var LClass: string:= ABody.Parts[0].ClassKey;
  if (ABody.Kind = tbkExecute) and (LClass <> '') then
    for var LOwner: string in InitOwners do
      if (LOwner <> LClass) and FCode.Descends(LClass, [LOwner]) then Exit(True);
  if ABody.Kind in [tbkTask, tbkParallelFor] then Result:= NamedInProject(NAME_INIT_COM_POOL);
end;

procedure TThreadChecks.ComWithoutInit;
begin
  if not FCode.Ready then Exit;
  var LReported: TList<UInt32>:= TList<UInt32>.Create;
  try
    for var B: TThreadBody in FCode.Bodies do
    begin
      var LFound: Boolean:= False;
      for var P: TThreadPart in B.Parts do
      begin
        if LFound then Break;
        for var N: TTSNode in FCode.NodesOf(P.Scope) do
        begin
          var LWhat: string;
          if not CreatesCom(N, LWhat) then Continue;
          { the first creation of a body is enough: the others fail for the same reason }
          LFound:= True;
          if not LReported.Contains(N.StartByte) and not InitialisesCom(B) then
          begin
            LReported.Add(N.StartByte);
            Emit(RULE_COM_INIT, N, Format(MSG_COM, [LWhat, P.Path, if B.Kind in [tbkTask, tbkParallelFor] then MSG_COM_TASK else '']));
          end;
          Break;
        end;
      end;
    end;
  finally
    LReported.Free;
  end;
end;

{ True when ANode is the bare name of a unit-level variable that holds a data module, form or frame. }
function TThreadChecks.IsGlobalModule(const ANode: TTSNode; const APart: TThreadPart): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.NodeType <> N_IDENT) then Exit;
  var LName: string:= FCode.Source.Canon(ANode);
  Result:= not FCode.IsLocalAt(ANode, LName) and not FCode.Source.IsFieldOf(APart.ClassKey, LName)
    and FCode.IsOfType(ANode, MODULE_CLASSES) and (FStore.FindSymbolsByNameOfKinds(LName, [skVarDecl]) <> nil);
end;

{ True when the body itself assigns AName: the module is the thread's own. }
function TThreadChecks.CreatedIn(const ABody: TThreadBody; const AName: string): Boolean;
begin
  Result:= False;
  for var P: TThreadPart in ABody.Parts do
    for var N: TTSNode in FCode.NodesOf(P.Scope) do
      if (N.NodeType = N_ASSIGN) and (FCode.Source.Canon(N.ChildByField(F_LHS)) = AName) then Exit(True);
end;

{ True for a use that does not work with the connection: a read of a setting, an Assigned test, a comparison. }
function TThreadChecks.IsHarmlessUse(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LParent: TTSNode:= ANode.Parent;
  if LParent.IsNull then Exit;
  if LParent.NodeType = N_BINARY then Exit(True);
  if LParent.NodeType = N_ARGS then Exit(FCode.CallName(LParent.Parent) = NAME_ASSIGNED);
  if LParent.NodeType <> N_DOT then Exit;
  if not ThcInList(FCode.Source.Canon(LParent.ChildByField(F_RHS)), DB_READ_ONLY) then Exit;
  var LUp: TTSNode:= LParent.Parent;
  { DM.Conn.Connected := True is a use; DM.Conn.Params.Assign(..) cannot be told from a read and stays silent }
  Result:= LUp.IsNull or (LUp.NodeType <> N_ASSIGN) or not ThrbSameNode(LUp.ChildByField(F_LHS), LParent);
end;

procedure TThreadChecks.SharedDatabase;
begin
  if not FCode.Ready then Exit;
  var LReported: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    for var B: TThreadBody in FCode.Bodies do
      for var P: TThreadPart in B.Parts do
      begin
        if P.Locked then Continue;
        for var N: TTSNode in FCode.NodesOf(P.Scope) do
        begin
          if N.NodeType <> N_DOT then Continue;
          var LRoot: TTSNode:= N.ChildByField(F_LHS);
          if not IsGlobalModule(LRoot, P) or not FCode.IsOfType(N, DB_CLASSES) or IsHarmlessUse(N)
            or CreatedIn(B, FCode.Source.Canon(LRoot)) then Continue;
          { once per component and routine }
          var LKey: string:= Format('%d %s', [P.Scope.StartByte, FCode.Source.Canon(N)]);
          if LReported.IndexOf(LKey) >= 0 then Continue;
          LReported.Add(LKey);
          Emit(RULE_SHARED_DB, N, Format(MSG_SHARED_DB, [FCode.Source.Text(N), FCode.Source.Text(LRoot), P.Path]));
        end;
      end;
  finally
    LReported.Free;
  end;
end;

{ TV210ThreadRules }

class procedure TV210ThreadRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_EXECUTE_DIRECT, CATEGORY, SEVERITY, 'Execute of a TThread descendant is called like a plain ' +
    'method (T.Execute): the body runs on the calling thread and no thread starts (CWE-572) -- call Start. Not reported: ' +
    'inherited Execute and a call through Self. Needs --db', True));
  ADecls.Add(V151Rule(RULE_COM_INIT, CATEGORY, SEVERITY, 'Code that runs on a worker thread (Execute of a TThread descendant, ' +
    'an anonymous thread, a task, or a routine of the same unit it calls) creates a COM object -- CreateOleObject, ' +
    'CreateComObject, CoCreateInstance, CoXxx.Create, an ADO component, the default XML document -- and nothing it reaches ' +
    'calls CoInitialize: COM is initialised per thread (CWE-665). Needs --db', True));
  ADecls.Add(V151Rule(RULE_SHARED_DB, CATEGORY, SEVERITY, 'Code that runs on a worker thread uses a connection or dataset ' +
    '(TCustomConnection, TDataSet descendant) of a data module or form reached through a unit-level variable, with no lock: ' +
    'a connection and its datasets serve one thread at a time (CWE-362). Reading Params or ConnectionDefName to open an own ' +
    'connection is not reported. Needs --db', True));
end;

class function TV210ThreadRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LText: string;

  function Enabled(const ARule: string; const ANeedles: array of string): Boolean;
  begin
    Result:= False;
    if not ((SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule)) then Exit;
    for var S: string in ANeedles do
      if ContainsStr(LText, S) then Exit(True);
  end;

begin
  Result:= nil;
  if ACtx.Store = nil then Exit;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  LText:= LowerCase(TEncoding.UTF8.GetString(LParsed.Src));
  var LDirect: Boolean:= Enabled(RULE_EXECUTE_DIRECT, ['.' + NAME_EXECUTE]);
  var LCom: Boolean:= Enabled(RULE_COM_INIT, ['createoleobject', 'getactiveoleobject', 'createcomobject', 'cocreateinstance', 'cogetclassobject',
    'tado', 'xmldocument', 'loadxmldata', 'remote', ' co', '=co', '(co']);
  var LShared: Boolean:= Enabled(RULE_SHARED_DB, ['tthread', 'ttask', 'tparallel', NAME_EXECUTE]);
  if not (LDirect or LCom or LShared) then Exit;
  var LChecks: TThreadChecks:= TThreadChecks.Create(ACtx);
  try
    if LDirect then LChecks.ExecuteDirect;
    if LCom then LChecks.ComWithoutInit;
    if LShared then LChecks.SharedDatabase;
    Result:= LChecks.Findings;
  finally
    LChecks.Free;
  end;
end;

end.