# import-coverage

Reads a Delphi code-coverage report and keeps, per routine, how many lines ran. `ask risk`
([ask-risk](ask-risk)) uses it to rank complex, untested routines.

```
drag-lint import-coverage --in <report.xml> [--in <report2.xml> ...] --db <file.sqlite> [--json]
```

## Making the report with DelphiCodeCoverage

These steps were run with DelphiCodeCoverage 1.0.15 and Delphi 13 on console programs. `MyUnit.Core` stands for the unit
to measure, `MyTests` for the test program.

1. Build the test program without optimisation, with debug information and a detailed map file.

   32-bit:

   ```
   dcc32 -B -GD -V -$O- -$D+ -$L+ MyTests.dpr
   ```

   64-bit needs a low, fixed load address as well:

   ```
   dcc64 -B -GD -V -$O- -$D+ -$L+ -K400000 --dynamic-base:off --high-entropy-va:off MyTests.dpr
   ```

   Without the last three switches version 1.0.15 still ends with exit code 0, but its report says 0% for everything.

2. Run the program under the tool. Use the `Win32` tool for a 32-bit program and the `Win64` tool for a 64-bit one; the
   output folder must exist.

   ```
   CodeCoverage.exe -e MyTests.exe -m MyTests.map -ife -u MyUnit.Core -sd <source folder> -od <output folder> -xml
   ```

   `-ife` must come before `-u`. After `-u` it has no effect: the tool takes `.Core` for a file extension, looks for a
   unit `MyUnit`, and leaves your unit out of the report without an error.

3. Import the report. The file is always called `CodeCoverage_Summary.xml`.

   ```
   drag-lint import-coverage --in <output folder>\CodeCoverage_Summary.xml --db <file.sqlite>
   ```

## Formats

Both are text XML.

* DelphiCodeCoverage, the report of the `-xml` switch: `srcfile` / `class` / `method` with a `coverage type="line, %" value="75% (3/4)"`
  child. The `(covered/total)` part is the data; a line figure wins over block, which wins over method.
  The binary files that the tool's other report switches write cannot be read: they are refused with one sentence that names `-xml -xmllines`.
* Cobertura: `class filename=".."` / `method` with `line number=".." hits=".."` children.

## Line hits (sidecar schema 2)

With `-xmllines` the report ends with a `linehits` block, one entry per source file: `12=1;13=0;...`, line number = hit count.
A Cobertura report gives the same through its `line number=".." hits=".."` rows. Both are stored per file, sorted, with the
lines folded into ranges `[first, last, covered]`. Only lines the report counts are stored; a line it does not name (a
comment, a declaration) ends a range, so a gap is never counted as run or not run.

* A file that the report lists twice, or that two `--in` reports list: a line is covered when any copy covers it.
* A report without line rows (no `-xmllines`) is imported as before, and the summary says `no line data` (`line_data`
  false and `line_note` with `--json`). A sidecar written by an earlier version (schema 1) reads the same way.
* The summary gives `lines_counted`, `lines_covered`, and `line_files_not_in_index`: files with line data that the
  index does not have (their lines are still stored).
* The report's write time and the index's write time are stored (`report_time`, `index_time`). A source that was written
  after the report is listed as `coverage older than the source` (`stale_files`); the lines are never shifted to follow it.

## More than one report

`--in` can be given more than once: a 32-bit and a 64-bit run, or two test programs, make one picture. Routine records are
kept (a routine reported twice keeps its better figure); line data is joined as above; the report time is the oldest one.
A missing or unreadable report refuses the whole import and writes nothing.

## Reading the stored coverage

[coverage](coverage) answers from this sidecar: lines that ran per unit, only the lines changed since a revision (--changed-since),
and a gate that exits 1 under a limit (--fail-under).

## How this was tested

DelphiCodeCoverage is not installed on the build machine. The tests for gaps, a file listed twice and a file outside the index
use reports written by hand in the shape the tool's source writes with `-xml -xmllines`; the stale and schema 1 tests use the
real reports of the earlier runs (`tests\fixtures\v210importcov`, which carry real `linehits`). A run of the tool with
`-xml -xmllines` on a real test program is still to be checked.
## Where it is stored

In a sidecar file `<db>.coverage.json` (schema `coverage/2`) beside the index, not in the index. Every table of the index belongs to the
schema and a new one would be a SCHEMA_VERSION bump that re-opens every library index; `metrics --save` already keeps
its history the same way (`<db>.metrics.jsonl`). The index is opened read-only. A re-import replaces the file.

## Matching, and what is not dropped

A record is matched only when exactly one indexed routine of that file can be meant. The summary gives three counts that
add up to the records read, and lists the last two:

* **matched**: the record belongs to one routine.
* **did not match**: the index has no such routine. The source changed after the test run, or the file is not indexed.
* **unknown**: the code is there, but the report does not say for certain which routine it is. The reason is printed.

| The report writes | It is |
|---|---|
| `TFoo.Bar` | the method `Bar` of `TFoo` |
| `Foo.Foo` | the plain routine `Foo`, or a nested routine `Foo`, or a method `Foo` of a class `Foo` |
| `{MyUnit}TBox<System.Integer>.Get` | one instance of the generic method `TBox.Get`. All instances go to the one routine, which keeps the best figure |
| `TFoo.Create@`, `TFoo.Destroy@` | the class constructor, the class destructor |
| two routines of one name: overloads, nested routines, `TBox<T>` beside `TBox<T, U>` | unknown: the report adds overloads together, and the index does not keep the number of type parameters |
| `TFoo.Bar$ActRec.` | unknown: the anonymous methods inside `TFoo.Bar`, added together |
| `TFoo.&op_Addition` | unknown: an operator under the compiler's name |
| `MyUnit.Initialization`, `MyUnit.Finalization` | unknown: start or finish code, or the main block of a program |

The summary also counts the indexed routines that have no record. Among them are inline routines, and routines that the
linker left out because nothing calls them. They score as 0% covered in `ask risk`, and so do the unknown ones.

## Example: one unit, end to end

A real run, the files are in `tests\fixtures\v210n48`. The unit is `DLT.Json` (248 lines, 12 routines); the program is a
32-bit console program that calls its parsers once:

```
dcc32 -B -GD -V -$O- -$D+ -$L+ DLTJsonCov.dpr
CodeCoverage.exe -e DLTJsonCov.exe -m DLTJsonCov.map -ife -u DLT.Json -sd <source folder> -od out -xml -xmllines
drag-lint index <source folder> --db json.sqlite
drag-lint import-coverage --in out\CodeCoverage_Summary.xml --db json.sqlite
```

```
import-coverage: 12 routine record(s) read (delphicodecoverage) -> json.sqlite.coverage.json
matched: 12 of 12 record(s), to 12 routine(s); did not match: 0; unknown: 0
indexed routines without a record: 0 of 12
line data: 76 of 93 line(s) ran, in 1 file(s)
```

The tool itself says 82% (76/93) lines; the two figures are the same data. The tool needs no installer: unpack
`DelphiCodeCoverage_1_0_15.zip` from the project's GitHub releases and run `Win32\CodeCoverage.exe`.

## When nothing ran

A report in which every figure is 0% is imported, with a warning (on stderr, or as `warning` with `--json`). If the tests
did run, the usual cause is a 64-bit program with the default load address; see step 1 above.

A report that lists no unit at all is refused. The usual cause is `-ife` after `-u`; see step 2 above.
Exit 0 = imported; 1 = sidecar not writable; 2 = missing `--in` / `--db`, file or index missing, a binary report, no routine record
in the report; 3 = unknown flag.
