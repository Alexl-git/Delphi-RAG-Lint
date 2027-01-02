# Maintenance

Almost every "drag-lint gave me a wrong answer" turns out to be a stale or
mis-scoped index. This page is about keeping that from happening, and about
recognising it when it does.

---

## Where indexes live

**One database per project, beside the project file:**

```
<folder containing the .dproj>\_D-RAG\<project file base name>.sqlite
```

Named after the **project file**, not the folder -- one folder can host several
projects.

**One database per platform for the library** (RTL, VCL, DevExpress, other
third-party). These have no owning project folder, so they live together:

```
<library folder>\library-Win64-D13.sqlite
<library folder>\library-Win32-D13.sqlite
```

The library folder is set by the manifest (`outDir`). In the installed layout v2
it is `%LOCALAPPDATA%\drag-lint\library`; a manifest with no `outDir` keeps
them beside itself. On a development tree it is whatever folder you named
(for example `C:\drag-lint-indexes`). `resolve-dbs --platform win64` prints the
exact path.

### Never guess a path -- ask the tool

```
drag-lint resolve-dbs --platform win64
drag-lint resolve-dbs --project C:\path\MyApp.dproj
drag-lint resolve-dbs --in      C:\path\SomeUnit.pas
```

---

## The manifest

`drag-lint.json`, beside the exe, lists every index as a **section** and lets
consumers (`query`, `lint-all`, `lsp`, `serve`, `graph`) pick the right database
with no `--db`.

A section's **type is declared by its target**: an `include` entry ending in
`.dpr`/`.dproj` makes a **project** section; a folder makes a **library** or
folder section. The **mode is chosen per run**: `--rebuild` (from scratch) or
`--recompile` (incremental, the default).

Two sections may name the same `db`. From 2.6 `index --all --rebuild` clears that
database once, before the first of them, and the sections on it run one after
another even with `--jobs N`, so the files of every section are present at the end.

* They never evict each other's files, also when one lists the other in
  `dedupAgainst`. A file that no section on the database covers any more still
  leaves the index. (With `dedupAgainst` a section in *another* database, the
  covered files leave this one, as before.)
* `--only <Section> --rebuild` is refused (exit 2, nothing written) when it leaves
  out a section on that database: the clear would lose its files. The message names
  the missing sections and the command that rebuilds all of them; `--force-reparse`
  re-parses only the sections you name.
* The database is marked as an unfinished rebuild until every section on it has
  succeeded. If one fails, fix it and run the `index --all --only ...` command the
  note prints.
* `index --project <X.dproj> --db <that database>` follows the same rules, when the
  manifest (`.drag-lint.json`) is found from the project's folder or beside the engine:
  it keeps the other sections' files, refuses `--rebuild` (exit 2, nothing written) and
  leaves the mark of an unfinished rebuild. To re-parse only that project, use
  `--force-reparse`.

A **project index is exactly the compile closure** -- the `.dproj` members, the
units they transitively use, each unit's sibling `.dfm`, `{$I}` includes, and the
project file. Units on the Delphi Library/Browsing path are excluded (they belong
to the library index), and loose unreferenced files in the project folder are
excluded.

### Which databases may answer a question

**The authoritative set is the platform library index plus the one project
index -- and nothing else.** Another project's database is noise: a name match
there is not a caller here. Passing extra databases is how unrelated units once
got written into a project's documentation.

Authority is also **per question**: the library index is right for *"which unit
declares X"* and wrong for *"who calls X"*.

---

## Routine reindexing

```
drag-lint index --all --only <SectionName>      # one section, incremental
drag-lint index --all --jobs 0                  # everything
drag-lint index --all --dry-run                 # preview the plan
```

**Reindex a project section by name.** Do not point a folder scan at a project
database (`index <dir> --db <projectdb>`) -- a project index is a compile
closure, and a folder walk changes what the section owns.

**Reindex after a build that changed symbols**, incrementally. Do not full-rescan
the tree after every build.

