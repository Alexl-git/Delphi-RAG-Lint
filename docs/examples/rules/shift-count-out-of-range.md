---
rule: shift-count-out-of-range
---

# shift-count-out-of-range

A 32-bit value shifted by 32 or more does not become 0: the processor uses only the low bits of the count, so the result is wrong.

## Wrong

```pascal
function HighPart(AValue: Integer): Int64;
begin
  Result := AValue shl 32;
end;
```

## Right

```pascal
function HighPart(AValue: Integer): Int64;
begin
  Result := Int64(AValue) shl 32;
end;
```
