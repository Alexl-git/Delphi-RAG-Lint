; 'X := X' assigns a variable to itself -- a no-op, and almost always a
; copy-paste error where the intended target or source was something else.
; Matches an assignment whose lhs and rhs are the same identifier.
((assignment
  lhs: (identifier) @l
  operator: (kAssign)
  rhs: (identifier) @r) @warn
  (#eq? @l @r)
  (#not-parent? @warn "for")
  (#declared-var? @l))
; 2.8: a bare name is a variable when the unit declares it so, or when it is spelled like a field. Any other name
; may be a property of the class, and 'RowCount := RowCount' runs its setter.
((assignment
  lhs: (identifier) @l
  operator: (kAssign)
  rhs: (identifier) @r) @warn
  (#eq? @l @r)
  (#not-declared-var? @l)
  (#match? @l "^(F[A-Z]|[Rr]esult$)"))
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
; 'FCount := Self.FCount' stays silent on purpose: inside 'with Source do' it copies a field from Self (all 24 such lines
; of the VCL are of that kind, 2.7 CLAIMS27-B).
