# Field import through a data module + Excel write -- design (lane FIELDIMPSPEC24, 2026-12-22)

Status: DESIGN, docs only. Nothing here is built. Unparked by owner ruling D13 (ledger 2026-12-22T02:12:42:
"unpark ONLY field import + Excel write (PK-FIELDIMPORT)").
Base read: tag v2.3.0 (1cf002f6a). Plan rows it feeds: FIELDIMP24, XLSXW24 (PLAN-240 wave 1), XLSXMETA25 (new,
proposed here), FIELDIMPDOC25 (PLAN-240 2.5).

Sources: SPEC-PIPEMOD (C:\TEMP\claude\lanes\archive\v167\PIPEMOD-SPEC\SPEC-PIPEMOD.md: R6, R7, 3.3, 3.5, 3.6, 4, 6,
7, 8.3, 8.4, 11.2 PIPEMOD-XLSW); PLAN-220-DATAMODULES section 6 assumption A5; `docs\wiki\data-modules.md`;
`docs\wiki\field-repository.md` + `field-repository-schema.md` (schema 12); `src\pipemod\DRagLint.PipeMod.Protocol.pas`
and `.Driver.pas`; `src\sql\DRagLint.FieldRepo.SchemaSeed.pas` (PlanSchemaChanges / ApplySchemaChanges, the `ddl`
delete scope at :1030 / :1126); `src\sql\DRagLint.FieldRepo.FbSchemaRead.pas` (TFbSchemaModel);
`src\sql\DRagLint.FieldRepo.FbTypes.pas` (20 type entries); `src\cli\DRagLint.CLI.RepoSchema.pas` (SyncOnRepo);
`src\tools\data-modules\excel\README.md` (the D02 reader rules).

Words: "field import" = filling the Field Repository (`DL_FIELDS_INFO`, `DL_DATASETS_INFO`) from the schema a data
module describes. It is NOT `repo read-dfm` (the DFM field import TT-1 already ships) and it moves NO row data.
"Excel write" = `dl-data-excel.exe` gains `write-new`: `data export --to excel` writes a NEW `.xlsx` workbook.

---------------------------------------------------------------------------------------------------------------

## 1. Goals and non-goals

Goals
* G1 `repo import-fields --kind <k>`: the repository gets the tables and fields of a Paradox folder, a CSV folder,
  an Excel workbook (and any later module) as a CHANGE SET, dry run by default -- the same contract as
  `repo seed-fb` / `refresh-schema` (checked inserts / updates, unchecked deletes, `--apply`, `--select`).
* G2 The imported rows are ordinary rows: `gen-orm`, `gen-dataservice`, the repo lint rules and `repo describe`
  read them like Firebird-sourced rows (FIELD_KIND 1, FIELD_TYPE codes from section 4).
* G3 `data export --to excel` writes the tables of any source module into one NEW workbook, one sheet per table,
  streaming and resumable like the CSV export, deterministic bytes.
* G4 Every addition is additive to `dl-data 1`: no existing module, verb, flag or journal word changes meaning.

Non-goals (slice 1)
* No row data moves in `import-fields`. No Firebird DDL is run, no database is created (that stays `repo
  regen-build`, later `--source-kind`).
* Firebird is not a field-import source through the module: `repo seed-fb` / `refresh-schema --connection` stay THE
  Firebird path (they read domains, constraints, generators; the module describes columns only).
* No schema-8 facts from a module (FactsVersion 0): FIELD_POSITION, DL_TABLES_INFO, DL_INDICES ... stay "not
  captured" for imported tables. A later slice may raise this.
* No repository schema bump (schema stays 12). Provenance lives in `DL_META` (section 3.4).
* Excel write: no formulas, no charts, no styles beyond the five below, no `.xls`, no password, no append to an
  existing workbook (Q1 "never an existing target" holds).
* No extractor / resolver surface: nothing here touches the parser, emitted rows or DRAGLINT_EXTRACTOR_VERSION.

---------------------------------------------------------------------------------------------------------------

## 2. Protocol additions (`dl-data 1`, revision 2)

The protocol NAME and MAJOR stay `dl-data 1` (`PM_PROTOCOL_NAME`, `PM_PROTOCOL_MIN = 1`). SPEC-PIPEMOD 3.3 already
makes unknown JSON keys ignorable, so every addition is a new key, a new capability or a new message that is only
sent to a module advertising the capability. A revision number makes the step visible.

### 2.1 Revision

| Item | Value |
|---|---|
| New constant | `PM_PROTOCOL_REV = 2` (Protocol.pas) |
| `hello` reply | gains `"protocol_rev": 2`. Absent = revision 1 (every 2.3 module) |
| `data modules` | prints `rev` per module; `--json` gains `protocol_rev` per module |
| Rule | the host NEVER refuses a module for its revision; it refuses a REQUEST whose capability the module lacks (2.5) |

Installed modules ship with their engine (version-equal rule, SPEC 3.3), so an installed set is always one revision.
A manifest-named older module simply lacks the new caps and gets the named refusal of 2.5.

### 2.2 New capabilities

`KNOWN_CAPS` (Protocol.pas:419) grows from 10 to 12 names. C-HELLO ("caps are known names") keeps working because the
new names are in the list.

| Cap | Meaning | Modules in slice 1 |
|---|---|---|
| `field-meta` | `describe` honours `"meta": true` (2.3); the description is deterministic for the same source bytes / folder content | fake, csv, excel, paradox (paradox: the base keys only, section 5) |
| `finish` | the module needs a `finish` request after the last `write-end` before its target is complete (2.4) | fake (switchable), excel |

`dl-data-firebird` advertises neither (the Firebird path for fields is `repo refresh-schema`, section 1).
`dl-data-csv` gets `field-meta` but not `finish` (a CSV folder is complete after each `write-end`).

### 2.3 `describe` with field meta

Request: `describe` {`table`, `meta`: true}. A module without `field-meta` ignores `meta` (unknown key) and answers a
plain `described` -- so the HOST checks the cap first and never relies on the reply shape.

