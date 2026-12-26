---
rule: except-handler-order
units: System.SysUtils, System.Classes
---

# except-handler-order

The handlers are tried from top to bottom. EStreamError also takes EFOpenError, its descendant, so the second handler never runs. The special case comes first.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EStreamError do
      Writeln('Cannot read: ' + E.Message);
    on E: EFOpenError do
      Writeln('No such file: ' + E.Message);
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
      Writeln('No such file: ' + E.Message);
    on E: EStreamError do
      Writeln('Cannot read: ' + E.Message);
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
