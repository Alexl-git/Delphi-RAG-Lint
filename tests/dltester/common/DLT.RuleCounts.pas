unit DLT.RuleCounts;

/// <summary>The rule-catalog counts every DLTester frame guard pins, kept in ONE place so a new
/// rule is a one-line bump here instead of a hunt through shards (1.68.2 TESTS item 2).; 1.70 INT-2 + TABLETOOLS calc-field-read-before-calculated (OFF): 631</summary>
/// <remarks>The values are the live `rules --json` of the engine the tester links:
/// summary.total, the rows with fixable = true, the rows with default_enabled = true. They are
/// pinned, not derived: a count taken from the engine under test would make the guard unable to
/// fail. After adding a rule, edit the three constants below (and the PS runners'
/// DLTester DLT.T4cs5.V151FrameGuard / DLTester DLT.T4as4.V152FrameGuard defaults) and nothing else.</remarks>

interface

const
  /// <summary>Rules in the catalog (`rules --json` summary.total). 1.68.1: 607; 1.69 CONSTSTR-RULE: 608; 1.69 +RC-H-1 (2 rules): 610; INT-ROLL2 +SONAR-3 taint-ssrf, +SONAR-2 (3 scm rules): 614; RC-H-2 (2 rules, OFF): 616; READ169-ALIAS (1 rule, OFF): 617; SONAR-4 (6 scm + 2 built-in, ON): 625; 1.70 SONARCRYPTO +5 scm (weak-hash, seeded-csprng, crypto-key-too-short, predictable-cipher-iv, web-route-any-method): 630; 2.0.0 freeze: 645; 2.1 bug shapes, locks, threads, connection and input security, simplification, text, data, number, call order, SQL schema, misread code: 721; INT21 re-pin to live count: 726; 2.9 maybe-used-before-assignment, maybe-object-leak: 768;
  /// 2.2 LSPS2 schema-precision-loss (OFF): 727; INT22 (LSPS3 nullable-read-as-value, LSPS5 enum-ord-out-of-domain + param-type-mismatch, CRYPTOSINK taint-weak-crypto, all OFF): 731; 2.3 FORREVERSE23 for-reversed-bounds (OFF): 732; PLAN-232 union: 740; 2.4 IDXEVID24: 741; 2.6 NEWRULE26-1 (bare-reraise-outside-handler, equals-overload-not-override, OFF): 743; NEWRULE26-3 lock-on-shared-object + NEWRULE26-4 createprocess-unquoted-path (OFF), INTFP26 recount of `rules --json`: 745; 2.7 user-input-inside-transaction, ui-handler-reaches-blocking-wait, nil-then-used, property-reads-other-field, bare-free-in-finally, member-hides-ancestor-member, all OFF: 751; field-written-never-read (ON), reset-misses-field, override-changes-default-param (OFF): 754;
  /// dfm-invalid-property-value + dfm-class-not-component (OFF): 756; doc-cref-unresolved: 757; 2.8 PALGAP28 (rtl-result-discarded, dfm-tab-order-not-visual, start-value-lost-in-trygetvalue, all OFF): 760; main-thread-deadlock (OFF): 761; FONTLIC28 (four font-name rules + font-file-shipped, all OFF): 766; 2.9 taint-resource-injection (OFF): 767; 2.9 W37 (seven rules about names, parameters, calls and directives of one unit, all OFF): 774; 2.9 W38 (six rules proved on real code first, all OFF): 780; 2.9 five sample rules on the index (OFF): 785; 2.9 doc-example-does-not-compile (OFF): 786; 2.9 NEWRULE29-B (three rules that combine facts, all OFF): 789; 2.9 FLOWPREC29 (maybe-used-before-assignment, maybe-object-leak, OFF): 791; 2.9 NEWRULE29-A (three rules about calls and form files, all OFF): 794; 2.9 W43 (form-unit-not-marked, form-mark-without-form-file, both OFF): 796;
  /// 2.10 six rules from faults of our own: 811, seven colour rules: 818. 2.11 seven rules about calls of Windows and the RTL: 825.
  /// 2.11 five rules on properties, events, copy routines, arguments and dataset fields.
  /// 2.11 nineteen rules from UI guidelines.
  /// 2.11 fifteen rules for faults the user meets.
  /// 2.11 eleven more rules from UI guidelines.
  /// 2.12 four rules for the size of fonts and a font that is not on the PC, all OFF; typed-text-in-sql-literal, OFF.
  /// 2.12 with-takes-newer-member, thread-resume-suspend.
  /// 2.13 findcomponent-name-not-on-form, OFF.
  /// 2.13 five rules about counts and borders.
  /// 2.13 findcomponent-name-not-on-form, dfm-old-bevel, font-not-allowed, all OFF.
  /// 2.14 three rules for values the database refuses and four that compare queries, handlers and generated units with the field repository, all
  /// OFF.
  /// 2.15 dfm-scaled-at-load, OFF.
  /// 2.15 schema-sensitive-field-exposed, OFF.
  /// 2.16 dfm-control-cut-at-open, ON.</summary>
  RULES_EXPECT_TOTAL = 901;
  /// <summary>Rules with fixable = true. 1.68.1: 161; 2.0.0 freeze: 161; 2.1 simplification rules: 166.</summary>
  RULES_EXPECT_FIXABLE = 168;
  /// <summary>Rules with default_enabled = true. 1.68.1: 474; 1.69 CONSTSTR-RULE: 475; INT-ROLL2 (SONAR-3 + SONAR-2): 478; SONAR-4: 486; 1.70 SONARCRYPTO +4 (weak-hash ships OFF): 490; 1.71 RULESON legacy-initialization-section ON: 491; 2.0.0 freeze: 500; 2.1: 543; 2.3 RULEON23 manual-min-max + repo-visible-drift ON: 545; 2.3 INT23F LABELFOCUS23 label-accelerator-without-focuscontrol ON: 546; 2.5 STYLEDEFAULTS25 property-accessor-name + method-could-be-static OFF: 544; 2.7 field-written-never-read ON: 545, doc-cref-unresolved ON: 546; 2.8 PREC28 31 rules below 90 % right OFF: 515; 2.9 used-before-assignment, object-leak ON again: 517; 2.9 PREC29 56 rules below 80 % right OFF, 3 new rules ON: 463; dataset-active-in-form ON: 464; form-unit-not-marked and form-mark-without-form-file ON: 466; 2.9 unit-missing-from-uses ON again, dfm-component-unused ON: 468;
  /// 2.10 dfm-accelerator-twice, dfm-control-outside-parent ON: 470, comment-in-form-file, result-record-field-not-set, non-ascii-literal-in-ansi-file, modal-window-in-synchronize ON: 474, dfm-colour-half-pair ON: 475, dfm-text-low-contrast ON: 476.
  /// 2.11 file-read-locks-others, registry-read-needs-admin ON: 478.
  /// 2.11 event-never-fired, assign-misses-property ON.
  /// 2.11 dfm-dialog-no-escape, dfm-dialog-no-default, dfm-icon-button-no-hint, dfm-access-key-missing, msg-ok-cancel-question, msg-destructive-default ON.
  /// 2.11 dfm-default-caption, dfm-resize-leaves-empty, message-box-in-loop, command-does-nothing, dfm-control-never-on, date-order-fixed-on-screen ON.
  /// 2.11 dfm-dialog-position ON.
  /// 2.11 OPTIONS311 ten rules of pure style OFF.
  /// 2.11 OPEN311 input-text-not-checked OFF: 14 of 20 right in a second reading.
  /// 2.11 property-references-itself ON again: 21 of 22 right (owner 2026-12-28).
  /// 2.12 dfm-label-overlap ON: 18 of 22 right.
  /// 2.12 with-takes-newer-member and thread-resume-suspend ON, 25 rules OFF; thirteen rules of style OFF (both in RULES_OFF_SINCE_212).
  /// 2.13 twenty rules below 80 % right OFF (RULES_OFF_SINCE_213); dfm-tab-order-not-visual ON: 17 of 20 right.
  /// 2.13 index-check-admits-count, buffer-length-in-bytes, move-one-element-too-many ON.
  /// 2.16 dfm-control-cut-at-open ON: 21 of 21 right.</summary>
  RULES_EXPECT_ON = 434;
  /// <summary>Rules that 2.8 switched off because fewer than 90 % of their findings were right (PREC28). Tests
  /// written before count on them: TDLProcess.WithRulesBefore28 enables them for lint / lint-all.</summary>
  RULES_OFF_SINCE_28: array[0..30] of string = ('assert-call', 'case-magic-numbers', 'classname-string-compare', 'const-casing',
    'duplicate-global-decl', 'empty-case-branch', 'fixed-array-counter-unchecked', 'form-no-ui-path', 'gettickcount-wraparound',
    'global-only-uses-edge', 'ignored-must-use-result', 'inherited-bare', 'large-magic-number', 'local-var-casing',
    'locale-sensitive-conversion', 'lossy-cast',
    'message-handler-without-inherited', 'out-param-not-set', 'virtual-never-overridden', 'method-pascalcase', 'param-name-prefix',
    'property-getter-with-effect', 'parameter-type-too-wide', 'taint-path-traversal', 'taint-command-injection', 'maybe-used-before-assignment',
    'maybe-object-leak', 'outputdebugstring', 'writeln-in-source', 'unsafe-string-api', 'pchar-arithmetic');
  /// <summary>Rules that 2.9 switched off for the same reason (PREC29). WithRulesBefore28 enables them too.</summary>
  RULES_OFF_SINCE_29: array[0..53] of string = (
    'bare-except', 'begin-end-pair-not-in-finally', 'concat-in-loop', 'contradictory-condition', 'dataset-open-without-close',
    'deep-nesting', 'default-encoding-io', 'empty-except', 'empty-procedure-body', 'exception-escapes-thread',
    'field-by-name-in-loop', 'field-free-without-nil', 'file-exists-toctou', 'first-char-address', 'float-equality-comparison',
    'free-of-parameter', 'global-form-variable', 'halt-in-library', 'hardcoded-absolute-path', 'high-response',
    'inherited-without-ancestor', 'inherited-wrong-method', 'interface-holder-of-non-refcounted', 'is-always-true', 'is-prefix-not-boolean',
    'local-shadows-field', 'managed-type-raw-memory', 'manual-inrange', 'missing-begin-update',
    'missing-inherited-ctor', 'nil-check-after-dereference', 'not-assigned-interface',
    'not-implemented-stub', 'null-compare', 'overwrite-before-read',
    'public-field', 'raw-memory-leak', 'redundant-assigned-free', 'redundant-continue-exit',
    'same-variable-two-var-params', 'sleep-in-vcl', 'sql-select-star', 'stat-gated-destructive', 'stream-read-result-ignored',
    'suboptimal-math', 'taint-sql-injection', 'too-many-locals', 'type-name-prefix',
    'unconnected-control', 'unneeded-forward-declaration', 'unreadable-literal',
    'unrelated-class-cast', 'unsafe-shellexecute', 'win64-pointer-cast');
  /// <summary>Rules that 2.12 switched off for the same reason. WithRulesBefore28 enables them too.</summary>
  RULES_OFF_SINCE_212: array[0..37] of string = ('with-statement', 'explicit-default-property-reference', 'uses-global-census', 'index-loop-to-for-in', 'negated-condition-with-else',
    'consecutive-declaration-section', 'redundant-parentheses', 'pos-for-contains', 'length-zero-compare', 'free-then-nil-to-freeandnil',
    'explicit-tobject-inheritance', 'pascal-style-result', 'inline-assembly',
    'local-field-prefix', 'boolean-assign-if', 'confusable-identifier', 'deprecated-rtl-function', 'empty-conditional', 'indexof-result-unchecked',
    'override-only-inherited', 'processmessages-in-handler', 'ambiguous-unit-reference', 'argument-narrows', 'assignment-narrows', 'component-fixed-pixels',
    'field-could-be-local', 'form-object-without-field', 'global-formatsettings-modified', 'loop-control-flag',
    'trivial-accessor', 'write-only-property',
    'control-fixed-bounds', 'mutable-global-variable', 'processmessages-in-loop', 'redundant-cast', 'redundant-field-init', 'rtti-unavailable', 'virtual-method-in-constructor');
  /// <summary>Rules that 2.13 switched off for the same reason (PREC313). WithRulesBefore28 enables them too.</summary>
  RULES_OFF_SINCE_213: array[0..19] of string = (
    'is-not-operator', 'too-many-children', 'cycle-participant-unit', 'empty-declaration-section', 'component-palette-icon',
    'low-cohesion', 'checks-disabled-directive', 'nonminimal-bool', 'case-with-too-few-branches', 'event-call-without-assigned',
    'goto-statement', 'unused-public-symbol', 'with-multiple-items', 'duplicate-unit-on-search-path', 'circular-uses',
    'dpr-declares-routine', 'compiler-magic-comments', 'too-many-parameters', 'legacy-tlist', 'var-param-could-be-out');
  /// <summary>Rules whose uncertain findings got an id of their own in 2.9: UNSURE_PREFIX + the id.</summary>
  RULES_SPLIT_IN_29: array[0..1] of string = ('used-before-assignment', 'object-leak');
  /// <summary>What the id of the uncertain findings starts with.</summary>
  UNSURE_PREFIX = 'maybe-';

implementation

end.
