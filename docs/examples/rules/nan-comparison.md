---
rule: nan-comparison
units: System.Math
also: float-equality-comparison
---

# nan-comparison

NaN is not equal to anything, not even to itself. The test is always False.

## Wrong

```pascal
function IsMissing(const AValue: Double): Boolean;
begin
  Result := AValue = NaN;
end;
```

## Right

```pascal
function IsMissing(const AValue: Double): Boolean;
begin
  Result := IsNan(AValue);
end;
```
