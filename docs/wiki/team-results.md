# Team results: shared pages without a server

Two commands answer "is the project getting better, and since when?" for a whole team. `team-export` writes the result of
one revision as a small zip into a shared folder. `team-site` makes plain HTML pages from that folder. There is no server,
no account and no connection to the outside.

```
drag-lint team-export --project <X.dproj> --db <db> --output <store folder>
drag-lint team-site   --store <store folder> --output <html folder>
```

Run `team-export` after the index step of your build, then `team-site`. Several build machines can write into one store.

## What the pages show

- **Project results** (`index.html`): every project with its open findings, what is new and fixed, and a small trend.
- **One page per project and branch**: the trend by severity, the findings that are new or fixed since the previous revision
  (the first 50 of each), the rules and units with the most findings, size, coverage, and a table of every revision.

**Accepted** counts the findings a `dl:ok` marker or an ignore directive accepts. Accepting an open finding is neither a new
nor a fixed one; the page says how many were accepted.

A finding is the same one while its rule, file and line text stay the same ([finding fingerprints](finding-fingerprints)). An
edited line therefore counts as one fixed and one new finding, and so does a renamed file.

## When a trend breaks

Two revisions are compared only when they were checked alike. A dashed, numbered line cuts the trend, and the reason stands
below it, when one of these differs: the engine version, the set of rules, the lint configuration (white space does not
count), or whether a library index was there. Nothing counts as new or fixed across such a line, so a new rule does not look
like worse code.

## What is in a bundle

`<store>\<project>\<revision>.zip`; with `--branch` the name is `<revision>~<branch>.zip`.

| file | content |
|---|---|
| `bundle.json` | project, revision, branch, commit time, engine version, digests of the rule set and the configuration |
| `findings.jsonl` | one finding per line: rule, severity, relative path, line, message, fingerprint, state (`open`, `ok-marker`). The circles of units (`circular-uses`) are always among them, although the rule is off by default: [pr-report](pr-report) compares them |
| `metrics.jsonl` | the line `metrics --save` writes, with relative paths |
| `coverage.json` | line and routine totals, when [import-coverage](import-coverage) ran after the last index run |

The same revision exported from two checkouts gives the same content. A second export of a revision replaces the first one
in one step, so a reader never sees half a file.

### What is not in it

No source text, no full path, no machine name and no user name. Paths are relative to the repository; a file outside it
shows as `(outside)/<file name>`; full paths in messages are cut. Two things are yours to decide:

- Messages can quote names and literals of the source. `--no-messages` leaves them out.
- The commit author is written only with `--author`.

A branch or project name is written as you give it. `team-export` never reads the branch by itself.

## team-export

| Flag | Meaning |
|---|---|
| `--project <X.dproj>`, `--db <db>` | the project and its index, as for `lint-all` |
| `--output <folder>` | the store; made when it does not exist |
| `--revision <rev>` | a git or hg revision; default: the one checked out. Any text works together with `--commit-time` |
| `--commit-time <time>` | ISO 8601; default: asked of git or hg. Needed without version control |
| `--branch <name>` | keeps the trend of each branch apart |
| `--name <project>` | the name on the pages; default: the project file's |
| `--author` | writes the commit author into the bundle |
| `--no-messages` | leaves the messages out |

It is a `lint-all` run: the project's own configuration applies, and `--config`, `--profile`, `--enable`, `--disable`,
`--rules-dir`, `--library-db` and `--target-compiler` work as there. A flag that narrows the result (`--rule`,
`--changed-since`, `--baseline`) or changes files (`--fix`) is refused. The time budget per rule is off, because a rule
skipped on a slow machine would look like fixed findings.

The findings are those of the files on disk. When tracked files differ from the revision, a note says so and the page shows
"+ local changes".

Exit 0 = written; 1 = the store or the index failed; 2 = usage, or no revision or commit time.

## team-site

`--output` must be new, empty or an earlier result of `team-site`: files of something else are never touched. Only changed
pages are written, and the page of a project that left the store is removed. The same bundles give the same pages, byte for
byte. A bundle that cannot be read is named on the first page and on stderr; the others are shown.

Exit 0 = written; 1 = no store, or nothing readable in it; 2 = usage, or `--output` holds other files; 3 = unknown flag.

To forget an old revision, delete its zip and run `team-site` again.
