unit DRagLint.Site.OtherSets;

{ drag-lint 2.9: links from a documentation site to other sets of documentation: the site of another project, and the help of
  RAD Studio for the units and types of the RTL and VCL.

  Never a dead link, and no network while the site is written. The names of another site come from the search-index.json in its
  folder. The names of RAD Studio come from the library index; the address asks the help for the name, so a name the help does
  not describe ends at its search page.

  Never the wrong declaration: a short name is looked up the way the compiler does it -- the unit itself, then its used units from
  the last to the first, then System. A used unit that is in no index may declare it, so the search ends there without a link. }

interface

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Core.Model, DRagLint.Core.Interfaces, DRagLint.Site.Model;

type
  /// <summary>A link set cannot be read; nothing was written.</summary>
  ESiteLinks = class(Exception);

  /// <summary>One --link.</summary>
  TSiteLinkSpec = record
    /// <summary>The name, for messages.</summary>
    Name: string;
    /// <summary>The folder with the site or with its search-index.json, full path.</summary>
    Folder: string;
    /// <summary>The address the site is published at; '' = the links lead to the folder.</summary>
    Url: string;
  end;

  /// <summary>One site another project wrote: which names it holds and where.</summary>
  TSiteLinkSet = class
  strict private
    FFolder: string;
    FBase: string;
    FIsLocal: Boolean;
    FUrls: TDictionary<string, string>;
    FFiles: TDictionary<string, Boolean>;
    procedure ReadNames(const pFile: string);
    function HasFile(const pUrl: string): Boolean;
  public
    /// <summary>Reads the list of names.</summary>
    /// <param name="pSpec">The --link.</param>
    /// <param name="pOutDir">The folder of the site that is written; local links are relative to it.</param>
    /// <exception cref="ESiteLinks">The folder holds no list of names, or it is the folder that is written.</exception>
    constructor Create(const pSpec: TSiteLinkSpec; const pOutDir: string);
    /// <summary>Frees the names.</summary>
    destructor Destroy; override;
    /// <summary>The address of a name.</summary>
    /// <param name="pQName">A qualified name; case does not matter.</param>
    /// <returns>Absolute, or relative to the root of the site that is written; '' when the set has no entry of that name.</returns>
    function UrlOf(const pQName: string): string;
    /// <summary>True when the list of names holds it, with or without its page.</summary>
    /// <param name="pQName">A qualified name; case does not matter.</param>
    function Holds(const pQName: string): Boolean;
  end;

  /// <summary>All sets one site links to.</summary>
  TSiteOtherSets = class  // dl:ok high-response@44bb -- REVIEWED 2026-12-25: one lookup over three sources: the site itself, the other sites, the library
  strict private
    FModel: TSiteModel;
    FOwn: ISymbolStore;
    FLibraries: TArray<ISymbolStore>;
    FRtlHelp: Boolean;
    FSets: TObjectList<TSiteLinkSet>;
    FUnitOfLibrary: TDictionary<string, TSymbol>;
    FStoreOfUnit: TDictionary<string, ISymbolStore>;
    FUnknown: TDictionary<string, Boolean>;
    FMissed: TDictionary<string, Boolean>;
    FOwnNames: TDictionary<string, Boolean>;
    function GetMissed: Integer;
    function SetHolds(const pQName: string): Boolean;
    function SetUrl(const pQName: string): string;
    function OwnHas(const pQName: string): Boolean;
    function FindLibraryUnit(const pUnitName: string; out pUnit: TSymbol): Boolean;
    function LibraryHas(const pUnit: TSymbol; const pName: string; pIsGeneric: Boolean): Boolean;
    function HelpUrl(const pUnit: TSymbol; const pRest: string): string;
    function UsedUnits(pPage: TSitePage): TArray<string>;
    function ScopedUrl(const pName: string; pIsGeneric: Boolean; pPage: TSitePage): string;
    function QualifiedUrl(const pName: string; pIsGeneric: Boolean; out pIsKnown: Boolean): string;
    function NameUrl(const pName: string; pIsGeneric: Boolean; pPage: TSitePage): string;
  public
    /// <summary>Reads the names of every set.</summary>
    /// <param name="pLinks">The sites of other projects; the first that holds a name wins.</param>
    /// <param name="pLibraryDbs">The library indexes, for the units that are in no site and for pRtlHelp.</param>
    /// <param name="pRtlHelp">True links the units and types of RAD Studio to its help.</param>
    /// <param name="pOutDir">The folder of the site that is written.</param>
    /// <exception cref="ESiteLinks">A set cannot be read.</exception>
    constructor Create(const pLinks: TArray<TSiteLinkSpec>; const pLibraryDbs: TArray<string>; pRtlHelp: Boolean; const pOutDir: string);
    /// <summary>Frees the sets.</summary>
    destructor Destroy; override;
    /// <summary>Names the site that is written.</summary>
    /// <param name="pModel">Its pages, loaded; not owned.</param>
    /// <param name="pDb">Its project index.</param>
    procedure Attach(pModel: TSiteModel; const pDb: string);
    /// <summary>The address of a used unit that has no page.</summary>
    /// <param name="pUnitName">The name as it stands in the uses clause.</param>
    /// <returns>'' = no link.</returns>
    function UnitUrl(const pUnitName: string): string;
    /// <summary>The address of a base class or interface that has no page.</summary>
    /// <param name="pBase">The base.</param>
    /// <param name="pPage">The page of the type that names it.</param>
    /// <returns>'' = no link.</returns>
    function BaseUrl(const pBase: TSiteAncestor; pPage: TSitePage): string;
    /// <summary>The address of a cref that the site itself does not resolve.</summary>
    /// <param name="pCref">The cref as written.</param>
    /// <param name="pPage">The page it stands on.</param>
    /// <param name="pIsInherited">True = the text comes from another unit: only a full name is certain.</param>
    /// <returns>'' = no link.</returns>
    function CrefUrl(const pCref: string; pPage: TSitePage; pIsInherited: Boolean): string;
    /// <summary>The names left without a link because a unit in their scope is in no index.</summary>
    property Missed: Integer read GetMissed;
    /// <summary>Those units, sorted.</summary>
    function UnknownUnits: TArray<string>;
  end;

