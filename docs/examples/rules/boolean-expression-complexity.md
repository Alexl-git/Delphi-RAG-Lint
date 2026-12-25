---
rule: boolean-expression-complexity
---

# boolean-expression-complexity

Nobody can check eight conditions in one line. Parts with a name can be read, tested and changed one by one.

## Wrong

```pascal
type
  TOrder = record
    Paid, InStock, Blocked, Abroad, HasPapers, Weekend, Express, Test: Boolean;
  end;

function CanShip(const AOrder: TOrder): Boolean;
begin
  Result := AOrder.Paid and AOrder.InStock and not AOrder.Blocked and not AOrder.Test and
    (not AOrder.Abroad or AOrder.HasPapers) and (not AOrder.Weekend or AOrder.Express);
end;
```

## Right

```pascal
type
  TOrder = record
    Paid, InStock, Blocked, Abroad, HasPapers, Weekend, Express, Test: Boolean;
  end;

function CanShip(const AOrder: TOrder): Boolean;
var
  OrderReady: Boolean;
  PapersReady: Boolean;
  DayAllowed: Boolean;
begin
  OrderReady := AOrder.Paid and AOrder.InStock and not AOrder.Blocked and not AOrder.Test;
  PapersReady := not AOrder.Abroad or AOrder.HasPapers;
  DayAllowed := not AOrder.Weekend or AOrder.Express;
  Result := OrderReady and PapersReady and DayAllowed;
end;
```
