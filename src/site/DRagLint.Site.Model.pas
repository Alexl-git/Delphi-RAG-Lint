unit DRagLint.Site.Model;

{ drag-lint 1.60 -- lane SITE (G-77 S3): what the API reference site shows, read from ONE project index.

  A page is a unit (kind unit / program / library / package) or a class / interface; one page per qualified name
  (case-insensitive -- a forward declaration and its full declaration share a name, the one with more members is
  shown). Pages are ordered by unit name, each unit followed by its own types by name; types whose file holds no
  unit come last. Every query orders by text keys (names, paths, lines), never by row ids, so an unchanged index
  gives the same model and the site the same bytes. Read-only.

  1.61 (lane SITE2, G-77 S4): the depth facts -- callers, impact, DFM wiring, tables touched, has-a / held-by --
  read through the same shared routines the find-callers / impact / wiring verbs use, so a page and a verb agree. }

interface

uses
  System.Generics.Collections, DRagLint.Site.Html, DRagLint.Site.Source;

const
  /// <summary>The page folder of unit pages, relative to the site root.</summary>
  SITE_UNITS_DIR = 'units';
  /// <summary>The page folder of class / interface pages, relative to the site root.</summary>
  SITE_TYPES_DIR = 'types';
  /// <summary>The impact depth a member lists (the `impact` verb's default --depth).</summary>
  SITE_IMPACT_DEPTH = 3;
  /// <summary>What the anchor of a listed member starts with; its slug and the number of an overload follow.</summary>
  SITE_ANCHOR_PREFIX = 'm-';

