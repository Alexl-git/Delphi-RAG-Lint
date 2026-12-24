; inherited-bare -- a BARE `inherited;` with no method name.
;
; v(ADP3 T4f, register K32). This query was, in full, `((inherited) @warn)`,
; which matches EVERY `inherited` node -- so `Result := inherited Fetch(pIndex);`
; raised the same finding as a genuinely bare `inherited;`, while the rule's own
; message (inherited-bare.json) and rules/README.md both said "bare".
;
; The grammar puts the method name INSIDE the node, so the captured TEXT is the
; discriminator: 'inherited' for the bare form, 'inherited Fetch(pIndex)' for the
; qualified one. Measured on a two-method fixture before the change (fires on
; both) and after (fires on the bare one only), plus a control predicate
; `(#match? @warn "F")` that fires on the QUALIFIED one ALONE -- which is what
; proves the node text really carries the name, rather than the rule having
; stopped firing for some other reason.
;
; The trailing `;?` is tolerated because whether the terminator falls inside the
; node is a grammar detail this rule should not depend on.
; FPFIX25-9 (O-FP2): in a method the class declares `virtual` / `override` the bare form is
; the same-signature call by construction (the compiler enforces it), so it is silent there; the
; finding stays for a method that is neither (a hiding constructor, a reintroduced method) where
; the ancestor's parameter list can differ. Same-file declaration lookup (see EvalVirtualMethod).
((inherited) @warn
  (#match? @warn "(?i)^inherited\\s*;?\\s*$")
  (#not-in-virtual-method? @warn)
  ; 2.6 FPFIX26-2: silent in a message method (the bare form is the only one), in a form's event handler (the form the IDE
  ; writes) and in a parameterless constructor. The compiler refuses the bare form over an ancestor routine with another
  ; parameter list (E2008), so what is left to verify is a routine whose ancestor may not have it at all.
  (#not-normal-inherited? @warn))
