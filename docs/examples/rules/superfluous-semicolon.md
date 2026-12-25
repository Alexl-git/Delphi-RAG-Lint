---
rule: superfluous-semicolon
---

# superfluous-semicolon

A second semicolon is an empty statement. It is usually the rest of a line that was removed.

## Wrong

```pascal
procedure Reset(var ACount, ATotal: Integer);
begin
  ACount := 0;;
  ATotal := 0;
end;
```

## Right

```pascal
procedure Reset(var ACount, ATotal: Integer);
begin
  ACount := 0;
  ATotal := 0;
end;
```