type
  /// <summary>What a page documents.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.ReadPages (DRagLint.Site.Model.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSitePageKind = (spkUnit, spkType);

  /// <summary>One resolved caller of a listed member: one row of `query find-callers --resolved` whose target is
  /// the member (callback reaches by name are not attributed to one member and are left out).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Model.pas), DRagLint.Site.Model.CallersOfId (DRagLint.Site.Model.pas), DRagLint.Site.Model.CallSitesOf (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteCaller = record
    /// <summary>The qualified name of the calling routine; '(unit level)' when none encloses the site.</summary>
    CallerQName: string;
    /// <summary>The full path of the file holding the call site.</summary>
    FullPath: string;
    /// <summary>The line of the call site (find-callers `line`); 0 when unknown.</summary>
    Line: Integer;
    /// <summary>'read' / 'write' for a property access; '' for a call.</summary>
    Mode: string;
    /// <summary>The interface method the site calls when it reaches the member only through dispatch; ''.</summary>
    Via: string;
    /// <summary>The index names this member as the only target of the site.</summary>
    IsCertain: Boolean;
  end;

  /// <summary>One depth of a member's impact, as `impact --qname` prints it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.ReadCallers (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteImpact = record
    /// <summary>The depth (1 = direct callers).</summary>
    Depth: Integer;
    /// <summary>Callers found up to this depth.</summary>
    Callers: Integer;
    /// <summary>Units those callers live in.</summary>
    Units: Integer;
  end;

  /// <summary>One DFM event binding of a form class, as `wiring --qname` prints it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.ReadWiring (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteWiring = record
    /// <summary>The handler method name.</summary>
    Handler: string;
    /// <summary>The full path of the .dfm holding the binding.</summary>
    DfmPath: string;
    /// <summary>The binding's line in the .dfm.</summary>
    Line: Integer;
  end;

  /// <summary>One has-a edge: a field or property of a type whose declared type names another type page.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Model.pas), DRagLint.Site.Model.TSiteLoader.ResolveHasA (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteHasA = record
    /// <summary>The field or property name.</summary>
    MemberName: string;
    /// <summary>The declared type text as indexed.</summary>
    TypeText: string;
    /// <summary>The qualified name of the held type's page.</summary>
    QName: string;
  end;

  /// <summary>One declaration listed on a page (a unit's interface declaration or a type's member).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.ExamplesHtml (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.FactsHtml (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.MemberHtml (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Model.TSiteLoader.ReadMembers (DRagLint.Site.Model.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.Site.Generator, DRagLint.Site.Model, DRagLint.Site.Search</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteMember = record
    /// <summary>The symbol id in the index (per database; never written to a page).</summary>
    Id: Int64;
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
    /// <summary>True when the member is a routine or property, so its callers were looked up (an empty
    /// Callers then means "no caller"; False means "not looked up").</summary>
    HasCallers: Boolean;
    /// <summary>The resolved callers, in find-callers order.</summary>
    Callers: TArray<TSiteCaller>;
    /// <summary>The statements of up to three of the callers, from the source files as they were indexed.</summary>
    Examples: TArray<TSiteCallSite>;
    /// <summary>The impact levels (routines with a caller only), depth 1 to SITE_IMPACT_DEPTH.</summary>
    Impact: TArray<TSiteImpact>;
    /// <summary>The DFM events the member handles (symbol fact dfm_event, e.g. Button1.OnClick); ''.</summary>
    DfmEvent: string;
    /// <summary>The tables the member reads (symbol fact sql_reads, as stored); ''.</summary>
    SqlReads: string;
    /// <summary>The tables the member writes (symbol fact sql_writes, as stored); ''.</summary>
    SqlWrites: string;
  end;

  /// <summary>One uses-clause entry of a unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Generator.pas), declaration (DRagLint.Site.Model.pas), DRagLint.Site.Generator.TSiteRun.UsedUnitUrl (DRagLint.Site.Generator.pas), DRagLint.Site.Model.TSiteLoader.ReadUses (DRagLint.Site.Model.pas)</para>
  /// <para>Used in units: DRagLint.Site.Generator, DRagLint.Site.Model</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.BaseMembers.pas) ?, declaration (DRagLint.Site.Generator.pas) ?, DRagLint.Site.BaseMembers.BaseOf (DRagLint.Site.BaseMembers.pas), DRagLint.Site.BaseMembers.InheritedMembersHtml (DRagLint.Site.BaseMembers.pas) ?, DRagLint.Site.BaseMembers.IsInterfaceName (DRagLint.Site.BaseMembers.pas) ? (+8 more)</para>
  /// <para>Used in units: DRagLint.Site.BaseMembers, DRagLint.Site.Generator, DRagLint.Site.Model, DRagLint.Site.OtherSets</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteAncestor = record
    /// <summary>The name as written in the heritage.</summary>
    Name: string;
    /// <summary>class or interface (as the index records it); '' or '?' when unknown.</summary>
    Kind: string;
    /// <summary>The qualified name of the project type it resolves to; '' outside the project.</summary>
    QName: string;
    /// <summary>True for a type of the project, also when its page was left out.</summary>
    IsOwn: Boolean;
    /// <summary>True when the heritage gives it type arguments.</summary>
    IsGeneric: Boolean;
  end;

  /// <summary>One page of the site.</summary>
  /// <remarks>
  /// Owned by TSiteModel.Pages.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Explorer.Wiki.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.ClassPage (DRagLint.Explorer.Wiki.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.Trail (DRagLint.Explorer.Wiki.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.UnitOf (DRagLint.Explorer.Wiki.pas) ?, DRagLint.Site.Model.TSiteLoader.ReadPages (DRagLint.Site.Model.pas) (+45 more)</para>
  /// <para>Used in units: DRagLint.Explorer.Wiki, DRagLint.Site.BaseMembers, DRagLint.Site.Generator, DRagLint.Site.GuideLinks, DRagLint.Site.Guides, DRagLint.Site.Model, DRagLint.Site.OtherSets, DRagLint.Site.Search, DRagLint.Site.SourcePages, DRagLint.Site.Wiki</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    FWiring: TArray<TSiteWiring>;
    FHasA: TArray<TSiteHasA>;
    FHeldBy: TArray<string>;
    FSqlReads: string;
    FSqlWrites: string;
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
    /// <summary>The DFM event bindings of a form class (`wiring --qname` order); empty for a class that roots no
    /// .dfm and for every unit page.</summary>
    property Wiring: TArray<TSiteWiring> read FWiring write FWiring;
    /// <summary>The types this type holds through a field or property, private ones included (types only), in
    /// declaration order.</summary>
    property HasA: TArray<TSiteHasA> read FHasA write FHasA;
    /// <summary>The qualified names of the kept types that hold this one through a field or property, sorted.</summary>
    property HeldBy: TArray<string> read FHeldBy write FHeldBy;
    /// <summary>The tables the type's members read, private ones included: sorted, unique, ', '-joined; ''.</summary>
    property SqlReads: string read FSqlReads write FSqlReads;
    /// <summary>The tables the type's members write, private ones included: sorted, unique, ', '-joined; ''.</summary>
    property SqlWrites: string read FSqlWrites write FSqlWrites;
  end;

  /// <summary>The site model: every page and the link map the renderer resolves crefs with.</summary>
  /// <remarks>
  /// Not thread-safe while loading; read-only use (Resolve, Find) is safe from many threads once Load
  /// returned.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Explorer.Wiki.pas) ?, declaration (DRagLint.Site.BaseMembers.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.Prepare (DRagLint.Explorer.Wiki.pas) ?, DRagLint.Site.Generator.TSiteRun.Create (DRagLint.Site.Generator.pas), DRagLint.Site.Guides.CheckGuides (DRagLint.Site.Guides.pas) (+20 more)</para>
  /// <para>Used in units: DRagLint.Explorer.Wiki, DRagLint.Site.BaseMembers, DRagLint.Site.Generator, DRagLint.Site.GuideLinks, DRagLint.Site.Guides, DRagLint.Site.Model, DRagLint.Site.OtherSets, DRagLint.Site.Search, DRagLint.Site.SourcePages, DRagLint.Site.Wiki</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteModel = class
  private
    FPages: TObjectList<TSitePage>;
    FByQName: TDictionary<string, TSitePage>;
    FUrls: TDictionary<string, string>;
    FShort: TDictionary<string, string>;
    FShortPage: TDictionary<string, TSitePage>;
    FSymbolUrls: TDictionary<Int64, string>;
    FTotalPages: Integer;
    /// <param name="pQName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pUrl"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Model.TSiteModel.BuildLinks (DRagLint.Site.Model.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FUrls</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddUrl(const pQName, pUrl: string);
    /// <param name="pPage"><!-- drag-lint:auto type -->TSitePage</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Model.TSiteLoader.Order (DRagLint.Site.Model.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TList.Add, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FPages, FByQName</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddPage(pPage: TSitePage);
    /// <summary><!-- drag-lint:auto sum -->the cref map: every kept page by its qualified
    /// name, then every listed member by its own (a page wins over a member of the same
    /// name), then each page's short name when exactly one page carries it</summary>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Model.TSiteLoader.Run (DRagLint.Site.Model.pas)</para>
    /// <para>Calls: DRagLint.Site.Model.TSiteModel.AddUrl, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FPages, FShort, FShortPage   Writes: FShort, FShortPage</para>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildLinks;
  public
    /// <summary>Constructor: creates an empty model.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Generator.TSiteRun.Create (DRagLint.Site.Generator.pas), DRagLint.Site.Guides.CheckGuides (DRagLint.Site.Guides.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FPages, FByQName, FUrls, FShort, FShortPage, FSymbolUrls</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>The entry of a declaration in the pages.</summary>
    /// <param name="pId">The symbol id of the index.</param>
    /// <returns>Its page, or the page and anchor of a listed member, relative to the site root; '' when it has none.</returns>
    function UrlOfSymbol(pId: Int64): string;
    /// <summary>Frees the pages.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FSymbolUrls, FShortPage, FShort, FUrls, FByQName, FPages</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.Create"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.Find"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Reads the model from a project index.</summary>
    /// <param name="pDb">The index (opened read-only).</param>
    /// <param name="pMaxPages">At most this many pages, in page order; 0 = every page.</param>
    /// <exception cref="ESchemaUnreadable"><!-- drag-lint:auto exc -->via DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable: :</exception>
    /// <exception cref="Exception">The index cannot be opened or read (the store's own exception).</exception>
    /// <remarks>
    /// Links to a page cut by pMaxPages are not made: the model only knows the pages it keeps.
    /// <para>1.61 (G-77 S4): every listed routine and property also gets its resolved callers (the rows of
    /// `query find-callers --resolved --name` whose target is that member, callback reaches left out), every listed
    /// routine with a caller its impact levels (DRagLint.Wiring.ImpactLevelsForQName, depth SITE_IMPACT_DEPTH, as
    /// `impact`), its symbol facts dfm_event / sql_reads / sql_writes; every class that roots a .dfm its event
    /// bindings (DRagLint.Wiring.FormEventHandlers, as `wiring`); every type its has-a edges and held-by list.
    /// Callers are looked up per symbol id (an overload lists its own), impact once per qualified name.</para>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.Generator.TSiteRun.Execute (DRagLint.Site.Generator.pas)</para>
    /// <para>Calls: DRagLint.Site.Model.LoadModel</para>
    /// <seealso cref="DRagLint.Site.Model.LoadModel"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Load(const pDb: string; pMaxPages: Integer);
    /// <summary>Reads the pages and the names on them only: enough for Find, Resolve and ResolvePage.</summary>
    /// <param name="pDb">The index (opened read-only).</param>
    /// <exception cref="Exception">The index cannot be opened or read (the store's own exception).</exception>
    /// <remarks>Without callers, impact, wiring and has-a edges, which take most of the time of Load.</remarks>
    procedure LoadNames(const pDb: string);
    /// <summary>The kept page a type or unit name written on a page of unit pUnitQName names.</summary>
    /// <param name="pName">A qualified or short type / unit name.</param>
    /// <param name="pUnitQName">The unit of the page the name is written on (for an unqualified name).</param>
    /// <returns>The page; nil when no kept page carries the name, or when a short name is carried by more than
    /// one page.</returns>
    /// <remarks>
    /// Tried in the order Resolve uses, pages only (never a member).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Site.GuideLinks.TGuideNames.TryFind (DRagLint.Site.GuideLinks.pas), DRagLint.Site.Model.TSiteLoader.ResolveHasA (DRagLint.Site.Model.pas)</para>
    /// <para>Calls: DRagLint.Site.Model.TSiteModel.Find, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Returns: nil; Find(Key); Find(pUnitQName + '.' + Key)</para>
    /// <para>Reads: FShortPage</para>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.Find"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ResolvePage(const pName, pUnitQName: string): TSitePage;
    /// <summary>The site-root-relative URL documenting a cref, as written on a page of unit pUnitQName.</summary>
    /// <param name="pCref">The cref.</param>
    /// <param name="pUnitQName">The unit of the page the cref is written on (for an unqualified cref).</param>
    /// <returns>The page or member URL; '' when no kept page documents it.</returns>
    /// <remarks>
    /// Tried in order: the cref as a qualified name, pUnitQName + '.' + the cref, then the cref as a short
    /// type / unit name that exactly one page carries.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Explorer.Wiki.TExplorerWiki.TourUrl (DRagLint.Explorer.Wiki.pas), DRagLint.Site.Generator.ResolverFor (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.CallerLink (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.DepthHtml (DRagLint.Site.Generator.pas)</para>
    /// <para>Calls: DRagLint.Doc.Cref.ParseCref, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Returns: ''</para>
    /// <para>Reads: FUrls, FShort</para>
    /// <seealso cref="DRagLint.Doc.Cref.ParseCref"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Resolve(const pCref, pUnitQName: string): string;
    /// <summary>The kept page of a qualified name.</summary>
    /// <param name="pQName">The qualified name (any case).</param>
    /// <returns>The page; nil when none is kept.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Explorer.Wiki.TExplorerWiki.ClassPage (DRagLint.Explorer.Wiki.pas), DRagLint.Site.BaseMembers.BaseOf (DRagLint.Site.BaseMembers.pas), DRagLint.Site.Generator.HubHtml (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.ChartOf.Node (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.CollaborationChart.Node (DRagLint.Site.Generator.pas) (+8 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: nil</para>
    /// <para>Reads: FByQName</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddPage"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.AddUrl"/>
    /// <seealso cref="DRagLint.Site.Model.TSiteModel.BuildLinks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Find(const pQName: string): TSitePage;
    /// <summary>The kept pages, in page order.</summary>
    property Pages: TObjectList<TSitePage> read FPages;
    /// <summary>The page count before pMaxPages cut it.</summary>
    property TotalPages: Integer read FTotalPages;
  end;

