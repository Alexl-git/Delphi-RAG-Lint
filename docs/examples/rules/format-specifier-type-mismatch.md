---
rule: format-specifier-type-mismatch
units: System.SysUtils
---

# format-specifier-type-mismatch

%d takes a number, and '3' in quotes is a text. The compiler does not look into the string, so Format raises an exception when the line runs.

## Wrong

```pascal
function ShopsText(const ACity: string): string;
begin
  Result := Format('%s has %d shops', [ACity, '3']);
end;
```

## Right

```pascal
function ShopsText(const ACity: string): string;
begin
  Result := Format('%s has %d shops', [ACity, 3]);
end;
```
