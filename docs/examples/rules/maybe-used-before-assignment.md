---
rule: maybe-used-before-assignment
---

# maybe-used-before-assignment

One of the ways to the last line sets no discount. For an order below 1000 the price is then multiplied by whatever was left on the stack.

## Wrong

```pascal
function PriceOf(ATotal: Currency): Currency;
var
  Percent: Integer;
begin
  if ATotal >= 1000 then
    Percent := 10;
  Result := ATotal * (100 - Percent) / 100;
end;
```

## Right

```pascal
function PriceOf(ATotal: Currency): Currency;
var
  Percent: Integer;
begin
  Percent := 0;
  if ATotal >= 1000 then
    Percent := 10;
  Result := ATotal * (100 - Percent) / 100;
end;
```