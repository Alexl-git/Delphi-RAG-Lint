---
rule: try-except-swallowed
units: System.SysUtils, System.IOUtils
also: empty-except
---

# try-except-swallowed

The handler hides every error. The file is not deleted and nobody learns why.

## Wrong

```pascal
procedure Remove(const AFileName: string);
begin
  try
    TFile.Delete(AFileName);
  except
  end;
end;
```

## Right

```pascal
procedure Remove(const AFileName: string);
begin
  try
    TFile.Delete(AFileName);
  except
    on E: EInOutError do
      Writeln('cannot delete ' + AFileName + ': ' + E.Message);
  end;
end;
```

## Delphi 5

TFile came with Delphi 2010. In older versions use `if not DeleteFile(Name) then RaiseLastWin32Error;` (RaiseLastOSError since Delphi 6).
