# lock-on-shared-object

A lint rule for a monitor taken on `Self` in a class that other units can see. **OFF** by default
(`drag-lint lint <file> --rule lock-on-shared-object`, or `--enable lock-on-shared-object`),
category `bug-patterns`, severity `warning`, no autofix.

```pascal
procedure TJobQueue.Push(AJob: TJob);
begin
  TMonitor.Enter(Self);      // any code that holds the queue can take the same lock
  try
    FJobs.Add(AJob);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

Any caller that holds the instance can lock it too. A caller that locks the queue for its own
purpose and then calls in, while another thread does the two in the other order, deadlocks; nothing
in the class shows it. Lock a private object made for the purpose instead (`FLock: TObject`).

Reported: `TMonitor.Enter(Self)`, `TMonitor.TryEnter(Self)`, `MonitorEnter(Self)` and
`MonitorTryEnter(Self)`, also through `TObject(Self)`, in a method of a class declared in the
interface section, in a nested class of one, and inside an anonymous method of such a method.

Silent: a class declared in the implementation section or in a program (no other unit can hold it),
a private lock field, a local object, any argument that is not `Self`, and `TMonitor.Exit`.

A monitor on a string, a class reference, `Application` or `Screen` is `lock-on-unsuitable-object`.

## Why it is OFF

The rule shows that the lock *can* be shared, not that some caller shares it. All 21 sites found on
real code matched the definition above; whether each can deadlock was not judged. A class that locks
itself on purpose and says so in its contract is reported too: review it with a `dl:ok` marker.