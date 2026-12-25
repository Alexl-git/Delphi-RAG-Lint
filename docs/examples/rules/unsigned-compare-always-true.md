---
rule: unsigned-compare-always-true
---

# unsigned-compare-always-true

An unsigned value is never below zero, so the test always gives the same answer and the loop or check does not do what it seems to.

## Wrong

```pascal
function IsValid(ACount: Cardinal): Boolean;
begin
  Result := ACount >= 0;
end;
```

## Right

```pascal
function IsValid(ACount: Cardinal): Boolean;
begin
  Result := ACount > 0;
end;
```
