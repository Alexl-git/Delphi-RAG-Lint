unit DRagLint.V270.ClassChain;

{ The ancestors of a class over two indexes: the project's, continued in the platform library where the project ends. A
  name that stands for more than one class is narrowed by the uses clause of the unit that names it; when that does not
  leave one class, the answer is "unknown" (an empty chain) and the asking rule stays silent. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>One class of a chain and the index it was read from.</summary>
  TChainClass = record
    /// <summary>The index that holds the class.</summary>
    Store: ISymbolStore;
    /// <summary>The class (or, as the target of a helper, the record) itself.</summary>
    Symbol: TSymbol;
  end;

  /// <summary>Reads class chains and members from the project index and the platform library.</summary>
  /// <remarks>A plain value: holds two interface references, owns nothing else. Use it on the thread that owns the stores.</remarks>
  TClassChain = record
  strict private
    FStore: ISymbolStore;
    FLib  : ISymbolStore;
    function TypeSymbol(const AName: string; AFileId: Int64): TChainClass;
    procedure AddAncestors(const AFrom: TChainClass; var AChain: TArray<TChainClass>);
  public
    /// <summary>Makes a reader.</summary>
    /// <param name="AStore">The project index, or nil.</param>
    /// <param name="ALib">The platform library index, or nil.</param>
    /// <returns>The reader; without a project index every chain is empty.</returns>
    class function Make(const AStore, ALib: ISymbolStore): TClassChain; static;
    /// <summary>The class of the platform library that a unit of the project means by a name.</summary>
    /// <param name="AName">The class name without a unit.</param>
    /// <param name="AFileId">The file that names it, in the project index.</param>
    /// <returns>The only library class of that name; of several, the one whose unit the file uses, where a plain 'Forms' means
    /// the VCL unless the file names a unit of FireMonkey. Id 0 when that is not one class.</returns>
    function InLibrary(const AName: string; AFileId: Int64): TSymbol;
    /// <summary>A class followed by its ancestor classes, nearest first, TObject last.</summary>
    /// <param name="AType">The type as written; type arguments are ignored.</param>
    /// <param name="AFileId">The file that names it, in the project index.</param>
    /// <returns>Empty when the name is no known class or record, or stands for more than one. Interfaces are left out. The chain
    /// stops early at an ancestor no index holds.</returns>
    function Classes(const AType: string; AFileId: Int64): TArray<TChainClass>;
    /// <summary>The ancestor classes of a class of the project, nearest first, without the class.</summary>
    /// <param name="AClass">A class symbol of the project index.</param>
    /// <returns>See Classes.</returns>
    function Ancestors(const AClass: TSymbol): TArray<TChainClass>;
    /// <summary>The members of one name that a class declares itself.</summary>
    /// <param name="AClass">One class of a chain.</param>
    /// <param name="AName">The member, any case.</param>
    /// <returns>The first declaration; Id 0 when there is none.</returns>
    class function Member(const AClass: TChainClass; const AName: string): TSymbol; static;
    /// <summary>True when a class or record helper for this class declares a member of the name.</summary>
    /// <param name="AClass">One class of a chain.</param>
    /// <param name="AName">The member, any case.</param>
    /// <returns>Looks in the project and in the library, whether or not the helper is in scope.</returns>
    function HelperHas(const AClass: TChainClass; const AName: string): Boolean;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.Lint.InReach
  ;

const
  ROOT_CLASS = 'TObject';
  SYSTEM_UNIT = 'System';
  FMX_SCOPE = 'FMX.';

{ `TFoo = class;`: a forward declaration, no body. }
function IsStub(const ASymbol: TSymbol): Boolean;
begin
  Result:= (ASymbol.Kind = skClass) and (ASymbol.Heritage.Trim = '') and (ASymbol.EndLine <= ASymbol.StartLine);
end;

function ChainClass(const AStore: ISymbolStore; const ASymbol: TSymbol): TChainClass;
begin
  Result.Store:= AStore;
  Result.Symbol:= ASymbol;
end;

{ The unit a file holds, from its name. }
function UnitOf(const AStore: ISymbolStore; AFileId: Int64): string;
begin
  Result:= ChangeFileExt(ExtractFileName(AStore.GetFilePath(AFileId)), '');
end;

function TClassChain.InLibrary(const AName: string; AFileId: Int64): TSymbol;
var
  LFound: TArray<TSymbol>;
  LUsed : TArray<TSymbol>;
begin
  Result:= Default(TSymbol);
  if FLib = nil then Exit;
  for var LSymbol: TSymbol in FLib.FindSymbolsByNameAnyCase(AName) do
    if (LSymbol.Kind = skClass) and not LSymbol.IsHelper and not IsStub(LSymbol) and not IsHiddenFrom(LSymbol, IN_LIBRARY) then
      LFound:= LFound + [LSymbol];
  if Length(LFound) = 1 then Exit(LFound[0]);
  if (LFound = nil) or (FStore = nil) then Exit;
  var LUses: TArray<TUnitUse>:= FStore.GetUnitUsesForFile(AFileId);
  var LFmx: Boolean:= False;
  for var LUse: TUnitUse in LUses do LFmx:= LFmx or LUse.UnitName.StartsWith(FMX_SCOPE, True);
  for var LSymbol: TSymbol in LFound do
  begin
    var LUnit: string:= UnitOf(FLib, LSymbol.FileId);
    if SameText(LUnit, SYSTEM_UNIT) then Exit(LSymbol);
    if not LFmx and LUnit.StartsWith(FMX_SCOPE, True) then Continue;
    for var LUse: TUnitUse in LUses do
      if SameText(LUse.UnitName, LUnit) or LUnit.EndsWith('.' + LUse.UnitName, True) then
      begin
        LUsed:= LUsed + [LSymbol];
        Break;
      end;
  end;
  if Length(LUsed) = 1 then Result:= LUsed[0];
end;

function TClassChain.TypeSymbol(const AName: string; AFileId: Int64): TChainClass;
begin
  Result:= Default(TChainClass);
  if (FStore = nil) or (AName = '') then Exit;
  { 2.8: the project's types of that name are all out of reach of the file, and the library has the class }
  if InReach(FStore, AFileId, FStore.FindSymbolsByExactName(AName)) = nil then
  begin
    Result:= ChainClass(FLib, InLibrary(AName, AFileId));
    if Result.Symbol.Id > 0 then Exit;
  end;
  Result:= ChainClass(FStore, FStore.ResolveTypeNameToClass(AName, AFileId));
  if Result.Symbol.Id > 0 then Exit;
  { a project type the resolver could not pick is unknown, not a library class }
  for var LSymbol: TSymbol in FStore.FindSymbolsByNameAnyCase(AName) do
    if LSymbol.Kind in [skClass, skInterface, skRecord, skTypeAlias, skEnum] then Exit;
  Result:= ChainClass(FLib, InLibrary(AName, AFileId));
end;

procedure TClassChain.AddAncestors(const AFrom: TChainClass; var AChain: TArray<TChainClass>);
begin
  for var LAncestor: TTypeAncestor in AFrom.Store.GetTransitiveAncestors(AFrom.Symbol.Id) do
  begin
    if SameText(LAncestor.Kind, 'interface') then Continue;
    if LAncestor.SymbolId > 0 then
    begin
      var LSymbol: TSymbol:= AFrom.Store.GetSymbolById(LAncestor.SymbolId);
      if LSymbol.Kind = skClass then AChain:= AChain + [ChainClass(AFrom.Store, LSymbol)];
    end
    else if AFrom.Store = FStore then
    begin
      { the project ends here: go on in the library, seen from the last class the project declares }
      var LFile: Int64:= AChain[High(AChain)].Symbol.FileId;
      var LNext: TChainClass:= ChainClass(FLib, InLibrary(CmpLeaf(LAncestor.Name), LFile));
      if LNext.Symbol.Id = 0 then Continue;
      AChain:= AChain + [LNext];
      AddAncestors(LNext, AChain);
    end;
  end;
end;

class function TClassChain.Make(const AStore, ALib: ISymbolStore): TClassChain;
begin
  Result.FStore:= AStore;
  Result.FLib:= ALib;
end;

function TClassChain.Classes(const AType: string; AFileId: Int64): TArray<TChainClass>;
begin
  var LClass: TChainClass:= TypeSymbol(CmpLeaf(AType), AFileId);
  if (LClass.Symbol.Id = 0) or (LClass.Symbol.Kind not in [skClass, skRecord]) then Exit(nil);
  Result:= [LClass];
  if LClass.Store = FStore then Exit(Result + Ancestors(LClass.Symbol));
  AddAncestors(LClass, Result);
  if not SameText(Result[High(Result)].Symbol.Name, ROOT_CLASS) then
  begin
    var LRoot: TSymbol:= InLibrary(ROOT_CLASS, AFileId);
    if LRoot.Id > 0 then Result:= Result + [ChainClass(FLib, LRoot)];
  end;
end;

function TClassChain.Ancestors(const AClass: TSymbol): TArray<TChainClass>;
begin
  var LFrom: TChainClass:= ChainClass(FStore, AClass);
  Result:= [LFrom];
  AddAncestors(LFrom, Result);
  if (AClass.Kind = skClass) and not SameText(Result[High(Result)].Symbol.Name, ROOT_CLASS) then
  begin
    var LRoot: TSymbol:= InLibrary(ROOT_CLASS, AClass.FileId);
    if LRoot.Id > 0 then Result:= Result + [ChainClass(FLib, LRoot)];
  end;
  Delete(Result, 0, 1);
end;

class function TClassChain.Member(const AClass: TChainClass; const AName: string): TSymbol;
begin
  Result:= AClass.Store.FindChildSymbolByName(AClass.Symbol.Id, AName);
end;

function TClassChain.HelperHas(const AClass: TChainClass; const AName: string): Boolean;
begin
  Result:= False;
  for var LStore: ISymbolStore in [FStore, FLib] do
    if LStore <> nil then
      for var LEdge: THelperEdge in LStore.FindHelpersOfType(AClass.Symbol.Name) do
        if LStore.FindChildSymbolByName(LEdge.HelperSymbolId, AName).Id > 0 then Exit(True);
end;

end.
