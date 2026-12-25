; X = True / X = False / X <> True / X <> False: redundant boolean comparison.
; Use the boolean directly (or 'not X').
((exprBinary
  operator: [(kEq) (kNeq)]
  rhs: [(kTrue) (kFalse)])
  @warn)
; 2.7 CLAIMS27-A: the literal on the left, 'True = X' (reported, no fix).
((exprBinary
  lhs: [(kTrue) (kFalse)]
  operator: [(kEq) (kNeq)])
  @warn)
