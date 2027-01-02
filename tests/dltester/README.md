# DLTester -- the Delphi test battery (white-box)

Plan: PLAN-DTEST (lane folder `lanes\v163\DTEST`), owner answers DT1-DT7: the whole battery moves to
Delphi tester exes `DLTester1.exe`, `DLTester2.exe`, ... that link the engine units (route W).
This folder is the harness (DTEST0, 1.64) plus the first proof twins.

## Layout

| path | owner | what |
|---|---|---|
| `DLTesterN.dpr` | INT | one tester exe: the engine unit list (generated include), `common\`, and ONE line per area manifest |
| `common\DLT.*.pas` | DTEST0, then INT | harness: `DLT.Engine` (in-process verb run), `DLT.Process` (spawn + Job Object), `DLT.WorkDir`, `DLT.Json`, `DLT.Paths`; hygiene (DTEST-HYG 1.66): `DLT.Temp`, `DLT.Results`, `DLT.Progress`, `DLT.RunLogger` |
| `areas\<area>\DLT.Area.<Area>.pas` | the lane of that area | area manifest: `uses` every test unit of the area |
| `areas\<area>\DLT.<Area>.<Name>.pas` | the lane of that area | one DUnitX fixture class per replaced runner |
| `battery\` | DTEST-ORCH | `DLBattery.exe`, the driver: builds the tester (`build`), makes the helper programs (`prepare`), runs tests (`run`) and the whole battery |

## Running

`tests\battery.bat` builds the driver when a source of it changed (`DLBattery.exe is-current`) and passes the arguments on; the exe is `tests\dltester\battery\Win64\Debug\DLBattery.exe`.

```
tests\battery.bat build                                         # once (incremental ~10 s; a cold build compiles the engine)
tests\battery.bat run --no-build --include selftest             # one category, one process
tests\battery.bat run --no-build --include ported --exe <drag-lint.exe>   # against a given engine: exe mode
tests\battery.bat run --no-build --exe <drag-lint.exe>          # every category, 4 processes at once
tests\battery.bat run --plan-only                               # print the shard plan, run nothing
tests\battery.bat run --no-build --shard-jobs 2 --categories selftest,ported   # just these categories (no catch-all)
tests\dltester\Win64\Debug\DLTester1.exe --include:ported --exitbehavior:Continue   # DUnitX console directly
```

`run` prints `[PASS]` / `[SKIP]` / `[FAIL]` lines and exits 0 (green), 1 (a failure), 2 (refused), 5 (a name matches nothing) or 77 (only skips: nothing was checked).

`--exe` / `DLTESTER_ENGINE_EXE` = the black-box engine for process-route tests; default the tree's
`src\cli\Win64\Debug\drag-lint.exe`, then `third_party\dll-win64\drag-lint.exe`.

`DLTESTER_ENGINE_MODE=exe` (1.68 GATE-B, DTEST-PARITY P4) turns every `TDLEngine.Run` into a spawn of that engine
(same argv, work dir and environment, same `TDLRunResult`); unset or `inproc` = in-process (the fast developer mode);
any other value raises `EDLEngineMode`. The release battery runs exe mode (owner Q5): `DLBattery.exe run` with no filter
sets it itself, writes one fresh results file for the whole run and starts shard `parity` after every other shard, so parity rule
P4 checks complete evidence of that build (before, nothing set the mode and P4 only SKIPped). `--engine-mode inproc` = the fast
full run, without P4. In a run of some areas P4 is skipped, unless `DLTESTER_P4_RESULTS` names a results file to judge. Exe mode needs an engine built
from the same tree: `build\build_draglint_win64.bat -NoStage` in a lane worktree.
## Temp, results, progress (DTEST-HYG, docs\PLAN-dltester-temp-hygiene-and-progress.md)

* ONE temp root per run: `%DLTESTER_TEMP%\<runId>` (default `%TEMP%\dltester\<runId>`, runId = `yyyymmdd-hhnnss-<pid>`).
  Never in the user temp folder (`AppData\Local\Temp`): when TEMP or `DLTESTER_TEMP` points there, DLTester and DLBattery use `\TEMP\dlt` on the
  drive they run from, and their children too (`TDLTemp.LeaveUserTemp`).
  TEMP / TMP / DRAGLINT_TEMP of the tester and every child it spawns point at `<root>\tmp`; the run end deletes the root.
  Crashed runs (dead pid, older than 1 h) are swept at the next start.
* Scratch folders: `TDLTemp.NewTestDir(Fixture, Test)` (deleted when the test ends green; a folder made in
  `[SetupFixture]` when the fixture ends) or `TDLWorkDir.New` (under `<root>\work`, deleted at the latest at run end; `TDLWorkDir.Drop` hands it back, and it
  goes when the test or fixture ends green). A test that needs a folder gone at once calls `TDLTemp.DeleteTree`.
  Never a bare TEMP path: `DLT.T4as5.V166DtestHygNoBareTemp` fails on one (`// dl-hyg:ok <why>` for fixture TEXT).
