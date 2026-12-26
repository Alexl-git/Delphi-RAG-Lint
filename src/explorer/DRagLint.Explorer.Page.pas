unit DRagLint.Explorer.Page;

{ drag-lint 2.0 -- Project Explorer: the page. Pure: the model in, one HTML text out.

  The maps are SVG written here, so they and the tour can be read without script. The area view, the unit view, the details
  panel and the search are built by DRagLint.Explorer.Script from the data in the page; without script a plain list of all
  areas and units takes their place (the noscript element). }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>The whole page as one HTML document.</summary>
/// <param name="pModel">The finished model.</param>
/// <param name="pTourHtml">What TourHtml returned; '' leaves the tour out.</param>
/// <param name="pLinkData">JSON object of the wiki links ('area=id', 'unit=id' and 'unit=id&amp;class=name' to the wiki page); '' leaves them out. The details panel then shows a "Read in the wiki" link for what it names.</param>
/// <returns>7-bit text; style, script and data are inside and nothing is fetched.</returns>
/// <remarks>
/// A unit with an empty Path gets no source link, and without any Path the choice of the editor is left out too. The
/// content policy allows inline style and script only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.Execute (DRagLint.CLI.Explorer.pas), DRagLint.Explorer.Wiki.TExplorerWiki.MapPage (DRagLint.Explorer.Wiki.pas)</para>
/// <para>Calls: DRagLint.Explorer.Html.ExplorerPageData, DRagLint.Explorer.Html.ExplorerRoutineData, DRagLint.Explorer.Page.AddGuide, DRagLint.Explorer.Page.AddHeader, DRagLint.Explorer.Page.AddMaps, DRagLint.Explorer.Page.AddMarks, DRagLint.Explorer.Page.AddTour, DRagLint.Explorer.Script.ExplorerScript, DRagLint.Site.Html.HtmlEscape, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DRagLint.Explorer.Html.ExplorerPageData"/>
/// <seealso cref="DRagLint.Explorer.Html.ExplorerRoutineData"/>
/// <seealso cref="DRagLint.Explorer.Page.AddGuide"/>
/// <seealso cref="DRagLint.Explorer.Page.AddHeader"/>
/// <seealso cref="DRagLint.Explorer.Page.AddMaps"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string; const pLinkData: string = ''): string;

implementation

uses
  System.SysUtils, System.DateUtils, System.Types, System.Math, System.Generics.Collections, System.Generics.Defaults, DRagLint.Charts.Text, DRagLint.Site.Html,
  DRagLint.Explorer.Html, DRagLint.Explorer.Script;

