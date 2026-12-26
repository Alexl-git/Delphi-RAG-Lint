---
rule: catch-all-not-handled
units: System.SysUtils, System.Classes
also: try-except-swallowed
---

# catch-all-not-handled

All errors are answered with an empty list: the missing file, but also the access violation from a mistake in the program. Nobody will ever hear of it.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: Exception do
      ANames.Clear;
  end;
end;
```

## Right

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln('No names loaded: ' + E.Message);
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
