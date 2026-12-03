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

// v165 LSP-B: the hold has to stop the RESPAWN too, not only the running server. Up
// to 1.64 a server killed inside a hold came straight back (closed() -> Restart) and
// a restart command, a settings change or the activation started one inside a hold.
// `stop-now` reaches `lsp --proxy` since 1.65; the proxy sends this notification
// right before it exits, so the exit is a planned one.
const STAND_DOWN_METHOD = 'draglint/standDown';
// After a stand-down with no hold in place the server stays down this long, so the
// caller (stage-engine.ps1, a re-parse) gets its window even if it set no hold.
const STAND_DOWN_QUIET_MS = 60000;

/**
 * What the client's closed() handler does when the server process ended.
 * @param {number} holdLeft seconds the engine hold has left (secondsLeft)
 * @param {boolean} stoodDown the server announced STAND_DOWN_METHOD before it ended
 * @returns {'stay-down'|'restart'} 'stay-down' = no respawn (the hold watch starts it later);
 *   'restart' = the normal restart budget decides
 */
function closeDecision(holdLeft, stoodDown) {
  return holdLeft > 0 || stoodDown ? 'stay-down' : 'restart';
}

/**
 * @param {number} holdLeft seconds the engine hold has left
 * @param {number} nowMs current time, ms
 * @param {number} quietUntilMs end of the stand-down quiet period, ms (0 = none)
 * @returns {boolean} true when a language server may be started now
 */
function mayStart(holdLeft, nowMs, quietUntilMs) {
  return !(holdLeft > 0) && nowMs >= (quietUntilMs || 0);
}

module.exports = { holdFilePath, secondsLeft, HOLD_MAX_SECONDS, STAND_DOWN_METHOD, STAND_DOWN_QUIET_MS, closeDecision, mayStart };
