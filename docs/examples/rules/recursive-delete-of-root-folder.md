---
rule: recursive-delete-of-root-folder
units: System.IOUtils
---

# recursive-delete-of-root-folder

A recursive delete of the temp folder itself removes the files of every other program too, not only your own.

## Wrong

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.GetTempPath;
  TDirectory.Delete(Folder, True);
end;
```

## Right

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.Combine(TPath.GetTempPath, 'ReportBuilder');
  if TDirectory.Exists(Folder) then
    TDirectory.Delete(Folder, True);
end;
```

## Delphi 5

TPath came with Delphi 2010. In older versions call GetTempPath of the unit Windows, and join the names with IncludeTrailingBackslash.
