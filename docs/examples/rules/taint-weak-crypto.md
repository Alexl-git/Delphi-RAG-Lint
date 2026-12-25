---
rule: taint-weak-crypto
units: Web.HTTPApp, IdSSLOpenSSL, System.SysUtils, System.Classes
scope: project
---

# taint-weak-crypto

The other side chooses how strong the encryption is, and it can choose none.

## Wrong

```pascal
procedure PrepareChannel(AHandler: TIdSSLIOHandlerSocketOpenSSL; ARequest: TWebRequest);
begin
  var Ciphers: string := ARequest.QueryFields.Values['ciphers'];
  AHandler.SSLOptions.CipherList := Ciphers;
end;
```

## Right

```pascal
procedure PrepareChannel(AHandler: TIdSSLIOHandlerSocketOpenSSL);
begin
  AHandler.SSLOptions.CipherList := 'ECDHE+AESGCM';
end;
```
