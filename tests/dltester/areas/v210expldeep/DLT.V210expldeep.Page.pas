unit DLT.V210expldeep.Page;

/// <summary>The short forms of the page data, and a walk through routines and colours in a real browser.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Routines and colours on the page.</summary>
  [TestFixture]
  [Category('v210expldeep')]
  TDLExplorerDeepPageTest = class
  public
    /// <summary>The routine texts: names, runs of one class, line steps, body lines, decision points, call steps, all in base 36.</summary>
    [Test] procedure RoutineTextsAreShort;
    /// <summary>The page data gives a path only when it is not root + id, and needs less room than the full JSON.</summary>
    [Test] procedure PageDataIsShort;
    /// <summary>A measure can be chosen only when its numbers were read.</summary>
    [Test] procedure OnlyKnownMeasuresAreOffered;
    /// <summary>Edge opens a class, goes from routine to routine, opens an overload, goes up again, finds a routine by name, colours the map
    /// by every measure and keeps the choice in the address. Skipped where Edge is not installed.</summary>
    [Test] procedure WalkInTheBrowser;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4e7.Common,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Types,
  DRagLint.Explorer.Html,
  DRagLint.Explorer.TourHtml,
  DRagLint.Explorer.Page;

const
  EDGE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
  WALK_LIMIT_MS = 30000; { Edge writes the page and then sometimes does not end }
  WALK_END = '</body></html>';
  WALK =
    '<script>(async function(){const bad=[];window.onerror=function(m,f,l){bad.push("error "+m+" line "+l);};' +
    'const $=function(q){return document.querySelector(q);},all=function(q){return Array.from(document.querySelectorAll(q)).map(function(e){return e.textContent;}).join("|");};' +
    'const wait=function(){return new Promise(function(r){setTimeout(r,60);});},ok=function(n,c){if(!c)bad.push(n);};' +
    'const go=async function(h){location.hash=h;await wait();},click=async function(q){const e=$(q);if(!e){bad.push("missing "+q);return;}e.click();await wait();};' +
    'const key=async function(k,e){(e||document.body).dispatchEvent(new KeyboardEvent("keydown",{key:k,bubbles:true,cancelable:true}));await wait();};' +
    'const colour=async function(v){$("#colour").value=v;$("#colour").onchange();await wait();},box=function(b){return $(".map.on .box[data-b=\""+b+"\"]");};' +
    'try{await wait();await go("#unit=core/Book.pas&class=TBook");' +
    'ok("class "+all(".mid .name"),$("#view h2").textContent==="TBook"&&all(".mid li a")==="Add|Add|Total");' +
    'ok("callers of the class",$("#view .cols").firstChild.textContent.includes("1 routineTMainWindowMainWindow"));' +
    'ok("calls of the class",$("#view .cols").lastChild.textContent.includes("1 routineTStoreStore")&&$("#view .cols").lastChild.textContent.includes("1 routinePriceroutines outside classes"));' +
    'await click(".mid li:nth-child(2) a");ok("overload "+location.hash,location.hash==="#unit=core/Book.pas&class=TBook&routine=Add~2"&&$("#view h2").textContent==="TBook.Add");' +
    'ok("its facts "+all(".mid .facts span"),all(".mid .facts span")==="Body|40 lines|Decision points|12, more than 10: hard to test|Called by|1 routine|Calls|2 routines");' +
    'ok("source",$("#panel a.src").getAttribute("href").endsWith("&line=60"));' +
    'ok("sides",$("#view .cols").firstChild.textContent==="Called by 1 routineTMainWindow.ShowMainWindow"&&$("#view .cols").lastChild.textContent==="Calls 2 routinesTodayPriceTStore.LoadStore");' +
    'await click("#view .cols .col:last-child li:last-child a");ok("one step on "+location.hash,location.hash==="#unit=data/Store.pas&class=TStore&routine=Load"&&$("#view .cols").firstChild.textContent.includes("TBook.Add"));' +
    'await key("Escape");ok("up to the class",location.hash==="#unit=data/Store.pas&class=TStore");await key("Escape");ok("up to the unit",location.hash==="#unit=data/Store.pas");' +
    'await go("#unit=core/Price.pas");ok("routines outside classes",$(".mid").textContent.includes("Routines outside these classes (1)"));' +
    'await click(".mid li a");ok("free routine",$("#view h2").textContent==="Today"&&location.hash==="#unit=core/Price.pas&routine=Today");await key("Escape");ok("up again",location.hash==="#unit=core/Price.pas");' +
    'await go("#unit=core/Price.pas&routine=None");ok("unknown routine shows the unit",$("#view h2").textContent==="Price");' +
    '$("#search").value="today";$("#search").oninput();ok("found",$("#hits li").textContent==="Todayroutine, Price");await key("Enter",$("#search"));ok("opened",location.hash==="#unit=core/Price.pas&routine=Today");' +
    'await go("#");const plain=box(1).querySelector(".note").textContent;' +
    'for(const v of ["size","complexity","findings","coverage","changes"]){await colour(v);ok(v,/\bq[0-4n]\b/.test(box(1).getAttribute("class"))&&!$("#legend").hidden&&$("#panel h2").textContent.startsWith("Colour: "));}' +
    'await colour("complexity");ok("value "+box(1).textContent,box(1).querySelector(".note").textContent==="25% of 4 routines complex"&&box(1).classList.contains("q4"));' +
    'ok("top routine",$("#panel li").textContent==="12TBook.Add Book");' +
    'await colour("coverage");ok("not in the report",box(2).classList.contains("qn")&&box(1).querySelector(".note").textContent==="75% of 8 lines tested"&&box(1).classList.contains("q1"));' +
    'await colour("findings");ok("findings "+box(1).textContent,box(1).querySelector(".note").textContent==="2 per 1,000 lines"&&box(1).classList.contains("q0")&&box(2).querySelector(".note").textContent==="no lines");ok("address",location.hash==="#colour=findings");' +
    'await go("#area=core");ok("value of a unit",$("#view .mid .sw")&&$("#view .mid").textContent.includes("6 findings"));' +
    'await go("#");await colour("");ok("back to plain",box(1).querySelector(".note").textContent===plain&&!/\bq/.test(box(1).getAttribute("class"))&&$("#legend").hidden);' +
    'await go("#colour=size");ok("from the address",$("#colour").value==="size"&&box(1).querySelector(".note").textContent==="3,000 lines");' +
    '}catch(e){bad.push("stopped: "+e.message);}document.title="WALK "+(bad.length?bad.join("; "):"passed");})();</script>';

