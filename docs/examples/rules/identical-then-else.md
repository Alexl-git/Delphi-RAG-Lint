---
rule: identical-then-else
---

# identical-then-else

Both branches do the same, so the condition has no effect. Usually one branch was copied and not adapted.

## Wrong

```pascal
procedure AddShipping(AExpress: Boolean; var ATotal: Integer);
begin
  if AExpress then
    Inc(ATotal, 5)
  else
    Inc(ATotal, 5);
end;
```

## Right

```pascal
procedure AddShipping(AExpress: Boolean; var ATotal: Integer);
begin
  if AExpress then
    Inc(ATotal, 10)
  else
    Inc(ATotal, 5);
end;
```
