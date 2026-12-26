---
rule: except-only-reraises
units: System.SysUtils, System.Classes
---

# except-only-reraises

The error is caught and thrown again, and nothing happens in between. Five lines that a reader has to understand, only to find out that they do nothing.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    raise;
  end;
end;
```

## Right

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  ANames.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
