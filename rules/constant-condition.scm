; Conditions that are always-constant -- dead code or logic error.
; while True is intentional (event loop) and is NOT flagged.
; An if WITH an else is its own node, ifElse (grammar v1.4.4 also moved every
; statement if..else with call / Exit branches there, which used to be
; statement(exprIf)); it was never matched, so `if True then A else B` was
; silent. Lane 149-GA grammar-shape audit.
; FPFIX25-9: a bare `if False then ..` WITHOUT an else is the debug toggle ("switch this block off",
; uMSCLIST.pas:695, uOSUBLOT.pas:346): 0 of 12 sampled were bugs. It no longer fires; `if True`, the
; else-carrying forms (one branch is dead for certain) and `while False` stay.
[(if condition: (kTrue) @warn)
 (ifElse condition: (kTrue) @warn)
 (ifElse condition: (kFalse) @warn)
 (while condition: (kFalse) @warn)]
