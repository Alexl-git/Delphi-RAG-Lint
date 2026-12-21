unit DLT.Explpage.Page;

/// <summary>ExplorerPageHtml and ExplorerScript: what stands in the page, and one walk through it in a real browser.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The page of the project explorer.</summary>
  [TestFixture]
  [Category('explpage')]
  TDLExplorerPageTest = class
  public
    /// <summary>The map has one box for each area, with its size and its most used units, and one drawn arrow for each arrow.</summary>
    [Test] procedure MapDrawsBoxesAndArrows;
    /// <summary>Names of the model are text everywhere: box, arrow tip, heading, list without script.</summary>
    [Test] procedure NamesAreEscaped;
    /// <summary>A full map shows one arrow for each box at first; a small map shows all.</summary>
    [Test] procedure FullMapStartsWithTheStrongestArrows;
    /// <summary>40 areas in ten layers fit a window of 1366 x 768 with letters that can be read; the second line of a box names
    /// the folder and the most used unit.</summary>
    [Test] procedure WholeMapFitsOneScreen;
    /// <summary>The day of the index is there in words, and nothing when it is unknown; the raw fingerprint is not shown.</summary>
    [Test] procedure IndexDateInWords;
    /// <summary>Two maps of one folder have two addresses.</summary>
    [Test] procedure MapAddressesDiffer;
    /// <summary>Without paths there is no choice of an editor; with paths there is.</summary>
    [Test] procedure EditorChoiceNeedsPaths;
    /// <summary>Without a tour there is no tour tab, no button and no empty tour.</summary>
    [Test] procedure NoTourNoTab;
    /// <summary>Every element id the script asks for is on the page; the script is 7-bit and cannot end its element.</summary>
    [Test] procedure ScriptFindsItsElements;
    /// <summary>Edge opens the page, an area, a unit, a class, goes back, searches, and walks the tour without a script error.
    /// Skipped where Edge is not installed.</summary>
    [Test] procedure WalkInTheBrowser;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4e7.Common,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Map,
  DRagLint.Explorer.Share,
  DRagLint.Explorer.Script,
  DRagLint.Explorer.Html,
  DRagLint.Explorer.TourHtml,
  DRagLint.Explorer.Page;

