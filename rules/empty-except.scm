; An empty 'except' block silently swallows every exception.
; Detected structurally: inside a 'try', the 'except' keyword (kExcept) is
; immediately followed by 'end' (kEnd) -- the '.' anchor asserts no handler or
; statements sit between them, so the except section is empty.
; 2.18: not where it hides nothing, as try-except-swallowed has it: a thread name for the debugger, and a clean-up
; inside the except part of another try.
((try
  (kExcept) @warn
  .
  (kEnd)) @t
 (#not-harmless? @t "hides-nothing"))
; 2.7: a section that holds nothing but a lone ';' is empty as well.
((try (kExcept) @warn . (statements) @b (kEnd)) @t
 (#match? @b "^[;\\s]+$")
 (#not-harmless? @t "hides-nothing"))
; 2.9: `on E: EAbort do ..; else end`: an else without a statement swallows every other exception.
; Behind on E: Exception do only objects of other classes are left.
((try (exceptionElse (kElse) @warn .)) @t
  (#not-match? @t "(?i)\\bon\\s+(\\w+\\s*:\\s*)?((System\\.)?SysUtils\\.)?Exception\\s+do\\b"))
((try (exceptionElse (kElse) @warn) @b) @t
  (#not-match? @t "(?i)\\bon\\s+(\\w+\\s*:\\s*)?((System\\.)?SysUtils\\.)?Exception\\s+do\\b")
 (#match? @b "(?i)^else[;\\s]*(begin[;\\s]*end[;\\s]*)?$")
 (#not-match? @b "(?i)^else$"))
