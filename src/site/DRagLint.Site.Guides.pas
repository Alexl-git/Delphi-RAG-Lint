unit DRagLint.Site.Guides;

{ drag-lint 2.9 -- the guide pages of the site: every Markdown file below the folder of `site --guides` becomes guides\<name>.html.

  Links between guides and the reference go both ways: [[Unit.TClass.Member]] leads to the entry (DRagLint.Site.GuideLinks), and the
  page of that entry lists the guide under "mentioned in". [[guide:name]] and [text](other.md) lead to another guide. A link whose
  name is gone is a problem with file and line; the text stays, without a link.

  guides.json in the folder, optional: a list of file names, or of objects with "file" and "title", in the order of the pages. Files
  it does not name follow by name.

  The text of a guide is data (DRagLint.Site.GuideText): no markup, no script and no picture of it reaches a page. }

interface

uses
  System.SysUtils, System.Generics.Collections, DRagLint.Site.GuideLinks, DRagLint.Site.Model,
  DRagLint.Site.GuideText, DRagLint.Site.Wiki;  // dl:ok uses-global-census@eb06 -- the page folder and the anchor prefix belong to their units

const
  /// <summary>The page folder of the guides, relative to the site root.</summary>
  SITE_GUIDES_DIR = 'guides';

  /// <summary>The styles of guide pages, added to site.css of a site that has some.</summary>
  GUIDE_CSS =
    '  .guide{max-width:92ch;font-size:15px;line-height:1.55;}' + #10 +
    '  .guide h3,.guide h4,.guide h5,.guide h6{margin:18px 0 6px;}' + #10 +
    '  .guide pre,.guide figure pre{margin:8px 0;padding:8px 12px;background:var(--panel);border:1px solid var(--line);border-radius:6px;' +
    'font:13px/1.45 var(--mono);overflow-x:auto;white-space:pre;overflow-wrap:normal;}' + #10 +
    '  .guide figure{margin:8px 0;}' + #10 +
    '  .guide figcaption{font-size:13px;color:var(--muted);}' + #10 +
    '  .guide blockquote{margin:8px 0;padding-left:14px;border-left:3px solid var(--line);color:var(--muted);}' + #10 +
    '  .guide table{border-collapse:collapse;display:block;overflow-x:auto;}' + #10 +
    '  .guide th,.guide td{text-align:left;padding:4px 12px 4px 0;border-bottom:1px solid var(--line);vertical-align:top;}' + #10 +
    '  .crumbs .side{margin-left:16px;}' + #10 +
    '  .crumbs .side a{margin-right:12px;}' + #10;