### After an upgrade

An index records TWO fingerprints, and they owe different remedies.
`drag-lint info --json --db <index>` prints both and a verdict (`current`,
`resolve-owed`, `reparse-owed`, `index-newer`, `incomplete`) with the command to run.
`incomplete` (2.6) means the last index run was stopped, crashed or was killed:
run the same command again. If it was the very first run of a project, and a file was
saved in the IDE or drag-lint was updated since, add `--rebuild` once. See [info](info).
`index-newer` means the index was built or resolved by a NEWER engine than the
one answering: reads work, but `index` with this engine is refused (a writer
never downgrades an index), so the remedy is a newer engine, not a re-resolve.

* **Indexer fingerprint** -- EXTRACTOR version (not the product version),
  schema, whether preprocessing was on, and the effective platform, e.g.
  `v=1.18.0-alpha;schema=23;pp=1;plat=win64`. When it changes, every file in
  scope is re-parsed, because a newer extractor may emit symbols the stored parse
  missed. This is deliberate: the alternative is silently stale parses.
* **Resolver fingerprint** -- e.g. `r=1.6.0-alpha;schema=23`. When only this
  moves, no parse is wrong; only DERIVED data is (call edges, ancestry,
  enum-value bindings, purity verdicts). The remedy is
  `index --all --resolve-only` -- minutes for project sections, about an hour
  per platform library -- not a re-parse.

Consequence: **a release whose extractor version moved re-parses every index
once** (v1.17.0-alpha did: extractor 1.18.0-alpha, for the platform define
groups). A release that moves only the product or resolver version does not.
For a large library index a re-parse is a long walk. Two things make it
survivable:

* **Per-file resume** -- an interrupted re-parse continues where it stopped
  instead of restarting.
* **The whole-database announce** -- a long call-target resolve now says so, with
  its reason, *before* it runs.

**Windows Defender can slow a re-parse.** A scheduled Defender scan
(`MpCmdRun.exe`, or `MsMpEng.exe` scanning each file the engine opens and the
SQLite database it writes) can pin the CPU for the length of a library re-parse,
and the run then looks slow for no reason in drag-lint's own output. Check Task
Manager before a long re-parse; if a scan is running, let it finish or schedule
the re-parse outside the scan window. An exclusion for the folders that hold your index databases
(see "Where indexes live" above) is your security
team's call, not something drag-lint sets up.

---

## Reading a long run

Set `DRAGLINT_PROFILE=1` for a per-phase breakdown on **stderr**.

```
set DRAGLINT_PROFILE=1
cd C:\tools\drag-lint
.\drag-lint.exe lint-all --db <index> --quiet
```

If you see this, the run is **working, not hung**:

```
resolve: calls  starting WHOLE-DB pass over all 6993 indexed file(s)
resolve: calls  ... whole database because this run rewrote more than one file
                    in three (236 changed, limit 235)
resolve: calls  ... this is the expensive shape (~37 min on a 2 GB index)
                    -- it is running, not hung
```

The call-target resolve has two shapes: a **scoped** pass that re-resolves only
what changed, and a **whole-database** pass. The scoped one is several times
faster; the message names the reason the scoped one was declined.

Since 1.53.0 a re-parsed file keeps the ids of its unchanged symbols, so a body
edit of a widely used unit no longer pulls every reference to its names into the
scoped pass. The `symbol-id reuse:` line says how many ids were kept and how many
names entered the scope; see [Stable symbol ids](symbol-id-reuse).

---

## Troubleshooting

### "database is locked"

An orphaned `drag-lint.exe` (or `drag_lint_graph.exe`) still holds it. **Check
first, before diagnosing anything else:**

```
Get-Process drag-lint
```

Note that piping a run through `Select-Object -First N` does **not** kill the
process -- it detaches and keeps indexing, and the lock then looks like a broken
tool. The IDE plugin also holds a handle on the project's database for the whole
session.

