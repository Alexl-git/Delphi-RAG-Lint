---
rule: min-max-constant-result
units: System.Math
---

# min-max-constant-result

The bounds are swapped, so the result is always the same bound and the value is ignored.

## Wrong

```pascal
function ClampPercent(AValue: Integer): Integer;
begin
  Result := Min(Max(AValue, 100), 0);
end;
```

## Right

```pascal
function ClampPercent(AValue: Integer): Integer;
begin
  Result := Max(Min(AValue, 100), 0);
end;
```
