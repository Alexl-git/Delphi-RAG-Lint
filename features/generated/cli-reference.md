# CLI reference

Every drag-lint command, with its usage and the features that describe it.

## Commands

### ai-credential

An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint.

```text
drag-lint ai-credential      set|clear|status --integration describe [--endpoint <url>]   the shared AI credential in Windows Credential Manager (target drag-lint/ai/<integration>/<host>); set reads the key from a prompt or stdin, never from argv; DRAGLINT_AI_KEY is only the headless fallback. Exit 0 done, 1 status finds none, 2 usage.
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--integration` | `describe` | the AI integration the credential belongs to (describe). |  |
| `--endpoint` | `url` | the OpenAI-compatible endpoint URL the credential is stored for. |  |

Described in [AI chart description](../../docs/wiki/ai-chart-description.md).

### allow

Records a dl:ok review of one finding, so it stops being reported without being fixed.

```text
drag-lint allow <file> --fix-line <L> --fix-rule <id> [--apply] [--reason "<text>"] [--rules-dir <dir>] [--config <file>] [--profile <name>] [--enable id,...] [--disable id,...] [--stand-in-for <realpath>] (record a dl:ok review of ONE finding; dry-run without --apply; --reason is ONE argument and is never split at a comma: quote the whole text (an unquoted a, b or a PowerShell array reaches the program as several arguments and only the first becomes the reason); it replaces the marker's reason, e.g. "REVIEWED <yyyy-mm-dd> <why>" -- without it a re-hash of a stale marker drops its REVIEWED stamp; the lint options decide which findings the line has; exit 1 and nothing written when lint reports no such finding on the line)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--fix-line` | `<L>` |  |  |
| `--fix-rule` | `<id>` |  |  |
| `--apply` |  |  |  |
| `--reason` | `<text>` | why: free text recorded with the entry; give the whole text as ONE quoted argument. |  |
| `--rules-dir` | `<dir>` |  |  |
| `--config` | `<file>` |  |  |
| `--profile` | `<name>` |  |  |
| `--enable` |  |  |  |
| `--disable` |  |  |  |
| `--stand-in-for` | `<realpath>` |  |  |

Described in:

* [allow](../../docs/wiki/allow.md)
* [Allow this message](../../docs/wiki/Allow-this-message.md)

### ambiguous-calls

Resolver-coverage diagnostic that reports call sites the engine could not pin to exactly one target -- unresolved or ambiguous calls.

```text
drag-lint ambiguous-calls [--qname <Foo.Bar>|--in <file>] --db PATH [--json] (resolver-coverage diagnostic: unresolved/ambiguous call sites)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.Bar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--in` | `<file>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [ambiguous-calls](../../docs/wiki/ambiguous-calls.md).

### arch-diagram

Draws one self-contained HTML layer diagram of a project's units by folder, with the layers measured from the uses clauses.

```text
drag-lint arch-diagram --db <db> [--output <file.html>] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--output` | `<file.html>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [arch-diagram](../../docs/wiki/arch-diagram.md).

### ask

Ask one report question and print the answer as text.

```text
drag-lint ask <question> --target <T> [--project <P.dproj> | --in <U.pas> | --db <idx>] [--to <B>] [--server-db <idx>] [--sql-db <idx>] [--counterpart-db <idx>] [--depth N] [--cap N] [--surface-cap N] [--control <C>] [--mode write|read|both|density|severity|full|data-flow] [--max-rows N] [--since <rev|YYYY-MM-DD>] [--min-support N] [--if-leaves <person>] [--no-names] [--html] [--coverage-db <idx>] [--out-root <dir>] [--pairs-file <f.json>] [--allow-stale] [--plain] [--open] [--resolve-only] [--describe] [--describe-dry-run] [--json] [--dl-only]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--dl-only` |  |  |  |
| `--question` | `<id>` |  |  |
| `--target` | `<T>` | the symbol, type or unit the command asks about. |  |
| `--project` | `<P.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--in` | `<U.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--db` | `<idx>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--to` | `<B>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--server-db` | `<idx>` | the index of the server project the question is asked against. |  |
| `--sql-db` | `<idx>` |  |  |
| `--counterpart-db` | `<idx>` |  |  |
| `--depth` | `N` |  |  |
| `--cap` | `N` |  |  |
| `--surface-cap` | `N` |  |  |
| `--control` | `<C>` |  |  |
| `--mode` | `write\|read\|both\|density\|severity\|full\|data-flow` |  |  |
| `--max-rows` | `N` |  |  |
| `--since` | `<rev\|YYYY-MM-DD>` |  |  |
| `--min-support` | `N` |  |  |
| `--if-leaves` | `<person>` | knowledge-map: also list the units that nobody but this person has changed. |  |
| `--no-names` |  | knowledge-map: letters (A1, A2, ...) instead of the names of people, and no full path. |  |
| `--html` |  | knowledge-map: print the map as one page that can be passed on. |  |
| `--coverage-db` | `<idx>` |  |  |
| `--out-root` | `<dir>` |  |  |
| `--pairs-file` | `<f.json>` |  |  |
| `--allow-stale` |  |  |  |
| `--plain` |  |  |  |
| `--open` |  |  |  |
| `--resolve-only` |  |  |  |
| `--describe` |  |  |  |
| `--describe-dry-run` |  |  |  |
| `--json` |  |  |  |

Described in:

* [ask](../../docs/wiki/ask.md)
* [Chart questions](../../docs/wiki/Diagrams-and-Charts.md)
* [datamodule report](../../docs/wiki/datamodule-report.md)
* [Round-trip data-flow diagram](../../docs/wiki/round-trip-data-flow.md)

### bench-context

Benchmarks the context command by building context bundles for a sample of symbols against a database.

```text
drag-lint bench-context [--db <file.sqlite>] [--n N]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--n` | `N` | number of repetitions. |  |

Described in [bench-context](../../docs/wiki/bench-context.md).

### bookmarks

Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request.

```text
drag-lint bookmarks --in <file.pas|dir> [--name <code>] [--format text|json] [--json] (list / find the // dl:bk<N> and // dl:bk:<CODE> comment anchors; read-only; exit 3 = none)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<file.pas\|dir>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--name` | `<code>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `text\|json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [bookmarks](../../docs/wiki/bookmarks.md).

### bookmarks-restore

Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request.

```text
drag-lint bookmarks-restore --from <sidecar.json> [--apply] [--json|--format json] (puts the anchors a bookmarks-strip removed back, byte-identical when the file is unchanged; a file with an anchor it cannot place is left untouched; dry run without --apply; exit 4 = some unplaced)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--from` | `<sidecar.json>` | the start of the operation: the old name, the source symbol or the start point of a path, as the verb states. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [bookmarks](../../docs/wiki/bookmarks.md).

### bookmarks-strip

Lists or finds the dl:bk comment-anchor bookmarks in a unit or a folder, and strips / restores them on request.

```text
drag-lint bookmarks-strip --in <file.pas|dir> --output <sidecar.json> [--name <code>] [--apply] [--json|--format json] (removes the dl:bk comment anchors and records them in a sidecar for bookmarks-restore; dry run without --apply; never overwrites a sidecar; exit 3 = none)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<file.pas\|dir>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--output` | `<sidecar.json>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--name` | `<code>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [bookmarks](../../docs/wiki/bookmarks.md).

### butterfly

Composes a symbol's callers (upward wing) and callees (downward wing) into one combined chart in a single command.

```text
drag-lint butterfly --qname <X> [--depth N] [--calls-only] [--format dot|mermaid|text|json] [--json] [--output F] [--render <folder>] --db PATH [--db ...] (composes callers (upward wing) + callees (downward wing) of X into one chart; default format dot; DOT of butterfly, reverse-calltree, implementors, graph and cycles: parallel call sites merged into one edge xN, nodes Class.Method + unit, coloured by unit with a legend, root highlighted; a call that runs only under a condition is marked with it, in every format (2.11); --render <folder> = Graphviz lays it out into a chart bundle: index.html, graph.svg, graph.png, prints BUNDLE <folder>, exit 3 + DOT <file> without Graphviz)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<X>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `F` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--calls-only` |  | follow call edges only; ignore the type and uses edges. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--render` | `<folder>` | Graphviz lays the chart out into a bundle in this folder: index.html, graph.svg, graph.png; exit 3 and a DOT file without Graphviz. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in:

* [butterfly](../../docs/wiki/butterfly.md)
* [Show as Graph](../../docs/wiki/Show-as-Graph.md)

### call-path

Finds the shortest resolved call path from one symbol to another.

```text
drag-lint call-path --from <A> --to <B> [--max-depth N] [--calls-only] [--run-time] [--uses] --db PATH [--json] (shortest resolved call path A -> ... -> B; exit 1 = no path; --uses = the shortest unit-level uses chain between two units)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--from` | `<A>` | the start of the operation: the old name, the source symbol or the start point of a path, as the verb states. |  |
| `--to` | `<B>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--max-depth` | `N` | deepest level followed. |  |
| `--calls-only` |  | follow call edges only; ignore the type and uses edges. |  |
| `--run-time` |  | count run-time links as steps too: messages, timers, events, forms, threads, datasets (see flow). Not with --calls-only. |  |
| `--uses` |  | follow uses-clause edges as well. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [call-path](../../docs/wiki/call-path.md).

### callgraph

Prints an N-deep resolved call tree for a symbol, in either direction.

```text
drag-lint callgraph --qname <X> [--direction callers|callees] [--depth N] [--calls-only] --db PATH [--json|--format text|json] (N-deep resolved call tree; cycle-guarded; a call that runs only under a condition is marked CONDITIONAL only when .., JSON only_when (2.11))
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<X>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--direction` |  | which way to follow the call graph: callers (who calls it) or callees (what it calls). |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--calls-only` |  | follow call edges only; ignore the type and uses edges. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [callgraph](../../docs/wiki/callgraph.md).

### change-signature

Adds, removes or reorders one parameter of a routine at its declaration, implementation and every certain call site.

```text
drag-lint change-signature --name <QName[/N]> [--line <L>] (--add "<decl>=<default>" [--position <N>] [--keep-default] | --remove <param> | --order a,b,c) --db <db> [--plan | --apply | --preview-json] [--json|--format text|json] [--no-backup] [--no-compile-gate] [--library-db <db>|none] [--project <X.dproj> [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project]] - add, remove or reorder one parameter at the declaration, the implementation and every certain call site
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<QName[/N]>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--line` | `<L>` | a line of the routine: its heading or any line of its body; picks one of several overloads. |  |
| `--add` | `"<decl>=<default>"` | new parameter, written as declaration=default. |  |
| `--position` | `<N>` | new 0-based position of the parameter. |  |
| `--keep-default` |  | keep the old signature as a forwarding overload. |  |
| `--remove` | `<param>` | remove the entry instead of adding it. |  |
| `--order` | `a,b,c` | new order of the parameters or columns, comma separated. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--format` | `text\|json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--library-db` | `<db>\|none` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |

Described in [change-signature](../../docs/wiki/change-signature.md).

### check-ast

Runs drag-lint's AST-level checks against a file.

```text
drag-lint check-ast <file> [--profile <name>] [--db PATH] [--library-db <lib.sqlite>|none] [--rule <id>] [--format text|json] [--json] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--apply` |  | write the change (with --fix); without it the command prints what it would do and touches nothing. |  |
| `--baseline` | `<file.json>` | leave out the findings this file holds; only new ones are reported. |  |
| `--compile-gate` |  | with --fix: compile the project after the edit and take the edit back when it breaks the build. |  |
| `--counterpart-db` | `<db>` | the index of the other side (client or server, tests or main code), asked whether a symbol is used there. |  |
| `--diff` |  | with --fix: print the edits as a unified diff; nothing is written. |  |
| `--disable` | `<id,id>` | comma list of rule ids switched off for this run. |  |
| `--fail-on` | `<level>` | exit nonzero only for a finding of at least error, warning, info or hint; none: always 0. |  |
| `--fix` |  | apply the fixes a rule can compute itself; with --apply they are written. |  |
| `--fix-line` | `<L>` | line number of the finding to fix (with --fix-rule). |  |
| `--fix-naming` |  | accepted and ignored since 1.37.0: --fix does the renames. |  |
| `--fix-rule` | `<id>` | the id of the rule whose finding is fixed (with --fix-line). |  |
| `--labels` |  | print the label of the rule (the short text) in front of each message. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | with --fix: skip that compile check; the result is then unverified. |  |
| `--no-seealso` |  | managed doc comments without the seealso lines. |  |
| `--notices-file` | `<path>` | write the run notices as a JSON array of rows with kind notice, even when empty. |  |
| `--notices-in-findings` |  | put the notice rows back into the --json findings array, as 2.3 did. |  |
| `--seealso` |  | accepted and does nothing: seealso lines are the default. |  |
| `--stand-in-for` | `<realpath>` | the real path of the file when the text being linted is a temporary copy. |  |
| `--taint-profile` | `strict\|desktop` | the taint source profile; desktop trusts the command line, environment, own registry / INI and dialog file names. |  |
| `--write-baseline` | `<file.json>` | record the findings of this run as the baseline and exit 0. |  |
| `--quiet` |  | no progress lines on stderr. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--rule` | `<id>` | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--library-db` | `<lib.sqlite>\|none` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |

Described in [Run AST Checks](../../docs/wiki/Run-AST-Checks.md).

### check-init

Answers whether a variable or field is set before a given use on every execution (SET / NEVER-SET / MAY-BE-UNSET).

```text
drag-lint check-init <QName>|--qname <QName> [--at <file>:<line>[:<col>]] --db <db> [--json|--format json] [--explain] [--max-routines N] [--max-seconds S]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--at` | `<file>:<line>[:<col>]` | the position file:line[:col] the question is asked at. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--explain` |  | explain in text how each answer was reached. |  |
| `--max-routines` | `N` | analyse no more than N routines. |  |
| `--max-seconds` | `S` | stop the analysis after S seconds and report what was found so far. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--qname` | `<QName>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |

Described in [check-init](../../docs/wiki/check-init.md).

### check-texts

Says which kept translations are new, outdated, only offered or gone after the program changed.

```text
drag-lint check-texts --project <x.dproj|x.dpr|x.dpk> --language <code> [--repo <repository>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project; the translations are kept beside it. |  |
| `--language` | `<code>` | the language, like de or pt-BR. |  |
| `--repo` | `<repository>` | also the texts of this field repository; read-only. |  |

Described in [check-texts](../../docs/wiki/check-texts.md).

### check-unit

The whole-unit form of the undeclared-identifier quick-fix: resolves every unresolved name in a unit at once and adds the units that declare them.

```text
drag-lint check-unit <unit.pas> [--project <dproj>] [--platform win32|win64] [--shadow <dir>] [--resolve-uses] [--db PATH] [--format json|text]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--shadow` | `<dir>` | folder of shadow copies of edited files to check instead of the files on disk. |  |
| `--resolve-uses` |  | also resolve units named in uses clauses to files. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Add Missing Units to uses (whole unit)](../../docs/wiki/Add-Missing-Units-to-uses-whole-unit.md).

### code-list

Ten lists of your own code to read before a clean-up: names only their unit uses, var parameters that could be out or const, routines called once and more.

```text
drag-lint code-list <list>|all (--db <file.sqlite> | --project <x.dproj>) [--unit <name>] [--json | --html] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index of the project. |  |
| `--project` | `<x.dproj>` | find the index of this project, and read the conditional symbols of the project file too. |  |
| `--unit` | `<name>` | list one unit only. |  |
| `--json` |  | print the lists as JSON (schema code-list/1), for scripts and agents. |  |
| `--html` |  | write one page: every list with a filter and links to the source. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |

Described in [code-list](../../docs/wiki/code-list.md).

### codemap

Keeps a map of the units, types, routines and fields you choose, draws the links between them from the present index, and says which entries are gone.

```text
drag-lint codemap new|add|remove|related|group|note|show|check|list|edit [<map>] [<qname>...] --db <file.sqlite> | --project <X.dproj> [--kind <kind>] [--add] [--group <group>] [--text <note>] [--clear] [--do <step>] [--json | --html | --dot] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index; its folder holds the folder maps. |  |
| `--project` | `<X.dproj>` | the project whose index is used, instead of --db. |  |
| `--kind` | `<kind>` | related: callers, callees, uses, used-by, ancestors, descendants or fields. |  |
| `--add` |  | related: put what was found on the map. |  |
| `--group` | `<group>` | add, related --add, group: the group of the nodes. |  |
| `--text` | `<note>` | new, note: the note on a map or a node; edit: the group, the note or the new name. |  |
| `--clear` |  | group, note: take the group or the note away. |  |
| `--do` | `<step>` | edit: open, new, add, remove, callers, callees, uses, used-by, ancestors, descendants, fields, group, ungroup, note, save, save-as or discard. |  |
| `--json` |  | related, show, check, list: print one JSON document. |  |
| `--html` |  | show: one page with a drawing and two tables; list: the page with the maps. |  |
| `--dot` |  | show: text for Graphviz. |  |
| `--output` | `<file>` | show, list --html: write to a file instead of stdout; edit: the page (needed). |  |

Described in [codemap](../../docs/wiki/codemap.md).

### communities

Finds the groups of own units (or routines) that use and call each other, with the Louvain method: size, cohesion, a label and the members of each.

