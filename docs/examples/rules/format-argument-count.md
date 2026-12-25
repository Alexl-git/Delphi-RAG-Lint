---
rule: format-argument-count
units: System.SysUtils, System.Classes
---

# format-argument-count

The compiler does not check Format. A missing argument raises EConvertError when the line runs, often only in an error path that was never tested.

## Wrong

```pascal
function Summary(ALines: TStrings): string;
begin
  Result := Format('%d lines, first: %s', [ALines.Count]);
end;
```

## Right

```pascal
function Summary(ALines: TStrings): string;
begin
  Result := Format('%d lines, first: %s', [ALines.Count, ALines[0]]);
end;
```