const
  EDGE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
  { Edge writes the page and then sometimes does not end; the output counts, not the exit code }
  WALK_LIMIT_MS = 30000;
  WALK_END = '</body></html>';
  { each step waits for the address change before it looks; the result is written into the title }
  WALK =
    '<script>(async function(){const bad=[];window.onerror=function(m,f,l){bad.push("error "+m+" line "+l);};' +
    'const $=function(q){return document.querySelector(q);},wait=function(){return new Promise(function(r){setTimeout(r,60);});};' +
    'const ok=function(n,c){if(!c)bad.push(n);};const key=function(k,e){(e||document.body).dispatchEvent(new KeyboardEvent("keydown",{key:k,bubbles:true,cancelable:true}));};' +
    'const click=async function(q,d){const e=$(q);if(!e){bad.push("missing "+q);return;}e.dispatchEvent(new MouseEvent("click",{bubbles:true,cancelable:true,detail:d||0}));await wait();};' +
    'try{await wait();ok("starts with the map",!$("#map").hidden&&$(".map.on .box"));ok("guide",$("#panel").textContent.includes("How to read the map"));' +
    'await click(".box[data-b=\"1\"]",1);ok("details of core",$("#panel h2").textContent==="core"&&$(".box.sel"));ok("its arrow",$(".e.in"));' +
    'await click(".e[data-e=\"1\"]",1);ok("arrow",$("#panel h2").textContent==="ui uses core"&&$("#panel").textContent.includes("line 6"));' +
    'key("Escape");ok("nothing selected",!$(".box.sel")&&$("#panel").textContent.includes("How to read the map"));' +
    'await click(".box[data-b=\"1\"]",1);await click("#panel .btn.main");ok("area view",location.hash==="#area=core"&&$("#view h2").textContent==="core");' +
    'await click("#view .mid a");ok("unit view",location.hash==="#unit=core/Book.pas"&&$("#view").textContent.includes("14 calls"));' +
    'ok("a calls-only link is not counted as a use",$("#view .cols").lastChild.textContent.startsWith("Uses 2 unitsand 1 more by calls only"));' +
    'ok("markup is text",$("#view").textContent.includes("<script>alert(1)"));' +
    'await click("#view .mid li a");ok("class",$("#panel h2").textContent==="TBook"&&$("#panel").textContent.includes("One order book."));' +
    'ok("source link",$("#panel a.src").getAttribute("href")==="draglint:"+"//open?file=C%3A%5CWork%5CSample%5Ccore%5CBook.pas&line=10");' +
    '$("#editor").selectedIndex=1;$("#editor").onchange();ok("other editor",$("#panel a.src").getAttribute("href")==="vscode:"+"//file/C:/Work/Sample/core/Book.pas:10");' +
    'history.back();await wait();await wait();ok("back",location.hash==="#unit=core/Book.pas"&&$("#panel h2").textContent==="Book");' +
    'key("Escape");await wait();ok("up to the area",location.hash==="#area=core");key("Escape");await wait();ok("up to the map",!$("#map").hidden&&$(".box.sel"));' +
    'await click("#zoom");ok("larger map",$("#map").classList.contains("big")&&$("#zoom").textContent==="Whole map");await click("#zoom");' +
    'ok("whole map on one screen",$(".map.on svg").getBoundingClientRect().bottom<=innerHeight);' +
    'key("/");ok("search has the focus",document.activeElement.id==="search");$("#search").value="mainw";$("#search").oninput();' +
    'ok("found",$("#hits li").textContent.startsWith("MainWindow"));key("Enter",$("#search"));await wait();ok("search opens it",location.hash==="#unit=ui/MainWindow.pas");' +
    'await click("#tab-tour");ok("tour",$("#step-1").classList.contains("on")&&$("#panel").hidden);key("ArrowRight");await wait();ok("next step",location.hash==="#tour=2"&&$("#step-2").classList.contains("on"));' +
    'key("ArrowRight");await wait();ok("end of the tour",location.hash==="#tour=2");' +
    'location.hash="#unit=no/such.pas";await wait();ok("unknown address shows the map",!$("#map").hidden);}catch(e){bad.push("stopped: "+e.message);}' +
    'document.title="WALK "+(bad.length?bad.join("; "):"passed");})();</script>';

function PageOf(const pModel: TExplorerModel): string;
begin
  Result:= ExplorerPageHtml(pModel, TourHtml(pModel));
end;

{ the page without its data and script, where a name is never JSON text }
function MarkupOf(const pPage: string): string;
begin
  Result:= pPage.Substring(0, pPage.IndexOf('<script type="application/json"'));
  Result:= Result.Substring(Result.IndexOf('</head>'));
end;

procedure TDLExplorerPageTest.MapDrawsBoxesAndArrows;
begin
  var Model:= TExplorerFixture.SampleModel;
  var Page:= MarkupOf(PageOf(Model));
  Assert.AreEqual(Integer(Length(Model.Maps[0].Boxes)), TRegEx.Matches(Page, '<a class="box"').Count, 'boxes');
  Assert.AreEqual(Integer(Length(Model.Maps[0].Arrows)), TRegEx.Matches(Page, '<g class="e ').Count, 'arrows');
  Assert.Contains(Page, 'href="#area=core" data-b="1" aria-label="core, 3 units"');
  Assert.IsTrue(TRegEx.IsMatch(Page, 'core, 3 units\. Folder core\.</title>.*>Book</text>.*>Price</text>.*>Store</text>'), 'the most used units');
  Assert.Contains(Page, '<title>. uses ui: 2 uses entries</title>');
  Assert.Contains(Page, '>Foundation</text>');
end;

