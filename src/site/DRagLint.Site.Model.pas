unit DRagLint.Site.Model;

{ drag-lint 1.60 -- lane SITE (G-77 S3): what the API reference site shows, read from ONE project index.

  A page is a unit (kind unit / program / library / package) or a class / interface; one page per qualified name
  (case-insensitive -- a forward declaration and its full declaration share a name, the one with more members is
  shown). Pages are ordered by unit name, each unit followed by its own types by name; types whose file holds no
  unit come last. Every query orders by text keys (names, paths, lines), never by row ids, so an unchanged index
  gives the same model and the site the same bytes. Read-only. }

interface

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Site.Html;

const
  /// <summary>The page folder of unit pages, relative to the site root.</summary>
  SITE_UNITS_DIR = 'units';
  /// <summary>The page folder of class / interface pages, relative to the site root.</summary>
  SITE_TYPES_DIR = 'types';

type
  /// <summary>What a page documents.</summary>
  TSitePageKind = (spkUnit, spkType);

  /// <summary>One declaration listed on a page (a unit's interface declaration or a type's member).</summary>
  TSiteMember = record
    /// <summary>The declared name.</summary>
    Name: string;
    /// <summary>The qualified name.</summary>
    QName: string;
    /// <summary>The index kind (method, property, function, class, ...).</summary>
    Kind: string;
    /// <summary>The stored signature (parameters and result type, or a field's type).</summary>
    Signature: string;
    /// <summary>The visibility as stored (public, protected, published, ...); '' when none.</summary>
    Visibility: string;
    /// <summary>The declaration line.</summary>
    Line: Integer;
    /// <summary>True for a class method / class property.</summary>
    IsClassMethod: Boolean;
    /// <summary>The HTML id of the member's block on its page (m-Name, m-Name-2 for an overload).</summary>
    Anchor: string;
    /// <summary>The member's doc comment.</summary>
    Doc: TSiteDoc;
  end;

  /// <summary>One uses-clause entry of a unit.</summary>
  TSiteUse = record
    /// <summary>The unit name as written.</summary>
    UnitName: string;
    /// <summary>interface or implementation.</summary>
    Section: string;
    /// <summary>The uses-clause line.</summary>
    Line: Integer;
    /// <summary>The qualified name of the project unit it resolves to; '' outside the project.</summary>
    TargetQName: string;
  end;

  /// <summary>One direct ancestor (parent class or implemented interface) of a type.</summary>
  TSiteAncestor = record
    /// <summary>The name as written in the heritage.</summary>
    Name: string;
    /// <summary>class or interface (as the index records it); '' when unknown.</summary>
    Kind: string;
    /// <summary>The qualified name of the project type it resolves to; '' outside the project.</summary>
    QName: string;
  end;

  /// <summary>One page of the site.</summary>
  /// <remarks>Owned by TSiteModel.Pages.</remarks>
  TSitePage = class
  strict private
    FPageKind: TSitePageKind;
    FQName: string;
    FName: string;
    FKind: string;
    FFileName: string;
    FLine: Integer;
    FSection: string;
    FHeritage: string;
    FUnitQName: string;
    FUrl: string;
    FDoc: TSiteDoc;
    FMembers: TArray<TSiteMember>;
    FPrivateCount: Integer;
    FUsesList: TArray<TSiteUse>;
    FUsedBy: TArray<string>;
    FAncestors: TArray<TSiteAncestor>;
    FDescendants: TArray<string>;
    FTypes: TArray<string>;
  public
    /// <summary>Unit page or type page.</summary>
    property PageKind: TSitePageKind read FPageKind write FPageKind;
    /// <summary>The qualified name.</summary>
    property QName: string read FQName write FQName;
    /// <summary>The declared name.</summary>
    property Name: string read FName write FName;
    /// <summary>The index kind (unit, program, class, interface, ...).</summary>
    property Kind: string read FKind write FKind;
    /// <summary>The declaring file, full path as indexed.</summary>
    property FileName: string read FFileName write FFileName;
    /// <summary>The declaration line.</summary>
    property Line: Integer read FLine write FLine;
    /// <summary>interface or implementation (types); '' for a unit.</summary>
    property Section: string read FSection write FSection;
    /// <summary>The heritage text as indexed (types); '' when none.</summary>
    property Heritage: string read FHeritage write FHeritage;
    /// <summary>The qualified name of the unit the page belongs to (a unit page: itself).</summary>
    property UnitQName: string read FUnitQName write FUnitQName;
    /// <summary>The page file, relative to the site root, with '/' (units/X.html, types/Y.html).</summary>
    property Url: string read FUrl write FUrl;
    /// <summary>The symbol's doc comment.</summary>
    property Doc: TSiteDoc read FDoc write FDoc;
    /// <summary>The listed declarations, in declaration order.</summary>
    property Members: TArray<TSiteMember> read FMembers write FMembers;
    /// <summary>Members not listed because they are private / strict private (types only).</summary>
    property PrivateCount: Integer read FPrivateCount write FPrivateCount;
    /// <summary>The uses clause (units only), interface section first.</summary>
    property UsesList: TArray<TSiteUse> read FUsesList write FUsesList;
    /// <summary>The qualified names of the project units that use this one (units only), sorted.</summary>
    property UsedBy: TArray<string> read FUsedBy write FUsedBy;
    /// <summary>The direct ancestors (types only), in heritage order.</summary>
    property Ancestors: TArray<TSiteAncestor> read FAncestors write FAncestors;
    /// <summary>The qualified names of the project types that name this one as a direct ancestor, sorted.</summary>
    property Descendants: TArray<string> read FDescendants write FDescendants;
    /// <summary>The qualified names of the unit's own type pages (units only), sorted.</summary>
    property Types: TArray<string> read FTypes write FTypes;
  end;

  /// <summary>The site model: every page and the link map the renderer resolves crefs with.</summary>
  /// <remarks>Not thread-safe while loading; read-only use (Resolve, Find) is safe from many threads once Load
  /// returned.</remarks>
  TSiteModel = class
  private
    FPages: TObjectList<TSitePage>;
    FByQName: TDictionary<string, TSitePage>;
    FUrls: TDictionary<string, string>;
    FShort: TDictionary<string, string>;
    FTotalPages: Integer;
    procedure AddUrl(const pQName, pUrl: string);
    procedure AddPage(pPage: TSitePage);
    procedure BuildLinks;
  public
    /// <summary>Constructor: creates an empty model.</summary>
    constructor Create;
    /// <summary>Frees the pages.</summary>
    destructor Destroy; override;
    /// <summary>Reads the model from a project index.</summary>
    /// <param name="pDb">The index (opened read-only).</param>
    /// <param name="pMaxPages">At most this many pages, in page order; 0 = every page.</param>
    /// <exception cref="Exception">The index cannot be opened or read (the store's own exception).</exception>  // dl:ok doc-drift@7f20 -- REVIEWED 2026-11-30 REVFIX: the exception is the index store's, raised below Load when it opens the database; the body names none by design
    /// <remarks>Links to a page cut by pMaxPages are not made: the model only knows the pages it keeps.</remarks>
    procedure Load(const pDb: string; pMaxPages: Integer);
    /// <summary>The site-root-relative URL documenting a cref, as written on a page of unit pUnitQName.</summary>
    /// <param name="pCref">The cref.</param>
    /// <param name="pUnitQName">The unit of the page the cref is written on (for an unqualified cref).</param>
    /// <returns>The page or member URL; '' when no kept page documents it.</returns>
    /// <remarks>Tried in order: the cref as a qualified name, pUnitQName + '.' + the cref, then the cref as a short
    /// type / unit name that exactly one page carries.</remarks>
    function Resolve(const pCref, pUnitQName: string): string;
    /// <summary>The kept page of a qualified name.</summary>
    /// <param name="pQName">The qualified name (any case).</param>
    /// <returns>The page; nil when none is kept.</returns>
    function Find(const pQName: string): TSitePage;
    /// <summary>The kept pages, in page order.</summary>
    property Pages: TObjectList<TSitePage> read FPages;
    /// <summary>The page count before pMaxPages cut it.</summary>
    property TotalPages: Integer read FTotalPages;
  end;

