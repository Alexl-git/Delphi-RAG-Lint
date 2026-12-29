; Obsolete RTL routines -- prefer the modern equivalents.
; OemToAnsi/AnsiToOem: use TEncoding. StrPas: the RTL keeps it for old code only; use a string() cast.
((exprCall entity: (identifier) @fn) @warn
 (#any-of? @fn "OemToAnsi" "AnsiToOem" "StrPas"))
; 2.8: GetWindowLong / SetWindowLong / GetClassLong / SetClassLong are no longer named: Winapi.Windows declares them with NativeInt
; and binds them to the *Ptr functions on Win64, so they truncate nothing in Delphi.
; TThread.Resume / Suspend: thread-resume-suspend, a rule of its own since 2.12.
