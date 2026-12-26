---
rule: thread-use-after-free-on-terminate
units: System.Classes, System.SysUtils
also: freeonterminate-then-wait
---

# thread-use-after-free-on-terminate

A thread with FreeOnTerminate may already be gone when the next line runs. The access reads freed memory.

## Wrong

```pascal
function RunJob(AWork: TProc): TThreadID;
var
  Job: TThread;
begin
  Job := TThread.CreateAnonymousThread(AWork);
  Job.FreeOnTerminate := True;
  Job.Start;
  Result := Job.ThreadID;
end;
```

## Right

```pascal
function RunJob(AWork: TProc): TThreadID;
var
  Job: TThread;
begin
  Job := TThread.CreateAnonymousThread(AWork);
  Job.FreeOnTerminate := True;
  Result := Job.ThreadID;
  Job.Start;
end;
```

## Delphi 5

In older versions write a class that descends from TThread and put the work into its Execute. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
