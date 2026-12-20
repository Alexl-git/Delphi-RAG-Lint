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
/// <returns>7-bit text; style, script and data are inside and nothing is fetched.</returns>
/// <remarks>A unit with an empty Path gets no source link, and without any Path the choice of the editor is left out too. The
/// content policy allows inline style and script only.</remarks>
function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string): string;

implementation

uses
  System.SysUtils, System.Types, System.Math, System.Generics.Collections, System.Generics.Defaults, DRagLint.Charts.Text, DRagLint.Site.Html,
  DRagLint.Explorer.Html, DRagLint.Explorer.Script;

const
  LF = #10;

  { geometry of a map, in SVG units }
  MAP_WIDTH = 1000;
  GUTTER = 72;
  MAP_MARGIN = 4;
  WIDE_COLUMNS = 4;
  MANY_COLUMNS = 5;
  WIDE_BOX = 208;
  SMALL_BOX = 166;
  WIDE_CHARS = 33;
  SMALL_CHARS = 25;
  WIDE_NAME_CHARS = 26;
  SMALL_NAME_CHARS = 20;
  BOX_HEIGHT = 92;
  ROW_GAP = 44;
  BAND_PAD = 12;
  BAND_GAP = 22;
  { from this many layers on, every second row moves half a place, so that an arrow over a layer can be seen }
  STAGGER_LAYERS = 3;
  LABEL_X = 10;
  LABEL_Y = 24;
  TEXT_X = 11;
  NAME_Y = 20;
  COUNT_Y = 36;
  RULE_Y = 43;
  LINE_Y = 57;
  LINE_STEP = 14;
  LINES_SHOWN = 3;
  ELLIPSIS = '...';
  STACK_SHIFT = 4;
  HALF = 2;
  PORT_INSET = 18;
  PORT_LANES = 7;
  PORT_STEP = 4;
  ARROW_ROOM = 2;
  BACK_SHIFT = 14;
  BEND_SHARE = 0.5;
  SIDE_BEND = 34;
  { arrow width: 1 entry, 2-5, 6-20, more }
  WIDTH_STEPS: array[0..2] of Integer = (1, 5, 20);
  { a map with more arrows shows only the strongest of each box until something is selected }
  QUIET_ARROWS = 24;
  SHOWN_PER_BOX = 1;

  MARKS: array[0..4] of string = ('rest', 'back', 'tangle', 'out', 'in');
  KIND_CLASS: array[TExplorerArrowKind] of string = ('forward', 'back', 'tangle');
  MARK = '<marker id="mk-%s" markerUnits="userSpaceOnUse" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="10" markerHeight="10" orient="auto"><path class="mk-%0:s" d="M0 1L10 5L0 9z"/></marker>';

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--soft:#e9edf3;--accent:#1d5fc2;--onaccent:#fff;--in:#0c7364;--back:#b92c3b;--tangle:#985000;--rest:#8b96a7}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--soft:#222a35;--accent:#82b1ff;--onaccent:#0d1726;--in:#5fcab7;--back:#ff8b95;--tangle:#eeb062;--rest:#7d899a}}' + LF +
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
    '.map{margin:0 auto;max-width:1340px}.js .map{display:none}.js .map.on{display:block}.map svg{display:block;width:100%;height:auto}' + LF +
    '.band{fill:var(--soft)}.lay{fill:var(--muted);font-size:11px}' + LF +
    '.box{cursor:pointer}.box:hover{text-decoration:none}.box rect{fill:var(--card);stroke:var(--line);stroke-width:1}.box:hover rect{stroke:var(--accent)}.box:focus{outline:none}.box:focus-visible rect{stroke:var(--accent);stroke-width:2.5}' + LF +
    '.box.sel rect{stroke:var(--accent);stroke-width:2.5}' + LF +
    '.box text{fill:var(--ink);font-size:11.5px}.box .bn{font-size:13.5px;font-weight:600}.box .bc{fill:var(--muted);font-size:11.5px}.box .many{fill:var(--soft);stroke:var(--line)}.box .rule{stroke:var(--soft)}' + LF +
    '.focus .box text{opacity:.45}.focus .box.near text,.focus .box.sel text{opacity:1}.box.near rect{stroke:var(--rest)}' + LF +
    '.e{cursor:pointer}.e path{fill:none}.e .hit{stroke:transparent;stroke-width:11}.e .l{stroke:var(--rest);opacity:.75;marker-end:url(#mk-rest)}' + LF +
    '.e.back .l{stroke:var(--back);stroke-dasharray:6 4;marker-end:url(#mk-back)}.e.tangle .l{stroke:var(--tangle);marker-end:url(#mk-tangle)}' + LF +
    '.w1{stroke-width:1}.w2{stroke-width:1.8}.w3{stroke-width:2.8}.w4{stroke-width:4}' + LF +
    '.js .e{display:none}.js .e.rest,.js .all .e{display:inline}.js .focus .e{display:none}.js .focus .e.out,.js .focus .e.in,.js .focus .e.one{display:inline}' + LF +
    '.e.out .l,.e.in .l,.e.one .l{opacity:1}.e.out .l{stroke:var(--accent);marker-end:url(#mk-out)}.e.in .l{stroke:var(--in);marker-end:url(#mk-in)}.e:hover .l{opacity:1;stroke-width:4}' + LF +
    '#marks{position:absolute;width:0;height:0}.mk-rest{fill:var(--rest)}.mk-back{fill:var(--back)}.mk-tangle{fill:var(--tangle)}.mk-out{fill:var(--accent)}.mk-in{fill:var(--in)}' + LF +
    '.cols{display:grid;grid-template-columns:minmax(170px,1fr) minmax(300px,2.4fr) minmax(170px,1fr);gap:16px;align-items:start}' + LF +
    '.col{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:12px 14px;min-width:0}.col>h3:first-child{margin:0 0 6px}.col>h3 small{display:block;font-weight:400}.col.mid{border-top:3px solid var(--accent)}.col.mid>h2{margin-bottom:2px}' + LF +
    '.rows li{border-top:1px solid var(--soft)}.rows li:first-child{border-top:0}.rows small{display:block;color:var(--muted);overflow-wrap:anywhere}.rows p{margin:1px 0 0}.rows .on{margin:0 -8px;padding-left:8px;padding-right:8px;background:var(--soft);border-radius:4px}' + LF +
    '.tag{font-size:12px;color:var(--in);border:1px solid;border-radius:4px;padding:0 5px;margin-left:6px}' + LF +
    '#tour{max-width:1240px;margin:0 auto}.js #tour{display:none}.js #tour.on{display:grid;grid-template-columns:260px minmax(0,1fr);gap:20px;align-items:start}' + LF +
    '#steps{display:none}.js #steps{display:block;background:var(--card);border:1px solid var(--line);border-radius:8px;padding:8px}#steps a{display:block;padding:6px 10px;border-radius:5px;color:var(--ink)}#steps a.on{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '.step{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:20px 24px;margin:0 0 16px;font-size:15px}.js .step{display:none}.js .step.on{display:block}.step h2{font-size:21px;margin-bottom:8px}.step ul{list-style:disc;padding-left:20px;margin:10px 0}.step li{padding:2px 0}.step p{max-width:75ch}' + LF +
    '#move{display:none}.js #move{display:flex;align-items:center;gap:14px}#move .btn[aria-disabled]{opacity:.4;pointer-events:none}' + LF +
    '@media (min-width:900px) and (min-height:420px){.js body{display:flex;flex-direction:column;height:100vh;overflow:hidden}.js #body{flex:1;min-height:0;display:flex;gap:16px;padding-bottom:0}.js #stage{flex:1;min-width:0;overflow:auto;padding:2px 4px 20px 2px}.js #panel{flex:0 0 clamp(310px,25vw,460px);overflow:auto;align-self:flex-start;max-height:calc(100% - 16px)}}' + LF +
    '@media (min-width:2200px){body{font-size:16px}h2{font-size:20px}h3,.n,#mapbar,header p{font-size:15px}#find{flex-basis:520px}.js #panel{flex-basis:560px}.cols{max-width:1700px;margin:0 auto}.step{font-size:17px}}' + LF +
    '@media (max-width:899px){.cols,.js #tour.on{grid-template-columns:minmax(0,1fr)}.col.mid{order:-1}#panel{margin-top:16px}}';

  GUIDE_READ =
    '<h3>How to read the map</h3><div class="lines">' +
    '<svg width="44" height="22" viewBox="0 0 44 22"><rect x="1" y="1" width="42" height="20" rx="4" fill="none" stroke="currentColor"/></svg><span>An area: units that belong together</span>' +
    '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--rest);marker-end:url(#mk-rest)"/></svg><span>Uses: from the user to the used. Thicker is more</span>';
  GUIDE_BACK = '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--back);stroke-dasharray:6 4;marker-end:url(#mk-back)"/></svg><span>Dashed: the weaker direction when two use each other</span>';
  GUIDE_TANGLE = '<svg width="44" height="12" viewBox="0 0 44 12"><path class="w2" d="M1 6L42 6" style="stroke:var(--tangle);marker-end:url(#mk-tangle)"/></svg><span>Part of a circle of areas that use each other</span>';
  GUIDE_LAYERS = '</div><p class="muted">What others build on is at the bottom.</p>';
  GUIDE_KEYS =
    '<h3>Mouse and keys</h3><div class="keys"><span>Click</span><span>Details of an area or an arrow</span><span>Double click</span><span>Open the area</span>' +
    '<kbd>/</kbd><span>Search</span><kbd>Esc</kbd><span>One level up</span><span><kbd>Tab</kbd> <kbd>Enter</kbd></span><span>Go to a box; Enter again opens it</span><span>Arrow keys</span><span>Next box, or next step of the tour</span></div>';

