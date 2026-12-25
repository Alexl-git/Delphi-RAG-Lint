; 'X := X' assigns a variable to itself -- a no-op, and almost always a
; copy-paste error where the intended target or source was something else.
; Matches an assignment whose lhs and rhs are the same identifier.
((assignment
  lhs: (identifier) @l
  operator: (kAssign)
  rhs: (identifier) @r) @warn
  (#eq? @l @r))
; 2.7 CLAIMS27-A: an array element, 'A[I] := A[I]', and a field, 'P.FCount := P.FCount'. A property is left
; alone: assigning it to itself runs its setter, which can be the point ('Edit1.Text := Edit1.Text').
((assignment
  lhs: (exprSubscript entity: (identifier)) @l
  operator: (kAssign)
  rhs: (exprSubscript) @r) @warn
  (#eq? @l @r)
  (#not-match? @l "[(]"))
((assignment
  lhs: (exprDot rhs: (identifier) @m) @l
  operator: (kAssign)
  rhs: (exprDot) @r) @warn
  (#eq? @l @r)
  (#match? @m "^F[A-Z]")
  (#not-match? @l "[(]"))
