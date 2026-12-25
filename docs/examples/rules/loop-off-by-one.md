---
rule: loop-off-by-one
units: System.Classes
---

# loop-off-by-one

The last valid index is Count - 1. The first pass deletes past the end of the list and raises.

## Wrong

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count downto 0 do
    AList.Delete(I);
end;
```

## Right

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 downto 0 do
    AList.Delete(I);
end;
```
