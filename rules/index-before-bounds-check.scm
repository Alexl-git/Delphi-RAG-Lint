; DEFAULT OFF (2.3 TP sample 0/20: every hit on DL src + ORM3 is the idiom `(S[I] = c) and (I < Length(S)) and (S[I + 1] = d)`, where I < Length guards S[I+1], not S[I]; see NOTES).
; index-before-bounds-check (2.3 IDXBOUND23, research CPP-052): in one `and` / `or` chain an element access
; `A[I]` is evaluated BEFORE the test that bounds I -- `(A[I] > 0) and (I < Length(A))`. Delphi short-circuits
; left to right, so the access runs first and reads (or raises, with range checks on) past the end; the
; bound belongs on the LEFT. Bound tests: `I <op> Length(A)`, `I <op> High(A)`, `I <op> A.Count` (also with the
; operands swapped), same array text and same index text as the access. The access is the left operand of the
; chain, bare or as one operand of a parenthesized comparison, or the left operand of a longer chain
; (`(A[I] > 0) and X and (I < Length(A))`). A check-first chain, a different index variable and a different
; array stay silent. index-possibly-out-of-range does not see this order (it reads bounds guards that DOMINATE
; the access; a bound on the right of an `and` is not one).
; A character test plus a STRICT Length bound is a look-ahead, not a late guard (FPFIX26-6): a string is 1-based, so S[Length(S)] is
; valid and `(S[I] = 'x') and (I < Length(S))` asks for one MORE character. `I <= Length(S)` after the access still fires.
; Access = left operand of the chain (bare or inside a parenthesized comparison), bound = right operand.
((exprBinary
   lhs: [(exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))
         (exprParens (exprBinary lhs: (exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))))
         (exprParens (exprBinary rhs: (exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))))]
   operator: [(kAnd) (kOr)]
   rhs: (exprParens [(exprBinary lhs: (_) @i2 rhs: (exprCall entity: (identifier) @fn args: (exprArgs . (_) @a2 .)))
                     (exprBinary lhs: (_) @i2 rhs: (exprDot lhs: (_) @a2 rhs: (identifier) @fn))
                     (exprBinary lhs: (exprCall entity: (identifier) @fn args: (exprArgs . (_) @a2 .)) rhs: (_) @i2)
                     (exprBinary lhs: (exprDot lhs: (_) @a2 rhs: (identifier) @fn) rhs: (_) @i2)])) @warn
  (#match? @fn "^(?i)(Length|High|Count)$") (#eq? @a @a2) (#eq? @i @i2)
  (#not-match? @warn "(?is)^\\(*(CharInSet *\\( *)?[\\w.]+\\[[^\\]]*\\] *(= *|<> *|in *\\[ *|, *\\[ *)['#].*(< *Length *\\([^()]*\\)|Length *\\([^()]*\\) *>[^=][^()]*) *\\)*$"))
; Access = left operand of a LEFT-nested chain (`(A[I] > 0) and X and (I < Length(A))`), bound = right operand.
((exprBinary
   lhs: (exprBinary
          lhs: [(exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))
                (exprParens (exprBinary lhs: (exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))))
                (exprParens (exprBinary rhs: (exprSubscript entity: (_) @a args: (exprArgs . (_) @i .))))]
          operator: [(kAnd) (kOr)])
   operator: [(kAnd) (kOr)]
   rhs: (exprParens [(exprBinary lhs: (_) @i2 rhs: (exprCall entity: (identifier) @fn args: (exprArgs . (_) @a2 .)))
                     (exprBinary lhs: (_) @i2 rhs: (exprDot lhs: (_) @a2 rhs: (identifier) @fn))
                     (exprBinary lhs: (exprCall entity: (identifier) @fn args: (exprArgs . (_) @a2 .)) rhs: (_) @i2)
                     (exprBinary lhs: (exprDot lhs: (_) @a2 rhs: (identifier) @fn) rhs: (_) @i2)])) @warn
  (#match? @fn "^(?i)(Length|High|Count)$") (#eq? @a @a2) (#eq? @i @i2)
  (#not-match? @warn "(?is)^\\(*(CharInSet *\\( *)?[\\w.]+\\[[^\\]]*\\] *(= *|<> *|in *\\[ *|, *\\[ *)['#].*(< *Length *\\([^()]*\\)|Length *\\([^()]*\\) *>[^=][^()]*) *\\)*$"))
