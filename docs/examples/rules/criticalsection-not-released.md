---
rule: criticalsection-not-released
units: System.SyncObjs, System.Classes
also: begin-end-pair-not-in-finally
---

# criticalsection-not-released

If Add raises an exception, Leave is never called. The next thread waits for ever, and the program hangs without any message.

## Wrong

```pascal
procedure AddLine(ALock: TCriticalSection; ALines: TStrings; const AText: string);
begin
  ALock.Enter;
  ALines.Add(AText);
  ALock.Leave;
end;
```

## Right

```pascal
procedure AddLine(ALock: TCriticalSection; ALines: TStrings; const AText: string);
begin
  ALock.Enter;
  try
    ALines.Add(AText);
  finally
    ALock.Leave;
  end;
end;
```
