---
rule: operand-applied-twice
---

# operand-applied-twice

The variable is on both ends of the sum, so its old value is counted twice.

## Wrong

```pascal
procedure AddFee(var ATotal: Integer; AFee: Integer);
begin
  ATotal := ATotal + AFee + ATotal;
end;
```

## Right

```pascal
procedure AddFee(var ATotal: Integer; AFee: Integer);
begin
  ATotal := ATotal + AFee;
end;
```
