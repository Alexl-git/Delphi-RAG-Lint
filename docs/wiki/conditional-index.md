# conditional-index

Conditional-define-aware indexing (1.67). Delphi code compiles differently under
different defines: `{$IFDEF DEBUG}`, `{$IFDEF madExcept}`, `{$IF Defined(X)}`, a
define an include file sets. A project index is built with **that project's**
defines; the platform library index with the compiler's built-ins only. This page
covers what drag-lint records about a unit's conditional code, when a project gets
its **own copy** of a library unit, how readers answer when a copy exists, and how
hover and help show **each project's notes** for a unit two projects compile
differently.

## The library index is per platform AND compiler

The shipped manifest names the library database
`library-{platform}-{compiler}.sqlite`, for example `library-Win64-D13.sqlite`.
`{compiler}` is the short label of the section's target Studio: Studio 37.0 is
`D13` (36.0 `D12`, 35.0 `D11`, 34.0 `D10.4`). Only `D13` is built; a section pinned
to another Studio (`"studio": "23.0"`) resolves its own name and is not built.

An existing `library-Win64.sqlite` keeps working: a reader that does not find the
new name uses the old one, and `resolve-dbs` says so once:

```
NOTE: <shared library dir>\library-Win64.sqlite is the legacy name of
      <shared library dir>\library-Win64-D13.sqlite; run: drag-lint migrate-dbs --apply (renames it, no re-parse)
```

`drag-lint migrate-dbs` lists the rename, `migrate-dbs --apply` performs it. It is a
rename, never a copy or a delete: the fingerprint is unchanged, so nothing is
re-parsed. `index --all --dry-run --json` shows `compiler`, `db_alias_for` (legacy
fallback only) and `skip_build` on each library section.

## What every index records about a unit

From the 1.67 re-parse on, every host unit (`.pas`, `.dpr`, `.dpk`) carries:

| table | what |
|---|---|
| `file_conditionals` | every define the unit -- or an include it reaches, active or inactive branch -- tests, defines or undefines (roles: 1 tested, 2 defined, 4 undefined, 8 seen only via an include) |
| `file_build` | the define digest of the build it was indexed with, and `active_fp`: a 16-hex fingerprint of the code the parser actually saw |
| `project_copies` | (project indexes) the library units this project holds as a conditional copy, and the defines that made the difference |

Two `active_fp` values are compared only when both indexes hold the same source
bytes (`files.sha256`).

## Project copies: `settings.conditionalCopies`

```json
{ "settings": { "conditionalCopies": "auto" } }
```

`auto` (the default), `on` or `off`. `auto` holds copies only for a project that
resolves against a library -- its manifest section says `"libraryResolve": true`, or
the run names `--library-db`; any other project prints `copies=off (settings.conditionalCopies
= auto and the project does not resolve against a library ...)` and holds none, because
only a library-resolved project binds through a copy. `on` holds copies whether or not
the project resolves against a library; `off` never. When copies are held, `index --project`
(and each project section of `index --all`) compares the library units the project REACHES
through its uses with the library build:

1. The define delta: the project's defines, valued numerics and `$x` switches
   against the platform built-ins. Environment symbols (compiler / RTL version,
   platform, CPU) are dropped -- the per-compiler library already answers them.
2. Only units whose conditional header tests a symbol of that delta are candidates.
3. Each candidate is preprocessed once under the project's defines; a different
   `active_fp` than the library's makes it a **copy**: the unit is parsed with the
   project's defines into the project index, under the same absolute path.

The run says what it did:

```
Done. Files: 4, Symbols: 15, Refs: 43, 0.41s, parse-errors=0, copies=1
```

`copies=off` with the setting off, `copies=n/a` when the library has no conditional
header yet (built before 1.67). `index --all` prints an indented
`cond-select: copies=<n> (...)` line under the project section. NOTE lines name
`library-stale` units (the unit or an include changed after the library indexed it:
reindex the library, not the project), units without a comparable fingerprint
(raw-text fallback, never copied), libraries not compared (pre-1.67 or another
platform), and above 300 copies the three defines behind most of them.

A copy is re-selected on every run (a stamp, `schema_meta.cond_select_stamp`, skips
the work when nothing changed) and evicted when the define goes away. A changed copy
set re-derives every call edge of the project index.

### The seed cache (1.70)

A few RTL units cost a small project far more than its own code: 12 project files next to 6 copies
are 500 refs next to 94 000. The finished rows of the copies are therefore kept in
`%LOCALAPPDATA%\drag-lint\cache\copies-<hash>.seed` and the next NEW index with the same engine,
library, defines, copies and `.dpr` library uses takes them from there and resolves only its own
files. The index is the same, row for row. The run says so:

```
cond-seed: saved 6 copy(ies), 94018 ref(s) for the next new index      (the run that wrote it)
cond-seed: the copies' rows come from <...>\copies-<hash>.seed         (a run that used it)
```

`(parse only: ...)` after the second line means a type or unit of the project may be what a copy
names, so every call is resolved again and only the parsing is saved. `cond-seed: not used (...)`
and `not saved (...)` give the reason; the run then works as without the cache. It applies to
`index --project ... --library-db <lib>` and (1.70 LIBSPEED2) to a `libraryResolve` section of
`index --all` whose platform library is READY, each into an empty database (not to `--rebuild`,
`--force-reparse` or `--watch`), and only when the copies hold at least half of the refs.
`DRAGLINT_COND_SEED=0` switches it off; deleting the files is always safe; the newest six are kept.

