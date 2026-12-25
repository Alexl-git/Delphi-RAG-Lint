---
rule: warnings-off-not-restored
---

# warnings-off-not-restored

The warnings stay off for the rest of the file and hide real problems in code that comes later.

## Wrong

```pascal
{$WARNINGS OFF}
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```

## Right

```pascal
{$WARNINGS OFF}
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
{$WARNINGS ON}
```
