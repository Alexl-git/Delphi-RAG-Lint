unit DRagLint.Doc.CoveredBy;  // dl:ok cycle-participant-unit@5d9b -- HOVER300: split off Doc.SymbolFacts, which was in this cycle with the same code; it asks that unit for the capped list only

/// <summary>The "Covered by:" fact of a routine: the tests that reach it.</summary>
/// <remarks>Computed when a hover or a documentation block is built, never at index time: a test is indexed after or before the code it
/// calls, so a stored answer would depend on the order of the files. symbol_facts.covered_by stays empty.
/// A test reaches a routine when a chain of resolved calls leads to it, the walk of `ask tested-by` (DRagLint.Query.CallerWalk). A call
/// the index could not resolve is only a match by name. It is marked, comes after the proved tests, and is left out where the name
/// says nothing. HOVER300 (2.10): until then any call of the same name behind any receiver counted as proved, at every step of the
/// chain, so BeginUpdate of one class was "covered" by the tests of every other one.
/// The memos are not thread-safe: the thread that builds the facts calls all of it.</remarks>

interface

uses
  DRagLint.Core.Model,  // dl:unit DRagLint.Core.Model accepted -- the confidence word is part of the contract of FindUnresolvedNameCallers
  DRagLint.Core.Interfaces;

const
  /// <summary>What follows a test that is known by the name of the call only, in a documentation block.</summary>
  NAME_MATCH_MARK = ' (unverified)';

/// <summary>The tests that reach a routine.</summary>
/// <param name="pStore">The open index; nil gives ''.</param>
/// <param name="pSymbol">The routine; any other kind gives ''.</param>
/// <returns>Full names of the test methods, proved ones first, each group by name, at most five and then ' (+N more)'. A name that
/// ends with NAME_MATCH_MARK calls a routine of this name which the index could not resolve. '' when no test is known.</returns>
/// <remarks>A test is a method with a [Test] or [TestCase] attribute. A file without such attributes goes by its conventions: a routine
/// Test*, or a method of a class Test* / *Test / *Tests, in a file Test* / *Test; or a method of a descendant of TTestCase.</remarks>
function ComputeCoveredBy(const pStore: ISymbolStore; const pSymbol: TSymbol): string;

/// <summary>A line of facts as a hover shows it: the mark is written out.</summary>
/// <param name="pFact">The line of the documentation block, for example 'Covered by: UShopTest.TShopTests.Sells (unverified)'.</param>
/// <returns>The line with '(same name only)' behind such a test; any other line unchanged.</returns>
function HoverFact(const pFact: string): string;

/// <summary>pStore.FindResolvedCallers, asked once per routine.</summary>
/// <param name="pStore">The open index.</param>
/// <param name="pSymbolId">The routine that is called.</param>
/// <returns>The answer of the store, unchanged.</returns>
function MemoResolvedCallers(const pStore: ISymbolStore; pSymbolId: Int64): TArray<TResolvedCaller>;

/// <summary>Forgets every answer that was kept.</summary>
/// <remarks>The answers are kept by the address of the store: call it whenever a store is freed or opened again.</remarks>
procedure ClearCoveredByMemos;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.Doc.SymbolFacts,
  DRagLint.Query.CallerWalk,
  DRagLint.Storage.SQLite;

const
  SHOWN_MAX = 5;
  { calls between a test and the routine }
  HOPS_MAX = 3;
  { routines one walk reaches at most }
  WALK_MAX = 5000;
  { a name more routines than this carry says nothing about one of them }
  SAME_NAME_MAX = 3;
  LABEL_TEXT = 'Covered by: ';
  NAME_MATCH_TEXT = ' (same name only)';
  TEST_WORD = 'Test';
  ROUTINES_SQL = '(''method'',''procedure'',''function'')';

type
  { The tests of one index, read file by file: an index has more tests than one question needs. }
  TIndexTests = class
  strict private
    FFiles: TDictionary<Int64, Boolean>;
    FIds: TDictionary<Int64, Boolean>;
    FFixtures: TDictionary<Int64, Boolean>;
    FStore: Pointer;
    FConnection: TFDConnection;
    FHasTestCase: Boolean;
    FIsEmpty: Boolean;
    procedure LoadFile(pFileId: Int64);
    procedure LoadByConvention(pFileId: Int64);
    function IsFixture(const pStore: ISymbolStore; pClassId: Int64): Boolean;
  public
    constructor Create(const pStore: ISymbolStore);
    destructor Destroy; override;
    function IsTest(const pStore: ISymbolStore; pSymbolId: Int64): Boolean;
    property IsEmpty: Boolean read FIsEmpty;
    property Store: Pointer read FStore;
  end;
var
  GCallers: TDictionary<string, TArray<TResolvedCaller>>;
  GSymbols: TDictionary<string, TSymbol>;
  GNameCounts: TDictionary<string, Integer>;
  GTests: TIndexTests;

