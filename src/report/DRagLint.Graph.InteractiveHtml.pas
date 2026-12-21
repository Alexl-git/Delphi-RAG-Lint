unit DRagLint.Graph.InteractiveHtml;

{ drag-lint 2.1 -- `graph --format html --interactive`: one self-contained page of the unit graph (G10).

  Pure: the caller (DRagLint.CLI.GraphInteractive) fills a TInteractiveGraph from the index; this unit lays it out and writes
  the page. The layout is computed here, not by Graphviz and not in the browser: the page needs no tool, no network and no
  random start, so the same graph always gives the same bytes. Each community is a disc (the sunflower pattern, the most
  linked unit in the middle); the discs are packed in rows, largest first. The browser draws on one canvas and only moves
  the view (zoom, pan), so a page of a few thousand nodes still opens at once. }

interface

type
  /// <summary>A call across units in a symbol detail: the other end, by name and by page node.</summary>
  TInteractiveRef = record
    /// <summary>The unit's node on the page that holds the detail; -1 = the unit is not on the page.</summary>
    Node: Integer;
    /// <summary>'Unit.Symbol' of the other end.</summary>
    Name: string;
  end;

  /// <summary>One node of the page: a unit, or (community level) a whole community; in a symbol detail, a class,
  /// interface or routine of the unit.</summary>
  TInteractiveNode = record
    /// <summary>The name shown and searched: the unit name, or 'N: caption' for a community.</summary>
    Id: string;
    /// <summary>Full path of the unit; '' for a community.</summary>
    Path: string;
    /// <summary>Community id; -1 = in none.</summary>
    Community: Integer;
    /// <summary>Units it stands for: 1 for a unit.</summary>
    Members: Integer;
    /// <summary>Position and radius in page units; set by LayoutInteractiveGraph.</summary>
    X, Y, Radius: Integer;
    /// <summary>Symbol detail only: 'class', 'interface', 'method' or 'routine'; '' on the page itself.</summary>
    Kind: string;
    /// <summary>Symbol detail only: line of the declaration or body.</summary>
    Line: Integer;
    /// <summary>Symbol detail only: the routines of other units it calls.</summary>
    CallsOut: TArray<TInteractiveRef>;
    /// <summary>Symbol detail only: the routines of other units that call it.</summary>
    CallsIn: TArray<TInteractiveRef>;
  end;

  /// <summary>One link: FromNode uses or calls ToNode (positions in TInteractiveGraph.Nodes).</summary>
  TInteractiveEdge = record
    /// <summary>The node that uses or calls.</summary>
    FromNode: Integer;
    /// <summary>The node used or called; never FromNode.</summary>
    ToNode: Integer;
    /// <summary>Certain calls along the link (community level: summed); 0 = a uses entry only.</summary>
    Calls: Integer;
  end;

  /// <summary>One community shown in the legend.</summary>
  TInteractiveCommunity = record
    /// <summary>Its id, as `drag-lint communities` numbers it.</summary>
    Id: Integer;
    /// <summary>'Unit (folder)': its most used member and shared folder.</summary>
    Caption: string;
    /// <summary>Its units on the page.</summary>
    Size: Integer;
  end;

  /// <summary>Everything the page shows.</summary>
  TInteractiveGraph = record
    /// <summary>The project name: the index file without its extension.</summary>
    Project: string;
    /// <summary>The --db argument, as the commands in the side panel repeat it.</summary>
    DbPath: string;
    /// <summary>INTERACTIVE_LEVEL_UNIT or INTERACTIVE_LEVEL_COMMUNITY.</summary>
    Level: string;
    /// <summary>A sentence above the panel ('' = none): why the page shows communities.</summary>
    Notice: string;
    /// <summary>Units in scope (the header count, whatever the level).</summary>
    UnitCount: Integer;
    /// <summary>Unit links in scope (the header count, whatever the level).</summary>
    LinkCount: Integer;
    /// <summary>The nodes, in the order the caller decides (it must not depend on the run).</summary>
    Nodes: TArray<TInteractiveNode>;
    /// <summary>The links.</summary>
    Edges: TArray<TInteractiveEdge>;
    /// <summary>The communities of the legend, by Id. In a symbol detail: the classes and interfaces, Id = position.</summary>
    Communities: TArray<TInteractiveCommunity>;
    /// <summary>Per node ('' = none, else Length(Nodes) entries): the symbol detail of the unit (InteractiveDetailJson),
    /// written into a data element of its own that the page parses only when the unit is opened.</summary>
    Details: TArray<string>;
    /// <summary>Symbols per detail (the count on the Open button); parallel to Details.</summary>
    DetailSymbols: TArray<Integer>;
    /// <summary>A sentence for the units without a detail ('' = none left out): why, and the flag that changes it.</summary>
    DetailNotice: string;
  end;

