# drag-lint indexing & database architecture

**Applies to:** drag-lint **1.14.0-alpha** ? index **schema_version 30** ?
extractor **1.17.0-alpha** ? tree-sitter grammars delphi13 **14** / dfm **14**.
Header re-verified 2026-09-17 against `SCHEMA_VERSION` and
`DRAGLINT_EXTRACTOR_VERSION` in source, and the version stamps THROUGHOUT this
document were corrected the same day: the body and the diagram below both used
to say `schema_version 17` while this banner said 21, and the sample database
they cited had been deleted a month earlier.

**What is still not guaranteed: the prose has not been re-verified line by
line.** It was originally written against schema 17 and the retired ORM3 union
DB. Its ARCHITECTURE -- how indexing works, how the databases relate, which
process writes -- is current and was re-checked; individual table shapes in the
sections below may still lag. For the per-table column reference,
`docs\INDEX-SCHEMA.md` is authoritative and is kept current (refreshed
2026-09-09 against a live v21 index).

Two changes this document's prose predates, both of which alter what the tables
hold: `string_literals` now carries comment and doc-comment prose plus DFM
object types and component types, not only string literals (see INDEX-SCHEMA.md
for the full `kind` breakdown); and `refs` gained `receiver_text` (v20) and
`external_target` (v21).
Re-verified 2026-09-09 against a live index rebuilt that day -- the
`Micronite2027` CLIENT project index (`schema_version 21`, 30 tables,
`indexer_fingerprint = v=1.14.0-alpha;schema=21;pp=1;plat=win64`) -- and the
engine at `third_party\dll-win64\drag-lint.exe`. The earlier stamp on this
paragraph described the ORM3 **union** index at schema 16, a database that was
retired and deleted on 2026-08-09 when the layout moved to one DB per project
(see the note in section 1); its caveat that `prop_access` still read NULL is
obsolete, because every index in the estate has since been rebuilt past v17.

> **Version note.** This document explains *how indexing works and how the DBs
> fit together*. The per-table column reference lives in
> [INDEX-SCHEMA.md](INDEX-SCHEMA.md). If `drag-lint info` reports a **schema
> version above 21** or a **grammar version above 14**, treat the details below
> as possibly stale and re-verify with `drag-lint schema --db <file> --format json`
> and `drag-lint info --json` before trusting them -- then refresh this doc's
> header stamp. How the format changes (it is internal; `schema_meta` first) is
> in INDEX-SCHEMA.md section 1.

---

## 1. The big picture

drag-lint turns a Delphi/Pascal tree into **one SQLite file per logical
codebase** ("a DB"). Everything else -- query, LSP hover/go-to-def, lint,
call-graph, RAG context bundles -- is a *read* over one or more of those files.
The write path is owned exclusively by `drag-lint index`.

```
  source tree (.pas/.dpr/.dpk/.dfm/.sql)
        |
        v   tree-sitter parse (delphi13 / dfm grammars)  +  resolve passes
        |
  ???????????????????????        ????????????????????????????????????????
  ?  drag-lint index     ?  ????  ?  <name>.sqlite  (schema_version 22)  ?
  ?  (the ONLY writer)   ?        ?  symbols?refs?call_edges?unit_uses?  ?
  ???????????????????????        ?  type_ancestors?di_bindings?FTS?...  ?
                                  ????????????????????????????????????????
        ?                                        ?  read-only
        ? manifest picks which trees             ?
   drag-lint.json (named-DB config)      query ? lsp ? serve ? lint ? graph
```

Key properties:

- **One file, portable.** A DB is a single `.sqlite`. Copy it, ship it, open it
  read-only from any SQLite tool. Consumers must **never write** it.
- **Incremental.** Re-indexing a path updates only the files whose content hash
  changed, then re-runs the resolve passes (call-edge resolution, FTS trigger
  maintenance). A full rescan is rarely needed.
- **Multi-DB by design.** A machine holds many DBs (one per project + shared
  library DBs). The *manifest* decides which trees map to which DB; *consumers*
  auto-select the right set per platform.

