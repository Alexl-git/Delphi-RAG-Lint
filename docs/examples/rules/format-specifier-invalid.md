---
rule: format-specifier-invalid
units: System.SysUtils
---

# format-specifier-invalid

The compiler does not check the format text. Format ends it at a % that begins no conversion, here the last one, without an error; a letter that is no conversion, as in '%q', raises EConvertError.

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
