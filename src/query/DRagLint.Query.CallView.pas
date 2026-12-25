unit DRagLint.Query.CallView;

/// <summary>The answers behind the callers view (RAD Studio plugin and DL Console): which symbol a place means, who calls it, what it
/// calls, where it is used, and which form events and tests reach it.</summary>
/// <remarks>Assembles what the shared queries say and computes no caller of its own: BindUsageAt / TTypeAtResolver (the place),
/// ISymbolStore.FindResolvedCallers + DispatchCallersOf + DfmEventBindingsOf (callers), GetCallEdgesFromSymbol +
/// GetUnresolvedCallsFromSymbol (callees), BoundUsageRefs (uses), WalkCallers (events and tests, the walk of the tested-by chart).
/// Read-only. Not thread-safe: the thread that owns the stores calls it. Lines are 1-based.</remarks>

interface

uses
  System.JSON,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

const
  /// <summary>Rows of one list at most; `total` always counts all of them.</summary>
  CALL_VIEW_ROWS_MAX = 200;
  /// <summary>Routines the walk up to events and tests reaches at most.</summary>
  CALL_VIEW_WALK_MAX = 5000;

type
  /// <summary>What is known about a place.</summary>
  TCallViewState = (
    /// <summary>One symbol.</summary>
    cvsFound,
    /// <summary>Several symbols carry the name and nothing decides between them.</summary>
    cvsAmbiguous,
    /// <summary>The place names nothing of the index and lies in no routine.</summary>
    cvsNone,
    /// <summary>The file is not in the index.</summary>
    cvsNotIndexed);

  /// <summary>Which way a level of the tree goes.</summary>
  TCallViewDirection = (
    /// <summary>Who calls it.</summary>
    cvdCallers,
    /// <summary>What it calls.</summary>
    cvdCallees);

  /// <summary>A symbol and the index it is declared in.</summary>
  TCallViewSymbol = record
    /// <summary>The declaration. Id 0 with a QualifiedName: a library symbol no open index declares.</summary>
    Symbol: TSymbol;
    /// <summary>The index of the declaration; nil when Id is 0.</summary>
    Store: ISymbolStore;
  end;

  /// <summary>The answer to "what does this place mean".</summary>
  TCallViewSubject = record
    State: TCallViewState;
    /// <summary>The name under the cursor; '' for a blank or a keyword.</summary>
    Word: string;
    /// <summary>The symbol; valid for cvsFound.</summary>
    Found: TCallViewSymbol;
    /// <summary>The index of the file: calls are looked for there.</summary>
    Home: ISymbolStore;
    /// <summary>The symbols of that name; filled for cvsAmbiguous, CALL_VIEW_ROWS_MAX at most.</summary>
    Candidates: TArray<TCallViewSymbol>;
    /// <summary>How many there are.</summary>
    CandidateCount: Integer;
  end;

/// <summary>What a place in a file means.</summary>
/// <param name="pStores">The open indexes that answer for the file, project first.</param>
/// <param name="pFile">Full path.</param>
/// <param name="pWord">The identifier at the place; ''.</param>
/// <param name="pLine">1-based line.</param>
/// <param name="pCol">1-based column.</param>
/// <returns>The symbol the index binds there. A local variable, a parameter, a keyword and a blank mean the routine around them (or the
/// type, outside a routine). A name nothing binds is found when one symbol carries it, else ambiguous: never a guess.</returns>
function CallViewSubjectAt(const pStores: TArray<ISymbolStore>; const pFile, pWord: string; pLine, pCol: Integer): TCallViewSubject;

/// <summary>The symbol of a name, as a user types it.</summary>
/// <param name="pStores">The open indexes, project first; the first one that knows the name answers.</param>
/// <param name="pName">A bare name, or a full one (Unit.TType.Member).</param>
/// <returns>Found for one symbol, ambiguous for several, else none.</returns>
function CallViewSubjectNamed(const pStores: TArray<ISymbolStore>; const pName: string): TCallViewSubject;

/// <summary>The symbol of an earlier answer.</summary>
/// <param name="pStores">The open indexes.</param>
/// <param name="pDb">Path of the index (`db` of the row); '' for a library symbol that no open index declares.</param>
/// <param name="pId">Its `id` there.</param>
/// <param name="pQName">Its full name.</param>
/// <returns>None when the index has been rebuilt since and does not know the symbol any more. An id that now names another symbol is
/// not used: the full name is looked up, and it counts only when it is one symbol.</returns>
function CallViewSubjectOf(const pStores: TArray<ISymbolStore>; const pDb: string; pId: Int64; const pQName: string): TCallViewSubject;

