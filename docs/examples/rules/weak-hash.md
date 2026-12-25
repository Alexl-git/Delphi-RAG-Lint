---
rule: weak-hash
units: System.Hash
---

# weak-hash

Two different texts with the same SHA-1 or MD5 value can be built on purpose, so the value proves nothing.

## Wrong

```pascal
function Checksum(const AText: string): string;
begin
  Result := THashMD5.GetHashString(AText);
end;
```

## Right

```pascal
function Checksum(const AText: string): string;
begin
  Result := THashSHA2.GetHashString(AText);
end;
```
