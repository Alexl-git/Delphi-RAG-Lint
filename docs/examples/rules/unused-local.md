---
rule: unused-local
---

# unused-local

A local variable that is never used is left over from a change, or the code that should use it is missing.

## Wrong

```pascal
function Total(APrice, ACount: Integer): Integer;
var
  Discount: Integer;
begin
  Result := APrice * ACount;
end;
```

## Right

```pascal
function Total(APrice, ACount: Integer): Integer;
begin
  Result := APrice * ACount;
end;
```
