# pr-report: what a pull request brings

`pr-report` writes the text of a pull-request comment: the new findings on the lines the change touched, the findings it
fixed, and a status, pass or fail. It does not post anything. Your build step posts the file with the platform's own command
line or token, so no secret passes through drag-lint and no platform interface has to be followed.

```
drag-lint pr-report --project <X.dproj> --db <db> --base <rev> --output <comment file>
                    [--previous <bundle.zip>] [--format markdown|github] [--fail-on error|warning|info|hint|none]
```

It runs lint-all with the project's own configuration, so the result is what `lint-all` reports. Platforms other than
GitHub (GitLab, Azure DevOps, Bitbucket) are not built yet; `markdown` is plain text for any of them.

## What the comment holds

- **New findings**: open findings on lines changed since `--base`, at most 20, then "and N more". Each line names severity,
  rule, file, line and message. A file the version control tool does not know yet counts as changed.
- **Fixed findings**: only when `--previous` names the [team-export](team-results) bundle of the base revision. They are the
  findings that bundle holds and the working copy no longer has. A finding that is now accepted with `dl:ok` is not fixed.
- **Status**: `fail` when a new finding has the severity of `--fail-on` or worse, else `pass`. Without `--fail-on` the status
  is always `pass`: the comment is only text.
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

Every text that comes from the source (messages, file names) is escaped: no tag, link, emphasis or `@name` mention can be
made by a finding message.

## In a build

```
drag-lint index --project App.dproj
drag-lint pr-report --project App.dproj --base origin/main --previous <store>\App\<base revision>.zip --format github ^
    --fail-on warning --output pr-comment.md
```

then post `pr-comment.md` with your platform's tool (for GitHub, `gh pr comment <number> --body-file pr-comment.md`, or
`gh pr comment <number> --edit-last --body-file pr-comment.md` to replace the last one). The posting step is yours. The `gh` lines are untested
samples: they have not been run against a real pull request yet. A sample pipeline is marked tried only after it was run once
for real.

`--rule`, `--changed-since`, `--baseline`, `--write-baseline` and `--fix` are refused: the comment is made from the whole
result.
