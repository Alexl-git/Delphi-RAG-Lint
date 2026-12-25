---
rule: format-specifier-invalid
units: System.SysUtils
---

# format-specifier-invalid

The compiler does not check the format text. The call raises EConvertError when it runs.

## Wrong

```pascal
function Share(APercent: Integer): string;
begin
  Result := Format('%d%', [APercent]);
end;
```

## Right

```pascal
function Share(APercent: Integer): string;
begin
  Result := Format('%d%%', [APercent]);
end;
```
