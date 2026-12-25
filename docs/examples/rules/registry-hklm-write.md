---
rule: registry-hklm-write
units: System.Win.Registry, Winapi.Windows
---

# registry-hklm-write

A normal user may not write below HKEY_LOCAL_MACHINE. The program then fails on the machine of the customer, although it worked for the administrator who tested it.

## Wrong

```pascal
procedure SaveLanguage(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

## Right

```pascal
procedure SaveLanguage(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```
