; Trunc(X + 0.5) / Int(0.5 + X): hand-written half-up rounding (default OFF, FP M: half-up can be intended).
; Only a literal 0.5 / .5 as one operand of the sum that IS the whole argument fires.
; FP-F3 (1.67): only the truncating functions misround a negative X (Trunc / Int round toward zero);
; Floor(X + 0.5) is half-up for negative X too and no longer fires. A sum whose other operand is
; provably non-negative -- Abs / Sqr / Sqrt / Length of something, optionally times a numeric literal --
; cannot misround either (MEASURE-ON: 2/2 FP, floor(abs(x) * 16.0 + 0.5)).
((exprCall entity: (identifier) @fn args: (exprArgs . (exprBinary lhs: (_) @x operator: (kAdd) rhs: (literalNumber) @h) .)) @warn
 (#match? @fn "^(?i)(Trunc|Int)$") (#match? @h "^0?\\.5$")
 (#not-match? @x "^(?i)(abs|sqr|sqrt|length)\\s*\\([^()]*(\\([^()]*\\)[^()]*)*\\)(\\s*\\*\\s*[0-9]+(\\.[0-9]+)?)?$"))
((exprCall entity: (identifier) @fn args: (exprArgs . (exprBinary lhs: (literalNumber) @h operator: (kAdd) rhs: (_) @x) .)) @warn
 (#match? @fn "^(?i)(Trunc|Int)$") (#match? @h "^0?\\.5$")
 (#not-match? @x "^(?i)(abs|sqr|sqrt|length)\\s*\\([^()]*(\\([^()]*\\)[^()]*)*\\)(\\s*\\*\\s*[0-9]+(\\.[0-9]+)?)?$"))