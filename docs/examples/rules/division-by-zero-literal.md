---
rule: division-by-zero-literal
wrong-no-compile: the compiler refuses a division by a constant zero
---

# division-by-zero-literal

A zero that was meant as "fill in later". The line raises EZeroDivide every time.

## Wrong

```pascal
function PerDay(ATotal: Double): Double;
begin
  Result := ATotal / 0;
end;
```

## Right

```pascal
function PerDay(ATotal: Double; ADays: Integer): Double;
begin
  Result := 0;
  if ADays > 0 then
    Result := ATotal / ADays;
end;
```
