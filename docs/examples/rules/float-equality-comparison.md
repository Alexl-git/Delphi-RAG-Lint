---
rule: float-equality-comparison
units: System.Math
---

# float-equality-comparison

Most decimal fractions have no exact binary form. Two amounts that print the same can differ in the last bit, and = returns False.

## Wrong

```pascal
function IsPaidInFull(const APaid, ATotal: Double): Boolean;
begin
  if APaid = ATotal then
    Exit(True);
  Result := False;
end;
```

## Right

```pascal
function IsPaidInFull(const APaid, ATotal: Double): Boolean;
begin
  Result := SameValue(APaid, ATotal, 0.005);
end;
```
