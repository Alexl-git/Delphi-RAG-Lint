; TStream.Read / Write return the byte count actually transferred; a bare statement discards it,
; so a short read or write goes unnoticed. ReadBuffer / WriteBuffer raise instead and are fine.
; Receiver is decided on its DECLARED type (T...Stream); a field/global receiver stays SILENT.
; 2.8 PREC28-B: Write on a memory stream is never short (it raises when the memory is out), so it is not reported.
((statement
  (exprCall
    entity: (exprDot
      lhs: (identifier) @recv
      rhs: (identifier) @m)
    args: (exprArgs . (_) @a1 . (_) @a2 .)) @warn)
 (#eq? @m "Read")
 ; 2.9: a read of the whole stream, S.Read(Buf, S.Size), asks for no more than there is.
 ; The size of anything else (Head.Size) is a number like every other.
 (#not-match? @warn "(?i)^(\\w+)\\s*\\.\\s*Read\\s*\\([\\s\\S]*,\\s*\\1\\.Size\\s*\\)$")
 (#declared-type? @recv "^(System\\.Classes\\.)?T[A-Za-z]*Stream$"))
((statement
  (exprCall
    entity: (exprDot
      lhs: (identifier) @recv
      rhs: (identifier) @m)
    args: (exprArgs . (_) @a1 . (_) @a2 .)) @warn)
 (#eq? @m "Write")
 (#declared-type? @recv "^(System\\.Classes\\.)?(?!T(Memory|Bytes|String|CustomMemory)Stream$)T[A-Za-z]*Stream$"))
