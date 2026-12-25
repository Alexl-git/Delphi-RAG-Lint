---
rule: insecure-temp-file
units: System.SysUtils, System.Classes, System.IOUtils
also: hardcoded-absolute-path
---

# insecure-temp-file

A fixed name in a shared folder can be guessed. Another program can read the file or put its own content there first.

## Wrong

```pascal
procedure Save(ALines: TStrings);
begin
  ALines.SaveToFile('C:\Temp\report.txt', TEncoding.UTF8);
end;
```

## Right

```pascal
procedure Save(ALines: TStrings);
begin
  ALines.SaveToFile(TPath.GetTempFileName, TEncoding.UTF8);
end;
```
