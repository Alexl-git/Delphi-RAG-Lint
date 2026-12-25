# user-input-inside-transaction

A lint rule for code that lets the user click while a database transaction is open: it runs the message loop
(`Application.ProcessMessages`) or shows a message box or a modal form. **OFF** by default, category
`bug-patterns`, severity `warning`, no autofix. Project-wide: it runs in `lint-all`, not in `lint <file>`.

```text
drag-lint lint-all --db _D-RAG\App.sqlite --rule user-input-inside-transaction
```

```pascal
FConn.StartTransaction;
while not Source.Eof do
begin
  CopyRow;
  ProgressBar.StepIt;
  Application.ProcessMessages;   // reported: every button of the program works here
  Source.Next;
end;
FConn.Commit;
Application.ProcessMessages;     // silent: the transaction is over
```

`ProcessMessages` is written to repaint a progress bar, but it also runs every click that waits. The user can
start the same work a second time, start other work on the same connection, or close the program with half of
the rows written. A message box or a modal form has a second problem: the transaction keeps its locks until
the user comes back and answers.

The message shows the calls down to the place and where the transaction started:

```text
TStore.Deep > TStore.Progress > Application.ProcessMessages (Store.pas:113) lets the user click while a
database transaction is open (FConn.StartTransaction at line 165)
```

A dialog reads `ShowMessage waits for the user while a database transaction is open`.

## What it follows

* **Start and end.** `StartTransaction`, `BeginTransaction` and `BeginTrans` of FireDAC, IBX, dbExpress,
  ADO and BDE. Every `Commit...` and `Rollback...` ends the open range, the `Retaining` forms included.
  A routine of yours that starts or ends a transaction counts at the place that calls it.
* **Control flow, not line order.** `if`, `case`, loops, `try`, `Exit`, `Break`, `Continue` and `raise` are
  followed. An `except` part starts with the transaction open when a statement of the `try` part can raise
  while it is open. `if Conn.InTransaction then` splits the two cases.
* **Calls.** Only calls that the index resolved, up to **5 calls deep** from the routine that holds the
  transaction open. An interface call is followed when the interface has one implementation.
* **Code that never runs** counts for nothing: the part of an `if` that a constant condition excludes
  (`if False then`, a constant of the project, `not`, `and`, `or`, `1 = 2`), and the body of `while False`. A
  `Commit` in such a part does not close the transaction either.
* **Worker threads.** A routine is silent when every known way to it starts in `Execute` of a `TThread`
  class, in an anonymous method given to `TThread.CreateAnonymousThread`, `TTask` or `TParallel.For`, or in
  code that never runs. One caller on the main thread, a caller through `Synchronize` or `Queue`, or an event
  that is bound to the routine is enough to report it.
* **One finding per transaction start** in a routine: the first place, with "again at line N" for the next.

## What it does not see

* A call that the index could not resolve, and a dialog more than 5 calls away.
* Code in an anonymous method: it may run later or on another thread.
* A routine with a `goto`.
* Which of two connections is meant: any `Commit` or `Rollback` ends the open range.
* A transaction that a component opens on its own (FireDAC `AutoStart`, a dataset with its own transaction).
* That the program disables its windows before it runs the message loop: it is reported all the same.
* A constant whose name is also a variable, a field or another value somewhere in the project: its condition
  counts as open.

## Why it is OFF

On 21 project indexes it gave 78 findings in three of them: 73 in one data loader, 3 in a data pump, 2 in a
FireDAC sample. All were read, and in all of them the message loop runs with the transaction open. But the 73
are one habit in one program, so they count as one sample and not as 73, and all 78 are `ProcessMessages`:
no message box and no modal form was found inside a transaction. In 3 of the 78 the harm is small: two open
transactions were still empty, and in two places the main window was disabled first. The rule stays opt-in
until it has been measured on more programs.

## What to do

To repaint a label or a progress bar, call its `Update` method instead of `ProcessMessages`. For a long load,
work in a thread, or commit in portions and run the message loop between them. Ask the user before
`StartTransaction`, and show the result after `Commit`.