const
  LF = #10;

  { geometry of a map, in SVG units. The map is drawn to fit one screen, so a box has two lines; a small project has room for the
    most used units too }
  GUTTER = 64;
  MAP_MARGIN = 4;
  BOX_WIDTH = 168;
  COLUMN_GAP = 12;
  FLAT_BOX = 34;
  TALL_BOX = 82;
  LEAST_COLUMNS = 3;
  MOST_COLUMNS = 8;
  { the room of the map in a window of 1366 x 768 }
  ROOM_WIDTH = 960;
  ROOM_HEIGHT = 620;
  PERCENT = 100;
  MOST_SCALE = 160;
  ROW_GAP = 18;
  BAND_PAD = 7;
  BAND_GAP = 5;
  { from this many layers on, every second row moves half a place, so that an arrow over a layer can be seen }
  STAGGER_LAYERS = 3;
  LABEL_X = 8;
  LABEL_Y = 21;
  TEXT_X = 9;
  NAME_Y = 15;
  NOTE_Y = 28;
  RULE_Y = 35;
  LINE_Y = 48;
  LINE_STEP = 13;
  LINES_SHOWN = 3;
  { text widths in tenths of a small letter, see TextWidth }
  LETTER = 10;
  CAPITAL = 13;
  THIN = 5;
  NAME_WIDTH = 205;
  NOTE_WIDTH = 255;
  FOLDER_WIDTH = 110;
  ELLIPSIS = '...';
  STACK_SHIFT = 3;
  HALF = 2;
  PORT_INSET = 18;
  PORT_LANES = 7;
  PORT_STEP = 4;
  ARROW_ROOM = 1;
  BACK_SHIFT = 12;
  BEND_SHARE = 0.5;
  SIDE_BEND = 16;
  { arrow width: 1 entry, 2-5, 6-20, more }
  WIDTH_STEPS: array[0..2] of Integer = (1, 5, 20);
  { a map with more arrows shows only the strongest of each box until something is selected }
  QUIET_ARROWS = 24;
  SHOWN_PER_BOX = 1;

  MARKS: array[0..4] of string = ('rest', 'back', 'tangle', 'out', 'in');
  KIND_CLASS: array[TExplorerArrowKind] of string = ('forward', 'back', 'tangle');
  MARK = '<marker id="mk-%s" markerUnits="userSpaceOnUse" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto"><path class="mk-%0:s" d="M0 1L10 5L0 9z"/></marker>';

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--soft:#e9edf3;--accent:#1d5fc2;--onaccent:#fff;--in:#0c7364;--back:#b92c3b;--tangle:#985000;--rest:#8b96a7;--q0:#fff;--q1:#e4dff6;--q2:#c9c0ec;--q3:#aa9ce0;--q4:#8e80d0;--c0:#c8dcf5;--c1:#f5d9b8;--c2:#cdebc9;--c3:#efcbe0;--c4:#f2eaa6;--c5:#bfe8e6;--c6:#e3cbb4;--c7:#d6d2f0}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--soft:#222a35;--accent:#82b1ff;--onaccent:#0d1726;--in:#5fcab7;--back:#ff8b95;--tangle:#eeb062;--rest:#7d899a;--q0:#1c232d;--q1:#2f2a4b;--q2:#443971;--q3:#5a4a98;--q4:#6f5cba;--c0:#2c4768;--c1:#6b4a26;--c2:#2f5a2f;--c3:#6a3a58;--c4:#665f1f;--c5:#265a58;--c6:#5c4533;--c7:#47427a}}' + LF +
    '*{box-sizing:border-box}' + LF +
    'body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0;line-height:1.2}h2{font-size:17px;line-height:1.3;margin:0;overflow-wrap:anywhere}h3{font-size:13px;margin:18px 0 6px;color:var(--muted);font-weight:600}' + LF +
    'p{margin:6px 0}ul{margin:0;padding:0;list-style:none}a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}' + LF +
    'button,select,input{font:inherit;color:inherit}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    '.muted{color:var(--muted)}.name{overflow-wrap:anywhere}[hidden]{display:none!important}' + LF +
    'header{display:flex;flex-wrap:wrap;align-items:center;gap:8px 20px;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}' + LF +
    'header p{margin:1px 0 0;font-size:13px}' + LF +
    '#tools{display:none;flex:1;align-items:center;gap:8px 20px;justify-content:flex-end}.js #tools{display:flex}' + LF +
    '#tabs{display:flex;border:1px solid var(--line);border-radius:6px;overflow:hidden}#tabs a{padding:5px 16px;color:var(--ink)}#tabs a.on{background:var(--accent);color:var(--onaccent);font-weight:600}#tabs a:focus-visible{outline-offset:-3px}' + LF +
    '#find{position:relative;flex:0 1 380px}#find input{width:100%;padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}' + LF +
    '#hits{position:absolute;z-index:9;top:calc(100% + 4px);left:0;right:0;max-height:70vh;overflow:auto;background:var(--card);border:1px solid var(--line);border-radius:6px;box-shadow:0 8px 24px #0004;padding:4px}' + LF +
    '#hits li{padding:5px 8px;border-radius:4px;cursor:pointer;overflow-wrap:anywhere}#hits li small{display:block;color:var(--muted)}#hits li.on{background:var(--accent);color:var(--onaccent)}#hits li.on small{color:inherit}#hits .note{cursor:default;color:var(--muted)}' + LF +
    '#edit select{padding:5px 6px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}' + LF +
    '#crumbs{display:none;align-items:center;flex-wrap:wrap;gap:4px 8px;padding:7px 20px;min-height:36px}.js #crumbs{display:flex}#crumbs i{font-style:normal;color:var(--muted)}#crumbs b{font-weight:600;overflow-wrap:anywhere}#crumbs .back{margin-left:auto}' + LF +
    '#body{padding:0 20px 20px}#panel{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:16px 18px}' + LF +
    '#panel li,.rows li{padding:4px 0}#panel li+li{border-top:1px solid var(--soft)}' + LF +
    '.uses,.users{padding-left:8px;border-left:4px solid var(--accent)}.users{border-color:var(--in)}.weak{font-size:12px;color:var(--back);margin-left:6px}' + LF +
    '.act{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0}.btn{display:inline-block;padding:5px 14px;border:1px solid var(--accent);border-radius:6px;background:none;color:var(--accent);cursor:pointer}.btn.main{background:var(--accent);color:var(--onaccent);font-weight:600}.btn:hover{text-decoration:none;filter:brightness(1.1)}' + LF +
    '.link{border:0;background:none;padding:0;color:var(--accent);cursor:pointer;text-align:left;overflow-wrap:anywhere}.link:hover{text-decoration:underline}' + LF +
    '.n{float:right;margin-left:10px;color:var(--muted);font-size:13px;font-variant-numeric:tabular-nums}' + LF +
    'code{font:12px/1.5 Consolas,monospace;display:block;padding:6px 8px;margin:4px 0;background:var(--soft);border-radius:4px;overflow-wrap:anywhere;user-select:all}code span{display:inline-block;max-width:100%}' + LF +
    'kbd{font:12px Consolas,monospace;padding:1px 6px;border:1px solid var(--line);border-radius:4px;background:var(--soft)}' + LF +
    '.keys kbd{justify-self:start}.keys{display:grid;grid-template-columns:auto 1fr;gap:5px 12px;align-items:baseline}.lines{display:grid;grid-template-columns:44px 1fr;gap:5px 10px;align-items:center}.lines svg{display:block}' + LF +
    '#mapbar{display:none;gap:4px 18px;align-items:center;flex-wrap:wrap;margin:0 0 8px;font-size:13px}.js #mapbar{display:flex}#mapbar label{cursor:pointer}' + LF +
    '.map{margin:0 auto}.js .map{display:none}.js .map.on{display:block}.map svg{display:block;width:100%;height:auto;max-width:calc(var(--w)*1.8px);margin:0 auto}.map.big{overflow-x:auto}.map.big svg{width:calc(var(--w)*1.5px);max-width:none}' + LF +
    '.band{fill:var(--soft)}.lay{fill:var(--muted);font-size:11px}' + LF +
    '.box{cursor:pointer}.box:hover{text-decoration:none}.box rect{fill:var(--card);stroke:var(--line);stroke-width:1}.box:hover rect{stroke:var(--accent)}.box:focus{outline:none}.box:focus-visible rect{stroke:var(--accent);stroke-width:2.5}' + LF +
    '.box.sel rect{stroke:var(--accent);stroke-width:2.5}' + LF +
    '.box text{fill:var(--ink);font-size:11px}.box .bn{font-size:12.5px;font-weight:600}.box .bc{fill:var(--muted);font-size:11px}.box .many{fill:var(--soft);stroke:var(--line)}.box .rule{stroke:var(--soft)}' + LF +
    '.box.q0 rect:not(.many),.sw.q0{fill:var(--q0);background:var(--q0)}.box.q1 rect:not(.many),.sw.q1{fill:var(--q1);background:var(--q1)}.box.q2 rect:not(.many),.sw.q2{fill:var(--q2);background:var(--q2)}' +
    '.box.q3 rect:not(.many),.sw.q3{fill:var(--q3);background:var(--q3)}.box.q4 rect:not(.many),.sw.q4{fill:var(--q4);background:var(--q4)}.box.qn rect:not(.many){fill:var(--bg);stroke-dasharray:4 3}.box[class*=" q"] .bc{fill:var(--ink)}' + LF +
    '.box.c0 rect:not(.many),.sw.c0{fill:var(--c0);background:var(--c0)}.box.c1 rect:not(.many),.sw.c1{fill:var(--c1);background:var(--c1)}.box.c2 rect:not(.many),.sw.c2{fill:var(--c2);background:var(--c2)}.box.c3 rect:not(.many),.sw.c3{fill:var(--c3);background:var(--c3)}' +
    '.box.c4 rect:not(.many),.sw.c4{fill:var(--c4);background:var(--c4)}.box.c5 rect:not(.many),.sw.c5{fill:var(--c5);background:var(--c5)}.box.c6 rect:not(.many),.sw.c6{fill:var(--c6);background:var(--c6)}.box.c7 rect:not(.many),.sw.c7{fill:var(--c7);background:var(--c7)}' +
    '.box.cn rect:not(.many){fill:var(--bg);stroke-dasharray:4 3}.box[class*=" c"] .bc{fill:var(--ink)}' + LF +
    '.sw{display:inline-block;width:14px;height:14px;border:1px solid var(--rest);border-radius:3px;vertical-align:-2px;margin-right:6px}.sw.qn{border-style:dashed}#legend{display:flex;flex-wrap:wrap;gap:4px 16px;margin:0 0 8px;font-size:13px}' +
    '#mapbar select{margin-left:4px;padding:2px 4px;border:1px solid var(--line);border-radius:6px;background:var(--card)}.facts{display:grid;grid-template-columns:auto 1fr;gap:3px 14px}.facts span:nth-child(odd){color:var(--muted)}' + LF +
    '.focus .box text{opacity:.45}.focus .box.near text,.focus .box.sel text{opacity:1}.box.near rect{stroke:var(--rest)}' + LF +
    '.e{cursor:pointer}.e path{fill:none}.e .hit{stroke:transparent;stroke-width:11}.e .l{stroke:var(--rest);opacity:.75;marker-end:url(#mk-rest)}' + LF +
    '.e.back .l{stroke:var(--back);stroke-dasharray:6 4;marker-end:url(#mk-back)}.e.tangle .l{stroke:var(--tangle);marker-end:url(#mk-tangle)}' + LF +
    '.w1{stroke-width:1}.w2{stroke-width:1.5}.w3{stroke-width:2.2}.w4{stroke-width:3}' + LF +
    '.js .e{display:none}.js .e.rest,.js .all .e{display:inline}.js .focus .e{display:none}.js .focus .e.out,.js .focus .e.in,.js .focus .e.one{display:inline}' + LF +
    '.e.out .l,.e.in .l,.e.one .l{opacity:1}.e.out .l{stroke:var(--accent);marker-end:url(#mk-out)}.e.in .l{stroke:var(--in);marker-end:url(#mk-in)}.e:hover .l{opacity:1;stroke-width:4}' + LF +
    '#marks{position:absolute;width:0;height:0}.mk-rest{fill:var(--rest)}.mk-back{fill:var(--back)}.mk-tangle{fill:var(--tangle)}.mk-out{fill:var(--accent)}.mk-in{fill:var(--in)}' + LF +
    '.cols{display:grid;grid-template-columns:minmax(170px,1fr) minmax(300px,2.4fr) minmax(170px,1fr);gap:16px;align-items:start}' + LF +
    '.col{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px 14px;min-width:0}.col>h3:first-child{margin:0 0 6px}.col>h3 small{display:block;font-weight:400}.col.mid{border-top:3px solid var(--accent)}.col.mid>h2{margin-bottom:2px}' + LF +
    '.rows li{border-top:1px solid var(--soft)}.rows li:first-child{border-top:0}.rows small{display:block;color:var(--muted);overflow-wrap:anywhere}.rows p{margin:1px 0 0}' + LF +
    '.tag{font-size:12px;color:var(--in);border:1px solid;border-radius:4px;padding:0 5px;margin-left:6px}' + LF +
    '#tour{max-width:1240px;margin:0 auto}.js #tour{display:none}.js #tour.on{display:grid;grid-template-columns:260px minmax(0,1fr);gap:20px;align-items:start}' + LF +
    '#steps{display:none}.js #steps{display:block;background:var(--card);border:1px solid var(--line);border-radius:8px;padding:8px}#steps a{display:block;padding:6px 10px;border-radius:5px;color:var(--ink)}#steps a.on{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '.step{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:20px 24px;margin:0 0 16px;font-size:15px}.js .step{display:none}.js .step.on{display:block}.step h2{font-size:21px;margin-bottom:8px}.step ul{list-style:disc;padding-left:20px;margin:10px 0}.step li{padding:2px 0}.step p{max-width:75ch}' + LF +
    '#move{display:none}.js #move{display:flex;align-items:center;gap:14px}#move .btn[aria-disabled]{opacity:.4;pointer-events:none}' + LF +
    '@media (min-width:900px) and (min-height:420px){.js body{display:flex;flex-direction:column;height:100vh;overflow:hidden}.js #body{flex:1;min-height:0;display:flex;gap:16px;padding-bottom:0}.js #stage{flex:1;min-width:0;overflow:auto;padding:2px 4px 20px 2px}.js #panel{flex:0 0 clamp(310px,25vw,460px);overflow:auto;align-self:flex-start;max-height:calc(100% - 16px)}.js #map:not([hidden]):not(.big){display:flex;flex-direction:column;height:100%}.js #map:not(.big) .map.on{flex:1;min-height:0;width:100%}.js #map:not(.big) .map svg{height:100%}.js #stage{padding-bottom:12px}}' + LF +
    '@media (min-width:2200px){body{font-size:16px}h2{font-size:20px}h3,.n,#mapbar,#legend,header p{font-size:15px}#find{flex-basis:520px}.js #panel{flex-basis:560px}.cols{max-width:1700px;margin:0 auto}.step{font-size:17px}}' + LF +
    '@media (max-width:899px){.cols,.js #tour.on{grid-template-columns:minmax(0,1fr)}.col.mid{order:-1}#panel{margin-top:16px}}';

  GUIDE_READ =
    '<h3>How to read the map</h3><div class="lines">' +
    '<svg width="44" height="22" viewBox="0 0 44 22"><rect x="1" y="1" width="42" height="20" rx="4" fill="none" stroke="currentColor"/><text x="37" y="15" text-anchor="end" font-size="11" fill="currentColor">12</text></svg><span>An area and its number of units. Below its name: its folder and its most used unit</span>' +
    '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--rest);marker-end:url(#mk-rest)"/></svg><span>Uses: from the user to the used. Thicker is more</span>';
  GUIDE_BACK = '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--back);stroke-dasharray:6 4;marker-end:url(#mk-back)"/></svg><span>Dashed: the weaker direction when two use each other</span>';
  GUIDE_TANGLE = '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--tangle);marker-end:url(#mk-tangle)"/></svg><span>Part of a circle of areas that use each other</span>';
  GUIDE_LAYERS = '</div><p class="muted">What others build on is at the bottom.</p>';
  GUIDE_KEYS =
    '<h3>Mouse and keys</h3><div class="keys"><span>Click</span><span>Details of an area or an arrow</span><span>Double click</span><span>Open the area</span>' +
    '<kbd>/</kbd><span>Search</span><kbd>Esc</kbd><span>One level up</span><span><kbd>Tab</kbd> <kbd>Enter</kbd></span><span>Go to a box; Enter again opens it</span><span>Arrow keys</span><span>Next box, or next step of the tour</span></div>';

