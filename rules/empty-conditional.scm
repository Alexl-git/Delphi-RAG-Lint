; A 'then' or 'else' branch that is just a stray semicolon is a no-op -- the
; classic 'if X then ;' bug where the real body is mis-indented below.
; Empty then:  the 'if' node ends right after 'then' (kThen is its last child).
((if (kThen) @warn .))
; Empty else:  the 'ifElse' node ends right after 'else' (kElse is its last child).
((ifElse (kElse) @warn .))
; FixInsight W505 shapes (G9): 'if c then else s' -- the then branch is absent, so
; kThen is directly followed by kElse.
((ifElse (kThen) @warn . (kElse)))
; 'if c then begin end' / 'if c then begin end else s' -- the then branch is an
; empty begin..end block (nothing between kBegin and kEnd).
((if (kThen) @warn . (block (kBegin) . (kEnd))))
; 2.7 CLAIMS27-A: 'else begin end' -- an else that does nothing is never needed.
((ifElse (kElse) @warn . (block (kBegin) . (kEnd))))
; FPFIX25-9: an empty begin..end THEN that has an else / else-if sibling is a deliberate
; "nothing to do here" arm (FastMetrologyReport.pas:615/631), not a stray ';' -- it is no
; longer reported. The no-else form above ('if c then begin end;') stays, as does 'if c then;'.
