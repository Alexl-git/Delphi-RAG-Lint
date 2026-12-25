---
rule: uppercase-compare-always-false
units: System.SysUtils
---

# uppercase-compare-always-false

The upper-case result can never equal a literal with small letters, so the condition is always False.

## Wrong

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := UpperCase(AAnswer) = 'Yes';
end;
```

## Right

```pascal
function IsYes(const AAnswer: string): Boolean;
begin
  Result := SameText(AAnswer, 'Yes');
end;
```
