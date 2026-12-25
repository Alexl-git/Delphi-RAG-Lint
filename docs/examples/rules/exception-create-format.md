---
rule: exception-create-format
units: System.SysUtils
---

# exception-create-format

CreateFmt does both in one step and is what every Delphi developer expects to read.

## Wrong

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create(Format('Not a valid amount: %d', [AAmount]));
end;
```

## Right

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.CreateFmt('Not a valid amount: %d', [AAmount]);
end;
```
