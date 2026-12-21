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
```

## What is asked

Only units of the project itself: the `.dproj`'s `DCCReference` units and main source, or the `.dpr` and its `in`
units. Third-party and library units are never asked. `--sites doubtful` (default) chooses the `call` and
`member-access` references that have a receiver and no symbol, no external target, no receiver type, no receiver type
row, no call edge and no member access in the index. `--sites all` takes every name reference of the project units and exists to measure DelphiLSP, not for daily use. `--sites rules` (2.2) takes the places the typed rules judge, found in each member unit's parse tree: a `FieldByName` / `FindField` in a `with` body, a variable read through an `As<Type>` accessor after being assigned from one (schema rules); the last name of every `with` target, the operand of every `TName(x)` cast and both sides of a `:=` that is not a bare local; the operands, `Format` arguments, `Ord` / `ParamByName` values and `Free` receivers the index cannot type. A site is asked exactly where a rule judges it.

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

Three shipped rules read the sidecar at the sites the index cannot type; nothing changes until 	ypefacts has run, and a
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