Reply: `described` as today, each column object gains an optional `meta` object; the table gains `table_meta`.

| Key | Type | Meaning | Who fills it in slice 1 |
|---|---|---|---|
| `meta.label` | text | the column name as the source shows it, before any normalisation (Excel header text, Paradox field name) | all four |
| `meta.max_chars` | int | longest text value in characters over the scanned rows; only for `wire: text` with `size` 0 | csv (no export.json), excel |
| `meta.scanned_rows` | int | rows the meta scan read (`max_chars` is exact only when this equals the row count) | csv, excel |
| `meta.display_format` | text | the source's own format code (Excel `formatCode` of the column's cells, when all scanned cells share one) | excel (XLSXMETA25) |
| `meta.format_dialect` | text | `excel` | excel (XLSXMETA25) |
| `meta.display_width` | int | column width in characters (Excel `<col width>`, rounded half up) | excel (XLSXMETA25) |
| `meta.default` | text | default value text as the source states it | none in slice 1 (Paradox .VAL later) |
| `meta.edit_mask` | text | picture / edit mask | none in slice 1 (Paradox .VAL later) |
| `meta.description` | text | a comment on the column | none in slice 1 |
| `table_meta.label` | text | the table name as the source shows it (sheet name, file name without extension) | all four |
| `table_meta.source` | text | where the table lives, no credential (`<file>!<sheet>`, `<dir>\<file>.db`) | all four |

Rules:
* `meta` values are 7-bit-clean JSON strings (`\uXXXX` escapes for anything else, as every frame already does).
* `max_chars` needs a full scan for Excel / CSV: with `meta: true` the module scans the WHOLE table once (Excel:
  regardless of `infer_rows`; the inference window still decides the wire type, the scan only measures). The scan is
  read-only and streams (no row held). The host's `open` timeout does not apply; `describe` with meta uses the `done`
  timeout (3 600 000 ms default).
* A module never invents a key it cannot read; an absent key means "not stated" and the repository column stays at
  its seed default.

Driver side (Driver.pas): a NEW optional interface, so the five existing drivers compile untouched:

```pascal
/// <summary>Optional driver part behind cap field-meta: per-column facts the field repository can use.</summary>
/// <remarks>The skeleton (ModuleMain) asks Supports(Driver, IPipeModFieldMeta) once after hello; a driver that
/// lists field-meta in Caps but does not implement the interface is an E_INTERNAL at hello (conformance C-HELLO).</remarks>
IPipeModFieldMeta = interface
  ['{new GUID}']
  /// <summary>Describe plus meta for one table; scans the whole table when a meta key needs it.</summary>
  function DescribeMeta(const pTable: string): TPipeModTableMeta;
end;
```

`TPipeModTableMeta` = `Info: TPipeModTableInfo; Label, Source: string; Columns: TArray<TPipeModColumnMeta>` (same
order as `Info.Columns`); `TPipeModColumnMeta` = the keys of the table above, `-1` / `''` = not stated.

### 2.4 `finish`

| Host -> module | Reply | Notes |
|---|---|---|
| `finish` {} | `finished` {`file`, `bytes`, `sha256`} | only to a module with cap `finish`, after the last `write-end` of the job and before `close`; host timeout `done`; idempotent: a second `finish` rebuilds the same bytes from the committed parts |

Optional driver interface `IPipeModFinisher` (`function Finish: TPipeModFinishInfo`), discovered like 2.3.

### 2.5 New error and warning codes

| Code | Side | Meaning | Fatal |
|---|---|---|---|
| `E_CAP_MISSING` | HOST | the request needs a cap the module did not list in `hello`; message names the cap, the module path and the alternative (`import-fields --kind firebird` -> "use repo refresh-schema --connection") | refusal, exit 2, nothing written |
| `E_TABLE_OWNED` | HOST (import) | the table exists in the repository from another source (3.4) | refusal, exit 2 |
| `E_NAME_COLLISION` | HOST (import) | two source tables normalise to one name (3.2) | refusal, exit 2 |
| `E_NAME_TOO_LONG` | HOST (import) | a table name longer than 56 characters (3.4, O3) | refusal, exit 2 |
| `E_LIMIT` | module | a format limit (section 6.4) would be exceeded; names the limit, the table and the row / column | yes for the table |
| `W_PRECISION_TEXT` | module (excel write) | a number Excel cannot hold exactly was written as text | no |
| `W_DATE_AS_TEXT` | module (excel write) | a date outside 1900-01-01 .. 9999-12-31 written as ISO text | no |
| `W_TZ_AS_TEXT` | module (excel write) | a `tstz` / `timetz` value written as ISO text with its zone | no |
| `W_NULL_ROW` | module (excel write) | rows whose every cell is NULL (count per table): the D02 reader ends a table at an empty row | no |
| `W_EMPTY_STRING` | module (excel write) | `''` values (count per column): a reader sees them as NULL | no |
| `W_SHEET_RENAMED` | module (excel write) | table -> sheet name changed (section 6.3), names both | no |
| `W_NAME_SUFFIXED` | HOST (import) | a normalised name collided and got `_2`, `_3` (section 3.2) | no |
| `W_VALUE_CUT` | HOST (import) | a meta value longer than its repository column was cut (names column and length) | no |

`E_LIMIT` is fatal for the table, so it is NOT in `NOT_FATAL` (Protocol.pas). `E_CAP_MISSING` is host-only (like
`E_MODULE_DIED`): it is never on the wire.

---------------------------------------------------------------------------------------------------------------

## 3. Host verb: `repo import-fields`

```
drag-lint repo import-fields --kind <k> (--conn-file <file.json> | --conn-env <VAR>) [--password-stdin]
                             [--table <T>[,...]]... [--table-prefix <P>]
                             (--repo <file> | --project <project file>) [--apply | --select <id file>] [--json]
```

