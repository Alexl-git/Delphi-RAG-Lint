---
rule: compare-result-equals-literal
units: System.SysUtils
---

# compare-result-equals-literal

CompareText returns the difference between two characters, not just 1. For "a" and "z" that is 25, and the names stay in the wrong order.

## Wrong

```pascal
function IsAfter(const ALeft, ARight: string): Boolean;
begin
  Result := CompareText(ALeft, ARight) = 1;
end;
```

## Right

```pascal
function IsAfter(const ALeft, ARight: string): Boolean;
begin
  Result := CompareText(ALeft, ARight) > 0;
end;
```
