unit DRagLint.Query.CallerSites;

/// <summary>The places that call or use one symbol in ONE index, each with its routine: the rows the callers view and the answer over a
/// project group are made of.</summary>
/// <remarks>Adds nothing of its own to FindResolvedCallers, DispatchCallersOf and DfmEventBindingsOf. Read-only.</remarks>

interface

uses
  FireDAC.Comp.Client,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

const
  /// <summary>Kinds of symbol that are called.</summary>
  ROUTINE_KINDS = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  /// <summary>Kinds of symbol that are read and written.</summary>
  VALUE_KINDS = [skProperty, skField, skVarDecl, skConstDecl, skEnumValue];
  /// <summary>How a site uses the symbol: it calls it.</summary>
  HOW_CALL = 'call';
  /// <summary>It takes its address (`Button.OnClick := GoClick`).</summary>
  HOW_ADDRESS = 'address';
  /// <summary>A form file binds it to an event.</summary>
  HOW_EVENT = 'event';
  /// <summary>It reads the value.</summary>
  HOW_READ = 'read';
  /// <summary>It writes the value.</summary>
  HOW_WRITE = 'write';

type
  /// <summary>One place.</summary>
  TCallerSite = record
    /// <summary>The routine around the place; 0 = unit level, or a form file.</summary>
    EnclosingId: Int64;
    /// <summary>Its full name; the unit's name at unit level; form.component.property for a form file.</summary>
    Caller: string;
    /// <summary>Full path.</summary>
    FilePath: string;
    /// <summary>1-based line of the place.</summary>
    Line: Integer;
    /// <summary>call, address, event, read, write (or the access mode the index holds).</summary>
    How: string;
    /// <summary>False when the resolver had several candidates.</summary>
    Sure: Boolean;
    /// <summary>The interface method the call goes through; '' for a direct one.</summary>
    Via: string;
  end;

/// <summary>The connection of a store.</summary>
/// <param name="pStore">The index.</param>
/// <returns>nil when the store is not the SQLite one.</returns>
function ConnectionOf(const pStore: ISymbolStore): TFDConnection;

/// <summary>A closed query over an index.</summary>
/// <param name="pStore">The SQLite index.</param>
/// <param name="pSql">The statement.</param>
/// <returns>A new query; the caller owns it.</returns>
function NewIndexQuery(const pStore: ISymbolStore; const pSql: string): TFDQuery;

/// <summary>Whether an index has a table; an older one may lack it.</summary>
/// <param name="pStore">The SQLite index.</param>
/// <param name="pName">The table.</param>
/// <returns>True when it is there.</returns>
function HasIndexTable(const pStore: ISymbolStore; const pName: string): Boolean;

/// <summary>A text that changes with every write to an index, by this process or by another one.</summary>
/// <param name="pStore">The SQLite index.</param>
/// <returns>The text; it says nothing by itself. Empty for a store that is not the SQLite one.</returns>
function IndexState(const pStore: ISymbolStore): string;

/// <summary>The places that use a symbol this index declares.</summary>
/// <param name="pStore">The index.</param>
/// <param name="pSymbol">A routine, property, field, variable or constant of it.</param>
/// <returns>Calls, addresses, reads and writes, then calls through an interface, then form events.</returns>
function CallerSitesOf(const pStore: ISymbolStore; const pSymbol: TSymbol): TArray<TCallerSite>;

/// <summary>The places that use a symbol another index declares (the platform library).</summary>
/// <param name="pStore">The project's index.</param>
/// <param name="pQName">The full name as the library declares it; any case.</param>
/// <returns>One site per place in the source, by file and line. The index holds the name only, not which overload.</returns>
function ExternalCallerSitesOf(const pStore: ISymbolStore; const pQName: string): TArray<TCallerSite>;

/// <summary>How a reference uses a symbol another index declares.</summary>
/// <param name="pKind">Kind of the reference.</param>
/// <param name="pExternalKind">What the index says of its target.</param>
/// <returns>HOW_WRITE, HOW_ADDRESS, HOW_READ, or HOW_CALL for all others.</returns>
function ExternalHow(const pKind, pExternalKind: string): string;

