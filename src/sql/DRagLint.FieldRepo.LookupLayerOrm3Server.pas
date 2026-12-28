unit DRagLint.FieldRepo.LookupLayerOrm3Server;

{ drag-lint 1.62 -- `repo gen-lookup-layer --impl orm3`, server half: the text of uDLLookupCache_SERVER.PAS (golden =
  the file LOOKUP-ORM3-S.1 committed in ORM3 SERVER, hg 5dd7d9957308, incl. DLLookupAnswerTableLoad,
  DLLookupPayloadValue and the DL_LOOKUP_* constants) and the printed ORM3 edits (= what LOOKUP-ADOPT applied by
  hand; contract 2026-12-01-contracts-162.md sections 2.5 and 4). Only the region DL-LOOKUP-TABLES differs per
  project: it comes from the repository (LookupTables). Owned by lane LOOKUP-ORM3-S (.2). }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.LookupLayer;

/// <summary>The text of uDLLookupCache_SERVER.PAS for these options.</summary>
/// <param name="pRepo">The open repository (the DL-LOOKUP-TABLES region); read only; may be nil when
/// pOptions.Tables names the tables.</param>
/// <param name="pOptions">Dirs, tables (empty = every lookup table of the repository, LookupTables), settings.</param>
/// <returns>The unit text (CRLF, 7-bit ASCII); '' = no table to register.</returns>
/// <exception cref="EOrmGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.LookupLayerOrm3Server.CheckPlainIdentifiers: gen-lookup-layer:</exception>
/// <remarks>
/// Key column of a table: the repository's DESTKEY / primary key (LookupTables), 'ID' when it has none.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.LookupLayer.PlanLookupLayer (DRagLint.FieldRepo.LookupLayer.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupLayerOrm3Server.CheckPlainIdentifiers, DRagLint.FieldRepo.LookupLayerOrm3Server.RegionBody, DRagLint.FieldRepo.LookupLayerOrm3Server.RegisteredTables, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: ''; string.Join(EOL, SERVER_HEAD_LINES) + EOL + RegionBody(Tables) + string.Join(EOL, SERVER_TAIL_LINES) + EOL</para>
/// <seealso cref="DRagLint.FieldRepo.LookupLayerOrm3Server.CheckPlainIdentifiers"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayerOrm3Server.RegionBody"/>
/// <seealso cref="DRagLint.FieldRepo.LookupLayerOrm3Server.RegisteredTables"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Orm3LookupServerUnit(pRepo: TFDConnection; const pOptions: TLookupLayerOptions): string;

/// <summary>The ORM3 edits the tool prints and never applies: the guard + reload-all dispatch in the table-load
/// handler, Preload at server start, one Invalidate per D1 write path, SetDLLookupLayer at client start, the
/// "Reload lookup tables" action, then one `needs COMMON\OBJECTS` owner step per write path inside it.</summary>
/// <param name="pOptions">Dirs, tables.</param>
/// <param name="pSteps">Receives one line per edit; not owned.</param>
/// <remarks>
/// A write path inside COMMON\OBJECTS cannot be found from the repository: the tool prints no such step
/// itself (the server-side facts say none exists for the default list).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.LookupLayer.PlanLookupLayer (DRagLint.FieldRepo.LookupLayer.pas)</para>
/// <para>Calls: System.Classes.TStrings.Add, System.SysUtils.Trim, System.SysUtils.UpperCase/1</para>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.UpperCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure Orm3LookupOwnerSteps(const pOptions: TLookupLayerOptions; pSteps: TStrings);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.LookupTables;

