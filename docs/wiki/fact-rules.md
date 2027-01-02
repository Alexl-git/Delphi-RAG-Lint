# Files under a lock, files in frequent events, and comments with old names

Since 2.9. Three rules, all **OFF** by default and without an autofix. Switch one on with `--enable <id>` or in the
configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule lock-held-over-io
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `lock-held-over-io` | warning | a routine reads or writes a file, a database or the network while it holds a lock that others take for work in memory | `lint-all` |
| `io-in-frequent-ui-event` | warning | an event that runs very often reads or writes a file, a database or the network | `lint-all` |
| `comment-names-missing-member` | hint | a comment writes `TFoo.Bar`, and `TFoo` has no `Bar` | `lint`, `lint-all` |

The first two follow the calls of the project, and the message shows the way: `Load > ReadFile > TFile.ReadAllText`, with the unit and the line of the last call in brackets.

## What counts as input or output

About 70 routines of the RTL, the VCL, FireDAC, Indy and Windows: file streams, `TFile`, `TDirectory.GetFiles`, `LoadFromFile`, `SaveToFile`, `CreateFile`,
`ExecSQL`, `Open` of a query, `Commit`, `CallNamedPipe`, HTTP requests. `FileExists` and `DirectoryExists` do not count, and neither does
opening a dataset that keeps its rows in memory. A call in an `except` block runs only after an error and is left out.

## lock-held-over-io

A lock around a file is often right: it is there so that two threads do not write the same file. The rule therefore wants a
proof that this lock is for something else: **another routine takes the same lock and touches no file, database or network
under it.** A call the index cannot follow, or a search in a table, is no proof. The message names that routine. It has to wait until the slow call is done.

Silent when

* more routines take the lock for input or output than for memory;
* the call works on a field or a unit variable, such as `FStream` or `FConnection`: the lock protects that object;
* the lock is given back on the way to the call;
* both routines only read, with a lock that lets readers in together;
* the routine is a constructor or a destructor;
* the calls below the routine take and give back so many locks that the lock state is not known.

## io-in-frequent-ui-event

| Event | When it counts |
|---|---|
| paint, draw and text events, `OnMouseMove`, `OnIdle`, `OnUpdate`, `OnResize`, `OnCalcFields`, `OnFilterRecord` | always |
| `OnChange` | of an edit, a memo or a search box; not of a combo box, a date or a number with arrows |
| `OnTimer` | when the interval is 10 seconds or less |
| `AfterScroll`, `OnDataChange` and the like | only for a write: loading the detail rows is what these are for |

Key events are left out: they usually wait for Enter. Also silent for a timer that its handler switches off, for a value
that is read once and kept (`if FItems = nil then FItems := Load`), and for a dataset that is opened when it is closed
(`if not Query.Active then Query.Open`).

## comment-names-missing-member

All comments are read, also those between routines and the label behind an `end`. The class must be in the project or in the library index, with all its ancestors;
if one ancestor is unknown, the rule is silent. It is silent too for

* a member of an ancestor, a class helper or a nested type;
* a member that another class of the same name has;
* a family of names: `TParams.Get*`, `TParams.SetXxx`, or `TParams.SetAs` when two or more members begin so;
* an interface behind the class name, the label of a section: `{ TComponent.IDispatch }`;
* a comment that tells of the past or the future (removed, renamed, was, added, fixed, TODO), and a list of changes with dates;
* file names, code that was commented out, and the text that `drag-lint document` writes.

A name in `<see cref="..."/>` belongs to `doc-cref-unresolved`.

## Measured

94 code bases: applications, open source libraries, the RTL and VCL, and drag-lint. "Read" is the number of findings compared with
the source. The same line in two code bases counts once.

| Rule | Findings | Read | Right |
|---|---|---|---|
| `comment-names-missing-member` | 81 | 81 | 79; one quotes a message of the compiler, one names a field that the record shows only in a comment |
| `lock-held-over-io` | 7 | 7 | 7; two of them wait only at the first use |
| `io-in-frequent-ui-event` | 4 | 4 | 4 |

The last two are rare. Fewer than 20 findings are not enough to say how often such a rule is right, so they stay OFF.