/// <summary>Tells an index whose calls into libraries are bound from one that was built without the library.</summary>
/// <param name="pStore">A project's index.</param>
/// <returns>False: ExternalCallerSitesOf finds nothing there, which does not mean that nobody calls the library.</returns>
function IsBoundToLibrary(const pStore: ISymbolStore): Boolean;

/// <summary>Counts the places that call a name and are tied to no symbol.</summary>
/// <param name="pStore">A project's index.</param>
/// <param name="pName">The bare name; any case.</param>
/// <returns>Places in the source; each may mean any symbol of that name.</returns>
function UnboundPlacesOf(const pStore: ISymbolStore; const pName: string): Integer;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Query.Callers,
  DRagLint.Query.DfmRefs,
  DRagLint.Storage.SQLite;

const
  SURE = 'certain';
  AMBIGUOUS_CONFIDENCE = 'ambiguous';
  { schema_meta: the libraries the calls of this index were resolved against }
  EXTERNAL_STORES_KEY = 'external_stores';
  EXTERNAL_KIND_VALUE = 'value';
  EXTERNAL_KIND_PROC_VALUE = 'proc-value';

function ConnectionOf(const pStore: ISymbolStore): TFDConnection;
begin
  Result:= if pStore is TSQLiteSymbolStore then (pStore as TSQLiteSymbolStore).GetConnection else nil;
end;

