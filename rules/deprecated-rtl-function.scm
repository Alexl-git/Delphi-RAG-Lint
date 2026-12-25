; Obsolete RTL routines -- prefer the modern equivalents.
; OemToAnsi/AnsiToOem: use TEncoding. StrPas: the RTL keeps it for old code only; use a string() cast.
((exprCall entity: (identifier) @fn) @warn
 (#any-of? @fn "OemToAnsi" "AnsiToOem" "StrPas"))
; 2.8: GetWindowLong / SetWindowLong / GetClassLong / SetClassLong are no longer named: Winapi.Windows declares them with NativeInt
; and binds them to the *Ptr functions on Win64, so they truncate nothing in Delphi.
; TThread.Resume / Suspend are deprecated since Delphi 2010 (use Start / a TEvent). The receiver must be named like a thread:
; a bare Resume/Suspend member on an arbitrary object (TTimer-like, queues) is not this API.
((exprDot
   lhs: (identifier) @obj
   rhs: (identifier) @warn)
 (#any-of? @warn "Resume" "Suspend")
 (#match? @obj "(?i)(thread|worker)"))
