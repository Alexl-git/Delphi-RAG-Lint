# query --scm and query --pattern

Search by syntax. A text search finds the word `Free`; this one finds a call of `Free` inside an `except` part. Strings,
comments and declarations never match, and line breaks and the case of names do not matter.

```
drag-lint query --pattern call-inside-except --name Free --db <db>
drag-lint query --scm "((exprCall entity: (identifier) @n) (#match? @n \"(?i)^Move$\"))" --in Unit1.pas
```

## Which files

| flag | files |
|---|---|
| `--in <unit>` | that file; no index is needed |
| `--db <db>` | every `.pas`, `.dpr`, `.dpk` and `.inc` file of the index; repeat it for more than one index |
| `--db <db> --in <name or mask>` | the files of the index with that name (`uMain.pas`, `Forms\uMain.pas`) or mask (`*\Forms\*`) |
| `--project <x.dproj>` | the files of the index of the project, without the library |

The index only gives the list of files. The files are read and parsed as they are now, so a line number is right even when the
index is old; a file that is new since then is missing. Inactive conditional branches are not searched. The defines are those
`lint` uses for the file; `--no-preprocess` searches every branch.

## Ready-made patterns

| `--pattern` | finds |
|---|---|
| `call` | calls |
| `call-inside-except` | calls in the `except` part of a `try`: the plain part, the `on` handlers and their `else` |
| `call-inside-finally` | calls in the `finally` part of a `try` |
| `call-inside-loop` | calls that run on every pass: the body of `for`, `for in`, `while` and `repeat`, and the condition of `while` and `repeat` |
| `call-inside-with` | calls in the body of a `with` |
| `assignment` | assignments, the start of a `for` and `var X := ..` too |

`--name <n>` narrows a pattern to one routine or variable. It is the bare name, `Free` and not `TBox.Free`; the case does not
matter.

* "Inside" means at any depth. An anonymous method that is written in an `except` part counts as inside, although it may run later.
* With `--name`, a qualified name used as a value counts as a call: `X := TBox.Create` has no brackets, and the syntax does
  not tell it from a property. A plain name used as a value (`X := Next`) is not listed. `@Box.Run` is not a call.
* Without `--name`, calls are those with brackets and names that are a whole statement. A cast `TBox(X)` has the form of a call.
* The answer is about syntax: which `Free` is called is a question for `query find-callers`.

## Own queries

`--scm` takes a tree-sitter query. The place that is printed is the capture `@warn` when there is one, else the first capture; a
pattern without a capture is refused. All predicates of the external `.scm` rules work (`#eq?`, `#match?`, `#in?`, `#parent?`,
...; see `rules\README.md`). Predicates that ask for a type see what the file itself declares, not the index.

A value that begins with `@` names a file that holds the query: `--scm @my.scm`. That is easier than quotes inside quotes. A
finished query can become a rule: put the `.scm` file and its `.json` into the rules folder.

`--json` of a ready-made pattern prints its query in `query`, a good start for an own one. To see which code a
kind covers, search `(statement) @x` in a small file. Common kinds:

| kind | fields | code |
|---|---|---|
| `exprCall` | `entity`, `args` | `Foo(1)` |
| `exprDot` | `lhs`, `rhs` | `Box.Run` |
| `exprSubscript` | `entity`, `args` | `Items[1]` |
| `exprBinary`, `exprUnary` | `lhs`, `operator`, `rhs`; `operator`, `operand` | `A + B`, `not A` |
| `assignment` | `lhs`, `operator`, `rhs` | `A := B` |
| `statement` | | an expression that is a statement, `Box.Run;` |
| `if`, `ifElse` | `condition`, `then`, `else` | |
| `while`, `repeat`, `for`, `foreach` | `condition`, `body`; `start`, `end`, `body`; `iterator`, `iterable`, `body` | |
| `try` | `try`, `except`, `finally` | |
| `exceptionHandler` | `variable`, `exception`, `body` | `on E: EAbort do ..` |
| `with` | `entity`, `body` | |
| `raise` | `exception` | |
| `identifier`, `literalString`, `literalNumber`, `comment` | | |

## A wrong query

The message names line and column of the query and marks the place; nothing is searched.

```
drag-lint query --scm "(exprCal) @x" --in Unit1.pas
ERROR: query: line 1, column 2 of the query: unknown node kind "exprCal"
  (exprCal) @x
   ^
```

## Output

One line for each place, `path:line:col  <source line>`, then the totals. The list is not capped; `--limit N` shortens it and
says how many places are not shown. `--json` prints one object: `pattern`, `name`, `query`, `inside`, `files_searched`,
`files_unreadable`, `files_with_parse_errors`, `total`, `omitted`, and `hits[]` with `path`, `line`, `col`, `end_line`,
`end_col` and `text`. Columns count characters from 1.

Files that could not be read, and files that did not parse cleanly, are named on stderr.

Exit codes: 0 = found; 1 = nothing found; 2 = wrong usage, a wrong query, an index that cannot be read, or nothing found while
files could not be read.