unit DRagLint.Site.Generator;

{ drag-lint 1.60 -- lane SITE (G-77 S3, PLAN-160 item 3): the API reference site generator behind the `site` verb.

  Output (static files, no server, opens offline from file://):
    index.html          the hub: unit / class tree
    units\<unit>.html   one page per unit: DocInsight text, uses / used-by chart, uses, used by, interface declarations
    types\<type>.html   one page per class / interface: DocInsight text, ancestors / descendants chart, members
    site.css, viewer.js the shared chart viewer v1 (DRagLint.Charts.Viewer) plus the site's own styles
    search.js           the search field of every page (DRagLint.Site.SearchScript)
    search-data\*.js    what it searches (DRagLint.Site.Search)
    search-index.json   the list of all pages and members as plain JSON, for tools
    .drag-lint-site     the marker that lets a later run replace this folder's generated files

  Determinism: the model is read in text order (DRagLint.Site.Model), the DOT text is built in that order and laid
  out once per page; no page holds a time, a path of the run or a random id. The same index gives the same bytes.

  2.1: with TSiteOptions.Wiki the site becomes a wiki: index.html is an overview, the hub moves to reference.html, and
  map.html and areas\<area>.html join them (DRagLint.Site.Wiki). Without it every byte is as before.

  2.9: with TSiteOptions.GuidesDir the Markdown guides of the project join as guides\<name>.html (DRagLint.Site.Guides). }

interface

uses
  System.SysUtils, DRagLint.Site.OtherSets, DRagLint.Site.Wiki;  // dl:ok uses-global-census@9f30 -- names of files, versions and limits that their own unit owns; nothing to move

const
  /// <summary>The marker file a generated site folder holds.</summary>
  SITE_MARKER = '.drag-lint-site';

type
  /// <summary>A site run was refused or failed.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.RemoveFile (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.LayOutCharts (DRagLint.Site.Generator.pas)</para>
  /// <para>Used in units: DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ESiteError = class(Exception);
  /// <summary>The output folder holds files and no site marker: nothing is written or removed.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Explorer.WriteWiki (DRagLint.CLI.Explorer.pas) ?, DRagLint.CLI.Site.Execute (DRagLint.CLI.Site.pas) ?, DRagLint.Site.Generator.TSiteRun.PrepareOutDir (DRagLint.Site.Generator.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Explorer, DRagLint.CLI.Site, DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ESiteOutDir = class(ESiteError);

  /// <summary>What to generate.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Generator.pas) ?, DRagLint.CLI.Explorer.WriteWiki (DRagLint.CLI.Explorer.pas), DRagLint.CLI.Site.Execute (DRagLint.CLI.Site.pas), DRagLint.Site.Generator.HubHtml (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.Create (DRagLint.Site.Generator.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.Explorer, DRagLint.CLI.Site, DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteOptions = record
    /// <summary>The project index, full path.</summary>
    DbPath: string;
    /// <summary>The output folder, full path; created when missing.</summary>
    OutDir: string;
    /// <summary>The resolved dot.exe.</summary>
    DotExe: string;
    /// <summary>At most this many pages; 0 = all.</summary>
    MaxPages: Integer;
    /// <summary>The engine version the hub names.</summary>
    EngineVersion: string;
    /// <summary>True lays out every chart again; False (the default) reuses the SVG a previous run embedded in the
    /// same page when the chart's DOT text is unchanged.</summary>
    Full: Boolean;
    /// <summary>The pages and links that turn the site into a wiki; nil (the default) writes the plain site. Not owned.</summary>
    Wiki: TSiteWiki;
    /// <summary>True: also a page with the highlighted source text of each unit.</summary>
    Source: Boolean;
    /// <summary>The folder with the Markdown guides of the project, full path; '' = none.</summary>
    GuidesDir: string;
    /// <summary>The sites of other projects a name without a page may lead to; none = no such link.</summary>
    Links: TArray<TSiteLinkSpec>;
    /// <summary>True: a unit or type of RAD Studio links to its help.</summary>
    RtlHelp: Boolean;
    /// <summary>The library indexes that say which unit declares a name; read only with Links or RtlHelp.</summary>
    LibraryDbs: TArray<string>;
    /// <summary>True: each routine with a body says when and by whom it was last changed.</summary>
    History: Boolean;
    /// <summary>With History: letters for the people.</summary>
    HideNames: Boolean;
  end;

  /// <summary>What a run wrote.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.GenerateSite (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.Execute (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.WriteSource (DRagLint.Site.Generator.pas) ?, DRagLint.Site.Generator.TSiteRun.WriteWiki (DRagLint.Site.Generator.pas) ?</para>
  /// <para>Used in units: DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteResult = record
    /// <summary>Pages written (unit pages + type pages).</summary>
    Pages: Integer;
    /// <summary>With History: what was read of it and what could not be.</summary>
    HistoryNotes: TArray<string>;
    /// <summary>Source pages; not part of Pages, but counted in Written and Unchanged.</summary>
    SourcePages: Integer;
    /// <summary>Unit pages written.</summary>
    UnitPages: Integer;
    /// <summary>Class / interface pages written.</summary>
    TypePages: Integer;
    /// <summary>Pages the index holds (before --max-pages).</summary>
    TotalPages: Integer;
    /// <summary>Charts embedded (one per unit page, two per type page).</summary>
    Charts: Integer;
    /// <summary>Pages whose file was written because it was new or its bytes changed.</summary>
    Written: Integer;
    /// <summary>Pages whose file already held exactly the new bytes, left untouched (write time kept).</summary>
    Unchanged: Integer;
    /// <summary>Files removed from the page folders because no page of this run owns them.</summary>
    Removed: Integer;
    /// <summary>Charts laid out by dot.exe in this run.</summary>
    LaidOut: Integer;
    /// <summary>Charts whose SVG was taken from the previous page because their DOT text was unchanged.</summary>
    Reused: Integer;
    /// <summary>Pages of TSiteOptions.Wiki; not in Pages, but in Written and Unchanged.</summary>
    WikiPages: Integer;
    /// <summary>Guide pages; not in Pages or WikiPages, but in Written and Unchanged.</summary>
    GuidePages: Integer;
    /// <summary>The links of the guides that lead nowhere (TSiteGuides.Problems).</summary>
    GuideProblems: TArray<string>;
    /// <summary>Names without a link to another set because a unit in their scope is in no index.</summary>
    MissedLinks: Integer;
    /// <summary>Those units, sorted.</summary>
    UnknownUnits: TArray<string>;
  end;

/// <summary>Generates the API reference site of one project index.</summary>
/// <param name="pOptions">What to generate.</param>
/// <returns>The counts written.</returns>
/// <exception cref="ESiteOutDir">pOptions.OutDir holds files but no SITE_MARKER, or a plain site with other files where the
/// pages of pOptions.Wiki go (nothing is touched).</exception>
/// <exception cref="ESiteGuides">pOptions.GuidesDir is missing or holds no guide (nothing is touched).</exception>
/// <exception cref="ESiteLinks">One of pOptions.Links cannot be read (nothing is touched).</exception>
/// <exception cref="ESiteError">A chart could not be laid out (dot failed).</exception>
/// <remarks>
/// A folder that holds SITE_MARKER is a previous site: it is regenerated INCREMENTALLY (1.61, G-77 S4) -- every page
/// is rendered from the index, but a file is written only when its bytes differ from the file already there, a chart
/// is laid out only when its DOT text differs from the one the old page embedded (unless pOptions.Full), and a file
/// in units\ or types\ that no page of this run owns is removed. Anything outside units\, types\ and the top-level
/// generated files is left alone. So an edit of one unit rewrites that unit's pages and the pages that show a fact
/// of it (callers, call-site lines, held-by), nothing else. The index is opened read-only. Charts are laid out by up
/// to four dot.exe processes at once; everything else is sequential. Same index, same engine: byte-identical files,
/// whether written fresh or incrementally.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.WriteWiki (DRagLint.CLI.Explorer.pas), DRagLint.CLI.Site.Execute (DRagLint.CLI.Site.pas)</para>
/// <para>Calls: DRagLint.Site.Generator.TSiteRun.Create, DRagLint.Site.Generator.TSiteRun.Execute</para>
/// <para>Returns: Run.Execute</para>
/// <seealso cref="DRagLint.Site.Generator.TSiteRun.Create"/>
/// <seealso cref="DRagLint.Site.Generator.TSiteRun.Execute"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenerateSite(const pOptions: TSiteOptions): TSiteResult;

implementation

uses
  DRagLint.Core.DirWalk,
  DRagLint.Site.History,
  Winapi.Windows, System.Classes, System.IOUtils, System.RegularExpressions, System.Generics.Collections, System.Hash,
  DRagLint.Charts.Viewer, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Site.Model, DRagLint.Site.SourcePages, DRagLint.Site.Chart, DRagLint.Site.Search, DRagLint.Site.SearchScript, DRagLint.Site.Guides, DRagLint.Site.BaseMembers;  // dl:ok uses-global-census@86c8 -- REVIEWED 2026-12-25: the generator takes consts of the model, the viewer, the source pages and the search; the units own them

const
  LF = #10;
  UP = '../';
  CSS_FILE = 'site.css';
  VIEWER_FILE = 'viewer.js';
  { a site before 2.8 had it }
  OLD_INDEX_JS = 'search-index.js';
  INDEX_JSON = 'search-index.json';
  MARKER_TEXT = 'drag-lint site 1 -- this folder is generated by `drag-lint site`; a later run replaces its files.';
  { the start of this text tells a wiki from a plain site: only a wiki owns areas\, map.html and reference.html }
  WIKI_MARKER = 'drag-lint site 1, wiki -- ';
  WIKI_MARKER_TEXT = WIKI_MARKER + 'this folder is generated by `drag-lint explorer --wiki`; a later run replaces its files.';
  { the marker of a site with source pages ends with this line: only such a site owns source\ }
  SOURCE_MARKER = 'with source pages';
  { a line before that one: only such a site owns guides\ }
  GUIDES_MARKER = 'with guide pages';
  CHART_WORKERS = 4;
  SUMMARY_CHARS = 140;
  { a chart's stage carries the hash of its DOT text and the engine version that drew it (REVFIX-161: the same DOT
    drawn by another engine may render differently); the end comment makes the SVG recoverable by the next run }
  STAGE_OPEN = '<div class="stage" data-dot="%s" data-engine="%s">';
  { the viewer script looks for it }
  TAB_BAR = '<nav id="dl-tabs" class="tabs" hidden></nav>' + LF;
  STAGE_CLOSE = '</div><!--/stage-->';
  STAGE_PATTERN = '(?s)<div class="stage" data-dot="([0-9a-f]+)" data-engine="([^"]*)">(.*?)</div><!--/stage-->';
  DOT_HASH_CHARS = 16;
  CHART_MAIN = 0;          { a page's uses / inheritance chart }
  CHART_COLLABORATION = 1; { a type page's has-a chart }

  SITE_CSS =
    '  main.site{display:block;}' + LF +
    '  main.site,.crumbs{overflow-wrap:anywhere;}' + LF +
    '  .site h2{font-size:16px;margin:22px 0 8px;border-bottom:1px solid var(--line);padding-bottom:4px;}' + LF +
    '  .site .stage{flex:none;margin:8px 0;}' + LF +
    '  .site .zview{flex:none;height:56vh;}' + LF +
    '  .zbar button[data-zoom="recentre"]{display:none;}' + LF +
    '  a{color:var(--accent);}' + LF +
    '  .crumbs{font:12.5px var(--mono);color:var(--muted);}' + LF +
    '  .member{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:8px 14px;margin:8px 0;}' + LF +
    '  .member h3{margin:0;font-size:14.5px;font-weight:600;}' + LF +
    '  .mk,.vis,.src{font:12px var(--mono);color:var(--muted);}' + LF +
    '  pre.decl{margin:6px 0;font:13px/1.45 var(--mono);white-space:pre-wrap;}' + LF +
    '  .doc{font-size:14px;}' + LF +
    '  .doc p{margin:4px 0;}' + LF +
    '  .doc-label{font-weight:600;color:var(--muted);font-size:12px;text-transform:uppercase;letter-spacing:.03em;}' + LF +
    '  .doc dl{margin:6px 0;}' + LF +
    '  .doc dd{margin:2px 0 2px 18px;}' + LF +
    '  .doc-exc .doc-label,.doc-deprecated{color:var(--warn);}' + LF +
    '  .example{margin:6px 0 6px 12px;}' + LF +
    '  .example figcaption{font-size:13px;color:var(--muted);}' + LF +
    '  pre.text{font:13px/1.45 var(--mono);overflow-x:auto;tab-size:2;counter-reset:line;}' + LF +
    '  .text>span::before{counter-increment:line;content:counter(line);display:inline-block;width:5ch;margin-right:2ch;' +
    'text-align:right;color:var(--muted);user-select:none;}' + LF +
    '  .text>span:target{background:var(--line);}' + LF +
    '  .text .k{font-weight:600;}' + LF +
    '  .text .c,.text .d{color:var(--muted);}' + LF +
    '  .text .s{color:var(--warn);}' + LF +
    '  .doc-from{color:var(--muted);font-size:13px;}' + LF +
    '  .rel{font-size:14px;}' + LF +
    '  .tree,.tree ul{list-style:none;padding-left:16px;margin:2px 0;}' + LF +
    '  .tree>li{margin:3px 0;}' + LF +
    '  .sum{color:var(--muted);font-size:13px;}' + LF +
    '  .note{font-size:13px;}' + LF +
  '  ul.callers,ul.wiring-list{margin:2px 0 6px;padding-left:22px;font-size:13.5px;}' + LF +
  '  .impact{font:12.5px var(--mono);}' + LF;

  WIKI_CSS =
    '  main.wiki{padding-bottom:40px;}' + LF +
    '  .crumbs{display:flex;flex-wrap:wrap;gap:2px 6px;}' + LF +
    '  .crumbs .side{margin-left:auto;display:flex;flex-wrap:wrap;gap:2px 16px;}' + LF +
    '  .lead{font-size:16px;max-width:80ch;margin:10px 0;}' + LF +
    '  .why{max-width:80ch;margin:6px 0;}' + LF +
    '  .go{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0 16px;}' + LF +
    '  .go a{padding:5px 14px;border:1px solid var(--accent);border-radius:6px;text-decoration:none;}' + LF +
    '  .go a.first{background:var(--accent);color:var(--bg);font-weight:600;}' + LF +
    '  .wiki h2 .src{font-weight:400;margin-left:8px;}' + LF +
    '  .wiki ul.facts,.wiki ol.order{margin:6px 0;padding-left:24px;font-size:14px;}' + LF +
    '  .wiki .facts li,.wiki .order li{margin:4px 0;}' + LF +
    '  .wiki .zview{height:44vh;}' + LF +
    '  table.areas{border-collapse:collapse;width:100%;max-width:1240px;font-size:14px;}' + LF +
    '  .areas th{text-align:left;font-size:12px;color:var(--muted);font-weight:600;}' + LF +
    '  .areas th,.areas td{padding:5px 14px 5px 0;border-bottom:1px solid var(--line);vertical-align:top;}' + LF +
    '  .areas .num{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap;}' + LF +
    '  .unit{padding:10px 0;border-bottom:1px solid var(--line);font-size:14px;}' + LF +
    '  .unit h3{margin:0;font-size:15px;font-weight:600;}' + LF +
    '  .unit p{margin:3px 0;max-width:100ch;}' + LF +
    '  @media (max-width:700px){.areas .more{display:none;}}' + LF;

function OpenHref(const pFile: string; pLine: Integer): string;
begin
  Result:= RowHref(pFile, pLine);  { draglint://open?file=..&amp;line=N, already escaped for an attribute }
end;

{ the cref resolver of a text on a page: the site itself, then the other sets (nil = none) }
function ResolverFor(pModel: TSiteModel; pOthers: TSiteOtherSets; pPage: TSitePage; const pDoc: TSiteDoc): TSiteLinkResolver;
begin
  var IsInherited:= pDoc.InheritedFrom <> '';
  Result:= function(const pCref: string): string
    begin
      Result:= pModel.Resolve(pCref, pPage.UnitQName);
      if (Result = '') and Assigned(pOthers) then
        Result:= pOthers.CrefUrl(pCref, pPage, IsInherited);
    end;
end;

{ a link that leaves the site; the caption alone when there is no address }
function OutsideLink(const pUrl, pCaption: string): string;
begin
  Result:= if pUrl <> '' then '<a href="' + HtmlEscape(PrefixedUrl(UP, pUrl)) + '" rel="noopener noreferrer">' + HtmlEscape(pCaption) + '</a>'
    else '<code>' + HtmlEscape(pCaption) + '</code>';
end;

{ writes pText as UTF-8 unless the file already holds exactly those bytes (its write time is then kept); True when
  it wrote }
function WriteText(const pPath, pText: string): Boolean;
begin
  var Bytes:= TEncoding.UTF8.GetBytes(pText);
  if TFile.Exists(pPath) then
  begin
    var Old:= TFile.ReadAllBytes(pPath);
    if (Length(Old) = Length(Bytes)) and ((Length(Bytes) = 0) or CompareMem(@Old[0], @Bytes[0], Length(Bytes))) then
      Exit(False);
  end;
  TryCreateFolder(ExtractFileDir(pPath));
  TFile.WriteAllBytes(pPath, Bytes);
  Result:= True;
end;

{ the short hash a stage carries for its DOT text }
function DotHash(const pDot: string): string;
begin
  Result:= THashSHA2.GetHashString(pDot).Substring(0, DOT_HASH_CHARS).ToLowerInvariant;
end;

{ removes a folder and everything in it; an absent folder is not an error, any other failure raises }
procedure RemoveTree(const pDir: string);
begin
  try
    TDirectory.Delete(pDir, True);
  except
    on EDirectoryNotFoundException do
      if TDirectory.Exists(pDir) then  { not found yet there: the error was something else }
        raise;
  end;
end;

{ removes one file; an absent file is not an error, any other failure raises }
procedure RemoveFile(const pPath: string);
begin
  if System.SysUtils.DeleteFile(pPath) then
    Exit;
  var Err:= GetLastError;
  if (Err <> ERROR_FILE_NOT_FOUND) and (Err <> ERROR_PATH_NOT_FOUND) then
    raise ESiteError.CreateFmt('cannot replace %s: %s', [pPath, SysErrorMessage(Err)]);
end;

type
  { one run: the model, the charts, the pages }
  TSiteRun = class  // dl:ok high-response@3507 -- REVIEWED 2026-11-29 SITE: the page renderer; its response set is the HTML parts of one page (head, links, member blocks, unit / type bodies), each a small method; splitting it would only pass FModel around
  strict private
    FOpts: TSiteOptions;
    FModel: TSiteModel;
    FSvgs: TArray<TArray<string>>;
    FHashes: TArray<TArray<string>>;
    FLaidOut: Integer;
    FReused: Integer;
    FHubFile: string;
    FWikiPages: TArray<TSiteWikiPage>;
    FWasWiki: Boolean;
    FHadSource: Boolean;
    { nil without source pages }
    FSource: TSiteSourcePages;
    FHadGuides: Boolean;
    { nil without guides }
    FGuides: TSiteGuides;
    { nil without links to other sets }
    FOthers: TSiteOtherSets;
    { nil without --history }
    FHistory: TSiteHistory;
    procedure AddGuides;
    procedure AddOthers;
    function BaseUrl(pPage: TSitePage; const pBase: TSiteAncestor): string;
    function BaseLink(pPage: TSitePage; const pBase: TSiteAncestor): string;
    function UsedUnitUrl(const pUse: TSiteUse): string;
    function SourceLink(const pPath: string; pLine: Integer): string;
    function SourcePageHtml(pPage: TSitePage): string;
    procedure WriteSource(var pResult: TSiteResult);
    function MarkerText: string;
    function FileOf(const pUrl: string): string;
    function ChartsOf(pIndex: Integer; out pUrl: string): TArray<TSiteChart>;
    function WikiPageHtml(const pPage: TSiteWikiPage; pIndex: Integer): string;
    procedure WriteWiki(var pResult: TSiteResult);
    procedure RemoveWikiFiles;
    procedure WriteSearch;
    function Crumbs(pPage: TSitePage): string;
    function LinkTo(const pQName, pCaption, pPrefix: string): string;
    function CallerLink(const pQName: string): string;
    function ChartOf(pPage: TSitePage): TSiteChart;
    function CollaborationChart(pPage: TSitePage): TSiteChart;
    procedure LayOutCharts;
    function Stage(pIndex, pChart: Integer): string;
    function ExamplesHtml(const pM: TSiteMember): string;
    function FactsHtml(const pM: TSiteMember): string;
    function MemberHtml(pPage: TSitePage; const pM: TSiteMember): string;
    function LinksTo(const pQNames: TArray<string>): TArray<string>;
    function MembersHtml(pPage: TSitePage; const pHeading, pNone: string): string;
    function UnitBody(pPage: TSitePage): string;
    function DepthHtml(pPage: TSitePage; pIndex: Integer): string;
    function TypeBody(pPage: TSitePage; pIndex: Integer): string;
    function PageHtml(pPage: TSitePage; pIndex: Integer): string;
    procedure PrepareOutDir;
    function RemoveStalePages: Integer;
  public
    constructor Create(const pOpts: TSiteOptions);
    destructor Destroy; override;
    function Execute: TSiteResult;
  end;

constructor TSiteRun.Create(const pOpts: TSiteOptions);
begin
  inherited Create;
  FOpts:= pOpts;
  FModel:= TSiteModel.Create;
  FHubFile:= if pOpts.Wiki <> nil then SITE_REFERENCE_FILE else SITE_INDEX_FILE;
end;

destructor TSiteRun.Destroy;
begin
  FOthers.Free;
  FHistory.Free;
  FGuides.Free;
  FSource.Free;
  FModel.Free;
  inherited Destroy;
end;

function TSiteRun.FileOf(const pUrl: string): string;
begin
  Result:= TPath.Combine(FOpts.OutDir, pUrl.Replace('/', PathDelim));
end;

procedure TSiteRun.PrepareOutDir;
begin
  var Dir:= FOpts.OutDir;
  if not TDirectory.Exists(Dir) then
  begin
    TryCreateFolder(Dir);
    Exit;
  end;
  if Length(TDirectory.GetFileSystemEntries(Dir)) = 0 then
    Exit;
  if not TFile.Exists(TPath.Combine(Dir, SITE_MARKER)) then
    raise ESiteOutDir.CreateFmt('%s is not empty and holds no %s: give an empty or new folder (nothing was written)',
      [Dir, SITE_MARKER]);
  { a previous site: regenerated in place (Execute writes changed files only, then RemoveStalePages) }
  var Marker:= TFile.ReadAllText(TPath.Combine(Dir, SITE_MARKER));  // dl:ok taint-path-traversal@c166 -- REVIEWED 2026-12-25: the folder is the --output the user gave
  FWasWiki:= Marker.StartsWith(WIKI_MARKER);
  FHadSource:= Marker.TrimRight.EndsWith(SOURCE_MARKER);
  FHadGuides:= Marker.Contains(LF + GUIDES_MARKER + LF);
  var SourceDir:= FileOf(SITE_SOURCE_DIR);
  if FOpts.Source and not FHadSource and TDirectory.Exists(SourceDir) then
    raise ESiteOutDir.CreateFmt('%s holds a site without source pages and something else named %s: give another folder (nothing was written)',
      [Dir, SITE_SOURCE_DIR]);
  if Assigned(FGuides) and not FHadGuides and TDirectory.Exists(FileOf(SITE_GUIDES_DIR)) then
    raise ESiteOutDir.CreateFmt('%s holds a site without guides and something else named %s: give another folder (nothing was written)',
      [Dir, SITE_GUIDES_DIR]);
  if (FOpts.Wiki <> nil) and not FWasWiki then
    for var Name in [SITE_AREAS_DIR, SITE_MAP_FILE, SITE_REFERENCE_FILE] do
      if TFile.Exists(FileOf(Name)) or TDirectory.Exists(FileOf(Name)) then
        raise ESiteOutDir.CreateFmt('%s holds a plain site and something else named %s: give another folder (nothing was written)',
          [Dir, Name]);
end;

{ every file or folder in units\ and types\ that no page of this run owns; returns the number removed }
function TSiteRun.RemoveStalePages: Integer;
begin
  Result:= 0;
  var Own:= TDictionary<string, Boolean>.Create;
  try
    for var P in FModel.Pages do
      Own.AddOrSetValue(LowerCase(FileOf(P.Url)), True);
    for var W in FWikiPages do
      Own.AddOrSetValue(LowerCase(FileOf(W.Url)), True);
    var Subs: TArray<string>:= [SITE_UNITS_DIR, SITE_TYPES_DIR];
    if FOpts.Wiki <> nil then
      Subs:= Subs + [SITE_AREAS_DIR];
    if Assigned(FGuides) then
      Subs:= Subs + [SITE_GUIDES_DIR];
    if Assigned(FSource) then
    begin
      Subs:= Subs + [SITE_SOURCE_DIR];
      for var P in FModel.Pages do
        Own.AddOrSetValue(LowerCase(FileOf(FSource.UrlOf(P.FileName))), True);
    end;
    for var Sub in Subs do
    begin
      var Dir:= TPath.Combine(FOpts.OutDir, Sub);
      if not TDirectory.Exists(Dir) then
        Continue;
      for var F in TDirectory.GetFiles(Dir) do
        if not Own.ContainsKey(LowerCase(F)) then
        begin
          RemoveFile(F);
          Inc(Result);
        end;
      for var D in TDirectory.GetDirectories(Dir) do
      begin
        RemoveTree(D);
        Inc(Result);
      end;
    end;
  finally
    Own.Free;
  end;
end;

{ the first line of a marker names the kind of site, then come the guides, last the source pages }
function TSiteRun.MarkerText: string;
begin
  Result:= (if Assigned(FOpts.Wiki) then WIKI_MARKER_TEXT else MARKER_TEXT) + LF + (if Assigned(FGuides) then GUIDES_MARKER + LF else '') + (if FOpts.Source then SOURCE_MARKER + LF else '');
end;

{ a plain site that takes the place of a wiki: the files only the wiki had }
procedure TSiteRun.RemoveWikiFiles;
begin
  RemoveTree(FileOf(SITE_AREAS_DIR));
  RemoveFile(FileOf(SITE_MAP_FILE));
  RemoveFile(FileOf(SITE_REFERENCE_FILE));
end;

function PageHead(const pTitle, pPrefix: string): string;
begin
  Result:= '<!doctype html>' + LF + '<meta charset="utf-8">' + LF +
    '<meta http-equiv="Content-Security-Policy" content="form-action ''none''; base-uri ''none''">' + LF +
    '<meta name="viewport" content="width=device-width, initial-scale=1">' + LF +
    '<title>' + HtmlEscape(pTitle) + '</title>' + LF +
    '<link rel="stylesheet" href="' + pPrefix + CSS_FILE + '">' + LF;
end;

function TSiteRun.LinkTo(const pQName, pCaption, pPrefix: string): string;
begin
  var P:= FModel.Find(pQName);
  Result:= if P <> nil then '<a href="' + HtmlEscape(pPrefix + P.Url) + '">' + HtmlEscape(pCaption) + '</a>'
    else '<code>' + HtmlEscape(pCaption) + '</code>';
end;

{ the routine a call stands in, linked to its entry when it has one }
function TSiteRun.CallerLink(const pQName: string): string;
begin
  var Url:= FModel.Resolve(pQName, '');
  Result:= if Url <> '' then '<a href="' + HtmlEscape(UP + Url) + '">' + HtmlEscape(pQName) + '</a>'
    else '<code>' + HtmlEscape(pQName) + '</code>';
end;

function TSiteRun.ChartOf(pPage: TSitePage): TSiteChart;

  function Node(const pCaption, pQName, pTip: string; pDashed: Boolean; const pOutsideUrl: string = ''): TSiteChartNode;
  begin
    Result.Caption:= pCaption;
    var P:= if pQName <> '' then FModel.Find(pQName) else nil;
    Result.Url:= if P <> nil then UP + P.Url
      else if pOutsideUrl <> '' then PrefixedUrl(UP, pOutsideUrl)
      else '';
    Result.Tip:= pTip;
    Result.Dashed:= pDashed;
    Result.Outside:= pQName = '';
  end;

  { an ancestor's tooltip: its kind when the index knows it ('?' = unknown), the written name when it is qualified,
    then the outside-project note; no prefix when neither is known }
  function AncestorTip(const pA: TSiteAncestor): string;
  begin
    Result:= if (pA.Kind <> '') and (pA.Kind <> '?') then pA.Kind else '';
    if pA.QName <> '' then
      Exit;
    if pA.Name.Contains('.') then
      Result:= (Result + ' ' + pA.Name).Trim;
    Result:= (Result + ' (outside the project)').Trim;
  end;

begin
  Result:= Default(TSiteChart);
  Result.Focus.Caption:= pPage.QName;
  Result.Focus.Url:= OpenHref(pPage.FileName, pPage.Line).Replace('&amp;', '&');
  Result.Focus.Tip:= 'open ' + ExtractFileName(pPage.FileName) + ':' + IntToStr(pPage.Line) + ' in the IDE';
  if pPage.PageKind = spkUnit then
  begin
    Result.LeftTitle:= 'used by';
    Result.RightTitle:= 'uses (dashed = implementation)';
    for var Q in pPage.UsedBy do
      Result.Left:= Result.Left + [Node(Q, Q, Q + ' uses ' + pPage.QName, False)];
    for var U in pPage.UsesList do
      Result.Right:= Result.Right + [Node(U.UnitName, U.TargetQName, Format('%s uses, line %d%s',
        [U.Section, U.Line, if U.TargetQName = '' then ' (outside the project)' else '']),
        SameText(U.Section, 'implementation'), UsedUnitUrl(U))];
  end
  else
  begin
    Result.LeftTitle:= 'inherits from / implements';
    Result.RightTitle:= 'inherited by';
    Result.BackArrows:= True;
    for var A in pPage.Ancestors do
      Result.Left:= Result.Left + [Node(if A.QName <> '' then A.QName else A.Name, A.QName, AncestorTip(A), False, BaseUrl(pPage, A))];
    for var Q in pPage.Descendants do
      Result.Right:= Result.Right + [Node(Q, Q, Q + ' inherits from ' + pPage.QName, False)];
  end;
end;

{ the has-a chart of a type page: the kept types that hold it on the left, the types it holds on the right }
function TSiteRun.CollaborationChart(pPage: TSitePage): TSiteChart;

  function Node(const pQName, pTip: string): TSiteChartNode;
  begin
    Result.Caption:= pQName;
    var P:= FModel.Find(pQName);
    Result.Url:= if P <> nil then UP + P.Url else '';
    Result.Tip:= pTip;
    Result.Dashed:= False;
    Result.Outside:= False;
  end;

begin
  Result:= Default(TSiteChart);
  Result.Focus.Caption:= pPage.QName;
  Result.Focus.Url:= OpenHref(pPage.FileName, pPage.Line).Replace('&amp;', '&');
  Result.Focus.Tip:= 'open ' + ExtractFileName(pPage.FileName) + ':' + IntToStr(pPage.Line) + ' in the IDE';
  Result.LeftTitle:= 'held by';
  Result.RightTitle:= 'has (field / property)';
  for var Q in pPage.HeldBy do
    Result.Left:= Result.Left + [Node(Q, Q + ' holds a ' + pPage.Name)];
  for var H in pPage.HasA do
    Result.Right:= Result.Right + [Node(H.QName, H.MemberName + ': ' + H.TypeText)];
end;

{ the SVGs a previous run of THIS engine version embedded in this page's file, by DOT hash; empty when there is none
  or Full is set. A stage another version wrote (or one without data-engine, as 1.60 wrote them) is laid out again. }
function OldStages(const pPath, pEngine: string; pFull: Boolean): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  if pFull or not TFile.Exists(pPath) then
    Exit;
  try
    var Html:= TEncoding.UTF8.GetString(TFile.ReadAllBytes(pPath));
    for var M in TRegEx.Matches(Html, STAGE_PATTERN) do
      if M.Groups[2].Value = HtmlEscape(pEngine) then
        Result.AddOrSetValue(M.Groups[1].Value, M.Groups[3].Value);
  except
    Result.Free;
    raise;
  end;
end;

{ the charts of one page and its file; the wiki pages count on after the last page of the model }
function TSiteRun.ChartsOf(pIndex: Integer; out pUrl: string): TArray<TSiteChart>;
begin
  if pIndex >= FModel.Pages.Count then
  begin
    var W:= FWikiPages[pIndex - FModel.Pages.Count];
    pUrl:= W.Url;
    Result:= [];
    if W.HasChart then
      Result:= [W.Chart];
    Exit;
  end;
  var P:= FModel.Pages[pIndex];
  pUrl:= P.Url;
  Result:= [ChartOf(P)];
  if P.PageKind = spkType then
    Result:= Result + [CollaborationChart(P)];
end;

procedure TSiteRun.LayOutCharts;
begin
  var Count:= FModel.Pages.Count + Length(FWikiPages);
  SetLength(FSvgs, Count);
  SetLength(FHashes, Count);
  var Dots: TArray<string>:= [];
  var Slots: TArray<TPair<Integer, Integer>>:= [];  { page index, chart index of each entry of Dots }
  for var I:= 0 to Count - 1 do
  begin
    var Url: string;
    var Charts:= ChartsOf(I, Url);
    SetLength(FSvgs[I], Length(Charts));
    SetLength(FHashes[I], Length(Charts));
    var Old:= OldStages(FileOf(Url), FOpts.EngineVersion, FOpts.Full);
    try
      for var C:= 0 to High(Charts) do
      begin
        var Dot:= SiteChartDot(Charts[C]);
        FHashes[I][C]:= DotHash(Dot);
        var Svg: string;
        if Old.TryGetValue(FHashes[I][C], Svg) then
        begin
          FSvgs[I][C]:= Svg;
          Inc(FReused);
        end
        else
        begin
          Dots:= Dots + [Dot];
          Slots:= Slots + [TPair<Integer, Integer>.Create(I, C)];
        end;
      end;
    finally
      Old.Free;
    end;
  end;
  if Length(Dots) = 0 then
    Exit;
  var Work:= TPath.Combine(TPath.GetTempPath, 'drag-lint-site-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  CreateFolderIfMissing(Work);
  try
    var Svgs: TArray<string>;
    try
      Svgs:= RenderSiteCharts(FOpts.DotExe, Dots, Work, CHART_WORKERS);
    except
      on E: ESiteChart do
        Exception.RaiseOuterException(ESiteError.Create('the charts could not be laid out: ' + E.Message));
    end;
    for var K:= 0 to High(Slots) do
      FSvgs[Slots[K].Key][Slots[K].Value]:= Svgs[K];
    FLaidOut:= Length(Svgs);
  finally
    RemoveTree(Work);
  end;
end;

function TSiteRun.Stage(pIndex, pChart: Integer): string;
begin
  Result:= Format(STAGE_OPEN, [FHashes[pIndex][pChart], HtmlEscape(FOpts.EngineVersion)]) + FSvgs[pIndex][pChart] + STAGE_CLOSE + LF;  // dl:ok index-possibly-out-of-range@42e2 -- REVIEWED 2026-11-30 SITE2 (re-stamped REVFIX-161, data-engine added): pIndex is a page index of FModel.Pages and LayOutCharts sizes FHashes / FSvgs to exactly those pages and charts before any page renders
end;

{ the depth facts of one listed member: callers, impact, the .dfm event it handles, the tables it touches }
{ the place in the source pages; '' without them }
function TSiteRun.SourceLink(const pPath: string; pLine: Integer): string;
begin
  var Url:= if Assigned(FSource) then FSource.UrlOf(pPath) else '';
  Result:= if Url <> '' then ' <a class="src" href="' + HtmlEscape(UP + Url) + '#L' + IntToStr(pLine) + '">source</a>' else '';
end;

function TSiteRun.SourcePageHtml(pPage: TSitePage): string;
begin
  Result:= PageHead(pPage.QName + ' -- source', UP) + '<header>' + LF + SearchTag(UP) +
    '  <div class="crumbs"><a href="' + UP + FHubFile + '">index</a> / ' + LinkTo(pPage.QName, pPage.QName, UP) + ' / source</div>' + LF +
    '  <h1>source of <code>' + HtmlEscape(pPage.QName) + '</code></h1>' + LF +
    '  <div class="meta"><span><a href="' + OpenHref(pPage.FileName, 1) + '">' + HtmlEscape(ExtractFileName(pPage.FileName)) +
    '</a></span></div>' + LF + '</header>' + LF + '<main class="site">' + LF + '<pre class="text">' +
    FSource.Text(pPage.FileName) + '</pre>' + LF + '</main>' + LF;
end;

procedure TSiteRun.WriteSource(var pResult: TSiteResult);
begin
  if not Assigned(FSource) then
    Exit;
  for var P in FModel.Pages do
  begin
    var Url:= FSource.UrlOf(P.FileName);
    if (P.PageKind <> spkUnit) or (Url = '') then
      Continue;
    if WriteText(FileOf(Url), SourcePageHtml(P)) then
      Inc(pResult.Written)
    else
      Inc(pResult.Unchanged);
    Inc(pResult.SourcePages);
  end;
end;

function TSiteRun.ExamplesHtml(const pM: TSiteMember): string;
begin
  Result:= '';
  for var X in pM.Examples do
    Result:= Result + '<figure class="example"><figcaption>' + CallerLink(X.CallerQName) + ' <a class="src" href="' +
      OpenHref(X.Path, X.Line) + '">' + HtmlEscape(ExtractFileName(X.Path)) + ':' + IntToStr(X.Line) + '</a>' +
      SourceLink(X.Path, X.Line) + '</figcaption><pre class="decl">' +
      HtmlEscape(X.Code) + '</pre></figure>' + LF;
  if Result <> '' then
    Result:= '<p class="rel"><span class="doc-label">how it is used</span></p>' + LF + Result;
end;

function TSiteRun.FactsHtml(const pM: TSiteMember): string;
begin
  Result:= '';
  if pM.HasCallers and (Length(pM.Callers) = 0) then
    Result:= Result + '<p class="rel"><span class="doc-label">called from</span> no caller in the index</p>' + LF
  else if pM.HasCallers then
  begin
    Result:= Result + '<p class="rel"><span class="doc-label">called from</span> ' + IntToStr(Length(pM.Callers)) +
      ' site(s)</p>' + LF + '<ul class="callers">' + LF;
    for var C in pM.Callers do
    begin
      var Tags:= (if C.Mode <> '' then ' <span class="mk">' + HtmlEscape(C.Mode) + '</span>' else '') +
        (if C.Via <> '' then ' <span class="mk">via ' + HtmlEscape(C.Via) + '</span>' else '');
      Result:= Result + '<li class="caller" data-caller="' + HtmlEscape(C.CallerQName) + '" data-line="' +
        IntToStr(C.Line) + '">' + CallerLink(C.CallerQName) + ' <a class="src" href="' + OpenHref(C.FullPath, C.Line) + '">' +
        HtmlEscape(ExtractFileName(C.FullPath)) + ':' + IntToStr(C.Line) + '</a>' + Tags + '</li>' + LF;
    end;
    Result:= Result + '</ul>' + LF;
  end;
  if Length(pM.Impact) > 0 then
  begin
    var Levels: TArray<string>:= [];
    for var L in pM.Impact do
      Levels:= Levels + [Format('<span class="impact" data-depth="%d" data-callers="%d" data-units="%d">depth %d: ' +
        '%d caller(s) in %d unit(s)</span>', [L.Depth, L.Callers, L.Units, L.Depth, L.Callers, L.Units])];
    Result:= Result + '<p class="rel"><span class="doc-label">impact</span> ' + string.Join('; ', Levels) + '</p>' + LF;
  end;
  if pM.DfmEvent <> '' then
    Result:= Result + '<p class="rel dfm" data-event="' + HtmlEscape(pM.DfmEvent) +
      '"><span class="doc-label">wired in the .dfm</span> <code>' + HtmlEscape(pM.DfmEvent) + '</code></p>' + LF;
  if (pM.SqlReads <> '') or (pM.SqlWrites <> '') then
    Result:= Result + '<p class="rel tables" data-reads="' + HtmlEscape(pM.SqlReads) + '" data-writes="' +
      HtmlEscape(pM.SqlWrites) + '"><span class="doc-label">tables</span> reads <code>' +
      HtmlEscape(if pM.SqlReads <> '' then pM.SqlReads else '-') + '</code>; writes <code>' +
      HtmlEscape(if pM.SqlWrites <> '' then pM.SqlWrites else '-') + '</code></p>' + LF;
end;
function TSiteRun.MemberHtml(pPage: TSitePage; const pM: TSiteMember): string;
begin
  var Resolve:= ResolverFor(FModel, FOthers, pPage, pM.Doc);
  var Own:= FModel.Find(pM.QName);
  var Title:= if Own <> nil then '<a href="' + HtmlEscape(UP + Own.Url) + '"><code>' + HtmlEscape(pM.Name) + '</code></a>'
    else '<code>' + HtmlEscape(pM.Name) + '</code>';
  Result:= '<section class="member" id="' + HtmlEscape(pM.Anchor) + '">' + LF +
    '<h3><span class="mk">' + HtmlEscape(pM.Kind) + '</span> ' + Title +
    (if pM.Visibility <> '' then ' <span class="vis">' + HtmlEscape(pM.Visibility) + '</span>' else '') +
    ' <a class="src" href="' + OpenHref(pPage.FileName, pM.Line) + '">:' + IntToStr(pM.Line) + '</a>' +
    SourceLink(pPage.FileName, pM.Line) + '</h3>' + LF +
    '<pre class="decl">' + HtmlEscape(MemberDeclaration(pM)) + '</pre>' + LF +
    RenderDocBlock(pM.Doc, Resolve, UP) + ExamplesHtml(pM) + FactsHtml(pM) +
    (if Assigned(FHistory) then FHistory.HtmlOf(pM.Id) else '') + '</section>' + LF;
end;

{ one "label: item, item" line; '' when there is no item }
function RelLine(const pLabel: string; const pItems: TArray<string>): string;
begin
  Result:= if Length(pItems) = 0 then '' else '<p class="rel"><span class="doc-label">' + pLabel + '</span> ' +
    string.Join(', ', pItems) + '</p>' + LF;
end;

function TSiteRun.LinksTo(const pQNames: TArray<string>): TArray<string>;
begin
  Result:= [];
  for var Q in pQNames do
    Result:= Result + [LinkTo(Q, Q, UP)];
end;

function TSiteRun.MembersHtml(pPage: TSitePage; const pHeading, pNone: string): string;
begin
  Result:= '<h2>' + pHeading + '</h2>' + LF;
  if Length(pPage.Members) = 0 then
    Result:= Result + '<p class="note">' + pNone + '</p>' + LF;
  var Blocks: TArray<string>:= [];
  for var M in pPage.Members do
    Blocks:= Blocks + [MemberHtml(pPage, M)];
  Result:= Result + string.Join('', Blocks);
end;

function TSiteRun.UnitBody(pPage: TSitePage): string;
begin
  var Lines: TArray<string>:= [];
  for var Sec in ['interface', 'implementation'] do
  begin
    var Items: TArray<string>:= [];
    for var U in pPage.UsesList do
      if SameText(U.Section, Sec) then
        Items:= Items + [if U.TargetQName <> '' then LinkTo(U.TargetQName, U.UnitName, UP) else OutsideLink(UsedUnitUrl(U), U.UnitName)];
    Lines:= Lines + [RelLine('uses (' + Sec + ')', Items)];
  end;
  Result:= string.Join('', Lines) + RelLine('used by', LinksTo(pPage.UsedBy));
  var Types: TArray<string>:= [];
  for var Q in pPage.Types do
    Types:= Types + [LinkTo(Q, Q.Substring(Q.LastIndexOf('.') + 1), UP)];
  Result:= Result + RelLine('classes and interfaces', Types) +
    MembersHtml(pPage, 'Interface declarations', 'No interface-section declarations.');
end;

{ a type page's depth sections: its .dfm event wiring, the tables its members touch, its collaboration chart }
function TSiteRun.DepthHtml(pPage: TSitePage; pIndex: Integer): string;
begin
  Result:= '';
  if Length(pPage.Wiring) > 0 then
  begin
    Result:= '<h2>DFM event wiring</h2>' + LF + '<ul class="wiring-list">' + LF;
    for var W in pPage.Wiring do
    begin
      var Url:= FModel.Resolve(pPage.QName + '.' + W.Handler, '');
      var Handler:= if Url <> '' then '<a href="' + HtmlEscape(UP + Url) + '">' + HtmlEscape(W.Handler) + '</a>'
        else '<code>' + HtmlEscape(W.Handler) + '</code>';
      Result:= Result + '<li class="wiring" data-handler="' + HtmlEscape(W.Handler) + '" data-file="' +
        HtmlEscape(ExtractFileName(W.DfmPath)) + '" data-line="' + IntToStr(W.Line) + '">' + Handler +
        ' &lt;- <a class="src" href="' + OpenHref(W.DfmPath, W.Line) + '">' + HtmlEscape(ExtractFileName(W.DfmPath)) +
        ':' + IntToStr(W.Line) + '</a></li>' + LF;
    end;
    Result:= Result + '</ul>' + LF;
  end;
  if (pPage.SqlReads <> '') or (pPage.SqlWrites <> '') then
    Result:= Result + '<h2>Tables touched</h2>' + LF + '<p class="rel tables" data-reads="' +
      HtmlEscape(pPage.SqlReads) + '" data-writes="' + HtmlEscape(pPage.SqlWrites) + '">reads <code>' +
      HtmlEscape(if pPage.SqlReads <> '' then pPage.SqlReads else '-') + '</code>; writes <code>' +
      HtmlEscape(if pPage.SqlWrites <> '' then pPage.SqlWrites else '-') + '</code> (every member, private ones ' +
      'included)</p>' + LF;
  Result:= Result + '<h2>Collaboration</h2>' + LF + Stage(pIndex, CHART_COLLABORATION);
  var Has: TArray<string>:= [];
  for var H in pPage.HasA do
    Has:= Has + [HtmlEscape(H.MemberName) + ': ' + LinkTo(H.QName, H.QName, UP)];
  if Length(Has) > 0 then
    Result:= Result + '<p class="rel has"><span class="doc-label">has</span> ' + string.Join(', ', Has) + '</p>' + LF;
  if Length(pPage.HeldBy) > 0 then
    Result:= Result + '<p class="rel held"><span class="doc-label">held by</span> ' +
      string.Join(', ', LinksTo(pPage.HeldBy)) + '</p>' + LF;
  if (Length(Has) = 0) and (Length(pPage.HeldBy) = 0) then
    Result:= Result + '<p class="note">No field or property of it holds a project type, and none holds it.</p>' + LF;
end;

function TSiteRun.UsedUnitUrl(const pUse: TSiteUse): string;
begin
  Result:= if Assigned(FOthers) and (pUse.TargetQName = '') then FOthers.UnitUrl(pUse.UnitName) else '';
end;

function TSiteRun.BaseUrl(pPage: TSitePage; const pBase: TSiteAncestor): string;
begin
  Result:= if Assigned(FOthers) and (pBase.QName = '') then FOthers.BaseUrl(pBase, pPage) else '';
end;

function TSiteRun.BaseLink(pPage: TSitePage; const pBase: TSiteAncestor): string;
begin
  Result:= if pBase.QName <> '' then LinkTo(pBase.QName, pBase.QName, UP) else OutsideLink(BaseUrl(pPage, pBase), pBase.Name);
end;

function TSiteRun.TypeBody(pPage: TSitePage; pIndex: Integer): string;
begin
  var Ancestors: TArray<string>:= [];
  for var A in pPage.Ancestors do
    Ancestors:= Ancestors + [BaseLink(pPage, A)];
  Result:= RelLine('inherits from / implements', Ancestors);
  if (Result = '') and (pPage.Heritage <> '') then
    Result:= RelLine('heritage', ['<code>' + HtmlEscape(pPage.Heritage) + '</code>']);
  Result:= Result + RelLine('inherited by', LinksTo(pPage.Descendants)) +
    MembersHtml(pPage, 'Members', 'No members listed.');
  if pPage.PrivateCount > 0 then
    Result:= Result + '<p class="note">' + IntToStr(pPage.PrivateCount) + ' private member(s) not listed.</p>' + LF;
  Result:= Result + InheritedMembersHtml(FModel, pPage, UP,
    function(const pBase: TSiteAncestor): string
    begin
      Result:= BaseLink(pPage, pBase);
    end);
  Result:= Result + DepthHtml(pPage, pIndex);
end;

{ where the page stands: the way down to it, in a wiki with links to the map at the end }
function TSiteRun.Crumbs(pPage: TSitePage): string;
begin
  Result:= if FOpts.Wiki <> nil then FOpts.Wiki.Trail(pPage) else '<a href="' + UP + FHubFile + '">index</a>';
  if (pPage.PageKind = spkType) and (FModel.Find(pPage.UnitQName) <> nil) then
    Result:= Result + ' / ' + LinkTo(pPage.UnitQName, pPage.UnitQName, UP);
  if FOpts.Wiki <> nil then
    Result:= Result + '<span class="side">' + FOpts.Wiki.SideLinks(pPage) + '</span>';
end;

function TSiteRun.PageHtml(pPage: TSitePage; pIndex: Integer): string;
begin
  var Resolve:= ResolverFor(FModel, FOthers, pPage, pPage.Doc);
  var SB:= TStringBuilder.Create;
  try
    SB.Append(PageHead(pPage.QName + ' -- ' + pPage.Kind, UP));
    SB.Append(TAB_BAR);
    SB.Append('<header>').Append(LF).Append(SearchTag(UP));
    SB.Append('  <div class="crumbs">').Append(Crumbs(pPage)).Append('</div>').Append(LF);
    SB.Append('  <h1>').Append(HtmlEscape(pPage.Kind)).Append(' <code>').Append(HtmlEscape(pPage.QName))
      .Append('</code></h1>').Append(LF);
    SB.Append('  <div class="meta"><span>declared <a href="').Append(OpenHref(pPage.FileName, pPage.Line)).Append('">')
      .Append(HtmlEscape(ExtractFileName(pPage.FileName))).Append(':').Append(pPage.Line).Append('</a>')
      .Append(SourceLink(pPage.FileName, pPage.Line)).Append('</span>');
    if pPage.Section <> '' then
      SB.Append('<span>section <b>').Append(HtmlEscape(pPage.Section)).Append('</b></span>');
    SB.Append('<span><b>').Append(Length(pPage.Members)).Append('</b> listed</span></div>').Append(LF);
    SB.Append('</header>').Append(LF);
    SB.Append('<main class="site">').Append(LF);
    if FOpts.Wiki <> nil then
      SB.Append(FOpts.Wiki.Lead(pPage));
    SB.Append(RenderDocBlock(pPage.Doc, Resolve, UP));
    if Assigned(FGuides) then
      SB.Append(FGuides.MentionedIn(pPage));
    SB.Append('<h2>Chart</h2>').Append(LF);
    SB.Append(Stage(pIndex, CHART_MAIN));
    SB.Append(if pPage.PageKind = spkUnit then UnitBody(pPage) else TypeBody(pPage, pIndex));
    SB.Append('</main>').Append(LF);
    SB.Append('<div id="toast"></div>').Append(LF);
    SB.Append('<script type="application/json" id="dl-nodes">[]</script>').Append(LF);
    SB.Append('<script src="').Append(UP).Append(VIEWER_FILE).Append('"></script>').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function TSiteRun.WikiPageHtml(const pPage: TSiteWikiPage; pIndex: Integer): string;
begin
  if pPage.Document <> '' then
    Exit(pPage.Document);
  var Prefix:= if pPage.Url.Contains('/') then UP else '';
  Result:= PageHead(pPage.Title, Prefix) + (if pPage.HasChart then TAB_BAR else '') + '<header>' + LF + SearchTag(Prefix) + pPage.Header + '</header>' + LF + '<main class="site wiki">' + LF;
  Result:= Result + pPage.Intro + (if pPage.HasChart then Stage(pIndex, CHART_MAIN) else '') + pPage.Body;
  Result:= Result + '</main>' + LF;
  if pPage.HasChart then
    Result:= Result + '<div id="toast"></div>' + LF + '<script type="application/json" id="dl-nodes">[]</script>' + LF +
      '<script src="' + Prefix + VIEWER_FILE + '"></script>' + LF;
end;

{ before anything is written: a set that cannot be read ends the run }
procedure TSiteRun.AddOthers;
begin
  if (Length(FOpts.Links) > 0) or FOpts.RtlHelp then
    FOthers:= TSiteOtherSets.Create(FOpts.Links, FOpts.LibraryDbs, FOpts.RtlHelp, FOpts.OutDir);
end;

{ the guides follow the pages of the wiki; the first page of a wiki lists them, a plain site does it in its hub }
procedure TSiteRun.AddGuides;
begin
  if not Assigned(FGuides) then
    Exit;
  FGuides.Render(FOpts.DbPath, FModel);
  for var W:= 0 to High(FWikiPages) do
    if FWikiPages[W].Url = SITE_INDEX_FILE then
      FWikiPages[W].Intro:= FWikiPages[W].Intro + FGuides.ListHtml;
  FWikiPages:= FWikiPages + FGuides.Pages(SITE_INDEX_FILE, if Assigned(FOpts.Wiki) then 'overview' else 'index');
end;

procedure TSiteRun.WriteWiki(var pResult: TSiteResult);
begin
  for var W:= 0 to High(FWikiPages) do
  begin
    if WriteText(FileOf(FWikiPages[W].Url), WikiPageHtml(FWikiPages[W], FModel.Pages.Count + W)) then
      Inc(pResult.Written)
    else
      Inc(pResult.Unchanged);
    if FWikiPages[W].Url.StartsWith(SITE_GUIDES_DIR + '/') then
      Inc(pResult.GuidePages)
    else
      Inc(pResult.WikiPages);
    Inc(pResult.Charts, Length(FSvgs[FModel.Pages.Count + W]));
  end;
end;

function HubHtml(pModel: TSiteModel; const pOpts: TSiteOptions; const pGuides: string): string;
begin
  var Units:= 0;
  var Types:= 0;
  for var P in pModel.Pages do
    if P.PageKind = spkUnit then
      Inc(Units)
    else
      Inc(Types);
  var Name:= ChangeFileExt(ExtractFileName(pOpts.DbPath), '');
  var SB:= TStringBuilder.Create;
  try
    SB.Append(PageHead(Name + ' -- API reference', ''));
    SB.Append('<header>').Append(LF).Append(SearchTag(''));
    if pOpts.Wiki <> nil then
      SB.Append('  <div class="crumbs"><a href="' + SITE_INDEX_FILE + '">overview</a> / reference<span class="side"><a href="' + SITE_MAP_FILE +
        '">map</a></span></div>').Append(LF);
    SB.Append('  <h1>API reference <code>').Append(HtmlEscape(Name)).Append('</code></h1>').Append(LF);
    SB.Append('  <div class="meta"><span><b>').Append(Units).Append('</b> units</span><span><b>').Append(Types)
      .Append('</b> classes / interfaces</span><span>index <b>').Append(HtmlEscape(ExtractFileName(pOpts.DbPath)))
      .Append('</b></span><span>drag-lint <b>').Append(HtmlEscape(pOpts.EngineVersion)).Append('</b></span></div>')
      .Append(LF);
    SB.Append('</header>').Append(LF);
    SB.Append('<main class="site">').Append(LF);
    if pModel.TotalPages > pModel.Pages.Count then
      SB.Append(Format('<p class="note">%d of %d pages generated (--max-pages); names without a page are not ' +
        'linked.</p>', [pModel.Pages.Count, pModel.TotalPages])).Append(LF);
    if pGuides <> '' then
      SB.Append(pGuides).Append('<h2>Units and classes</h2>').Append(LF);
    SB.Append('<ul id="tree" class="tree">').Append(LF);
    var Open:= False;
    for var P in pModel.Pages do
    begin
      var Sum:= PlainSummary(P.Doc.Summary, SUMMARY_CHARS);
      var Item:= '<a href="' + HtmlEscape(P.Url) + '">' + HtmlEscape(if P.PageKind = spkUnit then P.QName else P.Name) +
        '</a> <span class="mk">' + HtmlEscape(P.Kind) + '</span>' +
        (if Sum <> '' then ' <span class="sum">' + HtmlEscape(Sum) + '</span>' else '');
      var Nested:= (P.PageKind = spkType) and Open and (pModel.Find(P.UnitQName) <> nil);
      if not Nested and Open then
      begin
        SB.Append('</ul></li>').Append(LF);
        Open:= False;
      end;
      if Nested then
        SB.Append('  <li>').Append(Item).Append('</li>').Append(LF)
      else if P.PageKind = spkUnit then
      begin
        SB.Append('<li>').Append(Item).Append('<ul>').Append(LF);
        Open:= True;
      end
      else
        SB.Append('<li>').Append(Item).Append('</li>').Append(LF);
    end;
    if Open then
      SB.Append('</ul></li>').Append(LF);
    SB.Append('</ul>').Append(LF);
    SB.Append('</main>').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ the script and its data; the data files of an earlier run that this one did not write are removed }
procedure TSiteRun.WriteSearch;
begin
  WriteText(FileOf(SITE_SEARCH_FILE), SEARCH_JS);
  var Dir:= FileOf(SITE_SEARCH_DIR);
  var Own:= TDictionary<string, Boolean>.Create;
  try
    for var F in SiteSearchFiles(FModel, FWikiPages) do
    begin
      WriteText(TPath.Combine(Dir, F.Name), F.Text);
      Own.Add(LowerCase(F.Name), True);
    end;
    for var F in TDirectory.GetFiles(Dir, '*.js') do
      if IsSearchFile(ExtractFileName(F)) and not Own.ContainsKey(LowerCase(ExtractFileName(F))) then
        RemoveFile(F);
  finally
    Own.Free;
  end;
  RemoveFile(FileOf(OLD_INDEX_JS));
end;

function TSiteRun.Execute: TSiteResult;
begin
  if FOpts.GuidesDir <> '' then
    FGuides:= TSiteGuides.Create(FOpts.GuidesDir);
  AddOthers;
  PrepareOutDir;
  FModel.Load(FOpts.DbPath, FOpts.MaxPages);
  if Assigned(FOthers) then
    FOthers.Attach(FModel, FOpts.DbPath);
  if FOpts.Wiki <> nil then
  begin
    FOpts.Wiki.Prepare(FModel);
    FWikiPages:= FOpts.Wiki.Pages;
  end;
  AddGuides;
  if FOpts.History then
    FHistory:= TSiteHistory.Create(FOpts.DbPath, FOpts.HideNames);
  if FOpts.Source then
    FSource:= TSiteSourcePages.Create(FOpts.DbPath, FModel);
  { before the first page: a run that stops half way leaves a folder the next run knows as its own }
  if FOpts.Source or Assigned(FOpts.Wiki) or Assigned(FGuides) then
    WriteText(FileOf(SITE_MARKER), MarkerText);  // dl:ok function-result-ignored@8cac -- REVIEWED 2026-12-25: the marker is not counted as a page
  LayOutCharts;
  Result:= Default(TSiteResult);
  if Assigned(FHistory) then
    Result.HistoryNotes:= FHistory.Notes;
  Result.TotalPages:= FModel.TotalPages;
  Result.LaidOut:= FLaidOut;
  Result.Reused:= FReused;
  for var I:= 0 to FModel.Pages.Count - 1 do
  begin
    var P:= FModel.Pages[I];
    if WriteText(FileOf(P.Url), PageHtml(P, I)) then
      Inc(Result.Written)
    else
      Inc(Result.Unchanged);
    Inc(Result.Pages);
    Inc(Result.Charts, Length(FSvgs[I]));
    if P.PageKind = spkUnit then
      Inc(Result.UnitPages)
    else
      Inc(Result.TypePages);
  end;
  WriteWiki(Result);
  WriteSource(Result);
  Result.Removed:= RemoveStalePages;
  if FWasWiki and (FOpts.Wiki = nil) then
    RemoveWikiFiles;
  if FHadSource and not FOpts.Source then
    RemoveTree(FileOf(SITE_SOURCE_DIR));
  if FHadGuides and not Assigned(FGuides) then
    RemoveTree(FileOf(SITE_GUIDES_DIR));
  var Json:= SearchIndexJson(FModel, FWikiPages);
  WriteText(TPath.Combine(FOpts.OutDir, INDEX_JSON), Json);
  WriteSearch;
  WriteText(TPath.Combine(FOpts.OutDir, CSS_FILE), VIEWER_CSS + SITE_CSS + SEARCH_CSS + (if FOpts.Wiki <> nil then WIKI_CSS else '') +
    (if Assigned(FGuides) then GUIDE_CSS else ''));
  WriteText(TPath.Combine(FOpts.OutDir, VIEWER_FILE), VIEWER_JS);
  WriteText(FileOf(FHubFile), HubHtml(FModel, FOpts, if Assigned(FGuides) then FGuides.ListHtml else ''));
  if Assigned(FGuides) then
    Result.GuideProblems:= FGuides.Problems;
  if Assigned(FOthers) then
  begin
    Result.MissedLinks:= FOthers.Missed;
    Result.UnknownUnits:= FOthers.UnknownUnits;
  end;
  WriteText(FileOf(SITE_MARKER), MarkerText);  // dl:ok function-result-ignored@8cac -- REVIEWED 2026-12-25: the marker is not counted as a page
end;

function GenerateSite(const pOptions: TSiteOptions): TSiteResult;
begin
  var Run:= TSiteRun.Create(pOptions);
  try
    Result:= Run.Execute;
  finally
    Run.Free;
  end;
end;

end.
