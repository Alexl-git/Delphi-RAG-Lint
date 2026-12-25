# The drag-lint test battery

## What "the battery" is

The Delphi tester `tests\dltester\DLTester1.exe` (one process per test area) and every file named `run_*.ps1`
under `tests/`, found recursively. There is no list to keep in sync: `DLBattery.exe` finds both.

The driver is a compiled program (`tests\dltester\battery`). `tests\battery.bat` builds it (a few seconds, only
RAD Studio needed) and passes its arguments on.

```
tests\battery.bat                          # the RELEASE tier (serial)
tests\battery.bat --tier weekly            # the slow / environment-bound tier (scheduled weekly)
tests\battery.bat --tier all               # everything
tests\battery.bat --list                   # enumerate only, run nothing
tests\battery.bat --timeout-sec 300        # per-runner budget (default 300s)
tests\battery.bat --jobs 8                 # run concurrently (default 1 = serial)
tests\battery.bat run --include autodoc    # one test area, for a fast inner loop
tests\battery.bat run --run DLT.SelfTest   # tests by name
tests\battery.bat --help                   # every verb and option
```

From a fresh clone: `build\build_draglint_win64.bat -NoStage` (the engine), then `tests\battery.bat build` (the tester).

**Guards run under pwsh 7** (pwsh -File ...), not Windows PowerShell 5: the engine prints a stderr banner that PS5 turns into a terminating error under $ErrorActionPreference = Stop. The battery refuses to start (exit 2) when it has a script runner to run and finds no pwsh.exe.

The driver prints the denominator it enumerated **before** it runs anything, plus a
per-suite breakdown, so a shrinking battery is visible instead of silent. It exits 0
only when every enumerated runner passed; 1 = something failed, 2 = refused to start, 77 = everything was skipped,
so nothing was checked.

### `--jobs N` and the serial quarantine

**The default is 1, and the serial path is byte-for-byte the loop the driver has
always used.** It stays the reference every green claim in this repo is measured
against; `--jobs` is opt-in until it has earned more.

A runner that cannot share a machine opts out by carrying `# dl:serial: <reason>`
in its first 60 lines. The marker lives in the RUNNER, not in a list in the
driver, because "I cannot run concurrently" is a property of the runner -- a
driver-side list would drift the first time someone added one.
The test `DLT.Ps2604a.BatteryJobsGuard` (area ps2604a) fails if an `lsp_proxy` runner loses
its marker, or if the quarantine empties because the regex stopped matching.

Today the quarantine is exactly the three LSP proxy guards, which are documented
to have interfered with **each other while strictly serialised**.

**It is NOT "the runners that write the shared staged exe".** The note that asked
for `-Jobs` said eight runners write
`third_party\dll-win64\drag-lint.exe` and named them. Measured 2026-08-30: **zero
do.** Every one was a mention of `build_draglint_win64.bat` in a block comment or
a `Write-Host` advice string, or a `Copy-Item` pulling the tree-sitter DLLs *out*
of `dll-win64` into the runner's own scratch dir. The guard asserts that premise,
so if a runner ever does start staging the engine, it goes red rather than the
battery going quietly flaky.

When comparing a parallel run to a serial one, **compare the pass/fail SET, not
the count.** A parallel run that reports the same number while a *different*
runner failed is not equivalence.

### The count is not written down here, on purpose

**Run `tests\battery.bat --list` when you want the number.** The driver's
printed denominator is the only statement of the count that cannot go stale, and this
file deliberately does not compete with it. The constraint this document replaced failed
*because* it hardcoded "31 tests"; a different hardcoded number is the same defect
wearing a new value.

If you are tempted to quote one anyway, note that the honest answer depends on the
working tree. A clean checkout of this branch enumerates **178** runners; a tree that also
has the two deliberately-untracked prior-session regression runners
(`DLTester DLT.T4fs1.HoverCallsite`, `DLTester DLT.T4ds5.TypeatGenericMember`) enumerates
**180**. Both are correct. That is exactly why the driver reports what it found rather
than checking against a literal.

Full run: roughly **10 minutes** wall clock on the build box.

### Which failures are tolerated

**None.** Any non-pass blocks the commit.

## Why this file exists

Through six consecutive tasks of Auto-Document Phase 3, every "full battery green"
report covered only `tests/autodoc` + `tests/autotest` -- roughly **two thirds** of the
runners that existed. The rest were never run. Nine runners were red when the whole set
was finally executed on 2026-07-27, and only ONE of them was caused by that phase. The rest had been
red since **2026-07-01** (`lintconfig`, a deliberate config-semantics change the test
never followed), **2026-07-06** (three `refactor` runners, a `uses` clause the `-U` lists
never followed), **2026-07-08** (`ergonomics`, a new rule firing on an old fixture) and
**2026-07-10** (two `callresolve` runners). Nobody was cutting corners -- the battery
simply had no written definition, so an unstated one quietly became the definition.

Two rules follow, and they are the point of this document:

1. **The default is the whole release tier.** `--include` and `--exclude` exist for a fast inner loop
   while you are iterating; a task does not get to *report* on a narrowed run. Both raise
   a banner -- `SUBSET RUN` / `EXCLUSIONS APPLIED` in the header, and
   `*** NARROWED RUN -- this is NOT the full battery ***` in the summary, because a
   report usually quotes the summary. If you see either, say so.
   `--exclude` is the more dangerous of the two: `--include` collapses the denominator to
   something obviously small, while `--exclude` drops a handful from an otherwise-full run
   and leaves a count that still *looks* right.
