; v0.3: predicates now work. The (#eq?) clause filters down to ONLY calls
; whose callee identifier equals "WriteLn" (case-sensitive).
((exprCall
  entity: (identifier) @callee) @warn
    (#eq? @callee "WriteLn")
  ; FPFIX25-9: a console program (the .dpr `program` of a test runner) writes to its console on purpose.
  (#not-in? @warn "program"))
