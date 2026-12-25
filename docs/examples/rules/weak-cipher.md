---
rule: weak-cipher
---

# weak-cipher

DES, 3DES, RC4 and ECB mode can be broken or leak the structure of the text. Use AES with a chaining or authenticated mode.

## Wrong

```pascal
type
  TCipherMode = (cmECB, cmCBC);

  TCipher = class
    CipherMode: TCipherMode;
  end;

procedure Configure(ACipher: TCipher);
begin
  ACipher.CipherMode := cmECB;
end;
```

## Right

```pascal
type
  TCipherMode = (cmCBC, cmGCM);

  TCipher = class
    CipherMode: TCipherMode;
  end;

procedure Configure(ACipher: TCipher);
begin
  ACipher.CipherMode := cmCBC;
end;
```
