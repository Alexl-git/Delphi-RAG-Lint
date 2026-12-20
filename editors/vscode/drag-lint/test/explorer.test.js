'use strict';
// "drag-lint: Open Project Explorer" (lib\explorer.js): the whole flow with a fake engine and a fake window.
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const ex = require('../lib/explorer');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dl-explorer-'));
const project = path.join(dir, 'Shop.dproj');
const db = path.join(dir, '_D-RAG', 'Shop.sqlite');
const page = path.join(dir, '_D-RAG', 'Shop.explorer.vscode.html');
const exe = path.join(dir, 'drag-lint.exe');
fs.writeFileSync(project, '');
fs.writeFileSync(exe, '');
fs.mkdirSync(path.dirname(db));

const HTML = '<select><option value="draglint://open?file={file}">RAD Studio</option><option value="vscode://file/{file}:{line}">VS Code</option></select>';

// world: what the engine answers and which button the user presses
function flow(world) {
  const seen = { argv: [], asked: [], errors: [], opened: [] };
  const run = async (argv) => {
    seen.argv.push(argv[0]);
    if (argv[0] === 'resolve-dbs') return world.resolve || { code: 0, out: JSON.stringify({ db }) };
    if (argv[0] === 'sql') return { code: 0, out: JSON.stringify({ stale: !!world.changed, stale_files: world.changed || 0 }) };
    if (argv[0] === 'index') { if (!world.indexFails) fs.writeFileSync(db, 'x'); return world.indexFails || { code: 0, out: '' }; }
    if (world.explorerFails) return world.explorerFails;
    fs.writeFileSync(argv[argv.indexOf('--output') + 1], HTML);
    return { code: 0, out: 'explorer: 8 units' };
  };
  return ex.openExplorer({ project, exe, run, ask: async (text, buttons) => { seen.asked.push(text); return world.press === undefined ? undefined : buttons[world.press]; },
    fail: (text) => seen.errors.push(text), open: async (file) => { seen.opened.push(file); return world.opens !== false; } }).then(() => seen);
}

(async () => {
  let s = await flow({});
  assert.match(s.asked[0], /no index/i, 'missing index: said so');
  assert.deepStrictEqual([s.argv, s.opened], [['resolve-dbs'], []], 'missing index, dismissed: nothing runs');

  s = await flow({ press: 0, indexFails: { code: 1, out: 'ERROR: no compiler settings' } });
  assert.match(s.errors[0], /no compiler settings/);
  assert.deepStrictEqual(s.opened, []);

  s = await flow({ press: 0 });
  assert.deepStrictEqual(s.argv, ['resolve-dbs', 'index', 'explorer'], 'missing index, build: index, then page');
  assert.deepStrictEqual(s.opened, [page]);
  assert.ok(fs.readFileSync(page, 'latin1').includes('<option selected value="vscode://file/'), 'VS Code links are chosen');
  assert.ok(!fs.readdirSync(path.dirname(db)).some((f) => f.endsWith('.tmp')), 'no temporary file is left');

  const old = new Date(Date.now() - 60000);
  fs.utimesSync(db, old, old); fs.utimesSync(exe, old, old);
  s = await flow({});
  assert.deepStrictEqual([s.argv, s.opened], [['resolve-dbs', 'sql'], [page]], 'current page: opened as it is, no question');
  assert.deepStrictEqual(s.asked, []);

  s = await flow({ changed: 3 });
  assert.match(s.asked[0], /3 source files/);
  assert.deepStrictEqual(s.opened, [], 'old index, dismissed: nothing opens');
  s = await flow({ changed: 1, press: 1 });
  assert.match(s.asked[0], /1 source file /);
  assert.deepStrictEqual([s.argv, s.opened], [['resolve-dbs', 'sql'], [page]], 'old index, open anyway');
  s = await flow({ changed: 1, press: 0 });
  assert.deepStrictEqual(s.argv, ['resolve-dbs', 'sql', 'index', 'explorer'], 'old index, update');

  const later = new Date(Date.now() + 60000);
  fs.utimesSync(db, later, later);
  s = await flow({ explorerFails: { code: 2, out: 'explorer: no own units: x\r\nusage: drag-lint explorer' } });
  assert.match(s.errors[0], /no own units: x$/);
  assert.deepStrictEqual(s.opened, [], 'a failed run never opens the page before it');
  s = await flow({ explorerFails: { code: 2, out: 'Unknown command: explorer' } });
  assert.match(s.errors[0], /too old/);
  s = await flow({ opens: false });
  assert.ok(s.errors[0].includes(page), 'browser refused: the message names the file');

  s = await flow({ resolve: { code: 2, out: 'ERROR: no manifest section includes ' + project } });
  assert.deepStrictEqual(s.opened, [page], 'project outside the manifest: its _D-RAG index');
  s = await flow({ resolve: { code: 2, out: 'ERROR: two sections claim it' } });
  assert.match(s.errors[0], /two sections claim it/);

  assert.strictEqual(ex.projectFrom('', 'C:\\a\\App.dpr'), 'C:\\a\\App.dpr');
  assert.strictEqual(ex.projectFrom('C:\\a\\x.sqlite', ''), '');
  assert.strictEqual(ex.preselectVsCode('<p>no choice</p>'), '<p>no choice</p>');

  const pkg = require('../package.json');
  assert.ok(pkg.contributes.commands.some((c) => c.command === ex.COMMAND && c.title === 'Open Project Explorer'));
  fs.rmSync(dir, { recursive: true, force: true });
  console.log('explorer.test.js: all assertions passed');
})().catch((e) => { fs.rmSync(dir, { recursive: true, force: true }); console.error(e); process.exit(1); });
