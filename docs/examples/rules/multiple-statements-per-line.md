---
rule: multiple-statements-per-line
---

# multiple-statements-per-line

The second statement is easy to miss, and the debugger cannot stop on it alone.

## Wrong

```pascal
procedure Reset(var ACount, ASum: Integer);
begin
  ACount := 0; ASum := 0;
end;
```

## Right

```pascal
procedure Reset(var ACount, ASum: Integer);
begin
  ACount := 0;
  ASum := 0;
end;
```
