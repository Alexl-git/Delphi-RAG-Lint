# compare

Reruns a saved or pasted report against the current index and shows what changed:
before, delta, after. Reach for it when a DocInsight report in a unit, a tester
sheet or a chart may have gone stale and you want to know whether it is still
true -- without rereading it by eye.

## What it answers

"Is this report still true?" A report that `drag-lint ask` (plain or DocInsight) produced carries the exact question that made it on a
`COMMAND` line. `compare` reads that line, asks the same question again through the
current engine and diffs the two answers: a report by its normalised text, a forms
CSV by row, a chart by its nodes and edges.

## Running it from the CLI

```
drag-lint compare --old <report.txt|forms.csv|bundle dir> [--command "<id> --target T --project P ..."] [--project <P.dproj>]
                  [--new <same kind>] [--old-db <old.sqlite>] [--auto] [--save] [--snapshot-dir <dir>]
                  [--format text|json|html] [--output <file>] [--open]
drag-lint compare --in <U.pas> --line <L> [--update-doc]
drag-lint compare --show <report|csv|bundle> [--output <f.html>] [--open]
drag-lint compare --question <id> --target <T> --project <P.dproj> --save [--auto]
```

| Flag | Meaning |
|---|---|
| `--old <f>` | The old side: a saved plain report, a forms CSV, a `.dot` chart or a bundle folder (the folder holding `graph.dot` / `graph.svg`). |
| `--new <f>` | With `--old`: compare two saved outputs. Nothing is rerun. |
| `--command "<id> ..."` | The question to rerun, in the `COMMAND` line syntax without the word `COMMAND`. Needed when the old report has no `COMMAND` line; when both exist and differ, a warning names every differing argument and this one wins. |
| `--question <id> --target <T>` | Builds the command for you (`<id> --target "<T>" --project "<P>"`). |
| `--project <P.dproj>` | Replaces or adds `--project` on the command that is run. |
| `--in <U.pas> --line <L>` | The old side is the `/// <remarks>` block around line `L` of the unit (S1). |
| `--update-doc` | With `--in/--line`: rewrite that block with the new answer in DocInsight form. Only that block changes. |
| `--old-db <old.sqlite>` | The old side is the same question answered from an old copy of the index (S4). The old copy is allowed to be stale. |
| `--auto` | The old side is the newest auto snapshot of this question (S3). |
| `--save` | Keep the new answer as a snapshot. With `--auto` it goes into `auto\`. Without any old side it just takes the snapshot. |
| `--snapshot-dir <dir>` | Where snapshots live; default is described below. |
| `--show <f>` | Render one report, CSV or bundle as the HTML page, no rerun. Takes no other source. |
| `--format text\|json\|html` | Output format (default `text`); `--open` alone means `html`. |
| `--output <file>` | Write there instead of stdout (HTML always goes to a file). |
| `--open` | Open the HTML page in the default browser. |
| `--db <file>` | Pin the index the new run reads. A question that also reads the SERVER or SQL-script index (`round-trip`, `lands-where`, `consumers`, `feeds-from`) pairs it from `report-pairs.json`, exactly as `ask` does; no pair is exit 2 with its message. |

Exactly one old side may be named: `--old`, `--in`, `--old-db` or `--auto`.

## The report header (contract)

The first two lines of a plain answer are:

```
Who writes this field (drag-lint report who-writes) for OPERAT.NAME, asked on 2026-10-10 14:32, engine 1.27.0.
COMMAND who-writes --target "OPERAT.NAME" --project "C:\Projects\MyApp\CLIENT\MyApp.dproj" --depth 3
```

`COMMAND <id> [--target "v"] [--to "v"] (--project "v" | --in "v") [--depth n] [--cap n] [--surface-cap n] [--control "v"] [--mode v] [--max-rows n] [--since v] [--min-support n]` lists only the arguments the
caller gave explicitly, in that fixed order. In a unit the same two lines appear as
`///` comment lines (the `COMMAND` line XML-escaped and never wrapped). A report
without them is a legacy report: it parses with an empty time, engine and command,
and `compare` warns "The original command is unknown -- this may not be the same
question." unless you pass `--command`.