procedure TDLExplorerPageTest.NamesAreEscaped;
const
  NAME = 'a<b>"&''c';
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Project:= NAME;
  Model.Areas[1].Name:= NAME;
  Model.Areas[1].Rule:= NAME;
  Model.Maps[0].Boxes[1].Name:= NAME;
  Model.Units[0].Name:= NAME;
  Model.Facts.ReadmeTitle:= NAME;
  var Page:= PageOf(Model);
  Assert.DoesNotContain(Page, 'a<b>');
  Assert.IsTrue(TRegEx.Matches(MarkupOf(Page), 'a&lt;b&gt;&quot;&amp;').Count > 5, 'the name is there as text');
end;

{ pCount areas, each uses all areas after it }
function ChainModel(pCount: Integer): TExplorerModel;
begin
  Result:= Default(TExplorerModel);
  SetLength(Result.Units, pCount);
  SetLength(Result.Areas, pCount);
  for var A:= 0 to pCount - 1 do
  begin
    Result.Units[A].Name:= 'U' + IntToStr(A);
    Result.Units[A].RelPath:= Result.Units[A].Name + '.pas';
    Result.Units[A].Area:= A;
    Result.Areas[A].Id:= 'a' + IntToStr(A);
    Result.Areas[A].Name:= Result.Areas[A].Id;
    Result.Areas[A].Folder:= Result.Areas[A].Id;
    Result.Areas[A].Units:= [A];
    for var T:= A + 1 to pCount - 1 do
    begin
      var Link:= Default(TExplorerLink);
      Link.FromUnit:= A;
      Link.ToUnit:= T;
      Link.UsesCount:= T;
      Result.Links:= Result.Links + [Link];
    end;
  end;
  LayOutMap(Result);
end;

procedure TDLExplorerPageTest.FullMapStartsWithTheStrongestArrows;
begin
  var Small:= MarkupOf(PageOf(ChainModel(5)));
  Assert.AreEqual(10, TRegEx.Matches(Small, '<g class="e forward rest"').Count, 'a small map shows all');
  var Full:= MarkupOf(PageOf(ChainModel(10)));
  Assert.AreEqual(45, TRegEx.Matches(Full, '<g class="e ').Count, 'all are in the page');
  Assert.AreEqual(9, TRegEx.Matches(Full, '<g class="e forward rest"').Count, 'one for each box that uses another');
  Assert.IsTrue(TRegEx.IsMatch(Full, 'e forward rest"[^>]*><title>a0 uses a9:'), 'the strongest');
end;

procedure TDLExplorerPageTest.WholeMapFitsOneScreen;
const
  LAYERS = 10;
  LEAST_SCALE = 0.75; { a hard case: 31 of the boxes are in one layer }
begin
  var Model:= ChainModel(LAYERS);
  for var A:= LAYERS to 39 do
  begin
    Model.Units:= Model.Units + [Model.Units[0]];
    Model.Units[A].Area:= A;
    Model.Units[A].Name:= 'Deep.Name.Of.Unit' + IntToStr(A);
    Model.Areas:= Model.Areas + [Model.Areas[0]];
    Model.Areas[A].Name:= 'v' + IntToStr(A);
    Model.Areas[A].Folder:= 'src/lint/v' + IntToStr(A);
    Model.Areas[A].Units:= [A];
  end;
  LayOutMap(Model);
  var Page:= MarkupOf(PageOf(Model));
  var Box:= TRegEx.Match(Page, 'viewBox="0 0 (\d+) (\d+)" style');
  Assert.IsTrue((StrToInt(Box.Groups[1].Value) * LEAST_SCALE <= 960) and (StrToInt(Box.Groups[2].Value) * LEAST_SCALE <= 620), Box.Value);
  Assert.Contains(Page, '>v39</text>');
  Assert.IsTrue(TRegEx.IsMatch(Page, '>src/lint: [A-Za-z.]*Unit39</text>'), 'folder and most used unit');
end;

