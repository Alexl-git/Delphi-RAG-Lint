; Both operands are the same stored value (X = X, X < X, X - X, X div X, X and X): the
; result is constant or the operand itself, so this is almost always a typo where one
; side should have been a different name.
; #reads-storage? (2.7): only a local, a parameter, a variable or field of the unit, or a
; coordinate (R.Left - R.Left). A function or a property may give two values, so
; ReadByte - ReadByte is left alone. = and <> on a floating-point value test for NaN.
((exprBinary
  lhs: [(identifier) (exprDot)] @l
  operator: [(kEq) (kNeq)]
  rhs: [(identifier) (exprDot)] @r) @warn
  (#eq? @l @r)
  (#reads-storage? @l "no-float"))

((exprBinary
  lhs: [(identifier) (exprDot)] @l
  operator: [(kLt) (kGt) (kLte) (kGte) (kSub) (kDiv) (kFdiv) (kMod) (kAnd) (kOr) (kXor)]
  rhs: [(identifier) (exprDot)] @r) @warn
  (#eq? @l @r)
  (#reads-storage? @l))