type
  { one map as SVG }
  TMapDrawing = class  // dl:ok high-response@b9a9 -- REVIEWED 2026-12-20 v200 SELFLINT: (56): one SVG map drawer calls the many small drawing helpers; splitting it would pass the canvas state around
  private
    FModel: TExplorerModel;
    FMap: TExplorerMap;
    FColumns: Integer;
    FBoxHeight: Integer;
    FRects: TArray<TRect>;
    FBands: TArray<TRect>;
    FHeight: Integer;
    function MapWidth: Integer;
    function Scale: Integer;
    function Note(const pBox: TExplorerBox): string;
    procedure PlaceBoxes;
    procedure PlaceRow(const pRow: TArray<Integer>; pTop, pShift: Integer);
    function LayerBoxes(pLayer: Integer): TArray<Integer>;
    function Strongest: TArray<Boolean>;
    function ArrowPath(const pArrow: TExplorerArrow; pIndex: Integer): string;
    function BoxLines(const pBox: TExplorerBox): TArray<string>;
    function BoxHref(const pBox: TExplorerBox): string;
    procedure AddBands(const pSb: TStringBuilder);
    procedure AddArrows(const pSb: TStringBuilder);
    procedure AddBox(const pSb: TStringBuilder; const pBox: TExplorerBox; const pRect: TRect; pIndex: Integer);
  public
    constructor Create(const pModel: TExplorerModel; pMap: Integer);
    function Svg: string;
  end;

function Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= IntToStr(pCount) + ' ' + (if pCount = 1 then pOne else pMany);
end;

{ about how wide a text is drawn, in tenths of a small letter }
function TextWidth(const pText: string): Integer;
begin
  Result:= 0;
  for var C in pText do
    if CharInSet(C, ['A'..'Z', '_', 'm', 'w']) then
      Inc(Result, CAPITAL)
    else if CharInSet(C, ['i', 'j', 'l', 'f', 'r', 't', 'I', '.', ',', ':', ' ', '/', '*', '(', ')']) then
      Inc(Result, THIN)
    else
      Inc(Result, LETTER);
end;

{ a name that fits: a dotted name loses its first parts, any other its end }
function Fitted(const pName: string; pWidth: Integer): string;
begin
  Result:= pName;
  while (TextWidth(Result) > pWidth) and (Result.IndexOf('.') >= 0) do
    Result:= Result.Substring(Result.IndexOf('.') + 1);
  if TextWidth(Result) <= pWidth then
    Exit;
  while (Result <> '') and (TextWidth(Result + ELLIPSIS) > pWidth) do
    SetLength(Result, Length(Result) - 1);
  Result:= Result + ELLIPSIS;
end;

{ the name in a box; 'Tool* units' that does not fit loses its last word, the number beside it says the same }
function BoxName(const pName: string): string;
const
  FAMILY_END = '* units';
begin
  Result:= pName;
  if (TextWidth(Result) > NAME_WIDTH) and Result.EndsWith(FAMILY_END) then
    SetLength(Result, Length(Result) - Length(FAMILY_END) + 1);
  Result:= Fitted(Result, NAME_WIDTH);
end;

{ the folder of an area as far as its name does not say it: the folder above a name that is a folder; nothing when the name
  starts with the folder; a long folder by its last part }
function FolderNote(const pArea: TExplorerArea): string;
begin
  Result:= pArea.Folder;
  if Result.EndsWith('/' + pArea.Name) then
    Result:= Result.Substring(0, Result.Length - Length(pArea.Name) - 1);
  var Last:= Result.Substring(Result.LastIndexOf('/') + 1);
  if (Result = '.') or (Result = pArea.Name) or pArea.Name.StartsWith(Last + ':') or pArea.Name.StartsWith(Result + ':') then
    Exit('');
  if TextWidth(Result) > FOLDER_WIDTH then
    Result:= Fitted(Last, FOLDER_WIDTH);
