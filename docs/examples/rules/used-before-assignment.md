---
rule: used-before-assignment
---

# used-before-assignment

A local number is not set to 0 when the routine starts; it holds what was left on the stack. The total is right in the test and wrong at the customer.

## Wrong

```pascal
function TotalOf(const APrices: array of Currency): Currency;
var
  Sum: Currency;
  I: Integer;
begin
  for I := Low(APrices) to High(APrices) do
    Sum := Sum + APrices[I];
  Result := Sum;
end;
```

## Right

```pascal
function TotalOf(const APrices: array of Currency): Currency;
var
  I: Integer;
begin
  Result := 0;
  for I := Low(APrices) to High(APrices) do
    Result := Result + APrices[I];
end;
```
