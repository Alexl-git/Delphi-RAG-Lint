---
rule: invalid-regex-literal
units: System.RegularExpressions
---

# invalid-regex-literal

The pattern is read at run time. An unclosed group raises an exception when the line runs.

## Wrong

```pascal
function IsCode(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^([0-9]+$');
end;
```

## Right

```pascal
function IsCode(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^([0-9]+)$');
end;
```
