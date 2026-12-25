; 2.8: silent when the unit switches the same check back later, which is what the message asks for.
; {$R-} / {$Q-} (range / overflow checks off) and {$J+} (writeable typed constants) turn off
; safety nets for everything after them (CWE-190, weak). {$R+}, {$R *.dfm} are silent.
((pp) @warn
  (#match? @warn "(?i)^\\{\\$(R|Q|RANGECHECKS|OVERFLOWCHECKS)\\s*(-|\\s+OFF)\\}|^\\{\\$(J\\+|WRITEABLECONST\\s+ON)\\}")
  ; FPFIX25-9: the {$RANGECHECKS OFF} / {$OVERFLOWCHECKS OFF} block the IDE writes into a package (.dpk) header
  ; is generated boilerplate, not a decision about checked code.
  (#not-in? @warn "package")
  (#not-harmless? @warn "restored-below"))
