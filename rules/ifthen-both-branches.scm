; IfThen evaluates ALL arguments before the call -- unlike if/then/else. 2.8: reported only where that matters:
;   1. a branch CALLS a routine whose name says that it does something (LoadText(F), Query.Next(), InputBox(..)): it always runs;
;   2. the condition guards a branch: IfThen(Assigned(X), X.Name, ''), IfThen(Length(A) > 0, A[0], 0), IfThen(N <> 0, S / N, 0):
;      the guarded access runs although the condition is False, and fails. The turned forms too: IfThen(N = 0, 0, S div N), IfThen(0 = N, ..), IfThen(nil = X, '', X.Name).
; Reading a variable, a constant, a property or an element costs nothing that anyone would see: before 2.8 such a call was
; reported too, and none of the findings that were read was right.
; The three patterns exclude each other: @b1 acts; @b1 does not act and @b2 does; neither acts but the condition guards.
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs . (_) . (_) @b1)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#match? @b1 "\\b(Add|Append|Ask|Call|Clear|Close|Connect|Copy|Create|Delete|Download|Exec|Execute|Extract(?!File)|Fetch|Free|Inc|Dec|Insert|InputBox|Load|Log|Move|Next|Open|Pop|Post|Prompt|Push|Query|Read|Remove|Run|Save|Send|Show|Start|Stop|Update|Write)(Box|[A-Z][A-Za-z0-9_]*)?\\s*\\(")
  (#not-match? @b1 "^'[^']*'$")
)
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs . (_) . (_) @b1 . (_) @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#not-match? @b1 "\\b(Add|Append|Ask|Call|Clear|Close|Connect|Copy|Create|Delete|Download|Exec|Execute|Extract(?!File)|Fetch|Free|Inc|Dec|Insert|InputBox|Load|Log|Move|Next|Open|Pop|Post|Prompt|Push|Query|Read|Remove|Run|Save|Send|Show|Start|Stop|Update|Write)(Box|[A-Z][A-Za-z0-9_]*)?\\s*\\(")
  (#match? @b2 "\\b(Add|Append|Ask|Call|Clear|Close|Connect|Copy|Create|Delete|Download|Exec|Execute|Extract(?!File)|Fetch|Free|Inc|Dec|Insert|InputBox|Load|Log|Move|Next|Open|Pop|Post|Prompt|Push|Query|Read|Remove|Run|Save|Send|Show|Start|Stop|Update|Write)(Box|[A-Z][A-Za-z0-9_]*)?\\s*\\(")
  (#not-match? @b2 "^'[^']*'$")
  (#not-eq? @b1 @b2)
)
(
  (exprCall
    entity: [(identifier) (exprDot)] @fn
    args: (exprArgs . (_) . (_) @b1 (_)? @b2)) @warn
  (#match? @fn "^(?i)((System\\.)?(Math|StrUtils)\\.)?IfThen$")
  (#not-match? @b1 "\\b(Add|Append|Ask|Call|Clear|Close|Connect|Copy|Create|Delete|Download|Exec|Execute|Extract(?!File)|Fetch|Free|Inc|Dec|Insert|InputBox|Load|Log|Move|Next|Open|Pop|Post|Prompt|Push|Query|Read|Remove|Run|Save|Send|Show|Start|Stop|Update|Write)(Box|[A-Z][A-Za-z0-9_]*)?\\s*\\(")
  (#not-match? @b2 "\\b(Add|Append|Ask|Call|Clear|Close|Connect|Copy|Create|Delete|Download|Exec|Execute|Extract(?!File)|Fetch|Free|Inc|Dec|Insert|InputBox|Load|Log|Move|Next|Open|Pop|Post|Prompt|Push|Query|Read|Remove|Run|Save|Send|Show|Start|Stop|Update|Write)(Box|[A-Z][A-Za-z0-9_]*)?\\s*\\(")
  (#not-eq? @b1 @b2)
  (#match? @warn "(?is)^(?:(?:System\\.)?(?:Math|StrUtils)\\.)?IfThen\\s*\\([^,]*(\\bAssigned\\s*\\(\\s*([\\w.]+)\\s*\\)[^,]*,.*(?<![\\w.])\\2\\s*[.^\\[]|(?<![\\w.])([\\w.]+)\\s*(?:<>|=)\\s*nil\\b[^,]*,.*(?<![\\w.])\\3\\s*[.^\\[]|\\bLength\\s*\\(\\s*([\\w.]+)\\s*\\)[^,]*,.*(?<![\\w.])\\4\\s*\\[|(?<![\\w.])([A-Za-z]\\w*)\\s*(?:(?:>=?|<[=>]?)\\s*-?[0-9]+|=\\s*(?:0|-1)\\b)[^,]*,.*(?:\\[\\s*\\5\\s*\\]|(?:/|\\bdiv|\\bmod)\\s*\\5\\b)|\\bnil\\s*(?:<>|=)\\s*([\\w.]+)[^,]*,.*(?<![\\w.])\\6\\s*[.^\\[]|(?<![\\w.])(?:-?[0-9]+\\s*(?:>=?|<[=>]?)|(?:0|-1)\\s*=)\\s*([A-Za-z]\\w*)\\b(?!\\s*[.(\\[])[^,]*,.*(?:\\[\\s*\\7\\s*\\]|(?:/|\\bdiv|\\bmod)\\s*\\7\\b)|(?<![\\w.])([\\w.]+)\\.Count\\s*(?:>=?|<>|=)\\s*[0-9]+[^,]*,.*(?<![\\w.])\\8\\s*\\[)")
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
