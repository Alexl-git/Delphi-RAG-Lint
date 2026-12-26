unit DRagLint.Query.FileCallers;

/// <summary>How often each routine of one file is called, for the whole file at once: the numbers behind the notes `[2 callers]`
/// in the editor.</summary>
/// <remarks>The rows are those of FindResolvedCallers and DispatchCallersOf, which `query find-callers --qname` lists, counted by
/// one grouped statement per file instead of one search per routine. A change of a caller arm of FindResolvedCallers belongs here
/// too; DLTester DLT.V290w41.CallerCounts compares both. Read-only.</remarks>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>Callers of one routine on one line of source.</summary>
  TRoutineCallerLine = record
    /// <summary>The routine; the id holds in its own index only.</summary>
    SymbolId: Int64;
    /// <summary>The caller's file, full path.</summary>
    FilePath: string;
    /// <summary>1-based line of the call.</summary>
    Line: Integer;
    /// <summary>Calls on that line.</summary>
    Count: Integer;
  end;

  /// <summary>What an index holds of a name beside bound calls.</summary>
  TLooseCalls = record
    /// <summary>Places that are tied to no symbol and may call the routine.</summary>
    Possible: Integer;
    /// <summary>Events of the unit's own form file that run it.</summary>
    Events: Integer;
  end;

/// <summary>The callers of every routine a file declares.</summary>
/// <param name="pStore">The index.</param>
/// <param name="pFileId">The file in that index.</param>
/// <returns>One row per routine and calling line; a routine without a caller has none.</returns>
/// <remarks>Calls through an interface the routine implements are in it, as in `find-callers --qname`.</remarks>
function RoutineCallerLines(const pStore: ISymbolStore; pFileId: Int64): TArray<TRoutineCallerLine>;

/// <summary>For routines without a bound caller: the places that may call them all the same, and their form events.</summary>
/// <param name="pStore">The index.</param>
/// <param name="pRoutines">Routines of one file.</param>
/// <param name="pBetween">Called between two statements, so that a server can answer something else; may be nil.</param>
/// <returns>One entry per routine, in the order given.</returns>
/// <remarks>Left out: a place whose target or whose receiver's type is known to be another one, `inherited X` (its ancestor is
/// outside the index), a local variable or parameter of that name, a write, a use as a type.</remarks>
function LooseCallsOf(const pStore: ISymbolStore; const pRoutines: TArray<TSymbol>; const pBetween: TProc): TArray<TLooseCalls>;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.Query.Callers,
  DRagLint.Query.CallerSites;

const
  ROUTINES_OF_FILE = 'SELECT id FROM symbols WHERE file_id = :f AND kind IN (''procedure'',''function'',''method'',''constructor'',''destructor'')';
  { names per statement of LooseCallsOf }
  NAME_BATCH = 64;

{ CROSS JOIN fixes the order: from the few routines of the file to their edges, never from all edges to the file. }
function CallerLinesSql(pMemberAccesses, pHostBindings: Boolean): string;
const
  EDGES = 'SELECT t.id AS sym, ce.ref_id AS ref FROM t CROSS JOIN call_edges ce ON ce.target_symbol_id = t.id';
  BOUND_USES = ' UNION ALL SELECT t.id, r.id FROM t CROSS JOIN refs r ON r.symbol_id = t.id WHERE r.kind IN (''read'',''member-access'',''write'') '
    + 'AND NOT EXISTS (SELECT 1 FROM call_edges c2 WHERE c2.ref_id = r.id)';
  NO_MEMBER = ' AND NOT EXISTS (SELECT 1 FROM member_accesses m2 WHERE m2.ref_id = r.id)';
  HOST_BOUND = ' UNION ALL SELECT t.id, r.id FROM t CROSS JOIN ref_host_bindings hb ON hb.symbol_id = t.id JOIN refs r ON r.id = hb.ref_id '
    + 'WHERE r.symbol_id IS NULL AND r.kind IN (''call'',''read'',''member-access'',''write'') '
    + 'AND NOT EXISTS (SELECT 1 FROM call_edges c3 WHERE c3.ref_id = r.id)';
begin
  Result:= 'WITH t AS (' + ROUTINES_OF_FILE + '), u AS (' + EDGES + BOUND_USES + (if pMemberAccesses then NO_MEMBER else '') + (if pHostBindings then HOST_BOUND else '') + ') '
    + 'SELECT g.sym, f.path, g.line, g.n FROM (SELECT u.sym AS sym, r.file_id AS fid, r.start_line AS line, COUNT(*) AS n '
    + 'FROM u CROSS JOIN refs r ON r.id = u.ref GROUP BY u.sym, r.file_id, r.start_line) g JOIN files f ON f.id = g.fid';