const
  EOL = #13#10;
  DEFAULT_KEY = 'ID';
  MAX_IDENT = 63;
  { ORM3 SERVER hg 5dd7d9957308 uDLLookupCache_SERVER.PAS: the lines before the region content (the start comment
    line included) and from the end comment line on }
  SERVER_HEAD_LINES: array [0..182] of string = (
    'unit uDLLookupCache_SERVER;',
    '',
    '{ ******************************************************************************',
    '  uDLLookupCache_SERVER - the server half of the DL lookup layer (impl = orm3).',
    '',
    '  Hand-written golden unit (drag-lint 1.62, lane LOOKUP-ORM3-S.1). The drag-lint',
    '  generator `repo gen-lookup-layer --impl orm3` reproduces these bytes, except the',
    '  region DL-LOOKUP-TABLES, which it regenerates from the field repository.',
    '',
    '  The server preloads every registered lookup table once into an immutable',
    '  sfBinary byte snapshot and answers cmdTableLoad requests that carry',
    '  SRC=LOOKUP from it. A write the server commits to a registered table calls',
    '  Invalidate (reload on the cache worker, version + 1); the reload-all request',
    '  (RELOAD=ALL) rebuilds every table.',
    '',
    '  Wire (payload keys of cmdTableLoad, ''|'' separated):',
    '    load       TABLE=<T>|BLOBS=0|SRC=LOOKUP|VER=<v>|WHERE=',
    '               -> rspData, payload ''VER=<n>|'' + snapshot bytes (''VER=<n>|'' alone',
    '                  when the client already holds version n)',
    '    reload-all TABLE=*|BLOBS=0|SRC=LOOKUP|RELOAD=ALL|WHERE=',
    '               -> rspData, payload ''RELOADED=<count>|''',
    '    any other request (no SRC=LOOKUP, a where clause, BLOBS=1, a table that is',
    '    not registered or not loaded) -> the existing path, unchanged.',
    '****************************************************************************** }',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils',
    '  , System.Classes',
    '  , System.SyncObjs',
    '  , System.Generics.Collections',
    '  , FireDAC.Comp.Client',
    '  , iLoggingServiceP',
    '  ;',
    '',
    'const',
    '  /// <summary>Payload key / value that marks a lookup request.</summary>',
    '  DL_LOOKUP_SRC_VALUE = ''LOOKUP'';',
    '  /// <summary>Table name of the reload-all request (DispatchCommand rejects an empty table).</summary>',
    '  DL_LOOKUP_ALL_TABLES = ''*'';',
    '  /// <summary>Value of the RELOAD key that asks for a reload of every table.</summary>',
    '  DL_LOOKUP_RELOAD_ALL = ''ALL'';',
    '',
    'type',
    '  /// <summary>One registered lookup table: its name and its key column (the snapshot order).</summary>',
    '  TDLLookupTableDef = record',
    '    TableName: string;',
    '    KeyField : string;',
    '  end;',
    '',
    '  /// <summary>Raised by the lookup cache when it is used before it can reach the database.</summary>',
    '  EDLLookupCache = class(Exception);',
    '',
    '  /// <summary>Snapshot state of one table (internal; read and written under the cache''s snapshot lock).</summary>',
    '  TDLLookupEntry = record',
    '    Def     : TDLLookupTableDef;',
    '    Snapshot: TBytes;',
    '    Version : Int64;',
    '    Loaded  : Boolean;',
    '    Pending : Boolean;',
    '  end;',
    '',
    '  /// <summary>Server-side cache of the lookup tables: one immutable sfBinary snapshot per table,',
    '  /// answered by version.</summary>',
    '  /// <remarks>Thread-safe. Request threads only copy a snapshot reference under a read lock',
    '  /// (TLightweightMREW); every database read runs on the cache''s own private connection, serialised by',
    '  /// one lock, OUTSIDE the snapshot lock, and the new snapshot is swapped in under the write lock. A',
    '  /// registered table whose load failed stays unanswered (TryAnswer False) so the caller takes the',
    '  /// existing database path. The cache owns its connection and its worker thread.</remarks>',
    '  TDLLookupCache_SERVER = class',
    '  private',
    '    FLogger    : IABZLoggingSys;',
    '    FTables    : TArray<TDLLookupTableDef>;',
    '    FEntries   : TDictionary<string, TDLLookupEntry>;',
    '    FLock      : TLightweightMREW;',
    '    FDbLock    : TCriticalSection;',
    '    FParams    : TStringList;',
    '    FConn      : TFDConnection;',
    '    FPreloaded : Boolean;',
    '    FColsFailed: Boolean;',
    '    FWorker    : TThread;',
    '    procedure LogInfo(const pMsg: string);',
    '    procedure LogError(const pMsg: string);',
    '    function OpenConnection: TFDConnection;',
    '    function SelectColumns(const pTable: string; out pBlobs: Boolean): string;',
    '    function BuildSnapshot(pTrans: TFDTransaction; const pDef: TDLLookupTableDef): TBytes;',
    '    function LoadSnapshots(const pDefs: TArray<TDLLookupTableDef>; out pOk: TArray<Boolean>): TArray<TBytes>;',
    '    procedure SwapIn(const pDefs: TArray<TDLLookupTableDef>; const pSnaps: TArray<TBytes>;',
    '      const pOk: TArray<Boolean>; pFirstLoad: Boolean; out pCount: Integer);',
    '    procedure ReloadOne(const pTable: string);',
    '  public',
    '    /// <summary>Creates the cache for the tables of region DL-LOOKUP-TABLES. Nothing is loaded yet.</summary>',
    '    /// <param name="ALogger">The server logger; may be nil.</param>',
    '    constructor Create(ALogger: IABZLoggingSys); overload;',
    '    /// <summary>Creates the cache for an explicit table list (tests, other projects).</summary>',
    '    /// <param name="ALogger">The server logger; may be nil.</param>',
    '    /// <param name="pTables">The registered tables; names are matched case-insensitively.</param>',
    '    constructor Create(ALogger: IABZLoggingSys; const pTables: array of TDLLookupTableDef); overload;',
    '    /// <summary>Stops the worker (waits for a reload in progress) and frees the connection and snapshots.</summary>',
    '    destructor Destroy; override;',
    '    /// <summary>Stores the FireDAC connection parameters of the cache''s private connection.</summary>',
    '    /// <param name="pParams">Connection parameters (for example a session connection''s Params); copied.</param>',
    '    /// <remarks>An open private connection is closed; the next load reconnects with the new parameters.</remarks>',
    '    procedure SetConnectionParams(const pParams: TStrings);',
    '    /// <summary>Runs Preload once: the first call stores pParams when none are set yet and preloads.</summary>',
    '    /// <param name="pParams">Connection parameters used when none were set; may be nil when they were.</param>',
    '    /// <exception cref="EDLLookupCache">No connection parameters are known.</exception>',
    '    /// <remarks>A failed connection leaves the cache un-preloaded, so the next call tries again.</remarks>',
    '    procedure EnsurePreloaded(const pParams: TStrings);',
    '    /// <summary>Loads every registered table in one read-only snapshot transaction; each table that',
    '    /// loads starts at version 1.</summary>',
    '    /// <exception cref="EDLLookupCache">No connection parameters are set.</exception>',
    '    /// <remarks>A table that fails to load is logged and stays unanswered; the others are served.</remarks>',
    '    procedure Preload;',
    '    /// <summary>Answers a lookup request from the snapshot.</summary>',
    '    /// <param name="pTable">Table name, any case.</param>',
    '    /// <param name="pClientVersion">The version the client holds (0 or -1 = none).</param>',
    '    /// <param name="pPayload">The sfBinary snapshot; empty when pClientVersion equals the current version.</param>',
    '    /// <param name="pVersion">The current version of the table.</param>',
    '    /// <returns>False when the table is not registered or not loaded (the caller takes the existing path).</returns>',
    '    function TryAnswer(const pTable: string; pClientVersion: Int64; out pPayload: TBytes;',
    '      out pVersion: Int64): Boolean;',
    '    /// <summary>Marks a table changed after a server commit: it is reloaded on the cache worker and its',
    '    /// version goes up by one at the swap. Until then requests get the previous snapshot.</summary>',
    '    /// <param name="pTable">Table name, any case; an unregistered name is ignored.</param>',
    '    /// <remarks>Never blocks on the database; call it AFTER the commit, or the reload can read old rows.</remarks>',
    '    procedure Invalidate(const pTable: string);',
    '    /// <summary>Rebuilds every registered table in one read-only transaction and swaps them all under one',
    '    /// write lock; every reloaded table''s version goes up by one.</summary>',
    '    /// <returns>The number of tables reloaded.</returns>',
    '    /// <exception cref="EDLLookupCache">No connection parameters are set.</exception>',
    '    function ReloadAll: Integer;',
    '    /// <summary>The current version of a table.</summary>',
    '    /// <param name="pTable">Table name, any case.</param>',
    '    /// <returns>-1 = not registered, 0 = registered but not loaded, otherwise the version.</returns>',
    '    function TableVersion(const pTable: string): Int64;',
    '    /// <summary>The registered tables, in registration order.</summary>',
    '    property Tables: TArray<TDLLookupTableDef> read FTables;',
    '  end;',
    '',
    '/// <summary>The default table list (region DL-LOOKUP-TABLES).</summary>',
    '/// <returns>One entry per registered lookup table.</returns>',
    'function DLLookupDefaultTables: TArray<TDLLookupTableDef>;',
    '',
    '/// <summary>The server''s lookup cache.</summary>',
    '/// <returns>nil before the server start creates it and after the server stop.</returns>',
    'function DLLookupCacheServer: TDLLookupCache_SERVER;',
    '',
    '/// <summary>Installs the server''s lookup cache (server start) or removes it (server stop, nil).</summary>',
    '/// <param name="pCache">The new cache; owned from now on. The previous one is freed.</param>',
    '/// <remarks>Call only at server start / stop, when no request thread runs.</remarks>',
    'procedure SetDLLookupCacheServer(pCache: TDLLookupCache_SERVER);',
    '',
    '/// <summary>The cmdTableLoad guard: answers a lookup request (SRC=LOOKUP) from the server cache.</summary>',
    '/// <param name="pPayload">The cmdTableLoad request payload.</param>',
    '/// <param name="pConnParams">The requesting session''s connection parameters (first request preloads).</param>',
    '/// <param name="pAnswer">The rspData payload when the result is True.</param>',
    '/// <returns>True = answer rspData with pAnswer; False = take the existing path (not a lookup request, a',
    '/// where clause, BLOBS=1, no cache, a table not cached, or a cache error, which is logged).</returns>',
    'function DLLookupAnswerTableLoad(const pPayload: TBytes; pConnParams: TStrings; out pAnswer: TBytes): Boolean;',
    '',
    '/// <summary>The value of one KEY=value segment of a ''|'' separated payload.</summary>',
    '/// <param name="pPayload">The payload bytes (UTF-8).</param>',
    '/// <param name="pKey">The key, case-sensitive.</param>',
    '/// <returns>The value, or '''' when the key is absent.</returns>',
    'function DLLookupPayloadValue(const pPayload: TBytes; const pKey: string): string;',
    '',
    'implementation',
    '',
    'uses',
    '  Data.DB',
    '  , FireDAC.Stan.Intf',
    '  , FireDAC.Stan.Option',
    '  , FireDAC.Stan.Def',
    '  , FireDAC.Stan.Async',
    '  , FireDAC.Stan.StorageBin',
    '  , FireDAC.DApt',
    '  , uDatasetsDef',
    '  ;',
    '',
    'const',
    '  // region DL-LOOKUP-TABLES (generated by drag-lint repo gen-lookup-layer; do not edit by hand)'
  );
  SERVER_TAIL_LINES: array [0..492] of string = (
    '  // endregion DL-LOOKUP-TABLES',
    '',
    '  PAYLOAD_SEP = ''|'';',
    '  KEY_SRC = ''SRC'';',
    '  KEY_TABLE = ''TABLE'';',
    '  KEY_VER = ''VER'';',
    '  KEY_RELOAD = ''RELOAD'';',
    '  KEY_WHERE = ''WHERE'';',
    '  KEY_BLOBS = ''BLOBS'';',
    '  BLOBS_ON = ''1'';',
    '  ANSWER_VER = ''VER='';',
    '  ANSWER_RELOADED = ''RELOADED='';',
    '  LOG_PREFIX = ''DLLookupCache: '';',
    '  WORKER_QUEUE_DEPTH = 1024;',
    '',
    'var',
    '  GDLLookupCacheServer: TDLLookupCache_SERVER = nil;',
    '',
    'function DLLookupDefaultTables: TArray<TDLLookupTableDef>;',
    'begin',
    '  SetLength(Result, Length(DL_LOOKUP_TABLES));',
    '  for var I:= 0 to High(DL_LOOKUP_TABLES) do Result[I]:= DL_LOOKUP_TABLES[I];',
    'end;',
    '',
    'function DLLookupCacheServer: TDLLookupCache_SERVER;',
    'begin',
    '  Result:= GDLLookupCacheServer;',
    'end;',
    '',
    'procedure SetDLLookupCacheServer(pCache: TDLLookupCache_SERVER);',
    'var',
    '  Old: TDLLookupCache_SERVER;',
    'begin',
    '  Old:= GDLLookupCacheServer;',
    '  GDLLookupCacheServer:= pCache;',
    '  if Old <> pCache then Old.Free;',
    'end;',
    '',
    'function DLLookupPayloadValue(const pPayload: TBytes; const pKey: string): string;',
    'var',
    '  Prefix: string;',
    'begin',
    '  Result:= '''';',
    '  Prefix:= pKey + ''='';',
    '  for var Seg in TEncoding.UTF8.GetString(pPayload).Split([PAYLOAD_SEP]) do',
    '    if Seg.StartsWith(Prefix) then Exit(Seg.Substring(Length(Prefix)));',
    'end;',
    '',
    'function DLLookupAnswerTableLoad(const pPayload: TBytes; pConnParams: TStrings; out pAnswer: TBytes): Boolean;',
    'var',
    '  Cache  : TDLLookupCache_SERVER;',
    '  Table  : string;',
    '  Snap   : TBytes;',
    '  Version: Int64;',
    'begin',
    '  Result := False;',
    '  pAnswer:= nil;',
    '  Cache  := GDLLookupCacheServer;',
    '  if (Cache = nil) or (DLLookupPayloadValue(pPayload, KEY_SRC) <> DL_LOOKUP_SRC_VALUE) then Exit;',
    '  Table:= DLLookupPayloadValue(pPayload, KEY_TABLE).ToUpper;',
    '  try',
    '    if DLLookupPayloadValue(pPayload, KEY_RELOAD) = DL_LOOKUP_RELOAD_ALL then',
    '    begin',
    '      Cache.EnsurePreloaded(pConnParams);',
    '      pAnswer:= TEncoding.UTF8.GetBytes(ANSWER_RELOADED + IntToStr(Cache.ReloadAll) + PAYLOAD_SEP);',
    '      Result := True;',
    '    end',
    '    else if (DLLookupPayloadValue(pPayload, KEY_WHERE) = '''') and (DLLookupPayloadValue(pPayload, KEY_BLOBS) <> BLOBS_ON)',
    '      and (Table <> '''') and (Table <> DL_LOOKUP_ALL_TABLES) then',
    '    begin',
    '      Cache.EnsurePreloaded(pConnParams);',
    '      Result:= Cache.TryAnswer(Table, StrToInt64Def(DLLookupPayloadValue(pPayload, KEY_VER), 0), Snap, Version);',
    '      if Result then pAnswer:= TEncoding.UTF8.GetBytes(ANSWER_VER + IntToStr(Version) + PAYLOAD_SEP) + Snap;',
    '    end;',
    '  except',
    '    on E: Exception do',
    '    begin',
    '      pAnswer:= nil;',
    '      Result := False;',
    '      Cache.LogError(''request failed, existing path answers: '' + E.ClassName + '': '' + E.Message);',
    '    end;',
    '  end;',
    'end;',
    '',
    'type',
    '  // The cache worker: reloads invalidated tables off the request threads.',
    '  TDLLookupWorker = class(TThread)',
    '  private',
    '    FCache: TDLLookupCache_SERVER;',
    '    FQueue: TThreadedQueue<string>;',
    '  protected',
    '    procedure Execute; override;',
    '  public',
    '    constructor Create(pCache: TDLLookupCache_SERVER);',
    '    destructor Destroy; override;',
    '    procedure Enqueue(const pTable: string);',
    '    procedure Shutdown;',
    '  end;',
    '',
    '{ TDLLookupWorker }',
    '',
    'constructor TDLLookupWorker.Create(pCache: TDLLookupCache_SERVER);',
    'begin',
    '  FCache:= pCache;',
    '  FQueue:= TThreadedQueue<string>.Create(WORKER_QUEUE_DEPTH, INFINITE, INFINITE);',
    '  inherited Create(False);',
    'end;',
    '',
    'destructor TDLLookupWorker.Destroy;',
    'begin',
    '  FQueue.Free;',
    '  inherited;',
    'end;',
    '',
    'procedure TDLLookupWorker.Enqueue(const pTable: string);',
    'begin',
    '  FQueue.PushItem(pTable);',
    'end;',
    '',
    'procedure TDLLookupWorker.Shutdown;',
    'begin',
    '  Terminate;',
    '  FQueue.DoShutDown;',
    '  WaitFor;',
    'end;',
    '',
    'procedure TDLLookupWorker.Execute;',
    'var',
    '  Table: string;',
    'begin',
    '  while not Terminated do',
    '  begin',
    '    if FQueue.PopItem(Table) <> wrSignaled then Break;',
    '    if Terminated then Break;',
    '    try',
    '      FCache.ReloadOne(Table);',
    '    except',
    '      on E: Exception do FCache.LogError(''worker: reload of '' + Table + '' failed: '' + E.Message);',
    '    end;',
    '  end;',
    'end;',
    '',
    '{ TDLLookupCache_SERVER }',
    '',
    'constructor TDLLookupCache_SERVER.Create(ALogger: IABZLoggingSys);',
    'begin',
    '  Create(ALogger, DL_LOOKUP_TABLES);',
    'end;',
    '',
    'constructor TDLLookupCache_SERVER.Create(ALogger: IABZLoggingSys; const pTables: array of TDLLookupTableDef);',
    'var',
    '  Entry: TDLLookupEntry;',
    'begin',
    '  inherited Create;',
    '  FLogger := ALogger;',
    '  FEntries:= TDictionary<string, TDLLookupEntry>.Create;',
    '  FDbLock := TCriticalSection.Create;',
    '  FParams := TStringList.Create;',
    '  SetLength(FTables, Length(pTables));',
    '  for var I:= 0 to High(pTables) do',
    '  begin',
    '    FTables[I]:= pTables[I];',
    '    FTables[I].TableName:= pTables[I].TableName.ToUpper;',
    '    Entry:= Default(TDLLookupEntry);',
    '    Entry.Def:= FTables[I];',
    '    FEntries.AddOrSetValue(FTables[I].TableName, Entry);',
    '  end;',
    '  FWorker:= TDLLookupWorker.Create(Self);',
    'end;',
    '',
    'destructor TDLLookupCache_SERVER.Destroy;',
    'begin',
    '  if FWorker <> nil then',
    '  begin',
    '    TDLLookupWorker(FWorker).Shutdown;',
    '    FreeAndNil(FWorker);',
    '  end;',
    '  if FDbLock <> nil then',
    '  begin',
    '    FDbLock.Enter;',
    '    try',
    '      FreeAndNil(FConn);',
    '    finally',
    '      FDbLock.Leave;',
    '    end;',
    '  end;',
    '  FParams.Free;',
    '  FDbLock.Free;',
    '  FEntries.Free;',
    '  inherited;',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.LogInfo(const pMsg: string);',
    'begin',
    '  if FLogger <> nil then FLogger.Info(LOG_PREFIX + pMsg);',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.LogError(const pMsg: string);',
    'begin',
    '  if FLogger <> nil then FLogger.Warning(LOG_PREFIX + pMsg);',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.SetConnectionParams(const pParams: TStrings);',
    'begin',
    '  FDbLock.Enter;',
    '  try',
    '    FParams.Assign(pParams);',
    '    FreeAndNil(FConn);',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.EnsurePreloaded(const pParams: TStrings);',
    'begin',
    '  if FPreloaded then Exit;',
    '  FDbLock.Enter;',
    '  try',
    '    if FPreloaded then Exit;',
    '    if (FParams.Count = 0) and (pParams <> nil) then FParams.Assign(pParams);',
    '    Preload;',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    'end;',
    '',
    '// Caller holds FDbLock.',
    'function TDLLookupCache_SERVER.OpenConnection: TFDConnection;',
    'begin',
    '  if FParams.Count = 0 then raise EDLLookupCache.Create(LOG_PREFIX + ''no connection parameters set'');',
    '  if FConn = nil then',
    '  begin',
    '    FConn:= TFDConnection.Create(nil);',
    '    FConn.Params.Assign(FParams);',
    '    FConn.LoginPrompt:= False;',
    '    FConn.ResourceOptions.SilentMode:= True;',
    '  end;',
    '  if not FConn.Connected then FConn.Connected:= True;',
    '  Result:= FConn;',
    'end;',
    '',
    '// Caller holds FDbLock. Same column list as the existing cmdTableLoad path (FIB$ metadata, no blobs);',
    '// ''*'' with blobs fetched when the metadata has no row for the table.',
    'function TDLLookupCache_SERVER.SelectColumns(const pTable: string; out pBlobs: Boolean): string;',
    'var',
    '  Def: TDatasetDef;',
    'begin',
    '  Result:= ''*'';',
    '  pBlobs:= True;',
    '  if GDatasetsDef = nil then Exit;',
    '  if not GDatasetsDef.Loaded then',
    '  try',
    '    GDatasetsDef.EnsureLoaded(FConn);',
    '  except',
    '    on E: Exception do',
    '    begin',
    '      if not FColsFailed then LogError(''FIB$ metadata not readable, SELECT * used: '' + E.Message);',
    '      FColsFailed:= True;',
    '      Exit;',
    '    end;',
    '  end;',
    '  if GDatasetsDef.GetTable(pTable, Def) and (Def.NonBlobCols <> '''') then',
    '  begin',
    '    Result:= Def.NonBlobCols;',
    '    pBlobs:= False;',
    '  end;',
    'end;',
    '',
    '// Caller holds FDbLock; pTrans is started.',
    'function TDLLookupCache_SERVER.BuildSnapshot(pTrans: TFDTransaction; const pDef: TDLLookupTableDef): TBytes;',
    'var',
    '  Qry  : TFDQuery;',
    '  MS   : TMemoryStream;',
    '  Blobs: Boolean;',
    '  SQL  : string;',
    'begin',
    '  SQL:= ''SELECT '' + SelectColumns(pDef.TableName, Blobs) + '' FROM '' + pDef.TableName;',
    '  if pDef.KeyField <> '''' then SQL:= SQL + '' ORDER BY '' + pDef.KeyField;',
    '  Qry:= TFDQuery.Create(nil);',
    '  MS := TMemoryStream.Create;',
    '  try',
    '    Qry.Connection := FConn;',
    '    Qry.Transaction:= pTrans;',
    '    Qry.SQL.Text   := SQL;',
    '    if Blobs then',
    '    begin',
    '      Qry.FetchOptions.Items:= [fiMeta, fiBlobs];',
    '      Qry.FetchOptions.Cache:= [fiMeta, fiBlobs];',
    '    end',
    '    else',
    '    begin',
    '      Qry.FetchOptions.Items:= [fiMeta];',
    '      Qry.FetchOptions.Cache:= [fiMeta];',
    '    end;',
    '    Qry.FetchOptions.Mode          := fmAll;',
    '    Qry.FetchOptions.Unidirectional:= False;',
    '    Qry.FormatOptions.OwnMapRules  := True;',
    '    Qry.FormatOptions.MapRules.Clear;',
    '    Qry.ResourceOptions.SilentMode := True;',
    '    Qry.CachedUpdates              := False;',
    '    Qry.Open;',
    '    Qry.FetchAll;',
    '    Qry.SaveToStream(MS, sfBinary);',
    '    SetLength(Result, MS.Size);',
    '    MS.Position:= 0;',
    '    if MS.Size > 0 then MS.ReadBuffer(Result[0], MS.Size);',
    '  finally',
    '    MS.Free;',
    '    Qry.Free;',
    '  end;',
    'end;',
    '',
    '// One read-only snapshot transaction for every table of pDefs; a failing table gives pOk[i] = False.',
    'function TDLLookupCache_SERVER.LoadSnapshots(const pDefs: TArray<TDLLookupTableDef>;',
    '  out pOk: TArray<Boolean>): TArray<TBytes>;',
    'var',
    '  Trans: TFDTransaction;',
    'begin',
    '  SetLength(Result, Length(pDefs));',
    '  SetLength(pOk, Length(pDefs));',
    '  FDbLock.Enter;',
    '  try',
    '    OpenConnection;',
    '    Trans:= TFDTransaction.Create(nil);',
    '    try',
    '      Trans.Connection       := FConn;',
    '      Trans.Options.ReadOnly := True;',
    '      Trans.Options.Isolation:= xiSnapshot;',
    '      Trans.StartTransaction;',
    '      try',
    '        for var I:= 0 to High(pDefs) do',
    '        try',
    '          Result[I]:= BuildSnapshot(Trans, pDefs[I]);',
    '          pOk[I]   := True;',
    '        except',
    '          on E: Exception do LogError(''load of '' + pDefs[I].TableName + '' failed: '' + E.Message);',
    '        end;',
    '      finally',
    '        Trans.Commit;',
    '      end;',
    '    finally',
    '      Trans.Free;',
    '    end;',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    'end;',
    '',
    '// Swaps every loaded snapshot in under ONE write lock. Every swap is version + 1.',
    'procedure TDLLookupCache_SERVER.SwapIn(const pDefs: TArray<TDLLookupTableDef>; const pSnaps: TArray<TBytes>;',
    '  const pOk: TArray<Boolean>; pFirstLoad: Boolean; out pCount: Integer);',
    'var',
    '  Entry: TDLLookupEntry;',
    'begin',
    '  pCount:= 0;',
    '  FLock.BeginWrite;',
    '  try',
    '    for var I:= 0 to High(pDefs) do',
    '      if (I <= High(pOk)) and (I <= High(pSnaps)) and pOk[I] and FEntries.TryGetValue(pDefs[I].TableName, Entry) then',
    '      begin',
    '        Entry.Snapshot:= pSnaps[I];',
    '        Entry.Version := Entry.Version + 1;',
    '        Entry.Loaded  := True;',
    '        FEntries[pDefs[I].TableName]:= Entry;',
    '        Inc(pCount);',
    '      end;',
    '  finally',
    '    FLock.EndWrite;',
    '  end;',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.Preload;',
    'var',
    '  Snaps: TArray<TBytes>;',
    '  Ok   : TArray<Boolean>;',
    '  N    : Integer;',
    'begin',
    '  FDbLock.Enter;',
    '  try',
    '    Snaps:= LoadSnapshots(FTables, Ok);',
    '    SwapIn(FTables, Snaps, Ok, True, N);',
    '    FPreloaded:= True;',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    '  LogInfo(Format(''preloaded %d of %d tables'', [N, Length(FTables)]));',
    'end;',
    '',
    'function TDLLookupCache_SERVER.TryAnswer(const pTable: string; pClientVersion: Int64; out pPayload: TBytes;',
    '  out pVersion: Int64): Boolean;',
    'var',
    '  Entry: TDLLookupEntry;',
    'begin',
    '  Result  := False;',
    '  pPayload:= nil;',
    '  pVersion:= -1;',
    '  FLock.BeginRead;',
    '  try',
    '    if not FEntries.TryGetValue(pTable.ToUpper, Entry) then Exit;',
    '    if not Entry.Loaded then Exit;',
    '    pVersion:= Entry.Version;',
    '    if pClientVersion <> pVersion then pPayload:= Entry.Snapshot;',
    '    Result:= True;',
    '  finally',
    '    FLock.EndRead;',
    '  end;',
    'end;',
    '',
    'procedure TDLLookupCache_SERVER.Invalidate(const pTable: string);',
    'var',
    '  Key  : string;',
    '  Entry: TDLLookupEntry;',
    '  Queue: Boolean;',
    'begin',
    '  Key  := pTable.ToUpper;',
    '  Queue:= False;',
    '  FLock.BeginWrite;',
    '  try',
    '    if FEntries.TryGetValue(Key, Entry) and not Entry.Pending then',
    '    begin',
    '      Entry.Pending:= True;',
    '      FEntries[Key]:= Entry;',
    '      Queue:= True;',
    '    end;',
    '  finally',
    '    FLock.EndWrite;',
    '  end;',
    '  if Queue then TDLLookupWorker(FWorker).Enqueue(Key);',
    'end;',
    '',
    '// Runs on the worker. Pending is cleared BEFORE the read, so a write committed during the read queues again.',
    '// Load + swap hold FDbLock, so a reload-all can never be overtaken by an older single-table snapshot.',
    'procedure TDLLookupCache_SERVER.ReloadOne(const pTable: string);',
    'var',
    '  Entry: TDLLookupEntry;',
    '  Defs : TArray<TDLLookupTableDef>;',
    '  Snaps: TArray<TBytes>;',
    '  Ok   : TArray<Boolean>;',
    '  N    : Integer;',
    'begin',
    '  FLock.BeginWrite;',
    '  try',
    '    if not FEntries.TryGetValue(pTable, Entry) then Exit;',
    '    Entry.Pending:= False;',
    '    FEntries[pTable]:= Entry;',
    '  finally',
    '    FLock.EndWrite;',
    '  end;',
    '  Defs:= [Entry.Def];',
    '  FDbLock.Enter;',
    '  try',
    '    Snaps:= LoadSnapshots(Defs, Ok);',
    '    SwapIn(Defs, Snaps, Ok, False, N);',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    'end;',
    '',
    'function TDLLookupCache_SERVER.ReloadAll: Integer;',
    'var',
    '  Snaps: TArray<TBytes>;',
    '  Ok   : TArray<Boolean>;',
    'begin',
    '  FDbLock.Enter;',
    '  try',
    '    Snaps:= LoadSnapshots(FTables, Ok);',
    '    SwapIn(FTables, Snaps, Ok, False, Result);',
    '    FPreloaded:= True;',
    '  finally',
    '    FDbLock.Leave;',
    '  end;',
    '  LogInfo(Format(''reload-all: %d of %d tables'', [Result, Length(FTables)]));',
    'end;',
    '',
    'function TDLLookupCache_SERVER.TableVersion(const pTable: string): Int64;',
    'var',
    '  Entry: TDLLookupEntry;',
    'begin',
    '  FLock.BeginRead;',
    '  try',
    '    if not FEntries.TryGetValue(pTable.ToUpper, Entry) then Exit(-1);',
    '    Result:= if Entry.Loaded then Entry.Version else 0;',
    '  finally',
    '    FLock.EndRead;',
    '  end;',
    'end;',
    '',
    'initialization',
    '',
    'finalization',
    '  SetDLLookupCacheServer(nil);',
    '',
    'end.'
  );

