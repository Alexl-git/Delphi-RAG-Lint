unit DLT.V290Guide29.Site;

/// <summary>site --guides, site --check-guides and explorer --wiki --guides on a small project with three guides.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The project tests\fixtures\siteguides and its folder guides.</summary>
  [TestFixture]
  [Category('v290guide29')]
  TDLGuideSiteTest = class
  strict private
    FFx: TT4e7Fx;
    function Site(const pDir: string; const pMore: TArray<string>): TC4Res;
    procedure Write(const pDir: string);
    function Check: TC4Res;
    function Article(const pFile: string): string;
    function Tree(const pDir: string): string;
  public
    /// <summary>Indexes the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Each guide is a page in the order of guides.json; names, overloads, a private field, other guides and headings lead to the right place.</summary>
    [Test] procedure PagesAndLinks;
    /// <summary>The class and the unit list the guides that link to them, the hub lists all; a site without guides holds none of it.</summary>
    [Test] procedure ReferenceLinksBack;
    /// <summary>The search data holds the title and the words of the guides.</summary>
    [Test] procedure SearchFindsGuides;
    /// <summary>The search field of a page finds a guide by a word of its text, in a browser without a window.</summary>
    [Test] procedure SearchInABrowser;
    /// <summary>A code block that names a region shows its lines as they are in the file now.</summary>
    [Test] procedure RegionFromTheSource;
    /// <summary>--check-guides: 0 without a dead link, 1 with one, with file, line and the nearest name; nothing is written.</summary>
    [Test] procedure CheckNamesTheDeadLinks;
    /// <summary>A dead link does not stop a build: it is counted and stays text.</summary>
    [Test] procedure BuildCountsDeadLinks;
    /// <summary>A name whose page --max-pages left out is no dead link.</summary>
    [Test] procedure CutPagesAreNoError;
    /// <summary>A second run writes nothing, one more edit writes one page, a fresh folder gets the same bytes, a guide that is gone goes.</summary>
    [Test] procedure WritesOnlyChanges;
    /// <summary>A later run without --guides removes the folder; a folder guides of somebody else is refused.</summary>
    [Test] procedure OwnsItsFolder;
    /// <summary>A wiki lists the guides on its first page and links back to it.</summary>
    [Test] procedure WikiToo;
    /// <summary>Wrong use: exit 2 and nothing written.</summary>
    [Test] procedure Refusals;
    /// <summary>A guide full of scripts and remote addresses: the whole page holds one script, its own, and none of the text runs.</summary>
    [Test] procedure HostileGuide;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.V290Guide29.Text;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';
  EDGE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
  EDGE_LIMIT_MS = 60000;
  ORDERS = '../types/Store.Orders.TOrderList.html';

procedure TDLGuideSiteTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v290guide29');
  FFx.CopyFixture('tests\fixtures\siteguides');
  var Res:= FFx.IndexProj(FFx.P('Store.dproj'), FFx.P('d.sqlite'), []);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

procedure TDLGuideSiteTest.TearDown;
begin
  FFx.Free;
end;

function TDLGuideSiteTest.Site(const pDir: string; const pMore: TArray<string>): TC4Res;
begin
  Result:= FFx.Run(TArray<string>.Create('site', '--db', FFx.P('d.sqlite'), '--output', FFx.P(pDir)) + pMore);
  if (Result.Code = 1) and Result.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
end;

