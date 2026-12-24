# DLTester known issues at the 2.5 freeze (INT25)

DRAFT: the battery counts and the "Still red" table are filled in after the 2.5 freeze battery. Not yet a freeze statement.

Classes as in KNOWN-ISSUES-2.4: ENV, LOAD, XTEAM, PIN, DESIGN, BYDESIGN, OWNER.

## Fixed at the 2.5 union

| Area | Was | Fix |
|---|---|---|
| t3s8 LintSchemaRules + MarkerSharedUnion (84) | The FATALGUARD25 crash guard judged the empty stdout of `--json --output FILE` runs, and exempted a usage-error text the engine never prints. | The guard judges the FILE (missing, empty or non-JSON is still a crash) and matches `FATAL: <class>: Unknown argument`; selftest pins both. |
| t3s8 T2 scoped == whole | Intermittent since 2.1: files.size carries a clock-dependent sign (racy stamp). | The dump compares the size without the sign; SizeSignIgnoredRealSizeReported keeps a real size difference red. |
| t4e6 ConfigBuild / ConfigSaveGuard (22), t4e3 V156Gcpp (10) | Themed units (src\common, ThemeHook) missing from the scratch copy / the test program. | Both lists completed. |
| t2e2 NoFormatSpecifierDigits | Could match a piece of the random scratch folder name. | The scratch folder is removed before the match. |
| v250fpfix254 movable attribute | ATTRALIAS25 binds an attribute through a type alias, so the unit with the alias lost its credit. | uses-audit credits Name + 'Attribute' for bound refs too. |

## Known limits of the 2.5 facts

| What | Class | Next step |
|---|---|---|
| A routine whose only file work is ForceDirectories / CreateDir / DeleteFile / RenameFile next to a TPath path-text call lost its `touches file system` fact and the `g` flag (FPFIX25-6). It is NOT stored effect-free: 7 probe routines keep `?`, with and without the library. A rule that needs a proven write is silent there. | DESIGN | 2.6: add the bare SysUtils / Windows file writers to the touch list (extraction change). |
| A routine that lazily creates a unit-level object and then adds to it (RegisterChartQuestion) lost its `g` witness (PURITYMEMO25). Never stored effect-free: the write or call through the global receiver keeps `?`, also when every callee is proven. | DESIGN | 2.6: do not treat the creation as a memo when the same routine writes through the object. |
| The 8004 routines that lost `g` in library mode were sampled by class, not read one by one. | DESIGN | FPREMEAS25 output, INTFP26. |
| Object repository: PDF_SCAN-like BLOB columns typed TPicture while the units use TBytes: update-orm without --overwrite-edited refuses the hand regions and writes the others, so the unit is left half changed. | DESIGN | Set the column type first; 2.6: refuse the whole unit when a refused region belongs to a changed column. |
| Generated Save of a DATE or TIME column failed with FireDAC -338 (also in 2.4.0). FIXED in 2.5: the value is bound as text-free `.Value`. A column with a server default (`DEFAULT 'NOW'`) that the program never sets still sends the empty timestamp and is refused by Firebird, unless the unit is generated with `--timestamp-bind <Unit>.<Routine>`. | DESIGN | Use the switch; `--save` stores it in the repository. |
| `update-orm` on a hand-edited region 9 that binds timestamps through a routine refuses the region and leaves the unit unchanged. | BYDESIGN | The message names the switch to use. |
| `parse-errors=` on the index summary line can say 0 although the file has a syntax error nested deeper than 30 tree nodes (CollectParseErrors stops there). | DESIGN | 2.6: walk the whole tree. |
| `@G := @X` on a unit-level variable or a field is recorded as a read, so a routine that only does this is stored as free of side effects. 2.4.0 does the same (checked with one probe unit on both engines; the plain write `GX := 1` beside it is right in both). | DESIGN | 2.6: record the address assignment as a write. |
| Generated Save (both save forms) of a NUMERIC / DECIMAL column of precision up to 9 fails with FireDAC -338: `.AsFMTBCD` on an ftCurrency parameter. NUMERIC(18,x), NUMERIC(38,x) and DECFLOAT work. | DESIGN | 2.6 ORMRESID26 / INTORM26: `.Value`; one test over all 31 column types. |
| Generated Save (both save forms) of a TIMESTAMP WITH TIME ZONE column and Load by such a key fail (-338, ftTimeStampOffset to ftTimeStamp). | DESIGN | Same 2.6 item. |
| Generated Save of a CHAR / VARCHAR CHARACTER SET OCTETS column fails in the legacy form, and Load by such a key in both forms (-338, `.AsString`); in the `current` form it saves without an error but the text read back is wrong. | DESIGN | Same 2.6 item. |
| Generated Save (both save forms) of a VARBINARY(n) column fails (-338, ftVarBytes to ftBytes in SetBytes). BINARY(n) works. | DESIGN | Same 2.6 item; SetBytes is the project's own routine. |
| A server unit whose KEY is NUMERIC, DECIMAL, DECFLOAT, INT128 (`.AsBCD`) or BINARY(n > 1) / VARBINARY (`.AsByte`) does not compile; Load by a BINARY(1) key typed Byte fails (-338, `.AsByte`). | DESIGN | Same 2.6 item. |
| `index --all` with two manifest sections that share one database is not reliable: with --rebuild the second section clears the rows of the first (--jobs 1), or is refused by the index lock (parallel, exit 1); with `dedupAgainst` inside the same database, files are evicted without a message. | DESIGN | Use one database per section, or index the sections one by one without --rebuild. Fixed in 2.6. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split in 2.6. |
| The re-index hint after an ambiguity fix (AMBIGHINT25) has no registry entry and no --help line. | DESIGN | ENGINE, 2.6. |
