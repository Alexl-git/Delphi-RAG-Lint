---
rule: randomize-in-loop
---

# randomize-in-loop

Randomize seeds the generator from the clock. Called in a tight loop it sets the same seed again and again, so the "random" values repeat.

## Wrong

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  for I := Low(ARolls) to High(ARolls) do
  begin
    Randomize;
    ARolls[I] := Random(6) + 1;
  end;
end;
```

## Right

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  Randomize;
  for I := Low(ARolls) to High(ARolls) do
    ARolls[I] := Random(6) + 1;
end;
```
