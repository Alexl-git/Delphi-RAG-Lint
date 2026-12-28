---
rule: registry-read-needs-admin
units: System.Win.Registry, Winapi.Windows
---

# registry-read-needs-admin

`TRegistry.Create` without a parameter asks for full access, and `OpenKey` passes that on. An ordinary user may read below HKEY_LOCAL_MACHINE but not write there, so `OpenKey` returns False and the setting seems to be missing. It works for the administrator who tested it.

## Wrong

```pascal
function InstallFolder: string;
var
  Reg: TRegistry;
begin
  Result := '';
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKey('\Software\Acme\Editor', False) then
      Result := Reg.ReadString('Folder');
  finally
    Reg.Free;
  end;
end;
```

## Right

```pascal
function InstallFolder: string;
var
  Reg: TRegistry;
begin
  Result := '';
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKeyReadOnly('\Software\Acme\Editor') then
      Result := Reg.ReadString('Folder');
  finally
    Reg.Free;
  end;
end;
```
