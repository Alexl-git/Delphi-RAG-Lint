# repo regen-plan / regen-build / regen-verify -- database regeneration

Status: **shipped** (public since 1.67; regen-plan / regen-verify came in 1.64, regen-build in 1.65, a full-size rehearsal in
1.66). Spec: `SPEC-db-regeneration.md` (errata E1-E7 at its top).

**drag-lint never replaces a live database.** The three verbs plan, build and verify a NEW database next to the old
one; the swap (shutdown, final check, two renames, online) is printed as a card for you and run by you. No flag,
setting or later release changes that.

## What it is

Regeneration builds a NEW Firebird database from the field repository's schema facts (schema 8), the procedural
objects and the data of a source database, in the gbak order: domains, tables without constraints, sequences, the data,
then keys / computed columns / checks / foreign keys / indices, sequence values, procedural objects, grants, comments.
Use it to apply repository changes (new or wider columns, a dropped column, a new table) to a database whose history of
ALTERs you no longer trust, or to get a clean file with fresh index statistics.

| Verb | Reads | Writes | Exit |
|---|---|---|---|
| `repo regen-plan` | the repository; with `--source`, the source database in read-only SNAPSHOT transactions | the plan directory given by `--output` | 0 plan written, 1 BLOCKED changes present, 2 refused |
| `repo regen-build` | the plan directory; the source in ONE read-only snapshot | a NEW local database file; `journal.txt` and `dropped\` in the plan directory | 0 built and verified, 1 verify findings (dry run: BLOCKED in the plan), 2 refused or failed |
| `repo regen-verify` | the plan directory; source and target, read only | nothing | 0 equal under the plan, 1 findings, 2 refused / error |

## The whole procedure

1. **Back the source up and prove the backup.** `drag-lint repo backup --connection "<source>" --verify full`
   ([repo-db-backup](repo-db-backup)). `--for-swap` later insists on a verified backup newer than the source file's
   last write.
2. **Capture the source's schema facts in the repository.** `repo seed-fb --connection "<source>" --apply` for a new
   repository, `repo refresh-schema --connection "<source>" --apply` for an existing one (schema 8,
   `DL_META schema_facts_version = 8`).
3. **Plan.** `drag-lint repo regen-plan --repo <file.dlrepo> --source "<source>" --output <plan dir>`. Read
   `report.txt`: every change, every BLOCKED change and everything left out (with the reason). A data-losing change
   is applied only when you name its id in `--select`.
4. **Dry run.** `drag-lint repo regen-build --plan-dir <plan dir> --source "<source>" --target "<new file>"`, where
   `<new file>` is `Database=<new local file>;User_Name=..;Password=..` -- checks the plan hash, the source and the
   target and lists the steps and the load map; nothing is written.
5. **Build.** The same command with `--apply`. It ends with regen-verify; 0 findings means the new file equals the
   source under the plan. It then prints the next owner steps (below).
6. **Swap card.** `drag-lint repo regen-verify --plan-dir <plan dir> --source "<source>" --target "<new file>" --for-swap`
   -- checks the backup rule again and prints the card.
7. **Swap by hand**, from the card. drag-lint runs none of its steps.

Connection strings are FireDAC `Database=...;User_Name=...;Password=...`. The target must be a local file path; build
on the database host (or copy the finished file there).

## repo ddl -- a NEW empty database in three phase files (2.5)

```
drag-lint repo ddl (--repo <file> | --project <project file>) --output <folder> [--phase 1|2|3] [--constraints-late]
               [--none-record "<TABLE>:<COLUMN>=<value>;..." [--save]] [--json]
