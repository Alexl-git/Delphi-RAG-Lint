---
rule: useless-format
units: System.SysUtils
---

# useless-format

Format with only '%s' returns the string unchanged. It costs time and hides that nothing is formatted.

## Wrong

```pascal
function Title(const AName: string): string;
begin
  Result := Format('%s', [AName]);
end;
```

## Right

```pascal
function Title(const AName: string): string;
begin
  Result := AName;
end;
```
