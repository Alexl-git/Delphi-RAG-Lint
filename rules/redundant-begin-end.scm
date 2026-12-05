; begin..end around exactly one statement that is the body of an if/else/for/while/with.
; Style rule (OFF by default); the opposite opinion of missing-begin-end. A then-branch of an
; if..else is only reported when the lone statement is not itself a conditional or loop:
; removing the brackets around a nested if would re-bind a following else (dangling else).
; FP-F3 (1.67): the lone statement must be simple or fit on one line. A multi-line if / case /
; loop / try / with / asm / nested block, or a multi-line statement holding a begin (an anonymous
; method), keeps its brackets -- they carry the reader through the long body (MEASURE-ON: 21 NOISE).
((if then: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((ifElse then: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?i)^(if|for|while|with|repeat|case|try)")
  (#not-match? @s "(?is)^(asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((ifElse else: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((while body: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((for body: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((with body: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((foreach body: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))