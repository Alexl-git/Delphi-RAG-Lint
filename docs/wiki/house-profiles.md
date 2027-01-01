# House-style profiles

A house-style profile states how a code base is written, so the opt-in style rules stop reporting
the house style itself. It is the alternative to thousands of `dl:ok` markers: one switch per
project, not one marker per line.

## Use

```
drag-lint lint-all --db <db> --profile dl-house
drag-lint lint <file> --db <db> --profile dl-house
```

Or name it once per project, so every lint run and the IDE take it, in one of two places:

* `"profile": "legacy"` in the project's `drag-lint-lint.json` (2.10);
* `lint.profile` in `_D-RAG\drag-lint-project.json` (`drag-lint settings set lint.profile legacy --project App.dproj`).

A name that does not exist ends the run with exit code 2 and the list of the known names (2.10; before, it was ignored). The editor
lints with the plain config then and shows the same sentence.

`--profile` wins over both, and `lint.profile` wins over the `profile` key. On the page **Lint rules** of the
drag-lint options in RAD Studio, and of the settings of the DL Console, the Profile box offers the built-in profiles too: pick one to see which rules it switches off, tick **Use** to make it the profile of the
project. Use writes the `profile` key at once; at `(base)` it removes the key.

The IDE / language-server path reads the same `lint.profile` of `_D-RAG\drag-lint-project.json` (found by walking up from the edited file), so
its squiggles match `lint --profile compact-house` (same-line bodies and `= nil` comparisons stay silent).
A settings file that does not parse is ignored on both paths (no profile applies), and both say so:
`drag-lint: settings ignored: ...` on the CLI's stderr, and in the IDE's Messages pane.

The built-in profiles live in `rules\house-profiles.json` beside the engine. A profile of the same
name in the project's `drag-lint-lint.json` (`profiles`) wins.

## What a profile does

* Its `disabled` list switches off the style rules the house does not follow. A disabled rule stays
  off even under `--enable` (an "all rules on" run).
* Its `params` set rule parameters. The profile merges into the project config: the project's own
  `enabled` / `disabled` lists stay.

