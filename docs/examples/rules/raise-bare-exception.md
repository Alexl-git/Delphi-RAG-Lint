---
rule: raise-bare-exception
units: System.SysUtils
---

# raise-bare-exception

A caller can catch Exception only together with every other error, including access violations.

## Wrong

```pascal
procedure Check(ACount: Integer);
begin
  if ACount < 0 then
    raise Exception.Create('Negative count');
end;
```

## Right

```pascal
type
  EInvalidCount = class(Exception);

procedure Check(ACount: Integer);
begin
  if ACount < 0 then
    raise EInvalidCount.Create('Negative count');
end;
```