end;
{ ---------- the drawing of one map ---------- }

constructor TMapDrawing.Create(const pModel: TExplorerModel; pMap: Integer);
begin
  inherited Create;
  FModel:= pModel;
  FMap:= pModel.Maps[pMap];
  var Best:= 0;
  var BestColumns:= LEAST_COLUMNS;
  var BestHeight:= FLAT_BOX;
  { tall boxes only where they can be read without zooming; else the number of columns with the largest text }
  for var Height in [TALL_BOX, FLAT_BOX] do
    if Best < PERCENT then
      for var Columns:= LEAST_COLUMNS to MOST_COLUMNS do
      begin
        FBoxHeight:= Height;
        FColumns:= Columns;
        PlaceBoxes;
        if Scale > Best then
        begin
          Best:= Scale;
          BestColumns:= Columns;
          BestHeight:= Height;
        end;
      end;
  FColumns:= BestColumns;
  FBoxHeight:= BestHeight;
  PlaceBoxes;
end;

function TMapDrawing.MapWidth: Integer;
begin
  Result:= GUTTER + FColumns * (BOX_WIDTH + COLUMN_GAP) + MAP_MARGIN;
end;

{ how large the map is on a small screen when all of it shows, in percent }
function TMapDrawing.Scale: Integer;
begin
  Result:= Min(MOST_SCALE, Min(ROOM_WIDTH * PERCENT div MapWidth, ROOM_HEIGHT * PERCENT div FHeight));
end;
{ the boxes of a layer from the left }
function TMapDrawing.LayerBoxes(pLayer: Integer): TArray<Integer>;
begin
  Result:= [];
  for var B:= 0 to High(FMap.Boxes) do
    if FMap.Boxes[B].Layer = pLayer then
    begin
      var At:= Length(Result);
      while (At > 0) and (FMap.Boxes[Result[At - 1]].Order > FMap.Boxes[B].Order) do
        Dec(At);
      Insert(B, Result, At);
    end;
end;

{ pShift: half places to the right }
procedure TMapDrawing.PlaceRow(const pRow: TArray<Integer>; pTop, pShift: Integer);
begin
  var Pitch:= BOX_WIDTH + COLUMN_GAP;
  var Left:= GUTTER + (Pitch * (FColumns - Length(pRow) + pShift) + COLUMN_GAP) div HALF;
  for var I:= 0 to High(pRow) do
    FRects[pRow[I]]:= TRect.Create(TPoint.Create(Left + I * Pitch, pTop), BOX_WIDTH, FBoxHeight);
end;

{ layers from the top down; a layer that is wider than the map gets more rows of about the same length }
procedure TMapDrawing.PlaceBoxes;
begin
  SetLength(FRects, Length(FMap.Boxes));
  var Top:= -1;
  for var B in FMap.Boxes do
    Top:= Max(Top, B.Layer);
  SetLength(FBands, Top + 1);
  var Y:= 0;
  var Shift: Integer:= if Top + 1 >= STAGGER_LAYERS then 1 else 0;
  for var Layer:= Top downto 0 do
  begin
    var Boxes:= LayerBoxes(Layer);
    var Rows:= Max(1, Ceil(Length(Boxes) / FColumns));
    var BandTop:= Y;
    Inc(Y, BAND_PAD);
    for var R:= 0 to Rows - 1 do
    begin
      var First:= R * Length(Boxes) div Rows;
      var Row:= Copy(Boxes, First, (R + 1) * Length(Boxes) div Rows - First);
      PlaceRow(Row, Y, if Length(Row) < FColumns then Shift else 0);
      Shift:= -Shift;
      Inc(Y, FBoxHeight + (if R < Rows - 1 then ROW_GAP else BAND_PAD));
    end;
    FBands[Layer]:= Rect(0, BandTop, MapWidth, Y);
    Inc(Y, BAND_GAP);
  end;
  FHeight:= Max(1, Y - BAND_GAP);
end;

{ the arrows to show before anything is selected: all, or on a full map the SHOWN_PER_BOX strongest of each box }
function TMapDrawing.Strongest: TArray<Boolean>;
begin
  SetLength(Result, Length(FMap.Arrows));
  for var A:= 0 to High(FMap.Arrows) do
  begin
    var Stronger:= 0;
    for var T:= 0 to High(FMap.Arrows) do
      if (FMap.Arrows[T].FromBox = FMap.Arrows[A].FromBox) and ((FMap.Arrows[T].UsesCount > FMap.Arrows[A].UsesCount) or
        ((FMap.Arrows[T].UsesCount = FMap.Arrows[A].UsesCount) and (T < A))) then
        Inc(Stronger);
    Result[A]:= (Length(FMap.Arrows) <= QUIET_ARROWS) or (Stronger < SHOWN_PER_BOX);
  end;
end;

{ from the edge of one box to the facing edge of the other; boxes of one row are joined below them }
function TMapDrawing.ArrowPath(const pArrow: TExplorerArrow; pIndex: Integer): string;

  function PortX(const pBox, pOther: TRect): Integer;
  begin
    var Reach:= pBox.Width div HALF - PORT_INSET;
    Result:= pBox.CenterPoint.X + Round(Reach * (pOther.CenterPoint.X - pBox.CenterPoint.X) / MapWidth) +
      (pIndex mod PORT_LANES - PORT_LANES div HALF) * PORT_STEP +
      (if pArrow.Kind = eakBack then BACK_SHIFT else 0);
  end;

