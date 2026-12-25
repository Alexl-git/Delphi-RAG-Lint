; 2.8: silent for a virtual method and a method of a class with an interface. A plain comment above it does not silence it.
; Empty procedure/function bodies are usually dead code or forgotten stubs.
; Matches defProc whose body text is just 'begin ... end' with no statements.
; NOTE: uses #match? on the body text. The pattern tolerates optional whitespace
; between begin and end but does NOT skip comments inside the block.
((defProc
   body: (_) @body) @warn
  (#match? @body "^\\s*begin\\s*end\\s*$")
  ; 2.6 FPFIX26-2: silent when the body holds a conditional directive ({$IFDEF X}Trace;{$ENDIF}: the branch is off in this
  ; configuration, not missing), and in test code for a method an interface or an abstract class forces to exist.
  (#not-conditional-body? @body)
  (#not-test-double? @warn)
  (#not-harmless? @warn "empty-by-contract"))
