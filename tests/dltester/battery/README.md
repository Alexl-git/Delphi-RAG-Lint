# DLBattery -- the battery driver in Delphi (lane DTEST-ORCH, 1.68)

Port of `tests\run_battery.ps1` (design: lane folder `DESIGN.txt`). Same denominator, filters, budgets,
log names, `results.csv`, summary, banners and exit codes (0 green / 1 red / 2 refused), so the COLLECTOR
step reads its output unchanged. Every child runs in its own Job Object: a timeout kills the whole tree,
and what a runner leaves running dies when it ends (reported as `left N process(es) running`).

```
tests\dltester\battery\build_dlbattery.bat            # the driver  -> Win64\Debug\DLBattery.exe (seconds, no engine)
tests\dltester\battery\build_dlbattery.bat tests      # the tests   -> Win64\Debug\DLBatteryTests.exe
tests\dltester\battery\Win64\Debug\DLBattery.exe --include autodoc --log-dir C:\TEMP\bat
tests\dltester\battery\Win64\Debug\DLBattery.exe --jobs 4 --dltester native --shard-jobs 4
tests\dltester\battery\Win64\Debug\DLBattery.exe --list
tests\dltester\battery\Win64\Debug\DLBatteryTests.exe --exitbehavior:Continue   # units + parity vs run_battery.ps1
```

| run_battery.ps1 | DLBattery.exe |
|---|---|
| `-Include a,b` / `-Exclude c` | `--include a,b` / `--exclude c` |
| `-TimeoutSec N` / `-Jobs N` / `-List` | `--timeout-sec N` / `--jobs N` / `--list` |
| `-HeartbeatMin M` / `-LogDir D` | `--heartbeat-min M` / `--log-dir D` |
| `-SkipPrepare` / `-OldExe P` | `--skip-prepare` / `--old-exe P` |
| (new) | `--allow-missing-prereqs` (run despite a missing `battery-inputs.tsv` prerequisite), `--strict-inputs` (a missing optional input makes the run red) |
| (run_dltester.ps1 as one runner) | `--dltester runner` (default) or `--dltester native` (`--shard-jobs`, `--shard-timeout-min`, `--tester`, `--categories`, `--own-station a,b` or `all`: these shards run in a window station of their own) |

Transition: every `run_*.ps1` runner and `tests\autotest\prepare_battery.ps1` still run through `pwsh.exe` (full path, `-NoProfile -File`,
never a shell association). The summary counts them (`external (pwsh) processes: N`); the number falls as
the DTEST twins replace runners.

## Data files (BATTERYPREREQ25)

`battery-inputs.tsv` (prerequisites + optional inputs, checked before the first runner) and `shard-caps.tsv` (per-shard caps of named slow shards) are described in `tests\dltester\README.md`, section "Battery prerequisites, inputs, shard caps and -Include". `DLB.Inputs.pas` reads both; `tests\DLB.Tests.Inputs.pas` holds their tests.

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