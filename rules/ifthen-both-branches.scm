; FPFIX25-9: in the 3-argument patterns (A, B, B2) a CONSTANT-LOOKING identifier branch is inert too: a
; prefixed enum / VCL constant (clGreen, mrOk, wrSignaled: 1-3 lowercase letters then a capital) or an
; ALL_CAPS constant. Evaluating those costs nothing (IfThen(B, clGreen, clYellow)). A parenless FUNCTION
; (Expensive, GetValue), a call, an index (A[0]), a member access and a dereference keep firing; the
; 2-argument form (C) and identical branches (D) are unchanged.
; SysUtils.IfThen evaluates ALL arguments before calling -- unlike if/then/else.
; Side-effecting expressions (function calls, DB reads) in either branch always execute.
; Replace with a real if/then/else when branches have side effects.
;
; Task 9b narrowing: does NOT fire when BOTH the then- and else-branch are
; provably inert literals (string/number/True/False/nil) -- a literal cannot
; have a side effect, so the rule's whole rationale is inapplicable there
; (YADF.Options.pas:850,879 -- both IfThen(bVal, 'true', 'false')). Deliberately
; conservative: a plain IDENTIFIER argument is still treated as non-inert and
; keeps firing, because Delphi allows a parenless call ('IfThen(B, X, Y)' could
; be reading two variables OR calling two parameterless functions) and this
; rule has no type information to tell those apart -- see
; docs/INBOX-parenless-constructor-call-is-member-access.md for the same
; ambiguity biting a different rule.
;
; O2 (1.45): with an index that has ref_types, an identifier argument whose reference the
; resolver typed as a variable (via decl: a var, const, parameter or typed local; via inline:
; an untyped inline var) is INERT too -- reading a variable has no side effect -- so
; IfThen(B, S1, S2) over two variables stays silent. A callee (via result), a field/property
; (via member: a property getter can run code), an unknown identifier and every run without the
; fact keep today's behaviour: #not-oracle-via? passes whenever the fact is missing.
;
; The tree-sitter query language has no way to negate a node's TYPE directly
; (only #eq?/#not-eq?/#match?/#not-match?/#any-of?/#not-any-of? on captured
; TEXT are supported -- see rules/README.md). The two patterns below combine
; positional captures of the 2nd/3rd call arguments with #match?/#not-match?
; regexes tested against each capture's OWN already-isolated text (not the
; whole argument-list text, which would be a fragile hand-rolled parse) to
; express "at least one branch is not a literal":
;   Pattern A -- the then-branch (@b1) is not a literal (regardless of @b2):
;                covers "both non-literal" and "only b1 non-literal".
;   Pattern B -- @b1 IS a literal but the else-branch (@b2) is not: the
;                remaining "only b2 non-literal" case. Requiring @b1 literal
;                here makes B disjoint from A by construction, so a call with
;                BOTH branches non-literal is reported once, not twice.
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs
      (_)
      (_) @b1
      (_) @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#not-match? @b1 "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil|(?-i:[a-z]{1,3}[A-Z][A-Za-z0-9_]*|[A-Z][A-Z0-9_]{2,}))$")
  (#not-oracle-via? @b1 "^(decl|inline)$")
  (#not-eq? @b1 @b2)
)

(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs
      (_)
      (_) @b1
      (_) @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#match?     @b1 "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil|(?-i:[a-z]{1,3}[A-Z][A-Za-z0-9_]*|[A-Z][A-Z0-9_]{2,}))$")
  (#not-match? @b2 "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil|(?-i:[a-z]{1,3}[A-Z][A-Za-z0-9_]*|[A-Z][A-Z0-9_]{2,}))$")
  (#not-oracle-via? @b2 "^(decl|inline)$")
  (#not-eq? @b1 @b2)
)

; Pattern B2 (O2) -- @b1 is a variable the index proved inert (so A skips it) and @b2 is not:
; the case A used to report. Without the fact #oracle-via? never passes and this pattern is dead,
; which leaves A exactly as it was.
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs
      (_)
      (_) @b1
      (_) @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#oracle-via? @b1 "^(decl|inline)$")
  (#not-match? @b2 "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil|(?-i:[a-z]{1,3}[A-Z][A-Za-z0-9_]*|[A-Z][A-Z0-9_]{2,}))$")
  (#not-oracle-via? @b2 "^(decl|inline)$")
  (#not-eq? @b1 @b2)
)

; Pattern C -- the 2-argument overload (StrUtils.IfThen's AFalse: string = ''
; default makes 'IfThen(B, Value)' valid, idiomatic Delphi -- this is NOT a
; malformed 3-arg call). Patterns A/B above cannot match it at all (both
; REQUIRE a 3rd child to exist, so a 2-child exprArgs has nothing for @b2 to
; bind to) -- which is exactly the bug a reviewer caught post-merge: the
; 2-arg shape was silently unreachable by any pattern, not suppressed as
; inert, so 'S := IfThen(Verbose, ExpensiveMessage);' -- a genuine
; unconditionally-evaluated side effect -- went undetected entirely.
;
; Getting "exactly 2 children, not 3" right needed proof, not assumption: the
; obvious tool is a trailing '.' anchor ("this capture is the parent's LAST
; child"), but empirically (`tree-sitter query` CLI against this compiled
; grammar, tree-sitter-cli 0.24.7) a trailing anchor does NOT constrain
; matches here -- '((declVar (identifier) @n .))' matched non-last
; identifiers in a multi-name 'var A, B, C: Integer' just as readily as a
; leading anchor's correctly-restricted match, so trailing anchors are not a
; reliable primitive in this grammar/toolchain and must not be reused
; elsewhere without re-proving them. (Leading '.' and the between-two-
; patterns '.' DO work, verified the same way -- used above in Patterns A/B's
; positional b1/b2 captures.)
;
; What DOES reliably work, verified the same way: tree-sitter's quantifier
; suffix on a child pattern. '(_)? @b2exists' captures a 3rd argument ONLY IF
; ONE IS PRESENT; when absent, @b2exists is simply not in the match's capture
; list at all, and TQueryRule.ResolveCaptureText (DRagLint.Lint.QueryRules.pas)
; returns '' for a capture index that is not present -- so '(#eq? @b2exists
; "")' is true exactly when there is no 3rd argument (a real AST node's text
; is never empty), and false whenever one exists. That makes Pattern C
; structurally disjoint from A/B: A/B fire only when a 3rd child EXISTS
; (bound to @b2), Pattern C fires only when it does NOT -- so a 2-arg and a
; 3-arg call can never both match, and there is no double-report to prove
; away here (verified directly: see tests/lint/ifthen-both-branches.pas).
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs
      . (_)
      . (_) @val
      (_)? @b2exists)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#eq? @b2exists "")
  (#not-match? @val "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil)$")
  (#not-oracle-via? @val "^(decl|inline)$")
)

; Pattern D -- identical then/else branches (autofix wave A1, 2026-10-27):
; IfThen(C, X, X) is X whatever C is. Disjoint from A/B by (#not-eq? @b1 @b2) there;
; the branch is not an inert literal (those stay silent, as above). The fix is risky:
; it drops the evaluation of C and of the second X.
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs
      (_)
      (_) @same
      (_) @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#eq? @same @b2)
  (#not-match? @same "(?i)^('.*'|-?[0-9]+(\\.[0-9]+)?|True|False|nil)$")
)
