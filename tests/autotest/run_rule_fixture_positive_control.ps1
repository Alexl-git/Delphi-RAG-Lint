<#
  run_rule_fixture_positive_control.ps1 -- A6: every rule needs a fixture that can FAIL.

  A rule with no tests\lint fixture that shows BOTH a hit (`<id> <line>`) and a
  non-hit (`!<id>` / `!<id> <line>`) can regress to "never fires" or "always
  fires" with every test green (feedback: every guard needs a positive control).
  This guard walks `rules --json` and demands, per rule id, >= 1 hit directive and
  >= 1 negative directive across tests\lint\*.expected.

  Three lists, each with a different contract:
    $Allowlist -- ids that legitimately cannot be a tests\lint per-file fixture
                  (project-wide / store-only rules tested by their own autotest
                  runner) OR parked gaps that existed on 2026-10-27. A listed id that
                  now HAS a hit+non-hit fixture is a FAIL ("remove it"): the list
                  may only shrink.
    $Pending   -- the 43 ids of the clippy-parity wave (plan
                  docs\superpowers\plans\2026-10-27-clippy-rules-plan.md). Each lane
                  adds its fixtures; integration step 4 EMPTIES this list. A pending
                  id that already has fixtures only warns, so lanes may merge first.
  Positive control: a fabricated id with no fixture is run through the same
  predicate and MUST be rejected; if it is not, the guard itself is broken.

  Usage: pwsh -File tests\autotest\run_rule_fixture_positive_control.ps1 [-Exe path\to\drag-lint.exe]  (default: third_party\dll-win64\drag-lint.exe; exit 2 with a message when it is missing)
#>
[CmdletBinding()]
param([string]$Exe = 'third_party\dll-win64\drag-lint.exe')
$ErrorActionPreference = 'Stop'
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Set-Location $Repo
if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "FAIL  engine not found: $Exe -- build it or pass -Exe <path\drag-lint.exe>" -ForegroundColor Red; exit 2 }
$exePath = (Resolve-Path $Exe).Path
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { Write-Host "PASS  $Name" } else { Write-Host "FAIL  $Name $Detail" -ForegroundColor Red; $script:Failed = $true }
}

# Parked gaps measured 2026-10-27 (L0): ids with no hit+non-hit pair in tests\lint\*.expected. Project-wide / store-only
# rules are covered by their own tests\autotest\run_*.ps1 runner; the rest are legacy gaps owed a fixture. The list may only
# shrink (P4 fails an entry that gained a fixture).
# v151 INT: deprecated-rtl-function, review-marker-malformed and unsafe-string-api gained tests\lint hit + non-hit fixtures in v151 -> removed (P4).
$Allowlist = @(
    'abstract-method-instantiation', 'boolean-comparison-true',
    'case-magic-numbers', 'circular-uses', 'classname-string-compare',
    'confusable-identifier', 'const-casing', 'cycle-participant-unit', 'deep-inheritance',
    'deep-nesting', 'dependent-project-not-recompiled',
    'dfm-event-handler-missing', 'dfm-password-edit-unmasked', 'dfm-property-not-declared',
    'discarded-effect-free-result', 'doc-drift', 'doc-orphan-block',
    'doc-param-no-description', 'doc-param-not-in-signature', 'duplicate-global-decl',
    'empty-procedure-body', 'enum-bare-read-scoped', 'enum-helper-separate-units',
    'enum-ordinal-persisted', 'fan-in', 'fan-out', 'feature-envy',
    'global-only-uses-edge', 'god-class', 'goto-statement', 'high-coupling',
    'high-response', 'inline-assembly',
    'instability', 'interface-reference-cycle',
    'layering-violation', 'line-too-long', 'low-cohesion', 'method-too-long',
    'middle-man', 'missing-doc', 'nested-with', 'outputdebugstring', 'parser-error',
    'query-name-with-effect',
    'repeated-type-switch', 'review-marker-placeholder-hash',
    'review-marker-reason-unreviewed', 'review-marker-stale', 'review-marker-unused',
    'stat-gated-destructive', 'too-many-children', 'too-many-locals', 'unbalanced-begin-end',
    'unit-not-in-dpr', 'unit-not-in-library', 'unit-too-large', 'unused-local',
    'unused-private-member', 'unused-public-symbol', 'unused-unit-in-uses', 'uses-movable-to-implementation',
    'virtual-never-overridden',
    'used-unit-not-resolvable', 'uses-global-census', 'with-hides-outer-symbol', 'with-statement',
    'writeln-in-source'
)
# Store-backed / project-wide ids whose fixtures live in their own runner, not in tests\lint (added by INT lane IPC):
#   taint-*                       -> tests\autotest\run_taint_rules.ps1 + run_taint_library.ps1 (tests\lint-project\taint*)
#   duplicate-unit-on-search-path -> the DLTester twin tests\dltester\areas\t2e2\DLT.T2e2.DuplicateUnitOnSearchPath.pas (runner retired 1.70)
#   pp-unresolved-if              -> tests\autotest\run_index_pp_consts.ps1
$Allowlist += @('taint-sql-injection', 'taint-command-injection', 'taint-path-traversal',
    'duplicate-unit-on-search-path', 'pp-unresolved-if')
