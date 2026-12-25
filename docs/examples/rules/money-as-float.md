---
rule: money-as-float
---

# money-as-float

Floating-point types cannot hold 0.1 exactly. Sums of amounts drift by a cent, and totals no longer match.

## Wrong

```pascal
type
  TOrderLine = record
    Price: Double;
    Quantity: Integer;
  end;

function Total(const ALine: TOrderLine): Double;
begin
  Result := ALine.Price * ALine.Quantity;
end;
```

## Right

```pascal
type
  TOrderLine = record
    Price: Currency;
    Quantity: Integer;
  end;

function Total(const ALine: TOrderLine): Currency;
begin
  Result := ALine.Price * ALine.Quantity;
end;
```
