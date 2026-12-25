---
rule: undocumented-check-suppression
also: checks-disabled-directive
---

# undocumented-check-suppression

Without a comment nobody knows whether the check was switched off for a reason or to hide an error.

## Wrong

```pascal
function Hash(AValue: Cardinal): Cardinal;
const
  FACTOR = 31;
begin
  {$Q-}
  Result := AValue * FACTOR;
  {$Q+}
end;
```

## Right

```pascal
function Hash(AValue: Cardinal): Cardinal;
const
  FACTOR = 31;
begin
  Result := Cardinal(UInt64(AValue) * FACTOR);
end;
```
