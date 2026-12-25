---
rule: explicit-bitwise-not
---

# explicit-bitwise-not

$0F is an Integer, so "not $0F" is -16, not $F0. The comparison with a byte is never true.

## Wrong

```pascal
function IsHighNibble(AValue: Byte): Boolean;
begin
  Result := AValue = not $0F;
end;
```

## Right

```pascal
function IsHighNibble(AValue: Byte): Boolean;
begin
  Result := AValue = Byte(not Byte($0F));
end;
```