end;

function HasTable(pConn: TFDConnection; const pName: string): Boolean;
begin
  var Found: Variant:= pConn.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = :n', [pName]);
  Result:= Found > 0;
end;

function NewQuery(const pStore: ISymbolStore; const pSql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= ConnectionOf(pStore);
  Result.SQL.Text:= pSql;
end;

{ The routines of the file that implement or override something: only they can be reached through an interface. }
function DispatchedRoutines(const pStore: ISymbolStore; pFileId: Int64): TArray<Int64>;
begin
  Result:= nil;
  if not HasTable(ConnectionOf(pStore), 'dispatch_edges') then Exit;
  var Ids: TList<Int64>:= TList<Int64>.Create;
  var Q: TFDQuery:= NewQuery(pStore, 'SELECT DISTINCT d.impl_symbol_id FROM (' + ROUTINES_OF_FILE + ') t CROSS JOIN dispatch_edges d ON d.impl_symbol_id = t.id');
  try
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.Open;
    while not Q.Eof do
    begin
      Ids.Add(Q.Fields[0].AsLargeInt);
      Q.Next;
    end;
    Result:= Ids.ToArray;
  finally
    Q.Free;
    Ids.Free;
  end;
end;

function RoutineCallerLines(const pStore: ISymbolStore; pFileId: Int64): TArray<TRoutineCallerLine>;
begin
  Result:= nil;
  if ConnectionOf(pStore) = nil then Exit;
  var Rows: TList<TRoutineCallerLine>:= TList<TRoutineCallerLine>.Create;
  var Q: TFDQuery:= NewQuery(pStore, CallerLinesSql(HasTable(ConnectionOf(pStore), 'member_accesses'), HasTable(ConnectionOf(pStore), 'ref_host_bindings')));
  try
    var Row: TRoutineCallerLine;
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.Open;
    var Sym : TField:= Q.FieldByName('sym');
    var Path: TField:= Q.FieldByName('path');
    var Line: TField:= Q.FieldByName('line');
    var N   : TField:= Q.FieldByName('n');
    while not Q.Eof do
    begin
      Row.SymbolId:= Sym.AsLargeInt;
      Row.FilePath:= Path.AsString;
      Row.Line    := Line.AsInteger;
      Row.Count   := N.AsInteger;
      Rows.Add(Row);
      Q.Next;
    end;
    for var Id: Int64 in DispatchedRoutines(pStore, pFileId) do
      for var Via: TQueryCallerRow in DispatchCallersOf(pStore, Id) do
      begin
        Row.SymbolId:= Id;
        Row.FilePath:= Via.FullPath;
        Row.Line    := Via.CallSiteLine;
        Row.Count   := 1;
        Rows.Add(Row);
      end;
    Result:= Rows.ToArray;
  finally
    Q.Free;
    Rows.Free;
  end;
end;

type
  { The loose places of one name: how many by the type of the receiver, '' = unknown. }
  TLooseName = class
    ByReceiver: TDictionary<string, Integer>;
    { form file, lower case -> events }
    Events: TDictionary<string, Integer>;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TLooseName.Create;
begin
  inherited Create;
  ByReceiver:= TDictionary<string, Integer>.Create;
  Events:= TDictionary<string, Integer>.Create;
end;

destructor TLooseName.Destroy;
begin
  Events.Free;
  ByReceiver.Free;
  inherited Destroy;
end;

{ One place can hold two references (a call and a member access); it is loose only when none of them is bound. }
function LooseSql(pNames: Integer): string;
const
  BOUND = 'MAX(r.symbol_id IS NOT NULL OR r.external_target IS NOT NULL OR EXISTS (SELECT 1 FROM call_edges c WHERE c.ref_id = r.id))';
  A_LOCAL = 'EXISTS (SELECT 1 FROM symbols l WHERE l.parent_id = r.enclosing_symbol_id AND l.name = r.name_text COLLATE NOCASE '
    + 'AND l.kind IN (''local_var'',''param'',''var'',''const''))';
begin
  var Sql: TStringBuilder:= TStringBuilder.Create;
  try
    Sql.Append('WITH n(i, nm) AS (VALUES ');
    for var I: Integer:= 0 to pNames - 1 do Sql.Append(if I = 0 then '(' else ', (').Append(I).Append(', :n').Append(I).Append(')');
    Sql.Append(') SELECT s.i, s.ev, s.rty, CASE WHEN s.ev THEN f.path ELSE '''' END AS form, COUNT(*) AS n FROM (')
      .Append('SELECT n.i AS i, r.file_id AS fid, MAX(r.kind = ''event-binding'') AS ev, MAX(IFNULL(r.receiver_type_text, '''')) AS rty, ')
      .Append(BOUND).Append(' AS bound FROM n CROSS JOIN refs r ON r.name_text = n.nm COLLATE NOCASE ')
      .Append('WHERE r.kind IN (''call'',''member-access'',''read'',''event-binding'') AND IFNULL(r.receiver_text, '''') <> ''inherited'' COLLATE NOCASE ')
      .Append('AND NOT (r.kind = ''read'' AND ').Append(A_LOCAL).Append(') ')
      .Append('GROUP BY n.i, r.file_id, r.start_line, r.start_col) s JOIN files f ON f.id = s.fid WHERE s.ev OR NOT s.bound GROUP BY 1, 2, 3, 4');
    Result:= Sql.ToString;
  finally
    Sql.Free;
  end;
end;

procedure ReadLooseNames(const pStore: ISymbolStore; const pNames: TArray<string>; pInto: TObjectDictionary<string, TLooseName>);
begin
  var Q: TFDQuery:= NewQuery(pStore, LooseSql(Length(pNames)));
  try
    for var I: Integer:= 0 to High(pNames) do
    begin
      Q.ParamByName('n' + IntToStr(I)).AsWideString:= pNames[I];
      pInto.Add(pNames[I], TLooseName.Create);
    end;
    Q.Open;
    var FormFile: TField:= Q.FieldByName('form');
    var Places: TField:= Q.FieldByName('n');
    var ReceiverType: TField:= Q.FieldByName('rty');
    while not Q.Eof do
    begin
      var One: TLooseName:= pInto[pNames[Q.Fields[0].AsInteger]];
      if Q.Fields[1].AsInteger <> 0 then One.Events.AddOrSetValue(LowerCase(FormFile.AsString), Places.AsInteger)
      else
      begin
        { 'TOrderList.Items[]' is the path of a type nobody found, not a type }
        var Receiver: string:= LowerCase(ReceiverType.AsString);
        if Receiver.IndexOfAny(['[', '(']) >= 0 then Receiver:= '';
        var Already: Integer;
        if not One.ByReceiver.TryGetValue(Receiver, Already) then Already:= 0;
        One.ByReceiver.AddOrSetValue(Receiver, Already + Places.AsInteger);
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function LooseCallsOf(const pStore: ISymbolStore; const pRoutines: TArray<TSymbol>; const pBetween: TProc): TArray<TLooseCalls>;

  function Value(pMap: TDictionary<string, Integer>; const pKey: string): Integer;
  begin
    if not pMap.TryGetValue(pKey, Result) then Result:= 0;
  end;

begin
  SetLength(Result, Length(pRoutines));
  if (Length(pRoutines) = 0) or (ConnectionOf(pStore) = nil) then Exit;
  var Names: TObjectDictionary<string, TLooseName>:= TObjectDictionary<string, TLooseName>.Create([doOwnsValues]);
  var Wanted: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var S: TSymbol in pRoutines do Wanted.AddOrSetValue(LowerCase(S.Name), True);
    var All: TArray<string>:= Wanted.Keys.ToArray;
    var At: Integer:= 0;
    while At < Length(All) do
    begin
      if Assigned(pBetween) then pBetween();
      ReadLooseNames(pStore, Copy(All, At, NAME_BATCH), Names);
      Inc(At, NAME_BATCH);
    end;
    var Form: string:= LowerCase(ChangeFileExt(pStore.GetFilePath(pRoutines[0].FileId), '.dfm'));
    for var I: Integer:= 0 to High(pRoutines) do
    begin
      var One: TLooseName;
      if not Names.TryGetValue(LowerCase(pRoutines[I].Name), One) then Continue; { cannot be: each name was asked for }
      var Owner: string:= if pRoutines[I].ParentId > 0 then LowerCase(pStore.GetSymbolById(pRoutines[I].ParentId).Name) else '';
      Result[I].Possible:= Value(One.ByReceiver, '');
      if Owner <> '' then Inc(Result[I].Possible, Value(One.ByReceiver, Owner));
      Result[I].Events:= if pRoutines[I].Kind = skMethod then Value(One.Events, Form) else 0;
    end;
  finally
    Wanted.Free;
    Names.Free;
  end;
end;

end.
