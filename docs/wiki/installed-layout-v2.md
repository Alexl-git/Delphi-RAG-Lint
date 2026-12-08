# Installed layout v2 (phases 1-2)

The installed layout v2 moves user data out of the program folder: the manifest to
`%APPDATA%\drag-lint`, logs and library DBs to `%LOCALAPPDATA%\drag-lint`. **Phase 1 only resolves
paths; phase 2 adds the one-time `manifest migrate`.** It is off by default, and nothing is moved
until you run `manifest migrate --apply` with the switch on.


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
2. **`%APPDATA%\drag-lint\drag-lint.json`**, only with `DRAGLINT_LAYOUT=v2` and only if the file exists.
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
a test folder also indexed every installed section (owner ruling 2026-12-06).

An engine copy that must not see the machine's `.drag-lint.json` (for example a private test copy run from a folder
below your projects) sets `"settings": {"ignoreLocalConfig": true}` in ITS OWN `drag-lint.json`: that engine then reads no
`.drag-lint.json` found by walking up from the working directory (neither for the manifest nor for the (loaded defaults from ...) defaults). Off unless set; the Config tool does not write the key.

## Move the manifest: `manifest migrate`

```
drag-lint manifest migrate [--apply] [--json]
```

Without `--apply` it only plans: it names the exe-side file, the roaming target and the name the old
file would get, and touches nothing (allowed with the switch off). With `--apply` and
`DRAGLINT_LAYOUT=v2` it writes `%APPDATA%\drag-lint\drag-lint.json` and then RENAMES the exe-side file
to `drag-lint.json.migrated-<yyyy-mm-dd>` (`-2`, `-3` when that name is taken). It never deletes and
never overwrites.

Every DB stays where it was: the written `outDir` is absolute (the exe folder when it was absent) and
every relative section `include` becomes absolute against the exe folder. Every other key is kept.

Exit codes: 0 migrated, would migrate, or nothing to migrate; 2 refused (the roaming file exists,
`--apply` with the switch off, an explicit manifest in effect, `%APPDATA%` unset); 1 failed. The
BPL-side copy is not touched (the plugin moves in phase 3).

## With `DRAGLINT_LAYOUT=v2`

- `register-project` and the manifest-rewriting verbs write the file the lookup answered. When no
  manifest exists anywhere, `register-project --apply` creates `%APPDATA%\drag-lint\drag-lint.json`.
- `%NAME%` references in `outDir` expand (an unset name, a lone `%` and `%%` stay literal). With the
  switch off `outDir` is literal, as before.
- A manifest read from `%APPDATA%\drag-lint` with no `outDir` puts DBs in
  `%LOCALAPPDATA%\drag-lint\library`; any other manifest with no `outDir` keeps them beside itself.
- The fatal log goes to `%LOCALAPPDATA%\drag-lint\logs`.
- `DRAGLINT_LAYOUT=v1` (or any value other than `v2`) is the flat layout; it stays the way back
  after the default flips.

Do not set the switch on a machine with the IDE plugin yet. The plugin still reads the manifest
beside the BPL or exe, so the two would disagree.

## Not in this phase

The plugin lookups (phase 3) and the installer changes (phase 4, behind the `LAYOUT_V2` build
define, off) come later. A VM test is owed before the default can change (phase 5).