Same connection rules as `data list` (no credential on the command line; `--conn` / `--password` refused). Same
repository resolution as every `repo` verb (`DRagLint.FieldRepo.Locate`).

### 3.1 Flow

1. Find the module (`DRagLint.PipeMod.Registry`), `hello`. No `field-meta` in caps -> `E_CAP_MISSING`, exit 2,
   before `open` (the repository is not opened either).
2. `open read`, `list-tables` (filtered by `--table`, names as the SOURCE spells them, case-insensitive; an unknown
   name is `E_NO_TABLE`, exit 2), then `describe` with `meta: true` per table, then `close`. The module's work ends
   here; everything below runs in the engine with the module gone.
3. Build a `TFbSchemaModel` with `Source = 'module'`, `Database = '<kind>:<opened.server>'`, `FactsVersion = 0`, one
   `TFbColumn` per described column (section 4), plus a `TModuleFieldHints` map (table, field -> meta) for 3.3.
4. Scope check (3.4), then `PlanSchemaChanges` (mode below) -> change set; dry run prints it (text or `--json`,
   `RenderChangeSetText` / `RenderChangeSetJson`, unchanged renderers); `--apply` / `--select` ->
   `ApplySchemaChanges`, then the provenance keys (3.4).

Mode: an EMPTY repository -> `ssmSeed`; otherwise `ssmRefresh` with the module scope. (One verb for both: unlike
Firebird there is no "copy a registry" case, so the seed / refresh split only matters for the empty check.)

### 3.2 Names

Table name = `--table-prefix` + normalised `table_meta.label`; field name = normalised `meta.label` (or `name`).
Normalisation, in this order: trim; upper-case (invariant); every character outside `A-Z 0-9 _ $` -> `_`; runs of
`_` -> one `_`; strip leading / trailing `_`; empty -> `COLUMN_<n>` (1-based) / `TABLE_<n>`; a leading digit gets
`T_` (table) / `F_` (field); cut to 63 characters (Firebird 4 identifier limit; the repository columns are
VARCHAR(68)). Two names that collide after this get `_2`, `_3` in source order + `W_NAME_SUFFIXED` (fields) -- for
TABLES a collision is the refusal `E_NAME_COLLISION` naming both sources (use `--table` to pick or rename the source).

### 3.3 New-row values from meta (inserts only)

`PlanSchemaChanges` gains an overload taking `const pHints: TModuleFieldHints` (nil / empty = today's behaviour,
every existing caller unchanged). For an INSERTED field row the hint columns become part of the checked insert, so
the dry run shows them:

| Meta key | Repository column | Rule |
|---|---|---|
| `label` | DISPLAY_LABEL | only when it differs from FIELD_NAME; cut to 40 + `W_VALUE_CUT` |
| `display_width` | DISPLAY_WIDTH | as given |
| `display_format` (`format_dialect` excel) | DISPLAY_FORMAT | ONLY through the fixed table of section 3.5; anything else is not written |
| `default` | DEFAULTVAL | cut to 50 + warning |
| `edit_mask` | EDIT_FORMAT | cut to 20 + warning |
| `description` | DOCUMENTATION | cut to 220 + warning |

An UPDATE never writes a hint column (they are hand-kept columns: the 1.53 rule "hand-kept columns never appear"
stands). Everything else of a new row is the seed's new-row value (SchemaSeed remarks).

### 3.4 Scope and provenance (no schema bump)

Provenance key per imported table in `DL_META` (VARCHAR(63) key, VARCHAR(1000) value):
`META_KEY = 'import:' + TABLE_NAME` (so an imported table name is at most 63 - 7 = 56 characters; a longer
normalised name is the refusal `E_NAME_TOO_LONG` -- open question O3),
`META_VALUE = 'kind=<k>;conn=<opened.server>;source=<table_meta.source>;label=<table_meta.label>;zone=<Z>;at=<UTC ISO>'` (FIELDIMP24: `conn` -- the module's scrubbed server text -- is the unit "this import" is matched on, because a CSV table's `source` is its own file and a vanished file must still be in scope). Never a credential
(`source` is a path; the Paradox password, the only credential a slice-1 module takes, is never in it).

Rules, checked BEFORE planning (refusal = exit 2, nothing written):
* `E_TABLE_OWNED`: a planned table already has `DL_FIELDS_INFO` rows but no `import:` key (it came from Firebird,
  `read-dfm` or a hand edit) -> refused, naming the table and advising `--table-prefix`.
* `E_TABLE_OWNED`: the table's `import:` key names another `kind` or `source` -> refused the same way.
* Delete scope (the `ddl` rule generalised): a `module` model may plan deletes ONLY for tables whose `import:` key
  matches this kind + source. Today `FFromDdl := SameText(pModel.Source, 'ddl')` (SchemaSeed.pas:1030); the lane
  turns it into `FScoped := SameText(Source, 'ddl') or SameText(Source, 'module')` with the module scope = the matching
  `import:` tables (so a vanished SHEET becomes unchecked deletes of its rows, a vanished column one unchecked
  delete, exactly as refresh-schema does for Firebird). A `ddl` run behaves byte-for-byte as before (regression case).
* `ApplySchemaChanges` writes / refreshes the `import:` key of every table that had at least one applied change and
  removes the key of a table whose last row was deleted. A dry run writes nothing (also no `DL_META` stamp).

`DL_DATASETS_INFO`: unchanged rule -- a dataset row is generated for every table with a primary key. Paradox keyed
tables get one; Excel sheets and CSV files have no key, so none (open question O-ORM6).

### 3.5 Excel format codes accepted into DISPLAY_FORMAT

Only these (exact `formatCode`, case-sensitive) are written; the right column is the Delphi `DisplayFormat`:

