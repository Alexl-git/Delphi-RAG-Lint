---
rule: equals-unrelated-types
scope: project
---

# equals-unrelated-types

An order is never an invoice, so the answer is always False. The wrong variable was compared.

## Wrong

```pascal
type
  TOrder = class
  end;

  TInvoice = class
  end;

function SameOrder(AOrder: TOrder; AInvoice: TInvoice): Boolean;
begin
  Result := AOrder.Equals(AInvoice);
end;
```

## Right

```pascal
type
  TOrder = class
  end;

function SameOrder(AOrder, AOther: TOrder): Boolean;
begin
  Result := AOrder.Equals(AOther);
end;
```