implementation

uses
  System.JSON, System.StrUtils, System.Generics.Defaults, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite;

const
  UNIT_KINDS = '''unit'',''program'',''library'',''package''';
  TYPE_KINDS = '''class'',''interface''';
  { what a type page lists; params, locals and enum values are parts of these }
  MEMBER_KINDS = '''method'',''constructor'',''destructor'',''property'',''field'',''const'',''var'',''class_var'',' +
    '''class'',''interface'',''record'',''enum'',''type'',''function'',''procedure'',''event''';
  { what a unit page lists from its interface section }
  UNIT_DECL_KINDS = '''function'',''procedure'',''class'',''interface'',''record'',''enum'',''type'',''const'',' +
    '''var'',''resourcestring'',''threadvar''';
  SQL_UNITS =
    'SELECT s.id, s.file_id, s.kind, s.name, s.qualified_name, s.start_line, f.path, '''' AS section, '''' AS heritage, ' +
    's.qualified_name AS unit_q FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (' + UNIT_KINDS + ') ' +
    'ORDER BY lower(s.qualified_name), f.path, s.start_line';
  SQL_TYPES =
    'SELECT s.id, s.file_id, s.kind, s.name, s.qualified_name, s.start_line, f.path, s.section, s.heritage, ' +
    '(SELECT COUNT(*) FROM symbols c WHERE c.parent_id = s.id) AS kids, ' +
    '(SELECT u.qualified_name FROM symbols u WHERE u.file_id = s.file_id AND u.kind IN (' + UNIT_KINDS + ') ' +
    'ORDER BY u.start_line LIMIT 1) AS unit_q ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (' + TYPE_KINDS + ') ' +
    'ORDER BY lower(s.qualified_name), kids DESC, f.path, s.start_line';
  SQL_DOCS =
    'SELECT symbol_id, summary, remarks, returns_text, params_json, exceptions_json, seealso_json, example_text, ' +
    'since_text, deprecated FROM symbol_docs ORDER BY symbol_id, start_line';
  SQL_TYPE_MEMBERS =
    'SELECT c.parent_id, c.id, c.kind, c.name, c.qualified_name, c.signature, c.modifiers, c.start_line, ' +
    'c.is_class_method FROM symbols c WHERE c.parent_id IN (SELECT id FROM symbols WHERE kind IN (' + TYPE_KINDS +
    ')) AND c.kind IN (' + MEMBER_KINDS + ') ORDER BY c.parent_id, c.start_line, c.start_col, c.name';
  SQL_UNIT_DECLS =
    'SELECT c.parent_id, c.id, c.kind, c.name, c.qualified_name, c.signature, c.modifiers, c.start_line, ' +
    'c.is_class_method FROM symbols c WHERE c.parent_id IN (SELECT id FROM symbols WHERE kind IN (' + UNIT_KINDS +
    ')) AND c.section = ''interface'' AND c.kind IN (' + UNIT_DECL_KINDS + ') ' +
    'ORDER BY c.parent_id, c.start_line, c.start_col, c.name';
  SQL_USES =
    'SELECT u.file_id, u.unit_name, u.section, u.start_line, u.target_file_id FROM unit_uses u ' +
    'ORDER BY u.file_id, CASE WHEN u.section = ''interface'' THEN 0 ELSE 1 END, u.start_line, u.start_col, ' +
    'u.unit_name';
  SQL_ANCESTORS =
    'SELECT symbol_id, ordinal, ancestor_name, ancestor_kind, ancestor_symbol_id FROM type_ancestors ' +
    'ORDER BY symbol_id, ordinal';
  PRIVATE_WORD = 'private';
  ANCHOR_PREFIX = 'm-';