# unused-enum-value -> tests\lint-project\unused-enum-value\run_unused_enum_value.ps1 (project rule, lane B-ENUM)
$Allowlist += @('unused-enum-value')
# doc-engine-refresh -> tests\autotest\run_v161_docdrift_split.ps1 (store-backed doc rule split out of doc-drift, 1.61 DOCDRIFT)
$Allowlist += @('doc-engine-refresh')
# lookup-source-filtered -> tests\autotest\run_fieldrepo_lookup_filtered_rule.ps1 (store-backed OFF/opt-in rule over a project DFM + repository; its runner holds the hit, the no-marker control and the opt-in check, 1.62 LOOKUP-LINT)
$Allowlist += @('lookup-source-filtered')
# unused-global -> tests\lint-project\unused-global\run_unused_global.ps1 (project rule, 1.40 lane unusedg)
$Allowlist += @('unused-global')
# Project rule over the .dproj and the index, not a per-file fixture: its own guard holds the fixture and RED control.
$Allowlist += @('ancestor-not-in-project')
#   side-effect-in-short-circuit, property-getter-with-effect, ui-access-in-thread-transitive
#     -> tests\lint-project\effect-rules\run_effect_rules.ps1 (lane B-EFFECT, 1.37.0)
$Allowlist += @('side-effect-in-short-circuit', 'property-getter-with-effect', 'ui-access-in-thread-transitive', 'effect-free-in-loop-invariant')
# ui-access-in-thread-typed -> tests\lint-project\ui-thread-typed\run_ui_thread_typed.ps1 (project rule on ref_types, needs a library DB; 1.45 lane uithread)
$Allowlist += @('ui-access-in-thread-typed')
# quit-from-thread -> tests\lint-project\quit-from-thread\run_quit_from_thread.ps1 (same walk as ui-access-in-thread-typed, needs a library DB; 1.47 wave 148 lane PQ)
$Allowlist += @('quit-from-thread')
# ui-call-reachable-in-console-or-service -> DLTester area uireach (tests\dltester\areas\uireach, 27 tests: REACH / HOST / DIRECT hits + controls; lint-all-only index walk, 1.67 IB-D)
$Allowlist += @('ui-call-reachable-in-console-or-service')
# by-value-arg-before-assignment: folded into used-before-assignment in 1.52 EX1 (guard tests\autotest\run_v152_BK-OWNGATED.ps1); id removed.
# The clippy-parity wave is fully fixtured (tests\lint) and integrated; the list is kept empty so a future wave can reuse it.
$Pending = @()

