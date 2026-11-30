'use strict';

// v159 RC2 (owner answer Q158-RC-1, option c): opt-in automatic engine-copy swap.
//
// DEC-14 says a live language server is never swapped underneath the user; the
// default (`dragLint.engineStaleAction` = "notify") keeps that. With "auto" the
// window may run "Update Engine Copy Now" by itself, but ONLY when it is safe:
// no Pascal editor has unsaved changes, the window has been idle for N minutes
// (`dragLint.engineUpdateIdleMinutes`), and no engine hold is active. This
// relaxes DEC-14 on opt-in only. Pure decision; extension.js owns the clocks.

const DEFAULT_IDLE_MINUTES = 5;

/**
 * @param {*} v raw `dragLint.engineUpdateIdleMinutes` value
 * @returns {number} idle minutes: default 5 for a missing/non-numeric value, never below 1
 */
function idleMinutesOf(v) {
  const n = Number(v);
  if (v === undefined || v === null || v === '' || !isFinite(n)) return DEFAULT_IDLE_MINUTES;
  return Math.max(1, n);
}

/**
 * @param {{mode: string, dirtyPascal: boolean, idleMs: number, idleMinutes: *, holdSeconds: number}} s
 *   mode = 'notify' | 'auto'; dirtyPascal = some Pascal editor has unsaved changes;
 *   idleMs = ms since the last user activity in this window; holdSeconds = engine hold seconds left
 * @returns {boolean} true when the extension may swap the engine copy now
 */
function shouldAutoSwap(s) {
  if (!s || s.mode !== 'auto') return false;
  if (s.dirtyPascal) return false;
  if (s.holdSeconds > 0) return false;
  return s.idleMs >= idleMinutesOf(s.idleMinutes) * 60 * 1000;
}

/**
 * v160 LSPVSC (RC2 nit): the stamp a stale notice / auto swap was last attempted for.
 * Advanced only when the swap succeeded, so a failed automatic swap is retried on the next tick.
 * @param {string} prev current last-notified stamp
 * @param {string} now the deployed build's stamp the swap was attempted for
 * @param {*} ok truthy when the engine copy was refreshed or already current
 * @returns {string} the new last-notified stamp
 */
function nextNotified(prev, now, ok) {
  return ok ? now : prev;
}

module.exports = { shouldAutoSwap, idleMinutesOf, nextNotified };