"Same question" means: the ids are equal, both commands name the same arguments, and
a value that reads as an integer compares as a number, anything else compares
ignoring case. Order and quoting never matter. `--depth 3` against no `--depth` is a
difference; it is named in a warning, never a refusal.

## Snapshots saved before 1.56

A report or snapshot saved by 1.55 or earlier names its flags the PowerShell way
(`COMMAND who-writes -Target "T" -Cap 20`; "... not shown (-Cap 20; raise -Cap to see them)").
`compare` reads both styles, and `--command` takes either one: `"<id> --target T --project P"`
(1.56) or `"<id> -Target T -Project P"` (1.55 and earlier). The same question in two styles
is not a "command differs" warning, and a line whose only change is the spelling of a flag
(`-Cap` / `--cap`, `-MaxRows` / `--max-rows`, `-SurfaceCap` / `--surface-cap`) is an unchanged
line. The lines are still SHOWN as each file holds them. A forms CSV (`.csv`) and a chart
(`.dot` / bundle folder) name no flag: old and new snapshots are one format. They carry no
`COMMAND`, so a rerun needs `--command` (either style) and prints "The original command is
unknown -- this may not be the same question." A warning about a differing argument now names
the flag: "--depth: 3 vs 5" (was "Depth: 3 vs 5"). To rewrite the `COMMAND` line of saved
reports to the 1.56 style, see `migrate-reports` (optional).

## What the diff ignores

Step numbers, `:line` anchors, the header's date and engine, the `BUNDLE`, `INDEX`,
`AS OF` and `REGENERATE` lines, wrapping, trailing spaces, and line-end style (CRLF,
LF or CR, with or without a UTF-8 BOM). A report saved by a foreign editor therefore
does not differ from an identical CRLF copy.

## The old sides

1. **A file** (`--old`): report, forms CSV, `.dot` or a bundle folder.
2. **The remarks block at the caret** (`--in/--line`, S1): only that block is the old
   side, and only that block is rewritten by `--update-doc`; a unit with two blocks
   keeps the other untouched. A block that is not a drag-lint report is refused.
3. **The newest auto snapshot** (`--auto`, S3): the snapshot's own `COMMAND` counts as
   the old one; the command you give only locates the snapshot.
4. **An old index** (`--old-db`, S4): the question is answered from that copy with
   `-AllowStale`, then again from the current index.
5. **Two files** (`--old` with `--new`): nothing is rerun, so `--save` is refused.

The new run NEVER accepts a stale index. If the index is stale you get exit `3` and no
diff, because comparing against a stale answer is how a report is declared true when
it is not.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | No differences. |
| 1 | Differences found. |
| 2 | Usage or setup error (no old side, no `COMMAND`, unreadable file, mixed formats, a chart that parses as empty, the producer failed, or any unexpected error inside the verb). |
| 3 | The index of the new run is stale. |

On 2 and 3 `ERROR: <message>` goes to stderr first and, with `--format json`, the JSON
document is still written to stdout, so a machine caller always gets the envelope. An
unexpected error inside the verb is reported as `ERROR: <class>: <message>` with exit 2
(never 3, which means only "stale index"), and its envelope goes to stdout even when
`--output` was given, since writing `--output` may be what failed.

## Output formats

* **text** -- `WARNING:` lines, the OLD and NEW header lines, a `--- before / +++ after`
  summary, the delta in unified form (`=` unchanged, `-` removed, `+` added) and
  `result: ... (exit N)`. For a chart, four lists: nodes and edges added and removed.
* **json** -- one line, schema `compare/1`. Every key is always present.
* **html** -- a self-contained page (no script, no external resource) that follows the
  light or dark setting of the browser. Its `Content-Security-Policy` meta allows inline
  styles and `data:` images only. A chart is an image in the page, with its links over it (the same for `--show`; see Known limits).
  It is shown with the added nodes and
  edges marked, and the old chart in a collapsed section with the removed ones faded.
  Written to `--output`, else
  `%TEMP%\drag-lint-reports\compare-<question>-<target>-<yyyymmdd-hhmm>.html`; the path
  is printed.

## Snapshots and `drag-lint-reports\` + `auto\`

