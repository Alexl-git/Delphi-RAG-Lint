---
rule: dpr-declares-routine
---

# dpr-declares-routine

No other program and no unit test can use a routine that stands in the program file. In a unit it can be shared and tested, and the program file only starts the program. A console program is not reported: a small tool is its routines.

## Wrong

```pascal
program Totals;

uses
  System.SysUtils, Vcl.Dialogs;

function WithTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

begin
  ShowMessage(IntToStr(WithTax(5)));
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

uses
  System.SysUtils, Vcl.Dialogs,
  Taxes in 'Taxes.pas';

begin
  ShowMessage(IntToStr(WithTax(5)));
end.
```