/// <summary>The first part of the view: the symbol, its callers and what it calls.</summary>
/// <param name="pStores">The open indexes (a library callee is looked up in them).</param>
/// <param name="pSubject">What the place means.</param>
/// <returns>A new object the caller owns: state (found | ambiguous | none | not-indexed), word, stamp (when the index was built), olderIndex (an older drag-lint built it: links can be missing), candidates + candidateTotal when
/// ambiguous; when found: subject, and for a routine, property, field, variable or constant callers {total, rows, unbound}; for a
/// routine also callees {total, rows, unbound}. A row: name, id, db, file, line, sites, how, sure, via.</returns>
function CallViewAnswer(const pStores: TArray<ISymbolStore>; const pSubject: TCallViewSubject): TJSONObject;

/// <summary>One more level of the tree.</summary>
/// <param name="pStores">The open indexes.</param>
/// <param name="pSubject">The row that is opened.</param>
/// <param name="pDirection">Its callers or its callees.</param>
/// <returns>A new object the caller owns: total, rows, unbound.</returns>
function CallViewLevel(const pStores: TArray<ISymbolStore>; const pSubject: TCallViewSubject; pDirection: TCallViewDirection): TJSONObject;

/// <summary>Where the symbol is used.</summary>
/// <param name="pSubject">The symbol (state found).</param>
/// <returns>A new object the caller owns: total, rows (one per place; how = the bucket `usages` puts it in).</returns>
function CallViewUses(const pSubject: TCallViewSubject): TJSONObject;

/// <summary>The form events and tests that reach the symbol, and the age of the index.</summary>
/// <param name="pSubject">The symbol (state found).</param>
/// <returns>A new object the caller owns: events and tests {total, rows; via = calls between}; testsKnown (False: the index has no
/// test); complete (False: the walk stopped at CALL_VIEW_WALK_MAX routines); filesChanged (indexed files that differ from the disk,
/// looked at every 30 s at most).</returns>
/// <remarks>The first call for an index reads its tests and form events once and keeps them until the index is built again.</remarks>
function CallViewReach(const pSubject: TCallViewSubject): TJSONObject;
/// <summary>True when a file differs from what the index read.</summary>
/// <param name="pStore">The index that holds the file.</param>
/// <param name="pFile">Full path.</param>
/// <returns>False also when the file does not exist.</returns>
function CallViewFileChanged(const pStore: ISymbolStore; const pFile: string): Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Core.FileTime,
  DRagLint.Core.Versions,
  DRagLint.Index.Freshness,
  DRagLint.Query.Callers,
  DRagLint.Query.CallerWalk,
  DRagLint.Query.DfmRefs,
  DRagLint.Query.UsageScope,
  DRagLint.Resolver.TypeAt,
  DRagLint.Storage.IndexAge,
  DRagLint.Storage.SQLite;

const
  SCHEMA_KEY = 'schema_version';
  STATE_NAMES: array[TCallViewState] of string = ('found', 'ambiguous', 'none', 'not-indexed');
  ROUTINE_KINDS = [skProcedure, skFunction, skMethod, skConstructor, skDestructor];
  VALUE_KINDS = [skProperty, skField, skVarDecl, skConstDecl, skEnumValue];
  LOCAL_KINDS = [skLocalVar, skParam];
  HOW_CALL = 'call';
  HOW_ADDRESS = 'address';
  HOW_EVENT = 'event';
  SURE = 'certain';
  AMBIGUOUS_CONFIDENCE = 'ambiguous';

type
  { Rows of one list: the same routine (or place) once, with its number of sites. }
  TRowList = class
  strict private
    FRows: TObjectList<TJSONObject>;
    FByKey: TDictionary<string, TJSONObject>;
    FSites: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const pKey, pName, pDb: string; pId: Int64; const pFile: string; pLine: Integer; const pHow: string; pSure: Boolean;
      const pVia: string);
    function IsEmpty: Boolean;
    function ToJson(pUnbound: Integer): TJSONObject;
  end;

constructor TRowList.Create;
begin
  inherited Create;
  FRows:= TObjectList<TJSONObject>.Create(True);
  FByKey:= TDictionary<string, TJSONObject>.Create;
  FSites:= TDictionary<string, Integer>.Create;
end;

destructor TRowList.Destroy;
begin
  FSites.Free;
  FByKey.Free;
  FRows.Free;
  inherited;
end;

procedure TRowList.Add(const pKey, pName, pDb: string; pId: Int64; const pFile: string; pLine: Integer; const pHow: string; pSure: Boolean;
  const pVia: string);
begin
  var Sites:= 0;
  if FSites.TryGetValue(pKey, Sites) then
  begin
    FSites[pKey]:= Sites + 1;
    Exit;
  end;
  FSites.Add(pKey, 1);
  if FRows.Count >= CALL_VIEW_ROWS_MAX then
  begin
    Exit;
  end;
  var Row:= TJSONObject.Create;
  FRows.Add(Row);
  FByKey.Add(pKey, Row);
  Row.AddPair('name', pName);
  Row.AddPair('id', TJSONNumber.Create(pId));
  Row.AddPair('db', pDb);
  Row.AddPair('file', pFile);
  Row.AddPair('line', TJSONNumber.Create(pLine));
  Row.AddPair('how', pHow);
  Row.AddPair('sure', TJSONBool.Create(pSure));
  Row.AddPair('via', pVia);
