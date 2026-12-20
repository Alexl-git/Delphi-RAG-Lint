; FillChar / FillMemory with the count and the fill value swapped: FillChar(Buf, 0, SizeOf(Buf)).
; The RTL signature is FillChar(var Dest; Count: Integer; Value). With the value in the count slot only
; that many bytes are filled, none at all for 0, and the buffer keeps its old content (CWE-665).
; (a) arg 2 is the literal 0 and arg 3 is a byte count: a SizeOf / Length / High call, or a name that ends in
;     Size, Len, Length, Count or Bytes.
; (b) arg 2 is the literal 0 and arg 3 is a literal above 255: no byte fill value can be that large.
; (c) arg 2 is another literal and arg 3 is a SizeOf call.
; (d) arg 2 is Ord(..) or Byte(..) and arg 3 is a SizeOf or Length call.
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
 (#match? @cnt "(?i)\\b(SizeOf|Length|High)\\s*\\(|^[\\w.]*(Size|Len|Length|Count|Bytes)$"))

((exprCall
   entity: (identifier) @fn
   args: (exprArgs
     . (_) @dst
     . (literalNumber) @zero
     . (literalNumber) @cnt .)) @warn
 (#any-of? @fn "FillChar" "FillMemory")
 (#match? @zero "^0$")
 (#match? @cnt "^([3-9][0-9]{2}|2[6-9][0-9]|25[6-9]|[0-9]{4,})$"))

((exprCall
   entity: (identifier) @fn
   args: (exprArgs
     . (_) @dst
     . (literalNumber) @zero
     . (exprCall) @cnt .)) @warn
 (#any-of? @fn "FillChar" "FillMemory")
 (#match? @zero "^([1-9]|\\$)")
 (#match? @cnt "(?i)^SizeOf\\s*\\("))

((exprCall
   entity: (identifier) @fn
   args: (exprArgs
     . (_) @dst
     . (exprCall) @zero
     . (exprCall) @cnt .)) @warn
 (#any-of? @fn "FillChar" "FillMemory")
 (#match? @zero "(?i)^(Ord|Byte)\\s*\\(")
 (#match? @cnt "(?i)^(SizeOf|Length)\\s*\\("))