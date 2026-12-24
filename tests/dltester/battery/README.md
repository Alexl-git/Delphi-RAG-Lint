# DLBattery -- the battery driver

One program does everything around the tests. Every child runs in its own Job Object: a timeout kills the whole tree,
and what a runner leaves running dies when it ends (reported as `left N process(es) running`).

| verb | what |
|---|---|
| (none) | the battery: the tester's shards plus every `run_*.ps1` under `tests\` |
| `run` | the tester alone: `--include <category>`, `--run <name>`, or every category |
| `build` | builds `DLTester1.exe` and stages the engine files beside it |
| `prepare` | builds the helper programs and indexes the tests need |
| `tiers` | regenerates `tests\battery-tiers.tsv` (`--add-missing` for a new runner) |
| `gen-dproj` | regenerates `DLTester1.dproj` from its `.dpr` |
| `--harvest-labels`, `--match-parity` | parity tooling, see below |

`DLBattery.exe --help` lists the options. Exit codes: 0 green, 1 red, 2 refused, 77 everything was skipped (nothing was checked).

## From a fresh clone

```
build\build_draglint_win64.bat -NoStage                  # the engine
tests\dltester\battery\build_dlbattery.bat               # the driver: dcc64 only, seconds
tests\dltester\battery\Win64\Debug\DLBattery.exe build   # the tester
tests\dltester\battery\Win64\Debug\DLBattery.exe run --include selftest
```

`tests\battery.bat <arguments>` does the second step and then starts the driver. A running `DLBattery.exe` cannot be
rebuilt; start the exe itself while another battery of the same tree is running.

## Rules it keeps

* `--exe <engine>` always means exe mode (each test starts that engine), also with `--include` or `--run`.
* A skip is never a pass: a shard that only skipped is `SKIP`, a run that only skipped exits 77.
* A test is counted once, from the result file, never from the summary line.
* Two processes never build the same helper program at the same time (`DLT.T4e.BuiltExes`, one lock per program).
* A category with a window test runs in a window station of its own.
* The machine's load is an average over the interval, not a snapshot.
* `build` compiles everything again when a source file is OLDER than at the last good build (a copied-back file):
  the compiler itself would keep the newer unit.

Tests: category `dlbattery` (`tests\dltester\areas\dlbattery`).

## Data files

`battery-inputs.tsv` (prerequisites and optional inputs, checked before the first runner) and `shard-caps.tsv` (caps of named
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