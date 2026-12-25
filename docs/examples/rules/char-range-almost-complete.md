---
rule: char-range-almost-complete
units: System.SysUtils
---

# char-range-almost-complete

The last letter is missing. Every name with a z in it is refused, and the test did not contain one.

## Wrong

```pascal
function IsLowerLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'y']);
end;
```

## Right

```pascal
function IsLowerLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['a'..'z']);
end;
```