/// <summary>Reads the value of --link: name=folder or name=folder=https://address.</summary>
/// <param name="pText">The value.</param>
/// <param name="pSpec">The parts; the folder as a full path.</param>
/// <param name="pError">What is wrong with it.</param>
/// <returns>False when it is not of that form.</returns>
function ParseLinkSpec(const pText: string; out pSpec: TSiteLinkSpec; out pError: string): Boolean;

implementation

uses
  System.JSON, System.IOUtils, System.Classes, System.RegularExpressions, System.Generics.Defaults, DRagLint.Doc.Cref, DRagLint.Storage.SQLite;

const
  NAMES_FILE = 'search-index.json';
  HELP_BASE = 'https://docwiki.embarcadero.com/Libraries/en/Special:Search/';
  SYSTEM_UNIT = 'System';
  { where RAD Studio keeps the source of its units; a vendor may use the prefix Vcl. too }
  RE_STUDIO_SOURCE = '(?i)\\Studio\\\d+\.\d+\\source\\';
  RE_LINK = '^([^=]+)=(.+?)(?:=(https?://\S.*))?$';
  RE_WEB = '(?i)^https?://';
  G_NAME = 1;
  G_FOLDER = 2;
  G_URL = 3;
  HELP_PREFIXES: TArray<string> = ['System.', 'Vcl.', 'FMX.', 'Winapi.', 'Data.', 'Datasnap.', 'FireDAC.', 'Web.', 'Soap.', 'Xml.', 'REST.', 'Bde.'];
  { what a project of the VCL writes without a prefix (DCC_Namespace) }
  UNIT_SCOPES: TArray<string> = ['System.', 'Winapi.', 'System.Win.', 'Vcl.', 'Data.', 'Datasnap.', 'Web.', 'Soap.', 'Xml.', 'Bde.'];
  UNIT_LEVEL_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias, skFunction, skProcedure, skConstDecl, skVarDecl];
  LINK_FORM = '--link needs <name>=<folder> or <name>=<folder>=<https://address>, not ';

