---
rule: unit-used-by-no-unit
scope: project
---

# unit-used-by-no-unit

The unit is only in the project file. Nobody calls it, but everybody still reads and repairs it.

## Wrong

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
  Shop.OldPrices in 'Shop.OldPrices.pas',
  Shop.Prices in 'Shop.Prices.pas',
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);
begin
  Writeln(Total(ACount));
end;

end.
```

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

```pascal Shop.OldPrices.pas
unit Shop.OldPrices;

interface

function OldTotal(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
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
  Shop.Prices in 'Shop.Prices.pas',
  Shop.Orders in 'Shop.Orders.pas';

begin
  PrintOrder(2);
end.
```

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);
begin
  Writeln(Total(ACount));
end;

end.
```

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
