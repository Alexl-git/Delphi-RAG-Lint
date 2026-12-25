---
rule: integer-division-to-float
---

# integer-division-to-float

div drops the fraction before the value reaches the floating-point variable.

## Wrong

```pascal
function Average(ASum, ACount: Integer): Double;
var
  Quotient: Double;
begin
  Quotient := ASum div ACount;
  Result := Quotient;
end;
```

## Right

```pascal
function Average(ASum, ACount: Integer): Double;
var
  Quotient: Double;
begin
  Quotient := ASum / ACount;
  Result := Quotient;
end;
```