{ every character a path may hold and an address may not }
function EncodedPath(const pPath: string): string;
begin
  var Text:= TStringBuilder.Create;
  try
    for var B in TEncoding.UTF8.GetBytes(pPath) do
      if CharInSet(Char(B), ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~', '/', ':']) then
        Text.Append(Char(B))
      else
        Text.Append('%').Append(IntToHex(B, 2));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function ParseLinkSpec(const pText: string; out pSpec: TSiteLinkSpec; out pError: string): Boolean;
begin
  pSpec:= Default(TSiteLinkSpec);
  pError:= LINK_FORM + pText;
  var M:= TRegEx.Match(pText.Trim, RE_LINK);
  if not M.Success then
    Exit(False);
  pSpec.Name:= M.Groups[G_NAME].Value.Trim;
  var Folder:= M.Groups[G_FOLDER].Value.Trim;
  if TRegEx.IsMatch(Folder, RE_WEB) then
  begin
    pError:= '--link ' + pSpec.Name + ': the names are read from a folder, no network is used: give --link ' + pSpec.Name +
      '=<folder with the ' + NAMES_FILE + ' of that site>=' + Folder;
    Exit(False);
  end;
  if (pSpec.Name = '') or (Folder = '') then
    Exit(False);
  pSpec.Folder:= ExcludeTrailingPathDelimiter(ExpandFileName(Folder));
  pSpec.Url:= if M.Groups.Count > G_URL then M.Groups[G_URL].Value.Trim else '';
  pError:= '';
  Result:= True;
end;

{ TSiteLinkSet }

constructor TSiteLinkSet.Create(const pSpec: TSiteLinkSpec; const pOutDir: string);
begin
  inherited Create;
  FUrls:= TDictionary<string, string>.Create;
  FFiles:= TDictionary<string, Boolean>.Create;
  FFolder:= pSpec.Folder;
  FIsLocal:= pSpec.Url = '';
  if SameText(FFolder, pOutDir) then
    raise ESiteLinks.CreateFmt('--link %s: %s is the folder of this site', [pSpec.Name, FFolder]);
  var Names:= TPath.Combine(FFolder, NAMES_FILE);
  if not TFile.Exists(Names) then
    raise ESiteLinks.CreateFmt('--link %s: %s holds no %s; write that site first', [pSpec.Name, FFolder, NAMES_FILE]);
  if FIsLocal then
  begin
    { on another drive there is no relative path }
    var Relative:= ExtractRelativePath(IncludeTrailingPathDelimiter(pOutDir), IncludeTrailingPathDelimiter(FFolder)).Replace(PathDelim, '/');
    FBase:= if Relative.StartsWith('//') then 'file:' + EncodedPath(Relative)
      else if Relative.Contains(':') then 'file:///' + EncodedPath(Relative)
      else EncodedPath(Relative);
  end
  else
    FBase:= pSpec.Url.TrimRight(['/']).Replace(' ', '%20') + '/';
  try
    ReadNames(Names);
  except
    on E: ESiteLinks do
      raise;
    on E: Exception do
      Exception.RaiseOuterException(ESiteLinks.CreateFmt('--link %s: %s cannot be read: %s', [pSpec.Name, Names, E.Message]));
  end;
end;

destructor TSiteLinkSet.Destroy;
begin
  FFiles.Free;
  FUrls.Free;
  inherited Destroy;
end;

{ the entries of units and types; the title of a guide is no name }
procedure TSiteLinkSet.ReadNames(const pFile: string);
begin
  var Root:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile, TEncoding.UTF8));
  try
    if Root is not TJSONArray then
      raise ESiteLinks.CreateFmt('%s is no list of names', [pFile]);
    for var E in TJSONArray(Root) do
    begin
      var Name, Url: string;
      if not E.TryGetValue<string>('q', Name) or not E.TryGetValue<string>('u', Url) then
        Continue;
      if Url.StartsWith(SITE_UNITS_DIR + '/') or Url.StartsWith(SITE_TYPES_DIR + '/') then
        FUrls.TryAdd(LowerCase(Name), Url);
    end;
  finally
    Root.Free;
  end;
