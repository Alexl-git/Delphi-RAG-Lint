---
rule: empty-loop-body
also: misleading-indentation
---

# empty-loop-body

The semicolon after "do" is the whole body. The loop counts and does nothing, and then one single star is printed.

## Wrong

```pascal
procedure PrintStars(ACount: Integer);
var
  I: Integer;
begin
  for I := 1 to ACount do;
    Write('*');
end;
```

## Right

```pascal
procedure PrintStars(ACount: Integer);
var
  I: Integer;
begin
  for I := 1 to ACount do
    Write('*');
end;
```