{ nil for a store that is no index file. }
function ConnectionOf(const pStore: ISymbolStore): TFDConnection;
begin
  Result:= if pStore is TSQLiteSymbolStore then (pStore as TSQLiteSymbolStore).GetConnection else nil;
end;

function MemoKey(const pStore: ISymbolStore; const pRest: string): string;
begin
  Result:= IntToHex(NativeUInt(Pointer(pStore))) + ':' + pRest;
end;

function HoverFact(const pFact: string): string;
begin
  Result:= if pFact.StartsWith(LABEL_TEXT) then pFact.Replace(NAME_MATCH_MARK, NAME_MATCH_TEXT) else pFact;
end;

function MemoResolvedCallers(const pStore: ISymbolStore; pSymbolId: Int64): TArray<TResolvedCaller>;
begin
  var Key:= MemoKey(pStore, IntToStr(pSymbolId));
  if GCallers.TryGetValue(Key, Result) then
    Exit;
  Result:= pStore.FindResolvedCallers(pSymbolId);
  GCallers.Add(Key, Result);
end;

function MemoSymbol(const pStore: ISymbolStore; pSymbolId: Int64): TSymbol;
begin
  var Key:= MemoKey(pStore, IntToStr(pSymbolId));
  if GSymbols.TryGetValue(Key, Result) then
    Exit;
  Result:= pStore.GetSymbolById(pSymbolId);
  GSymbols.Add(Key, Result);
end;

procedure ClearCoveredByMemos;
begin
  if not Assigned(GCallers) then
    Exit;
  GCallers.Clear;
  GSymbols.Clear;
  GNameCounts.Clear;
  FreeAndNil(GTests);
end;

constructor TIndexTests.Create(const pStore: ISymbolStore);
begin
  inherited Create;
  FStore:= Pointer(pStore);
  FConnection:= ConnectionOf(pStore);
  FFiles:= TDictionary<Int64, Boolean>.Create;
  FIds:= TDictionary<Int64, Boolean>.Create;
  FFixtures:= TDictionary<Int64, Boolean>.Create;
  FHasTestCase:= pStore.HasTestCaseAncestryNames;
  FIsEmpty:= not FHasTestCase and not pStore.HasTestRoutineMarkers and not HasTestAttributes(FConnection);
end;

destructor TIndexTests.Destroy;
begin
  FFixtures.Free;
  FIds.Free;
  FFiles.Free;
  inherited;
end;

procedure TIndexTests.LoadFile(pFileId: Int64);
begin
  if not FFiles.TryAdd(pFileId, True) then
    Exit;
  if not LoadTestMethodIds(FConnection, FIds, pFileId) then
    LoadByConvention(pFileId);
end;

