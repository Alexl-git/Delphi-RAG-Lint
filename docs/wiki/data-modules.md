# data modules

**Experimental in 1.67, opt-in.** drag-lint reads and writes table data through small **data modules**:
one exe per kind of data (`dl-data-<kind>.exe`), started by drag-lint, spoken to over its stdin / stdout
with protocol `dl-data 1`. A module knows its data and nothing else; drag-lint decides what moves, checks
both ends and keeps the journal. The `data` verb is the direct way to use them; `repo regen-build
--via-modules` is the other one (see [repo-regen-db](repo-regen-db.md)).

| Kind | Exe | Bitness | Can |
|---|---|---|---|
| csv | `modules\dl-data-csv.exe` | 64 | read a folder of UTF-8 CSV files; write a NEW / job-owned folder |
| firebird | `modules\dl-data-firebird.exe` | 64 | read (one read-only snapshot); write only into a database carrying a regeneration's INCOMPLETE mark |
| paradox | `modules\x86\dl-data-paradox.exe` | 32 | read only (needs an installed BDE; refuses by name without it) |
| fake | test-only, never shipped | 64 / 32 | the deterministic fixture of the conformance suite |

## Running it from the CLI

```
drag-lint data modules [--json]
drag-lint data probe   --kind <k> [--json]
drag-lint data list    --kind <k> (--conn-file <file.json> | --conn-env <VAR>) [--password-stdin] [--describe <table>] [--json]
drag-lint data export  --kind <k> (--conn-file <file.json> | --conn-env <VAR>) [--password-stdin] [--table <T>[,...]]...
                       --output <new folder> [--batch-rows N] [--timeouts <name=ms,...>] [--apply] [--verbose] [--json]
drag-lint data resume  --job-dir <export folder> [--conn-file <file.json> | --conn-env <VAR>] [--password-stdin] [--json]
drag-lint data discard --job-dir <export folder> [--json]
```

Exit codes: 0 done, 1 done with module warnings (nothing lost), 2 refused / failed / usage, 3 unknown flag.
A refusal is one line on stderr: `data: REFUSED <code> <kind> <table>: <message>`.

### Where the modules are found

In this order, never on PATH and never in the current folder:

1. `"data": {"modules": {"<kind>": "<absolute exe path>"}}` in the manifest the engine uses
   (`drag-lint.json`; `DRAGLINT_MANIFEST` / `--manifest` names another one);
2. `<engine folder>\modules\dl-data-<kind>.exe`;
3. `<engine folder>\modules\x86\dl-data-<kind>.exe`.

The first module of a kind is THE module of that kind: if it cannot be used, it is refused by name
(`E_MODULE_MISSING`, `E_MODULE_VERSION`, `E_PROTOCOL_VERSION`, ...), never skipped for the next one.
An installed module ships with its engine: a different version there is refused; a module named in the
manifest may differ (a warning). `data modules` shows which rule found each module and which one is used.

### The connection (no credential on the command line)

`--conn-file` names a UTF-8 JSON object; `--conn-env` names an environment variable holding one; the
object is the module kind's own (`csv`: `{"directory": "C:\\data\\seed"}`; `firebird`: `database`, `server`,
`port`, `user`, `password`, `role`, `charset`, `client_library`). `--password-stdin` reads the password
from the first line of stdin. `--conn` and `--password` are refused. A password never reaches a module
command line, the journal, `job.json`, `job.log` or `--json`; everything a module prints is scrubbed of it.

### data export

Writes every table of the source (or each `--table`) into **a NEW or empty folder** through the CSV module:
one `<TABLE>.csv` per table (`,` separated, header row, empty unquoted = NULL, `""` = empty string, binary
as `base64:`) and the module's `export.json` (columns and wire types, so the files can be read back
typed). Without `--apply` it is a dry run: the tables, their row counts and anything that would be
refused (a column type no module can carry is `E_TYPE_UNSUPPORTED`), and nothing is written.

How the rows move: drag-lint reads batches of `--batch-rows` rows (default 1000) from the source module
and relays each one, unchanged, to the CSV module, computing the table's checksum chain as it passes. The
next batch is relayed only after the CSV module has committed and acknowledged the last one, and only then
is the batch written to the journal. At the end of a table both modules report their row count and
chain; drag-lint compares them with its own and with the source's count.

The job folder `<output>\.dl-data-job\` holds:

| File | Content |
|---|---|
| `journal.txt` | one flushed line per step: `CREATED`, `MODULE` (role, kind, path, version, protocol, bitness, pid), `TABLE-BEGIN` (source rows, columns, order, shape), `BATCH` (batch, rows, rows_total, chain), `TABLE-DONE`, `RESUMED`, `FAILED` / `CANCELLED`, `EXPORTED` |
| `job.json` | what was asked (kind, connection file or variable -- never its content --, tables, batch size, timeouts) |
| `job.lock` | held while a run works on the job; a second run is refused with `job is running (pid N)` |
| `job.log` | the modules' stderr and the progress lines |

`--timeouts` overrides the host's waits, in milliseconds: `hello` (5000), `open` (60000), `first_frame`
(300000), `frame` (300000), `ack` (300000), `done` (3600000: a module may re-read a whole table to report
its count), `close` (10000). A module that does not answer in time is killed (`E_MODULE_TIMEOUT`); one that
dies is `E_MODULE_DIED` with its exit code and last stderr lines.

### data resume

Continues an interrupted export (a crash, a killed module or host, Ctrl+C, a module error) from the last
committed batch. Per table:

1. a table the journal records as done is skipped;
2. the source must still hold the same number of rows and the same columns as when the table began,
   else `source changed since the interrupted run -- discard the target and build again`;
3. a table whose source cannot deliver a deterministic order (no key, or a module without the
   `order-by` capability) restarts from row 0;
4. the CSV module's row count must equal the journal's; anything else (a batch committed whose
   acknowledgement was lost in the crash, a hand edit) restarts the table from row 0;
5. otherwise reading continues at the next row, the chain continues from the journaled one, and the
   result is byte for byte the file an uninterrupted run writes.

The connection of the interrupted run is read again from its file or variable; `--conn-file` /
`--conn-env` override it (a password is never stored: give `--password-stdin` again).

### data discard

Deletes an export folder only when its journal says this job created it, no run holds it, and it holds
nothing but the job folder, `*.csv` and `export.json`. Anything else is refused and nothing is deleted.

### Cancel

Ctrl+C asks the running job to stop: the batch in flight is finished, both modules are told to cancel,
the journal records `CANCELLED`, and `data resume` continues later. A second Ctrl+C ends drag-lint at once;
the modules end with it (each runs inside a job object that closes with drag-lint).

## Safety

* Sources are opened read-only; no `data` verb names an existing database as a target.
* Modules run without a console and without arguments; each one lives exactly as long as drag-lint.
* Temp files of a module only under `<output>\.dl-data-job\tmp\`.

## Limits in 1.67

* `data export` writes CSV only; `data import` (CSV into a new Firebird database) is a later release.
* A blob larger than 64 KiB travels in 1 MiB chunks; the CSV module holds one row's blobs at a time.
* The optional re-verification of the already exported prefix before a resume (`--resume-verify`) is not
  built yet.
* A stalled module is noticed at the next timeout, so Ctrl+C can take up to the `frame` timeout when a
  module hangs.
