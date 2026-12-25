'use strict';
// Which deployed engine to mirror from. dragLint.engineSource wins while it exists; on a machine
// installed by drag-lint-setup the setup writes the engine's path (one line, UTF-8) into
// %LOCALAPPDATA%\drag-lint\installed-engine, which is used when the configured source is not there.
const fs = require('fs');
const path = require('path');

const disk = {
  exists: (p) => fs.existsSync(p),
  read: (p) => { try { return fs.readFileSync(p, 'utf8'); } catch (e) { return null; } },
};

/**
 * @param {string} configured value of dragLint.engineSource, trimmed
 * @param {string} localAppData value of LOCALAPPDATA ('' = unknown)
 * @returns {string} the engine to use; the configured text when neither is there
 */
function engineSourcePath(configured, localAppData, files = disk) {
  if (configured && files.exists(configured)) return configured;
  if (!localAppData) return configured;
  const text = files.read(path.join(localAppData, 'drag-lint', 'installed-engine'));
  const installed = (text || '').replace(/^\uFEFF/, '').trim();
  return installed && files.exists(installed) ? installed : configured;
}

module.exports = { engineSourcePath };
