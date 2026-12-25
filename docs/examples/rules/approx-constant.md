---
rule: approx-constant
---

# approx-constant

A constant typed by hand is less exact than the one the compiler knows, and a wrong digit is hard to see. Pi has a name.

## Wrong

```pascal
function CircleArea(ARadius: Double): Double;
begin
  Result := 3.14159 * ARadius * ARadius;
end;
```

## Right

```pascal
function CircleArea(ARadius: Double): Double;
begin
  Result := Pi * ARadius * ARadius;
end;
```
