; Delphi 13: `X is not T` replaces `not (X is T)`.
; Matches a unary `not` whose operand is a parenthesised `is` test. Without the
; parentheses `not X is T` binds as `(not X) is T`, so only the parenthesised
; form is the idiom this rule rewrites.
; `X is not T` needs a type identifier: a class-reference VARIABLE on the right
; (`const AClass: TClass`, a local `K: TClass`) gives E2015, so a right operand the
; source declares as a variable or parameter in an enclosing scope is skipped. A
; class-reference FIELD is not seen by #not-declared-var? (known gap).
((exprUnary
  operator: (kNot)
  operand: (exprParens
    (exprBinary lhs: (_) @x operator: (kIs) rhs: (_) @t))) @warn
  (#not-declared-var? @t))
