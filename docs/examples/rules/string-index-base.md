---
rule: string-index-base
---

# string-index-base

String positions start at 1. Copy with index 0 is corrected silently, and Delete or Insert with index 0 then does something else than intended.

## Wrong

```pascal
function Prefix(const ACode: string): string;
begin
  Result := Copy(ACode, 0, 3);
end;
```

## Right

```pascal
function Prefix(const ACode: string): string;
begin
  Result := Copy(ACode, 1, 3);
end;
```
