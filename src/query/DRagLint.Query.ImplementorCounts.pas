unit DRagLint.Query.ImplementorCounts;

/// <summary>How many classes implement each interface of a file, and how many methods answer each of its methods: the numbers
/// behind the notes `[3 implementors]` in the editor.</summary>
/// <remarks>The numbers are those of ImplementingClassesOf and ImplementingMethodsOf (DRagLint.Query.Implementors), which ask the
/// index several times per class and method: 11 minutes for System.Classes. Here the type tree is read once and the implementing
/// methods of a file by two statements. What takes time is a class with an ancestor the index left open (1 ms each, once). A change of AnswerFor belongs here too; DLTester
/// DLT.V290w41.ImplementorCounts compares both. Read-only.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>Counts the implementors of a file's interfaces; keeps what it read of the type tree for the next file.</summary>
  /// <remarks>What it keeps is dropped when the index has changed. Not thread-safe.</remarks>
  TImplementorCounter = class
  strict private
    type
      { one ancestor in the declaration of a type }
      TEdge = record
        Name: string;
        AncestorId: Int64; { 0 = not resolved in the index }
        IsClass: Boolean;
      end;
      { a type that names an ancestor }
      THeir = record
        Id: Int64;
        Name: string;
        Kind: string;
      end;
      TIdSet = TDictionary<Int64, Boolean>;
      TIntf = record
        Id: Int64;
        Name: string;
      end;
      { a method that implements a method of an interface }
      TLink = record
        Id: Int64;
        ClassId: Int64;
        QName: string;
      end;
      TMember = record
        Id: Int64;
        IntfId: Int64;
        Line: Integer; { 1-based }
        Name: string;
        IsIntf: Boolean;
      end;
    var
      FStore: ISymbolStore;
      FState: string;
      FBetween: TProc;
      FHeirs: TObjectDictionary<string, TList<THeir>>;      { lower name of an ancestor -> the types that name it }
      FHeirsById: TObjectDictionary<Int64, TList<THeir>>;   { ancestor the index resolved -> the types that name it }
      FOpenHeirs: TObjectDictionary<string, TList<THeir>>;  { lower name of an ancestor it left open -> the types that name it }
      FFirst: TDictionary<Int64, TEdge>;                    { type -> the first ancestor its declaration names }
      FSure: TObjectDictionary<Int64, TIdSet>;              { interface -> TypesUnder, for one file }
      FPossible: TObjectDictionary<Int64, TIdSet>;
      FAncestors: TDictionary<Int64, TArray<TTypeAncestor>>;
      FParents: TDictionary<Int64, Int64>;                  { class -> parent class, 0 = none known }
      FClasses: TDictionary<Int64, TArray<Int64>>;          { interface -> the classes that implement it }
      FDelegates: TDictionary<Int64, TArray<Int64>>;        { class -> the interfaces its properties implement }
      FFirstBase: TDictionary<Int64, Int64>;                { method -> the method it overrides }
      FOverriders: TDictionary<Int64, Boolean>;             { classes with a method in FFirstBase }
      FChildren: TDictionary<string, TSymbol>;              { 'class|name' -> the member of that name }
      FLinks: TObjectDictionary<Int64, TList<TLink>>;       { method of an interface -> what implements it, for one file }
    procedure Forget;
    procedure ReadTypes;
    procedure ReadDelegates;
    procedure ReadLinks(pFileId: Int64);
    function MembersOf(pFileId: Int64): TArray<TMember>;
    function AncestorsOf(pTypeId: Int64): TArray<TTypeAncestor>;
    function TypesUnder(const pIntf: TIntf; pWithOpen: Boolean): TIdSet;
    class procedure Note(pHeirs: TObjectDictionary<Int64, TList<THeir>>; pKey: Int64; const pHeir: THeir); overload; static;
    class procedure Note(pHeirs: TObjectDictionary<string, TList<THeir>>; const pKey: string; const pHeir: THeir); overload; static;
    function HasInterface(pTypeId: Int64; const pIntf: TIntf): Boolean;
    function ClassesOf(const pIntf: TIntf): TArray<Int64>;
    function ParentOf(pClassId: Int64): Int64;
    function IsDelegated(pClassId: Int64; const pIntf: TIntf): Boolean;
    function OverridesInto(pMethodId: Int64; pLinks: TList<TLink>): Boolean;
    function AnswerOf(pClassId: Int64; const pIntf: TIntf; const pMember: TMember; pLinks: TList<TLink>): string;
    function MethodsFor(const pIntf: TIntf; const pMember: TMember): Integer;
  public
    /// <summary>A counter over one index.</summary>
    /// <param name="pStore">The index; the counter keeps the reference.</param>
    constructor Create(const pStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>The numbers of one file.</summary>
    /// <param name="pPath">The file's full path.</param>
    /// <param name="pBetween">Called now and then, so that a server can answer something else; may be nil. What it raises ends the count.</param>
    /// <param name="pCounts">One {line (0-based), count} per line, count above 0 only; the caller owns it. Nil when the index does not know the file.</param>
    /// <returns>False when the index does not know the file.</returns>
    function TryCount(const pPath: string; const pBetween: TProc; out pCounts: TJSONArray): Boolean;
    /// <summary>The index this counter reads.</summary>
    property Store: ISymbolStore read FStore;
  end;

implementation

uses
  System.Classes,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.Query.CallerSites,
  DRagLint.Query.Implementors;

const
  KIND_INTERFACE = 'interface';
  KIND_CLASS = 'class';
  ROUTINE_KINDS = '(''method'',''procedure'',''function'',''constructor'',''destructor'')';
  { hops up a chain of classes or overrides, as in DRagLint.Query.Implementors }
  MAX_CHAIN = 32;
  { classes or methods looked at between two calls of pBetween }
  STEP = 200;

{ TImplementorCounter }

constructor TImplementorCounter.Create(const pStore: ISymbolStore);
begin
  inherited Create;
  FStore:= pStore;
  FHeirs:= TObjectDictionary<string, TList<THeir>>.Create([doOwnsValues]);
  FHeirsById:= TObjectDictionary<Int64, TList<THeir>>.Create([doOwnsValues]);
  FOpenHeirs:= TObjectDictionary<string, TList<THeir>>.Create([doOwnsValues]);
  FFirst:= TDictionary<Int64, TEdge>.Create;
  FSure:= TObjectDictionary<Int64, TIdSet>.Create([doOwnsValues]);
  FPossible:= TObjectDictionary<Int64, TIdSet>.Create([doOwnsValues]);
  FAncestors:= TDictionary<Int64, TArray<TTypeAncestor>>.Create;
  FParents:= TDictionary<Int64, Int64>.Create;
  FClasses:= TDictionary<Int64, TArray<Int64>>.Create;
  FDelegates:= TDictionary<Int64, TArray<Int64>>.Create;
  FFirstBase:= TDictionary<Int64, Int64>.Create;
  FOverriders:= TDictionary<Int64, Boolean>.Create;
  FChildren:= TDictionary<string, TSymbol>.Create;
  FLinks:= TObjectDictionary<Int64, TList<TLink>>.Create([doOwnsValues]);
end;

destructor TImplementorCounter.Destroy;
begin
  FLinks.Free;
  FChildren.Free;
  FOverriders.Free;
  FFirstBase.Free;
  FDelegates.Free;
  FClasses.Free;
  FParents.Free;
  FAncestors.Free;
  FPossible.Free;
  FSure.Free;
  FFirst.Free;
  FOpenHeirs.Free;
  FHeirsById.Free;
  FHeirs.Free;
  inherited Destroy;
end;

procedure TImplementorCounter.Forget;
begin
  FHeirs.Clear;
  FHeirsById.Clear;
  FOpenHeirs.Clear;
  FFirst.Clear;
  FAncestors.Clear;
  FParents.Clear;
  FClasses.Clear;
  FDelegates.Clear;
end;

class procedure TImplementorCounter.Note(pHeirs: TObjectDictionary<Int64, TList<THeir>>; pKey: Int64; const pHeir: THeir);
begin
  var Heirs: TList<THeir>;
  if not pHeirs.TryGetValue(pKey, Heirs) then
  begin
    Heirs:= TList<THeir>.Create;
    pHeirs.Add(pKey, Heirs);
  end;
  Heirs.Add(pHeir);
end;

class procedure TImplementorCounter.Note(pHeirs: TObjectDictionary<string, TList<THeir>>; const pKey: string; const pHeir: THeir);
begin
  var Heirs: TList<THeir>;
  if not pHeirs.TryGetValue(pKey, Heirs) then
  begin
    Heirs:= TList<THeir>.Create;
    pHeirs.Add(pKey, Heirs);
  end;
  Heirs.Add(pHeir);
end;

procedure TImplementorCounter.ReadTypes;
begin
  if FHeirs.Count > 0 then Exit;
  var Q: TFDQuery:= NewIndexQuery(FStore, 'SELECT s.id, s.name, s.kind, ta.ancestor_name, ta.ancestor_symbol_id, ta.ancestor_kind '
    + 'FROM type_ancestors ta JOIN symbols s ON s.id = ta.symbol_id ORDER BY ta.symbol_id, ta.ordinal');
  try
    Q.Open;
    var Id: TField:= Q.Fields[0];
    var Name: TField:= Q.Fields[1];
    var Kind: TField:= Q.Fields[2];
    var Ancestor: TField:= Q.FieldByName('ancestor_name');
    var AncestorId: TField:= Q.FieldByName('ancestor_symbol_id');
    var AncestorKind: TField:= Q.FieldByName('ancestor_kind');
    while not Q.Eof do
    begin
      var Heir: THeir;
      Heir.Id:= Id.AsLargeInt;
      Heir.Name:= Name.AsString;
      Heir.Kind:= Kind.AsString;
      var Edge: TEdge;
      Edge.Name:= Ancestor.AsString;
      Edge.AncestorId:= AncestorId.AsLargeInt;
      Edge.IsClass:= AncestorKind.AsString = KIND_CLASS;
      FFirst.TryAdd(Heir.Id, Edge);
      Note(FHeirs, LowerCase(Edge.Name), Heir);
      if Edge.AncestorId > 0 then Note(FHeirsById, Edge.AncestorId, Heir)
      else Note(FOpenHeirs, LowerCase(Edge.Name), Heir);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TImplementorCounter.ReadDelegates;
begin
  FDelegates.Clear;
  if not HasIndexTable(FStore, 'dispatch_edges') then Exit;
  var Q: TFDQuery:= NewIndexQuery(FStore, 'SELECT p.parent_id, d.base_symbol_id FROM dispatch_edges d JOIN symbols p ON p.id = d.impl_symbol_id '
    + 'WHERE d.kind = ''delegates'' AND p.kind = ''property''');
  try
    Q.Open;
    while not Q.Eof do
    begin
      var Known: TArray<Int64>;
      if not FDelegates.TryGetValue(Q.Fields[0].AsLargeInt, Known) then Known:= nil;
      FDelegates.AddOrSetValue(Q.Fields[0].AsLargeInt, Known + [Q.Fields[1].AsLargeInt]);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ What implements the interface methods of the file, and everything that overrides one of those, with the FIRST method each one
  overrides (the order of FindDispatchLinks). }
