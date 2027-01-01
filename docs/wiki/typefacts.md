# typefacts: compiler types for the names the index cannot type (experimental, 2.2)

`typefacts` asks DelphiLSP (the language server of RAD Studio) the static type of the names that drag-lint's index
cannot type -- receivers inside `with` blocks, typecasts, call chains, generic chains, library members when no library
index is loaded -- and keeps the answers in a SIDECAR file beside the index. It is the first half of the typed rules
planned for 2.2 (design: `docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md`): the rules that read the facts
come in later slices. Status experimental: the verb, its counts and the sidecar layout may still change.

```
drag-lint typefacts --project <x.dproj|x.dpr> --db <db>                 # ask the doubtful sites, store the facts
drag-lint typefacts --project <x.dproj> --db <db> --dry-run              # list the sites, start nothing
drag-lint typefacts --project <x.dproj> --db <db> --sites chains            # opt-in: also the chains the index typed but could not bind
drag-lint typefacts --project <x.dproj> --db <db> --sites all --max-sites 2000   # measurement only
drag-lint typefacts --project <x.dproj> --db <db> --sites-file <list.txt>   # ask exactly the listed sites
```

## What is asked

`--sites-file <list.txt>` (2.3) replaces the choice from the index: one `file:line:col` per line (1-based, the path may hold a drive colon), blank lines skipped, repeated lines asked once. It exists so a measurement can ask DelphiLSP exactly the sites a resolver change touched. A line that is not `file:line:col`, names a missing file, a unit inside the project folder that is not a member of the project, a line or column outside the file, or a position with no identifier is refused before DelphiLSP starts (exit 2, the list line and the reason named, no sidecar written). It cannot be combined with `--sites`. A file outside the project folder (a library or third-party source, for example System.Generics.Collections.pas) is asked too: DelphiLSP opens it with the project search path, so a resolver gain in library source can be checked.

Only units of the project itself: the `.dproj`'s `DCCReference` units and main source, or the `.dpr` and its `in`
units. Third-party and library units are never asked. `--sites doubtful` (default) chooses the `call` and
`member-access` references that have a receiver and no symbol, no external target, no receiver type, no receiver type
row, no call edge and no member access in the index. Any receiver type text excludes a site, also the
description the DL resolver keeps for a chain it could not type (`TDictionary.Items[].Next`, `TPair.Value`), and a
call with no receiver (a bare name in a `with` body) is not chosen either: such sites are asked by `--sites all` or a
`--sites-file` list (measured in 2.3: on a 9-call demo the default asked 1 site, none of the 5 the DL
resolver left name-only). No class asks the `GetEnumerator` / `MoveNext` / `Current` references a `for ... in` loop synthesizes at the collection (2.4: there is no identifier there to hover, and `--sites-file` refuses the same positions). `--sites chains` (2.4, opt-in) adds to the doubtful sites the chains the index DID type but could not bind (a receiver type, no symbol, external target, call edge or member access), without `inherited` calls: record and type helper methods, class-of constructors, members of library records (measured on a 600-unit application: +72 sites, 58 new correct answers, 7 wrong `TBytes.Create` answers that the lsp-edges owner screen refuses, see [lsp-edges](lsp-edges)). A `--sites-file` run reports `"sitesClass": "file"` in `--json`. `--sites rules` adds the positions the typed rules read (below):
the last name of every `with` target, of the operand of every `TName(x)` shaped cast and of both sides of a `:=` that is not a
bare local. It also takes the places the typed schema rules judge (2.2): a `FieldByName` / `FindField` in a `with` body and a variable that is read through an `As<Type>` accessor after being assigned from one -- the same collector the rules use, so a site is asked exactly where it is judged (see `nullable-read-as-value`). `--sites all` takes every name reference of the project units and exists to measure DelphiLSP, not for daily use.

Per file: one `textDocument/didOpen`, a `textDocument/hover` per site in line order, a `textDocument/definition` only
when the hover carries no declaration link, then `didClose`. One DelphiLSP per run, started from the project's
`.delphilsp.json` (`--delphi-lsp-config` names another; `--delphi-lsp` / `--delphi-lsp-bits` choose the executable).

## Where the answers go

