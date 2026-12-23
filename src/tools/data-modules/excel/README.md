# Excel reader and writer cores (`DRagLint.PipeMod.XlsxReader*`, `DRagLint.PipeMod.XlsxWriter` / `XlsxTarget`)

The `.xlsx` reader the Excel data module (`dl-data-excel.exe`, SPEC-PIPEMOD 8.4) is built on. Pure Object Pascal:
`System.Zip` over a share-deny-none file stream plus a forward-only XML pull reader. No Excel, no OLE / COM, no ACE
driver, so it runs in Win64 and on a server. Since 2.4 (lane XLSXW24) the module also writes a NEW workbook (write-new +
finish); see "Writer" below.

| Unit | Content |
|---|---|
| `DRagLint.PipeMod.XlsxReader.pas` | the API: `TXlsxOptions`, `TXlsxWorkbook`, `TXlsxSheetReader`; package, shared strings (spool), styles, sheet scan |
| `DRagLint.PipeMod.XlsxReader.Infer.pas` | value rules: number-format date detection, exact number analysis, 1900 / 1904 serials, ISO `t="d"`, inference table, per-cell fit |
| `DRagLint.PipeMod.XlsxReader.Xml.pas` | `TXlsxXmlReader`, the pull reader (local names, entities, CDATA), `XlsxUnescapeXString` |

## Driver mapping (for the module driver)

```pascal
Book := TXlsxWorkbook.Create(Conn.file, TXlsxOptions.OfConn(Conn, Job.TmpDir), OnWarning);  // E_OPEN / E_NO_TABLE
ListTables  -> Book.Sheets            (kind: sheet; chart sheets are never tables)
Describe    -> Book.OpenSheet(T).Columns
Count       -> Book.CountRows(T)       (exact, a full pass: cap count-exact)
BeginRead   -> Reader := Book.OpenSheet(T); Columns
ReadRow     -> Reader.Next(Row)        (E_ROW raised here, fatal for the table)
EndRead     -> Reader.Free             (before Book.Free)
```

Warnings (`OnWarning(code, msg, sheet, column)`): `W_MIXED_COLUMN`, `W_HEADER_EMPTY`, `W_HEADER_DUPLICATE`,
`W_CELL_ERROR` (at most 10 per sheet), `W_ROWS_AFTER_EMPTY`, `W_INVALID_DATE`, `W_SPOOL_NO_TMPDIR`. A warning never
loses data: the value it names is delivered as the message says (NULL for an error cell / the phantom date).

## Rules (SPEC-PIPEMOD 8.4, and the choices the spec left open)

* conn: `file`, `header_row` (1), `infer_rows` (200; 0 = scan the whole sheet first), `sheet` (only that sheet is a
  table), `types` (`{"COL": "text"}`; text, bool, i64, dec, date, ts, time; names case-insensitive; a name a sheet does
  not have is ignored, so one conn serves every sheet).
* Header: trimmed; empty -> `COLUMN_n`; repeats (case-insensitive) -> `_2`, `_3`; a numeric header is its stored text.
  The column count is the last non-empty header cell, widened to the last column holding data in the inference window.
* Inference over the first `infer_rows` data rows: all integral within Int64 -> `i64`; all numeric -> `dec` (the stored
  text, `E` form kept); all date-formatted -> `date` (whole days) / `time` (below one day, time format) / `ts` (anything
  with a time part); all boolean -> `bool`; all text or all empty -> `text`; mixed -> `text` + `W_MIXED_COLUMN`.
  Error cells do not vote. Elapsed formats (`[h]:mm:ss`) are numbers, not times.
* Validation after the window: a cell that does not fit is `E_ROW` (sheet, column, 0-based data row; the message names
  the cell, the value and the advice `infer_rows 0` / `types`). `text` takes every cell losslessly (number as stored,
  date-formatted number as ISO 8601, boolean as TRUE / FALSE) -- so a text column never raises. A value right of the
  last column is `E_ROW` too.
* The table ends at the first entirely empty row (a missing row number counts as empty); non-empty rows below it are
  counted into `W_ROWS_AFTER_EMPTY`. An empty shared string is NULL like an empty cell.
* Dates: 1900 system with the phantom 1900-02-29 (serial 60 -> NULL + `W_INVALID_DATE`; serials 1-59 shift by one day),
  1904 system from `workbookPr date1904`. Time = round(fraction x 864 000 000) units of 100 microseconds.