procedure TDLGuideSiteTest.Write(const pDir: string);
begin
  var Res:= Site(pDir, ['--guides', FFx.P('guides')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

function TDLGuideSiteTest.Check: TC4Res;
begin
  Result:= FFx.Run(['site', '--db', FFx.P('d.sqlite'), '--guides', FFx.P('guides'), '--check-guides']);
end;

function TDLGuideSiteTest.Article(const pFile: string): string;
begin
  Result:= TRegEx.Match(FFx.Text(pFile), '(?s)<article.*</article>').Value;
  Assert.AreNotEqual('', Result, pFile);
end;

{ name and bytes of every file }
function TDLGuideSiteTest.Tree(const pDir: string): string;
begin
  var Lines:= TStringList.Create;
  try
    for var F in TDirectory.GetFiles(FFx.P(pDir), '*', TSearchOption.soAllDirectories) do
      Lines.Add(F.Substring(Length(FFx.P(pDir))) + '=' + TFile.ReadAllText(F));
    Lines.Sort;
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TDLGuideSiteTest.PagesAndLinks;
begin
  Write('s');
  Assert.AreEqual<Integer>(3, Length(TDirectory.GetFiles(FFx.P('s\guides'))));
  var Start:= Article('s\guides\start.html');
  Assert.Contains(FFx.Text('s\guides\start.html'), '<h1 id="g-getting-started">Getting started</h1>');
  Assert.DoesNotContain(Start, 'Getting started', 'the title is not there twice');
  Assert.Contains(Start, '<a href="' + ORDERS + '"><code>Store.Orders.TOrderList</code></a>');
  Assert.Contains(Start, '<a href="' + ORDERS + '#m-Add-2"><code>Store.Orders.TOrderList.Add(string; Integer)</code></a>');
  Assert.Contains(Start, '<a href="' + ORDERS + '#m-Add">the short form</a>');
  Assert.Contains(Start, '<a href="' + ORDERS + '#m-PackOldest">');
  Assert.Contains(Start, '<a href="packing.html#g-by-hand">how to pack</a>');
  Assert.Contains(Start, '<a href="admin_backup.html">Backup</a>');
  Assert.Contains(FFx.Text('s\guides\packing.html'), '>How to pack</h1>', 'the title of guides.json');
  var Backup:= Article('s\guides\admin_backup.html');
  Assert.Contains(Backup, '<a href="' + ORDERS + '"><code>Store.Orders.TOrderList.FCount</code></a>');
  Assert.Contains(Backup, '<a href="start.html">the start</a>');
  { every address of the guides exists, with its anchor }
  for var F in TDirectory.GetFiles(FFx.P('s\guides')) do
    for var M in TRegEx.Matches(TFile.ReadAllText(F), 'href="((?!draglint|\.\./site\.css)[^"#]*)(?:#([^"]*))?"') do
    begin
      var Target:= if M.Groups[1].Value = '' then F else TPath.GetFullPath(TPath.Combine(ExtractFileDir(F), M.Groups[1].Value.Replace('/', '\')));
      Assert.IsTrue(FileExists(Target), M.Value);
      if M.Groups.Count > 2 then
        Assert.Contains(TFile.ReadAllText(Target), ' id="' + M.Groups[2].Value + '"', M.Value);
    end;
  Assert.IsTrue(FFx.Text('s\guides\start.html').Contains('next: <a href="../guides/packing.html">How to pack</a>'));
end;

procedure TDLGuideSiteTest.ReferenceLinksBack;
begin
  Write('s');
  Assert.Contains(FFx.Text('s\types\Store.Orders.TOrderList.html'), 'mentioned in</span> <a href="../guides/start.html">Getting started</a>, ' +
    '<a href="../guides/admin_backup.html">Backup</a></p>');
  Assert.Contains(FFx.Text('s\units\Store.Orders.html'), 'mentioned in</span> <a href="../guides/packing.html">How to pack</a></p>');
  Assert.IsTrue(TRegEx.IsMatch(FFx.Text('s\index.html'), '(?s)id="guides".*start\.html.*packing\.html.*admin_backup\.html.*id="tree"'));
  Assert.AreEqual(0, Site('plain', []).Code);
  { the scratch folder has the word in its name, so not just the word }
  Assert.IsFalse(TRegEx.IsMatch(Tree('plain'), 'guides[/\\]|mentioned in|\.guide\b|id="guides"|with guide pages'), 'a site without guides is as before');
end;

procedure TDLGuideSiteTest.SearchFindsGuides;
begin
  Write('s');
  Assert.Contains(FFx.Text('s\search-data\pages-0.js'), 'guides/start.html');
  Assert.Contains(FFx.Text('s\search-data\index.js'), '"guide"');
  Assert.Contains(FFx.Text('s\search-data\words-0.js'), 'quokka|');
  Assert.Contains(FFx.Text('s\search-data\names-0.js'), 'How to pack|');
  Assert.Contains(FFx.Text('s\search-index.json'), '"n":"Getting started","q":"Getting started","k":"guide","u":"guides/start.html"');
end;

procedure TDLGuideSiteTest.SearchInABrowser;
const
  WALK = '<script>(async function(){const q=document.querySelector("#q");q.focus();q.value="quokka";q.dispatchEvent(new Event("input",{bubbles:true}));' +
    'let t="";for(let i=0;i<100&&!t;i++){await new Promise(function(r){setTimeout(r,50);});const e=document.querySelector("#results li");t=e?e.textContent:"";}' +
    'document.title="FOUND "+t;})();</script>';
begin
  if not FileExists(EDGE) then
    Assert.Pass('SKIP: no Edge on this machine');
  Write('s');
  var Page:= FFx.P('s\units\Store.Orders.html');
  TFile.WriteAllText(Page, TFile.ReadAllText(Page) + WALK, TEncoding.ASCII);
  var Res:= TDLProcess.Run(EDGE, ['--headless=new', '--disable-gpu', '--no-first-run', '--user-data-dir=' + FFx.P('edge'), '--virtual-time-budget=20000',
    '--dump-dom', 'file:///' + Page.Replace('\', '/')], FFx.P(''), EDGE_LIMIT_MS);
  Assert.IsTrue(TRegEx.IsMatch(Res.Both, '<title>FOUND Getting started\s*guide'), TRegEx.Match(Res.Both, '<title>[^<]*</title>').Value);
end;

procedure TDLGuideSiteTest.RegionFromTheSource;
begin
  Write('s');
  var Start:= Article('s\guides\start.html');
  Assert.Contains(Start, '<pre class="code">var Orders:= TOrderList.Create;'#10'try'#10'  if Orders &lt;&gt; nil then'#10 +
    '    Orders.Add(''&lt;first&gt; &amp; &quot;best&quot;'', 1);'#10'finally'#10'  Orders.Free;'#10'end;</pre>');
  Assert.Contains(Start, 'Store.Orders.pas:36</a>');
  AssertOnlyOwnMarkup(Start, 'region');
  FFx.Put('Store.Orders.pas', FFx.Text('Store.Orders.pas').Replace('if Orders <> nil then', 'if Assigned(Orders) then'));
  Write('s');
  Assert.Contains(Article('s\guides\start.html'), 'if Assigned(Orders) then');
end;

procedure TDLGuideSiteTest.CheckNamesTheDeadLinks;
begin
  var Before:= Tree('');
  var Res:= Check;
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '3 guide(s) checked, 0 link(s) without a target');
  Assert.AreEqual(Before, Tree(''), 'nothing is written');
  { one line for each kind; the class was renamed in the text, not in the source }
  FFx.Put('guides\bad.md', '# Bad'#13#10#13#10'[[Store.Orders.TOrderLst]] and'#13#10'[[Store.Orders.TOldList.PackOldest]]'#13#10 +
    '[[Store.Orders.TOrderList.Add(Integer)]]'#13#10'[[guide:startt]]'#13#10'[x](packing.md#by-hnd)'#13#10'[x](admin/nobackup.md)'#13#10#13#10 +
    '```region:Store.Orders.Open the shop'#13#10'old text'#13#10'```'#13#10'[[Zebra]] `[[Store.Orders.TInCode]]`');
  Res:= Check;
  Assert.AreEqual(1, Res.Code, Res.Out);
  var Bad:= FFx.P('guides\bad.md');
  for var Line in TArray<string>.Create('(3): Store.Orders.TOrderLst, nearest: Store.Orders.TOrderList', '(4): Store.Orders.TOldList.PackOldest, nearest: Store.Orders.TOrderList.PackOldest',
    '(5): Store.Orders.TOrderList.Add(Integer), nearest: Store.Orders.TOrderList.Add() or Store.Orders.TOrderList.Add(string; integer)', '(6): guide:startt, nearest: guide:start',
    '(7): packing.md#by-hnd, nearest: #by-hand', '(8): admin/nobackup.md, nearest: guide:admin/backup',
    '(10): region:Store.Orders.Open the shop, nearest: Store.Orders.Open the store', '(13): Zebra, no such name') do
    Assert.Contains(Res.Out, Bad + Line);
  Assert.Contains(Res.Out, '4 guide(s) checked, 8 link(s) without a target');
end;

procedure TDLGuideSiteTest.BuildCountsDeadLinks;
begin
  FFx.Put('guides\bad.md', '[[Store.Orders.TOrderLst]]');
  var Res:= Site('s', ['--guides', FFx.P('guides')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '4 guide page(s); 1 link(s) without a target');
  Assert.AreEqual('<p><code>Store.Orders.TOrderLst</code></p>', TRegEx.Match(Article('s\guides\bad.html'), '<p>.*</p>').Value);
end;

procedure TDLGuideSiteTest.CutPagesAreNoError;
begin
  var Res:= Site('s', ['--guides', FFx.P('guides'), '--max-pages', '1']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(Res.Out, '3 guide page(s); 0 link(s) without a target');
end;

procedure TDLGuideSiteTest.WritesOnlyChanges;
begin
  Write('s');
  Write('t');
  Assert.AreEqual(Tree('s'), Tree('t'), 'two fresh folders');
  var Res:= Site('s', ['--guides', FFx.P('guides')]);
  Assert.Contains(Res.Out, 'site: 0 page(s) written');
  FFx.Put('guides\packing.md', FFx.Text('guides\packing.md') + 'One more line.');
  Res:= Site('s', ['--guides', FFx.P('guides')]);
  Assert.Contains(Res.Out, 'site: 1 page(s) written');
  TFile.Delete(FFx.P('guides\admin\backup.md'));
  Res:= Site('s', ['--guides', FFx.P('guides')]);
  Assert.Contains(Res.Out, '1 removed');
  Assert.IsFalse(FileExists(FFx.P('s\guides\admin_backup.html')));
  Write('u');
  Assert.AreEqual(Tree('s'), Tree('u'), 'the same as a fresh folder');
end;

procedure TDLGuideSiteTest.OwnsItsFolder;
begin
  Assert.AreEqual(0, Site('s', []).Code);
  var Plain:= Tree('s');
  Write('s');
  Assert.AreEqual(0, Site('s', []).Code);
  Assert.IsFalse(DirectoryExists(FFx.P('s\guides')));
  Assert.AreEqual(Plain, Tree('s'));
  FFx.Put('s\guides\mine.html', 'mine');
  var Res:= Site('s', ['--guides', FFx.P('guides')]);
  Assert.AreEqual(2, Res.Code, Res.Out);
  Assert.AreEqual('mine', FFx.Text('s\guides\mine.html').Trim);
end;

procedure TDLGuideSiteTest.WikiToo;
begin
  var Res:= FFx.Run(['explorer', '--db', FFx.P('d.sqlite'), '--wiki', FFx.P('w'), '--guides', FFx.P('guides')]);
  if (Res.Code = 1) and Res.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(FFx.Text('w\index.html'), '<a href="guides/start.html">Getting started</a>');
  Assert.Contains(FFx.Text('w\reference.html'), '<a href="guides/start.html">Getting started</a>');
  Assert.Contains(FFx.Text('w\guides\start.html'), '<a href="../index.html">overview</a> / guide');
  Assert.Contains(FFx.Text('w\types\Store.Orders.TOrderList.html'), 'mentioned in');
  Assert.AreEqual(2, FFx.Run(['explorer', '--db', FFx.P('d.sqlite'), '--output', FFx.P('e.html'), '--guides', FFx.P('guides')]).Code, 'only with --wiki');
end;

procedure TDLGuideSiteTest.Refusals;
begin
  Assert.AreEqual(2, Site('s', ['--guides', FFx.P('nowhere')]).Code);
  TDirectory.CreateDirectory(FFx.P('empty'));
  Assert.AreEqual(2, Site('s', ['--guides', FFx.P('empty')]).Code);
  Assert.AreEqual(2, Site('s', ['--guides', FFx.P('guides'), '--check-guides']).Code, 'the check has no output');
  Assert.AreEqual(2, FFx.Run(['site', '--db', FFx.P('d.sqlite'), '--check-guides']).Code, 'the check needs the folder');
  FFx.Put('guides\guides.json', '{"start.md": 1');
  Assert.AreEqual(2, Site('s', ['--guides', FFx.P('guides')]).Code, 'no JSON list');
  Assert.IsFalse(DirectoryExists(FFx.P('s')));
  FFx.Put('guides\guides.json', '["start.md",'#13#10'"packng.md"]');
  var Res:= Check;
  Assert.AreEqual(1, Res.Code, Res.Out);
  Assert.Contains(Res.Out, 'guides.json(2): packng.md, nearest: guide:packing');
end;

procedure TDLGuideSiteTest.HostileGuide;
const
  BAD = '# <script>document.title="RUN"</script>'#13#10#13#10'<script>document.title="RUN"</script>'#13#10'<img src=x onerror="document.title=''RUN''">'#13#10 +
    '![p](https://evil.example/p.png) [x](javascript:document.title="RUN") [y](https://ok.example/"onfocus="document.title=''RUN''" autofocus=")'#13#10#13#10 +
    '```"><script>document.title="RUN"</script>'#13#10'</pre><script>document.title="RUN"</script>'#13#10'```'#13#10'[[Store.Orders.TOrderList|<script>document.title="RUN"</script>]]';
begin
  FFx.Put('guides\bad.md', BAD);
  FFx.Put('guides\guides.json', '[{"file": "start.md", "title": "</title><script>document.title=\"RUN\"</script>"}]');
  Write('s');
  { every page: the title of the guide stands on the hub, the class page and its neighbours too; in the search data it is a string }
  for var F in TDirectory.GetFiles(FFx.P('s'), '*.html', TSearchOption.soAllDirectories) do
    Assert.IsFalse(TRegEx.IsMatch(TFile.ReadAllText(F), '<script>|<img|<[^>]*\son\w+='), F);
  for var F in TDirectory.GetFiles(FFx.P('s\guides')) do
  begin
    var Html:= TFile.ReadAllText(F);
    AssertOnlyOwnMarkup(TRegEx.Match(Html, '(?s)<article.*</article>').Value, F);
    Assert.AreEqual<Integer>(1, TRegEx.Matches(Html, '<script').Count, F);
    Assert.IsFalse(TRegEx.IsMatch(Html, '\bsrc="(?!\.\./search\.js")'), F);
  end;
  if not FileExists(EDGE) then
    Exit;
  var Res:= TDLProcess.Run(EDGE, ['--headless=new', '--disable-gpu', '--no-first-run', '--user-data-dir=' + FFx.P('edge'), '--virtual-time-budget=3000',
    '--dump-dom', 'file:///' + FFx.P('s\guides\bad.html').Replace('\', '/')], FFx.P(''), EDGE_LIMIT_MS);
  var Title:= TRegEx.Match(Res.Both, '<title>([^<]*)</title>');
  Assert.IsTrue(Title.Success, 'the browser gave no page');
  Assert.AreNotEqual('RUN', Title.Groups[1].Value);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLGuideSiteTest);

end.
