---
rule: overflow-test-after-arithmetic
---

# overflow-test-after-arithmetic

The test looks at a sum that has already wrapped, or that raised before the test was reached when overflow checks are on.

## Wrong

```pascal
function Fits(AUsed, AMore: Integer): Boolean;
begin
  Result := not (AUsed + AMore < AUsed);
end;
```

## Right

```pascal
function Fits(AUsed, AMore: Integer): Boolean;
begin
  Result := AMore <= MaxInt - AUsed;
end;
```
