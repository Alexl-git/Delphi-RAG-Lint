---
rule: start-value-lost-in-trygetvalue
---

# start-value-lost-in-trygetvalue

A customer without a rate should pay the full price, factor 1. TryGetValue writes 0 into Result when the key is missing, so the customer pays nothing.

## Wrong

```pascal
unit Discounts;

interface

uses
  System.Generics.Collections;

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;

implementation

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;
begin
  Result := 1.0;
  ARates.TryGetValue(ACustomer, Result);
end;

end.
```

## Right

```pascal
unit Discounts;

interface

uses
  System.Generics.Collections;

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;

implementation

function PriceFactor(ARates: TDictionary<string, Double>; const ACustomer: string): Double;
begin
  if not ARates.TryGetValue(ACustomer, Result) then
    Result := 1.0;
end;

end.
```