procedure TImplementorCounter.ReadLinks(pFileId: Int64);
const
  LINKS_SQL = 'FROM symbols m CROSS JOIN symbols i ON i.id = m.parent_id AND i.kind = ''interface'' CROSS JOIN dispatch_edges d ON d.base_symbol_id = m.id '
    + 'JOIN symbols s ON s.id = d.impl_symbol_id WHERE m.file_id = :f';
begin
  FLinks.Clear;
  FFirstBase.Clear;
  FOverriders.Clear;
  if not HasIndexTable(FStore, 'dispatch_edges') then Exit;
  var Q: TFDQuery:= NewIndexQuery(FStore, 'SELECT m.id, s.id, s.parent_id, s.qualified_name ' + LINKS_SQL + ' ORDER BY m.id, s.qualified_name');
  try
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.Open;
    while not Q.Eof do
    begin
      var Link: TLink;
      Link.Id:= Q.Fields[1].AsLargeInt;
      Link.ClassId:= Q.Fields[2].AsLargeInt;
      Link.QName:= Q.Fields[3].AsString;
      var Links: TList<TLink>;
      if not FLinks.TryGetValue(Q.Fields[0].AsLargeInt, Links) then
      begin
        Links:= TList<TLink>.Create;
        FLinks.Add(Q.Fields[0].AsLargeInt, Links);
      end;
      Links.Add(Link);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if FLinks.Count = 0 then Exit;
  Q:= NewIndexQuery(FStore, 'WITH RECURSIVE dn(id) AS (SELECT DISTINCT s.id ' + LINKS_SQL + ' UNION SELECT o.impl_symbol_id FROM dn CROSS JOIN dispatch_edges o '
    + 'ON o.base_symbol_id = dn.id AND o.kind = ''override'') SELECT o.impl_symbol_id, c.parent_id, o.base_symbol_id FROM dn CROSS JOIN dispatch_edges o '
    + 'ON o.impl_symbol_id = dn.id AND o.kind = ''override'' JOIN symbols c ON c.id = o.impl_symbol_id JOIN symbols s ON s.id = o.base_symbol_id '
    + 'ORDER BY o.impl_symbol_id, s.qualified_name, (SELECT fo.path FROM files fo WHERE fo.id = s.file_id) COLLATE NOCASE, s.start_line, o.base_symbol_id');
  try
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.Open;
    while not Q.Eof do
    begin
      if not FFirstBase.ContainsKey(Q.Fields[0].AsLargeInt) then FFirstBase.Add(Q.Fields[0].AsLargeInt, Q.Fields[2].AsLargeInt);
      FOverriders.AddOrSetValue(Q.Fields[1].AsLargeInt, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ The interfaces of the file and their routines, in the order of FindSymbolsByFile. }
