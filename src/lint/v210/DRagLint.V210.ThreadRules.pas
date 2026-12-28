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
  object-freed-while-task-runs (CWE-416): a routine starts a task or an anonymous thread whose code uses a local object, and
    frees that object without waiting. Silent when anything between the start and the Free looks like a wait (a name with `wait`
    in it, Value, Sleep, CheckSynchronize, ..) or does more with the task variable than start it, when the Free stands in an
    except part or in a branch the start is not in, or when the task's own code assigns the variable.
  task-synchronize-deadlock (CWE-833): a form or frame method starts a TParallel.For, or a task it then waits for (Wait without a
    time limit, Value, TTask.WaitForAll / WaitForAny), whose code calls TThread.Synchronize. The waiting main thread never runs
    the synchronised call, unless the pool is Interactive (default False): silent when a unit with System.Threading names Interactive.
  threadvar-set-in-initialization (CWE-665): a threadvar given its value in the initialization section and assigned nowhere else
    while a routine of the unit reads it: initialization runs on the main thread, every other thread sees the default.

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
  /// <summary>Rule id: a local object freed while a task that uses it may still run.</summary>
  RULE_TASK_FREED = 'object-freed-while-task-runs';
  /// <summary>Rule id: the main thread waits for a task that calls TThread.Synchronize.</summary>
  RULE_TASK_SYNC = 'task-synchronize-deadlock';
  /// <summary>Rule id: a threadvar that only the initialization section assigns.</summary>
  RULE_THREADVAR_INIT = 'threadvar-set-in-initialization';

type
  /// <summary>Checker entry points of the 2.1 thread rules; called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210ThreadRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called once at start-up; touches no file and no store.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V210.ThreadRules.TV210ThreadRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one .pas with the rules this run enabled.</summary>
    /// <param name="ACtx">The file being linted; Store nil means no finding.</param>
    /// <returns>Findings; nil when none, without an index or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils
  , System.Classes // dl:unit System.Classes accepted -- dupIgnore is the duplicate-handling const that travels with the TStringList this unit fills
  , System.StrUtils
  , TreeSitter
  , FireDAC.Stan.Param
  , FireDAC.Comp.Client
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.InReach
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
  { only a unit that knows the thread pool can set its Interactive }
  SQL_NAMED_WITH_POOL = 'SELECT 1 FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :n COLLATE NOCASE ' +
    'AND f.path NOT LIKE ''%\Embarcadero\Studio\%'' AND EXISTS (SELECT 1 FROM unit_uses u WHERE u.file_id = r.file_id ' +
    'AND u.unit_name COLLATE NOCASE IN (''System.Threading'', ''Threading'')) LIMIT 1';
  SQL_INIT_OWNERS =
    'SELECT DISTINCT LOWER(s.name), LOWER(COALESCE(c.name, '''')) FROM refs r JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'LEFT JOIN symbols c ON c.id = s.parent_id AND c.kind = ''class'' ' +
    'WHERE r.name_text COLLATE NOCASE IN (''coinitialize'', ''coinitializeex'', ''oleinitialize'') AND r.kind = ''call''';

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

  N_LAMBDA = 'lambda';
  N_ROUTINE = 'defProc';
  N_TRY = 'try';
  N_EXCEPT = 'kExcept';
  N_FINALLY = 'kFinally';
  BRANCH_NODES: array[0..3] of string = ('if', 'ifElse', 'case', 'exceptionHandler');
  CALL_RUN = 'ttask.run';
  NAME_START = 'start';
  NAME_EXIT = 'exit';
  NAME_WAIT = 'wait';
  NAME_FREE_AND_NIL = 'freeandnil';
  FREE_MEMBERS: array[0..2] of string = ('free', 'disposeof', 'destroy');
  { names that mean the routine knows the task has ended, or gives it time to }
  SYNC_NAMES: array[0..9] of string = ('value', 'join', 'sleep', 'checksynchronize', 'processmessages', 'finished',
    'iscomplete', 'status', 'raise', 'synchronize');
  TASK_OWNERS: array[0..1] of string = ('ttask', 'tthread');

  SYNC_CALLS: array[0..2] of string = ('tthread.synchronize', 'tthread.current.synchronize', 'tthread.currentthread.synchronize');
  WAIT_ALL_CALLS: array[0..1] of string = ('ttask.waitforall', 'ttask.waitforany');
  NAME_VALUE = 'value';
  NAME_INFINITE = 'infinite';
  NAME_INTERACTIVE = 'interactive';
  N_INITIALIZATION = 'initialization';
  N_THREADVAR = 'kThreadvar';
  N_DECL_VARS = 'declVars';
  N_DECL_VAR = 'declVar';
  SQL_WRITES_ELSEWHERE =
    'SELECT 1 FROM refs r JOIN files f ON f.id = r.file_id WHERE r.name_text = :n COLLATE NOCASE ' +
    'AND (r.kind = ''write'' OR r.access_mode = ''write'') AND f.path <> :p COLLATE NOCASE LIMIT 1';
  P_PATH = 'p';

  MSG_TASK_SYNC = '%s waits for code started at line %d that calls TThread.Synchronize (line %d): Synchronize waits for this ' +
    'main thread, which waits for the task -- the program hangs (CWE-833). Use TThread.Queue, do not wait, or make the pool ' +
    'Interactive';
  MSG_THREADVAR = 'The threadvar %s gets its value only here, in the initialization section, which runs on the main thread: every ' +
    'other thread that reads it sees the default value (CWE-665). Set it where each thread starts, or make it a normal variable';

  MSG_TASK_FREED = '%s is freed here, but the code started at line %d still uses it and nothing waits for that code to end: it ' +
    'can run after the Free and touch freed memory (CWE-416). Wait for the task first, or let the task free the object';

  MSG_COM = '%s creates a COM object on a worker thread (%s), and nothing on the way there calls CoInitialize: COM is ' +
    'initialised per thread, so the call fails with "CoInitialize has not been called" (CWE-665). Call CoInitializeEx at the ' +
    'start of the thread code and CoUninitialize in its finally%s';
  MSG_COM_TASK = ', or set InitializeCOM of the thread pool';

  MSG_EXECUTE = '%s.Execute runs the thread''s code here, on the calling thread: no thread is started, and the caller waits ' +
    'until it ends (CWE-572); call %0:s.Start';

