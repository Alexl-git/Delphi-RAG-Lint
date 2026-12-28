; A public data field on a class breaks encapsulation -- expose it through a
; property instead. Only 'public' sections are flagged; 'published' component
; fields on form classes are intentionally excluded to avoid noise.
;
; RECORDS are excluded (2026-10-13, ORM3 BASICS.PAS TMousePos): a record is a
; value type whose fields ARE its surface. The grammar parses record, class and
; object bodies all as declClass, so the only way to tell them apart here is the
; node's leading keyword -- hence the #not-match? on the whole declClass text.
; Legacy 'object' types stay flagged; they are class-like.
; Pinned by tests\autotest\run_public_field_records.ps1.
; FORM DESCENDANTS EXCLUDED (2026-12-21, DEBTRIAGE23, ORM3 SERVER sample: 7 of 20 findings):
; the IDE form template ships a public { Public declarations } section that holds the
; form's cross-form state, and the designer never offers a property wizard for it. A class whose
; ancestor list NAMES TForm / TCustomForm / TFrame / TCustomFrame / TDataModule (optionally unit-qualified,
; before any further ancestor or interface) is skipped. A form that derives from an intermediate base form is
; skipped too when the index PROVES the chain reaches one of them (2.4 DEBTAIL24:
; #not-declared-class-descends? walks type_ancestors through project base forms); with no
; index the rule fires as before. Pinned by DLTester areas v230debtriage23 and v240debtail24.
((declClass
  (declSection
    (kPublic)
    (declField name: (identifier) @warn))) @cls
  (#not-match? @cls "(?i)^(packed\\s+)?record\\b")
  ; FPFIX25-9: a class that declares NO method, constructor or property is a plain data holder
  ; (DTO / tree node): its fields ARE its surface, and a property per field is boilerplate.
  (#match? @cls "(?is)\\b(procedure|function|constructor|destructor|property|operator)\\b")
  (#not-match? @cls "(?i)^class\\s*\\(\\s*(Vcl\\.Forms\\.|FMX\\.Forms\\.|Forms\\.|Vcl\\.Controls\\.)?(TForm|TCustomForm|TFrame|TCustomFrame|TDataModule)\\s*[,)]")
  (#not-declared-class-descends? @cls "TForm" "TCustomForm" "TFrame" "TCustomFrame" "TDataModule")
  ; 2.11: a type nested in a private section is seen by its owner only
  (#not-in? @warn "declSection" "(?i)^(strict\\s+)?private\\b"))
; 2.8 PALGAP28: a class without an ancestor and without a visibility word: its fields are public. With an ancestor they may be
; published (TPersistent and its descendants), so such a class is left alone.
((declClass
  (declField name: (identifier) @warn)) @cls
  (#match? @cls "(?i)^class\\s+[a-z_]")
  (#not-match? @cls "(?i)^class\\s+helper\\b")
  (#match? @cls "(?is)\\b(procedure|function|constructor|destructor|property|operator)\\b")
  (#not-in? @warn "declSection" "(?i)^(strict\\s+)?private\\b"))
