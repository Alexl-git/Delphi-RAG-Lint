# dialog-inside-transaction

A lint rule for a message box, a modal form or the message loop that runs while a database transaction is
open. **ON** by default, category `bug-patterns`, severity `warning`, no autofix. Project-wide: it runs in
`lint-all`, not in `lint <file>`.

```text
drag-lint lint-all --db _D-RAG\App.sqlite --rule dialog-inside-transaction
```

```pascal
FConn.StartTransaction;
try
  SaveOrder;
  if Application.MessageBox('Keep it?', 'Order', MB_YESNO) = IDYES then ...  // reported
  FConn.Commit;
except
  on E: Exception do
  begin
    FConn.Rollback;
    ShowMessage(E.Message);      // silent: the transaction is over
  end;
end;
```

While the box is on the screen the transaction keeps its locks and its old record versions. The user can
go to lunch. `Application.ProcessMessages` has a second problem: the user can click a button that uses the
same connection, and that work lands in the open transaction.

The message shows the calls down to the dialog and where the transaction started:

```text
TStore.Deep > TStore.Progress > Application.ProcessMessages (Store.pas:113) runs while a database
transaction is open (FConn.StartTransaction at line 165)
```

## What it follows

* **Start and end.** `StartTransaction`, `BeginTransaction` and `BeginTrans` of FireDAC, IBX, dbExpress,
  ADO and BDE. Every `Commit...` and `Rollback...` ends the open range, the `Retaining` forms included.
  A routine of yours that starts or ends a transaction counts at the place that calls it.
* **Control flow, not line order.** `if`, `case`, loops, `try`, `Exit`, `Break`, `Continue` and `raise` are
  followed. An `except` part starts with the transaction open when a statement of the `try` part can raise
  while it is open. `if Conn.InTransaction then` splits the two cases.
* **Calls.** Only calls that the index resolved, up to **5 calls deep** from the routine that holds the
  transaction open. An interface call is followed when the interface has one implementation.
* **One finding per transaction start** in a routine: the first place, with "again at line N" for the next.

## What it does not see

* A call that the index could not resolve, and a dialog more than 5 calls away.
* Code in an anonymous method: it may run later or on another thread.
* A routine with a `goto`.
* Which of two connections is meant: any `Commit` or `Rollback` ends the open range.
* A transaction that a component opens on its own (FireDAC `AutoStart`, a dataset with its own transaction).

## Measured

21 project indexes, 87 findings in three of them (82 in one data loader, 3 in a data pump, 2 in a FireDAC
sample). 27 were read in the source, 27 were right.

## What to do

Ask before `StartTransaction`, or tell after `Commit`. For a long load, show the progress from a worker
thread, or commit in portions and run the message loop between them.
