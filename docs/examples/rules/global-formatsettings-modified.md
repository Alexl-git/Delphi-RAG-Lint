---
rule: global-formatsettings-modified
units: System.SysUtils
also: locale-sensitive-conversion
---

# global-formatsettings-modified

FormatSettings is shared by the whole process. Changing it for one export changes the dates and numbers shown everywhere else, also in other threads.

## Wrong

```pascal
function ExportValue(const AValue: Double): string;
begin
  FormatSettings.DecimalSeparator := '.';
  Result := FloatToStr(AValue);
end;
```

## Right

```pascal
function ExportValue(const AValue: Double): string;
var
  Settings: TFormatSettings;
begin
  Settings := TFormatSettings.Invariant;
  Result := FloatToStr(AValue, Settings);
end;
```

## Delphi 5

TFormatSettings came with Delphi 7. In Delphi 5 convert with the process settings and replace the separator in the result string.