type
  { one map as SVG }
  TMapDrawing = class
  private
    FModel: TExplorerModel;
    FMap: TExplorerMap;
    FColumns: Integer;
    FBoxWidth: Integer;
    FRects: TArray<TRect>;
    FBands: TArray<TRect>;
    FHeight: Integer;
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

{ '#map=' and the folder. A folder can have a second map (see LayOutMap): its place is added }
function MapHash(const pModel: TExplorerModel; pMap: Integer): string;
begin
  var Folder:= Default(TExplorerArea);
  Folder.Id:= pModel.Maps[pMap].Folder;
  for var M:= 0 to pMap - 1 do
    if pModel.Maps[M].Folder = Folder.Id then
    begin
      Folder.Id:= Folder.Id + '~' + IntToStr(pMap);
      Break;
    end;
  Result:= AreaHash(Folder).Replace('#area=', '#map=');
end;

{ a name that fits: a dotted name loses its first parts, any other its end }
function Fitted(const pName: string; pChars: Integer): string;
begin
  Result:= pName;
  while (Result.Length > pChars) and (Result.IndexOf('.') >= 0) do
    Result:= Result.Substring(Result.IndexOf('.') + 1);
  if Result.Length > pChars then
    Result:= Result.Substring(0, pChars - Length(ELLIPSIS)) + ELLIPSIS;