implementation

uses
  System.SysUtils,
  System.JSON, System.StrUtils, System.Generics.Defaults, System.RegularExpressions, System.Diagnostics, Data.DB, FireDAC.Comp.Client,
  FireDAC.Stan.Param, DRagLint.Core.Model, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite, DRagLint.Query.Callers,
  DRagLint.Doc.OwnText, DRagLint.Doc.FromBase, DRagLint.Doc.Cref,
  DRagLint.Wiring;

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
    'since_text, deprecated, raw_block FROM symbol_docs ORDER BY symbol_id, start_line';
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
    'SELECT symbol_id, ordinal, ancestor_name, ancestor_kind, ancestor_symbol_id, ancestor_type_args FROM type_ancestors ' +
    'ORDER BY symbol_id, ordinal';
  SQL_FACTS =
    'SELECT symbol_id, sql_reads, sql_writes, dfm_event FROM symbol_facts WHERE sql_reads IS NOT NULL OR ' +
    'sql_writes IS NOT NULL OR dfm_event IS NOT NULL ORDER BY symbol_id';
  SQL_HAS_DISPATCH = 'SELECT 1 FROM sqlite_master WHERE name = ''dispatch_edges''';
  SQL_OVERRIDERS = 'SELECT DISTINCT impl_symbol_id FROM dispatch_edges';
  SQL_DFM_ROOTS = 'SELECT DISTINCT lower(class_name) AS c FROM dfm_objects WHERE depth = 0 ORDER BY 1';
  PRIVATE_WORD = 'private';
  TABLE_SEPARATOR = ', ';
  HAS_SEPARATOR = #9;
  { the member kinds whose callers a page lists, and the routine kinds among them that also list impact }
  CALLER_KINDS: array[0..5] of string = ('method', 'function', 'procedure', 'constructor', 'destructor', 'property');
  { the confidence of a call edge that names one target }
  CERTAIN = 'certain';
  ROUTINE_KINDS: array[0..4] of string = ('method', 'function', 'procedure', 'constructor', 'destructor');
  { the member kinds that make a has-a edge }
  HAS_A_KINDS: array[0..2] of string = ('field', 'property', 'class_var');
  TYPE_NAME_PATTERN = '[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*';

