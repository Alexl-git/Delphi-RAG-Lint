---
rule: unit-too-large
scope: project
config: {"thresholds": {"unit-too-large": 18}}
---

# unit-too-large

The page sets the limit to 18 lines to show it; the normal limit is 2000. Nobody finds his way in a unit that long, and two people always change it at the same time.

## Wrong

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function NetTotal(ACount: Integer): Integer;
function GrossTotal(ACount: Integer): Integer;

implementation

function NetTotal(ACount: Integer): Integer;
begin
  Result := ACount * 10;
end;

function GrossTotal(ACount: Integer): Integer;
begin
  Result := ACount * 12;
end;

end.
```

## Right

```pascal Shop.NetPrices.pas
unit Shop.NetPrices;

interface

function NetTotal(ACount: Integer): Integer;

implementation

function NetTotal(ACount: Integer): Integer;
begin
  Result := ACount * 10;
end;

end.
```

```pascal Shop.GrossPrices.pas
unit Shop.GrossPrices;

interface

function GrossTotal(ACount: Integer): Integer;

implementation

function GrossTotal(ACount: Integer): Integer;
begin
  Result := ACount * 12;
end;

end.
```
