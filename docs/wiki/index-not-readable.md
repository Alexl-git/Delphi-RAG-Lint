# What an index run could not read

The last line of an index run counts the files that gave less than you expect:
```
Done. Files: 231, Symbols: 69120, Refs: 391044, 104.32s, parse-errors=4, skipped-non-unit=3, errors-in-library=3, other-platform=1, include-parts=2, no-symbols=1
```
| Field | Meaning |
|---|---|
| `parse-errors` | files with a place that drag-lint could not read |
| `skipped-non-unit` | files that are no source of this build: templates, script samples, include files that are a fragment |
| `errors-in-library` | the part of `parse-errors` that lies in library files, not in your code |
| `other-platform` | files for Delphi for .NET, left out of a folder index |
| `include-parts` | include files with a syntax error when they are read alone; not judged |
| `no-symbols` | units that were found, but nothing could be read from them; they are named below the line |

The first two fields are always there. The others are new in 2.14 and stand there only when they are not 0. A line of `index --all` has the same fields, without commas.

## A parse error does not mean that your code is wrong
Your compiler decides what is right. A parse error says that drag-lint did not understand a place in the file. The `DIAG:` line names the first one. The reasons are, most often first:
* The file is not compiled with the symbols that the index run had, so a text stands there that no compiler ever sees. See [Conditional symbols of a library index](index-defines).
* It is a file for another compiler.
* It is a form of the language that drag-lint does not know yet. The rest of the file is in the index: before and behind that place, declarations, calls and forms are found as usual. Only what stands in the place itself is missing.
* It is really a mistake, for example in a unit that no project compiles any more.

An error in a library file is seldom yours to repair, and it changes nothing for your own units. That is why it is counted apart.

## Include files
An include file is read where a unit includes it, with the text around it. Read alone, a piece of a routine or of a list is no complete source. Since 2.14 it is not counted in `parse-errors`. The log says `INCLUDE: part of 3 unit(s)` or `INCLUDE: not used by any unit`, with the place that could not be read. Whether that place is right inside the unit is not known: the index reads the unit without the text of the include file, so a unit without errors proves nothing about it. `lint` and `lint-all` report the place (rule `parser-error`), so look there when you want to know. It stays an error of the index run when every unit that includes the file has an error too, because then the mistake can be in the include file.

## Files for Delphi for .NET
Libraries that once supported .NET still have those files. They are left out when at least two different signs are in the text that this build reads: a unit or namespace that only .NET has (`System.Drawing`, `System.Runtime.InteropServices`, `Borland.Vcl` ...) or an attribute such as `[assembly: AssemblyTitle(...)]`. The log line is `OTHER PLATFORM: written for Delphi for .NET, no symbols stored`. One sign alone is not enough, and names under `{$IFDEF CLR}` do not count. To read them, name the symbol: `--define CLR`. A unit that a project lists is always read.

## Stop texts in a unit
```delphi
unit Reports;
{$IFNDEF USE_X}
  !!! define USE_X in your project !!!
{$ENDIF}
interface
```
The compiler is meant to stop at that text. Up to 2.14 drag-lint stopped there too, and the unit was missing without a word. Now the text is ignored and the unit is read. This is done only for text under a condition, before `interface` or before the first declaration behind it, and in a program or library behind its name.

## "Not found" and "found, but not readable"
A listed unit that has no file is reported as `file not found`. When the library has the file and could read nothing from it, the message is `found in the library, but nothing could be read from it` with the path. `query --name <Unit> --exact` says the same instead of only `0 match(es)`.