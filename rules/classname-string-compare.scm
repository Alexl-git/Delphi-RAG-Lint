; Comparing '.ClassName' to a string literal (X.ClassName = 'TFoo') is fragile:
; it breaks on rename/refactor and ignores inheritance. Use 'X is TFoo' or
; 'X.InheritsFrom(TFoo)' instead.
((exprBinary
  lhs: (exprDot rhs: (identifier) @prop)
  operator: [(kEq) (kNeq)]
  rhs: (literalString) @lit) @warn
  (#eq? @prop "ClassName")
  (#not-eq? @lit "''"))
; v151 WID-SCM: ClassNameIs('TFoo'), a bare ClassName (inside the class), and the
; 2.8: a comparison with '' tests presence, and a parameter or variable called ClassName is no class.
; literal on the left ('TFoo' = X.ClassName).
((exprCall
  entity: (exprDot rhs: (identifier) @prop)
  args: (exprArgs . (literalString))) @warn
  (#eq? @prop "ClassNameIs"))
((exprBinary
  lhs: (identifier) @prop
  operator: [(kEq) (kNeq)]
  rhs: (literalString) @lit) @warn
  (#eq? @prop "ClassName")
  (#not-eq? @lit "''")
  (#not-declared-var? @prop))
((exprBinary
  lhs: (literalString) @lit
  operator: [(kEq) (kNeq)]
  rhs: (exprDot rhs: (identifier) @prop)) @warn
  (#eq? @prop "ClassName")
  (#not-eq? @lit "''"))