const
  /// <summary>One node per unit.</summary>
  INTERACTIVE_LEVEL_UNIT = 'unit';
  /// <summary>One node per community (the units were above the node limit).</summary>
  INTERACTIVE_LEVEL_COMMUNITY = 'community';
  /// <summary>Default of --node-limit.</summary>
  INTERACTIVE_DEFAULT_NODE_LIMIT = 400;
  /// <summary>Default of --symbol-budget, in KB: the symbol details of all units of a unit-level page together.</summary>
  INTERACTIVE_DEFAULT_SYMBOL_BUDGET_KB = 8192;

/// <summary>Sets X, Y and Radius of every node: one disc per community (unit level) or per node (community level), the
/// discs packed in rows, largest first.</summary>
/// <param name="pGraph">The graph; only the positions change.</param>
/// <remarks>Deterministic: no random start, no iteration; ties by id, then position.</remarks>
procedure LayoutInteractiveGraph(var pGraph: TInteractiveGraph);

/// <summary>The page: HTML with the data as JSON and the script inline; 7-bit, no address outside the page.</summary>
/// <param name="pGraph">The graph, laid out (LayoutInteractiveGraph).</param>
/// <returns>The whole document. A Content-Security-Policy of default-src 'none' keeps the browser from fetching anything.</returns>
function InteractiveGraphHtml(const pGraph: TInteractiveGraph): string;

/// <summary>The symbol detail of one unit as one JSON object: its classes, interfaces and routines, the call and member
/// edges between them, and per routine the calls into and from other units.</summary>
/// <param name="pUnit">The unit name.</param>
/// <param name="pSub">The symbols as nodes (Kind, Line, CallsOut, CallsIn set; Community = position in Communities, the
/// classes, or -1), Edges = member (Calls 0) and call (Calls 1) edges inside the unit.</param>
/// <returns>The JSON text, 7-bit. With two symbols or more the nodes carry a layout (LayoutInteractiveGraph, one disc
/// per class) and "layout":true; with fewer, no positions and "layout":false.</returns>
/// <remarks>Pure and deterministic: same input, same bytes.</remarks>
function InteractiveDetailJson(const pUnit: string; const pSub: TInteractiveGraph): string;

implementation

uses
  System.SysUtils, System.Math, System.Generics.Collections, System.Generics.Defaults;