function NewIndexQuery(const pStore: ISymbolStore; const pSql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= ConnectionOf(pStore);
  Result.SQL.Text:= pSql;
end;

function HasIndexTable(const pStore: ISymbolStore; const pName: string): Boolean;
begin
  var Found: Variant:= ScalarWide(ConnectionOf(pStore), 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = :n', [pName]);
  Result:= Found > 0;
end;

function IndexState(const pStore: ISymbolStore): string;
begin
  if ConnectionOf(pStore) = nil then Exit('');
  { data_version counts the commits of other connections, total_changes the rows written by this one }
  var Others: Variant:= ConnectionOf(pStore).ExecSQLScalar('PRAGMA data_version');
  var Own: Variant:= ConnectionOf(pStore).ExecSQLScalar('SELECT total_changes()');
  Result:= Format('%s/%s', [string(Others), string(Own)]);
end;

function CallerName(const pQName, pFile: string): string;
begin
  Result:= if pQName <> '' then pQName else TPath.GetFileNameWithoutExtension(pFile);
end;

procedure AddDispatchAndEvents(const pStore: ISymbolStore; const pSymbol: TSymbol; pSites: TList<TCallerSite>);
begin
  var Site: TCallerSite;
  for var Row in DispatchCallersOf(pStore, pSymbol.Id) do
  begin
    Site.EnclosingId:= Row.EnclosingSymbolId;
    Site.Caller:= CallerName(Row.CallerQName, Row.FullPath);
    Site.FilePath:= Row.FullPath;
    Site.Line:= Row.CallSiteLine;
    Site.How:= HOW_CALL;
    Site.Sure:= (Row.Confidence = SURE) and (Row.ViaEdge <> AMBIGUOUS_CONFIDENCE);
    Site.Via:= Row.Via;
    pSites.Add(Site);
  end;
  if (pSymbol.Kind <> skMethod) or (ConnectionOf(pStore) = nil) then
    Exit;
  for var Binding in DfmEventBindingsOf(ConnectionOf(pStore), pSymbol.QualifiedName) do
  begin
    Site.EnclosingId:= 0;
    Site.Caller:= Format('%s.%s.%s', [Binding.TargetRoot, Binding.ObjectName, Binding.PropName]);
    Site.FilePath:= Binding.FilePath;
    Site.Line:= Binding.Line;
    Site.How:= HOW_EVENT;
    Site.Sure:= True;
    Site.Via:= '';
    pSites.Add(Site);
  end;
end;

function CallerSitesOf(const pStore: ISymbolStore; const pSymbol: TSymbol): TArray<TCallerSite>;
begin
  var Sites:= TList<TCallerSite>.Create;
  try
    var Site: TCallerSite;
    for var Caller in pStore.FindResolvedCallers(pSymbol.Id) do
    begin
      Site.EnclosingId:= Caller.EnclosingSymbolId;
      Site.Caller:= CallerName(Caller.EnclosingQName, Caller.FullPath);
      Site.FilePath:= Caller.FullPath;
      Site.Line:= Caller.CallSiteLine;
      Site.How:= if Caller.EdgeKind <> '' then HOW_ADDRESS else if Caller.Mode <> '' then Caller.Mode else HOW_CALL;
      Site.Sure:= Caller.Confidence = SURE;
      Site.Via:= '';
      Sites.Add(Site);
    end;
    if pSymbol.Kind in ROUTINE_KINDS then
      AddDispatchAndEvents(pStore, pSymbol, Sites);
    Result:= Sites.ToArray;
  finally
    Sites.Free;
  end;
end;

function ExternalHow(const pKind, pExternalKind: string): string;
begin
  Result:= if pKind = HOW_WRITE then HOW_WRITE else if pExternalKind = EXTERNAL_KIND_PROC_VALUE then HOW_ADDRESS
    else if (pExternalKind = EXTERNAL_KIND_VALUE) or (pExternalKind = EXTERNAL_KIND_TYPE) or (pExternalKind = EXTERNAL_KIND_NAMESPACE) then HOW_READ else HOW_CALL;
end;

function ExternalCallerSitesOf(const pStore: ISymbolStore; const pQName: string): TArray<TCallerSite>;
begin
  Result:= nil;
  if ConnectionOf(pStore) = nil then
    Exit;
  var Sites:= TList<TCallerSite>.Create;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ConnectionOf(pStore);
    { a call through a receiver is two references at one place (call, member-access): the first by kind stands for both }
    Q.SQL.Text:= 'SELECT r.enclosing_symbol_id, s.qualified_name, f.path, r.start_line, r.start_col, r.kind, r.external_kind FROM refs r ' +
      'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
      'WHERE r.external_target = :q COLLATE NOCASE AND r.kind <> ''type_use'' AND IFNULL(r.external_kind, '''') NOT IN (''intrinsic'', ''namespace'') ' +
      'ORDER BY f.path, r.start_line, r.start_col, r.kind';
    Q.ParamByName('q').AsWideString:= pQName;
    Q.Open;
    var LastPlace:= '';
    while not Q.Eof do
    begin
      var Site: TCallerSite;
      Site.EnclosingId:= Q.Fields[0].AsLargeInt;
      Site.FilePath:= Q.Fields[2].AsString;
      Site.Caller:= CallerName(Q.Fields[1].AsString, Site.FilePath);
      Site.Line:= Q.Fields[3].AsInteger;
      Site.How:= ExternalHow(Q.Fields[5].AsString, Q.Fields[6].AsString);
      Site.Sure:= True;
      Site.Via:= '';
      var Place:= Format('%s|%d|%d', [Site.FilePath, Site.Line, Q.Fields[4].AsInteger]);
      if Place <> LastPlace then
        Sites.Add(Site);
      LastPlace:= Place;
      Q.Next;
    end;
    Result:= Sites.ToArray;
  finally
    Q.Free;
    Sites.Free;
  end;
end;

function IsBoundToLibrary(const pStore: ISymbolStore): Boolean;
begin
  Result:= pStore.GetMetaValue(EXTERNAL_STORES_KEY) <> '';
end;

function UnboundPlacesOf(const pStore: ISymbolStore; const pName: string): Integer;
begin
  Result:= 0;
  if ConnectionOf(pStore) = nil then
    Exit;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ConnectionOf(pStore);
    Q.SQL.Text:= 'SELECT COUNT(DISTINCT file_id || '':'' || start_line || '':'' || start_col) FROM refs WHERE name_text = :n COLLATE NOCASE ' +
      'AND symbol_id IS NULL AND external_target IS NULL AND kind IN (''call'', ''member-access'', ''read'', ''write'')';
    Q.ParamByName('n').AsWideString:= pName;
    Q.Open;
    Result:= Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

end.