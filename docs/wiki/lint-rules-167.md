# Lint rules new in 1.67

Rules that arrived in 1.67. Every one is listed by `drag-lint rules --json` and explained by
`drag-lint explain <rule-id>`. Rules marked OFF run only when named (`--rule <id>`, `--enable <id>`, or
`"enabled": [...]` in the lint config). The default column below is the shipped default.

```
drag-lint lint <unit.pas> --rule <id>                      per-file rules
drag-lint lint-all --db <project.sqlite> --rule <id>       project-wide rules (and every per-file rule over the project)
```

## Structure / naming / size rules

| rule | category | severity | default | what it reports |
|---|---|---|---|---|
| `ctor-dtor-name` | naming | info | ON | a constructor not called Create* or a destructor not called Destroy |
| `dpr-declares-routine` | structure | hint | OFF | a routine declared in the program file (.dpr): move it to a unit; silent for a console program (`{$APPTYPE CONSOLE}`; 2.7 only when its name said Test, 2.11 all of them) |
| `grouped-declaration` | structure | hint | OFF | several names in one var / field declaration (`A, B: T`); routine parameter groups are not reported (2.3) |
| `legacy-object-type` | modernize | hint | OFF | the legacy Turbo Pascal `object` type: use a class or a record |
| `type-alias-not-distinct` | structure | hint | OFF | `type X = Y` where Y is an integer or string type under another name (two id types the compiler mixes); write `= type Y` for a distinct type. A class, record or enum alias is silent |
| `class-too-large` | complexity | info | ON | a class whose method implementations add up to more than 1500 lines |
| `routine-nesting-depth` | complexity | info | ON | a routine nested deeper than max_depth (2; 1 before 1.68), or one that directly nests more than max_nested (6; 3 before 1.68) routines |

Thresholds (lint config `"thresholds"`): `class-too-large` (default 1500 implementation lines; records, helpers,
interfaces and object types are not counted), `routine-nesting-depth` (max_depth, default 2 since 1.68, was 1) and
`routine-nesting-depth.max-nested` (max_nested, default 6 since 1.68, was 3; see [rule-defaults-168](rule-defaults-168.md)). `class-too-large` is a size rule: like the other size
rules it skips generated code. Since 1.67, short Get* / Set* accessors (implementation <= 6 lines) are never counted
in a class's implementation lines (the message adds "; N short Get/Set accessors not counted"), and a class whose methods are
at least `class-too-large.accessor-pct` per cent such accessors (default 90; 101 disables the skip) is a generated data
class and is not reported. Covered by the regression tests.

## Switches, rounding, leaks, KDF

| rule | category | severity | default | CWE | what it reports |
|---|---|---|---|---|---|
| `directive-not-restored` | other | hint | OFF | - | one of 14 compiler switches set to a non-default value after the first routine and never set back |
| `report-memory-leaks-in-release` | other | hint | OFF | - | `ReportMemoryLeaksOnShutdown := True` outside a positive DEBUG guard |
| `case-without-else` | structure | hint | OFF | - | a case over literal labels with no else (policy rule, expect false positives) |
| `manual-rounding` | bug-patterns | info | OFF | - | `Trunc` / `Int` / `Floor(X + 0.5)` instead of Round / RoundTo |
| `kdf-low-iterations` | security | warning | OFF | CWE-916 | a PBKDF2 literal iteration count below 10000 |

Covered by the regression tests.

## Concurrency / test / security rules

