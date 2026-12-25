---
rule: lossy-cast
---

# lossy-cast

AnsiString can hold only the characters of one code page. All others turn into question marks, without any error.

## Wrong

```pascal
function ToBytes(const AName: string): AnsiString;
begin
  Result := AnsiString(AName);
end;
```

## Right

```pascal
function ToBytes(const AName: string): UTF8String;
begin
  Result := UTF8String(AName);
end;
```