```

Writes the DDL of a NEW empty Firebird 4 database from the repository's schema-8 facts (the same statements as
regen-plan, from the same code) as three files a loader runs around its own load. It opens no database.

| Phase | File | Holds |
|---|---|---|
| 1 | `ddl-1-tables.sql` | domains (type, DEFAULT, NOT NULL, CHECK), tables with their stored columns (DEFAULT, NOT NULL, COLLATE; no key, no foreign key inside CREATE TABLE), computed columns, primary keys |
| 2 | `ddl-2-sequences.sql` | sequences (generators), START WITH / INCREMENT BY as in the repository; then the none records (2.6), one INSERT each |
| 3 | `ddl-3-constraints.sql` | unique keys, table CHECK constraints, foreign keys (with ON UPDATE / ON DELETE), secondary indices (and INACTIVE ones), `COMMENT ON` domains / tables / columns / sequences / indices |

`--constraints-late` moves NOT NULL, DEFAULT and the domain CHECKs out of phase 1 to the head of phase 3, in this
order: `ALTER DOMAIN .. ADD CHECK`, `ALTER DOMAIN .. SET NOT NULL`, `ALTER TABLE .. ALTER COLUMN .. SET NOT NULL`,
then `ALTER DOMAIN .. SET DEFAULT` and `ALTER TABLE .. ALTER COLUMN .. SET DEFAULT`. NOT NULL comes before the
defaults on purpose: once a domain has a DEFAULT, Firebird 4 accepts SET NOT NULL over rows that still hold NULL (and
reads them as the default); without it the NULL rows refuse the statement by name. A primary-key column keeps NOT NULL
in phase 1 (Firebird refuses a key on a nullable column).

`--phase 1|2|3` writes one file. Every file starts with `SET AUTODDL OFF` and
ends with `COMMIT`: one transaction, so a statement that fails leaves nothing of the phase behind -- fix the data and
run the file again. Run phase 1 into a database you created (`CREATE DATABASE '<file>' ... DEFAULT CHARACTER SET UTF8`
in isql; page size and character set are yours). Sequences start at their repository value; set them after the load.
Triggers, procedures, functions, views and grants are not written (regen-plan reads them from a `--source`; a project that
keeps them in hand-written scripts runs those after phase 3). The files are not idempotent beyond that: run each once, into a new database.

```
isql -i create.sql                                   (CREATE DATABASE ...)
isql -b -i ddl-1-tables.sql     <db>
isql -b -i ddl-2-sequences.sql  <db>
  ... the loader fills the tables, adding missing parent rows ...
