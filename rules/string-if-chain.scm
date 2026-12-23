; if S = 'a' then .. else if S = 'b' then .. else if S = 'c' then .. else if S = 'd' then ..
; FOUR or more links comparing the SAME plain name with string literals. Reported once, at the head
; of the chain (a link that itself follows "else" is skipped via exclude_if_preceded_by).
; FPFIX25-9: a 3-way selector (a verb with three spellings, DLT.V240isowrite24.Guard.pas:114) reads fine as
; if/else-if and a lookup table would be heavier than the code: the rule starts at the 4th link.
((ifElse
   condition: (exprBinary lhs: (_) @v1 rhs: (_) @r1) @c1
   else: (ifElse
     condition: (exprBinary lhs: (_) @v2 rhs: (_) @r2) @c2
     else: (ifElse
       condition: (exprBinary lhs: (_) @v3 rhs: (_) @r3) @c3
       else: (ifElse
         condition: (exprBinary lhs: (_) @v4 rhs: (_) @r4) @c4)))) @warn
  (#match? @c1 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c2 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c3 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c4 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#eq? @v1 @v2) (#eq? @v2 @v3) (#eq? @v3 @v4))
((ifElse
   condition: (exprBinary lhs: (_) @v1 rhs: (_) @r1) @c1
   else: (ifElse
     condition: (exprBinary lhs: (_) @v2 rhs: (_) @r2) @c2
     else: (ifElse
       condition: (exprBinary lhs: (_) @v3 rhs: (_) @r3) @c3
       else: (if
         condition: (exprBinary lhs: (_) @v4 rhs: (_) @r4) @c4)))) @warn
  (#match? @c1 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c2 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c3 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#match? @c4 "^[A-Za-z_][\\w.]*\\s*=\\s*[']")
  (#eq? @v1 @v2) (#eq? @v2 @v3) (#eq? @v3 @v4))