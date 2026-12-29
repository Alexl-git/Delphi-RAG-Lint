'use strict';
// "Fix with drag-lint" never writes a review marker (lib\fixfinding.js). The titles and shapes are
// those the engine sends (DLTester area v313lsp checks them on the protocol).
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const ff = require(path.join(__dirname, '..', 'lib', 'fixfinding.js'));

const ours = [{ source: 'drag-lint', code: 'self-assignment' }];
const mark = { title: 'Mark as reviewed: self-assignment', edit: {}, diagnostics: ours };
const off = { title: 'drag-lint: disable self-assignment in this unit...', command: { command: 'drag-lint.disableRule' } };
const fix = { title: 'Fix: mixed-case-hex', edit: {} };
const all = { title: 'drag-lint: fix all mixed-case-hex in file', edit: {} };
const add = (unit, isPreferred) => ({ title: 'Add ' + unit + ' to uses', edit: {}, diagnostics: ours, isPreferred });

// the fault: only a marker and "disable" are offered -> nothing is applied
assert.deepStrictEqual(ff.pickRepair([mark, off]), {});
assert.deepStrictEqual(ff.pickRepair([]), {});
assert.deepStrictEqual(ff.pickRepair(undefined), {});
// an older engine lists the marker first
assert.strictEqual(ff.pickRepair([mark, off, all, fix]).apply, fix);
// "fix all" is more than the finding
assert.deepStrictEqual(ff.pickRepair([all, mark]), {});
// two places of one rule on the line: the first
assert.strictEqual(ff.pickRepair([fix, Object.assign({}, fix)]).apply, fix);
// several units have the name: the recommended one, else the user chooses
const recommended = add('System.Classes', true);
assert.strictEqual(ff.pickRepair([add('A', false), recommended]).apply, recommended);
assert.strictEqual(ff.pickRepair([mark, add('A', false), add('B', false)]).choose.length, 2);
// another extension's action is not drag-lint's
assert.deepStrictEqual(ff.pickRepair([{ title: 'Something', edit: {}, diagnostics: [{ source: 'other' }] }]), {});

assert.ok(/no automatic repair in the editor for self-assignment\. Nothing was changed/.test(ff.nothingToFix(ours)));
assert.ok(/no finding of drag-lint/.test(ff.nothingToFix([{ source: 'other', code: 'x' }])));

// the command uses it: no "apply the first quick fix" is left in the extension
const ext = fs.readFileSync(path.join(__dirname, '..', 'extension.js'), 'utf8');
assert.ok(!/kind: 'quickfix', apply: 'first'/.test(ext), 'extension.js applies the first quick fix');
assert.ok(/registerCommand\('dragLint\.fixFinding', fixFinding\)/.test(ext));

console.log('fixfinding.test.js: all assertions passed');
