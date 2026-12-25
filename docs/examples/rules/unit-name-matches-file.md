---
rule: unit-name-matches-file
scope: project
wrong-no-compile: the compiler refuses a unit with another name than its file
---

# unit-name-matches-file

The compiler looks for a unit by its file name. After a copy of the file the name inside must change too.

## Wrong

```pascal Shop.Prices.pas
unit Shop.OldPrices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 3;
end;

end.
```

## Right

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 3;
end;

end.
```
