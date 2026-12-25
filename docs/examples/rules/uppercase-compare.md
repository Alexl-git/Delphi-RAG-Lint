---
rule: uppercase-compare
units: System.SysUtils
---

# uppercase-compare

UpperCase builds a new string only to compare it. SameText compares in place and says what is meant.

## Wrong

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := UpperCase(AAnswer) = 'YES';
end;
```

## Right

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := SameText(AAnswer, 'YES');
end;
```
