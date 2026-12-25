---
rule: locale-sensitive-conversion
units: System.SysUtils
---

# locale-sensitive-conversion

The decimal separator follows the Windows settings. A file written on one machine is then read wrongly, or not at all, on another.

## Wrong

```pascal
function ParsePrice(const AText: string): Double;
begin
  Result := StrToFloat(AText);
end;
```

## Right

```pascal
function ParsePrice(const AText: string): Double;
begin
  Result := StrToFloat(AText, TFormatSettings.Invariant);
end;
```

## Delphi 5

In Delphi 5 replace the point in the text with DecimalSeparator before the conversion.
