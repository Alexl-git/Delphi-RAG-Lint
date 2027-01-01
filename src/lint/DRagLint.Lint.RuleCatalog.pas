unit DRagLint.Lint.RuleCatalog;

{ Single machine-readable catalog of every drag-lint rule. The BUILT-IN registry
  below is the one place that knows each built-in's category / title / default
  severity / default-enabled / parameters. External .scm rules are merged in by
  BuildCatalog (source:"scm"); their severity/message come from the sidecar json
  and their category from ScmCategory(). Pure metadata -- no analysis logic. }

interface

uses
  System.Generics.Collections, System.Generics.Defaults,
  System.IOUtils, System.Hash,
  DRagLint.Lint.Compliance;

const
  { THE complexity thresholds. ONE definition, read by BOTH the rule catalog
    below AND every checker call site in DRagLint.CLI -- which previously
    repeated the literals 15 / 25 / 120 at six places. That is the drift channel
    this codebase keeps paying for: the catalog advertises a default, a call
    site passes a different one, and `drag-lint rules` then documents a number
    the engine does not use.

    Retuned 2026-08-10 from 15 / 25 / 120 after measuring the distribution over
    drag-lint's own 94 files -- see the catalog entries for the arithmetic.
    Overridable per project via `thresholds` in drag-lint-lint.json. }
  DEFAULT_CYCLOMATIC_THRESHOLD = 30 ; // was 15; median flagged value was 22
  DEFAULT_COGNITIVE_THRESHOLD  = 65 ; // was 25; median flagged value was 40
  DEFAULT_METHOD_TOO_LONG      = 250; // was 120; median flagged body was 182
  DEFAULT_HIGH_RESPONSE        = 100; // was 50; the ORM generator reads it too: it writes a review marker only where the rule reports

const
  { THE PER-FILE RULES THAT SHIP OFF BY DEFAULT, IN ONE PLACE.

    Since 2.11 a row of BuiltinRegistry that says False is enough: BUILTIN_RULES_OFF_BY_DEFAULT adds it by itself,
    and this list keeps the ids whose reason is told here. Before, default_enabled=False did not suppress output:
    every surface that reports findings has to hand these ids to
    TLintConfig.ShouldKeep as the "default-disabled" set, or the rule is
    published anyway. The CLI's `lint` and `lint-all` verbs each wrote that list
    out by hand, and the LSP -- a THIRD surface, and the one the IDE gutter
    actually reads -- wrote no list at all: DRagLint.LSP.Completion passed a
    literal False for every rule. Measured on this repo, that published 461
    string-equality-comparison plus 888 nil-comparison marks that the CLI hides,
    1,349 spurious gutter marks whose only effect is to teach a reader to skim.

    So it is ONE list, and it lives in the catalog -- the unit that already owns
    rule ids and is a leaf, so the CLI, the LSP and anything later can all see
    it. This is the same ruling PROJECT_RULES_OFF_BY_DEFAULT records in
    DRagLint.CLI for the project-level rules; those stay there because only the
    project verbs can emit them, whereas every id below is reachable from a
    single-file lint.

    Why each one is off (the reasons the two CLI copies carried):
      function-result-ignored     FP-prone -- builders/adders/runners legitimately
                                  discard a result.
      unsafe-typecast-without-is  an unguarded hard cast is usually provably safe
                                  to the author.
      exhaustive-enum-case        handling a deliberate subset with no else is
                                  ordinary.
      interface-object-mixing     first-cut same-routine dual-handle heuristic.
      is-never-true               1.46: OFF per its row; its sealed half needs re-parsed DBs.
      local-only-out-arg, dead-store-before-out-arg
                                  1.46: OFF until the owner rules on the counts; spec
                                  2026-11-06-liveness-out-args-by-value. (The third,
                                  by-value-arg-before-assignment, folded into the ON
                                  used-before-assignment in 1.52 EX1.)
      multiple-statements-per-line pure style.
      magic-literal               medium-FP; floods legacy code.
      boolean-flag-parameter      a common, deliberate idiom here.
      commented-out-code          owner ruling 2026-08-13: parking code is a
                                  working habit, and the rule cannot tell code
                                  from PROSE ABOUT code.
      string-equality-comparison  a CENSUS, not a defect check -- it fires on
                                  every string '=' and cannot tell "meant
                                  case-insensitive" from "meant case-sensitive";
                                  its top sites are AST tag comparisons where
                                  SameText would be a BUG. 406 findings here.
      nil-comparison              reports a STYLE PREFERENCE on every nil test;
                                  `<> nil` is deliberate on non-object pointers.
                                  311 findings here.
      public-writable-field       measured 44 findings in 6/103 files, almost all
                                  intentional record-like data carriers.
      loop-control-flag           the riskiest heuristic of its batch.
      mutable-global-variable     68 findings across 27/103 files, mostly
                                  legitimate singletons/caches.
      default-encoding-io         65 findings, mostly ReadAllText on known-ASCII
                                  project/config files.
      split-variable              a refactoring hint, not a bug.
      separate-query-from-modifier CQS is inherently noisy (lazy getters, fluent
                                  mutators).
      ifdef-undefined-symbol      measured 2026-09-23 on ORM3 CLIENT (151 of its
                                  152 .dproj members): 175 findings, but only 6
                                  distinct symbols -- TRACE_BP (and BP3/BP6),
                                  TRACE_CODESITE, M2022_REFERENCE, NOABLAS --
                                  all deliberate OFF switches for trace code,
                                  none a typo. Dead in every build is true;
                                  worth a warning per site is not. Opt in to
                                  hunt typos, or list the switches in
                                  ifdef_allow.
      review-marker-reason-unreviewed  owner ruling OWN-7 2026-09-23: the
                                  REVIEWED stamp is new, so every existing
                                  dl:ok would report at once. Opt in per project.

    Every one of them is opt-in, unchanged: `--rule <id>` on the CLI, or
    "enabled":["<id>"] in drag-lint-lint.json, which ShouldKeep honours.

    v151 (lane FRAME): this const is the CORE list only. Every consumer reads the
    FUNCTION BUILTIN_RULES_OFF_BY_DEFAULT (same name, so no call site changed), which
    returns this list plus every provider row (RegisterProviderRules) declared OFF:
    one source of truth for ShouldKeep, DefaultDisabled, rules --json and the LSP. }
  BUILTIN_RULES_OFF_BY_DEFAULT_CORE: TArray<string> = [
    'function-result-ignored', 'unsafe-typecast-without-is', 'exhaustive-enum-case',
    'interface-object-mixing', 'multiple-statements-per-line', 'magic-literal', 'string-equality-comparison',
    'nil-comparison', 'split-variable',
    { public-writable-field: OFF again 1.67 DECIDE (owner 2026-12-07): superseded by public-field, which now says "writable" itself }
    'public-writable-field',
    'separate-query-from-modifier', 'ifdef-undefined-symbol', 'review-marker-reason-unreviewed',
    'doc-example-does-not-compile', { 2.9: starts the compiler }
    { NOISEFIX-167: housekeeping, summarised in one stderr line by FinalizeAndOutput }
    'review-marker-remeasured',
    { clippy-parity wave (L0): OFF-by-default new built-ins }
    'else-after-exit',
    'too-many-bool-fields',
    { gap-rules wave (G0): OFF-by-default new built-ins }
    'copy-paste-assignment', 'unused-loop-variable',
    { 1.42 lane opaque }
    'opaque-to-analysis',
    { 1.42 lane ruleset: the old ROADMAP candidates }
    'stream-buffer-after-free', 'interfaced-object-nil-leak',
    'is-never-true',
    { 1.46 lane t1 }
    'local-only-out-arg', 'dead-store-before-out-arg',
    { 1.47 wave 148 lane PQ }
    'quit-from-thread',
    { 152b lane RTTI }
    { v156 TAINT-1 (G-14) }
    'taint-log',
    { v167 RC-G5 (PLAN-RULES-167 P2.5, K2): every 1.67 rule ships OFF }
    'taint-format-string', 'taint-open-redirect', 'taint-regex-injection', 'taint-ssrf', { v169 SONAR-3 }
    'taint-mail-header', 'taint-weak-crypto', { 2.2 CRYPTOSINK }
    'taint-resource-injection', { 2.9 }
    { v162 Q2RULES (G-58, G-59): metrics sections promoted to rules, OFF by default (Q162-7) } 'speculative-generality',
    { DEFAULTS168 (1.68): design-tier floods switched OFF -- the measured reason is DefaultReasonFor(id) }
    'boolean-flag-parameter', 'data-clump',
    { 2.4 IDXEVID24 (owner O-FP8): the proof-failure sweep is OFF; fixed-array-counter-unchecked reports by evidence }
    'index-possibly-out-of-range',
    { STYLEDEFAULTS25 (2.5, owner ruling 2026-12-23): style opinions, opt-in; a house profile may enable them }
    'property-accessor-name', 'method-could-be-static',
    { 2.8: fewer than 90 of 100 findings are right and useful, 20 read in the source for each rule }
    'const-casing', 'local-var-casing', 'global-only-uses-edge', 'duplicate-global-decl', 'lossy-cast', 'fixed-array-counter-unchecked',
    'out-param-not-set', 'virtual-never-overridden', 'method-pascalcase',
    'param-name-prefix', 'property-getter-with-effect', 'parameter-type-too-wide', 'taint-path-traversal',
    'taint-command-injection',
    { FLOWPREC29 (2.9): the part of used-before-assignment and object-leak that depends on a condition the analysis does not follow }
    'maybe-used-before-assignment', 'maybe-object-leak',
    { 2.9: fewer than 80 of 100 findings are right, 20 or more read in the source for each rule; the figures are DefaultReasonFor(id) }
    'win64-pointer-cast', 'unsafe-shellexecute',
    'type-name-prefix', 'too-many-locals',
    'taint-sql-injection', 'stat-gated-destructive', 'redundant-continue-exit',
    'overwrite-before-read', 'not-assigned-interface', 'nil-check-after-dereference', 'missing-inherited-ctor',
    'local-shadows-field', 'is-always-true', 'interface-holder-of-non-refcounted',
    'high-response', 'hardcoded-absolute-path', 'global-form-variable', 'free-of-parameter',
    'float-equality-comparison', 'field-by-name-in-loop', 'exception-escapes-thread', 'default-encoding-io',
    'deep-nesting', 'dataset-open-without-close', 'begin-end-pair-not-in-finally',
    { 2.11 (owner 2026-12-27): style, true and not worth a change; the built-in profile style switches them on. The other six of the ten are
      .scm rules ("enabled": false) and provider rows (declared OFF) }
    'commented-out-code', 'field-name-prefix', 'identifier-case-mismatch', 'reserved-word-casing',
    { 2.12 (owner 2026-12-28): thirteen more of the same kind; the other nine are .scm rules and provider rows }
    'length-zero-compare', 'redundant-parentheses', 'uses-global-census', 'index-loop-to-for-in',
    { 2.13: fewer than 80 of 100 findings are right, 20 or more read in at least 4 sets of source; the other twelve are .scm rules and provider rows }
    'too-many-children', 'cycle-participant-unit', 'low-cohesion', 'case-with-too-few-branches', 'unused-public-symbol',
    'duplicate-unit-on-search-path', 'circular-uses', 'too-many-parameters'];
    { 1.52 IDXRANGE3: index-possibly-out-of-range is ON again (owner C3) -- BK-RULEFP fixed the six FP
      classes of the IDXRANGE2 gate, IDXRANGE3 the seven of the FPM2 re-measure (21 FP / 36); re-measured
      0 FP / 12 on YADF and ORM3 CLIENT, 0 / 5 on SERVER (DLTester DLT.T4as5.V152Idxrange3) }

  { THE WHOLE-ROUTINE METRIC RULES, in one place because the CHECKER and the
    `allow` WRITER must agree on the list or a marker is written under one hash
    scheme and verified under the other.

    What they share: the finding anchors on the routine's HEADER line while its
    subject is the entire routine, and its message quotes a NUMBER. That
    combination is what made a `dl:ok` on one of them unable to go stale -- the
    marker hash covers the declaration line, which does not change when the body
    grows. Measured before the fix: allow a 6-exit routine, add a seventh Exit,
    and `lint` reports nothing at all, neither the finding nor a stale marker.

    duplicate-code is deliberately NOT here. It is block-scoped rather than
    routine-scoped and carries no single metric its review is about. }
  /// <summary>The rule category of the downgrade ("compat") rules: a finding
  /// reports a construct the run's --target-compiler cannot compile, its fix
  /// rewrites it to classic syntax (two-way modernize, 1.38; the rules
  /// themselves arrive in 1.38.1).</summary>
  COMPAT_CATEGORY = 'compat';

  ROUTINE_METRIC_RULES: TArray<string> = [
    'too-many-exit-points', 'cyclomatic-complexity', 'cognitive-complexity',
    'method-too-long', 'too-many-locals', 'too-many-parameters', 'deep-nesting'];