`<index folder>\<index base>.typefacts.sqlite` (`--facts <file>` names another), table `type_facts`: site file, its
content hash, line, column, name, the hover's declaration line (`signature`), kind, type, owner, member, declaring file
and line and that file's hash, a hash of the `.delphilsp.json` settings, the DelphiLSP identity, and the outcome
(`answered`, `null`, `error`). The index itself is only read: no schema change, no re-parse, and a run of minutes never
holds the lock the indexer and the IDE plugin need.

The run also records, in the sidecar's `meta` table, the `.delphilsp.json` and the DelphiLSP executable it used; a later `lint-all` recomputes their settings hash and identity from those paths (a path that is not on that machine is not held against the facts).

A fact counts only while the site file, the declaring file, the settings and the DelphiLSP executable are unchanged; a
re-run asks again only the sites whose fact is missing, failed or stale. A change in a THIRD unit that re-types an
inherited member is not seen; `--rebuild` empties the sidecar.

## Limits and exit codes

| exit | state | when |
|---|---|---|
| 0 | COMPLETE | every chosen site has a valid fact |
| 2 | NOT CHECKED | no DelphiLSP executable, no `.delphilsp.json` (RAD Studio writes it when the project is opened), DelphiLSP did not start, a bad argument |
| 3 | INCOMPLETE | the `--budget-s` budget (default 300 s) or `--max-sites` stopped the run, a request still failed or timed out after its one retry, or DelphiLSP stopped answering after one restart |

Timeouts: `initialize` 60 s; the first request 30 s (DelphiLSP loads the project); each further request 5 s.
`--timeout-ms` sets every request's limit (a whole number from 1; 0 is refused with exit code 2). `--budget-s` takes the same numbers. Three timeouts in a row, or a DelphiLSP that ended, restart it once.
`--in-flight N` sends N hovers at once; DelphiLSP 13 answers all but the newest with `Request removed`, so the default 1
is the only useful value today.

Retry: a hover that fails -- an error reply (DelphiLSP 13.2 answers the session's first hover `-32800 Request removed`
while it loads the project, and now and then a hover `Server not responding`) or a timeout -- is asked once more after
the rest of its file (`retried=`). A site that still times out is listed as unasked (below); one that still fails otherwise counts as `error` and stderr names it:
`typefacts: not answered (asked twice): <file>(<line>,<col>) <name>: <reason>` (at most 20 lines, then a count).

Sites are asked file by file: every site of a unit goes into one open/close of that unit, files in the order of their first
site (so the doubtful sites come first), and a position listed twice is asked once. A large project's `--sites rules`
selection can exceed one budget: a run cut short by `--budget-s`, `--max-sites` or a lost DelphiLSP writes the sites it did
not ask to `<facts base>.unasked.txt` beside the sidecar, one `file:line:col` per line in asking order, and names it on
stderr and in the JSON (`unaskedFile`). The list is a `--sites-file`; a plain re-run also asks them (answered sites are
kept), and a run that leaves no site unasked removes the list. Under `--sites-file` the JSON `sitesClass` is `file`.
A hover DelphiLSP does not answer within `--timeout-ms`, asked twice, is not an answered site (2.5): the JSON counts it as `timedOut` and `unasked`, it is listed in the unasked list and stores no fact; re-run the list with a longer `--timeout-ms`.

Output: one line `typefacts: <STATE> sites= asked= answered= null= error= skipped= cached= stale= unasked=` and one line
with the sidecar path, definition requests, restarts, retried sites and milliseconds; `--json` writes the same as one object.

Machines without RAD Studio get NOT CHECKED, never a silent "nothing found". DelphiLSP 13 may print an access violation
on its own stderr at shutdown after a long session; the answers already stored are kept.

## Typed rules that read the facts (2.2, opt-in)

The typed rules (the full list, the sites each one asks and what a fact adds are on the page [typed-rules](typed-rules)) read
this sidecar. Nothing changes until `typefacts` has run; a rule is silent where a fact is missing, stale (the site file or the
declaring file changed since the answer), a null or error answer, or has no type. `lint-all` says how much of the sidecar the
schema rules could use in one stderr line (`typed rules: N facts, S stale, M sites without a fact`). Community Edition: untested
(owner question Q4). Default on or off (Q6): opt-in by running `typefacts`.