---
rule: rsa-key-too-short
---

# rsa-key-too-short

RSA keys below 2048 bits can be factored with affordable hardware.

## Wrong

```pascal
type
  TKeyPair = record
    RsaKeyBits: Integer;
  end;

procedure Configure(var AKey: TKeyPair);
begin
  AKey.RsaKeyBits := 1024;
end;
```

## Right

```pascal
type
  TKeyPair = record
    RsaKeyBits: Integer;
  end;

procedure Configure(var AKey: TKeyPair);
const
  KEY_BITS = 3072;
begin
  AKey.RsaKeyBits := KEY_BITS;
end;
```
