# pr-report: what a pull request brings

`pr-report` writes the text of a pull-request comment: the new findings on the lines the change touched, the findings it
fixed, and a status, pass or fail. It does not post anything. Your build step posts the file with the platform's own command
line or token, so no secret passes through drag-lint and no platform interface has to be followed.

```
drag-lint pr-report --project <X.dproj> --db <db> --base <rev> --output <comment file>
                    [--previous <bundle.zip>] [--format markdown|github|gitlab] [--min-new-coverage <pct>]
                    [--fail-on error|warning|info|hint|none]
```

It runs lint-all with the project's own configuration, so the result is what `lint-all` reports. GitLab has its own format (below). Azure DevOps and Bitbucket are not built; `markdown` is plain text for any of them.

## What the comment holds

- **New findings**: open findings on lines changed since `--base`, at most 20, then "and N more". Each line names severity,
  rule, file, line and message. A file the version control tool does not know yet counts as changed.
- **A new circle of units, a routine that became too complex** (2.9): these findings stand on the `uses` clause or on the head of the
  routine, often a line the change did not touch. With `--previous` they count as new wherever they stand when the base bundle does
  not hold them (`circular-uses`, `interface-reference-cycle`, `cyclomatic-complexity`, `cognitive-complexity`). Without it only the
  changed lines count. The severity decides as for every finding: set the one you want to gate on in `drag-lint-lint.json`.
  `circular-uses` is off by default since 2.13, but the gate stays: `team-export` always writes the circles into the bundle, and
  `pr-report --previous` always asks for them. To leave them out, put `circular-uses` under `disabled` there.
- **Fixed findings**: only when `--previous` names the [team-export](team-results) bundle of the base revision. They are the
  findings that bundle holds and the working copy no longer has. A finding that is now accepted with `dl:ok` is not fixed.
- **Status**: `fail` when a new finding has the severity of `--fail-on` or worse, else `pass`. Without `--fail-on` the status
  is always `pass`: the comment is only text.
- **New-code coverage**: only with `--min-new-coverage <pct>` (0 to 100). The share of the changed lines that ran, read from the
  report you imported with [import-coverage](import-coverage) (it must hold line data: `-xml -xmllines`, or a Cobertura report with line
  rows). Only lines the report counts are measured; a changed file the report does not name adds nothing, and when no changed
  line can run the gate passes. The comment gets one line, `New-code coverage: 3 of 4 changed lines ran (75.0%), minimum 80%.`,
  and the status is `fail` when the share is under the limit (3 of 4 is not under 75). Without an imported report with line
  data, or when a changed file is newer than the report, nothing is written and the exit code is 2: import the report again.
- **A hidden first line**, `<!-- drag-lint-pr-report:<project> -->`. The build step looks for it to replace its earlier
  comment instead of adding a new one for every push.

The exit code follows the status: 0 = written, pass; 1 = written, fail; 2 = nothing written (a flag is missing or refused,
no repository, unknown `--base`, an unreadable `--previous`, an output that cannot be written).

## A change that only moves code reports nothing new

Without `--previous`, a finding counts as new when it sits on a changed line, so code that was cut and pasted elsewhere is
listed. With `--previous`, a finding whose [fingerprint](finding-fingerprints) the base bundle already holds is not new:
the fingerprint is made of the rule, the file and the text of the line, not of its number. Pass `--previous` whenever the
build has the base bundle.

## Formats

| `--format` | difference |
|---|---|
| `markdown` (default) | a heading, plain lists |
| `github` | a `> [!CAUTION]` or `> [!NOTE]` block for the status, the fixed findings in a collapsed `<details>` |
| `gitlab` | not a comment: a GitLab Code Quality report (JSON), see [GitLab](#gitlab) |

Every text that comes from the source (messages, file names) is escaped: no tag, link, emphasis or `@name` mention can be
made by a finding message.

## GitLab

`--format gitlab` writes the new findings as a [Code Quality report](https://docs.gitlab.com/ci/testing/code_quality/): a JSON
array with one element per new finding, which a pipeline publishes as the `codequality` report. GitLab itself shows it in the
merge request (a widget and the changes view), so nothing is posted, there is no marker line, no status line and no cap of 20.
The status is the exit code, as for every format. Each element holds:

| field | value |
|---|---|
| `description` | the message of the finding (the rule id when the message is empty) |
| `check_name` | the rule id |
| `fingerprint` | 32 hex digits, the MD5 of the finding's [fingerprint](finding-fingerprints) and its occurrence number in the report; the same finding gives the same value on every run, a moved line does not change it, two findings with one fingerprint get different values |
| `severity` | `critical` for error, `major` for warning, `minor` for info, `info` for hint |
| `location.path` | the file, relative to the project root, with forward slashes |
| `location.lines.begin` | the line |

The text is 7-bit ASCII: other characters are written as `\u` escapes. `--previous` still keeps the findings the base already
holds out of the report; `--min-new-coverage` still decides the exit code, but the report holds no coverage line.

A sample `.gitlab-ci.yml` job for a merge request pipeline. It is an untried sample: it has not been run on a real GitLab yet, and
`<store>` and the project paths are yours to fill in. The format of the report is pinned by a test; the pipeline is not.

```yaml
drag-lint:
  stage: test
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
  variables:
    GIT_DEPTH: "0"
  script:
    - drag-lint index --project App.dproj
    - git fetch origin $CI_MERGE_REQUEST_TARGET_BRANCH_NAME
    - drag-lint pr-report --project App.dproj --base origin/$CI_MERGE_REQUEST_TARGET_BRANCH_NAME --format gitlab --fail-on error --output gl-code-quality-report.json
  artifacts:
    when: always
    reports:
      codequality: gl-code-quality-report.json
```

`when: always` publishes the report also when `--fail-on` fails the job (exit 1). Drop `--fail-on` and the job never fails on
findings: the merge request only shows them. The runner needs `drag-lint` and the project's sources; `GIT_DEPTH: "0"` gives it the
history `--base` is read from.

## In a build

```
drag-lint index --project App.dproj
drag-lint pr-report --project App.dproj --base origin/main --previous <store>\App\<base revision>.zip --format github --min-new-coverage 80 --fail-on warning --output pr-comment.md
```

then post `pr-comment.md` with your platform's tool. For GitHub:

```
gh pr comment <number> --body-file pr-comment.md
gh pr comment <number> --edit-last --body-file pr-comment.md
```

The second line replaces the last comment. The posting step is yours. The `gh` lines are pinned by a test (their text cannot drift
from this page) but they are untested samples: they have not been run against a real pull request yet. A sample pipeline is
marked tried only after it was run once for real.

`--rule`, `--changed-since`, `--baseline`, `--write-baseline` and `--fix` are refused: the comment is made from the whole
result.
