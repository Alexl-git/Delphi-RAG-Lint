; 2.7 CLAIMS27-A: each branch may also be a begin..end block with that one assignment.
; if Cond then Result := True else Result := False
; Equivalent to: Result := Cond. Write it directly.
((ifElse
  condition: (_) @c1
  then: [(assignment lhs: (identifier) @r1 rhs: (kTrue)) (block (kBegin) . (assignment lhs: (identifier) @r1 rhs: (kTrue)) . (kEnd))]
  else: [(assignment lhs: (identifier) @r2 rhs: (kFalse)) (block (kBegin) . (assignment lhs: (identifier) @r2 rhs: (kFalse)) . (kEnd))]) @warn
 (#eq? @r1 "Result")
 (#eq? @r2 "Result"))

; if Cond then Result := False else Result := True (negated form)
; Equivalent to: Result := not Cond.
((ifElse
  condition: (_) @c2
  then: [(assignment lhs: (identifier) @r3 rhs: (kFalse)) (block (kBegin) . (assignment lhs: (identifier) @r3 rhs: (kFalse)) . (kEnd))]
  else: [(assignment lhs: (identifier) @r4 rhs: (kTrue)) (block (kBegin) . (assignment lhs: (identifier) @r4 rhs: (kTrue)) . (kEnd))]) @warn
 (#eq? @r3 "Result")
 (#eq? @r4 "Result"))
