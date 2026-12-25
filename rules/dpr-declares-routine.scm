; A routine declared directly in a `program` file (default OFF, policy). `library` roots (exported routines normally live
; in the .dpr) and packages are not matched; nested routines are not direct children of the program node.
; A console test program (its name says Test / Tests) is not matched either: its tests are its routines and no other
; program could use them (2.7 FPHARV27-A).
((program (defProc header: (declProc) @warn))
 (#not-test-program? @warn))