* The folders of a FAILED test or fixture stay: the run prints `DLT.Temp: kept n work folder(s) of red tests under <root>`. The first run that starts
  48 hours after the end of that run deletes them (`TDLTemp.SweepKept`): only folders with the runner's own marker `dltester-kept.marker`, never through a junction; one that cannot be deleted is named. `DLTESTER_KEEP_TEMP=0` deletes them like the green ones.
* A delete never follows a junction or symbolic link, and a folder that cannot be deleted never makes a green test red.
* Compiler gate (`TT4eDcc.Slot`, semaphore `Global\DLTester.T4e.DccSlots.2`): `DLTESTER_DCC_SLOTS` = slots (1..64; default
  Max(3, Min(cores/4, RAM GB/4)), 8 on a 32-core / 96 GB box); `DLTESTER_DCC_MAX_WAIT_S` = the gate budget (default 600 s,
  per twin between `BeginTwinBudget`/`EndTwinBudget`). A wait prints `DLT.T4e.Dcc: waiting for a dcc slot (n/m slots held,
  k dcc on the machine) since hh:nn:ss` on stderr, again every minute; past the budget the test fails naming both variables.
  The semaphore keeps the size of its FIRST creator: testers with different `DLTESTER_DCC_SLOTS` share that size.
* A folder `TDLWorkDir.Drop` cannot delete is REPORTED: `DLT.Temp: undeleted <dir> -- left: <what>` on stderr and
  `undeleted: ...` in that test's results-line message (a cwd inside it or another process's handle holds it).
* Results: one line per test appended to `%DLTESTER_RESULTS%` (default `<base>\results.tsv`), framed by RUN-START / RUN-END;
  detail past 200 characters in `failures.log` beside it (4 KB per test); rotated past 20 MB, 3 kept.
  A tester's test line has 10 columns: the 8 of the plan, then `engine_spawns` (children started through DLT.Process
  during the test) and `engine_inproc` (in-process `TDLEngine.Run` calls); RUN-START ends `engine=inproc|exe`.
  Lines of the PowerShell battery keep 8 columns: readers accept both. Parity rule P4 reads these columns;
  P5 (no twin spawns PowerShell) reads `tests\dltester\parity\PWSH-ALLOW.tsv` (area `parity`).
* Skips: DUnitX has no `Assert.Ignore`, so a test that did not check anything ends with `Assert.Pass('SKIP: <why>')` (or records its check as
  `FRec.Add(Id, True, 'SKIP: <why>')`). `DLT.RunLogger` books every pass WITH a text as SKIP (results line, RUN-END `skip=`) and names it on stderr
  (`DLT.Skip: <Fixture>.<Test><TAB><why>`); `DLBattery.exe` prints `[SKIP]` instead of `[PASS]` and end the summary line with
  `skip=<n>`. A skip does not fail the run. Guard: `hyg` THygSkipVisibleTests.
* Progress: `<root>\progress.json` after every test; `DLTester1.exe --status [--pid N]` asks `\\.\pipe\dltester-<pid>`
  (exit 1 = nothing running); the pipe request `stop` ends the run after the test in flight (exit 4).

