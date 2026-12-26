; Every spelling of the name counts (2.9): Pascal does not tell WriteLn from Writeln, so a rule that does would miss half of
; the calls without saying so. The rule is OFF: a console program written in units prints with Writeln on purpose.
; 2.6 FPFIX26-2: silent when the first argument is a variable declared as a text file -- that IS the log writer. The
; standard files Output and ErrOutput are the console and stay reported (second pattern).
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (_) @first)) @warn
    (#match? @callee "(?i)^writeln$")
    (#not-match? @first "(?i)^(Err)?Output$")
    (#not-declared-type? @first "(?i)^((System|System\\.SysUtils)\\.)?(Text|TextFile)$")
  (#not-in? @warn "program"))
((exprCall
  entity: (identifier) @callee
  args: (exprArgs . (_) @first)) @warn
    (#match? @callee "(?i)^writeln$")
    (#match? @first "(?i)^(Err)?Output$")
  ; FPFIX25-9: a console program (the .dpr `program` of a test runner) writes to its console on purpose.
  (#not-in? @warn "program"))
