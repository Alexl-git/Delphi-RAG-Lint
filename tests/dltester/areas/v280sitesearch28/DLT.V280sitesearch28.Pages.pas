unit DLT.V280sitesearch28.Pages;

/// <summary>The search field on the pages that site and explorer --wiki write, tried from disk in a browser without a window.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>A generated site of tests\fixtures\sitesearch.</summary>
  [TestFixture]
  [Category('v280sitesearch28')]
  TDLSiteSearchPagesTest = class
  strict private
    FFx: TT4e7Fx;
    procedure Write(const pDir: string; const pMore: TArray<string> = nil);
    function Tree(const pDir: string): string;
  public
    /// <summary>Indexes the fixture and writes the site with source pages.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Hub, unit, class and source pages load the script once, by the right way; without it the page shows no field.</summary>
    [Test] procedure EveryPageLoadsTheScript;
    /// <summary>The pages of a wiki have the field too, and it finds an area.</summary>
    [Test] procedure WikiPagesToo;
    /// <summary>A long dotted name breaks inside a card, on the pages of a site and of a wiki: a phone does not scroll sideways.</summary>
    [Test] procedure LongNamesWrap;
    /// <summary>From disk: the slash, typing, arrows, Enter, Escape; a text with markup stays text; keys do not reach the chart.</summary>
    [Test] procedure FieldInABrowser;
    /// <summary>Two runs give the same bytes; files of an earlier run go, a file of somebody else in the folder stays.</summary>
    [Test] procedure SameFilesAndNoOldOnes;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process;

const
  NO_DOT = 'SKIP: no Graphviz on this machine';
  EDGE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
  { Edge writes the page and then sometimes does not end; the output counts, not the exit code }
  WALK_LIMIT_MS = 30000;
  { each step waits until what it expects is there; the result is written into the title }
  WALK =
    '<script>(async function(){const bad=[];window.onerror=function(m,f,l){bad.push("error "+m+" line "+l);};' + #10 +
    'const $=function(s){return document.querySelector(s);},all=function(s){return Array.from(document.querySelectorAll(s));},q=$("#q");' + #10 +
    'const until=async function(n,c){for(let i=0;i<60;i++){if(c())return;await new Promise(function(r){setTimeout(r,50);});}bad.push(n);};' + #10 +
    'const key=function(k,e){const v=new KeyboardEvent("keydown",{key:k,bubbles:true,cancelable:true});(e||document.activeElement).dispatchEvent(v);return v.defaultPrevented;};' + #10 +
    'const type=function(t){q.value=t;q.dispatchEvent(new Event("input",{bubbles:true}));};' + #10 +
    'const names=function(){return all("#results .hit-name").map(function(e){return e.textContent;}).join(" ");};' + #10 +
    'const chosen=function(){return all("#results li").findIndex(function(e){return e.getAttribute("aria-selected")==="true";});};' + #10 +
    'let zero=0;document.addEventListener("keydown",function(e){if(e.key==="0")zero++;});' + #10 +
    'if(all("#q").length!==1||!$("header").contains(q))bad.push("one field in the header");' + #10 +
    'if(!$(".found").hidden)bad.push("closed at first");' + #10 +
    'if(!key("/",document.body)||document.activeElement!==q)bad.push("slash");if(key("/"))bad.push("slash in the field is a letter");' + #10 +
    'type("load");await until("load",function(){return names()==="Load Load Load LoadMissing";});' + #10 +
    'await until("context",function(){const s=$("#results .sum");return s&&s.textContent.indexOf("Loads the bundle from a stream.")===0;});' + #10 +
    'if($("#results li").textContent.indexOf("methodTCallerBundle in Depot.Bundles")<0)bad.push("kind and unit "+$("#results li").textContent);' + #10 +
    'key("ArrowDown");key("ArrowDown");if(chosen()!==1||q.getAttribute("aria-activedescendant")!=="hit-1")bad.push("down "+chosen());' + #10 +
    'key("ArrowUp");key("ArrowUp");if(chosen()!==3)bad.push("up goes round "+chosen());key("0");if(zero)bad.push("a key reached the page");' + #10 +
    'key("Escape");if(!$(".found").hidden||q.value!=="load")bad.push("escape closes");key("Escape");if(q.value!==""||document.activeElement===q)bad.push("escape again");' + #10 +
    'q.focus();type("alert");await until("markup",function(){const s=$("#results .sum");return s&&s.textContent.indexOf("Shows a <script>alert(\"x\")</"+"script> & ''quotes'' as text.")===0;});' + #10 +
    'if($("#results script"))bad.push("markup was read");type("nosuchthing");await until("nothing",function(){return $(".found-note").textContent==="Nothing found";});' + #10 +
    'type("tcratelist.loadm");await until("one",function(){return names()==="LoadMissing";});key("Enter");' + #10 +
    'await until("enter",function(){return location.hash==="#m-LoadMissing";});if(!$(".found").hidden)bad.push("enter closes");' + #10 +
    'document.title="WALK "+(bad.length?bad.join("; "):"passed");})();</script>';

procedure TDLSiteSearchPagesTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v280sitesearchp');
  FFx.CopyFixture('tests\fixtures\sitesearch');
  var Res:= FFx.IndexProj(FFx.P('Depot.dproj'), FFx.P('d.sqlite'), []);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Write('s', ['--source']);
end;

procedure TDLSiteSearchPagesTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLSiteSearchPagesTest.Write(const pDir: string; const pMore: TArray<string>);
begin
  var Args: TArray<string>:= ['site', '--db', FFx.P('d.sqlite'), '--output', FFx.P(pDir)];
  var Res:= FFx.Run(Args + pMore);
  if (Res.Code = 1) and Res.Out.Contains('Graphviz') then
    Assert.Pass(NO_DOT);
  Assert.AreEqual(0, Res.Code, Res.Out);
end;

{ name and bytes of every file }
function TDLSiteSearchPagesTest.Tree(const pDir: string): string;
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

procedure TDLSiteSearchPagesTest.EveryPageLoadsTheScript;
begin
  var Pages:= 0;
  var Tag:= TRegEx.Create('<script src="((?:\.\./)?)search\.js"></script>');
  for var F in TDirectory.GetFiles(FFx.P('s'), '*.html', TSearchOption.soAllDirectories) do
  begin
    Inc(Pages);
    var Html:= TFile.ReadAllText(F);
    var Tags:= Tag.Matches(Html);
    Assert.AreEqual<Integer>(1, Tags.Count, F);
    Assert.AreEqual(not SameFileName(ExtractFileDir(F), FFx.P('s')), Tags[0].Groups[1].Value <> '', F);
    Assert.IsTrue(Tags[0].Index < Html.IndexOf('</header>'), F);
    Assert.DoesNotContain(Html, '<input', F);
  end;
  Assert.AreEqual(10, Pages, 'the hub, 3 units, 3 classes, 3 sources');
  Assert.IsTrue(FileExists(FFx.P('s\search.js')));
  Assert.IsFalse(TRegEx.IsMatch(FFx.Text('s\search.js'), 'https?:|innerHTML|\bfetch\(|XMLHttpRequest'), 'nothing from outside, nothing read as markup');
end;

procedure TDLSiteSearchPagesTest.WikiPagesToo;
begin
  var Res:= FFx.Run(['explorer', '--db', FFx.P('d.sqlite'), '--wiki', FFx.P('w')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Assert.Contains(FFx.Text('w\index.html'), '<script src="search.js">');
  Assert.Contains(FFx.Text('w\reference.html'), '<script src="search.js">');
  var Areas:= TDirectory.GetFiles(FFx.P('w\areas'));
  Assert.IsTrue(Length(Areas) > 0);
  for var F in Areas do
    Assert.Contains(TFile.ReadAllText(F), '<script src="../search.js">');
  Assert.Contains(FFx.Text('w\search-data\pages-0.js'), 'areas/' + ExtractFileName(Areas[0]));
  Assert.Contains(FFx.Text('w\search-data\index.js'), '"area"');
end;

procedure TDLSiteSearchPagesTest.LongNamesWrap;
begin
  var Res:= FFx.Run(['explorer', '--db', FFx.P('d.sqlite'), '--wiki', FFx.P('w')]);
  Assert.AreEqual(0, Res.Code, Res.Out);
  { the cards (.member) are inside main.site and take it from there }
  for var Dir in TArray<string>.Create('s', 'w') do
    Assert.IsTrue(TRegEx.IsMatch(FFx.Text(Dir + '\site.css'), '(?m)^\s*main\.site,\.crumbs\{overflow-wrap:anywhere;\}'), Dir);
end;

procedure TDLSiteSearchPagesTest.FieldInABrowser;
begin
  if not FileExists(EDGE) then
    Assert.Pass('SKIP: no Edge on this machine');
  var Page:= FFx.P('s\types\Depot.Lists.TCrateList.html');
  TFile.WriteAllText(Page, TFile.ReadAllText(Page) + WALK, TEncoding.ASCII);
  var Res:= TDLProcess.Run(EDGE, ['--headless=new', '--disable-gpu', '--window-size=1366,768', '--no-first-run', '--user-data-dir=' + FFx.P('edge'),
    '--virtual-time-budget=20000', '--dump-dom', 'file:///' + Page.Replace('\', '/')], FFx.P(''), WALK_LIMIT_MS);
  Assert.AreEqual('<title>WALK passed</title>', TRegEx.Match(Res.Both, '<title>[^<]*</title>').Value,
    'the title the walk wrote; another title: it did not finish');
end;

procedure TDLSiteSearchPagesTest.SameFilesAndNoOldOnes;
begin
  Write('t', ['--source']);
  Assert.IsTrue(Tree('s') = Tree('t'), 'a second folder');
  TFile.WriteAllText(FFx.P('t\search-index.js'), 'old');
  TFile.WriteAllText(FFx.P('t\search-data\texts-9.js'), 'old');
  Write('t', ['--source']);
  Assert.IsTrue(Tree('s') = Tree('t'), 'the old files are gone');
  TFile.WriteAllText(FFx.P('t\search-data\mine.js'), 'mine');
  Write('t', ['--source']);
  Assert.AreEqual('mine', FFx.Text('t\search-data\mine.js').Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLSiteSearchPagesTest);

end.
