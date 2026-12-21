'use strict';
// "drag-lint: Show Communities" (lib\communities.js): the flow with a fake engine and a fake window. The shared page flow is
// tested in explorer.test.js; here: the engine line, the text file, the failure text, the command.
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const cm = require('../lib/communities');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dl-communities-'));
const project = path.join(dir, 'Shop.dproj');
const db = path.join(dir, '_D-RAG', 'Shop.sqlite');
const file = path.join(dir, '_D-RAG', 'Shop.communities.txt');
const exe = path.join(dir, 'drag-lint.exe');
fs.writeFileSync(project, '');
fs.writeFileSync(exe, '');
fs.mkdirSync(path.dirname(db));
fs.writeFileSync(db, 'x');
const old = new Date(Date.now() - 60000);
fs.utimesSync(db, old, old); fs.utimesSync(exe, old, old);

const TEXT = 'community 0: 3 units\r\n  A.One\r\n';

function flow(world) {
  const seen = { argv: [], errors: [], opened: [] };
  const run = async (argv) => {
    seen.argv.push(argv);
    if (argv[0] === 'resolve-dbs') return { code: 0, out: JSON.stringify({ db }) };
    if (argv[0] === 'sql') return { code: 0, out: JSON.stringify({ stale: false, stale_files: 0 }) };
    return world.fails || { code: 0, out: TEXT };
  };
  return cm.showCommunities({ project, exe, run, ask: async () => undefined,
    fail: (t) => seen.errors.push(t), open: async (f) => { seen.opened.push(f); return true; } }).then(() => seen);
}

(async () => {
  let s = await flow({});
  const verb = s.argv.find((a) => a[0] === 'communities');
  assert.deepStrictEqual(verb, ['communities', '--db', db], 'engine line');
  assert.deepStrictEqual(s.opened, [file], 'the text is opened');
  assert.strictEqual(fs.readFileSync(file, 'latin1'), TEXT, 'the text is kept as the engine wrote it');
  assert.ok(!fs.existsSync(file + '.tmp'), 'no temporary file is left');

  s = await flow({});
  assert.ok(!s.argv.some((a) => a[0] === 'communities'), 'a current answer is not asked again');

  const later = new Date(Date.now() + 60000);
  fs.utimesSync(db, later, later);
  s = await flow({ fails: { code: 3, out: 'Unknown command: communities' } });
  assert.match(s.errors[0], /too old for Communities.*2\.2/);
  assert.deepStrictEqual(s.opened, [], 'a failed run opens nothing');

  const pkg = require('../package.json');
  assert.ok(pkg.contributes.commands.some((c) => c.command === 'dragLint.showCommunities' && c.title === 'Show Communities'));
  assert.strictEqual(cm.COMMAND, 'dragLint.showCommunities');
  assert.ok(fs.readFileSync(path.join(__dirname, '..', 'extension.js'), 'utf8').includes("registerCommand('" + cm.COMMAND + "'"), 'registered');
  fs.rmSync(dir, { recursive: true, force: true });
  console.log('communities.test.js: all assertions passed');
})().catch((e) => { fs.rmSync(dir, { recursive: true, force: true }); console.error(e); process.exit(1); });
