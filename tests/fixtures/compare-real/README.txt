compare-real -- the frozen fixture pair behind DLT.T2c1.CompareReal (was run_compare_real.ps1)
=============================================================================================

Owner ruling 2026-12-23: the compare / Ask-Report agreement is checked on a small frozen pair in
git, not on a clone of a real client index (charts\scratch\db\CLIENT-Micronite2027.sqlite, which
exists in no tree, so the old runner SKIPped every check).

Contents (hand-written, synthetic -- no client code or data; the names only echo the questions the
old runner asked of the real CLIENT clone):
  src\CmpReal.dproj / .dpr       the project the test indexes (--project), BEFORE state
  src\Blueprint4.pas             TfrmBlueprint4.FNoRecursion: read by Refresh (26) and Rebuild (33), written by Guard
  src\Blueprint4.ViewModel.pas   TBlueprint_ViewModel.SendDeltaOperation (crosses-boundary target, no transport)
  src\CausFail.pas / .dfm        grid column colREASON bound to REASON (feeds-from target)
  sql\MS0001_CAUSFAIL.sql        CREATE TABLE CAUSFAIL -- the SQL-script index (MS*.sql: indexed by default)
  after\Blueprint4.pas           AFTER state of Blueprint4.pas: Rebuild no longer reads, the new Toggle does
                                 (one declaration and one header line more, so Refresh moves 26 -> 28)

How the test uses it (no DB is checked in: an index holds absolute paths and mtimes, so a frozen
.sqlite would be stale or point nowhere on another checkout; the sources ARE the frozen pair):
  1. copy this folder to a private work folder;
  2. drag-lint index --project <work>\fx\src\CmpReal.dproj --db <work>\client.sqlite
     drag-lint index <work>\fx\sql --db <work>\sql.sqlite
  3. old sides with charts\src\Ask-Report.ps1 -DbPath <clone> -AllowStale -Plain -Engine <exe>,
     reruns with drag-lint compare --old <file> --command "<question>" --db <clone>;
  4. copy after\Blueprint4.pas over src\Blueprint4.pas: compare refuses (exit 3, stale) until
     reindexed, then reports exit 1 with "= 2 unchanged, - 2 removed, + 2 added".

Changing any file here changes the expected line numbers in DLT.T2c1.CompareReal.pas: keep the two in step.
.pas / .dfm / .dpr / .sql: 7-bit ASCII, CRLF.