; 'if Assigned(X) then X.Free' (or FreeAndNil(X)) -- the Assigned guard is
; redundant: TObject.Free already checks Self for nil, and FreeAndNil tolerates a
; nil argument. Call X.Free / FreeAndNil(X) unconditionally. The guarded variable
; must equal the freed variable (so unrelated 'if Assigned(A) then B.Free' is safe).
((if
  condition: (exprCall
    entity: (identifier) @a
    args: (exprArgs (identifier) @v1))
  then: (statement
    (exprDot
      lhs: (identifier) @v2
      rhs: (identifier) @m))) @warn
  (#eq? @a "Assigned")
  (#eq? @m "Free")
  (#eq? @v1 @v2))
((if
  condition: (exprCall
    entity: (identifier) @a2
    args: (exprArgs (identifier) @w1))
  then: (statement
    (exprCall
      entity: (identifier) @fn
      args: (exprArgs (identifier) @w2)))) @warn
  (#eq? @a2 "Assigned")
  (#eq? @fn "FreeAndNil")
  (#eq? @w1 @w2))
; 2.7: the same guard written as `X <> nil`, and either guard around a begin..end that holds only the free.
; A block with a second statement stays silent: the guard may be there for that statement.
((if
  condition: (exprBinary lhs: (identifier) @v1 operator: (kNeq) rhs: (kNil))
  then: [
    (statement (exprDot lhs: (identifier) @v2 rhs: (identifier) @m))
    (block (kBegin) . (statement (exprDot lhs: (identifier) @v2 rhs: (identifier) @m)) . (kEnd))]) @warn
  (#eq? @m "Free")
  (#eq? @v1 @v2))
((if
  condition: (exprBinary lhs: (identifier) @w1 operator: (kNeq) rhs: (kNil))
  then: [
    (statement (exprCall entity: (identifier) @fn args: (exprArgs (identifier) @w2)))
    (block (kBegin) . (statement (exprCall entity: (identifier) @fn args: (exprArgs (identifier) @w2))) . (kEnd))]) @warn
  (#eq? @fn "FreeAndNil")
  (#eq? @w1 @w2))
((if
  condition: (exprCall entity: (identifier) @a args: (exprArgs (identifier) @v1))
  then: (block (kBegin) . (statement (exprDot lhs: (identifier) @v2 rhs: (identifier) @m)) . (kEnd))) @warn
  (#eq? @a "Assigned")
  (#eq? @m "Free")
  (#eq? @v1 @v2))
((if
  condition: (exprCall entity: (identifier) @a2 args: (exprArgs (identifier) @w1))
  then: (block (kBegin) . (statement (exprCall entity: (identifier) @fn args: (exprArgs (identifier) @w2))) . (kEnd))) @warn
  (#eq? @a2 "Assigned")
  (#eq? @fn "FreeAndNil")
  (#eq? @w1 @w2))
