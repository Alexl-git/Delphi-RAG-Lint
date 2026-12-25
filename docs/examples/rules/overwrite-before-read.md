---
rule: overwrite-before-read
---

# overwrite-before-read

The first value is thrown away unread. Usually the second line should have used it: here the discount is lost.

## Wrong

```pascal
function PriceWithTax(APrice, ADiscount, ATaxRate: Currency): Currency;
var
  Net: Currency;
begin
  Net := APrice - ADiscount;
  Net := APrice * (1 + ATaxRate);
  Result := Net;
end;
```

## Right

```pascal
function PriceWithTax(APrice, ADiscount, ATaxRate: Currency): Currency;
var
  Net: Currency;
begin
  Net := APrice - ADiscount;
  Result := Net * (1 + ATaxRate);
end;
```
