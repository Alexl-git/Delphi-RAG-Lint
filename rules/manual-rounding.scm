; Trunc(X + 0.5) / Int(0.5 + X) / Floor(X + .5): hand-written half-up rounding (default OFF, FP M: half-up can be intended).
; Only a literal 0.5 / .5 as one operand of the sum that IS the whole argument fires.
((exprCall entity: (identifier) @fn args: (exprArgs . (exprBinary operator: (kAdd) rhs: (literalNumber) @h) .)) @warn
 (#match? @fn "^(?i)(Trunc|Int|Floor)$") (#match? @h "^0?\.5$"))
((exprCall entity: (identifier) @fn args: (exprArgs . (exprBinary lhs: (literalNumber) @h operator: (kAdd)) .)) @warn
 (#match? @fn "^(?i)(Trunc|Int|Floor)$") (#match? @h "^0?\.5$"))
