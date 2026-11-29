'use strict';

// v158 RC-4: honour the ENGINE HOLD (`drag-lint ide-release`), which until now
// only the Delphi IDE plugin read. The sentinel is
// %LOCALAPPDATA%\drag-lint\engine-hold holding one ASCII number: the UTC epoch
// second the hold ends (DRagLint.Core.EngineHold). tools\reparse-libraries.ps1
// -Fresh sets it before it moves the library files aside; a VS Code language
// server held them open through the Restart Manager on 2026-11-29 and the move
// was refused.
//
// Fails OPEN, exactly like the Pascal reader: a missing, empty, unparseable or
// expired sentinel means NOT held. A corrupt file must never mute the editor.

const path = require('path');

const HOLD_MAX_SECONDS = 3600; // ENGINE_HOLD_MAX_SECONDS: a deadline further out is not trusted

/**
 * @param {string} env value of LOCALAPPDATA ('' = unknown)
 * @returns {string} the sentinel path, or '' when it cannot be named
 */
function holdFilePath(env) {
  return env ? path.join(env, 'drag-lint', 'engine-hold') : '';
}

/**
 * @param {string|null} raw sentinel content (null = no file)
 * @param {number} nowSec current UTC epoch seconds
 * @returns {number} seconds the hold has left; 0 = not held
 */
function secondsLeft(raw, nowSec) {
  if (raw === null || raw === undefined) return 0;
  const t = String(raw).trim();
  if (!/^\d+$/.test(t)) return 0;
  const left = Number(t) - Math.floor(nowSec);
  if (!(left > 0) || left > HOLD_MAX_SECONDS) return 0;
  return left;
}

module.exports = { holdFilePath, secondsLeft, HOLD_MAX_SECONDS };
