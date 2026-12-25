# drag-lint

**Code intelligence for Delphi: explains, checks, documents and refactors your projects.**

drag-lint parses your source with tree-sitter, stores symbols, references and
call edges in SQLite, and answers questions about them: *where is this declared*,
*who calls it*, *what breaks if I change it*, *what is undocumented*, *what is
wrong with it*. It ships as a command-line tool, a RAD Studio IDE plugin, and a
language server.

## What it does

- **Explains:** [ask](ask), [charts](Diagrams-and-Charts), [impact](Impact-Blast-Radius-symbol), [project overview](Overview-first-turn).
- **Checks:** lint rules, [data flow](taint-analysis), [SQL](sql-text-rules) and [form](form-unit-consistency-rules) checks, [fixes](Fix-all-in-project).
- **Documents:** [doc comments](document), [doc checks](doc-drift), [static site](site).
- **Refactors:** [rename](Rename-Symbol), [extract](extract-method), uses clean-up, [component conversion](Convert-Components).
- **Field repository (2-way):** drag-lint is also a 2-way field repository on top of these groups. Field properties and event code go between the database, forms and data modules; DDL and Delphi units are generated from it. See [field-repository](field-repository).

## The one-paragraph model

Everything drag-lint knows lives in a **SQLite index**. One index per project,
stored beside the project file at `<project folder>\_D-RAG\<projectname>.sqlite`,
plus one **per-platform library index** covering the RTL, VCL and third-party
units. A **manifest** (`drag-lint.json`, beside the exe) lists the sections and
lets every command find the right database without being told. If an answer looks
wrong, the first question is almost always *is the index fresh?* -- see
[Maintenance](Maintenance).

## Two commands that answer most questions

```
drag-lint query --name TMyClass --db <index>
drag-lint query find-callers --name DoStuff --db <index>
```

and one that finds problems:

```
drag-lint lint-all --db <index>
```

## A trap worth knowing on day one

On Windows, if `NoDefaultCurrentDirectoryInExePath` is set (it is, in many
corporate images), then

```
cd C:\tools\drag-lint
drag-lint lint-all --db ...        <-- may run a DIFFERENT drag-lint.exe from PATH
```

does **not** run the exe in that folder. Always use `.\drag-lint.exe` or a full
path. This is not hypothetical: it once produced 33,626 findings against the real
14,764, silently, because an old binary answered.
