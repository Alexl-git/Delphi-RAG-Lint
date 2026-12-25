---
rule: password-hash-no-salt
units: System.Hash
---

# password-hash-no-salt

Equal passwords give equal hashes, and one precomputed table cracks all of them.

## Wrong

```pascal
function StoredHash(const APassword: string): string;
begin
  Result := THashSHA2.GetHashString(APassword);
end;
```

## Right

```pascal
function StoredHash(const APassword, ASalt: string): string;
begin
  Result := THashSHA2.GetHMAC(APassword, ASalt);
end;
```