function TImplementorCounter.MembersOf(pFileId: Int64): TArray<TMember>;
begin
  var All: TList<TMember>:= TList<TMember>.Create;
  var Q: TFDQuery:= NewIndexQuery(FStore, 'SELECT s.id, s.parent_id, s.start_line, s.name, s.kind = ''interface'' AS intf FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id '
    + 'WHERE s.file_id = :f AND (s.kind = ''interface'' OR (s.kind IN ' + ROUTINE_KINDS + ' AND p.kind = ''interface'')) ORDER BY s.start_line, s.start_col, s.id');
  try
    Q.ParamByName('f').AsLargeInt:= pFileId;
    Q.Open;
    while not Q.Eof do
    begin
      var One: TMember;
      One.Id:= Q.Fields[0].AsLargeInt;
      One.IntfId:= Q.Fields[1].AsLargeInt;
      One.Line:= Q.Fields[2].AsInteger;
      One.Name:= Q.Fields[3].AsString;
      One.IsIntf:= Q.Fields[4].AsInteger <> 0;
      if One.Line > 0 then All.Add(One);
      Q.Next;
    end;
    Result:= All.ToArray;
  finally
    Q.Free;
    All.Free;
  end;
end;

function TImplementorCounter.AncestorsOf(pTypeId: Int64): TArray<TTypeAncestor>;
begin
  if FAncestors.TryGetValue(pTypeId, Result) then Exit;
  Result:= FStore.GetTransitiveAncestors(pTypeId);
  FAncestors.Add(pTypeId, Result);
