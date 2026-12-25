; Nested with statements multiply the scope-ambiguity problem
; exponentially. Prefer explicit qualified access.
((with
  body: (with) @inner) @outer)
; 2.7: a with deeper inside another one (in a begin..end, behind an if): reported on the inner with. The direct form
; above is reported on the outer one, so the inner one of that pair is not reported again.
((with) @outer
  (#not-parent? @outer "with" "body")
  (#in? @outer "with"))