isql -b -i ddl-3-constraints.sql <db>
```

### None records (2.6)

A schema without NULL needs a row in each parent table that a child row without a real parent can point to: key 0, or
'N/A' for a text key. That none record is repository data:

```
drag-lint repo ddl --repo app.dlrepo --output ddl --none-record "COUNTRY:ID=0;NAME='N/A'" --none-record "MEASURE:CODE='N/A'" --save
```

writes at the end of `ddl-2-sequences.sql`, before the foreign keys of phase 3:

```sql
INSERT INTO "COUNTRY" ("ID", "NAME", "CODE", "KIND", "CHANGED") VALUES (0, 'N/A', '-', x'00', CURRENT_TIMESTAMP);
INSERT INTO "MEASURE" ("CODE", "LABEL") VALUES ('N/A', '-');
```

- Give the key and every NOT NULL column that has no default. A column that is not given takes its default, written out
  (with `--constraints-late` the defaults do not exist yet in phase 2). A nullable column without a default is left out.
- A value is an SQL literal in 7-bit ASCII -- `0`, `'N/A'`, `x'00'`, `DATE '2000-01-01'`, `TRUE`, `NULL` -- or a context
  variable such as `CURRENT_TIMESTAMP`. A `;` inside quotes belongs to the text. A number for a one-byte binary column is
  written as a byte.
- `--save` keeps the records of the run in the repository (one `none:<TABLE>` line each in `repo info`); every later
  `repo ddl` writes them without the option. `--none-record "COUNTRY:off" --save` removes one. A record of the run
  replaces the whole saved record of its table.
- Refused with exit 2, nothing written or saved: a table or column the DDL does not create, a computed column, a table
  without a primary key, a key that is neither 0 nor 'N/A', a NOT NULL column with neither value nor default (named), a
  record longer than 1000 characters.
- `repo seed-fb` and `repo refresh-schema` with `--ddl` read such an INSERT back: a one-row `INSERT INTO t (...) VALUES (...)`
  whose key columns are all 0 or 'N/A' is listed as `none record <TABLE>: ...` and kept with `--apply` (not with
  `--select`). Every other INSERT stays an unknown statement. With `--connection` no rows are read.
- A table without a none record gets no INSERT.
- 2.9: `regen-plan` writes the saved none records too, as `35-none-records.sql`; `regen-build` runs it after the load and
  before the keys. Each statement adds its row only when the load brought no row with that key, so a none record of the
  source or of a seed file stays as it is, whatever its other columns hold. `report.txt` names the record at the table.
  Without none records the file is not written and the plan is the one of 2.8. A table of a record that is not in the new
  database is listed as left out; a record without a value for a required column stops the plan (exit 2).
- `regen-verify` wants the record in the new database. When the source has no such row, the row is left out of the row
  count and of the digest, so it is no difference; every other row is compared.
- A none record is a child row too: a foreign key column that defaults to 0 or 'N/A' needs the none record of that parent,
  or a row your loader adds, else phase 3 stops naming the key. Since 2.8 `repo ddl` says so beforehand: one `WARNING:`
  line per such key on stderr, with child, parent and key; `--json` counts them in `none_record_gaps`. The exit code stays 0.
- A loader must not load the same key again: the primary key exists since phase 1.

Proof (2.6, on copies only): a production script (121 tables) gave 36 none records through `seed-fb --ddl`; with 23 more by
option, one for each remaining parent, all three phases ran on a new embedded Firebird 4 file in both modes.

A row that breaks a key stops phase 3 with Firebird's own message, e.g.

```
violation of FOREIGN KEY constraint "FK_TOOLGR12" on table "TOOLGR12"
-Foreign key reference target does not exist
-Problematic key value is ("ID" = 2)
```

and with `--constraints-late` a NULL left in a NOT NULL column:

```
-Cannot make field TAG1 of table TOOLGR12 NOT NULL because there are NULLs present
```

regen-plan / regen-build without `--source` build the same empty database in one step:
`drag-lint repo regen-plan --repo <file.dlrepo> --output <plan dir>`, then
`drag-lint repo regen-build --plan-dir <plan dir> --target "Database=<NEW local file>;User_Name=..;Password=.." --apply`.

Proof (2.5, on copies only): a production repository (139 tables, 2,207 columns) gave 331 / 78 / 1,006 statements
(1,503 phase-3 statements with `--constraints-late`). On a new embedded Firebird 4 file: phase 1, phase 2, rows with a
child whose parent is missing, phase 3 refused naming FK_TOOLGR12 and left no constraint behind, the parent row added,
phase 3 green. The created metadata (RDB$ domains, tables, columns, primary / unique / foreign keys and their rules,
checks, indices, sequences, comments) equals the production database's in every kind, in both modes, apart from the two
known differences below: NOT NULL written once on the domain (a key column also carries it on the column with
`--constraints-late`), and a dropped column's position gap is not replayed (positions are dense, the order is the same).

Byte literals (2.5, regen-plan and repo ddl): on a one-byte binary column or domain -- `BINARY(1)`, or `CHAR(1)
CHARACTER SET OCTETS` -- Firebird accepts `DEFAULT 0` and stores the CHARACTER '0' (byte 48), and a CHECK such as
`CHECK (KIND <= 5)` raises a conversion error on every insert. The generated DDL writes a number default as a byte,
`DEFAULT x'00'` (-1 .. -128 as `x'FF'` .. `x'80'`), and a comparison of such a column (or `VALUE` of such a domain) with
a number -- `=`, `<>`, `<`, `<=`, `>`, `>=`, `BETWEEN`, `IN` -- as `ASCII_VAL(column)`. A quoted default (`'A'`, `'1'`) is
kept as written; a quoted digit is listed, because it stores the digit's character code. Every rewrite is listed in the
phase 1 header (`-- byte literal: OPERAT.BLUEPRINTTYPE: DEFAULT 0 -> DEFAULT x'00'`), in report.txt for regen-plan, and
counted on the console. Reading the column back: `SELECT ASCII_VAL(KIND) ...`; writing it: `x'01'` or `ASCII_CHAR(1)`.
Proof on a scratch database: `BINARY(1) DEFAULT 1 CHECK (VALUE <= 5)` and `CHECK (C IN (0, 1, 2, 3))` came out as
`DEFAULT x'01' CHECK (ASCII_VAL(VALUE) <= 5)` and `CHECK (ASCII_VAL(C) IN (0, 1, 2, 3))`; an insert relying on the
defaults read back `ASCII_VAL` 1 and 2, `x'09'` and `x'07'` were refused by the checks, `x'05'` / `x'03'` accepted.
A binary `CHAR(n)` / `VARCHAR(n)` (sub type 1) is written as `BINARY(n)` / `VARBINARY(n)` (2.5, regen-plan and repo
ddl): Firebird 4 stores `CHAR(n) CHARACTER SET OCTETS` with sub type 0, so a build before 2.5 lost the binary flag and
regen-verify could not see it. A `CHARACTER SET OCTETS` column with sub type 0 is still written as such.

## regen-plan

```
drag-lint repo regen-plan (--repo F | --project P) [--source "Database=..."] [--seed-dir D] [--select ids|all]
                          --output <plan dir> [--json]
