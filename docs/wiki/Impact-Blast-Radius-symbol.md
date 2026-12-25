# Impact / Blast Radius (symbol)

Reports what would be affected if a chosen symbol changes -- the set of code
to retest. Reach for it before changing a widely-used method or type.

## Running it from the CLI
```
drag-lint impact --qname <Foo.Bar> [--db <file.sqlite> | --all-projects [--platform win32|win64] [--config <manifest>]] [--depth N] [--format text|json]
```
`--qname` is the fully qualified symbol; `--depth` bounds how far impact is
traced; `--format` selects `text` or `json`.

## Across every project: `--all-projects`
With `--all-projects` the verb asks every database the manifest names instead of
one, and prints one block per section. `--db` is refused with it; `--platform`
narrows the library sections and `--config` names another manifest.

- A **project** database answers callers per depth and implementors. An interface
  member lists the implementing methods, an interface type the implementing classes.
- A **library** database answers where the symbol is declared, and never who calls
  it: its own callers are not counted.
- An interface declared only in the library has no symbol in a project database, so
  that project's classes are matched on the interface name in their heritage and
  tagged `by-name`, with no method-level answer.
- A project that holds neither the declaration nor a library that does has its
  name matches left out and reported as `by_name_refs`: they are another symbol of
  that name, or a unit that project's closure lacks. The report cannot tell which.

### What it does not do for you
This is not a complete answer by itself. It reports what the indexes hold, and
you judge the rest:

- A section with no database is a `NOT INDEXED` line; an old schema or an unreadable
  file gets a line too; a section whose files changed since indexing is marked
  `STALE`. Each names the command that repairs it. **You run that command**; this
  verb never indexes anything. Any of these makes `complete` false and adds
  `INCOMPLETE` to the coverage line.
- `complete` only covers the sections the manifest names. A project that is not in
  the manifest is not seen, and nothing can count it: add it with `register-project`.
- A project index is only as complete as its `.dproj`/`.dpr`. Check with
  `reconcile-project`.
- Caller counts match the bare NAME, so a same-named routine of another class is counted.
  One index (`--db`) and a group (`--group`) walk the resolved callers instead: use
  `--group all` when the number has to be right.

Exit 0 when the symbol was found somewhere, also when sections did not answer; read
`complete` before trusting a low number. Exit 1 when it was found nowhere, exit 2
when `--db` was given or the manifest did not load.

```
drag-lint impact --qname CustomerOrder.ICustomerOrder.Total --all-projects --depth 2
```

## One answer for a group: `--group` (2.8)
`--all-projects` prints a block for each project. `--group` puts them together: a shared routine that the client and the
server both hold counts once.

```
drag-lint impact --qname uShared.Ping --group app --depth 3
```

The group is a name from the manifest, a `.groupproj`, or `all`, as for
[query find-callers](query-find-callers). Each project is walked in its own index, and a routine stands on the nearest
level that reaches it. The first level of an RTL, VCL or third-party routine is who calls it in your projects. The walk
also goes through interfaces, address-of sites and form events, so its numbers can be higher than those of the verb over
one index. Text shows the levels; `--format json` also has a row for each routine, with its file, line and indexes. An
index that could not answer in full is said, and `complete` is false. Exit 0 when something is reached, 1 when nothing
is, 2 when there is no such group.

## Reaching it in the IDE
drag-lint > Uses & Dependencies > Impact / Blast Radius (symbol)...

## What it needs
Optional. An index is not marked required, but the impact trace is read from
whatever has been indexed, so a stale or missing index gives an incomplete answer.

## Example
Illustrative only:
```
drag-lint impact --qname CustomerOrder.TCustomerOrder.Total --db C:\Projects\MyApp\_D-RAG\MyApp.sqlite --depth 3
```
This would report what is affected, up to 3 levels out, if the `Total`
member of `TCustomerOrder` changes.

## MCP get_impact (GitHub #20)
The MCP tool get_impact walks the same resolved callers as this verb, from the full qualified name, so its levels equal the CLI numbers. A qname that names no symbol in the database answers isError true (the CLI exits 1). With the argument `group` it answers as `impact --group --format json` (2.8).