type
  TTableKey = record
    Table: string;
    Key: string;
  end;

{ The tables of the unit with their key columns: the options' list, else every lookup table of the repository. }
function RegisteredTables(pRepo: TFDConnection; const pOptions: TLookupLayerOptions): TArray<TTableKey>;
var
  Info: TArray<TLookupTableInfo>;
  Name: string;
  List: TList<TTableKey>;
  Item: TTableKey;
begin
  Info:= LookupTables(pRepo, pOptions.Settings);
  List:= TList<TTableKey>.Create;
  try
    if Length(pOptions.Tables) = 0 then
    begin
      for var Lookup in Info do
      begin
        Item.Table:= Lookup.Table;
        Item.Key:= if Lookup.KeyColumn = '' then DEFAULT_KEY else Lookup.KeyColumn;
        List.Add(Item);
      end;
    end
    else
    begin
      for var Entry in pOptions.Tables do
      begin
        Name:= Trim(Entry);
        Item.Table:= UpperCase(Name);
        Item.Key:= DEFAULT_KEY;
        for var Elem in Info do
        begin
          if SameText(Elem.Table, Name) and (Elem.KeyColumn <> '') then
            Item.Key:= Elem.KeyColumn;
        end;
        if Name <> '' then
          List.Add(Item);
      end;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

function RegionBody(const pTables: TArray<TTableKey>): string;
var
  I: Integer;
  Sep: string;
begin
  Result:= Format('  DL_LOOKUP_TABLES: array[0..%d] of TDLLookupTableDef = (', [High(pTables)]) + EOL;
  for I:= 0 to High(pTables) do
  begin
    Sep:= if I < High(pTables) then ',' else '';
    Result:= Result + Format('    (TableName: ''%s''; KeyField: ''%s'')', [pTables[I].Table, pTables[I].Key]) +
      Sep + EOL;
  end;
  Result:= Result + '  );' + EOL;
end;

{ The unit writes each name as an unquoted SQL identifier and inside a Pascal literal, so only a plain identifier is safe:
  anything else (a quote, a space, a hyphen) is refused here rather than escaped into code the server runs. }
procedure CheckPlainIdentifiers(const pTables: TArray<TTableKey>);
var
  Item: TTableKey;

  procedure CheckOne(const pName, pWhat: string);
  var
    C: Char;
    I: Integer;
  begin
    I:= 0;
    for C in pName do
    begin
      Inc(I);
      if not (CharInSet(C, ['A'..'Z', 'a'..'z', '_']) or ((I > 1) and CharInSet(C, ['0'..'9', '$']))) then
        raise EOrmGenError.Create('gen-lookup-layer: ' + pWhat + ' "' + pName + '" is not a plain identifier (letters, digits, _ and $; ' +
          'it must start with a letter or _): the generated server unit writes it unquoted');
    end;
    if (pName = '') or (Length(pName) > MAX_IDENT) then
      raise EOrmGenError.Create('gen-lookup-layer: ' + pWhat + ' "' + pName + '" is empty or longer than ' + IntToStr(MAX_IDENT) + ' characters');
  end;

begin
  for Item in pTables do
  begin
    CheckOne(Item.Table, 'table name');
    CheckOne(Item.Key, 'key column');
  end;
end;

function Orm3LookupServerUnit(pRepo: TFDConnection; const pOptions: TLookupLayerOptions): string;
var
  Tables: TArray<TTableKey>;
begin
  Tables:= RegisteredTables(pRepo, pOptions);
  CheckPlainIdentifiers(Tables);
  if Length(Tables) = 0 then
    Exit('');
  Result:= string.Join(EOL, SERVER_HEAD_LINES) + EOL + RegionBody(Tables) + string.Join(EOL, SERVER_TAIL_LINES) + EOL;
end;

procedure Orm3LookupOwnerSteps(const pOptions: TLookupLayerOptions; pSteps: TStrings);
var
  T: string;
begin
  pSteps.Add('add to uPipeSessionBuilder.HandleTableLoad (top; uDLLookupCache_SERVER in the implementation uses): ' +
    'if DLLookupAnswerTableLoad(APayload, AThreadStorage.DataBase.Params, ARspPayload) then begin ' +
    'ARspCmd:= rspData; Exit; end;');
  pSteps.Add('add to the server start (ServiceStart): SetDLLookupCacheServer(TDLLookupCache_SERVER.Create(Logger)); ' +
    'the first table-load request runs Preload; ServiceStop: SetDLLookupCacheServer(nil)');
  if Length(pOptions.Tables) = 0 then
  begin
    pSteps.Add('add to every server write path of a table in region DL-LOOKUP-TABLES, after the commit: ' +
      'DLLookupCacheServer.Invalidate(<TABLE>) -- in the same try/except as the table-changed push');
  end
  else
  begin
    for T in pOptions.Tables do
    begin
      pSteps.Add('add to the server write path of ' + UpperCase(Trim(T)) + ', after the commit: ' +
        'DLLookupCacheServer.Invalidate(''' + UpperCase(Trim(T)) + ''')');
    end;
  end;
  pSteps.Add('add to the client start (after the pipe connection exists): ' +
    'SetDLLookupLayer(TDLLookupLayer_ORM3_CLIENT.Create(<pipe connection>, <logger>)); ' +
    'add DLLookupLayerIntf to the uses of every form that wires lookups');
  pSteps.Add('add to the client main form: a "Reload lookup tables" action whose handler calls DLReloadServerLookups');
end;

end.