type
  { the doc of a symbol id; the first row wins }
  TDocMap = TDictionary<Int64, TSiteDoc>;

function TextOf(pF: TField): string;
begin
  Result:= if pF.IsNull then '' else pF.AsWideString;
end;

function FlagOf(pF: TField): Boolean;
begin
  Result:= (not pF.IsNull) and (pF.AsInteger <> 0);
end;

function ParseItems(const pJson, pNameKey: string): TArray<TSiteDocItem>;
begin
  Result:= [];
  if pJson.Trim = '' then
    Exit;
  var V:= TJSONObject.ParseJSONValue(pJson);
  try
    if V is not TJSONArray then
      Exit;
    for var E in TJSONArray(V) do
      if E is TJSONObject then
      begin
        var Item: TSiteDocItem;
        Item.Name:= TJSONObject(E).GetValue<string>(pNameKey, '');
        Item.Desc:= TJSONObject(E).GetValue<string>('desc', '');
        Result:= Result + [Item];
      end;
  finally
    V.Free;
  end;
end;

function ParseStrings(const pJson: string): TArray<string>;
begin
  Result:= [];
  if pJson.Trim = '' then
    Exit;
  var V:= TJSONObject.ParseJSONValue(pJson);
  try
    if V is TJSONArray then
      for var E in TJSONArray(V) do
        if E is TJSONString then
          Result:= Result + [TJSONString(E).Value];
  finally
    V.Free;
  end;