type
  /// <summary>The guides cannot be read: no folder, no Markdown file, or a guides.json that is no list. Nothing was written.</summary>
  ESiteGuides = class(Exception);

  /// <summary>The guides of one site.</summary>
  /// <remarks>Create reads the files, Render needs the loaded pages; the rest answers after Render. Not thread-safe.</remarks>
  TSiteGuides = class  // dl:ok high-response@786f -- REVIEWED 2026-12-25: reads, renders and lists one folder of guides; the count is mostly string and file calls
  strict private
    type
      TGuide = class
        { relative to the folder, with '/' and without the extension }
        Name: string;
        Path: string;
        Text: string;
        Title: string;
        Summary: string;
        Url: string;
        IsTitleFromText: Boolean;
        Page: TGuideHtml;
      end;
    var
      FDir: string;
      FGuides: TObjectList<TGuide>;
      FByName: TDictionary<string, TGuide>;
      FProblems: TList<string>;
      FMentions: TObjectDictionary<TSitePage, TList<TGuide>>;
      FNames: TGuideNames;
    procedure ReadFolder(const pFolder, pPrefix: string);
    procedure ReadOrder;
    procedure SetUrls;
    procedure AddProblem(const pPath: string; pLine: Integer; const pName, pWhy: string);
    function Nearest(const pName: string): string;
    function FindGuide(const pName: string): TGuide;
    function GuideLink(pFrom, pTo: TGuide; const pWritten, pAnchor: string; pLine: Integer): TGuideLink;
    function NameLink(pGuide: TGuide; const pTarget: string; pLine: Integer): TGuideLink;
    function AddressLink(pGuide: TGuide; const pTarget: string; pLine: Integer): TGuideLink;
    function RegionHtml(pGuide: TGuide; const pName: string; pLine: Integer): string;
    procedure RenderOne(pGuide: TGuide);
  public
    /// <summary>Reads the Markdown files and guides.json.</summary>
    /// <param name="pDir">The folder; folders in it are read too, except hidden ones and links to other places.</param>
    /// <exception cref="ESiteGuides">The folder is missing or holds no .md file, or guides.json is no list.</exception>
    constructor Create(const pDir: string);
    /// <summary>Frees the texts.</summary>
    destructor Destroy; override;
    /// <summary>Resolves the links and builds the pages.</summary>
    /// <param name="pDbPath">The index file.</param>
    /// <param name="pModel">The loaded pages; must outlive this object.</param>
    procedure Render(const pDbPath: string; pModel: TSiteModel);
    /// <summary>The pages of the guides.</summary>
    /// <param name="pHomeFile">The first page of the site.</param>
    /// <param name="pHomeName">What links call it.</param>
    /// <returns>One page per guide, in reading order.</returns>
    function Pages(const pHomeFile, pHomeName: string): TArray<TSiteWikiPage>;
    /// <summary>The guides that link to a page or to a declaration on it.</summary>
    /// <param name="pPage">A unit or class page.</param>
    /// <returns>One HTML line for a page one folder down; '' when no guide does.</returns>
    function MentionedIn(pPage: TSitePage): string;
    /// <summary>The list of guides for the first page.</summary>
    /// <returns>HTML with links relative to the site root.</returns>
    function ListHtml: string;
    /// <summary>How many guides there are.</summary>
    function Count: Integer;
    /// <summary>The links and regions that lead nowhere, as <c>file(line): name, nearest: name</c>.</summary>
    /// <returns>In reading order.</returns>
    function Problems: TArray<string>;
  end;

/// <summary>Checks the links of the guides and writes nothing.</summary>
/// <param name="pDbPath">The index file, opened read-only.</param>
/// <param name="pDir">The folder of the guides.</param>
/// <param name="pCount">The number of guides.</param>
/// <returns>What TSiteGuides.Problems gives.</returns>
/// <exception cref="ESiteGuides">As TSiteGuides.Create.</exception>
function CheckGuides(const pDbPath, pDir: string; out pCount: Integer): TArray<string>;

implementation

uses
  Winapi.Windows, System.IOUtils, System.JSON, System.RegularExpressions, System.Generics.Defaults, DRagLint.Charts.Text,
  DRagLint.Explorer.Readme, DRagLint.Site.Html;

const
  LF = #10;
  UP = '../';
  MARKDOWN = '.md';
  ORDER_FILE = 'guides.json';
  GUIDE_MARK = 'guide:';
  RE_OUTSIDE = '^(?:https?://|mailto:)[^\s\x00-\x1F]+$';

function Link(const pHref, pText: string): string;
begin
  Result:= '<a href="' + HtmlEscape(pHref) + '">' + HtmlEscape(pText) + '</a>';
end;

