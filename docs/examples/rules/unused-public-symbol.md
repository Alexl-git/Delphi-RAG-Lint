---
rule: unused-public-symbol
scope: project
---

# unused-public-symbol

Nobody calls HalfTotal. A public routine looks as if other units need it, so nobody dares to change it. Only routines of the unit are reported, not methods of a class: a method can be reached with no call in the source (an event handler named in a form file, an override called through its ancestor, a published method found by RTTI), so that nobody calls it proves nothing.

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
