# typefacts: compiler types for the names the index cannot type (experimental, 2.2)

`typefacts` asks DelphiLSP (the language server of RAD Studio) the static type of the names that drag-lint's index
cannot type -- receivers inside `with` blocks, typecasts, call chains, generic chains, library members when no library
index is loaded -- and keeps the answers in a SIDECAR file beside the index. It is the first half of the typed rules
planned for 2.2 (design: `docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md`): the rules that read the facts
come in later slices. Status experimental: the verb, its counts and the sidecar layout may still change.

```
drag-lint typefacts --project <x.dproj|x.dpr> --db <db>                 # ask the doubtful sites, store the facts
drag-lint typefacts --project <x.dproj> --db <db> --dry-run              # list the sites, start nothing
drag-lint typefacts --project <x.dproj> --db <db> --sites all --max-sites 2000   # measurement only
drag-lint typefacts --project <x.dproj> --db <db> --sites-file <list.txt>   # ask exactly the listed sites
```

## What is asked

`--sites-file <list.txt>` (2.3) replaces the choice from the index: one `file:line:col` per line (1-based, the path may hold a drive colon), blank lines skipped, repeated lines asked once. It exists so a measurement can ask DelphiLSP exactly the sites a resolver change touched. A line that is not `file:line:col`, names a missing file, a unit inside the project folder that is not a member of the project, a line or column outside the file, or a position with no identifier is refused before DelphiLSP starts (exit 2, the list line and the reason named, no sidecar written). It cannot be combined with `--sites`. A file outside the project folder (a library or third-party source, for example System.Generics.Collections.pas) is asked too: DelphiLSP opens it with the project search path, so a resolver gain in library source can be checked.

Only units of the project itself: the `.dproj`'s `DCCReference` units and main source, or the `.dpr` and its `in`
units. Third-party and library units are never asked. `--sites doubtful` (default) chooses the `call` and
`member-access` references that have a receiver and no symbol, no external target, no receiver type, no receiver type
row, no call edge and no member access in the index. `--sites rules` adds the positions the typed rules read (below):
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
| 3 | INCOMPLETE | the `--budget-s` budget (default 300 s) or `--max-sites` stopped the run, a request failed or timed out, or DelphiLSP stopped answering after one restart |

Timeouts: `initialize` 60 s; the first request 30 s (DelphiLSP loads the project); each further request 5 s.
`--timeout-ms` sets every request's limit. Three timeouts in a row, or a DelphiLSP that ended, restart it once.
`--in-flight N` sends N hovers at once; DelphiLSP 13 answers all but the newest with `Request removed`, so the default 1
is the only useful value today.

Output: one line `typefacts: <STATE> sites= asked= answered= null= error= skipped= cached= stale= unasked=` and one line
with the sidecar path, definition requests, restarts and milliseconds; `--json` writes the same as one object.

Machines without RAD Studio get NOT CHECKED, never a silent "nothing found". DelphiLSP 13 may print an access violation
on its own stderr at shutdown after a long session; the answers already stored are kept.

## Typed rules that read the facts (2.2, opt-in)

Three shipped rules read the sidecar at the sites the index cannot type; nothing changes until `typefacts` has run, and a
rule is silent where a fact is missing, stale (the site file or the declaring file changed since the answer), a null or
error answer, or has no type:

| rule | what a fact adds |
|---|---|
| `with-hides-outer-symbol` | the type of a `with` target the index cannot type (`with Holder.Item do`), so the member surface of that type can be compared with the enclosing scope |
| `unsafe-typecast-without-is` (OFF by default) | the static type of a cast operand the index cannot type (`TSub(Holder.Item)`), so an unguarded narrowing to a descendant is reported |
| `assignment-narrows` | the type of an Int64 property / field / variable the index cannot bind, read into an Integer; a function is never taken (DelphiLSP does not say whether it is overloaded) |

The type named by a fact must still resolve to a class in the project or library index. R10 of the design (`RegisterType<TImpl>.Implements<IFoo>` with a class that does not implement `IFoo`) needs no DelphiLSP: the shipped
`di-impl-not-implementing` already types the generic chain from the index. A fact is not re-checked against the settings
hash or the DelphiLSP identity when a rule reads it (those need DelphiLSP's own settings file); run `typefacts` again after a
configuration change. Community Edition: untested (owner question Q4). Default on or off (Q6): opt-in by running `typefacts`.
## Measured defaults (a 593-file CLIENT project, DelphiLSP 13, one request in flight)

| run | sites asked | wall | answered | null | error |
|---|---|---|---|---|---|
| `--sites doubtful` (all 390) | 390 | 40 s | 343 | 47 | 0 |
| `--sites all --max-sites 2000` (of 272,673) | 2,000 | 228 s | 1,987 | 13 | 0 |

About 17 s of cold start (the project loads on the first hover), then roughly 60 ms per site; the whole run is 100 to 115 ms
per site including the cold start. So the defaults hold with margin: the 30 s first-request limit is about 1.8 times the
cold start, the 5 s limit is far above a warm answer, and the 300 s budget covers all doubtful sites 7 times over or about
2,600 `--sites all` sites. `--sites all` over a whole project (hours) always needs `--max-sites`. Null answers by kind of site
(lexical sort of the asked sites: a cast before the member, a generic `<...>` after it, inside a `with` block, plain):
cast 0 of 23, generic 1 of 58, with 0 of 160, plain 53 of 2,137. A `null` is DelphiLSP having no declaration to show for the
site, counted and kept as `null`; it is not an error and does not make a run INCOMPLETE.
`--timeout-ms` below the cold start (tried 50 to 500 ms) makes every run INCOMPLETE after the one restart, because it also
limits the first request; leave it unset.
