---
rule: high-coupling
no-proof: a class would have to use more than 20 other classes
no-compile: the used classes are not declared
---

# high-coupling

A class that knows many other classes changes whenever one of them changes. It cannot be tested without building all of them.

## Wrong

```pascal
type
  TOrderScreen = class
  private
    FCustomers: TCustomerStore;
    FArticles: TArticleStore;
    FPrices: TPriceList;
    FTaxes: TTaxTable;
    FPrinter: TInvoicePrinter;
    FMailer: TMailer;
    // ... more than twenty different classes in all
  end;
```

## Right

```pascal
type
  IOrderService = interface
    procedure Place(ACustomerId, AArticleId: Integer);
  end;

  TOrderScreen = class
  private
    FOrders: IOrderService;
  end;
```
