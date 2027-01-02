; A directive that turns off range or overflow checking ({$R-}, {$Q-},
; {$RANGECHECKS OFF}, {$OVERFLOWCHECKS OFF}) should say WHY. The rule fires
; unless a comment ends the text just before the directive (a // line, a
; (* *) block or a { } comment that is not itself a directive) -- see
; exclude_if_preceded_by in the sidecar. Its last pattern (2.11) is a { } comment that begins before the 512 bytes the
; engine reads: they hold its end and no brace before it.
; FP-F3 (1.67): a comment that comes right after the directive documents it too
; (`{$OVERFLOWCHECKS OFF} { hash wraps mod 2^64 }`, MEASURE-ON: 1 FP). The
; directive reports only when its next sibling in the tree is not a comment, or
; when it is the last child; a directive followed by another directive still
; reports, once: the switch right behind another {$R-} / {$Q-} belongs to that
; one (2.8). Known FN: a comment on the NEXT line counts as well.
; 2.20: {$Q-} Inc(FVersion) {$Q+} is silent: one step of a counter between off and on again says itself why the check is off;
; so is the option block that the IDE writes into a .dpr (OPTIMIZATION stands right above).
((_ (pp) @warn . (_) @next)
  (#match? @warn "(?i)^\\{\\$\\s*((R|Q)-|(RANGECHECKS|OVERFLOWCHECKS)\\s+OFF)")
  (#not-match? @next "^(//|\\(\\*|\\{[^$])")
  ; FPFIX25-9: the IDE-generated .dpk header block is boilerplate (see checks-disabled-directive).
  (#not-in? @warn "package")
  (#not-harmless? @warn "counter-step"))
((_ (pp) @warn .)
  (#match? @warn "(?i)^\\{\\$\\s*((R|Q)-|(RANGECHECKS|OVERFLOWCHECKS)\\s+OFF)")
  (#not-in? @warn "package")
  (#not-harmless? @warn "counter-step"))