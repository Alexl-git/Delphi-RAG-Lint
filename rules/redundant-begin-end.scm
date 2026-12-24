; begin..end around exactly one statement that is the body of an if/else/for/while/with.
; Style rule (ON by default); the opposite opinion of missing-begin-end, and it stands down while
; missing-begin-end is enabled (rules --json: yields_to). A then-branch of an
; if..else is only reported when the lone statement is not itself a conditional or loop:
; removing the brackets around a nested if would re-bind a following else (dangling else).
; FP-F3 (1.67): the lone statement must be simple or fit on one line. A multi-line if / case /
; loop / try / with / asm / nested block, or a multi-line statement holding a begin (an anonymous
; method), keeps its brackets -- they carry the reader through the long body (MEASURE-ON: 21 NOISE).
; An arm of an if..else whose OTHER arm is a multi-statement begin..end keeps its brackets too:
; symmetric arms are a style choice, not redundancy (re-sample: 4 NOISE). So each arm reports only
; when the other arm is not a begin..end, or is one around a single statement.
((if then: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((ifElse then: (block (kBegin) . (_) @s . (kEnd)) @warn else: (_) @other)
  (#not-match? @s "(?i)^(if|for|while|with|repeat|case|try)")
  (#not-match? @s "(?is)^(asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n")
  (#not-match? @other "(?i)^begin\\b"))
((ifElse then: (block (kBegin) . (_) @s . (kEnd)) @warn else: (block (kBegin) . (_) . (kEnd)))
  (#not-match? @s "(?i)^(if|for|while|with|repeat|case|try)")
  (#not-match? @s "(?is)^(asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n"))
((ifElse then: (_) @other else: (block (kBegin) . (_) @s . (kEnd)) @warn)
  (#not-match? @s "(?is)^(if|case|for|while|repeat|try|with|asm|begin)\\b.*\\n")
  (#not-match? @s "(?is)\\bbegin\\b.*\\n")
  (#not-match? @other "(?i)^begin\\b"))
((ifElse then: (block (kBegin) . (_) . (kEnd)) else: (block (kBegin) . (_) @s . (kEnd)) @warn)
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