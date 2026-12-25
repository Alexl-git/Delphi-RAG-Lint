---
rule: hardcoded-ip-address
---

# hardcoded-ip-address

An address in the source ties the program to one network. A new server or a test system needs a new build.

## Wrong

```pascal
function ServerAddress: string;
begin
  Result := '192.168.10.25';
end;
```

## Right

```pascal
function ServerAddress(const AConfigured: string): string;
begin
  Result := AConfigured;
end;
```
