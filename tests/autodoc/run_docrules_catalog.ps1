<#
  run_docrules_catalog.ps1 -- ADF Task 9 catalog LOCK for the two documentation
  rules (missing-doc from Task 7, doc-drift from Task 8).

  Locks, against `drag-lint rules --json`, that the milestone shipped BOTH rules
  with the exact flags the design mandates and that they grew the BUILT-IN rule
  count by EXACTLY 2 (pre-milestone builtins = 110, current = 112):
    * both present, source=builtin, category=documentation
    * doc-drift  default_enabled=true   (ON by default -- safe correctness signal)
    * missing-doc default_enabled=false (OFF by default, opt-in -- ADF Task 11b:
      fires 1302x on drag-lint's own first-run wave, too noisy to ship ON)
    * doc-drift  fixable=true     (its --fix repairs the mechanically-safe subset)
    * missing-doc fixable=true    (ADF Task 11c: SINGLE-FIX-ONLY -- its "Fix it"
      inserts a document-qname doc-comment for ONE targeted decl; EXCLUDED from
      the blanket batch. rules --json reports fixable=true so the IDE offers it.)
    * builtin rule count = 112  (= 110 pre-milestone + the 2 doc rules)

  Total-count note (enum-helper-generator milestone, Task 7, 2026-07-07): the
  builtin total below is 113 -- +1 on top of this suite's own 112 baseline --
  because Task 7 added `enum-helper-separate-units` (category=project-wide, NOT
  documentation, so it does not affect the documentation-category assertion
  below). Bumped here deliberately, per this file's own stated purpose of
  "accounting for" catalog additions rather than silently drifting.

  If someone flips a default, drops the fixable flag, or adds/removes a built-in
  without accounting for it, this suite fails -- the catalog is pinned.

  Run against the repo rules/ dir so the count is deterministic (scm rules are
  excluded from the built-in tally by filtering source=builtin).
#>
param([string]$Exe = '')
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$repo    = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$exePath = (Resolve-Path $Exe).Path
$rulesDir = Join-Path $repo 'rules'
$fail = 0
function Assert($name, $cond) {
  if ($cond) { Write-Host "PASS  $name" } else { Write-Host "FAIL  $name" -ForegroundColor Red; $script:fail++ }
}

$json = & { $ErrorActionPreference = 'Continue'; & $exePath rules --json --rules-dir $rulesDir 2>$null } | ConvertFrom-Json | ForEach-Object { $_ }
Assert 'rules --json has a rules array' ($null -ne $json.rules)

$md = $json.rules | Where-Object { $_.id -eq 'missing-doc' } | Select-Object -First 1
$dd = $json.rules | Where-Object { $_.id -eq 'doc-drift'   } | Select-Object -First 1

Assert 'missing-doc present'                    ($null -ne $md)
Assert 'doc-drift present'                       ($null -ne $dd)
if ($null -ne $md) {
  Assert 'missing-doc source=builtin'              ($md.source -eq 'builtin')
  Assert 'missing-doc category=documentation'      ($md.category -eq 'documentation')
  Assert 'missing-doc default_enabled=false (OFF)' ($md.default_enabled -eq $false)
  Assert 'missing-doc fixable=true (single-fix)'   ($md.fixable -eq $true)
}
if ($null -ne $dd) {
  Assert 'doc-drift source=builtin'              ($dd.source -eq 'builtin')
  Assert 'doc-drift category=documentation'      ($dd.category -eq 'documentation')
  Assert 'doc-drift default_enabled=true (ON)'   ($dd.default_enabled -eq $true)
  Assert 'doc-drift fixable=true'                ($dd.fixable -eq $true)
}

# 2026-08-07: the third documentation built-in gets the same lock as the other
# two, which is this file's whole purpose. severity=hint and default_enabled=true
# are BOTH the user's explicit ruling (the volume was put to them first), so they
# are pinned here rather than left to drift. fixable=false is not a default that
# was skipped: it is report-only by construction -- there is nothing a fix could
# write, since ruling D-3 is precisely that the meaning is not in the code.
$pn = $json.rules | Where-Object { $_.id -eq 'doc-param-no-description' } | Select-Object -First 1
Assert 'doc-param-no-description present'                 ($null -ne $pn)
if ($null -ne $pn) {
  Assert 'doc-param-no-description source=builtin'          ($pn.source -eq 'builtin')
  Assert 'doc-param-no-description category=documentation'  ($pn.category -eq 'documentation')
  Assert 'doc-param-no-description default_enabled=true'    ($pn.default_enabled -eq $true)
  # RAISED hint -> warning by user ruling 2026-08-09 ("If method has params and
  # they are not documented it should be reported as warning"), superseding the
  # hint chosen on 2026-08-07. Still pinned here rather than left to drift.
  Assert 'doc-param-no-description default_severity=warning' ($pn.default_severity -eq 'warning')
  Assert 'doc-param-no-description fixable=false'           ($pn.fixable -ne $true)
}

# 2026-08-09, same ruling: "If method doesn't have params and they are reported
# then it is an error." Its own id rather than a doc-drift special case, because
# one id cannot carry two severities without this catalogue lying about it.
$pns = $json.rules | Where-Object { $_.id -eq 'doc-param-not-in-signature' } | Select-Object -First 1
Assert 'doc-param-not-in-signature present'                ($null -ne $pns)
if ($null -ne $pns) {
  Assert 'doc-param-not-in-signature source=builtin'         ($pns.source -eq 'builtin')
  Assert 'doc-param-not-in-signature category=documentation' ($pns.category -eq 'documentation')
  Assert 'doc-param-not-in-signature default_enabled=true'   ($pns.default_enabled -eq $true)
  Assert 'doc-param-not-in-signature default_severity=error' ($pns.default_severity -eq 'error')
}

# Built-in count grew by EXACTLY 2 (110 pre-milestone -> 112), then +1 more
# (enum-helper-separate-units, Task 7, 2026-07-07) -> 113. See file header note.
# 2026-08-07: +1 -> 114, and the documentation category goes 2 -> 3, both from
# `doc-param-no-description` (a <param> tag present with an EMPTY body, at `hint`,
# ON by default -- user ruling, see PLAN-autodoc-and-backlog-2026-08-06 A4). This
# assertion going RED when that rule landed is the assertion working: a rule added
# to the catalogue without anyone deciding it belongs there is exactly what it is
# for. Both numbers are bumped together and deliberately.
# 2026-08-09: +1 -> 115, documentation 3 -> 4, from `doc-param-not-in-signature`
# (user ruling; see the block above). Bumped deliberately, together, for the same
# reason the 2026-08-07 bump was: a rule reaching the catalogue without anyone
# deciding it belongs there is exactly what these two numbers exist to catch.
$builtins = @($json.rules | Where-Object { $_.source -eq 'builtin' })
# 2026-08-12: +1 -> 116, and the naming category goes 9 -> 10, from
# `local-field-prefix` ("Local variable wears the field/param prefix"), added by
# 3fdefd9 on main when the naming rules were split. Verified against the catalog
# before matching the number: the delta is exactly that one id, and the
# documentation category is unchanged at 4.
# 2026-08-12 (b): +2 -> 118, from the dl:ok reviewed-marker landing:
# `review-marker-stale` and `review-marker-unused`, both category `review-markers`,
# both hint, both ON. They are meta-rules ABOUT the suppression mechanism, emitted
# by the central marker filter rather than by any checker. This assertion caught
# them on the first battery run after the change -- which is the tripwire doing its
# job, so it is bumped deliberately rather than loosened. Verified the delta is
# exactly those two ids and that `documentation` is still 4.
# 2026-08-14: +1 -> 119, documentation 4 -> 5, from `doc-orphan-block` (a managed
# facts block attached to no declaration). Both numbers bumped together and
# deliberately, and this tripwire caught it on the first battery run after the
# change -- which is the tripwire working, not a nuisance.
#
# Worth recording WHY this rule had to exist, because the obvious question is why
# doc-drift did not already cover it: doc-drift walks SYMBOLS, and an orphan block
# belongs to no symbol -- that is what makes it an orphan -- so it is invisible to
# doc-drift by construction, and so was every convergence gate built on doc-drift.
# Measured 2026-08-14: three YADF projects all reported "nothing to document" over
# source that already carried a stacked pair. Hence a FILE-level scan, and hence a
# fifth documentation-category rule rather than another doc-drift signal.
# 2026-08-28: 119 -> 120 with the addition of stat-gated-destructive
# 2026-08-30: 120 -> 121 with the addition of global-only-uses-edge (the
#             approved di-globals shape; project-wide, info, OFF by default)
# 2026-08-30 (b): 121 -> 123, from the coupling-census pair --
#             `duplicate-global-decl` (project-wide, warning, ON: the same
#             interface-level const or var name declared in two units, where
#             which one compiles depends on uses order) and
#             `uses-global-census` (project-wide, info, OFF by default: how
#             many of a used unit's globals this unit actually draws).
#             THIS ASSERTION CAUGHT BOTH on the first battery run after they
#             landed, which is the tripwire working: run_docs_sync_guard
#             polices the README/wiki counts and `rules --json` totals, but the
#             BUILT-IN split lives only here, so the two rule commits bumped
#             every documented number and still missed this one.
# 2026-09-23: 130 -> 131, from `enum-read-inside-with` (bug-patterns, warning,
#             ON by default: it needs a same-named with-target member AND the
#             index's enum_value binding at that position, so it cannot flood).
# 2026-09-23: 133 -> 135, from `review-marker-placeholder-hash` (review-markers,
#             hint, ON: a known rule id AND a hash no hash function produces --
#             1 site on this repo, 0 across DataCopy/YADF/ORM3's 282 dl:ok lines)
#             and `review-marker-reason-unreviewed` (review-markers, hint, OFF:
#             the REVIEWED stamp is new, so every older marker would report).
# 2026-09-28: 135 -> 136, from `cycle-participant-unit` (project-wide, info, OFF by
#             default: the per-unit view of circular-uses, NR-C1).
# 2026-10-14: 136 -> 137, from `confusable-identifier` (naming, warning, ON: two
#             declarations that differ only by underscores), added by 40fd41b2 on
#             2026-10-13 with the const-casing word-by-word rename. Verified the
#             delta is exactly that one id (RuleCatalog B() entries 136 at 298a9939
#             -> 137 now; nothing removed) and documentation stays 5. This tripwire
#             sat RED on main for a day before anyone read it -- and the message
#             below had said "133" while asserting 136 since 2026-09-28, so the
#             text is now derived from the same number the assertion checks.
# 2026-10-25: 137 -> 138, from `line-too-long` (structure, warning, ON: a line
#             over 1020 chars, owner ruling D3), added by 126d8da4 (W5-F2).
#             Verified the delta is exactly that one id (RuleCatalog B() entries
#             137 at ce007d31 -> 138 now; nothing removed; rules --json builtin
#             ids equal the B() list) and documentation stays 5.
# 2026-10-26: 141 -> 142, T-22: +unit-not-in-library (project-wide; reconcile-project
#             --to library). rules --json: 195 total, 142 builtin, 165 on.
# 2026-10-25: 138 -> 141, the X batch (1.35.0-alpha): +enum-bare-read-scoped (X4,
#             bug-patterns, warning, ON; reads symbols.directives = 'scopedenums'),
#             +platform-divergent-define (X5, project-wide, warning, ON) and
#             +enum-ordinal-persisted (X6, project-wide, warning, ON). rules --json:
#             194 total, 141 builtin, 53 scm, 164 on; documentation stays 5.
# 2026-09-23: 132 -> 133, from `ifdef-undefined-symbol` (project-wide, warning,
#             OFF by default: 175 findings on ORM3 CLIENT, all deliberate trace switches).
# 2026-09-23: 131 -> 132. assert-with-side-effect (INBOX 2026-09-23 rule 4):
#   BUILT-IN, project-wide, default_enabled=False -- a routine with a PROVEN
#   effect is called inside Assert, which release builds compile out.
# 2026-09-22: 128 -> 130. Interprocedural purity v2 (plan C6.1 Task 7), spec
#   section 14. Both BUILT-IN, both project-wide, both default_enabled=False:
#   discarded-effect-free-result -- a PROVEN effect-free value-returning routine
#     is called in statement position, so the call cannot do anything.
#   query-name-with-effect       -- a Get*/Is*/Has*/Find*/Can*/Should* routine
#     whose STORED effect summary proves an escaping effect.
#   They ship OFF pending a corpus audit, which as the 2026-09-10 note below
#   says does NOT affect this tally: it counts source=builtin regardless of
#   default state. THIS ASSERTION CAUGHT THE PAIR on the first run after they
#   landed -- README, INSTALL and six wiki pages had already been updated by
#   run_docs_sync_guard, and the BUILT-IN split is pinned only here.
# 2026-09-10: 126 -> 128. PLAN-lint-tree R1 and R2:
#   dfm-property-not-declared        -- a .dfm sets a property that the
#     component's class and its ancestors do not declare.
#   dependent-project-not-recompiled -- a dl:shared unit was changed after
#     another project that also compiles it last built.
# Both are BUILT-IN and project-wide. Both ship default_enabled=False pending
# the R3 audit, which does NOT affect this tally -- it counts source=builtin
# regardless of default state, and conflating the two is how an off-by-default
# rule goes missing from the split without anyone noticing.
# 2026-09-01: 125 -> 126. hardcoded-absolute-path stopped being an external
# .scm and became a BUILT-IN (B7): the query matched any drive-letter literal
# anywhere, so it needed a filesystem sink and a backward walk that a tree-sitter
# pattern cannot express. External count drops by one in the same change.
# 2026-08-31: 124 -> 125, from `review-marker-malformed` (review-markers,
#             hint, ON). A `dl:ok` naming something that is not a rule id used
#             to hit a bare `Continue` in the reporter, so it suppressed nothing
#             AND was reported by nothing -- 11 such markers in a real project
#             with 11 findings still firing and zero unused hints. THIS
#             ASSERTION CAUGHT THE NEW RULE on the first battery after it
#             landed, which is again the tripwire working: rules --json, the
#             README and six wiki pages were all updated, and the BUILT-IN
#             split is pinned only here.
# 2026-08-30 (d): count UNCHANGED at 124, but `global-only-uses-edge` and
#             `uses-global-census` flipped OFF -> ON by default on the owner's
#             ruling that every rule ships on unless it would flood. Logged here
#             because this file is the only place the BUILT-IN split is pinned,
#             and a default-state change is exactly the kind of thing that moves
#             finding counts without moving any documented number.
# 2026-08-30 (c): 123 -> 124, from `with-hides-outer-symbol` (bug-patterns,
#             warning, ON by default on the owner's explicit ruling). Measured
#             before it shipped: 8,241 findings on ORM3 server and 8,278 on
#             client, 0 on this repo, and a 30-site hand sample found every one
#             real -- they are one systematic defect, not noise. Every generated
#             `Assign`/`AssignTo` in ORM3 is written
#             `with Source as TmcFoo do fID := ID`, where BOTH names bind to
#             Source, so the method copies nothing.
# (INBOX-stat-gated-destructive-acts, a bug-patterns builtin). The count is
# pinned deliberately -- a builtin appearing or vanishing unnoticed is exactly
# what this line exists to catch -- so it is UPDATED with the change that moves
# it, never relaxed to a range.
# 142 -> 191 (2026-10-28, gaps-wave INT): +49 built-ins from the clippy/gap lanes, G8, taint T0-T2
# and INC3 -- the ids are RuleCatalog.pas B() rows absent on main cfd13660.
# 191 -> 196 (2026-10-28, INT-A): enum-ordinal-cast + unused-enum-value (B-ENUM),
# side-effect-in-short-circuit + property-getter-with-effect + ui-access-in-thread-transitive (B-EFFECT).
# 196 -> 197 (2026-10-30, 1.38 plan A): unit-missing-from-uses (project rule, lint-all).
# 197 -> 198 (2026-11-01, 1.40 unusedg): unused-global (project rule, lint-all).
# 198 -> 199 (2026-11-03, 1.42 enum): ancestor-not-in-project.
# 199 -> 205 (2026-11-04, 1.42 wave 3, all OFF): opaque-to-analysis, effect-free-in-loop-invariant, stream-buffer-after-free,
#   interfaced-object-nil-leak, identifier-case-mismatch, datamodule-form-global.
# 205 -> 214 (2026-11-06, 1.44.1, all ON): is-always-true, upcast-then-downcast, with-on-temporary, interface-holder-of-non-refcounted,
#   argument-narrows, init-order-hazard, finalization-after-dependency, heavy-initialization, global-set-in-initialization-never-freed.
# 214 -> 215 (2026-11-06, 1.45): ui-access-in-thread-typed
# 215 -> 220 (2026-11-07, 1.46, all OFF): parameter-type-too-wide, is-never-true, local-only-out-arg, dead-store-before-out-arg, by-value-arg-before-assignment
# 220 -> 221 (2026-11-08, 1.47 wave 148 lane PQ, OFF): quit-from-thread
# 221 -> 222 (2026-11-11, 152b lane RTTI, OFF): rtti-unavailable
# 222 -> 223 (2026-11-12, 152c lane INCR, ON): cycle-edge-in-include
# 223 -> 310 (2026-11-15, wave v151 / 1.51.0-alpha, 87 built-ins from the 39 lanes; = rules --json source=builtin vs 1.50 base):
#   anonymous-thread-not-started, asm-without-win64-variant, bidi-control, blocking-call-in-main-thread,
#   char-count-as-bytes, component-default-mismatch, component-fixed-pixels, component-hardcoded-color,
#   component-missing-free-notification, component-palette-icon, component-setter-without-invalidate,
#   contract-unit-declares-class, control-char, control-fixed-bounds, createprocess-readonly-commandline,
#   dataset-edit-without-post, default-parameter, destroy-called-directly, destructor-not-nil-safe,
#   dfm-circular-datasource, dfm-control-field-type-mismatch, dfm-duplicate-binding, dfm-master-without-fields,
#   dfm-required-field-without-control, dictionary-get-without-check, disallowed-dfm-property, dll-export-unsafe,
#   dunitx-test-without-assert, duplicate-interface-guid, equals-without-gethashcode, event-call-without-assigned,
#   except-handler-order, exception-freed, field-free-without-nil, field-ownership-unclear, file-header,
#   foreign-form-control-access, form-access-before-create, form-autocreate-and-manual, form-field-type-mismatch,
#   form-field-without-object, form-object-without-field, form-resource-missing, handle-leak, hardcoded-string,
#   inherited-form-handler-without-inherited, inherited-order, inherited-without-ancestor, inherited-wrong-method,
#   invisible-char, legacy-stack-queue, legacy-tlist, managed-type-raw-memory, message-handler-without-inherited,
#   method-order, missing-inherited-call, money-as-float, null-compare, ota-notifier-not-removed,
#   override-only-inherited, parallel-for-shared-write, pchar-of-temporary, processmessages-in-handler,
#   queue-nil-in-package, random-without-randomize, raw-memory-leak, registry-hklm-write,
#   self-as-interface-in-constructor, self-free-in-event-handler, stringlist-objects-leak, stringlist-unsorted,
#   synchronize-in-destructor, task-exception-unobserved, thread-loop-without-terminated, thread-unsafe-increment,
#   thread-use-after-free-on-terminate, threadvar-managed, tls-verification-disabled, todo-comment,
#   transaction-without-rollback, trivial-accessor, ui-call-in-console-or-service, unneeded-forward-declaration,
#   unrelated-class-cast, weak-cipher, write-only-property, writeln-in-gui-app
# 1.56: +19 -> 369 (README / CHANGELOG 1.56 '481 rules -- 369 built-in + 112 .scm'): 18 new built-ins
#   abstract-method-not-overridden, ambiguous-unit-reference, assignment-narrows, dfm-control-overlap,
#   dunitx-attribute-hygiene, field-could-be-local, handler-type-never-raised, lock-order-inversion,
#   math-single-overload, noreturn-contract, repeated-string-literal, variant-in-loop, class-passed-as-interface,
#   container-items-leak, taint-deserialization, taint-html-output, taint-log, dfm-god-handler
#   + fresh-instance-as-argument moved from .scm to built-in (MEM-B; .scm 113 -> 112).
# 1.61 DOCDRIFT: +1 -> 370 (doc-engine-refresh, split out of doc-drift).
# 1.62 INT: +3 -> 373 (data-clump, speculative-generality: Q2RULES; lookup-source-filtered: LOOKUP-LINT, OFF/opt-in).
# 1.63 INT: +3 -> 376 (replace-temp-with-query, primitive-obsession, derived-variable: Q2RULES2 G-60, OFF).
# 1.64 INT: +19 -> 395 (di-duplicate-registration, di-impl-not-implementing, di-registration-unreachable,
#   di-resolve-unregistered, di-registration-error-swallowed, di-resolve-in-loop, di-service-locator (D1 B1-B4 + D2 B5-B7);
#   R1 repo-caption-drift, repo-grid-column-unknown-field, repo-persistent-field-unknown, repo-required-not-honoured,
#   repo-size-drift, repo-update-table-drift; R2 repo-lookup-keyfields-drift, repo-lookup-dataset-missing;
#   NOUI form-no-ui-path; ENUMCAND used-as-enum; S1 sql-injection-format, weak-tls-version).
# 1.65 INT: +27 -> 422 (v165 built-ins: assign-override-unsafe-cast, catch-all-not-handled, division-by-zero-flow, enum-explicit-values-no-rtti,
#   enum-raw-literal, loop-index-exceeds-static-array, memory-op-count-exceeds-buffer, sql-add-without-clear, thread-configured-after-start,
#   thread-start-in-constructor, waitfor-synchronize-deadlock; 4 di-* (di-build-missing, di-captive-dependency, di-register-after-build,
#   di-resolve-in-hot-handler); 9 repo-* (constraint-without-message, derived-field-editable, displayformat-drift, enum-drift, field-unused,
#   generator-drift, handler-orphan, key-field-drift, visible-drift); const-group-enum, secret-literal-value, setfocus-in-formcreate).
# 1.66 INT: +17 -> 439 (RC-E: hardcoded-crypto-key, raise-in-except-without-inner, regex-redos-literal, double-checked-locking,
#   stream-position-not-reset, task-captures-modified-local, oncalcfields-sets-datafield, onchange-assigns-own-control;
#   R4: di-per-thread-in-task, di-registered-never-resolved, nested-try-depth, unused-label, negated-condition-with-else,
#   rsa-key-too-short, fixed-cipher-iv, cookie-without-secure; R5: variant-record-punning).
# 1.67 INT: +24 -> 463 (RC-G1: class-too-large, routine-nesting-depth; RC-G2: directive-not-restored, report-memory-leaks-in-release,
#   case-without-else; RC-G3: dunitx-expected-exception-without-fail, inline-declaration-captured-by-anonymous,
#   monitor-wait-not-in-loop, raise-in-hash-or-tostring; RC-G4: dfm-input-control-on-form-root, explicit-default-property-reference,
#   unused-guard-interface, dfm-component-unused; RC-F3: consecutive-declaration-section, empty-declaration-section,
#   uses-not-alphabetical; RC-G5: taint-format-string, taint-open-redirect, taint-regex-injection; RC-F2: superfluous-semicolon,
#   tab-character, trailing-whitespace; RC-F1: pascal-style-result; IB-D: ui-call-reachable-in-console-or-service).
# 1.67 INT: +4 -> 467 (DATAMOD-2: datamodule-too-large, datamodule-component-unused, datamodule-ui-unit-in-uses,
#   dataset-shared-by-unrelated-forms).
# 1.69 INT-ROLL5: +7 -> 478 (CONSTSTR: const-string-param-mutated; RC-H-1: 2 rules; SONAR-3: taint-ssrf;
#   RC-H-2: setlength-uninitialized-read, thread-writes-global-unlocked; READ169-ALIAS: interface-object-mixing-across-routines).
$ExpectedBuiltins = 395 + 27 + 17 + 28 + 4 + 9 + 1   # (+1 v170 TABLETOOLS calc-field-read-before-calculated) 1.64 baseline + 27 v165 + 17 v166 + 28 v167 + 4 v168 SCAGAPS (source-utf8-without-bom, source-non-ascii, param-name-mismatch, inherited-called-twice) + 9 v169 (incl. SONAR-4 secret-in-config-file, sent-not-handled)
Assert ("built-in rule count = {0} (118 + doc-orphan-block + stat-gated-destructive + global-only-uses-edge + duplicate-global-decl + uses-global-census + with-hides-outer-symbol + review-marker-malformed + hardcoded-absolute-path + dfm-property-not-declared + dependent-project-not-recompiled + discarded-effect-free-result + query-name-with-effect + enum-read-inside-with + assert-with-side-effect + ifdef-undefined-symbol + review-marker-placeholder-hash + review-marker-reason-unreviewed + cycle-participant-unit + confusable-identifier + line-too-long + enum-bare-read-scoped + platform-divergent-define + enum-ordinal-persisted + 49 gaps-wave built-ins + ancestor-not-in-project + 6 wave-3 rules + 87 wave-v151 built-ins + 12 net v152 built-ins (1.52 INT12: OWNGATED -1 by-value-arg-before-assignment, ATTRRULES +1 debug-display-placeholder + 2 net v153 FR-LINT built-ins: schema-maxlen-drift, schema-length-bound + 2 v154 SQL: sql-param-mismatch, query-in-loop + 6 v154 EXPR + 7 v154 DFM + 8 v154 FLOW + 3 v154 SCHEMA + 19 v156 (18 new + fresh-instance-as-argument from .scm) + 19 v164 (7 DI, 6 repo DFM, 2 repo lookup, form-no-ui-path, used-as-enum, 2 Sonar) + 27 v165 (11 flow/thread/enum/sql, 4 DI, 9 repo, const-group-enum, secret-literal-value, setfocus-in-formcreate) + 17 v166 (8 RC-E, 8 R4, variant-record-punning))); got {1}" -f $ExpectedBuiltins, $builtins.Count) ($builtins.Count -eq $ExpectedBuiltins)

$docBuiltins = @($builtins | Where-Object { $_.category -eq 'documentation' })
Assert ("exactly 9 documentation-category built-ins (1.52 DOCPOL: +doc-placeholder, +doc-malformed-summary; 1.61 DOCDRIFT: +doc-engine-refresh; 1.68 SCAGAPS: +param-name-mismatch); got {0}" -f $docBuiltins.Count) ($docBuiltins.Count -eq 9)

Write-Host ''
if ($fail -gt 0) { Write-Host "docrules-catalog: $fail FAIL" -ForegroundColor Red; exit 1 } else { Write-Host 'docrules-catalog: all pass' -ForegroundColor Green; exit 0 }