A snapshot is a plain report (`.txt`), a forms CSV (`.csv`) or a chart's DOT text
(`.dot`) kept so a later run has an old side. The folder is the project's
`reportsDir` from `_D-RAG\drag-lint-project.json`, else `drag-lint-reports` beside
the project. Commit the folder; ignore `auto\` -- automatic snapshots are kept per
question and target, newest 20, and are a local convenience, not a record.

`--save --auto` before any auto snapshot exists simply takes the first one.

## Known limits

* A very long unbroken token in a report is cut for the HTML view; the diff still sees it.
* In a chart, edges are identified by their endpoint titles, so two different edges
  between the same pair of nodes count as one.
* The new answer is produced in-process by the engine.
* A forms CSV is compared only as two saved files (`--old a.csv --new b.csv`): no
  question reruns into a CSV, so `--old a.csv` alone has nothing to compare it with.
* `--save --open` is refused: `--save` with no old side only takes a snapshot, and a
  snapshot alone cannot render a page.
* A `COMMAND` line recorded from a `-DbPath` run carries no `--project` or `--in`, so its
  rerun needs `--project <P.dproj>` or `--db <index>` on the compare command line.
* A chart DOT is read in the emitters' dialect (one node statement per box with an HTML
  label; bare or double-quoted ids). A non-blank DOT that yields no node and no edge is
  refused (exit 2, "parsed as empty") rather than compared as "no differences".
* Security: a `graph.svg` is untrusted (it may come from a committed snapshot). The page never contains the file itself, only an image of it, and in
  an image a browser runs no script, follows no link and sends no form. The links, tooltips and names of the boxes lie over the image; they are
  written anew, and only links to a source line (`draglint:`) and within the page are taken over. When the file holds something that no chart of
  drag-lint has (`<script>`, `<foreignObject>`, `<style>`, an `on*` attribute, another link, ...), somebody changed it: then the page shows the image
  without links and the line `chart shown without links: the SVG contains content that no drag-lint chart has (<reason>)`. Text and JSON output carry
  the same line as a warning. Before 2.14 such a chart was left out.

## Determinism (N5) status

N5: the same question asked twice on the same index must compare empty; a non-empty diff is a defect in the report, not in Compare. Measured 2026-10-11 by the since-retired `Test-Parity.ps1 -Mode Determinism` (removed v168) on the frozen clones: **26/26 deterministic**. `architecture` failed the first run (zones of equal size were ordered by per-process hashtable key order) and was fixed by an ordering-only tie-break in `Emit-Architecture.ps1` (commit b2da70e9). Seconds are the PowerShell producer's wall time per run.

| question | run 1 s | run 2 s | N5 |
|---|---|---|---|
| butterfly | 4.4 | 3.6 | PASS |
| deps | 3.6 | 4.1 | PASS |
| who-calls | 4 | 3.2 | PASS |
| what-it-calls | 3.7 | 3.1 | PASS |
| who-writes | 4.7 | 5 | PASS |
| who-reads | 3.5 | 4.1 | PASS |
| hierarchy | 4 | 3.2 | PASS |
| class-surface | 4.1 | 4.4 | PASS |
| event-wiring | 4.6 | 4.3 | PASS |
| touches-tables | 3.8 | 3.6 | PASS |
| lifecycle | 4.3 | 4 | PASS |
| cycles | 3.3 | 3.7 | PASS |
| wiring | 3.9 | 4.1 | PASS |
| effects | 3.6 | 2.9 | PASS |
| architecture | 6.8 | 6.5 | FAIL, fixed b2da70e9; re-run 7.9 / 6.1 PASS (x3) |
| protocol-trace | 4.6 | 4.3 | PASS |
| crosses-boundary | 5 | 5.1 | PASS |
| shown-where | 3.3 | 3.5 | PASS |
| change-impact | 5.4 | 4.7 | PASS |
| tested-by | 3.9 | 3.8 | PASS |
| exception-paths | 10.2 | 10.8 | PASS |
| consumers | 12.9 | 12.2 | PASS |
| feeds-from | 111.5 | 112.8 | PASS |
| lands-where | 119 | 116.3 | PASS |
| round-trip | 61.9 | 58.7 | PASS |
| path | 4.3 | 4.6 | PASS |
