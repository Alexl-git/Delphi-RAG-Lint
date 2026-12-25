---
rule: unused-unit-in-uses
scope: project
---

# unused-unit-in-uses

Nothing of Shop.Prices is used here. The entry costs compile time, and it tells the reader about a dependency that does not exist.

## Wrong

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);
begin
  Writeln(ACount);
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

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

procedure PrintOrder(ACount: Integer);

implementation

procedure PrintOrder(ACount: Integer);
begin
  Writeln(ACount);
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
