; Delphi 13: `X is not T` replaces `not (X is T)`.
; Matches a unary `not` whose operand is a parenthesised `is` test. Without the
; parentheses `not X is T` binds as `(not X) is T`, so only the parenthesised
; form is the idiom this rule rewrites.
; `X is not T` needs the name of a class: a class reference on the right (a variable,
; a parameter, a field, a property, `Box.ItemClass`) does not compile (E2010, E2012,
; E2015), although `X is Box.ItemClass` does. #may-name-type? lets only a name
; through that can be a type; the fix also needs an index that knows the class.
((exprUnary
  operator: (kNot)
  operand: (exprParens
    (exprBinary lhs: (_) @x operator: (kIs) rhs: (_) @t))) @warn
  (#may-name-type? @t))
