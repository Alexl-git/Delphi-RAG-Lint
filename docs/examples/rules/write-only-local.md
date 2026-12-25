---
rule: write-only-local
units: System.SysUtils, System.Classes
---

# write-only-local

A value that is computed and never used is either left over or, more often, a forgotten step. Here the folder should have been created.

## Wrong

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
var
  Folder: string;
begin
  Folder := ExtractFilePath(AFileName);
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

## Right

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
var
  Folder: string;
begin
  Folder := ExtractFilePath(AFileName);
  if (Folder <> '') and not ForceDirectories(Folder) then
    RaiseLastOSError;
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```
