'use strict';
const assert = require('assert');
const path = require('path');
const fs = require('fs');
const lib = require(path.join(__dirname, '..', 'lib', 'enginehold.js'));

// the sentinel lives where DRagLint.Core.EngineHold writes it
assert.strictEqual(lib.holdFilePath('C:\\Users\\u\\AppData\\Local'), path.join('C:\\Users\\u\\AppData\\Local', 'drag-lint', 'engine-hold'));
assert.strictEqual(lib.holdFilePath(''), '');
// a deadline in the future: held for the difference
assert.strictEqual(lib.secondsLeft('1000900', 1000000), 900);
assert.strictEqual(lib.secondsLeft('1000900\r\n', 1000000), 900);
// fails OPEN: missing, empty, garbage, expired, beyond the 3600 s cap
assert.strictEqual(lib.secondsLeft(null, 1000000), 0);
assert.strictEqual(lib.secondsLeft('', 1000000), 0);
assert.strictEqual(lib.secondsLeft('soon', 1000000), 0);
assert.strictEqual(lib.secondsLeft('999999', 1000000), 0);
assert.strictEqual(lib.secondsLeft('1000000', 1000000), 0);
assert.strictEqual(lib.secondsLeft(String(1000000 + 3601), 1000000), 0);
// extension.js wires it: the hold watcher stops the client and restarts it after
const ext = fs.readFileSync(path.join(__dirname, '..', 'extension.js'), 'utf8');
assert.ok(/require\('\.\/lib\/enginehold'\)/.test(ext), 'extension.js requires lib/enginehold');
assert.ok(/function startHoldWatch\(/.test(ext), 'extension.js has startHoldWatch');
console.log('enginehold.test.js: all assertions passed');
