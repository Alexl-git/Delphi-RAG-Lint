---
rule: dll-export-unsafe
---

# dll-export-unsafe

Delphi passes the parameters in registers, all other languages expect them on the stack. In a 32-bit DLL the caller gets wrong numbers or a crash, and the 64-bit test does not show it.

## Wrong

```pascal
library Prices;

function AddTax(APrice: Integer): Integer;
begin
  Result := APrice + APrice div 5;
end;

exports
  AddTax;

begin
end.
```

## Right

```pascal
library Prices;

function AddTax(APrice: Integer): Integer; stdcall;
begin
  Result := APrice + APrice div 5;
end;

exports
  AddTax;

begin
end.
```