```

* Needs a schema-8 repository whose facts were captured (`repo refresh-schema`; DL_META `schema_facts_version = 8`).
* Change ids: `add-table:T`, `drop-table:T`, `add-column:T.C`, `drop-column:T.C`, `widen-column:T.C`,
  `change-column:T.C`, `alter-column:T.C`; `object:<key>` lines list differing domains / sequences / constraints /
  indices (they follow the repository and are never blocked).
* **BLOCKED** (data loss, spec 5.3): dropping a table with data or a stored column, a type change that is not a
  widening, NOT NULL on a nullable column, a new NOT NULL column without default. `all` (the default) never selects
  a BLOCKED change; it needs its own id in `--select`. An unselected change keeps the source shape.
* `--seed-dir`: tables loaded from `TABLE.csv` files instead of the source.
* Plan directory: `00-database.sql` (options as comments), `10-domains`, `20-tables` (stored columns only),
  `25-generators`, `30-load.json`, `35-none-records` (2.9, only with none records in the repository), `40-keys`, `45-computed`, `50-checks`, `55-fks`, `57-indices`, `60-generators`
  (formula only), `70-procedural`, `80-grants`, `90-comments`, `report.txt`, `schema.facts` (the target's canonical
  facts, what verify compares), `plan.json` (inputs, changes, steps and the PLAN HASH over every other file).
  CRLF, deterministic: the same inputs give the same bytes. A file is 7-bit ASCII; with a character above 127 in a
  default, a check, a comment or a procedure it is UTF-8 without a byte order mark (2.10; such a character was written as
  `?` before). Its first line then says to run it with `isql -ch UTF8`; `regen-build` needs nothing. `regen-plan` and
  `repo ddl` name such statements on stderr, `report.txt` lists them all.
* External tables are left out (reported); a foreign key onto a table or key the target lacks is left out (reported).
* A plan directory that holds `journal.txt` (a build started from it) is never overwritten.

## regen-build

```
drag-lint repo regen-build --plan-dir <plan dir> --target "Database=<NEW local file>;User_Name=..;Password=.."
                           [--source "<connection>"] [--seed-dir <folder of TABLE.csv>] [--apply | --discard]
                           [--via-modules] [--json]
```

Executes a reviewed plan directory into a NEW local Firebird database. Without `--apply` it is a dry run: it checks the
plan hash, the source (same file as the plan's, schema unchanged since the plan) and the target, and lists the steps,
the load map and the BLOCKED count; nothing is written.

With `--apply`: dropped-column CSVs (`<plan>\dropped\TABLE.COLUMN.csv`) first, then create the file (page size and default
character set of the source), 10-domains / 20-tables / 25-generators (one transaction per file), the load (ONE read-only
SNAPSHOT of the source for every table, one commit per table; seed tables from their CSV), 35-none-records when the plan
has it (2.9), 40-keys / 45-computed /
50-checks / 55-fks / 57-indices (statement by statement), sequences and identity columns to the source values (a generator the source cannot feed -- a load fed by a data module -- is raised to the largest value of its DL_FIELDS_INFO.SEQUENCE_NAME column, never lowered; 2.4),
70-procedural / 80-grants / 90-comments (compiled under the character set the source's PSQL depends on), index
statistics, then regen-verify. When the build is verified and has a source, it prints the next steps -- all of them
yours:

```
next (owner steps; drag-lint never replaces a database -- the swap is yours):
  1. drag-lint repo backup --connection "<source connection>" --verify full
  2. drag-lint repo regen-verify --plan-dir <plan dir> --source "<source connection>" --target "<target connection>" --for-swap
  3. follow the SWAP CARD it prints, by hand
