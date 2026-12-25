---
rule: raise-in-except-without-inner
units: System.SysUtils, System.Classes
no-proof: try-except-swallowed reports the right version by mistake; it does not know RaiseOuterException yet
---

# raise-in-except-without-inner

The new exception keeps only the text of the first one. Its class and the place where it happened are missing in the log.

## Wrong

```pascal
type
  ESettings = class(Exception);

procedure ReadSettings(ALines: TStringList; const AFileName: string);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EStreamError do
      raise ESettings.Create('The settings cannot be read: ' + E.Message);
  end;
end;
```

## Right

```pascal
type
  ESettings = class(Exception);

procedure ReadSettings(ALines: TStringList; const AFileName: string);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EStreamError do
      Exception.RaiseOuterException(ESettings.Create('The settings cannot be read'));
  end;
end;
```

## Delphi 5

InnerException came with Delphi 2009. In older versions the first form is the best there is.
