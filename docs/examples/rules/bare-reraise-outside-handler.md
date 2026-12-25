---
rule: bare-reraise-outside-handler
units: System.SysUtils
wrong-no-compile: the compiler refuses it here, but not in every place, for example not in a nested routine of the handler
---

# bare-reraise-outside-handler

"raise" alone throws the current exception again. Here there is none, so the program stops with a runtime error that has nothing to do with the amount.

## Wrong

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise;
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
