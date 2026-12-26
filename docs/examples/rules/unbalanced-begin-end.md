---
rule: unbalanced-begin-end
wrong-no-compile: one "end" is missing
also: parser-error, syntax-error
---

# unbalanced-begin-end

The compiler reports the error far below, often in the last line of the unit. The place to look for is the block that was never closed.

## Wrong

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Write(I);
    Writeln(' of ', ACount);
end;
```

## Right

```pascal
procedure PrintAll(ACount: Integer);
begin
  for var I: Integer := 1 to ACount do
  begin
    Write(I);
    Writeln(' of ', ACount);
  end;
end;
```

## Delphi 5

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.
