---
rule: hardcoded-crypto-key
units: System.Hash
---

# hardcoded-crypto-key

A key in the source can be read from the executable. Everybody who has the program can sign messages.

## Wrong

```pascal
function Sign(const AText: string): string;
begin
  Result := THashSHA2.GetHMAC(AText, 'k9!mQ2#zT7pL');
end;
```

## Right

```pascal
function Sign(const AText, AKey: string): string;
begin
  Result := THashSHA2.GetHMAC(AText, AKey);
end;
```
