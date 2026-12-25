---
rule: loop-condition-invariant
---

# loop-condition-invariant

The body never changes what the condition reads. The loop either does not start or does not end.

## Wrong

```pascal
procedure PrintCountdown(AStart: Integer);
var
  I, Printed: Integer;
begin
  I := AStart;
  Printed := 0;
  while I > 0 do
    Inc(Printed);
  Writeln(Printed);
end;
```

## Right

```pascal
procedure PrintCountdown(AStart: Integer);
var
  I, Printed: Integer;
begin
  I := AStart;
  Printed := 0;
  while I > 0 do
  begin
    Inc(Printed);
    Dec(I);
  end;
  Writeln(Printed);
end;
```