```

Refused (exit 2, nothing written): an edited or stale plan directory; a `--source` other than the plan's or one whose
schema changed; a target that exists, is the source, names a server / share / relative path, or carries OpenMode /
CreateDatabase / DropDatabase; seed tables without `--seed-dir`; ARRAY columns (the repository has no dimensions);
a SQL dialect 1 database.

Journal (`<plan>\journal.txt`, UTF-8 since 2.10; before, letters outside ASCII became `?`, and `--discard` of a target with such
a name in an old journal is refused with that reason: delete the file by hand): START, DROPPED, CREATED, STEP, LOAD, PSQL, BUILT, VERIFIED / FAILED, DISCARDED. The Firebird driver takes no
path with letters outside the code page of Windows: such a target ends with `FAILED create`, and no file is made. A failed
build leaves the target with `RDB$DESCRIPTION` = `"drag-lint regen-build INCOMPLETE plan <hash>"`; `--discard` deletes a
target only when the journal says this plan created it and nothing discarded it since -- never a built and verified
one.

Rows move through `IRegenRowSource` / `IRegenRowSink`; the Firebird sink executes one prepared insert per row.

## regen-verify

```
drag-lint repo regen-verify --plan-dir <plan dir> --source "Database=..." --target "Database=..."
                            [--for-swap [--backup-manifest <db-backups.json>]] [--json]