type
  /// <summary>A single configurable parameter of a rule (threshold or naming knob).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.Lint.RuleCatalog.pas), [drag-lint]declaration (DRagLint.V151.Api.pas), [drag-lint]declaration (DRagLint.V300.VisualColours.pas) ?, [drag-lint]DRagLint.CLI.Explain.PrintJson (DRagLint.CLI.Explain.pas), [drag-lint]DRagLint.CLI.Explain.PrintText (DRagLint.CLI.Explain.pas), [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRules.AddParamsJson (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.MkParam (DRagLint.Lint.RuleCatalog.pas), [drag-lint]DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry.B (DRagLint.Lint.RuleCatalog.pas), [drag-lint]DRagLint.V151.Api.V151Rule (DRagLint.V151.Api.pas), [drag-lint]DRagLint.V156.DFMR.TV156DFMRRules.Catalog (DRagLint.V156.DFMR.pas), [drag-lint]DRagLint.V167.DataModule.IntParam (DRagLint.V167.DataModule.pas) ?, [drag-lint]DRagLint.V167.RCF2.TabWidthParam (DRagLint.V167.RCF2.pas) ?,
  /// [drag-lint]DRagLint.V167.RCF3.TV167RCF3Rules.Catalog (DRagLint.V167.RCF3.pas), [drag-lint]DRagLint.V300.VisualColours.MeaningParams (DRagLint.V300.VisualColours.pas), [drag-lint]DRagLint.V300.VisualCut.TV300VisualCutRules.Catalog (DRagLint.V300.VisualCut.pas), [drag-lint]DRagLint.V300.VisualOutside.TV300VisualOutsideRules.Catalog (DRagLint.V300.VisualOutside.pas), [drag-lint]DRagLint.V300.VisualOverlap.TV300VisualOverlapRules.Catalog (DRagLint.V300.VisualOverlap.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.Explain, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Lint.RuleCatalog, DragLint.Plugin.LintOptionsFrame, [drag-lint]DRagLint.V151.Api, [drag-lint]DRagLint.V156.DFMR, [drag-lint]DRagLint.V167.DataModule, [drag-lint]DRagLint.V167.RCF2, [drag-lint]DRagLint.V167.RCF3, [drag-lint]DRagLint.V300.VisualColours, [drag-lint]DRagLint.V300.VisualCut, [drag-lint]DRagLint.V300.VisualOutside, [drag-lint]DRagLint.V300.VisualOverlap</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleParam = record
    Name      : string;  // config key (e.g. 'threshold', 'class_prefix')
    ParamType : string;  // 'int' | 'string' | 'stringlist' | 'bool'
    DefaultVal: string;  // textual default
    /// <summary>The accepted values, separated by commas; empty when any text of the type is accepted.</summary>
    Values    : string;
  end;

  /// <summary>One catalogued rule.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Explain.pas) ?, [drag-lint]declaration (DRagLint.CLI.LintRun.pas) ?, [drag-lint]declaration (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]declaration (DRagLint.V151.Dispatch.pas) ?, [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas) ?, [drag-lint]DRagLint.CLI.Explain.GatherFacts (DRagLint.CLI.Explain.pas) ?, [drag-lint]DRagLint.CLI.Explain.NearestIds (DRagLint.CLI.Explain.pas) ?, [drag-lint]DRagLint.CLI.Explain.ReportUnknown (DRagLint.CLI.Explain.pas) ?, [drag-lint]DRagLint.CLI.Explain.RunExplain (DRagLint.CLI.Explain.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ApplyRunTargetCompiler (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.FixRuleRefused (DRagLint.CLI.LintRun.pas) ?,
  /// [drag-lint]DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.LintRuleArgAnswered (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.RuleActiveAtRunTarget (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.SarifMetaLookup (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.ComplianceFilter (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas) ?, [drag-lint]DRagLint.CLI.RuleScope.CheckRuleForDisable (DRagLint.CLI.RuleScope.pas) ?, [drag-lint]DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas) ?,
  /// [drag-lint]DRagLint.Lint.IndexRule.TIndexRuleSet.UseFolders (DRagLint.Lint.IndexRule.pas), [drag-lint]DRagLint.Lint.RuleCatalog.IndexRows (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.IsShippedRule (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.OwnRowsOff (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.RegisterProviderRules (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.SetIndexRules (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry (DRagLint.Lint.RuleCatalog.pas) ?, [drag-lint]DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry.B (DRagLint.Lint.RuleCatalog.pas), [drag-lint]DRagLint.Lint.RuleCatalog.TRuleCatalog.Summarize (DRagLint.Lint.RuleCatalog.pas) ?,
  /// [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildTargetGate (DRagLint.LSP.Completion.pas) ?, [drag-lint]DRagLint.V151.Dispatch.TV151Dispatch.CatalogRows (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Explain, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RuleScope, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Lint.IndexRule, [drag-lint]DRagLint.Lint.RuleCatalog, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleInfo = record
    Id             : string;
    Category       : string;  // one of the 12 canonical buckets
    Title          : string;
    DefaultSeverity: string;  // 'hint' | 'info' | 'warning' | 'error'
    Source         : string;  // 'builtin' | 'scm' | 'index-query' (a *.dlrule.json)
    DefaultEnabled : Boolean;
    HasSidecarFix  : Boolean; // .scm only: its sidecar .json carries a "fix" key (autofix wave A0)
    Params         : TArray<TRuleParam>;
    Compliance     : TComplianceLabels;  // rules\compliance.json row; empty when unlabelled
    /// <summary>Oldest CompilerVersion that accepts this rule's ADVICE / fix
    /// output (two-way modernize, 1.38); 0 = any compiler.</summary>
    /// <remarks>Sidecar key "needs_compiler", or B()'s ANeedsCompiler. Under a
    /// --target-compiler older than this the rule's findings are not reported
    /// (TTargetRuleGate.Drops). A per-fix-entry "needs_compiler" (one pattern
    /// of a rule, e.g. nonminimal-bool's `not in`) is NOT reflected here --
    /// TQueryRule drops just the matches that bound that entry.</remarks>
    NeedsCompiler  : Integer;
    /// <summary>For a rule of category <see cref="COMPAT_CATEGORY"/>: the
    /// CompilerVersion that introduced the construct it reports; 0 otherwise.</summary>
    /// <remarks>Sidecar key "compat_since". Such a rule ships OFF and is switched
    /// ON for a run whose target is older (TTargetRuleGate.ForcesOn).</remarks>
    CompatSince    : Integer;
    /// <summary>Why the rule ships with its default (and threshold), measured: findings per project and the
    /// false-positive sample behind the decision; '' when no measured reason is recorded.</summary>
    /// <remarks>Filled by TRuleCatalog.BuildCatalog from <see cref="DefaultReasonFor"/>; printed as
    /// `default_reason` by `rules --json` and on the Default line of `explain`.</remarks>
    DefaultReason  : string;
    /// <summary>Id of the rule that supersedes this one, '' when none.</summary>
    /// <remarks>Filled by TRuleCatalog.BuildCatalog from <see cref="SupersedingRuleOf"/>; printed as
    /// `superseded_by` by `rules --json` only when non-empty.</remarks>
    SupersededBy   : string;
  end;

  /// <summary>Per-category and total rule counts for the catalog summary.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.RuleCatalog.pas), DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas), DRagLint.Lint.RuleCatalog.TRuleCatalog.Summarize (DRagLint.Lint.RuleCatalog.pas)</para>
  /// <para>Used in units: DRagLint.CLI.OtherVerbs, DRagLint.Lint.RuleCatalog</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCatalogSummary = record
    Total      : Integer;
    Categories : Integer;
    PerCategory: TArray<TPair<string, Integer>>;  // (category, count), category order = first-seen
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), [drag-lint]DRagLint.CLI.Explain.RunExplain (DRagLint.CLI.Explain.pas), [drag-lint]DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ApplyRunTargetCompiler (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.FixRuleRefused (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.LintRuleArgAnswered (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.SarifMetaLookup (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas),
  /// [drag-lint]DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.RuleScope.CheckRuleForDisable (DRagLint.CLI.RuleScope.pas), [drag-lint]DRagLint.CLI.Support.ApplyComplianceProfile (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Lint.RuleCatalog.IsShippedRule (DRagLint.Lint.RuleCatalog.pas), [drag-lint]DRagLint.Lint.RuleCatalog.OwnRowsOff (DRagLint.Lint.RuleCatalog.pas), [drag-lint]DRagLint.LSP.Completion.TLspCompletion.BuildTargetGate (DRagLint.LSP.Completion.pas), [drag-lint]DRagLint.Report.FormCheck.TFormCheck.ReadRules (DRagLint.Report.FormCheck.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.DocVerbs, [drag-lint]DRagLint.CLI.Explain, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.CLI.RuleScope, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Lint.RuleCatalog, [drag-lint]DRagLint.LSP.Completion, [drag-lint]DRagLint.Report.FormCheck</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleCatalog = class
  public
    /// <summary>Set by the last <see cref="BuildCatalog"/>: the compliance.json error text, '' when fine.</summary>
    class var ComplianceError: string;
    /// <summary>The in-code registry of all built-in rules (no .scm).</summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TRuleInfo&gt; -- Observed: L.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.LibraryRulesNotRun (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ProgramFileRulesNotRun (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ProjectRulesNotRun (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.SharedChecksWithheld (DRagLint.CLI.LintRun.pas), DRagLint.Lint.RuleCatalog.IsShippedRule (DRagLint.Lint.RuleCatalog.pas) (+2 more)</para>
    /// <para>Calls: Default, DRagLint.Lint.RuleCatalog.MkParam, DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry.B, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.IntToStr/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.MkParam"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry.B"/>
    /// <seealso cref="System.Generics.Collections.TList.AddRange"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuiltinRegistry: TArray<TRuleInfo>; static;
    /// <summary>Full catalog: built-ins + external .scm rules from ARulesDir
    /// (default &lt;exe-dir&gt;\rules). Deduped by id (builtin wins). Sorted by
    /// (category, id). When ACategory&lt;&gt;'' only that category is returned.</summary>
    /// <param name="ARulesDir"><!-- drag-lint:auto type -->const string = ''</param>
    /// <param name="ACategory"><!-- drag-lint:auto type -->const string = ''</param>
    /// <param name="AWithLabels">True (default): fill each rule's Compliance from
    /// rules\compliance.json and set ComplianceError. False: skip that file entirely --
    /// Compliance stays empty and ComplianceError is left untouched -- for a caller that
    /// only needs the rule ids (the review-marker pass), which saves the compliance.json
    /// parse.</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TRuleInfo&gt; -- Observed: Res.ToArray.</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.Explain.RunExplain (DRagLint.CLI.Explain.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.ApplyRunTargetCompiler (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput.HandOverRun (DRagLint.CLI.LintRun.pas) (+8 more)</para>
    /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, DRagLint.Lint.Compliance.TComplianceTable.Shared, DRagLint.Lint.Compliance.TComplianceTable.TryGet, DRagLint.Lint.RuleCatalog.BUILTIN_RULES_OFF_BY_DEFAULT, DRagLint.Lint.RuleCatalog.DefaultReasonFor, DRagLint.Lint.RuleCatalog.IndexRows, DRagLint.Lint.RuleCatalog.RegisterSidecarFixRule, DRagLint.Lint.RuleCatalog.SidecarFixIsRisky, DRagLint.Lint.RuleCatalog.SupersedingRuleOf, DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry (+24 more)</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 115 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
    /// <seealso cref="DRagLint.Lint.Compliance.TComplianceTable.Shared"/>
    /// <seealso cref="DRagLint.Lint.Compliance.TComplianceTable.TryGet"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.BUILTIN_RULES_OFF_BY_DEFAULT"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.DefaultReasonFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildCatalog(const ARulesDir: string = '';
      const ACategory: string = ''; AWithLabels: Boolean = True): TArray<TRuleInfo>; static;
    /// <summary>Totals + per-category counts over ACatalog.</summary>
    /// <param name="ACatalog"><!-- drag-lint:auto type -->const TArray&lt;TRuleInfo&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TCatalogSummary</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add; via System.Generics.Collections.TDictionary.GetItem; via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRules (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Pure</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TPair.Create</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Summarize(const ACatalog: TArray<TRuleInfo>): TCatalogSummary; static;
    /// <summary>Category bucket for an external .scm rule id; 'other' if unmapped.</summary>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: 'bug-patterns';
    /// 'resource-lifetime'; 'security'; 'platform'; 'structure'; 'dead-code'; 'other'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog (DRagLint.Lint.RuleCatalog.pas)</para>
    /// <para>Calls: System.StrUtils.MatchStr</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.TRuleCatalog.BuiltinRegistry"/>
    /// <seealso cref="DRagLint.Lint.RuleCatalog.TRuleCatalog.Summarize"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ScmCategory(const AId: string): string; static;
  end;

/// <summary>True when ARuleId is a whole-routine metric rule whose `dl:ok`
/// review must be bound to the measured value.</summary>
/// <param name="ARuleId">Rule id, compared case-insensitively.</param>
/// <returns>True for the seven ids in ROUTINE_METRIC_RULES.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.DoAllowStaleMarker (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RuleScope.MarkedLine (DRagLint.CLI.RuleScope.pas), DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas) (+6 more)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: False</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRoutineMetricRule(const ARuleId: string): Boolean;

/// <summary>The marker hash for a routine-metric finding: the ordinary window
/// hash, bound to the value the review was granted for.</summary>
/// <param name="AWindowHash">TReviewMarkers.HashWindow over the anchor line.</param>
/// <param name="AMetric">The finding's measured value (TLintFinding.Metric).</param>
/// <returns>Four lowercase hex digits, the same shape HashWindow returns, so the
/// marker GRAMMAR (`rule@hhhh`) is unchanged.</returns>
/// <remarks>
/// Lives here rather than in DRagLint.Lint.ReviewMarker deliberately:
/// that unit is mirrored byte-for-byte into YADF's vendor tree and pinned by
/// run_reviewmarker_yadf_mirror.ps1, so putting this there would drag an
/// unrelated repository into the change. Only what the four digits are computed
/// FROM changes -- the same kind of move f709bea already made once when HashLine
/// became HashWindow.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.MarkerHash.LegacyExpectedHash (DRagLint.Lint.MarkerHash.pas), DRagLint.Lint.MarkerHash.LegacyRecordedHigher (DRagLint.Lint.MarkerHash.pas)</para>
/// <para>Calls: Copy, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
/// <para>Returns: LowerCase(Copy(THashSHA2.GetHashString(AWindowHash + '|' + IntToStr(AMetric)), 1, 4))</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MetricHash(const AWindowHash: string; AMetric: Integer): string;

/// <summary>The hash a `dl:ok` marker must carry to verify against a finding:
/// TReviewMarkers.HashWindow at the anchor line, passed through MetricHash for
/// a routine-metric rule (IsRoutineMetricRule).</summary>
/// <param name="ALines">The finding's file, one entry per line.</param>
/// <param name="ARuleId">The finding's rule id.</param>
/// <param name="AStartLine">1-based anchor line (TLintFinding.StartLine).</param>
/// <param name="AMetric">The finding's measured value (TLintFinding.Metric);
/// ignored for a non-metric rule.</param>
/// <returns>Four lowercase hex digits.</returns>
/// <remarks>
/// The ONE definition the CLI's ApplyLineMarkers and the LSP's
/// BuildDiagnostics both use (C2), feeding TReviewMarkers.Suppresses. Lives
/// here, not in ReviewMarker, for the same mirror reason as MetricHash. A finding
/// anchored on a `///` line is hashed at DocCommentMarkerLine, the declaration
/// the block documents, because that is where its marker lives. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.CircularUsesForFile.CycleReviewedAt (DRagLint.CLI.LintRun.pas), DRagLint.Fix.Hygiene.FixPlaceholderHash (DRagLint.Fix.Hygiene.pas), DRagLint.LSP.Completion.VerifiedMarkerHash (DRagLint.LSP.Completion.pas)</para>
/// <para>Calls: DRagLint.Lint.MarkerHash.ExpectedHash</para>
/// <para>Returns: DRagLint.Lint.MarkerHash.ExpectedHash(ALines, ARuleId, AStartLine, AMetric)</para>
/// <seealso cref="DRagLint.Lint.MarkerHash.ExpectedHash"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MarkerExpectedHash(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AMetric: Integer): string;

/// <summary>The line that carries the `dl:ok` marker for a finding anchored on
/// ALine: ALine itself, unless ALine is a `///` DocInsight doc-comment line, in
/// which case the first line after that contiguous `///` block -- the
/// declaration the block documents.</summary>
/// <param name="ALines">The finding's file, one entry per line.</param>
/// <param name="ALine">1-based anchor line (TLintFinding.StartLine).</param>
/// <returns>A 1-based line &gt;= ALine. ALine when it is out of range, is not a
/// `///` line, or the block runs to the end of the file.</returns>
/// <remarks>
/// H2 (2026-10-25). A marker written ON a `///` line becomes doc text
/// (`///` runs to end of line), so `allow` refused such lines and doc-drift --
/// which anchors on the block's first line -- could not be reviewed at all. The
/// declaration is not a guess: DocInsight attaches a `///` block to the
/// declaration that immediately follows it. Used by `allow` (where to write),
/// ApplyLineMarkers and the LSP (how far the suppression span reaches) and
/// MarkerExpectedHash (where the hash is taken), so the three agree. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.AllowLine (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.DocVerbs.NoFindingReason (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.LintRun.ApplyLineMarkers (DRagLint.CLI.LintRun.pas), DRagLint.CLI.RuleScope.RunLineScope (DRagLint.CLI.RuleScope.pas), DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas) (+6 more)</para>
/// <para>Calls: DRagLint.Lint.RuleCatalog.DocCommentMarkerLine.IsDocLine, TrimLeft</para>
/// <para>Returns: ALine; Idx + 1</para>
/// <seealso cref="DRagLint.Lint.RuleCatalog.DocCommentMarkerLine.IsDocLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DocCommentMarkerLine(const ALines: TArray<string>; ALine: Integer): Integer;

/// <summary>Records that rule AId carries a sidecar "fix" key, so the autofix
/// registry reports it fixable (autofix wave A0, 2026-10-27).</summary>
/// <param name="AId">The rule id; compared case-insensitively.</param>
/// <param name="ARisky">True when any of its fix entries is "risky": true.</param>
/// <remarks>
/// Called by BuildCatalog for every sidecar it reads and by
/// TQueryRule.Create for every rule it loads, so `rules --json` and `lint --fix`
/// agree without either loading the other. Process-wide; thread-safe. A second
/// call for the same id ORs ARisky in.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.QueryRules.TQueryRule.InitFromSidecar (DRagLint.Lint.QueryRules.pas), DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog (DRagLint.Lint.RuleCatalog.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue</para>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterSidecarFixRule(const AId: string; ARisky: Boolean);

/// <summary>Has rule AId been registered as carrying a sidecar fix?</summary>
/// <param name="AId">The rule id; compared case-insensitively.</param>
/// <param name="ARisky">Out: True when its fix is registered risky.</param>
/// <returns>True when RegisterSidecarFixRule was called for AId in this process.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.Autofix.IsFixableRule (DRagLint.Lint.Autofix.pas), DRagLint.Lint.Autofix.IsRiskyFixRule (DRagLint.Lint.Autofix.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue</para>
/// <para>Returns: GSidecarFixes.TryGetValue(AId, ARisky)</para>
/// <para>Mutates: ARisky (out)</para>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsSidecarFixRule(const AId: string; out ARisky: Boolean): Boolean;

/// <summary>The per-file rules that ship OFF by default: the core list plus every
/// provider row registered with DefaultEnabled = False.</summary>
/// <returns>Rule ids; the core ids first, then the provider ids in registration order.</returns>
/// <remarks>
/// Was a const array until v151; kept under the SAME name so every
/// consumer (MatchText, for-in, array +) compiles unchanged and cannot drift from
/// the catalog. Constant after unit initialization; thread-safe to read.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintProject (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.RuleKeptByRun (DRagLint.CLI.LintRun.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Lint.RuleCatalog.IndexRows, DRagLint.Lint.RuleCatalog.OwnRowsOff</para>
/// <seealso cref="DRagLint.Lint.RuleCatalog.IndexRows"/>
/// <seealso cref="DRagLint.Lint.RuleCatalog.OwnRowsOff"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BUILTIN_RULES_OFF_BY_DEFAULT: TArray<string>;  // dl:ok method-pascalcase@246e -- REVIEWED 2026-11-13 v151 FRAME: keeps the former const name so every consumer compiles unchanged

/// <summary>The measured reason behind a rule's shipped default or threshold, '' when none is recorded.</summary>
/// <param name="AId">Rule id, any case.</param>
/// <returns>One sentence: the release and step that set the default, findings per measured project and the
/// false-positive sample; '' for a rule whose default no measurement step changed.</returns>
/// <remarks>
/// The one table behind TRuleInfo.DefaultReason (`rules --json` default_reason, the `explain` Default
/// line). A step that changes a default adds its row here in the same change. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.RuleCatalog.TRuleCatalog.BuildCatalog (DRagLint.Lint.RuleCatalog.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: ''</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DefaultReasonFor(const AId: string): string;

/// <summary>The rule whose finding stays when it and ARuleId report the same line: the superseding rule, or the rule that names the same
/// fault for a part of the places (a dialog saved outside the screen belongs to dfm-dialog-position, a conversion of the text of an edit to
/// input-text-not-checked, 2.11; an SQL text with a value typed into a control to typed-text-in-sql-literal, what the parser could not
/// read in Pascal code to syntax-error, 2.12).</summary>
/// <param name="ARuleId">A rule id; compared case-insensitively.</param>
/// <param name="ASameColumn">True when the two findings must also start in the same column: one line can hold several places.</param>
/// <returns>'' when ARuleId gives way to no rule.</returns>
/// <remarks>Wider than <see cref="SupersedingRuleOf"/>, which says that a rule as a whole is replaced. Pure; thread-safe.</remarks>
function PreferredRuleOf(const ARuleId: string; out ASameColumn: Boolean): string;

/// <summary>The rules only `lint-all` evaluates: their provider answers for the whole project, never for one file.</summary>
/// <returns>Rule ids, lower case. A `lint FILE` run cannot tell whether a dl:ok marker for one of them is still needed, so it
/// must not call such a marker unused; `lint-all` judges it.</returns>
/// <remarks>Rules the command line gates itself (documentation, taint, opt-in project rules) are not listed: see
/// LintUnjudgedMarkerRules. Pure; thread-safe.</remarks>
function LintAllOnlyRules: TArray<string>;

/// <summary>Adds rule rows that TRuleCatalog.BuiltinRegistry appends after its own.</summary>
/// <param name="ARows">Catalog rows; Source should be 'builtin'. A row whose
/// DefaultEnabled is False joins BUILTIN_RULES_OFF_BY_DEFAULT.</param>
/// <remarks>
/// Call ONLY from a unit's initialization section (the v151 dispatcher,
/// DRagLint.V151.Dispatch, is the one caller): the lists are not locked, they are
/// read-only once the program body runs. An id that is already a built-in is a
/// registration bug; BuildCatalog keeps the first row only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.Dispatch.initialization (DRagLint.V151.Dispatch.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterProviderRules(const ARows: TArray<TRuleInfo>);

/// <summary>Sets the rules on the index (*.dlrule.json) that the catalog lists; they replace the ones of the last call.</summary>
/// <param name="ARows">The rows. An id that is a rule of drag-lint already is left out: that rule wins.</param>
/// <remarks>Thread-safe. Called by DRagLint.Lint.IndexRule whenever the folders of a run are known. The rows with DefaultEnabled
/// False join BUILTIN_RULES_OFF_BY_DEFAULT, so every verb treats them as any other rule that is off.</remarks>
procedure SetIndexRules(const ARows: TArray<TRuleInfo>);

/// <summary>Is this the id of a rule that comes with drag-lint?</summary>
/// <param name="AId">The rule id.</param>
/// <param name="ARulesDir">The folder of the tree-sitter rules (*.scm).</param>
/// <returns>True for a built-in rule and for one with an .scm file in ARulesDir.</returns>
function IsShippedRule(const AId, ARulesDir: string): Boolean;

implementation

uses
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  System.Math,
  DRagLint.V280.CompilerNeeds,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Lint.Config, { VALUE_PARAMS }
  DRagLint.Lint.BodyShape, { MAX_CONTROL_WORDS }
  DRagLint.Lint.MarkerHash; { ExpectedHash: MarkerExpectedHash delegates (v1511 Y4); it never calls back }

var
  { id -> risky. Guarded by TMonitor on itself; created in initialization. }
  GSidecarFixes: TDictionary<string, Boolean>;
  { v151 provider rows (RegisterProviderRules) and the OFF ids among them; written
    only during unit initialization. }
  GProviderRows: TArray<TRuleInfo>;
  GProviderOff : TArray<string>;
  { the ids that the rows of BuiltinRegistry declare OFF and no other list names; made at the first call, constant from then on }
  GOwnOff: TArray<string>;
  { the rules on the index of the present run and the OFF ids among them; guarded by TMonitor on GSidecarFixes }
  GIndexRows: TArray<TRuleInfo>;
  GIndexOff : TArray<string>;

function IndexRows(out AOff: TArray<string>): TArray<TRuleInfo>;
begin
  TMonitor.Enter(GSidecarFixes);
  try
    Result:= GIndexRows;
    AOff:= GIndexOff;
  finally
    TMonitor.Exit(GSidecarFixes);
  end;
end;

procedure SetIndexRules(const ARows: TArray<TRuleInfo>);
begin
  var Off: TArray<string>:= nil;
  for var R: TRuleInfo in ARows do
    if not R.DefaultEnabled then Off:= Off + [R.Id];
  TMonitor.Enter(GSidecarFixes);
  try
    GIndexRows:= Copy(ARows);
    GIndexOff:= Off;
  finally
    TMonitor.Exit(GSidecarFixes);
  end;
end;

function IsShippedRule(const AId, ARulesDir: string): Boolean;
begin
  Result:= (ARulesDir <> '') and TFile.Exists(TPath.Combine(ARulesDir, AId + '.scm'));
  if not Result then
    for var R: TRuleInfo in TRuleCatalog.BuiltinRegistry do
      if SameText(R.Id, AId) then Exit(True);
end;

{ 2.11: a row of the catalogue that says OFF is enough. Before, its id had to be in BUILTIN_RULES_OFF_BY_DEFAULT_CORE as well, and a rule
  that was not (epsilon-too-small, format-specifier-invalid, regex-class-suspicious-range) reported in every run. }
function OwnRowsOff: TArray<string>;
begin
  TMonitor.Enter(GSidecarFixes);
  try
    if GOwnOff = nil then
      for var R: TRuleInfo in TRuleCatalog.BuiltinRegistry do
        if not R.DefaultEnabled and not MatchStr(R.Id, BUILTIN_RULES_OFF_BY_DEFAULT_CORE + GProviderOff) then GOwnOff:= GOwnOff + [R.Id];
    Result:= GOwnOff;
  finally
    TMonitor.Exit(GSidecarFixes);
  end;
end;

function BUILTIN_RULES_OFF_BY_DEFAULT: TArray<string>;
begin
  var IndexOff: TArray<string>;
  IndexRows(IndexOff);
  Result:= BUILTIN_RULES_OFF_BY_DEFAULT_CORE + GProviderOff + IndexOff;
  Result:= Result + OwnRowsOff;
end;

type
  { One DEFAULT_REASONS row: rule id and its measured reason. }
  TDefaultReason = record
    Id: string;
    Why: string;
  end;

const
  { DEFAULTS168 (1.68): MEASURE-ON2 / MEASURE-ON3 (every OFF rule on DB copies of DL, ORM3 CLIENT, ORM3 SERVER, YADF),
    MEASURE-168A (judged samples) and the lane's own default-state run of the seven LOOPZERO-DL flood rules (R12-R18).
    INBOX-151 (1.69 Q151-REST): rows 16 and 19, whose default the owner left to measurement (2026-12-04), with the
    MEASURE-ON (1.67) counts on DB copies of DL, YADF, ORM3 CLIENT and ORM3 SERVER (1.19 M lines). }
  { 2.11 (owner 2026-12-27), 2.12: the end of the reason of the rules of style }
  STYLE_WAY_BACK = '--profile style switches the rules of style on again';
  DEFAULT_REASONS: array[0..173] of TDefaultReason = (
    (Id: 'with-statement';
     Why: 'OFF since 2.12, a matter of style: ' +
       '23,610 findings in 47 sets of source; 43 were read, all true, at most 2 worth a change: with-hides-outer-symbol, with-takes-newer-member and nested-with stay ON and name the places where a with does harm. ' + STYLE_WAY_BACK),
    (Id: 'explicit-default-property-reference';
     Why: 'OFF since 2.12, a matter of style: ' +
       '4,838 findings in 47 sets of source; 41 were read, all true, none worth a change: Items.Strings[I] is what the old help shows. ' + STYLE_WAY_BACK),
    (Id: 'uses-global-census';
     Why: 'OFF since 2.12, a matter of style: ' +
       '3,955 findings in 47 sets of source; 41 were read, all true, none worth a change: a count of what a unit takes, for a plan and not for a repair. ' + STYLE_WAY_BACK),
    (Id: 'index-loop-to-for-in';
     Why: 'OFF since 2.12, a matter of style: ' +
       '3,812 findings in 47 sets of source; 41 were read, 40 true, 3 worth a change: the loop is right, and Delphi 5 to 7 have no for-in. ' + STYLE_WAY_BACK),
    (Id: 'negated-condition-with-else';
     Why: 'OFF since 2.12, a matter of style: ' +
       '2,819 findings in 47 sets of source; 36 were read, all true, at most 4 worth a change: both orders of the branches do the same. ' + STYLE_WAY_BACK),
    (Id: 'consecutive-declaration-section';
     Why: 'OFF since 2.12, a matter of style: ' +
       '2,110 findings in 47 sets of source; 40 were read, all true, at most 2 worth a change: two sections declare the same as one. ' + STYLE_WAY_BACK),
    (Id: 'redundant-parentheses';
     Why: 'OFF since 2.12, a matter of style: ' +
       '2,054 findings in 47 sets of source; 40 were read, 39 true, 3 worth a change: the brackets do no harm. ' + STYLE_WAY_BACK),
    (Id: 'pos-for-contains';
     Why: 'OFF since 2.12, a matter of style: ' +
       '1,827 findings in 47 sets of source; 40 were read, all true, 2 worth a change: Pos is right, and Contains does not exist before Delphi XE3. ' + STYLE_WAY_BACK),
    (Id: 'length-zero-compare';
     Why: 'OFF since 2.12, a matter of style: ' +
       '1,621 findings in 47 sets of source; 20 were read, all true, none worth a change: both forms give the same answer. ' + STYLE_WAY_BACK),
    (Id: 'free-then-nil-to-freeandnil';
     Why: 'OFF since 2.12, a matter of style: ' +
       '1,571 findings in 47 sets of source; 20 were read, all true, 5 worth a change: the object is freed and the variable is nil in both forms. ' + STYLE_WAY_BACK),
    (Id: 'explicit-tobject-inheritance';
     Why: 'OFF since 2.12, a matter of style: ' +
       '1,031 findings in 47 sets of source; 20 were read, all true, none worth a change: class(TObject) and class are the same type. ' + STYLE_WAY_BACK),
    (Id: 'pascal-style-result';
     Why: 'OFF since 2.12, a matter of style: ' +
       '989 findings in 47 sets of source; 20 were read, all true, 2 worth a change: the old way to set a result, and a right one. ' + STYLE_WAY_BACK),
    (Id: 'inline-assembly';
     Why: 'OFF since 2.12, a matter of style: ' +
       '867 findings in 47 sets of source; 20 were read, all true, 2 worth a change: asm-without-win64-variant stays ON and names the blocks that a 64-bit build refuses. ' + STYLE_WAY_BACK),
    (Id: 'ambiguous-unit-reference';
     Why: 'OFF since 2.12: 381 findings in 49 sets of source; 20 were read, all true, 7 worth a change: often both names are one type under two names, or the later unit is meant'),
    (Id: 'confusable-identifier';
     Why: 'OFF since 2.12: 160 findings in 49 sets of source; 30 were read, all true, 9 worth a change: many names come from C headers, ' +
       'and a constant BLEND_REG beside a routine BlendReg is a naming style'),
    (Id: 'local-field-prefix';
     Why: 'OFF since 2.12: 235 findings in nine code bases; 22 were read, all true, 14 worth a change: where the names of a project follow ' +
       'no F / p rule, the prefix misleads nobody (FName is a file name there)'),
    (Id: 'override-only-inherited';
     Why: 'OFF since 2.12: 507 findings in 49 sets of source; 20 were read, all true, 6 worth a change: the empty override costs nothing'),
    (Id: 'boolean-assign-if';
     Why: 'OFF since 2.12: 307 findings in 49 sets of source; 20 were read, all true, 3 worth a change: a matter of taste, the code is right as it is'),
    (Id: 'empty-conditional';
     Why: 'OFF since 2.12: 192 findings in 49 sets of source; 20 were read, all true, 8 worth a change: many are written on purpose ' +
       '(if X then ; keeps a value in the debugger, else ; stands before a statement that is commented out)'),
    (Id: 'is-not-operator';
     Why: 'OFF since 2.13: 312 findings in 11 sets of source; 44 were read, 2 right: the others are true in source that also has to ' +
       'compile with Delphi 12 and older. --fix with --fix-rule is-not-operator still writes the new form'),
    (Id: 'too-many-children';
     Why: 'OFF since 2.13: 69 findings in 11 sets of source; 20 were read, all true, none worth a change: a base class of a framework ' +
       'has one descendant for each kind on purpose'),
    (Id: 'cycle-participant-unit';
     Why: 'OFF since 2.13: 455 findings in 11 sets of source; 20 were read, all true, none worth a change: it repeats circular-uses for ' +
       'every unit of the cycle'),
    (Id: 'empty-declaration-section';
     Why: 'OFF since 2.13: 306 findings in 11 sets of source; 20 were read, all true, none worth a change'),
    (Id: 'component-palette-icon';
     Why: 'OFF since 2.13: 80 findings in 11 sets of source; 20 were read, none right: 11 were wrong (the unit names a resource file ' +
       'that was not there, silent since 2.13), the others were internal controls, examples and imported type libraries'),
    (Id: 'low-cohesion';
     Why: 'OFF since 2.13: 33 findings in 11 sets of source; 20 were read, all true, 2 worth a change, and class-too-large names those ' +
       'two as well'),
    (Id: 'checks-disabled-directive';
     Why: 'OFF since 2.13: 487 findings in 11 sets of source; 20 were read, all true, 3 worth a change: the others are {$J+}, option ' +
       'lists written by the IDE and arithmetic that has to wrap around'),
    (Id: 'nonminimal-bool';
     Why: 'OFF since 2.13: 154 findings in 11 sets of source; 20 were read, all true, 3 worth a change: a matter of taste'),
    (Id: 'case-with-too-few-branches';
     Why: 'OFF since 2.13: 339 findings in 11 sets of source; 20 were read, all true, 4 worth a change: the others are ' +
       'property editors and message handlers that stay open for more'),
    (Id: 'event-call-without-assigned';
     Why: 'OFF since 2.13: 81 findings in 11 sets of source; 20 were read, all true, 4 worth a change: in the others the ' +
       'handler is a private field or a saved one that is always set, or the caller has tested it'),
    (Id: 'goto-statement';
     Why: 'OFF since 2.13: 473 findings in 11 sets of source; 20 were read, all true, 5 worth a change: the others leave a ' +
       'nested drawing loop, jump to the common exit or repeat a lock-free step'),
    (Id: 'unused-public-symbol';
     Why: 'OFF since 2.13: 1248 findings in 11 sets of source; 20 were read, all true, 6 worth a change: the public interface of a ' +
       'library is used by others. For a program that is its own last user it is worth a run'),
    (Id: 'with-multiple-items';
     Why: 'OFF since 2.13: 515 findings in 11 sets of source; 20 were read, all true, 6 worth a change. with-hides-outer-symbol and ' +
       'with-takes-newer-member name the places where a with does harm, and are ON'),
    (Id: 'duplicate-unit-on-search-path';
     Why: 'OFF since 2.13: 173 findings in 11 sets of source; 20 were read after a copied folder had become one finding, all true, 7 ' +
       'worth a change: the others are samples, archives, sources for an older compiler, one unit for each language'),
    (Id: 'circular-uses';
     Why: 'OFF since 2.13: 80 findings in 11 sets of source; 20 were read, all true, 8 worth a change: the others are pairs such as a ' +
       'form and its dialog. All 7 cycles of 4 or more units were right. The verb drag-lint cycles lists them at any time'),
    (Id: 'dpr-declares-routine';
     Why: 'OFF since 2.13: 75 findings in 11 sets of source; 20 were read, all true, 8 worth a change: the others are examples and small ' +
       'tools in one file'),
    (Id: 'compiler-magic-comments';
     Why: 'OFF since 2.13: 1420 findings in 11 sets of source; 20 were read, all true, 8 worth a change: the others are ' +
       'wishes and ideas of the author'),
    (Id: 'too-many-parameters';
     Why: 'OFF since 2.13: 449 findings in 11 sets of source; 20 were read, all true, 8 worth a change: the others are ' +
       'constructors that hand values on, drawing primitives, and signatures that Windows or an event ' +
       'gives'),
    (Id: 'legacy-tlist';
     Why: 'OFF since 2.13: 269 findings in 11 sets of source; 20 were read, all true, 8 worth a change: older source has no generic ' +
       'lists'),
    (Id: 'var-param-could-be-out';
     Why: 'OFF since 2.13: 465 findings in 11 sets of source; 20 were read, all true, 9 worth a change (2.9 had counted 30 of 32 as ' +
       'true)'),
    (Id: 'indexof-result-unchecked';
     Why: 'OFF since 2.12: 83 findings in 49 sets of source; 20 were read, 12 right: in the others the list surely holds the item, ' +
       'because it was found in it or put into it just before'),
    (Id: 'deprecated-rtl-function';
     Why: 'OFF since 2.12: 484 findings in 49 sets of source; 20 were read, 17 of them StrPas, which works as before. ' +
       'The calls of TThread.Resume and Suspend are a rule of their own now, thread-resume-suspend, and that one is ON'),
    (Id: 'form-object-without-field';
     Why: 'OFF since 2.12: 442 findings in 49 sets of source; 20 were read, all true, none worth a change: the field was removed because no code needs it'),
    (Id: 'field-could-be-local';
     Why: 'OFF since 2.12: 680 findings in 49 sets of source; 20 were read, all true, 14 worth a change: some fields keep an object alive or show their value in the debugger'),
    (Id: 'global-formatsettings-modified';
     Why: 'OFF since 2.12: 72 findings in 49 sets of source; 20 were read, all true, 6 worth a change: a program with one thread that sets its own format at the start does no harm'),
    (Id: 'trivial-accessor';
     Why: 'OFF since 2.12: 1,655 findings in 49 sets of source; 20 were read, 19 true, 4 worth a change: the method does no harm and is often there for a later check'),
    (Id: 'loop-control-flag';
     Why: 'OFF since 2.12: 268 findings in 49 sets of source; 20 were read, 16 true, 6 worth a change: the flag is often one of two conditions, or set in more than one place'),
    (Id: 'write-only-property';
     Why: 'OFF since 2.12: 190 findings in 49 sets of source; 20 were read, all true, 4 worth a change: most are written that way on purpose or come from a type library'),
    (Id: 'control-fixed-bounds';
     Why: 'OFF since 2.12: 1,401 findings in 49 sets of source; 20 were read, all true, 9 worth a change: most are edges of a few pixels or a place that is laid out again'),
    (Id: 'mutable-global-variable';
     Why: 'OFF since 2.12: 4,939 findings in 49 sets of source; 20 were read, all true, 3 worth a change: a program written around global variables is not changed one variable at a time'),
    (Id: 'virtual-method-in-constructor';
     Why: 'OFF since 2.12: 697 findings in 49 sets of source; 20 were read, all true, 1 worth a change: the class and its descendants are written for the early call'),
    (Id: 'redundant-field-init';
     Why: 'OFF since 2.12: 1,238 findings in 49 sets of source; 20 were read, all true, none worth a change: the line says what the field starts with'),
    (Id: 'rtti-unavailable';
     Why: 'OFF since 2.12: 725 findings in 49 sets of source; 20 were read, 7 were wrong (test cases of DUnit, repaired in 2.12) and 1 was worth a change: programs of that kind ask for no type info'),
    (Id: 'assignment-narrows';
     Why: 'OFF since 2.12: 1,048 findings in 49 sets of source; 20 were read, all true, 5 worth a change: most values are small by their nature or checked in the line before'),
    (Id: 'argument-narrows';
     Why: 'OFF since 2.12: 931 findings in 49 sets of source; 20 were read, 16 true, 5 worth a change'),
    (Id: 'component-fixed-pixels';
     Why: 'OFF since 2.12: 801 findings in 49 sets of source; 20 were read, 19 true (the number of points of Polygon is no distance, repaired in 2.12), 12 worth a change'),
    (Id: 'processmessages-in-loop';
     Why: 'OFF since 2.12: 621 findings in 49 sets of source; 20 were read, all true, 13 worth a change: the others wait for a process or a button and do nothing else'),
    (Id: 'redundant-cast';
     Why: 'OFF since 2.12: 881 findings in 49 sets of source; 20 were read, 18 true, 4 worth a change'),
    (Id: 'ampersand-in-caption';
     Why: 'OFF since 2.11: 31 findings in 25 sets of real source; 28 were read, all true, but only 17 worth a change: the others show the name for a moment'),
    (Id: 'dfm-button-wrong-result';
     Why: 'OFF since 2.11: no finding in 25 sets of real source, so there is nothing to judge the rule by'),
    (Id: 'dfm-command-text-twice';
     Why: 'OFF since 2.11: 22 findings in 25 sets of real source, 21 of them in one code base: too few to judge the rule'),
    (Id: 'dfm-form-not-scaled';
     Why: 'OFF since 2.11: 136 findings in 25 sets of real source; 24 were read, all true, but only 14 worth a change'),
    (Id: 'dfm-form-off-screen';
     Why: 'OFF since 2.11: 1 finding in 25 sets of real source is too few to judge the rule (read, right)'),
    (Id: 'item-index-not-checked';
     Why: 'OFF since 2.11: 14 findings in 25 sets of real source are too few to judge the rule (14 read, 11 right and worth a change)'),
    (Id: 'modal-form-not-freed';
     Why: 'OFF since 2.11: 1 finding in 25 sets of real source is too few to judge the rule'),
    (Id: 'modal-result-ignored';
     Why: 'OFF since 2.11: 1 finding in 25 sets of real source is too few to judge the rule'),
    (Id: 'commented-out-code';
     Why: 'OFF since 2.11, a matter of style: 6,902 findings on four older code bases; 40 of 40 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'ifthen-to-if-expression';
     Why: 'OFF since 2.11, a matter of style: 5,228 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'trailing-whitespace';
     Why: 'OFF since 2.11, a matter of style: 4,662 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'redundant-begin-end';
     Why: 'OFF since 2.11, a matter of style: 3,461 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'field-name-prefix';
     Why: 'OFF since 2.11, a matter of style: 2,296 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'identifier-case-mismatch';
     Why: 'OFF since 2.11, a matter of style: 1,811 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'collapsible-if';
     Why: 'OFF since 2.11, a matter of style: 1,255 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'manual-min-max';
     Why: 'OFF since 2.11, a matter of style: 1,120 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'reserved-word-casing';
     Why: 'OFF since 2.11, a matter of style: 932 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'dfm-default-component-name';
     Why: 'OFF since 2.11, a matter of style: 925 findings on four older code bases; 20 of 20 read in the source are true, none worth a change in a program that runs. ' + STYLE_WAY_BACK),
    (Id: 'win64-pointer-cast';
     Why: 'OFF since 2.9: 27 read in the source, 15 right; of the others 2 wrong, 10 true but not worth a change'),
    (Id: 'unsafe-shellexecute';
     Why: 'OFF since 2.9: 26 read in the source, 5 right; of the others 15 true but not worth a change'),
    (Id: 'unrelated-class-cast';
     Why: 'OFF since 2.9: 29 read in the source, 4 right; of the others 1 wrong, 24 true but not worth a change'),
    (Id: 'unreadable-literal';
     Why: 'OFF since 2.9: 32 read in the source, 6 right; of the others 2 wrong, 10 true but not worth a change'),
    (Id: 'unneeded-forward-declaration';
     Why: 'OFF since 2.9: 31 read in the source, 19 right; of the others 1 wrong, 11 true but not worth a change'),
    (Id: 'unconnected-control';
     Why: 'OFF since 2.9: 99 read in the source, 41 right; of the others 6 wrong, 52 true but not worth a change; its buttons and menu items have their own rule since 2.11, command-does-nothing'),
    (Id: 'type-name-prefix';
     Why: 'OFF since 2.9: 32 read in the source, 2 right; of the others 12 true but not worth a change'),
    (Id: 'too-many-locals';
     Why: 'OFF since 2.9: 32 read in the source, 24 right; of the others 1 true but not worth a change'),
    (Id: 'taint-sql-injection';
     Why: 'OFF since 2.9: 20 read in the source, 3 right; among the others are table names that come from the database catalogue; enable it for a program that takes text from outside. ' +
       'For the text of an edit control between quotes of an SQL or filter text there is typed-text-in-sql-literal'),
    (Id: 'typed-text-in-sql-literal';
     Why: 'OFF: 62 findings in 28 code bases, all read and right, but from 8 routines of two programs only, and 20 independent cases are asked for; enable it for every program that puts typed text into SQL or a filter'),
    (Id: 'suboptimal-math';
     Why: 'OFF since 2.9: 28 read in the source, 7 right; of the others 21 true but not worth a change'),
    (Id: 'stream-read-result-ignored';
     Why: 'OFF since 2.9: 40 read in the source, 24 right; of the others 8 wrong, 7 true but not worth a change'),
    (Id: 'stat-gated-destructive';
     Why: 'OFF since 2.9: 24 read in the source, 3 right; of the others 11 wrong'),
    (Id: 'sql-select-star';
     Why: 'OFF since 2.9: 34 read in the source, 11 right; of the others 11 true but not worth a change'),
    (Id: 'sleep-in-vcl';
     Why: 'OFF since 2.9: 32 read in the source, 7 right; of the others 2 wrong, 22 true but not worth a change'),
    (Id: 'same-variable-two-var-params';
     Why: 'OFF since 2.9: 20 read in the source, 0 right'),
    (Id: 'redundant-continue-exit';
     Why: 'OFF since 2.9: 32 read in the source, 14 right; of the others 18 true but not worth a change'),
    (Id: 'redundant-assigned-free';
     Why: 'OFF since 2.9: 52 read in the source, 40 right; of the others 12 true but not worth a change'),
    (Id: 'raw-memory-leak';
     Why: 'OFF since 2.9: 28 read in the source, 9 right; of the others 3 wrong, 5 true but not worth a change'),
    (Id: 'public-field';
     Why: 'OFF since 2.9: 32 read in the source, 7 right; of the others 25 true but not worth a change'),
    (Id: 'overwrite-before-read';
     Why: 'OFF since 2.9: 32 read in the source, 21 right; of the others 2 wrong, 9 true but not worth a change'),
    (Id: 'null-compare';
     Why: 'OFF since 2.9: 23 read in the source, 7 right; of the others 3 wrong'),
    (Id: 'not-implemented-stub';
     Why: 'OFF since 2.9: 22 read in the source, 12 right; of the others 7 true but not worth a change'),
    (Id: 'not-assigned-interface';
     Why: 'OFF since 2.9: 52 read in the source, 15 right; of the others 35 wrong'),
    (Id: 'nil-check-after-dereference';
     Why: 'OFF since 2.9: 32 read in the source, 25 right; of the others 6 true but not worth a change'),
    (Id: 'missing-inherited-ctor';
     Why: 'OFF since 2.9: 20 read in the source, 2 right; of the others 18 true but not worth a change'),
    (Id: 'missing-begin-update';
     Why: 'OFF since 2.9: 40 read in the source, 10 right; of the others 3 wrong, 27 true but not worth a change'),
    (Id: 'manual-inrange';
     Why: 'OFF since 2.9: 32 read in the source, 1 right; of the others 4 wrong, 27 true but not worth a change'),
    (Id: 'managed-type-raw-memory';
     Why: 'OFF since 2.9: 42 read in the source, 20 right; of the others 6 wrong, 15 true but not worth a change'),
    (Id: 'local-shadows-field';
     Why: 'OFF since 2.9: 31 read in the source, 16 right; of the others 9 true but not worth a change'),
    (Id: 'is-prefix-not-boolean';
     Why: 'OFF since 2.9: 24 read in the source, 10 right; of the others 14 true but not worth a change'),
    (Id: 'is-always-true';
     Why: 'OFF since 2.9: 29 read in the source, 18 right; of the others 1 wrong, 10 true but not worth a change'),
    (Id: 'interface-holder-of-non-refcounted';
     Why: 'OFF since 2.9: 20 read in the source, 2 right; of the others 18 true but not worth a change'),
    (Id: 'inherited-wrong-method';
     Why: 'OFF since 2.9: 20 read in the source, 0 right; of the others 20 true but not worth a change'),
    (Id: 'inherited-without-ancestor';
     Why: 'OFF since 2.9: 32 read in the source, 3 right; of the others 8 wrong, 21 true but not worth a change'),
    (Id: 'high-response';
     Why: 'OFF since 2.9: 32 read in the source, 11 right; of the others 5 true but not worth a change'),
    (Id: 'hardcoded-absolute-path';
     Why: 'OFF since 2.9: 32 read in the source, 16 right; of the others 2 wrong, 14 true but not worth a change'),
    (Id: 'halt-in-library';
     Why: 'OFF since 2.9: 29 read in the source, 6 right; of the others 17 true but not worth a change'),
    (Id: 'global-form-variable';
     Why: 'OFF since 2.9: 27 read in the source, 2 right; of the others 6 wrong, 16 true but not worth a change'),
    (Id: 'free-of-parameter';
     Why: 'OFF since 2.9: 24 read in the source, 0 right; of the others 1 wrong, 23 true but not worth a change'),
    (Id: 'float-equality-comparison';
     Why: 'OFF since 2.9: 32 read in the source, 3 right; of the others 9 wrong, 20 true but not worth a change'),
    (Id: 'first-char-address';
     Why: 'OFF since 2.9: 32 read in the source, 21 right; of the others 5 wrong, 6 true but not worth a change'),
    (Id: 'file-exists-toctou';
     Why: 'OFF since 2.9: 26 read in the source, 7 right; of the others 19 true but not worth a change'),
    (Id: 'field-free-without-nil';
     Why: 'OFF since 2.9: 32 read in the source, 4 right; of the others 4 wrong, 24 true but not worth a change'),
    (Id: 'field-by-name-in-loop';
     Why: 'OFF since 2.9: 32 read in the source, 18 right; of the others 1 wrong, 13 true but not worth a change'),
    (Id: 'exception-escapes-thread';
     Why: 'OFF since 2.9: 32 read in the source, 23 right; of the others 5 wrong, 3 true but not worth a change'),
    (Id: 'empty-procedure-body';
     Why: 'OFF since 2.9: 32 read in the source, 7 right; of the others 1 wrong, 24 true but not worth a change'),
    (Id: 'empty-except';
     Why: 'OFF since 2.9: 32 read in the source, 14 right; of the others 18 true but not worth a change'),
    (Id: 'default-encoding-io';
     Why: 'OFF since 2.9: 32 read in the source, 8 right; of the others 6 wrong, 18 true but not worth a change'),
    (Id: 'deep-nesting';
     Why: 'OFF since 2.9: 32 read in the source, 22 right; of the others 3 true but not worth a change'),
    (Id: 'dataset-open-without-close';
     Why: 'OFF since 2.9: 25 read in the source, 5 right; of the others 19 wrong'),
    (Id: 'contradictory-condition';
     Why: 'OFF since 2.9: 32 read in the source, 18 right; of the others 14 true but not worth a change'),
    (Id: 'concat-in-loop';
     Why: 'OFF since 2.9: 32 read in the source, 3 right; of the others 28 true but not worth a change'),
    (Id: 'begin-end-pair-not-in-finally';
     Why: 'OFF since 2.9: 32 read in the source, 22 right; of the others 5 wrong, 5 true but not worth a change'),
    (Id: 'bare-except';
     Why: 'OFF since 2.9: 32 read in the source, 15 right; of the others 17 true but not worth a change'),
    (Id: 'const-casing';
     Why: 'OFF since 2.8: 31450 findings in 26 code bases, 2 of 20 read in the source are right and useful; ' +
       'a naming style; the names of system headers and prefixes such as sTitle are written so on purpose'),
    (Id: 'local-var-casing';
     Why: 'OFF since 2.8: 30209 findings in 26 code bases, 3 of 20 read in the source are right and useful; ' +
       'a naming style; the names are short or carry a prefix on purpose'),
    (Id: 'assert-call';
     Why: 'OFF since 2.8: 2720 findings in 26 code bases, 1 of 20 read in the source are right and useful; ' +
       'the message of a failed Assert names the file and the line already'),
    (Id: 'empty-case-branch';
     Why: 'OFF since 2.8: 427 findings in 26 code bases, 0 of 20 read in the source are right and useful; ' +
       'an empty branch lists a value that needs no action'),
    (Id: 'inherited-bare';
     Why: 'OFF since 2.8: 1100 findings in 26 code bases, 0 of 24 read in the source are right and useful; ' +
       'inherited; without a name passes the same parameters and is the usual form'),
    (Id: 'global-only-uses-edge';
     Why: 'OFF since 2.8: 141 findings in 26 code bases, 8 of 20 read in the source are right and useful; ' +
       'the type of the variable is declared in the same unit, so moving the variable alone removes nothing'),
    (Id: 'duplicate-global-decl';
     Why: 'OFF since 2.8: 14758 findings in 26 code bases, 12 of 20 read in the source are right and useful; ' +
       'names passed on from another unit, constants of the same value and the message numbers of the VCL'),
    (Id: 'gettickcount-wraparound';
     Why: 'OFF since 2.8. Rewritten in 2.9: GetTickCount is reported at 19 places in 97 code bases, 18 of them right; ' +
       'the other half, elapsed time measured with Now, was not counted again'),
    (Id: 'ignored-must-use-result';
     Why: 'OFF since 2.8: 386 findings in 26 code bases, 8 of 20 read in the source are right and useful; ' +
       'SetEvent, a deleted temporary file and Supports with a result variable need no test'),
    (Id: 'lossy-cast';
     Why: 'OFF since 2.8: 334 findings in 26 code bases, 7 of 20 read in the source are right and useful; ' +
       'the text is ASCII by its nature: a host name, a thread name, an identifier'),
    (Id: 'locale-sensitive-conversion';
     Why: 'OFF since 2.8: 639 findings in 26 code bases, 5 of 20 read in the source are right and useful; ' +
       'the text is shown to the user, who wants his own format'),
    (Id: 'case-magic-numbers';
     Why: 'OFF since 2.8: 4061 findings in 26 code bases, 8 of 20 read in the source are right and useful; ' +
       'the label is the number itself: a digit, a bit count, a code page, a version'),
    (Id: 'large-magic-number';
     Why: 'OFF since 2.8: 9304 findings in 26 code bases, 18 of 30 read in the source are right and useful; ' +
       'tables, bit positions of algorithms, dates and limits of tests'),
    (Id: 'fixed-array-counter-unchecked';
     Why: 'OFF since 2.8: 40 findings in 26 code bases, 11 of 20 read in the source are right and useful; ' +
       'the loop ends by its arithmetic or by a test after the step'),
    (Id: 'form-no-ui-path';
     Why: 'OFF since 2.8: 22 findings in 26 code bases, 4 of 22 read in the source are right and useful; ' +
       'forms of test programs, packages and services that share the unit'),
    (Id: 'classname-string-compare';
     Why: 'OFF since 2.8: 52 findings in 26 code bases, 8 of 20 read in the source are right and useful; ' +
       'a plug-in or a converter must not link the class it asks for'),
    (Id: 'maybe-used-before-assignment';
     Why: 'OFF since 2.9: what is proved stays in used-before-assignment. Of this part about 7 of 20 are right: most others test one condition twice (if A then set; .. if A then read); worth a run by hand'),
    (Id: 'maybe-object-leak';
     Why: 'OFF since 2.9: what is proved stays in object-leak. 20 read before the two were split, 10 right: the others are handed to an owner on a way the analysis does not see'),
    (Id: 'outputdebugstring';
     Why: 'OFF since 2.8: 20 read, 14 right: the others are the last resort of an error handler or a trace on purpose'),
    (Id: 'taint-command-injection';
     Why: 'OFF since 2.8: 29 read, 2 right: a program that starts itself or an editor with its own command line is no attack; enable it for a server'),
    (Id: 'writeln-in-source';
     Why: 'OFF since 2.8: 20 read, 8 right: the others call a method WriteLn of the class or belong to a console program'),
    (Id: 'unsafe-string-api';
     Why: 'OFF since 2.8: 26 read, 10 right: the others copy a short literal or a text whose length was just measured'),
    (Id: 'pchar-arithmetic';
     Why: 'OFF since 2.8: 20 read, 0 right: PChar + N counts characters on every platform; all were text scanners'),
    (Id: 'message-handler-without-inherited';
     Why: 'OFF since 2.8: 22 read in open source and own code, none where a lost default processing was proven: the message is an own one or the handler does the whole work'),
    (Id: 'out-param-not-set';
     Why: 'OFF since 2.8: 30 read, 18 right: the others return False or an error code, which says that the parameter has no value'),
    (Id: 'virtual-never-overridden';
     Why: 'OFF since 2.8: 30 read, 21 right: in a library the override is written by its user'),
    (Id: 'method-pascalcase';
     Why: 'OFF since 2.8: 34 read, 18 right: names of a C or COM interface, event handlers of a component with a lower case prefix, a house style with underscores'),
    (Id: 'param-name-prefix';
     Why: 'OFF since 2.8: 34 read, 29 right: the names of an event or override are given by somebody else, and many projects use no prefix; enable it in a house profile'),
    (Id: 'property-getter-with-effect';
     Why: 'OFF since 2.8: 60 read, 21 right: most getters fill a value once and keep it'),
    (Id: 'parameter-type-too-wide';
     Why: 'OFF since 2.8: 20 read, 8 right: true, but in a private routine or for a type with a meaning nobody wants the change'),
    (Id: 'taint-path-traversal';
     Why: 'OFF since 2.8: 46 read, 1 right: a path from the command line, a dialog or a file of the user is no attack in a desktop or console program; enable it for a server'),
    (Id: 'property-accessor-name';
     Why: 'OFF since 2.5: a naming-style opinion; enable with --enable property-accessor-name or a house profile'),
    (Id: 'method-could-be-static';
     Why: 'OFF since 2.5: a refactoring-style opinion; enable with --enable method-could-be-static or a house profile'),
    (Id: 'index-possibly-out-of-range';
     Why: 'OFF since 2.4: 562 findings on four code bases, 5 of 61 judged true; ' +
       'the rule fixed-array-counter-unchecked reports the step-counter / count-copy overruns by evidence (OFF too since 2.8)'),
    (Id: 'processmessages-in-handler';
     Why: 'OFF since 2.12: 228 findings in 49 sets of source; 20 were read, 13 worth a change: in a progress or idle event the call is what the author wants, ' +
       'and the assignment of the method (OnIdle := Application.ProcessMessages) calls nothing'),
    (Id: 'boolean-flag-parameter';
     Why: 'OFF since 1.68: 566 findings in 251 files on drag-lint, 49 / 27 on a client application, 30 / 9 on its server, 14 / 4 on YADF; ' +
       'sample: every hit matches, but 1 of 4 is a routine worth splitting (the rest are mode / endianness switches)'),
    (Id: 'data-clump';
     Why: 'OFF since 1.68: 382 findings in 163 files on drag-lint, 29 / 12 on a client application, 34 / 12 on its server, 3 / 2 on YADF; ' +
       'sample: 1 of 4 a real clump, 2 context parameters (connection + transaction, session context), 1 vendored code'),
    (Id: 'default-parameter';
     Why: 'OFF since 1.68: 331 findings in 118 files on drag-lint, 285 / 159 on a client application, 147 / 18 on its server, 1 on YADF; ' +
       '25 of 25 sampled true, but a default only costs across a package / DLL boundary, and an .exe recompiles every caller'),
    (Id: 'method-order';
     Why: 'OFF since 1.68: 123 findings in 108 files on drag-lint, 273 / 243 on a client application, 192 / 161 on its server; ' +
       '25 of 25 sampled true, but pure layout: reaching zero moves method bodies in hundreds of files'),
    (Id: 'routine-nesting-depth';
     Why: 'limits 2 / 6 since 1.68 (were 1 / 3): drag-lint 216 -> 49 findings, a client application 6 -> 1, its server 9 -> 3; ' +
       'sample at 1 / 3: 4 of 4 were depth-2 helpers or 6-routine helper sets; the survivors nest 7 to 20 routines'),
    (Id: 'duplicate-code';
     Why: 'threshold 150 tokens since 1.68 (was 90): drag-lint 180 -> 25 findings, a client application 270 -> 99, its server 59 -> 16, YADF 1; ' +
       'sample at 150: 5 of 5 real copies (190-338 tokens); at 90, 1 of 4 a declaration window 40 lines from its twin'),
    (Id: 'hardcoded-string';
     Why: 'OFF (measured in 1.67): 5127 findings on drag-lint, 61 on YADF, 940 on a client application, 453 on its server (5.5 / kloc); ' +
       '48 sampled: 14 true, 3 false, 31 intentional diagnostic / CLI / log text'),
    (Id: 'todo-comment';
     Why: 'OFF (measured in 1.67): 0 findings on drag-lint, 5 on YADF, 83 on a client application, 43 on its server; 29 sampled: 10 true, ' +
       '5 false, 14 generated stubs; kept OFF after the FP fixes because compiler-magic-comments reports the same markers'),
    (Id: 'unchecked-conversion';
     Why: 'OFF (measured in 1.67): 0 findings on drag-lint, YADF, a client application and its server (1.19 M lines), so its precision ' +
       'cannot be measured and the hint keeps its default'));

function DefaultReasonFor(const AId: string): string;
begin
  Result:= '';
  for var R: TDefaultReason in DEFAULT_REASONS do
    if SameText(R.Id, AId) then Exit(R.Why);
end;

type
  { One RULE_SUPERSEDED_BY row: the superseded id and the id that supersedes it. }
  TRuleSupersession = record
    OldId: string;
    NewId: string;
  end;

const
  { 2.4 MARKSUP24: the machine-readable form of a "SUPERSEDED by" title. }
  RULE_SUPERSEDED_BY: array[0..0] of TRuleSupersession = (
    (OldId: 'public-writable-field'; NewId: 'public-field'));

/// <summary>The rule that supersedes ARuleId: a superseded rule reports a subset of the same sites with the same
/// remedy, so a site both rules report is ONE finding (the superseding one's).</summary>
/// <param name="ARuleId">A rule id; compared case-insensitively.</param>
/// <returns>The superseding rule id, or '' when ARuleId is superseded by nothing.</returns>
/// <remarks>The one table behind TRuleInfo.SupersededBy (`rules --json` superseded_by) and
/// DRagLint.Lint.Supersede.DropSupersededTwins. Today one row: public-writable-field -> public-field
/// (1.67 DECIDE, owner 2026-12-07). Pure; thread-safe.</remarks>
function SupersedingRuleOf(const ARuleId: string): string;
begin
  Result:= '';
  for var S: TRuleSupersession in RULE_SUPERSEDED_BY do
    if SameText(S.OldId, ARuleId) then Exit(S.NewId);
end;

function PreferredRuleOf(const ARuleId: string; out ASameColumn: Boolean): string;
begin
  ASameColumn:= SameText(ARuleId, 'unchecked-conversion');
  if ASameColumn then Exit('input-text-not-checked');
  { 2.12: a value typed into a control says more than "a variable", and its message shows the parameter }
  if MatchText(ARuleId, ['sql-injection-concat', 'sql-injection-format', 'taint-sql-injection']) then Exit('typed-text-in-sql-literal');
  if SameText(ARuleId, 'parser-error') then Exit('syntax-error');
  { 2.18: Name := FName inside `with Dest as TMe do`: the finding says that nothing is copied, not only that a name is hidden }
  if SameText(ARuleId, 'with-hides-outer-symbol') then Exit('self-assignment');
  Result:= if SameText(ARuleId, 'dfm-form-off-screen') then 'dfm-dialog-position' else SupersedingRuleOf(ARuleId);
end;

function LintAllOnlyRules: TArray<string>;
begin
  Result:= ['ambiguous-unit-reference', 'datamodule-component-unused', 'datamodule-too-large', 'datamodule-ui-unit-in-uses',
    'dataset-shared-by-unrelated-forms', 'dfm-component-unused', 'di-build-missing', 'di-captive-dependency',
    'di-duplicate-registration', 'di-impl-not-implementing', 'di-per-thread-in-task', 'di-registered-never-resolved',
    'di-registration-unreachable', 'di-resolve-in-hot-handler', 'di-resolve-unregistered', 'doc-example-does-not-compile', 'duplicate-interface-guid',
    'form-no-ui-path', 'implicit-package-import', 'lock-order-inversion', 'main-thread-deadlock', 'member-could-be-private',
    'privileged-action-without-check', 'random-without-randomize', 'repeated-string-literal', 'sent-not-handled',
    'ui-call-in-console-or-service', 'ui-call-reachable-in-console-or-service', 'waitfor-synchronize-deadlock'];
end;

procedure RegisterProviderRules(const ARows: TArray<TRuleInfo>);
begin
  GProviderRows:= GProviderRows + ARows;
  for var R: TRuleInfo in ARows do
    if not R.DefaultEnabled then GProviderOff:= GProviderOff + [R.Id];
end;

procedure RegisterSidecarFixRule(const AId: string; ARisky: Boolean);
var
  Prior: Boolean;
begin
  if AId = '' then Exit;
  TMonitor.Enter(GSidecarFixes);
  try
    if GSidecarFixes.TryGetValue(AId, Prior) then ARisky:= ARisky or Prior;
    GSidecarFixes.AddOrSetValue(AId, ARisky);
  finally
    TMonitor.Exit(GSidecarFixes);
  end;
end;

function IsSidecarFixRule(const AId: string; out ARisky: Boolean): Boolean;
begin
  TMonitor.Enter(GSidecarFixes);
  try
    Result:= GSidecarFixes.TryGetValue(AId, ARisky);
    if not Result then ARisky:= False;
  finally
    TMonitor.Exit(GSidecarFixes);
  end;
end;


{ True when a sidecar "fix" value (object or array of objects) has an entry
  marked "risky": true. }
function SidecarFixIsRisky(const AFix: TJSONValue): Boolean;
var
  V: TJSONValue;
begin
  Result:= False;
  if AFix is TJSONObject then
  begin
    V:= TJSONObject(AFix).GetValue('risky');
    Exit((V <> nil) and SameText(V.Value, 'true'));
  end;
  if AFix is TJSONArray then
    for var Item: TJSONValue in TJSONArray(AFix) do
      if SidecarFixIsRisky(Item) then Exit(True);
end;

function MarkerExpectedHash(const ALines: TArray<string>; const ARuleId: string;
  AStartLine, AMetric: Integer): string;
begin
  { v1511 Y4: the versioned hash for a routine-metric rule, the 1.51.0 hash for every
    other rule. A VERIFIER must not compare this for equality -- use
    DRagLint.Lint.MarkerHash.MarkerVerdict, or every legacy metric marker reads stale. }
  Result:= DRagLint.Lint.MarkerHash.ExpectedHash(ALines, ARuleId, AStartLine, AMetric);
end;

function DocCommentMarkerLine(const ALines: TArray<string>; ALine: Integer): Integer;

  function IsDocLine(AIdx: Integer): Boolean;
  begin
    Result:= TrimLeft(ALines[AIdx]).StartsWith('///');
  end;

begin
  Result:= ALine;
  if (ALine < 1) or (ALine > Length(ALines)) or not IsDocLine(ALine - 1) then Exit;
  var Idx: Integer:= ALine; { 0-based index of the line after ALine }
  while (Idx < Length(ALines)) and IsDocLine(Idx) do Inc(Idx);
  if Idx < Length(ALines) then Result:= Idx + 1;
end;

function IsRoutineMetricRule(const ARuleId: string): Boolean;
var
  R: string;
begin
  for R in ROUTINE_METRIC_RULES do
    if SameText(R, ARuleId) then Exit(True);
  Result:= False;
end;

function MetricHash(const AWindowHash: string; AMetric: Integer): string;
begin
  Result:= LowerCase(Copy(THashSHA2.GetHashString(AWindowHash + '|' + IntToStr(AMetric)), 1, 4));
end;

function MkParam(const AName, AType, ADefault: string): TRuleParam;
begin
  Result.Name:= AName;
  Result.ParamType:= AType;
  Result.DefaultVal:= ADefault;
  Result.Values:= '';
end;

{ The parameters of a query rule that the lint settings know (VALUE_PARAMS). }
function ValueParamsOf(const pRuleId: string): TArray<TRuleParam>;
begin
  Result:= nil;
  for var Known: TValueParam in VALUE_PARAMS do
  begin
    if not SameText(Known.RuleId, pRuleId) then Continue;
    var Param: TRuleParam:= MkParam(Known.Name, if Known.Preset = 'false' then 'bool' else 'string', Known.Preset);
    if Param.ParamType <> 'bool' then Param.Values:= Known.Values;
    Result:= Result + [Param];
  end;
end;

class function TRuleCatalog.BuiltinRegistry: TArray<TRuleInfo>;  // dl:ok method-too-long@2565 -- INT-1.62 (was 2026-11-24 INT-W2; Q2RULES added data-clump + speculative-generality rows): one catalog row per rule (1.54 added rows); design-level finding, not a local equivalent edit v169 INT-ROLL7: catalog rows added through 1.69; still one row per rule v200 SELFLINT: catalog rows added through 1.71 (credential-exposure); still one row per rule DLSELFFIX24: re-read after the routine/line changed, the reasoning above still holds SELFLZ24: registry table grew with the 2.4 rules; still one declarative list, splitting would scatter the catalog DOCEX29: one row added
var
  L: TList<TRuleInfo>;
  procedure B(const AId, ACat, ASev, ATitle: string; AEnabled: Boolean = True;  // dl:ok too-many-parameters@2c1c -- REVIEWED 2026-11-21 SLZ-S05: 8 parameters; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
    const AParams: TArray<TRuleParam> = nil; ANeedsCompiler: Integer = 0; ACompatSince: Integer = 0);
  var R: TRuleInfo;
  begin
    R:= Default(TRuleInfo);
    R.Id:= AId;
    R.Category:= ACat;
    R.DefaultSeverity:= ASev;
    R.Title:= ATitle;
    R.Source:= 'builtin';
    R.DefaultEnabled:= AEnabled;
    R.Params:= AParams;
    R.NeedsCompiler:= ANeedsCompiler;
    R.CompatSince  := ACompatSince;
    L.Add(R);
  end;
begin
  L:= TList<TRuleInfo>.Create;
  try
    { --- bug-patterns --- }
    B('syntax-error',                  'bug-patterns', 'error',   'Source has a syntax error');
    B('unbalanced-begin-end',          'bug-patterns', 'warning', 'Unbalanced begin/end');
    B('raise-in-finally',              'bug-patterns', 'warning', 'raise inside a finally block masks the in-flight exception');
    B('code-after-exit',               'bug-patterns', 'warning', 'Unreachable code after a statement that always leaves (Exit/raise/Break/Continue/Halt)');
    B('control-flow-in-finally',       'bug-patterns', 'warning', 'Exit/Break/Continue/Halt inside a finally block');
    B('missing-inherited-ctor',        'bug-patterns', 'warning', 'Constructor without an inherited call', False);
    B('missing-inherited-dtor',        'bug-patterns', 'warning', 'Destructor without an inherited call');
    B('float-equality-comparison',     'bug-patterns', 'warning', 'Floating-point value compared with =', False);
    B('length-zero-compare',           'bug-patterns', 'info',    'Length(s) compared to 0 -- use s = '''' / s <> ''''', False); { OFF since 2.12, profile style }
    B('string-equality-comparison',    'bug-patterns', 'info',    'String compared with = -- consider SameText/SameStr semantics', False); { OFF by default. Since 2.6 it is silent where the letter case is already settled: both sides folded to one case, a value told apart by several codes of one letter case, a command-line switch (DRagLint.Diagnostics.TextOrigin). What is left still cannot tell "meant case-insensitive, wrote =" from "meant case-sensitive, wrote =", so it stays a tool for a deliberate case-sensitivity audit; opt in via "enabled" }
    B('format-argument-count',         'bug-patterns', 'error',   'Format() argument count does not match the specifiers');
    B('format-specifier-type-mismatch','bug-patterns', 'error',   'Format() specifier type does not match the literal argument');
    B('format-specifier-invalid',      'bug-patterns', 'error',   'Format() literal has an invalid specifier (%q, trailing %, %-) -- EConvertError at run time', False);
    B('loop-executes-at-most-once',    'bug-patterns', 'warning', 'Loop body starts with Exit/Break/raise -- runs at most once');
    B('virtual-method-in-constructor', 'bug-patterns', 'warning', 'Virtual/dynamic method called from a constructor', False);
    B('try-except-swallowed',          'bug-patterns', 'warning', 'try..except swallows the exception (no raise/log)');
    B('criticalsection-not-released',  'bug-patterns', 'error',   'Critical section acquired without a matching Leave/Release/TMonitor.Exit in finally');
    B('ui-access-in-thread',           'bug-patterns', 'warning', 'UI access (.Caption :=, .SetFocus, Application.ProcessMessages, ...) in thread code named in the same file: Execute of a class whose ancestry in that file reaches a *thread* name, or a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future or TParallel.For; never needs an index');
    B('global-form-variable',          'bug-patterns', 'warning', 'Unit-level global variable of the form class type -- potential leak', False);
    B('unsafe-typecast-without-is',    'bug-patterns', 'warning', 'Hard cast TFoo(x) of an object reference with no guarding ''x is TFoo''; with a 1.44 index (ref_types) also T(a.b) and T(F(x)), and only when the index and the library prove both ends are classes and the cast narrows (no record casts, no upcasts)', False); { OFF by default -- heuristic; many unguarded casts are provably safe. Opt in via "enabled" }
    B('exception-constructed-but-not-raised', 'bug-patterns', 'warning', 'Exception E...Create(...) constructed as a statement but never raised');
    B('duplicate-exception-handler',   'bug-patterns', 'warning', 'Two ''on <Class>'' handlers for the same class in one try -- the second is unreachable');
    B('repeated-else-if-condition',    'bug-patterns', 'warning', 'The same condition repeats in an if/else-if chain -- the later branch is unreachable');
    B('property-references-itself',    'bug-patterns', 'warning', 'A property''s read/write accessor is the property itself -- infinite recursion', True);
    B('exhaustive-enum-case',          'bug-patterns', 'warning', 'case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)', False); { OFF by default -- a case handling a subset with no else is common; opt in via "enabled" }
    B('lossy-cast',                    'bug-patterns', 'info',    'Ansi-narrowing cast of a Unicode string -- characters outside the code page are lost (W1057)', False);

    { --- resource-lifetime --- }
    B('freeandnil-on-interface',       'resource-lifetime', 'warning', 'FreeAndNil on an interface reference');
    B('interface-object-mixing',       'resource-lifetime', 'info',    'Object aliased into an interface AND manually freed in the same routine -- dual-handle double-free risk', False); { OFF by default -- first-cut same-routine heuristic; opt in via "enabled" }
    B('unprotected-object-free',       'resource-lifetime', 'warning', 'Object created + freed without try-finally');
    B('use-after-free',                'resource-lifetime', 'warning', 'Object used after it was freed (Free, Destroy, DisposeOf, FreeAndNil)');
    B('destructor-without-override',   'resource-lifetime', 'warning', 'Destructor not declared ''override'' -- hides the inherited destructor (leak)');
    B('create-inside-try',             'resource-lifetime', 'warning', 'Object constructed inside the try..finally that frees it, with no value before -- construct before the try');
    B('abstract-method-instantiation', 'resource-lifetime', 'warning', 'TFoo.Create on a class with an unimplemented abstract method -- raises EAbstractError (store-backed)');

    { --- security --- }
    B('unsafe-shellexecute',           'security', 'error',   'A command line built at runtime: WinExec/CreateProcess with a non-literal command, or ShellExecute with runtime parameters, a non-plain verb, or an interpreter as lpFile', False);
    B('path-traversal',                'security', 'warning', 'Concatenated path passed to a file API -- path traversal risk');
    { Was rules\hardcoded-absolute-path.scm ("any literal starting with a drive letter,
      anywhere") until 2026-08-31; the .scm pair was DELETED, not filtered, so the
      built-in owns this id unconditionally and there is no dual implementation to drift.
      Design: docs\INBOX-b7-path-literal-reverse-taint-plan.md. Severity stays info and
      the id is unchanged so existing dl:ok markers and baselines keep matching.
      NARROWED 2026-09-01 to an ABSOLUTE ROOT (owner ruling); the title below moved
      with it. Rationale lives at IsPathPortion in DRagLint.Diagnostics.AstChecks.
      THIRD TIER added 2026-09-02 (owner ruling 2): a literal reaching NO sink is
      no longer silent, it reports at info for review. See ReportOrphanLiterals. }
    B('hardcoded-absolute-path',       'security', 'info',    'A hardcoded ABSOLUTE root -- a drive letter or a UNC lead. A COMPLETE path reaching a file/directory/ini/dataset-location sink reports at warning; a bare root at info; a literal reaching NO modelled sink at info, for review (a relative path and a bare file name + extension are allowed)', False);
    B('weak-random-for-security',      'security', 'warning', 'A security-named variable is generated with System.Random (not a CSPRNG)');
    B('dfm-hardcoded-credential',      'security', 'warning', 'A credential-named DFM property (Password/Secret/ApiKey) holds a literal string');
    B('insecure-temp-file',            'security', 'warning', 'File written to a hardcoded temp path (\Temp\, C:\Temp) -- predictable/insecure location');

    { --- platform --- }
    B('win64-pointer-cast',            'platform', 'warning', 'Pointer cast to a 32-bit integer type -- unsafe on Win64', False);
    B('nativeint-truncation',          'platform', 'warning', 'NativeInt/pointer-sized value cast to a 32-bit integer type -- truncates on Win64');
    B('default-encoding-io',           'platform', 'warning', 'TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), methods of other classes, a type-name receiver and an encoding passed as a call or variable are exempt', False); { OFF by default; opt in via "enabled": ["default-encoding-io"] }

    { --- complexity (all parameterized) --- }
    B('too-many-parameters',  'complexity', 'info', 'Routine has too many parameters', False, [MkParam('threshold','int','7')]); { OFF since 2.13 }
    B('too-many-locals',      'complexity', 'info', 'Routine has too many local variables', False, [MkParam('threshold','int','25')]);
    { v(2026-08-10): 120 -> 250. Measured over drag-lint's own 94 files: median
      flagged body is 182 lines, p75 is 300. A threshold BELOW the median of
      what it flags is not selecting outliers, it is describing the codebase. }
    B('method-too-long',      'complexity', 'info', 'Routine body is too long', True, [MkParam('threshold','int',IntToStr(DEFAULT_METHOD_TOO_LONG))]);
    B('deep-nesting',         'complexity', 'info', 'Nesting is too deep', False, [MkParam('threshold','int','5')]);
    B('too-many-exit-points', 'complexity', 'info', 'Routine has too many Exit statements', True, [MkParam('threshold','int','5')]);
    { WARNING, not error, on the requester's own pre-authorisation: they asked for
      error and said to ship as a warning first if a corpus scan made that look
      optimistic. Enabled by DEFAULT because the CLI runs it unconditionally --
      a catalog that said 'off' while the engine fired would be two surfaces
      disagreeing about the same input. }
    B('stat-gated-destructive', 'bug-patterns', 'warning', 'Destructive act gated on a file-existence check (a failed stat answers False)', False, []);
    { v(2026-08-10): THE COMPLEXITY THRESHOLDS WERE FLAGGING THE MEDIAN.
      Measured across drag-lint's own corpus (94 files, 2,499 findings):

        rule                    old  median  p75   p90   max     old count
        cyclomatic-complexity    15      22   30    55    264          180
        cognitive-complexity     25      40   65   124  10572          165

      A cyclomatic threshold of 15 against a median flagged value of 22 does not
      identify outliers -- it reports that this codebase exists, 180 times. The
      new values sit at p75, which reports ~43 and ~41 routines respectively:
      few enough to read, and the genuine monsters are untouched (ParseArgs in
      DRagLint.CLI.pas measures cyclomatic 264 / cognitive 10,572 and fires at
      any threshold anyone would defend).

      These are DEFAULTS, not a verdict on your code: `thresholds` in
      drag-lint-lint.json overrides both per project. A team that wants the
      stricter historical values simply sets them back. }
    B('cyclomatic-complexity','complexity', 'info', 'Cyclomatic complexity is too high', True, [MkParam('threshold','int',IntToStr(DEFAULT_CYCLOMATIC_THRESHOLD))]);
    B('cognitive-complexity', 'complexity', 'info', 'Cognitive complexity is too high (nesting-weighted)', True, [MkParam('threshold','int',IntToStr(DEFAULT_COGNITIVE_THRESHOLD))]);
    B('case-with-too-few-branches','complexity', 'hint', 'case has fewer than N branches -- an if is clearer', False, [MkParam('threshold','int','2')]); { OFF since 2.13 }
    B('boolean-expression-complexity','complexity', 'info', 'Boolean expression has more than N and/or/xor operators', True, [MkParam('threshold','int','4')]);
    B('duplicate-code',       'complexity', 'info', 'Duplicated code block detected (Type-2, renamed-identifier tolerant)', True, [MkParam('threshold','int','150')]); { 150 since 1.68 (DEFAULTS168, was 90) = CloneChecks.DUPLICATE_CODE_MIN_TOKENS }
    B('unit-too-large',       'complexity', 'info', 'Unit exceeds N source lines', True, [MkParam('threshold','int','2000')]);

    { --- firedac --- }
    B('firedac-open-execsql-mismatch', 'firedac', 'warning', 'Open vs ExecSQL does not match the SQL kind');
    B('dataset-open-without-close',    'firedac', 'warning', 'Dataset opened without a matching Close in finally', False);
    B('field-by-name-in-loop',         'firedac', 'warning', 'FieldByName called inside a loop -- cache the field', False);

    { --- dead-code --- }
    B('unused-local',          'dead-code', 'hint',    'Local variable is never used');
    B('unused-parameter',      'dead-code', 'warning', 'Parameter is never used');
    B('identical-then-else',   'dead-code', 'warning', 'then and else branches are identical');
    B('referenced-never-set',  'dead-code', 'warning', 'Private field is read but never assigned');
    B('redundant-parentheses', 'dead-code', 'hint',    'Redundant parentheses around a single term or nested parens', False); { OFF since 2.12, profile style }
    { OFF by default -- owner ruling, 2026-08-13: "I often do this and forget to
      clean it, or comment out debug output when I do not need it but might need
      it later." Deliberately-parked code is a normal working habit here, so the
      rule was reporting an intent it cannot distinguish from an accident.
      It also cannot tell code from PROSE ABOUT code: both YADF findings were a
      doc comment showing a before/after example of what the formatter does.
      Opt back in per project with "enabled":["commented-out-code"]. }
    B('commented-out-code',    'dead-code', 'hint',    'Comment appears to be commented-out code (assignment, call, if or for); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported', False);
    B('function-result-ignored','dead-code','hint',    'Result of a same-unit function call is discarded', False); { OFF by default -- FP-prone (builders/adders/runners legitimately discard results); opt in via "enabled" }
    B('redundant-cast',        'dead-code', 'hint',    'Cast of a value to the type it already has (no-op); with a 1.44 index (ref_types) also T(a.b), T(F(x)) and x as T, and the index overrules the per-file type map', False);

    { --- data-flow --- }
    B('used-before-assignment','data-flow', 'error',   'Variable used before assignment: no path to the use assigns it; with an index (ref_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)', True, [MkParam('case-else-assumed-exhaustive','int','0')]);
    B('maybe-used-before-assignment','data-flow', 'warning', 'Variable may be used before assignment: some path to the use assigns it and another does not', False);
    B('function-result-not-set','data-flow','warning', 'Function Result not assigned on every path');
    B('out-param-not-set',     'data-flow', 'warning', 'out parameter not assigned on every path', False);
    B('overwrite-before-read', 'data-flow', 'warning', 'Value overwritten before it is read', False);
    B('write-only-local',      'data-flow', 'info',    'Local assigned but never read');
    B('local-only-out-arg', 'data-flow', 'info', 'Local that only receives out arguments and is read nowhere; the out mode comes from the signature, or from the receiver''s static type (ref_types) on a method', False); { OFF: 1.46 lane t1 }
    B('dead-store-before-out-arg', 'data-flow', 'warning', 'Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver''s static type (ref_types) on a method', False); { OFF: 1.46 lane t1 }
    B('loop-var-after-loop',   'data-flow', 'warning', 'Loop variable used after the loop');
    B('object-leak',           'data-flow', 'warning', 'Created object is lost: no path frees it, stores it or hands it over');
    B('maybe-object-leak',     'data-flow', 'info',    'Created object may leak: some path does not free it or hand it over', False);
    B('not-assigned-interface','data-flow', 'warning', 'Interface variable dereferenced before assignment (nil interface call)', False);
    B('double-free',           'data-flow', 'warning', 'Object freed twice on a path with no reassignment between (double free)');

    { --- naming (all info; two ship disabled) --- }
    B('type-name-prefix',    'naming', 'info', 'Type name must carry the configured prefix', False,
      [MkParam('class_prefix','string','T'), MkParam('exception_prefix','string','E'),
       MkParam('interface_prefix','string','I'), MkParam('pointer_prefix','string','P')]);
    B('field-name-prefix',   'naming', 'info', 'Field name must carry the configured prefix', False,
      [MkParam('field_prefix','string','F')]);
    { ON since 1.52.2 (owner ruling Q7): accepted-prefix LIST, F always reported,
      typed Hungarian prefixes accepted unless param_hungarian = off. }
    B('param-name-prefix',   'naming', 'info', 'Parameter name must carry one of the accepted prefixes (default p, A); a field-prefixed (F) parameter is always reported; Value, Source and Owner are exempt (param_exempt)', False,
      [MkParam('param_prefix','string','p'),
       MkParam('param_prefixes','stringlist','p,A'),
       MkParam('param_exempt','stringlist','Value,Source,Owner'),
       MkParam('param_hungarian','string','allowed')]);
    B('method-pascalcase',   'naming', 'info', 'Method/routine name casing', False,
      [MkParam('method_case','string','PascalCase')]);
    B('const-casing',        'naming', 'info', 'Constant name casing', False,
      [MkParam('const_case','stringlist','PascalCase,UPPER_CASE')]);
    { 2026-10-13: two unit/class-level consts or vars that differ only by
      underscores (StationType_Operator / StationTypeOperator). }
    B('confusable-identifier', 'naming', 'warning', 'Two declarations differ only by underscores', False);
    B('local-var-casing',    'naming', 'info', 'Local variable name casing', False,
      [MkParam('local_case','string','PascalCase')]);
    { Split out of local-var-casing (2026-08-10). Casing is high-noise and this
      is high-signal, so they are separately tunable: a local named FName reads
      as an object field and is not one. Shares field_prefix/param_prefix with
      the field/param rules rather than declaring its own, so "what F means"
      has ONE answer across the whole naming family. }
    B('local-field-prefix',  'naming', 'info', 'Local variable wears the field/param prefix', False,
      [MkParam('field_prefix','string','F'),
       MkParam('param_prefix','string','p')]);
    B('unit-name-matches-file','naming','info', 'Unit name must equal the file base name');
    B('reserved-word-casing','naming', 'info', 'Reserved words must be lowercase', False,
      [MkParam('keyword_case','string','lowercase')]);
    B('hungarian-or-short-identifier','naming','info','Short or Hungarian-prefixed identifier', False,
      [MkParam('min_identifier_len','int','3'),
       MkParam('hungarian_prefixes','stringlist','lpsz,psz,sz,lp,int,str,dw,b,p,n'),
       MkParam('short_identifier_check','bool','false')]);

    { --- structure --- }
    B('line-too-long',                    'structure', 'warning', 'Line longer than 1020 characters -- dcc64 compiles it only at some file offsets (F2069)'); { ON by default: owner ruling D3 2026-10-25 }
    B('multiple-statements-per-line',     'structure', 'hint',    'Two or more statements share one source line', False); { OFF by default -- pure style; opt in via "enabled" }

    { --- refactoring (Fowler catalog; v0.79) --- }
    B('magic-literal', 'refactoring', 'hint', 'Unexplained numeric literal -- extract a named constant', False); { OFF by default -- medium-FP, opt in via "enabled" }
    B('boolean-flag-parameter', 'refactoring', 'hint', 'Boolean flag parameter selects behavior -- consider splitting the routine', False); { OFF by default since 1.68 (DEFAULTS168) -- DefaultReasonFor }
    B('message-chain', 'refactoring', 'hint', 'Message chain too long -- consider Hide Delegate', True, [MkParam('threshold','int','4')]); { ON by default -- see FP-sanity note in DeadCodeChecks.pas }
    B('public-writable-field', 'refactoring', 'info', 'SUPERSEDED by public-field -- public class field, expose via a property instead', False); { 1.67 DECIDE (owner 2026-12-07): duplicates public-field (+97 on DL); OFF by default, id kept, runnable with --rule }
    B('loop-control-flag', 'refactoring', 'hint', 'Loop exit driven by a boolean flag -- consider Break (not a fixpoint flag reset in the body, a flag set only in a nested loop, Result, or a flag read after the loop)', False); { OFF since 2.12 -- riskiest heuristic of the batch; opt in via "enabled" }
    B('mutable-global-variable', 'refactoring', 'info', 'Mutable global variable in a unit interface section, or a public class var -- shared mutable state (Fowler Global Data); implementation-section, program-file, threadvar, class-body var and private class var blocks are not reported; a variable only one routine writes (a lazy singleton) is a hint', False); { OFF since 2.12 -- DefaultReasonFor }
    B('repeated-type-switch', 'refactoring', 'info', 'Same case-selector repeated across 3+ methods -- Replace Conditional with Polymorphism (project-wide)', False); { OFF by default -- medium-FP (message-map dispatches, name-based grouping); opt in via "enabled" }
    B('middle-man', 'refactoring', 'info', 'Class mostly delegates to one field -- Remove Middle Man (inline or expose the delegate)', False); { OFF by default -- facades/interposers/OTA-NTA wrappers are legitimate middle-men; opt in via "enabled" }
    B('feature-envy', 'refactoring', 'info', 'Method accesses another class more than its own -- Move Method closer to the data it uses', False, [MkParam('minAccess','int','3')]); { OFF by default -- target-class resolution is name-based (no type inference), so the own/foreign split is heuristic; opt in via "enabled" }
    B('split-variable', 'refactoring', 'info', 'Local reused for two unrelated purposes (disjoint lifetimes) -- Split Variable into two locals', False); { OFF by default -- M2 two-live-range flow signal (linear routines only); opt in via "enabled" }
    B('separate-query-from-modifier', 'refactoring', 'info', 'Value-returning function also mutates state -- Command-Query Separation violation; split into a pure query and a command', False); { OFF by default -- inherently noisy (lazy getters, fluent mutators); conservative field-write predicate; opt in via "enabled" }

    { --- review markers (dl:ok; 2026-08-12) ---
      Meta-rules ABOUT the suppression mechanism, emitted by the one central
      marker filter rather than by any checker. They ship ON (reason-unreviewed
      excepted, see below): a review marker
      that has quietly stopped describing its code is the exact silent-wrong-
      answer this project keeps paying for, so noticing it is the default. }
    B('review-marker-stale',  'review-markers', 'hint', 'dl:ok marker no longer matches the line it reviews -- the finding is reported again; re-review and re-mark');
    B('review-marker-unused', 'review-markers', 'hint', 'dl:ok marker records a finding that no longer occurs -- remove the marker');
    { The sibling of the rule above, and the more important of the two: `unused`
      catches a marker that has stopped matching, this catches one that NEVER
      matched. A hand-written `dl:ok rule: prose` parses into a rule id that does
      not exist, so it suppressed nothing and was reported by nothing -- the
      source read as reviewed while the linter had never agreed. hint, not
      warning, because the remedy is always a one-line edit. }
    B('review-marker-malformed', 'review-markers', 'hint', 'dl:ok names something that is not a rule id -- the marker suppresses nothing');
    { The third way a marker can suppress nothing while reading as a review: its
      @hash was never computed. `@0000` or a non-hex `@xxxx` on a `//` marker, or
      an all-zero one stranded in a block comment where no marker is ever read
      (INBOX B1: LintTree.pas carried exactly that, and stale/unused were both
      clean over it). ON, because it cannot flood: it needs a known rule id AND a
      hash no hash function produces, and in block comments only the all-zero
      form counts, so prose quoting the grammar stays silent. }
    B('review-marker-remeasured', 'review-markers', 'hint', 'dl:ok marker still valid but stamped under the 1.51.0 hash or an older measure algorithm -- re-measured under the v2 hash; re-stamp with `allow` (OFF: a default run prints one stderr summary line instead)', False);
    B('review-marker-placeholder-hash', 'review-markers', 'hint', 'dl:ok carries a placeholder or malformed @hash (e.g. @0000) -- it suppresses nothing; re-record it with `allow`');
    { OWNER RULING OWN-7 (2026-09-23). The @hash covers CODE only, so a reason
      can go false without the marker ever going stale (INBOX B2). The optional
      `REVIEWED <yyyy-mm-dd>` stamp in the reason records when a human last
      re-read it. OFF by default: every marker written before the stamp existed
      would report at once. Opt in per project; max_age_days is the threshold
      key "review-marker-reason-unreviewed" (0 = presence only). }
    B('review-marker-reason-unreviewed', 'review-markers', 'hint', 'dl:ok reason has no REVIEWED <yyyy-mm-dd> stamp, or it is older than max_age_days -- re-read the reason and re-stamp it', False,
      [MkParam('max_age_days', 'int', '180')]);

    { --- project-wide --- }
    B('unit-not-in-dpr',       'project-wide', 'warning', 'Unit in the compile closure (library / third-party roots excluded) but not listed in the .dpr / .dproj');
    { T-22 (owner ruling 2026-10-25): the THIRD-PARTY half of "used, but neither
      in the project nor in the library". The own-roots half is unit-not-in-dpr's
      third direction. Fix: `reconcile-project --apply --to library` (or --apply). }
    B('unit-not-in-library',   'project-wide', 'warning', 'Third-party unit the project compiles via its search path is neither a project member nor in the library');
    B('used-unit-not-resolvable', 'project-wide', 'warning', 'Used unit resolves to no known unit (project/library/alias)');
    { Needs a .dproj: without one the build's defines are unknown, so the rule
      runs only when --project names it or the --db's project is known, and a
      bare `lint <file>` reports nothing. ifdef_allow is the drag-lint-lint.json
      top-level key of the same name. OFF by default -- the measurement is at
      BUILTIN_RULES_OFF_BY_DEFAULT above. }
    B('ifdef-undefined-symbol', 'project-wide', 'warning', 'IFDEF/IFNDEF/defined() tests a symbol no build of the project defines -- dead branch, usually a typo', False,
      [MkParam('ifdef_allow', 'stringlist', '')]);
    { Needs a .dproj with Win32 AND Win64 enabled; compares the EFFECTIVE define
      sets per config (DprojEffectiveDefines), and fires only where the code
      tests the symbol. ON by default (owner 2026-10-25): 0 findings on ORM3 and
      DataCopy; the corpus splits (FastMM4 FULLDEBUGMODE, DUNITXDEBUG) sit in
      third-party trees the IFDEF clause or --lint-third-party keeps out.
      platform_divergent_allow is the drag-lint-lint.json top-level key. }
    B('platform-divergent-define', 'project-wide', 'warning', 'A conditional symbol tested by IFDEF/IFNDEF/defined() is defined for one platform (Win32/Win64) of a config and not the other -- the two builds compile different code', True,
      [MkParam('platform_divergent_allow', 'stringlist', '')]);
    { info, not warning -- INTERIM. Measured wrong ~13% of the time in the
      direction of breaking the build or the product (type-helper calls, DFM-
      registered classes, initialization-only units are all invisible to it).
      The emit site in DRagLint.Lint.ProjectRules carries the full reasoning and
      the two conditions for restoring it to warning. }
    B('unused-unit-in-uses',   'project-wide', 'warning', 'Unit in uses is never referenced'); { SEVERITY IS PER FINDING, and this is the higher of the two: warning when the named unit has no initialization section, info when it has one and removal could therefore fail at runtime after a clean build. The catalogue advertises the ceiling, since it describes a rule, not a finding. Measured: 1,899 of library-Win64's 5,671 units have an initialization section, so neither value is right for every finding }
    B('god-class',             'project-wide', 'info',    'Class has too many members/responsibilities');
    B('unused-public-symbol',  'project-wide', 'info',    'Public symbol is never referenced', False); { OFF since 2.13 }
    B('unused-private-member', 'project-wide', 'warning', 'Private member is never referenced');
    B('layering-violation',    'project-wide', 'warning', 'Unit dependency crosses an architectural layer');
    B('interface-reference-cycle','project-wide','warning','Interface reference cycle (ARC leak)');
    B('circular-uses',         'project-wide', 'warning', 'Circular unit dependency (a uses-graph cycle among project units)', False); { OFF since 2.13 }
    B('cycle-participant-unit', 'project-wide', 'info', 'This unit is one of the units of a circular unit dependency -- the per-unit view of circular-uses, pointing at `cycles --plan`', False); { NR-C1, 2026-09-28. OFF since 2.13; OptedIn-gated in TProjectLintRules.Run. circular-uses anchors ONE finding per cycle at its alphabetically-first unit, so a per-file lint of any other member said nothing -- this is the view an editor needs for the open file. A projection of the same Tarjan pass (CollectCircularUsesDetailed), so the two can never disagree }
    B('global-only-uses-edge', 'project-wide', 'info',    'A global variable is the ONLY link from one unit to another -- relocating it (or injecting it, when it is interface-typed) deletes the uses edge', False); { OFF since 2.8 (8 of 20 right); was ON by default since 2026-08-30 on the owner's ruling: the house standard is every rule ON unless it would flood, and this one does not -- measured 8 / 21 / 0 findings on ORM3 client / server / this repo. Still gated on OptedIn in TProjectLintRules.Run, because it is a full refs scan (0.92 s on a 144 MB index) and post-hoc filtering would hide that cost; the gate now defaults to KEEPING it. }
    B('with-takes-newer-member', 'bug-patterns', 'warning', 'Inside with a name means a member that TRect, TPoint or TSize has since Delphi XE2 (Width, Height, Size, Location), and an outer scope declares the same name: older code meant that one');
    B('with-hides-outer-symbol', 'bug-patterns', 'warning', 'A bare name inside a with body binds to the with-target while an outer scope declares the same name -- the compiler never warns'); { ON by default on the owner's explicit ruling 2026-08-30 ("Even 1 out of 100 might be really useful. I did spend a lot of time few months ago exactly because of such an error"), which WITHDREW the plan's 300-finding volume gate. The PRECISION gate stayed: the rule is silent whenever the with-target type, the member surface or the outer declaration cannot be proven, and TObject members are excluded on both sides }
    B('enum-read-inside-with', 'bug-patterns', 'warning', 'A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, the reader takes the enum value'); { ON by default (2026-09-23, INBOX-lint-rules-from-new-facts section 1).
      SINCE RESOLVER 1.8.0 the index models with scope and binds such a read to the member whenever it can type the with-target, so this rule reports only the RESIDUAL: a with-target list the resolver cannot decide (a library class, an ambiguous type name, a type that is in no index before the owner; since 2.9 such a read is left open) but this rule can, through its by-name surfaces over the project AND library indexes. It cannot flood: it needs BOTH a same-named member on a with-target AND the index's own binding of that exact identifier to an enum_value (or an open read with exactly one visible enum value of the name) -- the bare "enum read inside a with-bearing routine" population (178 sites on ORM3 CLIENT) is silent by construction, and so are scoped-enum and library enum values the index never bound. Every finding is a real name collision the compiler resolves silently. Emitted by TAstChecker.CheckWithHiding, sharing its with-target surfaces. }
    B('unit-missing-from-uses', 'structure', 'warning', 'An identifier no declaration in scope explains but that a unit the file does not use declares in its interface -- names the unit and the uses clause to add it to (interface when the name is used there, else implementation; cycle-checked)');
  B('enum-bare-read-scoped', 'bug-patterns', 'warning', 'A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value');
       { ON by default. X4 2026-10-25; RETARGETED 2026-10-26 (owner ruling, lane XT-SCOPED) after E14 made
         the resolver decline the bare scoped read, which left the old target (an index binding to the scoped
         value) with no input. Visible = the enum is declared in the same file or in a unit the file uses; a
         const aliasing the value (X = TEnum.X, the Vcl.Dialogs idiom) is not a finding. Warning = type match
         (owner ruling 2026-10-26): the bound symbol is of the enum type, or the site target is (LHS of :=,
         other operand of = <> in); an untypable target is skipped, no guessing. An unbound name another
         symbol carries is skipped (the resolver declined for its own reason, e.g. an untypable with).
         Library slice 2026-10-26 (12 VCL/FMX units): 941 findings untyped, 0 type-matched (571 of 613 bound
         sites untypable). Reads the extractor fact symbols.directives = 'scopedenums' on the enum type
         -- silent on an index parsed before that fact existed. Emitted by
         TAstChecker.CheckEnumBareReadScoped. }
    B('dependent-project-not-recompiled', 'project-wide', 'warning', 'A dl:shared unit was changed after another project that also compiles it last built -- that project still holds object code for the older text', True); { OFF by default until R3 audits the volume. TWO DELIBERATE DIVERGENCES FROM docs\INDEX-SCHEMA.md:174, both to be KEPT and neither to be "fixed" to match the doc: (1) staleness compares against the CURRENT DISK mtime, not the stored mtime_unix, because the stored one is only as fresh as the last index and would call a just-edited file current; (2) a NULL last_compiled_unix is SILENT, not stale -- NULL means never compiled through refresh-findings, which is every file in a fresh checkout, and reporting them all would flood a new clone with findings about work nobody has done yet }
    B('dfm-property-not-declared', 'project-wide', 'warning', 'A .dfm sets a property that the component''s class and its ancestors do not declare, or declare without publishing it -- the form fails to load or silently drops the setting', True); { OFF by default until R3 audits the volume on ORM3 CLIENT. THREE gates keep it off correct code and each one matters more than the positive case: a full ancestor walk (most .dfm properties are inherited), SILENCE when any ancestor is unresolvable (an unknown chain is where the property probably is -- treating it as absent reports the whole VCL), and SILENCE on an ambiguous class name. Collection item rows need no gate: the extractor emits the whole <item ... end> value as ONE dfm-prop row, so the inner names never arrive as property names }
    B('dfm-invalid-property-value', 'project-wide', 'warning', 'A .dfm gives an enumeration, Boolean or set property a value that the property''s type does not have -- the form fails to load', False);
    B('dfm-class-not-component', 'project-wide', 'warning', 'A .dfm object names a class that is no component or that does not exist -- the form fails to load', False);
    B('duplicate-global-decl', 'project-wide', 'warning', 'The same name is declared at interface unit level in two or more units -- const, var, type, record, class, interface, enum or routine -- so which one compiles depends on uses order; or a project global that ALSO exists in a library unit the declaring file uses (masking an RTL name -- almost always a naming error; no autofix, a refactoring tool knows which one you meant)', False); { OFF since 2.8 (12 of 20 right); NOT OptedIn-gated, unlike its sibling above: symbols-only, no refs join, measured 0.05 s on a 144 MB index, 11 findings on ORM3 and 0 on this repo. Owner's own named mistake class }
    B('uses-global-census', 'project-wide', 'info', 'How many of a used unit''s globals and consts this unit actually draws, against how many that unit declares -- acknowledge a travels-together pair with // dl:unit <unit> accepted', False); { OFF since 2.12 (owner 2026-12-28), profile style; ON from 2026-08-30 to 2.11. A census rather than a defect report; `// dl:census-ok <unit>` acknowledges a pair that legitimately travels together. Gated on OptedIn in TProjectLintRules.Run for its cost (1.26 s full refs scan). }
    B('enum-helper-separate-units', 'project-wide', 'warning', 'Enum helper (record/class helper) is declared in a different unit than its target enum -- consider co-locating'); { ON by default (explicit user decision, enum-helper-generator milestone 2026-07-07) -- diverges from the recent OFF-by-default convention for advisory rules; whole-DB helper edge (type_helpers, v15) via ISymbolStore.FindHelpersOfTypeSymbol (symbol-identity match, Task 9b), no heritage string-parsing }
    B('enum-ordinal-persisted', 'project-wide', 'warning', 'An enum whose ordinal crosses a stream / pipe / dataset / registry boundary (an ordinal cast TEnum(x) or Ord(v) in a routine that also calls a sink from rules\enum-persist-sinks.txt) has values with implicit ordinals -- inserting or reordering a value silently changes stored data; pin each value (= N)'); { ON by default (owner ruling 2026-10-25, lane X6): 3 findings on ORM3, 0 on DataCopy; fully pinned enums never fire }
    { --- lane B-ENUM (INBOX-lint-rules-from-new-facts-2026-09-23 rules 2 + 3) --- }
    B('enum-ordinal-cast', 'bug-patterns', 'warning', 'A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum''s ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it'); { ON by default (B-ENUM 2026-10-28): 11 findings, 11/11 true positives -- 10 on ORM3 CLIENT (TContrMode(0..4) in uPLANLIST), 1 on the engine tree (TSQueryError(0)); pinned TCommandID (Ord(ACmd) >= 200) and TDocCommentKind(-1) sentinels exempt by design }
    B('lookup-source-filtered', 'project-wide', 'warning', 'A lookup field (a field-repository row with a DESTTABLE) takes its values from a dataset that may not hold every row of the table -- it has parameters, a master link, Filtered = True, a WHERE or a filter set in code, or the code proof is in doubt. DL never picks such a holder itself; the owner names it (the field''s LookupDataSet or LOOKUP_DATASET) and accepts the warning with a dl:ok lookup-source-filtered review on the field declaration (repo lookup-source prints the marker). OFF by default; needs the project index and a field repository (fieldRepository setting)', False); { 1.62 lane LOOKUP-LINT, spec 4.1 }
    B('unused-global', 'project-wide', 'hint', 'A unit-level const, var or type, or an implementation-only free function / procedure (1.51), that no ref names. By default only the implementation section is judged (2.18): its names are unit-private, so the check is exact; the setting sections = all adds interface-section const/var/type that need no ref in ANY file. Name-keyed and conservative; ON by default; an interface symbol of a unit other projects list (dl:shared header or a manifest project whose index holds the unit) is reported only when none of them names it, and not at all when one of their indexes is missing or stale, or when a project with no index found in the repository lists the unit (1.68 NOISE-2)', True, ValueParamsOf(RULE_UNUSED_GLOBAL)); { 1.40 lane unusedg; SHARED-UNIT-SCOPE 1.41 }
    B('unused-enum-value', 'project-wide', 'hint', 'An enum value nothing in the project names, in an enum type with no implicit use (Low/High, Succ/Pred, casts, Ord, RTTI, a streamed property) -- one finding per value, the decision per type. A filler value named for its own ordinal (Dummy0 at 0) is exempt; one dl:ok on the TYPE line reviews every value'); { ON by default (ENUMRULES 2026-10-28, owner): B-ENUM measured 0 on ORM3 CLIENT and the engine tree (every candidate type has a real implicit use); filler padding and type-level dl:ok keep the owner's DB-ordinal enums silent }
    { --- owner request #5b (1.40 lane flow) --- }
    B('read-never-assigned', 'project-wide', 'warning', 'A field or global variable is read but nothing in the project assigns or creates it -- every read sees 0 / nil / empty. Writes through a hard cast T(X).F, an out / var argument, SetLength / Inc, a property write accessor, with, @, an initialiser, absolute or an initialization section count; published, default-section (DFM-streamed) and record fields and typed constants are never reported'); { ON by default (1.40 lane flow, 2026-11-01): 0 findings on the engine src\cli, DataCopy, Loader2025, YADF, MigrationAssistant and TableTools indexes -- the raw candidates are all DFM-streamed, initialised or written through TInterlocked / an indexer }
    { --- 2.7 lane NEWRULE27-A: project rules over reads, writes and declarations of the whole index --- }
    B('field-written-never-read', 'project-wide', 'hint', 'A private field (or any field of an implementation-section class) is assigned but nothing reads it -- the value is stored for nobody; equal fields of 5 or more classes are one finding with a count', True);
    B('reset-misses-field', 'project-wide', 'warning', 'A parameterless Clear / Reset / Initialize sets most fields of its class to fixed values but leaves one out that other code changes -- the old value survives the reset', False);
    B('override-changes-default-param', 'project-wide', 'warning', 'An override, or the implementation of an interface method, declares another default value for a parameter -- the value a call passes then depends on the type of the variable', False);
    { --- lane FR-LINT (1.53, spec 2026-11-22-field-repository-v2-design.md section 6) --- ON by default
      (owner Q23 D). Schema facts come from the FIELD REPOSITORY (FR-3), never the index; without a
      repository, or with one that holds no schema facts, both are silent. Emitted by
      DRagLint.Lint.SchemaRules.RunSchemaRules; DL_EXCEPTIONS rows suppress findings. }
    B('schema-maxlen-drift', 'project-wide', 'warning', 'A <TABLE>_<FIELD>_MAXLEN constant differs from the column''s char length in the field repository, or a string literal longer than the char length is assigned to a resolved column target (link-orm field / property, DFM persistent field, FieldByName on a dataset whose table the .dfm names)');
    B('schema-length-bound', 'project-wide', 'warning', 'Copy(x, i, N) assigned to a resolved column target, or .Size / .MaxLength := N on a resolved field, where N exceeds the column''s char length in the field repository; or a DFM TStringField / TWideStringField whose Size (default 20) differs from it');

    { --- purity v2 (spec 2026-09-15 section 14) --- BOTH OFF BY DEFAULT until
      the corpus counts are audited. They read the `purity` resolve stage's
      STORED verdict (symbol_facts.effect_free / effect_summary), so they say
      nothing at all on an index built before that stage existed -- silence
      there is "not computed", never "nothing to report". Opt in via --enable
      or "enabled":["<id>"]; the CLI's OptIn array is what actually makes the
      scan run (see DoLintAll/DoLintProject), so a catalogue flag alone would
      leave them unreachable rather than merely off.
      discarded-effect-free-result is ON since 1.20.1 (owner ruling DEC-7,
      2026-09-28): 3/3 real on ORM3 (TAttrPlan.Describe). Known caveat: it does
      not consider virtual overrides, so a call dispatched to an override with
      effects can still be reported. Guard:
      tests\lint-project\purity-rules\run_purity_rules.ps1 run 1. }
    B('discarded-effect-free-result', 'project-wide', 'info', 'A proven effect-free value-returning routine is called in statement position and its result discarded -- the call does nothing', True);
    B('query-name-with-effect',       'project-wide', 'info', 'A Get*/Is*/Has*/Find*/Can*/Should* function has a PROVEN escaping effect (writes a field, global state or frees storage) -- a question that also changes something', False);
    { assert-with-side-effect (INBOX 2026-09-23 rule 4) ships OFF for the same
      reason as the two above: it reads the STORED purity verdict and the resolved
      call edges, so on an index without the purity stage it is silent rather
      than clean, and its corpus count has not been audited yet. 'warning', not
      'info': a Debug-only effect is a real behavioural difference between the
      two builds, not a style point. }
    B('assert-with-side-effect',      'project-wide', 'warning', 'A routine with a PROVEN effect (writes a field, a global, a parameter or frees storage) is called inside Assert -- release builds compile Assert out, so the effect happens in Debug only', False);
    { --- lane B-EFFECT (1.37.0): three more readers of the stored purity / ui_affinity facts,
      OptedIn-gated like assert-with-side-effect (10-sample gates in the lane REPORT). 1.43 (owner Q3: ON unless many false
      positives or costly): side-effect-in-short-circuit stays OFF (0 actionable of ~85); the other three ship ON. }
    B('side-effect-in-short-circuit',  'project-wide', 'info', 'A routine with a PROVEN effect is called in the right operand of a Boolean and/or -- short-circuit evaluation skips it whenever the left operand decides the result', False);
    B('property-getter-with-effect',   'project-wide', 'info', 'A property''s read accessor is a method with a PROVEN self-field or global write (lazy initialisers and memos exempt) -- reading a property should not change state', False);
    B('ui-access-in-thread-transitive', 'project-wide', 'warning', 'A TThread.Execute reaches, through resolved calls not marshalled by Synchronize/Queue, a routine that touches the UI -- the call path is printed', True);
    B('effect-free-in-loop-invariant', 'project-wide', 'info', 'A PROVEN effect-free call inside a loop whose arguments, and the state it reads, cannot change in that loop -- it can move before the loop', True);

    { --- documentation (ADF milestone) --- }
    B('missing-doc', 'documentation', 'warning', 'Public declaration has no DocInsight doc-comment', False); // OFF by default -- fires 1302x on drag-lint's own first-run wave; opt in via "enabled"
    B('doc-drift',   'documentation', 'warning', 'DocInsight comment has drifted from the code it documents (--fix repairs the mechanically-safe subset)');
    { 1.61 DOCDRIFT: split out of doc-drift (owner Q161-5 A). doc-drift keeps the
      human-written text that disagrees with the code; this id is engine-written
      text (managed facts block, marked <summary>) behind the index. ON, info. }
    B('doc-engine-refresh', 'documentation', 'info', 'Engine-written doc text (managed facts block or marked <summary>) is behind the index -- run lint --fix or document --apply to refresh it');
    { The gate doc-drift STRUCTURALLY cannot be. doc-drift walks symbols; an
      orphan block belongs to no symbol, so a stacked block is invisible to it
      and to every convergence check built on it -- measured 2026-08-14, pass B
      green on three YADF projects over source that already carried one. This is
      a FILE-level scan (DRagLint.Diagnostics.DeadCodeChecks) for exactly that
      reason. See docs\INBOX-autodoc-not-idempotent-on-yadf.md. }
    B('doc-orphan-block', 'documentation', 'warning', 'Managed facts block is attached to no declaration -- a previous --apply stacked it above an existing block');
    { USER RULING 2026-08-09. Split out of doc-drift so the severity can be
      ERROR: the rest of doc-drift reports documentation that is INCOMPLETE,
      while a <param> naming a parameter the signature does not have is
      documentation that is FALSE -- follow it and the call does not compile.
      One rule id cannot carry two severities without the catalogue lying, which
      is why this is its own entry rather than a special case inside doc-drift. }
    B('doc-param-not-in-signature', 'documentation', 'error', 'A <param> tag names a parameter the routine does not declare');
    { ON by default. Severity RAISED from hint to WARNING by user ruling
      2026-08-09 ("If method has params and they are not documented it should be
      reported as warning"), superseding the hint chosen on 2026-08-07. The
      volume note from that first ruling still applies and is now warning-loud:
      inline param comments are rare, so this is roughly one finding per
      undocumented parameter across a codebase (30 on the YADF corpus). That
      volume was measured and put to the user before the raise. Report-only --
      there is nothing a fix could write, since the whole point is that the
      meaning is not in the code (ruling D-3). }
    B('doc-param-no-description', 'documentation', 'warning', 'A <param> tag is present but has no description -- the parameter''s meaning is still undocumented'); { ON by default; NOT fixable (lane A5B, 2026-10-27): the finding asks for prose only a human can write -- a stub description would still read as empty to the rule. doc-drift's --fix refreshes the facts block of the same decl }
    B('doc-example-does-not-compile', 'documentation', 'warning', 'An example in a doc comment that is marked checked="true" does not compile against the project', False); { 2.9 DOCEX29 }

    { --- metrics (CK class metrics; v0.78) --- }
    B('too-many-children', 'metrics', 'info', 'Class has too many direct subclasses (NOC)', False, [MkParam('threshold','int','10')]);
    B('deep-inheritance', 'metrics', 'info', 'Class inheritance is too deep (DIT)', True, [MkParam('threshold','int','6')]);
    B('high-response', 'metrics', 'info', 'Class response set is too large (RFC)', False, [MkParam('threshold','int',IntToStr(DEFAULT_HIGH_RESPONSE))]);
    B('high-coupling', 'metrics', 'info', 'Class is coupled to too many other classes (CBO)', True, [MkParam('threshold','int','20')]);
    B('low-cohesion', 'metrics', 'info', 'Class methods lack cohesion (LCOM4)', False, [MkParam('threshold','int','26')]);
    { v0.81 coupling metrics -- OFF by default. fan-out aliases high-coupling/CBO
      (so it does not double-fire); fan-in is a whole-project reverse aggregation.
      Both need field-tuned thresholds; opt in via "enabled". }
    B('fan-out', 'metrics', 'info', 'Class depends on too many other classes (efferent coupling Ce; aliases CBO)', False, [MkParam('threshold','int','20')]);
    B('fan-in', 'metrics', 'info', 'Class is referenced by too many other classes (afferent coupling Ca)', False, [MkParam('threshold','int','20')]);
    B('instability', 'metrics', 'info', 'Class instability (I=Ce/(Ca+Ce)) is high -- unstable: depends on many, few depend on it', False, [MkParam('threshold','int','80'), MkParam('instability-floor','int','5')]);

    { --- clippy-parity wave (2026-10-27): ids registered up front by lane L0; the
      checker for each lives in its own src\diagnostics unit (stub until its lane
      lands). Titles say WHAT and WHY in one sentence. --- }
    B('loop-condition-invariant', 'bug-patterns', 'warning', 'Loop condition never changes inside the body -- the loop cannot end or never runs again');
    B('for-bound-modified-in-body', 'bug-patterns', 'warning', 'For-loop bound or counter variable is modified in the body -- Delphi evaluates the bound once, so the change has no effect');
    B('infinite-loop-no-exit', 'bug-patterns', 'warning', 'Loop with a constant-true condition has no Exit/Break/raise -- it can never terminate');
    B('redundant-continue-exit', 'dead-code', 'hint', 'Continue or Exit as the last statement of a loop or routine does nothing -- remove it', False);
    B('else-after-exit', 'refactoring', 'hint', 'else after a branch that ends in Exit/raise/Continue/Break -- drop the else to cut nesting (on an else-if chain arm only when every earlier arm leaves too)', False);
    B('unconditional-recursion', 'bug-patterns', 'warning', 'Routine calls itself on every path -- it recurses until the stack overflows');
    B('bad-bit-mask', 'bug-patterns', 'warning', 'Bit-mask test that is always true or always false (e.g. X and 0 or X or -1 compared) -- the mask is wrong');
    B('invalid-regex-literal', 'bug-patterns', 'warning', 'Regular-expression literal does not compile -- the call will raise at run time');
    B('regex-class-suspicious-range', 'bug-patterns', 'warning', 'Regular-expression character-class range spans characters of different kinds ([A-z], [a-Z], [+-.]) -- it silently matches punctuation too', False);
    B('epsilon-too-small', 'bug-patterns', 'warning', 'Float comparison Abs(A - B) < epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values', False);
    B('double-dictionary-lookup', 'refactoring', 'info', 'ContainsKey followed by an indexed read looks the key up twice -- use TryGetValue');
    B('case-same-branches', 'dead-code', 'info', 'Case branches have identical bodies -- merge the labels or the branches are a copy-paste error');
    B('misleading-indentation', 'bug-patterns', 'warning', 'Statement is indented as if it were controlled by the preceding if/while/for but is not -- likely a missing begin/end');
    B('missing-const-param', 'refactoring', 'hint', 'Parameter is never modified, assigned or passed as var -- declare it const to avoid a copy or refcount (not on a method that may implement an interface method)', True);
    B('local-shadows-field', 'structure', 'info', 'Local variable or parameter has the same name as a field of the class -- it hides the field and invites mistakes', False);
    B('method-could-be-static', 'refactoring', 'hint', 'Method never uses Self or any instance member (nested routines included) -- make it a class function or a free routine (not on an RTTI-attributed method such as a DUnitX [Test])', False);
    B('large-stack-local', 'complexity', 'info', 'Local variable is very large -- it can overflow the thread stack; allocate it on the heap', True, [MkParam('threshold','int','65536')]);
    B('too-many-bool-fields', 'refactoring', 'info', 'Class has many Boolean fields -- they are probably a state machine or a set of flags in disguise', False, [MkParam('threshold','int','5')]);
    B('inline-on-large-routine', 'complexity', 'hint', 'inline on a long or try-containing routine -- the compiler will not inline it or code bloat outweighs the gain', True, [MkParam('threshold','int','20')]);
    B('wait-while-holding-lock', 'bug-patterns', 'warning', 'Blocking call (Synchronize, WaitFor, Sleep, SendMessage, dialog) while a lock is held -- risk of deadlock');
    B('disallowed-method', 'policy', 'warning', 'Call to a method the project configuration disallows -- see the configured reason');
    B('disallowed-type', 'policy', 'warning', 'Use of a type the project configuration disallows -- see the configured reason');
    B('disallowed-name', 'policy', 'warning', 'Use of an identifier the project configuration disallows -- see the configured reason');
    B('index-loop-to-for-in', 'modernize', 'hint', 'Index loop only reads Items[I] -- a for..in loop is shorter and cannot go out of range', False); { OFF since 2.12, profile style }
    B('duplicate-unit-on-search-path', 'structure', 'warning', 'Two files with the same unit name are on the search path -- the compiler may pick the wrong one', False); { OFF since 2.13 }
    { gap-rules wave (G0): the 22 built-in ids of lanes G4-G8 }
    B('field-created-not-freed', 'resource-lifetime', 'warning', 'Field created in a constructor is never freed by any method of the class -- the object leaks when the owner is destroyed');
    B('free-of-owned-item', 'resource-lifetime', 'warning', 'Item freed by hand although its OwnsObjects container frees it too -- double free');
    B('mismatched-alloc-free', 'resource-lifetime', 'warning', 'Memory released by a call from a different family than the one that allocated it (GetMem/Dispose, New/FreeMem, ...) -- heap corruption');
    B('freeonterminate-then-wait', 'resource-lifetime', 'warning', 'WaitFor or Free on a thread that has FreeOnTerminate set -- the thread may already be gone');
    B('begin-end-pair-not-in-finally', 'bug-patterns', 'warning', 'BeginUpdate/EndUpdate style pair whose closing call is missing or not in a finally -- an exception leaves the resource held', False);
    B('nil-check-after-dereference', 'bug-patterns', 'warning', 'Reference is dereferenced and only afterwards tested against nil -- either the use is too early or the check is redundant', False);
    B('address-of-local-returned', 'bug-patterns', 'warning', 'Address of a local variable or by-value parameter is returned -- it dangles once the routine exits');
    B('constant-index-out-of-range', 'bug-patterns', 'warning', 'Index outside the declared array bounds or behind the last element (A[Length(A)]), or S[0] on a 1-based string -- range error or memory overrun');
    B('copy-paste-assignment', 'bug-patterns', 'hint', 'Run of similar assignments where one right-hand side repeats another -- likely a copy-paste typo; silent when the source''s type (a record or class of the unit without ancestor) has no member of the left-hand name', False);
    B('index-possibly-out-of-range', 'bug-patterns', 'warning', 'Array index not proven within the array''s range on both sides (proof-failure sweep, OFF from 2.4: enable for an audit) -- ERangeError is only the last resort', False,
      [MkParam('exception_class', 'string', 'EArgumentOutOfRangeException')]);
    B('fixed-array-counter-unchecked', 'bug-patterns', 'warning', 'Step counter or copy of a count indexes a fixed-size array with no capacity check on any path -- the append overruns once the input outgrows the array', False);
    B('exception-escapes-thread', 'bug-patterns', 'warning', 'Thread body has no top-level try..except -- an unhandled exception silently ends the thread', False);
    B('raise-in-destructor', 'bug-patterns', 'warning', 'raise inside a destructor -- an exception during cleanup aborts the rest of the teardown and leaks');
    B('network-client-without-timeout', 'security', 'warning', 'Network client created without any timeout set -- a stalled peer blocks the caller indefinitely');
    B('closure-captures-loop-local', 'bug-patterns', 'warning', 'Anonymous method captures a local assigned inside the loop and runs later -- every closure sees the last value');
    B('hides-ancestor-virtual', 'bug-patterns', 'warning', 'Method has the same name as an ancestor virtual method but is neither override nor reintroduce -- the ancestor method is hidden; ancestors outside the project index are read from the platform library (1.68)');
    B('needless-exit', 'dead-code', 'hint', 'Exit as the last statement of a routine does nothing -- remove it');
    B('free-of-parameter', 'resource-lifetime', 'warning', 'Free of a by-value or const parameter -- the caller''s reference now dangles', False);
    B('property-accessor-name', 'naming', 'info', 'Property accessor is not named F<Prop> / Get<Prop> / Set<Prop> -- the convention makes accessors findable', False);
    B('unused-loop-variable', 'dead-code', 'hint', 'for-loop counter is never used in the body -- the loop only repeats; check the intent', False);
    B('ancestor-not-in-project', 'project-wide', 'error', 'A form / frame / data module inherits from a class declared in no unit of the project and not in the platform library -- the project compiles only where that unit happens to be on the search path; add the unit to the .dproj / .dpr');
    B('dfm-event-handler-missing', 'project-wide', 'warning', 'A .dfm names an event handler that the form class and its ancestors do not declare -- the form fails to load');
    B('dfm-password-edit-unmasked', 'security', 'info', 'Edit control named like a password field has no PasswordChar -- the secret is shown on screen');
    B('uses-movable-to-implementation', 'project-wide', 'hint', 'Interface uses entry is needed only by the implementation section -- move it to cut coupling and compile time');
    B('opaque-to-analysis', 'project-wide', 'info', 'A routine whose calls that do not provably leave the project are predominantly unresolvable -- impact analysis, call trees and dead-code detection are blind inside it. A fact about the limits of the index, not a defect; needs the library index', False);
    B('virtual-never-overridden', 'project-wide', 'hint', 'Virtual method with no override anywhere in the project -- the virtual dispatch buys nothing', False);
    { 1.42 lane ruleset: the old ROADMAP candidates. All OFF. }
    B('stream-buffer-after-free', 'resource-lifetime', 'warning', 'Pointer into a memory stream buffer (S.Memory, @S.Bytes[n], Pointer(S.Bytes)) is used after the stream was freed -- it dangles. A TBytes copy of S.Bytes is reference-counted and stays silent', False);
    B('interfaced-object-nil-leak', 'resource-lifetime', 'warning', 'Object reference of a TInterfacedObject descendant is set to nil while it holds a fresh instance -- an object reference holds no count, so nil releases nothing and the instance leaks', False);
    B('identifier-case-mismatch', 'naming', 'info', 'A name is spelled in a different case from its declaration -- locals and parameters; with an index and the rule named (--rule, --enable) also every other name', False);
    B('datamodule-form-global', 'project-wide', 'hint', 'A unit declaring a TDataModule descendant reaches another unit''s global form variable -- the data layer now needs that form to exist', True);
    B('parameter-type-too-wide', 'project-wide', 'warning', 'A class-typed parameter whose routine uses only members an ancestor of the declared type already declares, proved by the narrow-param plan (not virtual, overloaded, published or an interface method; every use is a member read or call or a nil test): it could be declared as that ancestor, so callers are not tied to the wider type. Reports exactly the fixes of narrow-param --all --plan; the refusals are not findings. Skips library code, overrides, interface methods, published / form-bound handlers and routines taken as a method pointer. ON since 1.52, with an autofix through the compile gate; one dl:ok on the routine line reviews it', False);
    B('global-set-in-initialization-never-freed', 'project-wide', 'hint', 'A unit''s initialization sets its own global to a new object and no source that names the variable frees it -- it lives to process exit and shows in every leak report');
    B('heavy-initialization', 'project-wide', 'hint', 'An initialization section reaches the file system, the registry, the network, a database or a dialog -- it can fail or block before the application has an exception handler or a window');
    B('finalization-after-dependency', 'project-wide', 'warning', 'A finalization section reaches a global that a unit finalized earlier in the computed order tears down in its own finalization -- the read sees a freed object');
    B('init-order-hazard', 'project-wide', 'warning', 'An initialization section reaches a global that a unit initializing later in the computed order sets in its own initialization -- works by accident in one uses order, reads an unset variable in another');
    B('cycle-edge-in-include', 'project-wide', 'hint', 'A uses entry or a declaration that a uses cycle runs through is written in an include file -- drag-lint never edits an include, so `cycles --fix` cannot untangle it; write it in the .pas');
    B('upcast-then-downcast', 'project-wide', 'warning', 'TLeaf(TBase(x)) or (x as TBase) as TLeaf where x already is a TBase: the inner cast adds nothing and the outer one is unchecked narrowing; needs a 1.44 index (ref_types)');
    B('with-on-temporary', 'project-wide', 'warning', 'with TFoo.Create do where the body never frees the object and no owner takes it: the only name it had is gone, so it leaks; needs a 1.44 index (ref_types)');
    B('interface-holder-of-non-refcounted', 'project-wide', 'warning', 'An interface variable is assigned a TComponent-like object: _AddRef does nothing, so the holder keeps nothing alive and dangles once the owner frees the object; needs a 1.44 index (ref_types)', False);
    B('argument-narrows', 'project-wide', 'warning', 'A call passes a variable, field or function result of a wider integer type than the by-value parameter (Int64 to Integer): the compiler truncates silently; needs a 1.44 index (ref_types)', False);
    B('is-always-true', 'project-wide', 'warning', 'x is T where the static type of x already descends from T: the test only asks whether x is nil; needs a 1.44 index (ref_types)', False); { ON from 1.44 to 2.8 }
    B('is-never-true', 'project-wide', 'warning', 'x is T that no object can answer yes to: two classes where neither descends from the other, or a sealed class against an interface it does not implement; the branch is dead. Proof only: both ancestries followed to the end; needs a 1.44 index (ref_types), and a 1.46 parse for sealed', False);
    B('ui-access-in-thread-typed', 'project-wide', 'warning', 'Thread code (Execute of any TThread descendant, a lambda or routine passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) reads, writes or calls a member of a receiver whose static type descends from TControl, TCustomForm, TFmxObject, or is TApplication/TScreen, directly or over resolved calls, outside Synchronize/Queue; needs a 1.44 index (ref_types) and the library index; a thread class nothing constructs is labelled (class never constructed) and reported as a hint'); { ON since 1.47 (owner ruling a9, lane U1). }
    B('quit-from-thread', 'project-wide', 'warning', 'Thread code (Execute of a TThread descendant, a lambda passed to TThread.CreateAnonymousThread, TTask.Run/Create/Future, TParallel.For) calls PostQuitMessage, Application.Terminate, Halt or ExitProcess outside Synchronize/Queue: the call ends the process or posts WM_QUIT from the wrong thread; a quit reached over a called routine is not followed; a thread class nothing constructs is labelled (class never constructed) and reported as a hint; needs a 1.44 index (ref_types) and the library index', False); { OFF: 1.47 wave 148 lane PQ. }
    B('rtti-unavailable', 'project-wide', 'warning', 'A declaration loses classic or extended RTTI: an enum whose explicit ordinals are not contiguous from 0 (no type info, E2134) and a published property of such a type; a published property of a record type (TWriter skips it; info when DefineProperties streams it); $RTTI EXPLICIT without vcPublic / vcPublished, $M- / $TYPEINFO OFF over a published class, $WEAKLINKRTTI ON in a unit declaring components; a published section on a class without TPersistent ancestry or $M+. The message starts with the sub-kind', False); { OFF: 152b lane RTTI (INBOX rtti-availability-rule, owner request 2026-11-09 for ORM3 COMMON\OBJECTS). }
    { v162 Q2RULES (G-58, G-59): the metrics sections "repeated parameter groups" and "single heirs" as project rules; OFF by default (Q162-7) }
    B('data-clump', 'project-wide', 'hint', 'The same group of three or more parameters (name and type) travels together through three or more differently named routines -- the `metrics` repeated-parameter-group section as a rule; one finding per group at its first routine; group them in a record or class. OFF by default since 1.68 (contract-mandated signatures and thin forwarders are not carriers)', False);
    B('speculative-generality', 'project-wide', 'hint', 'An interface with exactly one implementor, or a class with exactly one direct descendant, counted inside this index -- the `metrics` single-heir section as a rule; one finding per base type; a heir outside the index is not seen. OFF by default', False);
    { taint wave T2: store-backed interprocedural taint (DRagLint.Lint.TaintRules; catalogues rules\taint-*.json) }
    B('taint-sql-injection', 'security', 'error', 'Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)', False);
    B('taint-command-injection', 'security', 'error', 'Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)', False);
    B('taint-path-traversal', 'security', 'warning', 'Tainted data reaches a file-system path sink -- a catalogued source flows across routines into a file / directory API (CWE-22)', False);
    { v156 TAINT-1 }
    B('taint-deserialization', 'security', 'error', 'Tainted data reaches a deserializer sink -- a catalogued source (request body) flows across routines into a component / object reader (CWE-502); a value cleaned by a deser sanitizer stops the path');
    B('taint-html-output', 'security', 'error', 'Tainted data reaches an HTML response write -- a catalogued source (request field) flows across routines into a response content member (CWE-79); an encoded value (html sanitizer) stops the path');
    B('taint-log', 'security', 'warning', 'Tainted data reaches a log sink -- a catalogued source flows across routines into a log call (CWE-117 log forging); an encoded value stops the path', False); { OFF: v156 TAINT-1 (G-14). }
    { v167 RC-G5 (PLAN-RULES-167 P2.5): OFF by default (K2) }
    B('taint-format-string', 'security', 'warning', 'Tainted data reaches the FORMAT argument of Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt -- a catalogued source flows across routines into a format slot (CWE-134 uncontrolled format string); tainted ARGUMENTS of a literal format are fine; command-line sources are trusted. OFF by default', False);
    B('taint-open-redirect', 'security', 'warning', 'Tainted data reaches a redirect target -- a catalogued source (request field) flows across routines into TWebResponse.SendRedirect / .Location or TIdHTTPResponseInfo.Redirect / .Location (CWE-601 open redirect); every tainted target reports (a relative path cannot be told from an absolute URL). OFF by default', False);
    B('taint-regex-injection', 'security', 'warning', 'Tainted data reaches a regular-expression PATTERN -- a catalogued source flows across routines into TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument or TPerlRegEx.RegEx (CWE-1333); the input argument is not a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars stop the path. OFF by default', False);
    B('credential-exposure', 'security', 'warning', 'A credential value reaches a log call, the text of an exception or a file -- a text parameter, field, property, local, edit control or stored key named like a password, API key or access token flows there, across routines (CWE-532 log, CWE-209 error message, CWE-312 file). Reported where the credential is passed on; a value that went through a routine named encrypt / hash / mask is not reported');
    B('taint-ssrf', 'security', 'warning', 'Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default', False);
    B('taint-mail-header', 'security', 'warning', 'Text from another machine reaches a mail header -- a request field or a response body flows across routines into TIdMessage.Subject / .Organization / .References / .InReplyTo / .MsgId / .ContentType / .ExtraHeaders / .AddHeader, TIdEMailAddressItem.Address or the subject of TIdSMTP.QuickSend (CWE-93); a line break in it adds headers or recipients. A routine that tests for or removes line breaks stops the path. OFF by default', False);
    B('taint-weak-crypto', 'security', 'warning', 'Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP_get_cipherbyname / EVP_get_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default', False);
    B('taint-resource-injection', 'security', 'warning', 'Text names the database a program opens -- a catalogued source (request field, edit box, command line, file, database column) flows across routines into ConnectionString of a FireDAC or ADO connection or Params.Database of a FireDAC connection or definition (CWE-99 resource injection); a fixed name never fires. The FireDAC raw macro writes (AsRaw, Value) stay with taint-sql-injection. OFF by default', False);
    { lane INC3: the preprocessor's IF symbol table (DRagLint.Diagnostics.PpChecks) }
    B('pp-unresolved-if', 'bug-patterns', 'hint', '$IF names a constant the index cannot resolve -- the directive was taken as False, so the wrong branch (and include) may be indexed');
    { v151 (lane FRAME): rows registered by RegisterProviderRules -- the v151 rule lanes, via DRagLint.V151.Dispatch }
    L.AddRange(GProviderRows);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

class function TRuleCatalog.ScmCategory(const AId: string): string;
begin
  if MatchStr(AId, ['empty-except','empty-on-handler','empty-finally','bare-except',
    'raise-bare-exception','reraise-loses-stack','nil-comparison','not-in-precedence',
    'not-comparison-precedence','self-assignment','comparison-same-operands',
    'classname-string-compare','empty-conditional','empty-loop-body','constant-condition',
    'ifthen-both-branches','uppercase-compare','uppercase-compare-always-false',
    'off-by-one-count','division-by-zero-literal',
    'empty-procedure-body','empty-case-branch','large-magic-number','case-magic-numbers',
    'sleep-in-vcl','parser-error']) then
    Result:= 'bug-patterns'
  else if MatchStr(AId, ['redundant-assigned-free']) then
    Result:= 'resource-lifetime'
  else if MatchStr(AId, ['hardcoded-credential','hardcoded-connection-string','sql-injection-concat',
    'hardcoded-absolute-path','hardcoded-ip-address']) then
    Result:= 'security'
  else if MatchStr(AId, ['inline-assembly','sizeof-pointer-assumption','pchar-arithmetic',
    'unsafe-string-api','locale-sensitive-conversion','gettickcount-wraparound','deprecated-rtl-function']) then
    Result:= 'platform'
  else if MatchStr(AId, ['public-field','goto-statement','with-statement','nested-with','with-multiple-items']) then
    Result:= 'structure'
  else if MatchStr(AId, ['redundant-as-tobject','redundant-not-not','boolean-result-returned-directly',
    'boolean-comparison-true']) then
    Result:= 'dead-code'
  else
    Result:= 'other';  { writeln-in-source, outputdebugstring, compiler-magic-comments, assert-call, inherited-bare, concat-in-loop }
end;

class function TRuleCatalog.BuildCatalog(const ARulesDir, ACategory: string; AWithLabels: Boolean): TArray<TRuleInfo>;
var
  Dir   : string;
  ById  : TDictionary<string, TRuleInfo>;
  Order : TList<string>;
  R     : TRuleInfo;
  F     : string;
  Files : TArray<string>;
  Raw   : string;
  Root  : TJSONValue;
  Obj   : TJSONObject;
  Sc    : TRuleInfo;
  Res   : TList<TRuleInfo>;
  Id    : string;
  Labels: TComplianceTable;
begin
  Dir:= if ARulesDir <> '' then ARulesDir else TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'rules');
  TCompilerNeeds.Load(Dir);
  Labels:= nil;
  if AWithLabels then Labels:= TComplianceTable.Shared(ARulesDir, ComplianceError);

  ById:= TDictionary<string, TRuleInfo>.Create;
  Order:= TList<string>.Create;
  try
    { built-ins first (they win dedup) }
    for R in BuiltinRegistry do
      if not ById.ContainsKey(R.Id) then begin ById.Add(R.Id, R);
      Order.Add(R.Id); end;

    { external .scm sidecars }
    if TDirectory.Exists(Dir) then
    begin
      Files:= TDirectory.GetFiles(Dir, '*.json', TSearchOption.soAllDirectories);
      for F in Files do
      begin
        if SameText(TPath.GetFileName(F), 'compliance.json') then Continue; { label data, not a rule sidecar }
        if F.EndsWith('.dlrule.json', {IgnoreCase=}True) then Continue; { a rule on the index: below }
        Raw:= '';  // dl:ok overwrite-before-read@e9fe -- REVIEWED 2026-11-21 SLZ-S05: design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
        try Raw:= TSourceFile.ReadAllText(F, TEncoding.UTF8); except Continue; end;  // dl:ok try-except-swallowed@6341, bare-except@6341 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently; LOCK27: best-effort listing; the reader names the file
        Root:= TJSONObject.ParseJSONValue(Raw);
        if (Root is not TJSONObject) then begin Root.Free;
        Continue; end;
        try
          Obj:= Root as TJSONObject;
          if Obj.GetValue('id') = nil then Continue;
          Id:= Obj.GetValue('id').Value;
          if (Id = '') or ById.ContainsKey(Id) then Continue; { builtin/dup wins }
          Sc.Id:= Id;
          Sc.Source:= 'scm';
          if (Obj.GetValue('category') <> nil) and (Obj.GetValue('category').Value <> '') then  // dl:ok ifthen-to-if-expression@7310 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
            Sc.Category:= Obj.GetValue('category').Value  { optional sidecar key; lets a rule file name its own category (e.g. modernize, policy) }
          else Sc.Category:= ScmCategory(Id);
          Sc.DefaultSeverity:= if Obj.GetValue('severity') <> nil then Obj.GetValue('severity').Value else 'warning';
          Sc.Title:= if Obj.GetValue('message') <> nil then Obj.GetValue('message').Value else Id;
          Sc.DefaultEnabled:= if (Obj.GetValue('enabled') <> nil) then not SameText(Obj.GetValue('enabled').Value, 'false') else True;
          { An .scm sidecar that forgets "enabled": false is still OFF if the
            engine's shared list says so. nil-comparison is exactly that case:
            its JSON says nothing, so `rules --json` advertised
            default_enabled=true for a rule every lint verb hides -- and the
            plugin's Options page, which ticks its checkboxes from this field,
            showed it ON. The catalogue is what a user reads to find out what
            runs; it does not get to disagree with what runs. }
          if MatchStr(Id, BUILTIN_RULES_OFF_BY_DEFAULT) then Sc.DefaultEnabled:= False;
          { autofix wave A0: a "fix" key makes the rule fixable -- registered so
            IsFixableRule (DRagLint.Lint.Autofix) answers for it }
          Sc.HasSidecarFix:= Obj.GetValue('fix') <> nil;
          if Sc.HasSidecarFix then RegisterSidecarFixRule(Id, SidecarFixIsRisky(Obj.GetValue('fix')));
          { two-way modernize (1.38): the target-compiler gate's two inputs }
          Sc.NeedsCompiler:= if Obj.GetValue('needs_compiler') <> nil then StrToIntDef(Obj.GetValue('needs_compiler').Value, 0) else 0;
          Sc.CompatSince  := if Obj.GetValue('compat_since') <> nil then StrToIntDef(Obj.GetValue('compat_since').Value, 0) else 0;
          Sc.Params:= ValueParamsOf(Id);
          if Id = RULE_MISSING_BEGIN_END then
            Sc.Params:= Sc.Params + [MkParam('threshold', 'int', IntToStr(MAX_CONTROL_WORDS))];
          ById.Add(Id, Sc);
          Order.Add(Id);
        finally
          Root.Free;
        end;
      end;
    end;

    { rules on the index; a rule of drag-lint with the same id wins }
    var IndexOff: TArray<string>;
    for R in IndexRows(IndexOff) do
      if not ById.ContainsKey(R.Id) then
      begin
        ById.Add(R.Id, R);
        Order.Add(R.Id);
      end;

    { emit in (category, id) order; optional single-category filter }
    Res:= TList<TRuleInfo>.Create;
    try
      for Id in Order do
      begin
        R:= ById[Id];
        { 2.8 D5FIX28: one place for what a rule needs; a sidecar's own needs_compiler stays valid }
        R.NeedsCompiler:= Max(R.NeedsCompiler, TCompilerNeeds.SilentBelow(R.Id));
        R.DefaultReason:= DefaultReasonFor(R.Id);
        R.SupersededBy:= SupersedingRuleOf(R.Id);
        if Labels <> nil then Labels.TryGet(R.Id, R.Compliance);
        if (ACategory = '') or SameText(R.Category, ACategory) then Res.Add(R);
      end;
      Res.Sort(TComparer<TRuleInfo>.Construct(
        function(const A, B: TRuleInfo): Integer
        begin
          Result:= CompareText(A.Category, B.Category);
          if Result = 0 then Result:= CompareText(A.Id, B.Id);
        end));
      Result:= Res.ToArray;
    finally
      Res.Free;
    end;
  finally
    Order.Free;
    ById.Free;
  end;
end;

class function TRuleCatalog.Summarize(const ACatalog: TArray<TRuleInfo>): TCatalogSummary;
var
  Counts: TDictionary<string, Integer>;
  Order : TList<string>;
  R     : TRuleInfo;
  C     : string;
  N     : Integer;
begin
  Counts:= TDictionary<string, Integer>.Create;
  Order:= TList<string>.Create;
  try
    Result.Total:= Length(ACatalog);
    Result.PerCategory:= nil;
    for R in ACatalog do
    begin
      if Counts.TryGetValue(R.Category, N) then Counts[R.Category]:= N + 1
      else begin Counts.Add(R.Category, 1);
      Order.Add(R.Category); end;
    end;
    Result.Categories:= Order.Count;
    for C in Order do
      Result.PerCategory:= Result.PerCategory + [TPair<string, Integer>.Create(C, Counts[C])];
  finally
    Order.Free;
    Counts.Free;
  end;
end;

initialization
  GSidecarFixes:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);

finalization
  GSidecarFixes.Free;

end.
