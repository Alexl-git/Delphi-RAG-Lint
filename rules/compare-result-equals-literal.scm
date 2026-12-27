; The result of CompareStr / CompareText / StrComp / StrIComp / StrLComp / StrLIComp compared for (in)equality with 1 or -1.
; These routines return any positive / negative value (the difference of the first differing characters, or the
; length difference), not just -1 / 0 / 1, so `= 1` is false for most "greater" results. Test the sign: > 0 / < 0.
; Silent: comparison with 0, AnsiCompareStr / AnsiCompareText (not listed), CompareValue / CompareDate (exactly -1/0/1),
; CompareMem (Boolean). @warn is the whole comparison; the autofix rewrites it to the sign test (risky: it changes the
; behaviour for results other than -1/0/1, which is the point).
((exprBinary
   lhs: (exprCall entity: (identifier) @fn) @call
   operator: (_) @op
   rhs: (_) @eq1) @warn
 (#any-of? @fn "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @op "=")
 (#match? @eq1 "^1$"))

((exprBinary
   lhs: (_) @meq1
   operator: (_) @mopeq1
   rhs: (exprCall entity: (identifier) @mfneq1) @mcalleq1) @warn
 (#any-of? @mfneq1 "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @mopeq1 "=")
 (#match? @meq1 "^1$"))

((exprBinary
   lhs: (exprCall entity: (identifier) @fn) @call
   operator: (_) @op
   rhs: (_) @eqm1) @warn
 (#any-of? @fn "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @op "=")
 (#match? @eqm1 "^-\\s*1$"))

((exprBinary
   lhs: (_) @meqm1
   operator: (_) @mopeqm1
   rhs: (exprCall entity: (identifier) @mfneqm1) @mcalleqm1) @warn
 (#any-of? @mfneqm1 "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @mopeqm1 "=")
 (#match? @meqm1 "^-\\s*1$"))

((exprBinary
   lhs: (exprCall entity: (identifier) @fn) @call
   operator: (_) @op
   rhs: (_) @ne1) @warn
 (#any-of? @fn "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @op "<>")
 (#match? @ne1 "^1$"))

((exprBinary
   lhs: (_) @mne1
   operator: (_) @mopne1
   rhs: (exprCall entity: (identifier) @mfnne1) @mcallne1) @warn
 (#any-of? @mfnne1 "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @mopne1 "<>")
 (#match? @mne1 "^1$"))

((exprBinary
   lhs: (exprCall entity: (identifier) @fn) @call
   operator: (_) @op
   rhs: (_) @nem1) @warn
 (#any-of? @fn "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @op "<>")
 (#match? @nem1 "^-\\s*1$"))

((exprBinary
   lhs: (_) @mnem1
   operator: (_) @mopnem1
   rhs: (exprCall entity: (identifier) @mfnnem1) @mcallnem1) @warn
 (#any-of? @mfnnem1 "CompareStr" "CompareText" "StrComp" "StrIComp" "StrLComp" "StrLIComp")
 (#eq? @mopnem1 "<>")
 (#match? @mnem1 "^-\\s*1$"))

; 2.10: S.CompareTo(T) of a string gives the difference of two characters on Windows ('a' to 'c' is -2)
((exprBinary
   lhs: (exprCall entity: (exprDot lhs: (identifier) @s rhs: (identifier) @fn))
   operator: [(kEq) (kNeq)]
   rhs: (_) @one) @warn
 (#match? @fn "(?i)^CompareTo$")
 (#declared-type? @s "^(?i:(System\\.)?(Unicode)?String)$")
 (#match? @one "^-?\\s*1$"))
