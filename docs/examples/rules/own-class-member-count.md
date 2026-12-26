---
rule: own-class-member-count
no-proof: a class would need more than 60 members
no-compile: the bodies of the routines are left out
---

# own-class-member-count

A sample of a rule of your own (a query on the index). A class with this many members does several jobs, and every change to one of them can break the others. Set the number your team wants in the query.

## Wrong

```pascal
type
  TOrderManager = class
  private
    FConnection: TOrderConnection;
    FPrinter: TOrderPrinter;
  public
    procedure Load;
    procedure Save;
    procedure Print;
    procedure SendMail;
    procedure CalculateTax;
    // ... more than sixty fields, methods and properties
  end;
```

## Right

```pascal
type
  TOrderStore = class
  public
    procedure Load;
    procedure Save;
  end;

  TOrderReport = class
  public
    procedure Print;
    procedure SendMail;
  end;
```