> **2026-08-09: one DB per project.** The old per-repo *union* DBs were retired
> and their files deleted -- `C:\Projects\DB\ORM3\drag-lint.sqlite`,
> `Delphi-RAG-lint.sqlite`, `TableTools.sqlite`, `OCRPDF.sqlite`,
> `DataCopy.sqlite`, `Delphi-RAG-Lint-Graph.sqlite`, `M2022.sqlite`,
> `active-projects.sqlite`, `convrules-worktree.sqlite`, `library.sqlite`,
> `projects.sqlite`, `samples.sqlite`. Each was replaced by
> `<Repo>-<Project>.sqlite` -- see the next note for where those files live now.
> Consequence for consumers, still true today: **a cross-project question needs
> several `--db` flags** -- a single-DB `find-callers` cannot see callers that
> live in another project.
>
> **2026-08-11: project DBs moved into the project's own folder.** The
> per-project DBs above lived in the shared `C:\Projects\.drag-lint\` folder for
> two days; they have since moved again, this time to a hidden `_D-RAG` folder
> **beside each project's own `.dproj`**: `<project folder>\_D-RAG\<project
> file base name>.sqlite` (e.g. `C:\Projects\YADF\_D-RAG\YADF.sqlite`,
> `C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite`). The `_D-RAG` folder
> also holds that project's `drag-lint-project.json` (ownership roots, ?1a) and
> its ghost-compile recovery journal. Only DBs with **no owning project folder**
> stay in the shared location: `C:\Projects\.drag-lint\library-{platform}.sqlite`
> (?3's `Library` section) and `C:\Projects\DB\SQL\drag-lint-sql.sqlite` (a
> folder-scan `SQL` section with its own absolute `db` path). All 27 project DBs
> that existed under the shared folder were migrated and verified row-identical
> at the new path; nothing else about the DB format or contents changed.

### 1a. `lint-all` reports only the project's own code

Since 2026-08-11, `lint-all` scopes its findings to code the project **owns**,
not everything the compile closure touched. Ownership is declared in
`<project folder>\_D-RAG\drag-lint-project.json` (key `ownRoots`, entries
absolute or relative to that folder), defaulting to just the project's own
folder when the file is absent. A vendored or third-party root the project
compiles against (DelphiAST, PDFlibPas, tzdb, ...) is reported as **skipped**,
not silently dropped -- `lint-all`'s output names the skipped root and its file
count. Since T-01 (2026-10-23) an optional `excludeRoots` array (same path
rules as `ownRoots`) carves a vendored subfolder OUT of an owned root -- the
case `ownRoots` alone cannot express, because a root owns every folder under
it: `{ "ownRoots": ["."], "excludeRoots": ["vendor"] }`. With no `ownRoots`
key it narrows the default root (the project folder). An excluded folder is
named in the skip block like any third-party root. A non-array
`excludeRoots`, or one that covers every own root, is a usage error (exit 2),
like an empty `ownRoots`. Pass `--lint-third-party` to include everything
again (the old, unscoped behavior). Measured effect (verified 2026-08-11 against the live
YADF DB): YADF went from 1,072 findings (with `C:\Projects\DelphiAST` in
scope) to 305 (`DelphiAST` skipped, 8 files); ORM3-Micronite2027 scans 565
files instead of 641, keeping all 295 `COMMON\OBJECTS` units (declared as its
own) while dropping the 76 `PDFlibPas` ones.

---

## 2. What "indexing" actually does

`drag-lint index <path>` walks the tree and, per file:

1. **Parse** with the tree-sitter delphi13 grammar (`.pas/.dpr/.dpk`) or the dfm
   grammar (`.dfm`). SQL (`.sql`) has its own lighter path.
2. **Extract symbols** -- every declared/defined element: units, types,
   methods, properties, fields, consts, enum values, and (schema v14+) params
   and locals. Stored in `symbols`. Since schema v17, a `property` symbol also
   stamps `prop_access` (`ro`/`rw`/`wo`) captured from its own `read`/`write`
   accessor clause -- see ?6.
3. **Extract references** -- every read/write/call/type-use of a symbol, into
   `refs`. Call sites that resolve to a target become `call_edges`.
4. **Extract structure** -- `unit_uses` (every uses-clause entry),
   `type_ancestors` (class/interface inheritance), `type_helpers` (record/class
   helpers), `di_bindings` (Spring4D registrations), `symbol_docs` (DocInsight
   XML comments).
5. **Extract text** -- string/message/caption/SQL-exception literals into
   `string_literals` + the **FTS5** tables (unicode61 + trigram), powering
   `query --text`. Also `symbol_trigrams` for fuzzy name search.
6. **Compiler findings** (optional) -- `compiler_findings` holds dcc/msbuild
   errors/warnings/hints per file, kept fresh by `refresh-findings` (see ?5).

After the per-file pass, **resolve passes** run across the whole DB to turn
name-based refs into resolved `call_edges` and to attribute refs to their
enclosing symbol. This is why a partial re-index still re-resolves edges.

### Scan type vs mode -- two independent axes

**Scan TYPE is declared by the target**, never chosen on the command line:

- an `include` entry (or an `index --project` argument) ending **`.dpr` /
  `.dproj`** -> a **Project** scan. A POSITIONAL `index <X.dproj>` (no
  `--project`) is not a closure scan: it refreshes only that one file, with no
  project defines;
- a **folder** (or `source: registry-libraries`) -> a **Library** scan.

A **project index is exactly the compile closure**: the `.dproj` members, the
project-local units they use transitively, each unit's sibling `.dfm`, the
`{$I}` include files, and the project file itself. Two exclusions follow from
that definition and are deliberate:

- units resolved through a Delphi **Library/Browsing** path are NOT in the
  project DB -- they belong to the library index;
- loose, unreferenced `.pas` files sitting in the project folder are NOT
  indexed -- they are not part of the compile closure.

**MODE is chosen per run**, orthogonally to type:

- `--recompile` (**default**) -- incremental; only content-hash-changed files
  are re-parsed, then the resolve passes re-run.
- `--rebuild` -- from scratch. A safety valve, not a correctness requirement:
  on the same input both modes converge to identical DB content.

### Indexing commands (the common ones)

| Command | Purpose |
|---|---|
| `index <path> [--db F]` | Index a target into DB `F`. `--project <.dpr/.dproj>` = project (compile-closure) scan; a folder = library scan; a positional `.dpr`/`.dproj` refreshes only that one file. `--recompile` (default) / `--rebuild`. |
| `index --project <x.dproj> [--db F]` | Index exactly a project's compile closure. |
| `index --all [--only S1,S2] [--platform p] [--jobs n]` | Index every manifest section (or just the named ones). `--jobs 0` = all cores. |
| `index --all --dry-run [--json]` | Preview what would be indexed -- no writes. |
| `index --scan-libraries-win` | Index the RTL/VCL/DevExpress **library** paths (Win32+Win64). |
| `index --watch [--interval N]` | Re-index on file change (long-running). |
| `purge-locals --db F` | Size escape hatch: drop params/locals + VACUUM (call graph unchanged; re-inflated next index). |

---

## 3. The manifest: `drag-lint.json`

A machine's DBs are described by a **named-DB manifest**. Two copies exist and
are kept **byte-identical**: `third_party\dll-win32\drag-lint.json` (the 32-bit
IDE plugin resolves its manifest beside itself) and `third_party\dll-win64\
drag-lint.json` (the CLI). `DLTester DLT.T4bs2.ManifestParity` enforces
this. Shape:

```jsonc
{
  "settings": {
    "currentProjectsIndexing": "perProject",   // one DB per project
    "defaultPlatform": "Win32",
    "sizeGuardMB": 1500,                        // refuse to build a DB larger than this
    "enginePath": "auto",
    "maxJobs": 0
  },
  "indexes": {
    "outDir": "C:\\Projects\\.drag-lint",       // where a section's EXPLICIT relative "db" lands
    "exclude": ["*BACKUP*", "*_OLD*.pas", "* - Copy.pas", "Win64"],
    "sections": [
      /* PROJECT sections -- the include ends .dproj/.dpr, so the scan is a
         compile closure and the DB covers exactly one project. No "db" key:
         an omitted db on a project section resolves to that project's OWN
         _D-RAG home, named after the project file -- never outDir. */
      { "name": "ORM3-Micronite2027",
        "include": ["C:\\Projects\\DB\\ORM3\\CLIENT\\Micronite2027.dproj"],
        "useIgnoreFiles": true },
      { "name": "DragLint-Cli",
        "include": ["C:\\Projects\\Delphi-RAG-lint\\src\\cli\\drag-lint.dproj"] },
      /* SQL and Library are the two sections WITHOUT an owning project folder,
         so they still name an explicit "db" -- absolute here for SQL, and
         outDir-relative + {platform}-templated for Library. */
      { "name": "SQL",  "db": "C:\\Projects\\DB\\SQL\\drag-lint-sql.sqlite",
        "include": ["C:\\Projects\\DB\\SQL"], "includeOnly": ["MS*.SQL"] },
      { "name": "Library", "source": "registry-libraries",
        "platforms": ["Win32", "Win64"], "db": "library-{platform}.sqlite" }
      /* ...seven more ORM3-*, DragLint-Wizard/Tests/CorpusScan, Loader,
         TableTools-*, OCRPDF-*, DataCopy-*, DragLintGraph-*, YADF*... */
    ]
  }
}
```

- Each **section** maps a set of targets (`include`, optionally filtered by
  `includeOnly`) to **one DB**. The kind of target -- `.dproj`/`.dpr` vs folder
  -- is what makes the section a project section or a library section.
- **Where the DB lands** (`ExpandSectionDb` in `DRagLint.Index.Manifest.pas`):
  an explicit `"db"` wins outright (absolute as-is, or relative to `outDir`);
  a PROJECT section with no `"db"` resolves to `<project folder>\_D-RAG\
  <project file base name>.sqlite` -- the project's own home, never `outDir`.
  `outDir` is therefore only the landing spot for sections with no project
  folder to be "beside" (today: `SQL` and `Library`).
- `exclude` globs drop backup/copy/other-platform noise everywhere.
- The `Library` section is special: `source: registry-libraries` reads the RAD
  Studio Library/Browsing paths from the registry, and `{platform}` templating
  produces one DB per platform (`library-Win32.sqlite`, `library-Win64.sqlite`).
- `index --all` builds every section; `--only ORM3,SQL` builds a subset;
  `index --all --only YADF --dry-run` prints the resolved `_D-RAG` path for a
  single project section without writing anything.

---

## 4. How consumers pick DBs (`resolve-dbs`)

Query/LSP/serve/graph do **not** hardcode a DB. When you don't pass `--db`, they
call the same resolver the manifest drives, filtered by platform. To see exactly
what they'd use:

```
drag-lint resolve-dbs --platform win64              # every configured DB
drag-lint resolve-dbs --project C:\...\MyApp.dproj  # the DB covering one project
drag-lint resolve-dbs --in C:\...\MyUnit.pas        # the DB covering one file
```

On this box (win64) `--platform` yields the eight `ORM3-*` project DBs (each in
its own `_D-RAG` folder, e.g. `C:\Projects\DB\ORM3\CLIENT\_D-RAG\
Micronite2027.sqlite`), the remaining per-project DBs likewise in their own
project's `_D-RAG` folder (`DragLint-*`, `Loader`, `TableTools-*`, `OCRPDF-*`,
`DataCopy-*`, `DragLintGraph-*`, `YADF*`), the SQL DB
(`C:\Projects\DB\SQL\drag-lint-sql.sqlite`), and the **Win64 library** DB
(`C:\Projects\.drag-lint\library-Win64-D13.sqlite`). A consumer merges results
across all of them, so a symbol defined in the RTL resolves even when you
query from a project unit. You can still force a specific set with repeated
`--db`. **You never need to know a `_D-RAG` path by hand** -- `resolve-dbs`
(or `--db` omitted entirely) always resolves it correctly from the manifest.

> **Per-project DBs change how you ask cross-project questions.** `find-callers`
> against one project DB reports only the callers inside that project. If the
> question spans projects, pass every relevant `--db` (or omit `--db` and let the
> manifest resolver supply the full set) -- otherwise a confident-looking answer
> is simply incomplete.

**"Project" vs "external" boundary:** a DB is "yours" (project) if it was built
from your source roots; the library DB is "external". Some rules and reports use
this distinction (e.g. dead-code only within project DBs). See INDEX-SCHEMA.md
section 4 for the exact rule.

---

## 5. Compiler findings & freshness (schema v16)

`compiler_findings` stores dcc/msbuild diagnostics per file so the IDE gutter and
any consumer can show real compiler errors/warnings/hints -- not just the
tree-sitter lint. Freshness is tracked by **`files.last_compiled_unix`** (added
in schema v16).

- `refresh-findings --project <x> --db <F> [--full]` recompiles stale units
  (or ALL units with `--full`), clears+rewrites their `compiler_findings`, and
  stamps `last_compiled_unix`. `>=2` stale files -> full build; `1` ->
  incremental; `0` -> no-op.
- The IDE plugin spawns this on save/idle and via the **Full Compile Sweep**
  menu (which now auto-refreshes the open file's display when the sweep
  finishes -- 2026-07-15).
- **Which DB gets written matters:** the sweep must target the *same primary DB
  the LSP reads from* (the manifest-first project DB), not a per-project side
  DB. The plugin resolves this via `ResolveActiveIndexDbs[0]`.

---

## 6. Property-leaf assignability (schema v17)

`symbols.prop_access` (`'ro'` \| `'rw'` \| `'wo'`; NULL for non-properties and
for a bare property redeclaration that carries no own accessor clause)
records each property's real accessor shape, captured from its `read`/`write`
clause at parse time. Additive + migration-safe like every prior bump: an
existing `.sqlite` gets the column via `ALTER TABLE` on its next open and
reads `prop_access = NULL` until the file is actually re-indexed. Full column
reference: [INDEX-SCHEMA.md](INDEX-SCHEMA.md) section 2.2.

This is what powers the **proptree assignability engine**:

- `proptree`'s JSON output is now schema `proptree/2` -- additive over
  `proptree/1` -- with per-leaf `is_writable`, `visibility`, and
  `member_kind` (all default to today's back-compat values when absent, e.g.
  reading an un-re-indexed DB), plus a class-accurate concrete `type`. A new
  `proptree --min-visibility published|public` flag filters the emitted
  leaves by effective visibility (unset = all leaves, matching `proptree/1`).
- `convert-scaffold --surface dfm|pas` (default `dfm`) uses those same
  per-leaf fields to restrict auto-`#link` TARGETS to leaves that are
  genuinely assignable on that surface (read-only never auto-linked; `dfm`
  additionally requires the DFM-streamable published-property bar, `pas`
  relaxes to published+public including fields).