procedure TDLExplorerPageTest.IndexDateInWords;
const
  NOON = 1797768000; { 2026-12-20 12:00 UTC }
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Fingerprint:= 'v=1;schema=2';
  Assert.DoesNotContain(MarkupOf(PageOf(Model)), 'Indexed on');
  Model.IndexedUnix:= NOON;
  Assert.Contains(MarkupOf(PageOf(Model)), 'Indexed on 20 December 2026 (UTC).');
  Assert.DoesNotContain(MarkupOf(PageOf(Model)), 'v=1;schema');
end;

procedure TDLExplorerPageTest.MapAddressesDiffer;
begin
  var Model:= TExplorerFixture.SampleModel;
  Model.Maps:= [Model.Maps[0], Model.Maps[0]];
  Model.Maps[0].Folder:= 'a b/c';
  Model.Maps[1].Folder:= 'a b/c';
  Assert.AreEqual('#map=a%20b/c', MapHash(Model, 0));
  Assert.AreEqual('#map=a%20b/c~1', MapHash(Model, 1));
  Assert.Contains(PageOf(Model), '<section class="map" id="map=a%20b/c~1">');
end;

procedure TDLExplorerPageTest.EditorChoiceNeedsPaths;
begin
  var Model:= TExplorerFixture.SampleModel;
  Assert.Contains(PageOf(Model), '<select id="editor">');
  MakeShareable(Model);
  Assert.DoesNotContain(PageOf(Model), '<select id="editor">');
end;

procedure TDLExplorerPageTest.NoTourNoTab;
begin
  var Model:= TExplorerFixture.SampleModel;
  Assert.Contains(PageOf(Model), 'Take the tour (1 step)');
  Model.Tour:= nil;
  var Page:= MarkupOf(PageOf(Model));
  Assert.DoesNotContain(Page, 'id="tour"');
  Assert.DoesNotContain(Page, '#tour=');
end;

procedure TDLExplorerPageTest.ScriptFindsItsElements;
begin
  var Page:= MarkupOf(PageOf(TExplorerFixture.SampleModel)) + ' id="explorer-data" id="explorer-routines" id="wiki-links"'; { the last is written only for a wiki: the script asks for it and takes none as no links }
  var Asked:= TRegEx.Matches(ExplorerScript, '\$\("([a-z-]+)"\)');
  Assert.IsTrue(Asked.Count > 10, 'control: the script asks for elements');
  for var M in Asked do
    Assert.Contains(Page, 'id="' + M.Groups[1].Value + '"');
  Assert.IsFalse(TRegEx.IsMatch(ExplorerScript, '</script|[^\x0A\x20-\x7E]'), 'plain 7-bit script');
  Assert.IsFalse(TRegEx.IsMatch(ExplorerScript, 'innerHTML|insertAdjacentHTML|document\.write|\beval\b|fetch\('), 'texts go in as text');
end;

procedure TDLExplorerPageTest.WalkInTheBrowser;
begin
  if not FileExists(EDGE) then
    Assert.Pass('SKIP: Edge is not installed');
  var Model:= TExplorerFixture.SampleModel;
  Model.Tour:= Model.Tour + [Model.Tour[0]];
  var CallsOnly:= Model.Links[0];
  CallsOnly.ToUnit:= 4;
  CallsOnly.UsesCount:= 0;
  Model.Links:= Model.Links + [CallsOnly];
  var Fx:= TT4e7Fx.Create('explpage');
  try
    Fx.Put('walk.html', PageOf(Model).Replace(WALK_END, WALK + WALK_END));
    var Res:= TDLProcess.Run(EDGE, ['--headless=new', '--disable-gpu', '--window-size=1366,768', '--no-first-run', '--user-data-dir=' + Fx.P('edge'),
      '--virtual-time-budget=20000', '--dump-dom', 'file:///' + Fx.P('walk.html').Replace('\', '/')], Fx.P(''), WALK_LIMIT_MS);
    var Title:= TRegEx.Match(Res.Both, '<title>[^<]*</title>').Value;
    Assert.AreEqual('<title>WALK passed</title>', Title, 'the title the walk wrote; another title: it did not finish');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerPageTest);

end.