const
  LF = #10;
  { distance scale of the sunflower pattern, in page units }
  SPACING = 16.0;
  { room around a disc and between two discs }
  DISC_PAD = 12.0;
  { the golden angle in radians: no two units of a disc line up }
  GOLDEN_ANGLE = 2.39996322972865332;
  { rows are this much wider than the square of the total area (screens are wide) }
  ROW_ASPECT = 1.4;
  { unit radius: base + growth * sqrt(links), at most base + cap }
  UNIT_RADIUS_BASE = 4;
  UNIT_RADIUS_GROWTH = 1.5;
  UNIT_RADIUS_CAP = 10;
  { community radius: base + growth * sqrt(members) }
  COMMUNITY_RADIUS_BASE = 6;
  COMMUNITY_RADIUS_GROWTH = 3;
  NO_COMMUNITY_FILL = '#eeeeee';
  PALETTE: array[0..11] of string = ('#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3', '#fdb462',
    '#b3de69', '#fccde5', '#d9d9d9', '#bc80bd', '#ccebc5', '#ffed6f');
  FIRST_NON_ASCII = 127;
  FIRST_PRINTABLE = 32;
  { digits of a \u escape }
  HEX_DIGITS = 4;
  { the sunflower pattern starts half a step out, so the first unit is not exactly in the middle }
  SUNFLOWER_OFFSET = 0.5;

  PAGE_STYLE =
    'html,body{margin:0;height:100%;font:13px sans-serif;color:#222}' + LF +
    '#top{display:flex;gap:12px;align-items:center;height:40px;padding:0 10px;border-bottom:1px solid #ccc;background:#f6f6f6;box-sizing:border-box}' + LF +
    '#top h1{font-size:15px;margin:0}#search{width:260px}#stats{color:#555}' + LF +
    '#main{display:flex;height:calc(100% - 40px)}' + LF +
    '#side{width:340px;overflow:auto;border-right:1px solid #ccc;padding:8px;box-sizing:border-box}' + LF +
    '#stage{flex:1;position:relative;overflow:hidden}#cv{display:block}' + LF +
    '#notice,#detail-notice{background:#fff3cd;border:1px solid #e0c060;padding:6px;margin:0 0 8px}' + LF +
    '#hits{margin:4px 0;padding-left:18px}#legend label{display:block;white-space:nowrap}' + LF +
    '.sw{display:inline-block;width:12px;height:12px;border:1px solid #555;margin:0 4px;vertical-align:middle}' + LF +
    'pre{white-space:pre-wrap;background:#f4f4f4;padding:4px;font-size:12px}.path{font-family:monospace;word-break:break-all}' + LF +
    '.w{color:#888}h2{font-size:15px;margin:4px 0}h3{font-size:13px;margin:10px 0 2px}ul{margin:0;padding-left:18px}' + LF;

  { The script: reads the element 'dl-graph', fetches nothing, writes every text with textContent. No single quote.
    A unit's symbol detail is the element 'dl-u-<node>'; it is parsed only when the unit is opened (Open symbols, a
    double-click or '#<unit>' in the address), so the first draw does not pay for it. }
  PAGE_SCRIPT =
    '"use strict";' + LF +
    '(function(){' + LF +
    'const $=id=>document.getElementById(id);' + LF +
    'const G=JSON.parse($("dl-graph").textContent);' + LF +
    'const cv=$("cv"),ctx=cv.getContext("2d"),panel=$("panel"),search=$("search"),hits=$("hits"),legend=$("legend");' + LF +
    'let N,E,C,out,inn,colour,U=-1,D=null,home=null;' + LF +
    'function use(nodes,edges,comms){N=nodes;E=edges;C=comms;colour={};C.forEach(c=>colour[c.id]=c.color);' + LF +
    ' out=N.map(()=>[]);inn=N.map(()=>[]);E.forEach(e=>{out[e[0]].push(e);inn[e[1]].push(e);});N.forEach((n,i)=>{n.i=i;});}' + LF +
    'use(G.nodes,G.edges,G.communities);' + LF +
    'const hidden={};let sel=-1,hov=-1,sx=1,ox=0,oy=0,drag=null;' + LF +
    'function size(){const r=cv.parentNode.getBoundingClientRect();cv.width=Math.max(200,Math.floor(r.width));cv.height=Math.max(200,Math.floor(r.height));}' + LF +
    'function fit(){let a=0,b=0,c=1,d=1;if(N.length){a=b=1e9;c=d=-1e9;}' + LF +
    ' N.forEach(n=>{a=Math.min(a,n.x-n.r);b=Math.min(b,n.y-n.r);c=Math.max(c,n.x+n.r);d=Math.max(d,n.y+n.r);});' + LF +
    ' sx=Math.min(cv.width/(c-a+40),cv.height/(d-b+40));ox=cv.width/2-sx*(a+c)/2;oy=cv.height/2-sx*(b+d)/2;}' + LF +
    'function vis(n){return U>=0||!hidden[n.community];}' + LF +
    'function near(i){if(i<0)return null;const s=new Set([i]);out[i].forEach(e=>s.add(e[1]));inn[i].forEach(e=>s.add(e[0]));return s;}' + LF +
    'function draw(){ctx.setTransform(1,0,0,1,0,0);ctx.clearRect(0,0,cv.width,cv.height);ctx.setTransform(sx,0,0,sx,ox,oy);' + LF +
    ' const f=sel>=0?sel:hov,H=near(f);' + LF +
    ' E.forEach(e=>{const a=N[e[0]],b=N[e[1]];if(!vis(a)||!vis(b))return;const on=H&&(e[0]===f||e[1]===f);' + LF +
    '  ctx.strokeStyle=on?(e[0]===f?"#d62728":"#1f77b4"):(H?"rgba(0,0,0,0.04)":"rgba(0,0,0,0.12)");' + LF +
    '  ctx.lineWidth=(on?2:1)/sx;ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);ctx.stroke();});' + LF +
    ' N.forEach(n=>{if(!vis(n))return;ctx.globalAlpha=H&&!H.has(n.i)?0.25:1;ctx.fillStyle=colour[n.community]||"' + NO_COMMUNITY_FILL + '";' + LF +
    '  ctx.strokeStyle=n.i===sel?"#000":"#555";ctx.lineWidth=(n.i===sel?3:1)/sx;ctx.beginPath();ctx.arc(n.x,n.y,n.r,0,2*Math.PI);ctx.fill();ctx.stroke();});' + LF +
    ' ctx.globalAlpha=1;ctx.fillStyle="#000";ctx.font=(11/sx)+"px sans-serif";' + LF +
    ' N.forEach(n=>{if(vis(n)&&(sx*n.r>9||(H&&H.has(n.i))))ctx.fillText(n.id,n.x+n.r+2/sx,n.y+4/sx);});}' + LF +
    'function hit(px,py){const x=(px-ox)/sx,y=(py-oy)/sx;let best=-1,bd=1e18;' + LF +
    ' N.forEach(n=>{if(!vis(n))return;const d=(n.x-x)**2+(n.y-y)**2,r=Math.max(n.r,6/sx);if(d<=r*r&&d<bd){bd=d;best=n.i;}});return best;}' + LF +
    'function el(tag,text,cls){const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e;}' + LF +
    'function button(text,fn){const b=el("button",text);b.onclick=fn;return b;}' + LF +
    'function link(i){const a=el("a",N[i].id);a.href="#";a.onclick=ev=>{ev.preventDefault();pick(i,true);};return a;}' + LF +
    'function list(title,edges,end){const box=el("div");box.appendChild(el("h3",title+" ("+edges.length+")"));const ul=el("ul");' + LF +
    ' edges.slice().sort((p,q)=>q[2]-p[2]||(N[p[end]].id<N[q[end]].id?-1:1)).forEach(e=>{const li=el("li");li.appendChild(link(e[end]));' + LF +
    '  if(e[2]&&U<0)li.appendChild(el("span"," "+e[2]+" calls","w"));ul.appendChild(li);});box.appendChild(ul);return box;}' + LF +
    'function ask(lines,map){panel.appendChild(el("h3","Ask drag-lint"));' + LF +
    ' lines.forEach(t=>{let s=t;for(const k in map)s=s.split("{"+k+"}").join(map[k]);panel.appendChild(el("pre",s));});}' + LF +
    'function detail(i){return G.level==="unit"?$("dl-u-"+i):null;}' + LF +
    'function pick(i,centre){sel=i;panel.textContent="";' + LF +
    ' if(U>=0)pickSymbol(i);else if(i<0)panel.appendChild(el("p",G.hint));else pickUnit(i);' + LF +
    ' if(i>=0&&centre){ox=cv.width/2-sx*N[i].x;oy=cv.height/2-sx*N[i].y;}draw();}' + LF +
    'function pickUnit(i){const n=N[i],unit=G.level==="unit",d=detail(i);panel.appendChild(el("h2",n.id));' + LF +
    ' if(n.path)panel.appendChild(el("p",n.path,"path"));' + LF +
    ' const c=C.find(x=>x.id===n.community);' + LF +
    ' panel.appendChild(el("p",(c?"Community "+c.id+": "+c.caption:"No community")+(unit?"":", "+n.members+" units")));' + LF +
    ' if(d)panel.appendChild(button("Open symbols ("+d.getAttribute("data-symbols")+")",()=>openUnit(i)));' + LF +
    ' else if(unit&&G.detailNotice)panel.appendChild(el("p",G.detailNotice,"w"));' + LF +
    ' panel.appendChild(el("p","Fan-out "+out[i].length+", fan-in "+inn[i].length));' + LF +
    ' panel.appendChild(list(unit?"Uses":"Links to",out[i],1));panel.appendChild(list(unit?"Used by":"Linked from",inn[i],0));' + LF +
    ' ask(G.ask.filter(t=>n.community>=0||t.indexOf("{community}")<0),{id:n.id,community:String(n.community)});}' + LF +
    'function openUnit(i){const d=detail(i);if(!d)return;D=JSON.parse(d.textContent);' + LF +
    ' if(D.layout){home={sx:sx,ox:ox,oy:oy,unit:i};U=i;use(D.nodes,D.edges,D.classes);fit();sel=-1;hov=-1;showUnit();draw();}' + LF +
    ' else{sel=i;showUnit();}}' + LF +
    'function back(){const i=U>=0?home.unit:sel;if(U>=0){use(G.nodes,G.edges,G.communities);U=-1;sx=home.sx;ox=home.ox;oy=home.oy;}' + LF +
    ' D=null;hov=-1;pick(i,false);}' + LF +
    'function showUnit(){panel.textContent="";panel.appendChild(button(D.layout?"Back to the project":"Back",back));' + LF +
    ' panel.appendChild(el("h2",D.unit));panel.appendChild(el("p",D.symbols+" symbols, "+D.callEdges+" calls inside the unit"));' + LF +
    ' const ul=el("ul");D.nodes.slice().sort((p,q)=>p.line-q.line||(p.id<q.id?-1:1)).forEach(n=>{const li=el("li");' + LF +
    '  li.appendChild(D.layout?link(n.i):el("span",n.id));li.appendChild(el("span"," "+n.kind+", line "+n.line,"w"));ul.appendChild(li);});' + LF +
    ' panel.appendChild(ul);if(!D.layout)D.nodes.forEach(n=>symbolInfo(n,-1));}' + LF +
    'function pickSymbol(i){if(i<0){showUnit();return;}panel.appendChild(button("Back to "+D.unit,()=>pick(-1,false)));symbolInfo(N[i],i);}' + LF +
    'function cross(title,refs){const box=el("div");box.appendChild(el("h3",title+" ("+refs.length+")"));const ul=el("ul");' + LF +
    ' refs.forEach(r=>{const li=el("li");if(r[0]>=0&&$("dl-u-"+r[0])){const a=el("a",r[1]);a.href="#";' + LF +
    '  a.onclick=ev=>{ev.preventDefault();jump(r[0]);};li.appendChild(a);}else li.appendChild(el("span",r[1]));ul.appendChild(li);});' + LF +
    ' box.appendChild(ul);return box;}' + LF +
    'function symbolInfo(n,i){panel.appendChild(el("h2",n.id));panel.appendChild(el("p",n.kind+", line "+n.line+" of "+D.unit));' + LF +
    ' if(i>=0){const mem=out[i].filter(e=>e[2]===0);if(mem.length)panel.appendChild(list("Members",mem,1));' + LF +
    '  panel.appendChild(list("Calls in "+D.unit,out[i].filter(e=>e[2]>0),1));panel.appendChild(list("Called in "+D.unit+" by",inn[i].filter(e=>e[2]>0),0));}' + LF +
    ' panel.appendChild(cross("Calls into other units",n.to||[]));panel.appendChild(cross("Called from other units",n.from||[]));' + LF +
    ' ask(G.askSymbol,{unit:D.unit,symbol:n.id,bare:n.id.split(".").pop()});}' + LF +
    'function jump(u){if(U>=0)back();pick(u,true);openUnit(u);}' + LF +
    'function find(q){hits.textContent="";if(!q)return [];q=q.toLowerCase();' + LF +
    ' const m=N.filter(n=>n.id.toLowerCase().includes(q)||(n.path||"").toLowerCase().includes(q)).slice(0,20);' + LF +
    ' m.forEach(n=>{const li=el("li");li.appendChild(link(n.i));hits.appendChild(li);});return m;}' + LF +
    'search.oninput=()=>find(search.value);' + LF +
    'search.onkeydown=ev=>{if(ev.key==="Enter"){const m=find(search.value);if(m.length)pick(m[0].i,true);}' + LF +
    ' else if(ev.key==="Escape"){search.value="";find("");search.blur();}};' + LF +
    'document.addEventListener("keydown",ev=>{if(document.activeElement===search)return;' + LF +
    ' if(ev.key==="/"){ev.preventDefault();search.focus();}else if(ev.key==="Escape"&&D)back();});' + LF +
    'C.forEach(c=>{const l=el("label"),b=el("input"),s=el("span","","sw");b.type="checkbox";b.checked=true;' + LF +
    ' b.onchange=()=>{hidden[c.id]=!b.checked;draw();};s.style.background=c.color;' + LF +
    ' l.appendChild(b);l.appendChild(s);l.appendChild(el("span",c.id+" "+c.caption+" ("+c.size+")"));legend.appendChild(l);});' + LF +
    'cv.onmousedown=ev=>{drag={x:ev.offsetX,y:ev.offsetY,ox:ox,oy:oy,moved:false};};' + LF +
    'cv.onmousemove=ev=>{if(drag){const dx=ev.offsetX-drag.x,dy=ev.offsetY-drag.y;if(Math.abs(dx)+Math.abs(dy)>3)drag.moved=true;' + LF +
    '  if(drag.moved){ox=drag.ox+dx;oy=drag.oy+dy;draw();}return;}' + LF +
    ' const h=hit(ev.offsetX,ev.offsetY);if(h!==hov){hov=h;cv.style.cursor=h>=0?"pointer":"default";if(sel<0)draw();}};' + LF +
    'window.addEventListener("mouseup",ev=>{if(drag&&!drag.moved&&ev.target===cv)pick(hit(ev.offsetX,ev.offsetY),false);drag=null;});' + LF +
    'cv.ondblclick=ev=>{if(U>=0)return;const h=hit(ev.offsetX,ev.offsetY);if(h>=0&&detail(h))openUnit(h);};' + LF +
    'cv.addEventListener("wheel",ev=>{ev.preventDefault();const k=Math.exp(-ev.deltaY*0.0015),x=ev.offsetX,y=ev.offsetY;' + LF +
    ' ox=x-(x-ox)*k;oy=y-(y-oy)*k;sx*=k;draw();},{passive:false});' + LF +
    '$("fit").onclick=()=>{fit();draw();};' + LF +
    'window.addEventListener("resize",()=>{size();draw();});' + LF +
    'const want=decodeURIComponent(location.hash.slice(1)),start=want?N.findIndex(n=>n.id===want):-1;' + LF +
    'size();fit();pick(start,start>=0);if(start>=0)openUnit(start);' + LF +
    'document.body.setAttribute("data-drawn-ms",String(Math.round(performance.now())));' + LF +
    '})();' + LF;

