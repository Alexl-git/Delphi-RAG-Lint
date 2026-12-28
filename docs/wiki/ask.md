# ask

Asks one report question -- who writes this field, which tables this routine
touches, what this unit depends on, and the other 24 -- and prints the answer as
text. Reach for it when you want the answer on stdout (an agent, a script, a
terminal) rather than in the IDE: it is the same answer the **drag-lint > Reports**
menu shows in its report window (Copy button), because that menu now runs this verb.

## What it answers

Every question of the chart pipeline, by id:

`butterfly`, `who-calls`, `what-it-calls`, `path`, `effects`, `touches-tables`,
`exception-paths`, `crosses-boundary`, `protocol-trace`, `change-impact`,
`tested-by`, `who-writes`, `who-reads`, `feeds-from`, `lands-where`,
`round-trip`, `class-surface`, `hierarchy`, `wiring`, `implementors`, `event-wiring`,
`lifecycle`, `deps`, `architecture`, `cycles`, `consumers`, `shown-where`.

Each id has a page saying what to select and how to read the chart: `ask-<id>`,
except `round-trip` ([Field-Round-Trip-Report](Field-Round-Trip-Report)) and
`implementors` ([interface-implementors](interface-implementors)).

## Running it from the CLI

```
drag-lint ask <question> --target <T> [--project <P.dproj> | --in <U.pas> | --db <index>]
              [--to <routine B>] [--server-db <idx>] [--sql-db <idx>] [--counterpart-db <idx>]
              [--depth N] [--cap N] [--surface-cap N] [--control <C>] [--mode write|read|both|density|severity|full|data-flow] [--max-rows N] [--since <rev|YYYY-MM-DD>] [--min-support N] [--if-leaves <person>] [--no-names] [--html] [--coverage-db <idx>]
              [--out-root <dir>] [--pairs-file <report-pairs.json>] [--allow-stale] [--plain] [--open] [--resolve-only]
```

