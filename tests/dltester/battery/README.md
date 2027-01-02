# DLBattery -- the battery driver

One program does everything around the tests. Every child runs in its own Job Object: a timeout kills the whole tree,
and what a runner leaves running dies when it ends (reported as `left N process(es) running`).

| verb | what |
|---|---|
| (none) | the battery: the tester's shards plus every `run_*.ps1` under `tests\` |
| `run` | the tester alone: `--include <category>`, `--run <name>`, or every category |
| `stop` | ends the runs of this checkout with their testers, engines and compilers; `--list` names all runs, `--pid N` means one |
| `build` | builds `DLTester1.exe` and stages the engine files beside it |
| `prepare` | builds the helper programs and indexes the tests need; `--only` takes steps and file names, a wrong one lists them |
| `tiers` | regenerates `tests\battery-tiers.tsv` (`--add-missing` for a new runner) |
| `gen-dproj` | regenerates `DLTester1.dproj` from its `.dpr` |
| `unit-lists [--apply]` | lists the repository units a program uses and does not name (guard `v280testprojects`); `--apply` writes the entries |
| `--harvest-labels`, `--match-parity` | parity tooling, see below |

`DLBattery.exe --help` lists the options. Exit codes: 0 green, 1 red, 2 refused, 4 stopped, 5 a given name (test, category, area, runner) matches nothing (also one wrong name among good ones; nothing or only the good ones ran), 77 everything was skipped (nothing was checked).

## From a fresh clone

```
build\build_draglint_win64.bat -NoStage                  # the engine
tests\dltester\battery\build_dlbattery.bat               # the driver: dcc64 only, seconds
tests\dltester\battery\Win64\Debug\DLBattery.exe build   # the tester
tests\dltester\battery\Win64\Debug\DLBattery.exe run --include selftest
```

`tests\battery.bat <arguments>` does the second step when a source of the driver changed (`DLBattery.exe is-current`, by content), and then starts the driver.
With `DL_BUILD_GATE=<script.ps1>` every compile of the driver and of `build` goes through that script (`-Exe -Arguments -Dir`), for a machine where only
one compiler may run at a time; a script that is not there is exit 2, never a compile beside the gate. A running `DLBattery.exe` cannot be
rebuilt; start the exe itself while another battery of the same tree is running.

## Stop a run

`tests\battery.bat stop` ends every run of this checkout, never one of another checkout; `--pid N` ends one run of whatever checkout, `--list` shows them.
Nothing more is started, each tester gets 20 seconds (`--grace-sec N`) to end its test and to clean up, then its job is ended: tester, engines and
compilers together. The folders of the run and of its testers are deleted, also the log folder below TEMP that nobody named with `--log-dir`. The stop
returns 0 when nothing is left and names what is left otherwise; the stopped run ends with exit code 4. A run that was started by a driver from before
2.12 cannot be stopped this way.

## A red test

```
[FAIL] TFoo.Bar  expected: 388 | got: 368 | with a menu | tests\dltester\areas\foo\DLT.Foo.pas:229
       Failure: Expected [388] but got [368] with a menu
```

The first line has the test, what was expected, what came, what the test adds and the line of the test; long values are cut there and complete below. At
the end all red tests stand once more under `=== RED: n ===`, and a file holds them alone with their full text: `reds.txt` in the log folder of a battery,
`reds-<time>-<pid>.txt` below TEMP after a red `run`, or the file of `--reds-file`.

## What a run leaves on the disk

The work folder of a green area (`dltester-run-<pid>-<tag>\sNN` below TEMP) is deleted as soon as the area ends. Of a red run the folders of its red areas
stay, without the copy of the engine; the run prints their place as `work folders of the red areas:`. The first run that starts 48 hours later deletes
them; to keep one longer, delete the file `dltester-kept.marker` in it. The log folder of a battery without `--log-dir` (`draglint_battery_<stamp>` below TEMP) goes the same way.
Nothing goes to the user temp folder: with TEMP there the run works in `\TEMP\dlt` on the drive of the checkout. `DL_KEEP_WORKDIR=1` keeps everything.

## Rules it keeps

* `--exe <engine>` always means exe mode (each test starts that engine), also with `--include` or `--run`.
* A skip is never a pass: a shard that only skipped is `SKIP`, a run that only skipped exits 77.
* A test is counted once, from the result file, never from the summary line.
* Two processes never build the same helper program at the same time (`DLT.T4e.BuiltExes`, one lock per program).
* A category with a window test runs in a window station of its own.
* A long category runs as several processes (`shard-plan.tsv`), the longest first. Each part gets the switch `--part 2/5`: it deals the fixtures (or, with
  `test`, the tests) in turn, so every test is in exactly one part; the check list is compared with all parts together. A part without a test is exit 5.
* The machine's load is an average over the interval, not a snapshot.
* A check that disappears is red. `tests\dltester\checks\<category>.txt` names every check of a category; a listed check without a
  result is a `[FAIL] .. Lost` of its shard, a check in no list is named in a NOTE, and `dlbattery` compares all lists with the
  tester without running a check. After you add, rename or remove a test: `DLBattery.exe run --update-checks` (it runs nothing,
  about half a minute, `--categories a,b` for some), read the diff, commit it with the test. The number ` (07)` of a case is not in the list.
* Skipped tests are counted by reason at the end of `run` and of the battery.
* Evidence you name is not touched: when the file in `DLTESTER_P4_RESULTS` exists, it is read as evidence beside that of the run,
  never written or deleted. A name that does not exist yet is where the run writes.
* `build` compiles everything again when a source file is OLDER than at the last good build (a copied-back file):
  the compiler itself would keep the newer unit.

Tests: category `dlbattery` (`tests\dltester\areas\dlbattery`).

## Data files

`..\checks\*.txt` (the check names, see above), `battery-inputs.tsv` (prerequisites and optional inputs, checked before the first runner), `shard-plan.tsv` (parts and order; its head
explains the columns; `--plan-file` names another one) and `shard-caps.tsv` (caps of named
slow shards) are described in `tests\dltester\README.md`, section "Battery prerequisites, inputs, shard caps and `--include`".
## Parity gate tooling (lane GATE-A, DTEST-PARITY plan section 2)

```
DLBattery.exe --harvest-labels [--repo <dir>] [--log-dir <dir>]... [--out <dir>]
DLBattery.exe --match-parity <area> [--repo <dir>] [--labels <dir>] [--out <dir>]
```

* `--harvest-labels` writes `<key>.labels` for every `tests\**\run_*.ps1` (default out:
  `tests\dltester\parity\labels`): static labels (`Check '..'` / `Check ".."` with `<*>` placeholders,
  `Assert-*` / `Expect-*`) united with the `[PASS]` / `PASS` / plain `ok` lines of the seed logs (`*.ps1.log`; the
  richest log wins; a nameless `[PASS]` counts as `(unnamed)`). A runner with no label at all whose log ends in a bare
  `PASS` / `FAIL` (it only builds and runs a .dpr) counts that verdict as ONE check, `runner exit code 0`. Columns: `label, source, multiplicity, flags` (`SKIP-ARM ..`, `SEED-FAIL`).
* `--match-parity <area>` reads the area's `TWINNED.txt`, scores each label against the twin unit's
  `[Test]` methods (name, summary, body literals) and provider case literals, and writes `PARITY.tsv`
  (one-to-one, `note=auto <score>`) and `UNMATCHED.tsv` (for the owning lane). Default out: the area folder.
* The checker is DLTester area `parity` (`tests\dltester\areas\parity`): rules P1-P3, P6-P8.