{ the fill of a community: the twelve light colours dot uses (ColorBrewer Set3), in turn; light grey for none }
function InteractiveCommunityColour(pId: Integer): string;
begin
  Result:= if pId < 0 then NO_COMMUNITY_FILL else PALETTE[pId mod Length(PALETTE)];
end;

{ a JSON string literal, 7-bit: non-ASCII and the characters that could end a script element as \u escapes }
function JsonText(const pText: string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create(Length(pText) + 2);
  try
    B.Append('"');
    for var Ch: Char in pText do
      case Ch of
        '"': B.Append('\"');
        '\': B.Append('\\');
        '<', '>', '&': B.Append('\u').Append(IntToHex(Ord(Ch), HEX_DIGITS).ToLower);
      else
        if (Ord(Ch) < FIRST_PRINTABLE) or (Ord(Ch) >= FIRST_NON_ASCII) then B.Append('\u').Append(IntToHex(Ord(Ch), HEX_DIGITS).ToLower)
        else B.Append(Ch);
      end;
    B.Append('"');
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ HTML text, 7-bit: non-ASCII as numeric references }
function HtmlText(const pText: string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create(Length(pText));
  try
    for var Ch: Char in pText do
      case Ch of
        '&': B.Append('&amp;');
        '<': B.Append('&lt;');
        '>': B.Append('&gt;');
        '"': B.Append('&quot;');
      else
        if (Ord(Ch) < FIRST_PRINTABLE) or (Ord(Ch) >= FIRST_NON_ASCII) then B.Append('&#').Append(Ord(Ch)).Append(';')
        else B.Append(Ch);
      end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

type
  { one disc of the layout }
  TDisc = record
    Key: Integer;
    Nodes: TArray<Integer>;
    Radius: Double;
  end;

procedure LayoutInteractiveGraph(var pGraph: TInteractiveGraph);
begin
  var Degree: TArray<Integer>;
  SetLength(Degree, Length(pGraph.Nodes));
  for var E: TInteractiveEdge in pGraph.Edges do
  begin
    Inc(Degree[E.FromNode]);
    Inc(Degree[E.ToNode]);
  end;
  var ByCommunity: Boolean:= pGraph.Level = INTERACTIVE_LEVEL_UNIT;
  var Discs: TArray<TDisc>:= nil;
  var DiscOf: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var I:= 0 to High(pGraph.Nodes) do
    begin
      var Node: TInteractiveNode:= pGraph.Nodes[I];
      Node.Radius:= if ByCommunity then UNIT_RADIUS_BASE + Round(Min(UNIT_RADIUS_CAP, Sqrt(Degree[I]) * UNIT_RADIUS_GROWTH))
        else COMMUNITY_RADIUS_BASE + Round(Sqrt(Node.Members) * COMMUNITY_RADIUS_GROWTH);
      pGraph.Nodes[I]:= Node;
      var Key: Integer:= if ByCommunity then Node.Community else I;
      var D: Integer;
      if not DiscOf.TryGetValue(Key, D) then
      begin
        D:= Length(Discs);
        DiscOf.Add(Key, D);
        var Disc:= Default(TDisc);
        Disc.Key:= Key;
        Discs:= Discs + [Disc];
      end;
      Discs[D].Nodes:= Discs[D].Nodes + [I];
    end;
  finally
    DiscOf.Free;
  end;
  { inside a disc: most linked first (the middle), then by id, then by position }
  var Nodes: TArray<TInteractiveNode>:= pGraph.Nodes;
  var Inner: IComparer<Integer>:= TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= Degree[pRight] - Degree[pLeft];
      if Result = 0 then Result:= CompareStr(Nodes[pLeft].Id, Nodes[pRight].Id);
      if Result = 0 then Result:= pLeft - pRight;
    end);
  var TotalArea: Double:= 0;
  var Widest: Double:= 0;
  for var D:= 0 to High(Discs) do
  begin
    TArray.Sort<Integer>(Discs[D].Nodes, Inner);
    Discs[D].Radius:= if ByCommunity then SPACING * Sqrt(Length(Discs[D].Nodes) + SUNFLOWER_OFFSET) + DISC_PAD
      else pGraph.Nodes[Discs[D].Nodes[0]].Radius + DISC_PAD;
    TotalArea:= TotalArea + Sqr(2 * Discs[D].Radius);
    Widest:= Max(Widest, 2 * Discs[D].Radius);
  end;
  { discs: largest first; no community (-1) after the others of its size }
  TArray.Sort<TDisc>(Discs, TComparer<TDisc>.Construct(
    function(const pLeft, pRight: TDisc): Integer
    begin
      Result:= Length(pRight.Nodes) - Length(pLeft.Nodes);
      if Result = 0 then Result:= Ord(pLeft.Key < 0) - Ord(pRight.Key < 0);
      if Result = 0 then Result:= pLeft.Key - pRight.Key;
    end));
  var RowWidth: Double:= Max(Widest, Sqrt(TotalArea) * ROW_ASPECT);
  var X: Double:= 0;
  var Y: Double:= 0;
  var RowHeight: Double:= 0;
  for var Disc: TDisc in Discs do
  begin
    var Diameter: Double:= 2 * Disc.Radius;
    if (X > 0) and (X + Diameter > RowWidth) then
    begin
      Y:= Y + RowHeight + DISC_PAD;
      X:= 0;
      RowHeight:= 0;
    end;
    var CentreX: Double:= X + Disc.Radius;
    var CentreY: Double:= Y + Disc.Radius;
    for var K:= 0 to High(Disc.Nodes) do
    begin
      var Distance: Double:= if Length(Disc.Nodes) = 1 then 0 else SPACING * Sqrt(K + SUNFLOWER_OFFSET);
      var Angle: Double:= K * GOLDEN_ANGLE;
      pGraph.Nodes[Disc.Nodes[K]].X:= Round(CentreX + Distance * Cos(Angle));
      pGraph.Nodes[Disc.Nodes[K]].Y:= Round(CentreY + Distance * Sin(Angle));
    end;
    X:= X + Diameter + DISC_PAD;
    RowHeight:= Max(RowHeight, Diameter);
  end;
