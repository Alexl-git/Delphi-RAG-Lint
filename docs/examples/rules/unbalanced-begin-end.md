---
rule: unbalanced-begin-end
wrong-no-compile: one "end" is missing
no-proof: a missing "end" is reported as a syntax error so far, not by this rule
---

# unbalanced-begin-end

The compiler reports the error far below, often in the last line of the unit. The place to look for is the block that was never closed.

## Wrong

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Writeln(I);
end;
```

## Right

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Writeln(I);
  end;
end;
```