# Store/project-bound rules cannot be a tests\lint per-file fixture (that harness runs `lint <file>` with no store). Each is
# covered by its OWN runner; the guard accepts the runner only if it exists, names the id, and carries a
# `# positive-control: <id>` marker on a line of its hit arm (so removing the hit arm, or the runner, turns P6/P3 RED).
$OwnRunner = @{
    'container-items-leak' = 'tests\autotest\run_v156_MEMA.ps1'
    'fresh-instance-as-argument' = 'tests\autotest\run_v156_MEMB.ps1'
    'class-passed-as-interface' = 'tests\autotest\run_v156_MEMB.ps1'
    'noreturn-contract' = 'tests\autotest\run_v156_FA1.ps1'
    'math-single-overload' = 'tests\autotest\run_v156_G32.ps1'
    'dfm-god-handler' = 'tests\autotest\run_v156_DFMR.ps1'
    'dfm-control-overlap' = 'tests\autotest\run_v156_DFMR.ps1'
    'enum-read-inside-with'     = 'tests\autotest\run_enum_read_inside_with.ps1'
    'ifdef-undefined-symbol'    = 'tests\autotest\run_ifdef_undefined_symbol.ps1'
    'platform-divergent-define' = 'tests\autotest\run_platform_divergent_define.ps1'
    'assert-with-side-effect'   = 'tests\lint-project\assert-side-effect\run_assert_side_effect.ps1'
    'unit-missing-from-uses'    = 'tests\autotest\run_unit_missing_from_uses.ps1'
    'read-never-assigned'       = 'tests\lint-project\read-never-assigned\run_read_never_assigned.ps1'
    'opaque-to-analysis'        = 'tests\autotest\run_opaque_to_analysis.ps1'
    'datamodule-form-global'    = 'tests\lint-project\datamodule-form-global\run_datamodule_form_global.ps1'
    'sql-param-mismatch'        = 'tests\autotest\run_v154_SQL.ps1'
    'query-in-loop'             = 'tests\autotest\run_v154_SQL.ps1'
    'duplicate-logical-operand' = 'tests\autotest\run_v154_EXPR.ps1'
    'contradictory-condition' = 'tests\autotest\run_v154_EXPR.ps1'
    'boolean-comparison-precedence' = 'tests\autotest\run_v154_EXPR.ps1'
    'function-name-reads-itself' = 'tests\autotest\run_v154_EXPR.ps1'
    'warnings-off-not-restored' = 'tests\autotest\run_v154_EXPR.ps1'
    'homoglyph-identifier' = 'tests\autotest\run_v154_EXPR.ps1'
    'dfm-duplicate-tab-order' = 'tests\autotest\run_v154_DFM.ps1'
    'dfm-conflicting-accelerator' = 'tests\autotest\run_v154_DFM.ps1'
    'dfm-conflicting-shortcut' = 'tests\autotest\run_v154_DFM.ps1'
    'dfm-action-and-onclick' = 'tests\autotest\run_v154_DFM.ps1'
    'db-component-on-form' = 'tests\autotest\run_v154_DFM.ps1'
    'dfm-default-component-name' = 'tests\autotest\run_v154_DFM.ps1'
    'dfm-hint-inactive' = 'tests\autotest\run_v154_DFM.ps1'
    'managed-result-read-first' = 'tests\autotest\run_v154_FLOW.ps1'
    'same-variable-two-var-params' = 'tests\autotest\run_v154_FLOW.ps1'
    'address-of-nested-routine' = 'tests\autotest\run_v154_FLOW.ps1'
    'var-param-never-written' = 'tests\autotest\run_v154_FLOW.ps1'
    'value-param-assigned' = 'tests\autotest\run_v154_FLOW.ps1'
    'constant-return' = 'tests\autotest\run_v154_FLOW.ps1'
    'redundant-field-init' = 'tests\autotest\run_v154_FLOW.ps1'
    'absolute-overlay' = 'tests\autotest\run_v154_FLOW.ps1'
    'schema-unknown-column' = 'tests\autotest\run_v154_SCHEMA.ps1'
    'schema-type-mismatch' = 'tests\autotest\run_v154_SCHEMA.ps1'
    'schema-required-not-set' = 'tests\autotest\run_v154_SCHEMA.ps1'
    'schema-length-bound'       = 'tests\autotest\run_lint_schema_rules.ps1'
    'schema-maxlen-drift'       = 'tests\autotest\run_lint_schema_rules.ps1'
    'rtti-unavailable'          = 'tests\lint-project\rtti-unavailable\run_rtti_unavailable.ps1'
    'cycle-edge-in-include'     = 'tests\lint-project\cycle-edge-in-include\run_cycle_edge_in_include.ps1'
    'global-set-in-initialization-never-freed' = 'tests\lint-project\global-set-in-initialization-never-freed\run_global_set_in_initialization_never_freed.ps1'
    'parameter-type-too-wide' = 'tests\lint-project\parameter-type-too-wide\run_parameter_type_too_wide.ps1'
    'heavy-initialization' = 'tests\lint-project\heavy-initialization\run_heavy_initialization.ps1'
    'finalization-after-dependency' = 'tests\lint-project\finalization-after-dependency\run_finalization_after_dependency.ps1'
    'init-order-hazard' = 'tests\lint-project\init-order-hazard\run_init_order_hazard.ps1'
    'upcast-then-downcast'      = 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    'with-on-temporary'         = 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    'interface-holder-of-non-refcounted'= 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    'argument-narrows'          = 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    'is-always-true'            = 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    'is-never-true'             = 'tests\lint-project\ref-type-rules\run_ref_type_rules.ps1'
    # v151 built-ins whose fixture is a byte-level or form+DFM project, so their own runner holds hit + non-hit:
    'bidi-control'              = 'tests\autotest\run_v151_TXT_chars.ps1'
    'invisible-char'            = 'tests\autotest\run_v151_TXT_chars.ps1'
    'control-char'              = 'tests\autotest\run_v151_TXT_chars.ps1'
    'file-header'               = 'tests\autotest\run_v151_TXT_chars.ps1'
    'inherited-form-handler-without-inherited' = 'tests\autotest\run_v151_DFMA_form_rules.ps1'
    'form-access-before-create' = 'tests\autotest\run_v151_DFMA_form_rules.ps1'
    'form-autocreate-and-manual'= 'tests\autotest\run_v151_DFMA_form_rules.ps1'
    'foreign-form-control-access' = 'tests\autotest\run_v151_DFMA_form_rules.ps1'
    'random-without-randomize'  = 'tests\autotest\run_v151_RTL-COLL_random-without-randomize.ps1'
    # v152 rules whose fixture is store-backed or a project, held by their lane runner (BK-VERIFY mapped them):
    'doc-placeholder'           = 'tests\autotest\run_v152_DOCPOL.ps1'
    'doc-malformed-summary'     = 'tests\autotest\run_v152_DOCPOL.ps1'
    'rule-skipped-budget'       = 'tests\autotest\run_v152_BUDGET.ps1'
    'member-could-be-private'   = 'tests\autotest\run_v152_ATLB.ps1'
    'debug-display-placeholder' = 'tests\autotest\run_v152_BK-ATTRRULES.ps1'
    'unit-used-by-no-unit'      = 'tests\autotest\run_v152_PROJ2.ps1'
    'extract-constant'          = 'tests\autotest\run_v152_XCONST_fix.ps1'
    'review-marker-remeasured'  = 'tests\autotest\run_v152_MARK_remeasured.ps1'
    # v156 INT-FINAL: lane runners that already hold hit + non-hit arms; marker lines added to the runners where missing
    'abstract-method-not-overridden' = 'tests\autotest\run_v156_OOA2.ps1'
    'ambiguous-unit-reference' = 'tests\autotest\run_v156_OOA1.ps1'
    'assignment-narrows' = 'tests\autotest\run_v156_OOA1.ps1'
    'dunitx-attribute-hygiene' = 'tests\autotest\run_v156_OOB2.ps1'
    'field-could-be-local' = 'tests\autotest\run_v156_OOB1.ps1'
    'handler-type-never-raised' = 'tests\autotest\run_v156_OOA2.ps1'
    'lock-order-inversion' = 'tests\autotest\run_v156_THR-R.ps1'
    'repeated-string-literal' = 'tests\autotest\run_v156_OOB1.ps1'
    'taint-deserialization' = 'tests\autotest\run_v156_TAINT1.ps1'
    'taint-html-output' = 'tests\autotest\run_v156_TAINT1.ps1'
    'taint-log' = 'tests\autotest\run_v156_TAINT1.ps1'
    'taint-format-string' = 'tests\autotest\run_v167_RCG5.ps1'
    'taint-open-redirect' = 'tests\autotest\run_v167_RCG5.ps1'
    'taint-regex-injection' = 'tests\autotest\run_v167_RCG5.ps1'
    'variant-in-loop' = 'tests\autotest\run_v156_OOB2.ps1'
    'data-clump' = 'tests\autotest\run_q2rules.ps1'
    'speculative-generality' = 'tests\autotest\run_q2rules.ps1'
    'replace-temp-with-query' = 'tests\autotest\run_v163_q2rules2.ps1'
    'primitive-obsession' = 'tests\autotest\run_v163_q2rules2.ps1'
    'derived-variable' = 'tests\autotest\run_v163_q2rules2.ps1'
    # v164 lanes (INT-164): each rule's own lane runner carries its trigger + control fixtures.
    'di-resolve-unregistered' = 'tests\autotest\run_v164_di_project.ps1'
    'di-duplicate-registration' = 'tests\autotest\run_v164_di_project.ps1'
    'di-registration-unreachable' = 'tests\autotest\run_v164_di_project.ps1'
    'di-impl-not-implementing' = 'tests\autotest\run_v164_di_project.ps1'
    'di-resolve-in-loop' = 'tests\autotest\run_v164_D2_di_ast.ps1'
    'di-service-locator' = 'tests\autotest\run_v164_D2_di_ast.ps1'
    'di-registration-error-swallowed' = 'tests\autotest\run_v164_D2_di_ast.ps1'
    'sql-injection-format' = 'tests\autotest\run_v164_S1_sonar.ps1'
    'weak-tls-version' = 'tests\autotest\run_v164_S1_sonar.ps1'
    'form-no-ui-path' = 'tests\autotest\run_v164_NOUI.ps1'
    'used-as-enum' = 'tests\autotest\run_v164_enumcand.ps1'
    'enum-raw-literal' = 'tests\autotest\run_v165_enumrules.ps1'
    'enum-explicit-values-no-rtti' = 'tests\autotest\run_v165_enumrules.ps1'
    'const-group-enum' = 'tests\autotest\run_v165_enumrules.ps1'
    'repo-caption-drift' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-grid-column-unknown-field' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-persistent-field-unknown' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-required-not-honoured' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-size-drift' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-update-table-drift' = 'tests\autotest\run_v164_R1_repodfm.ps1'
    'repo-lookup-keyfields-drift' = 'tests\autotest\run_v164_R2_repolookup.ps1'
    'repo-lookup-dataset-missing' = 'tests\autotest\run_v164_R2_repolookup.ps1'
    'assign-override-unsafe-cast' = 'tests\autotest\run_v165_RCC.ps1'
    'loop-index-exceeds-static-array' = 'tests\autotest\run_v165_RCD.ps1'
    'setfocus-in-formcreate' = 'tests\autotest\run_v165_RCD.ps1'
    'memory-op-count-exceeds-buffer' = 'tests\autotest\run_v165_RCA.ps1'
    'sql-add-without-clear' = 'tests\autotest\run_v165_RCA.ps1'
    'thread-configured-after-start' = 'tests\autotest\run_v165_RCB.ps1'
    'thread-start-in-constructor' = 'tests\autotest\run_v165_RCB.ps1'
    'waitfor-synchronize-deadlock' = 'tests\autotest\run_v165_RCB.ps1'
    'di-captive-dependency' = 'tests\autotest\run_v165_di_captive.ps1'
    'di-build-missing' = 'tests\autotest\run_v165_D3b_di_ext.ps1'
    'cookie-without-secure' = 'tests\autotest\run_v166_R4_rules.ps1'
    'di-per-thread-in-task' = 'tests\autotest\run_v166_R4_rules.ps1'
    'di-registered-never-resolved' = 'tests\autotest\run_v166_R4_rules.ps1'
    'fixed-cipher-iv' = 'tests\autotest\run_v166_R4_rules.ps1'
    'negated-condition-with-else' = 'tests\autotest\run_v166_R4_rules.ps1'
    'nested-try-depth' = 'tests\autotest\run_v166_R4_rules.ps1'
    'rsa-key-too-short' = 'tests\autotest\run_v166_R4_rules.ps1'
    'unused-label' = 'tests\autotest\run_v166_R4_rules.ps1'
    'class-too-large' = 'tests\autotest\run_v167_RCG1_rules.ps1'
    'routine-nesting-depth' = 'tests\autotest\run_v167_RCG1_rules.ps1'
    'directive-not-restored' = 'tests\autotest\run_v167_RCG2_rules.ps1'
    'report-memory-leaks-in-release' = 'tests\autotest\run_v167_RCG2_rules.ps1'
    'case-without-else' = 'tests\autotest\run_v167_RCG2_rules.ps1'
    'consecutive-declaration-section' = 'tests\autotest\run_v167_RCF3.ps1'
    'uses-not-alphabetical' = 'tests\autotest\run_v167_RCF3.ps1'
    'hardcoded-crypto-key' = 'tests\autotest\run_v166_RCE1.ps1'
    'raise-in-except-without-inner' = 'tests\autotest\run_v166_RCE1.ps1'
    'regex-redos-literal' = 'tests\autotest\run_v166_RCE1.ps1'
    'double-checked-locking' = 'tests\autotest\run_v166_RCE2.ps1'
    'stream-position-not-reset' = 'tests\autotest\run_v166_RCE2.ps1'
    'task-captures-modified-local' = 'tests\autotest\run_v166_RCE2.ps1'
    'oncalcfields-sets-datafield' = 'tests\autotest\run_v166_RCE2.ps1'
    'onchange-assigns-own-control' = 'tests\autotest\run_v166_RCE2.ps1'
    'di-register-after-build' = 'tests\autotest\run_v165_D3b_di_ext.ps1'
    'di-resolve-in-hot-handler' = 'tests\autotest\run_v165_D3b_di_ext.ps1'
    'repo-derived-field-editable' = 'tests\autotest\run_v165_R3a_repoext.ps1'
    'repo-handler-orphan' = 'tests\autotest\run_v165_R3a_repoext.ps1'
    'repo-key-field-drift' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-generator-drift' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-enum-drift' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-displayformat-drift' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-visible-drift' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-field-unused' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'repo-constraint-without-message' = 'tests\autotest\run_v165_R3b_repoext2.ps1'
    'secret-literal-value' = 'tests\autotest\run_v165_S2a_sonar2.ps1'
    'catch-all-not-handled' = 'tests\autotest\run_v165_S2a_sonar2.ps1'
    'division-by-zero-flow' = 'tests\autotest\run_v165_S2b_divzflow.ps1'
    'variant-record-punning' = 'tests\autotest\run_v166_R5_variant_punning.ps1'
    'dunitx-expected-exception-without-fail' = 'tests\autotest\run_v167_RCG3_rules.ps1'
    'inline-declaration-captured-by-anonymous' = 'tests\autotest\run_v167_RCG3_rules.ps1'
    'monitor-wait-not-in-loop' = 'tests\autotest\run_v167_RCG3_rules.ps1'
    'raise-in-hash-or-tostring' = 'tests\autotest\run_v167_RCG3_rules.ps1'
    'dfm-input-control-on-form-root' = 'tests\autotest\run_v167_RCG4_rules.ps1'
    'explicit-default-property-reference' = 'tests\autotest\run_v167_RCG4_rules.ps1'
    'unused-guard-interface' = 'tests\autotest\run_v167_RCG4_rules.ps1'
    'dfm-component-unused' = 'tests\autotest\run_v167_RCG4_rules.ps1'
    'datamodule-too-large' = 'tests\autotest\run_v167_DATAMOD2.ps1'
    'datamodule-component-unused' = 'tests\autotest\run_v167_DATAMOD2.ps1'
    'datamodule-ui-unit-in-uses' = 'tests\autotest\run_v167_DATAMOD2.ps1'
    'dataset-shared-by-unrelated-forms' = 'tests\autotest\run_v167_DATAMOD2.ps1'
    # 1.68 SCAGAPS: byte-level rules -- a tests\lint fixture would need non-ASCII bytes (encoding guard exempts only 5 named files); run_v151_TXT_chars.ps1 builds them at run time
    'source-utf8-without-bom' = 'tests\autotest\run_v151_TXT_chars.ps1'
    'source-non-ascii' = 'tests\autotest\run_v151_TXT_chars.ps1'
    # 1.69 INT-ROLL2: DLTester-only lanes (no PS runner): the twin unit holds the fixture and the hit arm; its marker is a // line
    'const-string-param-mutated' = 'tests\dltester\areas\v169conststr\DLT.V169conststr.ConstStrParamMutated.pas'
    'calc-field-read-before-calculated' = 'tests\dltester\areas\v170tabletools\DLT.V170tabletools.CalcOrder.pas'
    'implicit-ansi-string-conversion' = 'tests\dltester\areas\v169rch1\DLT.V169RcH1.Rules.pas'
    'inconsistent-lock-protection' = 'tests\dltester\areas\v169rch1\DLT.V169RcH1.Rules.pas'
    'setlength-uninitialized-read' = 'tests\dltester\areas\v169rch2\DLT.V169RcH2.Rules.pas'
    'thread-writes-global-unlocked' = 'tests\dltester\areas\v169rch2\DLT.V169RcH2.Rules.pas'
    # 1.69 INT-ROLL3b: SONAR-2 / SONAR-3 DLTester-only lanes
    'empty-db-password' = 'tests\dltester\areas\v169sonar2\DLT.V169sonar2.Rules.pas'
    'process-bare-exe-name' = 'tests\dltester\areas\v169sonar2\DLT.V169sonar2.Rules.pas'
    'cleartext-protocol' = 'tests\dltester\areas\v169sonar2\DLT.V169sonar2.Rules.pas'
    'taint-ssrf' = 'tests\dltester\areas\v169sonar3\DLT.V169sonar3.Ssrf.pas'
    'cookie-not-secure' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'cookie-not-httponly' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'cors-allow-any-origin' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'server-header-version' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'password-hash-no-salt' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'rsa-weak-padding' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Rules.pas'
    'secret-in-config-file' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Project.pas'
    'sent-not-handled' = 'tests\dltester\areas\v169sonar4\DLT.V169sonar4.Project.pas'
    'weak-hash' = 'tests\dltester\areas\v170sonarcrypto\DLT.V170sonarcrypto.Rules.pas'
    'seeded-csprng' = 'tests\dltester\areas\v170sonarcrypto\DLT.V170sonarcrypto.Rules.pas'
    'crypto-key-too-short' = 'tests\dltester\areas\v170sonarcrypto\DLT.V170sonarcrypto.Rules.pas'
    'predictable-cipher-iv' = 'tests\dltester\areas\v170sonarcrypto\DLT.V170sonarcrypto.Rules.pas'
    'web-route-any-method' = 'tests\dltester\areas\v170sonarcrypto\DLT.V170sonarcrypto.Rules.pas'
    # 1.69 READ169-ALIAS: needs --db over an index with the 1.69 alias facts; the DLTester area indexes its fixture
    'interface-object-mixing-across-routines' = 'tests\dltester\areas\v169aliasrule\DLT.V169AliasRule.Rules.pas'
}
function HasOwnRunner([string]$Id, [hashtable]$Map = $OwnRunner) {
  if (-not $Map.ContainsKey($Id)) { return $false }
  $path = Join-Path $Repo $Map[$Id]
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  $txt = [IO.File]::ReadAllText($path)
  return $txt.Contains($Id) -and ($txt -match ('(?m)^\s*(?:#|//)\s*positive-control:\s*' + [regex]::Escape($Id) + '\s*$'))
}
# --- collect directives from every fixture ---
$hits = @{}; $negs = @{}
foreach ($f in Get-ChildItem (Join-Path $Repo 'tests\lint') -Filter '*.expected') {
  foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
    $l = $line.Trim()
    if ($l -eq '' -or $l.StartsWith('#') -or $l -eq 'none') { continue }
    if ($l.StartsWith('!')) {
      $id = ($l.Substring(1) -split '\s+')[0]
      $negs[$id] = 1 + [int]$negs[$id]
    } else {
      $parts = $l -split '\s+'
      if ($parts.Count -ge 2 -and $parts[1] -match '^\d+$') { $hits[$parts[0]] = 1 + [int]$hits[$parts[0]] }
    }
  }
}
function HasFixture([string]$Id) { return ((([int]$hits[$Id]) -ge 1) -and (([int]$negs[$Id]) -ge 1)) -or (HasOwnRunner $Id) }

