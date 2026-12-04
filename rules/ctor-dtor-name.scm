; A constructor of a class that is not called Create* / a destructor that is not called Destroy (default OFF).
; Class bodies only (kClass): `object` types keep the Init / Done convention and records are not matched. Only the
; declaration in the class body matches, an implementation header (name is a genericDot) does not, so one finding per
; declaration.
((declClass (kClass) (declProc (kConstructor) name: (identifier) @n) @warn) (#not-match? @n "^(?i)Create"))
((declClass (kClass) (declSection (declProc (kConstructor) name: (identifier) @n) @warn)) (#not-match? @n "^(?i)Create"))
((declClass (kClass) (declProc (kDestructor) name: (identifier) @n) @warn) (#not-match? @n "^(?i)Destroy$"))
((declClass (kClass) (declSection (declProc (kDestructor) name: (identifier) @n) @warn)) (#not-match? @n "^(?i)Destroy$"))