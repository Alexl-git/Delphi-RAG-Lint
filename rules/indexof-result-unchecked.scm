; 2.8: silent when a condition around the statement, or a leaving test before it, makes the same call.
; An IndexOf / Pos result is -1 / 0 when the item is absent; used straight as an index it is a
; range error (or a silent wrong element for Pos-based string indexing). Fires when the index
; argument of a subscript / Delete / Exchange is itself an IndexOf-family call. The flow form
; (`I := L.IndexOf(S); L[I]` without a test) is a LATER rule.
; Subscript on the container: L[L.IndexOf(S)] and L.Strings[..] / .Items[..] / .Objects[..].
((exprSubscript
  args: (exprArgs
    (exprCall entity: (_) @fn) @call)) @warn
 (#match? @fn "(^|\\.)(IndexOf|IndexOfName|IndexOfObject|Pos|PosEx|LastIndexOf|FindIndex)$")
  (#not-harmless? @call "same-test"))
; Delete / Exchange taking the index call as an argument. 2.12: not System.Delete, which takes a text; a count of 0 deletes nothing.
((exprCall
  entity: (exprDot lhs: (_) @list rhs: (identifier) @m)
  args: (exprArgs
    (exprCall entity: (_) @fn) @call)) @warn
 (#any-of? @m "Delete" "Exchange")
 (#not-match? @list "(?i)^System$")
 (#match? @fn "(^|\\.)(IndexOf|IndexOfName|IndexOfObject|Pos|PosEx|LastIndexOf|FindIndex)$")
  (#not-harmless? @call "same-test"))
