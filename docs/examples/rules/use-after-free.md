---
rule: use-after-free
units: System.SysUtils, System.Classes
---

# use-after-free

After Free the variable still holds the old address. Reading through it often works in a test, because the memory was not used again yet, and fails later.

## Wrong

```pascal
procedure CountNames(const AFileName: string);
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.LoadFromFile(AFileName, TEncoding.UTF8);
  finally
    Names.Free;
  end;
  Writeln(Names.Count);
end;
```

## Right

```pascal
procedure CountNames(const AFileName: string);
var
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Names.Count);
  finally
    Names.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
