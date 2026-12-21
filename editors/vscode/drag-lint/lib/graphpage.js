'use strict';
// "drag-lint: Open Interactive Graph" (2.2): the project's units as one clickable page, written by the engine's
// graph --format html --interactive and opened in the default browser. The flow is lib\explorer.js with this kind.
const explorer = require('./explorer');

const COMMAND = 'dragLint.openInteractiveGraph';
const KIND = {
  verb: 'graph', title: 'Interactive Graph', progress: 'writing the interactive graph', ext: '.graph.html', since: '2.2',
  argv: (db, out) => ['graph', '--db', db, '--format', 'html', '--interactive', '--output', out], transform: null,
};

// o: as explorer.openExplorer (project, exe, run, ask, fail, open)
function openInteractiveGraph(o) { return explorer.openExplorer(Object.assign({}, o, { kind: KIND })); }

module.exports = { COMMAND, KIND, openInteractiveGraph };