end;

{ the data element: the graph as one JSON object }
function PageData(const pGraph: TInteractiveGraph): string;
begin
  var Unit_: Boolean:= pGraph.Level = INTERACTIVE_LEVEL_UNIT;
  var Db: string:= '"' + pGraph.DbPath + '"';
  var Ask: TArray<string>;
  if Unit_ then
    Ask:= ['drag-lint context --task "modify {id}" --db ' + Db + ' --format markdown',
      'drag-lint usages --name {id} --db ' + Db]
  else
    Ask:= ['drag-lint graph --db ' + Db + ' --format html --interactive --community {community} --output community-{community}.html',
      'drag-lint communities --db ' + Db];
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.Append('{"schema":"drag-lint.graph-page/1","level":').Append(JsonText(pGraph.Level));
    B.Append(',"project":').Append(JsonText(pGraph.Project));
    B.Append(',"hint":').Append(JsonText(if Unit_ then
      'Click a unit to see its file, what it uses and what uses it. Drag to pan, wheel to zoom, / to search.'
      else 'Click a community to see its links and the command that opens its units. Drag to pan, wheel to zoom, / to search.'));
    B.Append(',"ask":[');
    for var I:= 0 to High(Ask) do B.Append(if I = 0 then '' else ',').Append(JsonText(Ask[I]));
    B.Append('],"askSymbol":[').Append(JsonText('drag-lint context --task "modify {unit}.{symbol}" --db ' + Db + ' --format markdown'))
      .Append(',').Append(JsonText('drag-lint query find-callers --name {bare} --db ' + Db)).Append(']');
    B.Append(',"detailNotice":').Append(JsonText(pGraph.DetailNotice));
    B.Append(',"communities":[');
    for var I:= 0 to High(pGraph.Communities) do
    begin
      var C: TInteractiveCommunity:= pGraph.Communities[I];
      B.Append(if I = 0 then '' else ',').Append(LF).Append('{"id":').Append(C.Id).Append(',"caption":').Append(JsonText(C.Caption))
        .Append(',"size":').Append(C.Size).Append(',"color":').Append(JsonText(InteractiveCommunityColour(C.Id))).Append('}');
    end;
    B.Append('],"nodes":[');
    for var I:= 0 to High(pGraph.Nodes) do
    begin
      var N: TInteractiveNode:= pGraph.Nodes[I];
      B.Append(if I = 0 then '' else ',').Append(LF).Append('{"id":').Append(JsonText(N.Id)).Append(',"path":').Append(JsonText(N.Path));
      B.Append(',"community":').Append(N.Community).Append(',"members":').Append(N.Members)
        .Append(',"x":').Append(N.X).Append(',"y":').Append(N.Y).Append(',"r":').Append(N.Radius).Append('}');
    end;
    B.Append('],"edges":[');
    for var I:= 0 to High(pGraph.Edges) do
    begin
      var E: TInteractiveEdge:= pGraph.Edges[I];
      B.Append(if I = 0 then '' else ',').Append('[').Append(E.FromNode).Append(',').Append(E.ToNode).Append(',').Append(E.Calls).Append(']');
    end;
    B.Append(']}');
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ the cross-unit calls of a symbol as a JSON array of [node, "Unit.Symbol"] }
procedure AppendRefs(pBuilder: TStringBuilder; const pRefs: TArray<TInteractiveRef>);
begin
  pBuilder.Append('[');
  for var I:= 0 to High(pRefs) do
    pBuilder.Append(if I = 0 then '' else ',').Append('[').Append(pRefs[I].Node).Append(',').Append(JsonText(pRefs[I].Name)).Append(']');
  pBuilder.Append(']');