| rule | category | severity | default | CWE | what it reports |
|---|---|---|---|---|---|
| `file-exists-toctou` | security | hint | OFF since 2.9 | CWE-367 | FileExists / DirectoryExists followed by opening the same path |
| `dunitx-expected-exception-without-fail` | other | warning | OFF | - | a [Test] that catches a typed exception with no Assert.Fail, re-raise or flag read: it passes when nothing is raised |
| `inline-declaration-captured-by-anonymous` | bug-patterns | warning | OFF | - | an inline var of a loop body captured by a later anonymous method of that body that outlives the iteration (assigned, passed to Add / Insert / Push / Enqueue / Append / AddOrSetValue / TryAdd / Create / Queue / ForceQueue / CreateAnonymousThread / Future / DelegateTo / Subscribe, TTask.Run, or a routine named *Async*); synchronous callbacks (TThread.Synchronize, TParallel.For) are not reported |
| `monitor-wait-not-in-loop` | concurrency | warning | OFF | - | TMonitor.Wait / a condition-variable WaitFor with no while / repeat around it |
| `raise-in-hash-or-tostring` | bug-patterns | warning | OFF | - | a raise that can escape an overridden Equals, GetHashCode or ToString |

Limits: `raise-in-hash-or-tostring` tells overloads apart by parameter count, so `ToString(const A, B: string)` counts
as one argument; `dunitx-expected-exception-without-fail` needs the [TestFixture] class declaration in the same unit
as the method bodies; `monitor-wait-not-in-loop` knows LOCAL TConditionVariableCS / Mutex variables only (fields are
an accepted false negative); `file-exists-toctou` matches a bare then-statement or the first statement of a
begin..end then-block (an else branch is not matched). Covered by the regression tests.
## Dialogs reachable from console / service programs

| rule | category | severity | default | what it reports |
|---|---|---|---|---|
| `ui-call-reachable-in-console-or-service` | bug-patterns | warning | OFF | a dialog a console program or a Windows service reaches through other units: one index walk across interface / virtual dispatch, any depth, also from the initialization sections of used units; `lint-all` only |

Details: [application-level-rules](application-level-rules.md). DLTester area `uireach`.

## 1.67 defaults

The 1.67 defaults step switched 611 of its rules (the whole 1.67 catalog) ON, each measured precise on DB copies of four real projects (1.19 M lines) after the
1.67 false-positive fixes: `boolean-flag-parameter`, `component-fixed-pixels`, `component-palette-icon`, `control-fixed-bounds`, `ctor-dtor-name`, `cycle-participant-unit`, `dfm-default-component-name`, `dpr-declares-routine`, `field-could-be-local`, `file-exists-toctou`, `identifier-case-mismatch`, `index-loop-to-for-in`, `legacy-tlist`, `local-shadows-field`, `method-order`, `nested-try-depth`, `raise-in-except-without-inner`, `redundant-field-init`, `repo-caption-drift`, `repo-derived-field-editable`, `repo-grid-column-unknown-field`, `routine-nesting-depth`, `string-if-chain`, `trivial-accessor`, `var-param-never-written`, `variant-in-loop`, `virtual-never-overridden`, `write-only-property`, `missing-const-param`, `default-encoding-io`, `commented-out-code`, `mutable-global-variable`, `loop-control-flag`, `method-could-be-static`, `data-clump`, `rtti-unavailable`, `redundant-begin-end`, `prefer-case`, `undocumented-check-suppression`, `default-parameter`, `unneeded-forward-declaration`, `negated-condition-with-else`, `class-too-large`, `explicit-default-property-reference`, `consecutive-declaration-section`, `empty-declaration-section`, `superfluous-semicolon`, `trailing-whitespace`, `pascal-style-result`, `use-last-element`, `explicit-tobject-inheritance`, `free-then-nil-to-freeandnil`.

Kept OFF on purpose: `todo-comment` (duplicates `compiler-magic-comments`), `di-service-locator` (overlaps the DI hot-path rule on
the same Resolve lines), `dead-store-before-out-arg` and `fan-in` (their extra analysis passes run only when the rule is on),
`else-after-exit`, `empty-argument-list`, `tab-character`, the three taint sinks and every rule with no finding on the corpus
(no evidence yet). Switch any rule off for a project with `"disabled": ["<id>"]` in drag-lint-lint.json or `--disable <id>`.
