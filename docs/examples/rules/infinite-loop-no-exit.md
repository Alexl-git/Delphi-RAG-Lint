---
rule: infinite-loop-no-exit
units: System.Classes
---

# infinite-loop-no-exit

Nothing leaves the loop, so the routine never returns and one processor core runs at full load.

## Wrong

```pascal
procedure Drain(AQueue: TStrings);
begin
  while True do
    if AQueue.Count > 0 then
      AQueue.Delete(0);
end;
```

## Right

```pascal
procedure Drain(AQueue: TStrings);
begin
  while AQueue.Count > 0 do
    AQueue.Delete(0);
end;
```