* Refused with `E_OPEN`: missing file, `.xls` (BIFF), any OLE2 compound file (a password-protected `.xlsx` is one),
  `.xlsb`, no ZIP signature, no workbook part, malformed XML.
* `sharedStrings.xml` larger than 64 MiB (uncompressed, from the ZIP directory) is spooled to `job.tmp_dir`
  (`xlsx-sst-<guid>.tmp`, offsets in memory, a 4096-entry cache) and deleted when the workbook is freed; without a temp
  folder it stays in memory with `W_SPOOL_NO_TMPDIR`.

## Tests

DLTester area `v220d02` (`tests\pipemod\XlsxReaderTests.pas`) over the generated fixture set in
`tests\pipemod\fixtures\excel` (`PipeMod.XlsxFixture.pas`; regenerate on purpose with `XlsxMakeFixture.exe <dir>`;
`fixture.json` holds the SHA-256 and a test proves a fresh run is byte-identical). The 70 MiB spool workbook is built
at test time.

## Writer (2.4, lane XLSXW24; spec `docs\superpowers\specs\2026-12-22-field-import-excel-write-design.md` section 6)

| Unit | Content |
|---|---|
| `DRagLint.PipeMod.XlsxWriter.pas` | cell XML (6.4), styles (6.5), the package parts, `TXlsxZipWriter` (deterministic: raw deflate, every entry stamped 1980-01-01 00:00) |
| `DRagLint.PipeMod.XlsxTarget.pas` | `TXlsxWriteTarget`: claim of the job-owned folder, one durable part per sheet, batches, truncate, finish |
| `src\pipemod\DRagLint.PipeMod.XlsxNames.pas` | limits and the sheet-name rule, shared with the host (`data export --to excel` dry run) |

* conn (write-new): `file` -- a NEW workbook. Its folder must be new / empty, hold only the host's `.dl-data-job`
  folder, or carry this job's `.dl-data-job\job.id` (resume). Anything else is `E_TARGET_NOT_JOB_OWNED`.
* Parts: `.dl-data-job\xlsx\sheet<N>.xml.part` (sheet head + committed rows), `sheet<N>.len` (`<bytes> <rows>
  <header bytes>`, replaced atomically), `sheet<N>.json` (table, sheet name, columns). One batch = append, flush,
  `.len` -- a reopen cuts each part back to its `.len`; `truncate` cuts to the header row.
* `finish` assembles `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`,
  `xl/styles.xml`, `xl/worksheets/sheet1.xml` .. into `<file>.tmp`, flushes, renames; idempotent. No docProps, no
  sharedStrings (all text is `t="inlineStr"`), no calcChain, no theme. The same rows give the same bytes.
* Cells: NULL = no cell; bool `t="b"`; integers, floats (shortest round-trip text) and decimals of at most 15
  significant digits as numbers; date / time / timestamp as 1900-system serials (styles `yyyy-mm-dd`, `hh:mm:ss`,
  `yyyy-mm-dd hh:mm:ss`); text and memo as inline strings -- NEVER a formula, whatever the text starts with.
  A value Excel cannot hold exactly is written as the text the CSV module writes for it, with a warning:
  `W_PRECISION_TEXT` (i64 beyond 2^53, longer decimals), `W_DATE_AS_TEXT` (before 1900-01-01 / after 9999-12-31),
  `W_TZ_AS_TEXT` (tstz / timetz). `''` is no cell (`W_EMPTY_STRING`); an all-NULL row is counted into `W_NULL_ROW`
  (the reader ends a table at an empty row). Sheet renames: `W_SHEET_RENAMED`.
* Refused: a bytes / blob column (`E_TYPE_UNSUPPORTED`); more than 16 384 columns, the 1 048 576th data row, more
  than 4 GiB per sheet or package (no Zip64; `E_LIMIT`); NaN / Inf and a text above 32 767 characters (`E_ROW`).
* Sheet names: `[ ] : * ? / \` and control characters -> `_`, a leading / trailing `'` -> `_`, cut to 31, empty ->
  `Sheet<N>`, a repeat (case-insensitive) or `History` -> `~2`, `~3`.
* Tests: DLTester area `v240xlsxw24` (`tests\dltester\areas\v240xlsxw24`): every workbook is read back through the
  reader above and compared, as CSV bytes, with the rows written.