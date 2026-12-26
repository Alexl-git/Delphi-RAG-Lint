---
rule: maybe-object-leak
units: System.SysUtils, System.Classes
---

# maybe-object-leak

The early Exit leaves before the list is freed. Every empty file that is read costs memory; the other files do not, so the leak is hard to find.

## Wrong

```pascal
function FirstLine(const AFileName: string): string;
var
  Lines: TStringList;
begin
  Result := '';
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  if Lines.Count = 0 then
    Exit;
  Result := Lines[0];
  Lines.Free;
end;
```

## Right

```pascal
function FirstLine(const AFileName: string): string;
var
  Lines: TStringList;
begin
  Result := '';
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    if Lines.Count > 0 then
      Result := Lines[0];
  finally
    Lines.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.