begin
  var Source:= FRects[pArrow.FromBox];
  var Target:= FRects[pArrow.ToBox];
  var X1:= PortX(Source, Target);
  var X2:= PortX(Target, Source);
  if Source.Top = Target.Top then
    Exit(Format('M%d %dC%d %d %d %d %d %d', [X1, Source.Bottom, X1, Source.Bottom + SIDE_BEND, X2, Target.Bottom + SIDE_BEND, X2,
      Target.Bottom + ARROW_ROOM]));
  var Down:= Source.Top < Target.Top;
  var Y1:= if Down then Source.Bottom else Source.Top;
  var Y2:= if Down then Target.Top - ARROW_ROOM else Target.Bottom + ARROW_ROOM;
  var Bend:= Round((Y2 - Y1) * BEND_SHARE);
  Result:= Format('M%d %dC%d %d %d %d %d %d', [X1, Y1, X1, Y1 + Bend, X2, Y2 - Bend, X2, Y2]);
end;

procedure TMapDrawing.AddBands(const pSb: TStringBuilder);
begin
  for var L:= High(FBands) downto 0 do
  begin
    var Name:= if L = 0 then 'Foundation' else 'Layer ' + IntToStr(L);
    pSb.AppendFormat('<rect class="band" x="0" y="%d" width="%d" height="%d" rx="8"/><text class="lay" x="%d" y="%d">%s</text>' + LF,
      [FBands[L].Top, MapWidth, FBands[L].Height, LABEL_X, FBands[L].Top + LABEL_Y, Name]);
  end;
end;

procedure TMapDrawing.AddArrows(const pSb: TStringBuilder);
begin
  var AtRest:= Strongest;
  for var A:= 0 to High(FMap.Arrows) do
  begin
    var Arrow:= FMap.Arrows[A];
    var Width:= 1;
    for var Step in WIDTH_STEPS do
      if Arrow.UsesCount > Step then
        Inc(Width);
    var Path:= ArrowPath(Arrow, A);
    pSb.AppendFormat('<g class="e %s%s" data-e="%d" data-f="%d" data-t="%d"><title>%s uses %s: %s</title><path class="hit" d="%s"/><path class="l w%d" d="%8:s"/></g>' + LF,
      [KIND_CLASS[Arrow.Kind], (if AtRest[A] then ' rest' else ''), A, Arrow.FromBox, Arrow.ToBox, HtmlEscape(FMap.Boxes[Arrow.FromBox].Name),
      HtmlEscape(FMap.Boxes[Arrow.ToBox].Name), Counted(Arrow.UsesCount, 'uses entry', 'uses entries'), Path, Width]);
  end;
end;

{ the most used units of an area, or the largest areas of a folder }
function TMapDrawing.BoxLines(const pBox: TExplorerBox): TArray<string>;
begin
  Result:= [];
  if pBox.Area <> EXPLORER_NONE then
    for var U in Copy(FModel.Areas[pBox.Area].Units, 0, LINES_SHOWN) do
      Result:= Result + [FModel.Units[U].Name]
  else
  begin
    var Largest:= Copy(pBox.Areas);
    TArray.Sort<Integer>(Largest, TComparer<Integer>.Construct(
      function(const pA, pB: Integer): Integer
      begin
        Result:= Length(FModel.Areas[pB].Units) - Length(FModel.Areas[pA].Units);
        if Result = 0 then
          Result:= pA - pB;
      end));
    for var A in Copy(Largest, 0, LINES_SHOWN) do
      Result:= Result + [FModel.Areas[A].Name];
  end;
end;

{ the second line of a box: what an area name alone does not say. The folder, without the part that is the name, and the most
  used unit; a tall box lists its units anyway }
function TMapDrawing.Note(const pBox: TExplorerBox): string;
begin
  if pBox.Area = EXPLORER_NONE then
    Exit(Counted(Length(pBox.Areas), 'area', 'areas'));
  var Area:= FModel.Areas[pBox.Area];
  Result:= FolderNote(Area);
  if FBoxHeight = TALL_BOX then
    Exit((if Result = '' then '' else Result + ', ') + Counted(Length(Area.Units), 'unit', 'units'));
  if Area.Units = nil then
    Exit;
  if Result <> '' then
    Result:= Result + ': ';
  Result:= Result + Fitted(FModel.Units[Area.Units[0]].Name, NOTE_WIDTH - TextWidth(Result));
end;
function TMapDrawing.BoxHref(const pBox: TExplorerBox): string;
begin
  if pBox.Area <> EXPLORER_NONE then
    Exit(AreaHash(FModel.Areas[pBox.Area]));
  if pBox.OpensMap <> EXPLORER_NONE then
    Exit(MapHash(FModel, pBox.OpensMap));
  Result:= AreaHash(FModel.Areas[pBox.Areas[0]]);
end;

procedure TMapDrawing.AddBox(const pSb: TStringBuilder; const pBox: TExplorerBox; const pRect: TRect; pIndex: Integer);
begin
  var Units:= 0;
  for var A in pBox.Areas do
    Inc(Units, Length(FModel.Areas[A].Units));
  var Count:= Counted(Units, 'unit', 'units');
  if pBox.Area = EXPLORER_NONE then
    Count:= Counted(Length(pBox.Areas), 'area', 'areas') + ', ' + Count;
  var Tip:= '';
  if pBox.Area <> EXPLORER_NONE then
    Tip:= '. ' + HtmlEscape(FModel.Areas[pBox.Area].Rule);
  pSb.AppendFormat('<a class="box" href="%s" data-b="%d" aria-label="%s, %s"><title>%2:s, %3:s%s</title>', [BoxHref(pBox), pIndex, HtmlEscape(pBox.Name), Count, Tip]);
  if pBox.Area = EXPLORER_NONE then
    pSb.AppendFormat('<rect class="many" x="%d" y="%d" width="%d" height="%d" rx="6"/>', [pRect.Left + STACK_SHIFT, pRect.Top + STACK_SHIFT, pRect.Width, pRect.Height]);
  pSb.AppendFormat('<rect x="%d" y="%d" width="%d" height="%d" rx="6"/>', [pRect.Left, pRect.Top, pRect.Width, pRect.Height]);
  pSb.AppendFormat('<text class="bn" x="%d" y="%d">%s</text><text class="bc" text-anchor="end" x="%d" y="%d">%d</text>',
    [pRect.Left + TEXT_X, pRect.Top + NAME_Y, HtmlEscape(BoxName(pBox.Name)), pRect.Right - TEXT_X, pRect.Top + NAME_Y, Units]);
  pSb.AppendFormat('<text class="bc note" x="%d" y="%d">%s</text>', [pRect.Left + TEXT_X, pRect.Top + NOTE_Y, HtmlEscape(Note(pBox))]);
  if FBoxHeight = TALL_BOX then
  begin
    pSb.AppendFormat('<path class="rule" d="M%d %dH%d"/>', [pRect.Left + TEXT_X, pRect.Top + RULE_Y, pRect.Right - TEXT_X]);
    var Lines:= BoxLines(pBox);
    for var I:= 0 to High(Lines) do
      pSb.AppendFormat('<text x="%d" y="%d">%s</text>', [pRect.Left + TEXT_X, pRect.Top + LINE_Y + I * LINE_STEP,
        HtmlEscape(Fitted(Lines[I], NOTE_WIDTH))]);
  end;  pSb.Append('</a>' + LF);
