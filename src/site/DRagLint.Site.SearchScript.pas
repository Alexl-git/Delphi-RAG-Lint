unit DRagLint.Site.SearchScript;

{ drag-lint 2.8 -- the search field of the API reference site: search.js puts it into the header of the page that loads it, reads
  the files DRagLint.Site.Search writes and ranks what they hold. Without a script the page has no field and is otherwise the
  same. DL_SEARCH, the first half, needs no page: the tests run it with the script engine of Windows. }

interface

const
  /// <summary>The line end of the script and the styles.</summary>
  SEARCH_LF = #10;
  /// <summary>The script file, relative to the site root.</summary>
  SITE_SEARCH_FILE = 'search.js';
  { uses the colours of VIEWER_CSS, which has the light and the dark set }
  /// <summary>The styles of the field and its results.</summary>
  SEARCH_CSS =
    '  header{display:flow-root;}' + SEARCH_LF +
    '  .find{position:relative;float:right;width:min(380px,44vw);margin:0 0 4px 18px;z-index:30;}' + SEARCH_LF +
    '  #q{display:block;width:100%;font:15px/1.4 var(--sans);padding:5px 10px;border:1px solid var(--line);border-radius:6px;background:var(--panel);color:var(--ink);}' + SEARCH_LF +
    '  #q:focus{outline:2px solid var(--accent);outline-offset:-1px;}' + SEARCH_LF +
    '  .found{position:absolute;right:0;top:calc(100% + 4px);width:min(720px,calc(100vw - 36px));max-height:min(72vh,640px);overflow:auto;background:var(--panel);color:var(--ink);border:1px solid' +
    ' var(--line);border-radius:8px;box-shadow:0 8px 28px rgba(0,0,0,.28);}' + SEARCH_LF +
    '  .found ul{list-style:none;margin:0;padding:0;}' + SEARCH_LF +
    '  .found li{border-bottom:1px solid var(--line);}' + SEARCH_LF +
    '  .found li:not(.in-text)+.in-text{border-top:3px solid var(--line);}' + SEARCH_LF +
    '  .found a{display:block;padding:7px 12px;color:var(--ink);text-decoration:none;line-height:1.4;}' + SEARCH_LF +
    '  .found a:hover{background:var(--bg);}' + SEARCH_LF +
    '  .found [aria-selected=true] a{background:var(--accent-soft);box-shadow:inset 3px 0 0 var(--accent);}' + SEARCH_LF +
    '  .hit{display:flex;flex-wrap:wrap;gap:0 10px;align-items:baseline;}' + SEARCH_LF +
    '  .hit-name{font:14px var(--mono);overflow-wrap:anywhere;}' + SEARCH_LF +
    '  .hit-where{font-size:13px;color:var(--muted);overflow-wrap:anywhere;}' + SEARCH_LF +
    '  .found .sum{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}' + SEARCH_LF +
    '  .found b{font-weight:700;color:var(--accent);}' + SEARCH_LF +
    '  .found-note{padding:7px 12px;font-size:13px;color:var(--muted);}' + SEARCH_LF +
    '  @media (max-width:700px){.find{float:none;width:100%;margin:0 0 8px;}.found{left:0;right:0;width:auto;}.found .sum{white-space:normal;}#q{font-size:16px;}}' + SEARCH_LF +
    '  @media print{.find{display:none;}}' + SEARCH_LF;
  /// <summary>The script.</summary>
  SEARCH_JS =
    '// drag-lint site search: DL_SEARCH finds and ranks, the second half is the field on the page. The first half runs in any' + SEARCH_LF +
    '// script engine (no page, no language feature after 1999), so the ranking can be tested without a browser.' + SEARCH_LF +
    'var DL_SEARCH = (function () {' + SEARCH_LF +
    '  var LIMIT = 50, TEXT_SHARE = 10, PER_NAME = 12, SNIPPET = 150, LEAD = 50, NO = -1;' + SEARCH_LF +
    '  var meta = null, pages = [], names = [], low = [], refs = [], first = [], count = 0, inits = [], starts = [];' + SEARCH_LF +
    '  var texts = {}, words = {}, chunks = { pages: [], names: [] }, ready = false, last = null;' + SEARCH_LF +
    '' + SEARCH_LF +
    '  function pageOf(row) {' + SEARCH_LF +
    '    var f = row.split(''|''), dot = f[0].lastIndexOf(''.'');' + SEARCH_LF +
    '    return { q: f[0], low: f[0].toLowerCase(), k: meta.kinds[f[1]], u: f[2], unit: f[3], cut: dot };' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function urlOf(p) {' + SEARCH_LF +
    '    if (p.u !== ''u'' && p.u !== ''t'') return p.u;' + SEARCH_LF +
    '    return (p.u === ''u'' ? ''units/'' : ''types/'') + slug(p.q) + ''.html'';' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function slug(s) { return s.replace(/[^A-Za-z0-9._\-]/g, ''_''); }' + SEARCH_LF +
    '  function isUp(c) { return c !== c.toLowerCase(); }' + SEARCH_LF +
    '  function isNum(c) { return c >= ''0'' && c <= ''9''; }' + SEARCH_LF +
    '  function isWord(c) {' + SEARCH_LF +
    '    var n = c.charCodeAt(0);' + SEARCH_LF +
    '    return (n >= 48 && n <= 57) || (n >= 65 && n <= 90) || n === 95 || (n >= 97 && n <= 122) ||' + SEARCH_LF +
    '      (n >= 192 && n !== 215 && n !== 247 && (n < 8192 || n > 11263) && (n < 12288 || n > 12351));' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // where the parts of a name start: Get|Caller|Bundle, FIX_|MAX, XML|Node, Item|2' + SEARCH_LF +
    '  function partsOf(s) {' + SEARCH_LF +
    '    var out = [], i, c, before = '''', up, was = false, next;' + SEARCH_LF +
    '    for (i = 0; i < s.length; i++) {' + SEARCH_LF +
    '      c = s.charAt(i);' + SEARCH_LF +
    '      up = isUp(c);' + SEARCH_LF +
    '      if (c !== ''_'' && c !== ''.'') {' + SEARCH_LF +
    '        next = i + 1 < s.length ? s.charAt(i + 1) : '''';' + SEARCH_LF +
    '        if (i === 0 || before === ''_'' || before === ''.'' || (up && (!was || (next !== '''' && next !== ''_'' && next !== ''.'' &&' + SEARCH_LF +
    '          !isNum(next) && !isUp(next)))) || (isNum(c) && !isNum(before))) out.push(i);' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      was = up;' + SEARCH_LF +
    '      before = c;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // q as the starts of successive parts, part w first; with skip, up to that many parts may be left out between them' + SEARCH_LF +
    '  function camel(q, at, s, st, w, skip) {' + SEARCH_LF +
    '    var i, end, k, j;' + SEARCH_LF +
    '    if (at === q.length) return true;' + SEARCH_LF +
    '    for (i = w; i < st.length && i - w <= skip; i++) {' + SEARCH_LF +
    '      end = i + 1 < st.length ? st[i + 1] : s.length;' + SEARCH_LF +
    '      k = 0;' + SEARCH_LF +
    '      while (at + k < q.length && st[i] + k < end && s.charAt(st[i] + k) === q.charAt(at + k)) k++;' + SEARCH_LF +
    '      for (j = k; j > 0; j--) if (camel(q, at + j, s, st, i + 1, at === 0 && w === i ? skip : skip - (i - w))) return true;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return false;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // 0 the name, 1 the name without its T / I / E / F, 2 its start, 3 the start after that letter, 4 the start of a later part,' + SEARCH_LF +
    '  // 5 successive parts, 6 parts with others between them, 7 anywhere inside; NO = no match' + SEARCH_LF +
    '  function rank(q, s, st, ini, name) {' + SEARCH_LF +
    '    var p = s.indexOf(q), lead = 0, i;' + SEARCH_LF +
    '    if (p === 0) return s.length === q.length ? 0 : 2;' + SEARCH_LF +
    '    if (''TIEF''.indexOf(name.charAt(0)) >= 0 && st.length > 1 && st[1] === 1) lead = 1;' + SEARCH_LF +
    '    if (lead && p === 1) return s.length === q.length + 1 ? 1 : 3;' + SEARCH_LF +
    '    if (q.length < 2) return NO;' + SEARCH_LF +
    '    while (p > 0) {' + SEARCH_LF +
    '      for (i = 0; i < st.length; i++) if (st[i] === p) return 4;' + SEARCH_LF +
    '      p = s.indexOf(q, p + 1);' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (ini.indexOf(q.charAt(0)) >= 0) {' + SEARCH_LF +
    '      if (camel(q, 0, s, st, 0, 0) || (lead && camel(q, 0, s, st, 1, 0))) return 5;' + SEARCH_LF +
    '      if (q.length > 2) for (i = 0; i < st.length; i++) if (camel(q, 0, s, st, i, 2)) return 6;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return s.indexOf(q) > 0 ? 7 : NO;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // capitals written inside a query (cOL) say where the parts start: is each piece the start of the next part?' + SEARCH_LF +
    '  function piecesFit(pieces, s, st) {' + SEARCH_LF +
    '    var w, k, lead = st.length > 1 && st[1] === 1 ? 1 : 0;' + SEARCH_LF +
    '    for (w = 0; w <= lead; w++) {' + SEARCH_LF +
    '      for (k = 0; k < pieces.length && w + k < st.length; k++) if (s.substring(st[w + k], st[w + k] + pieces[k].length) !== pieces[k]) break;' + SEARCH_LF +
    '      if (k === pieces.length) return true;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return false;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function rankAt(q, i) { return rank(q, low[i], starts[i], inits[i], names[i]); }' + SEARCH_LF +
    '' + SEARCH_LF +
    '  function build() {' + SEARCH_LF +
    '    var c, r, rows, i, cut, s, k, t;' + SEARCH_LF +
    '    for (c = 0; c < chunks.pages.length; c++) {' + SEARCH_LF +
    '      rows = chunks.pages[c].split(''\n'');' + SEARCH_LF +
    '      for (r = 0; r < rows.length; r++) pages.push(pageOf(rows[r]));' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    for (c = 0; c < chunks.names.length; c++) {' + SEARCH_LF +
    '      rows = chunks.names[c].split(''\n'');' + SEARCH_LF +
    '      for (r = 0; r < rows.length; r++) {' + SEARCH_LF +
    '        cut = rows[r].indexOf(''|'');' + SEARCH_LF +
    '        s = rows[r].substring(0, cut);' + SEARCH_LF +
    '        i = names.length;' + SEARCH_LF +
    '        names.push(s);' + SEARCH_LF +
    '        low.push(s.toLowerCase());' + SEARCH_LF +
    '        refs.push(rows[r].substring(cut + 1));' + SEARCH_LF +
    '        first.push(count);' + SEARCH_LF +
    '        count += refs[i].split(''|'').length;' + SEARCH_LF +
    '        starts.push(partsOf(s));' + SEARCH_LF +
    '        t = '''';' + SEARCH_LF +
    '        for (k = 0; k < starts[i].length; k++) t += low[i].charAt(starts[i][k]);' + SEARCH_LF +
    '        inits.push(t);' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    chunks = null;' + SEARCH_LF +
    '    ready = true;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function index(m) { meta = m; }' + SEARCH_LF +
    '  function part(kind, no, data) {' + SEARCH_LF +
    '    if (kind === ''texts'') texts[no] = data.split(''\n'');' + SEARCH_LF +
    '    else if (kind === ''words'') words[no] = data.split(''\n'');' + SEARCH_LF +
    '    else if (chunks) chunks[kind][no] = data;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function has(kind, no) {' + SEARCH_LF +
    '    return kind === ''texts'' ? !!texts[no] : kind === ''words'' ? !!words[no] : ready || typeof chunks[kind][no] === ''string'';' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // the files to load before the first search' + SEARCH_LF +
    '  function basics() {' + SEARCH_LF +
    '    var out = [], i;' + SEARCH_LF +
    '    if (ready) return out;' + SEARCH_LF +
    '    for (i = 0; i < meta.pages; i++) if (!has(''pages'', i)) out.push(''pages-'' + i);' + SEARCH_LF +
    '    for (i = 0; i < meta.names; i++) if (!has(''names'', i)) out.push(''names-'' + i);' + SEARCH_LF +
    '    if (out.length === 0) build();' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // the last place of a sorted list whose value is not after v' + SEARCH_LF +
    '  function floorOf(list, v) {' + SEARCH_LF +
    '    var a = 0, b = list.length - 1, m;' + SEARCH_LF +
    '    while (a < b) {' + SEARCH_LF +
    '      m = (a + b + 1) >> 1;' + SEARCH_LF +
    '      if (list[m] <= v) a = m; else b = m - 1;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return a;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function wordsOf(s) {' + SEARCH_LF +
    '    var out = [], w = '''', i, c;' + SEARCH_LF +
    '    s = s.toLowerCase() + '' '';' + SEARCH_LF +
    '    for (i = 0; i < s.length; i++) {' + SEARCH_LF +
    '      c = s.charAt(i);' + SEARCH_LF +
    '      if (isWord(c)) w += c;' + SEARCH_LF +
    '      else { if (w.length > 1) out.push(w); w = ''''; }' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function ownerOf(ref) {' + SEARCH_LF +
    '    var m = /^(\*|[A-Za-z])([0-9a-z]+)(-\d+)?(=.*)?$/.exec(ref);' + SEARCH_LF +
    '    return { page: m[1] === ''*'', k: m[1], no: parseInt(m[2], 36), n: m[3] || '''', q: m[4] ? m[4].substring(1) : '''' };' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '' + SEARCH_LF +
    '  function byPlace(a, b) {' + SEARCH_LF +
    '    return a.r - b.r || a.m - b.m || a.l - b.l || a.i - b.i;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // how well each page fits the part of the query before its last dot: 0 its name or the end of it, 1 the start of a part, NO' + SEARCH_LF +
    '  function owners(left) {' + SEARCH_LF +
    '    var out = [], i, p, s, name, plain = left.indexOf(''.'') < 0, st, r;' + SEARCH_LF +
    '    for (i = 0; i < pages.length; i++) {' + SEARCH_LF +
    '      p = pages[i];' + SEARCH_LF +
    '      s = ''.'' + p.low + ''.'';' + SEARCH_LF +
    '      if (s.indexOf(''.'' + left + ''.'') >= 0) out.push(0);' + SEARCH_LF +
    '      else if (s.indexOf(''.'' + left) >= 0) out.push(1);' + SEARCH_LF +
    '      else {' + SEARCH_LF +
    '        r = NO;' + SEARCH_LF +
    '        if (plain) {' + SEARCH_LF +
    '          name = p.q.substring(p.cut + 1);' + SEARCH_LF +
    '          st = partsOf(name);' + SEARCH_LF +
    '          r = rank(left, name.toLowerCase(), st, name.charAt(0).toLowerCase() + (st.length > 1 ? name.charAt(st[1]).toLowerCase() : ''''), name);' + SEARCH_LF +
    '        }' + SEARCH_LF +
    '        out.push(r !== NO && r < 6 ? 1 : NO);' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function parentFit(o, fit, left) {' + SEARCH_LF +
    '    var p = pages[o.no], s;' + SEARCH_LF +
    '    if (!o.page) return fit[o.no];' + SEARCH_LF +
    '    if (p.cut < 0) return NO;' + SEARCH_LF +
    '    s = ''.'' + p.low.substring(0, p.cut) + ''.'';' + SEARCH_LF +
    '    return s.indexOf(''.'' + left + ''.'') >= 0 ? 0 : s.indexOf(''.'' + left) >= 0 ? 1 : NO;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function namesFor(raw) {' + SEARCH_LF +
    '    var q = raw.toLowerCase(), tokens = q.split(/\s+/), out = [], i, t, r, x, dot = q.lastIndexOf(''.''), fit = null, left, right, list, o, f, best, pieces = null;' + SEARCH_LF +
    '    if (tokens.length === 1 && dot > 0) {' + SEARCH_LF +
    '      left = q.substring(0, dot);' + SEARCH_LF +
    '      right = q.substring(dot + 1);' + SEARCH_LF +
    '      fit = owners(left);' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (tokens.length === 1 && /[a-z].*[A-Z]/.test(raw)) pieces = raw.replace(/([A-Z])/g, '' $1'').replace(/^ /, '''').toLowerCase().split('' '');' + SEARCH_LF +
    '    for (i = 0; i < names.length; i++) {' + SEARCH_LF +
    '      r = NO;' + SEARCH_LF +
    '      for (t = 0; t < tokens.length; t++) {' + SEARCH_LF +
    '        x = rankAt(tokens[t], i);' + SEARCH_LF +
    '        if (x === NO) { r = NO; break; }' + SEARCH_LF +
    '        if (tokens.length > 1 && x < 4) x = 4;' + SEARCH_LF +
    '        if (x > r) r = x;' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      if (r > 3 && pieces && piecesFit(pieces, low[i], starts[i])) r = 3;' + SEARCH_LF +
    '      if (r !== NO) {' + SEARCH_LF +
    '        out.push({ i: i, r: r * 3, m: refs[i].charAt(0) === ''*'' ? 0 : 1, l: names[i] === raw ? 0 : low[i].length, at: null });' + SEARCH_LF +
    '        continue;' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      if (!fit) continue;' + SEARCH_LF +
    '      r = right === '''' ? 2 : rankAt(right, i);' + SEARCH_LF +
    '      if (r === NO) continue;' + SEARCH_LF +
    '      list = refs[i].split(''|'');' + SEARCH_LF +
    '      o = [];' + SEARCH_LF +
    '      best = 2;' + SEARCH_LF +
    '      for (t = 0; t < list.length; t++) {' + SEARCH_LF +
    '        f = parentFit(ownerOf(list[t]), fit, left);' + SEARCH_LF +
    '        if (f !== NO) { o.push(t); if (f < best) best = f; }' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      if (o.length) out.push({ i: i, r: r * 3 + 1 + best, m: refs[i].charAt(0) === ''*'' ? 0 : 1, l: right === '''' ? 0 : low[i].length, at: o });' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    out.sort(byPlace);' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '' + SEARCH_LF +
    '  // the entries whose text holds every word of the query, as a word or the start of one; null = a file is missing (in need)' + SEARCH_LF +
    '  function textsFor(raw, need) {' + SEARCH_LF +
    '    var asked = wordsOf(raw), used = [], i, j, k, c, a, b, rows, cut, w, id, v, list, found, sum = null, next, s, key, out = [], lack = false;' + SEARCH_LF +
    '    for (i = 0; i < asked.length; i++) {' + SEARCH_LF +
    '      c = false;' + SEARCH_LF +
    '      for (j = 0; j < meta.common.length; j++) if (meta.common[j] === asked[i]) c = true;' + SEARCH_LF +
    '      if (!c) used.push(asked[i]);' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (!used.length || !meta.words.length) return out;' + SEARCH_LF +
    '    for (i = 0; i < used.length; i++) {' + SEARCH_LF +
    '      a = floorOf(meta.words, used[i]);' + SEARCH_LF +
    '      b = used[i].length < 3 ? a : floorOf(meta.words, used[i] + ''\uffff'');' + SEARCH_LF +
    '      for (j = a; j <= b; j++) if (!has(''words'', j)) { need.push(''words-'' + j); lack = true; }' + SEARCH_LF +
    '      used[i] = { w: used[i], a: a, b: b };' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (lack) return null;' + SEARCH_LF +
    '    for (i = 0; i < used.length; i++) {' + SEARCH_LF +
    '      found = {};' + SEARCH_LF +
    '      w = used[i].w;' + SEARCH_LF +
    '      for (j = used[i].a; j <= used[i].b; j++) {' + SEARCH_LF +
    '        rows = words[j];' + SEARCH_LF +
    '        for (k = 0; k < rows.length; k++) {' + SEARCH_LF +
    '          if (rows[k].substring(0, w.length) !== w) continue;' + SEARCH_LF +
    '          cut = rows[k].indexOf(''|'');' + SEARCH_LF +
    '          if (cut !== w.length && w.length < 3) continue;' + SEARCH_LF +
    '          list = rows[k].substring(cut + 1).split('' '');' + SEARCH_LF +
    '          id = 0;' + SEARCH_LF +
    '          for (c = 0; c < list.length; c++) {' + SEARCH_LF +
    '            v = parseInt(list[c], 36);' + SEARCH_LF +
    '            id += v >> 1;' + SEARCH_LF +
    '            s = (cut === w.length ? 0 : 2) + (v & 1 ? 0 : 1);' + SEARCH_LF +
    '            if (sum && typeof sum[id] !== ''number'') continue;' + SEARCH_LF +
    '            if (typeof found[id] !== ''number'' || s < found[id]) found[id] = s;' + SEARCH_LF +
    '          }' + SEARCH_LF +
    '        }' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      next = {};' + SEARCH_LF +
    '      for (key in found) next[key] = found[key] + (sum ? sum[key] : 0);' + SEARCH_LF +
    '      sum = next;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    for (key in sum) out.push({ id: +key, s: sum[key] });' + SEARCH_LF +
    '    out.sort(function (x, y) { return x.s - y.s || x.id - y.id; });' + SEARCH_LF +
    '    return out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '' + SEARCH_LF +
    '  function snippet(text, asked) {' + SEARCH_LF +
    '    var s = text.toLowerCase(), best = NO, i, p, from = 0, out;' + SEARCH_LF +
    '    for (i = 0; i < asked.length; i++) {' + SEARCH_LF +
    '      p = s.indexOf(asked[i]);' + SEARCH_LF +
    '      while (p > 0 && isWord(s.charAt(p - 1))) p = s.indexOf(asked[i], p + 1);' + SEARCH_LF +
    '      if (p >= 0 && (best === NO || p < best)) best = p;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (best > SNIPPET - LEAD) {' + SEARCH_LF +
    '      from = text.indexOf('' '', best - LEAD) + 1;' + SEARCH_LF +
    '      if (from <= 0 || from > best) from = best;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    out = text.substring(from, from + SNIPPET);' + SEARCH_LF +
    '    if (from + SNIPPET < text.length) {' + SEARCH_LF +
    '      p = out.lastIndexOf('' '');' + SEARCH_LF +
    '      out = (p > LEAD ? out.substring(0, p) : out) + ''...'';' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return (from > 0 ? ''...'' : '''') + out;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function hitOf(i, at, asked, need, inText) {' + SEARCH_LF +
    '    var o = ownerOf(refs[i].split(''|'')[at]), p = pages[o.no], unit = p.unit === '''' ? null : pages[parseInt(p.unit, 36)], id = first[i] + at, h, no, where;' + SEARCH_LF +
    '    h = { name: names[i], inText: inText, more: 0 };' + SEARCH_LF +
    '    h.qname = o.page ? p.q : o.q || p.q + ''.'' + names[i];' + SEARCH_LF +
    '    h.kind = o.page ? p.k : meta.kinds[o.k];' + SEARCH_LF +
    '    h.url = urlOf(p) + (o.page ? '''' : ''#m-'' + slug(names[i]) + o.n);' + SEARCH_LF +
    '    h.unit = unit ? unit.q : p.u === ''u'' || p.u.substring(0, 6) === ''units/'' ? p.q : '''';' + SEARCH_LF +
    '    where = o.page ? p.q.substring(0, p.cut < 0 ? 0 : p.cut) : p.q;' + SEARCH_LF +
    '    if (h.unit !== '''' && where.substring(0, h.unit.length + 1) === h.unit + ''.'') h.where = where.substring(h.unit.length + 1) + '' in '' + h.unit;' + SEARCH_LF +
    '    else h.where = o.page && h.unit === p.q ? '''' : where;' + SEARCH_LF +
    '    no = floorOf(meta.texts, id);' + SEARCH_LF +
    '    if (has(''texts'', no)) h.text = snippet(texts[no][id - meta.texts[no]], inText ? asked : []);' + SEARCH_LF +
    '    else {' + SEARCH_LF +
    '      h.text = '''';' + SEARCH_LF +
    '      need[''texts-'' + no] = true;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    return h;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '' + SEARCH_LF +
    '  // the best entries for a query: hits, how many entries match, and the files to load before asking the same again' + SEARCH_LF +
    '  function find(raw) {' + SEARCH_LF +
    '    var need = [], res = { hits: [], total: 0, need: need }, i, t, c, n, room, by, asked, seen = {}, list, want = {}, key, shown, left = [];' + SEARCH_LF +
    '    raw = String(raw).replace(/^\s+|\s+$/g, '''');' + SEARCH_LF +
    '    if (raw === '''' || !ready) return res;' + SEARCH_LF +
    '    if (!last || last.raw !== raw) last = { raw: raw, names: namesFor(raw), texts: null };' + SEARCH_LF +
    '    if (!last.texts) last.texts = textsFor(raw, need);' + SEARCH_LF +
    '    by = last.names;' + SEARCH_LF +
    '    asked = wordsOf(raw);' + SEARCH_LF +
    '    for (i = 0; i < by.length; i++) {' + SEARCH_LF +
    '      res.total += by[i].at ? by[i].at.length : refs[by[i].i].split(''|'').length;' + SEARCH_LF +
    '      seen[by[i].i] = by[i].at || true;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (last.texts) for (t = 0; t < last.texts.length; t++) {' + SEARCH_LF +
    '      n = floorOf(first, last.texts[t].id);' + SEARCH_LF +
    '      c = last.texts[t].id - first[n];' + SEARCH_LF +
    '      list = seen[n];' + SEARCH_LF +
    '      if (list === true) continue;' + SEARCH_LF +
    '      if (list) { for (i = 0; i < list.length && list[i] !== c; i++); if (i < list.length) continue; }' + SEARCH_LF +
    '      res.total++;' + SEARCH_LF +
    '      if (left.length < LIMIT) left.push([n, c]);' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    room = LIMIT - Math.min(left.length, TEXT_SHARE);' + SEARCH_LF +
    '    for (i = 0; i < by.length && res.hits.length < room; i++) {' + SEARCH_LF +
    '      list = by[i].at;' + SEARCH_LF +
    '      n = list ? list.length : refs[by[i].i].split(''|'').length;' + SEARCH_LF +
    '      shown = Math.min(n, by.length > 1 ? PER_NAME : room, room - res.hits.length);' + SEARCH_LF +
    '      for (c = 0; c < shown; c++) res.hits.push(hitOf(by[i].i, list ? list[c] : c, asked, want, false));' + SEARCH_LF +
    '      res.hits[res.hits.length - 1].more = n - shown;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    for (i = 0; i < left.length && res.hits.length < LIMIT; i++) res.hits.push(hitOf(left[i][0], left[i][1], asked, want, true));' + SEARCH_LF +
    '    for (key in want) need.push(key);' + SEARCH_LF +
    '    return res;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  return { index: index, part: part, basics: basics, find: find, words: wordsOf, version: function () { return meta ? meta.v : ''''; }, known: function () { return !!meta; } };' + SEARCH_LF +
    '})();' + SEARCH_LF +
    '' + SEARCH_LF +
    '(function () {' + SEARCH_LF +
    '  if (typeof document === ''undefined'') return;' + SEARCH_LF +
    '  var me = document.currentScript, asked = {}, failed = false, hits = [], at = -1, wanted = false;' + SEARCH_LF +
    '  if (!me || !me.parentNode) return;' + SEARCH_LF +
    '  var root = me.getAttribute(''src'').replace(/search\.js.*$/, '''');' + SEARCH_LF +
    '  function el(tag, cls, text) {' + SEARCH_LF +
    '    var e = document.createElement(tag);' + SEARCH_LF +
    '    if (cls) e.className = cls;' + SEARCH_LF +
    '    if (text) e.textContent = text;' + SEARCH_LF +
    '    return e;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  var box = el(''div'', ''find''), q = el(''input''), pop = el(''div'', ''found''), list = el(''ul''), note = el(''div'', ''found-note'');' + SEARCH_LF +
    '  var attrs = { id: ''q'', type: ''search'', placeholder: ''Search names and texts  ( / )'', autocomplete: ''off'', spellcheck: ''false'', role: ''combobox'',' + SEARCH_LF +
    '    ''aria-label'': ''Search units, types, members and documentation'', ''aria-expanded'': ''false'', ''aria-controls'': ''results'', ''aria-autocomplete'': ''list'' };' + SEARCH_LF +
    '  for (var a in attrs) q.setAttribute(a, attrs[a]);' + SEARCH_LF +
    '  list.id = ''results'';' + SEARCH_LF +
    '  list.setAttribute(''role'', ''listbox'');' + SEARCH_LF +
    '  list.setAttribute(''aria-label'', ''Search results'');' + SEARCH_LF +
    '  note.setAttribute(''role'', ''status'');' + SEARCH_LF +
    '  pop.hidden = true;' + SEARCH_LF +
    '  pop.appendChild(list);' + SEARCH_LF +
    '  pop.appendChild(note);' + SEARCH_LF +
    '  box.appendChild(q);' + SEARCH_LF +
    '  box.appendChild(pop);' + SEARCH_LF +
    '  me.parentNode.insertBefore(box, me);' + SEARCH_LF +
    '' + SEARCH_LF +
    '  function load(name, version) {' + SEARCH_LF +
    '    if (asked[name]) return;' + SEARCH_LF +
    '    asked[name] = true;' + SEARCH_LF +
    '    var s = el(''script'');' + SEARCH_LF +
    '    s.src = root + ''search-data/'' + name + ''.js'' + (version ? ''?v='' + version : '''');' + SEARCH_LF +
    '    s.onload = refresh;' + SEARCH_LF +
    '    s.onerror = function () { failed = true; refresh(); };' + SEARCH_LF +
    '    document.head.appendChild(s);' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function start() {' + SEARCH_LF +
    '    if (!DL_SEARCH.known()) { load(''index'', ''''); return false; }' + SEARCH_LF +
    '    var need = DL_SEARCH.basics();' + SEARCH_LF +
    '    for (var i = 0; i < need.length; i++) load(need[i], DL_SEARCH.version());' + SEARCH_LF +
    '    return need.length === 0;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  // text with the words of the query marked; text nodes only, so nothing in it is read as markup' + SEARCH_LF +
    '  function marked(e, text, words) {' + SEARCH_LF +
    '    var s = text.toLowerCase(), pos = 0, i, p, best, len;' + SEARCH_LF +
    '    while (s.length === text.length) {' + SEARCH_LF +
    '      best = -1;' + SEARCH_LF +
    '      for (i = 0; i < words.length; i++) {' + SEARCH_LF +
    '        p = words[i] === '''' ? -1 : s.indexOf(words[i], pos);' + SEARCH_LF +
    '        if (p >= 0 && (best < 0 || p < best || (p === best && words[i].length > len))) { best = p; len = words[i].length; }' + SEARCH_LF +
    '      }' + SEARCH_LF +
    '      if (best < 0) break;' + SEARCH_LF +
    '      e.appendChild(document.createTextNode(text.substring(pos, best)));' + SEARCH_LF +
    '      e.appendChild(el(''b'', '''', text.substring(best, best + len)));' + SEARCH_LF +
    '      pos = best + len;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    e.appendChild(document.createTextNode(text.substring(pos)));' + SEARCH_LF +
    '    return e;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function row(h, i, words) {' + SEARCH_LF +
    '    var li = el(''li'', h.inText ? ''in-text'' : ''''), link = el(''a''), head = el(''span'', ''hit'');' + SEARCH_LF +
    '    li.id = ''hit-'' + i;' + SEARCH_LF +
    '    li.setAttribute(''role'', ''option'');' + SEARCH_LF +
    '    li.setAttribute(''aria-selected'', ''false'');' + SEARCH_LF +
    '    link.href = root + h.url;' + SEARCH_LF +
    '    link.tabIndex = -1;' + SEARCH_LF +
    '    head.appendChild(marked(el(''span'', ''hit-name''), h.name, words));' + SEARCH_LF +
    '    head.appendChild(el(''span'', ''mk'', h.kind));' + SEARCH_LF +
    '    if (h.where) head.appendChild(el(''span'', ''hit-where'', h.where));' + SEARCH_LF +
    '    link.appendChild(head);' + SEARCH_LF +
    '    if (h.text) link.appendChild(marked(el(''span'', ''sum''), h.text, words));' + SEARCH_LF +
    '    if (h.more > 0) link.appendChild(el(''span'', ''sum'', h.more + '' more with this name: write the class in front, as in TFoo.'' + h.name));' + SEARCH_LF +
    '    li.appendChild(link);' + SEARCH_LF +
    '    return li;' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function pick(n) {' + SEARCH_LF +
    '    var old = list.children[at], now = list.children[n];' + SEARCH_LF +
    '    if (old) old.setAttribute(''aria-selected'', ''false'');' + SEARCH_LF +
    '    at = now ? n : -1;' + SEARCH_LF +
    '    if (now) {' + SEARCH_LF +
    '      now.setAttribute(''aria-selected'', ''true'');' + SEARCH_LF +
    '      q.setAttribute(''aria-activedescendant'', now.id);' + SEARCH_LF +
    '      var d = now.offsetTop - pop.scrollTop;' + SEARCH_LF +
    '      if (d < 0) pop.scrollTop = now.offsetTop;' + SEARCH_LF +
    '      else if (d + now.offsetHeight > pop.clientHeight) pop.scrollTop = now.offsetTop + now.offsetHeight - pop.clientHeight;' + SEARCH_LF +
    '    } else q.removeAttribute(''aria-activedescendant'');' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function show(on) {' + SEARCH_LF +
    '    pop.hidden = !on;' + SEARCH_LF +
    '    q.setAttribute(''aria-expanded'', on ? ''true'' : ''false'');' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  function refresh() {' + SEARCH_LF +
    '    var v = q.value.replace(/^\s+|\s+$/g, ''''), res, i, keep = at >= 0 && hits[at] ? hits[at].url : '''', words, now = -1;' + SEARCH_LF +
    '    if (failed) {' + SEARCH_LF +
    '      note.textContent = ''The search files did not load. The folder search-data belongs beside index.html.'';' + SEARCH_LF +
    '      if (wanted && v !== '''') show(true);' + SEARCH_LF +
    '      return;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (!start()) {' + SEARCH_LF +
    '      note.textContent = ''Loading...'';' + SEARCH_LF +
    '      if (wanted && v !== '''') show(true);' + SEARCH_LF +
    '      return;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    if (!wanted || v === '''') { list.textContent = ''''; hits = []; pick(-1); show(false); return; }' + SEARCH_LF +
    '    res = DL_SEARCH.find(v);' + SEARCH_LF +
    '    words = v.toLowerCase().split(/[\s.]+/);' + SEARCH_LF +
    '    hits = res.hits;' + SEARCH_LF +
    '    list.textContent = '''';' + SEARCH_LF +
    '    at = -1;' + SEARCH_LF +
    '    for (i = 0; i < hits.length; i++) {' + SEARCH_LF +
    '      list.appendChild(row(hits[i], i, words));' + SEARCH_LF +
    '      if (hits[i].url === keep) now = i;' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '    note.textContent = hits.length ? (res.total > hits.length ? hits.length + '' of '' + res.total + '' results'' : res.total + (res.total === 1 ? '' result'' : '' results''))' + SEARCH_LF +
    '      : res.need.length ? ''Loading...'' : ''Nothing found'';' + SEARCH_LF +
    '    show(true);' + SEARCH_LF +
    '    pick(now);' + SEARCH_LF +
    '    for (i = 0; i < res.need.length; i++) load(res.need[i], DL_SEARCH.version());' + SEARCH_LF +
    '  }' + SEARCH_LF +
    '  q.addEventListener(''focus'', function () { start(); if (q.value !== '''') { wanted = true; refresh(); } });' + SEARCH_LF +
    '  q.addEventListener(''input'', function () { wanted = true; pick(-1); pop.scrollTop = 0; refresh(); });' + SEARCH_LF +
    '  q.addEventListener(''keydown'', function (ev) {' + SEARCH_LF +
    '    ev.stopPropagation(); // the chart viewer has keys of its own' + SEARCH_LF +
    '    if (ev.isComposing) return;' + SEARCH_LF +
    '    if (ev.key === ''Escape'') {' + SEARCH_LF +
    '      ev.preventDefault();' + SEARCH_LF +
    '      if (!pop.hidden) { wanted = false; show(false); }' + SEARCH_LF +
    '      else { q.value = ''''; q.blur(); }' + SEARCH_LF +
    '    } else if (ev.key === ''ArrowDown'' || ev.key === ''ArrowUp'') {' + SEARCH_LF +
    '      ev.preventDefault();' + SEARCH_LF +
    '      if (pop.hidden) { wanted = true; refresh(); return; }' + SEARCH_LF +
    '      if (hits.length) pick(ev.key === ''ArrowDown'' ? (at + 1) % hits.length : at <= 0 ? hits.length - 1 : at - 1);' + SEARCH_LF +
    '    } else if (ev.key === ''Enter'' && !pop.hidden && hits.length) {' + SEARCH_LF +
    '      ev.preventDefault();' + SEARCH_LF +
    '      list.children[at < 0 ? 0 : at].firstChild.click();' + SEARCH_LF +
    '    }' + SEARCH_LF +
    '  });' + SEARCH_LF +
    '  list.addEventListener(''click'', function (ev) {' + SEARCH_LF +
    '    if (!ev.ctrlKey && !ev.shiftKey && !ev.metaKey) { wanted = false; show(false); }' + SEARCH_LF +
    '  });' + SEARCH_LF +
    '  document.addEventListener(''mousedown'', function (ev) { if (!box.contains(ev.target)) { wanted = false; show(false); } });' + SEARCH_LF +
    '  box.addEventListener(''focusout'', function (ev) { if (ev.relatedTarget && !box.contains(ev.relatedTarget)) { wanted = false; show(false); } });' + SEARCH_LF +
    '  document.addEventListener(''keydown'', function (ev) {' + SEARCH_LF +
    '    var t = ev.target;' + SEARCH_LF +
    '    if (ev.key !== ''/'' || ev.ctrlKey || ev.altKey || ev.metaKey || (t && (/^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName) || t.isContentEditable))) return;' + SEARCH_LF +
    '    ev.preventDefault();' + SEARCH_LF +
    '    q.focus();' + SEARCH_LF +
    '    q.select();' + SEARCH_LF +
    '  });' + SEARCH_LF +
    '})();' + SEARCH_LF;

/// <summary>The element that puts the search field where it stands.</summary>
/// <param name="pPrefix">The way from the page to the site root: '' or '../'.</param>
/// <returns>One script element and a line feed.</returns>
function SearchTag(const pPrefix: string): string;

implementation

function SearchTag(const pPrefix: string): string;
begin
  Result:= '  <script src="' + pPrefix + SITE_SEARCH_FILE + '"></script>' + SEARCH_LF;
end;

end.
