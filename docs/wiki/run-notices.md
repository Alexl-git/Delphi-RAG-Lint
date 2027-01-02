# Run notices: findings stay findings (2.4)

A lint run can say two kinds of thing. A **finding** is about your code: this line, this rule. A **notice** is
about the RUN: a rule was skipped because it hit its time budget, a vendor folder was left out, the index was
stale, a library index was not read. Up to 2.3 both sat in the same `--json` array, so a consumer that counted
the array, graded it or fed it to a baseline counted the run's own remarks as defects of the code.

Since 2.4 `lint` and `lint-all` keep the notices out of the findings.

## What changed

| Where | 2.3 | 2.4 |
|---|---|---|
| `--json` array | findings and notice rows | findings only |
| SARIF `results` | findings and notice results | findings only; the notices are `runs[0].invocations[0].toolExecutionNotifications[]` (level `note`, `descriptor.id` = the notice id) |
| stderr | scattered notes | one line: `drag-lint: notices: N (rule-skipped-budget x2, lint-edges) -- see --notices-file` (not with `--quiet`) |
| `--fail-on`, summary count, baseline | notices could count | a notice never counts |
| exit code | notices could count | a notice is no finding (exit 1); one that says findings are missing (`rule-skipped-budget`, `rule-skipped-error`, `unreadable-files`) turns exit 0 into 2 |

## `--notices-file <path>`

Writes the run's notices as a JSON array, **even when there are none** (`[]`), so a script can always read the
file. Each row has the finding row shape plus `"kind": "notice"`:

```
drag-lint lint-all --db app.sqlite --json --notices-file notices.json
```

```json
[ { "rule": "rule-skipped-budget", "severity": "info", "file_path": "uBig.pas", "start_line": 1, "start_col": 1,
    "end_line": 1, "end_col": 1, "message": "...", "kind": "notice" } ]
```

A finding row never has a `kind` member. A row about rules that were left out (`rule-skipped-budget`,
`rule-skipped-error`) also has `skipped_rules` (their ids) and `"incomplete": true` (2.8); in SARIF the same is
`runs[0].invocations[0].properties.incomplete`.

## The notice ids

| id | Meaning |
|---|---|
| `rule-skipped-budget` | a rule exceeded the per-rule time budget on a file and was skipped there, or never came back and was ended (2.10). One row per file with `skipped_rules`; since 2.8 the row is also in the `--json` findings array, marked `"kind": "notice"`, whatever `--rule` or the config keeps; the count line ends `-- incomplete: ...` and a run that would exit 0 exits 2. See [rule-time-budget](rule-time-budget) |
| `third-party-skipped` | vendor / third-party folders the own-code filter left out |
| `own-roots-malformed` | the own-roots configuration could not be read |
| `lint-edges` | the call-edge census of the run (`dl N, lsp M, facts coverage X %`) |
| `library-rules-not-run` | platform-library rules did not run |
| `program-file-rules-not-run` | the index holds no program file (.dpr), so the rules that start at one did not run (2.5) |
| `shared-unit-checks-withheld` | checks on a shared unit were withheld because a sibling index is not current |
| `other-project-indexes` | which indexes of other projects judged the shared units: `used[]` (`name`, `db`, `used_there`) and `left_out[]` (`name`, `reason` = `not-opened`, `not-current`, or `not-declared`: `--config` names a file that declares no project) (2.9); see [shared-unit](shared-unit) |
| `stale-index` | the project index was stale when the run started; says whether it was refreshed first (see [stale-index-reindex](stale-index-reindex)) |
| `missing-indexed-files` | N of M indexed files are gone from disk (a moved or deleted source tree), so they were not linted; row members `missing`, `indexed`, `example`. When ALL are gone `lint-all` stops with exit 2 and `nothing to lint` -- reindex, or point `--db` at the right tree |
| `unreadable-files` | a source file exists but could not be opened (locked, no access), or its code is nested deeper than 4000 levels of the syntax tree (2.10; real code stays under 1000), so it was skipped: one row and one stderr line `SKIP <path>: <reason>` per file, printed even with `--quiet`; the lint-all summary ends `-- N file(s) not read`; a run that would exit 0 exits 2. From 2.7 these rows are also in the `--json` findings array, marked `"kind": "notice"`, because the findings are incomplete without them. A locked settings file is no notice: it ends the run with `error[unreadable-settings]` and exit 2. The servers name the file per request: MCP in the tool's answer, LSP as a `window/showMessage` warning |
| `rule-skipped-error` | a rule raised an exception on a file (or in a pass over the project), so its findings there are missing; every other rule reported. One row and one stderr line `rule <id>: skipped for <file> (<class>: <message>)` per failure, row member `skipped_rules`; the count line of `lint`, `lint-project`, `lint-all` and the MCP tool `lint` ends `-- incomplete: N rule(s) failed on M file(s): <rule> (<files>), ..` with the first five rules by name (2.10); a run that would exit 0 exits 2. The rows are also in the `--json` findings array, marked `"kind": "notice"` (2.7). Please report such a line as a bug |
| `index-rule-failed` | a rule of your own (`*.dlrule.json`) gave no findings: its file is broken, its query was refused or is wrong, or it reached its time limit; a run that would exit 0 exits 2 (2.9, see [own-rules](own-rules)) |
| `index-rule-limited` | a rule of your own was not run because the index lacks what it needs, or not all of its rows are reported; the exit code stays (2.9) |
| `index-rules-not-allowed` | the project has rules of your own that this machine has not allowed yet, or that are new or changed since it allowed the others (2.12), so they did not run; the text names the folder and the command `rule-allow`; a run that would exit 0 exits 2 (2.9, see [own-rules](own-rules)) |
| `index-rule-old-copy` | a rule of your project is an unchanged copy of an older sample of drag-lint; it ran with the old query, nothing is missing and the exit code stays (2.20, see [own-rules](own-rules)) |
| `run-stopped` | a stand-down request (`stop-now`, `shutdown`, the IDE) stopped the `lint-all` part way, so findings are missing and the project-wide rules did not run. The row is also in the `--json` findings array, marked `"kind": "notice"` and `"incomplete": true`, so an answer without findings is no clean result; the exit code is 4 (2.15) |
| `full-check-missing` | only in the editor (`lsp --full-rules`): the full check of the file did not answer, so the findings of the quick check are all there is (2.10) |
| `lint-timings` | where the time of a lint-all went, only with `--timings` (2.9); row member `timings` (see [lint-all-speed](lint-all-speed)) |

`drag-lint rules --json` carries `"notice": true` on these ids (when the catalog lists them) and
`"notice": false` on every finding rule, so a tool can ask the engine instead of keeping its own list.

## `--notices-in-findings` (the old shape)

Restores the 2.3 shape: the notice rows go back into the `--json` array (without the `kind` member a 2.3
consumer never saw), except `other-project-indexes`, which no 2.3 consumer knows. It exists so an existing consumer can move at its own pace. It still works in 2.5 and will be removed in a later release.

## Message fixes in the same change

* `instability` follows the afferent count: with Ca = 1 the message no longer says "nothing depends on it" and
  names Ca; the configured threshold is printed.
* `circular-uses` always names the cycle (`Circular unit dependency among N units: A -> B -> ...`). A row in a
  review worksheet that seemed to carry a source line as its message was the worksheet's snippet column (a uses
  clause spanning lines) shifting the columns; the engine message was the cycle text.
