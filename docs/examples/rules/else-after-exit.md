---
rule: else-after-exit
---

# else-after-exit

After Exit the else is not needed. Without it the main path stands at the left, and the special case is done with in two lines.

## Wrong

```pascal
procedure PrintTotal(ACount, ASum: Integer);
begin
  if ACount = 0 then
    Exit
  else
  begin
    Writeln('Orders: ', ACount);
    Writeln('Total: ', ASum);
  end;
end;
```

## Right

```pascal
procedure PrintTotal(ACount, ASum: Integer);
begin
  if ACount = 0 then
    Exit;
  Writeln('Orders: ', ACount);
  Writeln('Total: ', ASum);
end;
```
