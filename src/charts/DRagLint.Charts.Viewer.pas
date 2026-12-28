unit DRagLint.Charts.Viewer;

(* G-77 S1: the one versioned source of the chart viewer (spec
  docs\superpowers\specs\2026-11-28-g77-g78-shared-chart-viewer-design.md, "S1 decisions").

  VIEWER_CSS and VIEWER_JS are inlined into every ask bundle's index.html, so a bundle stays one
  offline folder; the same strings serve the IDE panel (a WebView2 host, S2) and the site (S3).
  The page speaks host bridge v1 (spec 3.2) when window.chrome.webview exists and keeps the
  draglint:// link (DOC-R1) when it does not.

  The node list: every draglint:// link of a chart's SVG, in document order, with the symbol the
  index places at that file and line and the chart question a recentre on it asks. meta.json
  carries it as "nodes" and index.html as <script id="dl-nodes">, so a recentre never parses an
  SVG title (a Graphviz id, not a qualified name). *)

interface


const
  /// <summary>The viewer contract version: meta.json "viewer" and the bridge's message "v".</summary>
  VIEWER_VERSION = 1;
  /// <summary>Line end of the inlined viewer source.</summary>
  VIEWER_LF = #10;
  /// <summary>The viewer stylesheet: the page fills its host and follows every resize (spec 3.4.1).</summary>
  VIEWER_CSS =    '  :root{--bg:#F6F7F9;--panel:#fff;--ink:#131820;--muted:#5B6674;--line:#DDE2E8;' + VIEWER_LF +
    '        --accent:#0F766E;--accent-soft:#E2F1EF;--warn:#9A5408;--warn-soft:#FBF0E0;' + VIEWER_LF +
    '        --unres:#D97706;--unres-soft:#FEF3C7;' + VIEWER_LF +
    '        --mono:''Cascadia Mono'',Consolas,monospace;' + VIEWER_LF +
    '        --sans:''Segoe UI'',system-ui,sans-serif;}' + VIEWER_LF +
    '  @media (prefers-color-scheme:dark){:root{--bg:#0E1319;--panel:#151C24;--ink:#E6EBF1;' + VIEWER_LF +
    '        --muted:#96A2B1;--line:#293441;--accent:#4FD1C0;--accent-soft:#12312D;' + VIEWER_LF +
    '        --warn:#E0A458;--warn-soft:#33260F;--unres:#F59E0B;--unres-soft:#3A2A08;}}' + VIEWER_LF +
    '  *{box-sizing:border-box}' + VIEWER_LF +
    '  html,body{height:100%;}' + VIEWER_LF +
    '  body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.6 var(--sans);' + VIEWER_LF +
    '       display:flex;flex-direction:column;overflow:hidden;}' + VIEWER_LF +
    '  header{flex:none;padding:10px 18px;border-bottom:1px solid var(--line);}' + VIEWER_LF +
    '  h1{margin:0 0 4px;font-size:19px;font-weight:650;}' + VIEWER_LF +
    '  h1 code{font-family:var(--mono);font-size:.85em;}' + VIEWER_LF +
    '  .meta{font-family:var(--mono);font-size:12.5px;color:var(--muted);' + VIEWER_LF +
    '        display:flex;flex-wrap:wrap;gap:6px 22px;}' + VIEWER_LF +
    '  .meta b{color:var(--ink);font-weight:600;}' + VIEWER_LF +
    '  .tabs{flex:none;display:flex;flex-wrap:wrap;gap:2px;padding:4px 8px 0;border-bottom:1px solid var(--line);font:12.5px var(--mono);}' + VIEWER_LF +
    '  .tab{display:inline-flex;align-items:center;gap:8px;padding:3px 10px;border:1px solid var(--line);border-bottom:0;border-radius:6px 6px 0 0;cursor:pointer;color:var(--muted);background:var(--bg);max-width:260px;}' + VIEWER_LF +
    '  .tab.on{color:var(--ink);background:var(--panel);border-color:var(--accent);}' + VIEWER_LF +
    '  .tabt{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}' + VIEWER_LF +
    '  .tabx{color:var(--muted);}' + VIEWER_LF +
    '  .tabx:hover{color:var(--warn);}' + VIEWER_LF +
    '  main{flex:1 1 auto;min-height:0;overflow:auto;padding:10px 18px;display:flex;flex-direction:column;}' + VIEWER_LF +
    '  .stage{flex:1 0 auto;display:flex;flex-direction:column;background:var(--panel);border:1px solid var(--line);border-radius:10px;' + VIEWER_LF +
    '         padding:10px;overflow:auto;}' + VIEWER_LF +
    '  .stage svg{max-width:100%;height:auto;}' + VIEWER_LF +
    '  .stage a{cursor:pointer;}' + VIEWER_LF +
    '  .edge text:not([fill]){fill:var(--ink)}' + VIEWER_LF +
    '  .stage a:hover text{text-decoration:underline;}' + VIEWER_LF +
    '  .stage pre a{color:var(--accent);text-decoration:none;}' + VIEWER_LF +
    '  .stage pre a:hover{text-decoration:underline;}' + VIEWER_LF +
    '  .notes{flex:none;margin:8px 0 0;font-size:14px;}' + VIEWER_LF +
    '  .notes summary{cursor:pointer;color:var(--muted);font:12.5px var(--mono);}' + VIEWER_LF +
    '  .note{margin:8px 0 0;border-left:4px solid var(--warn);background:var(--warn-soft);' + VIEWER_LF +
    '        padding:14px 18px;border-radius:0 8px 8px 0;font-size:14px;}' + VIEWER_LF +
    '  .note b{color:var(--warn);}' + VIEWER_LF +
    '  .zbar{flex:none;display:flex;flex-wrap:wrap;align-items:center;gap:6px 10px;margin:0 0 8px;font:12.5px var(--mono);color:var(--muted);}' + VIEWER_LF +
    '  .zbar button{font:inherit;color:var(--ink);background:var(--panel);border:1px solid var(--line);border-radius:6px;padding:3px 10px;cursor:pointer;}' + VIEWER_LF +
    '  .zbar button:hover{border-color:var(--accent);color:var(--accent);}' + VIEWER_LF +
    '  .zbar .zhint{margin-left:auto;}' + VIEWER_LF +
    '  .zbar button.on{border-color:var(--accent);color:var(--accent);background:var(--accent-soft);}' + VIEWER_LF +
    '  .zview{flex:1 1 0;min-height:240px;position:relative;overflow:auto;scrollbar-gutter:stable;border:1px solid var(--line);border-radius:6px;cursor:grab;background:var(--panel);touch-action:none;}' + VIEWER_LF +
    '  .stage.text .zview{flex:none;height:62vh;}' + VIEWER_LF +
    '  .zview.drag{cursor:grabbing;}' + VIEWER_LF +
    '  .zview svg{position:absolute;left:0;top:0;max-width:none;transform-origin:0 0;}' + VIEWER_LF +
    '  .zlegend{flex:none;display:none;margin:0 0 8px;font:12.5px/1.5 var(--mono);color:var(--muted);}' + VIEWER_LF +
    '  .zlegend.on{display:block;}' + VIEWER_LF +
    '  .zsw{display:inline-block;width:14px;height:10px;border:2px dashed var(--unres);background:var(--unres-soft);vertical-align:middle;margin-right:6px;}' + VIEWER_LF +
    '  .zlegend a{color:var(--unres);cursor:pointer;text-decoration:underline;margin-right:14px;}' + VIEWER_LF +
    '  .unres [stroke]:not([stroke="none"]){stroke:var(--unres)!important;stroke-width:3!important;stroke-dasharray:8,4!important;}' + VIEWER_LF +
    '  .unres polygon:first-of-type,.unres polygon[fill="#fff1f1"]{fill:var(--unres-soft)!important;}' + VIEWER_LF +
    '  .unres-edge path{stroke:var(--unres)!important;stroke-width:2.5!important;stroke-dasharray:8,4!important;}' + VIEWER_LF +
    '  .unres-edge polygon{stroke:var(--unres)!important;fill:var(--unres)!important;}' + VIEWER_LF +
    '  .unres.hit polygon{stroke-width:6!important;}' + VIEWER_LF +
    '  .unres-line{background:var(--unres-soft);border-left:3px solid var(--unres);margin-left:-8px;padding-left:5px;display:inline-block;}' + VIEWER_LF +
    '  .unres-line.hit{outline:2px solid var(--unres);}' + VIEWER_LF +
    '  .unres-jump{color:var(--unres);font-weight:600;cursor:pointer;text-decoration:underline;}' + VIEWER_LF +
    '  #toast{position:fixed;left:50%;bottom:26px;transform:translateX(-50%);' + VIEWER_LF +
    '         background:var(--ink);color:var(--bg);font-family:var(--mono);font-size:13px;' + VIEWER_LF +
    '         padding:11px 16px;border-radius:8px;max-width:min(92vw,720px);' + VIEWER_LF +
    '         box-shadow:0 6px 24px rgba(0,0,0,.25);opacity:0;pointer-events:none;' + VIEWER_LF +
    '         transition:opacity .18s;}' + VIEWER_LF +
    '  #toast.on{opacity:1;}' + VIEWER_LF +
    '  footer{padding:10px 0 4px;color:var(--muted);font-family:var(--mono);font-size:12px;}' + VIEWER_LF +
    '  code.k{background:var(--accent-soft);color:var(--accent);padding:1px 6px;border-radius:4px;}' + VIEWER_LF +
    '  [hidden]{display:none!important;}' + VIEWER_LF;
  /// <summary>The viewer script: pan / zoom / fit-to-window, back / forward, recentre, tab strip, bridge v1.</summary>
  VIEWER_JS =    '(function () {' + VIEWER_LF +
    '  // drag-lint chart viewer v1 (G-77 S1): pan / zoom / fit, back / forward, recentre, tab strip, host bridge v1.' + VIEWER_LF +
    '  var VIEWER = 1;' + VIEWER_LF +
    '  var host = window.chrome && window.chrome.webview;' + VIEWER_LF +
    '  function post(m) { if (!host) return; m.v = VIEWER; host.postMessage(m); }' + VIEWER_LF +
    '  var t = document.getElementById(''toast''), timer = null;' + VIEWER_LF +
    '  function toast(msg) {' + VIEWER_LF +
    '    t.textContent = msg; t.classList.add(''on'');' + VIEWER_LF +
    '    clearTimeout(timer); timer = setTimeout(function () { t.classList.remove(''on''); }, 5200);' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  function hrefOf(a) { return a.getAttribute(''href'') || a.getAttribute(''xlink:href'') || ''''; }' + VIEWER_LF +
    '  function anchorOf(a) {' + VIEWER_LF +
    '    var m = /file=([^&]*)&(?:amp;)?line=(\d+)/.exec(hrefOf(a)); if (!m) return null;' + VIEWER_LF +
    '    var f = m[1]; try { f = decodeURIComponent(f); } catch (e) { }' + VIEWER_LF +
    '    return { file: f, line: parseInt(m[2], 10) };' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  var stage = document.querySelector(''.stage'');' + VIEWER_LF +
    '  // DOC-R1: without a host the click is NEVER cancelled. The browser hands the draglint:// URI to the registered' + VIEWER_LF +
    '  // protocol handler (drag-lint protocol register -> drag-lint-open.exe -> the IDE plugin''s pipe' + VIEWER_LF +
    '  // \\.\pipe\drag-lint-open-source); the toast only says what was asked, and what to do if nothing opens.' + VIEWER_LF +
    '  // With a WebView2 host the click becomes one {kind:''open''} message instead (spec 3.2).' + VIEWER_LF +
    '  stage.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '    var a = ev.target.closest(''a''); if (!a) return;' + VIEWER_LF +
    '    var href = hrefOf(a);' + VIEWER_LF +
    '    if (href.indexOf(''draglint://'') !== 0) return;' + VIEWER_LF +
    '    var o = anchorOf(a);' + VIEWER_LF +
    '    if (host && o) { ev.preventDefault(); post({ kind: ''open'', file: o.file, line: o.line }); return; }' + VIEWER_LF +
    '    toast(''opening '' + (o ? o.file + '':'' + o.line : href) + '' in the IDE -- if nothing opens, register the handler once: drag-lint protocol register'');' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  // tab strip: the host owns the tab list and sends it; the page draws it and asks for a switch or a close' + VIEWER_LF +
    '  var tabs = document.getElementById(''dl-tabs'');' + VIEWER_LF +
    '  function renderTabs(m) {' + VIEWER_LF +
    '    var list = m.tabs || [];' + VIEWER_LF +
    '    tabs.textContent = '''';' + VIEWER_LF +
    '    for (var i = 0; i < list.length; i++) {' + VIEWER_LF +
    '      var b = document.createElement(''span''); b.className = ''tab'' + (list[i].id === m.active ? '' on'' : '''');' + VIEWER_LF +
    '      b.setAttribute(''data-tab'', list[i].id); b.title = list[i].title || '''';' + VIEWER_LF +
    '      var c = document.createElement(''span''); c.className = ''tabt''; c.textContent = list[i].title || list[i].id;' + VIEWER_LF +
    '      var x = document.createElement(''span''); x.className = ''tabx''; x.setAttribute(''data-close'', list[i].id); x.textContent = ''x'';' + VIEWER_LF +
    '      b.appendChild(c); b.appendChild(x); tabs.appendChild(b);' + VIEWER_LF +
    '    }' + VIEWER_LF +
    '    tabs.hidden = list.length === 0;' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  tabs.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '    var x = ev.target.closest(''[data-close]'');' + VIEWER_LF +
    '    if (x) { post({ kind: ''close'', id: x.getAttribute(''data-close'') }); return; }' + VIEWER_LF +
    '    var b = ev.target.closest(''[data-tab]'');' + VIEWER_LF +
    '    if (b && !b.classList.contains(''on'')) post({ kind: ''tab'', id: b.getAttribute(''data-tab'') });' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  if (host) host.addEventListener(''message'', function (ev) {' + VIEWER_LF +
    '    var m = ev.data;' + VIEWER_LF +
    '    if (m && m.v === VIEWER && m.kind === ''tabs'') renderTabs(m);' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  var nodes = [];' + VIEWER_LF +
    '  try { var nj = document.getElementById(''dl-nodes''); if (nj) nodes = JSON.parse(nj.textContent) || []; } catch (e) { nodes = []; }' + VIEWER_LF +
    '  var svg = stage.querySelector(''svg'');' + VIEWER_LF +
    '  window.dlViewer = { version: VIEWER, nodes: nodes };' + VIEWER_LF +
    '  if (!svg) { if (host) post({ kind: ''ready'', bundle: document.title }); return; }' + VIEWER_LF +
    '  if (stage.querySelector(''pre'')) stage.classList.add(''text'');' + VIEWER_LF +
    '  var vb = (svg.getAttribute(''viewBox'') || '''').split(/[ ,]+/).map(parseFloat);' + VIEWER_LF +
    '  var bw = vb.length === 4 && vb[2] > 0 ? vb[2] : (parseFloat(svg.getAttribute(''width'')) || 1000);' + VIEWER_LF +
    '  var bh = vb.length === 4 && vb[3] > 0 ? vb[3] : (parseFloat(svg.getAttribute(''height'')) || 600);' + VIEWER_LF +
    '  var bar = document.createElement(''div''); bar.className = ''zbar'';' + VIEWER_LF +
    '  bar.innerHTML = ''<button type="button" data-nav="back" title="back">&larr;</button><button type="button" data-nav="forward" title="forward">&rarr;</button>'' +' + VIEWER_LF +
    '    ''<button type="button" data-zoom="recentre" title="ask the same kind of chart about the row under the mouse">Recentre</button>'' +' + VIEWER_LF +
    '    ''<button type="button" data-zoom="fit" title="fit the width, labels never below 9 pt; scroll down for the rest">Fit width</button>'' +' + VIEWER_LF +
    '    ''<button type="button" data-zoom="whole" title="the whole chart in the view (overview)">Fit whole</button><button type="button" data-zoom="100">100%</button>'' +' + VIEWER_LF +
    '    ''<button type="button" data-zoom="in">+</button><button type="button" data-zoom="out">-</button>'' +' + VIEWER_LF +
    '    ''<span id="zpct"></span><span class="zhint">wheel = scroll, Ctrl+wheel = zoom at cursor, drag = pan, 0 = fit</span>'';' + VIEWER_LF +
    '  var legend = document.createElement(''div''); legend.className = ''zlegend''; legend.id = ''zlegend'';' + VIEWER_LF +
    '  legend.innerHTML = ''<span class="zsw"></span>unresolved: the trace stops here -- <span id="zwhy"></span>'';' + VIEWER_LF +
    '  var view = document.createElement(''div''); view.className = ''zview'';' + VIEWER_LF +
    '  svg.parentNode.insertBefore(bar, svg); svg.parentNode.insertBefore(legend, svg); svg.parentNode.insertBefore(view, svg);' + VIEWER_LF +
    '  view.appendChild(svg);' + VIEWER_LF +
    '  svg.removeAttribute(''width''); svg.removeAttribute(''height'');' + VIEWER_LF +
    '  svg.setAttribute(''preserveAspectRatio'', ''xMidYMid meet'');' + VIEWER_LF +
    '  // G-77 S2 (owner Q158-G77-2): the view SCROLLS. The chart is drawn at k (svg sized bw*k x bh*k, centred while' + VIEWER_LF +
    '  // smaller than the view); Fit width (default) fills the width but never shrinks the chart''s main label below' + VIEWER_LF +
    '  // FLOOR_PX (9 pt), so a tall chart grows downward and a chart wider than the view at the floor scrolls sideways.' + VIEWER_LF +
    '  // Fit whole is the overview (the whole chart, no floor). Never above 100% at fit.' + VIEWER_LF +
    '  var FLOOR_PX = 12, fcount = {}, fbest = 0, fontPx = 0, ftexts = svg.querySelectorAll(''text[font-size]'');' + VIEWER_LF +
    '  for (var fi = 0; fi < ftexts.length; fi++) {' + VIEWER_LF +
    '    var fsz = parseFloat(ftexts[fi].getAttribute(''font-size'')); if (!(fsz > 0)) continue;' + VIEWER_LF +
    '    var fkey = fsz.toFixed(2); fcount[fkey] = (fcount[fkey] || 0) + 1;' + VIEWER_LF +
    '    if (fcount[fkey] > fbest) { fbest = fcount[fkey]; fontPx = fsz; }' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  // Graphviz draws the graph group scaled (the -Gdpi of the png run: scale(1.53)); a label''s size at k=1 is font-size x that' + VIEWER_LF +
    '  var g0 = svg.querySelector(''g.graph''), gm = g0 ? /scale\(\s*([\d.]+)/.exec(g0.getAttribute(''transform'') || '''') : null;' + VIEWER_LF +
    '  if (gm && parseFloat(gm[1]) > 0) fontPx *= parseFloat(gm[1]);' + VIEWER_LF +
    '  var kFloor = fontPx > 0 ? Math.min(1, FLOOR_PX / fontPx) : 0;' + VIEWER_LF +
    '  var k = 1, ox = 0, oy = 0, moved = false, atFit = true, mode = ''width'', lw = 0, lh = 0, KMIN = 0.02, KMAX = 8;' + VIEWER_LF +
    '  function place() {' + VIEWER_LF +
    '    var w = view.clientWidth, h = view.clientHeight, sw = bw * k, sh = bh * k;' + VIEWER_LF +
    '    ox = Math.max(0, (w - sw) / 2); oy = Math.max(0, (h - sh) / 2); lw = w; lh = h;' + VIEWER_LF +
    '    svg.style.left = ox + ''px''; svg.style.top = oy + ''px''; svg.style.width = sw + ''px''; svg.style.height = sh + ''px'';' + VIEWER_LF +
    '    document.getElementById(''zpct'').textContent = Math.round(k * 100) + ''%'';' + VIEWER_LF +
    '    var bs = bar.querySelectorAll(''[data-zoom=fit],[data-zoom=whole]'');' + VIEWER_LF +
    '    for (var bi = 0; bi < bs.length; bi++) bs[bi].classList.toggle(''on'', atFit && bs[bi].getAttribute(''data-zoom'') === (mode === ''whole'' ? ''whole'' : ''fit''));' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  // keep the chart point (u, q) at view position (cx, cy) after k changed' + VIEWER_LF +
    '  function keep(u, q, cx, cy) { place(); view.scrollLeft = u * k + ox - cx; view.scrollTop = q * k + oy - cy; }' + VIEWER_LF +
    '  function zoomAt(f, cx, cy) {' + VIEWER_LF +
    '    var u = (view.scrollLeft + cx - ox) / k, q = (view.scrollTop + cy - oy) / k;' + VIEWER_LF +
    '    k = Math.min(KMAX, Math.max(KMIN, k * f)); atFit = false; keep(u, q, cx, cy);' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  function fitK(w, h) { return mode === ''whole'' ? Math.min(1, w / bw, h / bh) : Math.min(1, Math.max(kFloor, w / bw)); }' + VIEWER_LF +
    '  // fit in a mode (''width'' or ''whole''): from the top-left of the chart' + VIEWER_LF +
    '  function fitTo(m) {' + VIEWER_LF +
    '    var w = view.clientWidth, h = view.clientHeight;' + VIEWER_LF +
    '    if (m) mode = m;' + VIEWER_LF +
    '    if (!w || !h) return;' + VIEWER_LF +
    '    k = fitK(w, h); atFit = true; place(); view.scrollLeft = 0; view.scrollTop = 0;' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  function fitWidth() { fitTo(''width''); }' + VIEWER_LF +
    '  function fitWindow() { fitTo(''whole''); }' + VIEWER_LF +
    '  // a resize re-fits a chart that is at fit (same mode); the chart point at the view centre stays there' + VIEWER_LF +
    '  function resized() {' + VIEWER_LF +
    '    var w = view.clientWidth, h = view.clientHeight;' + VIEWER_LF +
    '    if (w === lw && h === lh) return;' + VIEWER_LF +
    '    var u = (view.scrollLeft + lw / 2 - ox) / k, q = (view.scrollTop + lh / 2 - oy) / k;' + VIEWER_LF +
    '    if (atFit && w && h) k = fitK(w, h);' + VIEWER_LF +
    '    keep(u, q, w / 2, h / 2);' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  function centreOn(el) {' + VIEWER_LF +
    '    var r = el.getBoundingClientRect(), v = view.getBoundingClientRect();' + VIEWER_LF +
    '    view.scrollLeft += (r.left + r.width / 2) - (v.left + v.width / 2); view.scrollTop += (r.top + r.height / 2) - (v.top + v.height / 2);' + VIEWER_LF +
    '    atFit = false; place();' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  // recentre (spec 3.1): the row under the mouse names its node in meta.json nodes[] (the n-th draglint link)' + VIEWER_LF +
    '  var links = [], all = svg.querySelectorAll(''a'');' + VIEWER_LF +
    '  for (var li = 0; li < all.length; li++) if (hrefOf(all[li]).indexOf(''draglint://'') === 0) links.push(all[li]);' + VIEWER_LF +
    '  var current = -1;' + VIEWER_LF +
    '  stage.addEventListener(''mouseover'', function (ev) {' + VIEWER_LF +
    '    var a = ev.target.closest(''a''); if (!a) return;' + VIEWER_LF +
    '    var i = links.indexOf(a); if (i >= 0) current = i;' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  function recentre() {' + VIEWER_LF +
    '    var n = current >= 0 ? nodes[current] : null;' + VIEWER_LF +
    '    if (!n || !n.recentre) { toast(''point at a row first, then Recentre -- this row has no recentre target''); return; }' + VIEWER_LF +
    '    if (host) post({ kind: ''recentre'', question: n.recentre.question, target: n.recentre.target });' + VIEWER_LF +
    '    else toast(''recentre: drag-lint ask '' + n.recentre.question + '' --target '' + n.recentre.target);' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  bar.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '    var b = ev.target.closest(''button''); if (!b) return;' + VIEWER_LF +
    '    var z = b.getAttribute(''data-zoom''), n = b.getAttribute(''data-nav''), cx = view.clientWidth / 2, cy = view.clientHeight / 2;' + VIEWER_LF +
    '    if (n === ''back'') history.back();' + VIEWER_LF +
    '    else if (n === ''forward'') history.forward();' + VIEWER_LF +
    '    else if (z === ''recentre'') recentre();' + VIEWER_LF +
    '    else if (z === ''fit'') fitWidth();' + VIEWER_LF +
    '    else if (z === ''whole'') fitWindow();' + VIEWER_LF +
    '    else if (z === ''100'') zoomAt(1 / k, cx, cy);' + VIEWER_LF +
    '    else if (z === ''in'') zoomAt(1.25, cx, cy);' + VIEWER_LF +
    '    else if (z === ''out'') zoomAt(0.8, cx, cy);' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  // the wheel scrolls (down / up; Shift = sideways); Ctrl+wheel (and a touchpad pinch) zooms at the cursor' + VIEWER_LF +
    '  view.addEventListener(''wheel'', function (ev) {' + VIEWER_LF +
    '    ev.preventDefault();' + VIEWER_LF +
    '    var v = view.getBoundingClientRect();' + VIEWER_LF +
    '    if (ev.ctrlKey) { zoomAt(ev.deltaY < 0 ? 1.15 : 1 / 1.15, ev.clientX - v.left, ev.clientY - v.top); return; }' + VIEWER_LF +
    '    var d = ev.deltaMode === 1 ? 16 : (ev.deltaMode === 2 ? view.clientHeight : 1);' + VIEWER_LF +
    '    if (ev.shiftKey && !ev.deltaX) view.scrollLeft += ev.deltaY * d;' + VIEWER_LF +
    '    else { view.scrollTop += ev.deltaY * d; view.scrollLeft += ev.deltaX * d; }' + VIEWER_LF +
    '  }, { passive: false });' + VIEWER_LF +
    '  var sx = 0, sy = 0, sl0 = 0, st0 = 0, down = false;' + VIEWER_LF +
    '  view.addEventListener(''mousedown'', function (ev) {' + VIEWER_LF +
    '    if (ev.button !== 0) return;' + VIEWER_LF +
    '    down = true; moved = false; sx = ev.clientX; sy = ev.clientY; sl0 = view.scrollLeft; st0 = view.scrollTop;' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  window.addEventListener(''mousemove'', function (ev) {' + VIEWER_LF +
    '    if (!down) return;' + VIEWER_LF +
    '    var dx = ev.clientX - sx, dy = ev.clientY - sy;' + VIEWER_LF +
    '    if (!moved && Math.abs(dx) + Math.abs(dy) < 5) return;' + VIEWER_LF +
    '    moved = true; view.classList.add(''drag''); view.scrollLeft = sl0 - dx; view.scrollTop = st0 - dy;' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  window.addEventListener(''mouseup'', function () { down = false; view.classList.remove(''drag''); });' + VIEWER_LF +
    '  // a drag must not fire the link under the cursor: swallow the click that ends a drag (capture, before the toast handler)' + VIEWER_LF +
    '  stage.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '    if (moved) { ev.stopPropagation(); ev.preventDefault(); moved = false; }' + VIEWER_LF +
    '  }, true);' + VIEWER_LF +
    '  document.addEventListener(''keydown'', function (ev) {' + VIEWER_LF +
    '    if (ev.key === ''0'' && !ev.ctrlKey && !ev.metaKey && !ev.altKey) fitTo();' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  if (window.ResizeObserver) new ResizeObserver(resized).observe(view);' + VIEWER_LF +
    '  else window.addEventListener(''resize'', resized);' + VIEWER_LF +
    '  fitWidth();' + VIEWER_LF +
    '  window.dlViewer.zoomAt = zoomAt; window.dlViewer.fit = fitTo;' + VIEWER_LF +
    '  window.dlViewer.state = function () { return { k: k, tx: ox, ty: oy, bw: bw, bh: bh, w: view.clientWidth, h: view.clientHeight, atFit: atFit, links: links.length,' + VIEWER_LF +
    '    mode: mode, kFloor: kFloor, fontPx: fontPx, sl: view.scrollLeft, st: view.scrollTop, sw: view.scrollWidth, sh: view.scrollHeight, cw: view.clientWidth, ch: view.clientHeight }; };' + VIEWER_LF +
    '  // unresolved: a step that STOPS, or a "dangling:" note -- node, edge into it, text line, legend, END TRACE jump' + VIEWER_LF +
    '  var RE_STOP = /^\[(\d+)\]\s+(?:(?:USER|CLIENT|SERVER|DATABASE)\s+)?STOPS\s+(.*)$/;' + VIEWER_LF +
    '  var hits = [], ids = {};' + VIEWER_LF +
    '  function why(s) { s = s.replace(/\s+@\S+:\d+.*$/, '''').replace(/\s+--\s.*$/, ''''); return s.length > 110 ? s.slice(0, 107) + ''...'' : s; }' + VIEWER_LF +
    '  var gnodes = svg.querySelectorAll(''g.node'');' + VIEWER_LF +
    '  for (var i = 0; i < gnodes.length; i++) {' + VIEWER_LF +
    '    var as = gnodes[i].querySelectorAll(''a''), found = null;' + VIEWER_LF +
    '    for (var j = 0; j < as.length && !found; j++) {' + VIEWER_LF +
    '      var tt = as[j].getAttribute(''xlink:title'') || as[j].getAttribute(''title'') || '''';' + VIEWER_LF +
    '      var m = RE_STOP.exec(tt);' + VIEWER_LF +
    '      if (m) found = { n: m[1], why: why(m[2]) };' + VIEWER_LF +
    '      else if (/dangling:/i.test(tt)) found = { n: ''dangling'', why: why(tt.replace(/^.*?dangling:\s*/i, '''')) };' + VIEWER_LF +
    '    }' + VIEWER_LF +
    '    if (!found) continue;' + VIEWER_LF +
    '    gnodes[i].classList.add(''unres''); found.el = gnodes[i]; hits.push(found);' + VIEWER_LF +
    '    var ti = gnodes[i].querySelector(''title''); if (ti) ids[ti.textContent] = 1;' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  var edges = svg.querySelectorAll(''g.edge'');' + VIEWER_LF +
    '  for (var e = 0; e < edges.length; e++) {' + VIEWER_LF +
    '    var et = edges[e].querySelector(''title''), p = et ? et.textContent.split(''->'') : [];' + VIEWER_LF +
    '    if (p.length === 2 && ids[p[1]]) edges[e].classList.add(''unres-edge'');' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  var pre = stage.querySelector(''pre'');' + VIEWER_LF +
    '  if (pre) {' + VIEWER_LF +
    '    var lines = pre.innerHTML.split(''\n'');' + VIEWER_LF +
    '    for (var l = 0; l < lines.length; l++) {' + VIEWER_LF +
    '      var mm = /^\[(\d+)\]\s+(?:(?:USER|CLIENT|SERVER|DATABASE)\s+)?STOPS\s/.exec(lines[l]);' + VIEWER_LF +
    '      if (mm || /dangling:/i.test(lines[l])) {' + VIEWER_LF +
    '        var no = mm ? mm[1] : ''dangling'';' + VIEWER_LF +
    '        lines[l] = ''<span class="unres-line" data-n="'' + no + ''">'' + lines[l] + ''</span>'';' + VIEWER_LF +
    '      } else if (/^END TRACE /.test(lines[l])) {' + VIEWER_LF +
    '        lines[l] = lines[l].replace(/(\d+) unresolved/, function (whole, c) {' + VIEWER_LF +
    '          return c === ''0'' ? whole : ''<a class="unres-jump">'' + whole + ''</a>'';' + VIEWER_LF +
    '        });' + VIEWER_LF +
    '      }' + VIEWER_LF +
    '    }' + VIEWER_LF +
    '    pre.innerHTML = lines.join(''\n'');' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  var shown = 0;' + VIEWER_LF +
    '  function flash(el) { el.classList.add(''hit''); setTimeout(function () { el.classList.remove(''hit''); }, 2400); }' + VIEWER_LF +
    '  function jump(idx) {' + VIEWER_LF +
    '    var h = hits[idx % hits.length]; centreOn(h.el); flash(h.el);' + VIEWER_LF +
    '    var ln = pre && pre.querySelector(''.unres-line[data-n="'' + h.n + ''"]''); if (ln) flash(ln);' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  function jumpNext() { if (hits.length) { jump(shown); shown++; } }' + VIEWER_LF +
    '  if (hits.length) {' + VIEWER_LF +
    '    legend.classList.add(''on'');' + VIEWER_LF +
    '    var out = [];' + VIEWER_LF +
    '    for (var q = 0; q < hits.length; q++) out.push(''<a data-i="'' + q + ''">'' + (isNaN(hits[q].n) ? ''dangling: '' : ''['' + hits[q].n + ''] '') + hits[q].why.replace(/&/g, ''&amp;'').replace(/</g, ''&lt;'') + ''</a>'');' + VIEWER_LF +
    '    document.getElementById(''zwhy'').innerHTML = out.join('' '');' + VIEWER_LF +
    '    legend.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '      var a = ev.target.closest(''a[data-i]''); if (!a) return;' + VIEWER_LF +
    '      var idx = parseInt(a.getAttribute(''data-i''), 10); shown = idx + 1;' + VIEWER_LF +
    '      if (k < 0.6) zoomAt(0.6 / k, view.clientWidth / 2, view.clientHeight / 2);' + VIEWER_LF +
    '      jump(idx);' + VIEWER_LF +
    '    });' + VIEWER_LF +
    '  }' + VIEWER_LF +
    '  // END TRACE count, in the picture and in the text, jumps to the next unresolved step' + VIEWER_LF +
    '  stage.addEventListener(''click'', function (ev) {' + VIEWER_LF +
    '    var a = ev.target.closest(''a.unres-jump''), tx2 = ev.target.closest(''text'');' + VIEWER_LF +
    '    if (a || (tx2 && /^END TRACE/.test(tx2.textContent) && /unresolved/.test(tx2.textContent))) {' + VIEWER_LF +
    '      if (k < 0.6) zoomAt(0.6 / k, view.clientWidth / 2, view.clientHeight / 2);' + VIEWER_LF +
    '      jumpNext();' + VIEWER_LF +
    '    }' + VIEWER_LF +
    '  });' + VIEWER_LF +
    '  if (host) post({ kind: ''ready'', bundle: document.title });' + VIEWER_LF +
    '})();' + VIEWER_LF;
type
  /// <summary>One draglint:// link of a chart, as the viewer's recentre and the host see it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Facts.pas) ?, declaration (DRagLint.Charts.Viewer.pas) ?, DRagLint.Charts.Ask.WriteFacts (DRagLint.Charts.Ask.pas) ?, DRagLint.Charts.Facts.KindOf (DRagLint.Charts.Facts.pas) ?, DRagLint.Charts.Viewer.SvgLinkNodes (DRagLint.Charts.Viewer.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Charts.Ask, DRagLint.Charts.Facts, DRagLint.Charts.Viewer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TViewerNode = record
    /// <summary>The SVG id of the link's group (Graphviz a_...), else 'link' + its ordinal.</summary>
    Id: string;
    /// <summary>The qualified name the index places at File:Line; '' when none.</summary>
    QName: string;
    /// <summary>That symbol's index kind (method, field, unit, ...); '' when none.</summary>
    Kind: string;
    /// <summary>The link's file, decoded.</summary>
    FileName: string;
    /// <summary>The link's line.</summary>
    Line: Integer;
    /// <summary>The chart question a recentre on this node asks; '' = no recentre.</summary>
    Question: string;
  end;

/// <summary>The draglint:// links of an SVG, in document order, unresolved.</summary>
/// <param name="pSvg">The SVG text.</param>
/// <returns>One node per link (Id, FileName, Line set); QName, Kind and Question empty.</returns>
/// <remarks>
/// The count equals the page's draglint link count (the viewer pairs nodes[i] with the
/// i-th link).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: Default, System.SysUtils.IntToStr/1, System.SysUtils.StrToIntDef</para>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SvgLinkNodes(const pSvg: string): TArray<TViewerNode>;

/// <summary>The question a recentre on a symbol of kind pKind asks.</summary>
/// <param name="pKind">The node's index kind.</param>
/// <param name="pQuestion">The bundle's own question.</param>
/// <param name="pTargetKind">The index kind of the bundle's target; '' when the index has none.</param>
/// <returns>pQuestion when both kinds are of one family (routine, type, data, unit); else the
/// family's default (butterfly, class-diagram, who-writes, deps); '' for an unknown kind.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Viewer.ResolveViewerNodes (DRagLint.Charts.Viewer.pas)</para>
/// <para>Calls: DRagLint.Charts.Viewer.Family</para>
/// <para>Returns: Family(pKind); pQuestion</para>
/// <seealso cref="DRagLint.Charts.Viewer.Family"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RecentreQuestion(const pKind, pQuestion, pTargetKind: string): string;  // dl:ok unused-public-symbol@ca0d -- REVIEWED 2026-11-29 G77-S1: public for tests\charts\ChartsTests.Viewer (the test project is not in the CLI index)

/// <summary>Fills QName, Kind and Question of every node from an index.</summary>
/// <param name="pNodes">The nodes of SvgLinkNodes; changed in place.</param>
/// <param name="pDb">The index to read (read-only).</param>
/// <param name="pQuestion">The bundle's question.</param>
/// <param name="pTarget">The bundle's target qualified name.</param>
/// <exception cref="ESchemaUnreadable"><!-- drag-lint:auto exc -->via DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable: :</exception>
/// <remarks>
/// A link resolves to the symbol declared on its line, else the innermost routine whose
/// body holds it, else the innermost symbol whose declaration spans it. A node that resolves to
/// nothing keeps QName '' and has no recentre. Raises what the store raises for an unreadable
/// index; the caller decides.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: DRagLint.Charts.Viewer.KindList, DRagLint.Charts.Viewer.RecentreQuestion, DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Classes.TStrings.SetTextStr, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.Charts.Viewer.KindList"/>
/// <seealso cref="DRagLint.Charts.Viewer.RecentreQuestion"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection"/>
/// <seealso cref="System.Classes.TStrings.SetTextStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResolveViewerNodes(var pNodes: TArray<TViewerNode>; const pDb, pQuestion, pTarget: string);

/// <summary>The nodes as a JSON array, one node per line.</summary>
/// <param name="pNodes">The nodes.</param>
/// <param name="pIndent">Prefix of each node line.</param>
/// <param name="pLf">Line end between nodes.</param>
/// <returns>'[]' for no nodes; '&lt;' is written as \u003c so the text can sit in a script element.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: DRagLint.Charts.Question.PsJsonString, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Substring/2</para>
/// <para>Returns: '[]'; SB.ToString.Replace('&lt;', '\u003c')</para>
/// <seealso cref="DRagLint.Charts.Question.PsJsonString"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ViewerNodesJson(const pNodes: TArray<TViewerNode>; const pIndent, pLf: string): string;

implementation

uses
  System.SysUtils,
  System.RegularExpressions, System.NetEncoding, FireDAC.Stan.Param, FireDAC.Comp.Client, DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite, DRagLint.Charts.Question;

const
  RE_LINK = '(?:<g id="([^"]*)">\s*)?<a\b[^>]*?xlink:href="(draglint://[^"]*)"';
  RE_FILE_LINE = 'file=([^&]*)&(?:amp;)?line=(\d+)';
  G_ID = 1;
  G_HREF = 2;
  G_FILE = 1;
  G_LINE = 2;
  ROUTINE_KINDS: TArray<string> = ['function', 'procedure', 'method', 'constructor', 'destructor'];
  TYPE_KINDS: TArray<string> = ['class', 'interface', 'record', 'object', 'type', 'helper'];
  DATA_KINDS: TArray<string> = ['field', 'property', 'var', 'const', 'class_var'];
  UNIT_KINDS: TArray<string> = ['unit', 'program', 'library', 'package'];
  FAMILY_ROUTINE = 'butterfly';
  FAMILY_TYPE = 'class-diagram';
  FAMILY_DATA = 'who-writes';
  FAMILY_UNIT = 'deps';
  SQL_AT =
    'SELECT s.kind, s.qualified_name FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE f.path = :p COLLATE NOCASE AND s.kind IN (%s) AND (s.start_line = :l ' +
    'OR (s.impl_start_line <= :l AND s.impl_end_line >= :l) OR (s.start_line <= :l AND s.end_line >= :l)) ' +
    'ORDER BY CASE WHEN s.start_line = :l THEN 0 WHEN s.impl_start_line <= :l AND s.impl_end_line >= :l THEN 1 ELSE 2 END, ' +
    'CASE WHEN s.impl_start_line <= :l AND s.impl_end_line >= :l THEN s.impl_end_line - s.impl_start_line ' +
    'ELSE s.end_line - s.start_line END LIMIT 1';
  SQL_KIND = 'SELECT kind FROM symbols WHERE qualified_name = :q COLLATE NOCASE LIMIT 1';

function InKinds(const pKind: string; const pKinds: array of string): Boolean;
begin
  for var K in pKinds do
    if SameText(K, pKind) then
      Exit(True);
  Result:= False;
end;

function Family(const pKind: string): string;
begin
  if InKinds(pKind, ROUTINE_KINDS) then
    Exit(FAMILY_ROUTINE);
  if InKinds(pKind, TYPE_KINDS) then
    Exit(FAMILY_TYPE);
  if InKinds(pKind, DATA_KINDS) then
    Exit(FAMILY_DATA);
  if InKinds(pKind, UNIT_KINDS) then
    Exit(FAMILY_UNIT);
  Result:= '';
end;

function SvgLinkNodes(const pSvg: string): TArray<TViewerNode>;
begin
  Result:= [];
  for var M in TRegEx.Matches(pSvg, RE_LINK) do
  begin
    var N:= Default(TViewerNode);
    N.Id:= if M.Groups.Count > G_ID then M.Groups[G_ID].Value else '';
    if N.Id = '' then
      N.Id:= 'link' + IntToStr(Length(Result) + 1);
    var FL:= TRegEx.Match(M.Groups[G_HREF].Value, RE_FILE_LINE);
    if FL.Success then
    begin
      N.FileName:= TNetEncoding.URL.Decode(FL.Groups[G_FILE].Value);
      N.Line:= StrToIntDef(FL.Groups[G_LINE].Value, 0);
    end;
    Result:= Result + [N];
  end;
end;

function RecentreQuestion(const pKind, pQuestion, pTargetKind: string): string;
begin
  Result:= Family(pKind);
  if (Result <> '') and (Result = Family(pTargetKind)) then
    Result:= pQuestion;
end;

function KindList: string;
begin
  Result:= '';
  for var K in ROUTINE_KINDS + TYPE_KINDS + DATA_KINDS + UNIT_KINDS do
    Result:= Result + (if Result = '' then '' else ',') + '''' + K + '''';
end;

procedure ResolveViewerNodes(var pNodes: TArray<TViewerNode>; const pDb, pQuestion, pTarget: string);
begin
  if Length(pNodes) = 0 then
    Exit;
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb, True);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text:= SQL_KIND;
    Q.ParamByName('q').AsWideString:= pTarget;
    Q.Open;
    var TargetKind:= if Q.Eof then '' else Q.Fields[0].AsWideString;
    Q.Close;
    Q.SQL.Text:= Format(SQL_AT, [KindList]);
    for var I:= 0 to High(pNodes) do
    begin
      if (pNodes[I].FileName = '') or (pNodes[I].Line < 1) then
        Continue;
      Q.ParamByName('p').AsWideString:= pNodes[I].FileName;
      Q.ParamByName('l').AsInteger:= pNodes[I].Line;
      Q.Open;  // dl:ok query-in-loop@225d -- REVIEWED 2026-11-29 G77-S1: one prepared lookup per chart link (a chart's click targets, tens to a few hundred); a set query would need a temp table of (file, line) pairs
      if not Q.Eof then
      begin
        pNodes[I].Kind:= Q.Fields[0].AsWideString;
        pNodes[I].QName:= Q.Fields[1].AsWideString;
        pNodes[I].Question:= RecentreQuestion(pNodes[I].Kind, pQuestion, TargetKind);
      end;
      Q.Close;
    end;
  finally
    Q.Free;
  end;
end;

function ViewerNodesJson(const pNodes: TArray<TViewerNode>; const pIndent, pLf: string): string;
begin
  if Length(pNodes) = 0 then
    Exit('[]');
  var SB:= TStringBuilder.Create;
  try
    SB.Append('[').Append(pLf);
    for var I:= 0 to High(pNodes) do
    begin
      var N:= pNodes[I];
      var Recentre:= if (N.Question = '') or (N.QName = '') then 'null'
        else '{"question": ' + PsJsonString(N.Question) + ', "target": ' + PsJsonString(N.QName) + '}';
      SB.Append(pIndent).Append('{"id": ').Append(PsJsonString(N.Id))
        .Append(', "qname": ').Append(PsJsonString(N.QName))
        .Append(', "kind": ').Append(PsJsonString(N.Kind))
        .Append(', "file": ').Append(PsJsonString(N.FileName))
        .Append(', "line": ').Append(N.Line)
        .Append(', "recentre": ').Append(Recentre).Append('}');
      SB.Append(if I < High(pNodes) then ',' else '').Append(pLf);
    end;
    SB.Append(pIndent.Substring(0, Length(pIndent) div 2)).Append(']');
    Result:= SB.ToString.Replace('<', '\u003c');
  finally
    SB.Free;
  end;
end;

end.