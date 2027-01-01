# Exit codes of the query verbs

The codes follow grep: `1` is an answer (nothing found), not an error. An unknown flag is `3` for every verb below except
`ask`, which reads its own command line and answers `2`. The area `v280ask28` of the test battery runs every row and
compares it with this table.

A word without a flag before it that the command does not read is `3` too (2.16). `drag-lint lint-all C:\Src` used to ignore the folder
and check the whole index.

An empty value (`--members ""`) is `3` as well, for the `repo` commands `1` (2.17): `error[unknown-flag]: option --members of extract-superclass
needs a value: the one given is empty`. Nothing is done. Before, Delphi left the empty value out and the option behind it became the value, so a
script with an empty variable could run another command than the one it meant. `--enable ""` and `--disable ""` still mean "no rule".

Commands that write: a change that is refused never ends with `0`.

| code | command with `--apply` |
|---|---|
| `0` | every change was written, or there was nothing to change |
| `1` | a build refused the change; `lint --fix` and `lint-all --fix` also when a rename was refused or a change was left out, `document` and `document-all` when a comment was refused; the other changes are written (2.16, before that `0`) |
| `2` | refused before anything was written, also `error[write-protected]`: a file to change is read-only. `error[write-failed]`: a write failed, for example on a full disk, and every file has its old text again |
| `3` | `error[write-failed]`: a write failed and a file could not be put back; the message names it |

The message names the option and the verb, and lists what the verb takes (2.11):

```text
error[unknown-flag]: unknown option --db for font-report
options of font-report: --project, --root, --places, --json, --html, --output
```

`10` can come from every command but `--version` and `--help` (2.12): a DLL of the program itself (`tree-sitter.dll`,
`tree-sitter-delphi13.dll`, `tree-sitter-dfm.dll`, `sqlite3.dll`) is missing, damaged, from another version or for the
other bitness. The message is on stderr and names the file, stdout is empty, and Windows shows no box:

```
ERROR: drag-lint cannot work: tree-sitter-delphi13.dll is damaged: it is no working DLL.
  File: C:\drag-lint\tree-sitter-delphi13.dll
  The program and its DLLs belong together: install or unpack drag-lint again.
```

`lsp` and `serve` end in the same way; the RAD Studio plugin shows the message in its status bar.

Every command but `lsp` and `serve` ends with `3` when it ran out of memory (2.16), also when it could go on without the
file or the row that did not fit. What it wrote to stdout is then not the whole answer. The 32-bit engine says:

```text
FATAL: out of memory -- the answer of this command is not complete. This is the 32-bit engine, a process of it has 4 GB of addresses at most. Use the 64-bit engine: drag-lint.exe of the win64 package.
```

In `lint` and `lint-all` a rule that runs out of memory costs only its own findings (2.20): the report holds those of the other
rules and a `rule-skipped-error` row that names the rule and the file, and the exit code is `3`.

| verb | found | nothing found | `--db` not there | no `--db`, none resolves | wrong usage |
|---|---|---|---|---|---|
| `query --name` | 0 | 1 | 2 | 2 | 2 |
| `query --qname` | 0 | 1 | 2 | 2 | 2 |
| `query --text` | 0 | 1 | 2 | 2 | 2 |
| `query --pattern` | 0 | 1 | 2 | 2 | 2 |
| `query --scm` | 0 | 1 | 2 | 2 | 2 |
| `query --name-like` | 0 | 0 | 2 | 2 | 2 |
| `query --concept` | 0 | 1 | 2 | 2 | 2 |
| `query find-callers` | 0 | 1 | 2 | 2 | 2 |
| `query ancestors` | 0 | 1 | 2 | 2 | 2 |
| `query descendants` | 0 | 1 | 2 | 2 | 2 |
| `query unit-usage` | 0 | 2 | 2 | 2 | 2 |
| `implementors` | 0 | 1 | 2 | 2 | 2 |
| `query implementors` | 0 | 1 | 2 | 2 | 2 |
| `usages` | 0 | 0 | 2 | 2 | 2 |
| `outline` | 0 | 2 | 2 | 2 | 2 |
| `find-unit` | 0 | 1 | 2 | 2 | 2 |
| `find-callees` | 0 | 1 | 2 | 2 | 2 |
| `call-path` | 0 | 1 | 2 | 2 | 2 |
| `callgraph` | 0 | 1 | 2 | 2 | 2 |
| `reverse-calltree` | 0 | 1 | 2 | 2 | 2 |
| `butterfly` | 0 | 1 | 2 | 2 | 2 |
| `context` | 0 | 1 | 2 | 2 | 2 |
| `slice` | 0 | 1 | 2 | 2 | 2 |
| `surface` | 0 | 1 | 2 | 2 | 2 |
| `hover` | 0 | 1 | 2 | 1 | 2 |
| `impact` | 0 | 1 | 2 | 2 | 2 |
| `helpers-of` | 0 | 0 | 2 | 2 | 2 |
| `wiring` | 0 | 0 | 2 | 2 | 2 |
| `find-deadcode` | 0 | 1 | 2 | 2 | 1 |
| `ambiguous-calls` | 0 | - | 2 | 2 | - |
| `sql` | 0 | 0 | 2 | 2 | 2 |
| `ask` | 0 | 1 | 2 | 2 | 2 |

`-` = the verb has no such case (no required argument).

Where a verb differs from the others, this is its behaviour today:

- `query --name-like`, `usages`, `helpers-of`, `wiring`, `sql`: an empty answer is `0`.
- `query unit-usage` and `outline`: a unit the index does not hold is `2` (the index does not cover it), not `1`.
- `implementors` (and `query implementors`) has the codes of the other query verbs. Two cases are its own: an interface
  with zero implementors is an answer (`0`), and an ambiguous name is `2`.
- `hover` with no `--db` where none resolves: `1`.
- `repo field-usage`: an index that is not there, is not given or cannot be opened is `2`, stdout empty.
- `find-deadcode --kind <unknown>`: `1`, an empty list.
- `ask`: `3` also means a stale index.
