---
rule: exception-constructed-but-not-raised
units: System.SysUtils
---

# exception-constructed-but-not-raised

The word raise is missing. The object is created and forgotten, and the program goes on with the wrong amount.

## Wrong

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    EOrderError.Create('The amount must be positive');
end;
```

## Right

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create('The amount must be positive');
end;
```