### An answer is missing a symbol you can see in the source

The index is stale. **Reindex that section and retry** rather than concluding the
tool cannot find it.

```
drag-lint index --all --only <Section>
```

A database several engine versions old will answer from an older parser --
quietly, and with fewer results rather than an error.

### Output appears only when the run finishes

That is the shell, not the engine. **PowerShell holds a native process's stderr
until the process exits.** For long runs redirect through `cmd.exe`, or use
`Start-Process -RedirectStandardError`, and poll the file.

### The wrong binary answered

If a before/after comparison shows an implausible change, check *which exe ran*.
With `NoDefaultCurrentDirectoryInExePath` set, a bare `drag-lint ...` after a
`cd` resolves from `PATH`, not the current folder. Use `.\drag-lint.exe`. The
quickest tell is the `DRAGLINT_PROFILE` breakdown **format**, which changes
whenever the profiler does -- an old-format report means an old binary.

### A batch `index --all` reported success but one index is missing

Section builds are independent; a section that fails prints `ERROR building section <name>` and the sweep continues. **Read the log for `ERROR`, do not trust
the exit code alone.** If you hit an intermittent
`FOREIGN KEY constraint failed`, keep the log and the database rather than
re-running -- a re-run usually succeeds, which is why it stays undiagnosed.

---

## Platform library indexes

