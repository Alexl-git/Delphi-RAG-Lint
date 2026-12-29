; 'not A = B' parses as '(not A) = B' -- almost always a bug; the evident intent is
; 'not (A = B)' (the autofix, tagged risky: it changes the value).
; 2.12: silent for a Boolean: 'not Checked = Wanted' has the same value either way.
((exprBinary
  lhs: (exprUnary operator: (kNot) operand: (_) @a)
  operator: [(kEq) (kNeq) (kLt) (kGt)] @op
  rhs: (_) @b) @warn
  (#not-boolean? @a))
