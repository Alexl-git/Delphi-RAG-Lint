---
rule: unit-missing-from-uses
scope: project
library: yes
wrong-no-compile: Total is not known without the uses clause
---

# unit-missing-from-uses

The compiler only says "Undeclared identifier: 'Total'". The rule also names the unit that declares it.

## Wrong

```pascal Shop.Orders.pas
unit Shop.Orders;

interface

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
