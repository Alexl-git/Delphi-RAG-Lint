; TThread.Resume / Suspend are deprecated since Delphi 2010 (use Start / a TEvent). The receiver must be named like a thread:
; a bare Resume/Suspend member on an arbitrary object (TTimer-like, queues) is not this API.
((exprDot
   lhs: (identifier) @obj
   rhs: (identifier) @warn)
 (#any-of? @warn "Resume" "Suspend")
 (#match? @obj "(?i)(thread|worker)"))
