# Lint --fix through the compile gate

Since 1.51 `lint --in <f> --fix --apply` writes through the compile gate BY DEFAULT whenever `--project` names an
existing `.dproj` (1.47-1.50: opt-in with `--compile-gate`). It is the gate `unwith`, `rename` and `redundant-cast` use:

1. **Build 1** (before the write) keeps ALL its messages: errors, warnings and hints. Any error stops the run:
   `REFUSED (dirty-baseline)`, every error line of build 1 on stderr, nothing written.
2. The fix is written all-or-nothing (with `.BCK<n>` backups and a `recovery.txt` block while the write is in flight).
3. **Build 2** (after the write): any error rolls every file back, `REFUSED (compile-error)`, every error line on stderr.
4. **Backups (2.5).** A write that BUILT keeps nothing beside the source: the `.BCK<n>` copies are removed and `recovery.txt` goes back to what it was (deleted when the run created it). The summary says `(built; no backup kept)`. A write that fails is rolled back by the gate, which restores every file and removes the backups; a rollback that itself FAILS (a locked or read-only file) keeps the `.BCK<n>` copies and the `recovery.txt` block that names them, prints `the rollback FAILED ... recovery.txt names the backups` and exits 1 -- restore from them by hand. `--no-backup` writes neither. Other gated verbs (`extract-method`, `create-enum-helper`, `cycles --fix`) keep their `.BCK<n>` copies after a successful write, as before.
5. On success the warnings and hints of build 2 that build 1 did not have are reported as **new**. They are matched
   by file, code and message text, never by line number, because the fix moves lines.

```
drag-lint lint --in <f.pas> --db <db> --fix --apply --project <X.dproj> [--compile-gate | --no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project]
```

stderr, for a fix that removes `LCount:= LCount;`:

```
compile gate: build 1 (before the write): 0 error(s), 1 warning(s), 2 hint(s)
compile gate: build 2 (after the write): 0 error(s), 0 warning(s), 2 hint(s)
compile gate: 1 new warning(s)/hint(s) after the write:
compile gate: new: GtUnit.pas(18): H2164 Variable 'LCount' is declared but never used in 'Probe'
compile gate: 2 warning(s)/hint(s) of build 1 are gone
```

`--no-compile-gate` writes without building; `--compile-gate` together with it is exit 2. `--fix-rule` with `with-statement`,
`nested-with`, `with-hides-outer-symbol` or `redundant-cast` is always built and refuses `--no-compile-gate` with exit 2.
The same holds for every command that writes sources (2.10): a flag about the build, the backup or the dry run that the command would ignore
(`--no-compile-gate`, `--no-compile`, `--compile-gate`, `--rsvars`, `--build-timeout`, `--build-in-project`, `--no-backup`, `--dry-run`, `--plan`, `--diff`) is refused with
`ERROR: <command> cannot take <flag>: <reason>. Nothing written` and exit 2. Other verbs that write through
the gate (`create-enum-helper`, `extract-method`) print the same `compile gate:` lines.

Exit: 0 applied and built, or nothing to fix. 1 the gate refused (a baseline that does not build, or a fix that breaks the
build): `REFUSED (compile-error)` and every dcc error line on stderr, every file byte-identical. Also 1 (2.14), with a build or
without: the writer refused every edit, for example because a new name has a letter that the code page of the file lacks, or
because the file changed since it was read; the reason is on stderr and nothing is written. Also 1 (2.16; it was 0): a rename was refused
(`autofix: rename refused -- ..`), or a change was left out; the other changes are written, and the summary counts them. A write-protected file is
`REFUSED (write-protected)`, exit 1, before the first build; without a build it is `error[write-protected]`, exit 2. No file is written then. 2 bad flags:
`--compile-gate` needs `--fix` and an existing `--project <X.dproj>`; `--compile-gate` with `--no-compile-gate`.

Without `--project` (or with one that is not an existing `.dproj`) nothing builds, as before.

## Where a check build writes (2.12)

The builds of this gate, and of every other command that checks a rewrite with a build (`cycles --fix`, `rename`, `unwith`, `move-member`, ...),
write into temporary folders that are deleted afterwards. Your own exe, bpl, dcp, dcu and C++ files stay as your last build left them. Before 2.12
each check replaced them, ran your build events, and could count up the build number in the `.dproj`.

| Output | In a check build |
|---|---|
| exe, dll, bpl, dcp, bpi, dcu, hpp, obj, xml docs, `.res` | go to a temporary folder |
| `<Project>.dres`, `<Project>Resource.rc`, `.tlb` | msbuild insists on the project folder: they are put back with their old content and time, or deleted when there was none |
| pre-build, pre-link and post-build events | do not run; one line on stderr names them |
| build number (`auto increment`) | not counted up |