type
  { The checks over one unit. }
  TThreadChecks = class  // dl:ok high-response@e3d9 -- REVIEWED 2026-12-20: four checks over one unit that share the thread bodies and the finding list
  strict private
    FPath: string;
    FCode: TThreadCode;
    FOut: TList<TLintFinding>;
    FStore: ISymbolStore;
    FLibStore: ISymbolStore;
    FFileId: Int64;
    FInitOwners: TStringList;  // lower-case routine and class names of the project that initialise COM; nil until asked
    function NamedInProject(const AName: string; const ASql: string = SQL_NAMED): Boolean;
    function HasOwnRoutine(const AName: string): Boolean;
    function InitOwners: TStringList;
    function IsCoClass(const AName: string): Boolean;
    function UsesMsXml: Boolean;
    function CreatesCom(const ANode: TTSNode; out AWhat: string): Boolean;
    function IsGlobalModule(const ANode: TTSNode; const APart: TThreadPart): Boolean;
    function CreatedIn(const ABody: TThreadBody; const AName: string): Boolean;
    function IsHarmlessUse(const ANode: TTSNode): Boolean;
    function InitialisesCom(const ABody: TThreadBody): Boolean;
    function FreedName(const ANode: TTSNode): string;
    function UsesCaptured(const ALambda: TTSNode; const AName: string): Boolean;
    function TaskVariable(const ALambda: TTSNode): string;
    function MayHaveEnded(const ANodes: TArray<TTSNode>; const ALambda, AFree: TTSNode): Boolean;
    function FreeFollows(const ARoutine, ALambda, AFree: TTSNode): Boolean;
    procedure CheckTaskFrees(const ALambda: TTSNode);
    function NamesIdent(const ANode: TTSNode; const AName: string): Boolean;
    function SyncCallIn(const ABody: TThreadBody): TTSNode;
    function WaitOn(const ARoutine, ALambda, ACall: TTSNode): TTSNode;
    function WritesElsewhere(const AName: string): Boolean;
    procedure Emit(const ARule: string; const ANode: TTSNode; const AMessage: string);
  public
    constructor Create(const ACtx: TV151FileCtx);
    destructor Destroy; override;
    procedure ExecuteDirect;
    procedure ComWithoutInit;
    procedure SharedDatabase;
    procedure FreedWhileRunning;
    procedure WaitedTaskSync;
    procedure ThreadVarInInit;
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
  FFileId:= ACtx.FileId;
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
    { a variable declared as TThread itself: Execute is protected there, so this is a thread's own start routine }
    if FCode.IsOfType(LReceiver, [CLASS_THREAD]) and not FCode.IsExactly(LReceiver, CLASS_THREAD) then
      Emit(RULE_EXECUTE_DIRECT, N, Format(MSG_EXECUTE, [FCode.Source.Text(LReceiver)]));
  end;
end;

{ True when the project mentions AName anywhere. A store that cannot be asked answers True: the caller then stays silent. }
function TThreadChecks.NamedInProject(const AName: string; const ASql: string = SQL_NAMED): Boolean;
begin
  if FStore is not TSQLiteSymbolStore then Exit(True);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    LQuery.SQL.Text:= ASql;
    BindText(LQuery.ParamByName(P_NAME), AName);
    LQuery.Open;
    Result:= not LQuery.Eof;
  finally
    LQuery.Free;
  end;
end;

{ True when the file can see a routine AName of the project that hides the RTL's one. }
function TThreadChecks.HasOwnRoutine(const AName: string): Boolean;
begin
  Result:= False;
  for var S: TSymbol in InReach(FStore, FFileId, FStore.FindSymbolsByNameOfKinds(AName, [skProcedure, skFunction, skMethod])) do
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
    LQuery.Open;
    while not LQuery.Eof do
    begin
      { a constructor is found through its class: the name Create says nothing }
      if LQuery.Fields[0].AsString <> NAME_CREATE then FInitOwners.Add(LQuery.Fields[0].AsString);
      if LQuery.Fields[1].AsString <> '' then FInitOwners.Add(LQuery.Fields[1].AsString);
      LQuery.Next;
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

{ True unless the project chooses a DOM vendor: the default one is MSXML, a COM library. }
function TThreadChecks.UsesMsXml: Boolean;
begin
  Result:= not (NamedInProject(DOM_VENDOR[0]) or NamedInProject(DOM_VENDOR[1]));
end;

{ True when a call node creates a COM object; AWhat names the call. }
function TThreadChecks.CreatesCom(const ANode: TTSNode; out AWhat: string): Boolean;
begin
  var LName: string:= FCode.CallName(ANode);
  var LLeaf: string:= ThrbLeaf(LName);
  Result:= False;
  AWhat:= '';
  if LLeaf = '' then Exit;
  var LReceiver: string:= ThrbLeaf(ThrbReceiver(LName));
  AWhat:= Trim(FCode.Source.Text(if ANode.NodeType = N_CALL then ANode.ChildByField(F_ENTITY) else ANode));
  if LLeaf = NAME_CREATE then
  begin
    if (LReceiver = '') or FCode.IsLocalAt(ANode, LReceiver) then Exit;
    Result:= if LReceiver = XML_CLASS then UsesMsXml else FCode.Descends(LReceiver, ADO_CLASSES) or IsCoClass(LReceiver);
  end
  else if ThcInList(LLeaf, COM_CALLS) then
    { a routine of the project with the same name is not the RTL's }
    Result:= not HasOwnRoutine(LLeaf)
  else if ThcInList(LLeaf, XML_CALLS) then
    Result:= UsesMsXml and not HasOwnRoutine(LLeaf);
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
    and FCode.IsOfType(ANode, MODULE_CLASSES) and (InReach(FStore, FFileId, FStore.FindSymbolsByNameOfKinds(LName, [skVarDecl])) <> nil);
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

{ The variable a node frees (`X.Free`, `FreeAndNil(X)`), lower case; '' for anything else. }
function TThreadChecks.FreedName(const ANode: TTSNode): string;
begin
  Result:= '';
  var LName: string:= FCode.CallName(ANode);
  if LName = '' then Exit;
  if LName = NAME_FREE_AND_NIL then
  begin
    if ArgCount(ANode) = 1 then Result:= FCode.Source.Canon(ANode.ChildByField(F_ARGS).NamedChild(0));
  end
  else if ThcInList(ThrbLeaf(LName), FREE_MEMBERS) then Result:= ThrbReceiver(LName);
end;

{ True when the anonymous method reads AName of the routine around it and never assigns it. }
function TThreadChecks.UsesCaptured(const ALambda: TTSNode; const AName: string): Boolean;
var
  LUsed, LWritten: Boolean;

  procedure Visit(const ANode: TTSNode);
  begin
    if ANode.IsNull then Exit;
    if (ANode.NodeType = N_ASSIGN) and (FCode.Source.Canon(ANode.ChildByField(F_LHS)) = AName) then LWritten:= True;
    if (ANode.NodeType = N_IDENT) and (FCode.Source.Canon(ANode) = AName) then
    begin
      var LParent: TTSNode:= ANode.Parent;
      { the X of `Y.X` is another thing }
      if (LParent.NodeType <> N_DOT) or ThrbSameNode(LParent.ChildByField(F_LHS), ANode) then LUsed:= True;
    end;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I));
  end;

begin
  LUsed:= False;
  LWritten:= False;
  Visit(ALambda);
  Result:= LUsed and not LWritten;
  if not Result then Exit;
  var LOwn: TList<string>:= TList<string>.Create;
  try
    ThrbDeclaredNames(FCode.Source, ALambda, LOwn);
    Result:= not LOwn.Contains(AName);
  finally
    LOwn.Free;
  end;
end;

{ The leftmost name of the statement that starts the code: the variable or list that keeps the task; '' when it is not kept. }
function TThreadChecks.TaskVariable(const ALambda: TTSNode): string;

  function FirstName(const ANode: TTSNode): string;
  begin
    Result:= '';
    if ANode.IsNull then Exit;
    if ANode.NodeType = N_IDENT then Exit(FCode.Source.Canon(ANode));
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      Result:= FirstName(ANode.NamedChild(I));
      if Result <> '' then Exit;
    end;
  end;

begin
  var LUp: TTSNode:= ALambda.Parent;
  while (not LUp.IsNull) and (LUp.NodeType <> 'statement') and (LUp.NodeType <> N_ASSIGN) do LUp:= LUp.Parent;
  Result:= FirstName(LUp);
  if ThcInList(Result, TASK_OWNERS) then Result:= '';
end;

{ True when something between the start and the Free waits, or could. }
function TThreadChecks.MayHaveEnded(const ANodes: TArray<TTSNode>; const ALambda, AFree: TTSNode): Boolean;
begin
  Result:= False;
  var LTask: string:= TaskVariable(ALambda);
  for var N: TTSNode in ANodes do
  begin
    if (N.NodeType <> N_IDENT) or (N.StartByte < ALambda.EndByte) or (N.StartByte >= AFree.StartByte) then Continue;
    var LName: string:= FCode.Source.Canon(N);
    if ContainsStr(LName, NAME_WAIT) or ThcInList(LName, SYNC_NAMES) then Exit(True);
    if (LTask = '') or (LName <> LTask) then Continue;
    { starting it is the one harmless thing to do with the task }
    var LParent: TTSNode:= N.Parent;
    if (LParent.NodeType <> N_DOT) or not ThcInList(FCode.Source.Canon(LParent.ChildByField(F_RHS)), [NAME_START, 'freeonterminate']) then
      Exit(True);
  end;
end;

{ True when control that started the code also comes to AFree: AFree is in no except part and in no branch without the start,
  and an Exit between the two does not jump over it. }
function TThreadChecks.FreeFollows(const ARoutine, ALambda, AFree: TTSNode): Boolean;
begin
  Result:= False;
  var LInFinally: Boolean:= False;
  var LPath: TTSNode:= AFree;
  var LUp: TTSNode:= AFree.Parent;
  while (not LUp.IsNull) and not ThrbSameNode(LUp, ARoutine) do
  begin
    var LHasStart: Boolean:= (LUp.StartByte <= ALambda.StartByte) and (LUp.EndByte >= ALambda.EndByte);
    { the start must be in the same branch, not only in the same if }
    if ThcInList(LUp.NodeType, BRANCH_NODES) and ((LPath.StartByte > ALambda.StartByte) or (LPath.EndByte < ALambda.EndByte)) then Exit;
    LPath:= LUp;
    if LUp.NodeType = N_TRY then
      for var I: Integer:= 0 to LUp.ChildCount - 1 do
      begin
        var LPart: TTSNode:= LUp.Child(I);
        if LPart.StartByte > AFree.StartByte then Break;
        if LPart.NodeType = N_EXCEPT then Exit;
        if (LPart.NodeType = N_FINALLY) and LHasStart then LInFinally:= True;
      end;
    LUp:= LUp.Parent;
  end;
  if not LInFinally then
    for var N: TTSNode in FCode.NodesOf(ARoutine) do
      if (N.NodeType = N_IDENT) and (N.StartByte >= ALambda.EndByte) and (N.StartByte < AFree.StartByte)
        and (FCode.Source.Canon(N) = NAME_EXIT) then Exit;
  Result:= True;
end;

procedure TThreadChecks.CheckTaskFrees(const ALambda: TTSNode);
begin
  var LRoutine: TTSNode:= ALambda.Parent;
  while (not LRoutine.IsNull) and (LRoutine.NodeType <> N_ROUTINE) and (LRoutine.NodeType <> N_LAMBDA) do LRoutine:= LRoutine.Parent;
  if LRoutine.IsNull then Exit;
  var LNodes: TArray<TTSNode>:= FCode.NodesOf(LRoutine);
  var LLocals: TList<string>:= TList<string>.Create;
  try
    ThrbDeclaredNames(FCode.Source, LRoutine, LLocals);
    var LLambdaKind: TTSNode;
    ThrbLambdaKind(FCode.Source, ALambda, LLambdaKind);
    var LRuns: Boolean:= FCode.Source.Canon(LLambdaKind.ChildByField(F_ENTITY)) = CALL_RUN;
    for var N: TTSNode in LNodes do
    begin
      { everything but TTask.Run only runs once Start is called }
      if (N.EndByte > ALambda.EndByte) and (ThrbLeaf(FCode.CallName(N)) = NAME_START) then LRuns:= True;
      if not LRuns or (N.StartByte < ALambda.EndByte) then Continue;
      var LName: string:= FreedName(N);
      if (LName = '') or not LLocals.Contains(LName) or not UsesCaptured(ALambda, LName) then Continue;
      if FreeFollows(LRoutine, ALambda, N) and not MayHaveEnded(LNodes, ALambda, N) then
        Emit(RULE_TASK_FREED, N, Format(MSG_TASK_FREED, [LName, Integer(ALambda.StartPoint.Row) + 1]));
    end;
  finally
    LLocals.Free;
  end;
end;

procedure TThreadChecks.FreedWhileRunning;
begin
  if not FCode.Ready then Exit;
  for var B: TThreadBody in FCode.Bodies do
    if B.Kind in [tbkTask, tbkAnonymous] then CheckTaskFrees(B.Parts[0].Scope);
end;

{ The first TThread.Synchronize call the body's code makes; a null node when there is none. }
function TThreadChecks.SyncCallIn(const ABody: TThreadBody): TTSNode;
begin
  Result:= Default(TTSNode);
  for var P: TThreadPart in ABody.Parts do
    for var N: TTSNode in FCode.NodesOf(P.Scope) do
      if (N.NodeType = N_CALL) and ThcInList(FCode.CallName(N), SYNC_CALLS) then Exit(N);
end;

{ True when ANode is, or holds, the identifier AName. }
function TThreadChecks.NamesIdent(const ANode: TTSNode; const AName: string): Boolean;
begin
  if ANode.IsNull then Exit(False);
  if (ANode.NodeType = N_IDENT) and (FCode.Source.Canon(ANode) = AName) then Exit(True);
  Result:= False;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if NamesIdent(ANode.NamedChild(I), AName) then Exit(True);
end;

{ True when a wait call has no time limit: no argument, or INFINITE. }
function WithoutLimit(const ACode: TThreadCode; const ACall: TTSNode; AFirstArg: Integer): Boolean;
begin
  if (ACall.IsNull) or (ACall.NodeType <> N_CALL) then Exit(True);
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  Result:= LArgs.IsNull or (Integer(LArgs.NamedChildCount) <= AFirstArg)
    or (ACode.Source.Canon(LArgs.NamedChild(AFirstArg)) = NAME_INFINITE);
end;

{ The node where the routine waits for the task the call started; a null node when it does not wait for it. }
function TThreadChecks.WaitOn(const ARoutine, ALambda, ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  { TTask.Run(..).Wait }
  var LUp: TTSNode:= ACall.Parent;
  while (not LUp.IsNull) and ((LUp.NodeType = N_DOT) or (LUp.NodeType = N_CALL)) do
  begin
    if (LUp.NodeType = N_DOT) and ThcInList(FCode.Source.Canon(LUp.ChildByField(F_RHS)), [NAME_WAIT, NAME_VALUE]) then
    begin
      var LCall: TTSNode:= LUp.Parent;
      if (LCall.NodeType <> N_CALL) or not ThrbSameNode(LCall.ChildByField(F_ENTITY), LUp) then LCall:= Default(TTSNode);
      if WithoutLimit(FCode, LCall, 0) then Exit(LUp.ChildByField(F_RHS));
    end;
    LUp:= LUp.Parent;
  end;
  var LTask: string:= TaskVariable(ALambda);
  if LTask = '' then Exit;
  for var N: TTSNode in FCode.NodesOf(ARoutine) do
  begin
    if N.StartByte < ALambda.EndByte then Continue;
    if (N.NodeType = N_DOT) and (FCode.Source.Canon(N.ChildByField(F_LHS)) = LTask)
      and ThcInList(FCode.Source.Canon(N.ChildByField(F_RHS)), [NAME_WAIT, NAME_VALUE]) then
    begin
      var LCall: TTSNode:= N.Parent;
      if (LCall.NodeType <> N_CALL) or not ThrbSameNode(LCall.ChildByField(F_ENTITY), N) then LCall:= Default(TTSNode);
      if WithoutLimit(FCode, LCall, 0) then Exit(N.ChildByField(F_RHS));
    end
    else if (N.NodeType = N_CALL) and ThcInList(FCode.CallName(N), WAIT_ALL_CALLS) and (ArgCount(N) > 0)
      and WithoutLimit(FCode, N, 1) and NamesIdent(N.ChildByField(F_ARGS).NamedChild(0), LTask) then
      Exit(N);
  end;
end;

procedure TThreadChecks.WaitedTaskSync;
begin
  if not FCode.Ready or NamedInProject(NAME_INTERACTIVE, SQL_NAMED_WITH_POOL) then Exit;
  for var B: TThreadBody in FCode.Bodies do
  begin
    if B.Kind not in [tbkTask, tbkParallelFor] then Continue;
    var LSync: TTSNode:= SyncCallIn(B);
    if LSync.IsNull then Continue;
    var LLambda: TTSNode:= B.Parts[0].Scope;
    { the routine that starts the code, with no anonymous method between: it is the code that waits }
    var LRoutine: TTSNode:= LLambda.Parent;
    while (not LRoutine.IsNull) and (LRoutine.NodeType <> N_ROUTINE) and (LRoutine.NodeType <> N_LAMBDA) do LRoutine:= LRoutine.Parent;
    if LRoutine.IsNull or (LRoutine.NodeType <> N_ROUTINE) then Continue;
    var LClass: string;
    FCode.RoutineAt(LLambda, LClass);
    if (LClass = '') or not FCode.Source.IsFormClass(LClass) then Continue;
    { a form method that thread code of this unit calls is not only on the main thread }
    var LOnThread: Boolean:= False;
    for var O: TThreadBody in FCode.Bodies do
      for var I: Integer:= 1 to High(O.Parts) do LOnThread:= LOnThread or ThrbSameNode(O.Parts[I].Scope, LRoutine);
    if LOnThread then Continue;
    var LCall: TTSNode;
    ThrbLambdaKind(FCode.Source, LLambda, LCall);
    var LWait: TTSNode:= if B.Kind = tbkParallelFor then LCall.ChildByField(F_ENTITY) else WaitOn(LRoutine, LLambda, LCall);
    if not LWait.IsNull then
      Emit(RULE_TASK_SYNC, LWait, Format(MSG_TASK_SYNC, [Trim(FCode.Source.Text(if B.Kind = tbkParallelFor then LWait else LWait.Parent)),
        Integer(LLambda.StartPoint.Row) + 1, Integer(LSync.StartPoint.Row) + 1]));
  end;
end;

{ True when another unit of the project writes AName. A store that cannot be asked answers True. }
function TThreadChecks.WritesElsewhere(const AName: string): Boolean;
begin
  if FStore is not TSQLiteSymbolStore then Exit(True);
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= (FStore as TSQLiteSymbolStore).GetConnection;
    LQuery.SQL.Text:= SQL_WRITES_ELSEWHERE;
    BindText(LQuery.ParamByName(P_NAME), AName);
    BindText(LQuery.ParamByName(P_PATH), FPath);
    LQuery.Open;
    Result:= not LQuery.Eof;
  finally
    LQuery.Free;
  end;
end;

procedure TThreadChecks.ThreadVarInInit;
begin
  if not FCode.Ready then Exit;
  var LInit: TTSNode:= Default(TTSNode);
  var LNames: TList<string>:= TList<string>.Create;
  try
    for var N: TTSNode in FCode.Source.Nodes do
      if N.NodeType = N_INITIALIZATION then LInit:= N
      else if (N.NodeType = N_DECL_VARS) and (N.ChildCount > 0) and (N.Child(0).NodeType = N_THREADVAR) then
        for var I: Integer:= 0 to N.NamedChildCount - 1 do
          if N.NamedChild(I).NodeType = N_DECL_VAR then
            for var K: Integer:= 0 to N.NamedChild(I).NamedChildCount - 1 do
              if N.NamedChild(I).NamedChild(K).NodeType = N_IDENT then LNames.Add(FCode.Source.Canon(N.NamedChild(I).NamedChild(K)));
    if LInit.IsNull or (LNames.Count = 0) then Exit;
    for var LName: string in LNames do
    begin
      var LSet: TTSNode:= Default(TTSNode);
      var LElse, LRead: Boolean;
      LElse:= False;
      LRead:= False;
      for var N: TTSNode in FCode.Source.Nodes do
      begin
        var LInInit: Boolean:= (N.StartByte >= LInit.StartByte) and (N.EndByte <= LInit.EndByte);
        if N.NodeType = N_ASSIGN then
        begin
          if FCode.Source.Canon(N.ChildByField(F_LHS)) <> LName then Continue;
          if LInInit and LSet.IsNull then LSet:= N.ChildByField(F_LHS) else if not LInInit then LElse:= True;
        end
        else if (N.NodeType = N_IDENT) and not LInInit and (FCode.Source.Canon(N) = LName) then
        begin
          var LDef: TTSNode:= N.Parent;
          while (not LDef.IsNull) and (LDef.NodeType <> N_ROUTINE) do LDef:= LDef.Parent;
          { a name passed to a routine may be set by it (FreeAndNil, a var parameter): treat it as a write }
          if N.Parent.NodeType = N_ARGS then LElse:= True;
          LRead:= LRead or not LDef.IsNull;
        end;
      end;
      if (not LSet.IsNull) and LRead and not LElse and not WritesElsewhere(LName) then
        Emit(RULE_THREADVAR_INIT, LSet, Format(MSG_THREADVAR, [FCode.Source.Text(LSet)]));
    end;
  finally
    LNames.Free;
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
    'connection is not reported. A thread that is the only user of the module is safe, which the code cannot show. Needs --db', False));
  ADecls.Add(V151Rule(RULE_TASK_FREED, CATEGORY, SEVERITY, 'A local object used by the code of a TTask or an anonymous thread ' +
    'is freed by the routine that started it, with no wait in between: the code can run after the Free (CWE-416). Needs --db', True));
  ADecls.Add(V151Rule(RULE_TASK_SYNC, CATEGORY, SEVERITY, 'A form or frame method waits (TParallel.For, Wait, Value, ' +
    'TTask.WaitForAll / WaitForAny without a time limit) for a task whose code calls TThread.Synchronize: the main thread ' +
    'cannot run the call it waits for (CWE-833). Silent when the project sets a pool Interactive. Needs --db', False));
  ADecls.Add(V151Rule(RULE_THREADVAR_INIT, CATEGORY, SEVERITY, 'A threadvar is assigned only in the initialization section ' +
    'and read by a routine of the unit: initialization runs on the main thread, so every other thread reads the default ' +
    '(CWE-665). Needs --db', False));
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
  var LFreed: Boolean:= Enabled(RULE_TASK_FREED, ['ttask', 'createanonymousthread']);
  var LTaskSync: Boolean:= Enabled(RULE_TASK_SYNC, ['synchronize']);
  var LThreadVar: Boolean:= Enabled(RULE_THREADVAR_INIT, ['threadvar']);
  var LAny: Boolean:= LDirect or LCom or LShared;
  LAny:= LAny or LFreed or LTaskSync or LThreadVar;
  if not LAny then Exit;
  var LChecks: TThreadChecks:= TThreadChecks.Create(ACtx);
  try
    if LDirect then LChecks.ExecuteDirect;
    if LCom then LChecks.ComWithoutInit;
    if LShared then LChecks.SharedDatabase;
    if LFreed then LChecks.FreedWhileRunning;
    if LTaskSync then LChecks.WaitedTaskSync;
    if LThreadVar then LChecks.ThreadVarInInit;
    Result:= LChecks.Findings;
  finally
    LChecks.Free;
  end;
end;

end.
