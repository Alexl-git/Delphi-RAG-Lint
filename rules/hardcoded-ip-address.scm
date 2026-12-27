; A hardcoded IPv4 address ties the code to one host/network. Read it from
; configuration.
;
; A DOTTED-QUAD VERSION IS NOT AN ADDRESS (2026-09-16). Four dot-separated
; integers in 0..255 is the shape of an IPv4 literal AND the shape of a great
; many version constants, and the VALUE cannot tell them apart -- but the
; declaration's NAME can. `YADF_MIN_VERSION = '1.0.6.6'` was reported as an
; address, and a rule that is wrong in a whole CATEGORY (every version const a
; codebase has) teaches people to skim it, which is the trust the lint-clean
; standard exists to protect. So: a literal inside a declConst whose name
; carries VERSION / VER (as a token or a suffix) is excluded; a const with a
; host-like name (SERVER_IP) still fires, and so does every non-const site.
; Pinned by tests\lint\hardcoded-ip-address.pas lines 7/8 (silent) vs 10 (fires).
;
; #not-in? is drag-lint's own predicate (DRagLint.Lint.QueryRules): "no
; ancestor of this node type whose name: field matches the regex". It walks
; parents, so it needs no knowledge of the syntactic context the literal sits
; in. Put it last: it runs only for matches that passed the cheaper #match?.
;
; 2.5 FPFIX25-5 -- TWO MORE SHAPES THAT ARE NOT A HOST. (1) LOOPBACK: 127.x.x.x names no host and no network, it is the
; machine itself, so `Host := '127.0.0.1'` / `pHost = '127.0.0.1'` ties the code to nothing. (2) The version rule above
; also covers the other places a version string sits: the target of an ASSIGNMENT whose name carries VERSION / VER
; (`FileVersion := '1.0.21.0'`) and an ARGUMENT of a call whose name carries it (`CheckVersion(x, '1.0.21.0')`). A non-loopback
; address in a host-like place (`Host := '10.1.2.3'`) still fires, and so does Server / Driver / Receiver / Resolver, which only
; end in the letters "ver" (2.5 SQLINJNEG25). Fixture: tests\dltester\areas\v250fpfix255.
; 2.8: an address is the whole literal, with an optional port or mask: an object identifier has more parts. 0.x, 255.255.x and
; the multicast range name no host of this network either.
((literalString) @warn
  (#match? @warn "^'((25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])\\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])([:/,;\\\\ ][^']*)?'$")
  (#not-match? @warn "^'(0\\.|127\\.|255\\.255\\.|22[4-9]\\.|23[0-9]\\.)")
  (#not-in? @warn "declConst" "(?i)(version|(^|_)ver(_|$)|ver$)")
  (#not-in? @warn "assignment" "(?i)(version|(^|_)ver(_|$)|(?<!ser)(?<!dri)(?<!cei)(?<!sol)ver$)")
  (#not-in? @warn "exprCall" "(?i)(version|(^|_)ver(_|$)|(?<!ser)(?<!dri)(?<!cei)(?<!sol)ver$)"))