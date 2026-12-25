---
rule: pchar-arithmetic
---

# pchar-arithmetic

Moving a pointer by hand has no bounds. One step too far reads memory that belongs to something else.

## Wrong

```pascal
function SecondChar(const AText: string): Char;
var
  P: PChar;
begin
  P := PChar(AText);
  Result := (P + 1)^;
end;
```

## Right

```pascal
function SecondChar(const AText: string): Char;
begin
  Result := #0;
  if Length(AText) >= 2 then
    Result := AText[2];
end;
```