end;

procedure LoadDocs(pQ: TFDQuery; pDocs: TDocMap);
begin
  pQ.SQL.Text:= SQL_DOCS;
  pQ.Open;
  try
    var FId:= pQ.FieldByName('symbol_id');
    var FSummary:= pQ.FieldByName('summary');
    var FRemarks:= pQ.FieldByName('remarks');
    var FReturns:= pQ.FieldByName('returns_text');
    var FExample:= pQ.FieldByName('example_text');
    var FSince:= pQ.FieldByName('since_text');
    var FDeprecated:= pQ.FieldByName('deprecated');
    var FParams:= pQ.FieldByName('params_json');
    var FExceptions:= pQ.FieldByName('exceptions_json');
    var FSeeAlso:= pQ.FieldByName('seealso_json');
    while not pQ.Eof do
    begin
      var Id:= FId.AsLargeInt;
      if not pDocs.ContainsKey(Id) then
      begin
        var D:= Default(TSiteDoc);
        D.Summary:= TextOf(FSummary).Trim;
        D.Remarks:= TextOf(FRemarks).Trim;
        D.Returns:= TextOf(FReturns).Trim;
        D.Example:= TextOf(FExample).Trim;
        D.Since:= TextOf(FSince).Trim;
        D.Deprecated:= FlagOf(FDeprecated);
        D.Params:= ParseItems(TextOf(FParams), 'name');
        D.Exceptions:= ParseItems(TextOf(FExceptions), 'type');
        D.SeeAlso:= ParseStrings(TextOf(FSeeAlso));
        pDocs.Add(Id, D);
      end;
      pQ.Next;
    end;
  finally
    pQ.Close;
  end;
end;

{ TSiteModel }

constructor TSiteModel.Create;
begin
  inherited Create;
  FPages:= TObjectList<TSitePage>.Create(True);
  FByQName:= TDictionary<string, TSitePage>.Create;
  FUrls:= TDictionary<string, string>.Create;
  FShort:= TDictionary<string, string>.Create;
end;

destructor TSiteModel.Destroy;
begin
  FShort.Free;
  FUrls.Free;
  FByQName.Free;
  FPages.Free;
  inherited Destroy;
end;

procedure TSiteModel.AddUrl(const pQName, pUrl: string);
begin
  var Key:= LowerCase(pQName);
  if not FUrls.ContainsKey(Key) then
    FUrls.Add(Key, pUrl);
end;

procedure TSiteModel.AddPage(pPage: TSitePage);
begin
  FPages.Add(pPage);
  FByQName.AddOrSetValue(LowerCase(pPage.QName), pPage);
end;

