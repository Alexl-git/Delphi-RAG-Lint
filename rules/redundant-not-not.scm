; 'not not X' is a redundant double negation -- just use X.
((exprUnary
  operator: (kNot)
  operand: (exprUnary operator: (kNot))) @warn)
; 2.10: with brackets around the inner one: not (not A)
((exprUnary
  operator: (kNot)
  operand: (exprParens . (exprUnary operator: (kNot)) .)) @warn)