end;

{ ---------- the drawing of one map ---------- }

constructor TMapDrawing.Create(const pModel: TExplorerModel; pMap: Integer);
begin
  inherited Create;
  FModel:= pModel;
  FMap:= pModel.Maps[pMap];
  FColumns:= if Length(FMap.Boxes) > WIDE_COLUMNS * WIDE_COLUMNS then MANY_COLUMNS else WIDE_COLUMNS;
  FBoxWidth:= if FColumns = WIDE_COLUMNS then WIDE_BOX else SMALL_BOX;
  PlaceBoxes;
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
  var Pitch:= (MAP_WIDTH - GUTTER - MAP_MARGIN) div FColumns;
  var Left:= GUTTER + (Pitch * (FColumns - Length(pRow) + pShift) + Pitch - FBoxWidth) div HALF;
  for var I:= 0 to High(pRow) do
    FRects[pRow[I]]:= TRect.Create(TPoint.Create(Left + I * Pitch, pTop), FBoxWidth, BOX_HEIGHT);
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
      Inc(Y, BOX_HEIGHT + (if R < Rows - 1 then ROW_GAP else BAND_PAD));
    end;
    FBands[Layer]:= Rect(0, BandTop, MAP_WIDTH, Y);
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
    Result:= pBox.CenterPoint.X + Round(Reach * (pOther.CenterPoint.X - pBox.CenterPoint.X) / MAP_WIDTH) +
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
      [FBands[L].Top, MAP_WIDTH, FBands[L].Height, LABEL_X, FBands[L].Top + LABEL_Y, Name]);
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
  var Narrow:= FColumns = MANY_COLUMNS;
  pSb.AppendFormat('<a class="box" href="%s" data-b="%d" aria-label="%s, %s"><title>%2:s, %3:s</title>', [BoxHref(pBox), pIndex, HtmlEscape(pBox.Name), Count]);
  if pBox.Area = EXPLORER_NONE then
    pSb.AppendFormat('<rect class="many" x="%d" y="%d" width="%d" height="%d" rx="6"/>', [pRect.Left + STACK_SHIFT, pRect.Top + STACK_SHIFT, pRect.Width, pRect.Height]);
  pSb.AppendFormat('<rect x="%d" y="%d" width="%d" height="%d" rx="6"/>', [pRect.Left, pRect.Top, pRect.Width, pRect.Height]);
  pSb.AppendFormat('<text class="bn" x="%d" y="%d">%s</text>', [pRect.Left + TEXT_X, pRect.Top + NAME_Y,
    HtmlEscape(Fitted(pBox.Name, if Narrow then SMALL_NAME_CHARS else WIDE_NAME_CHARS))]);
  pSb.AppendFormat('<text class="bc" x="%d" y="%d">%s</text><path class="rule" d="M%d %dH%d"/>', [pRect.Left + TEXT_X, pRect.Top + COUNT_Y, Count,
    pRect.Left + TEXT_X, pRect.Top + RULE_Y, pRect.Right - TEXT_X]);
  var Lines:= BoxLines(pBox);
  for var I:= 0 to High(Lines) do
    pSb.AppendFormat('<text x="%d" y="%d">%s</text>', [pRect.Left + TEXT_X, pRect.Top + LINE_Y + I * LINE_STEP,
      HtmlEscape(Fitted(Lines[I], if Narrow then SMALL_CHARS else WIDE_CHARS))]);
  pSb.Append('</a>' + LF);
