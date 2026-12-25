---
rule: anonymous-thread-not-started
units: System.SysUtils, System.Classes
---

# anonymous-thread-not-started

CreateAnonymousThread only creates the thread, suspended. Without Start the code never runs, nobody is told, and the thread object leaks.

## Wrong

```pascal
procedure SaveInBackground(const ASave: TProc);
begin
  TThread.CreateAnonymousThread(ASave);
end;
```

## Right

```pascal
procedure SaveInBackground(const ASave: TProc);
begin
  TThread.CreateAnonymousThread(ASave).Start;
end;
```
