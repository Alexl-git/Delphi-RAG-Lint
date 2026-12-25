---
rule: unused-public-symbol
scope: project
---

# unused-public-symbol

Nobody calls HalfTotal. A public routine looks as if other units need it, so nobody dares to change it.

## Wrong

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas';

begin
  Writeln(Total(2));
end.
```

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;
function HalfTotal(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 4;
end;

function HalfTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

end.
```

## Right

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.Prices in 'Shop.Prices.pas';

begin
  Writeln(Total(2));
end.
```

```pascal Shop.Prices.pas
unit Shop.Prices;

interface

function Total(ACount: Integer): Integer;

implementation

function Total(ACount: Integer): Integer;
begin
  Result := ACount * 4;
end;

end.
```