end;

{ The types under one type. Without pWithOpen only by the ancestors the index resolved; with it also by those it left open, each
  taken for every type of its name: more than there are, never less. }
function TImplementorCounter.TypesUnder(const pIntf: TIntf; pWithOpen: Boolean): TIdSet;
begin
  var Known: TObjectDictionary<Int64, TIdSet>:= if pWithOpen then FPossible else FSure;
  if Known.TryGetValue(pIntf.Id, Result) then Exit;
  Result:= TIdSet.Create;
  Known.Add(pIntf.Id, Result);
  var Next: TQueue<TIntf>:= TQueue<TIntf>.Create;
  try
    Next.Enqueue(pIntf);
    while Next.Count > 0 do
    begin
      var Upper: TIntf:= Next.Dequeue;
      var Lists: TArray<TList<THeir>>:= [nil, nil];
      FHeirsById.TryGetValue(Upper.Id, Lists[0]);
      if pWithOpen then FOpenHeirs.TryGetValue(LowerCase(Upper.Name), Lists[1]);
      for var Heirs: TList<THeir> in Lists do
        if Heirs <> nil then
          for var Heir: THeir in Heirs do
            if Result.TryAdd(Heir.Id, True) then
            begin
              var One: TIntf;
              One.Id:= Heir.Id;
              One.Name:= Heir.Name;
              Next.Enqueue(One);
            end;
    end;
  finally
    Next.Free;
  end;