end;

function TRowList.IsEmpty: Boolean;
begin
  Result:= FSites.Count = 0;
end;

function TRowList.ToJson(pUnbound: Integer): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('total', TJSONNumber.Create(FSites.Count));
  Result.AddPair('unbound', TJSONNumber.Create(pUnbound));
  for var Pair in FByKey do
  begin
    Pair.Value.AddPair('sites', TJSONNumber.Create(FSites[Pair.Key]));
  end;
  var Rows:= TJSONArray.Create;
  Result.AddPair('rows', Rows);
  FRows.OwnsObjects:= False;
  for var Row in FRows do
  begin
    Rows.AddElement(Row);
  end;
  FRows.Clear;
end;

function ConnectionOf(const pStore: ISymbolStore): TFDConnection;
begin
  Result:= if pStore is TSQLiteSymbolStore then (pStore as TSQLiteSymbolStore).GetConnection else nil;
end;

function Placed(const pSymbol: TSymbol; const pStore: ISymbolStore): TCallViewSymbol;
begin
  Result.Symbol:= pSymbol;
  Result.Store:= pStore;
end;

function FoundSubject(const pSubject: TCallViewSubject; const pSymbol: TSymbol; const pStore: ISymbolStore): TCallViewSubject;
begin
  Result:= pSubject;
  Result.State:= cvsFound;
  Result.Found:= Placed(pSymbol, pStore);
end;

{ The routine whose body or declaration the line is in, else the type. }
function AroundSubject(const pSubject: TCallViewSubject; const pFile: string; pLine: Integer): TCallViewSubject;
begin
  Result:= pSubject;
  Result.State:= cvsNone;
  var FileId:= pSubject.Home.FindFileIdByPath(pFile);
  var Around:= pSubject.Home.FindEnclosingRoutineByImpl(FileId, pLine);
  if Around.Id <= 0 then
  begin
    Around:= pSubject.Home.FindContainingSymbol(FileId, pLine);
  end;
  if (Around.Id > 0) and (Around.Kind in LOCAL_KINDS) and (Around.ParentId > 0) then
  begin
    Around:= pSubject.Home.GetSymbolById(Around.ParentId);
  end;
  if (Around.Id > 0) and (Around.Kind not in [skUnit, skProgram, skPackage]) then
  begin
    Result:= FoundSubject(Result, Around, pSubject.Home);
  end;
end;

{ The symbols of a bare or full name in the first index that has any; locals do not count. }
function NamedSymbols(const pStores: TArray<ISymbolStore>; const pName: string): TArray<TCallViewSymbol>;
begin
  Result:= nil;
  for var Store in pStores do
  begin
    var Symbols:= if pName.Contains('.') then Store.FindSymbolsByQualifiedName(pName) else Store.FindSymbolsByNameAnyCase(pName);
    for var Symbol in Symbols do
    begin
      if Symbol.Kind not in LOCAL_KINDS then
      begin
        Result:= Result + [Placed(Symbol, Store)];
      end;
    end;
    if Assigned(Result) then
    begin
      Exit;
    end;
  end;
end;

function ByName(const pSubject: TCallViewSubject; const pFound: TArray<TCallViewSymbol>): TCallViewSubject;
begin
  Result:= pSubject;
  if Length(pFound) = 1 then
  begin
    Exit(FoundSubject(pSubject, pFound[0].Symbol, pFound[0].Store));
  end;
  Result.State:= if pFound = nil then cvsNone else cvsAmbiguous;
  Result.CandidateCount:= Length(pFound);
  Result.Candidates:= Copy(pFound, 0, CALL_VIEW_ROWS_MAX);
end;

{ A symbol another index declares, known here by its full name only. }
function ExternalSubject(const pSubject: TCallViewSubject; const pStores: TArray<ISymbolStore>; const pQName: string): TCallViewSubject;
begin
  for var Store in pStores do
  begin
    if Store <> pSubject.Home then
    begin
      var Declared:= Store.FindSymbolsByQualifiedName(pQName);
      if Assigned(Declared) then
      begin
        Exit(FoundSubject(pSubject, Declared[0], Store));
      end;
    end;
  end;
  var Unknown:= Default(TSymbol);
  Unknown.QualifiedName:= pQName;
  Unknown.Name:= pQName.Substring(pQName.LastIndexOf('.') + 1);
  Unknown.Kind:= skMethod;
  Result:= FoundSubject(pSubject, Unknown, nil);
end;

{ BindUsageAt reads every reference of the name (0.4 s for Create in an index of 2.7 million references); the reference at the place
  is asked first, by its position. }
