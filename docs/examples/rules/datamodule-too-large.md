---
rule: datamodule-too-large
no-compile: only the outline of the modules is shown
no-proof: the module would need more than 300 components
---

# datamodule-too-large

One data module for the whole program: every window opens it, every change touches it, and two developers cannot work on it at the same time. Think of 300 datasets behind these lines. One module for each part of the business stays small.

## Wrong

```pascal
type
  TMainModule = class(TDataModule)
    Customers: TClientDataSet;
    CustomerAddresses: TClientDataSet;
    Orders: TClientDataSet;
    OrderLines: TClientDataSet;
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  end;
```

## Right

```pascal
type
  TCustomerModule = class(TDataModule)
    Customers: TClientDataSet;
    CustomerAddresses: TClientDataSet;
  end;

  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrderLines: TClientDataSet;
  end;

  TStaffModule = class(TDataModule)
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  end;
```
