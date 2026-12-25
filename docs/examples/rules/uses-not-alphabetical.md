---
rule: uses-not-alphabetical
scope: project
config: {"thresholds": {"uses-not-alphabetical": 50}}
---

# uses-not-alphabetical

In a sorted list you see at once whether a unit is there, and two people who add a unit rarely change the same line. A question of style: the rule is off by default and speaks only where most of the list is sorted already.

## Wrong

```pascal Shop.Report.pas
unit Shop.Report;

interface

function ReportText: string;

implementation

uses
  Shop.Customers,
  Shop.Prices,
  Shop.Orders;

function ReportText: string;
begin
  Result := CustomerText + OrderText + PriceText;
end;

end.
```

```pascal Shop.Customers.pas
unit Shop.Customers;

interface

function CustomerText: string;

implementation

function CustomerText: string;
begin
  Result := 'customer ';
end;

end.
```

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

function OrderText: string;

implementation

function OrderText: string;
begin
  Result := 'order ';
end;

end.
```

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function PriceText: string;

implementation

function PriceText: string;
begin
  Result := 'price';
end;

end.
```

## Right

```pascal Shop.Report.pas
unit Shop.Report;

interface

function ReportText: string;

implementation

uses
  Shop.Customers,
  Shop.Orders,
  Shop.Prices;

function ReportText: string;
begin
  Result := CustomerText + OrderText + PriceText;
end;

end.
```

```pascal Shop.Customers.pas
unit Shop.Customers;

interface

function CustomerText: string;

implementation

function CustomerText: string;
begin
  Result := 'customer ';
end;

end.
```

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

function OrderText: string;

implementation

function OrderText: string;
begin
  Result := 'order ';
end;

end.
```

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function PriceText: string;

implementation

function PriceText: string;
begin
  Result := 'price';
end;

end.
```
