# query find-callers

Lists callers of a routine by name, with an option to restrict results to
precise, resolved callers. Reach for it to see who calls a given routine
across the index -- and, with `--resolved`, who reads or writes a property or
field and who reads an enum value.

## Running it from the CLI

```
drag-lint query find-callers --name <callee-name> [--context N] [--resolved] [--db ...] [--json]
```

`--name` is the callee to look up -- the **bare member name**. `--name
TFoo.Bar` silently returns 0 rows; `--name Bar` returns the call sites.
`--context N` adds N lines of surrounding source.

Several `--db` give ONE answer: `--json` is a single array holding every
database's rows, and the text form ends with one `N caller(s)` total.

Strings that name a form component (`FindComponent('PageOne')`) are listed after the code rows (2.13): see
[components named in a string](component-names).

## Address sites

A routine can be named without being called: `P := Handler`, `Q := @Handler`, `R.Attach(Handler)`. Such a site takes the
routine's address. Since 2.6 the plain form marks it, and the total says how many rows it is about:

```
uSites.pas:27:7  Handler  [address]
uSites.pas:29:3  Handler
2 caller(s) (2 exact), address sites, not calls: 1
```

In `--json` the row carries `"edge": "address"`, before `resolution`; a call has no `edge` key. `--resolved` prints
`[callback]  [address]`, and the MCP tool `find_callers` shows the same.

`--calls-only` (2.6) lists calls only, in both forms: address sites, `.dfm` event and component bindings and, under
`--resolved`, every `[callback]` row are left out. A field's reads and writes are not address sites and stay in the
plain form. `--receiver-type` lists call sites only, with or without the flag. A routine whose address is taken and
that is never called then answers `0 caller(s)` (exit 1). The MCP tool `find_callers` has no such switch.

A function named as a whole argument (`Add(NextValue)`) can be either. When the called routine has an overload that takes
exactly the function's result -- the same type, or a class it descends from -- the site is a call, as the compiler
binds it. When every value overload would need a conversion (`Integer` to `Int64`, `Double` or `Variant`) or another
number of arguments, and an overload takes a procedural type, the site is an address.
## Plain vs `--resolved`

Without `--resolved` the answer is every site whose NAME matches -- complete,
but a same-named routine elsewhere is listed too. `--resolved` answers from
what the resolver bound, grouped by target:

| You name | `--resolved` lists | Tag |
|---|---|---|
| a routine | its resolved call sites (`call_edges`) | `certain` or `ambiguous`; `[callback]  [address]` where its address is taken |
| a property or field | every bound access (`member_accesses`) | `[certain, read]` / `[certain, write]` |
| an **enum value** | every bound READ, bare (`cmdDelta`) or qualified (`TCommandID.cmdDelta`) -- one row per site | `[certain, read]` |

A write through `Self` (`Self.FFlag := False`) is listed as `[certain, write]` on
an index parsed with extractor 1.20.0-alpha or later -- earlier it was indexed as
a READ -- and it always names the field, even when a local of the same name is
in scope.

The enum-value rows need an index resolved at resolver 1.6.0-alpha or later;
an older index answers 0 until `index --all --resolve-only` has run. A read the
resolver DECLINED (two visible candidates, or a same-named local, constant or
member in scope) is not listed, so an absent caller means "not bound with
certainty", never "not present".

**Which line a row names.** Every `--resolved` row -- call, property/field
access, enum-value read, parenless call, callback -- names the CALL SITE: the
text form prints `(<file>:<site line>)` and the JSON `line` key is the same
number. The caller routine's own declaration line is a separate JSON key,
`caller_line`, omitted when the enclosing routine is unknown (a unit-level
reference). Key order: `caller_qname, file, confidence, target_qname, line,
caller_line, mode, resolution`. Before 2026-09-23 the JSON `line` on every row except a
callback was the caller's DECLARATION line, and the text form printed no line
for those rows.

**`resolution` -- how sure each row is (XERJ item 3).** Every `--json` row of
`find-callers` (both forms), `find-callees` and `usages`, and the `context`
bundle, carries a derived `resolution`, always the LAST key: `exact` (a certain
call edge, or a reference the resolver bound), `ambiguous` (an ambiguous edge,
e.g. overloads), `external` (the callee lives in a library DB, via
`refs.external_target`), `name-only` (no edge and no external target: the row
matched by NAME alone, e.g. a `--resolved` callback reach, or a call on a
receiver the index cannot type). Nothing is stored for it; it is read from
`call_edges` and `refs`. Text output ends `N callers (9 exact, 1 ambiguous, 2
name-only)` and marks non-exact rows `[name-only]` / `[ambiguous]`. `context`
JSON gains a `caller_resolution` count object. Guard
`DLTester DLT.T4cs5.ResolutionKind`. Since 1.51.1 a site inside
an include that several units include is `exact` when every host binds it, also
when the hosts bind different declarations (`ref_host_bindings`, see
[[inc-indexing]]); `--resolved` lists it under each of them.

