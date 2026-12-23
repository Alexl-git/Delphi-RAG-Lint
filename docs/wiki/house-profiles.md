# House-style profiles

A house-style profile states how a code base is written, so the opt-in style rules stop reporting
the house style itself. It is the alternative to thousands of `dl:ok` markers: one switch per
project, not one marker per line.

## Use

```
drag-lint lint-all --db <db> --profile dl-house
drag-lint lint <file> --db <db> --profile dl-house
```

Or name it once per project in `_D-RAG\drag-lint-project.json` (`lint.profile`), so every lint run
and the IDE take it.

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
| `missing-begin-end` `allow-same-line: true` | a single statement on the line of its `then` / `else` / `do` is the house style; a body on the NEXT line still fires |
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

## Rule parameters in a project config

The same parameters work without a profile:

```json
{ "params": {
    "missing-begin-end": { "allow-same-line": true },
    "nil-comparison":   { "prefer": "equals" } } }
```

`allow-same-line` takes `true` or `false`; `prefer` takes `assigned` (default: the rule fires) or
`equals` (the rule is silent). Any other value stops the run with a config error.
