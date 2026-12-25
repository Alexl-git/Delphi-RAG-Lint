---
rule: identity-op
---

# identity-op

Adding 0 or multiplying by 1 changes nothing. Often another value or constant was meant.

## Wrong

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax * 1;
end;
```

## Right

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```