function BindingAt(const pHome: ISymbolStore; const pFile, pWord: string; pLine, pCol: Integer): TUsageBinding;
begin
  Result:= Default(TUsageBinding);
  Result.Ident:= pWord;
  var Ref:= pHome.FindReferenceAt(pHome.FindFileIdByPath(pFile), pLine, pCol);
  if (Ref.Id > 0) and SameText(Ref.NameText, pWord) and (Ref.SymbolId > 0) then
  begin
    Result.Decl:= pHome.GetSymbolById(Ref.SymbolId);
    Result.HasDecl:= Result.Decl.Id > 0;
    Result.Bound:= Result.HasDecl;
    Result.QName:= Result.Decl.QualifiedName;
  end;
  if not Result.Bound then
  begin
    Result:= BindUsageAt(pHome, pFile, pWord, pLine, pCol);
  end;
end;

function CallViewSubjectAt(const pStores: TArray<ISymbolStore>; const pFile, pWord: string; pLine, pCol: Integer): TCallViewSubject;
begin
  Result:= Default(TCallViewSubject);
  Result.State:= cvsNotIndexed;
  Result.Word:= pWord;
  for var Store in pStores do
  begin
    if (not Assigned(Result.Home)) and (Store.FindFileIdByPath(pFile) > 0) then
    begin
      Result.Home:= Store;
    end;
  end;
  if not Assigned(Result.Home) then
  begin
    Exit;
  end;
  if pWord = '' then
  begin
    Exit(AroundSubject(Result, pFile, pLine));
  end;

  { 1. what the index bound at the place }
  var Binding:= BindingAt(Result.Home, pFile, pWord, pLine, pCol);
  if Binding.HasDecl then
  begin
    Exit(if Binding.Decl.Kind in LOCAL_KINDS then AroundSubject(Result, pFile, pLine) else FoundSubject(Result, Binding.Decl, Result.Home));
  end;
  if Binding.Bound then
  begin
    Exit(ExternalSubject(Result, pStores, Binding.QName));
  end;

  { 2. what the scope rules say, as the hover does; a symbol found by its name alone is no answer here }
  var At:= TTypeAtResolver.Resolve(pStores, pFile, pLine, pCol);
  if At.HasResolved and (At.Resolved.Id > 0) and not At.OwnerTypeFallback and not At.ByNameOnly and not At.Ambiguous
    and SameText(At.Resolved.Name, pWord) and (At.ResolvedStoreIndex >= 0) and (At.ResolvedStoreIndex <= High(pStores)) then
  begin
    Exit(if At.Resolved.Kind in LOCAL_KINDS then AroundSubject(Result, pFile, pLine)
      else FoundSubject(Result, At.Resolved, pStores[At.ResolvedStoreIndex]));
  end;

  { 3. the name: one symbol, a choice, or the routine around it }
  Result:= if At.IsIntrinsic then AroundSubject(Result, pFile, pLine) else ByName(Result, NamedSymbols(pStores, pWord));
  if Result.State = cvsNone then
  begin
    Result:= AroundSubject(Result, pFile, pLine);
  end;
end;

function CallViewSubjectNamed(const pStores: TArray<ISymbolStore>; const pName: string): TCallViewSubject;
begin
  Result:= Default(TCallViewSubject);
  Result.State:= cvsNone;
  Result.Word:= pName;
  if pStores = nil then
  begin
    Exit;
  end;
  Result.Home:= pStores[0];
  Result:= ByName(Result, NamedSymbols(pStores, pName));
end;

function CallViewSubjectOf(const pStores: TArray<ISymbolStore>; const pDb: string; pId: Int64; const pQName: string): TCallViewSubject;
begin
  Result:= Default(TCallViewSubject);
  Result.State:= cvsNone;
  Result.Word:= pQName;
  if pStores = nil then
  begin
    Exit;
  end;
  Result.Home:= pStores[0];
  if pDb = '' then
  begin
    Exit(ExternalSubject(Result, pStores, pQName));
  end;
  for var Store in pStores do
  begin
    if SameText(Store.DbPath, pDb) then
    begin
      var Symbol:= Store.GetSymbolById(pId);
      if (Symbol.Id > 0) and SameText(Symbol.QualifiedName, pQName) then
      begin
        Exit(FoundSubject(Result, Symbol, Store));
      end;
      var Named:= Store.FindSymbolsByQualifiedName(pQName);
      if Length(Named) = 1 then
      begin
        Exit(FoundSubject(Result, Named[0], Store));
      end;
    end;
  end;
end;

procedure PlaceOf(const pFound: TCallViewSymbol; out pFile: string; out pLine: Integer);
begin
  pFile:= if not Assigned(pFound.Store) then '' else pFound.Store.GetFilePath(pFound.Symbol.FileId);
  pLine:= if pFound.Symbol.ImplStartLine > 0 then pFound.Symbol.ImplStartLine else pFound.Symbol.StartLine;
end;

