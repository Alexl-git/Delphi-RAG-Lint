---
rule: uses-global-census
scope: project
also: unused-global
---

# uses-global-census

The unit takes in a long list of constants for only one of them. The one value belongs where it is used.

## Wrong

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

function Total(ACount: Integer): Integer;

implementation

uses
  Shop.Rates;

function Total(ACount: Integer): Integer;
begin
  Result := ACount * RATE_3;
end;

end.
```

```pascal Shop.Rates.pas
unit Shop.Rates;

interface

const
  RATE_1 = 1;
  RATE_2 = 2;
  RATE_3 = 3;
  RATE_4 = 4;
  RATE_5 = 5;
  RATE_6 = 6;
  RATE_7 = 7;
  RATE_8 = 8;
  RATE_9 = 9;
  RATE_10 = 10;

implementation

end.
```

## Right

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

function Total(ACount: Integer): Integer;

implementation

const
  ORDER_RATE = 3;

function Total(ACount: Integer): Integer;
begin
  Result := ACount * ORDER_RATE;
end;

end.
```
