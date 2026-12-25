; An empty 'finally' block does nothing -- usually a forgotten cleanup or a
; copy-paste skeleton. Detected structurally: the 'finally' keyword (kFinally)
; is immediately followed by 'end' (kEnd); the '.' anchor asserts the block is empty.
; 2.7 CLAIMS27-A: 'finally begin end; end' is empty as well.
((try
  (kFinally) @warn
  .
  (statements . (block (kBegin) . (kEnd)) .)
  .
  (kEnd)))
((try
  (kFinally) @warn
  .
  (kEnd)))
