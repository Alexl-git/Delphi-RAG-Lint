---
rule: path-traversal
units: System.SysUtils, System.IOUtils
---

# path-traversal

A name such as ..\..\secret.txt leaves the folder that was meant. Whoever chooses the name chooses the file.

## Wrong

```pascal
function OpenDocument(const AName: string): THandle;
begin
  Result := FileOpen('docs\' + AName, fmOpenRead or fmShareDenyWrite);
end;
```

## Right

```pascal
function OpenDocument(const AName: string): THandle;
begin
  Result := FileOpen(TPath.Combine('docs', ExtractFileName(AName)), fmOpenRead or fmShareDenyWrite);
end;
```

## Delphi 5

TPath came with Delphi 2010. In older versions use ExtractFileName, ExpandFileName and `IncludeTrailingBackslash(Folder) + Name`.
