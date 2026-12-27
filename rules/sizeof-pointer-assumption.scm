; SizeOf(Pointer) = 4 / = 8 bakes in a platform assumption.
; On Win64 pointers are 8 bytes; on Win32 they are 4. The literal breaks cross-platform.
; Use {$IFDEF WIN64} or compare SizeOf(Pointer) to SizeOf of another platform-aware type.
((exprBinary
  lhs: (exprCall entity: (identifier) @fn
                 args: (exprArgs (identifier) @arg))
  operator: [(kEq) (kNeq) (kLt) (kLte) (kGt) (kGte)]
  rhs: (literalNumber) @lit) @warn
 (#eq? @fn "SizeOf")
 (#eq? @arg "Pointer")
 (#match? @lit "^[48]$"))
; 2.10: the number in front: 8 = SizeOf(Pointer)
((exprBinary
  lhs: (literalNumber) @lit
  operator: [(kEq) (kNeq) (kLt) (kLte) (kGt) (kGte)]
  rhs: (exprCall entity: (identifier) @fn
                 args: (exprArgs (identifier) @arg))) @warn
 (#eq? @fn "SizeOf")
 (#eq? @arg "Pointer")
 (#match? @lit "^[48]$"))
