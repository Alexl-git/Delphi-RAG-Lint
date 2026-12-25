---
rule: unused-label
wrong-no-compile: not needed
---

# unused-label

A label that no goto jumps to is a leftover. The reader looks for a jump that does not exist.

## Wrong

```pascal
procedure Reset(var ACount: Integer);
label
  Done;
begin
  ACount := 0;
end;
```

## Right

```pascal
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```