end;

function TMapDrawing.Svg: string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.AppendFormat('<svg viewBox="0 0 %d %d" style="--w:%0:d" preserveAspectRatio="xMidYMin" role="group" aria-label="Map of %2:s">' + LF, [MapWidth, FHeight + STACK_SHIFT,
      HtmlEscape(if FMap.Folder = '.' then FModel.Project else FMap.Folder)]);
    AddBands(SB);
    AddArrows(SB);
    for var L:= High(FBands) downto 0 do
      for var B in LayerBoxes(L) do
        AddBox(SB, FMap.Boxes[B], FRects[B], B);
    SB.Append('</svg>');
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ ---------- the list that takes the place of the views when there is no script ---------- }

function SummaryText(const pSummary: TExplorerSummary): string;
begin
  if pSummary.Kind = eskNone then
    Exit('');
  Result:= ' - ' + HtmlEscape(pSummary.Text);
  if pSummary.Kind = eskClass then
    Result:= Result + ' <span class="muted">(from class ' + HtmlEscape(pSummary.Source) + ')</span>'
  else if pSummary.Kind = eskHeader then
    Result:= Result + ' <span class="muted">(header comment)</span>';
end;

function UnitItem(const pUnit: TExplorerUnit): string;
begin
  var Name:= HtmlEscape(pUnit.Name);
  if pUnit.Path <> '' then
    Name:= '<a href="' + RowHref(pUnit.Path, pUnit.Line) + '">' + Name + '</a>';
  Result:= '<li id="' + UnitHash(pUnit).Substring(1) + '">' + Name + Format(' <span class="muted">%s, used by %d, %s</span>',
    [HtmlEscape(pUnit.RelPath), pUnit.Users, Counted(Length(pUnit.Classes), 'class', 'classes')]) + SummaryText(pUnit.Summary) + '</li>' + LF;
end;

procedure AddPlainList(const pSb: TStringBuilder; const pModel: TExplorerModel);
begin
  pSb.Append('<noscript>' + LF + '<p>Search, details and the views of one area or unit need script. All units are listed here.</p>' + LF);
  for var Area in pModel.Areas do
  begin
    pSb.AppendFormat('<section id="%s"><h2>%s</h2>' + LF + '<p class="muted">%s. %s</p>' + LF + '<ul>' + LF, [AreaHash(Area).Substring(1),
      HtmlEscape(Area.Name), Counted(Length(Area.Units), 'unit', 'units'), HtmlEscape(Area.Rule)]);
    for var U in Area.Units do
      pSb.Append(UnitItem(pModel.Units[U]));
    pSb.Append('</ul></section>' + LF);
  end;
  pSb.Append('</noscript>' + LF);
end;

{ ---------- the parts of the page ---------- }

procedure AddHeader(const pSb: TStringBuilder; const pModel: TExplorerModel; pHasTour: Boolean);
begin
  var Classes:= 0;
  var HasPaths:= False;
  for var U in pModel.Units do
  begin
    Inc(Classes, Length(U.Classes));
    HasPaths:= HasPaths or (U.Path <> '');
  end;
  pSb.AppendFormat('<header><div><h1>%s</h1><p class="muted">%s, %s, %s</p></div>' + LF, [HtmlEscape(pModel.Project),
    Counted(Length(pModel.Areas), 'area', 'areas'), Counted(Length(pModel.Units), 'unit', 'units'), Counted(Classes, 'class', 'classes')]);
  pSb.Append('<div id="tools"><nav id="tabs" aria-label="Views"><a id="tab-map" href="#">Map</a>');
  if pHasTour then
    pSb.Append('<a id="tab-tour" href="#tour=1">Tour</a>');
  pSb.Append('</nav>' + LF + '<div id="find"><input id="search" type="text" role="combobox" aria-expanded="false" aria-controls="hits" aria-autocomplete="list" ' +
    'aria-label="Search a unit, class or routine" placeholder="Search a unit, class or routine  ( / )" autocomplete="off" spellcheck="false">' +
    '<ul id="hits" role="listbox" aria-label="Found" hidden></ul></div>' + LF);
  if HasPaths then
    pSb.Append('<label id="edit">Open source in <select id="editor"><option value="draglint://open?file={file}&amp;line={line}">RAD Studio</option>' +
      '<option value="vscode://file/{file}:{line}">VS Code</option></select></label>');
  pSb.Append('</div></header>' + LF + '<nav id="crumbs" aria-label="Where you are"></nav>' + LF);
end;

{ what the boxes can be coloured by: the measures of the index, and those that were read for this page. The values are the keys of the
  table MEASURES in the script }
