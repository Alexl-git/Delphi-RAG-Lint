; FillChar / FillMemory with the count and the fill value swapped: FillChar(Buf, 0, SizeOf(Buf)).
; The RTL signature is FillChar(var Dest; Count: Integer; Value). With the 0 in the count slot nothing
; is filled at all and the buffer keeps its old content (CWE-665).
; (a) arg 2 is the literal 0 and arg 3 holds a SizeOf / Length / High call: a byte count in the value slot.
; (b) arg 2 is the literal 0 and arg 3 is a literal above 255: no byte fill value can be that large.
; Silent: FillChar(Buf, 0, 32) (a byte value), FillChar(Buf, Count, 0) (correct order), ZeroMemory (2 args).
; @warn is the whole call; the autofix swaps the two arguments (risky: it starts filling bytes).
((exprCall
   entity: (identifier) @fn
   args: (exprArgs
     . (_) @dst
     . (literalNumber) @zero
     . (_) @cnt .)) @warn
 (#any-of? @fn "FillChar" "FillMemory")
 (#match? @zero "^0$")
 (#match? @cnt "(?i)\\b(SizeOf|Length|High)\\s*\\("))

((exprCall
   entity: (identifier) @fn
   args: (exprArgs
     . (_) @dst
     . (literalNumber) @zero
     . (literalNumber) @cnt .)) @warn
 (#any-of? @fn "FillChar" "FillMemory")
 (#match? @zero "^0$")
 (#match? @cnt "^([3-9][0-9]{2}|2[6-9][0-9]|25[6-9]|[0-9]{4,})$"))