**One known wrong-bind risk, on BARE enum reads only.** Inside a `with`
whose target the index cannot type (since resolver 1.8.0-alpha the `with` scope
is modelled, and wherever the target types a with member wins), a bare name can
bind to an enum value the compiler would not have chosen. Verify such a binding
against the declaration. A bare read of a `{$SCOPEDENUMS ON}` value is never
bound to the value since resolver E14 (1.36.0); lint rule `enum-bare-read-scoped`
reports it -- a warning when the name binds to another symbol and the types say
the enum may be meant, a hint when unbound.
Qualified reads (`TEnum.Value`) are unaffected.

## One question over several projects (`--group`, 2.8)

A question does not end at the border of one project: a unit is compiled into the client, the server and a tool, and
all of them call the RTL. `--group` puts one question to all their indexes and to the platform library.

```
drag-lint query find-callers --qname uShared.Ping --group app
drag-lint query find-callers --qname System.SysUtils.Format --group all
drag-lint query find-callers --in client\uMain.pas --line 9 --col 4 --group MyApp.groupproj
```

| `--group` | The projects |
|---|---|
| a name | a group written in the manifest `drag-lint.json`: `"indexes": {"groups": {"app": ["Client", "Server"]}}`; the names are those of its `sections` |
| `x.groupproj` | the projects of that file |
| `all` | every project section of the manifest |

- **A symbol is the same one** when its full name, signature and source file are the same. Two programs that each have
  a `uMain.Run` in a file of their own give two answers, each with its own callers. A bare `--name` asks about every
  symbol of the projects with that name.
- **A caller that two indexes hold counts once**, and its row names both.
- **A library routine** is answered with its declaration and the callers in every project. The library's own calls are
  not listed. The overloads of a library routine are one answer, because a project index keeps the library name without
  the overload; the answer says how many there are.
- **By place** (`--in`, `--line`, `--col`): on a call it finds the declaration, also in a library; on a declaration it
  finds the callers.
- **What is missing is said.** An index that was never built, has files changed since, comes from an older engine, or
  was built without the library (then it cannot say who calls a library) has its own line with the command that repairs
  it. The answer ends with `INCOMPLETE`; in JSON `complete` is `false`.

The indexes are only read. `--db` is refused together with `--group`. Exit codes: 0 found, 1 not found, 2 no such
group. Without `--group` nothing changes.

## Exit codes

| Code | Meaning |
|---|---|
| `0` | at least one caller listed |
| `1` | **zero callers** -- a valid answer, not an error. Text prints `0 caller(s)`; `--json` prints `[]` (with or without `--resolved`) |
| `2` | usage error (no `--name`), or a `--db` that is missing or at an old schema; also a manifest-resolved list whose every database is stale |
| `3` | fatal: an unrecognised flag or an exception (message on stderr); also a stdout pipe closed early by the reader (`| head`), then one plain sentence on stderr |

Zero callers is exit `1` on purpose (grep's convention): it is the only signal a
script has for "nothing calls this" without parsing the text. A handler wired
only from a `.dfm` has no call site, so it answers `1` too.

## Reaching it in the IDE

Not reachable through a main-menu item. The plugin's CodeLens cache
(`DragLint.Plugin.CodeLensCache.pas`) runs it to power the inline
caller-count annotations in the editor.

## What it needs

The `--db` flag is optional -- drag-lint auto-resolves the index when
omitted. An index must still exist.

## Example

Illustrative:

```
drag-lint query find-callers --name DoWork --resolved --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
drag-lint query find-callers --name cmdDelta --resolved --json --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite
```

The first lists every resolved caller of every routine named `DoWork`,
grouped by target as certain or ambiguous. The second lists every bound read
of the enum value `cmdDelta`, tagged `[certain, read]`.

For the same data as a chart, see [`ask who-calls`](ask-who-calls) and
[`ask protocol-trace`](ask-protocol-trace).
