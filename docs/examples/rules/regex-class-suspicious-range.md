---
rule: regex-class-suspicious-range
units: System.RegularExpressions
---

# regex-class-suspicious-range

The range A-z also holds the characters between Z and a, such as the underscore and the brackets.

## Wrong

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-z]+$');
end;
```

## Right

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-Za-z]+$');
end;
```
