---
rule: filename-compare-case
units: System.SysUtils
---

# filename-compare-case

Windows does not distinguish upper and lower case in file names, but = does. A file named CONFIG.INI is not recognised.

## Wrong

```pascal
function IsSettingsFile(const APath: string): Boolean;
begin
  Result := ExtractFileName(APath) = 'config.ini';
end;
```

## Right

```pascal
function IsSettingsFile(const APath: string): Boolean;
begin
  Result := SameText(ExtractFileName(APath), 'config.ini');
end;
```
