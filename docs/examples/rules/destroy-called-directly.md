---
rule: destroy-called-directly
units: System.SysUtils, System.Classes
also: object-leak
---

# destroy-called-directly

If the constructor failed, the variable is nil, and Destroy on nil is an access violation. Free asks first.

## Wrong

```pascal
procedure SaveDefaults(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('language=en');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Destroy;
  end;
end;
```

## Right

```pascal
procedure SaveDefaults(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('language=en');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