```text
drag-lint communities --db <db> [--level unit|routine] [--resolution <r>] [--exclude-hubs] [--limit <n>] [--algorithm louvain|leiden] [--stability] [--json] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--level` | `unit\|routine` | granularity of the grouping: routine, class, unit or folder (all = every level). |  |
| `--resolution` | `<r>` | resolution parameter of the community detection; larger gives smaller groups. |  |
| `--exclude-hubs` |  | leave hub nodes out of the grouping. |  |
| `--limit` | `<n>` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--algorithm` | `louvain\|leiden` |  |  |
| `--stability` |  | report how stable the groups are between runs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |

Described in [communities](../../docs/wiki/communities.md).

### compare

Reruns a saved or pasted report and shows before / delta / after.

```text
drag-lint compare --old <report.txt|forms.csv|bundle dir> [--command "<id> -Target T -Project P ...>"] [--project <P.dproj>] [--out-root <dir>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--old` | `<report.txt\|forms.csv\|bundle dir>` | the older report, forms.csv or bundle folder to compare with. |  |
| `--command` |  |  |  |
| `--project` | `<P.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--new` | `<same kind>` |  |  |
| `--old-db` | `<old.sqlite>` |  |  |
| `--db` | `<new.sqlite>` |  |  |
| `--auto` |  | choose the comparison mode automatically. |  |
| `--save` |  | store the result as the baseline the next run is compared against. |  |
| `--snapshot-dir` | `<dir>` |  |  |
| `--format` |  |  |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--out-root` | `<dir>` | root folder the compare output is written under. |  |
| `--open` |  | open the result in the default application when done. |  |
| `--target` | `<T>` | the symbol, type or unit the command asks about. |  |
| `--question` | `<id>` | the question id to answer or compare. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--show` | `<report\|csv\|bundle>` | what to show: report, csv or bundle. |  |
| `--update-doc` |  | also refresh the documentation page of the result. |  |
| `--line` | `<L>` | line number (1-based) of the position the command works on. |  |
| `--in` | `<U.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |

Described in [Compare a report with current code](../../docs/wiki/compare.md).

### compile-check

Runs a compiler-backed check against a single Delphi project (.dproj) or source file (.pas) and reports the result.

```text
drag-lint compile-check <target.dproj|.pas> [--project <X.dproj>] [--db PATH] [--format json|text] (no --db: caches only into the project's unique manifest owner, else reports uncached; no index is required, the compile and report still run; exit 1 iff an Error finding)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<path>` | the file, when no path is given as the first argument. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [compile-check](../../docs/wiki/compile-check.md).

### component-report

Counts the components on the forms by class, library or unit, with the properties really set, and checks whether another class can take their place.

```text
drag-lint component-report (--project <x.dproj|x.dpr|x.dpk> | --db <file.sqlite> | --root <folder>) [--library-db <file.sqlite|none>] [--class <A,B>] [--by-library | --by-unit] [--units] [--places] [--fit <class>] [--json | --html] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project whose own forms and units are read; a .dpr needs no .dproj. |  |
| `--root` | `<folder>` | read every form file below a folder instead of a project. |  |
| `--db` | `<file.sqlite>` | the project index, and after it more indexes; without --project the form files are those the index names. |  |
| `--library-db` | `<file.sqlite\|none>` | the library index for units, libraries and --fit; none = work without one. |  |
| `--class` | `<A,B>` | only these classes, with all their properties, the values and how many components do not set them. |  |
| `--by-library` |  | group the classes by the library their unit belongs to. |  |
| `--by-unit` |  | group the classes by their unit. |  |
| `--units` |  | list the units of the uses clauses that give a unit no component and no type. |  |
| `--places` |  | add every place: file, line, component and handler. |  |
| `--fit` | `<class>` | check whether this class has the used properties and events of the classes given with --class. |  |
| `--json` |  | print the result as JSON (schema component-report/1) for scripts and agents. |  |
| `--html` |  | write one page: classes, their properties and components, with links to the source. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |

Described in [component-report](../../docs/wiki/component-report.md).

### context

Returns a compact context bundle for a symbol -- its doc comment, class surface (signatures), the target's own body, and a capped list of callers.

```text
drag-lint context --task "verb qname" [--db <file.sqlite>] [--format md|json|raw] [--no-docs] [--full-surface] [--library-db <library.sqlite>] [--dl-only] (AI-ready symbol bundle: doc + class surface + the target body + capped callers. When the task phrase matches a dl:wiki topic ALIAS, up to 2 topics ride along as a "## Wiki" section -- suppressed by --no-docs. A qname that resolves to nothing now exits 1 and SAYS so)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--task` |  | the task in the form "verb qname", for example "modify TFoo.Bar". |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--no-docs` |  | leave the documentation text out of the result. |  |
| `--full-surface` |  | include the whole surface with form and component members. |  |
| `--max-callers` | `N` |  |  |
| `--max-body-tokens` | `N` |  |  |
| `--context` | `N` |  |  |
| `--library-db` | `<library.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |

Described in [context](../../docs/wiki/context.md).

### convert-apply

Locates .dfm component instances that match a #convert rule from a conversion-rules file and rewrites all five surfaces: declaration retype, uses-add.

```text
drag-lint convert-apply --unit <F.pas> [--unit <G.pas> ...] --rules <file> --db PATH [--db ...] [--only Name1,Name2,...] [--only-type Type1,Type2] [--castlib <file>] [--glyph-stitch] [--apply] [--no-backup] [--raise-encoding "<path>=utf8-bom[:<code page>]" ...] [--no-warn-unlinked] [--no-reconcile-uses] [--no-reindex] [--old-platform-db <file> ...] [--progress] [--format json|--json] (--glyph-stitch (OFF by default; without it a G[I/N] book is refused) slices and stitches a TBitmap strip per the book glyph expressions on the .dfm surface, outcomes in apply/1 glyphs[]; locates .dfm component instances matching a #convert rule and rewrites all 5 surfaces: declaration retype + uses-add + .dfm re-emit + property/event access-site rewrite + runtime-creator retype/TODO markers; without --apply this is DRY-RUN ONLY (preview, writes nothing); --apply writes for real with backups + a recovery.txt unless --no-backup; --format json emits schema apply/1 -- the six report surfaces plus a typed items[] carrying a machine-readable kind per line, so the conversion REMAINDER can be dispatched on instead of parsed out of prose, plus resolved_defaults[] (informational receipts, kept OUT of items[] because on a real form they run to thousands and would bury the remainder); --castlib names the .castlib whose enum blocks translate a #link value when the link carries a cast suffix; a source property some converted instance carries that no #link carries and no #ignore acknowledges is warned ONCE per (source type, property) as "dropped on N of M converted instance(s)" -- a minority count is the stronger signal -- and counted in json as unlinked_source_properties / unlinked_source_property_sites / unlinked[]; --no-warn-unlinked drops the warnings and keeps the count; the book's UNIT rules act on the unit too: #unuse Old removes it, #use New adds it to the implementation uses when absent from both clauses, #useswap Old -> New1[, New2] removes Old and adds each New once into the section Old was in (a unit that does not use Old gets no edit from the swap) -- a unit both added and removed is kept, an entry inside a {$IF...} region refuses the unit (exit 1, nothing written); with no sibling .dfm, no #convert block or no matching instance the unit rules run alone (component part skipped; a book with no unit rules still needs the .dfm, exit 1); json adds component_part, uses[] {action,unit,section,line,rule,reason}, uses_removed, uses_added; the To type's unit goes to the INTERFACE uses when the retyped field is declared in the interface, and is MOVED there from an implementation-only use (1.23.0);EVERY #convert block is validated and freshness-checked -- each #link/#default against its own From/To types, each #mapping against the blocks that #apply it -- with each path resolved segment by segment, no depth limit (a published leaf; each hop published, or public and class-typed; private never); a #convert type that resolves in no --db REFUSES the unit, dry run and --apply alike -- an index gap, not a rule error ('<Type> (line N) resolves in no --db -- index gap in the library or project index; reindex, or report it, before converting'); json classes_built counts the classes whose members were resolved; a #link/#default/#mapping path through a member that exists but is inaccessible is SKIPPED, never applied and never an error -- the unit converts the rest -- and reported as a 'line N: warning: ...' line (text: under Warnings; json: warnings[] strings, items[] kind rule-path-unreachable, and unreachable[] {line,path,member,visibility,class,reason,message}); an inherited/inline .dfm object of a From type whose declaring ancestor is not converted is SKIPPED, never converted, while the unit's own instances, code and unit rules convert (1.22.0) -- each reported as a 'line N: warning: ...' line (json: warnings[], items[] kind inherited-instance-skipped, and inherited[] {name,type,line,ancestor_unit,ancestor_state,reason,action}; ancestor_state unconverted|converted|mismatched|outside: the declaring ancestor -- the nearest ancestor class whose .dfm opens it with object -- still has the From type, already has the To type, has a third type, or is not determinable: in no --db, or an ancestor .dfm on the way is missing or binary, which stops the walk; --only filters inherited[] too); one whose declaring ancestor ALREADY has the To type is RETYPED (1.26.0, C8 N2): inherited X: TFrom -> inherited X: TTo, keyword kept, nested and inline-frame children too; the properties its block overrides convert per the book (what it does not stream it inherits: no default resolved, no #default written); its code access sites are rewritten as for an own instance and the To unit is added; every code access to a field a converted ancestor declares (bound by the resolver, any level up) is rewritten too, .dfm block or not (N2a) -- json inherited[].action retyped|code|skipped|unverified (code: line = its first .pas reference), a converted[] line and items[] kind inherited-instance-retyped, not a warning; --only filters both; info capability inherited_retype; a code-only use of an UNCONVERTED ancestor's field is listed as action skipped, ancestor_state unconverted, reason 'ancestor not converted' (1.26.7, capability inherited_code_unconverted); the book's #warn <FromPath> "<text>" fires once per converted instance whose SOURCE .dfm streams FromPath (<value>, <name>, {Prop} expanded) -- 'line N: warning: <inst>: <text>', items[] kind book-warning with value; #check-ref <ToPath> <Class>.<Prop>[, ...] warns when the converted ToPath value contains \ or : (ref-path-like) or no listed Class.Prop of any .dfm in the project index carries it (ref-dangling), and once per run ref-not-checked when the index holds no .dfm property facts; info capabilities book_warn, check_ref (1.26.5); every code rewrite is scoped to the instance's field (receiver bound to it, or unbound / bare / Self. in a routine of the .dfm root class with no same-named local); a site the index cannot vouch for is NOT rewritten and is reported ('access site <file>:<line> ... not verified against the index -- not rewritten', items[] kind access-site-unverified, json access_sites_unverified); a --db resolved before resolver 1.12.0 is REFUSED, dry run too, naming the index ... --resolve-only fix; a #link carrying a cast never rewrites a .pas access site (1.27.0, interim): the cast's pas template is a statement with no correct splice inside an expression, so each bound site is reported -- 'line N: #link To <- From : Cast -- access site <file>:<line> <inst>.<From> not rewritten: ... convert this access site by hand', items[] kind cast-not-applied with instance, file, line and value (the cast); no .pas edit, the .dfm half of the cast unchanged; kind cast-applied is retired; info capability cast_site_refusal; a VALUE cast -- a castlib block with 'value strip-db' (shipped: StripDB, #link TableName <- TableName : StripDB) -- removes one trailing .db, any case, from the linked string: in the .dfm of each converted instance, and in .pas assignments whose right-hand side is ONE string literal; any other assignment and every read get no edit and a warning (items[] value-cast-applied {old_value,value} / value-cast-check; text 'value casts: N value(s) changed ...'); an unknown value keyword fails the run; info capability value_cast_strip_db (1.27.0); json pas_uses[] (1.27.0, dry run and --apply; info capability pas_uses) lists what the .pas still uses that the map does not cover: one row per (instance, member) the code reaches through a converted instance -- the access-site rewrite's own bound sites -- and one per global (routine/const/var/type) from a unit the reconciliation removes: {instance,from_type,to_type,member,kind method|property|field|event|const|var|type|routine|enum-value,visibility,declaring_unit,declared_in,status mapped|cast-refused|same-name|unmapped|global-dangling,lines[],count,resolution resolved|ambiguous|class-not-found|member-not-found|kind-unknown,candidates[]}; the From class is resolved through the unit's scope (the unit itself, then the LAST uses entry declaring it, then the book's qualified #convert From, then a lone declarer) -- several declarers left over is resolution ambiguous with candidates[] units and empty kind/declarer, never a pick (1.28.2, info capability pas_uses_resolution); text prints 'pas uses: N unmapped, M global-dangling, K same-name, J mapped, C cast-refused' and one line per unmapped member; a DESCENDANT unit (a class descending from the unit's root class at any level, or a form hosting it inline) that still streams a converted instance in its .dfm or uses it in code is a WARNING, never a refusal (1.25.0): 'line N: warning: descendant <Unit> still streams <Name> as <TOld> -- convert it next (needs C8 N2)', N = the instance's object line in this .dfm (json: items[] kind descendant-not-converted, descendants[] {unit,name,type,line,reason}; line = the descendant .dfm block, else its first code reference; reason dfm|code|both; --only filters it; only descendants the --db index are seen); a plan the edit applier would refuse in part (overlapping delete ranges -- an engine defect) fails the WHOLE unit before anything is written, dry run too, and a write that fails part-way is ROLLED BACK byte-identical (exit 2, '-- rolled back, unit not changed'; a failed rollback names the files it could not restore) (1.25.1): exit 1, 'ERROR: refused N edit(s) to <file> -- overlapping delete ranges (an engine defect) -- unit not changed, nothing written', json ok=false with that error; a .dfm component nested in another converted one is spliced into its parent's re-emit, and --only naming the parent converts it too (json only_included[] {name,parent}, text '--only: <child> converts too -- nested in <parent>'); a collection property (FieldDefs = < item ... end>) whose item members the book links (#link X.Items.* <- X.Items.*, identity) is carried whole when the To type publishes X with the same collection type, else reported NOT carried with its item count and counted as dropped, #ignore X notwithstanding; a deliberate refusal writes nothing and prints one 'REFUSED: <reason>' line -- a uses entry to change inside a {$IF...} region; an instance whose indexed .dfm span no longer holds it (lines added or removed, a block shrunk onto a sibling's end, or the .dfm cut short: '<Name>: index is stale for this .dfm -- reindex'); a #unuse / #useswap removing the unit that declares the From type of an instance left unconverted (skipped, inherited/inline, or excluded by --only) is refused too ('<rule> would leave <N> unconverted instance(s) of <Type> -- unit not changed') -- EXCEPT that with --only, when every such instance is one --only left out, the removal is SKIPPED (1.23.0: unit kept; json uses[] action skipped with a reason, a 'line N: warning:' line, items[] kind unit-rule-skipped; info capability only_skips_unit_rules); USES RECONCILIATION (1.27.0, C9, default on; --no-reconcile-uses = the 1.26.6 rules above, exactly): the converted .pas/.dfm are RE-INDEXED IN MEMORY (the indexer's own extractor, no DB written, so the dry run shows the --apply plan) and every #unuse / #useswap Old is a WATCH LIST -- the unit is KEPT while a component the converted .dfm still streams has a class declared in it (an unconverted instance, a second component type of that unit, an inherited instance the ancestor has not converted: R26's refusal becomes this, the --only skipped row is unchanged), REMOVED when only .pas code needs it (its dangling references named, the compile errors are the signal), KEPT when no --db indexes it; presence is scope-alias aware (#unuse DBTables matches Bde.DBTables, #use DB is satisfied by Data.DB); a bare name the conversion INTRODUCES into the .pas gets its declaring unit added -- interface uses when referenced above implementation -- and a name (or To type) two units declare is REPORTED, never picked (add #use <unit> to choose); a To-type tie the book's #use (or a uses entry of the unit) settles takes that unit, into the INTERFACE uses when the retyped field is declared there, or MOVED there (C9 A8-1); the C13 move is a row; every unit the #convert surface adds (a To type's unit, a #convert header's trailing unit) is an add row too (rule #convert, source rule, counted by uses_added; none when already present); json: uses[] action remove|add|skipped|kept|moved with source rule|reconcile|convert and needed_by[] {name,line,section}, uses_kept, uses_moved, uses_unresolved[] {name,line,section,reason ambiguous|not-found,candidates[] {unit,db}}, uses_reconcile on|off|degraded, items[] kinds unit-rule-kept, unit-rule-dangling, unit-rule-unverified, uses-unit-ambiguous (all warnings); after --apply the unit's OWN project DB -- the one --db that indexes it, a project index holding one .dproj/.dpr -- is refreshed with 'index --project <it> --db <it>' in a child process (json uses_reindex {status done|skipped|failed|dry-run|off,db,project,ms,reason}; a child still running after 10 minutes is terminated: failed; --no-reindex skips it; no other DB is ever written); info capability uses_reconcile; inside a #convert block '#migrate Old -> New' renames the member at every bound .pas access site of the block's converted instances (methods, events, properties; json items[] migrate-applied) and '#migrate Old -> DL_NONE' wraps each site, inst.Old -> DL_NONE(inst.Old), a deliberate break that does not compile until converted by hand (items[] deliberate-break, field todos); both make pas_uses[] status mapped; a with block, an unverified receiver, a scoped / template form or a member a #link already converts is never rewritten (items[] migrate-check); info capability migrate_members (C18 slice 1); an IDENTIFIER #migrate (file scope, or in a block naming uses units or an enum-value target; 1.38) renames every bare Old token in the .pas code -- var/param/field/result types, casts, is/as, generic arguments, enum literals; never comments or strings -- when New resolves in a --db (else items[] migrate-check per site plus one rule-level, line 0, per rule -- the editor marks the book line; no rename), maps an enum type pair member by member on the name after the lowercase prefix (an explicit #migrate member line overrides; an unmatched member in use is a migrate-check; --old-platform-db <file>, repeatable, 1.43, names the index of the platform the code was written against: the From enum's members are read from it first and today's --db members added, an enum only it declares maps too, it never answers for a target, and an unreadable one exits 2; info capability old_platform_enum_map), never renames a qualified Unit.Old site (migrate-check), and adds the unit declaring New to uses (interface uses when a site is there), on a unit with no sibling .dfm or no matching instance too (1.42; component part skipped); info capability migrate_identifiers; --only names match case-insensitively; a name matching no #convert instance is ignored, never an error, and reported (json only_matched[] / only_unmatched[], always present; text '--only: no #convert instance named X (ignored)'); --unit may repeat (1.23.0): every unit runs in ONE process sharing one rule-book validation and one member cache -- text: one '=== unit i of N: <path> ===' section per unit, then 'batch: N unit(s) -- a ok, b refused, c failed; classes_built K; exit E'; json: ONE apply-batch/1 document {mode,rules_file,units_count,ok,exit_code,ok_count,refused_count,failed_count,classes_built (the run total),units[]: one apply/1 per unit, each equal to that unit's single run -- its classes_built is the unit's own}; under --apply a file a unit cannot write fails that unit before anything is written (exit 2); a unit's refusal or failure never stops the others; exit = the worst unit's; 1.42: the batch RUNS ancestor-first -- a unit runs after every unit of the run that declares one of its inherited / inline .dfm objects, so --apply retypes them; units[] stays in --unit order; text prints 'convert-apply: units run ancestor-first: <names>' when the order changed; info capability batch_units; 1.33.0: every apply/1 (single or units[]) carries exit_code (that unit's); a --unit no --db indexes is REFUSED, dry run and --apply alike (reason '<unit> is not covered by any supplied --db ...'); --progress writes one STDERR line per finished unit, flushed, stdout unchanged, off by default -- {"progress":{"verb":"convert-apply","unit_done":i,"units":N,"unit":"<path>","ok":b,"refused":b,"exit_code":E}} (info capability batch_progress); json has ok=false, refused=true (a JSON bool) and reason = that text -- every other outcome, success or failure, has refused=false and reason '')
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--unit` | `<F.pas>` |  |  |
| `--rules` | `<file>` |  |  |
| `--db` | `PATH` |  |  |
| `--only` |  |  |  |
| `--only-type` | `<Type1,Type2,...>` | only components of these types (comma list). |  |
| `--castlib` | `<file>` |  |  |
| `--glyph-stitch` |  | re-attach glyph images to the converted components. |  |
| `--apply` |  |  |  |
| `--no-backup` |  |  |  |
| `--raise-encoding` | `<path>=utf8-bom[:<code page>]` | store a file as UTF-8 with a BOM together with the edits; name its code page, for example utf8-bom:1251, when it is ANSI with letters outside ASCII. |  |
| `--no-warn-unlinked` |  |  |  |
| `--no-reconcile-uses` |  |  |  |
| `--no-reindex` |  |  |  |
| `--old-platform-db` | `<file>` |  |  |
| `--format` |  |  |  |
| `--json` |  |  |  |
| `--progress` |  | print a progress line per file. |  |

Described in:

* [convert-apply](../../docs/wiki/convert-apply.md)
* [convert-apply #migrate (member, type and enum rename / DL_NONE)](../../docs/wiki/convert-apply-migrate.md)

### convert-scaffold

Auto-generates a valid conversion-rules file from the real property trees of a from-type and a to-type.

```text
drag-lint convert-scaffold --from <FromType> --to <ToType> [--output <file>] [--only-used [--project <x.dproj>]] [--all-paths] [--surface dfm|pas] [--depth N] [--rules <file>] [--progress-interval S] --db PATH [--db ...] (auto-generate a VALID conversion-rules file from the real F/T property trees, expanded to --depth N, else the --rules book's #depth N, else 5 (a bad value exits 2): concrete #link where 1 source matches by leaf-name+type, ??? for ambiguities, DROPPED notes for orphaned F props; --surface picks the TO-side target bar, default dfm=published-properties-only, pas=published+public incl. public fields; is_writable=false targets are never auto-linked on either surface; --only-used: only the properties the forms and the code of --project (or of the first --db) use, no #default lines; --surface dfm lists only what a form file can set: nothing below a property that is not published (Parent, Canvas) or that refers to another component (PopupMenu, Images), and with the default depth one level less while there are more than 20000 paths; #note lines say what is missing, --all-paths lists everything; --progress-interval S: see PROGRESS below)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--no-to-persistent` |  | go on above TPersistent, up to TObject. |  |
| `--from` | `<FromType>` | the start of the operation: the old name, the source symbol or the start point of a path, as the verb states. |  |
| `--to` | `<ToType>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--only-used` |  | write rules only for the properties that the form files and the code of the project set or read. |  |
| `--project` | `<x.dproj>` | the project --only-used reads (.dproj, .dpr or .dpk); default: the project of the first --db. |  |
| `--all-paths` |  | for form files, also list what no form file can set: the paths below properties that are not published and below other components. |  |
| `--surface` |  | which source to convert: dfm or pas. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--rules` | `<file>` | conversion rules file (JSON catalogue of component mappings); default: the shipped convrules. |  |
| `--progress-interval` | `S` | seconds between two progress lines. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [convert-scaffold](../../docs/wiki/convert-scaffold.md).

### convert-validate

Parses and validates a conversion-rules file (a reFind-superset DSL), checking its #link/#default paths against the real property trees.

```text
drag-lint convert-validate --rules <file> [--from <FromType>] [--to <ToType>] [--print-parsed] [--glyph-stitch] [--db PATH ...] (--glyph-stitch (OFF by default; also errors on a G[I/N] link whose --from class has no glyph-count reader); parse+validate a reFind-superset conversion-rules DSL; checks #link/#default paths against the real --from/--to members, segment by segment with no depth limit (a published leaf; each hop published, or public and class-typed; private never) -- lazily, per class, no tree is built, so --depth and the book's #depth are ignored here (and by the hidden convert-reemit), though a bad #depth (not 1..10, or a second one) is a line N error, and so is a From-only header ('#convert TFoo -> ' or '#convert TFoo': '#convert TFoo has no To type'; '#useswap X -> ': '#useswap X has no replacement unit'); and a #link glyph expression (<FromPath> G[I/N], stitched G[1/6]G[2/6], per-N alternatives split by commas, G[count]) for syntax, I in 1..N and one alternative per N, naming the column; 'line N: warning:' lines (e.g. a straight NumGlyphs carry beside a G-link) never change the exit code; a path whose members all EXIST but one is inaccessible (private anywhere, protected anywhere, a public leaf) is a warning on stdout, not an error: 'line N: warning: <path>: <Member> is <visibility> in <Class>; never applied unless a descendant class changes its visibility' -- only a segment naming no member is "not found" (exit 1); without BOTH --from and --to the book is only PARSED -- no path is checked -- and a 'NOTE:' line on stderr says so; a #warn path or {Prop} placeholder, or a #check-ref ToPath, naming no member is a line N error, and so is a malformed #warn / #check-ref (1.26.5); no JSON mode)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--no-to-persistent` |  | go on above TPersistent, up to TObject. |  |
| `--rules` | `<file>` | conversion rules file (JSON catalogue of component mappings); default: the shipped convrules. |  |
| `--from` | `<FromType>` | the start of the operation: the old name, the source symbol or the start point of a path, as the verb states. |  |
| `--to` | `<ToType>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--glyph-stitch` |  | re-attach glyph images to the converted components. |  |
| `--print-parsed` |  | print the parsed form tree. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [convert-validate](../../docs/wiki/convert-validate.md).

### coverage

Shows how many lines the tests run per unit, only for lines changed since a revision (coverage of new code), and fails a build under a limit.

```text
drag-lint coverage --db <file.sqlite> [--by unit|routine] [--under <pct>] [--changed-since <rev>] [--fail-under <pct>] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--by` | `unit\|routine` | the measure the ranking is ordered by (fanin). |  |
| `--under` | `<pct>` | only entries below this percentage. |  |
| `--changed-since` | `<rev>` | only files changed since this revision (hg or git rev) are analysed. |  |
| `--fail-under` | `<pct>` | exit non-zero when the value is below this percentage. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [coverage](../../docs/wiki/coverage.md).

### create-enum-helper

Generates a Byte-family record helper (ToByte/FromByte/ToInteger/ FromInteger/ToString/FromString) for an enum type.

```text
drag-lint create-enum-helper --qname <TEnum> [--apply|--json|--no-backup] [--no-compile-gate] [--methods <csv>] [--tostring rtti|case] [--db PATH] [--project <X.dproj> [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project]] - generate a Byte-family record helper for an enum
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--qname` | `<TEnum>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--methods` | `<csv>` | comma list of helper methods to generate. |  |
| `--tostring` |  | how the generated ToString is written: rtti (via RTTI) or case (a case statement). |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in:

* [create-enum-helper](../../docs/wiki/create-enum-helper.md)
* [Create helper class](../../docs/wiki/Create-helper-class.md)
* [extract-method and create-enum-helper through the compile gate by default](../../docs/wiki/fixer-compile-gate.md)

### create-overload

Adds an overload of a routine whose body calls the original; plan by default, every refusal named, --apply through the compile gate.

```text
drag-lint create-overload --name <QName[/N]> [--line <L>] --signature "<parameter list>" [--body-args "<a,b>"] --db <db> (--plan | --apply --project <X.dproj> | --preview-json) [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <db>|none] [--no-compile-gate] [--no-backup] [--json|--format text|json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<QName[/N]>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--line` | `<L>` | a line of the routine: its heading or any line of its body; picks one of several overloads. |  |
| `--signature` | `<parameter list>` | the parameter list of the new overload, quoted. |  |
| `--body-args` | `<a,b>` | arguments passed on to the original routine, quoted. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `text\|json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Create Overload: a second routine of the same name whose body calls the original](../../docs/wiki/create-overload.md).

### cycles

Finds uses cycles among indexed units and, on request, proposes a followable refactoring plan to break them.

```text
drag-lint cycles --db <file.sqlite> [--json] [--edges] [--causes] [--hub] [--plan [--no-hub-surface | --hub-surface] [--apply] [--project <X.dproj>]] [--f2047 [--unit <stem>]] [--fix --project <X.dproj> [--hub-surface | --no-hub-surface] [--stall-exit-min <minutes>] [--cycle <n> | --unit <stem>] [--part a|b|all] [--apply] [--no-backup] [--no-reindex] [--no-compile] [--shadow-out <dir>] [--rsvars <path>] [--build-timeout <s>] [--build-in-project]] [--ctor-wide] [--format json|text|dot] [--output <file>] [--render <folder>] [--library-db <lib.sqlite>] [--platform win32|win64] [--rules-dir <dir>] (circular unit deps; a group made only of conditional library copies (a cycle of the compiled closure that lives inside a library, no project edit can break it) is listed after the project cycles under the heading library-copy cycles (not fixable here), counted apart in the summary line and tagged copy_only:true in --format json; --plan tags its heading '(library-copy cycle -- not fixable here)', adds a Groups: count line and plans no procedure for it; --hub = per group its hub units (removal leaves the rest acyclic): edges, ref weights and surfaces per side, dead uses; read-only, no planner; --f2047 = only the interface-only cycles dcc rejects with F2047, each edge with its forcing symbols and the next --plan / --fix commands; --plan = mechanical refactoring playbook: moves, uses edits, new-unit text, checklist + predicted output, and a "Fix it" block per group naming the exact --fix dry-run and --apply commands; --ctor-wide = the wider constructor-inversion whitelist for --plan / --fix (off by default); --fix = the mechanical fix of one group, see the cycles-fix entry)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the cycles as JSON (schema drag-lint/cycles/1). |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--edges` |  | print the edges (from, to, kind) instead of the summary. |  |
| `--causes` |  | show the causes of each cycle. |  |
| `--hub` |  | include hub units. |  |
| `--hub-surface` |  | include the hub surface. |  |
| `--no-hub-surface` |  | leave hub units out of the surface. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--f2047` |  | include the F2047 (circular unit reference) analysis. |  |
| `--unit` | `<stem>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--fix` |  | apply the fixes the rule can compute itself (a mechanical, safe rewrite); findings without a fix are only reported. |  |
| `--cycle` | `<n>` | show only this cycle (number). |  |
| `--part` |  | which part: a, b or all. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-reindex` |  | do not refresh the index after the edit; run index before the next query. |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--shadow-out` | `<dir>` | folder the shadow copies of the result are written to. |  |
| `--rsvars` | `<rsvars.bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--render` | `<folder>` | folder the rendered graph (SVG and the dot source) is written to; needs Graphviz. |  |
| `--library-db` | `<lib.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rules-dir` | `<dir>` | folder holding the rule definition files; default: rules\ next to the exe. |  |
| `--stall-exit-min` | `<minutes>` | stop the run with exit code 4 when it makes no progress for this many minutes; 0 = never. |  |
| `--ctor-wide` |  | include constructors in the analysis. |  |

Described in:

* [Circular Uses Report (cycles + fix plan)](../../docs/wiki/Circular-Uses-Report-cycles-fix-plan.md)
* [Cycles fix (mechanical, compile-gated)](../../docs/wiki/Circular-Uses-Report-cycles-fix-plan.md)
* [One JSON document on stdout](../../docs/wiki/JSON-Output.md)
* [Show as Graph](../../docs/wiki/Show-as-Graph.md)
* [Cycles fix through recipe R3 (hub surface, compile-gated)](../../docs/wiki/Circular-Uses-Report-cycles-fix-plan.md)

### data

Lists and drives the plug-in data modules: the tables of a source, an export to a NEW folder of CSV files in journaled batches, its resume and discard.

```text
drag-lint data modules|probe|list|export|resume|discard [--kind <k>] [--conn-file <file.json> | --conn-env <VAR>] [--password-stdin] [--table <T>[,...]]... [--describe <table>] [--output <new folder>] [--to csv|excel] [--job-dir <folder>] [--batch-rows N] [--timeouts <name=ms,...>] [--apply] [--verbose] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--kind` | `<k>` | limit to one symbol kind (class, record, interface, function, procedure, method, property, field, const, type, unit...). |  |
| `--conn-file` | `<file.json>` | JSON file holding the connection settings (never the password). |  |
| `--conn-env` | `<VAR>` | name of the environment variable holding the connection string. |  |
| `--password-stdin` |  | read the database password from stdin instead of the connection string or environment. |  |
| `--table` | `<T>[,...]` | name of the database table the generator or check works on, as written in the repository. |  |
| `--describe` | `<table>` | list the columns of this table. |  |
| `--output` | `<new folder>` |  |  |
| `--to` | `csv\|excel` |  |  |
| `--job-dir` | `<folder>` | the export folder of the job (holds its manifest and progress). |  |
| `--batch-rows` | `N` |  |  |
| `--timeouts` | `<name=ms,...>` |  |  |
| `--apply` |  |  |  |
| `--verbose` |  |  |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [data (plug-in data modules)](../../docs/wiki/data-modules.md).

### datamodule

What a data module (or form, or dataset ViewModel) holds and who uses it, from code and .dfm files; list = sizes per module; chart datamodule-map.

```text
drag-lint datamodule report <module> (--db <project.sqlite> | --project <x.dproj>) [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<project.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--name` | `<module>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--plan` |  |  |  |
| `--threshold` | `<N>` | the limit above which the command reports or splits. |  |
| `--part` | `<N>` |  |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--plan-hash` | `<H>` | the hash of the plan, to stop when it changed. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--rsvars` | `<rsvars.bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--platform` | `win32\|win64` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |

Described in:

* [datamodule report](../../docs/wiki/datamodule-report.md)
* [datamodule split](../../docs/wiki/datamodule-split.md)

### deps-report

Produces a third-party dependency rollup from an index: which external units/libraries an indexed codebase depends on.

```text
drag-lint deps-report --db <file.sqlite> [--db ...] [--depth N] [--edges] [--all-sources] [--name <pat>] [--format text|json|csv] [--output <file>] (third-party dependency rollup)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--edges` |  | print the edges (from, to, kind) instead of the summary. |  |
| `--all-sources` |  | include all source roots, not only the project folder. |  |
| `--name` | `<pat>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |

Described in [deps-report](../../docs/wiki/deps-report.md).

### describe

An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint.

```text
drag-lint describe           --bundle <folder> [--dry-run]   add a labelled AI description to an existing chart bundle from its facts.json (same opt-in and privacy rules as ask --describe). Exit 0 described, 1 the model path failed or its answer was rejected (nothing written), 2 refused or usage.
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--bundle` | `folder` | the chart bundle folder (facts.json and the files next to it). |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |

Described in [AI chart description](../../docs/wiki/ai-chart-description.md).

### diff

Compares two index databases: what was added, removed or changed. With --meaning: calls that now lead to another declaration although nobody edited them.

```text
drag-lint diff --db <old.sqlite> --db <new.sqlite> [--meaning] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<old.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--meaning` |  | list the calls and names whose text is the same but that now lead to another declaration, with the reason. Exit code 0 = none, 1 = at least one, 2 = could not compare. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [diff](../../docs/wiki/diff.md).

### doc-coverage

Shows how much of the public surface has a doc comment, per unit and in total, and fails a build when a new public declaration has none.

```text
drag-lint doc-coverage (--db <file.sqlite> | --project <x.dproj>) [--unit <name>] [--under <pct>] [--missing] [--baseline <file.json>] [--write-baseline <file.json>] [--changed-since <rev>] [--fail-under <pct>] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the project index to read. |  |
| `--project` | `<x.dproj>` | the project whose index is read, instead of --db. |  |
| `--unit` | `<name>` | only this unit. |  |
| `--under` | `<pct>` | only units below this percentage; the total stays the whole one. |  |
| `--missing` |  | also list every declaration without documentation. |  |
| `--baseline` | `<file.json>` | exit 1 when a declaration without documentation is not in this file. |  |
| `--write-baseline` | `<file.json>` | write the names without documentation to this file. |  |
| `--changed-since` | `<rev>` | exit 1 when a declaration on a line changed since this git or hg revision has no documentation. |  |
| `--fail-under` | `<pct>` | exit 1 when the total is below this percentage. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [doc-coverage](../../docs/wiki/doc-coverage.md).

### doc-drift

Diagnostic that computes deterministic doc-vs-code drift findings for one symbol.

```text
drag-lint doc-drift --qname X --db PATH [--json] (diagnostic: deterministic doc-vs-code drift findings for one symbol)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `X` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [doc-drift](../../docs/wiki/doc-drift.md).

### doc-forget

Reap or rename the project tags on inbound and Registered as: documentation facts; a dry run unless told to apply.

```text
drag-lint doc-forget --scope <file.pas|dir> (--project <Tag> [--rename <Tag>=<New>] | --untagged | --list-tags) [--apply|--no-backup] - reap project tags on inbound doc facts
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--scope` | `<file.pas\|dir>` | file or folder the entry applies to; default: the whole project. |  |
| `--project` | `<Tag>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--rename` | `<Tag>` | rename a tag or column, written Old=New. |  |
| `--untagged` |  | only symbols that carry no tag. |  |
| `--list-tags` |  | list the tags found. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |

Described in [doc-forget](../../docs/wiki/Features.md).

### document

An opt-in, labelled AI-written paragraph beside a chart, written from its facts.json only, through one OpenAI-compatible endpoint.

```text
drag-lint document --describe-in-remarks <bundle> --qname <Foo.TBar.Baz> [--apply|--no-backup] [--db PATH]   copy a described chart's labelled AI text into the symbol's DocInsight block as an <ai-description> element (one "AI-written (model, date, facts sha):" line per sentence); autodoc and --strip keep it. No model call. Exit 0 written / dry run, 1 no doc block to add to, 2 refused (layer off, bundle without description or changed, other symbol).
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.TBar.Baz>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--describe-in-remarks` | `bundle` | copy the AI description of this bundle into the symbol's documentation. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--strip` |  | remove the generated documentation instead of writing it. |  |
| `--check-examples` |  | compile the examples in doc comments that are marked checked="true" instead of writing comments. |  |
| `--platform` | `<p>` | the platform to compile for; default: the active one of the project. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--migrate-pure` |  | also move documentation of pure forwarding routines to their target. |  |
| `--only-stale` |  | only symbols whose documentation is older than the code. |  |
| `--reindex` |  | refresh the index before the command runs. |  |
| `--stubs` |  | also write documentation stubs for symbols that have none. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--unit` | `<file.pas>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--include-accessors` |  | also document the property getter and setter routines. |  |
| `--document-third-party` |  | also document units that live outside the project folder. |  |
| `--project` | `<p.dpr\|.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |
| `--library-db` | `<file>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |

Described in:

* [AI chart description](../../docs/wiki/ai-chart-description.md)
* [doc-example-does-not-compile: checked examples in doc comments](../../docs/wiki/doc-examples.md)
* [document](../../docs/wiki/document.md)
* [Document it](../../docs/wiki/Document-it.md)
* [Document project](../../docs/wiki/Document-project.md)
* [Document unit](../../docs/wiki/Document-unit.md)

### document-all

Documents every public declaration in every indexed unit, with no project scope.

```text
drag-lint document-all [--profile <name>] [--stubs|--apply|--json|--format json|--no-backup|--include-accessors|--only-stale|--document-third-party|--migrate-pure] [--db PATH] - document every public decl in every indexed unit (no project scope)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--base-dir` | `<repoRoot>` | the repository that --since asks. |  |
| `--no-seealso` |  | managed doc comments without the seealso lines. |  |
| `--seealso` |  | accepted and does nothing: seealso lines are the default. |  |
| `--since` |  | write a since date from git or hg; without a repository none is written. |  |
| `--strip` |  | remove the generated documentation instead of writing it. |  |
| `--stubs` |  | also write documentation stubs for symbols that have none. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--include-accessors` |  | also document the property getter and setter routines. |  |
| `--only-stale` |  | only symbols whose documentation is older than the code. |  |
| `--migrate-pure` |  | also move documentation of pure forwarding routines to their target. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--document-third-party` |  | also document units that live outside the project folder. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |

Described in [document-all](../../docs/wiki/document-all.md).

### dump-call-edges

Diagnostic that dumps every resolved call edge in the index as refid|targetqname|confidence rows.

```text
drag-lint dump-call-edges --db PATH (diagnostic: resolved call edges: ref_id|target_qname|confidence)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [dump-call-edges](../../docs/wiki/dump-call-edges.md).

### dump-refs

Diagnostic that dumps every ref in a file together with its enclosingsymbolid attribution.

```text
drag-lint dump-refs <file> --db PATH (diagnostic: refs + enclosing_symbol_id attribution)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [dump-refs](../../docs/wiki/dump-refs.md).

### exception-facts

Lists which routine raises and handles which exception type, by routine or by type.

```text
drag-lint exception-facts (--target <routine> | --name <Type>) --db <db> [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--target` | `<routine>` | the symbol, type or unit the command asks about. |  |
| `--name` | `<Type>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [exception-facts](../../docs/wiki/exception-facts.md).

### exceptions-sync

Declare one exception class per distinct raise Exception.Create message, then rewrite the raise sites.

```text
drag-lint exceptions-sync [--profile <name>] [--db <file.sqlite>] [--config <lint.json>] [--apply] [--json] (materialise the project's derived exception classes)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--config` | `<lint.json>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |

Described in [exceptions-sync](../../docs/wiki/Features.md).

### explain

Explains one lint rule in plain words: what it means, why it matters, a bad and a good example, its default, whether it can be fixed, and how to suppress it.

```text
drag-lint explain <rule-id> [--json|--format json] [--rules-dir <dir>]   (what one lint rule means, why it matters, bad / good example, default, fixable, and how to suppress it; an unknown id lists the nearest ids and exits 2)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | same as --json: print the explanation as JSON. |  |
| `--rules-dir` | `<dir>` | folder holding the rule definition files; default: rules\ next to the exe. |  |

Described in:

* [explain](../../docs/wiki/explain.md)
* [Rule defaults measured in 1.68](../../docs/wiki/rule-defaults-168.md)

### explorer

Writes one offline HTML page that shows the units, classes and routines of a project by area, with links to the source.

```text
drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) [--output <file.html>] [--findings <lint.json>] [--changes-since <rev|YYYY-MM-DD>] [--owners] [--json] [--no-source-links] [--wiki <dir> [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...]]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<project.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--output` | `<file.html>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--findings` | `<lint.json>` | the lint findings file (JSON) shown in the explorer. |  |
| `--changes-since` | `<rev\|YYYY-MM-DD>` | only what changed since this revision or date. |  |
| `--owners` |  | colour the map by the number of people who changed each unit (counts, no names). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--no-source-links` |  | leave the links to the source out. |  |
| `--wiki` | `<dir>` |  |  |
| `--guides` | `<dir>` | with --wiki: also make a page of every Markdown file below this folder, linked both ways with the reference. |  |
| `--link` | `<name>=<folder>[=<url>]` | with --wiki: link the names of another project to its site or wiki in this folder; repeat it for more. |  |
| `--rtl-help` |  | with --wiki: link the units and types of the RTL, VCL and FireDAC to the online help of Embarcadero. |  |
| `--library-db` | `<db>\|none` | with --wiki: the library index that says which unit declares a name; default: the one of the manifest. |  |

Described in [Project Explorer](../../docs/wiki/explorer.md).

### export

Uses export enums with --format delphi-const to dump indexed enum types as Delphi const declarations.

```text
drag-lint export enums --db <file.sqlite> [--format firebird-sql|csv|json|delphi-const] [--output <file>]
drag-lint export obsidian --db <file.sqlite> --output-dir <dir> [--open]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--output-dir` | `<dir>` | folder the result files are written to. |  |
| `--open` |  | open the result in the default application when done. |  |

Described in:

* [Export Enums (Delphi const)](../../docs/wiki/Export-Enums-Delphi-const.md)
* [Export to Obsidian](../../docs/wiki/Export-to-Obsidian.md)

### export-texts

Writes every text a program can show, from forms, field repository and code, into one table that Excel opens, with its place and a key that stays.

```text
drag-lint export-texts (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--repo <repository>] [--output <file.csv>] [--separator comma|semicolon|tab] [--skip-marked] [--language <code>] [--only-open]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project whose own units and forms are read; a .dpr needs no .dproj. |  |
| `--root` | `<folder>` | read every Delphi file below a folder instead of a project. |  |
| `--repo` | `<repository>` | also the texts of this field repository; it is opened read-only. |  |
| `--output` | `<file.csv>` | write to a file (UTF-8 with byte order mark) instead of stdout; a file of the project is refused. |  |
| `--separator` | `comma\|semicolon\|tab` | what stands between the cells; comma without it. |  |
| `--skip-marked` |  | leave out the texts that probably are none for the user. |  |
| `--language` | `<code>` | add the columns translation_, state_ and was_ of this language, with what import-texts kept; needs --project. |  |
| `--only-open` |  | with --language: only the texts that are new, outdated or offered. |  |

Described in [export-texts](../../docs/wiki/export-texts.md).

### extract-interface

Declares an interface from the members of a class the project uses and adds it to the class; --apply through a scratch build and the compile gate.

```text
drag-lint extract-interface --class <name>[,<name>...] (--plan | --apply --project <X.dproj> | --preview-json) --db <db> [--members <a,b>] [--name <IFoo>] [--own-unit <UnitName>] [--reparent-interfaced[=norefcount]] [--retype-consumer <Routine>.<param>] [--no-backup] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--no-compile] [--library-db <db>] [--json|--format json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--class` | `<name>[,<name>...]` | class name (or a comma list) the command works on. |  |
| `--members` | `<a,b>` | comma list of members the refactoring moves. |  |
| `--name` | `<IFoo>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--own-unit` | `<UnitName>` | unit the extracted interface is written to. |  |
| `--reparent-interfaced[=norefcount]` |  |  |  |
| `--retype-consumer` | `<Routine>.<param>` | retype this Routine.param to the extracted interface. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--reparent-interfaced` |  | make the extracted interface the parent of the class. |  |

Described in [Extract an interface from the members used (scratch + compile gate)](../../docs/wiki/extract-interface.md).

### extract-method

Pulls a run of statements out of a routine into a new method.

```text
drag-lint extract-method --in <F> --from-line <L1> --to-line <L2> --name <N> [--db <db>] [--json] [--apply|--preview-json|--no-backup] [--no-compile-gate] [--project <X.dproj> [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project]] - pull a statement run into a new method
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--in` | `<F>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--from-line` | `<L1>` | first line (1-based) of the range to extract. |  |
| `--to-line` | `<L2>` | last line (1-based) of the range to extract. |  |
| `--name` | `<N>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--db` | `<db>` | the index of the project: tells which unit declares a type of the new heading; optional. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |

Described in:

* [extract-method](../../docs/wiki/extract-method.md)
* [extract-method and create-enum-helper through the compile gate by default](../../docs/wiki/fixer-compile-gate.md)

### extract-superclass

Pulls members of a class up into a new base class of the same unit, a new unit or an existing unit, proved by the compile gate.

```text
drag-lint extract-superclass --class <unit.TFoo> --name <TBase> --members <a,b,c> (--plan | --preview-json | --apply --project <X.dproj>) --db <db> [--base-unit <Unit>] [--no-backup] [--no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--json|--format json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--class` | `<unit.TFoo>` | class name (or a comma list) the command works on. |  |
| `--name` | `<TBase>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--members` | `<a,b,c>` | comma list of members the refactoring moves. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--base-unit` | `<Unit>` | unit that receives the extracted base class. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [extract-superclass](../../docs/wiki/extract-superclass.md).

### fb-snapshot

Connects to a Firebird database and captures a snapshot into a sqlite index.

```text
drag-lint fb-snapshot --connection "Database=...;User=...;Password=...;DriverID=FB" --db <sql.sqlite>
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--connection` |  | FireDAC connection string of the Firebird database, e.g. "Database=host:/path.fdb;User_Name=SYSDBA;Password=...;DriverID=FB". |  |
| `--db` | `<sql.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [fb-snapshot](../../docs/wiki/fb-snapshot.md).

### find-callees

Lists the resolved outgoing calls of one routine, plus the library-bound ones.

```text
drag-lint find-callees --qname <Foo.Bar> | --name <bare> [--calls-only] [--all] --db PATH [--db LIBRARY | --library-db LIBRARY] [--json] (resolved outgoing calls of routine X; --name = every routine of that bare name; library-bound callees are marked library)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.Bar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--name` | `<bare>` | the bare routine name (the find-callers spelling); every routine of that name is a target |  |
| `--calls-only` |  | follow call edges only; ignore the type and uses edges. |  |
| `--all` |  | list the GetEnumerator and MoveNext rows of a for-in over an array, a string or a set too. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--library-db` | `LIBRARY` | the library index to bind library-bound callees against at read time (a second --db does the same) |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [find-callees](../../docs/wiki/find-callees.md).

### find-deadcode

Scans the index for code with no references -- candidates to delete.

```text
drag-lint find-deadcode [--kind method|function|...] [--include-private] [--db PATH] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the candidates as JSON (schema drag-lint/find-deadcode/1) instead of the text list. |  |
| `--kind` |  | limit to one symbol kind (class, record, interface, function, procedure, method, property, field, const, type, unit...). |  |
| `--include-private` |  | also private symbols. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in:

* [Find Dead Code](../../docs/wiki/Find-Dead-Code.md)
* [CLI fixes in 1.51.1](../../docs/wiki/v1511-cli-fixes.md)

### find-unit

Finds which indexed unit declares a symbol, and adds that unit to a file's uses clause.

```text
drag-lint find-unit --name <Symbol> --in <file> [--json] [--apply|--no-backup] --db <db> - add the declaring unit to uses
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<Symbol>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--in` | `<file>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--quiet` |  | print nothing but errors. |  |
| `--place` | `library,project,repository` | where a new unit may live: library, project or repository; default: all three are searched. |  |

Described in [find-unit](../../docs/wiki/find-unit.md).

### flow

Shows what can run after a routine, and what starts it, through calls, messages, timers, events, painting, forms, threads and datasets.

```text
drag-lint flow --from <routine> [--to <routine>] [--depth N] [--min-confidence high|medium|low] [--only-project] --db PATH [--json] (what can run after a routine: calls, window messages, timers, event properties, painting, form, thread and dataset events; exit 1 = no way to --to); drag-lint flow --to <routine> --db PATH [--json] (what starts a routine, backward to the timer, event or message); drag-lint flow --deadlocks --db PATH [--json] (where threads can wait for each other for ever)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--from` | `<routine>` | the routine to start at, or a component or event: TfrmMain.Timer1. |  |
| `--to` | `<routine>` | print only the shortest way to this routine; without --from: what starts it. |  |
| `--depth` | `N` | steps to follow; default 6, with --to 20. |  |
| `--min-confidence` | `high\|medium\|low` | lowest confidence to list; medium leaves out the candidates. Default low. A target only known at run time is always listed. |  |
| `--only-project` |  | leave out library calls and messages without a handler in the project. |  |
| `--deadlocks` |  | list where threads of the project can wait for each other for ever: proved with both ways, possible with what is missing. Takes only --json and --db. |  |
| `--db` | `PATH` | the index database to read. |  |
| `--json` |  | print the result as JSON (schema flow/1; with --deadlocks deadlocks/1). |  |

Described in [flow](../../docs/wiki/flow.md).

### font-replace

Replaces one font by another in all forms and code of a project, with a preview of every place, backups, and all files or none.

```text
drag-lint font-replace (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) --from "<font>" [--from "<font>"]... --to "<font>" [--size-map "<old=new,...>"] [--include-alike] [--select <file>] [--db <index>] [--library-db <index>] [--fail-on-new-visual] [--apply [--backup-dir <folder>]] [--json | --preview-json | --html] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project whose own units and forms are changed; a .dpr needs no .dproj. |  |
| `--root` | `<folder>` | every Delphi file below a folder instead of a project. |  |
| `--from` | `"<font>"` | the font to replace, spelled as in the sources; may be given several times: one plan for all of them. |  |
| `--to` | `"<font>"` | the new font, at most 31 characters. |  |
| `--size-map` | `"<old=new,...>"` | also change sizes, in points; without it every place keeps its size. |  |
| `--include-alike` |  | also replace spellings of the old font that differ in case or spaces only. |  |
| `--select` | `<file>` | change exactly the places whose ids are in the file; it needs the "# plan" line of the preview. |  |
| `--db` | `<index>` | the index of the project, for the check whether texts still fit; without it the index of --project is used when there is one. |  |
| `--library-db` | `<index>` | the library index that tells what the control classes are; default: the one of the settings. |  |
| `--fail-on-new-visual` |  | write nothing and exit 2 when the new font cuts a text that fits now, or when that cannot be checked. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--backup-dir` | `<folder>` | with --apply: keep the backups below this folder and not beside the files. |  |
| `--json` |  | print the plan as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--preview-json` |  | print the changed lines as a refactor-preview/1 document. |  |
| `--html` |  | write one page with a check box per place. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |

Described in [font-replace](../../docs/wiki/font-replace.md).

### font-report

Lists the fonts a project sets in its forms and code, with units, places, sizes and the height of their letters, as text, JSON or a page you can click through.

```text
drag-lint font-report (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--places] [--json | --html] [--output <file>] [--allowed-fonts <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project whose own units and forms are read; a .dpr needs no .dproj. |  |
| `--root` | `<folder>` | read every Delphi file below a folder instead of a project. |  |
| `--places` |  | text output: one line per place with path, line, component, size and style. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--html` |  | write one page: fonts, their units and their places, with links to the source. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |
| `--allowed-fonts` | `<file>` | also write the fonts that do not come with every Windows as the setting allowed_fonts; a file that is there is not changed. |  |

Described in [font-report](../../docs/wiki/font-report.md).

### form-check

Checks how the forms of a project look without starting them, and shows every finding as a numbered frame in a picture of the form.

```text
drag-lint form-check (<form.dfm|unit.pas> | --project <x.dproj> | --db <file.sqlite>) [--form <name>] [--library-db <file.sqlite|none>] [--font-change "<Old[:size]=New[:size]>"] [--scale <percent>] [--text-growth <percent>] [--language <code>] [--font-as "<Old=New>"] [--target-compiler <ver|auto>] [--html <file>] [--pages <folder>] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | check all forms of this project. |  |
| `--db` | `<file.sqlite>` | the index of the project, named directly. |  |
| `--form` | `<name>` | only the form with this name or unit name. |  |
| `--library-db` | `<file.sqlite\|none>` | the index of the component libraries; none = work without one. |  |
| `--html` | `<file>` | write one page with a picture of each form. |  |
| `--pages` | `<folder>` | write a page of its own for every form, also without findings; the JSON names it. |  |
| `--font-change` | `<Old[:size]=New[:size]>` | what if: another font, with a size for both or for none; nothing is written. |  |
| `--scale` | `<percent>` | what if: another screen scaling, 50 to 500. |  |
| `--text-growth` | `<percent>` | what if: longer texts, as in a translation, 1 to 300. |  |
| `--language` | `<code>` | what if: the captions in this language, as import-texts keeps them; needs --project. |  |
| `--font-as` | `<Old=New>` | an installed font that stands in for one that is not on this PC; several with a semicolon between them. |  |
| `--target-compiler` | `<ver\|auto>` | the Delphi that loads the forms; Delphi 5 multiplies a form whose TextHeight does not fit its font. |  |
| `--json` |  | print the findings as JSON, with the rectangle of each control. |  |

Described in [Form Check](../../docs/wiki/form-check.md).

### form-colours

Turns fixed colours that are the colour of Windows for their role into its name, in forms and code, with a preview and an undo.

```text
drag-lint form-colours (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--code] [--all] [--apply | --undo] [--json | --preview-json] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | the project whose forms are looked at; its index must exist. |  |
| `--db` | `<file.sqlite>` | the index itself, instead of --project. |  |
| `--library-db` | `<file.sqlite>` | the index of the component libraries, or none; without it the one of the settings is used, and without any the standard controls are known by name. |  |
| `--form` | `<x.dfm[;y.dfm]>` | only these forms, by path or by file name, with a semicolon between them. |  |
| `--code` |  | look at statements in the units of the forms too; a form and its code change together. |  |
| `--all` |  | list every fixed colour that stays, with its reason. |  |
| `--apply` |  | write the change; without it the command is a preview and touches nothing. |  |
| `--undo` |  | give the files of the last --apply their old bytes; refused when one was changed since. |  |
| `--json` |  | print the plan as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--preview-json` |  | print the changed lines as a refactor-preview/1 document. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |

Described in [form-colours](../../docs/wiki/form-colours.md).

### form-realign

Gives cut texts, labels under a field and controls cut off by their panel the room they need: moves controls and enlarges the frame, with preview and undo.

```text
drag-lint form-realign (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--max-client-width <px>] [--max-client-height <px>] [--target-compiler <ver|auto>] [--apply | --undo] [--json | --preview-json | --html] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | the project whose forms are looked at; its index must exist. |  |
| `--db` | `<file.sqlite>` | the index itself, instead of --project. |  |
| `--library-db` | `<file.sqlite>` | the index of the component libraries, or none; without it the one of the settings is used. |  |
| `--form` | `<x.dfm[;y.dfm]>` | only these forms, by path or by file name, with a semicolon between them. |  |
| `--max-client-width` | `<px>` | let ClientWidth of a form grow up to this; without it a form keeps its width. |  |
| `--max-client-height` | `<px>` | let ClientHeight of a form grow up to this; without it a form keeps its height. |  |
| `--target-compiler` | `<ver\|auto>` | the Delphi that loads the forms; a form that Delphi 5 multiplies gets Scaled = False. |  |
| `--apply` |  | write the change; without it the command is a preview and touches nothing. |  |
| `--undo` |  | give the forms of the last --apply their old bytes; refused when one was changed since. |  |
| `--json` |  | print the plan as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--preview-json` |  | print the changed lines as a refactor-preview/1 document. |  |
| `--html` |  | draw each form before and after on one page. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |

Described in [form-realign](../../docs/wiki/form-realign.md).

### form-remove-container

Takes a panel or a group box off a form and leaves its controls where they stand on the screen, with a preview and an undo.

```text
drag-lint form-remove-container (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm>] [--name <Panel>] [--apply [--no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] | --undo] [--json | --preview-json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | the project whose forms are looked at; its index must exist. --apply builds it before and after. |  |
| `--db` | `<file.sqlite>` | the index itself, instead of --project. |  |
| `--library-db` | `<file.sqlite>` | the index of the component libraries, or none; without it the one of the settings is used. |  |
| `--form` | `<x.dfm>` | only this form, by path or by file name. |  |
| `--name` | `<Panel>` | only this container, by its name. |  |
| `--apply` |  | write the change; without it the command is a preview and touches nothing. |  |
| `--undo` |  | give the two files of the last --apply their old bytes; refused when one was changed since. |  |
| `--no-compile-gate` |  | write without building the project before and after. |  |
| `--platform` | `<p>` | the platform to build for; without it the one of the project. |  |
| `--rsvars` | `<bat>` | the rsvars.bat of the Delphi version that builds. |  |
| `--build-timeout` | `<s>` | stop a build after this many seconds; 0 = no limit. |  |
| `--json` |  | print the plan as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--preview-json` |  | print the changed lines of both files as a refactor-preview/1 document. |  |

Described in [form-remove-container](../../docs/wiki/form-remove-container.md).

### format

Runs YADF formatting across a project's files, with indexing involved as part of the same action.

```text
drag-lint format <file> [--yadf-path PATH] [--dry-run] [--diff] (rewrites the file IN PLACE via YADF; --dry-run resolves + version-checks and writes nothing, --diff formats a copy and prints the diff. Pascal source only (.pas, .dpr, .dpk, .inc, .pp, .lpr): any other file, a form file too, is refused with exit 2. Refuses YADF older than 1.0.6.6 (exit 4) and restores the file if formatting changes what the unit declares (exit 5). Exit 0 also when YADF declines the file (its content guard leaves it unchanged; prints "Declined: <file>", not a failure))
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<path>` | the file, when no path is given as the first argument. |  |
| `--yadf-path` | `PATH` | path of the YADF formatter used for the formatting. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--diff` |  | print a diff of the changes instead of writing them. |  |

Described in:

* [Format Whole Project with YADF](../../docs/wiki/Format-Whole-Project-with-YADF.md)
* [Format with YADF](../../docs/wiki/Format-with-YADF.md)

### format-method

Formats one method of a unit and leaves every other byte of the file as it was, with a preview and an undo.

```text
drag-lint format-method --in <U.pas> (--line <n> | --qname <TClass.Method> | --range <a-b>) [--ini <yadf.ini> | --no-ini] [--file-name <U.pas>] [--formatter <YADF2.exe>] [--apply] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<U.pas>` | the unit; the file on disk is read, so save it first. |  |
| `--line` | `<n>` | a line inside the method. |  |
| `--qname` | `<TClass.Method>` | the method by name, without the unit; a routine without a class by its name alone. |  |
| `--range` | `<a>-<b>` | lines of one method; the whole method is formatted. |  |
| `--file-name` | `<U.pas>` | where the unit belongs when --in is a copy; the yadf.ini is looked for there. |  |
| `--ini` | `<yadf.ini>` | use these settings. |  |
| `--no-ini` |  | use the settings that come with drag-lint, not a yadf.ini or a YADF profile of yours. |  |
| `--formatter` | `<YADF2.exe>` | another copy of the method formatter; the normal one lies in the folder yadf2 beside drag-lint.exe. |  |
| `--apply` |  | write the method; without it the command is a preview and touches nothing. |  |
| `--json` |  | print the answer as JSON: result, reason, message, the lines, before and after. |  |

Described in [format-method](../../docs/wiki/format-method.md).

### forms-csv

A CSV of a project's forms, one row per form, telling a tester how to reach each one from the main form.

```text
drag-lint forms-csv --project <X.dproj> --db <file.sqlite> [--output <f.csv>] [--root <TfrmMAIN>] [--unproved <f.csv>] (tester CSV, one row per form: menu/ribbon/tab path, control, handler, modal, confidence, launch proof PROVED/UNPROVED with path or reason; --unproved writes the UNPROVED list)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--output` | `<f.csv>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--root` | `<TfrmMAIN>` | folder scanned for the project files; default: the current folder. |  |
| `--unproved` | `<f.csv>` | CSV file listing the forms or findings that stayed unproved. |  |

Described in [Forms for testers (CSV)](../../docs/wiki/Generate-Test-Helper-CSV.md).

### gain

Sums the per-user usage log: tokens returned versus source bytes avoided, per verb and per day.

```text
drag-lint gain [--since yyyy-mm-dd] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--since` | `yyyy-mm-dd` | only entries from this date (yyyy-mm-dd) on. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Gain (counted savings)](../../docs/wiki/Gain-usage-log.md).

### generate-docs

Uses generate-docs to produce a doc-comment stub for one qualified symbol.

```text
drag-lint generate-docs --qname <Foo.TBar.Baz> [--format xmldoc|pasdoc] [--db PATH]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.TBar.Baz>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [Doc Comment Stub (symbol)](../../docs/wiki/Doc-Comment-Stub-symbol.md).

### generate-test

Uses generate-test to produce a unit-test skeleton for one qualified symbol.

```text
drag-lint generate-test --qname <Foo.TBar.Baz> [--framework dunitx|dunit] [--db PATH]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.TBar.Baz>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--framework` |  | test framework of the generated tests: dunitx or dunit. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [Unit Test Stub (symbol)](../../docs/wiki/Unit-Test-Stub-symbol.md).

### ghost-check

Compiles a project with one or more units' content temporarily replaced by their unsaved editor buffers, then restores the original files unchanged.

```text
drag-lint ghost-check <dproj> ( --unit <real.pas> --buffer <buf> | --overlays <manifest> ) [--platform win32|win64] [--in-place] [--format json|text]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--unit` | `<real.pas>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--buffer` | `<buf>` | file holding the current (unsaved) editor text; the on-disk file is used for everything else. |  |
| `--overlays` | `<manifest>` | manifest of the overlay files. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--in-place` |  | rewrite the file in place. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [ghost-check](../../docs/wiki/ghost-check.md).

### ghost-recover

Scans a project's hidden D-RAG folder for recovery journals left behind when a ghost-check overlay was interrupted by a crash.

```text
drag-lint ghost-recover <dproj> (restore any file left overlaid by an INTERRUPTED ghost-check --in-place)
```

Described in [ghost-recover](../../docs/wiki/ghost-recover.md).

### glyph-vacuum

Measure every streamed glyph or picture under a tree before writing a glyph rule.

```text
drag-lint glyph-vacuum --root DIR [--root DIR ...] --output DIR [--append] [--db PATH ...] (measure every streamed graphic under the roots before writing a glyph rule: walks .dfm/.fmx, decodes each Picture.Data/Glyph.Data blob (wrapper class, format, width/height/bpp/palette), pairs it with its count property (NumGlyphs and kin), writes instances.tsv + classes.tsv + skipped.tsv + images\ + gallery.html into --output; --append merges into an existing --output; --db only qualifies class_unit / declared count default / runtime_refs)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--root` | `DIR` | folder scanned for the project files; default: the current folder. |  |
| `--output` | `DIR` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--append` |  | append to the file instead of replacing it. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [glyph-vacuum](../../docs/wiki/glyph-vacuum.md).

### graph

Exports the graph as DOT, Mermaid, JSON, HTML (or interactive), graphify, GraphML, Cypher for Neo4j / FalkorDB, or an Obsidian vault.

```text
drag-lint graph --db <file.sqlite> [--format dot|mermaid|json|html|graphml|graphify|cypher|obsidian] [--name <root-substr>] [--output <file>] [--render <folder>] [--level unit|symbol] [--root <dir>] [--members] [--with-report] [--with-docs <dir|file|glob>] [--communities] [--interactive] [--node-limit N] [--community <id>] [--symbol-budget <KB>] [--rationale on|none] [--rationale-max <n>] [--no-rationale-mask]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--name` | `<root-substr>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--level` | `unit\|symbol` |  |  |
| `--root` | `<dir>` |  |  |
| `--members` |  |  |  |
| `--with-report` |  |  |  |
| `--with-docs` | `<dir\|file\|glob>` |  |  |
| `--communities` |  |  |  |
| `--interactive` |  |  |  |
| `--node-limit` | `N` |  |  |
| `--community` | `<id>` |  |  |
| `--symbol-budget` | `<KB>` |  |  |
| `--rationale` | `on\|none` |  |  |
| `--rationale-max` | `<n>` |  |  |
| `--no-rationale-mask` |  |  |  |
| `--render` | `<folder>` | folder the rendered graph (SVG and the dot source) is written to; needs Graphviz. |  |

Described in [Export Graph (DOT)](../../docs/wiki/Export-Graph-DOT.md).

### happens-before

Answers whether one event (a write, a read, a call, a source line, an Application.Run) has happened before another on every execution: YES, NO or MAY.

```text
drag-lint happens-before (--a <event> --b <event> | --preset <name>) --db <db> [--json] [--max-routines N] [--max-seconds S]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--a` | `<event>` | the first event of the ordering question. |  |
| `--b` | `<event>` | the second event of the ordering question. |  |
| `--preset` | `<name>` | named preset of the question. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--max-routines` | `N` | analyse no more than N routines. |  |
| `--max-seconds` | `S` | stop the analysis after S seconds and report what was found so far. |  |

Described in [happens-before](../../docs/wiki/happens-before.md).

### helpers-of

Lists record/class helper edges targeting a given type, anywhere in the index.

```text
drag-lint helpers-of <T> [--json] --db <db> - list record/class helper edges targeting type T anywhere in the index
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<TypeName>` | the type, when it is not given as the first argument. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [helpers-of](../../docs/wiki/helpers-of.md).

### hover

Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line.

```text
drag-lint hover --qname <Foo.Bar> --project <X.dproj> --format md|json   (indexes that compile the unit differently: a Conditional code differs: line, then each build's notes under its project label; json project_notes, conditional_divergence)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.Bar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--line` | `N` | line number (1-based) of the position the command works on. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |

Described in:

* [Conditional-define-aware indexing](../../docs/wiki/conditional-index.md)
* [Hover at Cursor](../../docs/wiki/Hover-at-Cursor.md)

### ide-release

Asks a running drag-lint Delphi IDE plugin not to respawn its drag-lint.exe child processes for a while -- and to drop the running one on its next request.

```text
drag-lint ide-release [--seconds N] [--owner NAME] [--resume [--all]] [--status] [--json] (writes a hold sentinel: a running Delphi IDE plugin will not respawn drag-lint.exe while it lasts and stops its LSP child on the next request that wants it, so the engine binary can be rebuilt while the IDE stays open; default 120s, --resume clears it early. --owner NAME makes the hold that owner's: --resume --owner NAME ends only it, other owners' holds stay (a bare --resume ends only the unowned hold; --resume --all ends every hold). Frees nothing by itself -- drag-lint shutdown --all --wait 30 stops the engines that run. The plugin job queue also DEFERS its heavy jobs for the duration rather than starting them)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--seconds` | `N` | how long, in seconds, the setting holds. |  |
| `--owner` | `NAME` | name the suspension is held for. |  |
| `--resume` |  | resume the earlier suspension of the IDE plugin's index runs. |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--status` |  | print the current state and exit. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [ide-release](../../docs/wiki/ide-release.md).

### impact

Reports what would be affected if a chosen symbol changes -- the set of code to retest.

```text
drag-lint impact --qname <Foo.Bar> [--db <file.sqlite> | --all-projects [--platform win32|win64] [--config <manifest>]] [--depth N] [--format text|json] [--dl-only]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--qname` | `<Foo.Bar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--format` |  |  |  |
| `--all-projects` |  |  |  |
| `--group` | `<name\|x.groupproj\|all>` | the levels of callers over a group of projects: a group of the manifest, a .groupproj, or all project sections; a routine that two indexes hold counts once. |  |
| `--platform` | `win32\|win64` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` | `<manifest>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |

Described in [Impact / Blast Radius (symbol)](../../docs/wiki/Impact-Blast-Radius-symbol.md).

### implementors

Who implements an interface, which method answers each interface method in each class, and who calls or uses an interface member.

```text
drag-lint implementors --target <IFoo|IFoo.Bar|TFoo|TFoo.Bar> --db <file.sqlite> [--library-db <lib.sqlite>] [--uses] [--max-sites N] [--include-library] [--format text|json|dot|mermaid] [--json] [--output <file>] [--render <folder>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--target` | `<IFoo\|IFoo.Bar\|TFoo\|TFoo.Bar>` | the symbol, type or unit the command asks about. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--library-db` | `<lib.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--uses` |  | follow uses-clause edges as well. |  |
| `--max-sites` | `N` | look at no more than N call sites per symbol. |  |
| `--include-library` |  | also look in the library index. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--render` | `<folder>` | folder the rendered graph (SVG and the dot source) is written to; needs Graphviz. |  |

Described in [Interface Implementors Report](../../docs/wiki/interface-implementors.md).

### import-log

Parses an external dcc or msbuild build log and folds its errors and warnings into drag-lint's stored findings.

```text
drag-lint import-log <logfile> --db <file.sqlite> (parse dcc/msbuild log)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [Import Build Log](../../docs/wiki/Import-Build-Log.md).

### import-tests

Reads a DUnitX / NUnit / JUnit result file, matches the tests to the index, and lists failed, slowest and never-run tests.

```text
drag-lint import-tests --in <results.xml> [--in <results.xml> ...] --db <db> [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<results.xml>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [test-results](../../docs/wiki/test-results.md).

### import-texts

Reads a translated table back, checks each row and keeps the good translations in one text file for each language.

```text
drag-lint import-texts --project <x.dproj|x.dpr|x.dpk> --language <code> (--from <table.csv> | --undo) [--repo <repository>] [--output <file.csv>] [--clear-empty] [--remove-gone] [--apply]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr\|x.dpk>` | the project; the translations are kept beside it. |  |
| `--language` | `<code>` | the language, like de or pt-BR. |  |
| `--from` | `<table.csv>` | the table, saved as CSV UTF-8 or Unicode text. |  |
| `--repo` | `<repository>` | the field repository the table was made with; read-only. |  |
| `--output` | `<file.csv>` | also write refused rows and warnings into a table. |  |
| `--clear-empty` |  | an empty translation deletes the kept one. |  |
| `--remove-gone` |  | delete translations whose text is no longer in the program. |  |
| `--undo` |  | take the last import back. |  |
| `--apply` |  | write; without it a preview. |  |

Described in [import-texts](../../docs/wiki/import-texts.md).

### index

Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line.

```text
drag-lint index --project <X.dproj> [--library-db <lib.sqlite>]   (Done line ends copies=<n>|off|n/a: library units the project's defines compile differently, copied per settings.conditionalCopies auto|on|off; auto = only when the project resolves against a library: libraryResolve or --library-db)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` |  |  |
| `--watch` |  |  |  |
| `--interval` | `N` |  |  |
| `--library-db` | `<lib.sqlite>` | consult another index for calls THIS one cannot resolve. A path that is no file (a folder, a missing file) is refused, exit 2; none = no library. |  |
| `--wait-library` | `<min>` |  |  |
| `--require-library` |  |  |  |
| `--stall-exit-min` | `<min>` |  |  |
| `--target-compiler` | `<ver\|auto>` | Delphi version the sources are parsed for (for example 37.0) or auto to read it from the project; decides {$IFDEF VER..} branches. |  |
| `--max-file-kb` | `N` |  |  |
| `--no-use-ignore` |  |  |  |
| `--no-sql-ms` |  |  |  |
| `--deep` |  |  |  |
| `--shallow` |  |  |  |
| `--exclude` |  |  |  |
| `--exclude-under` |  |  |  |
| `--include-only` |  |  |  |
| `--force32` |  | check the size of the index as the 32-bit engine does: a warning on stderr when it is over the limit. |  |
| `--size-guard-mb` | `<N>` | the size in MB from which that warning comes. |  |
| `--codepage` | `<number\|system>` | the code page of source files without a byte order mark that are no UTF-8, for this run; default: what the project declares, else 1252. |  |
| `--jobs` | `<n>` | number of parallel jobs. |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--scan-libraries-win` |  | scan the Win32 and Win64 library and browsing paths of the install. |  |
| `--scan-libraries-all` |  | scan all library and browsing paths of every installed platform. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--define` | `<NAME[=n]>` | a conditional symbol the sources of a folder are read with; repeatable. Not with --project or --all. |  |
| `--resolve-only` |  | run only the resolve pass over the files already parsed; no parsing. |  |
| `--project` | `<file.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--build-config` | `<Release\|Debug\|name>` | build configuration (Debug, Release or a custom name) whose defines and paths are used when the project is parsed; default: the project's active one. |  |
| `--dir` | `<path>` | the same as the path without a flag: the folder or file to index. |  |
| `--all` |  | every section of the manifest instead of one project. |  |
| `--only` | `<Sec1,Sec2>` | with --all: only the named sections. |  |
| `--config` | `<path>` | the manifest to use instead of the one beside the exe. |  |
| `--platform` | `<win32\|win64>` | with --all: only the sections of this platform. |  |
| `--recompile` |  | update the index in place; the default. |  |
| `--rebuild` |  | empty the index of its sources first, then read every file again. |  |
| `--force-reparse` |  | parse every file again, also the unchanged ones. |  |
| `--dry-run` |  | list the files and the build configuration; write nothing. |  |
| `--rule-cache-warm` | `<background\|wait\|off>` | how the cache of the lint rules is filled after a project index; default: wait. |  |
| `--workers` | `<N>` | how many processes parse; default: from the number of processors. |  |
| `--use-ignore` |  | honour .gitignore and .hgignore; the default. |  |
| `--prune` |  | with one file: also remove the files that are gone. |  |
| `--no-prune` |  | remove nothing; report what would be removed. |  |
| `--fresh` |  | with --all: build each library index beside the live one and swap it in when it is complete. |  |
| `--fresh-into` | `<file>` | what a child of --fresh runs with: the file it builds; not for typing. |  |
| `--sequential` |  | with --fresh: one library after the other. |  |
| `--no-keep` |  | with --fresh: delete the replaced index. |  |
| `--progress-sec` | `<n>` | with --fresh: seconds between two progress lines. |  |

Described in:

* [Conditional-define-aware indexing](../../docs/wiki/conditional-index.md)
* [Format Whole Project with YADF](../../docs/wiki/Format-Whole-Project-with-YADF.md)
* [Include-file indexing and IF evaluation](../../docs/wiki/inc-indexing.md)
* [index](../../docs/wiki/index.md)
* [Index a project against its active build config](../../docs/wiki/index-build-config.md)
* [Conditional symbols of a library index (--define)](../../docs/wiki/index-defines.md)
* [What an index run could not read](../../docs/wiki/index-not-readable.md)
* [Index on several extraction threads](../../docs/wiki/index-workers.md)
* [Rebuild platform libraries from scratch (index --all --fresh)](../../docs/wiki/Maintenance.md)
* [Programs without a .dproj: .cfg and .dof](../../docs/wiki/Old-program-options.md)
* [Rebuild Index for This Project](../../docs/wiki/Rebuild-Index-for-This-Project.md)
* [Rescan this unit](../../docs/wiki/Rescan-this-unit.md)
* [Source files in another code page](../../docs/wiki/source-code-page.md)
* [Library path of the project's Delphi](../../docs/wiki/target-bds-library-path.md)
* [Target compiler (--target-compiler)](../../docs/wiki/target-compiler.md)
* [CLI fixes in 1.51.1](../../docs/wiki/v1511-cli-fixes.md)
* [References for declaration positions](../../docs/wiki/index-declaration-refs.md)
* [Library bindings for bare reads, paren-less calls and function-result receivers](../../docs/wiki/library-first-resolve.md)
* [Resolver fixes in 1.52](../../docs/wiki/library-first-resolve.md)
* [Per-rule time budget in the rule frame (rule-skipped-budget)](../../docs/wiki/rule-time-budget.md)
* [Stable symbol ids on an incremental index](../../docs/wiki/symbol-id-reuse.md)

### info

The plugin's status window -- versions, connection health, and which indexes are actually in use.

```text
drag-lint info [--json] [--db <file.sqlite>]... [--code-pages] (engine self-info: product/extractor/resolver versions, build date, MIT, tree-sitter + capabilities; read-only; the text form prints extractor:, resolver: and grammar dlls: (size:sha256-16 per DLL) lines as --json does -- 1.51.0 printed only the ABI line; code-pages= counts the files of an index that are neither ASCII nor UTF-8, --code-pages lists them with their page and what decided it)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--code-pages` |  | list the files that are neither ASCII nor UTF-8 with their code page and what decided it. |  |
| `--format` | `json` | the same as --json. |  |

Described in:

* [About and Status](../../docs/wiki/About-and-Status.md)
* [info](../../docs/wiki/info.md)
* [Source files in another code page](../../docs/wiki/source-code-page.md)
* [CLI fixes in 1.51.1](../../docs/wiki/v1511-cli-fixes.md)

### init

Registers a project in the manifest, indexes it, finds its index and wires Claude Code, VS Code and Cursor to serve it, in one command.

```text
drag-lint init --project <file.dproj> [--dry-run] [--home-dir <dir>] [--appdata-dir <dir>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<file.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--home-dir` |  | the user home folder holding the drag-lint files. |  |
| `--appdata-dir` |  | the application data folder used for state files. |  |

Described in [init: one command from a project to a wired AI client](../../docs/wiki/init-verb.md).

### lazy-init

Names what an initialization section does; --apply moves its body verbatim into a run-once routine, through a scratch build and the compile gate.

```text
drag-lint lazy-init (--unit <name> | --all) (--plan | --apply --project <X.dproj> | --preview-json) --db <db> [--name <routine>] [--defer] [--no-backup] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--no-compile] [--library-db <db>] [--json|--format json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--unit` | `<name>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--name` | `<routine>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--defer` |  | create the instance on first use. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Prepare heavy initialization for lazy loading (first phase)](../../docs/wiki/lazy-init.md).

### library-drift

Flags registered library roots that have source on disk but nothing in the index.

```text
drag-lint library-drift [--platform <p>] [--config <path>] [--json] - registry library roots that have source on disk but none in the index (exit 2 if drift; roots the section exclude prunes are listed as excluded, not counted)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` | `<path>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Library Drift Check](../../docs/wiki/Library-Drift-Check.md).

### link-orm

Links a project's code index to a SQL index so ORM-style relationships between Delphi symbols and SQL objects can be resolved across both.

```text
drag-lint link-orm --db <projDb.sqlite> --db <sqlDb.sqlite>
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<projDb.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [link-orm](../../docs/wiki/link-orm.md).

### lint

every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan.

```text
drag-lint lint <path> [--profile <name>] [--target-compiler <ver|auto>] [--rule <id>[,<id>...]|help] [--disable id1,id2] [--rules-dir <dir>] [--json] [--labels] [--no-preprocess] [--library-db <lib.sqlite>] [--build-config <name>] [--no-budget] [--dl-only]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |
| `--target-compiler` | `<ver\|auto>` | Delphi version the sources are parsed for (for example 37.0) or auto to read it from the project; decides {$IFDEF VER..} branches. |  |
| `--rule` | `<id>` | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--disable` |  | comma list of rule ids switched off for this run. |  |
| `--rules-dir` | `<dir>` | folder holding the rule definition files; default: rules\ next to the exe. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--labels` |  | print the finding's rule label (the short text) in front of each message. |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--library-db` | `<lib.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--build-config` | `<name>` | build configuration (Debug, Release or a custom name) whose defines and paths are used when the project is parsed; default: the project's active one. |  |
| `--no-budget` |  | no time or size budget: the run takes as long as it needs. |  |
| `--db` | `<index.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--output` | `<file>` |  |  |
| `--project-rules` |  |  |  |
| `--stand-in-for` | `<realpath>` |  |  |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--diff` |  | with --fix: print the certain edits as a unified diff plus the possible rows (reason and the command that carries its own proof); nothing is written. |  |
| `--in` | `<f.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--fix` |  | apply the fixes the rule can compute itself (a mechanical, safe rewrite); findings without a fix are only reported. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--compile-gate` |  | run the compile gate after the edit even where the verb skips it by default. |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--fix-line` | `<L>` | line number of the finding to fix or allow (with --fix-rule). |  |
| `--fix-rule` | `<id>` | the id of the rule whose finding is fixed or allowed (with --fix-line). |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--col` | `<c>` | column number (1-based) of the position the command works on. |  |
| `--name` | `<ident>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--enable` | `<rule>` | comma list of rule ids switched on for this run (also rules that are off by default). |  |
| `--config` | `<file>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--repo` | `<file.dlrepo>` | the field repository file (the SQLite repository of captions, descriptions and table facts) the command reads or writes. |  |
| `--notices-file` |  | write the run notices (rule-skipped-budget, lint-edges, stale-index, unreadable-files, ...) as a JSON array of rows with kind notice, even when empty; the --json array and the SARIF results hold findings only |  |
| `--notices-in-findings` |  | the 2.3 shape: the notice rows go back into the --json findings array (will be removed in a later release) |  |
| `--no-reindex` |  | lint the index as it is: no incremental index first (frozen copies, measurements); the notice and the stale note stay |  |
| `--reindex-limit` |  | whole seconds the refresh may take, 0 = no limit; default 600, and no limit when every file is read again; what is read stays |  |
| `--verify-edits` |  | compile-check each edit and roll back one that breaks the build. |  |
| `--verify-strict` |  | treat any compiler warning of the edited unit as a failure of the edit. |  |
| `--delphi-lsp-config` | `<file>` | a .delphilsp.json file passed to DelphiLSP instead of the one found next to the project. |  |
| `--max-dependants` | `<n>` | refuse the edit when more than this many units depend on the symbol; default: the verb's own. |  |
| `--timeout-ms` | `<n>` | milliseconds the command waits for DelphiLSP before it gives up on that question; default: the verb's own. |  |
| `--delphi-lsp` | `<exe>` | full path of the DelphiLSP.exe to use; default: found in the RAD Studio bin folder. |  |
| `--delphi-lsp-bits` | `32\|64` | use the 32 or 64 bit DelphiLSP of the install; default: the bitness of drag-lint itself. |  |
| `--trace` | `<file>` | write a detailed trace of the run to this file, for a bug report. |  |

Described in:

* [Fix tiers: certain, possible, suggestion](../../docs/wiki/autofix-tiers.md)
* [Autofix for fixable rules](../../docs/wiki/autofix-wave.md)
* [Bug-shape rules: comparisons and calculations that cannot mean what they say](../../docs/wiki/bug-shape-rules.md)
* [Copy Diagnostics (Current File)](../../docs/wiki/Copy-Diagnostics-Current-File.md)
* [Cycle edge written in an include (lint rule)](../../docs/wiki/cycle-edge-in-include.md)
* [Data-shape rules: records, dictionary keys, guards and exceptions](../../docs/wiki/data-shape-rules.md)
* [Spring4D AST rules: resolve in loop, service locator, swallowed errors](../../docs/wiki/di-container-rules.md)
* [Spring4D container rules: resolve, registration, captive and build order](../../docs/wiki/di-container-rules.md)
* [Field repository: generated calc fields](../../docs/wiki/field-repository-calc-gen.md)
* [Fix all in unit](../../docs/wiki/Fix-all-in-unit.md)
* [Fix all reliability (1.31.3)](../../docs/wiki/Fix-all-reliability.md)
* [Fix it](../../docs/wiki/Fix-it.md)
* [lint](../../docs/wiki/lint.md)
* [Lint Buffer (Unsaved)](../../docs/wiki/Lint-Buffer-Unsaved.md)
* [Lint --fix through the compile gate](../../docs/wiki/lint-fix-compile-gate.md)
* [Lint rules new in 1.66](../../docs/wiki/lint-rules-166.md)
* [Lint rules new in 1.67](../../docs/wiki/lint-rules-167.md)
* [Lint rules for error codes, call order and lost objects](../../docs/wiki/lint-rules-210.md)
* [Lint rules added in 2.3: regex range, epsilon, Format, credential, cursor](../../docs/wiki/lint-rules-230.md)
* [Lock misuse rules](../../docs/wiki/lock-misuse-rules.md)
* [Misread-code rules: code that does not do what it seems to do](../../docs/wiki/misread-code-rules.md)
* [Rename across every project that compiles a shared unit](../../docs/wiki/Multi-Project-Rename.md)
* [Remove redundant casts (compile-gated)](../../docs/wiki/redundant-cast-fix.md)
* [Simplification and platform-call rules](../../docs/wiki/simplification-rules.md)
* [Smell rules: replace temp with query, primitive obsession, derived variable](../../docs/wiki/smell-rules-g60-and-halstead.md)
* [Lint rule: SQL built with Format (sql-injection-format)](../../docs/wiki/sonar-security-rules.md)
* [Lint rules on SQL joins, keys and Firebird procedures](../../docs/wiki/sql-schema-rules.md)
* [Lint rules on SQL text: NULL, INSERT, joined words, LIKE wildcard](../../docs/wiki/sql-text-rules.md)
* [Target compiler (--target-compiler)](../../docs/wiki/target-compiler.md)
* [Text, message and nil-test rules: calls and tests that do nothing](../../docs/wiki/text-and-nil-rules.md)
* [Threads nobody waits for](../../docs/wiki/thread-not-waited-for.md)
* [Thread safety rules](../../docs/wiki/thread-safety-rules.md)
* [type-name-prefix: expected letter from the ancestor chain](../../docs/wiki/Type-Name-Prefix-Origin.md)
* [Lint rule: typed text between quotes of an SQL text (typed-text-in-sql-literal)](../../docs/wiki/typed-text-in-sql.md)
* [Missing unit in uses (unit-missing-from-uses)](../../docs/wiki/unit-missing-from-uses.md)
* [unwith](../../docs/wiki/unwith.md)
* [Application-level lint rules](../../docs/wiki/application-level-rules.md)
* [Component-authoring lint rules](../../docs/wiki/component-authoring-rules.md)
* [Form and unit consistency rules](../../docs/wiki/form-unit-consistency-rules.md)
* [Form-file data-binding rules](../../docs/wiki/v151-dfm-binding-rules.md)
* [Dataset and transaction lint rules](../../docs/wiki/dataset-rules-v151.md)
* [Exception and inherited lint rules](../../docs/wiki/exception-and-inherited-rules.md)
* [RTL collection and environment lint rules](../../docs/wiki/v151-rtl-collection-rules.md)
* [RTL string and path lint rules](../../docs/wiki/v151-rtlstr-rules.md)
* [Style, loop and ordering rules](../../docs/wiki/v151-style-loop-rules.md)
* [Thread lifetime lint rules (v151 THR-A)](../../docs/wiki/v151-thr-a-rules.md)
* [Thread race and blocking rules](../../docs/wiki/v151-thread-race-rules.md)
* [Typing and ownership lint rules (casts, Self as interface, destructors)](../../docs/wiki/typing-and-ownership-rules.md)
* [Wider built-in rules (1.51)](../../docs/wiki/v151-wid-ast-rules.md)
* [Wider scm rules and three new fixers](../../docs/wiki/v151-wid-scm-rules.md)
* [Reserved words as names, implicit package imports, contract-unit globs](../../docs/wiki/v152-atla-rules.md)
* [debug-display-placeholder + attribute-aware member-could-be-private](../../docs/wiki/v152-attrrules.md)
* [Default-on form, dataset and data-module rules](../../docs/wiki/rule-defaults-152.md)
* [Extract constant (manual fix for magic literals)](../../docs/wiki/v152-extract-constant.md)
* [Array index possibly out of range lint rule (index-possibly-out-of-range)](../../docs/wiki/index-possibly-out-of-range.md)
* [Per-rule time budget in the rule frame (rule-skipped-budget)](../../docs/wiki/rule-time-budget.md)
* [parameter-type-too-wide: the autofix](../../docs/wiki/v152-ptw.md)
* [Lint rules unconnected-control, command-does-nothing and hanging-handler](../../docs/wiki/v152-unconn-rules.md)
* [Fast one-file lint on a large index](../../docs/wiki/one-file-lint-speed.md)
* [Lint rules for form files: tab order, accelerators, shortcuts, actions, hints](../../docs/wiki/v154-dfm-form-rules.md)
* [Lint rules for repeated, impossible and misleading expressions and source text](../../docs/wiki/v154-expr-rules.md)
* [Lint rules for results, parameters, nested addresses and overlays](../../docs/wiki/v154-flow-rules.md)
* [Lint rules sql-param-mismatch and query-in-loop](../../docs/wiki/v154-sql-rules.md)
* [Lint rules: Single-precision Math calls and form-file smells](../../docs/wiki/v156-math-dfm-rules.md)
* [Lint rules for unfreed container items and unowned instances](../../docs/wiki/v156-mem-rules.md)
* [Lint rule for calls that never return (noreturn)](../../docs/wiki/v156-noreturn-contract.md)
* [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](../../docs/wiki/v156-oo-a-rules.md)
* [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](../../docs/wiki/v156-oob-rules.md)
* [Six small rewrites with a safe --fix](../../docs/wiki/v167-rc-f1.md)
* [Text hygiene rules with a gated fix](../../docs/wiki/v167-rc-f2.md)
* [Declaration-section tidy-ups with a gated --fix](../../docs/wiki/v167-rc-f3.md)
* [Index-backed form and call rules](../../docs/wiki/v167-rc-g4.md)
* [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](../../docs/wiki/v167-rc-p.md)
* [Encoding, parameter-name and inherited-call rules](../../docs/wiki/v168-sca-gap-rules.md)
* [Interface and object mixing across routines rule](../../docs/wiki/v169-alias-mixing-rule.md)
* [const-string-param-mutated: const string parameter mutated in place](../../docs/wiki/v169-const-string-param-mutated.md)
* [Implicit ANSI conversion and inconsistent lock rules](../../docs/wiki/v169-rch1-rules.md)
* [SetLength uninitialised read and thread global write rules](../../docs/wiki/v169-rch2-rules.md)
* [Web and crypto Sonar rules, secrets in config files, sent-not-handled](../../docs/wiki/v169-sonar-4.md)
* [Crypto and web Sonar rules: weak hash, seeded RNG, short keys, IV, routes](../../docs/wiki/v170-sonar-crypto.md)
* [Data-sized allocations, open kernel objects, unchecked privileged actions](../../docs/wiki/v200-access-rules.md)
* [Credentials in URLs, logs and errors; SQL macro text](../../docs/wiki/v200-credential-rules.md)
* [Lost object and local time rules](../../docs/wiki/v200-lost-object-and-local-time-rules.md)
* [Connection and input security rules](../../docs/wiki/v210-connection-and-input-security.md)
* [Overflow tests, floating-point counters, NaN and random ranges](../../docs/wiki/v210-number-rules.md)
* [Plain-text secrets by key name in config files and source reads](../../docs/wiki/v210-secret-files.md)
* [Lint rule schema-precision-loss and lint --repo](../../docs/wiki/schema-precision-loss.md)
* [Fixed-array counter unchecked lint rule (fixed-array-counter-unchecked)](../../docs/wiki/fixed-array-counter-unchecked.md)
* [Run notices stay out of the findings (--notices-file)](../../docs/wiki/run-notices.md)
* [lint / lint-all refresh a stale project index first (--no-reindex)](../../docs/wiki/stale-index-reindex.md)
* [Desktop taint source profile](../../docs/wiki/v240-taint-desktop-profile.md)
* [Bare re-raise and Equals overload lint rules (both OFF)](../../docs/wiki/reraise-and-equals-rules.md)
* [Unquoted program path lint rule (OFF)](../../docs/wiki/createprocess-unquoted-path.md)
* [Monitor on Self lint rule (OFF)](../../docs/wiki/lock-on-shared-object.md)
* [Nil-use, property-field, bare-Free and hidden-member lint rules (all OFF)](../../docs/wiki/nil-use-and-hiding-rules.md)
* [Fonts of Windows 11 and Office, and font files in the setup (OFF)](../../docs/wiki/font-rules.md)
* [Dropped results of value-returning RTL functions (OFF)](../../docs/wiki/rtl-result-discarded.md)
* [Unused results, constant arguments, datasets saved open (three rules)](../../docs/wiki/call-rules.md)
* [Files under a lock or in frequent events, old names in comments (three rules)](../../docs/wiki/fact-rules.md)
* [Names, parameters, calls and directives of one unit: seven rules (OFF)](../../docs/wiki/local-rules.md)
* [Constructor order, callbacks, dataset loops and small shapes: six rules (OFF)](../../docs/wiki/proof-rules.md)
* [Half-filled records, code page texts, comments in forms: six rules](../../docs/wiki/own-fault-rules.md)
* [Wrong use of Windows and RTL calls: seven rules](../../docs/wiki/system-call-rules.md)
* [Old 3D borders and fonts outside your list (OFF)](../../docs/wiki/old-forms.md)
* [Counts and borders: five rules](../../docs/wiki/off-by-one-rules.md)
* [Lint rules for keys, indexes, stored handlers and generated units](../../docs/wiki/repository-query-rules.md)
* [Lint rules for values the database refuses](../../docs/wiki/schema-stored-values.md)
* [Lint rule for sensitive data in logs, files, lists and JSON](../../docs/wiki/schema-sensitive-field-exposed.md)
* [--verify-edits: compile check before a rename or fix is written](../../docs/wiki/verify-before-write.md)
* [Lint rule: weak TLS version (weak-tls-version)](../../docs/wiki/sonar-security-rules.md)

### lint-all

Project-wide lint rule (error): a form, frame or data module whose ancestor class is declared in no project unit and not in the platform library.

```text
drag-lint lint-all --db <db> [--library-db <library.sqlite>] [--rule doc-cref-unresolved] (documentation rule, ON, warning: a cref in a doc comment names a type or member that neither the project index nor the library index declares)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |
| `--target-compiler` | `<ver\|auto>` | Delphi version the sources are parsed for (for example 37.0) or auto to read it from the project; decides {$IFDEF VER..} branches. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--project` | `<.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--build-config` | `<name>` | build configuration (Debug, Release or a custom name) whose defines and paths are used when the project is parsed; default: the project's active one. |  |
| `--rule` | `<id>` | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--disable` |  | comma list of rule ids switched off for this run. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--labels` |  | print the finding's rule label (the short text) in front of each message. |  |
| `--lint-third-party` |  | also lint units outside the project folder (library sources). |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--library-db` |  | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--no-budget` |  | no time or size budget: the run takes as long as it needs. |  |
| `--changed-since` | `<rev>` | only files changed since this revision (hg or git rev) are analysed. |  |
| `--counterpart-db` | `<db>` | the index of the counterpart (tests or main code) used to judge whether a symbol is really unused. |  |
| `--fix` |  | apply the fixes the rule can compute itself (a mechanical, safe rewrite); findings without a fix are only reported. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--fix-rule` | `<id>` | the id of the rule whose finding is fixed or allowed (with --fix-line). |  |
| `--platform` | `<p>` | the platform the examples are compiled for; default: the active one of the project. |  |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--output` | `<report.txt>` |  |  |
| `--quiet` |  | suppress per-file progress lines written to stderr |  |
| `--no-tips` |  | no line with advice at the end of a text report with more than 1,000 findings (2.10) |  |
| `--own-root` | `<folder>` | repeatable (2.10): one more folder that holds the project's own code; for a project with only a .dpr: a folder that only a search path names |  |
| `--shared-db` | `<db>` |  |  |
| `--companion-db` | `<db>` | repeatable (2.10): the index of the test program or another project with the same units; speculative-generality is not reported for a type with another heir there. |  |
| `--taint-profile` | `strict\|desktop` | the taint source profile (2.4); desktop trusts the command line, environment, own registry / INI and dialog file names; strict is the default. |  |
| `--preview-json` |  | with --fix: print the certain edits as one refactor-preview/1 JSON document (notes[] for the possible and suggestion tiers) and keep stdout clean; nothing is written. |  |
| `--fix-naming` |  |  |  |
| `--no-stand-down` |  | measurement runs: open no stand-down channel, so a maintenance stand-down from another process cannot cut the run to PARTIAL (exit 4) |  |
| `--repo` | `<file.dlrepo>` | the field repository file (the SQLite repository of captions, descriptions and table facts) the command reads or writes. |  |
| `--notices-file` |  | write the run notices (rule-skipped-budget, lint-edges, stale-index, unreadable-files, ...) as a JSON array of rows with kind notice, even when empty; the --json array and the SARIF results hold findings only |  |
| `--notices-in-findings` |  | the 2.3 shape: the notice rows go back into the --json findings array (will be removed in a later release) |  |
| `--no-reindex` |  | lint the index as it is: no incremental index first (frozen copies, measurements); the notice and the stale note stay |  |
| `--reindex-limit` |  | whole seconds the refresh may take, 0 = no limit; default 600, and no limit when every file is read again; what is read stays |  |
| `--jobs` |  | number of processes that look at the files, 1 to 32 (default: one for each 40 files, at most 8); the report is the same byte for byte; fewer when free memory is short, with a WARNING |  |
| `--timings` |  | print a table on stderr when the run is over: each phase with its seconds and processor seconds, or skipped and why; --notices-file gets it as the row lint-timings with a timings object |  |

Described in:

* [Ancestor not in project (lint rule)](../../docs/wiki/ancestor-not-in-project.md)
* [Fix tiers: certain, possible, suggestion](../../docs/wiki/autofix-tiers.md)
* [Bug-shape rules: comparisons and calculations that cannot mean what they say](../../docs/wiki/bug-shape-rules.md)
* [Complexity counts the if-expression](../../docs/wiki/complexity-if-expression.md)
* [Compliance labels (CWE, CERT, MISRA)](../../docs/wiki/compliance-labels.md)
* [Cycle edge written in an include (lint rule)](../../docs/wiki/cycle-edge-in-include.md)
* [Data clump (lint rule)](../../docs/wiki/smell-rules-and-repair-time.md)
* [Data-shape rules: records, dictionary keys, guards and exceptions](../../docs/wiki/data-shape-rules.md)
* [Data module reaching a global form (lint rule)](../../docs/wiki/datamodule-form-global.md)
* [Spring4D container rules: resolve, registration, captive and build order](../../docs/wiki/di-container-rules.md)
* [doc-cref-unresolved: references in doc comments that lead nowhere](../../docs/wiki/doc-cref.md)
* [doc-engine-refresh: engine-written doc text is behind the index](../../docs/wiki/doc-engine-refresh.md)
* [doc-example-does-not-compile: checked examples in doc comments](../../docs/wiki/doc-examples.md)
* [Effect-free call in a loop that could move out (lint rule)](../../docs/wiki/effect-free-in-loop-invariant.md)
* [Finalization reaching a unit already finalized (lint rule)](../../docs/wiki/finalization-after-dependency.md)
* [Portable finding fingerprints](../../docs/wiki/finding-fingerprints.md)
* [Data-flow rules that know a parameter's mode](../../docs/wiki/flow-out-arg-rules.md)
* [Lint rule: form no menu or click reaches (form-no-ui-path)](../../docs/wiki/form-no-ui-path.md)
* [Global set in initialization and never freed (lint rule)](../../docs/wiki/global-set-in-initialization-never-freed.md)
* [Heavy work in an initialization section (lint rule)](../../docs/wiki/heavy-initialization.md)
* [Identifier case mismatch (lint rule)](../../docs/wiki/identifier-case-mismatch.md)
* [Initialization reaching a unit that initializes later (lint rule)](../../docs/wiki/init-order-hazard.md)
* [Interfaced object set to nil (lint rule)](../../docs/wiki/interfaced-object-nil-leak.md)
* [lint-all](../../docs/wiki/lint-all.md)
* [Lint only what changed since a revision](../../docs/wiki/lint-changed-since.md)
* [Estimated repair time (lint-all line)](../../docs/wiki/smell-rules-and-repair-time.md)
* [Lint rules new in 1.65](../../docs/wiki/lint-rules-165.md)
* [Lint rules new in 1.66](../../docs/wiki/lint-rules-166.md)
* [Lock misuse rules](../../docs/wiki/lock-misuse-rules.md)
* [Misread-code rules: code that does not do what it seems to do](../../docs/wiki/misread-code-rules.md)
* [Opaque to analysis (lint rule)](../../docs/wiki/opaque-to-analysis.md)
* [Parameter type too wide (lint rule)](../../docs/wiki/parameter-type-too-wide.md)
* [Read but never assigned (lint rule)](../../docs/wiki/read-never-assigned.md)
* [Lint rules on the static type of a reference](../../docs/wiki/ref-type-rules.md)
* [Field repository DFM lint rules (repo-size-drift and five more)](../../docs/wiki/repo-lint-rules.md)
* [Field repository lookup lint rules (keyfields drift, dataset missing)](../../docs/wiki/repo-lint-rules.md)
* [RTTI unavailable (lint rule)](../../docs/wiki/rtti-unavailable.md)
* [Run Lint All (Full Report)](../../docs/wiki/Run-Lint-All-Full-Report.md)
* [Schema-aware lint (lint rules)](../../docs/wiki/schema-lint.md)
* [Simplification and platform-call rules](../../docs/wiki/simplification-rules.md)
* [Smell rules: replace temp with query, primitive obsession, derived variable](../../docs/wiki/smell-rules-g60-and-halstead.md)
* [Speculative generality (lint rule)](../../docs/wiki/smell-rules-and-repair-time.md)
* [Lint rules on SQL joins, keys and Firebird procedures](../../docs/wiki/sql-schema-rules.md)
* [Stream buffer used after free (lint rule)](../../docs/wiki/stream-buffer-after-free.md)
* [Taint analysis (SQL, command, path, deserialization, HTML, log)](../../docs/wiki/taint-analysis.md)
* [Target compiler (--target-compiler)](../../docs/wiki/target-compiler.md)
* [Text, message and nil-test rules: calls and tests that do nothing](../../docs/wiki/text-and-nil-rules.md)
* [Threads nobody waits for](../../docs/wiki/thread-not-waited-for.md)
* [Thread safety rules](../../docs/wiki/thread-safety-rules.md)
* [type-name-prefix: expected letter from the ancestor chain](../../docs/wiki/Type-Name-Prefix-Origin.md)
* [Application-level lint rules](../../docs/wiki/application-level-rules.md)
* [Component-authoring lint rules](../../docs/wiki/component-authoring-rules.md)
* [Form and unit consistency rules](../../docs/wiki/form-unit-consistency-rules.md)
* [Exception and inherited lint rules](../../docs/wiki/exception-and-inherited-rules.md)
* [Memory and string-pointer lint rules (PChar, raw memory, leaks, byte counts)](../../docs/wiki/memory-string-pointer-rules.md)
* [Object-model lint rules (Equals/hash, events, GUIDs, exports)](../../docs/wiki/object-model-rules.md)
* [RTL collection and environment lint rules](../../docs/wiki/v151-rtl-collection-rules.md)
* [Thread lifetime lint rules (v151 THR-A)](../../docs/wiki/v151-thr-a-rules.md)
* [Text rules: bidi, invisible, control chars, TODO, header, strings](../../docs/wiki/text-rules.md)
* [Typing and ownership lint rules (casts, Self as interface, destructors)](../../docs/wiki/typing-and-ownership-rules.md)
* [CLI fixes in 1.51.1](../../docs/wiki/v1511-cli-fixes.md)
* [Reserved words as names, implicit package imports, contract-unit globs](../../docs/wiki/v152-atla-rules.md)
* [member-could-be-private lint rule](../../docs/wiki/v152-atlb-rules.md)
* [Documentation policy: missing-doc, doc-placeholder, doc-malformed-summary](../../docs/wiki/v152-docpol.md)
* [Per-rule time budget in the rule frame (rule-skipped-budget)](../../docs/wiki/rule-time-budget.md)
* [unit-used-by-no-unit rule; unit-not-in-dpr outside the project roots](../../docs/wiki/v152-proj2.md)
* [parameter-type-too-wide: the autofix](../../docs/wiki/v152-ptw.md)
* [Third-party code in a project lint-all](../../docs/wiki/v154-own-filter.md)
* [Lint rules schema-unknown-column, -type-mismatch and -required-not-set](../../docs/wiki/v154-schema-rules.md)
* [Lock order inversion rule](../../docs/wiki/v156-lock-order-rule.md)
* [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](../../docs/wiki/v156-oo-a-rules.md)
* [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](../../docs/wiki/v156-oob-rules.md)
* [Data-module rules](../../docs/wiki/datamodule-rules.md)
* [Index-backed form and call rules](../../docs/wiki/v167-rc-g4.md)
* [Taint sinks: format string, open redirect, regex injection](../../docs/wiki/v167-rc-g5.md)
* [Faster lint-all project phase](../../docs/wiki/lint-all-project-phase-speed.md)
* [metrics duplication percentage, taint-ssrf](../../docs/wiki/v169-sonar-3.md)
* [Web and crypto Sonar rules, secrets in config files, sent-not-handled](../../docs/wiki/v169-sonar-4.md)
* [Crypto and web Sonar rules: weak hash, seeded RNG, short keys, IV, routes](../../docs/wiki/v170-sonar-crypto.md)
* [Data-sized allocations, open kernel objects, unchecked privileged actions](../../docs/wiki/v200-access-rules.md)
* [Credentials in URLs, logs and errors; SQL macro text](../../docs/wiki/v200-credential-rules.md)
* [Connection and input security rules](../../docs/wiki/v210-connection-and-input-security.md)
* [unused-parameter on stubs, duplicate-global-decl wording](../../docs/wiki/unused-parameter-stub-210.md)
* [Plain-text secrets by key name in config files and source reads](../../docs/wiki/v210-secret-files.md)
* [Lint rule schema-precision-loss and lint --repo](../../docs/wiki/schema-precision-loss.md)
* [Weak crypto and certificate-check taint rule](../../docs/wiki/v220-taint-weak-crypto.md)
* [Run notices stay out of the findings (--notices-file)](../../docs/wiki/run-notices.md)
* [lint / lint-all refresh a stale project index first (--no-reindex)](../../docs/wiki/stale-index-reindex.md)
* [Desktop taint source profile](../../docs/wiki/v240-taint-desktop-profile.md)
* [Form files that fail to load (lint rules)](../../docs/wiki/dfm-load-rules.md)
* [Field written but never read (lint rule)](../../docs/wiki/field-written-never-read.md)
* [Override with another default value (lint rule, OFF)](../../docs/wiki/override-changes-default-param.md)
* [Reset that leaves a field out (lint rule, OFF)](../../docs/wiki/reset-misses-field.md)
* [Blocking wait behind a form event lint rule (OFF)](../../docs/wiki/ui-handler-reaches-blocking-wait.md)
* [User input inside a transaction lint rule](../../docs/wiki/user-input-inside-transaction.md)
* [Fonts of Windows 11 and Office, and font files in the setup (OFF)](../../docs/wiki/font-rules.md)
* [Deadlock with the main thread lint rule (OFF)](../../docs/wiki/main-thread-deadlock.md)
* [Unused results, constant arguments, datasets saved open (three rules)](../../docs/wiki/call-rules.md)
* [Files under a lock or in frequent events, old names in comments (three rules)](../../docs/wiki/fact-rules.md)
* [lint-all in several processes (--jobs)](../../docs/wiki/lint-all-jobs.md)
* [lint-all says where its time went (--timings)](../../docs/wiki/lint-all-speed.md)
* [Names, parameters, calls and directives of one unit: seven rules (OFF)](../../docs/wiki/local-rules.md)
* [Constructor order, callbacks, dataset loops and small shapes: six rules (OFF)](../../docs/wiki/proof-rules.md)
* [Proved and uncertain data-flow findings (used-before-assignment, object-leak)](../../docs/wiki/proved-flow-findings.md)
* [Resource injection taint rule](../../docs/wiki/v290-taint-resource-injection.md)
* [Half-filled records, code page texts, comments in forms: six rules](../../docs/wiki/own-fault-rules.md)
* [Colours for light and dark (rules)](../../docs/wiki/visual-colours.md)
* [Texts that do not fit their control (two rules)](../../docs/wiki/visual-cut.md)
* [Letters, colours and fonts of a form (four rules)](../../docs/wiki/visual-ideas.md)
* [Controls that reach outside their parent (rules)](../../docs/wiki/visual-outside.md)
* [Controls that overlap (three rules)](../../docs/wiki/visual-overlap.md)
* [Forgotten events, incomplete Assign, replaced objects: five rules](../../docs/wiki/class-contract-rules.md)
* [Wrong use of Windows and RTL calls: seven rules](../../docs/wiki/system-call-rules.md)
* [Rules for faults the user of a form meets (fifteen rules)](../../docs/wiki/ui-faults.md)
* [Rules from the UI guidelines for Windows (nineteen rules)](../../docs/wiki/ui-guideline-rules.md)
* [Captions, shortcuts, dialogs and messages by the UI guidelines (eleven rules)](../../docs/wiki/ui-wording-layout.md)
* [Fonts too small to read or not on this PC (four rules)](../../docs/wiki/font-sizes.md)
* [Components named in a string](../../docs/wiki/component-names.md)
* [Old 3D borders and fonts outside your list (OFF)](../../docs/wiki/old-forms.md)
* [Counts and borders: five rules](../../docs/wiki/off-by-one-rules.md)
* [Lint rules for keys, indexes, stored handlers and generated units](../../docs/wiki/repository-query-rules.md)
* [Lint rules for values the database refuses](../../docs/wiki/schema-stored-values.md)
* [Lint rule for sensitive data in logs, files, lists and JSON](../../docs/wiki/schema-sensitive-field-exposed.md)
* [Forms that Delphi multiplies when it loads them](../../docs/wiki/visual-scaled-at-load.md)

### lint-project

Runs project-scoped structural lint rules against an index -- checks such as god-class, unused-public-symbol.

```text
drag-lint lint-project --db <file.sqlite> [--library-db <lib.sqlite>|none] [--profile <name>] [--rule god-class|unused-public-symbol|interface-reference-cycle|layering-violation|unused-private-member|unused-unit-in-uses|circular-uses|repeated-type-switch|global-only-uses-edge|duplicate-global-decl|uses-global-census|discarded-effect-free-result|query-name-with-effect|assert-with-side-effect|enum-ordinal-persisted|unused-enum-value|unused-global|help] [--layers <f.json>] [--json] [--quiet] [--output <f>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--apply` |  | write the change (with --fix); without it the command prints what it would do and touches nothing. |  |
| `--baseline` | `<file.json>` | leave out the findings this file holds; only new ones are reported. |  |
| `--compile-gate` |  | with --fix: compile the project after the edit and take the edit back when it breaks the build. |  |
| `--counterpart-db` | `<db>` | the index of the other side (client or server, tests or main code), asked whether a symbol is used there. |  |
| `--diff` |  | with --fix: print the edits as a unified diff; nothing is written. |  |
| `--disable` | `<id,id>` | comma list of rule ids switched off for this run. |  |
| `--fail-on` | `<level>` | exit nonzero only for a finding of at least error, warning, info or hint; none: always 0. |  |
| `--fix` |  | apply the fixes a rule can compute itself; with --apply they are written. |  |
| `--fix-line` | `<L>` | line number of the finding to fix (with --fix-rule). |  |
| `--fix-naming` |  | accepted and ignored since 1.37.0: --fix does the renames. |  |
| `--fix-rule` | `<id>` | the id of the rule whose finding is fixed (with --fix-line). |  |
| `--labels` |  | print the label of the rule (the short text) in front of each message. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | with --fix: skip that compile check; the result is then unverified. |  |
| `--no-seealso` |  | managed doc comments without the seealso lines. |  |
| `--notices-file` | `<path>` | write the run notices as a JSON array of rows with kind notice, even when empty. |  |
| `--notices-in-findings` |  | put the notice rows back into the --json findings array, as 2.3 did. |  |
| `--seealso` |  | accepted and does nothing: seealso lines are the default. |  |
| `--stand-in-for` | `<realpath>` | the real path of the file when the text being linted is a temporary copy. |  |
| `--taint-profile` | `strict\|desktop` | the taint source profile; desktop trusts the command line, environment, own registry / INI and dialog file names. |  |
| `--write-baseline` | `<file.json>` | record the findings of this run as the baseline and exit 0. |  |
| `--shared-db` | `<db>` | another project index, repeatable, asked for uses of a shared unit; none asks no other. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--rule` |  | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--layers` | `<f.json>` | JSON file describing the architecture layers. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<f>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--profile` | `<name>` | named rule profile (a set of enabled rules and severities) from the rules directory. |  |
| `--library-db` | `<lib.sqlite>\|none` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--quiet` |  | suppress the per-phase progress lines on stderr. |  |

Described in [lint-project](../../docs/wiki/lint-project.md).

### lint-tree

Answers one question lint-all cannot: does an interface edit to this unit reach any dependent?

```text
drag-lint lint-tree --unit <B.pas> --db <file.sqlite> [--buffer <buf>] [--project <.dproj>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--unit` | `<B.pas>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--buffer` | `<buf>` | file holding the current (unsaved) editor text; the on-disk file is used for everything else. |  |
| `--project` | `<.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--baseline` | `<f.json>` |  |  |
| `--write-baseline` | `<f.json>` |  |  |
| `--changed-since` | `<rev>` | revision to compare against; only changes since it are considered. |  |
| `--platform` |  |  |  |
| `--with-rules` |  |  |  |
| `--compile` |  |  |  |
| `--format` |  |  |  |

Described in [lint-tree](../../docs/wiki/lint-tree.md).

### lsp

Hover, code lens and an MCP tool show which exception types a routine raises and handles.

```text
drag-lint lsp --db <file.sqlite> [--no-exception-facts]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--no-exception-facts` |  | skip the exception facts. |  |
| `--build-config` | `<Release\|Debug\|name>` | build configuration whose defines and paths are used when a file is parsed; default: the active one of the project. |  |
| `--force32` |  | check the size of the index as the 32-bit engine does: a warning on stderr when it is over the limit. |  |
| `--library-db` | `<db>` | the index of the platform library to use instead of the one the settings name; none = no library. |  |
| `--size-guard-mb` | `<N>` | the size in MB from which that warning comes. |  |
| `--stdio` |  | talk the language server protocol on stdin and stdout. |  |
| `--clientProcessId` |  | process id of the editor; the server stops when it exits. |  |
| `--proxy` |  |  |  |
| `--delphi-lsp` | `<path>` |  |  |
| `--trace` | `<file>` |  |  |
| `--no-project-settings` |  |  |  |
| `--merge-diagnostics` |  |  |  |
| `--merge-completion` |  |  |  |
| `--merge-hover` |  |  |  |
| `--merge-definition` |  |  |  |
| `--merge-navigation` |  |  |  |
| `--merge-budget-ms` | `<n>` |  |  |
| `--full-rules` |  |  |  |
| `--delphi-lsp-bits` | `32\|64` |  |  |
| `--target-compiler` | `<ver\|auto>` | Delphi version the sources are parsed for (for example 37.0) or auto to read it from the project; decides {$IFDEF VER..} branches. |  |
| `--parent-pid` | `<n>` | process id of the parent; the server stops when it exits. |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--typefacts-on-save` |  | compute type facts when a file is saved. |  |
| `--typefacts-budget-ms` | `<n>` | milliseconds a single type-facts query may take. |  |

Described in:

* [Exception facts in the editor](../../docs/wiki/editor-exception-facts.md)
* [lsp](../../docs/wiki/lsp.md)
* [LSP full rule set on save](../../docs/wiki/lsp-proxy-merge.md)
* [LSP proxy merge](../../docs/wiki/lsp-proxy-merge.md)

### manifest

Shows which drag-lint.json this engine reads and why; moves the exe-side one to %APPDATA% once (renamed, never deleted). Layout v2 is the default since 2.1.

```text
drag-lint manifest where [--manifest <path>] [--json]   (read-only: which drag-lint.json, log folder and library folder this engine resolves, and each lookup rung. Order: explicit DRAGLINT_MANIFEST / --manifest, then (layout v2, the default since 2.1; DRAGLINT_LAYOUT=v1 turns it off) the file in %APPDATA%\drag-lint, then beside the exe. Also the local .drag-lint.json found from the working folder (JSON key local: path, indexes, effect): one that declares "indexes" replaces the resolved file's indexes block whole -- sections are never merged -- and one without it only overrides settings / docs keys. JSON key migrationPending (text: a migrate: line) is true while a v2 engine still reads the exe-side file. Creates, moves and renames nothing)
drag-lint manifest where [--manifest <path>] [--json] (read-only: which drag-lint.json, log folder and library folder this engine resolves, and each lookup rung. Order: explicit DRAGLINT_MANIFEST / --manifest, then (layout v2, the default since 2.1; DRAGLINT_LAYOUT=v1 turns it off) the file in %APPDATA%\drag-lint, then beside the exe. Also the local .drag-lint.json found from the working folder (JSON key local: path, indexes, effect): one that declares "indexes" replaces the resolved file's indexes block whole -- sections are never merged -- and one without it only overrides settings / docs keys. JSON key migrationPending (text: a migrate: line) is true while a v2 engine still reads the exe-side file. Creates, moves and renames nothing)
drag-lint manifest migrate [--apply] [--dry-run] [--json] (one-time, installed layout v2 phase 2: without --apply (or with --dry-run, which overrides --apply) plans and touches nothing; with --apply under layout v2 (the default; refused with DRAGLINT_LAYOUT=v1) writes %APPDATA%\drag-lint\drag-lint.json with outDir and relative includes made absolute, so every DB stays put, then RENAMES the exe-side file to drag-lint.json.migrated-<date>. Never deletes, never overwrites; the engine never runs it by itself, it only prints a one-line note once per manifest per machine (recorded in %LOCALAPPDATA%\drag-lint\migrate-noted.txt) until it is done (DRAGLINT_MIGRATE_NOTED silences it). Exit 0 done / would / nothing to do, 2 refused, 1 failed)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--manifest` | `path` | the manifest file. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |

Described in:

* [manifest where / migrate (installed layout v2)](../../docs/wiki/installed-layout-v2.md)
* [Engine isolation from user defaults (--no-user-defaults)](../../docs/wiki/no-user-defaults.md)

### map-report

Lists the units a Delphi linker map links, biggest first, with bytes, share of the image and segment count.

```text
drag-lint map-report --map <file.map> [--top N] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--map` | `<file.map>` | enum mapping rule, one or more T.COLUMN=TEnum[:CODE=BYTE,...] items separated by semicolons. |  |
| `--top` | `N` | show only the N highest entries. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [map-report](../../docs/wiki/map-report.md).

### mcp-config

Adds drag-lint serve to Claude Code, VS Code and Cursor MCP config: merged, backed up, idempotent, removable.

```text
drag-lint mcp-config (--claude-code | --vscode | --cursor | --all) [--remove] [--dry-run] [--name <n>] [--db <index>] [--engine <exe>] [--config-path <file>] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--claude-code` |  | write the configuration for Claude Code. |  |
| `--vscode` |  | write the configuration for VS Code. |  |
| `--cursor` |  | write the configuration for Cursor. |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--remove` |  | remove the entry instead of adding it. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--name` | `<n>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--db` | `<index>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--engine` | `<exe>` | the engine executable the configuration points at. |  |
| `--config-path` | `<file>` | the configuration file to write. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--home-dir` |  |  |  |
| `--appdata-dir` |  |  |  |

Described in [Register the MCP server (Claude Code, VS Code, Cursor)](../../docs/wiki/Register-MCP-Server.md).

### menu-drift

The menu tree a Delphi program builds in code, read statically, and a check that the registered menu paths still match it.

```text
drag-lint menu-drift --project <X.dproj> --db <file.sqlite> --registry <features dir> [--with-dfm] [--format text|json] [--output <f>] (code-built menu tree vs the registry's ide-menu paths and app-menu (form, path) surfaces, which imply --with-dfm; --registry defaults to <project>\_D-RAG\menu-registry: missing / moved / unregistered / notes; exit 0 no drift, 1 drift, 2 usage/setup, 3 stale index)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--registry` | `<features dir>` | the features folder holding the registry entries. |  |
| `--with-dfm` |  | also read the .dfm files of the project. |  |
| `--format` | `text\|json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<f>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Code-built menu tree and registry drift](../../docs/wiki/Menu-Tree.md).

### menu-tree

The menu tree a Delphi program builds in code, read statically, and a check that the registered menu paths still match it.

```text
drag-lint menu-tree --project <X.dproj> --db <file.sqlite> [--root <QName>] [--with-dfm] [--format text|json|paths] [--output <f>] (the menu tree a program builds in code, read statically; --with-dfm adds the .dfm menus with code links grafted in; exit 0 ran, 2 usage/setup, 3 stale index)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--root` | `<QName>` | folder scanned for the project files; default: the current folder. |  |
| `--with-dfm` |  | also read the .dfm files of the project. |  |
| `--format` | `text\|json\|paths` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--output` | `<f>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Code-built menu tree and registry drift](../../docs/wiki/Menu-Tree.md).

### metrics

Size and complexity rows from the index per routine, class, unit and folder, repeated parameter groups, single implementors, and a saved trend.

```text
drag-lint metrics --db <file.sqlite> [--level routine,class,unit,folder|all] [--in <path prefix>] [--top <n>] [--save] [--trend] [--halstead] [--duplication] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--level` | `routine,class,unit,folder\|all` | granularity of the grouping: routine, class, unit or folder (all = every level). |  |
| `--in` | `<path prefix>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--top` | `<n>` | show only the N highest entries. |  |
| `--save` |  | store the result as the baseline the next run is compared against. |  |
| `--trend` |  |  |  |
| `--halstead` |  |  |  |
| `--duplication` |  | also report duplicated code. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--repair-order` |  | order the units and routines with findings by where a repair pays most. |  |
| `--findings` | `<lint-all.json>` | the findings of a saved lint-all --json run; default: run lint-all now. |  |
| `--since` | `<rev\|YYYY-MM-DD>` | read the history from this day or after this revision; default: all of it. |  |
| `--coverage-db` | `<idx>` | the index that holds the tests or the imported coverage; default: --db. |  |
| `--config` | `<file>` | the drag-lint-lint.json with the weights (repair_order); default: the one of the project. |  |
| `--html` |  | write one page: numbers, findings and commits of each entry, with links to the source. |  |
| `--output` | `<file>` | write to a file instead of stdout. |  |
| `--sort` | `<column>` | order by priority (default), count, findings, change, callers or complexity. |  |

Described in:

* [metrics](../../docs/wiki/metrics.md)
* [Halstead counts and maintainability index (metrics)](../../docs/wiki/smell-rules-g60-and-halstead.md)
* [Repair order: where to start with many findings](../../docs/wiki/repair-order.md)
* [Live routine metrics (Structure form)](../../docs/wiki/Structure-Live-Metrics.md)
* [metrics duplication percentage, taint-ssrf](../../docs/wiki/v169-sonar-3.md)

### migrate-dbs

Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line.

```text
drag-lint migrate-dbs [--apply]   (also renames a legacy library-<Platform>.sqlite to library-<Platform>-D13.sqlite: a rename, no re-parse)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--config` | `<drag-lint.json>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |

Described in:

* [Conditional-define-aware indexing](../../docs/wiki/conditional-index.md)
* [migrate-dbs](../../docs/wiki/migrate-dbs.md)

### migrate-reports

Rewrites the old PowerShell-style COMMAND line of saved reports to the CLI style and lists every file it left alone, with the reason.

```text
drag-lint migrate-reports <file-or-folder>... [--project <P.dproj>] [--dry-run] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<P.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Migrate saved reports](../../docs/wiki/migrate-reports.md).

### move-member

Moves a unit-level routine, constant or type to another unit (with the uses entries it needs), or a class member to another class; refuses with a named reason.

```text
drag-lint move-member --name <unit.Symbol> (--to-unit <Unit> | --to-class <Class> [--via <Field>] [--widen-visibility]) (--plan | --apply [--project <X.dproj>] | --preview-json) --db <db> [--json|--format json] [--no-backup] [--no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <L>|none]  - move one unit-level routine, const or type to another unit (with the uses entries it needs), or one class member to another class of the same or another unit (pull-up to an ancestor, or to the class of a field with a delegate left behind; across units the target unit gains the uses entries it needs, cycle checked, and --widen-visibility makes a member another unit could not see public); refuses with a named code
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<unit.Symbol>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--to-unit` | `<Unit>` | unit the member moves to. |  |
| `--to-class` | `<Class>` | class the member moves to. |  |
| `--via` | `<Field>` | the field through which the member is reached. |  |
| `--widen-visibility` |  | widen the member's visibility when the move would otherwise hide it. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--library-db` | `<L>\|none` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |

Described in [Move a routine, constant, type or class member](../../docs/wiki/move-member.md).

### narrow-param

Retypes a class-typed parameter to the deepest ancestor that declares every member the routine uses, when a static proof holds, through the compile gate.

```text
drag-lint narrow-param (--routine <QName> [--param <name>] | --all) (--plan | --apply --project <X.dproj> | --preview-json) --db <db> [--no-backup] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--no-compile] [--library-db <db>] [--show-bound] [--json|--format json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--routine` | `<QName>` | the qualified routine the command works on. |  |
| `--param` | `<name>` | the parameter the command works on. |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--show-bound` |  | show the values the parameter is bound to. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Narrow parameter types (compile-gated)](../../docs/wiki/narrow-param.md).

### outline

Prints the file-scoped symbol outline for one Pascal unit.

```text
drag-lint outline --in <path.pas> [--db <path>] [--format text|json] [--json] [--kind <k[,k...]>] [--no-locals] [--limit N]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<path.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--db` | `<path>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--kind` | `<k[,k...]>` | limit to one symbol kind (class, record, interface, function, procedure, method, property, field, const, type, unit...). |  |
| `--no-locals` |  | leave local symbols out. |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |

Described in [outline](../../docs/wiki/outline.md).

### pp-profile

Diagnostic that prints the resolved preprocessor define profile for a project, one symbol per line.

```text
drag-lint pp-profile [--dproj PATH] [--platform win32|win64] [--config Release|Debug] [--in <file.pas> [--db <file.sqlite>]] (diagnostic: print the resolved define profile, one symbol per line; --in prints the profile of the owning project's active build)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the define profile as JSON (schema drag-lint/pp-profile/1) instead of one symbol per line. |  |
| `--dproj` | `PATH` | the .dproj file of the project. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` |  | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--in` | `<file.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |

Described in [pp-profile](../../docs/wiki/pp-profile.md).

### pr-report

Writes the text of a pull-request comment: the new findings on changed lines, the fixed ones and a pass or fail status; the build step posts it.

```text
drag-lint pr-report --project <x.dproj> [--db <db>] --base <rev> --output <comment file> [--previous <bundle.zip>] [--format markdown|github|gitlab] [--min-new-coverage <pct>] [--fail-on error|warning|info|hint|none] [--dl-only]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--dl-only` |  |  |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--base` | `<rev>` | the base revision the report compares against. |  |
| `--output` | `<comment file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--previous` | `<bundle.zip>` | the previous report bundle to compare with. |  |
| `--format` | `markdown\|github\|gitlab` |  |  |
| `--min-new-coverage` | `<pct>` |  |  |
| `--fail-on` | `error\|warning\|info\|hint\|none` |  |  |

Described in [pr-report](../../docs/wiki/pr-report.md).

### preprocess-file

Diagnostic that prints a file's {$IFDEF}-resolved source to stdout under a given define set.

```text
drag-lint preprocess-file --in PATH [--define SYM]... [--numeric K=V]... [--include-mode off|defines-only] [--no-near-search] [--tolerances] [--include-sites] (diagnostic: print {$IFDEF}-resolved source to stdout)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `PATH` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--define` | `SYM` | preprocessor symbol defined for the run. |  |
| `--numeric` | `K` | numeric compiler symbol, K=V. |  |
| `--include-mode` |  | how include files are treated: off or defines-only. |  |
| `--no-near-search` |  | do not search the folder next to the file for include files. |  |
| `--tolerances` |  | show the tolerance settings the preprocessor used. |  |
| `--include-sites` |  | list the sites. |  |

Described in [preprocess-file](../../docs/wiki/preprocess-file.md).

### project-context

Writes or checks the `.dlcontext.json` file beside a project: platform, config and define set, with the .dproj SHA-1 for staleness.

```text
drag-lint project-context --project <x.dproj|x.dpr> [--platform P] [--config C] [--output <file>] [--json] [--check] (writes <base>.dlcontext.json beside the project: platform, config and the complete effective define set, plus the .dproj SHA-1 for staleness; --check writes nothing and exits 1 saying why when the file is missing or stale; a .dpr with no .dproj exits 2 unless --platform and --config are both given)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--project` | `<x.dproj\|x.dpr>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `P` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` | `C` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--check` |  | only check and report; exit 1 when something is out of date, nothing is written. |  |

Described in [project-context](../../docs/wiki/project-context.md).

### project-facts

Report what the build does: defines that are on and what sets each, imports, output paths and packages.

```text
drag-lint project-facts --dproj PATH [--platform win32|win64] [--config Release|Debug] [--db PATH] [--json] (what the BUILD does: defines ON and what sets each, <Import>s, output paths, packages; flags a post-processor define with no build step imported)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--dproj` | `PATH` | the .dproj file of the project. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` |  | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [project-facts](../../docs/wiki/Features.md).

### proptree

Recursive deep-property enumerator for a class: flattens its own and inherited properties into dotted paths, recursing into class-typed properties.

```text
drag-lint proptree --qname <X> [--depth N] [--rules <file>] [--progress-interval S] [--no-to-persistent] [--refs-as-leaves] [--no-write-back] [--min-visibility published|public] [--format text|json] [--json] --db PATH [--db ...] (recursive deep-property enumerator: flattened dotted paths of a class's own+inherited properties, recursing into class-typed types; depth = --depth N (an integer >= 1), else the --rules book's #depth N (1..10), else 5 -- a K-segment path needs depth >= K-1; a bad --depth or #depth exits 2; --refs-as-leaves leaves TComponent-typed properties unexpanded (references, not owned sub-objects); the index is only read: the type of a property declared again without one is stored while the index is made (--no-write-back is accepted and changes nothing); --min-visibility filters emitted leaves by effective visibility, default = all, schema proptree/2; --progress-interval S: see PROGRESS below)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<X>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--rules` | `<file>` | conversion rules file (JSON catalogue of component mappings); default: the shipped convrules. |  |
| `--progress-interval` | `S` | seconds between two progress lines. |  |
| `--no-to-persistent` |  | go on above TPersistent, up to TObject. |  |
| `--refs-as-leaves` |  | draw references to other components as leaves instead of expanding them. |  |
| `--no-write-back` |  | accepted from older scripts; the command only reads the index. |  |
| `--min-visibility` |  | lowest visibility included: published or public. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [proptree](../../docs/wiki/proptree.md).

### protocol

Registers draglint:// so a chart row opens its line in RAD Studio; a GUI helper exe, no PowerShell.

```text
drag-lint protocol register [--handler <drag-lint-open.exe>] [--dry-run] [--force] (HKCU\Software\Classes\draglint -> the handler; --force accepts a *-wt\ path or replaces a foreign registration)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--handler` | `<drag-lint-open.exe>` | the handler executable the protocol is registered for. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--force` |  | proceed even when the safety check would refuse (a running instance, an existing registration). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Click-to-source: the draglint:// handler](../../docs/wiki/Draglint-Protocol-Handler.md).

### purge-locals

A size escape hatch for an index database that has grown too large: it drops local-variable and parameter symbols and runs VACUUM to reclaim space.

```text
drag-lint purge-locals --db PATH [--json] (size escape hatch: drop skLocalVar/skParam symbols + VACUUM; call graph unchanged; re-inflated on next index)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [purge-locals](../../docs/wiki/purge-locals.md).

### query

Find a database field by its screen caption; every hit says which place it came from and where the field is shown, edited and used.

```text
drag-lint query --concept "<words>" [--place library,project,repository] [--links N] [--limit N] [--kind k,...] [--json] --db <db>
drag-lint query hints --db <file.sqlite> [--name <code>] [--rule <severity>]
drag-lint query find [--doc-tag X | --doc-contains Y | --decl-contains Z | --no-docs] [--kind K] [--name N] [--unit U] [--public] [--db ...]
drag-lint query implementors --target <IFoo|TFoo> --db <file.sqlite> [same flags] (alias of the implementors verb; --name is accepted for --target)
drag-lint query ancestors --name <type> [--of <ancestor>] [--db ...] [--json] (transitive class/interface hierarchy)
drag-lint query border-links [--candidates] --group <name|x.groupproj|all> [--qname <protocol|Unit.TEnum|Unit.CONSTANT|Unit.PREFIX*>] [--name <constant>] [--only <states>] [--platform win32|win64] [--config <manifest>] [--json]
drag-lint query descendants --of <ancestor> [--db ...] [--json] (the REVERSE of ancestors: every CLASS descending from <ancestor>, across all scanned DBs. Derived INTERFACES are deliberately excluded -- this backs the conversion editor's class pickers. exit 1 = no such ancestor)
drag-lint query find-callers --name <callee-name> [--context N] [--resolved] [--calls-only] [--dl-only] [--db ...] [--json]
drag-lint query regions [--in <path|tail|mask>] [--region <id|key|mask>] [--list] [--db ...] [--json]
drag-lint query type-usage --in <file.pas> (--names A,B,C | --names-file <f>) [--db ...] [--json]
drag-lint query typecat --name <type> [--db ...] [--json] (resolve type category: float/string/class/interface/...)
drag-lint query unit-usage --unit <UnitName> [--in <file.pas>] [--db ...] [--json] [--limit N]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--concept` | `<words>` | search by concept, a few words describing the meaning. |  |
| `--place` | `<list>` | where a new unit may live: library, project or repository; default: all three are searched. |  |
| `--links` | `N` | number of links followed. |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--kind` | `<k,...>` | limit to one symbol kind (class, record, interface, function, procedure, method, property, field, const, type, unit...). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--db` |  | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--name-like` | `<substring>` | only names containing this text. |  |
| `--name` | `<code>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--rule` | `<severity>` | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--doc-tag` | `X` | only symbols whose documentation carries this tag. |  |
| `--doc-contains` | `Y` | only symbols whose documentation contains this text. |  |
| `--decl-contains` | `Z` | only symbols whose declaration contains this text. |  |
| `--no-docs` |  | leave the documentation text out of the result. |  |
| `--unit` | `U` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--public` |  | only public and published symbols. |  |
| `--target` | `<IFoo\|TFoo>` | the symbol, type or unit the command asks about. |  |
| `--case-sensitive` |  | match case exactly; default: case-insensitive. |  |
| `--exact` |  | match the name exactly (no prefix or substring match). |  |
| `--substring` |  | match the name as a substring. |  |
| `--any-order` |  | match the words in any order. |  |
| `--of` | `<ancestor>` | the ancestor type whose descendants (or the descendant whose ancestors) are listed. |  |
| `--group` | `<name\|x.groupproj\|all>` | the projects to ask: a group of the manifest, a .groupproj, or all project sections. |  |
| `--qname` | `<protocol\|Unit.TEnum\|Unit.CONSTANT\|Unit.PREFIX*>` | a protocol of the manifest, an enum, one constant, or the constants of a unit whose names begin alike; without it all declared protocols. |  |
| `--only` | `<states>` | comma list of linked, no-handler, no-sender, same-side, unused; default all but unused. |  |
| `--candidates` |  | list likely protocols, with the evidence and the line for the manifest, instead of links; not with --qname, --name or --only. |  |
| `--platform` | `win32\|win64` | the platform of a .groupproj member. |  |
| `--config` | `<manifest>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--force32` |  | check the size of the index as the 32-bit engine does: a warning on stderr when it is over the limit. |  |
| `--format` | `json` | the same as --json. |  |
| `--size-guard-mb` | `<N>` | the size in MB from which that warning comes. |  |
| `--calls-only` |  | list calls only: leave out sites that only take the routine's address (also .dfm event and component bindings, and [callback] rows under --resolved). |  |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--context` | `N` | number of context lines shown around each hit. |  |
| `--resolved` |  | precise callers via resolved call_edges (grouped by target, certain\|ambiguous); a PROPERTY/FIELD name lists its bound accesses [certain, read\|write]; an ENUM VALUE name lists each bound read [certain, read] (resolver 1.6.0-alpha) |  |
| `--in` | `<file>` | with --group: ask about the symbol at --line and --col of this file. |  |
| `--line` | `N` | line of the place, counted from 1. |  |
| `--col` | `N` | column of the place, counted from 1. |  |
| `--receiver-type` | `<type\|qname\|mask>` | only calls whose receiver has this type (type name, qualified name or mask). |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--no-create` |  | do not create the index when it is missing; report instead. |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--region` | `<id\|key\|mask>` | the region to select: an id, a key or a mask. |  |
| `--list` |  | list the available entries and exit; nothing else runs. |  |
| `--scm` | `"<query>"\|@<file>` | a tree-sitter query, or @ and the file that holds it. |  |
| `--pattern` | `<name>` | a ready-made query: call, call-inside-except, call-inside-finally, call-inside-loop, call-inside-with, assignment. |  |
| `--no-preprocess` |  | search inactive conditional branches too. |  |
| `--text` | `"<phrase>"` | phrase searched for in messages, captions and SQL error strings. |  |
| `--near` | `<QName>` | the symbol the search is centred on. |  |
| `--hops` | `1..3` | how many hops to follow (1 to 3). |  |
| `--hops-uses` |  | count hops over uses edges. |  |
| `--near-boost` |  | rank results near the given symbol higher. |  |
| `--names` | `A` | comma list of names the command is limited to. |  |
| `--names-file` | `<f>` | file with the names, one per line. |  |

Described in:

* [query --concept: captions, places and field links](../../docs/wiki/caption-concepts.md)
* [Compiler Hints](../../docs/wiki/Compiler-Hints.md)
* [query --concept](../../docs/wiki/concept-search.md)
* [Find Undocumented (public)](../../docs/wiki/Find-Undocumented-public.md)
* [Interface Implementors Report](../../docs/wiki/interface-implementors.md)
* [query](../../docs/wiki/query.md)
* [query ancestors](../../docs/wiki/query-ancestors.md)
* [query border-links](../../docs/wiki/query-border-links.md)
* [query descendants](../../docs/wiki/query-descendants.md)
* [query find-callers](../../docs/wiki/query-find-callers.md)
* [query --kind --all](../../docs/wiki/query-kind-all.md)
* [query --name-like](../../docs/wiki/query-name-like.md)
* [query regions](../../docs/wiki/query-regions.md)
* [query --scm and --pattern](../../docs/wiki/query-scm.md)
* [query --text --near](../../docs/wiki/query-text-near.md)
* [query type-usage](../../docs/wiki/query-type-usage.md)
* [query typecat](../../docs/wiki/query-typecat.md)
* [query unit-usage](../../docs/wiki/query-unit-usage.md)
* [Symbol Search](../../docs/wiki/Symbol-Search.md)
* [Per-host bindings for refs in a shared include](../../docs/wiki/inc-indexing.md)

### reconcile-project

Lists every unit a project uses that is neither a project member nor in the library, judges each one (project unit or third-party) and fixes it either way.

```text
drag-lint reconcile-project <App.dpr|.dproj> [--apply] [--to project|library] [--only <unit,...>] [--db <db>] [--full] [--json] [--config <path>] - sync project member list; flag stale used units. --only restricts MISSING (and therefore --apply) to a reviewed selection, so a dry run with --only previews exactly what --apply would write. --json carries `applied` (the OUTCOME, false when --apply had nothing to write) plus `backups` and `edited` when --apply is passed. MISSING = used units neither listed nor in the library (registry library path or the manifest library section's include); each is judged by the project's own roots: project unit (fix --apply) or third-party (fix --apply --to library, which adds its folder to that include in --config or the exe-dir drag-lint.json, .bak first). --json items carry owner, suggestedFix and folder
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--to` | `project\|library` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--only` | `<unit,...>` | run only the named sections (comma list of project or manifest section names). |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--full` |  | do the complete job instead of the incremental one (slower, ignores cached results). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--config` | `<path>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--build-config` | `<Release\|Debug\|name>` | build configuration (Debug, Release or a custom name) whose defines and paths are used when the project is parsed; default: the project's active one. |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--unused-files` |  | list the .pas files of the folder that no project compiles, with the reason; read only. |  |
| `--project` | `<App.dproj>` | the project you ask for: files that only other projects compile are listed apart. |  |

Described in:

* [Reconcile Project Members (.dpr/.dproj)](../../docs/wiki/Reconcile-Project-Members-dpr-dproj.md)
* [Library path of the project's Delphi](../../docs/wiki/target-bds-library-path.md)
* [Files that no project uses](../../docs/wiki/unused-files.md)

### refresh-findings

Recompiles every unit of a project (a forced full build, refresh-findings --full) and refreshes its stored compiler findings.

```text
drag-lint refresh-findings --project <X.dproj> [--db <db>] [--full] [--json] (recompile stale units + refresh compiler_findings; >=2 stale -> full build; no --db = the project's own DB)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--full` |  | do the complete job instead of the incremental one (slower, ignores cached results). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Full Compile Sweep](../../docs/wiki/Full-Compile-Sweep.md).

### register-project

Add a new project to the manifest so index --all and the IDE can see it.

```text
drag-lint register-project <file.dproj> [--name <Section>] [--apply] [--json] (add a NEW project to the manifest so index --all and the IDE can see it; dry-run without --apply)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<Section>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [register-project](../../docs/wiki/Features.md).

### rename

Renames a symbol across the whole indexed project; LSP rename: the renameCompileGate setting builds the edits on a scratch mirror first (1.66).

```text
drag-lint rename --kind symbol --name <QName> --to <New> [--json] [--plan|--apply|--no-backup] [--project <X.dproj>] [--library-db <lib>] --db <db> - cross-unit rename, proved per occurrence; --apply passes the compile gate
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--kind` |  | limit to one symbol kind (class, record, interface, function, procedure, method, property, field, const, type, unit...). |  |
| `--name` | `<QName>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--to` | `<New>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--library-db` | `<lib>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--no-compile` |  | do not run the compiler at all; the edit is written unchecked. |  |
| `--qname` | `<Foo.TBar.Baz>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--in` | `<F>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--line` | `<L>` | line number (1-based) of the position the command works on. |  |
| `--col` | `<C>` | column number (1-based) of the position the command works on. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--also-project` | `<Y.dproj>` | another project that is changed and built too, although no index holds it; repeatable, or several separated by a semicolon. |  |
| `--verify-edits` |  | compile-check each edit and roll back one that breaks the build. |  |
| `--verify-strict` |  | treat any compiler warning of the edited unit as a failure of the edit. |  |
| `--delphi-lsp-config` | `<file>` | a .delphilsp.json file passed to DelphiLSP instead of the one found next to the project. |  |
| `--max-dependants` | `<n>` | refuse the edit when more than this many units depend on the symbol; default: the verb's own. |  |
| `--timeout-ms` | `<n>` | milliseconds the command waits for DelphiLSP before it gives up on that question; default: the verb's own. |  |
| `--delphi-lsp` | `<exe>` | full path of the DelphiLSP.exe to use; default: found in the RAD Studio bin folder. |  |
| `--delphi-lsp-bits` | `32\|64` | use the 32 or 64 bit DelphiLSP of the install; default: the bitness of drag-lint itself. |  |
| `--trace` | `<file>` | write a detailed trace of the run to this file, for a bug report. |  |

Described in:

* [Rename Symbol](../../docs/wiki/Rename-Symbol.md)
* [Rename a whole unit](../../docs/wiki/Rename-Unit.md)
* [--verify-edits: compile check before a rename or fix is written](../../docs/wiki/verify-before-write.md)

### repo

Reports columns, fields and properties that are really enums, scored from code, DFMs, the repository and the database; read only.

```text
drag-lint repo <init|info|import-fb|seed-fb|refresh-schema|backup|restore|gen-memtable|gen-param-array|gen-orm|update-orm|upgrade-orm-headers|gen-dataservice|migrate|check|paths|gen-const|check-const|read-dfm> (--repo <file> | --project <project file>) [--connection "<Firebird connection string>"] [--ddl <file.sql>[;...]] [--select <file>] [--in <file>] [--output <file>] [--name <Name>] [--replace] [--apply] [--dry-run] [--json] [--unit <UnitName>] [--datamodule <Name>] [--unit-file <file.pas>] [--dfm <file.dfm>[;...]] [--dataset <Name>] [--direction dfm-to-repo] [--from <table>] [--to <table>] [--depth <n>] [--stats] [--format text|sql|zip] [--db <project index>] [--library-db <library index>]   (the field repository: one SQLite file per database; Firebird is only read; gen-param-array needs no repository)
drag-lint repo enum-candidates --db <index> [--db <index> ...] [--project <x.dproj>] [--repo <file.dlrepo>] [--connection "<firebird>"] [--fields "A,B"] [--json] [--output <file>]
drag-lint repo enum-gen [--in <enum-candidates.json> | --db <index> ... | --project <x.dproj>] [--repo <file.dlrepo>] [--connection "<firebird>"] [--fields "A,B"] [--legacy <file.pas|dir> ...] [--output <Unit.pas>]
drag-lint repo init (--repo <file> | --project <project file>) (create an empty field repository; exit 1 when the file exists)
drag-lint repo info (--repo <file> | --project <project file>) [--json|--format json] (path, schema version, rows per table, DL_META keys; 2.6: one line domain binding: <DOMAIN> = ... per saved --domain-bind, with --json the array domainBindings; 2.9: the events per side, with --json the object eventSides; exit 1 when not a repository)
drag-lint repo import-fb --connection "<Firebird connection string>" (--repo <file> | --project <project file>) [--replace] (copy the FIB$ registry tables; ALIGNMENT -2 becomes NULL; read-only on Firebird; --replace writes a before-import text backup first; exit 1 failure, 2 schema drift)
drag-lint repo seed-fb (--connection "<Firebird connection string>" | --ddl <file.sql>[;...] [--ddl ...]) (--repo <file> | --project <project file>) [--apply | --select <id file>] [--json] (fill an EMPTY repository from the Firebird schema or a DDL script; prints the change set and writes nothing unless --apply or --select; read-only on Firebird)
drag-lint repo refresh-schema (--connection "<Firebird connection string>" | --ddl <file.sql>[;...] [--ddl ...]) (--repo <file> | --project <project file>) [--apply | --select <id file>] [--json] (re-read the schema into a filled repository as a change set: new and changed values are checked, vanished ones are unchecked deletes; hand-edited columns are never touched; 2.12: one line per column says what changed, for example BIGINT -> SMALLINT, and a VAR_TYPE set by hand stays while the column keeps its type; no --apply = dry run; --select <id file> writes exactly the listed ids; schema 8: also column position, own default, COMPUTED BY, identity, precision, charset, collation, COMMENT ON text, CHECK text, constraint index, sequence options, tables (global temporary, external) and indices, then DL_META schema_facts_version = 8 once every fact change is applied)
drag-lint repo import-fields --kind <k> (--conn-file <file.json> | --conn-env <VAR>) [--password-stdin] [--table <T>[,...]] [--table-prefix <P>] [--zone <Z>] [--text-size <T.F|DOMAIN>=<n|text|none>[,...]] (--repo <file> | --project <project file>) [--apply | --select <id file>] [--json] (experimental: fill or refresh the repository from the tables a data module describes (cap field-meta: csv, excel, paradox): the same change set as refresh-schema, dry run by default; names normalised to UPPER_CASE identifiers; no row data moves; a kind without field-meta, e.g. firebird, is refused E_CAP_MISSING; exit 0 done, 1 failure, 2 refused)
drag-lint repo backup (--repo <file> | --project <project file>) [--format text|sql|zip] [--output <file>] (write a backup of the field repository: text = the diffable text file (the default, <repo>.txt), sql = an SQL script of the DDL and one INSERT per row (<repo>.sql), zip = a zip of a consistent copy of the repository file (<repo>.zip); a backup of the DATABASE is repo backup --connection)
drag-lint repo restore --in <backup file> (--repo <file> | --project <project file>) [--format text|sql|zip] [--replace] (create the repository when missing; give the --format the file was written in; a malformed or damaged backup prints a message, exits 2 and changes nothing) A #DLREPO 7 or 8 text backup restores into the current schema (9, 1.67).
drag-lint repo gen-memtable --in <csv file> [--name <Name>] [--output <file>] (Pascal source that builds the fields of a TFDMemTable from a field-definition CSV; exit 2 on a bad CSV)
drag-lint repo gen-param-array (--in <unit.pas> [--dfm <file>] | --project <X.dproj> --all [--only <unit,...>]) [--query <Name>] [--table <Name>] [--step-size <n>] [--progress-form <Form>] [--prepare-queries] [--plan | --apply --project <X.dproj> [--no-backup] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project]] [--json] (FireDAC Array-DML loop from the unit's DFM, inserted as a braced comment before the final end., between two // region DL-PARAM-ARRAY marks (2.10): the same input again changes nothing (up-to-date), another input replaces the block, a block changed by hand is kept and the unit refused (edited-block, exit 1); no flag prints the block, --plan the diff, --apply writes through ONE compile gate; --prepare-queries first does the IDE assistant's query preparation (each SELECT TFDQuery gets its TFDUpdateSQL INSERT SQL, ObjectView=False, no CachedUpdates; update object / schema adapter renamed ZZZ* (parked, not deleted, so it can be restored), persistent fields removed with their declarations; .dfm + .pas diffs in --plan, both written through the gate); exit 1 a unit refused or no block, 2 bad flags or a baseline that does not build)
drag-lint repo gen-orm (--repo <file> | --project <project file>) --code-dir <folder> [--table <T,...>] [--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."] [--stream-form both|services|binary] [--base-units on|off] [--begin-end on|off] [--field-labels on|off] [--field-events on|off] [--save] [--db <index>] [--library-db <db>] [--json] [--apply [--no-backup] [--run-dir <folder> | --no-manifest]] (2.16: --field-labels on puts the labels of the repository as attributes into the row classes; 2.9: --field-events on writes stored field events marked server or both into the units: Calc<Field>, CalcFields and EventRow into Tmc<T>, Validate<Field> and the other events into u<T>_SERVER, ValidateRow before every Save; off removes them; a method changed by hand is kept and named; 2.10: new units have the binary form only, --stream-form both adds Writer / Reader (MStreams); --base-units on also writes the small public base units the classes need (binary form, no design-time pair); new i<T>.PAS + u<T>.PAS ORM units per repository table; 2.0: the u units are runtime units and declare no Register -- gen-orm writes one design-time pair with them, uMicOrmRegister.PAS (the only Register: one RegisterComponents call over every Tmc<T> of the folder, a unit that still registers itself left to do so) and the design-only package dclMicOrm.dpk (requires rtl, vcl, dbrtl, FireDAC*; contains uMicOrmRegister and every i / u unit; no runtime ORM package exists); --db / --library-db: each uses clause lists the unit the index says declares a symbol, the generator's table where it does not know; dry run prints the diff, --apply writes 7-bit ASCII, an existing file is first copied to <file>.BCKn; prints add to project: per new file; 1.65: an enumeration column (ISENUM) starts at Low(T), streams as its byte via DefineProperties (DB-RAD regions 16 / 17) and is stored as a byte (AsByte) or an integer (any other FIELD_AS_TYPE); 1.66: every u<T> also gets BinWrite / BinRead for the binary object format (DB-RAD regions 18 / 19: one TMicBinaryWriter call per column in name order, BinRead its mirror; an enumeration is one byte, ToByte / FromByte; 1.67: region 19 reads an enumeration with AReader.ReadEnumByte<TEnum>('X'), never TEnum.FromByte); 1.67: the DefineProperties handlers of an enumeration column are Read<X>Byte / Write<X>Byte with X = the column name without '_' (the stream property stays '<column>Byte'); TDate / TTime columns go through TDateTime(fX) in regions 10 / 11 (1.66); --json (1.65): one JSON plan document on stdout whatever the exit code -- verb, apply, units[] (file, kind, regions[{id, differing_lines}], uses[], diff on a dry run), skipped[{text, refused}], summary {new, changed, unchanged, skipped, refused, written}.) A dataset home (@<Form>.<Dataset>, schema 9, 1.67) is never generated.
drag-lint repo update-orm (--repo <file> | --project <project file>) --code-dir <folder> [--server-dir <folder>] [--client-dir <folder>] [--table <T,...>] [--save-form legacy|current] [--timestamp-bind <Unit>.<Routine>|none] [--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."] [--stream-form both|services|binary] [--base-units on|off] [--begin-end on|off] [--field-labels on|off] [--new-key-reply] [--clean-uses] [--list-delete] [--field-events on|off] [--save] [--overwrite-edited <id,...|all>] [--legacy-exit-codes] [--db <index>] [--library-db <db>] [--json] [--apply [--no-backup] [--run-dir <folder> | --no-manifest]] (2.18: --clean-uses takes the units that neither the generated nor the hand-written code needs out of the uses clauses: it finds the index of --project and the library index of its platform and stops with exit 1 when there is no index; a unit that runs code when the program starts is kept and listed; 2.16: --field-labels on puts the labels of the repository as attributes into the row classes, off takes them out, without it every unit keeps what it has and a label that differs is named; 2.15: --list-delete gives the server units of the tables that are written already List and Delete (needs --server-dir); 2.9: --field-events on writes stored field events marked server or both into the units: Calc<Field>, CalcFields and EventRow into Tmc<T>, Validate<Field> and the other events into u<T>_SERVER, ValidateRow before every Save; off removes them; a method changed by hand is kept and named; 2.10: without --stream-form every existing unit keeps the form it has, the output counts the older ones; 2.7: --stream-form binary removes Writer / Reader (regions 10 / 11) and MStreams from existing units, services changes only the data services; methods with hand code stay and are named, exit 4; rewrites ONLY the DB-RAD regions of the existing i/u/_SERVER/_CLIENT units, every other byte kept -- except, with --db / --library-db, the uses clauses: a needed unit is added (uses +X), a unit nothing needs is removed (uses -X; 2.4: any unit the index or the generator's table knows, not only the TableTools ones (a unit no index knows is kept); a unit linked for its initialization (FireDAC.Phys*, Vcl.Imaging.*) and System.SysUtils in a unit with statements are kept) only when every name the unit uses resolves and none needs it; without --db the unit regions 10 / 11 call (uMicStreamFields) is still added, nothing is removed and the run prints uses clauses not cleaned: no index (--db) once; and a clause holding {$IFDEF} or a comment is edited entry by entry (2.0): comments and conditional blocks stay where they are, and a unit whose comment may belong to another unit, or that sits in a conditional block, is kept and listed as uses ?-X (kept: why); a region of an id it does not generate (DB-RAD 99) is hand code and kept; a unit whose markers cannot be trusted is REFUSED and left unchanged, the others are written, exit 5 with --apply (a dry run lists them, exit 0); 2.6: when a kept region or a refused unit needs the same change as another region of the table's i/u/_SERVER/_CLIENT units, none of them is written and one REFUSED, the unit set of table line says which region, why and what to do (exit 5); hand code outside the regions that uses a member no longer generated (AssignI) is listed as hand code <file>(<line>) and changes no exit code; --legacy-exit-codes: 1 in place of 4 and 5, as up to 2.5; each regenerated start marker carries the hash of its body (a legacy marker gets one on its first write), and a region whose body no longer matches its hash is hand-edited: kept and listed as REFUSED region (exit 4 with --apply) unless --overwrite-edited names it or all, or you answer YES at the console question (asked only when stdin is a console); 2.12: without --save-form each unit keeps the form it has, and the run lists the properties that are new, gone or of another type and the hand code that uses one; 2.12: a NextID of a server unit written up to 2.11 that reads its number before the command has fetched it (an access violation) is repaired in every unit of --code-dir and --server-dir, with --table in the units of these tables, and shown as NextID, line <n>; another form of it is listed as hand code; --save-form legacy = the FIELD_AS_TYPE parameter binding that existing generated units carry, current = TableTools 2026-05-19 .Value / .AsWideMemo / Set1Byte / NULL-timestamp Clear; 2.5: an enumeration of a one-byte (BINARY(1)) column is bound with Set1Byte in BOTH forms -- save and the Load key -- since .AsByte raises FireDAC [Stan]-19 on such a parameter, and the older .AsByte:= Obj.X.ToByte line of a region without a hash is read as generator output and replaced; 2.5: --timestamp-bind <Unit>.<Routine> (opt-in) binds each TSQLTimeStamp parameter of region 9 with <Routine>(QRYSave.Params[n], Obj.X) and adds <Unit> to the uses clause, and an unhashed region 9 already calling it is no longer hand code; --save (with --apply) stores the value as the repository setting timestamp_bind, which every later update-orm / gen-dataservice run without the option uses; 2.6: --domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..." (repeatable; keys type, read, write, same, reset, save, or <DOMAIN>:none) gives every column of a domain a property type of your own (stored value in X_Stored), a reset function or a save routine; --save (with --apply) keeps it; --timestamp-bind none overrides it for one run (with --save it clears the setting); with neither option nor setting update-orm REFUSES a unit whose region 9 already calls a bind routine instead of reverting it to .AsSQLTimeStamp; 1.65: a u<T> unit of a table with an enumeration column that lacks region 16 / 17 (DefineProperties + Read/Write<X>Byte) gets them -- region 16 after the AssignTo declaration, region 17 behind the AssignTo body (else after the end of Initialize) -- so stored False on the enumeration is never written without the byte stream; when a place is missing the unit keeps its identifier stream (no stored False) and the run lists 'skipped <file>: regions 16 / 17 not inserted: <why>' (not a REFUSED, exit unchanged); 1.66: a u<T> unit of any table that lacks region 18 / 19 (BinWrite / BinRead) gets them -- region 18 behind region 16 or else the AssignTo declaration, region 19 behind region 17 or else the end of Initialize -- and ', uMicBinaryStream' behind the last unit of its interface uses clause; a class that declares BinWrite / BinRead itself (a hand-written prototype), a missing place or a uses clause holding a compiler directive or a path gets nothing (comments there do not count) and the run lists 'skipped <file>: regions 18 / 19 not inserted: <why>' (not a REFUSED, exit unchanged); 1.66: a region WITHOUT a hash whose body holds a line no generator form writes (hand code; legacy generator output under the OrmLegacyForm equivalences and the named TableTools line forms is not) is kept and listed 'REFUSED region <id>, hand code in a region without a hash (...)'; --overwrite-edited <id> overwrites it; --json (1.65): one JSON plan document on stdout whatever the exit code -- verb, apply, units[] (file, kind, regions[{id, differing_lines}], uses[], diff on a dry run), skipped[{text, refused}], summary {new, changed, unchanged, skipped, refused, written}.)
drag-lint repo upgrade-orm-headers (--repo <file> | --project <project file>) --code-dir <folder> [--table <T,...>] [--fix-callers --db <index>] [--json] [--apply [--no-backup] [--run-dir <folder> | --no-manifest]] (one-time, 1.54: replaces the generated with-header of Assign / AssignTo and the unused Reader locals in the existing u<T> units, and AssignI by the overloaded Assign in each i<T> + u<T> pair (both units or neither); dry-run diff unless --apply; a hand-edited header or pair is listed and left alone; every remaining call of AssignI is listed as file(line); --fix-callers --db <index> (1.66): also rewrites the calls of AssignI that the index (built before the upgrade) resolves onto a converted pair's Tmc<T> / Imc<T> (find-callers --receiver-type), in any file, each listed as caller L:C AssignI -> Assign (type) in the dry run; other receivers and untyped calls stay, and a file whose sites no longer read AssignI( is left alone and listed as stale; run repo update-orm as well, it rewrites the regions; --json (1.65): one JSON plan document on stdout whatever the exit code -- verb, apply, units[] (file, kind, regions[{id, differing_lines}], uses[], diff on a dry run), skipped[{text, refused}], summary {new, changed, unchanged, skipped, refused, written}.)
drag-lint repo gen-dataservice (--repo <file> | --project <project file>) --server-dir <folder> [--client-dir <folder>] [--code-dir <folder>] [--table <T,...>] [--save-form legacy|current] [--timestamp-bind <Unit>.<Routine>|none] [--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."] [--stream-form both|services|binary] [--base-units on|off] [--begin-end on|off] [--new-key-reply] [--list-delete] [--field-events on|off] [--save] [--db <index>] [--library-db <db>] [--json] [--apply [--no-backup] [--run-dir <folder> | --no-manifest]] (2.9: --field-events on writes stored field events marked server or both into the units: Calc<Field>, CalcFields and EventRow into Tmc<T>, Validate<Field> and the other events into u<T>_SERVER, ValidateRow before every Save; off removes them; a method changed by hand is kept and named; 2.14: without --client-dir only the server units are written; --list-delete gives the server units List(filter, values, rows) and Delete(object) through unit uMicServerListService; a unit that has them keeps them; 2.10: the object is sent with WriteTo / ReadFrom, with --stream-form both through Writer / Reader; --base-units on writes the server units and their public base units only, --client-dir is not needed; new u<T>_SERVER.PAS + u<T>_CLIENT.PAS per table and the two DI container units (1.67: the server DI unit is unit uDIContainerConfig; 2.11: the client one is unit uDIContainerConfig_Client); the base units uMicServerDataService / uMicClientDataService only when absent from their target folder, from --code-dir (the shared COMMON folder) and from the index: a customised copy is never overwritten, a skipped one is listed; --db / --library-db: uses clauses from the index, as gen-orm; prints add to project: per new file; --json (1.65): one JSON plan document on stdout whatever the exit code -- verb, apply, units[] (file, kind, regions[{id, differing_lines}], uses[], diff on a dry run), skipped[{text, refused}], summary {new, changed, unchanged, skipped, refused, written}.) A dataset home (@<Form>.<Dataset>, schema 9, 1.67) is never generated.
drag-lint repo migrate (--repo <file> | --project <project file>) [--undo] [--apply] (schema 1 .. 14 -> 15: 15 adds DL_FIELDS_INFO.LONG_LABEL and SENSITIVE (repo long-label, repo sensitive, 2.15); 14 adds DL_DATASET_EVENTS (the events of a dataset such as BeforePost, 2.9); 13 adds DL_EVENT_SIDES (which side runs a stored event, 2.9) with the sides of the rule; 12 adds DL_DATASET_ORIGINS (what fills a lookup cache, 2.0) and widens DL_FIELDS_INFO.DESTTABLE from 35 to 68 characters; 11 adds DL_GRID_VIEW_EVENTS (the code of grid view events, 1.69); 10 adds DL_FIELD_PROVENANCE (repo reconcile, 1.69); 9 adds DL_DATASET_HOMES (dataset homes, 1.67); 8 adds DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES and the schema-8 fact columns of DL_FIELDS_INFO, DL_DOMAINS, DL_CONSTRAINTS, DL_GENERATORS, DL_ENUMVALUES, DL_DATASETS_INFO and DL_ERROR_MESSAGES, from schema 6 also DL_GRID_CONTAINERS (bands / layout groups), DL_FIELDS_INFO.LOOKUP_DATASET / LOOKUP_CACHE / FIELD_PROPS and DL_GRID_COLUMNS.CONTAINER_NAME / ROW_INDEX / COL_INDEX / LAYOUT, from schema 5 also DL_FIELDS_INFO.UNBOUND_KIND and DL_GRID_COLUMNS.VIEW_CLASS / CAPTION / WIDTH / EVENT_NAMES, from schema 4 also DL_FIELDS_INFO.NOTES / DERIVED_KIND and DL_GRID_COLUMNS.PROPERTIES_CLASS_NAME / PROPERTIES, from schema 3 also DL_RELATIONS, DL_RELATION_COLUMNS and DL_FIELD_INPUTS (cross-table fields), from schema 2 also the event columns of DL_FIELDS_INFO and DL_GRID_COLUMNS, from schema 1 also CALC_BODY, DL_LAYOUT_EVENTS, DL_EXCEPTIONS, the schema-fact tables and FIELD_KIND 2 for ISCALCULATED rows; ALIGNMENT -2 becomes NULL; no --apply = dry run that changes no byte; --apply writes <repo>.before-migrate-<yyyymmdd-hhnnss>.txt first; a schema-15 file prints already at schema 15; the rows of every table are counted before and after, a difference writes nothing; --undo takes a schema-15 file back to schema 14 for a drag-lint before 2.15 and says how many long labels and marks get lost, dry run unless --apply, <repo>.before-undo-<yyyymmdd-hhnnss>.txt first; no other command changes the schema of a file)
drag-lint repo check (--repo <file> | --project <project file>) [--dfm <file.dfm>[;...]] [--json] (read-only: FIELD_KIND vs ISCALCULATED/ISLOOKUP, lookup wiring, calc and event macros, dependency cycles, ALIGNMENT, layout-event and grid-column rows; schema 4: {{ALIAS.FIELD}} inputs, their paths and bindings, relations and their parent keys; schema 8: indices and their segments, identity and computed columns, table kinds, CHECK text; schema 9: dataset-home-missing (WARN: the DFM of a dataset home is gone or no longer has the dataset; rows never deleted); schema 10: provenance-orphan; schema 11: view-event-unknown / view-event-empty (ERROR), view-event-orphan (WARN: no stored column of the view); 1.70: calc-order (WARN: a hand-written OnCalcFields handler of a --dfm form or of a dataset home last assigns a calc field before it first assigns a field its CALC_BODY reads; 2.0: or reads a calc field before it assigns it, also with no stored CALC_BODY; code in DLFR regions does not count); schema 12 (2.0): lookup-origin-unknown (NOTE: a lookup field uses a memory table and nothing is known about what fills it); exit 0 clean or notes only, 1 findings)
drag-lint repo paths (--from <table> --to <table> | --stats) [--depth <n>] (--repo <file> | --project <project file>) [--json] (read-only, 1.55: the relation paths from a home table UP to a parent table within --depth steps (default 3): FKs onto a PK / UNIQUE of the schema facts plus confirmed FORM / HAND relations; a parent with no key is never an edge; each path with its default input alias (TABLE, TABLE_2, ...) and the rule that chooses it: stored IS_DEFAULT, exactly one path, or ambiguous (asked once, never chosen by data); --stats instead counts the reachable and ambiguous table pairs at depth 1..n; exit 0 listed, 1 no path, 2 usage)
drag-lint repo gen-const (--repo <file> | --project <project file>) [--unit <UnitName>] --output <file.pas> [--table <T,...>] [--datamodule <Name>] [--dry-run] (the repository as ONE read-only Pascal unit shared by SERVER and CLIENT: constant record arrays per table; with --datamodule <Name> instead a data module unit plus its .dfm whose TFDMemTables open PRE-FILLED and read only, no fill code; default tables DL_FIELDS_INFO, DL_DATASETS_INFO, DL_ENUMVALUES, DL_ERROR_MESSAGES; writes only --output and the .dfm beside it; exit 2 on a bad --table / --unit / --datamodule / --output) A dataset home (@<Form>.<Dataset>, schema 9, 1.67) is never generated.
drag-lint repo check-const (--repo <file> | --project <project file>) --unit-file <file.pas> (does a unit written by gen-const still match the repository? exit 0 current, 1 stale naming the changed tables or the edited form, 2 the check could not be made; a pre-build step)
drag-lint repo gen-orm-tests (--repo <file> | --project <project file>) --tests-dir <folder> [--table <T,...>] [--domain-bind "<DOMAIN>:<key>=<Unit>.<Name>;..."] [--stream-form both|services|binary] [--base-units on|off] [--begin-end on|off] [--apply [--no-backup]] (2.10: --stream-form both adds the MStreams test; 1.66, 1.67: per table one DUnitX unit Test.BinRoundTrip.<T>.pas -- fixture class TOrmFixture<T> (Fill: every stored column a named value of its own; FirstDiff: the first column that differs, doubles / timestamps bit for bit); TBinRoundTrip<T>Tests: FilledRoundTrip, DefaultsOverwriteFilled, TruncatedStreamRaises, FirstDiffNamesEachColumn (BinWrite -> BinRead, regions 18 / 19); TOrmObject<T>Tests: MStreamsRoundTrip (Writer / Reader, regions 10 / 11), ComponentRoundTrip (WriteComponent / ReadComponent), AssignCopiesEveryColumn, AssignSharesNoObject (region 4), AssignInterfaceIsDeepCopy (region 5), InitializeResetsEveryColumn (region 3); NoStoredColumnStreamsNothing for a table without a stored column. Per keyed table also Test.ServerLoad.<T>.pas: TDataService_<T>_SERVER on the test project's uOrmTestDb (OrmTestThreadStorage / OrmTestLog on a TEST database -- the tests write): LoadMissLeavesObjectUnchanged and, with a nullable non-key column, NullSurvivesLoadSave in DUnitX category OrmNull (owner decision H6 open). Dry run unless --apply; prints 'add to project: <file>' per new unit; 'skipped <file>: column <C> has no Binary form (VAR_TYPE <V>); ...' and 'skipped <file>: no SERVER Load test: <why>' (no key, or a key that is not an integer / string). Exit 1 without --tests-dir <existing folder> or for an unknown table.)
drag-lint repo gen-calc --dfm <file.dfm> [--unit <file.pas>] [--dataset <Name>] [--apply | --select <file>] [--dry-run] [--json] (--repo <file> | --project <project file>)
drag-lint repo <gen-handlers|gen-maxlen|renumber-regions> (--repo <file> | --project <project file>) [--dfm <file.dfm>[;...]] [--dataset <Name>] [--code-dir <folder>] [--table <T,...>] [--in <file.pas>[;...]] [--apply] [--dry-run] [--json]
drag-lint repo gen-maxlen --code-dir <folder> [--table <T,...>] (--repo <file> | --project <project file>) [--apply] [--dry-run] [--json] (writes the <TABLE>_<FIELD>_MAXLEN constants into region DLFR 2a of each interface unit i<TABLE>.pas; no --apply = dry run; exit codes as gen-handlers)
drag-lint repo renumber-regions (--code-dir <folder> | --in <file.pas>[;...]) (--repo <file> | --project <project file>) [--apply] [--dry-run] [--json] (renames the numbered ORM region markers DB-RAD n to DLFR n, whole units only; update-orm reads both; no --apply = dry run; exit codes as gen-handlers)
drag-lint repo describe --table <T> (--repo <file> | --project <project file>) [--form <F> --view <V>] [--kinds <list>] [--field-marks] [--json [--event-sides]]
drag-lint repo adopt-regions (--repo <file> | --project <project file>) [--code-dir <folder>] [--server-dir <folder>] [--client-dir <folder>] [--table <T,...>] [--include-edited] [--json] [--apply [--no-backup] [--run-dir <folder> | --no-manifest]]
drag-lint repo alter-table --table <T> --direction repo-to-db --connection "<Firebird connection string>" (--repo <file> | --project <project file>) [--safe-path] [--rename <OLD=NEW[,...]>] [--order <A,B,...>] [--hook <name>] [--code-dir <folder>] [--server-dir <folder>] [--client-dir <folder>] [--select <id file>] [--apply] [--dry-run] [--backup-dir <folder>] [--backup-name <name>] [--max-rows <N>] [--verify <full|quick>] [--json]
drag-lint repo check-all (--repo <file> | --project <project file>) [--connection "<Firebird connection string>"] [--dfm <file.dfm>[;...] | --project-dfms --db <project index>] [--code-dir <dir>] [--server-dir <dir>] [--client-dir <dir>] [--unit-file <registry unit>] [--skip <part>[,...]] [--json] (2.14: the one check of a build server, read-only: do the repository, the database, the forms and the generated units agree? repository = repo check; database = the schema facts against the live database, read in a read-only transaction; forms = the values of repo reconcile that do not agree (fill, drift, tie, conflict, schemaDrift); units = the generated regions of the ORM and data-service units and, with --unit-file, the registry unit of repo gen-const. Exit 0 clean, 1 differences, 2 could not check; 2 wins, a part that compared nothing is 2, and a part without its input is 2 until --skip names it: repository, database, forms, units (quote the list in PowerShell). --json is one object repo-check-all/1 for every outcome)
drag-lint repo compare-db --connection "<first Firebird database>" --other-connection "<second Firebird database>" [--skip <kind>[,...]] [--json]
drag-lint repo copy-grid --dfm <file.dfm> [--unit <file.pas>] (--from <view> --to <view> [--event <name> [--from-column <col> [--to-column <col>]]] | --list [--from <view>]) (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo event-side (--repo <file> | --project <project file>) --list [--table <T>] [--dfm <form.dfm>] [--json] | --set <TABLE.FIELD.Event>=<side> (<TABLE.Event> for a dataset event) [--set ...] | --derive [--table <T>] [--apply]
drag-lint repo fib-readers (--db <index> | --project <project file>) [--all] [--json] [--output <file>]
drag-lint repo long-label (--repo <file> | --project <project file>) --list [--table <T>] [--json] | --set <TABLE.FIELD>=<text> [--set ...]
drag-lint repo sensitive (--repo <file> | --project <project file>) --list [--table <T>] [--json] | --set <TABLE.FIELD>=<kind> [--set ...]
drag-lint repo field-usage --fields "A,B,C" [--json] [--db <index> | --project <project file>]
drag-lint repo gen-events --dfm <file.dfm> [--unit <file.pas>] --to <view> [--from <form.view>] [--table <TABLE>] [--library-db <file>] (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo gen-fib-consumer (--repo <file> | --project <project file>) --table <DL_ or FIB$ table> [--mode const|dfm] [--unit <name>] [--datamodule <name>] --output <file.pas>
drag-lint repo gen-lookup-layer (--repo <file> | --project <project file>) --client-dir <folder> [--server-dir <folder>] [--impl none|orm] [--table <T,...>] [--apply [--no-backup]] [--json]
drag-lint repo read-dfm (--dfm <file.dfm>[;...] | --project-dfms --db <project index>) [--dataset <Name>] [--charset <name|none>] --direction dfm-to-repo (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json] [--db <project index>] (the persistent fields of a form's datasets as a change set: data, calc, lookup, internal-calc and aggregate fields, captions (2.14: also a caption only a grid column, a label, a check box, a layout item or a literal in the unit shows; it fills an empty caption, never changes one) / formats / widths, lookup wiring, OnCalcFields code as CALC_BODY with {{FIELD}} component macros, OnGetText / OnSetText / OnValidate / OnChange code and OnGetDisplayText / OnCustomDrawCell code of TcxGridDBTableView columns (2.0: every other column event of the 14 the forms of two large client/server app clients assign, and every event of a banded / layout column, into DL_LAYOUT_EVENTS, see repo read-grid), the column order of table and banded grid views and each column's in-place editor, PropertiesClassName and its Properties.* lines as the form has them (DL_GRID_COLUMNS; the editor needs schema 5, an older repository gets a warning); 1.69.1: the events of the grid VIEWS themselves into DL_GRID_VIEW_EVENTS (schema 11), the same rows and rules as repo read-grid, an inherited view included; code in generated DLFR regions (hashed or volatile) is not read back; needs a schema-4 repository or later (schema 7: also LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS of non-data fields); text or binary DFM, BDE or FireDAC; the table comes from UpdateTableName, TableName or a one-table SELECT, a join gives every field its own table, a calc reading several tables goes to the child end with {{ALIAS.FIELD}} inputs (alias = the table name) and DL_FIELD_INPUTS / DL_RELATIONS rows (the form's ON / WHERE joins choose the path; a join on a parent key with no FK is offered as a FORM relation, unchecked), a memory table takes the source of its AttachedTo or of a literal AttachTable / CloneCursor / CopyDataSet / CopyData / AppendData / Data := (cycle or two sources = unresolved), a link source, a lookup dataset and a grid's dataset that the module only inherits are read from the DFM of the ancestor form / data module (ancestor class from the unit beside the DFM, the one DFM of the same folder with that root class; not found or two = a warning, nothing picked), AttachTable(X.Table, ...) links to dataset X, an inherited dataset of an inherited form or module is itself read from the ancestor DFM (handler code from the unit of the form that states it), a module dmX.tblY that is not in the form's folder is found through the units the form's unit uses, in the project folder (nearest folder with a .dpr/.dproj/.dpk, up to three levels up) and below it, folders starting with __ or . left out, two candidates = a warning, nothing picked, anything else is listed as UNRESOLVED; with --dataset --json also lists the persistent fields and the repository fields of the table; --db <project index> = the index the lineage facts are read from: a persistent data field without a table column that code fills from other fields is proposed as insert DL_FIELDS_INFO T|F: derived(direct|aggregate); inputs {{..}} + insert DL_FIELD_INPUTS T|F||ALIAS, all unchecked (write them with --select), without it one warning lineage: skipped (no index); no --apply = dry run; exit 1 read / apply failure, 2 usage or a bad --select file) --project-dfms (1.67) reads every DFM the --db project index holds (dfm_objects), instead of a --dfm list. A dataset with no Firebird table (a memory table, a TTable / TQuery with no TableName and no SQL, or a dataset filled by CopyDataSet / AttachedTo from such a one) is read into a DATASET HOME (schema 9): its fields are DL_FIELDS_INFO rows of TABLE_NAME @<Form>.<Dataset>, one DL_DATASET_HOMES row names the form, dataset, class, DFM path, LINKED_FROM and FieldDefs; a home name over 68 characters is blocked, never truncated; a schema-8 repository skips them with one warning. Every other stated property of a data field (Required, EditMask, ReadOnly, Precision, Size of a non-string field; not Origin) goes to FIELD_PROPS. The grid columns of a view on a dataset with no table are stored under its dataset home, those of a view on a CopyDataSet / AttachedTo dataset under the linked table (1.67; before: no TABLE_NAME). A lookup field on a memory table (2.0, schema 12) stores the dataset home as DESTTABLE and one DL_DATASET_ORIGINS change: the source tables or SQL, the unit and routine that fills it and the fill pattern, traced in the --db project index; not found = unknown with the reason, never guessed. 2.9: a data field of a known table that the schema facts do not have is offered as add-column with the column type of its class and size, unchecked and never taken by all: select its id, then repo ddl or repo alter-table carry it out. 2.14: a class that a TFDQuery / TFDTable / TFDStoredProc states for a column and FireDAC would not give it is stored in FIELD_PROPS (ClassName = ...), the one write-dfm wrote before 2.14 only as an unchecked change; a string field that FireDAC refuses under the character set of the connection (--charset, else as the DFM states it) is named in a warning; calculated fields that need each other (A -> B -> A) are named in a warning.
drag-lint repo lookup-source (--table <T> | --form <file.dfm> | --tables) [--field <Dataset.Field>] (--repo <file> | --project <project file>) [--db <index>] [--server-unit <file>] [--explain] [--fail-on blocked|ranked] [--json]
drag-lint repo preview-change (--repo <file> | --project <project file>) --field <TABLE.FIELD> --change <kind>=<value> [--db <project index>] [--connection "<Firebird connection string>"] [--max-rows <n>] [--max-places <n>] [--json | --html] [--output <file>]
drag-lint repo read-grid --dfm <file.dfm> [--unit <file.pas>] [--from <view>] (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo read-origins (--repo <file> | --project <project file>) --db <project index> [--apply]
drag-lint repo read-orm --code-dir <folder> [--table <T,...>] (--repo <file> | --project <project file>) [--size <TABLE.FIELD>=<n>[,<scale>] ...] [--select <id file>] [--dry-run] [--json]
drag-lint repo regen-plan (--repo <file> | --project <project file>) [--source "<connection>"] [--seed-dir <folder of TABLE.csv>] [--select <id,...|all>] --output <plan dir> [--json]
drag-lint repo regen-verify --plan-dir <plan dir> --source "<connection>" --target "<connection>" [--for-swap [--backup-manifest <file>]] [--json]
drag-lint repo regen-build --plan-dir <plan dir> --target "<connection of a NEW local file>" [--source "<connection>"] [--seed-dir <folder of TABLE.csv>] [--apply | --discard] [--via-modules] [--json]
drag-lint repo ddl (--repo <file> | --project <project file>) --output <folder> [--phase 1|2|3] [--constraints-late] [--none-record "<TABLE>:<COLUMN>=<value>;..." [--save]] [--json]
drag-lint repo runtime-sources (--project <project file> | --db <project index>) [--json]
drag-lint repo setup-like --from <form.dfm> --dataset <name> [--view <grid view>|none] --to <form.dfm> [--to-dataset <name>] [--to-view <grid view>] [--table <dataset>=<table>] [--repo <file> | --project <project file>] [--charset <name|none>] [--library-db <file>] [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo suggest-by-domain (--repo <file> | --project <project file>) [--table <T,...>] [--field <F,...>] [--all] [--select <id file> [--apply]] [--dry-run] [--json]
drag-lint repo suggest-by-name (--repo <file> | --project <project file>) [--table <T,...>] [--field <F,...>] [--offers-only] [--select <id file> [--apply]] [--dry-run] [--json]
drag-lint repo sync-events (--from <form.dfm> | --from-repository) [--dataset <name>] [--to <form.dfm>[;...]] [--to-server <dm.dfm>[;...]] [--targets <file>] [--server-project <X.dproj>] (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo verify-preserve (--before <folder|file> --after <folder|file> | --run <run id|run folder|manifest> [--run-dir <folder>] [--repo <file> | --project <project file>]) [--json]
drag-lint repo write-dfm --dfm <file.dfm>[;...] [--dataset <Name> [--names <FIELD,...>|all]] [--charset <name|none>] --direction repo-to-dfm (--repo <file> | --project <project file>) [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo write-grid --dfm <file.dfm> [--unit <file.pas>] --to <view> [--table <TABLE>] (--repo <file> | --project <project file>) [--columns <names>] [--header-hints] [--apply | --select <id file>] [--dry-run] [--json]
drag-lint repo reconcile (--dfm <file.dfm>[;...] | --project-dfms --db <project index>) (--repo <file> | --project <project file>) [--table <T>[,...]] [--property <P>[,...]] [--only-status <status>[,...]] [--include-agree] [--absent-votes] [--apply --select <picks file>] [--json]
drag-lint repo gen-wiki (--repo <file> | --project <file>) --output <dir> [--per-field] [--table <T,...>] [--db <project db>] [--dry-run] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<index>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--project` | `<x.dproj>` |  |  |
| `--repo` | `<file.dlrepo>` |  |  |
| `--connection` | `"<firebird>"` | FireDAC connection string of the Firebird database, e.g. "Database=host:/path.fdb;User_Name=SYSDBA;Password=...;DriverID=FB". |  |
| `--fields` | `"A,B"` | comma list of field names the command is limited to. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--in` | `<enum-candidates.json>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--legacy` | `<file.pas\|dir>` | the legacy unit or folder. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--replace` |  | replace an existing target (database file or restored data) instead of refusing. |  |
| `--ddl` | `<file.sql>` | DDL script file(s), separated by semicolons; may be given more than once, every file is read (2.9). |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--select` | `<id file>` | file listing the ids (one per line) of the datasets, tables or forms to process; default: all of them. |  |
| `--kind` | `<k>` | the data module that reads the source (csv, excel or paradox: a module with the field-meta capability); any other kind, e.g. firebird, is refused E_CAP_MISSING. |  |
| `--conn-file` | `<file.json>` | JSON file holding the data module's connection settings (never the password). |  |
| `--conn-env` | `<VAR>` | name of the environment variable holding the data module's connection settings. |  |
| `--password-stdin` |  | read the source password from stdin instead of the connection settings. |  |
| `--table` | `<T>` | import only these source tables (comma-separated); default: every table the module describes. |  |
| `--table-prefix` | `<P>` | prefix put before each source table name; use it to import a table another source already owns (E_TABLE_OWNED) under another name. |  |
| `--zone` | `<Z>` | the time zone the imported date and timestamp data will get, recorded in the provenance; default: the station's. |  |
| `--text-size` | `<T.F\|DOMAIN>=<n\|text\|none>` | make a text column (or every text column of a domain) VARCHAR(n) or BLOB text; saved with --apply, so later imports keep it; none removes it. |  |
| `--name` | `<Name>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--dfm` | `<file>` | the .dfm file of the form the command reads (or, with --project-dfms, discovers from the project). |  |
| `--all` |  | process every project or section of the manifest instead of one. |  |
| `--only` | `<unit,...>` | run only the named sections (comma list of project or manifest section names). |  |
| `--query` | `<Name>` | the SQL SELECT statement to run read-only against the index. |  |
| `--step-size` | `<n>` | the number of parameters per generated step. |  |
| `--progress-form` | `<Form>` | the form that shows the progress. |  |
| `--prepare-queries` |  | generate the prepared queries too. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--code-dir` | `<folder>` | folder the generated source files are written to (and, for an update, read back from). |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--stream-form` | `<both\|services\|binary>` | 2.7: the stream form of the generated units. binary (the default since 2.10) writes the binary form only: the row classes have no Writer / Reader, the data services send the object with WriteTo / ReadFrom and take their helper routines from uMicFieldHelpers, and nothing needs MStreams. services keeps Writer / Reader in the row classes. both writes the MStreams methods beside the binary form and the data services use them, the default until 2.9. Without the option and without a setting update-orm leaves every existing unit in the form it has and counts the older ones. With --save --apply the value becomes the repository setting stream_form. |  |
| `--base-units` | `<on\|off>` | 2.7: on writes the public base units that are absent (uMicStreamTypes, uMicBinaryStream, IuMicObject, uMicObjectBase; for data services also CommonExceptions, uMicFieldHelpers, iLoggingServiceP, uMicThreadStorage), so the units compile with what Delphi comes with. It means --stream-form binary and --save-form current (2.11: a --save-form legacy you name is kept, with a warning), and writes no _CLIENT, Spring4D or design-time unit. With --save --apply it becomes the repository setting base_units; off clears it. |  |
| `--begin-end` | `<on\|off>` | 2.11: on puts one statement behind then, else and do between begin and end in the generated code, as the rule missing-begin-end asks; off (the default) leaves it bare, as redundant-begin-end asks. update-orm changes the regions, never the lines beside them. With --save --apply it becomes the repository setting begin_end; off clears it. |  |
| `--field-labels` | `<on\|off>` | 2.16: on writes the labels of the repository (short and long label) into the row classes: an attribute FieldLabel in front of the property of every column with a long label, read with FieldLabelOf of the unit uMicFieldLabels, which is written when it is missing. off takes them out. Without it every unit keeps what it has, and update-orm names each label that is not the one of the repository. With --save --apply it becomes the repository setting field_labels; off clears it. |  |
| `--field-events` | `<on\|off>` | 2.9: on writes the stored field events marked server or both into the generated units; off takes them out again. Default: no event code is added and existing event code stays. |  |
| `--domain-bind` | `<DOMAIN>:<key>=<Unit>.<Name>;...` | 2.6, opt-in, repeatable: how the ORM generators treat every column of one domain -- `<DOMAIN>:<key>=<Unit>.<Name>;...`. type + read + write + same (all four) give the property X a type of your own: read makes it from the stored value, write turns it back, same compares two of them; the field, the database and the binary streams keep the stored value, which the public property X_Stored shows. reset = the function that gives a new object its value, save = the routine (parameter, stored value) that binds the save parameter; same alone only changes the comparison of the generated tests. `<DOMAIN>:none` = plain on purpose. Without the option the saved bindings are used; a unit that carries a binding nobody declares is REFUSED, never reverted silently. |  |
| `--save` |  | 2.6, with --domain-bind and --apply (gen-orm, update-orm, gen-dataservice): store each binding in the repository (DL_META `domain_bind:<DOMAIN>`), so every later run uses it; `<DOMAIN>:none` is stored too. A dry run stores nothing. |  |
| `--run-dir` | `<folder>` | folder of the run (manifest, plans, logs) kept between the generation steps. |  |
| `--no-manifest` |  | do not write the run manifest (the list of generated files and their hashes); the next update cannot tell edited files from generated ones. |  |
| `--server-dir` | `<folder>` | folder of the SERVER sources the generator writes to. |  |
| `--client-dir` | `<folder>` | folder of the CLIENT sources the generator writes to. |  |
| `--save-form` | `legacy\|current` | how region 9 (Save) binds its parameters: without it each unit keeps the form it has (2.12); legacy = the FIELD_AS_TYPE accessor existing generated units carry, current = .Value / .AsWideMemo / Clear for an empty timestamp; a one-byte enumeration takes Set1Byte in both (2.5). |  |
| `--timestamp-bind` | `<Unit>.<Routine>` | 2.5, opt-in: region 9 binds each TSQLTimeStamp parameter with your routine -- `<Routine>(QRYSave.Params[n], Obj.X);` -- instead of `.AsSQLTimeStamp`, in either save form, and the unit part (before the last dot) goes into the uses clause (a new _SERVER unit lists it; update-orm adds it, also without --db); an unhashed region 9 that already calls the routine is then generated code, not hand code. Default: unchanged output. `none` overrides a stored setting for one run. Without the option the repository setting `timestamp_bind` (written by `--save`) is used; with neither, update-orm REFUSES a unit whose region 9 already calls a bind routine instead of putting `.AsSQLTimeStamp` back. |  |
| `--new-key-reply` |  | 2.12: Save of the _CLIENT units sends a new row with the key 0; the server draws the key and answers with it (8 bytes, as cmdNextID), and Save puts it into the object. A key other than 0 is saved as before. For tables with one number key the server draws. The handler of your server must send the key: NewKeyReply of uMicNextNumber. update-orm changes existing units, which then keep it without the option; repo restore undoes it. |  |
| `--clean-uses` |  | 2.18: takes the units nothing needs out of the uses clauses of the existing units, as --db does, but finds the indexes itself (--project) and stops with exit 1 when there is none. The dry run lists uses -X, uses +X and uses ?-X (kept: why); repo restore --run takes an applied run back. Hand code decides with the generated code; a unit no index knows and one that runs code when the program starts are kept. |  |
| `--list-delete` |  | 2.15, with --server-dir: _SERVER units that are written already get List(filter, values, rows) and Delete(object), through TMicServerListService and IListDataService (unit uMicServerListService, written when absent). |  |
| `--overwrite-edited` | `<id,...\|all>` | regenerate files that were edited by hand: a comma list of ids or all. |  |
| `--legacy-exit-codes` |  | 2.6, update-orm with --apply: exit 1 in place of 4 (regions of hand code kept) and 5 (a unit or the unit set of a table not written), as up to 2.5. |  |
| `--fix-callers` |  | update the callers as well. |  |
| `--undo` |  | take a schema-15 file back to schema 14; the long labels and marks are lost, a text backup is written first. A dry run without --apply. |  |
| `--from` | `<table>` | the start of the operation: the old name, the source symbol or the start point of a path, as the verb states. |  |
| `--to` | `<table>` | the target of the operation: the new name, the destination symbol or the end point of a path, as the verb states. |  |
| `--stats` |  | print statistics instead of the list. |  |
| `--depth` | `<n>` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--unit` | `<UnitName>` | unit the command is limited to, by name (without .pas) or by file name. |  |
| `--datamodule` | `<Name>` | name of the data module the generator works on. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--unit-file` | `<file.pas>` | the unit file (.pas) the command works on. |  |
| `--tests-dir` | `<folder>` | folder the generated tests are written to. |  |
| `--project-dfms` |  | discover the .dfm files from the project instead of naming them. |  |
| `--dataset` | `<Name>` | name of the dataset (TFDQuery / TFDMemTable component) of the form the command works on. |  |
| `--direction` | `dfm-to-repo` | which way to follow the call graph: callers (who calls it) or callees (what it calls). |  |
| `--form` | `<F>` | the form (.dfm file) the command works on. |  |
| `--view` | `<V>` | name of the database view the command works on. |  |
| `--kinds` | `<list>` | comma list of kinds. |  |
| `--field-marks` |  | add the attributes LONG_LABEL and SENSITIVE of a schema 15 repository; without it the output is the one readers of older versions know. |  |
| `--event-sides` |  | with --json: add the list event_sides, the side (client, server, both) that runs each stored event. |  |
| `--include-edited` |  | also regions that were edited. |  |
| `--safe-path` |  | use the conservative generation path (fewer assumptions, slower). |  |
| `--rename` | `<OLD=NEW[,...]>` | rename a tag or column, written Old=New. |  |
| `--order` | `<A,B,...>` | new order of the parameters or columns, comma separated. |  |
| `--hook` | `<name>` | the hook name the entry is attached to. |  |
| `--backup-dir` | `<folder>` | folder the backup copies are written to; default: next to the repository. |  |
| `--backup-name` | `<name>` | name of the backup set; default: a time stamp. |  |
| `--max-rows` | `<N>` | rows listed per rule that rows of the live table break (default 10; 0 = only their number and the SELECT). |  |
| `--verify` | `<full\|quick>` | how a backup is verified: full (restore and compare) or quick (checksum only). |  |
| `--to-bytetag` |  | convert the column to a byte tag. |  |
| `--map` | `"<T.C>[=<TEnum>][:<CODE>=<BYTE>,...][;...]"` | enum mapping rule, one or more T.COLUMN=TEnum[:CODE=BYTE,...] items separated by semicolons. |  |
| `--skip` | `<part>[,...]` | leave these parts out: repository, database, forms, units. A part that is not named here and has no input makes the exit code 2. Quote a list in PowerShell. |  |
| `--other-connection` | `"<second Firebird database>"` | the second database; it is only read. It must be another one than the first. |  |
| `--event` | `<name>` | name of the event handler the command works on. |  |
| `--from-column` | `<col>` | first column (1-based) of the range. |  |
| `--to-column` | `<col>` | last column (1-based) of the range. |  |
| `--list` |  | list the available entries and exit; nothing else runs. |  |
| `--keep` | `<N>` | how many entries to keep. |  |
| `--set` | `<TABLE.FIELD.Event>=<side>` | store a side by hand: client, server or both; derived goes back to the rule. An event of the dataset has no field: TABLE.BeforePost. Repeatable; all or none. |  |
| `--derive` |  | compare the stored sides with the rule; a side set by hand is never changed. |  |
| `--mode` | `const\|dfm` | the generation mode of the verb (const or dfm for the generators; the verb's own values otherwise). |  |
| `--impl` | `none\|orm` | implementation style: none or orm. |  |
| `--tables` |  | list the tables the source reads. |  |
| `--field` | `<Dataset.Field>` | the dataset field (Dataset.Field) looked up. |  |
| `--server-unit` | `<file>` | the server unit file to look in. |  |
| `--explain` |  | explain in text how each answer was reached. |  |
| `--fail-on` | `blocked\|ranked` | exit non-zero when a row of this class exists: blocked or ranked. |  |
| `--change` | `<kind>=<value>` | `caption=<text>`, `width=<number>`, `format=<text>`, `type=<SQL type>`, `not-null=yes\|no`, `check=<condition>` (empty = the CHECK goes) or `rename=<new name>`; one per run. |  |
| `--max-places` | `<n>` | places per kind in the text answer (20); 0 = all. The page and the JSON have all of them. |  |
| `--html` |  | a page with links to the places instead of text; needs --output. |  |
| `--charset` | `<name\|none>` | character set of the FireDAC connection (UTF8, WIN1252, none ...), which decides between TStringField and TWideStringField; default: the CharacterSet the DFM states for the connection. |  |
| `--size` | `<TABLE.FIELD>=<n>[,<scale>]` | length of a string or byte array, precision and scale of a TBCD; repeatable. |  |
| `--source` | `"<connection>"` | the source database, only read (regen-plan and regen-verify: read-only snapshot transactions; regen-build: ONE read-only snapshot) |  |
| `--seed-dir` | `<folder of TABLE.csv>` | folder of TABLE.csv files for the plan's seed tables, loaded instead of the source |  |
| `--plan-dir` | `<plan dir>` | the plan directory regen-plan wrote (hash-checked; regen-build adds journal.txt and dropped\) |  |
| `--target` | `"<connection>"` | regen-build: the NEW local file to create (an existing file, the source, a server / share / relative path are refused); regen-verify: the regenerated database, only read |  |
| `--for-swap` |  | also require a verified backup of the source newer than its last write, then print the swap card (owner steps; drag-lint runs none of them) |  |
| `--backup-manifest` | `<file>` | the repo backup manifest --for-swap reads | `%LOCALAPPDATA%\drag-lint\db-backups.json` |
| `--discard` |  | delete an unfinished or failed target this plan's journal created (never a built and verified one) |  |
| `--via-modules` |  | move the rows through the data modules modules\dl-data-firebird.exe (1.67, opt-in) |  |
| `--phase` | `1\|2\|3` | write only that phase file (1 tables and primary keys, 2 sequences, 3 the other constraints, indices and comments) | `all three` |
| `--constraints-late` |  | NOT NULL, DEFAULT and domain CHECKs leave phase 1 and open phase 3 as ALTER statements (a primary-key column keeps NOT NULL) |  |
| `--none-record` | `"<TABLE>:<COLUMN>=<value>;..."` | the none record of a parent table (key 0 or 'N/A'), written as an INSERT at the end of phase 2; repeatable, one per table; `<TABLE>:off` takes a saved one away (2.6) |  |
| `--to-dataset` | `<name>` | the dataset to set up, on the same table or with the same field names; without it the one dataset of the form that fits. |  |
| `--to-view` | `<grid view>` | the grid to set up, needed when several grids show the dataset. |  |
| `--offers-only` |  | leave out the values that are only shown. |  |
| `--from-repository` |  | 2.16: no source form: every named form gets the field events the repository holds for the tables of its datasets. --dataset then names the one dataset of the form that gets them. |  |
| `--to-server` | `<dm.dfm>[;...]` | data modules or forms of the server; they get the events of side server and both. |  |
| `--targets` | `<file>` | a list of targets: lines `client <file>`, `server <file>`, `server-project <file>`; # is a comment. |  |
| `--server-project` | `<X.dproj>` | the server project: its units count as server, and its index is searched for assignments that skip a client-only event. |  |
| `--before` | `<folder\|file>` | the folder or file of the state before the change. |  |
| `--after` | `<folder\|file>` | the folder or file of the state after the change. |  |
| `--run` | `<run id\|run folder\|manifest>` | the run to use: a run id, its folder or its manifest file. |  |
| `--names` | `<FIELD,...>\|all` | comma list of names the command is limited to. |  |
| `--columns` | `<names>` | comma list of the grid columns. |  |
| `--header-hints` |  | put the long label of each field into HeaderHint of its column, in a cxGrid table view or banded view; needs repository schema 15. |  |
| `--property` | `<P>[,...]` | property name (or comma list) the command works on. |  |
| `--only-status` | `<status>[,...]` | only entries with this status (comma list). |  |
| `--include-agree` |  | also list entries that agree. |  |
| `--absent-votes` |  | count absent fields as votes against. |  |
| `--per-field` |  | one page per field. |  |

Described in:

* [Enum candidates: repo enum-candidates](../../docs/wiki/enum-candidates.md)
* [Enum helper generator: repo enum-gen](../../docs/wiki/enum-gen.md)
* [Field repository](../../docs/wiki/field-repository.md)
* [Field repository: generated calc fields](../../docs/wiki/field-repository-calc-gen.md)
* [Field repository: generated handlers](../../docs/wiki/field-repository-handlers.md)
* [Field repository: describe a table's fields](../../docs/wiki/repo-describe.md)
* [Field repository: adopt ORM regions](../../docs/wiki/repo-adopt-regions.md)
* [Per-table ALTER from the field repository](../../docs/wiki/repo-alter-table.md)
* [Enum columns to D_BYTETAG: repo alter-table --to-bytetag](../../docs/wiki/repo-alter-table-bytetag.md)
* [Field repository backup formats: text, SQL, zip](../../docs/wiki/repo-backup-formats.md)
* [One check for a build server: do repository, database, forms and units agree](../../docs/wiki/repo-check-all.md)
* [Compare the structure of two Firebird databases](../../docs/wiki/repo-compare-db.md)
* [Copy events and columns between grid views](../../docs/wiki/repo-copy-grid.md)
* [Verified database backups and their purge](../../docs/wiki/repo-db-backup.md)
* [Field repository: which side runs a field event](../../docs/wiki/repo-event-side.md)
* [FIB$ reader inventory](../../docs/wiki/repo-fib-readers.md)
* [Field repository: long labels and sensitive fields](../../docs/wiki/repo-field-marks.md)
* [Where a field is used](../../docs/wiki/repo-field-usage.md)
* [Generate grid column event handlers from the field repository](../../docs/wiki/repo-gen-events.md)
* [FIB$ table consumers (generated)](../../docs/wiki/repo-gen-fib-consumer.md)
* [Generate the lookup layer interface unit from the field repository](../../docs/wiki/repo-gen-lookup-layer.md)
* [Lookup caches and what fills them](../../docs/wiki/repo-lookup-caches.md)
* [Which dataset a lookup field takes its values from](../../docs/wiki/repo-lookup-source.md)
* [Field repository: preview a change of a field](../../docs/wiki/repo-preview-change.md)
* [Read a form into the field repository](../../docs/wiki/repo-read-dfm.md)
* [Datasets of an inherited form or data module](../../docs/wiki/repo-read-dfm-ancestor.md)
* [Read grid columns into the field repository](../../docs/wiki/repo-read-grid.md)
* [Memory tables: record which table fills them](../../docs/wiki/repo-read-origins.md)
* [Field repository: read hand-edited ORM units back](../../docs/wiki/repo-read-orm.md)
* [Database regeneration: plan, build and verify](../../docs/wiki/repo-regen-db.md)
* [Data sources that the program connects at run time](../../docs/wiki/repo-runtime-sources.md)
* [Field repository: set up a dataset and its grid like another one](../../docs/wiki/repo-setup-like.md)
* [Field repository: suggest formats and alignment from the domain](../../docs/wiki/repo-suggest-by-domain.md)
* [Field repository: suggest captions and widths by column name](../../docs/wiki/repo-suggest-by-name.md)
* [Field repository: the events of one form in every form and server module](../../docs/wiki/repo-sync-events.md)
* [Field repository: ORM preservation proof and run rollback](../../docs/wiki/repo-verify-preserve.md)
* [Write the field repository into a form](../../docs/wiki/repo-write-dfm.md)
* [Write grid columns from the field repository](../../docs/wiki/repo-write-grid.md)
* [Reconcile field properties across forms](../../docs/wiki/repo-reconcile.md)
* [Dataset homes for tables without a database table](../../docs/wiki/tt1-dataset-homes.md)
* [Field repository wiki pages](../../docs/wiki/repo-gen-wiki.md)

### report

Summarises the health of a project's own code: god nodes, god units and surprising cross-folder connections, library stubs excluded.

```text
drag-lint report --db <db> [--limit N] [--format text|json|dot] [--json] [--output <file>] [--render <folder>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--format` | `text\|json\|dot` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--render` | `<folder>` | folder the rendered graph (SVG and the dot source) is written to; needs Graphviz. |  |

Described in [Codebase health report](../../docs/wiki/report.md).

### resolve-dbs

Library units your defines compile differently get a project copy; hover and help show every project's notes plus a divergence line.

```text
drag-lint resolve-dbs [--platform win32|win64]   (library-<Platform>-<Compiler>.sqlite, e.g. library-Win64-D13.sqlite; a NOTE when only the legacy library-<Platform>.sqlite exists)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--config` | `<path>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json` | the same as --json. |  |
| `--repo` | `<file>` | the field repository file (the SQLite repository of captions, descriptions and table facts) the command reads or writes. |  |
| `--in` | `<file.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--project` | `<file.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |

Described in:

* [Conditional-define-aware indexing](../../docs/wiki/conditional-index.md)
* [Show Resolved DBs (debug)](../../docs/wiki/Show-Resolved-DBs-debug.md)

### reverse-calltree

Shows callers and callees of one symbol together in a single "butterfly" view.

```text
drag-lint reverse-calltree --qname <X> [--direction callers|callees] [--depth N] [--calls-only] [--format text|json|dot|mermaid] [--json] [--output F] [--render <folder>] --db PATH [--db ...] (N-deep call tree; callers=who calls X (default), callees=what X calls; cycle-guarded)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<X>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--direction` |  | which way to follow the call graph: callers (who calls it) or callees (what it calls). |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--calls-only` |  | follow call edges only; ignore the type and uses edges. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--render` | `<folder>` | folder the rendered graph (SVG and the dot source) is written to; needs Graphviz. |  |
| `--output` | `F` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |

Described in:

* [Call Graph (Butterfly)](../../docs/wiki/Call-Graph-Butterfly.md)
* [Reverse Call Tree (clickable, Messages window)](../../docs/wiki/Reverse-Call-Tree-clickable-Messages-window.md)
* [Reverse Call Tree (who calls this, N-deep)](../../docs/wiki/Reverse-Call-Tree-who-calls-this-N-deep.md)
* [Show in Call Graph](../../docs/wiki/Show-in-Call-Graph.md)

### routine-history

Who changed each routine last, and when, from git blame or hg annotate; kept beside the index, so only changed files are read again.

```text
drag-lint routine-history --db <file.sqlite> [--in <path prefix>] [--name <part>] [--top <n>] [--max-files <n>] [--no-names] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index of the project; the history is kept in a file beside it. |  |
| `--in` | `<path prefix>` | only routines whose file path starts with this. |  |
| `--name` | `<part>` | only routines whose qualified name contains this text; case does not matter. |  |
| `--top` | `<n>` | how many routines are listed, the newest change first; default 50, 0 = all. |  |
| `--max-files` | `<n>` | how many files one run reads with git or hg; the next run goes on; default 500, 0 = all. |  |
| `--no-names` |  | letters (A1, A2, ...) instead of the names of people, for an answer that leaves the team. |  |
| `--json` |  | print the result as JSON (schema routine-history/1) on stdout. |  |

Described in [routine-history](../../docs/wiki/routine-history.md).

### rule-allow

Turns one read-only SELECT on the index into a lint rule of your own, with id, title and severity.

```text
drag-lint rule-allow <project folder>\_D-RAG\rules | <folder>\<id>.dlrule.json | --project <X.dproj> | --db <file.sqlite> [--dry-run] [--revoke] [--json|--format json] (lets the rules of your own that lie in this folder, or the one that is named, run on this machine: rules that came with a project do not run before that, and one that is added or changed later needs a new yes; --dry-run names them and stores nothing, --revoke takes the yes back; exit 0 allowed or done, 1 --dry-run and not allowed yet, 2 no such folder)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index whose folder holds the rules folder. |  |
| `--project` | `<X.dproj>` | the project whose rules folder is meant. |  |
| `--dry-run` |  | names the rules and stores nothing. |  |
| `--revoke` |  | takes the yes back. |  |
| `--json` |  | prints one JSON document. |  |
| `--format` |  | json does the same as --json. |  |

Described in [Rules of your own](../../docs/wiki/own-rules.md).

### rule-check

Turns one read-only SELECT on the index into a lint rule of your own, with id, title and severity.

```text
drag-lint rule-check <file.dlrule.json> --db <file.sqlite> | --project <X.dproj> [--rules-dir <dir>] [--json|--format json] (checks a rule of your own, one read-only SELECT on the index, runs it and prints its rows and the time; exit 0 it works, 1 the file or the query is wrong, refused or too slow, with the reason, 2 nothing was checked)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index the query runs on. |  |
| `--project` | `<X.dproj>` | the project whose index the query runs on, in place of --db. |  |
| `--rules-dir` | `<dir>` | the rules folder whose ids are taken: a rule of your own may not use one of them. |  |
| `--json` |  | prints one JSON document (schema rule-check/1). |  |
| `--format` |  | json does the same as --json. |  |

Described in [Rules of your own](../../docs/wiki/own-rules.md).

### rules

every --fix row carries fix_tier certain / possible / suggestion; a batch --apply writes certain only; --diff and --preview-json print the plan.

```text
drag-lint rules [--json] [--category <name>] [--standard cwe|cert|misra] [--rule <id>[,<id>]] [--rules-dir <dir>] [--target-compiler <ver|auto> [--project <.dproj>]] - list every lint rule (catalog; each labelled rule shows its CWE/CERT/MISRA ids, --json adds `compliance` and needs_compiler / compat_since / target_active; --standard lists only rules labelled under it; --rule <id>[,<id>] lists only those rules, an unknown id is exit 2)
drag-lint rules disable|enable --rule <id> --scope line|unit|project [--in <F> --line <N>] --reason "<text>" [--project <.dproj>] [--config <drag-lint-lint.json>] [--json|--format json]   (line = a dl:ok marker on the line; unit / project = rule_overrides in the project lint config, with reason and date; enable undoes one disable)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--category` | `<name>` | only rules of this category. |  |
| `--standard` |  | only rules mapped to this standard: cwe, cert or misra. |  |
| `--rule` | `<id>` | rule id (or a comma list of ids) the command is limited to; ids come from drag-lint rules. |  |
| `--rules-dir` | `<dir>` | folder holding the rule definition files; default: rules\ next to the exe. |  |
| `--target-compiler` | `<ver\|auto>` | Delphi version the sources are parsed for (for example 37.0) or auto to read it from the project; decides {$IFDEF VER..} branches. |  |
| `--project` | `<.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--scope` | `line\|unit\|project` | file or folder the entry applies to; default: the whole project. |  |
| `--in` | `<F>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--line` | `<N>` | line number (1-based) of the position the command works on. |  |
| `--reason` |  | why: free text recorded with the entry; give the whole text as ONE quoted argument. |  |
| `--config` | `<drag-lint-lint.json>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in:

* [Fix tiers: certain, possible, suggestion](../../docs/wiki/autofix-tiers.md)
* [Compliance labels (CWE, CERT, MISRA)](../../docs/wiki/compliance-labels.md)
* [drag-lint: Project Rules](../../docs/wiki/drag-lint-Project-Rules.md)
* [Gap-wave lint rules](../../docs/wiki/gap-wave-rules.md)
* [Lint rules](../../docs/wiki/rules.md)
* [Engine isolation from user defaults (--no-user-defaults)](../../docs/wiki/no-user-defaults.md)
* [Target compiler (--target-compiler)](../../docs/wiki/target-compiler.md)
* [CLI fixes in 1.51.1](../../docs/wiki/v1511-cli-fixes.md)
* [Default-on form, dataset and data-module rules](../../docs/wiki/rule-defaults-152.md)
* [Disable rule (this line, this unit, this project)](../../docs/wiki/v152-disable-rule.md)
* [Rule defaults measured in 1.68](../../docs/wiki/rule-defaults-168.md)
* [Run notices stay out of the findings (--notices-file)](../../docs/wiki/run-notices.md)
* [Superseded rules report one finding per site](../../docs/wiki/superseded-rules.md)
* [Form rules in one category: visual](../../docs/wiki/visual-rules.md)

### run-order

Shows what a program runs before Application.Run and after it returns, in the true order, with links to the source and marks for likely crashes.

```text
drag-lint run-order start|end --project <x.dproj|x.dpr> [--platform win32|win64] [--config <name>] [--define A;B] [--depth N] [--own] [--json | --html] [--output <file>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj\|x.dpr>` | the program; a .dpr needs no .dproj. |  |
| `--platform` | `win32\|win64` | the platform whose conditional code counts. |  |
| `--config` | `<name>` | the build configuration, for example Debug. |  |
| `--define` | `A;B` | more conditional symbols, for example those a build passes to the compiler or a library was built with. |  |
| `--depth` | `N` | how many calls deep the content of a step is followed, 1 to 10; without it 3. |  |
| `--own` |  | leave out the steps of library units; the order numbers stay. |  |
| `--json` |  | print the steps as JSON (schema run-order/1) instead of the text form. |  |
| `--html` |  | write two linked pages, program start and program end, each with graph, chart and text. |  |
| `--output` | `<file>` | write to a file instead of stdout; --html needs it. |  |

Described in [run-order](../../docs/wiki/run-order.md).

### safe-delete

Deletes a symbol if and only if it has zero references in the index.

```text
drag-lint safe-delete --name <QName> [--json] [--apply|--no-backup] --db <db> - delete a symbol iff it has zero references
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--name` | `<QName>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--no-compile-gate` |  | skip the compile check after the edit; the result is then unverified. Default: the edit is compiled and rolled back when it breaks the build. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |

Described in [safe-delete](../../docs/wiki/safe-delete.md).

### sbom

Writes a CycloneDX 1.6 JSON software bill of materials for a project from its index: the application, its library components and their dependencies.

```text
drag-lint sbom --project <x.dproj> [--output <file.cdx.json>] [--exe <delivered.exe>] [--app-version <v>] [--db <project.sqlite>] [--library-db <db>|none]... [--catalogue <file.json>] [--map <file.map>] [--bsi] [--creator <name>] [--creator-email <address>] [--vex <vulnerabilities.json>] [--fonts]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--output` | `<file.cdx.json>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--exe` | `<delivered.exe>` | the delivered executable the bill of materials is built for. |  |
| `--app-version` | `<v>` | version string recorded in the bill of materials. |  |
| `--db` | `<project.sqlite>` |  |  |
| `--library-db` | `<db>\|none` |  |  |
| `--catalogue` | `<file.json>` |  |  |
| `--map` | `<file.map>` |  |  |
| `--bsi` |  |  |  |
| `--creator` | `<name>` |  |  |
| `--creator-email` | `<address>` |  |  |
| `--vex` | `<vulnerabilities.json>` |  |  |
| `--fonts` |  | list the fonts the forms and the code set as external components: needed, not delivered (CycloneDX 1.7). |  |

Described in [sbom](../../docs/wiki/sbom.md).

### schema

Table-by-table reference of the SQLite index file: every table, column, key, writer pass and schema version 23 to 27.

```text
drag-lint schema --db <file.sqlite> [--format text|json] [--json] [--output <file>] (self-documenting LIVE index schema: schema_version + tables + columns + row counts, read-only)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |

Described in:

* [Index DB schema reference](../../docs/wiki/Index-DB-Schema.md)
* [schema](../../docs/wiki/schema.md)

### serve

Starts the MCP (Model Context Protocol) stdio server, for AI clients such as Claude or Cursor to query a drag-lint index.

```text
drag-lint serve --db <file.sqlite> [--json] (MCP stdio server)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--force32` |  | check the size of the index as the 32-bit engine does: a warning on stderr when it is over the limit. |  |
| `--size-guard-mb` | `<N>` | the size in MB from which that warning comes. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [serve](../../docs/wiki/serve.md).

### settings

Per-project settings store: drag-lint settings list|get|set|unset over _D-RAG\drag-lint-project.json and a local overlay.

```text
drag-lint settings list|get|set|unset [<key> [<value>]] [--local] [--project <.dproj> | --db <db> | --in <file>] [--json|--format json]   (per-project settings in _D-RAG\drag-lint-project.json; --local = this machine only, _D-RAG\drag-lint-project.local.json; exit 0 done, 1 nothing to do, 2 refused)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--local` |  | use the project-local settings file instead of the user-wide one. |  |
| `--project` | `<.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--in` | `<file>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Project settings](../../docs/wiki/project-settings.md).

### shared-unit

Reads or extends the dl:shared marker on a unit, recording which projects share it.

```text
drag-lint shared-unit --in <file.pas> [--add-project <name> ...] [--apply] [--json] (read/extend the dl:shared marker; dry-run without --apply)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--in` | `<file.pas>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--add-project` | `<name>` | add this project to the shared unit. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [shared-unit](../../docs/wiki/shared-unit.md).

### site

Offline API reference site from the index: hub + search, a page per unit / class: DocInsight, members, callers, impact, DFM wiring, tables; incremental.

```text
drag-lint site (--db <project.sqlite> | --project <x.dproj>) (--output <dir> [--max-pages N] [--full] [--source] [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...] [--history [--no-names]] | --guides <dir> --check-guides)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<project.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--output` | `<dir>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--max-pages` | `N` | most pages written. |  |
| `--full` |  | do the complete job instead of the incremental one (slower, ignores cached results). |  |
| `--source` |  | also write a page with the highlighted source text of each unit. |  |
| `--guides` | `<dir>` | also make a page of every Markdown file below this folder, linked both ways with the reference. |  |
| `--check-guides` |  | write nothing: list every link of the guides that leads nowhere as file(line), exit 1 when there is one. |  |
| `--link` | `<name>=<folder>[=<url>]` | link the types and units of another project to the site in this folder, or to the address where that site is published; repeatable. |  |
| `--rtl-help` |  | link the types and units of the RTL, VCL and FireDAC to the online help of Embarcadero. |  |
| `--library-db` | `<db>\|none` | the library index that says which unit declares a name outside the project; default: the one of the manifest; none = without; repeatable. |  |
| `--history` |  | say on each routine when and by whom it was last changed, from git blame or hg annotate (routine-history). |  |
| `--no-names` |  | with --history: letters instead of the names of people, for a site that leaves the team. |  |

Described in [site](../../docs/wiki/site.md).

### slice

Shows the slice of code relevant to one symbol: its declaration, body, and immediate context.

```text
drag-lint slice --qname <Foo.TBar> [--db <file.sqlite>] [--format text|json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.TBar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Symbol Slice](../../docs/wiki/Symbol-Slice.md).

### sql

Table-by-table reference of the SQLite index file: every table, column, key, writer pass and schema version 23 to 27.

```text
drag-lint sql --query "SELECT ..." | --in <q.sql> --db <file.sqlite> [--format text|json] [--json] [--limit N | --max-rows N] [--timeout-ms N] [--output <file>] (guarded READ-ONLY SQL over the index: exactly one statement, an sqlite3 authorizer refuses ATTACH/PRAGMA/DDL/writes, row cap 200 (none with --output unless --limit is given; --limit 0 = every row; JSON says truncated + total_rows) and time cap 10000 ms (a statement it stops has no answer: exit 2, `stopped after 10 s, no complete answer` on stderr, and with --json an object with the key `error` on stdout; --timeout-ms gives it longer); ask `schema --format json` for the columns)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--query` |  | the SQL SELECT statement to run read-only against the index. |  |
| `--in` | `<q.sql>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--timeout-ms` | `N` | milliseconds the command waits for DelphiLSP before it gives up on that question; default: the verb's own. |  |
| `--output` | `<file>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--max-rows` | `N` | the same as --limit, under the name other commands use; --limit wins. |  |

Described in:

* [Index DB schema reference](../../docs/wiki/Index-DB-Schema.md)
* [Output encoding (--output-encoding)](../../docs/wiki/output-encoding.md)
* [sql](../../docs/wiki/sql.md)
* [Custom attributes in the index](../../docs/wiki/Index-DB-Schema.md)

### stop-now

Ask running engines (lsp, cycles --fix, index, lint-all) to stand down cleanly, so an index can be rebuilt or an engine replaced.

```text
drag-lint stop-now [--db <file.sqlite>]... [--exe-dir <folder>] [--wait <sec>] [--dry-run] [--force] (ask running engines to stand down: close every store, exit 0; `index` and `lint-all` runs exit 4)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--exe-dir` | `<folder>` | ask only engines whose drag-lint.exe lies directly in this folder; every other engine is sent nothing. |  |
| `--wait` | `<sec>` | seconds to wait for the engines to stand down; default 5, 0 asks once and does not wait. |  |
| `--dry-run` |  | only report what would be done; nothing is written, started or changed. |  |
| `--force` |  | proceed even when the safety check would refuse (a running instance, an existing registration). |  |

Described in [stop-now](../../docs/wiki/Features.md).

### surface

Shows the public surface of a class: its members and signatures, without the method bodies.

```text
drag-lint surface --qname <Foo.TBar> [--db <file.sqlite>] [--include-impl] [--all-visibility] [--format text|json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<Foo.TBar>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--include-impl` |  | also look in the implementation section. |  |
| `--all-visibility` |  | include private and protected members. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Class Surface](../../docs/wiki/Class-Surface.md).

### syntax-count

Counts modern syntax in the parse of every unit, uncapped: Delphi 13 if-expressions, is not, not in; inline var/const; anonymous methods; multiline strings.

```text
drag-lint syntax-count (--db <file.sqlite> | --in <path>...) [--feature <a,b>|all] [--per-file] [--hits] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--in` | `<path>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--feature` | `<a,b>\|all` | the syntax feature (comma list) or all. |  |
| `--per-file` |  | count per file. |  |
| `--hits` |  | list the hits, not only the counts. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [syntax-count](../../docs/wiki/syntax-count.md).

### team-export

Writes the lint result, metrics and coverage of one revision as a small zip into a shared folder, without full paths or user names.

```text
drag-lint team-export --project <x.dproj> [--db <db>] --output <store folder> [--revision <rev>] [--commit-time <iso time>] [--branch <name>] [--name <project>] [--author] [--no-messages]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--output` | `<store folder>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--revision` | `<rev>` | the revision (hg or git) the export is taken at. |  |
| `--commit-time` | `<iso time>` | commit time (ISO) the export is stamped with. |  |
| `--branch` | `<name>` |  |  |
| `--name` | `<project>` |  |  |
| `--author` |  |  |  |
| `--no-messages` |  |  |  |

Described in [team-export](../../docs/wiki/team-results.md).

### team-site

Makes static HTML pages from the results team-export stored: trend, new and fixed findings, top rules and units per project.

```text
drag-lint team-site --store <store folder> --output <html folder>
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--store` | `<store folder>` | folder the team-site store lives in. |  |
| `--output` | `<html folder>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |

Described in [team-site](../../docs/wiki/team-results.md).

### tests

Reads a DUnitX / NUnit / JUnit result file, matches the tests to the index, and lists failed, slowest and never-run tests.

```text
drag-lint tests --db <db> [--failed] [--slowest <N>] [--not-run] [--fail-on-failed] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--failed` |  | only the failed entries. |  |
| `--slowest` | `<N>` | show the N slowest entries. |  |
| `--not-run` |  | only entries that did not run. |  |
| `--fail-on-failed` |  | exit non-zero when a test failed. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [test-results](../../docs/wiki/test-results.md).

### todos

Scans source for TODO/FIXME/HACK/XXX/REVIEW/NOTE markers.

```text
drag-lint todos [<path>] [--json] (TODO/FIXME/HACK/XXX/REVIEW/NOTE scanner)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Scan TODOs / FIXMEs](../../docs/wiki/Scan-TODOs-FIXMEs.md).

### top

Ranks indexed symbols by fan-in -- how many places reference them.

```text
drag-lint top --db <file.sqlite> [--by fanin] [--limit N] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--by` |  | the measure the ranking is ordered by (fanin). |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [Top Symbols (fan-in)](../../docs/wiki/Top-Symbols-fan-in.md).

### typeat

Resolves the static type of the expression under the editor caret.

```text
drag-lint typeat <file>:<line>:<col> [--db <file.sqlite>] [--format text|json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Type at Cursor](../../docs/wiki/Type-at-Cursor.md).

### undo-change

Takes back the last change that a repair, a rename, document, font-replace or format-method wrote to a file.

```text
drag-lint undo-change --in <U.pas> [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--in` | `<U.pas>` | a file of the change to take back. |  |
| `--json` |  | print the answer as JSON: result, message, files and the kept copy. |  |

Described in [undo-change](../../docs/wiki/undo-change.md).

### unwith

Removes with blocks, proving every name binds to what it bound before.

```text
drag-lint unwith --db <db> [--in <F> [--line <N>]] (--plan | --apply --project <X.dproj>) [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] [--build-in-project] [--library-db <L>|none] [--exclude-under <dir>]... [--no-backup] [--build-config <c>] [--no-preprocess] [--json|--format json] - remove with blocks, proved binding by binding
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--preview-json` |  | print the edits it would make as JSON (files, ranges, new text) instead of applying them; nothing is written. |  |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--in` | `<F>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--line` | `<N>` | line number (1-based) of the position the command works on. |  |
| `--plan` |  | print the plan of the refactoring (the edits it would make, in order) and stop; nothing is written. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--project` | `<X.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--platform` | `<p>` | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--rsvars` | `<bat>` | path of rsvars.bat of the RAD Studio install used for the compile gate; default: the newest install found. |  |
| `--build-timeout` | `<s>` | seconds the compile gate may run before it is stopped and the edit counts as unverified; default: the verb's built-in limit. |  |
| `--build-in-project` |  | build as the project says: its own output folders and build events (2.12; default: temporary folders, your exe, bpl, dcp and dcu files stay). |  |
| `--library-db` | `<L>\|none` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--exclude-under` | `<dir>` | skip everything under this folder. |  |
| `--no-backup` |  | do not keep a .bak copy of a file the command rewrites (use only under version control). |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--build-config` | `<c>` | build configuration (Debug, Release or a custom name) whose defines and paths are used when the project is parsed; default: the project's active one. |  |
| `--no-preprocess` |  | parse the file as written, without evaluating {$IFDEF} / {$IF} branches. |  |
| `--format` | `json` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [unwith](../../docs/wiki/unwith.md).

### usages

Lists references to the symbol represented by a Structure-tree node.

```text
drag-lint usages --name <X> [--width narrow|wide|very-wide] [--db <path>] [--depth N] [--format json|--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--name` | `<X>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |
| `--width` |  | graph width: narrow, wide or very-wide. |  |
| `--db` | `<path>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--dl-only` |  | use only edges drag-lint itself resolved; drop edges that came from DelphiLSP. |  |
| `--limit` | `N` | stop after N rows (default: the verb's own limit); a truncated list says so. |  |
| `--rw` |  |  |  |
| `--in` | `<file>` | where to look: a file, a folder, a unit tail or a mask; default: the whole project index. |  |
| `--library-db` | `<lib.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--no-create` |  | do not create the index when it is missing; report instead. |  |
| `--scope` | `symbol\|project\|group\|everywhere` |  |  |
| `--group` | `<x.groupproj>` | a .groupproj whose projects are searched. |  |
| `--line` | `<L>` | line number (1-based) of the position the command works on. |  |
| `--col` | `<C>` | column number (1-based) of the position the command works on. |  |

Described in:

* [Find Usages](../../docs/wiki/Find-Usages-context.md)
* [usages](../../docs/wiki/usages.md)
* [References for declaration positions](../../docs/wiki/index-declaration-refs.md)
* [Per-host bindings for refs in a shared include](../../docs/wiki/inc-indexing.md)
* [Library bindings for bare reads, paren-less calls and function-result receivers](../../docs/wiki/library-first-resolve.md)
* [Components named in a string](../../docs/wiki/component-names.md)

### uses-audit

For one unit, reports which uses entries could move from the interface section to implementation, and which are unused entirely.

```text
drag-lint uses-audit <unit.pas> --db <file.sqlite> [--format json|text] [--json] (interface->impl moves + unused units)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print the findings as a JSON array, as --format json does. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [Uses Audit -- interface->impl moves + unused (this unit)](../../docs/wiki/Uses-Audit-interface-impl-moves-unused-this-unit.md).

### uses-fix

Applies the fix for the single lint finding on a Structure-tree node; an unused unit is removed or moved to implementation by compiling.

```text
drag-lint uses-fix <unit.pas> --project <dproj> --db <file.sqlite> [--platform win32|win64] [--apply] [--remove-unused] [--only <unit,...>] [--format json|text] (compiler-verified uses cleanup; --format json lists every candidate with a status -- verified | skipped | deselected -- and --only restricts which are compiled and written, so a reviewed partial apply is expressible; a unit --only names that is in the uses clause but in no project index -- an RTL/VCL/library unit -- is decided by compiling too: removed when it has no initialization section (with --remove-unused), else moved to the implementation section, else skipped)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--library-db` | `<db>` | the index of the platform library to use instead of the one the settings name; none = no library. |  |
| `--project` | `<dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--platform` |  | target platform of the index or library, win32 or win64; default: the project's own platform. |  |
| `--apply` |  | write the change; without it the command is a dry run that prints what it would do and touches nothing. |  |
| `--remove-unused` |  | delete uses entries nothing in the unit needs. |  |
| `--only` | `<unit,...>` | run only the named sections (comma list of project or manifest section names). |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in:

* [Fix it](../../docs/wiki/Fix-it.md)
* [Uses Cleanup Preview (compiler-verified, this unit)](../../docs/wiki/Uses-Cleanup-Preview-compiler-verified-this-unit.md)

### uses-recover

Recovers the uses edges of units that ship without source, from the vendor's .hpp headers and a dcc map; never reads a .dcu; --apply stores them in the index.

```text
drag-lint uses-recover --db <db> --hpp-dir <dir>... [--library-db <db>...] [--map <file.map>] [--project <x.dproj>] [--apply] [--json]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<db>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--hpp-dir` | `<dir>` | folder of the C++ headers that are searched. |  |
| `--library-db` | `<db>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--map` | `<file.map>` |  |  |
| `--project` | `<x.dproj>` |  |  |
| `--apply` |  |  |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |

Described in [uses-recover](../../docs/wiki/uses-recover.md).

### uses-report

Exports the project's unit-dependency data as a CSV file.

```text
drag-lint uses-report [--output <out.csv>] [--db ...] [--depth N] [--include-external] [--all-sources] [--name <pattern>] [--json] (--json without --output: the rows in the document on stdout, no file; --name is a substring on the unit stem; one that matches NO source unit exits 2 with an ERROR and writes nothing, like outline)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--json` |  | print one JSON document about the run (schema drag-lint/uses-report/1) on stdout; the CSV still goes to --output, and without --output the document holds the rows (`rows`) and no file is written. |  |
| `--output` | `<out.csv>` | file the result is written to (the format follows the extension where the verb offers several); default: stdout or a name next to the input. |  |
| `--db` |  | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--depth` | `N` | how many levels of the call or uses graph to follow (default: the verb's own limit). |  |
| `--include-external` |  | also external units. |  |
| `--all-sources` |  | include all source roots, not only the project folder. |  |
| `--name` | `<pattern>` | symbol name to look up; a bare name, or a qualified one (Unit.Type.Member) to disambiguate. |  |

Described in [Uses Report (CSV)](../../docs/wiki/Uses-Report-CSV.md).

### verify-edit

Compile errors of an edited unit and of the units that depend on it, from DelphiLSP, before anybody trusts the edit.

```text
drag-lint verify-edit (<unit.pas> [--buffer <file>] | --stdin) [--project <x.dproj>] [--delphi-lsp-config <file>] [--db PATH] [--max-dependants <n>] [--timeout-ms <n>] [--delphi-lsp <exe>] [--delphi-lsp-bits 32|64] [--trace <file>] [--json | --format json|text]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--buffer` | `<file>` | file holding the current (unsaved) editor text; the on-disk file is used for everything else. |  |
| `--stdin` |  | read the edited text from stdin. |  |
| `--project` | `<x.dproj>` | the Delphi project (.dproj) whose compile closure and index database the command works on. |  |
| `--delphi-lsp-config` | `<file>` | a .delphilsp.json file passed to DelphiLSP instead of the one found next to the project. |  |
| `--db` | `PATH` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--max-dependants` | `<n>` | refuse the edit when more than this many units depend on the symbol; default: the verb's own. |  |
| `--timeout-ms` | `<n>` | milliseconds the command waits for DelphiLSP before it gives up on that question; default: the verb's own. |  |
| `--delphi-lsp` | `<exe>` | full path of the DelphiLSP.exe to use; default: found in the RAD Studio bin folder. |  |
| `--delphi-lsp-bits` | `32\|64` | use the 32 or 64 bit DelphiLSP of the install; default: the bitness of drag-lint itself. |  |
| `--trace` | `<file>` | write a detailed trace of the run to this file, for a bug report. |  |
| `--json` |  | print the result as JSON on stdout instead of the text form, for scripts and agents. |  |
| `--format` | `json\|text` | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |

Described in [verify-edit](../../docs/wiki/verify-edit.md).

### warm-rule-cache

Fills the lint rule cache for a project index; index runs warm it, or start it in the background (--rule-cache-warm).

```text
drag-lint warm-rule-cache --db <project.sqlite> [--library-db <lib.sqlite>] [--detached]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--db` | `<project.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--library-db` | `<lib.sqlite>` | a second index (platform library) consulted for symbols this project index cannot resolve; repeatable. A path that is no file is refused, exit 2. |  |
| `--detached` |  |  |  |

Described in [warm-rule-cache](../../docs/wiki/warm-rule-cache.md).

### wiki

Looks up the dl:wiki concept topics a team has written into their own doc comments, and routes a human phrase to the code that implements it.

```text
drag-lint wiki --term "<phrase>" | --list | --check [--json] [--db <file.sqlite>] (dl:wiki CONCEPT topics written in doc comments: --term routes a human word or alias ("the scheduler") to the owning symbol, --list prints every topic, --check resolves every SeeCode entry and exits 1 on drift. Authoring format: docs\Wiki-Blocks-Authoring.md beside the program)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--format` | `json` | the same as --json. |  |
| `--term` |  |  |  |
| `--list` |  |  |  |
| `--check` |  |  |  |
| `--json` |  |  |  |
| `--db` | `<file.sqlite>` |  |  |

Described in:

* [wiki](../../docs/wiki/wiki.md)
* [dl:wiki concept blocks](../../docs/wiki/Wiki-Blocks-Authoring.md)

### wiring

Surfaces bindings the compiler does not make obvious: Spring4D container registrations and DFM event hookups for a type.

```text
drag-lint wiring --qname <IIntf|TForm> [--db <file.sqlite>] [--format text|json] (Spring4D DI + DFM event edges)
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--qname` | `<IIntf\|TForm>` | the fully qualified symbol (Unit.TType.Member) the command works on; unambiguous where --name is not. |  |
| `--db` | `<file.sqlite>` | the index database to read (or write); default: the project database resolved from the current folder. See resolve-dbs. |  |
| `--format` |  | output format of the report (text, json, markdown, csv, html or a graph format, as the verb offers); default: text. |  |
| `--coverage` |  | include the coverage figures. |  |

Described in [Show Wiring (Spring4D DI + DFM events)](../../docs/wiki/Show-Wiring-Spring4D-DI-DFM-events.md).

### workspace

Registers a project file into a .drag-lint-workspace.json workspace config, so multi-project workspace commands know about it.

```text
drag-lint workspace index [--config <.drag-lint-workspace.json>]
drag-lint workspace add <projfile> [--config <.drag-lint-workspace.json>]
drag-lint workspace status [--config <.drag-lint-workspace.json>]
```

| Flag | Argument | Meaning | Default |
| --- | --- | --- | --- |
| `--config` | `<.drag-lint-workspace.json>` | configuration file (JSON) that replaces the default one found next to the project or the exe. |  |

Described in:

* [workspace add](../../docs/wiki/workspace-add.md)
* [workspace index](../../docs/wiki/workspace-index.md)
* [workspace status](../../docs/wiki/workspace-status.md)

## Flag aliases

A verb's usage line names the canonical flag only. Each alias is accepted wherever its canonical flag is and means exactly the same, so scripts that use one keep working; write the canonical spelling. `drag-lint --help` lists them in its "Flag aliases:" section. Policy: `docs/CLI-FLAG-ALIASES.md`.

| Canonical | Aliases | Why |
|---|---|---|
| `--force-reparse` | `--no-skip` | back-compat: the first spelling of the index re-parse switch |
| `--help` | `-h`, `-?` | convention: the short help tokens every CLI user tries first |
| `--in` | `--file` | one input-file option (TArgs.InFile); --in is the spelling the ask verb's own parser accepts, so it is the one that works on every verb |
| `--output` | `--out`, `--report` | back-compat: scripts that use --out keep working; --report (1.52) names the lint-all report file |
| `--scan-libraries-win` | `--scan-libraries` | back-compat: the spelling before --scan-libraries-all existed |

