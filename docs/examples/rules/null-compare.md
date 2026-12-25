---
rule: null-compare
units: System.Variants
---

# null-compare

A comparison with Null depends on global variant settings and often raises or returns False for a Null value.

## Wrong

```pascal
function IsEmptyField(const AValue: Variant): Boolean;
begin
  Result := AValue = Null;
end;
```

## Right

```pascal
function IsEmptyField(const AValue: Variant): Boolean;
begin
  Result := VarIsNull(AValue);
end;
```