## Crash evidence, and the 32-bit engine (2.14)

* **An engine that ends with 0xC0000005** leaves its command line, exit code, stdout, stderr and work folder in
  `%ProgramData%\drag-lint-tests\crashes\av-<time>-p<pid>-<tag>\` (`DL_CRASH_KEEP=<folder>` for another place); the red
  check names it. At most 20 cases (the oldest goes), 3 per tester process, 50 MB of work files per case; `run.txt` names
  what was left out. Unit `DLT.CrashKeep`.
* **An engine that ends with exit code 0 and writes nothing** (no text on either stream, no `--output` file) has given no
  result. The test is red with `ENGINE WITHOUT OUTPUT` (`TDLCrashGuard.SilentReason`; 2.16). Asked of `index`, `lint`, `lint-all`,
  `query` and `sql`, which always write; other verbs print rows only and can have none (`migrate-dbs` with nothing to do).
* **A window test that stands still ends after three minutes** (2.16): no processor time and no program that came or went.
  The red text has the texts of its windows and the folder `stuck\stuck-<time>-<pid>-<tag>\` beside `crashes\`, with
  `windows.txt` and one picture per window (20 cases stay). `DLTESTER_STUCK_SEC` = the limit. Unit `DLT.GuiWatch`.
* **`--exe <32-bit drag-lint.exe>` works.** The tester is a 64-bit program, so it reads an index with its own
  `sqlite3.dll` (`TDLCompanions.Sqlite64`), never with the one beside a 32-bit engine. A new test that loads a DLL, or gives
  one to a 64-bit test program, takes the folder from `TDLCompanions.Folder64`.
* **Firebird:** `TDLFbScratch.Embed` makes the private root and, for a 32-bit engine, a second one in its folder `x86` (from
  the `WOW64` folder of the installed Firebird 4). `TDLProcess` gives a 32-bit child that one and a 64-bit child
  (isql, a test program) the root. An engine copy that stands beside its client goes into `TDLFbScratch.EngineDir`.
  Do not make your own root. Without `WOW64\plugins\engine13.dll` these tests skip and stderr says `MISSING-INPUT`.
* **An index that tests only read** is made once per run: `TDLSharedFixture.LintProject('<folder>')` gives the index of a folder of `tests\lint-project`, `TDLSharedFixture.Folder(name, make)` any other folder (`common\DLT.SharedFixture.pas`). The tester processes of one run share it (`DLTESTER_SHARED_DIR`, set and deleted by `DLBattery.exe`). A test that writes into one makes the next reader red; a test that edits its sources makes an index of its own.
* **Where does the time of an area go?** `DLTESTER_PROCESS_LOG=<folder>`: every tester writes one line per program it started, with run time and processor time, children included (`common\DLT.ProcessLog.pas`).
* **Copying a DLL of the tree:** `TDLCompanions.CopyShared` waits while another part of the battery holds the file.
* **A built program of the tree** (a data module, the conformance suite): use it only when
  `TDLCompanions.IsOfThisVersion` says so, else build it again.
* The end of a battery run names every new entry of EurekaLog's `.el` files of this account (`DLB.ELog`). It is
  information and does not turn the run red: other programs write there too.
## Area registration guard (AREAREG25)

`areas\selftest\DLT.SelfTest.AreaReg.pas` (category selftest): an area folder that declares a fixture must have its `DLT.Area.*` unit listed in `DLTester1.dpr`; every fixture unit of an area folder must be named in its area unit; and in a full run (no filter, exe mode) every area folder must have run at least one test, unless `AREAREG-ALLOW.tsv` lists it with a reason. Without these a folder or fixture that is not wired in is silently found 0 times. Data-only folders (PARITY.tsv ...) are not areas.

**Test projects.** `areas\v280testprojects` compiles every tracked test `.dpr` / `.dpk` (below a `tests` folder, fixtures and areas excluded) with all source folders on the unit path. A project that cannot compile there needs a line `project<TAB>reason` in its `NOT-BUILT.tsv`; a listed one that compiles again fails too. The same area (`UnitLists`) requires every program and package outside fixture data to list, in its `.dpr` / `.dpk` (and in a `.dproj` that lists units), every repository unit it reaches through uses; exceptions: `UNITS-ALLOW.tsv`. It reads text only and counts every conditional branch. `tests\battery.bat unit-lists --apply` writes the missing entries (same code, `common\DLT.UnitLists.pas`), so after a merge that conflicts in unit lists take either side and run it again.

## The lists of check names

`tests\dltester\checks\<category>.txt` holds the name of every check of a category. After a run of whole categories
`DLBattery.exe` compares what ran with the lists: a listed check that did not run is red ("Lost"), a check that is in no
list is a NOTE. After you add, rename or remove a test on purpose, build and run `DLBattery.exe run --update-checks`: it runs
no test, prints every added and removed name and rewrites the lists; commit them with the test. The names come from the
tester itself (`DLTester1.exe --list-checks <file>`). Rules: `battery\README.md`.

A preprocessor oracle is used by category `misc` only. Without it those tests are skipped with that reason; when
`DRAGLINT_PP_ORACLE` names a folder without one they are red. The run and the battery report count skips by reason.

## Rule-disable hook (ABSCTRL26)

A test that asserts "finding X is absent" passes as well when the rule is off or broken. `DLTESTER_RULES_OFF=<id1,id2,...>` makes every `lint` / `lint-all` call (in-process, `TDLEngine` exe mode, and a `drag-lint*` child of `TDLProcess.Run` / `RunStdIn`) carry `--disable <ids>` (merged into an existing `--disable`); other verbs and non-engine children are untouched (`TDLProcess.WithRulesOff`, pinned by `DLT.SelfTest.RulesOff`). Run an area with the rules it tests switched off: it must go RED (its positive controls fail); an area that stays green is vacuous or does not depend on a rule. The area-to-rules map and the measured red counts are `parity\absence-controls.tsv`. Not set in any normal run; calls that bypass `TDLProcess` (a hand-made CreateProcess, `TDLAsyncProcess`) are not covered.

## Two routes

* **In-process (`TDLEngine.Run(['verb', ...], WorkDir)`)** -- the default. Same exit code, stdout and
  stderr bytes as the CLI process; compiled rule queries are shared across runs
  (`TQueryRuleLoader.ShareCompiled`), so a second `lint` costs ~0.15 s instead of ~1.3-3 s.
  The tester is an in-process HOST: the engine opens no control channel there (`SetInProcessHost`, 1.66), so a
  `stop-now` / `shutdown` from another session cannot end the run (`hyg` DLT.Hyg.StandDown).
  Not for: verbs that `Halt` (`glob-selftest`, `ignore-selftest`), anything about the control channel,
  verbs that read stdin (`serve`, `lsp`), and contracts about the process itself (start-up cost,
  closed pipe, exit-on-parent-death). One Run at a time per process.
* **Process (`TDLProcess.Run(exe, [...], WorkDir, TimeoutMs)`)** -- the only place that spawns. Job
  Object: a timeout kills the whole tree.

## Porting a runner (the twin rules, PLAN-DTEST 4.2)

1. One fixture class per runner, `[Category('<area>')]`; the unit's DocInsight `<remarks>` names the
   replaced `.ps1` and the check count (`N checks -> N tests`).
2. Same assertions: one `[Test]` per `Check` line of the runner; shared work in `[SetupFixture]`.
   Every negative assertion keeps its positive control.
3. RED-flip: flip one expectation, build, see the test fail with the expected message, restore.
4. Time old runner vs twin (serial) and say so in the commit.
5. The old runner is deleted only in a LATER commit, after its twin was GREEN in a full battery.

## Slicing across parallel lanes (DTEST.1 and later)

* A lane owns one or more `areas\<area>\` folders and edits nothing else; its manifest
  `DLT.Area.<Area>.pas` lists its units, so two lanes never touch the same file.
* A new area = one line in a `DLTesterN.dpr` (INT). Areas are grouped into testers by build time
  and run time; every tester links the whole engine, so more testers = more build cost, not less.
* Battery shards = DUnitX categories (`--include <area>`), one process each, run in parallel
  after ONE build in the prepare step.
  `DLBattery.exe` does it: with neither `--include` nor `--run` it enumerates the
  `[Category('x')]` attributes under `areas\`, runs at most `--shard-jobs` (default 4) DLTester processes at once, each with its own
  XML / console log / work folder and the `--timeout-min` cap, plus one catch-all `--exclude:<every category>` shard for tests
  without a category. Output: the usual `[PASS]`/`[FAIL]` lines, one `DLTESTER <Tester> shard=<cat> ...` line per shard and a
  `shard=all` total; exit = the worst shard code. A shard that selects 0 tests is fine when sharding. The shards share
  `%DLTESTER_RESULTS%` (file lock) and the temp base (run roots are per pid); a new category needs no edit here.
* Fixture data stays where it is (`tests\<area>\fixtures\...`); read it through `TDLPaths.Repo`.

## Jobs inside a test

A test that starts engines or compilers side by side uses `TDLWorkers.Run` (`common\DLT.Workers.pas`), not a thread pool: it multiplies with the shards beside it.
The limit for one tester is `DLTESTER_WORKERS`. `DLBattery.exe` sets it: `--workers N`, else the value it was started with, else the processors divided by
`--shard-jobs`; with `--shard-jobs 1`, and for a tester started by hand, it is 4.

## Time limits

A fixed limit that is missed on a full machine says nothing about the product. The helpers in `common\DLT.UnderLoad.pas`; do not raise a limit instead:

- `TDLUnderLoad.Measure` (`TC4Rec.Timed`, `S3Timed`): a red group is measured again, with the SAME limits, only when the processors were at 85 % or more
  during the red run, five runs at most. A red on a free machine and a lasting red stay red. Each repeat prints `DLT.Note: REPEATED ...`, also in a green run.
- `TDLUnderLoad.WaitUntil`: a wait for an event. Its limit begins again while the machine is full, five times at most. `DLT.GuiDriver` waits with it.
- `HoldUntilSeen`: for a test that looks at a running engine a number of times. The engine's test seam holds the step longer until there were enough looks.

- The lint phase budget (`DLT.T220psf22f.LintPhaseBudget`) compares with the frozen release 1.62 on the same file at the same moment when its seconds are over the limit.

Better than all: wait for an event, not for a time (`DLT.T5cs3.ProcrunStanddown`: the child says that it is ready, then the cancel comes).

## Battery prerequisites, inputs, shard caps and `--include` (BATTERYPREREQ25)

The data file `tests\dltester\battery\battery-inputs.tsv` names everything git does not hold, and `DLBattery.exe` checks it before it
starts a runner:

| kind | meaning | when absent |
|---|---|---|
| `prereq` | a built artifact a runner cannot start without (engine, `DLTester1.exe`, `stub-engine.exe`, `LspStubServer.exe`, `drag-lint-switch.exe`, `drag-lint-open.exe`, `calls.sqlite`) | ONE list (what, where, who makes it), exit 2; `--allow-missing-prereqs` overrides |
| `input` | optional data a twin SKIPs without: `DLTESTER_DFMAB_BASEDLL` (old `tree-sitter-dfm.dll`), `CLIENT-Micronite2027.sqlite`, `GlyphDecodeCheck.exe` (needs DevExpress) | its own `INPUT-MISSING` block in the summary, the SKIPs it caused tagged, banner `GREEN BUT INCOMPLETE`; `--strict-inputs` makes it red |

Each row has a scope (the runners that need it): a run narrowed with `--include` to one runner does not demand the DLTester exes.
`DLBattery.exe prepare` builds the exes and provides the inputs under
`%DL_BATTERY_INPUTS%` (default `C:\TEMP\battery-inputs`): it copies the old `tree-sitter-dfm.dll` from beside
`DRAGLINT_OLD_EXE`; the frozen CLIENT-Micronite2027 clone is owner-supplied (it is only reported). `DLBattery.exe` sets each twin's
env var to the provided path when the caller set none. Order: `build\build_draglint_win64.bat`, then `tests\battery.bat` (prepares by itself; `--skip-prepare` leaves it out).

A run of some areas (`--categories`, `--include`, `--run`) builds the helper programs these areas start when they are missing: `TDLBPrepare.NeededBy` finds them in the sources of
the areas (constant `HELPERS`; add a line there when a test starts a new program). The line `NOTE: a run of some areas` names them, `--skip-prepare` leaves them out.
In such a run `DLTESTER_PARTIAL` is 1, and a check that needs what only the whole battery stages is skipped with its reason.

The old engine is `rel-1.62.0-alpha\drag-lint-v1.62.0-alpha-win64\drag-lint.exe` under `%ProgramData%\drag-lint-tests`, a folder no clean-up of `C:\TEMP` touches;
`DL_FROZEN_RELEASES` names another folder. It is not in git. When it is missing, `prepare` says which path it looked for and what to copy there.

Window programs: `prepare` builds `dl-console.exe` and `drag-lint-view.exe` once (`--only console,viewhost`) when they are missing, older than their sources or
without wanted EurekaLog options, and sets `DL_CONSOLE_PREBUILT=1` / `DL_VIEW_HOST_PREBUILT=1` for everything it starts: the tests then use that exe, and
`build\build_dl_console.bat` / `build_view_host.bat` keep it when it passes the EurekaLog check. A test asks `DLT.T4e.BuiltExes` (`DlConsoleExe`, `ViewHostExe`),
never a batch file; without a prepared exe that unit builds it under a machine-wide lock.

`tests\dltester\battery\shard-caps.tsv` gives named slow shards their own cap: `parity` (about 12 min alone) and `t5as5` run under
max(requested cap, 30 min); every other shard keeps the requested cap (`--shard-timeout-min`, or `--timeout-min` of `run`), there is no blanket raise.
`run --plan-only` prints `cap=` per shard.

`run --include <x>`: `<x>` is a DUnitX `[Category]`, not an area folder. A category in another case or an area folder name is
mapped to its categories (`--include l4ps` runs `lint`; a NOTE says so); a value that is neither stops with exit 5 and the list of known
categories. A known category that still runs 0 tests prints why (stale exe, or area manifest not linked in `DLTester1.dpr`) instead of a bare FAIL.
## GUI tests: polite end, atom table, own window station

- `TDLGuiApp`, `TDLProcess` and `TDLAsyncProcess` end a windowed program with WM_CLOSE and kill it only when it is still there after 5 s (`DLT.GuiStop`). Every kill is counted and named on stderr (`DLT.Note: WARNING GUI kill`): a killed VCL program leaves its global atoms in the table of the logon session until sign-out, and a full table stops new VCL programs.
- A GUI test on a session with fewer than 1,000 free atoms is a SKIP that names the remedy (sign out and in).
- A `--run` name or an `--include` category that no test has ends with exit code 5 and a line `DLTester1: ERROR --run:X selects no test`, also when other names have tests (`common\DLT.EmptyRun.pas`).
- `DLTester1.exe --own-station ...` (or `DLTESTER_OWN_STATION=1`, which `DLBattery.exe` passes on; it does so by itself for every category with a window test, and for the ones named in `--own-station a,b`) runs the whole tester in a window station that is not the owner's: other atom table, other desktops, no window on his screen. (Testers of one logon session that run at the same time share that station; only an administrator can name a separate one.) Such a station is not interactive; a test that needs the focus or a WebView2 page that follows its window runs itself on a HIDDEN desktop of the interactive station (`TDLOwnStation.HiddenWhenNeeded` for one case, `OnHiddenDesktop` for a fixture, see `DLT.T4e10.V158ViewerDriver`): it needs that station, not the screen. Exit code 4 = the station could not be made.
- One test can move itself: `if TDLOwnStation.Delegated('<unit>.<class>.<method>') then Exit;` (see `DLT.V260guidesk26.PoliteStop`).