{ A file named Test* or *Test that holds no [Test] attribute: its routines Test* and the methods of its classes Test*, *Test, *Tests. }
procedure TIndexTests.LoadByConvention(pFileId: Int64);
begin
  var Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= FConnection;
    Query.SQL.Text:= 'SELECT path FROM files WHERE id = :f';
    Query.ParamByName('f').AsLargeInt:= pFileId;
    Query.Open;
    var Name:= ChangeFileExt(ExtractFileName(Query.Fields[0].AsString), '');
    if not StartsText(TEST_WORD, Name) and not EndsText(TEST_WORD, Name) then
      Exit;
    Query.Close;
    Query.SQL.Text:= 'SELECT s.id FROM symbols s LEFT JOIN symbols p ON p.id = s.parent_id WHERE s.file_id = :f AND s.kind IN ' +
      ROUTINES_SQL + ' AND (s.name LIKE ''Test%'' OR (p.kind = ''class'' AND (p.name LIKE ''Test%'' OR p.name LIKE ''%Test'' OR ' +
      'p.name LIKE ''%Tests'')))';
    Query.ParamByName('f').AsLargeInt:= pFileId;
    Query.Open;
    while not Query.Eof do
    begin
      FIds.AddOrSetValue(Query.Fields[0].AsLargeInt, True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;
function TIndexTests.IsFixture(const pStore: ISymbolStore; pClassId: Int64): Boolean;
begin
  if FFixtures.TryGetValue(pClassId, Result) then
    Exit;
  Result:= False;
  for var Ancestor in pStore.GetTransitiveAncestors(pClassId) do
    Result:= Result or Ancestor.MatchesName('TTestCase');
  FFixtures.Add(pClassId, Result);
end;

function TIndexTests.IsTest(const pStore: ISymbolStore; pSymbolId: Int64): Boolean;
begin
  LoadFile(MemoSymbol(pStore, pSymbolId).FileId);
  if FIds.ContainsKey(pSymbolId) then
    Exit(True);
  if not FHasTestCase then
    Exit(False);
  var ParentId:= MemoSymbol(pStore, pSymbolId).ParentId;
  Result:= (ParentId > 0) and (MemoSymbol(pStore, ParentId).Kind = skClass) and IsFixture(pStore, ParentId);
end;

{ Adds the tests among the seeds and the routines that reach them by resolved calls. }
procedure AddTests(const pStore: ISymbolStore; const pSeeds: TArray<Int64>; pHops: Integer; pSelf: Int64; pNames: TStringList);
begin
  var Reached:= TDictionary<Int64, Integer>.Create;
  try
    WalkCallers(ConnectionOf(pStore), pSeeds, pHops, WALK_MAX, function(pId: Int64): Boolean
      begin
        Result:= GTests.IsTest(pStore, pId);
      end, Reached);
    for var Id in Reached.Keys do
      if (Id <> pSelf) and GTests.IsTest(pStore, Id) then
        pNames.Add(MemoSymbol(pStore, Id).QualifiedName);
  finally
    Reached.Free;
  end;
end;

{ How many routines carry the name. }
function RoutinesNamed(const pStore: ISymbolStore; const pName: string): Integer;
begin
  var Key:= MemoKey(pStore, pName.ToLower);
  if GNameCounts.TryGetValue(Key, Result) then
    Exit;
  Result:= 0;
  for var Symbol in pStore.FindSymbolsByNameAnyCase(pName) do
    if CanBeCallTarget(Symbol.Kind) then
      Inc(Result);
  GNameCounts.Add(Key, Result);
end;

{ The routines around the calls of this name that no declaration was found for and that could mean the routine: its unit is in reach,
  and the receiver, when its type is known, is no other class. }
function UnresolvedCallers(const pStore: ISymbolStore; const pSymbol: TSymbol): TArray<Int64>;
begin
  Result:= [];
  var Owner:= '';
  if pSymbol.ParentId > 0 then
  begin
    var Parent:= MemoSymbol(pStore, pSymbol.ParentId);
    if Parent.Kind in [skClass, skInterface, skRecord] then
      Owner:= Parent.Name;
  end;
  for var Caller in pStore.FindUnresolvedNameCallers(pSymbol.Name, True, pSymbol.FileId, Owner) do
    if (Caller.EnclosingSymbolId > 0) and (Caller.EnclosingSymbolId <> pSymbol.Id) and
      not Caller.Confidence.StartsWith(CALLER_CONFIDENCE_FOREIGN_TYPED) then
      Result:= Result + [Caller.EnclosingSymbolId];
end;

{ A routine inside another one: only that one can call it. }
function IsNested(const pStore: ISymbolStore; const pSymbol: TSymbol): Boolean;
begin
  Result:= (pSymbol.ParentId > 0) and CanBeCallTarget(MemoSymbol(pStore, pSymbol.ParentId).Kind);
end;

function NewNames: TStringList;
begin
  Result:= TStringList.Create(dupIgnore, True, False);
end;

function ComputeCoveredBy(const pStore: ISymbolStore; const pSymbol: TSymbol): string;
begin
  Result:= '';
  if (pSymbol.Id <= 0) or not CanBeCallTarget(pSymbol.Kind) or not Assigned(ConnectionOf(pStore)) then
    Exit;
  if not Assigned(GTests) or (GTests.Store <> Pointer(pStore)) then
  begin
    FreeAndNil(GTests);
    GTests:= TIndexTests.Create(pStore);
  end;
  if GTests.IsEmpty then
    Exit;

  var Proved:= NewNames;
  var ByName:= NewNames;
  var Shown:= TList<string>.Create;
  try
    AddTests(pStore, [pSymbol.Id], HOPS_MAX, pSymbol.Id, Proved);
    if not IsNested(pStore, pSymbol) and (RoutinesNamed(pStore, pSymbol.Name) <= SAME_NAME_MAX) then
    begin
      var Seeds:= UnresolvedCallers(pStore, pSymbol);
      if Assigned(Seeds) then
        AddTests(pStore, Seeds, HOPS_MAX - 1, pSymbol.Id, ByName);
    end;
    Shown.AddRange(Proved.ToStringArray);
    for var Name in ByName do
      if Proved.IndexOf(Name) < 0 then
        Shown.Add(Name + NAME_MATCH_MARK);
    Result:= JoinCappedDisplay(Shown, SHOWN_MAX);
  finally
    Shown.Free;
    ByName.Free;
    Proved.Free;
  end;
end;

initialization
  GCallers:= TDictionary<string, TArray<TResolvedCaller>>.Create;
  GSymbols:= TDictionary<string, TSymbol>.Create;
  GNameCounts:= TDictionary<string, Integer>.Create;

finalization
  GTests.Free;
  GNameCounts.Free;
  GSymbols.Free;
  GCallers.Free;

end.
