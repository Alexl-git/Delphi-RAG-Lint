'use strict';
const assert = require('assert');
const path = require('path');
const pkg = require(path.join(__dirname, '..', 'package.json'));
const { shouldNotify, stampOfCopy } = require(path.join(__dirname, '..', 'lib', 'enginestale.js'));

// same build: silent
assert.strictEqual(shouldNotify('1:10', '1:10', ''), false);
// newer build deployed, never told: notify
assert.strictEqual(shouldNotify('1:10', '2:11', ''), true);
// already told about THAT build: silent (once per build)
assert.strictEqual(shouldNotify('1:10', '2:11', '2:11'), false);
// a still newer build: notify again
assert.strictEqual(shouldNotify('1:10', '3:12', '2:11'), true);
// unknown stamps never notify
assert.strictEqual(shouldNotify('', '2:11', ''), false);
assert.strictEqual(shouldNotify('1:10', '', ''), false);
// v158 RC-2: the RUNNING build is read from the copy the client actually runs
// (its per-build directory name), not from the source stamp at activation --
// a fallback to an older copy, or a refresh after activation, made the two differ.
assert.strictEqual(stampOfCopy(path.join('C:', 'g', 'engine', 'b1795934419673-123155902', 'drag-lint.exe')), '1795934419673:123155902');
assert.strictEqual(stampOfCopy(path.join('C:', 'g', 'engine', 'drag-lint.exe')), '');
assert.strictEqual(stampOfCopy(path.join('C:', 'g', 'engine', 'b17-1.tmp-4-5', 'drag-lint.exe')), '');
assert.strictEqual(stampOfCopy(''), '');
// a window that runs build A while B is deployed is told, whichever stamp it started from
assert.strictEqual(shouldNotify(stampOfCopy(path.join('x', 'b1-10', 'drag-lint.exe')), '2:11', ''), true);
// v158 RC-2: the notice ships ON (15 min). Off by default, a window open since
// 11/26 ran a 1.54.1 copy beside a deployed 1.57 with nothing on screen saying so.
const p = pkg.contributes.configuration.properties['dragLint.engineStaleNoticeMinutes'];
assert.strictEqual(p.type, 'number');
assert.strictEqual(p.default, 15);
console.log('enginestale.test.js: all assertions passed');
