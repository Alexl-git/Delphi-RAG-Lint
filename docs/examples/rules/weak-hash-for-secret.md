---
rule: weak-hash-for-secret
units: System.Hash
---

# weak-hash-for-secret

MD5 is fast to compute, so a stored password hash made with it can be guessed with billions of tries a second.

## Wrong

```pascal
function HashPassword(const APassword: string): string;
begin
  Result := THashMD5.GetHashString(APassword);
end;
```

## Right

```pascal
function HashPassword(const APassword, ASalt: string): string;
var
  Hash: string;
  I: Integer;
const
  ROUNDS = 100000;
begin
  Hash := ASalt;
  for I := 1 to ROUNDS do
    Hash := THashSHA2.GetHMAC(Hash, APassword);
  Result := Hash;
end;
```

## Delphi 5

System.Hash came with Delphi XE8; in Delphi 5 use a crypto library that offers PBKDF2.
