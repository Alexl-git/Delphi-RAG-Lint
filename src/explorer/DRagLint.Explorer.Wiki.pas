unit DRagLint.Explorer.Wiki;

{ drag-lint 2.1 -- Project Explorer: the wiki. Gives the generator of the `site` pages an overview, one page per area and the map
  with the tour, and links all of them with the page of each unit and class. Pure: the finished model and the list of site
  pages in, HTML out.

  The words on these pages are the README, comments, and fixed sentences filled with names and numbers of the model; the
  overview takes the sentences of the tour. }

interface

uses
  System.Generics.Collections, DRagLint.Site.Model, DRagLint.Site.Chart, DRagLint.Site.Wiki, DRagLint.Explorer.Types;  // dl:ok uses-global-census@0447 -- names of files, versions and limits that their own unit owns; nothing to move

type
  /// <summary>The pages and links Project Explorer adds to the site.</summary>
  TExplorerWiki = class(TSiteWiki)  // dl:ok high-response@bb35 -- one page builder over one model, a small method for each part of a page
  strict private
    FModel: TExplorerModel;
    FSite: TSiteModel;                              { not owned }
    FUnitPages: TArray<TSitePage>;                  { by unit; nil = no page }
    FUnitOfFile: TDictionary<string, Integer>;      { lower-case full path -> unit }
    FAreaUrls: TArray<string>;
    FUses: TArray<TArray<Integer>>;                 { [from area][to area] = uses entries }
    function ClassCount(const pArea: TExplorerArea; const pKind: string): Integer;
    function UnitOf(pPage: TSitePage): Integer;
    function ClassPage(pUnit: Integer; const pClass: string): TSitePage;
    function UnitLink(pUnit: Integer; const pPrefix: string): string;
    function AreaLink(pArea: Integer; const pPrefix: string): string;
    function TourUrl(const pLink: TExplorerTourLink): string;
    function Neighbours(pArea: Integer; pUsers: Boolean): TArray<Integer>;
    function UsesBetween(pArea, pOther: Integer; pUsers: Boolean): Integer;
    function NeighbourLine(pArea: Integer; pUsers: Boolean): string;
    function AreaChart(pArea: Integer): TSiteChart;
    function TourStepOf(pArea: Integer): Integer;
    function ClassesHtml(pUnit: Integer): string;
    function UnitHtml(pUnit: Integer): string;
    function AreaPage(pArea: Integer): TSiteWikiPage;
    function FactHtml(const pFact: string; const pLinks: TArray<TExplorerTourLink>; var pShown: TArray<Boolean>): string;
    function TableHtml(const pFact: string; const pTable: TExplorerTable): string;
    function StepHtml(pStep: Integer): string;
    function OrderHtml: string;
    function AreasTable: string;
    function OverviewPage: TSiteWikiPage;
    function LinkedTour: string;
    function LinkData: string;
    function MapPage: TSiteWikiPage;
  public
    /// <summary>Makes the wiki of one project.</summary>
    /// <param name="pModel">The finished model, with source paths: they tell which site page belongs to which unit.</param>
    constructor Create(const pModel: TExplorerModel);
    /// <summary>Frees the lookups; not the site model.</summary>
    destructor Destroy; override;
    /// <summary>Finds the site page of each unit.</summary>
    /// <param name="pModel">The loaded site model; not owned.</param>
    procedure Prepare(pModel: TSiteModel); override;
    /// <summary>The overview, the map and one page for each area.</summary>
    /// <returns>The pages, areas in the order of the model.</returns>
    function Pages: TArray<TSiteWikiPage>; override;
    /// <summary>The links "overview / area" of a unit or class page.</summary>
    /// <param name="pPage">The page.</param>
    /// <returns>HTML; "overview / reference" for a page outside the project's own code.</returns>
    function Trail(pPage: TSitePage): string; override;
    /// <summary>The links to the map, at this unit or class, and to the reference.</summary>
    /// <param name="pPage">The page.</param>
    /// <returns>HTML; without the map link for a page outside the project's own code.</returns>
    function SideLinks(pPage: TSitePage): string; override;
    /// <summary>The summary Project Explorer found for a unit without a DocInsight summary, with its source.</summary>
    /// <param name="pPage">The page.</param>
    /// <returns>One HTML paragraph; '' for a class, for a unit with a summary of its own or when there is no text.</returns>
    function Lead(pPage: TSitePage): string; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.RegularExpressions, System.Generics.Defaults, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Explorer.Html,
  DRagLint.Explorer.TourHtml, DRagLint.Explorer.Page;

