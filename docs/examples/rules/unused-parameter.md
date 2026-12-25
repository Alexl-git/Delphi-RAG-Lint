---
rule: unused-parameter
---

# unused-parameter

The caller takes care to pass a value that changes nothing. Either the code forgot it or the parameter can go.

## Wrong

```pascal
function Total(APrice, ACount, ADiscount: Integer): Integer;
begin
  Result := APrice * ACount;
end;
```

## Right

```pascal
function Total(APrice, ACount, ADiscount: Integer): Integer;
begin
  Result := APrice * ACount - ADiscount;
end;
```
