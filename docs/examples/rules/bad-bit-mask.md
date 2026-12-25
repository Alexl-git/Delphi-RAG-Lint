---
rule: bad-bit-mask
---

# bad-bit-mask

"or" sets the bit instead of testing it, so the result is never 0 and every record counts as locked.

## Wrong

```pascal
function IsLocked(AFlags: Integer): Boolean;
begin
  Result := (AFlags or $04) <> 0;
end;
```

## Right

```pascal
function IsLocked(AFlags: Integer): Boolean;
begin
  Result := (AFlags and $04) <> 0;
end;
```