type
  { the doc of a symbol id; the first row wins }
  TDocMap = TDictionary<Int64, TSiteDoc>;

  { the symbol facts a page shows of one symbol id }
  TFactRow = record
    Reads, Writes, DfmEvent: string;
  end;
  TFactMap = TDictionary<Int64, TFactRow>;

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

function SiteDocOf(const pShown: TShownDoc): TSiteDoc;
begin
  Result:= Default(TSiteDoc);
  Result.InheritedFrom:= pShown.InheritedFrom;
  Result.Summary:= pShown.Doc.Summary.Trim;
  Result.Remarks:= pShown.Doc.Remarks.Trim;
  Result.Returns:= pShown.Doc.ReturnsText.Trim;
  Result.Example:= pShown.Doc.ExampleText.Trim;
  Result.Since:= pShown.Doc.SinceText.Trim;
  Result.Deprecated:= pShown.Doc.Deprecated;
  Result.Params:= ParseItems(pShown.Doc.ParamsJsonRaw, 'name');
  Result.Exceptions:= ParseItems(pShown.Doc.ExceptionsJsonRaw, 'type');
  Result.SeeAlso:= ParseStrings(pShown.Doc.SeeAlsoJsonRaw);
end;

{ the ids of pOwn have a comment of their own: no base is asked for them }
procedure LoadDocs(pQ: TFDQuery; pDocs: TDocMap; pOwn: TDictionary<Int64, Boolean>);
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
    var FRaw:= pQ.FieldByName('raw_block');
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
        var Raw:= TextOf(FRaw);
        if (DocStateOf(Raw) = dsOwn) and not AsksForInherited(Raw) then
          pOwn.Add(Id, True);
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
  FShortPage:= TDictionary<string, TSitePage>.Create;
  FSymbolUrls:= TDictionary<Int64, string>.Create;
end;

destructor TSiteModel.Destroy;
begin
  FSymbolUrls.Free;
  FShortPage.Free;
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
    begin
      FShort[Key]:= '';  { ambiguous: no short link }
      FShortPage[Key]:= nil;
    end
    else
    begin
      FShort.Add(Key, P.Url);
      FShortPage.Add(Key, P);
    end;
  end;
end;

function TSiteModel.ResolvePage(const pName, pUnitQName: string): TSitePage;
begin
  var Key:= pName.Trim;
  if Key = '' then
    Exit(nil);
  Result:= Find(Key);
  if (Result = nil) and (pUnitQName <> '') then
    Result:= Find(pUnitQName + '.' + Key);
  if (Result = nil) and not FShortPage.TryGetValue(LowerCase(Key), Result) then
    Result:= nil;
end;

function TSiteModel.Find(const pQName: string): TSitePage;
begin
  if not FByQName.TryGetValue(LowerCase(pQName), Result) then
    Result:= nil;
end;

function TSiteModel.UrlOfSymbol(pId: Int64): string;
begin
  if not FSymbolUrls.TryGetValue(pId, Result) then
    Result:= '';
end;

