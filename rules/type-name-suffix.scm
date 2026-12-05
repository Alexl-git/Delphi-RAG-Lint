; type-name-suffix (1.67 RC-P, PRO-GAPS P3.1; SonarDelphi AttributeName / HelperName): naming suffixes that
; type-name-prefix (prefixes only) does not check.
;   1. an attribute class -- its FIRST (direct) parent's name ends in Attribute, plain or unit-qualified -- whose
;      own name does not end in Attribute. A deeper descendant of TCustomAttribute through a differently named
;      base stays silent (AST only, FN accepted); a second parent (an interface) is not the ancestor.
;   2. a class / record helper whose name does not end in Helper.
; Both suffix tests ignore case. Reported on the type name.
((declType
   name: (identifier) @n
   type: (type (declClass (kClass) . parent: (typeref [(identifier) (typerefDot)] @p))))
 (#match? @p "(?i)Attribute$")
 (#not-match? @n "(?i)Attribute$"))
((declType
   name: (identifier) @n
   type: (declHelper))
 (#not-match? @n "(?i)Helper$"))