unit DRagLint.LSP.SymbolSearch;

{ 2.13 LSP313: what `workspace/symbol` finds for a typed text: the name itself, names that begin with it, then names that
  contain it. An editor sends the text after every key and filters no further than it was given, so the parts of a name have
  to come from here. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>One symbol a search found, with the index it is in.</summary>
  TFoundSymbol = record
    /// <summary>The symbol's row.</summary>
    Sym  : TSymbol     ;
    /// <summary>The index the row and its ids belong to.</summary>
    Store: ISymbolStore;
  end;

const
  /// <summary>The most symbols one answer takes from the indexes of the project.</summary>
  SEARCH_MAX_PROJECT = 100;
  /// <summary>The most symbols one answer takes from a platform library.</summary>
  SEARCH_MAX_LIBRARY = 50;

/// <summary>Finds symbols by a part of their name.</summary>
/// <param name="AStores">The open indexes, in the order the server asks them.</param>
/// <param name="AQuery">The typed text; case does not count.</param>
/// <returns>The best matches first: the exact name, names that begin with the text, names with a word that begins with it, other
/// names that contain it; within one group the project before the library, then the shorter name.</returns>
/// <remarks>Parameters and local variables are left out. A text of one or two letters finds only names that begin with it: a
/// search inside names would read a whole library. When no name contains the text, similar names answer (a typing mistake).</remarks>
function SearchSymbols(const AStores: TArray<ISymbolStore>; const AQuery: string): TArray<TFoundSymbol>;

/// <summary>How well a name fits a typed text.</summary>
/// <param name="AName">The name of a symbol.</param>
/// <param name="AQuery">The typed text; not empty.</param>
/// <returns>0 the name itself, 1 it begins with the text, 2 a word in it does (`TDiscountRule` for `rule`), 3 it contains it,
/// 4 it does not.</returns>
function NameMatchRank(const AName, AQuery: string): Integer;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.Generics.Collections
  , System.Generics.Defaults
  , DRagLint.Query.CopyShadow
  , DRagLint.Query.UsageScope
  , DRagLint.Storage.SQLite
  ;

const
  RANK_EXACT  = 0;
  RANK_PREFIX = 1;
  RANK_WORD   = 2;
  RANK_INSIDE = 3;
  RANK_NONE   = 4;
  { the name index of the store holds groups of three letters }
  INSIDE_MIN_LENGTH = 3;
  NOT_SEARCHED = [skParam, skLocalVar, skInitialization, skFinalization];

type
  TRanked = record
    Found: TFoundSymbol;
    Rank : Integer     ;
    Order: Integer     ;  { position of the store }
  end;

function NameMatchRank(const AName, AQuery: string): Integer;
begin
  if SameText(AName, AQuery) then Exit(RANK_EXACT);
  if StartsText(AQuery, AName) then Exit(RANK_PREFIX);
  Result:= RANK_NONE;
  var LowName : string:= LowerCase(AName);
  var LowQuery: string:= LowerCase(AQuery);
  var At: Integer:= Pos(LowQuery, LowName);
  while At > 0 do
  begin
    Result:= RANK_INSIDE;
    if CharInSet(AName[At], ['A'..'Z']) or CharInSet(AName[At - 1], ['_', '.']) then Exit(RANK_WORD);
    At:= Pos(LowQuery, LowName, At + 1);
  end;
end;

function KindList: string;
begin
  Result:= '';
  for var Kind: TSymbolKind:= Low(TSymbolKind) to High(TSymbolKind) do
    if not (Kind in NOT_SEARCHED) then Result:= Result + (if Result = '' then '' else ',') + Kind.ToText;
end;

{ The rows of one store that contain the text, without repeats; more than the answer shows, the best ones are chosen later. }
function RowsOf(const AStore: ISymbolStore; const AQuery: string; ALimit: Integer): TArray<TSymbol>;
begin
  Result:= AStore.FindSymbolsByExactName(AQuery) + AStore.FindSymbolsByPrefix(AQuery, ALimit);
  { the search inside names is on the class, as for `query --contains` }
  if (Length(AQuery) >= INSIDE_MIN_LENGTH) and ((AStore as TObject) is TSQLiteSymbolStore) then
    Result:= Result + TSQLiteSymbolStore(AStore as TObject).FindByNameLike(AQuery, KindList, ALimit);
end;

function SearchSymbols(const AStores: TArray<ISymbolStore>; const AQuery: string): TArray<TFoundSymbol>;
var
  Ranked: TList<TRanked>;
  Seen  : TDictionary<Int64, Boolean>;
  Shadow: ICopyShadow;

  procedure Take(const ARows: TArray<TSymbol>; AOrder: Integer; ASimilar: Boolean);
  begin
    Seen.Clear;
    for var Sym: TSymbol in KeepSymbols(Shadow, AStores[AOrder].DbPath, AStores[AOrder], ARows) do
    begin
      if (Sym.Kind in NOT_SEARCHED) or not Seen.TryAdd(Sym.Id, True) then Continue;
      var Item: TRanked;
      Item.Found.Sym  := Sym;
      Item.Found.Store:= AStores[AOrder];
      Item.Rank       := NameMatchRank(Sym.Name, AQuery);
      Item.Order      := AOrder;
      if ASimilar or (Item.Rank < RANK_NONE) then Ranked.Add(Item);
    end;
  end;

begin
  Result:= nil;
  if (AQuery = '') or (Length(AStores) = 0) then Exit;
  Shadow:= LoadShadow(AStores);
  Seen  := nil;
  Ranked:= TList<TRanked>.Create;
  try
    Seen:= TDictionary<Int64, Boolean>.Create;
    for var I: Integer:= 0 to High(AStores) do
      if AStores[I] <> nil then Take(RowsOf(AStores[I], AQuery, SEARCH_MAX_PROJECT), I, False);
    if Ranked.Count = 0 then
      for var I: Integer:= 0 to High(AStores) do
        if AStores[I] <> nil then Take(AStores[I].FindSymbolsFuzzy(AQuery, SEARCH_MAX_LIBRARY), I, True);

    Ranked.Sort(TComparer<TRanked>.Construct(
      function(const A, B: TRanked): Integer
      begin
        Result:= A.Rank - B.Rank;
        if Result = 0 then Result:= A.Order - B.Order;
        if Result = 0 then Result:= Length(A.Found.Sym.Name) - Length(B.Found.Sym.Name);
        if Result = 0 then Result:= CompareText(A.Found.Sym.QualifiedName, B.Found.Sym.QualifiedName);
        if Result = 0 then Result:= CompareValue(A.Found.Sym.Id, B.Found.Sym.Id);
      end));

    var OfProject: Integer:= 0;
    var OfLibrary: Integer:= 0;
    for var Item: TRanked in Ranked do
      if IsLibraryDbPath(Item.Found.Store.DbPath) then
      begin
        if OfLibrary >= SEARCH_MAX_LIBRARY then Continue;
        Inc(OfLibrary);
        Result:= Result + [Item.Found];
      end
      else if OfProject < SEARCH_MAX_PROJECT then
      begin
        Inc(OfProject);
        Result:= Result + [Item.Found];
      end;
  finally
    Seen.Free;
    Ranked.Free;
  end;
end;

end.