end;

{ a published site is not looked at }
function TSiteLinkSet.HasFile(const pUrl: string): Boolean;
begin
  if not FIsLocal then
    Exit(True);
  var Path:= pUrl.Split(['#'])[0];
  if not FFiles.TryGetValue(Path, Result) then
  begin
    Result:= TFile.Exists(TPath.Combine(FFolder, Path.Replace('/', PathDelim)));
    FFiles.Add(Path, Result);
  end;
end;

function TSiteLinkSet.Holds(const pQName: string): Boolean;
begin
  Result:= FUrls.ContainsKey(LowerCase(pQName));
end;

function TSiteLinkSet.UrlOf(const pQName: string): string;
begin
  if not FUrls.TryGetValue(LowerCase(pQName), Result) or not HasFile(Result) then
    Exit('');
  Result:= FBase + Result;
end;

{ TSiteOtherSets }

constructor TSiteOtherSets.Create(const pLinks: TArray<TSiteLinkSpec>; const pLibraryDbs: TArray<string>; pRtlHelp: Boolean; const pOutDir: string);
begin
  inherited Create;
  FSets:= TObjectList<TSiteLinkSet>.Create(True);
  FUnitOfLibrary:= TDictionary<string, TSymbol>.Create;
  FStoreOfUnit:= TDictionary<string, ISymbolStore>.Create;
  FUnknown:= TDictionary<string, Boolean>.Create;
  FMissed:= TDictionary<string, Boolean>.Create;
  FOwnNames:= TDictionary<string, Boolean>.Create;
  FRtlHelp:= pRtlHelp;
  for var L in pLinks do
    FSets.Add(TSiteLinkSet.Create(L, pOutDir));
  for var Db in pLibraryDbs do
    FLibraries:= FLibraries + [ISymbolStore(TSQLiteSymbolStore.CreateReadable(Db, True))];
end;

destructor TSiteOtherSets.Destroy;
begin
  FOwnNames.Free;
  FMissed.Free;
  FUnknown.Free;
  FStoreOfUnit.Free;
  FUnitOfLibrary.Free;
  FSets.Free;
  inherited Destroy;
end;

procedure TSiteOtherSets.Attach(pModel: TSiteModel; const pDb: string);
begin
  FModel:= pModel;
  FOwn:= TSQLiteSymbolStore.CreateReadable(pDb, True);
end;

function TSiteOtherSets.UnknownUnits: TArray<string>;
begin
  Result:= FUnknown.Keys.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

function TSiteOtherSets.GetMissed: Integer;
begin
  Result:= FMissed.Count;
end;

{ the first set that holds the name answers, also when its page is gone }
function TSiteOtherSets.SetUrl(const pQName: string): string;
begin
  for var S in FSets do
    if S.Holds(pQName) then
      Exit(S.UrlOf(pQName));
  Result:= '';
end;

function TSiteOtherSets.SetHolds(const pQName: string): Boolean;
begin
  Result:= False;
  for var S in FSets do
    Result:= Result or S.Holds(pQName);
end;

function TSiteOtherSets.OwnHas(const pQName: string): Boolean;
begin
  var Key:= LowerCase(pQName);
  if FOwnNames.TryGetValue(Key, Result) then
    Exit;
  Result:= Length(FOwn.FindSymbolsByQualifiedName(pQName)) > 0;
  FOwnNames.Add(Key, Result);
