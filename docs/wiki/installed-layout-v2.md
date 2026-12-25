# Installed layout v2 (the default since 2.1)

The installed layout v2 moves user data out of the program folder: the manifest to
`%APPDATA%\drag-lint`, logs and library DBs to `%LOCALAPPDATA%\drag-lint`. **It is the default since 2.1;**
`DRAGLINT_LAYOUT=v1` (or any value other than `v2`) keeps the old flat layout beside the exe. The engine
moves nothing by itself: an existing `drag-lint.json` beside the exe keeps answering until you run
`manifest migrate --apply` once.

## After an upgrade: the migrate note

A 2.1 engine that still reads `drag-lint.json` beside the exe (no `%APPDATA%\drag-lint\drag-lint.json` yet,
no explicit manifest, not an `"isolated": true` copy) prints one line on stderr per run:

```n drag-lint: note: installed layout v2 is the default since 2.1, but the manifest still sits beside the engine
 (<path>). Run "drag-lint manifest migrate --apply" once ... Nothing was moved.
```

`manifest where` shows the same as a `migrate: pending` line (JSON `migrationPending: true`). Run
`drag-lint manifest migrate --apply` once and the note stops; or set `DRAGLINT_LAYOUT=v1` to keep the flat layout;
or set `DRAGLINT_MIGRATE_NOTED=1` to silence only the note. Since 2.4 the note is also shown only once per exe-side manifest per machine (a line in `%LOCALAPPDATA%\drag-lint\migrate-noted.txt`), not on every command; `manifest where` keeps reporting the pending state. The setup runs the migration itself on an upgrade.


## See what this engine resolves

```
drag-lint manifest where [--manifest <path>] [--json]
```

Read-only. It prints the layout, the manifest file with its origin (`explicit`, `appdata` or
`exe-dir`), every lookup rung with whether it exists and is active, the log folder and the library
folder. It exits 0 even when the file does not exist.

## The lookup

1. **Explicit:** `--manifest <path>` (any verb that uses the shared flags), then `DRAGLINT_MANIFEST`.
   Honoured in both layouts. A missing file is reported and answers with no sections: it never falls
   through to another manifest. The flag reaches spawned index children.
2. **`%APPDATA%\drag-lint\drag-lint.json`**, in layout v2 (the default; not with `DRAGLINT_LAYOUT=v1`) and only if the file exists.
3. **`drag-lint.json` beside the exe.**

`--config <file>` still names one file for one verb and bypasses the lookup. Relative paths resolve against the folder
the file was found in.

## A local `.drag-lint.json` (1.67: replaces, never merges sections)

The first `.drag-lint.json` found walking up from the working folder is the local file. What it does depends on one
thing, whether it declares an `"indexes"` block:

* **With `"indexes"`:** its `outDir`, `exclude` and `sections` REPLACE the resolved file's whole `indexes` block.
  Sections are never merged: `index --all`, `impact --all-projects`, `resolve-dbs` and every other verb that walks
  sections see the local sections only, and a local section without `db` lands under the LOCAL `outDir`, never the
  installed one. One stderr line names both files (`drag-lint: note: <local> replaces <manifest> ...`), once per run --
  the workers of `index --all --jobs N` stay quiet.
* **Without `"indexes"`** (CLI defaults such as `db` or `rule`, or `settings` / `docs` keys only): the resolved file's
  sections stand; the local `settings` / `docs` keys override it key by key.

Precedence of the `indexes` block, highest first: a local `.drag-lint.json` that declares `"indexes"`, then the explicit
manifest, then `%APPDATA%\drag-lint\drag-lint.json` (layout v2 only), then `drag-lint.json` beside the exe.
`manifest where` shows the local file and its effect (`local:` line; JSON key `local` with `path`, `indexes`,
`effect`).

Before 1.67 a local file's sections were APPENDED to the installed ones (same name replaced), so `index --all` run from
a test folder also indexed every installed section.

An engine copy that must not see the machine's `.drag-lint.json` (for example a private test copy run from a folder
below your projects) sets `"settings": {"ignoreLocalConfig": true}` in ITS OWN `drag-lint.json`: that engine then reads no
`.drag-lint.json` found by walking up from the working directory (neither for the manifest nor for the (loaded defaults from ...) defaults). Off unless set; the Config tool does not write the key.

## Move the manifest: `manifest migrate`

```
drag-lint manifest migrate [--apply] [--json]
```

Without `--apply` it only plans: it names the exe-side file, the roaming target and the name the old
file would get, and touches nothing (allowed in either layout). With `--apply` in layout v2 (the
default; refused with `DRAGLINT_LAYOUT=v1`) it writes `%APPDATA%\drag-lint\drag-lint.json` and then RENAMES the exe-side file
to `drag-lint.json.migrated-<yyyy-mm-dd>` (`-2`, `-3` when that name is taken). It never deletes and
never overwrites.

Every DB stays where it was: the written `outDir` is absolute (the exe folder when it was absent) and
every relative section `include` becomes absolute against the exe folder. Every other key is kept.

