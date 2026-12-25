---
rule: function-result-not-set
---

# function-result-not-set

On the path that sets no Result the function returns whatever was in the register, a different value on every call. Small orders would get a random discount here.

## Wrong

```pascal
function DiscountFor(AQuantity: Integer): Currency;
begin
  if AQuantity >= 100 then
    Result := 0.10
  else if AQuantity >= 10 then
    Result := 0.05;
end;
```

## Right

```pascal
function DiscountFor(AQuantity: Integer): Currency;
begin
  if AQuantity >= 100 then
    Result := 0.10
  else if AQuantity >= 10 then
    Result := 0.05
  else
    Result := 0;
end;
```