| Excel | DISPLAY_FORMAT |
|---|---|
| `0` | `0` |
| `0.00` | `0.00` |
| `#,##0` | `#,##0` |
| `#,##0.00` | `#,##0.00` |
| `0%` | (not written: Delphi has no percent scaling) |
| `yyyy-mm-dd` | `yyyy-mm-dd` |
| `dd.mm.yyyy` | `dd.mm.yyyy` |
| `dd/mm/yyyy` | `dd/mm/yyyy` |
| `hh:mm` | `hh:nn` |
| `hh:mm:ss` | `hh:nn:ss` |
| `yyyy-mm-dd hh:mm:ss` | `yyyy-mm-dd hh:nn:ss` |

(Excel `mm` after `hh` is minutes; Delphi uses `nn`. A built-in numFmtId without a formatCode is not written.)

### 3.6 Output and exit codes

As `refresh-schema`: the change set, `warning: ...` lines, `dry run: nothing written (add --apply, or --select
<file>, to write)`, then the applied log. Exit 0 done; 1 failure (module error mid-describe, repository missing for
a non-seed run that names `--repo` of a non-repository file); 2 refused (every `E_*` above, a `--select` id that is not
in the set); 3 unknown flag. Refusal line: `repo import-fields: REFUSED <code> <kind> <table>: <message>`.

---------------------------------------------------------------------------------------------------------------

## 4. Wire type -> repository type (FIELD_TYPE codes)

The model column carries Firebird type codes so that `FbTypes` gives FIELD_AS_TYPE / VAR_TYPE exactly as for a
Firebird column (no second type dictionary). FIELD_LENGTH is bytes (UTF8 = 4 bytes per character).

| wire | condition | FIELD_TYPE / SUB_TYPE | LENGTH / CHAR_LENGTH / SCALE / PRECISION | VAR_TYPE via FbTypes |
|---|---|---|---|---|
| bool | | 23 / 0 | 1 / - / 0 / - | Boolean |
| i16 | | 7 / 0 | 2 | integer |
| i32 | | 8 / 0 | 4 | integer |
| i64 | | 16 / 0 | 8 | Int64 |
| f32 | | 10 / 0 | 4 | double |
| f64 | | 27 / 0 | 8 | double |
| dec | precision p 1..18, scale s known | 16 / 1 (NUMERIC) | 8 / - / -s / p | TBCD |
| dec | p 19..38 | 26 / 1 | 16 / - / -s / p | TBCD |
| dec | precision unknown (0: Excel, CSV) | 25 / 0 (DECFLOAT(34)) | 16 | TBCD |
| date | | 12 / 0 | 4 | TDateTime |
| time | | 13 / 0 | 4 | TDateTime |
| ts | | 35 / 0 | 8 | TSQLTimeStamp |
| tstz | | 29 / 0 | 12 | TSQLTimeStampOffset |
| timetz | | 28 / 0 | 8 | TDateTime |
| text | `size` n 1..8191, not fixed | 37 / 0 (VARCHAR) | 4n / n, CHARSET UTF8 | string |
| text | `fixed: true`, n 1..8191 | 14 / 0 (CHAR) | 4n / n, CHARSET UTF8 | string |
| text | `size` 0, `meta.max_chars` m | VARCHAR(bucket(m)) | bucket = smallest of 10, 20, 35, 50, 100, 255, 1000, 4000, 8191 that is >= m (m 0 -> 10) | string |
| text | n or m > 8191 | 261 / 1 (BLOB SUB_TYPE TEXT) | 8 | TStringList |
| bytes | n 1..32765 | 37 / 1 (VARCHAR ... OCTETS) | n / n | TBytes |
| blob | | 261 / 0 | 8 | TPicture (FbTypes entry; see O-ORM3) |
| memo | | 261 / 1 | 8 | TStringList |
| unsupported | | -- | the TABLE's inserts are planned as BLOCKED changes with reason `wire unsupported: <col> (<native>)`; other tables go on | -- |

NULL_FLAG = 1 when `nullable` is false; PRIMARY_KEY from `key`; `identity: true` -> no SEQUENCE_NAME, no TRIGGERED
(no generator exists for a module table). 8191 = the largest UTF8 VARCHAR whose byte length (4n) still fits the
SMALLINT FIELD_LENGTH. The bucket list is a default (O-ORM2).