end;

{ What the index left open the store looks up, about 1 ms each: only for the types it can matter for. }
function TImplementorCounter.HasInterface(pTypeId: Int64; const pIntf: TIntf): Boolean;
begin
  if TypesUnder(pIntf, False).ContainsKey(pTypeId) then Exit(True);
  if not TypesUnder(pIntf, True).ContainsKey(pTypeId) then Exit(False);
  for var A: TTypeAncestor in AncestorsOf(pTypeId) do
    if (A.Resolved and (A.SymbolId = pIntf.Id)) or ((not A.Resolved) and A.MatchesName(pIntf.Name)) then Exit(True);
  Result:= False;
end;

{ The walk of FindDescendantNamesOfKind by NAME, in memory; HasInterface then decides. Of two spellings of one class name the
  first in byte order counts, as in that function's list. }
function TImplementorCounter.ClassesOf(const pIntf: TIntf): TArray<Int64>;
begin
  if FClasses.TryGetValue(pIntf.Id, Result) then Exit;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Names: TQueue<string>:= TQueue<string>.Create;
  var Spelling: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Heirs: TDictionary<Int64, string>:= TDictionary<Int64, string>.Create;
  var Found: TList<Int64>:= TList<Int64>.Create;
  try
    Names.Enqueue(LowerCase(pIntf.Name));
    Seen.Add(LowerCase(pIntf.Name), True);
    while Names.Count > 0 do
    begin
      var Direct: TList<THeir>;
      if not FHeirs.TryGetValue(Names.Dequeue, Direct) then Continue;
      for var Heir: THeir in Direct do
      begin
        var Key: string:= LowerCase(Heir.Name);
        if Heir.Kind = KIND_CLASS then
        begin
          var Known: string;
          if not Spelling.TryGetValue(Key, Known) or (CompareStr(Heir.Name, Known) < 0) then Spelling.AddOrSetValue(Key, Heir.Name);
          Heirs.AddOrSetValue(Heir.Id, Heir.Name);
        end;
        if Seen.TryAdd(Key, True) then Names.Enqueue(Key);
      end;
    end;
    var N: Integer:= 0;
    for var Heir: TPair<Int64, string> in Heirs do
    begin
      Inc(N);
      if Assigned(FBetween) and (N mod STEP = 0) then FBetween();
      var Known: string;
      if Spelling.TryGetValue(LowerCase(Heir.Value), Known) and (Known = Heir.Value) and HasInterface(Heir.Key, pIntf) then Found.Add(Heir.Key);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Heirs.Free;
    Spelling.Free;
    Names.Free;
    Seen.Free;
  end;
  FClasses.Add(pIntf.Id, Result);
end;

function TImplementorCounter.ParentOf(pClassId: Int64): Int64;
begin
  if FParents.TryGetValue(pClassId, Result) then Exit;
  Result:= 0;
  var Names: TArray<string>:= HeritageNames(FStore.GetSymbolById(pClassId).Heritage);
  var First: TEdge;
  if (Length(Names) > 0) and FFirst.TryGetValue(pClassId, First) and First.IsClass and (First.AncestorId > 0) and SameText(First.Name, Names[0]) then
    Result:= First.AncestorId
  else if Length(Names) > 0 then
    for var A: TTypeAncestor in AncestorsOf(pClassId) do
      if A.Resolved and SameText(A.Kind, KIND_CLASS) and A.MatchesName(Names[0]) then
      begin
        Result:= A.SymbolId;
        Break;
      end;
  FParents.Add(pClassId, Result);
end;

function TImplementorCounter.IsDelegated(pClassId: Int64; const pIntf: TIntf): Boolean;
begin
  var Bases: TArray<Int64>;
  if FDelegates.TryGetValue(pClassId, Bases) then
    for var Base: Int64 in Bases do
      if (Base = pIntf.Id) or HasInterface(Base, pIntf) then Exit(True);
  Result:= False;
end;

function TImplementorCounter.OverridesInto(pMethodId: Int64; pLinks: TList<TLink>): Boolean;
begin
  Result:= False;
  var At: Int64:= pMethodId;
  for var Hop: Integer:= 1 to MAX_CHAIN do
  begin
    if not FFirstBase.TryGetValue(At, At) then Exit;
    for var Link: TLink in pLinks do
      if Link.Id = At then Exit(True);
  end;
end;

{ AnswerFor of DRagLint.Query.Implementors, reduced to the name of the method; '' = a property delegates it, or nothing answers. }
function TImplementorCounter.AnswerOf(pClassId: Int64; const pIntf: TIntf; const pMember: TMember; pLinks: TList<TLink>): string;
begin
  Result:= '';
  var Cur: Int64:= pClassId;
  for var Hop: Integer:= 1 to MAX_CHAIN do
  begin
    if (Cur = 0) or IsDelegated(Cur, pIntf) then Exit;
    if FOverriders.ContainsKey(Cur) then
    begin
      var Own: TSymbol;
      var Key: string:= IntToStr(Cur) + '|' + pMember.Name;
      if not FChildren.TryGetValue(Key, Own) then
      begin
        Own:= FStore.FindChildSymbolByName(Cur, pMember.Name);
        FChildren.Add(Key, Own);
      end;
      if (Own.Id > 0) and (Own.Kind in [skMethod, skProcedure, skFunction, skConstructor, skDestructor]) and OverridesInto(Own.Id, pLinks) then
        Exit(Own.QualifiedName);
    end;
    for var Link: TLink in pLinks do
      if Link.ClassId = Cur then Exit(Link.QName);
    Cur:= ParentOf(Cur);
  end;
end;

function TImplementorCounter.MethodsFor(const pIntf: TIntf; const pMember: TMember): Integer;
begin
  Result:= 0;
  var Links: TList<TLink>;
  if not FLinks.TryGetValue(pMember.Id, Links) then Exit;
  var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var C: Int64 in ClassesOf(pIntf) do
    begin
      var Name: string:= AnswerOf(C, pIntf, pMember, Links);
      if Name <> '' then Names.AddOrSetValue(Name, True);
    end;
    Result:= Names.Count;
  finally
    Names.Free;
  end;
end;

function TImplementorCounter.TryCount(const pPath: string; const pBetween: TProc; out pCounts: TJSONArray): Boolean;
begin
  pCounts:= nil;
  if (FStore = nil) or (ConnectionOf(FStore) = nil) then Exit(False);
  var FileId: Int64:= FStore.FindFileIdByPath(pPath);
  Result:= FileId > 0;
  if not Result then Exit;
  var State: string:= IndexState(FStore);
  if State <> FState then Forget;
  FState:= State;
  FBetween:= pBetween;
  FChildren.Clear;
  FSure.Clear;
  FPossible.Clear;
  var Counts: TJSONArray:= TJSONArray.Create;
  var Lines: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  var Names: TDictionary<Int64, string>:= TDictionary<Int64, string>.Create;
  try
    var Members: TArray<TMember>:= MembersOf(FileId);
    if Length(Members) > 0 then
    begin
      ReadTypes;
      ReadDelegates;
      ReadLinks(FileId);
    end;
    for var One: TMember in Members do
      if One.IsIntf then Names.Add(One.Id, One.Name);
    for var I: Integer:= 0 to High(Members) do
    begin
      if Assigned(FBetween) and (I mod STEP = 0) then FBetween();
      if Lines.ContainsKey(Members[I].Line) then Continue;
      var Intf: TIntf;
      Intf.Id:= if Members[I].IsIntf then Members[I].Id else Members[I].IntfId;
      if not Names.TryGetValue(Intf.Id, Intf.Name) then Continue;
      var N: Integer:= if Members[I].IsIntf then Length(ClassesOf(Intf)) else MethodsFor(Intf, Members[I]);
      if N = 0 then Continue;
      Lines.Add(Members[I].Line, True);
      var Item: TJSONObject:= TJSONObject.Create;
      Counts.AddElement(Item);
      Item.AddPair('line', TJSONNumber.Create(Members[I].Line - 1));
      Item.AddPair('count', TJSONNumber.Create(N));
    end;
    pCounts:= Counts;
    Counts:= nil;
  finally
    FBetween:= nil;
    Names.Free;
    Lines.Free;
    Counts.Free;
  end;
end;

end.