function SubjectJson(const pFound: TCallViewSymbol): TJSONObject;
begin
  var FileName: string;
  var Line: Integer;
  PlaceOf(pFound, FileName, Line);
  Result:= TJSONObject.Create;
  Result.AddPair('name', pFound.Symbol.QualifiedName);
  Result.AddPair('id', TJSONNumber.Create(pFound.Symbol.Id));
  Result.AddPair('db', if not Assigned(pFound.Store) then '' else pFound.Store.DbPath);
  Result.AddPair('kind', pFound.Symbol.Kind.ToText);
  Result.AddPair('signature', pFound.Symbol.Signature);
  Result.AddPair('file', FileName);
  Result.AddPair('line', TJSONNumber.Create(Line));
end;

{ True when the symbol is declared in another index than the one its callers are looked for in. }
function IsForeign(const pSubject: TCallViewSubject): Boolean;
begin
  Result:= (not Assigned(pSubject.Found.Store)) or (pSubject.Found.Store <> pSubject.Home);
end;

function BindingOf(const pSubject: TCallViewSubject): TUsageBinding;
begin
  Result:= Default(TUsageBinding);
  Result.Bound:= True;
  Result.Ident:= pSubject.Found.Symbol.Name;
  Result.QName:= pSubject.Found.Symbol.QualifiedName;
  Result.HasDecl:= not IsForeign(pSubject);
  if Result.HasDecl then
  begin
    Result.Decl:= pSubject.Found.Symbol;
  end;
end;

function CallerKey(pEnclosingId: Int64; const pFile, pHow, pVia: string): string;
begin
  Result:= if pEnclosingId > 0 then Format('%d|%s|%s', [pEnclosingId, pHow, pVia]) else Format('%s|%s|%s', [pFile, pHow, pVia]);
end;

function CallerName(const pQName, pFile: string): string;
begin
  Result:= if pQName <> '' then pQName else TPath.GetFileNameWithoutExtension(pFile);
end;

function HowOf(const pMode, pEdgeKind: string): string;
begin
  Result:= if pEdgeKind <> '' then HOW_ADDRESS else if pMode <> '' then pMode else HOW_CALL;
end;

