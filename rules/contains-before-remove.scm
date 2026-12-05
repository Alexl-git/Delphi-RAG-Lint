; contains-before-remove (1.67 RC-F1, research row #36): `if D.ContainsKey(K) then D.Remove(K)` on a
; TDictionary / TObjectDictionary. Remove is already a no-op for a missing key, so the test only costs a
; second hash lookup. The then-branch is the bare call or a begin..end holding exactly that one call; an
; else branch, a second statement, a different receiver or key text, `if not ...`, a receiver whose
; declared type is not PROVEN a TDictionary / TObjectDictionary (a custom class's Remove may raise) and a
; receiver the index types as a function result (`GetDict.ContainsKey(K)`) stay silent.
; The fix is bound ONLY when evaluating the key once instead of twice cannot matter: the key is a literal,
; or an identifier declared as a variable / parameter / field (declared-type?) that the index does not
; type as a function result, constructor or cast (oracle-via?). Any other key -- a parameterless function
; (`NextKey`), a call, a member access, an operator -- may have side effects that ran twice before the fix
; and once after it: it still reports, captured as @nofix, with no edit.
; Bare call (S): @call = the STATEMENT, which carries its own `;` (the `;` sits inside the `if` node) ->
; replaced by "{call}". begin..end (B): the `if` node ends after the `;` that follows `end` when there is one
; (the block absorbs it), so @call2 = the exprCall -> replaced by "{call2};" (before an `end` / `until`
; without a `;` the added `;` is an empty statement).
; ---- key = literal: fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . [(literalString) (literalNumber) (literalChar) (kTrue) (kFalse) (kNil)] @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @call) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . [(literalString) (literalNumber) (literalChar) (kTrue) (kFalse) (kNil)] @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @call2) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$"))

; ---- key = a declared variable / parameter / field, not a call: fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @call) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#declared-type? @k1 ".") (#not-oracle-via? @k1 "^(result|ctor|cast)$")
)
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @call2) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#declared-type? @k1 ".") (#not-oracle-via? @k1 "^(result|ctor|cast)$")
)

; ---- key = an identifier with no visible declaration (a property, a global of another unit): report, no fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @nofix) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#not-declared-type? @k1 ".")
)
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @nofix) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#not-declared-type? @k1 ".")
)

; ---- key = an identifier the index types as a function result / constructor / cast (`NextKey`): report, no fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @nofix) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#declared-type? @k1 ".") (#oracle-via? @k1 "^(result|ctor|cast)$")
)
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . (identifier) @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @nofix) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$")  (#declared-type? @k1 ".") (#oracle-via? @k1 "^(result|ctor|cast)$")
)

; ---- key = any other expression (call, member access, operator ...): report, no fix ----
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . [(exprBinary) (exprBrackets) (exprCall) (exprDot) (exprIf) (exprParens) (exprSubscript) (exprTpl) (exprUnary) (inherited) (lambda)] @k1 .))
     then: (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .))) @nofix) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$"))
((if condition: (exprCall entity: (exprDot lhs: (_) @d1 rhs: (identifier) @ck) args: (exprArgs . [(exprBinary) (exprBrackets) (exprCall) (exprDot) (exprIf) (exprParens) (exprSubscript) (exprTpl) (exprUnary) (inherited) (lambda)] @k1 .))
     then: (block (kBegin) . (statement (exprCall entity: (exprDot lhs: (_) @d2 rhs: (identifier) @rm) args: (exprArgs . (_) @k2 .)) @nofix) . (kEnd))) @warn
  (#match? @ck "^(?i)ContainsKey$") (#match? @rm "^(?i)Remove$") (#eq? @d1 @d2) (#eq? @k1 @k2)
  (#declared-type? @d1 "^(System\\.Generics\\.Collections\\.)?T(Object)?Dictionary<")
  (#not-oracle-via? @d1 "^(result|ctor|cast)$"))
