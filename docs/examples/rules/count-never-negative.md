---
rule: count-never-negative
units: System.Classes
---

# count-never-negative

An empty list has the count 0. `Count >= 0` is therefore true for every list, and the line behind it runs for an empty one too.

## Wrong

```pascal
function FirstLine(const ALines: TStrings): string;
begin
  Result := '';
  if ALines.Count >= 0 then
    Result := ALines[0];
end;
```

## Right

```pascal
function FirstLine(const ALines: TStrings): string;
begin
  Result := '';
  if ALines.Count > 0 then
    Result := ALines[0];
end;
```
