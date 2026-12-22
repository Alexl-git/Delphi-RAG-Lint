# lsp-stats: where DL and DelphiLSP disagree (experimental, 2.2)

`lsp-stats` compares what the index knows with what DelphiLSP (the compiler's language server) said, using the answers
`typefacts` already stored in the sidecar beside the index. It never starts DelphiLSP and never calls a model: the same
index and the same sidecar always give the same report.

```
drag-lint lsp-stats --db <db>                       # the report; records the counts in the index
drag-lint lsp-stats --db <db> --json                # the same as one JSON object
drag-lint lsp-stats --db <db> --trend               # the stored counts per DL version
drag-lint lsp-stats --db <db> --no-record           # report only, write nothing
drag-lint lsp-stats --db <db> --library-db <lib>   # library-bound sites agree when the library declares them (2.3)
```

## What it reports

Every fact whose site file and declaration file still have the hash they were asked with is compared with the index at
the site (the `call` / `member-access` refs at that line and column):

| class | meaning |
|---|---|
| **agree** | DL bound the site (`refs.symbol_id` or a DL call edge) to the declaration DelphiLSP names (same file and line) |
| **gap** | DL bound nothing, DelphiLSP resolved it. Counted per site kind, with the first 3 examples (`--examples <n>`) as `file:line:col` |
| **conflict** | DL bound the site to a declaration other than DelphiLSP's: both answers are listed (`--limit <n>`, default 50, caps the listed rows, not the count) |
| stale / no-site | the fact's files changed, or the index has no call ref at that position: ignored, counted |

Library-bound sites (2.3 LSPSTATS2): a site DL stored as a compiler intrinsic (`System.Exit`, `Inc`) or a namespace segment of a dotted unit name (`refs.external_kind` `intrinsic` / `namespace`) has no declaration the index could hold; it counts as **agree**, not as a gap (on the CLIENT sample 99 of 493 "intrinsic" gaps were these). With `--library-db <db>` (repeatable) a site bound to a library routine NAME (`refs.external_target`, no kind) also agrees when a library declares that name in the file and line (or implementation span) DelphiLSP names. A value-kind target or a name no library declares stays a gap. The library is only read.

lsp edges (`call_edges.resolved_by = 'lsp'`) are not DL answers: they are ignored on the DL side, so the report does not
shrink after `index` bound the gaps from the same facts.

Gap kinds (a lexical class of the source line, for grouping; not a type judgement; checked in this order):
`generic` (the name or its receiver carries type arguments), `cast` (receiver `T(x)` or `(x as T)`), `intrinsic`
(compiler routine such as `Inc`, no receiver), `with` (no receiver inside a `with` block), `inline-var` (receiver
declared by an inline `var`), `chain` (receiver is a call result or a dotted path), `other`.

```
lsp-stats: facts=2000 used=1987 stale=0 no-site=0 agree=.. gaps=.. conflicts=..
gaps by kind (DL bound nothing, DelphiLSP resolved):
  generic     42
    C:\proj\Blueprint4.pas:1092:17  Add  -> TArrayHelper.Add<T> (C:\proj\ArrayHelper.pas:215)
conflicts (DL and DelphiLSP name different targets): 1, showing 1
  C:\proj\Unit1.pas:21:5  Bar
    DL : FooDecl.TFoo.Bar (C:\proj\FooDecl.pas:6)
    LSP: TQux.Bar (C:\proj\FooDecl.pas:12)
```

When nothing disagrees the report is the counts line followed by `-- no disagreements`.

## The trend

A report run stores its counts in the table `lsp_stats_trend` of the index DB (created on first use, written by this
verb only, never by the indexer): one row per project (the DB's base name) and DL version (`--dl-version <label>`,
default the engine's version; a second run with the same label replaces the row). `--trend` lists the rows in the order they were recorded (run time, then insertion; the label is shown as is, never sorted),
with the change in gaps and conflicts against the row before, so each release shows whether DL closed
gaps. `index --rebuild` recreates the DB and drops the table; run `lsp-stats` again after it.

The facts are what they were when asked: compare two versions with the same sidecar (`--facts <file>`), otherwise a
changed sample reads as a changed engine.

## The MCP tool

`lsp_stats` (2.3) is the read-only form: it runs `lsp-stats --no-record --json` (arguments `facts`, `examples`, `trend`, `db`) and returns the report, so a client can read it without
writing the trend row. It cannot turn recording on; record from the command line. A missing sidecar is refused with `-32602`.

## Exit codes

0 report (or trend) written, also when it lists disagreements; 2 NOT CHECKED: no DB, no sidecar (run `typefacts`
first), a sidecar of another schema version, a bad flag.