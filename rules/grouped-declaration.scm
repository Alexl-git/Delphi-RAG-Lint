; Several names in one declaration: `var i, j: Integer;`, a field `FA, FB: Integer;`, a parameter group `(A, B: Integer)`
; (default OFF, style policy). One finding per grouped declaration, not per name.
((declVar name: (_) name: (_)) @warn)
((declField name: (_) name: (_)) @warn)
((declArg name: (_) name: (_)) @warn)