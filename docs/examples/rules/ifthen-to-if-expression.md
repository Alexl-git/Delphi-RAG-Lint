---
rule: ifthen-to-if-expression
---

# ifthen-to-if-expression

Both branches do the same thing, assign one variable; only the value differs. The if expression of Delphi 13 says that in one line, and no branch can forget the assignment.

## Wrong

```pascal
function ShippingCost(ATotal: Currency): Currency;
begin
  if ATotal >= 50 then
    Result := 0
  else
    Result := 4.90;
end;
```

## Right

```pascal
function ShippingCost(ATotal: Currency): Currency;
begin
  Result := if ATotal >= 50 then 0 else 4.90;
end;
```

## Delphi 5

The if expression needs Delphi 13. In older versions the if statement is the right form.
