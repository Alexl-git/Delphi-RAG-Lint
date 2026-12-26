---
rule: empty-except
units: System.SysUtils, System.Classes
also: try-except-swallowed
---

# empty-except

Every error disappears here: the wrong password, the full disk, the access violation. The user sees "saved", and the file is not there.

## Wrong

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.SaveToFile(AFileName, TEncoding.UTF8);
  except
  end;
end;
```

## Right

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.SaveToFile(AFileName, TEncoding.UTF8);
  except
    on E: EFCreateError do
      Writeln('Not saved: ' + E.Message);
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
