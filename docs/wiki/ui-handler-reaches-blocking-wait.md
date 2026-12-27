# ui-handler-reaches-blocking-wait

A lint rule for an event of a form or frame that reaches `Sleep`, `WaitFor` or a similar wait through other
routines. The window does not paint and does not answer until the wait is over. **OFF** by default,
category `bug-patterns`, severity `warning`, no autofix. Project-wide: it runs in `lint-all`, not in
`lint <file>`.

```text
drag-lint lint-all --db _D-RAG\App.sqlite --rule ui-handler-reaches-blocking-wait
```

```pascal
procedure Retry;
begin
  Sleep(2000);
end;

procedure TMainForm.btnCopyClick(Sender: TObject);
begin
  Retry;                         // reported
end;
```

```text
TMainForm.btnCopyClick (btnCopy.OnClick) reaches Sleep(2000) at Main.pas:82 through Retry
```

The finding stands on the call in the event handler. One wait gives one finding: the first event that
reaches it, with the number of the events that do.

## Beside the other two rules

`blocking-call-in-main-thread` and `sleep-in-vcl` look at the call itself. This rule reports only a wait
that is at least one routine away from the event, so the same place is never reported twice.

## What it follows

* **Events** set in the form designer or in code, on a form or a frame. A data module does not count.
* **Calls** that the index resolved, up to **6 calls deep**, by the shortest way.
* **Waits:** `Sleep`, `SleepEx`, `TThread.Sleep`, `WaitForSingleObject(Ex)`, `WaitForMultipleObjects(Ex)`,
  `SignalObjectAndWait`, `TThread.WaitFor`, `WaitFor` of the `System.SyncObjs` classes, and `Wait`,
  `WaitForAll`, `WaitForAny` of `TTask`.

## What stays silent

* A call or a wait in code that never runs: behind a constant condition such as `if False then`, or after `Exit`.
* A wait of a known time under 50 ms, zero included. The time may be a literal, a constant, or an argument
  of the call that leads to the wait.
* An anonymous method, and a routine only handed over as an argument: they usually run in a thread.
* A routine that reads `MainThreadID`: it knows which thread it is on.
* A wait of up to 250 ms in a loop that also calls `Application.ProcessMessages`.
* Taking a lock: a wait in a routine named `Lock`, `Enter`, `Acquire`, `BeginRead`, `BeginWrite` or `Busy`,
  or on something named after a mutex, lock or semaphore.
* `OnClose` and `OnDestroy`: the window goes away, and a thread has to be waited for there.
* Events of server, service, thread and worker components: they run on a thread of their own.

## Why it is OFF

On 21 project indexes it gave 38 findings, and all were read. 34 were right (89 %). The other 4: a thread that is
already done when `WaitFor` is called, a wait that needs an option to be set, a wait behind a parameter
the caller may pass as `False`, and a semaphore whose name does not say so. A later reading of 29 findings
asked whether a change is worth it: 11 were (37 %), 14 were true but short or wanted waits. The bar for a rule
that is on by default is 16 of 20 (80 %).

## What to do

Do the work in a thread and report back with `TThread.Queue`. For a retry delay, use a timer.
