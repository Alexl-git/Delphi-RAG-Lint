---
rule: manual-inrange
units: System.Math
---

# manual-inrange

Two comparisons repeat the value, and one of them is easy to get wrong. InRange states the intent.

## Wrong

```pascal
function IsPercent(AValue: Integer): Boolean;
begin
  Result := (AValue >= 0) and (AValue <= 100);
end;
```

## Right

```pascal
function IsPercent(AValue: Integer): Boolean;
begin
  Result := InRange(AValue, 0, 100);
end;
```