**Amended by the owner rulings O-ORM1..9 (2026-12-22, built in FIELDIMP24):** bool = BOOLEAN NOT NULL DEFAULT FALSE; date`r
= DATE and ts / tstz = TIMESTAMP WITH TIME ZONE (29), all NOT NULL DEFAULT the none-date 1899-12-30; unsized text = VARCHAR(10 /
20 / 35 / 50 / 100 / 200) over the measured max, BLOB SUB_TYPE TEXT above 200 or when not measured; blob VAR_TYPE TBytes
(TPicture only for an image native); a native Money dec = NUMERIC(18,4) typed Currency; an identity column = BIGINT with a
planned sequence GEN_<T>_<F> (SEQUENCE_NAME, TRIGGERED). The table above is otherwise unchanged.

---------------------------------------------------------------------------------------------------------------

## 5. Module side for field import

| Module | Change |
|---|---|
| fake | implements `IPipeModFieldMeta` over its fixture tables (every key of 2.3 filled on table `FIELDMETA`); conn fault switches `no_field_meta` (cap dropped from hello) and `meta_garbage_at_column` (an invalid meta value) for the positive controls |
| csv | `field-meta`: `label` = header text, `table_meta.label` = file name without `.csv`, `source` = the file path; with `export.json` the declared types and sizes; without it every column is `text` size 0 and the scan fills `max_chars` / `scanned_rows` |
| excel | slice 1 (XLSXW24 owns the driver): `label`, `table_meta.*`, `max_chars`, `scanned_rows`. `display_format` / `display_width` need reader changes (styles per column, `<cols>`) -> XLSXMETA25 (2.5) |
| paradox | `label` = field name as BDE gives it, `table_meta.source` = `<dir>\<file>.db`; type facts from `FieldDefs` already in `describe`. Validity checks (.VAL: required, default, picture, min / max, lookup) = a later slice (O5) |
| firebird | nothing (no cap; refused by name, section 2.5) |

ModuleMain (skeleton): on `describe` with `meta: true` and the driver supporting `IPipeModFieldMeta`, it calls
`DescribeMeta` and writes the `meta` / `table_meta` keys; otherwise the plain describe (unchanged path).

---------------------------------------------------------------------------------------------------------------

## 6. Excel write (`dl-data-excel.exe` gains `write-new`, `truncate`, `finish`)

### 6.1 Host side

`data export --kind <k> ... --output <new folder> [--to csv|excel]` (default `csv`: today's behaviour byte for byte).
With `--to excel` the sink module is `excel` instead of `csv`; everything else of `data export` holds: dry run
without `--apply`, batches of `--batch-rows`, the journal, `data resume`, `data discard`, Ctrl+C, `stop-now`.

* The workbook is `<output>\<leaf of output>.xlsx` (`--output C:\out\budget` -> `C:\out\budget\budget.xlsx`); the
  sink conn is `{"file": "<that path>"}`. Q1 holds: `--output` must be new or empty (`E_TARGET_NOT_NEW`).
* Dry run lists per table the sheet name (6.3), the row count, and every refusal that is known before writing:
  a `blob` / `bytes` column (`E_TYPE_UNSUPPORTED`), more than 16 384 columns or more than 1 048 575 source rows
  (`E_LIMIT`, when the source count is exact).
* After the last table's `write-done`: `finish` (timeout `done`), journal line
  `FINISHED file=<path> bytes=<n> sha256=<hex>`, then `EXPORTED` as today. A resume whose journal has every
  `TABLE-DONE` but no `FINISHED` sends only `finish`.
* `data discard` additionally accepts `<leaf>.xlsx` and `.dl-data-job\xlsx\*` in a job-owned folder.
* The module without cap `write-new` + `finish` (a 2.3 module named in the manifest) -> `E_CAP_MISSING`, exit 2.

### 6.2 Module write path

* `open write-new` {conn.file}: the file must not exist and its folder must be new / empty or carry this job's
  `.dl-data-job` (S2; the same check the CSV module makes) -> else `E_TARGET_NOT_JOB_OWNED`.
* Parts: `<output>\.dl-data-job\xlsx\sheet<N>.xml.part` (N = 1-based table order) + `sheet<N>.len`.
  `write-begin` (first_batch 0) writes the sheet head: XML declaration, `<worksheet>`, `<cols>` (6.5), `<sheetData>`,
  the header row (row 1, style 1). Each batch: append the `<row>` elements, `FlushFileBuffers`, record the part
  length in `.len`, then `ack` (= the CSV module's "transaction"). `truncate` / resume cut the part back to the
  recorded length (CSV 8.3 rule, same code path shape).
* `write-end` closes nothing yet (the part stays open-ended); `finish` writes the closing `</sheetData></worksheet>`
  into the zip entry stream (never into the part), assembles the package into `<file>.tmp`, flushes, renames to
  `<file>`, deletes nothing (discard does that). Idempotent.
* Package, entries in THIS order: `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`,
  `xl/styles.xml`, `xl/worksheets/sheet1.xml` .. `sheetN.xml`. No `docProps` (it would carry a time), no
  `sharedStrings.xml` (all text is `t="inlineStr"`), no calcChain, no theme. Deflate. Entry time stamps fixed at
  1980-01-01 00:00:00 so the same rows give the same bytes. Step 0 of XLSXW24: if `System.Zip.TZipFile` cannot pin
  the entry time (check the `Add(Stream, LocalHeader)` overload), write the header time through that overload; if
  neither works, the determinism test compares the sha256 of every ENTRY's uncompressed bytes instead of the file.
* Step 0 also checks that the D02 reader opens a package without `sharedStrings.xml`; if it does not, the writer adds
  an empty `<sst count="0" uniqueCount="0"/>` part (and the content type) -- do not change the reader in XLSXW24.

### 6.3 Sheet names

From the table name: every `[ ] : * ? / \` -> `_`; cut to 31 characters; empty -> `Sheet<N>`; a name equal
(case-insensitive) to an earlier sheet or to `History` gets `~2`, `~3` (cut so the result is <= 31). Each change =
`W_SHEET_RENAMED table=<T> sheet=<S>`. The dry run prints the final names.

### 6.4 Cells and limits

| wire | cell | rule |
|---|---|---|
| NULL | no `<c>` element | an all-NULL row is written as `<row r="n"/>` + counted into `W_NULL_ROW` |
| bool | `t="b"`, `1` / `0` | |
| i16 / i32 | number | |
| i64 | number when abs <= 2^53; else `inlineStr` of the decimal text + `W_PRECISION_TEXT` | Excel holds 15-16 digits |
| f32 / f64 | number, shortest round-trip text (`FloatToStr` invariant, `E` form kept); NaN / Inf -> `E_ROW` | |
| dec | number with the wire text as `<v>` when it has <= 15 significant digits and no exponent beyond Excel's range (1E-307 .. 9.99E+307); else `inlineStr` + `W_PRECISION_TEXT` | |
| date | serial (1900 system, the phantom 1900-02-29 accounted: dates >= 1900-03-01 are +1) style 2; before 1900-01-01 or after 9999-12-31 -> ISO `inlineStr` + `W_DATE_AS_TEXT` | |
| time | fraction of a day (units / 864 000 000) written with 17 significant digits, style 4 | the D02 reader rounds back to the same 100 us unit |
| ts | serial + fraction, style 3; range rule of `date` | |
| tstz / timetz | ISO 8601 with offset / zone as `inlineStr` + `W_TZ_AS_TEXT` | |
| text / memo | `t="inlineStr"`, `<is><t xml:space="preserve">`; XML-escaped; characters XML 1.0 forbids -> `_xHHHH_`; a literal `_xHHHH_` in the text -> `_x005F_xHHHH_` (the reader's `XlsxUnescapeXString` inverts both); `''` -> no cell + `W_EMPTY_STRING`; more than 32 767 characters -> `E_ROW` naming cell and length | never `<f>`: a text starting with `=`, `+`, `-`, `@` is a string cell, never a formula |
| bytes / blob | refused at dry run / `write-begin` with `E_TYPE_UNSUPPORTED` | reports carry no binary |

Limits (each `E_LIMIT`, fatal for the table, named): 1 048 575 data rows per sheet (row 1 is the header);
16 384 columns; 4 GiB uncompressed per sheet part and per package (no Zip64 promise in slice 1; see O6). Excel
has no fixed sheet count, so the writer sets no sheet limit.

### 6.5 Styles and widths

`styles.xml` with exactly five cell formats: 0 General; 1 header (bold font); 2 date `yyyy-mm-dd` (numFmtId 164);
3 timestamp `yyyy-mm-dd hh:mm:ss` (165); 4 time `hh:mm:ss` (166). `<cols>`: width per column = clamp(`size`, 8, 60)
characters for text with a size, 12 for date / numbers, 20 for ts, 8 for bool, 30 for text without size. Same input
-> same `styles.xml` and `<cols>` bytes.

---------------------------------------------------------------------------------------------------------------

## 7. Conformance cases (SPEC-PIPEMOD section 7 suite, `tests\pipemod\PipeMod.Conformance.pas`)

New groups; each has a positive control on the fake (the switch that must make it FAIL), and the suite still prints
run / skipped / failed and fails on zero run. A check skipped for a missing cap is reported skipped BY NAME.

| Group | Checks | Positive control |
|---|---|---|
| C-HELLO (extended) | `protocol_rev` = 2 when present; `field-meta` in caps <=> the driver supports `IPipeModFieldMeta`; same for `finish` / `IPipeModFinisher`; the 12 known cap names | fake `no_field_meta` drops the cap but keeps the interface -> check fails |
| C-META | `describe` with `meta: true`: every column of the fixture has the descriptor's literal `label`; `max_chars` / `scanned_rows` equal the literals; two runs give byte-equal `described` frames (determinism); `describe` WITHOUT `meta` gives exactly the 2.3 reply bytes | `meta_garbage_at_column` -> value check fails |
| C-META-RO | the fixture's bytes (sha256) are equal before / after a meta describe (S1) | -- (covered by C-RO's control) |
| C-FINISH (cap `finish`) | `finished.sha256` = sha256 of the file; a second `finish` gives the same bytes; kill after the last `write-end`, resume -> only `finish` runs, same sha256 | fake `finish_corrupt` (writes one wrong byte) -> sha check fails |
| C-WRITE (excel) | existing C-WRITE list with kind excel: read back = written (through the D02 reader, `types` = the written wire types); one part flush per batch; kill after ack N -> parts hold exactly batches 0..N; `E_ROW` (a 32 768-char text) fails the table only | -- (existing controls) |

Host-side cases (DLTester area `v240fieldimp24`, in-process + exe):

| # | Case | Expect |
|---|---|---|
| H1 | `import-fields --kind fake` on an empty repo, dry run | change set = literal list (inserts per field of the fixture, hint columns included); repository bytes unchanged |
| H2 | same with `--apply` | `DL_FIELDS_INFO` rows = literals (FIELD_TYPE / VAR_TYPE per section 4 for every wire type); `import:` keys written |
| H3 | second run, fixture unchanged | empty change set (idempotent) |
| H4 | fixture column removed | one UNCHECKED delete; `--apply` keeps the row; `--select all` deletes it |
| H5 | a repository with Firebird-sourced table of the same name | `E_TABLE_OWNED`, exit 2, repository bytes unchanged; with `--table-prefix X_` -> accepted |
| H6 | `--kind firebird` (cap absent) | `E_CAP_MISSING` naming `repo refresh-schema --connection`, exit 2, the repository is not created (CONTROL of the plan row) |
| H7 | `--kind fake` with `no_field_meta` | `E_CAP_MISSING` (positive control of the cap check through a module that otherwise works) |
| H8 | names: `"Unit price"`, `"unit-price"`, `"1st"` | `UNIT_PRICE`, `UNIT_PRICE_2` + `W_NAME_SUFFIXED`, `F_1ST`; DISPLAY_LABEL = the original texts |
| H9 | an `unsupported` column | that table's inserts BLOCKED with the reason; other tables applied |
| H10 | `refresh-schema --ddl` regression | byte-identical change set and repository to the 2.3 engine on the existing ddl fixtures (the FScoped change must not move a ddl run) |
| H11 | credential canary in the Paradox conn (fake with `leak_password` off) | the canary appears in no `DL_META` value, no output line, no `--json` |

Excel write host cases (DLTester area `v240xlsxw24`):

| # | Case | Expect |
|---|---|---|
| X1 | `data export --kind fake --to excel --apply` on the golden tables (every writable wire type, NULLs, no all-NULL row, no `''`) | the workbook read back by the D02 reader with `types` = source wire types, exported to CSV, is byte-equal to the CSV export of the same source |
| X2 | same run twice into two new folders | byte-identical `.xlsx` (or, per 6.2 step 0, identical entry hashes) |
| X3 | a text `=1+1`, `+A1`, `-2`, `@SUM(A1)` | each a `t="inlineStr"` cell, no `<f>` anywhere in the package (CONTROL of the plan row); read back as the same text |
| X4 | i64 2^53 + 1, a 20-digit dec | `inlineStr` + `W_PRECISION_TEXT`; read back as the same text |
| X5 | 1899-12-31, 1900-02-28, 1900-03-01, 9999-12-31, time 23:59:59.9999 | serials / ISO text per 6.4; read back equal |
| X6 | `_x0041_` literal, U+0001 | read back equal |
| X7 | kill the host after ack N, `data resume` | final file sha256 = X1's |
| X8 | a `blob` column | dry run `E_TYPE_UNSUPPORTED`, nothing written |
| X9 | an existing workbook path / non-empty folder | `E_TARGET_NOT_NEW`, file untouched |
| X10 | 1 048 576 data rows (generated, streamed) | `E_LIMIT` at the 1 048 576th row, earlier tables complete, journal FAILED for that table |
| X11 | memory: a 2 million cell export | module peak working set under 64 MiB + 3 batches (C-MEM bound) |

---------------------------------------------------------------------------------------------------------------

## 8. Plan rows (replace / refine PLAN-240 rows FIELDIMP24, XLSXW24; add XLSXMETA25)

Common: base = the 2.4 wave-1 base named in BRIEF-240-COMMON; worktree / scratch / NOTES on E: per the brief; Delphi
needed (C = y) -- these rows start only after "Delphi back"; extraction surface X = n; test first in Delphi (DLTester),
no new .ps1; lint all rules on per changed unit (brief); docs: `--help`, README, AI-USAGE, wiki, registry entry in the
same lane for a new verb / flag (docs-sync + feature-registry guards), `featuregen verify --id data-modules --by ENGINE`
(and `--id field-repository` for FIELDIMP24).

**Commit-1 rule (the PIPEMOD-CORE pattern).** FIELDIMP24's FIRST commit, within 45 minutes of its start, is the
protocol surface for BOTH rows: Protocol.pas constants (`PM_PROTOCOL_REV`, the two caps in `KNOWN_CAPS`, `finish` /
`finished` message names, `E_LIMIT`, the warning codes, `E_CAP_MISSING`), Driver.pas (`IPipeModFieldMeta`,
`IPipeModFinisher`, the two records), ModuleMain.pas hello `protocol_rev` + the two dispatch branches (meta describe,
finish), and the fake's interface stubs. XLSXW24 branches from that commit (ledger `FIELDIMP24 COMMIT1 <sha>`).
After commit 1, FIELDIMP24 and XLSXW24 are file-disjoint.

### FIELDIMP24 | field import through a data module: protocol + host verb | 4 h | omit | C y | X n | depends: FIELDIMPSPEC24
* Files (owned): `src\pipemod\DRagLint.PipeMod.Protocol.pas`, `.Driver.pas`, `.ModuleMain.pas`;
  `src\sql\DRagLint.PipeMod.Client.pas` (describe-with-meta call); `tests\pipemod\PipeMod.FakeDriver.pas` +
  `src\tools\data-modules\fake\*`; `src\tools\data-modules\csv\PipeMod.Csv.Driver.pas` (field-meta);
  `src\tools\data-modules\paradox\PipeMod.Paradox.Driver.pas` (label / source only); NEW
  `src\sql\DRagLint.FieldRepo.ModuleImport.pas` (model + hints + names + scope + provenance);
  `src\sql\DRagLint.FieldRepo.SchemaSeed.pas` (pHints overload, FScoped); NEW `src\cli\DRagLint.CLI.RepoImportFields.pas`;
  `tests\pipemod\PipeMod.Conformance.pas` (C-HELLO ext, C-META, C-FINISH on the fake);
  DLTester area `v240fieldimp24`; HUBS (append): CLI dispatch, HelpText, drag-lint.dpr/.dproj, DLTester1.dpr,
  features\entries\field-repository.json, docs\wiki\field-repository.md (section "import-fields").
* Steps: commit 1 (above); RED: H1-H11 + C-META / C-HELLO-ext against the stub (verb answers "not built", fake has no
  meta) -- count in the ledger; build ModuleImport (sections 3, 4) and the verb; csv + paradox meta; GREEN.
* Accept: H1-H11 RED on the stub -> GREEN; C-META / C-HELLO-ext green on fake + csv (+ paradox where BDE is present,
  exit-77 skip otherwise, named); CONTROL H6 (firebird -> `E_CAP_MISSING`, documented text); H10 regression
  byte-identical; lint all rules on the changed units.
* Registry: entry `field-repository` gains surface `cli:repo import-fields` (status experimental), usage + flags;
  entry `data-modules` notes the `field-meta` cap.

### XLSXW24 | Excel write (dl-data-excel `write-new` + `finish`, `data export --to excel`) | 4 h | sonnet | C y | X n | depends: FIELDIMP24 commit 1
* Files (owned): NEW `src\tools\data-modules\excel\DRagLint.PipeMod.XlsxWriter.pas` (+ `.Cells.pas` if past ~800
  lines); `src\tools\data-modules\excel\PipeMod.Excel.Driver.pas` (write path + slice-1 field-meta keys of section 5);
  `src\sql\DRagLint.PipeMod.Job.pas` (finish step, FINISHED journal word, resume rule); `src\cli\DRagLint.CLI.Data.pas`
  (`--to`, discard list, dry-run lines); `tests\pipemod\XlsxWriterTests.pas`; `tests\pipemod\PipeMod.ConfFixture.Excel.pas`
  (write fixture); DLTester area `v240xlsxw24`; `src\tools\data-modules\excel\README.md`; `docs\wiki\data-modules.md`
  section "Excel"; HUBS: HelpText (`data export` line), DLTester1.dpr, features\entries\data-modules.json.
* Steps: step 0 (6.2: zip time stamp, reader without sst -- record both answers in NOTES); RED: X1-X11 + C-FINISH /
  C-WRITE (excel) against a stub writer that writes an empty package; implement 6.2-6.5; GREEN.
* Accept (PLAN-240 wording kept): X1 golden rows read back by the D02 reader byte-equal; CONTROL X3 (formula-looking
  text written as a string cell, no `<f>`); X2 determinism; X7 resume sha256-equal; X10 `E_LIMIT`; layout / PE
  bitness guards green with the rebuilt module; lint all rules on.
* Registry: entry `data-modules`: surface `cli:data export --to excel`, notes "excel: read + write-new".

### XLSXMETA25 (NEW, 2.5) | Excel field meta: display_format + display_width | 2 h | sonnet | C y | X n | depends: XLSXW24 merged, FIELDIMP24 merged
* Files: `src\tools\data-modules\excel\DRagLint.PipeMod.XlsxReader.pas` (expose per-column style formatCode and
  `<cols>` width), `PipeMod.Excel.Driver.pas` (meta keys), `tests\pipemod\XlsxReaderTests.pas` (new cases),
  fixture generator (new workbook with formats and widths; SHA-256 in fixture.json), area `v250xlsxmeta25`.
* Accept: a column whose cells share `#,##0.00` -> `display_format` `#,##0.00`; mixed formats -> key absent; a
  `hh:mm` column -> repository DISPLAY_FORMAT `hh:nn` through `import-fields` (table 3.5); `0%` -> not written
  (control); width 12.7 -> 13.