end;

function InteractiveDetailJson(const pUnit: string; const pSub: TInteractiveGraph): string;
begin
  var Sub: TInteractiveGraph:= pSub;
  var Laid: Boolean:= Length(Sub.Nodes) >= 2;
  if Laid then LayoutInteractiveGraph(Sub);
  var CallEdges: Integer:= 0;
  for var E: TInteractiveEdge in Sub.Edges do
    if E.Calls > 0 then Inc(CallEdges);
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.Append('{"unit":').Append(JsonText(pUnit)).Append(',"layout":').Append(if Laid then 'true' else 'false')
      .Append(',"symbols":').Append(Length(Sub.Nodes)).Append(',"callEdges":').Append(CallEdges).Append(',"classes":[');
    for var I:= 0 to High(Sub.Communities) do
      B.Append(if I = 0 then '' else ',').Append('{"id":').Append(Sub.Communities[I].Id).Append(',"caption":')
        .Append(JsonText(Sub.Communities[I].Caption)).Append(',"color":').Append(JsonText(InteractiveCommunityColour(Sub.Communities[I].Id))).Append('}');
    B.Append('],"nodes":[');
    for var I:= 0 to High(Sub.Nodes) do
    begin
      var N: TInteractiveNode:= Sub.Nodes[I];
      B.Append(if I = 0 then '' else ',').Append(LF).Append('{"id":').Append(JsonText(N.Id)).Append(',"kind":').Append(JsonText(N.Kind))
        .Append(',"line":').Append(N.Line).Append(',"community":').Append(N.Community);
      if Laid then B.Append(',"x":').Append(N.X).Append(',"y":').Append(N.Y).Append(',"r":').Append(N.Radius);
      if N.CallsOut <> nil then
      begin
        B.Append(',"to":');
        AppendRefs(B, N.CallsOut);
      end;
      if N.CallsIn <> nil then
      begin
        B.Append(',"from":');
        AppendRefs(B, N.CallsIn);
      end;
      B.Append('}');
    end;
    B.Append('],"edges":[');
    for var I:= 0 to High(Sub.Edges) do
      B.Append(if I = 0 then '' else ',').Append('[').Append(Sub.Edges[I].FromNode).Append(',').Append(Sub.Edges[I].ToNode)
        .Append(',').Append(Sub.Edges[I].Calls).Append(']');
    B.Append(']}');
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

