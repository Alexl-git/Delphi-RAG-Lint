# data modules

**Experimental (since 1.67), opt-in.** drag-lint reads and writes table data through small **data modules**:
one exe per kind of data (`dl-data-<kind>.exe`), started by drag-lint, spoken to over its stdin / stdout
with protocol `dl-data 1`. A module knows its data and nothing else; drag-lint decides what moves, checks
both ends and keeps the journal. The `data` verb is the direct way to use them; `repo regen-build
--via-modules` is the other one (see [repo-regen-db](repo-regen-db.md)).

| Kind | Exe | Bitness | Can |
|---|---|---|---|
| csv | `modules\dl-data-csv.exe` | 64 | read a folder of UTF-8 CSV files; write a NEW / job-owned folder |
| excel | `modules\dl-data-excel.exe` | 64 | read: the sheets of an `.xlsx` workbook as tables; write-new (2.4): `data export --to excel` (see [Excel](#excel-dl-data-excelexe-22-experimental)) |
| firebird | `modules\dl-data-firebird.exe` | 64 | read (one read-only snapshot); write only into a database carrying a regeneration's INCOMPLETE mark |
| paradox | `modules\x86\dl-data-paradox.exe` | 32 | read only (needs an installed BDE; refuses by name without it) |
| fake | test-only, never shipped | 64 / 32 | the deterministic fixture of the conformance suite |

### Defaults (SPEC Q1-Q4, pinned in 2.1)

* **Q1 -- never an existing database.** No `data` verb names an existing database (a file) or a non-empty folder as a
  write target: `data export --output <existing file or non-empty folder>` is refused before any module starts
  (`E_TARGET_NOT_NEW`, exit 2) and the file is left byte for byte as it was. `data import` does not exist yet; when
  it comes it writes only into a NEW or job-owned target.
* **Q2 -- `--via-modules` stays opt-in.** `repo regen-build --via-modules` is not the default: the in-engine pump is.
  The flip SPEC planned for 1.68 never happened and the parity run on a rehearsal set was never made. Flipping it is an
  owner decision, not a default that changed by itself.
* **Q3 -- Paradox is verified (2.2).** The owner named a real legacy folder; a copy of it (69 tables, 910 fields, 361 rows) was read cleanly (counts equal the .db headers; two tables carry the by-design W_FMTMEMO_RAW warning). Before 2.2 only a generated fixture backed it. `data modules` prints a status per module
  and `--json` lists `known_kinds` (csv, excel, firebird: experimental; paradox: verified on real tables; fake: test-only), from one table.
* **Q4 -- BDE missing is a named refusal.** `dl-data-paradox.exe` answers `E_DRIVER_MISSING` naming the registry key
  and the `idapi32.dll` path it probed; it never installs or configures BDE.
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

The setup installs the modules to `{app}\bin\modules\` (`dl-data-firebird.exe`, `dl-data-csv.exe`, `dl-data-excel.exe`, 64-bit) and
`{app}\bin\modules\x86\` (`dl-data-paradox.exe`, 32-bit); the win64 zip carries the same `modules\` folder. A dev
build stages them with `build\build_pipemod_all.bat [<engine dir> ...]` (the end of `build_draglint_win64.bat`; a
`-NoStage` build does not). No BDE and no Firebird client are shipped.

### The modules (1.67)

* `dl-data-csv.exe` (Win64) -- reads a folder of UTF-8 CSV files (seed dialect: `,` separated, header row, empty
  unquoted = NULL, `""` = empty string, binary as `base64:`); `export.json` beside the files restores column types.
  Connection `{"directory", "encoding" (utf-8 only), "separator" (1 char, default ","), "header" (default true)}`.
  Writes only a NEW or job-owned folder; every batch is appended and flushed and its length recorded, so an
  interrupted export resumes from the last committed batch. Standalone:
  `dl-data-csv list|describe|export|import --new --conn-file <f>`.
* `dl-data-firebird.exe` (Win64) -- the Firebird 4 module behind `repo regen-build --via-modules`: one read-only
  snapshot for a source, one commit per batch of 1000 rows into a target that carries the plan's INCOMPLETE mark.
* `dl-data-paradox.exe` (Win32 only, read-only) -- needs an INSTALLED BDE; without one it answers
  `E_DRIVER_MISSING` naming `HKLM\SOFTWARE\Borland\Database Engine` (32-bit view) and the `idapi32.dll` path probed.
  It never installs or configures BDE and never writes `idapi.cfg`. Tables open ReadOnly / non-exclusive; BDE
  private and net files live in the job's temp folder. A directory a LIVE application has open: pass that
  application's NetFileDir as `"netdir"` together with `"other-bde": "allow"` when it runs in the same Windows session -- otherwise BDE refuses with "Directory is controlled by other .NET file"
  (`E_OPEN`); with `"netdir"` BDE registers the export as one more user in THAT net file (`PDOXUSRS.NET` is written,
  the tables are not). A table the application holds exclusively is `E_OPEN` "File is locked"; the other tables still
  read. No snapshot: nothing may write the directory during an export. Alpha / Memo are decoded from the table's
  language-driver code page (override with `"codepage"` / `"langdriver"`); an empty memo reads as NULL; Formatted
  Memo / Binary / Graphic / OLE travel as raw bytes (warnings `W_FMTMEMO_RAW`, `W_MONEY_SCALE`,
  `W_PASSWORD_REFUSED`). Connection `{"directory", "password" (<= 15 chars, optional), "langdriver", "codepage",
  "netdir", "other-bde"}`; caps read, order-by, count-exact, blob-stream.
  **Not beside other BDE programs (2.11).** All BDE programs of a Windows session share one memory. While one of them
  writes a BLOB of several MB, another one can read wrong rows, or lose rows, mostly without an error. This is a fault
  of the BDE; two ordinary BDE programs do it to each other without this module. So the module looks before it reads
  and during the whole read:
  another BDE program runs, or starts during the read: `E_OTHER_BDE` with its name and process number, exit code 2, and
  the CSV file of that table is deleted. Runs of this module wait for each other (at most 45 s under a host, one hour on
  the command line). `"other-bde": "allow"` in the connection, or `--other-bde allow` on the command line, reads all the
  same: with the warning `W_OTHER_BDE` (exit code 1 = exported, with a warning), and with no check of the values. Use it only when you know that
  the other program writes no large BLOB. What the module does not see: a program that opens and closes the BDE within about 2 ms can stay unseen; BDE programs of other Windows sessions (a second
  user, a service) are not looked for; whether they can disturb a read was not tested. When Windows does not tell the
  name of the other program, for example because it runs as administrator, the message says so and the read is refused
  all the same. After each read the number of rows is compared with the record count of the table: a difference is
  `E_SHORT_READ`; when the count changed during the read, the warning `W_TABLE_CHANGED` gives both. Standalone:
  `dl-data-paradox.exe --version | --help | --caps [--json]`, `list --conn-file <f>`,
  `describe --conn-file <f> --table T`, `export --conn-file <f> [--table T ...] --out <new dir> [--batch-rows N]`.

### A BDE setting that prevents the wrong rows

The shared memory is as large as the BDE setting `MAXBUFSIZE` (in KB; 1024 on the PC of the test). In every test the fault came when a BLOB was as large
as `MAXBUFSIZE` or larger, and never when `MAXBUFSIZE` was larger than the largest BLOB. Measured with two ordinary BDE programs on Windows 11, one reading 2,000,000 rows, one
writing BLOBs all the time; every value was compared:

| BLOB | Wrong rows with `MAXBUFSIZE` | All rows right with `MAXBUFSIZE` |
|---|---|---|
| 1 MB | 1024 | 2048 |
| 2 MB | 1024, 2048 | 4096 |
| 5 MB | 1024, 2048, 4096, 5120 | 6144, 8192, 16384 |
| 10 MB | 8192 | 16384 |
| 30 MB | 16384 | 32768, 65535 |

* Set it in the BDE Administrator: *Configuration > System > INIT > MAXBUFSIZE*, larger than your largest BLOB. Then end **all** BDE programs of the session and start them again: the
  first one makes the memory, and the others take its size whatever their own setting says.
* Do not take 65535 to be safe: with it a second program sometimes could not start the BDE (error $2501; 13 of 58 starts). With 32768 this did not happen in 63 starts.
* `SHAREDMEMSIZE` (8192, 16384, 32768), another `SHAREDMEMLOCATION` and `LOCAL SHARE = FALSE` did not help.
* This is a result of tests, not a promise of the BDE. The Paradox module refuses beside other BDE programs with every setting.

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

`--timeouts` overrides the host's waits, in milliseconds: `hello` (60000; 5000 before 2.12), `open` (60000), `first_frame`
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

Ctrl+C / Ctrl+Break: exit 2 (`E_CANCELLED`), resumable. `drag-lint stop-now --db <output folder>` stands a running
export or resume down from another console: the batch in flight is acknowledged, both modules are cancelled, the
journal ends `CANCELLED` and the run exits 4 (stood down); `data resume` continues it. Both are resumable.

## Excel (`dl-data-excel.exe`, 2.2, experimental)

Reads the sheets of an `.xlsx` workbook as tables and, since 2.4, writes a NEW one (`data export --to excel`). Win64, no Excel, no OLE / COM and no ACE driver
needed (the reader is `System.Zip` plus an XML pass), so it runs on a server; a workbook open in Excel can be read.

```
{"file": "C:\\data\\budget.xlsx", "header_row": 1, "infer_rows": 200, "sheet": "Q1", "types": {"AMOUNT": "dec"}}
drag-lint data list   --kind excel --conn-file excel.json
drag-lint data export --kind excel --conn-file excel.json --output C:\out\budget --apply
```

* **Tables** -- one per worksheet (kind `sheet`, hidden ones included; a chart sheet is never a table). `"sheet"` in the
  connection keeps only that one. The header row names the columns (trimmed; an empty cell is `COLUMN_n`, a repeat
  gets `_2`, `_3`; each with a warning); an entirely empty row ends the table (`W_ROWS_AFTER_EMPTY` when more rows
  follow).
* **Types** are inferred from the first `infer_rows` data rows (default 200; `0` scans the whole sheet first): integral
  numbers `i64`, other numbers `dec` (the stored text, never a re-formatted Double), date-formatted numbers `date` /
  `ts` / `time` (1900 and 1904 date systems), booleans `bool`, text `text`. A column that mixes kinds is `text` with
  warning `W_MIXED_COLUMN` (exit 1, "done with warnings"). A cell AFTER the inference window that does not fit its
  column is **not coerced**: the export stops with `E_ROW` naming sheet, column, row and value, and the advice
  `"infer_rows": 0` or `"types": {"COL": "text"}`. An empty cell is NULL; a formula delivers its cached value; an error
  cell (`#N/A`) is NULL with a warning.
* **Refused** (`E_OPEN`): a missing file, `.xls` (BIFF) and every old OLE2 compound file -- including a
  password-protected `.xlsx` -- (save as `.xlsx`), `.xlsb`, a file that is not a ZIP package.
* **Caps** `read`, `count-exact` (a count is a full pass of the sheet), and since 2.4 `write-new`, `truncate`, `finish`.
  `sharedStrings.xml` above 64 MiB is spooled to the job's temp folder (`W_SPOOL_NO_TMPDIR` without one).
* **Write (2.4, experimental)** -- `data export --kind <k> ... --output C:\out\budget --to excel [--apply]` writes the
  tables of any source into ONE new workbook `C:\out\budget\budget.xlsx`, one sheet per table, streaming and
  resumable like the CSV export (batches, journal, `data resume`, `data discard`, Ctrl+C). The dry run prints each
  table's sheet name and refuses what a sheet cannot hold before anything is written: a bytes / blob column
  (`E_TYPE_UNSUPPORTED`), more than 16 384 columns or 1 048 575 rows (`E_LIMIT`). After the last table the host sends
  `finish`; the journal gets `FINISHED file=.. bytes=.. sha256=..` before `EXPORTED`. The same rows give the same
  bytes (fixed ZIP time stamps, no document properties).
  * Cells: numbers, booleans, dates / times / timestamps (1900 serials with `yyyy-mm-dd` / `hh:mm:ss` formats) and
    inline strings. Text is **never a formula**: `=1+1` is written as the text `=1+1`. A value Excel cannot hold
    exactly is written as text with a warning (`W_PRECISION_TEXT`: integers beyond 2^53, decimals over 15 digits;
    `W_DATE_AS_TEXT`: before 1900-01-01; `W_TZ_AS_TEXT`: values with a zone). `''` and an all-NULL row read back
    as NULL / the end of the table (`W_EMPTY_STRING`, `W_NULL_ROW`). Sheet names lose `[ ] : * ? / \`, are cut to
    31 characters and get `~2` on a repeat (`W_SHEET_RENAMED`).
  * No formulas, charts, styles beyond a bold header and the date formats, `.xls`, passwords, or appending to an
    existing workbook. No Zip64: 4 GiB per sheet / workbook (`E_LIMIT`). Opening the result in Excel itself is an
    owner check of the release, not a test.
* Standalone: `dl-data-excel.exe --version | --help | --caps [--json]`, `list`, `describe`, `export` (the
  Excel-to-CSV tool), same shape as the other modules.
* **Status**: experimental, like every module; `data modules` lists it with that status.
* **Tests**: the PIPEMOD conformance suite (the DLTester twin `DLT.Ps2509.PipemodConformance`, check `excel-exe`) and
  DLTester area `v220d03` (the driver in process, golden CSV of the export, warnings, refusals); the writer: area
  `v240xlsxw24` (every workbook read back through the reader and compared with the rows written).

## Safety

* Sources are opened read-only; no `data` verb names an existing database as a target.
* Modules run without a console and without arguments; each one lives exactly as long as drag-lint.
* Temp files of a module only under `<output>\.dl-data-job\tmp\`.

## Limits in 1.67

* `data export` writes CSV, or one new .xlsx workbook with `--to excel` (2.4, experimental); `data import` (CSV into a new Firebird database) is a later release.
* Excel writer, not automated yet: X11 (2 M cells, module peak working set) has no test.
* A blob larger than 64 KiB travels in 1 MiB chunks; the CSV module holds one row's blobs at a time.
* The optional re-verification of the already exported prefix before a resume (`--resume-verify`) is not
  built yet.
* A stalled module is noticed at the next timeout, so Ctrl+C can take up to the `frame` timeout when a
  module hangs.
