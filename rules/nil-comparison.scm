; 'X = nil' / 'X <> nil' work, but 'Assigned(X)' / 'not Assigned(X)' read better
; and are the Delphi idiom (and correct for procedure-of-object references where
; '<> nil' can be subtly wrong). Matches a binary '=' or '<>' against the nil literal.
; 2.7 FPHARV27-B: silent when X is a dynamic array -- there '= nil' is the emptiness test, and
; Assigned says nothing more. The type comes from the declaration in scope or from the index;
; an operand of unknown type is still reported.
((exprBinary
  lhs: (_) @operand
  operator: [(kEq) (kNeq)]
  rhs: (kNil)) @warn
  (#not-dynamic-array? @operand))