$ids = @((& { $ErrorActionPreference = 'Continue'; & $exePath rules --json --rules-dir (Join-Path $Repo 'rules') 2>$null } | Out-String | ConvertFrom-Json | ForEach-Object { $_ }).rules | ForEach-Object { $_.id })
Check 'P0 CONTROL: rule catalogue parsed' ($ids.Count -gt 100) "($($ids.Count) id(s))"
Check 'P0 CONTROL: fixtures parsed' ($hits.Count -gt 50) "($($hits.Count) id(s) with hits)"

# positive control: the predicate must reject an id that has no fixture
$fake = 'zz-fake-rule-without-fixture'
Check 'P1 POSITIVE CONTROL: a fake id without a fixture is rejected' (-not (HasFixture $fake)) 'the predicate accepts everything -- the guard is vacuous'
Check 'P1 POSITIVE CONTROL: a fake id is neither allowlisted nor pending' (($Allowlist -notcontains $fake) -and ($Pending -notcontains $fake)) ''
$ctlOk = $true
foreach ($id in $ids) {
  if (HasFixture $id) { continue }
  if (($Allowlist -contains $id) -or ($Pending -contains $id)) { continue }
  $ctlOk = $false
}
# the fake id, appended to the catalogue, MUST make the main loop fail
$withFake = @($ids) + $fake
$fakeFlagged = @($withFake | Where-Object { -not (HasFixture $_) -and ($Allowlist -notcontains $_) -and ($Pending -notcontains $_) }) -contains $fake
Check 'P2 POSITIVE CONTROL: the loop flags a fake catalogue id' $fakeFlagged ''

