# unwith

Removes a `with E do S` by writing `E.` before every bare identifier of `S` that `E`'s members declare. Reach for it when
you want a `with` gone and cannot afford a name silently changing meaning: an unprefixed member that an outer symbol also
names still compiles, and then reads the wrong thing.

## Running it from the CLI

```
drag-lint unwith --db <db> [--in <F> [--line <N>]] (--plan | --apply --project <X.dproj>)
                 [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <L>|none] [--exclude-under <dir>]... [--no-backup] [--json]
```

`--plan` writes nothing: for every `with` in the file (or, without `--in`, the project) it prints `candidate` or
`refused <kind>: <why>`; with `--in` also what each identifier becomes and what it binds to today. `--apply` writes the
candidates, and always builds them: `--apply --no-compile-gate` or `--no-compile` is exit 2 and writes nothing (2.10). Exit codes: 0 plan printed or applied; 1 the `--line` with refused, nothing to apply, or the gate or the proof
refused and rolled back; 2 a usage error or a failed rollback.

`--exclude-under <dir>` (repeatable) leaves every file under that folder out of a project-wide run, for example a generated
region that a regenerate would put the `with` back into. A file named with `--in` is never excluded.

Nested `with`: the innermost goes first; the outer refuses `inner-with-first`. Reindex and run again.

## What `--apply` proves

1. **Closure.** The target's type, its ancestors (through the platform library) and the helpers in scope decide prefix or keep.
2. **Index, before.** The ref the resolver bound at that position must agree, else `binding-conflict`.
3. **Compile gate.** Baseline build, write under backups, build again; any failure restores every file byte-identically.
4. **Index, after.** The rewritten project is re-indexed into a COPY of the DB, and every ref of every rewritten body must
   bind to what it bound before, else `rebind-after` and a rollback. The build cannot see this: the text compiles.

Reindex the real DB after a good apply; only the copy was written.

## What refuses

| kind | why |
|---|---|
| `null-type`, `no-type-row` | the index cannot name the target's type (ambiguous, or a type outside this index) |
| `unsupported-target-kind` | an interface, alias or pointer |
| `unresolved-ancestor` | an ancestor outside the project and the library may declare anything |
| `closure-conditional` | a conditional directive inside a project type of the chain: another configuration has other members |
| `multiple-targets` | `with A, B do` |
| `target-call`, `target-constructor`, `target-indexer`, `target-property-getter` | evaluated once by `with`, N times after |
| `target-cast`, `target-not-chain`, `target-unbound`, `target-not-variable`, `target-header` | not a plain, bound, one-line chain (`X as T` on a stable `X` IS accepted) |
| `cast-after-side-effect` | a call stands before the first use: a failing `as` would raise after it instead of before |
| `target-used-bare` | the body assigns or passes the target: `with` read it once, the rewrite would follow it |
| `target-field-reassigned`, `target-var-param` | a class-typed slot something else can rebind: a writer outside a constructor, destructor or unit section, an argument, an `@` |
| `conditional-in-body` | a conditional or include directive inside the statement |
| `inner-with-first`, `anonymous-method`, `asm-in-body`, `inline-decl` | a scope in the body that changes the answer |
| `invisible-member`, `nested-type-member`, `type-name-member`, `helper-ambiguous` | the name's binding, or `E.Name` being a rewrite of it, is not proved |
| `binding-conflict` | closure and resolver disagree |
| `stale-file`, `encoding-roundtrip`, `parse-error`, `no-facts` | reindex, or the file cannot be rewritten byte-faithfully |

## Limits

One build configuration is proved (the project's active one). The timing of a nil dereference in a target chain moves from
the `with` to the first use; a failing `as` is covered by `cast-after-side-effect`, a nil is not.

## From `lint --fix`

`drag-lint lint --fix --fix-rule with-statement --db <db> [--in <f.pas> [--fix-line <L>]] [--apply --project <X.dproj>]`
is the same run as `unwith`: without `--apply` it prints the plan, with it the gate builds and rolls back as above.
`--apply` without `--project` exits 2.

### Fix all (`lint --fix` without `--fix-rule`, the IDE's Fix all in unit) -- 1.52.2

The fix-all run fixes `with-statement`, `nested-with` and `with-hides-outer-symbol` one `with` per finding, and since
1.52.2 every such fix carries the same **after proof** as `unwith --apply`:

1. the plan's rewrite of that one `with` is written to a **copy** of the file in a fresh scratch folder (same file
   name, plus the sibling `.inc` files when the rewrite names an include) -- since 1.52.3 your source file is never
   written by the proof, also not on a dry run (up to 1.52.2 the rewrite went over the file and was put back);
2. the file's row in a **copy** of the run's `--db` is pointed at that copy, which is re-indexed into it (a child
   `drag-lint index <copy> --db <db copy>`, bounded at 10 minutes; the real DB is never written);
3. every ref of the rewritten body must bind to what it bound before. Only a proof that held hands the edit to the
   fix run; the copies are deleted either way.

A changed binding, or a proof that cannot run, **declines** the fix and prints one note on stderr:

```
drag-lint: note: with-statement fix at UwCases.pas:92 declined -- rebind-after: 1 of 3 ref(s) bind elsewhere after the rewrite, first: UwCases.pas:93:35 Count: UwTypes.TBase.Count|... -> UwCases.CaseSilentRebind.Count|...; the file is not changed
```

`after-proof-unavailable: ...` in place of `rebind-after` means the re-index failed (its log is named) or was cancelled.
The fix stays tagged *risky*: each `with` is proven alone, against the file as indexed. The compile gate (`--apply`
with a project) still runs on the combined edit afterwards. Guards: `DLTester DLT.T3s12.WithFixAfterProof`,
`tests\autotest\run_unwith_disk_proof.ps1` (no write event on the source during a dry run or a declined apply).

A **class** target needs its ancestors (`TObject` at least), so the fix-all run opens the platform library exactly as
`unwith` and the rename / refactor verbs do (since 1.52): every
`--library-db`, or with none the manifest's platform library, opened once per run and named by one stderr NOTE.
`--library-db none` declines every class target with `unresolved-ancestor`; record targets are still fixed. Without
`--apply` nothing is written; `--apply` writes through the compile gate. Covered by the regression tests.

## From the IDE: drag-lint > Refactor > Remove with Statement... (2.1)

The command opens the shared refactor dialog on `unwith --db <project index> --project <active .dproj>`. Fields:

| Field | Becomes | Prefilled |
|---|---|---|
| File | `--in <file>` | the unit in the top editor; empty = every with of the project |
| Line | `--line <n>` | the caret line, only when it holds a `with`; empty = every with in the file |
| Library index | `--library-db <db>` | the platform library the plugin already uses; empty = the engine default |

**Preview** runs the same command with `--preview-json` and lists, per file, the hunks `--apply` would write
(or the refusal, e.g. `rebind-after`). **Apply** is enabled only for a non-refused preview of the *current* field
values and runs the preview's own `apply_cmd` through the compile gate, then reloads the changed editors. A unit
with unsaved changes is refused (nothing is saved for you). The command is also in the editor context menu under
drag-lint > Refactor. The caret-line and field logic is covered by DLTester area `v210f11`.