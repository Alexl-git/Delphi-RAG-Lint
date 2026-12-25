---
rule: off-by-one-count
units: System.Classes
---

# off-by-one-count

The last valid index is Count - 1. The final pass reads past the list and raises.

## Wrong

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count do
    Writeln(I, ': ', AList[I]);
end;
```

## Right

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```