`dl-house` (measured on this repository's sources):

| Entry | Why |
|---|---|
| `missing-begin-end` `allow-same-line: true` | a single statement on the line of its `then` / `else` / `do` is the house style; a body on the NEXT line still fires when `bodies` asks for it: by default (2.18) only a complex one, with `all` every one |
| `nil-comparison` `prefer: equals` | `X = nil` / `X <> nil` is written 9442 times, `Assigned(X)` 478 |
| `inline-declaration-explicit-type` off | `var X: T := ...` is the house style (13327 vs 10693 inferred) |
| `grouped-declaration` off | grouped declarations are common here (4317) |
| `hardcoded-string` off | a command-line tool, no localisation |

Measured on this repository with the five rules on: 68,687 findings without the profile, 24,136
with it (all `missing-begin-end` on a next-line body).

`compact-house` (a generic compact style; measured on a large client/server application:
`X = nil` 216 vs `Assigned` 135, one-name declarations 31569 vs grouped 335):

| Entry | Why |
|---|---|
| `missing-begin-end` `allow-same-line: true` | a jump or one statement on the `then` / `do` line is allowed |
| `nil-comparison` `prefer: equals` | `= nil` / `<> nil` preferred over `Assigned` |
| `hardcoded-string` off | no localisation |

`grouped-declaration` stays on: one name per declaration is that style.

## `style`: the rules of style that were on before (2.11, 2.12)

```
drag-lint lint-all --db <db> --profile style
```

`"profile": "style"` in `drag-lint-lint.json` does the same for every run and for the editor. The profile switches on
twenty-three rules and changes nothing else: ten that were on by default until 2.10, thirteen that were on until 2.11.

### The ten since 2.11

| Rule | Findings on four older code bases | Read in the source: true | Worth a change |
|---|---:|---:|---:|
| `commented-out-code` | 6,902 | 40 of 40 | 0 |
| `ifthen-to-if-expression` | 5,228 | 20 of 20 | 0 |
| `trailing-whitespace` | 4,662 | 20 of 20 | 0 |
| `redundant-begin-end` | 3,461 | 20 of 20 | 0 |
| `field-name-prefix` | 2,296 | 20 of 20 | 0 |
| `identifier-case-mismatch` | 1,811 | 20 of 20 | 0 |
| `collapsible-if` | 1,255 | 20 of 20 | 0 |
| `manual-min-max` | 1,120 | 20 of 20 | 0 |
| `reserved-word-casing` | 932 | 20 of 20 | 0 |
| `dfm-default-component-name` | 925 | 20 of 20 | 0 |

### Thirteen more since 2.12

Read later, on 47 sets of older source. In the report of 2.11 they made 51,104 of 172,925 findings:

| Rule | Findings | Read in the source: true | Worth a change |
|---|---:|---:|---:|
| `with-statement` | 23,610 | 43 of 43 | at most 2 |
| `explicit-default-property-reference` | 4,838 | 41 of 41 | 0 |
| `uses-global-census` | 3,955 | 41 of 41 | 0 |
| `index-loop-to-for-in` | 3,812 | 40 of 41 | 3 |
| `negated-condition-with-else` | 2,819 | 36 of 36 | at most 4 |
| `consecutive-declaration-section` | 2,110 | 40 of 40 | at most 2 |
| `redundant-parentheses` | 2,054 | 39 of 40 | 3 |
| `pos-for-contains` | 1,827 | 40 of 40 | 2 |
| `length-zero-compare` | 1,621 | 20 of 20 | 0 |
| `free-then-nil-to-freeandnil` | 1,571 | 20 of 20 | 5 |
| `explicit-tobject-inheritance` | 1,031 | 20 of 20 | 0 |
| `pascal-style-result` | 989 | 20 of 20 | 2 |
| `inline-assembly` | 867 | 20 of 20 | 2 |

A `with` that does harm is still named by default: `nested-with`, `with-hides-outer-symbol` and `with-takes-newer-member` stay on.
A repair follows its rule: `--fix` without a rule list writes for these rules only with `--profile style` or `--enable`;
`--fix --fix-rule <rule>` works in any case.
 that run and are only kept running. For new code the answer can be another one:
then take the profile, or name single rules under `"enabled"`. What the project switches off stays off under the profile.

## `legacy`: old programs that are kept running (2.10)
```
drag-lint lint-all --project OldProgram.dpr --profile legacy
```

A program from the time of Delphi 5 to 7 gets very many findings that are true and that nobody will act on, because
the change would do nothing but cost a test of the whole program. The profile leaves those out. Many of the 34 are off by
default since 2.11 or 2.12 (see `style` above); the profile keeps them off also where a project switches them on. Each default-on rule
of the categories naming, structure, refactoring and modernize, and `commented-out-code`, was asked one question:
**can this finding be an error, or hide one?** No = off. All other rules stay as they are.

Off under `legacy`:

| Rule | State | Why |
|---|---|---|
| `commented-out-code` | off | Text the compiler does not see; the program is the same without it. |
| `field-name-prefix` | off | A name; renaming it changes no behaviour. |
| `identifier-case-mismatch` | off | Pascal does not tell upper case from lower case. |
| `reserved-word-casing` | off | The compiler reads `Begin` as `begin`. |
| `consecutive-declaration-section` | off | Two `var` sections declare the same as one. |
| `dfm-default-component-name` | off | `Button1` is hard to read, not wrong. |
| `dpr-declares-routine` | off | A question of where the routine stands; it runs the same. |
| `empty-declaration-section` | off | An empty section declares nothing. |
| `explicit-default-property-reference` | off | `X.Items[I]` and `X[I]` are the same access. |
| `explicit-tobject-inheritance` | off | `class(TObject)` and `class` are the same type. |
| `mixed-case-hex` | off | `$aB` and `$AB` are the same number. |
| `trailing-whitespace` | off | Blanks at a line end reach no byte of the program. |
| `boolean-assign-if` | off | The `if` assigns the same value as the condition. |
| `collapsible-if` | off | Two nested conditions and one with `and` decide the same. |
| `free-then-nil-to-freeandnil` | off | The object is freed and the variable is nil in both forms. |
| `local-used-only-in-nested-routine` | off | A narrower declaration; the value is the same. |
| `loop-control-flag` | off | A flag and a `Break` end the loop at the same turn. |
| `message-chain` | off | A judgement about design; each call works. |
| `missing-const-param` | off | `const` saves a copy; the routine does not change the value anyway. |
| `negated-condition-with-else` | off | The two branches in the other order do the same. |
| `pascal-style-result` | off | The old way to set the result, and correct: the rule is silent where the name means a recursive call. |
| `pos-for-contains` | off | `Pos(A, B) > 0` is right, and `Contains` does not exist in old versions. |
| `prefer-case` | off | An `if` chain and a `case` pick the same branch. |
| `redundant-begin-end` | off | The brackets around one statement change nothing. |
| `redundant-field-init` | off | The field gets the value it has already. |
| `string-if-chain` | off | A lookup is shorter; the comparison is right. |
| `trivial-accessor` | off | A getter that only reads a field works. |
| `use-last-element` | off | `L[L.Count - 1]` is the last element. |
| `var-param-could-be-out` | off | `var` works; `out` only says more to the reader. |
| `ifthen-to-if-expression` | off | New syntax for the same assignment. |
| `index-loop-to-for-in` | off | New syntax for the same loop. |
| `is-not-operator` | off | New syntax for the same test. |
| `legacy-initialization-section` | off | `begin .. end.` of a unit runs as `initialization` does. |
| `manual-min-max` | off | The hand-written `if` gives the same number. |

On, although they stand in the same categories:

| Rule | State | Why |
|---|---|---|
| `confusable-identifier` | on | Two names that differ by an underscore: the code may use the wrong one. |
| `ctor-dtor-name` | on | `Free` calls `Destroy` only; a destructor with another name may never run. |
| `local-field-prefix` | on | A local variable that looks like a field: the value may never reach the field. |
| `unit-name-matches-file` | on | The compiler does not find the unit, or finds another one. |
| `duplicate-unit-on-search-path` | on | The compiler may take the wrong file. Off by default since 2.13; the profile leaves it as it is. |
| `foreign-form-control-access` | on | The other form may not exist yet, or no longer: access violation. |
| `goto-statement` | on | A jump can pass an initialization or a clean-up. Off by default since 2.13; the profile leaves it as it is. |
| `implicit-package-import` | on | The same unit in two packages stops the program at load time. |
| `interface-without-guid` | on | `Supports` and `as` cannot ask for the interface. |
| `line-too-long` | on | The 64-bit compiler refuses some of these lines. |
| `nested-with` | on | A name can mean a member of the wrong object. |
| `with-statement` | on | A name can mean a member of the wrong object, also after a later change of the class. Off by default since 2.12; the profile leaves it as it is. |
| `with-multiple-items` | on | As `nested-with`: the last object that has the name wins. Off by default since 2.13; the profile leaves it as it is. |
| `superfluous-semicolon` | on | `else ;` ends the branch, and the statement after it always runs. |
| `unit-missing-from-uses` | on | The unit does not compile. |
| `write-only-property` | on | The read part may have been forgotten. |
| `double-dictionary-lookup` | on | Between the two lookups another thread can remove the key. |
| `mutable-global-variable` | on | Any unit can change the value; the cause of a wrong value is hard to find. |
| `regex-created-in-loop` | on | No matter of style: the loop is slow. |
| `var-param-never-written` | on | The assignment the caller waits for may be missing. |
| `variant-in-loop` | on | No matter of style: the loop is slow, and a conversion can fail while it runs. |
| `legacy-tlist` | on | The cast of a list item is not checked: a wrong type is read as the right one. Off by default since 2.13; the profile leaves it as it is. |

To keep one of the "off" rules, copy the profile into the `profiles` of your `drag-lint-lint.json` (Save on the settings
page does it) and take the rule out of the copy: a profile of the project wins over the built-in one. `--enable` does not
bring back a rule that a profile switches off.

For the findings that are left, a baseline shows only what is new from today on:

```
drag-lint lint-all --project OldProgram.dpr --profile legacy --write-baseline lint-baseline.json
drag-lint lint-all --project OldProgram.dpr --profile legacy --baseline lint-baseline.json
```

A text report with more than 1,000 findings ends with a line that names the biggest style rules, the same command with
`--profile legacy`, and the baseline way ([Run Lint All](Run-Lint-All-Full-Report)). `--no-tips` or `--quiet` leaves the line out; `--json` and SARIF never have it.

## Rule parameters in a project config


The same parameters work without a profile:

```json
{ "params": {
    "missing-begin-end": { "allow-same-line": true },
    "nil-comparison":   { "prefer": "equals" } } }
```

`bodies` of `missing-begin-end` takes `complex` (default), `all` or `compound` (2.18, see [Style and loop rules](v151-style-loop-rules)).
`allow-same-line` takes `true` or `false`; `prefer` takes `assigned` (default: the rule fires) or
`equals` (the rule is silent). Any other value stops the run with a config error.
