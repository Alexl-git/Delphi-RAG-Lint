'use strict';
// "Fix with drag-lint" (dragLint.fixFinding) applies a REPAIR or says that there is none.
// It used to apply the first quick fix of the line. For a finding without an editor repair that
// was "Mark as reviewed: <rule>", which writes a dl:ok marker: the finding was hidden, not fixed.
// Pure helpers, no vscode import.

const REVIEW_TITLE = 'Mark as reviewed: '; // DRagLint.LSP.Completion.REVIEW_ACTION_TITLE
const DISABLE_COMMAND = 'drag-lint.disableRule';
const FIX_TITLE = 'Fix: ';
const FIX_ALL_TITLE = 'drag-lint: fix all ';

function isOurs(diagnostic) {
  return !!diagnostic && /^drag-lint/.test(String(diagnostic.source || ''));
}

// True for an action that changes the code to remove the finding. A review marker and
// "disable rule" only hide it; "fix all" is more than this finding; an action of another
// extension is not drag-lint's.
function isRepair(action) {
  if (!action || !action.edit) return false;
  const title = String(action.title || '');
  if (title.startsWith(REVIEW_TITLE) || title.startsWith(FIX_ALL_TITLE)) return false;
  if (action.command && action.command.command === DISABLE_COMMAND) return false;
  return title.startsWith(FIX_TITLE) || (action.diagnostics || []).some(isOurs);
}

// {apply: action} for the one repair to use, {choose: [actions]} when several are possible and
// none is recommended, {} when there is no repair.
function pickRepair(actions) {
  const repairs = (actions || []).filter(isRepair);
  if (repairs.length === 0) return {};
  const preferred = repairs.find((a) => a.isPreferred);
  if (preferred) return { apply: preferred };
  if (repairs.every((a) => a.title === repairs[0].title)) return { apply: repairs[0] };
  return { choose: repairs };
}

// What to say when nothing was applied; `diagnostics` = those of the line.
function nothingToFix(diagnostics) {
  const rules = (diagnostics || []).filter(isOurs)
    .map((d) => (d.code && typeof d.code === 'object' ? d.code.value : d.code)).filter(Boolean);
  if (rules.length === 0) return 'drag-lint: there is no finding of drag-lint on this line.';
  return 'drag-lint: there is no automatic repair in the editor for ' + Array.from(new Set(rules)).join(', ') +
    '. Nothing was changed.';
}

module.exports = { isRepair, pickRepair, nothingToFix };
