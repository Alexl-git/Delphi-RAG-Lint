---
rule: object-leak
scope: project
library: yes
units: System.SysUtils, System.Classes
---

# object-leak

Nobody frees the list, so every call loses its memory. A program that runs for days grows until it stops.

## Wrong

```pascal
function CountLines(const AFileName: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  Result := Lines.Count;
end;
```

## Right

```pascal
function CountLines(const AFileName: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Result := Lines.Count;
  finally
    Lines.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