end;

function IsUnit(const pSymbol: TSymbol): Boolean;
begin
  Result:= pSymbol.Kind = skUnit;
end;

{ Classes is System.Classes when no unit of the plain name is there }
function TSiteOtherSets.FindLibraryUnit(const pUnitName: string; out pUnit: TSymbol): Boolean;
begin
  var Key:= LowerCase(pUnitName);
  if FUnitOfLibrary.TryGetValue(Key, pUnit) then
    Exit(pUnit.Id > 0);
  pUnit:= Default(TSymbol);
  Result:= False;
  for var Scope in TArray<string>.Create('') + UNIT_SCOPES do
    for var Store in FLibraries do
      if not Result then
        for var S in Store.FindSymbolsByQualifiedName(Scope + pUnitName) do
          if IsUnit(S) and not Result then
          begin
            pUnit:= S;
            FStoreOfUnit.AddOrSetValue(LowerCase(S.QualifiedName), Store);
            Result:= True;
          end;
  FUnitOfLibrary.Add(Key, pUnit);
end;

{ pName declared in the interface section of the unit; a dotted name also asks for the member }
function TSiteOtherSets.LibraryHas(const pUnit: TSymbol; const pName: string; pIsGeneric: Boolean): Boolean;
begin
  Result:= False;
  var Store:= FStoreOfUnit[LowerCase(pUnit.QualifiedName)];  // dl:ok dictionary-get-without-check@c2df -- REVIEWED 2026-12-25: FindLibraryUnit gave pUnit and adds its store at the same time
  for var S in Store.FindSymbolsByQualifiedName(pUnit.QualifiedName + '.' + pName.Split(['.'])[0]) do
    if (S.FileId = pUnit.FileId) and (S.Kind in UNIT_LEVEL_KINDS) and not SameText(S.Section, 'implementation') and ((S.GenericParams <> '') = pIsGeneric) then
      Result:= True;
  if Result and pName.Contains('.') then
    Result:= Length(Store.FindSymbolsByQualifiedName(pUnit.QualifiedName + '.' + pName)) > 0;
end;

{ only a unit that RAD Studio brought; its help has no page for others }
function TSiteOtherSets.HelpUrl(const pUnit: TSymbol; const pRest: string): string;
begin
  if not FRtlHelp or not TRegEx.IsMatch(FStoreOfUnit[LowerCase(pUnit.QualifiedName)].GetFilePath(pUnit.FileId), RE_STUDIO_SOURCE) then  // dl:ok dictionary-get-without-check@794e -- REVIEWED 2026-12-25: FindLibraryUnit gave pUnit and adds its store at the same time
    Exit('');
  var IsHelp:= SameText(pUnit.QualifiedName, SYSTEM_UNIT);
  for var P in HELP_PREFIXES do
    IsHelp:= IsHelp or pUnit.QualifiedName.StartsWith(P, True);
  Result:= if IsHelp then HELP_BASE + EncodedPath(pUnit.QualifiedName + (if pRest <> '' then '.' + pRest else '')) else '';
end;

function TSiteOtherSets.UnitUrl(const pUnitName: string): string;
begin
  { a unit of the project whose page was left out }
  if OwnHas(pUnitName) then
    Exit('');
  if SetHolds(pUnitName) then
    Exit(SetUrl(pUnitName));
  Result:= '';
  var U: TSymbol;
  if FindLibraryUnit(pUnitName, U) then
    Result:= HelpUrl(U, '');
end;

{ the used units of the unit of pPage in the order the compiler asks them: the last one first }
function TSiteOtherSets.UsedUnits(pPage: TSitePage): TArray<string>;
begin
  Result:= [];
  var Owner:= if pPage.PageKind = spkUnit then pPage else FModel.Find(pPage.UnitQName);
  if not Assigned(Owner) then
    Exit;
  var IsInterface:= (pPage.PageKind = spkUnit) or SameText(pPage.Section, 'interface');
  for var I:= High(Owner.UsesList) downto 0 do
    if not IsInterface or SameText(Owner.UsesList[I].Section, 'interface') then
      Result:= Result + [Owner.UsesList[I].UnitName];
