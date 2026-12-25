---
rule: write-to-read-only-open
units: System.Win.Registry, Winapi.Windows
---

# write-to-read-only-open

The key was opened for reading, so the write raises an exception at run time.

## Wrong

```pascal
procedure Save(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    if Reg.OpenKeyReadOnly('Software\Acme\Editor') then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

## Right

```pascal
procedure Save(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```
