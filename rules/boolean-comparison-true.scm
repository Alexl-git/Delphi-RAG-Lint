; X = True / X = False / X <> True / X <> False: redundant boolean comparison.
; Use the boolean directly (or 'not X').
; 2.12: silent for a Variant: 'if V then' raises on Null and takes 100 for True, 'V = True' does neither.
((exprBinary
  lhs: (_) @value
  operator: [(kEq) (kNeq)]
  rhs: [(kTrue) (kFalse)])
  @warn
  (#not-variant? @value))
; 2.7 CLAIMS27-A: the literal on the left, 'True = X' (reported, no fix).
((exprBinary
  lhs: [(kTrue) (kFalse)]
  operator: [(kEq) (kNeq)]
  rhs: (_) @value)
  @warn
  (#not-variant? @value))
