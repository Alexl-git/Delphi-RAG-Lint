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
| Generated Save of every DATE and TIME column fails with FireDAC -338 (param type changed to ftDateTime); also in 2.4.0. | DESIGN | ORMDEFTS25 finding; see its ledger line. |
| LspClient.pas is at the unit-too-large limit (2000 lines). | DESIGN | Split in 2.6. |
| The re-index hint after an ambiguity fix (AMBIGHINT25) has no registry entry and no --help line. | DESIGN | ENGINE, 2.6. |
