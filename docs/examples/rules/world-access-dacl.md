---
rule: world-access-dacl
units: Winapi.Windows
---

# world-access-dacl

A NULL DACL lets every user of the machine write to the object or take it over.

## Wrong

```pascal
procedure Open(var ADescriptor: TSecurityDescriptor);
begin
  InitializeSecurityDescriptor(@ADescriptor, SECURITY_DESCRIPTOR_REVISION);
  SetSecurityDescriptorDacl(@ADescriptor, True, nil, False);
end;
```

## Right

```pascal
procedure Open(var ADescriptor: TSecurityDescriptor; AOwnerOnly: PACL);
begin
  InitializeSecurityDescriptor(@ADescriptor, SECURITY_DESCRIPTOR_REVISION);
  SetSecurityDescriptorDacl(@ADescriptor, True, AOwnerOnly, False);
end;
```
