---
rule: exception-freed
units: System.SysUtils, System.Classes
---

# exception-freed

Delphi frees the exception itself when the handler ends. Freed twice, it damages the memory, and the program crashes later in another place.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
    begin
      Writeln(E.Message);
      E.Free;
    end;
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
      Writeln(E.Message);
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
