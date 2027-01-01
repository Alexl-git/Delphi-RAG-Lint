# heartbeat

The engine reports what it is doing; the IDE plugin reads it to tell a busy
engine from a stuck one. Before 1.40 the plugin judged only by output and CPU,
so a long index that printed nothing could be killed, and a spinning frozen
engine could survive.

## Status record

A process-wide record, updated by the engine as it works:

| field | meaning |
|---|---|
| seq | +1 on every report; the plugin's only change test |
| action | verb or LSP method (`index`, `lint-all`, `lint`, `context`, `textDocument/hover`) |
| step | phase inside the action (`parse`, `per-file scan`, `resolve`); empty = none |
| n / total | counter inside the step; total 0 = unknown |
| age | milliseconds since the last report (display only) |

Text form: `beat=<seq>|<action>|<step>|<n>|<total>|<age-ms>`.

## Which verbs report

`index` (single, `--project`, `--all`: one tick per parsed file), `lint-all`
(phase steps and a tick per file), `lint` and `context` (at dispatch), and the
LSP server for every request. Every other verb has no beat; the plugin then
falls back to the old output-or-CPU rule.

## The pipe

A status-only listener on `\\.\pipe\drag-lint-beat-<sid>-s<session>-p<pid>`
(same user and session rules as the control pipe). It answers `status` and
refuses `stop-now`. The prefix differs on purpose: `stop-now` and the
engine stager enumerate `drag-lint-ctl-*`, so their behaviour is unchanged.

## What the plugin does with it

* `ProcRun`: polls every 2 s. Once one beat answered, progress means output was
  read or the sequence changed; CPU no longer counts. No progress for the
  caller's stall budget means stuck. No beat ever: the old rule.
* `LspClient.IsStuck`: samples the beat every 2 s; once one answered, the CPU
  mark is ignored. A beat that stops answering is frozen. The stuck limit is
  unchanged (180 s).
* Hung or starved (2.12): before an engine without progress is stopped, its threads are looked at. One of them wants a
  processor and the engine hardly got any: other programs use it, so the engine goes on and the status bar says
  `the engine waits for the processor: other programs use it`. No thread wants one, or it had a lot and still told nothing
  new: it is stopped, and the message says which (`hung: none of its threads asks for the processor (0.0 s used)`). When the
  IDE itself waits for the answer, a starved engine gets four times the limit, no more.
* The status bar shows the last beat, e.g. `index parse 120/400`.

## Reading it from outside (1.42)

`drag-lint stop-now --dry-run` lists every engine of this user and session (with `--exe-dir <folder>` only those that run from that folder) and adds, per engine, the
beat line: `pid 1234 beat: index: resolve calls 512000/1100203 (seq 8048, last report 3 s ago)`. It asks
nothing and changes nothing. Compare two readings: the seq and N are the progress test.

The stage's own `still running` line carries the same counter and a rate:
`stage: calls -- still running, 12m00s elapsed, resolve calls 512000 of 1100203, 710/s`. A stage with no
counter prints the time only. While the run waits for the write lock of the index the line says that too (2.12):
`stage: dispatch -- still running, 2m00s elapsed, waiting 118 s for the write lock (held by pid 4711)`, or
`(no engine names itself as the holder)` when no other engine answers for this database.

## Slow or stuck? (1.42)

A heartbeat proves only that its own timer thread is alive, so a long stage compares the status record's seq.
A counter standing still for 15 minutes prints `stage: calls -- NO PROGRESS for 900 s at <step> N of M`, and free
RAM under 512 MB prints `LOW MEMORY`. Neither stops anything.

`index --stall-exit-min <min>` arms an exit: a counter standing still that long ends the run with exit 8 and a
`STALLED` line (exit 9, at a quarter of the limit, when RAM is critical). A moving counter is never stopped,
however slow and however short memory is. Some steps have no counter (purity fixpoint, facts-inherited, COMMIT),
so set the limit above the longest of them: 60 on a library index. 0 means no exit; anything but a whole number is refused with exit code 3 (since 2.19).

The open transaction rolls back, as after a kill. **Re-run a library killed after its walk with `--resolve-only`:**
a plain re-run re-parses every file, because the indexer fingerprint is stamped only at the end of a run.
To stop a run from outside, use the existing `stop-now --db <its database> --force` (without a scope every engine of this user is asked); there is no separate nudge.

## A wait before the database is open (2.9)

The stages begin when the database is open. Before that the start is watched too: when the main thread of `index`
uses no processor time for 20 seconds, a line on stderr says what it waits for, and again every 20 seconds:
`NOTE: index: waiting for 20 s while taking the lock <db>.indexing.lock (the run ends after 600 s without progress).`
After 10 minutes the run ends with exit 8 and a line `ERROR: index: nothing moved ...`. No database was changed and
the lock file is gone, so the same command can be started again. A start that works is never ended, however slow.

## A second writer waits on it (1.41)

Asked `status<TAB>beat<TAB>writing`, the pipe adds `writing=<db>|<db>...`: the
databases this engine has a writer store open on (lower-cased full paths). A
request without `writing` gets the old reply.

A writer that finds the database locked (SQLITE_BUSY) asks the other engines'
heartbeat pipes once a second which of them write that database. It keeps
waiting while one of them advances its beat seq, and gives up ("database is
locked") once no holder's seq has moved for the writer timeout (120 s, or
`DRAGLINT_BUSY_TIMEOUT_MS`). A holder with no heartbeat (an older engine, a
verb without a beat pipe, a non-drag-lint writer) therefore keeps the fixed
120 s. After 5 s of a wait that saw progress, the waiter prints one NOTE to stderr.
An engine that stands still may take the question and never answer it: since 2.12 the waiter gives each one a second and goes
on. Before, one such engine held every waiter for as long as it lived, with no message.
The waiter does not advance its own beat while it waits. Guards:
DLTester areas `ps2604b` (`DLT.Ps2604b.BusyBeat`) and `v312tails` (`DLT.V312tails.LockWait`).

## Verified by

`DLTester DLT.T4ds1b.EngineHeartbeatGuard` (engine side),
`tests\plugin\run_procrun_heartbeat.ps1` and the HB1-HB3 checks of
`tests\plugin\run_lsp_nonblocking.ps1` (plugin side).