function MakeCode(pUnit, pClass: Integer; const pName: string; pLine, pBody, pPoints: Integer; const pCalls: TArray<Integer>): TExplorerCode;
begin
  Result.UnitIndex:= pUnit;
  Result.ClassIndex:= pClass;
  Result.Name:= pName;
  Result.Line:= pLine;
  Result.BodyLines:= pBody;
  Result.DecisionPoints:= pPoints;
  Result.Calls:= pCalls;
end;

{ the sample with routines: TBook.Add twice and Total, Today in Price, TStore.Load, TMainWindow.Show }
function DeepModel: TExplorerModel;
begin
  Result:= TExplorerFixture.SampleModel;
  Result.Code:= [MakeCode(0, 0, 'Add', 50, 5, 1, []), MakeCode(0, 0, 'Add', 60, 40, 12, [3, 4]), MakeCode(0, 0, 'Total', 12, 0, EXPLORER_NONE, []),
    MakeCode(1, EXPLORER_NONE, 'Today', 7, 3, 0, []), MakeCode(2, 0, 'Load', 20, 4, 0, []), MakeCode(5, 0, 'Show', 9, 4, 0, [1])];
  for var U in TArray<Integer>.Create(0, 1, 2) do
    Result.Units[U].Measures.Lines:= 1000;
  Result.Units[0].Measures.Routines:= 2;
  Result.Units[0].Measures.Complex:= 1;
  Result.Units[1].Measures.Routines:= 1;
  Result.Units[2].Measures.Routines:= 1;
  Result.Units[0].Measures.Findings:= 6;
  Result.Units[0].Measures.CoveredLines:= 6;
  Result.Units[0].Measures.CoverLines:= 8;
  Result.Units[0].Measures.Changes:= 4;
  Result.HasFindings:= True;
  Result.HasCoverage:= True;
  Result.ChangesSince:= '2026-01-01';
end;

function PageOf(const pModel: TExplorerModel): string;
begin
  Result:= ExplorerPageHtml(pModel, TourHtml(pModel));
end;

procedure TDLExplorerDeepPageTest.RoutineTextsAreShort;
begin
  Assert.AreEqual('[["Add Add Total","0 3","1e a -1c","5 14 0","1 c -",",2 1,"],["Today","- 1","7","3","0",""],["Load","0 1","k","4","0",""],0,0,' +
    '["Show","0 1","9","4","0","-4"]]', ExplorerRoutineData(DeepModel));
  Assert.AreEqual('[0,0,0,0,0,0]', ExplorerRoutineData(TExplorerFixture.SampleModel), 'a project without routines');
end;

procedure TDLExplorerDeepPageTest.PageDataIsShort;
begin
  var Model:= DeepModel;
  var Data:= ExplorerPageData(Model);
  Assert.DoesNotContain(Data, '"path"');
  Assert.Contains(Data, '"links":[0,1,1,3,5,');
  Assert.Contains(Data, '"classes":[["TBook",0,10,5,"One order book."],["TBookLine",0,30,2]]');
  Assert.IsTrue(Length(Data) < Length(ExplorerJson(Model)), 'shorter');
  Model.Units[1].Path:= 'D:\other\Price.pas';
  Assert.Contains(ExplorerPageData(Model), '"path":"D:\\other\\Price.pas"');
end;

procedure TDLExplorerDeepPageTest.OnlyKnownMeasuresAreOffered;
begin
  var Options:= TRegEx.Matches(PageOf(TExplorerFixture.SampleModel), '<option value="(size|complexity|findings|coverage|changes)">');
  Assert.AreEqual(2, Options.Count, 'size and complexity');
  Assert.AreEqual(5, TRegEx.Matches(PageOf(DeepModel), '<option value="(size|complexity|findings|coverage|changes)">').Count, 'all');
end;

procedure TDLExplorerDeepPageTest.WalkInTheBrowser;
begin
  if not FileExists(EDGE) then
    Assert.Pass('SKIP: Edge is not installed');
  var Fx:= TT4e7Fx.Create('v210expldeep');
  try
    Fx.Put('walk.html', PageOf(DeepModel).Replace(WALK_END, WALK + WALK_END));
    var Res:= TDLProcess.Run(EDGE, ['--headless=new', '--disable-gpu', '--window-size=1366,768', '--no-first-run', '--user-data-dir=' + Fx.P('edge'),
      '--virtual-time-budget=20000', '--dump-dom', 'file:///' + Fx.P('walk.html').Replace('\', '/')], Fx.P(''), WALK_LIMIT_MS);
    Assert.AreEqual('<title>WALK passed</title>', TRegEx.Match(Res.Both, '<title>[^<]*</title>').Value, 'the title the walk wrote');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplorerDeepPageTest);

end.