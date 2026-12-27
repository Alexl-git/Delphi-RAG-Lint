---
rule: god-class
scope: project
no-compile: the methods are only declared
---

# god-class

A class that stores, calculates, prints and sends does too much. Every change touches it, and no part of it can be used or tested alone.

## Wrong

```pascal
type
  TInvoiceManager = class
  protected
    FNumber: Integer;
    FCustomerId: Integer;
    FCustomerName: string;
    FStreet: string;
    FCity: string;
    FTaxNumber: string;
    FNet: Currency;
    FTax: Currency;
    FTotal: Currency;
    FDiscount: Currency;
    FPrinterName: string;
    FLeftMargin: Integer;
    FMailServer: string;
    FMailUser: string;
    FExportFolder: string;
    FLogFile: string;
  public
    procedure LoadInvoice;
    procedure SaveInvoice;
    procedure DeleteInvoice;
    procedure FindInvoice;
    procedure NextNumber;
    procedure CalculateNet;
    procedure CalculateTax;
    procedure CalculateTotal;
    procedure ApplyDiscount;
    procedure RoundAmount;
    procedure ValidateCustomer;
    procedure ValidateAddress;
    procedure ValidateTaxNumber;
    procedure PrintInvoice;
    procedure PrintReminder;
    procedure PrintLabel;
    procedure SendByMail;
    procedure SendReminder;
    procedure ExportToCsv;
    procedure ExportToXml;
    procedure WriteLog;
  end;
```

## Right

```pascal
type
  TInvoiceCalculator = class
  protected
    FNet: Currency;
    FTax: Currency;
  public
    procedure CalculateTax;
    procedure CalculateTotal;
  end;

  TInvoiceStore = class
  protected
    FNumber: Integer;
  public
    procedure LoadInvoice;
    procedure SaveInvoice;
  end;

  TInvoiceSender = class
  protected
    FMailServer: string;
  public
    procedure SendByMail;
  end;
```
