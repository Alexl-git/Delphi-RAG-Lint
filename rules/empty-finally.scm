; 2.8: silent when a comment gives the reason or a conditional directive holds the code; a dl:ok marker is no such comment.
; An empty 'finally' block does nothing -- usually a forgotten cleanup or a
; copy-paste skeleton. Detected structurally: the 'finally' keyword (kFinally)
; is immediately followed by 'end' (kEnd); the '.' anchor asserts the block is empty.
; 2.7 CLAIMS27-A: 'finally begin end; end' is empty as well.
((try
  (kFinally) @warn
  .
  (statements . (block (kBegin) . (kEnd)) .)
  .
  (kEnd))
  (#not-harmless? @warn "explained-empty"))
((try
  (kFinally) @warn
  .
  (kEnd))
  (#not-harmless? @warn "explained-empty"))
; 2.7 CLAIMS27-B: a section that holds nothing but a lone ';' is empty as well.
((try (kFinally) @warn . (statements) @b (kEnd))
 (#match? @b "^[;\\s]+$")
 (#not-harmless? @warn "explained-empty"))