function InteractiveGraphHtml(const pGraph: TInteractiveGraph): string;
begin
  var Stats: string:= Format('%d units, %d links, %d communities', [pGraph.UnitCount, pGraph.LinkCount, Length(pGraph.Communities)]);
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.Append('<!DOCTYPE html>').Append(LF).Append('<html lang="en"><head><meta charset="utf-8">').Append(LF);
    B.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; script-src ''unsafe-inline''; ' +
      'style-src ''unsafe-inline''; form-action ''none''; base-uri ''none''">').Append(LF);
    B.Append('<title>drag-lint graph: ').Append(HtmlText(pGraph.Project)).Append('</title>').Append(LF);
    B.Append('<style>').Append(LF).Append(PAGE_STYLE).Append('</style></head><body>').Append(LF);
    B.Append('<div id="top"><h1>drag-lint graph: ').Append(HtmlText(pGraph.Project)).Append('</h1><span id="stats">')
      .Append(HtmlText(Stats)).Append('</span><input id="search" placeholder="Search units ( / )" autocomplete="off">')
      .Append('<button id="fit">Fit</button></div>').Append(LF);
    B.Append('<div id="main"><div id="side">');
    if pGraph.Notice <> '' then B.Append('<p id="notice">').Append(HtmlText(pGraph.Notice)).Append('</p>');
    if pGraph.DetailNotice <> '' then B.Append('<p id="detail-notice">').Append(HtmlText(pGraph.DetailNotice)).Append('</p>');
    B.Append('<ul id="hits"></ul><div id="panel"></div><h3>Communities</h3><div id="legend"></div></div>').Append(LF);
    B.Append('<div id="stage"><canvas id="cv"></canvas></div></div>').Append(LF);
    B.Append('<script type="application/json" id="dl-graph">').Append(PageData(pGraph)).Append('</script>').Append(LF);
    for var I:= 0 to High(pGraph.Details) do
      if pGraph.Details[I] <> '' then
        B.Append('<script type="application/json" class="dl-unit" data-unit="').Append(HtmlText(pGraph.Nodes[I].Id))
          .Append('" data-symbols="').Append(pGraph.DetailSymbols[I]).Append('" id="dl-u-').Append(I).Append('">')
          .Append(pGraph.Details[I]).Append('</script>').Append(LF);
    B.Append('<script>').Append(LF).Append(PAGE_SCRIPT).Append('</script>').Append(LF).Append('</body></html>').Append(LF);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

end.