Field-by-field semantics, defaults, and worked examples:
[CONVERSION-RULES.md](CONVERSION-RULES.md).

---

## 7. Asking the DB with SQL (don't reinvent the reader)

- **The file is an internal format** and may change between versions: use the command
  line or the MCP tools, and `drag-lint sql` when no command answers the question.
- **Always check the version first:**
  `SELECT value FROM schema_meta WHERE key='schema_version';`
- **Introspect live, don't hardcode columns:**
  `drag-lint schema --db <F> --format json` walks `sqlite_master` +
  `PRAGMA table_info` + row counts -- it can never drift from the actual file.
- **Prefer the ready-made consumer** (`query`, `context`, `reverse-calltree`,
  `query --text`) over hand-rolled SQL: the resolve semantics (call-edge
  confidence, enclosing-symbol attribution, FTS tokenization) are non-trivial.
- Full column reference: **[INDEX-SCHEMA.md](INDEX-SCHEMA.md)**.

---

## 8. Operational quick reference

| I want to... | Do this |
|---|---|
| See engine + schema + grammar versions | `drag-lint info` (add `--json`) |
| Dump a DB's real structure | `drag-lint schema --db <F> --format text` |
| Rebuild all indexes | `drag-lint index --all --jobs 0` |
| Preview what would be indexed | `drag-lint index --all --dry-run` |
| Rebuild just one project's DB | `drag-lint index --all --only <Section>` |
| Reindex a changed folder incrementally | `drag-lint index <changedDir> --db <F>` |
| Force a from-scratch pass | add `--rebuild` (default is `--recompile`) |
| See which DBs a query will use | `drag-lint resolve-dbs --platform <p>` |
| Find the DB for one project / one file | `drag-lint resolve-dbs --project <x.dproj>` / `--in <x.pas>` |
| Refresh compiler findings | `drag-lint refresh-findings --project <x> --db <F> [--full]` |
| Shrink an oversized DB | `drag-lint purge-locals --db <F>` |

> If a reindex errors "used by another process", an orphaned `drag-lint.exe` /
> `drag_lint_graph.exe` (or a running LSP) is holding the DB -- stop it first.
