; A unit whose initialization is the legacy `begin .. end.` block: a block that is a DIRECT child of `unit`
; (PLAN-RULES-167 F3.3), default OFF. A program's or library's begin .. end. is its main block (root `program` /
; `library`) and never matches. Fixer: DRagLint.Fix.V167.RCF3 (begin -> initialization, or the empty block's begin line goes).
((unit (block (kBegin) @warn)))