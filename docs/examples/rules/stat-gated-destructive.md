---
rule: stat-gated-destructive
units: System.SysUtils
also: ignored-must-use-result
---

# stat-gated-destructive

FileExists answers False also when the file cannot be checked, for example on a network drive that is gone for a moment. Then the code destroys the data it meant to keep.

## Wrong

```pascal
procedure Rotate(const ACurrent, ABackup: string);
begin
  if not FileExists(ABackup) then
    DeleteFile(ACurrent);
end;
```

## Right

```pascal
procedure Rotate(const ACurrent, ABackup: string);
begin
  if not RenameFile(ACurrent, ABackup) then
    RaiseLastOSError;
end;
```