function MeasureChoice(const pModel: TExplorerModel): string;
begin
  Result:= '<label>Colour by <select id="colour"><option value="">nothing</option><option value="size">size</option><option value="complexity">complexity</option>';
  if pModel.HasFindings then
    Result:= Result + '<option value="findings">lint findings</option>';
  if pModel.HasCoverage then
    Result:= Result + '<option value="coverage">test coverage</option>';
  if pModel.ChangesSince <> '' then
    Result:= Result + '<option value="changes">changes</option>';
  if pModel.HasOwners then
    Result:= Result + '<option value="owners">number of authors</option>';
  Result:= Result + '</select></label>';
end;

procedure AddMaps(const pSb: TStringBuilder; const pModel: TExplorerModel);
begin
  pSb.Append('<main id="map">' + LF + '<div id="mapbar"><span class="muted"><span id="quiet">Each box shows its strongest arrow. </span>Select a box to see all it uses and all that use it.</span>' +
    '<label><input type="checkbox" id="every"> Show all arrows</label>' + MeasureChoice(pModel) +
    '<label title="Colour each box by the group of units that use each other"><input type="checkbox" id="comm"> Communities</label>' +
    '<button type="button" id="zoom" class="link" aria-pressed="false">Larger map</button></div>' + LF + '<div id="legend" hidden></div>' + LF);
  for var M:= 0 to High(pModel.Maps) do
  begin
    var Drawing:= TMapDrawing.Create(pModel, M);
    try
      pSb.AppendFormat('<section class="map" id="%s">' + LF, [MapHash(pModel, M).Substring(1)]).Append(Drawing.Svg).Append('</section>' + LF);
    finally
      Drawing.Free;
    end;
  end;
  AddPlainList(pSb, pModel);
  pSb.Append('</main>' + LF);
end;

procedure AddTour(const pSb: TStringBuilder; const pTourHtml: string);
begin
  pSb.Append('<main id="tour">' + LF + '<nav id="steps" aria-label="Steps of the tour"></nav>' + LF + '<div>' + LF).Append(pTourHtml);
  pSb.Append(LF + '<div id="move"><a id="prev" class="btn">Back</a><a id="next" class="btn main">Next</a><span id="count" class="muted"></span></div></div>' + LF +
    '</main>' + LF);
end;

function UsesKind(const pModel: TExplorerModel; pKind: TExplorerArrowKind): Boolean;
begin
  Result:= False;
  for var M in pModel.Maps do
    for var A in M.Arrows do
      if A.Kind = pKind then
        Exit(True);
end;

{ the day in words, the same on every computer }
function DateText(pUnix: Int64): string;
begin
  Result:= FormatDateTime('d mmmm yyyy', UnixToDateTime(pUnix, True), TFormatSettings.Invariant);
end;

{ what the details panel shows before anything is selected }
procedure AddGuide(const pSb: TStringBuilder; const pModel: TExplorerModel; pHasTour: Boolean);
begin
  pSb.Append('<aside id="panel" aria-label="Details"><h2>').Append(HtmlEscape(if pModel.Facts.ReadmeTitle <> '' then pModel.Facts.ReadmeTitle else pModel.Project));
  pSb.Append('</h2>' + LF);
  if pModel.Facts.ReadmeText <> '' then
    pSb.Append('<p class="name">').Append(HtmlEscape(pModel.Facts.ReadmeText)).Append('</p>' + LF);
  if pHasTour then
    pSb.AppendFormat('<div class="act"><a class="btn main" href="#tour=1">Take the tour (%s)</a></div>' + LF, [Counted(Length(pModel.Tour), 'step', 'steps')]);
  pSb.Append(GUIDE_READ);
  if UsesKind(pModel, eakBack) then
    pSb.Append(GUIDE_BACK);
  if UsesKind(pModel, eakTangle) then
    pSb.Append(GUIDE_TANGLE);
  pSb.Append(GUIDE_LAYERS + LF + GUIDE_KEYS + LF + '<h3>What is on this page</h3><p class="muted">The own code of the project.');
  if pModel.LeftOut > 0 then
    pSb.AppendFormat(' %s of the index left out: library code, or outside the folders of the project. To find a missing unit run drag-lint reconcile-project.',
      [Counted(pModel.LeftOut, 'unit', 'units')]);
  pSb.Append('</p>');
  if pModel.IndexedUnix > 0 then
    pSb.Append('<p class="muted">Indexed on ').Append(DateText(pModel.IndexedUnix)).Append(' (UTC).</p>');
  pSb.Append('</aside>' + LF);
end;

procedure AddMarks(const pSb: TStringBuilder);
begin
  pSb.Append('<svg id="marks" aria-hidden="true"><defs>');
  for var Name in MARKS do
    pSb.AppendFormat(MARK, [Name]);
  pSb.Append('</defs></svg>' + LF);
end;

function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string; const pLinkData: string = ''): string;
begin
  var HasTour:= pTourHtml <> '';
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
    SB.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
    SB.Append('<title>').Append(HtmlEscape(pModel.Project)).Append(' - Project Explorer</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
    SB.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
    AddMarks(SB);
    AddHeader(SB, pModel, HasTour);
    SB.Append('<div id="body"><div id="stage">' + LF);
    AddMaps(SB, pModel);
    if HasTour then
      AddTour(SB, pTourHtml);
    SB.Append('<main id="view" hidden></main>' + LF + '</div>' + LF);
    AddGuide(SB, pModel, HasTour);
    SB.Append('</div>' + LF + '<script type="application/json" id="explorer-data">').Append(ExplorerPageData(pModel)).Append('</script>' + LF);
    SB.Append('<script type="application/json" id="explorer-routines">').Append(ExplorerRoutineData(pModel)).Append('</script>' + LF);
    if pLinkData <> '' then
      SB.Append('<script type="application/json" id="wiki-links">').Append(pLinkData.Replace('<', '\u003c')).Append('</script>' + LF);
    SB.Append('<script>' + LF).Append(ExplorerScript).Append(LF + '</script>' + LF + '</body></html>' + LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
