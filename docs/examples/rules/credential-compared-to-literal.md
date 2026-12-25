---
rule: credential-compared-to-literal
units: System.SysUtils, System.Hash
---

# credential-compared-to-literal

The password is in the exe for everybody who opens it with a viewer, and it is the same for all customers. Compare a hash that comes from outside.

## Wrong

```pascal
function MayEnter(const APassword: string): Boolean;
begin
  Result := APassword = 'Winter2025';
end;
```

## Right

```pascal
function MayEnter(const APassword, ASalt, AStoredHash: string): Boolean;
begin
  Result := SameText(THashSHA2.GetHashString(ASalt + APassword), AStoredHash);
end;
```

## Delphi 5

System.Hash came with Delphi XE8. Older versions need a library for SHA-256.
