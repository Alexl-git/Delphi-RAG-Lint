; C-style PChar string routines that WRITE without a length bound: the target may be too small.
; Use StrLCopy / StrLCat / StrPLCopy, or a string.
; 2.8 PREC28-B: StrLen and StrPos only read; half of the findings were such reads of a text the caller had just
; terminated, and there is nothing to repair there.
((exprCall entity: (identifier) @fn) @warn
 (#any-of? @fn "StrCopy" "StrECopy" "StrCat" "StrPCopy" "StrMove"))
