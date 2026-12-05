; contains-before-remove (1.67 RC-F1, research row #36): `if D.ContainsKey(K) then D.Remove(K)` on a
; TDictionary / TObjectDictionary. Remove is already a no-op for a missing key, so the test only costs a
; second hash lookup. The then-branch is the bare call or a begin..end holding exactly that one call; an
; else branch, a second statement, a different receiver or key text, `if not ...` and a receiver whose
; declared type is not PROVEN a TDictionary / TObjectDictionary (a custom class's Remove may raise) stay
; silent.
; The fix (`when_capture: call`) is bound ONLY when re-evaluating the receiver and the key cannot matter:
; the key is a literal or an identifier declared as a variable / parameter (declared-type?). A key that is
; a call, a member access or any other expression (it may have side effects that ran twice before the
; fix and once after it) still reports, captured as @nofix, with no edit.
; P1 bare call: @call = the STATEMENT (it carries the `;`, which sits inside the `if` node).
; P2 begin..end: @call = the exprCall (the `;` after `end` belongs to the outer statement list).

; ---- key = literal: fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck)
                          args: (exprArgs . [(literalString) (literalNumber) (literalChar) (kTrue) (kFalse) (kNil)] @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @call) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck)
                          args: (exprArgs . [(literalString) (literalNumber) (literalChar) (kTrue) (kFalse) (kNil)] @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @call) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))

; ---- key = a declared variable / parameter: fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @call) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @k1 ".")
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @call) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @k1 ".")
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))

; ---- key = an identifier with no visible declaration (a function, a property): report, no fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @nofix) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#not-declared-type? @k1 ".")
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @nofix) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#not-declared-type? @k1 ".")
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))

; ---- key = any other expression (call, member access, operator ...): report, no fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck)
                          args: (exprArgs . [(exprBinary) (exprBrackets) (exprCall) (exprDot) (exprIf) (exprParens) (exprSubscript) (exprTpl) (exprUnary) (inherited) (lambda)] @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @nofix) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck)
                          args: (exprArgs . [(exprBinary) (exprBrackets) (exprCall) (exprDot) (exprIf) (exprParens) (exprSubscript) (exprTpl) (exprUnary) (inherited) (lambda)] @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @nofix) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<"))