The key holds the engine (product and extractor version, the exe's size and time, the grammar
DLLs), the indexer and resolver fingerprint, the defines and parse options, every `DRAGLINT_*`
variable, and the size and time of each library database and its `-wal`. Any write to the library
moves the key, so a seed is never taken against a library it was not made with. In `index --all`
the sections that share copies reuse the first one's seed in the same run; a full `index --all`
that also re-runs an unchanged library section still rewrites the library file, so a project
section indexed new in that run writes a fresh seed instead of taking the old one
(`index --all --only <Section>` takes it).

Copies are never project code: `lint-all`, `find-deadcode` and `document` skip them.
**Autodoc never writes a copied vendor unit** -- its notes are shown live (below).

## Lookup order with copies

The project index answers first; the library only on a miss. Readers that MERGE
several indexes (`query --name`, `find-callers`, `usages`, `resolve-uses`,
`implementors --include-library`, `wiki`, MCP `find_symbol` / `find_usages`, LSP
definition / workspace symbols / usages / completion / implementation) drop the
library's rows for a file a project of the session holds as a copy -- the
**shadow rule**. A project index never shadows another project index. A library-only
caller of a copied unit stays a library answer. The resolve pass binds a call that
reaches the copied unit through a library declaration to the project's copy.

## Per-project notes in hover and help

A unit can be compiled differently by two projects: a common unit under different
defines, or a library unit one project holds as a copy while the others read the
library build. Each index's notes -- Called from, Used in and the other facts
`document` writes per project -- are true for ONE build only. When the indexes a
hover can see disagree about the unit's `active_fp`:

- every build's notes are shown under its **project label** (the tag autodoc writes
  into, and reaps from, inbound entries: the index's stored project tag, else its
  file name), the hovered build first;
- one **divergence line** names the projects and the defines:

```
- Conditional code differs: ProjA (proj_x) | ProjB = library
- [ProjA] Called from: LibUnit.LibRun (LibUnit.pas), LibUnit.TLibThing.XOnly (LibUnit.pas), main block (ProjA.dpr)
- [ProjB] Called from: LibUnit.LibRun (LibUnit.pas), main block (ProjB.dpr) ?
```

`ProjB = library` says ProjB compiles the library's build (it uses the unit and
holds no copy). For a common unit the defines come from the stored region states:
a branch active in one build and not in the other names its condition's defines
under the build that has them. When no region of the unit's own text explains the
difference (it sits in an include), the line ends `-- tested: <defines>`.

Two or more projects looking at the same code this differently may be intent -- or
a bug. Builds that agree, a single index, an index built before 1.67 and
`hover --format plain` show exactly what they showed before.

| surface | where the notes appear |
|---|---|
| `hover --format md` | the divergence line first, then `[Label] ...` fact lines |
| `hover --format json` | `facts` as above, plus `project_notes[]` (`label`, `projects`, `build`: copy / project / library, `symbols`, `active_fp`, `current`, `facts`) and `conditional_divergence` |
| LSP `textDocument/hover` and the IDE popup (`draglint/hoverBundle`) | the same lines |
| MCP `get_symbol_doc` (help) | the doc plus `project_notes[]` and `conditional_divergence`; also for a symbol with no doc comment when its builds differ |

**`--project` narrows the answer, not the notes.** `hover --project P.dproj` answers
from P's index and the platform library, as always; the other project indexes of
the manifest are searched for other builds of the unit (notes only).

Writing is unchanged: each `document` run writes and reaps only entries under its
own project tag.

## Limits

- Only units whose OWN active code differs are copied; a library unit that merely
  uses a copied unit is not.
- A difference that comes only from `Declared(X)` or a constant in another unit is
  caught only when the unit also tests a delta define.
- Library units are matched by file base name; a multi-root section uses its last
  root's search path for the copies' includes; an include in an inactive branch is
  not recorded as a host include.
- An index whose copy of the file is older than the file on disk is left out of the
  notes until it is reindexed.
- A project counts as "= library" when its own code names the unit in a uses
  clause; a project that reaches the unit only through other library units is not
  named.

## Questions

| question | command |
|---|---|
| Does my project hold conditional copies? | `drag-lint index --project X.dproj` (the `copies=` field), or `drag-lint sql --query "select * from project_copies" --db <projectDb>` |
| Turn copies off | `"settings": { "conditionalCopies": "off" }` in `drag-lint.json`, then `index --project` evicts them |
| Copies for a project without libraryResolve | `"settings": { "conditionalCopies": "on" }` (`auto` copies only for a `libraryResolve` section or a `--library-db` run) |
| Which library file does the engine use? | `drag-lint resolve-dbs --platform win64` |
| Rename the library to the compiler-labelled name | `drag-lint migrate-dbs --apply` |
| Do two projects compile this unit differently? | `drag-lint hover --qname Unit.TFoo.Bar --format md --db <A.sqlite> --db <B.sqlite>` |

## Tests

`DLTester DLT.T4ds1.CondExt` (conditional header, fingerprint),
`run_cond_libver.ps1` (library naming, alias, migrate), `DLTester DLT.T4fS10.CondSelect` (copy
selection, eviction, skips), `DLTester DLT.T4ds1.CondOracle` (resolve pass),
`DLTester DLT.T4fs1.CondRead` (shadow rule), `DLTester DLT.T4fs1.CondDoc` (per-project notes, the
divergence line, autodoc never writes a copy).
