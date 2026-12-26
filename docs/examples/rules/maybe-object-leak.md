---
rule: maybe-object-leak
units: System.SysUtils, System.Classes
---

# maybe-object-leak

An empty file gives nil, and then nobody has the list any more: it stays in memory. With a file that has lines the caller gets the list and frees it, which makes the leak hard to find. The right version always hands over the list, an empty one as well.

## Wrong

```pascal
function ReadLog(const AFileName: string): TStringList;
var
  Lines: TStringList;
begin
  Result := nil;
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  if Lines.Count > 0 then
    Result := Lines;
end;
```

## Right

```pascal
function ReadLog(const AFileName: string): TStringList;
begin
  Result := TStringList.Create;
  try
    Result.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    Result.Free;
    raise;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.