function TSiteModel.Resolve(const pCref, pUnitQName: string): string;
begin
  var UnitName, Name: string;
  var Key:= LowerCase(pCref.Trim);
  if (ParseCref(pCref, UnitName, Name) = crName) and (Name <> '') then
    Key:= LowerCase((if UnitName <> '' then UnitName + '.' else '') + Name);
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

{ the table names of one stored sql_reads / sql_writes fact (a ', '-joined display list) into pMap[pKey] }
procedure AddTables(pMap: TBackRefs; pKey: TSitePage; const pFact: string);
begin
  for var T in pFact.Split([',']) do
    if T.Trim <> '' then
      AddUnique(pMap, pKey, T.Trim.ToUpperInvariant);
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
    FStore: ISymbolStore;
    FSources: TSiteSources;
    FDocs: TDocMap;
    FOwnDocs: TDictionary<Int64, Boolean>;
    FFacts: TFactMap;
    FReads: TBackRefs;
    FWrites: TBackRefs;
    FHas: TBackRefs;
    FUnits: TList<TPageRow>;
    FTypes: TList<TPageRow>;
    FPageOfId: TDictionary<Int64, TSitePage>;
    FOwnDecl: TDictionary<Int64, TSitePage>;
    FUnitOfFile: TDictionary<Int64, TSitePage>;
    FKept: TDictionary<TSitePage, Boolean>;
    procedure ReadPages(const pSql: string; pKind: TSitePageKind; pList: TList<TPageRow>);
    procedure Order(pMaxPages: Integer);
    procedure AssignUrls;
    procedure ReadSymbolUrls;
    procedure ReadMembers(const pSql: string; pUnitDecls: Boolean);
    procedure ReadOverriders(pIds: TDictionary<Int64, Boolean>);
    procedure InheritDocs;
    procedure ReadUses;
    procedure ReadAncestors;
    procedure ReadFacts;
    procedure SumTables;
    procedure ResolveHasA;
    procedure ReadCallers;
    procedure ReadWiring;
    function DocOf(pId: Int64): TSiteDoc;
    function KeptQName(pPage: TSitePage): string;
  public
    constructor Create(pModel: TSiteModel; pQ: TFDQuery; const pStore: ISymbolStore);
    destructor Destroy; override;
    procedure Run(pMaxPages: Integer; pNamesOnly: Boolean);
  end;

constructor TSiteLoader.Create(pModel: TSiteModel; pQ: TFDQuery; const pStore: ISymbolStore);
begin
  inherited Create;
  FModel:= pModel;
  FQ:= pQ;
  FStore:= pStore;
  FSources:= TSiteSources.Create(pStore);
  FDocs:= TDocMap.Create;
  FOwnDocs:= TDictionary<Int64, Boolean>.Create;
  FFacts:= TFactMap.Create;
  FUnits:= TList<TPageRow>.Create;
  FTypes:= TList<TPageRow>.Create;
  FPageOfId:= TDictionary<Int64, TSitePage>.Create;
  FOwnDecl:= TDictionary<Int64, TSitePage>.Create;
  FUnitOfFile:= TDictionary<Int64, TSitePage>.Create;
  FKept:= TDictionary<TSitePage, Boolean>.Create;
  FReads:= TBackRefs.Create([doOwnsValues]);
  FWrites:= TBackRefs.Create([doOwnsValues]);
  FHas:= TBackRefs.Create([doOwnsValues]);
end;