### FIELDIMPDOC25 (PLAN-240 row kept) -- adds: section 3.5 table and the limits of 6.4 on the wiki pages; entries stay
"experimental" (this spec does not promote them).

---------------------------------------------------------------------------------------------------------------

## 9. Open questions

ORM questions go to orm3-a0 through the controller (ledger lines `FIELDIMPSPEC24 QUESTION orm3-a0: ...`). Every
question has a default; the rows above are buildable on the defaults, and each answer names what would change.

| # | Question | Default (used by FIELDIMP24) | If answered otherwise |
|---|---|---|---|
| O-ORM1 | No-NULL ORM rule for imported date / ts | ANSWERED (owner 2026-12-22): the no-NULL rule applies to imports -- date / ts / tstz NOT NULL DEFAULT '1899-12-30' (ts: '1899-12-30 00:00:00'); NULL source values load as the sentinel (data load, not import-fields) | built in FIELDIMP24 (ModuleImport MapWire; H2 literals) |
| O-ORM2 | Text without a declared size | ANSWERED: VARCHAR only below 250 -- buckets 10 / 20 / 35 / 50 / 100 / 200 over the measured max; data over 200 (or not measured) = BLOB SUB_TYPE TEXT. A per-column user override is a later slice (tail) | built in FIELDIMP24 (TEXT_BUCKETS) |
| O-ORM3 | Binary blob VAR_TYPE | ANSWERED: TBytes by default (VAR_TYPE override hint, stable on refresh); TPicture only when the column is known to hold an image (native Graphic / Image / Picture / Bitmap; a user choice later) | built in FIELDIMP24 (TModuleFieldHint.VarType) |
| O-ORM4 | Zone-less legacy timestamps | ANSWERED: TIMESTAMP WITH TIME ZONE (29, TSQLTimeStampOffset); the import assigns the station's zone, configurable with --zone (recorded as zone= in the DL_META provenance); date-only and TIME unchanged | built in FIELDIMP24 |
| O-ORM5 | Money | ANSWERED: a native Money column -> NUMERIC(18,4) typed Currency (VAR_TYPE override); other decimals keep the section 4 rule (statistics shown as 0.## are not currency) | built in FIELDIMP24 |
| O-ORM6 | Imported tables as gen-orm candidates | ANSWERED: every imported table is a gen-orm candidate + a dataset definition for keyed tables; the user can untick (change set, dry run by default); nothing is generated until confirmed | as built (ordinary rows) |
| O-ORM7 | Booleans | ANSWERED: BOOLEAN NOT NULL DEFAULT FALSE | built in FIELDIMP24 |
| O-ORM8 | Name normalisation | ANSWERED: as specified (UPPER, _, T_ / F_ prefix, 63 characters; Tmc<T> / F<Field>) | as built (NormaliseImportName) |
| O-ORM9 | Autoincrement | ANSWERED: sequence GEN_<TABLE>_<FIELD> + identity default (the column becomes BIGINT so SEQUENCE_NAME / TRIGGERED are set), set past the max imported value when the data is loaded (tail: import-fields moves no rows); an existing generator with a non-conforming name must be reported and offered for rename / reuse, never duplicated (tail, see FIELDIMP24 NOTES) | built in part in FIELDIMP24 |
| O1 | Verb name `repo import-fields` (one verb, seed or refresh by emptiness) vs a `--kind` source on `repo seed-fb` / `refresh-schema` | `repo import-fields` (the `-fb` verbs stay Firebird-only) | CLI unit + docs only |
| O2 | Excel write target: `<output>\<leaf>.xlsx` in a new folder (journal beside it) vs `--output <new file.xlsx>` | the folder form (Q1, job folder, discard unchanged in shape) | CLI.Data + Job only |
| O3 | `DL_META` key length 63 limits an imported table name to 56 characters (`import:` prefix). Refuse longer names, or hash-key them? | refuse with `E_NAME_TOO_LONG` naming the table, advise a shorter `--table-prefix` / source name | ModuleImport only |
| O4 | `--to excel` for `repo regen-build` drops / reports? | not in scope (data export only) | -- |
| O5 | Paradox validity checks (.VAL: required, default, picture, min / max, table lookup -> DESTTABLE) as meta: when? | later slice, own row after 2.5 (needs BDE `DbiGetVchkDesc` research) | new row |
| O6 | Zip64: is the 4 GiB per part / package limit acceptable for reports, or must slice 1 write Zip64? | 4 GiB, `E_LIMIT`; lifted later if Studio 13.2 System.Zip writes Zip64 (check after "Delphi back") | XlsxWriter package code |

---------------------------------------------------------------------------------------------------------------

## 10. Risks

| Risk | Guard |
|---|---|
| The FScoped change moves a `--ddl` refresh | H10 byte-identical regression on the existing ddl fixtures, RED-capable (run it on a deliberately unscoped build once to see it fail -- note the result in NOTES) |
| A meta scan of a huge sheet looks like a hang | `describe` with meta uses the `done` timeout; progress lines on stderr (existing `progress` message, per 1 s) |
| Excel opens the file but shows a repair prompt | X1 reads through the D02 reader only; one manual open in Excel is an owner step on the release test page, not a lane gate (releases do not wait for owner tests) |
| A module advertises a cap without the interface | C-HELLO-ext + E_INTERNAL at hello |
| A credential reaches `DL_META` | H11 canary |
