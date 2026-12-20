# import-coverage

Reads a Delphi code-coverage report and keeps, per routine, how many lines ran. `ask risk`
([ask-risk](ask-risk)) uses it to rank complex, untested routines.

```
drag-lint import-coverage --in <report.xml> --db <file.sqlite> [--json]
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
  The binary files that the tool's other report switches write cannot be read.
* Cobertura: `class filename=".."` / `method` with `line number=".." hits=".."` children.
## Where it is stored

In a sidecar file `<db>.coverage.json` beside the index, not in the index. Every table of the index belongs to the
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

## When nothing ran

A report in which every figure is 0% is imported, with a warning (on stderr, or as `warning` with `--json`). If the tests
did run, the usual cause is a 64-bit program with the default load address; see step 1 above.

A report that lists no unit at all is refused. The usual cause is `-ife` after `-u`; see step 2 above.
Exit 0 = imported; 1 = sidecar not writable; 2 = missing `--in` / `--db`, file or index missing, no routine record
in the report; 3 = unknown flag.