const
  LF = #10;
  UP = '../';
  ROOT_AREA = '.';
  ROOT_SLUG = 'top-folder';
  CLASSES_SHOWN = 30;
  TABLE_UNITS = 3;
  { areas on each side of an area's chart: so many fit without scrolling }
  CHART_SIDE = 8;
  KIND_INTERFACE = 'interface';
  STEP_ABOUT = 'about';
  STEP_AREA = 'area';
  STEP_DATA = 'data';
  STEP_REST = 'rest';

  { the tour links a unit or area of the map: the first link goes there, the added one to the page of the wiki }
  MAP_LINK_PATTERN = '<a\b[^>]*\bhref="(#(?:unit|area)=[^"]+)"[^>]*>[^<]*</a>';
  { put into the map page: a link to the wiki that follows what the map shows }
  MAP_HEADER_END = '</header>';
  MAP_BODY_END = '</body>';
  { in a narrow window the tools of the map go to a row of their own, so that all of them stay in sight }
  MAP_LINK = '<a id="wiki" href="' + SITE_INDEX_FILE + '" style="padding:5px 14px;border:1px solid var(--accent);border-radius:6px">Read: overview</a>' + LF +
    '<style>#wiki{margin-left:auto}@media(max-width:1100px){#wiki{order:1}.js #tools{order:2;flex-basis:100%;justify-content:flex-start}}</style>' + LF;
  MAP_SCRIPT =
    '(function(){' + LF +
    '  // the link to the wiki page of what the address names' + LF +
    '  var links=JSON.parse(document.getElementById("wiki-links").textContent),a=document.getElementById("wiki");' + LF +
    '  function plain(s){try{return decodeURIComponent(s);}catch(e){return s;}}' + LF +
    '  function show(){' + LF +
    '    var p=location.hash.slice(1).split("&").map(plain),c=links[p.join("&")],x=c||links[p[0]],k=c&&p[1]?"class":p[0].split("=")[0];' + LF +
    '    a.href=x||"' + SITE_INDEX_FILE + '";a.textContent="Read: "+(x?"this "+k:"overview");' + LF +
    '  }' + LF +
    '  window.addEventListener("hashchange",show);show();' + LF +
    '})();' + LF;

function Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= IntToStr(pCount) + ' ' + (if pCount = 1 then pOne else pMany);
end;

function Link(const pUrl, pText: string): string;
begin
  Result:= '<a href="' + HtmlEscape(pUrl) + '">' + HtmlEscape(pText) + '</a>';
end;

{ the address of a class on the map }
function ClassHash(const pUnit: TExplorerUnit; const pClass: string): string;
begin
  var Coded:= Default(TExplorerUnit);
  Coded.RelPath:= pClass;
  Result:= UnitHash(pUnit) + UnitHash(Coded).Replace('#unit=', '&class=');
end;

{ where a summary comes from, when it is not the item's own DocInsight comment }
function OriginHtml(const pSummary: TExplorerSummary): string;
begin
  case pSummary.Kind of
    eskClass: Result:= ' <span class="mk">(from class ' + HtmlEscape(pSummary.Source) + ')</span>';
    eskHeader: Result:= ' <span class="mk">(header comment)</span>';
  else
    Result:= '';
  end;
end;

{ ---------- the model and the site pages ---------- }

constructor TExplorerWiki.Create(const pModel: TExplorerModel);
begin
  inherited Create;
  FModel:= pModel;
  FUnitOfFile:= TDictionary<string, Integer>.Create;
  for var U:= 0 to High(FModel.Units) do
    FUnitOfFile.AddOrSetValue(FModel.Units[U].Path.ToLower, U);
  SetLength(FUses, Length(FModel.Areas), Length(FModel.Areas));
  for var L in FModel.Links do
  begin
    var Source:= FModel.Units[L.FromUnit].Area;  // dl:ok index-possibly-out-of-range@db2e -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
    var Target:= FModel.Units[L.ToUnit].Area;
    if Source <> Target then
      Inc(FUses[Source][Target], L.UsesCount);
  end;
  var Taken:= TDictionary<string, Boolean>.Create;
  try
    for var A in FModel.Areas do
    begin
      var Base:= if A.Id = ROOT_AREA then ROOT_SLUG else SiteSlug(A.Id);
      var Slug:= Base;
      var N:= 1;
      while not Taken.TryAdd(Slug.ToLower, True) do
      begin
        Inc(N);
        Slug:= Base + '-' + IntToStr(N);
      end;
      FAreaUrls:= FAreaUrls + [SITE_AREAS_DIR + '/' + Slug + '.html'];
    end;
  finally
    Taken.Free;
  end;
end;

destructor TExplorerWiki.Destroy;
begin
  FUnitOfFile.Free;
  inherited Destroy;
end;

procedure TExplorerWiki.Prepare(pModel: TSiteModel);
begin
  FSite:= pModel;
  FUnitPages:= nil;
  SetLength(FUnitPages, Length(FModel.Units));
  for var P in pModel.Pages do
    if P.PageKind = spkUnit then
    begin
      var U:= UnitOf(P);  // dl:ok index-possibly-out-of-range@d594 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
      if (U <> EXPLORER_NONE) and (FUnitPages[U] = nil) then
        FUnitPages[U]:= P;
    end;
end;

function TExplorerWiki.UnitOf(pPage: TSitePage): Integer;
begin
  if not FUnitOfFile.TryGetValue(pPage.FileName.ToLower, Result) then
    Result:= EXPLORER_NONE;
end;

function TExplorerWiki.ClassPage(pUnit: Integer; const pClass: string): TSitePage;
begin
  Result:= if FUnitPages[pUnit] <> nil then FSite.Find(FUnitPages[pUnit].QName + '.' + pClass) else nil;  // dl:ok index-possibly-out-of-range@e468 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
end;

function TExplorerWiki.ClassCount(const pArea: TExplorerArea; const pKind: string): Integer;
begin
  Result:= 0;
  for var U in pArea.Units do
    for var C in FModel.Units[U].Classes do
      if C.Kind = pKind then
        Inc(Result);
end;

{ a unit whose page was cut by a page limit is plain text }
function TExplorerWiki.UnitLink(pUnit: Integer; const pPrefix: string): string;
begin
  var Page:= FUnitPages[pUnit];  // dl:ok index-possibly-out-of-range@b257 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
  Result:= if Page <> nil then Link(pPrefix + Page.Url, FModel.Units[pUnit].Name) else HtmlEscape(FModel.Units[pUnit].Name);
end;

function TExplorerWiki.AreaLink(pArea: Integer; const pPrefix: string): string;
begin
  Result:= Link(pPrefix + FAreaUrls[pArea], FModel.Areas[pArea].Name);  // dl:ok index-possibly-out-of-range@4bbd -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
end;

{ a tour link that shows the name of a class or routine goes to that, not only to its unit }
function TExplorerWiki.TourUrl(const pLink: TExplorerTourLink): string;
begin
  if pLink.Target = extArea then
    Exit(FAreaUrls[pLink.Index]);
  var Page:= FUnitPages[pLink.Index];
  if Page = nil then
    Exit('');
  Result:= if SameText(pLink.Text, FModel.Units[pLink.Index].Name) then '' else FSite.Resolve(pLink.Text, Page.QName);
  if Result = '' then
    Result:= Page.Url;
end;

{ ---------- an area ---------- }

function TExplorerWiki.UsesBetween(pArea, pOther: Integer; pUsers: Boolean): Integer;
begin
  Result:= if pUsers then FUses[pOther][pArea] else FUses[pArea][pOther];  // dl:ok index-possibly-out-of-range@8c1e -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
end;

{ the areas that use this one, or that it uses; most uses entries first }
function TExplorerWiki.Neighbours(pArea: Integer; pUsers: Boolean): TArray<Integer>;
begin
  Result:= [];
  for var Other:= 0 to High(FModel.Areas) do
  begin
    var Count:= UsesBetween(pArea, Other, pUsers);
    if Count > 0 then
    begin
      var At:= Length(Result);
      while (At > 0) and (UsesBetween(pArea, Result[At - 1], pUsers) < Count) do
        Dec(At);
      Insert(Other, Result, At);
    end;
  end;
end;

function TExplorerWiki.NeighbourLine(pArea: Integer; pUsers: Boolean): string;
begin
  var Items: TArray<string>:= [];
  for var Other in Neighbours(pArea, pUsers) do
    Items:= Items + [AreaLink(Other, UP) + ' (' + IntToStr(UsesBetween(pArea, Other, pUsers)) + ')'];
  Result:= if Items = nil then '' else '<p class="rel"><span class="doc-label">' + (if pUsers then 'used by' else 'uses') + '</span> ' +
    string.Join(', ', Items) + '</p>' + LF;
end;

function TExplorerWiki.AreaChart(pArea: Integer): TSiteChart;

  function Node(pOther: Integer; pUsers: Boolean): TSiteChartNode;
  begin
    Result:= Default(TSiteChartNode);
    Result.Caption:= FModel.Areas[pOther].Name;
    Result.Url:= UP + FAreaUrls[pOther];  // dl:ok index-possibly-out-of-range@eb28 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
    Result.Tip:= Counted(UsesBetween(pArea, pOther, pUsers), 'uses entry', 'uses entries');
  end;

begin
  Result:= Default(TSiteChart);
  Result.Focus.Caption:= FModel.Areas[pArea].Name;
  Result.Focus.Url:= UP + SITE_MAP_FILE + AreaHash(FModel.Areas[pArea]);
  Result.Focus.Tip:= 'show on the map';
  Result.LeftTitle:= 'used by';
  Result.RightTitle:= 'uses';
  for var Other in Copy(Neighbours(pArea, True), 0, CHART_SIDE) do
    Result.Left:= Result.Left + [Node(Other, True)];
  for var Other in Copy(Neighbours(pArea, False), 0, CHART_SIDE) do
    Result.Right:= Result.Right + [Node(Other, False)];
end;

{ the tour step that stops at the area, counted from 1; 0 = none }
function TExplorerWiki.TourStepOf(pArea: Integer): Integer;
begin
  for var S:= 0 to High(FModel.Tour) do
    if FModel.Tour[S].Kind = STEP_AREA then
      for var L in FModel.Tour[S].Links do
        if (L.Target = extArea) and (L.Index = pArea) then
          Exit(S + 1);
  Result:= 0;
end;

function TExplorerWiki.ClassesHtml(pUnit: Integer): string;
begin
  var Items: TArray<string>:= [];
  var Classes:= FModel.Units[pUnit].Classes;
  for var C in Classes do
    if Length(Items) < CLASSES_SHOWN then
    begin
      var Page:= ClassPage(pUnit, C.Name);
      Items:= Items + [if Page <> nil then Link(UP + Page.Url, C.Name) else HtmlEscape(C.Name)];
    end;
  if Length(Classes) > CLASSES_SHOWN then
    Items:= Items + [IntToStr(Length(Classes) - CLASSES_SHOWN) + ' more'];
  Result:= if Items = nil then '' else '<p class="rel"><span class="doc-label">classes</span> ' + string.Join(', ', Items) + '</p>' + LF;
end;

function TExplorerWiki.UnitHtml(pUnit: Integer): string;
begin
  var U:= FModel.Units[pUnit];
  Result:= '<section class="unit"><h3>' + UnitLink(pUnit, UP) + ' <span class="mk">used by ' + Counted(U.Users, 'unit', 'units') + '</span>' +
    (if U.Path <> '' then ' <a class="src" href="' + RowHref(U.Path, U.Line) + '">' + HtmlEscape(ExtractFileName(U.Path)) + '</a>' else '') + '</h3>' + LF;
  if U.Summary.Kind <> eskNone then
    Result:= Result + '<p>' + HtmlEscape(U.Summary.Text) + OriginHtml(U.Summary) + '</p>' + LF;
  Result:= Result + ClassesHtml(pUnit) + '</section>' + LF;
end;

function TExplorerWiki.AreaPage(pArea: Integer): TSiteWikiPage;
begin
  var A:= FModel.Areas[pArea];
  Result:= Default(TSiteWikiPage);
  Result.Url:= FAreaUrls[pArea];  // dl:ok index-possibly-out-of-range@5dd2 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
  Result.Title:= A.Name + ' -- area of ' + FModel.Project;
  Result.SearchName:= A.Name;
  Result.SearchText:= Counted(Length(A.Units), 'unit', 'units');
  Result.Header:= '  <div class="crumbs">' + Link(UP + SITE_INDEX_FILE, 'overview') + ' / area<span class="side">' +
    Link(UP + SITE_REFERENCE_FILE, 'reference') + '</span></div>' + LF + '  <h1>area <code>' + HtmlEscape(A.Name) + '</code></h1>' + LF +
    '  <div class="meta"><span><b>' + IntToStr(Length(A.Units)) + '</b> ' + (if Length(A.Units) = 1 then 'unit' else 'units') +
    '</span><span>' + Counted(ClassCount(A, 'class'), 'class', 'classes') + '</span><span>' +
    Counted(ClassCount(A, KIND_INTERFACE), 'interface', 'interfaces') + '</span></div>' + LF;
  Result.Intro:= '<p class="lead">' + HtmlEscape(A.Rule) + '</p>' + LF + '<p class="go"><a class="first" href="' + UP + SITE_MAP_FILE + AreaHash(A) +
    '">Show on the map</a>';
  var Stop:= TourStepOf(pArea);
  if Stop > 0 then
    Result.Intro:= Result.Intro + '<a href="' + UP + SITE_MAP_FILE + TourHash(Stop) + '">Step ' + IntToStr(Stop) + ' of the tour</a>';
  Result.Intro:= Result.Intro + '</p>' + LF + '<h2>The areas around it</h2>' + LF;
  Result.Chart:= AreaChart(pArea);
  Result.HasChart:= (Result.Chart.Left <> nil) or (Result.Chart.Right <> nil);
  if Result.HasChart then
    Result.Intro:= Result.Intro + '<p class="sum">The chart shows at most ' + IntToStr(CHART_SIDE) +
      ' areas on each side, those with most uses entries. The lists below it are complete; the number is the count of uses entries.</p>' + LF;
  Result.Body:= if Result.HasChart then NeighbourLine(pArea, True) + NeighbourLine(pArea, False) else '<p class="note">No other area uses it, and it uses no other area.</p>' + LF;
  Result.Body:= Result.Body + '<h2>Its units, most used first</h2>' + LF;
  for var U in A.Units do
    Result.Body:= Result.Body + UnitHtml(U);
end;

{ ---------- the overview ---------- }

{ a fact of the tour begins with the name it is about: that name becomes the link }
function TExplorerWiki.FactHtml(const pFact: string; const pLinks: TArray<TExplorerTourLink>; var pShown: TArray<Boolean>): string;
begin
  var Colon:= pFact.IndexOf(': ');
  var Head:= if Colon > 0 then pFact.Substring(0, Colon) else '';
  for var L:= 0 to High(pLinks) do  // dl:ok index-possibly-out-of-range@3e68 -- a position of the model: links, areas and pages are positions in its arrays, and the lookups here have one entry for each unit or area
    if (Head = pLinks[L].Text) or Head.EndsWith(' ' + pLinks[L].Text) then
    begin
      var Url:= TourUrl(pLinks[L]);
      if Url = '' then
        Break;
      pShown[L]:= True;
      Exit(HtmlEscape(Head.Substring(0, Head.Length - pLinks[L].Text.Length)) + Link(Url, pLinks[L].Text) + HtmlEscape(pFact.Substring(Colon)));
    end;
  Result:= HtmlEscape(pFact);
end;

{ the fact about a table, with links to the units that read or write it; the names the fact may end with become the links }
function TExplorerWiki.TableHtml(const pFact: string; const pTable: TExplorerTable): string;
begin
  var Names: TArray<string>:= [];
  var Links: TArray<string>:= [];
  for var U in pTable.Units do
  begin
    Names:= Names + [FModel.Units[U].Name];
    Links:= Links + [UnitLink(U, '')];
  end;
  if Links = nil then
    Exit(HtmlEscape(pFact));
  var Ending:= string.Join(', ', Names) + '.';
  Result:= (if pFact.EndsWith(Ending) then HtmlEscape(pFact.Substring(0, pFact.Length - Ending.Length)) else HtmlEscape(pFact) + ' Units with most of them: ') +
    string.Join(', ', Links) + '.';
end;

function TExplorerWiki.StepHtml(pStep: Integer): string;
begin
  var Step:= FModel.Tour[pStep];
  Result:= '<h2>' + HtmlEscape(Step.Title) + ' <a class="src" href="' + SITE_MAP_FILE + TourHash(pStep + 1) + '">step ' + IntToStr(pStep + 1) +
    ' of the tour</a></h2>' + LF + '<p class="why">' + HtmlEscape(Step.Why) + '</p>' + LF;
  var Shown: TArray<Boolean>;
  SetLength(Shown, Length(Step.Links));
  if Step.Facts <> nil then
  begin
    Result:= Result + '<ul class="facts">' + LF;
    for var F:= 0 to High(Step.Facts) do
      Result:= Result + '<li>' + (if (Step.Kind = STEP_DATA) and (F < Length(FModel.Facts.Tables)) then
        TableHtml(Step.Facts[F], FModel.Facts.Tables[F]) else FactHtml(Step.Facts[F], Step.Links, Shown)) + '</li>' + LF;
    Result:= Result + '</ul>' + LF;
  end;
  var Rest: TArray<string>:= [];
  for var L:= 0 to High(Step.Links) do
    if not Shown[L] then
    begin
      var Url:= TourUrl(Step.Links[L]);
      if Url <> '' then
        Rest:= Rest + [Link(Url, Step.Links[L].Text)];
    end;
  if Rest <> nil then
    Result:= Result + '<p class="rel"><span class="doc-label">read</span> ' + string.Join(', ', Rest) + '</p>' + LF;
end;

{ the areas in the order of the tour }
function TExplorerWiki.OrderHtml: string;
begin
  Result:= '';
  for var Step in FModel.Tour do
    if Step.Kind = STEP_AREA then
      for var L in Step.Links do
        if L.Target = extArea then
        begin
          Result:= Result + '<li>' + AreaLink(L.Index, '') + ' <span class="sum">' + HtmlEscape(Step.Why) + '</span></li>' + LF;
          Break;
        end;
  if Result <> '' then
    Result:= '<h2>An order to read the areas in</h2>' + LF + '<ol class="order">' + LF + Result + '</ol>' + LF;
end;

function TExplorerWiki.AreasTable: string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<h2>All areas</h2>' + LF + '<table class="areas">' + LF +
      '<tr><th>Area</th><th class="num">Units</th><th class="num">Used by areas</th><th class="more">Its most used units</th></tr>' + LF);
    for var A:= 0 to High(FModel.Areas) do
    begin
      var Most: TArray<string>:= [];
      for var U in FModel.Areas[A].Units do
        if Length(Most) < TABLE_UNITS then
          Most:= Most + [UnitLink(U, '')];
      SB.Append('<tr><td>').Append(AreaLink(A, '')).Append('</td><td class="num">').Append(Length(FModel.Areas[A].Units))
        .Append('</td><td class="num">').Append(Length(Neighbours(A, True))).Append('</td><td class="more">').Append(string.Join(', ', Most))
        .Append('</td></tr>' + LF);
    end;
    Result:= SB.Append('</table>' + LF).ToString;
  finally
    SB.Free;
  end;
end;

function TExplorerWiki.OverviewPage: TSiteWikiPage;
begin
  var Facts:= FModel.Facts;
  var Classes:= 0;
  var Interfaces:= 0;
  for var A in FModel.Areas do
  begin
    Inc(Classes, ClassCount(A, 'class'));
    Inc(Interfaces, ClassCount(A, KIND_INTERFACE));
  end;
  Result:= Default(TSiteWikiPage);
  Result.Url:= SITE_INDEX_FILE;
  Result.Title:= FModel.Project + ' -- overview';
  Result.HasSearch:= True;
  Result.Header:= '  <div class="crumbs">overview<span class="side">' + Link(SITE_MAP_FILE, 'map') + Link(SITE_REFERENCE_FILE, 'reference') +
    '</span></div>' + LF + '  <h1>' + HtmlEscape(if Facts.ReadmeTitle <> '' then Facts.ReadmeTitle else FModel.Project) + '</h1>' + LF +
    '  <div class="meta"><span>' + Counted(Length(FModel.Areas), 'area', 'areas') + '</span><span>' + Counted(Length(FModel.Units), 'unit', 'units') +
    '</span><span>' + Counted(Classes, 'class', 'classes') + '</span><span>' + Counted(Interfaces, KIND_INTERFACE, 'interfaces') + '</span>' +
    (if Facts.FormCount > 0 then '<span>' + Counted(Facts.FormCount, 'form', 'forms') + '</span>' else '') + '</div>' + LF;
  if Facts.ReadmeText <> '' then
    Result.Intro:= '<p class="lead">' + HtmlEscape(Facts.ReadmeText) + ' <span class="mk">(' + HtmlEscape(Facts.ReadmeFile) + ')</span></p>' + LF;
  Result.Intro:= Result.Intro + '<p class="go">' + (if FModel.Tour <> nil then '<a class="first" href="' + SITE_MAP_FILE + TourHash(1) + '">Take the tour (' +
    Counted(Length(FModel.Tour), 'step', 'steps') + ')</a>' else '') + Link(SITE_MAP_FILE, 'Open the map') +
    Link(SITE_REFERENCE_FILE, 'All units and classes') + '</p>' + LF;
  { the sentences of the tour; its first step is the header above, its last one the table of areas }
  for var S:= 0 to High(FModel.Tour) do
  begin
    if (FModel.Tour[S].Kind <> STEP_ABOUT) and (FModel.Tour[S].Kind <> STEP_AREA) and (FModel.Tour[S].Kind <> STEP_REST) then
      Result.Body:= Result.Body + StepHtml(S);
    if (FModel.Tour[S].Kind = STEP_AREA) and (FModel.Tour[S - 1].Kind <> STEP_AREA) then
      Result.Body:= Result.Body + OrderHtml;
  end;
  Result.Body:= Result.Body + AreasTable;
  if FModel.LeftOut > 0 then
    Result.Body:= Result.Body + '<p class="note">' + Counted(FModel.LeftOut, 'unit', 'units') +
      ' of the index left out of the areas and the map: library code, or not named in the project file. The reference lists them.</p>' + LF;
end;

{ ---------- the map ---------- }

{ the tour with a second link behind each link: the page of the wiki }
function TExplorerWiki.LinkedTour: string;
begin
  var Urls:= TDictionary<string, string>.Create;
  try
    for var U:= 0 to High(FModel.Units) do
      if FUnitPages[U] <> nil then
        Urls.AddOrSetValue(UnitHash(FModel.Units[U]), FUnitPages[U].Url);
    for var A:= 0 to High(FModel.Areas) do
      Urls.AddOrSetValue(AreaHash(FModel.Areas[A]), FAreaUrls[A]);
    Result:= TourHtml(FModel);
    var Found:= TRegEx.Matches(Result, MAP_LINK_PATTERN);
    for var M:= Found.Count - 1 downto 0 do  { from the end: the places before it stay right }
    begin
      var Url: string;
      if Urls.TryGetValue(Found[M].Groups[1].Value, Url) then
        Result:= Result.Insert(Found[M].Index + Found[M].Length - 1, ' (<a class="read" href="' + HtmlEscape(Url) + '">read</a>)');
    end;
  finally
    Urls.Free;
  end;
end;

{ 'unit=<id>', 'unit=<id>&class=<name>' and 'area=<id>' with their pages }
function TExplorerWiki.LinkData: string;
begin
  var Obj:= TJSONObject.Create;
  try
    for var A:= 0 to High(FModel.Areas) do
      Obj.AddPair('area=' + FModel.Areas[A].Id, FAreaUrls[A]);
    for var U:= 0 to High(FModel.Units) do
      if FUnitPages[U] <> nil then
      begin
        Obj.AddPair('unit=' + FModel.Units[U].RelPath, FUnitPages[U].Url);
        for var C in FModel.Units[U].Classes do
        begin
          var Page:= ClassPage(U, C.Name);
          if Page <> nil then
            Obj.AddPair('unit=' + FModel.Units[U].RelPath + '&class=' + C.Name, Page.Url);
        end;
      end;
    Result:= Obj.ToJSON([TJSONAncestor.TJSONOutputOption.EncodeBelow32, TJSONAncestor.TJSONOutputOption.EncodeAbove127]).Replace('<', '\u003c');
  finally
    Obj.Free;
  end;
end;

function TExplorerWiki.MapPage: TSiteWikiPage;
begin
  Result:= Default(TSiteWikiPage);
  Result.Url:= SITE_MAP_FILE;
  Result.Document:= ExplorerPageHtml(FModel, LinkedTour);
  Result.Document:= Result.Document.Insert(Result.Document.IndexOf(MAP_HEADER_END), MAP_LINK);
  Result.Document:= Result.Document.Insert(Result.Document.LastIndexOf(MAP_BODY_END), '<script type="application/json" id="wiki-links">' + LinkData +
    '</script>' + LF + '<script>' + LF + MAP_SCRIPT + '</script>' + LF);
end;

{ ---------- what the generator asks for ---------- }

function TExplorerWiki.Pages: TArray<TSiteWikiPage>;
begin
  Result:= [OverviewPage, MapPage];
  for var A:= 0 to High(FModel.Areas) do
    Result:= Result + [AreaPage(A)];
end;

function TExplorerWiki.Trail(pPage: TSitePage): string;
begin
  var U:= UnitOf(pPage);
  Result:= Link(UP + SITE_INDEX_FILE, 'overview') + ' / ' +
    (if U <> EXPLORER_NONE then AreaLink(FModel.Units[U].Area, UP) else Link(UP + SITE_REFERENCE_FILE, 'reference'));
end;

function TExplorerWiki.SideLinks(pPage: TSitePage): string;
begin
  Result:= Link(UP + SITE_REFERENCE_FILE, 'reference');
  var U:= UnitOf(pPage);
  if U = EXPLORER_NONE then
    Exit;
  var Hash:= UnitHash(FModel.Units[U]);
  for var C in FModel.Units[U].Classes do
    if (pPage.PageKind = spkType) and (ClassPage(U, C.Name) = pPage) then
      Hash:= ClassHash(FModel.Units[U], C.Name);
  Result:= Link(UP + SITE_MAP_FILE + Hash, 'show on the map') + Result;
end;

function TExplorerWiki.Lead(pPage: TSitePage): string;
begin
  Result:= '';
  var U:= UnitOf(pPage);
  if (U = EXPLORER_NONE) or (pPage.PageKind <> spkUnit) or (pPage.Doc.Summary <> '') then
    Exit;
  var Summary:= FModel.Units[U].Summary;
  if Summary.Kind <> eskNone then
    Result:= '<p class="lead">' + HtmlEscape(Summary.Text) + OriginHtml(Summary) + '</p>' + LF;
end;

end.