end;

function TMapDrawing.Svg: string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.AppendFormat('<svg viewBox="0 0 %d %d" role="group" aria-label="Map of %s">' + LF, [MAP_WIDTH, FHeight + STACK_SHIFT,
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
    'aria-label="Search a unit, class or area" placeholder="Search a unit, class or area  ( / )" autocomplete="off" spellcheck="false">' +
    '<ul id="hits" role="listbox" aria-label="Found" hidden></ul></div>' + LF);
  if HasPaths then
    pSb.Append('<label id="edit">Open source in <select id="editor"><option value="draglint://open?file={file}&amp;line={line}">RAD Studio</option>' +
      '<option value="vscode://file/{file}:{line}">VS Code</option></select></label>');
  pSb.Append('</div></header>' + LF + '<nav id="crumbs" aria-label="Where you are"></nav>' + LF);
end;

procedure AddMaps(const pSb: TStringBuilder; const pModel: TExplorerModel);
begin
  pSb.Append('<main id="map">' + LF + '<div id="mapbar"><span class="muted"><span id="quiet">Each box shows its strongest arrow. </span>Select a box to see all it uses and all that use it.</span>' +
    '<label><input type="checkbox" id="every"> Show all arrows</label></div>' + LF);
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
    pSb.AppendFormat(' %s of the index left out: library code, or not named in the project file. To find a missing unit run drag-lint reconcile-project.',
      [Counted(pModel.LeftOut, 'unit', 'units')]);
  pSb.Append('</p><p class="muted name">Index: ').Append(HtmlEscape(pModel.Fingerprint)).Append('</p></aside>' + LF);
end;

procedure AddMarks(const pSb: TStringBuilder);
begin
  pSb.Append('<svg id="marks" aria-hidden="true"><defs>');
  for var Name in MARKS do
    pSb.AppendFormat(MARK, [Name]);
  pSb.Append('</defs></svg>' + LF);
end;

function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string): string;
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
    SB.Append('</div>' + LF + '<script type="application/json" id="explorer-data">').Append(ExplorerJson(pModel)).Append('</script>' + LF);
    SB.Append('<script>' + LF).Append(ExplorerScript).Append(LF + '</script>' + LF + '</body></html>' + LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
