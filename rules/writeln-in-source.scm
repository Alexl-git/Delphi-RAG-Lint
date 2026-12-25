; v0.3: predicates now work. The (#eq?) clause filters down to ONLY calls
; whose callee identifier is spelled "WriteLn", with case, on purpose: a console program written in units spells it
; Writeln thousands of times (4,882 in our own CLI), and those calls are its output, not a forgotten trace.
; 2.6 FPFIX26-2: silent when the first argument is a variable declared as a text file -- that IS the log writer. The
; standard files Output and ErrOutput are the console and stay reported (second pattern).
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (_) @first)) @warn
    (#match? @callee "^WriteLn$")
    (#not-match? @first "(?i)^(Err)?Output$")
    (#not-declared-type? @first "(?i)^((System|System\\.SysUtils)\\.)?(Text|TextFile)$")
  (#not-in? @warn "program"))
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (_) @first)) @warn
    (#match? @callee "^WriteLn$")
    (#match? @first "(?i)^(Err)?Output$")
  ; FPFIX25-9: a console program (the .dpr `program` of a test runner) writes to its console on purpose.
  (#not-in? @warn "program"))