The platform library index holds the RTL, VCL, FireDAC and third-party units on
your Library and Browsing paths, one database per platform. Everything below is
done with the ordinary `index` verb on the `Library` section of the manifest.
"On our machine" timings below are one development PC with a fast SSD; yours
will differ. [Step-by-step page on the website](https://www.delphi-rag-lint.com/products/dl/library-indexes/).

*Last checked against: drag-lint 1.67.0-alpha.*

Find the two databases (the library is named `library-<Platform>-D13.sqlite`;
where it lives is set by the manifest, see "Where indexes live" above):

```
drag-lint resolve-dbs --platform win32
drag-lint resolve-dbs --platform win64
```

Preview any of the runs below without changing anything -- add `--dry-run`. It
names the section, the database it would write and how many library roots it
would walk:

```
drag-lint index --all --only Library --platform win64 --dry-run
```

Do NOT point a folder scan at a library database (`index <dir> --db <library>`)
and do not use `index --project` on one: the engine refuses both for a library.

### a. Create a library index the first time

Run the `Library` section once per platform. If the database does not exist, the
run creates it; if it does, the same command updates it (see b).

```
drag-lint index --all --only Library --platform win32
drag-lint index --all --only Library --platform win64
```

Heavy CPU work, one time. On our machine with 2.6.0 the two platform libraries
(about 15,700 files each) took about 46 minutes each, side by side. The run can
be stopped and started again with the same command; it resumes per file.

### b. Update it after new or changed units

Same command. The default mode updates in place and re-reads only the files
whose path, time or content changed:

```
drag-lint index --all --only Library --platform win64
```

Typical triggers: you installed or updated a component suite (see "Third-party
library updates" below) or you added a library path in the IDE. To see library
roots that have source on disk but nothing in the index:

```
drag-lint library-drift --platform win64
```

A new unit is only picked up if its folder is on the IDE Library or Browsing
path for that platform. After the library finished, run
`drag-lint index --all` so project indexes re-resolve against the new library.

### c. Re-parse after an extractor-version upgrade

Ask the index what it owes:

```
drag-lint info --json --db <library database>
```

Read the `verdict`. `reparse-owed` means the extractor changed: every file must
be parsed again. `resolve-owed` means only derived data (call edges) is stale.

```
drag-lint index --all --only Library --platform win64 --force-reparse   # reparse-owed
drag-lint index --all --only Library --platform win64 --resolve-only    # resolve-owed
```

`--force-reparse` re-parses every file even when it did not change. On our
machine with 2.6.0 the two platform libraries, parsed again side by side, took
about 46 minutes each, and 41 project indexes after them about 23 minutes in
all. The release notes say when an upgrade needs this. `--resolve-only`
re-derives call edges from the stored parses, without parsing.
Instead of an in-place re-parse, consider d.

### d. Rebuild from scratch

Building into an empty file was faster than re-parsing the old database in
place when we last compared the two (the 1.67 upgrade). With 2.6.0 the two
platform libraries took about 46 minutes each, side by side, when they were
parsed again.

**From 1.68: `index --all --fresh`.** One command rebuilds every platform
library of the manifest from scratch, all platforms in parallel:

```
drag-lint index --all --fresh --dry-run           # the plan and the preflight verdicts; writes nothing
drag-lint index --all --fresh                     # every platform library, in parallel
drag-lint index --all --fresh --platform win64    # one platform
drag-lint index --all --fresh --sequential        # one platform after the other
drag-lint index --all --fresh --no-keep           # delete the old copy after a successful swap
```

What it does:

* One child engine per platform library. Each builds a NEW file,
  `<db>.fresh`, next to the live database. The live database keeps answering
  queries the whole time.
* When a child finishes cleanly, the old files (`-wal` and `-shm` included) are
  renamed to `<db>.before-fresh` and the new file becomes `<db>`. If an older
  `.before-fresh` copy is there, it is replaced: one old copy is kept.
  `--no-keep` deletes the old copy after the swap.
* If a child fails, is killed or is stopped, the live database stays as it was.
  Its `<db>.fresh` file stays too. Run the same command again: the build
  resumes file by file and then swaps.
* Each child writes its output to `<db>.fresh.log`. The command prints one
  progress line per platform every 60 seconds (`--progress-sec <n>`): files
  done / total and an ETA. The total is the file count of the old database. At
  the end it prints one summary line per platform.
* Exit code: 0 when every platform was swapped in, 1 when any platform failed
  (that platform's old database is still live), 2 when the preflight refused,
  4 when `stop-now` stopped the run.

The preflight runs before anything is written. `--dry-run` prints it and stops:

| Check | Threshold | Result |
|---|---|---|
| A library database is held open (an engine, the IDE plugin, an editor) | the file cannot be opened without sharing | refused, exit 2. Run `drag-lint ide-release --seconds 900`, then `drag-lint stop-now --db <db>`, then run again |
| Another index run is writing a library database | its `.indexing.lock` | refused, exit 2 |
| Disk, per drive | the old size + 25 % for each new file (4 GB when there is no old database), minus what a part-built `.fresh` file already holds | refused, exit 2, when the free space is smaller |
| Free RAM | about 3 GB per child (the 1.67 run: two children together used about 5.5 GB working set) | fewer children at once, with a WARNING; one at a time when only one fits |

Set `DRAGLINT_FRESH_MB_PER_JOB` to change the 3 GB per child.

If the database is opened again while the build runs (you restart the IDE),
the build still finishes, but the swap is refused. The summary says
"built, NOT swapped". Release the database as above and run the same command
again: every file is up to date, so it only swaps.

**Older versions (before 1.68), or as a fallback.** Stop everything that holds
the database, move the old files aside, let the normal index command create a
new database, then decide about the old copy.

1. Stop what holds the database (see e). Close the IDE or hold its plugin, stop
   running engines:

   ```
   drag-lint ide-release --seconds 900
   drag-lint stop-now --dry-run
   drag-lint stop-now --wait 30
   ```

2. Move the old database aside. A SQLite database may have two side files,
   `-wal` and `-shm`; move all that exist. Example for Win64 (take the path
   from `resolve-dbs --platform win64`):

   ```
   $db = '<path to library-Win64-D13.sqlite>'
   foreach ($ext in '', '-wal', '-shm') {
     if (Test-Path -LiteralPath "$db$ext") {
       Move-Item -LiteralPath "$db$ext" -Destination "$db.before-fresh$ext"
     }
   }
   ```

3. Build the new one. The file is created empty and filled by the normal run:

   ```
   drag-lint index --all --only Library --platform win64
   ```

4. Check it, then decide about the `.before-fresh` copy:

   ```
   drag-lint info --json --db <library database>      # verdict: current
   ```

   * **Keep** it until you have worked with the new index; it needs the disk
     space of one library database (several GB per platform) and drag-lint opens only the database named in the manifest, so the copy is never used.
   * **Restore** it (the new build failed or was stopped for good): stop engines
     as in step 1, delete or move away the new files, then move each
     `.before-fresh` file back to its old name, `-wal` and `-shm` included.
   * **Delete** it once you are satisfied: `Remove-Item -Path
     "$db.before-fresh*"`.

An alternative that keeps the same file is `--rebuild`
(`index --all --only Library --platform win64 --rebuild`): it empties the
database of source rows first, then walks everything. We did not time it
against the fresh-file way; the measured speed-up above is for a fresh file.

### e. Win32 and Win64 in parallel

From 1.68, `index --all --fresh` (see d) runs the platforms in parallel for
you, from scratch. For an in-place update or re-parse, or on an older version:
the two platforms use two different databases, so two processes can run at the
same time: open two terminals and run one command in each.

```
drag-lint index --all --only Library --platform win32 --jobs 1
drag-lint index --all --only Library --platform win64 --jobs 1
```

Our 1.67 run used one job per platform. Notes:

* **Memory.** Plan on about 3 GB working set per process, about 5.5 GB for the
  two. On our machine free RAM fell to about 4 GB during the run.
* **CPU.** Each process is CPU-bound and uses about one core per job; two
  processes plus a Defender scan (see "After an upgrade" above) can keep the whole PC busy. Do not start a project index at the same time: projects wait for
  the library.
* **Close the IDE and the language server first**, or hold them:
  `drag-lint ide-release --seconds 900` stops the IDE plugin respawning
  `drag-lint.exe` for 15 minutes (`--status` shows the hold, `--resume` ends
  it), then `drag-lint stop-now --wait 30` asks running engines to close their
  stores. `--dry-run` lists them first. A run that is stopped this way ends
  within about a second (between files, or -- 1.69 -- inside a file or the calls
  stage with that work rolled back) and the same command resumes it.
* Do not run two commands for the SAME platform: they would share one database.

---

## Third-party library updates

Updating a large third-party suite (DevExpress and similar) changes many library
units at once, so the library index goes stale and needs a reindex:

```
drag-lint index --all --only Library --jobs 0
```

Expect a whole-database call-target resolve: new units bring new type names,
which is exactly the condition that declines the scoped pass. It will announce
itself with its reason. Budget accordingly, and let it finish.

## Internal verbs

`drag-lint` accepts a few verbs that `--help` does not list on purpose: they
are self-tests and diagnostics driven by the test battery or by another verb,
not part of the user surface. They are listed here so a name seen in a log or
a script can be looked up. The reasons are the ones the docs-sync guard keeps
in its `$UndocumentedOnPurpose` list.

| Verb | What it is |
|---|---|
| `selftest` | Umbrella self-test dispatcher (manifest-merge, glob, closure, dbselect, drift, ...) used by runners under `tests\` |
| `contrast-selftest` | Self-test for the hover contrast computation, driven by a test runner |
| `doc-facts-selftest` | Self-test for the doc-facts renderer, driven by test runners |
| `test-store-freshness` | Store-freshness probe used by a test runner; it needs `--db` and does nothing else |
| `dump-pp-lex` | Preprocessor lexer dump. The documented preprocessor verbs are `preprocess-file` and `pp-profile` |
| `dump-pp-eval` | Preprocessor expression-evaluation dump, paired with `dump-pp-lex` |
| `resolve-uses` | The diagnostic behind `check-unit --resolve-uses`; not a verb of its own |
| `convert-reemit` | The DFM re-emit stage of the conversion pipeline, driven by `convert-apply` and by test runners |
