; A routine declared directly in a `program` file (default OFF, policy). `library` roots (exported routines normally live
; in the .dpr) and packages are not matched; nested routines are not direct children of the program node.
((program (defProc header: (declProc) @warn)))