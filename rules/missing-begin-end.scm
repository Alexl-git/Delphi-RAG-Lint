; A conditional or loop whose body is a bare single statement, not wrapped in begin..end.
; Style rule (OFF by default): always bracketing the body keeps later edits from silently
; falling outside the branch. An "else if" chain link, a nested try/case body and a body
; that already starts with begin are accepted.
; The query also returns a try / case body; TLinter leaves it out unless the setting bodies = compound (2.18)
; asks for the bodies that are compound statements themselves, and then it leaves out the simple ones.
; A (?:exit|continue|break|raise) body on the same line as its then / else / do (`if C then Exit;`, Exit(x), Continue,
; Break, raise) is accepted too: a statement added below it is visibly outside the branch, so the
; rule's own rationale cannot apply (2.3 FPFIX23A). A jump on the line AFTER the then still fires.
((if then: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^if\\b(?:(?!\\bthen\\b).)*\\bthen[ \\t]+(?:exit|continue|break|raise)\\b"))
((ifElse then: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^if\\b(?:(?!\\bthen\\b).)*\\bthen[ \\t]+(?:exit|continue|break|raise)\\b"))
((ifElse else: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm|if)\\b") (#not-match? @warn "(?is)\\belse[ \\t]+(?:exit|continue|break|raise)\\b(?:(?!\\belse\\b).)*\\z"))
((while body: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^while\\b(?:(?!\\bdo\\b).)*\\bdo[ \\t]+(?:exit|continue|break|raise)\\b"))
((for body: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^for\\b(?:(?!\\bdo\\b).)*\\bdo[ \\t]+(?:exit|continue|break|raise)\\b"))
((with body: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^with\\b(?:(?!\\bdo\\b).)*\\bdo[ \\t]+(?:exit|continue|break|raise)\\b"))
((foreach body: (_) @b) @warn (#not-match? @b "(?i)^(begin|asm)\\b") (#not-match? @warn "(?is)^for\\b(?:(?!\\bdo\\b).)*\\bdo[ \\t]+(?:exit|continue|break|raise)\\b"))