{ splits name#anchor }
function WithoutAnchor(const pText: string; out pAnchor: string): string;
begin
  var Cut:= pText.IndexOf('#');
  pAnchor:= if Cut < 0 then '' else pText.Substring(Cut + 1);
  Result:= if Cut < 0 then pText else pText.Substring(0, Cut);
end;

{ pPath as seen from the folder pFrom ('' = the top), both with '/'; False when it leaves the top folder }
function TryJoin(const pFrom, pPath: string; out pFull: string): Boolean;
begin
  var Parts:= TList<string>.Create;
  try
    pFull:= '';
    for var Part in (pFrom + '/' + pPath).Split(['/'], TStringSplitOptions.ExcludeEmpty) do
      if Part = '..' then
      begin
        if Parts.Count = 0 then
          Exit(False);
        Parts.Delete(Parts.Count - 1);
      end
      else if Part <> '.' then
        Parts.Add(Part);
    pFull:= string.Join('/', Parts.ToArray);
    Result:= True;
  finally
    Parts.Free;
  end;
end;

function FolderOf(const pName: string): string;
begin
  Result:= if pName.Contains('/') then pName.Substring(0, pName.LastIndexOf('/')) else '';
end;

constructor TSiteGuides.Create(const pDir: string);
begin
  inherited Create;
  FDir:= ExcludeTrailingPathDelimiter(pDir);
  FGuides:= TObjectList<TGuide>.Create(True);
  FByName:= TDictionary<string, TGuide>.Create;
  FProblems:= TList<string>.Create;
  FMentions:= TObjectDictionary<TSitePage, TList<TGuide>>.Create([doOwnsValues]);
  if not TDirectory.Exists(FDir) then
    raise ESiteGuides.Create('no folder ' + FDir);
  ReadFolder(FDir, '');
  if FGuides.Count = 0 then
    raise ESiteGuides.CreateFmt('no %s file in %s or below it', [MARKDOWN, FDir]);
  FGuides.Sort(TComparer<TGuide>.Construct(
    function(const pLeft, pRight: TGuide): Integer
    begin
      Result:= CompareStr(pLeft.Name.ToLowerInvariant, pRight.Name.ToLowerInvariant);
      if Result = 0 then
        Result:= CompareStr(pLeft.Name, pRight.Name);
    end));
  for var G in FGuides do
    FByName.TryAdd(G.Name.ToLowerInvariant, G);
  SetUrls;
  ReadOrder;
end;

destructor TSiteGuides.Destroy;
begin
  FNames.Free;
  FMentions.Free;
  FProblems.Free;
  FByName.Free;
  FGuides.Free;
  inherited Destroy;
end;

procedure TSiteGuides.ReadFolder(const pFolder, pPrefix: string);
begin
  for var F in TDirectory.GetFiles(pFolder) do
    if SameText(ExtractFileExt(F), MARKDOWN) then
    begin
      var G:= TGuide.Create;
      FGuides.Add(G);
      G.Path:= F;
      G.Name:= pPrefix + ChangeFileExt(ExtractFileName(F), '');
      G.Text:= ReadmeFileText(F);
      var Known:= ParseReadme(G.Text);
      G.IsTitleFromText:= Known.Title <> '';
      G.Title:= if G.IsTitleFromText then Known.Title else ChangeFileExt(ExtractFileName(F), '');
      G.Summary:= Known.Text;
    end;
  for var D in TDirectory.GetDirectories(pFolder) do
  begin
    var Name:= ExtractFileName(D);
    { a link to a folder may lead round in a circle or out of the project }
    if not Name.StartsWith('.') and (GetFileAttributes(PChar(D)) and FILE_ATTRIBUTE_REPARSE_POINT = 0) then
      ReadFolder(D, pPrefix + Name + '/');
  end;
end;

{ the file names depend on the names of all guides, not on their order }
procedure TSiteGuides.SetUrls;
begin
  var Used:= TDictionary<string, Boolean>.Create;
  try
    for var G in FGuides do
    begin
      var Base:= SiteSlug(G.Name);
      var Slug:= Base;
      var N:= 1;
      while not Used.TryAdd(Slug.ToLowerInvariant, True) do
      begin
        Inc(N);
        Slug:= Base + '-' + IntToStr(N);
      end;
      G.Url:= SITE_GUIDES_DIR + '/' + Slug + '.html';
    end;
  finally
    Used.Free;
  end;
end;

procedure TSiteGuides.ReadOrder;
begin
  var Path:= TPath.Combine(FDir, ORDER_FILE);
  if not TFile.Exists(Path) then
    Exit;
  var Text:= ReadmeFileText(Path).TrimLeft([#$FEFF]);
  var Lines:= Text.Split([LF]);
  var Json:= TJSONObject.ParseJSONValue(Text);
  try
    if Json is not TJSONArray then
      raise ESiteGuides.CreateFmt('%s is not a JSON list of file names, or of objects with file and title', [Path]);
    var Next:= 0;
    for var Item in TJSONArray(Json) do
    begin
      var FileName, Title: string;
      Title:= '';
      if Item is TJSONObject then
      begin
        if not Item.TryGetValue<string>('file', FileName) then
          raise ESiteGuides.CreateFmt('%s: an entry has no file', [Path]);
        Item.TryGetValue<string>('title', Title);
      end
      else if Item is TJSONString then
        FileName:= Item.Value
      else
        raise ESiteGuides.CreateFmt('%s: an entry is neither a file name nor an object', [Path]);
      var Name:= FileName.Replace('\', '/');
      if Name.EndsWith(MARKDOWN, True) then
        Name:= Name.Substring(0, Length(Name) - Length(MARKDOWN));
      var G: TGuide;
      if not FByName.TryGetValue(Name.ToLowerInvariant, G) then
      begin
        var No:= 0;
        while (No < High(Lines)) and not Lines[No].Contains(ExtractFileName(FileName.Replace('/', '\'))) do
          Inc(No);
        AddProblem(Path, No + 1, FileName, Nearest(Name));
        Continue;
      end;
      if Title.Trim <> '' then
      begin
        G.Title:= Title.Trim;
        G.IsTitleFromText:= False;
      end;
      var At:= FGuides.IndexOf(G);
      if At >= Next then
      begin
        FGuides.Move(At, Next);
        Inc(Next);
      end;
    end;
  finally
    Json.Free;
  end;
end;

procedure TSiteGuides.AddProblem(const pPath: string; pLine: Integer; const pName, pWhy: string);
begin
  FProblems.Add(Format('%s(%d): %s, %s', [pPath, pLine, pName, if pWhy <> '' then pWhy else 'no such name']));
end;

{ the guide most like a name, as the reason of a problem }
function TSiteGuides.Nearest(const pName: string): string;
begin
  var Names: TArray<string>:= nil;
  for var G in FGuides do
    Names:= Names + [G.Name];
  Result:= NearestOf(pName, Names);
  Result:= if Result <> '' then 'nearest: ' + GUIDE_MARK + Result else 'no such guide';
end;

{ by its name below the folder, or by its last part when only one guide has it }
function TSiteGuides.FindGuide(const pName: string): TGuide;
begin
  var Name:= pName.Trim.Replace('\', '/');
  if Name.EndsWith(MARKDOWN, True) then
    Name:= Name.Substring(0, Length(Name) - Length(MARKDOWN));
  if FByName.TryGetValue(Name.ToLowerInvariant, Result) then
    Exit;
  Result:= nil;
  for var G in FGuides do
    if SameText(G.Name.Substring(G.Name.LastIndexOf('/') + 1), Name) then
      if Assigned(Result) then
        Exit(nil)
      else
        Result:= G;
end;

{ a link to a guide or a heading in it }
function TSiteGuides.GuideLink(pFrom, pTo: TGuide; const pWritten, pAnchor: string; pLine: Integer): TGuideLink;
begin
  Result:= Default(TGuideLink);
  Result.Caption:= pTo.Title;
  var FileName:= pTo.Url.Substring(Length(SITE_GUIDES_DIR) + 1);
  if pAnchor = '' then
  begin
    Result.Href:= FileName;
    Exit;
  end;
  var Wanted:= GuideAnchor(pAnchor);
  for var A in pTo.Page.Anchors do
    if A = Wanted then
    begin
      Result.Href:= (if pFrom = pTo then '' else FileName) + '#' + A;
      Exit;
    end;
  var Near:= NearestOf(Wanted, pTo.Page.Anchors);
  AddProblem(pFrom.Path, pLine, pWritten,
    if Near <> '' then 'nearest: #' + Near.Substring(Length(GUIDE_ANCHOR_PREFIX)) else 'the guide has no such heading');
end;

function TSiteGuides.NameLink(pGuide: TGuide; const pTarget: string; pLine: Integer): TGuideLink;
begin
  Result:= Default(TGuideLink);
  Result.Caption:= pTarget;
  if pTarget.StartsWith(GUIDE_MARK, True) then
  begin
    var Anchor: string;
    var Name:= WithoutAnchor(pTarget.Substring(Length(GUIDE_MARK)), Anchor);
    var G:= FindGuide(Name);
    if Assigned(G) then
      Exit(GuideLink(pGuide, G, pTarget, Anchor, pLine));
    AddProblem(pGuide.Path, pLine, pTarget, Nearest(Name));
    Exit;
  end;
  Result.IsCode:= True;
  var Target: TGuideTarget;
  if not FNames.TryFind(pTarget, Target) then
  begin
    var Near:= FNames.Nearest(pTarget);
    AddProblem(pGuide.Path, pLine, pTarget, if Near <> '' then 'nearest: ' + Near else '');
    Exit;
  end;
  if Target.Url = '' then
    Exit;
  Result.Href:= UP + Target.Url;
  var List: TList<TGuide>;
  if not FMentions.TryGetValue(Target.Page, List) then
  begin
    List:= TList<TGuide>.Create;
    FMentions.Add(Target.Page, List);
  end;
  if not List.Contains(pGuide) then
    List.Add(pGuide);
end;

{ a web or mail address as it is, another guide by its file name, a heading of this guide; any other address gives no link }
function TSiteGuides.AddressLink(pGuide: TGuide; const pTarget: string; pLine: Integer): TGuideLink;
begin
  Result:= Default(TGuideLink);
  if TRegEx.IsMatch(pTarget, RE_OUTSIDE, [roIgnoreCase]) then
  begin
    Result.Href:= pTarget;
    Result.IsOutside:= True;
    Exit;
  end;
  var Anchor: string;
  var Path:= WithoutAnchor(pTarget.Replace('%20', ' '), Anchor);
  if Path = '' then
  begin
    if Anchor <> '' then
      Result:= GuideLink(pGuide, pGuide, pTarget, Anchor, pLine);
    Exit;
  end;
  { a rooted path, a drive, a server or a scheme is no file of this folder }
  if Path.StartsWith('/') or Path.Contains('\') or Path.Contains(':') or not Path.EndsWith(MARKDOWN, True) then
    Exit;
  var Full: string;
  if not TryJoin(FolderOf(pGuide.Name), Path, Full) then
    Exit;
  var G: TGuide;
  if FByName.TryGetValue(Full.Substring(0, Length(Full) - Length(MARKDOWN)).ToLowerInvariant, G) then
    Exit(GuideLink(pGuide, G, pTarget, Anchor, pLine));
  AddProblem(pGuide.Path, pLine, pTarget, Nearest(Full.Substring(0, Length(Full) - Length(MARKDOWN))));
end;

function TSiteGuides.RegionHtml(pGuide: TGuide; const pName: string; pLine: Integer): string;
begin
  var Source: TGuideSource;
  var Why: string;
  if not FNames.TryRegion(pName, Source, Why) then
  begin
    AddProblem(pGuide.Path, pLine, 'region:' + pName, Why);
    Exit('');
  end;
  { RowHref gives an attribute that is escaped already }
  Result:= '<figure><figcaption>' + HtmlEscape(pName) + ' <a class="src" href="' + RowHref(Source.Path, Source.Line) + '">' +
    HtmlEscape(ExtractFileName(Source.Path)) + ':' + IntToStr(Source.Line) + '</a></figcaption><pre class="code">' +
    (if Source.Code.StartsWith(LF) then LF else '') + HtmlEscape(Source.Code) + '</pre></figure>' + LF;
end;

procedure TSiteGuides.RenderOne(pGuide: TGuide);
begin
  var Hooks: TGuideHooks;
  Hooks.NameLink:= function(const pTarget: string; pLine: Integer): TGuideLink
    begin
      Result:= NameLink(pGuide, pTarget, pLine);
    end;
  Hooks.AddressLink:= function(const pTarget: string; pLine: Integer): TGuideLink
    begin
      Result:= AddressLink(pGuide, pTarget, pLine);
    end;
  Hooks.Region:= function(const pRegion: string; pLine: Integer): string
    begin
      Result:= RegionHtml(pGuide, pRegion, pLine);
    end;
  pGuide.Page:= RenderGuide(pGuide.Text, Hooks, pGuide.IsTitleFromText);
end;

procedure TSiteGuides.Render(const pDbPath: string; pModel: TSiteModel);
begin
  FNames:= TGuideNames.Create(pDbPath, pModel);
  { the headings of all guides first: a link may lead to one in a later guide }
  for var G in FGuides do
    G.Page:= RenderGuide(G.Text, Default(TGuideHooks), G.IsTitleFromText);
  for var G in FGuides do
    RenderOne(G);
end;

function TSiteGuides.Pages(const pHomeFile, pHomeName: string): TArray<TSiteWikiPage>;
begin
  SetLength(Result, FGuides.Count);
  for var I:= 0 to FGuides.Count - 1 do
  begin
    var G:= FGuides[I];
    var W:= Default(TSiteWikiPage);
    W.Url:= G.Url;
    W.Title:= G.Title + ' -- guide';
    W.SearchName:= G.Title;
    W.SearchKind:= 'guide';
    W.SearchText:= G.Summary;
    W.SearchBody:= G.Page.Plain;
    var Side:= (if I > 0 then '<span>previous: ' + Link(UP + FGuides[I - 1].Url, FGuides[I - 1].Title) + '</span>' else '') +
      (if I < FGuides.Count - 1 then '<span>next: ' + Link(UP + FGuides[I + 1].Url, FGuides[I + 1].Title) + '</span>' else '');
    W.Header:= '  <div class="crumbs">' + Link(UP + pHomeFile, pHomeName) + ' / guide' +
      (if Side <> '' then '<span class="side">' + Side + '</span>' else '') + '</div>' + LF + '  <h1' +
      (if G.Page.TitleAnchor <> '' then ' id="' + HtmlEscape(G.Page.TitleAnchor) + '"' else '') + '>' + HtmlEscape(G.Title) + '</h1>' + LF;
    W.Body:= '<article class="guide">' + LF + G.Page.Html + '</article>' + LF;
    Result[I]:= W;
  end;
end;

function TSiteGuides.MentionedIn(pPage: TSitePage): string;
begin
  var List: TList<TGuide>;
  if not FMentions.TryGetValue(pPage, List) then
    Exit('');
  var Links: TArray<string>:= nil;
  for var G in List do
    Links:= Links + [Link(UP + G.Url, G.Title)];
  Result:= '<p class="rel guides"><span class="doc-label">mentioned in</span> ' + string.Join(', ', Links) + '</p>' + LF;
end;

function TSiteGuides.ListHtml: string;
begin
  Result:= '<h2>Guides</h2>' + LF + '<ul id="guides" class="tree">' + LF;
  for var G in FGuides do
    Result:= Result + '<li>' + Link(G.Url, G.Title) + '</li>' + LF;
  Result:= Result + '</ul>' + LF;
end;

function TSiteGuides.Count: Integer;
begin
  Result:= FGuides.Count;
end;

function TSiteGuides.Problems: TArray<string>;
begin
  Result:= FProblems.ToArray;
end;

function CheckGuides(const pDbPath, pDir: string; out pCount: Integer): TArray<string>;
begin
  var Guides:= TSiteGuides.Create(pDir);
  var Model:= TSiteModel.Create;
  try
    Model.LoadNames(pDbPath);
    Guides.Render(pDbPath, Model);
    pCount:= Guides.Count;
    Result:= Guides.Problems;
  finally
    Guides.Free;
    Model.Free;
  end;
end;

end.
