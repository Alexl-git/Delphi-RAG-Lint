---
rule: file-exists-toctou
units: System.SysUtils, System.Classes
---

# file-exists-toctou

The file can be deleted, renamed or locked between the check and the open. The open then raises although the check said that all is well.

## Wrong

```pascal
procedure LoadSettings(const AFileName: string; ALines: TStrings);
begin
  if FileExists(AFileName) then
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

## Right

```pascal
type
  ENoSettings = class(Exception);

procedure LoadSettings(const AFileName: string; ALines: TStrings);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      raise ENoSettings.Create('No settings file: ' + AFileName);
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
