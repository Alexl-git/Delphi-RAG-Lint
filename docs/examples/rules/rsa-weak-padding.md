---
rule: rsa-weak-padding
---

# rsa-weak-padding

PKCS#1 v1.5 encryption padding lets an attacker who sees the error messages decrypt data step by step.

## Wrong

```pascal
const
  RSA_PKCS1_PADDING = 1;

type
  TRsaEncrypt = function(ALength: Integer; AFrom, ATo: PByte; AKey: Pointer; APadding: Integer): Integer; cdecl;

function EncryptKey(AEncrypt: TRsaEncrypt; ALength: Integer; AFrom, ATo: PByte; AKey: Pointer): Integer;
begin
  Result := AEncrypt(ALength, AFrom, ATo, AKey, RSA_PKCS1_PADDING);
end;
```

## Right

```pascal
const
  RSA_PKCS1_OAEP_PADDING = 4;

type
  TRsaEncrypt = function(ALength: Integer; AFrom, ATo: PByte; AKey: Pointer; APadding: Integer): Integer; cdecl;

function EncryptKey(AEncrypt: TRsaEncrypt; ALength: Integer; AFrom, ATo: PByte; AKey: Pointer): Integer;
begin
  Result := AEncrypt(ALength, AFrom, ATo, AKey, RSA_PKCS1_OAEP_PADDING);
end;
```
