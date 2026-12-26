---
rule: manual-rounding
---

# manual-rounding

Trunc cuts towards zero. Adding 0.5 first rounds negative values the wrong way.

## Wrong

```pascal
function Hundredths(const ALength: Double): Int64;
begin
  Result := Trunc(ALength * 100 + 0.5);
end;
```

## Right

```pascal
function Hundredths(const ALength: Double): Int64;
begin
  Result := Round(ALength * 100);
end;
```
