---
rule: uses-movable-to-implementation
scope: project
---

# uses-movable-to-implementation

Only the implementation needs Shop.Prices. In the interface it makes every unit that uses Shop.Orders wait for it, and it is one step towards a circular reference.

## Wrong

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

uses
  Shop.Prices;

procedure PrintOrder(ACount: Integer);

implementation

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
