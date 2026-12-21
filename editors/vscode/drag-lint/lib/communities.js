'use strict';
// "drag-lint: Show Communities" (2.2): the groups of units that use each other, as the text the engine's communities verb
// answers, kept beside the index and opened as a text document. The flow is lib\explorer.js with this kind (captureOut:
// the answer is the engine's stdout, not a file it writes).
const explorer = require('./explorer');

const COMMAND = 'dragLint.showCommunities';
const KIND = {
  verb: 'communities', title: 'Communities', progress: 'finding the communities', ext: '.communities.txt', since: '2.2',
  argv: (db) => ['communities', '--db', db], captureOut: true, transform: null,
};

// o: as explorer.openExplorer (project, exe, run, ask, fail, open)
function showCommunities(o) { return explorer.openExplorer(Object.assign({}, o, { kind: KIND })); }

module.exports = { COMMAND, KIND, showCommunities };