{ the cref map: every kept page by its qualified name, then every listed member by its own (a page wins over a
  member of the same name), then each page's short name when exactly one page carries it }
procedure TSiteModel.BuildLinks;
begin
  for var P in FPages do
    AddUrl(P.QName, P.Url);
  for var P in FPages do
    for var M in P.Members do
      AddUrl(M.QName, P.Url + '#' + M.Anchor);
  for var P in FPages do
  begin
    var Key:= LowerCase(P.Name);
    if FShort.ContainsKey(Key) then
      FShort[Key]:= ''  { ambiguous: no short link }
    else
      FShort.Add(Key, P.Url);
  end;
end;

function TSiteModel.Find(const pQName: string): TSitePage;
begin
  if not FByQName.TryGetValue(LowerCase(pQName), Result) then
    Result:= nil;
end;

function TSiteModel.Resolve(const pCref, pUnitQName: string): string;
begin
  var Key:= LowerCase(pCref.Trim);
  if Key = '' then
    Exit('');
  if FUrls.TryGetValue(Key, Result) then
    Exit;
  if (pUnitQName <> '') and FUrls.TryGetValue(LowerCase(pUnitQName) + '.' + Key, Result) then
    Exit;
  if not FShort.TryGetValue(Key, Result) then
    Result:= '';
end;

type
  { page -> the qualified names that point at it (users of a unit, children of a type) }
  TBackRefs = TObjectDictionary<TSitePage, TList<string>>;

procedure AddUnique(pMap: TBackRefs; pKey: TSitePage; const pValue: string);
begin
  var L: TList<string>;
  if not pMap.TryGetValue(pKey, L) then
  begin
    L:= TList<string>.Create;
    pMap.Add(pKey, L);
  end;
  if not L.Contains(pValue) then
    L.Add(pValue);
end;

function Sorted(pList: TList<string>): TArray<string>;
begin
  Result:= pList.ToArray;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

type
  { one raw page row before the cut, with its file }
  TPageRow = record
    Page: TSitePage;
    FileId: Int64;
  end;

  { the loader: one pass per table, everything joined in memory by id, emitted in text order }
  TSiteLoader = class
  strict private
    FModel: TSiteModel;
    FQ: TFDQuery;
    FDocs: TDocMap;
    FUnits: TList<TPageRow>;
    FTypes: TList<TPageRow>;
    FPageOfId: TDictionary<Int64, TSitePage>;
    FOwnDecl: TDictionary<Int64, TSitePage>;
    FUnitOfFile: TDictionary<Int64, TSitePage>;
    FKept: TDictionary<TSitePage, Boolean>;
    procedure ReadPages(const pSql: string; pKind: TSitePageKind; pList: TList<TPageRow>);
    procedure Order(pMaxPages: Integer);
    procedure AssignUrls;
    procedure ReadMembers(const pSql: string; pUnitDecls: Boolean);
    procedure ReadUses;
    procedure ReadAncestors;
    function DocOf(pId: Int64): TSiteDoc;
    function KeptQName(pPage: TSitePage): string;
  public
    constructor Create(pModel: TSiteModel; pQ: TFDQuery);
    destructor Destroy; override;
    procedure Run(pMaxPages: Integer);
  end;

constructor TSiteLoader.Create(pModel: TSiteModel; pQ: TFDQuery);
begin
  inherited Create;
  FModel:= pModel;
  FQ:= pQ;
  FDocs:= TDocMap.Create;
  FUnits:= TList<TPageRow>.Create;
  FTypes:= TList<TPageRow>.Create;
  FPageOfId:= TDictionary<Int64, TSitePage>.Create;
  FOwnDecl:= TDictionary<Int64, TSitePage>.Create;
  FUnitOfFile:= TDictionary<Int64, TSitePage>.Create;
  FKept:= TDictionary<TSitePage, Boolean>.Create;
end;

destructor TSiteLoader.Destroy;
begin
  { pages not kept were never handed to the model's owning list }
  for var R in FUnits do
    if not FKept.ContainsKey(R.Page) then
      R.Page.Free;
  for var R in FTypes do
    if not FKept.ContainsKey(R.Page) then
      R.Page.Free;
  FKept.Free;
  FUnitOfFile.Free;
  FOwnDecl.Free;
  FPageOfId.Free;
  FTypes.Free;
  FUnits.Free;
  FDocs.Free;
  inherited Destroy;
end;

function TSiteLoader.DocOf(pId: Int64): TSiteDoc;
begin
  if not FDocs.TryGetValue(pId, Result) then
    Result:= Default(TSiteDoc);
end;

function TSiteLoader.KeptQName(pPage: TSitePage): string;
begin
  Result:= if (pPage <> nil) and FKept.ContainsKey(pPage) then pPage.QName else '';
end;

{ one page per qualified name: the first row of a name is the page, a later row of the same name (a forward
  declaration) only maps its id onto that page, so a link to either lands there }
procedure TSiteLoader.ReadPages(const pSql: string; pKind: TSitePageKind; pList: TList<TPageRow>);
begin
  FQ.SQL.Text:= pSql;
  FQ.Open;
  try
    var FId:= FQ.FieldByName('id');
    var FFile:= FQ.FieldByName('file_id');
    var FKind:= FQ.FieldByName('kind');
    var FName:= FQ.FieldByName('name');
    var FQName:= FQ.FieldByName('qualified_name');
    var FLine:= FQ.FieldByName('start_line');
    var FPath:= FQ.FieldByName('path');
    var FSection:= FQ.FieldByName('section');
    var FHeritage:= FQ.FieldByName('heritage');
    var FUnitQ:= FQ.FieldByName('unit_q');
    var Last:= '';
    while not FQ.Eof do
    begin
      var Id:= FId.AsLargeInt;
      var QName:= TextOf(FQName);
      if (pList.Count > 0) and SameText(QName, Last) then
        FPageOfId.AddOrSetValue(Id, pList[pList.Count - 1].Page)
      else
      begin
        var P:= TSitePage.Create;
        P.PageKind:= pKind;
        P.QName:= QName;
        P.Name:= TextOf(FName);
        P.Kind:= TextOf(FKind);
        P.FileName:= TextOf(FPath);
        P.Line:= FLine.AsInteger;
        P.Section:= TextOf(FSection);
        P.Heritage:= TextOf(FHeritage);
        P.UnitQName:= TextOf(FUnitQ);
        P.Doc:= DocOf(Id);
        var R: TPageRow;
        R.Page:= P;
        R.FileId:= FFile.AsLargeInt;
        pList.Add(R);
        FPageOfId.AddOrSetValue(Id, P);
        FOwnDecl.AddOrSetValue(Id, P);
        if (pKind = spkUnit) and not FUnitOfFile.ContainsKey(R.FileId) then
          FUnitOfFile.Add(R.FileId, P);
        Last:= QName;
      end;
      FQ.Next;
    end;
  finally
    FQ.Close;
  end;
end;

{ page order: each unit, then its own types by name; types of no unit page last; then the cut }
procedure TSiteLoader.Order(pMaxPages: Integer);
begin
  var TypesOfUnit:= TObjectDictionary<string, TList<TSitePage>>.Create([doOwnsValues]);
  try
    var Orphans: TArray<TSitePage>:= [];
    var UnitNames:= TDictionary<string, Boolean>.Create;
    try
      for var R in FUnits do
        UnitNames.AddOrSetValue(LowerCase(R.Page.QName), True);
      for var R in FTypes do
      begin
        var Key:= LowerCase(R.Page.UnitQName);
        if (Key = '') or not UnitNames.ContainsKey(Key) then
        begin
          Orphans:= Orphans + [R.Page];
          Continue;
        end;
        var L: TList<TSitePage>;
        if not TypesOfUnit.TryGetValue(Key, L) then
        begin
          L:= TList<TSitePage>.Create;
          TypesOfUnit.Add(Key, L);
        end;
        L.Add(R.Page);
      end;
    finally
      UnitNames.Free;
    end;
    var All: TArray<TSitePage>:= [];
    for var R in FUnits do
    begin
      All:= All + [R.Page];
      var L: TList<TSitePage>;
      if TypesOfUnit.TryGetValue(LowerCase(R.Page.QName), L) then
        All:= All + L.ToArray;
    end;
    All:= All + Orphans;
    FModel.FTotalPages:= Length(All);
    for var I:= 0 to High(All) do
    begin
      if (pMaxPages > 0) and (I >= pMaxPages) then
        Break;
      FKept.Add(All[I], True);
      FModel.AddPage(All[I]);
    end;
  finally
    TypesOfUnit.Free;
  end;
end;

procedure TSiteLoader.AssignUrls;
begin
  var Used:= TDictionary<string, Boolean>.Create;
  try
    for var P in FModel.Pages do
    begin
      var Dir:= if P.PageKind = spkUnit then SITE_UNITS_DIR else SITE_TYPES_DIR;
      var Base:= SiteSlug(P.QName);
      var Slug:= Base;
      var N:= 1;
      while Used.ContainsKey(LowerCase(Dir + '/' + Slug)) do
      begin
        Inc(N);
        Slug:= Base + '-' + IntToStr(N);
      end;
      Used.Add(LowerCase(Dir + '/' + Slug), True);
      P.Url:= Dir + '/' + Slug + '.html';
    end;
  finally
    Used.Free;
  end;
end;

procedure TSiteLoader.ReadMembers(const pSql: string; pUnitDecls: Boolean);
begin
  FQ.SQL.Text:= pSql;
  FQ.Open;
  try
    var CurPage: TSitePage:= nil;
    var CurParent: Int64:= -1;
    var FParent:= FQ.FieldByName('parent_id');
    var FId:= FQ.FieldByName('id');
    var FKind:= FQ.FieldByName('kind');
    var FName:= FQ.FieldByName('name');
    var FQName:= FQ.FieldByName('qualified_name');
    var FSig:= FQ.FieldByName('signature');
    var FMods:= FQ.FieldByName('modifiers');
    var FLine:= FQ.FieldByName('start_line');
    var FClassMethod:= FQ.FieldByName('is_class_method');
    var Anchors:= TDictionary<string, Integer>.Create;
    try
      while not FQ.Eof do
      begin
        var Parent:= FParent.AsLargeInt;
        if Parent <> CurParent then
        begin
          CurParent:= Parent;
          CurPage:= nil;
          var P: TSitePage;
          { only the page's own declaration lists members (not a forward declaration, not a namesake) }
          if FOwnDecl.TryGetValue(Parent, P) and FKept.ContainsKey(P) then
            CurPage:= P;
          Anchors.Clear;
        end;
        if CurPage <> nil then
        begin
          var M:= Default(TSiteMember);
          M.Name:= TextOf(FName);
          M.QName:= TextOf(FQName);
          M.Kind:= TextOf(FKind);
          M.Signature:= TextOf(FSig);
          M.Visibility:= TextOf(FMods);
          M.Line:= FLine.AsInteger;
          M.IsClassMethod:= FlagOf(FClassMethod);
          M.Doc:= DocOf(FId.AsLargeInt);
          if (not pUnitDecls) and ContainsText(M.Visibility, PRIVATE_WORD) then
            CurPage.PrivateCount:= CurPage.PrivateCount + 1
          else
          begin
            var Slug:= SiteSlug(M.Name);
            var Seen:= 0;
            Anchors.TryGetValue(LowerCase(Slug), Seen);
            Inc(Seen);
            Anchors.AddOrSetValue(LowerCase(Slug), Seen);
            M.Anchor:= ANCHOR_PREFIX + Slug + (if Seen > 1 then '-' + IntToStr(Seen) else '');
            CurPage.Members:= CurPage.Members + [M];
          end;
        end;
        FQ.Next;
      end;
    finally
      Anchors.Free;
    end;
  finally
    FQ.Close;
  end;
end;

procedure TSiteLoader.ReadUses;
begin
  var Users:= TBackRefs.Create([doOwnsValues]);
  try
    FQ.SQL.Text:= SQL_USES;
    FQ.Open;
    try
      var FFile:= FQ.FieldByName('file_id');
      var FUnit:= FQ.FieldByName('unit_name');
      var FSection:= FQ.FieldByName('section');
      var FLine:= FQ.FieldByName('start_line');
      var FTarget:= FQ.FieldByName('target_file_id');
      while not FQ.Eof do
      begin
        var Owner: TSitePage;
        if FUnitOfFile.TryGetValue(FFile.AsLargeInt, Owner) and FKept.ContainsKey(Owner) then
        begin
          var U: TSiteUse;
          U.UnitName:= TextOf(FUnit);
          U.Section:= TextOf(FSection);
          U.Line:= FLine.AsInteger;
          U.TargetQName:= '';
          var Target: TSitePage:= nil;
          if not FTarget.IsNull then
            FUnitOfFile.TryGetValue(FTarget.AsLargeInt, Target);
          U.TargetQName:= KeptQName(Target);
          Owner.UsesList:= Owner.UsesList + [U];
          if (Target <> nil) and (Target <> Owner) and FKept.ContainsKey(Target) then
          begin
            AddUnique(Users, Target, Owner.QName);
          end;
        end;
        FQ.Next;
      end;
    finally
      FQ.Close;
    end;
    for var Pair in Users do
      Pair.Key.UsedBy:= Sorted(Pair.Value);
  finally
    Users.Free;
  end;
end;

procedure TSiteLoader.ReadAncestors;
begin
  var Children:= TBackRefs.Create([doOwnsValues]);
  try
    FQ.SQL.Text:= SQL_ANCESTORS;
    FQ.Open;
    try
      var FId:= FQ.FieldByName('symbol_id');
      var FName:= FQ.FieldByName('ancestor_name');
      var FKind:= FQ.FieldByName('ancestor_kind');
      var FTarget:= FQ.FieldByName('ancestor_symbol_id');
      while not FQ.Eof do
      begin
        var Id:= FId.AsLargeInt;
        var Owner: TSitePage;
        { the heritage of the page's own declaration }
        if FOwnDecl.TryGetValue(Id, Owner) and FKept.ContainsKey(Owner) then
        begin
          var A: TSiteAncestor;
          A.Name:= TextOf(FName);
          A.Kind:= TextOf(FKind);
          var Target: TSitePage:= nil;
          if not FTarget.IsNull then
            FPageOfId.TryGetValue(FTarget.AsLargeInt, Target);
          A.QName:= KeptQName(Target);
          Owner.Ancestors:= Owner.Ancestors + [A];
          if (A.QName <> '') and (Target <> Owner) then
          begin
            AddUnique(Children, Target, Owner.QName);
          end;
        end;
        FQ.Next;
      end;
    finally
      FQ.Close;
    end;
    for var Pair in Children do
      Pair.Key.Descendants:= Sorted(Pair.Value);
  finally
    Children.Free;
  end;
end;

procedure TSiteLoader.Run(pMaxPages: Integer);
begin
  LoadDocs(FQ, FDocs);
  ReadPages(SQL_UNITS, spkUnit, FUnits);
  ReadPages(SQL_TYPES, spkType, FTypes);
  Order(pMaxPages);
  AssignUrls;
  ReadMembers(SQL_TYPE_MEMBERS, False);
  ReadMembers(SQL_UNIT_DECLS, True);
  ReadUses;
  ReadAncestors;
  { the unit's own type pages, and the link map }
  for var P in FModel.Pages do
    if P.PageKind = spkType then
    begin
      var U:= FModel.Find(P.UnitQName);
      if U <> nil then
        U.Types:= U.Types + [P.QName];
    end;
  FModel.BuildLinks;
end;

{ TSiteModel loading }

procedure TSiteModel.Load(const pDb: string; pMaxPages: Integer);
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb, True);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
    var Loader:= TSiteLoader.Create(Self, Q);
    try
      Loader.Run(pMaxPages);
    finally
      Loader.Free;
    end;
  finally
    Q.Free;
  end;
end;

end.
