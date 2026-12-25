---
rule: class-too-large
no-compile: only the headings of the class are shown
no-proof: the class would need more than 1500 lines
---

# class-too-large

A class that loads, checks, prints and mails has four reasons to change, and nobody can keep all of it in mind. Think of 1500 lines behind these headings: each group is a class of its own.

## Wrong

```pascal
type
  TOrderManager = class
  public
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);
    procedure CheckPrices;
    procedure CheckStock;
    procedure PrintInvoice;
    procedure PrintDeliveryNote;
  end;
```

## Right

```pascal
type
  TOrderStorage = class
  public
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);
  end;

  TOrderCheck = class
  public
    procedure CheckPrices;
    procedure CheckStock;
  end;

  TOrderPapers = class
  public
    procedure PrintInvoice;
    procedure PrintDeliveryNote;
  end;
```
