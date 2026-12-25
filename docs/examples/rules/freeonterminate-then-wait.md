---
rule: freeonterminate-then-wait
also: thread-use-after-free-on-terminate
units: System.Classes
---

# freeonterminate-then-wait

With FreeOnTerminate the thread object destroys itself as soon as the work is done. WaitFor may then use an object that is already gone.

## Wrong

```pascal
procedure RunAndWait(AWorker: TThread);
begin
  AWorker.FreeOnTerminate := True;
  AWorker.Start;
  AWorker.WaitFor;
end;
```

## Right

```pascal
// FreeOnTerminate stays False: the caller frees the thread.
procedure RunAndWait(AWorker: TThread);
begin
  AWorker.Start;
  AWorker.WaitFor;
end;
```