{ Calls to a library symbol: the project's references that name it. }
procedure AddForeignCallers(const pSubject: TCallViewSubject; pRows: TRowList);
begin
  var Decls: TArray<TSymbol>;
  var Names:= TDictionary<Int64, string>.Create;
  try
    for var Ref in BoundUsageRefs(pSubject.Home, BindingOf(pSubject), Decls) do
    begin
      var Caller:= '';
      if (Ref.EnclosingSymbolId > 0) and not Names.TryGetValue(Ref.EnclosingSymbolId, Caller) then
      begin
        Caller:= pSubject.Home.GetSymbolById(Ref.EnclosingSymbolId).QualifiedName;
        Names.Add(Ref.EnclosingSymbolId, Caller);
      end;
      var FileName:= pSubject.Home.GetFilePath(Ref.FileId);
      var How:= if Ref.Kind = 'write' then 'write' else HOW_CALL;
      pRows.Add(CallerKey(Ref.EnclosingSymbolId, FileName, How, ''), CallerName(Caller, FileName), pSubject.Home.DbPath, Ref.EnclosingSymbolId,
        FileName, Ref.StartLine, How, True, '');
    end;
  finally
    Names.Free;
  end;
end;

function CallersJson(const pSubject: TCallViewSubject): TJSONObject;
begin
  var Rows:= TRowList.Create;
  try
    if IsForeign(pSubject) then
    begin
      AddForeignCallers(pSubject, Rows);
      Exit(Rows.ToJson(0));
    end;
    var Store:= pSubject.Found.Store;
    var Symbol:= pSubject.Found.Symbol;
    for var Caller in Store.FindResolvedCallers(Symbol.Id) do
    begin
      var How:= HowOf(Caller.Mode, Caller.EdgeKind);
      Rows.Add(CallerKey(Caller.EnclosingSymbolId, Caller.FullPath, How, ''), CallerName(Caller.EnclosingQName, Caller.FullPath), Store.DbPath,
        Caller.EnclosingSymbolId, Caller.FullPath, Caller.CallSiteLine, How, Caller.Confidence = SURE, '');
    end;
    if Symbol.Kind in ROUTINE_KINDS then
    begin
      for var Row in DispatchCallersOf(Store, Symbol.Id) do
      begin
        Rows.Add(CallerKey(Row.EnclosingSymbolId, Row.FullPath, HOW_CALL, Row.Via), CallerName(Row.CallerQName, Row.FullPath), Store.DbPath,
          Row.EnclosingSymbolId, Row.FullPath, Row.CallSiteLine, HOW_CALL, (Row.Confidence = SURE) and (Row.ViaEdge <> AMBIGUOUS_CONFIDENCE), Row.Via);
      end;
      if (Symbol.Kind = skMethod) and Assigned(ConnectionOf(Store)) then
      begin
        for var Binding in DfmEventBindingsOf(ConnectionOf(Store), Symbol.QualifiedName) do
        begin
          Rows.Add(Format('%s|%d', [Binding.FilePath, Binding.Line]), Format('%s.%s.%s', [Binding.TargetRoot, Binding.ObjectName, Binding.PropName]),
            Store.DbPath, 0, Binding.FilePath, Binding.Line, HOW_EVENT, True, '');
        end;
      end;
    end;
    { "none" is said together with the calls of that name that no resolver could tie to anything }
    Result:= Rows.ToJson(if (Symbol.Kind in ROUTINE_KINDS) and Rows.IsEmpty then Length(Store.FindUnresolvedNameCallers(Symbol.Name, True,
      Symbol.FileId, Store.GetSymbolById(Symbol.ParentId).Name)) else 0);
  finally
    Rows.Free;
  end;
end;

{ Line of every reference in a routine. }
procedure LoadRefLines(pConn: TFDConnection; pEnclosingId: Int64; pLines: TDictionary<Int64, Integer>);
begin
  if not Assigned(pConn) then
  begin
    Exit;
  end;
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT id, start_line FROM refs WHERE enclosing_symbol_id = ' + pEnclosingId.ToString;
    Q.Open;
    while not Q.Eof do
    begin
      pLines.AddOrSetValue(Q.Fields[0].AsLargeInt, Q.Fields[1].AsInteger);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

type
  { One call out of a routine, before the calls are put in source order. }
  TCallOut = record
    Line: Integer;
    TargetId: Int64;
    External: string;
    How: string;
    Sure: Boolean;
  end;

function CallsOut(const pStore: ISymbolStore; pId: Int64; out pUnbound: Integer): TArray<TCallOut>;
begin
  Result:= nil;
  pUnbound:= 0;
  var Calls:= TList<TCallOut>.Create;
  var Lines:= TDictionary<Int64, Integer>.Create;
  try
    LoadRefLines(ConnectionOf(pStore), pId, Lines);
    var Call:= Default(TCallOut);
    for var Edge in pStore.GetCallEdgesFromSymbol(pId) do
    begin
      if not Lines.TryGetValue(Edge.RefId, Call.Line) then
      begin
        Call.Line:= 0;
      end;
      Call.TargetId:= Edge.TargetSymbolId;
      Call.How:= HowOf('', Edge.EdgeKind);
      Call.Sure:= Edge.Confidence = SURE;
      Calls.Add(Call);
    end;
    Call:= Default(TCallOut);
    Call.How:= HOW_CALL;
    Call.Sure:= True;
    for var Ref in pStore.GetUnresolvedCallsFromSymbol(pId) do
    begin
      if Ref.ExternalTarget = '' then
      begin
        Inc(pUnbound)
      end
      else if Ref.ExternalKind <> EXTERNAL_KIND_INTRINSIC then
      begin
        Call.Line:= Ref.StartLine;
        Call.External:= Ref.ExternalTarget;
        Calls.Add(Call);
      end;
    end;
    Calls.Sort(TComparer<TCallOut>.Construct(function(const pLeft, pRight: TCallOut): Integer
      begin
        Result:= pLeft.Line - pRight.Line;
        if Result = 0 then
        begin
          Result:= CompareText(pLeft.External, pRight.External);
        end;
        if Result = 0 then
        begin
          Result:= if pLeft.TargetId < pRight.TargetId then -1 else if pLeft.TargetId > pRight.TargetId then 1 else 0;
        end;
      end));
    Result:= Calls.ToArray;
  finally
    Lines.Free;
    Calls.Free;
  end;
end;

function CalleesJson(const pStores: TArray<ISymbolStore>; const pSubject: TCallViewSubject): TJSONObject;
begin
  var Rows:= TRowList.Create;
  var Known:= TDictionary<string, TCallViewSymbol>.Create;
  try
    var Unbound:= 0;
    if Assigned(pSubject.Found.Store) then
    begin
      for var Call in CallsOut(pSubject.Found.Store, pSubject.Found.Symbol.Id, Unbound) do
      begin
        var Key:= if Call.TargetId > 0 then Call.TargetId.ToString else Call.External;
        var Target: TCallViewSymbol;
        if not Known.TryGetValue(Key, Target) then
        begin
          Target:= if Call.TargetId > 0 then Placed(pSubject.Found.Store.GetSymbolById(Call.TargetId), pSubject.Found.Store)
            else ExternalSubject(pSubject, pStores, Call.External).Found;
          Known.Add(Key, Target);
        end;
        var FileName: string;
        var Line: Integer;
        PlaceOf(Target, FileName, Line);
        Rows.Add(Key + '|' + Call.How, Target.Symbol.QualifiedName, if not Assigned(Target.Store) then '' else Target.Store.DbPath, Target.Symbol.Id,
          FileName, Line, Call.How, Call.Sure, '');
      end;
    end;
    Result:= Rows.ToJson(Unbound);
  finally
    Known.Free;
    Rows.Free;
  end;
end;

function CallViewAnswer(const pStores: TArray<ISymbolStore>; const pSubject: TCallViewSubject): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('state', STATE_NAMES[pSubject.State]);
  Result.AddPair('word', pSubject.Word);
  Result.AddPair('stamp', if not Assigned(pSubject.Home) then '' else pSubject.Home.GetMetaValue(INDEXED_AT_KEY));
  Result.AddPair('olderIndex', TJSONBool.Create((Assigned(pSubject.Home))
    and IsOlderIndex(StrToIntDef(pSubject.Home.GetMetaValue(SCHEMA_KEY), 0), pSubject.Home.GetMetaValue(INDEXER_FINGERPRINT_META_KEY))));
  case pSubject.State of
    cvsAmbiguous:
      begin
        Result.AddPair('candidateTotal', TJSONNumber.Create(pSubject.CandidateCount));
        var Rows:= TJSONArray.Create;
        Result.AddPair('candidates', Rows);
        for var Candidate in pSubject.Candidates do
        begin
          Rows.AddElement(SubjectJson(Candidate));
        end;
      end;
    cvsFound:
      begin
        Result.AddPair('subject', SubjectJson(pSubject.Found));
        if pSubject.Found.Symbol.Kind in ROUTINE_KINDS + VALUE_KINDS then
        begin
          Result.AddPair('callers', CallersJson(pSubject));
        end;
        if pSubject.Found.Symbol.Kind in ROUTINE_KINDS then
        begin
          Result.AddPair('callees', CalleesJson(pStores, pSubject));
        end;
      end;
  end;
end;

function CallViewLevel(const pStores: TArray<ISymbolStore>; const pSubject: TCallViewSubject; pDirection: TCallViewDirection): TJSONObject;
begin
  Result:= if pDirection = cvdCallers then CallersJson(pSubject) else CalleesJson(pStores, pSubject);
end;

function UsesJson(const pSubject: TCallViewSubject): TJSONObject;
begin
  var Rows:= TRowList.Create;
  try
    var Decls: TArray<TSymbol>;
    for var Ref in BoundUsageRefs(pSubject.Home, BindingOf(pSubject), Decls) do
    begin
      var FileName:= pSubject.Home.GetFilePath(Ref.FileId);
      Rows.Add(Format('%d|%d|%d', [Ref.FileId, Ref.StartLine, Ref.StartCol]), TPath.GetFileName(FileName), '', 0, FileName, Ref.StartLine,
        UsageBucketIn(Ref, Decls), True, '');
    end;
    Result:= Rows.ToJson(0);
  finally
    Rows.Free;
  end;
end;

{ Lower-case names of the routines a .dfm binds to an event. }
procedure LoadHandlerNames(pConn: TFDConnection; pNames: TDictionary<string, Boolean>);
begin
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= Format('SELECT DISTINCT r.name_text FROM files f JOIN refs r ON r.file_id = f.id WHERE f.path LIKE ''%%.dfm'' AND r.kind = ''%s''',
      [DFM_EVENT_KIND]);
    Q.Open;
    while not Q.Eof do
    begin
      pNames.AddOrSetValue(Q.Fields[0].AsString.ToLower, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The symbol, and for a type its members: what the walk starts at. }
function WalkSeeds(const pFound: TCallViewSymbol): TArray<Int64>;
begin
  Result:= [pFound.Symbol.Id];
  if pFound.Symbol.Kind not in ROUTINE_KINDS + VALUE_KINDS then
  begin
    for var Member in pFound.Store.FindAllChildSymbols(pFound.Symbol.Id) do
    begin
      Result:= Result + [Member.Id];
    end;
  end;
end;

function HopsOf(const pHops: TDictionary<Int64, Integer>): TArray<TPair<Int64, Integer>>;
begin
  Result:= pHops.ToArray;
  TArray.Sort<TPair<Int64, Integer>>(Result, TComparer<TPair<Int64, Integer>>.Construct(
    function(const pLeft, pRight: TPair<Int64, Integer>): Integer
    begin
      Result:= pLeft.Value - pRight.Value;
      if Result = 0 then
      begin
        Result:= if pLeft.Key < pRight.Key then -1 else if pLeft.Key > pRight.Key then 1 else 0;
      end;
    end));
end;

{ What does not change until the index is built again (TestIds, Handlers), and the number of changed files, which costs one look at
  every file and may be FRESHNESS_MS old. One index at a time: the view asks about one project. }
type
  TIndexFacts = class
  strict private
    FDbPath: string;
    FStamp: string;
    FCheckedAt: UInt64;
    FFilesChanged: Integer;
  public
    TestIds: TDictionary<Int64, Boolean>;
    Handlers: TDictionary<string, Boolean>;
    constructor Create;
    destructor Destroy; override;
    procedure LoadFor(const pStore: ISymbolStore);
    function FilesChanged(const pStore: ISymbolStore): Integer;
  end;

const
  FRESHNESS_MS = 30000;

var
  GFacts: TIndexFacts = nil;

constructor TIndexFacts.Create;
begin
  inherited Create;
  TestIds:= TDictionary<Int64, Boolean>.Create;
  Handlers:= TDictionary<string, Boolean>.Create;
end;

destructor TIndexFacts.Destroy;
begin
  Handlers.Free;
  TestIds.Free;
  inherited;
end;

procedure TIndexFacts.LoadFor(const pStore: ISymbolStore);
begin
  var Stamp:= pStore.GetMetaValue(INDEXED_AT_KEY);
  if SameText(FDbPath, pStore.DbPath) and (FStamp = Stamp) and (Stamp <> '') then
  begin
    Exit;
  end;
  TestIds.Clear;
  Handlers.Clear;
  FCheckedAt:= 0;
  FDbPath:= pStore.DbPath;
  FStamp:= Stamp;
  if not Assigned(ConnectionOf(pStore)) then
  begin
    Exit;
  end;
  LoadTestMethodIds(ConnectionOf(pStore), TestIds);
  LoadHandlerNames(ConnectionOf(pStore), Handlers);
end;

function TIndexFacts.FilesChanged(const pStore: ISymbolStore): Integer;
begin
  if (FCheckedAt = 0) or (TThread.GetTickCount64 - FCheckedAt > FRESHNESS_MS) then
  begin
    FFilesChanged:= ProbeIndexFreshness(pStore, 0).Changed;
    FCheckedAt:= TThread.GetTickCount64;
  end;
  Result:= FFilesChanged;
end;

{ What the walk reached: the routines a form binds to an event, and the tests. `via` holds the number of calls between. }
procedure AddReached(const pStore: ISymbolStore; pReached: TDictionary<Int64, Integer>; pEvents, pTests: TRowList);
begin
  if (GFacts.Handlers.Count = 0) and (GFacts.TestIds.Count = 0) then
  begin
    Exit;
  end;
  for var Pair in HopsOf(pReached) do
  begin
    var IsTest:= GFacts.TestIds.ContainsKey(Pair.Key);
    if (GFacts.Handlers.Count = 0) and not IsTest then
    begin
      Continue;
    end;
    var Symbol:= pStore.GetSymbolById(Pair.Key);
    if IsTest then
    begin
      var FileName: string;
      var Line: Integer;
      PlaceOf(Placed(Symbol, pStore), FileName, Line);
      pTests.Add(Pair.Key.ToString, Symbol.QualifiedName, pStore.DbPath, Pair.Key, FileName, Line, 'test', True, Pair.Value.ToString);
    end
    else if (Symbol.Kind = skMethod) and GFacts.Handlers.ContainsKey(Symbol.Name.ToLower) then
    begin
      for var Binding in DfmEventBindingsOf(ConnectionOf(pStore), Symbol.QualifiedName) do
      begin
        pEvents.Add(Format('%s|%d', [Binding.FilePath, Binding.Line]), Format('%s.%s.%s', [Binding.TargetRoot, Binding.ObjectName,
          Binding.PropName]), pStore.DbPath, 0, Binding.FilePath, Binding.Line, HOW_EVENT, True, Pair.Value.ToString);
      end;
    end;
  end;
end;
function CallViewUses(const pSubject: TCallViewSubject): TJSONObject;
begin
  Result:= UsesJson(pSubject);
end;

function CallViewReach(const pSubject: TCallViewSubject): TJSONObject;
begin
  Result:= TJSONObject.Create;
  if not Assigned(GFacts) then
  begin
    GFacts:= TIndexFacts.Create;
  end;
  GFacts.LoadFor(pSubject.Home);
  var Complete:= True;
  var Events:= TRowList.Create;
  var Tests:= TRowList.Create;
  var Reached:= TDictionary<Int64, Integer>.Create;
  try
    if not IsForeign(pSubject) and Assigned(ConnectionOf(pSubject.Home)) then
    begin
      Complete:= WalkCallers(ConnectionOf(pSubject.Home), WalkSeeds(pSubject.Found), CALLER_WALK_DEPTH, CALL_VIEW_WALK_MAX,
        function(pId: Int64): Boolean
        begin
          Result:= GFacts.TestIds.ContainsKey(pId);
        end, Reached);
      AddReached(pSubject.Home, Reached, Events, Tests);
    end;
    Result.AddPair('events', Events.ToJson(0));
    Result.AddPair('tests', Tests.ToJson(0));
  finally
    Reached.Free;
    Tests.Free;
    Events.Free;
  end;
  Result.AddPair('testsKnown', TJSONBool.Create(GFacts.TestIds.Count > 0));
  Result.AddPair('complete', TJSONBool.Create(Complete));
  Result.AddPair('filesChanged', TJSONNumber.Create(GFacts.FilesChanged(pSubject.Home)));
end;
function CallViewFileChanged(const pStore: ISymbolStore; const pFile: string): Boolean;
begin
  var OnDisk: Int64;
  Result:= Assigned(pStore) and TryGetFileMTimeUnix(pFile, OnDisk) and (pStore.GetFileMTime(pStore.FindFileIdByPath(pFile)) <> OnDisk);
end;

initialization

finalization
  GFacts.Free;

end.
