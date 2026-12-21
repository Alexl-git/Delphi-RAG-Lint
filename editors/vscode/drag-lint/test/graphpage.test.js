'use strict';
// "drag-lint: Open Interactive Graph" (lib\graphpage.js): the flow with a fake engine and a fake window. The page flow itself is
// tested in explorer.test.js; here: the engine line, the page file, no VS Code link rewrite, the failure texts, the command.
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const gp = require('../lib/graphpage');
const ex = require('../lib/explorer');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dl-graphpage-'));
const project = path.join(dir, 'Shop.dproj');
const db = path.join(dir, '_D-RAG', 'Shop.sqlite');
const page = path.join(dir, '_D-RAG', 'Shop.graph.html');
const exe = path.join(dir, 'drag-lint.exe');
fs.writeFileSync(project, '');
fs.writeFileSync(exe, '');
fs.mkdirSync(path.dirname(db));
fs.writeFileSync(db, 'x');
const old = new Date(Date.now() - 60000);
fs.utimesSync(db, old, old); fs.utimesSync(exe, old, old);

const HTML = '<option value="vscode:x">a</option>';

function flow(world) {
  const seen = { argv: [], errors: [], opened: [] };
  const run = async (argv) => {
    seen.argv.push(argv);
    if (argv[0] === 'resolve-dbs') return { code: 0, out: JSON.stringify({ db }) };
    if (argv[0] === 'sql') return { code: 0, out: JSON.stringify({ stale: false, stale_files: 0 }) };
    if (world.fails) return world.fails;
    fs.writeFileSync(argv[argv.indexOf('--output') + 1], HTML);
    return { code: 0, out: '' };
  };
  return gp.openInteractiveGraph({ project, exe, run, ask: async () => undefined,
    fail: (t) => seen.errors.push(t), open: async (f) => { seen.opened.push(f); return true; } }).then(() => seen);
}

(async () => {
  let s = await flow({});
  const graph = s.argv.find((a) => a[0] === 'graph');
  assert.deepStrictEqual(graph.slice(0, 6), ['graph', '--db', db, '--format', 'html', '--interactive'], 'engine line');
  assert.strictEqual(graph[graph.indexOf('--output') + 1], page + '.tmp', 'written under a temporary name');
  assert.deepStrictEqual(s.opened, [page], 'opened in the browser');
  assert.strictEqual(fs.readFileSync(page, 'latin1'), HTML, 'the page is kept as the engine wrote it');
  assert.ok(!fs.existsSync(page + '.tmp'), 'no temporary file is left');
  assert.ok(!fs.existsSync(path.join(path.dirname(db), 'Shop.explorer.vscode.html')), 'not the Project Explorer file');

  s = await flow({});
  assert.ok(!s.argv.some((a) => a[0] === 'graph'), 'a current page is not written again');
  assert.deepStrictEqual(s.opened, [page]);

  const later = new Date(Date.now() + 60000);
  fs.utimesSync(db, later, later);
  s = await flow({ fails: { code: 2, out: 'graph: community 3 is too large: 900 units\r\nusage: drag-lint graph' } });
  assert.match(s.errors[0], /community 3 is too large: 900 units$/);
  assert.deepStrictEqual(s.opened, [], 'a failed run opens nothing');
  s = await flow({ fails: { code: 3, out: 'Unknown flag: --interactive' } });
  assert.match(s.errors[0], /too old for Interactive Graph.*2\.2/);

  assert.match(ex.failureText({ code: 2, out: 'Unknown command: explorer' }), /Project Explorer.*2\.0/, 'explorer text unchanged');

  const pkg = require('../package.json');
  assert.ok(pkg.contributes.commands.some((c) => c.command === gp.COMMAND && c.title === 'Open Interactive Graph'));
  assert.ok(fs.readFileSync(path.join(__dirname, '..', 'extension.js'), 'utf8').includes("registerCommand('" + gp.COMMAND + "'"), 'registered');
  fs.rmSync(dir, { recursive: true, force: true });
  console.log('graphpage.test.js: all assertions passed');
})().catch((e) => { fs.rmSync(dir, { recursive: true, force: true }); console.error(e); process.exit(1); });
