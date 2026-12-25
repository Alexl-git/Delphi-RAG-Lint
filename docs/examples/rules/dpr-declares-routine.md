---
rule: dpr-declares-routine
---

# dpr-declares-routine

No other program and no unit test can use a routine that stands in the program file. In a unit it can be shared and tested, and the program file only starts the program.

## Wrong

```pascal
program Totals;

{$APPTYPE CONSOLE}

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

begin
  Writeln(WithTax(5));
end.
```

## Right

```pascal
unit Taxes;

interface

function WithTax(APrice: Integer): Integer;

implementation

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

end.
```

```pascal
program Totals;

{$APPTYPE CONSOLE}

uses
  Taxes in 'Taxes.pas';

begin
  Writeln(WithTax(5));
end.
```
