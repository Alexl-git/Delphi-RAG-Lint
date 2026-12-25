---
rule: unused-loop-variable
---

# unused-loop-variable

A counter that the body never uses often means that the body should use it, for example to pick an element.

## Wrong

```pascal
procedure PrintAll(const ANames: array of string);
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    Writeln(ANames[0]);
end;
```

## Right

```pascal
procedure PrintAll(const ANames: array of string);
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    Writeln(I + 1, '. ', ANames[I]);
end;
```