| Flag | Meaning |
|---|---|
| `<question>` | The question id (any case; it is matched and lower-cased). `--question <id>` works too. |
| `--target <T>` | What the question is about: a routine, field, form control, type, unit, table or column. Required. A symbol may be written `Save`, `TOrder.Save` or `MyApp.Orders.TOrder.Save`, in any case; see [A name that fits several symbols](#a-name-that-fits-several-symbols). |
| `--project <P.dproj>` | The project whose index answers, resolved with `resolve-dbs --project`. |
| `--in <U.pas>` | Any unit or form of the project; resolved with `resolve-dbs --in`. When several indexes hold the unit, the one `report-pairs.json` pairs is taken; otherwise pass `--project`. |
| `--db <index>` | The project index itself, skipping resolution (never its freshness check). |
| `--to <B>` | Routine B of the `path` question (`--target` is routine A). |
| `--server-db`, `--sql-db` | The SERVER and SQL-script indexes that `round-trip`, `lands-where`, `consumers` and `feeds-from` also read. `round-trip` and `lands-where` need neither for a program that talks to the database itself (2.11). Default: the pair in `report-pairs.json`. |
| `--counterpart-db` | The other side of `crosses-boundary`, `sent-not-handled` and `architecture-delta` (for the last, `--db` is the AFTER index and this the BEFORE index). Default: the pair's other index. |
| `--depth`, `--cap`, `--surface-cap`, `--control`, `--mode` | Passed to the chart, as the question's page describes. |
| `--mode data-flow` | `round-trip` only: draw the [data-flow diagram](round-trip-data-flow) instead of the full chart (`full`, the default). The text answer is the same. |
| `--max-rows N` | Rows printed from the chart (default 80). |
| `--since <rev\|YYYY-MM-DD>` | `change-coupling` and `knowledge-map`: the history read. A revision is exclusive, a date inclusive. Default: the whole history. |
| `--min-support N` | `change-coupling` only: the least number of shared commits a pair needs to be listed (default 2). |
| `--if-leaves <person>`, `--no-names`, `--html` | `knowledge-map` only: the units nobody but this person changed; letters instead of names; the map as one page on stdout. See [ask: knowledge-map](ask-knowledge-map). |
| `--coverage-db <idx>` | `risk` only: the index that holds `import-coverage` and `import-tests` (the test project's), when `--db` is the production project. Routines are matched to the report by file and name. The chart heading names the date of the coverage and the last test result; with no import it shows neither. `tested-by` marks each test with its last result and the date of the import (a fixture with a failure is red); `context` adds one line under the routine with its coverage and the last test result. A number without its date is not shown, and a missing import shows nothing, not 0 %. |
| `--out-root <dir>` | Where the bundle folder (chart, page, trace) is written. Default `%TEMP%\drag-lint-reports`. |
| `--pairs-file <f>` | The pairing file. Default, the same order in the engine and `Ask-Report.ps1` (2.5): `report-pairs.json` in the charts home `DRAGLINT_CHARTS_DIR` names, when set and present; else your own `%APPDATA%\drag-lint\report-pairs.json`; else the repository's `charts\report-pairs.json` (the layout beside the exe). |
| `--allow-stale` | Answer from a stale index anyway, with a note on stderr. |
| `--plain` | Print the plain answer instead of the DocInsight block. |
| `--open` | Open the bundle's `index.html` in the browser. |
| `--json` | stdout is one `drag-lint/ask/1` document: `question`, `target`, `to`, `found`, `exit_code`, `message`, `notes`, `answer` (the lines the text answer prints). Exit 0 answered, exit 1 refused or nothing found (`found` false, `message` says why). A usage or setup error (2) and a stale index (3) print nothing on stdout; stderr says why. |
| `--resolve-only` | Print the indexes it would read (`PROJECT`, `SERVER`, `SQL`, `COUNTERPART` lines) and stop. |

## What comes back

By default, a DocInsight `/// <remarks>` block ready to paste above a
declaration: the report sentence (question, target, date and time, engine
version), the `COMMAND` line that reruns it, then the findings -- anchors read
`(File.pas:line)`, a capped chart says how many rows it left out.

With `--plain`, the plain answer: the sentence, `COMMAND`, `BUNDLE <folder>`,
one `INDEX <db>` line per index read (`(server)` / `(sql)` / `(counterpart)`
after the first), then the text -- the whole trace for `round-trip`, otherwise a
`CHART` line with the counts, `TARGET <name> @File.pas:line` for the chart's own
selection and one `<name> @File.pas:line` row per result.

Exit codes: 0 answered (also without Graphviz: a `NOTE` line then says that only the
picture is missing); 1 the question was refused (the reason is on stderr);
2 setup -- usage, or the indexes could not be resolved (stderr says what to pass
or edit); 3 an index is stale -- stderr names it and prints the incremental
reindex command (`index --project '<p>' --db '<db>'` or `index --all --only <Section>`). It never indexes anything itself. Every refusal line on stderr
starts with `ask-report:`.

## A name that fits several symbols

A short name is used when one symbol has it, and the answer names that symbol in full. When several have it, nothing is
guessed: the question is refused (exit 1) and the candidates are listed with file and line, the first six and the number of
the others:

```
ask-report: Save is ambiguous -- 2 symbols share that name: MyApp.Orders.TOrder.Save at MyApp.Orders.pas:21; MyApp.Stock.TItem.Save at MyApp.Stock.pas:14. Pass a fully qualified name.
```

**Calls that run only sometimes (2.11).** `who-calls`, `what-it-calls` and `path` name the condition of a call that stands in
an `if`, in a `case` arm or behind an early `Exit`: a `CONDITIONAL` line in the text answer (`... @UOrders.pas:74 -- only when
FVerbose, and 1 more, at UOrders.pas:68`), the same words in the picture, and the list `Conditional` in `meta.json`. A routine called
from several places is marked only when every call has a condition. `round-trip` goes further, see
[Round-trip data-flow diagram](round-trip-data-flow).

`--to` of the `path` question works the same way. In RAD Studio the Reports menu shows the candidates as a list and asks
again about the one you pick. Overloads have one qualified name. `who-calls`, `what-it-calls` and `path` (`--target` and
`--to`) refuse the bare name and list them; name one by its parameter types or by its declaration or implementation line:

```
drag-lint ask who-calls --target "MyApp.Orders.TOrder.Save(Integer, string)" --db <index>
drag-lint ask who-calls --target "MyApp.Orders.TOrder.Save()" --db <index>
drag-lint ask who-calls --target MyApp.Orders.TOrder.Save@42 --db <index>      (or @MyApp.Orders.pas:42)
```

stderr then says `ask-report: note -- ... names N routines; this answer is for ... only` (with `--json` also in `notes`).
For `who-calls` the calls the index matched by name alone are counted for the name, over all of them. `butterfly` answers
for the first. "is not in this index" and "symbol not found" mean that no symbol
has the name.

`ask implementors` refuses such a name with exit 1 like every question; the verb [`implementors`](interface-implementors) itself
exits 2. The candidates are the same.

## How it answers

All twenty-seven questions (`touches-tables`, `shown-where`, `deps`,
`class-surface`, `event-wiring`, `tested-by`, `change-impact`, `crosses-boundary`,
`protocol-trace`, `lifecycle`, `effects`, `feeds-from`, `lands-where`,
`consumers`, `exception-paths`, `who-calls`, `what-it-calls`, `butterfly`, `hierarchy`, `wiring`, `implementors`, `path`, `architecture`, `cycles`, `who-writes`, `who-reads`, `round-trip`) are answered inside the engine, from the live
index. `crosses-boundary` takes its counterpart from `--counterpart-db`, else from
the pair in `report-pairs.json`; with neither it draws the one side and says so.

## Examples

```
drag-lint ask who-writes --target Orders.TfrmOrders.FNoRecursion --project C:\Projects\MyApp\CLIENT\MyApp.dproj
drag-lint ask round-trip --target frmOrders.dxDBGrid1FtrsVNum --project C:\Projects\MyApp\CLIENT\MyApp.dproj --plain
drag-lint ask deps --target uPipeSessionBuilder --in C:\Projects\MyApp\SERVER\uPipeSessionBuilder.pas --open
```

## Related

- [compare](compare) -- rerun a saved answer and see what changed.
- [Charts and the IDE](Charts-and-the-IDE) -- the Reports menu, bundles, clickable rows.
