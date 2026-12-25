; Comments containing TODO/FIXME/HACK/XXX/BUG markers flag work items
; that should be tracked in an issue tracker, not left in source.
;
; THE WORD BOUNDARIES ARE load-bearing. Without them "BUG" matches inside
; DEBUG -- so `{$IFDEF DEBUG}` commentary, `// DEBUG_MODE ...`, and every
; identifier of the form BUG_SOMETHING (test-case names are the common case)
; were reported as untracked work items. Measured on YADF 2026-08-13.
; `_` is a word character, which is what makes \b do the right thing for both
; DEBUG_MODE (no boundary before BUG) and BUG_DROPPED_INCLUDE (none after).
;
; The trailing \b also drops the plural "TODOs", which in practice only ever
; appears in prose ABOUT markers rather than in a marker itself -- YADF, whose
; job is emitting `// TODO -oYADF` into other people's code, is full of it.
;
; v160 FP-NOISE: POSITION, not just the word. A work item is a marker word that
; OPENS the comment (after `//`, `///`, `{` or `(*`), OPENS a line of a block
; comment, or is written as a work item anywhere in it: the word plus a colon
; (`... TODO: x`) or plus the IDE To-Do owner flag (`TODO -oName`). The same word
; in a SENTENCE about markers -- "leave it in place with a TODO", "the `//` TODO
; runs to the end of the line" -- is prose. YADF 1.59: 12 of 13 findings were that
; shape (INBOX-noise-audit-legacy-rules, FP-NOISE report). A marker quoted after
; `// ` inside another comment (a doc comment naming the marker the code writes)
; is excluded by the two look-behinds. Kept firing: a block-comment line that
; opens with the word, and every form the IDE's To-Do list recognises.
; 2.8: a line that opens with "TODO stubs", "TODO line above" or "BUG FIX (..)" is a sentence about one, not an open item.
((comment) @warn
  (#match? @warn "^(/+|[{]|[(][*])[\\s*!]*(TODO|FIXME|HACK|XXX|BUG)\\b(?!\\s+((stubs?|lines?|comments?|markers?)\\b|FIX(ED)?\\s*[(:]))|\\n[\\s*]*(TODO|FIXME|HACK|XXX|BUG)\\b(?!\\s+((stubs?|lines?|comments?|markers?)\\b|FIX(ED)?\\s*[(:]))|(?<!// )(?<!//)(?<!['`])\\b(TODO|FIXME|HACK|XXX|BUG)(:|\\s+-o)"))

; Merged todo-left (clippy todo!/unimplemented!): `raise ENotImplemented...`
; is an unfinished-work marker just like a TODO comment. Matches the raise of
; ENotImplemented.Create(..) or a bare ENotImplemented.
((raise (exprCall entity: (exprDot lhs: (identifier) @exc)) ) @warn
  (#eq? @exc "ENotImplemented")
  ; `raise ENotImplemented` as the body of a virtual / override method is the abstract-stub
  ; idiom (the subclass must override), not unfinished work. The declaration is in the class
  ; body, outside this pattern: see EvalVirtualMethod (QueryRules.pas), same-file lookup.
  (#not-in-virtual-method? @warn))
