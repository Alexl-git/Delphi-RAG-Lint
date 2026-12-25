---
rule: loop-index-exceeds-static-array
---

# loop-index-exceeds-static-array

The array ends before the loop does. Without range checking the loop writes into the memory of other variables.

## Wrong

```pascal
procedure Clear;
var
  Slots: array[0..9] of Integer;
  I: Integer;
begin
  for I := 0 to 10 do
    Slots[I] := 0;
  Writeln(Slots[0]);
end;
```

## Right

```pascal
procedure Clear;
var
  Slots: array[0..9] of Integer;
  I: Integer;
begin
  for I := Low(Slots) to High(Slots) do
    Slots[I] := 0;
  Writeln(Slots[0]);
end;
```
