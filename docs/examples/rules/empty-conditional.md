---
rule: empty-conditional
units: System.Classes
also: misleading-indentation
---

# empty-conditional

The semicolon after "then" ends the if. The next line always runs, so the list is emptied every time.

## Wrong

```pascal
procedure ClearIfFull(ALines: TStrings; AMax: Integer);
begin
  if ALines.Count > AMax then;
    ALines.Clear;
end;
```

## Right

```pascal
procedure ClearIfFull(ALines: TStrings; AMax: Integer);
begin
  if ALines.Count > AMax then
    ALines.Clear;
end;
```