```

Checks (spec 6): the target's schema facts equal `schema.facts`; procedural objects, active flags, positions and
dependencies equal the source's; every table loaded from the source has the same row count and content digest
(SHA-256 per row over the columns both store, NULL marked, BLOBs hashed; per table in key order, sorted for a table
without a key); a table that starts empty holds no row; every sequence is at least the source's value; no key index
is inactive. An edited plan directory (plan hash mismatch) is refused. Both databases are only read.

`--for-swap` also requires a verified backup of the source newer than the source file's last write (the `repo backup`
manifest, default `%LOCALAPPDATA%\drag-lint\db-backups.json`); without one it refuses (exit 2) and says which backup to
take. With one and 0 findings it prints the swap card.

## The swap card (owner steps)

```
SWAP CARD (owner steps, spec 5.8; drag-lint runs none of them)
1. Stop the application server and every client.
2. gfix -shut full -force 0 "<source file>"
3. Final delta check: run repo regen-verify again with the shut-down source; any rows or content finding = rebuild.
4. ren "<source file>" "<source>.pre-regen-<stamp>.fdb"
5. ren "<new file>" "<source file name>"   (move it first when it is in another folder)
6. gfix -online "<source file>"
7. Start the server, run the smoke card.
ROLLBACK before any write to the new file: the two renames back. After writes: restore the verified backup.
```

## Legacy databases

* **SQL dialect 1**: refused by seed-fb, regen-plan, regen-verify and regen-build with one sentence ("... is a SQL
  dialect 1 database: ... migrate a COPY to dialect 3 first").
* **Legacy UDFs** (`DECLARE EXTERNAL FUNCTION`, fbudf / ib_udf): declared again from the catalog. The DLL must exist on
  the server that opens the new file, and Firebird 4 needs `UdfAccess` in `firebird.conf` to CALL them (declaring needs
  nothing).
* **Grants onto or to dropped objects** (kept by an old ODS) and **USAGE on domains** (no GRANT for them on Firebird 4):
  not replayed; `report.txt` lists them under "left out".
* **Zero-length BLOBs** stay zero-length (not NULL).
* Known difference (not data): a column NOT NULL that is also on its NOT NULL domain is written once (on the domain);
  the column-level flag and its `INTEG_n` NOT NULL row are not replayed. Effective nullability is equal.
* Constraint names Firebird made up (`INTEG_n`) are not replayed and not compared as facts (the new database numbers
  its own); their fact key is table, kind and columns (a CHECK: its source).

## Rehearsal (1.66)

Two copies of the production database, on a private embedded Firebird 4, originals only copied (sha256 equal
before and after):

| Copy | Tables | Rows | Build | regen-verify | Row counts (isql) |
|---|---|---|---|---|---|
| 2026 restore, UTF8 | 112 | 2,863 | 21 s | 0 findings | all equal |
| 2017 backup, charset NONE | 108 | 1,784,985 | 96 s | 0 findings | all equal |

Objects, UDFs, sequences and BLOBs equal; grants = source minus the orphaned grants and USAGE-on-domain rows that the
plan reported as left out. The refusals (existing target, source as target, `--discard` of a built target) held.

## regen-build --via-modules (1.67, experimental, opt-in)

With `--via-modules` the rows move through the data modules instead of the in-engine pump (everything else -- create,
DDL files, sequences, identities, statistics, regen-verify -- stays in the engine). `modules\dl-data-firebird.exe` (beside
`drag-lint.exe`) reads the source in ONE read-only SNAPSHOT transaction and a second instance writes the target: one
prepared insert per row, one REAL commit per batch of 1000 rows, so a crash loses at most the open batch. The target
module writes only into a database whose `RDB$DESCRIPTION` carries THIS plan's INCOMPLETE mark (written by the build
before the load); anything else is `E_TARGET_NOT_JOB_OWNED`. Seed tables go through `modules\dl-data-csv.exe` when it
is installed, otherwise through the in-engine reader (the journal says which). The engine closes its own attachments
during the load (an embedded Firebird opens a file for one process) and the modules use the `fbclient.dll` the engine
loaded. A module that is not installed is refused by name in the dry run.

Journal lines added (the existing `LOAD` line is still written per table):

```
MODULE      role=sink|source|seed kind=firebird version=.. protocol=1 bitness=64 path=.. pid=..
TABLE-BEGIN table=T source_rows=N columns=C order_by=ID
BATCH       table=T batch=B rows=R rows_total=N chain=<sha-256 hex>     (after the target module committed it)
TABLE-DONE  table=T rows=N batches=B chain=..
```

Without `--via-modules` nothing changed. The default flips in 1.68 once the in-engine and module builds of the owner's
rehearsal set are equal (covered by the regression tests); `--resume` of an interrupted
`--via-modules` build is not in 1.67 (the journal lines and the resumable row seam are).

Rehearsal: a copy of the Firebird 4 sample database `employee.fdb`.
## Tests

* The public-surface regression test -- the public surface: the three `--help` lines, the registry entry and the docs
  carry no "internal"; on embedded Firebird 4: dry run writes nothing, `--apply` builds and verifies a NEW file and
  prints the owner's next steps (rows counted by isql, not by drag-lint), the refusals (existing target, source as
  target, `--discard` of a built target, `--for-swap` without a backup) leave the database they name byte-identical,
  and no verb renames or replaces a database.
* `tests\autotest\run_fieldrepo_regen_plan.ps1` -- RegenPlanTests: files, determinism, hash, change ids, BLOCKED,
  selection, load map, repository round trip, plan directory (pure, no Firebird).
* `tests\autotest\run_fieldrepo_regen_verify.ps1` -- RegenVerifyTests: the pure comparison; live on embedded Firebird 4:
  source -> plan -> a target built from the plan files -> verify 0 findings; positive controls (changed row, dropped
  index, dropped trigger, lower generator, duplicate row in a keyless table) each FOUND; the CLI verbs end to end.
* regen-verify exits 2 with a reason for a missing database.
* regen-build (`tests\fieldrepo\regen\build\RegenBuildTests.dpr`): pure plan reader, pump, refusals, journal; live build on embedded FB4 with exact row counts, two positive controls, --discard, drop-column, seed, ARRAY refusal, INTEG_n, charset.
  1.67: section J (the journaled pump and its resume rules over fakes); `DL_TEST_VIA_MODULES=thread|<dl-data-firebird.exe>`
  runs the whole live section again through the modules.
* legacy databases (1.66): legacy UDFs, orphaned grants, USAGE on domains, zero-length BLOBs, SQL dialect 1 refusals.
* PipeModFirebirdTests: dl-data-firebird through the protocol (caps, list,
  describe, count, ordered read with skip, the S2 write gate with positive control, zero-length / NULL BLOBs, VARCHAR
  NONE, E_ROW rolls back one batch, truncate, the exe's hello) and T-FB-PARITY (in-engine vs --via-modules build of
  one source: verify 0 on both, every table's module checksum equal; a changed value must differ).
