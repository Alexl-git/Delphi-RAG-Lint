---
rule: unrelated-class-cast
scope: project
---

# unrelated-class-cast

The two classes have no common line of descent, so the cast makes one object look like something it is not. Its fields then read wrong memory.

## Wrong

```pascal
type
  TCustomer = class
    Name: string;
  end;

  TInvoice = class
    Number: string;
  end;

function Title(ACustomer: TCustomer): string;
begin
  Result := TInvoice(ACustomer).Number;
end;
```

## Right

```pascal
type
  TCustomer = class
    Name: string;
  end;

  TInvoice = class
    Number: string;
  end;

function Title(ACustomer: TCustomer): string;
begin
  Result := ACustomer.Name;
end;
```
