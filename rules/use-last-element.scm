; use-last-element (1.67 RC-F1, research row #62): `L[L.Count - 1]` read on a TList<T> / TObjectList<T> /
; TComponentList<T> / classic TList -> `L.Last` (same element, same exception class on an empty list:
; Last runs the same range check). The write position `L[L.Count - 1] := X` is silent (Last is a
; function), as are TStrings, dynamic arrays and receivers whose declared type is not PROVEN one of those
; lists, `L.Items[L.Count - 1]` (explicit-default-property-reference's line) and a different list in the
; index (`L[M.Count - 1]`).
((exprSubscript entity: (identifier) @l
   args: (exprArgs . (exprBinary lhs: (exprDot lhs: (identifier) @l2 rhs: (identifier) @cnt) operator: (kSub)
                                 rhs: (literalNumber) @one) .)) @warn
  (#match? @cnt "^(?i)Count$") (#match? @one "^1$") (#eq? @l @l2)
  (#not-parent? @warn "assignment" "lhs")
  (#declared-type? @l "^((System\\.Generics\\.Collections\\.)?T(Object|Component)?List<|(System\\.Classes\\.)?TList$)"))