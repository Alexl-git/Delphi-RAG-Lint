# main-thread-deadlock

A lint rule for a deadlock between the main thread and a worker thread. The main thread waits for something, and
the worker that keeps it needs the main thread first. Both wait for ever and the window freezes. **OFF** by
default, category `bug-patterns`, severity `warning`, no autofix. Project-wide: it runs in `lint-all`, not in
`lint <file>`.

```text
drag-lint lint-all --db _D-RAG\App.sqlite --rule main-thread-deadlock
```

```pascal
procedure TLoader.Execute;
begin
  GLock.Enter;
  try
    Synchronize(ShowProgress);     // waits for the main thread, and keeps GLock
  finally
    GLock.Leave;
  end;
end;

procedure TMainForm.btnListClick(Sender: TObject);
begin
  GLock.Enter;                     // reported: waits for the worker
```

```text
Deadlock with the main thread: TMainForm.btnListClick (btnList.OnClick) waits here for GLock;
TLoader.Execute took it at Loader.pas:41 and needs the main thread before it gives it back:
Synchronize at Loader.pas:43 -- give it back before, or use Queue
```

The finding stands on the wait of the main thread and names both ways of calls. Whether the two threads meet is a
matter of time: the program can run well for weeks. One place that takes the lock in a worker gives one finding,
with the number of other places when there are more.

## What it needs to see

Both sides must be proven. If one is not certain, the rule is silent. In the index of a platform library, or one made with `--shallow`, no side is certain, because the uses of variables are not in it.

* **The main thread waits** for a lock (`TCriticalSection`, `EnterCriticalSection`, `TMonitor.Enter`,
  `TMultiReadExclusiveWriteSynchronizer`, `TThreadList.LockList`), or with
  `WaitForSingleObject(Worker.Handle, INFINITE)` for the end of a thread.
* **The worker needs the main thread** while it holds that lock, or before it ends: `Synchronize`, or
  `SendMessage` to the handle of a form of the project or of a control on it.
* **The main thread** is code that starts in an event of a form or frame, in its constructor or destructor, in a
  `message` method, or in a routine given to `Synchronize` or `Queue`.
* **The worker** is `Execute` of a thread class the project creates, or an anonymous method given to
  `TThread.CreateAnonymousThread`, `TTask` or `TParallel.For`.
* **Calls** that the index resolved are followed up to 8 deep. A routine that only takes the lock, or only gives
  it back, counts for its caller.
* **The same lock:** the same variable, or the same field of the same object. Two locks that only share a name
  are two locks. For a field, the rule must see that both threads use one object: the project creates only one,
  or the thread locks a field of its own and the main thread the same field of an object of that class.

## What stays silent

* `Queue`, `ForceQueue`, `PostMessage`: the worker does not wait.
* The lock is given back before `Synchronize`, also when that happens only under a condition.
* `TryEnter`, `TMonitor.Enter` with a time limit, `WaitForSingleObject` with a time limit.
* `TThread.WaitFor` on the main thread: the run-time library runs waiting `Synchronize` calls while it waits.
* A lock in a `threadvar`: every thread has its own.
* A thread class that nothing in the project creates.
* A routine that reads `MainThreadID`: it knows which thread it is on.
* Events (`TEvent`), semaphores, mutex handles and `WaitForMultipleObjects`: the source does not show who sets them.

## Beside the other rules

* `waitfor-synchronize-deadlock` reports the wait for the end of a thread when it runs without this rule, and a
  worker that waits for another thread while it holds a lock of the main thread.
* `wait-while-holding-lock` and `task-synchronize-deadlock` look at one unit; `lock-order-inversion` compares the
  order of two locks.
* `drag-lint flow --deadlocks` lists the findings of this rule and of `waitfor-synchronize-deadlock` with both sides in
  parts, and adds two locks in opposite order and callbacks under a lock. See [flow](flow.md).

## Why it is OFF

On about 30 project indexes it gave one finding, and it was right: a worker kept a critical section over a loop with
`Synchronize`, and the change event of a list box entered the same section. That is not enough data for the bar of
16 right of 20 (80 %) that a rule needs to be on by default.

## What to do

Give the lock back before `Synchronize`, or use `TThread.Queue`, which does not wait. Copy what the main thread
needs under the lock, then leave the lock and send the copy. To wait for a thread on the main thread, use
`TThread.WaitFor` instead of `WaitForSingleObject`.
