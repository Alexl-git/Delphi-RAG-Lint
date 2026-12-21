; Several names in one declaration: `var i, j: Integer;` or a field `FA, FB: Integer;` (default OFF, style policy).
; One finding per grouped declaration, not per name. A grouped routine PARAMETER list `(A, B: Integer)` is not
; reported: it is the standard Delphi signature style, and the message speaks of declarations (2.3 FPFIX23A).
((declVar name: (_) name: (_)) @warn)
((declField name: (_) name: (_)) @warn)
