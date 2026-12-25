---
rule: float-loop-counter
---

# float-loop-counter

0.1 has no exact binary value, so the steps add up to a little more or less than planned. The loop runs once too often or misses the last value.

## Wrong

```pascal
procedure PrintSteps;
var
  X: Double;
begin
  X := 0;
  while X < 1 do
  begin
    Writeln(X:0:1);
    X := X + 0.1;
  end;
end;
```

## Right

```pascal
procedure PrintSteps;
var
  I: Integer;
begin
  for I := 0 to 9 do
    Writeln(I / 10:0:1);
end;
```