**Platform.** `--platform`, else the platform the project itself says (`<Platform>` in its `.dproj`), else Win64. Before 2.13 it was
Win64 whenever none was given, so a project for Win32 alone was refused with `dirty-baseline`, also from the dialogs in RAD Studio.

A package that needs another package of yours still finds its `.dcp` in your folders. When one run builds several projects, the later ones use what
the earlier ones have just built.

Two things cannot be moved, and then **nothing is built and nothing is written**; the command stops with `REFUSED (own-output)` and names the place:

* a compiler switch with a folder in *Additional options to pass to the compiler*: `-E`, `-LE`, `-LN`, `-N0` and the like;
* a build step written into the project file by hand: a `<Target>` that copies, deletes or runs something and belongs to the build.

`--build-in-project` builds as the project says: its own folders, its events, its steps. Use it when you are asked to, or when the check build misses
a file that a pre-build event makes; the message says so. It overwrites your output like a build in RAD Studio.

A `.dpr` or `.dpk` alone cannot be built by msbuild: `X.dpr has no .dproj beside it, and the check build needs one`. Open the program in RAD Studio
once, it writes the file. A project of Delphi 5 to 2006 (`.dof`, `.bdsproj`) needs the same step.

## One file that does not compile (2.1)

When a fix pass rewrites SEVERAL files and build 2 fails only on some of them, the gate does not refuse the whole pass:
it rolls back, leaves out the edits of every rewritten file that a build 2 error line names, and retries ONCE with the
rest. Each left-out file gets one stderr line, and the summary counts it:

```
LEFT OUT (compile-error): lint --fix: C:\src\FgC.pas: FgC.pas(16): E2010 Incompatible types: 'Integer' and 'Char'
compile gate: retry without 1 file(s): 6 edit(s) left
autofix: applied 6 edit(s) across 2 file(s), 1 edit(s) in 1 file(s) left out (compile error)
```

Exit 0 when the retry builds; with `--json` the findings of a left-out file say `"applied": false`. The pass is still
refused, exit 1, as before, when no error line names a rewritten file (a file broken only through ANOTHER file's edit),
when every rewritten file is named, or when the retry fails too (`REFUSED (...) ... (retry without the left-out file(s))`).
A pass that builds costs the usual two builds; a retry adds two more.

A **naming rename** (the casing and prefix fixes, which rewrite a declaration and every use) is gated even with
`--no-compile-gate`; stderr says
`naming renames are written through the compile gate of <X.dproj> even with --no-compile-gate`. Guard: `tests\autotest\run_naming_fix_gate.ps1`.

## Build proof (1.66)

A clean build 2 proves nothing when the project does not compile the rewritten unit (a sibling copy, a unit outside
the project, a same-named unit found first on the search path). Before 1.66 the gate kept such a rewrite, even one
that does not compile at all. Since 1.66 every gated verb (this one, `extract-method`, `create-enum-helper`,
`narrow-param`, `redundant-cast`, `unwith`, `rename`, ...) proves it:

* For build 2 each changed `.pas` / `.dpr` / `.dpk` gets one `{$MESSAGE HINT 'dlgp-...'}` line at its very top. No
  other file is touched. The gate builds with `msbuild /t:Build /p:DCC_Hints=true`: the whole closure is compiled and
  a project that hides hints shows them, so a missing hint means the unit was not compiled.
* Every hint in the log: `compile gate: proof: build 2 compiled every rewritten source file (N)`.
* A rewritten file's hint missing: `REFUSED (not-compiled)`, the files named, exit 1, rolled back.

The lines come out again before the run ends; the proof hints are never counted in the build 2 line or reported as
new. `.dfm`, `.inc` and other non-source files carry no proof (an `.inc`'s includer may switch hints off). Since
every gate build forces `DCC_Hints=true`, a project that hides hints now sees them counted in builds 1 and 2 alike.

## Example

A rule fixes `Take(AWalk as TObject)` to `Take(AWalk)`. When `AWalk` is an interface that removes the only way to its
instance and the unit no longer compiles (E2010). With `--no-compile-gate` `--apply` writes it. With the gate (the
default with a `.dproj`) the run exits 1, names the error and leaves the file as it was. Guard: `tests\autotest\run_lintfix_compilegate.ps1`.

A check without a build, before anything is written: [--verify-edits](verify-before-write).
