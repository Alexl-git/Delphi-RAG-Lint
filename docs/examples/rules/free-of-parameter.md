---
rule: free-of-parameter
units: System.SysUtils, System.Classes
---

# free-of-parameter

The caller still holds its reference and does not know that the object is gone. Whoever creates an object frees it.

## Wrong

```pascal
procedure SaveReport(ALines: TStrings);
begin
  ALines.SaveToFile('report.txt', TEncoding.UTF8);
  ALines.Free;
end;
```

## Right

```pascal
// The caller keeps the list and frees it.
procedure SaveReport(ALines: TStrings);
begin
  ALines.SaveToFile('report.txt', TEncoding.UTF8);
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
