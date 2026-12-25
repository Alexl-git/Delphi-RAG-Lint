---
rule: pchar-address-compare
---

# pchar-address-compare

Both casts give the address of the string data. Equal texts in two strings compare as different.

## Wrong

```pascal
function SameCode(const AFirst, ASecond: string): Boolean;
begin
  Result := PChar(AFirst) = PChar(ASecond);
end;
```

## Right

```pascal
function SameCode(const AFirst, ASecond: string): Boolean;
begin
  Result := AFirst = ASecond;
end;
```
