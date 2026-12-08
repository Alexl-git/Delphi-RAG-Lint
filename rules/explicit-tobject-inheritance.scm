; explicit-tobject-inheritance (1.67 RC-F1, research row #44): `TFoo = class(TObject)` -- every class
; already descends from TObject, so the parent list says nothing. A second parent (`class(TObject, IFoo)`),
; `class of TObject` (declMetaClass), `class helper for TObject` (declHelper) and `object` types (kObject)
; never match. Reported on the `class` keyword; the coded fixer (DRagLint.Fix.V167.RCF1) rewrites
; `class(TObject)` to `class` on that line and declines the short form `class(TObject);`, which would
; become a forward declaration.
((declClass (kClass) @k) @cls (#match? @cls "^(?i)class\\s*\\(\\s*(System\\.)?TObject\\s*\\)"))