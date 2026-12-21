'use strict';
// "drag-lint: Open Project Explorer": writes the page with the engine's `explorer` verb and opens it in the default
// browser. No vscode import: extension.js hands in the engine runner and the window calls, the node test hands in fakes.
const fs = require('fs');
const path = require('path');

const COMMAND = 'dragLint.openProjectExplorer';
const PAGE_EXT = '.explorer.vscode.html'; // its own file: the RAD Studio page keeps RAD Studio links

function projectFrom(...candidates) {
  return candidates.find((c) => typeof c === 'string' && /\.(dproj|dpr)$/i.test(c)) || '';
}

// {db} or {error}. A project that no manifest section names has its index in _D-RAG beside the project file.
function parseDb(result, project) {
  if (result.code === 0) {
    try { const db = JSON.parse(result.out).db; if (db) return { db }; } catch (e) { /* not JSON: reported below */ }
  } else if (/no manifest section/i.test(result.out)) {
    return { db: path.join(path.dirname(project), '_D-RAG', path.parse(project).name + '.sqlite') };
  }
  return { error: result.out.trim() || 'the engine did not name the index of ' + project };
}

// How many indexed files changed since the index was built; 0 when the answer does not say.
function changedFiles(out) {
  const n = /"stale":\s*true/.test(out) && /"stale_files":\s*(\d+)/.exec(out);
  return n ? Number(n[1]) : 0;
}

function changedMs(file) { try { return fs.statSync(file).mtimeMs; } catch (e) { return 0; } }

// The page can be shown as it is: newer than the index (its -wal file too, when that holds data) and the engine.
function isPageCurrent(page, db, exe) {
  const made = changedMs(page);
  const wal = db + '-wal';
  const walMs = fs.existsSync(wal) && fs.statSync(wal).size > 0 ? changedMs(wal) : 0;
  return made > 0 && made > Math.max(changedMs(db), changedMs(exe), walMs);
}

// The page offers RAD Studio and VS Code for its source links; start with VS Code. No such choice: unchanged.
function preselectVsCode(html) { return html.replace('<option value="vscode:', '<option selected value="vscode:'); }

// What the flow writes: Project Explorer by default; 2.2 adds the interactive graph page (lib\graphpage.js).
const EXPLORER_KIND = {
  verb: 'explorer', title: 'Project Explorer', progress: 'writing Project Explorer', ext: PAGE_EXT, since: '2.0',
  argv: (db, out) => ['explorer', '--db', db, '--output', out], transform: preselectVsCode,
};

function failureText(result, kind) {
  const k = kind || EXPLORER_KIND;
  const reason = new RegExp('^(?:ERROR: )?' + k.verb + ': ([^\\r\\n]*)', 'm').exec(result.out);
  if (reason) return reason[1];
  if (result.code === 2 || (k !== EXPLORER_KIND && result.code === 3)) return 'this engine is too old for ' + k.title + '. Version ' + k.since + ' or later is needed.';
  return 'the engine ended with exit code ' + result.code + '. ' + result.out.trim();
}

// o: project, exe; run(argv, title) -> {code, out}; ask(text, buttons) -> the button or undefined; fail(text); open(file) -> false = refused
async function openExplorer(o) {
  const kind = o.kind || EXPLORER_KIND;
  const found = parseDb(await o.run(['resolve-dbs', '--project', o.project, '--json'], 'finding the index'), o.project);
  if (found.error) { o.fail(found.error); return; }
  const db = found.db;
  const name = path.basename(o.project);
  let update = false;
  if (!fs.existsSync(db)) {
    if (!await o.ask(name + ' has no index yet, so there is nothing to show. Building it can take some minutes.', ['Build index, then open'])) return;
    update = true;
  } else {
    const changed = changedFiles((await o.run(['sql', '--query', 'SELECT 1', '--db', db, '--json'], 'checking the index')).out);
    if (changed) {
      const choices = ['Update index, then open', 'Open anyway'];
      const pick = await o.ask('The index of ' + name + ' is old: ' + changed + (changed === 1 ? ' source file' : ' source files') +
        ' changed after it was built. The page would show the old state.', choices);
      if (!pick) return;
      update = pick === choices[0];
    }
  }
  if (update) {
    const r = await o.run(['index', '--project', o.project, '--db', db], 'updating the index of ' + name);
    if (r.code !== 0) { o.fail('the index of ' + name + ' could not be updated. ' + r.out.trim().slice(-500)); return; }
  }
  const page = path.join(path.dirname(db), path.parse(db).name + kind.ext);
  if (!isPageCurrent(page, db, o.exe)) {
    const tmp = page + '.tmp'; // a stopped run must not leave half a page that looks current
    const r = await o.run(kind.argv(db, tmp), kind.progress);
    if (r.code !== 0) { o.fail(failureText(r, kind)); return; }
    if (kind.captureOut) fs.writeFileSync(tmp, r.out, 'latin1');
    else if (kind.transform) fs.writeFileSync(tmp, kind.transform(fs.readFileSync(tmp, 'latin1')), 'latin1');
    fs.renameSync(tmp, page);
  }
  if (!await o.open(page)) o.fail('the browser did not open. The page is ' + page);
}

module.exports = { COMMAND, EXPLORER_KIND, projectFrom, parseDb, changedFiles, isPageCurrent, preselectVsCode, failureText, openExplorer };
