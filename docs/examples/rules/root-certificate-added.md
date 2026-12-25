---
rule: root-certificate-added
no-compile: needs the Windows crypt32 declarations
---

# root-certificate-added

A trusted root certificate lets its owner pose as any server to every program on the machine.

## Wrong

```pascal
procedure Install(ACertificate: PCCERT_CONTEXT);
var
  Store: HCERTSTORE;
begin
  Store := CertOpenSystemStore(0, 'ROOT');
  CertAddCertificateContextToStore(Store, ACertificate, CERT_STORE_ADD_NEW, nil);
  CertCloseStore(Store, 0);
end;
```

## Right

```pascal
procedure Install(ACertificate: PCCERT_CONTEXT);
var
  Store: HCERTSTORE;
begin
  Store := CertOpenSystemStore(0, 'MY');
  CertAddCertificateContextToStore(Store, ACertificate, CERT_STORE_ADD_NEW, nil);
  CertCloseStore(Store, 0);
end;
```
