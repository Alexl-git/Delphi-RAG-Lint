---
rule: string-equality-comparison
units: System.SysUtils
---

# string-equality-comparison

= compares strings exactly, including case. SameText or SameStr says which comparison is meant.

## Wrong

```pascal
function IsAdmin(const AName, AAdmin: string): Boolean;
begin
  Result := AName = AAdmin;
end;
```

## Right

```pascal
function IsAdmin(const AName, AAdmin: string): Boolean;
begin
  Result := SameText(AName, AAdmin);
end;
```
