---
rule: suboptimal-math
units: System.Math
---

# suboptimal-math

Power computes through a logarithm. Sqr is exact, faster and says what is meant.

## Wrong

```pascal
function Area(ARadius: Double): Double;
begin
  Result := Pi * Power(ARadius, 2);
end;
```

## Right

```pascal
function Area(ARadius: Double): Double;
begin
  Result := Pi * Sqr(ARadius);
end;
```
