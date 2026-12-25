---
rule: god-class
no-proof: the class would need dozens of members to pass the threshold
no-compile: the methods are only declared
---

# god-class

A class that stores, calculates, prints and sends does too much. Every change touches it, and no part of it can be used or tested alone.

## Wrong

```pascal
type
  TInvoiceManager = class
  public
    procedure LoadFromDatabase;
    procedure SaveToDatabase;
    procedure CalculateTaxes;
    procedure ValidateCustomer;
    procedure PrintInvoice;
    procedure SendByMail;
    procedure ExportToCsv;
    // ... and thirty more methods, each with its own fields
  end;
```

## Right

```pascal
type
  TInvoiceCalculator = class
  public
    procedure CalculateTaxes;
  end;

  TInvoiceStore = class
  public
    procedure Load;
    procedure Save;
  end;

  TInvoiceSender = class
  public
    procedure SendByMail;
  end;
```
