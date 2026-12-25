---
rule: unit-not-in-dpr
scope: project
---

# unit-not-in-dpr

The compiler finds the unit through the search path, and the project manager does not show it. On another computer it finds another copy, or none.

## Wrong

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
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