$missing = @($ids | Where-Object { -not (HasFixture $_) -and ($Allowlist -notcontains $_) -and ($Pending -notcontains $_) })
Check 'P3 every rule has a fixture with >= 1 hit and >= 1 non-hit (or is allowlisted/pending)' ($missing.Count -eq 0) ("no fixture: " + ($missing -join ' '))

$stale = @($Allowlist | Where-Object { HasFixture $_ })
Check 'P4 no allowlisted id has a fixture any more (the list only shrinks)' ($stale.Count -eq 0) ("remove from allowlist: " + ($stale -join ' '))
$ghost = @($Allowlist | Where-Object { $ids -notcontains $_ })
Check 'P5 every allowlisted id is a real catalogue rule' ($ghost.Count -eq 0) ("not in rules --json: " + ($ghost -join ' '))
$badRunner = @($OwnRunner.Keys | Where-Object { -not (HasOwnRunner $_) })
Check 'P6 every mapped own-runner exists, names its id and has a positive-control marker' ($badRunner.Count -eq 0) ("broken: " + ($badRunner -join ' '))
$ghostMap = @($OwnRunner.Keys | Where-Object { $ids -notcontains $_ })
Check 'P6 every mapped id is a real catalogue rule' ($ghostMap.Count -eq 0) ("not in rules --json: " + ($ghostMap -join ' '))
$ctlMap = @{ 'zz-fake' = 'tests\autotest\no-such-runner.ps1' }
Check 'P6 POSITIVE CONTROL: a mapping to a missing runner is rejected' (-not (HasOwnRunner 'zz-fake' $ctlMap)) 'the own-runner predicate accepts a missing file'
Check 'P6 POSITIVE CONTROL: a runner without the marker is rejected' (-not (HasOwnRunner 'taint-sql-injection' @{ 'taint-sql-injection' = 'tests\autotest\run_rule_fixture_positive_control.ps1' })) 'the predicate ignores the marker'$done = @($Pending | Where-Object { HasFixture $_ })
if ($done.Count -gt 0) { Write-Host ("WARN  pending ids already fixtured (integration step 4 removes them): " + ($done -join ' ')) -ForegroundColor Yellow }
Write-Host ("INFO  catalogue={0} allowlisted={1} pending={2} (still unfixtured: {3})" -f $ids.Count, $Allowlist.Count, $Pending.Count, ($Pending.Count - $done.Count))

if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