Exit codes: 0 migrated, would migrate, or nothing to migrate; 2 refused (the roaming file exists,
`--apply` with `DRAGLINT_LAYOUT=v1`, an explicit manifest in effect, `%APPDATA%` unset); 1 failed. The
BPL-side copy is not touched (the plugin moves in phase 3).

## In layout v2 (the default)

- `register-project` and the manifest-rewriting verbs write the file the lookup answered. When no manifest exists, `register-project --apply` creates `%APPDATA%\drag-lint\drag-lint.json`. A `drag-lint.json`
  in a folder beside the engine's (an older version unpacked there) is not read by this engine: the command names it and
  leaves it alone; `manifest migrate --apply`, run with that copy, takes its projects over. A manifest
  that holds only settings, or an empty file, gets the missing `indexes` / `sections`; a file that is not valid JSON is
  refused by name and stays as it is.
- `%NAME%` references in `outDir` expand (an unset name, a lone `%` and `%%` stay literal). With the
  flat layout (`v1`) `outDir` is literal, as before.
- A manifest read from `%APPDATA%\drag-lint` with no `outDir` puts DBs in
  `%LOCALAPPDATA%\drag-lint\library`; any other manifest with no `outDir` keeps them beside itself.
- The fatal log goes to `%LOCALAPPDATA%\drag-lint\logs`.
- `DRAGLINT_LAYOUT=v1` (or any value other than `v2`) is the flat layout: the way back.

The IDE plugin asks the same resolver (phase 3), so plugin and engine read the same file in either layout.

## Setup

The setup installs layout v2 by default: a fresh install puts the starter manifest in `%APPDATA%\drag-lint`; an
upgrade from a flat install runs `manifest migrate --apply` for the installing user. `Build-Installer.ps1 -LayoutV1`
builds the old flat setup. A clean-VM check of install, migrate and `--target-compiler 5` is the owner's step
(`installer\VM-TEST-CHECKLIST.md` section L).

## Isolated engine copies (what "isolated" reads)

A private engine copy whose own `drag-lint.json` (beside the exe) holds the top-level boolean `"isolated": true` reads
ONLY that file: no `.drag-lint.json` found by walking up from the working folder (so no `(loaded defaults from ...)`
line, and no machine-wide `<parent folder>\.drag-lint.json`), and no `%APPDATA%` manifest. Only `DRAGLINT_MANIFEST` / `--manifest` can
replace it. Three ways to get the banner anyway, all setup mistakes rather than engine behaviour: the copy has NO
`drag-lint.json` beside the exe (then it is not isolated); the key sits inside `"settings"` or is the string `"true"`
(2.2 ISOGUARD: both now FAIL CLOSED, see below); or the exe run is not the copy you configured. Check with
`drag-lint manifest where --json`, which names the local-config effect (`ignored (isolated)`). Guards: DLTester area
`v170cfgiso` (isolated skips local defaults, with a non-isolated control that still loads them).

### Fail closed (2.2 ISOGUARD, owner decision)

* **A misplaced or mistyped `isolated` key isolates, loudly.** `"isolated"` under `"settings"`, or any top-level value
  that is not a JSON boolean (`"true"`, `1`), is treated as `"isolated": true` and prints one stderr warning per run:

  `WARNING: <file>: ... Treating this engine as "isolated": true (fail closed). Fix: write "isolated": true as a top-level key of that file, outside "settings" -- or delete the key.`
  Never silently as false. A top-level `false`
  stays false (no warning).
* **A stray engine never writes a db a defaults file chose.** An engine whose exe is NOT in a repo's deployed
  `third_party\dll-win32` / `dll-win64` folder and that is not isolated refuses to WRITE (`index`, and
  `repo migrate --apply` on a repository the `"project"` key chose) a target that came from a machine-wide
  `.drag-lint.json` in a parent folder of the project: exit code **2**, stderr
  `ERROR: index: refusing to write -- the "db" key of <file> chose the target ...`, nothing written. Pass `--db <file.sqlite>` (or `--repo`) explicitly, or make
  the copy isolated. Reads, an explicit `--db`, a deployed-layout engine and an isolated engine are unaffected.
  Guards: DLTester area `v220isoguard` (each refusal has a writing positive control).

  An engine that setup installed is never stray: its exe folder is under Program Files / Program Files (x86) / `%LOCALAPPDATA%` (but not `%LOCALAPPDATA%\Temp`), and it writes a defaults-file db as before. A real `%APPDATA%\drag-lint\drag-lint.json` alone exempts nothing: the exe folder must be an install root (2.3 ISOGUARD2).

  **2.3 ISOGUARD2: the same refusal covers every other verb that writes a defaults-file db** -- `purge-locals`, `fb-snapshot`, `refresh-findings`, `reconcile-project` (with a db), `compile-check` and `test-store-freshness` stop with exit **2** (`ERROR: <verb>: refusing to write -- the "db" key of <file> chose the target ...`). `proptree` keeps answering from that db but skips its write-back memoization and says so (`NOTE: proptree: write-back skipped ...`). An explicit `--db` and an installed or isolated engine are unaffected. Guards: DLTester area `v230isoguard2`.