2. **Exclusions are documented or they do not exist.** Nothing is excluded by default; a
   caller-supplied `--exclude` needs its reason in whatever report quotes the run.
3. **Never quote a runner count as a contract.** Read the driver's printed denominator.
   See "The count is not written down here, on purpose" above.

## What is *not* a runner

`.ps1` files under `tests/` that are **not** named `run_*` are helpers or scratch, and
are never executed by the driver:

| File | What it is |
| --- | --- |
| `tests/textindex/` | the string / caption fixtures of the text index (`messages.pas`, `captions.dfm`, `MSexceptions.sql`); the two design-spike scripts (`--selftest-fts5`, `--selftest-schema`) are retired into the DLTester twin DLT.Ps2514.TextIndex |

`tests/fixtures/T*.bat` are older batch fixtures, run one by one by the DLTester twin
`DLT.T5cs2.LegacyCliFixtures`; the compiled `T*.dpr` fixtures and the doctest sections are area `v260ps2610a`.

## Gotchas a new runner should respect

- **Capture stdout and stderr separately.** The engine writes
  `(loaded defaults from ...)` and `FTS5 probe: ...` to **stderr**. Folding them in
  with `2>&1` and then testing the first character of the result (`StartsWith('[')`,
  `Select-Object -Last 1`) is order-dependent: measured at ~4 failures in 40 runs.
  Use `2>$null` for any assertion about stdout's shape; keep `2>&1` only where the
  assertion is a substring match on stderr content (`WARN`, `SKIP`, size-guard).
- **Run from a neutral CWD** (`Push-Location C:\TEMP`) unless the test is about config
  discovery. From inside the repo the walk-up finds `C:\Projects\.drag-lint.json` and
  the engine emits that stderr preamble.
- **Don't pin a version literal.** the smoke twin (`DLT.T2h1.Smoke`, ex `DLTester DLT.T2h1.Smoke`) reads the expected version from
  `src/cli/DRagLint.CLI.pas`'s `VERSION` const; a hardcoded copy went stale twice.
- **Don't assert a total finding count** to prove one rule was disabled -- a later,
  unrelated rule firing on the fixture breaks it. Assert the rule-specific effect.
- **Bare `dcc64` runners must list the whole uses-closure in `-U`.** `src/core`'s
  `DRagLint.Core.Interfaces` uses `DRagLint.Preprocess.Types`, so `src/preprocess`
  is mandatory; omitting it is `F2613`, not a code defect.
- **Never invoke the engine by BARE NAME. `cd <dir>` then `drag-lint ...` runs a
  DIFFERENT BINARY.** `NoDefaultCurrentDirectoryInExePath=1` is set on this machine,
  so cmd does not search the current directory; the bare name resolves off PATH to
  `third_party\dll\drag-lint.exe` -- the frozen **Win32** build of 2026-07-05. It
  starts, it lints, and it answers with two-month-old rules: measured 2026-08-17 on
  ORM3 it reported **33,626 findings against the current build's 14,764**, with ~20
  `.scm` rules silently at zero. Nothing errors. Use `.\drag-lint.exe` or an absolute
  path; every suite here already takes `-Exe` and resolves it, which is why the
  battery never saw this. PowerShell is not affected (it requires `.\` anyway) --
  this bites `cmd /c` one-liners and anything copied out of a doc's "Reproducing"
  block. **2026-09-27: that Win32 exe was DELETED** (owner ruling). `third_party\dll`
  is still on the user PATH, so a bare name now FAILS ("not recognized") instead
  of silently running the old build. The rule is unchanged: use a full path.
- **For a LONG run, redirect through `cmd.exe` -- PowerShell holds native stderr
  until the process exits.** This is a harness rule, not an engine defect, and it was
  mis-attributed to the engine for two sessions
  (`INBOX-index-runs-are-not-resumable`). The engine already flushes: stdout once per
  file (`src/core/DRagLint.Core.Indexer.pas`, guarded by
  `DLTester DLT.T4cs2.IndexProgressFlush`) and every `resolve:` line
  (`DRagLint.Storage.SQLite.pas` `ResolveLog`). Measured on one 52 s index, sizes
  polled every second:

  ```
  cmd.exe    > 2>   out.log 128 -> 765 -> 2230 bytes within 4 s; err.log grew from t=1 s
  PowerShell > 2>   out.log 0 until an 8192-byte block
                    err.log 0 BYTES FOR THE ENTIRE RUN, 4462 at exit
  ```

  So `drag-lint ... > out.txt 2> err.txt` typed at a **PowerShell** prompt makes a
  healthy multi-hour index indistinguishable from a hung one -- which is how a
  working whole-DB resolve came to be filed as a hang. Use
  `cmd /c "... > out.txt 2> err.txt"` or `Start-Process -RedirectStandardError`, and
  poll the file. Short suites are unaffected and need no change.
- **Win64 is the target.** Per the v0.86 policy (user ruling 2026-07-05, see
  `src/delphi-plugin/DragLint.Plugin.ExeResolver.pas`), the IDE BPL is the only 32-bit
  artifact and every process the plugin spawns defaults to the Win64 CLI.
  `third_party/dll-win32/drag-lint.exe` is a frozen fallback, last built 2026-07-05 --
  do not point a runner at it.

## IDE tests

[Autopilot for Delphi](https://github.com/GabrielOnDelphi/Autopilot-for-Delphi) by [Gabriel Moraru](https://gabrielmoraru.com) is used
for the IDE tests as part of our test battery. It is not included in this repository. (The IDE tests join the battery in
1.70; they are not part of the 1.69 battery.)
