---
rule: manual-rounding
---

# manual-rounding

Trunc cuts towards zero. Adding 0.5 first rounds negative values the wrong way.

## Wrong

```pascal
function Cents(const AAmount: Double): Int64;
begin
  Result := Trunc(AAmount * 100 + 0.5);
end;
```

## Right

```pascal
function Cents(const AAmount: Double): Int64;
begin
  Result := Round(AAmount * 100);
end;
```
