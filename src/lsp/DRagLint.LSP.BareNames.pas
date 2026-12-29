unit DRagLint.LSP.BareNames;

{ 2.13 LSP313: the names completion offers for a word without a dot, nearest scope first: the routine, its class with the
  ancestors, the own unit, the project, the platform library. A name that cannot be written here at all is left out: a local
  of another routine, a private or protected member that is closed to this place. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Where a name comes from; the order is the order of the list.</summary>
  TNameTier = (ntLocal, ntMember, ntUnit, ntProject, ntProjectMember, ntLibrary, ntLibraryMember);

  /// <summary>One name to offer.</summary>
  TBareName = record
    /// <summary>The symbol; Id 0 for a name read from the editor's text.</summary>
    Sym  : TSymbol     ;
    /// <summary>The index of the symbol; nil for a name read from the editor's text.</summary>
    Store: ISymbolStore;
    /// <summary>Where it comes from.</summary>
    Tier : TNameTier   ;
  end;

const
  /// <summary>The most names one answer holds.</summary>
  BARE_NAMES_MAX = 200;

/// <summary>The names that begin with a typed word at a position, nearest scope first and by name within one.</summary>
/// <param name="AStores">The indexes that answer for the file.</param>
/// <param name="AFile">Path of the file; its text is the editor's, when the editor sent it.</param>
/// <param name="ALine">1-based line.</param>
/// <param name="ACol">1-based character column of the caret.</param>
/// <param name="APrefix">The typed word; not empty.</param>
/// <param name="ACut">True when there are more names than returned: the client must ask again after the next key.</param>
/// <returns>At most BARE_NAMES_MAX names. Public members of other classes come last in their group: they need an object, or a
/// `with`.</returns>
function BareNamesAt(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer; const APrefix: string;
  out ACut: Boolean): TArray<TBareName>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , TreeSitter
  , DRagLint.Core.Encoding
  , DRagLint.Core.LiveDocs
  , DRagLint.LSP.LocalScope
  , DRagLint.LSP.SyntaxTree
  , DRagLint.Query.CallerSites
  , DRagLint.Query.CopyShadow
  , DRagLint.Query.UsageScope
  ;

const
  { rows asked of one index; its answer is by name, the nearest names are chosen from it }
  ROWS_PER_STORE = 200;
  CLASS_KINDS    = [skClass, skRecord, skInterface];
  LOCAL_KINDS    = [skParam, skLocalVar];
  { no names of Pascal code, or (a component) the second row of a field }
  NOT_OFFERED    = [skForm, skComponent, skSqlTable..skSqlConstraint, skInitialization, skFinalization];
  { ancestors followed from one index into another }
  ANCESTORS_MAX  = 64;

type
  TCollector = class
  strict private
    FStores : TArray<ISymbolStore>;
    FFile   : string;
    FPrefix : string;
    FSeen   : TDictionary<string, Boolean>;
    FFamily : TDictionary<string, Boolean>;  { lower-case names of the enclosing class and its ancestors }
    FClass  : string;                        { lower-case name of the enclosing class }
    FFound  : TList<TBareName>;
    FRoutine: Int64;                         { the routine at the caret in the index of the file }
    FOwner  : ISymbolStore;                  { the index of the file; nil when none has it }
    FCut    : Boolean;
    procedure Add(const ASym: TSymbol; const AStore: ISymbolStore; ATier: TNameTier);
    procedure AddFamily(const AName: string);
    function TierOf(const ASym: TSymbol; const AStore: ISymbolStore; out ATier: TNameTier): Boolean;
    procedure AddRow(const ASym: TSymbol; const AStore: ISymbolStore);
    procedure ReadText(ALine, ACol: Integer; out AClass: string);
    procedure ReadStores;
  public
    constructor Create(const AStores: TArray<ISymbolStore>; const AFile, APrefix: string);
    destructor Destroy; override;
    function Run(ALine, ACol: Integer; out ACut: Boolean): TArray<TBareName>;
  end;

{ A class name without its type parameters and without the classes around it: `TOuter.TList<T>` is `tlist`. }
function ClassKey(const AName: string): string;
begin
  Result:= AName;
  if Pos('<', Result) > 0 then Result:= Copy(Result, 1, Pos('<', Result) - 1);
  Result:= LowerCase(Copy(Result, LastDelimiter('.', Result) + 1, MaxInt)).Trim;
end;

constructor TCollector.Create(const AStores: TArray<ISymbolStore>; const AFile, APrefix: string);
begin
  inherited Create;
  FStores:= AStores;
  FFile  := AFile;
  FPrefix:= APrefix;
  FSeen  := TDictionary<string, Boolean>.Create;
  FFamily:= TDictionary<string, Boolean>.Create;
  FFound := TList<TBareName>.Create;
end;

destructor TCollector.Destroy;
begin
  FFound.Free;
  FFamily.Free;
  FSeen.Free;
  inherited;
end;

procedure TCollector.Add(const ASym: TSymbol; const AStore: ISymbolStore; ATier: TNameTier);
var
  Item: TBareName;
begin
  if not StartsText(FPrefix, ASym.Name) then Exit;
  { overloads stay apart by their heading; of the members of other classes one per name is enough, and a local hides everything of its name }
  var Key: string:= LowerCase(ASym.Name);
  if FSeen.ContainsKey(Key) then Exit;
  var Full: string:= Key + #9 + Ord(ASym.Kind).ToString + #9 + (if ATier in [ntProjectMember, ntLibraryMember] then '' else ASym.Signature);
  if not FSeen.TryAdd(Full, True) then Exit;
  if ATier = ntLocal then FSeen.Add(Key, True);
  Item.Sym  := ASym;
  Item.Store:= AStore;
  Item.Tier := ATier;
  FFound.Add(Item);
end;

{ The names of the ancestors one index knows of a class. }
function AncestorsIn(const AStore: ISymbolStore; const AClass: string): TArray<string>;
begin
  Result:= nil;
  for var Row: TSymbol in AStore.FindSymbolsByNameOfKinds(AClass, CLASS_KINDS) do
    for var Ancestor: TTypeAncestor in AStore.GetTransitiveAncestors(Row.Id) do
      Result:= Result + [Ancestor.Name, Ancestor.ResolvedName];
end;

{ The class AName and its ancestors. An index knows an ancestor of another index by name only, so each name is asked everywhere. }
procedure TCollector.AddFamily(const AName: string);
begin
  var Open: TArray<string>:= [AName];
  var Next: Integer:= 0;
  while (Next < Length(Open)) and (Next < ANCESTORS_MAX) do
  begin
    var Key: string:= ClassKey(Open[Next]);
    Inc(Next);
    if (Key = '') or not FFamily.TryAdd(Key, True) then Continue;
    for var Store: ISymbolStore in FStores do
      if Store <> nil then Open:= Open + AncestorsIn(Store, Key);
  end;
end;

{ False for a name that cannot be written at the caret. }
function TCollector.TierOf(const ASym: TSymbol; const AStore: ISymbolStore; out ATier: TNameTier): Boolean;
begin
  Result := True;
  var OwnFile: Boolean:= (AStore = FOwner) and SameText(AStore.GetFilePath(ASym.FileId), FFile);
  var IsLibrary: Boolean:= IsLibraryDbPath(AStore.DbPath);
  ATier:= if OwnFile then ntUnit else if IsLibrary then ntLibrary else ntProject;
  if ASym.Kind in LOCAL_KINDS then
  begin
    { the heading of a method may leave its parameters out; the index has them from the class }
    ATier:= ntLocal;
    Exit(OwnFile and (FRoutine > 0) and (ASym.ParentId = FRoutine) and (ASym.Kind = skParam));
  end;
  if ASym.ParentId <= 0 then Exit;
  var Parent: TSymbol:= AStore.GetSymbolById(ASym.ParentId);
  if Parent.Kind in ROUTINE_KINDS then Exit(False); { a constant or a routine inside another routine; the caret's own ones come from the text }
  if Parent.Kind not in CLASS_KINDS then Exit;
  { without `strict`, private and protected members are open to the whole unit }
  var Words: string:= LowerCase(ASym.Modifiers);
  var Open: Boolean:= OwnFile and not Words.Contains('strict');
  if FFamily.ContainsKey(ClassKey(Parent.Name)) then
  begin
    ATier:= ntMember;
    Exit(Open or not Words.Contains('private') or (OwnFile and (ClassKey(Parent.Name) = FClass)));
  end;
  ATier:= if IsLibrary then ntLibraryMember else ntProjectMember;
  Result:= Open or not (Words.Contains('private') or Words.Contains('protected'));
end;

procedure TCollector.AddRow(const ASym: TSymbol; const AStore: ISymbolStore);
var
  Tier: TNameTier;
begin
  if StartsText(FPrefix, ASym.Name) and (ASym.Kind not in NOT_OFFERED) and TierOf(ASym, AStore, Tier) then Add(ASym, AStore, Tier);
end;

{ The locals of the routine at the caret, from the text the editor shows. }
procedure TCollector.ReadText(ALine, ACol: Integer; out AClass: string);
const
  LF = 10;
begin
  AClass:= '';
  var FromEditor: Boolean;
  var Source: TBytes:= TLiveDocuments.ReadBytes(FFile, FromEditor);
  if not FromEditor then Source:= EnsureUtf8Bytes(Source, FFile);
  var Tree: TTSTree:= ParseDelphiUtf8(Source, FFile);
  if Tree = nil then Exit;
  try
    var Start: Integer:= 0;
    var Line: Integer:= 1;
    while (Line < ALine) and (Start < Length(Source)) do
    begin
      if Source[Start] = LF then Inc(Line);
      Inc(Start);
    end;
    { the caret is after the word; its last letter is in the word }
    var ByteCol: Integer:= Utf8CharColToByteCol(Source, Start, ACol - 1) - 1;
    for var Local: TLocalName in TLocalScope.VisibleAt(Tree.RootNode, Source, ALine - 1, ByteCol, AClass) do
    begin
      var Sym: TSymbol:= Default(TSymbol);
      Sym.Name     := Local.Name;
      Sym.Kind     := Local.Kind;
      Sym.Signature:= Local.TypeText;
      Add(Sym, nil, ntLocal);
    end;
  finally
    Tree.Free;
  end;
end;

procedure TCollector.ReadStores;
begin
  { the own unit whole: a part of its names could be cut from the rows below }
  if FOwner <> nil then
    for var Sym: TSymbol in FOwner.FindSymbolsByFile(FFile) do AddRow(Sym, FOwner);
  var Shadow: ICopyShadow:= LoadShadow(FStores); { 1.67 COND-READ: a copied unit's names come once, from the project copy }
  for var Store: ISymbolStore in FStores do
  begin
    if Store = nil then Continue;
    var Rows: TArray<TSymbol>:= Store.FindSymbolsByPrefix(FPrefix, ROWS_PER_STORE);
    if Length(Rows) >= ROWS_PER_STORE then FCut:= True;
    for var Sym: TSymbol in KeepSymbols(Shadow, Store.DbPath, Store, Rows) do
      if (Store <> FOwner) or not SameText(Store.GetFilePath(Sym.FileId), FFile) then AddRow(Sym, Store);
  end;
end;

function TCollector.Run(ALine, ACol: Integer; out ACut: Boolean): TArray<TBareName>;
var
  OfClass: string;
begin
  FCut:= False;
  for var Store: ISymbolStore in FStores do
  begin
    if Store = nil then Continue;
    var FileId: Int64:= Store.FindFileIdByPath(FFile);
    if FileId <= 0 then Continue;
    FOwner  := Store;
    FRoutine:= Store.FindEnclosingRoutineByImpl(FileId, ALine).Id;
    Break;
  end;
  ReadText(ALine, ACol, OfClass);
  FClass:= ClassKey(OfClass);
  if FClass <> '' then AddFamily(OfClass);
  ReadStores;

  FFound.Sort(TComparer<TBareName>.Construct(
    function(const A, B: TBareName): Integer
    begin
      Result:= Ord(A.Tier) - Ord(B.Tier);
      if Result = 0 then Result:= CompareText(A.Sym.Name, B.Sym.Name);
      if Result = 0 then Result:= CompareText(A.Sym.QualifiedName, B.Sym.QualifiedName);
      if Result = 0 then Result:= CompareText(A.Sym.Signature, B.Sym.Signature);
    end));
  if FFound.Count > BARE_NAMES_MAX then
  begin
    FCut:= True;
    FFound.Count:= BARE_NAMES_MAX;
  end;
  ACut  := FCut;
  Result:= FFound.ToArray;
end;

function BareNamesAt(const AStores: TArray<ISymbolStore>; const AFile: string; ALine, ACol: Integer; const APrefix: string;
  out ACut: Boolean): TArray<TBareName>;
begin
  var Collector: TCollector:= TCollector.Create(AStores, AFile, APrefix);
  try
    Result:= Collector.Run(ALine, ACol, ACut);
  finally
    Collector.Free;
  end;
end;

end.