destructor TSiteLoader.Destroy;
begin
  { pages not kept were never handed to the model's owning list; a constructor that raised has made no page }
  if Assigned(FKept) then
    for var R in FUnits.ToArray + FTypes.ToArray do  // dl:ok destructor-not-nil-safe@6035 -- FKept is created after FUnits and FTypes, so Assigned(FKept) means both lists exist
      if not FKept.ContainsKey(R.Page) then
        R.Page.Free;
  FKept.Free;
  FUnitOfFile.Free;
  FOwnDecl.Free;
  FPageOfId.Free;
  FTypes.Free;
  FUnits.Free;
  FHas.Free;
  FWrites.Free;
  FReads.Free;
  FFacts.Free;
  FOwnDocs.Free;
  FDocs.Free;
  FSources.Free;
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
        FPageOfId.AddOrSetValue(Id, pList.Last.Page)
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
          M.Id:= FId.AsLargeInt;
          M.Doc:= DocOf(M.Id);
          var Fact: TFactRow;
          if FFacts.TryGetValue(M.Id, Fact) then
          begin
            M.DfmEvent:= Fact.DfmEvent;
            M.SqlReads:= Fact.Reads;
            M.SqlWrites:= Fact.Writes;
          end;
          if not pUnitDecls then
          begin
            { a type's tables and has-a edges count its private members too }
            AddTables(FReads, CurPage, M.SqlReads);
            AddTables(FWrites, CurPage, M.SqlWrites);
            if MatchText(M.Kind, HAS_A_KINDS) and (M.Signature.Trim <> '') then
              AddUnique(FHas, CurPage, M.Name + HAS_SEPARATOR + M.Signature);
          end;
          if (not pUnitDecls) and ContainsText(M.Visibility, PRIVATE_WORD) then
            CurPage.PrivateCount:= CurPage.PrivateCount + 1
          else
          begin
            var Slug:= SiteSlug(M.Name);
            var Seen:= 0;
            Anchors.TryGetValue(LowerCase(Slug), Seen);
            Inc(Seen);
            Anchors.AddOrSetValue(LowerCase(Slug), Seen);
            M.Anchor:= SITE_ANCHOR_PREFIX + Slug + (if Seen > 1 then '-' + IntToStr(Seen) else '');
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

{ the methods that have a base: only for those one is asked for a text }
procedure TSiteLoader.ReadOverriders(pIds: TDictionary<Int64, Boolean>);
begin
  { an index of an older version has no such table }
  FQ.SQL.Text:= SQL_HAS_DISPATCH;
  FQ.Open;
  var IsOld:= FQ.Eof;
  FQ.Close;
  if IsOld then
    Exit;
  FQ.SQL.Text:= SQL_OVERRIDERS;
  FQ.Open;
  try
    while not FQ.Eof do
    begin
      pIds.AddOrSetValue(FQ.Fields[0].AsLargeInt, True);
      FQ.Next;
    end;
  finally
    FQ.Close;
  end;
end;

{ the text of the base for the methods of the type pages without one of their own; runs before the unit declarations are
  read: a plain routine has no base }
procedure TSiteLoader.ReadSymbolUrls;
begin
  for var P in FModel.Pages do
    for var M in P.Members do
      FModel.FSymbolUrls.AddOrSetValue(M.Id, P.Url + '#' + M.Anchor);
  { a type is listed by its unit and has a page: the page }
  for var Pair in FPageOfId do
    if FKept.ContainsKey(Pair.Value) then
      FModel.FSymbolUrls.AddOrSetValue(Pair.Key, Pair.Value.Url);
end;

procedure TSiteLoader.InheritDocs;
begin
  var Overriders:= TDictionary<Int64, Boolean>.Create;
  try
    ReadOverriders(Overriders);
    for var P in FModel.Pages do
    begin
      var Ms:= P.Members;
      for var I:= 0 to High(Ms) do
        if Overriders.ContainsKey(Ms[I].Id) and not FOwnDocs.ContainsKey(Ms[I].Id) then
        begin
          var Shown: TShownDoc:= ShownDoc(FStore, Ms[I].Id);
          if Shown.InheritedFrom <> '' then
            Ms[I].Doc:= SiteDocOf(Shown);
        end;
      P.Members:= Ms;
    end;
  finally
    Overriders.Free;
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
            AddUnique(Users, Target, Owner.QName);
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
      var FArgs:= FQ.FieldByName('ancestor_type_args');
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
          A.IsOwn:= not FTarget.IsNull;
          A.IsGeneric:= TextOf(FArgs) <> '';
          var Target: TSitePage:= nil;
          if not FTarget.IsNull then
            FPageOfId.TryGetValue(FTarget.AsLargeInt, Target);
          A.QName:= KeptQName(Target);
          Owner.Ancestors:= Owner.Ancestors + [A];
          if (A.QName <> '') and (Target <> Owner) then
            AddUnique(Children, Target, Owner.QName);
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

procedure TSiteLoader.ReadFacts;
begin
  FQ.SQL.Text:= SQL_FACTS;
  FQ.Open;
  try
    var FId:= FQ.FieldByName('symbol_id');
    var FReadsF:= FQ.FieldByName('sql_reads');
    var FWritesF:= FQ.FieldByName('sql_writes');
    var FDfm:= FQ.FieldByName('dfm_event');
    while not FQ.Eof do
    begin
      var F: TFactRow;
      F.Reads:= TextOf(FReadsF).Trim;
      F.Writes:= TextOf(FWritesF).Trim;
      F.DfmEvent:= TextOf(FDfm).Trim;
      FFacts.AddOrSetValue(FId.AsLargeInt, F);
      FQ.Next;
    end;
  finally
    FQ.Close;
  end;
end;

{ the per-type table lists, sorted and joined }
procedure TSiteLoader.SumTables;
begin
  for var Pair in FReads do
    Pair.Key.SqlReads:= string.Join(TABLE_SEPARATOR, Sorted(Pair.Value));
  for var Pair in FWrites do
    Pair.Key.SqlWrites:= string.Join(TABLE_SEPARATOR, Sorted(Pair.Value));
end;

{ every type name in a field / property type text that names another kept type page is a has-a edge; needs the link
  map (BuildLinks) }
procedure TSiteLoader.ResolveHasA;
begin
  var Holders:= TBackRefs.Create([doOwnsValues]);
  try
    for var Pair in FHas do
    begin
      var P:= Pair.Key;
      var Edges: TArray<TSiteHasA>:= [];
      for var Entry in Pair.Value do
      begin
        var Cut:= Entry.IndexOf(HAS_SEPARATOR);
        var MemberName:= Entry.Substring(0, Cut);
        var TypeText:= Entry.Substring(Cut + 1).Trim;
        for var Tok in TRegEx.Matches(TypeText, TYPE_NAME_PATTERN) do
        begin
          var T:= FModel.ResolvePage(Tok.Value, P.UnitQName);
          if (T = nil) or (T = P) or (T.PageKind <> spkType) then
            Continue;
          var Known:= False;
          for var E in Edges do
            if SameText(E.MemberName, MemberName) and SameText(E.QName, T.QName) then
              Known:= True;
          if Known then
            Continue;
          var Edge: TSiteHasA;
          Edge.MemberName:= MemberName;
          Edge.TypeText:= TypeText;
          Edge.QName:= T.QName;
          Edges:= Edges + [Edge];
          AddUnique(Holders, T, P.QName);
        end;
      end;
      P.HasA:= Edges;
    end;
    for var Pair in Holders do
      Pair.Key.HeldBy:= Sorted(Pair.Value);
  finally
    Holders.Free;
  end;
end;

type
  { resolved caller rows by target symbol id, owned by one ReadCallers run }
  TResolvedCache = TDictionary<Int64, TArray<TResolvedCaller>>;

{ ISymbolStore.FindResolvedCallers(pId), read from the DB once per symbol id per site build. The page callers lists and
  the impact walks ask for the same ids again and again (a walk's level-1 frontier IS the page's own member; walks of
  different routines share their level-2 / level-3 callers), and each uncached call is a four-arm UNION query. }
function ResolvedCallersCached(const pStore: ISymbolStore; pCache: TResolvedCache; pId: Int64): TArray<TResolvedCaller>;
begin
  if not pCache.TryGetValue(pId, Result) then
  begin
    Result:= pStore.FindResolvedCallers(pId);
    pCache.Add(pId, Result);
  end;
end;

{ ImpactLevelsForQName (DRagLint.Wiring), the same walk over the cached caller rows: the resolved-caller BFS from
  the routine symbols of pQName, else (no routine symbol) the store's name-matched transitive callers. Only counts
  leave the walk, so row order never matters. Pinned against the uncached walk by DLTester DLT.T3s2.SitePerf. }
function SiteImpactLevels(const pStore: ISymbolStore; pCache: TResolvedCache; const pQName: string; pDepth: Integer;
  out pLevels: TArray<TImpactLevel>): Boolean;
begin
  pLevels:= nil;
  var Syms:= pStore.FindSymbolsByQualifiedName(pQName);
  if Length(Syms) = 0 then
    Syms:= pStore.FindSymbolsByExactName(pQName);
  Result:= Length(Syms) > 0;
  if not Result then
    Exit;
  var Frontier: TArray<Int64>:= [];
  for var S in Syms do
    if S.Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
      Frontier:= Frontier + [S.Id];
  if Length(Frontier) = 0 then
  begin
    var Dot:= LastDelimiter('.', pQName);
    pLevels:= pStore.FindTransitiveCallers(if Dot > 0 then Copy(pQName, Dot + 1, MaxInt) else pQName, pDepth);
    Exit;
  end;
  var Seen:= TDictionary<string, Boolean>.Create;
  var Units: TDictionary<string, Boolean>:= nil;
  try
    for var Id in Frontier do
      Seen.AddOrSetValue(IntToStr(Id), True);
    for var Lvl:= 1 to pDepth do
    begin
      var Next : TArray<Int64>:= [];
      var Count: Integer:= 0;
      FreeAndNil(Units);
      Units:= TDictionary<string, Boolean>.Create;
      for var Id in Frontier do
        for var C in ResolvedCallersCached(pStore, pCache, Id) do
        begin
          var Key:= if C.EnclosingSymbolId > 0 then IntToStr(C.EnclosingSymbolId) else 'file:' + LowerCase(C.FullPath);
          if Seen.ContainsKey(Key) then
            Continue;
          Seen.Add(Key, True);
          Inc(Count);
          Units.AddOrSetValue(LowerCase(C.FullPath), True);
          if C.EnclosingSymbolId > 0 then
            Next:= Next + [C.EnclosingSymbolId];
        end;
      if Count = 0 then
        Break;
      var L:= Default(TImpactLevel);
      L.Depth:= Lvl;
      L.CallerCount:= Count;
      L.UnitCount:= Units.Count;
      pLevels:= pLevels + [L];
      Frontier:= Next;
    end;
  finally
    Units.Free;
    Seen.Free;
  end;
end;

{ the resolved callers of ONE target symbol, as ResolvedCallersForName lists them under that target: its call_edges /
  member-access rows, then (a routine) the sites that reach it through the interface method it implements }
function CallersOfId(const pStore: ISymbolStore; pCache: TResolvedCache; pId: Int64; pRoutine: Boolean): TArray<TSiteCaller>;
begin
  Result:= [];
  for var RC in ResolvedCallsOnly(ResolvedCallersCached(pStore, pCache, pId)) do { 1.68: the callers list shows calls, as in 1.65 }
  begin
    var C: TSiteCaller;
    C.CallerQName:= RC.EnclosingQName;
    C.FullPath:= if RC.FullPath <> '' then RC.FullPath else RC.Location;
    C.Line:= RC.CallSiteLine;
    C.Mode:= RC.Mode;
    C.Via:= '';
    C.IsCertain:= RC.Confidence = CERTAIN;
    Result:= Result + [C];
  end;
  if not pRoutine then
    Exit;
  for var Row in DispatchCallersOf(pStore, pId) do
  begin
    var C: TSiteCaller;
    C.CallerQName:= Row.CallerQName;
    C.FullPath:= if Row.FullPath <> '' then Row.FullPath else Row.FilePath;
    C.Line:= Row.CallSiteLine;
    C.Mode:= Row.Mode;
    C.Via:= Row.Via;
    C.IsCertain:= (Row.Confidence = CERTAIN) and (Row.ViaEdge = CERTAIN);
    Result:= Result + [C];
  end;
end;

{ the callers an example may be taken from }
function CallSitesOf(const pCallers: TArray<TSiteCaller>): TArray<TSiteCallSite>;
begin
  Result:= [];
  for var C in pCallers do
  begin
    if not C.IsCertain then
      Continue;
    var Site:= Default(TSiteCallSite);
    Site.CallerQName:= C.CallerQName;
    Site.Path:= C.FullPath;
    Site.Line:= C.Line;
    Result:= Result + [Site];
  end;
end;

{ callers per listed routine / property (per symbol id, so each overload lists its own), impact per routine with a
  caller (one walk per qualified name). DRAGLINT_PROFILE prints the split (v163 REV-MISC: the REV-161 'N+1' note
  was measured before any batching was written). }
procedure TSiteLoader.ReadCallers;
begin
  var CallerCalls:= 0;
  var ImpactWalks:= 0;
  var CallerTicks: Int64:= 0;
  var ImpactTicks: Int64:= 0;
  var Clock:= TStopwatch.Create;
  var ByQName:= TDictionary<string, TArray<TSiteImpact>>.Create;
  var Cache:= TResolvedCache.Create;
  try
    for var P in FModel.Pages do
    begin
      var Ms:= P.Members;
      for var I:= 0 to High(Ms) do
      begin
        if not MatchText(Ms[I].Kind, CALLER_KINDS) then
          Continue;
        Ms[I].HasCallers:= True;
        Clock.Reset;
        Clock.Start;
        var Callers:= CallersOfId(FStore, Cache, Ms[I].Id, MatchText(Ms[I].Kind, ROUTINE_KINDS));
        Inc(CallerTicks, Clock.ElapsedTicks);
        Inc(CallerCalls);
        Ms[I].Callers:= Callers;
        Ms[I].Examples:= SiteExamples(FSources, Ms[I].Name, P.FileName, CallSitesOf(Callers));
        if (Length(Callers) = 0) or not MatchText(Ms[I].Kind, ROUTINE_KINDS) then
          Continue;
        var Impact: TArray<TSiteImpact>;
        if not ByQName.TryGetValue(LowerCase(Ms[I].QName), Impact) then
        begin
          Impact:= [];
          var Levels: TArray<TImpactLevel>;
          Clock.Reset;
          Clock.Start;
          var HasLevels:= SiteImpactLevels(FStore, Cache, Ms[I].QName, SITE_IMPACT_DEPTH, Levels);
          Inc(ImpactTicks, Clock.ElapsedTicks);
          Inc(ImpactWalks);
          if HasLevels then
            for var L in Levels do
            begin
              var S: TSiteImpact;
              S.Depth:= L.Depth;
              S.Callers:= L.CallerCount;
              S.Units:= L.UnitCount;
              Impact:= Impact + [S];
            end;
          ByQName.Add(LowerCase(Ms[I].QName), Impact);
        end;
        Ms[I].Impact:= Impact;
      end;
      P.Members:= Ms;
    end;
    if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
      Writeln(ErrOutput, Format('site: callers %d lookup(s) %.2fs, impact %d walk(s) %.2fs, %d distinct symbol(s) read', [CallerCalls,
        CallerTicks / TStopwatch.Frequency, ImpactWalks, ImpactTicks / TStopwatch.Frequency, Cache.Count]));
  finally
    Cache.Free;
    ByQName.Free;
  end;
end;

{ the .dfm event bindings of every kept class that roots a .dfm, as `wiring --qname` lists them }
procedure TSiteLoader.ReadWiring;
begin
  var Roots:= TDictionary<string, Boolean>.Create;
  try
    FQ.SQL.Text:= SQL_DFM_ROOTS;
    FQ.Open;
    try
      var FC:= FQ.FieldByName('c');
      while not FQ.Eof do
      begin
        Roots.AddOrSetValue(TextOf(FC), True);
        FQ.Next;
      end;
    finally
      FQ.Close;
    end;
    for var P in FModel.Pages do
      if (P.PageKind = spkType) and Roots.ContainsKey(LowerCase(P.Name)) then
      begin
        var Ws: TArray<TSiteWiring>:= [];
        for var R in FormEventHandlers(FStore, P.QName) do
        begin
          var W: TSiteWiring;
          W.Handler:= R.NameText;
          W.DfmPath:= FStore.GetFilePath(R.FileId);
          W.Line:= R.StartLine;
          Ws:= Ws + [W];
        end;
        P.Wiring:= Ws;
      end;
  finally
    Roots.Free;
  end;
end;

procedure TSiteLoader.Run(pMaxPages: Integer; pNamesOnly: Boolean);
begin
  LoadDocs(FQ, FDocs, FOwnDocs);
  ReadFacts;
  ReadPages(SQL_UNITS, spkUnit, FUnits);
  ReadPages(SQL_TYPES, spkType, FTypes);
  Order(pMaxPages);
  AssignUrls;
  ReadMembers(SQL_TYPE_MEMBERS, False);
  InheritDocs;
  ReadMembers(SQL_UNIT_DECLS, True);
  SumTables;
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
  ReadSymbolUrls;
  if pNamesOnly then
    Exit;
  ResolveHasA;
  ReadCallers;
  ReadWiring;
end;

{ TSiteModel loading }

procedure LoadModel(pModel: TSiteModel; const pDb: string; pMaxPages: Integer; pNamesOnly: Boolean);
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb, True);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
    var Loader:= TSiteLoader.Create(pModel, Q, Store);
    try
      Loader.Run(pMaxPages, pNamesOnly);
    finally
      Loader.Free;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSiteModel.Load(const pDb: string; pMaxPages: Integer);
begin
  LoadModel(Self, pDb, pMaxPages, False);
end;

procedure TSiteModel.LoadNames(const pDb: string);
begin
  LoadModel(Self, pDb, 0, True);
end;

end.
