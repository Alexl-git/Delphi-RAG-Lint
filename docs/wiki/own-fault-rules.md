# Rules that come from faults of our own

Since 2.10. Six rules without an autofix. Each of them reports a fault that this program or its RAD Studio plugin really had. Switch one on with `--enable <id>`
or in the configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule result-record-field-not-set
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Default | Reports | Runs in |
|---|---|---|---|---|
| `result-record-field-not-set` | warning | **ON** | a function returns a record with a field it did not set, and other code reads that field | `lint-all` |
| `modal-window-in-synchronize` | warning | ON | code given to `Synchronize` or `Queue` opens a window that waits for the user | `lint-all` |
| `dataset-event-reenters` | warning | OFF | an event of a dataset makes the dataset fire the same event again | `lint-all` |
| `regex-compiled-per-call` | hint | OFF | a routine compiles a constant pattern in every call, and a loop calls that routine | `lint-all` |
| `non-ascii-literal-in-ansi-file` | warning | **ON** | a text with a character outside ASCII in a file that is neither UTF-8 nor marked | `lint`, `lint-all` |
| `comment-in-form-file` | error | **ON** | a comment in a text form file | `lint`, `lint-all` |

## result-record-field-not-set

The compiler clears the strings, interfaces and dynamic arrays of a record result. A number, a Boolean, an enumeration, a pointer or an
object keeps what was in that memory before. `function-result-not-set` and the compiler are content when one field is set; this rule
follows every way through the function and looks at each field. The message says whether the function never sets the field or
leaves it out on some way, and names one place that reads it.

Silent when one field says which of the others count: `Result.Kind := mkText` in one function and `mkNumber` in another, or `Result.Id := 0` for
nothing found.

Silent also when the function uses `Result` as a whole first (`Result := Default(TAnswer)`, `Result.Init`, `Fill(Result)`,
`FillChar(Result, ..)`); when no code of the project reads the field; for a way that ends with an exception; for a record with a
variant part or with `class operator Initialize`; for a record name that the project declares twice; and for a function with a nested routine
or an anonymous method.

## modal-window-in-synchronize

The main thread takes the waiting calls as one list and runs them one after the other. While one of them shows a message, the calls behind
it wait, and so does every thread that stands in `Synchronize` for one of them. The thread that asked waits until the user comes back.

The rule follows calls that the index bound with certainty, up to five calls deep, and names the way to the window. The queued code is an
anonymous method or a method of the same object. `ShowMessage`, `MessageDlg`, `InputBox`, `Application.MessageBox`, `TForm.ShowModal` and the
common dialogs count.

One finding for each routine and method. `ForceQueue` is not looked at: it is the usual way to open a window after the running event. When nothing
else in the program uses the queue, only the thread itself waits: mark such a place as reviewed (`dl:ok`).

## dataset-event-reenters

`Post` in `BeforePost`, a move to another record in `AfterScroll` or `BeforePost` (a move posts first), `Edit` and `Post` in `AfterPost`, `Insert` in
`AfterInsert`: each run of the handler starts the next one. `OnCalcFields` and `OnFilterRecord` run while the dataset reads a record;
there every move, edit or refresh is reported.

The form file must connect the handler with the event, and the call must go to the same dataset: its component name or the parameter
of the handler. Calls of the same form are followed, up to three calls deep.

Silent when something can stop the second run: an `if` or `case` around the call, an `if .. then Exit` before it, an `except` part,
or a handler that is taken off the dataset. In `OnCalcFields` and `OnFilterRecord` only a condition on the `State` of the dataset helps.

## regex-compiled-per-call

`regex-created-in-loop` reports a pattern that is compiled inside a loop. This rule reports the same cost when the loop stands in another
routine. The run-time library keeps no compiled patterns. The pattern must consist of texts written in the routine; a pattern with a
parameter or a variable in it is silent. One finding for each routine.

## non-ascii-literal-in-ansi-file

The compiler reads a file without a byte order mark in the code page of the computer it runs on. A character outside ASCII then
becomes another one on a computer with another code page. One finding for each file, on the first such text, with their number.
A comment is silent. A file that is UTF-8 without a mark belongs to `source-utf8-without-bom`.

A project that sets the code page in its options (`--codepage`, "Code page" on the Compiling page) reads all its files the same way on every
computer; since 2.14 the rule is silent there when the index has read those options.

## comment-in-form-file

The form file format has no comments. `//`, `{ }` and `(* *)` stop the build with "E2161 Error: RLINK32: Error opening file" and the name of the form
file, without a line, and Delphi cannot open the form. All three forms were tried with the 64-bit compiler, behind a value and on a line of
their own. One finding for each file, on the first comment, with the number of lines that have one.

A form file that begins with `{$IFDEF` or holds one is a template and is silent.

## Measured

Twenty-two code bases: applications, open source libraries, the demos and sources that come with RAD Studio, and drag-lint. "Read" is the number of
findings compared with the source.

| Rule | Findings | Read | Right |
|---|---|---|---|
| `result-record-field-not-set` | 36 | 36 | 34; 23 of them are one Boolean that 23 chart functions of drag-lint never set. Of the other 11 right ones, 3 do no harm: nobody reads the field of that result |
| `non-ascii-literal-in-ansi-file` | 232 files in 14 code bases | 36 | all |
| `modal-window-in-synchronize` | 27, over 10 different ways to a window | 27 | the window is there each time, in four code bases (two of them share units, 21 findings are in one program); one is on purpose |
| `regex-compiled-per-call` | 275, of them 272 in drag-lint | 23 | all |
| `dataset-event-reenters` | 0 | - | 192 handlers call their own dataset; each call stands behind a condition |
| `comment-in-form-file` | 0 | - | the compiler refuses such a file, so no project that builds has one |

The two wrong ones: a function calls a routine that always raises an exception on that way, and a function keeps in a Boolean which way it
took. Copies of one code base are counted once.

## Not built

Two more ideas were measured and dropped. *The same costly call twice in one routine*: 32 places after narrowing, at most six of them
real; `effect-free-in-loop-invariant` and `query-in-loop` report the ones that matter. *A stored event that checks another limit than the
database*: the only repository with stored events that we have holds 7 such checks. Each table has a CHECK of its own, but the repository does
not hold its text, so there is nothing to compare.
