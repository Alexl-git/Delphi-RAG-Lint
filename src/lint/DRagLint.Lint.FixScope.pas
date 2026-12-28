unit DRagLint.Lint.FixScope;

{ 2.8 FIXPROOF28. What a bare name means in a unit, as far as the project index and the platform library can tell: a fix that writes
  or keeps a call of Free, FreeAndNil or Assigned is right only when that call is the RTL's. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

/// <summary>Does the bare name AName stand for what the RTL declares?</summary>
/// <param name="AStore">The project index; nil gives False.</param>
/// <param name="AFileId">The file that writes the name.</param>
/// <param name="ALibraries">The platform libraries of the run.</param>
/// <param name="AName">The name.</param>
/// <param name="AKinds">The kinds of declaration that could hide the RTL's.</param>
/// <returns>False when a unit of the project or another library unit this one uses declares it, or a used unit is in no index.</returns>
function IsRtlName(const AStore: ISymbolStore; AFileId: Int64; const ALibraries: TArray<ISymbolStore>; const AName: string;
  const AKinds: TSymbolKindFilter): Boolean;

/// <summary>May a class helper give a class a Free that is not TObject's?</summary>
/// <param name="AStore">The project index; nil gives True.</param>
/// <param name="AFileId">The file that calls Free.</param>
/// <param name="ALibraries">The platform libraries of the run.</param>
/// <returns>True when a class helper of the project or of a library declares a Free, whatever class it is for, and when a used unit
/// is in no index. A record helper does not count: it cannot be for a class.</returns>
/// <remarks>A method of a helper is called without a look at the object, so such a Free also runs for nil.</remarks>
function HelperMayHaveFree(const AStore: ISymbolStore; AFileId: Int64; const ALibraries: TArray<ISymbolStore>): Boolean;

implementation

uses
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  RTL_SCOPES: array[0..6] of string = ('', 'System.', 'Winapi.', 'Vcl.', 'Data.', 'System.Win.', 'Xml.');
  { no unit of these scopes has a class helper with a Free, or a FreeAndNil or an Assigned but the RTL's (read from the installed sources) }
  ONLY_RTL: array[0..1] of string = ('FreeAndNil', 'Assigned');
  RX_ONLY_RTL = '^((system|winapi|vcl|fmx|data|xml|firedac|rest|soap)\.|(system|sysutils|classes|windows|messages|types|math|strutils)$)';

{ the full name, in lower case, of the library unit that AUnit of a uses clause stands for; '' when no library has it }
function LibraryUnit(const AUnit: string; const ALibraries: TArray<ISymbolStore>; out ALibrary: ISymbolStore): string;
begin
  ALibrary:= nil;
  for var Lib: ISymbolStore in ALibraries do
    for var Scope: string in RTL_SCOPES do
      if Lib.FindSymbolsByNameOfKinds(Scope + AUnit, [skUnit]) <> nil then
      begin
        ALibrary:= Lib;
        Exit(LowerCase(Scope + AUnit));
      end;
  Result:= '';
end;

function IsRtlName(const AStore: ISymbolStore; AFileId: Int64; const ALibraries: TArray<ISymbolStore>; const AName: string;
  const AKinds: TSymbolKindFilter): Boolean;
var
  Lib       : ISymbolStore;
  Name, Full: string      ;
  Plain     : Boolean     ;
  Rx        : TRegEx      ;
begin
  Plain:= MatchText(AName, ONLY_RTL);
  Rx:= TRegEx.Create(RX_ONLY_RTL, [roIgnoreCase]);
  if (AStore = nil) or (AFileId = 0) or (InReach(AStore, AFileId, AStore.FindSymbolsByNameOfKinds(AName, AKinds)) <> nil) then Exit(False);
  for var U: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do
  begin
    Name:= LowerCase(U.UnitName);
    if StartsText('system.', Name) or StartsText('winapi.', Name) or (Name = 'sysutils') or (Name = 'classes') then Continue;
    if Plain and Rx.IsMatch(Name) then Continue;
    if AStore.FindSymbolsByNameOfKinds(U.UnitName, [skUnit]) <> nil then Continue;
    Full:= LibraryUnit(U.UnitName, ALibraries, Lib);
    if Full = '' then Exit(False);
    if StartsText('system.', Full) or StartsText('winapi.', Full) then Continue;
    for var S: TSymbol in Lib.FindSymbolsByNameOfKinds(AName, AKinds) do
      if StartsText(Full + '.', S.QualifiedName) then Exit(False);
  end;
  Result:= True;
end;

{ Can the file AFileId (0: any) see the helper AHelper, or one that inherits from it? }
function SeesHelper(const AStore: ISymbolStore; AFileId: Int64; const AHelper: TSymbol): Boolean;
begin
  if InReach(AStore, AFileId, [AHelper]) <> nil then Exit(True);
  for var LHeir: string in AStore.FindDescendantNames(AHelper.Name) do
    if NamedInReach(AStore, AFileId, LHeir.Substring(LHeir.LastIndexOf('.') + 1)) <> nil then Exit(True);
  Result:= False;
end;

{ Does a class helper of AStore that the file AFileId can see (0: any) declare a Free? }
function StoreHasHelper(const AStore: ISymbolStore; AFileId: Int64): Boolean;
var
  Owner: TSymbol;
begin
  for var S: TSymbol in AStore.FindSymbolsByNameOfKinds('Free', [skFunction, skProcedure, skMethod]) do
  begin
    Owner:= AStore.GetSymbolById(S.ParentId);
    if Owner.IsHelper and (Owner.Kind = skClass) and SeesHelper(AStore, AFileId, Owner) then Exit(True);
  end;
  Result:= False;
end;

function HelperMayHaveFree(const AStore: ISymbolStore; AFileId: Int64; const ALibraries: TArray<ISymbolStore>): Boolean;
var
  Lib: ISymbolStore;
  Rx : TRegEx      ;
begin
  if (AStore = nil) or (AFileId = 0) or StoreHasHelper(AStore, AFileId) then Exit(True);
  for Lib in ALibraries do
    if StoreHasHelper(Lib, 0) then Exit(True);
  Rx:= TRegEx.Create(RX_ONLY_RTL, [roIgnoreCase]);
  for var U: TUnitUse in AStore.GetUnitUsesForFile(AFileId) do
    if not Rx.IsMatch(U.UnitName) and (AStore.FindSymbolsByNameOfKinds(U.UnitName, [skUnit]) = nil)
      and (LibraryUnit(U.UnitName, ALibraries, Lib) = '') then Exit(True);
  Result:= False;
end;

end.