; A block comment with nothing in it: `{}`, `{ }`, `(**)`, `(* *)`, also over several lines (Sonar S4663).
; Default OFF (style). A compiler directive `{$...}` has text, so it never matches. A `//` line comment is out of scope.
((comment) @warn
  (#match? @warn "^([{]|[(][*])\\s*([}]|[*][)])$"))