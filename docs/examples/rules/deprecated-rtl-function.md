---
rule: deprecated-rtl-function
units: System.SysUtils
---

# deprecated-rtl-function

StrPas is from the time when a string could not hold a PChar. The RTL keeps it for old code; a plain assignment does the same.

## Wrong

```pascal
function NameOf(AText: PChar): string;
begin
  Result := StrPas(AText);
end;
```

## Right

```pascal
function NameOf(AText: PChar): string;
begin
  Result := AText;
end;
```
