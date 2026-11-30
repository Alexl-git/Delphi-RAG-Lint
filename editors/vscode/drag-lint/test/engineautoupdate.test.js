'use strict';
const assert = require('assert');
const path = require('path');
const fs = require('fs');
const lib = require(path.join(__dirname, '..', 'lib', 'engineautoupdate.js'));

const MIN = 60 * 1000;
const base = { mode: 'auto', dirtyPascal: false, idleMs: 10 * MIN, idleMinutes: 5, holdSeconds: 0 };
const d = (o) => lib.shouldAutoSwap(Object.assign({}, base, o));

// all clear: swaps
assert.strictEqual(d({}), true);
// exactly at the idle threshold counts as idle
assert.strictEqual(d({ idleMs: 5 * MIN }), true);
// "notify" (the 1.58 behaviour) NEVER swaps, whatever else is true
assert.strictEqual(d({ mode: 'notify' }), false);
assert.strictEqual(d({ mode: undefined }), false);
assert.strictEqual(d({ mode: 'bogus' }), false);
// a dirty Pascal editor blocks
assert.strictEqual(d({ dirtyPascal: true }), false);
// not idle long enough blocks
assert.strictEqual(d({ idleMs: 5 * MIN - 1 }), false);
assert.strictEqual(d({ idleMs: 0 }), false);
// an active engine hold blocks
assert.strictEqual(d({ holdSeconds: 30 }), false);
// idle minutes: default 5 when unset/garbage, never below 1
assert.strictEqual(lib.idleMinutesOf(undefined), 5);
assert.strictEqual(lib.idleMinutesOf('x'), 5);
assert.strictEqual(lib.idleMinutesOf(0), 1);
assert.strictEqual(lib.idleMinutesOf(12), 12);
assert.strictEqual(d({ idleMinutes: undefined, idleMs: 4 * MIN }), false);
// extension.js wires it and package.json declares the settings
const ext = fs.readFileSync(path.join(__dirname, '..', 'extension.js'), 'utf8');
assert.ok(/require\('\.\/lib\/engineautoupdate'\)/.test(ext), 'extension.js requires the module');
assert.ok(/engineautoupdate\.shouldAutoSwap\(/.test(ext), 'extension.js calls shouldAutoSwap');
const pkg = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'package.json'), 'utf8'));
const props = pkg.contributes.configuration.properties;
assert.deepStrictEqual(props['dragLint.engineStaleAction'].enum, ['notify', 'auto']);
assert.strictEqual(props['dragLint.engineStaleAction'].default, 'notify');
assert.strictEqual(props['dragLint.engineUpdateIdleMinutes'].default, 5);
// v160 LSPVSC (RC2 nit): the "already notified" stamp is only advanced by a swap that worked,
// so a failed automatic swap is retried on the next tick instead of waiting for the next build.
assert.strictEqual(lib.nextNotified('old', 'new', true), 'new');
assert.strictEqual(lib.nextNotified('old', 'new', false), 'old');
assert.strictEqual(lib.nextNotified('', 'new', undefined), '');
assert.ok(/staleLastNotified = engineautoupdate\.nextNotified\(/.test(ext), 'extension.js advances the stamp only via nextNotified');
assert.ok(!/engineStaleAction=auto[\s\S]{0,400}staleLastNotified = now;\s*\n\s*log\(/.test(ext), 'auto path no longer sets the stamp before the swap');
assert.strictEqual(pkg.version, '1.6.15');console.log('engineautoupdate.test.js: all assertions passed');
