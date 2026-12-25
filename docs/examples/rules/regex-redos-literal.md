---
rule: regex-redos-literal
units: System.RegularExpressions
---

# regex-redos-literal

A repetition inside a repeated group can take exponential time on text that almost matches. The program seems to hang.

## Wrong

```pascal
function IsList(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^(\d+)+$');
end;
```

## Right

```pascal
function IsList(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^\d+$');
end;
```
