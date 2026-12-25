---
rule: cycle-participant-unit
scope: project
also: circular-uses
---

# cycle-participant-unit

Prices needs Discounts, and Discounts needs Prices. Neither can be tested alone, and a change in one rebuilds both. Hand the value over, and one direction is gone.

## Wrong

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  Discounts;

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - Discount;
end;

end.
```

```pascal
unit Discounts;

interface

function Discount: Currency;

implementation

uses
  Prices;

function Discount: Currency;
begin
  Result := ListPrice / 4;
end;

end.
```

## Right

```pascal
unit Prices;

interface

function ListPrice: Currency;
function FinalPrice: Currency;

implementation

uses
  Discounts;

function ListPrice: Currency;
begin
  Result := 8;
end;

function FinalPrice: Currency;
begin
  Result := ListPrice - DiscountFor(ListPrice);
end;

end.
```

```pascal
unit Discounts;

interface

function DiscountFor(APrice: Currency): Currency;

implementation

function DiscountFor(APrice: Currency): Currency;
begin
  Result := APrice / 4;
end;

end.
```
