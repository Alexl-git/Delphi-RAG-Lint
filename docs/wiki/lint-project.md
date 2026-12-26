# lint-project

Runs project-scoped structural lint rules against an index -- checks such as
god-class, unused-public-symbol, circular-uses and layering-violation that
need whole-project context rather than a single file. Reach for it for
cross-file architectural findings, not per-file diagnostics.

## Running it from the CLI

```
drag-lint lint-project --db <file.sqlite> [--rule god-class|unused-public-symbol|interface-reference-cycle|layering-violation|unused-private-member|unused-unit-in-uses|circular-uses|repeated-type-switch|global-only-uses-edge|duplicate-global-decl|uses-global-census|discarded-effect-free-result|query-name-with-effect|assert-with-side-effect|enum-ordinal-persisted] [--layers <f.json>] [--json]
```

## layering-violation needs a layers file

Name it with `--layers <file.json>`, or put `drag-lint-layers.json` into the current folder:

```json
{ "layers": [ { "name": "UI", "match": ["*Form"] }, { "name": "Data", "match": ["*Store"] } ],
  "allow": [ { "from": "UI", "to": ["Data"] } ] }
```

A file that is missing, is no JSON object or describes no layer is a failed rule: one line on stderr, a
`rule-skipped-error` row in the JSON, exit code 2 when there are no findings. The same holds when you ask for the rule
by name and there is no file. A project that has no layers file gets one NOTE line in the text output and no failure.
`lint-all` behaves the same way.

## enum-ordinal-persisted

ON by default (warning). Flags an enum type whose ORDINAL crosses a
persistence boundary while some of its values have implicit ordinals --
inserting or reordering a value would then silently change what stored data
means. It fires when all three hold:

1. an ordinal cast of the enum: a hard cast `TKind(x)` (cast-in, bound to the
   type by the index) or `Ord(v)` / `Integer(v)` / `Byte(v)` /
   ... on a line with exactly one ref bound to that enum (cast-out);
2. a SINK named in the same routine -- the names in
   `rules\enum-persist-sinks.txt` beside the engine (stream / pipe:
   `WriteBuffer`, `ReadMessage`, ...; dataset: `FieldByName`, `AsInteger`, ...;
   registry / ini: `WriteInteger`, ...). Edit the file to widen or narrow it; if
   it is missing the same list is compiled in;
3. at least one value has no explicit `= N` (comments do not count as a pin).

One finding per enum, at its declaration; the message names one boundary site
and its sink. Fix: pin every value (`kA = 0, kB = 1, ...`).
## Reaching it in the IDE
In the IDE choose drag-lint > Code Quality > Project Structure Rules (god-class, layering...)...

## What it needs

An index IS required. The project's DB lives at
`<project folder>\_D-RAG\<project file>.sqlite`; run
`drag-lint resolve-dbs --project <X.dproj>` if unsure.

## Example

Illustrative only:

```
drag-lint lint-project --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --rule circular-uses --json
```

This would report circular-uses findings for `MyApp` as JSON.

## Which rules can `--rule` take
`--rule help`, on `lint <file>`, `lint --project` and `lint-project`, lists every id in the catalog and exits 0
(`--json`: `rules[]`). On `lint --project` with no unit, the rules that run there (`unit-not-in-dpr`,
`unit-not-in-library`) are listed apart from those that need a unit. An id the catalog does not have exits 2.

## Lint scope of the Delphi-RAG-lint project itself

`drag-lint-lint.json` at the repo root carries `exclude_paths` for linting THIS
repository: `third_party\*` (vendored upstream), the generated
`DRagLint.CLI.HelpText.pas`, and, since 1.69 (owner decision 2026-12-13),
`tests\fixtures\*` and `tests\lint\*`. Those two folders hold deliberate
rule-test inputs (code that is meant to trigger rules), so `lint-all` and
`lint` must not report on them. The exclusion is lint-only: the files stay in
the index and rule tests that lint a fixture directly by path are unaffected.
`tests\lint-project\*` is NOT excluded.

## Progress lines (2.4)

On a large index `lint-project` runs for minutes (about 4 minutes on this repo's own
index: roughly 140 s of project rules, 126 s of doc-drift). It now writes one stderr line
before each phase starts:

```
lint-project: project-rules
lint-project: interface-reference-cycle
lint-project: used-unit-not-resolvable
lint-project: missing-doc
lint-project: doc-drift
lint-project: rules on the index
lint-project: report
```

Only the phases the run selects appear (`--rule <id>` runs fewer). `--quiet`, `--json`
and `--format sarif` suppress the lines; the report on stdout and the findings are
unchanged.

## Which drag-lint-lint.json a run uses

`lint`, `lint-all` and `lint --project` take the FIRST config found, in this order:

| # | source | applies when |
|---|---|---|
| 1 | `--config <file>` | always wins |
| 2 | `lint.config` in the project settings (`_D-RAG\drag-lint-project.json`) | no `--config` |
| 3 | beside `--project`, then in its `_D-RAG` folder | a `--project` is named |
| 4 | the nearest one at or above the linted file (`--stand-in-for` path first), else at or above the `--db` (each folder, then its `_D-RAG`) | |
| 5 | the nearest one above the project the `--db` was indexed from | the `--db` is a copy away from its project |
| 6 | `drag-lint-lint.json` in the current folder | nothing above was found |

The walks in 4 and 5 stop at the drive root. Before 2.4 the step from `C:\` went to `C:`, and the
name `C:drag-lint-lint.json` points into the current folder of drive C:. So a config in the folder
you ran from was used ahead of steps 4 and 5. For example, `lint-all --db <copy>` run from another
repository applied that repository's rules. The language server reads only the config at or above
the open file, stops at the drive root as well, and never reads the current folder.
