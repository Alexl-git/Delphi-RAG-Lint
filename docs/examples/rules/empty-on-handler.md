---
rule: empty-on-handler
units: System.SysUtils, System.Classes
also: try-except-swallowed
---

# empty-on-handler

The handler catches the error and tells nobody. The user works on with an empty list and saves it over the good file.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do ;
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
