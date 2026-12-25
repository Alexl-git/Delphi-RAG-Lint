---
rule: exception-empty-message
units: System.SysUtils
---

# exception-empty-message

The user sees an empty window with an OK button, and so do you, in the only screenshot he sends.

## Wrong

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create('');
end;
```

## Right

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.CreateFmt('The amount must be positive, not %d', [AAmount]);
end;
```
