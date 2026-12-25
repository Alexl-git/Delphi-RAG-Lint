---
rule: wait-while-holding-lock
units: System.SyncObjs, System.Classes, Winapi.Windows
---

# wait-while-holding-lock

Other threads that need the lock wait as long as the sleep or wait lasts, and a wait for one of them never ends.

## Wrong

```pascal
procedure Pause(ALock: TCriticalSection);
begin
  ALock.Enter;
  try
    Sleep(100);
  finally
    ALock.Leave;
  end;
end;
```

## Right

```pascal
procedure Pause(ALock: TCriticalSection);
begin
  ALock.Enter;
  try
    Writeln('locked work');
  finally
    ALock.Leave;
  end;
  Sleep(100);
end;
```