end;

{ a short name, searched as the compiler does }
function TSiteOtherSets.ScopedUrl(const pName: string; pIsGeneric: Boolean; pPage: TSitePage): string;
begin
  Result:= '';
  var First:= pName.Split(['.'])[0];
  if (pPage.UnitQName <> '') and OwnHas(pPage.UnitQName + '.' + First) then
    Exit;
  for var UnitName in UsedUnits(pPage) + [SYSTEM_UNIT] do
  begin
    if OwnHas(UnitName) then
    begin
      if OwnHas(UnitName + '.' + First) then
        Exit;
      Continue;
    end;
    if SetHolds(UnitName) then
    begin
      if SetHolds(UnitName + '.' + First) then
        Exit(SetUrl(UnitName + '.' + pName));
      Continue;
    end;
    var U: TSymbol;
    if FindLibraryUnit(UnitName, U) then
    begin
      if LibraryHas(U, First, pIsGeneric) then
        Exit(if LibraryHas(U, pName, pIsGeneric) then HelpUrl(U, pName) else '');
      Continue;
    end;
    if not SameText(UnitName, SYSTEM_UNIT) then
    begin
      FUnknown.AddOrSetValue(UnitName, True);
      FMissed.AddOrSetValue(LowerCase(pPage.QName + '|' + pName), True);
    end;
    Exit;
  end;
end;

{ a name with its unit in front; the longest unit name wins }
function TSiteOtherSets.QualifiedUrl(const pName: string; pIsGeneric: Boolean; out pIsKnown: Boolean): string;
begin
  pIsKnown:= True;
  if SetHolds(pName) then
    Exit(SetUrl(pName));
  Result:= '';
  var Cut:= pName.LastIndexOf('.');
  while Cut > 0 do
  begin
    var UnitName:= pName.Substring(0, Cut);
    if OwnHas(UnitName) or SetHolds(UnitName) then
      Exit;
    var U: TSymbol;
    var Rest:= pName.Substring(Cut + 1);
    if FindLibraryUnit(UnitName, U) then
      Exit(if LibraryHas(U, Rest, pIsGeneric) then HelpUrl(U, Rest) else '');
    Cut:= UnitName.LastIndexOf('.');
  end;
  pIsKnown:= False;
end;

function TSiteOtherSets.NameUrl(const pName: string; pIsGeneric: Boolean; pPage: TSitePage): string;
begin
  Result:= '';
  var IsKnown:= False;
  if pName.Contains('.') then
    Result:= QualifiedUrl(pName, pIsGeneric, IsKnown);
  if not IsKnown and Assigned(pPage) then
    Result:= ScopedUrl(pName, pIsGeneric, pPage);
end;

function TSiteOtherSets.BaseUrl(const pBase: TSiteAncestor; pPage: TSitePage): string;
begin
  { it has a page, or had one before the site was cut }
  Result:= if pBase.IsOwn then '' else NameUrl(pBase.Name, pBase.IsGeneric, pPage);
end;

function TSiteOtherSets.CrefUrl(const pCref: string; pPage: TSitePage; pIsInherited: Boolean): string;
begin
  var UnitName, Name: string;
  if (ParseCref(pCref, UnitName, Name) <> crName) or (Name = '') then
    Exit('');
  { a member of the page itself, such as a private one }
  if OwnHas(pPage.QName + '.' + Name) then
    Exit('');
  if UnitName <> '' then
    Name:= UnitName + '.' + Name;
  Result:= NameUrl(Name, TRegEx.IsMatch(pCref, '[<{`]|&lt;'), if pIsInherited then nil else pPage);
end;

end.