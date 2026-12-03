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
// v165 LSP-B: a hold (or a stop-now stand-down) must also stop the RESPAWN. Up to 1.64 a
// server killed during a hold came back at once (closed() -> Restart), a restart command,
// a settings change or the activation itself started one inside a hold, and the proxy's
// stand-down had no way to say "do not respawn me".
assert.strictEqual(lib.STAND_DOWN_METHOD, 'draglint/standDown');
assert.ok(lib.STAND_DOWN_QUIET_MS >= 30000, 'a stood-down server stays down at least 30 s');
// closed(): held or stood down -> stay down; otherwise the normal restart budget decides
assert.strictEqual(lib.closeDecision(120, false), 'stay-down');
assert.strictEqual(lib.closeDecision(0, true), 'stay-down');
assert.strictEqual(lib.closeDecision(0, false), 'restart');
// may the server (re)start now? not while held, not inside the stand-down quiet period
assert.strictEqual(lib.mayStart(0, 1000, 0), true);
assert.strictEqual(lib.mayStart(5, 1000, 0), false);
assert.strictEqual(lib.mayStart(0, 1000, 2000), false);
assert.strictEqual(lib.mayStart(0, 2000, 2000), true);
// extension.js wires them
assert.ok(/closeDecision\(/.test(ext), 'closed() consults closeDecision');
assert.ok(/onNotification\(enginehold\.STAND_DOWN_METHOD/.test(ext), 'the client listens for the stand-down notification');
assert.ok(/async function restartServer\([^)]*\)\s*\{[\s\S]{0,600}?mayStart\(/.test(ext), 'restartServer is gated by mayStart');
assert.ok(/function activate\([\s\S]*?mayStart\([\s\S]*?makeClient\(exe\)/.test(ext), 'activation does not start a server inside a hold');
console.log('enginehold.test.js: all assertions passed');
