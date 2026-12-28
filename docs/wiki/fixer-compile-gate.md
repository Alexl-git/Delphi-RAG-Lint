# extract-method and create-enum-helper through the compile gate

Since 1.52 `extract-method --apply` and `create-enum-helper --apply` build the
project before and after they write, without `--project` on the command line.
Before 1.52 they built only when `--project` was given; without it they wrote
unbuilt.

## Which project is built

The first that applies:

1. `--project <X.dproj>`.
2. The database's own project: a DB at `<dir>\_D-RAG\<base>.sqlite` belongs to
   `<dir>\<base>.dproj` when that file exists (the IDE passes `--db` only).
3. The project that names the unit: walking up from the edited unit's folder,
   the one `.dproj` whose text, or whose `.dpr` / `.dpk`, names the unit's file.

stderr names the project and how it was found:

```
extract-method: note: --apply writes through the compile gate of App.dproj (the project that names Foo.pas; --no-compile-gate writes unbuilt)
```

## What the gate does

* Build 1 fails: `REFUSED (dirty-baseline)`, exit 1, nothing written.
* Build 2 fails (the fix broke the build): every file is rolled back, exit 1.
* Both build: the files stay written (with `.BCK<n>` backups unless
  `--no-backup`), exit 0.

## No project found

```
REFUSED (no-project): extract-method --apply: no project builds C:\x\Foo.pas -- pass --project <X.dproj>, or --no-compile-gate to write unbuilt; nothing written
```

Exit 2. The same refusal is given when the nearest folder holds two or more
projects that name the unit (pass `--project` to choose one).

## Writing without a build

`--no-compile-gate` writes unbuilt, as before 1.52, and says so on stderr.

## A single file without a project and without an index (2.12)

`drag-lint lint One.pas --fix --apply` has no project to build. Since 2.12 the unit is compiled by itself, before and
after the repairs, in a temporary folder:

| Case | Result |
|---|---|
| It compiles before and after | written; `compiled by itself before and after: One.pas; no project was built, no project known`, exit 0 |
| It compiles before and not after | nothing is written to it; `REFUSED (does-not-compile)` with the first error, exit 1 |
| It does not compile before, or there is no compiler | only repairs that change no code are written (comments, white space, letter case); `not compiled: no project known; backup: One.pas.bak`. The others count as possible, reason `not-compiled` |
| `--no-compile-gate` | everything is written, nothing is compiled; `not compiled: no project known (--no-compile-gate); backup: ...` |

Other units of a program can still depend on what was changed. Build the project after it.

## Commands that never build

`convert-apply`, `font-replace` and `form-realign` change forms and code without a build, `uses-fix` compiles only the
unit. After `--apply` each says so on stderr in the same words: `not compiled: this command builds nothing, build the
project now; backup: ...`. The quick fixes of the editor are not built either; the editor can undo them.

## Limits

The unit is matched to a project by FILE NAME in the project text, so a
same-named unit in another folder can match. Before 1.66 the gate then built a
project the edit does not reach and kept the edit. Since 1.66 the gate proves
what build 2 compiled (see [Lint --fix through the compile gate](lint-fix-compile-gate),
"Build proof"): such a run is `REFUSED (not-compiled)`, exit 1, rolled back.

## 1.52 follow-ups (BK-GATE)

* `lint --fix --apply --db <db>` on a unit that no project builds is refused like the two verbs above:
  `REFUSED (no-project)`, exit 2, nothing written. With `--db` the project is the DB's own
  project or the one that names the unit; `--no-compile-gate` writes unbuilt. A loose file with no `--db`:
  see the next section (2.12).
* `extract-method --apply` listens for `drag-lint shutdown --db <db>`: the after-build is stopped, the files are
  rolled back, exit 1 (as `narrow-param` and `create-enum-helper`).
* A gated write says `.BCK backup written` (the gate keeps `.BCK<n>` copies), not `.bak written`. 2.5: `lint --fix --apply` is the exception: after a build that passes it removes its `.BCK<n>` copies and its `recovery.txt` block and says `(built; no backup kept)`; a failed rollback keeps both (see lint-fix-compile-gate).
* The IDE's Rename Symbol and Extract Method apply spawn gets a 300 s stall budget (a preview keeps 60 s); the gate
  builds the project twice, baseline and after, by design.
