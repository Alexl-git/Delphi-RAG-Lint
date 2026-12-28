; A routine declared directly in a `program` file (default OFF, policy). `library` roots (exported routines normally live
; in the .dpr) and packages are not matched; nested routines are not direct children of the program node.
; A console program ($APPTYPE CONSOLE) is not matched either: a small tool or a test is its routines (2.11).
((program (defProc header: (declProc) @warn))
 (#not-console-program? @warn))
