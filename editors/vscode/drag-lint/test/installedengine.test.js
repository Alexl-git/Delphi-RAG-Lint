'use strict';
const assert = require('assert');
const path = require('path');
const lib = require(path.join(__dirname, '..', 'lib', 'installedengine.js'));

const local = 'C:\\Users\\u\\AppData\\Local';
const marker = path.join(local, 'drag-lint', 'installed-engine');
const installed = 'D:\\apps\\drag-lint\\bin\\drag-lint.exe';
const files = (present, text) => ({
  exists: (p) => present.includes(p),
  read: (p) => (p === marker ? text : null),
});

// a configured source that is there always wins
assert.strictEqual(lib.engineSourcePath('X:\\mine\\drag-lint.exe', local, files(['X:\\mine\\drag-lint.exe', installed], installed)),
  'X:\\mine\\drag-lint.exe');
// source missing (every user who is not the developer): the engine the setup installed, BOM and newline ignored
assert.strictEqual(lib.engineSourcePath('X:\\gone\\drag-lint.exe', local, files([installed], '\uFEFF' + installed + '\r\n')), installed);
assert.strictEqual(lib.engineSourcePath('', local, files([installed], installed)), installed);
// no marker, or a marker naming a file that is gone: the configured text stays, so the error names it
assert.strictEqual(lib.engineSourcePath('X:\\gone\\drag-lint.exe', local, files([], null)), 'X:\\gone\\drag-lint.exe');
assert.strictEqual(lib.engineSourcePath('X:\\gone\\drag-lint.exe', local, files([], installed)), 'X:\\gone\\drag-lint.exe');
assert.strictEqual(lib.engineSourcePath('', '', files([installed], installed)), '');
console.log('installedengine: ok');
