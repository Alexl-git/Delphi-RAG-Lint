; 2.8: silent when a conditional directive holds the code. A block that holds a comment is no match of the pattern (as before 2.8).
; A 'then' or 'else' branch that is just a stray semicolon is a no-op -- the
; classic 'if X then ;' bug where the real body is mis-indented below.
; Empty then:  the 'if' node ends right after 'then' (kThen is its last child).
((if (kThen) @warn .)
  (#not-harmless? @warn "explained-empty"))
; Empty else:  the 'ifElse' node ends right after 'else' (kElse is its last child).
((ifElse (kElse) @warn .)
  (#not-harmless? @warn "explained-empty"))
; FixInsight W505 shapes (G9): 'if c then else s' -- the then branch is absent, so
; kThen is directly followed by kElse.
((ifElse (kThen) @warn . (kElse))
  (#not-harmless? @warn "explained-empty"))
; 'if c then begin end' / 'if c then begin end else s' -- the then branch is an
; empty begin..end block (nothing between kBegin and kEnd).
((if (kThen) @warn . (block (kBegin) . (kEnd)))
  (#not-harmless? @warn "explained-empty"))
; 2.7 CLAIMS27-A: 'else begin end' -- an else that does nothing is never needed.
((ifElse (kElse) @warn . (block (kBegin) . (kEnd)))
  (#not-harmless? @warn "explained-empty"))
; FPFIX25-9: an empty begin..end THEN that has an else / else-if sibling is a deliberate
; "nothing to do here" arm (FastMetrologyReport.pas:615/631), not a stray ';' -- it is no
; longer reported. The no-else form above ('if c then begin end;') stays, as does 'if c then;'.
